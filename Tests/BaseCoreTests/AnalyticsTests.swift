import XCTest
@testable import BaseCore

final class AnalyticsTests: XCTestCase {
    func testCompositeDispatchesEachOperationToEveryTracker() async {
        let first = RecordingAnalyticsTracker()
        let second = RecordingAnalyticsTracker()
        let tracker = CompositeAnalyticsTracker(trackers: [first, second])
        let event = AnalyticsEvent(
            name: "screen_view",
            parameters: ["screen_name": .string("dashboard")]
        )
        let user = AnalyticsUser(properties: ["tier": .string("premium")])

        await tracker.track(event)
        await tracker.identify(user)
        await tracker.reset()

        let firstRecording = await first.snapshot()
        let secondRecording = await second.snapshot()

        XCTAssertEqual(firstRecording.events, [event])
        XCTAssertEqual(firstRecording.identifiedUsers, [user])
        XCTAssertEqual(firstRecording.resetCount, 1)
        XCTAssertEqual(secondRecording, firstRecording)
    }

    func testCompositeWithNoProvidersAcceptsOperations() async {
        let tracker = CompositeAnalyticsTracker(trackers: [])

        await tracker.track(AnalyticsEvent(name: "app_launch"))
        await tracker.identify(AnalyticsUser())
        await tracker.reset()
    }

    func testCompositeRemovesRestrictedEventParametersBeforeDispatch() async throws {
        let recorder = RecordingAnalyticsTracker()
        let tracker = CompositeAnalyticsTracker(trackers: [recorder])

        await tracker.track(
            AnalyticsEvent(
                name: "purchase_completed",
                parameters: [
                    "product_id": .string("premium"),
                    "transaction_id": .string("transaction-123"),
                    "raw_receipt": .string("receipt-payload"),
                    "signed_transaction": .string("signed-payload"),
                    "api-token": .string("token-value"),
                    "idfa": .string("advertising-identifier"),
                    "email": .string("person@example.invalid"),
                ]
            )
        )

        let recording = await recorder.snapshot()
        let event = try XCTUnwrap(recording.events.first)

        XCTAssertEqual(event.name, "purchase_completed")
        XCTAssertEqual(
            event.parameters,
            [
                "product_id": .string("premium"),
                "transaction_id": .string("transaction-123"),
            ]
        )
        XCTAssertFalse(event.parameters.values.contains(.string("receipt-payload")))
        XCTAssertFalse(event.parameters.values.contains(.string("signed-payload")))
        XCTAssertFalse(event.parameters.values.contains(.string("token-value")))
        XCTAssertFalse(event.parameters.values.contains(.string("advertising-identifier")))
        XCTAssertFalse(event.parameters.values.contains(.string("person@example.invalid")))
    }

    func testCompositeDropsUserIDAndRestrictedPropertiesByDefault() async throws {
        let recorder = RecordingAnalyticsTracker()
        let tracker = CompositeAnalyticsTracker(trackers: [recorder])

        await tracker.identify(
            AnalyticsUser(
                id: "private-user-id",
                properties: [
                    "plan": .string("premium"),
                    "display_name": .string("Private Person"),
                    "auth_token": .string("secret-token"),
                ]
            )
        )

        let recording = await recorder.snapshot()
        let user = try XCTUnwrap(recording.identifiedUsers.first)

        XCTAssertNil(user.id)
        XCTAssertEqual(user.properties, ["plan": .string("premium")])
        XCTAssertFalse(user.properties.values.contains(.string("Private Person")))
        XCTAssertFalse(user.properties.values.contains(.string("secret-token")))
    }

    func testSanitizerMayPreserveExplicitlyPermittedOpaqueUserID() {
        let sanitizer = AnalyticsSanitizer(permitsUserID: true)
        let user = AnalyticsUser(
            id: "opaque-app-user-id",
            properties: ["tier": .string("free")]
        )

        XCTAssertEqual(sanitizer.sanitize(user), user)
    }

    func testRecordingTrackerReturnsStableSnapshots() async {
        let tracker = RecordingAnalyticsTracker()
        let firstEvent = AnalyticsEvent(name: "first")

        await tracker.track(firstEvent)
        let firstSnapshot = await tracker.snapshot()
        await tracker.track(AnalyticsEvent(name: "second"))
        let secondSnapshot = await tracker.snapshot()

        XCTAssertEqual(firstSnapshot.events, [firstEvent])
        XCTAssertEqual(secondSnapshot.events.map(\.name), ["first", "second"])
    }
}
