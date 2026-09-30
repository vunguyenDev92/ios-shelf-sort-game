import Foundation

public struct ProductID: RawRepresentable, Hashable, Codable, Sendable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }
}

public enum PurchaseProductKind: String, Codable, Sendable {
    case consumable
    case nonConsumable
    case autoRenewableSubscription
}

public struct Money: Equatable, Codable, Sendable {
    /// The amount in the currency's minor unit (for example, cents for USD).
    public let minorUnits: Int64
    public let currencyCode: String

    public init(minorUnits: Int64, currencyCode: String) {
        self.minorUnits = minorUnits
        self.currencyCode = currencyCode
    }
}

public struct PurchaseProduct: Equatable, Sendable {
    public let id: ProductID
    public let kind: PurchaseProductKind
    public let displayName: String
    public let description: String
    public let price: Money
    public let displayPrice: String

    public init(
        id: ProductID,
        kind: PurchaseProductKind,
        displayName: String,
        description: String,
        price: Money,
        displayPrice: String
    ) {
        self.id = id
        self.kind = kind
        self.displayName = displayName
        self.description = description
        self.price = price
        self.displayPrice = displayPrice
    }
}

public enum PurchaseEnvironment: String, Codable, Sendable {
    case sandbox
    case production
    case localTesting
    case unknown
}

public enum PurchaseRevocationReason: String, Codable, Sendable {
    case refunded
    case familySharingRevoked
    case unknown
}

public enum SubscriptionRenewalState: String, Codable, Sendable {
    case subscribed
    case inGracePeriod
    case inBillingRetry
    case expired
    case revoked
}

public struct PurchaseTransaction: Equatable, Sendable {
    public let id: String
    public let originalID: String
    public let productID: ProductID
    public let productKind: PurchaseProductKind
    public let purchasedAt: Date
    public let expiresAt: Date?
    public let revocationDate: Date?
    public let revocationReason: PurchaseRevocationReason?
    public let environment: PurchaseEnvironment
    public let appAccountToken: UUID?
    public let isUpgraded: Bool
    public let subscriptionState: SubscriptionRenewalState?
    public let signedRepresentation: String?

    public var isRevoked: Bool { revocationDate != nil }

    public init(
        id: String,
        originalID: String? = nil,
        productID: ProductID,
        productKind: PurchaseProductKind = .nonConsumable,
        purchasedAt: Date,
        expiresAt: Date? = nil,
        revocationDate: Date? = nil,
        revocationReason: PurchaseRevocationReason? = nil,
        environment: PurchaseEnvironment = .unknown,
        appAccountToken: UUID? = nil,
        isUpgraded: Bool = false,
        subscriptionState: SubscriptionRenewalState? = nil,
        signedRepresentation: String? = nil
    ) {
        self.id = id
        self.originalID = originalID ?? id
        self.productID = productID
        self.productKind = productKind
        self.purchasedAt = purchasedAt
        self.expiresAt = expiresAt
        self.revocationDate = revocationDate
        self.revocationReason = revocationReason
        self.environment = environment
        self.appAccountToken = appAccountToken
        self.isUpgraded = isUpgraded
        self.subscriptionState = subscriptionState
        self.signedRepresentation = signedRepresentation
    }
}

public enum TransactionVerification: Equatable, Sendable {
    case verified(PurchaseTransaction)
    case unverified(reason: String)
}

public enum PurchaseResult: Equatable, Sendable {
    case completed(PurchaseTransaction)
    case pending
    case cancelled
    case unverified(reason: String)
}

public enum EntitlementStatus: String, Codable, Sendable {
    case active
    case gracePeriod
    case billingRetry
    case expired
    case revoked
}

public struct PurchaseEntitlement: Equatable, Sendable {
    public let productID: ProductID
    public let transactionID: String
    public let status: EntitlementStatus
    public let expiresAt: Date?

    public init(
        productID: ProductID,
        transactionID: String,
        status: EntitlementStatus,
        expiresAt: Date? = nil
    ) {
        self.productID = productID
        self.transactionID = transactionID
        self.status = status
        self.expiresAt = expiresAt
    }
}

public struct PurchaseValidationRequest: Equatable, Sendable {
    public let transaction: PurchaseTransaction

    public init(transaction: PurchaseTransaction) {
        self.transaction = transaction
    }
}

public enum PurchaseValidationDecision: Equatable, Sendable {
    case granted(PurchaseEntitlement)
    case denied(reason: String)
}

public enum PurchaseError: Error, Equatable, Sendable {
    case productNotFound(ProductID)
    case purchasesUnavailable
    case verificationFailed(reason: String)
    case consumableDeliveryFailed(productID: ProductID, reason: String)
    case failed(reason: String)
}

public protocol PurchaseBackendValidating: Sendable {
    func validate(_ request: PurchaseValidationRequest) async throws -> PurchaseValidationDecision
}

public protocol ConsumableDelivering: Sendable {
    /// Implementations must be idempotent for the supplied transaction ID.
    func deliver(_ transaction: PurchaseTransaction) async throws
    func hasDelivered(transactionID: String) async throws -> Bool
}

public protocol PurchaseServicing: Sendable {
    func products(for identifiers: Set<ProductID>) async throws -> [PurchaseProduct]
    func purchase(_ product: PurchaseProduct) async throws -> PurchaseResult
    func currentEntitlements() async throws -> [PurchaseEntitlement]
    func restorePurchases() async throws -> [PurchaseEntitlement]
    func transactionUpdates() -> AsyncStream<TransactionVerification>
}

@available(*, deprecated, renamed: "PurchaseServicing")
public typealias PurchaseProviding = PurchaseServicing
