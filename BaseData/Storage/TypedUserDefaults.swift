import BaseCore
import Foundation

/// Codable, namespaced preferences backed by UserDefaults.
/// Values are encoded as property-list data, avoiding fragile casts for custom value types.
public final class TypedUserDefaults: KeyValueStoring, @unchecked Sendable {
    private let defaults: UserDefaults
    private let namespace: String
    private let encoder: PropertyListEncoder
    private let decoder: PropertyListDecoder
    private let lock = NSLock()

    public init(defaults: UserDefaults = .standard, namespace: String = "") {
        self.defaults = defaults
        self.namespace = namespace
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        self.encoder = encoder
        self.decoder = PropertyListDecoder()
    }

    public func value<Value: Codable & Sendable>(for key: StorageKey<Value>) async throws -> Value? {
        try lock.withLock {
            guard let data = defaults.data(forKey: storageKey(key.name)) else {
                return key.defaultValue
            }

            do {
                if let wrapped = try? decoder.decode(StoredValue<Value>.self, from: data) {
                    return wrapped.value
                }
                return try decoder.decode(Value.self, from: data)
            } catch {
                throw StorageError.decoding(key: key.name, reason: String(describing: error))
            }
        }
    }

    public func set<Value: Codable & Sendable>(_ value: Value, for key: StorageKey<Value>) async throws {
        try lock.withLock {
            do {
                let data = try encoder.encode(StoredValue(value: value))
                defaults.set(data, forKey: storageKey(key.name))
            } catch {
                throw StorageError.encoding(key: key.name, reason: String(describing: error))
            }
        }
    }

    public func removeValue<Value: Codable & Sendable>(for key: StorageKey<Value>) async throws {
        lock.withLock {
            defaults.removeObject(forKey: storageKey(key.name))
        }
    }

    public func contains<Value: Codable & Sendable>(_ key: StorageKey<Value>) -> Bool {
        lock.withLock {
            defaults.object(forKey: storageKey(key.name)) != nil
        }
    }

    private func storageKey(_ key: String) -> String {
        namespace.isEmpty ? key : "\(namespace).\(key)"
    }
}

private struct StoredValue<Value: Codable>: Codable {
    let value: Value
}

private extension NSLock {
    func withLock<T>(_ operation: () throws -> T) rethrows -> T {
        lock()
        defer { unlock() }
        return try operation()
    }
}
