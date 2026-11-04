import XCTest
@testable import BaseCore

final class ShelfSortEngineTests: XCTestCase {
    func testFindMatchesFindsOnlyCompleteGroupsWithinEachShelf() {
        XCTAssertEqual(ShelfSortEngine.findMatches(in: .fixture("A A A .")).count, 3)
        XCTAssertEqual(ShelfSortEngine.findMatches(in: .fixture("M M M M")).count, 3)
        XCTAssertEqual(ShelfSortEngine.findMatches(in: .fixture("B B B B B B")).count, 6)
    }

    func testFindMatchesFindsSeparateGroupsAndNeverCrossesShelvesOrRows() {
        let separate = ShelfSortBoard.fixture("A A A M M M")
        XCTAssertEqual(ShelfSortEngine.findMatches(in: separate).count, 6)

        let crossShelf = ShelfSortBoard.fixture(". A A A . .")
        XCTAssertTrue(ShelfSortEngine.findMatches(in: crossShelf).isEmpty)

        let crossRow = ShelfSortBoard.fixture(". . A / A A .")
        XCTAssertTrue(ShelfSortEngine.findMatches(in: crossRow).isEmpty)
    }

    func testLockedSlotBreaksMatchRun() {
        var board = ShelfSortBoard.fixture("A A A A")
        board.rows[0][1].state = .locked(unlockRowIndex: 1)

        XCTAssertTrue(ShelfSortEngine.findMatches(in: board).isEmpty)
    }

    func testMoveRequiresNonEmptySourceAndEmptyDifferentTarget() {
        let board = ShelfSortBoard.fixture("A,M . B")
        let source = ShelfSortSlotPosition(row: 0, column: 0)
        let empty = ShelfSortSlotPosition(row: 0, column: 1)
        let filled = ShelfSortSlotPosition(row: 0, column: 2)

        XCTAssertTrue(ShelfSortEngine.isValidMove(from: source, to: empty, board: board))
        XCTAssertFalse(ShelfSortEngine.isValidMove(from: source, to: source, board: board))
        XCTAssertFalse(ShelfSortEngine.isValidMove(from: source, to: filled, board: board))
        XCTAssertFalse(ShelfSortEngine.isValidMove(from: empty, to: filled, board: board))
    }

    func testValidMovesExcludesLockedAndOccupiedSlots() {
        var board = ShelfSortBoard.fixture("A . M .")
        board.rows[0][3].state = .locked(unlockRowIndex: 1)

        XCTAssertEqual(
            ShelfSortEngine.validMoves(in: board),
            [
                .init(from: .init(row: 0, column: 0), to: .init(row: 0, column: 1)),
                .init(from: .init(row: 0, column: 2), to: .init(row: 0, column: 1)),
            ]
        )
    }

    func testRecommendedMovePrefersImmediateMatch() {
        let board = ShelfSortBoard.fixture("A A . A M .")

        XCTAssertEqual(
            ShelfSortEngine.recommendedMove(in: board),
            .init(from: .init(row: 0, column: 3), to: .init(row: 0, column: 2))
        )
    }

    func testRecommendedMovePrefersTheLargestChain() {
        let board = ShelfSortBoard.fixture("A A . M,B A,M,B M,B")

        XCTAssertEqual(
            ShelfSortEngine.recommendedMove(in: board),
            .init(from: .init(row: 0, column: 4), to: .init(row: 0, column: 2))
        )
    }

    func testRecommendedMoveIsDeterministicAndReturnsNilWithoutMoves() {
        let board = ShelfSortBoard.fixture("A . M .")
        XCTAssertEqual(
            ShelfSortEngine.recommendedMove(in: board),
            .init(from: .init(row: 0, column: 0), to: .init(row: 0, column: 1))
        )
        XCTAssertNil(ShelfSortEngine.recommendedMove(in: .fixture("A M B")))
    }

    func testApplyMoveMovesFrontLayerAndRevealsNextLayer() {
        let board = ShelfSortBoard.fixture("A,M .")
        let result = ShelfSortEngine.applyMove(
            .init(from: .init(row: 0, column: 0), to: .init(row: 0, column: 1)),
            to: board
        )

        XCTAssertEqual(result.rows[0][0].layers, [.milk])
        XCTAssertEqual(result.rows[0][1].layers, [.apple])
    }

    func testResolveChainsRecordsEachRevealPass() {
        let board = ShelfSortBoard.fixture("A,M,B A,M,B A,M,B .")
        let result = ShelfSortEngine.resolveChains(board)

        XCTAssertTrue(ShelfSortEngine.isWon(result.board))
        XCTAssertEqual(result.steps.map(\.comboIndex), [1, 2, 3])
        XCTAssertEqual(result.steps.map { $0.removed.count }, [3, 3, 3])
    }

    func testUnlocksSlotsAfterRequiredMatches() {
        var board = ShelfSortBoard.fixture("A M B")
        board.rows[0][1].state = .locked(unlockRowIndex: 2)

        XCTAssertEqual(ShelfSortEngine.unlockSlots(afterCompletedMatches: 1, in: board), board)

        let unlocked = ShelfSortEngine.unlockSlots(afterCompletedMatches: 2, in: board)
        XCTAssertEqual(unlocked.rows[0][1].state, .normal)
        XCTAssertEqual(unlocked.rows[0][1].front, .milk)
    }

    func testWinAndLossDetection() {
        XCTAssertTrue(ShelfSortEngine.isWon(.fixture(". . / . .")))
        XCTAssertTrue(ShelfSortEngine.isLost(.fixture("A M / B C")))
        XCTAssertFalse(ShelfSortEngine.isLost(.fixture("A . / B C")))
    }

    func testMultipleOfThreeInvariant() {
        XCTAssertTrue(ShelfSortEngine.hasMultipleOfThreeItemCounts(.fixture("A A A / M M M")))
        XCTAssertFalse(ShelfSortEngine.hasMultipleOfThreeItemCounts(.fixture("A A / M M M")))
    }
}
