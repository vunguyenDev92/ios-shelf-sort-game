import XCTest
@testable import BaseCore

final class ShelfSortProgressionTests: XCTestCase {
    private let thresholds = ShelfSortStarThresholds(
        threeStarsTimeRatio: 0.5,
        twoStarsTimeRatio: 0.25,
        threeStarsMaximumMoves: 10,
        twoStarsMaximumMoves: 15
    )

    func testScoringRequiresTimeAndMoveCriteria() {
        XCTAssertEqual(score(remaining: 60, moves: 10), .three)
        XCTAssertEqual(score(remaining: 60, moves: 11), .two)
        XCTAssertEqual(score(remaining: 30, moves: 15), .two)
        XCTAssertEqual(score(remaining: 29, moves: 15), .one)
        XCTAssertEqual(score(remaining: 60, moves: 16), .one)
    }

    func testScoringClampsRemainingTime() {
        XCTAssertEqual(score(remaining: 500, moves: 1), .three)
        XCTAssertEqual(score(remaining: -20, moves: 1), .one)
    }

    func testCompletionImprovesEachBestIndependently() {
        var progress = ShelfSortLevelProgress(
            levelID: 42,
            bestStars: .two,
            bestElapsedTime: 40,
            bestMoves: 12,
            attempts: 2,
            wins: 1
        )
        let result = ShelfSortCompletionResult(
            mode: .campaign,
            contentID: "42",
            stars: .three,
            elapsedTime: 45,
            remainingTime: 75,
            moves: 10,
            completedAt: Date(timeIntervalSince1970: 200)
        )

        let flags = progress.recordCompletion(result)

        XCTAssertEqual(flags, .init(stars: true, time: false, moves: true))
        XCTAssertEqual(progress.bestStars, .three)
        XCTAssertEqual(progress.bestElapsedTime, 40)
        XCTAssertEqual(progress.bestMoves, 10)
        XCTAssertEqual(progress.wins, 2)
    }

    func testMergeUsesMinimumTimeAndMovesAndMaximumStars() {
        let local = ShelfSortLevelProgress(
            levelID: 20,
            bestStars: .two,
            bestElapsedTime: 50,
            bestMoves: 14,
            attempts: 4,
            wins: 2,
            losses: 1
        )
        let remote = ShelfSortLevelProgress(
            levelID: 20,
            bestStars: .three,
            bestElapsedTime: 40,
            bestMoves: 16,
            attempts: 3,
            wins: 1,
            restarts: 2
        )

        let merged = local.merging(remote)

        XCTAssertEqual(merged.bestStars, .three)
        XCTAssertEqual(merged.bestElapsedTime, 40)
        XCTAssertEqual(merged.bestMoves, 14)
        XCTAssertEqual(merged.attempts, 7)
        XCTAssertEqual(merged.wins, 3)
        XCTAssertEqual(merged.losses, 1)
        XCTAssertEqual(merged.restarts, 2)
    }

    func testProgressionMergeUsesStableLevelIDs() {
        let local = ShelfSortProgression(
            unlockedLevelIDs: [1],
            levels: [.init(levelID: 20, bestStars: .two, attempts: 2, wins: 1)]
        )
        let remote = ShelfSortProgression(
            unlockedLevelIDs: [2],
            levels: [
                .init(levelID: 20, bestStars: .three, attempts: 1, wins: 1),
                .init(levelID: 10, bestStars: .one, attempts: 1),
            ]
        )

        let merged = local.merging(remote)

        XCTAssertEqual(merged.levels.map(\.levelID), [10, 20])
        XCTAssertEqual(merged.unlockedLevelIDs, [1, 2])
        XCTAssertEqual(merged.progress(for: 20)?.bestStars, .three)
        XCTAssertEqual(merged.progress(for: 20)?.attempts, 3)
        XCTAssertEqual(merged.progress(for: 20)?.wins, 2)
    }

    func testProgressionTotalsStarsAndEvaluatesChapterGate() {
        let progression = ShelfSortProgression(
            unlockedLevelIDs: [1, 2],
            lastSelectedLevelID: 2,
            levels: [
                .init(levelID: 1, bestStars: .three),
                .init(levelID: 2, bestStars: .two),
            ]
        )
        let level = ShelfSortLevelConfig(
            id: 3,
            rows: 1,
            columns: 4,
            itemTypes: [.apple],
            setsPerType: 1,
            emptySlots: 1,
            maxDepth: 1,
            timeLimit: 60,
            seed: 3
        )
        let chapter = ShelfSortChapter(
            id: .init("locks"),
            title: "Locks",
            requiredTotalStars: 5,
            theme: .market,
            levelIDs: [level.id]
        )

        XCTAssertEqual(progression.totalStars, 5)
        XCTAssertTrue(progression.isChapterUnlocked(chapter))
    }

    private func score(remaining: TimeInterval, moves: Int) -> ShelfSortStarRating {
        ShelfSortScoring.stars(
            remainingTime: remaining,
            timeLimit: 120,
            moves: moves,
            thresholds: thresholds
        )
    }
}
