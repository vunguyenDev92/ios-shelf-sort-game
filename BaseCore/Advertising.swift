import Foundation

public enum ConsentStatus: String, Codable, Sendable {
    case unknown
    case required
    case notRequired
    case obtained
    case unavailable
}

public enum PrivacyOptionsRequirement: String, Codable, Sendable {
    case unknown
    case notRequired
    case required
}

public enum TrackingAuthorizationState: String, Codable, Sendable {
    case notDetermined
    case restricted
    case denied
    case authorized
    case unavailable
}

public enum TrackingRequestPolicy: Equatable, Sendable {
    case disabled
    case whenNeeded
}

public struct AdvertisingConsentState: Equatable, Sendable {
    public let status: ConsentStatus
    public let canRequestAds: Bool
    public let privacyOptionsRequirement: PrivacyOptionsRequirement
    public let trackingAuthorization: TrackingAuthorizationState

    public init(
        status: ConsentStatus,
        canRequestAds: Bool,
        privacyOptionsRequirement: PrivacyOptionsRequirement = .unknown,
        trackingAuthorization: TrackingAuthorizationState = .notDetermined
    ) {
        self.status = status
        self.canRequestAds = canRequestAds
        self.privacyOptionsRequirement = privacyOptionsRequirement
        self.trackingAuthorization = trackingAuthorization
    }
}

public enum AdFormat: String, Codable, Sendable {
    case banner
    case interstitial
    case rewarded
}

public struct AdPlacement: Hashable, Codable, Sendable {
    public let id: String
    public let format: AdFormat

    public init(id: String, format: AdFormat) {
        self.id = id
        self.format = format
    }
}

public enum AdLifecycleState: Equatable, Sendable {
    case idle
    case loading
    case loaded
    case presenting
    case dismissed
    case failed(reason: String)
}

public enum AdPresentationResult: Equatable, Sendable {
    case dismissed
    case rewardEarned(AdReward)
    case unavailable
}

public struct AdReward: Equatable, Sendable {
    public let amount: Decimal
    public let type: String

    public init(amount: Decimal, type: String) {
        self.amount = amount
        self.type = type
    }
}

public enum AdRevenuePrecision: String, Codable, Sendable {
    case unknown
    case estimated
    case publisherProvided
    case precise
}

public struct AdRevenue: Equatable, Sendable {
    public let valueMicros: Int64
    public let currencyCode: String
    public let precision: AdRevenuePrecision
    public let networkName: String?
    public let mediationAdapterName: String?
    public let format: AdFormat
    public let placementID: String
    public let adUnitID: String

    public var value: Decimal {
        Decimal(valueMicros) / Decimal(1_000_000)
    }

    public init(
        valueMicros: Int64,
        currencyCode: String,
        precision: AdRevenuePrecision,
        networkName: String? = nil,
        mediationAdapterName: String? = nil,
        format: AdFormat,
        placementID: String,
        adUnitID: String
    ) {
        self.valueMicros = valueMicros
        self.currencyCode = currencyCode
        self.precision = precision
        self.networkName = networkName
        self.mediationAdapterName = mediationAdapterName
        self.format = format
        self.placementID = placementID
        self.adUnitID = adUnitID
    }
}

public enum AdvertisingError: Error, Equatable, Sendable {
    case consentRequired
    case ineligible
    case unavailable
    case alreadyPresenting
    case loadFailed(reason: String)
    case presentationFailed(reason: String)
}

public protocol ConsentManaging: Sendable {
    func currentState() async -> AdvertisingConsentState
    func requestConsent() async throws -> AdvertisingConsentState
    func presentPrivacyOptions() async throws -> AdvertisingConsentState
    func requestTrackingAuthorization(policy: TrackingRequestPolicy) async -> TrackingAuthorizationState
}

public protocol AdEligibilityProviding: Sendable {
    func canRequestAds(for placement: AdPlacement) async -> Bool
}

public protocol BannerAdServing: Sendable {
    func loadBanner(for placement: AdPlacement) async throws
    func state(for placement: AdPlacement) async -> AdLifecycleState
}

public protocol FullScreenAdServing: Sendable {
    func load(_ placement: AdPlacement) async throws
    func state(for placement: AdPlacement) async -> AdLifecycleState
    func present(_ placement: AdPlacement) async throws -> AdPresentationResult
}

public protocol AdvertisingProvider: BannerAdServing, FullScreenAdServing {}

public protocol AdvertisingProviderFactory: Sendable {
    func makeProvider() async throws -> any AdvertisingProvider
}
