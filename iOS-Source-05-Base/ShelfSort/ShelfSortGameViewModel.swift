import BaseCore
import Foundation
import SwiftUI

@MainActor
final class ShelfSortGameViewModel: ObservableObject {
    @Published private(set) var levelCount = 0
    @Published private(set) var selectedLevelIndex = 0
    @Published private(set) var board: ShelfSortBoard?
    @Published private(set) var moveCount = 0
    @Published private(set) var remainingTime: TimeInterval = 0
    @Published private(set) var isTimeExpired = false
    @Published private(set) var isPaused = false
    @Published private(set) var highestUnlockedLevel = 0
    @Published private(set) var lastUnlockedLevel: Int?
    @Published private(set) var didCompleteLevel = false
    @Published private(set) var isResolving = false
    @Published private(set) var activeComboIndex: Int?
    @Published private(set) var removedPositions: Set<ShelfSortSlotPosition> = []
    @Published private(set) var loadingLevelIndex: Int?
    @Published var errorMessage: String?

    private let loader: ShelfSortLevelLoader
    private let sleep: @Sendable (UInt64) async -> Void
    private let timerSleep: @Sendable (UInt64) async -> Void
    private static let progressKey = "shelfSort.highestUnlockedLevel"
    private var levelConfigurations: [ShelfSortLevelConfig] = []
    private var generatedLevels: [Int: ShelfSortGeneratedLevel] = [:]
    private var generationTasks: [Int: Task<ShelfSortGeneratedLevel, Error>] = [:]
    private var transitionTask: Task<Void, Never>?
    private var timerTask: Task<Void, Never>?
    private var prefetchTask: Task<Void, Never>?

    init(
        loader: ShelfSortLevelLoader = .init(),
        sleep: @escaping @Sendable (UInt64) async -> Void = { nanoseconds in
            try? await Task.sleep(nanoseconds: nanoseconds)
        },
        timerSleep: @escaping @Sendable (UInt64) async -> Void = { nanoseconds in
            try? await Task.sleep(nanoseconds: nanoseconds)
        }
    ) {
        self.loader = loader
        self.sleep = sleep
        self.timerSleep = timerSleep
        highestUnlockedLevel = max(UserDefaults.standard.integer(forKey: Self.progressKey), 0)
    }

    deinit {
        transitionTask?.cancel()
        timerTask?.cancel()
        prefetchTask?.cancel()
        generationTasks.values.forEach { $0.cancel() }
    }

    func load() async {
        transitionTask?.cancel()
        stopTimer()
        do {
            let catalog = try loader.loadCatalog()
            guard !catalog.levels.isEmpty else {
                errorMessage = "No Shelf Sort levels are available."
                return
            }

            generationTasks.values.forEach { $0.cancel() }
            prefetchTask?.cancel()
            levelConfigurations = catalog.levels
            generatedLevels = [:]
            generationTasks = [:]
            levelCount = catalog.levels.count
            highestUnlockedLevel = min(
                max(highestUnlockedLevel, 0),
                max(levelCount - 1, 0)
            )
            errorMessage = nil
            await selectLevel(at: 0)
        } catch {
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    func selectLevel(at index: Int) async {
        guard isLevelUnlocked(index), loadingLevelIndex == nil else { return }
        loadingLevelIndex = index
        defer { loadingLevelIndex = nil }

        do {
            let level = try await level(at: index)
            guard !Task.isCancelled else { return }
            apply(level, at: index)
            errorMessage = nil
            prefetchLevel(after: index)
        } catch is CancellationError {
            return
        } catch {
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    func restart() {
        guard let level = generatedLevels[selectedLevelIndex] else { return }
        apply(level, at: selectedLevelIndex)
    }

    func startSelectedLevel() async {
        await selectLevel(at: selectedLevelIndex)
    }

    func nextLevel() async {
        guard levelCount > 0 else { return }
        let nextIndex = selectedLevelIndex + 1
        guard isLevelUnlocked(nextIndex) else { return }
        await selectLevel(at: nextIndex)
    }

    func previousLevel() async {
        guard levelCount > 0 else { return }
        await selectLevel(at: max(selectedLevelIndex - 1, 0))
    }

    func isLevelUnlocked(_ index: Int) -> Bool {
        (0..<levelCount).contains(index) && index <= highestUnlockedLevel
    }

    private func level(at index: Int) async throws -> ShelfSortGeneratedLevel {
        if let level = generatedLevels[index] {
            return level
        }

        let task: Task<ShelfSortGeneratedLevel, Error>
        if let existingTask = generationTasks[index] {
            task = existingTask
        } else {
            let configuration = levelConfigurations[index]
            task = Task.detached(priority: .userInitiated) {
                try ShelfSortLevelLoader.generateLevel(from: configuration)
            }
            generationTasks[index] = task
        }

        do {
            let level = try await task.value
            guard !Task.isCancelled else { throw CancellationError() }
            generatedLevels[index] = level
            generationTasks[index] = nil
            return level
        } catch {
            generationTasks[index] = nil
            throw error
        }
    }

    private func prefetchLevel(after index: Int) {
        let nextIndex = index + 1
        guard levelConfigurations.indices.contains(nextIndex),
              generatedLevels[nextIndex] == nil,
              generationTasks[nextIndex] == nil
        else { return }

        prefetchTask?.cancel()
        prefetchTask = Task(priority: .utility) { [weak self] in
            guard let self else { return }
            _ = try? await self.level(at: nextIndex)
        }
    }

    private func apply(_ level: ShelfSortGeneratedLevel, at index: Int) {
        transitionTask?.cancel()
        stopTimer()
        selectedLevelIndex = index
        board = level.board
        moveCount = 0
        remainingTime = max(level.timeLimit, 0)
        isTimeExpired = remainingTime <= 0
        isPaused = false
        didCompleteLevel = false
        lastUnlockedLevel = nil
        isResolving = false
        activeComboIndex = nil
        removedPositions = []
        startTimer()
    }

    func pause() {
        guard !isPaused, !isTimeExpired else { return }
        isPaused = true
        stopTimer()
    }

    func resume() {
        guard isPaused, !isTimeExpired else { return }
        isPaused = false
        startTimer()
    }

    func canMove(from source: ShelfSortSlotPosition, to target: ShelfSortSlotPosition) -> Bool {
        guard !isResolving, !isTimeExpired, !isPaused, let board else { return false }
        return ShelfSortEngine.isValidMove(from: source, to: target, board: board)
    }

    func move(from source: ShelfSortSlotPosition, to target: ShelfSortSlotPosition, reduceMotion: Bool) {
        guard !isResolving, !isTimeExpired, !isPaused, let currentBoard = board,
              ShelfSortEngine.isValidMove(from: source, to: target, board: currentBoard)
        else { return }

        transitionTask?.cancel()
        moveCount += 1
        let movedBoard = ShelfSortEngine.applyMove(.init(from: source, to: target), to: currentBoard)
        let resolution = ShelfSortEngine.resolveChains(movedBoard)
        board = movedBoard
        isResolving = !resolution.steps.isEmpty

        guard !resolution.steps.isEmpty else { return }
        transitionTask = Task { [weak self] in
            guard let self else { return }
            await self.play(steps: resolution.steps, finalBoard: resolution.board, reduceMotion: reduceMotion)
        }
    }

    private func play(
        steps: [ShelfSortChainStep],
        finalBoard: ShelfSortBoard,
        reduceMotion: Bool
    ) async {
        for step in steps {
            guard !Task.isCancelled else { return }
            activeComboIndex = step.comboIndex
            removedPositions = Set(step.removed)
            if !reduceMotion { await sleep(45_000_000) }
            guard !Task.isCancelled else { return }
            board = ShelfSortEngine.removeFrontItems(at: step.removed, from: board ?? finalBoard)
            removedPositions = []
            if !reduceMotion { await sleep(80_000_000) }
        }

        guard !Task.isCancelled else { return }
        board = finalBoard
        isResolving = false
        activeComboIndex = nil
        if ShelfSortEngine.isWon(finalBoard) {
            stopTimer()
            unlockNextLevel(after: selectedLevelIndex)
            didCompleteLevel = true
        }
    }

    private func unlockNextLevel(after completedIndex: Int) {
        let nextIndex = completedIndex + 1
        guard (0..<levelCount).contains(nextIndex), nextIndex > highestUnlockedLevel else { return }
        highestUnlockedLevel = nextIndex
        lastUnlockedLevel = nextIndex
        // Keep the completed board intact until Home is shown. PLAY loads this
        // newly unlocked level only after the player explicitly taps it.
        selectedLevelIndex = nextIndex
        UserDefaults.standard.set(nextIndex, forKey: Self.progressKey)
    }

    private func startTimer() {
        guard remainingTime > 0, !isPaused else { return }

        timerTask = Task { [weak self] in
            guard let self else { return }
            while !Task.isCancelled {
                await self.timerSleep(1_000_000_000)
                guard !Task.isCancelled else { return }
                tickTimer()
                if isTimeExpired { return }
            }
        }
    }

    private func stopTimer() {
        timerTask?.cancel()
        timerTask = nil
    }

    private func tickTimer() {
        guard !isPaused, !isTimeExpired, remainingTime > 0 else { return }
        remainingTime = max(remainingTime - 1, 0)
        if remainingTime == 0 {
            isTimeExpired = true
            stopTimer()
        }
    }
}
