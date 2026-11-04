import BaseCore
@testable import BaseData
import Foundation
import XCTest

final class ShelfSortDailyChallengeRepositoryTests: XCTestCase {
    override func tearDown() {
        MockURLProtocol.reset()
        super.tearDown()
    }

    func testEndpointUsesCurrentChallengeRPC() throws {
        let request = try URLRequestBuilder(baseURL: URL(string: "https://example.com")!)
            .makeRequest(for: ShelfSortDailyChallengeEndpoint())

        XCTAssertEqual(request.url?.path, "/rest/v1/rpc/get_current_shelf_sort_daily_challenge")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(String(data: request.httpBody ?? Data(), encoding: .utf8), "{}")
    }

    func testFetchesAndCachesPrebuiltDailyChallenge() async throws {
        MockURLProtocol.handler = { _ in .init(data: Self.response(day: "2026-11-03")) }
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let repository = SupabaseShelfSortDailyChallengeRepository(
            client: HTTPClient(baseURL: URL(string: "https://example.com")!, session: makeSession()),
            cache: CodableDataCache(disk: try DiskDataCache(directory: directory)),
            now: { Date(timeIntervalSince1970: 1_762_128_000) }
        )

        let result = try await repository.currentChallenge()

        XCTAssertEqual(result.id, "challenge-1")
        XCTAssertEqual(result.challengeDay, "2026-11-03")
        XCTAssertEqual(result.level.generationSeed, 42)
        XCTAssertEqual(result.starThresholds.threeStarsMaximumMoves, 10)
    }

    private func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        return URLSession(configuration: configuration)
    }

    private func temporaryDirectory() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("ShelfSortDailyChallengeRepositoryTests")
            .appendingPathComponent(UUID().uuidString)
    }

    private static func response(day: String) -> Data {
        try! JSONEncoder().encode([
            ShelfSortDailyChallengeResponse(
                id: "challenge-1",
                challengeDate: day,
                title: "Daily Sort",
                levelNumber: 7,
                seed: 42,
                board: ShelfSortBoard(rows: [[
                    ShelfSortSlot(layers: [.apple]),
                    ShelfSortSlot(layers: []),
                ]]),
                solutionLength: 4,
                generatorVersion: 1,
                timeLimit: 90,
                difficulty: .superHard,
                shelfLayouts: nil,
                threeStarsTimeRatio: 0.5,
                twoStarsTimeRatio: 0.25,
                threeStarsMaximumMoves: 10,
                twoStarsMaximumMoves: 15
            ),
        ])
    }
}
