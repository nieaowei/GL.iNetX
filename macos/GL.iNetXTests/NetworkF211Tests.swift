import XCTest
@testable import GL_iNetX

@MainActor
final class NetworkF211Tests: XCTestCase {
    private static let fastTiming = NetworkF211ViewModel.TimingConfiguration(
        upnpPollInterval: .milliseconds(25),
        edgeRouterPollInterval: .milliseconds(25),
        speedtestPollInterval: .milliseconds(5),
        ipv6PostSaveDelay: .milliseconds(10),
        igmpSettleDelay: .milliseconds(10),
        netAdvancedSettleDelay: .milliseconds(10),
        networkQualityEnableDelay: .milliseconds(10)
    )

    override func tearDown() {
        M2MockURLProtocol.reset()
        NetworkF211AsyncDelayURLProtocol.reset()
        super.tearDown()
    }

    // MARK: - Verbatim Live MT3600BE Payload Decoding Tests

    func testDecodeVerbatimLiveUPnPIPv6IGMPEdgeRouterNetNATNetAdvance() throws {
        // 1. UPnP
        let upnpRaw = #"{"enabled":false,"rules":[],"policy_mode":"all"}"#
        let upnpCfg = try JSONDecoder().decode(NetworkUPnPConfig.self, from: Data(upnpRaw.utf8))
        XCTAssertFalse(upnpCfg.enabled)
        XCTAssertEqual(upnpCfg.policyMode, "all")
        XCTAssertTrue(upnpCfg.rules.isEmpty)

        let mappingRaw = #"""
        {
          "mappings": [
            {
              "protocol": "TCP",
              "external_port": "8443",
              "internal_ip": "192.168.8.50",
              "internal_port": 443,
              "lease": "3665"
            },
            {
              "description": "Xbox Live",
              "protocol": "UDP",
              "external_port": 3074,
              "internal_ip": "192.168.8.80",
              "internal_port": 3074
            }
          ]
        }
        """#
        let mappingResp = try JSONDecoder().decode(NetworkUPnPMappingListResponse.self, from: Data(mappingRaw.utf8))
        XCTAssertEqual(mappingResp.mappings.count, 2)
        XCTAssertEqual(mappingResp.mappings[0].displayDescription, L10n.Network.Mode.unknownApp)
        XCTAssertEqual(mappingResp.mappings[0].externalPort, 8443)
        XCTAssertEqual(mappingResp.mappings[0].formattedLease, "1h 1m 5s")
        XCTAssertEqual(mappingResp.mappings[1].displayDescription, "Xbox Live")
        XCTAssertEqual(mappingResp.mappings[1].formattedLease, "-")

        // 2. IPv6
        let ipv6Raw = #"{"enable":true,"lan_dns_mode":true,"lan_mode":"native"}"#
        let ipv6Cfg = try JSONDecoder().decode(NetworkIPv6Config.self, from: Data(ipv6Raw.utf8))
        XCTAssertTrue(ipv6Cfg.enable)
        XCTAssertTrue(ipv6Cfg.lanDNSMode)
        XCTAssertEqual(ipv6Cfg.resolvedLANMode, .native)
        XCTAssertNil(ipv6Cfg.lanIP)
        XCTAssertEqual(ipv6Cfg.effectiveLANIP, "fd05:0e25:8607::1/64")

        // 3. IGMP
        let igmpRaw = #"{"enable":false,"version":3}"#
        let igmpCfg = try JSONDecoder().decode(NetworkIGMPConfig.self, from: Data(igmpRaw.utf8))
        XCTAssertFalse(igmpCfg.enable)
        XCTAssertEqual(igmpCfg.version, 3)

        // 4. EdgeRouter (disabled omits ip/netmask/gateway/dns)
        let edgeDisabledRaw = #"{"enable":false,"ignore":true}"#
        let edgeCfg = try JSONDecoder().decode(NetworkEdgeRouterConfig.self, from: Data(edgeDisabledRaw.utf8))
        XCTAssertFalse(edgeCfg.enable)
        XCTAssertTrue(edgeCfg.ignore)
        XCTAssertNil(edgeCfg.ip)
        XCTAssertTrue(edgeCfg.dns.isEmpty)

        let edgeStatusRaw = #"{"detected":2,"valid":false,"ip":"192.168.1.2","netmask":"255.255.255.0","gateway":"192.168.1.1","dns":["192.168.1.1"]}"#
        let edgeStatus = try JSONDecoder().decode(NetworkEdgeRouterStatus.self, from: Data(edgeStatusRaw.utf8))
        XCTAssertEqual(edgeStatus.detectedState, .upstreamDHCPActive)
        XCTAssertFalse(edgeStatus.valid)
        XCTAssertEqual(edgeStatus.ip, "192.168.1.2")

        // 5. NetNAT
        let netnatRaw = #"{"dpi_enabled":false,"conflict_features":[],"list":[1],"enable":true,"qos_enabled":false,"actype":1,"wifi_reload":false}"#
        let netnatCfg = try JSONDecoder().decode(NetworkNetNATConfig.self, from: Data(netnatRaw.utf8))
        XCTAssertTrue(netnatCfg.enable)
        XCTAssertEqual(netnatCfg.actype, 1)
        XCTAssertEqual(netnatCfg.list, [1])
        XCTAssertFalse(netnatCfg.dpiEnabled)
        XCTAssertFalse(netnatCfg.qosEnabled)

        // 6. NetAdvance
        let advRaw = #"{"nat_enable":0,"sip_enable":0}"#
        let advCfg = try JSONDecoder().decode(NetworkAdvanceConfig.self, from: Data(advRaw.utf8))
        XCTAssertFalse(advCfg.isFullConeNATEnabled)
        XCTAssertFalse(advCfg.isSIPALGEnabled)
    }

    func testDecodeVerbatimLiveQoSSQMSpeedtestAndNetworkQuality() throws {
        // 7. QoS (live "" upload/download)
        let qosRaw = #"""
        {
          "advanced_rules": [],
          "active_mode": "device",
          "macs": [],
          "upload": "",
          "download": "",
          "app_priority": {
            "low": [],
            "high": [],
            "middle": ["meeting","education","work","webpage","game","social_entertainment","shopping","other"],
            "mode": "1"
          },
          "enable": false
        }
        """#
        let qosCfg = try JSONDecoder().decode(NetworkQoSConfig.self, from: Data(qosRaw.utf8))
        XCTAssertFalse(qosCfg.enable)
        XCTAssertEqual(qosCfg.upload, "")
        XCTAssertEqual(qosCfg.download, "")
        XCTAssertEqual(qosCfg.resolvedActiveMode, .device)
        XCTAssertEqual(qosCfg.appPriority.mode, "1")
        XCTAssertEqual(qosCfg.appPriority.middle.count, 8)

        let speedIdleRaw = #"{"state":"not_found","progress":0}"#
        let speedIdle = try JSONDecoder().decode(NetworkSpeedtestStatusResponse.self, from: Data(speedIdleRaw.utf8))
        XCTAssertEqual(speedIdle.state, "not_found")
        XCTAssertEqual(speedIdle.progress, 0)

        // 8. SQM (live "" upload/download & Double ping_interval: 0.3)
        let sqmRaw = #"""
        {
          "dl_delay_thr": 30,
          "active_thr": 2000,
          "enable": false,
          "download": "",
          "qdisc": "cake",
          "reflectors": "223.5.5.5,223.6.6.6,119.29.29.29,180.76.76.76,114.114.114.114,114.114.115.115,1.2.4.8,210.2.4.8",
          "no_pingers": 4,
          "ping_interval": 0.3,
          "ul_delay_thr": 30,
          "autorate": false,
          "upload": ""
        }
        """#
        let sqmCfg = try JSONDecoder().decode(NetworkSQMConfig.self, from: Data(sqmRaw.utf8))
        XCTAssertFalse(sqmCfg.enable)
        XCTAssertEqual(sqmCfg.upload, "")
        XCTAssertEqual(sqmCfg.download, "")
        XCTAssertEqual(sqmCfg.pingInterval, 0.3, accuracy: 0.0001)
        XCTAssertEqual(sqmCfg.noPingers, 4)
        XCTAssertEqual(sqmCfg.activeThr, 2000)
        XCTAssertEqual(sqmCfg.resolvedQdisc, .cake)

        // 9. Network Quality
        let nqRaw = #"""
        {
          "enabled": false,
          "preset_targets": [
            { "value": "baidu.com", "name": "Baidu" },
            { "value": "qq.com", "name": "Tencent" },
            { "value": "www.aliyun.com", "name": "Alibaba" },
            { "value": "google.com", "name": "Google" },
            { "value": "www.microsoft.com", "name": "Microsoft" },
            { "value": "cloudflare.com", "name": "Cloudflare" }
          ],
          "dns_probe_domain": "baidu.com",
          "ethernet_ping_address": "baidu.com"
        }
        """#
        let nqCfg = try JSONDecoder().decode(NetworkQualityConfig.self, from: Data(nqRaw.utf8))
        XCTAssertFalse(nqCfg.enabled)
        XCTAssertEqual(nqCfg.presetTargets.count, 6)
        XCTAssertEqual(nqCfg.dnsProbeDomain, "baidu.com")

        let wsRaw = #"""
        {
          "score": 92,
          "responsiveness": {
            "score": 95,
            "wan_gateway_latency": 0.8,
            "internet_latency": 12.4,
            "dns_lookup_latency": 8.2,
            "typical_latency": 11.0,
            "worst_latency": 28.0,
            "jitter_latency": 1.5
          },
          "reliability": {
            "score": 98,
            "status_label": "responsive",
            "packet_loss_percent": 0.0,
            "status": [0, 0, 1],
            "packet_loss": [0, 0, 0]
          },
          "rate": {
            "upload_list": [1024, 2048],
            "download_list": [4096, 8192],
            "upload_current": 2048,
            "download_current": 8192,
            "total_current": 10240
          },
          "speedtest": {
            "state": "success",
            "download": 480.5,
            "upload": 95.2,
            "download_list": [450, 480.5],
            "upload_list": [90, 95.2],
            "ping": 12.0,
            "bufferbloat": 88
          }
        }
        """#
        let wsPayload = try JSONDecoder().decode(NetworkQualityStatusPayload.self, from: Data(wsRaw.utf8))
        XCTAssertEqual(wsPayload.score, 92)
        XCTAssertEqual(wsPayload.scoreGradeLabel, L10n.Network.Mode.rockSolid)
        XCTAssertEqual(wsPayload.responsiveness?.internetLatency, 12.4)
        XCTAssertEqual(wsPayload.reliability?.status, [0, 0, 1])
        XCTAssertEqual(wsPayload.speedtest?.bufferbloat, "88")
        XCTAssertEqual(wsPayload.speedtest?.displayBufferbloat, "88")
    }

    func testNetworkQualityLiveRouterPayloadDecoding() throws {
        // Real payload captured from MT3600BE WebSocket topic `network_quality.status`
        let liveFrame = #"""
        {
          "name": "network_quality.status",
          "data": {
            "score": 80,
            "responsiveness": {
              "internet_latency": 49,
              "score": 70,
              "worst_latency": 56,
              "wan_gateway_latency": 1,
              "jitter_latency": 0,
              "dns_lookup_latency": 1000,
              "typical_latency": 49
            },
            "reliability": {
              "packet_loss": [-1, 0, 1, 0, 0],
              "status": [-1, 0, 0, 0, 0],
              "score": 96,
              "packet_loss_percent": 0.43,
              "status_label": "Responsive"
            },
            "rate": {
              "download_list": [5532, 1078262],
              "download_current": 1078262,
              "upload_current": 286085,
              "total_current": 1364347,
              "upload_list": [4171, 286085]
            },
            "speedtest": {
              "bufferbloat": "",
              "ping": 0.2,
              "download_list": [0, 0],
              "upload": 84.346,
              "download": 0,
              "state": "success",
              "upload_list": [57.65, 89.2]
            }
          }
        }
        """#
        let decoded = try NetworkQualityStatusPayload.decodeFromWebSocketData(Data(liveFrame.utf8))
        XCTAssertEqual(decoded.score, 80)
        XCTAssertEqual(decoded.responsiveness?.wanGatewayLatency, 1)
        XCTAssertEqual(decoded.reliability?.packetLossPercent, 0.43)
        XCTAssertEqual(decoded.rate?.effectiveDownloadCurrent, 1078262)
        XCTAssertEqual(decoded.rate?.effectiveUploadCurrent, 286085)
        XCTAssertEqual(decoded.rate?.effectiveTotalCurrent, 1364347)
        XCTAssertEqual(decoded.speedtest?.bufferbloat, "")
        XCTAssertNil(decoded.speedtest?.displayBufferbloat)
        XCTAssertEqual(decoded.speedtest?.ping, 0.2)

        let gradedPayload = Data(#"{"score":95,"speedtest":{"state":"success","download":320.5,"upload":45.0,"ping":11.2,"bufferbloat":"A+"}}"#.utf8)
        let graded = try NetworkQualityStatusPayload.decodeFromWebSocketData(gradedPayload)
        XCTAssertEqual(graded.speedtest?.displayBufferbloat, "A+")
    }

    func testSystemStatusPrioVsQoSAndDPIStringZeroFlags() throws {
        let raw = #"""
        {
          "system": {
            "netnat_enabled": true,
            "prio_enabled": false,
            "qos_enabled": true,
            "sqm_enabled": false,
            "flow_statistics_enabled": false,
            "content_protection_enabled": false,
            "dpi_info": { "status": "0" },
            "time_sync_status": true,
            "mode": 0
          },
          "service": [{ "name": "mptun", "status": 1 }],
          "vpnclient_status": [],
          "network": [{ "interface": "wan", "online": true, "up": true }]
        }
        """#
        let status = try JSONDecoder().decode(NetworkSystemStatusResponse.self, from: Data(raw.utf8))
        // `qos_enabled` is Client Speed Limit, NOT QoS (`prio_enabled`)
        XCTAssertFalse(status.qosEnable)
        XCTAssertTrue(status.speedLimitEnabled)
        XCTAssertFalse(status.isDPIActivated)
        XCTAssertEqual(status.serviceStatus(named: "mptun"), 1)

        let netnat = NetworkNetNATConfig(enable: true, actype: 1, wifiReload: false, list: [1], conflictFeatures: ["mptun"], qosEnabled: true, dpiEnabled: false)
        XCTAssertTrue(netnat.hasAstroWarpConflict(systemStatus: status))
        XCTAssertTrue(netnat.hasAnyConflictingFeatureEnabled(systemStatus: status))
    }

    // MARK: - Payload Encoding Contract Tests

    func testIPv6EdgeRouterAndQoSSQMEncodingContracts() throws {
        let encoder = JSONEncoder()

        // IPv6 relay forces lan_dns_mode = true and omits lan_ip/lan_dns1/lan_dns2
        let relayParams = NetworkIPv6SetParams(
            enable: true,
            lanMode: .relay,
            lanDNSMode: false,
            lanIP: "fd05:0e25:8607::1/64",
            lanDNS1: "2400:3200::1",
            lanDNS2: "2400:3200:baba::1"
        )
        let relayJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: try encoder.encode(relayParams)) as? [String: Any])
        XCTAssertEqual(relayJSON["lan_mode"] as? String, "relay")
        XCTAssertEqual(relayJSON["lan_dns_mode"] as? Bool, true)
        XCTAssertNil(relayJSON["lan_ip"])
        XCTAssertNil(relayJSON["lan_dns1"])
        XCTAssertNil(relayJSON["lan_dns2"])

        // IPv6 disabled omits all optional fields
        let offIPv6 = NetworkIPv6SetParams(enable: false, lanMode: .native, lanDNSMode: true, lanIP: nil, lanDNS1: nil, lanDNS2: nil)
        let offJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: try encoder.encode(offIPv6)) as? [String: Any])
        XCTAssertEqual(offJSON.count, 1)
        XCTAssertEqual(offJSON["enable"] as? Bool, false)

        // EdgeRouter disabled sends ONLY {"enable": false}
        let edgeOffJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: try encoder.encode(NetworkEdgeRouterSetConfigParams.disabled())) as? [String: Any])
        XCTAssertEqual(edgeOffJSON.count, 1)
        XCTAssertEqual(edgeOffJSON["enable"] as? Bool, false)

        // Bandwidth encoding: Int when set, "" when empty
        let qosParams = NetworkSetQoSParams(
            enable: true,
            upload: .integer(100),
            download: .integer(500),
            activeMode: "app",
            macs: [],
            appPriority: NetworkQoSAppPriority(mode: "2", high: ["game"], middle: [], low: []),
            advancedRules: []
        )
        let qosJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: try encoder.encode(qosParams)) as? [String: Any])
        XCTAssertEqual(qosJSON["upload"] as? Int, 100)
        XCTAssertEqual(qosJSON["download"] as? Int, 500)
    }

    // MARK: - Validation & Error Mapping Tests

    func testF211ValidationRulesAndErrorMappers() {
        // IPv6 static CIDR /48..64
        XCTAssertNil(NetworkF211Validation.validateIPv6(enable: true, lanMode: .staticMode, lanDNSMode: true, lanIP: "fd05:0e25:8607::1/64", lanDNS1: "", lanDNS2: ""))
        XCTAssertNotNil(NetworkF211Validation.validateIPv6(enable: true, lanMode: .staticMode, lanDNSMode: true, lanIP: "fd05:0e25:8607::1/32", lanDNS1: "", lanDNS2: ""))
        XCTAssertNotNil(NetworkF211Validation.validateIPv6(enable: true, lanMode: .native, lanDNSMode: false, lanIP: "", lanDNS1: "invalid-ipv6", lanDNS2: ""))
        XCTAssertNil(NetworkF211Validation.validateIPv6(enable: true, lanMode: .native, lanDNSMode: false, lanIP: "", lanDNS1: "2400:3200::1", lanDNS2: "2400:3200:baba::1"))

        // EdgeRouter validation (netmask <= /30, dns1 required)
        XCTAssertNil(NetworkF211Validation.validateEdgeRouter(enable: true, ip: "192.168.1.2", netmask: "255.255.255.0", gateway: "192.168.1.1", dns1: "192.168.1.1", dns2: ""))
        XCTAssertNotNil(NetworkF211Validation.validateEdgeRouter(enable: true, ip: "192.168.1.2", netmask: "255.255.255.254", gateway: "192.168.1.1", dns1: "192.168.1.1", dns2: ""))
        XCTAssertNotNil(NetworkF211Validation.validateEdgeRouter(enable: true, ip: "192.168.1.2", netmask: "255.255.255.0", gateway: "192.168.1.1", dns1: "", dns2: ""))

        // QoS validation: upload/download 1..10000, macs <= 10, rules <= 10, rule_name <= 64 UTF-8 bytes
        let validRules = [NetworkQoSAdvancedRule(ruleName: "Web", proto: "tcp", srcIP: "0.0.0.0/0", destPort: "443")]
        XCTAssertNil(NetworkF211Validation.validateQoSSave(enable: true, uploadRaw: "100", downloadRaw: "500", macs: Array(repeating: "AA:BB:CC:DD:EE:01", count: 10), advancedRules: validRules))
        XCTAssertNotNil(NetworkF211Validation.validateQoSSave(enable: true, uploadRaw: "10001", downloadRaw: "500", macs: [], advancedRules: []))
        XCTAssertNotNil(NetworkF211Validation.validateQoSSave(enable: true, uploadRaw: "100", downloadRaw: "500", macs: Array(repeating: "AA:BB:CC:DD:EE:01", count: 11), advancedRules: []))
        XCTAssertNotNil(NetworkF211Validation.validateQoSAdvancedRuleDraft(
            ruleName: String(repeating: "测", count: 22), // 66 UTF-8 bytes
            proto: "tcp",
            srcIP: "0.0.0.0/0",
            destPort: "443",
            existingRules: [],
            editingIndex: nil
        ))

        // SQM validation: disabling SQM with cake+autorate and empty bandwidth succeeds; enabled enforces all autorate bounds
        XCTAssertNil(NetworkF211Validation.validateSQMSave(
            enable: false, uploadRaw: "", downloadRaw: "", qdisc: .cake, autorate: true,
            reflectors: "223.5.5.5,223.6.6.6", pingIntervalRaw: "0.3", noPingersRaw: "2",
            activeThrRaw: "2000", dlDelayThrRaw: "30", ulDelayThrRaw: "30"
        ))
        XCTAssertNotNil(NetworkF211Validation.validateSQMSave(
            enable: false, uploadRaw: "100", downloadRaw: "", qdisc: .cake, autorate: true,
            reflectors: "223.5.5.5,223.6.6.6", pingIntervalRaw: "0.3", noPingersRaw: "2",
            activeThrRaw: "2000", dlDelayThrRaw: "30", ulDelayThrRaw: "30"
        ))
        XCTAssertNotNil(NetworkF211Validation.validateSQMSave(
            enable: false, uploadRaw: "0", downloadRaw: "200", qdisc: .cake, autorate: true,
            reflectors: "223.5.5.5,223.6.6.6", pingIntervalRaw: "0.3", noPingersRaw: "2",
            activeThrRaw: "2000", dlDelayThrRaw: "30", ulDelayThrRaw: "30"
        ))

        // SQM validation (enabled): reflectors 1..9, ping_interval > 0, no_pingers <= reflectors.count, active_thr in 1...(250 * min(up, down)), dl/ul_delay_thr >= 1
        XCTAssertNil(NetworkF211Validation.validateSQMSave(
            enable: true, uploadRaw: "100", downloadRaw: "200", qdisc: .cake, autorate: true,
            reflectors: "223.5.5.5,223.6.6.6", pingIntervalRaw: "0.3", noPingersRaw: "2",
            activeThrRaw: "25000", dlDelayThrRaw: "30", ulDelayThrRaw: "30"
        ))
        XCTAssertNotNil(NetworkF211Validation.validateSQMSave(
            enable: true, uploadRaw: "100", downloadRaw: "200", qdisc: .cake, autorate: true,
            reflectors: "", pingIntervalRaw: "0.3", noPingersRaw: "1",
            activeThrRaw: "2000", dlDelayThrRaw: "30", ulDelayThrRaw: "30"
        ))
        XCTAssertNotNil(NetworkF211Validation.validateSQMSave(
            enable: true, uploadRaw: "100", downloadRaw: "200", qdisc: .cake, autorate: true,
            reflectors: "1.1.1.1,1.0.0.1,8.8.8.8,8.8.4.4,9.9.9.9,223.5.5.5,223.6.6.6,119.29.29.29,114.114.114.114,180.76.76.76",
            pingIntervalRaw: "0.3", noPingersRaw: "2",
            activeThrRaw: "2000", dlDelayThrRaw: "30", ulDelayThrRaw: "30"
        ))
        XCTAssertNotNil(NetworkF211Validation.validateSQMSave(
            enable: true, uploadRaw: "100", downloadRaw: "200", qdisc: .cake, autorate: true,
            reflectors: "223.5.5.5,223.6.6.6", pingIntervalRaw: "0", noPingersRaw: "2",
            activeThrRaw: "2000", dlDelayThrRaw: "30", ulDelayThrRaw: "30"
        ))
        XCTAssertNotNil(NetworkF211Validation.validateSQMSave(
            enable: true, uploadRaw: "100", downloadRaw: "200", qdisc: .cake, autorate: true,
            reflectors: "223.5.5.5,223.6.6.6", pingIntervalRaw: "0.3", noPingersRaw: "3",
            activeThrRaw: "2000", dlDelayThrRaw: "30", ulDelayThrRaw: "30"
        ))
        XCTAssertNotNil(NetworkF211Validation.validateSQMSave(
            enable: true, uploadRaw: "10", downloadRaw: "200", qdisc: .cake, autorate: true,
            reflectors: "223.5.5.5,223.6.6.6", pingIntervalRaw: "0.3", noPingersRaw: "2",
            activeThrRaw: "0", dlDelayThrRaw: "30", ulDelayThrRaw: "30"
        ))
        XCTAssertNotNil(NetworkF211Validation.validateSQMSave(
            enable: true, uploadRaw: "10", downloadRaw: "200", qdisc: .cake, autorate: true,
            reflectors: "223.5.5.5,223.6.6.6", pingIntervalRaw: "0.3", noPingersRaw: "2",
            activeThrRaw: "2501", dlDelayThrRaw: "30", ulDelayThrRaw: "30"
        ))
        XCTAssertNotNil(NetworkF211Validation.validateSQMSave(
            enable: true, uploadRaw: "10", downloadRaw: "200", qdisc: .cake, autorate: true,
            reflectors: "223.5.5.5,223.6.6.6", pingIntervalRaw: "0.3", noPingersRaw: "2",
            activeThrRaw: "2000", dlDelayThrRaw: "0", ulDelayThrRaw: "30"
        ))
        XCTAssertNotNil(NetworkF211Validation.validateSQMSave(
            enable: true, uploadRaw: "10", downloadRaw: "200", qdisc: .cake, autorate: true,
            reflectors: "223.5.5.5,223.6.6.6", pingIntervalRaw: "0.3", noPingersRaw: "2",
            activeThrRaw: "2000", dlDelayThrRaw: "30", ulDelayThrRaw: "0"
        ))

        // Network Quality domain regex
        XCTAssertNil(NetworkF211Validation.validateNetworkQuality(enabled: true, ethernetPingAddress: "baidu.com", dnsProbeDomain: "cloudflare.com"))
        XCTAssertNotNil(NetworkF211Validation.validateNetworkQuality(enabled: true, ethernetPingAddress: "a.b", dnsProbeDomain: "cloudflare.com"))

        // Error mappers
        XCTAssertTrue(NetworkF211ErrorMapper.mapNetNATError(RPCError.apiError(code: -1, message: "conflict")).contains("-1"))
        for code in [-1, -2, -3, -4, -5, -7, -8, -9, -10] {
            XCTAssertTrue(NetworkF211ErrorMapper.mapDPIEnableStatus(code).contains("\(code)"))
        }
    }

    // MARK: - ViewModel End-to-End Tests (`M2MockURLProtocol`)

    func testViewModelLoadSaveTimeoutsAndPollingAcrossF211Domains() async throws {
        let recorder = M2RPCCallRecorder()
        let lock = NSLock()
        nonisolated(unsafe) var dpiActivated = false
        nonisolated(unsafe) var prioEnabled = false
        nonisolated(unsafe) var speedtestPollCount = 0

        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "system.get_status":
                lock.lock()
                let isDPI = dpiActivated
                let isPrio = prioEnabled
                lock.unlock()
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: """
                {
                  "system": {
                    "netnat_enabled": false,
                    "prio_enabled": \(isPrio),
                    "qos_enabled": true,
                    "sqm_enabled": false,
                    "dpi_info": { "status": "\(isDPI ? "1" : "0")" },
                    "time_sync_status": true,
                    "mode": 0
                  },
                  "service": [],
                  "vpnclient_status": [],
                  "network": [{ "interface": "wan", "online": true, "up": true }]
                }
                """)
            case "upnp.get_config":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"enabled":true,"rules":[],"policy_mode":"all"}"#)
            case "upnp.get_mapping_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"mappings":[{"description":"Demo","protocol":"TCP","external_port":8080,"internal_ip":"192.168.8.10","internal_port":80,"lease":120}]}"#)
            case "upnp.set_config", "upnp.delete_mapping":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [String: Any]())
            case "ipv6.get_ipv6":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"enable":true,"lan_dns_mode":true,"lan_mode":"native"}"#)
            case "ipv6.set_ipv6":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [String: Any]())
            case "igmp.get_config":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"enable":false,"version":3}"#)
            case "igmp.set_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [String: Any]())
            case "edgerouter.get_config":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"enable":true,"ignore":true,"ip":"192.168.1.2","netmask":"255.255.255.0","gateway":"192.168.1.1","dns":["192.168.1.1"]}"#)
            case "edgerouter.get_status":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"detected":1,"valid":true,"ip":"192.168.1.2","netmask":"255.255.255.0","gateway":"192.168.1.1","dns":["192.168.1.1"]}"#)
            case "edgerouter.set_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [String: Any]())
            case "network.get_netnat_config":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"dpi_enabled":false,"conflict_features":[],"list":[1],"enable":false,"qos_enabled":false,"actype":1,"wifi_reload":false}"#)
            case "network.set_netnat_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [String: Any]())
            case "network.get_advance_config":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"nat_enable":0,"sip_enable":1}"#)
            case "network.set_advance_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [String: Any]())
            case "dpi.enable_dpi_base_service":
                lock.lock()
                dpiActivated = true
                lock.unlock()
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"status":0}"#)
            case "dpi.get_qos":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"advanced_rules":[],"active_mode":"device","macs":[],"upload":"","download":"","app_priority":{"low":[],"high":[],"middle":[],"mode":"1"},"enable":false}"#)
            case "dpi.set_qos":
                lock.lock()
                prioEnabled = true
                lock.unlock()
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [String: Any]())
            case "dpi.get_dpi_stats":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"qos":42,"content_protection_all":0,"traffic_day":0,"content_protection_day":0}"#)
            case "clients.get_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"clients":[]}"#)
            case "vlan_subnet.get_subnets":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"subnets":[],"vlan_port_bindings":[],"bindable_ports":[]}"#)
            case "speedtest.start":
                lock.lock()
                speedtestPollCount = 0
                lock.unlock()
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [String: Any]())
            case "speedtest.get_status":
                lock.lock()
                speedtestPollCount += 1
                let count = speedtestPollCount
                lock.unlock()
                if count < 2 {
                    return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"state":"running","progress":50}"#)
                }
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"state":"finished","progress":100,"upload":{"average":88.7},"download":{"average":412.4}}"#)
            case "sqm.get_config":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"dl_delay_thr":30,"active_thr":2000,"enable":false,"download":"","qdisc":"cake","reflectors":"223.5.5.5,223.6.6.6","no_pingers":2,"ping_interval":0.3,"ul_delay_thr":30,"autorate":false,"upload":""}"#)
            case "sqm.set_config", "sqm.reset_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [String: Any]())
            case "network-quality.get_config":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"enabled":true,"preset_targets":[{"value":"baidu.com","name":"Baidu"}],"dns_probe_domain":"baidu.com","ethernet_ping_address":"baidu.com"}"#)
            case "network-quality.set_config", "network-quality.set_speedtest":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [String: Any]())
            default:
                return try M2MockURLProtocol.rpcError(id: call.id, code: -32601, message: "Method not found")
            }
        }

        let vm = NetworkF211ViewModel(rpcClient: client, toastManager: ToastManager(), timing: Self.fastTiming)

        // 1. UPnP
        await vm.loadUPnPData(systemInfo: nil)
        XCTAssertTrue(vm.hasLoadedUPnP)
        XCTAssertEqual(vm.upnpMappings.count, 1)
        XCTAssertEqual(recorder.calls(for: "upnp.get_config").first?.timeoutInterval, 30)
        let deleteUPnPOK = await vm.deleteUPnPMapping(vm.upnpMappings[0])
        XCTAssertTrue(deleteUPnPOK)
        XCTAssertEqual(recorder.calls(for: "upnp.delete_mapping").first?.timeoutInterval, 30)
        vm.stopUPnPMappingPolling()

        // 2. IPv6
        await vm.loadIPv6Data(systemInfo: nil)
        XCTAssertTrue(vm.hasLoadedIPv6)
        let saveIPv6OK = await vm.saveIPv6Config(NetworkIPv6SetParams(enable: true, lanMode: .staticMode, lanDNSMode: true, lanIP: "fd05:0e25:8607::1/64", lanDNS1: nil, lanDNS2: nil))
        XCTAssertTrue(saveIPv6OK)
        XCTAssertEqual(recorder.calls(for: "ipv6.set_ipv6").first?.timeoutInterval, 30)
        XCTAssertFalse(vm.isReloadingIPv6)

        // 3. IGMP
        await vm.loadIGMPData(systemInfo: nil)
        XCTAssertTrue(vm.hasLoadedIGMP)
        let saveIGMPOK = await vm.saveIGMPConfig(enable: true, version: 2)
        XCTAssertTrue(saveIGMPOK)
        XCTAssertFalse(vm.isSettlingIGMP)

        // 4. EdgeRouter
        await vm.loadEdgeRouterData(systemInfo: nil)
        XCTAssertTrue(vm.hasLoadedEdgeRouter)
        XCTAssertEqual(vm.edgeRouterStatus.detectedState, .upstreamPointsToEdgeRouter)
        let saveEdgeOK = await vm.saveEdgeRouterConfig(.disabled())
        XCTAssertTrue(saveEdgeOK)
        XCTAssertEqual(recorder.calls(for: "edgerouter.set_config").first?.timeoutInterval, 30)
        vm.stopEdgeRouterStatusPolling()

        // 5. NetNAT (blocked when qos_enabled == true)
        await vm.loadNetNATData(systemInfo: nil)
        XCTAssertTrue(vm.hasLoadedNetNAT)
        let saveNetNATOK = await vm.saveNetNATConfig(enable: true, actype: 1, wifiReload: false)
        XCTAssertFalse(saveNetNATOK)

        // 6. NetAdvanced
        await vm.loadNetAdvancedData(systemInfo: nil)
        XCTAssertTrue(vm.hasLoadedNetAdvanced)
        let saveAdvOK = await vm.saveNetAdvancedConfig(natEnable: true, sipEnable: false)
        XCTAssertTrue(saveAdvOK)
        XCTAssertFalse(vm.isSettlingNetAdvanced)

        // 7. SQM (allowed when prio_enabled == false even though qos_enabled == true!)
        await vm.loadSQMData(systemInfo: nil)
        XCTAssertTrue(vm.hasLoadedSQM)
        XCTAssertEqual(recorder.calls(for: "sqm.get_config").count, 1)
        let saveSQMOK = await vm.saveSQMConfig(NetworkSQMSetConfigParams(
            enable: true, qdisc: "cake", autorate: false, reflectors: "223.5.5.5",
            upload: .integer(100), download: .integer(400), pingInterval: 0.3,
            noPingers: 1, activeThr: 2000, dlDelayThr: 30, ulDelayThr: 30
        ))
        XCTAssertTrue(saveSQMOK)
        XCTAssertEqual(recorder.calls(for: "sqm.set_config").first?.timeoutInterval, 30)
        let resetSQMOK = await vm.resetSQMConfig()
        XCTAssertTrue(resetSQMOK)
        XCTAssertEqual(recorder.calls(for: "sqm.reset_config").first?.timeoutInterval, 30)

        // 8. QoS (initially gated by dpi_info.status == "0", so dpi.get_qos is NOT called yet)
        await vm.loadQoSData(systemInfo: nil)
        XCTAssertFalse(vm.isDPIActivated)
        XCTAssertTrue(recorder.calls(for: "dpi.get_qos").isEmpty)

        let activateDPIOK = await vm.activateDPIForQoS()
        XCTAssertTrue(activateDPIOK)
        XCTAssertEqual(recorder.calls(for: "dpi.enable_dpi_base_service").first?.timeoutInterval, 60)
        XCTAssertTrue(vm.isDPIActivated)
        XCTAssertEqual(recorder.calls(for: "dpi.get_qos").count, 1)

        let speedResult = await vm.runSpeedtest()
        XCTAssertEqual(speedResult?.uploadMbps, 88)
        XCTAssertEqual(speedResult?.downloadMbps, 412)

        let saveQoSOK = await vm.saveQoSConfig(NetworkSetQoSParams(
            enable: true, upload: .integer(88), download: .integer(412),
            activeMode: "device", macs: ["AA:BB:CC:DD:EE:01"],
            appPriority: NetworkQoSAppPriority(), advancedRules: []
        ))
        XCTAssertTrue(saveQoSOK)
        XCTAssertEqual(recorder.calls(for: "dpi.set_qos").first?.timeoutInterval, 30)

        // Now `prio_enabled == true` -> SQM skips `sqm.get_config` on next load
        let sqmCountBefore = recorder.calls(for: "sqm.get_config").count
        await vm.loadSQMData(systemInfo: nil)
        XCTAssertTrue(vm.isQoSActive)
        XCTAssertEqual(recorder.calls(for: "sqm.get_config").count, sqmCountBefore)

        // 9. Network Quality
        await vm.loadNetworkQualityData(systemInfo: nil)
        XCTAssertTrue(vm.hasLoadedNetworkQuality)
        let saveNQOK = await vm.saveNetworkQualityConfig(NetworkQualitySetConfigParams(
            enabled: true, ethernetPingAddress: "cloudflare.com", dnsProbeDomain: "cloudflare.com", presetTargets: []
        ))
        XCTAssertTrue(saveNQOK)
        XCTAssertEqual(recorder.calls(for: "network-quality.set_config").first?.timeoutInterval, 30)
        let speedtestNQOK = await vm.setNetworkQualitySpeedtest(enable: true)
        XCTAssertTrue(speedtestNQOK)
        XCTAssertEqual(recorder.calls(for: "network-quality.set_speedtest").first?.timeoutInterval, 60)
    }

    func testSaveSQMConfigDisableWithCakeAutorateAndEmptyBandwidthSucceeds() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "system.get_status":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: """
                {
                  "system": {
                    "netnat_enabled": false,
                    "prio_enabled": false,
                    "qos_enabled": false,
                    "sqm_enabled": false,
                    "dpi_info": { "status": "0" },
                    "time_sync_status": true,
                    "mode": 0
                  },
                  "service": [],
                  "vpnclient_status": [],
                  "network": [{ "interface": "wan", "online": true, "up": true }]
                }
                """)
            case "sqm.get_config":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"dl_delay_thr":30,"active_thr":2000,"enable":false,"download":"","qdisc":"cake","reflectors":"223.5.5.5,223.6.6.6","no_pingers":2,"ping_interval":0.3,"ul_delay_thr":30,"autorate":true,"upload":""}"#)
            case "sqm.set_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [String: Any]())
            default:
                return try M2MockURLProtocol.rpcError(id: call.id, code: -32601, message: "Method not found")
            }
        }

        let vm = NetworkF211ViewModel(rpcClient: client, toastManager: ToastManager(), timing: Self.fastTiming)
        let saved = await vm.saveSQMConfig(NetworkSQMSetConfigParams(
            enable: false,
            qdisc: "cake",
            autorate: true,
            reflectors: "223.5.5.5,223.6.6.6",
            upload: .empty,
            download: .empty,
            pingInterval: 0.3,
            noPingers: 2,
            activeThr: 2000,
            dlDelayThr: 30,
            ulDelayThr: 30
        ))

        XCTAssertTrue(saved)
        let setCalls = recorder.calls(for: "sqm.set_config")
        XCTAssertEqual(setCalls.count, 1)
        let sentParams = try XCTUnwrap(setCalls.first?.paramsJSONObject())
        XCTAssertEqual(sentParams["enable"] as? Bool, false)
        XCTAssertEqual(sentParams["qdisc"] as? String, "cake")
        XCTAssertEqual(sentParams["autorate"] as? Bool, true)
        XCTAssertEqual(sentParams["upload"] as? String, "")
        XCTAssertEqual(sentParams["download"] as? String, "")
    }

    func testCancellationGuardSuppressesErrorsOnTaskCancel() async throws {
        NetworkF211AsyncDelayURLProtocol.setHandler { request in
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
                if call.routeKey == "upnp.get_config" {
                    return (0.25, M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"enabled":false,"rules":[],"policy_mode":"all"}"#))
                }
                return (0, try M2MockURLProtocol.jsonResult(id: call.id, result: [String: Any]()))
            }
        }
        let delayConfig = URLSessionConfiguration.ephemeral
        delayConfig.protocolClasses = [NetworkF211AsyncDelayURLProtocol.self]
        let delayClient = RPCClient(session: URLSession(configuration: delayConfig))
        try await delayClient.login(credentials: RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword"))

        let vm = NetworkF211ViewModel(rpcClient: delayClient, toastManager: ToastManager(), timing: Self.fastTiming)
        let task = Task {
            await vm.loadUPnPData(systemInfo: nil)
        }
        try? await Task.sleep(for: .milliseconds(50))
        task.cancel()
        await task.value

        XCTAssertNil(vm.upnpErrorMessage)
        XCTAssertFalse(vm.isLoadingUPnP)
    }

    func testNetworkQualityWebSocketSubscriptionLifecycle() async throws {
        final class SubscriptionRecorder: @unchecked Sendable {
            private let lock = NSLock()
            var enabled = false
            var subscribedTopics: [String] = []
            var continuations: [AsyncThrowingStream<Data, Error>.Continuation] = []

            func recordSubscription(topic: String, continuation: AsyncThrowingStream<Data, Error>.Continuation) {
                lock.lock()
                subscribedTopics.append(topic)
                continuations.append(continuation)
                lock.unlock()
            }

            func latestContinuation() -> AsyncThrowingStream<Data, Error>.Continuation? {
                lock.lock()
                defer { lock.unlock() }
                return continuations.last
            }

            func topicCount() -> Int {
                lock.lock()
                defer { lock.unlock() }
                return subscribedTopics.count
            }

            func setEnabled(_ value: Bool) {
                lock.lock()
                enabled = value
                lock.unlock()
            }

            func isEnabled() -> Bool {
                lock.lock()
                defer { lock.unlock() }
                return enabled
            }
        }

        let recorder = M2RPCCallRecorder()
        let state = SubscriptionRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "system.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                    "system": ["mode": 0, "netnat_enabled": false],
                    "network": [["interface": "wan", "online": true, "up": true]]
                ])
            case "network-quality.get_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                    "enabled": state.isEnabled(),
                    "ethernet_ping_address": "baidu.com",
                    "dns_probe_domain": "baidu.com",
                    "preset_targets": [["name": "Baidu", "value": "baidu.com"]]
                ])
            case "network-quality.set_config":
                let params = (try? call.paramsJSONObject()["enabled"] as? Bool) ?? false
                state.setEnabled(params)
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [String: Any]())
            case "network-quality.set_speedtest":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [String: Any]())
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [String: Any]())
            }
        }

        let vm = NetworkF211ViewModel(
            rpcClient: client,
            toastManager: ToastManager(),
            timing: Self.fastTiming,
            webSocketSubscriber: { topic in
                AsyncThrowingStream { continuation in
                    state.recordSubscription(topic: topic, continuation: continuation)
                }
            }
        )
        defer { vm.stopAllPolling() }

        vm.activateNetworkQualityTelemetry()
        await vm.loadNetworkQualityData(systemInfo: nil)
        XCTAssertFalse(vm.networkQualityConfig.enabled)
        XCTAssertEqual(state.topicCount(), 0)
        XCTAssertFalse(vm.isNetworkQualitySubscribed)

        // Enable monitoring -> should subscribe to `network_quality.status`
        let enabledOK = await vm.saveNetworkQualityConfig(NetworkQualitySetConfigParams(
            enabled: true,
            ethernetPingAddress: "baidu.com",
            dnsProbeDomain: "baidu.com",
            presetTargets: vm.networkQualityConfig.presetTargets
        ))
        XCTAssertTrue(enabledOK)
        XCTAssertTrue(vm.networkQualityConfig.enabled)
        XCTAssertTrue(vm.isNetworkQualitySubscribed)

        // Wait briefly for subscription task to register continuation
        for _ in 0..<20 where state.latestContinuation() == nil {
            try? await Task.sleep(for: .milliseconds(10))
        }
        let cont = try XCTUnwrap(state.latestContinuation())
        XCTAssertEqual(state.subscribedTopics.last, "network_quality.status")

        // Send a malformed frame first (stream must stay alive), then valid frames
        cont.yield(Data(#"{"responsiveness":"bad"}"#.utf8))
        cont.yield(Data(#"{"score":80,"responsiveness":{"score":70,"wan_gateway_latency":1,"internet_latency":49,"dns_lookup_latency":1000,"typical_latency":49,"worst_latency":56,"jitter_latency":0},"reliability":{"score":96,"status_label":"Responsive","packet_loss_percent":0.43},"rate":{"download_current":1078262,"upload_current":286085,"total_current":1364347},"speedtest":{"state":"success","download":0,"upload":84.346,"ping":0.2,"bufferbloat":""}}"#.utf8))

        for _ in 0..<30 where vm.networkQualityStatus?.score != 80 {
            try? await Task.sleep(for: .milliseconds(15))
        }
        XCTAssertEqual(vm.networkQualityStatus?.score, 80)
        XCTAssertEqual(vm.networkQualityStatus?.rate?.effectiveDownloadCurrent, 1078262)
        XCTAssertNil(vm.networkQualityStatus?.speedtest?.displayBufferbloat)

        // Push an updated frame -> metrics refresh live
        cont.yield(Data(#"{"score":91,"responsiveness":{"score":90,"wan_gateway_latency":1.2,"internet_latency":15.0,"dns_lookup_latency":8.0,"jitter_latency":1.0},"rate":{"download_current":2048000,"upload_current":512000,"total_current":2560000}}"#.utf8))
        for _ in 0..<30 where vm.networkQualityStatus?.score != 91 {
            try? await Task.sleep(for: .milliseconds(15))
        }
        XCTAssertEqual(vm.networkQualityStatus?.score, 91)
        XCTAssertEqual(vm.networkQualityStatus?.rate?.effectiveTotalCurrent, 2560000)

        // Triggering speedtest refreshes the subscription
        let countBeforeSpeedtest = state.topicCount()
        let speedtestOK = await vm.setNetworkQualitySpeedtest(enable: true)
        XCTAssertTrue(speedtestOK)
        for _ in 0..<20 where state.topicCount() <= countBeforeSpeedtest {
            try? await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertGreaterThan(state.topicCount(), countBeforeSpeedtest)

        // Disabling monitoring stops subscription and clears stale telemetry
        let disabledOK = await vm.saveNetworkQualityConfig(NetworkQualitySetConfigParams(
            enabled: false,
            ethernetPingAddress: "baidu.com",
            dnsProbeDomain: "baidu.com",
            presetTargets: vm.networkQualityConfig.presetTargets
        ))
        XCTAssertTrue(disabledOK)
        XCTAssertFalse(vm.isNetworkQualitySubscribed)
        XCTAssertNil(vm.networkQualityStatus)
    }
}

private final class NetworkF211AsyncDelayURLProtocol: URLProtocol, @unchecked Sendable {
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
            let deliver: @Sendable () -> Void = { [weak self] in
                guard let self else { return }
                self.cancelLock.lock()
                let isCancelled = self.cancelled
                self.cancelLock.unlock()
                if isCancelled { return }
                self.client?.urlProtocol(self, didReceive: payload.0, cacheStoragePolicy: .notAllowed)
                self.client?.urlProtocol(self, didLoad: payload.1)
                self.client?.urlProtocolDidFinishLoading(self)
            }
            if delay > 0 {
                DispatchQueue.global().asyncAfter(deadline: .now() + delay, execute: deliver)
            } else {
                deliver()
            }
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {
        cancelLock.lock()
        cancelled = true
        cancelLock.unlock()
    }
}
