import BaseCore
import Foundation

public actor SupabaseShelfSortDailyChallengeRepository: ShelfSortDailyChallengeProviding {
    private static let cacheKey = CacheKey<ShelfSortDailyChallenge>("shelf-sort.daily.v1.current")

    private let client: any NetworkClient
    private let cache: any DataCaching
    private let now: @Sendable () -> Date
    private var request: Task<ShelfSortDailyChallenge, Error>?

    public init(
        client: any NetworkClient,
        cache: any DataCaching,
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.client = client
        self.cache = cache
        self.now = now
    }

    public func currentChallenge() async throws -> ShelfSortDailyChallenge {
        if let request { return try await request.value }

        let client = self.client
        let task = Task<ShelfSortDailyChallenge, Error> {
            let rows = try await client.send(ShelfSortDailyChallengeEndpoint())
            guard let row = rows.first else { throw ShelfSortDailyChallengeError.unavailable }
            return try Self.challenge(from: row)
        }
        request = task
        defer { request = nil }

        do {
            let challenge = try await task.value
            try? await cache.insert(challenge, for: Self.cacheKey, expiration: .never)
            return challenge
        } catch {
            guard let cached = try? await cache.value(for: Self.cacheKey),
                  cached.challengeDay == Self.utcDay(for: now()) else {
                throw error
            }
            return cached
        }
    }

    private static func challenge(
        from row: ShelfSortDailyChallengeResponse
    ) throws -> ShelfSortDailyChallenge {
        let thresholds = ShelfSortStarThresholds(
            threeStarsTimeRatio: row.threeStarsTimeRatio,
            twoStarsTimeRatio: row.twoStarsTimeRatio,
            threeStarsMaximumMoves: row.threeStarsMaximumMoves,
            twoStarsMaximumMoves: row.twoStarsMaximumMoves
        )
        guard row.threeStarsTimeRatio.isFinite,
              row.twoStarsTimeRatio.isFinite,
              (0...1).contains(row.threeStarsTimeRatio),
              (0...1).contains(row.twoStarsTimeRatio),
              row.threeStarsTimeRatio >= row.twoStarsTimeRatio,
              row.threeStarsMaximumMoves.map({ $0 > 0 }) ?? true,
              row.twoStarsMaximumMoves.map({ $0 > 0 }) ?? true,
              Self.moveThresholdsAreOrdered(thresholds) else {
            throw ShelfSortDailyChallengeError.invalidChallenge("The star thresholds are invalid.")
        }

        let level = try ShelfSortGeneratedLevelDecoder.decode(
            levelNumber: row.levelNumber,
            seed: row.seed,
            board: row.board,
            solutionLength: row.solutionLength,
            generatorVersion: row.generatorVersion,
            timeLimit: row.timeLimit,
            difficulty: row.difficulty,
            shelfLayouts: row.shelfLayouts
        )
        return ShelfSortDailyChallenge(
            id: row.id,
            challengeDay: row.challengeDate,
            title: row.title,
            level: level,
            starThresholds: thresholds
        )
    }

    private static func moveThresholdsAreOrdered(_ thresholds: ShelfSortStarThresholds) -> Bool {
        guard let three = thresholds.threeStarsMaximumMoves,
              let two = thresholds.twoStarsMaximumMoves else { return true }
        return three <= two
    }

    private static func utcDay(for date: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        return String(
            format: "%04d-%02d-%02d",
            components.year ?? 0,
            components.month ?? 0,
            components.day ?? 0
        )
    }
}
