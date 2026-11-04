import Foundation

public enum ShelfSortStarRating: Int, Codable, CaseIterable, Comparable, Sendable {
    case one = 1
    case two = 2
    case three = 3

    public static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
}

public enum ShelfSortFailureReason: String, Codable, CaseIterable, Sendable {
    case timeExpired
    case stuck
}

public enum ShelfSortGameMode: String, Codable, CaseIterable, Sendable {
    case campaign
    case daily
}

public struct ShelfSortCompletionResult: Codable, Equatable, Sendable {
    public let mode: ShelfSortGameMode
    public let contentID: String
    public let stars: ShelfSortStarRating
    public let elapsedTime: TimeInterval
    public let remainingTime: TimeInterval
    public let moves: Int
    public let completedAt: Date

    public init(
        mode: ShelfSortGameMode,
        contentID: String,
        stars: ShelfSortStarRating,
        elapsedTime: TimeInterval,
        remainingTime: TimeInterval,
        moves: Int,
        completedAt: Date = Date()
    ) {
        self.mode = mode
        self.contentID = contentID
        self.stars = stars
        self.elapsedTime = Self.nonnegativeFinite(elapsedTime)
        self.remainingTime = Self.nonnegativeFinite(remainingTime)
        self.moves = max(0, moves)
        self.completedAt = completedAt
    }

    private static func nonnegativeFinite(_ value: TimeInterval) -> TimeInterval {
        value.isFinite ? max(0, value) : 0
    }
}

public struct ShelfSortBestFlags: Codable, Equatable, Sendable {
    public let stars: Bool
    public let time: Bool
    public let moves: Bool

    public init(stars: Bool = false, time: Bool = false, moves: Bool = false) {
        self.stars = stars
        self.time = time
        self.moves = moves
    }
}

public struct ShelfSortLevelProgress: Codable, Equatable, Identifiable, Sendable {
    public var id: Int { levelID }
    public let levelID: Int
    public private(set) var bestStars: ShelfSortStarRating?
    public private(set) var bestElapsedTime: TimeInterval?
    public private(set) var bestMoves: Int?
    public private(set) var attempts: Int
    public private(set) var wins: Int
    public private(set) var losses: Int
    public private(set) var restarts: Int
    public private(set) var abandons: Int
    public private(set) var lastPlayedAt: Date?

    public init(
        levelID: Int,
        bestStars: ShelfSortStarRating? = nil,
        bestElapsedTime: TimeInterval? = nil,
        bestMoves: Int? = nil,
        attempts: Int = 0,
        wins: Int = 0,
        losses: Int = 0,
        restarts: Int = 0,
        abandons: Int = 0,
        lastPlayedAt: Date? = nil
    ) {
        self.levelID = levelID
        self.bestStars = bestStars
        self.bestElapsedTime = bestElapsedTime.flatMap(Self.nonnegativeFinite)
        self.bestMoves = bestMoves.map { max(0, $0) }
        self.attempts = max(0, attempts)
        self.wins = max(0, wins)
        self.losses = max(0, losses)
        self.restarts = max(0, restarts)
        self.abandons = max(0, abandons)
        self.lastPlayedAt = lastPlayedAt
    }

    public mutating func recordAttempt(at date: Date) {
        attempts += 1
        lastPlayedAt = max(lastPlayedAt ?? date, date)
    }

    public mutating func recordRestart(at date: Date) {
        restarts += 1
        recordAttempt(at: date)
    }

    public mutating func recordFailure(at date: Date) {
        losses += 1
        lastPlayedAt = max(lastPlayedAt ?? date, date)
    }

    public mutating func recordAbandon(at date: Date) {
        abandons += 1
        lastPlayedAt = max(lastPlayedAt ?? date, date)
    }

    public mutating func recordCompletion(_ result: ShelfSortCompletionResult) -> ShelfSortBestFlags {
        let flags = ShelfSortBestFlags(
            stars: bestStars.map { result.stars > $0 } ?? true,
            time: bestElapsedTime.map { result.elapsedTime < $0 } ?? true,
            moves: bestMoves.map { result.moves < $0 } ?? true
        )
        if flags.stars { bestStars = result.stars }
        if flags.time { bestElapsedTime = result.elapsedTime }
        if flags.moves { bestMoves = result.moves }
        wins += 1
        lastPlayedAt = max(lastPlayedAt ?? result.completedAt, result.completedAt)
        return flags
    }

    public func merging(_ other: Self) -> Self {
        guard levelID == other.levelID else { return self }
        return Self(
            levelID: levelID,
            bestStars: Self.maximum(bestStars, other.bestStars),
            bestElapsedTime: Self.minimum(bestElapsedTime, other.bestElapsedTime),
            bestMoves: Self.minimum(bestMoves, other.bestMoves),
            attempts: attempts + other.attempts,
            wins: wins + other.wins,
            losses: losses + other.losses,
            restarts: restarts + other.restarts,
            abandons: abandons + other.abandons,
            lastPlayedAt: Self.maximum(lastPlayedAt, other.lastPlayedAt)
        )
    }

    private static func nonnegativeFinite(_ value: TimeInterval) -> TimeInterval? {
        value.isFinite && value >= 0 ? value : nil
    }

    private static func maximum<T: Comparable>(_ lhs: T?, _ rhs: T?) -> T? {
        switch (lhs, rhs) {
        case let (lhs?, rhs?): return max(lhs, rhs)
        case let (value?, nil), let (nil, value?): return value
        case (nil, nil): return nil
        }
    }

    private static func minimum<T: Comparable>(_ lhs: T?, _ rhs: T?) -> T? {
        switch (lhs, rhs) {
        case let (lhs?, rhs?): return min(lhs, rhs)
        case let (value?, nil), let (nil, value?): return value
        case (nil, nil): return nil
        }
    }
}

public struct ShelfSortDailyProgress: Codable, Equatable, Identifiable, Sendable {
    public var id: String { challengeID }
    public let challengeID: String
    public let challengeDay: String
    public private(set) var bestStars: ShelfSortStarRating?
    public private(set) var bestElapsedTime: TimeInterval?
    public private(set) var bestMoves: Int?
    public private(set) var attempts: Int
    public private(set) var wins: Int

    public init(
        challengeID: String,
        challengeDay: String,
        bestStars: ShelfSortStarRating? = nil,
        bestElapsedTime: TimeInterval? = nil,
        bestMoves: Int? = nil,
        attempts: Int = 0,
        wins: Int = 0
    ) {
        self.challengeID = challengeID
        self.challengeDay = challengeDay
        self.bestStars = bestStars
        self.bestElapsedTime = bestElapsedTime
        self.bestMoves = bestMoves
        self.attempts = max(0, attempts)
        self.wins = max(0, wins)
    }

    public mutating func recordAttempt() { attempts += 1 }

    public mutating func recordCompletion(_ result: ShelfSortCompletionResult) -> ShelfSortBestFlags {
        let flags = ShelfSortBestFlags(
            stars: bestStars.map { result.stars > $0 } ?? true,
            time: bestElapsedTime.map { result.elapsedTime < $0 } ?? true,
            moves: bestMoves.map { result.moves < $0 } ?? true
        )
        if flags.stars { bestStars = result.stars }
        if flags.time { bestElapsedTime = result.elapsedTime }
        if flags.moves { bestMoves = result.moves }
        wins += 1
        return flags
    }

    public func merging(_ other: Self) -> Self {
        guard challengeID == other.challengeID else { return self }
        return Self(
            challengeID: challengeID,
            challengeDay: max(challengeDay, other.challengeDay),
            bestStars: Self.maximum(bestStars, other.bestStars),
            bestElapsedTime: Self.minimum(bestElapsedTime, other.bestElapsedTime),
            bestMoves: Self.minimum(bestMoves, other.bestMoves),
            attempts: attempts + other.attempts,
            wins: wins + other.wins
        )
    }

    private static func maximum<T: Comparable>(_ lhs: T?, _ rhs: T?) -> T? {
        [lhs, rhs].compactMap { $0 }.max()
    }

    private static func minimum<T: Comparable>(_ lhs: T?, _ rhs: T?) -> T? {
        [lhs, rhs].compactMap { $0 }.min()
    }
}

public struct ShelfSortProgression: Codable, Equatable, Sendable {
    public static let currentSchemaVersion = 1

    public var schemaVersion: Int
    public var unlockedLevelIDs: Set<Int>
    public var lastSelectedLevelID: Int?
    public var levels: [ShelfSortLevelProgress]
    public var dailyChallenges: [ShelfSortDailyProgress]

    public init(
        schemaVersion: Int = Self.currentSchemaVersion,
        unlockedLevelIDs: Set<Int> = [],
        lastSelectedLevelID: Int? = nil,
        levels: [ShelfSortLevelProgress] = [],
        dailyChallenges: [ShelfSortDailyProgress] = []
    ) {
        self.schemaVersion = schemaVersion
        self.unlockedLevelIDs = unlockedLevelIDs
        self.lastSelectedLevelID = lastSelectedLevelID
        self.levels = Self.mergedLevels(levels)
        self.dailyChallenges = Self.mergedDailyChallenges(dailyChallenges)
    }

    public var totalStars: Int {
        levels.reduce(0) { $0 + ($1.bestStars?.rawValue ?? 0) }
    }

    public func progress(for levelID: Int) -> ShelfSortLevelProgress? {
        levels.first { $0.levelID == levelID }
    }

    public func isChapterUnlocked(_ chapter: ShelfSortChapter) -> Bool {
        totalStars >= chapter.requiredTotalStars
    }

    /// Combines independent update batches. Counters are added while best results are merged by level ID.
    public func merging(_ other: Self) -> Self {
        Self(
            schemaVersion: max(schemaVersion, other.schemaVersion),
            unlockedLevelIDs: unlockedLevelIDs.union(other.unlockedLevelIDs),
            lastSelectedLevelID: other.lastSelectedLevelID ?? lastSelectedLevelID,
            levels: levels + other.levels,
            dailyChallenges: dailyChallenges + other.dailyChallenges
        )
    }

    private static func mergedLevels(_ levels: [ShelfSortLevelProgress]) -> [ShelfSortLevelProgress] {
        var byID = [Int: ShelfSortLevelProgress]()
        for level in levels {
            byID[level.levelID] = byID[level.levelID]?.merging(level) ?? level
        }
        return byID.values.sorted { $0.levelID < $1.levelID }
    }

    private static func mergedDailyChallenges(
        _ challenges: [ShelfSortDailyProgress]
    ) -> [ShelfSortDailyProgress] {
        var byID = [String: ShelfSortDailyProgress]()
        for challenge in challenges {
            byID[challenge.challengeID] = byID[challenge.challengeID]?.merging(challenge) ?? challenge
        }
        return byID.values.sorted { $0.challengeID < $1.challengeID }
    }
}

public struct ShelfSortProgressionUpdate: Codable, Equatable, Sendable {
    public let progression: ShelfSortProgression
    public let best: ShelfSortBestFlags

    public init(progression: ShelfSortProgression, best: ShelfSortBestFlags = .init()) {
        self.progression = progression
        self.best = best
    }
}

public enum ShelfSortScoring {
    public static func stars(
        remainingTime: TimeInterval,
        timeLimit: TimeInterval,
        moves: Int,
        thresholds: ShelfSortStarThresholds
    ) -> ShelfSortStarRating {
        let safeLimit = timeLimit.isFinite ? max(0, timeLimit) : 0
        let safeRemaining = remainingTime.isFinite ? min(max(0, remainingTime), safeLimit) : 0
        let safeMoves = max(0, moves)
        let ratio = safeLimit > 0 ? safeRemaining / safeLimit : 0

        if ratio >= thresholds.threeStarsTimeRatio,
           thresholds.threeStarsMaximumMoves.map({ safeMoves <= $0 }) ?? true {
            return .three
        }
        if ratio >= thresholds.twoStarsTimeRatio,
           thresholds.twoStarsMaximumMoves.map({ safeMoves <= $0 }) ?? true {
            return .two
        }
        return .one
    }
}

public protocol ShelfSortProgressionRepository: Sendable {
    func load(campaignLevelIDs: [Int]) async throws -> ShelfSortProgression
    func selectCampaignLevel(id: Int, campaignLevelIDs: [Int]) async throws -> ShelfSortProgression
    func recordCampaignAttempt(levelID: Int, at date: Date) async throws -> ShelfSortProgression
    func recordCampaignRestart(levelID: Int, at date: Date) async throws -> ShelfSortProgression
    func recordCampaignFailure(
        levelID: Int,
        reason: ShelfSortFailureReason,
        at date: Date
    ) async throws -> ShelfSortProgression
    func recordCampaignAbandon(levelID: Int, at date: Date) async throws -> ShelfSortProgression
    func recordCampaignCompletion(
        _ result: ShelfSortCompletionResult,
        levelID: Int,
        unlockLevelID: Int?,
        campaignLevelIDs: [Int]
    ) async throws -> ShelfSortProgressionUpdate
    func recordDailyAttempt(challengeID: String, challengeDay: String) async throws -> ShelfSortProgression
    func recordDailyCompletion(
        _ result: ShelfSortCompletionResult,
        challengeID: String,
        challengeDay: String
    ) async throws -> ShelfSortProgressionUpdate
}

public struct ShelfSortDailyChallenge: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let challengeDay: String
    public let title: String?
    public let level: ShelfSortGeneratedLevel
    public let starThresholds: ShelfSortStarThresholds

    public init(
        id: String,
        challengeDay: String,
        title: String? = nil,
        level: ShelfSortGeneratedLevel,
        starThresholds: ShelfSortStarThresholds
    ) {
        self.id = id
        self.challengeDay = challengeDay
        self.title = title
        self.level = level
        self.starThresholds = starThresholds
    }
}

public protocol ShelfSortDailyChallengeProviding: Sendable {
    func currentChallenge() async throws -> ShelfSortDailyChallenge
}

public enum ShelfSortDailyChallengeError: Error, Equatable, Sendable {
    case unavailable
    case staleCache
    case invalidChallenge(String)
}
