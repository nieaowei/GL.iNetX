import Foundation

enum MockHTTPOutcome: Sendable {
    case response(
        statusCode: Int = 200,
        headers: [String: String] = ["Content-Type": "application/json"],
        body: Data
    )
    case redirect(
        statusCode: Int = 302,
        location: String,
        headers: [String: String] = [:],
        downgradedMethod: String = "GET"
    )
    case failure(any Error)
}

final class HarnessMockURLProtocol: URLProtocol, @unchecked Sendable {
    typealias Handler = @Sendable (URLRequest) throws -> MockHTTPOutcome

    private static let lock = NSLock()
    private nonisolated(unsafe) static var defaultHandler: Handler?
    private nonisolated(unsafe) static var sessionHandlers: [String: Handler] = [:]
    static let sessionHeaderName = "X-Mock-Session-ID"

    static func setHandler(_ handler: Handler?) {
        lock.lock()
        defaultHandler = handler
        lock.unlock()
    }

    static func setHandler(_ handler: Handler?, forSessionID sessionID: String) {
        lock.lock()
        if let handler {
            sessionHandlers[sessionID] = handler
        } else {
            sessionHandlers.removeValue(forKey: sessionID)
        }
        lock.unlock()
    }

    static func removeHandler(forSessionID sessionID: String) {
        lock.lock()
        sessionHandlers.removeValue(forKey: sessionID)
        lock.unlock()
    }

    static func clearAllHandlers() {
        lock.lock()
        defaultHandler = nil
        sessionHandlers.removeAll()
        lock.unlock()
    }

    static func makeSession(
        sessionID: String = UUID().uuidString,
        delegate: URLSessionDelegate? = nil
    ) -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [HarnessMockURLProtocol.self]
        config.httpAdditionalHeaders = [sessionHeaderName: sessionID]
        config.httpShouldSetCookies = false
        config.httpCookieAcceptPolicy = .never
        return URLSession(configuration: config, delegate: delegate, delegateQueue: nil)
    }

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        let sessionID = request.value(forHTTPHeaderField: Self.sessionHeaderName)
        Self.lock.lock()
        let handler = (sessionID.flatMap { Self.sessionHandlers[$0] }) ?? Self.defaultHandler
        Self.lock.unlock()

        guard let handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }

        do {
            switch try handler(request) {
            case .response(let statusCode, let headers, let body):
                guard let url = request.url,
                      let response = HTTPURLResponse(
                          url: url,
                          statusCode: statusCode,
                          httpVersion: nil,
                          headerFields: headers
                      )
                else {
                    client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
                    return
                }
                client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
                client?.urlProtocol(self, didLoad: body)
                client?.urlProtocolDidFinishLoading(self)

            case .redirect(let statusCode, let location, let headers, let downgradedMethod):
                guard let url = request.url,
                      let targetURL = URL(string: location, relativeTo: url)?.absoluteURL
                else {
                    client?.urlProtocol(self, didFailWithError: URLError(.badURL))
                    return
                }
                var merged = headers
                merged["Location"] = location
                guard let redirectResponse = HTTPURLResponse(
                    url: url,
                    statusCode: statusCode,
                    httpVersion: nil,
                    headerFields: merged
                ) else {
                    client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
                    return
                }
                var nextRequest = URLRequest(url: targetURL)
                nextRequest.httpMethod = downgradedMethod
                if let sessionID = request.value(forHTTPHeaderField: Self.sessionHeaderName) {
                    nextRequest.setValue(sessionID, forHTTPHeaderField: Self.sessionHeaderName)
                }
                client?.urlProtocol(self, wasRedirectedTo: nextRequest, redirectResponse: redirectResponse)
                client?.urlProtocol(self, didReceive: redirectResponse, cacheStoragePolicy: .notAllowed)
                client?.urlProtocol(self, didLoad: Data())
                client?.urlProtocolDidFinishLoading(self)
                return

            case .failure(let error):
                client?.urlProtocol(self, didFailWithError: error)
            }
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}

    static func readBody(from request: URLRequest) -> Data {
        if let body = request.httpBody {
            return body
        }
        guard let stream = request.httpBodyStream else {
            return Data()
        }
        stream.open()
        defer { stream.close() }
        var data = Data()
        let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: 4096)
        defer { buffer.deallocate() }
        while stream.hasBytesAvailable {
            let count = stream.read(buffer, maxLength: 4096)
            if count > 0 {
                data.append(buffer, count: count)
            } else {
                break
            }
        }
        return data
    }
}
