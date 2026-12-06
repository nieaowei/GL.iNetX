import Foundation
import XCTest
@testable import GL_iNetX

@MainActor
final class CodeReviewRemediationTests: XCTestCase {
    func testLuCINavigationPolicyBlocksDangerousSchemesAndCrossHost() {
        XCTAssertTrue(LuCINavigationPolicy.isAllowedWebScheme(URL(string: "https://192.168.8.1:8443/cgi-bin/luci/")!))
        XCTAssertTrue(LuCINavigationPolicy.isAllowedWebScheme(URL(string: "http://192.168.8.1:8080/cgi-bin/luci/")!))
        XCTAssertFalse(LuCINavigationPolicy.isAllowedWebScheme(URL(string: "file:///System/Applications/Calculator.app")!))
        XCTAssertFalse(LuCINavigationPolicy.isAllowedWebScheme(URL(string: "ssh://root@192.168.8.1")!))
        XCTAssertFalse(LuCINavigationPolicy.isAllowedWebScheme(URL(string: "smb://192.168.8.1/share")!))
        XCTAssertFalse(LuCINavigationPolicy.isAllowedWebScheme(URL(string: "javascript:alert(1)")!))

        XCTAssertTrue(LuCINavigationPolicy.matchesRouterHost(URL(string: "https://192.168.8.1:8443/cgi-bin/luci/")!, routerHost: "192.168.8.1"))
        XCTAssertFalse(LuCINavigationPolicy.matchesRouterHost(URL(string: "https://192.168.8.2:8443/cgi-bin/luci/")!, routerHost: "192.168.8.1"))
        XCTAssertFalse(LuCINavigationPolicy.matchesRouterHost(URL(string: "https://evil.example.com/")!, routerHost: "192.168.8.1"))
    }

    func testLANTrustDelegateBlocksCrossHostAndHTTPSDowngradeRedirects() async {
        let delegate = LANTrustDelegate(allowedHost: "192.168.8.1")
        let session = URLSession(configuration: .ephemeral)
        defer { session.invalidateAndCancel() }

        // 1. HTTPS -> HTTP downgrade on same host must be blocked
        var httpsOriginal = URLRequest(url: URL(string: "https://192.168.8.1/rpc")!)
        httpsOriginal.httpMethod = "POST"
        httpsOriginal.httpBody = Data("{}".utf8)
        let downgradeTask = session.dataTask(with: httpsOriginal)
        let downgradeResp = HTTPURLResponse(
            url: httpsOriginal.url!,
            statusCode: 302,
            httpVersion: nil,
            headerFields: ["Location": "http://192.168.8.1/rpc"]
        )!
        let downgradeTarget = URLRequest(url: URL(string: "http://192.168.8.1/rpc")!)
        let downgradeResult: URLRequest? = await withCheckedContinuation { cont in
            delegate.urlSession(session, task: downgradeTask, willPerformHTTPRedirection: downgradeResp, newRequest: downgradeTarget) { req in
                cont.resume(returning: req)
            }
        }
        XCTAssertNil(downgradeResult, "HTTPS -> HTTP redirect downgrade must be rejected")

        // 2. Cross-host redirect to another LAN IP must be blocked
        let crossHostResp = HTTPURLResponse(
            url: httpsOriginal.url!,
            statusCode: 302,
            httpVersion: nil,
            headerFields: ["Location": "https://192.168.8.99/rpc"]
        )!
        let crossHostTarget = URLRequest(url: URL(string: "https://192.168.8.99/rpc")!)
        let crossHostResult: URLRequest? = await withCheckedContinuation { cont in
            delegate.urlSession(session, task: downgradeTask, willPerformHTTPRedirection: crossHostResp, newRequest: crossHostTarget) { req in
                cont.resume(returning: req)
            }
        }
        XCTAssertNil(crossHostResult, "Cross-host redirect must be rejected")
    }

    func testRouterCredentialsRedactsPasswordRejectsUserinfoAndEncodesIPv6Zone() {
        let creds = RouterCredentials(host: "192.168.8.1", useHTTPS: true, username: "root", password: "SuperSecretPassword!")
        XCTAssertFalse(String(describing: creds).contains("SuperSecretPassword!"))
        XCTAssertFalse(String(reflecting: creds).contains("SuperSecretPassword!"))
        XCTAssertTrue(String(describing: creds).contains("[REDACTED]"))

        let injected = RouterCredentials(host: "192.168.8.1@evil.com", useHTTPS: false, username: "root", password: "pw")
        XCTAssertNil(injected.rpcURL, "Userinfo host injection must be rejected")

        let ipv6Zone = RouterCredentials(host: "fe80::1%en0", useHTTPS: false, username: "root", password: "pw")
        XCTAssertEqual(ipv6Zone.rpcURL?.absoluteString, "http://[fe80::1%25en0]/rpc")
    }

    func testUnixCryptParsesRoundsPrefixAndStopsSaltAtDollar() throws {
        let withRounds = try UnixCrypt.crypt(password: "goodpassword", alg: 5, salt: "rounds=1234$mysalt$ignored")
        XCTAssertTrue(withRounds.hasPrefix("$5$rounds=1234$mysalt$"))

        let md5WithDollar = try UnixCrypt.crypt(password: "goodpassword", alg: 1, salt: "12345678$extra")
        XCTAssertEqual(md5WithDollar, "$1$12345678$woJMgfydCqR3eJgafee8A0")
    }

    func testSafeNumericCastAndFlexibleIntAvoidDoubleIntMaxTrap() throws {
        // Double(Int.max) rounds up to 2^63 (9223372036854775808.0), which traps on raw Int(double).
        let overflowingDouble = Double(Int.max)
        XCTAssertNil(SafeNumericCast.int(from: overflowingDouble))
        XCTAssertNil(SafeNumericCast.int64(from: overflowingDouble))
        XCTAssertNil(SafeNumericCast.int(from: .nan))
        XCTAssertNil(SafeNumericCast.int(from: .infinity))
        XCTAssertEqual(SafeNumericCast.clampedNonNegativeInt(from: .infinity), 0)
        XCTAssertEqual(SafeNumericCast.clampedNonNegativeInt(from: -5.0), 0)

        let overflowJSON = Data("9223372036854775808.0".utf8)
        XCTAssertThrowsError(try JSONDecoder().decode(FlexibleInt.self, from: overflowJSON))
    }

    func testNetworkF210IsAgentModeUsesMode7NotAPMode4() throws {
        let client = RPCClient()
        let vm = NetworkF210ViewModel(rpcClient: client, toastManager: ToastManager())

        let apJSON = Data(#"{"system":{"mode":4}}"#.utf8)
        vm.systemStatus = try JSONDecoder().decode(NetworkSystemStatusResponse.self, from: apJSON)
        XCTAssertFalse(vm.isAgentMode, "Mode 4 is AP mode, not Mesh Agent")
        XCTAssertEqual(vm.systemStatus?.systemModeTitle, RouterMode.ap.displayTitle)

        let agentJSON = Data(#"{"system":{"mode":7}}"#.utf8)
        vm.systemStatus = try JSONDecoder().decode(NetworkSystemStatusResponse.self, from: agentJSON)
        XCTAssertTrue(vm.isAgentMode, "Mode 7 must be recognized as Mesh Agent")
        XCTAssertEqual(vm.systemStatus?.systemModeTitle, RouterMode.agent.displayTitle)
    }

    func testCancellationErrorDetectionHandlesChineseLocale() {
        XCTAssertTrue(CancellationError().isCancellationError)
        XCTAssertTrue(URLError(.cancelled).isCancellationError)
        XCTAssertTrue(RPCError.networkError("已取消").isCancellationError)
        XCTAssertTrue(RPCError.networkError("cancelled").isCancellationError)
        XCTAssertFalse(RPCError.networkError("The Internet connection appears to be offline.").isCancellationError)
    }

    func testPollingViewModelsDeallocateWithoutStrongRetainCycle() {
        let client = RPCClient()
        let toast = ToastManager()

        weak var weakF29: NetworkF29ViewModel?
        weak var weakClients: ClientsViewModel?

        do {
            let f29 = NetworkF29ViewModel(rpcClient: client, toastManager: toast)
            f29.startDNSPolling()
            weakF29 = f29

            let clients = ClientsViewModel(rpcClient: client, toastManager: toast, pollInterval: .seconds(60))
            clients.startClientsPolling(systemInfo: nil)
            weakClients = clients
        }

        XCTAssertNil(weakF29, "NetworkF29ViewModel must not leak via polling Task retain cycle")
        XCTAssertNil(weakClients, "ClientsViewModel must not leak via polling Task retain cycle")
    }

    func testRouterCertificatePinStoreTOFULifecycle() {
        let store = RouterCertificatePinStore(persistToDefaults: false)
        let fpRPC = String(repeating: "aa", count: 32)
        let fpLuCI = String(repeating: "bb", count: 32)
        let fpNew = String(repeating: "cc", count: 32)

        // RPC on :443 and LuCI on :8443 on the same router IP have distinct certs and must not collide.
        XCTAssertEqual(
            store.evaluate(host: "192.168.8.1", port: 443, fingerprint: fpRPC),
            .trustedFirstUse(host: "192.168.8.1", fingerprint: fpRPC)
        )
        XCTAssertEqual(
            store.evaluate(host: "192.168.8.1", port: 8443, fingerprint: fpLuCI),
            .trustedFirstUse(host: "192.168.8.1", fingerprint: fpLuCI)
        )
        XCTAssertEqual(
            store.evaluate(host: "192.168.8.1", port: 443, fingerprint: fpRPC.uppercased()),
            .matched(host: "192.168.8.1", fingerprint: fpRPC)
        )
        XCTAssertEqual(
            store.evaluate(host: "192.168.8.1", port: 8443, fingerprint: fpLuCI),
            .matched(host: "192.168.8.1", fingerprint: fpLuCI)
        )
        XCTAssertEqual(
            store.evaluate(host: "192.168.8.1", port: 8443, fingerprint: fpNew),
            .mismatch(host: "192.168.8.1", expected: fpLuCI, actual: fpNew)
        )

        store.trustFingerprint(fpNew, forHost: "192.168.8.1", port: 8443)
        XCTAssertEqual(
            store.evaluate(host: "192.168.8.1", port: 8443, fingerprint: fpNew),
            .matched(host: "192.168.8.1", fingerprint: fpNew)
        )
        // Updating :8443 must not disturb :443 pin.
        XCTAssertEqual(
            store.evaluate(host: "192.168.8.1", port: 443, fingerprint: fpRPC),
            .matched(host: "192.168.8.1", fingerprint: fpRPC)
        )

        store.clearFingerprint(forHost: "192.168.8.1", port: 8443)
        XCTAssertNil(store.fingerprint(forHost: "192.168.8.1", port: 8443))
        XCTAssertEqual(store.fingerprint(forHost: "192.168.8.1", port: 443), fpRPC)
    }

    func testSDK4PluginHelpersStripsDashboardSecretAndFiltersLogs() {
        let rawURL = URL(string: "http://192.168.8.1:9090/ui/?hostname=192.168.8.1&secret=my-super-secret&port=9090")!
        let (sanitized, secret) = SDK4PluginHelpers.extractSecretFromDashboardURL(rawURL)
        XCTAssertEqual(secret, "my-super-secret")
        XCTAssertFalse(sanitized.absoluteString.contains("my-super-secret"))
        XCTAssertTrue(sanitized.absoluteString.contains("hostname=192.168.8.1"))
        XCTAssertTrue(sanitized.absoluteString.contains("port=9090"))

        let cleanURL = URL(string: "http://192.168.8.1:9090/ui/")!
        let (unchanged, noSecret) = SDK4PluginHelpers.extractSecretFromDashboardURL(cleanURL)
        XCTAssertEqual(unchanged, cleanURL)
        XCTAssertNil(noSecret)

        let sampleLog = """
        [INFO] daemon started
        [WARN] upstream timeout on eth0
        [ERROR] failed to bind port 5353
        """
        XCTAssertEqual(
            SDK4PluginHelpers.filterLogText(sampleLog, query: "", errorsOnly: true),
            "[WARN] upstream timeout on eth0\n[ERROR] failed to bind port 5353"
        )
        XCTAssertEqual(
            SDK4PluginHelpers.filterLogText(sampleLog, query: "5353", errorsOnly: true),
            "[ERROR] failed to bind port 5353"
        )
    }

    func testInternetViewModelSaveCableConfigRejectsInvalidStaticIPBeforeRPC() async {
        let client = RPCClient()
        let toast = ToastManager()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)

        vm.cableProtocol = .staticIP
        vm.staticIPv4 = "999.999.1.1"
        vm.staticNetmask = "255.255.255.0"
        vm.staticGateway = "192.168.1.1"

        await vm.saveCableConfig()
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(toast.currentToast?.message.contains("IPv4") == true)
        XCTAssertFalse(vm.isSavingCable)
    }

    func testVPNViewModelSaveWGPeerRejectsMalformedCIDRBeforeRPC() async {
        let client = RPCClient()
        let toast = ToastManager()
        let vm = VPNViewModel(rpcClient: client, toastManager: toast)
        let validKey = "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="

        let badAddressResult = await vm.saveWGPeer(
            groupID: 1,
            peerID: nil,
            name: "test-peer",
            addressV4: "10.0.0.2/99",
            addressV6: "",
            privateKey: validKey,
            listenPort: nil,
            dns: "1.1.1.1",
            mtu: 1420,
            allowedIPs: "0.0.0.0/0",
            endPoint: "vpn.example.com:51820",
            persistentKeepalive: 25,
            publicKey: validKey,
            presharedKeyEnable: false,
            presharedKey: "",
            amnezia: "",
            includeAmnezia: false
        )
        XCTAssertFalse(badAddressResult)
        XCTAssertEqual(toast.currentToast?.style, .error)

        let badAllowedIPsResult = await vm.saveWGPeer(
            groupID: 1,
            peerID: nil,
            name: "test-peer",
            addressV4: "10.0.0.2/24",
            addressV6: "",
            privateKey: validKey,
            listenPort: nil,
            dns: "1.1.1.1",
            mtu: 1420,
            allowedIPs: "not-a-cidr",
            endPoint: "vpn.example.com:51820",
            persistentKeepalive: 25,
            publicKey: validKey,
            presharedKeyEnable: false,
            presharedKey: "",
            amnezia: "",
            includeAmnezia: false
        )
        XCTAssertFalse(badAllowedIPsResult)
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    func testRouterAppViewModelUnsavedChangesNavigationGuard() {
        let vm = RouterAppViewModel(
            rpcClient: RPCClient(),
            keychain: KeychainStore(backend: InMemoryKeychainBackend()),
            toastManager: ToastManager()
        )
        vm.selectedDestination = .dns

        // Clean state navigates immediately
        vm.requestNavigation(to: .clients)
        XCTAssertEqual(vm.selectedDestination, .clients)
        XCTAssertNil(vm.pendingNavigationDestination)

        // Dirty state defers navigation until confirmed
        vm.setUnsavedChanges(true, forPage: "客户端")
        vm.requestNavigation(to: .dns)
        XCTAssertEqual(vm.selectedDestination, .clients)
        XCTAssertEqual(vm.pendingNavigationDestination, .dns)

        // Canceling keeps current page and dirty state
        vm.cancelPendingNavigation()
        XCTAssertNil(vm.pendingNavigationDestination)
        XCTAssertEqual(vm.unsavedChangesPageTitle, "客户端")

        // Confirming discards dirty state and completes navigation
        vm.requestNavigation(to: .dns)
        vm.confirmDiscardUnsavedChangesAndNavigate()
        XCTAssertEqual(vm.selectedDestination, .dns)
        XCTAssertNil(vm.pendingNavigationDestination)
        XCTAssertNil(vm.unsavedChangesPageTitle)
    }

    func testRPCClientRejectsMD5LoginHashDowngrade() async {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.challengeHashMethod = "md5"
        let (client, _) = harness.makeClient()
        let creds = RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword")

        do {
            _ = try await client.login(credentials: creds)
            XCTFail("Expected login to reject MD5 hash-method downgrade")
        } catch let error as RPCError {
            if case let .rpcError(_, message) = error {
                XCTAssertTrue(message.contains("md5"))
            } else {
                XCTFail("Unexpected RPCError: \(error)")
            }
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    @MainActor
    func testDefaultHTTPSAndExplicitSchemeNormalizationConsistency() {
        XCTAssertTrue(RouterCredentials().useHTTPS)

        let vm = RouterAppViewModel(
            rpcClient: RPCClient(),
            keychain: KeychainStore(backend: InMemoryKeychainBackend()),
            toastManager: ToastManager()
        )
        XCTAssertTrue(vm.useHTTPS)

        vm.host = "http://192.168.8.1:8080"
        vm.normalizeHostSchemeIfNeeded()
        XCTAssertEqual(vm.host, "192.168.8.1:8080")
        XCTAssertFalse(vm.useHTTPS)

        vm.host = "https://192.168.8.1"
        vm.normalizeHostSchemeIfNeeded()
        XCTAssertEqual(vm.host, "192.168.8.1")
        XCTAssertTrue(vm.useHTTPS)

        // Even if a conflicting scheme is passed directly to RouterCredentials, useHTTPS is authoritative.
        XCTAssertEqual(
            RouterCredentials(host: "http://192.168.8.1", useHTTPS: true).rpcURL?.absoluteString,
            "https://192.168.8.1/rpc"
        )
        XCTAssertEqual(
            RouterCredentials(host: "https://192.168.8.1", useHTTPS: false).rpcURL?.absoluteString,
            "http://192.168.8.1/rpc"
        )
    }

    @MainActor
    func testRequestNavigationGuardsUnsavedChangesForMenuAndFooterTargets() {
        let vm = RouterAppViewModel(
            rpcClient: RPCClient(),
            keychain: KeychainStore(backend: InMemoryKeychainBackend()),
            toastManager: ToastManager()
        )
        vm.selectedDestination = .dns
        vm.setUnsavedChanges(true, forPage: "DNS")

        vm.requestNavigation(to: .overview)
        XCTAssertEqual(vm.selectedDestination, .dns)
        XCTAssertEqual(vm.pendingNavigationDestination, .overview)

        vm.cancelPendingNavigation()
        XCTAssertNil(vm.pendingNavigationDestination)

        vm.requestNavigation(to: .connectionSettings)
        XCTAssertEqual(vm.selectedDestination, .dns)
        XCTAssertEqual(vm.pendingNavigationDestination, .connectionSettings)

        vm.confirmDiscardUnsavedChangesAndNavigate()
        XCTAssertEqual(vm.selectedDestination, .connectionSettings)
        XCTAssertNil(vm.unsavedChangesPageTitle)
    }

    func testEnglishLocalizationCatalogCoversCoreNavigationAndInfoPlist() throws {
        let enBundlePath = try XCTUnwrap(Bundle.main.path(forResource: "en", ofType: "lproj"))
        let enBundle = try XCTUnwrap(Bundle(path: enBundlePath))

        let coreChineseKeys = [
            "系统概览", "客户端与统计", "联网与无线", "局域网与流量",
            "安全与管控", "VPN 与远程访问", "扩展", "应用程序",
            "未连接", "正在连接...", "已连接", "运行中", "已停用",
            "未连接 · 点击配置", "正在保存...", "当前使用明文 HTTP 连接"
        ]
        for key in coreChineseKeys {
            let translated = enBundle.localizedString(forKey: key, value: "__MISSING__", table: nil)
            XCTAssertNotEqual(translated, "__MISSING__", "Missing English translation for key: \(key)")
            XCTAssertNotEqual(translated, key, "English translation fell back to Chinese for key: \(key)")
        }

        let infoPlistDesc = enBundle.localizedString(
            forKey: "NSLocalNetworkUsageDescription",
            value: "__MISSING__",
            table: "InfoPlist"
        )
        XCTAssertNotEqual(infoPlistDesc, "__MISSING__")
        XCTAssertTrue(infoPlistDesc.contains("local network"))
    }
}
