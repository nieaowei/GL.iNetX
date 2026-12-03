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
            return "互联网"
        case .wireless:
            return "无线"
        case .clients:
            return "客户端"
        case .vpn:
            return "VPN"
        case .applications:
            return "应用程序"
        case .network:
            return "网络"
        case .system:
            return "系统"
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
    case acl
    case upnp
    case ipv6
    case igmp
    case edgeRouter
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
        .acl,
        .upnp,
        .ipv6,
        .igmp,
        .edgeRouter,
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
        case .vlan, .dns, .ethernetPorts, .firewall, .acl, .upnp, .ipv6, .igmp, .edgeRouter,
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
        case .acl: return "acl-view"
        case .upnp: return "upnp"
        case .ipv6: return "ipv6"
        case .igmp: return "igmp"
        case .edgeRouter: return "edgerouter"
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
        case .internetAccess: return "互联网接入"
        case .multiWAN: return "多线负载"
        case .networkMode: return "网络模式"
        case .wireless: return "无线设置"
        case .easyMesh: return "EasyMesh"
        case .clients: return "客户端管理"
        case .flowStatistics: return "数据统计"
        case .parentalControl: return "家长控制"
        case .contentProtection: return "内容过滤"
        case .vpnDashboard: return "VPN 仪表盘"
        case .vpnClient: return "VPN 客户端"
        case .wireGuardServer: return "WireGuard 服务器"
        case .openVPNServer: return "OpenVPN 服务器"
        case .tor: return "Tor"
        case .adGuardHome: return "AdGuard Home"
        case .tailscale: return "Tailscale"
        case .zeroTier: return "ZeroTier"
        case .networkStorage: return "网络存储"
        case .dynamicDNS: return "动态 DNS"
        case .goodCloud: return "GoodCloud"
        case .plugins: return "软件包"
        case .sdk4Plugin(let entry): return entry.displayTitle
        case .vlan: return "局域网 / VLAN"
        case .dns: return "DNS"
        case .ethernetPorts: return "网络端口"
        case .firewall: return "防火墙与端口转发"
        case .acl: return "访问控制 (ACL)"
        case .upnp: return "UPnP"
        case .ipv6: return "IPv6"
        case .igmp: return "IGMP Snooping"
        case .edgeRouter: return "旁路由"
        case .natAcceleration: return "网络加速"
        case .natAdvanced: return "NAT 设置"
        case .qos: return "QoS"
        case .sqm: return "SQM"
        case .networkQuality: return "网络质量"
        case .managementControl: return "管理员访问"
        case .overview: return "系统概览"
        case .upgrade: return "固件升级"
        case .adminPassword: return "管理员密码"
        case .timezone: return "时区"
        case .timedTask: return "定时任务"
        case .switchButton: return "拨动开关设置"
        case .logView: return "系统日志"
        case .securityScan: return "安全扫描"
        case .reset: return "重启与重置"
        case .advancedLuCI: return "高级设置 (LuCI)"
        case .connectionSettings: return "连接设置"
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
        case .acl: return "checklist.checked"
        case .upnp: return "arrow.left.arrow.right.circle"
        case .ipv6: return "6.circle"
        case .igmp: return "dot.radiowaves.left.and.right"
        case .edgeRouter: return "rectangle.connected.to.line.below"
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
}
