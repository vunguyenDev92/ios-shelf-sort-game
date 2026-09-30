import Foundation

/// Small orchestration layer around URLCache for explicit reads, writes and scoped clearing.
public final class URLResponseCache: ClearableCache, @unchecked Sendable {
    public let cache: URLCache
    private let lock = NSLock()

    public init(cache: URLCache) {
        self.cache = cache
    }

    public convenience init(memoryCapacity: Int, diskCapacity: Int, diskPath: String? = nil) {
        self.init(cache: URLCache(
            memoryCapacity: memoryCapacity,
            diskCapacity: diskCapacity,
            diskPath: diskPath
        ))
    }

    public func cachedResponse(for request: URLRequest) -> CachedURLResponse? {
        lock.withLock { cache.cachedResponse(for: request) }
    }

    public func store(_ response: CachedURLResponse, for request: URLRequest) {
        lock.withLock { cache.storeCachedResponse(response, for: request) }
    }

    public func removeResponse(for request: URLRequest) {
        lock.withLock { cache.removeCachedResponse(for: request) }
    }

    public func removeResponses(since date: Date) {
        lock.withLock { cache.removeCachedResponses(since: date) }
    }

    public func clear() async {
        lock.withLock { cache.removeAllCachedResponses() }
    }
}

private extension NSLock {
    func withLock<T>(_ operation: () -> T) -> T {
        lock()
        defer { unlock() }
        return operation()
    }
}
