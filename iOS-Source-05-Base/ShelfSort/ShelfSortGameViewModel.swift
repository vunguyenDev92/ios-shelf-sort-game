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
    @Published private(set) var isResolving = false
    @Published private(set) var activeComboIndex: Int?
    @Published private(set) var removedPositions: Set<ShelfSortSlotPosition> = []
    @Published var errorMessage: String?

    private let loader: ShelfSortLevelLoader
    private let sleep: @Sendable (UInt64) async -> Void
    private let timerSleep: @Sendable (UInt64) async -> Void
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
        guard levels.indices.contains(index) else { return }
        transitionTask?.cancel()
        stopTimer()
        selectedLevelIndex = index
        board = levels[index].board
        moveCount = 0
        remainingTime = max(levels[index].timeLimit, 0)
        isTimeExpired = remainingTime <= 0
        isResolving = false
        activeComboIndex = nil
        removedPositions = []
        startTimer()
    }

    func restart() {
        selectLevel(at: selectedLevelIndex)
    }

    func nextLevel() {
        guard !levels.isEmpty else { return }
        selectLevel(at: (selectedLevelIndex + 1) % levels.count)
    }

    func previousLevel() {
        guard !levels.isEmpty else { return }
        selectLevel(at: (selectedLevelIndex - 1 + levels.count) % levels.count)
    }

    func canMove(from source: ShelfSortSlotPosition, to target: ShelfSortSlotPosition) -> Bool {
        guard !isResolving, !isTimeExpired, let board else { return false }
        return ShelfSortEngine.isValidMove(from: source, to: target, board: board)
    }

    func move(from source: ShelfSortSlotPosition, to target: ShelfSortSlotPosition, reduceMotion: Bool) {
        guard !isResolving, !isTimeExpired, let currentBoard = board,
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
            // Advance only when another level exists. On the last level, leave
            // the completed board visible instead of wrapping back to level 1.
            if levels.count > 1 {
                nextLevel()
            }
        }
    }

    private func startTimer() {
        guard remainingTime > 0 else { return }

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
        guard !isTimeExpired, remainingTime > 0 else { return }
        remainingTime = max(remainingTime - 1, 0)
        if remainingTime == 0 {
            isTimeExpired = true
            stopTimer()
        }
    }
}
