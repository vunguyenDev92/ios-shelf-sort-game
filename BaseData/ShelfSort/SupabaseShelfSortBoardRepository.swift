import BaseCore
import Foundation

public actor SupabaseShelfSortBoardRepository: ShelfSortBoardProviding {
    private let client: any NetworkClient
    private let cache: any DataCaching
    private let cacheExpiration: CacheExpiration
    private var memory: [Int: ShelfSortGeneratedLevel] = [:]
    private var requests: [Int: Task<ShelfSortGeneratedLevel, Error>] = [:]

    public init(
        client: any NetworkClient,
        cache: any DataCaching,
        cacheExpiration: CacheExpiration = .after(7 * 24 * 60 * 60)
    ) {
        self.client = client
        self.cache = cache
        self.cacheExpiration = cacheExpiration
    }

    public func board(forLevel level: Int) async throws -> ShelfSortGeneratedLevel {
        guard level > 0 else { throw ShelfSortBoardLoadingError.invalidLevel(level) }
        if let board = memory[level] { return board }

        let key = cacheKey(for: level)
        if let cached = try? await cache.value(for: key) {
            memory[level] = cached
            return cached
        }

        if let request = requests[level] {
            return try await request.value
        }

        let client = self.client
        let request = Task<ShelfSortGeneratedLevel, Error> {
            do {
                return try await Self.fetch(level: level, client: client)
            } catch ShelfSortBoardLoadingError.unavailable where level >= 9 {
                return try Self.fallbackLevel(level)
            }
        }
        requests[level] = request

        do {
            let board = try await request.value
            requests[level] = nil
            memory[level] = board
            try? await cache.insert(board, for: key, expiration: cacheExpiration)
            return board
        } catch {
            requests[level] = nil
            throw error
        }
    }

    private func cacheKey(for level: Int) -> CacheKey<ShelfSortGeneratedLevel> {
        CacheKey("shelf-sort.board.v7.level-\(level)")
    }

    private static func fetch(
        level: Int,
        client: any NetworkClient
    ) async throws -> ShelfSortGeneratedLevel {
        let endpoint = try ShelfSortBoardEndpoint(level: level)
        let rows = try await client.send(endpoint)
        guard let row = rows.first else {
            throw ShelfSortBoardLoadingError.unavailable(level)
        }
        guard row.levelNumber == level else {
            throw ShelfSortBoardLoadingError.invalidResponse(
                "Expected level \(level), received level \(row.levelNumber)."
            )
        }
        guard row.seed >= 0 else {
            throw ShelfSortBoardLoadingError.invalidResponse("The generation seed is negative.")
        }
        guard row.solutionLength >= 0, row.generatorVersion > 0, row.timeLimit > 0 else {
            throw ShelfSortBoardLoadingError.invalidResponse("The board metadata is out of range.")
        }
        let board = expandedLegacyBoard(row.board, level: level)
        guard !board.rows.isEmpty,
              let columnCount = board.rows.first?.count,
              columnCount > 0,
              board.rows.allSatisfy({ $0.count == columnCount }),
              board.rows.flatMap({ $0 }).allSatisfy({
                  $0.layers.count <= ShelfSortRules.maximumItemsPerSlot
              })
        else {
            throw ShelfSortBoardLoadingError.invalidResponse("The board layout is invalid.")
        }

        return ShelfSortGeneratedLevel(
            board: board,
            solutionLength: row.solutionLength,
            generationSeed: UInt64(row.seed),
            generatorVersion: row.generatorVersion,
            timeLimit: row.timeLimit,
            difficulty: row.difficulty ?? .easy,
            shelfLayouts: row.shelfLayouts ?? []
        )
    }

    private static func fallbackLevel(_ level: Int) throws -> ShelfSortGeneratedLevel {
        let itemTypes: [ShelfSortItemType]
        let rows: Int
        let setsPerType: Int
        let timeLimit: TimeInterval

        switch level {
        case 9:
            itemTypes = [.apple, .milk, .bread, .cheese, .fish]
            rows = 4
            setsPerType = 2
            timeLimit = 260
        case 10:
            itemTypes = [.apple, .milk, .bread, .cheese, .fish, .carrot]
            rows = 4
            setsPerType = 2
            timeLimit = 285
        case 11:
            itemTypes = ShelfSortItemType.allCases
            rows = 4
            setsPerType = 2
            timeLimit = 310
        case 12:
            itemTypes = ShelfSortItemType.allCases
            rows = 5
            setsPerType = 3
            timeLimit = 360
        default:
            throw ShelfSortBoardLoadingError.unavailable(level)
        }

        let columns = ShelfSortRules.slotsPerRow
        let itemsPerType = setsPerType * 3
        let itemPool = (0..<itemsPerType).flatMap { copyIndex in
            let offset = (copyIndex + level) % itemTypes.count
            return (0..<itemTypes.count).map { itemTypes[($0 + offset) % itemTypes.count] }
        }
        var slots = Array(
            repeating: ShelfSortSlot(layers: []),
            count: rows * columns
        )
        let workspaceStart = (level % rows) * columns
        let workspacePositions = Set(workspaceStart..<(workspaceStart + 3))
        let availablePositions = slots.indices.filter { !workspacePositions.contains($0) }
        let requestedFilledSlots: Int
        switch level {
        case 9: requestedFilledSlots = 18
        case 10: requestedFilledSlots = 18
        case 11: requestedFilledSlots = 21
        case 12: requestedFilledSlots = 27
        default: requestedFilledSlots = itemPool.count
        }
        let filledPositions = Array(availablePositions.prefix(min(requestedFilledSlots, itemPool.count)))
        guard !filledPositions.isEmpty else {
            throw ShelfSortBoardLoadingError.unavailable(level)
        }

        for (index, item) in itemPool.enumerated() {
            let position = filledPositions[index % filledPositions.count]
            slots[position].layers.append(item)
        }
        let boardRows = (0..<rows).map { row in
            Array(slots[(row * columns)..<((row + 1) * columns)])
        }
        return ShelfSortGeneratedLevel(
            board: ShelfSortBoard(rows: boardRows),
            solutionLength: itemPool.count,
            generationSeed: UInt64(level * 101),
            generatorVersion: 2,
            timeLimit: timeLimit,
            difficulty: level == 9 ? .hard : .superHard
        )
    }

    private static func expandedLegacyBoard(_ board: ShelfSortBoard, level: Int) -> ShelfSortBoard {
        guard board.rows.allSatisfy({ $0.count == 6 }) else { return board }

        var rows = board.rows
        let movableItems = centerShelfItems(for: level, rows: rows)
        for position in movableItems.positions {
            rows[position.row][position.column].layers.removeFirst()
        }

        var itemIndex = 0
        return ShelfSortBoard(rows: rows.map { row in
            let centerSlots = (0..<ShelfSortRules.slotsPerShelf).map { _ -> ShelfSortSlot in
                guard itemIndex < movableItems.items.count else { return ShelfSortSlot(layers: []) }
                defer { itemIndex += 1 }
                return ShelfSortSlot(layers: [movableItems.items[itemIndex]])
            }
            return Array(row.prefix(3)) + centerSlots + Array(row.suffix(3))
        })
    }

    private static func centerShelfItems(
        for level: Int,
        rows: [[ShelfSortSlot]]
    ) -> (items: [ShelfSortItemType], positions: [ShelfSortSlotPosition]) {
        guard level >= 7 else { return ([], []) }

        var positions: [ShelfSortSlotPosition] = []
        for row in rows.indices {
            for column in rows[row].indices where rows[row][column].front != nil {
                positions.append(.init(row: row, column: column))
            }
        }
        let requestedCount = min(rows.count * 2, positions.count)
        let selected = Array(positions.prefix(requestedCount))
        let items = selected.compactMap { rows[$0.row][$0.column].front }
        return (items, selected)
    }
}
