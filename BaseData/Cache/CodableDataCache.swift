import BaseCore
import Foundation

/// Codable adapter over the disk cache used for general replaceable application data.
public actor CodableDataCache: DataCaching, ClearableCache {
    private let disk: DiskDataCache
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder
    private let now: @Sendable () -> Date

    public init(
        disk: DiskDataCache,
        encoder: JSONEncoder = JSONEncoder(),
        decoder: JSONDecoder = JSONDecoder(),
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.disk = disk
        self.encoder = encoder
        self.decoder = decoder
        self.now = now
    }

    public func value<Value: Codable & Sendable>(for key: CacheKey<Value>) async throws -> Value? {
        guard let data = await disk.data(forKey: key.name) else { return nil }
        do {
            return try decoder.decode(Value.self, from: data)
        } catch {
            try? await disk.removeValue(forKey: key.name)
            throw StorageError.decoding(key: key.name, reason: String(describing: error))
        }
    }

    public func insert<Value: Codable & Sendable>(
        _ value: Value,
        for key: CacheKey<Value>,
        expiration: CacheExpiration
    ) async throws {
        let data: Data
        do {
            data = try encoder.encode(value)
        } catch {
            throw StorageError.encoding(key: key.name, reason: String(describing: error))
        }

        do {
            try await disk.set(data, forKey: key.name, expiry: expiration.date(relativeTo: now()))
        } catch {
            throw StorageError.writeFailed(key: key.name, reason: String(describing: error))
        }
    }

    public func removeValue<Value: Codable & Sendable>(for key: CacheKey<Value>) async throws {
        do {
            try await disk.removeValue(forKey: key.name)
        } catch {
            throw StorageError.writeFailed(key: key.name, reason: String(describing: error))
        }
    }

    public func removeAll() async throws {
        try await clear()
    }

    public func clear() async throws {
        do {
            try await disk.clear()
        } catch {
            throw StorageError.writeFailed(key: "*", reason: String(describing: error))
        }
    }
}

private extension CacheExpiration {
    func date(relativeTo now: Date) -> Date? {
        switch self {
        case .never:
            return nil
        case let .after(interval):
            return now.addingTimeInterval(max(0, interval))
        case let .at(date):
            return date
        }
    }
}
