import BaseCore
import BaseData
import Foundation
import XCTest

@MainActor
final class ShelfSortProgressionRepositoryTests: XCTestCase {
    func testFreshInstallUnlocksFirstStableID() async throws {
        let defaults = makeDefaults()
        defer { defaults.removePersistentDomain(forName: defaultsSuite) }
        let repository = makeRepository(defaults: defaults)

        let progress = try await repository.load(campaignLevelIDs: [10, 30, 50])

        XCTAssertEqual(progress.unlockedLevelIDs, [10])
        XCTAssertEqual(progress.lastSelectedLevelID, 10)
    }

    func testLegacyIndexMigratesToStableIDsAndDualWrites() async throws {
        let defaults = makeDefaults()
        defer { defaults.removePersistentDomain(forName: defaultsSuite) }
        defaults.set(1, forKey: "shelfSort.highestUnlockedLevel")
        let repository = makeRepository(defaults: defaults)

        let progress = try await repository.load(campaignLevelIDs: [10, 30, 50])

        XCTAssertEqual(progress.unlockedLevelIDs, [10, 30])
        XCTAssertEqual(progress.lastSelectedLevelID, 30)
        XCTAssertEqual(defaults.integer(forKey: "shelfSort.highestUnlockedLevel"), 1)
    }

    func testCompletionKeepsIndependentBestResultsAndUnlocksNextLevel() async throws {
        let defaults = makeDefaults()
        defer { defaults.removePersistentDomain(forName: defaultsSuite) }
        let repository = makeRepository(defaults: defaults)
        _ = try await repository.load(campaignLevelIDs: [10, 30])
        let first = ShelfSortCompletionResult(
            mode: .campaign,
            contentID: "10",
            stars: .two,
            elapsedTime: 40,
            remainingTime: 80,
            moves: 10
        )
        _ = try await repository.recordCampaignCompletion(
            first,
            levelID: 10,
            unlockLevelID: 30,
            campaignLevelIDs: [10, 30]
        )
        let replay = ShelfSortCompletionResult(
            mode: .campaign,
            contentID: "10",
            stars: .three,
            elapsedTime: 50,
            remainingTime: 70,
            moves: 8
        )

        let update = try await repository.recordCampaignCompletion(
            replay,
            levelID: 10,
            unlockLevelID: 30,
            campaignLevelIDs: [10, 30]
        )

        XCTAssertEqual(update.progression.unlockedLevelIDs, [10, 30])
        XCTAssertEqual(update.progression.progress(for: 10)?.bestStars, .three)
        XCTAssertEqual(update.progression.progress(for: 10)?.bestElapsedTime, 40)
        XCTAssertEqual(update.progression.progress(for: 10)?.bestMoves, 8)
        XCTAssertEqual(update.best, .init(stars: true, time: false, moves: true))
        XCTAssertEqual(defaults.integer(forKey: "shelfSort.highestUnlockedLevel"), 1)
    }

    private var defaultsSuite: String { "ShelfSortProgressionRepositoryTests" }

    private func makeDefaults() -> UserDefaults {
        let defaults = UserDefaults(suiteName: defaultsSuite)!
        defaults.removePersistentDomain(forName: defaultsSuite)
        return defaults
    }

    private func makeRepository(
        defaults: UserDefaults
    ) -> UserDefaultsShelfSortProgressionRepository {
        UserDefaultsShelfSortProgressionRepository(
            store: TypedUserDefaults(defaults: defaults, namespace: "shelfSort"),
            legacyDefaults: defaults
        )
    }
}
