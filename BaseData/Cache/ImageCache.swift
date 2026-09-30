import Foundation
import UIKit

public enum ImageCacheError: Error {
    case invalidImageData
    case nonHTTPResponse
    case unacceptableStatusCode(Int)
}

public final class MemoryImageCache: @unchecked Sendable {
    private final class WrappedImage: NSObject {
        let image: UIImage
        init(_ image: UIImage) { self.image = image }
    }

    private let cache = NSCache<NSString, WrappedImage>()

    public init(countLimit: Int = 0, totalCostLimit: Int = 0) {
        cache.countLimit = countLimit
        cache.totalCostLimit = totalCostLimit
    }

    public func image(forKey key: String) -> UIImage? {
        cache.object(forKey: key as NSString)?.image
    }

    public func insert(_ image: UIImage, forKey key: String, cost: Int = 0) {
        cache.setObject(WrappedImage(image), forKey: key as NSString, cost: cost)
    }

    public func removeImage(forKey key: String) {
        cache.removeObject(forKey: key as NSString)
    }

    public func removeAll() {
        cache.removeAllObjects()
    }
}

/// Two-tier image cache. The actor owns in-flight tasks so concurrent requests for the same
/// URL share a single network transfer and decode.
public actor ImageCache: ClearableCache {
    private let memory: MemoryImageCache
    private let disk: DiskDataCache
    private let session: any HTTPSession
    private let diskTimeToLive: TimeInterval?
    private var inFlight: [String: Task<UIImage, Error>] = [:]

    public init(
        memory: MemoryImageCache = MemoryImageCache(),
        disk: DiskDataCache,
        session: any HTTPSession = URLSession.shared,
        diskTimeToLive: TimeInterval? = 7 * 24 * 60 * 60
    ) {
        self.memory = memory
        self.disk = disk
        self.session = session
        self.diskTimeToLive = diskTimeToLive
    }

    public func image(for url: URL) async throws -> UIImage {
        let key = url.absoluteString
        if let image = memory.image(forKey: key) { return image }

        if let task = inFlight[key] {
            return try await task.value
        }

        if let data = await disk.data(forKey: key), let image = UIImage(data: data) {
            memory.insert(image, forKey: key, cost: data.count)
            return image
        }

        // The disk lookup yields the actor. Another caller may have started or completed a
        // load while this caller was suspended, so check both tiers again before starting one.
        if let image = memory.image(forKey: key) { return image }
        if let task = inFlight[key] {
            return try await task.value
        }

        let session = self.session
        let memory = self.memory
        let disk = self.disk
        let ttl = self.diskTimeToLive
        let request = URLRequest(url: url)
        let task = Task<UIImage, Error> {
            let (data, response) = try await session.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse else {
                throw ImageCacheError.nonHTTPResponse
            }
            guard (200..<300).contains(httpResponse.statusCode) else {
                throw ImageCacheError.unacceptableStatusCode(httpResponse.statusCode)
            }
            guard let image = UIImage(data: data) else {
                throw ImageCacheError.invalidImageData
            }
            try await disk.set(data, forKey: key, timeToLive: ttl)
            memory.insert(image, forKey: key, cost: data.count)
            return image
        }

        inFlight[key] = task
        defer { inFlight[key] = nil }
        return try await task.value
    }

    public func insert(_ image: UIImage, for url: URL, timeToLive: TimeInterval? = nil) async throws {
        guard let data = image.pngData() else { throw ImageCacheError.invalidImageData }
        let key = url.absoluteString
        memory.insert(image, forKey: key, cost: data.count)
        try await disk.set(data, forKey: key, timeToLive: timeToLive ?? diskTimeToLive)
    }

    public func removeImage(for url: URL) async throws {
        let key = url.absoluteString
        inFlight[key]?.cancel()
        inFlight[key] = nil
        memory.removeImage(forKey: key)
        try await disk.removeValue(forKey: key)
    }

    public func clearMemory() {
        for task in inFlight.values { task.cancel() }
        inFlight.removeAll()
        memory.removeAll()
    }

    public func clearDisk() async throws {
        try await disk.clear()
    }

    public func clear() async throws {
        clearMemory()
        try await clearDisk()
    }
}

public struct MemoryImageCacheClearer: ClearableCache {
    private let cache: ImageCache

    public init(cache: ImageCache) {
        self.cache = cache
    }

    public func clear() async throws {
        await cache.clearMemory()
    }
}

public struct DiskImageCacheClearer: ClearableCache {
    private let cache: ImageCache

    public init(cache: ImageCache) {
        self.cache = cache
    }

    public func clear() async throws {
        try await cache.clearDisk()
    }
}
