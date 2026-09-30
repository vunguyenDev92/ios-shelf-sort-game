import Foundation

public enum RemoteConfigValue: Equatable, Sendable {
    case string(String)
    case integer(Int)
    case double(Double)
    case boolean(Bool)
    case data(Data)
}

public struct RemoteConfigKey<Value: Sendable>: Sendable {
    public let name: String
    public let defaultValue: Value
    private let transform: @Sendable (RemoteConfigValue) throws -> Value

    public init(
        _ name: String,
        default defaultValue: Value,
        transform: @escaping @Sendable (RemoteConfigValue) throws -> Value
    ) {
        self.name = name
        self.defaultValue = defaultValue
        self.transform = transform
    }

    public func decode(_ value: RemoteConfigValue) throws -> Value {
        try transform(value)
    }
}

public extension RemoteConfigKey where Value == String {
    init(_ name: String, default defaultValue: String) {
        self.init(name, default: defaultValue) { value in
            guard case let .string(result) = value else {
                throw RemoteConfigError.typeMismatch(key: name)
            }
            return result
        }
    }
}

public extension RemoteConfigKey where Value == Bool {
    init(_ name: String, default defaultValue: Bool) {
        self.init(name, default: defaultValue) { value in
            guard case let .boolean(result) = value else {
                throw RemoteConfigError.typeMismatch(key: name)
            }
            return result
        }
    }
}

public extension RemoteConfigKey where Value == Int {
    init(_ name: String, default defaultValue: Int) {
        self.init(name, default: defaultValue) { value in
            guard case let .integer(result) = value else {
                throw RemoteConfigError.typeMismatch(key: name)
            }
            return result
        }
    }
}

public struct RemoteConfigFetchResult: Equatable, Sendable {
    public let fetchedAt: Date
    public let changedKeys: Set<String>

    public init(fetchedAt: Date, changedKeys: Set<String>) {
        self.fetchedAt = fetchedAt
        self.changedKeys = changedKeys
    }
}

public protocol RemoteConfigProviding: Sendable {
    func fetchAndActivate() async throws -> RemoteConfigFetchResult
    func rawValue(forKey key: String) -> RemoteConfigValue?
}

public extension RemoteConfigProviding {
    func value<Value: Sendable>(for key: RemoteConfigKey<Value>) throws -> Value {
        guard let rawValue = rawValue(forKey: key.name) else {
            return key.defaultValue
        }
        return try key.decode(rawValue)
    }
}

public enum RemoteConfigError: Error, Equatable, Sendable {
    case fetchFailed(reason: String)
    case activationFailed(reason: String)
    case typeMismatch(key: String)
}
