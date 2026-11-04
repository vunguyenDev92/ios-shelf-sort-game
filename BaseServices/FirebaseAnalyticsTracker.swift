import BaseCore
import FirebaseAnalytics
import FirebaseCore
import Foundation

/// Firebase adapter for project-owned, privacy-sanitized analytics events.
///
/// Construct this tracker behind `CompositeAnalyticsTracker` so the shared
/// `AnalyticsSanitizer` remains the privacy boundary for every provider.
public struct FirebaseAnalyticsTracker: AnalyticsTracking {
    public init() {}

    public static func configureIfAvailable(
        enabled: Bool,
        bundle: Bundle = .main
    ) -> (any AnalyticsTracking)? {
        guard enabled else { return nil }

        if FirebaseApp.app() == nil {
            guard let path = bundle.path(forResource: "GoogleService-Info", ofType: "plist"),
                  let options = FirebaseOptions(contentsOfFile: path)
            else {
                return nil
            }
            FirebaseApp.configure(options: options)
        }

        Analytics.setAnalyticsCollectionEnabled(true)
        return FirebaseAnalyticsTracker()
    }

    public func track(_ event: AnalyticsEvent) async {
        Analytics.logEvent(
            event.name,
            parameters: event.parameters.mapValues(Self.providerValue)
        )
    }

    public func identify(_ user: AnalyticsUser) async {
        // Milestone 3 intentionally does not identify players. Anonymous,
        // project-owned gameplay events are sufficient for level balancing.
    }

    public func reset() async {
        Analytics.setUserID(nil)
        Analytics.resetAnalyticsData()
    }

    private static func providerValue(_ value: AnalyticsValue) -> Any {
        switch value {
        case let .string(value):
            return value
        case let .integer(value):
            return value
        case let .double(value):
            return value
        case let .boolean(value):
            return value ? 1 : 0
        }
    }
}
