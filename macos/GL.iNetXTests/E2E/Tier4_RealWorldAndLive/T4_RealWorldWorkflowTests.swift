import Foundation
import WebKit
import XCTest
@testable import GL_iNetX

@MainActor
final class T4_RealWorldWorkflowTests: XCTestCase {
    // MARK: - Fast Test Timing Configurations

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

    private static let fastF211Timing = NetworkF211ViewModel.TimingConfiguration(
        upnpPollInterval: .seconds(60),
        edgeRouterPollInterval: .seconds(60),
        speedtestPollInterval: .milliseconds(5),
        ipv6PostSaveDelay: .zero,
        igmpSettleDelay: .zero,
        netAdvancedSettleDelay: .zero,
        networkQualityEnableDelay: .zero
    )

    private static let fastVPNTiming = VPNViewModel.TimingConfiguration(
        dashboardPollInterval: .seconds(60)
    )

    private static let fastVPNServerTiming = VPNServerViewModel.TimingConfiguration(
        serverPollInterval: .seconds(60),
        torPollInterval: .seconds(60)
    )

    private static let fastSysAdminTiming = SystemAdminViewModel.TimingConfiguration(
        onlineUpgradePollInterval: .milliseconds(5),
        pingRetryInterval: .milliseconds(5),
        maxPingAttempts: 2
    )

    private static let fastLuCITiming = LuCIPortalViewModel.TimingConfiguration(
        pollInterval: .milliseconds(10),
        initialInstallPollDelay: .zero
    )

    private func decodeDefaultSystemInfo() throws -> SystemInfoResponse {
        try JSONDecoder().decode(
            SystemInfoResponse.self,
            from: MT3600BEFixtures.data(MT3600BEFixtures.systemGetInfo)
        )
    }

    // MARK: - WF-01: First Launch, HTTP->HTTPS 302 Login & Capability Bootstrap

    func test_WF_01_firstLaunchHTTP302LoginAndCapabilityBootstrap() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.simulateHTTPToHTTPSRedirect = true

        let (client, _) = harness.makeClient(useLANTrustDelegate: true)
        let credStore = MockCredentialsStore()
        let toast = ToastManager()
        let appVM = RouterAppViewModel(rpcClient: client, keychain: credStore, toastManager: toast)

        appVM.host = "192.168.8.1"
        appVM.useHTTPS = false
        appVM.username = harness.validUsername
        appVM.password = harness.validPassword

        await appVM.connectAndSave(persistToKeychain: true)

        XCTAssertTrue(appVM.connectionState.isConnected)
        XCTAssertNotNil(appVM.overview)
        XCTAssertEqual(appVM.selectedDestination, .overview)
        XCTAssertEqual(harness.loginCount, 1)

        // HTTP -> HTTPS 302 preserved POST JSON-RPC body
        XCTAssertTrue(harness.recordedHTTPRequests.contains { $0.scheme == "http" && $0.path == "/rpc" })
        XCTAssertTrue(harness.recordedHTTPRequests.contains { $0.scheme == "https" && $0.path == "/rpc" })

        // Credentials persisted to injected mock store (zero Keychain)
        let savedCreds = try credStore.load()
        XCTAssertEqual(savedCreds?.host, "192.168.8.1")
        XCTAssertEqual(savedCreds?.username, "root")

        // 7 categories populated + CN non-censorship + unsupported exclusion
        XCTAssertEqual(SidebarCategory.allCases.count, 7)
        let info = try XCTUnwrap(appVM.systemInfo)
        XCTAssertEqual(info.countryCode, "CN")
        XCTAssertEqual(info.nasModuleName, "nas-web")
        XCTAssertEqual(appVM.storageModuleName, "nas-web")
        XCTAssertTrue(info.supportsMLO)
        XCTAssertFalse(info.supportsBark)
        XCTAssertFalse(info.supportsLCDSchedule)
        XCTAssertFalse(info.supportsPassthrough)

        let vpnVisible = appVM.visibleDestinations(for: .vpn)
        XCTAssertTrue(vpnVisible.contains(.vpnDashboard))
        XCTAssertTrue(vpnVisible.contains(.vpnClient))
        XCTAssertTrue(vpnVisible.contains(.wireGuardServer))
        XCTAssertTrue(vpnVisible.contains(.openVPNServer))
        XCTAssertTrue(vpnVisible.contains(.tor))

        let appsVisible = appVM.visibleDestinations(for: .applications)
        XCTAssertTrue(appsVisible.contains(.adGuardHome))
        XCTAssertTrue(appsVisible.contains(.dynamicDNS))
        XCTAssertTrue(appsVisible.contains(.networkStorage))

        let allViewKeys = Set(
            SidebarCategory.allCases
                .flatMap { appVM.visibleDestinations(for: $0) }
                .map(\.webViewKey)
        )
        for excluded in ["bark", "goodpas", "cellular-detail", "sms", "esim"] {
            XCTAssertFalse(allViewKeys.contains(excluded))
        }
    }

    // MARK: - WF-02: WAN PPPoE VLAN Setup & Multi-WAN Failover

    func test_WF_02_wanPPPoEVLANSetupAndMultiWANFailover() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let info = try decodeDefaultSystemInfo()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)

        await vm.loadInternetAccess(systemInfo: info)
        XCTAssertEqual(vm.cableConfigs[.wan]?.protocolType, "dhcp")

        // Conflict error (-1) preserves user form and shows error toast
        harness.injectAPIError(for: "cable.set_config", errCode: -1, errMsg: "VLAN conflict")
        vm.cableProtocol = .pppoe
        vm.pppoeUsername = "isp_user"
        vm.pppoePassword = "isp_password"
        vm.cableVlanID = "10"
        vm.cableMTU = "1492"
        await vm.saveCableConfig()
        XCTAssertEqual(toast.currentToast?.style, .error)

        // Retry after clearing conflict
        harness.clearInjections()
        await vm.saveCableConfig()
        XCTAssertEqual(toast.currentToast?.style, .success)
        XCTAssertEqual(vm.cableConfigs[.wan]?.protocolType, "pppoe")
        XCTAssertEqual(vm.cableConfigs[.wan]?.vlanid?.value, 10)
        XCTAssertEqual(vm.cableConfigs[.wan]?.mtu?.value, 1492)

        // Load-then-save sequence verification
        let routeKeys = harness.recordedRPCCalls.map(\.routeKey)
        let firstGetIdx = try XCTUnwrap(routeKeys.firstIndex(of: "cable.get_config"))
        let lastSetIdx = try XCTUnwrap(routeKeys.lastIndex(of: "cable.set_config"))
        let reloadGetIdx = try XCTUnwrap(routeKeys.lastIndex(of: "cable.get_config"))
        XCTAssertLessThan(firstGetIdx, lastSetIdx)
        XCTAssertLessThan(lastSetIdx, reloadGetIdx)

        // Multi-WAN failover + high sensitivity
        await vm.loadMultiWAN()
        vm.multiWANMode = .failover
        if vm.multiWANPriorityOrder.contains("secondwan") {
            vm.multiWANPriorityOrder = ["wan", "secondwan", "wwan"]
        }
        await vm.saveMultiWANConfig()
        let sensSaved = await vm.saveMultiWANSensitivity(MultiWANSensitivity(level: "high", val: 1))
        XCTAssertTrue(sensSaved)
        XCTAssertEqual(vm.multiWANConfig?.mode, 0)
        XCTAssertEqual(vm.multiWANSensitivity.level, "high")
    }

    // MARK: - WF-03: Travel Wi-Fi Repeater & USB Tethering Fallback

    func test_WF_03_travelWiFiRepeaterAndUSBTetheringFallback() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let info = try decodeDefaultSystemInfo()
        let vm = InternetViewModel(rpcClient: client, toastManager: toast)

        // Initially tethering.get_config returns `[]` (Mismatch #1)
        await vm.loadInternetAccess(systemInfo: info)
        XCTAssertNil(vm.tetheringConfig)
        XCTAssertNil(vm.errorMessage)

        await vm.scanRepeater(refresh: true)
        let targetAP = try XCTUnwrap(vm.repeaterScanAPs.first)
        let connected = await vm.connectRepeater(RepeaterConnectParams(
            ssid: targetAP.ssid,
            remember: true,
            protocolType: "dhcp",
            disguise: false,
            autoPortal: false,
            key: "travelpass123",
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
        XCTAssertEqual(vm.repeaterStatus?.running, true)

        vm.repeaterLockBand = "5g"
        await vm.saveRepeaterConfig()
        XCTAssertEqual(vm.repeaterConfig?.lockBand, "5g")

        // USB Tethering fallback with TTL 65
        vm.tetheringSelectedDevice = "usb0"
        vm.tetheringTTL = "65"
        vm.tetheringMTU = "1480"
        await vm.connectTethering()

        XCTAssertEqual(vm.tetheringStatus?.status, 1)
        XCTAssertEqual(vm.tetheringConfig?.ttl?.value, 65)
        XCTAssertEqual(vm.tetheringConfig?.mtu?.value, 1480)
    }

    // MARK: - WF-04: Main/Guest/IoT Wi-Fi & Wi-Fi 7 MLO Provisioning

    func test_WF_04_mainGuestIoTWiFiAndWiFi7MLOProvisioning() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let info = try decodeDefaultSystemInfo()
        let vm = WirelessViewModel(
            rpcClient: client,
            toastManager: ToastManager(),
            postSaveRefreshDelay: .zero,
            onboardingPollInterval: .milliseconds(10),
            onboardingPollTimeout: .seconds(1)
        )

        await vm.loadWireless(systemInfo: info)
        XCTAssertNil(vm.bandMode)
        XCTAssertFalse(vm.statusItems.contains { $0.normalizedBand == "s1g" || $0.normalizedBand == "6g" || $0.name == "halow0" })

        let band5G = try XCTUnwrap(vm.bands.first { $0.normalizedBand == "5g" })
        let main5G = try XCTUnwrap(band5G.mainIface)
        let saved5G = await vm.saveIfaceConfig(
            iface: main5G,
            enabled: true,
            ssid: "MT3600BE-5G-Workflow",
            encryption: "sae-mixed",
            key: "StrongPass1234",
            hidden: false,
            randomBssid: true
        )
        XCTAssertTrue(saved5G)
        XCTAssertEqual(harness.rpcCalls(for: "wifi.set_config").last?.timeoutInterval, 60)

        let band2G = try XCTUnwrap(vm.bands.first { $0.normalizedBand == "2g" })
        let guest2G = try XCTUnwrap(band2G.guestIface)
        let iot2G = try XCTUnwrap(band2G.iotIface)
        let guestEnabled = await vm.toggleIfaceEnabled(iface: guest2G, enabled: true)
        let iotEnabled = await vm.toggleIfaceEnabled(iface: iot2G, enabled: true)
        XCTAssertTrue(guestEnabled)
        XCTAssertTrue(iotEnabled)

        vm.mloDraft.mloEnable = true
        vm.mloDraft.ssid = "MT3600BE-MLO-Workflow"
        vm.mloDraft.selectedBands = ["2g", "5g"]
        let savedMLO = await vm.saveMLOConfig()
        XCTAssertTrue(savedMLO)
        let mloTimeout = harness.rpcCalls(for: "wifi.set_mlo_config").last?.timeoutInterval ?? 0
        XCTAssertGreaterThanOrEqual(mloTimeout, 20)

        await vm.loadWireless(systemInfo: info)
        XCTAssertEqual(vm.bands.first(where: { $0.normalizedBand == "5g" })?.mainIface?.ssid, "MT3600BE-5G-Workflow")
        XCTAssertEqual(vm.bands.first(where: { $0.normalizedBand == "2g" })?.guestIface?.enabled, true)
        XCTAssertEqual(vm.bands.first(where: { $0.normalizedBand == "2g" })?.iotIface?.enabled, true)
        XCTAssertEqual(vm.mloResult?.primaryIface?.ssid, "MT3600BE-MLO-Workflow")
        XCTAssertEqual(vm.mloResult?.primaryIface?.mloBand, ["2g", "5g"])
    }

    // MARK: - WF-05: EasyMesh Controller & Node Onboarding

    func test_WF_05_easyMeshControllerAndNodeOnboarding() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let vm = WirelessViewModel(
            rpcClient: client,
            toastManager: ToastManager(),
            postSaveRefreshDelay: .zero,
            onboardingPollInterval: .milliseconds(5),
            onboardingPollTimeout: .seconds(1)
        )

        // Disabled EasyMesh surfaces disabled config & 20026001 gracefully
        await vm.loadEasyMesh()
        XCTAssertTrue(vm.isMeshGracefullyDisabled)
        await vm.refreshEnabledMeshDetails()
        XCTAssertTrue(vm.meshDisabledErrorObserved)

        let enabledResp = await vm.saveMeshConfig(enabled: true, mode: .controller)
        XCTAssertNotNil(enabledResp)
        XCTAssertEqual(vm.meshConfig?.enabled, true)

        await vm.runOnboardingScanLoop()
        let discoveredMAC = try XCTUnwrap(vm.onboardingScannedNodes.first?.mac)
        let added = await vm.addNodes(macs: [discoveredMAC])
        XCTAssertTrue(added)
        let addTimeout = harness.rpcCalls(for: "mesh.add_nodes").last?.timeoutInterval ?? 0
        XCTAssertGreaterThanOrEqual(addTimeout, 180)

        let renamed = await vm.setNodeName(mac: discoveredMAC, name: "Study")
        XCTAssertTrue(renamed)
        let ledOff = await vm.setNodeLED(mac: discoveredMAC, enabled: false)
        XCTAssertTrue(ledOff)

        let child = vm.flattenedTopologyNodes.first { $0.node.mac.uppercased() == discoveredMAC.uppercased() }
        XCTAssertEqual(child?.node.nodeName, "Study")
        XCTAssertEqual(child?.node.properties?.led?.enabled, false)
    }

    // MARK: - WF-06: Live Client Monitor, Speed Cap, Static Bind & Block/Unblock

    func test_WF_06_liveClientMonitorSpeedCapStaticBindAndBlockUnblock() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.setNetNATEnabled(false)
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let info = try decodeDefaultSystemInfo()
        let vm = ClientsViewModel(
            rpcClient: client,
            toastManager: toast,
            pollInterval: .milliseconds(25),
            flowPollInterval: .milliseconds(25)
        )

        await vm.loadClients(systemInfo: info)
        let phone = try XCTUnwrap(vm.rawClients.first { $0.normalizedMAC == "C2:29:68:50:6D:14" })
        XCTAssertEqual(phone.totalTx.value, 130_789_795)
        XCTAssertTrue(vm.accessControlConfig.blackMac.isEmpty)

        let aliased = await vm.updateClientInfo(
            mac: "C2:29:68:50:6D:14",
            alias: "Studio iPhone",
            deviceClass: .phone,
            systemInfo: info
        )
        XCTAssertTrue(aliased)

        let limited = await vm.setSpeedLimit(
            mac: "C2:29:68:50:6D:14",
            downloadKBps: 2048,
            uploadKBps: 512,
            systemInfo: info
        )
        XCTAssertTrue(limited)

        // Handle -22 conflict then retry with valid IP
        harness.injectAPIError(for: "vlan_subnet.add_static_bind", errCode: -22, errMsg: "IP conflict")
        let failedBind = await vm.addStaticBind(
            name: "StudioPhone",
            mac: "C2:29:68:50:6D:14",
            ip: "192.168.8.10",
            hostname: "iphone",
            oneClick: false,
            systemInfo: info
        )
        XCTAssertFalse(failedBind)
        XCTAssertTrue(toast.currentToast?.message.contains("-22") == true)

        harness.clearInjections()
        let bound = await vm.addStaticBind(
            name: "StudioPhone",
            mac: "C2:29:68:50:6D:14",
            ip: "192.168.8.50",
            hostname: "iphone",
            oneClick: false,
            systemInfo: info
        )
        XCTAssertTrue(bound)
        XCTAssertTrue(vm.staticBindEntries.contains { $0.ip == "192.168.8.50" })

        // Block then unblock MAC
        await vm.toggleClientAccess(client: phone, enabled: true, systemInfo: info)
        XCTAssertEqual(vm.accessControlConfig.blackMac, ["C2:29:68:50:6D:14"])
        XCTAssertEqual(vm.rawClients.first(where: { $0.normalizedMAC == "C2:29:68:50:6D:14" })?.blocked, true)

        await vm.toggleClientAccess(client: phone, enabled: false, systemInfo: info)
        XCTAssertTrue(vm.accessControlConfig.blackMac.isEmpty)
        XCTAssertEqual(vm.rawClients.first(where: { $0.normalizedMAC == "C2:29:68:50:6D:14" })?.blocked, false)
    }

    // MARK: - WF-07: Flow Statistics, Content Protection & Parental Control

    func test_WF_07_flowStatisticsContentProtectionAndParentalControl() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.setNetNATEnabled(false)
        let client = try await harness.makeAuthenticatedClient()
        let info = try decodeDefaultSystemInfo()
        let vm = ClientsViewModel(
            rpcClient: client,
            toastManager: ToastManager(),
            pollInterval: .milliseconds(25),
            flowPollInterval: .milliseconds(25)
        )

        // Disabled top-apps endpoint returns [] -> nil
        let rawTopDisabled: EmptyArrayOrObject<TopAppFlowStatsResponse> = try await client.call(
            module: "flow_statistics",
            method: "get_top_app_flow_statistics",
            params: FlowTopAppsParams(top: "10", searchClient: nil)
        )
        XCTAssertNil(rawTopDisabled.value)

        let dpiEnabled = await vm.enableDPIBaseService(service: .flowStatistics, systemInfo: info)
        XCTAssertTrue(dpiEnabled)
        XCTAssertEqual(harness.rpcCalls(for: "dpi.enable_dpi_base_service").last?.timeoutInterval, 60)

        await vm.loadFlowStatistics(systemInfo: info)
        XCTAssertFalse(vm.topAppStats.topApps.isEmpty)

        let cpSaved = await vm.saveContentProtection(
            enable: true,
            categories: ["adult", "gambling"],
            apps: [],
            domainText: "blocked.example.com",
            systemInfo: info
        )
        XCTAssertTrue(cpSaved)
        XCTAssertTrue(vm.contentProtectionConfig.enable)
        XCTAssertEqual(Set(vm.contentProtectionConfig.categoryList), Set(["adult", "gambling"]))

        let pcEnabled = await vm.setParentalControlEnabled(true, systemInfo: info)
        XCTAssertTrue(pcEnabled)

        var draft = ClientsViewModel.ParentalGroupDraft()
        draft.name = "KidsBedtime"
        draft.enabled = true
        draft.selectedMACs = ["C2:29:68:50:6D:14"]
        draft.selectedCategories = ["social"]
        draft.schedulesEnabled = true
        draft.scheduleMode = .everyday
        draft.everydaySchedule = ParentalScheduleEntry(week: 0, enabled: true, begin: "22:00", end: "07:00")

        let groupAdded = await vm.addParentalControlGroup(draft, systemInfo: info)
        XCTAssertTrue(groupAdded)
        XCTAssertEqual(vm.parentalControlConfig.groups.first?.name, "KidsBedtime")
        XCTAssertEqual(vm.parentalControlConfig.groups.first?.schedules.first?.begin, "22:00")
    }

    // MARK: - WF-08: WireGuard Client .conf Upload & Policy Routing

    func test_WF_08_wireGuardClientConfUploadAndPolicyRouting() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let vm = VPNViewModel(rpcClient: client, toastManager: ToastManager(), timing: Self.fastVPNTiming)

        await vm.loadWGClientData()
        let confData = Data("[Interface]\nPrivateKey = AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=\n[Peer]\nPublicKey = BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB=\n".utf8)
        let checkResp = await vm.uploadWGConfigFile(filename: "wg0.conf", data: confData, groupID: 10009)
        XCTAssertEqual(checkResp?.passed, ["wg0.conf"])
        XCTAssertEqual(harness.uploadedFiles["/tmp/wg_upload/wg0.conf"], confData)

        let confirmed = await vm.confirmWGUpload(groupID: 10009)
        XCTAssertTrue(confirmed)

        await vm.loadDashboardData()
        let wgGroup = try XCTUnwrap(vm.allConfigs.wireguard.first)
        let peerID = try XCTUnwrap(wgGroup.entries.first?.entryID)

        let added = await vm.addTunnel(
            name: "MacDomainPolicy",
            from: VPNDashboardPolicyFrom(type: "mac", macList: ["C2:29:68:50:6D:14"]),
            to: VPNDashboardPolicyTo(type: "domain", domainList: "example.com"),
            via: VPNDashboardPolicyVia(type: "wireguard", configs: [VPNDashboardPolicyViaConfigRef(groupID: wgGroup.groupID, idList: [peerID])])
        )
        XCTAssertTrue(added)

        let tunnelID = try XCTUnwrap(vm.tunnelResponse.tunnels.first?.tunnelID)
        let optsSaved = await vm.saveTunnelOptions(
            tunnelID: tunnelID,
            mtu: 1420,
            localAccess: false,
            masq: true,
            servicePolicy: true,
            killswitch: true
        )
        XCTAssertTrue(optsSaved)

        await vm.loadDashboardData()
        let persisted = try XCTUnwrap(vm.tunnelResponse.tunnels.first { $0.tunnelID == tunnelID })
        XCTAssertTrue(persisted.killswitch)
        XCTAssertEqual(persisted.from.macList, ["C2:29:68:50:6D:14"])
        XCTAssertEqual(persisted.to.domainList, "example.com")
    }

    // MARK: - WF-09: WireGuard Server Peer Provisioning & OpenVPN Export

    func test_WF_09_wireGuardServerPeerProvisioningAndOpenVPNExport() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let vm = VPNServerViewModel(rpcClient: client, toastManager: ToastManager(), timing: Self.fastVPNServerTiming)

        await vm.loadWGServerData()
        let keyGenerated = await vm.generateWGServerKey()
        XCTAssertTrue(keyGenerated)

        let wgSaved = await vm.saveWGServerConfig(
            addressV4: "10.1.0.1/24",
            addressV6: "",
            port: 51820,
            privateKey: vm.wgConfig.privateKey,
            obfuscationEnabled: false,
            amnezia: "",
            supportsObfuscation: false
        )
        XCTAssertTrue(wgSaved)

        let peerAdded = await vm.addOrUpdateWGServerPeer(
            peerID: nil,
            name: "MacBook",
            allowedIPs: "0.0.0.0/0",
            dns: "1.1.1.1",
            presharedKeyEnable: false,
            presharedKey: "",
            persistentKeepalive: 25,
            mtu: 1420
        )
        XCTAssertTrue(peerAdded)
        let peerID = try XCTUnwrap(vm.wgPeers.first?.peerID)
        let generated = await vm.generateWGServerPeerConfig(peerID: peerID, peerName: "MacBook")
        XCTAssertNotNil(generated)
        XCTAssertFalse(generated?.privateKey.isEmpty ?? true)
        XCTAssertFalse(generated?.publicKey.isEmpty ?? true)
        XCTAssertFalse(generated?.endPoint.isEmpty ?? true)
        XCTAssertFalse(generated?.allowedIPs.isEmpty ?? true)

        let wgStarted = await vm.startWGServer()
        XCTAssertTrue(wgStarted)
        XCTAssertEqual(vm.wgStatus.server.status, 1)

        await vm.loadOVPNServerData()
        let certGen = await vm.generateOVPNServerCertificate()
        XCTAssertTrue(certGen)
        let ovpnSaved = await vm.saveOVPNServerConfig(
            mode: "tun",
            proto: "udp",
            port: 1194,
            subnetV4CIDR: "10.8.0.0/24",
            subnetV6: "",
            tapAddress: "",
            tapMask: "",
            tapStart: "",
            tapEnd: "",
            clientAuth: 0,
            auth: "SHA256",
            cipher: "AES-256-GCM",
            lzo: false,
            hmac: true,
            ta: "",
            ca: vm.ovpnConfig.ca,
            cert: vm.ovpnConfig.cert,
            key: vm.ovpnConfig.key,
            dh: vm.ovpnConfig.dh,
            clientToClient: false,
            verb: "3"
        )
        XCTAssertTrue(ovpnSaved)

        let ovpnData = await vm.exportAndDownloadOVPNConfig(addresses: ["203.0.113.10"])
        XCTAssertEqual(ovpnData, MT3600BEFixtures.ovpnServerClientOVPNData)
        XCTAssertFalse(ovpnData?.isEmpty ?? true)
    }

    // MARK: - WF-10: Tor Exit Country Selection & Status Lifecycle

    func test_WF_10_torExitCountrySelectionAndStatusLifecycle() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let vm = VPNServerViewModel(rpcClient: client, toastManager: ToastManager(), timing: Self.fastVPNServerTiming)

        await vm.loadTorData()
        XCTAssertNil(vm.torStatus)

        let enabled = await vm.saveTorConfig(enable: true, manual: true, countries: ["US", "DE"])
        XCTAssertTrue(enabled)
        XCTAssertTrue(vm.torConfig.enable)
        XCTAssertEqual(vm.torConfig.countries, ["US", "DE"])
        XCTAssertEqual(vm.torStatus?.status, 1)

        harness.setTorStatusCode(2)
        await vm.loadTorData()
        XCTAssertEqual(vm.torStatus?.status, 2)

        let disabled = await vm.saveTorConfig(enable: false, manual: true, countries: ["US", "DE"])
        XCTAssertTrue(disabled)
        XCTAssertFalse(vm.torConfig.enable)
        XCTAssertNil(vm.torStatus)
    }

    // MARK: - WF-11: AdGuard Home Live DNS Filtering & Stats Chart

    func test_WF_11_adGuardHomeLiveDNSFilteringAndStatsChart() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = ApplicationsViewModel(rpcClient: client, toastManager: toast, timing: Self.fastAppsTiming)
        defer { vm.stopAllPolling() }

        await vm.loadAdGuardHome(allowPolling: false)
        await vm.refreshAdGuardHomeStats()
        XCTAssertFalse(vm.adGuardConfig.enabled)
        XCTAssertFalse(vm.adGuardStatsUnavailable)
        XCTAssertNil(toast.currentToast)

        harness.forceAdGuardStats502 = true
        let enabled = await vm.saveAdGuardHomeConfig(enabled: true, dnsEnabled: true, overrideVPN: false)
        XCTAssertTrue(enabled)
        XCTAssertTrue(vm.adGuardStatsUnavailable)

        harness.forceAdGuardStats502 = false
        await vm.refreshAdGuardHomeStats()
        XCTAssertFalse(vm.adGuardStatsUnavailable)
        XCTAssertEqual(vm.adGuardStatsIntervalDays, 1)
        XCTAssertEqual(vm.adGuardStats.numDNSQueries, 1240)
        XCTAssertEqual(vm.adGuardStats.numBlockedFiltering, 185)
        XCTAssertEqual(vm.adGuardStats.topQueriedDomains.first?.name, "apple.com")
    }

    // MARK: - WF-12: Tailscale Auth URL Login & ZeroTier Network Join

    func test_WF_12_tailscaleAuthURLLoginAndZeroTierNetworkJoin() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let vm = ApplicationsViewModel(rpcClient: client, toastManager: ToastManager(), timing: Self.fastAppsTiming)
        defer { vm.stopAllPolling() }

        await vm.loadTailscale(allowPolling: false)
        XCTAssertNil(vm.tailscaleStatus.status)
        XCTAssertEqual(vm.tailscaleStatus.connectionState, .stopped)

        let tsEnabled = await vm.saveTailscaleConfig(TailscaleSetConfigParams(enabled: true))
        XCTAssertTrue(tsEnabled)
        let authURL = await vm.fetchTailscaleAuthURL()
        XCTAssertEqual(authURL, "https://login.tailscale.com/a/xxxxxx")

        harness.injectRawJSON(for: "tailscale.get_status", data: Data(MT3600BEFixtures.tailscaleStatusConnected.utf8))
        let tsExitSaved = await vm.saveTailscaleConfig(
            TailscaleSetConfigParams(
                enabled: true,
                exitNodeIP: "100.64.0.2",
                runExitNode: false,
                wanEnabled: true,
                lanEnabled: true,
                masq: true
            )
        )
        XCTAssertTrue(tsExitSaved)
        XCTAssertEqual(vm.tailscaleStatus.connectionState, .connected)
        XCTAssertEqual(vm.tailscaleConfig.exitNodeIP, "100.64.0.2")

        await vm.loadZeroTier(allowPolling: false)
        XCTAssertNil(vm.zeroTierStatus)
        let ztSaved = await vm.saveZeroTierConfig(
            enabled: true,
            networkID: "8056c2e21c000001",
            lanEnabled: true,
            wanEnabled: false
        )
        XCTAssertTrue(ztSaved)
        XCTAssertEqual(vm.zeroTierStatus?.status, 0)
        XCTAssertEqual(vm.zeroTierStatus?.zerotierIP, "10.147.20.5")
    }

    // MARK: - WF-13: Network Storage (nas-web) Start, User & Samba Share

    func test_WF_13_networkStorageNasWebStartUserAndSambaShare() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let info = try decodeDefaultSystemInfo()
        XCTAssertEqual(info.nasModuleName, "nas-web")

        let vm = ApplicationsViewModel(rpcClient: client, toastManager: ToastManager(), timing: Self.fastAppsTiming)
        defer { vm.stopAllPolling() }

        // Stopped NAS returns code: 1 -> sets nasServiceRunning = false cleanly
        await vm.loadNAS(module: info.nasModuleName, allowPolling: false)
        XCTAssertFalse(vm.nasServiceRunning)

        let started = await vm.startNAS(module: info.nasModuleName)
        XCTAssertTrue(started)
        XCTAssertTrue(vm.nasServiceRunning)
        XCTAssertEqual(vm.nasDisks.count, 1)

        // Password >= 10 chars per AppsValidation.validateNASPassword
        let userAdded = await vm.addNASUser(module: info.nasModuleName, name: "nasuser", password: "Secret1234")
        XCTAssertTrue(userAdded)
        XCTAssertTrue(vm.nasUsers.contains { $0.name == "nasuser" })

        let shareAdded = await vm.addNASShare(
            module: info.nasModuleName,
            params: NASAddShareParams(
                file: "/mnt/sda1/Public",
                proto: "samba",
                shareName: "Public",
                publicAccess: 0,
                publicReadonly: 0,
                users: [NASShareUserAccess(name: "nasuser", readonly: 0)]
            )
        )
        XCTAssertTrue(shareAdded)
        XCTAssertTrue(vm.nasFlattenedShares.contains { $0.shareName == "Public" && $0.proto == "samba" })
        XCTAssertFalse(harness.hasRPCCall(module: "ksmbd"))
    }

    // MARK: - WF-14: DDNS, opkg Plugins, SDK4 Plugins & LuCI WKWebView Launch

    func test_WF_14_ddnsOpkgPluginsSDK4PluginsAndLuCIWebViewLaunch() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.luciStatus = 2
        let client = try await harness.makeAuthenticatedClient(useHTTPS: true)
        let toast = ToastManager()

        let m3cVM = ApplicationsM3cViewModel(rpcClient: client, toastManager: toast, timing: Self.fastM3cTiming)
        defer { m3cVM.stopAllPolling() }

        await m3cVM.loadDDNS()
        let ddnsSaved = await m3cVM.saveDDNS(enableDDNS: true)
        XCTAssertTrue(ddnsSaved)
        XCTAssertFalse(harness.hasRPCCall(module: "dynamicdns"))

        await m3cVM.loadPlugins()
        let listCall = try XCTUnwrap(harness.rpcCalls(for: "plugins.get_list").first)
        XCTAssertEqual(listCall.paramsDictionary()["status"] as? Int, 4)

        await m3cVM.loadMomo()
        await m3cVM.loadAvahi()
        await m3cVM.loadUDPRelay()
        XCTAssertTrue(m3cVM.hasLoadedMomo)
        XCTAssertTrue(m3cVM.hasLoadedAvahi)
        XCTAssertTrue(m3cVM.hasLoadedUDPRelay)

        let luciVM = LuCIPortalViewModel(rpcClient: client, toastManager: toast, timing: Self.fastLuCITiming)
        defer { luciVM.stopPolling() }
        await luciVM.loadStatusAndPortal()

        XCTAssertEqual(luciVM.status, .installed)
        XCTAssertTrue(luciVM.cookies.contains { $0.name == "sysauth_https" })

        let dataStore = WKWebsiteDataStore.nonPersistent()
        await LuCIURLBuilder.injectCookies(luciVM.cookies, into: dataStore.httpCookieStore)
        let stored = await dataStore.httpCookieStore.allCookies()
        XCTAssertTrue(stored.contains { $0.name == "sysauth_https" && $0.value.hasPrefix("luci-sid-") })
    }

    // MARK: - WF-15: Custom VLAN Subnet, DoH DNS, Port Forward, ACL & SQM

    func test_WF_15_customVLANSubnetDoHDNSPortForwardACLAndSQM() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let info = try decodeDefaultSystemInfo()

        let f29VM = NetworkF29ViewModel(rpcClient: client, toastManager: toast)
        let f210VM = NetworkF210ViewModel(rpcClient: client, toastManager: toast)
        let f211VM = NetworkF211ViewModel(rpcClient: client, toastManager: toast, timing: Self.fastF211Timing)
        defer { f211VM.stopAllPolling() }

        // 1. Custom VLAN Subnet
        await f29VM.loadVLANData(systemInfo: info)
        let recommendedIP = await f29VM.fetchRecommendedIP()
        XCTAssertEqual(recommendedIP, "192.168.11.1")
        let vlanAdded = await f29VM.addCustomSubnet(NetworkAddCustomSubnetParams(
            name: "lab",
            ip: "192.168.11.1",
            gateway: "",
            netmask: "255.255.255.0",
            vlanID: 11,
            wanAccessMode: 0,
            dhcpEnable: true,
            leasetime: "12h",
            isolate: false,
            dns: [],
            lpr: [],
            transferEnable: 0,
            dhcpStartIP: "192.168.11.100",
            dhcpEndIP: "192.168.11.249",
            bindPorts: []
        ))
        XCTAssertTrue(vlanAdded)
        XCTAssertTrue(f29VM.subnets.contains { $0.name == "lab" && $0.ip == "192.168.11.1" })

        // 2. Cloudflare DoH DNS
        await f29VM.loadDNSData(systemInfo: info)
        let dnsSaved = await f29VM.saveDNSManualConfig(NetworkDNSSetManualParams(
            manualEnable: true,
            overrideVPN: true,
            manualLocalDNS: false,
            manualType: .secure,
            manualList: [],
            provider: "cloudflare",
            proto: "doh",
            controldType: 1,
            controldID: "",
            freeControlDID: "",
            nextdnsID: "",
            dnsServer: "https://cloudflare-dns.com/dns-query",
            secureManualList: []
        ))
        XCTAssertTrue(dnsSaved)
        XCTAssertEqual(f29VM.dnsConfig.provider, "cloudflare")
        XCTAssertEqual(f29VM.dnsConfig.proto, "doh")

        // 3. Port Forward
        await f210VM.loadFirewallData(systemInfo: info)
        let pfAdded = await f210VM.addPortForward(NetworkFirewallAddPortForwardParams(
            name: "WebHTTP",
            proto: "tcp",
            dest: "lan",
            destIP: "192.168.8.100",
            destPort: "8080",
            src: "wan",
            srcDport: "8080",
            enabled: true
        ))
        XCTAssertTrue(pfAdded)
        XCTAssertTrue(f210VM.portForwardList.contains { $0.name == "WebHTTP" })

        // 4. Firewall ACL (direct array)
        await f210VM.loadACLData(systemInfo: info)
        let aclAdded = await f210VM.addACLRule(NetworkACLAddRuleParams(
            name: "LabDropMain",
            family: "ipv4",
            proto: "",
            src: "lan",
            srcIP: ["192.168.11.0/24"],
            srcPort: "",
            dest: "lan",
            destIP: ["192.168.8.0/24"],
            destPort: "",
            target: "DROP",
            enabled: true
        ))
        XCTAssertTrue(aclAdded)
        XCTAssertTrue(f210VM.aclRuleList.contains { $0.name == "LabDropMain" })

        // 5. SQM CAKE
        await f211VM.loadSQMData(systemInfo: info)
        let sqmSaved = await f211VM.saveSQMConfig(NetworkSQMSetConfigParams(
            enable: true,
            qdisc: "cake",
            autorate: true,
            reflectors: "223.5.5.5,223.6.6.6",
            upload: .integer(100),
            download: .integer(500),
            pingInterval: 0.3,
            noPingers: 2,
            activeThr: 2000,
            dlDelayThr: 30,
            ulDelayThr: 30
        ))
        XCTAssertTrue(sqmSaved)
        XCTAssertTrue(f211VM.sqmConfig.enable)
        XCTAssertEqual(f211VM.sqmConfig.qdisc, "cake")
    }

    // MARK: - WF-16: System Overview, Local Firmware Check, Switch & Logs Export

    func test_WF_16_systemOverviewLocalFirmwareCheckPhysicalSwitchAndLogsExport() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let info = try decodeDefaultSystemInfo()
        let sysVM = SystemAdminViewModel(rpcClient: client, toastManager: ToastManager(), timing: Self.fastSysAdminTiming)

        await sysVM.loadOverviewControls(systemInfo: info)
        let fanOK = await sysVM.saveFanConfig(temperature: 70)
        let ledOK = await sysVM.setLEDEnabled(false)
        let usbOK = await sysVM.saveUSBProtocol("usb3.0")
        XCTAssertTrue(fanOK)
        XCTAssertTrue(ledOK)
        XCTAssertTrue(usbOK)

        // Local firmware valid (status 0) and fatal (status 4)
        harness.setLocalFirmwareCheckStatus(0)
        let fwOK = await sysVM.uploadAndCheckLocalFirmwareData(
            filename: "mt3600be.img",
            data: Data("GOOD-FIRMWARE".utf8)
        )
        XCTAssertTrue(fwOK)
        XCTAssertEqual(sysVM.localCheckResult?.checkStatus, .pass)
        XCTAssertTrue(sysVM.localCheckResult?.checkStatus.allowsInstall == true)

        harness.setLocalFirmwareCheckStatus(4)
        let fwLarge = await sysVM.uploadAndCheckLocalFirmwareData(
            filename: "too-big.img",
            data: Data("OVERSIZED".utf8)
        )
        XCTAssertTrue(fwLarge)
        XCTAssertEqual(sysVM.localCheckResult?.checkStatus, .firmwareLarge)
        XCTAssertFalse(sysVM.localCheckResult?.checkStatus.allowsInstall ?? true)

        // Physical switch gpio-465
        harness.setSwitchButtonSyncStatus(0)
        await sysVM.loadSwitchButton(systemInfo: info, systemMode: 0)
        let immediate = await sysVM.applySwitchButton(funcName: "led", subFunc: nil)
        XCTAssertFalse(immediate)
        XCTAssertNotNil(sysVM.pendingSyncConfirmation)
        let confirmed = await sysVM.confirmSwitchButtonSync(sync: true)
        XCTAssertTrue(confirmed)
        XCTAssertEqual(sysVM.switchConfig.funcName, "led")

        // Timed tasks: MLD supported, lcd_sched never triggers timer.*screen
        await sysVM.loadTimedTasks(systemInfo: info)
        XCTAssertEqual(sysVM.wifiBandTimerDrafts.map(\.id), ["2G", "5G", "MLD"])
        XCTAssertFalse(harness.hasRPCCall(module: "timer", method: "get_screen"))
        XCTAssertFalse(harness.hasRPCCall(module: "timer", method: "set_screen"))

        // Logs export
        let tarData = await sysVM.exportLogs(includeDebug: true)
        XCTAssertEqual(tarData, MT3600BEFixtures.logreadExportTarBytes)
    }

    // MARK: - WF-17: Concurrent Session Expiry Coalescing, Password/Timezone & Disconnect

    func test_WF_17_concurrentSessionExpiryCoalescingPasswordTimezoneAndDisconnect() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (client, _) = harness.makeClient()
        let credStore = MockCredentialsStore()
        let toast = ToastManager()
        let appVM = RouterAppViewModel(rpcClient: client, keychain: credStore, toastManager: toast)
        appVM.host = "192.168.8.1"
        appVM.username = "root"
        appVM.password = "goodpassword"

        await appVM.connectAndSave(persistToKeychain: true)
        XCTAssertTrue(appVM.connectionState.isConnected)
        XCTAssertEqual(harness.loginCount, 1)

        // Trigger -32000 across 3 concurrent calls -> single coalesced re-login
        harness.invalidateCurrentSID = true
        async let statusTask: SystemStatusResponse = client.call(module: "system", method: "get_status")
        async let clientsTask: ClientsListResponse = client.call(module: "clients", method: "get_list")
        async let vpnTask: VPNDashboardTunnelListResponse = client.call(module: "vpn-client", method: "get_tunnel")
        let (status, clients, tunnels) = try await (statusTask, clientsTask, vpnTask)
        XCTAssertEqual(status.system?.mode, 0)
        XCTAssertEqual(clients.clients.count, 2)
        XCTAssertEqual(tunnels.maxTunnels, 5)
        XCTAssertEqual(harness.loginCount, 2)

        // Update timezone + change admin password (callVoid tolerates result: null)
        let sysVM = SystemAdminViewModel(rpcClient: client, toastManager: toast, timing: Self.fastSysAdminTiming)
        await sysVM.loadTimezone()
        let tzSaved = await sysVM.saveTimezone(zonename: "Asia/Shanghai", timezone: "CST-8")
        XCTAssertTrue(tzSaved)
        XCTAssertEqual(sysVM.timezoneConfig?.zonename, "Asia/Shanghai")

        let pwdChanged = await sysVM.changeAdminPassword(
            username: "root",
            oldPassword: "goodpassword",
            newPassword: "NewStrongPass123!",
            confirmPassword: "NewStrongPass123!",
            appViewModel: appVM
        )
        XCTAssertTrue(pwdChanged)
        XCTAssertEqual(appVM.connectionState, .disconnected)
        let sidAfterPwd = await client.currentSID
        XCTAssertNil(sidAfterPwd)

        // Reconnect with new password, then verify disconnect() clears sid/overview so next call re-logins
        appVM.password = "NewStrongPass123!"
        await appVM.connectAndSave(persistToKeychain: true)
        XCTAssertTrue(appVM.connectionState.isConnected)
        let countBeforeDisconnect = harness.loginCount

        await appVM.disconnect()
        await client.disconnect()
        XCTAssertEqual(appVM.connectionState, .disconnected)
        XCTAssertNil(appVM.overview)
        let sidAfterDisconnect = await client.currentSID
        XCTAssertNil(sidAfterDisconnect)

        let infoAfterReconnect = try await client.getSystemInfo()
        XCTAssertEqual(infoAfterReconnect.model, "mt3600be")
        XCTAssertEqual(harness.loginCount, countBeforeDisconnect + 1)
    }
}
