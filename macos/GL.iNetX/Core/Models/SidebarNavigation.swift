import Foundation

enum SidebarCategory: String, CaseIterable, Identifiable, Hashable, Sendable {
    case internet
    case wireless
    case clients
    case vpn
    case applications
    case network
    case system

    var id: String { rawValue }

    var title: String {
        switch self {
        case .internet:
            return String(localized: "互联网")
        case .wireless:
            return String(localized: "无线")
        case .clients:
            return String(localized: "客户端")
        case .vpn:
            return "VPN"
        case .applications:
            return String(localized: "应用程序")
        case .network:
            return String(localized: "网络")
        case .system:
            return String(localized: "系统")
        }
    }

    var systemImage: String {
        switch self {
        case .internet:
            return "globe"
        case .wireless:
            return "wifi"
        case .clients:
            return "laptopcomputer.and.iphone"
        case .vpn:
            return "lock.shield"
        case .applications:
            return "square.grid.2x2"
        case .network:
            return "network"
        case .system:
            return "gearshape"
        }
    }
}

enum SidebarDestination: Hashable, Identifiable, Sendable {
    // 互联网 (3)
    case internetAccess
    case multiWAN
    case networkMode

    // 无线 (2)
    case wireless
    case easyMesh

    // 客户端 (4)
    case clients
    case flowStatistics
    case parentalControl
    case contentProtection

    // VPN (5)
    case vpnDashboard
    case vpnClient
    case wireGuardServer
    case openVPNServer
    case tor

    // 应用程序 (7 static + dynamic SDK4 plugins)
    case adGuardHome
    case tailscale
    case zeroTier
    case networkStorage
    case dynamicDNS
    case goodCloud
    case plugins
    case sdk4Plugin(UIMenuEntry)

    // 网络 (15)
    case vlan
    case dns
    case ethernetPorts
    case firewall
    case openPorts
    case acl
    case upnp
    case ipv6
    case igmp
    case natAcceleration
    case natAdvanced
    case qos
    case sqm
    case networkQuality
    case managementControl

    // 系统 (11)
    case overview
    case upgrade
    case adminPassword
    case timezone
    case timedTask
    case switchButton
    case logView
    case securityScan
    case reset
    case advancedLuCI
    case connectionSettings

    static let staticDestinations: [SidebarDestination] = [
        // 互联网
        .internetAccess,
        .multiWAN,
        .networkMode,
        // 无线
        .wireless,
        .easyMesh,
        // 客户端
        .clients,
        .flowStatistics,
        .parentalControl,
        .contentProtection,
        // VPN
        .vpnDashboard,
        .vpnClient,
        .wireGuardServer,
        .openVPNServer,
        .tor,
        // 应用程序
        .adGuardHome,
        .tailscale,
        .zeroTier,
        .networkStorage,
        .dynamicDNS,
        .goodCloud,
        .plugins,
        // 网络
        .vlan,
        .dns,
        .ethernetPorts,
        .firewall,
        .openPorts,
        .acl,
        .upnp,
        .ipv6,
        .igmp,
        .natAcceleration,
        .natAdvanced,
        .qos,
        .sqm,
        .networkQuality,
        .managementControl,
        // 系统
        .overview,
        .upgrade,
        .adminPassword,
        .timezone,
        .timedTask,
        .switchButton,
        .logView,
        .securityScan,
        .reset,
        .advancedLuCI,
        .connectionSettings
    ]

    static let knownBuiltInViews: Set<String> = {
        var views = Set(staticDestinations.map(\.webViewKey))
        views.formUnion([
            "account", "lan", "local-access", "nas", "easymesh", "tailscale", "zerotier",
            "edgerouter",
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

    var category: SidebarCategory {
        switch self {
        case .internetAccess, .multiWAN, .networkMode:
            return .internet
        case .wireless, .easyMesh:
            return .wireless
        case .clients, .flowStatistics, .parentalControl, .contentProtection:
            return .clients
        case .vpnDashboard, .vpnClient, .wireGuardServer, .openVPNServer, .tor:
            return .vpn
        case .adGuardHome, .tailscale, .zeroTier, .networkStorage, .dynamicDNS, .goodCloud, .plugins, .sdk4Plugin:
            return .applications
        case .vlan, .dns, .ethernetPorts, .firewall, .openPorts, .acl, .upnp, .ipv6, .igmp,
             .natAcceleration, .natAdvanced, .qos, .sqm, .networkQuality, .managementControl:
            return .network
        case .overview, .upgrade, .adminPassword, .timezone, .timedTask, .switchButton,
             .logView, .securityScan, .reset, .advancedLuCI, .connectionSettings:
            return .system
        }
    }

    var webViewKey: String {
        switch self {
        case .internetAccess: return "internet"
        case .multiWAN: return "multiwan"
        case .networkMode: return "bridge"
        case .wireless: return "wireless"
        case .easyMesh: return "mesh"
        case .clients: return "clients"
        case .flowStatistics: return "flowstatistics"
        case .parentalControl: return "parental-control"
        case .contentProtection: return "contentprotection"
        case .vpnDashboard: return "vpndashboard"
        case .vpnClient: return "vpn-client"
        case .wireGuardServer: return "wgserver"
        case .openVPNServer: return "ovpnserver"
        case .tor: return "torview"
        case .adGuardHome: return "adguardhome"
        case .tailscale: return "tailscaleview"
        case .zeroTier: return "zerotierview"
        case .networkStorage: return "nasview"
        case .dynamicDNS: return "dynamicdns"
        case .goodCloud: return "cloud"
        case .plugins: return "plugins"
        case .sdk4Plugin(let entry): return entry.view
        case .vlan: return "vlan"
        case .dns: return "dnsview"
        case .ethernetPorts: return "ethernet-port"
        case .firewall: return "firewallview"
        case .openPorts: return "open-ports"
        case .acl: return "acl-view"
        case .upnp: return "upnp"
        case .ipv6: return "ipv6"
        case .igmp: return "igmp"
        case .natAcceleration: return "netnat"
        case .natAdvanced: return "netadvanced"
        case .qos: return "qos"
        case .sqm: return "sqm"
        case .networkQuality: return "network-quality"
        case .managementControl: return "management-control"
        case .overview: return "overview"
        case .upgrade: return "upgrade"
        case .adminPassword: return "admin-password"
        case .timezone: return "timezone"
        case .timedTask: return "timedtask"
        case .switchButton: return "btnsettings"
        case .logView: return "logview"
        case .securityScan: return "secure-scan"
        case .reset: return "reset"
        case .advancedLuCI: return "advanced"
        case .connectionSettings: return "connection-settings"
        }
    }

    var title: String {
        switch self {
        case .internetAccess: return String(localized: "互联网接入")
        case .multiWAN: return String(localized: "多线负载")
        case .networkMode: return String(localized: "网络模式")
        case .wireless: return String(localized: "无线设置")
        case .easyMesh: return "EasyMesh"
        case .clients: return String(localized: "客户端管理")
        case .flowStatistics: return String(localized: "数据统计")
        case .parentalControl: return String(localized: "家长控制")
        case .contentProtection: return String(localized: "内容过滤")
        case .vpnDashboard: return String(localized: "VPN 仪表盘")
        case .vpnClient: return String(localized: "VPN 客户端")
        case .wireGuardServer: return String(localized: "WireGuard 服务器")
        case .openVPNServer: return String(localized: "OpenVPN 服务器")
        case .tor: return "Tor"
        case .adGuardHome: return "AdGuard Home"
        case .tailscale: return "Tailscale"
        case .zeroTier: return "ZeroTier"
        case .networkStorage: return String(localized: "网络存储")
        case .dynamicDNS: return String(localized: "动态 DNS")
        case .goodCloud: return "GoodCloud"
        case .plugins: return String(localized: "软件包")
        case .sdk4Plugin(let entry): return entry.displayTitle
        case .vlan: return String(localized: "局域网 / VLAN")
        case .dns: return "DNS"
        case .ethernetPorts: return String(localized: "网络端口")
        case .firewall: return String(localized: "防火墙与端口转发")
        case .openPorts: return String(localized: "路由器开放端口")
        case .acl: return String(localized: "访问控制 (ACL)")
        case .upnp: return "UPnP"
        case .ipv6: return "IPv6"
        case .igmp: return "IGMP Snooping"
        case .natAcceleration: return String(localized: "网络加速")
        case .natAdvanced: return String(localized: "NAT 穿透")
        case .qos: return "QoS"
        case .sqm: return "SQM"
        case .networkQuality: return String(localized: "网络质量")
        case .managementControl: return String(localized: "管理员访问")
        case .overview: return String(localized: "系统概览")
        case .upgrade: return String(localized: "固件升级")
        case .adminPassword: return String(localized: "管理员密码")
        case .timezone: return String(localized: "时区")
        case .timedTask: return String(localized: "定时任务")
        case .switchButton: return String(localized: "硬件与外设")
        case .logView: return String(localized: "系统日志")
        case .securityScan: return String(localized: "安全扫描")
        case .reset: return String(localized: "重启与重置")
        case .advancedLuCI: return String(localized: "高级设置 (LuCI)")
        case .connectionSettings: return String(localized: "连接设置")
        }
    }

    var systemImage: String {
        switch self {
        case .internetAccess: return "globe"
        case .multiWAN: return "arrow.triangle.branch"
        case .networkMode: return "point.3.connected.trianglepath.dotted"
        case .wireless: return "wifi"
        case .easyMesh: return "circle.hexagongrid.fill"
        case .clients: return "laptopcomputer.and.iphone"
        case .flowStatistics: return "chart.bar.xaxis"
        case .parentalControl: return "figure.2.and.child.holdinghands"
        case .contentProtection: return "hand.raised.fill"
        case .vpnDashboard: return "shield.lefthalf.filled"
        case .vpnClient: return "network.badge.shield.half.filled"
        case .wireGuardServer: return "lock.laptopcomputer"
        case .openVPNServer: return "lock.rectangle.stack"
        case .tor: return "eye.slash"
        case .adGuardHome: return "checkmark.shield"
        case .tailscale: return "link.circle"
        case .zeroTier: return "circle.grid.cross"
        case .networkStorage: return "externaldrive.connected.to.line.below"
        case .dynamicDNS: return "globe.badge.chevron.backward"
        case .goodCloud: return "cloud"
        case .plugins: return "puzzlepiece.extension"
        case .sdk4Plugin: return "puzzlepiece"
        case .vlan: return "square.split.2x2"
        case .dns: return "magnifyingglass.circle"
        case .ethernetPorts: return "cable.connector"
        case .firewall: return "flame"
        case .openPorts: return "door.left.hand.open"
        case .acl: return "checklist.checked"
        case .upnp: return "arrow.left.arrow.right.circle"
        case .ipv6: return "6.circle"
        case .igmp: return "dot.radiowaves.left.and.right"
        case .natAcceleration: return "bolt.horizontal"
        case .natAdvanced: return "slider.horizontal.3"
        case .qos: return "speedometer"
        case .sqm: return "waveform.path.ecg"
        case .networkQuality: return "antenna.radiowaves.left.and.right"
        case .managementControl: return "key.viewfinder"
        case .overview: return "cpu"
        case .upgrade: return "arrow.down.circle"
        case .adminPassword: return "key"
        case .timezone: return "clock"
        case .timedTask: return "calendar.badge.clock"
        case .switchButton: return "switch.2"
        case .logView: return "doc.text.magnifyingglass"
        case .securityScan: return "shield.checkered"
        case .reset: return "arrow.counterclockwise.circle"
        case .advancedLuCI: return "terminal"
        case .connectionSettings: return "link"
        }
    }

    static func staticDestinations(for category: SidebarCategory) -> [SidebarDestination] {
        staticDestinations.filter { $0.category == category }
    }

    var shortTabTitle: String {
        switch self {
        case .firewall: return String(localized: "端口转发与 DMZ")
        case .openPorts: return String(localized: "开放端口")
        case .wireGuardServer: return "WireGuard"
        case .openVPNServer: return "OpenVPN"
        case .switchButton: return String(localized: "硬件与外设")
        case .igmp: return String(localized: "IGMP 组播")
        case .acl: return String(localized: "ACL 访问控制")
        default: return title
        }
    }

    var searchKeywords: [String] {
        switch self {
        case .networkMode:
            return [
                String(localized: "旁路由"),
                "Drop-in Gateway",
                "edgerouter",
                String(localized: "桥接"),
                "AP",
                "WDS",
                String(localized: "无线扩展"),
                String(localized: "工作模式")
            ]
        default:
            return []
        }
    }

    var sidebarHub: SidebarHub {
        switch self {
        case .overview:
            return .overview
        case .clients, .flowStatistics:
            return .clientsHub
        case .internetAccess, .multiWAN:
            return .internetHub
        case .wireless, .easyMesh:
            return .wirelessHub
        case .networkMode, .ethernetPorts:
            return .modeAndPortsHub
        case .vlan, .igmp:
            return .vlan
        case .dns, .ipv6:
            return .dnsAndIPv6Hub
        case .natAcceleration, .qos, .sqm, .networkQuality:
            return .trafficAccelerationHub
        case .firewall, .openPorts, .natAdvanced, .upnp, .acl:
            return .firewallPortsHub
        case .parentalControl, .contentProtection, .adGuardHome:
            return .accessProtectionHub
        case .securityScan, .managementControl, .adminPassword:
            return .systemSecurityHub
        case .vpnDashboard:
            return .vpnDashboard
        case .vpnClient, .tor:
            return .vpnClient
        case .wireGuardServer, .openVPNServer:
            return .vpnServerHub
        case .tailscale, .zeroTier, .dynamicDNS, .goodCloud:
            return .remoteAccessHub
        case .networkStorage:
            return .networkStorage
        case .plugins:
            return .plugins
        case .sdk4Plugin(let entry):
            return .sdk4Plugin(entry)
        case .timezone, .timedTask, .switchButton:
            return .generalSettingsHub
        case .upgrade, .reset:
            return .firmwareMaintenanceHub
        case .logView:
            return .logView
        case .advancedLuCI:
            return .advancedLuCI
        case .connectionSettings:
            return .connectionSettings
        }
    }
}

enum SidebarHubGroup: String, CaseIterable, Identifiable, Hashable, Sendable {
    case connectivity
    case networkTraffic
    case securityControl
    case vpnRemote
    case extensions
    case system

    static let defaultExpanded: Set<SidebarHubGroup> = Set(allCases)
    static let compactExpanded: Set<SidebarHubGroup> = [.connectivity, .networkTraffic, .securityControl]

    var id: String { rawValue }

    var title: String {
        switch self {
        case .connectivity: return String(localized: "联网与无线")
        case .networkTraffic: return String(localized: "局域网与流量")
        case .securityControl: return String(localized: "安全与管控")
        case .vpnRemote: return String(localized: "VPN 与远程访问")
        case .extensions: return String(localized: "扩展")
        case .system: return String(localized: "系统")
        }
    }

    var systemImage: String {
        switch self {
        case .connectivity: return "wifi.router"
        case .networkTraffic: return "network"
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

    // 1. 联网与无线 (3)
    case internetHub
    case wirelessHub
    case modeAndPortsHub

    // 2. 局域网与流量 (3)
    case vlan
    case dnsAndIPv6Hub
    case trafficAccelerationHub

    // 3. 安全与管控 (3)
    case firewallPortsHub
    case accessProtectionHub
    case systemSecurityHub

    // 4. VPN 与远程访问 (4)
    case vpnDashboard
    case vpnClient
    case vpnServerHub
    case remoteAccessHub

    // 5. 扩展 (2 static + dynamic SDK4 plugins)
    case networkStorage
    case plugins
    case sdk4Plugin(UIMenuEntry)

    // 6. 系统 (5)
    case generalSettingsHub
    case firmwareMaintenanceHub
    case logView
    case advancedLuCI
    case connectionSettings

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
        .overview,
        .clientsHub,
        .internetHub,
        .wirelessHub,
        .modeAndPortsHub,
        .vlan,
        .dnsAndIPv6Hub,
        .trafficAccelerationHub,
        .firewallPortsHub,
        .accessProtectionHub,
        .systemSecurityHub,
        .vpnDashboard,
        .vpnClient,
        .vpnServerHub,
        .remoteAccessHub,
        .networkStorage,
        .plugins,
        .generalSettingsHub,
        .firmwareMaintenanceHub,
        .logView,
        .advancedLuCI,
        .connectionSettings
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
        case .modeAndPortsHub: return "hub.modeAndPorts"
        case .vlan: return "hub.vlan"
        case .dnsAndIPv6Hub: return "hub.dnsAndIPv6"
        case .trafficAccelerationHub: return "hub.trafficAcceleration"
        case .firewallPortsHub: return "hub.firewallPorts"
        case .accessProtectionHub: return "hub.accessProtection"
        case .systemSecurityHub: return "hub.systemSecurity"
        case .vpnDashboard: return "hub.vpnDashboard"
        case .vpnClient: return "hub.vpnClient"
        case .vpnServerHub: return "hub.vpnServer"
        case .remoteAccessHub: return "hub.remoteAccess"
        case .networkStorage: return "hub.networkStorage"
        case .plugins: return "hub.plugins"
        case .sdk4Plugin(let entry): return "hub.sdk4Plugin:\(entry.view)"
        case .generalSettingsHub: return "hub.generalSettings"
        case .firmwareMaintenanceHub: return "hub.firmwareMaintenance"
        case .logView: return "hub.logView"
        case .advancedLuCI: return "hub.advancedLuCI"
        case .connectionSettings: return "hub.connectionSettings"
        }
    }

    var group: SidebarHubGroup? {
        switch self {
        case .overview, .clientsHub:
            return nil
        case .internetHub, .wirelessHub, .modeAndPortsHub:
            return .connectivity
        case .vlan, .dnsAndIPv6Hub, .trafficAccelerationHub:
            return .networkTraffic
        case .firewallPortsHub, .accessProtectionHub, .systemSecurityHub:
            return .securityControl
        case .vpnDashboard, .vpnClient, .vpnServerHub, .remoteAccessHub:
            return .vpnRemote
        case .networkStorage, .plugins, .sdk4Plugin:
            return .extensions
        case .generalSettingsHub, .firmwareMaintenanceHub, .logView, .advancedLuCI, .connectionSettings:
            return .system
        }
    }

    var title: String {
        switch self {
        case .overview: return String(localized: "系统概览")
        case .clientsHub: return String(localized: "客户端与统计")
        case .internetHub: return String(localized: "互联网")
        case .wirelessHub: return String(localized: "无线网络")
        case .modeAndPortsHub: return String(localized: "模式与端口")
        case .vlan: return String(localized: "局域网 / VLAN")
        case .dnsAndIPv6Hub: return String(localized: "DNS 与 IPv6")
        case .trafficAccelerationHub: return String(localized: "流量与加速")
        case .firewallPortsHub: return String(localized: "防火墙与端口")
        case .accessProtectionHub: return String(localized: "上网管控")
        case .systemSecurityHub: return String(localized: "系统安全")
        case .vpnDashboard: return String(localized: "VPN 仪表盘")
        case .vpnClient: return String(localized: "VPN 客户端")
        case .vpnServerHub: return String(localized: "VPN 服务器")
        case .remoteAccessHub: return String(localized: "远程与组网")
        case .networkStorage: return String(localized: "网络存储")
        case .plugins: return String(localized: "软件包")
        case .sdk4Plugin(let entry): return entry.displayTitle
        case .generalSettingsHub: return String(localized: "常规设置")
        case .firmwareMaintenanceHub: return String(localized: "固件与维护")
        case .logView: return String(localized: "系统日志")
        case .advancedLuCI: return String(localized: "高级设置 (LuCI)")
        case .connectionSettings: return String(localized: "连接设置")
        }
    }

    var systemImage: String {
        switch self {
        case .overview: return "cpu"
        case .clientsHub: return "laptopcomputer.and.iphone"
        case .internetHub: return "globe"
        case .wirelessHub: return "wifi"
        case .modeAndPortsHub: return "point.3.connected.trianglepath.dotted"
        case .vlan: return "square.split.2x2"
        case .dnsAndIPv6Hub: return "magnifyingglass.circle"
        case .trafficAccelerationHub: return "speedometer"
        case .firewallPortsHub: return "flame"
        case .accessProtectionHub: return "hand.raised.fill"
        case .systemSecurityHub: return "shield.checkered"
        case .vpnDashboard: return "shield.lefthalf.filled"
        case .vpnClient: return "network.badge.shield.half.filled"
        case .vpnServerHub: return "lock.laptopcomputer"
        case .remoteAccessHub: return "link.circle"
        case .networkStorage: return "externaldrive.connected.to.line.below"
        case .plugins: return "puzzlepiece.extension"
        case .sdk4Plugin: return "puzzlepiece"
        case .generalSettingsHub: return "clock"
        case .firmwareMaintenanceHub: return "arrow.down.circle"
        case .logView: return "doc.text.magnifyingglass"
        case .advancedLuCI: return "terminal"
        case .connectionSettings: return "link"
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
        case .modeAndPortsHub:
            return [.networkMode, .ethernetPorts]
        case .vlan:
            return [.vlan, .igmp]
        case .dnsAndIPv6Hub:
            return [.dns, .ipv6]
        case .trafficAccelerationHub:
            return [.natAcceleration, .qos, .sqm, .networkQuality]
        case .firewallPortsHub:
            return [.firewall, .openPorts, .natAdvanced, .upnp, .acl]
        case .accessProtectionHub:
            return [.parentalControl, .contentProtection, .adGuardHome]
        case .systemSecurityHub:
            return [.managementControl, .adminPassword, .securityScan]
        case .vpnDashboard:
            return [.vpnDashboard]
        case .vpnClient:
            return [.vpnClient, .tor]
        case .vpnServerHub:
            return [.wireGuardServer, .openVPNServer]
        case .remoteAccessHub:
            return [.tailscale, .zeroTier, .dynamicDNS, .goodCloud]
        case .networkStorage:
            return [.networkStorage]
        case .plugins:
            return [.plugins]
        case .sdk4Plugin(let entry):
            return [.sdk4Plugin(entry)]
        case .generalSettingsHub:
            return [.timezone, .timedTask, .switchButton]
        case .firmwareMaintenanceHub:
            return [.upgrade, .reset]
        case .logView:
            return [.logView]
        case .advancedLuCI:
            return [.advancedLuCI]
        case .connectionSettings:
            return [.connectionSettings]
        }
    }
}
