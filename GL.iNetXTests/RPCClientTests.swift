import Foundation
import XCTest
@testable import GL_iNetX

final class RPCClientTests: XCTestCase {
    override func tearDown() {
        MockURLProtocol.setHandler(nil)
        super.tearDown()
    }

    func testChallengeLoginAndSystemOverviewCalls() async throws {
        let state = MockRouterState()
        let session = makeMockSession(state: state)
        let client = RPCClient(session: session)
        let credentials = RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword")

        let sid = try await client.login(credentials: credentials)
        XCTAssertEqual(sid, "sid-initial-1")

        let info = try await client.getSystemInfo()
        let status = try await client.getSystemStatus()
        let load = try await client.getSystemLoad()
        let snapshot = SystemOverviewSnapshot(info: info, status: status, load: load)

        XCTAssertEqual(snapshot.modelName, "GL-MT3600BE")
        XCTAssertEqual(snapshot.firmwareVersion, "4.7.0")
        XCTAssertEqual(snapshot.uptimeSeconds, 8463)
        XCTAssertEqual(snapshot.loadAverage, [0.42, 0.35, 0.28])
        XCTAssertEqual(snapshot.memoryTotalBytes, 536_870_912)
        XCTAssertEqual(snapshot.memoryUsedBytes, 268_435_456)
        XCTAssertEqual(state.loginCount, 1)
    }

    func testAccessDeniedTriggersSilentReloginAndRetry() async throws {
        let state = MockRouterState()
        state.expireNextCall = true
        let session = makeMockSession(state: state)
        let client = RPCClient(session: session)
        let credentials = RouterCredentials(host: "192.168.8.1", useHTTPS: true, username: "root", password: "goodpassword")

        _ = try await client.login(credentials: credentials)
        XCTAssertEqual(state.loginCount, 1)

        // Next call receives Access denied (-32000), client must silently re-login and retry
        let info = try await client.getSystemInfo()
        XCTAssertEqual(info.model, "mt3600be")
        XCTAssertEqual(state.loginCount, 2)
        let currentSID = await client.currentSID
        XCTAssertEqual(currentSID, "sid-initial-2")
    }

    func testConcurrentExpiredCallsCoalesceRelogin() async throws {
        let state = MockRouterState()
        let session = makeMockSession(state: state)
        let client = RPCClient(session: session)
        let credentials = RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword")

        _ = try await client.login(credentials: credentials)
        state.invalidateCurrentSID = true

        async let infoTask = client.getSystemInfo()
        async let statusTask = client.getSystemStatus()
        let (info, status) = try await (infoTask, statusTask)

        XCTAssertEqual(info.firmwareVersion, "4.7.0")
        XCTAssertEqual(status.system?.uptime ?? 0, 8463.33, accuracy: 0.01)
        XCTAssertEqual(state.loginCount, 2)
    }

    func testRouterCredentialsURLNormalizationAndLANHostCheck() {
        XCTAssertEqual(
            RouterCredentials(host: "192.168.8.1", useHTTPS: false).rpcURL?.absoluteString,
            "http://192.168.8.1/rpc"
        )
        XCTAssertEqual(
            RouterCredentials(host: "https://192.168.8.1:8443/", useHTTPS: false).rpcURL?.absoluteString,
            "https://192.168.8.1:8443/rpc"
        )
        XCTAssertTrue(LANTrustDelegate.isLocalOrLANHost("192.168.8.1"))
        XCTAssertTrue(LANTrustDelegate.isLocalOrLANHost("10.0.0.1"))
        XCTAssertTrue(LANTrustDelegate.isLocalOrLANHost("router.local"))
        XCTAssertFalse(LANTrustDelegate.isLocalOrLANHost("example.com"))
    }

    func testRedirectPreservesPOSTMethodAndBodyOnLANHost() async {
        let delegate = LANTrustDelegate()
        let session = URLSession(configuration: .ephemeral)
        var original = URLRequest(url: URL(string: "http://192.168.8.1/rpc")!)
        original.httpMethod = "POST"
        original.httpBody = Data(#"{"jsonrpc":"2.0","id":1,"method":"challenge"}"#.utf8)
        original.setValue("application/json", forHTTPHeaderField: "Content-Type")
        original.setValue("application/json", forHTTPHeaderField: "Accept")

        let task = session.dataTask(with: original)
        let response = HTTPURLResponse(
            url: original.url!,
            statusCode: 302,
            httpVersion: nil,
            headerFields: ["Location": "https://192.168.8.1/rpc"]
        )!
        var downgraded = URLRequest(url: URL(string: "https://192.168.8.1/rpc")!)
        downgraded.httpMethod = "GET"

        let redirected: URLRequest? = await withCheckedContinuation { continuation in
            delegate.urlSession(
                session,
                task: task,
                willPerformHTTPRedirection: response,
                newRequest: downgraded
            ) { result in
                continuation.resume(returning: result)
            }
        }

        XCTAssertEqual(redirected?.url?.absoluteString, "https://192.168.8.1/rpc")
        XCTAssertEqual(redirected?.httpMethod, "POST")
        XCTAssertEqual(redirected?.httpBody, original.httpBody)
        XCTAssertEqual(redirected?.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(redirected?.value(forHTTPHeaderField: "Accept"), "application/json")
    }

    func testLiveRouterIfConfigured() async throws {
        let env = ProcessInfo.processInfo.environment
        guard let host = env["GLINETX_LIVE_HOST"], !host.isEmpty,
              let password = env["GLINETX_LIVE_PASSWORD"], !password.isEmpty
        else {
            throw XCTSkip("Set GLINETX_LIVE_HOST and GLINETX_LIVE_PASSWORD to run live router verification.")
        }

        for useHTTPS in [false, true] {
            let client = RPCClient()
            let credentials = RouterCredentials(
                host: host,
                useHTTPS: useHTTPS,
                username: env["GLINETX_LIVE_USER"] ?? "root",
                password: password
            )
            let sid = try await client.login(credentials: credentials)
            XCTAssertFalse(sid.isEmpty)

            async let infoTask = client.getSystemInfo()
            async let statusTask = client.getSystemStatus()
            async let loadTask = client.getSystemLoad()
            let (info, status, load) = try await (infoTask, statusTask, loadTask)

            let snapshot = SystemOverviewSnapshot(info: info, status: status, load: load)
            XCTAssertFalse(snapshot.modelName.isEmpty)
            XCTAssertFalse(snapshot.firmwareVersion.isEmpty)
            XCTAssertGreaterThan(snapshot.uptimeSeconds, 0)
            XCTAssertNotNil(snapshot.memoryTotalBytes)
        }
    }

    // MARK: - Helpers

    private func makeMockSession(state: MockRouterState) -> URLSession {
        MockURLProtocol.setHandler { request in
            let bodyData = Self.readBody(from: request)
            guard let json = try JSONSerialization.jsonObject(with: bodyData) as? [String: Any],
                  let id = json["id"] as? Int,
                  let method = json["method"] as? String
            else {
                throw URLError(.badServerResponse)
            }

            let responsePayload: [String: Any]
            switch method {
            case "challenge":
                responsePayload = [
                    "jsonrpc": "2.0",
                    "id": id,
                    "result": [
                        "alg": 1,
                        "salt": "12345678",
                        "hash-method": "sha256",
                        "nonce": "nonce123"
                    ]
                ]
            case "login":
                let params = json["params"] as? [String: Any]
                let hash = params?["hash"] as? String
                let expected = try UnixCrypt.loginHash(
                    username: "root",
                    password: "goodpassword",
                    alg: 1,
                    salt: "12345678",
                    nonce: "nonce123"
                )
                if hash == expected {
                    let sid = state.issueNewSID()
                    responsePayload = [
                        "jsonrpc": "2.0",
                        "id": id,
                        "result": ["sid": sid]
                    ]
                } else {
                    responsePayload = [
                        "jsonrpc": "2.0",
                        "id": id,
                        "error": ["code": -32000, "message": "Access denied"]
                    ]
                }
            case "call":
                let params = json["params"] as? [Any] ?? []
                let sid = params.first as? String ?? ""
                let module = params.count > 1 ? (params[1] as? String ?? "") : ""
                let rpcMethod = params.count > 2 ? (params[2] as? String ?? "") : ""

                if state.shouldReject(sid: sid) {
                    responsePayload = [
                        "jsonrpc": "2.0",
                        "id": id,
                        "error": ["code": -32000, "message": "Access denied"]
                    ]
                } else if module == "system" && rpcMethod == "get_info" {
                    responsePayload = [
                        "jsonrpc": "2.0",
                        "id": id,
                        "result": [
                            "model": "mt3600be",
                            "firmware_version": "4.7.0",
                            "firmware_type": "release",
                            "firmware_date": "2026-01-15",
                            "mac": "94:83:C4:00:11:22",
                            "sn": "MT3600BE0001",
                            "cpu_num": 4,
                            "board_info": [
                                "hostname": "GL-MT3600BE",
                                "model": "GL-MT3600BE",
                                "architecture": "ARMv8 Processor",
                                "openwrt_version": "OpenWrt 23.05",
                                "kernel_version": "5.15.150"
                            ]
                        ]
                    ]
                } else if module == "system" && rpcMethod == "get_status" {
                    responsePayload = [
                        "jsonrpc": "2.0",
                        "id": id,
                        "result": [
                            "system": [
                                "uptime": 8463.33,
                                "cpu": ["temperature": 51.5]
                            ]
                        ]
                    ]
                } else if module == "system" && rpcMethod == "get_load" {
                    responsePayload = [
                        "jsonrpc": "2.0",
                        "id": id,
                        "result": [
                            "load_average": [0.42, 0.35, 0.28],
                            "memory_total": 536_870_912,
                            "memory_free": 268_435_456,
                            "memory_buff_cache": 67_108_864
                        ]
                    ]
                } else {
                    responsePayload = [
                        "jsonrpc": "2.0",
                        "id": id,
                        "error": ["code": -32601, "message": "Method not found"]
                    ]
                }
            default:
                responsePayload = [
                    "jsonrpc": "2.0",
                    "id": id,
                    "error": ["code": -32601, "message": "Method not found"]
                ]
            }

            let data = try JSONSerialization.data(withJSONObject: responsePayload)
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            return (response, data)
        }

        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]
        return URLSession(configuration: config)
    }

    private static func readBody(from request: URLRequest) -> Data {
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

private final class MockRouterState: @unchecked Sendable {
    private let lock = NSLock()
    private var _loginCount = 0
    private var _validSID: String = ""
    var expireNextCall = false
    var invalidateCurrentSID = false

    var loginCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return _loginCount
    }

    func issueNewSID() -> String {
        lock.lock()
        defer { lock.unlock() }
        _loginCount += 1
        _validSID = "sid-initial-\(_loginCount)"
        invalidateCurrentSID = false
        return _validSID
    }

    func shouldReject(sid: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if expireNextCall {
            expireNextCall = false
            return true
        }
        if invalidateCurrentSID {
            return true
        }
        return sid != _validSID
    }
}

private final class MockURLProtocol: URLProtocol, @unchecked Sendable {
    private static let lock = NSLock()
    private nonisolated(unsafe) static var requestHandler: (@Sendable (URLRequest) throws -> (HTTPURLResponse, Data))?

    static func setHandler(_ handler: (@Sendable (URLRequest) throws -> (HTTPURLResponse, Data))?) {
        lock.lock()
        requestHandler = handler
        lock.unlock()
    }

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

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
}
