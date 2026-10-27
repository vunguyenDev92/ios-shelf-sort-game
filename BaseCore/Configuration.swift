import Foundation

public enum AppEnvironment: String, Codable, CaseIterable, Sendable {
    case development
    case production
}

public struct ConfigurationKey<Value: Codable & Sendable>: Sendable {
    public let name: String
    public let defaultValue: Value?

    public init(_ name: String, default defaultValue: Value? = nil) {
        self.name = name
        self.defaultValue = defaultValue
    }
}

public protocol ConfigurationProviding: Sendable {
    var environment: AppEnvironment { get }

    func value<Value: Codable & Sendable>(
        for key: ConfigurationKey<Value>
    ) throws -> Value
}

public struct IntegrationConfiguration: Equatable, Sendable {
    public let firebaseEnabled: Bool
    public let advertisingEnabled: Bool
    public let trackingEnabled: Bool

    public init(
        firebaseEnabled: Bool = false,
        advertisingEnabled: Bool = false,
        trackingEnabled: Bool = false
    ) {
        self.firebaseEnabled = firebaseEnabled
        self.advertisingEnabled = advertisingEnabled
        self.trackingEnabled = trackingEnabled
    }
}

public struct AdvertisingConfiguration: Equatable, Sendable {
    public let applicationID: String?
    public let bannerUnitID: String?
    public let interstitialUnitID: String?
    public let rewardedUnitID: String?

    public init(
        applicationID: String? = nil,
        bannerUnitID: String? = nil,
        interstitialUnitID: String? = nil,
        rewardedUnitID: String? = nil
    ) {
        self.applicationID = applicationID
        self.bannerUnitID = bannerUnitID
        self.interstitialUnitID = interstitialUnitID
        self.rewardedUnitID = rewardedUnitID
    }
}

public struct AppConfiguration: Sendable {
    public let environment: AppEnvironment
    public let displayName: String
    public let bundleIdentifier: String
    public let apiBaseURL: URL
    public let supabasePublishableKey: String
    public let requestTimeout: TimeInterval
    public let minimumLogLevel: LogLevel
    public let integrations: IntegrationConfiguration
    public let advertising: AdvertisingConfiguration
    public let storeProductIDs: Set<ProductID>
    public let trackingUsageDescription: String?

    public init(
        environment: AppEnvironment,
        displayName: String = "ShelfSort",
        bundleIdentifier: String = "com.yourcompany.shelfsort.dev",
        apiBaseURL: URL,
        supabasePublishableKey: String,
        requestTimeout: TimeInterval = 30,
        minimumLogLevel: LogLevel = .info,
        integrations: IntegrationConfiguration = .init(),
        advertising: AdvertisingConfiguration = .init(),
        storeProductIDs: Set<ProductID> = [],
        trackingUsageDescription: String? = nil
    ) {
        self.environment = environment
        self.displayName = displayName
        self.bundleIdentifier = bundleIdentifier
        self.apiBaseURL = apiBaseURL
        self.supabasePublishableKey = supabasePublishableKey
        self.requestTimeout = requestTimeout
        self.minimumLogLevel = minimumLogLevel
        self.integrations = integrations
        self.advertising = advertising
        self.storeProductIDs = storeProductIDs
        self.trackingUsageDescription = trackingUsageDescription
    }
}

public enum ConfigurationError: Error, Equatable, Sendable {
    case missingValue(key: String)
    case invalidValue(key: String, reason: String)
    case placeholderNotAllowed(key: String)
}

extension ConfigurationError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case let .missingValue(key):
            return "The app configuration is missing \(key)."
        case let .invalidValue(key, reason):
            return "The app configuration value for \(key) is invalid. \(reason)"
        case let .placeholderNotAllowed(key):
            return "The app configuration value for \(key) cannot be a placeholder in Production."
        }
    }
}
