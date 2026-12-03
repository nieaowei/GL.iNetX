import Foundation
import XCTest
@testable import GL_iNetX

final class InternetModelsTests: XCTestCase {
    private let decoder = JSONDecoder()

    // MARK: - F2.1 Cable Models

    func testCableGetConfigLiveFixtureMinimalAndFlexibleFields() throws {
        let minimal = try decoder.decode(CableConfigResponse.self, from: Data(#"{"protocol":"dhcp"}"#.utf8))
        XCTAssertEqual(minimal.protocolType, "dhcp")
        XCTAssertNil(minimal.vlanid)
        XCTAssertNil(minimal.ipv4)
        XCTAssertNil(minimal.ipv6)

        let stringNumbersJSON = """
        {
          "protocol": "static",
          "vlanid": "100",
          "ttl": 65,
          "ttl_ipv6": "64",
          "mtu": 1492,
          "ipv4": {"ip":"10.0.0.2","netmask":"255.255.255.0","gateway":"10.0.0.1","dns":["1.1.1.1"]},
          "ipv6": []
        }
        """
        let full = try decoder.decode(CableConfigResponse.self, from: Data(stringNumbersJSON.utf8))
        XCTAssertEqual(full.protocolType, "static")
        XCTAssertEqual(full.vlanid?.value, 100)
        XCTAssertEqual(full.ttl?.value, 65)
        XCTAssertEqual(full.ttlIPv6?.value, 64)
        XCTAssertEqual(full.mtu?.value, 1492)
        XCTAssertEqual(full.ipv4?.ip, "10.0.0.2")
        XCTAssertNil(full.ipv6)
    }

    func testCableGetStatusLiveFixtureWithIPv6ArraySecondWANAndUSBWANError() throws {
        let json = """
        {
          "ipv6": [
            {"gateway":"fe80::ea9f:80ff:fe6b:7677","dns":["fda6:fffc:ba01:0:ea9f:80ff:fe6b:7677"],"ip":"240e:381:7879:9100::ac5/128"},
            {"gateway":"fe80::ea9f:80ff:fe6b:7677","dns":["fda6:fffc:ba01:0:ea9f:80ff:fe6b:7677"],"ip":"fda6:fffc:ba01::ac5/128"},
            {"gateway":"fe80::ea9f:80ff:fe6b:7677","dns":["fda6:fffc:ba01:0:ea9f:80ff:fe6b:7677"],"ip":"fda6:fffc:ba01:0:9683:c4ff:fef4:cc6a/64"},
            {"gateway":"fe80::ea9f:80ff:fe6b:7677","dns":["fda6:fffc:ba01:0:ea9f:80ff:fe6b:7677"],"ip":"240e:381:7879:9100:9683:c4ff:fef4:cc6a/64"}
          ],
          "protocol": "dhcp",
          "secondwan": {"status": 3, "mode": 1},
          "status": 1,
          "mode": 0,
          "usbwan": {"err_msg": "Unsupported features!", "err_code": -4},
          "ipv4": {"gateway":"192.168.1.1","dns":["192.168.1.1"],"ip":"192.168.1.2/24"}
        }
        """
        let status = try decoder.decode(CableStatusResponse.self, from: Data(json.utf8))
        XCTAssertEqual(status.status, 1)
        XCTAssertEqual(status.protocolType, "dhcp")
        XCTAssertEqual(status.ipv4?.ip, "192.168.1.2/24")
        XCTAssertEqual(status.ipv6?.count, 4)
        XCTAssertEqual(status.secondwan?.status, 3)
        XCTAssertEqual(status.secondwan?.mode, 1)
        XCTAssertEqual(status.usbwan?.errCode, -4)
        XCTAssertEqual(status.usbwan?.errMsg, "Unsupported features!")
        XCTAssertEqual(status.usbwan?.isSupported, false)
    }

    func testCableInitStatusAndPortsConfigLiveFixtures() throws {
        let initJSON = #"{"wan":true,"proto":"dhcp","internet":true,"lan":false}"#
        let initResp = try decoder.decode(CableInitStatusResponse.self, from: Data(initJSON.utf8))
        XCTAssertEqual(initResp.wan, true)
        XCTAssertEqual(initResp.proto, "dhcp")
        XCTAssertEqual(initResp.internet, true)
        XCTAssertEqual(initResp.lan, false)

        let portsJSON = """
        {
          "ports": [
            {"support_wan":"1","macaddr":{"mode":"default","macaddr":"94:83:c4:f4:cc:6a","defmacaddr":"94:83:c4:f4:cc:6a"},"name":"wan","mode":"wan","port_orientation":"up","silk":"WAN","port_group":"2","default_mode":"wan"},
            {"support_wan":"1","macaddr":{"mode":"default","macaddr":"94:83:c4:f4:cc:6d","defmacaddr":"94:83:c4:f4:cc:6d"},"name":"secondwan","mode":"lan","port_orientation":"up","silk":"LAN","port_group":"3","default_mode":"lan"}
          ]
        }
        """
        let portsResp = try decoder.decode(CablePortsConfigResponse.self, from: Data(portsJSON.utf8))
        XCTAssertEqual(portsResp.ports.count, 2)
        XCTAssertEqual(portsResp.ports[0].name, "wan")
        XCTAssertEqual(portsResp.ports[0].mode, "wan")
        XCTAssertEqual(portsResp.ports[1].name, "secondwan")
        XCTAssertEqual(portsResp.ports[1].mode, "lan")
    }

    // MARK: - F2.2 Repeater Models

    func testRepeaterLiveFixturesScanEncryptionAndIPv6Shapes() throws {
        let cfgJSON = #"{"dfs_support":true,"macaddr":"92:83:c4:f4:cc:6d","auto":true,"smart_reconnect":true}"#
        let cfg = try decoder.decode(RepeaterConfigResponse.self, from: Data(cfgJSON.utf8))
        XCTAssertTrue(cfg.auto)
        XCTAssertNil(cfg.lockBand)
        XCTAssertEqual(cfg.macaddr, "92:83:c4:f4:cc:6d")

        let setUnlocked = RepeaterSetConfigParams(auto: true, lockBand: nil)
        let encoded = try JSONEncoder().encode(setUnlocked)
        let dict = try JSONSerialization.jsonObject(with: encoded) as? [String: Any]
        XCTAssertNil(dict?["lock_band"])

        let statusObjectIPv6JSON = """
        {
          "state": 2,
          "running": true,
          "state_s": "connected",
          "fail_type": "",
          "ssid": "Office-WiFi",
          "ipv4": {"ip":"172.16.0.50/24","gateway":"172.16.0.1","dns":["172.16.0.1"]},
          "ipv6": {"ip":["240e::10/64","fe80::1/64"],"gateway":"fe80::ff","dns":["240e::1"]}
        }
        """
        let stObj = try decoder.decode(RepeaterStatusResponse.self, from: Data(statusObjectIPv6JSON.utf8))
        XCTAssertEqual(stObj.state, 2)
        XCTAssertEqual(stObj.ipv6Entries.count, 2)
        XCTAssertEqual(stObj.ipv6Entries[0].ip, "240e::10/64")

        let statusEmptyIPv6JSON = #"{"state":0,"running":false,"state_s":"idle","fail_type":"","ipv6":[]}"#
        let stEmpty = try decoder.decode(RepeaterStatusResponse.self, from: Data(statusEmptyIPv6JSON.utf8))
        XCTAssertTrue(stEmpty.ipv6Entries.isEmpty)

        let scanJSON = """
        {
          "res": [
            {"band":"2g","ssid":"OpenNet","encryption":{"description":""},"device":"MT7993_1_1","bssid":"11:22:33:44:55:66","channel":6,"dfs":false,"saved":false,"mlo_support":false,"signal":-55},
            {"band":"2g","ssid":"CMCC-7ScF","encryption":{"enabled":true,"description":"PSK"},"device":"MT7993_1_1","bssid":"7A:5C:5E:D2:1D:C0","channel":1,"dfs":false,"saved":false,"mlo_support":false,"signal":-98},
            {"band":"5g","ssid":"Corp-EAP","encryption":{"enabled":true,"description":"WPA2 802.1X"},"device":"MT7993_1_2","bssid":"AA:BB:CC:DD:EE:FF","channel":44,"dfs":false,"saved":true,"mlo_support":true,"signal":-62}
          ]
        }
        """
        let scan = try decoder.decode(RepeaterScanResponse.self, from: Data(scanJSON.utf8))
        XCTAssertEqual(scan.res.count, 3)
        XCTAssertEqual(scan.res[0].securityMode, .open)
        XCTAssertEqual(scan.res[1].securityMode, .psk)
        XCTAssertEqual(scan.res[2].securityMode, .enterpriseEAP)

        let promptJSON = #"{"popup_prompt_en":true,"chan_prompt_en":true}"#
        let prompt = try decoder.decode(RepeaterChannelPrompt.self, from: Data(promptJSON.utf8))
        XCTAssertEqual(prompt.chanPromptEn, true)
        XCTAssertEqual(prompt.popupPromptEn, true)
    }

    // MARK: - F2.3 Tethering & Conditional USB Modem

    func testTetheringConfigEmptyArrayAndPopulatedObject() throws {
        let empty = try decoder.decode(EmptyArrayOrObject<TetheringConfig>.self, from: Data("[]".utf8))
        XCTAssertNil(empty.value)

        let populated = try decoder.decode(
            EmptyArrayOrObject<TetheringConfig>.self,
            from: Data(#"{"device":"usb0","ttl":65,"mtu":1500}"#.utf8)
        )
        XCTAssertEqual(populated.value?.device, "usb0")
        XCTAssertEqual(populated.value?.ttl?.value, 65)
        XCTAssertEqual(populated.value?.mtu?.value, 1500)

        let status = try decoder.decode(
            TetheringStatusResponse.self,
            from: Data(#"{"status":0,"devices":[]}"#.utf8)
        )
        XCTAssertEqual(status.status, 0)
        XCTAssertTrue(status.devices.isEmpty)
    }

    func testModemModemsInfoEmptyArrayAndPopulatedObject() throws {
        let empty = try decoder.decode(ModemModemsInfoResult.self, from: Data("[]".utf8))
        XCTAssertTrue(empty.modems.isEmpty)

        let populatedJSON = """
        {
          "modems": [
            {
              "bus": "1-1",
              "type": 1,
              "vendor": "Quectel",
              "name": "RM520N",
              "status": 1,
              "current_sim_slot": 0,
              "simcard": [{"slot": 0, "type": 0, "status": 1, "iccid": "898600123456", "carrier": "CMCC"}]
            }
          ]
        }
        """
        let populated = try decoder.decode(ModemModemsInfoResult.self, from: Data(populatedJSON.utf8))
        XCTAssertEqual(populated.modems.count, 1)
        XCTAssertEqual(populated.modems[0].type, 1)
        XCTAssertEqual(populated.modems[0].simcard?.first?.iccid, "898600123456")
    }

    // MARK: - F2.4 Multi-WAN & Network Mode

    func testMultiWANConfigStatusSensitivityLiveFixtures() throws {
        let configJSON = """
        {
          "mode": 0,
          "interfaces": [
            {"interface":"wan","metric":10,"weight":1,"enable_check":true,"track_proto":2,"track_method":0,"track_mode":1,"track_ipv4":["223.5.5.5","223.6.6.6"],"track_ipv6":["2400:3200::1","2400:3200:baba::1"],"enable_ssl":false},
            {"interface":"wwan","metric":20,"weight":1,"enable_check":true,"track_proto":2,"track_method":0,"track_mode":1,"track_ipv4":["223.5.5.5","223.6.6.6"],"track_ipv6":["2400:3200::1","2400:3200:baba::1"],"enable_ssl":false},
            {"interface":"tethering","metric":30,"weight":1,"enable_check":true,"track_proto":2,"track_method":0,"track_mode":1,"track_ipv4":["223.5.5.5","223.6.6.6"],"track_ipv6":["2400:3200::1","2400:3200:baba::1"],"enable_ssl":false},
            {"interface":"secondwan","metric":15,"weight":1,"enable_check":true,"track_proto":2,"track_method":0,"track_mode":1,"track_ipv4":["223.5.5.5","223.6.6.6"],"track_ipv6":["2400:3200::1","2400:3200:baba::1"],"enable_ssl":false}
          ]
        }
        """
        let config = try decoder.decode(MultiWANConfigResponse.self, from: Data(configJSON.utf8))
        XCTAssertEqual(config.mode, 0)
        XCTAssertEqual(config.interfaces.count, 4)
        XCTAssertEqual(config.interfaces[0].trackMode, 1)

        XCTAssertEqual(MultiWANTrackMode(rawValue: 0), .lowData)
        XCTAssertEqual(MultiWANTrackMode(rawValue: 1), .normal)
        XCTAssertEqual(MultiWANTrackMode(rawValue: 2), .strict)

        let statusJSON = #"{"interfaces":[{"interface":"wan","status_v4":0,"status_v6":0},{"interface":"wwan","status_v4":1,"status_v6":1}]}"#
        let status = try decoder.decode(MultiWANStatusResponse.self, from: Data(statusJSON.utf8))
        XCTAssertEqual(status.interfaces[0].statusV4, 0)
        XCTAssertEqual(status.interfaces[1].statusV4, 1)

        let sensJSON = #"{"sensitivity":{"level":"medium","val":3}}"#
        let sens = try decoder.decode(MultiWANSensitivityEnvelope.self, from: Data(sensJSON.utf8))
        XCTAssertEqual(sens.sensitivity.level, "medium")
        XCTAssertEqual(sens.sensitivity.val, 3)
    }

    func testNetmodeGetAndSetResponseDecoding() throws {
        let routerResp = try decoder.decode(NetmodeGetResponse.self, from: Data(#"{"mode":"router"}"#.utf8))
        XCTAssertEqual(routerResp.mode, "router")

        let relayResp = try decoder.decode(
            NetmodeGetResponse.self,
            from: Data(#"{"mode":"relay","mask":"24","mac":"AA:BB:CC:DD:EE:FF"}"#.utf8)
        )
        XCTAssertEqual(relayResp.mode, "relay")
        XCTAssertEqual(relayResp.mask, "24")
        XCTAssertEqual(relayResp.mac, "AA:BB:CC:DD:EE:FF")

        let setResp = try decoder.decode(NetmodeSetResponse.self, from: Data(#"{"lanip":"192.168.8.1"}"#.utf8))
        XCTAssertEqual(setResp.lanip, "192.168.8.1")

        let emptySetResp = try decoder.decode(NetmodeSetResponse.self, from: Data("{}".utf8))
        XCTAssertNil(emptySetResp.lanip)
    }

    @MainActor
    func testCapabilityGatingMT3600BESecondWANModemAndNoPassthrough() {
        let mt3600beInfo = SystemInfoResponse(
            model: "mt3600be",
            hardwareFeature: HardwareFeature(
                wan: "wan",
                lan: "lan",
                radio: "2g,5g",
                usb: "1-1,2-1",
                buildInModem: "",
                simo: false,
                nowds: false
            ),
            softwareFeature: SoftwareFeature(
                secondwan: true,
                passthrough: false,
                nomwan: false
            )
        )

        XCTAssertTrue(mt3600beInfo.supportsSecondWAN)
        XCTAssertFalse(mt3600beInfo.supportsPassthrough)
        XCTAssertEqual(
            NetworkModeOption.availableModes(for: mt3600beInfo),
            [.router, .ap, .relay, .wds]
        )

        let vm = InternetViewModel(rpcClient: RPCClient(), toastManager: ToastManager())
        XCTAssertTrue(vm.isModemSectionSupported(systemInfo: mt3600beInfo))

        let simoInfo = SystemInfoResponse(
            hardwareFeature: HardwareFeature(usb: "1-1", buildInModem: "", simo: true)
        )
        XCTAssertFalse(vm.isModemSectionSupported(systemInfo: simoInfo))

        let noModemHWInfo = SystemInfoResponse(
            hardwareFeature: HardwareFeature(usb: "", buildInModem: "", simo: false)
        )
        XCTAssertFalse(vm.isModemSectionSupported(systemInfo: noModemHWInfo))
    }

    // MARK: - Iteration 2 Remediation Coverage

    func testEmptyArrayIPv4AndSubObjectsTolerantDecoding() throws {
        let cableCfg = try decoder.decode(
            CableConfigResponse.self,
            from: Data(#"{"protocol":"dhcp","ipv4":[],"ipv6":[]}"#.utf8)
        )
        XCTAssertNil(cableCfg.ipv4)
        XCTAssertNil(cableCfg.ipv6)

        let cableStatus = try decoder.decode(
            CableStatusResponse.self,
            from: Data(#"{"status":0,"ipv4":[],"passthrough":[],"secondwan":[],"usbwan":[]}"#.utf8)
        )
        XCTAssertNil(cableStatus.ipv4)
        XCTAssertNil(cableStatus.passthrough)
        XCTAssertNil(cableStatus.secondwan)
        XCTAssertNil(cableStatus.usbwan)

        let nestedStatus = try decoder.decode(
            CableNestedWANStatus.self,
            from: Data(#"{"status":3,"mode":0,"ipv4":[]}"#.utf8)
        )
        XCTAssertNil(nestedStatus.ipv4)

        let portItem = try decoder.decode(
            CablePortConfigItem.self,
            from: Data(#"{"name":"wan","mode":"wan","macaddr":[]}"#.utf8)
        )
        XCTAssertNil(portItem.macaddr)

        let repeaterStatus = try decoder.decode(
            RepeaterStatusResponse.self,
            from: Data(#"{"state":0,"ipv4":[],"portal_info":[],"config":[]}"#.utf8)
        )
        XCTAssertNil(repeaterStatus.ipv4)
        XCTAssertNil(repeaterStatus.portalInfo)
        XCTAssertNil(repeaterStatus.config)

        let repeaterActiveCfg = try decoder.decode(
            RepeaterActiveConfig.self,
            from: Data(#"{"ssid":"Home","macaddr":[]}"#.utf8)
        )
        XCTAssertNil(repeaterActiveCfg.macaddr)

        let emptyEncryption = try decoder.decode(RepeaterEncryption.self, from: Data("[]".utf8))
        XCTAssertEqual(emptyEncryption.enabled, false)
        XCTAssertEqual(emptyEncryption.securityMode, .open)

        let savedAP = try decoder.decode(
            RepeaterSavedAP.self,
            from: Data(#"{"ssid":"Cafe","macaddr":[],"portal_info":[]}"#.utf8)
        )
        XCTAssertNil(savedAP.macaddr)
        XCTAssertNil(savedAP.portalInfo)

        let tetheringStatus = try decoder.decode(
            TetheringStatusResponse.self,
            from: Data(#"{"status":0,"devices":[],"ipv4":[],"ipv6":[]}"#.utf8)
        )
        XCTAssertNil(tetheringStatus.ipv4)
        XCTAssertNil(tetheringStatus.ipv6)

        let systemSnapshot = try decoder.decode(
            InternetSystemStatusSnapshot.self,
            from: Data(#"{"system":[]}"#.utf8)
        )
        XCTAssertNil(systemSnapshot.system)

        let sensEnvelope = try decoder.decode(
            MultiWANSensitivityEnvelope.self,
            from: Data(#"{"sensitivity":[]}"#.utf8)
        )
        XCTAssertEqual(sensEnvelope.sensitivity, MultiWANSensitivity(level: "medium", val: 3))
    }

    func testModemTrafficAndSlotFailoverDecoding() throws {
        let populatedTrafficJSON = """
        {
          "traffic": { "slot": 1, "type": 0, "traffic_total": "5368709120" },
          "limit": {
            "enable": true,
            "threshold": 10737418240,
            "unit": "GB",
            "reset_period": "month",
            "hour": 0,
            "day": "1",
            "month": 1,
            "slot": 1,
            "type": 0,
            "save_to_flash": true
          }
        }
        """
        let populatedTraffic = try decoder.decode(
            ModemTrafficConfigResponse.self,
            from: Data(populatedTrafficJSON.utf8)
        )
        XCTAssertEqual(populatedTraffic.traffic?.slot, 1)
        XCTAssertEqual(populatedTraffic.traffic?.trafficTotal?.value, 5_368_709_120)
        XCTAssertEqual(populatedTraffic.limit?.enable, true)
        XCTAssertEqual(populatedTraffic.limit?.threshold?.value, 10_737_418_240)
        XCTAssertEqual(populatedTraffic.limit?.unit, "GB")
        XCTAssertEqual(populatedTraffic.limit?.resetPeriod, "month")
        XCTAssertEqual(populatedTraffic.limit?.hour?.stringValue, "0")
        XCTAssertEqual(populatedTraffic.limit?.day?.stringValue, "1")
        XCTAssertEqual(populatedTraffic.limit?.month?.stringValue, "1")
        XCTAssertEqual(populatedTraffic.limit?.saveToFlash, true)

        let emptyNestedTraffic = try decoder.decode(
            ModemTrafficConfigResponse.self,
            from: Data(#"{"traffic":[],"limit":[]}"#.utf8)
        )
        XCTAssertNil(emptyNestedTraffic.traffic)
        XCTAssertNil(emptyNestedTraffic.limit)

        let topArrayTraffic = try decoder.decode(ModemTrafficConfigResponse.self, from: Data("[]".utf8))
        XCTAssertNil(topArrayTraffic.traffic)
        XCTAssertNil(topArrayTraffic.limit)

        let failoverJSON = """
        {
          "enable_switch": true,
          "slot_priority": [1, 0],
          "enable_timing": true,
          "hour": "04",
          "min": "15"
        }
        """
        let failover = try decoder.decode(ModemSlotFailoverConfig.self, from: Data(failoverJSON.utf8))
        XCTAssertTrue(failover.enableSwitch)
        XCTAssertEqual(failover.slotPriority, [1, 0])
        XCTAssertTrue(failover.enableTiming)
        XCTAssertEqual(failover.hour, "04")
        XCTAssertEqual(failover.min, "15")

        let emptyFailover = try decoder.decode(ModemSlotFailoverConfig.self, from: Data("[]".utf8))
        XCTAssertFalse(emptyFailover.enableSwitch)
        XCTAssertTrue(emptyFailover.slotPriority.isEmpty)
    }

    @MainActor
    func testGenerateRandomLocallyAdministeredMACFormat() {
        let validSecondNibbles: Set<Character> = ["2", "6", "A", "E"]
        let regex = try! NSRegularExpression(pattern: "^([0-9A-F]{2}:){5}[0-9A-F]{2}$")

        for _ in 0..<25 {
            let mac = InternetViewModel.generateRandomLocallyAdministeredMAC()
            let range = NSRange(mac.startIndex..<mac.endIndex, in: mac)
            XCTAssertNotNil(regex.firstMatch(in: mac, range: range), "Invalid MAC format: \(mac)")
            let secondChar = mac[mac.index(mac.startIndex, offsetBy: 1)]
            XCTAssertTrue(validSecondNibbles.contains(secondChar), "Octet 0 second nibble must be 2/6/A/E, got \(mac)")
        }
    }
}
