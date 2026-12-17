import Foundation

enum SidebarDestination: Hashable, Identifiable, Sendable {
    // 置顶 (3)
    case overview
    case clients
    case flowStatistics

    // 1. 接入与无线 (5)
    case internetAccess
    case multiWAN
    case wireless
    case easyMesh
    case networkMode

    // 2. 本地网络与流量 (10)
    case ethernetPorts
    case vlan
    case staticIPReservation
    case igmp
    case ipv6
    case dns
    case adGuardHome
    case natAcceleration
    case qos
    case sqm

    // 3. 防火墙与管控 (6)
    case firewall
    case openPorts
    case natAndUPnP
    case acl
    case parentalControl
    case contentProtection

    // 4. VPN 与远程访问 (10)
    case vpnDashboard
    case wireGuardClient
    case openVPNClient
    case wireGuardServer
    case openVPNServer
    case tor
    case tailscale
    case zeroTier
    case dynamicDNS
    case goodCloud

    // 5. 扩展服务 (2 static + dynamic SDK4 plugins)
    case networkStorage
    case plugins
    case sdk4Plugin(UIMenuEntry)

    // 6. 系统与运维 (11)
    case managementControl
    case adminPassword
    case securityScan
    case switchButton
    case timezone
    case timedTask
    case upgrade
    case reset
    case networkQuality
    case logView
    case advancedLuCI

    // App 级独立入口 (1)
    case connectionSettings

    /// Router-scoped static destinations partitioned by `SidebarHub.staticHubs`.
    static let routerStaticDestinations: [SidebarDestination] = [
        // 置顶
        .overview,
        .clients,
        .flowStatistics,
        // 接入与无线
        .internetAccess,
        .multiWAN,
        .wireless,
        .easyMesh,
        .networkMode,
        // 本地网络与流量
        .ethernetPorts,
        .vlan,
        .staticIPReservation,
        .igmp,
        .ipv6,
        .dns,
        .adGuardHome,
        .natAcceleration,
        .qos,
        .sqm,
        // 防火墙与管控
        .firewall,
        .openPorts,
        .natAndUPnP,
        .acl,
        .parentalControl,
        .contentProtection,
        // VPN 与远程访问
        .vpnDashboard,
        .wireGuardClient,
        .openVPNClient,
        .wireGuardServer,
        .openVPNServer,
        .tor,
        .tailscale,
        .zeroTier,
        .dynamicDNS,
        .goodCloud,
        // 扩展服务
        .networkStorage,
        .plugins,
        // 系统与运维
        .managementControl,
        .adminPassword,
        .securityScan,
        .switchButton,
        .timezone,
        .timedTask,
        .upgrade,
        .reset,
        .networkQuality,
        .logView,
        .advancedLuCI
    ]

    /// App-level destinations not belonging to any router sidebar group.
    static let appLevelDestinations: [SidebarDestination] = [
        .connectionSettings
    ]

    /// All static destinations (router-scoped + app-level).
    static let staticDestinations: [SidebarDestination] = routerStaticDestinations + appLevelDestinations

    static let knownBuiltInViews: Set<String> = {
        var views = Set(staticDestinations.map(\.webViewKey))
        views.formUnion([
            "account", "lan", "local-access", "nas", "easymesh", "tailscale", "zerotier",
            "edgerouter", "vlan", "vpn-client", "upnp", "netadvanced",
            "home", "cloud", "vpn", "network", "flowcontrol", "security", "applications", "system"
        ])
        return views
    }()

    static let excludedUnsupportedViews: Set<String> = [
        "bark",
        "goodpas",
        "cellular-detail",
        "sms",
        "esim",
        "login",
        "welcome",
        "process"
    ]

    static func == (lhs: SidebarDestination, rhs: SidebarDestination) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    var id: String {
        switch self {
        case .sdk4Plugin(let entry):
            return "sdk4Plugin:\(entry.view)"
        default:
            return webViewKey
        }
    }

    var isAppLevelDestination: Bool {
        switch self {
        case .connectionSettings:
            return true
        default:
            return false
        }
    }

    /// Whether this destination is supported by the connected router's hardware/software features.
    /// Note: Never applies WebUI `lang_hide: ["zh-cn"]` / `countryCode == "CN"` censorship to
    /// VPN, AdGuard Home, DDNS, or Tor.
    func isSupported(by systemInfo: SystemInfoResponse?) -> Bool {
        guard let info = systemInfo else { return true }
        let hw = info.hardwareFeature
        let sw = info.softwareFeature

        switch self {
        case .networkStorage:
            return sw?.nas != false
        case .switchButton:
            guard let hw else { return true }
            let hasPhysicalSwitch = !(hw.switchButton ?? "").isEmpty
            let hasFan = hw.fan == true
            let hasLED = hw.noled != true
            let hasUSB3 = !(hw.usb3 ?? "").isEmpty
            return hasPhysicalSwitch || hasFan || hasLED || hasUSB3
        case .vlan:
            return info.supportsVLAN
        case .staticIPReservation:
            // Static DHCP lease binding works on both VLAN (`vlan_subnet`) and non-VLAN (`lan`) devices.
            return true
        case .vpnDashboard, .wireGuardClient, .openVPNClient, .wireGuardServer, .openVPNServer:
            return sw?.vpn != false
        case .adGuardHome:
            return sw?.adguard != false
        case .tor:
            return sw?.tor != false
        case .ipv6:
            return sw?.ipv6 != false
        case .multiWAN:
            return sw?.nomwan != true
        default:
            return true
        }
    }

    var webViewKey: String {
        switch self {
        case .overview: return "overview"
        case .clients: return "clients"
        case .flowStatistics: return "flowstatistics"
        case .internetAccess: return "internet"
        case .multiWAN: return "multiwan"
        case .wireless: return "wireless"
        case .easyMesh: return "mesh"
        case .networkMode: return "bridge"
        case .ethernetPorts: return "ethernet-port"
        case .vlan: return "vlan"
        case .staticIPReservation: return "static-ip-reservation"
        case .igmp: return "igmp"
        case .ipv6: return "ipv6"
        case .dns: return "dnsview"
        case .adGuardHome: return "adguardhome"
        case .natAcceleration: return "netnat"
        case .qos: return "qos"
        case .sqm: return "sqm"
        case .acl: return "acl-view"
        case .firewall: return "firewallview"
        case .openPorts: return "open-ports"
        case .natAndUPnP: return "nat-upnp"
        case .parentalControl: return "parental-control"
        case .contentProtection: return "contentprotection"
        case .vpnDashboard: return "vpndashboard"
        case .wireGuardClient: return "vpn-client-wireguard"
        case .openVPNClient: return "vpn-client-openvpn"
        case .wireGuardServer: return "wgserver"
        case .openVPNServer: return "ovpnserver"
        case .tor: return "torview"
        case .tailscale: return "tailscaleview"
        case .zeroTier: return "zerotierview"
        case .dynamicDNS: return "dynamicdns"
        case .goodCloud: return "cloud"
        case .networkStorage: return "nasview"
        case .plugins: return "plugins"
        case .sdk4Plugin(let entry): return entry.view
        case .managementControl: return "management-control"
        case .adminPassword: return "admin-password"
        case .securityScan: return "secure-scan"
        case .switchButton: return "btnsettings"
        case .timezone: return "timezone"
        case .timedTask: return "timedtask"
        case .upgrade: return "upgrade"
        case .reset: return "reset"
        case .networkQuality: return "network-quality"
        case .logView: return "logview"
        case .advancedLuCI: return "advanced"
        case .connectionSettings: return "connection-settings"
        }
    }

    var title: String {
        switch self {
        case .overview: return L10n.Common.systemOverview
        case .clients: return L10n.Common.clientManagement
        case .flowStatistics: return L10n.Common.appTrafficStatistics
        case .internetAccess: return L10n.Common.internetAccess
        case .multiWAN: return L10n.Common.multiwan
        case .wireless: return L10n.Common.wifiSettings
        case .easyMesh: return "EasyMesh"
        case .networkMode: return L10n.Common.operatingMode
        case .ethernetPorts: return L10n.Common.ethernetPorts
        case .vlan: return L10n.Common.subnetsVlan
        case .staticIPReservation: return L10n.Common.staticIpReservations
        case .igmp: return L10n.Common.igmpMulticast
        case .ipv6: return "IPv6"
        case .dns: return L10n.Common.dnsSettings
        case .adGuardHome: return "AdGuard Home"
        case .natAcceleration: return L10n.Common.networkAcceleration
        case .qos: return "QoS"
        case .sqm: return "SQM"
        case .acl: return L10n.Common.aclAccessControl
        case .firewall: return L10n.Common.portForwardingDmz
        case .openPorts: return L10n.Common.routerOpenPorts
        case .natAndUPnP: return L10n.Common.natUpnp
        case .parentalControl: return L10n.Common.parentalControl
        case .contentProtection: return L10n.Common.contentFiltering
        case .vpnDashboard: return L10n.Common.policiesConnections
        case .wireGuardClient: return L10n.Common.wireguardClient
        case .openVPNClient: return L10n.Common.openvpnClient
        case .wireGuardServer: return L10n.Common.wireguardServer
        case .openVPNServer: return L10n.Common.openvpnServer
        case .tor: return L10n.Common.torNetwork
        case .tailscale: return "Tailscale"
        case .zeroTier: return "ZeroTier"
        case .dynamicDNS: return L10n.Common.dynamicDns
        case .goodCloud: return "GoodCloud"
        case .networkStorage: return L10n.Common.networkStorage
        case .plugins: return L10n.Common.packages
        case .sdk4Plugin(let entry): return entry.displayTitle
        case .managementControl: return L10n.Common.adminAccess
        case .adminPassword: return L10n.Common.adminPassword
        case .securityScan: return L10n.Common.securityScan
        case .switchButton: return L10n.Common.hardwarePeripherals
        case .timezone: return L10n.Common.timeZoneSettings
        case .timedTask: return L10n.Common.scheduledTasks
        case .upgrade: return L10n.Common.firmwareUpgrade
        case .reset: return L10n.Common.rebootReset
        case .networkQuality: return L10n.Common.networkQuality
        case .logView: return L10n.Common.systemLog
        case .advancedLuCI: return L10n.Common.advancedSettingsLuci
        case .connectionSettings: return L10n.Common.connectionSettings
        }
    }

    var shortTabTitle: String {
        switch self {
        case .clients: return L10n.Common.clients
        case .flowStatistics: return L10n.Nav.appTraffic
        case .staticIPReservation: return L10n.Common.staticIp
        case .igmp: return "IGMP"
        case .firewall: return L10n.Nav.portForward
        case .openPorts: return L10n.Nav.openPorts
        case .acl: return "ACL"
        case .wireGuardClient, .wireGuardServer: return "WireGuard"
        case .openVPNClient, .openVPNServer: return "OpenVPN"
        case .dynamicDNS: return "DDNS"
        default: return title
        }
    }

    var systemImage: String {
        switch self {
        case .overview: return "cpu"
        case .clients: return "laptopcomputer.and.iphone"
        case .flowStatistics: return "chart.bar.xaxis"
        case .internetAccess: return "globe"
        case .multiWAN: return "arrow.triangle.branch"
        case .wireless: return "wifi"
        case .easyMesh: return "circle.hexagongrid.fill"
        case .networkMode: return "point.3.connected.trianglepath.dotted"
        case .ethernetPorts: return "cable.connector"
        case .vlan: return "square.split.2x2"
        case .staticIPReservation: return "pin.circle"
        case .igmp: return "dot.radiowaves.left.and.right"
        case .ipv6: return "6.circle"
        case .dns: return "magnifyingglass.circle"
        case .adGuardHome: return "checkmark.shield"
        case .natAcceleration: return "bolt.horizontal"
        case .qos: return "speedometer"
        case .sqm: return "waveform.path.ecg"
        case .acl: return "checklist.checked"
        case .firewall: return "flame"
        case .openPorts: return "door.left.hand.open"
        case .natAndUPnP: return "arrow.left.arrow.right.circle"
        case .parentalControl: return "figure.2.and.child.holdinghands"
        case .contentProtection: return "hand.raised.fill"
        case .vpnDashboard: return "shield.lefthalf.filled"
        case .wireGuardClient: return "network.badge.shield.half.filled"
        case .openVPNClient: return "network.badge.shield.half.filled"
        case .wireGuardServer: return "lock.laptopcomputer"
        case .openVPNServer: return "lock.rectangle.stack"
        case .tor: return "eye.slash"
        case .tailscale: return "link.circle"
        case .zeroTier: return "circle.grid.cross"
        case .dynamicDNS: return "globe.badge.chevron.backward"
        case .goodCloud: return "cloud"
        case .networkStorage: return "externaldrive.connected.to.line.below"
        case .plugins: return "puzzlepiece.extension"
        case .sdk4Plugin: return "puzzlepiece"
        case .managementControl: return "key.viewfinder"
        case .adminPassword: return "key"
        case .securityScan: return "shield.checkered"
        case .switchButton: return "switch.2"
        case .timezone: return "clock"
        case .timedTask: return "calendar.badge.clock"
        case .upgrade: return "arrow.down.circle"
        case .reset: return "arrow.counterclockwise.circle"
        case .networkQuality: return "antenna.radiowaves.left.and.right"
        case .logView: return "doc.text.magnifyingglass"
        case .advancedLuCI: return "terminal"
        case .connectionSettings: return "link"
        }
    }

    var searchKeywords: [String] {
        switch self {
        case .overview:
            return [L10n.Common.status, L10n.Nav.dashboard, "Dashboard", "CPU", L10n.Nav.memory]
        case .clients:
            return [L10n.Nav.devices, L10n.Nav.onlineDevices, L10n.Common.macAccessControlList, L10n.Common.blacklist, L10n.Common.allowlist, L10n.Common.accessControl, L10n.Common.speedLimit, "MAC"]
        case .flowStatistics:
            return [L10n.Nav.statistics, "DPI", L10n.Nav.traffic, "Traffic"]
        case .internetAccess:
            return ["WAN", "PPPoE", "DHCP", L10n.Nav.dialUp, L10n.Nav.repeater, "Repeater", L10n.Nav.tethering, "Tethering", L10n.Nav.cellular, "Modem", "4G", "5G"]
        case .multiWAN:
            return ["WAN", "Failover", "Load Balance", L10n.Common.failover, L10n.Common.loadBalancing, L10n.Nav.dualWan]
        case .wireless:
            return ["Wi-Fi", "WiFi", "SSID", "MLO", L10n.Common.guest, "Guest", "2.4G", "5G", L10n.Common.channel, "Channel"]
        case .easyMesh:
            return ["Mesh", L10n.Nav.meshNetworking, L10n.Common.primaryNode, L10n.Nav.subNode]
        case .networkMode:
            return [
                L10n.Common.networkMode,
                L10n.Nav.dropinGateway,
                "Drop-in Gateway",
                "edgerouter",
                L10n.Nav.bridge,
                "Bridge",
                "AP",
                "WDS",
                L10n.Nav.extender,
                "Extender"
            ]
        case .ethernetPorts:
            return [L10n.Nav.ethernetPorts, "WAN", "LAN", "MAC", "VLAN Trunk", "Ethernet"]
        case .vlan:
            return [L10n.Nav.lan, "LAN", "DHCP", "Subnet", "Guest", "IoT", "802.1Q"]
        case .staticIPReservation:
            return ["DHCP", L10n.Nav.fixedIp, L10n.Nav.staticBinding, L10n.Nav.staticAssignment, "Static Lease"]
        case .igmp:
            return ["IPTV", "IGMP Snooping", L10n.Nav.multicast, "Multicast"]
        case .ipv6:
            return ["NAT6", "Passthrough", "SLAAC", "DHCPv6"]
        case .dns:
            return ["DoT", "DoH", "Hosts", "DNS", L10n.Common.encryptedDns, L10n.Nav.customDomain]
        case .adGuardHome:
            return [L10n.Nav.adBlocking, L10n.Nav.adRemoval, L10n.Nav.adFiltering, "AdGuard", "DNS"]
        case .natAcceleration:
            return ["NetNat", "NAT Offload", L10n.Nav.hardwareAcceleration, L10n.Nav.flowOffload]
        case .qos:
            return [L10n.Common.speedLimit, L10n.Nav.bandwidth, L10n.Nav.trafficControl, L10n.Common.priority, "DPI QoS"]
        case .sqm:
            return [L10n.Common.speedLimit, L10n.Nav.bandwidth, L10n.Nav.trafficControl, "Bufferbloat", L10n.Nav.bufferbloat, "CAKE", "FQ_CODEL"]
        case .acl:
            return ["ACL", L10n.Common.accessControl, L10n.Nav.firewall, L10n.Nav.rules]
        case .firewall:
            return [L10n.Nav.firewall, L10n.Nav.portForward, L10n.Nav.portMapping, "DMZ", "Port Forwarding"]
        case .openPorts:
            return [L10n.Nav.firewall, L10n.Common.port, "Open Ports"]
        case .natAndUPnP:
            return ["UPnP", L10n.Nav.natTraversalV2, "Full Cone NAT", "SIP ALG", "netadvanced", "upnp", L10n.Nav.automaticPortMapping]
        case .parentalControl:
            return [L10n.Nav.kids, L10n.Nav.timeLimit, L10n.Nav.pauseInternet, "DPI"]
        case .contentProtection:
            return [L10n.Nav.webFiltering, L10n.Nav.block, L10n.Nav.securityProtection, "DPI"]
        case .vpnDashboard:
            return [L10n.Nav.vpnDashboard, L10n.Nav.policyRouting, "Kill Switch", "VPN", L10n.Nav.splitTunneling]
        case .wireGuardClient:
            return ["VPN", "WireGuard", "WG", "AmneziaWG", "vpn-client"]
        case .openVPNClient:
            return ["VPN", "OpenVPN", "OVPN", "ovpn", "vpn-client"]
        case .wireGuardServer:
            return ["VPN", "WireGuard", "WG", L10n.Common.server]
        case .openVPNServer:
            return ["VPN", "OpenVPN", "OVPN", L10n.Common.server]
        case .tor:
            return ["Tor", L10n.Nav.onionRouting, L10n.Nav.anonymous]
        case .tailscale:
            return [L10n.Nav.meshVpn, L10n.Nav.natTraversal, "Exit Node", "Mesh VPN"]
        case .zeroTier:
            return [L10n.Nav.meshVpn, L10n.Nav.natTraversal, "SD-WAN", "Mesh VPN"]
        case .dynamicDNS:
            return ["DDNS", L10n.Common.domain, L10n.Nav.publicIp, L10n.Nav.remoteAccess]
        case .goodCloud:
            return [L10n.Nav.cloudManagement, L10n.Nav.remoteManagement, "Cloud"]
        case .networkStorage:
            return ["NAS", "SMB", "Samba", "WebDAV", "DLNA", L10n.Nav.fileSharing, "USB"]
        case .plugins:
            return [L10n.Nav.plugins, "opkg", L10n.Nav.packageFeeds, L10n.Common.install, "Packages"]
        case .managementControl:
            return ["SSH", "HTTPS", "HTTP", L10n.Common.port, L10n.Nav.remoteManagement, L10n.Nav.adminPortal, "LuCI"]
        case .adminPassword:
            return ["root", "Password", L10n.Common.password, L10n.Nav.loginPassword]
        case .securityScan:
            return [L10n.Nav.healthCheck, L10n.Nav.securityCheck, L10n.Nav.vulnerability, L10n.Nav.risks]
        case .switchButton:
            return [L10n.Nav.toggleSwitch, L10n.Common.coolingFan, "LED", "USB", "USB 3.0"]
        case .timezone:
            return ["NTP", L10n.Common.time, L10n.Nav.clock, "UTC", "Time Zone"]
        case .timedTask:
            return ["Cron", L10n.Nav.cronJobs, L10n.Common.scheduledReboot, L10n.Common.timerSwitch, "LED", "Wi-Fi"]
        case .upgrade:
            return ["OTA", L10n.Nav.flashFirmware, L10n.Common.update, L10n.Common.version, "DPI"]
        case .reset:
            return [L10n.Common.restart, L10n.Common.factoryReset, "Reboot", "Factory Reset"]
        case .networkQuality:
            return [L10n.Nav.speedTest, "Bufferbloat", L10n.Nav.bufferbloat, "Ping", "Speedtest", L10n.Nav.latency]
        case .logView:
            return ["Log", "Syslog", "Kernel", L10n.Common.crashLogs, L10n.Common.kernelLog, L10n.Common.export]
        case .advancedLuCI:
            return ["OpenWrt", "LuCI", L10n.Common.advanced, "WebUI"]
        case .connectionSettings:
            return ["Keychain", "HTTPS", L10n.Common.routerAddress, L10n.Nav.loginCredentials, "Host", "TLS"]
        case .sdk4Plugin:
            return [L10n.Nav.plugins, "SDK4"]
        }
    }

    var sidebarHub: SidebarHub? {
        switch self {
        case .overview:
            return .overview
        case .clients, .flowStatistics:
            return .clientsHub
        case .internetAccess, .multiWAN:
            return .internetHub
        case .wireless, .easyMesh:
            return .wirelessHub
        case .networkMode:
            return .networkMode
        case .ethernetPorts:
            return .ethernetPorts
        case .vlan, .staticIPReservation, .igmp:
            return .lanHub
        case .ipv6:
            return .ipv6
        case .dns, .adGuardHome:
            return .dnsHub
        case .natAcceleration, .qos, .sqm:
            return .trafficAccelerationHub
        case .acl, .firewall, .openPorts, .natAndUPnP:
            return .firewallPortsHub
        case .parentalControl, .contentProtection:
            return .accessProtectionHub
        case .vpnDashboard, .wireGuardClient, .openVPNClient:
            return .vpnClientHub
        case .wireGuardServer, .openVPNServer:
            return .vpnServerHub
        case .tor:
            return .tor
        case .tailscale, .zeroTier, .dynamicDNS, .goodCloud:
            return .remoteAccessHub
        case .networkStorage:
            return .networkStorage
        case .plugins:
            return .plugins
        case .sdk4Plugin(let entry):
            return .sdk4Plugin(entry)
        case .managementControl, .adminPassword, .securityScan:
            return .systemSecurityHub
        case .switchButton:
            return .hardwareHub
        case .timezone, .timedTask:
            return .timeScheduleHub
        case .upgrade, .reset:
            return .firmwareMaintenanceHub
        case .networkQuality, .logView:
            return .diagnosticsHub
        case .advancedLuCI:
            return .advancedLuCI
        case .connectionSettings:
            return nil
        }
    }

    /// Human-readable navigation breadcrumb path derived dynamically from the single-source-of-truth IA.
    var breadcrumbPath: String {
        breadcrumbPath(visibleTabs: nil)
    }

    func breadcrumbPath(visibleTabs: [SidebarDestination]?) -> String {
        guard let hub = sidebarHub else {
            return title
        }
        let resolvedTabs = visibleTabs ?? hub.orderedDestinations
        let hubTitle = hub.displayTitle(visibleTabs: resolvedTabs)
        var parts: [String] = []
        if let group = hub.group {
            parts.append(group.title)
        }
        parts.append(hubTitle)
        if resolvedTabs.count > 1 {
            parts.append(shortTabTitle)
        }
        return parts.joined(separator: " -> ")
    }
}

enum SidebarHubGroup: String, CaseIterable, Identifiable, Hashable, Sendable {
    case connectivity
    case localNetwork
    case securityControl
    case vpnRemote
    case extensions
    case system

    static let defaultExpanded: Set<SidebarHubGroup> = Set(allCases)
    static let compactExpanded: Set<SidebarHubGroup> = [.connectivity, .localNetwork, .securityControl]

    var id: String { rawValue }

    var title: String {
        switch self {
        case .connectivity: return L10n.Nav.accessWireless
        case .localNetwork: return L10n.Nav.localNetworkTraffic
        case .securityControl: return L10n.Nav.firewallControl
        case .vpnRemote: return L10n.Nav.vpnRemoteAccess
        case .extensions: return L10n.Nav.extensions
        case .system: return L10n.Nav.systemOperations
        }
    }

    var systemImage: String {
        switch self {
        case .connectivity: return "wifi.router"
        case .localNetwork: return "network"
        case .securityControl: return "checkmark.shield"
        case .vpnRemote: return "lock.shield"
        case .extensions: return "puzzlepiece.extension"
        case .system: return "gearshape"
        }
    }
}

enum SidebarHub: Hashable, Identifiable, Sendable {
    // 置顶入口 (2)
    case overview
    case clientsHub

    // 1. 接入与无线 (3)
    case internetHub
    case wirelessHub
    case networkMode

    // 2. 本地网络与流量 (5)
    case ethernetPorts
    case lanHub
    case ipv6
    case dnsHub
    case trafficAccelerationHub

    // 3. 防火墙与管控 (2)
    case firewallPortsHub
    case accessProtectionHub

    // 4. VPN 与远程访问 (4)
    case vpnClientHub
    case vpnServerHub
    case tor
    case remoteAccessHub

    // 5. 扩展服务 (2 static + dynamic SDK4 plugins)
    case networkStorage
    case plugins
    case sdk4Plugin(UIMenuEntry)

    // 6. 系统与运维 (6)
    case systemSecurityHub
    case hardwareHub
    case timeScheduleHub
    case firmwareMaintenanceHub
    case diagnosticsHub
    case advancedLuCI

    static func == (lhs: SidebarHub, rhs: SidebarHub) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    static let pinnedHubs: [SidebarHub] = [
        .overview,
        .clientsHub
    ]

    static let staticHubs: [SidebarHub] = [
        // 置顶
        .overview,
        .clientsHub,
        // 接入与无线
        .internetHub,
        .wirelessHub,
        .networkMode,
        // 本地网络与流量
        .ethernetPorts,
        .lanHub,
        .ipv6,
        .dnsHub,
        .trafficAccelerationHub,
        // 防火墙与管控
        .firewallPortsHub,
        .accessProtectionHub,
        // VPN 与远程访问
        .vpnClientHub,
        .vpnServerHub,
        .tor,
        .remoteAccessHub,
        // 扩展服务
        .networkStorage,
        .plugins,
        // 系统与运维
        .systemSecurityHub,
        .hardwareHub,
        .timeScheduleHub,
        .firmwareMaintenanceHub,
        .diagnosticsHub,
        .advancedLuCI
    ]

    static func staticHubs(for group: SidebarHubGroup) -> [SidebarHub] {
        staticHubs.filter { $0.group == group }
    }

    var id: String {
        switch self {
        case .overview: return "hub.overview"
        case .clientsHub: return "hub.clients"
        case .internetHub: return "hub.internet"
        case .wirelessHub: return "hub.wireless"
        case .networkMode: return "hub.networkMode"
        case .ethernetPorts: return "hub.ethernetPorts"
        case .lanHub: return "hub.lan"
        case .ipv6: return "hub.ipv6"
        case .dnsHub: return "hub.dns"
        case .trafficAccelerationHub: return "hub.trafficAcceleration"
        case .firewallPortsHub: return "hub.firewallPorts"
        case .accessProtectionHub: return "hub.accessProtection"
        case .vpnClientHub: return "hub.vpnClient"
        case .vpnServerHub: return "hub.vpnServer"
        case .tor: return "hub.tor"
        case .remoteAccessHub: return "hub.remoteAccess"
        case .networkStorage: return "hub.networkStorage"
        case .plugins: return "hub.plugins"
        case .sdk4Plugin(let entry): return "hub.sdk4Plugin:\(entry.view)"
        case .systemSecurityHub: return "hub.systemSecurity"
        case .hardwareHub: return "hub.hardware"
        case .timeScheduleHub: return "hub.timeSchedule"
        case .firmwareMaintenanceHub: return "hub.firmwareMaintenance"
        case .diagnosticsHub: return "hub.diagnostics"
        case .advancedLuCI: return "hub.advancedLuCI"
        }
    }

    var group: SidebarHubGroup? {
        switch self {
        case .overview, .clientsHub:
            return nil
        case .internetHub, .wirelessHub, .networkMode:
            return .connectivity
        case .ethernetPorts, .lanHub, .ipv6, .dnsHub, .trafficAccelerationHub:
            return .localNetwork
        case .firewallPortsHub, .accessProtectionHub:
            return .securityControl
        case .vpnClientHub, .vpnServerHub, .tor, .remoteAccessHub:
            return .vpnRemote
        case .networkStorage, .plugins, .sdk4Plugin:
            return .extensions
        case .systemSecurityHub, .hardwareHub, .timeScheduleHub, .firmwareMaintenanceHub, .diagnosticsHub, .advancedLuCI:
            return .system
        }
    }

    var title: String {
        switch self {
        case .overview: return L10n.Common.systemOverview
        case .clientsHub: return L10n.Nav.clientsStatistics
        case .internetHub: return L10n.Nav.internet
        case .wirelessHub: return L10n.Nav.wifi
        case .networkMode: return L10n.Common.operatingMode
        case .ethernetPorts: return L10n.Common.ethernetPorts
        case .lanHub: return L10n.Nav.lanSubnets
        case .ipv6: return "IPv6"
        case .dnsHub: return L10n.Nav.dnsAdBlocking
        case .trafficAccelerationHub: return L10n.Nav.trafficAcceleration
        case .firewallPortsHub: return L10n.Nav.firewallPorts
        case .accessProtectionHub: return L10n.Nav.internetAccessControl
        case .vpnClientHub: return L10n.Common.vpnClient
        case .vpnServerHub: return L10n.Nav.vpnServer
        case .tor: return L10n.Common.torNetwork
        case .remoteAccessHub: return L10n.Nav.meshRemoteAccess
        case .networkStorage: return L10n.Common.networkStorage
        case .plugins: return L10n.Common.packages
        case .sdk4Plugin(let entry): return entry.displayTitle
        case .systemSecurityHub: return L10n.Nav.securityAccess
        case .hardwareHub: return L10n.Common.hardwarePeripherals
        case .timeScheduleHub: return L10n.Nav.timeSchedules
        case .firmwareMaintenanceHub: return L10n.Nav.firmwareMaintenance
        case .diagnosticsHub: return L10n.Nav.diagnosticsLogs
        case .advancedLuCI: return L10n.Common.advancedSettingsLuci
        }
    }

    /// Capability-aware display title so composite hubs never advertise hidden tabs.
    func displayTitle(visibleTabs: [SidebarDestination]) -> String {
        switch self {
        case .dnsHub:
            return visibleTabs.contains(.adGuardHome) ? title : "DNS"
        case .lanHub:
            return visibleTabs.contains(.vlan) ? title : L10n.Nav.lanMulticast
        default:
            return title
        }
    }

    var systemImage: String {
        switch self {
        case .overview: return "cpu"
        case .clientsHub: return "laptopcomputer.and.iphone"
        case .internetHub: return "globe"
        case .wirelessHub: return "wifi"
        case .networkMode: return "point.3.connected.trianglepath.dotted"
        case .ethernetPorts: return "cable.connector"
        case .lanHub: return "square.split.2x2"
        case .ipv6: return "6.circle"
        case .dnsHub: return "magnifyingglass.circle"
        case .trafficAccelerationHub: return "speedometer"
        case .firewallPortsHub: return "flame"
        case .accessProtectionHub: return "hand.raised.fill"
        case .vpnClientHub: return "network.badge.shield.half.filled"
        case .vpnServerHub: return "lock.laptopcomputer"
        case .tor: return "eye.slash"
        case .remoteAccessHub: return "link.circle"
        case .networkStorage: return "externaldrive.connected.to.line.below"
        case .plugins: return "puzzlepiece.extension"
        case .sdk4Plugin: return "puzzlepiece"
        case .systemSecurityHub: return "shield.checkered"
        case .hardwareHub: return "switch.2"
        case .timeScheduleHub: return "clock"
        case .firmwareMaintenanceHub: return "arrow.down.circle"
        case .diagnosticsHub: return "stethoscope"
        case .advancedLuCI: return "terminal"
        }
    }

    var orderedDestinations: [SidebarDestination] {
        switch self {
        case .overview:
            return [.overview]
        case .clientsHub:
            return [.clients, .flowStatistics]
        case .internetHub:
            return [.internetAccess, .multiWAN]
        case .wirelessHub:
            return [.wireless, .easyMesh]
        case .networkMode:
            return [.networkMode]
        case .ethernetPorts:
            return [.ethernetPorts]
        case .lanHub:
            return [.vlan, .staticIPReservation, .igmp]
        case .ipv6:
            return [.ipv6]
        case .dnsHub:
            return [.dns, .adGuardHome]
        case .trafficAccelerationHub:
            return [.natAcceleration, .qos, .sqm]
        case .firewallPortsHub:
            return [.firewall, .openPorts, .natAndUPnP, .acl]
        case .accessProtectionHub:
            return [.parentalControl, .contentProtection]
        case .vpnClientHub:
            return [.vpnDashboard, .wireGuardClient, .openVPNClient]
        case .vpnServerHub:
            return [.wireGuardServer, .openVPNServer]
        case .tor:
            return [.tor]
        case .remoteAccessHub:
            return [.tailscale, .zeroTier, .dynamicDNS, .goodCloud]
        case .networkStorage:
            return [.networkStorage]
        case .plugins:
            return [.plugins]
        case .sdk4Plugin(let entry):
            return [.sdk4Plugin(entry)]
        case .systemSecurityHub:
            return [.managementControl, .adminPassword, .securityScan]
        case .hardwareHub:
            return [.switchButton]
        case .timeScheduleHub:
            return [.timezone, .timedTask]
        case .firmwareMaintenanceHub:
            return [.upgrade, .reset]
        case .diagnosticsHub:
            return [.networkQuality, .logView]
        case .advancedLuCI:
            return [.advancedLuCI]
        }
    }
}
