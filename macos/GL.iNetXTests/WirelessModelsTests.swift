import Foundation
import XCTest
@testable import GL_iNetX

final class WirelessModelsTests: XCTestCase {

    // MARK: - Live MT3600BE Wireless Payloads

    func testDecodeLiveMT3600BEWifiGetConfigAndFilterBands() throws {
        let json = #"""
        {
          "res": [
            {
              "band": "2G",
              "ifaces": [
                {
                  "enabled": false,
                  "ssid": "GL-MT3600BE-c6a",
                  "encryption": "psk2",
                  "bssid": "7E:26:82:41:3C:09",
                  "hidden": false,
                  "guest": false,
                  "key": "DRZ746527M",
                  "init": true,
                  "random_bssid": true,
                  "iot": false,
                  "name": "ra0"
                },
                {
                  "enabled": false,
                  "ssid": "GL-MT3600BE-c6a-Guest",
                  "encryption": "psk2",
                  "bssid": "C6:AA:62:1C:D0:20",
                  "hidden": false,
                  "guest": true,
                  "key": "goodlife",
                  "init": false,
                  "random_bssid": true,
                  "iot": false,
                  "name": "guest2g"
                }
              ],
              "channels": [
                { "dfs": false, "psc": false, "channel": 1 },
                { "dfs": false, "psc": false, "channel": 6 },
                { "dfs": false, "psc": false, "channel": 11 }
              ],
              "device": "MT7993_1_1",
              "hwmode": "11b/g/n/ax/be",
              "txpower": "Max",
              "hwmodes": ["11ax/be", "11b/g/n/ax/be"],
              "channel": 0,
              "htmodes": {
                "11ax/be": 40,
                "auto": true,
                "11b/g/n/ax/be": 40
              },
              "encryptions": ["none", "psk2", "psk-mixed", "sae", "sae-mixed"],
              "htmode": "auto"
            },
            {
              "band": "5G",
              "ifaces": [
                {
                  "enabled": false,
                  "ssid": "GL-MT3600BE-c6a-5G",
                  "encryption": "sae-mixed",
                  "bssid": "9E:CC:B3:2F:44:CD",
                  "hidden": false,
                  "guest": false,
                  "key": "DRZ746527M",
                  "init": true,
                  "random_bssid": true,
                  "iot": false,
                  "name": "rai0"
                }
              ],
              "channels": [
                { "dfs": false, "psc": false, "channel": 36 },
                { "dfs": false, "psc": false, "channel": 40 },
                { "dfs": false, "psc": false, "channel": 44 },
                { "dfs": false, "psc": false, "channel": 48 },
                { "dfs": true, "psc": false, "channel": 52 },
                { "dfs": true, "psc": false, "channel": 56 },
                { "dfs": true, "psc": false, "channel": 60 },
                { "dfs": true, "psc": false, "channel": 64 },
                { "dfs": false, "psc": false, "channel": 149 },
                { "dfs": false, "psc": false, "channel": 153 },
                { "dfs": false, "psc": false, "channel": 157 },
                { "dfs": false, "psc": false, "channel": 161 },
                { "dfs": false, "psc": false, "channel": 165 }
              ],
              "device": "MT7993_1_2",
              "hwmode": "11a/n/ac/ax/be",
              "txpower": "Max",
              "hwmodes": ["11ax/be", "11ac/ax/be", "11a/n/ac/ax/be"],
              "channel": 0,
              "htmodes": {
                "11ac/ax/be": 160,
                "11ax/be": 160,
                "11a/n/ac/ax/be": 160,
                "auto": false
              },
              "encryptions": ["none", "psk2", "psk-mixed", "sae", "sae-mixed"],
              "htmode": "160"
            },
            {
              "band": "6g",
              "device": "wifi6g",
              "ifaces": []
            },
            {
              "band": "s1g",
              "device": "halow0",
              "ifaces": []
            }
          ],
          "wireless_country": "CN",
          "dfs_support": true,
          "bandmode": []
        }
        """#

        let decoded = try JSONDecoder().decode(WifiGetConfigResponse.self, from: Data(json.utf8))
        XCTAssertNil(decoded.bandmode)
        XCTAssertEqual(decoded.wirelessCountry, "CN")
        XCTAssertEqual(decoded.dfsSupport, true)
        XCTAssertEqual(decoded.res.count, 4)

        let supported = decoded.res.filter(\.isSupportedMT3600BEBand)
        XCTAssertEqual(supported.map(\.normalizedBand), ["2g", "5g"])

        let band2G = supported[0]
        XCTAssertEqual(band2G.htmodes["auto"], FlexibleIntOrBool(boolValue: true))
        XCTAssertEqual(band2G.htmodes["11ax/be"], FlexibleIntOrBool(intValue: 40))
        XCTAssertEqual(band2G.htmodeOptions(for: "11b/g/n/ax/be"), ["20", "40", "auto"])
        XCTAssertEqual(band2G.effectiveEncryptions(for: band2G.mainIface), ["none", "psk2", "psk-mixed", "sae", "sae-mixed"])

        let band5G = supported[1]
        XCTAssertEqual(band5G.htmodeOptions(for: "11a/n/ac/ax/be"), ["20", "40", "80", "160"])

        // 5G channel filtering for 40/80/160 MHz and DFS gating
        let channels40 = band5G.availableChannels(for: "40", dfsSupport: true).map(\.channel)
        XCTAssertFalse(channels40.contains(165))
        XCTAssertEqual(channels40, [36, 40, 44, 48, 52, 56, 60, 64, 149, 153, 157, 161])

        let channels80NoDFS = band5G.availableChannels(for: "80", dfsSupport: false).map(\.channel)
        XCTAssertEqual(channels80NoDFS, [36, 40, 44, 48, 149, 153, 157, 161])

        let channels160 = band5G.availableChannels(for: "160", dfsSupport: true).map(\.channel)
        XCTAssertEqual(channels160, [36, 40, 44, 48, 52, 56, 60, 64])

        let options80DFS = band5G.channelOptions(for: "80", dfsSupport: true)
        XCTAssertEqual(options80DFS.first?.channel, 0)
        XCTAssertEqual(options80DFS.first(where: { $0.channel == 52 })?.label, "52 (DFS)")

        let options160 = band5G.channelOptions(for: "160", dfsSupport: true)
        XCTAssertEqual(options160.first(where: { $0.channel == 52 })?.label, "52")
    }

    func testDecodeLiveWifiStatusFiltersS1gAnd6g() throws {
        let json = #"""
        {
          "res": [
            { "state": "ready", "band": "5g", "name": "MT7993_1_2", "channel": 44 },
            { "state": "ready", "band": "2g", "name": "MT7993_1_1", "channel": 8 },
            { "state": "ready", "band": "s1g", "name": "halow0" },
            { "state": "ready", "band": "6g", "name": "MT7993_1_3", "channel": 37 }
          ]
        }
        """#

        let status = try JSONDecoder().decode(WifiStatusResponse.self, from: Data(json.utf8))
        let filtered = status.filteredItems(supportedDevices: ["MT7993_1_1", "MT7993_1_2"])
        XCTAssertEqual(filtered.map(\.name), ["MT7993_1_2", "MT7993_1_1"])
        XCTAssertEqual(filtered[0].channel, 44)
        XCTAssertEqual(filtered[1].channel, 8)
    }

    func testDecodeLiveMLOConfigAndSortBands() throws {
        let json = #"""
        {
          "res": {
            "mlo_bandsupport": ["5g", "2g", "6g"],
            "random_bssid": true,
            "ifaces": [
              {
                "ssid": "Nekilc-MLO",
                "encryption": "sae-mixed",
                "mlo_enable": true,
                "hidden": false,
                "guest": false,
                "mlo_band": ["5g", "2g"],
                "key": "nieaowei",
                "init": true,
                "name": "mld0"
              }
            ],
            "encryptions": ["none", "psk2", "psk-mixed", "sae", "sae-mixed"]
          }
        }
        """#

        let response = try JSONDecoder().decode(WifiMLOConfigResponse.self, from: Data(json.utf8))
        let res = try XCTUnwrap(response.res)
        XCTAssertEqual(res.supportedMT3600BEBands, ["2g", "5g"])
        let iface = try XCTUnwrap(res.primaryIface)
        XCTAssertTrue(iface.`init`)
        XCTAssertTrue(iface.mloEnable)
        XCTAssertTrue(res.effectiveRandomBssid(for: iface))
        XCTAssertEqual(res.effectiveEncryptions(for: iface), ["none", "psk2", "psk-mixed", "sae", "sae-mixed"])
        XCTAssertEqual(WifiMLOResult.sortedBands(["5g", "2g"]), ["2g", "5g"])
    }

    func testWifiValidationRules() {
        XCTAssertNotNil(WifiValidation.validateSSID(""))
        // 10 Chinese chars (30 bytes) + 2 ASCII = 32 bytes -> valid
        XCTAssertNil(WifiValidation.validateSSID("一二三四五六七八九十ab"))
        // 11 Chinese chars (33 bytes) -> invalid
        XCTAssertNotNil(WifiValidation.validateSSID("一二三四五六七八九十一"))

        XCTAssertNil(WifiValidation.validateKey("", encryption: "none"))
        XCTAssertNil(WifiValidation.validateKey("12345678", encryption: "sae-mixed"))
        XCTAssertNotNil(WifiValidation.validateKey("1234567", encryption: "psk2"))
        XCTAssertNotNil(WifiValidation.validateKey("中文密码1234", encryption: "psk2"))

        let hex64 = String(repeating: "aB12", count: 16)
        XCTAssertEqual(hex64.count, 64)
        XCTAssertNil(WifiValidation.validateKey(hex64, encryption: "psk2"))
        XCTAssertNil(WifiValidation.validateKey(hex64, encryption: "psk-mixed"))
        XCTAssertNotNil(WifiValidation.validateKey(hex64, encryption: "sae"))
        XCTAssertNotNil(WifiValidation.validateKey(hex64, encryption: "sae-mixed"))
        XCTAssertNotNil(WifiValidation.validateKey(String(repeating: "z", count: 64), encryption: "psk2"))

        XCTAssertEqual(
            WifiValidation.qrPayload(ssid: "My;Wifi", encryption: "sae", key: "pass:word", hidden: true),
            #"WIFI:T:SAE;S:My\;Wifi;P:pass\:word;H:true;;"#
        )
        XCTAssertEqual(
            WifiValidation.qrPayload(ssid: "OpenNet", encryption: "none", key: "", hidden: false),
            "WIFI:T:nopass;S:OpenNet;;"
        )
        XCTAssertEqual(
            WifiValidation.qrPayload(ssid: #"A"B\C;D,E:F"#, encryption: "sae-mixed", key: #"p"1\2;3,4:5"#, hidden: false),
            #"WIFI:T:WPA;S:A\"B\\C\;D\,E\:F;P:p\"1\\2\;3\,4\:5;;"#
        )
    }

    func testFlexibleIntOrBoolRejectsOutOfRangeDoublesWithoutTrapping() throws {
        let decoder = JSONDecoder()

        XCTAssertEqual(try decoder.decode(FlexibleIntOrBool.self, from: Data("40.0".utf8)).intValue, 40)
        XCTAssertEqual(try decoder.decode(FlexibleIntOrBool.self, from: Data("-12.7".utf8)).intValue, -12)
        XCTAssertEqual(try decoder.decode(FlexibleIntOrBool.self, from: Data("\(Int.max)".utf8)).intValue, Int.max)
        XCTAssertEqual(try decoder.decode(FlexibleIntOrBool.self, from: Data("\(Int.min)".utf8)).intValue, Int.min)
        XCTAssertEqual(try decoder.decode(FlexibleIntOrBool.self, from: Data("-9223372036854775808.0".utf8)).intValue, Int.min)
        // Double literal -9223372036854775809.0 rounds in IEEE 754 Double to -9223372036854775808.0; must not trap.
        _ = try? decoder.decode(FlexibleIntOrBool.self, from: Data("-9223372036854775809.0".utf8))

        let invalidPayloads = [
            "9223372036854775808.0",
            "-9223372036854777856.0",
            "1e30",
            "-1e30",
            #""9223372036854775808""#,
            #""-9223372036854775809""#,
            #""NaN""#
        ]
        for payload in invalidPayloads {
            XCTAssertThrowsError(
                try decoder.decode(FlexibleIntOrBool.self, from: Data(payload.utf8)),
                "Expected DecodingError for \(payload)"
            ) { error in
                XCTAssertTrue(error is DecodingError, "Expected DecodingError, got \(error)")
            }
        }
    }

    // MARK: - EasyMesh Models

    func testDecodeLiveMeshDisabledAndLANAndFirmwarePayloads() throws {
        let configJSON = #"{"enabled": false, "mode": "controller"}"#
        let config = try JSONDecoder().decode(MeshConfigResponse.self, from: Data(configJSON.utf8))
        XCTAssertFalse(config.enabled)
        XCTAssertEqual(config.normalizedMode, .controller)

        let lanJSON = #"{"mask": 24, "dns": [], "ip": "192.168.8.1"}"#
        let lan = try JSONDecoder().decode(MeshLANStatusResponse.self, from: Data(lanJSON.utf8))
        XCTAssertEqual(lan.ip, "192.168.8.1")
        XCTAssertEqual(lan.mask, 24)
        XCTAssertEqual(lan.dns, [])
        XCTAssertNil(lan.gateway)

        let fwJSON = #"""
        {
          "versions": [
            {
              "mac": "94:83:C4:F4:CC:6A",
              "current_version": "4.11.0",
              "new_version": "4.11.1",
              "release_note": "Bug fixes",
              "release_note_cn": "问题修复"
            }
          ]
        }
        """#
        let fw = try JSONDecoder().decode(MeshFirmwareVersionsResponse.self, from: Data(fwJSON.utf8))
        XCTAssertEqual(fw.versions.count, 1)
        XCTAssertTrue(fw.versions[0].hasUpdate)
        XCTAssertEqual(fw.versions[0].releaseNoteCn, "问题修复")
    }

    func testDecodeRecursiveMeshTopologyTreeAndConnectionStatus() throws {
        let topologyJSON = #"""
        {
          "mac": "94:83:c4:f4:cc:6a",
          "node_name": "MainRouter",
          "model": "GL-MT3600BE",
          "ip": "192.168.8.1",
          "firmware_version": "4.11.0",
          "online": true,
          "properties": { "led": { "enabled": true } },
          "clients": [{ "mac": "AA:BB:CC:DD:EE:01" }],
          "son_nodes": [
            {
              "mac": "94:83:c4:00:00:02",
              "node_name": "LivingRoom",
              "model": "GL-B3000",
              "ip": "192.168.8.50",
              "online": true,
              "connection": "Ethernet",
              "signal": -45,
              "properties": { "led": { "enabled": false } },
              "clients": [{ "mac": "AA:BB:CC:DD:EE:02" }],
              "son_nodes": [
                {
                  "mac": "94:83:c4:00:00:03",
                  "hostname": "BedroomNode",
                  "online": false,
                  "connection": "5G",
                  "signal": -68,
                  "properties": [],
                  "clients": [],
                  "son_nodes": []
                }
              ]
            }
          ]
        }
        """#

        let root = try JSONDecoder().decode(MeshTopologyNode.self, from: Data(topologyJSON.utf8))
        XCTAssertEqual(root.sonNodesCount, 2)
        let flat = root.flattenedNodes()
        XCTAssertEqual(flat.count, 3)
        XCTAssertEqual(flat[0].level, 0)
        XCTAssertEqual(flat[0].node.ledEnabled, true)
        XCTAssertEqual(flat[1].level, 1)
        XCTAssertEqual(flat[1].parentName, "MainRouter")
        XCTAssertEqual(flat[1].node.ledEnabled, false)
        XCTAssertEqual(flat[2].level, 2)
        XCTAssertEqual(flat[2].node.displayName, "BedroomNode")
        XCTAssertNil(flat[2].node.ledEnabled)

        let connJSON = #"""
        {
          "initialized": true,
          "connection": { "status": "connected", "type": "Ethernet", "signal": -42 },
          "topology_optimization": { "state": "idle" },
          "upgrade_status": { "94:83:c4:00:00:02": { "status": 1, "percent": 65 } },
          "pairing_status": "idle",
          "onbd_code": { "remain": 120, "code": "123456" }
        }
        """#
        let status = try JSONDecoder().decode(MeshConnectionStatusResponse.self, from: Data(connJSON.utf8))
        XCTAssertEqual(status.initialized, true)
        XCTAssertEqual(status.onbdCode?.code, "123456")
        XCTAssertEqual(status.upgradeStatusByUpperMAC["94:83:C4:00:00:02"]?.percent, 65)
        XCTAssertEqual(status.upgradeStatusByUpperMAC["94:83:C4:00:00:02"]?.statusDescription, L10n.Wireless.downloading(65))
    }

    func testMeshTopologyFlattenedNodesPropagatesExplicitRootLevel() throws {
        let topologyJSON = #"""
        {
          "mac": "94:83:C4:F4:CC:6A",
          "hostname": "RootHost",
          "level": 1,
          "online": true,
          "son_nodes": [
            {
              "mac": "94:83:C4:00:00:02",
              "hostname": "Child1",
              "online": true,
              "son_nodes": [
                {
                  "mac": "94:83:C4:00:00:03",
                  "hostname": "Grandchild1",
                  "online": true,
                  "son_nodes": []
                }
              ]
            }
          ]
        }
        """#

        let root = try JSONDecoder().decode(MeshTopologyNode.self, from: Data(topologyJSON.utf8))
        let flat = root.flattenedNodes()
        XCTAssertEqual(flat.map(\.level), [1, 2, 3])
        XCTAssertEqual(flat.map(\.node.displayName), ["RootHost", "Child1", "Grandchild1"])
    }
}
