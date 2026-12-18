import XCTest
@testable import GL_iNetX

@MainActor
final class NetworkF210Tests: XCTestCase {
    override func tearDown() {
        M2MockURLProtocol.reset()
        NetworkF210AsyncDelayURLProtocol.reset()
        super.tearDown()
    }

    // MARK: - Verbatim Live MT3600BE Decoding & Quirk Tests

    func testDecodeVerbatimLiveEthernetPortsConfigAndStatusAndMerge() throws {
        let configRaw = #"""
        {
          "ports": [
            {
              "name": "wan",
              "mode": "wan",
              "default_mode": "wan",
              "silk": "WAN",
              "port_orientation": "up",
              "port_group": "2",
              "support_wan": "1",
              "macaddr": {
                "mode": "default",
                "macaddr": "94:83:c4:f4:cc:6a",
                "defmacaddr": "94:83:c4:f4:cc:6a"
              }
            },
            {
              "name": "secondwan",
              "mode": "lan",
              "default_mode": "lan",
              "silk": "LAN",
              "port_orientation": "up",
              "port_group": "3",
              "support_wan": "1",
              "macaddr": {
                "mode": "default",
                "macaddr": "94:83:c4:f4:cc:6d",
                "defmacaddr": "94:83:c4:f4:cc:6d"
              }
            }
          ]
        }
        """#
        let statusRaw = #"""
        {
          "ports": [
            { "speed": 1000, "mode": "wan", "name": "wan", "duplex": "full" },
            { "pvid": 1, "mode": "lan", "name": "secondwan", "vlan_mode": "Standard" }
          ]
        }
        """#

        let cfg = try JSONDecoder().decode(NetworkEthernetPortsConfigResponse.self, from: Data(configRaw.utf8))
        let st = try JSONDecoder().decode(NetworkEthernetPortsStatusResponse.self, from: Data(statusRaw.utf8))
        let merged = NetworkEthernetPortMerged.merge(configs: cfg.ports, statuses: st.ports)

        XCTAssertEqual(merged.count, 2)
        XCTAssertEqual(merged[0].name, "wan")
        XCTAssertTrue(merged[0].isWANMode)
        XCTAssertTrue(merged[0].isLinkUp)
        XCTAssertEqual(merged[0].negotiatedRateText, L10n.Network.Mode.mbpsFullDuplex(1000))
        XCTAssertNil(merged[0].pvid)
        XCTAssertNil(merged[0].vlanMode)
        XCTAssertEqual(merged[0].macaddr?.effectiveDisplayMAC, "94:83:C4:F4:CC:6A")

        XCTAssertEqual(merged[1].name, "secondwan")
        XCTAssertFalse(merged[1].isWANMode)
        XCTAssertFalse(merged[1].isLinkUp)
        XCTAssertEqual(merged[1].negotiatedRateText, "--")
        XCTAssertEqual(merged[1].pvid, 1)
        XCTAssertEqual(merged[1].resolvedLANVLANMode, .standard)
    }

    func testDecodeVerbatimLiveFirewallDMZAndZonesAndPortForwards() throws {
        let dmzDisabled = #"{"enabled": false}"#
        let decodedDMZ = try JSONDecoder().decode(NetworkFirewallDMZConfig.self, from: Data(dmzDisabled.utf8))
        XCTAssertFalse(decodedDMZ.enabled)
        XCTAssertNil(decodedDMZ.destIP)
        XCTAssertNil(decodedDMZ.priority)

        let zoneListRaw = #"{"internals":["lan","wan","guest"],"externals":["lan","wan","guest"]}"#
        let zones = try JSONDecoder().decode(NetworkFirewallZoneListResponse.self, from: Data(zoneListRaw.utf8))
        XCTAssertEqual(zones.internals, ["lan", "wan", "guest"])
        XCTAssertFalse(zones.internals.contains("iot"))

        let forwardsRaw = #"""
        {
          "res": [
            {
              "id": "cfg01abc",
              "proto": "tcp udp",
              "src": "wan",
              "src_dport": "8080",
              "dest": "lan",
              "dest_ip": "192.168.8.10",
              "dest_port": "80",
              "enabled": true
            }
          ]
        }
        """#
        let forwards = try JSONDecoder().decode(NetworkFirewallPortForwardListResponse.self, from: Data(forwardsRaw.utf8))
        XCTAssertEqual(forwards.res.count, 1)
        XCTAssertNil(forwards.res[0].name)
        XCTAssertEqual(forwards.res[0].displayName, L10n.Network.untitledRule)
        XCTAssertEqual(forwards.res[0].destIP, "192.168.8.10")
    }

    func testDecodeVerbatimLiveACLAndARPAndIPv6Neighbors() throws {
        let aclZonesRaw = #"{"internals":["lan","wan","guest","iot"],"externals":["lan","wan","guest","iot"]}"#
        let aclZones = try JSONDecoder().decode(NetworkACLZoneListResponse.self, from: Data(aclZonesRaw.utf8))
        XCTAssertTrue(aclZones.internals.contains("iot"))
        XCTAssertTrue(aclZones.externals.contains("iot"))

        let aclRulesRaw = #"""
        [
          {
            "enabled": true,
            "proto": "",
            "id": "cfg2292bd",
            "dest_ip": ["192.168.8.0/24"],
            "dest_port": "",
            "src": "wan",
            "name": "all",
            "src_ip": ["192.168.1.0/24"],
            "dest": "lan",
            "family": "ipv4 ipv6",
            "target": "ACCEPT",
            "src_port": ""
          }
        ]
        """#
        let aclRules = try JSONDecoder().decode([NetworkACLRuleItem].self, from: Data(aclRulesRaw.utf8))
        XCTAssertEqual(aclRules.count, 1)
        XCTAssertEqual(aclRules[0].id.stringValue, "cfg2292bd")
        XCTAssertEqual(aclRules[0].resolvedProtocol, .any)
        XCTAssertEqual(aclRules[0].srcIP, ["192.168.1.0/24"])
        XCTAssertEqual(aclRules[0].destIP, ["192.168.8.0/24"])

        let arpRaw = #"""
        {
          "entries": [
            { "mac": "aa:bb:cc:dd:ee:01", "device": "br-lan", "ip": "192.168.8.50" }
          ]
        }
        """#
        let arp = try JSONDecoder().decode(NetworkARPListResponse.self, from: Data(arpRaw.utf8))
        XCTAssertEqual(arp.entries.count, 1)
        XCTAssertNil(arp.entries[0].onlineTime)
        XCTAssertNil(arp.entries[0].name)
        XCTAssertEqual(arp.entries[0].device, "br-lan")
        XCTAssertEqual(arp.entries[0].normalizedMAC, "AA:BB:CC:DD:EE:01")
    }

    func testDecodeVerbatimLiveManagementControlAndSystemRules() throws {
        let localAccessRaw = #"""
        {
          "session_timeout": 300,
          "ssh_port": 22,
          "https_port": 443,
          "luci_redirect_https": false,
          "luci_http_port": 8080,
          "luci_https_port": 8443,
          "redirect_https": true,
          "ssh_enabled": true,
          "http_port": 80
        }
        """#
        let localAccess = try JSONDecoder().decode(NetworkLocalAccessConfig.self, from: Data(localAccessRaw.utf8))
        XCTAssertEqual(localAccess.sessionTimeoutSeconds, 300)
        XCTAssertEqual(localAccess.sessionTimeoutMinutes, 5)
        XCTAssertTrue(localAccess.redirectHTTPS)
        XCTAssertTrue(localAccess.sshEnabled)

        let luci0 = try JSONDecoder().decode(NetworkLuCIStatusResponse.self, from: Data(#"{"status":0}"#.utf8))
        XCTAssertFalse(luci0.isLuCIInstalled)
        let luci2 = try JSONDecoder().decode(NetworkLuCIStatusResponse.self, from: Data(#"{"status":2}"#.utf8))
        XCTAssertTrue(luci2.isLuCIInstalled)

        let wanAccessRaw = #"{"enable_https":true,"enable_ping":true,"enable_ssh":true,"whitelist":[],"enable_whitelist":false}"#
        let wanAccess = try JSONDecoder().decode(NetworkWANAccessConfig.self, from: Data(wanAccessRaw.utf8))
        XCTAssertTrue(wanAccess.enableHTTPS)
        XCTAssertTrue(wanAccess.whitelist.isEmpty)

        let openRulesRaw = #"""
        {
          "res": [
            {
              "gl_prio": "2",
              "id": "cfg2992bd",
              "dest_port": "5353",
              "enabled": true,
              "target": "ACCEPT",
              "src": "wan",
              "proto": "udp"
            },
            {
              "id": "cfg300001",
              "name": "CustomWeb",
              "dest_port": "8443",
              "enabled": true,
              "target": "ACCEPT",
              "src": "wan",
              "proto": "tcp"
            }
          ]
        }
        """#
        let openRules = try JSONDecoder().decode(NetworkFirewallRuleListResponse.self, from: Data(openRulesRaw.utf8))
        XCTAssertEqual(openRules.res.count, 2)
        XCTAssertNil(openRules.res[0].name)
        XCTAssertEqual(openRules.res[0].glPrio, "2")
        XCTAssertTrue(openRules.res[0].isSystemRule)
        XCTAssertFalse(openRules.res[1].isSystemRule)
        XCTAssertEqual(openRules.res[1].displayName, "CustomWeb")
    }

    // MARK: - Encoding Contract Tests

    func testEncodingContractsForEthernetACLAndDMZ() throws {
        // ACL non-TCP/UDP omits src_port & dest_port
        let aclICMP = NetworkACLAddRuleParams(
            name: "BlockICMP",
            family: "ipv4",
            proto: "icmp",
            src: "wan",
            srcIP: [""],
            srcPort: "22",
            dest: "lan",
            destIP: ["192.168.8.0/24"],
            destPort: "80",
            target: "DROP",
            enabled: true
        )
        let icmpObj = try XCTUnwrap(JSONSerialization.jsonObject(with: try JSONEncoder().encode(aclICMP)) as? [String: Any])
        XCTAssertNil(icmpObj["src_port"])
        XCTAssertNil(icmpObj["dest_port"])

        // ACL TCP includes src_port & dest_port
        let aclTCP = NetworkACLAddRuleParams(
            name: "AllowHTTPS",
            family: "ipv4 ipv6",
            proto: "tcp",
            src: "lan",
            srcIP: [""],
            srcPort: "",
            dest: "wan",
            destIP: [""],
            destPort: "443",
            target: "ACCEPT",
            enabled: true
        )
        let tcpObj = try XCTUnwrap(JSONSerialization.jsonObject(with: try JSONEncoder().encode(aclTCP)) as? [String: Any])
        XCTAssertEqual(tcpObj["src_port"] as? String, "")
        XCTAssertEqual(tcpObj["dest_port"] as? String, "443")

        // DMZ disabled omits dest_ip & priority
        let dmzOff = NetworkFirewallSetDMZParams(enabled: false, destIP: "192.168.8.50", priority: true)
        let dmzObj = try XCTUnwrap(JSONSerialization.jsonObject(with: try JSONEncoder().encode(dmzOff)) as? [String: Any])
        XCTAssertEqual(dmzObj["enabled"] as? Bool, false)
        XCTAssertNil(dmzObj["dest_ip"])
        XCTAssertNil(dmzObj["priority"])

        // Ethernet WAN random MAC encodes update & period
        let wanRandom = NetworkEthernetSetPortConfigParams(
            name: "wan",
            mode: "wan",
            macaddr: NetworkEthernetSetPortMACPayload(mode: "random", macaddr: "94:83:C4:F4:CC:6A", update: "time", period: 7 * 24),
            vlanMode: nil,
            pvid: nil,
            trunkTag: nil
        )
        let wanObj = try XCTUnwrap(JSONSerialization.jsonObject(with: try JSONEncoder().encode(wanRandom)) as? [String: Any])
        let macDict = try XCTUnwrap(wanObj["macaddr"] as? [String: Any])
        XCTAssertEqual(macDict["update"] as? String, "time")
        XCTAssertEqual(macDict["period"] as? Int, 168)
        XCTAssertNil(wanObj["vlan_mode"])

        // Ethernet LAN Multiple VLANs encodes vlan_mode, pvid, trunk_tag
        let lanMulti = NetworkEthernetSetPortConfigParams(
            name: "secondwan",
            mode: "lan",
            macaddr: nil,
            vlanMode: "Multiple VLANs",
            pvid: 0,
            trunkTag: [1, 9]
        )
        let lanObj = try XCTUnwrap(JSONSerialization.jsonObject(with: try JSONEncoder().encode(lanMulti)) as? [String: Any])
        XCTAssertEqual(lanObj["vlan_mode"] as? String, "Multiple VLANs")
        XCTAssertEqual(lanObj["pvid"] as? Int, 0)
        XCTAssertEqual(lanObj["trunk_tag"] as? [Int], [1, 9])
        XCTAssertNil(lanObj["macaddr"])
    }

    // MARK: - Error Mapping Tests

    func testEthernetPortAndLocalAccessErrorMapping() {
        let errMinus3 = NetworkF210ErrorMapper.mapEthernetPortError(RPCError.apiError(code: -3, message: "unplug"))
        XCTAssertTrue(errMinus3.contains("-3"))

        let err20015014 = NetworkF210ErrorMapper.mapEthernetPortError(RPCError.apiError(code: 20015014, message: "max wan"))
        XCTAssertTrue(err20015014.contains("20015014"))

        let err20014007 = NetworkF210ErrorMapper.mapEthernetPortError(RPCError.apiError(code: 20014007, message: "tap-s2s"))
        XCTAssertTrue(err20014007.contains("20014007"))

        // Local access -3 disambiguation
        let errSSH = NetworkF210ErrorMapper.mapLocalAccessError(RPCError.apiError(code: -3, message: "port occupied by ssh"))
        XCTAssertTrue(errSSH.contains("SSH"))

        let errLuCIHTTPS = NetworkF210ErrorMapper.mapLocalAccessError(RPCError.apiError(code: -3, message: "luci https port conflict"))
        XCTAssertTrue(errLuCIHTTPS.contains("LuCI HTTPS"))

        let errLuCIHTTP = NetworkF210ErrorMapper.mapLocalAccessError(RPCError.apiError(code: -3, message: "uhttpd conflict"))
        XCTAssertTrue(errLuCIHTTP.contains("LuCI HTTP"))

        let errWeakPwd = NetworkF210ErrorMapper.mapLocalAccessError(RPCError.apiError(code: -4, message: "weak password"))
        XCTAssertTrue(errWeakPwd.contains("-4"))
    }

    // MARK: - Validation Edge Case Tests

    func testEthernetPortValidationRules() {
        let wan1 = NetworkEthernetPortMerged(name: "wan", mode: "wan", defaultMode: "wan", silk: "WAN", portOrientation: nil, portGroup: nil, supportWan: "1", macaddr: NetworkEthernetMacConfig(), speed: 1000, duplex: "full", pvid: nil, vlanMode: nil, trunkTag: nil, sfpOnline: nil, sfpDisplaySpeed: nil)
        let wan2 = NetworkEthernetPortMerged(name: "secondwan", mode: "wan", defaultMode: "lan", silk: "LAN1", portOrientation: nil, portGroup: nil, supportWan: "1", macaddr: NetworkEthernetMacConfig(), speed: 1000, duplex: "full", pvid: nil, vlanMode: nil, trunkTag: nil, sfpOnline: nil, sfpDisplaySpeed: nil)
        let lan3 = NetworkEthernetPortMerged(name: "lan3", mode: "lan", defaultMode: "lan", silk: "LAN2", portOrientation: nil, portGroup: nil, supportWan: "1", macaddr: NetworkEthernetMacConfig(), speed: nil, duplex: nil, pvid: 1, vlanMode: "Standard", trunkTag: nil, sfpOnline: nil, sfpDisplaySpeed: nil)

        // Max 2 WAN ports
        XCTAssertNotNil(NetworkF210Validation.validateEthernetPortSave(
            port: lan3,
            allPorts: [wan1, wan2, lan3],
            targetMode: .wan,
            macMode: .default,
            cloneMAC: "",
            autoUpdateMAC: false,
            updateDays: 7,
            lanVLANMode: .standard,
            pvid: 1,
            trunkTags: [],
            supportsVLAN: true
        ))

        // Multicast clone MAC rejected; unicast accepted
        XCTAssertNotNil(NetworkF210Validation.validateEthernetPortSave(
            port: wan1,
            allPorts: [wan1, lan3],
            targetMode: .wan,
            macMode: .clone,
            cloneMAC: "01:00:5E:00:00:01",
            autoUpdateMAC: false,
            updateDays: 7,
            lanVLANMode: .standard,
            pvid: 1,
            trunkTags: [],
            supportsVLAN: true
        ))
        XCTAssertNil(NetworkF210Validation.validateEthernetPortSave(
            port: wan1,
            allPorts: [wan1, lan3],
            targetMode: .wan,
            macMode: .clone,
            cloneMAC: "AA:BB:CC:DD:EE:FF",
            autoUpdateMAC: false,
            updateDays: 7,
            lanVLANMode: .standard,
            pvid: 1,
            trunkTags: [],
            supportsVLAN: true
        ))

        // PVID 0 disallowed in Standard, allowed in Multiple VLANs when trunk non-empty & excludes PVID
        XCTAssertNotNil(NetworkF210Validation.validateEthernetPortSave(
            port: lan3,
            allPorts: [wan1, lan3],
            targetMode: .lan,
            macMode: .default,
            cloneMAC: "",
            autoUpdateMAC: false,
            updateDays: 7,
            lanVLANMode: .standard,
            pvid: 0,
            trunkTags: [],
            supportsVLAN: true
        ))
        XCTAssertNotNil(NetworkF210Validation.validateEthernetPortSave(
            port: lan3,
            allPorts: [wan1, lan3],
            targetMode: .lan,
            macMode: .default,
            cloneMAC: "",
            autoUpdateMAC: false,
            updateDays: 7,
            lanVLANMode: .multipleVLANs,
            pvid: 1,
            trunkTags: [1, 9],
            supportsVLAN: true
        ))
        XCTAssertNil(NetworkF210Validation.validateEthernetPortSave(
            port: lan3,
            allPorts: [wan1, lan3],
            targetMode: .lan,
            macMode: .default,
            cloneMAC: "",
            autoUpdateMAC: false,
            updateDays: 7,
            lanVLANMode: .multipleVLANs,
            pvid: 0,
            trunkTags: [1, 9],
            supportsVLAN: true
        ))
    }

    func testDMZAndPortForwardValidationRules() {
        // DMZ dest_ip != lan_ip
        XCTAssertNotNil(NetworkF210Validation.validateDMZ(enabled: true, destIP: "192.168.8.1", lanIP: "192.168.8.1"))
        XCTAssertNil(NetworkF210Validation.validateDMZ(enabled: true, destIP: "192.168.8.50", lanIP: "192.168.8.1"))

        // Port forward: span <= 99, equal span, name != DMZ, single src cannot map to range dest
        XCTAssertNil(NetworkF210Validation.validatePortForwardDraft(
            name: "GameRange",
            srcZone: "wan",
            srcDport: "8000-8099",
            destZone: "lan",
            destIP: "192.168.8.50",
            destPort: "9000-9099"
        ))
        XCTAssertNotNil(NetworkF210Validation.validatePortForwardDraft(
            name: "TooWide",
            srcZone: "wan",
            srcDport: "8000-8100",
            destZone: "lan",
            destIP: "192.168.8.50",
            destPort: "9000-9100"
        ))
        XCTAssertNotNil(NetworkF210Validation.validatePortForwardDraft(
            name: "MismatchedSpan",
            srcZone: "wan",
            srcDport: "8000-8010",
            destZone: "lan",
            destIP: "192.168.8.50",
            destPort: "9000-9005"
        ))
        XCTAssertNotNil(NetworkF210Validation.validatePortForwardDraft(
            name: "SingleToRange",
            srcZone: "wan",
            srcDport: "80",
            destZone: "lan",
            destIP: "192.168.8.50",
            destPort: "8000-8002"
        ))
        XCTAssertNotNil(NetworkF210Validation.validatePortForwardDraft(
            name: "DMZ",
            srcZone: "wan",
            srcDport: "80",
            destZone: "lan",
            destIP: "192.168.8.50",
            destPort: "80"
        ))
    }

    func testACLAndManagementControlValidationRules() {
        // UTF-8 byte length (10 CJK chars = 30 bytes OK; 11 CJK chars = 33 bytes rejected)
        let okCJKName = String(repeating: "测", count: 10)
        let tooLongCJKName = String(repeating: "测", count: 11)
        XCTAssertNil(NetworkF210Validation.validateACLDraft(
            name: okCJKName,
            family: .ipv4,
            proto: .tcp,
            srcZone: "lan",
            srcIPs: ["192.168.8.0/24"],
            srcPort: "",
            destZone: "wan",
            destIPs: [""],
            destPort: "443",
            existingRules: [],
            editingRuleID: nil
        ))
        XCTAssertNotNil(NetworkF210Validation.validateACLDraft(
            name: tooLongCJKName,
            family: .ipv4,
            proto: .tcp,
            srcZone: "lan",
            srcIPs: ["192.168.8.0/24"],
            srcPort: "",
            destZone: "wan",
            destIPs: [""],
            destPort: "443",
            existingRules: [],
            editingRuleID: nil
        ))

        // Family mismatch rejected
        XCTAssertNotNil(NetworkF210Validation.validateACLDraft(
            name: "IPv6InIPv4",
            family: .ipv4,
            proto: .any,
            srcZone: "lan",
            srcIPs: ["fd00::1/64"],
            srcPort: "",
            destZone: "wan",
            destIPs: [""],
            destPort: "",
            existingRules: [],
            editingRuleID: nil
        ))

        // 0.0.0.0/0 accepted in IPv4 and IPv4/IPv6 ACL rules; empty name allowed on open port drafts
        XCTAssertTrue(NetworkF210Validation.isValidACLAddress("0.0.0.0/0", family: .ipv4))
        XCTAssertTrue(NetworkF210Validation.isValidACLAddress("0.0.0.0/0", family: .ipv4AndIPv6))
        XCTAssertNil(NetworkF210Validation.validateOpenPortDraft(name: "", destPort: "5353"))

        // Generated random MAC is valid locally-administered unicast
        let randomMAC = NetworkF210Validation.generateRandomUnicastMAC()
        XCTAssertTrue(NetworkValidation.isValidUnicastDeviceMAC(randomMAC))
        XCTAssertTrue(ClientsValidation.isRandomMAC(randomMAC))

        // Management Control: browser-restricted ports blocked on HTTP/HTTPS/LuCI, distinct 5 ports
        XCTAssertEqual(NetworkF210Validation.browserRestrictedPorts.count, 80)
        XCTAssertNotNil(NetworkF210Validation.validateLocalAccessPorts(
            httpPort: 6697,
            httpsPort: 443,
            luciHTTPPort: 8080,
            luciHTTPSPort: 8443,
            sshPort: 22,
            sessionTimeoutMinutes: 5,
            isLuCIInstalled: true
        ))
        XCTAssertNotNil(NetworkF210Validation.validateLocalAccessPorts(
            httpPort: 80,
            httpsPort: 443,
            luciHTTPPort: 8080,
            luciHTTPSPort: 443,
            sshPort: 22,
            sessionTimeoutMinutes: 5,
            isLuCIInstalled: true
        ))
        XCTAssertNil(NetworkF210Validation.validateLocalAccessPorts(
            httpPort: 80,
            httpsPort: 443,
            luciHTTPPort: 8080,
            luciHTTPSPort: 8443,
            sshPort: 22,
            sessionTimeoutMinutes: 15,
            isLuCIInstalled: true
        ))
    }

    // MARK: - ViewModel End-to-End & Cancellation Guard Tests

    func testViewModelLoadSaveAndTimeoutsAcrossF210Domains() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "system.get_status":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"""
                {
                  "system": { "mode": 0, "lan_ip": "192.168.8.1" },
                  "service": [],
                  "vpnclient_status": [],
                  "network": [{ "interface": "wan", "online": true, "up": true }]
                }
                """#)
            case "cable.get_ports_config":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"""
                {
                  "ports": [
                    { "name": "wan", "mode": "wan", "silk": "WAN", "support_wan": "1", "macaddr": { "mode": "default", "macaddr": "94:83:c4:f4:cc:6a", "defmacaddr": "94:83:c4:f4:cc:6a" } }
                  ]
                }
                """#)
            case "cable.get_ports_status":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"ports":[{"name":"wan","mode":"wan","speed":1000,"duplex":"full"}]}"#)
            case "vlan_subnet.get_subnets":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"subnets":[],"vlan_port_bindings":[],"bindable_ports":[]}"#)
            case "clients.get_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"clients":[]}"#)
            case "cable.set_port_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [String: Any]())
            case "firewall.get_dmz":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"enabled":false}"#)
            case "firewall.get_zone_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"internals":["lan","wan","guest"],"externals":["lan","wan","guest"]}"#)
            case "firewall.get_port_forward_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"res":[]}"#)
            case "network.get_arp_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"entries":[{"mac":"aa:bb:cc:dd:ee:01","device":"br-lan","ip":"192.168.8.50"}]}"#)
            case "network.get_ipv6_neigh_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"entries":[{"mac":"aa:bb:cc:dd:ee:01","device":"br-lan","ip":"fe80::1"}]}"#)
            case "firewall.set_dmz", "firewall.set_port_forward", "firewall.remove_port_forward", "firewall.order_port_forward":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [String: Any]())
            case "firewall.add_port_forward", "firewall.add_rule":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"id":"cfg1001"}"#)
            case "firewall.get_acl_zone_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"internals":["lan","wan","guest","iot"],"externals":["lan","wan","guest","iot"]}"#)
            case "firewall.get_acl_rule_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"[]"#)
            case "firewall.add_acl_rule", "firewall.edit_acl_rule", "firewall.delete_acl_rule", "firewall.order_acl_rule":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [String: Any]())
            case "local-access.get_config":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"session_timeout":300,"ssh_port":22,"https_port":443,"luci_redirect_https":false,"luci_http_port":8080,"luci_https_port":8443,"redirect_https":true,"ssh_enabled":true,"http_port":80}"#)
            case "local-access.set_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [String: Any]())
            case "luci.get_status":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"status":2}"#)
            case "firewall.get_wan_access":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"enable_https":true,"enable_ping":true,"enable_ssh":true,"whitelist":[],"enable_whitelist":false}"#)
            case "firewall.set_wan_access", "firewall.set_rule", "firewall.remove_rule":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [String: Any]())
            case "firewall.get_rule_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"res":[{"gl_prio":"2","id":"cfg2992bd","dest_port":"5353","enabled":true,"target":"ACCEPT","src":"wan","proto":"udp"}]}"#)
            default:
                return try M2MockURLProtocol.rpcError(id: call.id, code: -32601, message: "Method not found")
            }
        }

        let vm = NetworkF210ViewModel(rpcClient: client, toastManager: ToastManager())

        // 1. Ethernet Ports
        await vm.loadEthernetPortsData(systemInfo: nil)
        XCTAssertTrue(vm.hasLoadedEthernet)
        XCTAssertEqual(vm.ethernetPorts.count, 1)
        let portSaveOK = await vm.saveEthernetPortConfig(NetworkEthernetSetPortConfigParams(
            name: "wan",
            mode: "wan",
            macaddr: NetworkEthernetSetPortMACPayload(mode: "default", macaddr: "94:83:C4:F4:CC:6A", update: nil, period: nil),
            vlanMode: nil,
            pvid: nil,
            trunkTag: nil
        ))
        XCTAssertTrue(portSaveOK)
        XCTAssertEqual(recorder.calls(for: "cable.set_port_config").first?.timeoutInterval, 60)

        // 2. Firewall & DMZ
        await vm.loadFirewallData(systemInfo: nil)
        XCTAssertTrue(vm.hasLoadedFirewall)
        XCTAssertEqual(vm.arpEntries.count, 1)
        let saveDMZOK = await vm.saveDMZ(enabled: true, destIP: "192.168.8.50", priority: true)
        XCTAssertTrue(saveDMZOK)
        XCTAssertEqual(recorder.calls(for: "firewall.set_dmz").first?.timeoutInterval, 30)
        let addPFOK = await vm.addPortForward(NetworkFirewallAddPortForwardParams(
            name: "Web",
            proto: "tcp",
            dest: "lan",
            destIP: "192.168.8.50",
            destPort: "80",
            src: "wan",
            srcDport: "8080",
            enabled: true
        ))
        XCTAssertTrue(addPFOK)
        XCTAssertEqual(recorder.calls(for: "firewall.add_port_forward").first?.timeoutInterval, 30)

        // 3. ACL
        await vm.loadACLData(systemInfo: nil)
        XCTAssertTrue(vm.hasLoadedACL)
        XCTAssertEqual(vm.ipv6NeighEntries.first?.ip, "fe80::1")
        let addACLOK = await vm.addACLRule(NetworkACLAddRuleParams(
            name: "AllowSSH",
            family: "ipv4",
            proto: "tcp",
            src: "lan",
            srcIP: ["192.168.8.0/24"],
            srcPort: "",
            dest: "wan",
            destIP: [""],
            destPort: "22",
            target: "ACCEPT",
            enabled: true
        ))
        XCTAssertTrue(addACLOK)
        XCTAssertEqual(recorder.calls(for: "firewall.add_acl_rule").first?.timeoutInterval, 30)

        // 4. Open Ports & Management Control
        await vm.loadOpenPortsData(systemInfo: nil)
        XCTAssertTrue(vm.hasLoadedOpenPorts)
        XCTAssertEqual(vm.openPortRules.first?.glPrio, "2")

        await vm.loadManagementControlData(systemInfo: nil)
        XCTAssertTrue(vm.hasLoadedManagement)
        XCTAssertTrue(vm.luciStatus.isLuCIInstalled)
        XCTAssertEqual(vm.openPortRules.first?.glPrio, "2")
        let saveLocalOK = await vm.saveLocalAccessConfig(NetworkLocalAccessSetConfigParams(
            redirectHTTPS: true,
            httpPort: 80,
            httpsPort: 443,
            luciRedirectHTTPS: false,
            luciHTTPPort: 8080,
            luciHTTPSPort: 8443,
            sshPort: 22,
            sessionTimeout: 900,
            sshEnabled: true
        ))
        XCTAssertTrue(saveLocalOK)
        XCTAssertEqual(recorder.calls(for: "local-access.set_config").first?.timeoutInterval, 60)

        // Sub-60s or non-60-multiple session timeouts rejected without RPC call
        let invalidTimeoutTooLow = await vm.saveLocalAccessConfig(NetworkLocalAccessSetConfigParams(
            redirectHTTPS: true,
            httpPort: 80,
            httpsPort: 443,
            luciRedirectHTTPS: false,
            luciHTTPPort: 8080,
            luciHTTPSPort: 8443,
            sshPort: 22,
            sessionTimeout: 30,
            sshEnabled: true
        ))
        XCTAssertFalse(invalidTimeoutTooLow)
        let invalidTimeoutNotMultiple = await vm.saveLocalAccessConfig(NetworkLocalAccessSetConfigParams(
            redirectHTTPS: true,
            httpPort: 80,
            httpsPort: 443,
            luciRedirectHTTPS: false,
            luciHTTPPort: 8080,
            luciHTTPSPort: 8443,
            sshPort: 22,
            sessionTimeout: 90,
            sshEnabled: true
        ))
        XCTAssertFalse(invalidTimeoutNotMultiple)
        XCTAssertEqual(recorder.calls(for: "local-access.set_config").count, 1)

        let orderPFOK = await vm.orderPortForwards(idList: [NetworkFlexibleID("r2"), NetworkFlexibleID("r1")])
        XCTAssertTrue(orderPFOK)
        let removeAllPFOK = await vm.removePortForward(id: nil, removeAll: true)
        XCTAssertTrue(removeAllPFOK)

        let orderACLOK = await vm.orderACLRules(idList: [NetworkFlexibleID("a2"), NetworkFlexibleID("a1")])
        XCTAssertTrue(orderACLOK)
        let deleteAllACLOK = await vm.deleteACLRule(id: nil, deleteAll: true)
        XCTAssertTrue(deleteAllACLOK)

        let saveWANOK = await vm.saveWANAccessConfig(NetworkSetWANAccessParams(
            enableHTTPS: true,
            enablePING: false,
            enableSSH: true,
            enableWhitelist: true,
            whitelist: [NetworkWANAccessWhitelistEntry(ipaddr: "203.0.113.10", name: "Office")]
        ))
        XCTAssertTrue(saveWANOK)
        // set_wan_access refreshes get_rule_list as well
        XCTAssertGreaterThanOrEqual(recorder.calls(for: "firewall.get_rule_list").count, 2)

        // Agent mode skips firewall.get_wan_access
        let agentRecorder = M2RPCCallRecorder()
        let agentClient = try await makeMockRPCClient(recorder: agentRecorder) { call in
            switch call.routeKey {
            case "system.get_status":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"system":{"mode":7},"service":[],"vpnclient_status":[],"network":[]}"#)
            case "local-access.get_config":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"session_timeout":300,"ssh_port":22,"https_port":443,"luci_redirect_https":false,"luci_http_port":8080,"luci_https_port":8443,"redirect_https":false,"ssh_enabled":true,"http_port":80}"#)
            case "luci.get_status":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"status":0}"#)
            case "firewall.get_rule_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"res":[]}"#)
            default:
                return try M2MockURLProtocol.rpcError(id: call.id, code: -32601, message: "Should not be called in agent mode")
            }
        }
        let agentVM = NetworkF210ViewModel(rpcClient: agentClient, toastManager: ToastManager())
        await agentVM.loadManagementControlData(systemInfo: nil)
        XCTAssertTrue(agentVM.isAgentMode)
        XCTAssertTrue(agentVM.hasLoadedManagement)
        XCTAssertTrue(agentRecorder.calls(for: "firewall.get_wan_access").isEmpty)

        // 5. Cancellation guard
        NetworkF210AsyncDelayURLProtocol.setHandler { request in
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
                if call.routeKey == "cable.get_ports_config" {
                    return (0.25, M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"ports":[]}"#))
                }
                return (0, try M2MockURLProtocol.jsonResult(id: call.id, result: [String: Any]()))
            }
        }
        let delayConfig = URLSessionConfiguration.ephemeral
        delayConfig.protocolClasses = [NetworkF210AsyncDelayURLProtocol.self]
        let delayClient = RPCClient(session: URLSession(configuration: delayConfig))
        try await delayClient.login(credentials: RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword"))

        let cancelVM = NetworkF210ViewModel(rpcClient: delayClient, toastManager: ToastManager())
        let task = Task {
            await cancelVM.loadEthernetPortsData(systemInfo: nil)
        }
        try? await Task.sleep(for: .milliseconds(50))
        task.cancel()
        await task.value

        XCTAssertNil(cancelVM.ethernetErrorMessage)
        XCTAssertFalse(cancelVM.isLoadingEthernet)
    }
}

private final class NetworkF210AsyncDelayURLProtocol: URLProtocol, @unchecked Sendable {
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
