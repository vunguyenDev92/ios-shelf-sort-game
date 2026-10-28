import Foundation

public enum ShelfSortEngine {
    public static func findMatches(in board: ShelfSortBoard) -> [ShelfSortSlotPosition] {
        var matches = Set<ShelfSortSlotPosition>()

        for rowIndex in board.rows.indices {
            var runStart = 0
            while runStart < board.rows[rowIndex].count {
                let startingSlot = board.rows[rowIndex][runStart]
                guard isMatchable(startingSlot), let runItem = startingSlot.front else {
                    runStart += 1
                    continue
                }

                var runEnd = runStart + 1
                while runEnd < board.rows[rowIndex].count,
                      isMatchable(board.rows[rowIndex][runEnd]),
                      board.rows[rowIndex][runEnd].front == runItem {
                    runEnd += 1
                }

                if runEnd - runStart >= 3 {
                    for column in runStart..<runEnd {
                        matches.insert(.init(row: rowIndex, column: column))
                    }
                }
                runStart = runEnd
            }
        }

        return matches.sorted(by: Self.positionSort)
    }

    public static func isValidMove(
        from source: ShelfSortSlotPosition,
        to target: ShelfSortSlotPosition,
        board: ShelfSortBoard
    ) -> Bool {
        guard source != target,
              let sourceSlot = board.slot(at: source),
              let targetSlot = board.slot(at: target),
              !sourceSlot.isEmpty,
              targetSlot.isEmpty,
              isMovable(sourceSlot),
              isMovable(targetSlot)
        else { return false }
        return true
    }

    public static func applyMove(
        _ move: ShelfSortMove,
        to board: ShelfSortBoard
    ) -> ShelfSortBoard {
        guard isValidMove(from: move.from, to: move.to, board: board),
              let item = board.slot(at: move.from)?.front
        else { return board }

        var result = board
        result.rows[move.from.row][move.from.column].layers.removeFirst()
        result.rows[move.to.row][move.to.column].layers.insert(item, at: 0)
        return result
    }

    public static func resolveChains(
        _ board: ShelfSortBoard
    ) -> (board: ShelfSortBoard, steps: [ShelfSortChainStep]) {
        var result = board
        var steps: [ShelfSortChainStep] = []
        var comboIndex = 1

        while true {
            let matches = findMatches(in: result)
            guard !matches.isEmpty else { return (result, steps) }
            result = removeFrontItems(at: matches, from: result)
            steps.append(.init(removed: matches, comboIndex: comboIndex))
            comboIndex += 1
        }
    }

    public static func removeFrontItems(
        at positions: [ShelfSortSlotPosition],
        from board: ShelfSortBoard
    ) -> ShelfSortBoard {
        var result = board
        for position in Set(positions) {
            guard result.slot(at: position)?.front != nil else { continue }
            result.rows[position.row][position.column].layers.removeFirst()
        }
        return result
    }

    public static func unlockSlots(
        afterCompletedMatches completedMatches: Int,
        in board: ShelfSortBoard
    ) -> ShelfSortBoard {
        var result = board
        for position in result.positions {
            guard case let .locked(unlockRowIndex) = result.rows[position.row][position.column].state,
                  completedMatches >= unlockRowIndex
            else { continue }
            result.rows[position.row][position.column].state = .normal
        }
        return result
    }

    public static func isWon(_ board: ShelfSortBoard) -> Bool {
        board.rows.allSatisfy { $0.allSatisfy(\.isEmpty) }
    }

    public static func isLost(_ board: ShelfSortBoard) -> Bool {
        !isWon(board) && !hasAnyValidMove(board)
    }

    public static func hasAnyValidMove(_ board: ShelfSortBoard) -> Bool {
        let emptyTargets = board.positions.filter { board.slot(at: $0)?.isEmpty == true }
        guard !emptyTargets.isEmpty else { return false }
        return board.positions.contains { source in
            emptyTargets.contains { target in isValidMove(from: source, to: target, board: board) }
        }
    }

    public static func itemCounts(in board: ShelfSortBoard) -> [ShelfSortItemType: Int] {
        board.rows.flatMap { $0 }.flatMap(\.layers).reduce(into: [:]) { counts, item in
            counts[item, default: 0] += 1
        }
    }

    public static func hasMultipleOfThreeItemCounts(_ board: ShelfSortBoard) -> Bool {
        itemCounts(in: board).values.allSatisfy { $0.isMultiple(of: 3) }
    }

    private static func isMovable(_ slot: ShelfSortSlot) -> Bool {
        if case .locked = slot.state { return false }
        return true
    }

    private static func isMatchable(_ slot: ShelfSortSlot) -> Bool {
        isMovable(slot)
    }

    private static func positionSort(
        _ lhs: ShelfSortSlotPosition,
        _ rhs: ShelfSortSlotPosition
    ) -> Bool {
        lhs.row == rhs.row ? lhs.column < rhs.column : lhs.row < rhs.row
    }
}
