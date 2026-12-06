import Foundation
import WebKit
import XCTest
@testable import GL_iNetX

@MainActor
final class T3_PairwiseCrossFeatureTests: XCTestCase {
    // MARK: - Fast Test Timing Configurations

    private static let fastAppsTiming = ApplicationsViewModel.TimingConfiguration(
        adGuardPollInterval: .milliseconds(25),
        tailscalePollInterval: .milliseconds(25),
        zeroTierPollInterval: .milliseconds(25),
        nasDiskPollInterval: .milliseconds(50),
        adGuardApplyDelay: .zero,
        tailscaleApplyDelay: .zero,
        zeroTierApplyDelay: .zero,
        nasStartDelay: .zero
    )

    private static let fastM3cTiming = ApplicationsM3cViewModel.TimingConfiguration(
        ddnsApplyDelay: .zero,
        goodCloudLogPollInterval: .milliseconds(25),
        pluginsRepoPollInterval: .milliseconds(25),
        sdk4PollInterval: .milliseconds(25)
    )

    private static let fastF211Timing = NetworkF211ViewModel.TimingConfiguration(
        upnpPollInterval: .milliseconds(25),
        edgeRouterPollInterval: .milliseconds(25),
        speedtestPollInterval: .milliseconds(5),
        ipv6PostSaveDelay: .zero,
        igmpSettleDelay: .zero,
        netAdvancedSettleDelay: .zero,
        networkQualityEnableDelay: .zero
    )

    private static let fastVPNTiming = VPNViewModel.TimingConfiguration(
        dashboardPollInterval: .milliseconds(25)
    )

    private static let fastVPNServerTiming = VPNServerViewModel.TimingConfiguration(
        serverPollInterval: .milliseconds(25),
        torPollInterval: .milliseconds(25)
    )

    private static let fastSysAdminTiming = SystemAdminViewModel.TimingConfiguration(
        onlineUpgradePollInterval: .milliseconds(5),
        pingRetryInterval: .milliseconds(5),
        maxPingAttempts: 2
    )

    private static let fastLuCITiming = LuCIPortalViewModel.TimingConfiguration(
        pollInterval: .milliseconds(10),
        initialInstallPollDelay: .milliseconds(10)
    )

    // MARK: - T3-01: Capability Gate x All 7 Sidebar Categories

    func test_T3_01_capabilityGateAllSevenSidebarCategories() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }

        let (client, _) = harness.makeClient()
        let credStore = MockCredentialsStore()
        let toast = ToastManager()
        let appVM = RouterAppViewModel(rpcClient: client, keychain: credStore, toastManager: toast)
        appVM.host = "192.168.8.1"
        appVM.useHTTPS = false
        appVM.username = harness.validUsername
        appVM.password = harness.validPassword

        await appVM.connectAndSave()

        XCTAssertTrue(appVM.connectionState.isConnected)
        XCTAssertEqual(SidebarHubGroup.allCases.count, 6)

        let info = try XCTUnwrap(appVM.systemInfo)
        XCTAssertEqual(info.countryCode, "CN")
        XCTAssertEqual(info.nasModuleName, "nas-web")
        XCTAssertEqual(appVM.storageModuleName, "nas-web")
        XCTAssertTrue(info.supportsMLO)
        XCTAssertFalse(info.supportsBark)
        XCTAssertFalse(info.supportsLCDSchedule)
        XCTAssertFalse(info.supportsPassthrough)

        let visible = appVM.visibleDestinationSet()
        XCTAssertTrue(visible.contains(.vpnDashboard))
        XCTAssertTrue(visible.contains(.wireGuardClient))
        XCTAssertTrue(visible.contains(.openVPNClient))
        XCTAssertTrue(visible.contains(.wireGuardServer))
        XCTAssertTrue(visible.contains(.openVPNServer))
        XCTAssertTrue(visible.contains(.tor))
        XCTAssertTrue(visible.contains(.adGuardHome))
        XCTAssertTrue(visible.contains(.dynamicDNS))
        XCTAssertTrue(visible.contains(.networkStorage))

        let allVisible = appVM.allVisibleDestinations()
        let viewKeys = Set(allVisible.map(\.webViewKey))
        for excluded in ["bark", "goodpas", "cellular-detail", "sms", "esim"] {
            XCTAssertFalse(viewKeys.contains(excluded), "Unsupported view \(excluded) must be excluded")
        }

        // Dynamic gating check: disabling hardware/software flags hides corresponding destinations
        let gatedJSON = """
        {
          "model": "mt3600be",
          "country_code": "CN",
          "hardware_feature": {"novlan": true, "fan": false, "noled": true, "switch_button": ""},
          "software_feature": {"vpn": false, "adguard": false, "tor": false, "nas": false, "ksmbd": true, "ipv6": false, "nomwan": true}
        }
        """
        harness.setSystemInfoJSON(gatedJSON)
        await appVM.refreshSystemStatus()
        let gatedVisible = appVM.visibleDestinationSet()
        XCTAssertFalse(gatedVisible.contains(.vpnDashboard))
        XCTAssertFalse(gatedVisible.contains(.wireGuardClient))
        XCTAssertFalse(gatedVisible.contains(.openVPNClient))
        XCTAssertFalse(gatedVisible.contains(.wireGuardServer))
        XCTAssertFalse(gatedVisible.contains(.openVPNServer))
        XCTAssertFalse(gatedVisible.contains(.tor))
        XCTAssertFalse(gatedVisible.contains(.adGuardHome))
        XCTAssertFalse(gatedVisible.contains(.networkStorage))
        XCTAssertFalse(gatedVisible.contains(.vlan))
        XCTAssertTrue(gatedVisible.contains(.staticIPReservation))
        XCTAssertFalse(gatedVisible.contains(.ipv6))
        XCTAssertFalse(gatedVisible.contains(.multiWAN))
        XCTAssertFalse(gatedVisible.contains(.switchButton))
    }

    // MARK: - T3-02: Port Switch x Multi-WAN x VLAN

    func test_T3_02_portSwitchSecondWANUpdatesMultiWANAndVLANBindings() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let info = try JSONDecoder().decode(SystemInfoResponse.self, from: MT3600BEFixtures.data(MT3600BEFixtures.systemGetInfo))

        let portsVM = NetworkF210ViewModel(rpcClient: client, toastManager: toast)
        let internetVM = InternetViewModel(rpcClient: client, toastManager: toast)

        await portsVM.loadEthernetPortsData(systemInfo: info)
        await internetVM.loadInternetAccess(systemInfo: info)
        await internetVM.loadMultiWAN()

        XCTAssertFalse(internetVM.visibleCableWANs(systemInfo: info).contains(.secondwan))
        XCTAssertEqual(internetVM.multiWANStatusByInterface["secondwan"]?.statusV4, 2)

        let beforeSubnets: NetworkVLANSubnetsResponse = try await client.call(module: "vlan_subnet", method: "get_subnets")
        XCTAssertTrue(beforeSubnets.vlanPortBindings.contains { $0.bindPorts.contains("secondwan") })

        // Switch secondwan from "lan" to "wan"
        let switched = await portsVM.saveEthernetPortConfig(NetworkEthernetSetPortConfigParams(
            name: "secondwan",
            mode: "wan",
            macaddr: NetworkEthernetSetPortMACPayload(mode: "default", macaddr: "94:83:c4:f4:cc:6b", update: nil, period: nil),
            vlanMode: nil,
            pvid: nil,
            trunkTag: nil
        ))
        XCTAssertTrue(switched)

        await internetVM.loadInternetAccess(systemInfo: info)
        await internetVM.loadMultiWAN()
        let afterSubnets: NetworkVLANSubnetsResponse = try await client.call(module: "vlan_subnet", method: "get_subnets")

        XCTAssertTrue(internetVM.visibleCableWANs(systemInfo: info).contains(.secondwan))
        XCTAssertEqual(internetVM.multiWANStatusByInterface["secondwan"]?.statusV4, 0)
        XCTAssertFalse(afterSubnets.vlanPortBindings.contains { $0.bindPorts.contains("secondwan") })
    }

    // MARK: - T3-03: Network Mode ("ap") x Feature Gating

    func test_T3_03_networkModeAPFeatureGatingAcrossViewModels() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (client, _) = harness.makeClient()
        let credStore = MockCredentialsStore()
        let toast = ToastManager()

        let appVM = RouterAppViewModel(rpcClient: client, keychain: credStore, toastManager: toast)
        appVM.host = "192.168.8.1"
        appVM.username = harness.validUsername
        appVM.password = harness.validPassword
        await appVM.connectAndSave()

        let internetVM = InternetViewModel(rpcClient: client, toastManager: toast)
        await internetVM.loadNetworkMode()
        XCTAssertEqual(internetVM.currentNetworkMode, .router)

        let switchedToAP = await internetVM.applyNetworkMode(.ap, supportsSecondWAN: true)
        XCTAssertTrue(switchedToAP)
        XCTAssertEqual(internetVM.currentNetworkMode, .ap)

        let f29VM = NetworkF29ViewModel(rpcClient: client, toastManager: toast)
        let f210VM = NetworkF210ViewModel(rpcClient: client, toastManager: toast)
        let f211VM = NetworkF211ViewModel(rpcClient: client, toastManager: toast, timing: Self.fastF211Timing)
        let clientsVM = ClientsViewModel(rpcClient: client, toastManager: toast, pollInterval: .milliseconds(25), flowPollInterval: .milliseconds(25))
        let sysAdminVM = SystemAdminViewModel(rpcClient: client, toastManager: toast, timing: Self.fastSysAdminTiming)

        await f29VM.loadVLANData(systemInfo: appVM.systemInfo)
        await f210VM.loadFirewallData(systemInfo: appVM.systemInfo)
        await f211VM.loadUPnPData(systemInfo: appVM.systemInfo)
        f211VM.stopUPnPMappingPolling()
        await clientsVM.loadClients(systemInfo: appVM.systemInfo)
        await internetVM.loadInternetAccess(systemInfo: appVM.systemInfo)
        await sysAdminVM.loadSwitchButton(systemInfo: appVM.systemInfo, systemMode: 1)

        // Domain ViewModels enforce AP mode gating when system.get_status.system.mode != 0
        XCTAssertFalse(f29VM.isRouterMode)
        XCTAssertFalse(f210VM.isRouterMode)
        XCTAssertFalse(f211VM.isRouterMode)
        XCTAssertFalse(clientsVM.supportsVPNFeature(systemInfo: appVM.systemInfo))
        XCTAssertFalse(clientsVM.isSpeedLimitAvailable())
        XCTAssertTrue(internetVM.visibleCableWANs(systemInfo: appVM.systemInfo).isEmpty)
        XCTAssertTrue(internetVM.isRepeaterSupported(systemInfo: appVM.systemInfo))
        XCTAssertEqual(Set(sysAdminVM.switchFuncs.map(\.funcName)), Set(["led", "wifi"]))

        // RouterAppViewModel.visibleDestinationSet gates on systemInfo capabilities (not netmode)
        let visible = appVM.visibleDestinationSet()
        XCTAssertTrue(visible.contains(.wireless))
        XCTAssertTrue(visible.contains(.clients))
        XCTAssertTrue(visible.contains(.dynamicDNS))
        XCTAssertTrue(visible.contains(.networkStorage))
        XCTAssertTrue(visible.contains(.overview))
    }

    // MARK: - T3-04: QoS / SQM x NAT Acceleration

    func test_T3_04_qosAndSQMConflictWithNATAcceleration() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF211ViewModel(rpcClient: client, toastManager: toast, timing: Self.fastF211Timing)

        await vm.loadNetNATData(systemInfo: nil)
        XCTAssertTrue(vm.netNATConfig.enable)
        XCTAssertTrue(vm.netNATConfig.conflictFeatures.isEmpty)

        // Enable DPI + QoS
        let dpiOK = await vm.activateDPIForQoS()
        XCTAssertTrue(dpiOK)
        let qosOK = await vm.saveQoSConfig(NetworkSetQoSParams(
            enable: true,
            upload: .integer(100),
            download: .integer(500),
            activeMode: "device",
            macs: ["C2:29:68:50:6D:14"],
            appPriority: NetworkQoSAppPriority(),
            advancedRules: []
        ))
        XCTAssertTrue(qosOK)

        await vm.loadNetNATData(systemInfo: nil)
        XCTAssertTrue(vm.netNATConfig.qosEnabled)
        XCTAssertTrue(vm.netNATConfig.conflictFeatures.contains("qos"))

        // ViewModel guards against conflict before hitting RPC
        let blocked = await vm.saveNetNATConfig(enable: true, actype: 1, wifiReload: false)
        XCTAssertFalse(blocked)
        XCTAssertEqual(toast.currentToast?.style, .error)

        // Direct RPC set_netnat_config returns -1 conflict error
        do {
            try await client.callVoid(
                module: "network",
                method: "set_netnat_config",
                params: NetworkSetNetNATConfigParams(enable: true, actype: 1, wifiReload: false)
            )
            XCTFail("Expected -1 conflict error from network.set_netnat_config")
        } catch let error as RPCError {
            XCTAssertEqual(error, .apiError(code: -1, message: "Conflict with qos"))
        }
    }

    // MARK: - T3-05: AdGuard Home x DNS

    func test_T3_05_adGuardHomeEnableWithDNSAndStatsTransition() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()

        let appsVM = ApplicationsViewModel(rpcClient: client, toastManager: toast, timing: Self.fastAppsTiming)
        let dnsVM = NetworkF29ViewModel(rpcClient: client, toastManager: toast)

        // Initially disabled -> /control/stats_info returns HTTP 502; VM clears statsUnavailable when disabled
        await appsVM.loadAdGuardHome(allowPolling: false)
        await appsVM.refreshAdGuardHomeStats()
        XCTAssertFalse(appsVM.adGuardConfig.enabled)
        XCTAssertFalse(appsVM.adGuardStatsUnavailable)

        // Enable AdGuard while daemon stats endpoint briefly returns 502 -> surfaces adGuardStatsUnavailable cleanly
        harness.forceAdGuardStats502 = true
        let enabledWhile502 = await appsVM.saveAdGuardHomeConfig(enabled: true, dnsEnabled: true, overrideVPN: true)
        XCTAssertTrue(enabledWhile502)
        XCTAssertTrue(appsVM.adGuardConfig.enabled)
        XCTAssertTrue(appsVM.adGuardConfig.dnsEnabled)
        XCTAssertTrue(appsVM.adGuardStatsUnavailable)

        // Clear 502 -> stats transition to HTTP 200 populated telemetry
        harness.forceAdGuardStats502 = false
        await appsVM.refreshAdGuardHomeStats()
        XCTAssertFalse(appsVM.adGuardStatsUnavailable)
        XCTAssertEqual(appsVM.adGuardStats.numDNSQueries, 1240)

        await dnsVM.loadDNSData(systemInfo: nil)
        XCTAssertEqual(dnsVM.adGuardConfig?.enabled, true)
        XCTAssertEqual(dnsVM.adGuardConfig?.dnsEnabled, true)
        let savedDNS = await dnsVM.saveDNSOptions(rebindProtection: true, forceDNS: true)
        XCTAssertTrue(savedDNS)
        XCTAssertTrue(dnsVM.dnsConfig.rebindProtection)
        XCTAssertTrue(dnsVM.dnsConfig.forceDNS)
    }

    // MARK: - T3-06: VPN Client x Policy Tunnel x Client MAC Bind

    func test_T3_06_vpnClientPolicyTunnelAndClientMACBind() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let info = try JSONDecoder().decode(SystemInfoResponse.self, from: MT3600BEFixtures.data(MT3600BEFixtures.systemGetInfo))

        let vpnVM = VPNViewModel(rpcClient: client, toastManager: toast, timing: Self.fastVPNTiming)
        let clientsVM = ClientsViewModel(rpcClient: client, toastManager: toast, pollInterval: .milliseconds(25), flowPollInterval: .milliseconds(25))

        await vpnVM.loadWGClientData()
        let confData = Data("[Interface]\nPrivateKey = AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=\n[Peer]\nPublicKey = BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB=\n".utf8)
        let checkResp = await vpnVM.uploadWGConfigFile(filename: "wg0.conf", data: confData, groupID: 10009)
        XCTAssertEqual(checkResp?.passed, ["wg0.conf"])
        let confirmed = await vpnVM.confirmWGUpload(groupID: 10009)
        XCTAssertTrue(confirmed)

        await vpnVM.loadDashboardData()
        let wgGroup = try XCTUnwrap(vpnVM.allConfigs.wireguard.first)
        let peerID = try XCTUnwrap(wgGroup.entries.first?.entryID)

        let addedTunnel = await vpnVM.addTunnel(
            name: "PhonePolicy",
            from: VPNDashboardPolicyFrom(type: "mac", macList: ["C2:29:68:50:6D:14"]),
            to: VPNDashboardPolicyTo(type: "default"),
            via: VPNDashboardPolicyVia(type: "wireguard", configs: [VPNDashboardPolicyViaConfigRef(groupID: wgGroup.groupID, idList: [peerID])])
        )
        XCTAssertTrue(addedTunnel)
        let createdTunnelID = try XCTUnwrap(vpnVM.tunnelResponse.tunnels.first?.tunnelID)

        await clientsVM.loadClients(systemInfo: info)
        let bound = await clientsVM.setClientVPNTunnels(
            mac: "C2:29:68:50:6D:14",
            tunnelIDs: [ClientsFlexibleID(createdTunnelID)],
            systemInfo: info
        )
        XCTAssertTrue(bound)
        let setSingleMACCALL = try XCTUnwrap(harness.rpcCalls(for: "vpn-client.set_single_mac").last)
        XCTAssertEqual(setSingleMACCALL.paramsDictionary()["mac"] as? String, "C2:29:68:50:6D:14")
        XCTAssertEqual(setSingleMACCALL.paramsDictionary()["tunnel_id_list"] as? [Int], [createdTunnelID])
        XCTAssertEqual(clientsVM.vpnUsingStatuses["C2:29:68:50:6D:14"]?.status.value, 1)
    }

    // MARK: - T3-07: VPN Client x DNS (override_vpn & get_vpn_dns)

    func test_T3_07_vpnClientDNSOverrideAndVPNDNSReflection() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.injectRawJSON(
            for: "dns.get_vpn_dns",
            data: Data(#"{"vpn_dns":[{"tunnel_id":"wgclient1","dns":["10.0.0.1"]}]}"#.utf8)
        )
        let client = try await harness.makeAuthenticatedClient()
        let dnsVM = NetworkF29ViewModel(rpcClient: client, toastManager: ToastManager())

        await dnsVM.loadDNSData(systemInfo: nil)
        XCTAssertEqual(dnsVM.vpnDNSList.first?.tunnelID.stringValue, "wgclient1")
        XCTAssertEqual(dnsVM.vpnDNSList.first?.dns, ["10.0.0.1"])

        let disabledOverride = await dnsVM.saveDNSOverrideVPN(false)
        XCTAssertTrue(disabledOverride)
        XCTAssertFalse(dnsVM.dnsConfig.overrideVPN)

        let enabledOverride = await dnsVM.saveDNSOverrideVPN(true)
        XCTAssertTrue(enabledOverride)
        XCTAssertTrue(dnsVM.dnsConfig.overrideVPN)
    }

    // MARK: - T3-08: Wi-Fi Config x MLO x Wi-Fi Schedule

    func test_T3_08_wifiConfigMLOAndWiFiTimerSchedule() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let info = try JSONDecoder().decode(SystemInfoResponse.self, from: MT3600BEFixtures.data(MT3600BEFixtures.systemGetInfo))

        let wifiVM = WirelessViewModel(
            rpcClient: client,
            toastManager: toast,
            postSaveRefreshDelay: .zero,
            onboardingPollInterval: .milliseconds(10),
            onboardingPollTimeout: .seconds(1)
        )
        let sysVM = SystemAdminViewModel(rpcClient: client, toastManager: toast, timing: Self.fastSysAdminTiming)

        await wifiVM.loadWireless(systemInfo: info)
        XCTAssertFalse(wifiVM.statusItems.contains { $0.normalizedBand == "s1g" || $0.name == "halow0" })
        XCTAssertNotNil(wifiVM.mloResult)

        let band5G = try XCTUnwrap(wifiVM.bands.first { $0.normalizedBand == "5g" })
        let main5GIface = try XCTUnwrap(band5G.mainIface)
        let saved5G = await wifiVM.saveIfaceConfig(
            iface: main5GIface,
            enabled: true,
            ssid: "MT3600BE-5G-Studio",
            encryption: "sae-mixed",
            key: "StrongWiFiPass123",
            hidden: false,
            randomBssid: true
        )
        XCTAssertTrue(saved5G)

        wifiVM.mloDraft.ssid = "MT3600BE-MLO-Studio"
        wifiVM.mloDraft.mloEnable = true
        wifiVM.mloDraft.selectedBands = ["2g", "5g"]
        let savedMLO = await wifiVM.saveMLOConfig()
        XCTAssertTrue(savedMLO)

        await sysVM.loadTimedTasks(systemInfo: info)
        XCTAssertEqual(sysVM.wifiBandTimerDrafts.map(\.id), ["2G", "5G", "MLD"])
        sysVM.wifiBandTimerDrafts[2].turnOnOff.enable = true
        sysVM.wifiBandTimerDrafts[2].turnOnOff.turnonHour = "08"
        sysVM.wifiBandTimerDrafts[2].turnOnOff.turnoffHour = "23"
        let savedTimer = await sysVM.saveWiFiTimer(sysVM.wifiBandTimerDrafts)
        XCTAssertTrue(savedTimer)
        XCTAssertEqual(sysVM.wifiBandTimerDrafts[2].id, "MLD")
        XCTAssertTrue(sysVM.wifiBandTimerDrafts[2].turnOnOff.enable)
    }

    // MARK: - T3-09: Guest/IoT VLAN x Guest/IoT Wi-Fi x ACL

    func test_T3_09_guestVLANIsolationGuestWiFiAndACLZones() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let info = try JSONDecoder().decode(SystemInfoResponse.self, from: MT3600BEFixtures.data(MT3600BEFixtures.systemGetInfo))

        let vlanVM = NetworkF29ViewModel(rpcClient: client, toastManager: toast)
        let wifiVM = WirelessViewModel(rpcClient: client, toastManager: toast, postSaveRefreshDelay: .zero)
        let aclVM = NetworkF210ViewModel(rpcClient: client, toastManager: toast)

        await vlanVM.loadVLANData(systemInfo: info)
        let savedGuestVLAN = await vlanVM.saveFixedSubnet(NetworkSetFixedSubnetParams(
            displayName: "guest",
            ip: "192.168.9.1",
            gateway: "",
            netmask: "255.255.255.0",
            dhcpEnable: true,
            leasetime: "12h",
            isolate: true,
            dns: [],
            lpr: [],
            dhcpStartIP: "192.168.9.100",
            dhcpEndIP: "192.168.9.249",
            bindPorts: [],
            enabled: true,
            vlanID: 9,
            transferEnable: 0,
            wanAccessMode: 0
        ))
        XCTAssertTrue(savedGuestVLAN)
        XCTAssertEqual(vlanVM.subnets.first(where: { $0.displayName == "guest" })?.isolate, true)

        await wifiVM.loadWireless(systemInfo: info)
        let guest2g = try XCTUnwrap(wifiVM.bands.first(where: { $0.normalizedBand == "2g" })?.guestIface)
        let toggledGuest = await wifiVM.toggleIfaceEnabled(iface: guest2g, enabled: true)
        XCTAssertTrue(toggledGuest)

        await aclVM.loadACLData(systemInfo: info)
        XCTAssertTrue(aclVM.aclZones.internals.contains("guest"))
        XCTAssertTrue(aclVM.aclZones.internals.contains("iot"))
        let addedACL = await aclVM.addACLRule(NetworkACLAddRuleParams(
            name: "BlockGuestToLAN",
            family: "ipv4",
            proto: "",
            src: "guest",
            srcIP: ["192.168.9.0/24"],
            srcPort: "",
            dest: "lan",
            destIP: ["192.168.8.0/24"],
            destPort: "",
            target: "DROP",
            enabled: true
        ))
        XCTAssertTrue(addedACL)
        XCTAssertTrue(aclVM.aclRuleList.contains { $0.name == "BlockGuestToLAN" && $0.target == "DROP" })
    }

    // MARK: - T3-10: Static DHCP Bind x Block List

    func test_T3_10_staticDHCPBindAndBlackWhiteListTransition() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let info = try JSONDecoder().decode(SystemInfoResponse.self, from: MT3600BEFixtures.data(MT3600BEFixtures.systemGetInfo))

        let clientsVM = ClientsViewModel(rpcClient: client, toastManager: toast, pollInterval: .milliseconds(25), flowPollInterval: .milliseconds(25))
        await clientsVM.loadClients(systemInfo: info)
        XCTAssertTrue(clientsVM.accessControlConfig.blackMac.isEmpty)

        // Verify -22 error mapping helper
        XCTAssertTrue(ClientsErrorMapper.mapStaticBindError(RPCError.apiError(code: -22, message: "conflict")).contains("-22"))

        let bound = await clientsVM.addStaticBind(
            name: "iPhoneStatic",
            mac: "C2:29:68:50:6D:14",
            ip: "192.168.8.50",
            hostname: "iphone",
            oneClick: false,
            systemInfo: info
        )
        XCTAssertTrue(bound)
        XCTAssertTrue(clientsVM.staticBindEntries.contains { $0.ip == "192.168.8.50" && $0.normalizedMAC == "C2:29:68:50:6D:14" })

        let targetClient = try XCTUnwrap(clientsVM.rawClients.first { $0.normalizedMAC == "C2:29:68:50:6D:14" })
        await clientsVM.toggleClientAccess(client: targetClient, enabled: true, systemInfo: info)
        XCTAssertEqual(clientsVM.accessControlConfig.blackMac, ["C2:29:68:50:6D:14"])
        XCTAssertEqual(clientsVM.rawClients.first(where: { $0.normalizedMAC == "C2:29:68:50:6D:14" })?.blocked, true)
    }

    // MARK: - T3-11: Physical Switch x Target Service (Tor)

    func test_T3_11_physicalSwitchButtonSyncWithTorService() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.setSwitchButtonSyncStatus(0)
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let info = try JSONDecoder().decode(SystemInfoResponse.self, from: MT3600BEFixtures.data(MT3600BEFixtures.systemGetInfo))

        let sysVM = SystemAdminViewModel(rpcClient: client, toastManager: toast, timing: Self.fastSysAdminTiming)
        let vpnServerVM = VPNServerViewModel(rpcClient: client, toastManager: toast, timing: Self.fastVPNServerTiming)

        await vpnServerVM.loadTorData()
        let torSaved = await vpnServerVM.saveTorConfig(enable: true, manual: true, countries: ["US"])
        XCTAssertTrue(torSaved)

        await sysVM.loadSwitchButton(systemInfo: info, systemMode: 0)
        let immediate = await sysVM.applySwitchButton(funcName: "tor", subFunc: nil)
        XCTAssertFalse(immediate)
        XCTAssertEqual(sysVM.pendingSyncConfirmation?.funcName, "tor")
        XCTAssertTrue(harness.rpcCalls(for: "switch-button.set_config").isEmpty)

        let confirmed = await sysVM.confirmSwitchButtonSync(sync: true)
        XCTAssertTrue(confirmed)
        XCTAssertNil(sysVM.pendingSyncConfirmation)
        let setCall = try XCTUnwrap(harness.rpcCalls(for: "switch-button.set_config").last)
        XCTAssertEqual(setCall.paramsDictionary()["func"] as? String, "tor")
        XCTAssertEqual(setCall.paramsDictionary()["sync"] as? Bool, true)
    }

    // MARK: - T3-12: Local Access Ports x LuCI Container & WKHTTPCookieStore

    func test_T3_12_localAccessPortsChangeAndLuCIWebViewCookieInjection() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.luciStatus = 2
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let info = try JSONDecoder().decode(SystemInfoResponse.self, from: MT3600BEFixtures.data(MT3600BEFixtures.systemGetInfo))

        let f210VM = NetworkF210ViewModel(rpcClient: client, toastManager: toast)
        await f210VM.loadManagementControlData(systemInfo: info)
        let savedPorts = await f210VM.saveLocalAccessConfig(NetworkLocalAccessSetConfigParams(
            redirectHTTPS: true,
            httpPort: 80,
            httpsPort: 443,
            luciRedirectHTTPS: true,
            luciHTTPPort: 8080,
            luciHTTPSPort: 9443,
            sshPort: 22,
            sessionTimeout: 300,
            sshEnabled: true
        ))
        XCTAssertTrue(savedPorts)

        let luciVM = LuCIPortalViewModel(
            rpcClient: client,
            toastManager: toast,
            initialSubpath: "admin/status/overview",
            timing: Self.fastLuCITiming
        )
        await luciVM.loadStatusAndPortal()

        XCTAssertEqual(luciVM.status, .installed)
        XCTAssertEqual(luciVM.localAccessConfig?.luciHTTPSPort, 9443)
        XCTAssertEqual(luciVM.targetURL?.absoluteString, "https://192.168.8.1:9443/cgi-bin/luci/admin/status/overview")
        XCTAssertTrue(luciVM.cookies.contains { $0.name == "sysauth_https" })

        let dataStore = WKWebsiteDataStore.nonPersistent()
        await LuCIURLBuilder.injectCookies(luciVM.cookies, into: dataStore.httpCookieStore)
        let storedCookies = await dataStore.httpCookieStore.allCookies()
        XCTAssertTrue(storedCookies.contains { $0.name == "sysauth_https" && $0.value.hasPrefix("luci-sid-") })
    }

    // MARK: - T3-13: SDK4 Plugins x Package Manager (status: 4)

    func test_T3_13_sdk4PluginsDiscoveryAndOpkgStatus4() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (client, _) = harness.makeClient()
        let credStore = MockCredentialsStore()
        let toast = ToastManager()

        let appVM = RouterAppViewModel(rpcClient: client, keychain: credStore, toastManager: toast)
        appVM.host = "192.168.8.1"
        appVM.username = harness.validUsername
        appVM.password = harness.validPassword
        await appVM.connectAndSave()

        let sdk4Views = Set(appVM.installedSDK4Plugins.map(\.view))
        XCTAssertEqual(sdk4Views, Set(["momo", "avahi-daemon", "udp-discovery-relay"]))
        let allVisible = appVM.allVisibleDestinations()
        for view in sdk4Views {
            XCTAssertTrue(allVisible.contains { $0.webViewKey == view })
        }

        let m3cVM = ApplicationsM3cViewModel(rpcClient: client, toastManager: toast, timing: Self.fastM3cTiming)
        await m3cVM.loadPlugins()
        let listCall = try XCTUnwrap(harness.rpcCalls(for: "plugins.get_list").first)
        XCTAssertEqual(listCall.paramsDictionary()["status"] as? Int, 4)

        await m3cVM.loadMomo()
        await m3cVM.loadAvahi()
        await m3cVM.loadUDPRelay()
        XCTAssertTrue(m3cVM.hasLoadedMomo)
        XCTAssertTrue(m3cVM.hasLoadedAvahi)
        XCTAssertTrue(m3cVM.hasLoadedUDPRelay)
    }

    // MARK: - T3-14: NAS (nas-web) x Overview USB Mode

    func test_T3_14_nasWebStartAfterUSBModeSwitch() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let info = try JSONDecoder().decode(SystemInfoResponse.self, from: MT3600BEFixtures.data(MT3600BEFixtures.systemGetInfo))

        let sysVM = SystemAdminViewModel(rpcClient: client, toastManager: toast, timing: Self.fastSysAdminTiming)
        let appsVM = ApplicationsViewModel(rpcClient: client, toastManager: toast, timing: Self.fastAppsTiming)

        await sysVM.loadOverviewControls(systemInfo: info)
        XCTAssertEqual(sysVM.usbOptions.map(\.value), ["usb2.0", "usb3.0"])
        let usbSaved = await sysVM.saveUSBProtocol("usb3.0")
        XCTAssertTrue(usbSaved)
        XCTAssertEqual(sysVM.usbConfig?.protocolType, "usb3.0")

        // ksmbd == false -> nas-web
        XCTAssertEqual(info.nasModuleName, "nas-web")
        await appsVM.loadNAS(module: info.nasModuleName, allowPolling: false)
        XCTAssertFalse(appsVM.nasServiceRunning)

        let started = await appsVM.startNAS(module: info.nasModuleName)
        XCTAssertTrue(started)
        XCTAssertTrue(appsVM.nasServiceRunning)
        XCTAssertFalse(appsVM.nasProtos.isEmpty)
        XCTAssertEqual(appsVM.nasDisks.count, 1)
        XCTAssertFalse(harness.hasRPCCall(module: "ksmbd"))
    }

    // MARK: - T3-15: Session Expiry (-32000) x Concurrent Multi-Category Calls

    func test_T3_15_sessionExpiryCoalescingAcrossConcurrentModules() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        XCTAssertEqual(harness.loginCount, 1)

        harness.invalidateCurrentSID = true

        async let statusTask: SystemStatusResponse = client.call(module: "system", method: "get_status")
        async let clientsTask: ClientsListResponse = client.call(module: "clients", method: "get_list")
        async let vpnTask: VPNDashboardTunnelListResponse = client.call(module: "vpn-client", method: "get_tunnel")

        let (status, clients, tunnels) = try await (statusTask, clientsTask, vpnTask)
        XCTAssertEqual(status.system?.mode, 0)
        XCTAssertEqual(status.system?.cpu?.temperature, 68)
        XCTAssertEqual(clients.clients.count, 2)
        XCTAssertEqual(tunnels.maxTunnels, 5)
        XCTAssertEqual(harness.loginCount, 2)
    }

    // MARK: - T3-16: Credentials Store x HTTP->HTTPS 302 Login

    func test_T3_16_credentialsStoreHTTPToHTTPS302LoginAndRefresh() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.simulateHTTPToHTTPSRedirect = true

        let (client, _) = harness.makeClient(useLANTrustDelegate: true)
        let savedCreds = RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword")
        let credStore = MockCredentialsStore(initial: savedCreds)
        let appVM = RouterAppViewModel(rpcClient: client, keychain: credStore, toastManager: ToastManager())

        await appVM.bootstrapIfNeeded()

        // Saved plaintext HTTP credentials must require explicit user confirmation before connecting.
        XCTAssertTrue(appVM.pendingInsecureAutoConnect)
        XCTAssertEqual(appVM.selectedDestination, .connectionSettings)
        XCTAssertEqual(appVM.connectionState, .disconnected)
        XCTAssertEqual(harness.loginCount, 0)

        await appVM.confirmInsecureHTTPAutoConnect()

        XCTAssertFalse(appVM.pendingInsecureAutoConnect)
        XCTAssertTrue(appVM.connectionState.isConnected)
        XCTAssertTrue(appVM.isUsingInsecureHTTPConnection)
        XCTAssertNotNil(appVM.overview)
        XCTAssertGreaterThanOrEqual(harness.loginCount, 1)
        XCTAssertTrue(harness.recordedHTTPRequests.contains { $0.scheme == "http" && $0.path == "/rpc" })
        XCTAssertTrue(harness.recordedHTTPRequests.contains { $0.scheme == "https" && $0.path == "/rpc" })
    }

    // MARK: - T3-17: Admin Password Change x Subsequent Session Auth

    func test_T3_17_adminPasswordChangeDisconnectAndSubsequentAuth() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (client, _) = harness.makeClient()
        let credStore = MockCredentialsStore()
        let toast = ToastManager()
        let appVM = RouterAppViewModel(rpcClient: client, keychain: credStore, toastManager: toast)
        appVM.host = "192.168.8.1"
        appVM.username = "root"
        appVM.password = "goodpassword"
        await appVM.connectAndSave()
        XCTAssertTrue(appVM.connectionState.isConnected)

        let sysVM = SystemAdminViewModel(rpcClient: client, toastManager: toast, timing: Self.fastSysAdminTiming)
        let changed = await sysVM.changeAdminPassword(
            username: "root",
            oldPassword: "goodpassword",
            newPassword: "NewStrongPass123!",
            confirmPassword: "NewStrongPass123!",
            appViewModel: appVM
        )
        XCTAssertTrue(changed)
        XCTAssertEqual(appVM.connectionState, .disconnected)
        XCTAssertEqual(appVM.password, "")
        let sidAfterChange = await client.currentSID
        XCTAssertNil(sidAfterChange)

        // Update credentials and re-authenticate with new password
        appVM.password = "NewStrongPass123!"
        await appVM.connectAndSave(persistToKeychain: true)
        XCTAssertTrue(appVM.connectionState.isConnected)
        XCTAssertEqual(try credStore.load()?.password, "NewStrongPass123!")
    }

    // MARK: - T3-18: ui.check_initialized (api_extra) x Domain Timeouts

    func test_T3_18_checkInitializedTimeInfoAndDomainTimeouts() async throws {
        struct InitCheckPayload: Decodable, Sendable {
            struct TimeInfo: Decodable, Sendable {
                let apiExtra: Int?
                enum CodingKeys: String, CodingKey {
                    case apiExtra = "api_extra"
                }
            }
            let firmwareCategory: String?
            let timeInfo: TimeInfo?
            enum CodingKeys: String, CodingKey {
                case firmwareCategory = "firmware_category"
                case timeInfo = "time_info"
            }
        }

        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()

        let initResp: InitCheckPayload = try await client.call(module: "ui", method: "check_initialized")
        XCTAssertEqual(initResp.firmwareCategory, "2c")
        XCTAssertEqual(initResp.timeInfo?.apiExtra, 15)

        let wifiVM = WirelessViewModel(rpcClient: client, toastManager: toast, postSaveRefreshDelay: .zero)
        await wifiVM.loadWireless()
        let iface = try XCTUnwrap(wifiVM.bands.first?.mainIface)
        _ = await wifiVM.saveIfaceConfig(iface: iface, enabled: true, ssid: "TimeoutCheck", encryption: "psk2", key: "testpass1234", hidden: false, randomBssid: true)

        let m3cVM = ApplicationsM3cViewModel(rpcClient: client, toastManager: toast, timing: Self.fastM3cTiming)
        _ = await m3cVM.installPackage(name: "luci-app-upnp")

        let wifiSetCall = try XCTUnwrap(harness.rpcCalls(for: "wifi.set_config").last)
        let pkgInstallCall = try XCTUnwrap(harness.rpcCalls(for: "plugins.install_package").last)
        XCTAssertEqual(wifiSetCall.timeoutInterval, 60)
        XCTAssertEqual(pkgInstallCall.timeoutInterval, 180)
    }

    // MARK: - T3-19: EasyMesh x Security Scan x WebSocket Status

    func test_T3_19_easyMeshSecurityScanAndWebSocketTopicIsolation() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()

        let wifiVM = WirelessViewModel(rpcClient: client, toastManager: toast, postSaveRefreshDelay: .zero)
        await wifiVM.loadEasyMesh()
        let meshResp = await wifiVM.saveMeshConfig(enabled: true, mode: .controller)
        XCTAssertNotNil(meshResp)
        XCTAssertEqual(wifiVM.meshConfig?.enabled, true)

        let continuationBox = LockedContinuationBox()
        let sysVM = SystemAdminViewModel(
            rpcClient: client,
            toastManager: toast,
            timing: Self.fastSysAdminTiming,
            webSocketSubscriber: { _ in
                AsyncThrowingStream { continuation in
                    continuationBox.set(continuation)
                }
            }
        )
        sysVM.startSecurityScanSubscription()
        for _ in 0..<40 where !continuationBox.hasContinuation {
            try await Task.sleep(for: .milliseconds(5))
        }
        _ = await sysVM.startSecurityScan()

        // Feed mesh.status frame -> must NOT cross-contaminate security-scan.status
        let meshFrame = Data(#"{"name":"mesh.status","data":{"enabled":true}}"#.utf8)
        XCTAssertNil(RPCClient.extractWebSocketTopicPayload(from: meshFrame, expectedTopic: "security-scan.status"))
        continuationBox.yield(meshFrame)
        try await Task.sleep(for: .milliseconds(20))
        XCTAssertNil(sysVM.securityScanStatus)

        // Feed real security-scan.status frame
        let scanFrame = MT3600BEFixtures.data(MT3600BEFixtures.securityScanWSStatus)
        continuationBox.yield(scanFrame)
        for _ in 0..<40 where sysVM.securityScanStatus == nil {
            try await Task.sleep(for: .milliseconds(5))
        }
        XCTAssertEqual(sysVM.securityScanStatus?.score, 85)
        XCTAssertEqual(sysVM.securityScanStatus?.items.first?.id, "wan_ssh")
        sysVM.stopSecurityScanSubscription()
    }

    // MARK: - T3-20: File Upload/Download x VPN Profiles & Logs Export

    func test_T3_20_fileUploadAndDownloadAcrossVPNAndLogs() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()

        let vpnVM = VPNViewModel(rpcClient: client, toastManager: toast, timing: Self.fastVPNTiming)
        let vpnServerVM = VPNServerViewModel(rpcClient: client, toastManager: toast, timing: Self.fastVPNServerTiming)
        let sysVM = SystemAdminViewModel(rpcClient: client, toastManager: toast, timing: Self.fastSysAdminTiming)

        let ovpnPayload = Data("client\ndev tun\nproto udp\nremote vpn.example.com 1194\n".utf8)
        let check = await vpnVM.uploadOVPNConfigFile(filename: "work.ovpn", data: ovpnPayload, groupID: 42443)
        XCTAssertEqual(check?.passed, ["client.ovpn"])
        XCTAssertTrue(harness.uploadedFiles.keys.contains { $0.contains("work.ovpn") })

        let exportedOVPN = await vpnServerVM.exportAndDownloadOVPNConfig(addresses: ["203.0.113.10"])
        XCTAssertEqual(exportedOVPN, MT3600BEFixtures.ovpnServerClientOVPNData)

        let exportedLogs = await sysVM.exportLogs(includeDebug: true)
        XCTAssertEqual(exportedLogs, MT3600BEFixtures.logreadExportTarBytes)
    }

    // MARK: - T3-21: Ethernet WAN x Port MAC Clone

    func test_T3_21_ethernetWANPPPoEAndPortMACClone() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let info = try JSONDecoder().decode(SystemInfoResponse.self, from: MT3600BEFixtures.data(MT3600BEFixtures.systemGetInfo))

        let internetVM = InternetViewModel(rpcClient: client, toastManager: toast)
        let f210VM = NetworkF210ViewModel(rpcClient: client, toastManager: toast)

        await internetVM.loadInternetAccess(systemInfo: info)
        internetVM.cableProtocol = .pppoe
        internetVM.pppoeUsername = "isp_user"
        internetVM.pppoePassword = "isp_password"
        internetVM.cableVlanID = "10"
        internetVM.cableMTU = "1492"
        await internetVM.saveCableConfig()

        await f210VM.loadEthernetPortsData(systemInfo: info)
        let macSaved = await f210VM.saveEthernetPortConfig(NetworkEthernetSetPortConfigParams(
            name: "wan",
            mode: "wan",
            macaddr: NetworkEthernetSetPortMACPayload(mode: "clone", macaddr: "AA:BB:CC:DD:EE:02", update: nil, period: nil),
            vlanMode: nil,
            pvid: nil,
            trunkTag: nil
        ))
        XCTAssertTrue(macSaved)

        await internetVM.loadInternetAccess(systemInfo: info)
        await f210VM.loadEthernetPortsData(systemInfo: info)
        XCTAssertEqual(internetVM.cableConfigs[.wan]?.protocolType, "pppoe")
        XCTAssertEqual(internetVM.cableConfigs[.wan]?.vlanid?.value, 10)
        XCTAssertEqual(f210VM.ethernetPorts.first(where: { $0.name == "wan" })?.macaddr?.mode, "clone")
        XCTAssertEqual(f210VM.ethernetPorts.first(where: { $0.name == "wan" })?.macaddr?.effectiveDisplayMAC, "AA:BB:CC:DD:EE:02")
    }

    // MARK: - T3-22: Multi-WAN x WAN / Repeater / Tethering / USB Modem

    func test_T3_22_multiWANFailoverAcrossAllFourWANSources() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.setUSBModemAttached(true)
        harness.setTetheringUnconfigured(false)
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let info = try JSONDecoder().decode(SystemInfoResponse.self, from: MT3600BEFixtures.data(MT3600BEFixtures.systemGetInfo))

        let internetVM = InternetViewModel(rpcClient: client, toastManager: toast)
        await internetVM.loadInternetAccess(systemInfo: info)
        _ = await internetVM.connectRepeater(RepeaterConnectParams(
            ssid: "UpstreamWiFi",
            remember: true,
            protocolType: "dhcp",
            disguise: false,
            autoPortal: false,
            key: "password123",
            identity: nil,
            bssid: "AA:BB:CC:11:22:33",
            band: "5g",
            channel: 36,
            device: nil,
            macaddr: RepeaterMacConfig(mode: "default", macaddr: nil),
            ip: nil,
            netmask: nil,
            gateway: nil,
            dns: nil,
            ttl: nil,
            ttlIPv6: nil,
            mtu: nil
        ))
        internetVM.tetheringSelectedDevice = "usb0"
        await internetVM.connectTethering()

        await internetVM.loadMultiWAN()
        internetVM.multiWANMode = .failover
        internetVM.multiWANPriorityOrder = ["wan", "wwan", "secondwan"]
        await internetVM.saveMultiWANConfig()
        let sensSaved = await internetVM.saveMultiWANSensitivity(MultiWANSensitivity(level: "high", val: 1))
        XCTAssertTrue(sensSaved)
        XCTAssertEqual(internetVM.multiWANConfig?.mode, 0)
        XCTAssertEqual(internetVM.multiWANSensitivity.level, "high")
        XCTAssertEqual(internetVM.repeaterStatus?.running, true)
        XCTAssertEqual(internetVM.tetheringStatus?.status, 1)
        XCTAssertTrue(internetVM.shouldShowUSBModemSection)
    }

    // MARK: - T3-23: Network Mode ("relay") x Wi-Fi Repeater

    func test_T3_23_networkModeRelayWithWiFiRepeater() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let internetVM = InternetViewModel(rpcClient: client, toastManager: ToastManager())

        await internetVM.scanRepeater(refresh: true)
        let targetAP = try XCTUnwrap(internetVM.repeaterScanAPs.first)
        let connected = await internetVM.connectRepeater(RepeaterConnectParams(
            ssid: targetAP.ssid,
            remember: true,
            protocolType: "dhcp",
            disguise: false,
            autoPortal: false,
            key: "pass1234",
            identity: nil,
            bssid: targetAP.bssid,
            band: targetAP.band,
            channel: targetAP.channel,
            device: nil,
            macaddr: RepeaterMacConfig(mode: "default", macaddr: nil),
            ip: nil,
            netmask: nil,
            gateway: nil,
            dns: nil,
            ttl: nil,
            ttlIPv6: nil,
            mtu: nil
        ))
        XCTAssertTrue(connected)

        harness.injectRawJSON(
            for: "network.check_wan_cable",
            data: Data(#"{"cable_enabled":false,"cable_inserted":false,"macclone_enabled":false}"#.utf8)
        )
        let switched = await internetVM.applyNetworkMode(.relay, ap: targetAP, key: "pass1234", supportsSecondWAN: false)
        XCTAssertTrue(switched)
        XCTAssertEqual(internetVM.currentNetworkMode, .relay)
        XCTAssertNotNil(internetVM.postBridgeAccessGuidance)
    }

    // MARK: - T3-24: USB Tethering x USB Cellular x USB Mode

    func test_T3_24_usbTetheringUnconfiguredWithUSBModemAndUSBMode() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.setTetheringUnconfigured(true)
        harness.setUSBModemAttached(true)

        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let info = try JSONDecoder().decode(SystemInfoResponse.self, from: MT3600BEFixtures.data(MT3600BEFixtures.systemGetInfo))

        let internetVM = InternetViewModel(rpcClient: client, toastManager: toast)
        let sysVM = SystemAdminViewModel(rpcClient: client, toastManager: toast, timing: Self.fastSysAdminTiming)

        await internetVM.loadInternetAccess(systemInfo: info)
        await sysVM.loadOverviewControls(systemInfo: info)

        XCTAssertNil(internetVM.tetheringConfig)
        XCTAssertNil(internetVM.errorMessage)
        XCTAssertTrue(internetVM.isModemSectionSupported(systemInfo: info))
        XCTAssertTrue(internetVM.shouldShowUSBModemSection)
        XCTAssertEqual(sysVM.usbConfig?.protocolType, "usb3.0")
    }

    // MARK: - T3-25: Wi-Fi Environment x 5G DFS Channels x EasyMesh

    func test_T3_25_wifiEnvironmentDFSChannelsAndEasyMesh() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let wifiVM = WirelessViewModel(rpcClient: client, toastManager: toast, postSaveRefreshDelay: .zero)

        await wifiVM.loadWireless()
        let envSaved = await wifiVM.saveEnvironmentConfig(1)
        XCTAssertTrue(envSaved)
        XCTAssertEqual(wifiVM.useEnvironment, 1)
        XCTAssertTrue(wifiVM.dfsSupport)

        let band5G = try XCTUnwrap(wifiVM.bands.first { $0.normalizedBand == "5g" })
        XCTAssertTrue(band5G.channels.contains { $0.channel == 52 && $0.dfs })

        await wifiVM.loadEasyMesh()
        XCTAssertTrue(wifiVM.isMeshGracefullyDisabled)
        await wifiVM.refreshEnabledMeshDetails()
        XCTAssertTrue(wifiVM.meshDisabledErrorObserved)
    }

    // MARK: - T3-26: EasyMesh Node Operations x Overview LED

    func test_T3_26_easyMeshNodeLEDAndOverviewLEDIndependence() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let info = try JSONDecoder().decode(SystemInfoResponse.self, from: MT3600BEFixtures.data(MT3600BEFixtures.systemGetInfo))

        let sysVM = SystemAdminViewModel(rpcClient: client, toastManager: toast, timing: Self.fastSysAdminTiming)
        let wifiVM = WirelessViewModel(rpcClient: client, toastManager: toast, postSaveRefreshDelay: .zero)

        await sysVM.loadOverviewControls(systemInfo: info)
        _ = await wifiVM.saveMeshConfig(enabled: true, mode: .controller)
        await wifiVM.loadEasyMesh()

        let ctrlLEDOK = await sysVM.setLEDEnabled(false)
        XCTAssertTrue(ctrlLEDOK)
        XCTAssertEqual(sysVM.ledConfig?.ledEnable, false)

        let nodeLEDOK = await wifiVM.setNodeLED(mac: "94:83:C4:AA:BB:CC", enabled: true)
        XCTAssertTrue(nodeLEDOK)
        let child = wifiVM.flattenedTopologyNodes.first { $0.node.mac == "94:83:C4:AA:BB:CC" }
        XCTAssertEqual(child?.node.properties?.led?.enabled, true)
    }

    // MARK: - T3-27: Client Traffic x Speed Limit

    func test_T3_27_clientCleanTrafficPreservesSpeedLimitCaps() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.setNetNATEnabled(false)
        let client = try await harness.makeAuthenticatedClient()
        let info = try JSONDecoder().decode(SystemInfoResponse.self, from: MT3600BEFixtures.data(MT3600BEFixtures.systemGetInfo))

        let clientsVM = ClientsViewModel(rpcClient: client, toastManager: ToastManager(), pollInterval: .milliseconds(25), flowPollInterval: .milliseconds(25))
        await clientsVM.loadClients(systemInfo: info)

        let limited = await clientsVM.setSpeedLimit(mac: "C2:29:68:50:6D:14", downloadKBps: 2048, uploadKBps: 512, systemInfo: info)
        XCTAssertTrue(limited)
        await clientsVM.cleanTraffic(systemInfo: info)

        let phone = try XCTUnwrap(clientsVM.rawClients.first { $0.normalizedMAC == "C2:29:68:50:6D:14" })
        XCTAssertEqual(phone.totalTx.value, 0)
        XCTAssertEqual(phone.totalRx.value, 0)
        XCTAssertEqual(phone.limitRx.value, 2048)
        XCTAssertEqual(phone.limitTx.value, 512)
    }

    // MARK: - T3-28: Per-Client Speed Limit x Global QoS

    func test_T3_28_perClientSpeedLimitAndGlobalQoSConsistency() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.setNetNATEnabled(false)
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let info = try JSONDecoder().decode(SystemInfoResponse.self, from: MT3600BEFixtures.data(MT3600BEFixtures.systemGetInfo))

        let clientsVM = ClientsViewModel(rpcClient: client, toastManager: toast, pollInterval: .milliseconds(25), flowPollInterval: .milliseconds(25))
        let f211VM = NetworkF211ViewModel(rpcClient: client, toastManager: toast, timing: Self.fastF211Timing)

        await clientsVM.loadClients(systemInfo: info)
        let speedLimitSaved = await clientsVM.setSpeedLimit(mac: "C2:29:68:50:6D:14", downloadKBps: 1024, uploadKBps: 256, systemInfo: info)
        XCTAssertTrue(speedLimitSaved)

        let dpiActivated = await f211VM.activateDPIForQoS()
        XCTAssertTrue(dpiActivated)
        let qosSaved = await f211VM.saveQoSConfig(NetworkSetQoSParams(
            enable: true,
            upload: .integer(100),
            download: .integer(500),
            activeMode: "device",
            macs: ["C2:29:68:50:6D:14"],
            appPriority: NetworkQoSAppPriority(),
            advancedRules: []
        ))
        XCTAssertTrue(qosSaved)

        await f211VM.loadQoSData(systemInfo: info)
        XCTAssertTrue(f211VM.qosConfig.enable)
        XCTAssertEqual(f211VM.qosConfig.macs, ["C2:29:68:50:6D:14"])
        XCTAssertTrue(f211VM.isQoSActive)
    }

    // MARK: - T3-29: DPI Base Service x Signature Upgrade x Flow Stats

    func test_T3_29_dpiBaseServiceLibUpgradeAndFlowStatsTransition() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let info = try JSONDecoder().decode(SystemInfoResponse.self, from: MT3600BEFixtures.data(MT3600BEFixtures.systemGetInfo))

        let sysVM = SystemAdminViewModel(rpcClient: client, toastManager: toast, timing: Self.fastSysAdminTiming)
        let clientsVM = ClientsViewModel(rpcClient: client, toastManager: toast, pollInterval: .milliseconds(25), flowPollInterval: .milliseconds(25))

        // Disabled top apps returns [] -> nil
        let rawTopDisabled: EmptyArrayOrObject<TopAppFlowStatsResponse> = try await client.call(
            module: "flow_statistics",
            method: "get_top_app_flow_statistics",
            params: FlowTopAppsParams(top: "10", searchClient: nil)
        )
        XCTAssertNil(rawTopDisabled.value)

        await sysVM.loadUpgradeState()
        let dpiUpgraded = await sysVM.upgradeDPILib()
        XCTAssertTrue(dpiUpgraded)
        XCTAssertEqual(sysVM.dpiConfig?.libVersion, "20260301_01")

        let flowEnabled = await clientsVM.enableDPIBaseService(service: .flowStatistics, systemInfo: info)
        XCTAssertTrue(flowEnabled)
        XCTAssertTrue(clientsVM.isDPIActivated)
        XCTAssertFalse(clientsVM.topAppStats.topApps.isEmpty)
        XCTAssertEqual(clientsVM.topAppStats.topApps.first?.applicationName, "youtube")
    }

    // MARK: - T3-30: VPN Client (WG + OVPN) x VPN Policy Routing

    func test_T3_30_wgAndOVPNClientsPopulateVPNPolicyViaPicker() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let vpnVM = VPNViewModel(rpcClient: client, toastManager: ToastManager(), timing: Self.fastVPNTiming)

        await vpnVM.loadWGClientData()
        let wgSaved = await vpnVM.saveWGPeer(
            groupID: 10009,
            peerID: nil,
            name: "HomeWG",
            addressV4: "10.0.0.2/32",
            addressV6: "",
            privateKey: "cGFzc3dvcmRwYXNzd29yZHBhc3N3b3JkcGFzc3dvcmQ=",
            listenPort: nil,
            dns: "1.1.1.1",
            mtu: 1420,
            allowedIPs: "0.0.0.0/0",
            endPoint: "198.51.100.1:51820",
            persistentKeepalive: 25,
            publicKey: "cHVibGlja2V5cHVibGlja2V5cHVibGlja2V5cHVibGk=",
            presharedKeyEnable: false,
            presharedKey: "",
            amnezia: "",
            includeAmnezia: false
        )
        XCTAssertTrue(wgSaved)

        await vpnVM.loadOVPNClientData()
        _ = await vpnVM.uploadOVPNConfigFile(filename: "branch.ovpn", data: Data("client\n".utf8), groupID: 42443)
        let ovpnConfirmed = await vpnVM.confirmOVPNUpload(groupID: 42443)
        XCTAssertTrue(ovpnConfirmed)

        await vpnVM.loadDashboardData()
        let wgPeerID = try XCTUnwrap(vpnVM.allConfigs.wireguard.first?.entries.first?.entryID)
        let ovpnClientID = try XCTUnwrap(vpnVM.allConfigs.openvpn.first?.entries.first?.entryID)
        XCTAssertGreaterThan(wgPeerID, 0)
        XCTAssertGreaterThan(ovpnClientID, 0)

        let tunnelAdded = await vpnVM.addTunnel(
            name: "WGRoute",
            from: VPNDashboardPolicyFrom(type: "default"),
            to: VPNDashboardPolicyTo(type: "default"),
            via: VPNDashboardPolicyVia(type: "wireguard", configs: [VPNDashboardPolicyViaConfigRef(groupID: 10009, idList: [wgPeerID])])
        )
        XCTAssertTrue(tunnelAdded)
    }

    // MARK: - T3-31: VPN Servers x Firewall WAN Access

    func test_T3_31_vpnServersCoexistWithFirewallWANAccess() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let info = try JSONDecoder().decode(SystemInfoResponse.self, from: MT3600BEFixtures.data(MT3600BEFixtures.systemGetInfo))

        let srvVM = VPNServerViewModel(rpcClient: client, toastManager: toast, timing: Self.fastVPNServerTiming)
        let f210VM = NetworkF210ViewModel(rpcClient: client, toastManager: toast)

        await srvVM.loadWGServerData()
        let wgKeyGenerated = await srvVM.generateWGServerKey()
        XCTAssertTrue(wgKeyGenerated)
        let wgStarted = await srvVM.startWGServer()
        XCTAssertTrue(wgStarted)
        XCTAssertEqual(srvVM.wgStatus.server.status, 1)

        await srvVM.loadOVPNServerData()
        let ovpnCertGenerated = await srvVM.generateOVPNServerCertificate()
        XCTAssertTrue(ovpnCertGenerated)
        let ovpnStarted = await srvVM.startOVPNServer()
        XCTAssertTrue(ovpnStarted)
        XCTAssertEqual(srvVM.ovpnStatus.status, 1)

        await f210VM.loadManagementControlData(systemInfo: info)
        let savedWAN = await f210VM.saveWANAccessConfig(NetworkSetWANAccessParams(
            enableHTTPS: true,
            enablePING: false,
            enableSSH: false,
            enableWhitelist: false,
            whitelist: []
        ))
        XCTAssertTrue(savedWAN)
        XCTAssertFalse(f210VM.wanAccessConfig.enableSSH)
    }

    // MARK: - T3-32: Tor x WireGuard Server x Switch Button

    func test_T3_32_torWGServerAndPhysicalSwitchCoordination() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let info = try JSONDecoder().decode(SystemInfoResponse.self, from: MT3600BEFixtures.data(MT3600BEFixtures.systemGetInfo))

        let srvVM = VPNServerViewModel(rpcClient: client, toastManager: toast, timing: Self.fastVPNServerTiming)
        let sysVM = SystemAdminViewModel(rpcClient: client, toastManager: toast, timing: Self.fastSysAdminTiming)

        await srvVM.loadWGServerData()
        let wgKeyGenerated = await srvVM.generateWGServerKey()
        XCTAssertTrue(wgKeyGenerated)
        let wgStarted = await srvVM.startWGServer()
        XCTAssertTrue(wgStarted)

        await srvVM.loadTorData()
        XCTAssertNil(srvVM.torStatus)
        let torSaved = await srvVM.saveTorConfig(enable: true, manual: true, countries: ["US"])
        XCTAssertTrue(torSaved)
        XCTAssertEqual(srvVM.torStatus?.status, 1)

        harness.setSwitchButtonSyncStatus(0)
        await sysVM.loadSwitchButton(systemInfo: info, systemMode: 0)
        _ = await sysVM.applySwitchButton(funcName: "tor", subFunc: nil)
        XCTAssertNotNil(sysVM.pendingSyncConfirmation)
        let switchConfirmed = await sysVM.confirmSwitchButtonSync(sync: true)
        XCTAssertTrue(switchConfirmed)
        XCTAssertEqual(sysVM.switchConfig.funcName, "tor")
    }

    // MARK: - T3-33: Tailscale x ZeroTier

    func test_T3_33_tailscaleAndZeroTierQuirkyDisabledToActive() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let appsVM = ApplicationsViewModel(rpcClient: client, toastManager: ToastManager(), timing: Self.fastAppsTiming)

        await appsVM.loadTailscale(allowPolling: false)
        XCTAssertEqual(appsVM.tailscaleStatus.connectionState, .stopped)

        await appsVM.loadZeroTier(allowPolling: false)
        XCTAssertNil(appsVM.zeroTierStatus)

        let tsOK = await appsVM.saveTailscaleConfig(TailscaleSetConfigParams(
            enabled: true, exitNodeIP: nil, runExitNode: false, wanEnabled: false, lanEnabled: true, masq: true
        ))
        XCTAssertTrue(tsOK)
        XCTAssertEqual(appsVM.tailscaleStatus.connectionState, .needAuth)

        let ztOK = await appsVM.saveZeroTierConfig(
            enabled: true, networkID: "8056c2e21c000001", lanEnabled: true, wanEnabled: false
        )
        XCTAssertTrue(ztOK)
        XCTAssertEqual(appsVM.zeroTierStatus?.status, 0)
        XCTAssertEqual(appsVM.zeroTierStatus?.zerotierIP, "10.147.20.5")
    }

    // MARK: - T3-34: ZeroTier/Tailscale x DNS x NAS

    func test_T3_34_overlaySubnetSharingWithDNSHostsAndNAS() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()

        let appsVM = ApplicationsViewModel(rpcClient: client, toastManager: toast, timing: Self.fastAppsTiming)
        let dnsVM = NetworkF29ViewModel(rpcClient: client, toastManager: toast)

        let ztSaved = await appsVM.saveZeroTierConfig(enabled: true, networkID: "8056c2e21c000001", lanEnabled: true, wanEnabled: false)
        XCTAssertTrue(ztSaved)
        await dnsVM.loadDNSHosts()
        let hostsSaved = await dnsVM.saveDNSHosts("127.0.0.1 localhost\n192.168.8.1 nas.lan\n")
        XCTAssertTrue(hostsSaved)

        let nasStarted = await appsVM.startNAS(module: "nas-web")
        XCTAssertTrue(nasStarted)
        let shareAdded = await appsVM.addNASShare(
            module: "nas-web",
            params: NASAddShareParams(file: "/mnt/sda1/Public", proto: "samba", shareName: "OverlayPublic", publicAccess: 1, publicReadonly: 0, users: nil)
        )
        XCTAssertTrue(shareAdded)

        await dnsVM.loadDNSHosts()
        XCTAssertTrue(dnsVM.hostsContent.contains("192.168.8.1 nas.lan"))
        XCTAssertTrue(appsVM.nasFlattenedShares.contains { $0.shareName == "OverlayPublic" })
    }

    // MARK: - T3-35: DDNS x GoodCloud x Logs

    func test_T3_35_ddnsGoodCloudAndCloudLogsWithoutDynamicDNS() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let m3cVM = ApplicationsM3cViewModel(rpcClient: client, toastManager: ToastManager(), timing: Self.fastM3cTiming)

        await m3cVM.loadDDNS()
        let ddnsSaved = await m3cVM.saveDDNS(enableDDNS: true)
        XCTAssertTrue(ddnsSaved)
        await m3cVM.runDDNSTest()
        XCTAssertEqual(m3cVM.ddnsStatus?.status, 0)
        XCTAssertEqual(m3cVM.ddnsStatus?.ddns, "xk4cc6a.glddns.com")

        await m3cVM.loadGoodCloud()
        let cloudSaved = await m3cVM.saveGoodCloud(enabled: true, serverURL: "https://www.goodcloud.xyz", countryCode: "CN")
        XCTAssertTrue(cloudSaved)
        await m3cVM.refreshGoodCloudLogs()
        XCTAssertFalse(m3cVM.goodCloudLogs.isEmpty)
        XCTAssertFalse(harness.hasRPCCall(module: "dynamicdns"))
    }

    // MARK: - T3-36: EdgeRouter x IPv6 x Ethernet Ports

    func test_T3_36_edgeRouterIPv6RelayAndPortsStatus() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()

        let f210VM = NetworkF210ViewModel(rpcClient: client, toastManager: toast)
        let f211VM = NetworkF211ViewModel(rpcClient: client, toastManager: toast, timing: Self.fastF211Timing)

        await f210VM.loadEthernetPortsData(systemInfo: nil)
        await f211VM.loadEdgeRouterData(systemInfo: nil)
        await f211VM.loadIPv6Data(systemInfo: nil)

        let edgeSaved = await f211VM.saveEdgeRouterConfig(NetworkEdgeRouterSetConfigParams(
            enable: true,
            ip: "192.168.1.2",
            netmask: "255.255.255.0",
            gateway: "192.168.1.1",
            ignore: false,
            dns: ["192.168.1.1"]
        ))
        XCTAssertTrue(edgeSaved)
        f211VM.stopEdgeRouterStatusPolling()

        let ipv6Saved = await f211VM.saveIPv6Config(NetworkIPv6SetParams(
            enable: true, lanMode: .relay, lanDNSMode: false, lanIP: nil, lanDNS1: nil, lanDNS2: nil
        ))
        XCTAssertTrue(ipv6Saved)
        XCTAssertEqual(f211VM.ipv6Config.resolvedLANMode, .relay)
        XCTAssertTrue(f211VM.ipv6Config.lanDNSMode)
        XCTAssertFalse(f210VM.ethernetPorts.isEmpty)
    }

    // MARK: - T3-37: Management Control x Security Scan x WAN Access

    func test_T3_37_managementControlWANAccessAndSecurityScanRemediation() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let info = try JSONDecoder().decode(SystemInfoResponse.self, from: MT3600BEFixtures.data(MT3600BEFixtures.systemGetInfo))

        let f210VM = NetworkF210ViewModel(rpcClient: client, toastManager: toast)
        await f210VM.loadManagementControlData(systemInfo: info)
        let wanSaved = await f210VM.saveWANAccessConfig(NetworkSetWANAccessParams(
            enableHTTPS: false, enablePING: true, enableSSH: false, enableWhitelist: false, whitelist: []
        ))
        XCTAssertTrue(wanSaved)

        let continuationBox = LockedContinuationBox()
        let sysVM = SystemAdminViewModel(
            rpcClient: client,
            toastManager: toast,
            timing: Self.fastSysAdminTiming,
            webSocketSubscriber: { _ in
                AsyncThrowingStream { continuation in
                    continuationBox.set(continuation)
                }
            }
        )
        sysVM.startSecurityScanSubscription()
        for _ in 0..<40 where !continuationBox.hasContinuation {
            try await Task.sleep(for: .milliseconds(5))
        }
        let scanStarted = await sysVM.startSecurityScan()
        XCTAssertTrue(scanStarted)
        continuationBox.yield(MT3600BEFixtures.data(MT3600BEFixtures.securityScanWSStatus))
        for _ in 0..<40 where sysVM.securityScanStatus == nil {
            try await Task.sleep(for: .milliseconds(5))
        }

        let item = try XCTUnwrap(sysVM.securityScanStatus?.items.first { $0.id == "wan_ssh" })
        let fixedItem = await sysVM.fixSecurityItem(item)
        XCTAssertTrue(fixedItem)
        let fixCall = try XCTUnwrap(harness.rpcCalls(for: "security-scan.fix_item").last)
        XCTAssertEqual(fixCall.paramsDictionary()["id"] as? String, "wan_ssh")
        sysVM.stopSecurityScanSubscription()
    }

    // MARK: - T3-38: Firewall ACL (Direct Array) x UPnP x IGMP

    func test_T3_38_firewallACLDirectArrayWithUPnPAndIGMP() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()

        let f210VM = NetworkF210ViewModel(rpcClient: client, toastManager: toast)
        let f211VM = NetworkF211ViewModel(rpcClient: client, toastManager: toast, timing: Self.fastF211Timing)

        await f210VM.loadACLData(systemInfo: nil)
        XCTAssertEqual(f210VM.aclRuleList.count, 1)

        let aclAdded = await f210VM.addACLRule(NetworkACLAddRuleParams(
            name: "IoTDropLAN",
            family: "ipv4",
            proto: "",
            src: "iot",
            srcIP: ["192.168.10.0/24"],
            srcPort: "",
            dest: "lan",
            destIP: ["192.168.8.0/24"],
            destPort: "",
            target: "DROP",
            enabled: true
        ))
        XCTAssertTrue(aclAdded)

        await f211VM.loadUPnPData(systemInfo: nil)
        let upnpSaved = await f211VM.saveUPnPConfig(enabled: true)
        XCTAssertTrue(upnpSaved)
        f211VM.stopUPnPMappingPolling()

        await f211VM.loadIGMPData(systemInfo: nil)
        let igmpSaved = await f211VM.saveIGMPConfig(enable: true, version: 3)
        XCTAssertTrue(igmpSaved)

        XCTAssertTrue(f210VM.aclRuleList.contains { $0.name == "IoTDropLAN" })
        XCTAssertTrue(f211VM.upnpConfig.enabled)
        XCTAssertTrue(f211VM.igmpConfig.enable)
        XCTAssertEqual(f211VM.igmpConfig.version, 3)
    }

    // MARK: - T3-39: Local Firmware Upgrade x Fan/LED x Switch

    func test_T3_39_localFirmwareUploadCheckWithFanLEDAndSwitch() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let info = try JSONDecoder().decode(SystemInfoResponse.self, from: MT3600BEFixtures.data(MT3600BEFixtures.systemGetInfo))

        let sysVM = SystemAdminViewModel(rpcClient: client, toastManager: ToastManager(), timing: Self.fastSysAdminTiming)
        await sysVM.loadOverviewControls(systemInfo: info)
        let fanSaved = await sysVM.saveFanConfig(temperature: 70)
        XCTAssertTrue(fanSaved)
        let ledSaved = await sysVM.setLEDEnabled(false)
        XCTAssertTrue(ledSaved)

        harness.setLocalFirmwareCheckStatus(0)
        let uploaded = await sysVM.uploadAndCheckLocalFirmwareData(
            filename: "openwrt-mt3600be.img",
            data: Data("MT3600BE-FIRMWARE-IMAGE".utf8)
        )
        XCTAssertTrue(uploaded)
        XCTAssertEqual(sysVM.localCheckResult?.checkStatus, .pass)
        XCTAssertTrue(sysVM.localCheckResult?.checkStatus.allowsInstall == true)

        await sysVM.loadSwitchButton(systemInfo: info, systemMode: 0)
        let switchApplied = await sysVM.applySwitchButton(funcName: "led", subFunc: nil)
        XCTAssertFalse(switchApplied)
        XCTAssertNotNil(sysVM.pendingSyncConfirmation)
        let switchConfirmed = await sysVM.confirmSwitchButtonSync(sync: true)
        XCTAssertTrue(switchConfirmed)

        await sysVM.loadOverviewControls(systemInfo: info)
        XCTAssertEqual(sysVM.fanConfig?.temperature, 70)
        XCTAssertEqual(sysVM.ledConfig?.ledEnable, false)
    }
}

private final class LockedContinuationBox: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: AsyncThrowingStream<Data, Error>.Continuation?

    var hasContinuation: Bool {
        lock.lock()
        defer { lock.unlock() }
        return continuation != nil
    }

    func set(_ value: AsyncThrowingStream<Data, Error>.Continuation) {
        lock.lock()
        continuation = value
        lock.unlock()
    }

    func yield(_ data: Data) {
        lock.lock()
        let c = continuation
        lock.unlock()
        c?.yield(data)
    }
}
