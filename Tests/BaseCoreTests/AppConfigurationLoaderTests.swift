import XCTest
@testable import BaseCore

final class AppConfigurationLoaderTests: XCTestCase {
    private let loader = AppConfigurationLoader()

    func testLoadsDevelopmentConfiguration() throws {
        let configuration = try loader.load(from: values())

        XCTAssertEqual(configuration.environment, .development)
        XCTAssertEqual(configuration.displayName, "ShelfSort Dev")
        XCTAssertEqual(configuration.bundleIdentifier, "com.yourcompany.shelfsort.dev")
        XCTAssertEqual(configuration.apiBaseURL, URL(string: "https://example.invalid"))
        XCTAssertEqual(configuration.supabasePublishableKey, "sb_publishable_test")
        XCTAssertEqual(configuration.requestTimeout, 30)
        XCTAssertEqual(configuration.minimumLogLevel, .debug)
        XCTAssertTrue(configuration.integrations.advertisingEnabled)
        XCTAssertEqual(configuration.advertising.bannerUnitID, "test-banner")
        XCTAssertEqual(
            configuration.storeProductIDs,
            Set([
                ProductID(rawValue: "consumable.small"),
                ProductID(rawValue: "premium"),
            ])
        )
    }

    func testAllowsDisabledProductionIntegrationsWithoutIdentifiers() throws {
        var productionValues = values()
        productionValues[AppConfigurationLoader.Key.environment] = "production"
        productionValues[AppConfigurationLoader.Key.advertisingEnabled] = "NO"
        productionValues[AppConfigurationLoader.Key.trackingEnabled] = "NO"
        productionValues[AppConfigurationLoader.Key.adMobApplicationID] = ""
        productionValues[AppConfigurationLoader.Key.adMobBannerUnitID] = ""
        productionValues[AppConfigurationLoader.Key.adMobInterstitialUnitID] = ""
        productionValues[AppConfigurationLoader.Key.adMobRewardedUnitID] = ""
        productionValues[AppConfigurationLoader.Key.trackingUsageDescription] = ""

        let configuration = try loader.load(from: productionValues)

        XCTAssertEqual(configuration.environment, .production)
        XCTAssertFalse(configuration.integrations.advertisingEnabled)
        XCTAssertNil(configuration.advertising.applicationID)
    }

    func testRejectsMissingIdentifierWhenAdvertisingIsEnabled() {
        var invalidValues = values()
        invalidValues[AppConfigurationLoader.Key.adMobBannerUnitID] = ""

        XCTAssertThrowsError(try loader.load(from: invalidValues)) { error in
            XCTAssertEqual(
                error as? ConfigurationError,
                .missingValue(key: AppConfigurationLoader.Key.adMobBannerUnitID)
            )
        }
    }

    func testRejectsGoogleTestIdentifierInProduction() {
        var productionValues = values()
        productionValues[AppConfigurationLoader.Key.environment] = "production"
        productionValues[AppConfigurationLoader.Key.adMobApplicationID] =
            "ca-app-pub-3940256099942544~1458002511"

        XCTAssertThrowsError(try loader.load(from: productionValues)) { error in
            XCTAssertEqual(
                error as? ConfigurationError,
                .placeholderNotAllowed(key: AppConfigurationLoader.Key.adMobApplicationID)
            )
        }
    }

    func testRejectsInvalidBoolean() {
        var invalidValues = values()
        invalidValues[AppConfigurationLoader.Key.firebaseEnabled] = "sometimes"

        XCTAssertThrowsError(try loader.load(from: invalidValues)) { error in
            XCTAssertEqual(
                error as? ConfigurationError,
                .invalidValue(
                    key: AppConfigurationLoader.Key.firebaseEnabled,
                    reason: "Expected YES or NO."
                )
            )
        }
    }

    func testLoadsSupportedInfoDictionaryValueTypes() throws {
        var infoDictionary = values().reduce(into: [String: Any]()) {
            $0[$1.key] = $1.value
        }
        infoDictionary[AppConfigurationLoader.Key.requestTimeoutSeconds] = NSNumber(value: 45)
        infoDictionary[AppConfigurationLoader.Key.firebaseEnabled] = NSNumber(value: false)
        infoDictionary[AppConfigurationLoader.Key.advertisingEnabled] = NSNumber(value: true)
        infoDictionary[AppConfigurationLoader.Key.trackingEnabled] = NSNumber(value: true)

        let configuration = try loader.load(fromInfoDictionary: infoDictionary)

        XCTAssertEqual(configuration.requestTimeout, 45)
        XCTAssertFalse(configuration.integrations.firebaseEnabled)
        XCTAssertTrue(configuration.integrations.advertisingEnabled)
        XCTAssertTrue(configuration.integrations.trackingEnabled)
    }

    func testRejectsUnsupportedInfoDictionaryValueType() {
        var infoDictionary = values().reduce(into: [String: Any]()) {
            $0[$1.key] = $1.value
        }
        infoDictionary[AppConfigurationLoader.Key.apiBaseURL] = ["https://example.invalid"]

        XCTAssertThrowsError(try loader.load(fromInfoDictionary: infoDictionary)) { error in
            XCTAssertEqual(
                error as? ConfigurationError,
                .invalidValue(
                    key: AppConfigurationLoader.Key.apiBaseURL,
                    reason: "Expected a string or number in Info.plist."
                )
            )
        }
    }

    func testRejectsMalformedProductList() {
        var invalidValues = values()
        invalidValues[AppConfigurationLoader.Key.storeProductIDs] = "premium,,monthly"

        XCTAssertThrowsError(try loader.load(from: invalidValues)) { error in
            XCTAssertEqual(
                error as? ConfigurationError,
                .invalidValue(
                    key: AppConfigurationLoader.Key.storeProductIDs,
                    reason: "Expected comma-separated, non-empty product identifiers."
                )
            )
        }
    }

    private func values() -> [String: String] {
        [
            AppConfigurationLoader.Key.environment: "development",
            AppConfigurationLoader.Key.displayName: "ShelfSort Dev",
            AppConfigurationLoader.Key.bundleIdentifier: "com.yourcompany.shelfsort.dev",
            AppConfigurationLoader.Key.apiBaseURL: "https://example.invalid",
            AppConfigurationLoader.Key.supabasePublishableKey: "sb_publishable_test",
            AppConfigurationLoader.Key.requestTimeoutSeconds: "30",
            AppConfigurationLoader.Key.minimumLogLevel: "debug",
            AppConfigurationLoader.Key.firebaseEnabled: "NO",
            AppConfigurationLoader.Key.advertisingEnabled: "YES",
            AppConfigurationLoader.Key.trackingEnabled: "YES",
            AppConfigurationLoader.Key.adMobApplicationID: "test-application",
            AppConfigurationLoader.Key.adMobBannerUnitID: "test-banner",
            AppConfigurationLoader.Key.adMobInterstitialUnitID: "test-interstitial",
            AppConfigurationLoader.Key.adMobRewardedUnitID: "test-rewarded",
            AppConfigurationLoader.Key.storeProductIDs: "consumable.small, premium",
            AppConfigurationLoader.Key.trackingUsageDescription: "Used to measure advertising.",
        ]
    }
}
