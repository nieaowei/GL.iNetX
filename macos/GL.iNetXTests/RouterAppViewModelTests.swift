import AppKit
import Foundation
import SwiftUI
import XCTest
@testable import GL_iNetX

@MainActor
final class RouterAppViewModelTests: XCTestCase {
    override func tearDown() {
        ViewModelMockURLProtocol.setHandler(nil)
        super.tearDown()
    }

    func testSidebarHubGroupsAndStaticDestinationsAreComplete() {
        XCTAssertEqual(
            SidebarHubGroup.allCases.map(\.title),
            [
                L10n.Nav.accessWireless,
                L10n.Nav.localNetworkTraffic,
                L10n.Nav.firewallControl,
                L10n.Nav.vpnRemoteAccess,
                L10n.Nav.extensions,
                L10n.Nav.systemOperations
            ]
        )
        XCTAssertEqual(SidebarDestination.routerStaticDestinations.count, 47)
        XCTAssertEqual(SidebarDestination.appLevelDestinations, [.connectionSettings])
        XCTAssertEqual(SidebarDestination.staticDestinations.count, 48)
        XCTAssertEqual(Set(SidebarDestination.staticDestinations.map(\.id)).count, 48)
        XCTAssertTrue(SidebarDestination.knownBuiltInViews.contains("edgerouter"))
        XCTAssertTrue(SidebarDestination.knownBuiltInViews.contains("vpn-client"))
        XCTAssertTrue(SidebarDestination.knownBuiltInViews.contains("upnp"))
        XCTAssertTrue(SidebarDestination.knownBuiltInViews.contains("netadvanced"))
        XCTAssertTrue(SidebarDestination.knownBuiltInViews.contains("vlan"))
    }

    func testChinaCountryCodeNeverCensorsVPNAdGuardDDNSOrTor() {
        let viewModel = makeTestViewModel()
        viewModel.systemInfo = SystemInfoResponse(
            model: "mt3600be",
            countryCode: "CN",
            hardwareFeature: HardwareFeature(
                novlan: false,
                switchButton: "gpio-465"
            ),
            softwareFeature: SoftwareFeature(
                vpn: true,
                adguard: true,
                tor: true,
                ipv6: true,
                nas: true,
                ksmbd: false,
                nomwan: false
            )
        )

        let visible = viewModel.visibleDestinationSet()
        XCTAssertTrue(visible.contains(.vpnDashboard))
        XCTAssertTrue(visible.contains(.wireGuardClient))
        XCTAssertTrue(visible.contains(.openVPNClient))
        XCTAssertTrue(visible.contains(.wireGuardServer))
        XCTAssertTrue(visible.contains(.openVPNServer))
        XCTAssertTrue(visible.contains(.tor))
        XCTAssertTrue(visible.contains(.adGuardHome))
        XCTAssertTrue(visible.contains(.dynamicDNS))
        XCTAssertTrue(visible.contains(.networkStorage))
        XCTAssertTrue(visible.contains(.switchButton))
        XCTAssertEqual(viewModel.displayTitle(for: .dnsHub), L10n.Nav.dnsAdBlocking)

        XCTAssertEqual(viewModel.storageModuleName, "nas-web")
    }

    func testCapabilityGatingHidesUnsupportedHardwareAndSoftwareFeatures() {
        let viewModel = makeTestViewModel()
        viewModel.systemInfo = SystemInfoResponse(
            model: "custom",
            hardwareFeature: HardwareFeature(
                fan: false,
                noled: true,
                novlan: true,
                switchButton: ""
            ),
            softwareFeature: SoftwareFeature(
                vpn: false,
                adguard: false,
                tor: false,
                ipv6: false,
                nas: false,
                ksmbd: true,
                nomwan: true
            )
        )

        XCTAssertEqual(viewModel.storageModuleName, "ksmbd")
        let visible = viewModel.visibleDestinationSet()
        XCTAssertFalse(visible.contains(.vpnDashboard))
        XCTAssertFalse(visible.contains(.wireGuardClient))
        XCTAssertFalse(visible.contains(.openVPNClient))
        XCTAssertFalse(visible.contains(.wireGuardServer))
        XCTAssertFalse(visible.contains(.openVPNServer))
        XCTAssertFalse(visible.contains(.tor))
        XCTAssertFalse(visible.contains(.adGuardHome))
        XCTAssertFalse(visible.contains(.networkStorage))
        XCTAssertFalse(visible.contains(.multiWAN))
        XCTAssertFalse(visible.contains(.vlan))
        XCTAssertTrue(visible.contains(.staticIPReservation))
        XCTAssertFalse(visible.contains(.ipv6))
        XCTAssertFalse(visible.contains(.switchButton))

        // Capability-aware dynamic hub titles degrade accurately
        XCTAssertEqual(viewModel.displayTitle(for: .dnsHub), "DNS")
        XCTAssertEqual(viewModel.displayTitle(for: .lanHub), L10n.Nav.lanMulticast)

        // Non-VLAN static bind switches RPC module from `vlan_subnet` to `lan`
        XCTAssertEqual(viewModel.networkF29ViewModel.staticBindModuleName(systemInfo: viewModel.systemInfo), "lan")
    }

    func testSwitchButtonGatingConsistencyBetweenNilAndEmptyHardwareSwitchButton() {
        let viewModel = makeTestViewModel()

        let nilSwitchNoHardwareInfo = SystemInfoResponse(
            model: "custom",
            hardwareFeature: HardwareFeature(fan: false, noled: true, switchButton: nil)
        )
        viewModel.systemInfo = nilSwitchNoHardwareInfo
        XCTAssertFalse(nilSwitchNoHardwareInfo.supportsPhysicalSwitch)
        XCTAssertFalse(viewModel.visibleDestinationSet().contains(.switchButton))

        let emptySwitchNoHardwareInfo = SystemInfoResponse(
            model: "custom",
            hardwareFeature: HardwareFeature(fan: false, noled: true, switchButton: "")
        )
        viewModel.systemInfo = emptySwitchNoHardwareInfo
        XCTAssertFalse(emptySwitchNoHardwareInfo.supportsPhysicalSwitch)
        XCTAssertFalse(viewModel.visibleDestinationSet().contains(.switchButton))

        let fanOnlyInfo = SystemInfoResponse(
            model: "custom-fan",
            hardwareFeature: HardwareFeature(fan: true, noled: true, switchButton: "")
        )
        viewModel.systemInfo = fanOnlyInfo
        XCTAssertFalse(fanOnlyInfo.supportsPhysicalSwitch)
        XCTAssertTrue(viewModel.visibleDestinationSet().contains(.switchButton))

        let enabledSwitchInfo = SystemInfoResponse(
            model: "mt3600be",
            hardwareFeature: HardwareFeature(switchButton: "gpio-465")
        )
        viewModel.systemInfo = enabledSwitchInfo
        XCTAssertTrue(enabledSwitchInfo.supportsPhysicalSwitch)
        XCTAssertTrue(viewModel.visibleDestinationSet().contains(.switchButton))
    }

    func testExtractInstalledSDK4PluginsFiltersBuiltInsExcludedAndRootMenus() {
        let menus = [
            // Level 2 collapsible group headers from MT3600BE ui.get_menu_list
            UIMenuEntry(view: "cloud", level: 2, index: 39),
            UIMenuEntry(view: "vpn", level: 2, index: 40),
            UIMenuEntry(view: "network", level: 2, index: 48),
            UIMenuEntry(view: "flowcontrol", level: 2, index: 49),
            UIMenuEntry(view: "security", level: 2, index: 50),
            UIMenuEntry(view: "applications", level: 2, index: 55),
            UIMenuEntry(view: "system", level: 2, index: 70),
            // Level 0 sub-routes
            UIMenuEntry(view: "cellular-detail", level: 0, index: 1),
            UIMenuEntry(view: "sms", level: 0, index: 2),
            // Known built-in items and unsupported items
            UIMenuEntry(view: "home", level: 1, index: 0),
            UIMenuEntry(view: "account", parent: "cloud", level: 1, index: 5),
            UIMenuEntry(view: "vpndashboard", parent: "vpn", level: 1, index: 1),
            UIMenuEntry(view: "bark", parent: "applications", level: 1, index: 2),
            UIMenuEntry(view: "goodpas", parent: "cloud", level: 1, index: 3),
            // Genuine installed SDK4 plugins
            UIMenuEntry(view: "udp-discovery-relay", parent: "applications", level: 1, index: 12),
            UIMenuEntry(view: "momo", parent: "applications", level: 1, index: 10, title: "Momo"),
            UIMenuEntry(view: "avahi-daemon", parent: "applications", level: 1, index: 11)
        ]

        let plugins = RouterAppViewModel.extractInstalledSDK4Plugins(from: menus)
        XCTAssertEqual(plugins.map(\.view), ["momo", "avahi-daemon", "udp-discovery-relay"])
    }

    func testRefreshSystemStatusDiscoversSDK4PluginsUnderApplications() async throws {
        ViewModelMockURLProtocol.setHandler { request in
            let bodyData = Self.readBody(from: request)
            let json = try JSONSerialization.jsonObject(with: bodyData) as! [String: Any]
            let id = json["id"] as! Int
            let method = json["method"] as! String

            let result: Any
            switch method {
            case "challenge":
                result = ["alg": 1, "salt": "12345678", "hash-method": "sha256", "nonce": "nonce123"]
            case "login":
                result = ["sid": "sid-vm-test"]
            case "call":
                let params = json["params"] as? [Any] ?? []
                let module = params.count > 1 ? (params[1] as? String ?? "") : ""
                let rpcMethod = params.count > 2 ? (params[2] as? String ?? "") : ""
                switch (module, rpcMethod) {
                case ("system", "get_info"):
                    result = [
                        "model": "mt3600be",
                        "firmware_version": "4.8.5",
                        "country_code": "CN",
                        "software_feature": ["vpn": true, "adguard": true, "tor": true, "ksmbd": false, "nas": true]
                    ]
                case ("system", "get_status"):
                    result = ["system": ["uptime": 120.0]]
                case ("system", "get_load"):
                    result = ["load_average": [0.1, 0.2, 0.3], "memory_total": 1000, "memory_free": 400]
                case ("ui", "get_menu_list"):
                    result = [
                        "menus": [
                            ["view": "cloud", "level": 2, "index": 39],
                            ["view": "vpn", "level": 2, "index": 40],
                            ["view": "network", "level": 2, "index": 48],
                            ["view": "flowcontrol", "level": 2, "index": 49],
                            ["view": "security", "level": 2, "index": 50],
                            ["view": "applications", "level": 2, "index": 55],
                            ["view": "system", "level": 2, "index": 70],
                            ["view": "cellular-detail", "level": 0, "index": 1],
                            ["view": "sms", "level": 0, "index": 2],
                            ["view": "home", "level": 1, "index": 0],
                            ["view": "account", "parent": "cloud", "level": 1, "index": 5],
                            ["view": "vpndashboard", "parent": "vpn", "level": 1, "index": 1],
                            ["view": "momo", "parent": "applications", "level": 1, "index": 10, "title": "Momo"],
                            ["view": "avahi-daemon", "parent": "applications", "level": 1, "index": 11],
                            ["view": "udp-discovery-relay", "parent": "applications", "level": 1, "index": 12],
                            ["view": "bark", "parent": "applications", "level": 1, "index": 13],
                            ["view": "goodpas", "parent": "cloud", "level": 1, "index": 14]
                        ]
                    ]
                default:
                    result = [:]
                }
            default:
                result = [:]
            }

            let data = try JSONSerialization.data(withJSONObject: ["jsonrpc": "2.0", "id": id, "result": result])
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            return (response, data)
        }

        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [ViewModelMockURLProtocol.self]
        let rpcClient = RPCClient(session: URLSession(configuration: config))
        let viewModel = RouterAppViewModel(rpcClient: rpcClient, keychain: InMemoryCredentialsStore())
        viewModel.host = "192.168.8.1"
        viewModel.username = "root"
        viewModel.password = "goodpassword"

        await viewModel.connectAndSave(persistToKeychain: false)

        XCTAssertTrue(viewModel.connectionState.isConnected)
        XCTAssertEqual(viewModel.storageModuleName, "nas-web")
        XCTAssertEqual(viewModel.installedSDK4Plugins.map(\.view), ["momo", "avahi-daemon", "udp-discovery-relay"])

        let allViews = viewModel.allVisibleDestinations().map(\.webViewKey)
        XCTAssertTrue(allViews.contains("momo"))
        XCTAssertTrue(allViews.contains("avahi-daemon"))
        XCTAssertTrue(allViews.contains("udp-discovery-relay"))
        XCTAssertFalse(allViews.contains("bark"))
        XCTAssertFalse(allViews.contains("goodpas"))
        for groupView in ["vpn", "network", "flowcontrol", "security", "applications", "system", "home"] {
            XCTAssertFalse(allViews.contains(groupView), "Group header \(groupView) must not leak into visible destinations")
        }
        // Built-in view is not duplicated as sdk4Plugin
        XCTAssertEqual(allViews.filter { $0 == "vpndashboard" }.count, 1)
        XCTAssertTrue(viewModel.visibleDestinationSet().contains(.vpnDashboard))
    }

    func testSidebarHubsPartitionAllStaticDestinationsAndRespectGating() {
        XCTAssertEqual(SidebarHubGroup.allCases.count, 6)
        XCTAssertEqual(SidebarHub.pinnedHubs, [.overview, .clientsHub])
        XCTAssertEqual(SidebarHub.staticHubs.count, 24)
        XCTAssertEqual(SidebarHubGroup.defaultExpanded, Set(SidebarHubGroup.allCases))

        let allPartitioned = SidebarHub.staticHubs.flatMap(\.orderedDestinations)
        XCTAssertEqual(allPartitioned.count, 47)
        XCTAssertEqual(Set(allPartitioned.map(\.id)).count, 47)
        XCTAssertEqual(Set(allPartitioned), Set(SidebarDestination.routerStaticDestinations))
        XCTAssertNil(SidebarDestination.connectionSettings.sidebarHub)
        XCTAssertTrue(SidebarDestination.connectionSettings.isAppLevelDestination)

        for hub in SidebarHub.staticHubs {
            for destination in hub.orderedDestinations {
                XCTAssertEqual(destination.sidebarHub, hub)
            }
        }
        XCTAssertEqual(SidebarHub.internetHub.orderedDestinations, [.internetAccess, .multiWAN])
        XCTAssertEqual(SidebarHub.networkMode.orderedDestinations, [.networkMode])
        XCTAssertEqual(SidebarHub.ethernetPorts.orderedDestinations, [.ethernetPorts])
        XCTAssertTrue(SidebarDestination.networkMode.searchKeywords.contains("Drop-in Gateway"))
        XCTAssertTrue(SidebarDestination.networkMode.searchKeywords.contains("edgerouter"))
        XCTAssertEqual(SidebarHub.lanHub.orderedDestinations, [.vlan, .staticIPReservation, .igmp])
        XCTAssertEqual(SidebarHub.dnsHub.orderedDestinations, [.dns, .adGuardHome])
        XCTAssertEqual(SidebarHub.trafficAccelerationHub.orderedDestinations, [.natAcceleration, .qos, .sqm])
        XCTAssertEqual(SidebarHub.firewallPortsHub.orderedDestinations, [.firewall, .openPorts, .natAndUPnP, .acl])
        XCTAssertEqual(SidebarDestination.firewall.shortTabTitle, L10n.Nav.portForward)
        XCTAssertEqual(SidebarDestination.openPorts.shortTabTitle, L10n.Nav.openPorts)
        XCTAssertEqual(SidebarDestination.acl.shortTabTitle, "ACL")
        XCTAssertEqual(SidebarDestination.dynamicDNS.shortTabTitle, "DDNS")
        XCTAssertEqual(SidebarDestination.staticIPReservation.shortTabTitle, L10n.Common.staticIp)
        XCTAssertEqual(SidebarDestination.igmp.shortTabTitle, "IGMP")
        XCTAssertEqual(SidebarDestination.clients.shortTabTitle, L10n.Common.clients)
        XCTAssertEqual(SidebarDestination.flowStatistics.shortTabTitle, L10n.Nav.appTraffic)
        XCTAssertTrue(SidebarDestination.wireless.searchKeywords.contains("Wi-Fi"))
        XCTAssertTrue(SidebarDestination.internetAccess.searchKeywords.contains("PPPoE"))
        XCTAssertTrue(SidebarDestination.dynamicDNS.searchKeywords.contains("DDNS"))
        XCTAssertTrue(SidebarDestination.networkStorage.searchKeywords.contains("SMB"))
        XCTAssertTrue(SidebarDestination.managementControl.searchKeywords.contains("SSH"))
        XCTAssertTrue(SidebarDestination.advancedLuCI.searchKeywords.contains("OpenWrt"))
        XCTAssertEqual(SidebarHub.accessProtectionHub.orderedDestinations, [.parentalControl, .contentProtection])
        XCTAssertEqual(SidebarHub.vpnClientHub.orderedDestinations, [.vpnDashboard, .wireGuardClient, .openVPNClient])
        XCTAssertEqual(SidebarHub.vpnServerHub.orderedDestinations, [.wireGuardServer, .openVPNServer])
        XCTAssertEqual(SidebarHub.tor.orderedDestinations, [.tor])
        XCTAssertEqual(SidebarHub.systemSecurityHub.orderedDestinations, [.managementControl, .adminPassword, .securityScan])
        XCTAssertEqual(SidebarHub.hardwareHub.orderedDestinations, [.switchButton])
        XCTAssertEqual(SidebarHub.timeScheduleHub.orderedDestinations, [.timezone, .timedTask])
        XCTAssertEqual(SidebarHub.diagnosticsHub.orderedDestinations, [.networkQuality, .logView])

        // Dynamic breadcrumb path derived from single source of truth
        XCTAssertEqual(
            SidebarDestination.natAcceleration.breadcrumbPath,
            "\(L10n.Nav.localNetworkTraffic) -> \(L10n.Nav.trafficAcceleration) -> \(L10n.Common.networkAcceleration)"
        )
        XCTAssertEqual(SidebarDestination.connectionSettings.breadcrumbPath, L10n.Common.connectionSettings)

        let viewModel = makeTestViewModel()
        viewModel.systemInfo = SystemInfoResponse(
            model: "custom",
            hardwareFeature: HardwareFeature(fan: false, noled: true, novlan: true, switchButton: ""),
            softwareFeature: SoftwareFeature(
                vpn: false,
                adguard: false,
                tor: false,
                ipv6: false,
                nas: false,
                ksmbd: false,
                nomwan: true
            )
        )
        viewModel.installedSDK4Plugins = [
            UIMenuEntry(view: "momo", parent: "applications", level: 2, index: 50, title: "Momo")
        ]

        // VPN disabled hides VPN hubs & Tor, while remoteAccessHub remains with Tailscale/ZeroTier/DDNS/GoodCloud
        let vpnGroupHubs = viewModel.visibleHubs(for: .vpnRemote)
        XCTAssertFalse(vpnGroupHubs.contains(.vpnClientHub))
        XCTAssertFalse(vpnGroupHubs.contains(.vpnServerHub))
        XCTAssertFalse(vpnGroupHubs.contains(.tor))
        XCTAssertTrue(vpnGroupHubs.contains(.remoteAccessHub))

        // Multi-WAN hidden inside internetHub
        let internetTabs = viewModel.visibleTabs(for: .internetHub)
        XCTAssertFalse(internetTabs.contains(.multiWAN))
        XCTAssertTrue(internetTabs.contains(.internetAccess))

        // AdGuard hidden inside dnsHub, and dnsHub title degrades to "DNS"
        let dnsTabs = viewModel.visibleTabs(for: .dnsHub)
        XCTAssertEqual(dnsTabs, [.dns])
        XCTAssertEqual(viewModel.displayTitle(for: .dnsHub), "DNS")

        // novlan hides `.vlan` but keeps `.staticIPReservation` and `.igmp`, degrading hub title
        let lanTabs = viewModel.visibleTabs(for: .lanHub)
        XCTAssertEqual(lanTabs, [.staticIPReservation, .igmp])
        XCTAssertEqual(viewModel.displayTitle(for: .lanHub), L10n.Nav.lanMulticast)

        // Dynamic SDK4 plugin appears inside extensions while NAS is hidden
        let extHubs = viewModel.visibleHubs(for: .extensions)
        XCTAssertFalse(extHubs.contains(.networkStorage))
        XCTAssertTrue(extHubs.contains(.plugins))
        XCTAssertTrue(extHubs.contains(.sdk4Plugin(viewModel.installedSDK4Plugins[0])))

        // Hardware hub hidden when no switch/fan/LED/USB; connectionSettings excluded from system list yet searchable
        let systemHubs = viewModel.visibleHubs(for: .system)
        XCTAssertEqual(
            systemHubs,
            [.systemSecurityHub, .timeScheduleHub, .firmwareMaintenanceHub, .diagnosticsHub, .advancedLuCI]
        )
        XCTAssertFalse(systemHubs.contains(.hardwareHub))
        XCTAssertTrue(viewModel.allVisibleDestinations().contains(.connectionSettings))
    }

    private func makeTestViewModel() -> RouterAppViewModel {
        RouterAppViewModel(rpcClient: RPCClient(), keychain: InMemoryCredentialsStore())
    }

    nonisolated private static func readBody(from request: URLRequest) -> Data {
        if let body = request.httpBody {
            return body
        }
        guard let stream = request.httpBodyStream else {
            return Data()
        }
        stream.open()
        defer { stream.close() }
        var data = Data()
        let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: 4096)
        defer { buffer.deallocate() }
        while stream.hasBytesAvailable {
            let count = stream.read(buffer, maxLength: 4096)
            if count > 0 {
                data.append(buffer, count: count)
            } else {
                break
            }
        }
        return data
    }

    func testToolbarSegmentedPickerUsesFitDistributionInsteadOfFixedEqualSegmentWidths() {
        let tabs = SidebarHub.firewallPortsHub.orderedDestinations
        let items = tabs.map {
            ToolbarSegmentedPicker<SidebarDestination>.SegmentItem(value: $0, title: $0.shortTabTitle)
        }

        let fitControl = NSSegmentedControl()
        fitControl.trackingMode = .selectOne
        fitControl.segmentStyle = .automatic
        fitControl.segmentDistribution = .fit
        fitControl.controlSize = .regular
        ToolbarSegmentedPicker.configure(
            fitControl,
            items: items,
            selection: .openPorts,
            isEnabled: true,
            accessibilityLabel: "页面切换"
        )

        XCTAssertEqual(fitControl.segmentCount, tabs.count)
        XCTAssertEqual(fitControl.selectedSegment, 1)
        XCTAssertEqual(fitControl.segmentDistribution, .fit)
        for index in 0..<tabs.count {
            XCTAssertEqual(fitControl.width(forSegment: index), 0)
            XCTAssertEqual(fitControl.label(forSegment: index), tabs[index].shortTabTitle)
        }

        let equalWidthControl = NSSegmentedControl()
        equalWidthControl.trackingMode = .selectOne
        equalWidthControl.segmentStyle = .automatic
        equalWidthControl.segmentDistribution = .fillEqually
        equalWidthControl.controlSize = .regular
        equalWidthControl.segmentCount = tabs.count
        for (index, item) in items.enumerated() {
            equalWidthControl.setLabel(item.title, forSegment: index)
        }

        XCTAssertLessThan(
            fitControl.fittingSize.width,
            equalWidthControl.fittingSize.width,
            "Fit-distributed toolbar tabs should be narrower and more balanced than equal-width segments"
        )

        var selected: SidebarDestination = .firewall
        let coordinator = ToolbarSegmentedPicker<SidebarDestination>.Coordinator(
            items: items,
            selection: Binding(get: { selected }, set: { selected = $0 })
        )
        fitControl.selectedSegment = 2 // NAT & UPnP
        coordinator.selectionChanged(fitControl)
        XCTAssertEqual(selected, .natAndUPnP)
        fitControl.selectedSegment = 3 // ACL
        coordinator.selectionChanged(fitControl)
        XCTAssertEqual(selected, .acl)
    }

    func testHubSelectionMemoryRemembersLastTabAndFallsBackWhenGated() {
        let viewModel = makeTestViewModel()

        // Default preferred destination is the hub's first visible tab
        XCTAssertEqual(viewModel.preferredDestination(for: .firewallPortsHub), .firewall)
        XCTAssertEqual(viewModel.preferredDestination(for: .trafficAccelerationHub), .natAcceleration)

        // Switching to SQM and then navigating away remembers SQM for trafficAccelerationHub
        viewModel.requestNavigation(to: .sqm)
        viewModel.requestNavigation(to: .networkQuality)
        XCTAssertEqual(viewModel.preferredDestination(for: .trafficAccelerationHub), .sqm)
        XCTAssertEqual(viewModel.preferredDestination(for: .diagnosticsHub), .networkQuality)

        // Navigating to VLAN and then gating out VLAN falls back cleanly to staticIPReservation
        viewModel.requestNavigation(to: .vlan)
        XCTAssertEqual(viewModel.preferredDestination(for: .lanHub), .vlan)
        viewModel.systemInfo = SystemInfoResponse(
            model: "custom",
            hardwareFeature: HardwareFeature(novlan: true)
        )
        XCTAssertEqual(viewModel.preferredDestination(for: .lanHub), .staticIPReservation)
    }

    func testSoftwareFeatureVLANFalseAlignsNavigationAndStaticBindModule() {
        let viewModel = makeTestViewModel()
        let info = SystemInfoResponse(
            model: "custom-no-sw-vlan",
            hardwareFeature: HardwareFeature(novlan: false),
            softwareFeature: SoftwareFeature(vlan: false)
        )
        viewModel.systemInfo = info

        XCTAssertFalse(info.supportsVLAN)
        XCTAssertFalse(viewModel.visibleDestinationSet().contains(.vlan))
        XCTAssertTrue(viewModel.visibleDestinationSet().contains(.staticIPReservation))
        XCTAssertEqual(viewModel.visibleTabs(for: .lanHub), [.staticIPReservation, .igmp])
        XCTAssertEqual(viewModel.displayTitle(for: .lanHub), L10n.Nav.lanMulticast)
        XCTAssertEqual(viewModel.networkF29ViewModel.staticBindModuleName(systemInfo: info), "lan")
        XCTAssertEqual(viewModel.clientsViewModel.staticBindModuleName(systemInfo: info), "lan")
    }
}

private final class InMemoryCredentialsStore: CredentialsStoring, @unchecked Sendable {
    private var stored: RouterCredentials?

    func save(_ credentials: RouterCredentials) throws {
        stored = credentials
    }

    func load() throws -> RouterCredentials? {
        stored
    }

    func delete() throws {
        stored = nil
    }
}

private final class ViewModelMockURLProtocol: URLProtocol, @unchecked Sendable {
    private static let lock = NSLock()
    private nonisolated(unsafe) static var requestHandler: (@Sendable (URLRequest) throws -> (HTTPURLResponse, Data))?

    static func setHandler(_ handler: (@Sendable (URLRequest) throws -> (HTTPURLResponse, Data))?) {
        lock.lock()
        requestHandler = handler
        lock.unlock()
    }

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        Self.lock.lock()
        let handler = Self.requestHandler
        Self.lock.unlock()

        guard let handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }

        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}
