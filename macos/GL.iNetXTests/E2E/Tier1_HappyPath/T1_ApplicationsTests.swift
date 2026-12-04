import WebKit
import XCTest
@testable import GL_iNetX

@MainActor
final class T1_ApplicationsTests: XCTestCase {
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
        pluginsRepoPollInterval: .milliseconds(10),
        sdk4PollInterval: .seconds(60)
    )

    private static let fastLuCITiming = LuCIPortalViewModel.TimingConfiguration(
        pollInterval: .milliseconds(10),
        initialInstallPollDelay: .zero
    )

    private func makeAppsVM(harness: MockRouterHarness) async throws -> (ApplicationsViewModel, ToastManager, RPCClient) {
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = ApplicationsViewModel(rpcClient: client, toastManager: toast, timing: Self.fastAppsTiming)
        return (vm, toast, client)
    }

    private func makeM3cVM(harness: MockRouterHarness) async throws -> (ApplicationsM3cViewModel, ToastManager, RPCClient) {
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = ApplicationsM3cViewModel(rpcClient: client, toastManager: toast, timing: Self.fastM3cTiming)
        return (vm, toast, client)
    }

    // MARK: - Feature #22: AdGuard Home (T1-22-A .. T1-22-E)

    func test_T1_22_A_adguardLoadConfig() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeAppsVM(harness: harness)
        defer { vm.stopAllPolling() }

        await vm.loadAdGuardHome(allowPolling: false)

        XCTAssertTrue(vm.hasLoadedAdGuard)
        XCTAssertFalse(vm.adGuardConfig.enabled)
        XCTAssertEqual(vm.adGuardConfig.dns, ["8.8.8.8", "9.9.9.9"])
        XCTAssertFalse(vm.adGuardConfig.dnsEnabled)
        XCTAssertTrue(vm.adGuardConfig.overrideVPN)
        XCTAssertFalse(vm.adGuardStatsUnavailable)
        XCTAssertTrue(harness.hasRPCCall(module: "adguardhome", method: "get_config"))
    }

    func test_T1_22_B_adguardEnableAndSaveOptions() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, toast, _) = try await makeAppsVM(harness: harness)
        defer { vm.stopAllPolling() }

        await vm.loadAdGuardHome(allowPolling: false)
        let saved = await vm.saveAdGuardHomeConfig(enabled: true, dnsEnabled: true, overrideVPN: false)

        XCTAssertTrue(saved)
        XCTAssertTrue(vm.adGuardConfig.enabled)
        XCTAssertTrue(vm.adGuardConfig.dnsEnabled)
        XCTAssertFalse(vm.adGuardConfig.overrideVPN)
        XCTAssertEqual(toast.currentToast?.style, .success)

        let keys = harness.recordedRPCCalls.map(\.routeKey)
        let getIndices = keys.indices.filter { keys[$0] == "adguardhome.get_config" }
        let setIndex = try XCTUnwrap(keys.firstIndex(of: "adguardhome.set_config"))
        XCTAssertGreaterThanOrEqual(getIndices.count, 2)
        XCTAssertLessThan(getIndices[0], setIndex)
        XCTAssertGreaterThan(getIndices[1], setIndex)
    }

    func test_T1_22_C_adguardFetchRawStatsInfoAndStats() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeAppsVM(harness: harness)
        defer { vm.stopAllPolling() }

        let enabledOK = await vm.saveAdGuardHomeConfig(enabled: true, dnsEnabled: true, overrideVPN: true)
        XCTAssertTrue(enabledOK)
        vm.stopAdGuardPolling()

        await vm.refreshAdGuardHomeStats()

        XCTAssertFalse(vm.adGuardStatsUnavailable)
        XCTAssertEqual(vm.adGuardStatsIntervalDays, 1)
        XCTAssertEqual(vm.adGuardStats.numDNSQueries, 1240)
        XCTAssertEqual(vm.adGuardStats.numBlockedFiltering, 185)
        XCTAssertEqual(vm.adGuardStats.topQueriedDomains.first?.name, "apple.com")
        XCTAssertEqual(vm.adGuardStats.topQueriedDomains.first?.count, 42)
        XCTAssertTrue(harness.recordedHTTPRequests.contains { $0.path == "/control/stats_info" && ($0.query?.contains("_=") == true) })
        XCTAssertTrue(harness.recordedHTTPRequests.contains { $0.path == "/control/stats" && ($0.query?.contains("_=") == true) })
    }

    func test_T1_22_D_adguardSuppressErrCode1() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, toast, _) = try await makeAppsVM(harness: harness)
        defer { vm.stopAllPolling() }

        await vm.loadAdGuardHome(allowPolling: false)
        harness.suppressAdGuardErrCode1 = true

        // ApplicationsViewModel catches err_code == 1, suppresses error toast, reloads config, and returns false.
        let saved = await vm.saveAdGuardHomeConfig(enabled: true, dnsEnabled: true, overrideVPN: false)

        XCTAssertFalse(saved)
        XCTAssertNil(toast.currentToast)
        XCTAssertGreaterThanOrEqual(harness.rpcCalls(for: "adguardhome.get_config").count, 2)
    }

    func test_T1_22_E_adguardVisibleOnCNCountryCode() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (client, _) = harness.makeClient()
        let store = MockCredentialsStore(
            initial: RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword")
        )
        let appVM = RouterAppViewModel(rpcClient: client, keychain: store, toastManager: ToastManager())

        await appVM.connectAndSave(persistToKeychain: false)

        XCTAssertEqual(appVM.systemInfo?.countryCode, "CN")
        XCTAssertEqual(appVM.systemInfo?.supportsAdGuard, true)
        XCTAssertTrue(appVM.visibleDestinations(for: .applications).contains(.adGuardHome))
    }

    // MARK: - Feature #23: Tailscale (T1-23-A .. T1-23-E)

    func test_T1_23_A_tailscaleDisabledOmittedStatus() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeAppsVM(harness: harness)
        defer { vm.stopAllPolling() }

        await vm.loadTailscale(allowPolling: false)
        XCTAssertTrue(vm.hasLoadedTailscale)
        XCTAssertFalse(vm.tailscaleConfig.enabled)

        // Directly verify decoding omitted `status` key (`{"dns":["192.168.1.1"]}`)
        await vm.refreshTailscaleStatus()
        XCTAssertNil(vm.tailscaleStatus.status)
        XCTAssertEqual(vm.tailscaleStatus.connectionState, .stopped)
        XCTAssertEqual(vm.tailscaleStatus.dns, ["192.168.1.1"])
    }

    func test_T1_23_B_tailscaleEnableAndFetchAuthURL() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeAppsVM(harness: harness)
        defer { vm.stopAllPolling() }
        vm.deactivateTailscaleView()

        let saved = await vm.saveTailscaleConfig(TailscaleSetConfigParams(enabled: true))
        XCTAssertTrue(saved)
        XCTAssertEqual(vm.tailscaleStatus.connectionState, .needAuth)

        let authURL = await vm.fetchTailscaleAuthURL()
        XCTAssertEqual(authURL, "https://login.tailscale.com/a/xxxxxx")
        XCTAssertEqual(vm.tailscaleAuthURL, "https://login.tailscale.com/a/xxxxxx")
        XCTAssertEqual(harness.rpcCalls(for: "tailscale.get_auth_url").first?.timeoutInterval, 30)
    }

    func test_T1_23_C_tailscaleConnectedExitNodesAndSubnets() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeAppsVM(harness: harness)
        defer { vm.stopAllPolling() }
        vm.deactivateTailscaleView()

        harness.injectRawJSON(for: "tailscale.get_status", data: Data(MT3600BEFixtures.tailscaleStatusConnected.utf8))
        let saved = await vm.saveTailscaleConfig(
            TailscaleSetConfigParams(
                enabled: true,
                exitNodeIP: "100.64.0.2",
                runExitNode: false,
                wanEnabled: true,
                lanEnabled: true,
                masq: true
            )
        )

        XCTAssertTrue(saved)
        XCTAssertEqual(vm.tailscaleStatus.connectionState, .connected)
        XCTAssertEqual(vm.tailscaleStatus.loginName, "user@example.com")
        XCTAssertEqual(vm.tailscaleStatus.addressV4, "100.64.0.12")
        XCTAssertEqual(vm.tailscaleExitNodes.first?.ip, "100.64.0.2")
        XCTAssertEqual(vm.tailscaleExitNodes.first?.isMullvad, true)
        XCTAssertEqual(vm.tailscaleConfig.exitNodeIP, "100.64.0.2")
        XCTAssertTrue(vm.tailscaleConfig.lanEnabled)
    }

    func test_T1_23_D_tailscaleAdvertiseExitNodeAndMasq() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeAppsVM(harness: harness)
        defer { vm.stopAllPolling() }
        vm.deactivateTailscaleView()

        await vm.loadTailscale(allowPolling: false)
        let saved = await vm.saveTailscaleConfig(
            TailscaleSetConfigParams(
                enabled: true,
                exitNodeIP: nil,
                runExitNode: true,
                wanEnabled: true,
                lanEnabled: false,
                masq: true
            )
        )

        XCTAssertTrue(saved)
        XCTAssertTrue(vm.tailscaleConfig.runExitNode)
        XCTAssertTrue(vm.tailscaleConfig.masq)
        XCTAssertTrue(vm.tailscaleConfig.wanEnabled)
        XCTAssertFalse(vm.tailscaleConfig.lanEnabled)
    }

    func test_T1_23_E_tailscaleLogout() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, toast, _) = try await makeAppsVM(harness: harness)
        defer { vm.stopAllPolling() }
        vm.deactivateTailscaleView()

        _ = await vm.saveTailscaleConfig(TailscaleSetConfigParams(enabled: true))
        _ = await vm.fetchTailscaleAuthURL()
        XCTAssertNotNil(vm.tailscaleAuthURL)

        let loggedOut = await vm.logoutTailscale()

        XCTAssertTrue(loggedOut)
        XCTAssertNil(vm.tailscaleAuthURL)
        XCTAssertEqual(vm.tailscaleStatus.status, 4)
        XCTAssertEqual(toast.currentToast?.style, .success)
        XCTAssertEqual(harness.rpcCalls(for: "tailscale.logout").first?.timeoutInterval, 30)
    }

    // MARK: - Feature #24: ZeroTier (T1-24-A .. T1-24-E)

    func test_T1_24_A_zerotierStoppedEmptyArrayStatus() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeAppsVM(harness: harness)
        defer { vm.stopAllPolling() }

        await vm.loadZeroTier(allowPolling: false)
        await vm.refreshZeroTierStatus()

        XCTAssertTrue(vm.hasLoadedZeroTier)
        XCTAssertFalse(vm.zeroTierConfig.enabled)
        XCTAssertNil(vm.zeroTierStatus)
        XCTAssertEqual(
            ZeroTierConnectionState(statusCode: vm.zeroTierStatus?.status, enabled: vm.zeroTierConfig.enabled),
            .stopped
        )
    }

    func test_T1_24_B_zerotierJoinNetwork16HexID() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeAppsVM(harness: harness)
        defer { vm.stopAllPolling() }
        vm.deactivateZeroTierView()

        await vm.loadZeroTier(allowPolling: false)
        let saved = await vm.saveZeroTierConfig(
            enabled: true,
            networkID: "8056c2e21c000001",
            lanEnabled: true,
            wanEnabled: false
        )

        XCTAssertTrue(saved)
        XCTAssertTrue(vm.zeroTierConfig.enabled)
        XCTAssertEqual(vm.zeroTierConfig.id, "8056c2e21c000001")
        XCTAssertTrue(vm.zeroTierConfig.lanEnabled)
        XCTAssertEqual(harness.rpcCalls(for: "zerotier.set_config").first?.timeoutInterval, 30)
    }

    func test_T1_24_C_zerotierConnectedStatusMapping() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeAppsVM(harness: harness)
        defer { vm.stopAllPolling() }
        vm.deactivateZeroTierView()

        let saved = await vm.saveZeroTierConfig(
            enabled: true,
            networkID: "8056c2e21c000001",
            lanEnabled: true,
            wanEnabled: false
        )
        XCTAssertTrue(saved)

        XCTAssertEqual(vm.zeroTierStatus?.status, 0)
        XCTAssertEqual(vm.zeroTierStatus?.zerotierIP, "10.147.20.5")
        XCTAssertEqual(
            ZeroTierConnectionState(statusCode: vm.zeroTierStatus?.status, enabled: vm.zeroTierConfig.enabled),
            .online
        )
    }

    func test_T1_24_D_zerotierToggleWANAccess() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeAppsVM(harness: harness)
        defer { vm.stopAllPolling() }
        vm.deactivateZeroTierView()

        _ = await vm.saveZeroTierConfig(enabled: true, networkID: "8056c2e21c000001", lanEnabled: true, wanEnabled: false)
        let updated = await vm.saveZeroTierConfig(enabled: true, networkID: "8056c2e21c000001", lanEnabled: true, wanEnabled: true)

        XCTAssertTrue(updated)
        XCTAssertTrue(vm.zeroTierConfig.wanEnabled)
    }

    func test_T1_24_E_zerotierDisable() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeAppsVM(harness: harness)
        defer { vm.stopAllPolling() }
        vm.deactivateZeroTierView()

        _ = await vm.saveZeroTierConfig(enabled: true, networkID: "8056c2e21c000001", lanEnabled: true, wanEnabled: false)
        let disabled = await vm.saveZeroTierConfig(enabled: false, networkID: "8056c2e21c000001", lanEnabled: true, wanEnabled: false)

        XCTAssertTrue(disabled)
        XCTAssertFalse(vm.zeroTierConfig.enabled)
        XCTAssertNil(vm.zeroTierStatus)
    }

    // MARK: - Feature #25: Network Storage `nas-web` (T1-25-A .. T1-25-E)

    func test_T1_25_A_nasSelectsNasWebNotKsmbd() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, client) = try await makeAppsVM(harness: harness)
        defer { vm.stopAllPolling() }

        let info = try await client.getSystemInfo()
        XCTAssertEqual(info.nasModuleName, "nas-web")

        await vm.loadNAS(module: info.nasModuleName, allowPolling: false)

        XCTAssertTrue(vm.hasLoadedNAS)
        XCTAssertFalse(vm.nasServiceRunning)
        XCTAssertEqual(vm.nasDiskCount, 1)
        XCTAssertTrue(harness.hasRPCCall(module: "nas-web", method: "get_status"))
        XCTAssertFalse(harness.hasRPCCall(module: "ksmbd"))
    }

    func test_T1_25_B_nasStartAndToggleSambaWebDAVDLNA() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeAppsVM(harness: harness)
        defer { vm.stopAllPolling() }
        vm.deactivateNASView()

        await vm.loadNAS(module: "nas-web", allowPolling: false)
        XCTAssertFalse(vm.nasServiceRunning)

        let started = await vm.startNAS(module: "nas-web")
        XCTAssertTrue(started)
        XCTAssertTrue(vm.nasServiceRunning)
        XCTAssertEqual(vm.nasProtos.count, 3)

        var updatedProtos = vm.nasProtos
        for idx in updatedProtos.indices where updatedProtos[idx].name == "webdav" {
            updatedProtos[idx].enable = true
            updatedProtos[idx].port = 8081
        }
        let savedProtos = await vm.saveNASProtoConfig(module: "nas-web", protos: updatedProtos)

        XCTAssertTrue(savedProtos)
        XCTAssertEqual(harness.rpcCalls(for: "nas-web.set_proto_config").first?.timeoutInterval, 30)
        XCTAssertEqual(vm.nasProtos.first(where: { $0.name == "samba" })?.enable, true)
        XCTAssertEqual(vm.nasProtos.first(where: { $0.name == "webdav" })?.enable, true)
        XCTAssertFalse(harness.hasRPCCall(module: "ksmbd"))
    }

    func test_T1_25_C_nasUserCRUD() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeAppsVM(harness: harness)
        defer { vm.stopAllPolling() }
        vm.deactivateNASView()

        _ = await vm.startNAS(module: "nas-web")

        // MT3600BE NAS password validation requires 10-64 characters and >= 2 char classes.
        let added = await vm.addNASUser(module: "nas-web", name: "nasuser", password: "Secret1234")
        XCTAssertTrue(added)
        XCTAssertEqual(vm.nasUsers.map(\.name), ["nasuser"])

        let updated = await vm.updateNASUserPassword(module: "nas-web", name: "nasuser", password: "NewSecret123")
        XCTAssertTrue(updated)
        XCTAssertEqual(vm.nasUsers.first?.password, "NewSecret123")

        let removed = await vm.removeNASUser(module: "nas-web", name: "nasuser")
        XCTAssertTrue(removed)
        XCTAssertTrue(vm.nasUsers.isEmpty)
        XCTAssertFalse(harness.hasRPCCall(module: "ksmbd"))
    }

    func test_T1_25_D_nasDiskListBrowseAndEject() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeAppsVM(harness: harness)
        defer { vm.stopAllPolling() }
        vm.deactivateNASView()

        await vm.loadNAS(module: "nas-web", allowPolling: false)
        XCTAssertEqual(vm.nasDisks.first?.part.first?.devName, "sda")
        XCTAssertEqual(vm.nasDisks.first?.part.first?.mountPath, "/mnt/sda1")

        let rootEntries = await vm.loadNASDirectory(module: "nas-web", path: "")
        XCTAssertEqual(rootEntries.first?.n, "sda1")

        let sda1Entries = await vm.loadNASDirectory(module: "nas-web", path: "/mnt/sda1")
        XCTAssertEqual(sda1Entries.map(\.n), ["Public", "Media"])

        let ejected = await vm.ejectNASDisk(module: "nas-web", devName: "sda")
        XCTAssertTrue(ejected)
        XCTAssertEqual(harness.rpcCalls(for: "nas-web.eject_disk").first?.timeoutInterval, 20)
        XCTAssertTrue(vm.nasDisks.isEmpty)
    }

    func test_T1_25_E_nasShareCRUD() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeAppsVM(harness: harness)
        defer { vm.stopAllPolling() }
        vm.deactivateNASView()

        _ = await vm.startNAS(module: "nas-web")

        let addOK = await vm.addNASShare(
            module: "nas-web",
            params: NASAddShareParams(
                file: "/mnt/sda1/Public",
                proto: "samba",
                shareName: "Public",
                publicAccess: 1,
                publicReadonly: 0,
                users: nil
            )
        )
        XCTAssertTrue(addOK)
        XCTAssertEqual(harness.rpcCalls(for: "nas-web.add_share").first?.timeoutInterval, 35)
        XCTAssertEqual(vm.nasFlattenedShares.first?.shareName, "Public")

        let shareID = try XCTUnwrap(vm.nasShares.first?.shareID)
        let editOK = await vm.updateNASShare(
            module: "nas-web",
            params: NASSetShareParams(
                shareID: shareID,
                file: "/mnt/sda1/Public",
                proto: "samba",
                shareName: "PublicEdited",
                publicAccess: 0,
                publicReadonly: 1,
                users: []
            )
        )
        XCTAssertTrue(editOK)
        XCTAssertEqual(harness.rpcCalls(for: "nas-web.set_share").first?.timeoutInterval, 35)
        XCTAssertEqual(vm.nasFlattenedShares.first?.shareName, "PublicEdited")

        let removeOK = await vm.removeNASShare(module: "nas-web", shareID: shareID, proto: "samba")
        XCTAssertTrue(removeOK)
        XCTAssertTrue(vm.nasShares.isEmpty)
    }

    // MARK: - Feature #26: Dynamic DNS & GoodCloud (T1-26-A .. T1-26-E)

    func test_T1_26_A_ddnsUsesDdnsModuleNeverDynamicdns() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeM3cVM(harness: harness)
        defer { vm.stopAllPolling() }

        await vm.loadDDNS()

        XCTAssertTrue(vm.hasLoadedDDNS)
        XCTAssertEqual(vm.ddnsConfig.deviceID, "xk4cc6a")
        XCTAssertFalse(vm.ddnsConfig.enableDDNS)
        XCTAssertTrue(harness.hasRPCCall(module: "ddns", method: "get_config"))
        XCTAssertFalse(harness.hasRPCCall(module: "dynamicdns"))
    }

    func test_T1_26_B_ddnsEnableAndVerifyDomainStatus() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeM3cVM(harness: harness)
        defer {
            vm.deactivateDDNSView()
            vm.stopAllPolling()
        }

        vm.activateDDNSView()
        await vm.loadDDNS()
        let saved = await vm.saveDDNS(enableDDNS: true)
        XCTAssertTrue(saved)

        await vm.runDDNSTest()

        XCTAssertTrue(vm.ddnsConfig.enableDDNS)
        XCTAssertEqual(vm.ddnsStatus?.status, 0)
        XCTAssertEqual(vm.ddnsStatus?.ddns, "xk4cc6a.glddns.com")
        XCTAssertEqual(vm.ddnsStatus?.ips.first?.ip, ["192.168.1.2"])
        XCTAssertFalse(harness.hasRPCCall(module: "dynamicdns"))
    }

    func test_T1_26_C_goodCloudLoadLogsAndBindURL() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeM3cVM(harness: harness)
        defer {
            vm.deactivateGoodCloudView()
            vm.stopAllPolling()
        }

        vm.activateGoodCloudView()
        await vm.loadGoodCloud()
        let bindResp = await vm.fetchGoodCloudBindURL()

        XCTAssertTrue(vm.hasLoadedGoodCloud)
        XCTAssertEqual(vm.goodCloudConfig.cloudURL, "https://www.goodcloud.xyz")
        XCTAssertEqual(bindResp?.url, "https://www.goodcloud.xyz/#/bind?sn=003b0b3ec279a8b9")
        XCTAssertFalse(vm.goodCloudLogs.isEmpty)
        let logCall = try XCTUnwrap(harness.rpcCalls(for: "logread.get_system_log").first)
        XCTAssertEqual(logCall.paramsDictionary()["module"] as? String, "gl-cloud")
    }

    func test_T1_26_D_goodCloudEnableAndUnbind() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeM3cVM(harness: harness)
        defer {
            vm.deactivateGoodCloudView()
            vm.stopAllPolling()
        }

        vm.activateGoodCloudView()
        await vm.loadGoodCloud()

        let enabled = await vm.saveGoodCloud(enabled: true, serverURL: "https://www.goodcloud.xyz", countryCode: "CN")
        XCTAssertTrue(enabled)
        XCTAssertTrue(vm.goodCloudConfig.cloudEnable)

        let unbound = await vm.unbindGoodCloud()
        XCTAssertTrue(unbound)
        XCTAssertEqual(vm.goodCloudConfig.bindtype, "none")
        XCTAssertNil(vm.goodCloudBindURL)
        XCTAssertEqual(harness.rpcCalls(for: "cloud.unbind").first?.timeoutInterval, 30)
    }

    func test_T1_26_E_ddnsVisibleOnCNCountryCode() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (client, _) = harness.makeClient()
        let store = MockCredentialsStore(
            initial: RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword")
        )
        let appVM = RouterAppViewModel(rpcClient: client, keychain: store, toastManager: ToastManager())

        await appVM.connectAndSave(persistToKeychain: false)

        XCTAssertEqual(appVM.systemInfo?.countryCode, "CN")
        XCTAssertTrue(appVM.visibleDestinations(for: .applications).contains(.dynamicDNS))
    }

    // MARK: - Feature #27: Plugins (opkg), SDK4 Plugins & LuCI Container (T1-27-A .. T1-27-E)

    func test_T1_27_A_pluginsRepoAndListStatus4() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeM3cVM(harness: harness)
        defer {
            vm.deactivatePluginsView()
            vm.stopAllPolling()
        }

        vm.activatePluginsView()
        await vm.loadPlugins()

        XCTAssertTrue(vm.hasLoadedPlugins)
        XCTAssertEqual(vm.repoStatus.countAll, 1)
        XCTAssertEqual(vm.pluginPackages.map(\.name), ["luci-app-upnp"])

        let listCall = try XCTUnwrap(harness.rpcCalls(for: "plugins.get_list").first)
        let params = listCall.paramsDictionary()
        XCTAssertEqual(params["status"] as? Int, 4)
        XCTAssertNil(params["status"] as? String)
    }

    func test_T1_27_B_pluginsUpdateRepoInstallAndRemove180s() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeM3cVM(harness: harness)
        defer {
            vm.deactivatePluginsView()
            vm.stopAllPolling()
        }

        vm.activatePluginsView()
        await vm.loadPlugins()
        await vm.updateRepository()

        let installResp = await vm.installPackage(name: "luci-app-upnp")
        XCTAssertEqual(installResp?.errCode, 0)
        XCTAssertEqual(vm.pluginPackages.first(where: { $0.name == "luci-app-upnp" })?.status, 1)

        let removeResp = await vm.removePackage(name: "luci-app-upnp", force: false)
        XCTAssertEqual(removeResp?.errCode, 0)
        XCTAssertEqual(vm.pluginPackages.first(where: { $0.name == "luci-app-upnp" })?.status, 0)

        XCTAssertEqual(harness.rpcCalls(for: "plugins.update_repository").first?.timeoutInterval, 180)
        XCTAssertEqual(harness.rpcCalls(for: "plugins.install_package").first?.timeoutInterval, 180)
        XCTAssertEqual(harness.rpcCalls(for: "plugins.remove_package").first?.timeoutInterval, 180)
    }

    func test_T1_27_C_sdk4PluginMomoStatusConfigAndRestart() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeM3cVM(harness: harness)
        defer {
            vm.deactivateMomoView()
            vm.stopAllPolling()
        }

        vm.activateMomoView()
        await vm.loadMomo()

        XCTAssertTrue(vm.hasLoadedMomo)
        XCTAssertTrue(vm.momoStatus.running)
        XCTAssertTrue(vm.momoStatus.clashAPI)
        XCTAssertEqual(vm.momoConfig.profiles.first?.label, "default.yaml")
        XCTAssertEqual(vm.momoProxies.groups, ["Proxy"])

        let restarted = await vm.performMomoServiceAction("restart")
        XCTAssertTrue(restarted)
        let serviceCall = try XCTUnwrap(harness.rpcCalls(for: "momo.service").first)
        XCTAssertEqual(serviceCall.paramsDictionary()["action"] as? String, "restart")
    }

    func test_T1_27_D_sdk4PluginAvahiAndUDPRelay() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeM3cVM(harness: harness)
        defer {
            vm.deactivateAvahiView()
            vm.deactivateUDPRelayView()
            vm.stopAllPolling()
        }

        vm.activateAvahiView()
        await vm.loadAvahi()
        XCTAssertTrue(vm.hasLoadedAvahi)
        XCTAssertTrue(vm.avahiStatus.running)
        XCTAssertEqual(vm.avahiStatus.umdns?.installed, true)
        XCTAssertEqual(harness.rpcCalls(for: "avahi-daemon.get_config").first?.timeoutInterval, 65)
        XCTAssertEqual(harness.rpcCalls(for: "avahi-daemon.get_status").first?.timeoutInterval, 65)
        vm.deactivateAvahiView()

        vm.activateUDPRelayView()
        await vm.loadUDPRelay()
        XCTAssertTrue(vm.hasLoadedUDPRelay)
        XCTAssertEqual(vm.udpRelayStatus.metrics?.uptimeSeconds, 13085)
        XCTAssertEqual(vm.udpRelayConfig.settings.rules.first?.name, "LocalSend")
        XCTAssertEqual(vm.udpRelayConfig.settings.rules.first?.port, 53317)
        XCTAssertEqual(harness.rpcCalls(for: "udp-discovery-relay.get_config").first?.timeoutInterval, 30)
        XCTAssertEqual(harness.rpcCalls(for: "udp-discovery-relay.get_status").first?.timeoutInterval, 30)
    }

    func test_T1_27_E_luciPluginLaunchInjectsCookie() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.luciStatus = 2
        let client = try await harness.makeAuthenticatedClient(useHTTPS: true)
        let portalVM = LuCIPortalViewModel(
            rpcClient: client,
            toastManager: ToastManager(),
            initialSubpath: "admin/services/upnp",
            timing: Self.fastLuCITiming
        )
        defer { portalVM.deactivate() }

        portalVM.activate()
        await portalVM.loadStatusAndPortal()

        XCTAssertEqual(portalVM.status, .installed)
        XCTAssertEqual(portalVM.targetURL?.absoluteString, "https://192.168.8.1:8443/cgi-bin/luci/admin/services/upnp")
        XCTAssertTrue(portalVM.cookies.contains(where: { $0.name == "sysauth_https" }))

        let dataStore = WKWebsiteDataStore.nonPersistent()
        await LuCIURLBuilder.injectCookies(portalVM.cookies, into: dataStore.httpCookieStore)
        let storedCookies = await dataStore.httpCookieStore.allCookies()
        XCTAssertTrue(storedCookies.contains(where: { $0.name == "sysauth_https" }))
    }
}
