import XCTest
@testable import GL_iNetX

@MainActor
final class NetworkF29Tests: XCTestCase {
    override func tearDown() {
        M2MockURLProtocol.reset()
        NetworkF29AsyncDelayURLProtocol.reset()
        super.tearDown()
    }

    // MARK: - Numeric Boundary Tests (`NetworkFlexibleInt` — No `SIGTRAP` on `2^63`)

    func testNetworkFlexibleIntBoundaryDoesNotTrap() throws {
        let jsonValid = #"{"a": 9223372036854775807, "b": -9223372036854775808, "c": "42", "d": 128.0}"#
        struct Box: Decodable {
            let a: NetworkFlexibleInt
            let b: NetworkFlexibleInt
            let c: NetworkFlexibleInt
            let d: NetworkFlexibleInt
        }
        let decoded = try JSONDecoder().decode(Box.self, from: Data(jsonValid.utf8))
        XCTAssertEqual(decoded.a.value, Int.max)
        XCTAssertEqual(decoded.b.value, Int.min)
        XCTAssertEqual(decoded.c.value, 42)
        XCTAssertEqual(decoded.d.value, 128)

        // 2^63 (9223372036854775808.0) must throw DecodingError cleanly instead of triggering SIGTRAP
        let jsonOverflow = #"9223372036854775808.0"#
        XCTAssertThrowsError(try JSONDecoder().decode(NetworkFlexibleInt.self, from: Data(jsonOverflow.utf8)))

        let jsonOverflowStr = #""9223372036854775808.0""#
        XCTAssertThrowsError(try JSONDecoder().decode(NetworkFlexibleInt.self, from: Data(jsonOverflowStr.utf8)))

        let jsonNegativeOverflow = #"-9223372036854777856.0"#
        XCTAssertThrowsError(try JSONDecoder().decode(NetworkFlexibleInt.self, from: Data(jsonNegativeOverflow.utf8)))
        XCTAssertThrowsError(try JSONDecoder().decode(NetworkFlexibleInt.self, from: Data(#"-1e20"#.utf8)))
    }

    // MARK: - Verbatim Live MT3600BE Payload Decoding Tests

    func testDecodeVerbatimLiveSystemStatus() throws {
        let raw = #"""
        {
          "system": {
            "netnat_enabled": true,
            "prio_enabled": false,
            "qos_enabled": false,
            "sqm_enabled": false,
            "flow_statistics_enabled": false,
            "content_protection_enabled": false,
            "ipv6_enabled": true,
            "network_quality_enabled": false,
            "dpi_info": {
              "status": "0",
              "lib_update_time": "1794565028",
              "lib_version": "20260226_01"
            },
            "time_sync_status": true,
            "lan_ip": "192.168.8.1",
            "guest_ip": "192.168.9.1",
            "mode": 0
          },
          "service": [
            { "name": "adguard", "status": 1 },
            { "name": "tor", "status": 0 }
          ],
          "vpnclient_status": [
            { "tunnel_id": 101, "name": "WG-Home", "type": "wireguard", "status": 1, "enabled": true }
          ],
          "network": [
            { "interface": "wan", "online": true, "up": true }
          ]
        }
        """#
        let decoded = try JSONDecoder().decode(NetworkSystemStatusResponse.self, from: Data(raw.utf8))
        XCTAssertTrue(decoded.isRouterMode)
        XCTAssertTrue(decoded.netnatEnabled)
        XCTAssertFalse(decoded.qosEnable)
        XCTAssertFalse(decoded.speedLimitEnabled)
        XCTAssertFalse(decoded.isDPIActivated)
        XCTAssertTrue(decoded.isAdGuardHomeRunning)
        XCTAssertFalse(decoded.isTorRunning)
        XCTAssertFalse(decoded.isTapS2sActive)
        XCTAssertTrue(decoded.isNetworkOnline)
        XCTAssertEqual(decoded.system?.lanIP, "192.168.8.1")
        XCTAssertEqual(decoded.system?.guestIP, "192.168.9.1")
    }

    func testDecodeVerbatimLiveVLANSubnetsAndWANInfo() throws {
        let raw = #"""
        {
          "subnets": [
            {
              "netmask": "255.255.255.0",
              "isolate": false,
              "ip": "192.168.8.1",
              "leasetime": "12h",
              "display_name": "main",
              "wan_access_mode": 0,
              "enabled": true,
              "dhcp_start": 100,
              "network": "lan",
              "ifaces": [
                { "state": "down", "conn_type": "wired", "name": "LAN", "port_group": "3" },
                { "state": "up", "name": "Main", "conn_type": "wifi" }
              ],
              "dhcp_start_ip": "192.168.8.100",
              "lpr": [],
              "dns": [],
              "name": "main",
              "dhcp_limit": 150,
              "vlan_id": 1,
              "dhcp_end_ip": "192.168.8.249",
              "dhcp_enable": true,
              "gateway": ""
            },
            {
              "netmask": "255.255.255.0",
              "isolate": false,
              "ip": "192.168.20.1",
              "leasetime": "12h",
              "display_name": "office",
              "wan_access_mode": 1,
              "enabled": true,
              "network": "vlan20",
              "ifaces": [],
              "dhcp_start_ip": "192.168.20.100",
              "lpr": [],
              "dns": [],
              "name": "office",
              "vlan_id": 20,
              "dhcp_end_ip": "192.168.20.249",
              "dhcp_enable": true,
              "gateway": ""
            },
            {
              "netmask": "255.255.255.0",
              "isolate": true,
              "ip": "192.168.9.1",
              "leasetime": "12h",
              "display_name": "guest",
              "wan_access_mode": 0,
              "enabled": false,
              "network": "guest",
              "ifaces": [],
              "dhcp_start_ip": "192.168.9.100",
              "lpr": [],
              "dns": [],
              "name": "guest",
              "vlan_id": 9,
              "dhcp_end_ip": "192.168.9.249",
              "dhcp_enable": true,
              "gateway": ""
            }
          ],
          "vlan_port_bindings": [
            { "vlan_id": 1, "bind_ports": ["secondwan"] },
            { "vlan_id": 9, "bind_ports": [] },
            { "vlan_id": 20, "bind_ports": [] }
          ],
          "bindable_ports": [
            { "name": "secondwan", "silk": "LAN" }
          ]
        }
        """#
        let decoded = try JSONDecoder().decode(NetworkVLANSubnetsResponse.self, from: Data(raw.utf8))
        XCTAssertEqual(decoded.subnets.count, 3)
        // Fixed subnets sorted before custom subnets
        XCTAssertEqual(decoded.subnets.map(\.displayName), ["main", "guest", "office"])
        XCTAssertEqual(decoded.subnets[0].bindPorts, ["secondwan"])
        XCTAssertEqual(decoded.subnets[0].ifaces.count, 2)
        XCTAssertTrue(decoded.subnets[0].isMain)
        XCTAssertTrue(decoded.subnets[1].isFixedSubnet)
        XCTAssertFalse(decoded.subnets[2].isFixedSubnet)
        XCTAssertEqual(decoded.subnets[2].wanAccessMode, .blockWANSubnet)
        XCTAssertEqual(decoded.bindablePorts.first?.silk, "LAN")

        let wanRaw = #"""
        {
          "wan_info": [
            {
              "interface": "wan",
              "info": {
                "broadcast": "192.168.1.255",
                "network": "192.168.1.0",
                "netmask": "255.255.255.0",
                "prefix": 24,
                "ipaddr": "192.168.1.2"
              }
            }
          ]
        }
        """#
        let wanDecoded = try JSONDecoder().decode(NetworkWANInfoResponse.self, from: Data(wanRaw.utf8))
        XCTAssertEqual(wanDecoded.summaryText, "192.168.1.0/24")
    }

    func testDecodeVerbatimLiveDNSGetInfoAndConfig() throws {
        let infoRaw = #"""
        [
          {
            "provider": "controld",
            "sup_proto": ["dot", "doh", "doq"],
            "server_list": [
              {
                "name": "p0",
                "description": "Uncensored",
                "address": ["76.76.2.0"],
                "address6": ["2606:1a40::"],
                "url_dot": "p0.freedns.controld.com",
                "url_doh": "https://freedns.controld.com/p0",
                "url_doq": "quic://p0.freedns.controld.com"
              }
            ]
          },
          { "provider": "nextdns", "sup_proto": ["dot", "doh", "doq"] },
          { "provider": "quad9", "sup_proto": ["dot", "doh"], "server_list": [] },
          { "provider": "cleanbrowsing", "sup_proto": ["dot", "doh"], "server_list": [] },
          { "provider": "cloudflare", "sup_proto": ["dot", "doh"], "server_list": [] },
          { "provider": "adguard_dns", "sup_proto": ["dot", "doh", "doq"], "server_list": [] },
          { "provider": "google_dns", "sup_proto": ["dot", "doh"], "server_list": [] },
          { "provider": "opendns", "sup_proto": ["dot", "doh"], "server_list": [] },
          {
            "provider": "manual",
            "sup_proto": ["dot", "doh", "doq", "odoh", "dnscrypt"],
            "secure_manual_list": ["tls://1.1.1.1"],
            "proto_manual": "dot"
          }
        ]
        """#
        let providers = try JSONDecoder().decode([NetworkDNSProviderInfo].self, from: Data(infoRaw.utf8))
        XCTAssertEqual(providers.count, 9)
        XCTAssertEqual(providers[0].serverList.first?.urlDoq, "quic://p0.freedns.controld.com")
        XCTAssertTrue(providers[1].serverList.isEmpty)
        XCTAssertEqual(providers[8].supProto, ["dot", "doh", "doq", "odoh", "dnscrypt"])
        XCTAssertEqual(providers[8].protoManual, "dot")

        let cfgRaw = #"""
        {
          "manual_enable": false,
          "force_dns": false,
          "controld_id": "",
          "nextdns_id": "",
          "provider": "",
          "mode": "auto",
          "manual_list": [],
          "controld_type": 1,
          "proto": "",
          "proto_manual": "",
          "manual_type": "manual",
          "proxy_list": [],
          "servers_list": [],
          "secure_manual_list": [],
          "override_vpn": true,
          "manual_local_dns": false,
          "rebind_protection": false
        }
        """#
        let cfg = try JSONDecoder().decode(NetworkDNSConfig.self, from: Data(cfgRaw.utf8))
        XCTAssertFalse(cfg.manualEnable)
        XCTAssertTrue(cfg.overrideVPN)
        XCTAssertEqual(cfg.resolvedManualType, .manual)
        XCTAssertEqual(cfg.resolvedProvider, "controld")
    }

    // MARK: - Payload Serialization Differences

    func testSetFixedSubnetPayloadMainVsGuest() throws {
        let mainParams = NetworkSetFixedSubnetParams(
            displayName: "main",
            ip: "192.168.8.1",
            gateway: "",
            netmask: "255.255.255.0",
            dhcpEnable: true,
            leasetime: "12h",
            isolate: false,
            dns: [],
            lpr: [],
            dhcpStartIP: "192.168.8.100",
            dhcpEndIP: "192.168.8.249",
            bindPorts: ["secondwan"],
            enabled: true,
            vlanID: 1,
            transferEnable: 0,
            wanAccessMode: 0
        )
        let mainData = try JSONEncoder().encode(mainParams)
        let mainJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: mainData) as? [String: Any])
        XCTAssertEqual(mainJSON["display_name"] as? String, "main")
        XCTAssertNil(mainJSON["enabled"])
        XCTAssertNil(mainJSON["vlan_id"])
        XCTAssertNil(mainJSON["transfer_enable"])
        XCTAssertNil(mainJSON["wan_access_mode"])

        let guestParams = NetworkSetFixedSubnetParams(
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
            wanAccessMode: 1
        )
        let guestData = try JSONEncoder().encode(guestParams)
        let guestJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: guestData) as? [String: Any])
        XCTAssertEqual(guestJSON["display_name"] as? String, "guest")
        XCTAssertEqual(guestJSON["enabled"] as? Bool, true)
        XCTAssertEqual(guestJSON["vlan_id"] as? Int, 9)
        XCTAssertEqual(guestJSON["transfer_enable"] as? Int, 0)
        XCTAssertEqual(guestJSON["wan_access_mode"] as? Int, 1)
    }

    func testAddVsUpdateCustomSubnetPayloads() throws {
        let addParams = NetworkAddCustomSubnetParams(
            name: "office",
            ip: "192.168.20.1",
            gateway: "",
            netmask: "255.255.255.0",
            vlanID: 20,
            wanAccessMode: 1,
            dhcpEnable: true,
            leasetime: "12h",
            isolate: false,
            dns: ["223.5.5.5"],
            lpr: [],
            transferEnable: 0,
            dhcpStartIP: "192.168.20.100",
            dhcpEndIP: "192.168.20.249",
            bindPorts: []
        )
        let addData = try JSONEncoder().encode(addParams)
        let addJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: addData) as? [String: Any])
        XCTAssertEqual(addJSON["name"] as? String, "office")
        XCTAssertNil(addJSON["display_name"])

        let updateParams = NetworkUpdateCustomSubnetParams(
            name: "office",
            displayName: "studio",
            ip: "192.168.20.1",
            gateway: "",
            netmask: "255.255.255.0",
            vlanID: 20,
            wanAccessMode: 2,
            dhcpEnable: true,
            leasetime: "12h",
            isolate: true,
            dns: [],
            lpr: [],
            transferEnable: 0,
            dhcpStartIP: "192.168.20.100",
            dhcpEndIP: "192.168.20.249",
            bindPorts: []
        )
        let updateData = try JSONEncoder().encode(updateParams)
        let updateJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: updateData) as? [String: Any])
        XCTAssertEqual(updateJSON["name"] as? String, "office")
        XCTAssertEqual(updateJSON["display_name"] as? String, "studio")
    }

    func testDNSSetConfigPayloadVariants() throws {
        let encoder = JSONEncoder()

        // 1. Options form
        let optJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: try encoder.encode(
            NetworkDNSSetOptionsParams(rebindProtection: true, forceDNS: true)
        )) as? [String: Any])
        XCTAssertEqual(optJSON["rebind_protection"] as? Bool, true)
        XCTAssertEqual(optJSON["force_dns"] as? Bool, true)

        // 2. Override VPN form
        let vpnJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: try encoder.encode(
            NetworkDNSSetOverrideVPNParams(overrideVPN: true)
        )) as? [String: Any])
        XCTAssertEqual(vpnJSON["override_vpn"] as? Bool, true)

        // 3. Static Manual DNS
        let staticParams = NetworkDNSSetManualParams(
            manualEnable: true,
            overrideVPN: false,
            manualLocalDNS: true,
            manualType: .manual,
            manualList: ["223.5.5.5", "119.29.29.29", "", ""],
            provider: "controld",
            proto: "dot",
            controldType: 1,
            controldID: "",
            freeControlDID: "p0",
            nextdnsID: "",
            dnsServer: "",
            secureManualList: []
        )
        let staticJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: try encoder.encode(staticParams)) as? [String: Any])
        XCTAssertEqual(staticJSON["mode"] as? String, "manual")
        XCTAssertEqual(staticJSON["manual_list"] as? [String], ["223.5.5.5", "119.29.29.29"])
        XCTAssertNil(staticJSON["provider"])

        // 4. Control D Free vs Premium
        let freeControlD = NetworkDNSSetManualParams(
            manualEnable: true,
            overrideVPN: true,
            manualLocalDNS: false,
            manualType: .secure,
            manualList: [],
            provider: "controld",
            proto: "doh",
            controldType: 1,
            controldID: "",
            freeControlDID: "x-oisd",
            nextdnsID: "",
            dnsServer: "",
            secureManualList: []
        )
        let freeJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: try encoder.encode(freeControlD)) as? [String: Any])
        XCTAssertEqual(freeJSON["mode"] as? String, "secure")
        XCTAssertEqual(freeJSON["controld_type"] as? Int, 1)
        XCTAssertEqual(freeJSON["servers_list"] as? [String], ["x-oisd"])
        XCTAssertNil(freeJSON["controld_id"])

        let premControlD = NetworkDNSSetManualParams(
            manualEnable: true,
            overrideVPN: true,
            manualLocalDNS: false,
            manualType: .secure,
            manualList: [],
            provider: "controld",
            proto: "doq",
            controldType: 0,
            controldID: "abc12345",
            freeControlDID: "p0",
            nextdnsID: "",
            dnsServer: "",
            secureManualList: []
        )
        let premJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: try encoder.encode(premControlD)) as? [String: Any])
        XCTAssertEqual(premJSON["controld_type"] as? Int, 0)
        XCTAssertEqual(premJSON["controld_id"] as? String, "abc12345")
        XCTAssertNil(premJSON["servers_list"])

        // 5. NextDNS & Manual Encrypted
        let nextDNS = NetworkDNSSetManualParams(
            manualEnable: true,
            overrideVPN: true,
            manualLocalDNS: false,
            manualType: .secure,
            manualList: [],
            provider: "nextdns",
            proto: "dot",
            controldType: 1,
            controldID: "",
            freeControlDID: "p0",
            nextdnsID: "device-abcdef",
            dnsServer: "",
            secureManualList: []
        )
        let nextJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: try encoder.encode(nextDNS)) as? [String: Any])
        XCTAssertEqual(nextJSON["nextdns_id"] as? String, "device-abcdef")

        let manualSecure = NetworkDNSSetManualParams(
            manualEnable: true,
            overrideVPN: true,
            manualLocalDNS: false,
            manualType: .secure,
            manualList: [],
            provider: "manual",
            proto: "dot",
            controldType: 1,
            controldID: "",
            freeControlDID: "p0",
            nextdnsID: "",
            dnsServer: "",
            secureManualList: ["tls://1.1.1.1", "sdns://AgcAAAAAAAAABzEuMC4wLjEAEmRvaC5jbG91ZGZsYXJlLmNvbQovZG5zLXF1ZXJ5"]
        )
        let manualSecJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: try encoder.encode(manualSecure)) as? [String: Any])
        XCTAssertEqual(manualSecJSON["secure_manual_list"] as? [String], ["tls://1.1.1.1", "sdns://AgcAAAAAAAAABzEuMC4wLjEAEmRvaC5jbG91ZGZsYXJlLmNvbQovZG5zLXF1ZXJ5"])
    }

    // MARK: - Error Mapping & Validation Tests

    func testVLANAndDNSErrorMappings() {
        let vlanCodes = [-1, -7, -8, -9, -11, -12, -13, -14, -15, -18, -19, -20, 1001, 1002, 1003, 1004, 1007, 1008, 20016008]
        for code in vlanCodes {
            let msg = NetworkErrorMapper.mapVLANMutationError(
                RPCError.apiError(code: code, message: "err"),
                operation: .updateCustomSubnet
            )
            XCTAssertTrue(msg.contains("\(code)"), "Expected code \(code) in mapped message: \(msg)")
        }

        for code in [-1, -16, -17, -20, 1005, 1006, 1008, 20016008] {
            let msg = NetworkErrorMapper.mapVLANMutationError(
                RPCError.apiError(code: code, message: "err"),
                operation: .removeCustomSubnet
            )
            XCTAssertTrue(msg.contains("\(code)"))
        }

        XCTAssertTrue(
            NetworkErrorMapper.mapVLANMutationError(
                RPCError.apiError(code: -23, message: "conflict"),
                operation: .setStaticBind
            ).contains("-23")
        )
        XCTAssertTrue(NetworkErrorMapper.mapDNSError(RPCError.apiError(code: -4, message: "bad")).contains("-4"))
        XCTAssertTrue(NetworkErrorMapper.mapDNSError(RPCError.apiError(code: -5, message: "bad")).contains("-5"))
    }

    func testValidationHelpersAndLeaseAndDHCPPool() {
        XCTAssertTrue(NetworkValidation.isPrivateGatewayIPv4("192.168.8.1"))
        XCTAssertTrue(NetworkValidation.isPrivateGatewayIPv4("10.0.0.1"))
        XCTAssertTrue(NetworkValidation.isPrivateGatewayIPv4("172.16.5.1"))
        XCTAssertFalse(NetworkValidation.isPrivateGatewayIPv4("192.168.8.0"))
        XCTAssertFalse(NetworkValidation.isPrivateGatewayIPv4("192.168.8.255"))
        XCTAssertFalse(NetworkValidation.isPrivateGatewayIPv4("8.8.8.8"))

        XCTAssertTrue(NetworkValidation.doIPv4SubnetsOverlap(
            ip1: "192.168.8.1", mask1: "255.255.255.0",
            ip2: "192.168.8.128", mask2: "255.255.255.128"
        ))
        XCTAssertFalse(NetworkValidation.doIPv4SubnetsOverlap(
            ip1: "192.168.8.1", mask1: "255.255.255.0",
            ip2: "192.168.9.1", mask2: "255.255.255.0"
        ))

        XCTAssertTrue(NetworkValidation.isValidUnicastDeviceMAC("94:83:c4:f4:cc:6a"))
        XCTAssertFalse(NetworkValidation.isValidUnicastDeviceMAC("95:83:c4:f4:cc:6a"))
        XCTAssertFalse(NetworkValidation.isValidUnicastDeviceMAC("00:00:00:00:00:00"))
        XCTAssertTrue(NetworkValidation.containsDisallowedCommonChar("bad;name"))
        XCTAssertFalse(NetworkValidation.containsDisallowedCommonChar("Office-VLAN_1"))

        XCTAssertEqual(NetworkVLANHelpers.leaseMinutes(fromWire: "12h"), 720)
        XCTAssertEqual(NetworkVLANHelpers.leaseMinutes(fromWire: "30m"), 30)
        XCTAssertEqual(NetworkVLANHelpers.wireLeaseTime(fromMinutes: 720), "12h")
        XCTAssertEqual(NetworkVLANHelpers.wireLeaseTime(fromMinutes: 45), "45m")

        let pool24 = NetworkVLANHelpers.computeDHCPPool(ip: "192.168.8.1", netmask: "255.255.255.0")
        XCTAssertEqual(pool24?.startIP, "192.168.8.100")
        XCTAssertEqual(pool24?.endIP, "192.168.8.249")

        let pool28 = NetworkVLANHelpers.computeDHCPPool(ip: "192.168.8.1", netmask: "255.255.255.240")
        XCTAssertEqual(pool28?.startIP, "192.168.8.2")
        XCTAssertEqual(pool28?.endIP, "192.168.8.14")

        XCTAssertNotNil(NetworkVLANHelpers.validateNetmask("255.0.0.0", forIP: "192.168.1.1"))
        XCTAssertNil(NetworkVLANHelpers.validateNetmask("255.0.0.0", forIP: "10.0.0.1"))

        // DNS validations
        XCTAssertTrue(NetworkDNSValidation.isValidStaticDNSEntry("8.8.8.8#53"))
        XCTAssertTrue(NetworkDNSValidation.isValidStaticDNSEntry("2001:4860:4860::8888"))
        XCTAssertFalse(NetworkDNSValidation.isValidStaticDNSEntry("127.0.0.1"))
        XCTAssertFalse(NetworkDNSValidation.isValidStaticDNSEntry("8.8.8.8#70000"))

        XCTAssertNil(NetworkDNSValidation.validateControlDFreeID("x-oisd"))
        XCTAssertNotNil(NetworkDNSValidation.validateControlDFreeID("p"))
        XCTAssertNil(NetworkDNSValidation.validateControlDPremiumID("abc12345"))
        XCTAssertNotNil(NetworkDNSValidation.validateControlDPremiumID("abc-123"))

        XCTAssertNil(NetworkDNSValidation.validateNextDNSID("device-abcdef"))
        XCTAssertNotNil(NetworkDNSValidation.validateNextDNSID("ab"))

        XCTAssertNil(NetworkDNSValidation.validateEncryptedServerAddress("tls://1.1.1.1:853", protocolName: "dot"))
        XCTAssertNil(NetworkDNSValidation.validateEncryptedServerAddress("tls://dns.quad9.net:60000", protocolName: "dot"))
        XCTAssertNil(NetworkDNSValidation.validateEncryptedServerAddress("https://dns.google:65529/dns-query", protocolName: "doh"))
        XCTAssertNil(NetworkDNSValidation.validateEncryptedServerAddress("quic://dns.adguard-dns.com:65535", protocolName: "doq"))
        XCTAssertNotNil(NetworkDNSValidation.validateEncryptedServerAddress("tls://dns.quad9.net:65536", protocolName: "dot"))
        XCTAssertNotNil(NetworkDNSValidation.validateEncryptedServerAddress("tls://dns.quad9.net:0", protocolName: "dot"))
        XCTAssertNil(NetworkDNSValidation.validateEncryptedServerAddress("https://dns.google/dns-query", protocolName: "doh"))
        XCTAssertNil(NetworkDNSValidation.validateEncryptedServerAddress("quic://dns.adguard-dns.com", protocolName: "doq"))
        XCTAssertNil(NetworkDNSValidation.validateEncryptedServerAddress("sdns://AgcAAAAAAAAABzEuMC4wLjE", protocolName: "dnscrypt"))
        XCTAssertNotNil(NetworkDNSValidation.validateEncryptedServerAddress("https://dns.google/dns-query", protocolName: "dot"))

        XCTAssertEqual(
            NetworkDNSValidation.invalidHostLineNumbers(in: "127.0.0.1 localhost\n\ninvalidline\n::1 ip6-localhost\n999.1.1.1 bad"),
            [3, 5]
        )
    }

    // MARK: - ViewModel Integration Tests (`M2MockURLProtocol`)

    func testViewModelLoadAndSaveVLANAndStaticBind() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "system.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                    "system": ["mode": 0, "lan_ip": "192.168.8.1"],
                    "service": [],
                    "vpnclient_status": [],
                    "network": [["interface": "wan", "online": true, "up": true]]
                ])
            case "vlan_subnet.get_subnets":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"""
                {
                  "subnets": [
                    {
                      "netmask": "255.255.255.0",
                      "isolate": false,
                      "ip": "192.168.8.1",
                      "leasetime": "12h",
                      "display_name": "main",
                      "wan_access_mode": 0,
                      "enabled": true,
                      "network": "lan",
                      "ifaces": [],
                      "dhcp_start_ip": "192.168.8.100",
                      "lpr": [],
                      "dns": [],
                      "name": "main",
                      "vlan_id": 1,
                      "dhcp_end_ip": "192.168.8.249",
                      "dhcp_enable": true,
                      "gateway": ""
                    }
                  ],
                  "vlan_port_bindings": [{ "vlan_id": 1, "bind_ports": ["secondwan"] }],
                  "bindable_ports": [{ "name": "secondwan", "silk": "LAN" }]
                }
                """#)
            case "vlan_subnet.get_wan_info":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"wan_info":[]}"#)
            case "vlan_subnet.get_static_bind_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"static_bind_list":[{"mac":"AA:BB:CC:DD:EE:01","ip":"192.168.8.50","hostname":"nas","name":"NAS"}]}"#)
            case "clients.get_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"clients":[]}"#)
            case "network.get_recommended_ip":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"ip":"192.168.11.1"}"#)
            case "vlan_subnet.set_fixed_subnet",
                 "vlan_subnet.add_custom_subnet",
                 "vlan_subnet.update_custom_subnet",
                 "vlan_subnet.remove_custom_subnet",
                 "vlan_subnet.add_static_bind",
                 "vlan_subnet.set_static_bind",
                 "vlan_subnet.remove_static_bind":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [String: Any]())
            default:
                return try M2MockURLProtocol.rpcError(id: call.id, code: -32601, message: "Method not found")
            }
        }

        let vm = NetworkF29ViewModel(rpcClient: client, toastManager: ToastManager())
        await vm.loadVLANData(systemInfo: nil)

        XCTAssertTrue(vm.hasLoadedVLAN)
        XCTAssertEqual(vm.subnets.count, 1)
        XCTAssertEqual(vm.staticBindList.count, 1)
        XCTAssertEqual(vm.staticBindList.first?.ip, "192.168.8.50")

        let recIP = await vm.fetchRecommendedIP()
        XCTAssertEqual(recIP, "192.168.11.1")

        let saveFixedOK = await vm.saveFixedSubnet(NetworkSetFixedSubnetParams(
            displayName: "main",
            ip: "192.168.8.1",
            gateway: "",
            netmask: "255.255.255.0",
            dhcpEnable: true,
            leasetime: "12h",
            isolate: false,
            dns: [],
            lpr: [],
            dhcpStartIP: "192.168.8.100",
            dhcpEndIP: "192.168.8.249",
            bindPorts: ["secondwan"],
            enabled: nil,
            vlanID: nil,
            transferEnable: nil,
            wanAccessMode: nil
        ))
        XCTAssertTrue(saveFixedOK)
        XCTAssertEqual(recorder.calls(for: "vlan_subnet.set_fixed_subnet").first?.timeoutInterval, 60)

        let addBindOK = await vm.addStaticBind(mac: "aa-bb-cc-dd-ee-02", ip: "192.168.8.51", hostname: "printer", name: "Printer")
        XCTAssertTrue(addBindOK)
        let bindJSON = try XCTUnwrap(recorder.calls(for: "vlan_subnet.add_static_bind").first?.paramsJSONObject())
        XCTAssertEqual(bindJSON["mac"] as? String, "AA:BB:CC:DD:EE:02")
        XCTAssertEqual(bindJSON["display_name"] as? String, "main")
    }

    func testViewModelLoadAndSaveDNSAndCancellationGuard() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "system.get_status":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"""
                {
                  "system": { "mode": 0 },
                  "service": [{ "name": "adguard", "status": 1 }],
                  "vpnclient_status": [],
                  "network": []
                }
                """#)
            case "dns.get_config":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"""
                {
                  "manual_enable": false,
                  "force_dns": false,
                  "controld_id": "",
                  "nextdns_id": "",
                  "provider": "",
                  "mode": "auto",
                  "manual_list": [],
                  "controld_type": 1,
                  "proto": "",
                  "proto_manual": "",
                  "manual_type": "manual",
                  "proxy_list": [],
                  "servers_list": [],
                  "secure_manual_list": [],
                  "override_vpn": true,
                  "manual_local_dns": false,
                  "rebind_protection": false
                }
                """#)
            case "dns.get_info":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"[{"provider":"controld","sup_proto":["dot","doh","doq"],"server_list":[]}]"#)
            case "dns.get_wan_config":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"wan_dns":[{"interface":"wan","dns":["192.168.1.1"]}]}"#)
            case "dns.get_vpn_dns":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"vpn_dns":[]}"#)
            case "dns.get_host":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"content":"127.0.0.1 localhost"}"#)
            case "adguardhome.get_config":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"enabled":true,"dns":["9.9.9.9"],"dns_enabled":true,"override_vpn":true}"#)
            case "dns.set_config", "dns.set_host":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [String: Any]())
            default:
                return try M2MockURLProtocol.rpcError(id: call.id, code: -32601, message: "Method not found")
            }
        }

        let vm = NetworkF29ViewModel(rpcClient: client, toastManager: ToastManager())
        await vm.loadDNSData(systemInfo: nil)

        XCTAssertTrue(vm.hasLoadedDNS)
        XCTAssertEqual(vm.dnsProviders.count, 1)
        XCTAssertEqual(vm.wanDNSList.first?.dns, ["192.168.1.1"])
        XCTAssertEqual(vm.adGuardConfig?.dns, ["9.9.9.9"])
        XCTAssertEqual(recorder.calls(for: "dns.get_info").first?.timeoutInterval, 20)

        let saveOptOK = await vm.saveDNSOptions(rebindProtection: true, forceDNS: true)
        XCTAssertTrue(saveOptOK)
        XCTAssertEqual(recorder.calls(for: "dns.set_config").first?.timeoutInterval, 30)

        let saveHostsOK = await vm.saveDNSHosts("127.0.0.1 localhost\n192.168.8.10 nas.local")
        XCTAssertTrue(saveHostsOK)
        XCTAssertEqual(vm.hostsContent, "127.0.0.1 localhost\n192.168.8.10 nas.local")

        // Cancellation / generation guard test
        NetworkF29AsyncDelayURLProtocol.setHandler { request in
            let call = try M2MockURLProtocol.parseRPCCall(from: request)
            switch call.topLevelMethod {
            case "challenge":
                return (0, try M2MockURLProtocol.jsonResult(
                    id: call.id,
                    result: ["alg": 1, "salt": "12345678", "hash-method": "sha256", "nonce": "nonce123"]
                ))
            case "login":
                return (0, try M2MockURLProtocol.jsonResult(id: call.id, result: ["sid": "sid-delay"]))
            default:
                if call.routeKey == "vlan_subnet.get_subnets" {
                    return (0.25, M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"subnets":[],"vlan_port_bindings":[],"bindable_ports":[]}"#))
                }
                return (0, try M2MockURLProtocol.jsonResult(id: call.id, result: [String: Any]()))
            }
        }
        let delayConfig = URLSessionConfiguration.ephemeral
        delayConfig.protocolClasses = [NetworkF29AsyncDelayURLProtocol.self]
        let delayClient = RPCClient(session: URLSession(configuration: delayConfig))
        try await delayClient.login(credentials: RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword"))

        let cancelVM = NetworkF29ViewModel(rpcClient: delayClient, toastManager: ToastManager())
        let task = Task {
            await cancelVM.loadVLANData(systemInfo: nil)
        }
        try? await Task.sleep(for: .milliseconds(50))
        task.cancel()
        await task.value

        XCTAssertNil(cancelVM.vlanErrorMessage)
        XCTAssertFalse(cancelVM.isLoadingVLAN)
    }

    func testLoadStaticIPReservationOnNonVLANUsesLanModuleAndHydratesMainSubnetConfig() async throws {
        // Decoder handles both `res`-wrapped and flat `lan.get_config` shapes
        let wrapped = try JSONDecoder().decode(
            NetworkLANMainConfigResponse.self,
            from: Data(#"{"res":[{"type":"guest","ip":"192.168.9.1","mask":"255.255.255.0"},{"type":"lan","ip":"192.168.8.1","mask":"255.255.255.0"}]}"#.utf8)
        )
        XCTAssertEqual(wrapped.ip, "192.168.8.1")
        XCTAssertEqual(wrapped.netmask, "255.255.255.0")

        let flat = try JSONDecoder().decode(
            NetworkLANMainConfigResponse.self,
            from: Data(#"{"ip":"10.0.0.1","netmask":"255.255.255.0"}"#.utf8)
        )
        XCTAssertEqual(flat.ip, "10.0.0.1")
        XCTAssertEqual(flat.netmask, "255.255.255.0")

        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "system.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                    "system": ["mode": 0],
                    "service": [],
                    "vpnclient_status": [],
                    "network": []
                ])
            case "lan.get_static_bind_list":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                    "static_bind_list": [
                        ["mac": "AA:BB:CC:DD:EE:01", "ip": "192.168.8.100", "hostname": "nas", "name": "NAS"]
                    ]
                ])
            case "lan.get_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                    "res": [
                        ["type": "lan", "ip": "192.168.8.1", "mask": "255.255.255.0"]
                    ]
                ])
            case "clients.get_list":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["clients": []])
            default:
                XCTFail("Unexpected RPC call on non-VLAN router: \(call.routeKey)")
                return try M2MockURLProtocol.rpcError(id: call.id, code: -32601, message: "Method not found")
            }
        }

        let vm = NetworkF29ViewModel(rpcClient: client, toastManager: ToastManager())
        let nonVLANInfo = SystemInfoResponse(
            model: "custom-novlan",
            hardwareFeature: HardwareFeature(novlan: true)
        )

        await vm.loadStaticIPReservationData(systemInfo: nonVLANInfo, isBackgroundRefresh: false)

        XCTAssertTrue(vm.hasLoadedStaticBind)
        XCTAssertEqual(vm.staticBindList.count, 1)
        XCTAssertEqual(vm.effectiveMainRouterIP, "192.168.8.1")
        XCTAssertEqual(vm.effectiveMainNetmask, "255.255.255.0")
        XCTAssertFalse(recorder.calls(for: "lan.get_static_bind_list").isEmpty)
        XCTAssertFalse(recorder.calls(for: "lan.get_config").isEmpty)
        XCTAssertTrue(recorder.calls(for: "vlan_subnet.get_subnets").isEmpty)

        // Out-of-subnet IP is now caught on non-VLAN routers
        let outOfRangeError = NetworkVLANHelpers.validateStaticBindDraft(
            mac: "AA:BB:CC:DD:EE:02",
            ip: "192.168.99.50",
            hostname: "printer",
            name: "Printer",
            routerIP: vm.effectiveMainRouterIP ?? "",
            netmask: vm.effectiveMainNetmask ?? "",
            existingEntries: vm.staticBindList,
            isEditing: false
        )
        XCTAssertNotNil(outOfRangeError)
    }
}

private final class NetworkF29AsyncDelayURLProtocol: URLProtocol, @unchecked Sendable {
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
