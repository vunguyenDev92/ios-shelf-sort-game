import XCTest
@testable import BaseCore

final class ShelfSortLevelValidatorTests: XCTestCase {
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

    func testValidatorAcceptsPlayableConfiguration() throws {
        XCTAssertEqual(try ShelfSortLevelValidator().validate(config), config)
    }

    func testValidatorRejectsImpossibleConfiguration() {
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

        XCTAssertThrowsError(try ShelfSortLevelValidator().validate(invalid))
    }

    func testValidatorRejectsShelfDepthAboveGameplayLimit() {
        let invalid = ShelfSortLevelConfig(
            id: 3,
            rows: 1,
            columns: 4,
            itemTypes: [.apple],
            setsPerType: 1,
            emptySlots: 1,
            maxDepth: ShelfSortRules.maximumItemsPerSlot + 1,
            timeLimit: 30,
            seed: 1
        )

        XCTAssertThrowsError(try ShelfSortLevelValidator().validate(invalid))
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
