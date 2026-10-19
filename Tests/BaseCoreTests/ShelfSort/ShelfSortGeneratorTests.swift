import XCTest
@testable import BaseCore

final class ShelfSortGeneratorTests: XCTestCase {
    private let config = ShelfSortLevelConfig(
        id: 1,
        rows: 2,
        columns: 4,
        itemTypes: [.apple, .milk],
        setsPerType: 1,
        emptySlots: 2,
        maxDepth: 1,
        timeLimit: 60,
        seed: 42
    )

    func testGeneratorIsDeterministicAndSatisfiesConfiguration() throws {
        let generator = ShelfSortLevelGenerator(maximumAttempts: 128)
        let first = try generator.generate(from: config)
        let second = try generator.generate(from: config)

        XCTAssertEqual(first, second)
        XCTAssertEqual(first.board.rows.count, config.rows)
        XCTAssertTrue(first.board.rows.allSatisfy { $0.count == config.columns })
        XCTAssertEqual(first.board.positions.filter { first.board.slot(at: $0)?.isEmpty == true }.count, config.emptySlots)
        XCTAssertTrue(first.board.rows.flatMap { $0 }.allSatisfy { $0.layers.count <= config.maxDepth })
        XCTAssertEqual(first.timeLimit, config.timeLimit)
        XCTAssertEqual(ShelfSortEngine.itemCounts(in: first.board)[.apple], 3)
        XCTAssertEqual(ShelfSortEngine.itemCounts(in: first.board)[.milk], 3)
        XCTAssertTrue(ShelfSortEngine.findMatches(in: first.board).isEmpty)
    }

    func testSolverSolvesGeneratedLevel() throws {
        let generated = try ShelfSortLevelGenerator(maximumAttempts: 128).generate(from: config)
        let solution = ShelfSortSolver().solve(generated.board)

        XCTAssertNotNil(solution)
        XCTAssertEqual(solution?.moves.count, generated.solutionLength)
    }

    func testSolverRespectsNodeLimit() {
        let unsolvable = ShelfSortBoard.fixture("A M / B C")
        XCTAssertNil(ShelfSortSolver(nodeLimit: 1).solve(unsolvable))
    }

    func testGeneratorRejectsImpossibleConfiguration() {
        let invalid = ShelfSortLevelConfig(
            id: 2,
            rows: 1,
            columns: 3,
            itemTypes: [.apple, .milk],
            setsPerType: 1,
            emptySlots: 1,
            maxDepth: 1,
            timeLimit: 30,
            seed: 1
        )

        XCTAssertThrowsError(try ShelfSortLevelGenerator().generate(from: invalid))
    }

    func testGeneratorRejectsShelfDepthAboveGameplayLimit() {
        let invalid = ShelfSortLevelConfig(
            id: 3,
            rows: 1,
            columns: 4,
            itemTypes: [.apple],
            setsPerType: 1,
            emptySlots: 1,
            maxDepth: ShelfSortRules.maximumItemsPerShelf + 1,
            timeLimit: 30,
            seed: 1
        )

        XCTAssertThrowsError(try ShelfSortLevelGenerator().generate(from: invalid))
    }

    func testApplyingMoveLeavesTheNextItemAvailableForReveal() {
        let board = ShelfSortBoard.fixture("A,M,B .")
        let source = ShelfSortSlotPosition(row: 0, column: 0)
        let target = ShelfSortSlotPosition(row: 0, column: 1)

        let moved = ShelfSortEngine.applyMove(.init(from: source, to: target), to: board)

        XCTAssertEqual(moved.slot(at: source)?.front, .milk)
        XCTAssertEqual(moved.slot(at: source)?.layers.count, 2)
        XCTAssertEqual(moved.slot(at: target)?.front, .apple)
    }
}
