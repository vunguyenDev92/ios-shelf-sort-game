import Foundation
import XCTest
@testable import BaseCore

final class AnalyticsEventTests: XCTestCase {
    func testPurchaseCompletedIncludesApprovedVerifiedFieldsOnly() {
        let product = makeProduct()
        let transaction = PurchaseTransaction(
            id: "transaction-2",
            originalID: "transaction-1",
            productID: product.id,
            productKind: product.kind,
            purchasedAt: Date(timeIntervalSince1970: 1_700_000_000),
            revocationDate: Date(timeIntervalSince1970: 1_700_000_060),
            revocationReason: .refunded,
            environment: .sandbox,
            appAccountToken: UUID(uuidString: "6F9619FF-8B86-D011-B42D-00C04FC964FF"),
            isUpgraded: true,
            subscriptionState: .inGracePeriod,
            signedRepresentation: "signed-secret-payload"
        )

        let event = StandardAnalyticsEvents.purchaseCompleted(
            product: product,
            verifiedTransaction: transaction,
            quantity: 2
        )

        XCTAssertEqual(event.name, "purchase_completed")
        XCTAssertEqual(event.parameters["product_id"], .string("subscription.monthly"))
        XCTAssertEqual(event.parameters["product_kind"], .string("autoRenewableSubscription"))
        XCTAssertEqual(event.parameters["transaction_id"], .string("transaction-2"))
        XCTAssertEqual(event.parameters["original_transaction_id"], .string("transaction-1"))
        XCTAssertEqual(event.parameters["currency"], .string("USD"))
        XCTAssertEqual(event.parameters["value_minor_units"], .integer(499))
        XCTAssertEqual(event.parameters["quantity"], .integer(2))
        XCTAssertEqual(event.parameters["transaction_environment"], .string("sandbox"))
        XCTAssertEqual(event.parameters["is_upgraded"], .boolean(true))
        XCTAssertEqual(event.parameters["is_revoked"], .boolean(true))
        XCTAssertEqual(event.parameters["subscription_state"], .string("inGracePeriod"))
        XCTAssertNil(event.parameters["signed_transaction"])
        XCTAssertNil(event.parameters["signed_representation"])
        XCTAssertNil(event.parameters["app_account_token"])
        XCTAssertFalse(event.parameters.values.contains(.string("signed-secret-payload")))
    }

    func testPurchaseStartedClampsQuantityAndCancelledOmitsIt() {
        let product = makeProduct()
        let started = StandardAnalyticsEvents.purchaseStarted(product: product, quantity: 0)
        let cancelled = StandardAnalyticsEvents.purchaseCancelled(product: product)

        XCTAssertEqual(started.name, "purchase_started")
        XCTAssertEqual(started.parameters["quantity"], .integer(1))
        XCTAssertEqual(cancelled.name, "purchase_cancelled")
        XCTAssertNil(cancelled.parameters["quantity"])
    }

    func testPurchaseMapperDoesNotPutFailureDetailsIntoAnalytics() {
        let event = StandardAnalyticsEvents.purchaseFailed(
            product: makeProduct(),
            error: .failed(reason: "token=private-token email=person@example.invalid")
        )

        XCTAssertEqual(event.name, "purchase_failed")
        XCTAssertEqual(event.parameters["failure_code"], .string("provider_failure"))
        XCTAssertFalse(
            event.parameters.values.contains(
                .string("token=private-token email=person@example.invalid")
            )
        )
    }

    func testPurchaseEventReachesRecorderWithoutSignedRepresentation() async throws {
        let recorder = RecordingAnalyticsTracker()
        let tracker = CompositeAnalyticsTracker(trackers: [recorder])
        let product = makeProduct()
        let transaction = PurchaseTransaction(
            id: "transaction-2",
            productID: product.id,
            productKind: product.kind,
            purchasedAt: Date(),
            signedRepresentation: "signed-secret-payload"
        )

        await tracker.track(
            StandardAnalyticsEvents.purchaseCompleted(
                product: product,
                verifiedTransaction: transaction
            )
        )

        let recording = await recorder.snapshot()
        let event = try XCTUnwrap(recording.events.first)
        XCTAssertFalse(event.parameters.values.contains(.string("signed-secret-payload")))
    }

    func testAdRevenueMapsMicrosAndOptionalProviderMetadata() {
        let event = StandardAnalyticsEvents.adRevenuePaid(
            AdRevenue(
                valueMicros: 1_234_567,
                currencyCode: "USD",
                precision: .precise,
                networkName: "Example Network",
                mediationAdapterName: "Example Adapter",
                format: .rewarded,
                placementID: "rewarded.continue",
                adUnitID: "test-unit"
            )
        )

        XCTAssertEqual(event.name, "ad_revenue_paid")
        XCTAssertEqual(event.parameters["ad_format"], .string("rewarded"))
        XCTAssertEqual(event.parameters["placement_id"], .string("rewarded.continue"))
        XCTAssertEqual(event.parameters["ad_unit_id"], .string("test-unit"))
        XCTAssertEqual(event.parameters["currency"], .string("USD"))
        XCTAssertEqual(event.parameters["value"], .double(1.234567))
        XCTAssertEqual(event.parameters["value_micros"], .integer(1_234_567))
        XCTAssertEqual(event.parameters["precision"], .string("precise"))
        XCTAssertEqual(event.parameters["network_name"], .string("Example Network"))
        XCTAssertEqual(event.parameters["mediation_adapter_name"], .string("Example Adapter"))
    }

    func testRewardMappingUsesPlacementAndTypedRewardFields() {
        let event = StandardAnalyticsEvents.adRewardEarned(
            AdPlacement(id: "rewarded.continue", format: .rewarded),
            reward: AdReward(amount: Decimal(string: "2.5")!, type: "coins")
        )

        XCTAssertEqual(event.name, "ad_reward_earned")
        XCTAssertEqual(event.parameters["ad_format"], .string("rewarded"))
        XCTAssertEqual(event.parameters["placement_id"], .string("rewarded.continue"))
        XCTAssertEqual(event.parameters["reward_amount"], .double(2.5))
        XCTAssertEqual(event.parameters["reward_type"], .string("coins"))
    }

    func testEntitlementMappingIncludesOptionalExpiration() {
        let event = StandardAnalyticsEvents.entitlementChanged(
            PurchaseEntitlement(
                productID: ProductID(rawValue: "subscription.monthly"),
                transactionID: "transaction-2",
                status: .gracePeriod,
                expiresAt: Date(timeIntervalSince1970: 1_800_000_000)
            )
        )

        XCTAssertEqual(event.name, "entitlement_changed")
        XCTAssertEqual(event.parameters["product_id"], .string("subscription.monthly"))
        XCTAssertEqual(event.parameters["transaction_id"], .string("transaction-2"))
        XCTAssertEqual(event.parameters["entitlement_status"], .string("gracePeriod"))
        XCTAssertEqual(event.parameters["expires_at_epoch_seconds"], .integer(1_800_000_000))
    }

    func testLifecycleFactoriesEmitOneStableEventPerTransition() {
        let placement = AdPlacement(id: "banner.home", format: .banner)
        let entitlement = PurchaseEntitlement(
            productID: ProductID(rawValue: "premium"),
            transactionID: "transaction-1",
            status: .active
        )

        let events = [
            StandardAnalyticsEvents.appLaunch(environment: .development),
            StandardAnalyticsEvents.screenView(name: "dashboard"),
            StandardAnalyticsEvents.userAction(name: "retry_selected"),
            StandardAnalyticsEvents.restoreStarted(),
            StandardAnalyticsEvents.restoreCompleted(entitlements: [entitlement]),
            StandardAnalyticsEvents.entitlementChanged(entitlement),
            StandardAnalyticsEvents.adRequested(placement),
            StandardAnalyticsEvents.adLoaded(placement),
            StandardAnalyticsEvents.adShown(placement),
            StandardAnalyticsEvents.adClicked(placement),
        ]

        XCTAssertEqual(
            events.map(\.name),
            [
                "app_launch",
                "screen_view",
                "user_action",
                "restore_started",
                "restore_completed",
                "entitlement_changed",
                "ad_requested",
                "ad_loaded",
                "ad_shown",
                "ad_clicked",
            ]
        )
    }

    func testErrorFactoriesUseStaticCodesInsteadOfProviderReasons() {
        let placement = AdPlacement(id: "interstitial.level-end", format: .interstitial)
        let adEvent = StandardAnalyticsEvents.adFailed(
            placement,
            error: .loadFailed(reason: "email=person@example.invalid")
        )
        let restoreEvent = StandardAnalyticsEvents.restoreFailed(
            error: .verificationFailed(reason: "signed-secret-payload")
        )

        XCTAssertEqual(adEvent.parameters["failure_code"], .string("load_failed"))
        XCTAssertEqual(restoreEvent.parameters["failure_code"], .string("verification_failed"))
        XCTAssertFalse(adEvent.parameters.values.contains(.string("email=person@example.invalid")))
        XCTAssertFalse(restoreEvent.parameters.values.contains(.string("signed-secret-payload")))
    }

    func testShelfSortGameplayFactoriesUseStableNamesAndTypedStaticValues() {
        let completion = ShelfSortCompletionResult(
            mode: .campaign,
            contentID: "42",
            stars: .three,
            elapsedTime: 74.2,
            remainingTime: 45.8,
            moves: 12
        )
        let events = [
            StandardAnalyticsEvents.shelfSortLevelStarted(
                levelID: 42,
                difficulty: .hard,
                source: .dailyChallenge
            ),
            StandardAnalyticsEvents.shelfSortLevelCompleted(
                levelID: 42,
                difficulty: .hard,
                source: .dailyChallenge,
                completion: completion
            ),
            StandardAnalyticsEvents.shelfSortLevelFailed(
                levelID: 42,
                difficulty: .hard,
                source: .retry,
                reason: .stuck,
                moves: 18
            ),
            StandardAnalyticsEvents.shelfSortHintUsed(levelID: 42, difficulty: .hard),
        ]

        XCTAssertEqual(
            events.map(\.name),
            [
                "level_started",
                "level_completed",
                "level_failed",
                "hint_used",
            ]
        )
        XCTAssertEqual(events[0].parameters["level_id"], .integer(42))
        XCTAssertEqual(events[0].parameters["difficulty"], .string("hard"))
        XCTAssertEqual(events[0].parameters["source"], .string("dailyChallenge"))
        XCTAssertEqual(events[1].parameters["stars"], .integer(3))
        XCTAssertEqual(events[1].parameters["move_count"], .integer(12))
        XCTAssertEqual(events[1].parameters["time_remaining_seconds"], .integer(45))
        XCTAssertEqual(events[2].parameters["failure_code"], .string("stuck"))
        XCTAssertEqual(events[2].parameters["source"], .string("retry"))
        XCTAssertEqual(events[3].parameters["source"], .string("levelMap"))
        XCTAssertNil(events[0].parameters["user_id"])
        XCTAssertNil(events[0].parameters["challenge_id"])
        XCTAssertEqual(events[1].parameters["elapsed_time_seconds"], .integer(74))
    }

    private func makeProduct() -> PurchaseProduct {
        PurchaseProduct(
            id: ProductID(rawValue: "subscription.monthly"),
            kind: .autoRenewableSubscription,
            displayName: "Monthly",
            description: "Private provider description must not be mapped.",
            price: Money(minorUnits: 499, currencyCode: "USD"),
            displayPrice: "$4.99"
        )
    }
}
