import BaseCore
import BaseData
import BaseServices
import Foundation

struct AppDependencies {
    let shelfSortBoardProvider: any ShelfSortBoardProviding
    let shelfSortDailyChallengeProvider: any ShelfSortDailyChallengeProviding
    let shelfSortProgressionRepository: any ShelfSortProgressionRepository
    let analytics: any AnalyticsTracking

    static func live(bundle: Bundle = .main) throws -> AppDependencies {
        let configuration = try AppConfigurationLoader().load(from: bundle)
        let publishableKey = configuration.supabasePublishableKey

        let client = HTTPClient(
            baseURL: configuration.apiBaseURL,
            defaultHeaders: [
                "Accept": "application/json",
                "apikey": publishableKey,
            ],
            defaultTimeout: configuration.requestTimeout
        )
        let cacheDirectory = try DiskDataCache.defaultDirectory(name: "ShelfSortBoards")
        let cache = CodableDataCache(disk: try DiskDataCache(directory: cacheDirectory))
        let providerTracker = FirebaseAnalyticsTracker.configureIfAvailable(
            enabled: configuration.integrations.firebaseEnabled,
            bundle: bundle
        )
        let analytics = CompositeAnalyticsTracker(
            trackers: providerTracker.map { [$0] } ?? [NoOpAnalyticsTracker()]
        )
        let preferences = TypedUserDefaults(namespace: "shelfSort")
        return AppDependencies(
            shelfSortBoardProvider: SupabaseShelfSortBoardRepository(client: client, cache: cache),
            shelfSortDailyChallengeProvider: SupabaseShelfSortDailyChallengeRepository(
                client: client,
                cache: cache
            ),
            shelfSortProgressionRepository: UserDefaultsShelfSortProgressionRepository(
                store: preferences
            ),
            analytics: analytics
        )
    }
}

struct UnavailableShelfSortBoardProvider: ShelfSortBoardProviding {
    let error: Error

    func board(forLevel level: Int) async throws -> ShelfSortGeneratedLevel {
        throw error
    }
}

struct UITestShelfSortBoardProvider: ShelfSortBoardProviding {
    func board(forLevel level: Int) async throws -> ShelfSortGeneratedLevel {
        ShelfSortGeneratedLevel(
            board: ShelfSortBoard(rows: [[
                ShelfSortSlot(layers: [.apple, .milk]),
                ShelfSortSlot(layers: [.apple]),
                ShelfSortSlot(layers: [.apple]),
                ShelfSortSlot(layers: []),
                ShelfSortSlot(layers: []),
                ShelfSortSlot(layers: []),
                ShelfSortSlot(layers: []),
                ShelfSortSlot(layers: []),
                ShelfSortSlot(layers: []),
            ]]),
            solutionLength: 1,
            generationSeed: UInt64(level),
            generatorVersion: 1,
            timeLimit: 60
        )
    }
}
