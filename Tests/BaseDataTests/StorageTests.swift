import BaseCore
import Foundation
import XCTest
@testable import BaseData

final class StorageTests: XCTestCase {
    private struct CachedValue: Codable, Equatable, Sendable {
        let name: String
    }

    func testTypedDefaultsRoundTripAndDefaultValue() async throws {
        let suite = "BaseDataTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = TypedUserDefaults(defaults: defaults, namespace: "test")
        let key = StorageKey<[String]>("names", default: [])

        let defaultValue = try await store.value(for: key)
        XCTAssertEqual(defaultValue, [])

        try await store.set(["Ada", "Grace"], for: key)
        let storedValue = try await store.value(for: key)
        XCTAssertEqual(storedValue, ["Ada", "Grace"])

        try await store.removeValue(for: key)
        let removedValue = try await store.value(for: key)
        XCTAssertEqual(removedValue, [])
    }

    func testCodableDataCacheRoundTripAndRemoval() async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let cache = CodableDataCache(disk: try DiskDataCache(directory: directory))
        let key = CacheKey<CachedValue>("profile")
        let value = CachedValue(name: "Ada")

        try await cache.insert(value, for: key, expiration: .never)
        let storedValue = try await cache.value(for: key)
        XCTAssertEqual(storedValue, value)

        try await cache.removeValue(for: key)
        let removedValue: CachedValue? = try await cache.value(for: key)
        XCTAssertNil(removedValue)
    }

    func testCodableDataCacheHonorsExpiration() async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let clock = TestClock(Date(timeIntervalSince1970: 100))
        let disk = try DiskDataCache(directory: directory, now: { clock.now })
        let cache = CodableDataCache(disk: disk, now: { clock.now })
        let key = CacheKey<CachedValue>("profile")

        try await cache.insert(CachedValue(name: "Ada"), for: key, expiration: .after(5))
        clock.advance(by: 6)

        let expiredValue: CachedValue? = try await cache.value(for: key)
        XCTAssertNil(expiredValue)
    }

    func testCodableDataCacheSupportsAbsoluteExpirationAndRemoveAll() async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let clock = TestClock(Date(timeIntervalSince1970: 100))
        let disk = try DiskDataCache(directory: directory, now: { clock.now })
        let cache = CodableDataCache(disk: disk, now: { clock.now })
        let firstKey = CacheKey<CachedValue>("first")
        let secondKey = CacheKey<CachedValue>("second")

        try await cache.insert(
            CachedValue(name: "Ada"),
            for: firstKey,
            expiration: .at(Date(timeIntervalSince1970: 105))
        )
        try await cache.insert(
            CachedValue(name: "Grace"),
            for: secondKey,
            expiration: .never
        )
        clock.advance(by: 6)

        let expiredValue: CachedValue? = try await cache.value(for: firstKey)
        XCTAssertNil(expiredValue)

        try await cache.removeAll()
        let removedValue: CachedValue? = try await cache.value(for: secondKey)
        XCTAssertNil(removedValue)
    }

    func testCodableDataCacheRemovesUndecodableEntry() async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let disk = try DiskDataCache(directory: directory)
        let cache = CodableDataCache(disk: disk)
        let key = CacheKey<CachedValue>("profile")
        try await disk.set(Data("not json".utf8), forKey: key.name)

        do {
            let _: CachedValue? = try await cache.value(for: key)
            XCTFail("Expected decoding error")
        } catch StorageError.decoding(let keyName, _) {
            XCTAssertEqual(keyName, key.name)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }

        let corruptData = await disk.data(forKey: key.name)
        XCTAssertNil(corruptData)
    }

    func testCacheCoordinatorDoesNotTouchPreferences() async throws {
        let suite = "BaseDataTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = TypedUserDefaults(defaults: defaults)
        let preferenceKey = StorageKey("signedIn", default: false)
        try await preferences.set(true, for: preferenceKey)

        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let cache = try DiskDataCache(directory: directory)
        try await cache.set(Data("cached".utf8), forKey: "temporary")

        let coordinator = CacheCoordinator(dataCaches: [cache])
        try await coordinator.clearReplaceableCaches()

        let cachedData = await cache.data(forKey: "temporary")
        let preferenceValue = try await preferences.value(for: preferenceKey)
        XCTAssertEqual(preferenceValue, true)
        XCTAssertNil(cachedData)
    }

    func testCacheCoordinatorClearsOnlyRequestedScope() async throws {
        let dataDirectory = temporaryDirectory()
        let imageDirectory = temporaryDirectory()
        defer {
            try? FileManager.default.removeItem(at: dataDirectory)
            try? FileManager.default.removeItem(at: imageDirectory)
        }
        let dataCache = try DiskDataCache(directory: dataDirectory)
        let imageCache = try DiskDataCache(directory: imageDirectory)
        try await dataCache.set(Data("data".utf8), forKey: "data")
        try await imageCache.set(Data("image".utf8), forKey: "image")
        let coordinator = CacheCoordinator(
            diskImageCaches: [imageCache],
            dataCaches: [dataCache]
        )

        try await coordinator.clear(.data)

        let removedData = await dataCache.data(forKey: "data")
        let retainedImage = await imageCache.data(forKey: "image")
        XCTAssertNil(removedData)
        XCTAssertEqual(retainedImage, Data("image".utf8))
    }

    func testURLResponseCacheRoundTripAndScopedClear() async throws {
        let dataDirectory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: dataDirectory) }
        let dataCache = try DiskDataCache(directory: dataDirectory)
        try await dataCache.set(Data("data".utf8), forKey: "data")

        let urlResponseCache = URLResponseCache(
            memoryCapacity: 1_024 * 1_024,
            diskCapacity: 0
        )
        let url = URL(string: "https://example.com/resource")!
        let request = URLRequest(url: url)
        let response = HTTPURLResponse(
            url: url,
            statusCode: 200,
            httpVersion: "HTTP/1.1",
            headerFields: ["Content-Type": "application/json"]
        )!
        let cachedResponse = CachedURLResponse(
            response: response,
            data: Data(#"{"name":"Ada"}"#.utf8)
        )
        urlResponseCache.store(cachedResponse, for: request)

        XCTAssertEqual(
            urlResponseCache.cachedResponse(for: request)?.data,
            cachedResponse.data
        )

        let coordinator = CacheCoordinator(
            dataCaches: [dataCache],
            urlResponseCaches: [urlResponseCache]
        )
        try await coordinator.clear(.urlResponses)

        XCTAssertNil(urlResponseCache.cachedResponse(for: request))
        let retainedData = await dataCache.data(forKey: "data")
        XCTAssertEqual(retainedData, Data("data".utf8))
    }

    private func temporaryDirectory() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("BaseDataTests-\(UUID().uuidString)", isDirectory: true)
    }
}
