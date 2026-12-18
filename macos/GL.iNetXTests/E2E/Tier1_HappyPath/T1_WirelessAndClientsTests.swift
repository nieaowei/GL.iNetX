import Foundation
import XCTest
@testable import GL_iNetX

@MainActor
final class T1_WirelessAndClientsTests: XCTestCase {
    private func decodeMT3600BESystemInfo() throws -> SystemInfoResponse {
        try JSONDecoder().decode(SystemInfoResponse.self, from: Data(MT3600BEFixtures.systemGetInfo.utf8))
    }

    private func makeWirelessVM(harness: MockRouterHarness) async throws -> (WirelessViewModel, ToastManager, RPCClient) {
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = WirelessViewModel(
            rpcClient: client,
            toastManager: toast,
            postSaveRefreshDelay: .zero,
            onboardingPollInterval: .milliseconds(5),
            onboardingPollTimeout: .milliseconds(200)
        )
        return (vm, toast, client)
    }

    private func makeClientsVM(harness: MockRouterHarness) async throws -> (ClientsViewModel, ToastManager, RPCClient) {
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = ClientsViewModel(
            rpcClient: client,
            toastManager: toast,
            pollInterval: .seconds(60),
            flowPollInterval: .seconds(60)
        )
        return (vm, toast, client)
    }

    // MARK: - Feature #11: 2.4GHz / 5GHz / Guest / IoT Wi-Fi (T1-11-A..E)

    func test_T1_11_A_wifiLoadConfigWithEmptyBandmode() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeWirelessVM(harness: harness)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadWireless(systemInfo: info)

        XCTAssertNil(vm.wirelessErrorMessage)
        XCTAssertNil(vm.bandMode)
        XCTAssertEqual(vm.wirelessCountry, "CN")
        XCTAssertTrue(vm.dfsSupport)
        XCTAssertEqual(vm.bands.map(\.normalizedBand), ["2g", "5g"])

        let band2G = try XCTUnwrap(vm.bands.first(where: { $0.normalizedBand == "2g" }))
        XCTAssertEqual(band2G.device, "MT7993_1_1")
        XCTAssertEqual(band2G.mainIface?.name, "ra0")
        XCTAssertEqual(band2G.guestIface?.name, "guest2g")
        XCTAssertEqual(band2G.iotIface?.name, "iot2g")

        let band5G = try XCTUnwrap(vm.bands.first(where: { $0.normalizedBand == "5g" }))
        XCTAssertEqual(band5G.device, "MT7993_1_2")
        XCTAssertEqual(band5G.mainIface?.name, "rai0")
        XCTAssertEqual(band5G.guestIface?.name, "guest5g")
        XCTAssertEqual(band5G.iotIface?.name, "iot5g")
        XCTAssertEqual(band5G.channel, 44)
    }

    func test_T1_11_B_wifiGetStatusFiltersHalowS1GAnd6G() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeWirelessVM(harness: harness)
        let info = try decodeMT3600BESystemInfo()

        // Default fixture contains `halow0` (s1g)
        await vm.loadWireless(systemInfo: info)
        XCTAssertEqual(vm.statusItems.count, 2)
        XCTAssertEqual(Set(vm.statusItems.compactMap(\.normalizedBand)), ["2g", "5g"])
        XCTAssertFalse(vm.statusItems.contains { $0.name == "halow0" || $0.normalizedBand == "s1g" })

        // Also verify 6g + s1g are both filtered out
        harness.injectRawJSON(for: "wifi.get_status", data: Data(MT3600BEFixtures.wifiStatusWith6GAndS1G.utf8))
        await vm.refreshWirelessStatusOnly()
        XCTAssertEqual(vm.statusItems.count, 2)
        XCTAssertEqual(Set(vm.statusItems.compactMap(\.normalizedBand)), ["2g", "5g"])
        XCTAssertFalse(vm.statusItems.contains { $0.normalizedBand == "6g" || $0.normalizedBand == "s1g" })

        let band5G = try XCTUnwrap(vm.bands.first(where: { $0.normalizedBand == "5g" }))
        let status5G = try XCTUnwrap(vm.statusItem(for: band5G))
        XCTAssertEqual(status5G.channel, 44)
        XCTAssertEqual(status5G.stateTitle, L10n.Wireless.ready)
    }

    func test_T1_11_C_wifiSaveMain5GConfig60sTimeout() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, toast, _) = try await makeWirelessVM(harness: harness)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadWireless(systemInfo: info)
        let band5G = try XCTUnwrap(vm.bands.first(where: { $0.normalizedBand == "5g" }))
        let rai0 = try XCTUnwrap(band5G.mainIface)

        let ifaceSaved = await vm.saveIfaceConfig(
            iface: rai0,
            enabled: true,
            ssid: "MT3600BE-5G-Pro",
            encryption: "sae-mixed",
            key: "NewPass1234",
            hidden: false,
            randomBssid: true
        )
        XCTAssertTrue(ifaceSaved)
        XCTAssertEqual(toast.currentToast?.style, .success)

        let reloaded5G = try XCTUnwrap(vm.bands.first(where: { $0.normalizedBand == "5g" }))
        vm.updateDraft(for: reloaded5G) { draft in
            draft.hwmode = "11ax/be"
            draft.htmode = "20"
            draft.channel = 149
        }
        let radioSaved = await vm.saveBandRadioSettings(band: reloaded5G)
        XCTAssertTrue(radioSaved)

        let setCalls = harness.rpcCalls(for: "wifi.set_config")
        XCTAssertEqual(setCalls.count, 2)
        XCTAssertTrue(setCalls.allSatisfy { $0.timeoutInterval == 60.0 })

        await vm.loadWireless(systemInfo: info)
        let final5G = try XCTUnwrap(vm.bands.first(where: { $0.normalizedBand == "5g" }))
        XCTAssertEqual(final5G.mainIface?.ssid, "MT3600BE-5G-Pro")
        XCTAssertEqual(final5G.mainIface?.encryption, "sae-mixed")
        XCTAssertEqual(final5G.htmode, "20")
        XCTAssertEqual(final5G.channel, 149)
    }

    func test_T1_11_D_wifiSaveGuestAndIoTInterfaces() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeWirelessVM(harness: harness)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadWireless(systemInfo: info)
        let band2G = try XCTUnwrap(vm.bands.first(where: { $0.normalizedBand == "2g" }))
        let guest2G = try XCTUnwrap(band2G.guestIface)
        let iot2G = try XCTUnwrap(band2G.iotIface)

        let guestOK = await vm.saveIfaceConfig(
            iface: guest2G,
            enabled: true,
            ssid: "MT3600BE-Guest-New",
            encryption: "psk2",
            key: "guestpass123",
            hidden: false,
            randomBssid: true
        )
        XCTAssertTrue(guestOK)

        let iotOK = await vm.toggleIfaceEnabled(iface: iot2G, enabled: true)
        XCTAssertTrue(iotOK)

        await vm.loadWireless(systemInfo: info)
        let reloaded2G = try XCTUnwrap(vm.bands.first(where: { $0.normalizedBand == "2g" }))
        XCTAssertEqual(reloaded2G.guestIface?.enabled, true)
        XCTAssertEqual(reloaded2G.guestIface?.ssid, "MT3600BE-Guest-New")
        XCTAssertEqual(reloaded2G.iotIface?.enabled, true)
    }

    func test_T1_11_E_wifiEnvironmentIndoorOutdoor() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeWirelessVM(harness: harness)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadWireless(systemInfo: info)
        XCTAssertEqual(vm.useEnvironment, 0)

        let indoorOK = await vm.saveEnvironmentConfig(1)
        XCTAssertTrue(indoorOK)
        XCTAssertEqual(vm.useEnvironment, 1)

        await vm.loadWireless(systemInfo: info)
        XCTAssertEqual(vm.useEnvironment, 1)

        let outdoorOK = await vm.saveEnvironmentConfig(0)
        XCTAssertTrue(outdoorOK)
        XCTAssertEqual(vm.useEnvironment, 0)
    }

    // MARK: - Feature #12: Wi-Fi 7 MLO mld0 (T1-12-A..E)

    func test_T1_12_A_mloLoadConfigDualBand() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeWirelessVM(harness: harness)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadWireless(systemInfo: info)

        let mlo = try XCTUnwrap(vm.mloResult)
        XCTAssertEqual(mlo.supportedMT3600BEBands, ["2g", "5g"])
        XCTAssertEqual(mlo.primaryIface?.name, "mld0")
        XCTAssertEqual(vm.mloDraft.isInitialized, true)
        XCTAssertEqual(vm.mloDraft.mloEnable, true)
        XCTAssertEqual(vm.mloDraft.selectedBands, ["2g", "5g"])
        XCTAssertEqual(vm.mloDraft.ssid, "Nekilc-MLO")
        XCTAssertEqual(vm.mloDraft.encryption, "sae-mixed")
    }

    func test_T1_12_B_mloSaveSSIDAndEncryption20sTimeout() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, toast, _) = try await makeWirelessVM(harness: harness)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadWireless(systemInfo: info)
        vm.mloDraft.ssid = "MT3600BE-MLO"
        vm.mloDraft.encryption = "sae"
        vm.mloDraft.key = "mlopass1234"
        vm.mloDraft.hidden = true

        let saved = await vm.saveMLOConfig()
        XCTAssertTrue(saved)
        XCTAssertEqual(toast.currentToast?.style, .success)

        let setCall = try XCTUnwrap(harness.rpcCalls(for: "wifi.set_mlo_config").last)
        XCTAssertGreaterThanOrEqual(setCall.timeoutInterval, 20.0)

        await vm.loadWireless(systemInfo: info)
        XCTAssertEqual(vm.mloResult?.primaryIface?.ssid, "MT3600BE-MLO")
        XCTAssertEqual(vm.mloResult?.primaryIface?.encryption, "sae")
        XCTAssertEqual(vm.mloResult?.primaryIface?.hidden, true)
    }

    func test_T1_12_C_mloToggleDisableAndReEnable() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeWirelessVM(harness: harness)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadWireless(systemInfo: info)
        XCTAssertEqual(vm.mloResult?.primaryIface?.mloEnable, true)

        let disabled = await vm.toggleMLOEnabled(false)
        XCTAssertTrue(disabled)
        XCTAssertEqual(vm.mloResult?.primaryIface?.mloEnable, false)
        XCTAssertEqual(vm.mloDraft.mloEnable, false)

        let reEnabled = await vm.toggleMLOEnabled(true)
        XCTAssertTrue(reEnabled)
        XCTAssertEqual(vm.mloResult?.primaryIface?.mloEnable, true)
        XCTAssertEqual(vm.mloDraft.mloEnable, true)
    }

    func test_T1_12_D_mloGatedBySoftwareFeatureMLO() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, client) = try await makeWirelessVM(harness: harness)

        // When software_feature.mlo == true
        let mloOnInfo = try decodeMT3600BESystemInfo()
        XCTAssertTrue(mloOnInfo.supportsMLO)
        await vm.loadWireless(systemInfo: mloOnInfo)
        XCTAssertNotNil(vm.mloResult)

        // When software_feature.mlo == false
        let mloOffInfo = SystemInfoResponse(
            model: "mt3600be",
            softwareFeature: SoftwareFeature(mlo: false)
        )
        XCTAssertFalse(mloOffInfo.supportsMLO)
        await vm.loadWireless(systemInfo: mloOffInfo)
        XCTAssertNil(vm.mloResult)

        // Verify RouterAppViewModel carries the gated flag using MockCredentialsStore (no Keychain)
        harness.setSystemInfoJSON(#"{"model":"mt3600be","country_code":"CN","software_feature":{"mlo":false}}"#)
        let appVM = RouterAppViewModel(rpcClient: client, keychain: MockCredentialsStore(), toastManager: ToastManager())
        appVM.host = "192.168.8.1"
        appVM.username = "root"
        appVM.password = "goodpassword"
        await appVM.connectAndSave(persistToKeychain: false)
        XCTAssertEqual(appVM.systemInfo?.supportsMLO, false)
    }

    func test_T1_12_E_mloRandomBSSIDToggle() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeWirelessVM(harness: harness)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadWireless(systemInfo: info)
        XCTAssertTrue(vm.mloDraft.randomBssid)

        vm.mloDraft.randomBssid = false
        let saved = await vm.saveMLOConfig()
        XCTAssertTrue(saved)

        await vm.loadWireless(systemInfo: info)
        XCTAssertEqual(vm.mloResult?.primaryIface?.randomBssid, false)
        XCTAssertFalse(vm.mloDraft.randomBssid)
    }

    // MARK: - Feature #13: EasyMesh (T1-13-A..E)

    func test_T1_13_A_meshLoadControllerConfigAndTopology() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeWirelessVM(harness: harness)

        _ = await vm.saveMeshConfig(enabled: true, mode: .controller)
        await vm.loadEasyMesh()

        XCTAssertNil(vm.meshErrorMessage)
        XCTAssertFalse(vm.isMeshGracefullyDisabled)
        XCTAssertEqual(vm.meshConfig?.enabled, true)
        XCTAssertEqual(vm.meshConfig?.normalizedMode, .controller)
        XCTAssertEqual(vm.meshConnectionStatus?.cntrMac, "94:83:C4:F4:CC:6A")
        XCTAssertEqual(vm.meshTopologyRoot?.mac, "94:83:C4:F4:CC:6A")
        XCTAssertEqual(vm.flattenedTopologyNodes.count, 2)
        XCTAssertEqual(vm.flattenedTopologyNodes.last?.node.mac, "94:83:C4:AA:BB:CC")
    }

    func test_T1_13_B_meshEnableController() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, toast, _) = try await makeWirelessVM(harness: harness)

        await vm.loadEasyMesh()
        XCTAssertEqual(vm.meshConfig?.enabled, false)
        XCTAssertTrue(vm.isMeshGracefullyDisabled)

        let resp = await vm.saveMeshConfig(enabled: true, mode: .controller)
        XCTAssertEqual(resp?.ip, "192.168.8.1")
        XCTAssertEqual(vm.lastMeshResetIP, "192.168.8.1")
        XCTAssertEqual(vm.meshConfig?.enabled, true)
        XCTAssertNotNil(vm.meshTopologyRoot)
        XCTAssertEqual(toast.currentToast?.style, .success)

        let calls = harness.rpcCalls(for: "mesh.set_config")
        XCTAssertEqual(calls.last?.paramsDictionary()["enabled"] as? Bool, true)
        XCTAssertEqual(calls.last?.paramsDictionary()["mode"] as? String, "controller")
    }

    func test_T1_13_C_meshOnboardScanAndAddNode() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeWirelessVM(harness: harness)

        _ = await vm.saveMeshConfig(enabled: true, mode: .controller)
        await vm.runOnboardingScanLoop()

        XCTAssertEqual(vm.onboardingScanStatus, "succ")
        XCTAssertEqual(vm.onboardingScannedNodes.first?.mac, "94:83:C4:AA:BB:CC")

        let added = await vm.addNodes(macs: ["94:83:C4:DD:EE:FF"])
        XCTAssertTrue(added)

        let addCall = try XCTUnwrap(harness.rpcCalls(for: "mesh.add_nodes").last)
        XCTAssertEqual(addCall.timeoutInterval, 180.0)
        XCTAssertTrue(vm.flattenedTopologyNodes.contains { $0.node.mac == "94:83:C4:DD:EE:FF" })
    }

    func test_T1_13_D_meshRenameAndLEDNodeOpt() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeWirelessVM(harness: harness)

        _ = await vm.saveMeshConfig(enabled: true, mode: .controller)

        let renamed = await vm.setNodeName(mac: "94:83:C4:AA:BB:CC", name: "Study")
        XCTAssertTrue(renamed)

        let ledOff = await vm.setNodeLED(mac: "94:83:C4:AA:BB:CC", enabled: false)
        XCTAssertTrue(ledOff)

        let agent = try XCTUnwrap(vm.flattenedTopologyNodes.first(where: { $0.node.mac == "94:83:C4:AA:BB:CC" })?.node)
        XCTAssertEqual(agent.nodeName, "Study")
        XCTAssertEqual(agent.ledEnabled, false)
        XCTAssertTrue(harness.hasRPCCall(module: "mesh", method: "set_node_name"))
        XCTAssertTrue(harness.hasRPCCall(module: "mesh", method: "node_opt"))
    }

    func test_T1_13_E_meshRebootAndRemoveNode() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeWirelessVM(harness: harness)

        _ = await vm.saveMeshConfig(enabled: true, mode: .controller)
        XCTAssertTrue(vm.flattenedTopologyNodes.contains { $0.node.mac == "94:83:C4:AA:BB:CC" })

        let rebooted = await vm.rebootNodes(macs: ["94:83:C4:AA:BB:CC"])
        XCTAssertTrue(rebooted)
        XCTAssertTrue(harness.hasRPCCall(module: "mesh", method: "reboot_nodes"))

        let removed = await vm.removeNodes(macs: ["94:83:C4:AA:BB:CC"])
        XCTAssertTrue(removed)
        let removeCall = try XCTUnwrap(harness.rpcCalls(for: "mesh.remove_nodes").last)
        XCTAssertEqual(removeCall.timeoutInterval, 30.0)
        XCTAssertFalse(vm.flattenedTopologyNodes.contains { $0.node.mac == "94:83:C4:AA:BB:CC" })
    }

    // MARK: - Feature #14: Client List & Live Traffic (T1-14-A..E)

    func test_T1_14_A_clientsLoadMLOStringTotalTraffic() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeClientsVM(harness: harness)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadClients(systemInfo: info)

        XCTAssertNil(vm.clientsErrorMessage)
        XCTAssertTrue(vm.hasLoadedClients)
        XCTAssertEqual(vm.onlineClients.count, 1)
        XCTAssertEqual(vm.offlineClients.count, 1)

        let iphone = try XCTUnwrap(vm.onlineClients.first(where: { $0.normalizedMAC == "C2:29:68:50:6D:14" }))
        XCTAssertEqual(iphone.totalTx.value, 130_789_795)
        XCTAssertEqual(iphone.totalRx.value, 143_653_574)
        XCTAssertEqual(iphone.iface, "mld")
    }

    func test_T1_14_B_clientsEditAliasAndIconClass() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, toast, _) = try await makeClientsVM(harness: harness)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadClients(systemInfo: info)
        let saved = await vm.updateClientInfo(
            mac: "C2:29:68:50:6D:14",
            alias: "Studio Mac",
            deviceClass: .computer,
            systemInfo: info
        )

        XCTAssertTrue(saved)
        XCTAssertEqual(toast.currentToast?.style, .success)
        let updated = try XCTUnwrap(vm.onlineClients.first(where: { $0.normalizedMAC == "C2:29:68:50:6D:14" }))
        XCTAssertEqual(updated.alias, "Studio Mac")
        XCTAssertEqual(updated.resolvedDeviceClass, .computer)
    }

    func test_T1_14_C_clientsRemoveOfflineSingleAndAll() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeClientsVM(harness: harness)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadClients(systemInfo: info)
        XCTAssertEqual(vm.offlineClients.count, 1)

        await vm.removeOfflineClient(mac: "A0:CE:C8:ED:35:69", systemInfo: info)
        XCTAssertTrue(vm.offlineClients.isEmpty)
        XCTAssertEqual(vm.onlineClients.count, 1)

        // Now test clearAllOfflineClients sends wildcard FF:FF:FF:FF:FF:FF while preserving online clients
        await vm.clearAllOfflineClients(systemInfo: info)
        let clearCall = try XCTUnwrap(harness.rpcCalls(for: "clients.remove_offline").last)
        XCTAssertEqual(clearCall.paramsDictionary()["mac"] as? String, "FF:FF:FF:FF:FF:FF")
        XCTAssertEqual(vm.onlineClients.count, 1)
    }

    func test_T1_14_D_clientsCleanTrafficAndAutoRemoveOffline() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeClientsVM(harness: harness)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadClients(systemInfo: info)
        await vm.cleanTraffic(systemInfo: info)

        let iphone = try XCTUnwrap(vm.onlineClients.first(where: { $0.normalizedMAC == "C2:29:68:50:6D:14" }))
        XCTAssertEqual(iphone.totalTx.value, 0)
        XCTAssertEqual(iphone.totalRx.value, 0)

        await vm.setAutoRemoveOffline(true, systemInfo: info)
        XCTAssertTrue(vm.clientsStatus.autoRemoveOffline)
        XCTAssertTrue(harness.hasRPCCall(module: "clients", method: "set_cache_offline"))
    }

    func test_T1_14_E_clientsNumericInt64TotalTrafficCompatibility() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.injectRawJSON(for: "clients.get_list", data: Data(MT3600BEFixtures.clientsListNumericTraffic.utf8))
        let (vm, _, _) = try await makeClientsVM(harness: harness)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadClients(systemInfo: info)

        let iphone = try XCTUnwrap(vm.onlineClients.first(where: { $0.normalizedMAC == "C2:29:68:50:6D:14" }))
        XCTAssertEqual(iphone.totalTx.value, 130_789_795)
        XCTAssertEqual(iphone.totalRx.value, 143_653_574)
        XCTAssertEqual(iphone.iface, "mld")
    }

    // MARK: - Feature #15: Speed Limit, Block/Allow, Static Bind, Client VPN (T1-15-A..E)

    func test_T1_15_A_clientsSetAndRemoveSpeedLimit() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.setNetNATEnabled(false)
        let (vm, _, _) = try await makeClientsVM(harness: harness)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadClients(systemInfo: info)
        let limited = await vm.setSpeedLimit(
            mac: "C2:29:68:50:6D:14",
            downloadKBps: 2048,
            uploadKBps: 512,
            systemInfo: info
        )
        XCTAssertTrue(limited)

        let setCall = try XCTUnwrap(harness.rpcCalls(for: "qos.set_speed_limit_rule").last)
        XCTAssertEqual(setCall.timeoutInterval, 30.0)
        let limitedClient = try XCTUnwrap(vm.onlineClients.first(where: { $0.normalizedMAC == "C2:29:68:50:6D:14" }))
        XCTAssertEqual(limitedClient.limitRx.value, 2048)
        XCTAssertEqual(limitedClient.limitTx.value, 512)

        let cleared = await vm.removeSpeedLimit(mac: "C2:29:68:50:6D:14", systemInfo: info)
        XCTAssertTrue(cleared)
        let remCall = try XCTUnwrap(harness.rpcCalls(for: "qos.remove_speed_limit_rule").last)
        XCTAssertEqual(remCall.timeoutInterval, 30.0)
        let unlimitedClient = try XCTUnwrap(vm.onlineClients.first(where: { $0.normalizedMAC == "C2:29:68:50:6D:14" }))
        XCTAssertEqual(unlimitedClient.limitRx.value, 0)
        XCTAssertEqual(unlimitedClient.limitTx.value, 0)
    }

    func test_T1_15_B_clientsBlockListOmittedArraysToPopulated() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeClientsVM(harness: harness)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadClients(systemInfo: info)
        XCTAssertEqual(vm.accessControlConfig.resolvedMode, .black)
        XCTAssertTrue(vm.accessControlConfig.blackMac.isEmpty)
        XCTAssertTrue(vm.accessControlConfig.whiteMac.isEmpty)

        let iphone = try XCTUnwrap(vm.onlineClients.first(where: { $0.normalizedMAC == "C2:29:68:50:6D:14" }))
        await vm.toggleClientAccess(client: iphone, enabled: true, systemInfo: info)
        XCTAssertTrue(vm.accessControlConfig.blackMac.contains("C2:29:68:50:6D:14"))
        XCTAssertTrue(vm.isAccessBlocked(client: iphone))

        await vm.toggleClientAccess(client: iphone, enabled: false, systemInfo: info)
        XCTAssertFalse(vm.accessControlConfig.blackMac.contains("C2:29:68:50:6D:14"))
        XCTAssertFalse(vm.isAccessBlocked(client: iphone))
    }

    func test_T1_15_C_clientsSwitchWhiteListMode() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeClientsVM(harness: harness)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadClients(systemInfo: info)
        let saved = await vm.saveAccessControlConfig(
            mode: .white,
            macs: ["C2:29:68:50:6D:14"],
            systemInfo: info
        )

        XCTAssertTrue(saved)
        XCTAssertEqual(vm.accessControlConfig.resolvedMode, .white)
        XCTAssertEqual(vm.accessControlConfig.whiteMac, ["C2:29:68:50:6D:14"])
    }

    func test_T1_15_D_clientsStaticDHCPBind() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeClientsVM(harness: harness)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadClients(systemInfo: info)
        let added = await vm.addStaticBind(
            name: "iPhone",
            mac: "C2:29:68:50:6D:14",
            ip: "192.168.8.50",
            hostname: "iPhone",
            oneClick: false,
            systemInfo: info
        )

        XCTAssertTrue(added)
        XCTAssertTrue(harness.hasRPCCall(module: "vlan_subnet", method: "add_static_bind"))
        XCTAssertTrue(vm.staticBindEntries.contains {
            $0.normalizedMAC == "C2:29:68:50:6D:14" && $0.ip == "192.168.8.50"
        })
    }

    func test_T1_15_E_clientsPerMACVPNUsingStatusAndAssign() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeClientsVM(harness: harness)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadClients(systemInfo: info)
        XCTAssertEqual(vm.vpnUsingStatuses["C2:29:68:50:6D:14"]?.usingState, .notUse)

        let assigned = await vm.setClientVPNTunnels(
            mac: "C2:29:68:50:6D:14",
            tunnelIDs: [ClientsFlexibleID(1)],
            systemInfo: info
        )
        XCTAssertTrue(assigned)
        XCTAssertEqual(vm.vpnUsingStatuses["C2:29:68:50:6D:14"]?.usingState, .using)

        let setCall = try XCTUnwrap(harness.rpcCalls(for: "vpn-client.set_single_mac").last)
        XCTAssertEqual(setCall.paramsDictionary()["tunnel_id_list"] as? [Int], [1])
    }

    // MARK: - Feature #16: Flow Stats, Content Protection, Parental Control (T1-16-A..E)

    func test_T1_16_A_flowStatsEnableAndLoadTopApps() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeClientsVM(harness: harness)
        let info = try decodeMT3600BESystemInfo()

        let activated = await vm.enableDPIBaseService(service: .flowStatistics, systemInfo: info)
        XCTAssertTrue(activated)
        let enableCall = try XCTUnwrap(harness.rpcCalls(for: "dpi.enable_dpi_base_service").last)
        XCTAssertEqual(enableCall.timeoutInterval, 60.0)

        let ruleSaved = await vm.saveFlowStatisticsRule(enable: true, timeframe: .day, systemInfo: info)
        XCTAssertTrue(ruleSaved)

        XCTAssertTrue(vm.isDPIActivated)
        XCTAssertEqual(vm.topAppStats.maxBytes.value, 1_048_576)
        XCTAssertEqual(vm.topAppStats.topApps.first?.label, "YouTube")
        XCTAssertEqual(vm.topAppStats.others?.total.value, 1500)
        XCTAssertEqual(vm.flowStats.applications.first?.applicationName, "youtube")
    }

    func test_T1_16_B_flowStatsClearStatistics() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeClientsVM(harness: harness)
        let info = try decodeMT3600BESystemInfo()

        _ = await vm.enableDPIBaseService(service: .flowStatistics, systemInfo: info)
        XCTAssertEqual(vm.topAppStats.topApps.count, 1)

        await vm.clearFlowStatistics(systemInfo: info)

        XCTAssertTrue(harness.hasRPCCall(module: "flow_statistics", method: "clear_statistics"))
        XCTAssertTrue(vm.topAppStats.topApps.isEmpty)
        XCTAssertTrue(vm.flowStats.applications.isEmpty)
    }

    func test_T1_16_C_contentProtectionLoadAndSave() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeClientsVM(harness: harness)
        let info = try decodeMT3600BESystemInfo()

        let activated = await vm.enableDPIBaseService(service: .contentProtection, systemInfo: info)
        XCTAssertTrue(activated)
        XCTAssertEqual(vm.contentProtectionCategories.count, 1)
        XCTAssertFalse(vm.contentProtectionConfig.enable)

        let saved = await vm.saveContentProtection(
            enable: true,
            categories: ["adult", "gambling"],
            apps: ["tiktok"],
            domainText: "badsite.example.com",
            systemInfo: info
        )
        XCTAssertTrue(saved)
        XCTAssertTrue(vm.contentProtectionConfig.enable)
        XCTAssertEqual(Set(vm.contentProtectionConfig.categoryList), ["adult", "gambling"])
        XCTAssertEqual(vm.contentProtectionConfig.domainList, ["badsite.example.com"])

        let setCall = try XCTUnwrap(harness.rpcCalls(for: "dpi.set_content_protection").last)
        XCTAssertEqual(setCall.paramsDictionary()["app_list"] as? [String], ["tiktok"])
    }

    func test_T1_16_D_parentalControlAppListDirectArray() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (vm, _, _) = try await makeClientsVM(harness: harness)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadParentalControl(systemInfo: info)

        XCTAssertTrue(vm.hasLoadedParentalControl)
        XCTAssertNil(vm.parentalControlErrorMessage)
        XCTAssertEqual(vm.parentalAppCategories.count, 1)
        XCTAssertEqual(vm.parentalAppCategories.first?.categoryName, "Video")
        XCTAssertEqual(vm.parentalAppCategories.first?.apps.map(\.name), ["youtube", "tiktok"])
    }

    func test_T1_16_E_parentalControlAddEditRemoveGroup() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.setNetNATEnabled(false)
        let (vm, _, _) = try await makeClientsVM(harness: harness)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadParentalControl(systemInfo: info)
        let enabledOK = await vm.setParentalControlEnabled(true, systemInfo: info)
        XCTAssertTrue(enabledOK)
        XCTAssertTrue(vm.parentalControlConfig.enable)

        var draft = ClientsViewModel.ParentalGroupDraft()
        draft.name = "Kids"
        draft.enabled = true
        draft.selectedMACs = ["C2:29:68:50:6D:14"]
        draft.selectedCategories = ["adult"]
        draft.selectedApps = ["tiktok"]
        draft.blacklistText = "example.com"
        draft.schedulesEnabled = true
        draft.scheduleMode = .everyday
        draft.everydaySchedule = ParentalScheduleEntry(week: 0, enabled: true, begin: "22:00", end: "07:00")

        let added = await vm.addParentalControlGroup(draft, systemInfo: info)
        XCTAssertTrue(added)
        XCTAssertEqual(vm.parentalControlConfig.groups.count, 1)
        let group = try XCTUnwrap(vm.parentalControlConfig.groups.first)
        XCTAssertEqual(group.name, "Kids")
        XCTAssertEqual(group.schedulesDays, "everyday")

        draft.name = "Teens"
        draft.blacklistText = "example.com\ngames.example.org"
        let updated = await vm.updateParentalControlGroup(id: group.groupID, draft: draft, systemInfo: info)
        XCTAssertTrue(updated)
        XCTAssertEqual(vm.parentalControlConfig.groups.first?.name, "Teens")
        XCTAssertEqual(vm.parentalControlConfig.groups.first?.blacklist, ["example.com", "games.example.org"])

        await vm.removeParentalControlGroup(id: group.groupID, systemInfo: info)
        XCTAssertTrue(vm.parentalControlConfig.groups.isEmpty)
    }
}
