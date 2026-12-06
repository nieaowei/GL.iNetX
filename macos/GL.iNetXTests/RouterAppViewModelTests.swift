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

    func testSidebarCategoriesAndStaticDestinationsAreComplete() {
        XCTAssertEqual(
            SidebarCategory.allCases.map(\.title),
            ["互联网", "无线", "客户端", "VPN", "应用程序", "网络", "系统"]
        )
        XCTAssertEqual(SidebarDestination.staticDestinations.count, 47)
        XCTAssertEqual(Set(SidebarDestination.staticDestinations.map(\.id)).count, 47)
        XCTAssertTrue(SidebarDestination.knownBuiltInViews.contains("edgerouter"))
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

        let vpnItems = viewModel.visibleDestinations(for: .vpn)
        XCTAssertTrue(vpnItems.contains(.vpnDashboard))
        XCTAssertTrue(vpnItems.contains(.vpnClient))
        XCTAssertTrue(vpnItems.contains(.wireGuardServer))
        XCTAssertTrue(vpnItems.contains(.openVPNServer))
        XCTAssertTrue(vpnItems.contains(.tor))

        let appItems = viewModel.visibleDestinations(for: .applications)
        XCTAssertTrue(appItems.contains(.adGuardHome))
        XCTAssertTrue(appItems.contains(.dynamicDNS))
        XCTAssertTrue(appItems.contains(.networkStorage))

        let systemItems = viewModel.visibleDestinations(for: .system)
        XCTAssertTrue(systemItems.contains(.switchButton))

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
        XCTAssertTrue(viewModel.visibleDestinations(for: .vpn).isEmpty)
        XCTAssertFalse(viewModel.visibleDestinations(for: .applications).contains(.adGuardHome))
        XCTAssertFalse(viewModel.visibleDestinations(for: .applications).contains(.networkStorage))
        XCTAssertFalse(viewModel.visibleDestinations(for: .internet).contains(.multiWAN))
        XCTAssertFalse(viewModel.visibleDestinations(for: .network).contains(.vlan))
        XCTAssertFalse(viewModel.visibleDestinations(for: .network).contains(.ipv6))
        XCTAssertFalse(viewModel.visibleDestinations(for: .system).contains(.switchButton))
    }

    func testSwitchButtonGatingConsistencyBetweenNilAndEmptyHardwareSwitchButton() {
        let viewModel = makeTestViewModel()

        let nilSwitchNoHardwareInfo = SystemInfoResponse(
            model: "custom",
            hardwareFeature: HardwareFeature(fan: false, noled: true, switchButton: nil)
        )
        viewModel.systemInfo = nilSwitchNoHardwareInfo
        XCTAssertFalse(nilSwitchNoHardwareInfo.supportsPhysicalSwitch)
        XCTAssertFalse(viewModel.visibleDestinations(for: .system).contains(.switchButton))

        let emptySwitchNoHardwareInfo = SystemInfoResponse(
            model: "custom",
            hardwareFeature: HardwareFeature(fan: false, noled: true, switchButton: "")
        )
        viewModel.systemInfo = emptySwitchNoHardwareInfo
        XCTAssertFalse(emptySwitchNoHardwareInfo.supportsPhysicalSwitch)
        XCTAssertFalse(viewModel.visibleDestinations(for: .system).contains(.switchButton))

        let fanOnlyInfo = SystemInfoResponse(
            model: "custom-fan",
            hardwareFeature: HardwareFeature(fan: true, noled: true, switchButton: "")
        )
        viewModel.systemInfo = fanOnlyInfo
        XCTAssertFalse(fanOnlyInfo.supportsPhysicalSwitch)
        XCTAssertTrue(viewModel.visibleDestinations(for: .system).contains(.switchButton))

        let enabledSwitchInfo = SystemInfoResponse(
            model: "mt3600be",
            hardwareFeature: HardwareFeature(switchButton: "gpio-465")
        )
        viewModel.systemInfo = enabledSwitchInfo
        XCTAssertTrue(enabledSwitchInfo.supportsPhysicalSwitch)
        XCTAssertTrue(viewModel.visibleDestinations(for: .system).contains(.switchButton))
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

        let appViews = viewModel.visibleDestinations(for: .applications).map(\.webViewKey)
        XCTAssertTrue(appViews.contains("momo"))
        XCTAssertTrue(appViews.contains("avahi-daemon"))
        XCTAssertTrue(appViews.contains("udp-discovery-relay"))
        XCTAssertFalse(appViews.contains("bark"))
        XCTAssertFalse(appViews.contains("goodpas"))
        for groupView in ["vpn", "network", "flowcontrol", "security", "applications", "system", "home"] {
            XCTAssertFalse(appViews.contains(groupView), "Group header \(groupView) must not leak into applications")
        }
        // Built-in view is not duplicated as sdk4Plugin
        XCTAssertEqual(appViews.filter { $0 == "vpndashboard" }.count, 0)
        XCTAssertTrue(viewModel.visibleDestinations(for: .vpn).contains(.vpnDashboard))
    }

    func testSidebarHubsPartitionAllStaticDestinationsAndRespectGating() {
        XCTAssertEqual(SidebarHubGroup.allCases.count, 6)
        XCTAssertEqual(SidebarHub.pinnedHubs, [.overview, .clientsHub])
        XCTAssertEqual(SidebarHub.staticHubs.count, 22)
        XCTAssertEqual(SidebarHubGroup.defaultExpanded, Set(SidebarHubGroup.allCases))

        let allPartitioned = SidebarHub.staticHubs.flatMap(\.orderedDestinations)
        XCTAssertEqual(allPartitioned.count, 47)
        XCTAssertEqual(Set(allPartitioned.map(\.id)).count, 47)
        XCTAssertEqual(Set(allPartitioned), Set(SidebarDestination.staticDestinations))

        for hub in SidebarHub.staticHubs {
            for destination in hub.orderedDestinations {
                XCTAssertEqual(destination.sidebarHub, hub)
            }
        }
        XCTAssertEqual(SidebarHub.internetHub.orderedDestinations, [.internetAccess, .multiWAN])
        XCTAssertEqual(SidebarHub.modeAndPortsHub.orderedDestinations, [.networkMode, .ethernetPorts])
        XCTAssertTrue(SidebarDestination.networkMode.searchKeywords.contains("Drop-in Gateway"))
        XCTAssertTrue(SidebarDestination.networkMode.searchKeywords.contains("edgerouter"))
        XCTAssertEqual(SidebarHub.vlan.orderedDestinations, [.vlan, .igmp])
        XCTAssertEqual(SidebarHub.firewallPortsHub.orderedDestinations, [.firewall, .openPorts, .natAdvanced, .upnp, .acl])
        XCTAssertEqual(SidebarHub.systemSecurityHub.orderedDestinations, [.managementControl, .adminPassword, .securityScan])
        XCTAssertEqual(SidebarHub.vpnClient.orderedDestinations, [.vpnClient, .tor])
        XCTAssertEqual(SidebarHub.vpnServerHub.orderedDestinations, [.wireGuardServer, .openVPNServer])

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

        // VPN disabled hides VPN hubs, but remoteAccessHub remains with Tailscale/ZeroTier/DDNS/GoodCloud
        let vpnGroupHubs = viewModel.visibleHubs(for: .vpnRemote)
        XCTAssertFalse(vpnGroupHubs.contains(.vpnDashboard))
        XCTAssertFalse(vpnGroupHubs.contains(.vpnClient))
        XCTAssertFalse(vpnGroupHubs.contains(.vpnServerHub))
        XCTAssertTrue(vpnGroupHubs.contains(.remoteAccessHub))

        // Multi-WAN hidden inside internetHub
        let internetTabs = viewModel.visibleTabs(for: .internetHub)
        XCTAssertFalse(internetTabs.contains(.multiWAN))
        XCTAssertTrue(internetTabs.contains(.internetAccess))

        // AdGuard hidden inside accessProtectionHub
        let protectionTabs = viewModel.visibleTabs(for: .accessProtectionHub)
        XCTAssertFalse(protectionTabs.contains(.adGuardHome))
        XCTAssertTrue(protectionTabs.contains(.parentalControl))

        // Physical switch hidden inside generalSettingsHub
        let generalTabs = viewModel.visibleTabs(for: .generalSettingsHub)
        XCTAssertFalse(generalTabs.contains(.switchButton))
        XCTAssertEqual(generalTabs, [.timezone, .timedTask])

        // Dynamic SDK4 plugin appears inside extensions while NAS is hidden; system hubs remain separated
        let extHubs = viewModel.visibleHubs(for: .extensions)
        XCTAssertFalse(extHubs.contains(.networkStorage))
        XCTAssertTrue(extHubs.contains(.plugins))
        XCTAssertTrue(extHubs.contains(.sdk4Plugin(viewModel.installedSDK4Plugins[0])))
        XCTAssertFalse(extHubs.contains(.generalSettingsHub))

        let systemHubs = viewModel.visibleHubs(for: .system)
        XCTAssertEqual(
            systemHubs,
            [.generalSettingsHub, .firmwareMaintenanceHub, .logView, .advancedLuCI, .connectionSettings]
        )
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
        fitControl.selectedSegment = 3 // UPnP
        coordinator.selectionChanged(fitControl)
        XCTAssertEqual(selected, .upnp)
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
