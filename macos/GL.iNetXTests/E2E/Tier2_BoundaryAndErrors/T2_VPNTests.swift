import Foundation
import XCTest
@testable import GL_iNetX

@MainActor
final class T2_VPNTests: XCTestCase {
    private static let fastVPNTiming = VPNViewModel.TimingConfiguration(
        dashboardPollInterval: .seconds(60)
    )

    private static let fastServerTiming = VPNServerViewModel.TimingConfiguration(
        serverPollInterval: .seconds(60),
        torPollInterval: .seconds(60)
    )

    private static let validPrivateKey = "cGFzc3dvcmRwYXNzd29yZHBhc3N3b3JkcGFzc3dvcmQ="
    private static let validPublicKey = "cHVibGlja2V5cHVibGlja2V5cHVibGlja2V5cHVibGk="

    // MARK: - Feature #17: VPN Dashboard & Policy Routing

    func test_T2_17_A_vpnDashboardMax5TunnelsReached() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = VPNViewModel(rpcClient: client, toastManager: toast, timing: Self.fastVPNTiming)
        defer { vm.stopDashboardPolling() }

        let fiveTunnelsJSON = """
        {
          "max_tunnels": 5,
          "global_enabled": true,
          "tunnels": [
            {"id": "cfg1", "tunnel_id": 1, "name": "T1", "enabled": true, "killswitch": false, "from": {"type": "default"}, "to": {"type": "default"}, "via": {"type": "novpn"}},
            {"id": "cfg2", "tunnel_id": 2, "name": "T2", "enabled": true, "killswitch": false, "from": {"type": "default"}, "to": {"type": "default"}, "via": {"type": "novpn"}},
            {"id": "cfg3", "tunnel_id": 3, "name": "T3", "enabled": true, "killswitch": false, "from": {"type": "default"}, "to": {"type": "default"}, "via": {"type": "novpn"}},
            {"id": "cfg4", "tunnel_id": 4, "name": "T4", "enabled": true, "killswitch": false, "from": {"type": "default"}, "to": {"type": "default"}, "via": {"type": "novpn"}},
            {"id": "cfg5", "tunnel_id": 5, "name": "T5", "enabled": true, "killswitch": false, "from": {"type": "default"}, "to": {"type": "default"}, "via": {"type": "novpn"}}
          ],
          "default_tunnels": []
        }
        """
        harness.injectRawJSON(for: "vpn-client.get_tunnel", data: MT3600BEFixtures.data(fiveTunnelsJSON))
        await vm.loadDashboardData()

        XCTAssertTrue(vm.hasLoadedDashboard)
        XCTAssertEqual(vm.tunnelResponse.tunnels.count, 5)
        XCTAssertFalse(vm.canAddTunnel)

        let blockedByGuard = await vm.addTunnel(
            name: "T6",
            from: VPNDashboardPolicyFrom(type: "default"),
            to: VPNDashboardPolicyTo(type: "default"),
            via: VPNDashboardPolicyVia(type: "novpn")
        )
        XCTAssertFalse(blockedByGuard)
        XCTAssertFalse(harness.hasRPCCall(module: "vpn-client", method: "add_tunnel"))
        XCTAssertEqual(toast.currentToast?.style, .error)

        // Also verify server-side error 20001013 when guard allows attempt
        harness.clearInjections()
        toast.dismiss()
        await vm.loadDashboardData()
        XCTAssertTrue(vm.canAddTunnel)

        harness.injectAPIError(for: "vpn-client.add_tunnel", errCode: 20001013, errMsg: "Maximum tunnel limit reached")
        let failedServerSide = await vm.addTunnel(
            name: "T1",
            from: VPNDashboardPolicyFrom(type: "default"),
            to: VPNDashboardPolicyTo(type: "default"),
            via: VPNDashboardPolicyVia(type: "novpn")
        )
        XCTAssertFalse(failedServerSide)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(toast.currentToast?.message.contains("20001013") ?? false)
    }

    func test_T2_17_B_vpnDashboardCheckDomainOnlineInvalidLines() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = VPNViewModel(rpcClient: client, toastManager: toast, timing: Self.fastVPNTiming)
        defer { vm.stopDashboardPolling() }

        // Empty URL is rejected client-side before any RPC call
        await vm.checkDomainOnline(url: "   ")
        XCTAssertFalse(harness.hasRPCCall(module: "vpn-client", method: "check_domain_online"))
        XCTAssertEqual(toast.currentToast?.style, .error)

        toast.dismiss()
        harness.injectRawJSON(
            for: "vpn-client.check_domain_online",
            data: MT3600BEFixtures.data(#"{"success":2,"failed":1,"invalid_lines":["bad..url"]}"#)
        )
        await vm.checkDomainOnline(url: "https://example.com/list.txt")

        XCTAssertTrue(harness.hasRPCCall(module: "vpn-client", method: "check_domain_online"))
        XCTAssertEqual(vm.domainCheckResult?.success, 2)
        XCTAssertEqual(vm.domainCheckResult?.failed, 1)
        XCTAssertEqual(vm.domainCheckResult?.invalidLines, ["bad..url"])
        XCTAssertEqual(toast.currentToast?.style, .info)
    }

    func test_T2_17_C_vpnDashboardEmptyDomainOrMACPolicyAndInvalidTunnelName() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = VPNViewModel(rpcClient: client, toastManager: toast, timing: Self.fastVPNTiming)
        defer { vm.stopDashboardPolling() }

        await vm.loadDashboardData()

        // Invalid tunnel names rejected by VPNValidation & VPNViewModel.addTunnel
        XCTAssertNotNil(VPNValidation.validateTunnelName(""))
        XCTAssertNotNil(VPNValidation.validateTunnelName(".leadingdot"))
        XCTAssertNotNil(VPNValidation.validateTunnelName("bad..name"))
        XCTAssertNotNil(VPNValidation.validateTunnelName("bad~name"))
        XCTAssertNotNil(VPNValidation.validateTunnelName(String(repeating: "a", count: 65)))
        XCTAssertNotNil(VPNValidation.validateTunnelName("Existing", existingNames: ["Existing"]))

        let invalidNameAdded = await vm.addTunnel(
            name: ".badname",
            from: VPNDashboardPolicyFrom(type: "mac", macList: []),
            to: VPNDashboardPolicyTo(type: "domain", manual: true, domainList: ""),
            via: VPNDashboardPolicyVia(type: "novpn")
        )
        XCTAssertFalse(invalidNameAdded)
        XCTAssertFalse(harness.hasRPCCall(module: "vpn-client", method: "add_tunnel"))
        XCTAssertEqual(toast.currentToast?.style, .error)

        // Invalid MTU in saveTunnelOptions blocked client-side before RPC
        toast.dismiss()
        let invalidMTU = await vm.saveTunnelOptions(
            tunnelID: 1,
            mtu: 67,
            localAccess: false,
            masq: true,
            servicePolicy: false,
            killswitch: true
        )
        XCTAssertFalse(invalidMTU)
        XCTAssertFalse(harness.hasRPCCall(module: "vpn-client", method: "set_options"))
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    func test_T2_17_D_vpnDashboardCoreErrTips20001231() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = VPNViewModel(rpcClient: client, toastManager: toast, timing: Self.fastVPNTiming)
        defer { vm.stopDashboardPolling() }

        await vm.loadDashboardData()
        harness.injectAPIError(for: "vpn-client.set_tunnel", errCode: 20001231, errMsg: "Core err tips")

        let ok = await vm.updateTunnel(tunnelID: 100, enabled: false)
        XCTAssertFalse(ok)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(toast.currentToast?.message.contains("20001231") ?? false)
    }

    func test_T2_17_E_vpnDashboardEmptyConfigsNoWireGuardOrOpenVPN() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = VPNViewModel(rpcClient: client, toastManager: toast, timing: Self.fastVPNTiming)
        defer { vm.stopDashboardPolling() }

        await vm.loadDashboardData()

        XCTAssertTrue(vm.hasLoadedDashboard)
        XCTAssertNil(vm.dashboardErrorMessage)
        XCTAssertTrue(vm.allConfigs.wireguard.isEmpty)
        XCTAssertTrue(vm.allConfigs.openvpn.isEmpty)
        XCTAssertNil(toast.currentToast)
    }

    // MARK: - Feature #18: WireGuard & OpenVPN Clients

    func test_T2_18_A_wgClientInvalidPrivateKey20001206() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = VPNViewModel(rpcClient: client, toastManager: toast, timing: Self.fastVPNTiming)
        defer { vm.stopDashboardPolling() }

        await vm.loadWGClientData()

        // Client-side Base64 key validation blocks malformed private key
        let rejectedLocally = await vm.saveWGPeer(
            groupID: 10009,
            peerID: nil,
            name: "BadKeyPeer",
            addressV4: "10.0.0.2/32",
            addressV6: "",
            privateKey: "not-a-valid-key",
            listenPort: nil,
            dns: "1.1.1.1",
            mtu: 1420,
            allowedIPs: "0.0.0.0/0",
            endPoint: "203.0.113.10:51820",
            persistentKeepalive: 25,
            publicKey: Self.validPublicKey,
            presharedKeyEnable: false,
            presharedKey: "",
            amnezia: "",
            includeAmnezia: false
        )
        XCTAssertFalse(rejectedLocally)
        XCTAssertFalse(harness.hasRPCCall(module: "wg-client", method: "add_config"))
        XCTAssertEqual(toast.currentToast?.style, .error)

        // Server-side 20001206 error mapped cleanly
        toast.dismiss()
        harness.injectAPIError(for: "wg-client.add_config", errCode: 20001206, errMsg: "Invalid key")
        let failedServer = await vm.saveWGPeer(
            groupID: 10009,
            peerID: nil,
            name: "ServerErrPeer",
            addressV4: "10.0.0.2/32",
            addressV6: "",
            privateKey: Self.validPrivateKey,
            listenPort: nil,
            dns: "1.1.1.1",
            mtu: 1420,
            allowedIPs: "0.0.0.0/0",
            endPoint: "203.0.113.10:51820",
            persistentKeepalive: 25,
            publicKey: Self.validPublicKey,
            presharedKeyEnable: false,
            presharedKey: "",
            amnezia: "",
            includeAmnezia: false
        )
        XCTAssertFalse(failedServer)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(toast.currentToast?.message.contains("20001206") ?? false)
    }

    func test_T2_18_B_wgClientUploadOversizedConfHTTP413() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = VPNViewModel(rpcClient: client, toastManager: toast, timing: Self.fastVPNTiming)
        defer { vm.stopDashboardPolling() }

        harness.injectedUploadHTTPStatus = 413
        let checkResult = await vm.uploadWGConfigFile(
            filename: "oversized.conf",
            data: Data("[Interface]\nPrivateKey = test\n".utf8),
            groupID: 10009
        )

        XCTAssertNil(checkResult)
        XCTAssertFalse(harness.hasRPCCall(module: "wg-client", method: "check_config"))
        XCTAssertFalse(harness.hasRPCCall(module: "wg-client", method: "confirm_config"))
        XCTAssertFalse(vm.isUploadingWGConfig)
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    func test_T2_18_C_ovpnClientNeedAuthAndNeedInfo() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = VPNViewModel(rpcClient: client, toastManager: toast, timing: Self.fastVPNTiming)
        defer { vm.stopDashboardPolling() }

        harness.setOVPNClientCheckNeedAuth(true)
        let checkRes = await vm.uploadOVPNConfigFile(
            filename: "corp.ovpn",
            data: Data("client\ndev tun\nproto udp\nremote vpn.example.com 1194\n".utf8),
            groupID: 42443
        )

        XCTAssertNotNil(checkRes)
        XCTAssertTrue(checkRes?.requiresAuth ?? false)
        XCTAssertTrue(checkRes?.requiresAskpass ?? false)
        XCTAssertEqual(checkRes?.needinfo, ["ca"])
        XCTAssertEqual(checkRes?.needauth, ["user", "pass"])
        XCTAssertNotNil(vm.ovpnPendingUploadCheck)
        XCTAssertFalse(harness.hasRPCCall(module: "ovpn-client", method: "confirm_config"))
    }

    func test_T2_18_D_wgClientDuplicateOrEmptyGroupName() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = VPNViewModel(rpcClient: client, toastManager: toast, timing: Self.fastVPNTiming)
        defer { vm.stopDashboardPolling() }

        await vm.loadWGClientData()
        XCTAssertTrue(vm.wgGroups.contains(where: { $0.groupName == "FromApp" }))

        let emptyOK = await vm.addWGGroup(name: "")
        XCTAssertFalse(emptyOK)
        XCTAssertFalse(harness.hasRPCCall(module: "wg-client", method: "add_group"))
        XCTAssertEqual(toast.currentToast?.style, .error)

        toast.dismiss()
        let duplicateOK = await vm.addWGGroup(name: "FromApp")
        XCTAssertFalse(duplicateOK)
        XCTAssertFalse(harness.hasRPCCall(module: "wg-client", method: "add_group"))
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    func test_T2_18_E_wgClientInvalidEndpointOrCIDRAndAmnezia() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = VPNViewModel(rpcClient: client, toastManager: toast, timing: Self.fastVPNTiming)
        defer { vm.stopDashboardPolling() }

        let emptyEndpointOK = await vm.saveWGPeer(
            groupID: 10009,
            peerID: nil,
            name: "NoEndpointPeer",
            addressV4: "10.0.0.2/32",
            addressV6: "",
            privateKey: Self.validPrivateKey,
            listenPort: nil,
            dns: "",
            mtu: 1420,
            allowedIPs: "0.0.0.0/0",
            endPoint: "   ",
            persistentKeepalive: nil,
            publicKey: Self.validPublicKey,
            presharedKeyEnable: false,
            presharedKey: "",
            amnezia: "",
            includeAmnezia: false
        )
        XCTAssertFalse(emptyEndpointOK)
        XCTAssertFalse(harness.hasRPCCall(module: "wg-client", method: "add_config"))
        XCTAssertEqual(toast.currentToast?.style, .error)

        toast.dismiss()
        let invalidMTUOK = await vm.saveWGPeer(
            groupID: 10009,
            peerID: nil,
            name: "BadMTUPeer",
            addressV4: "10.0.0.2/32",
            addressV6: "",
            privateKey: Self.validPrivateKey,
            listenPort: nil,
            dns: "",
            mtu: 50,
            allowedIPs: "0.0.0.0/0",
            endPoint: "203.0.113.10:51820",
            persistentKeepalive: nil,
            publicKey: Self.validPublicKey,
            presharedKeyEnable: false,
            presharedKey: "",
            amnezia: "",
            includeAmnezia: false
        )
        XCTAssertFalse(invalidMTUOK)
        XCTAssertFalse(harness.hasRPCCall(module: "wg-client", method: "add_config"))

        XCTAssertFalse(VPNValidation.isValidIPv4CIDR("10.0.0.1/33"))
        XCTAssertFalse(VPNValidation.isValidPort(0))
        XCTAssertNotNil(VPNValidation.validateAmnezia("Jc = 999"))
    }

    // MARK: - Feature #19: WireGuard Server

    func test_T2_19_A_wgServerInvalidKey20001024() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = VPNServerViewModel(rpcClient: client, toastManager: toast, timing: Self.fastServerTiming)
        defer { vm.stopWGServerPolling() }

        // Client-side check rejects malformed Base64 key
        let localFail = await vm.saveWGServerConfig(
            addressV4: "10.1.0.1/24",
            addressV6: "",
            port: 51820,
            privateKey: "short-key",
            obfuscationEnabled: false,
            amnezia: "",
            supportsObfuscation: false
        )
        XCTAssertFalse(localFail)
        XCTAssertFalse(harness.hasRPCCall(module: "wg-server", method: "set_config"))
        XCTAssertTrue(toast.currentToast?.message.contains("20001024") ?? false)

        // Server-side 20001024 mapped cleanly
        toast.dismiss()
        harness.injectAPIError(for: "wg-server.set_config", errCode: 20001024, errMsg: "Invalid private key")
        let serverFail = await vm.saveWGServerConfig(
            addressV4: "10.1.0.1/24",
            addressV6: "",
            port: 51820,
            privateKey: Self.validPrivateKey,
            obfuscationEnabled: false,
            amnezia: "",
            supportsObfuscation: false
        )
        XCTAssertFalse(serverFail)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(toast.currentToast?.message.contains("20001024") ?? false)
    }

    func test_T2_19_B_wgServerSubnetConflict20001027AndPort20001033() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = VPNServerViewModel(rpcClient: client, toastManager: toast, timing: Self.fastServerTiming)
        defer { vm.stopWGServerPolling() }

        harness.injectAPIError(for: "wg-server.set_config", errCode: 20001027, errMsg: "IPv4 subnet conflict")
        let subnetConflict = await vm.saveWGServerConfig(
            addressV4: "192.168.8.1/24",
            addressV6: "",
            port: 51820,
            privateKey: Self.validPrivateKey,
            obfuscationEnabled: false,
            amnezia: "",
            supportsObfuscation: false
        )
        XCTAssertFalse(subnetConflict)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(toast.currentToast?.message.contains("20001027") ?? false)

        toast.dismiss()
        harness.injectAPIError(for: "wg-server.set_config", errCode: 20001033, errMsg: "Port in use")
        let portConflict = await vm.saveWGServerConfig(
            addressV4: "10.1.0.1/24",
            addressV6: "",
            port: 51820,
            privateKey: Self.validPrivateKey,
            obfuscationEnabled: false,
            amnezia: "",
            supportsObfuscation: false
        )
        XCTAssertFalse(portConflict)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(toast.currentToast?.message.contains("20001033") ?? false)
    }

    func test_T2_19_C_wgServerPortOutOfRange() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = VPNServerViewModel(rpcClient: client, toastManager: toast, timing: Self.fastServerTiming)
        defer { vm.stopWGServerPolling() }

        let port0 = await vm.saveWGServerConfig(
            addressV4: "10.1.0.1/24",
            addressV6: "",
            port: 0,
            privateKey: Self.validPrivateKey,
            obfuscationEnabled: false,
            amnezia: "",
            supportsObfuscation: false
        )
        XCTAssertFalse(port0)

        let port65536 = await vm.saveWGServerConfig(
            addressV4: "10.1.0.1/24",
            addressV6: "",
            port: 65536,
            privateKey: Self.validPrivateKey,
            obfuscationEnabled: false,
            amnezia: "",
            supportsObfuscation: false
        )
        XCTAssertFalse(port65536)

        let prefix31 = await vm.saveWGServerConfig(
            addressV4: "10.1.0.1/31",
            addressV6: "",
            port: 51820,
            privateKey: Self.validPrivateKey,
            obfuscationEnabled: false,
            amnezia: "",
            supportsObfuscation: false
        )
        XCTAssertFalse(prefix31)
        XCTAssertFalse(harness.hasRPCCall(module: "wg-server", method: "set_config"))
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    func test_T2_19_D_wgServerAddPeerEmptyName() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = VPNServerViewModel(rpcClient: client, toastManager: toast, timing: Self.fastServerTiming)
        defer { vm.stopWGServerPolling() }

        let ok = await vm.addOrUpdateWGServerPeer(
            peerID: nil,
            name: "   ",
            allowedIPs: "0.0.0.0/0",
            dns: "10.1.0.1",
            presharedKeyEnable: false,
            presharedKey: "",
            persistentKeepalive: 25,
            mtu: 1420
        )
        XCTAssertFalse(ok)
        XCTAssertFalse(harness.hasRPCCall(module: "wg-server", method: "add_peer"))
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    func test_T2_19_E_wgServerStartUninitialized() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = VPNServerViewModel(rpcClient: client, toastManager: toast, timing: Self.fastServerTiming)
        defer { vm.stopWGServerPolling() }

        await vm.loadWGServerData()
        XCTAssertFalse(vm.wgConfig.initialization)

        harness.injectAPIError(for: "wg-server.start", errCode: 20001022, errMsg: "Server not initialized")
        let started = await vm.startWGServer()

        XCTAssertFalse(started)
        XCTAssertEqual(vm.wgStatus.server.status, 0)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(toast.currentToast?.message.contains("20001022") ?? false)
    }

    // MARK: - Feature #20: OpenVPN Server

    func test_T2_20_A_ovpnServerMissingCertOrDH() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = VPNServerViewModel(rpcClient: client, toastManager: toast, timing: Self.fastServerTiming)
        defer { vm.stopOVPNServerPolling() }

        await vm.loadOVPNServerData()
        XCTAssertFalse(vm.ovpnConfig.initialization)

        harness.injectAPIError(for: "ovpn-server.start", errCode: -1, errMsg: "Certificates not generated")
        let started = await vm.startOVPNServer()

        XCTAssertFalse(started)
        XCTAssertEqual(vm.ovpnStatus.status, 0)
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    func test_T2_20_B_ovpnServerExportDownloadHTTP404() async throws {
        let sessionID = UUID().uuidString
        defer { HarnessMockURLProtocol.removeHandler(forSessionID: sessionID) }

        HarnessMockURLProtocol.setHandler({ request in
            guard let url = request.url else { return .failure(URLError(.badURL)) }
            if url.path == "/download" {
                return .response(statusCode: 404, headers: ["Content-Type": "text/plain"], body: Data("Not Found".utf8))
            }
            if url.path == "/rpc" {
                let body = HarnessMockURLProtocol.readBody(from: request)
                let json = (try? JSONSerialization.jsonObject(with: body) as? [String: Any]) ?? [:]
                let id = (json["id"] as? Int) ?? 1
                let topMethod = (json["method"] as? String) ?? ""
                if topMethod == "challenge" {
                    return .response(statusCode: 200, headers: ["Content-Type": "application/json"], body: MT3600BEFixtures.rpcEnvelope(id: id, resultJSON: MT3600BEFixtures.challengeAlg5))
                }
                if topMethod == "login" {
                    return .response(statusCode: 200, headers: ["Content-Type": "application/json"], body: MT3600BEFixtures.rpcEnvelope(id: id, resultJSON: MT3600BEFixtures.loginSuccess))
                }
                return .response(statusCode: 200, headers: ["Content-Type": "application/json"], body: MT3600BEFixtures.rpcEnvelope(id: id, resultJSON: "{}"))
            }
            return .response(statusCode: 404, headers: ["Content-Type": "text/plain"], body: Data())
        }, forSessionID: sessionID)

        let session = HarnessMockURLProtocol.makeSession(sessionID: sessionID, delegate: LANTrustDelegate())
        let client = RPCClient(session: session)
        _ = try await client.login(credentials: RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword"))

        let toast = ToastManager()
        let vm = VPNServerViewModel(rpcClient: client, toastManager: toast, timing: Self.fastServerTiming)
        defer { vm.stopOVPNServerPolling() }

        // Empty addresses rejected client-side
        let emptyExport = await vm.exportAndDownloadOVPNConfig(addresses: ["   "])
        XCTAssertNil(emptyExport)
        XCTAssertEqual(toast.currentToast?.style, .error)

        toast.dismiss()
        let downloaded = await vm.exportAndDownloadOVPNConfig(addresses: ["203.0.113.10"])
        XCTAssertNil(downloaded)
        XCTAssertNil(vm.exportedOVPNData)
        XCTAssertFalse(vm.isExportingOVPN)
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    func test_T2_20_C_ovpnServerInvalidDHCPRangeStartGtEndAndInvalidTapIP() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = VPNServerViewModel(rpcClient: client, toastManager: toast, timing: Self.fastServerTiming)
        defer { vm.stopOVPNServerPolling() }

        // Invalid TAP IP rejected client-side before RPC
        let invalidTapIP = await vm.saveOVPNServerConfig(
            mode: "tap",
            proto: "udp",
            port: 1194,
            subnetV4CIDR: "10.8.0.0/24",
            subnetV6: "",
            tapAddress: "999.1.1.1",
            tapMask: "255.255.255.0",
            tapStart: "10.8.0.200",
            tapEnd: "10.8.0.100",
            clientAuth: 1,
            auth: "SHA256",
            cipher: "AES-256-GCM",
            lzo: false,
            hmac: false,
            ta: "",
            ca: "",
            cert: "",
            key: "",
            dh: "",
            clientToClient: false,
            verb: "3"
        )
        XCTAssertFalse(invalidTapIP)
        XCTAssertFalse(harness.hasRPCCall(module: "ovpn-server", method: "set_config"))

        // Server rejects inverted TAP DHCP start > end range
        toast.dismiss()
        harness.injectAPIError(for: "ovpn-server.set_config", errCode: -1, errMsg: "Invalid DHCP range")
        let invertedRange = await vm.saveOVPNServerConfig(
            mode: "tap",
            proto: "udp",
            port: 1194,
            subnetV4CIDR: "10.8.0.0/24",
            subnetV6: "",
            tapAddress: "10.8.0.1",
            tapMask: "255.255.255.0",
            tapStart: "10.8.0.200",
            tapEnd: "10.8.0.100",
            clientAuth: 1,
            auth: "SHA256",
            cipher: "AES-256-GCM",
            lzo: false,
            hmac: false,
            ta: "",
            ca: "",
            cert: "",
            key: "",
            dh: "",
            clientToClient: false,
            verb: "3"
        )
        XCTAssertFalse(invertedRange)
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    func test_T2_20_D_ovpnServerAddUserEmptyCredentials() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = VPNServerViewModel(rpcClient: client, toastManager: toast, timing: Self.fastServerTiming)
        defer { vm.stopOVPNServerPolling() }

        let bothEmpty = await vm.addOVPNServerUser(username: "", password: "")
        XCTAssertFalse(bothEmpty)

        let emptyPass = await vm.addOVPNServerUser(username: "alice", password: "")
        XCTAssertFalse(emptyPass)
        XCTAssertFalse(harness.hasRPCCall(module: "ovpn-server", method: "add_user"))
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    func test_T2_20_E_ovpnServerPortConflict() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = VPNServerViewModel(rpcClient: client, toastManager: toast, timing: Self.fastServerTiming)
        defer { vm.stopOVPNServerPolling() }

        await vm.loadOVPNServerData()
        harness.injectAPIError(for: "ovpn-server.set_config", errCode: -1, errMsg: "Port 443 already in use")

        let ok = await vm.saveOVPNServerConfig(
            mode: "tun",
            proto: "tcp",
            port: 443,
            subnetV4CIDR: "10.8.0.0/24",
            subnetV6: "",
            tapAddress: "",
            tapMask: "",
            tapStart: "",
            tapEnd: "",
            clientAuth: 1,
            auth: "SHA256",
            cipher: "AES-256-GCM",
            lzo: false,
            hmac: false,
            ta: "",
            ca: "",
            cert: "",
            key: "",
            dh: "",
            clientToClient: false,
            verb: "3"
        )
        XCTAssertFalse(ok)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(vm.hasLoadedOVPNServer)
    }

    // MARK: - Feature #21: Tor

    func test_T2_21_A_torGetStatusEmptyArrayVsObject() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = VPNServerViewModel(rpcClient: client, toastManager: toast, timing: Self.fastServerTiming)
        defer { vm.stopTorPolling() }

        harness.setTorStatusCode(nil)
        await vm.loadTorData()
        XCTAssertTrue(vm.hasLoadedTor)
        XCTAssertNil(vm.torErrorMessage)
        XCTAssertNil(vm.torStatus)

        harness.setTorStatusCode(0)
        await vm.loadTorData()
        XCTAssertEqual(vm.torStatus?.status, 0)
        XCTAssertNil(vm.torErrorMessage)
    }

    func test_T2_21_B_torEnableManualWithEmptyCountries() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = VPNServerViewModel(rpcClient: client, toastManager: toast, timing: Self.fastServerTiming)
        defer { vm.stopTorPolling() }

        let ok = await vm.saveTorConfig(enable: true, manual: true, countries: [])
        XCTAssertFalse(ok)
        XCTAssertFalse(harness.hasRPCCall(module: "tor", method: "set_config"))
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    func test_T2_21_C_torSetConfigRPCFailure() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = VPNServerViewModel(rpcClient: client, toastManager: toast, timing: Self.fastServerTiming)
        defer { vm.stopTorPolling() }

        await vm.loadTorData()
        XCTAssertFalse(vm.torConfig.enable)

        harness.injectAPIError(for: "tor.set_config", errCode: -1, errMsg: "Tor failed to apply")
        let ok = await vm.saveTorConfig(enable: true, manual: true, countries: ["US"])

        XCTAssertFalse(ok)
        XCTAssertFalse(vm.torConfig.enable)
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    func test_T2_21_D_torUnexpectedStatusCodeValue() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = VPNServerViewModel(rpcClient: client, toastManager: toast, timing: Self.fastServerTiming)
        defer { vm.stopTorPolling() }

        harness.setTorStatusCode(99)
        await vm.loadTorData()

        XCTAssertTrue(vm.hasLoadedTor)
        XCTAssertNil(vm.torErrorMessage)
        XCTAssertEqual(vm.torStatus?.status, 99)
    }

    func test_T2_21_E_torTimeoutDuringBootstrap() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = VPNServerViewModel(rpcClient: client, toastManager: toast, timing: Self.fastServerTiming)
        defer { vm.stopTorPolling() }

        harness.injectTransportError(for: "tor.get_status", error: URLError(.timedOut))
        await vm.loadTorData()

        XCTAssertTrue(vm.hasLoadedTor)
        XCTAssertNil(vm.torStatus)
        XCTAssertFalse(vm.isLoadingTor)
        XCTAssertNil(vm.torErrorMessage)

        // When tor.get_config itself times out, error state is surfaced and loading clears
        harness.clearInjections()
        harness.injectTransportError(for: "tor.get_config", error: URLError(.timedOut))
        await vm.loadTorData()
        XCTAssertFalse(vm.isLoadingTor)
        XCTAssertNotNil(vm.torErrorMessage)
    }
}
