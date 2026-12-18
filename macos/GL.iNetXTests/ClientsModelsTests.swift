import Foundation
import XCTest
@testable import GL_iNetX

final class ClientsModelsTests: XCTestCase {
    func testDecodeVerbatimLiveClientsGetListMixedStringAndInt64() throws {
        let json = #"""
        {
          "clients": [
            {
              "limit_tx": 0,
              "ip": "192.168.8.104",
              "total_rx": "174372852",
              "limit_rx": 0,
              "total_tx_init": "141865799",
              "total_tx": "144311910",
              "mac": "C2:29:68:50:6D:14",
              "type": 9,
              "last_update_rate": 1795655012,
              "online_time": 1795009800,
              "remote": false,
              "iface": "mld",
              "tx": 2743,
              "online": true,
              "rx": 3312,
              "blocked": false,
              "total_rx_init": "170895465",
              "ipv6": [
                "fe80:0000:0000:0000:0415:43c6:09cd:d925",
                "240e:0381:7879:9108:cd72:9384:8cf5:af53"
              ],
              "name": "iPhone"
            },
            {
              "limit_tx": 0,
              "ip": "",
              "total_rx": "2321962",
              "limit_rx": 0,
              "total_tx_init": 4391506,
              "total_tx": "4391506",
              "mac": "A0:CE:C8:ED:35:69",
              "ipv6": ["240e:0381:7828:2d01:b9c1:3df1:541f:110a"],
              "last_update_rate": 1795655012,
              "remote": false,
              "iface": "cable",
              "tx": 0,
              "online": false,
              "name": "NekilcMBP",
              "blocked": false,
              "total_rx_init": 2321962,
              "type": 2,
              "online_time": 1795008639,
              "rx": 0
            },
            {
              "limit_tx": 0,
              "ip": "192.168.8.215",
              "online_time": 1795010067,
              "limit_rx": 0,
              "total_tx_init": "762588069",
              "total_tx": "778162169",
              "type": 9,
              "last_update_rate": 1795655012,
              "mac": "06:35:19:2F:4E:68",
              "ipv6": [],
              "remote": true,
              "iface": "mld",
              "tx": 61,
              "online": true,
              "name": "MacBookPro",
              "blocked": false,
              "total_rx_init": "1081267737",
              "rx": 100,
              "total_rx": "1124263971"
            }
          ]
        }
        """#

        let decoded = try JSONDecoder().decode(ClientsListResponse.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.clients.count, 3)

        let iphone = decoded.clients[0]
        XCTAssertEqual(iphone.totalTx.value, 144_311_910)
        XCTAssertEqual(iphone.totalRx.value, 174_372_852)
        XCTAssertEqual(iphone.totalTxInit?.value, 141_865_799)
        XCTAssertTrue(iphone.isRandomMAC) // C2 -> second char '2'
        XCTAssertEqual(iphone.linkDescriptor.iconKey, "wifi-mlo")

        let offlineMBP = decoded.clients[1]
        XCTAssertFalse(offlineMBP.online)
        XCTAssertEqual(offlineMBP.totalTxInit?.value, 4_391_506)
        XCTAssertEqual(offlineMBP.totalRxInit?.value, 2_321_962)
        XCTAssertEqual(offlineMBP.briefIP, "240e:0381:7828:2d01:b9c1:3df1:541f:110a")
        XCTAssertFalse(offlineMBP.isRandomMAC) // A0 -> '0'

        let selfMBP = decoded.clients[2]
        XCTAssertTrue(selfMBP.remote)
        XCTAssertTrue(selfMBP.isRandomMAC) // 06 -> '6'
    }

    func testDecodeVerbatimLiveSystemStatusWithStringDPIStatus() throws {
        let json = #"""
        {
          "system": {
            "mode": 0,
            "netnat_enabled": true,
            "sqm_enabled": false,
            "prio_enabled": false,
            "qos_enabled": false,
            "content_protection_enabled": false,
            "flow_statistics_enabled": false,
            "time_sync_status": true,
            "dpi_info": {
              "status": "0",
              "lib_update_time": "1794565028",
              "lib_version": "20260226_01"
            }
          },
          "network": [
            { "interface": "wan", "online": true, "up": true },
            { "interface": "wwan", "online": false, "up": false }
          ]
        }
        """#

        let decoded = try JSONDecoder().decode(ClientsSystemStatusResponse.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.systemMode, 0)
        XCTAssertTrue(decoded.netnatEnabled)
        XCTAssertFalse(decoded.isDPIActivated)
        XCTAssertEqual(decoded.system?.dpiInfo?.status.value, 0)
        XCTAssertEqual(decoded.system?.dpiInfo?.libVersion, "20260226_01")
        XCTAssertTrue(decoded.isNetworkOnline)
        XCTAssertTrue(decoded.isTimeSynced)
        XCTAssertTrue(decoded.isSpeedLimitBlockedByConflict)
        XCTAssertEqual(decoded.speedLimitConflictReasons, [L10n.Clients.networkAccelerationNetnat])
    }

    func testDecodeVerbatimLiveClientsStatusAndBlackWhiteListOmittedArrays() throws {
        let statusJSON = #"{"cable_total": 0, "auto_remove_offline": false, "wireless_total": 2}"#
        let status = try JSONDecoder().decode(ClientsStatusResponse.self, from: Data(statusJSON.utf8))
        XCTAssertEqual(status.cableTotal, 0)
        XCTAssertEqual(status.wirelessTotal, 2)
        XCTAssertFalse(status.autoRemoveOffline)

        let aclJSON = #"{"mode": "black"}"#
        let acl = try JSONDecoder().decode(BlackWhiteListConfigResponse.self, from: Data(aclJSON.utf8))
        XCTAssertEqual(acl.resolvedMode, .black)
        XCTAssertEqual(acl.blackMac, [])
        XCTAssertEqual(acl.whiteMac, [])
    }

    func testDecodeVerbatimLiveVPNUsingStatusAndTunnel() throws {
        let usingJSON = #"""
        [
          { "mac": "C2:29:68:50:6D:14", "status": 0 },
          { "mac": "A0:CE:C8:ED:35:69", "status": "1" },
          { "mac": "06:35:19:2F:4E:68", "status": 2 }
        ]
        """#
        let statuses = try JSONDecoder().decode([VPNClientUsingStatusItem].self, from: Data(usingJSON.utf8))
        XCTAssertEqual(statuses.count, 3)
        XCTAssertEqual(statuses[0].usingState, .notUse)
        XCTAssertEqual(statuses[1].usingState, .using)
        XCTAssertEqual(statuses[2].usingState, .usingWarn)

        let tunnelJSON = #"""
        {
          "max_tunnels": 5,
          "default_tunnels": [
            {
              "enabled": true,
              "id": "cfg02548a",
              "via": { "via": "novpn" },
              "name": "last sort default policy",
              "killswitch": false,
              "from": { "type": "default" },
              "tunnel_id": 100
            }
          ],
          "tunnels": [
            {
              "enabled": true,
              "id": "cfg_mac1",
              "via": { "via": "wgclient" },
              "name": "MAC Tunnel",
              "killswitch": false,
              "from": { "type": "mac", "mac_list": ["c2:29:68:50:6d:14"] },
              "tunnel_id": 1
            }
          ],
          "global_enabled": false
        }
        """#
        let tunnels = try JSONDecoder().decode(VPNTunnelListResponse.self, from: Data(tunnelJSON.utf8))
        XCTAssertEqual(tunnels.maxTunnels, 5)
        XCTAssertEqual(tunnels.defaultTunnels.first?.tunnelID.intValue, 100)
        XCTAssertEqual(tunnels.tunnels.first?.immutableReason(for: "C2:29:68:50:6D:14"), .currentMacOnly)
        XCTAssertTrue(tunnels.tunnels.first?.isActionable(for: "06:35:19:2F:4E:68") == true)
    }

    func testDecodeFlowStatisticsEmptyArraysAndPopulatedPayloads() throws {
        let emptyTop = try JSONDecoder().decode(EmptyArrayOrObject<TopAppFlowStatsResponse>.self, from: Data("[]".utf8))
        XCTAssertNil(emptyTop.value)

        let emptyFlow = try JSONDecoder().decode(EmptyArrayOrObject<FlowStatsResponse>.self, from: Data("[]".utf8))
        XCTAssertNil(emptyFlow.value)

        let populatedTopJSON = #"""
        {
          "max_bytes": "2048000",
          "top_apps": [
            {
              "application_id": 105,
              "application_name": "youtube",
              "label": "YouTube",
              "time_series": [
                { "start_time": 1795000000, "total": "1024000", "download": 900000, "upload": 124000 }
              ],
              "mac_addresses": {
                "c2:29:68:50:6d:14": { "hostname": "iPhone", "download": "900000", "upload": "124000" }
              }
            }
          ],
          "others": { "download": 1000, "upload": 500, "total": 1500 }
        }
        """#
        let top = try JSONDecoder().decode(EmptyArrayOrObject<TopAppFlowStatsResponse>.self, from: Data(populatedTopJSON.utf8))
        XCTAssertEqual(top.value?.topApps.first?.total.value, 1_024_000)
        XCTAssertEqual(top.value?.topApps.first?.clients.first?.mac, "C2:29:68:50:6D:14")
        XCTAssertEqual(top.value?.others?.total.value, 1500)

        let populatedFlowJSON = #"""
        {
          "applications": [
            {
              "application_id": "-1",
              "application_name": "all_traffic",
              "label": "All",
              "download": "5000",
              "upload": "1000",
              "total": "6000",
              "last_client": "",
              "total_client": 2
            },
            {
              "application_id": "105",
              "application_name": "youtube",
              "label": "YouTube",
              "download": 4000,
              "upload": 500,
              "total": 4500,
              "last_client": "iPhone",
              "total_client": 1
            }
          ]
        }
        """#
        let flow = try JSONDecoder().decode(EmptyArrayOrObject<FlowStatsResponse>.self, from: Data(populatedFlowJSON.utf8))
        XCTAssertEqual(flow.value?.applications.count, 2)
        XCTAssertTrue(flow.value?.applications[0].isTotalRow == true)
        XCTAssertEqual(flow.value?.applications[0].displayLastClient, "/")
        XCTAssertEqual(flow.value?.applications[0].displayTotalClient, "/")
        XCTAssertFalse(flow.value?.applications[1].isUnclassifiedOrTotal ?? true)
    }

    func testDecodeContentProtectionAndParentalControlLiveAndPopulatedPayloads() throws {
        let cpLiveJSON = #"{"enable": false, "category_list": ["gambling", "adult", "malware"], "app_list": []}"#
        let cpLive = try JSONDecoder().decode(ContentProtectionConfigResponse.self, from: Data(cpLiveJSON.utf8))
        XCTAssertFalse(cpLive.enable)
        XCTAssertEqual(cpLive.domainList, [])
        XCTAssertEqual(cpLive.categoryList, ["gambling", "adult", "malware"])

        let cpObjectAppsJSON = #"""
        {
          "enable": true,
          "category_list": ["adult"],
          "app_list": [
            { "name": "tiktok", "label": "TikTok", "icon": "tiktok.png" },
            "youtube"
          ],
          "domain_list": ["ads.example.com"]
        }
        """#
        let cpObj = try JSONDecoder().decode(ContentProtectionConfigResponse.self, from: Data(cpObjectAppsJSON.utf8))
        XCTAssertEqual(cpObj.appList.map(\.name), ["tiktok", "youtube"])
        XCTAssertEqual(cpObj.domainList, ["ads.example.com"])

        let pcLiveJSON = #"{"enable": false, "groups": [], "init": true}"#
        let pcLive = try JSONDecoder().decode(ParentalControlConfigResponse.self, from: Data(pcLiveJSON.utf8))
        XCTAssertFalse(pcLive.enable)
        XCTAssertTrue(pcLive.groups.isEmpty)

        let pcPopulatedJSON = #"""
        {
          "enable": true,
          "init": true,
          "groups": [
            {
              "id": 1,
              "name": "Kids",
              "enabled": true,
              "macs": ["c2:29:68:50:6d:14"],
              "apps": ["tiktok"],
              "blacklist": ["example.com", "[tcp;;443;weibo;;]"],
              "category": ["gambling"],
              "schedules_enabled": true,
              "schedules_days": "customize",
              "schedules": [
                { "week": 7, "enabled": true, "begin": "22:00", "end": "07:00" },
                { "week": 1, "enabled": false, "begin": "22:00", "end": "07:00" }
              ]
            }
          ]
        }
        """#
        let pcPopulated = try JSONDecoder().decode(ParentalControlConfigResponse.self, from: Data(pcPopulatedJSON.utf8))
        XCTAssertEqual(pcPopulated.groups.first?.groupID.intValue, 1)
        XCTAssertEqual(pcPopulated.groups.first?.macs, ["C2:29:68:50:6D:14"])
        XCTAssertEqual(pcPopulated.groups.first?.schedules.first?.week, 7)
        XCTAssertTrue(pcPopulated.groups.first?.schedules.first?.isOvernight == true)
    }

    func testValidationHelpers() {
        // Alias validation
        XCTAssertNil(ClientsValidation.validateAlias(""))
        XCTAssertNil(ClientsValidation.validateAlias("MacBook Pro 14"))
        XCTAssertNotNil(ClientsValidation.validateAlias(String(repeating: "a", count: 33)))
        XCTAssertNotNil(ClientsValidation.validateAlias("My,Device"))
        XCTAssertNotNil(ClientsValidation.validateAlias("My\"Device"))

        // MAC normalization & bulk parsing
        XCTAssertEqual(ClientsValidation.normalizeMAC("aa-bb-cc-dd-ee-ff"), "AA:BB:CC:DD:EE:FF")
        XCTAssertNil(ClientsValidation.normalizeMAC("invalid-mac"))
        let bulk = ClientsValidation.parseBulkMACs("aa-bb-cc-dd-ee-ff, 11:22:33:44:55:66\nAA:BB:CC:DD:EE:FF bad")
        XCTAssertEqual(bulk.valid, ["AA:BB:CC:DD:EE:FF", "11:22:33:44:55:66"])
        XCTAssertEqual(bulk.invalid, ["bad"])
        XCTAssertFalse(bulk.exceedsLimit)

        // Self-MAC protection & 1000 cap
        XCTAssertNotNil(
            ClientsValidation.validateAccessControlList(
                mode: .black,
                macs: ["06:35:19:2F:4E:68"],
                selfMAC: "06:35:19:2F:4E:68"
            )
        )
        XCTAssertNotNil(
            ClientsValidation.validateAccessControlList(
                mode: .white,
                macs: ["AA:BB:CC:DD:EE:FF"],
                selfMAC: "06:35:19:2F:4E:68"
            )
        )
        let overLimitMACs = (0..<1001).map { String(format: "00:11:22:33:%02X:%02X", ($0 >> 8) & 0xFF, $0 & 0xFF) }
        XCTAssertNotNil(
            ClientsValidation.validateAccessControlList(mode: .black, macs: overLimitMACs, selfMAC: nil)
        )

        // Random MAC detection
        XCTAssertTrue(ClientsValidation.isRandomMAC("02:11:22:33:44:55"))
        XCTAssertTrue(ClientsValidation.isRandomMAC("06:11:22:33:44:55"))
        XCTAssertTrue(ClientsValidation.isRandomMAC("0A:11:22:33:44:55"))
        XCTAssertTrue(ClientsValidation.isRandomMAC("0E:11:22:33:44:55"))
        XCTAssertFalse(ClientsValidation.isRandomMAC("A0:CE:C8:ED:35:69"))

        // Speed limits
        XCTAssertEqual(ClientsValidation.validateSpeedLimitInput("").value, 0)
        XCTAssertEqual(ClientsValidation.validateSpeedLimitInput("1024").value, 1024)
        XCTAssertNotNil(ClientsValidation.validateSpeedLimitInput("1073741825").error)
        XCTAssertNotNil(ClientsValidation.validateSpeedLimitInput("abc").error)

        // Content Protection domains vs Parental Control blacklist
        let cpValid = ClientsValidation.validateContentProtectionDomains(
            """
            # comment line
            example.com # inline comment
            192.168.10.20
            10.0.0.0/8
            2001:db8::/32
            """
        )
        XCTAssertNil(cpValid.error)
        XCTAssertEqual(cpValid.entries.count, 5)
        XCTAssertNotNil(ClientsValidation.validateContentProtectionDomains("127.0.0.1").error)

        let pcValid = ClientsValidation.validateParentalBlacklist(
            """
            # comment
            youtube.com
            [tcp;;443;weibo;;]
            """
        )
        XCTAssertNil(pcValid.error)
        XCTAssertEqual(pcValid.entries.count, 3)
        XCTAssertNotNil(ClientsValidation.validateParentalBlacklist("192.168.1.10").error)
        XCTAssertNotNil(ClientsValidation.validateParentalBlacklist("10.0.0.0/8").error)

        // Parental group name UTF-8 byte cap (64 bytes)
        XCTAssertNil(ClientsValidation.validateParentalGroupName("儿童组"))
        XCTAssertNotNil(ClientsValidation.validateParentalGroupName(String(repeating: "中", count: 22))) // 66 bytes

        // Schedule order & everyday week 0
        XCTAssertEqual(ParentalScheduleEntry.customWeekdayOrder, [7, 1, 2, 3, 4, 5, 6])
        XCTAssertEqual(ParentalScheduleEntry.defaultEverydaySchedules().first?.week, 0)

        // Error mapping
        XCTAssertTrue(ClientsErrorMapper.mapStaticBindCode(-21)?.contains("-21") == true)
        XCTAssertTrue(ClientsErrorMapper.mapStaticBindCode(-22)?.contains("-22") == true)
        XCTAssertTrue(ClientsErrorMapper.mapStaticBindCode(-23)?.contains("-23") == true)
        XCTAssertTrue(ClientsErrorMapper.mapDPIEnableStatus(-10)?.contains("-10") == true)
    }

    // MARK: - Iteration 2 Regression Tests

    func testVPNTunnelExcludeMacNotInvertedAndCurrentMacOnlySelected() throws {
        let targetMAC = "C2:29:68:50:6D:14"
        let otherMAC = "AA:BB:CC:DD:EE:FF"

        let excludeIncluded = VPNTunnelSummary(
            tunnelID: ClientsFlexibleID(1),
            name: "ExcludeIncluded",
            from: VPNTunnelFrom(type: "exclude_mac", macList: [targetMAC, otherMAC])
        )
        XCTAssertTrue(excludeIncluded.isIncludedInMACList(for: targetMAC))
        XCTAssertTrue(excludeIncluded.isSelected(for: targetMAC))
        XCTAssertTrue(excludeIncluded.isActionable(for: targetMAC))

        let excludeNotIncluded = VPNTunnelSummary(
            tunnelID: ClientsFlexibleID(2),
            name: "ExcludeNotIncluded",
            from: VPNTunnelFrom(type: "exclude_mac", macList: [otherMAC])
        )
        XCTAssertFalse(excludeNotIncluded.isIncludedInMACList(for: targetMAC))
        XCTAssertFalse(excludeNotIncluded.isSelected(for: targetMAC))
        XCTAssertTrue(excludeNotIncluded.isActionable(for: targetMAC))

        let macOnlyImmutable = VPNTunnelSummary(
            tunnelID: ClientsFlexibleID(3),
            name: "MacOnlyImmutable",
            from: VPNTunnelFrom(type: "mac", macList: [targetMAC])
        )
        XCTAssertEqual(macOnlyImmutable.immutableReason(for: targetMAC), .currentMacOnly)
        XCTAssertTrue(macOnlyImmutable.isIncludedInMACList(for: targetMAC))

        let excludeOnlyImmutable = VPNTunnelSummary(
            tunnelID: ClientsFlexibleID(4),
            name: "ExcludeOnlyImmutable",
            from: VPNTunnelFrom(type: "exclude_mac", macList: [targetMAC])
        )
        XCTAssertEqual(excludeOnlyImmutable.immutableReason(for: targetMAC), .currentMacOnly)
        XCTAssertTrue(excludeOnlyImmutable.isIncludedInMACList(for: targetMAC))

        let defaultTunnel = VPNTunnelSummary(
            tunnelID: ClientsFlexibleID(100),
            name: "Default",
            from: VPNTunnelFrom(type: "default")
        )
        XCTAssertEqual(defaultTunnel.immutableReason(for: targetMAC), .mode)
        XCTAssertFalse(defaultTunnel.isIncludedInMACList(for: targetMAC))
    }

    func testClientsFlexibleIntDoesNotTrapOnDoubleIntMaxBoundary() throws {
        XCTAssertThrowsError(
            try JSONDecoder().decode(ClientsFlexibleInt.self, from: Data("9223372036854775808.0".utf8))
        ) { error in
            XCTAssertTrue(error is DecodingError)
        }
        XCTAssertThrowsError(
            try JSONDecoder().decode(ClientsFlexibleInt.self, from: Data("\"9223372036854775808.0\"".utf8))
        ) { error in
            XCTAssertTrue(error is DecodingError)
        }
        XCTAssertThrowsError(
            try JSONDecoder().decode(ClientsFlexibleInt.self, from: Data("1e30".utf8))
        ) { error in
            XCTAssertTrue(error is DecodingError)
        }

        let validInt = try JSONDecoder().decode(ClientsFlexibleInt.self, from: Data("42".utf8))
        XCTAssertEqual(validInt.value, 42)
        let validString = try JSONDecoder().decode(ClientsFlexibleInt.self, from: Data("\"1\"".utf8))
        XCTAssertEqual(validString.value, 1)
        let validDouble = try JSONDecoder().decode(ClientsFlexibleInt.self, from: Data("-5.0".utf8))
        XCTAssertEqual(validDouble.value, -5)

        let dpiOverflow = try JSONDecoder().decode(
            DPIBaseServiceInfo.self,
            from: Data(#"{"status": 9223372036854775808.0}"#.utf8)
        )
        XCTAssertEqual(dpiOverflow.status.value, 0)
    }

    func testCleanDomainLinesPreservesCIDRsAndCleansURLs() {
        let input = "https://bad.example.com:8443/path?a=1\n10.0.0.0/8\n2001:db8::/32"
        let cleaned = ClientsValidation.cleanDomainLines(input)
        XCTAssertEqual(cleaned, "bad.example.com\n10.0.0.0/8\n2001:db8::/32")

        let extraInput = "http://10.0.0.0/8?foo=1\n10.0.0.0/8 # corp subnet\nhttps://[2001:db8::1]:8443/login"
        let extraCleaned = ClientsValidation.cleanDomainLines(extraInput)
        XCTAssertEqual(extraCleaned, "10.0.0.0/8\n10.0.0.0/8 # corp subnet\n2001:db8::1")
    }

    func testMaxDomainLinesAccepts10000LinesWithTrailingNewline() {
        let tenThousandLines = (0..<10_000).map { "rule\($0).example.com" }.joined(separator: "\n")
        let withTrailingLF = tenThousandLines + "\n"
        let withTrailingCRLF = tenThousandLines + "\r\n"

        let cpLF = ClientsValidation.validateContentProtectionDomains(withTrailingLF)
        XCTAssertNil(cpLF.error)
        XCTAssertEqual(cpLF.entries.count, 10_000)

        let cpCRLF = ClientsValidation.validateContentProtectionDomains(withTrailingCRLF)
        XCTAssertNil(cpCRLF.error)
        XCTAssertEqual(cpCRLF.entries.count, 10_000)

        let pcLF = ClientsValidation.validateParentalBlacklist(withTrailingLF)
        XCTAssertNil(pcLF.error)
        XCTAssertEqual(pcLF.entries.count, 10_000)

        let tenThousandOneLines = tenThousandLines + "\nextra.example.com\n"
        XCTAssertNotNil(ClientsValidation.validateContentProtectionDomains(tenThousandOneLines).error)
        XCTAssertNotNil(ClientsValidation.validateParentalBlacklist(tenThousandOneLines).error)
    }

    func testParentalScheduleTimeValidation() {
        XCTAssertTrue(ClientsValidation.isValidScheduleTime("00:00"))
        XCTAssertTrue(ClientsValidation.isValidScheduleTime("07:00"))
        XCTAssertTrue(ClientsValidation.isValidScheduleTime("22:00"))
        XCTAssertTrue(ClientsValidation.isValidScheduleTime("23:59"))

        XCTAssertFalse(ClientsValidation.isValidScheduleTime("99:99"))
        XCTAssertFalse(ClientsValidation.isValidScheduleTime("abc"))
        XCTAssertFalse(ClientsValidation.isValidScheduleTime("9:00"))
        XCTAssertFalse(ClientsValidation.isValidScheduleTime("24:00"))
        XCTAssertFalse(ClientsValidation.isValidScheduleTime("12:60"))
        XCTAssertFalse(ClientsValidation.isValidScheduleTime(""))

        let invalidSchedule = [ParentalScheduleEntry(week: 0, enabled: true, begin: "99:99", end: "abc")]
        XCTAssertNotNil(ClientsValidation.validateParentalSchedules(schedulesEnabled: true, schedules: invalidSchedule))
        XCTAssertNil(ClientsValidation.validateParentalSchedules(schedulesEnabled: false, schedules: invalidSchedule))

        let validSchedule = [ParentalScheduleEntry(week: 0, enabled: true, begin: "22:00", end: "07:00")]
        XCTAssertNil(ClientsValidation.validateParentalSchedules(schedulesEnabled: true, schedules: validSchedule))
    }

    func testAccessControlWhitelist999PlusAutoSelfMACCap() {
        let selfMAC = "06:35:19:2F:4E:68"
        let other999 = (0..<999).map { String(format: "00:11:22:33:%02X:%02X", ($0 >> 8) & 0xFF, $0 & 0xFF) }
        let other1000 = (0..<1000).map { String(format: "00:11:22:33:%02X:%02X", ($0 >> 8) & 0xFF, $0 & 0xFF) }

        let ok999 = ClientsValidation.prepareAccessControlMACsForSave(mode: .white, macs: other999, selfMAC: selfMAC)
        XCTAssertNil(ok999.error)
        XCTAssertEqual(ok999.macs.count, 1000)
        XCTAssertEqual(ok999.macs.first, selfMAC)

        let fail1000 = ClientsValidation.prepareAccessControlMACsForSave(mode: .white, macs: other1000, selfMAC: selfMAC)
        XCTAssertNotNil(fail1000.error)

        let okWithSelfIncluded = ClientsValidation.prepareAccessControlMACsForSave(
            mode: .white,
            macs: other999 + [selfMAC],
            selfMAC: selfMAC
        )
        XCTAssertNil(okWithSelfIncluded.error)
        XCTAssertEqual(okWithSelfIncluded.macs.count, 1000)
    }
}
