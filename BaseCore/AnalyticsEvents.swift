import Foundation

public enum ShelfSortGameplaySource: String, Codable, CaseIterable, Sendable {
    case levelMap
    case dailyChallenge
    case retry
}

public enum ShelfSortAbandonReason: String, Codable, CaseIterable, Sendable {
    case home
    case levelChanged
}

/// Project-owned analytics events with stable names and privacy-reviewed parameters.
///
/// Call one factory for each explicit lifecycle transition. Provider SDK adapters may translate these
/// events to provider-specific schemas, but feature code should not construct provider event names.
public enum StandardAnalyticsEvents {
    public static func appLaunch(environment: AppEnvironment) -> AnalyticsEvent {
        AnalyticsEvent(
            name: "app_launch",
            parameters: ["environment": .string(environment.rawValue)]
        )
    }

    /// The supplied name must be a static route or screen identifier, never user-provided text.
    public static func screenView(name: String) -> AnalyticsEvent {
        AnalyticsEvent(
            name: "screen_view",
            parameters: ["screen_name": .string(name)]
        )
    }

    /// The supplied name must be a static application action, never user-provided text.
    public static func userAction(name: String) -> AnalyticsEvent {
        AnalyticsEvent(
            name: "user_action",
            parameters: ["action_name": .string(name)]
        )
    }

    public static func purchaseStarted(
        product: PurchaseProduct,
        quantity: Int = 1
    ) -> AnalyticsEvent {
        AnalyticsEvent(
            name: "purchase_started",
            parameters: productParameters(product, quantity: quantity)
        )
    }

    /// Creates the completion event for a transaction already verified by the purchase service.
    /// Signed transaction data and app-account tokens are deliberately excluded.
    public static func purchaseCompleted(
        product: PurchaseProduct,
        verifiedTransaction transaction: PurchaseTransaction,
        quantity: Int = 1
    ) -> AnalyticsEvent {
        var parameters = productParameters(product, quantity: quantity)
        parameters["transaction_id"] = .string(transaction.id)
        parameters["original_transaction_id"] = .string(transaction.originalID)
        parameters["transaction_environment"] = .string(transaction.environment.rawValue)
        parameters["is_upgraded"] = .boolean(transaction.isUpgraded)
        parameters["is_revoked"] = .boolean(transaction.isRevoked)
        if let subscriptionState = transaction.subscriptionState {
            parameters["subscription_state"] = .string(subscriptionState.rawValue)
        }

        return AnalyticsEvent(name: "purchase_completed", parameters: parameters)
    }

    public static func purchaseCancelled(product: PurchaseProduct) -> AnalyticsEvent {
        AnalyticsEvent(
            name: "purchase_cancelled",
            parameters: productParameters(product)
        )
    }

    public static func purchaseFailed(
        product: PurchaseProduct? = nil,
        error: PurchaseError
    ) -> AnalyticsEvent {
        var parameters = product.map { productParameters($0) } ?? [:]
        parameters["failure_code"] = .string(purchaseFailureCode(error))
        return AnalyticsEvent(name: "purchase_failed", parameters: parameters)
    }

    public static func restoreStarted() -> AnalyticsEvent {
        AnalyticsEvent(name: "restore_started")
    }

    public static func restoreCompleted(
        entitlements: [PurchaseEntitlement]
    ) -> AnalyticsEvent {
        AnalyticsEvent(
            name: "restore_completed",
            parameters: ["entitlement_count": .integer(entitlements.count)]
        )
    }

    public static func restoreFailed(error: PurchaseError) -> AnalyticsEvent {
        AnalyticsEvent(
            name: "restore_failed",
            parameters: ["failure_code": .string(purchaseFailureCode(error))]
        )
    }

    public static func entitlementChanged(
        _ entitlement: PurchaseEntitlement
    ) -> AnalyticsEvent {
        var parameters: [String: AnalyticsValue] = [
            "product_id": .string(entitlement.productID.rawValue),
            "transaction_id": .string(entitlement.transactionID),
            "entitlement_status": .string(entitlement.status.rawValue),
        ]
        if let expiresAt = entitlement.expiresAt {
            parameters["expires_at_epoch_seconds"] = .integer(
                Int(expiresAt.timeIntervalSince1970)
            )
        }
        return AnalyticsEvent(name: "entitlement_changed", parameters: parameters)
    }

    public static func shelfSortLevelStarted(
        levelID: Int,
        difficulty: ShelfSortDifficulty,
        source: ShelfSortGameplaySource = .levelMap
    ) -> AnalyticsEvent {
        AnalyticsEvent(
            name: "level_started",
            parameters: shelfSortLevelParameters(
                levelID: levelID,
                difficulty: difficulty,
                source: source
            )
        )
    }

    public static func shelfSortLevelCompleted(
        levelID: Int,
        difficulty: ShelfSortDifficulty,
        source: ShelfSortGameplaySource = .levelMap,
        completion: ShelfSortCompletionResult
    ) -> AnalyticsEvent {
        var parameters = shelfSortLevelParameters(
            levelID: levelID,
            difficulty: difficulty,
            source: source
        )
        parameters["stars"] = .integer(completion.stars.rawValue)
        parameters["move_count"] = .integer(completion.moves)
        parameters["elapsed_time_seconds"] = .integer(Int(completion.elapsedTime))
        parameters["time_remaining_seconds"] = .integer(Int(completion.remainingTime))
        return AnalyticsEvent(name: "level_completed", parameters: parameters)
    }

    public static func shelfSortLevelFailed(
        levelID: Int,
        difficulty: ShelfSortDifficulty,
        source: ShelfSortGameplaySource = .levelMap,
        reason: ShelfSortFailureReason,
        moves: Int
    ) -> AnalyticsEvent {
        var parameters = shelfSortLevelParameters(
            levelID: levelID,
            difficulty: difficulty,
            source: source
        )
        parameters["failure_code"] = .string(reason.rawValue)
        parameters["move_count"] = .integer(max(0, moves))
        return AnalyticsEvent(name: "level_failed", parameters: parameters)
    }

    public static func shelfSortHintUsed(
        levelID: Int,
        difficulty: ShelfSortDifficulty,
        source: ShelfSortGameplaySource = .levelMap
    ) -> AnalyticsEvent {
        AnalyticsEvent(
            name: "hint_used",
            parameters: shelfSortLevelParameters(
                levelID: levelID,
                difficulty: difficulty,
                source: source
            )
        )
    }

    public static func shelfSortItemMoved(
        levelID: Int,
        difficulty: ShelfSortDifficulty,
        move: ShelfSortMove,
        moveCount: Int,
        settledValidMoveCount: Int,
        chainCount: Int
    ) -> AnalyticsEvent {
        var parameters = shelfSortLevelParameters(
            levelID: levelID,
            difficulty: difficulty,
            source: .levelMap
        )
        parameters.merge([
            "move_count": .integer(max(0, moveCount)),
            "source_row": .integer(move.from.row),
            "source_column": .integer(move.from.column),
            "target_row": .integer(move.to.row),
            "target_column": .integer(move.to.column),
            "valid_move_count": .integer(max(0, settledValidMoveCount)),
            "chain_count": .integer(max(0, chainCount)),
        ]) { _, newValue in newValue }
        return AnalyticsEvent(name: "item_moved", parameters: parameters)
    }

    public static func shelfSortLevelRestarted(
        levelID: Int,
        difficulty: ShelfSortDifficulty,
        restartCount: Int,
        moves: Int,
        remainingTime: TimeInterval
    ) -> AnalyticsEvent {
        var parameters = shelfSortLevelParameters(
            levelID: levelID,
            difficulty: difficulty,
            source: .retry
        )
        let remainingSeconds = remainingTime.isFinite ? max(0, Int(remainingTime)) : 0
        parameters.merge([
            "restart_count": .integer(max(0, restartCount)),
            "move_count": .integer(max(0, moves)),
            "remaining_time_seconds": .integer(remainingSeconds),
        ]) { _, newValue in newValue }
        return AnalyticsEvent(name: "level_restarted", parameters: parameters)
    }

    public static func shelfSortTimeExpired(
        levelID: Int,
        difficulty: ShelfSortDifficulty,
        moves: Int
    ) -> AnalyticsEvent {
        var parameters = shelfSortLevelParameters(
            levelID: levelID,
            difficulty: difficulty,
            source: .levelMap
        )
        parameters["move_count"] = .integer(max(0, moves))
        return AnalyticsEvent(name: "time_expired", parameters: parameters)
    }

    public static func shelfSortLevelAbandoned(
        levelID: Int,
        difficulty: ShelfSortDifficulty,
        moves: Int,
        reason: ShelfSortAbandonReason
    ) -> AnalyticsEvent {
        var parameters = shelfSortLevelParameters(
            levelID: levelID,
            difficulty: difficulty,
            source: .levelMap
        )
        parameters["move_count"] = .integer(max(0, moves))
        parameters["abandon_reason"] = .string(reason.rawValue)
        return AnalyticsEvent(name: "level_abandoned", parameters: parameters)
    }

    public static func adRequested(_ placement: AdPlacement) -> AnalyticsEvent {
        adEvent(name: "ad_requested", placement: placement)
    }

    public static func adLoaded(_ placement: AdPlacement) -> AnalyticsEvent {
        adEvent(name: "ad_loaded", placement: placement)
    }

    public static func adFailed(
        _ placement: AdPlacement,
        error: AdvertisingError
    ) -> AnalyticsEvent {
        adEvent(
            name: "ad_failed",
            placement: placement,
            additionalParameters: ["failure_code": .string(adFailureCode(error))]
        )
    }

    public static func adShown(_ placement: AdPlacement) -> AnalyticsEvent {
        adEvent(name: "ad_shown", placement: placement)
    }

    public static func adClicked(_ placement: AdPlacement) -> AnalyticsEvent {
        adEvent(name: "ad_clicked", placement: placement)
    }

    public static func adRewardEarned(
        _ placement: AdPlacement,
        reward: AdReward
    ) -> AnalyticsEvent {
        adEvent(
            name: "ad_reward_earned",
            placement: placement,
            additionalParameters: [
                "reward_amount": .double(NSDecimalNumber(decimal: reward.amount).doubleValue),
                "reward_type": .string(reward.type),
            ]
        )
    }

    /// Uses a custom event name rather than `ad_impression` so provider auto-measurement is not
    /// mistaken for this explicit paid callback.
    public static func adRevenuePaid(_ revenue: AdRevenue) -> AnalyticsEvent {
        var parameters: [String: AnalyticsValue] = [
            "ad_format": .string(revenue.format.rawValue),
            "placement_id": .string(revenue.placementID),
            "ad_unit_id": .string(revenue.adUnitID),
            "currency": .string(revenue.currencyCode),
            "value": .double(NSDecimalNumber(decimal: revenue.value).doubleValue),
            "value_micros": .integer(Int(clamping: revenue.valueMicros)),
            "precision": .string(revenue.precision.rawValue),
        ]
        if let networkName = revenue.networkName {
            parameters["network_name"] = .string(networkName)
        }
        if let mediationAdapterName = revenue.mediationAdapterName {
            parameters["mediation_adapter_name"] = .string(mediationAdapterName)
        }
        return AnalyticsEvent(name: "ad_revenue_paid", parameters: parameters)
    }

    private static func shelfSortLevelParameters(
        levelID: Int,
        difficulty: ShelfSortDifficulty,
        source: ShelfSortGameplaySource
    ) -> [String: AnalyticsValue] {
        [
            "level_id": .integer(levelID),
            "difficulty": .string(difficulty.rawValue),
            "source": .string(source.rawValue),
        ]
    }

    private static func productParameters(
        _ product: PurchaseProduct,
        quantity: Int? = nil
    ) -> [String: AnalyticsValue] {
        var parameters: [String: AnalyticsValue] = [
            "product_id": .string(product.id.rawValue),
            "product_kind": .string(product.kind.rawValue),
            "currency": .string(product.price.currencyCode),
            "value_minor_units": .integer(Int(clamping: product.price.minorUnits)),
        ]
        if let quantity {
            parameters["quantity"] = .integer(max(1, quantity))
        }
        return parameters
    }

    private static func adEvent(
        name: String,
        placement: AdPlacement,
        additionalParameters: [String: AnalyticsValue] = [:]
    ) -> AnalyticsEvent {
        var parameters: [String: AnalyticsValue] = [
            "ad_format": .string(placement.format.rawValue),
            "placement_id": .string(placement.id),
        ]
        parameters.merge(additionalParameters) { _, newValue in newValue }
        return AnalyticsEvent(name: name, parameters: parameters)
    }

    private static func purchaseFailureCode(_ error: PurchaseError) -> String {
        switch error {
        case .productNotFound:
            return "product_not_found"
        case .purchasesUnavailable:
            return "purchases_unavailable"
        case .verificationFailed:
            return "verification_failed"
        case .consumableDeliveryFailed:
            return "consumable_delivery_failed"
        case .failed:
            return "provider_failure"
        }
    }

    private static func adFailureCode(_ error: AdvertisingError) -> String {
        switch error {
        case .consentRequired:
            return "consent_required"
        case .ineligible:
            return "ineligible"
        case .unavailable:
            return "unavailable"
        case .alreadyPresenting:
            return "already_presenting"
        case .loadFailed:
            return "load_failed"
        case .presentationFailed:
            return "presentation_failed"
        }
    }
}
