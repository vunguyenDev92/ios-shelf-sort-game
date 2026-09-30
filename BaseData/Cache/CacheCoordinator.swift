import BaseCore
import Foundation

/// Clears only registered replaceable caches. Preferences, credentials, StoreKit state and
/// provider configuration cannot be registered with this type.
public actor CacheCoordinator: CacheManaging {
    private let caches: [CacheScope: [any ClearableCache]]

    public init(caches: [CacheScope: [any ClearableCache]]) {
        self.caches = caches
    }

    public init(
        memoryImageCaches: [any ClearableCache] = [],
        diskImageCaches: [any ClearableCache] = [],
        dataCaches: [any ClearableCache] = [],
        urlResponseCaches: [any ClearableCache] = []
    ) {
        self.caches = [
            .memoryImages: memoryImageCaches,
            .diskImages: diskImageCaches,
            .data: dataCaches,
            .urlResponses: urlResponseCaches
        ]
    }

    public func clear(_ scope: CacheScope) async throws {
        for cache in caches[scope] ?? [] {
            try await cache.clear()
        }
    }

    public func clearReplaceableCaches() async throws {
        for scope in CacheScope.allCases {
            try await clear(scope)
        }
    }
}
