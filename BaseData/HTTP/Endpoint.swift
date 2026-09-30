import BaseCore
import Foundation

/// A concrete endpoint for callers that do not need a dedicated endpoint type.
public struct Endpoint<Response: Decodable & Sendable>: NetworkEndpoint {
    public var method: BaseCore.HTTPMethod
    public var path: String
    public var queryItems: [HTTPQueryItem]
    public var headers: [String: String]
    public var body: HTTPBody?
    public var timeout: TimeInterval?
    public var cachePolicy: NetworkCachePolicy
    public var isIdempotent: Bool

    private let responseDecoder: @Sendable (BaseCore.HTTPResponse) throws -> Response

    public init(
        method: BaseCore.HTTPMethod = .get,
        path: String = "",
        queryItems: [HTTPQueryItem] = [],
        headers: [String: String] = [:],
        body: HTTPBody? = nil,
        timeout: TimeInterval? = nil,
        cachePolicy: NetworkCachePolicy = .useProtocolCachePolicy,
        isIdempotent: Bool? = nil,
        decoder: @escaping @Sendable (BaseCore.HTTPResponse) throws -> Response = { response in
            do {
                return try JSONDecoder().decode(Response.self, from: response.data)
            } catch {
                throw NetworkError.decoding(description: String(describing: error))
            }
        }
    ) {
        self.method = method
        self.path = path
        self.queryItems = queryItems
        self.headers = headers
        self.body = body
        self.timeout = timeout
        self.cachePolicy = cachePolicy
        self.isIdempotent = isIdempotent ?? method.isIdempotent
        self.responseDecoder = decoder
    }

    public func decode(_ response: BaseCore.HTTPResponse) throws -> Response {
        try responseDecoder(response)
    }

    public func urlRequest(baseURL: URL, defaultTimeout: TimeInterval = 60) throws -> URLRequest {
        try URLRequestBuilder(baseURL: baseURL, defaultTimeout: defaultTimeout).makeRequest(for: self)
    }
}

public extension Endpoint where Response == Data {
    static func data(
        method: BaseCore.HTTPMethod = .get,
        path: String = "",
        queryItems: [HTTPQueryItem] = [],
        headers: [String: String] = [:],
        body: HTTPBody? = nil,
        timeout: TimeInterval? = nil,
        cachePolicy: NetworkCachePolicy = .useProtocolCachePolicy,
        isIdempotent: Bool? = nil
    ) -> Endpoint<Data> {
        Endpoint<Data>(
            method: method,
            path: path,
            queryItems: queryItems,
            headers: headers,
            body: body,
            timeout: timeout,
            cachePolicy: cachePolicy,
            isIdempotent: isIdempotent,
            decoder: { $0.data }
        )
    }
}

public extension Endpoint where Response == EmptyResponse {
    static func empty(
        method: BaseCore.HTTPMethod,
        path: String = "",
        queryItems: [HTTPQueryItem] = [],
        headers: [String: String] = [:],
        body: HTTPBody? = nil,
        timeout: TimeInterval? = nil,
        cachePolicy: NetworkCachePolicy = .useProtocolCachePolicy,
        isIdempotent: Bool? = nil
    ) -> Endpoint<EmptyResponse> {
        Endpoint<EmptyResponse>(
            method: method,
            path: path,
            queryItems: queryItems,
            headers: headers,
            body: body,
            timeout: timeout,
            cachePolicy: cachePolicy,
            isIdempotent: isIdempotent,
            decoder: { _ in EmptyResponse() }
        )
    }
}

public struct URLRequestBuilder: Sendable {
    public let baseURL: URL
    public let defaultTimeout: TimeInterval

    public init(baseURL: URL, defaultTimeout: TimeInterval = 60) {
        self.baseURL = baseURL
        self.defaultTimeout = defaultTimeout
    }

    public func makeRequest<Request: NetworkEndpoint>(for endpoint: Request) throws -> URLRequest {
        guard var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: true),
              components.scheme != nil,
              components.host != nil else {
            throw NetworkError.invalidBaseURL
        }

        let basePath = components.percentEncodedPath.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let endpointPath = endpoint.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let combinedPath = [basePath, endpointPath].filter { !$0.isEmpty }.joined(separator: "/")
        components.percentEncodedPath = combinedPath.isEmpty ? "/" : "/" + combinedPath

        if !endpoint.queryItems.isEmpty {
            let items = endpoint.queryItems.map { URLQueryItem(name: $0.name, value: $0.value) }
            components.queryItems = (components.queryItems ?? []) + items
        }

        guard let url = components.url else {
            throw NetworkError.invalidURL
        }

        var request = URLRequest(
            url: url,
            cachePolicy: endpoint.cachePolicy.urlRequestPolicy,
            timeoutInterval: endpoint.timeout ?? defaultTimeout
        )
        request.httpMethod = endpoint.method.rawValue
        request.httpBody = endpoint.body?.data
        endpoint.headers.forEach { request.setValue($1, forHTTPHeaderField: $0) }

        if request.value(forHTTPHeaderField: "Content-Type") == nil,
           let contentType = endpoint.body?.contentType {
            request.setValue(contentType, forHTTPHeaderField: "Content-Type")
        }
        return request
    }
}

private extension NetworkCachePolicy {
    var urlRequestPolicy: URLRequest.CachePolicy {
        switch self {
        case .useProtocolCachePolicy:
            return .useProtocolCachePolicy
        case .reloadIgnoringLocalCacheData:
            return .reloadIgnoringLocalCacheData
        case .returnCacheDataElseLoad:
            return .returnCacheDataElseLoad
        case .returnCacheDataDontLoad:
            return .returnCacheDataDontLoad
        }
    }
}
