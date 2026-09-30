import BaseCore
import Foundation

public protocol HTTPSession: Sendable {
    func data(for request: URLRequest) async throws -> (Data, URLResponse)
}

extension URLSession: HTTPSession {}

public struct NoAuthenticationHeaders: AuthenticationHeaderProviding {
    public init() {}

    public func authenticationHeaders() async throws -> [String: String] {
        [:]
    }
}

public actor HTTPClient: NetworkClient {
    private let requestBuilder: URLRequestBuilder
    private let session: any HTTPSession
    private let authenticationHeaders: any AuthenticationHeaderProviding
    private let acceptedStatusCodes: Range<Int>
    private let defaultHeaders: [String: String]
    private let retryPolicy: HTTPRetryPolicy

    public init(
        baseURL: URL,
        session: any HTTPSession = URLSession.shared,
        authenticationHeaders: any AuthenticationHeaderProviding = NoAuthenticationHeaders(),
        acceptedStatusCodes: Range<Int> = 200..<300,
        defaultHeaders: [String: String] = [:],
        defaultTimeout: TimeInterval = 60,
        retryPolicy: HTTPRetryPolicy = .init()
    ) {
        self.requestBuilder = URLRequestBuilder(baseURL: baseURL, defaultTimeout: defaultTimeout)
        self.session = session
        self.authenticationHeaders = authenticationHeaders
        self.acceptedStatusCodes = acceptedStatusCodes
        self.defaultHeaders = defaultHeaders
        self.retryPolicy = retryPolicy
    }

    public func send<Request: NetworkEndpoint>(_ endpoint: Request) async throws -> Request.Response {
        try Task.checkCancellation()

        var request = try requestBuilder.makeRequest(for: endpoint)
        addHeaders(try await authenticationHeaders.authenticationHeaders(), to: &request, replacingExisting: false)
        addHeaders(defaultHeaders, to: &request, replacingExisting: false)

        var retryCount = 0
        while true {
            do {
                let response = try await perform(request)
                if retryPolicy.shouldRetry(statusCode: response.statusCode, retryCount: retryCount, isIdempotent: endpoint.isIdempotent) {
                    retryCount += 1
                    continue
                }
                guard acceptedStatusCodes.contains(response.statusCode) else {
                    throw NetworkError.unacceptableStatus(code: response.statusCode, data: response.data)
                }
                return try endpoint.decode(response)
            } catch {
                let mappedError = Self.map(error)
                if retryPolicy.shouldRetry(error: mappedError, retryCount: retryCount, isIdempotent: endpoint.isIdempotent) {
                    retryCount += 1
                    continue
                }
                throw mappedError
            }
        }
    }

    private func perform(_ request: URLRequest) async throws -> BaseCore.HTTPResponse {
        try Task.checkCancellation()
        let (data, response) = try await session.data(for: request)
        try Task.checkCancellation()

        guard let response = response as? HTTPURLResponse else {
            throw NetworkError.nonHTTPResponse
        }

        let headers = response.allHeaderFields.reduce(into: [String: String]()) { result, item in
            result[String(describing: item.key)] = String(describing: item.value)
        }
        return BaseCore.HTTPResponse(statusCode: response.statusCode, headers: headers, data: data)
    }

    private func addHeaders(
        _ headers: [String: String],
        to request: inout URLRequest,
        replacingExisting: Bool
    ) {
        for (name, value) in headers where replacingExisting || request.value(forHTTPHeaderField: name) == nil {
            request.setValue(value, forHTTPHeaderField: name)
        }
    }

    private static func map(_ error: Error) -> NetworkError {
        if let networkError = error as? NetworkError {
            return networkError
        }
        if error is CancellationError {
            return .cancelled
        }
        if let urlError = error as? URLError {
            switch urlError.code {
            case .cancelled:
                return .cancelled
            case .timedOut:
                return .timedOut
            case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .internationalRoamingOff:
                return .offline
            default:
                return .transport(description: String(describing: urlError))
            }
        }
        return .transport(description: String(describing: error))
    }
}

public struct HTTPRetryPolicy: Sendable {
    public let maximumRetryCount: Int
    public let retryableStatusCodes: Set<Int>

    public init(
        maximumRetryCount: Int = 2,
        retryableStatusCodes: Set<Int> = [408, 429, 500, 502, 503, 504]
    ) {
        self.maximumRetryCount = max(0, maximumRetryCount)
        self.retryableStatusCodes = retryableStatusCodes
    }

    func shouldRetry(statusCode: Int, retryCount: Int, isIdempotent: Bool) -> Bool {
        isIdempotent && retryCount < maximumRetryCount && retryableStatusCodes.contains(statusCode)
    }

    func shouldRetry(error: NetworkError, retryCount: Int, isIdempotent: Bool) -> Bool {
        guard isIdempotent, retryCount < maximumRetryCount else { return false }
        switch error {
        case .timedOut, .offline:
            return true
        case .invalidBaseURL, .invalidURL, .nonHTTPResponse, .transport,
             .unacceptableStatus, .decoding, .cancelled:
            return false
        }
    }
}
