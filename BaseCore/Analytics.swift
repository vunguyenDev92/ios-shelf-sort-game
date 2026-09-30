import Foundation

public enum AnalyticsValue: Equatable, Sendable {
    case string(String)
    case integer(Int)
    case double(Double)
    case boolean(Bool)
}

public struct AnalyticsEvent: Equatable, Sendable {
    /// A static, non-sensitive event name owned by the application.
    public let name: String
    public let parameters: [String: AnalyticsValue]

    public init(name: String, parameters: [String: AnalyticsValue] = [:]) {
        self.name = name
        self.parameters = parameters
    }
}

public struct AnalyticsUser: Equatable, Sendable {
    public let id: String?
    public let properties: [String: AnalyticsValue]

    public init(id: String? = nil, properties: [String: AnalyticsValue] = [:]) {
        self.id = id
        self.properties = properties
    }
}

public protocol AnalyticsTracking: Sendable {
    func track(_ event: AnalyticsEvent) async
    func identify(_ user: AnalyticsUser) async
    func reset() async
}

public struct NoOpAnalyticsTracker: AnalyticsTracking {
    public init() {}

    public func track(_ event: AnalyticsEvent) async {}
    public func identify(_ user: AnalyticsUser) async {}
    public func reset() async {}
}

/// Applies the application's baseline analytics privacy policy before data reaches a provider.
///
/// Filtering parameter names is defense in depth, not permission to place private data under an
/// unrelated key. Callers must use static parameter names and must never supply credentials, raw
/// receipts, signed transactions, advertising identifiers, or personally identifiable information.
public struct AnalyticsSanitizer: Sendable {
    /// User identification remains disabled unless a future application's privacy policy explicitly
    /// permits an opaque application-owned identifier.
    public let permitsUserID: Bool

    public init(permitsUserID: Bool = false) {
        self.permitsUserID = permitsUserID
    }

    public func sanitize(_ event: AnalyticsEvent) -> AnalyticsEvent {
        AnalyticsEvent(
            name: event.name,
            parameters: sanitized(event.parameters)
        )
    }

    public func sanitize(_ user: AnalyticsUser) -> AnalyticsUser {
        AnalyticsUser(
            id: permitsUserID ? user.id : nil,
            properties: sanitized(user.properties)
        )
    }

    private func sanitized(
        _ values: [String: AnalyticsValue]
    ) -> [String: AnalyticsValue] {
        values.filter { !Self.isRestricted(name: $0.key) }
    }

    private static func isRestricted(name: String) -> Bool {
        let normalized = name.lowercased().filter { $0.isLetter || $0.isNumber }

        if restrictedNames.contains(normalized) {
            return true
        }

        return restrictedFragments.contains { normalized.contains($0) }
    }

    private static let restrictedNames: Set<String> = [
        "aaid",
        "advertisingid",
        "advertisingidentifier",
        "birthdate",
        "dateofbirth",
        "deviceidentifier",
        "displayname",
        "email",
        "firstname",
        "fullname",
        "idfa",
        "idfv",
        "ipaddress",
        "lastname",
        "latitude",
        "location",
        "longitude",
        "phone",
        "phonenumber",
        "postaladdress",
        "streetaddress",
        "userid",
        "useridentifier",
        "username",
        "vendoridentifier",
    ]

    private static let restrictedFragments = [
        "password",
        "receipt",
        "secret",
        "signedpayload",
        "signedtransaction",
        "token",
    ]
}

/// Fans analytics operations out to every configured provider after applying one privacy policy.
public struct CompositeAnalyticsTracker: AnalyticsTracking {
    private let trackers: [any AnalyticsTracking]
    private let sanitizer: AnalyticsSanitizer

    public init(
        trackers: [any AnalyticsTracking],
        sanitizer: AnalyticsSanitizer = AnalyticsSanitizer()
    ) {
        self.trackers = trackers
        self.sanitizer = sanitizer
    }

    public func track(_ event: AnalyticsEvent) async {
        let sanitizedEvent = sanitizer.sanitize(event)
        await dispatch { tracker in
            await tracker.track(sanitizedEvent)
        }
    }

    public func identify(_ user: AnalyticsUser) async {
        let sanitizedUser = sanitizer.sanitize(user)
        await dispatch { tracker in
            await tracker.identify(sanitizedUser)
        }
    }

    public func reset() async {
        await dispatch { tracker in
            await tracker.reset()
        }
    }

    private func dispatch(
        _ operation: @escaping @Sendable (any AnalyticsTracking) async -> Void
    ) async {
        await withTaskGroup(of: Void.self) { group in
            for tracker in trackers {
                group.addTask {
                    await operation(tracker)
                }
            }
        }
    }
}

public struct AnalyticsRecording: Equatable, Sendable {
    public let events: [AnalyticsEvent]
    public let identifiedUsers: [AnalyticsUser]
    public let resetCount: Int

    public init(
        events: [AnalyticsEvent],
        identifiedUsers: [AnalyticsUser],
        resetCount: Int
    ) {
        self.events = events
        self.identifiedUsers = identifiedUsers
        self.resetCount = resetCount
    }
}

/// Deterministic analytics provider for tests and previews.
public actor RecordingAnalyticsTracker: AnalyticsTracking {
    private var events: [AnalyticsEvent] = []
    private var identifiedUsers: [AnalyticsUser] = []
    private var resetCount = 0

    public init() {}

    public func track(_ event: AnalyticsEvent) async {
        events.append(event)
    }

    public func identify(_ user: AnalyticsUser) async {
        identifiedUsers.append(user)
    }

    /// Records the provider reset without deleting prior observations used by assertions.
    public func reset() async {
        resetCount += 1
    }

    public func snapshot() -> AnalyticsRecording {
        AnalyticsRecording(
            events: events,
            identifiedUsers: identifiedUsers,
            resetCount: resetCount
        )
    }
}
