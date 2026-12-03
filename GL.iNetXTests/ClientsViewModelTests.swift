import Foundation
import XCTest
@testable import GL_iNetX

@MainActor
final class ClientsViewModelTests: XCTestCase {
    override func tearDown() {
        M2MockURLProtocol.reset()
        super.tearDown()
    }

    private func mt3600beSystemInfo(vlan: Bool = true, vpn: Bool = true) -> SystemInfoResponse {
        SystemInfoResponse(
            model: "mt3600be",
            countryCode: "CN",
            hardwareFeature: HardwareFeature(novlan: !vlan),
            softwareFeature: SoftwareFeature(vpn: vpn, vlan: vlan)
        )
    }

    // MARK: - Clients Loading, Filtering, Sorting & Polling

    func testLoadClientsFiltersTypes5And6PinsSelfAndPollsWithoutToastSpam() async throws {
        let recorder = M2RPCCallRecorder()
        let pollLock = NSLock()
        nonisolated(unsafe) var listCallCount = 0

        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "system.get_status":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"{"system":{"mode":0,"netnat_enabled":true,"sqm_enabled":false,"prio_enabled":false,"qos_enabled":false,"content_protection_enabled":false,"flow_statistics_enabled":false,"time_sync_status":true,"dpi_info":{"status":"0"}},"network":[{"interface":"wan","online":true,"up":true}]}"#
                )
            case "clients.get_list":
                pollLock.lock()
                listCallCount += 1
                let count = listCallCount
                pollLock.unlock()

                if count >= 2 {
                    return try M2MockURLProtocol.rpcError(id: call.id, code: -32001, message: "transient poll error")
                }

                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"""
                    {
                      "clients": [
                        {"mac":"00:11:22:33:44:05","ip":"192.168.8.5","name":"HiddenMesh","type":5,"online":true,"remote":false,"online_time":100,"tx":0,"rx":0,"limit_tx":0,"limit_rx":0,"total_tx":"0","total_rx":"0"},
                        {"mac":"00:11:22:33:44:06","ip":"192.168.8.6","name":"HiddenType6","type":6,"online":true,"remote":false,"online_time":100,"tx":0,"rx":0,"limit_tx":0,"limit_rx":0,"total_tx":"0","total_rx":"0"},
                        {"mac":"C2:29:68:50:6D:14","ip":"192.168.8.104","name":"iPhone","type":9,"is_mld":true,"online":true,"remote":false,"online_time":500,"tx":100,"rx":200,"limit_tx":0,"limit_rx":0,"total_tx":"1000","total_rx":"2000"},
                        {"mac":"06:35:19:2F:4E:68","ip":"192.168.8.215","name":"MacBookPro","type":9,"is_mld":true,"online":true,"remote":true,"online_time":100,"tx":50,"rx":60,"limit_tx":0,"limit_rx":0,"total_tx":"3000","total_rx":"4000"}
                      ]
                    }
                    """#
                )
            case "clients.get_status":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"{"cable_total":0,"wireless_total":2,"auto_remove_offline":false}"#
                )
            case "black_white_list.get_config":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"mode":"black"}"#)
            case "vlan_subnet.get_static_bind_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"static_bind_list":[]}"#)
            case "vlan_subnet.get_subnets":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"subnets":[{"display_name":"main","ip":"192.168.8.1","netmask":"255.255.255.0"}]}"#)
            case "vpn-client.get_vpn_using_status":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"[{"mac":"06:35:19:2F:4E:68","status":1}]"#
                )
            case "vpn-client.get_tunnel":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"{"max_tunnels":5,"global_enabled":true,"tunnels":[],"default_tunnels":[]}"#
                )
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            }
        }

        let toast = ToastManager()
        let vm = ClientsViewModel(rpcClient: client, toastManager: toast, pollInterval: .milliseconds(25))
        vm.startClientsPolling(systemInfo: mt3600beSystemInfo())

        // Wait for initial load + at least one background poll failure
        try await Task.sleep(for: .milliseconds(160))
        vm.stopClientsPolling()

        XCTAssertTrue(vm.hasLoadedClients)
        XCTAssertFalse(vm.isLoadingClients)
        XCTAssertNil(vm.clientsErrorMessage)
        XCTAssertNil(toast.currentToast, "Background poll failure must NOT spam error toasts")
        XCTAssertNotNil(vm.lastBackgroundRefreshError)

        // Types 5 and 6 excluded; self device pinned first on onlineTime sort
        XCTAssertEqual(vm.onlineClients.map(\.normalizedMAC), ["06:35:19:2F:4E:68", "C2:29:68:50:6D:14"])
        XCTAssertEqual(vm.vpnUsingItem(for: vm.onlineClients[0])?.usingState, .using)
    }

    // MARK: - Speed Limit (`qos`) 30s Timeout & NetNat Blocking

    func testSpeedLimitUses30sTimeoutAndRespectsNetNatConflict() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "qos.set_speed_limit_rule", "qos.remove_speed_limit_rule":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{}"#)
            default:
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{}"#)
            }
        }

        let toast = ToastManager()
        let vm = ClientsViewModel(rpcClient: client, toastManager: toast)

        // When netnat is enabled, speed limit is blocked before sending RPC
        vm.systemStatus = ClientsSystemStatusResponse(
            system: ClientsSystemDetail(mode: 0, netnatEnabled: true),
            network: []
        )
        let blockedResult = await vm.setSpeedLimit(
            mac: "c2:29:68:50:6d:14",
            downloadKBps: 1024,
            uploadKBps: 512,
            systemInfo: mt3600beSystemInfo()
        )
        XCTAssertFalse(blockedResult)
        XCTAssertTrue(recorder.calls(for: "qos.set_speed_limit_rule").isEmpty)

        // When conflicts are cleared, calls qos.set_speed_limit_rule with 30s timeout
        vm.systemStatus = ClientsSystemStatusResponse(
            system: ClientsSystemDetail(mode: 0, netnatEnabled: false),
            network: []
        )
        let ok = await vm.setSpeedLimit(
            mac: "c2:29:68:50:6d:14",
            downloadKBps: 2048,
            uploadKBps: 1024,
            systemInfo: mt3600beSystemInfo()
        )
        XCTAssertTrue(ok)
        let call = try XCTUnwrap(recorder.calls(for: "qos.set_speed_limit_rule").first)
        XCTAssertEqual(call.timeoutInterval, 30)
        let params = try call.paramsJSONObject()
        XCTAssertEqual(params["mac"] as? String, "C2:29:68:50:6D:14")
        XCTAssertEqual(params["download"] as? Int, 2048)
        XCTAssertEqual(params["upload"] as? Int, 1024)
    }

    // MARK: - Static Bind (`vlan_subnet`) & Error Mapping

    private final class MutableErrorBox: @unchecked Sendable {
        private let lock = NSLock()
        private var code: Int? = -22

        func get() -> Int? {
            lock.lock()
            defer { lock.unlock() }
            return code
        }

        func set(_ newValue: Int?) {
            lock.lock()
            code = newValue
            lock.unlock()
        }
    }

    func testStaticBindUsesVlanSubnetAndMapsMinus21To23() async throws {
        let recorder = M2RPCCallRecorder()
        let errorBox = MutableErrorBox()

        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "vlan_subnet.add_static_bind":
                if let code = errorBox.get() {
                    return try M2MockURLProtocol.rpcError(id: call.id, code: code, message: "outside range")
                }
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{}"#)
            default:
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{}"#)
            }
        }

        let toast = ToastManager()
        let vm = ClientsViewModel(rpcClient: client, toastManager: toast)

        let failed = await vm.addStaticBind(
            name: "iPhone",
            mac: "c2-29-68-50-6d-14",
            ip: "192.168.9.10",
            hostname: "iPhone",
            oneClick: true,
            systemInfo: mt3600beSystemInfo(vlan: true)
        )
        XCTAssertFalse(failed)
        XCTAssertTrue(toast.currentToast?.message.contains("-22") == true)

        errorBox.set(nil)
        let succeeded = await vm.addStaticBind(
            name: "iPhone",
            mac: "c2-29-68-50-6d-14",
            ip: "192.168.8.150",
            hostname: "iPhone",
            oneClick: true,
            systemInfo: mt3600beSystemInfo(vlan: true)
        )
        XCTAssertTrue(succeeded)
        let addCalls = recorder.calls(for: "vlan_subnet.add_static_bind")
        XCTAssertEqual(addCalls.count, 2)
        let params = try XCTUnwrap(addCalls.last?.paramsJSONObject())
        XCTAssertEqual(params["mac"] as? String, "C2:29:68:50:6D:14")
        XCTAssertEqual(params["one_click"] as? Bool, true)
    }

    // MARK: - Per-MAC VPN (`vpn-client.set_single_mac`)

    func testSetClientVPNTunnelsSendsUppercaseMAC() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{}"#)
        }

        let vm = ClientsViewModel(rpcClient: client, toastManager: ToastManager())
        let ok = await vm.setClientVPNTunnels(
            mac: "c2:29:68:50:6d:14",
            tunnelIDs: [ClientsFlexibleID(1), ClientsFlexibleID(3)],
            systemInfo: mt3600beSystemInfo()
        )
        XCTAssertTrue(ok)
        let call = try XCTUnwrap(recorder.calls(for: "vpn-client.set_single_mac").first)
        let params = try call.paramsJSONObject()
        XCTAssertEqual(params["mac"] as? String, "C2:29:68:50:6D:14")
        XCTAssertEqual(params["tunnel_id_list"] as? [Int], [1, 3])
    }

    // MARK: - DPI Activation (`dpi.enable_dpi_base_service`), Flow Stats, Content Protection, Parental Control

    func testEnableDPIBaseServiceUsesHyphenatedServiceAnd60sTimeout() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "dpi.enable_dpi_base_service":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"status":0}"#)
            case "system.get_status":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"{"system":{"mode":0,"netnat_enabled":false,"time_sync_status":true,"content_protection_enabled":true,"dpi_info":{"status":"1"}},"network":[{"interface":"wan","online":true,"up":true}]}"#
                )
            case "flow_statistics.get_statistics_rule":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"enable":false,"type":"app","time":"day"}"#)
            case "flow_statistics.get_top_app_flow_statistics", "flow_statistics.get_flow_statistics":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"[]"#)
            case "dpi.get_dpi_stats":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"qos":0,"content_protection_all":0,"traffic_day":0,"content_protection_day":0}"#)
            default:
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{}"#)
            }
        }

        let vm = ClientsViewModel(rpcClient: client, toastManager: ToastManager())
        let ok = await vm.enableDPIBaseService(service: .flowStatistics, systemInfo: mt3600beSystemInfo())
        XCTAssertTrue(ok)

        let call = try XCTUnwrap(recorder.calls(for: "dpi.enable_dpi_base_service").first)
        XCTAssertEqual(call.timeoutInterval, 60)
        let params = try call.paramsJSONObject()
        XCTAssertEqual(params["service"] as? String, "flow-statistics")
        XCTAssertEqual(params["enable"] as? Bool, true)
        XCTAssertTrue(vm.isDPIActivated)
    }

    func testFlowStatsDetailAndQuickContentProtectionToggle() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "flow_statistics.get_app_flow_statistics":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"""
                    {
                      "application_id": 105,
                      "application_name": "youtube",
                      "label": "YouTube",
                      "application_block": false,
                      "total_download": "5000",
                      "total_upload": "1000",
                      "mac_addresses": {
                        "c2:29:68:50:6d:14": { "hostname": "iPhone", "download": 5000, "upload": 1000 }
                      }
                    }
                    """#
                )
            default:
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{}"#)
            }
        }

        let vm = ClientsViewModel(rpcClient: client, toastManager: ToastManager())
        vm.systemStatus = ClientsSystemStatusResponse(
            system: ClientsSystemDetail(contentProtectionEnabled: true),
            network: []
        )

        let entry = FlowAppEntry(applicationID: ClientsFlexibleID(105), applicationName: "youtube", label: "YouTube")
        await vm.loadAppFlowDetail(entry: entry)
        XCTAssertEqual(vm.selectedAppDetail?.clients.first?.mac, "C2:29:68:50:6D:14")

        let toggled = await vm.toggleAppContentProtection(applicationName: "youtube", currentlyBlocked: false)
        XCTAssertTrue(toggled)
        XCTAssertTrue(vm.selectedAppDetail?.applicationBlock == true)
        let modCall = try XCTUnwrap(recorder.calls(for: "dpi.mod_app_content_protection").first)
        let modParams = try modCall.paramsJSONObject()
        XCTAssertEqual(modParams["action"] as? String, "add")
        XCTAssertEqual(modParams["app"] as? String, "youtube")
    }

    func testSaveContentProtectionSerializesAppListAsStrings() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "system.get_status":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"{"system":{"mode":0,"time_sync_status":true,"dpi_info":{"status":"1"}},"network":[{"interface":"wan","online":true,"up":true}]}"#
                )
            case "dpi.get_content_protection":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"{"enable":true,"category_list":["adult"],"app_list":[{"name":"tiktok","label":"TikTok"}]}"#
                )
            case "dpi.get_apps":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"[{"category_name":"adult","apps":[]},{"category_name":"social_entertainment","apps":[{"name":"tiktok","label":"TikTok"}]}]"#
                )
            case "dpi.get_dpi_stats":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"qos":0,"content_protection_all":5,"traffic_day":100,"content_protection_day":2}"#)
            default:
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{}"#)
            }
        }

        let vm = ClientsViewModel(rpcClient: client, toastManager: ToastManager())
        let ok = await vm.saveContentProtection(
            enable: true,
            categories: ["adult", "gambling"],
            apps: ["tiktok", "youtube"],
            domainText: "ads.example.com\n10.0.0.0/8",
            systemInfo: mt3600beSystemInfo()
        )
        XCTAssertTrue(ok)
        let setCall = try XCTUnwrap(recorder.calls(for: "dpi.set_content_protection").first)
        let params = try setCall.paramsJSONObject()
        XCTAssertEqual(params["app_list"] as? [String], ["tiktok", "youtube"])
        XCTAssertEqual(params["category_list"] as? [String], ["adult", "gambling"])
        XCTAssertEqual(params["domain_list"] as? [String], ["ads.example.com", "10.0.0.0/8"])
        // Ensure all categories loaded regardless of CN country code
        XCTAssertEqual(vm.contentProtectionCategories.count, 2)
    }

    func testParentalControlGroupCRUDAndLimits() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "system.get_status":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"{"system":{"mode":0,"netnat_enabled":false}}"#
                )
            case "parental-control.get_config":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"{"enable":true,"init":true,"groups":[]}"#
                )
            case "parental-control.get_app_list":
                return M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"[{"category_name":"gambling","apps":[]},{"category_name":"game","apps":[{"name":"steam","label":"Steam"}]}]"#
                )
            default:
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{}"#)
            }
        }

        let toast = ToastManager()
        let vm = ClientsViewModel(rpcClient: client, toastManager: toast)
        await vm.loadParentalControl(systemInfo: mt3600beSystemInfo())

        var draft = ClientsViewModel.ParentalGroupDraft()
        draft.name = "Kids"
        draft.selectedMACs = ["c2:29:68:50:6d:14"]
        draft.selectedApps = ["steam"]
        draft.blacklistText = "example.com\n[tcp;;443;weibo;;]"
        draft.schedulesEnabled = true
        draft.scheduleMode = .customize
        draft.customSchedules[0].enabled = true // week 7 (Sunday)

        let added = await vm.addParentalControlGroup(draft, systemInfo: mt3600beSystemInfo())
        XCTAssertTrue(added)

        let addCall = try XCTUnwrap(recorder.calls(for: "parental-control.add_group").first)
        let params = try addCall.paramsJSONObject()
        XCTAssertEqual(params["name"] as? String, "Kids")
        XCTAssertEqual(params["macs"] as? [String], ["C2:29:68:50:6D:14"])
        XCTAssertEqual(params["schedules_days"] as? String, "customize")
        let schedules = try XCTUnwrap(params["schedules"] as? [[String: Any]])
        XCTAssertEqual(schedules.first?["week"] as? Int, 7)

        // Enforce 10-group limit
        vm.parentalControlConfig = ParentalControlConfigResponse(
            enable: true,
            groups: (1...10).map { ParentalControlGroup(groupID: ClientsFlexibleID($0), name: "G\($0)") },
            isInitialized: true
        )
        let blockedAdd = await vm.addParentalControlGroup(draft, systemInfo: mt3600beSystemInfo())
        XCTAssertFalse(blockedAdd)
    }

    // MARK: - Iteration 2 Regression Tests

    func testVPNExcludeMacAndCurrentMacOnlyPreservationInViewModel() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{}"#)
        }

        let targetMAC = "C2:29:68:50:6D:14"
        let otherMAC = "AA:BB:CC:DD:EE:FF"
        let vm = ClientsViewModel(rpcClient: client, toastManager: ToastManager())
        vm.vpnTunnelConfig = VPNTunnelListResponse(
            maxTunnels: 5,
            globalEnabled: true,
            tunnels: [
                VPNTunnelSummary(
                    tunnelID: ClientsFlexibleID(1),
                    name: "ImmutableMacOnly",
                    from: VPNTunnelFrom(type: "mac", macList: [targetMAC])
                ),
                VPNTunnelSummary(
                    tunnelID: ClientsFlexibleID(2),
                    name: "ExcludeIncluded",
                    from: VPNTunnelFrom(type: "exclude_mac", macList: [targetMAC, otherMAC])
                ),
                VPNTunnelSummary(
                    tunnelID: ClientsFlexibleID(3),
                    name: "ExcludeNotIncluded",
                    from: VPNTunnelFrom(type: "exclude_mac", macList: [otherMAC])
                ),
                VPNTunnelSummary(
                    tunnelID: ClientsFlexibleID(4),
                    name: "DefaultMode",
                    from: VPNTunnelFrom(type: "default")
                )
            ]
        )

        let initialSelection = vm.initialVPNTunnelSelection(for: targetMAC)
        XCTAssertEqual(initialSelection, Set([ClientsFlexibleID(1), ClientsFlexibleID(2)]))

        // Simulate user toggling exclude tunnel 2 OFF and exclude tunnel 3 ON, while immutable tunnel 1 stays preserved
        var updatedSelection = initialSelection
        updatedSelection.remove(ClientsFlexibleID(2))
        updatedSelection.insert(ClientsFlexibleID(3))
        let ordered = vm.orderedVPNTunnelIDs(selectedIDs: updatedSelection)
        XCTAssertEqual(ordered, [ClientsFlexibleID(1), ClientsFlexibleID(3)])

        let ok = await vm.setClientVPNTunnels(
            mac: targetMAC,
            tunnelIDs: ordered,
            systemInfo: mt3600beSystemInfo()
        )
        XCTAssertTrue(ok)
        let call = try XCTUnwrap(recorder.calls(for: "vpn-client.set_single_mac").first)
        let params = try call.paramsJSONObject()
        XCTAssertEqual(params["tunnel_id_list"] as? [Int], [1, 3])
    }

    func testParentalControlRejectsInvalidScheduleTimeBeforeRPC() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{}"#)
        }

        let toast = ToastManager()
        let vm = ClientsViewModel(rpcClient: client, toastManager: toast)

        var draft = ClientsViewModel.ParentalGroupDraft()
        draft.name = "Kids"
        draft.selectedMACs = ["C2:29:68:50:6D:14"]
        draft.schedulesEnabled = true
        draft.scheduleMode = .everyday
        draft.everydaySchedule = ParentalScheduleEntry(week: 0, enabled: true, begin: "99:99", end: "abc")

        let addOK = await vm.addParentalControlGroup(draft, systemInfo: mt3600beSystemInfo())
        XCTAssertFalse(addOK)
        XCTAssertNotNil(toast.currentToast)
        XCTAssertTrue(recorder.calls(for: "parental-control.add_group").isEmpty)

        let updateOK = await vm.updateParentalControlGroup(
            id: ClientsFlexibleID(1),
            draft: draft,
            systemInfo: mt3600beSystemInfo()
        )
        XCTAssertFalse(updateOK)
        XCTAssertTrue(recorder.calls(for: "parental-control.set_group").isEmpty)
    }

    func testWhitelist999PlusAutoSelfMACCapInViewModel() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{}"#)
        }

        let selfMAC = "06:35:19:2F:4E:68"
        let toast = ToastManager()
        let vm = ClientsViewModel(rpcClient: client, toastManager: toast)
        vm.rawClients = [ClientInfo(mac: selfMAC, remote: true, online: true)]

        let other1000 = (0..<1000).map { String(format: "00:11:22:33:%02X:%02X", ($0 >> 8) & 0xFF, $0 & 0xFF) }
        let failResult = await vm.saveAccessControlConfig(
            mode: .white,
            macs: other1000,
            systemInfo: mt3600beSystemInfo()
        )
        XCTAssertFalse(failResult)
        XCTAssertTrue(recorder.calls(for: "black_white_list.set_config").isEmpty)

        let other999 = Array(other1000.prefix(999))
        let okResult = await vm.saveAccessControlConfig(
            mode: .white,
            macs: other999,
            systemInfo: mt3600beSystemInfo()
        )
        XCTAssertTrue(okResult)
        let call = try XCTUnwrap(recorder.calls(for: "black_white_list.set_config").first)
        let params = try call.paramsJSONObject()
        let sentMACs = try XCTUnwrap(params["mac"] as? [String])
        XCTAssertEqual(sentMACs.count, 1000)
        XCTAssertEqual(sentMACs.first, selfMAC)
    }

    func testOverlappingLoadClientsAndFlowStatsPreventStaleOverwrite() async throws {
        let client = try await makeAsyncOverlapRPCClient { call in
            switch call.routeKey {
            case "system.get_status":
                return (0.0, M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"{"system":{"mode":0,"netnat_enabled":false,"time_sync_status":true,"dpi_info":{"status":"1"}},"network":[{"interface":"wan","online":true,"up":true}]}"#
                ))
            case "clients.get_list":
                let count = OverlapCounter.nextClientsCall()
                if count == 1 {
                    return (0.22, M2MockURLProtocol.jsonResultString(
                        id: call.id,
                        rawJSON: #"{"clients":[{"mac":"AA:AA:AA:AA:AA:01","name":"StaleSlowClient","type":9,"online":true,"remote":false,"online_time":100,"tx":0,"rx":0,"limit_tx":0,"limit_rx":0,"total_tx":"0","total_rx":"0"}]}"#
                    ))
                } else {
                    return (0.01, M2MockURLProtocol.jsonResultString(
                        id: call.id,
                        rawJSON: #"{"clients":[{"mac":"AA:AA:AA:AA:AA:02","name":"FreshFastClient","type":9,"online":true,"remote":false,"online_time":200,"tx":0,"rx":0,"limit_tx":0,"limit_rx":0,"total_tx":"0","total_rx":"0"}]}"#
                    ))
                }
            case "flow_statistics.get_statistics_rule":
                return (0.0, M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"enable":true,"type":"app","time":"day"}"#))
            case "flow_statistics.get_top_app_flow_statistics":
                let params = (try? call.paramsJSONObject()) ?? [:]
                let isClientFiltered = (params["search_client"] as? String) != nil
                if isClientFiltered {
                    return (0.22, M2MockURLProtocol.jsonResultString(
                        id: call.id,
                        rawJSON: #"{"max_bytes":100,"top_apps":[{"application_id":1,"application_name":"slow_client_a","label":"SlowClientA","total":100}]}"#
                    ))
                } else {
                    return (0.01, M2MockURLProtocol.jsonResultString(
                        id: call.id,
                        rawJSON: #"{"max_bytes":200,"top_apps":[{"application_id":2,"application_name":"fast_all","label":"FastAll","total":200}]}"#
                    ))
                }
            case "flow_statistics.get_flow_statistics":
                let params = (try? call.paramsJSONObject()) ?? [:]
                let isClientFiltered = (params["search_client"] as? String) != nil
                if isClientFiltered {
                    return (0.22, M2MockURLProtocol.jsonResultString(
                        id: call.id,
                        rawJSON: #"{"applications":[{"application_id":1,"application_name":"slow_client_a","label":"SlowClientA","download":50,"upload":50,"total":100}]}"#
                    ))
                } else {
                    return (0.01, M2MockURLProtocol.jsonResultString(
                        id: call.id,
                        rawJSON: #"{"applications":[{"application_id":2,"application_name":"fast_all","label":"FastAll","download":100,"upload":100,"total":200}]}"#
                    ))
                }
            default:
                return (0.0, M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{}"#))
            }
        }
        defer { AsyncDelayURLProtocol.reset() }

        let sysInfo = mt3600beSystemInfo()
        let vm = ClientsViewModel(rpcClient: client, toastManager: ToastManager())

        // 1. Overlapping loadClients: slow #1 vs fast #2
        OverlapCounter.reset()
        let slowClientsTask = Task { @MainActor in
            await vm.loadClients(systemInfo: sysInfo)
        }
        try await Task.sleep(for: .milliseconds(30))
        let fastClientsTask = Task { @MainActor in
            await vm.loadClients(systemInfo: sysInfo)
        }
        await slowClientsTask.value
        await fastClientsTask.value
        XCTAssertEqual(vm.rawClients.map(\.name), ["FreshFastClient"])
        XCTAssertFalse(vm.isLoadingClients)

        // 2. Overlapping loadFlowStatistics: slow #1 (filtered client) vs fast #2 (all clients)
        vm.selectedFlowClientMAC = "AA:AA:AA:AA:AA:01"
        let slowFlowTask = Task { @MainActor in
            await vm.loadFlowStatistics(systemInfo: sysInfo)
        }
        try await Task.sleep(for: .milliseconds(30))
        vm.selectedFlowClientMAC = nil
        let fastFlowTask = Task { @MainActor in
            await vm.loadFlowStatistics(systemInfo: sysInfo)
        }
        await slowFlowTask.value
        await fastFlowTask.value
        XCTAssertEqual(vm.topAppStats.topApps.first?.applicationName, "fast_all")
        XCTAssertEqual(vm.flowStats.applications.first?.applicationName, "fast_all")
        XCTAssertFalse(vm.isLoadingFlowStats)
    }

    func testCancelledStartClientsPollingLeavesClientsErrorMessageNil() async throws {
        let client = try await makeAsyncOverlapRPCClient { call in
            switch call.routeKey {
            case "system.get_status":
                return (0.0, M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"{"system":{"mode":0,"netnat_enabled":false,"time_sync_status":true,"dpi_info":{"status":"0"}},"network":[{"interface":"wan","online":true,"up":true}]}"#
                ))
            case "clients.get_list":
                return (0.30, M2MockURLProtocol.jsonResultString(
                    id: call.id,
                    rawJSON: #"{"clients":[]}"#
                ))
            default:
                return (0.0, M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{}"#))
            }
        }
        defer { AsyncDelayURLProtocol.reset() }

        let toast = ToastManager()
        let vm = ClientsViewModel(rpcClient: client, toastManager: toast, pollInterval: .seconds(5))
        vm.startClientsPolling(systemInfo: mt3600beSystemInfo())

        try await Task.sleep(for: .milliseconds(35))
        vm.stopClientsPolling()
        try await Task.sleep(for: .milliseconds(100))

        XCTAssertNil(vm.clientsErrorMessage)
        XCTAssertFalse(vm.isLoadingClients)
        XCTAssertNil(toast.currentToast)
    }

    private func makeAsyncOverlapRPCClient(
        handler: @escaping @Sendable (M2RPCCall) throws -> (TimeInterval, (HTTPURLResponse, Data))
    ) async throws -> RPCClient {
        AsyncDelayURLProtocol.setHandler { request in
            let call = try M2MockURLProtocol.parseRPCCall(from: request)
            switch call.topLevelMethod {
            case "challenge":
                return (0.0, try M2MockURLProtocol.jsonResult(
                    id: call.id,
                    result: ["alg": 1, "salt": "12345678", "hash-method": "sha256", "nonce": "nonce123"],
                    url: call.url
                ))
            case "login":
                return (0.0, try M2MockURLProtocol.jsonResult(
                    id: call.id,
                    result: ["sid": "sid-overlap-mock"],
                    url: call.url
                ))
            default:
                return try handler(call)
            }
        }
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [AsyncDelayURLProtocol.self]
        config.httpShouldSetCookies = false
        config.httpCookieAcceptPolicy = .never
        let session = URLSession(configuration: config)
        let client = RPCClient(session: session)
        let credentials = RouterCredentials(
            host: "192.168.8.1",
            useHTTPS: false,
            username: "root",
            password: "goodpassword"
        )
        _ = try await client.login(credentials: credentials)
        return client
    }
}

private enum OverlapCounter {
    private static let lock = NSLock()
    private nonisolated(unsafe) static var clientsCalls = 0

    static func reset() {
        lock.lock()
        clientsCalls = 0
        lock.unlock()
    }

    static func nextClientsCall() -> Int {
        lock.lock()
        defer { lock.unlock() }
        clientsCalls += 1
        return clientsCalls
    }
}

private final class AsyncDelayURLProtocol: URLProtocol, @unchecked Sendable {
    private static let lock = NSLock()
    private nonisolated(unsafe) static var handler: (@Sendable (URLRequest) throws -> (TimeInterval, (HTTPURLResponse, Data)))?

    private let cancelLock = NSLock()
    private var cancelled = false

    static func setHandler(_ newHandler: (@Sendable (URLRequest) throws -> (TimeInterval, (HTTPURLResponse, Data)))?) {
        lock.lock()
        handler = newHandler
        lock.unlock()
    }

    static func reset() {
        setHandler(nil)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        Self.lock.lock()
        let currentHandler = Self.handler
        Self.lock.unlock()

        guard let currentHandler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }

        do {
            let (delay, payload) = try currentHandler(request)
            let response = payload.0
            let data = payload.1
            let deliver: @Sendable () -> Void = { [weak self] in
                guard let self else { return }
                self.cancelLock.lock()
                let isCancelled = self.cancelled
                self.cancelLock.unlock()
                guard !isCancelled else { return }
                self.client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
                self.client?.urlProtocol(self, didLoad: data)
                self.client?.urlProtocolDidFinishLoading(self)
            }
            if delay <= 0 {
                deliver()
            } else {
                DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + delay, execute: deliver)
            }
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {
        cancelLock.lock()
        let alreadyCancelled = cancelled
        cancelled = true
        cancelLock.unlock()
        if !alreadyCancelled {
            client?.urlProtocol(self, didFailWithError: URLError(.cancelled))
        }
    }
}
