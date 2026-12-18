import Foundation
import XCTest
@testable import GL_iNetX

@MainActor
final class InternetViewModelTests: XCTestCase {
    override func tearDown() {
        M2MockURLProtocol.reset()
        super.tearDown()
    }

    private func mt3600beSystemInfo(hiddenFeatures: [String] = []) -> SystemInfoResponse {
        SystemInfoResponse(
            model: "mt3600be",
            hiddenFeatures: hiddenFeatures,
            hardwareFeature: HardwareFeature(
                wan: "wan",
                lan: "lan",
                radio: "2g,5g",
                usb: "1-1,2-1",
                buildInModem: "",
                simo: false,
                nowds: false
            ),
            softwareFeature: SoftwareFeature(
                secondwan: true,
                dfsSupport: true,
                repeaterEap: true,
                passthrough: false,
                nomwan: false
            )
        )
    }

    // MARK: - F2.1 Cable WAN

    func testCableLoadGracefullySkipsUSBWANConfigWhenUnsupportedAndSavesPPPoEWithErrorMapping() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "system.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["system": ["mode": 0]])
            case "cable.get_status":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"{"status":1,"mode":0,"protocol":"dhcp","secondwan":{"status":3,"mode":1},"usbwan":{"err_code":-4,"err_msg":"Unsupported features!"}}"#
                )
            case "cable.get_ports_config":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"{"ports":[{"name":"wan","mode":"wan","silk":"WAN"},{"name":"secondwan","mode":"lan","silk":"LAN"}]}"#
                )
            case "cable.get_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["protocol": "dhcp"])
            case "network.check_wan_cable":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["cable_enabled": true, "cable_inserted": true, "macclone_enabled": false])
            case "repeater.get_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["auto": true, "dfs_support": true])
            case "repeater.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["state": 0])
            case "repeater.get_saved_ap_list":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["res": []])
            case "repeater.get_channel_prompt":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["chan_prompt_en": true, "popup_prompt_en": true])
            case "tethering.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["status": 0, "devices": []])
            case "tethering.get_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [])
            case "modem.get_modems_info":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [])
            case "cable.set_config":
                let params = try call.paramsJSONObject()
                if params["vlanid"] as? Int == 100 {
                    return try M2MockURLProtocol.apiError(id: call.id, errCode: -1, errMsg: "vlan conflict")
                }
                if params["vlanid"] as? Int == 200 {
                    return try M2MockURLProtocol.apiError(id: call.id, errCode: -6, errMsg: "subnet conflict")
                }
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            }
        }

        let toast = ToastManager()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)
        let info = mt3600beSystemInfo()
        await vm.loadInternetAccess(systemInfo: info)

        XCTAssertNil(vm.errorMessage)
        XCTAssertEqual(vm.visibleCableWANs(systemInfo: info), [.wan])
        XCTAssertFalse(vm.shouldShowUSBModemSection)

        let cableGetConfigCalls = recorder.calls(for: "cable.get_config")
        XCTAssertEqual(cableGetConfigCalls.count, 1)
        let firstParams = try cableGetConfigCalls[0].paramsJSONObject()
        XCTAssertEqual(firstParams["usbwan"] as? Bool, false)

        // Test PPPoE save with VLAN -1 error
        vm.cableProtocol = .pppoe
        vm.pppoeUsername = "user1"
        vm.pppoePassword = "secret"
        vm.cableVlanID = "100"
        await vm.saveCableConfig()
        XCTAssertEqual(toast.currentToast?.message, L10n.Internet.Cable.vlanIdConflictChooseDifferent)

        // Test -6 error
        vm.cableVlanID = "200"
        await vm.saveCableConfig()
        XCTAssertEqual(toast.currentToast?.message, L10n.Internet.Cable.vlanSubnetConflictsLanSubnet)

        // Test clean PPPoE save
        vm.cableVlanID = ""
        await vm.saveCableConfig()
        let setCalls = recorder.calls(for: "cable.set_config")
        XCTAssertEqual(setCalls.count, 3)
        let lastSetParams = try setCalls[2].paramsJSONObject()
        XCTAssertEqual(lastSetParams["protocol"] as? String, "pppoe")
        XCTAssertEqual(lastSetParams["username"] as? String, "user1")
        XCTAssertEqual(toast.currentToast?.style, .success)
    }

    // MARK: - F2.2 Repeater

    func testRepeaterConfigOmitsLockBandWhenUnlockedAndScanAndConnectUseTimeouts() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "repeater.set_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            case "repeater.get_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["auto": true])
            case "repeater.scan":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"{"res":[{"ssid":"Home5G","bssid":"AA:BB:CC:DD:EE:01","band":"5g","channel":36,"signal":-45,"encryption":{"enabled":true,"description":"PSK"}}]}"#
                )
            case "repeater.connect":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            case "repeater.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["state": 2, "ssid": "Home5G"])
            case "repeater.get_saved_ap_list":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["res": []])
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            }
        }

        let toast = ToastManager()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)
        vm.repeaterAutoSwitch = true
        vm.repeaterLockBand = ""
        await vm.saveRepeaterConfig()

        let setCfgCall = try XCTUnwrap(recorder.calls(for: "repeater.set_config").first)
        let setCfgObj = try setCfgCall.paramsJSONObject()
        XCTAssertEqual(setCfgObj["auto"] as? Bool, true)
        XCTAssertNil(setCfgObj["lock_band"])

        await vm.scanRepeater(refresh: true, dfsSupport: true)
        let scanCall = try XCTUnwrap(recorder.calls(for: "repeater.scan").first)
        let scanObj = try scanCall.paramsJSONObject()
        XCTAssertEqual(scanObj["all_band"] as? Bool, true)
        XCTAssertEqual(scanCall.timeoutInterval, 300)
        XCTAssertEqual(vm.repeaterScanAPs.count, 1)

        vm.prepareConnectSheet(for: vm.repeaterScanAPs[0])
        vm.connectKey = "pass1234"
        let connected = await vm.connectRepeaterFromForm()
        XCTAssertTrue(connected)
        let connectCall = try XCTUnwrap(recorder.calls(for: "repeater.connect").first)
        XCTAssertEqual(connectCall.timeoutInterval, 30)
    }

    // MARK: - F2.3 Tethering & Conditional USB Modem

    func testTetheringConnectDisconnectAndConditionalUSBModem() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "system.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["system": ["mode": 0]])
            case "cable.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["status": 1, "protocol": "dhcp"])
            case "cable.get_ports_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["ports": []])
            case "cable.get_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["protocol": "dhcp"])
            case "network.check_wan_cable":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["cable_enabled": true, "macclone_enabled": false])
            case "tethering.get_status":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"{"status":0,"devices":[{"device":"usb0","use":false,"type":1}]}"#
                )
            case "tethering.get_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [])
            case "tethering.set_connect", "tethering.disconnect":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            case "modem.get_modems_info":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"[{"bus":"1-1","type":1,"vendor":"Quectel","name":"RM520N","status":0,"current_sim_slot":0,"simcard":[{"slot":0,"type":0,"status":1,"iccid":"898600999","carrier":"CMCC"}]}]"#
                )
            case "modem.get_profile_list":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["active_slots": [], "custom_profiles": []])
            case "modem.get_sim_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["apn": "cmnet", "protocol": "qcm"])
            case "modem.set_sim_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            }
        }

        let toast = ToastManager()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)
        let info = mt3600beSystemInfo()
        await vm.loadInternetAccess(systemInfo: info)

        XCTAssertTrue(vm.shouldShowUSBModemSection)
        XCTAssertEqual(vm.modemFormAPN, "cmnet")
        XCTAssertEqual(vm.tetheringSelectedDevice, "usb0")

        vm.tetheringTTL = "65"
        vm.tetheringMTU = "1420"
        await vm.connectTethering()
        let tethConnect = try XCTUnwrap(recorder.calls(for: "tethering.set_connect").first)
        let tethParams = try tethConnect.paramsJSONObject()
        XCTAssertEqual(tethParams["device"] as? String, "usb0")
        XCTAssertEqual(tethParams["ttl"] as? Int, 65)
        XCTAssertEqual(tethParams["mtu"] as? Int, 1420)

        await vm.disconnectTethering()
        XCTAssertEqual(recorder.calls(for: "tethering.disconnect").count, 1)

        vm.modemFormAPN = "3gnet"
        await vm.saveModemSimConfig()
        let simSave = try XCTUnwrap(recorder.calls(for: "modem.set_sim_config").first)
        XCTAssertEqual(try simSave.paramsJSONObject()["apn"] as? String, "3gnet")
    }

    // MARK: - F2.4 Multi-WAN

    func testLoadMultiWANFiltersHiddenFeaturesAndSaveFailoverPreservesHiddenAtTail() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "kmwan.get_config":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: """
                    {
                      "mode": 0,
                      "interfaces": [
                        {"interface":"wan","metric":10,"weight":1,"enable_check":true,"track_proto":2,"track_method":0,"track_mode":1,"track_ipv4":["223.5.5.5","223.6.6.6"],"track_ipv6":["2400:3200::1","2400:3200:baba::1"],"enable_ssl":false},
                        {"interface":"wwan","metric":20,"weight":1,"enable_check":true,"track_proto":2,"track_method":0,"track_mode":1,"track_ipv4":["223.5.5.5","223.6.6.6"],"track_ipv6":["2400:3200::1","2400:3200:baba::1"],"enable_ssl":false},
                        {"interface":"tethering","metric":30,"weight":1,"enable_check":true,"track_proto":2,"track_method":0,"track_mode":1,"track_ipv4":["223.5.5.5","223.6.6.6"],"track_ipv6":["2400:3200::1","2400:3200:baba::1"],"enable_ssl":false},
                        {"interface":"secondwan","metric":15,"weight":1,"enable_check":true,"track_proto":2,"track_method":0,"track_mode":1,"track_ipv4":["223.5.5.5","223.6.6.6"],"track_ipv6":["2400:3200::1","2400:3200:baba::1"],"enable_ssl":false}
                      ]
                    }
                    """
                )
            case "kmwan.get_status":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"{"interfaces":[{"interface":"wan","status_v4":0,"status_v6":0},{"interface":"secondwan","status_v4":1,"status_v6":1},{"interface":"wwan","status_v4":1,"status_v6":1}]}"#
                )
            case "kmwan.get_sensitivity":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"sensitivity":{"level":"medium","val":3}}"#)
            case "kmwan.set_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            }
        }

        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())
        await vm.loadMultiWAN(hiddenFeatures: ["tethering"])

        XCTAssertEqual(vm.multiWANPriorityOrder, ["wan", "secondwan", "wwan"])
        XCTAssertEqual(vm.multiWANHiddenInterfaces, ["tethering"])

        vm.moveMultiWANInterface(interface: "wwan", delta: -1)
        XCTAssertEqual(vm.multiWANPriorityOrder, ["wan", "wwan", "secondwan"])

        await vm.saveMultiWANConfig(hiddenFeatures: ["tethering"])
        let setCall = try XCTUnwrap(recorder.calls(for: "kmwan.set_config").first)
        let body = try setCall.paramsJSONObject()
        XCTAssertEqual(body["mode"] as? Int, 0)
        let interfaces = try XCTUnwrap(body["interfaces"] as? [[String: Any]])
        XCTAssertEqual(interfaces.map { $0["interface"] as? String }, ["wan", "wwan", "secondwan", "tethering"])
        XCTAssertEqual(interfaces.map { $0["metric"] as? Int }, [1, 2, 3, 4])
    }

    func testSaveMultiWANLoadBalanceRequiresTwoNonZeroWeightsUnlessForced() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "kmwan.get_config":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"{"mode":1,"interfaces":[{"interface":"wan","metric":10,"weight":1},{"interface":"wwan","metric":20,"weight":0}]}"#
                )
            case "kmwan.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["interfaces": []])
            case "kmwan.get_sensitivity":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"sensitivity":{"level":"medium","val":3}}"#)
            case "kmwan.set_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            }
        }

        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())
        await vm.loadMultiWAN()
        vm.multiWANMode = .loadBalance
        vm.multiWANWeights = ["wan": 2, "wwan": 0]

        await vm.saveMultiWANConfig(forceLowWeightCount: false)
        XCTAssertTrue(vm.showWeightWarningConfirmation)
        XCTAssertTrue(recorder.calls(for: "kmwan.set_config").isEmpty)

        await vm.saveMultiWANConfig(forceLowWeightCount: true)
        let call = try XCTUnwrap(recorder.calls(for: "kmwan.set_config").first)
        let body = try call.paramsJSONObject()
        XCTAssertEqual(body["mode"] as? Int, 1)
    }

    func testSaveMultiWANInterfaceTrackingAndSensitivityClamping() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "kmwan.get_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["mode": 0, "interfaces": []])
            case "kmwan.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["interfaces": []])
            case "kmwan.get_sensitivity":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"sensitivity":{"level":"medium","val":3}}"#)
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            }
        }

        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())

        // Case 1: enableCheck == false omits track_* and enable_ssl
        let disabledDraft = MultiWANInterfaceConfig(
            interface: "wan",
            enableCheck: false,
            trackProto: 2,
            trackMethod: 1,
            trackMode: 2,
            trackIPv4: ["1.1.1.1", "8.8.8.8"],
            trackIPv6: ["2606:4700:4700::1111", "2001:4860:4860::8888"],
            enableSSL: true
        )
        let ok1 = await vm.saveMultiWANInterfaceTracking(disabledDraft)
        XCTAssertTrue(ok1)
        let call1 = recorder.calls(for: "kmwan.set_interface")[0]
        let obj1 = try call1.paramsJSONObject()
        XCTAssertEqual(obj1["enable_check"] as? Bool, false)
        XCTAssertNil(obj1["track_proto"])
        XCTAssertNil(obj1["track_ipv4"])
        XCTAssertNil(obj1["enable_ssl"])

        // Case 2: enableCheck == true filters empty IPs and includes enable_ssl for HTTP
        let enabledDraft = MultiWANInterfaceConfig(
            interface: "wan",
            enableCheck: true,
            trackProto: MultiWANTrackProto.both.rawValue,
            trackMethod: MultiWANTrackMethod.http.rawValue,
            trackMode: MultiWANTrackMode.strict.rawValue,
            trackIPv4: ["1.1.1.1", " ", "8.8.8.8", ""],
            trackIPv6: ["2606:4700:4700::1111", "", "2001:4860:4860::8888", " "],
            enableSSL: true
        )
        let ok2 = await vm.saveMultiWANInterfaceTracking(enabledDraft)
        XCTAssertTrue(ok2)
        let call2 = recorder.calls(for: "kmwan.set_interface")[1]
        let obj2 = try call2.paramsJSONObject()
        XCTAssertEqual(obj2["track_ipv4"] as? [String], ["1.1.1.1", "8.8.8.8"])
        XCTAssertEqual(obj2["track_ipv6"] as? [String], ["2606:4700:4700::1111", "2001:4860:4860::8888"])
        XCTAssertEqual(obj2["enable_ssl"] as? Bool, true)
        XCTAssertEqual(obj2["track_mode"] as? Int, 2)

        // Sensitivity clamping to 1...90 for custom
        let sensSaved = await vm.saveMultiWANSensitivity(MultiWANSensitivity(level: "custom", val: 150))
        XCTAssertTrue(sensSaved)
        let sensCall = try XCTUnwrap(recorder.calls(for: "kmwan.set_sensitivity").first)
        let sensObj = try sensCall.paramsJSONObject()["sensitivity"] as? [String: Any]
        XCTAssertEqual(sensObj?["val"] as? Int, 90)
    }

    // MARK: - F2.4 Network Mode

    func testSwitchToRouterUses60sTimeoutAndSurfacesLANIP() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "netmode.get_mode":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["mode": "ap"])
            case "netmode.set_mode":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["lanip": "192.168.8.1"])
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            }
        }

        let toast = ToastManager()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)
        await vm.loadNetworkMode()
        XCTAssertEqual(vm.currentNetworkMode, .ap)

        let ok = await vm.applyNetworkMode(.router)
        XCTAssertTrue(ok)
        let setCall = try XCTUnwrap(recorder.calls(for: "netmode.set_mode").first)
        XCTAssertEqual(setCall.timeoutInterval, 60)
        XCTAssertEqual(vm.lastRouterLANIP, "192.168.8.1")
        XCTAssertTrue(toast.currentToast?.message.contains("192.168.8.1") == true)
    }

    func testSwitchToAPPreFlightValidationAndUSBWANMinus4Graceful() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "cable.get_ports_config":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"{"ports":[{"name":"wan","mode":"wan","silk":"WAN"},{"name":"secondwan","mode":"lan","silk":"LAN"}]}"#
                )
            case "network.check_wan_cable":
                let params = try call.paramsJSONObject()
                if params["usbwan"] as? Bool == true {
                    return try M2MockURLProtocol.apiError(id: call.id, errCode: -4, errMsg: "Unsupported features!")
                }
                if params["secondwan"] as? Bool == true {
                    return try M2MockURLProtocol.jsonResult(id: call.id, result: ["cable_enabled": false, "macclone_enabled": false])
                }
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["cable_enabled": true, "macclone_enabled": false])
            case "netmode.set_mode":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            }
        }

        let toast = ToastManager()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)
        let ok = await vm.applyNetworkMode(.ap, supportsSecondWAN: true)
        XCTAssertTrue(ok)
        let setCall = try XCTUnwrap(recorder.calls(for: "netmode.set_mode").first)
        XCTAssertEqual(setCall.timeoutInterval, 60)
        XCTAssertEqual(try setCall.paramsJSONObject()["mode"] as? String, "ap")
        XCTAssertNotNil(vm.postBridgeAccessGuidance)
    }

    func testSwitchToRelayPreFlightAndErrorCodes1Through4() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "cable.get_ports_config":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"{"ports":[{"name":"wan","mode":"wan","silk":"WAN"}]}"#
                )
            case "network.check_wan_cable":
                let params = try call.paramsJSONObject()
                if params["usbwan"] as? Bool == true {
                    return try M2MockURLProtocol.apiError(id: call.id, errCode: -4, errMsg: "Unsupported")
                }
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["cable_enabled": false, "macclone_enabled": false])
            case "repeater.scan":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"{"res":[{"ssid":"Upstream","bssid":"11:22:33:44:55:66","band":"5g","channel":36,"signal":-50,"encryption":{"enabled":true,"description":"PSK"}}]}"#
                )
            case "netmode.set_mode":
                let params = try call.paramsJSONObject()
                switch params["key"] as? String {
                case "err1":
                    return try M2MockURLProtocol.apiError(id: call.id, errCode: 1, errMsg: "connect failed")
                case "err2":
                    return try M2MockURLProtocol.apiError(id: call.id, errCode: 2, errMsg: "dhcp failed")
                case "err3":
                    return try M2MockURLProtocol.apiError(id: call.id, errCode: 3, errMsg: "lan conflict")
                case "err4":
                    return try M2MockURLProtocol.apiError(id: call.id, errCode: 4, errMsg: "wrong key")
                default:
                    return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
                }
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            }
        }

        let toast = ToastManager()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)
        await vm.scanWiFiForBridgeMode(refresh: true)
        let scanCall = try XCTUnwrap(recorder.calls(for: "repeater.scan").first)
        XCTAssertEqual(try scanCall.paramsJSONObject()["all_band"] as? Bool, true)
        XCTAssertEqual(try scanCall.paramsJSONObject()["dfs"] as? Bool, true)

        let ap = try XCTUnwrap(vm.bridgeScanAPs.first)

        let res1 = await vm.applyNetworkMode(.relay, ap: ap, key: "err1", supportsSecondWAN: false)
        XCTAssertFalse(res1)
        XCTAssertEqual(toast.currentToast?.message, L10n.Internet.MultiWAN.failedConnectUpstreamWifi)

        let res2 = await vm.applyNetworkMode(.relay, ap: ap, key: "err2", supportsSecondWAN: false)
        XCTAssertFalse(res2)
        XCTAssertEqual(toast.currentToast?.message, L10n.Internet.MultiWAN.failedToObtainIpAddress)

        let res3 = await vm.applyNetworkMode(.relay, ap: ap, key: "err3", supportsSecondWAN: false)
        XCTAssertFalse(res3)
        XCTAssertEqual(toast.currentToast?.message, L10n.Internet.MultiWAN.lanSubnetConflictsUpstreamWifi)

        let res4 = await vm.applyNetworkMode(.relay, ap: ap, key: "err4", supportsSecondWAN: false)
        XCTAssertFalse(res4)
        XCTAssertEqual(toast.currentToast?.message, L10n.Internet.MultiWAN.incorrectWifiPasswordCheckTry)

        let res4eap = await vm.applyNetworkMode(.relay, ap: ap, key: "err4", identity: "alice", supportsSecondWAN: false)
        XCTAssertFalse(res4eap)
        XCTAssertEqual(toast.currentToast?.message, L10n.Internet.MultiWAN.enterpriseWifiAuthenticationFailedCheck)
    }

    // MARK: - Iteration 2 Remediation Coverage

    func testRepeaterConnectRejectsEAPWhenUnsupportedAndSendsRandomMAC() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "repeater.connect":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            case "repeater.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["state": 2, "ssid": "HomePSK"])
            case "repeater.get_saved_ap_list":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["res": []])
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            }
        }

        let toast = ToastManager()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)

        let eapAP = RepeaterScanAP(
            ssid: "Corp-8021X",
            bssid: "AA:BB:CC:DD:EE:10",
            band: "5g",
            channel: 44,
            signal: -55,
            encryption: RepeaterEncryption(enabled: true, description: "WPA2 802.1X")
        )
        vm.prepareConnectSheet(for: eapAP)
        vm.connectKey = "secret123"
        let eapRejected = await vm.connectRepeaterFromForm(supportsEAP: false)
        XCTAssertFalse(eapRejected)
        XCTAssertTrue(recorder.calls(for: "repeater.connect").isEmpty)
        XCTAssertTrue(toast.currentToast?.message.contains("不支持") == true || toast.currentToast?.message.contains("EAP") == true)

        let pskAP = RepeaterScanAP(
            ssid: "HomePSK",
            bssid: "AA:BB:CC:DD:EE:20",
            band: "5g",
            channel: 36,
            signal: -48,
            encryption: RepeaterEncryption(enabled: true, description: "PSK")
        )
        vm.prepareConnectSheet(for: pskAP)
        vm.connectKey = "secret123"
        vm.connectMacMode = "random"
        let expectedRandomMAC = vm.connectRandomMac
        XCTAssertFalse(expectedRandomMAC.isEmpty)

        let pskConnected = await vm.connectRepeaterFromForm(supportsEAP: true)
        XCTAssertTrue(pskConnected)

        let connectCall = try XCTUnwrap(recorder.calls(for: "repeater.connect").first)
        let params = try connectCall.paramsJSONObject()
        let macObj = try XCTUnwrap(params["macaddr"] as? [String: Any])
        XCTAssertEqual(macObj["mode"] as? String, "random")
        XCTAssertEqual(macObj["macaddr"] as? String, expectedRandomMAC)
    }

    func testBridgeModeValidationRejectsEmptyCredentialsAndScanUses300sTimeout() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "cable.get_ports_config":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"{"ports":[{"name":"wan","mode":"wan","silk":"WAN"}]}"#
                )
            case "network.check_wan_cable":
                let params = try call.paramsJSONObject()
                if params["usbwan"] as? Bool == true {
                    return try M2MockURLProtocol.apiError(id: call.id, errCode: -4, errMsg: "Unsupported")
                }
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["cable_enabled": false, "macclone_enabled": false])
            case "repeater.scan":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"{"res":[{"ssid":"OpenGuest","bssid":"11:22:33:44:55:77","band":"2g","channel":6,"signal":-60,"encryption":{"enabled":false,"description":""}}]}"#
                )
            case "netmode.set_mode":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            }
        }

        let toast = ToastManager()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)

        await vm.scanWiFiForBridgeMode(refresh: true)
        let scanCall = try XCTUnwrap(recorder.calls(for: "repeater.scan").first)
        XCTAssertEqual(scanCall.timeoutInterval, 300)

        let pskAP = RepeaterScanAP(
            ssid: "HomeWiFi",
            encryption: RepeaterEncryption(enabled: true, description: "PSK")
        )
        let missingPSKKey = await vm.applyNetworkMode(.relay, ap: pskAP, key: "", supportsSecondWAN: false)
        XCTAssertFalse(missingPSKKey)
        XCTAssertEqual(toast.currentToast?.message, L10n.Internet.pleaseEnterTheWifiPassword)
        XCTAssertTrue(recorder.calls(for: "netmode.set_mode").isEmpty)
        XCTAssertTrue(recorder.calls(for: "network.check_wan_cable").isEmpty)

        let eapAP = RepeaterScanAP(
            ssid: "CorpWiFi",
            encryption: RepeaterEncryption(enabled: true, description: "WPA2 802.1X")
        )
        let missingEAPIdentity = await vm.applyNetworkMode(.wds, ap: eapAP, key: "secret", identity: "", supportsSecondWAN: false)
        XCTAssertFalse(missingEAPIdentity)
        XCTAssertEqual(toast.currentToast?.message, L10n.Internet.n8021xEnterpriseRequiresIdentity)
        XCTAssertTrue(recorder.calls(for: "netmode.set_mode").isEmpty)

        let unsupportedEAP = await vm.applyNetworkMode(.relay, ap: eapAP, key: "secret", identity: "alice", supportsSecondWAN: false, supportsEAP: false)
        XCTAssertFalse(unsupportedEAP)
        XCTAssertTrue(recorder.calls(for: "netmode.set_mode").isEmpty)

        let openAP = try XCTUnwrap(vm.bridgeScanAPs.first)
        let openOK = await vm.applyNetworkMode(.relay, ap: openAP, key: nil, supportsSecondWAN: false)
        XCTAssertTrue(openOK)
        XCTAssertEqual(recorder.calls(for: "netmode.set_mode").count, 1)
    }

    func testModemSlotSwitchAndTrafficAndSlotFailoverSave() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "system.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["system": ["mode": 0]])
            case "cable.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["status": 1, "protocol": "dhcp"])
            case "cable.get_ports_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["ports": []])
            case "cable.get_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["protocol": "dhcp"])
            case "network.check_wan_cable":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["cable_enabled": true, "macclone_enabled": false])
            case "tethering.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["status": 0, "devices": []])
            case "tethering.get_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [])
            case "modem.get_modems_info":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: """
                    [
                      {
                        "bus": "1-1",
                        "type": 1,
                        "vendor": "Quectel",
                        "name": "RM520N",
                        "status": 1,
                        "current_sim_slot": 0,
                        "simcard": [
                          {"slot": 0, "type": 0, "status": 1, "iccid": "8986000001", "carrier": "CMCC"},
                          {"slot": 1, "type": 0, "status": 1, "iccid": "8986000002", "carrier": "CUCC"}
                        ]
                      }
                    ]
                    """
                )
            case "modem.get_profile_list":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["active_slots": [], "custom_profiles": []])
            case "modem.get_sim_config":
                let params = try call.paramsJSONObject()
                let slot = params["slot"] as? Int ?? 0
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["apn": slot == 1 ? "3gnet" : "cmnet", "protocol": "qcm"])
            case "modem.get_traffic_config":
                let params = try call.paramsJSONObject()
                let slot = params["slot"] as? Int ?? 0
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: """
                    {
                      "traffic": {"slot": \(slot), "type": 0, "traffic_total": "1048576"},
                      "limit": {"enable": false, "threshold": 5368709120, "unit": "GB", "reset_period": "month", "hour": "0", "day": "1", "slot": \(slot), "type": 0, "save_to_flash": false}
                    }
                    """
                )
            case "modem.get_slot_failover_config":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"{"enable_switch":false,"slot_priority":[0,1],"enable_timing":false,"hour":"00","min":"00"}"#
                )
            case "modem.set_traffic_config", "modem.set_slot_failover_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            }
        }

        let toast = ToastManager()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)
        await vm.loadInternetAccess(systemInfo: mt3600beSystemInfo())

        XCTAssertEqual(vm.selectedModemBus, "1-1")
        XCTAssertEqual(vm.selectedModemSlot, 0)
        XCTAssertEqual(vm.modemTrafficUsedBytes, 1_048_576)
        XCTAssertEqual(vm.modemFailoverSlotPriority, [0, 1])

        await vm.selectModemSlot(1)
        XCTAssertEqual(vm.selectedModemSlot, 1)
        XCTAssertEqual(vm.modemFormAPN, "3gnet")
        let simCfgCalls = recorder.calls(for: "modem.get_sim_config")
        XCTAssertEqual(try simCfgCalls.last?.paramsJSONObject()["slot"] as? Int, 1)
        let trafficGetCalls = recorder.calls(for: "modem.get_traffic_config")
        XCTAssertEqual(try trafficGetCalls.last?.paramsJSONObject()["slot"] as? Int, 1)

        vm.modemTrafficLimitEnabled = true
        vm.modemTrafficThreshold = "10"
        vm.modemTrafficUnit = "GB"
        vm.modemTrafficSaveToFlash = true
        await vm.saveModemTrafficConfigFromForm()

        let setTrafficCall = try XCTUnwrap(recorder.calls(for: "modem.set_traffic_config").first)
        let setTrafficBody = try setTrafficCall.paramsJSONObject()
        XCTAssertEqual(setTrafficBody["bus"] as? String, "1-1")
        XCTAssertEqual(setTrafficBody["slot"] as? Int, 1)
        let limitBody = try XCTUnwrap(setTrafficBody["limit"] as? [String: Any])
        XCTAssertEqual(limitBody["enable"] as? Bool, true)
        XCTAssertEqual((limitBody["threshold"] as? NSNumber)?.int64Value, 10_737_418_240)
        XCTAssertEqual(limitBody["unit"] as? String, "GB")
        XCTAssertEqual(limitBody["save_to_flash"] as? Bool, true)

        vm.modemFailoverEnabled = true
        vm.modemFailoverSlotPriority = [1, 0]
        vm.modemFailoverTimingEnabled = true
        vm.modemFailoverHour = "04"
        vm.modemFailoverMinute = "15"
        await vm.saveModemSlotFailoverConfigFromForm()

        let setFailoverCall = try XCTUnwrap(recorder.calls(for: "modem.set_slot_failover_config").first)
        let setFailoverBody = try setFailoverCall.paramsJSONObject()
        XCTAssertEqual(setFailoverBody["bus"] as? String, "1-1")
        XCTAssertEqual(setFailoverBody["enable_switch"] as? Bool, true)
        XCTAssertEqual(setFailoverBody["slot_priority"] as? [Int], [1, 0])
        XCTAssertEqual(setFailoverBody["enable_timing"] as? Bool, true)
        XCTAssertEqual(setFailoverBody["hour"] as? String, "04")
        XCTAssertEqual(setFailoverBody["min"] as? String, "15")
    }

    func testSystemInfoNilToPopulatedReloadUpdatesModemAndTetheringGating() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "system.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["system": ["mode": 0]])
            case "cable.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["status": 1, "protocol": "dhcp"])
            case "cable.get_ports_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["ports": []])
            case "cable.get_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["protocol": "dhcp"])
            case "network.check_wan_cable":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["cable_enabled": true, "macclone_enabled": false])
            case "tethering.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["status": 0, "devices": []])
            case "tethering.get_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [])
            case "modem.get_modems_info":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"[{"bus":"1-1","type":1,"vendor":"Quectel","name":"RM520N","status":0,"current_sim_slot":0,"simcard":[{"slot":0,"type":0,"status":1,"iccid":"898600999","carrier":"CMCC"}]}]"#
                )
            case "modem.get_profile_list":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["active_slots": [], "custom_profiles": []])
            case "modem.get_sim_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["apn": "cmnet", "protocol": "qcm"])
            case "modem.get_traffic_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [])
            case "modem.get_slot_failover_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [])
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            }
        }

        let vm = InternetViewModel(rpcClient: client, toastManager: ToastManager())

        await vm.loadInternetAccess(systemInfo: nil)
        XCTAssertTrue(vm.attachedUSBModems.isEmpty)
        XCTAssertFalse(vm.isTetheringSupported(systemInfo: nil))
        XCTAssertTrue(recorder.calls(for: "modem.get_modems_info").isEmpty)

        let info = mt3600beSystemInfo()
        await vm.loadInternetAccess(systemInfo: info)
        XCTAssertEqual(vm.attachedUSBModems.count, 1)
        XCTAssertTrue(vm.shouldShowUSBModemSection)
        XCTAssertTrue(vm.isTetheringSupported(systemInfo: info))
        XCTAssertEqual(recorder.calls(for: "modem.get_modems_info").count, 1)
    }
}
