import BaseCore
import Foundation

public struct ShelfSortBoardEndpoint: NetworkEndpoint {
    public typealias Response = [ShelfSortBoardResponse]

    public let level: Int
    public let body: HTTPBody?

    public var method: HTTPMethod { .post }
    public var path: String { "rest/v1/rpc/get_shelf_sort_board" }
    public var isIdempotent: Bool { true }

    public init(level: Int) throws {
        self.level = level
        self.body = try .json(Request(requestedLevel: level))
    }

    private struct Request: Encodable {
        let requestedLevel: Int

        enum CodingKeys: String, CodingKey {
            case requestedLevel = "requested_level"
        }
    }
}

public struct ShelfSortBoardResponse: Decodable, Sendable {
    public let levelNumber: Int
    public let seed: Int64
    public let board: ShelfSortBoard
    public let solutionLength: Int
    public let generatorVersion: Int
    public let timeLimit: TimeInterval
    public let difficulty: ShelfSortDifficulty?
    public let shelfLayouts: [ShelfSortShelfLayout]?

    enum CodingKeys: String, CodingKey {
        case levelNumber = "level_number"
        case seed
        case board
        case solutionLength = "solution_length"
        case generatorVersion = "generator_version"
        case timeLimit = "time_limit"
        case difficulty
        case shelfLayouts = "shelf_layouts"
    }
}
