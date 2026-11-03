import XCTest
@testable import BaseCore

final class ShelfSortLayoutTests: XCTestCase {
    func testGridCreatesNonOverlappingShelvesForBoard() {
        let layouts = ShelfSortShelfLayout.grid(rows: 4, columns: 6)

        XCTAssertEqual(layouts.count, 8)
        XCTAssertEqual(layouts.filter { $0.rowRange == 0..<1 }.count, 2)

        let nineColumnLayouts = ShelfSortShelfLayout.grid(rows: 2, columns: 9)
        XCTAssertEqual(nineColumnLayouts.filter { $0.rowRange == 0..<1 }.count, 3)
        XCTAssertTrue(nineColumnLayouts.allSatisfy { $0.columnCount == 3 })
        XCTAssertEqual(Set(layouts.flatMap { positions(for: $0) }), Set(
            (0..<4).flatMap { row in
                (0..<6).map { column in
                    ShelfSortSlotPosition(row: row, column: column)
                }
            }
        ))
    }

    func testLevelDefaultsToEasyAndGeneratedGrid() throws {
        let config = ShelfSortLevelConfig(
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

        XCTAssertEqual(config.difficulty, .easy)
        XCTAssertNoThrow(try ShelfSortLevelValidator().validate(config))
        XCTAssertEqual(config.shelfLayouts.count, 4)
    }

    func testShelfLayoutRoundTripsAsJSON() throws {
        for style in ShelfSortShelfStyle.allCases {
            let layout = ShelfSortShelfLayout(
                id: ShelfSortShelfID("top-left-\(style.rawValue)"),
                rowRange: 0..<2,
                columnRange: 3..<6,
                style: style
            )

            let data = try JSONEncoder().encode(layout)
            let decoded = try JSONDecoder().decode(ShelfSortShelfLayout.self, from: data)

            XCTAssertEqual(decoded, layout)
        }
    }

    private func positions(for layout: ShelfSortShelfLayout) -> [ShelfSortSlotPosition] {
        layout.rowRange.flatMap { row in
            layout.columnRange.map { column in
                ShelfSortSlotPosition(row: row, column: column)
            }
        }
    }
}
