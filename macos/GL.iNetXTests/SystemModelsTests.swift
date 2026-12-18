import Foundation
import XCTest
@testable import GL_iNetX

final class SystemModelsTests: XCTestCase {
    func testEmptyRPCResultDecodesObjectArrayAndNull() throws {
        let decoder = JSONDecoder()

        XCTAssertNoThrow(try decoder.decode(EmptyRPCResult.self, from: Data("{}".utf8)))
        XCTAssertNoThrow(try decoder.decode(EmptyRPCResult.self, from: Data("[]".utf8)))
        XCTAssertNoThrow(try decoder.decode(EmptyRPCResult.self, from: Data(#"{"err_code":0}"#.utf8)))

        struct Wrapper: Decodable {
            let result: EmptyRPCResult?
        }
        let nullWrapper = try decoder.decode(Wrapper.self, from: Data(#"{"result":null}"#.utf8))
        XCTAssertNil(nullWrapper.result)

        let encoded = try JSONEncoder().encode(EmptyRPCResult())
        XCTAssertEqual(String(decoding: encoded, as: UTF8.self), "{}")
    }

    func testEmptyArrayOrObjectDecodesObjectAndEmptyArray() throws {
        struct SampleConfig: Decodable, Equatable, Sendable {
            let enabled: Bool
        }

        let decoder = JSONDecoder()
        let withObject = try decoder.decode(
            EmptyArrayOrObject<SampleConfig>.self,
            from: Data(#"{"enabled":true}"#.utf8)
        )
        XCTAssertEqual(withObject.value, SampleConfig(enabled: true))

        let withEmptyArray = try decoder.decode(
            EmptyArrayOrObject<SampleConfig>.self,
            from: Data("[]".utf8)
        )
        XCTAssertNil(withEmptyArray.value)

        let withNull = try decoder.decode(
            EmptyArrayOrObject<SampleConfig>.self,
            from: Data("null".utf8)
        )
        XCTAssertNil(withNull.value)
    }

    func testFlexibleInt64DecodesIntDoubleAndNumericString() throws {
        let decoder = JSONDecoder()

        XCTAssertEqual(try decoder.decode(FlexibleInt64.self, from: Data("130604476".utf8)).value, 130_604_476)
        XCTAssertEqual(try decoder.decode(FlexibleInt64.self, from: Data("42.9".utf8)).value, 42)
        XCTAssertEqual(try decoder.decode(FlexibleInt64.self, from: Data(#""130604476""#.utf8)).value, 130_604_476)
        XCTAssertEqual(try decoder.decode(FlexibleInt64.self, from: Data("\(Int64.max)".utf8)).value, Int64.max)
        XCTAssertEqual(try decoder.decode(FlexibleInt64.self, from: Data("\(Int64.min)".utf8)).value, Int64.min)
        XCTAssertEqual(try decoder.decode(FlexibleInt64.self, from: Data("-9223372036854775808.0".utf8)).value, Int64.min)
        XCTAssertThrowsError(try decoder.decode(FlexibleInt64.self, from: Data(#""not-a-number""#.utf8)))
    }

    func testFlexibleInt64ThrowsDecodingErrorOnOutOfRangeValues() {
        let decoder = JSONDecoder()
        let outOfRangePayloads = [
            "1e30",
            "-1e30",
            #""-1e30""#,
            #""9223372036854775808""#,
            #""1e25""#,
            #""Infinity""#,
            #""NaN""#
        ]

        for payload in outOfRangePayloads {
            XCTAssertThrowsError(
                try decoder.decode(FlexibleInt64.self, from: Data(payload.utf8)),
                "Expected DecodingError for out-of-range payload: \(payload)"
            ) { error in
                XCTAssertTrue(error is DecodingError, "Expected DecodingError, got \(error)")
            }
        }
    }

    func testFlexibleBoolDecodesBoolIntAndString() throws {
        let decoder = JSONDecoder()

        XCTAssertTrue(try decoder.decode(FlexibleBool.self, from: Data("true".utf8)).value)
        XCTAssertFalse(try decoder.decode(FlexibleBool.self, from: Data("false".utf8)).value)
        XCTAssertTrue(try decoder.decode(FlexibleBool.self, from: Data("1".utf8)).value)
        XCTAssertFalse(try decoder.decode(FlexibleBool.self, from: Data("0".utf8)).value)
        XCTAssertTrue(try decoder.decode(FlexibleBool.self, from: Data(#""true""#.utf8)).value)
        XCTAssertFalse(try decoder.decode(FlexibleBool.self, from: Data(#""0""#.utf8)).value)
        XCTAssertThrowsError(try decoder.decode(FlexibleBool.self, from: Data(#""maybe""#.utf8)))
    }

    func testSystemInfoResponseDecodesMT3600BECapabilities() throws {
        let json = """
        {
          "model": "mt3600be",
          "firmware_version": "4.8.5",
          "firmware_type": "release",
          "firmware_date": "2026-02-01",
          "mac": "94:83:C4:AA:BB:CC",
          "sn": "MT3600BE9999",
          "country_code": "CN",
          "firmware_category": "official",
          "hidden_features": ["bark"],
          "switchable_wan_ports": 2,
          "hardware_feature": {
            "wan": "eth0",
            "lan": "eth1",
            "radio": "2g,5g",
            "wifi_type": "wifi7",
            "usb": "1-1,2-1",
            "usb3": "2-1",
            "usb_power": "gpio-460",
            "microsd": "",
            "build_in_modem": "",
            "simo": false,
            "fan": true,
            "noled": false,
            "novlan": false,
            "nowds": false,
            "hwnat": true,
            "screen": false,
            "lcd_sched": false,
            "switch_button": "gpio-465",
            "reset_button": "gpio-466"
          },
          "software_feature": {
            "vpn": true,
            "obfuscation": true,
            "adguard": true,
            "tor": true,
            "mlo": true,
            "ipv6": true,
            "vlan": true,
            "nas": true,
            "ksmbd": false,
            "secondwan": true,
            "dfs_support": true,
            "repeater_eap": true,
            "bark": false,
            "ids_ips": false,
            "passthrough": false,
            "astrowarp_lite": false,
            "nomwan": false
          }
        }
        """

        let info = try JSONDecoder().decode(SystemInfoResponse.self, from: Data(json.utf8))
        XCTAssertEqual(info.countryCode, "CN")
        XCTAssertEqual(info.firmwareCategory, "official")
        XCTAssertEqual(info.hiddenFeatures, ["bark"])
        XCTAssertEqual(info.switchableWanPorts, 2)
        XCTAssertEqual(info.nasModuleName, "nas-web")
        XCTAssertTrue(info.supportsFan)
        XCTAssertTrue(info.supportsLED)
        XCTAssertFalse(info.supportsLCDSchedule)
        XCTAssertTrue(info.supportsUSB)
        XCTAssertTrue(info.supportsUSB3)
        XCTAssertTrue(info.supportsPhysicalSwitch)
        XCTAssertFalse(info.supportsBuiltInModem)
        XCTAssertTrue(info.supportsMLO)
        XCTAssertTrue(info.supportsSecondWAN)
        XCTAssertTrue(info.supportsMultiWAN)
        XCTAssertFalse(info.supportsBark)
        XCTAssertFalse(info.supportsPassthrough)
        XCTAssertFalse(info.supportsAstroWarpLite)
        XCTAssertTrue(info.supportsVPN)
        XCTAssertTrue(info.supportsAdGuard)
        XCTAssertTrue(info.supportsTor)
    }

    func testUIMenuListResponseDecodesCountryRulesTolerantTitlesAndSDK4Plugins() throws {
        let json = """
        {
          "menus": [
            {
              "view": "vpndashboard",
              "parent": "vpn",
              "level": 1,
              "index": 1,
              "lang_hide": ["zh-cn"],
              "country": { "exclude": true, "codes": ["cn"] }
            },
            {
              "view": "momo",
              "parent": "applications",
              "level": 1,
              "index": 10,
              "title": "Momo 代理",
              "country": []
            },
            {
              "view": "avahi-daemon",
              "parent": "applications",
              "level": 1,
              "index": 11,
              "title": { "translate": "Avahi 服务" },
              "country": []
            },
            {
              "view": "udp-discovery-relay",
              "parent": "applications",
              "level": 1,
              "index": 12,
              "country": []
            }
          ]
        }
        """

        let response = try JSONDecoder().decode(UIMenuListResponse.self, from: Data(json.utf8))
        XCTAssertEqual(response.menus.count, 4)
        XCTAssertEqual(response.menus[0].country?.value?.exclude, true)
        XCTAssertEqual(response.menus[0].country?.value?.codes, ["cn"])
        XCTAssertEqual(response.menus[1].displayTitle, "Momo 代理")
        XCTAssertNil(response.menus[1].country?.value)
        XCTAssertEqual(response.menus[2].displayTitle, "Avahi 服务")
        XCTAssertEqual(response.menus[3].displayTitle, L10n.System.udpDiscoveryRelay)
    }

    func testUIMenuListResponseDecodesLosslesslyWhenMalformedEntriesPresent() throws {
        let json = """
        {
          "menus": [
            { "view": "momo", "parent": "applications", "level": 1, "index": 10 },
            { "bad_no_view": true },
            null,
            123,
            { "view": "avahi-daemon", "parent": "applications", "level": 1, "index": 11 }
          ]
        }
        """

        let response = try JSONDecoder().decode(UIMenuListResponse.self, from: Data(json.utf8))
        XCTAssertEqual(response.menus.map(\.view), ["momo", "avahi-daemon"])
    }

    func testRouterCredentialsURLHelpersAcrossIPv4CustomPortSuffixAndIPv6() {
        let ipv4 = RouterCredentials(host: "https://192.168.8.1:8443/rpc/", useHTTPS: true)
        XCTAssertEqual(ipv4.baseURL?.absoluteString, "https://192.168.8.1:8443")
        XCTAssertEqual(ipv4.rpcURL?.absoluteString, "https://192.168.8.1:8443/rpc")
        XCTAssertEqual(ipv4.endpointURL(path: "/upload")?.absoluteString, "https://192.168.8.1:8443/upload")
        XCTAssertEqual(
            ipv4.endpointURL(path: "control/stats", queryItems: [URLQueryItem(name: "_", value: "42")])?.absoluteString,
            "https://192.168.8.1:8443/control/stats?_=42"
        )
        XCTAssertEqual(ipv4.luciBaseURL(useHTTPS: true, port: 8443)?.absoluteString, "https://192.168.8.1:8443/cgi-bin/luci/")
        XCTAssertEqual(ipv4.luciBaseURL(scheme: "http", port: 8080)?.absoluteString, "http://192.168.8.1:8080/cgi-bin/luci/")

        let overriddenToHTTP = RouterCredentials(host: "https://192.168.8.1:8443/rpc/", useHTTPS: false)
        XCTAssertEqual(overriddenToHTTP.rpcURL?.absoluteString, "http://192.168.8.1:8443/rpc")

        let overriddenToHTTPS = RouterCredentials(host: "http://192.168.8.1:8443/rpc/", useHTTPS: true)
        XCTAssertEqual(overriddenToHTTPS.rpcURL?.absoluteString, "https://192.168.8.1:8443/rpc")

        let bareIPv6 = RouterCredentials(host: "fd00::1", useHTTPS: true)
        XCTAssertEqual(bareIPv6.baseURL?.absoluteString, "https://[fd00::1]")
        XCTAssertEqual(bareIPv6.rpcURL?.absoluteString, "https://[fd00::1]/rpc")
        XCTAssertEqual(bareIPv6.luciBaseURL(useHTTPS: true, port: 8443)?.absoluteString, "https://[fd00::1]:8443/cgi-bin/luci/")

        let bareIPv6WithRPC = RouterCredentials(host: "fd00::1/rpc", useHTTPS: false)
        XCTAssertEqual(bareIPv6WithRPC.baseURL?.absoluteString, "http://[fd00::1]")
        XCTAssertEqual(bareIPv6WithRPC.rpcURL?.absoluteString, "http://[fd00::1]/rpc")

        let bracketedIPv6 = RouterCredentials(host: "http://[fd00::1]:8080/rpc", useHTTPS: false)
        XCTAssertEqual(bracketedIPv6.baseURL?.absoluteString, "http://[fd00::1]:8080")
        XCTAssertEqual(bracketedIPv6.rpcURL?.absoluteString, "http://[fd00::1]:8080/rpc")
    }

    func testSystemInfoResponseDecodesLiveMT3600BEPayloadWithNumericModemReset() throws {
        let liveJSON = """
        {
          "board_info" : {
            "architecture" : "ARMv8 Processor rev 4",
            "hostname" : "GL-MT3600BE",
            "kernel_version" : "6.12.94",
            "model" : "GL.iNet GL-MT3600BE",
            "openwrt_version" : "OpenWrt 25.12-SNAPSHOT r32295+925-c25265953b"
          },
          "country_code" : "CN",
          "cpu_num" : 4,
          "ddns" : "xk4cc6a",
          "device_type" : 1,
          "firmware_date" : "2026-11-13 18:17:08",
          "firmware_type" : "beta2",
          "firmware_version" : "4.11.0",
          "hardware_feature" : {
            "bluetooth" : false,
            "build_in_modem" : "",
            "fan" : true,
            "gps" : false,
            "hwnat" : true,
            "lan" : "eth1",
            "lcd_sched" : false,
            "mcu" : false,
            "mesh_button" : false,
            "microsd" : "",
            "modem_reset" : 0,
            "nand" : false,
            "noled" : false,
            "novlan" : false,
            "nowds" : false,
            "radio" : "mt798711 mt798712",
            "reset_button" : "gpio-466",
            "rs485" : false,
            "screen" : false,
            "simo" : false,
            "slot" : "single",
            "submodel" : "",
            "switch_button" : "gpio-465",
            "usb" : "1-1,2-1",
            "usb_power" : "9V3A",
            "usb_reset" : "",
            "usb3" : "2-1",
            "wan" : "eth0",
            "wifi_type" : ""
          },
          "hardware_version" : "",
          "hidden_features" : [],
          "mac" : "94:83:C4:F4:CC:6A",
          "model" : "mt3600be",
          "sn" : "003b0b3ec279a8b9",
          "sn_bak" : "9643e91c2fee9b80",
          "software_feature" : {
            "adguard" : true,
            "astrowarp_lite" : false,
            "bark" : false,
            "cellular_ref" : "1.1",
            "cellular_upgrade" : false,
            "ids_ips" : false,
            "ipv6" : true,
            "is_need_6g_bssid_sync" : false,
            "ksmbd" : false,
            "minimum_temperature" : 70,
            "mlo" : true,
            "nas" : true,
            "obfuscation" : true,
            "passthrough" : false,
            "repeater_eap" : true,
            "secondwan" : true,
            "sms_forward" : true,
            "tor" : true,
            "vlan" : true,
            "vpn" : true
          },
          "switchable_wan_ports" : 2,
          "vendor" : "GL.iNet"
        }
        """

        let info = try JSONDecoder().decode(SystemInfoResponse.self, from: Data(liveJSON.utf8))
        XCTAssertEqual(info.model, "mt3600be")
        XCTAssertEqual(info.firmwareVersion, "4.11.0")
        XCTAssertEqual(info.countryCode, "CN")
        XCTAssertEqual(info.switchableWanPorts, 2)
        XCTAssertEqual(info.hiddenFeatures, [])
        XCTAssertEqual(info.nasModuleName, "nas-web")
        XCTAssertTrue(info.supportsSecondWAN)
        XCTAssertTrue(info.supportsMultiWAN)
        XCTAssertFalse(info.supportsPassthrough)
        XCTAssertTrue(info.supportsUSB)
        XCTAssertTrue(info.supportsUSB3)
        XCTAssertFalse(info.supportsBuiltInModem)
        XCTAssertTrue(info.supportsPhysicalSwitch)
        XCTAssertEqual(info.hardwareFeature?.simo, false)
        XCTAssertEqual(info.hardwareFeature?.modemReset, false)
    }

    func testHardwareAndSoftwareFeaturesDecodeFlexibleBooleansAndLiveStatusPayloads() throws {
        let flexJSON = """
        {
          "hardware_feature": {
            "modem_reset": 1,
            "simo": 0,
            "fan": "1",
            "nowds": "false"
          },
          "software_feature": {
            "secondwan": 1,
            "passthrough": "0",
            "nomwan": 0,
            "repeater_eap": "true"
          }
        }
        """
        let info = try JSONDecoder().decode(SystemInfoResponse.self, from: Data(flexJSON.utf8))
        XCTAssertEqual(info.hardwareFeature?.modemReset, true)
        XCTAssertEqual(info.hardwareFeature?.simo, false)
        XCTAssertEqual(info.hardwareFeature?.fan, true)
        XCTAssertEqual(info.hardwareFeature?.nowds, false)
        XCTAssertEqual(info.softwareFeature?.secondwan, true)
        XCTAssertEqual(info.softwareFeature?.passthrough, false)
        XCTAssertEqual(info.softwareFeature?.nomwan, false)
        XCTAssertEqual(info.softwareFeature?.repeaterEap, true)

        let statusJSON = """
        {
          "system": {
            "uptime": 27439.46,
            "timestamp": 1795682566,
            "tzoffset": "+0800",
            "mode": 0,
            "cpu": { "temperature": 73 },
            "load_average": [0, 0.02, 0],
            "memory_buff_cache": 85929984,
            "memory_free": 40730624,
            "memory_total": 506126336
          }
        }
        """
        let status = try JSONDecoder().decode(SystemStatusResponse.self, from: Data(statusJSON.utf8))
        XCTAssertEqual(status.system?.cpu?.temperature, 73)
        XCTAssertEqual(status.system?.mode, 0)

        let loadJSON = """
        {
          "load_average": [0, 0.02, 0],
          "memory_buff_cache": 85929984,
          "memory_free": 40341504,
          "memory_total": 506126336
        }
        """
        let load = try JSONDecoder().decode(SystemLoadResponse.self, from: Data(loadJSON.utf8))
        XCTAssertEqual(load.memoryTotal, 506_126_336)
    }

    func testSystemStatusAndOverviewSnapshotDecodeFlashServicesAndNetworkFlags() throws {
        let infoJSON = """
        {
          "model": "mt3600be",
          "firmware_version": "4.11.0",
          "firmware_date": "2026-11-13 18:17:08",
          "cpu_num": 4,
          "ddns": "xk4cc6a.glddns.com",
          "board_info": {
            "hostname": "GL-MT3600BE",
            "model": "GL.iNet GL-MT3600BE",
            "architecture": "ARMv8",
            "openwrt_version": "OpenWrt 25.12",
            "kernel_version": "6.12.94"
          }
        }
        """
        let statusJSON = """
        {
          "system": {
            "uptime": 86460,
            "mode": 0,
            "cpu": { "temperature": 62.5 },
            "load_average": [0.25, 0.30, 0.28],
            "memory_total": 500000000,
            "memory_free": 200000000,
            "memory_buff_cache": 100000000,
            "flash_total": 100000000,
            "flash_free": 40000000,
            "flash_app": 15000000,
            "lan_ip": "192.168.8.1",
            "guest_ip": "192.168.9.1",
            "netnat_enabled": 1,
            "prio_enabled": true,
            "qos_enabled": false,
            "sqm_enabled": 1,
            "flow_statistics_enabled": true,
            "content_protection_enabled": false,
            "ipv6_enabled": "1",
            "network_quality_enabled": true,
            "time_sync_status": 1,
            "dpi_info": { "status": 1, "lib_version": "1.2.3" }
          },
          "service": [
            { "name": "adguard", "status": 1 },
            { "name": "tor", "status": 0 },
            { "name": "wg_server", "status": 1 }
          ],
          "vpnclient_status": [
            { "tunnel_id": 1, "name": "HK-WG", "type": "wireguard", "status": 1, "enabled": true }
          ],
          "network": [
            { "interface": "wan", "online": true, "up": true }
          ]
        }
        """

        let info = try JSONDecoder().decode(SystemInfoResponse.self, from: Data(infoJSON.utf8))
        let status = try JSONDecoder().decode(SystemStatusResponse.self, from: Data(statusJSON.utf8))
        let snapshot = SystemOverviewSnapshot(info: info, status: status, load: nil)

        XCTAssertEqual(snapshot.systemModeTitle, L10n.Common.routerMode)
        XCTAssertTrue(snapshot.isNetworkOnline)
        XCTAssertEqual(snapshot.lanIP, "192.168.8.1")
        XCTAssertEqual(snapshot.guestIP, "192.168.9.1")
        XCTAssertEqual(snapshot.timeSyncStatus, true)
        XCTAssertTrue(snapshot.netnatEnabled)
        XCTAssertTrue(snapshot.qosEnabled)
        XCTAssertFalse(snapshot.clientSpeedLimitEnabled)
        XCTAssertTrue(snapshot.sqmEnabled)
        XCTAssertTrue(snapshot.ipv6Enabled)
        XCTAssertTrue(snapshot.dpiActivated)
        XCTAssertFalse(snapshot.contentProtectionEnabled)
        XCTAssertTrue(snapshot.flowStatisticsEnabled)
        XCTAssertTrue(snapshot.networkQualityEnabled)

        XCTAssertEqual(snapshot.memoryActiveBytes, 200_000_000)
        XCTAssertEqual(snapshot.memoryActiveRatio ?? 0, 0.4, accuracy: 0.0001)
        XCTAssertEqual(snapshot.memoryCacheRatio ?? 0, 0.2, accuracy: 0.0001)

        XCTAssertEqual(snapshot.flashUsedBytes, 60_000_000)
        XCTAssertEqual(snapshot.flashSystemBytes, 45_000_000)
        XCTAssertEqual(snapshot.flashUsedRatio ?? 0, 0.6, accuracy: 0.0001)
        XCTAssertEqual(snapshot.flashAppRatio ?? 0, 0.15, accuracy: 0.0001)
        XCTAssertEqual(snapshot.flashSystemRatio ?? 0, 0.45, accuracy: 0.0001)

        XCTAssertEqual(snapshot.serviceStatus(named: "adguard"), 1)
        XCTAssertEqual(snapshot.serviceStatus(named: "tor"), 0)
        XCTAssertEqual(snapshot.vpnClientStatuses.first?.name, "HK-WG")
        XCTAssertEqual(snapshot.networkInterfaces.first?.interface, "wan")
    }
}
