import Foundation

public struct StorageKey<Value: Codable & Sendable>: Sendable {
    public let name: String
    public let defaultValue: Value?

    public init(_ name: String, default defaultValue: Value? = nil) {
        self.name = name
        self.defaultValue = defaultValue
    }
}

public protocol KeyValueStoring: Sendable {
    func value<Value: Codable & Sendable>(for key: StorageKey<Value>) async throws -> Value?
    func set<Value: Codable & Sendable>(_ value: Value, for key: StorageKey<Value>) async throws
    func removeValue<Value: Codable & Sendable>(for key: StorageKey<Value>) async throws
}

public protocol KeychainStoring: Sendable {
    func data(forKey key: String) throws -> Data?
    func set(_ data: Data, forKey key: String) throws
    func removeValue(forKey key: String) throws
}

public enum StorageError: Error, Equatable, Sendable {
    case encoding(key: String, reason: String)
    case decoding(key: String, reason: String)
    case readFailed(key: String, reason: String)
    case writeFailed(key: String, reason: String)
    case unavailable(reason: String)
}

public struct CacheKey<Value: Codable & Sendable>: Sendable {
    public let name: String

    public init(_ name: String) {
        self.name = name
    }
}

public enum CacheExpiration: Equatable, Sendable {
    case never
    case after(TimeInterval)
    case at(Date)
}

public protocol DataCaching: Sendable {
    func value<Value: Codable & Sendable>(for key: CacheKey<Value>) async throws -> Value?
    func insert<Value: Codable & Sendable>(
        _ value: Value,
        for key: CacheKey<Value>,
        expiration: CacheExpiration
    ) async throws
    func removeValue<Value: Codable & Sendable>(for key: CacheKey<Value>) async throws
    func removeAll() async throws
}

public enum CacheScope: String, Codable, CaseIterable, Sendable {
    case memoryImages
    case diskImages
    case data
    case urlResponses
}

public protocol CacheManaging: Sendable {
    func clear(_ scope: CacheScope) async throws
    func clearReplaceableCaches() async throws
}

@available(*, deprecated, renamed: "DataCaching")
public typealias Caching = DataCaching
