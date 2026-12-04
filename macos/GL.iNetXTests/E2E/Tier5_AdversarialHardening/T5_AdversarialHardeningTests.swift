import Foundation
import WebKit
import XCTest
@testable import GL_iNetX

/// Tier 5 White-Box Adversarial Hardening Suite
/// - Uses MockRouterHarness, HarnessMockURLProtocol, MockCredentialsStore, and fast TimingConfiguration.
/// - ZERO KeychainStore instantiations (`KeychainStore.secItemCallCount == 0` verified).
/// - Tests marked `BUG-REPRODUCING` assert expected post-fix behavior and reproduce confirmed bugs on unpatched source.
@MainActor
final class T5_AdversarialHardeningTests: XCTestCase {
    private static let fastVPNTiming = VPNViewModel.TimingConfiguration(
        dashboardPollInterval: .seconds(60)
    )
    private static let fastServerTiming = VPNServerViewModel.TimingConfiguration(
        serverPollInterval: .seconds(60),
        torPollInterval: .seconds(60)
    )
    private static let fastAppsTiming = ApplicationsViewModel.TimingConfiguration(
        adGuardPollInterval: .seconds(60),
        tailscalePollInterval: .seconds(60),
        zeroTierPollInterval: .seconds(60),
        nasDiskPollInterval: .seconds(60),
        adGuardApplyDelay: .zero,
        tailscaleApplyDelay: .zero,
        zeroTierApplyDelay: .zero,
        nasStartDelay: .zero
    )
    private static let fastM3cTiming = ApplicationsM3cViewModel.TimingConfiguration(
        ddnsApplyDelay: .zero,
        goodCloudLogPollInterval: .seconds(60),
        pluginsRepoPollInterval: .seconds(60),
        sdk4PollInterval: .seconds(60)
    )
    private static let fastF211Timing = NetworkF211ViewModel.TimingConfiguration(
        upnpPollInterval: .seconds(60),
        edgeRouterPollInterval: .seconds(60),
        speedtestPollInterval: .milliseconds(5),
        ipv6PostSaveDelay: .zero,
        igmpSettleDelay: .zero,
        netAdvancedSettleDelay: .zero,
        networkQualityEnableDelay: .zero
    )
    private static let fastSystemTiming = SystemAdminViewModel.TimingConfiguration(
        onlineUpgradePollInterval: .milliseconds(5),
        pingRetryInterval: .milliseconds(5),
        maxPingAttempts: 3
    )

    override func tearDown() {
        XCTAssertEqual(KeychainStore.secItemCallCount, 0, "Tier 5 must never invoke SecItem* APIs")
        super.tearDown()
    }

    // MARK: - T5-01 [Medium] BUG-REPRODUCING: VPN unzip_err_code != 0 (20001219) leaves pending upload state stale

    func test_T5_01_vpnUploadUnzipErr20001219ClearsPendingState() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = VPNViewModel(rpcClient: client, toastManager: toast, timing: Self.fastVPNTiming)
        defer { vm.stopDashboardPolling() }

        // WireGuard upload returns unzip_err_code == 20001219
        harness.injectRawJSON(
            for: "wg-client.check_config",
            data: MT3600BEFixtures.data(#"{"passed":[],"unpassed":[],"conflict":false,"unzip_err_code":20001219}"#)
        )
        let wgCheck = await vm.uploadWGConfigFile(
            filename: "oversized.zip",
            data: Data([0x50, 0x4B, 0x03, 0x04]),
            groupID: 10009
        )
        XCTAssertEqual(wgCheck?.unzipErrCode, 20001219)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(toast.currentToast?.message.contains("20001219") ?? false)
        XCTAssertFalse(harness.hasRPCCall(module: "wg-client", method: "confirm_config"))
        XCTAssertNil(vm.wgPendingUploadCheck, "Failed unzip (20001219) must not leave wgPendingUploadCheck populated for confirm banner")
        XCTAssertNil(vm.wgPendingUploadGroupID, "Failed unzip (20001219) must not leave wgPendingUploadGroupID populated")

        // OpenVPN upload returns unzip_err_code == 20001219
        toast.dismiss()
        harness.injectRawJSON(
            for: "ovpn-client.check_config",
            data: MT3600BEFixtures.data(#"{"passed":[],"unpassed":[],"needinfo":[],"needauth":[],"rootcert":false,"conflict":false,"unzip_err_code":20001219}"#)
        )
        let ovpnCheck = await vm.uploadOVPNConfigFile(
            filename: "oversized.zip",
            data: Data([0x50, 0x4B, 0x03, 0x04]),
            groupID: 42443
        )
        XCTAssertEqual(ovpnCheck?.unzipErrCode, 20001219)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(toast.currentToast?.message.contains("20001219") ?? false)
        XCTAssertFalse(harness.hasRPCCall(module: "ovpn-client", method: "confirm_config"))
        XCTAssertNil(vm.ovpnPendingUploadCheck, "Failed unzip (20001219) must not leave ovpnPendingUploadCheck populated")
        XCTAssertNil(vm.ovpnPendingUploadGroupID, "Failed unzip (20001219) must not leave ovpnPendingUploadGroupID populated")
    }

    // MARK: - T5-02 [Low] BUG-REPRODUCING: removeWGGroup leaves wgPendingUploadCheck stale when no groups remain

    func test_T5_02_vpnRemoveWGGroupClearsPendingUploadState() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = VPNViewModel(rpcClient: client, toastManager: toast, timing: Self.fastVPNTiming)
        defer { vm.stopDashboardPolling() }

        harness.injectRawJSON(
            for: "wg-client.check_config",
            data: MT3600BEFixtures.data(#"{"passed":["a.conf"],"unpassed":[],"conflict":true,"unzip_err_code":0}"#)
        )
        _ = await vm.uploadWGConfigFile(filename: "a.conf", data: Data("[Interface]\n".utf8), groupID: 10009)
        XCTAssertNotNil(vm.wgPendingUploadCheck)

        // Simulate empty group list after removing group 10009
        harness.injectRawJSON(for: "wg-client.get_group_list", data: MT3600BEFixtures.data(#"{"groups":[]}"#))
        let removed = await vm.removeWGGroup(groupID: 10009)
        XCTAssertTrue(removed)
        XCTAssertNil(vm.wgPendingUploadCheck, "Removing the group with pending upload must clear wgPendingUploadCheck")
        XCTAssertNil(vm.wgPendingUploadGroupID)
    }

    // MARK: - T5-03 [High] BUG-REPRODUCING: RPCClient.disconnect() mid-login and credential-change coalescing

    func test_T5_03_rpcClientDisconnectCancelsActiveLoginAndPreventsSIDResurrection() async throws {
        let sessionID = UUID().uuidString
        defer { HarnessMockURLProtocol.removeHandler(forSessionID: sessionID) }

        let loginStarted = DispatchSemaphore(value: 0)
        let releaseLogin = DispatchSemaphore(value: 0)

        HarnessMockURLProtocol.setHandler({ request in
            let body = HarnessMockURLProtocol.readBody(from: request)
            let json = (try? JSONSerialization.jsonObject(with: body) as? [String: Any]) ?? [:]
            let id = (json["id"] as? Int) ?? 1
            let method = (json["method"] as? String) ?? ""

            if method == "challenge" {
                return .response(
                    statusCode: 200,
                    headers: ["Content-Type": "application/json"],
                    body: MT3600BEFixtures.rpcEnvelope(id: id, resultJSON: MT3600BEFixtures.challengeAlg5)
                )
            }
            if method == "login" {
                let params = json["params"] as? [String: Any]
                let user = params?["username"] as? String ?? ""
                if user == "root" {
                    loginStarted.signal()
                    _ = releaseLogin.wait(timeout: .now() + 5)
                    return .response(
                        statusCode: 200,
                        headers: ["Content-Type": "application/json"],
                        body: MT3600BEFixtures.rpcEnvelope(id: id, resultJSON: #"{"sid":"sid-stale-root"}"#)
                    )
                }
                return .response(
                    statusCode: 200,
                    headers: ["Content-Type": "application/json"],
                    body: MT3600BEFixtures.rpcEnvelope(id: id, resultJSON: #"{"sid":"sid-fresh-admin"}"#)
                )
            }
            return .response(
                statusCode: 200,
                headers: ["Content-Type": "application/json"],
                body: MT3600BEFixtures.rpcEnvelope(id: id, resultJSON: "{}")
            )
        }, forSessionID: sessionID)

        let session = HarnessMockURLProtocol.makeSession(sessionID: sessionID, delegate: LANTrustDelegate())
        let client = RPCClient(session: session)
        let credsA = RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "pwA")

        let loginTask = Task {
            try await client.login(credentials: credsA)
        }

        // Wait on background queue so @MainActor doesn't deadlock while waiting for login request arrival
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            DispatchQueue.global().async {
                _ = loginStarted.wait(timeout: .now() + 2)
                cont.resume()
            }
        }

        await client.disconnect()
        releaseLogin.signal()
        _ = try? await loginTask.value

        let sidAfterDisconnect = await client.currentSID
        XCTAssertNil(sidAfterDisconnect, "disconnect() mid-login must prevent stale login response from resurrecting self.sid")

        // Part B: Calling login(credentials: credB) while credA login is in-flight must NOT coalesce onto credA task
        let loginTaskA = Task {
            try await client.login(credentials: credsA)
        }
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            DispatchQueue.global().async {
                _ = loginStarted.wait(timeout: .now() + 2)
                cont.resume()
            }
        }
        let credsB = RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "admin", password: "pwB")
        let loginTaskB = Task {
            try await client.login(credentials: credsB)
        }
        // Give Task B a moment to enter actor RPCClient.login before releasing Task A
        try await Task.sleep(for: .milliseconds(30))
        releaseLogin.signal()

        let sidB = try await loginTaskB.value
        _ = try? await loginTaskA.value
        XCTAssertEqual(sidB, "sid-fresh-admin", "login(credB) must not inherit in-flight credA session token")
    }

    // MARK: - T5-04 [Medium] COVERAGE GAP: RPCClient /upload & /download 401/JSON -32000 session expiry retry

    func test_T5_04_rpcClientUploadAndDownloadSessionExpiryRetry() async throws {
        let sessionID = UUID().uuidString
        defer { HarnessMockURLProtocol.removeHandler(forSessionID: sessionID) }

        final class AuthState: @unchecked Sendable {
            private let lock = NSLock()
            private var _loginCount = 0
            private var _uploadAttempt = 0
            private var _downloadAttempt = 0
            var loginCount: Int { lock.withLock { _loginCount } }
            func incLogin() -> Int { lock.withLock { _loginCount += 1; return _loginCount } }
            func incUpload() -> Int { lock.withLock { _uploadAttempt += 1; return _uploadAttempt } }
            func incDownload() -> Int { lock.withLock { _downloadAttempt += 1; return _downloadAttempt } }
        }
        let state = AuthState()

        HarnessMockURLProtocol.setHandler({ request in
            let path = request.url?.path ?? ""
            if path == "/rpc" {
                let body = HarnessMockURLProtocol.readBody(from: request)
                let json = (try? JSONSerialization.jsonObject(with: body) as? [String: Any]) ?? [:]
                let id = (json["id"] as? Int) ?? 1
                let method = (json["method"] as? String) ?? ""
                if method == "challenge" {
                    return .response(
                        statusCode: 200,
                        headers: ["Content-Type": "application/json"],
                        body: MT3600BEFixtures.rpcEnvelope(id: id, resultJSON: MT3600BEFixtures.challengeAlg5)
                    )
                }
                let lc = state.incLogin()
                let sid = "sid-retry-\(lc)"
                return .response(
                    statusCode: 200,
                    headers: ["Content-Type": "application/json"],
                    body: MT3600BEFixtures.rpcEnvelope(id: id, resultJSON: #"{"sid":"\#(sid)"}"#)
                )
            }
            if path == "/upload" {
                let upAttempt = state.incUpload()
                if upAttempt == 1 {
                    return .response(statusCode: 401, headers: [:], body: Data())
                }
                if upAttempt == 3 {
                    return .response(
                        statusCode: 200,
                        headers: ["Content-Type": "application/json"],
                        body: Data(#"{"err_code":-32000,"err_msg":"Access denied"}"#.utf8)
                    )
                }
                return .response(statusCode: 200, headers: ["Content-Type": "application/json"], body: Data("{}".utf8))
            }
            if path == "/download" {
                let dlAttempt = state.incDownload()
                if dlAttempt == 1 {
                    return .response(statusCode: 403, headers: [:], body: Data())
                }
                if dlAttempt == 2 {
                    return .response(statusCode: 200, headers: ["Content-Type": "application/octet-stream"], body: Data("PAYLOAD".utf8))
                }
                if dlAttempt == 3 {
                    return .response(
                        statusCode: 200,
                        headers: ["Content-Type": "application/json"],
                        body: Data(#"{"err_code":-1,"err_msg":"file missing"}"#.utf8)
                    )
                }
                return .response(
                    statusCode: 200,
                    headers: ["Content-Type": "text/plain"],
                    body: Data(#"{"err_code":-2,"err_msg":"not found"}"#.utf8)
                )
            }
            return .response(statusCode: 404, headers: [:], body: Data())
        }, forSessionID: sessionID)

        let session = HarnessMockURLProtocol.makeSession(sessionID: sessionID, delegate: LANTrustDelegate())
        let client = RPCClient(session: session)
        let creds = RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword")
        _ = try await client.login(credentials: creds)

        // Upload 401 -> re-login -> retry succeeds
        try await client.uploadData(toRemotePath: "/tmp/a.bin", filename: "a.bin", data: Data([1, 2, 3]))
        XCTAssertEqual(state.loginCount, 2)

        // Upload HTTP 200 JSON err_code -32000 -> re-login -> retry succeeds
        try await client.uploadData(toRemotePath: "/tmp/b.bin", filename: "b.bin", data: Data([4, 5, 6]))
        XCTAssertEqual(state.loginCount, 3)

        // Download 403 -> re-login -> retry succeeds
        let downloaded = try await client.download(remotePath: "/tmp/ok.bin", filename: "ok.bin")
        XCTAssertEqual(String(decoding: downloaded, as: UTF8.self), "PAYLOAD")
        XCTAssertEqual(state.loginCount, 4)

        // Download HTTP 200 JSON err_code -1 -> surfaces RPCError.apiError
        do {
            _ = try await client.download(remotePath: "/tmp/missing.bin", filename: "missing.bin")
            XCTFail("Expected RPCError.apiError for JSON error in /download")
        } catch let error as RPCError {
            XCTAssertEqual(error, .apiError(code: -1, message: "file missing"))
        }

        // Download HTTP 200 text/plain JSON err_code -2 -> also inspected and surfaces RPCError.apiError
        do {
            _ = try await client.download(remotePath: "/tmp/missing2.bin", filename: "missing2.bin")
            XCTFail("Expected RPCError.apiError for text/plain JSON error in /download")
        } catch let error as RPCError {
            XCTAssertEqual(error, .apiError(code: -2, message: "not found"))
        }
    }

    // MARK: - T5-05 [Medium] BUG-REPRODUCING: LuCI 302 must reject non-LAN redirects & Admin-Token must parse comma-folded Set-Cookie

    func test_T5_05_rpcClientLuCIRedirectRejectsNonLANHostAndHandlesMultiSetCookie() async throws {
        let sessionID = UUID().uuidString
        defer { HarnessMockURLProtocol.removeHandler(forSessionID: sessionID) }

        final class Capture: @unchecked Sendable {
            private let lock = NSLock()
            private var _requestedHosts: [String] = []
            var requestedHosts: [String] { lock.withLock { _requestedHosts } }
            func append(_ host: String) { lock.withLock { _requestedHosts.append(host) } }
        }
        let capture = Capture()

        HarnessMockURLProtocol.setHandler({ request in
            let host = request.url?.host ?? ""
            capture.append(host)

            if request.url?.path == "/rpc" {
                let body = HarnessMockURLProtocol.readBody(from: request)
                let json = (try? JSONSerialization.jsonObject(with: body) as? [String: Any]) ?? [:]
                let id = (json["id"] as? Int) ?? 1
                let method = (json["method"] as? String) ?? ""
                if method == "challenge" {
                    return .response(
                        statusCode: 200,
                        headers: ["Content-Type": "application/json"],
                        body: MT3600BEFixtures.rpcEnvelope(id: id, resultJSON: MT3600BEFixtures.challengeAlg5)
                    )
                }
                return .response(
                    statusCode: 200,
                    headers: [
                        "Content-Type": "application/json",
                        "Set-Cookie": "theme=dark, Admin-Token=sid-from-comma-cookie; Path=/; HttpOnly"
                    ],
                    body: MT3600BEFixtures.rpcEnvelope(id: id, resultJSON: "{}")
                )
            }

            if host == "192.168.8.1" {
                return .response(
                    statusCode: 302,
                    headers: ["Location": "https://evil.example.com/phish"],
                    body: Data()
                )
            }
            return .response(
                statusCode: 302,
                headers: ["Set-Cookie": "sysauth_https=leaked; path=/"],
                body: Data()
            )
        }, forSessionID: sessionID)

        let session = HarnessMockURLProtocol.makeSession(sessionID: sessionID, delegate: LANTrustDelegate())
        let client = RPCClient(session: session)
        let creds = RouterCredentials(host: "192.168.8.1", useHTTPS: true, username: "root", password: "secret")

        // 1. Comma-folded Set-Cookie Admin-Token extraction
        let sid = try await client.login(credentials: creds)
        XCTAssertEqual(sid, "sid-from-comma-cookie", "extractAdminToken must parse Admin-Token from comma-folded Set-Cookie headers")

        // 2. LuCI 302 to non-LAN host must be rejected without forwarding credentials
        do {
            _ = try await client.fetchLuCISessionCookies(httpPort: 8080, httpsPort: 8443, redirectHTTPS: true)
            XCTFail("Expected non-LAN 302 redirect in fetchLuCISessionCookies to fail")
        } catch {
            XCTAssertFalse(
                capture.requestedHosts.contains("evil.example.com"),
                "fetchLuCISessionCookies must NEVER POST credentials to non-LAN Location redirect target"
            )
        }
    }

    // MARK: - T5-06 [High] BUG-REPRODUCING: SDK4 plugin filtering must enforce country, firmware_categories, mode & hidden_features

    func test_T5_06_sdk4PluginFilteringEnforcesCountryFirmwareAndModeRules() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.setSystemInfoJSON("""
        {
          "model": "mt3600be",
          "country_code": "CN",
          "firmware_category": "2c",
          "hidden_features": ["hidden-sdk4-plugin"],
          "hardware_feature": {"fan": true, "usb": "2.0"},
          "software_feature": {"vpn": true, "adguard": true, "tor": true, "nas": true, "ksmbd": false}
        }
        """)
        harness.injectRawJSON(
            for: "ui.get_menu_list",
            data: MT3600BEFixtures.data("""
            {
              "menus": [
                {"view": "momo", "parent": "applications", "level": 1, "index": 10, "lang_hide": ["zh-cn"]},
                {"view": "excluded-in-cn", "parent": "applications", "level": 1, "index": 11, "country": {"exclude": true, "codes": ["CN"]}},
                {"view": "us-only-plugin", "parent": "applications", "level": 1, "index": 12, "country": {"exclude": false, "codes": ["US"]}},
                {"view": "wrong-fw-cat", "parent": "applications", "level": 1, "index": 13, "firmware_categories": ["4a"]},
                {"view": "ap-only-plugin", "parent": "applications", "level": 1, "index": 14, "show_mode": ["ap"]},
                {"view": "hidden-in-router", "parent": "applications", "level": 1, "index": 15, "hidden_mode": ["router"]},
                {"view": "hidden-sdk4-plugin", "parent": "applications", "level": 1, "index": 16}
              ]
            }
            """)
        )

        let (client, _) = harness.makeClient()
        let appVM = RouterAppViewModel(
            rpcClient: client,
            keychain: MockCredentialsStore(),
            toastManager: ToastManager()
        )
        appVM.host = "192.168.8.1"
        appVM.username = "root"
        appVM.password = "goodpassword"
        await appVM.connectAndSave(persistToKeychain: false)

        let discovered = appVM.installedSDK4Plugins.map(\.view)
        XCTAssertTrue(discovered.contains("momo"), "CN non-censorship: lang_hide ['zh-cn'] must NOT hide momo")
        XCTAssertFalse(discovered.contains("excluded-in-cn"), "country.exclude=true with CN must filter plugin")
        XCTAssertFalse(discovered.contains("us-only-plugin"), "country.exclude=false with ['US'] must filter plugin on CN")
        XCTAssertFalse(discovered.contains("wrong-fw-cat"), "firmware_categories mismatch must filter plugin")
        XCTAssertFalse(discovered.contains("ap-only-plugin"), "show_mode ['ap'] must filter plugin in router mode")
        XCTAssertFalse(discovered.contains("hidden-in-router"), "hidden_mode ['router'] must filter plugin in router mode")
        XCTAssertFalse(discovered.contains("hidden-sdk4-plugin"), "hidden_features must filter plugin")
    }

    // MARK: - T5-07 [Medium] COVERAGE GAP: RouterAppViewModel partial connect failure & Keychain delete error

    func test_T5_07_routerAppViewModelPartialConnectFailureAndKeychainDeleteFailure() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (client, _) = harness.makeClient()
        let credStore = MockCredentialsStore()
        let toast = ToastManager()
        let appVM = RouterAppViewModel(rpcClient: client, keychain: credStore, toastManager: toast)

        // Login succeeds, keychain save succeeds, then system.get_info fails -> .error state
        harness.injectRPCError(for: "system.get_info", code: -32601, message: "Method not found")
        appVM.host = "192.168.8.1"
        appVM.username = "root"
        appVM.password = "goodpassword"
        await appVM.connectAndSave(persistToKeychain: true)

        if case .error = appVM.connectionState {
            // expected
        } else {
            XCTFail("Expected .error when system.get_info fails after login")
        }
        XCTAssertTrue(appVM.hasSavedCredentials)
        XCTAssertEqual(toast.currentToast?.style, .error)

        // Keychain delete throws unexpectedStatus -> surfaces .error while sid is disconnected
        credStore.injectedError = KeychainError.unexpectedStatus(-25300)
        await appVM.clearSavedCredentials()
        let sidAfterClear = await client.currentSID
        XCTAssertNil(sidAfterClear)
        if case .error = appVM.connectionState {
            // expected
        } else {
            XCTFail("Expected .error when keychain.delete() throws")
        }
        XCTAssertTrue(appVM.hasSavedCredentials)
    }

    // MARK: - T5-08 [Medium] BUG-REPRODUCING: WirelessViewModel EasyMesh 20026001 after prior enabled state

    func test_T5_08_wirelessEasyMeshDisabled20026001ClearsStaleEnabledMeshConfig() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let vm = WirelessViewModel(
            rpcClient: client,
            toastManager: ToastManager(),
            postSaveRefreshDelay: .zero,
            onboardingPollInterval: .milliseconds(5),
            onboardingPollTimeout: .milliseconds(50)
        )

        harness.injectRawJSON(for: "mesh.get_config", data: MT3600BEFixtures.data(#"{"enabled":true,"mode":"controller"}"#))
        await vm.loadEasyMesh()
        XCTAssertFalse(vm.isMeshGracefullyDisabled)

        // Now router disables EasyMesh and subsequent mesh.get_config returns 20026001
        harness.injectAPIError(for: "mesh.get_config", errCode: 20026001, errMsg: "EasyMesh disabled")
        await vm.loadEasyMesh()

        XCTAssertTrue(vm.meshDisabledErrorObserved)
        XCTAssertNil(vm.meshErrorMessage)
        XCTAssertTrue(vm.isMeshGracefullyDisabled, "isMeshGracefullyDisabled must be true when mesh.get_config returns 20026001 even after prior enabled load")
    }

    // MARK: - T5-09 [Medium] BUG-REPRODUCING: NetworkF29 static bind & NetworkF210 port-forward ViewModel validation bypass

    func test_T5_09_networkF29StaticBindAndF210PortForwardViewModelValidation() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()

        let f29VM = NetworkF29ViewModel(rpcClient: client, toastManager: toast)
        let invalidBindOK = await f29VM.addStaticBind(
            mac: "AA:BB:CC:DD:EE:FF",
            ip: "999.999.1.1",
            hostname: "host",
            name: "n1"
        )
        XCTAssertFalse(invalidBindOK, "NetworkF29ViewModel.addStaticBind must reject invalid IPv4 before RPC")
        XCTAssertFalse(harness.hasRPCCall(module: "vlan_subnet", method: "add_static_bind"))

        let invalidSetBindOK = await f29VM.setStaticBind(
            mac: "AA:BB:CC:DD:EE:FF",
            ip: "192.168.8.50",
            hostname: "12345",
            name: "bad,name"
        )
        XCTAssertFalse(invalidSetBindOK, "NetworkF29ViewModel.setStaticBind must reject all-numeric hostname / bad name before RPC")
        XCTAssertFalse(harness.hasRPCCall(module: "vlan_subnet", method: "set_static_bind"))

        toast.dismiss()
        let f210VM = NetworkF210ViewModel(rpcClient: client, toastManager: toast)
        let invalidPF = await f210VM.addPortForward(
            NetworkFirewallAddPortForwardParams(
                name: "",
                proto: "TCP",
                dest: "lan",
                destIP: "not-an-ip",
                destPort: "0",
                src: "wan",
                srcDport: "99999-1",
                enabled: true
            )
        )
        XCTAssertFalse(invalidPF, "NetworkF210ViewModel.addPortForward must validate port/IP before RPC")
        XCTAssertFalse(harness.hasRPCCall(module: "firewall", method: "add_port_forward"))

        let invalidSetPF = await f210VM.setPortForward(
            NetworkFirewallSetPortForwardParams(
                id: NetworkFlexibleID("1"),
                name: "DMZ",
                proto: "tcp",
                dest: "lan",
                destIP: "192.168.8.10",
                destPort: "80",
                src: "wan",
                srcDport: "8080",
                enabled: true
            )
        )
        XCTAssertFalse(invalidSetPF, "NetworkF210ViewModel.setPortForward must validate reserved name DMZ before RPC")
        XCTAssertFalse(harness.hasRPCCall(module: "firewall", method: "set_port_forward"))

        let invalidACL = await f210VM.addACLRule(
            NetworkACLAddRuleParams(
                name: "",
                family: "ipv4",
                proto: "tcp",
                src: "lan",
                srcIP: ["bad-ip"],
                srcPort: "0",
                dest: "wan",
                destIP: [""],
                destPort: "443",
                target: "DROP",
                enabled: true
            )
        )
        XCTAssertFalse(invalidACL, "NetworkF210ViewModel.addACLRule must validate rule before RPC")
        XCTAssertFalse(harness.hasRPCCall(module: "firewall", method: "add_acl_rule"))

        let invalidEditACL = await f210VM.editACLRule(
            NetworkACLEditRuleParams(
                id: NetworkFlexibleID("1"),
                name: "BadACL",
                family: "ipv6",
                proto: "tcp",
                src: "lan",
                srcIP: ["192.168.8.1"],
                srcPort: nil,
                dest: "wan",
                destIP: [""],
                destPort: "443",
                target: "DROP",
                enabled: true
            )
        )
        XCTAssertFalse(invalidEditACL, "NetworkF210ViewModel.editACLRule must reject IPv4 address under IPv6 family before RPC")
        XCTAssertFalse(harness.hasRPCCall(module: "firewall", method: "edit_acl_rule"))

        let invalidOpenPort = await f210VM.addOpenPortRule(
            NetworkFirewallAddOpenPortParams(
                name: "BadOpen",
                src: "wan",
                proto: "tcp",
                destPort: "70000",
                target: "ACCEPT",
                enabled: true
            )
        )
        XCTAssertFalse(invalidOpenPort, "NetworkF210ViewModel.addOpenPortRule must reject out-of-range port before RPC")
        XCTAssertFalse(harness.hasRPCCall(module: "firewall", method: "add_rule"))

        let invalidSetOpenPort = await f210VM.setOpenPortRule(
            NetworkFirewallSetOpenPortParams(
                id: NetworkFlexibleID("1"),
                name: "DMZ",
                src: "wan",
                proto: "tcp",
                destPort: "8443",
                target: "ACCEPT",
                enabled: true
            )
        )
        XCTAssertFalse(invalidSetOpenPort, "NetworkF210ViewModel.setOpenPortRule must reject reserved name DMZ before RPC")
        XCTAssertFalse(harness.hasRPCCall(module: "firewall", method: "set_rule"))
    }

    // MARK: - T5-10 [Medium] COVERAGE GAP: Security scan malformed WebSocket frame resilience & switch sync err_msg

    func test_T5_10_systemAdminSecurityScanMalformedWSFrameAndSwitchSyncErrMsg() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()

        let vm = SystemAdminViewModel(
            rpcClient: client,
            toastManager: toast,
            timing: Self.fastSystemTiming,
            webSocketSubscriber: { _ in
                AsyncThrowingStream { continuation in
                    continuation.yield(Data("{malformed_json".utf8))
                    continuation.yield(Data(#"{"score":80,"scanning":false,"items":[{"id":"admin_pw","status":"fixing"}]}"#.utf8))
                    continuation.yield(Data(#"{"score":100,"scanning":false,"items":[{"id":"admin_pw","status":"safe"}]}"#.utf8))
                    continuation.finish()
                }
            }
        )

        vm.pendingFixingItemID = "admin_pw"
        vm.startSecurityScanSubscription()
        try await Task.sleep(for: .milliseconds(50))

        XCTAssertNil(vm.securityScanErrorMessage)
        XCTAssertEqual(vm.securityScanStatus?.score, 100)
        XCTAssertNil(vm.pendingFixingItemID, "Receiving non-fixing status for pendingFixingItemID must clear it")

        // Switch button check_sync_status returns err_msg -> must abort before set_config
        harness.injectRawJSON(
            for: "switch-button.check_sync_status",
            data: MT3600BEFixtures.data(#"{"sync":0,"err_msg":"hardware busy"}"#)
        )
        let applied = await vm.applySwitchButton(funcName: "led", subFunc: nil)
        XCTAssertFalse(applied)
        XCTAssertNil(vm.pendingSyncConfirmation)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertFalse(harness.hasRPCCall(module: "switch-button", method: "set_config"))
    }

    // MARK: - T5-11 [Medium] COVERAGE GAP: Applications NAS WebDAV reserved ports, -1 conflict & -2 10-share cap

    func test_T5_11_applicationsNASWebDAVReservedPortsAndShareCapMinus2() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.setNASRunning(true)
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = ApplicationsViewModel(rpcClient: client, toastManager: toast, timing: Self.fastAppsTiming)
        vm.activateNASView()
        defer { vm.deactivateNASView() }

        await vm.loadNAS(module: "nas-web", allowPolling: false)

        // WebDAV on reserved port 80/443/8080/8443 blocked client-side
        let reservedProto = NASProtoConfigItem(name: "webdav", shareType: 1, enable: true, port: 8080)
        let blockedReserved = await vm.saveNASProtoConfig(module: "nas-web", protos: [reservedProto], portInputs: ["webdav": "22"])
        XCTAssertFalse(blockedReserved)
        XCTAssertFalse(harness.hasRPCCall(module: "nas-web", method: "set_proto_config"))
        XCTAssertEqual(toast.currentToast?.style, .error)

        // Port conflict err_code -1 mapped cleanly
        toast.dismiss()
        harness.injectAPIError(for: "nas-web.set_proto_config", errCode: -1, errMsg: "Port in use")
        let portConflict = await vm.saveNASProtoConfig(module: "nas-web", protos: [reservedProto], portInputs: ["webdav": "9091"])
        XCTAssertFalse(portConflict)
        XCTAssertTrue(toast.currentToast?.message.contains("-1") ?? false)

        // Share add err_code -2 (max 10 shares) mapped cleanly
        toast.dismiss()
        harness.injectAPIError(for: "nas-web.add_share", errCode: -2, errMsg: "Max shares reached")
        let capHit = await vm.addNASShare(
            module: "nas-web",
            params: NASAddShareParams(file: "/mnt/sda1/ShareNew", proto: "samba", shareName: "ShareNew", publicAccess: 0, publicReadonly: nil, users: [])
        )
        XCTAssertFalse(capHit)
        XCTAssertTrue(toast.currentToast?.message.contains("10") ?? false)
    }

    // MARK: - T5-12 [Medium] COVERAGE GAP: M3c Momo filename traversal, Avahi missing umdns & Generic SDK4 failure

    func test_T5_12_applicationsM3cMomoFilenameValidationAvahiMissingUmdnsAndGenericError() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = ApplicationsM3cViewModel(rpcClient: client, toastManager: toast, timing: Self.fastM3cTiming)
        defer { vm.stopAllPolling() }

        // Momo profile path traversal rejected before RPC
        let saveBad = await vm.saveMomoProfile(source: "file:../evil.yaml", text: "port: 7890", preferLocal: true, activateAfterSave: false)
        XCTAssertFalse(saveBad)
        XCTAssertFalse(harness.hasRPCCall(module: "momo", method: "save_profile"))

        let renameBad = await vm.renameMomoProfile(oldName: "a.yaml", newName: "../b.yaml")
        XCTAssertNil(renameBad)
        XCTAssertFalse(harness.hasRPCCall(module: "momo", method: "rename_profile"))

        // Avahi toggleAvahiUmdns when missing == true
        vm.activateAvahiView()
        await vm.loadAvahi()
        harness.injectRawJSON(for: "avahi-daemon.disable_umdns", data: MT3600BEFixtures.data(#"{"missing":true}"#))
        let toggled = await vm.toggleAvahiUmdns()
        XCTAssertTrue(toggled)
        XCTAssertEqual(toast.currentToast?.style, .info)

        // Generic SDK4 fallback when both get_status and get_config return -32601
        harness.injectRPCError(for: "unknown-mod.get_status", code: -32601, message: "Method not found")
        harness.injectRPCError(for: "unknown-mod.get_config", code: -32601, message: "Method not found")
        await vm.loadGenericSDK4Plugin(module: "unknown-mod")
        XCTAssertFalse(vm.hasLoadedGenericPlugin)
        XCTAssertNotNil(vm.genericPluginErrorMessage)
    }

    // MARK: - T5-13 [Medium] COVERAGE GAP: F2.11 IPv6 3-attempt post-save retry, Speedtest <1Mbps & 20-poll timeout

    func test_T5_13_networkF211IPv6RetryRecoveryAndSpeedtestSub1MbpsAndTimeout() async throws {
        let sessionID = UUID().uuidString
        defer { HarnessMockURLProtocol.removeHandler(forSessionID: sessionID) }

        final class Counter: @unchecked Sendable {
            private let lock = NSLock()
            private var _ipv6GetCount = 0
            private var _speedPollCount = 0
            private var _failAllSpeedtest = false
            var ipv6GetCount: Int { lock.withLock { _ipv6GetCount } }
            var speedPollCount: Int {
                get { lock.withLock { _speedPollCount } }
                set { lock.withLock { _speedPollCount = newValue } }
            }
            var failAllSpeedtest: Bool {
                get { lock.withLock { _failAllSpeedtest } }
                set { lock.withLock { _failAllSpeedtest = newValue } }
            }
            func incIPv6() -> Int { lock.withLock { _ipv6GetCount += 1; return _ipv6GetCount } }
            func incSpeedPoll() -> Int { lock.withLock { _speedPollCount += 1; return _speedPollCount } }
        }
        let state = Counter()

        HarnessMockURLProtocol.setHandler({ request in
            let body = HarnessMockURLProtocol.readBody(from: request)
            let json = (try? JSONSerialization.jsonObject(with: body) as? [String: Any]) ?? [:]
            let id = (json["id"] as? Int) ?? 1
            let method = (json["method"] as? String) ?? ""
            if method == "challenge" {
                return .response(statusCode: 200, headers: ["Content-Type": "application/json"], body: MT3600BEFixtures.rpcEnvelope(id: id, resultJSON: MT3600BEFixtures.challengeAlg5))
            }
            if method == "login" {
                return .response(statusCode: 200, headers: ["Content-Type": "application/json"], body: MT3600BEFixtures.rpcEnvelope(id: id, resultJSON: MT3600BEFixtures.loginSuccess))
            }
            let params = json["params"] as? [Any] ?? []
            let module = params.count > 1 ? (params[1] as? String ?? "") : ""
            let rpcMethod = params.count > 2 ? (params[2] as? String ?? "") : ""

            if module == "ipv6" && rpcMethod == "get_ipv6" {
                let ipv6Count = state.incIPv6()
                if ipv6Count <= 2 {
                    return .failure(URLError(.cannotConnectToHost))
                }
                return .response(statusCode: 200, headers: ["Content-Type": "application/json"], body: MT3600BEFixtures.rpcEnvelope(id: id, resultJSON: MT3600BEFixtures.ipv6Config))
            }
            if module == "speedtest" && rpcMethod == "get_status" {
                _ = state.incSpeedPoll()
                if state.failAllSpeedtest {
                    return .response(statusCode: 200, headers: ["Content-Type": "application/json"], body: MT3600BEFixtures.rpcEnvelope(id: id, resultJSON: #"{"state":"running","progress":50}"#))
                }
                return .response(statusCode: 200, headers: ["Content-Type": "application/json"], body: MT3600BEFixtures.rpcEnvelope(id: id, resultJSON: #"{"state":"finished","progress":100,"upload":{"average":0.4},"download":{"average":50.0}}"#))
            }
            return .response(statusCode: 200, headers: ["Content-Type": "application/json"], body: MT3600BEFixtures.rpcEnvelope(id: id, resultJSON: "{}"))
        }, forSessionID: sessionID)

        let session = HarnessMockURLProtocol.makeSession(sessionID: sessionID, delegate: LANTrustDelegate())
        let client = RPCClient(session: session)
        _ = try await client.login(credentials: RouterCredentials(host: "192.168.8.1", username: "root", password: "goodpassword"))

        let toast = ToastManager()
        let vm = NetworkF211ViewModel(rpcClient: client, toastManager: toast, timing: Self.fastF211Timing)
        defer { vm.stopAllPolling() }

        // IPv6 post-save 3-attempt retry recovers on 3rd attempt
        let ipv6Saved = await vm.saveIPv6Config(NetworkIPv6SetParams(enable: true, lanMode: .native, lanDNSMode: true, lanIP: nil, lanDNS1: nil, lanDNS2: nil))
        XCTAssertTrue(ipv6Saved)
        XCTAssertEqual(state.ipv6GetCount, 3)

        // Speedtest <1Mbps upload yields info toast and (0, 50)
        let sub1 = await vm.runSpeedtest()
        XCTAssertEqual(sub1?.uploadMbps, 0)
        XCTAssertEqual(sub1?.downloadMbps, 50)
        XCTAssertEqual(toast.currentToast?.style, .info)

        // Speedtest 20-poll timeout yields nil + error toast
        state.failAllSpeedtest = true
        state.speedPollCount = 0
        let timedOut = await vm.runSpeedtest()
        XCTAssertNil(timedOut)
        XCTAssertEqual(state.speedPollCount, 20)
        XCTAssertFalse(vm.isRunningSpeedtest)
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    // MARK: - T5-14 [Medium] COVERAGE GAP: Clients remote self-block guard, 1000-MAC cap & Parental NetNAT block

    func test_T5_14_clientsAccessControlSelfGuardMaxLimitAndParentalNetNatBlock() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = ClientsViewModel(
            rpcClient: client,
            toastManager: toast,
            pollInterval: .seconds(60),
            flowPollInterval: .seconds(60)
        )
        defer {
            vm.stopClientsPolling()
            vm.stopFlowPolling()
        }

        harness.injectRawJSON(
            for: "clients.get_list",
            data: MT3600BEFixtures.data(#"{"clients":[{"mac":"11:22:33:44:55:01","ip":"192.168.8.50","name":"MyMac","online":true,"remote":true,"type":2},{"mac":"11:22:33:44:55:02","ip":"192.168.8.51","name":"Phone","online":true,"remote":false,"type":9}]}"#)
        )
        // Seed maxAccessControlMACCount (1000) MACs in blacklist
        let maxCount = ClientsValidation.maxAccessControlMACCount
        let maxMACs = (0..<maxCount).map { i in
            String(format: "AA:BB:CC:DD:%02X:%02X", (i >> 8) & 0xFF, i & 0xFF)
        }
        let macJSON = maxMACs.map { "\"\($0)\"" }.joined(separator: ",")
        harness.injectRawJSON(
            for: "black_white_list.get_config",
            data: MT3600BEFixtures.data(#"{"mode":"black","black_mac":[\#(macJSON)],"white_mac":[]}"#)
        )
        await vm.loadClients(systemInfo: nil)

        // Remote self client cannot be blocked
        let selfClient = try XCTUnwrap(vm.visibleClients.first(where: \.remote))
        await vm.toggleClientAccess(client: selfClient, enabled: true, systemInfo: nil)
        XCTAssertFalse(harness.hasRPCCall(module: "black_white_list", method: "set_single_mac"))
        XCTAssertEqual(toast.currentToast?.style, .error)

        // Non-remote client blocked at maxAccessControlMACCount (1000) limit
        toast.dismiss()
        let otherClient = try XCTUnwrap(vm.visibleClients.first(where: { !$0.remote }))
        await vm.toggleClientAccess(client: otherClient, enabled: true, systemInfo: nil)
        XCTAssertFalse(harness.hasRPCCall(module: "black_white_list", method: "set_single_mac"))
        XCTAssertEqual(toast.currentToast?.style, .error)

        // Parental Control cannot be enabled while NetNAT is active
        let netNatStatus = try JSONDecoder().decode(
            ClientsSystemStatusResponse.self,
            from: MT3600BEFixtures.data(#"{"system":{"netnat_enabled":true,"dpi_info":{"status":1}}}"#)
        )
        vm.systemStatus = netNatStatus
        let parentalOK = await vm.setParentalControlEnabled(true, systemInfo: nil)
        XCTAssertFalse(parentalOK)
        XCTAssertFalse(harness.hasRPCCall(module: "parental-control", method: "set_config"))

        // toggleAppContentProtection blocked when content_protection_enabled is false
        let appBlockOK = await vm.toggleAppContentProtection(applicationName: "youtube", currentlyBlocked: false)
        XCTAssertFalse(appBlockOK)
        XCTAssertFalse(harness.hasRPCCall(module: "dpi", method: "mod_app_content_protection"))
    }

    // MARK: - T5-15 [Low] BUG-REPRODUCING + COVERAGE: Amnezia H1 double-dash & WG Server IPv6 fd.../64 guard

    func test_T5_15_vpnAmneziaDoubleDashAndWGServerInvalidIPv6Prefix() async throws {
        // Double-dash malformed H1 range must be rejected
        XCTAssertNotNil(
            VPNValidation.validateAmnezia("H1 = 10--20"),
            "Malformed double-dash H1 range must be rejected"
        )

        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = VPNServerViewModel(rpcClient: client, toastManager: toast, timing: Self.fastServerTiming)
        defer { vm.stopWGServerPolling() }

        let validKey = "cGFzc3dvcmRwYXNzd29yZHBhc3N3b3JkcGFzc3dvcmQ="
        let badPublicV6 = await vm.saveWGServerConfig(
            addressV4: "10.1.0.1/24",
            addressV6: "2001:db8::1/64",
            port: 51820,
            privateKey: validKey,
            obfuscationEnabled: false,
            amnezia: "",
            supportsObfuscation: false
        )
        XCTAssertFalse(badPublicV6)

        let badPrefixV6 = await vm.saveWGServerConfig(
            addressV4: "10.1.0.1/24",
            addressV6: "fd00::1/48",
            port: 51820,
            privateKey: validKey,
            obfuscationEnabled: false,
            amnezia: "",
            supportsObfuscation: false
        )
        XCTAssertFalse(badPrefixV6)
        XCTAssertFalse(harness.hasRPCCall(module: "wg-server", method: "set_config"))
    }
}
