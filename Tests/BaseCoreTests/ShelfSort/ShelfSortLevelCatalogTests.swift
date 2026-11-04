import Foundation
import XCTest
@testable import BaseCore

final class ShelfSortLevelCatalogTests: XCTestCase {
    func testSchemaV2CatalogDecodesChaptersAndFindsLevelByStableID() throws {
        let catalog = try ShelfSortLevelCatalogLoader().load(data: try encodedCatalog(
            chapters: [
                chapter(id: "market", requiredStars: 0, levelIDs: [10]),
                chapter(id: "bakery", requiredStars: 2, levelIDs: [30]),
            ],
            levels: [level(id: 10), level(id: 30)]
        ))

        XCTAssertEqual(catalog.schemaVersion, 2)
        XCTAssertEqual(catalog.chapters.map(\.id), [.init("market"), .init("bakery")])
        XCTAssertEqual(catalog.levels.map(\.id), [10, 30])
        XCTAssertEqual(ShelfSortLevelCatalogLoader().level(id: 30, in: catalog)?.id, 30)
    }

    func testCatalogRejectsDuplicateLevelIDs() throws {
        XCTAssertThrowsError(
            try ShelfSortLevelCatalogLoader().load(data: try encodedCatalog(
                chapters: [chapter(id: "market", requiredStars: 0, levelIDs: [10])],
                levels: [level(id: 10), level(id: 10)]
            ))
        ) { error in
            XCTAssertEqual(error as? ShelfSortLevelCatalogError, .duplicateLevelID(10))
        }
    }

    func testCatalogRejectsEmptyDuplicateAndUnreachableChapters() throws {
        assertCatalogError(
            chapters: [chapter(id: "market", requiredStars: 0, levelIDs: [])],
            levels: [level(id: 1)],
            equals: .emptyChapter(.init("market"))
        )
        assertCatalogError(
            chapters: [
                chapter(id: "market", requiredStars: 0, levelIDs: [1]),
                chapter(id: "market", requiredStars: 1, levelIDs: [2]),
            ],
            levels: [level(id: 1), level(id: 2)],
            equals: .duplicateChapterID(.init("market"))
        )
        assertCatalogError(
            chapters: [
                chapter(id: "market", requiredStars: 0, levelIDs: [1]),
                chapter(id: "bakery", requiredStars: 4, levelIDs: [2]),
            ],
            levels: [level(id: 1), level(id: 2)],
            equals: .unreachableRequiredTotalStars(.init("bakery"), 4, maximumAvailable: 3)
        )
    }

    func testCatalogRejectsUnknownDuplicateAndUnassignedChapterLevelIDs() throws {
        assertCatalogError(
            chapters: [chapter(id: "market", requiredStars: 0, levelIDs: [1, 99])],
            levels: [level(id: 1)],
            equals: .unknownChapterLevelID(.init("market"), 99)
        )
        assertCatalogError(
            chapters: [chapter(id: "market", requiredStars: 0, levelIDs: [1, 1])],
            levels: [level(id: 1)],
            equals: .duplicateChapterLevelID(1)
        )
        assertCatalogError(
            chapters: [chapter(id: "market", requiredStars: 0, levelIDs: [1])],
            levels: [level(id: 1), level(id: 2)],
            equals: .unassignedLevelID(2)
        )
    }

    func testValidatorRejectsInvalidMoveThresholds() {
        let invalid = level(
            id: 1,
            thresholds: .init(
                threeStarsTimeRatio: 0.5,
                twoStarsTimeRatio: 0.25,
                threeStarsMaximumMoves: 16,
                twoStarsMaximumMoves: 15
            )
        )

        XCTAssertThrowsError(try ShelfSortLevelValidator().validate(invalid))
    }

    private func assertCatalogError(
        chapters: [ShelfSortChapter],
        levels: [ShelfSortLevelConfig],
        equals expected: ShelfSortLevelCatalogError,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertThrowsError(
            try ShelfSortLevelCatalogLoader().load(
                data: try encodedCatalog(chapters: chapters, levels: levels)
            ),
            file: file,
            line: line
        ) { error in
            XCTAssertEqual(error as? ShelfSortLevelCatalogError, expected, file: file, line: line)
        }
    }

    private func encodedCatalog(
        chapters: [ShelfSortChapter],
        levels: [ShelfSortLevelConfig]
    ) throws -> Data {
        try JSONEncoder().encode(ShelfSortLevelCatalog(chapters: chapters, levels: levels))
    }

    private func chapter(
        id: String,
        requiredStars: Int,
        levelIDs: [Int]
    ) -> ShelfSortChapter {
        ShelfSortChapter(
            id: .init(id),
            title: id.capitalized,
            requiredTotalStars: requiredStars,
            theme: .grocery,
            levelIDs: levelIDs
        )
    }

    private func level(
        id: Int,
        thresholds: ShelfSortStarThresholds = .init()
    ) -> ShelfSortLevelConfig {
        ShelfSortLevelConfig(
            id: id,
            rows: 2,
            columns: 4,
            itemTypes: [.apple, .milk],
            setsPerType: 1,
            emptySlots: 2,
            maxDepth: 1,
            timeLimit: 60,
            starThresholds: thresholds,
            seed: UInt64(max(id, 0))
        )
    }
}
