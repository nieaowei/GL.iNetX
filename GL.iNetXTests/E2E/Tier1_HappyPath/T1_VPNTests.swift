import Foundation
import XCTest
@testable import GL_iNetX

@MainActor
final class T1_VPNTests: XCTestCase {
    private static let validPrivateKey = "cGFzc3dvcmRwYXNzd29yZHBhc3N3b3JkcGFzc3dvcmQ="
    private static let validPublicKey = "cHVibGlja2V5cHVibGlja2V5cHVibGlja2V5cHVibGk="

    private func makeFastVPNViewModel(client: RPCClient, toast: ToastManager) -> VPNViewModel {
        VPNViewModel(
            rpcClient: client,
            toastManager: toast,
            timing: VPNViewModel.TimingConfiguration(dashboardPollInterval: .milliseconds(10))
        )
    }

    private func makeFastVPNServerViewModel(client: RPCClient, toast: ToastManager) -> VPNServerViewModel {
        VPNServerViewModel(
            rpcClient: client,
            toastManager: toast,
            timing: VPNServerViewModel.TimingConfiguration(
                serverPollInterval: .milliseconds(10),
                torPollInterval: .milliseconds(10)
            )
        )
    }

    // MARK: - Feature #17: VPN Dashboard & Policy Routing (T1-17-A..E)

    func test_T1_17_A_vpnDashboardLoadTunnelsAndMethods() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastVPNViewModel(client: client, toast: toast)

        await vm.loadDashboardData()

        XCTAssertTrue(vm.hasLoadedDashboard)
        XCTAssertNil(vm.dashboardErrorMessage)
        XCTAssertEqual(vm.tunnelResponse.maxTunnels, 5)
        XCTAssertEqual(vm.tunnelResponse.defaultTunnels.count, 1)
        XCTAssertEqual(vm.connectionMethods.connectionMethods, ["lan", "wan", "guest", "iot"])
        XCTAssertTrue(vm.allConfigs.wireguard.isEmpty)
        XCTAssertTrue(vm.allConfigs.openvpn.isEmpty)
        XCTAssertEqual(vm.availableClients.count, 2)
    }

    func test_T1_17_B_vpnDashboardAddPolicyTunnel() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastVPNViewModel(client: client, toast: toast)

        await vm.loadWGClientData()
        let peerSaved = await vm.saveWGPeer(
            groupID: 10009,
            peerID: nil,
            name: "PolicyWG",
            addressV4: "10.0.0.2/32",
            addressV6: "",
            privateKey: Self.validPrivateKey,
            listenPort: 51820,
            dns: "1.1.1.1",
            mtu: 1420,
            allowedIPs: "0.0.0.0/0",
            endPoint: "198.51.100.1:51820",
            persistentKeepalive: 25,
            publicKey: Self.validPublicKey,
            presharedKeyEnable: false,
            presharedKey: "",
            amnezia: "",
            includeAmnezia: false
        )
        XCTAssertTrue(peerSaved)

        await vm.loadDashboardData()
        let peerID = try XCTUnwrap(vm.allConfigs.wireguard.first?.entries.first?.entryID)

        let added = await vm.addTunnel(
            name: "MacPolicy",
            from: VPNDashboardPolicyFrom(type: "mac", macList: ["C2:29:68:50:6D:14"]),
            to: VPNDashboardPolicyTo(type: "domain", manual: true, domainList: "example.com"),
            via: VPNDashboardPolicyVia(
                type: "wireguard",
                configs: [VPNDashboardPolicyViaConfigRef(groupID: 10009, idList: [peerID])]
            ),
            enabled: true
        )
        XCTAssertTrue(added)
        XCTAssertEqual(vm.tunnelResponse.tunnels.count, 1)

        let created = try XCTUnwrap(vm.tunnelResponse.tunnels.first)
        XCTAssertEqual(created.name, "MacPolicy")
        XCTAssertEqual(created.from.macList, ["C2:29:68:50:6D:14"])
        XCTAssertEqual(created.to.domainList, "example.com")

        let optsSaved = await vm.saveTunnelOptions(
            tunnelID: created.tunnelID,
            mtu: 1420,
            localAccess: false,
            masq: true,
            servicePolicy: false,
            killswitch: true
        )
        XCTAssertTrue(optsSaved)
        XCTAssertEqual(vm.tunnelResponse.tunnels.first?.killswitch, true)
    }

    func test_T1_17_C_vpnDashboardReorderAndKillswitch() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastVPNViewModel(client: client, toast: toast)

        await vm.loadDashboardData()
        let ok1 = await vm.addTunnel(
            name: "First",
            from: VPNDashboardPolicyFrom(type: "default"),
            to: VPNDashboardPolicyTo(type: "default"),
            via: VPNDashboardPolicyVia(type: "novpn")
        )
        let ok2 = await vm.addTunnel(
            name: "Second",
            from: VPNDashboardPolicyFrom(type: "default"),
            to: VPNDashboardPolicyTo(type: "default"),
            via: VPNDashboardPolicyVia(type: "novpn")
        )
        XCTAssertTrue(ok1)
        XCTAssertTrue(ok2)
        XCTAssertEqual(vm.tunnelResponse.tunnels.map(\.name), ["First", "Second"])

        let first = try XCTUnwrap(vm.tunnelResponse.tunnels.first)
        let second = try XCTUnwrap(vm.tunnelResponse.tunnels.last)

        let reordered = await vm.reorderTunnels([second, first])
        XCTAssertTrue(reordered)
        XCTAssertTrue(harness.hasRPCCall(module: "vpn-client", method: "order_tunnel"))
        let orderCall = try XCTUnwrap(harness.rpcCalls(for: "vpn-client.order_tunnel").last)
        let sentIDs = orderCall.paramsDictionary()["id_list"] as? [String]
        XCTAssertEqual(sentIDs, [second.cfgID, first.cfgID].compactMap { $0 })

        let optsSaved = await vm.saveTunnelOptions(
            tunnelID: first.tunnelID,
            mtu: 1400,
            localAccess: true,
            masq: true,
            servicePolicy: false,
            killswitch: false
        )
        XCTAssertTrue(optsSaved)
        let optsCall = try XCTUnwrap(harness.rpcCalls(for: "vpn-client.set_options").last)
        XCTAssertEqual(optsCall.paramsDictionary()["killswitch"] as? Bool, false)
        XCTAssertEqual(optsCall.paramsDictionary()["mtu"] as? Int, 1400)
    }

    func test_T1_17_D_vpnDashboardCheckDomainOnline() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastVPNViewModel(client: client, toast: toast)

        await vm.checkDomainOnline(url: "https://example.com/list.txt")

        XCTAssertEqual(vm.domainCheckResult?.success, 10)
        XCTAssertEqual(vm.domainCheckResult?.failed, 0)
        XCTAssertEqual(vm.domainCheckResult?.invalidLines, [])
        XCTAssertTrue(harness.hasRPCCall(module: "vpn-client", method: "check_domain_online"))
    }

    func test_T1_17_E_vpnDashboardDefaultTunnelAndStop() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastVPNViewModel(client: client, toast: toast)

        await vm.loadDashboardData()
        let added = await vm.addTunnel(
            name: "TempTunnel",
            from: VPNDashboardPolicyFrom(type: "default"),
            to: VPNDashboardPolicyTo(type: "default"),
            via: VPNDashboardPolicyVia(type: "novpn"),
            enabled: true
        )
        XCTAssertTrue(added)

        let defaultOK = await vm.setDefaultTunnelFallback(enabled: true)
        XCTAssertTrue(defaultOK)
        XCTAssertTrue(vm.defaultTunnelFallbackEnabled)

        let stopped = await vm.stopTunnel(tunnelID: nil)
        XCTAssertTrue(stopped)
        XCTAssertFalse(vm.tunnelResponse.globalEnabled)

        let tunnel = try XCTUnwrap(vm.tunnelResponse.tunnels.first)
        let removed = await vm.removeTunnel(tunnel)
        XCTAssertTrue(removed)
        XCTAssertTrue(vm.tunnelResponse.tunnels.isEmpty)
    }

    // MARK: - Feature #18: WireGuard & OpenVPN Clients (T1-18-A..E)

    func test_T1_18_A_wgClientLoadGroupsAndGenKey() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastVPNViewModel(client: client, toast: toast)

        await vm.loadWGClientData()
        XCTAssertTrue(vm.hasLoadedWGClient)
        XCTAssertEqual(vm.wgGroups.first?.groupID, 10009)
        XCTAssertEqual(vm.wgMaxClient, 10)

        let keys = await vm.generateWGKeypair()
        let pair = try XCTUnwrap(keys)
        XCTAssertTrue(VPNValidation.isValidBase64Key(pair.privateKey))
        XCTAssertTrue(VPNValidation.isValidBase64Key(pair.publicKey))
        XCTAssertTrue(harness.hasRPCCall(module: "wg_client", method: "gen_key"))
    }

    func test_T1_18_B_wgClientAddGroupAndManualPeer() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastVPNViewModel(client: client, toast: toast)

        await vm.loadWGClientData()
        let groupOK = await vm.addWGGroup(name: "Home")
        XCTAssertTrue(groupOK)
        let homeGroup = try XCTUnwrap(vm.wgGroups.first(where: { $0.groupName == "Home" }))

        let saved = await vm.saveWGPeer(
            groupID: homeGroup.groupID,
            peerID: nil,
            name: "HomeWG",
            addressV4: "10.0.0.2/32",
            addressV6: "",
            privateKey: Self.validPrivateKey,
            listenPort: 51820,
            dns: "1.1.1.1",
            mtu: 1420,
            allowedIPs: "0.0.0.0/0, ::/0",
            endPoint: "198.51.100.1:51820",
            persistentKeepalive: 25,
            publicKey: Self.validPublicKey,
            presharedKeyEnable: true,
            presharedKey: Self.validPrivateKey,
            amnezia: "",
            includeAmnezia: false
        )
        XCTAssertTrue(saved)
        await vm.loadWGConfigs(forGroupID: homeGroup.groupID)
        XCTAssertTrue(vm.wgConfigList.peers.contains(where: { $0.name == "HomeWG" }))

        let addCall = try XCTUnwrap(harness.rpcCalls(for: "wg-client.add_config").last)
        XCTAssertEqual(addCall.paramsDictionary()["preshared_key"] as? String, Self.validPrivateKey)
    }

    func test_T1_18_C_wgClientUploadConfCheckAndConfirm() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastVPNViewModel(client: client, toast: toast)

        await vm.loadWGClientData()
        let confData = Data("""
        [Interface]
        PrivateKey = \(Self.validPrivateKey)
        Address = 10.0.0.2/32

        [Peer]
        PublicKey = \(Self.validPublicKey)
        Endpoint = 198.51.100.1:51820
        AllowedIPs = 0.0.0.0/0
        """.utf8)

        let check = await vm.uploadWGConfigFile(filename: "wg0.conf", data: confData, groupID: 10009)
        XCTAssertEqual(check?.passed, ["wg0.conf"])
        XCTAssertEqual(harness.uploadedFiles["/tmp/wg_upload/wg0.conf"], confData)
        XCTAssertTrue(harness.hasRPCCall(module: "wg-client", method: "check_config"))
        XCTAssertTrue(harness.hasRPCCall(module: "wg-client", method: "confirm_config"))
        XCTAssertTrue(vm.wgConfigList.peers.contains(where: { $0.name == "wg0.conf" }))
    }

    func test_T1_18_D_ovpnClientUploadOvpnCheckAndConfirm() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastVPNViewModel(client: client, toast: toast)

        await vm.loadOVPNClientData()
        let ovpnData = Data("client\ndev tun\nproto udp\nremote 198.51.100.2 1194\n".utf8)

        let check = await vm.uploadOVPNConfigFile(filename: "c.ovpn", data: ovpnData, groupID: 42443)
        XCTAssertEqual(check?.passed, ["client.ovpn"])
        XCTAssertEqual(check?.needinfo, [])
        XCTAssertEqual(check?.needauth, [])
        XCTAssertEqual(harness.uploadedFiles["/tmp/ovpn_upload/c.ovpn"], ovpnData)
        XCTAssertTrue(harness.hasRPCCall(module: "ovpn-client", method: "check_config"))
        XCTAssertTrue(harness.hasRPCCall(module: "ovpn-client", method: "confirm_config"))
        XCTAssertTrue(vm.ovpnConfigList.clients.contains(where: { $0.name == "c.ovpn" }))
    }

    func test_T1_18_E_ovpnClientRenameAndClearGroup() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastVPNViewModel(client: client, toast: toast)

        await vm.loadOVPNClientData()
        let groupCreated = await vm.addOVPNGroup(name: "TravelOVPN")
        XCTAssertTrue(groupCreated)
        let group = try XCTUnwrap(vm.ovpnGroups.first(where: { $0.groupName == "TravelOVPN" }))

        _ = await vm.uploadOVPNConfigFile(
            filename: "office.ovpn",
            data: Data("client\ndev tun\n".utf8),
            groupID: group.groupID
        )
        await vm.loadOVPNConfigs(forGroupID: group.groupID)
        let cfg = try XCTUnwrap(vm.ovpnConfigList.clients.first)

        let renamed = await vm.renameOVPNConfig(
            groupID: group.groupID,
            clientID: cfg.clientID,
            newName: "OfficePrimary",
            currentName: cfg.name
        )
        XCTAssertTrue(renamed)
        XCTAssertTrue(harness.hasRPCCall(module: "ovpn_client", method: "set_config_name"))
        await vm.loadOVPNConfigs(forGroupID: group.groupID)
        XCTAssertEqual(vm.ovpnConfigList.clients.first?.name, "OfficePrimary")

        let cleared = await vm.deleteOVPNConfigs(groupID: group.groupID, clientID: nil, clearAll: true)
        XCTAssertTrue(cleared)
        XCTAssertTrue(harness.hasRPCCall(module: "ovpn-client", method: "clear_config_list"))
        XCTAssertTrue(vm.ovpnConfigList.clients.isEmpty)

        let removed = await vm.removeOVPNGroup(groupID: group.groupID)
        XCTAssertTrue(removed)
        XCTAssertFalse(vm.ovpnGroups.contains(where: { $0.groupID == group.groupID }))
    }

    // MARK: - Feature #19: WireGuard Server (T1-19-A..E)

    func test_T1_19_A_wgServerLoadConfigStatusSettingsRoutes() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastVPNServerViewModel(client: client, toast: toast)

        await vm.loadWGServerData()

        XCTAssertTrue(vm.hasLoadedWGServer)
        XCTAssertNil(vm.wgServerErrorMessage)
        XCTAssertEqual(vm.wgConfig.port, 51820)
        XCTAssertEqual(vm.wgConfig.addressV4, "10.1.0.1/24")
        XCTAssertTrue(vm.wgConfig.addressV6.hasPrefix("fd00:"))
        XCTAssertEqual(vm.wgSetting.mtu, 1420)
        XCTAssertTrue(vm.wgSetting.masq)
        XCTAssertTrue(vm.wgPeers.isEmpty)
        XCTAssertTrue(vm.wgRoutes.ipv4RouteRules.isEmpty)
        XCTAssertEqual(vm.availableAddresses.pubIP, ["203.0.113.10"])
    }

    func test_T1_19_B_wgServerGenerateKeyAndSaveConfig() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastVPNServerViewModel(client: client, toast: toast)

        await vm.loadWGServerData()
        let genOK = await vm.generateWGServerKey()
        XCTAssertTrue(genOK)
        XCTAssertTrue(vm.wgConfig.initialization)
        XCTAssertTrue(VPNValidation.isValidBase64Key(vm.wgConfig.privateKey))

        let cfgOK = await vm.saveWGServerConfig(
            addressV4: "10.2.0.1/24",
            addressV6: "",
            port: 51821,
            privateKey: vm.wgConfig.privateKey,
            obfuscationEnabled: false,
            amnezia: "",
            supportsObfuscation: false
        )
        XCTAssertTrue(cfgOK)
        XCTAssertEqual(vm.wgConfig.port, 51821)
        XCTAssertEqual(vm.wgConfig.addressV4, "10.2.0.1/24")

        let settingOK = await vm.saveWGServerSetting(
            mtu: 1400,
            localAccess: true,
            masq: true,
            clientToClient: true
        )
        XCTAssertTrue(settingOK)
        XCTAssertEqual(vm.wgSetting.mtu, 1400)
        XCTAssertTrue(vm.wgSetting.localAccess)
        XCTAssertTrue(vm.wgSetting.clientToClient)
    }

    func test_T1_19_C_wgServerAddAndGeneratePeerExport() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastVPNServerViewModel(client: client, toast: toast)

        await vm.loadWGServerData()
        let added = await vm.addOrUpdateWGServerPeer(
            peerID: nil,
            name: "MacBook",
            allowedIPs: "0.0.0.0/0,::/0",
            dns: "10.1.0.1",
            presharedKeyEnable: false,
            presharedKey: "",
            persistentKeepalive: 25,
            mtu: 1420
        )
        XCTAssertTrue(added)
        XCTAssertEqual(vm.wgPeers.count, 1)
        XCTAssertEqual(vm.wgPeers.first?.name, "MacBook")

        let addCall = try XCTUnwrap(harness.rpcCalls(for: "wg-server.add_peer").last)
        XCTAssertEqual(addCall.paramsDictionary()["presharedkey_enable"] as? Bool, false)

        let generated = try XCTUnwrap(vm.wgGeneratedPeerConfig)
        XCTAssertTrue(VPNValidation.isValidBase64Key(generated.privateKey))
        XCTAssertTrue(VPNValidation.isValidBase64Key(generated.publicKey))
        XCTAssertEqual(generated.endPoint, "203.0.113.10")
        XCTAssertEqual(generated.allowedIPs, "0.0.0.0/0,::/0")
        let confText = generated.renderedConf()
        XCTAssertTrue(confText.contains("[Interface]"))
        XCTAssertTrue(confText.contains("[Peer]"))
    }

    func test_T1_19_D_wgServerStartAndStop() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastVPNServerViewModel(client: client, toast: toast)

        await vm.loadWGServerData()
        XCTAssertEqual(vm.wgStatus.server.status, 0)

        let started = await vm.startWGServer()
        XCTAssertTrue(started)
        XCTAssertEqual(vm.wgStatus.server.status, 1)

        let stopped = await vm.stopWGServer()
        XCTAssertTrue(stopped)
        XCTAssertEqual(vm.wgStatus.server.status, 0)
    }

    func test_T1_19_E_wgServerAddAndRemoveRouteRule() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastVPNServerViewModel(client: client, toast: toast)

        await vm.loadWGServerData()
        let routeSaved = await vm.saveWGServerRoute(
            VPNServerSaveRouteParams(
                ruleID: nil,
                dest: "192.168.10.0/24",
                gateway: "10.1.0.2",
                metric: 0,
                mtu: 1420,
                scope: "global",
                routeFlag: 4
            )
        )
        XCTAssertTrue(routeSaved)
        XCTAssertEqual(vm.wgRoutes.ipv4RouteRules.count, 1)
        let rule = try XCTUnwrap(vm.wgRoutes.ipv4RouteRules.first)
        XCTAssertEqual(rule.dest, "192.168.10.0/24")

        let routeRemoved = await vm.removeWGServerRoute(ruleID: rule.ruleID, routeFlag: rule.routeFlag)
        XCTAssertTrue(routeRemoved)
        XCTAssertTrue(vm.wgRoutes.ipv4RouteRules.isEmpty)
    }

    // MARK: - Feature #20: OpenVPN Server (T1-20-A..E)

    func test_T1_20_A_ovpnServerLoadConfigStatusAndUsers() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastVPNServerViewModel(client: client, toast: toast)

        await vm.loadOVPNServerData()

        XCTAssertTrue(vm.hasLoadedOVPNServer)
        XCTAssertNil(vm.ovpnServerErrorMessage)
        XCTAssertEqual(vm.ovpnConfig.mode, "tun")
        XCTAssertEqual(vm.ovpnConfig.proto, "udp")
        XCTAssertEqual(vm.ovpnConfig.port, 1194)
        XCTAssertEqual(vm.ovpnConfig.cipher, "AES-256-GCM")
        XCTAssertTrue(vm.ovpnConfig.dh.contains("BEGIN DH PARAMETERS"))
        XCTAssertEqual(vm.ovpnStatus.status, 0)
        XCTAssertTrue(vm.ovpnUsers.isEmpty)
    }

    func test_T1_20_B_ovpnServerGenerateCertAndSaveConfig() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastVPNServerViewModel(client: client, toast: toast)

        await vm.loadOVPNServerData()
        let certGenerated = await vm.generateOVPNServerCertificate()
        XCTAssertTrue(certGenerated)
        XCTAssertTrue(vm.ovpnConfig.initialization)
        XCTAssertFalse(vm.ovpnConfig.ca.isEmpty)

        let saved = await vm.saveOVPNServerConfig(
            mode: "tun",
            proto: "tcp",
            port: 1195,
            subnetV4CIDR: "10.8.0.0/24",
            subnetV6: "",
            tapAddress: "",
            tapMask: "255.255.255.0",
            tapStart: "",
            tapEnd: "",
            clientAuth: 1,
            auth: "SHA256",
            cipher: "AES-256-GCM",
            lzo: false,
            hmac: false,
            ta: "",
            ca: vm.ovpnConfig.ca,
            cert: vm.ovpnConfig.cert,
            key: vm.ovpnConfig.key,
            dh: vm.ovpnConfig.dh,
            clientToClient: true,
            verb: "3"
        )
        XCTAssertTrue(saved)
        XCTAssertEqual(vm.ovpnConfig.port, 1195)
        XCTAssertEqual(vm.ovpnConfig.proto, "tcp")
        XCTAssertTrue(vm.ovpnConfig.clientToClient)
    }

    func test_T1_20_C_ovpnServerAddAndRemoveUser() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastVPNServerViewModel(client: client, toast: toast)

        await vm.loadOVPNServerData()
        let added = await vm.addOVPNServerUser(username: "u1", password: "p1")
        XCTAssertTrue(added)
        XCTAssertEqual(vm.ovpnUsers, [OVPNServerUserItem(username: "u1", password: "p1")])

        let user = try XCTUnwrap(vm.ovpnUsers.first)
        let removed = await vm.removeOVPNServerUser(user: user)
        XCTAssertTrue(removed)
        XCTAssertTrue(vm.ovpnUsers.isEmpty)
    }

    func test_T1_20_D_ovpnServerExportAndDownloadOvpn() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastVPNServerViewModel(client: client, toast: toast)

        let data = await vm.exportAndDownloadOVPNConfig(addresses: ["203.0.113.10"])

        XCTAssertEqual(data, MT3600BEFixtures.ovpnServerClientOVPNData)
        XCTAssertEqual(vm.exportedOVPNData, MT3600BEFixtures.ovpnServerClientOVPNData)
        XCTAssertTrue(harness.hasRPCCall(module: "ovpn-server", method: "export_config"))
        XCTAssertTrue(harness.recordedHTTPRequests.contains(where: { $0.path == "/download" }))
    }

    func test_T1_20_E_ovpnServerStartAndStop() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastVPNServerViewModel(client: client, toast: toast)

        await vm.loadOVPNServerData()
        XCTAssertEqual(vm.ovpnStatus.status, 0)

        let started = await vm.startOVPNServer()
        XCTAssertTrue(started)
        XCTAssertEqual(vm.ovpnStatus.status, 1)

        let stopped = await vm.stopOVPNServer()
        XCTAssertTrue(stopped)
        XCTAssertEqual(vm.ovpnStatus.status, 0)
    }

    // MARK: - Feature #21: Tor (T1-21-A..E)

    func test_T1_21_A_torStoppedEmptyArrayStatus() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastVPNServerViewModel(client: client, toast: toast)

        await vm.loadTorData()

        XCTAssertTrue(vm.hasLoadedTor)
        XCTAssertNil(vm.torErrorMessage)
        XCTAssertFalse(vm.torConfig.enable)
        XCTAssertNil(vm.torStatus)
    }

    func test_T1_21_B_torEnableWithExitCountries() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastVPNServerViewModel(client: client, toast: toast)

        await vm.loadTorData()
        let saved = await vm.saveTorConfig(enable: true, manual: true, countries: ["US", "DE"])

        XCTAssertTrue(saved)
        XCTAssertTrue(vm.torConfig.enable)
        XCTAssertTrue(vm.torConfig.manual)
        XCTAssertEqual(vm.torConfig.countries, ["US", "DE"])
    }

    func test_T1_21_C_torConnectingToConnectedStatus() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastVPNServerViewModel(client: client, toast: toast)

        // Note: TorView.swift maps status 2 -> "正在引导连接..." and status 1 -> "已连接".
        harness.setTorStatusCode(2)
        await vm.loadTorData()
        XCTAssertEqual(vm.torStatus?.status, 2)

        harness.setTorStatusCode(1)
        await vm.loadTorData(isBackgroundRefresh: true)
        XCTAssertEqual(vm.torStatus?.status, 1)
    }

    func test_T1_21_D_torVisibleOnCNCountryCode() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let mockCreds = MockCredentialsStore()
        let appVM = RouterAppViewModel(rpcClient: client, keychain: mockCreds, toastManager: toast)
        appVM.host = "192.168.8.1"
        appVM.useHTTPS = false
        appVM.username = "root"
        appVM.password = "goodpassword"

        await appVM.connectAndSave(persistToKeychain: false)

        XCTAssertEqual(appVM.systemInfo?.countryCode, "CN")
        XCTAssertEqual(appVM.systemInfo?.supportsTor, true)
        XCTAssertTrue(appVM.visibleDestinations(for: .vpn).contains(.tor))
    }

    func test_T1_21_E_torDisable() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastVPNServerViewModel(client: client, toast: toast)

        await vm.loadTorData()
        let enabledOK = await vm.saveTorConfig(enable: true, manual: false, countries: [])
        XCTAssertTrue(enabledOK)
        XCTAssertNotNil(vm.torStatus)

        let disabledOK = await vm.saveTorConfig(enable: false, manual: false, countries: [])
        XCTAssertTrue(disabledOK)
        XCTAssertFalse(vm.torConfig.enable)
        XCTAssertNil(vm.torStatus)
    }
}
