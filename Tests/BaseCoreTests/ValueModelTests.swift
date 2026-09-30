import XCTest
@testable import BaseCore

final class ValueModelTests: XCTestCase {
    func testAppErrorSeparatesTechnicalAndSafePresentationDetails() {
        let presentation = ErrorPresentation(
            title: "Offline",
            message: "Check your connection.",
            recoveryAction: .retry
        )
        let error = AppError(
            category: .networking,
            code: "offline",
            technicalMessage: "NSURLErrorNotConnectedToInternet",
            presentation: presentation,
            isRetryable: true
        )

        XCTAssertEqual(error.localizedDescription, presentation.message)
        XCTAssertEqual(error.technicalMessage, "NSURLErrorNotConnectedToInternet")
        XCTAssertEqual(error.presentation, presentation)
        XCTAssertTrue(error.isRetryable)
    }

    func testProductIDPreservesRawValue() {
        let identifier = ProductID(rawValue: "subscription.monthly")

        XCTAssertEqual(identifier.rawValue, "subscription.monthly")
    }

    func testLogLevelsHaveExpectedOrdering() {
        XCTAssertLessThan(LogLevel.debug, .critical)
    }

    func testAdRevenueConvertsPositiveMicrosToDecimalCurrencyValue() {
        let revenue = AdRevenue(
            valueMicros: 1_234_567,
            currencyCode: "USD",
            precision: .precise,
            format: .rewarded,
            placementID: "rewarded.continue",
            adUnitID: "test-unit"
        )

        XCTAssertEqual(revenue.value, Decimal(string: "1.234567"))
    }

    func testAdRevenuePreservesSubUnitAndNegativeMicrosExactly() {
        let oneMicro = AdRevenue(
            valueMicros: 1,
            currencyCode: "USD",
            precision: .estimated,
            format: .banner,
            placementID: "banner.home",
            adUnitID: "test-unit"
        )
        let negative = AdRevenue(
            valueMicros: -250_000,
            currencyCode: "USD",
            precision: .publisherProvided,
            format: .interstitial,
            placementID: "interstitial.level-end",
            adUnitID: "test-unit"
        )

        XCTAssertEqual(oneMicro.value, Decimal(string: "0.000001"))
        XCTAssertEqual(negative.value, Decimal(string: "-0.25"))
    }

    func testPurchaseTransactionDefaultsOriginalIDAndReportsRevocation() {
        let purchaseDate = Date(timeIntervalSince1970: 1_700_000_000)
        let transaction = PurchaseTransaction(
            id: "transaction-1",
            productID: ProductID(rawValue: "premium"),
            purchasedAt: purchaseDate,
            revocationDate: purchaseDate.addingTimeInterval(60),
            revocationReason: .refunded,
            environment: .sandbox
        )

        XCTAssertEqual(transaction.originalID, transaction.id)
        XCTAssertTrue(transaction.isRevoked)
        XCTAssertEqual(transaction.revocationReason, .refunded)
        XCTAssertEqual(transaction.environment, .sandbox)
    }

    func testPurchaseTransactionPreservesSubscriptionVerificationState() {
        let expirationDate = Date(timeIntervalSince1970: 1_800_000_000)
        let accountToken = UUID(uuidString: "6F9619FF-8B86-D011-B42D-00C04FC964FF")
        let transaction = PurchaseTransaction(
            id: "renewal-2",
            originalID: "renewal-1",
            productID: ProductID(rawValue: "subscription.monthly"),
            productKind: .autoRenewableSubscription,
            purchasedAt: Date(timeIntervalSince1970: 1_700_000_000),
            expiresAt: expirationDate,
            environment: .localTesting,
            appAccountToken: accountToken,
            isUpgraded: true,
            subscriptionState: .inGracePeriod,
            signedRepresentation: "signed-payload"
        )

        XCTAssertEqual(transaction.originalID, "renewal-1")
        XCTAssertEqual(transaction.productKind, .autoRenewableSubscription)
        XCTAssertEqual(transaction.expiresAt, expirationDate)
        XCTAssertEqual(transaction.appAccountToken, accountToken)
        XCTAssertTrue(transaction.isUpgraded)
        XCTAssertEqual(transaction.subscriptionState, .inGracePeriod)
        XCTAssertEqual(transaction.signedRepresentation, "signed-payload")
        XCTAssertFalse(transaction.isRevoked)
    }
}
