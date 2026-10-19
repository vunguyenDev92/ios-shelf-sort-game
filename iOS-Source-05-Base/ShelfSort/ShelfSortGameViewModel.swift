import BaseCore
import Foundation
import SwiftUI

@MainActor
final class ShelfSortGameViewModel: ObservableObject {
    @Published private(set) var levels: [ShelfSortGeneratedLevel] = []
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
    @Published var errorMessage: String?

    private let loader: ShelfSortLevelLoader
    private let sleep: @Sendable (UInt64) async -> Void
    private let timerSleep: @Sendable (UInt64) async -> Void
    private static let progressKey = "shelfSort.highestUnlockedLevel"
    private var transitionTask: Task<Void, Never>?
    private var timerTask: Task<Void, Never>?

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
    }

    func load() async {
        transitionTask?.cancel()
        stopTimer()
        do {
            let catalog = try loader.loadCatalog()
            let loadedLevels = try await Task.detached(priority: .userInitiated) {
                try ShelfSortLevelLoader.generateLevels(from: catalog)
            }.value
            guard !Task.isCancelled else { return }
            levels = loadedLevels
            highestUnlockedLevel = min(
                max(highestUnlockedLevel, 0),
                max(loadedLevels.count - 1, 0)
            )
            guard !loadedLevels.isEmpty else {
                errorMessage = "No Shelf Sort levels are available."
                return
            }
            errorMessage = nil
            selectLevel(at: 0)
        } catch {
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    func selectLevel(at index: Int) {
        guard isLevelUnlocked(index) else { return }
        transitionTask?.cancel()
        stopTimer()
        selectedLevelIndex = index
        board = levels[index].board
        moveCount = 0
        remainingTime = max(levels[index].timeLimit, 0)
        isTimeExpired = remainingTime <= 0
        isPaused = false
        didCompleteLevel = false
        lastUnlockedLevel = nil
        isResolving = false
        activeComboIndex = nil
        removedPositions = []
        startTimer()
    }

    func restart() {
        selectLevel(at: selectedLevelIndex)
    }

    func startSelectedLevel() {
        selectLevel(at: selectedLevelIndex)
    }

    func nextLevel() {
        guard !levels.isEmpty else { return }
        let nextIndex = selectedLevelIndex + 1
        guard isLevelUnlocked(nextIndex) else { return }
        selectLevel(at: nextIndex)
    }

    func previousLevel() {
        guard !levels.isEmpty else { return }
        selectLevel(at: max(selectedLevelIndex - 1, 0))
    }

    func isLevelUnlocked(_ index: Int) -> Bool {
        levels.indices.contains(index) && index <= highestUnlockedLevel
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
        guard levels.indices.contains(nextIndex), nextIndex > highestUnlockedLevel else { return }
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
