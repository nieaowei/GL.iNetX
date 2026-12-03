import Foundation
import XCTest
@testable import GL_iNetX

@MainActor
final class T2_AuthAndCoreTests: XCTestCase {
    // MARK: - Feature #1: Challenge-Response Login & Session Errors (T2-01-A..E)

    func test_T2_01_A_loginWrongPasswordAccessDenied() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (client, _) = harness.makeClient()

        let badCreds = RouterCredentials(
            host: "192.168.8.1",
            useHTTPS: false,
            username: "root",
            password: "wrong_password"
        )
        do {
            _ = try await client.login(credentials: badCreds)
            XCTFail("Expected RPCError.accessDenied for wrong password")
        } catch let error as RPCError {
            XCTAssertEqual(error, .accessDenied)
        }

        let currentSID = await client.currentSID
        XCTAssertNil(currentSID)
        XCTAssertEqual(harness.loginCount, 0)

        let toast = ToastManager()
        let appVM = RouterAppViewModel(
            rpcClient: client,
            keychain: MockCredentialsStore(),
            toastManager: toast
        )
        appVM.host = "192.168.8.1"
        appVM.useHTTPS = false
        appVM.username = "root"
        appVM.password = "wrong_password"
        await appVM.connectAndSave(persistToKeychain: false)

        if case .error(let msg) = appVM.connectionState {
            XCTAssertFalse(msg.isEmpty)
        } else {
            XCTFail("Expected connectionState .error on wrong password")
        }
        XCTAssertEqual(toast.currentToast?.style, .error)
        let vmSID = await client.currentSID
        XCTAssertNil(vmSID)
    }

    func test_T2_01_B_loginRateLimitCountdown() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.rateLimitWaitSeconds = 60
        let (client, _) = harness.makeClient()

        let creds = RouterCredentials(
            host: "192.168.8.1",
            useHTTPS: false,
            username: "root",
            password: "goodpassword"
        )
        do {
            _ = try await client.login(credentials: creds)
            XCTFail("Expected RPCError.loginRateLimited")
        } catch let error as RPCError {
            XCTAssertEqual(error, .loginRateLimited(waitSeconds: 60))
            XCTAssertTrue(error.localizedDescription.contains("60"))
        }

        let toast = ToastManager()
        let appVM = RouterAppViewModel(
            rpcClient: client,
            keychain: MockCredentialsStore(),
            toastManager: toast
        )
        appVM.host = "192.168.8.1"
        appVM.username = "root"
        appVM.password = "goodpassword"
        await appVM.connectAndSave(persistToKeychain: false)

        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(toast.currentToast?.message.contains("60") == true)
    }

    func test_T2_01_C_unsupportedCryptAlgorithm() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.challengeAlg = 99
        let (client, _) = harness.makeClient()

        let creds = RouterCredentials(
            host: "192.168.8.1",
            useHTTPS: false,
            username: "root",
            password: "goodpassword"
        )
        do {
            _ = try await client.login(credentials: creds)
            XCTFail("Expected RPCError.unsupportedCryptAlgorithm(99)")
        } catch let error as RPCError {
            XCTAssertEqual(error, .unsupportedCryptAlgorithm(99))
            XCTAssertTrue(error.localizedDescription.contains("99"))
        }
        let currentSID = await client.currentSID
        XCTAssertNil(currentSID)
    }

    func test_T2_01_D_midSessionExpiryRetryFailsTwice() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        XCTAssertEqual(harness.loginCount, 1)

        harness.clearRecordedCalls()
        harness.injectRPCError(for: "system.get_info", code: -32000, message: "Access denied")

        do {
            _ = try await client.getSystemInfo()
            XCTFail("Expected RPCError.accessDenied when retry also fails with -32000")
        } catch let error as RPCError {
            XCTAssertEqual(error, .accessDenied)
        }

        // Initial call fails with -32000 -> single coalesced re-login -> retry with allowRetry: false fails -> stops
        XCTAssertEqual(harness.loginCount, 2)
        XCTAssertEqual(harness.rpcCalls(for: "system.get_info").count, 2)
    }

    func test_T2_01_E_expiredSessionAfterDisconnectAndCallVoidErrors() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let initialSIDRaw = await client.currentSID
        let initialSID = try XCTUnwrap(initialSIDRaw)
        XCTAssertEqual(harness.loginCount, 1)

        await client.disconnect()
        let clearedSID = await client.currentSID
        XCTAssertNil(clearedSID)

        // Next callVoid after disconnect performs fresh login and tolerates `result: null`
        harness.injectRawJSON(for: "system.set_usb_config", data: MT3600BEFixtures.data("null"))
        try await client.callVoid(module: "system", method: "set_usb_config")
        XCTAssertEqual(harness.loginCount, 2)
        let refreshedSID = await client.currentSID
        XCTAssertNotNil(refreshedSID)
        XCTAssertNotEqual(refreshedSID, initialSID)

        // Non-zero err_code in callVoid throws .apiError
        harness.clearInjections()
        harness.injectAPIError(for: "system.set_usb_config", errCode: -5, errMsg: "Invalid parameter")
        do {
            try await client.callVoid(module: "system", method: "set_usb_config")
            XCTFail("Expected RPCError.apiError")
        } catch let error as RPCError {
            XCTAssertEqual(error, .apiError(code: -5, message: "Invalid parameter"))
        }

        // Raw top-level `alive` with invalidated SID returns JSON-RPC -32000 (Live Finding #14)
        harness.invalidateCurrentSID = true
        let session = harness.makeSession()
        let currentSIDRaw = await client.currentSID
        let currentSID = try XCTUnwrap(currentSIDRaw)
        var req = URLRequest(url: try XCTUnwrap(URL(string: "http://192.168.8.1/rpc")))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: [
            "jsonrpc": "2.0",
            "id": 130,
            "method": "alive",
            "params": ["sid": currentSID]
        ])
        let (aliveData, _) = try await session.data(for: req)
        let aliveObj = try XCTUnwrap(try JSONSerialization.jsonObject(with: aliveData) as? [String: Any])
        let errObj = try XCTUnwrap(aliveObj["error"] as? [String: Any])
        XCTAssertEqual(errObj["code"] as? Int, -32000)
        XCTAssertEqual(errObj["message"] as? String, "Access denied")
    }

    // MARK: - Feature #2: Global Init & Menu Discovery Boundary Cases (T2-02-A..E)

    func test_T2_02_A_systemGetInfoMissingOptionalFeatureDicts() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.injectRawJSON(for: "system.get_info", data: Data(#"{"model":"mt3600be"}"#.utf8))
        let client = try await harness.makeAuthenticatedClient()

        let info = try await client.getSystemInfo()
        XCTAssertEqual(info.model, "mt3600be")
        XCTAssertNil(info.hardwareFeature)
        XCTAssertNil(info.softwareFeature)
        XCTAssertFalse(info.supportsFan)
        XCTAssertFalse(info.supportsLCDSchedule)
        XCTAssertFalse(info.supportsUSB)
        XCTAssertFalse(info.supportsPhysicalSwitch)
        XCTAssertFalse(info.supportsBuiltInModem)
        XCTAssertFalse(info.supportsMLO)
        XCTAssertFalse(info.supportsSecondWAN)
        XCTAssertFalse(info.supportsPassthrough)
        XCTAssertEqual(info.nasModuleName, "nas-web")

        let appVM = RouterAppViewModel(
            rpcClient: client,
            keychain: MockCredentialsStore(),
            toastManager: ToastManager()
        )
        appVM.host = "192.168.8.1"
        appVM.username = "root"
        appVM.password = "goodpassword"
        await appVM.connectAndSave(persistToKeychain: false)

        XCTAssertEqual(appVM.connectionState, .connected)
        XCTAssertEqual(SidebarCategory.allCases.count, 7)
        XCTAssertFalse(appVM.visibleDestinations(for: .system).isEmpty)
    }

    func test_T2_02_B_systemGetInfoMalformedJSONDecodingError() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (client, _) = harness.makeClient()

        // Empty object `{}` still decodes safely since all fields on SystemInfoResponse are optional
        harness.injectRawJSON(for: "system.get_info", data: Data("{}".utf8))
        _ = try await client.login(credentials: RouterCredentials(host: "192.168.8.1", username: "root", password: "goodpassword"))
        let emptyInfo = try await client.getSystemInfo()
        XCTAssertNil(emptyInfo.model)

        // Type-mismatched / malformed JSON throws decodingError and transitions ViewModel to .error
        harness.injectRawJSON(for: "system.get_info", data: Data(#"{"model":12345,"cpu_num":"invalid"}"#.utf8))
        do {
            _ = try await client.getSystemInfo()
            XCTFail("Expected RPCError.decodingError for malformed system.get_info")
        } catch let error as RPCError {
            if case .decodingError = error {
                // expected
            } else {
                XCTFail("Expected .decodingError, got \(error)")
            }
        }

        let toast = ToastManager()
        let appVM = RouterAppViewModel(
            rpcClient: client,
            keychain: MockCredentialsStore(),
            toastManager: toast
        )
        appVM.host = "192.168.8.1"
        appVM.username = "root"
        appVM.password = "goodpassword"
        await appVM.connectAndSave(persistToKeychain: false)

        if case .error = appVM.connectionState {
            // expected
        } else {
            XCTFail("Expected .error state on malformed system.get_info")
        }
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    func test_T2_02_C_unknownMethodReturnsRPC32601() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()

        do {
            try await client.callVoid(module: "nonexistent", method: "bogus_method")
            XCTFail("Expected RPCError.rpcError(-32601)")
        } catch let error as RPCError {
            XCTAssertEqual(error, .rpcError(code: -32601, message: "Method not found"))
        }
    }

    func test_T2_02_D_invalidHostURLNormalization() async throws {
        let whitespaceCreds = RouterCredentials(host: "   ", useHTTPS: false, username: "root", password: "pw")
        XCTAssertNil(whitespaceCreds.rpcURL)
        XCTAssertNil(RouterCredentials(host: "", useHTTPS: false, username: "root", password: "pw").rpcURL)
        XCTAssertNil(RouterCredentials(host: "http://exa mple.com", useHTTPS: false, username: "root", password: "pw").rpcURL)

        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (client, _) = harness.makeClient()

        do {
            _ = try await client.login(credentials: whitespaceCreds)
            XCTFail("Expected RPCError.invalidURL")
        } catch let error as RPCError {
            if case .invalidURL = error {
                // expected
            } else {
                XCTFail("Expected .invalidURL, got \(error)")
            }
        }

        let toast = ToastManager()
        let appVM = RouterAppViewModel(
            rpcClient: client,
            keychain: MockCredentialsStore(),
            toastManager: toast
        )
        appVM.host = "   "
        appVM.username = "root"
        appVM.password = "goodpassword"
        await appVM.connectAndSave(persistToKeychain: false)

        if case .error = appVM.connectionState {
            // expected
        } else {
            XCTFail("Expected .error state for invalid host")
        }
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertEqual(harness.loginCount, 0)
    }

    func test_T2_02_E_keychainLoadFailureSurfacedOnBootstrap() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (client, _) = harness.makeClient()
        let store = MockCredentialsStore()
        store.injectedError = KeychainError.unexpectedStatus(-25300)

        let appVM = RouterAppViewModel(
            rpcClient: client,
            keychain: store,
            toastManager: ToastManager()
        )

        XCTAssertFalse(appVM.hasSavedCredentials)
        XCTAssertNotNil(appVM.statusBannerMessage)

        await appVM.bootstrapIfNeeded()
        XCTAssertEqual(appVM.selectedDestination, .connectionSettings)
        XCTAssertEqual(appVM.connectionState, .disconnected)
        XCTAssertEqual(harness.loginCount, 0)
    }

    // MARK: - Feature #3: Real-time WebSocket & Polling Error Handling (T2-03-A..E)

    func test_T2_03_A_requestTimeoutURLErrorMapped() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()

        harness.injectTransportError(for: "system.get_load", error: URLError(.timedOut))
        do {
            _ = try await client.getSystemLoad()
            XCTFail("Expected RPCError.networkError on timeout")
        } catch let error as RPCError {
            if case .networkError = error {
                // expected
            } else {
                XCTFail("Expected .networkError, got \(error)")
            }
        }

        harness.injectTransportError(for: "system.get_info", error: URLError(.timedOut))
        let appVM = RouterAppViewModel(
            rpcClient: client,
            keychain: MockCredentialsStore(),
            toastManager: ToastManager()
        )
        await appVM.refreshSystemStatus()
        XCTAssertFalse(appVM.isRefreshing)
        if case .error = appVM.connectionState {
            // expected
        } else {
            XCTFail("Expected .error state after timedOut refresh")
        }
    }

    func test_T2_03_B_wsMalformedFrameIgnoredGracefully() throws {
        XCTAssertNil(RPCClient.extractWebSocketTopicPayload(from: Data(), expectedTopic: "network_quality.status"))
        XCTAssertNil(RPCClient.extractWebSocketTopicPayload(from: Data("{bad_json".utf8), expectedTopic: "network_quality.status"))
        XCTAssertNil(RPCClient.extractWebSocketTopicPayload(from: Data("[]".utf8), expectedTopic: "network_quality.status"))
        XCTAssertNil(RPCClient.extractWebSocketTopicPayload(
            from: Data(#"{"name":"other.topic","data":{"latency":10}}"#.utf8),
            expectedTopic: "network_quality.status"
        ))
        XCTAssertNil(RPCClient.extractWebSocketTopicPayload(
            from: Data(#"{"name":"network_quality.status","data":null}"#.utf8),
            expectedTopic: "network_quality.status"
        ))

        let validFrame = Data(#"{"name":"network_quality.status","data":{"responsiveness":"bad_type"}}"#.utf8)
        let extracted = try XCTUnwrap(
            RPCClient.extractWebSocketTopicPayload(from: validFrame, expectedTopic: "network_quality.status")
        )
        XCTAssertThrowsError(try JSONDecoder().decode(NetworkQualityStatusPayload.self, from: extracted))
    }

    func test_T2_03_C_non200HTTP502AndInvalidJSONRPCVersion() async throws {
        let sessionID = UUID().uuidString
        defer { HarnessMockURLProtocol.removeHandler(forSessionID: sessionID) }

        final class ResponseModeBox: @unchecked Sendable {
            private let lock = NSLock()
            private var return502 = true

            func setReturn502(_ value: Bool) {
                lock.lock()
                return502 = value
                lock.unlock()
            }

            func shouldReturn502() -> Bool {
                lock.lock()
                defer { lock.unlock() }
                return return502
            }
        }

        let mode = ResponseModeBox()
        HarnessMockURLProtocol.setHandler({ _ in
            if mode.shouldReturn502() {
                return .response(
                    statusCode: 502,
                    headers: ["Content-Type": "text/html"],
                    body: Data("Bad Gateway".utf8)
                )
            }
            return .response(
                statusCode: 200,
                headers: ["Content-Type": "application/json"],
                body: Data(#"{"jsonrpc":"1.0","id":1,"result":{"alg":5,"salt":"s","nonce":"n"}}"#.utf8)
            )
        }, forSessionID: sessionID)

        let session = HarnessMockURLProtocol.makeSession(sessionID: sessionID, delegate: LANTrustDelegate())
        let client = RPCClient(session: session)
        let creds = RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword")

        do {
            _ = try await client.login(credentials: creds)
            XCTFail("Expected RPCError.httpError(statusCode: 502)")
        } catch let error as RPCError {
            XCTAssertEqual(error, .httpError(statusCode: 502))
        }

        mode.setReturn502(false)
        do {
            _ = try await client.login(credentials: creds)
            XCTFail("Expected RPCError.invalidResponse for jsonrpc 1.0")
        } catch let error as RPCError {
            XCTAssertEqual(error, .invalidResponse)
        }
    }

    func test_T2_03_D_pingRecoveryFailsDuringReboot() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()

        harness.pingFailureCount = 3
        let attempt1 = await client.pingRouter()
        let attempt2 = await client.pingRouter()
        let attempt3 = await client.pingRouter()
        let attempt4 = await client.pingRouter()

        XCTAssertFalse(attempt1)
        XCTAssertFalse(attempt2)
        XCTAssertFalse(attempt3)
        XCTAssertTrue(attempt4)
    }

    func test_T2_03_E_taskCancellationDuringPolling() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let appVM = RouterAppViewModel(
            rpcClient: client,
            keychain: MockCredentialsStore(),
            toastManager: toast
        )

        harness.injectTransportError(for: "system.get_load", error: URLError(.cancelled))
        let task = Task {
            try await client.getSystemLoad()
        }
        task.cancel()
        do {
            _ = try await task.value
            XCTFail("Expected cancellation or network error")
        } catch {
            // Expected cancellation / URLError(.cancelled)
        }

        XCTAssertNil(appVM.overview)
        XCTAssertNil(toast.currentToast)
        XCTAssertFalse(appVM.isRefreshing)
    }

    // MARK: - Feature #4: Upload, Download & LuCI Error Cases (T2-04-A..E)

    func test_T2_04_A_uploadHTTP413PayloadTooLarge() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        harness.injectedUploadHTTPStatus = 413

        do {
            try await client.uploadData(
                toRemotePath: "/tmp/firmware.img",
                filename: "firmware.img",
                data: Data([0x01, 0x02, 0x03])
            )
            XCTFail("Expected RPCError.httpError(statusCode: 413)")
        } catch let error as RPCError {
            XCTAssertEqual(error, .httpError(statusCode: 413))
            XCTAssertTrue(error.localizedDescription.contains("413"))
        }
        XCTAssertNil(harness.uploadedFiles["/tmp/firmware.img"])
    }

    func test_T2_04_B_uploadHTTP507InsufficientMemory() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        harness.injectedUploadHTTPStatus = 507

        do {
            try await client.uploadData(
                toRemotePath: "/tmp/firmware.img",
                filename: "firmware.img",
                data: Data([0x01, 0x02, 0x03])
            )
            XCTFail("Expected RPCError.httpError(statusCode: 507)")
        } catch let error as RPCError {
            XCTAssertEqual(error, .httpError(statusCode: 507))
            XCTAssertTrue(error.localizedDescription.contains("507"))
        }
        XCTAssertNil(harness.uploadedFiles["/tmp/firmware.img"])
    }

    func test_T2_04_C_downloadMissingFileHTTP404() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()

        do {
            _ = try await client.download(
                remotePath: "/tmp/does_not_exist.tar",
                filename: "does_not_exist.tar"
            )
            XCTFail("Expected RPCError.httpError(statusCode: 404)")
        } catch let error as RPCError {
            XCTAssertEqual(error, .httpError(statusCode: 404))
        }
    }

    func test_T2_04_D_luciCookieExtractionWhenUninstalledHTTP500() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.luciStatus = 0
        let client = try await harness.makeAuthenticatedClient()

        do {
            _ = try await client.fetchLuCISessionCookies(httpPort: 8080, httpsPort: 8443, redirectHTTPS: true)
            XCTFail("Expected RPCError.httpError(statusCode: 500) when LuCI is uninstalled")
        } catch let error as RPCError {
            XCTAssertEqual(error, .httpError(statusCode: 500))
        }
    }

    func test_T2_04_E_luciCookieExtractionWrongCredsHTTP403() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.luciStatus = 2
        harness.luciAuthShouldFail = true
        let client = try await harness.makeAuthenticatedClient()

        do {
            _ = try await client.fetchLuCISessionCookies(httpPort: 8080, httpsPort: 8443, redirectHTTPS: true)
            XCTFail("Expected RPCError.accessDenied on 403 LuCI auth failure")
        } catch let error as RPCError {
            XCTAssertEqual(error, .accessDenied)
        }

        // Also verify HTTP 200 without sysauth* cookie fails cleanly as .accessDenied
        let sessionID = UUID().uuidString
        defer { HarnessMockURLProtocol.removeHandler(forSessionID: sessionID) }
        HarnessMockURLProtocol.setHandler({ request in
            if request.url?.path == "/cgi-bin/luci" || request.url?.path == "/cgi-bin/luci/" {
                return .response(
                    statusCode: 200,
                    headers: ["Content-Type": "text/html"],
                    body: Data("<html>Login</html>".utf8)
                )
            }
            return .response(statusCode: 404, headers: [:], body: Data())
        }, forSessionID: sessionID)

        let rawSession = HarnessMockURLProtocol.makeSession(sessionID: sessionID, delegate: LANTrustDelegate())
        let rawClient = RPCClient(session: rawSession)
        await rawClient.configure(credentials: RouterCredentials(host: "192.168.8.1", useHTTPS: true, username: "root", password: "bad"))

        do {
            _ = try await rawClient.fetchLuCISessionCookies(httpPort: 8080, httpsPort: 8443, redirectHTTPS: true)
            XCTFail("Expected RPCError.accessDenied when no sysauth cookie is set")
        } catch let error as RPCError {
            XCTAssertEqual(error, .accessDenied)
        }
    }
}
