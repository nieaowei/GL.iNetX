import Foundation
import XCTest
@testable import GL_iNetX

@MainActor
final class T1_NetworkTests: XCTestCase {
    private func makeFastF211ViewModel(client: RPCClient, toast: ToastManager) -> NetworkF211ViewModel {
        NetworkF211ViewModel(
            rpcClient: client,
            toastManager: toast,
            timing: NetworkF211ViewModel.TimingConfiguration(
                upnpPollInterval: .milliseconds(10),
                edgeRouterPollInterval: .milliseconds(10),
                speedtestPollInterval: .milliseconds(5),
                ipv6PostSaveDelay: .zero,
                igmpSettleDelay: .zero,
                netAdvancedSettleDelay: .zero,
                networkQualityEnableDelay: .zero
            )
        )
    }

    // MARK: - Feature #28: LAN / DHCP / VLAN Subnets (T1-28-A..E)

    func test_T1_28_A_vlanLoadSubnetsAndRecommendedIP() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF29ViewModel(rpcClient: client, toastManager: toast)

        await vm.loadVLANData(systemInfo: nil)
        let recommendedIP = await vm.fetchRecommendedIP()

        XCTAssertTrue(vm.hasLoadedVLAN)
        XCTAssertNil(vm.vlanErrorMessage)
        XCTAssertEqual(vm.subnets.count, 3)
        XCTAssertEqual(vm.subnets.map(\.displayName), ["main", "guest", "iot"])
        XCTAssertEqual(vm.bindablePorts.count, 1)
        XCTAssertEqual(vm.bindablePorts.first?.name, "secondwan")
        XCTAssertEqual(recommendedIP, "192.168.11.1")
    }

    func test_T1_28_B_vlanEditFixedMainSubnet() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF29ViewModel(rpcClient: client, toastManager: toast)

        await vm.loadVLANData(systemInfo: nil)
        let saved = await vm.saveFixedSubnet(
            NetworkSetFixedSubnetParams(
                displayName: "main",
                ip: "192.168.8.1",
                gateway: "",
                netmask: "255.255.255.0",
                dhcpEnable: true,
                leasetime: "24h",
                isolate: false,
                dns: [],
                lpr: [],
                dhcpStartIP: "192.168.8.50",
                dhcpEndIP: "192.168.8.200",
                bindPorts: ["secondwan"],
                enabled: nil,
                vlanID: nil,
                transferEnable: nil,
                wanAccessMode: nil
            ),
            previousMainIP: "192.168.8.1"
        )

        XCTAssertTrue(saved)
        XCTAssertEqual(vm.mainSubnet?.dhcpStartIP, "192.168.8.50")
        XCTAssertEqual(vm.mainSubnet?.dhcpEndIP, "192.168.8.200")
        XCTAssertEqual(vm.mainSubnet?.leasetime, "24h")
    }

    func test_T1_28_C_vlanAddEditRemoveCustomSubnet() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF29ViewModel(rpcClient: client, toastManager: toast)

        await vm.loadVLANData(systemInfo: nil)
        let added = await vm.addCustomSubnet(
            NetworkAddCustomSubnetParams(
                name: "lab",
                ip: "192.168.20.1",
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
                dhcpStartIP: "192.168.20.100",
                dhcpEndIP: "192.168.20.200",
                bindPorts: []
            )
        )
        XCTAssertTrue(added)
        XCTAssertTrue(vm.subnets.contains(where: { $0.name == "lab" && $0.vlanID == 20 }))

        let updated = await vm.updateCustomSubnet(
            NetworkUpdateCustomSubnetParams(
                name: "lab",
                displayName: "lab",
                ip: "192.168.20.1",
                gateway: "",
                netmask: "255.255.255.0",
                vlanID: 20,
                wanAccessMode: 1,
                dhcpEnable: true,
                leasetime: "6h",
                isolate: true,
                dns: ["1.1.1.1"],
                lpr: [],
                transferEnable: 0,
                dhcpStartIP: "192.168.20.100",
                dhcpEndIP: "192.168.20.200",
                bindPorts: []
            )
        )
        XCTAssertTrue(updated)
        let lab = try XCTUnwrap(vm.subnets.first(where: { $0.name == "lab" }))
        XCTAssertEqual(lab.leasetime, "6h")
        XCTAssertTrue(lab.isolate)

        let removed = await vm.removeCustomSubnet(name: "lab")
        XCTAssertTrue(removed)
        XCTAssertFalse(vm.subnets.contains(where: { $0.name == "lab" }))
    }

    func test_T1_28_D_vlanStaticBindCRUD() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF29ViewModel(rpcClient: client, toastManager: toast)

        await vm.loadStaticBindList()
        XCTAssertTrue(vm.staticBindList.isEmpty)

        let bindAdded = await vm.addStaticBind(mac: "AA:BB:CC:DD:EE:01", ip: "192.168.8.50", hostname: "nas", name: "NAS")
        XCTAssertTrue(bindAdded)
        XCTAssertEqual(vm.staticBindList.count, 1)
        XCTAssertEqual(vm.staticBindList.first?.ip, "192.168.8.50")

        let bindUpdated = await vm.setStaticBind(mac: "AA:BB:CC:DD:EE:01", ip: "192.168.8.51", hostname: "nas2", name: "NAS2")
        XCTAssertTrue(bindUpdated)
        XCTAssertEqual(vm.staticBindList.first?.ip, "192.168.8.51")
        XCTAssertEqual(vm.staticBindList.first?.hostname, "nas2")

        let bindRemoved = await vm.removeStaticBind(mac: "AA:BB:CC:DD:EE:01", mode: 0)
        XCTAssertTrue(bindRemoved)
        XCTAssertTrue(vm.staticBindList.isEmpty)
    }

    func test_T1_28_E_vlanGuestIoTIsolationToggle() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF29ViewModel(rpcClient: client, toastManager: toast)

        await vm.loadVLANData(systemInfo: nil)
        let saved = await vm.saveFixedSubnet(
            NetworkSetFixedSubnetParams(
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
                wanAccessMode: NetworkWANAccessMode.blockWANSubnet.rawValue
            )
        )

        XCTAssertTrue(saved)
        let guest = try XCTUnwrap(vm.subnets.first(where: { $0.displayName == "guest" }))
        XCTAssertTrue(guest.enabled)
        XCTAssertTrue(guest.isolate)
        XCTAssertEqual(guest.wanAccessMode, .blockWANSubnet)
    }

    // MARK: - Feature #29: DNS (T1-29-A..E)

    func test_T1_29_A_dnsLoadProviderCatalogDirectArray() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF29ViewModel(rpcClient: client, toastManager: toast)

        await vm.loadDNSData(systemInfo: nil)

        XCTAssertTrue(vm.hasLoadedDNS)
        XCTAssertNil(vm.dnsErrorMessage)
        XCTAssertEqual(vm.dnsConfig.mode, "auto")
        XCTAssertEqual(vm.dnsProviders.map(\.provider), ["controld", "cloudflare", "nextdns", "manual"])
        XCTAssertEqual(vm.wanDNSList.count, 2)
    }

    func test_T1_29_B_dnsSaveEncryptedDoHProvider() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF29ViewModel(rpcClient: client, toastManager: toast)

        await vm.loadDNSData(systemInfo: nil)
        let saved = await vm.saveDNSManualConfig(
            NetworkDNSSetManualParams(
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
        )

        XCTAssertTrue(saved)
        XCTAssertEqual(vm.dnsConfig.mode, "secure")
        XCTAssertEqual(vm.dnsConfig.provider, "cloudflare")
        XCTAssertEqual(vm.dnsConfig.proto, "doh")
        XCTAssertEqual(vm.dnsConfig.serversList, ["Standard"])
    }

    func test_T1_29_C_dnsSaveManualAndProxyDNS() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF29ViewModel(rpcClient: client, toastManager: toast)

        await vm.loadDNSData(systemInfo: nil)
        let savedManual = await vm.saveDNSManualConfig(
            NetworkDNSSetManualParams(
                manualEnable: true,
                overrideVPN: true,
                manualLocalDNS: false,
                manualType: .manual,
                manualList: ["1.1.1.1", "8.8.8.8"],
                provider: "",
                proto: "",
                controldType: 1,
                controldID: "",
                freeControlDID: "",
                nextdnsID: "",
                dnsServer: "",
                secureManualList: []
            )
        )
        XCTAssertTrue(savedManual)

        let savedOpts = await vm.saveDNSOptions(rebindProtection: true, forceDNS: true)
        XCTAssertTrue(savedOpts)
        XCTAssertEqual(vm.dnsConfig.manualList, ["1.1.1.1", "8.8.8.8"])
        XCTAssertTrue(vm.dnsConfig.rebindProtection)
        XCTAssertTrue(vm.dnsConfig.forceDNS)
    }

    func test_T1_29_D_dnsHostsGetAndSave() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF29ViewModel(rpcClient: client, toastManager: toast)

        await vm.loadDNSHosts()
        XCTAssertTrue(vm.hostsContent.contains("127.0.0.1 localhost"))

        let updated = vm.hostsContent + "192.168.8.10 nas.lan\n"
        let saved = await vm.saveDNSHosts(updated)
        XCTAssertTrue(saved)

        await vm.loadDNSHosts()
        XCTAssertTrue(vm.hostsContent.contains("192.168.8.10 nas.lan"))
    }

    func test_T1_29_E_dnsOverrideVPNToggle() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF29ViewModel(rpcClient: client, toastManager: toast)

        await vm.loadDNSData(systemInfo: nil)
        XCTAssertTrue(vm.dnsConfig.overrideVPN)

        let saved = await vm.saveDNSOverrideVPN(false)
        XCTAssertTrue(saved)
        XCTAssertFalse(vm.dnsConfig.overrideVPN)
    }

    // MARK: - Feature #30: Ethernet Port Mgmt & MAC Clone (T1-30-A..E)

    func test_T1_30_A_portsLoadConfigAndLinkStatus() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF210ViewModel(rpcClient: client, toastManager: toast)

        await vm.loadEthernetPortsData(systemInfo: nil)

        XCTAssertTrue(vm.hasLoadedEthernet)
        XCTAssertNil(vm.ethernetErrorMessage)
        XCTAssertEqual(vm.ethernetPorts.count, 2)

        let wan = try XCTUnwrap(vm.ethernetPorts.first(where: { $0.name == "wan" }))
        XCTAssertEqual(wan.speed, 1000)
        XCTAssertEqual(wan.duplex, "full")

        let secondWAN = try XCTUnwrap(vm.ethernetPorts.first(where: { $0.name == "secondwan" }))
        XCTAssertEqual(secondWAN.mode, "lan")
        XCTAssertEqual(secondWAN.vlanMode, "Standard")
        XCTAssertEqual(secondWAN.pvid, 1)
    }

    func test_T1_30_B_portsSwitchSecondWANToWANAndBack() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF210ViewModel(rpcClient: client, toastManager: toast)

        await vm.loadEthernetPortsData(systemInfo: nil)

        let toWAN = await vm.saveEthernetPortConfig(
            NetworkEthernetSetPortConfigParams(
                name: "secondwan",
                mode: "wan",
                macaddr: nil,
                vlanMode: nil,
                pvid: nil,
                trunkTag: nil
            )
        )
        XCTAssertTrue(toWAN)
        XCTAssertEqual(vm.ethernetPorts.first(where: { $0.name == "secondwan" })?.mode, "wan")

        let backToLAN = await vm.saveEthernetPortConfig(
            NetworkEthernetSetPortConfigParams(
                name: "secondwan",
                mode: "lan",
                macaddr: nil,
                vlanMode: "Standard",
                pvid: 1,
                trunkTag: nil
            )
        )
        XCTAssertTrue(backToLAN)
        XCTAssertEqual(vm.ethernetPorts.first(where: { $0.name == "secondwan" })?.mode, "lan")
    }

    func test_T1_30_C_portsMACCloneCustomAndResetDefault() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF210ViewModel(rpcClient: client, toastManager: toast)

        await vm.loadEthernetPortsData(systemInfo: nil)
        let cloned = await vm.saveEthernetPortConfig(
            NetworkEthernetSetPortConfigParams(
                name: "wan",
                mode: "wan",
                macaddr: NetworkEthernetSetPortMACPayload(
                    mode: "clone",
                    macaddr: "AA:BB:CC:DD:EE:FF",
                    update: nil,
                    period: nil
                ),
                vlanMode: nil,
                pvid: nil,
                trunkTag: nil
            )
        )
        XCTAssertTrue(cloned)
        let wanAfterClone = try XCTUnwrap(vm.ethernetPorts.first(where: { $0.name == "wan" }))
        XCTAssertEqual(wanAfterClone.macaddr?.mode, "clone")
        XCTAssertEqual(wanAfterClone.macaddr?.macaddr, "AA:BB:CC:DD:EE:FF")

        let reset = await vm.saveEthernetPortConfig(
            NetworkEthernetSetPortConfigParams(
                name: "wan",
                mode: "wan",
                macaddr: NetworkEthernetSetPortMACPayload(
                    mode: "default",
                    macaddr: "94:83:c4:f4:cc:6a",
                    update: nil,
                    period: nil
                ),
                vlanMode: nil,
                pvid: nil,
                trunkTag: nil
            )
        )
        XCTAssertTrue(reset)
        XCTAssertEqual(vm.ethernetPorts.first(where: { $0.name == "wan" })?.macaddr?.mode, "default")
    }

    func test_T1_30_D_portsVLANTaggingMultipleVLANs() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF210ViewModel(rpcClient: client, toastManager: toast)

        await vm.loadEthernetPortsData(systemInfo: nil)
        let saved = await vm.saveEthernetPortConfig(
            NetworkEthernetSetPortConfigParams(
                name: "secondwan",
                mode: "lan",
                macaddr: nil,
                vlanMode: "Multiple VLANs",
                pvid: 10,
                trunkTag: [20, 30]
            )
        )

        XCTAssertTrue(saved)
        let secondWAN = try XCTUnwrap(vm.ethernetPorts.first(where: { $0.name == "secondwan" }))
        XCTAssertEqual(secondWAN.vlanMode, "Multiple VLANs")
        XCTAssertEqual(secondWAN.pvid, 10)
        XCTAssertEqual(secondWAN.trunkTag, [20, 30])
    }

    func test_T1_30_E_portsRespectsSwitchableWanPortsCapability() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF210ViewModel(rpcClient: client, toastManager: toast)

        let info = try await client.getSystemInfo()
        await vm.loadEthernetPortsData(systemInfo: info)

        XCTAssertEqual(info.switchableWanPorts, 2)
        XCTAssertTrue(info.supportsSecondWAN)
        let secondWAN = try XCTUnwrap(vm.ethernetPorts.first(where: { $0.name == "secondwan" }))
        XCTAssertTrue(secondWAN.canSwitchMode)
    }

    // MARK: - Feature #31: Port Forwarding, DMZ, Open Ports, Admin Access (T1-31-A..E)

    func test_T1_31_A_firewallDMZEnableAndSave() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF210ViewModel(rpcClient: client, toastManager: toast)

        await vm.loadFirewallData(systemInfo: nil)
        XCTAssertFalse(vm.dmzConfig.enabled)

        let saved = await vm.saveDMZ(enabled: true, destIP: "192.168.8.50", priority: true)
        XCTAssertTrue(saved)
        XCTAssertTrue(vm.dmzConfig.enabled)
        XCTAssertEqual(vm.dmzConfig.destIP, "192.168.8.50")
        XCTAssertEqual(vm.dmzConfig.priority, true)
    }

    func test_T1_31_B_firewallPortForwardCRUDAndOrder() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF210ViewModel(rpcClient: client, toastManager: toast)

        await vm.loadFirewallData(systemInfo: nil)
        let addedWeb = await vm.addPortForward(
            NetworkFirewallAddPortForwardParams(
                name: "Web",
                proto: "tcp",
                dest: "lan",
                destIP: "192.168.8.50",
                destPort: "80",
                src: "wan",
                srcDport: "8080",
                enabled: true
            )
        )
        XCTAssertTrue(addedWeb)
        let addedSSH = await vm.addPortForward(
            NetworkFirewallAddPortForwardParams(
                name: "SSH",
                proto: "tcp",
                dest: "lan",
                destIP: "192.168.8.50",
                destPort: "22",
                src: "wan",
                srcDport: "2222",
                enabled: true
            )
        )
        XCTAssertTrue(addedSSH)
        XCTAssertEqual(vm.portForwardList.count, 2)

        let r1 = try XCTUnwrap(vm.portForwardList.first)
        let r2 = try XCTUnwrap(vm.portForwardList.last)

        let updatedWeb = await vm.setPortForward(
            NetworkFirewallSetPortForwardParams(
                id: r1.id,
                name: "WebTLS",
                proto: "tcp",
                dest: "lan",
                destIP: "192.168.8.50",
                destPort: "443",
                src: "wan",
                srcDport: "8443",
                enabled: true
            )
        )
        XCTAssertTrue(updatedWeb)
        XCTAssertEqual(vm.portForwardList.first(where: { $0.id == r1.id })?.name, "WebTLS")

        let orderedOK = await vm.orderPortForwards(idList: [r2.id, r1.id])
        XCTAssertTrue(orderedOK)
        XCTAssertEqual(vm.portForwardList.map(\.id), [r2.id, r1.id])

        let removed1 = await vm.removePortForward(id: r1.id)
        let removed2 = await vm.removePortForward(id: r2.id)
        XCTAssertTrue(removed1)
        XCTAssertTrue(removed2)
        XCTAssertTrue(vm.portForwardList.isEmpty)
    }

    func test_T1_31_C_firewallOpenPortsCRUD() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF210ViewModel(rpcClient: client, toastManager: toast)

        await vm.loadManagementControlData(systemInfo: nil)
        let initialCount = vm.openPortRules.count

        let openAdded = await vm.addOpenPortRule(
            NetworkFirewallAddOpenPortParams(
                name: "HTTPSAlt",
                src: "wan",
                proto: "tcp",
                destPort: "8443",
                target: "ACCEPT",
                enabled: true
            )
        )
        XCTAssertTrue(openAdded)
        XCTAssertEqual(vm.openPortRules.count, initialCount + 1)
        let added = try XCTUnwrap(vm.openPortRules.first(where: { $0.name == "HTTPSAlt" }))

        let openUpdated = await vm.setOpenPortRule(
            NetworkFirewallSetOpenPortParams(
                id: added.id,
                name: "HTTPSAlt",
                src: "wan",
                proto: "tcp",
                destPort: "9443",
                target: "ACCEPT",
                enabled: true
            )
        )
        XCTAssertTrue(openUpdated)
        XCTAssertEqual(vm.openPortRules.first(where: { $0.id == added.id })?.destPort, "9443")

        let openRemoved = await vm.removeOpenPortRule(id: added.id)
        XCTAssertTrue(openRemoved)
        XCTAssertEqual(vm.openPortRules.count, initialCount)
    }

    func test_T1_31_D_firewallWANAccessAndWhitelist() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF210ViewModel(rpcClient: client, toastManager: toast)

        await vm.loadManagementControlData(systemInfo: nil)
        let saved = await vm.saveWANAccessConfig(
            NetworkSetWANAccessParams(
                enableHTTPS: true,
                enablePING: false,
                enableSSH: true,
                enableWhitelist: true,
                whitelist: [NetworkWANAccessWhitelistEntry(ipaddr: "203.0.113.10", name: "Office")]
            )
        )

        XCTAssertTrue(saved)
        XCTAssertTrue(vm.wanAccessConfig.enableHTTPS)
        XCTAssertFalse(vm.wanAccessConfig.enablePING)
        XCTAssertTrue(vm.wanAccessConfig.enableWhitelist)
        XCTAssertEqual(vm.wanAccessConfig.whitelist.first?.ipaddr, "203.0.113.10")
    }

    func test_T1_31_E_localAccessPortsAndSessionTimeoutMinutes() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF210ViewModel(rpcClient: client, toastManager: toast)

        await vm.loadManagementControlData(systemInfo: nil)
        XCTAssertEqual(vm.localAccessConfig.sessionTimeoutSeconds, 300)
        XCTAssertEqual(vm.localAccessConfig.sessionTimeoutMinutes, 5)

        let saved = await vm.saveLocalAccessConfig(
            NetworkLocalAccessSetConfigParams(
                redirectHTTPS: true,
                httpPort: 80,
                httpsPort: 443,
                luciRedirectHTTPS: false,
                luciHTTPPort: 8080,
                luciHTTPSPort: 8443,
                sshPort: 22,
                sessionTimeout: 600,
                sshEnabled: true
            )
        )

        XCTAssertTrue(saved)
        XCTAssertEqual(vm.localAccessConfig.sessionTimeoutSeconds, 600)
        XCTAssertEqual(vm.localAccessConfig.sessionTimeoutMinutes, 10)
        let call = try XCTUnwrap(harness.rpcCalls(for: "local-access.set_config").last)
        XCTAssertEqual(call.paramsDictionary()["session_timeout"] as? Int, 600)
    }

    // MARK: - Feature #32: MAC / IP Access Control (ACL) (T1-32-A..E)

    func test_T1_32_A_aclLoadZoneAndRuleListDirectArray() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF210ViewModel(rpcClient: client, toastManager: toast)

        await vm.loadACLData(systemInfo: nil)

        XCTAssertTrue(vm.hasLoadedACL)
        XCTAssertNil(vm.aclErrorMessage)
        XCTAssertEqual(vm.aclZones.internals, ["lan", "wan", "guest", "iot"])
        XCTAssertEqual(vm.aclRuleList.count, 1)
        XCTAssertEqual(vm.aclRuleList.first?.name, "all")
    }

    func test_T1_32_B_aclLoadARPAndIPv6Neighbors() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF210ViewModel(rpcClient: client, toastManager: toast)

        await vm.loadACLData(systemInfo: nil)

        XCTAssertEqual(vm.arpEntries.count, 1)
        XCTAssertEqual(vm.arpEntries.first?.ip, "192.168.8.215")
        XCTAssertEqual(vm.ipv6NeighEntries.count, 1)
        XCTAssertEqual(vm.ipv6NeighEntries.first?.ip, "240e:3b0::215")
    }

    func test_T1_32_C_aclAddRuleIPv4Drop() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF210ViewModel(rpcClient: client, toastManager: toast)

        await vm.loadACLData(systemInfo: nil)
        let added = await vm.addACLRule(
            NetworkACLAddRuleParams(
                name: "BlockGuestToLAN",
                family: "ipv4",
                proto: "tcp",
                src: "guest",
                srcIP: ["192.168.9.0/24"],
                srcPort: "",
                dest: "lan",
                destIP: ["192.168.8.0/24"],
                destPort: "22",
                target: "DROP",
                enabled: true
            )
        )

        XCTAssertTrue(added)
        XCTAssertTrue(vm.aclRuleList.contains(where: { $0.name == "BlockGuestToLAN" && $0.target == "DROP" }))
    }

    func test_T1_32_D_aclEditAndReorderRule() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF210ViewModel(rpcClient: client, toastManager: toast)

        await vm.loadACLData(systemInfo: nil)
        let aclAdded = await vm.addACLRule(
            NetworkACLAddRuleParams(
                name: "CustomACL",
                family: "ipv4",
                proto: "tcp",
                src: "guest",
                srcIP: ["192.168.9.0/24"],
                srcPort: "",
                dest: "lan",
                destIP: ["192.168.8.0/24"],
                destPort: "80",
                target: "DROP",
                enabled: true
            )
        )
        XCTAssertTrue(aclAdded)

        let existing = try XCTUnwrap(vm.aclRuleList.first)
        let added = try XCTUnwrap(vm.aclRuleList.first(where: { $0.name == "CustomACL" }))

        let aclEdited = await vm.editACLRule(
            NetworkACLEditRuleParams(
                id: added.id,
                name: "CustomACL",
                family: "ipv4",
                proto: "tcp",
                src: "guest",
                srcIP: ["192.168.9.0/24"],
                srcPort: "",
                dest: "lan",
                destIP: ["192.168.8.0/24"],
                destPort: "443",
                target: "ACCEPT",
                enabled: true
            )
        )
        XCTAssertTrue(aclEdited)
        let edited = try XCTUnwrap(vm.aclRuleList.first(where: { $0.id == added.id }))
        XCTAssertEqual(edited.target, "ACCEPT")
        XCTAssertEqual(edited.destPort, "443")

        let aclOrdered = await vm.orderACLRules(idList: [added.id, existing.id])
        XCTAssertTrue(aclOrdered)
        XCTAssertEqual(vm.aclRuleList.map(\.id), [added.id, existing.id])
    }

    func test_T1_32_E_aclDeleteRule() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = NetworkF210ViewModel(rpcClient: client, toastManager: toast)

        await vm.loadACLData(systemInfo: nil)
        let rule = try XCTUnwrap(vm.aclRuleList.first)

        let deleted = await vm.deleteACLRule(id: rule.id)
        XCTAssertTrue(deleted)
        XCTAssertTrue(vm.aclRuleList.isEmpty)
    }

    // MARK: - Feature #33: UPnP, IPv6, IGMP, EdgeRouter, NAT Accel, NAT/SIP (T1-33-A..E)

    func test_T1_33_A_upnpEnableAndLoadMappings() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastF211ViewModel(client: client, toast: toast)
        defer { vm.stopAllPolling() }

        await vm.loadUPnPData(systemInfo: nil)
        XCTAssertFalse(vm.upnpConfig.enabled)

        let saved = await vm.saveUPnPConfig(enabled: true)
        XCTAssertTrue(saved)
        XCTAssertTrue(vm.upnpConfig.enabled)
        XCTAssertEqual(vm.upnpMappings.count, 1)
        XCTAssertEqual(vm.upnpMappings.first?.externalPort, 54321)
    }

    func test_T1_33_B_ipv6ModesNativeRelayNat6Static() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastF211ViewModel(client: client, toast: toast)

        await vm.loadIPv6Data(systemInfo: nil)
        XCTAssertEqual(vm.ipv6Config.resolvedLANMode, .native)

        let savedNAT6 = await vm.saveIPv6Config(
            NetworkIPv6SetParams(
                enable: true,
                lanMode: .nat6,
                lanDNSMode: true,
                lanIP: nil,
                lanDNS1: nil,
                lanDNS2: nil
            )
        )
        XCTAssertTrue(savedNAT6)
        XCTAssertEqual(vm.ipv6Config.resolvedLANMode, .nat6)

        let savedNative = await vm.saveIPv6Config(
            NetworkIPv6SetParams(
                enable: true,
                lanMode: .native,
                lanDNSMode: true,
                lanIP: nil,
                lanDNS1: nil,
                lanDNS2: nil
            )
        )
        XCTAssertTrue(savedNative)
        XCTAssertEqual(vm.ipv6Config.resolvedLANMode, .native)
    }

    func test_T1_33_C_igmpSnoopingVersionToggle() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastF211ViewModel(client: client, toast: toast)

        await vm.loadIGMPData(systemInfo: nil)
        XCTAssertFalse(vm.igmpConfig.enable)

        let saved = await vm.saveIGMPConfig(enable: true, version: 3)
        XCTAssertTrue(saved)
        XCTAssertTrue(vm.igmpConfig.enable)
        XCTAssertEqual(vm.igmpConfig.version, 3)
    }

    func test_T1_33_D_edgeRouterDropInGatewayStatusAndToggle() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastF211ViewModel(client: client, toast: toast)
        defer { vm.stopAllPolling() }

        await vm.loadEdgeRouterData(systemInfo: nil)
        XCTAssertFalse(vm.edgeRouterConfig.enable)

        let saved = await vm.saveEdgeRouterConfig(
            NetworkEdgeRouterSetConfigParams(
                enable: true,
                ip: "192.168.1.2",
                netmask: "255.255.255.0",
                gateway: "192.168.1.1",
                ignore: true,
                dns: ["192.168.1.1"]
            )
        )
        XCTAssertTrue(saved)
        XCTAssertTrue(vm.edgeRouterConfig.enable)
        XCTAssertEqual(vm.edgeRouterStatus.detected, 2)
        XCTAssertFalse(vm.edgeRouterStatus.valid)
        XCTAssertEqual(vm.edgeRouterStatus.gateway, "192.168.1.1")
    }

    func test_T1_33_E_netnatAndNetAdvancedConfig() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastF211ViewModel(client: client, toast: toast)

        await vm.loadNetNATData(systemInfo: nil)
        XCTAssertTrue(vm.netNATConfig.enable)

        let savedNAT = await vm.saveNetNATConfig(enable: true, actype: 2, wifiReload: false)
        XCTAssertTrue(savedNAT)
        XCTAssertEqual(vm.netNATConfig.actype, 2)

        await vm.loadNetAdvancedData(systemInfo: nil)
        let savedAdv = await vm.saveNetAdvancedConfig(natEnable: true, sipEnable: true)
        XCTAssertTrue(savedAdv)
        XCTAssertTrue(vm.netAdvanceConfig.isFullConeNATEnabled)
        XCTAssertTrue(vm.netAdvanceConfig.isSIPALGEnabled)
    }

    // MARK: - Feature #34: QoS, SQM, Network Quality & Speedtest (T1-34-A..E)

    func test_T1_34_A_qosEnableDeviceAndAppPriorityMode() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.setDPIActivated(true)
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastF211ViewModel(client: client, toast: toast)

        await vm.loadQoSData(systemInfo: nil)
        XCTAssertTrue(vm.hasLoadedQoS)

        let saved = await vm.saveQoSConfig(
            NetworkSetQoSParams(
                enable: true,
                upload: .integer(100),
                download: .integer(500),
                activeMode: "app",
                macs: [],
                appPriority: NetworkQoSAppPriority(
                    mode: "2",
                    high: ["game"],
                    middle: ["work"],
                    low: ["other"]
                ),
                advancedRules: []
            )
        )

        XCTAssertTrue(saved)
        XCTAssertTrue(vm.qosConfig.enable)
        XCTAssertEqual(vm.qosConfig.activeMode, "app")
        XCTAssertEqual(vm.qosConfig.appPriority.high, ["game"])
    }

    func test_T1_34_B_qosAdvancedRulesSave() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.setDPIActivated(true)
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastF211ViewModel(client: client, toast: toast)

        await vm.loadQoSData(systemInfo: nil)
        let rule = NetworkQoSAdvancedRule(
            ruleName: "SSH",
            proto: "tcp",
            srcIP: "192.168.8.0/24",
            destPort: "22"
        )
        let saved = await vm.saveQoSConfig(
            NetworkSetQoSParams(
                enable: true,
                upload: .integer(100),
                download: .integer(500),
                activeMode: "advanced",
                macs: [],
                appPriority: vm.qosConfig.appPriority,
                advancedRules: [rule]
            )
        )

        XCTAssertTrue(saved)
        XCTAssertEqual(vm.qosConfig.activeMode, "advanced")
        XCTAssertEqual(vm.qosConfig.advancedRules, [rule])
    }

    func test_T1_34_C_speedtestStartAndPollFinished() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastF211ViewModel(client: client, toast: toast)
        defer { vm.stopAllPolling() }

        let result = await vm.runSpeedtest()

        XCTAssertEqual(result?.uploadMbps, 45)
        XCTAssertEqual(result?.downloadMbps, 320)
        XCTAssertEqual(vm.speedtestProgress, 100)
        XCTAssertEqual(vm.lastSpeedtestResult?.state, "finished")
    }

    func test_T1_34_D_sqmCakeEnableAndReset() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastF211ViewModel(client: client, toast: toast)

        await vm.loadSQMData(systemInfo: nil)
        let saved = await vm.saveSQMConfig(
            NetworkSQMSetConfigParams(
                enable: true,
                qdisc: "cake",
                autorate: true,
                reflectors: "223.5.5.5,119.29.29.29",
                upload: .integer(50),
                download: .integer(300),
                pingInterval: 0.3,
                noPingers: 2,
                activeThr: 2000,
                dlDelayThr: 30,
                ulDelayThr: 30
            )
        )
        XCTAssertTrue(saved)
        XCTAssertTrue(vm.sqmConfig.enable)
        XCTAssertEqual(vm.sqmConfig.qdisc, "cake")
        XCTAssertTrue(vm.sqmConfig.autorate)

        let reset = await vm.resetSQMConfig()
        XCTAssertTrue(reset)
        XCTAssertFalse(vm.sqmConfig.enable)
        XCTAssertFalse(vm.sqmConfig.autorate)
    }

    func test_T1_34_E_networkQualityConfigAndSpeedtest() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastF211ViewModel(client: client, toast: toast)

        await vm.loadNetworkQualityData(systemInfo: nil)
        XCTAssertFalse(vm.networkQualityConfig.enabled)

        let saved = await vm.saveNetworkQualityConfig(
            NetworkQualitySetConfigParams(
                enabled: true,
                ethernetPingAddress: "cloudflare.com",
                dnsProbeDomain: "cloudflare.com",
                presetTargets: vm.networkQualityConfig.presetTargets
            )
        )
        XCTAssertTrue(saved)
        XCTAssertTrue(vm.networkQualityConfig.enabled)
        XCTAssertEqual(vm.networkQualityConfig.ethernetPingAddress, "cloudflare.com")

        let speedtestTriggered = await vm.setNetworkQualitySpeedtest(enable: true)
        XCTAssertTrue(speedtestTriggered)
        XCTAssertTrue(harness.hasRPCCall(module: "network-quality", method: "set_speedtest"))
    }
}
