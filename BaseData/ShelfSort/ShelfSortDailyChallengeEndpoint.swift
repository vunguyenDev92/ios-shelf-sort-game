import BaseCore
import Foundation

public struct ShelfSortDailyChallengeEndpoint: NetworkEndpoint {
    public typealias Response = [ShelfSortDailyChallengeResponse]

    public var method: HTTPMethod { .post }
    public var path: String { "rest/v1/rpc/get_current_shelf_sort_daily_challenge" }
    public var body: HTTPBody? { HTTPBody(data: Data("{}".utf8), contentType: "application/json") }
    public var isIdempotent: Bool { true }

    public init() {}
}

public struct ShelfSortDailyChallengeResponse: Codable, Equatable, Sendable {
    public let id: String
    public let challengeDate: String
    public let title: String?
    public let levelNumber: Int
    public let seed: Int64
    public let board: ShelfSortBoard
    public let solutionLength: Int
    public let generatorVersion: Int
    public let timeLimit: TimeInterval
    public let difficulty: ShelfSortDifficulty?
    public let shelfLayouts: [ShelfSortShelfLayout]?
    public let threeStarsTimeRatio: Double
    public let twoStarsTimeRatio: Double
    public let threeStarsMaximumMoves: Int?
    public let twoStarsMaximumMoves: Int?

    public init(
        id: String,
        challengeDate: String,
        title: String? = nil,
        levelNumber: Int,
        seed: Int64,
        board: ShelfSortBoard,
        solutionLength: Int,
        generatorVersion: Int,
        timeLimit: TimeInterval,
        difficulty: ShelfSortDifficulty?,
        shelfLayouts: [ShelfSortShelfLayout]?,
        threeStarsTimeRatio: Double,
        twoStarsTimeRatio: Double,
        threeStarsMaximumMoves: Int?,
        twoStarsMaximumMoves: Int?
    ) {
        self.id = id
        self.challengeDate = challengeDate
        self.title = title
        self.levelNumber = levelNumber
        self.seed = seed
        self.board = board
        self.solutionLength = solutionLength
        self.generatorVersion = generatorVersion
        self.timeLimit = timeLimit
        self.difficulty = difficulty
        self.shelfLayouts = shelfLayouts
        self.threeStarsTimeRatio = threeStarsTimeRatio
        self.twoStarsTimeRatio = twoStarsTimeRatio
        self.threeStarsMaximumMoves = threeStarsMaximumMoves
        self.twoStarsMaximumMoves = twoStarsMaximumMoves
    }

    enum CodingKeys: String, CodingKey {
        case id
        case challengeDate = "challenge_date"
        case title
        case levelNumber = "level_number"
        case seed
        case board
        case solutionLength = "solution_length"
        case generatorVersion = "generator_version"
        case timeLimit = "time_limit"
        case difficulty
        case shelfLayouts = "shelf_layouts"
        case threeStarsTimeRatio = "three_stars_time_ratio"
        case twoStarsTimeRatio = "two_stars_time_ratio"
        case threeStarsMaximumMoves = "three_stars_maximum_moves"
        case twoStarsMaximumMoves = "two_stars_maximum_moves"
    }
}
