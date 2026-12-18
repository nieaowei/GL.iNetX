import Foundation
import XCTest
@testable import GL_iNetX

@MainActor
final class T2_ApplicationsTests: XCTestCase {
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

    private static let fastLuCITiming = LuCIPortalViewModel.TimingConfiguration(
        pollInterval: .milliseconds(5),
        initialInstallPollDelay: .zero
    )

    private func makeStatsOverriddenClient(
        sessionID: String,
        statsInfoJSON: String,
        statsJSON: String
    ) -> RPCClient {
        HarnessMockURLProtocol.setHandler({ request in
            guard let url = request.url else {
                return .failure(URLError(.badURL))
            }
            switch url.path {
            case "/control/stats_info":
                return .response(
                    statusCode: 200,
                    headers: ["Content-Type": "application/json"],
                    body: Data(statsInfoJSON.utf8)
                )
            case "/control/stats":
                return .response(
                    statusCode: 200,
                    headers: ["Content-Type": "application/json"],
                    body: Data(statsJSON.utf8)
                )
            case "/rpc":
                let body = HarnessMockURLProtocol.readBody(from: request)
                let json = (try? JSONSerialization.jsonObject(with: body) as? [String: Any]) ?? [:]
                let id = (json["id"] as? Int) ?? 1
                let topMethod = (json["method"] as? String) ?? ""
                if topMethod == "challenge" {
                    return .response(
                        statusCode: 200,
                        headers: ["Content-Type": "application/json"],
                        body: MT3600BEFixtures.rpcEnvelope(id: id, resultJSON: MT3600BEFixtures.challengeAlg5)
                    )
                }
                if topMethod == "login" {
                    return .response(
                        statusCode: 200,
                        headers: ["Content-Type": "application/json"],
                        body: MT3600BEFixtures.rpcEnvelope(id: id, resultJSON: MT3600BEFixtures.loginSuccess)
                    )
                }
                let params = (json["params"] as? [Any]) ?? []
                let module = params.count > 1 ? (params[1] as? String ?? "") : ""
                let method = params.count > 2 ? (params[2] as? String ?? "") : ""
                if module == "adguardhome" && method == "get_config" {
                    return .response(
                        statusCode: 200,
                        headers: ["Content-Type": "application/json"],
                        body: MT3600BEFixtures.rpcEnvelope(id: id, resultJSON: MT3600BEFixtures.adguardConfigEnabled)
                    )
                }
                return .response(
                    statusCode: 200,
                    headers: ["Content-Type": "application/json"],
                    body: MT3600BEFixtures.rpcErrorEnvelope(id: id, code: -32601, message: "Method not found")
                )
            default:
                return .response(statusCode: 404, headers: ["Content-Type": "text/plain"], body: Data())
            }
        }, forSessionID: sessionID)

        let session = HarnessMockURLProtocol.makeSession(sessionID: sessionID, delegate: LANTrustDelegate())
        return RPCClient(session: session)
    }

    // MARK: - Feature #22: AdGuard Home

    func test_T2_22_A_adguardStatsHTTP502WhenDisabled() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = ApplicationsViewModel(rpcClient: client, toastManager: toast, timing: Self.fastAppsTiming)
        defer { vm.stopAllPolling() }

        // Direct HTTP 502 contract when AdGuard Home daemon is disabled
        do {
            _ = try await client.getRawHTTP(path: "/control/stats")
            XCTFail("Expected HTTP 502 when AdGuard Home is disabled")
        } catch let error as RPCError {
            XCTAssertEqual(error, .httpError(statusCode: 502))
        }

        // Simulate config enabled while stats daemon still returns HTTP 502 (warming up / stopped)
        harness.injectRawJSON(for: "adguardhome.get_config", data: MT3600BEFixtures.data(MT3600BEFixtures.adguardConfigEnabled))
        await vm.loadAdGuardHome(allowPolling: false)

        XCTAssertTrue(vm.hasLoadedAdGuard)
        XCTAssertTrue(vm.adGuardConfig.enabled)
        XCTAssertTrue(vm.adGuardStatsUnavailable)
        XCTAssertNil(vm.adGuardErrorMessage)
        XCTAssertNil(toast.currentToast)
    }

    func test_T2_22_B_adguardStatsMalformedJSON() async throws {
        let sessionID = UUID().uuidString
        defer { HarnessMockURLProtocol.removeHandler(forSessionID: sessionID) }

        let client = makeStatsOverriddenClient(
            sessionID: sessionID,
            statsInfoJSON: "{}",
            statsJSON: "{}"
        )
        _ = try await client.login(credentials: RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword"))

        let toast = ToastManager()
        let vm = ApplicationsViewModel(rpcClient: client, toastManager: toast, timing: Self.fastAppsTiming)
        defer { vm.stopAllPolling() }

        await vm.loadAdGuardHome(allowPolling: false)

        XCTAssertTrue(vm.hasLoadedAdGuard)
        XCTAssertFalse(vm.adGuardStatsUnavailable)
        XCTAssertEqual(vm.adGuardStatsIntervalDays, 1)
        XCTAssertEqual(vm.adGuardStats.numDNSQueries, 0)
        XCTAssertEqual(vm.adGuardStats.numBlockedFiltering, 0)
        XCTAssertTrue(vm.adGuardStats.topQueriedDomains.isEmpty)
        XCTAssertTrue(vm.adGuardStats.topClients.isEmpty)
        XCTAssertTrue(vm.adGuardStats.topBlockedDomains.isEmpty)
        XCTAssertNil(toast.currentToast)
    }

    func test_T2_22_C_adguardSetConfigNon1ErrorCode() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = ApplicationsViewModel(rpcClient: client, toastManager: toast, timing: Self.fastAppsTiming)
        defer { vm.stopAllPolling() }

        // err_code == 1 is cleanly suppressed without error toast
        harness.suppressAdGuardErrCode1 = true
        let errCode1Result = await vm.saveAdGuardHomeConfig(enabled: true, dnsEnabled: true, overrideVPN: false)
        XCTAssertFalse(errCode1Result)
        XCTAssertNil(toast.currentToast)

        // err_code == -2 is treated as a real failure and surfaces error toast
        harness.suppressAdGuardErrCode1 = false
        harness.injectAPIError(for: "adguardhome.set_config", errCode: -2, errMsg: "AdGuard apply failed")
        let errCodeMinus2Result = await vm.saveAdGuardHomeConfig(enabled: true, dnsEnabled: true, overrideVPN: false)

        XCTAssertFalse(errCodeMinus2Result)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(toast.currentToast?.message.contains("-2") == true)
    }

    func test_T2_22_D_adguardStatsTimeout15s() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = ApplicationsViewModel(rpcClient: client, toastManager: toast, timing: Self.fastAppsTiming)
        defer { vm.stopAllPolling() }

        harness.injectRawJSON(for: "adguardhome.get_config", data: MT3600BEFixtures.data(MT3600BEFixtures.adguardConfigEnabled))
        harness.injectTransportError(for: "/control/stats", error: URLError(.timedOut))

        await vm.loadAdGuardHome(allowPolling: false)

        XCTAssertTrue(vm.hasLoadedAdGuard)
        XCTAssertTrue(vm.adGuardConfig.enabled)
        XCTAssertNil(vm.adGuardErrorMessage)
        XCTAssertTrue(vm.adGuardStatsUnavailable)
        XCTAssertNil(toast.currentToast)
        let statsReq = try XCTUnwrap(harness.recordedHTTPRequests.first(where: { $0.path == "/control/stats" }))
        XCTAssertEqual(statsReq.timeoutInterval, 15, accuracy: 0.1)
    }

    func test_T2_22_E_adguardEmptyTopDomainsAndClients() async throws {
        let sessionID = UUID().uuidString
        defer { HarnessMockURLProtocol.removeHandler(forSessionID: sessionID) }

        let emptyListsStats = """
        {
          "time_units": "hours",
          "num_dns_queries": 0,
          "num_blocked_filtering": 0,
          "num_replaced_safebrowsing": 0,
          "num_replaced_safesearch": 0,
          "num_replaced_parental": 0,
          "avg_processing_time": 0,
          "top_queried_domains": [],
          "top_clients": [],
          "top_blocked_domains": [],
          "dns_queries": [],
          "blocked_filtering": [],
          "replaced_safebrowsing": [],
          "replaced_parental": []
        }
        """
        let client = makeStatsOverriddenClient(
            sessionID: sessionID,
            statsInfoJSON: MT3600BEFixtures.adguardStatsInfo,
            statsJSON: emptyListsStats
        )
        _ = try await client.login(credentials: RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword"))

        let toast = ToastManager()
        let vm = ApplicationsViewModel(rpcClient: client, toastManager: toast, timing: Self.fastAppsTiming)
        defer { vm.stopAllPolling() }

        await vm.loadAdGuardHome(allowPolling: false)

        XCTAssertFalse(vm.adGuardStatsUnavailable)
        XCTAssertEqual(vm.adGuardStats.numDNSQueries, 0)
        XCTAssertEqual(vm.adGuardStats.blockedRatio, 0)
        XCTAssertTrue(vm.adGuardStats.topQueriedDomains.isEmpty)
        XCTAssertTrue(vm.adGuardStats.topClients.isEmpty)
        XCTAssertTrue(vm.adGuardStats.topBlockedDomains.isEmpty)
        XCTAssertTrue(vm.adGuardStats.dnsQueries.isEmpty)
    }

    // MARK: - Feature #23: Tailscale

    func test_T2_23_A_tailscaleGetAuthURLErrorMinus1() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = ApplicationsViewModel(rpcClient: client, toastManager: toast, timing: Self.fastAppsTiming)
        defer { vm.stopAllPolling() }

        harness.injectAPIError(for: "tailscale.get_auth_url", errCode: -1, errMsg: "Tailscale not running")

        let authURL = await vm.fetchTailscaleAuthURL()

        XCTAssertNil(authURL)
        XCTAssertNil(vm.tailscaleAuthURL)
        XCTAssertFalse(vm.isFetchingTailscaleAuthURL)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(toast.currentToast?.message.contains("-1") == true)
    }

    func test_T2_23_B_tailscaleEmptyExitNodeList() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = ApplicationsViewModel(rpcClient: client, toastManager: toast, timing: Self.fastAppsTiming)
        defer { vm.stopAllPolling() }

        harness.injectRawJSON(for: "tailscale.get_exit_node_list", data: MT3600BEFixtures.data(#"{"exit_node_list":[]}"#))
        await vm.refreshTailscaleExitNodes(showSuccessToast: false)

        XCTAssertTrue(vm.tailscaleExitNodes.isEmpty)
        XCTAssertFalse(vm.isRefreshingTailscaleNodes)
        XCTAssertNil(toast.currentToast)

        // Also verify tolerant EmptyArrayOrObject handling when router returns []
        harness.injectRawJSON(for: "tailscale.get_exit_node_list", data: MT3600BEFixtures.data("[]"))
        await vm.refreshTailscaleExitNodes(showSuccessToast: false)
        XCTAssertTrue(vm.tailscaleExitNodes.isEmpty)
    }

    func test_T2_23_C_tailscaleStatusNeedsAuth1AndLoggedOut4() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = ApplicationsViewModel(rpcClient: client, toastManager: toast, timing: Self.fastAppsTiming)
        defer { vm.stopAllPolling() }

        harness.injectRawJSON(
            for: "tailscale.get_config",
            data: MT3600BEFixtures.data(#"{"enabled":true,"wan_enabled":false,"lan_enabled":true,"run_exit_node":false,"masq":true}"#)
        )
        harness.injectRawJSON(for: "tailscale.get_status", data: MT3600BEFixtures.data(MT3600BEFixtures.tailscaleStatusNeedsAuth))

        await vm.loadTailscale(allowPolling: false)
        XCTAssertEqual(vm.tailscaleStatus.status, 1)
        XCTAssertEqual(vm.tailscaleStatus.connectionState, .needAuth)

        harness.injectRawJSON(for: "tailscale.get_status", data: MT3600BEFixtures.data(MT3600BEFixtures.tailscaleStatusLoggedOut))
        await vm.refreshTailscaleStatus()
        XCTAssertEqual(vm.tailscaleStatus.status, 4)
        XCTAssertEqual(vm.tailscaleStatus.connectionState, .connecting)
    }

    func test_T2_23_D_tailscaleOmittedLoginNameAndAddress() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = ApplicationsViewModel(rpcClient: client, toastManager: toast, timing: Self.fastAppsTiming)
        defer { vm.stopAllPolling() }

        harness.injectRawJSON(
            for: "tailscale.get_config",
            data: MT3600BEFixtures.data(#"{"enabled":true,"wan_enabled":false,"lan_enabled":false,"run_exit_node":false,"masq":false}"#)
        )
        harness.injectRawJSON(for: "tailscale.get_status", data: MT3600BEFixtures.data(MT3600BEFixtures.tailscaleStatusDisabled))

        await vm.loadTailscale(allowPolling: false)

        XCTAssertTrue(vm.hasLoadedTailscale)
        XCTAssertNil(vm.tailscaleStatus.status)
        XCTAssertNil(vm.tailscaleStatus.loginName)
        XCTAssertNil(vm.tailscaleStatus.addressV4)
        XCTAssertEqual(vm.tailscaleStatus.connectionState, .stopped)
        XCTAssertTrue(vm.tailscaleStatus.hasPrivateDNSWarning)
        XCTAssertNil(toast.currentToast)
    }

    func test_T2_23_E_tailscaleSetConfigTimeout() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = ApplicationsViewModel(rpcClient: client, toastManager: toast, timing: Self.fastAppsTiming)
        defer { vm.stopAllPolling() }

        harness.injectTransportError(for: "tailscale.set_config", error: URLError(.timedOut))

        let saved = await vm.saveTailscaleConfig(TailscaleSetConfigParams(enabled: true, lanEnabled: true))

        XCTAssertFalse(saved)
        XCTAssertFalse(vm.isSavingTailscale)
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    // MARK: - Feature #24: ZeroTier

    func test_T2_24_A_zerotierInvalidNetworkIDNot16Hex() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = ApplicationsViewModel(rpcClient: client, toastManager: toast, timing: Self.fastAppsTiming)
        defer { vm.stopAllPolling() }

        XCTAssertNotNil(AppsValidation.validateZeroTierNetworkID("12345", enabled: true))
        XCTAssertNotNil(AppsValidation.validateZeroTierNetworkID("zzzzzzzzzzzzzzzz", enabled: true))
        XCTAssertNotNil(AppsValidation.validateZeroTierNetworkID("8056c2e21c000001a", enabled: true))
        XCTAssertNotNil(AppsValidation.validateZeroTierNetworkID("", enabled: true))
        XCTAssertNil(AppsValidation.validateZeroTierNetworkID("", enabled: false))
        XCTAssertNil(AppsValidation.validateZeroTierNetworkID("8056c2e21c000001", enabled: true))

        for badID in ["12345", "zzzzzzzzzzzzzzzz", "8056c2e21c000001a"] {
            let ok = await vm.saveZeroTierConfig(enabled: true, networkID: badID, lanEnabled: true, wanEnabled: false)
            XCTAssertFalse(ok)
            XCTAssertEqual(toast.currentToast?.style, .error)
        }
        XCTAssertTrue(harness.rpcCalls(for: "zerotier.set_config").isEmpty)
    }

    func test_T2_24_B_zerotierStatusArrayVsErrorStatus() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = ApplicationsViewModel(rpcClient: client, toastManager: toast, timing: Self.fastAppsTiming)
        defer { vm.stopAllPolling() }

        harness.injectRawJSON(for: "zerotier.get_status", data: MT3600BEFixtures.data(MT3600BEFixtures.zerotierStatusStopped))
        await vm.refreshZeroTierStatus()
        XCTAssertNil(vm.zeroTierStatus)
        XCTAssertEqual(ZeroTierConnectionState(statusCode: vm.zeroTierStatus?.status, enabled: true), .stopped)

        harness.injectRawJSON(for: "zerotier.get_status", data: MT3600BEFixtures.data(#"{"status":1}"#))
        await vm.refreshZeroTierStatus()
        XCTAssertEqual(vm.zeroTierStatus?.status, 1)
        XCTAssertEqual(ZeroTierConnectionState(statusCode: vm.zeroTierStatus?.status, enabled: true), .connecting)
        XCTAssertEqual(ZeroTierConnectionState(statusCode: 2, enabled: true), .unauthorized)
        XCTAssertEqual(ZeroTierConnectionState(statusCode: 3, enabled: true), .notFound)
    }

    func test_T2_24_C_zerotierConfigOmittedOptionalID() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = ApplicationsViewModel(rpcClient: client, toastManager: toast, timing: Self.fastAppsTiming)
        defer { vm.stopAllPolling() }

        harness.injectRawJSON(for: "zerotier.get_config", data: MT3600BEFixtures.data(MT3600BEFixtures.zerotierConfigDisabled))
        await vm.loadZeroTier(allowPolling: false)

        XCTAssertTrue(vm.hasLoadedZeroTier)
        XCTAssertFalse(vm.zeroTierConfig.enabled)
        XCTAssertEqual(vm.zeroTierConfig.id, "")
        XCTAssertNil(vm.zeroTierErrorMessage)
    }

    func test_T2_24_D_zerotierSetConfig30sTimeout() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = ApplicationsViewModel(rpcClient: client, toastManager: toast, timing: Self.fastAppsTiming)
        defer { vm.stopAllPolling() }

        harness.injectTransportError(for: "zerotier.set_config", error: URLError(.timedOut))

        let ok = await vm.saveZeroTierConfig(
            enabled: true,
            networkID: "8056c2e21c000001",
            lanEnabled: true,
            wanEnabled: false
        )

        XCTAssertFalse(ok)
        XCTAssertFalse(vm.isSavingZeroTier)
        XCTAssertEqual(toast.currentToast?.style, .error)
        let call = try XCTUnwrap(harness.rpcCalls(for: "zerotier.set_config").first)
        XCTAssertEqual(call.timeoutInterval, 30, accuracy: 0.1)
    }

    func test_T2_24_E_zerotierRPCError() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = ApplicationsViewModel(rpcClient: client, toastManager: toast, timing: Self.fastAppsTiming)
        defer { vm.stopAllPolling() }

        harness.injectAPIError(for: "zerotier.set_config", errCode: -1, errMsg: "Join network failed")

        let ok = await vm.saveZeroTierConfig(
            enabled: true,
            networkID: "8056c2e21c000001",
            lanEnabled: true,
            wanEnabled: false
        )

        XCTAssertFalse(ok)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(toast.currentToast?.message.contains("-1") == true)
    }

    // MARK: - Feature #25: Network Storage (nas-web)

    func test_T2_25_A_nasWebProtoConfigStoppedCode1Graceful() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = ApplicationsViewModel(rpcClient: client, toastManager: toast, timing: Self.fastAppsTiming)
        defer { vm.stopAllPolling() }

        // Force nas-web.get_status to report enabled=1 while NAS daemon returns JSON-RPC code:1 ("Unknown")
        harness.setNASRunning(false)
        harness.injectRawJSON(for: "nas-web.get_status", data: MT3600BEFixtures.data(MT3600BEFixtures.nasWebStatusRunning))

        await vm.loadNAS(module: "nas-web", allowPolling: false)

        XCTAssertTrue(vm.hasLoadedNAS)
        XCTAssertFalse(vm.nasServiceRunning)
        XCTAssertNil(vm.nasErrorMessage)
        XCTAssertTrue(vm.nasProtos.isEmpty)
        XCTAssertTrue(vm.nasUsers.isEmpty)
        XCTAssertTrue(vm.nasShares.isEmpty)
        XCTAssertEqual(vm.nasDiskCount, 1)
        XCTAssertNil(toast.currentToast)
    }

    func test_T2_25_B_nasWebPortConflictErrMinus1() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = ApplicationsViewModel(rpcClient: client, toastManager: toast, timing: Self.fastAppsTiming)
        defer { vm.stopAllPolling() }

        harness.setNASRunning(true)

        // Browser-blocked WebDAV port rejected client-side
        let blockedWebDAV = NASProtoConfigItem(name: "webdav", shareType: 1, enable: true, port: 22)
        let blockedOK = await vm.saveNASProtoConfig(module: "nas-web", protos: [blockedWebDAV], portInputs: ["webdav": "22"])
        XCTAssertFalse(blockedOK)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(harness.rpcCalls(for: "nas-web.set_proto_config").isEmpty)

        // RPC -1 port conflict
        harness.injectAPIError(for: "nas-web.set_proto_config", errCode: -1, errMsg: "Port in use")
        let samba = NASProtoConfigItem(name: "samba", shareType: 1, enable: true, port: 445)
        let rpcConflictOK = await vm.saveNASProtoConfig(module: "nas-web", protos: [samba], portInputs: ["samba": "445"])

        XCTAssertFalse(rpcConflictOK)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(toast.currentToast?.message.contains("-1") == true)
    }

    func test_T2_25_C_nasWebMaxShareLimitErrMinus2() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = ApplicationsViewModel(rpcClient: client, toastManager: toast, timing: Self.fastAppsTiming)
        defer { vm.stopAllPolling() }

        harness.setNASRunning(true)
        harness.injectAPIError(for: "nas-web.add_share", errCode: -2, errMsg: "Max shares reached")

        let ok = await vm.addNASShare(
            module: "nas-web",
            params: NASAddShareParams(
                file: "/mnt/sda1/Share11",
                proto: "samba",
                shareName: "Share11",
                publicAccess: 1,
                publicReadonly: 0,
                users: nil
            )
        )

        XCTAssertFalse(ok)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(toast.currentToast?.message.contains("-2") == true)
    }

    func test_T2_25_D_nasWebInvalidUsernameBounds() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = ApplicationsViewModel(rpcClient: client, toastManager: toast, timing: Self.fastAppsTiming)
        defer { vm.stopAllPolling() }

        harness.setNASRunning(true)

        // Username bounds: 4...64 alphanumeric, not adminUsername ("root")
        for invalidName in ["abc", "bad user!", String(repeating: "a", count: 65), "root"] {
            let ok = await vm.addNASUser(module: "nas-web", name: invalidName, password: "ValidPass123")
            XCTAssertFalse(ok)
            XCTAssertEqual(toast.currentToast?.style, .error)
        }

        // Password bounds: 10...64 chars with >= 2 classes
        for invalidPass in ["Short1234", String(repeating: "a", count: 65), "abcdefghij"] {
            XCTAssertNotNil(AppsValidation.validateNASPassword(invalidPass))
            let ok = await vm.addNASUser(module: "nas-web", name: "validuser", password: invalidPass)
            XCTAssertFalse(ok)
            XCTAssertEqual(toast.currentToast?.style, .error)
        }

        XCTAssertNil(AppsValidation.validateNASPassword("ValidPass123"))
        XCTAssertTrue(harness.rpcCalls(for: "nas-web.add_user").isEmpty)
    }

    func test_T2_25_E_nasWebNoDisksMounted() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = ApplicationsViewModel(rpcClient: client, toastManager: toast, timing: Self.fastAppsTiming)
        defer { vm.stopAllPolling() }

        harness.setNASDisksMounted(false)
        await vm.loadNAS(module: "nas-web", allowPolling: false)

        XCTAssertTrue(vm.hasLoadedNAS)
        XCTAssertTrue(vm.nasDisks.isEmpty)
        XCTAssertEqual(vm.nasDiskCount, 0)
        XCTAssertNil(vm.nasErrorMessage)
    }

    // MARK: - Feature #26: DDNS & GoodCloud

    func test_T2_26_A_dynamicdnsModuleReturns32601() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = ApplicationsM3cViewModel(rpcClient: client, toastManager: toast, timing: Self.fastM3cTiming)
        defer { vm.stopAllPolling() }

        do {
            let _: DDNSConfigResponse = try await client.call(module: "dynamicdns", method: "get_config")
            XCTFail("Expected dynamicdns.get_config to fail with -32601")
        } catch let error as RPCError {
            guard case .rpcError(let code, _) = error else {
                XCTFail("Expected RPCError.rpcError, got \(error)")
                return
            }
            XCTAssertEqual(code, -32601)
        }

        harness.clearRecordedCalls()
        vm.activateDDNSView()
        await vm.loadDDNS()

        XCTAssertTrue(vm.hasLoadedDDNS)
        XCTAssertFalse(harness.hasRPCCall(module: "dynamicdns"))
        XCTAssertTrue(harness.hasRPCCall(module: "ddns", method: "get_config"))
    }

    func test_T2_26_B_ddnsStatus1PendingAnd2Disabled() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = ApplicationsM3cViewModel(rpcClient: client, toastManager: toast, timing: Self.fastM3cTiming)
        defer { vm.stopAllPolling() }

        vm.activateDDNSView()
        harness.injectRawJSON(for: "ddns.get_config", data: MT3600BEFixtures.data(#"{"device_id":"xk4cc6a","enable_ddns":true}"#))
        harness.injectRawJSON(for: "ddns.get_status", data: MT3600BEFixtures.data(#"{"status":1,"ips":[]}"#))

        await vm.loadDDNS()
        XCTAssertEqual(vm.ddnsStatus?.status, 1)
        XCTAssertEqual(vm.ddnsStatus?.statusTitle, L10n.Apps.noDnsRecordsResolvedYet)

        harness.injectRawJSON(for: "ddns.get_status", data: MT3600BEFixtures.data(MT3600BEFixtures.ddnsStatusDisabled))
        await vm.runDDNSTest()
        XCTAssertEqual(vm.ddnsStatus?.status, 2)
        XCTAssertEqual(vm.ddnsStatus?.statusTitle, L10n.Apps.resolvedIpDoesNotMatch)
    }

    func test_T2_26_C_cloudUnbindUnreachableErrMinus1() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = ApplicationsM3cViewModel(rpcClient: client, toastManager: toast, timing: Self.fastM3cTiming)
        defer { vm.stopAllPolling() }

        vm.activateGoodCloudView()
        harness.injectRawJSON(
            for: "cloud.get_config",
            data: MT3600BEFixtures.data(#"{"cloud_enable":true,"cloud_url":"https://www.goodcloud.xyz","aw_url":"","aw_api_url":"","token_invalid":false,"token_status":2,"bindtype":"bound","rtty_web":false,"rtty_ssh":false,"username":"alice"}"#)
        )
        await vm.loadGoodCloud()
        XCTAssertTrue(vm.goodCloudConfig.isBound)

        harness.injectAPIError(for: "cloud.unbind", errCode: -1, errMsg: "Network unreachable")
        let unbindOK = await vm.unbindGoodCloud()

        XCTAssertFalse(unbindOK)
        XCTAssertTrue(vm.goodCloudConfig.isBound)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(toast.currentToast?.message.contains("-1") == true)
    }

    func test_T2_26_D_cloudEmptyLogString() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = ApplicationsM3cViewModel(rpcClient: client, toastManager: toast, timing: Self.fastM3cTiming)
        defer { vm.stopAllPolling() }

        vm.activateGoodCloudView()
        harness.injectRawJSON(for: "logread.get_system_log", data: MT3600BEFixtures.data(#"{"log":""}"#))

        await vm.refreshGoodCloudLogs()

        XCTAssertTrue(vm.goodCloudLogs.isEmpty)
        XCTAssertFalse(vm.isLoadingGoodCloudLogs)
    }

    func test_T2_26_E_ddnsEmptyIPsArray() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = ApplicationsM3cViewModel(rpcClient: client, toastManager: toast, timing: Self.fastM3cTiming)
        defer { vm.stopAllPolling() }

        vm.activateDDNSView()
        harness.injectRawJSON(for: "ddns.get_status", data: MT3600BEFixtures.data(#"{"status":2,"ips":[]}"#))

        await vm.runDDNSTest()

        XCTAssertEqual(vm.ddnsStatus?.status, 2)
        XCTAssertEqual(vm.ddnsStatus?.ips.isEmpty, true)
        XCTAssertNil(toast.currentToast)
    }

    // MARK: - Feature #27: Plugins & LuCI

    func test_T2_27_A_pluginsGetListEmptyStringStatus32602() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = ApplicationsM3cViewModel(rpcClient: client, toastManager: toast, timing: Self.fastM3cTiming)
        defer { vm.stopAllPolling() }

        struct InvalidStatusParams: Encodable, Sendable {
            let status: String
        }
        do {
            let _: PluginsPackageListResponse = try await client.call(
                module: "plugins",
                method: "get_list",
                params: InvalidStatusParams(status: "")
            )
            XCTFail("Expected -32602 for empty string status")
        } catch let error as RPCError {
            guard case .rpcError(let code, _) = error else {
                XCTFail("Expected RPCError.rpcError, got \(error)")
                return
            }
            XCTAssertEqual(code, -32602)
        }

        harness.clearRecordedCalls()
        vm.activatePluginsView()
        await vm.loadPluginList()

        let listCall = try XCTUnwrap(harness.rpcCalls(for: "plugins.get_list").first)
        XCTAssertEqual(listCall.paramsDictionary()["status"] as? Int, 4)
        XCTAssertEqual(vm.pluginPackages.count, 1)

        // ViewModel handles -32602 cleanly if injected
        harness.injectRPCError(for: "plugins.get_list", code: -32602, message: "Invalid params")
        await vm.loadPluginList()
        XCTAssertFalse(vm.isLoadingPackageList)
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    func test_T2_27_B_pluginsUpdateRepoNoInternetMinus2() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = ApplicationsM3cViewModel(rpcClient: client, toastManager: toast, timing: Self.fastM3cTiming)
        defer { vm.stopAllPolling() }

        vm.activatePluginsView()
        harness.injectAPIError(for: "plugins.update_repository", errCode: -2, errMsg: "No internet")

        await vm.updateRepository()

        XCTAssertFalse(vm.isUpdatingRepo)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(toast.currentToast?.message.contains("-2") == true)
    }

    func test_T2_27_C_pluginsInstallNoSpace20002501() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = ApplicationsM3cViewModel(rpcClient: client, toastManager: toast, timing: Self.fastM3cTiming)
        defer { vm.stopAllPolling() }

        vm.activatePluginsView()
        harness.injectAPIError(for: "plugins.install_package", errCode: 20002501, errMsg: "No space left")

        let resp = await vm.installPackage(name: "luci-app-upnp")

        XCTAssertNil(resp)
        XCTAssertFalse(vm.isMutatingPackage)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(toast.currentToast?.message.contains("20002501") == true)
    }

    func test_T2_27_D_sdk4PluginPartialErrorDoesNotBreakList() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = ApplicationsM3cViewModel(rpcClient: client, toastManager: toast, timing: Self.fastM3cTiming)
        defer { vm.stopAllPolling() }

        vm.activateMomoView()
        vm.activateAvahiView()
        vm.activateUDPRelayView()

        harness.injectRPCError(for: "momo.get_status", code: -32601, message: "Method not found")

        await vm.loadMomo()
        await vm.loadAvahi()
        await vm.loadUDPRelay()

        XCTAssertFalse(vm.hasLoadedMomo)
        XCTAssertNotNil(vm.momoErrorMessage)
        XCTAssertTrue(vm.hasLoadedAvahi)
        XCTAssertTrue(vm.avahiStatus.running)
        XCTAssertNil(vm.avahiErrorMessage)
        XCTAssertTrue(vm.hasLoadedUDPRelay)
        XCTAssertTrue(vm.udpRelayStatus.running)
        XCTAssertNil(vm.udpRelayErrorMessage)
    }

    func test_T2_27_E_luciNotInstalledRedirectsToInstallPrompt() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.luciStatus = 0
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let luciVM = LuCIPortalViewModel(rpcClient: client, toastManager: toast, timing: Self.fastLuCITiming)
        defer { luciVM.deactivate() }

        luciVM.activate()
        await luciVM.loadStatusAndPortal()

        XCTAssertTrue(luciVM.hasLoadedStatus)
        XCTAssertEqual(luciVM.status, .notInstalled)
        XCTAssertNil(luciVM.targetURL)
        XCTAssertTrue(luciVM.cookies.isEmpty)
        XCTAssertTrue(harness.recordedHTTPRequests.filter { $0.path.contains("/cgi-bin/luci") }.isEmpty)
        XCTAssertTrue(harness.rpcCalls(for: "local-access.get_config").isEmpty)
    }
}
