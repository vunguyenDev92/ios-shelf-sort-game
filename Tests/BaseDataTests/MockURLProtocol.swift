import Foundation

final class MockURLProtocol: URLProtocol, @unchecked Sendable {
    struct Stub {
        let statusCode: Int
        let headers: [String: String]
        let data: Data
        let delay: TimeInterval

        init(statusCode: Int = 200, headers: [String: String] = [:], data: Data, delay: TimeInterval = 0) {
            self.statusCode = statusCode
            self.headers = headers
            self.data = data
            self.delay = delay
        }
    }

    private final class SharedState: @unchecked Sendable {
        private let lock = NSLock()
        private var handler: (@Sendable (URLRequest) throws -> Stub)?
        private var requestCount = 0

        var currentHandler: (@Sendable (URLRequest) throws -> Stub)? {
            get { lock.withLock { handler } }
            set { lock.withLock { handler = newValue } }
        }

        var count: Int {
            lock.withLock { requestCount }
        }

        func nextHandler() -> (@Sendable (URLRequest) throws -> Stub)? {
            lock.withLock {
                requestCount += 1
                return handler
            }
        }

        func reset() {
            lock.withLock {
                handler = nil
                requestCount = 0
            }
        }
    }

    private static let shared = SharedState()
    private let stateLock = NSLock()
    private var stopped = false

    static var handler: (@Sendable (URLRequest) throws -> Stub)? {
        get { shared.currentHandler }
        set { shared.currentHandler = newValue }
    }

    static var requestCount: Int { shared.count }

    static func reset() {
        shared.reset()
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let handler = Self.shared.nextHandler()

        guard let handler else {
            failIfActive(with: URLError(.unsupportedURL))
            return
        }

        do {
            let request = self.request
            let stub = try handler(request)
            let deliver: @Sendable () -> Void = { [weak self] in
                self?.deliver(stub, for: request)
            }
            if stub.delay > 0 {
                DispatchQueue.global().asyncAfter(deadline: .now() + stub.delay, execute: deliver)
            } else {
                deliver()
            }
        } catch {
            failIfActive(with: error)
        }
    }

    override func stopLoading() {
        stateLock.withLock {
            stopped = true
        }
    }

    private func deliver(_ stub: Stub, for request: URLRequest) {
        stateLock.lock()
        defer { stateLock.unlock() }
        guard !stopped else { return }

        guard let url = request.url,
              let response = HTTPURLResponse(
                  url: url,
                  statusCode: stub.statusCode,
                  httpVersion: "HTTP/1.1",
                  headerFields: stub.headers
              ) else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: stub.data)
        client?.urlProtocolDidFinishLoading(self)
    }

    private func failIfActive(with error: Error) {
        stateLock.lock()
        defer { stateLock.unlock() }
        guard !stopped else { return }
        client?.urlProtocol(self, didFailWithError: error)
    }
}

private extension NSLock {
    func withLock<T>(_ operation: () -> T) -> T {
        lock()
        defer { unlock() }
        return operation()
    }
}
