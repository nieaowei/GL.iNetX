import Foundation
import XCTest
@testable import GL_iNetX

@MainActor
final class LiveRouterReadOnlyContractTests: XCTestCase {
    private struct LiveConfig {
        let host: String
        let useHTTPS: Bool
        let username: String
        let password: String
        let rpcURL: URL
    }

    private struct CheckInitializedPayload: Decodable, Sendable {
        let model: String?
        let firmwareCategory: String?

        enum CodingKeys: String, CodingKey {
            case model
            case firmwareCategory = "firmware_category"
        }
    }

    private func loadLiveConfigOrSkip() throws -> LiveConfig {
        let env = ProcessInfo.processInfo.environment
        guard let rawHost = env["GLINETX_LIVE_HOST"]?.trimmingCharacters(in: .whitespacesAndNewlines),
              !rawHost.isEmpty,
              let password = env["GLINETX_LIVE_PASSWORD"],
              !password.isEmpty
        else {
            throw XCTSkip("Live router tests require GLINETX_LIVE_HOST and GLINETX_LIVE_PASSWORD environment variables.")
        }

        let rawUser = env["GLINETX_LIVE_USER"]?.trimmingCharacters(in: .whitespacesAndNewlines)
        let username = (rawUser?.isEmpty == false) ? rawUser! : "root"

        let useHTTPS: Bool
        let normalizedHost: String
        if rawHost.lowercased().hasPrefix("https://") {
            useHTTPS = true
            normalizedHost = String(rawHost.dropFirst("https://".count))
        } else if rawHost.lowercased().hasPrefix("http://") {
            useHTTPS = false
            normalizedHost = String(rawHost.dropFirst("http://".count))
        } else {
            useHTTPS = true
            normalizedHost = rawHost
        }

        let cleanHost = normalizedHost.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let creds = RouterCredentials(host: cleanHost, useHTTPS: useHTTPS, username: username, password: password)
        guard let rpcURL = creds.rpcURL else {
            throw XCTSkip("Invalid GLINETX_LIVE_HOST: \(rawHost)")
        }

        return LiveConfig(
            host: cleanHost,
            useHTTPS: useHTTPS,
            username: username,
            password: password,
            rpcURL: rpcURL
        )
    }

    private func makeLiveSession() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.httpCookieAcceptPolicy = .never
        return URLSession(configuration: config, delegate: LANTrustDelegate(), delegateQueue: nil)
    }

    private func sendRawTopLevelRPC(
        session: URLSession,
        url: URL,
        method: String,
        sid: String
    ) async throws -> [String: Any] {
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 15
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: [
            "jsonrpc": "2.0",
            "id": 130,
            "method": method,
            "params": ["sid": sid]
        ])
        let (data, response) = try await session.data(for: req)
        let http = try XCTUnwrap(response as? HTTPURLResponse)
        XCTAssertEqual(http.statusCode, 200)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    // MARK: - WF-19: Strictly Read-Only Live Router Contract

    func test_WF_19_strictlyReadOnlyLiveRouterContractAcrossAll7Categories() async throws {
        let cfg = try loadLiveConfigOrSkip()
        let session = makeLiveSession()
        defer { session.invalidateAndCancel() }

        let client = RPCClient(session: session)
        let creds = RouterCredentials(host: cfg.host, useHTTPS: cfg.useHTTPS, username: cfg.username, password: cfg.password)
        let sid = try await client.login(credentials: creds)
        XCTAssertFalse(sid.isEmpty)

        // Auth & Core (Allowlist)
        let initResp: CheckInitializedPayload = try await client.call(module: "ui", method: "check_initialized")
        XCTAssertEqual(initResp.model, "mt3600be")
        let menuResp = try await client.getMenuList()
        XCTAssertFalse(menuResp.menus.isEmpty)
        let sysInfo = try await client.getSystemInfo()
        XCTAssertEqual(sysInfo.model, "mt3600be")
        _ = try await client.getSystemStatus()
        _ = try await client.getSystemLoad()
        let _: [USBInfoOption] = try await client.call(module: "system", method: "get_usb_info")
        let _: USBConfigResponse = try await client.call(module: "system", method: "get_usb_config")
        let _: TimezoneConfigResponse = try await client.call(module: "system", method: "get_timezone_config")
        let _: TimezoneListResponse = try await client.call(module: "system", method: "get_timezone_list")

        // Internet (Allowlist)
        let _: CableConfigResponse = try await client.call(module: "cable", method: "get_config")
        let _: CableStatusResponse = try await client.call(module: "cable", method: "get_status")
        let _: NetworkEthernetPortsConfigResponse = try await client.call(module: "cable", method: "get_ports_config")
        let _: NetworkEthernetPortsStatusResponse = try await client.call(module: "cable", method: "get_ports_status")
        let _: CheckWANCableResponse = try await client.call(module: "network", method: "check_wan_cable")
        let _: RepeaterConfigResponse = try await client.call(module: "repeater", method: "get_config")
        let _: RepeaterSavedAPListResponse = try await client.call(module: "repeater", method: "get_saved_ap_list")
        let _: EmptyArrayOrObject<TetheringConfig> = try await client.call(module: "tethering", method: "get_config")
        let _: TetheringStatusResponse = try await client.call(module: "tethering", method: "get_status")
        let _: MultiWANConfigResponse = try await client.call(module: "kmwan", method: "get_config")
        let _: MultiWANStatusResponse = try await client.call(module: "kmwan", method: "get_status")
        let _: MultiWANSensitivityEnvelope = try await client.call(module: "kmwan", method: "get_sensitivity")
        let _: NetmodeGetResponse = try await client.call(module: "netmode", method: "get_mode")

        // Wireless (Allowlist)
        let _: WifiGetConfigResponse = try await client.call(module: "wifi", method: "get_config")
        let _: WifiStatusResponse = try await client.call(module: "wifi", method: "get_status")
        let _: WifiMLOConfigResponse = try await client.call(module: "wifi", method: "get_mlo_config")
        let _: WifiEnvironmentConfig = try await client.call(module: "wifi", method: "get_environment_config")
        let meshCfg: MeshConfigResponse = try await client.call(module: "mesh", method: "get_config")
        if meshCfg.enabled {
            let _: MeshConnectionStatusResponse = try await client.call(module: "mesh", method: "get_connection_status")
            let _: MeshTopologyNode = try await client.call(module: "mesh", method: "get_topology")
        }

        // Clients (Allowlist)
        let _: ClientsListResponse = try await client.call(module: "clients", method: "get_list")
        let _: ClientsStatusResponse = try await client.call(module: "clients", method: "get_status")
        let _: BlackWhiteListConfigResponse = try await client.call(module: "black_white_list", method: "get_config")
        let _: FlowStatisticsRuleResponse = try await client.call(module: "flow_statistics", method: "get_statistics_rule")
        let _: EmptyArrayOrObject<TopAppFlowStatsResponse> = try await client.call(
            module: "flow_statistics",
            method: "get_top_app_flow_statistics",
            params: FlowTopAppsParams(top: "10", searchClient: nil)
        )
        let _: ContentProtectionConfigResponse = try await client.call(module: "dpi", method: "get_content_protection")
        let _: DPIConfigResponse = try await client.call(module: "dpi", method: "get_dpi_config")
        let _: DPIStatsResponse = try await client.call(module: "dpi", method: "get_dpi_stats")
        let _: ParentalControlConfigResponse = try await client.call(module: "parental-control", method: "get_config")
        let _: [DPIAppCategory] = try await client.call(module: "parental-control", method: "get_app_list")

        // VPN (Allowlist)
        let _: VPNDashboardTunnelListResponse = try await client.call(module: "vpn-client", method: "get_tunnel")
        let _: VPNDashboardAllConfigListResponse = try await client.call(module: "vpn-client", method: "get_all_config_list")
        let _: VPNDashboardConnectionMethodsResponse = try await client.call(module: "vpn-client", method: "get_connection_methods")
        let _: [VPNClientUsingStatusItem] = try await client.call(module: "vpn-client", method: "get_vpn_using_status")
        let _: WGClientGroupListResponse = try await client.call(module: "wg-client", method: "get_group_list")
        let _: OVPNClientGroupListResponse = try await client.call(module: "ovpn-client", method: "get_group_list")
        let _: WGServerConfig = try await client.call(module: "wg-server", method: "get_config")
        let _: WGServerStatusResponse = try await client.call(module: "wg-server", method: "get_status")
        let _: WGServerPeerListResponse = try await client.call(module: "wg-server", method: "get_peer_list")
        let _: WGServerSetting = try await client.call(module: "wg-server", method: "get_setting")
        let _: VPNServerRouteListResponse = try await client.call(module: "wg-server", method: "get_route_list")
        let _: OVPNServerConfig = try await client.call(module: "ovpn-server", method: "get_config")
        let _: OVPNServerStatusResponse = try await client.call(module: "ovpn-server", method: "get_status")
        let _: OVPNServerUserListResponse = try await client.call(module: "ovpn-server", method: "get_user_list")
        let _: TorConfig = try await client.call(module: "tor", method: "get_config")
        let _: EmptyArrayOrObject<TorStatusPayload> = try await client.call(module: "tor", method: "get_status")

        // Applications (Allowlist)
        let _: AdGuardHomeConfig = try await client.call(module: "adguardhome", method: "get_config")
        let _: TailscaleConfig = try await client.call(module: "tailscale", method: "get_config")
        let _: TailscaleStatus = try await client.call(module: "tailscale", method: "get_status")
        let _: ZeroTierConfig = try await client.call(module: "zerotier", method: "get_config")
        let _: EmptyArrayOrObject<ZeroTierStatus> = try await client.call(module: "zerotier", method: "get_status")
        let _: NASStatusResponse = try await client.call(module: "nas-web", method: "get_status")
        let _: NASDiskListResponse = try await client.call(module: "nas-web", method: "get_disk_list")
        let _: DDNSConfigResponse = try await client.call(module: "ddns", method: "get_config")
        let _: DDNSStatusResponse = try await client.call(module: "ddns", method: "get_status")
        let _: PluginsRepoStatusResponse = try await client.call(module: "plugins", method: "get_repository_status")
        let _: PluginsConfigResponse = try await client.call(module: "plugins", method: "get_config")
        let _: PluginsPackageListResponse = try await client.call(
            module: "plugins",
            method: "get_list",
            params: PluginsGetListParams(status: 4, limit: 20, page: 1, searchCondition: nil, searchInitials: nil)
        )

        // Network (Allowlist)
        let _: NetworkVLANSubnetsResponse = try await client.call(module: "vlan_subnet", method: "get_subnets")
        let _: NetworkVLANStaticBindListResponse = try await client.call(module: "vlan_subnet", method: "get_static_bind_list")
        let _: NetworkRecommendedIPResponse = try await client.call(module: "network", method: "get_recommended_ip")
        let _: [NetworkDNSProviderInfo] = try await client.call(module: "dns", method: "get_info")
        let _: NetworkDNSConfig = try await client.call(module: "dns", method: "get_config")
        let _: NetworkWANDNSResponse = try await client.call(module: "dns", method: "get_wan_config")
        let _: NetworkVPNDNSResponse = try await client.call(module: "dns", method: "get_vpn_dns")
        let _: NetworkDNSHostResponse = try await client.call(module: "dns", method: "get_host")
        let _: NetworkFirewallDMZConfig = try await client.call(module: "firewall", method: "get_dmz")
        let _: NetworkFirewallPortForwardListResponse = try await client.call(module: "firewall", method: "get_port_forward_list")
        let _: NetworkFirewallRuleListResponse = try await client.call(module: "firewall", method: "get_rule_list")
        let _: NetworkWANAccessConfig = try await client.call(module: "firewall", method: "get_wan_access")
        let _: NetworkACLZoneListResponse = try await client.call(module: "firewall", method: "get_acl_zone_list")
        let _: [NetworkACLRuleItem] = try await client.call(module: "firewall", method: "get_acl_rule_list")
        let _: NetworkLocalAccessConfig = try await client.call(module: "local-access", method: "get_config")
        let _: NetworkARPListResponse = try await client.call(module: "network", method: "get_arp_list")
        let _: NetworkARPListResponse = try await client.call(module: "network", method: "get_ipv6_neigh_list")
        let _: NetworkUPnPConfig = try await client.call(module: "upnp", method: "get_config")
        let _: NetworkUPnPMappingListResponse = try await client.call(module: "upnp", method: "get_mapping_list")
        let _: NetworkIPv6Config = try await client.call(module: "ipv6", method: "get_ipv6")
        let _: NetworkIGMPConfig = try await client.call(module: "igmp", method: "get_config")
        let _: NetworkEdgeRouterConfig = try await client.call(module: "edgerouter", method: "get_config")
        let _: NetworkEdgeRouterStatus = try await client.call(module: "edgerouter", method: "get_status")
        let _: NetworkNetNATConfig = try await client.call(module: "network", method: "get_netnat_config")
        let _: NetworkAdvanceConfig = try await client.call(module: "network", method: "get_advance_config")
        let _: NetworkQoSConfig = try await client.call(module: "dpi", method: "get_qos")
        let _: NetworkSQMConfig = try await client.call(module: "sqm", method: "get_config")
        let _: NetworkQualityConfig = try await client.call(module: "network-quality", method: "get_config")

        // System (Allowlist)
        let _: FanStatusResponse = try await client.call(module: "fan", method: "get_status")
        let _: FanConfigResponse = try await client.call(module: "fan", method: "get_config")
        let _: LEDConfigResponse = try await client.call(module: "led", method: "get_config")
        let _: UpgradeConfigResponse = try await client.call(module: "upgrade", method: "get_config")
        let _: LEDPowerTimerConfig = try await client.call(module: "timer", method: "get_led")
        let _: RebootTimerConfig = try await client.call(module: "timer", method: "get_reboot")
        let _: WiFiTimerResponse = try await client.call(module: "timer", method: "get_wifi")
        let _: SwitchButtonFuncsResponse = try await client.call(module: "switch-button", method: "get_funcs")
        let _: SwitchButtonConfigResponse = try await client.call(module: "switch-button", method: "get_config")
        let _: LogModuleListResponse = try await client.call(module: "logread", method: "get_module_name")
        let _: LuCIStatusResponse = try await client.call(module: "luci", method: "get_status")

        // Raw top-level `alive` and `logout` contract (`result: null`)
        let aliveObj = try await sendRawTopLevelRPC(session: session, url: cfg.rpcURL, method: "alive", sid: sid)
        XCTAssertTrue(aliveObj["result"] is NSNull)
        let logoutObj = try await sendRawTopLevelRPC(session: session, url: cfg.rpcURL, method: "logout", sid: sid)
        XCTAssertTrue(logoutObj["result"] is NSNull)
    }

    // MARK: - WF-20: Live Router MT3600BE Quirk & Non-Censorship Contract

    func test_WF_20_liveMT3600BEQuirksAndNonCensorshipContract() async throws {
        let cfg = try loadLiveConfigOrSkip()
        let session = makeLiveSession()
        defer { session.invalidateAndCancel() }

        let client = RPCClient(session: session)
        let credStore = MockCredentialsStore()
        let appVM = RouterAppViewModel(rpcClient: client, keychain: credStore, toastManager: ToastManager())
        appVM.host = cfg.host
        appVM.useHTTPS = cfg.useHTTPS
        appVM.username = cfg.username
        appVM.password = cfg.password

        await appVM.connectAndSave(persistToKeychain: false)
        XCTAssertTrue(appVM.connectionState.isConnected)

        let info = try XCTUnwrap(appVM.systemInfo)
        XCTAssertEqual(info.model, "mt3600be")
        XCTAssertEqual(info.nasModuleName, "nas-web")

        // Non-censorship on CN hardware: VPN, AdGuard, DDNS, Tor remain visible
        if info.countryCode == "CN" {
            XCTAssertTrue(appVM.visibleDestinations(for: .vpn).contains(.vpnDashboard))
            XCTAssertTrue(appVM.visibleDestinations(for: .applications).contains(.adGuardHome))
            XCTAssertTrue(appVM.visibleDestinations(for: .applications).contains(.dynamicDNS))
            XCTAssertTrue(appVM.visibleDestinations(for: .vpn).contains(.tor))
        }

        // Quirk checks (strictly read-only allowlist)
        let _: EmptyArrayOrObject<TetheringConfig> = try await client.call(module: "tethering", method: "get_config")
        let _: EmptyArrayOrObject<ZeroTierStatus> = try await client.call(module: "zerotier", method: "get_status")
        let _: EmptyArrayOrObject<TorStatusPayload> = try await client.call(module: "tor", method: "get_status")
        let _: TailscaleStatus = try await client.call(module: "tailscale", method: "get_status")

        let wifiCfg: WifiGetConfigResponse = try await client.call(module: "wifi", method: "get_config")
        XCTAssertFalse(wifiCfg.res.isEmpty)
        let wifiStatus: WifiStatusResponse = try await client.call(module: "wifi", method: "get_status")
        let filteredWifi = wifiStatus.filteredItems(supportedDevices: Set(wifiCfg.res.map(\.device)))
        XCTAssertFalse(filteredWifi.contains { $0.normalizedBand == "s1g" || $0.normalizedBand == "6g" })

        let _: ClientsListResponse = try await client.call(module: "clients", method: "get_list")
        let _: BlackWhiteListConfigResponse = try await client.call(module: "black_white_list", method: "get_config")

        // `nas-web.get_proto_config` gracefully returns code 1 when NAS stopped
        let nasStatus: NASStatusResponse = try await client.call(module: "nas-web", method: "get_status")
        if !nasStatus.enable {
            do {
                let _: NASProtoConfigListResponse = try await client.call(module: "nas-web", method: "get_proto_config")
            } catch let error as RPCError {
                XCTAssertEqual(error, .rpcError(code: 1, message: "Unknown"))
            }
        }

        // `ddns` succeeds while `dynamicdns` returns -32601 Method not found
        let _: DDNSConfigResponse = try await client.call(module: "ddns", method: "get_config")
        do {
            let _: EmptyRPCResult = try await client.call(module: "dynamicdns", method: "get_config")
            XCTFail("Expected -32601 Method not found for dynamicdns.get_config")
        } catch let error as RPCError {
            if case .rpcError(let code, _) = error {
                XCTAssertEqual(code, -32601)
            } else {
                XCTFail("Expected rpcError(-32601), got \(error)")
            }
        }

        let _: EmptyArrayOrObject<TopAppFlowStatsResponse> = try await client.call(
            module: "flow_statistics",
            method: "get_top_app_flow_statistics",
            params: FlowTopAppsParams(top: "10", searchClient: nil)
        )

        // `/control/stats_info` returns 200 when AdGuard enabled or 502 when disabled
        let adguardCfg: AdGuardHomeConfig = try await client.call(module: "adguardhome", method: "get_config")
        do {
            _ = try await client.getRawHTTP(
                path: "/control/stats_info",
                queryItems: [URLQueryItem(name: "_", value: "1")]
            )
            XCTAssertTrue(adguardCfg.enabled)
        } catch let error as RPCError {
            XCTAssertEqual(error, .httpError(statusCode: 502))
            XCTAssertFalse(adguardCfg.enabled)
        }

        // `timer.get_wifi` handles MLD entries cleanly
        let wifiTimer: WiFiTimerResponse = try await client.call(module: "timer", method: "get_wifi")
        XCTAssertFalse(wifiTimer.wifi.isEmpty)

        // Cleanly log out live session via allowlisted `logout`
        if let activeSID = await client.currentSID {
            let logoutObj = try await sendRawTopLevelRPC(session: session, url: cfg.rpcURL, method: "logout", sid: activeSID)
            XCTAssertTrue(logoutObj["result"] is NSNull)
        }
        await client.disconnect()
    }
}
