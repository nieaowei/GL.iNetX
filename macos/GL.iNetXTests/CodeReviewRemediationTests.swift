import AppKit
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
        vm.forceNavigate(to: .dns)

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
        vm.forceNavigate(to: .dns)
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
        let zhBundlePath = try XCTUnwrap(Bundle.main.path(forResource: "zh-Hans", ofType: "lproj"))
        let zhBundle = try XCTUnwrap(Bundle(path: zhBundlePath))

        let coreSemanticKeys = [
            "common.system_overview", "nav.clients_statistics", "nav.access_wireless", "nav.local_network_traffic",
            "nav.firewall_control", "nav.vpn_remote_access", "nav.extensions", "nav.system_operations",
            "common.operating_mode", "common.ethernet_ports", "nav.lan_subnets", "nav.lan_multicast",
            "nav.dns_ad_blocking", "common.dns_settings", "common.nat_upnp", "common.policies_connections",
            "nav.security_access", "nav.time_schedules", "nav.diagnostics_logs", "common.app_traffic_statistics",
            "common.disconnected", "common.connecting_ellipsis", "common.connected", "common.running", "common.stopped",
            "app.disconnected_click_to_configure", "common.saving", "connection.currently_using_plaintext_http_connection",
            "app.discard_close", "app.discard_quit", "app.saved_connection_uses_plaintext_http", "app.upgrade_to_https"
        ]
        for key in coreSemanticKeys {
            let enValue = enBundle.localizedString(forKey: key, value: "__MISSING__", table: nil)
            XCTAssertNotEqual(enValue, "__MISSING__", "Missing English translation for semantic key: \(key)")
            XCTAssertNotEqual(enValue, key, "English translation fell back to raw semantic key: \(key)")
            XCTAssertFalse(enValue.isEmpty, "Empty English translation for semantic key: \(key)")

            let zhValue = zhBundle.localizedString(forKey: key, value: "__MISSING__", table: nil)
            XCTAssertNotEqual(zhValue, "__MISSING__", "Missing zh-Hans translation for semantic key: \(key)")
            XCTAssertNotEqual(zhValue, key, "zh-Hans translation fell back to raw semantic key: \(key)")
            XCTAssertFalse(zhValue.isEmpty, "Empty zh-Hans translation for semantic key: \(key)")
        }

        let enInfoPlistDesc = enBundle.localizedString(
            forKey: "NSLocalNetworkUsageDescription",
            value: "__MISSING__",
            table: "InfoPlist"
        )
        XCTAssertNotEqual(enInfoPlistDesc, "__MISSING__")
        XCTAssertTrue(enInfoPlistDesc.contains("local network"))

        let zhInfoPlistDesc = zhBundle.localizedString(
            forKey: "NSLocalNetworkUsageDescription",
            value: "__MISSING__",
            table: "InfoPlist"
        )
        XCTAssertNotEqual(zhInfoPlistDesc, "__MISSING__")
        XCTAssertTrue(zhInfoPlistDesc.contains("本地网络"))
    }

    func testSemanticLocalizationCatalogIntegrityAcrossEnglishAndChineseBundles() throws {
        let enURL = try XCTUnwrap(Bundle.main.url(forResource: "Localizable", withExtension: "strings", subdirectory: nil, localization: "en"))
        let zhURL = try XCTUnwrap(Bundle.main.url(forResource: "Localizable", withExtension: "strings", subdirectory: nil, localization: "zh-Hans"))

        let enDict = try XCTUnwrap(NSDictionary(contentsOf: enURL) as? [String: String])
        let zhDict = try XCTUnwrap(NSDictionary(contentsOf: zhURL) as? [String: String])

        XCTAssertGreaterThan(enDict.count, 3500)
        XCTAssertEqual(Set(enDict.keys), Set(zhDict.keys), "en and zh-Hans compiled Localizable.strings must have identical key sets")

        let keyPattern = try NSRegularExpression(pattern: #"^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$"#)
        let placeholderPattern = try NSRegularExpression(pattern: #"%(?:\d+\$)?@"#)

        for (key, enValue) in enDict {
            let keyRange = NSRange(key.startIndex..<key.endIndex, in: key)
            XCTAssertNotNil(
                keyPattern.firstMatch(in: key, range: keyRange),
                "Key must follow lowercase dot-separated semantic format: \(key)"
            )
            XCTAssertFalse(enValue.isEmpty, "Empty en value for key: \(key)")
            XCTAssertNotEqual(enValue, key, "en value equals raw key: \(key)")

            let zhValue = try XCTUnwrap(zhDict[key], "Missing zh-Hans value for key: \(key)")
            XCTAssertFalse(zhValue.isEmpty, "Empty zh-Hans value for key: \(key)")
            XCTAssertNotEqual(zhValue, key, "zh-Hans value equals raw key: \(key)")

            let enPlaceholders = placeholderPattern.numberOfMatches(in: enValue, range: NSRange(enValue.startIndex..<enValue.endIndex, in: enValue))
            let zhPlaceholders = placeholderPattern.numberOfMatches(in: zhValue, range: NSRange(zhValue.startIndex..<zhValue.endIndex, in: zhValue))
            XCTAssertEqual(enPlaceholders, zhPlaceholders, "Placeholder count mismatch for key \(key): en=\(enValue) vs zh=\(zhValue)")
        }
    }

    func testStreamingFileUploadPreservesFullBodyAcross301And302HTTPRedirects() async throws {
        let payload = Data((0..<65_536).map { UInt8($0 & 0xFF) })
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("fw-redirect-test-\(UUID().uuidString).img")
        try payload.write(to: tempURL)
        defer { try? FileManager.default.removeItem(at: tempURL) }

        for statusCode in [301, 302] {
            let harness = MockRouterHarness()
            defer { harness.cleanup() }
            harness.simulateUploadRedirect = (statusCode: statusCode, location: nil)

            let (client, _) = harness.makeClient(useLANTrustDelegate: true)
            _ = try await client.login(
                credentials: RouterCredentials(
                    host: "192.168.8.1",
                    useHTTPS: false,
                    username: "root",
                    password: "goodpassword"
                )
            )

            try await client.upload(toRemotePath: "/tmp/firmware.img", fileURL: tempURL)

            let received = try XCTUnwrap(
                harness.uploadedFiles["/tmp/firmware.img"],
                "Expected full file body after HTTP \(statusCode) redirect"
            )
            XCTAssertEqual(received.count, payload.count, "Redirected upload must not drop body to 0 bytes (HTTP \(statusCode))")
            XCTAssertEqual(received, payload)
            XCTAssertTrue(harness.recordedHTTPRequests.contains { $0.scheme == "http" && $0.path == "/upload" })
            XCTAssertTrue(harness.recordedHTTPRequests.contains { $0.scheme == "https" && $0.path == "/upload" && $0.method == "POST" })
        }
    }

    func testStreamingFileUploadUpgradesProactivelyAfterHTTPSRPCRedirect() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.simulateHTTPToHTTPSRedirect = true
        harness.simulateUploadRedirect = (statusCode: 302, location: nil)

        let (client, _) = harness.makeClient(useLANTrustDelegate: true)
        _ = try await client.login(
            credentials: RouterCredentials(
                host: "192.168.8.1",
                useHTTPS: false,
                username: "root",
                password: "goodpassword"
            )
        )

        let payload = Data("proactive-https-firmware-payload".utf8)
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("fw-proactive-\(UUID().uuidString).img")
        try payload.write(to: tempURL)
        defer { try? FileManager.default.removeItem(at: tempURL) }

        try await client.upload(toRemotePath: "/tmp/firmware.img", fileURL: tempURL)

        XCTAssertEqual(harness.uploadedFiles["/tmp/firmware.img"], payload)
        XCTAssertFalse(
            harness.recordedHTTPRequests.contains { $0.scheme == "http" && $0.path == "/upload" },
            "After RPC already observed HTTP->HTTPS upgrade, /upload should go directly over HTTPS"
        )
        XCTAssertTrue(harness.recordedHTTPRequests.contains { $0.scheme == "https" && $0.path == "/upload" })
    }

    func testStreamingFileUploadBlocksCrossHostAndHTTPSDowngradeRedirects() async throws {
        let payload = Data("secret-firmware-bytes".utf8)
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("fw-unsafe-redirect-\(UUID().uuidString).img")
        try payload.write(to: tempURL)
        defer { try? FileManager.default.removeItem(at: tempURL) }

        // 1. Cross-host redirect must be rejected
        do {
            let harness = MockRouterHarness()
            defer { harness.cleanup() }
            harness.simulateUploadRedirect = (statusCode: 302, location: "https://192.168.8.99/upload")
            let (client, _) = harness.makeClient(useLANTrustDelegate: true)
            _ = try await client.login(
                credentials: RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword")
            )

            do {
                try await client.upload(toRemotePath: "/tmp/firmware.img", fileURL: tempURL)
                XCTFail("Cross-host upload redirect must fail")
            } catch let error as RPCError {
                XCTAssertEqual(error, .httpError(statusCode: 302))
            }
            XCTAssertNil(harness.uploadedFiles["/tmp/firmware.img"])
        }

        // 2. HTTPS -> HTTP downgrade redirect must be rejected
        do {
            let harness = MockRouterHarness()
            defer { harness.cleanup() }
            harness.simulateUploadRedirect = (statusCode: 302, location: "http://192.168.8.1/upload")
            let (client, _) = harness.makeClient(useLANTrustDelegate: true)
            _ = try await client.login(
                credentials: RouterCredentials(host: "192.168.8.1", useHTTPS: true, username: "root", password: "goodpassword")
            )

            do {
                try await client.upload(toRemotePath: "/tmp/firmware.img", fileURL: tempURL)
                XCTFail("HTTPS -> HTTP upload downgrade redirect must fail")
            } catch let error as RPCError {
                XCTAssertEqual(error, .httpError(statusCode: 302))
            }
            XCTAssertNil(harness.uploadedFiles["/tmp/firmware.img"])
        }
    }

    func testAppLifecycleAndWindowCloseGuardsUnsavedChanges() {
        let vm = RouterAppViewModel(
            rpcClient: RPCClient(),
            keychain: KeychainStore(backend: InMemoryKeychainBackend()),
            toastManager: ToastManager()
        )
        let lifecycle = AppLifecycleDelegate()
        lifecycle.viewModel = vm

        let dummyWindow = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 320, height: 240),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        let closeGuard = WindowCloseGuardDelegate(
            originalDelegate: nil,
            shouldAllowClose: { lifecycle.shouldAllowWindowClose() }
        )

        // Clean state allows both window close and app quit without prompting.
        var promptCalls: [(String, UnsavedChangesPromptAction)] = []
        lifecycle.confirmDiscardHandler = { page, action in
            promptCalls.append((page, action))
            return false
        }
        XCTAssertTrue(closeGuard.windowShouldClose(dummyWindow))
        XCTAssertEqual(lifecycle.applicationShouldTerminate(NSApplication.shared), .terminateNow)
        XCTAssertTrue(promptCalls.isEmpty)

        // Dirty state blocks close and quit when user cancels, preserving unsaved marker.
        vm.setUnsavedChanges(true, forPage: "QoS")
        XCTAssertFalse(closeGuard.windowShouldClose(dummyWindow))
        XCTAssertEqual(vm.unsavedChangesPageTitle, "QoS")
        XCTAssertEqual(lifecycle.applicationShouldTerminate(NSApplication.shared), .terminateCancel)
        XCTAssertEqual(vm.unsavedChangesPageTitle, "QoS")
        XCTAssertEqual(promptCalls.count, 2)
        XCTAssertEqual(promptCalls[0].1, .closeWindow)
        XCTAssertEqual(promptCalls[1].1, .quitApplication)

        // Confirming discard clears unsaved marker and allows close/quit.
        lifecycle.confirmDiscardHandler = { _, _ in true }
        XCTAssertTrue(closeGuard.windowShouldClose(dummyWindow))
        XCTAssertNil(vm.unsavedChangesPageTitle)

        vm.setUnsavedChanges(true, forPage: "DNS")
        XCTAssertEqual(lifecycle.applicationShouldTerminate(NSApplication.shared), .terminateNow)
        XCTAssertNil(vm.unsavedChangesPageTitle)
    }

    func testSavedHTTPBootstrapRequiresConfirmationAndCanUpgradeToHTTPS() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (client, _) = harness.makeClient()
        let savedCreds = RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword")
        let credStore = MockCredentialsStore(initial: savedCreds)
        let appVM = RouterAppViewModel(rpcClient: client, keychain: credStore, toastManager: ToastManager())

        await appVM.bootstrapIfNeeded()

        XCTAssertTrue(appVM.pendingInsecureAutoConnect)
        XCTAssertEqual(appVM.selectedDestination, .connectionSettings)
        XCTAssertFalse(appVM.connectionState.isConnected)
        XCTAssertEqual(harness.loginCount, 0)

        await appVM.upgradeSavedHTTPToHTTPSAndConnect()

        XCTAssertFalse(appVM.pendingInsecureAutoConnect)
        XCTAssertTrue(appVM.useHTTPS)
        XCTAssertTrue(appVM.connectionState.isConnected)
        XCTAssertFalse(appVM.isUsingInsecureHTTPConnection)
        XCTAssertEqual(appVM.selectedDestination, .overview)
        XCTAssertEqual(try credStore.load()?.useHTTPS, true)
        XCTAssertTrue(harness.recordedHTTPRequests.contains { $0.scheme == "https" && $0.path == "/rpc" })
    }

    func testDynamicEnumAndAdGuardLocalizationKeysResolveInEnglishBundle() throws {
        let dynamicTitles: [String] = [
            ClientSortField.onlineTime.title,
            ClientSortOrder.ascending.title,
            SystemLogLevel.all.title,
            SystemLogLevel.info.title,
            SystemLogLevel.error.title,
            NetworkQoSActiveMode.device.title,
            NetworkQoSAppCategory.meeting.title,
            NetworkIPv6LANMode.native.title,
            NetworkDNSManualType.manual.title,
            NetworkEthernetMACMode.default.title,
            NetworkEthernetLANVLANMode.standard.title,
            NetworkWANAccessMode.unrestricted.title,
            AccessControlMode.black.title,
            ParentalScheduleMode.everyday.title,
            VPNPolicyFromType.default.title,
            VPNPolicyToType.default.title,
            MeshMode.controller.title,
            NetworkModeOption.router.title,
            NetworkModeOption.router.description,
            CableProtocol.staticIP.title,
            MultiWANMode.failover.title,
            MultiWANTrackMode.normal.title,
            WiFiTimerFunc.turnOnOff.label,
            WifiValidation.htmodeTitle("auto"),
            ClientsValidation.formatSpeedLimitKBps(0),
            L10n.Apps.webdavPortBlockedBrowsersDefault(51820)
        ]

        let semanticKeyPattern = try NSRegularExpression(pattern: #"^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$"#)
        for resolved in dynamicTitles {
            XCTAssertFalse(resolved.isEmpty, "Dynamic localized title must not be empty")
            let range = NSRange(resolved.startIndex..<resolved.endIndex, in: resolved)
            XCTAssertNil(
                semanticKeyPattern.firstMatch(in: resolved, range: range),
                "Dynamic title leaked raw semantic key: \(resolved)"
            )
        }

        // Verify numeric arguments passed through L10n do not receive locale grouping separators (e.g. port 51820 != 51,820).
        let webdavPortMsg = L10n.Apps.webdavPortBlockedBrowsersDefault(51820)
        XCTAssertTrue(webdavPortMsg.contains("51820"), "Expected ungrouped port number in: \(webdavPortMsg)")
        XCTAssertFalse(webdavPortMsg.contains("51,820"), "Unexpected thousand separator in port number: \(webdavPortMsg)")
    }

    func testLuCINavigationPolicyDetectsLoginRequiredResponses() throws {
        let luciURL = URL(string: "https://192.168.8.1:8443/cgi-bin/luci/admin/network/network")!
        let foreignURL = URL(string: "https://evil.example.com/cgi-bin/luci/")!

        let header403 = try XCTUnwrap(HTTPURLResponse(
            url: luciURL,
            statusCode: 403,
            httpVersion: nil,
            headerFields: ["X-LuCI-Login-Required": "yes", "Content-Type": "text/html; charset=UTF-8"]
        ))
        XCTAssertTrue(LuCINavigationPolicy.isLoginRequiredResponse(header403, routerHost: "192.168.8.1"))

        let fallback403 = try XCTUnwrap(HTTPURLResponse(
            url: luciURL,
            statusCode: 403,
            httpVersion: nil,
            headerFields: ["Content-Type": "text/html; charset=UTF-8"]
        ))
        XCTAssertTrue(LuCINavigationPolicy.isLoginRequiredResponse(fallback403, routerHost: "192.168.8.1"))

        let ok200 = try XCTUnwrap(HTTPURLResponse(
            url: luciURL,
            statusCode: 200,
            httpVersion: nil,
            headerFields: ["Content-Type": "text/html; charset=UTF-8"]
        ))
        XCTAssertFalse(LuCINavigationPolicy.isLoginRequiredResponse(ok200, routerHost: "192.168.8.1"))

        let foreign403 = try XCTUnwrap(HTTPURLResponse(
            url: foreignURL,
            statusCode: 403,
            httpVersion: nil,
            headerFields: ["X-LuCI-Login-Required": "yes", "Content-Type": "text/html"]
        ))
        XCTAssertFalse(LuCINavigationPolicy.isLoginRequiredResponse(foreign403, routerHost: "192.168.8.1"))
    }

    func testLuCIURLBuilderMakeAuthenticatedRequestAttachesMatchingCookiesOnly() throws {
        let secureCookie = try XCTUnwrap(HTTPCookie(properties: [
            .domain: "192.168.8.1",
            .path: "/cgi-bin/luci/",
            .name: "sysauth_https",
            .value: "fresh-token-123",
            .secure: "TRUE"
        ]))
        let foreignCookie = try XCTUnwrap(HTTPCookie(properties: [
            .domain: "192.168.8.99",
            .path: "/cgi-bin/luci/",
            .name: "sysauth_https",
            .value: "wrong-host-token",
            .secure: "TRUE"
        ]))
        let wrongPathCookie = try XCTUnwrap(HTTPCookie(properties: [
            .domain: "192.168.8.1",
            .path: "/other/",
            .name: "sysauth_https",
            .value: "wrong-path-token",
            .secure: "TRUE"
        ]))

        let httpsTarget = URL(string: "https://192.168.8.1:8443/cgi-bin/luci/admin/network")!
        let httpsReq = LuCIURLBuilder.makeAuthenticatedRequest(
            url: httpsTarget,
            cookies: [secureCookie, foreignCookie, wrongPathCookie]
        )
        XCTAssertEqual(httpsReq.value(forHTTPHeaderField: "Cookie"), "sysauth_https=fresh-token-123")

        // Secure cookie must not be attached to plaintext HTTP target
        let httpTarget = URL(string: "http://192.168.8.1:8080/cgi-bin/luci/")!
        let httpReq = LuCIURLBuilder.makeAuthenticatedRequest(
            url: httpTarget,
            cookies: [secureCookie]
        )
        XCTAssertNil(httpReq.value(forHTTPHeaderField: "Cookie"))
    }

    func testLuCIPortalViewModelReauthenticatesOnSessionExpiryStalenessAndStoreReset() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.luciStatus = 2
        let client = try await harness.makeAuthenticatedClient(useHTTPS: true)

        let portalVM = LuCIPortalViewModel(
            rpcClient: client,
            toastManager: ToastManager(),
            timing: LuCIPortalViewModel.TimingConfiguration(
                pollInterval: .milliseconds(50),
                initialInstallPollDelay: .milliseconds(10),
                sessionRefreshInterval: 600
            )
        )

        func luciLoginCount() -> Int {
            harness.recordedHTTPRequests.filter { $0.method == "POST" && $0.path.hasPrefix("/cgi-bin/luci") }.count
        }

        // 1. Initial load authenticates once
        await portalVM.loadStatusAndPortal()
        XCTAssertEqual(portalVM.status, .installed)
        XCTAssertEqual(luciLoginCount(), 1)
        let firstToken = portalVM.reloadToken

        // 2. Immediate reload while fresh reuses session (no redundant login)
        await portalVM.loadStatusAndPortal()
        XCTAssertEqual(luciLoginCount(), 1)

        // 3. Session expiry on a deep subpath silently re-authenticates and preserves subpath
        let expiredSubpathURL = URL(string: "https://192.168.8.1:8443/cgi-bin/luci/admin/network/network")!
        await portalVM.handleSessionExpired(for: expiredSubpathURL)
        XCTAssertEqual(luciLoginCount(), 2)
        XCTAssertNotEqual(portalVM.reloadToken, firstToken)
        XCTAssertEqual(portalVM.currentSubpath, "admin/network/network")
        XCTAssertTrue(portalVM.targetURL?.absoluteString.hasSuffix("/cgi-bin/luci/admin/network/network") == true)

        // 4. External WebDataStore reset triggers re-authentication on next load
        LuCISharedWebDataStore.reset()
        await portalVM.loadStatusAndPortal()
        XCTAssertEqual(luciLoginCount(), 3)

        // 5. Stale session (refresh interval elapsed) proactively refreshes cookies
        let staleVM = LuCIPortalViewModel(
            rpcClient: client,
            toastManager: ToastManager(),
            timing: LuCIPortalViewModel.TimingConfiguration(
                pollInterval: .milliseconds(50),
                initialInstallPollDelay: .milliseconds(10),
                sessionRefreshInterval: 0
            )
        )
        await staleVM.loadStatusAndPortal()
        let countBeforeStaleReload = luciLoginCount()
        await staleVM.loadStatusAndPortal()
        XCTAssertEqual(luciLoginCount(), countBeforeStaleReload + 1)
    }

    func testLuCIPollingDoesNotBusyLoopDuringInstallAndAuthenticatesOnCompletion() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.luciStatus = 1 // installing
        let client = try await harness.makeAuthenticatedClient(useHTTPS: true)

        let portalVM = LuCIPortalViewModel(
            rpcClient: client,
            toastManager: ToastManager(),
            timing: LuCIPortalViewModel.TimingConfiguration(
                pollInterval: .milliseconds(80),
                initialInstallPollDelay: .milliseconds(120),
                sessionRefreshInterval: 600
            )
        )
        defer { portalVM.stopPolling() }
        portalVM.activate()

        func luciStatusCallCount() -> Int {
            harness.recordedRPCCalls.filter { $0.routeKey == "luci.get_status" }.count
        }
        func luciLoginCount() -> Int {
            harness.recordedHTTPRequests.filter { $0.method == "POST" && $0.path.hasPrefix("/cgi-bin/luci") }.count
        }

        let started = await portalVM.installLuCI()
        XCTAssertTrue(started)
        XCTAssertEqual(portalVM.status, .installing)

        // During initialInstallPollDelay (120ms), no luci.get_status poll should have fired yet.
        try await Task.sleep(for: .milliseconds(50))
        XCTAssertEqual(luciStatusCallCount(), 0, "Initial install poll delay must be respected")

        // After ~250ms total, polling should have fired only a couple of times (definitely not a 0ms busy loop).
        try await Task.sleep(for: .milliseconds(200))
        let pollsDuringInstall = luciStatusCallCount()
        XCTAssertGreaterThanOrEqual(pollsDuringInstall, 1)
        XCTAssertLessThanOrEqual(pollsDuringInstall, 5, "Busy-loop detected: \(pollsDuringInstall) luci.get_status calls in 250ms")

        // Transition to installed and verify polling finishes AND authenticates without self-cancelling.
        harness.luciStatus = 2
        for _ in 0..<25 {
            if portalVM.status == .installed && portalVM.targetURL != nil {
                break
            }
            try await Task.sleep(for: .milliseconds(30))
        }
        XCTAssertEqual(portalVM.status, .installed)
        XCTAssertNotNil(portalVM.targetURL, "Authentication must complete when transitioning installing -> installed during poll")
        XCTAssertEqual(luciLoginCount(), 1)
    }

    func testLuCIStatusResponseThrowsOnMissingOrInvalidStatus() throws {
        XCTAssertThrowsError(try JSONDecoder().decode(LuCIStatusResponse.self, from: Data("{}".utf8)))
        XCTAssertThrowsError(try JSONDecoder().decode(LuCIStatusResponse.self, from: Data(#"{"status":"invalid"}"#.utf8)))
        XCTAssertThrowsError(try JSONDecoder().decode(LuCIStatusResponse.self, from: Data(#"{"status":null}"#.utf8)))

        let intDecoded = try JSONDecoder().decode(LuCIStatusResponse.self, from: Data(#"{"status":2}"#.utf8))
        XCTAssertEqual(intDecoded.installStatus, .installed)

        let strDecoded = try JSONDecoder().decode(LuCIStatusResponse.self, from: Data(#"{"status":"1"}"#.utf8))
        XCTAssertEqual(strDecoded.installStatus, .installing)
    }

    func testRefreshSystemStatusToleratesTransientFailuresBeforeDisconnecting() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()

        let appVM = RouterAppViewModel(
            rpcClient: client,
            keychain: KeychainStore(backend: InMemoryKeychainBackend()),
            toastManager: ToastManager()
        )
        await appVM.refreshSystemStatus()
        XCTAssertEqual(appVM.connectionState, .connected)

        // Transient timeout errors should not kick UI to DisconnectedGateView until threshold is reached.
        harness.injectTransportError(for: "system.get_status", error: URLError(.timedOut))
        await appVM.refreshSystemStatus(includeStaticMetadata: false)
        XCTAssertEqual(appVM.connectionState, .connected, "1st transient timeout must stay connected")

        await appVM.refreshSystemStatus(includeStaticMetadata: false)
        XCTAssertEqual(appVM.connectionState, .connected, "2nd transient timeout must stay connected")

        // A successful refresh resets the consecutive failure counter.
        harness.clearInjections()
        await appVM.refreshSystemStatus(includeStaticMetadata: false)
        XCTAssertEqual(appVM.connectionState, .connected)

        // 3 consecutive transient failures finally transition to .error.
        harness.injectTransportError(for: "system.get_status", error: URLError(.timedOut))
        await appVM.refreshSystemStatus(includeStaticMetadata: false)
        XCTAssertEqual(appVM.connectionState, .connected)
        await appVM.refreshSystemStatus(includeStaticMetadata: false)
        XCTAssertEqual(appVM.connectionState, .connected)
        await appVM.refreshSystemStatus(includeStaticMetadata: false)
        if case .error = appVM.connectionState {
            // expected
        } else {
            XCTFail("Expected .error after 3 consecutive transient failures, got \(appVM.connectionState)")
        }

        // Re-establish connected state and verify auth failure (.accessDenied) disconnects immediately.
        harness.clearInjections()
        await appVM.refreshSystemStatus()
        XCTAssertEqual(appVM.connectionState, .connected)

        harness.injectRPCError(for: "system.get_status", code: -32000, message: "Access denied")
        await appVM.refreshSystemStatus(includeStaticMetadata: false)
        if case .error = appVM.connectionState {
            // expected
        } else {
            XCTFail("Expected immediate .error on accessDenied, got \(appVM.connectionState)")
        }
    }

    func testConnectAndSaveGuardsAgainstConcurrentReentrancy() async {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (client, _) = harness.makeClient()
        let appVM = RouterAppViewModel(
            rpcClient: client,
            keychain: KeychainStore(backend: InMemoryKeychainBackend()),
            toastManager: ToastManager()
        )
        appVM.host = "192.168.8.1"
        appVM.username = "root"
        appVM.password = "goodpassword"
        appVM.connectionState = ConnectionState.connecting

        await appVM.connectAndSave(persistToKeychain: false)
        XCTAssertEqual(harness.loginCount, 0, "connectAndSave must ignore re-entrant calls while already connecting")
    }

    func testSetUnsavedChangesTracksMultipleDirtyPagesIndependently() {
        let vm = RouterAppViewModel(
            rpcClient: RPCClient(),
            keychain: KeychainStore(backend: InMemoryKeychainBackend()),
            toastManager: ToastManager()
        )

        vm.setUnsavedChanges(true, forPage: "Tailscale")
        vm.setUnsavedChanges(true, forPage: "ZeroTier")
        XCTAssertTrue(vm.hasUnsavedChanges)
        XCTAssertEqual(vm.unsavedChangesPageTitle, "ZeroTier")

        vm.setUnsavedChanges(false, forPage: "ZeroTier")
        XCTAssertTrue(vm.hasUnsavedChanges, "Clearing one page must not erase another dirty page")
        XCTAssertEqual(vm.unsavedChangesPageTitle, "Tailscale")

        vm.setUnsavedChanges(false, forPage: "Tailscale")
        XCTAssertFalse(vm.hasUnsavedChanges)
        XCTAssertNil(vm.unsavedChangesPageTitle)
    }

    func testKeychainSaveReportsRetryUpdateStatusOnDuplicateRace() {
        final class DuplicateRaceKeychainBackend: KeychainBackend, @unchecked Sendable {
            private var updateCallCount = 0

            func update(query: KeychainItemQuery, data: Data) -> OSStatus {
                updateCallCount += 1
                return updateCallCount == 1 ? errSecItemNotFound : errSecInteractionNotAllowed
            }

            func add(query: KeychainItemQuery, data: Data) -> OSStatus {
                errSecDuplicateItem
            }

            func copyMatching(query: KeychainItemQuery) -> KeychainLookupOutcome {
                .notFound
            }

            func delete(query: KeychainItemQuery) -> OSStatus {
                errSecSuccess
            }
        }

        let store = KeychainStore(backend: DuplicateRaceKeychainBackend())
        let creds = RouterCredentials(host: "192.168.8.1", useHTTPS: true, username: "root", password: "pw")

        XCTAssertThrowsError(try store.save(creds)) { error in
            XCTAssertEqual(error as? KeychainError, .unexpectedStatus(errSecInteractionNotAllowed))
        }
    }

    func testMultipartTempFileUses0600PermissionsAndCleanupRemovesStaleFiles() async throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("glinetx-remediation-test-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let sourceFile = tempDir.appendingPathComponent("firmware.bin")
        try Data("sample-firmware-payload".utf8).write(to: sourceFile)

        let multipartFile = try await RPCClient.createMultipartTempFile(
            from: sourceFile,
            boundary: "TestBoundary123",
            sid: "secret-sid-token",
            remotePath: "/tmp/firmware.img",
            filename: "firmware.bin",
            directory: tempDir
        )

        let attrs = try FileManager.default.attributesOfItem(atPath: multipartFile.path)
        let posixPerms = (attrs[.posixPermissions] as? NSNumber)?.intValue ?? 0
        XCTAssertEqual(posixPerms & 0o777, 0o600, "Multipart temp file must be owner-only (0600)")

        // Fresh temp file (< 1 hour old) must not be deleted by default startup cleanup.
        RPCClient.cleanupStaleUploadTempFiles(in: tempDir)
        XCTAssertTrue(FileManager.default.fileExists(atPath: multipartFile.path), "Active/recent upload temp file must be preserved")

        // Stale temp file older than threshold must be cleaned up while unrelated files remain untouched.
        RPCClient.cleanupStaleUploadTempFiles(
            in: tempDir,
            olderThan: 3600,
            now: Date().addingTimeInterval(3601)
        )
        XCTAssertFalse(FileManager.default.fileExists(atPath: multipartFile.path), "Stale upload temp file must be removed")
        XCTAssertTrue(FileManager.default.fileExists(atPath: sourceFile.path), "Unrelated files must not be touched")
    }

    func testClientsBackgroundPollingSkipsStaticConfigRPCs() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()

        let clientsVM = ClientsViewModel(rpcClient: client, toastManager: ToastManager())
        await clientsVM.loadClients(systemInfo: nil, isBackgroundRefresh: false, includeStaticConfig: true)

        func count(_ routeKey: String) -> Int {
            harness.recordedRPCCalls.filter { $0.routeKey == routeKey }.count
        }

        let initialACLCount = count("black_white_list.get_config")
        let initialBindCount = count("vlan_subnet.get_static_bind_list")
        let initialSubnetsCount = count("vlan_subnet.get_subnets")
        let initialTunnelCount = count("vpn-client.get_tunnel")
        let initialClientsCount = count("clients.get_list")

        XCTAssertEqual(initialACLCount, 1)
        XCTAssertEqual(initialBindCount, 1)
        XCTAssertEqual(initialSubnetsCount, 1)
        XCTAssertEqual(initialTunnelCount, 1)
        XCTAssertEqual(initialClientsCount, 1)

        // Background polling tick skips static config RPCs once already loaded.
        await clientsVM.loadClients(systemInfo: nil, isBackgroundRefresh: true, includeStaticConfig: false)

        XCTAssertEqual(count("clients.get_list"), initialClientsCount + 1)
        XCTAssertEqual(count("black_white_list.get_config"), initialACLCount)
        XCTAssertEqual(count("vlan_subnet.get_static_bind_list"), initialBindCount)
        XCTAssertEqual(count("vlan_subnet.get_subnets"), initialSubnetsCount)
        XCTAssertEqual(count("vpn-client.get_tunnel"), initialTunnelCount)
    }
}
