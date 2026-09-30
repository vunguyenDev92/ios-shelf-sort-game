import XCTest
@testable import BaseCore

final class RemoteConfigurationTests: XCTestCase {
    private struct StubRemoteConfig: RemoteConfigProviding {
        let values: [String: RemoteConfigValue]

        func fetchAndActivate() async throws -> RemoteConfigFetchResult {
            RemoteConfigFetchResult(fetchedAt: .distantPast, changedKeys: [])
        }

        func rawValue(forKey key: String) -> RemoteConfigValue? {
            values[key]
        }
    }

    func testReturnsTypedRemoteValue() throws {
        let provider = StubRemoteConfig(values: ["feature": .boolean(true)])

        XCTAssertTrue(try provider.value(for: RemoteConfigKey("feature", default: false)))
    }

    func testReturnsDefaultWhenRemoteValueIsMissing() throws {
        let provider = StubRemoteConfig(values: [:])

        XCTAssertEqual(
            try provider.value(for: RemoteConfigKey("title", default: "Fallback")),
            "Fallback"
        )
    }

    func testThrowsForMismatchedRemoteValueType() {
        let provider = StubRemoteConfig(values: ["feature": .string("yes")])

        XCTAssertThrowsError(try provider.value(for: RemoteConfigKey("feature", default: false))) { error in
            XCTAssertEqual(error as? RemoteConfigError, .typeMismatch(key: "feature"))
        }
    }
}
