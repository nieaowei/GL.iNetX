import Foundation
import XCTest
@testable import GL_iNetX

@MainActor
final class T2_InternetTests: XCTestCase {
    private func decodeMT3600BESystemInfo() throws -> SystemInfoResponse {
        try JSONDecoder().decode(SystemInfoResponse.self, from: Data(MT3600BEFixtures.systemGetInfo.utf8))
    }

    // MARK: - Feature #5: Ethernet WAN / WAN2 / USBWAN Boundary & Errors (T2-05-A..E)

    func test_T2_05_A_cableVLANIDConflictErrMinus1() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadInternetAccess(systemInfo: info)
        vm.cableProtocol = .pppoe
        vm.pppoeUsername = "user1"
        vm.pppoePassword = "pass1"
        vm.cableVlanID = "10"

        harness.injectAPIError(for: "cable.set_config", errCode: -1, errMsg: "VLAN ID conflict")
        await vm.saveCableConfig()

        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertEqual(
            toast.currentToast?.message,
            InternetViewModel.localizedCableErrorMessage(code: -1, message: "VLAN ID conflict")
        )
        XCTAssertEqual(vm.cableProtocol, .pppoe)
        XCTAssertEqual(vm.pppoeUsername, "user1")
        XCTAssertEqual(vm.cableVlanID, "10")
        XCTAssertFalse(vm.isSavingCable)
    }

    func test_T2_05_B_cableLANSubnetConflictErrMinus6() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadInternetAccess(systemInfo: info)
        vm.cableProtocol = .staticIP
        vm.staticIPv4 = "192.168.8.50"
        vm.staticNetmask = "255.255.255.0"
        vm.staticGateway = "192.168.8.1"

        harness.injectAPIError(for: "cable.set_config", errCode: -6, errMsg: "LAN subnet conflict")
        await vm.saveCableConfig()

        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertEqual(
            toast.currentToast?.message,
            InternetViewModel.localizedCableErrorMessage(code: -6, message: "LAN subnet conflict")
        )
    }

    func test_T2_05_C_cableInvalidMTUBounds() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadInternetAccess(systemInfo: info)
        harness.clearRecordedCalls()

        // MTU < 576 rejected before RPC
        vm.cableMTU = "575"
        await vm.saveCableConfig()
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(harness.rpcCalls(for: "cable.set_config").isEmpty)

        // MTU > 9200 rejected before RPC
        vm.cableMTU = "9201"
        await vm.saveCableConfig()
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(harness.rpcCalls(for: "cable.set_config").isEmpty)

        // VLAN ID out of 1...4094 rejected before RPC
        vm.cableMTU = "1500"
        vm.cableVlanID = "4095"
        await vm.saveCableConfig()
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(harness.rpcCalls(for: "cable.set_config").isEmpty)

        // Static IP missing required fields rejected before RPC
        vm.cableVlanID = ""
        vm.cableProtocol = .staticIP
        vm.staticIPv4 = ""
        vm.staticNetmask = "255.255.255.0"
        vm.staticGateway = ""
        await vm.saveCableConfig()
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(harness.rpcCalls(for: "cable.set_config").isEmpty)

        // Valid boundary MTU 576 & 9200 succeed
        vm.cableProtocol = .dhcp
        vm.cableMTU = "576"
        await vm.saveCableConfig()
        XCTAssertEqual(toast.currentToast?.style, .success)
        XCTAssertEqual(harness.rpcCalls(for: "cable.set_config").count, 1)
    }

    func test_T2_05_D_cablePPPoEEmptyCredentials() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadInternetAccess(systemInfo: info)
        harness.clearRecordedCalls()

        vm.cableProtocol = .pppoe
        vm.pppoeUsername = "   "
        vm.pppoePassword = "secret"
        await vm.saveCableConfig()

        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(harness.rpcCalls(for: "cable.set_config").isEmpty)
    }

    func test_T2_05_E_cableUSBWANUnsupportedErrMinus4() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.usbWANUnsupported = true
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)

        vm.selectedCableWAN = .usbwan
        vm.cableProtocol = .dhcp
        await vm.saveCableConfig()

        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertEqual(
            toast.currentToast?.message,
            InternetViewModel.localizedCableErrorMessage(code: -4, message: "Unsupported features!")
        )
    }

    // MARK: - Feature #6: Wi-Fi Repeater Boundary & Errors (T2-06-A..E)

    func test_T2_06_A_repeaterScanEmptyResults() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.injectRawJSON(for: "repeater.scan", data: Data(#"{"res":[]}"#.utf8))
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)

        await vm.scanRepeater(refresh: true)

        XCTAssertTrue(vm.repeaterScanAPs.isEmpty)
        XCTAssertFalse(vm.isScanningRepeater)
        XCTAssertNil(toast.currentToast)
    }

    func test_T2_06_B_repeaterConnectWrongPSKError() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.injectAPIError(for: "repeater.connect", errCode: -1, errMsg: "Wrong password")
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)

        await vm.scanRepeater(refresh: true)
        let ap = try XCTUnwrap(vm.repeaterScanAPs.first(where: { $0.ssid == "UpstreamWiFi" }))
        vm.prepareConnectSheet(for: ap)
        vm.connectKey = "wrong_password"

        let ok = await vm.connectRepeaterFromForm()
        XCTAssertFalse(ok)
        XCTAssertFalse(vm.isConnectingRepeater)
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    func test_T2_06_C_repeaterSpecialCharsInSSID() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())

        let specialSSID = "Cafè \"GL\" 🚀"
        let params = RepeaterConnectParams(
            ssid: specialSSID,
            remember: true,
            protocolType: "dhcp",
            disguise: false,
            autoPortal: false,
            key: "password123",
            identity: nil,
            bssid: nil,
            band: "5g",
            channel: 36,
            device: nil,
            macaddr: nil,
            ip: nil,
            netmask: nil,
            gateway: nil,
            dns: nil,
            ttl: nil,
            ttlIPv6: nil,
            mtu: nil
        )
        let ok = await vm.connectRepeater(params)
        XCTAssertTrue(ok)
        XCTAssertEqual(vm.repeaterStatus?.ssid, specialSSID)
        XCTAssertTrue(vm.repeaterSavedAPs.contains { $0.ssid == specialSSID })
        let call = try XCTUnwrap(harness.rpcCalls(for: "repeater.connect").last)
        XCTAssertEqual(call.paramsDictionary()["ssid"] as? String, specialSSID)
    }

    func test_T2_06_D_repeaterPSKLengthBoundary() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)

        let pskAP = RepeaterScanAP(
            ssid: "UpstreamWiFi",
            bssid: "AA:BB:CC:11:22:33",
            band: "5g",
            channel: 36,
            signal: -52,
            encryption: RepeaterEncryption(enabled: true, description: "psk2")
        )
        vm.prepareConnectSheet(for: pskAP)
        vm.connectKey = ""

        let emptyKeyOK = await vm.connectRepeaterFromForm()
        XCTAssertFalse(emptyKeyOK)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(harness.rpcCalls(for: "repeater.connect").isEmpty)

        // PSK length bounds 7 / 64 validated via WifiValidation and router rejection
        XCTAssertNotNil(WifiValidation.validateKey("1234567", encryption: "psk2"))
        XCTAssertNotNil(WifiValidation.validateKey(String(repeating: "z", count: 64), encryption: "psk2"))
        XCTAssertNil(WifiValidation.validateKey("12345678", encryption: "psk2"))

        harness.injectAPIError(for: "repeater.connect", errCode: -1, errMsg: "Invalid PSK length")
        vm.connectKey = "1234567"
        let routerRejected = await vm.connectRepeaterFromForm()
        XCTAssertFalse(routerRejected)
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    func test_T2_06_E_repeaterEAPMissingIdentity() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)

        let eapAP = RepeaterScanAP(
            ssid: "OfficeEAP",
            bssid: "AA:BB:CC:11:22:44",
            band: "5g",
            channel: 149,
            signal: -65,
            encryption: RepeaterEncryption(enabled: true, description: "wpa2-eap")
        )
        vm.prepareConnectSheet(for: eapAP)
        vm.connectIdentity = ""
        vm.connectKey = "secret1234"

        let missingIdentityOK = await vm.connectRepeaterFromForm(supportsEAP: true)
        XCTAssertFalse(missingIdentityOK)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(harness.rpcCalls(for: "repeater.connect").isEmpty)

        vm.connectIdentity = "alice@corp.local"
        let unsupportedEAPOK = await vm.connectRepeaterFromForm(supportsEAP: false)
        XCTAssertFalse(unsupportedEAPOK)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(harness.rpcCalls(for: "repeater.connect").isEmpty)
    }

    // MARK: - Feature #7: USB Tethering Boundary & Errors (T2-07-A..E)

    func test_T2_07_A_tetheringNoDevicesAttached() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.setTetheringUnconfigured(true)
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadInternetAccess(systemInfo: info)

        XCTAssertNil(vm.errorMessage)
        XCTAssertNil(vm.tetheringConfig)
        XCTAssertEqual(vm.tetheringStatus?.devices.isEmpty, true)
        XCTAssertEqual(vm.tetheringSelectedDevice, "")

        await vm.connectTethering()
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(harness.rpcCalls(for: "tethering.set_connect").isEmpty)
    }

    func test_T2_07_B_tetheringTTLBoundary1To255() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)

        vm.tetheringSelectedDevice = "usb0"
        vm.tetheringTTL = "0"
        await vm.connectTethering()
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(harness.rpcCalls(for: "tethering.set_connect").isEmpty)

        vm.tetheringTTL = "256"
        await vm.connectTethering()
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(harness.rpcCalls(for: "tethering.set_connect").isEmpty)

        vm.tetheringTTL = "64"
        vm.tetheringTTLIPv6 = "256"
        await vm.connectTethering()
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(harness.rpcCalls(for: "tethering.set_connect").isEmpty)

        vm.tetheringTTL = "1"
        vm.tetheringTTLIPv6 = "255"
        await vm.connectTethering()
        XCTAssertEqual(toast.currentToast?.style, .success)
        XCTAssertEqual(harness.rpcCalls(for: "tethering.set_connect").count, 1)
    }

    func test_T2_07_C_tetheringConnectErrorCode() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.injectAPIError(for: "tethering.set_connect", errCode: -1, errMsg: "Device busy")
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)

        vm.tetheringSelectedDevice = "usb0"
        await vm.connectTethering()

        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertNotEqual(vm.tetheringStatus?.status, 1)
        XCTAssertFalse(vm.isSavingTethering)
    }

    func test_T2_07_D_tetheringEmptyStringDevice() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)

        vm.tetheringSelectedDevice = "   "
        await vm.connectTethering()

        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(harness.rpcCalls(for: "tethering.set_connect").isEmpty)
    }

    func test_T2_07_E_tetheringMTUBoundary() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)

        vm.tetheringSelectedDevice = "usb0"
        vm.tetheringMTU = "575"
        await vm.connectTethering()
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(harness.rpcCalls(for: "tethering.set_connect").isEmpty)

        vm.tetheringMTU = "9201"
        await vm.connectTethering()
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(harness.rpcCalls(for: "tethering.set_connect").isEmpty)

        // 576...9200 allowed (including jumbo frames > 1500)
        vm.tetheringMTU = "1501"
        await vm.connectTethering()
        XCTAssertEqual(toast.currentToast?.style, .success)
        XCTAssertEqual(vm.tetheringConfig?.mtu?.value, 1501)
    }

    // MARK: - Feature #8: USB Cellular Dongle Boundary & Errors (T2-08-A..E)

    func test_T2_08_A_modemSIMPINRetry20002022() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.setUSBModemAttached(true)
        harness.injectAPIError(for: "modem.set_sim_pin_code", errCode: 20002022, errMsg: "Incorrect PIN")
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadInternetAccess(systemInfo: info)
        let ok = await vm.unlockModemSimPin("0000")

        XCTAssertFalse(ok)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertEqual(toast.currentToast?.message, L10n.Internet.Modem.incorrectPinVerifyTryAgain)
    }

    func test_T2_08_B_modemInitializing20002045() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.setUSBModemAttached(true)
        harness.injectAPIError(for: "modem.get_sim_config", errCode: 20002045, errMsg: "Modem initializing")
        harness.injectAPIError(for: "modem.set_sim_pin_code", errCode: 20002045, errMsg: "Modem initializing")
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadInternetAccess(systemInfo: info)
        XCTAssertNil(vm.errorMessage)

        let ok = await vm.unlockModemSimPin("1234")
        XCTAssertFalse(ok)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertEqual(toast.currentToast?.message, L10n.Internet.Modem.modemInitializingTryAgainLater)
    }

    func test_T2_08_C_modemATCommandError20002005() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.setUSBModemAttached(true)
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)
        let info = try decodeMT3600BESystemInfo()

        await vm.loadInternetAccess(systemInfo: info)
        await vm.sendModemATCommand("AT+CSQ")
        let priorOutput = vm.modemATOutput
        XCTAssertTrue(priorOutput.contains("+CSQ: 24,99"))

        harness.injectAPIError(for: "modem.send_at_command", errCode: 20002005, errMsg: "Unknown AT command")
        await vm.sendModemATCommand("AT+BAD")

        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertEqual(toast.currentToast?.message, L10n.Internet.Modem.unsupportedOrUnknownAtCommand)
        XCTAssertEqual(vm.modemATOutput, priorOutput)
    }

    func test_T2_08_D_modemNoESIMOrSimoOnMT3600BE() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())
        let info = try decodeMT3600BESystemInfo()

        await vm.loadInternetAccess(systemInfo: info)

        XCTAssertFalse(vm.shouldShowUSBModemSection)
        XCTAssertFalse(harness.hasRPCCall(module: "mvas"))
        XCTAssertFalse(harness.hasRPCCall(module: "esim"))
        XCTAssertFalse(harness.recordedHTTPRequests.contains { $0.path.contains("/sdk/v1") })
    }

    func test_T2_08_E_modemEmptyActiveSlots() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.setUSBModemAttached(false)
        let client = try await harness.makeAuthenticatedClient()
        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())
        let info = try decodeMT3600BESystemInfo()

        await vm.loadInternetAccess(systemInfo: info)

        XCTAssertFalse(vm.shouldShowUSBModemSection)
        XCTAssertTrue(vm.attachedUSBModems.isEmpty)
        XCTAssertNil(vm.modemSimConfig)
        XCTAssertTrue(vm.modemProfiles.isEmpty)
    }

    // MARK: - Feature #9: Multi-WAN Boundary & Errors (T2-09-A..E)

    func test_T2_09_A_kmwanInvalidWeightZeroOrNegative() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())

        await vm.loadMultiWAN()
        harness.clearRecordedCalls()

        vm.multiWANMode = .loadBalance
        vm.multiWANWeights["wan"] = 1
        vm.multiWANWeights["secondwan"] = 0
        vm.multiWANWeights["wwan"] = -1

        await vm.saveMultiWANConfig(forceLowWeightCount: false)

        XCTAssertTrue(vm.showWeightWarningConfirmation)
        XCTAssertTrue(harness.rpcCalls(for: "kmwan.set_config").isEmpty)
    }

    func test_T2_09_B_kmwanEmptyTrackIPList() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)

        await vm.loadMultiWAN()
        harness.clearRecordedCalls()

        let singleIPv4Draft = MultiWANInterfaceConfig(
            interface: "wan",
            enableCheck: true,
            trackProto: MultiWANTrackProto.ipv4.rawValue,
            trackMethod: MultiWANTrackMethod.ping.rawValue,
            trackMode: MultiWANTrackMode.lowData.rawValue,
            trackIPv4: ["1.1.1.1"],
            trackIPv6: [],
            enableSSL: false
        )
        let okSingle = await vm.saveMultiWANInterfaceTracking(singleIPv4Draft)
        XCTAssertFalse(okSingle)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(harness.rpcCalls(for: "kmwan.set_interface").isEmpty)

        let emptyIPv6Draft = MultiWANInterfaceConfig(
            interface: "wan",
            enableCheck: true,
            trackProto: MultiWANTrackProto.ipv6.rawValue,
            trackMethod: MultiWANTrackMethod.ping.rawValue,
            trackMode: MultiWANTrackMode.lowData.rawValue,
            trackIPv4: [],
            trackIPv6: [],
            enableSSL: false
        )
        let okEmpty6 = await vm.saveMultiWANInterfaceTracking(emptyIPv6Draft)
        XCTAssertFalse(okEmpty6)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(harness.rpcCalls(for: "kmwan.set_interface").isEmpty)
    }

    func test_T2_09_C_kmwanDuplicateMetricsWarning() async throws {
        let duplicateMetricsConfig = """
        {
          "mode": 0,
          "interfaces": [
            {"interface": "wan", "metric": 10, "weight": 1, "enable_check": true, "track_proto": 0, "track_mode": 1, "track_method": 0, "track_ipv4": ["1.1.1.1", "8.8.8.8"], "track_ipv6": [], "enable_ssl": false},
            {"interface": "secondwan", "metric": 10, "weight": 1, "enable_check": true, "track_proto": 0, "track_mode": 1, "track_method": 0, "track_ipv4": ["1.1.1.1", "8.8.8.8"], "track_ipv6": [], "enable_ssl": false},
            {"interface": "wwan", "metric": 20, "weight": 1, "enable_check": true, "track_proto": 0, "track_mode": 1, "track_method": 0, "track_ipv4": ["1.1.1.1", "8.8.8.8"], "track_ipv6": [], "enable_ssl": false}
          ]
        }
        """
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.injectRawJSON(for: "kmwan.get_config", data: Data(duplicateMetricsConfig.utf8))
        let client = try await harness.makeAuthenticatedClient()
        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())

        await vm.loadMultiWAN()
        vm.moveMultiWANInterface(interface: "secondwan", delta: -1)
        await vm.saveMultiWANConfig()

        let setCall = try XCTUnwrap(harness.rpcCalls(for: "kmwan.set_config").last)
        let interfaces = try XCTUnwrap(setCall.paramsDictionary()["interfaces"] as? [[String: Any]])
        let metrics = interfaces.compactMap { $0["metric"] as? Int }
        XCTAssertEqual(metrics, [1, 2, 3])
        XCTAssertEqual(Set(metrics).count, 3)
    }

    func test_T2_09_D_kmwanSetConfigRPCError() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)

        await vm.loadMultiWAN()
        harness.injectAPIError(for: "kmwan.set_config", errCode: -1, errMsg: "Apply failed")

        vm.multiWANMode = .loadBalance
        vm.multiWANWeights["wan"] = 2
        vm.multiWANWeights["secondwan"] = 1
        await vm.saveMultiWANConfig()

        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertFalse(vm.multiWANIsSaving)
        XCTAssertEqual(vm.multiWANMode, .loadBalance)
    }

    func test_T2_09_E_kmwanAllInterfacesOfflineStatus1() async throws {
        let allOfflineStatus = #"{"interfaces":[{"interface":"wan","status_v4":1,"status_v6":1},{"interface":"secondwan","status_v4":1,"status_v6":1},{"interface":"wwan","status_v4":1,"status_v6":1}]}"#
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.injectRawJSON(for: "kmwan.get_status", data: Data(allOfflineStatus.utf8))
        let client = try await harness.makeAuthenticatedClient()
        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())

        await vm.loadMultiWAN()

        let configs = try XCTUnwrap(vm.multiWANConfig?.interfaces)
        XCTAssertEqual(configs.count, 3)
        for cfg in configs {
            let tone = vm.multiWANHealthTone(for: cfg)
            XCTAssertEqual(tone.label, L10n.Common.offline)
            XCTAssertEqual(tone.tone, .neutral)
        }
    }

    // MARK: - Feature #10: Network Mode Boundary & Errors (T2-10-A..E)

    func test_T2_10_A_netmodeConnectFailErr1() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.injectRawJSON(
            for: "network.check_wan_cable",
            data: Data(#"{"cable_enabled":false,"cable_inserted":false,"macclone_enabled":false}"#.utf8)
        )
        harness.injectAPIError(for: "netmode.set_mode", errCode: 1, errMsg: "Connect failed")
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)

        let ap = RepeaterScanAP(
            ssid: "UpstreamWiFi",
            bssid: "AA:BB:CC:11:22:33",
            band: "5g",
            channel: 36,
            signal: -52,
            encryption: RepeaterEncryption(enabled: true, description: "psk2")
        )
        let ok = await vm.applyNetworkMode(.relay, ap: ap, key: "secret1234", supportsSecondWAN: false)

        XCTAssertFalse(ok)
        XCTAssertEqual(vm.currentNetworkMode, .router)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertEqual(
            toast.currentToast?.message,
            InternetViewModel.localizedNetmodeErrorMessage(code: 1, message: "Connect failed", hasIdentity: false)
        )
    }

    func test_T2_10_B_netmodeGetIPFailErr2() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.injectAPIError(for: "netmode.set_mode", errCode: 2, errMsg: "Get IP failed")
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)

        let ok = await vm.applyNetworkMode(.ap, supportsSecondWAN: false)
        XCTAssertFalse(ok)
        XCTAssertEqual(vm.currentNetworkMode, .router)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertEqual(
            toast.currentToast?.message,
            InternetViewModel.localizedNetmodeErrorMessage(code: 2, message: "Get IP failed", hasIdentity: false)
        )
    }

    func test_T2_10_C_netmodeLANConflictErr3() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.injectAPIError(for: "netmode.set_mode", errCode: 3, errMsg: "LAN conflict")
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)

        let ok = await vm.applyNetworkMode(.ap, supportsSecondWAN: false)
        XCTAssertFalse(ok)
        XCTAssertEqual(vm.currentNetworkMode, .router)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertEqual(
            toast.currentToast?.message,
            InternetViewModel.localizedNetmodeErrorMessage(code: 3, message: "LAN conflict", hasIdentity: false)
        )
    }

    func test_T2_10_D_netmodeGeneralError4() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.injectRawJSON(
            for: "network.check_wan_cable",
            data: Data(#"{"cable_enabled":false,"cable_inserted":false,"macclone_enabled":false}"#.utf8)
        )
        harness.injectAPIError(for: "netmode.set_mode", errCode: 4, errMsg: "Auth error")
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)

        let pskAP = RepeaterScanAP(
            ssid: "UpstreamWiFi",
            bssid: "AA:BB:CC:11:22:33",
            band: "5g",
            channel: 36,
            signal: -52,
            encryption: RepeaterEncryption(enabled: true, description: "psk2")
        )
        let okPSK = await vm.applyNetworkMode(.relay, ap: pskAP, key: "bad", supportsSecondWAN: false)
        XCTAssertFalse(okPSK)
        XCTAssertEqual(toast.currentToast?.message, L10n.Internet.MultiWAN.incorrectWifiPasswordCheckTry)

        let eapAP = RepeaterScanAP(
            ssid: "OfficeEAP",
            bssid: "AA:BB:CC:11:22:44",
            band: "5g",
            channel: 149,
            signal: -65,
            encryption: RepeaterEncryption(enabled: true, description: "wpa2-eap")
        )
        let okEAP = await vm.applyNetworkMode(.relay, ap: eapAP, key: "bad", identity: "user@corp", supportsSecondWAN: false)
        XCTAssertFalse(okEAP)
        XCTAssertEqual(toast.currentToast?.message, L10n.Internet.MultiWAN.enterpriseWifiAuthenticationFailedCheck)
        XCTAssertEqual(vm.currentNetworkMode, .router)
    }

    func test_T2_10_E_netmodePassthroughBlockedOnMT3600BE() async throws {
        let info = try decodeMT3600BESystemInfo()
        XCTAssertFalse(info.supportsPassthrough)
        let modes = NetworkModeOption.availableModes(for: info)
        XCTAssertEqual(modes, [.router, .ap, .relay, .wds])
        XCTAssertFalse(modes.contains(.passthrough))

        // Also verify preflight cable checks block AP without WAN cable and Relay with WAN cable
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)

        harness.injectRawJSON(
            for: "network.check_wan_cable",
            data: Data(#"{"cable_enabled":false,"cable_inserted":false,"macclone_enabled":false}"#.utf8)
        )
        let apBlocked = await vm.applyNetworkMode(.ap, supportsSecondWAN: false)
        XCTAssertFalse(apBlocked)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(harness.rpcCalls(for: "netmode.set_mode").isEmpty)

        harness.injectRawJSON(
            for: "network.check_wan_cable",
            data: Data(#"{"cable_enabled":true,"cable_inserted":true,"macclone_enabled":false}"#.utf8)
        )
        let ap = RepeaterScanAP(
            ssid: "CafeOpen",
            bssid: "AA:BB:CC:11:22:55",
            band: "2g",
            channel: 6,
            signal: -70,
            encryption: RepeaterEncryption(enabled: false, description: "none")
        )
        let relayBlocked = await vm.applyNetworkMode(.relay, ap: ap, supportsSecondWAN: false)
        XCTAssertFalse(relayBlocked)
        XCTAssertTrue(harness.rpcCalls(for: "netmode.set_mode").isEmpty)
    }
}
