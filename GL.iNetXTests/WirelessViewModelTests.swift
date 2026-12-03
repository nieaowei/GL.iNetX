import Foundation
import XCTest
@testable import GL_iNetX

@MainActor
final class WirelessViewModelTests: XCTestCase {
    override func tearDown() {
        M2MockURLProtocol.reset()
        super.tearDown()
    }

    private func mt3600beSystemInfo(mlo: Bool = true) -> SystemInfoResponse {
        SystemInfoResponse(
            model: "mt3600be",
            hardwareFeature: HardwareFeature(radio: "2g,5g", meshButton: false),
            softwareFeature: SoftwareFeature(mlo: mlo, dfsSupport: true)
        )
    }

    // MARK: - F2.5 Wireless ViewModel

    func testLoadWirelessSuppressesLPMMinus32601AndFiltersHalow0() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "wifi.get_config":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"""
                    {
                      "res": [
                        {
                          "band": "2G",
                          "device": "MT7993_1_1",
                          "txpower": "Max",
                          "hwmode": "11b/g/n/ax/be",
                          "hwmodes": ["11ax/be", "11b/g/n/ax/be"],
                          "htmode": "auto",
                          "htmodes": {"11ax/be": 40, "auto": true, "11b/g/n/ax/be": 40},
                          "channel": 0,
                          "channels": [{"channel": 1, "dfs": false, "psc": false}, {"channel": 6, "dfs": false, "psc": false}],
                          "encryptions": ["none", "psk2", "sae-mixed"],
                          "ifaces": [
                            {"name": "ra0", "init": true, "enabled": true, "guest": false, "iot": false, "ssid": "GL-2G", "encryption": "psk2", "key": "12345678", "hidden": false, "random_bssid": true},
                            {"name": "guest2g", "init": false, "enabled": false, "guest": true, "iot": false, "ssid": "GL-Guest", "encryption": "psk2", "key": "goodlife", "hidden": false, "random_bssid": true}
                          ]
                        },
                        {
                          "band": "5G",
                          "device": "MT7993_1_2",
                          "txpower": "Max",
                          "hwmode": "11a/n/ac/ax/be",
                          "hwmodes": ["11ax/be", "11a/n/ac/ax/be"],
                          "htmode": "80",
                          "htmodes": {"11ax/be": 160, "11a/n/ac/ax/be": 160, "auto": false},
                          "channel": 36,
                          "channels": [
                            {"channel": 36, "dfs": false, "psc": false},
                            {"channel": 40, "dfs": false, "psc": false},
                            {"channel": 44, "dfs": false, "psc": false},
                            {"channel": 48, "dfs": false, "psc": false},
                            {"channel": 52, "dfs": true, "psc": false},
                            {"channel": 56, "dfs": true, "psc": false},
                            {"channel": 60, "dfs": true, "psc": false},
                            {"channel": 64, "dfs": true, "psc": false}
                          ],
                          "encryptions": ["none", "psk2", "sae", "sae-mixed"],
                          "ifaces": [
                            {"name": "rai0", "init": true, "enabled": true, "guest": false, "iot": false, "ssid": "GL-5G", "encryption": "sae-mixed", "key": "12345678", "hidden": false, "random_bssid": true}
                          ]
                        }
                      ],
                      "wireless_country": "CN",
                      "dfs_support": true,
                      "bandmode": []
                    }
                    """#
                )
            case "wifi.get_status":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"{"res":[{"state":"ready","band":"5g","name":"MT7993_1_2","channel":44},{"state":"ready","band":"2g","name":"MT7993_1_1","channel":8},{"state":"ready","band":"s1g","name":"halow0"}]}"#
                )
            case "wifi.get_environment_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["use_environment": 0])
            case "lpm.get_status":
                return try M2MockURLProtocol.rpcError(id: call.id, code: -32601, message: "Method not found")
            case "wifi.get_mlo_config":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"{"res":{"mlo_bandsupport":["2g","5g"],"random_bssid":true,"encryptions":["none","psk2","sae-mixed"],"ifaces":[{"name":"mld0","init":true,"mlo_enable":true,"mlo_band":["2g","5g"],"ssid":"Nekilc-MLO","encryption":"sae-mixed","key":"nieaowei","hidden":false,"guest":false}]}}"#
                )
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            }
        }

        let toast = ToastManager()
        let vm = WirelessViewModel(rpcClient: client, toastManager: toast, postSaveRefreshDelay: .zero)
        await vm.loadWireless(systemInfo: mt3600beSystemInfo(mlo: true))

        XCTAssertNil(vm.wirelessErrorMessage)
        XCTAssertNil(toast.currentToast)
        XCTAssertFalse(vm.isWifiSleep)
        XCTAssertEqual(vm.bands.map(\.normalizedBand), ["2g", "5g"])
        XCTAssertEqual(vm.statusItems.map(\.name), ["MT7993_1_2", "MT7993_1_1"])
        XCTAssertEqual(vm.useEnvironment, 0)
        XCTAssertEqual(vm.mloResult?.primaryIface?.ssid, "Nekilc-MLO")

        let band5G = vm.bands[1]
        var dfsDraft = vm.draft(for: band5G)
        dfsDraft.channel = 52
        XCTAssertTrue(vm.needsDFSConfirmation(band: band5G, draft: dfsDraft))
        var bw160Draft = vm.draft(for: band5G)
        bw160Draft.htmode = "160"
        XCTAssertTrue(vm.needsDFSConfirmation(band: band5G, draft: bw160Draft))
    }

    func testSaveWirelessTimeoutsAndValidationAndMLOBandSorting() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "wifi.get_config":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"{"res":[{"band":"2G","device":"MT7993_1_1","txpower":"Max","hwmode":"11b/g/n/ax/be","hwmodes":["11b/g/n/ax/be"],"htmode":"40","htmodes":{"11b/g/n/ax/be":40,"auto":true},"channel":6,"channels":[{"channel":6,"dfs":false}],"encryptions":["none","psk2","sae-mixed"],"ifaces":[{"name":"ra0","init":true,"enabled":true,"guest":false,"iot":false,"ssid":"GL-2G","encryption":"psk2","key":"12345678","hidden":false,"random_bssid":true},{"name":"guest2g","init":true,"enabled":true,"guest":true,"iot":false,"ssid":"GL-Guest","encryption":"psk2","key":"goodlife","hidden":false,"random_bssid":true}]}],"dfs_support":false,"bandmode":[]}"#
                )
            case "wifi.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["res": []])
            case "wifi.get_environment_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["use_environment": 1])
            case "lpm.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["wifi_sleep": 1])
            case "wifi.get_mlo_config":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"{"res":{"mlo_bandsupport":["2g","5g"],"random_bssid":true,"encryptions":["none","psk2","sae","sae-mixed"],"ifaces":[{"name":"mld0","init":true,"mlo_enable":true,"mlo_band":["2g","5g"],"ssid":"MyMLO","encryption":"sae-mixed","key":"12345678","hidden":false}]}}"#
                )
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            }
        }

        let toast = ToastManager()
        let vm = WirelessViewModel(rpcClient: client, toastManager: toast, postSaveRefreshDelay: .zero)
        await vm.loadWireless(systemInfo: mt3600beSystemInfo(mlo: true))
        XCTAssertTrue(vm.isWifiSleep)

        // 1. Save band radio settings -> wifi.set_config timeout 60s, includes mainIface fields
        let band2G = try XCTUnwrap(vm.bands.first)
        vm.updateDraft(for: band2G) { $0.txpower = "High" }
        let radioSaved = await vm.saveBandRadioSettings(band: band2G)
        XCTAssertTrue(radioSaved)
        let setConfigCalls = recorder.calls(for: "wifi.set_config")
        XCTAssertEqual(setConfigCalls.last?.timeoutInterval, 60)
        let radioParams = try setConfigCalls.last?.paramsJSONObject()
        XCTAssertEqual(radioParams?["txpower"] as? String, "High")
        XCTAssertEqual(radioParams?["ssid"] as? String, "GL-2G")
        XCTAssertEqual(radioParams?["encryption"] as? String, "psk2")
        XCTAssertEqual(radioParams?["key"] as? String, "12345678")
        XCTAssertEqual(radioParams?["hidden"] as? Bool, false)
        XCTAssertEqual(radioParams?["random_bssid"] as? Bool, true)

        // 2. Validation rejects 64-hex on sae-mixed before sending RPC
        let mainIface = try XCTUnwrap(band2G.mainIface)
        let badIfaceSave = await vm.saveIfaceConfig(
            iface: mainIface,
            enabled: true,
            ssid: "ValidSSID",
            encryption: "sae-mixed",
            key: String(repeating: "A", count: 64),
            hidden: false,
            randomBssid: true
        )
        XCTAssertFalse(badIfaceSave)
        XCTAssertEqual(recorder.calls(for: "wifi.set_config").count, 1)

        // 3. Delete guest interface sends init=false, enabled=false
        let guestIface = try XCTUnwrap(band2G.guestIface)
        let deleted = await vm.deleteGuestOrIoTIface(iface: guestIface)
        XCTAssertTrue(deleted)
        let deleteParams = try recorder.calls(for: "wifi.set_config").last?.paramsJSONObject()
        XCTAssertEqual(deleteParams?["init"] as? Bool, false)
        XCTAssertEqual(deleteParams?["enabled"] as? Bool, false)

        // 4. wifi.set_txpower uses 20s timeout
        let txOk = await vm.setTxPower(device: "MT7993_1_1", txpower: "Medium")
        XCTAssertTrue(txOk)
        XCTAssertEqual(recorder.calls(for: "wifi.set_txpower").last?.timeoutInterval, 20)

        // 5. MLO rejects single band when enabled, sorts ["5g","2g"] -> ["2g","5g"], uses 20s timeout
        vm.mloDraft.selectedBands = ["5g"]
        let badMLO = await vm.saveMLOConfig()
        XCTAssertFalse(badMLO)
        XCTAssertEqual(recorder.calls(for: "wifi.set_mlo_config").count, 0)

        vm.mloDraft.selectedBands = ["5g", "2g"]
        let goodMLO = await vm.saveMLOConfig()
        XCTAssertTrue(goodMLO)
        let mloCall = try XCTUnwrap(recorder.calls(for: "wifi.set_mlo_config").last)
        XCTAssertEqual(mloCall.timeoutInterval, 20)
        XCTAssertEqual(try mloCall.paramsJSONObject()["mlo_band"] as? [String], ["2g", "5g"])
    }

    // MARK: - F2.6 EasyMesh ViewModel

    func testEasyMeshGracefullyHandlesDisabledAnd20026001_20026007_20026012Errors() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "mesh.get_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["enabled": true, "mode": "controller"])
            case "mesh.get_lan_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["ip": "192.168.8.1", "mask": 24, "dns": []])
            case "mesh.get_connection_status":
                return try M2MockURLProtocol.apiError(id: call.id, errCode: 20026001, errMsg: "common error")
            case "mesh.get_topology":
                return try M2MockURLProtocol.rpcError(id: call.id, code: 20026012, message: "failed to get mesh topology")
            case "mesh.get_onbd_scan_status":
                return try M2MockURLProtocol.apiError(id: call.id, errCode: 20026007, errMsg: "failed to get onboarding scan status")
            case "mesh.trigger_onbd_scan":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            case "mesh.query_firmware_versions":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["versions": []])
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            }
        }

        let toast = ToastManager()
        let vm = WirelessViewModel(
            rpcClient: client,
            toastManager: toast,
            postSaveRefreshDelay: .zero,
            onboardingPollInterval: .milliseconds(10),
            onboardingPollTimeout: .milliseconds(100)
        )
        await vm.loadEasyMesh()

        XCTAssertFalse(vm.isMeshGracefullyDisabled)
        XCTAssertTrue(vm.meshDisabledErrorObserved)
        XCTAssertNil(vm.meshErrorMessage)
        XCTAssertNil(toast.currentToast)

        await vm.runOnboardingScanLoop()
        XCTAssertEqual(vm.onboardingScanStatus, "disabled")
        XCTAssertNil(toast.currentToast)
    }

    func testEasyMeshActionsTimeouts20026021AndNodeLifecycle() async throws {
        let recorder = M2RPCCallRecorder()
        let scanCallCounter = ScanCallCounter()

        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "mesh.get_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["enabled": true, "mode": ""])
            case "mesh.get_lan_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["ip": "192.168.8.1", "mask": 24, "dns": ["192.168.8.1"]])
            case "mesh.get_connection_status":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"{"initialized":true,"topology_optimization":{"state":"idle"},"pairing_status":"idle"}"#
                )
            case "mesh.get_topology":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"{"mac":"94:83:C4:F4:CC:6A","node_name":"Root","online":true,"properties":{"led":{"enabled":true}},"clients":[],"son_nodes":[{"mac":"94:83:C4:00:00:02","node_name":"Node2","online":true,"connection":"Ethernet","properties":{"led":{"enabled":false}},"clients":[{"mac":"AA:BB:CC:00:00:01"}],"son_nodes":[]}]}"#
                )
            case "mesh.query_firmware_versions":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"{"versions":[{"mac":"94:83:C4:00:00:02","current_version":"4.11.0","new_version":"4.11.1"}]}"#
                )
            case "mesh.set_config":
                let params = try call.paramsJSONObject()
                if params["enabled"] as? Bool == false {
                    return try M2MockURLProtocol.apiError(id: call.id, errCode: 20026021, errMsg: "operation_not_finished")
                }
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["ip": "192.168.8.1"])
            case "mesh.get_onbd_scan_status":
                let count = scanCallCounter.increment()
                if count == 1 {
                    return try M2MockURLProtocol.jsonResult(id: call.id, result: ["status": "scanning", "nodes": []])
                }
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"{"status":"succ","nodes":[{"mac":"94:83:C4:00:00:99","model":"GL-B3000","signal":-50}]}"#
                )
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            }
        }

        let toast = ToastManager()
        let vm = WirelessViewModel(
            rpcClient: client,
            toastManager: toast,
            postSaveRefreshDelay: .zero,
            onboardingPollInterval: .milliseconds(5),
            onboardingPollTimeout: .milliseconds(200)
        )
        await vm.loadEasyMesh(systemStatusMode: 7)
        XCTAssertEqual(vm.meshConfig?.mode, "agent")
        XCTAssertEqual(vm.flattenedTopologyNodes.count, 2)
        XCTAssertEqual(vm.meshFirmwareVersions["94:83:C4:00:00:02"]?.newVersion, "4.11.1")

        // 20026021 produces info toast, not error
        let resetResp = await vm.saveMeshConfig(enabled: false, mode: .controller)
        XCTAssertNil(resetResp)
        XCTAssertEqual(toast.currentToast?.style, .info)
        XCTAssertEqual(recorder.calls(for: "mesh.set_config").last?.timeoutInterval, 15)

        // Onboarding scan loop -> succ -> add_nodes (180s)
        await vm.runOnboardingScanLoop()
        XCTAssertEqual(vm.onboardingScanStatus, "succ")
        XCTAssertEqual(vm.onboardingScannedNodes.map(\.mac), ["94:83:C4:00:00:99"])

        let added = await vm.addNodes(macs: ["94:83:C4:00:00:99"])
        XCTAssertTrue(added)
        XCTAssertEqual(recorder.calls(for: "mesh.add_nodes").last?.timeoutInterval, 180)

        // remove_nodes (30s), node_opt (30s), set_node_name validation, query_firmware_versions (30s)
        let removed = await vm.removeNodes(macs: ["94:83:C4:00:00:02"])
        XCTAssertTrue(removed)
        XCTAssertEqual(recorder.calls(for: "mesh.remove_nodes").last?.timeoutInterval, 30)

        let ledOk = await vm.setNodeLED(mac: "94:83:C4:00:00:02", enabled: true)
        XCTAssertTrue(ledOk)
        XCTAssertEqual(recorder.calls(for: "mesh.node_opt").last?.timeoutInterval, 30)

        let badName = await vm.setNodeName(mac: "94:83:C4:00:00:02", name: String(repeating: "x", count: 33))
        XCTAssertFalse(badName)
        XCTAssertEqual(recorder.calls(for: "mesh.set_node_name").count, 0)

        // 11 CJK chars = 11 Characters but 33 UTF-8 bytes -> rejected
        let badUTF8Name = await vm.setNodeName(mac: "94:83:C4:00:00:02", name: "一二三四五六七八九十一")
        XCTAssertFalse(badUTF8Name)
        XCTAssertEqual(recorder.calls(for: "mesh.set_node_name").count, 0)

        // 10 CJK chars + 2 ASCII = 32 UTF-8 bytes -> accepted
        let maxUTF8Name = await vm.setNodeName(mac: "94:83:C4:00:00:02", name: "一二三四五六七八九十ab")
        XCTAssertTrue(maxUTF8Name)
        XCTAssertEqual(recorder.calls(for: "mesh.set_node_name").count, 1)

        let goodName = await vm.setNodeName(mac: "94:83:C4:00:00:02", name: "Study")
        XCTAssertTrue(goodName)
        XCTAssertEqual(recorder.calls(for: "mesh.set_node_name").count, 2)

        XCTAssertEqual(recorder.calls(for: "mesh.query_firmware_versions").last?.timeoutInterval, 30)

        let upgraded = await vm.upgradeNodeFirmware(mac: "94:83:C4:00:00:02")
        XCTAssertTrue(upgraded)
        XCTAssertEqual(recorder.calls(for: "mesh.upgrade_start_req").count, 1)
    }

    func testEasyMeshWhenConfigDisabledSkipsStatusAndTopologyCallsAndHandlesEnvAndToggle() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "mesh.get_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["enabled": false, "mode": "controller"])
            case "mesh.get_lan_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["ip": "192.168.8.1", "mask": 24, "dns": []])
            case "mesh.start_topology_optimization":
                return try M2MockURLProtocol.apiError(id: call.id, errCode: 20026021, errMsg: "operation_not_finished")
            case "wifi.get_config":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"{"res":[{"band":"2G","device":"MT7993_1_1","txpower":"Max","hwmode":"11ax/be","hwmodes":["11ax/be"],"htmode":"40","htmodes":{"11ax/be":40},"channel":1,"channels":[{"channel":1,"dfs":false}],"encryptions":["psk2"],"ifaces":[{"name":"ra0","init":true,"enabled":true,"guest":false,"iot":false,"ssid":"GL-2G","encryption":"psk2","key":"12345678","hidden":false,"random_bssid":true}]}],"bandmode":[]}"#
                )
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            }
        }

        let toast = ToastManager()
        let vm = WirelessViewModel(rpcClient: client, toastManager: toast, postSaveRefreshDelay: .zero)
        await vm.loadEasyMesh()

        XCTAssertTrue(vm.isMeshGracefullyDisabled)
        XCTAssertNil(vm.meshErrorMessage)
        XCTAssertNil(toast.currentToast)
        XCTAssertEqual(recorder.calls(for: "mesh.get_connection_status").count, 0)
        XCTAssertEqual(recorder.calls(for: "mesh.get_topology").count, 0)

        let optOk = await vm.startTopologyOptimization()
        XCTAssertFalse(optOk)
        XCTAssertEqual(toast.currentToast?.style, .info)

        // Indoor (1) reloads wifi.get_config; Outdoor (0) does not
        let env1 = await vm.saveEnvironmentConfig(1)
        XCTAssertTrue(env1)
        XCTAssertEqual(recorder.calls(for: "wifi.get_config").count, 1)

        let env0 = await vm.saveEnvironmentConfig(0)
        XCTAssertTrue(env0)
        XCTAssertEqual(recorder.calls(for: "wifi.get_config").count, 1)
    }

    func testMLODisableWithClearedFieldsAndResetDraftOnEmptyIfaces() async throws {
        let recorder = M2RPCCallRecorder()
        let mloEmptyState = LockedFlag(false)
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "wifi.get_config":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"{"res":[{"band":"2G","device":"MT7993_1_1","txpower":"Max","hwmode":"11ax/be","hwmodes":["11ax/be"],"htmode":"40","htmodes":{"11ax/be":40},"channel":1,"channels":[{"channel":1,"dfs":false}],"encryptions":["none","psk2"],"ifaces":[{"name":"ra0","init":true,"enabled":true,"guest":false,"iot":false,"ssid":"OpenMain","encryption":"none","key":"","hidden":false,"random_bssid":false}]}],"bandmode":[]}"#
                )
            case "wifi.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["res": []])
            case "wifi.get_environment_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["use_environment": 0])
            case "lpm.get_status":
                return try M2MockURLProtocol.rpcError(id: call.id, code: -32601, message: "Method not found")
            case "wifi.get_mlo_config":
                if mloEmptyState.get() {
                    return M2MockURLProtocol.jsonResultString(
                        id: call.id,
                        rawJSON: #"{"res":{"mlo_bandsupport":["2g","5g"],"random_bssid":true,"encryptions":["none","psk2","sae-mixed"],"ifaces":[]}}"#
                    )
                }
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"{"res":{"mlo_bandsupport":["2g","5g"],"random_bssid":true,"encryptions":["none","psk2","sae-mixed"],"ifaces":[{"name":"mld0","init":true,"mlo_enable":true,"mlo_band":["2g","5g"],"ssid":"OldMLO","encryption":"sae-mixed","key":"12345678","hidden":false}]}}"#
                )
            case "wifi.set_mlo_config":
                let params = try call.paramsJSONObject()
                if params["init"] as? Bool == false {
                    mloEmptyState.set(true)
                }
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            }
        }

        let toast = ToastManager()
        let vm = WirelessViewModel(rpcClient: client, toastManager: toast, postSaveRefreshDelay: .zero)
        await vm.loadWireless(systemInfo: mt3600beSystemInfo(mlo: true))

        // Open encryption main iface omits "key" in saveBandRadioSettings
        let band2G = try XCTUnwrap(vm.bands.first)
        let savedRadio = await vm.saveBandRadioSettings(band: band2G)
        XCTAssertTrue(savedRadio)
        let radioParams = try recorder.calls(for: "wifi.set_config").last?.paramsJSONObject()
        XCTAssertEqual(radioParams?["ssid"] as? String, "OpenMain")
        XCTAssertEqual(radioParams?["encryption"] as? String, "none")
        XCTAssertNil(radioParams?["key"])

        // Disabling initialized MLO succeeds even when SSID, key, and bands are cleared
        XCTAssertTrue(vm.mloDraft.isInitialized)
        vm.mloDraft.mloEnable = false
        vm.mloDraft.ssid = ""
        vm.mloDraft.key = ""
        vm.mloDraft.selectedBands = []

        let disabled = await vm.saveMLOConfig()
        XCTAssertTrue(disabled)
        let toggleCall = try XCTUnwrap(recorder.calls(for: "wifi.set_mlo_config").last)
        XCTAssertEqual(toggleCall.timeoutInterval, 20)
        let toggleParams = try toggleCall.paramsJSONObject()
        XCTAssertEqual(toggleParams["init"] as? Bool, true)
        XCTAssertEqual(toggleParams["name"] as? String, "mld0")
        XCTAssertEqual(toggleParams["mlo_enable"] as? Bool, false)
        XCTAssertNil(toggleParams["ssid"])

        // Deleting MLO when router returns empty ifaces resets mloDraft cleanly
        let deleted = await vm.deleteMLOConfig()
        XCTAssertTrue(deleted)
        XCTAssertFalse(vm.mloDraft.isInitialized)
        XCTAssertFalse(vm.mloDraft.mloEnable)
        XCTAssertEqual(vm.mloDraft.ssid, "")
        XCTAssertEqual(vm.mloDraft.key, "")
    }

    func testApplyWirelessConfigClampsOutOfRangeInitialChannelAndMeshDisabledWhenConfigMissing() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "wifi.get_config":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"""
                    {
                      "res": [
                        {
                          "band": "5G",
                          "device": "MT7993_1_2",
                          "txpower": "Max",
                          "hwmode": "11a/n/ac/ax/be",
                          "hwmodes": ["11a/n/ac/ax/be"],
                          "htmode": "160",
                          "htmodes": {"11a/n/ac/ax/be": 160},
                          "channel": 149,
                          "channels": [
                            {"channel": 36, "dfs": false},
                            {"channel": 40, "dfs": false},
                            {"channel": 44, "dfs": false},
                            {"channel": 48, "dfs": false},
                            {"channel": 52, "dfs": true},
                            {"channel": 56, "dfs": true},
                            {"channel": 60, "dfs": true},
                            {"channel": 64, "dfs": true},
                            {"channel": 149, "dfs": false}
                          ],
                          "encryptions": ["sae-mixed"],
                          "ifaces": [
                            {"name": "rai0", "init": true, "enabled": true, "guest": false, "iot": false, "ssid": "GL-5G", "encryption": "sae-mixed", "key": "12345678", "hidden": false, "random_bssid": true}
                          ]
                        }
                      ],
                      "dfs_support": true,
                      "bandmode": []
                    }
                    """#
                )
            case "wifi.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["res": []])
            case "wifi.get_environment_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["use_environment": 0])
            case "lpm.get_status":
                return try M2MockURLProtocol.rpcError(id: call.id, code: -32601, message: "Method not found")
            case "mesh.get_config":
                return try M2MockURLProtocol.apiError(id: call.id, errCode: 20026001, errMsg: "common error")
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            }
        }

        let toast = ToastManager()
        let vm = WirelessViewModel(rpcClient: client, toastManager: toast, postSaveRefreshDelay: .zero)
        await vm.loadWireless(systemInfo: mt3600beSystemInfo(mlo: false))

        let band5G = try XCTUnwrap(vm.bands.first)
        let draft = vm.draft(for: band5G)
        XCTAssertEqual(draft.htmode, "160")
        XCTAssertEqual(draft.channel, 0)
        XCTAssertTrue(band5G.channelOptions(for: draft.htmode, dfsSupport: vm.dfsSupport).contains(where: { $0.channel == draft.channel }))

        await vm.loadEasyMesh()
        XCTAssertNil(vm.meshConfig)
        XCTAssertTrue(vm.isMeshGracefullyDisabled)
        XCTAssertNil(vm.meshErrorMessage)
    }

    func testRapidStartOnboardingScanRestartKeepsIsScanningTrueUntilActiveScanCompletes() async throws {
        let recorder = M2RPCCallRecorder()
        let triggerCounter = ScanCallCounter()
        let allowScan2Complete = LockedFlag(false)

        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "mesh.trigger_onbd_scan":
                let count = triggerCounter.increment()
                if count == 1 {
                    // Hold Task 1's trigger RPC in-flight briefly so Task 2 supersedes it while in-flight.
                    Thread.sleep(forTimeInterval: 0.06)
                }
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            case "mesh.get_onbd_scan_status":
                if allowScan2Complete.get() {
                    return M2MockURLProtocol.jsonResultString(
                        id: call.id,
                        rawJSON: #"{"status":"succ","nodes":[{"mac":"94:83:C4:00:00:77","model":"GL-B3000","signal":-48}]}"#
                    )
                }
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["status": "scanning", "nodes": []])
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            }
        }

        let toast = ToastManager()
        let vm = WirelessViewModel(
            rpcClient: client,
            toastManager: toast,
            postSaveRefreshDelay: .zero,
            onboardingPollInterval: .milliseconds(15),
            onboardingPollTimeout: .seconds(2)
        )

        vm.startOnboardingScan()
        // Wait until Task 1 has invoked trigger_onbd_scan and is suspended on it.
        for _ in 0..<50 where recorder.calls(for: "mesh.trigger_onbd_scan").isEmpty {
            try await Task.sleep(for: .milliseconds(5))
        }
        XCTAssertFalse(recorder.calls(for: "mesh.trigger_onbd_scan").isEmpty)

        // Immediately start Task 2 while Task 1's RPC is still in-flight.
        vm.startOnboardingScan()
        XCTAssertTrue(vm.isScanningOnboarding)

        // Wait past Task 1's 60ms trigger sleep so Task 1 exits and hits its defer.
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertTrue(vm.isScanningOnboarding, "Cancelled Task 1 must not clobber Task 2's active isScanningOnboarding")

        // Now allow Task 2 to finish cleanly.
        allowScan2Complete.set(true)
        for _ in 0..<100 where vm.isScanningOnboarding {
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertFalse(vm.isScanningOnboarding)
        XCTAssertEqual(vm.onboardingScanStatus, "succ")
        XCTAssertEqual(vm.onboardingScannedNodes.map(\.mac), ["94:83:C4:00:00:77"])
    }
}

private final class LockedFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var value: Bool

    init(_ value: Bool) {
        self.value = value
    }

    func get() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return value
    }

    func set(_ newValue: Bool) {
        lock.lock()
        value = newValue
        lock.unlock()
    }
}

private final class ScanCallCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var value = 0

    func increment() -> Int {
        lock.lock()
        defer { lock.unlock() }
        value += 1
        return value
    }
}
