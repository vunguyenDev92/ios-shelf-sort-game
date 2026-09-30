import Foundation

public enum LogLevel: Int, Codable, Comparable, Sendable {
    case debug
    case info
    case notice
    case warning
    case error
    case critical

    public static func < (lhs: LogLevel, rhs: LogLevel) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

public enum LogCategory: String, Codable, CaseIterable, Sendable {
    case app
    case configuration
    case networking
    case storage
    case analytics
    case advertising
    case purchases
    case remoteConfiguration
}

public enum LogPrivacy: String, Codable, Sendable {
    case `public`
    case `private`
    case sensitive
}

public enum LogValuePayload: Equatable, Sendable {
    case string(String)
    case integer(Int)
    case double(Double)
    case boolean(Bool)
}

public struct LogValue: Equatable, Sendable {
    public let payload: LogValuePayload
    public let privacy: LogPrivacy

    public init(_ payload: LogValuePayload, privacy: LogPrivacy = .private) {
        self.payload = payload
        self.privacy = privacy
    }

    public static func string(_ value: String, privacy: LogPrivacy = .private) -> LogValue {
        LogValue(.string(value), privacy: privacy)
    }

    public static func integer(_ value: Int, privacy: LogPrivacy = .private) -> LogValue {
        LogValue(.integer(value), privacy: privacy)
    }

    public static func double(_ value: Double, privacy: LogPrivacy = .private) -> LogValue {
        LogValue(.double(value), privacy: privacy)
    }

    public static func boolean(_ value: Bool, privacy: LogPrivacy = .private) -> LogValue {
        LogValue(.boolean(value), privacy: privacy)
    }
}

public protocol AppLogging: Sendable {
    func log(
        _ level: LogLevel,
        category: LogCategory,
        _ message: String,
        metadata: [String: LogValue],
        file: String,
        function: String,
        line: UInt
    )
}

public extension AppLogging {
    func debug(
        _ message: String,
        category: LogCategory = .app,
        metadata: [String: LogValue] = [:],
        file: String = #fileID,
        function: String = #function,
        line: UInt = #line
    ) {
        log(.debug, category: category, message, metadata: metadata, file: file, function: function, line: line)
    }

    func info(
        _ message: String,
        category: LogCategory = .app,
        metadata: [String: LogValue] = [:],
        file: String = #fileID,
        function: String = #function,
        line: UInt = #line
    ) {
        log(.info, category: category, message, metadata: metadata, file: file, function: function, line: line)
    }

    func warning(
        _ message: String,
        category: LogCategory = .app,
        metadata: [String: LogValue] = [:],
        file: String = #fileID,
        function: String = #function,
        line: UInt = #line
    ) {
        log(.warning, category: category, message, metadata: metadata, file: file, function: function, line: line)
    }

    func error(
        _ message: String,
        category: LogCategory = .app,
        metadata: [String: LogValue] = [:],
        file: String = #fileID,
        function: String = #function,
        line: UInt = #line
    ) {
        log(.error, category: category, message, metadata: metadata, file: file, function: function, line: line)
    }
}

public protocol CrashReporting: Sendable {
    func record(_ error: AppError, metadata: [String: LogValue]) async
    func log(_ message: String) async
    func setCustomValue(_ value: LogValue, forKey key: String) async
}

public struct NoOpLogger: AppLogging {
    public init() {}

    public func log(
        _ level: LogLevel,
        category: LogCategory,
        _ message: String,
        metadata: [String: LogValue],
        file: String,
        function: String,
        line: UInt
    ) {}
}

public struct NoOpCrashReporter: CrashReporting {
    public init() {}

    public func record(_ error: AppError, metadata: [String: LogValue]) async {}
    public func log(_ message: String) async {}
    public func setCustomValue(_ value: LogValue, forKey key: String) async {}
}

@available(*, deprecated, renamed: "AppLogging")
public typealias Logging = AppLogging
