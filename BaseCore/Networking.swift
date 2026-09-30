import Foundation

public enum HTTPMethod: String, Codable, Sendable {
    case get = "GET"
    case post = "POST"
    case put = "PUT"
    case patch = "PATCH"
    case delete = "DELETE"
    case head = "HEAD"

    public var isIdempotent: Bool {
        switch self {
        case .get, .put, .delete, .head:
            return true
        case .post, .patch:
            return false
        }
    }
}

public struct HTTPQueryItem: Equatable, Sendable {
    public let name: String
    public let value: String?

    public init(name: String, value: String?) {
        self.name = name
        self.value = value
    }
}

public struct HTTPBody: Equatable, Sendable {
    public let data: Data
    public let contentType: String?

    public init(data: Data, contentType: String? = nil) {
        self.data = data
        self.contentType = contentType
    }

    public static func json<Value: Encodable>(
        _ value: Value,
        encoder: JSONEncoder = JSONEncoder()
    ) throws -> HTTPBody {
        HTTPBody(data: try encoder.encode(value), contentType: "application/json")
    }
}

public struct HTTPResponse: Equatable, Sendable {
    public let statusCode: Int
    public let headers: [String: String]
    public let data: Data

    public init(statusCode: Int, headers: [String: String] = [:], data: Data) {
        self.statusCode = statusCode
        self.headers = headers
        self.data = data
    }
}

public struct EmptyResponse: Codable, Equatable, Sendable {
    public init() {}
}

public enum NetworkCachePolicy: String, Codable, Sendable {
    case useProtocolCachePolicy
    case reloadIgnoringLocalCacheData
    case returnCacheDataElseLoad
    case returnCacheDataDontLoad
}

public protocol NetworkEndpoint: Sendable {
    associatedtype Response: Decodable & Sendable

    var method: HTTPMethod { get }
    var path: String { get }
    var queryItems: [HTTPQueryItem] { get }
    var headers: [String: String] { get }
    var body: HTTPBody? { get }
    var timeout: TimeInterval? { get }
    var cachePolicy: NetworkCachePolicy { get }
    var isIdempotent: Bool { get }

    func decode(_ response: HTTPResponse) throws -> Response
}

public extension NetworkEndpoint {
    var queryItems: [HTTPQueryItem] { [] }
    var headers: [String: String] { [:] }
    var body: HTTPBody? { nil }
    var timeout: TimeInterval? { nil }
    var cachePolicy: NetworkCachePolicy { .useProtocolCachePolicy }
    var isIdempotent: Bool { method.isIdempotent }

    func decode(_ response: HTTPResponse) throws -> Response {
        do {
            return try JSONDecoder().decode(Response.self, from: response.data)
        } catch {
            throw NetworkError.decoding(description: String(describing: error))
        }
    }
}

public extension NetworkEndpoint where Response == EmptyResponse {
    func decode(_ response: HTTPResponse) throws -> EmptyResponse {
        EmptyResponse()
    }
}

public protocol AuthenticationHeaderProviding: Sendable {
    func authenticationHeaders() async throws -> [String: String]
}

public protocol NetworkClient: Sendable {
    func send<Endpoint: NetworkEndpoint>(
        _ endpoint: Endpoint
    ) async throws -> Endpoint.Response
}

public enum NetworkError: Error, Equatable, Sendable {
    case invalidBaseURL
    case invalidURL
    case nonHTTPResponse
    case transport(description: String)
    case timedOut
    case offline
    case unacceptableStatus(code: Int, data: Data)
    case decoding(description: String)
    case cancelled
}
