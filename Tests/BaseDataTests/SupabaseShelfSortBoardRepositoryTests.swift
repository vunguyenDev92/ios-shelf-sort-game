import BaseCore
import Foundation
import XCTest
@testable import BaseData

final class SupabaseShelfSortBoardRepositoryTests: XCTestCase {
    override func tearDown() {
        MockURLProtocol.reset()
        super.tearDown()
    }

    func testFetchesRPCBoardAndCachesIt() async throws {
        MockURLProtocol.handler = { _ in
            .init(data: Self.response(level: 2))
        }
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let cache = CodableDataCache(disk: try DiskDataCache(directory: directory))
        let repository = SupabaseShelfSortBoardRepository(
            client: HTTPClient(baseURL: URL(string: "https://example.com")!, session: makeSession()),
            cache: cache
        )

        let first = try await repository.board(forLevel: 2)
        let second = try await repository.board(forLevel: 2)

        XCTAssertEqual(first, second)
        XCTAssertEqual(first.solutionLength, 4)
        XCTAssertEqual(first.generationSeed, 42)
        XCTAssertEqual(first.generatorVersion, 1)
        XCTAssertEqual(first.timeLimit, 90)
        XCTAssertEqual(MockURLProtocol.requestCount, 1)

        let persisted: ShelfSortGeneratedLevel? = try await cache.value(
            for: CacheKey("shelf-sort.board.v7.level-2")
        )
        XCTAssertEqual(persisted, first)
    }

    func testExpandsLegacyVeryHardBoardAndFillsCenterShelf() async throws {
        MockURLProtocol.handler = { _ in
            .init(data: Self.response(level: 7, board: Self.legacyBoard()))
        }
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let repository = SupabaseShelfSortBoardRepository(
            client: HTTPClient(baseURL: URL(string: "https://example.com")!, session: makeSession()),
            cache: CodableDataCache(disk: try DiskDataCache(directory: directory))
        )

        let result = try await repository.board(forLevel: 7)

        XCTAssertTrue(result.board.rows.allSatisfy { $0.count == 9 })
        XCTAssertEqual(result.board.rows[0][3].front, .apple)
        XCTAssertEqual(result.board.rows[0][4].front, .milk)
        XCTAssertEqual(result.board.rows[0][0].front, nil)
        XCTAssertEqual(result.board.rows[0][8].front, nil)
        XCTAssertEqual(
            ShelfSortEngine.itemCounts(in: result.board),
            ShelfSortEngine.itemCounts(in: Self.legacyBoard())
        )
    }

    func testRPCRequestUsesExpectedPathAndBody() throws {
        let endpoint = try ShelfSortBoardEndpoint(level: 2)
        let request = try URLRequestBuilder(
            baseURL: URL(string: "https://example.com")!
        ).makeRequest(for: endpoint)

        XCTAssertEqual(request.url?.path, "/rest/v1/rpc/get_shelf_sort_board")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(String(data: request.httpBody ?? Data(), encoding: .utf8), #"{"requested_level":2}"#)
        XCTAssertTrue(endpoint.isIdempotent)
    }

    func testReadsPersistedBoardWithoutNetwork() async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let cache = CodableDataCache(disk: try DiskDataCache(directory: directory))
        let key = CacheKey<ShelfSortGeneratedLevel>("shelf-sort.board.v7.level-3")
        let cached = ShelfSortGeneratedLevel(
            board: Self.board(),
            solutionLength: 5,
            generationSeed: 21,
            generatorVersion: 1,
            timeLimit: 75
        )
        try await cache.insert(cached, for: key, expiration: .never)
        MockURLProtocol.handler = { _ in
            throw URLError(.resourceUnavailable)
        }
        let repository = SupabaseShelfSortBoardRepository(
            client: HTTPClient(baseURL: URL(string: "https://example.com")!, session: makeSession()),
            cache: cache
        )

        let result = try await repository.board(forLevel: 3)

        XCTAssertEqual(result, cached)
    }

    func testBuildsFallbackForNewLevelWhenPoolIsUnavailable() async throws {
        MockURLProtocol.handler = { _ in .init(data: Data("[]".utf8)) }
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let repository = SupabaseShelfSortBoardRepository(
            client: HTTPClient(baseURL: URL(string: "https://example.com")!, session: makeSession()),
            cache: CodableDataCache(disk: try DiskDataCache(directory: directory))
        )

        let result = try await repository.board(forLevel: 9)

        XCTAssertEqual(result.board.rows.count, 4)
        XCTAssertTrue(result.board.rows.allSatisfy { $0.count == 9 })
        XCTAssertEqual(ShelfSortEngine.itemCounts(in: result.board).values.reduce(0, +), 30)
        XCTAssertEqual(result.difficulty, .hard)
    }

    func testFallbackLevelsDistributeItemsAcrossSlotsWithinMaximumDepth() async throws {
        for level in [11, 12] {
            MockURLProtocol.handler = { _ in .init(data: Data("[]".utf8)) }
            let directory = temporaryDirectory()
            defer { try? FileManager.default.removeItem(at: directory) }
            let repository = SupabaseShelfSortBoardRepository(
                client: HTTPClient(baseURL: URL(string: "https://example.com")!, session: makeSession()),
                cache: CodableDataCache(disk: try DiskDataCache(directory: directory))
            )

            let result = try await repository.board(forLevel: level)
            let slots = result.board.rows.flatMap { $0 }
            let itemCount = level == 11 ? 42 : 63
            let expectedFilledSlots = level == 11 ? 21 : 27

            XCTAssertEqual(ShelfSortEngine.itemCounts(in: result.board).values.reduce(0, +), itemCount)
            XCTAssertEqual(slots.filter { !$0.isEmpty }.count, expectedFilledSlots)
            XCTAssertTrue(slots.allSatisfy { $0.layers.count <= ShelfSortRules.maximumItemsPerSlot })
            XCTAssertTrue(slots.allSatisfy { slot in
                zip(slot.layers, slot.layers.dropFirst()).allSatisfy(!=)
            })
            XCTAssertTrue(ShelfSortEngine.findMatches(in: result.board).isEmpty)
        }
    }

    func testThrowsWhenRPCReturnsNoBoard() async throws {
        MockURLProtocol.handler = { _ in .init(data: Data("[]".utf8)) }
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let repository = SupabaseShelfSortBoardRepository(
            client: HTTPClient(baseURL: URL(string: "https://example.com")!, session: makeSession()),
            cache: CodableDataCache(disk: try DiskDataCache(directory: directory))
        )

        do {
            _ = try await repository.board(forLevel: 8)
            XCTFail("Expected an unavailable-level error")
        } catch {
            XCTAssertEqual(error as? ShelfSortBoardLoadingError, .unavailable(8))
        }
    }

    private func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        return URLSession(configuration: configuration)
    }

    private func temporaryDirectory() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("SupabaseShelfSortBoardRepositoryTests")
            .appendingPathComponent(UUID().uuidString)
    }

    private static func response(level: Int, board: ShelfSortBoard = board()) -> Data {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        return try! encoder.encode([
            ResponseFixture(
                levelNumber: level,
                seed: 42,
                board: board,
                solutionLength: 4,
                generatorVersion: 1,
                timeLimit: 90
            )
        ])
    }

    private static func board() -> ShelfSortBoard {
        ShelfSortBoard(rows: [[
            ShelfSortSlot(layers: [.apple, .milk]),
            ShelfSortSlot(layers: []),
        ]])
    }

    private static func legacyBoard() -> ShelfSortBoard {
        ShelfSortBoard(rows: [[
            ShelfSortSlot(layers: [.apple]),
            ShelfSortSlot(layers: []),
            ShelfSortSlot(layers: []),
            ShelfSortSlot(layers: []),
            ShelfSortSlot(layers: []),
            ShelfSortSlot(layers: [.milk]),
        ]])
    }

    private struct ResponseFixture: Encodable {
        let levelNumber: Int
        let seed: Int64
        let board: ShelfSortBoard
        let solutionLength: Int
        let generatorVersion: Int
        let timeLimit: TimeInterval
    }
}
