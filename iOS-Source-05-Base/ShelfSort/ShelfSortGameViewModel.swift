import BaseCore
import Foundation
import SwiftUI

@MainActor
final class ShelfSortGameViewModel: ObservableObject {
    @Published private(set) var levelCount = 0
    @Published private(set) var selectedLevelIndex = 0
    @Published private(set) var levelDifficulties: [ShelfSortDifficulty] = []
    @Published private(set) var board: ShelfSortBoard?
    @Published private(set) var difficulty: ShelfSortDifficulty = .easy
    @Published private(set) var shelfLayouts: [ShelfSortShelfLayout] = []
    @Published private(set) var moveCount = 0
    @Published private(set) var remainingTime: TimeInterval = 0
    @Published private(set) var isTimeExpired = false
    @Published private(set) var isPaused = false
    @Published private(set) var highestUnlockedLevel = 0
    @Published private(set) var lastUnlockedLevel: Int?
    @Published private(set) var didCompleteLevel = false
    @Published private(set) var completedLevelIndex: Int?
    @Published private(set) var isResolving = false
    @Published private(set) var activeComboIndex: Int?
    @Published private(set) var removedPositions: Set<ShelfSortSlotPosition> = []
    @Published private(set) var completedMatchCount = 0
    @Published private(set) var loadingLevelIndex: Int?
    @Published var errorMessage: String?

    private let loader: ShelfSortLevelLoader
    private let boardProvider: any ShelfSortBoardProviding
    private let sleep: @Sendable (UInt64) async -> Void
    private let timerSleep: @Sendable (UInt64) async -> Void
    private static let progressKey = "shelfSort.highestUnlockedLevel"
    private var levelIdentifiers: [Int] = []
    private var loadedLevels: [Int: ShelfSortGeneratedLevel] = [:]
    private var loadingTasks: [Int: Task<ShelfSortGeneratedLevel, Error>] = [:]
    private var transitionTask: Task<Void, Never>?
    private var timerTask: Task<Void, Never>?
    private var prefetchTask: Task<Void, Never>?

    init(
        boardProvider: any ShelfSortBoardProviding,
        loader: ShelfSortLevelLoader = .init(),
        sleep: @escaping @Sendable (UInt64) async -> Void = { nanoseconds in
            try? await Task.sleep(nanoseconds: nanoseconds)
        },
        timerSleep: @escaping @Sendable (UInt64) async -> Void = { nanoseconds in
            try? await Task.sleep(nanoseconds: nanoseconds)
        }
    ) {
        self.loader = loader
        self.boardProvider = boardProvider
        self.sleep = sleep
        self.timerSleep = timerSleep
        highestUnlockedLevel = max(UserDefaults.standard.integer(forKey: Self.progressKey), 0)
    }

    deinit {
        transitionTask?.cancel()
        timerTask?.cancel()
        prefetchTask?.cancel()
        loadingTasks.values.forEach { $0.cancel() }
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

            loadingTasks.values.forEach { $0.cancel() }
            prefetchTask?.cancel()
            levelIdentifiers = catalog.levels.map(\.id)
            levelDifficulties = catalog.levels.map(\.difficulty)
            loadedLevels = [:]
            loadingTasks = [:]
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
        } catch NetworkError.cancelled {
            return
        } catch {
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    func restart() {
        guard let level = loadedLevels[selectedLevelIndex] else { return }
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

    func difficulty(forLevelAt index: Int) -> ShelfSortDifficulty {
        guard levelDifficulties.indices.contains(index) else { return .easy }
        return levelDifficulties[index]
    }

    private func configuredBoard(
        for board: ShelfSortBoard,
        difficulty: ShelfSortDifficulty,
        levelIndex: Int
    ) -> ShelfSortBoard {
        guard difficulty == .superHard, board.rows.count >= 4 else { return board }

        var result = board
        for row in result.rows.indices where row >= 3 {
            let hiddenColumns = [2, 8].filter { result.rows[row].indices.contains($0) }
            let hiddenItems = hiddenColumns.flatMap { result.rows[row][$0].layers }
            hiddenColumns.forEach { result.rows[row][$0].layers.removeAll() }

            var remainingItems = hiddenItems
            let destinations = visibleDestinations(in: result, cubbyRow: row)
            let orderedDestinations = destinations.filter {
                result.rows[$0.row][$0.column].isEmpty
            } + destinations.filter {
                !result.rows[$0.row][$0.column].isEmpty
            }
            for position in orderedDestinations where !remainingItems.isEmpty {
                let capacity = ShelfSortRules.maximumItemsPerSlot
                    - result.rows[position.row][position.column].layers.count
                guard capacity > 0 else { continue }
                let movedCount = min(capacity, remainingItems.count)
                result.rows[position.row][position.column].layers.append(
                    contentsOf: remainingItems.prefix(movedCount)
                )
                remainingItems.removeFirst(movedCount)
            }

            assert(remainingItems.isEmpty, "Visible slots must have enough capacity for cubby items.")
        }

        if levelIndex >= 8 {
            let lockPositions = populatedLockPositions(in: result, count: 3)
            for position in lockPositions {
                result.rows[position.row][position.column].state = .locked(unlockRowIndex: 2)
            }
        }
        return result
    }

    private func populatedLockPositions(
        in board: ShelfSortBoard,
        count: Int
    ) -> [ShelfSortSlotPosition] {
        let candidates = board.rows.indices.flatMap { row in
            board.rows[row].indices.compactMap { column -> ShelfSortSlotPosition? in
                let position = ShelfSortSlotPosition(row: row, column: column)
                guard isVisible(position, in: board), !board.rows[row][column].isEmpty else { return nil }
                return position
            }
        }
        var selected: [ShelfSortSlotPosition] = []

        for position in candidates where selected.count < count {
            guard let item = board.slot(at: position)?.front else { continue }
            let sameItemCount = selected.reduce(into: 0) { result, selectedPosition in
                if board.slot(at: selectedPosition)?.front == item { result += 1 }
            }
            guard sameItemCount < 2 else { continue }
            selected.append(position)
        }
        return selected
    }

    private func isVisible(_ position: ShelfSortSlotPosition, in board: ShelfSortBoard) -> Bool {
        guard board.slot(at: position) != nil else { return false }
        return position.row < 3 || (position.column != 2 && position.column != 8)
    }

    private func visibleDestinations(
        in board: ShelfSortBoard,
        cubbyRow: Int
    ) -> [ShelfSortSlotPosition] {
        let preferredColumns = [0, 1, 6, 7, 3, 4, 5]
        let sameRow = preferredColumns.compactMap { column -> ShelfSortSlotPosition? in
            guard board.rows[cubbyRow].indices.contains(column) else { return nil }
            return ShelfSortSlotPosition(row: cubbyRow, column: column)
        }
        let otherRows = board.rows.indices
            .filter { $0 != cubbyRow }
            .flatMap { row in
                board.rows[row].indices.map { ShelfSortSlotPosition(row: row, column: $0) }
            }
        return sameRow + otherRows
    }

    private func configuredShelfLayouts(
        board: ShelfSortBoard,
        at index: Int
    ) -> [ShelfSortShelfLayout] {
        let columns = board.rows.map(\.count).max() ?? 0
        let layouts = ShelfSortShelfLayout.grid(rows: board.rows.count, columns: columns)
        let patterns: [[ShelfSortShelfStyle]] = [
            [.compartment, .compartment, .displayLedge],
            [.arched, .compartment, .arched],
            [.floating, .displayLedge, .floating],
            [.marketCrate, .compartment, .marketCrate],
            [.arched, .floating, .displayLedge],
            [.marketCrate, .arched, .marketCrate],
        ]
        let pattern = patterns[index % patterns.count]

        return layouts.map { layout in
            let row = layout.rowRange.lowerBound
            let shelf = layout.columnRange.lowerBound / ShelfSortRules.slotsPerShelf
            let style: ShelfSortShelfStyle
            if difficulty(forLevelAt: index) == .superHard,
               row >= 3,
               shelf == 0 || shelf == 2 {
                style = .cubbies
            } else {
                style = pattern[(row + shelf) % pattern.count]
            }
            return ShelfSortShelfLayout(
                id: layout.id,
                rowRange: layout.rowRange,
                columnRange: layout.columnRange,
                style: style
            )
        }
    }

    private func level(at index: Int) async throws -> ShelfSortGeneratedLevel {
        guard levelIdentifiers.indices.contains(index) else {
            throw ShelfSortBoardLoadingError.invalidLevel(index + 1)
        }
        if let level = loadedLevels[index] {
            return level
        }

        let task: Task<ShelfSortGeneratedLevel, Error>
        if let existingTask = loadingTasks[index] {
            task = existingTask
        } else {
            let levelIdentifier = levelIdentifiers[index]
            let boardProvider = self.boardProvider
            task = Task(priority: .userInitiated) {
                try await boardProvider.board(forLevel: levelIdentifier)
            }
            loadingTasks[index] = task
        }

        do {
            let level = try await task.value
            guard !Task.isCancelled else { throw CancellationError() }
            loadedLevels[index] = level
            loadingTasks[index] = nil
            return level
        } catch {
            loadingTasks[index] = nil
            throw error
        }
    }

    private func prefetchLevel(after index: Int) {
        let nextIndex = index + 1
        guard levelIdentifiers.indices.contains(nextIndex),
              loadedLevels[nextIndex] == nil,
              loadingTasks[nextIndex] == nil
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
        let difficulty = difficulty(forLevelAt: index)
        let presentedBoard = configuredBoard(
            for: level.board,
            difficulty: difficulty,
            levelIndex: index
        )
        selectedLevelIndex = index
        board = presentedBoard
        self.difficulty = difficulty
        shelfLayouts = configuredShelfLayouts(board: presentedBoard, at: index)
        moveCount = 0
        remainingTime = max(level.timeLimit, 0)
        isTimeExpired = remainingTime <= 0
        isPaused = false
        didCompleteLevel = false
        completedLevelIndex = nil
        lastUnlockedLevel = nil
        isResolving = false
        activeComboIndex = nil
        removedPositions = []
        completedMatchCount = 0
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
            let boardAfterRemoval = ShelfSortEngine.removeFrontItems(
                at: step.removed,
                from: board ?? finalBoard
            )
            completedMatchCount += 1
            board = ShelfSortEngine.unlockSlots(
                afterCompletedMatches: completedMatchCount,
                in: boardAfterRemoval
            )
            removedPositions = []
            if !reduceMotion { await sleep(80_000_000) }
        }

        guard !Task.isCancelled else { return }
        board = ShelfSortEngine.unlockSlots(
            afterCompletedMatches: completedMatchCount,
            in: finalBoard
        )
        isResolving = false
        activeComboIndex = nil
        if ShelfSortEngine.isWon(finalBoard) {
            stopTimer()
            completedLevelIndex = selectedLevelIndex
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
