import Foundation
import XCTest
@testable import GL_iNetX

@MainActor
final class T2_WirelessAndClientsTests: XCTestCase {
    private func decodeMT3600BESystemInfo() throws -> SystemInfoResponse {
        try JSONDecoder().decode(SystemInfoResponse.self, from: Data(MT3600BEFixtures.systemGetInfo.utf8))
    }

    private func makeFastWirelessVM(
        client: RPCClient,
        toast: ToastManager = ToastManager(),
        onboardingPollInterval: Duration = .milliseconds(5),
        onboardingPollTimeout: Duration = .milliseconds(50)
    ) -> WirelessViewModel {
        WirelessViewModel(
            rpcClient: client,
            toastManager: toast,
            postSaveRefreshDelay: .zero,
            onboardingPollInterval: onboardingPollInterval,
            onboardingPollTimeout: onboardingPollTimeout
        )
    }

    private func makeFastClientsVM(
        client: RPCClient,
        toast: ToastManager = ToastManager()
    ) -> ClientsViewModel {
        ClientsViewModel(
            rpcClient: client,
            toastManager: toast,
            pollInterval: .seconds(60),
            flowPollInterval: .seconds(60)
        )
    }

    // MARK: - Feature #11: 2.4GHz / 5GHz / Guest / IoT Wi-Fi Boundary & Errors (T2-11-A..E)

    func test_T2_11_A_wifiSSIDLength0OrOver32Bytes() async throws {
        XCTAssertNotNil(WifiValidation.validateSSID(""))
        let utf8Over32 = "一二三四五六七八九十一" // 11 CJK chars = 33 UTF-8 bytes
        XCTAssertEqual(utf8Over32.utf8.count, 33)
        XCTAssertNotNil(WifiValidation.validateSSID(utf8Over32))
        XCTAssertNil(WifiValidation.validateSSID("12345678901234567890123456789012"))

        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastWirelessVM(client: client, toast: toast)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadWireless(systemInfo: info)
        let iface = try XCTUnwrap(vm.bands.first?.mainIface)
        harness.clearRecordedCalls()

        let emptyOK = await vm.saveIfaceConfig(
            iface: iface,
            enabled: true,
            ssid: "",
            encryption: "sae-mixed",
            key: "testpass1234",
            hidden: false,
            randomBssid: true
        )
        XCTAssertFalse(emptyOK)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(harness.rpcCalls(for: "wifi.set_config").isEmpty)

        let over32OK = await vm.saveIfaceConfig(
            iface: iface,
            enabled: true,
            ssid: utf8Over32,
            encryption: "sae-mixed",
            key: "testpass1234",
            hidden: false,
            randomBssid: true
        )
        XCTAssertFalse(over32OK)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(harness.rpcCalls(for: "wifi.set_config").isEmpty)
    }

    func test_T2_11_B_wifiWPAKeyLength7Or64() async throws {
        XCTAssertNotNil(WifiValidation.validateKey("1234567", encryption: "sae-mixed"))
        XCTAssertNotNil(WifiValidation.validateKey(String(repeating: "a", count: 64), encryption: "sae-mixed"))
        XCTAssertNotNil(WifiValidation.validateKey("中文密码1234", encryption: "psk2"))
        XCTAssertNil(WifiValidation.validateKey("12345678", encryption: "sae-mixed"))
        XCTAssertNil(WifiValidation.validateKey(String(repeating: "a", count: 63), encryption: "sae-mixed"))

        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastWirelessVM(client: client, toast: toast)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadWireless(systemInfo: info)
        let iface = try XCTUnwrap(vm.bands.first?.mainIface)
        harness.clearRecordedCalls()

        let shortOK = await vm.saveIfaceConfig(
            iface: iface,
            enabled: true,
            ssid: "ValidSSID",
            encryption: "sae-mixed",
            key: "1234567",
            hidden: false,
            randomBssid: true
        )
        XCTAssertFalse(shortOK)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(harness.rpcCalls(for: "wifi.set_config").isEmpty)

        let long64OK = await vm.saveIfaceConfig(
            iface: iface,
            enabled: true,
            ssid: "ValidSSID",
            encryption: "sae-mixed",
            key: String(repeating: "a", count: 64),
            hidden: false,
            randomBssid: true
        )
        XCTAssertFalse(long64OK)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(harness.rpcCalls(for: "wifi.set_config").isEmpty)
    }

    func test_T2_11_C_wifiSetConfigTimeout60s() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastWirelessVM(client: client, toast: toast)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadWireless(systemInfo: info)
        let band = try XCTUnwrap(vm.bands.first(where: { $0.normalizedBand == "5g" }))
        harness.clearRecordedCalls()
        harness.injectTransportError(for: "wifi.set_config", error: URLError(.timedOut))

        let ok = await vm.saveBandRadioSettings(band: band)

        XCTAssertFalse(ok)
        XCTAssertFalse(vm.isSavingWireless)
        XCTAssertEqual(toast.currentToast?.style, .error)
        let call = try XCTUnwrap(harness.rpcCalls(for: "wifi.set_config").last)
        XCTAssertEqual(call.timeoutInterval, 60.0)
    }

    func test_T2_11_D_wifiBandmodeObjectVsArrayDecoding() throws {
        let emptyArrayResp = try JSONDecoder().decode(
            WifiGetConfigResponse.self,
            from: Data(MT3600BEFixtures.wifiConfigBandmodeEmpty.utf8)
        )
        XCTAssertNil(emptyArrayResp.bandmode)
        XCTAssertEqual(emptyArrayResp.res.count, 2)

        let objectResp = try JSONDecoder().decode(
            WifiGetConfigResponse.self,
            from: Data(MT3600BEFixtures.wifiConfigBandmodeObject.utf8)
        )
        XCTAssertEqual(objectResp.bandmode?.useband, "5g")
        XCTAssertEqual(objectResp.bandmode?.usemode, "auto")
    }

    func test_T2_11_E_wifiStatusFilters6GAndS1GAlways() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.injectRawJSON(for: "wifi.get_status", data: Data(MT3600BEFixtures.wifiStatusWith6GAndS1G.utf8))
        let client = try await harness.makeAuthenticatedClient()
        let vm = makeFastWirelessVM(client: client)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadWireless(systemInfo: info)

        let bands = vm.statusItems.compactMap(\.normalizedBand)
        XCTAssertEqual(Set(bands), Set(["2g", "5g"]))
        XCTAssertFalse(bands.contains("6g"))
        XCTAssertFalse(bands.contains("s1g"))
        XCTAssertFalse(vm.statusItems.contains { $0.name == "halow0" })
    }

    // MARK: - Feature #12: Wi-Fi 7 MLO Boundary & Errors (T2-12-A..E)

    func test_T2_12_A_mloEmptyBandSelectionRejected() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastWirelessVM(client: client, toast: toast)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadWireless(systemInfo: info)
        harness.clearRecordedCalls()

        vm.mloDraft.mloEnable = true
        vm.mloDraft.selectedBands = []
        let emptyOK = await vm.saveMLOConfig()
        XCTAssertFalse(emptyOK)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(harness.rpcCalls(for: "wifi.set_mlo_config").isEmpty)

        vm.mloDraft.selectedBands = ["5g"]
        let singleBandOK = await vm.saveMLOConfig()
        XCTAssertFalse(singleBandOK)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(harness.rpcCalls(for: "wifi.set_mlo_config").isEmpty)
    }

    func test_T2_12_B_mloWeakEncryptionRejected() async throws {
        // Validate SAE/WPA3 key enforcement and router-side rejection on weak/unsupported MLO encryption
        XCTAssertNotNil(WifiValidation.validateKey("short", encryption: "sae"))
        XCTAssertNotNil(WifiValidation.validateKey(String(repeating: "a", count: 64), encryption: "sae"))
        XCTAssertNil(WifiValidation.validateKey("ValidPass123", encryption: "sae-mixed"))

        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastWirelessVM(client: client, toast: toast)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadWireless(systemInfo: info)
        harness.injectAPIError(for: "wifi.set_mlo_config", errCode: -1, errMsg: "Unsupported MLO encryption")

        vm.mloDraft.mloEnable = true
        vm.mloDraft.selectedBands = ["2g", "5g"]
        vm.mloDraft.encryption = "none"
        vm.mloDraft.key = ""

        let ok = await vm.saveMLOConfig()
        XCTAssertFalse(ok)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertFalse(vm.isSavingWireless)
    }

    func test_T2_12_C_mloKeyBoundary7And64Chars() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastWirelessVM(client: client, toast: toast)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadWireless(systemInfo: info)
        harness.clearRecordedCalls()

        vm.mloDraft.mloEnable = true
        vm.mloDraft.selectedBands = ["2g", "5g"]
        vm.mloDraft.ssid = "MT3600BE-MLO"
        vm.mloDraft.encryption = "sae-mixed"
        vm.mloDraft.key = "1234567"

        let shortOK = await vm.saveMLOConfig()
        XCTAssertFalse(shortOK)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(harness.rpcCalls(for: "wifi.set_mlo_config").isEmpty)

        vm.mloDraft.key = String(repeating: "f", count: 64)
        let long64OK = await vm.saveMLOConfig()
        XCTAssertFalse(long64OK)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(harness.rpcCalls(for: "wifi.set_mlo_config").isEmpty)
    }

    func test_T2_12_D_mloSetConfigErrCode() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastWirelessVM(client: client, toast: toast)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadWireless(systemInfo: info)
        let initialSSID = vm.mloResult?.primaryIface?.ssid
        harness.injectAPIError(for: "wifi.set_mlo_config", errCode: -1, errMsg: "MLO apply error")

        vm.mloDraft.ssid = "Unsaved-MLO"
        let ok = await vm.saveMLOConfig()

        XCTAssertFalse(ok)
        XCTAssertFalse(vm.isSavingWireless)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertEqual(vm.mloResult?.primaryIface?.ssid, initialSSID)
    }

    func test_T2_12_E_mloEmptyIfacesArray() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.injectRawJSON(for: "wifi.get_mlo_config", data: Data(MT3600BEFixtures.wifiMLOConfigEmpty.utf8))
        let client = try await harness.makeAuthenticatedClient()
        let vm = makeFastWirelessVM(client: client)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadWireless(systemInfo: info)

        XCTAssertNil(vm.wirelessErrorMessage)
        XCTAssertNotNil(vm.mloResult)
        XCTAssertNil(vm.mloResult?.primaryIface)
        XCTAssertTrue(vm.mloResult?.mloBandsupport.isEmpty == true)
    }

    // MARK: - Feature #13: EasyMesh Boundary & Errors (T2-13-A..E)

    func test_T2_13_A_meshDisabledErr20026001() async throws {
        XCTAssertTrue(WirelessViewModel.isMeshDisabledError(RPCError.apiError(code: 20026001, message: "common error")))
        XCTAssertTrue(WirelessViewModel.isMeshDisabledError(RPCError.apiError(code: 20026007, message: "not enabled")))
        XCTAssertTrue(WirelessViewModel.isMeshOperationInProgressError(RPCError.apiError(code: 20026021, message: "busy")))

        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.injectRawJSON(for: "mesh.get_config", data: Data(MT3600BEFixtures.meshConfigEnabled.utf8))
        harness.injectRawJSON(for: "mesh.get_connection_status", data: Data(MT3600BEFixtures.meshConnectionStatusDisabledErr.utf8))
        let client = try await harness.makeAuthenticatedClient()
        let vm = makeFastWirelessVM(client: client)

        await vm.loadEasyMesh()

        XCTAssertTrue(vm.meshDisabledErrorObserved)
        XCTAssertNil(vm.meshConnectionStatus)
        XCTAssertNil(vm.meshErrorMessage)
    }

    func test_T2_13_B_meshTopologyFailed20026012() async throws {
        XCTAssertTrue(WirelessViewModel.isMeshDisabledError(RPCError.apiError(code: 20026012, message: "failed to get mesh topology")))

        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.injectRawJSON(for: "mesh.get_config", data: Data(MT3600BEFixtures.meshConfigEnabled.utf8))
        harness.injectRawJSON(for: "mesh.get_topology", data: Data(MT3600BEFixtures.meshTopologyDisabledErr.utf8))
        let client = try await harness.makeAuthenticatedClient()
        let vm = makeFastWirelessVM(client: client)

        await vm.loadEasyMesh()

        XCTAssertTrue(vm.meshDisabledErrorObserved)
        XCTAssertNil(vm.meshTopologyRoot)
        XCTAssertTrue(vm.flattenedTopologyNodes.isEmpty)
        XCTAssertNil(vm.meshErrorMessage)
    }

    func test_T2_13_C_meshOnboardScanTimeoutOrNoNodes() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.injectRawJSON(for: "mesh.get_onbd_scan_status", data: Data(MT3600BEFixtures.meshOnboardScanEmpty.utf8))
        let client = try await harness.makeAuthenticatedClient()
        let vm = makeFastWirelessVM(
            client: client,
            onboardingPollInterval: .milliseconds(5),
            onboardingPollTimeout: .milliseconds(30)
        )

        await vm.runOnboardingScanLoop()
        XCTAssertEqual(vm.onboardingScanStatus, "succ")
        XCTAssertTrue(vm.onboardingScannedNodes.isEmpty)
        XCTAssertFalse(vm.isScanningOnboarding)

        // Timeout when scan remains in "scanning" past onboardingPollTimeout
        harness.injectRawJSON(
            for: "mesh.get_onbd_scan_status",
            data: Data(#"{"status":"scanning","nodes":[]}"#.utf8)
        )
        await vm.runOnboardingScanLoop()
        XCTAssertEqual(vm.onboardingScanStatus, "timeout")
        XCTAssertNotNil(vm.onboardingErrorMessage)
        XCTAssertFalse(vm.isScanningOnboarding)
    }

    func test_T2_13_D_meshRenameEmptyOrLongName() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastWirelessVM(client: client, toast: toast)

        let emptyOK = await vm.setNodeName(mac: "94:83:C4:AA:BB:CC", name: "   ")
        XCTAssertFalse(emptyOK)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(harness.rpcCalls(for: "mesh.set_node_name").isEmpty)

        let over32 = "一二三四五六七八九十一" // 33 bytes
        let longOK = await vm.setNodeName(mac: "94:83:C4:AA:BB:CC", name: over32)
        XCTAssertFalse(longOK)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(harness.rpcCalls(for: "mesh.set_node_name").isEmpty)
    }

    func test_T2_13_E_meshAddNodesEmptyMacList() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastWirelessVM(client: client, toast: toast)

        let emptyOK = await vm.addNodes(macs: [])
        XCTAssertFalse(emptyOK)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(harness.rpcCalls(for: "mesh.add_nodes").isEmpty)

        let whitespaceOK = await vm.addNodes(macs: ["   ", ""])
        XCTAssertFalse(whitespaceOK)
        XCTAssertTrue(harness.rpcCalls(for: "mesh.add_nodes").isEmpty)
    }

    // MARK: - Feature #14: Client List & Live Traffic Boundary & Errors (T2-14-A..E)

    func test_T2_14_A_clientsEmptyListAndMalformedNumericTraffic() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.injectRawJSON(for: "clients.get_list", data: Data(MT3600BEFixtures.clientsListEmpty.utf8))
        let client = try await harness.makeAuthenticatedClient()
        let vm = makeFastClientsVM(client: client)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadClients(systemInfo: info)
        XCTAssertNil(vm.clientsErrorMessage)
        XCTAssertTrue(vm.onlineClients.isEmpty)
        XCTAssertTrue(vm.offlineClients.isEmpty)

        // Direct FlexibleInt64 rejects non-numeric string "abc"
        XCTAssertThrowsError(try JSONDecoder().decode(FlexibleInt64.self, from: Data(#""abc""#.utf8)))

        // ClientInfo tolerantly falls back "abc" traffic to 0 without failing list decode
        let malformedClientJSON = #"{"clients":[{"mac":"C2:29:68:50:6D:14","ip":"192.168.8.104","name":"iPhone","online":true,"total_tx":"abc","total_rx":"xyz"}]}"#
        harness.injectRawJSON(for: "clients.get_list", data: Data(malformedClientJSON.utf8))
        await vm.loadClients(systemInfo: info)
        XCTAssertNil(vm.clientsErrorMessage)
        XCTAssertEqual(vm.onlineClients.count, 1)
        XCTAssertEqual(vm.onlineClients.first?.totalTx.value, 0)
        XCTAssertEqual(vm.onlineClients.first?.totalRx.value, 0)
    }

    func test_T2_14_B_clientsAliasOver32CharsOrForbiddenQuotesComma() async throws {
        XCTAssertNotNil(ClientsValidation.validateAlias(String(repeating: "A", count: 33)))
        XCTAssertNotNil(ClientsValidation.validateAlias("Home,PC"))
        XCTAssertNotNil(ClientsValidation.validateAlias("My\"Phone"))
        XCTAssertNil(ClientsValidation.validateAlias(String(repeating: "A", count: 32)))

        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastClientsVM(client: client, toast: toast)
        let info = try decodeMT3600BESystemInfo()

        for badAlias in [String(repeating: "A", count: 33), "Home,PC", "My\"Phone"] {
            let ok = await vm.updateClientInfo(
                mac: "C2:29:68:50:6D:14",
                alias: badAlias,
                deviceClass: .phone,
                systemInfo: info
            )
            XCTAssertFalse(ok)
            XCTAssertEqual(toast.currentToast?.style, .error)
        }
        XCTAssertTrue(harness.rpcCalls(for: "clients.set_info").isEmpty)
    }

    func test_T2_14_C_clientsEmptyIPOnOfflineCableClient() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let vm = makeFastClientsVM(client: client)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadClients(systemInfo: info)

        XCTAssertNil(vm.clientsErrorMessage)
        XCTAssertEqual(vm.offlineClients.count, 1)
        let offline = try XCTUnwrap(vm.offlineClients.first)
        XCTAssertEqual(offline.name, "NekilcMBP")
        XCTAssertEqual(offline.ip, "")
        XCTAssertTrue(offline.ipv6.isEmpty)
        XCTAssertEqual(offline.briefIP, "")
        XCTAssertFalse(offline.online)
    }

    func test_T2_14_D_clientsRemoveOfflineError() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastClientsVM(client: client, toast: toast)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadClients(systemInfo: info)
        XCTAssertEqual(vm.offlineClients.count, 1)

        harness.injectAPIError(for: "clients.remove_offline", errCode: -1, errMsg: "Cannot remove client")
        await vm.removeOfflineClient(mac: "A0:CE:C8:ED:35:69", systemInfo: info)

        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertEqual(vm.offlineClients.count, 1)
    }

    func test_T2_14_E_clientsSpecialCharsInDeviceName() async throws {
        let specialName = "<script>alert(1)</script> 🚀 中文设备"
        let json = """
        {
          "clients": [
            {
              "mac": "C2:29:68:50:6D:14",
              "ip": "192.168.8.104",
              "ipv6": [],
              "name": "<script>alert(1)</script> 🚀 中文设备",
              "alias": "",
              "type": 1,
              "online": true,
              "blocked": false,
              "remote": false,
              "tx": 100,
              "rx": 200,
              "limit_tx": 0,
              "limit_rx": 0,
              "total_tx": "1000",
              "total_rx": "2000"
            }
          ]
        }
        """
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.injectRawJSON(for: "clients.get_list", data: Data(json.utf8))
        let client = try await harness.makeAuthenticatedClient()
        let vm = makeFastClientsVM(client: client)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadClients(systemInfo: info)
        XCTAssertEqual(vm.onlineClients.first?.name, specialName)
        XCTAssertEqual(vm.onlineClients.first?.displayName, specialName)
    }

    // MARK: - Feature #15: Speed Limit, Block, Bind, Client VPN Boundary & Errors (T2-15-A..E)

    func test_T2_15_A_speedLimitNegativeOrExtremeValue() async throws {
        XCTAssertNotNil(ClientsValidation.validateSpeedLimitInput("-1").error)
        XCTAssertNotNil(ClientsValidation.validateSpeedLimitInput("\(ClientsValidation.maxSpeedLimitKBps + 1)").error)
        XCTAssertEqual(ClientsValidation.validateSpeedLimitInput("0").value, 0)

        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastClientsVM(client: client, toast: toast)
        let info = try decodeMT3600BESystemInfo()

        // Negative or exceeding maxSpeedLimitKBps rejected client-side
        let negOK = await vm.setSpeedLimit(
            mac: "C2:29:68:50:6D:14",
            downloadKBps: -1,
            uploadKBps: 500,
            systemInfo: info
        )
        XCTAssertFalse(negOK)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(harness.rpcCalls(for: "qos.set_speed_limit_rule").isEmpty)

        let extremeOK = await vm.setSpeedLimit(
            mac: "C2:29:68:50:6D:14",
            downloadKBps: ClientsValidation.maxSpeedLimitKBps + 1,
            uploadKBps: 500,
            systemInfo: info
        )
        XCTAssertFalse(extremeOK)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(harness.rpcCalls(for: "qos.set_speed_limit_rule").isEmpty)

        // When NetNat is active in system.get_status, speed limit is blocked by conflict
        await vm.loadClients(systemInfo: info)
        XCTAssertFalse(vm.isSpeedLimitAvailable())
        let conflictOK = await vm.setSpeedLimit(
            mac: "C2:29:68:50:6D:14",
            downloadKBps: 1024,
            uploadKBps: 512,
            systemInfo: info
        )
        XCTAssertFalse(conflictOK)
        XCTAssertTrue(harness.rpcCalls(for: "qos.set_speed_limit_rule").isEmpty)
    }

    func test_T2_15_B_blackWhiteListMax1000MACsExceeded() async throws {
        let macs1001: [String] = (0..<1001).map { idx in
            let hi = (idx >> 8) & 0xFF
            let lo = idx & 0xFF
            return String(format: "00:11:22:33:%02X:%02X", hi, lo)
        }

        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastClientsVM(client: client, toast: toast)
        let info = try decodeMT3600BESystemInfo()

        let ok = await vm.saveAccessControlConfig(mode: .black, macs: macs1001, systemInfo: info)
        XCTAssertFalse(ok)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(toast.currentToast?.message.contains("1000") == true)
        XCTAssertTrue(harness.rpcCalls(for: "black_white_list.set_config").isEmpty)

        // Self MAC guard in black & white modes
        let selfMAC = "AA:BB:CC:DD:EE:01"
        XCTAssertNotNil(ClientsValidation.validateAccessControlList(mode: .black, macs: [selfMAC], selfMAC: selfMAC))
        XCTAssertNotNil(ClientsValidation.validateAccessControlList(mode: .white, macs: ["AA:BB:CC:DD:EE:02"], selfMAC: selfMAC))
    }

    func test_T2_15_C_staticBindErrorsMinus21Minus22Minus23() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastClientsVM(client: client, toast: toast)
        let info = try decodeMT3600BESystemInfo()

        for code in [-21, -22, -23] {
            harness.injectAPIError(for: "vlan_subnet.add_static_bind", errCode: code, errMsg: "Bind error \(code)")
            let ok = await vm.addStaticBind(
                name: "TestNAS",
                mac: "C2:29:68:50:6D:14",
                ip: "192.168.8.50",
                hostname: "test-nas",
                oneClick: false,
                systemInfo: info
            )
            XCTAssertFalse(ok)
            XCTAssertEqual(toast.currentToast?.style, .error)
            XCTAssertEqual(toast.currentToast?.message, ClientsErrorMapper.mapStaticBindCode(code))
        }
    }

    func test_T2_15_D_staticBindInvalidIPOrMACFormat() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastClientsVM(client: client, toast: toast)
        let info = try decodeMT3600BESystemInfo()

        let badMACOK = await vm.addStaticBind(
            name: "NAS",
            mac: "ZZ:ZZ",
            ip: "192.168.8.50",
            hostname: "nas",
            oneClick: false,
            systemInfo: info
        )
        XCTAssertFalse(badMACOK)
        XCTAssertEqual(toast.currentToast?.style, .error)

        let badIPOK = await vm.addStaticBind(
            name: "NAS",
            mac: "C2:29:68:50:6D:14",
            ip: "999.1.1.1",
            hostname: "nas",
            oneClick: false,
            systemInfo: info
        )
        XCTAssertFalse(badIPOK)
        XCTAssertEqual(toast.currentToast?.style, .error)

        let badNameOK = await vm.addStaticBind(
            name: "Bad,Name",
            mac: "C2:29:68:50:6D:14",
            ip: "192.168.8.50",
            hostname: "nas",
            oneClick: false,
            systemInfo: info
        )
        XCTAssertFalse(badNameOK)
        XCTAssertTrue(harness.rpcCalls(for: "vlan_subnet.add_static_bind").isEmpty)
    }

    func test_T2_15_E_vpnUsingStatusEmptyArray() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.injectRawJSON(
            for: "vpn-client.get_vpn_using_status",
            data: Data(MT3600BEFixtures.vpnUsingStatusEmptyArray.utf8)
        )
        let client = try await harness.makeAuthenticatedClient()
        let vm = makeFastClientsVM(client: client)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadClients(systemInfo: info)

        XCTAssertTrue(vm.hasLoadedClients)
        XCTAssertNil(vm.clientsErrorMessage)
        XCTAssertTrue(vm.vpnUsingStatuses.isEmpty)
    }

    // MARK: - Feature #16: Flow Stats, Content Protection & Parental Control Boundary & Errors (T2-16-A..E)

    func test_T2_16_A_flowStatsDisabledReturnsEmptyArray() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let vm = makeFastClientsVM(client: client)
        let info = try decodeMT3600BESystemInfo()

        // When DPI is not activated (dpi_info.status == 0), ViewModel exits early cleanly
        await vm.loadFlowStatistics(systemInfo: info)
        XCTAssertFalse(vm.isDPIActivated)
        XCTAssertTrue(vm.hasLoadedFlowStats)
        XCTAssertNil(vm.flowErrorMessage)
        XCTAssertTrue(harness.rpcCalls(for: "flow_statistics.get_top_app_flow_statistics").isEmpty)

        // When DPI is activated but top apps returns `[]` (Live Finding #15), EmptyArrayOrObject decodes cleanly
        harness.setDPIActivated(true)
        harness.injectRawJSON(
            for: "flow_statistics.get_top_app_flow_statistics",
            data: Data(MT3600BEFixtures.flowStatsTopAppsEmpty.utf8)
        )
        await vm.loadFlowStatistics(systemInfo: info)

        XCTAssertTrue(vm.isDPIActivated)
        XCTAssertNil(vm.flowErrorMessage)
        XCTAssertTrue(vm.topAppStats.topApps.isEmpty)
    }

    func test_T2_16_B_dpiEnableBaseServiceNonZeroStatus() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.injectRawJSON(
            for: "dpi.enable_dpi_base_service",
            data: Data(MT3600BEFixtures.dpiEnableServiceErrorMinus3.utf8)
        )
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastClientsVM(client: client, toast: toast)
        let info = try decodeMT3600BESystemInfo()

        let ok = await vm.enableDPIBaseService(service: .flowStatistics, systemInfo: info)

        XCTAssertFalse(ok)
        XCTAssertFalse(vm.isActivatingDPI)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertEqual(toast.currentToast?.message, ClientsErrorMapper.mapDPIEnableStatus(-3))
    }

    func test_T2_16_C_contentProtectionInvalidDomain() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastClientsVM(client: client, toast: toast)
        let info = try decodeMT3600BESystemInfo()

        let invalidDomainOK = await vm.saveContentProtection(
            enable: true,
            categories: [],
            apps: [],
            domainText: "not a domain!",
            systemInfo: info
        )
        XCTAssertFalse(invalidDomainOK)
        XCTAssertEqual(toast.currentToast?.style, .error)

        let forbiddenIPOK = await vm.saveContentProtection(
            enable: true,
            categories: [],
            apps: [],
            domainText: "127.0.0.1",
            systemInfo: info
        )
        XCTAssertFalse(forbiddenIPOK)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(harness.rpcCalls(for: "dpi.set_content_protection").isEmpty)
    }

    func test_T2_16_D_parentalControlGroupEmptyMACsOrOver128() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastClientsVM(client: client, toast: toast)
        let info = try decodeMT3600BESystemInfo()

        var emptyDraft = ClientsViewModel.ParentalGroupDraft()
        emptyDraft.name = "Kids"
        emptyDraft.selectedMACs = []
        let emptyOK = await vm.addParentalControlGroup(emptyDraft, systemInfo: info)
        XCTAssertFalse(emptyOK)
        XCTAssertEqual(toast.currentToast?.style, .error)

        var over128Draft = ClientsViewModel.ParentalGroupDraft()
        over128Draft.name = "LargeGroup"
        over128Draft.selectedMACs = Set((0..<129).map { idx in
            String(format: "00:11:22:33:%02X:%02X", (idx >> 8) & 0xFF, idx & 0xFF)
        })
        let over128OK = await vm.addParentalControlGroup(over128Draft, systemInfo: info)
        XCTAssertFalse(over128OK)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(harness.rpcCalls(for: "parental-control.add_group").isEmpty)
    }

    func test_T2_16_E_parentalControlInvalidScheduleTime() async throws {
        XCTAssertFalse(ClientsValidation.isValidScheduleTime("25:99"))
        XCTAssertFalse(ClientsValidation.isValidScheduleTime("24:00"))
        XCTAssertTrue(ClientsValidation.isValidScheduleTime("23:59"))

        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastClientsVM(client: client, toast: toast)
        let info = try decodeMT3600BESystemInfo()

        var draft = ClientsViewModel.ParentalGroupDraft()
        draft.name = "Kids"
        draft.selectedMACs = ["C2:29:68:50:6D:14"]
        draft.schedulesEnabled = true
        draft.scheduleMode = .everyday
        draft.everydaySchedule = ParentalScheduleEntry(week: 0, enabled: true, begin: "25:99", end: "07:00")

        let ok = await vm.addParentalControlGroup(draft, systemInfo: info)
        XCTAssertFalse(ok)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(harness.rpcCalls(for: "parental-control.add_group").isEmpty)
    }
}
