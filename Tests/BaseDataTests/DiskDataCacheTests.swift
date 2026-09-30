import Foundation
import XCTest
@testable import BaseData

final class DiskDataCacheTests: XCTestCase {
    func testStoresAndReadsDataUsingStableHashedFilename() async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let cache = try DiskDataCache(directory: directory)
        let data = Data("value".utf8)

        try await cache.set(data, forKey: "https://example.com/image?a=1", timeToLive: 60)

        let cachedData = await cache.data(forKey: "https://example.com/image?a=1")
        XCTAssertEqual(cachedData, data)
        let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        XCTAssertEqual(files.count, 1)
        XCTAssertEqual(files[0].deletingPathExtension().lastPathComponent, DiskDataCache.stableKey(for: "https://example.com/image?a=1"))
    }

    func testExpiredDataIsRemoved() async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let clock = TestClock(Date(timeIntervalSince1970: 100))
        let cache = try DiskDataCache(directory: directory, now: { clock.now })

        try await cache.set(Data("old".utf8), forKey: "key", timeToLive: 5)
        clock.advance(by: 6)

        let cachedData = await cache.data(forKey: "key")
        XCTAssertNil(cachedData)
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: directory.path).isEmpty)
    }

    func testCorruptDataReturnsMissAndDeletesEntry() async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let cache = try DiskDataCache(directory: directory)
        let file = directory
            .appendingPathComponent(DiskDataCache.stableKey(for: "key"))
            .appendingPathExtension("cache")
        try Data("not an entry".utf8).write(to: file)

        let cachedData = await cache.data(forKey: "key")
        XCTAssertNil(cachedData)
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
    }

    func testClearKeepsCacheDirectoryUsable() async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let cache = try DiskDataCache(directory: directory)
        try await cache.set(Data("first".utf8), forKey: "one")

        try await cache.clear()
        try await cache.set(Data("second".utf8), forKey: "two")

        let removedData = await cache.data(forKey: "one")
        let retainedData = await cache.data(forKey: "two")
        XCTAssertNil(removedData)
        XCTAssertEqual(retainedData, Data("second".utf8))
    }

    private func temporaryDirectory() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("BaseDataTests-\(UUID().uuidString)", isDirectory: true)
    }
}
