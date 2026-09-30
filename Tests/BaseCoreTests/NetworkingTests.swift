import Foundation
import XCTest
@testable import BaseCore

final class NetworkingTests: XCTestCase {
    private struct Payload: Codable, Equatable, Sendable {
        let value: String
    }

    private struct Endpoint: NetworkEndpoint {
        typealias Response = Payload

        let method: HTTPMethod = .get
        let path = "/payload"
    }

    func testDefaultEndpointDecoderDecodesJSON() throws {
        let data = try JSONEncoder().encode(Payload(value: "expected"))
        let response = HTTPResponse(statusCode: 200, data: data)

        XCTAssertEqual(try Endpoint().decode(response), Payload(value: "expected"))
    }

    func testJSONBodySetsContentType() throws {
        let body = try HTTPBody.json(Payload(value: "expected"))

        XCTAssertEqual(body.contentType, "application/json")
        XCTAssertEqual(try JSONDecoder().decode(Payload.self, from: body.data), Payload(value: "expected"))
    }
}
