import Foundation

public enum ShelfSortItemType: String, Codable, CaseIterable, Sendable {
    case apple
    case milk
    case bread
    case cheese
    case fish
    case carrot
    case egg
}

/// Rules shared by level generation and the gameplay presentation.
public enum ShelfSortRules {
    public static let maximumItemsPerShelf = 3
    public static let slotsPerShelf = 3
}

public struct ShelfSortSlotPosition: Hashable, Codable, Sendable {
    public let row: Int
    public let column: Int

    public init(row: Int, column: Int) {
        self.row = row
        self.column = column
    }
}

public enum ShelfSortSlotState: Codable, Equatable, Sendable {
    case normal
    case locked(unlockRowIndex: Int)
    case ice(hits: Int)
}

public struct ShelfSortSlot: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public var layers: [ShelfSortItemType]
    public var state: ShelfSortSlotState

    public init(
        id: UUID = UUID(),
        layers: [ShelfSortItemType],
        state: ShelfSortSlotState = .normal
    ) {
        self.id = id
        self.layers = layers
        self.state = state
    }

    public var front: ShelfSortItemType? { layers.first }
    public var isEmpty: Bool { layers.isEmpty }
}

public struct ShelfSortBoard: Codable, Equatable, Sendable {
    public var rows: [[ShelfSortSlot]]

    public init(rows: [[ShelfSortSlot]]) {
        self.rows = rows
    }

    public var positions: [ShelfSortSlotPosition] {
        rows.indices.flatMap { row in
            rows[row].indices.map { ShelfSortSlotPosition(row: row, column: $0) }
        }
    }

    public func slot(at position: ShelfSortSlotPosition) -> ShelfSortSlot? {
        guard rows.indices.contains(position.row), rows[position.row].indices.contains(position.column) else {
            return nil
        }
        return rows[position.row][position.column]
    }
}

public struct ShelfSortStarThresholds: Codable, Equatable, Sendable {
    public let threeStarsTimeRatio: Double
    public let twoStarsTimeRatio: Double
    public let threeStarsMaximumMoves: Int?
    public let twoStarsMaximumMoves: Int?

    public init(
        threeStarsTimeRatio: Double = 0.5,
        twoStarsTimeRatio: Double = 0.25,
        threeStarsMaximumMoves: Int? = nil,
        twoStarsMaximumMoves: Int? = nil
    ) {
        self.threeStarsTimeRatio = threeStarsTimeRatio
        self.twoStarsTimeRatio = twoStarsTimeRatio
        self.threeStarsMaximumMoves = threeStarsMaximumMoves
        self.twoStarsMaximumMoves = twoStarsMaximumMoves
    }
}

public struct ShelfSortLevelConfig: Codable, Equatable, Sendable {
    public let id: Int
    public let rows: Int
    public let columns: Int
    public let itemTypes: [ShelfSortItemType]
    public let setsPerType: Int
    public let emptySlots: Int
    public let maxDepth: Int
    public let timeLimit: TimeInterval
    public let starThresholds: ShelfSortStarThresholds
    public let seed: UInt64

    public init(
        id: Int,
        rows: Int,
        columns: Int,
        itemTypes: [ShelfSortItemType],
        setsPerType: Int,
        emptySlots: Int,
        maxDepth: Int,
        timeLimit: TimeInterval,
        starThresholds: ShelfSortStarThresholds = .init(),
        seed: UInt64
    ) {
        self.id = id
        self.rows = rows
        self.columns = columns
        self.itemTypes = itemTypes
        self.setsPerType = setsPerType
        self.emptySlots = emptySlots
        self.maxDepth = maxDepth
        self.timeLimit = timeLimit
        self.starThresholds = starThresholds
        self.seed = seed
    }
}

public struct ShelfSortMove: Hashable, Codable, Sendable {
    public let from: ShelfSortSlotPosition
    public let to: ShelfSortSlotPosition

    public init(from: ShelfSortSlotPosition, to: ShelfSortSlotPosition) {
        self.from = from
        self.to = to
    }
}

public struct ShelfSortChainStep: Equatable, Sendable {
    public let removed: [ShelfSortSlotPosition]
    public let comboIndex: Int

    public init(removed: [ShelfSortSlotPosition], comboIndex: Int) {
        self.removed = removed
        self.comboIndex = comboIndex
    }
}

public struct ShelfSortSolution: Equatable, Sendable {
    public let moves: [ShelfSortMove]
    public let nodesVisited: Int

    public init(moves: [ShelfSortMove], nodesVisited: Int) {
        self.moves = moves
        self.nodesVisited = nodesVisited
    }
}

public enum ShelfSortGenerationError: Error, Equatable, Sendable {
    case invalidConfiguration(String)
    case unableToGenerateSolvableLevel
}
