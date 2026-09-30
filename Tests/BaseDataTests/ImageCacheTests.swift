import Foundation
import UIKit
import XCTest
@testable import BaseData

final class ImageCacheTests: XCTestCase {
    override func tearDown() {
        MockURLProtocol.reset()
        super.tearDown()
    }

    func testConcurrentRequestsAreDeduplicatedAndThenServedFromMemory() async throws {
        let imageData = makeImageData()
        MockURLProtocol.handler = { _ in .init(data: imageData, delay: 0.1) }
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let disk = try DiskDataCache(directory: directory)
        let cache = ImageCache(disk: disk, session: makeSession())
        let url = URL(string: "https://example.com/image.png")!

        async let first = cache.image(for: url)
        async let second = cache.image(for: url)
        _ = try await (first, second)
        _ = try await cache.image(for: url)

        XCTAssertEqual(MockURLProtocol.requestCount, 1)
    }

    func testMemoryClearPreservesDiskCache() async throws {
        let imageData = makeImageData()
        MockURLProtocol.handler = { _ in .init(data: imageData) }
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let disk = try DiskDataCache(directory: directory)
        let cache = ImageCache(disk: disk, session: makeSession())
        let url = URL(string: "https://example.com/image.png")!
        _ = try await cache.image(for: url)

        try await MemoryImageCacheClearer(cache: cache).clear()
        _ = try await cache.image(for: url)

        XCTAssertEqual(MockURLProtocol.requestCount, 1)
    }

    func testDiskClearPreservesCurrentMemoryEntry() async throws {
        let imageData = makeImageData()
        MockURLProtocol.handler = { _ in .init(data: imageData) }
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let disk = try DiskDataCache(directory: directory)
        let cache = ImageCache(disk: disk, session: makeSession())
        let url = URL(string: "https://example.com/image.png")!
        _ = try await cache.image(for: url)

        try await DiskImageCacheClearer(cache: cache).clear()
        let diskData = await disk.data(forKey: url.absoluteString)
        XCTAssertNil(diskData)

        _ = try await cache.image(for: url)
        XCTAssertEqual(MockURLProtocol.requestCount, 1)
    }

    func testCacheCoordinatorClearsImageScopesIndependently() async throws {
        let imageData = makeImageData()
        MockURLProtocol.handler = { _ in .init(data: imageData) }
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let disk = try DiskDataCache(directory: directory)
        let cache = ImageCache(disk: disk, session: makeSession())
        let url = URL(string: "https://example.com/image.png")!
        _ = try await cache.image(for: url)
        let coordinator = CacheCoordinator(
            memoryImageCaches: [MemoryImageCacheClearer(cache: cache)],
            diskImageCaches: [DiskImageCacheClearer(cache: cache)]
        )

        try await coordinator.clear(.memoryImages)
        _ = try await cache.image(for: url)
        XCTAssertEqual(MockURLProtocol.requestCount, 1)

        try await coordinator.clear(.diskImages)
        let diskData = await disk.data(forKey: url.absoluteString)
        XCTAssertNil(diskData)
    }

    func testDiskCacheAvoidsNetworkForNewImageCacheInstance() async throws {
        let imageData = makeImageData()
        MockURLProtocol.handler = { _ in .init(data: imageData) }
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let disk = try DiskDataCache(directory: directory)
        let url = URL(string: "https://example.com/image.png")!
        let first = ImageCache(disk: disk, session: makeSession())
        _ = try await first.image(for: url)

        let second = ImageCache(disk: disk, session: makeSession())
        _ = try await second.image(for: url)

        XCTAssertEqual(MockURLProtocol.requestCount, 1)
    }

    private func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        return URLSession(configuration: configuration)
    }

    private func makeImageData() -> Data {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 2, height: 2))
        return renderer.pngData { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 2, height: 2))
        }
    }

    private func temporaryDirectory() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("BaseDataTests-\(UUID().uuidString)", isDirectory: true)
    }
}
