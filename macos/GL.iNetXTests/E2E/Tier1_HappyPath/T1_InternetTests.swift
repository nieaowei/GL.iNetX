import Foundation
import XCTest
@testable import GL_iNetX

@MainActor
final class T1_InternetTests: XCTestCase {
    private func decodeMT3600BESystemInfo() throws -> SystemInfoResponse {
        try JSONDecoder().decode(SystemInfoResponse.self, from: Data(MT3600BEFixtures.systemGetInfo.utf8))
    }

    // MARK: - Feature #5: Ethernet WAN / WAN2 / USBWAN (T1-05-A..E)

    func test_T1_05_A_cableLoadWANAndWAN2Status() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())
        let info = try decodeMT3600BESystemInfo()

        await vm.loadInternetAccess(systemInfo: info)

        XCTAssertNil(vm.errorMessage)
        XCTAssertEqual(vm.cableConfigs[.wan]?.protocolType, "dhcp")
        XCTAssertEqual(vm.cableStatus?.status, 1)
        XCTAssertEqual(vm.cableStatus?.secondwan?.status, 3)
        XCTAssertEqual(vm.cableCheckStates[.wan]?.cableInserted, true)
    }

    func test_T1_05_B_cableSavePPPoEWithVLANAndMTU() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadInternetAccess(systemInfo: info)
        vm.cableProtocol = .pppoe
        vm.pppoeUsername = "pppoe_user"
        vm.pppoePassword = "pppoe_pass"
        vm.cableVlanID = "10"
        vm.cableMTU = "1492"

        await vm.saveCableConfig()

        XCTAssertEqual(toast.currentToast?.style, .success)
        XCTAssertEqual(vm.cableConfigs[.wan]?.protocolType, "pppoe")
        XCTAssertEqual(vm.cableConfigs[.wan]?.vlanid?.value, 10)
        XCTAssertEqual(vm.cableConfigs[.wan]?.mtu?.value, 1492)

        await vm.loadInternetAccess(systemInfo: info)
        XCTAssertEqual(vm.cableProtocol, .pppoe)
        XCTAssertEqual(vm.pppoeUsername, "pppoe_user")
        XCTAssertEqual(vm.cableVlanID, "10")
        XCTAssertEqual(vm.cableMTU, "1492")
    }

    func test_T1_05_C_cableSaveStaticIPv4() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())
        let info = try decodeMT3600BESystemInfo()

        await vm.loadInternetAccess(systemInfo: info)
        vm.cableProtocol = .staticIP
        vm.staticIPv4 = "192.168.1.50"
        vm.staticNetmask = "255.255.255.0"
        vm.staticGateway = "192.168.1.1"
        vm.staticDNS1 = "1.1.1.1"
        vm.staticDNS2 = "8.8.8.8"

        await vm.saveCableConfig()

        let setCall = try XCTUnwrap(harness.rpcCalls(for: "cable.set_config").last)
        let params = setCall.paramsDictionary()
        XCTAssertEqual(params["protocol"] as? String, "static")
        let ipv4 = try XCTUnwrap(params["ipv4"] as? [String: Any])
        XCTAssertEqual(ipv4["ip"] as? String, "192.168.1.50")
        XCTAssertEqual(ipv4["gateway"] as? String, "192.168.1.1")
        XCTAssertEqual(vm.cableConfigs[.wan]?.ipv4?.ip, "192.168.1.50")
        XCTAssertEqual(vm.cableConfigs[.wan]?.ipv4?.dns, ["1.1.1.1", "8.8.8.8"])
    }

    func test_T1_05_D_cableWANProtoDetect() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())

        vm.cableProtocol = .pppoe
        await vm.detectWANProtocol()

        XCTAssertEqual(vm.protoDetectResult?.suggestProto, "dhcp")
        XCTAssertEqual(vm.protoDetectResult?.internet, true)
        XCTAssertEqual(vm.cableProtocol, .dhcp)
    }

    func test_T1_05_E_cableUSBWANStatusUnsupportedGraceful() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())
        let info = try decodeMT3600BESystemInfo()

        await vm.loadInternetAccess(systemInfo: info)

        XCTAssertNil(vm.errorMessage)
        XCTAssertEqual(vm.cableStatus?.status, 1)
        XCTAssertEqual(vm.cableStatus?.usbwan?.errCode, -4)
        XCTAssertEqual(vm.cableStatus?.usbwan?.isSupported, false)
        XCTAssertFalse(vm.visibleCableWANs(systemInfo: info).contains(.usbwan))
        let usbGetCalls = harness.rpcCalls(for: "cable.get_config").filter {
            ($0.paramsDictionary()["usbwan"] as? Bool) == true
        }
        XCTAssertTrue(usbGetCalls.isEmpty)
    }

    // MARK: - Feature #6: Wi-Fi Repeater (WISP) (T1-06-A..E)

    func test_T1_06_A_repeaterLoadConfigAndSavedAPs() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())
        let info = try decodeMT3600BESystemInfo()

        await vm.loadInternetAccess(systemInfo: info)

        XCTAssertEqual(vm.repeaterConfig?.auto, true)
        XCTAssertEqual(vm.repeaterConfig?.dfsSupport, true)
        XCTAssertEqual(vm.repeaterConfig?.macaddr, "92:83:c4:f4:cc:6d")
        XCTAssertTrue(vm.repeaterSavedAPs.isEmpty)
    }

    func test_T1_06_B_repeaterScanAPList() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())

        await vm.scanRepeater(refresh: true)

        XCTAssertEqual(vm.repeaterScanAPs.count, 3)
        let upstream = try XCTUnwrap(vm.repeaterScanAPs.first(where: { $0.ssid == "UpstreamWiFi" }))
        XCTAssertEqual(upstream.bssid, "AA:BB:CC:11:22:33")
        XCTAssertEqual(upstream.channel, 36)
        XCTAssertEqual(upstream.band, "5g")
        XCTAssertEqual(upstream.signal, -52)
        XCTAssertEqual(upstream.securityMode, .psk)

        let openAP = try XCTUnwrap(vm.repeaterScanAPs.first(where: { $0.ssid == "CafeOpen" }))
        XCTAssertEqual(openAP.securityMode, .open)
    }

    func test_T1_06_C_repeaterConnectWithRemember() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())

        await vm.scanRepeater(refresh: true)
        let ap = try XCTUnwrap(vm.repeaterScanAPs.first(where: { $0.ssid == "UpstreamWiFi" }))
        vm.prepareConnectSheet(for: ap)
        vm.connectKey = "secret1234"
        vm.connectRemember = true

        let connected = await vm.connectRepeaterFromForm()
        XCTAssertTrue(connected)
        XCTAssertEqual(vm.repeaterStatus?.state, 2)
        XCTAssertEqual(vm.repeaterStatus?.ssid, "UpstreamWiFi")
        XCTAssertTrue(vm.repeaterSavedAPs.contains { $0.ssid == "UpstreamWiFi" })
    }

    func test_T1_06_D_repeaterDisconnectAndRemoveSavedAP() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())

        await vm.scanRepeater(refresh: true)
        let ap = try XCTUnwrap(vm.repeaterScanAPs.first(where: { $0.ssid == "UpstreamWiFi" }))
        vm.prepareConnectSheet(for: ap)
        vm.connectKey = "secret1234"
        vm.connectRemember = true
        let connected = await vm.connectRepeaterFromForm()
        XCTAssertTrue(connected)
        XCTAssertEqual(vm.repeaterSavedAPs.count, 1)

        await vm.disconnectRepeater()
        XCTAssertEqual(vm.repeaterStatus?.state, 0)
        XCTAssertTrue(harness.hasRPCCall(module: "repeater", method: "disconnect"))

        await vm.removeSavedAP(ssid: "UpstreamWiFi")
        XCTAssertTrue(vm.repeaterSavedAPs.isEmpty)
        XCTAssertTrue(harness.hasRPCCall(module: "repeater", method: "remove_saved_ap"))
    }

    func test_T1_06_E_repeaterSaveLockBandAndChannelPrompt() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())
        let info = try decodeMT3600BESystemInfo()

        await vm.loadInternetAccess(systemInfo: info)
        vm.repeaterLockBand = "5g"
        await vm.saveRepeaterConfig()
        await vm.setChannelPrompt(chanPromptEn: false, popupPromptEn: true)

        await vm.loadInternetAccess(systemInfo: info)
        XCTAssertEqual(vm.repeaterConfig?.lockBand, "5g")
        XCTAssertEqual(vm.repeaterChannelPrompt?.chanPromptEn, false)
        XCTAssertEqual(vm.repeaterChannelPrompt?.popupPromptEn, true)
    }

    // MARK: - Feature #7: USB Tethering (T1-07-A..E)

    func test_T1_07_A_tetheringEmptyArrayConfig() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.setTetheringUnconfigured(true)
        let client = try await harness.makeAuthenticatedClient()
        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())
        let info = try decodeMT3600BESystemInfo()

        await vm.loadInternetAccess(systemInfo: info)

        XCTAssertNil(vm.errorMessage)
        XCTAssertNil(vm.tetheringConfig)
        XCTAssertEqual(vm.tetheringStatus?.status, 0)
    }

    func test_T1_07_B_tetheringPopulatedConfigAndDevice() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.setTetheringUnconfigured(false)
        harness.injectRawJSON(
            for: "tethering.get_status",
            data: Data(#"{"status":0,"devices":[{"device":"usb0","use":false,"type":1}]}"#.utf8)
        )
        let client = try await harness.makeAuthenticatedClient()
        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())
        let info = try decodeMT3600BESystemInfo()

        await vm.loadInternetAccess(systemInfo: info)

        XCTAssertEqual(vm.tetheringStatus?.devices.map(\.device), ["usb0"])
        XCTAssertEqual(vm.tetheringSelectedDevice, "usb0")
        XCTAssertEqual(vm.tetheringConfig?.device, "usb0")
        XCTAssertEqual(vm.tetheringConfig?.ttl?.value, 64)
        XCTAssertEqual(vm.tetheringConfig?.mtu?.value, 1500)
    }

    func test_T1_07_C_tetheringConnectWithTTLAndMTU() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())
        let info = try decodeMT3600BESystemInfo()

        await vm.loadInternetAccess(systemInfo: info)
        vm.tetheringSelectedDevice = "usb0"
        vm.tetheringTTL = "65"
        vm.tetheringMTU = "1480"

        await vm.connectTethering()

        XCTAssertEqual(vm.tetheringStatus?.status, 1)
        XCTAssertEqual(vm.tetheringConfig?.ttl?.value, 65)
        XCTAssertEqual(vm.tetheringConfig?.mtu?.value, 1480)
    }

    func test_T1_07_D_tetheringDisconnect() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())

        vm.tetheringSelectedDevice = "usb0"
        await vm.connectTethering()
        XCTAssertEqual(vm.tetheringStatus?.status, 1)

        await vm.disconnectTethering()
        XCTAssertEqual(vm.tetheringStatus?.status, 0)
        XCTAssertTrue(harness.hasRPCCall(module: "tethering", method: "disconnect"))
    }

    func test_T1_07_E_tetheringIPv6TTLAndGatewayDecode() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.setTetheringUnconfigured(false)
        harness.injectRawJSON(for: "tethering.get_status", data: Data(MT3600BEFixtures.tetheringStatusConnected.utf8))
        let client = try await harness.makeAuthenticatedClient()
        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())
        let info = try decodeMT3600BESystemInfo()

        await vm.loadInternetAccess(systemInfo: info)

        XCTAssertEqual(vm.tetheringStatus?.status, 1)
        XCTAssertEqual(vm.tetheringStatus?.ipv4?.ip, "172.20.10.2")
        XCTAssertEqual(vm.tetheringStatus?.ipv4?.gateway, "172.20.10.1")
        XCTAssertEqual(vm.tetheringStatus?.ipv6?.ip, "fe80::1234")
        XCTAssertEqual(vm.tetheringConfig?.ttlIPv6?.value, 64)
    }

    // MARK: - Feature #8: USB Cellular Dongle (Conditional) (T1-08-A..E)

    func test_T1_08_A_modemHiddenWhenNoUSBDongle() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())
        let info = try decodeMT3600BESystemInfo()

        await vm.loadInternetAccess(systemInfo: info)

        XCTAssertTrue(vm.isModemSectionSupported(systemInfo: info))
        XCTAssertTrue(vm.attachedUSBModems.isEmpty)
        XCTAssertFalse(vm.shouldShowUSBModemSection)

        let simoInfo = SystemInfoResponse(
            model: "mt3600be",
            hardwareFeature: HardwareFeature(usb: "1-1,2-1", buildInModem: "", simo: true)
        )
        XCTAssertFalse(vm.isModemSectionSupported(systemInfo: simoInfo))
    }

    func test_T1_08_B_modemShownWhenUSBDongleAttached() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.setUSBModemAttached(true)
        let client = try await harness.makeAuthenticatedClient()
        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())
        let info = try decodeMT3600BESystemInfo()

        await vm.loadInternetAccess(systemInfo: info)

        XCTAssertTrue(vm.shouldShowUSBModemSection)
        XCTAssertEqual(vm.selectedModemBus, "1-1")
        XCTAssertEqual(vm.selectedModemSlot, 1)
        XCTAssertEqual(vm.modemFormAPN, "cmnet")
    }

    func test_T1_08_C_modemSaveSIMAPNAndConnect() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.setUSBModemAttached(true)
        let client = try await harness.makeAuthenticatedClient()
        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())
        let info = try decodeMT3600BESystemInfo()

        await vm.loadInternetAccess(systemInfo: info)
        vm.modemFormAPN = "3gnet"
        await vm.saveModemSimConfig()
        await vm.connectModem()

        let setIdx = harness.recordedRPCCalls.firstIndex { $0.routeKey == "modem.set_sim_config" }
        let connIdx = harness.recordedRPCCalls.firstIndex { $0.routeKey == "modem.set_connect" }
        let sIdx = try XCTUnwrap(setIdx)
        let cIdx = try XCTUnwrap(connIdx)
        XCTAssertLessThan(sIdx, cIdx)
        XCTAssertEqual(vm.modemFormAPN, "3gnet")
        XCTAssertEqual(harness.rpcCalls(for: "modem.set_sim_config").last?.paramsDictionary()["apn"] as? String, "3gnet")
    }

    func test_T1_08_D_modemDisconnect() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.setUSBModemAttached(true)
        let client = try await harness.makeAuthenticatedClient()
        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())
        let info = try decodeMT3600BESystemInfo()

        await vm.loadInternetAccess(systemInfo: info)
        await vm.disconnectModem()

        let call = try XCTUnwrap(harness.rpcCalls(for: "modem.disconnect").last)
        XCTAssertEqual(call.paramsDictionary()["bus"] as? String, "1-1")
        XCTAssertEqual(call.paramsDictionary()["slot"] as? Int, 1)
    }

    func test_T1_08_E_modemSendATCommand() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.setUSBModemAttached(true)
        let client = try await harness.makeAuthenticatedClient()
        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())
        let info = try decodeMT3600BESystemInfo()

        await vm.loadInternetAccess(systemInfo: info)
        await vm.sendModemATCommand("AT+CSQ")

        XCTAssertTrue(vm.modemATOutput.contains("+CSQ: 24,99"))
        XCTAssertEqual(harness.rpcCalls(for: "modem.send_at_command").last?.paramsDictionary()["command"] as? String, "AT+CSQ")
    }

    // MARK: - Feature #9: Multi-WAN (Failover / Load Balance) (T1-09-A..E)

    func test_T1_09_A_kmwanLoadConfigAndStatus() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())

        await vm.loadMultiWAN()

        XCTAssertNil(vm.multiWANErrorMessage)
        XCTAssertEqual(vm.multiWANMode, .failover)
        XCTAssertEqual(vm.multiWANPriorityOrder, ["wan", "secondwan", "wwan"])
        XCTAssertEqual(vm.multiWANStatusByInterface["wan"]?.statusV4, 0)
        XCTAssertEqual(vm.multiWANStatusByInterface["secondwan"]?.statusV4, 2)
        XCTAssertEqual(vm.multiWANStatusByInterface["wwan"]?.statusV4, 1)
        XCTAssertEqual(vm.multiWANSensitivity.level, "medium")
    }

    func test_T1_09_B_kmwanSwitchFailoverToLoadBalance() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())

        await vm.loadMultiWAN()
        vm.multiWANMode = .loadBalance
        vm.multiWANWeights["wan"] = 2
        vm.multiWANWeights["secondwan"] = 1
        await vm.saveMultiWANConfig()

        XCTAssertFalse(vm.showWeightWarningConfirmation)
        XCTAssertEqual(vm.multiWANConfig?.mode, 1)
        XCTAssertEqual(vm.multiWANWeights["wan"], 2)
        XCTAssertEqual(vm.multiWANWeights["secondwan"], 1)
    }

    func test_T1_09_C_kmwanSaveInterfaceHealthCheck() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())

        await vm.loadMultiWAN()
        let draft = MultiWANInterfaceConfig(
            interface: "wan",
            enableCheck: true,
            trackProto: MultiWANTrackProto.ipv4.rawValue,
            trackMethod: MultiWANTrackMethod.ping.rawValue,
            trackMode: MultiWANTrackMode.lowData.rawValue,
            trackIPv4: ["1.1.1.1", "8.8.8.8"],
            trackIPv6: [],
            enableSSL: false
        )
        let saved = await vm.saveMultiWANInterfaceTracking(draft)

        XCTAssertTrue(saved)
        let reloaded = vm.multiWANConfig?.interfaces.first(where: { $0.interface == "wan" })
        XCTAssertEqual(reloaded?.trackIPv4, ["1.1.1.1", "8.8.8.8"])
        XCTAssertEqual(reloaded?.trackProto, 0)
    }

    func test_T1_09_D_kmwanSetSensitivityHigh() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())

        await vm.loadMultiWAN()
        let ok = await vm.saveMultiWANSensitivity(MultiWANSensitivity(level: "high", val: 1))
        XCTAssertTrue(ok)

        await vm.loadMultiWAN()
        XCTAssertEqual(vm.multiWANSensitivity.level, "high")
        XCTAssertEqual(vm.multiWANSensitivity.val, 1)
    }

    func test_T1_09_E_kmwanStatusBadgeMapping() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())

        await vm.loadMultiWAN()

        let wanCfg = try XCTUnwrap(vm.multiWANConfig?.interfaces.first(where: { $0.interface == "wan" }))
        let secondCfg = try XCTUnwrap(vm.multiWANConfig?.interfaces.first(where: { $0.interface == "secondwan" }))
        let wwanCfg = try XCTUnwrap(vm.multiWANConfig?.interfaces.first(where: { $0.interface == "wwan" }))

        let wanBadge = vm.multiWANHealthTone(for: wanCfg)
        XCTAssertEqual(wanBadge.label, L10n.Common.online)
        XCTAssertEqual(wanBadge.tone, .positive)

        let secondBadge = vm.multiWANHealthTone(for: secondCfg)
        XCTAssertEqual(secondBadge.label, L10n.Common.abnormal)
        XCTAssertEqual(secondBadge.tone, .warning)

        let wwanBadge = vm.multiWANHealthTone(for: wwanCfg)
        XCTAssertEqual(wwanBadge.label, L10n.Common.offline)
        XCTAssertEqual(wwanBadge.tone, .neutral)
    }

    // MARK: - Feature #10: Network Mode (Bridge) (T1-10-A..E)

    func test_T1_10_A_netmodeGetCurrentRouterMode() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())
        let info = try decodeMT3600BESystemInfo()

        await vm.loadNetworkMode()

        XCTAssertEqual(vm.currentNetworkMode, .router)
        let available = NetworkModeOption.availableModes(for: info)
        XCTAssertEqual(available, [.router, .ap, .relay, .wds])
        XCTAssertFalse(available.contains(.passthrough))
    }

    func test_T1_10_B_netmodeSwitchToAP() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())

        let ok = await vm.applyNetworkMode(.ap, supportsSecondWAN: false)

        XCTAssertTrue(ok)
        XCTAssertEqual(vm.currentNetworkMode, .ap)
        XCTAssertNotNil(vm.postBridgeAccessGuidance)
        XCTAssertEqual(harness.rpcCalls(for: "netmode.set_mode").last?.paramsDictionary()["mode"] as? String, "ap")
    }

    func test_T1_10_C_netmodeSwitchToRelay() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.injectRawJSON(
            for: "network.check_wan_cable",
            data: Data(#"{"cable_enabled":false,"cable_inserted":false,"macclone_enabled":false}"#.utf8)
        )
        let client = try await harness.makeAuthenticatedClient()
        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())

        await vm.scanWiFiForBridgeMode(refresh: true)
        let ap = try XCTUnwrap(vm.bridgeScanAPs.first(where: { $0.ssid == "UpstreamWiFi" }))
        let ok = await vm.applyNetworkMode(.relay, ap: ap, key: "secret1234", supportsSecondWAN: false)

        XCTAssertTrue(ok)
        XCTAssertEqual(vm.currentNetworkMode, .relay)
        let call = try XCTUnwrap(harness.rpcCalls(for: "netmode.set_mode").last)
        XCTAssertEqual(call.paramsDictionary()["mode"] as? String, "relay")
        XCTAssertEqual(call.paramsDictionary()["ssid"] as? String, "UpstreamWiFi")
    }

    func test_T1_10_D_netmodeSwitchToWDS() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.injectRawJSON(
            for: "network.check_wan_cable",
            data: Data(#"{"cable_enabled":false,"cable_inserted":false,"macclone_enabled":false}"#.utf8)
        )
        let client = try await harness.makeAuthenticatedClient()
        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())

        let ap = RepeaterScanAP(
            ssid: "UpstreamWiFi",
            bssid: "AA:BB:CC:11:22:33",
            band: "5g",
            channel: 36,
            signal: -52,
            encryption: RepeaterEncryption(enabled: true, description: "psk2")
        )
        let ok = await vm.applyNetworkMode(.wds, ap: ap, key: "secret1234", supportsSecondWAN: false)

        XCTAssertTrue(ok)
        XCTAssertEqual(vm.currentNetworkMode, .wds)
        XCTAssertEqual(harness.rpcCalls(for: "netmode.set_mode").last?.paramsDictionary()["mode"] as? String, "wds")
    }

    func test_T1_10_E_netmodeSwitchBackToRouter() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())

        let apOK = await vm.applyNetworkMode(.ap, supportsSecondWAN: false)
        XCTAssertTrue(apOK)
        XCTAssertEqual(vm.currentNetworkMode, .ap)

        let routerOK = await vm.applyNetworkMode(.router)
        XCTAssertTrue(routerOK)
        XCTAssertEqual(vm.currentNetworkMode, .router)
        XCTAssertEqual(vm.lastRouterLANIP, "192.168.1.2")
    }
}
