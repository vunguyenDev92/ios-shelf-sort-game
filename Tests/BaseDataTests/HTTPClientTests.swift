import BaseCore
import Foundation
import XCTest
@testable import BaseData

final class HTTPClientTests: XCTestCase {
    private struct Payload: Codable, Equatable, Sendable {
        let name: String
    }

    private struct AuthenticationHeaders: AuthenticationHeaderProviding {
        let headers: [String: String]

        func authenticationHeaders() async throws -> [String: String] {
            headers
        }
    }

    override func tearDown() {
        MockURLProtocol.reset()
        super.tearDown()
    }

    func testEndpointBuildsPathQueryHeadersAndBody() throws {
        let body = Data("body".utf8)
        let endpoint = Endpoint<Payload>(
            method: .post,
            path: "/users",
            queryItems: [HTTPQueryItem(name: "page", value: "2")],
            headers: ["X-Test": "yes"],
            body: HTTPBody(data: body, contentType: "application/json")
        )

        let request = try endpoint.urlRequest(baseURL: URL(string: "https://example.com/api/")!)
        XCTAssertEqual(request.url?.absoluteString, "https://example.com/api/users?page=2")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "X-Test"), "yes")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.httpBody, body)
        XCTAssertFalse(endpoint.isIdempotent)
    }

    func testClientDecodesSuccessfulResponse() async throws {
        MockURLProtocol.handler = { request in
            XCTAssertEqual(request.value(forHTTPHeaderField: "Accept"), "application/json")
            return .init(data: Data(#"{"name":"Ada"}"#.utf8))
        }
        let client = HTTPClient(
            baseURL: URL(string: "https://example.com")!,
            session: makeSession(),
            defaultHeaders: ["Accept": "application/json"]
        )

        let value = try await client.send(Endpoint<Payload>(path: "person"))
        XCTAssertEqual(value, Payload(name: "Ada"))
    }

    func testEndpointHeadersTakePrecedenceOverAuthenticationAndDefaults() async throws {
        MockURLProtocol.handler = { request in
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "endpoint")
            XCTAssertEqual(request.value(forHTTPHeaderField: "X-Shared"), "endpoint")
            return .init(data: Data(#"{"name":"Ada"}"#.utf8))
        }
        let client = HTTPClient(
            baseURL: URL(string: "https://example.com")!,
            session: makeSession(),
            authenticationHeaders: AuthenticationHeaders(headers: [
                "Authorization": "auth",
                "X-Shared": "auth"
            ]),
            defaultHeaders: [
                "Authorization": "default",
                "X-Shared": "default"
            ]
        )

        _ = try await client.send(Endpoint<Payload>(
            path: "person",
            headers: [
                "Authorization": "endpoint",
                "X-Shared": "endpoint"
            ]
        ))
    }

    func testAuthenticationHeadersTakePrecedenceOverDefaults() async throws {
        MockURLProtocol.handler = { request in
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "auth")
            XCTAssertEqual(request.value(forHTTPHeaderField: "X-Default"), "default")
            return .init(data: Data(#"{"name":"Ada"}"#.utf8))
        }
        let client = HTTPClient(
            baseURL: URL(string: "https://example.com")!,
            session: makeSession(),
            authenticationHeaders: AuthenticationHeaders(headers: [
                "Authorization": "auth"
            ]),
            defaultHeaders: [
                "Authorization": "default",
                "X-Default": "default"
            ]
        )

        _ = try await client.send(Endpoint<Payload>(path: "person"))
    }

    func testEmptyEndpointAcceptsEmptyBody() async throws {
        MockURLProtocol.handler = { _ in .init(statusCode: 204, data: Data()) }
        let client = HTTPClient(baseURL: URL(string: "https://example.com")!, session: makeSession())

        let response = try await client.send(Endpoint<EmptyResponse>.empty(method: .delete, path: "resource"))

        XCTAssertEqual(response, EmptyResponse())
    }

    func testClientThrowsStatusErrorWithBodyAfterConfiguredRetries() async {
        let responseBody = Data("no".utf8)
        MockURLProtocol.handler = { _ in .init(statusCode: 503, data: responseBody) }
        let client = HTTPClient(
            baseURL: URL(string: "https://example.com")!,
            session: makeSession(),
            retryPolicy: HTTPRetryPolicy(maximumRetryCount: 1)
        )

        do {
            _ = try await client.send(Endpoint<Payload>(path: "person"))
            XCTFail("Expected error")
        } catch NetworkError.unacceptableStatus(let code, let data) {
            XCTAssertEqual(code, 503)
            XCTAssertEqual(data, responseBody)
            XCTAssertEqual(MockURLProtocol.requestCount, 2)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testNonIdempotentRequestDoesNotRetryTransientStatus() async {
        MockURLProtocol.handler = { _ in .init(statusCode: 503, data: Data()) }
        let client = HTTPClient(baseURL: URL(string: "https://example.com")!, session: makeSession())

        do {
            _ = try await client.send(Endpoint<Payload>(method: .post, path: "person"))
            XCTFail("Expected error")
        } catch NetworkError.unacceptableStatus(let code, _) {
            XCTAssertEqual(code, 503)
            XCTAssertEqual(MockURLProtocol.requestCount, 1)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testTimeoutMapsAndRetriesIdempotentRequest() async {
        MockURLProtocol.handler = { _ in throw URLError(.timedOut) }
        let client = HTTPClient(
            baseURL: URL(string: "https://example.com")!,
            session: makeSession(),
            retryPolicy: HTTPRetryPolicy(maximumRetryCount: 1)
        )

        do {
            _ = try await client.send(Endpoint<Payload>(path: "person"))
            XCTFail("Expected error")
        } catch NetworkError.timedOut {
            XCTAssertEqual(MockURLProtocol.requestCount, 2)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testOfflineMapsAndDoesNotRetryPost() async {
        MockURLProtocol.handler = { _ in throw URLError(.notConnectedToInternet) }
        let client = HTTPClient(baseURL: URL(string: "https://example.com")!, session: makeSession())

        do {
            _ = try await client.send(Endpoint<Payload>(method: .post, path: "person"))
            XCTFail("Expected error")
        } catch NetworkError.offline {
            XCTAssertEqual(MockURLProtocol.requestCount, 1)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testExplicitlyIdempotentPostRetriesTransientStatus() async {
        MockURLProtocol.handler = { _ in .init(statusCode: 503, data: Data()) }
        let client = HTTPClient(
            baseURL: URL(string: "https://example.com")!,
            session: makeSession(),
            retryPolicy: HTTPRetryPolicy(maximumRetryCount: 1)
        )

        do {
            _ = try await client.send(Endpoint<Payload>(
                method: .post,
                path: "person",
                isIdempotent: true
            ))
            XCTFail("Expected error")
        } catch NetworkError.unacceptableStatus(let code, _) {
            XCTAssertEqual(code, 503)
            XCTAssertEqual(MockURLProtocol.requestCount, 2)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testDecodeFailureMapsToNetworkError() async {
        MockURLProtocol.handler = { _ in .init(data: Data("not json".utf8)) }
        let client = HTTPClient(baseURL: URL(string: "https://example.com")!, session: makeSession())

        do {
            _ = try await client.send(Endpoint<Payload>(path: "person"))
            XCTFail("Expected error")
        } catch NetworkError.decoding {
            XCTAssertEqual(MockURLProtocol.requestCount, 1)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testCancellationMapsWithoutRetrying() async {
        MockURLProtocol.handler = { _ in
            .init(data: Data(#"{"name":"Ada"}"#.utf8), delay: 1)
        }
        let client = HTTPClient(baseURL: URL(string: "https://example.com")!, session: makeSession())
        let task = Task {
            try await client.send(Endpoint<Payload>(path: "person"))
        }

        while MockURLProtocol.requestCount == 0 {
            await Task.yield()
        }
        task.cancel()

        do {
            _ = try await task.value
            XCTFail("Expected cancellation")
        } catch NetworkError.cancelled {
            XCTAssertEqual(MockURLProtocol.requestCount, 1)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    private func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        return URLSession(configuration: configuration)
    }
}
