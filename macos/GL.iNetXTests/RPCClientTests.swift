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
        XCTAssertTrue(RouterCredentials().useHTTPS)
        XCTAssertEqual(
            RouterCredentials(host: "192.168.8.1", useHTTPS: false).rpcURL?.absoluteString,
            "http://192.168.8.1/rpc"
        )
        XCTAssertEqual(
            RouterCredentials(host: "https://192.168.8.1:8443/", useHTTPS: false).rpcURL?.absoluteString,
            "http://192.168.8.1:8443/rpc"
        )
        XCTAssertEqual(
            RouterCredentials(host: "http://192.168.8.1:8443/", useHTTPS: true).rpcURL?.absoluteString,
            "https://192.168.8.1:8443/rpc"
        )
        XCTAssertTrue(LANTrustDelegate.isLocalOrLANHost("192.168.8.1"))
        XCTAssertTrue(LANTrustDelegate.isLocalOrLANHost("10.0.0.1"))
        XCTAssertTrue(LANTrustDelegate.isLocalOrLANHost("router.local"))
        XCTAssertTrue(LANTrustDelegate.isLocalOrLANHost("[::1]"))
        XCTAssertTrue(LANTrustDelegate.isLocalOrLANHost("[fe80::1]"))
        XCTAssertTrue(LANTrustDelegate.isLocalOrLANHost("[fd00::1]"))
        XCTAssertFalse(LANTrustDelegate.isLocalOrLANHost("example.com"))
    }

    func testLANTrustDelegateRejectsPublicDomainsWithLANPrefixesAndMalformedIPv6() {
        // Valid local/LAN hosts
        let expectedAccepted = [
            "192.168.8.1",
            "10.0.0.1",
            "172.16.0.1",
            "172.31.255.254",
            "127.0.0.1",
            "169.254.10.20",
            "100.64.0.1",
            "localhost",
            "router.local",
            "glinet.lan",
            "::1",
            "[::1]",
            "0:0:0:0:0:0:0:1",
            "fd00::1",
            "[fc00::1]",
            "fe80::1%en0",
            "[fe80::1%25en0]"
        ]
        for host in expectedAccepted {
            XCTAssertTrue(LANTrustDelegate.isLocalOrLANHost(host), "Expected LAN host to be accepted: \(host)")
        }

        // Attacker-controlled public domains, malformed hosts, and non-LAN IPs
        let expectedRejected = [
            "192.168.8.1.evil.com",
            "127.0.0.1.nip.io",
            "10.0.0.1.attacker.io",
            "172.16.0.1.evil.org",
            "100.64.0.1.evil.com",
            "169.254.1.1.evil.com",
            "fc.evil.com",
            "fc.evil.com:443",
            "fd00.evil.com",
            "fe80.evil.com",
            "fe80::1.evil.com",
            ":::",
            "[:::]",
            "fe80::1%",
            "fe80::1%25",
            "2001:db8::1",
            "[2001:db8::1]",
            "8.8.8.8",
            "172.15.0.1",
            "172.32.0.1",
            "100.63.0.1",
            "100.128.0.1",
            "192.168..1",
            ".192.168.8.1",
            "192.168.8.1.",
            "010.0.0.1",
            "[192.168.8.1]",
            "[localhost]",
            ".local",
            ".lan",
            "",
            "   "
        ]
        for host in expectedRejected {
            XCTAssertFalse(LANTrustDelegate.isLocalOrLANHost(host), "Expected non-LAN/malformed host to be rejected: \(host)")
        }
    }

    func testCallVoidToleratesEmptyObjectArrayAndNullResult() async throws {
        let callCounter = LockedCounter()
        let session = makeCustomMockSession { request in
            let bodyData = Self.readBody(from: request)
            let json = try JSONSerialization.jsonObject(with: bodyData) as! [String: Any]
            let id = json["id"] as! Int
            let method = json["method"] as! String

            if method == "challenge" {
                return try Self.jsonResponse(id: id, result: [
                    "alg": 1, "salt": "12345678", "hash-method": "sha256", "nonce": "nonce123"
                ])
            }
            if method == "login" {
                let count = callCounter.incrementLogin()
                return try Self.jsonResponse(id: id, result: ["sid": "sid-void-\(count)"])
            }

            let params = json["params"] as? [Any] ?? []
            let sid = params.first as? String ?? ""
            let rpcMethod = params.count > 2 ? (params[2] as? String ?? "") : ""
            switch rpcMethod {
            case "empty_obj":
                return try Self.jsonResponse(id: id, result: [:])
            case "empty_arr":
                return try Self.jsonResponse(id: id, result: [])
            case "null_res":
                return try Self.jsonResponse(id: id, result: NSNull())
            case "err_code_nonzero":
                return try Self.jsonResponse(id: id, result: ["err_code": -5, "err_msg": "Invalid parameter"])
            case "err_msg_only":
                return try Self.jsonResponse(id: id, result: ["err_msg": "Custom failure without code"])
            case "expired_once":
                if sid == "sid-void-1" {
                    return try Self.jsonErrorResponse(id: id, code: -32000, message: "Access denied")
                }
                return try Self.jsonResponse(id: id, result: [:])
            default:
                return try Self.jsonErrorResponse(id: id, code: -32601, message: "Method not found")
            }
        }

        let client = RPCClient(session: session)
        let credentials = RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword")
        _ = try await client.login(credentials: credentials)

        try await client.callVoid(module: "test", method: "empty_obj")
        try await client.callVoid(module: "test", method: "empty_arr")
        try await client.callVoid(module: "test", method: "null_res")

        do {
            try await client.callVoid(module: "test", method: "err_code_nonzero")
            XCTFail("Expected RPCError.apiError")
        } catch let error as RPCError {
            XCTAssertEqual(error, .apiError(code: -5, message: "Invalid parameter"))
        }

        do {
            try await client.callVoid(module: "test", method: "err_msg_only")
            XCTFail("Expected RPCError.apiError for err_msg without err_code")
        } catch let error as RPCError {
            XCTAssertEqual(error, .apiError(code: 0, message: "Custom failure without code"))
        }

        try await client.callVoid(module: "test", method: "expired_once")
        let sidAfterRetry = await client.currentSID
        XCTAssertEqual(sidAfterRetry, "sid-void-2")
    }

    func testCallCustomTimeoutIntervalApplied() async throws {
        let capturedTimeout = LockedValue<TimeInterval?>(nil)
        let session = makeCustomMockSession { request in
            let bodyData = Self.readBody(from: request)
            let json = try JSONSerialization.jsonObject(with: bodyData) as! [String: Any]
            let id = json["id"] as! Int
            let method = json["method"] as! String

            if method == "challenge" {
                return try Self.jsonResponse(id: id, result: [
                    "alg": 1, "salt": "12345678", "hash-method": "sha256", "nonce": "nonce123"
                ])
            }
            if method == "login" {
                return try Self.jsonResponse(id: id, result: ["sid": "sid-timeout"])
            }
            capturedTimeout.set(request.timeoutInterval)
            return try Self.jsonResponse(id: id, result: ["menus": []])
        }

        let client = RPCClient(session: session)
        let credentials = RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword")
        _ = try await client.login(credentials: credentials)

        let _: UIMenuListResponse = try await client.call(module: "ui", method: "get_menu_list", timeoutInterval: 180)
        XCTAssertEqual(capturedTimeout.get(), 180)
    }

    func testUploadDataMultipartFieldsAndHTTPErrors() async throws {
        let capturedRequest = LockedValue<(url: String, contentType: String?, body: String)?>(nil)
        let nextStatusCode = LockedValue<Int>(200)

        let session = makeCustomMockSession { request in
            if request.url?.path == "/rpc" {
                let bodyData = Self.readBody(from: request)
                let json = try JSONSerialization.jsonObject(with: bodyData) as! [String: Any]
                let id = json["id"] as! Int
                let method = json["method"] as! String
                if method == "challenge" {
                    return try Self.jsonResponse(id: id, result: [
                        "alg": 1, "salt": "12345678", "hash-method": "sha256", "nonce": "nonce123"
                    ])
                }
                return try Self.jsonResponse(id: id, result: ["sid": "sid-upload"])
            }

            let bodyText = String(decoding: Self.readBody(from: request), as: UTF8.self)
            capturedRequest.set((
                url: request.url?.absoluteString ?? "",
                contentType: request.value(forHTTPHeaderField: "Content-Type"),
                body: bodyText
            ))
            let status = nextStatusCode.get()
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: status,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            return (response, Data("{}".utf8))
        }

        let client = RPCClient(session: session)
        let credentials = RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword")
        _ = try await client.login(credentials: credentials)

        let payload = Data("firmware-bytes".utf8)
        try await client.uploadData(toRemotePath: "/tmp/firmware.img", filename: "mt3600be.bin", data: payload, timeoutInterval: 120)

        let captured = try XCTUnwrap(capturedRequest.get())
        XCTAssertEqual(captured.url, "http://192.168.8.1/upload")
        XCTAssertTrue(captured.contentType?.contains("multipart/form-data; boundary=") == true)
        XCTAssertTrue(captured.body.contains("name=\"sid\"\r\n\r\nsid-upload"))
        XCTAssertTrue(captured.body.contains("name=\"size\"\r\n\r\n\(payload.count)"))
        XCTAssertTrue(captured.body.contains("name=\"path\"\r\n\r\n/tmp/firmware.img"))
        XCTAssertTrue(captured.body.contains("name=\"file\"; filename=\"mt3600be.bin\""))
        XCTAssertTrue(captured.body.contains("firmware-bytes"))

        nextStatusCode.set(413)
        do {
            try await client.uploadData(toRemotePath: "/tmp/firmware.img", filename: "mt3600be.bin", data: payload)
            XCTFail("Expected HTTP 413 error")
        } catch let error as RPCError {
            XCTAssertEqual(error, .httpError(statusCode: 413))
        }

        nextStatusCode.set(507)
        do {
            try await client.uploadData(toRemotePath: "/tmp/firmware.img", filename: "mt3600be.bin", data: payload)
            XCTFail("Expected HTTP 507 error")
        } catch let error as RPCError {
            XCTAssertEqual(error, .httpError(statusCode: 507))
        }
    }

    func testDownloadFormURLEncodedAndDeleteFlag() async throws {
        let capturedBodies = LockedValue<[String]>([])
        let session = makeCustomMockSession { request in
            if request.url?.path == "/rpc" {
                let bodyData = Self.readBody(from: request)
                let json = try JSONSerialization.jsonObject(with: bodyData) as! [String: Any]
                let id = json["id"] as! Int
                let method = json["method"] as! String
                if method == "challenge" {
                    return try Self.jsonResponse(id: id, result: [
                        "alg": 1, "salt": "12345678", "hash-method": "sha256", "nonce": "nonce123"
                    ])
                }
                return try Self.jsonResponse(id: id, result: ["sid": "sid-dl"])
            }

            let bodyText = String(decoding: Self.readBody(from: request), as: UTF8.self)
            var current = capturedBodies.get()
            current.append(bodyText)
            capturedBodies.set(current)
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/octet-stream"]
            )!
            return (response, Data("log-contents".utf8))
        }

        let client = RPCClient(session: session)
        let credentials = RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword")
        _ = try await client.login(credentials: credentials)

        let dataKeep = try await client.download(remotePath: "/tmp/system.log", filename: "system.log", deleteAfter: false)
        let dataDelete = try await client.download(remotePath: "/tmp/client.ovpn", filename: "client.ovpn", deleteAfter: true)

        XCTAssertEqual(String(decoding: dataKeep, as: UTF8.self), "log-contents")
        XCTAssertEqual(String(decoding: dataDelete, as: UTF8.self), "log-contents")

        let bodies = capturedBodies.get()
        XCTAssertEqual(bodies.count, 2)
        XCTAssertEqual(bodies[0], "sid=sid-dl&path=%2Ftmp%2Fsystem.log&filename=system.log")
        XCTAssertEqual(bodies[1], "sid=sid-dl&path=%2Ftmp%2Fclient.ovpn&filename=client.ovpn&delete=1")
    }

    func testGetRawHTTPWithQueryItemsAndAdminTokenCookie() async throws {
        let captured = LockedValue<(url: String, cookie: String?, method: String?)?>(nil)
        let session = makeCustomMockSession { request in
            if request.url?.path == "/rpc" {
                let bodyData = Self.readBody(from: request)
                let json = try JSONSerialization.jsonObject(with: bodyData) as! [String: Any]
                let id = json["id"] as! Int
                let method = json["method"] as! String
                if method == "challenge" {
                    return try Self.jsonResponse(id: id, result: [
                        "alg": 1, "salt": "12345678", "hash-method": "sha256", "nonce": "nonce123"
                    ])
                }
                return try Self.jsonResponse(id: id, result: ["sid": "sid-raw-token"])
            }

            captured.set((
                url: request.url?.absoluteString ?? "",
                cookie: request.value(forHTTPHeaderField: "Cookie"),
                method: request.httpMethod
            ))
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            return (response, Data(#"{"num_dns_queries":123}"#.utf8))
        }

        let client = RPCClient(session: session)
        let credentials = RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword")
        _ = try await client.login(credentials: credentials)

        let rawData = try await client.getRawHTTP(
            path: "/control/stats",
            queryItems: [URLQueryItem(name: "_", value: "1700000000")]
        )
        XCTAssertEqual(String(decoding: rawData, as: UTF8.self), #"{"num_dns_queries":123}"#)
        let req = try XCTUnwrap(captured.get())
        XCTAssertEqual(req.method, "GET")
        XCTAssertEqual(req.url, "http://192.168.8.1/control/stats?_=1700000000")
        XCTAssertEqual(req.cookie, "Admin-Token=sid-raw-token")
    }

    func testTypedCallSurfacesAPIErrorEnvelopeAndSilentRelogin() async throws {
        struct MeshConnectionStatusResponse: Decodable, Sendable, Equatable {
            let status: Int
        }

        let loginCounter = LockedCounter()
        let session = makeCustomMockSession { request in
            let bodyData = Self.readBody(from: request)
            let json = try JSONSerialization.jsonObject(with: bodyData) as! [String: Any]
            let id = json["id"] as! Int
            let method = json["method"] as! String

            if method == "challenge" {
                return try Self.jsonResponse(id: id, result: [
                    "alg": 1, "salt": "12345678", "hash-method": "sha256", "nonce": "nonce123"
                ])
            }
            if method == "login" {
                let count = loginCounter.incrementLogin()
                return try Self.jsonResponse(id: id, result: ["sid": "sid-typed-\(count)"])
            }

            let params = json["params"] as? [Any] ?? []
            let sid = params.first as? String ?? ""
            let rpcMethod = params.count > 2 ? (params[2] as? String ?? "") : ""
            switch rpcMethod {
            case "get_connection_status":
                return try Self.jsonResponse(id: id, result: [
                    "err_code": 20026001,
                    "err_msg": "common error"
                ])
            case "expired_api_error":
                if sid == "sid-typed-1" {
                    return try Self.jsonResponse(id: id, result: [
                        "err_code": -32000,
                        "err_msg": "Access denied"
                    ])
                }
                return try Self.jsonResponse(id: id, result: ["status": 1])
            default:
                return try Self.jsonErrorResponse(id: id, code: -32601, message: "Method not found")
            }
        }

        let client = RPCClient(session: session)
        let credentials = RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword")
        _ = try await client.login(credentials: credentials)

        do {
            let _: MeshConnectionStatusResponse = try await client.call(module: "mesh", method: "get_connection_status")
            XCTFail("Expected RPCError.apiError")
        } catch let error as RPCError {
            XCTAssertEqual(error, .apiError(code: 20026001, message: "common error"))
        }

        let recovered: MeshConnectionStatusResponse = try await client.call(module: "mesh", method: "expired_api_error")
        XCTAssertEqual(recovered, MeshConnectionStatusResponse(status: 1))
        let currentSID = await client.currentSID
        XCTAssertEqual(currentSID, "sid-typed-2")
    }

    func testCallWithEmptyArrayOrObjectSucceedsOnNullResult() async throws {
        struct TorStatusPayload: Decodable, Equatable, Sendable {
            let enable: Bool
        }

        let mode = LockedValue<String>("nullResult")
        let session = makeCustomMockSession { request in
            let bodyData = Self.readBody(from: request)
            let json = try JSONSerialization.jsonObject(with: bodyData) as! [String: Any]
            let id = json["id"] as! Int
            let method = json["method"] as! String

            if method == "challenge" {
                return try Self.jsonResponse(id: id, result: [
                    "alg": 1, "salt": "12345678", "hash-method": "sha256", "nonce": "nonce123"
                ])
            }
            if method == "login" {
                return try Self.jsonResponse(id: id, result: ["sid": "sid-null-result"])
            }

            switch mode.get() {
            case "nullResult":
                return try Self.jsonResponse(id: id, result: NSNull())
            default:
                let data = try JSONSerialization.data(withJSONObject: ["jsonrpc": "2.0", "id": id])
                let response = HTTPURLResponse(
                    url: request.url!,
                    statusCode: 200,
                    httpVersion: nil,
                    headerFields: ["Content-Type": "application/json"]
                )!
                return (response, data)
            }
        }

        let client = RPCClient(session: session)
        let credentials = RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword")
        _ = try await client.login(credentials: credentials)

        let torStatus: EmptyArrayOrObject<TorStatusPayload> = try await client.call(module: "tor", method: "get_status")
        XCTAssertNil(torStatus.value)

        do {
            let _: TorStatusPayload = try await client.call(module: "tor", method: "get_status")
            XCTFail("Expected invalidResponse for non-nullable struct when result is null")
        } catch let error as RPCError {
            XCTAssertEqual(error, .invalidResponse)
        }

        mode.set("missingResult")
        do {
            let _: EmptyArrayOrObject<TorStatusPayload> = try await client.call(module: "tor", method: "get_status")
            XCTFail("Expected invalidResponse when result key is missing")
        } catch let error as RPCError {
            XCTAssertEqual(error, .invalidResponse)
        }
    }

    func testGetRawHTTPEnsuresSessionAndRetriesOnUnauthorized() async throws {
        let loginCounter = LockedCounter()
        let statsAttempts = LockedCounter()
        let alwaysFailAuth = LockedValue<Bool>(false)

        let session = makeCustomMockSession { request in
            if request.url?.path == "/rpc" {
                let bodyData = Self.readBody(from: request)
                let json = try JSONSerialization.jsonObject(with: bodyData) as! [String: Any]
                let id = json["id"] as! Int
                let method = json["method"] as! String
                if method == "challenge" {
                    return try Self.jsonResponse(id: id, result: [
                        "alg": 1, "salt": "12345678", "hash-method": "sha256", "nonce": "nonce123"
                    ])
                }
                let count = loginCounter.incrementLogin()
                return try Self.jsonResponse(id: id, result: ["sid": "sid-raw-\(count)"])
            }

            _ = statsAttempts.incrementLogin()
            let cookie = request.value(forHTTPHeaderField: "Cookie") ?? ""
            if alwaysFailAuth.get() || cookie == "Admin-Token=sid-raw-1" {
                let response = HTTPURLResponse(
                    url: request.url!,
                    statusCode: 401,
                    httpVersion: nil,
                    headerFields: [:]
                )!
                return (response, Data())
            }

            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            return (response, Data(#"{"ok":true}"#.utf8))
        }

        let client = RPCClient(session: session)
        let credentials = RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword")
        await client.configure(credentials: credentials)

        let data = try await client.getRawHTTP(path: "/control/stats")
        XCTAssertEqual(String(decoding: data, as: UTF8.self), #"{"ok":true}"#)
        let sidAfterRetry = await client.currentSID
        XCTAssertEqual(sidAfterRetry, "sid-raw-2")

        alwaysFailAuth.set(true)
        do {
            _ = try await client.getRawHTTP(path: "/control/stats")
            XCTFail("Expected accessDenied when 401 persists after retry")
        } catch let error as RPCError {
            XCTAssertEqual(error, .accessDenied)
        }
    }

    func testFetchLuCISessionCookiesRespectsExplicitHTTPSInHost() async throws {
        let requestedURLs = LockedValue<[String]>([])
        let session = makeCustomMockSession { request in
            var urls = requestedURLs.get()
            urls.append(request.url?.absoluteString ?? "")
            requestedURLs.set(urls)

            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 302,
                httpVersion: nil,
                headerFields: [
                    "Location": "/cgi-bin/luci/admin/status/overview",
                    "Set-Cookie": "sysauth_https=explicit-https-token; path=/cgi-bin/luci/; HttpOnly; Secure"
                ]
            )!
            return (response, Data())
        }

        let client = RPCClient(session: session)
        let credentials = RouterCredentials(host: "https://192.168.8.1:8443/rpc/", useHTTPS: true, username: "root", password: "goodpassword")
        await client.configure(credentials: credentials)

        let result = try await client.fetchLuCISessionCookies(httpPort: 80, httpsPort: 8443, redirectHTTPS: false)
        XCTAssertEqual(result.targetURL.absoluteString, "https://192.168.8.1:8443/cgi-bin/luci/")
        XCTAssertEqual(requestedURLs.get(), ["https://192.168.8.1:8443/cgi-bin/luci/"])
        XCTAssertEqual(result.cookies.first?.value, "explicit-https-token")
    }

    func testFetchLuCISessionCookiesStopsRedirectAndExtractsSysauth() async throws {
        let requestedPaths = LockedValue<[String]>([])
        let mode = LockedValue<String>("success302")

        let session = makeCustomMockSession { request in
            var paths = requestedPaths.get()
            paths.append(request.url?.absoluteString ?? "")
            requestedPaths.set(paths)

            switch mode.get() {
            case "success302":
                let response = HTTPURLResponse(
                    url: request.url!,
                    statusCode: 302,
                    httpVersion: nil,
                    headerFields: [
                        "Location": "/cgi-bin/luci/admin/status/overview",
                        "Set-Cookie": "sysauth_https=abc123; path=/cgi-bin/luci/; HttpOnly; Secure"
                    ]
                )!
                return (response, Data())
            case "missingCookie200":
                let response = HTTPURLResponse(
                    url: request.url!,
                    statusCode: 200,
                    httpVersion: nil,
                    headerFields: ["Content-Type": "text/html"]
                )!
                return (response, Data("<html>Login</html>".utf8))
            default:
                let response = HTTPURLResponse(
                    url: request.url!,
                    statusCode: 401,
                    httpVersion: nil,
                    headerFields: [:]
                )!
                return (response, Data())
            }
        }

        let client = RPCClient(session: session)
        let credentials = RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword")
        await client.configure(credentials: credentials)

        let result = try await client.fetchLuCISessionCookies(httpPort: 8080, httpsPort: 8443, redirectHTTPS: true)
        XCTAssertEqual(result.targetURL.absoluteString, "https://192.168.8.1:8443/cgi-bin/luci/")
        XCTAssertEqual(result.cookies.first?.name, "sysauth_https")
        XCTAssertEqual(result.cookies.first?.value, "abc123")
        // Verify redirect target was NEVER requested (302 stopped by LuCIRedirectStoppingDelegate)
        XCTAssertEqual(requestedPaths.get(), ["https://192.168.8.1:8443/cgi-bin/luci/"])

        mode.set("missingCookie200")
        do {
            _ = try await client.fetchLuCISessionCookies(httpPort: 8080, httpsPort: 8443, redirectHTTPS: true)
            XCTFail("Expected accessDenied when no sysauth cookie returned")
        } catch let error as RPCError {
            XCTAssertEqual(error, .accessDenied)
        }

        mode.set("status401")
        do {
            _ = try await client.fetchLuCISessionCookies(httpPort: 8080, httpsPort: 8443, redirectHTTPS: true)
            XCTFail("Expected accessDenied on 401")
        } catch let error as RPCError {
            XCTAssertEqual(error, .accessDenied)
        }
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

    private func makeCustomMockSession(
        handler: @escaping @Sendable (URLRequest) throws -> (HTTPURLResponse, Data)
    ) -> URLSession {
        MockURLProtocol.setHandler(handler)
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]
        config.httpShouldSetCookies = false
        config.httpCookieAcceptPolicy = .never
        return URLSession(configuration: config)
    }

    private static func jsonResponse(id: Int, result: Any) throws -> (HTTPURLResponse, Data) {
        let payload: [String: Any] = [
            "jsonrpc": "2.0",
            "id": id,
            "result": result
        ]
        let data = try JSONSerialization.data(withJSONObject: payload)
        let response = HTTPURLResponse(
            url: URL(string: "http://192.168.8.1/rpc")!,
            statusCode: 200,
            httpVersion: nil,
            headerFields: ["Content-Type": "application/json"]
        )!
        return (response, data)
    }

    private static func jsonErrorResponse(id: Int, code: Int, message: String) throws -> (HTTPURLResponse, Data) {
        let payload: [String: Any] = [
            "jsonrpc": "2.0",
            "id": id,
            "error": ["code": code, "message": message]
        ]
        let data = try JSONSerialization.data(withJSONObject: payload)
        let response = HTTPURLResponse(
            url: URL(string: "http://192.168.8.1/rpc")!,
            statusCode: 200,
            httpVersion: nil,
            headerFields: ["Content-Type": "application/json"]
        )!
        return (response, data)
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
            if (300...399).contains(response.statusCode),
               let location = response.value(forHTTPHeaderField: "Location"),
               let redirectURL = URL(string: location, relativeTo: request.url)?.absoluteURL {
                var redirected = URLRequest(url: redirectURL)
                redirected.httpMethod = "GET"
                client?.urlProtocol(self, wasRedirectedTo: redirected, redirectResponse: response)
            }
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

private final class LockedCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var loginCount = 0

    func incrementLogin() -> Int {
        lock.lock()
        defer { lock.unlock() }
        loginCount += 1
        return loginCount
    }
}

private final class LockedValue<T>: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: T

    init(_ initial: T) {
        self.storage = initial
    }

    func get() -> T {
        lock.lock()
        defer { lock.unlock() }
        return storage
    }

    func set(_ newValue: T) {
        lock.lock()
        defer { lock.unlock() }
        storage = newValue
    }
}
