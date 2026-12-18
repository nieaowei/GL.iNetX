import Foundation
import XCTest
@testable import GL_iNetX

@MainActor
final class T2_NetworkTests: XCTestCase {
    private static let fastF211Timing = NetworkF211ViewModel.TimingConfiguration(
        upnpPollInterval: .seconds(60),
        edgeRouterPollInterval: .seconds(60),
        speedtestPollInterval: .milliseconds(5),
        ipv6PostSaveDelay: .zero,
        igmpSettleDelay: .zero,
        netAdvancedSettleDelay: .zero,
        networkQualityEnableDelay: .zero
    )

    // MARK: - Feature #28: LAN / DHCP / VLAN Subnets

    func test_T2_28_A_vlanDeleteFixedSubnetErrMinus17And1006() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF29ViewModel(rpcClient: client, toastManager: toast)
        defer { vm.stopDNSPolling() }

        // Harness returns err_code: -17 when attempting to delete fixed subnets
        let fixedErr17 = await vm.removeCustomSubnet(name: "main")
        XCTAssertFalse(fixedErr17)
        XCTAssertEqual(toast.currentToast?.style, .error)

        toast.dismiss()
        harness.injectAPIError(for: "vlan_subnet.remove_custom_subnet", errCode: 1006, errMsg: "Fixed subnet cannot be removed")
        let fixedErr1006 = await vm.removeCustomSubnet(name: "guest")
        XCTAssertFalse(fixedErr1006)
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    func test_T2_28_B_vlanDeleteBoundSubnetErrMinus16And1005() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF29ViewModel(rpcClient: client, toastManager: toast)
        defer { vm.stopDNSPolling() }

        harness.injectAPIError(for: "vlan_subnet.remove_custom_subnet", errCode: -16, errMsg: "Port bound")
        let errMinus16 = await vm.removeCustomSubnet(name: "vlan20")
        XCTAssertFalse(errMinus16)
        XCTAssertEqual(toast.currentToast?.style, .error)

        toast.dismiss()
        harness.injectAPIError(for: "vlan_subnet.remove_custom_subnet", errCode: 1005, errMsg: "Bound port exists")
        let err1005 = await vm.removeCustomSubnet(name: "vlan20")
        XCTAssertFalse(err1005)
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    func test_T2_28_C_vlanIPConflictMinus23AndNameConflict1008() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF29ViewModel(rpcClient: client, toastManager: toast)
        defer { vm.stopDNSPolling() }

        let params = NetworkAddCustomSubnetParams(
            name: "vlan20",
            ip: "192.168.8.1",
            gateway: "",
            netmask: "255.255.255.0",
            vlanID: 20,
            wanAccessMode: 0,
            dhcpEnable: true,
            leasetime: "12h",
            isolate: false,
            dns: [],
            lpr: [],
            transferEnable: 0,
            dhcpStartIP: "192.168.8.100",
            dhcpEndIP: "192.168.8.249",
            bindPorts: []
        )

        harness.injectAPIError(for: "vlan_subnet.add_custom_subnet", errCode: -23, errMsg: "IP conflict")
        let errMinus23 = await vm.addCustomSubnet(params)
        XCTAssertFalse(errMinus23)
        XCTAssertEqual(toast.currentToast?.style, .error)

        toast.dismiss()
        harness.injectAPIError(for: "vlan_subnet.add_custom_subnet", errCode: 1008, errMsg: "Name conflict")
        let err1008 = await vm.addCustomSubnet(params)
        XCTAssertFalse(err1008)
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    func test_T2_28_D_vlanInvalidDHCPRangeStartGtEnd() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF29ViewModel(rpcClient: client, toastManager: toast)
        defer { vm.stopDNSPolling() }

        await vm.loadVLANData(systemInfo: nil)

        let invertedDHCP = NetworkVLANHelpers.validateSubnetDraft(
            isCustom: true,
            isMain: false,
            supportsVLAN: true,
            displayName: "Lab",
            ip: "192.168.11.1",
            netmask: "255.255.255.0",
            vlanID: 11,
            dhcpEnable: true,
            dhcpStartIP: "192.168.11.200",
            dhcpEndIP: "192.168.11.50",
            leaseMinutes: 720,
            gateway: "",
            dns1: "",
            dns2: "",
            lprList: [],
            existingSubnets: vm.subnets,
            editingOriginalVLANID: nil
        )
        XCTAssertNotNil(invertedDHCP)

        let outOfRangeVLAN = NetworkVLANHelpers.validateSubnetDraft(
            isCustom: true,
            isMain: false,
            supportsVLAN: true,
            displayName: "Lab",
            ip: "192.168.11.1",
            netmask: "255.255.255.0",
            vlanID: 5,
            dhcpEnable: true,
            dhcpStartIP: "192.168.11.50",
            dhcpEndIP: "192.168.11.200",
            leaseMinutes: 720,
            gateway: "",
            dns1: "",
            dns2: "",
            lprList: [],
            existingSubnets: vm.subnets,
            editingOriginalVLANID: nil
        )
        XCTAssertNotNil(outOfRangeVLAN)
    }

    func test_T2_28_E_vlanNotFoundMinus20() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF29ViewModel(rpcClient: client, toastManager: toast)
        defer { vm.stopDNSPolling() }

        let updateParams = NetworkUpdateCustomSubnetParams(
            name: "missing_vlan",
            displayName: "missing_vlan",
            ip: "192.168.22.1",
            gateway: "",
            netmask: "255.255.255.0",
            vlanID: 22,
            wanAccessMode: 0,
            dhcpEnable: true,
            leasetime: "12h",
            isolate: false,
            dns: [],
            lpr: [],
            transferEnable: 0,
            dhcpStartIP: "192.168.22.100",
            dhcpEndIP: "192.168.22.249",
            bindPorts: []
        )

        // Harness returns err_code: -20 when subnet does not exist
        let ok = await vm.updateCustomSubnet(updateParams)
        XCTAssertFalse(ok)
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    // MARK: - Feature #29: DNS

    func test_T2_29_A_dnsEncryptedProtoFailMinus4() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF29ViewModel(rpcClient: client, toastManager: toast)
        defer { vm.stopDNSPolling() }

        harness.injectAPIError(for: "dns.set_config", errCode: -4, errMsg: "Protocol not supported")
        let params = NetworkDNSSetManualParams(
            manualEnable: true,
            overrideVPN: true,
            manualLocalDNS: false,
            manualType: .secure,
            manualList: [],
            provider: "cloudflare",
            proto: "doh",
            controldType: 1,
            controldID: "",
            freeControlDID: "",
            nextdnsID: "",
            dnsServer: "Standard",
            secureManualList: []
        )
        let ok = await vm.saveDNSManualConfig(params)
        XCTAssertFalse(ok)
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    func test_T2_29_B_dnsValidationFailMinus5() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF29ViewModel(rpcClient: client, toastManager: toast)
        defer { vm.stopDNSPolling() }

        harness.injectAPIError(for: "dns.set_config", errCode: -5, errMsg: "DNS validation failed")
        let params = NetworkDNSSetManualParams(
            manualEnable: true,
            overrideVPN: true,
            manualLocalDNS: false,
            manualType: .manual,
            manualList: ["1.1.1.1"],
            provider: "",
            proto: "",
            controldType: 1,
            controldID: "",
            freeControlDID: "",
            nextdnsID: "",
            dnsServer: "",
            secureManualList: []
        )
        let ok = await vm.saveDNSManualConfig(params)
        XCTAssertFalse(ok)
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    func test_T2_29_C_dnsInvalidManualIPv4Address() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF29ViewModel(rpcClient: client, toastManager: toast)
        defer { vm.stopDNSPolling() }

        let invalidParams = NetworkDNSSetManualParams(
            manualEnable: true,
            overrideVPN: true,
            manualLocalDNS: false,
            manualType: .manual,
            manualList: ["999.999.1.1"],
            provider: "",
            proto: "",
            controldType: 1,
            controldID: "",
            freeControlDID: "",
            nextdnsID: "",
            dnsServer: "",
            secureManualList: []
        )
        let ok = await vm.saveDNSManualConfig(invalidParams)
        XCTAssertFalse(ok)
        XCTAssertFalse(harness.hasRPCCall(module: "dns", method: "set_config"))
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    func test_T2_29_D_dnsEmptyProvidersArray() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF29ViewModel(rpcClient: client, toastManager: toast)
        defer { vm.stopDNSPolling() }

        harness.injectRawJSON(for: "dns.get_info", data: Data("[]".utf8))
        await vm.loadDNSData(systemInfo: nil)

        XCTAssertTrue(vm.hasLoadedDNS)
        XCTAssertTrue(vm.dnsProviders.isEmpty)
        XCTAssertNil(vm.dnsErrorMessage)
    }

    func test_T2_29_E_dnsHostsEmptyOrLargeContentAndInvalidLine() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF29ViewModel(rpcClient: client, toastManager: toast)
        defer { vm.stopDNSPolling() }

        let emptySaved = await vm.saveDNSHosts("")
        XCTAssertTrue(emptySaved)
        XCTAssertEqual(vm.hostsContent, "")

        let multiline = "127.0.0.1 localhost\n::1 localhost\n192.168.8.10 nas.lan\n"
        let multiSaved = await vm.saveDNSHosts(multiline)
        XCTAssertTrue(multiSaved)
        XCTAssertEqual(vm.hostsContent, multiline)

        // Invalid line without hostname rejected before RPC
        harness.clearRecordedCalls()
        toast.dismiss()
        let invalidSaved = await vm.saveDNSHosts("192.168.8.10\n")
        XCTAssertFalse(invalidSaved)
        XCTAssertFalse(harness.hasRPCCall(module: "dns", method: "set_host"))
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    // MARK: - Feature #30: Ethernet Port Management & MAC Clone

    func test_T2_30_A_portsCannotSwitchSoleWANWithoutLan() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF210ViewModel(rpcClient: client, toastManager: toast)

        let params = NetworkEthernetSetPortConfigParams(
            name: "wan",
            mode: "lan",
            macaddr: nil,
            vlanMode: "Standard",
            pvid: 1,
            trunkTag: nil
        )

        harness.injectAPIError(for: "cable.set_port_config", errCode: -3, errMsg: "Cable inserted")
        let errMinus3 = await vm.saveEthernetPortConfig(params)
        XCTAssertFalse(errMinus3)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(toast.currentToast?.message.contains("-3") ?? false)

        toast.dismiss()
        harness.injectAPIError(for: "cable.set_port_config", errCode: -4, errMsg: "Operation not supported")
        let errMinus4 = await vm.saveEthernetPortConfig(params)
        XCTAssertFalse(errMinus4)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(toast.currentToast?.message.contains("-4") ?? false)
    }

    func test_T2_30_B_portsVLANTagErrors20015003To20015018() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF210ViewModel(rpcClient: client, toastManager: toast)

        await vm.loadEthernetPortsData(systemInfo: nil)
        let lanPort = try XCTUnwrap(vm.ethernetPorts.first(where: { $0.name == "secondwan" }))

        // Client validation rejects PVID 0 in Standard mode and empty trunkTags in Multiple VLANs mode
        let pvidZeroErr = NetworkF210Validation.validateEthernetPortSave(
            port: lanPort,
            allPorts: vm.ethernetPorts,
            targetMode: .lan,
            macMode: .default,
            cloneMAC: "",
            autoUpdateMAC: false,
            updateDays: 7,
            lanVLANMode: .standard,
            pvid: 0,
            trunkTags: [],
            supportsVLAN: true
        )
        XCTAssertNotNil(pvidZeroErr)

        let emptyTrunkErr = NetworkF210Validation.validateEthernetPortSave(
            port: lanPort,
            allPorts: vm.ethernetPorts,
            targetMode: .lan,
            macMode: .default,
            cloneMAC: "",
            autoUpdateMAC: false,
            updateDays: 7,
            lanVLANMode: .multipleVLANs,
            pvid: 1,
            trunkTags: [],
            supportsVLAN: true
        )
        XCTAssertNotNil(emptyTrunkErr)

        // RPC errors 20015003 and 20015018 mapped cleanly
        let params = NetworkEthernetSetPortConfigParams(
            name: "secondwan",
            mode: "lan",
            macaddr: nil,
            vlanMode: "Multiple VLANs",
            pvid: 10,
            trunkTag: [20]
        )
        harness.injectAPIError(for: "cable.set_port_config", errCode: 20015003, errMsg: "Invalid port")
        let err5003 = await vm.saveEthernetPortConfig(params)
        XCTAssertFalse(err5003)
        XCTAssertTrue(toast.currentToast?.message.contains("20015003") ?? false)

        toast.dismiss()
        harness.injectAPIError(for: "cable.set_port_config", errCode: 20015018, errMsg: "Duplicate secondwan")
        let err5018 = await vm.saveEthernetPortConfig(params)
        XCTAssertFalse(err5018)
        XCTAssertTrue(toast.currentToast?.message.contains("20015018") ?? false)
    }

    func test_T2_30_C_portsInvalidMACClone20014007() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF210ViewModel(rpcClient: client, toastManager: toast)

        await vm.loadEthernetPortsData(systemInfo: nil)
        let wanPort = try XCTUnwrap(vm.ethernetPorts.first(where: { $0.name == "wan" }))

        let badMACErr = NetworkF210Validation.validateEthernetPortSave(
            port: wanPort,
            allPorts: vm.ethernetPorts,
            targetMode: .wan,
            macMode: .clone,
            cloneMAC: "12:34",
            autoUpdateMAC: false,
            updateDays: 7,
            lanVLANMode: .standard,
            pvid: 1,
            trunkTags: [],
            supportsVLAN: true
        )
        XCTAssertNotNil(badMACErr)

        let multicastMACErr = NetworkF210Validation.validateEthernetPortSave(
            port: wanPort,
            allPorts: vm.ethernetPorts,
            targetMode: .wan,
            macMode: .clone,
            cloneMAC: "01:00:5E:00:00:01",
            autoUpdateMAC: false,
            updateDays: 7,
            lanVLANMode: .standard,
            pvid: 1,
            trunkTags: [],
            supportsVLAN: true
        )
        XCTAssertNotNil(multicastMACErr)

        harness.injectAPIError(for: "cable.set_port_config", errCode: 20014007, errMsg: "TAP-S2S active")
        let err4007 = await vm.saveEthernetPortConfig(
            NetworkEthernetSetPortConfigParams(
                name: "wan",
                mode: "wan",
                macaddr: NetworkEthernetSetPortMACPayload(mode: "clone", macaddr: "02:11:22:33:44:55", update: nil, period: nil),
                vlanMode: nil,
                pvid: nil,
                trunkTag: nil
            )
        )
        XCTAssertFalse(err4007)
        XCTAssertTrue(toast.currentToast?.message.contains("20014007") ?? false)
    }

    func test_T2_30_D_portsDownLinkSpeedZero() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF210ViewModel(rpcClient: client, toastManager: toast)

        harness.injectRawJSON(
            for: "cable.get_ports_status",
            data: MT3600BEFixtures.data(#"{"ports":[{"name":"wan","mode":"wan","speed":0},{"name":"secondwan","mode":"lan","speed":0}]}"#)
        )
        await vm.loadEthernetPortsData(systemInfo: nil)

        let wan = try XCTUnwrap(vm.ethernetPorts.first(where: { $0.name == "wan" }))
        XCTAssertFalse(wan.isLinkUp)
        XCTAssertEqual(wan.linkStatusText, L10n.Common.disconnected)
        XCTAssertEqual(wan.negotiatedRateText, "--")
    }

    func test_T2_30_E_portsTrunkTagConflict() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF210ViewModel(rpcClient: client, toastManager: toast)

        await vm.loadEthernetPortsData(systemInfo: nil)
        let lanPort = try XCTUnwrap(vm.ethernetPorts.first(where: { $0.name == "secondwan" }))

        let conflictErr = NetworkF210Validation.validateEthernetPortSave(
            port: lanPort,
            allPorts: vm.ethernetPorts,
            targetMode: .lan,
            macMode: .default,
            cloneMAC: "",
            autoUpdateMAC: false,
            updateDays: 7,
            lanVLANMode: .multipleVLANs,
            pvid: 10,
            trunkTags: [10, 20],
            supportsVLAN: true
        )
        XCTAssertNotNil(conflictErr)
        XCTAssertTrue(conflictErr?.contains("10") ?? false)
    }

    // MARK: - Feature #31: Port Forwarding, DMZ, Open Ports & Admin Access

    func test_T2_31_A_localAccessPortConflictsErrMinus1ToMinus4() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF210ViewModel(rpcClient: client, toastManager: toast)

        let validParams = NetworkLocalAccessSetConfigParams(
            redirectHTTPS: true,
            httpPort: 80,
            httpsPort: 443,
            luciRedirectHTTPS: false,
            luciHTTPPort: 8080,
            luciHTTPSPort: 8443,
            sshPort: 22,
            sessionTimeout: 300,
            sshEnabled: true
        )

        for code in [-1, -2, -3, -4] {
            toast.dismiss()
            harness.injectAPIError(for: "local-access.set_config", errCode: code, errMsg: "Port or password error \(code)")
            let ok = await vm.saveLocalAccessConfig(validParams)
            XCTAssertFalse(ok)
            XCTAssertEqual(toast.currentToast?.style, .error)
            XCTAssertTrue(toast.currentToast?.message.contains("\(code)") ?? false)
        }
    }

    func test_T2_31_B_localAccessPortBounds0Or65536() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF210ViewModel(rpcClient: client, toastManager: toast)

        let port0 = await vm.saveLocalAccessConfig(NetworkLocalAccessSetConfigParams(
            redirectHTTPS: true, httpPort: 0, httpsPort: 443, luciRedirectHTTPS: false,
            luciHTTPPort: 8080, luciHTTPSPort: 8443, sshPort: 22, sessionTimeout: 300, sshEnabled: true
        ))
        XCTAssertFalse(port0)

        let port65536 = await vm.saveLocalAccessConfig(NetworkLocalAccessSetConfigParams(
            redirectHTTPS: true, httpPort: 65536, httpsPort: 443, luciRedirectHTTPS: false,
            luciHTTPPort: 8080, luciHTTPSPort: 8443, sshPort: 22, sessionTimeout: 300, sshEnabled: true
        ))
        XCTAssertFalse(port65536)

        let duplicatePort = await vm.saveLocalAccessConfig(NetworkLocalAccessSetConfigParams(
            redirectHTTPS: true, httpPort: 443, httpsPort: 443, luciRedirectHTTPS: false,
            luciHTTPPort: 8080, luciHTTPSPort: 8443, sshPort: 22, sessionTimeout: 300, sshEnabled: true
        ))
        XCTAssertFalse(duplicatePort)

        XCTAssertFalse(harness.hasRPCCall(module: "local-access", method: "set_config"))
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    func test_T2_31_C_localAccessSessionTimeoutZeroOrNegative() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF210ViewModel(rpcClient: client, toastManager: toast)

        let zeroTimeout = await vm.saveLocalAccessConfig(NetworkLocalAccessSetConfigParams(
            redirectHTTPS: true, httpPort: 80, httpsPort: 443, luciRedirectHTTPS: false,
            luciHTTPPort: 8080, luciHTTPSPort: 8443, sshPort: 22, sessionTimeout: 0, sshEnabled: true
        ))
        XCTAssertFalse(zeroTimeout)

        let negativeTimeout = await vm.saveLocalAccessConfig(NetworkLocalAccessSetConfigParams(
            redirectHTTPS: true, httpPort: 80, httpsPort: 443, luciRedirectHTTPS: false,
            luciHTTPPort: 8080, luciHTTPSPort: 8443, sshPort: 22, sessionTimeout: -60, sshEnabled: true
        ))
        XCTAssertFalse(negativeTimeout)

        let nonMultiple = await vm.saveLocalAccessConfig(NetworkLocalAccessSetConfigParams(
            redirectHTTPS: true, httpPort: 80, httpsPort: 443, luciRedirectHTTPS: false,
            luciHTTPPort: 8080, luciHTTPSPort: 8443, sshPort: 22, sessionTimeout: 90, sshEnabled: true
        ))
        XCTAssertFalse(nonMultiple)

        XCTAssertFalse(harness.hasRPCCall(module: "local-access", method: "set_config"))
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    func test_T2_31_D_portForwardInvalidPortRangeOrDMZEmptyIP() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF210ViewModel(rpcClient: client, toastManager: toast)

        let dmzEmptyIP = await vm.saveDMZ(enabled: true, destIP: "", priority: false)
        XCTAssertFalse(dmzEmptyIP)
        XCTAssertFalse(harness.hasRPCCall(module: "firewall", method: "set_dmz"))
        XCTAssertEqual(toast.currentToast?.style, .error)

        let invertedRangeErr = NetworkF210Validation.validatePortForwardDraft(
            name: "Web",
            srcZone: "wan",
            srcDport: "8080-80",
            destZone: "lan",
            destIP: "192.168.8.50",
            destPort: "8080-80"
        )
        XCTAssertNotNil(invertedRangeErr)
        XCTAssertNil(NetworkF210Validation.parsePortOrRange("8080-80"))
    }

    func test_T2_31_E_wanAccessWhitelistInvalidCIDR() async throws {
        XCTAssertNotNil(NetworkF210Validation.validateWANWhitelistEntry(ipaddr: "invalid-cidr", name: "bad"))
        XCTAssertNotNil(NetworkF210Validation.validateWANWhitelistEntry(ipaddr: "203.0.113.0/24", name: "cidr"))
        XCTAssertNil(NetworkF210Validation.validateWANWhitelistEntry(ipaddr: "203.0.113.10", name: "office"))
    }

    // MARK: - Feature #32: MAC / IP Access Control (ACL)

    func test_T2_32_A_aclEmptyRuleArray() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF210ViewModel(rpcClient: client, toastManager: toast)

        harness.injectRawJSON(for: "firewall.get_acl_rule_list", data: Data("[]".utf8))
        await vm.loadACLData(systemInfo: nil)

        XCTAssertTrue(vm.hasLoadedACL)
        XCTAssertTrue(vm.aclRuleList.isEmpty)
        XCTAssertNil(vm.aclErrorMessage)
    }

    func test_T2_32_B_aclNameOver32BytesOrEmpty() async throws {
        let emptyErr = NetworkF210Validation.validateACLDraft(
            name: "   ",
            family: .ipv4,
            proto: .tcp,
            srcZone: "guest",
            srcIPs: [""],
            srcPort: "",
            destZone: "lan",
            destIPs: [""],
            destPort: "443",
            existingRules: [],
            editingRuleID: nil
        )
        XCTAssertNotNil(emptyErr)

        // 11 CJK characters = 33 UTF-8 bytes (> 32 byte limit)
        let over32BytesName = String(repeating: "中", count: 11)
        XCTAssertEqual(over32BytesName.utf8.count, 33)
        let longErr = NetworkF210Validation.validateACLDraft(
            name: over32BytesName,
            family: .ipv4,
            proto: .tcp,
            srcZone: "guest",
            srcIPs: [""],
            srcPort: "",
            destZone: "lan",
            destIPs: [""],
            destPort: "443",
            existingRules: [],
            editingRuleID: nil
        )
        XCTAssertNotNil(longErr)
    }

    func test_T2_32_C_aclInvalidSrcOrDestCIDR() async throws {
        let badSrcErr = NetworkF210Validation.validateACLDraft(
            name: "BadSrc",
            family: .ipv4,
            proto: .any,
            srcZone: "guest",
            srcIPs: ["192.168.1.999/24"],
            srcPort: "",
            destZone: "lan",
            destIPs: ["192.168.8.0/24"],
            destPort: "",
            existingRules: [],
            editingRuleID: nil
        )
        XCTAssertNotNil(badSrcErr)

        let badDestErr = NetworkF210Validation.validateACLDraft(
            name: "BadDest",
            family: .ipv6,
            proto: .any,
            srcZone: "guest",
            srcIPs: ["fd00::/64"],
            srcPort: "",
            destZone: "lan",
            destIPs: ["192.168.8.1"],
            destPort: "",
            existingRules: [],
            editingRuleID: nil
        )
        XCTAssertNotNil(badDestErr)
    }

    func test_T2_32_D_aclDeleteNonExistentRuleRPCError() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF210ViewModel(rpcClient: client, toastManager: toast)

        harness.injectAPIError(for: "firewall.delete_acl_rule", errCode: -1, errMsg: "ACL rule not found")
        let ok = await vm.deleteACLRule(id: NetworkFlexibleID("nonexistent"))

        XCTAssertFalse(ok)
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    func test_T2_32_E_aclEmptyARPAndIPv6Neighbors() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF210ViewModel(rpcClient: client, toastManager: toast)

        harness.injectRawJSON(for: "network.get_arp_list", data: Data(#"{"entries":[]}"#.utf8))
        harness.injectRawJSON(for: "network.get_ipv6_neigh_list", data: Data(#"{"entries":[]}"#.utf8))
        await vm.loadACLData(systemInfo: nil)

        XCTAssertTrue(vm.hasLoadedACL)
        XCTAssertTrue(vm.arpEntries.isEmpty)
        XCTAssertTrue(vm.ipv6NeighEntries.isEmpty)
        XCTAssertNil(vm.aclErrorMessage)
    }

    // MARK: - Feature #33: UPnP, IPv6, IGMP, EdgeRouter, NAT

    func test_T2_33_A_netnatConflictMinus1WithQoSSQM() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF211ViewModel(rpcClient: client, toastManager: toast, timing: Self.fastF211Timing)
        defer { vm.stopAllPolling() }

        // Client-side conflict detection when QoS is enabled in system status
        let qosActiveStatus = """
        {"system":{"mode":0,"ipv6_enabled":false,"qos_enabled":true,"prio_enabled":false,"sqm_enabled":false,"netnat_enabled":false,"dpi_info":{"status":1,"lib_version":"20260226_01"}},"service":[],"network":[]}
        """
        harness.injectRawJSON(for: "system.get_status", data: MT3600BEFixtures.data(qosActiveStatus))
        await vm.loadNetNATData(systemInfo: nil)

        let blockedLocally = await vm.saveNetNATConfig(enable: true, actype: 1, wifiReload: false)
        XCTAssertFalse(blockedLocally)
        XCTAssertFalse(harness.hasRPCCall(module: "network", method: "set_netnat_config"))
        XCTAssertEqual(toast.currentToast?.style, .error)

        // Server-side -1 conflict mapping when local status was clear
        harness.clearInjections()
        toast.dismiss()
        await vm.loadNetNATData(systemInfo: nil)
        harness.injectAPIError(for: "network.set_netnat_config", errCode: -1, errMsg: "Conflict features: qos")
        let serverConflict = await vm.saveNetNATConfig(enable: true, actype: 1, wifiReload: false)
        XCTAssertFalse(serverConflict)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(toast.currentToast?.message.contains("-1") ?? false)
    }

    func test_T2_33_B_upnpDisabledEmptyMappings() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF211ViewModel(rpcClient: client, toastManager: toast, timing: Self.fastF211Timing)
        defer { vm.stopAllPolling() }

        await vm.loadUPnPData(systemInfo: nil)

        XCTAssertTrue(vm.hasLoadedUPnP)
        XCTAssertFalse(vm.upnpConfig.enabled)
        XCTAssertTrue(vm.upnpMappings.isEmpty)
        XCTAssertFalse(harness.hasRPCCall(module: "upnp", method: "get_mapping_list"))
    }

    func test_T2_33_C_ipv6InvalidStaticAddress() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF211ViewModel(rpcClient: client, toastManager: toast, timing: Self.fastF211Timing)
        defer { vm.stopAllPolling() }

        let badFormat = await vm.saveIPv6Config(NetworkIPv6SetParams(
            enable: true,
            lanMode: .staticMode,
            lanDNSMode: true,
            lanIP: "not-an-ipv6-cidr",
            lanDNS1: nil,
            lanDNS2: nil
        ))
        XCTAssertFalse(badFormat)

        let badPrefix96 = await vm.saveIPv6Config(NetworkIPv6SetParams(
            enable: true,
            lanMode: .staticMode,
            lanDNSMode: true,
            lanIP: "fd05:0e25:8607::1/96",
            lanDNS1: nil,
            lanDNS2: nil
        ))
        XCTAssertFalse(badPrefix96)
        XCTAssertFalse(harness.hasRPCCall(module: "ipv6", method: "set_ipv6"))
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    func test_T2_33_D_edgeRouterNotDetectedInvalidStatus() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF211ViewModel(rpcClient: client, toastManager: toast, timing: Self.fastF211Timing)
        defer { vm.stopAllPolling() }

        harness.injectRawJSON(for: "edgerouter.get_status", data: MT3600BEFixtures.data(#"{"detected":0,"valid":false}"#))
        await vm.refreshEdgeRouterStatusOnce()
        XCTAssertEqual(vm.edgeRouterStatus.detected, 0)
        XCTAssertEqual(vm.edgeRouterStatus.detectedState, .upstreamDHCPClosed)

        harness.injectRawJSON(for: "edgerouter.get_status", data: MT3600BEFixtures.data(#"{"detected":2,"valid":false}"#))
        await vm.refreshEdgeRouterStatusOnce()
        XCTAssertEqual(vm.edgeRouterStatus.detected, 2)
        XCTAssertFalse(vm.edgeRouterStatus.valid)
        XCTAssertEqual(vm.edgeRouterStatus.detectedState, .upstreamDHCPActive)
    }

    func test_T2_33_E_igmpInvalidVersionClampedTo3() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF211ViewModel(rpcClient: client, toastManager: toast, timing: Self.fastF211Timing)
        defer { vm.stopAllPolling() }

        let ok = await vm.saveIGMPConfig(enable: true, version: 99)
        XCTAssertTrue(ok)

        let setCall = try XCTUnwrap(harness.rpcCalls(for: "igmp.set_config").last)
        XCTAssertEqual(setCall.paramsDictionary()["version"] as? Int, 3)
        XCTAssertEqual(vm.igmpConfig.version, 3)
    }

    // MARK: - Feature #34: QoS, SQM, Network Quality & Speedtest

    func test_T2_34_A_qosEmptyBandwidthFieldsWhenDisabled() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF211ViewModel(rpcClient: client, toastManager: toast, timing: Self.fastF211Timing)
        defer { vm.stopAllPolling() }

        harness.setDPIActivated(true)
        await vm.loadQoSData(systemInfo: nil)

        XCTAssertTrue(vm.hasLoadedQoS)
        XCTAssertFalse(vm.qosConfig.enable)
        XCTAssertEqual(vm.qosConfig.upload, "")
        XCTAssertEqual(vm.qosConfig.download, "")
        XCTAssertTrue(vm.qosConfig.macs.isEmpty)
    }

    func test_T2_34_B_qosEnableWithZeroBandwidthRejected() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF211ViewModel(rpcClient: client, toastManager: toast, timing: Self.fastF211Timing)
        defer { vm.stopAllPolling() }

        let zeroBW = NetworkSetQoSParams(
            enable: true,
            upload: .empty,
            download: .integer(0),
            activeMode: "device",
            macs: [],
            appPriority: NetworkQoSAppPriority(),
            advancedRules: []
        )
        let ok = await vm.saveQoSConfig(zeroBW)
        XCTAssertFalse(ok)
        XCTAssertFalse(harness.hasRPCCall(module: "dpi", method: "set_qos"))
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    func test_T2_34_C_sqmPingIntervalAndReflectorsBounds() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF211ViewModel(rpcClient: client, toastManager: toast, timing: Self.fastF211Timing)
        defer { vm.stopAllPolling() }

        let invalidAutorate = NetworkSQMSetConfigParams(
            enable: true,
            qdisc: "cake",
            autorate: true,
            reflectors: "",
            upload: .integer(50),
            download: .integer(300),
            pingInterval: 0.0,
            noPingers: 4,
            activeThr: 2000,
            dlDelayThr: 30,
            ulDelayThr: 30
        )
        let ok = await vm.saveSQMConfig(invalidAutorate)
        XCTAssertFalse(ok)
        XCTAssertFalse(harness.hasRPCCall(module: "sqm", method: "set_config"))
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    func test_T2_34_D_speedtestFailedOrCancelledState() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF211ViewModel(rpcClient: client, toastManager: toast, timing: Self.fastF211Timing)
        defer { vm.stopAllPolling() }

        harness.injectRawJSON(
            for: "speedtest.get_status",
            data: MT3600BEFixtures.data(#"{"state":"failed","progress":40}"#)
        )
        let result = await vm.runSpeedtest()

        XCTAssertNil(result)
        XCTAssertFalse(vm.isRunningSpeedtest)
        XCTAssertEqual(vm.lastSpeedtestResult?.state, "failed")
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    func test_T2_34_E_networkQualityInvalidProbeDomain() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF211ViewModel(rpcClient: client, toastManager: toast, timing: Self.fastF211Timing)
        defer { vm.stopAllPolling() }

        let invalidParams = NetworkQualitySetConfigParams(
            enabled: true,
            ethernetPingAddress: "   ",
            dnsProbeDomain: "baidu.com",
            presetTargets: []
        )
        let ok = await vm.saveNetworkQualityConfig(invalidParams)
        XCTAssertFalse(ok)
        XCTAssertFalse(harness.hasRPCCall(module: "network-quality", method: "set_config"))
        XCTAssertEqual(toast.currentToast?.style, .error)
    }
}
