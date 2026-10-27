import Foundation

public struct AppConfigurationLoader: Sendable {
    public enum Key {
        public static let environment = "ShelfSortEnvironment"
        public static let displayName = "CFBundleDisplayName"
        public static let bundleIdentifier = "CFBundleIdentifier"
        public static let apiBaseURL = "ShelfSortAPIBaseURL"
        public static let supabasePublishableKey = "ShelfSortSupabasePublishableKey"
        public static let requestTimeoutSeconds = "ShelfSortRequestTimeoutSeconds"
        public static let minimumLogLevel = "ShelfSortMinimumLogLevel"
        public static let firebaseEnabled = "ShelfSortFirebaseEnabled"
        public static let advertisingEnabled = "ShelfSortAdvertisingEnabled"
        public static let trackingEnabled = "ShelfSortTrackingEnabled"
        public static let adMobApplicationID = "GADApplicationIdentifier"
        public static let adMobBannerUnitID = "ShelfSortAdMobBannerUnitID"
        public static let adMobInterstitialUnitID = "ShelfSortAdMobInterstitialUnitID"
        public static let adMobRewardedUnitID = "ShelfSortAdMobRewardedUnitID"
        public static let storeProductIDs = "ShelfSortStoreProductIDs"
        public static let trackingUsageDescription = "NSUserTrackingUsageDescription"
    }

    private static let infoDictionaryKeys = [
        Key.environment,
        Key.displayName,
        Key.bundleIdentifier,
        Key.apiBaseURL,
        Key.supabasePublishableKey,
        Key.requestTimeoutSeconds,
        Key.minimumLogLevel,
        Key.firebaseEnabled,
        Key.advertisingEnabled,
        Key.trackingEnabled,
        Key.adMobApplicationID,
        Key.adMobBannerUnitID,
        Key.adMobInterstitialUnitID,
        Key.adMobRewardedUnitID,
        Key.storeProductIDs,
        Key.trackingUsageDescription,
    ]

    public init() {}

    public func load(from bundle: Bundle = .main) throws -> AppConfiguration {
        try load(fromInfoDictionary: bundle.infoDictionary ?? [:])
    }

    public func load(fromInfoDictionary infoDictionary: [String: Any]) throws -> AppConfiguration {
        var values: [String: String] = [:]

        for key in Self.infoDictionaryKeys {
            guard let value = infoDictionary[key] else { continue }

            switch value {
            case let string as String:
                values[key] = string
            case let number as NSNumber:
                values[key] = number.stringValue
            default:
                throw ConfigurationError.invalidValue(
                    key: key,
                    reason: "Expected a string or number in Info.plist."
                )
            }
        }

        return try load(from: values)
    }

    public func load(from values: [String: String]) throws -> AppConfiguration {
        let environment = try parseEnvironment(values)
        let integrations = IntegrationConfiguration(
            firebaseEnabled: try parseBoolean(for: Key.firebaseEnabled, in: values),
            advertisingEnabled: try parseBoolean(for: Key.advertisingEnabled, in: values),
            trackingEnabled: try parseBoolean(for: Key.trackingEnabled, in: values)
        )
        let advertising = AdvertisingConfiguration(
            applicationID: optionalValue(for: Key.adMobApplicationID, in: values),
            bannerUnitID: optionalValue(for: Key.adMobBannerUnitID, in: values),
            interstitialUnitID: optionalValue(for: Key.adMobInterstitialUnitID, in: values),
            rewardedUnitID: optionalValue(for: Key.adMobRewardedUnitID, in: values)
        )
        let trackingUsageDescription = optionalValue(
            for: Key.trackingUsageDescription,
            in: values
        )

        try validateIntegrations(
            environment: environment,
            integrations: integrations,
            advertising: advertising,
            trackingUsageDescription: trackingUsageDescription
        )

        return AppConfiguration(
            environment: environment,
            displayName: try requiredValue(for: Key.displayName, in: values),
            bundleIdentifier: try requiredValue(for: Key.bundleIdentifier, in: values),
            apiBaseURL: try parseURL(values),
            supabasePublishableKey: try requiredValue(
                for: Key.supabasePublishableKey,
                in: values
            ),
            requestTimeout: try parseTimeout(values),
            minimumLogLevel: try parseLogLevel(values),
            integrations: integrations,
            advertising: advertising,
            storeProductIDs: try parseProductIDs(values),
            trackingUsageDescription: trackingUsageDescription
        )
    }

    private func parseEnvironment(_ values: [String: String]) throws -> AppEnvironment {
        let rawValue = try requiredValue(for: Key.environment, in: values).lowercased()
        guard let environment = AppEnvironment(rawValue: rawValue) else {
            throw ConfigurationError.invalidValue(
                key: Key.environment,
                reason: "Expected development or production."
            )
        }
        return environment
    }

    private func parseURL(_ values: [String: String]) throws -> URL {
        let rawValue = try requiredValue(for: Key.apiBaseURL, in: values)
        guard
            let url = URL(string: rawValue),
            let scheme = url.scheme?.lowercased(),
            ["http", "https"].contains(scheme),
            url.host != nil
        else {
            throw ConfigurationError.invalidValue(
                key: Key.apiBaseURL,
                reason: "Expected an absolute HTTP or HTTPS URL."
            )
        }
        return url
    }

    private func parseTimeout(_ values: [String: String]) throws -> TimeInterval {
        let rawValue = try requiredValue(for: Key.requestTimeoutSeconds, in: values)
        guard let timeout = TimeInterval(rawValue), timeout.isFinite, timeout > 0 else {
            throw ConfigurationError.invalidValue(
                key: Key.requestTimeoutSeconds,
                reason: "Expected a positive number of seconds."
            )
        }
        return timeout
    }

    private func parseLogLevel(_ values: [String: String]) throws -> LogLevel {
        let rawValue = try requiredValue(for: Key.minimumLogLevel, in: values).lowercased()
        guard let level = LogLevel(configurationValue: rawValue) else {
            throw ConfigurationError.invalidValue(
                key: Key.minimumLogLevel,
                reason: "Expected debug, info, notice, warning, error, or critical."
            )
        }
        return level
    }

    private func parseBoolean(
        for key: String,
        in values: [String: String]
    ) throws -> Bool {
        switch try requiredValue(for: key, in: values).lowercased() {
        case "yes", "true", "1":
            return true
        case "no", "false", "0":
            return false
        default:
            throw ConfigurationError.invalidValue(
                key: key,
                reason: "Expected YES or NO."
            )
        }
    }

    private func parseProductIDs(_ values: [String: String]) throws -> Set<ProductID> {
        guard let rawValue = optionalValue(for: Key.storeProductIDs, in: values) else {
            return []
        }

        let components = rawValue.split(separator: ",", omittingEmptySubsequences: false)
        let identifiers = components.map {
            $0.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard identifiers.allSatisfy({ !$0.isEmpty }) else {
            throw ConfigurationError.invalidValue(
                key: Key.storeProductIDs,
                reason: "Expected comma-separated, non-empty product identifiers."
            )
        }

        return Set(identifiers.map { ProductID(rawValue: $0) })
    }

    private func validateIntegrations(
        environment: AppEnvironment,
        integrations: IntegrationConfiguration,
        advertising: AdvertisingConfiguration,
        trackingUsageDescription: String?
    ) throws {
        if integrations.advertisingEnabled {
            let identifiers = [
                Key.adMobApplicationID: advertising.applicationID,
                Key.adMobBannerUnitID: advertising.bannerUnitID,
                Key.adMobInterstitialUnitID: advertising.interstitialUnitID,
                Key.adMobRewardedUnitID: advertising.rewardedUnitID,
            ]

            for (key, identifier) in identifiers {
                guard let identifier else {
                    throw ConfigurationError.missingValue(key: key)
                }
                if environment == .production, Self.isPlaceholderAdIdentifier(identifier) {
                    throw ConfigurationError.placeholderNotAllowed(key: key)
                }
            }
        }

        if integrations.trackingEnabled, trackingUsageDescription == nil {
            throw ConfigurationError.missingValue(key: Key.trackingUsageDescription)
        }
    }

    private func requiredValue(
        for key: String,
        in values: [String: String]
    ) throws -> String {
        guard let value = optionalValue(for: key, in: values) else {
            throw ConfigurationError.missingValue(key: key)
        }
        return value
    }

    private func optionalValue(
        for key: String,
        in values: [String: String]
    ) -> String? {
        guard let value = values[key]?.trimmingCharacters(in: .whitespacesAndNewlines),
              !value.isEmpty
        else {
            return nil
        }
        return value
    }

    private static func isPlaceholderAdIdentifier(_ identifier: String) -> Bool {
        let normalized = identifier.lowercased()
        return normalized.hasPrefix("ca-app-pub-3940256099942544")
            || normalized.contains("ca-app-pub-0000000000000000")
            || normalized.contains("placeholder")
            || normalized.contains("your-ad")
    }
}

private extension LogLevel {
    init?(configurationValue: String) {
        switch configurationValue {
        case "debug": self = .debug
        case "info": self = .info
        case "notice": self = .notice
        case "warning": self = .warning
        case "error": self = .error
        case "critical": self = .critical
        default: return nil
        }
    }
}
