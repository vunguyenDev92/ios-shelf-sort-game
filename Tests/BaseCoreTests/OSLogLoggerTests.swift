import XCTest
@testable import BaseCore

final class OSLogLoggerTests: XCTestCase {
    func testLogValueDefaultsToPrivatePrivacy() {
        XCTAssertEqual(LogValue.string("value").privacy, .private)
        XCTAssertEqual(LogValue.integer(1).privacy, .private)
        XCTAssertEqual(LogValue.double(1.5).privacy, .private)
        XCTAssertEqual(LogValue.boolean(true).privacy, .private)
    }

    func testProductionRendererNeverContainsPrivateOrSensitivePayloads() {
        let renderer = OSLogEntryRenderer(environment: .production)

        let entry = renderer.render(
            message: "Request completed",
            metadata: [
                "status": .integer(200, privacy: .public),
                "request_id": .string("private-request-id"),
                "token": .string("secret-token", privacy: .sensitive),
            ],
            file: "Networking.swift",
            function: "send()",
            line: 42
        )

        XCTAssertTrue(entry.publicMessage.contains("status=200"))
        XCTAssertTrue(entry.publicMessage.contains("request_id=<private>"))
        XCTAssertTrue(entry.publicMessage.contains("token=<redacted>"))
        XCTAssertFalse(entry.publicMessage.contains("private-request-id"))
        XCTAssertFalse(entry.publicMessage.contains("secret-token"))
        XCTAssertNil(entry.privateMetadata)
    }

    func testDevelopmentRendererSeparatesPrivatePayloadFromPublicMessage() throws {
        let renderer = OSLogEntryRenderer(environment: .development)

        let entry = renderer.render(
            message: "Cache lookup",
            metadata: [
                "cache": .string("images", privacy: .public),
                "key": .string("private-cache-key"),
            ],
            file: "ImageCache.swift",
            function: "image(for:)",
            line: 61
        )

        XCTAssertTrue(entry.publicMessage.contains("cache=\"images\""))
        XCTAssertTrue(entry.publicMessage.contains("key=<private>"))
        XCTAssertFalse(entry.publicMessage.contains("private-cache-key"))

        let privateMetadata = try XCTUnwrap(entry.privateMetadata)
        XCTAssertTrue(privateMetadata.contains("key=\"private-cache-key\""))
    }

    func testSensitivePayloadIsNeverRenderedEvenInDevelopment() {
        let renderer = OSLogEntryRenderer(environment: .development)

        let entry = renderer.render(
            message: "Purchase validation",
            metadata: [
                "signed_transaction": .string("signed-payload", privacy: .sensitive),
            ],
            file: "Purchases.swift",
            function: "validate()",
            line: 100
        )

        XCTAssertTrue(entry.publicMessage.contains("signed_transaction=<redacted>"))
        XCTAssertFalse(entry.publicMessage.contains("signed-payload"))
        XCTAssertNil(entry.privateMetadata)
    }

    func testRendererUsesStableMetadataOrdering() {
        let renderer = OSLogEntryRenderer(environment: .production)

        let entry = renderer.render(
            message: "Event",
            metadata: [
                "zeta": .boolean(true, privacy: .public),
                "alpha": .integer(1, privacy: .public),
            ],
            file: "Analytics.swift",
            function: "track()",
            line: 12
        )

        let alphaRange = entry.publicMessage.range(of: "alpha=1")
        let zetaRange = entry.publicMessage.range(of: "zeta=true")

        XCTAssertNotNil(alphaRange)
        XCTAssertNotNil(zetaRange)
        if let alphaRange, let zetaRange {
            XCTAssertLessThan(alphaRange.lowerBound, zetaRange.lowerBound)
        }
    }
}
