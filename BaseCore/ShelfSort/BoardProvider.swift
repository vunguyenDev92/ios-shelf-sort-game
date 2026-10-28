import Foundation

public struct ShelfSortGeneratedLevel: Codable, Equatable, Sendable {
    public let board: ShelfSortBoard
    public let solutionLength: Int
    public let generationSeed: UInt64
    public let generatorVersion: Int
    public let timeLimit: TimeInterval
    public let difficulty: ShelfSortDifficulty
    public let shelfLayouts: [ShelfSortShelfLayout]

    public init(
        board: ShelfSortBoard,
        solutionLength: Int,
        generationSeed: UInt64,
        generatorVersion: Int,
        timeLimit: TimeInterval,
        difficulty: ShelfSortDifficulty = .easy,
        shelfLayouts: [ShelfSortShelfLayout] = []
    ) {
        self.board = board
        self.solutionLength = solutionLength
        self.generationSeed = generationSeed
        self.generatorVersion = generatorVersion
        self.timeLimit = timeLimit
        self.difficulty = difficulty
        self.shelfLayouts = shelfLayouts.isEmpty
            ? ShelfSortShelfLayout.grid(rows: board.rows.count, columns: board.rows.map(\.count).max() ?? 0)
            : shelfLayouts
    }
}

public protocol ShelfSortBoardProviding: Sendable {
    func board(forLevel level: Int) async throws -> ShelfSortGeneratedLevel
}

public enum ShelfSortBoardLoadingError: LocalizedError, Equatable, Sendable {
    case invalidLevel(Int)
    case unavailable(Int)
    case invalidResponse(String)

    public var errorDescription: String? {
        switch self {
        case let .invalidLevel(level):
            return "Shelf Sort level \(level) is invalid."
        case let .unavailable(level):
            return "Shelf Sort level \(level) is not available."
        case let .invalidResponse(reason):
            return "Shelf Sort returned invalid board data: \(reason)"
        }
    }
}
