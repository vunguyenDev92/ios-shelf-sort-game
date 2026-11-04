import BaseCore
import Foundation

public actor UserDefaultsShelfSortProgressionRepository: ShelfSortProgressionRepository {
    private static let progressionKey = StorageKey<ShelfSortProgression>("progression.v1")
    private static let legacyKey = "shelfSort.highestUnlockedLevel"

    private let store: any KeyValueStoring
    private let legacyDefaults: UserDefaults
    private var progression: ShelfSortProgression?

    public init(
        store: any KeyValueStoring,
        legacyDefaults: UserDefaults = .standard
    ) {
        self.store = store
        self.legacyDefaults = legacyDefaults
    }

    public func load(campaignLevelIDs: [Int]) async throws -> ShelfSortProgression {
        let orderedIDs = Self.unique(campaignLevelIDs)
        guard let firstID = orderedIDs.first else {
            return ShelfSortProgression()
        }

        let stored = try await store.value(for: Self.progressionKey)
        if var loaded = progression ?? stored {
            loaded.unlockedLevelIDs.insert(firstID)
            if loaded.lastSelectedLevelID.map(loaded.unlockedLevelIDs.contains) != true ||
                loaded.lastSelectedLevelID.map(orderedIDs.contains) != true {
                loaded.lastSelectedLevelID = orderedIDs.last(where: loaded.unlockedLevelIDs.contains) ?? firstID
            }
            progression = loaded
            try await persist(loaded, campaignLevelIDs: orderedIDs)
            return loaded
        }

        let legacyIndex = (legacyDefaults.object(forKey: Self.legacyKey) as? NSNumber)?.intValue
        let migratedIndex = min(max(legacyIndex ?? 0, 0), orderedIDs.count - 1)
        let migrated = ShelfSortProgression(
            unlockedLevelIDs: Set(orderedIDs.prefix(migratedIndex + 1)),
            lastSelectedLevelID: orderedIDs[migratedIndex]
        )
        progression = migrated
        try await persist(migrated, campaignLevelIDs: orderedIDs)
        return migrated
    }

    public func selectCampaignLevel(
        id: Int,
        campaignLevelIDs: [Int]
    ) async throws -> ShelfSortProgression {
        var current = try await load(campaignLevelIDs: campaignLevelIDs)
        guard current.unlockedLevelIDs.contains(id), campaignLevelIDs.contains(id) else { return current }
        current.lastSelectedLevelID = id
        try await persist(current, campaignLevelIDs: campaignLevelIDs)
        return current
    }

    public func recordCampaignAttempt(levelID: Int, at date: Date) async throws -> ShelfSortProgression {
        try await mutateLevel(levelID: levelID) { $0.recordAttempt(at: date) }
    }

    public func recordCampaignRestart(levelID: Int, at date: Date) async throws -> ShelfSortProgression {
        try await mutateLevel(levelID: levelID) { $0.recordRestart(at: date) }
    }

    public func recordCampaignFailure(
        levelID: Int,
        reason: ShelfSortFailureReason,
        at date: Date
    ) async throws -> ShelfSortProgression {
        try await mutateLevel(levelID: levelID) { $0.recordFailure(at: date) }
    }

    public func recordCampaignAbandon(levelID: Int, at date: Date) async throws -> ShelfSortProgression {
        try await mutateLevel(levelID: levelID) { $0.recordAbandon(at: date) }
    }

    public func recordCampaignCompletion(
        _ result: ShelfSortCompletionResult,
        levelID: Int,
        unlockLevelID: Int?,
        campaignLevelIDs: [Int]
    ) async throws -> ShelfSortProgressionUpdate {
        var current = try await load(campaignLevelIDs: campaignLevelIDs)
        guard campaignLevelIDs.contains(levelID) else {
            throw StorageError.writeFailed(key: Self.progressionKey.name, reason: "Unknown campaign level ID.")
        }
        var level = current.progress(for: levelID) ?? ShelfSortLevelProgress(levelID: levelID)
        let best = level.recordCompletion(result)
        Self.upsert(level, in: &current.levels)
        if let unlockLevelID, campaignLevelIDs.contains(unlockLevelID) {
            current.unlockedLevelIDs.insert(unlockLevelID)
        }
        try await persist(current, campaignLevelIDs: campaignLevelIDs)
        return ShelfSortProgressionUpdate(progression: current, best: best)
    }

    public func recordDailyAttempt(
        challengeID: String,
        challengeDay: String
    ) async throws -> ShelfSortProgression {
        let stored = try await store.value(for: Self.progressionKey)
        var current = progression ?? stored ?? ShelfSortProgression()
        var daily = current.dailyChallenges.first(where: { $0.challengeID == challengeID })
            ?? ShelfSortDailyProgress(challengeID: challengeID, challengeDay: challengeDay)
        daily.recordAttempt()
        Self.upsert(daily, in: &current.dailyChallenges)
        try await persist(current, campaignLevelIDs: Array(current.unlockedLevelIDs))
        return current
    }

    public func recordDailyCompletion(
        _ result: ShelfSortCompletionResult,
        challengeID: String,
        challengeDay: String
    ) async throws -> ShelfSortProgressionUpdate {
        let stored = try await store.value(for: Self.progressionKey)
        var current = progression ?? stored ?? ShelfSortProgression()
        var daily = current.dailyChallenges.first(where: { $0.challengeID == challengeID })
            ?? ShelfSortDailyProgress(challengeID: challengeID, challengeDay: challengeDay)
        let best = daily.recordCompletion(result)
        Self.upsert(daily, in: &current.dailyChallenges)
        try await persist(current, campaignLevelIDs: Array(current.unlockedLevelIDs))
        return ShelfSortProgressionUpdate(progression: current, best: best)
    }

    private func mutateLevel(
        levelID: Int,
        mutation: (inout ShelfSortLevelProgress) -> Void
    ) async throws -> ShelfSortProgression {
        let stored = try await store.value(for: Self.progressionKey)
        var current = progression ?? stored ?? ShelfSortProgression()
        var level = current.progress(for: levelID) ?? ShelfSortLevelProgress(levelID: levelID)
        mutation(&level)
        Self.upsert(level, in: &current.levels)
        try await persist(current, campaignLevelIDs: Array(current.unlockedLevelIDs))
        return current
    }

    private func persist(
        _ value: ShelfSortProgression,
        campaignLevelIDs: [Int]
    ) async throws {
        try await store.set(value, for: Self.progressionKey)
        progression = value

        let orderedIDs = Self.unique(campaignLevelIDs)
        let highestIndex = orderedIDs.indices.last(where: {
            value.unlockedLevelIDs.contains(orderedIDs[$0])
        }) ?? 0
        legacyDefaults.set(highestIndex, forKey: Self.legacyKey)
    }

    private static func upsert(
        _ level: ShelfSortLevelProgress,
        in levels: inout [ShelfSortLevelProgress]
    ) {
        levels.removeAll { $0.levelID == level.levelID }
        levels.append(level)
        levels.sort { $0.levelID < $1.levelID }
    }

    private static func upsert(
        _ daily: ShelfSortDailyProgress,
        in records: inout [ShelfSortDailyProgress]
    ) {
        records.removeAll { $0.challengeID == daily.challengeID }
        records.append(daily)
        records.sort { $0.challengeDay < $1.challengeDay }
    }

    private static func unique(_ values: [Int]) -> [Int] {
        var seen = Set<Int>()
        return values.filter { seen.insert($0).inserted }
    }
}
