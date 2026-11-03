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
    public static let visibleItemsPerShelf = 3
    public static let hiddenItemsPerVisibleItem = 2
    public static let maximumItemsPerSlot = 1 + hiddenItemsPerVisibleItem
    public static let hiddenItemsPerShelf = visibleItemsPerShelf * hiddenItemsPerVisibleItem
    public static let maximumItemsPerShelf = visibleItemsPerShelf + hiddenItemsPerShelf
    public static let shelvesPerRow = 3
    public static let slotsPerShelf = visibleItemsPerShelf
    public static let slotsPerRow = shelvesPerRow * slotsPerShelf
}

public enum ShelfSortDifficulty: String, Codable, CaseIterable, Sendable {
    case easy
    case hard
    case superHard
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

public enum ShelfSortShelfStyle: String, Codable, CaseIterable, Sendable {
    case compartment
    case displayLedge
    case cubbies
    case arched
    case floating
    case marketCrate
}

public struct ShelfSortShelfID: RawRepresentable, Hashable, Codable, Sendable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public init(_ rawValue: String) {
        self.rawValue = rawValue
    }
}

public struct ShelfSortShelfLayout: Codable, Equatable, Identifiable, Sendable {
    private enum CodingKeys: String, CodingKey {
        case id
        case rowStart
        case rowEnd
        case columnStart
        case columnEnd
        case style
    }

    public let id: ShelfSortShelfID
    public let style: ShelfSortShelfStyle
    public let rowRange: Range<Int>
    public let columnRange: Range<Int>

    public init(
        id: ShelfSortShelfID,
        rowRange: Range<Int>,
        columnRange: Range<Int>,
        style: ShelfSortShelfStyle = .compartment
    ) {
        self.id = id
        self.style = style
        self.rowRange = rowRange
        self.columnRange = columnRange
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let rowStart = try container.decode(Int.self, forKey: .rowStart)
        let rowEnd = try container.decode(Int.self, forKey: .rowEnd)
        let columnStart = try container.decode(Int.self, forKey: .columnStart)
        let columnEnd = try container.decode(Int.self, forKey: .columnEnd)
        guard rowStart < rowEnd, columnStart < columnEnd else {
            throw DecodingError.dataCorruptedError(
                forKey: .rowStart,
                in: container,
                debugDescription: "Shelf layout ranges must be non-empty."
            )
        }
        id = try container.decode(ShelfSortShelfID.self, forKey: .id)
        style = try container.decodeIfPresent(ShelfSortShelfStyle.self, forKey: .style) ?? .compartment
        rowRange = rowStart..<rowEnd
        columnRange = columnStart..<columnEnd
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(style, forKey: .style)
        try container.encode(rowRange.lowerBound, forKey: .rowStart)
        try container.encode(rowRange.upperBound, forKey: .rowEnd)
        try container.encode(columnRange.lowerBound, forKey: .columnStart)
        try container.encode(columnRange.upperBound, forKey: .columnEnd)
    }

    public var rowCount: Int { rowRange.count }
    public var columnCount: Int { columnRange.count }

    public func contains(_ position: ShelfSortSlotPosition) -> Bool {
        rowRange.contains(position.row) && columnRange.contains(position.column)
    }

    public static func grid(
        rows: Int,
        columns: Int,
        rowsPerShelf: Int = 1,
        columnsPerShelf: Int = ShelfSortRules.slotsPerShelf
    ) -> [ShelfSortShelfLayout] {
        guard rows > 0, columns > 0, rowsPerShelf > 0, columnsPerShelf > 0 else { return [] }

        return stride(from: 0, to: rows, by: rowsPerShelf).flatMap { rowStart in
            stride(from: 0, to: columns, by: columnsPerShelf).map { columnStart in
                ShelfSortShelfLayout(
                    id: ShelfSortShelfID("shelf-r\(rowStart)-c\(columnStart)"),
                    rowRange: rowStart..<min(rowStart + rowsPerShelf, rows),
                    columnRange: columnStart..<min(columnStart + columnsPerShelf, columns),
                    style: defaultStyle(forRowStart: rowStart, rowCount: rows)
                )
            }
        }
    }

    private static func defaultStyle(forRowStart rowStart: Int, rowCount: Int) -> ShelfSortShelfStyle {
        switch rowStart {
        case 0, 1: return .compartment
        case 2: return .displayLedge
        default: return .cubbies
        }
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
    private enum CodingKeys: String, CodingKey {
        case id
        case difficulty
        case rows
        case columns
        case itemTypes
        case setsPerType
        case emptySlots
        case maxDepth
        case timeLimit
        case starThresholds
        case shelfLayouts
        case seed
    }

    public let id: Int
    public let difficulty: ShelfSortDifficulty
    public let rows: Int
    public let columns: Int
    public let itemTypes: [ShelfSortItemType]
    public let setsPerType: Int
    public let emptySlots: Int
    public let maxDepth: Int
    public let timeLimit: TimeInterval
    public let starThresholds: ShelfSortStarThresholds
    public let shelfLayouts: [ShelfSortShelfLayout]
    public let seed: UInt64

    public init(
        id: Int,
        difficulty: ShelfSortDifficulty = .easy,
        rows: Int,
        columns: Int,
        itemTypes: [ShelfSortItemType],
        setsPerType: Int,
        emptySlots: Int,
        maxDepth: Int,
        timeLimit: TimeInterval,
        starThresholds: ShelfSortStarThresholds = .init(),
        shelfLayouts: [ShelfSortShelfLayout]? = nil,
        seed: UInt64
    ) {
        self.id = id
        self.difficulty = difficulty
        self.rows = rows
        self.columns = columns
        self.itemTypes = itemTypes
        self.setsPerType = setsPerType
        self.emptySlots = emptySlots
        self.maxDepth = maxDepth
        self.timeLimit = timeLimit
        self.starThresholds = starThresholds
        self.shelfLayouts = shelfLayouts ?? ShelfSortShelfLayout.grid(rows: rows, columns: columns)
        self.seed = seed
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        difficulty = try container.decodeIfPresent(ShelfSortDifficulty.self, forKey: .difficulty) ?? .easy
        rows = try container.decode(Int.self, forKey: .rows)
        columns = try container.decode(Int.self, forKey: .columns)
        itemTypes = try container.decode([ShelfSortItemType].self, forKey: .itemTypes)
        setsPerType = try container.decode(Int.self, forKey: .setsPerType)
        emptySlots = try container.decode(Int.self, forKey: .emptySlots)
        maxDepth = try container.decode(Int.self, forKey: .maxDepth)
        timeLimit = try container.decode(TimeInterval.self, forKey: .timeLimit)
        starThresholds = try container.decode(ShelfSortStarThresholds.self, forKey: .starThresholds)
        shelfLayouts = try container.decodeIfPresent([ShelfSortShelfLayout].self, forKey: .shelfLayouts)
            ?? ShelfSortShelfLayout.grid(rows: rows, columns: columns)
        seed = try container.decode(UInt64.self, forKey: .seed)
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

public enum ShelfSortGenerationError: Error, Equatable, Sendable {
    case invalidConfiguration(String)
    case unableToGenerateSolvableLevel
}
