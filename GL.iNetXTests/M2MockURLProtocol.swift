import Foundation
@testable import GL_iNetX

struct M2RPCCall: Sendable {
    let id: Int
    let topLevelMethod: String
    let sid: String?
    let module: String?
    let method: String?
    let paramsData: Data
    let url: URL
    let timeoutInterval: TimeInterval

    var routeKey: String {
        if let module, let method {
            return "\(module).\(method)"
        }
        return topLevelMethod
    }

    func decodeParams<T: Decodable>(_ type: T.Type) throws -> T {
        try JSONDecoder().decode(T.self, from: paramsData)
    }

    func paramsJSONObject() throws -> [String: Any] {
        (try JSONSerialization.jsonObject(with: paramsData) as? [String: Any]) ?? [:]
    }
}

final class M2RPCCallRecorder: @unchecked Sendable {
    private let lock = NSLock()
    private var recorded: [M2RPCCall] = []

    func append(_ call: M2RPCCall) {
        lock.lock()
        recorded.append(call)
        lock.unlock()
    }

    var calls: [M2RPCCall] {
        lock.lock()
        defer { lock.unlock() }
        return recorded
    }

    func calls(for routeKey: String) -> [M2RPCCall] {
        calls.filter { $0.routeKey == routeKey }
    }

    func reset() {
        lock.lock()
        recorded.removeAll()
        lock.unlock()
    }
}

final class M2MockURLProtocol: URLProtocol, @unchecked Sendable {
    private static let lock = NSLock()
    private nonisolated(unsafe) static var requestHandler: (@Sendable (URLRequest) throws -> (HTTPURLResponse, Data))?

    static func setHandler(_ handler: (@Sendable (URLRequest) throws -> (HTTPURLResponse, Data))?) {
        lock.lock()
        requestHandler = handler
        lock.unlock()
    }

    static func reset() {
        setHandler(nil)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        Self.lock.lock()
        let handler = Self.requestHandler
        Self.lock.unlock()

        guard let handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }

        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}

    static func readBody(from request: URLRequest) -> Data {
        if let body = request.httpBody { return body }
        guard let stream = request.httpBodyStream else { return Data() }
        stream.open()
        defer { stream.close() }
        var data = Data()
        let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: 4096)
        defer { buffer.deallocate() }
        while stream.hasBytesAvailable {
            let count = stream.read(buffer, maxLength: 4096)
            if count > 0 { data.append(buffer, count: count) } else { break }
        }
        return data
    }

    static func parseRPCCall(from request: URLRequest) throws -> M2RPCCall {
        let bodyData = readBody(from: request)
        guard let json = try JSONSerialization.jsonObject(with: bodyData) as? [String: Any],
              let id = json["id"] as? Int,
              let topMethod = json["method"] as? String,
              let url = request.url
        else {
            throw URLError(.badServerResponse)
        }

        if topMethod == "call", let paramsArray = json["params"] as? [Any] {
            let sid = paramsArray.first as? String
            let module = paramsArray.count > 1 ? paramsArray[1] as? String : nil
            let rpcMethod = paramsArray.count > 2 ? paramsArray[2] as? String : nil
            let paramsObj = paramsArray.count > 3 ? paramsArray[3] : [String: Any]()
            let paramsData = try JSONSerialization.data(withJSONObject: paramsObj)
            return M2RPCCall(
                id: id,
                topLevelMethod: topMethod,
                sid: sid,
                module: module,
                method: rpcMethod,
                paramsData: paramsData,
                url: url,
                timeoutInterval: request.timeoutInterval
            )
        } else {
            let paramsObj = json["params"] ?? [String: Any]()
            let paramsData = try JSONSerialization.data(withJSONObject: paramsObj)
            return M2RPCCall(
                id: id,
                topLevelMethod: topMethod,
                sid: nil,
                module: nil,
                method: nil,
                paramsData: paramsData,
                url: url,
                timeoutInterval: request.timeoutInterval
            )
        }
    }

    static func jsonResult(
        id: Int,
        result: Any,
        url: URL = URL(string: "http://192.168.8.1/rpc")!
    ) throws -> (HTTPURLResponse, Data) {
        let data = try JSONSerialization.data(withJSONObject: ["jsonrpc": "2.0", "id": id, "result": result])
        let response = HTTPURLResponse(
            url: url,
            statusCode: 200,
            httpVersion: nil,
            headerFields: ["Content-Type": "application/json"]
        )!
        return (response, data)
    }

    static func jsonResultString(
        id: Int,
        rawJSON: String,
        url: URL = URL(string: "http://192.168.8.1/rpc")!
    ) -> (HTTPURLResponse, Data) {
        let envelope = #"{"jsonrpc":"2.0","id":\#(id),"result":\#(rawJSON)}"#
        let response = HTTPURLResponse(
            url: url,
            statusCode: 200,
            httpVersion: nil,
            headerFields: ["Content-Type": "application/json"]
        )!
        return (response, Data(envelope.utf8))
    }

    static func apiError(
        id: Int,
        errCode: Int,
        errMsg: String,
        url: URL = URL(string: "http://192.168.8.1/rpc")!
    ) throws -> (HTTPURLResponse, Data) {
        try jsonResult(id: id, result: ["err_code": errCode, "err_msg": errMsg], url: url)
    }

    static func rpcError(
        id: Int,
        code: Int,
        message: String,
        url: URL = URL(string: "http://192.168.8.1/rpc")!
    ) throws -> (HTTPURLResponse, Data) {
        let data = try JSONSerialization.data(withJSONObject: [
            "jsonrpc": "2.0",
            "id": id,
            "error": ["code": code, "message": message]
        ])
        let response = HTTPURLResponse(
            url: url,
            statusCode: 200,
            httpVersion: nil,
            headerFields: ["Content-Type": "application/json"]
        )!
        return (response, data)
    }
}

func makeMockRPCSession(
    recorder: M2RPCCallRecorder? = nil,
    rpcHandler: @escaping @Sendable (M2RPCCall) throws -> (HTTPURLResponse, Data)
) -> URLSession {
    M2MockURLProtocol.setHandler { request in
        let call = try M2MockURLProtocol.parseRPCCall(from: request)
        recorder?.append(call)
        switch call.topLevelMethod {
        case "challenge":
            return try M2MockURLProtocol.jsonResult(
                id: call.id,
                result: ["alg": 1, "salt": "12345678", "hash-method": "sha256", "nonce": "nonce123"],
                url: call.url
            )
        case "login":
            return try M2MockURLProtocol.jsonResult(
                id: call.id,
                result: ["sid": "sid-m2-mock"],
                url: call.url
            )
        default:
            return try rpcHandler(call)
        }
    }
    let config = URLSessionConfiguration.ephemeral
    config.protocolClasses = [M2MockURLProtocol.self]
    config.httpShouldSetCookies = false
    config.httpCookieAcceptPolicy = .never
    return URLSession(configuration: config)
}

func makeMockRPCClient(
    credentials: RouterCredentials = RouterCredentials(
        host: "192.168.8.1",
        useHTTPS: false,
        username: "root",
        password: "goodpassword"
    ),
    autoLogin: Bool = true,
    recorder: M2RPCCallRecorder? = nil,
    handler: @escaping @Sendable (M2RPCCall) throws -> (HTTPURLResponse, Data)
) async throws -> RPCClient {
    let session = makeMockRPCSession(recorder: recorder, rpcHandler: handler)
    let client = RPCClient(session: session)
    if autoLogin {
        _ = try await client.login(credentials: credentials)
    } else {
        await client.configure(credentials: credentials)
    }
    return client
}
