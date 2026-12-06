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
        case .overview: return String(localized: "系统概览")
        case .clients: return String(localized: "客户端管理")
        case .flowStatistics: return String(localized: "应用流量统计")
        case .internetAccess: return String(localized: "互联网接入")
        case .multiWAN: return String(localized: "多线负载")
        case .wireless: return String(localized: "无线设置")
        case .easyMesh: return "EasyMesh"
        case .networkMode: return String(localized: "工作模式")
        case .ethernetPorts: return String(localized: "物理网口")
        case .vlan: return String(localized: "子网与 VLAN")
        case .staticIPReservation: return String(localized: "静态 IP 保留")
        case .igmp: return String(localized: "IGMP 组播")
        case .ipv6: return "IPv6"
        case .dns: return String(localized: "DNS 设置")
        case .adGuardHome: return "AdGuard Home"
        case .natAcceleration: return String(localized: "网络加速")
        case .qos: return "QoS"
        case .sqm: return "SQM"
        case .acl: return String(localized: "ACL 访问控制")
        case .firewall: return String(localized: "端口转发与 DMZ")
        case .openPorts: return String(localized: "路由器开放端口")
        case .natAndUPnP: return String(localized: "NAT 与 UPnP")
        case .parentalControl: return String(localized: "家长控制")
        case .contentProtection: return String(localized: "内容过滤")
        case .vpnDashboard: return String(localized: "策略与连接")
        case .wireGuardClient: return String(localized: "WireGuard 客户端")
        case .openVPNClient: return String(localized: "OpenVPN 客户端")
        case .wireGuardServer: return String(localized: "WireGuard 服务器")
        case .openVPNServer: return String(localized: "OpenVPN 服务器")
        case .tor: return String(localized: "Tor 匿名网络")
        case .tailscale: return "Tailscale"
        case .zeroTier: return "ZeroTier"
        case .dynamicDNS: return String(localized: "动态 DNS")
        case .goodCloud: return "GoodCloud"
        case .networkStorage: return String(localized: "网络存储")
        case .plugins: return String(localized: "软件包")
        case .sdk4Plugin(let entry): return entry.displayTitle
        case .managementControl: return String(localized: "管理员访问")
        case .adminPassword: return String(localized: "管理员密码")
        case .securityScan: return String(localized: "安全扫描")
        case .switchButton: return String(localized: "硬件与外设")
        case .timezone: return String(localized: "时区设置")
        case .timedTask: return String(localized: "定时任务")
        case .upgrade: return String(localized: "固件升级")
        case .reset: return String(localized: "重启与重置")
        case .networkQuality: return String(localized: "网络质量")
        case .logView: return String(localized: "系统日志")
        case .advancedLuCI: return String(localized: "高级设置 (LuCI)")
        case .connectionSettings: return String(localized: "连接设置")
        }
    }

    var shortTabTitle: String {
        switch self {
        case .clients: return String(localized: "客户端")
        case .flowStatistics: return String(localized: "应用流量")
        case .staticIPReservation: return String(localized: "静态 IP")
        case .igmp: return "IGMP"
        case .firewall: return String(localized: "端口转发")
        case .openPorts: return String(localized: "开放端口")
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
            return [String(localized: "状态"), String(localized: "仪表盘"), "Dashboard", "CPU", String(localized: "内存")]
        case .clients:
            return [String(localized: "设备"), String(localized: "在线设备"), String(localized: "MAC 接入黑白名单"), String(localized: "黑名单"), String(localized: "白名单"), String(localized: "访问控制"), String(localized: "限速"), "MAC"]
        case .flowStatistics:
            return [String(localized: "数据统计"), "DPI", String(localized: "流量"), "Traffic"]
        case .internetAccess:
            return ["WAN", "PPPoE", "DHCP", String(localized: "拨号"), String(localized: "中继"), "Repeater", String(localized: "网络共享"), "Tethering", String(localized: "蜂窝"), "Modem", "4G", "5G"]
        case .multiWAN:
            return ["WAN", "Failover", "Load Balance", String(localized: "故障转移"), String(localized: "负载均衡"), String(localized: "双线")]
        case .wireless:
            return ["Wi-Fi", "WiFi", "SSID", "MLO", String(localized: "访客"), "Guest", "2.4G", "5G", String(localized: "信道"), "Channel"]
        case .easyMesh:
            return ["Mesh", String(localized: "组网"), String(localized: "主节点"), String(localized: "子节点")]
        case .networkMode:
            return [
                String(localized: "网络模式"),
                String(localized: "旁路由"),
                "Drop-in Gateway",
                "edgerouter",
                String(localized: "桥接"),
                "Bridge",
                "AP",
                "WDS",
                String(localized: "无线扩展"),
                "Extender"
            ]
        case .ethernetPorts:
            return [String(localized: "网络端口"), "WAN", "LAN", "MAC", "VLAN Trunk", "Ethernet"]
        case .vlan:
            return [String(localized: "局域网"), "LAN", "DHCP", "Subnet", "Guest", "IoT", "802.1Q"]
        case .staticIPReservation:
            return ["DHCP", String(localized: "固定 IP"), String(localized: "静态绑定"), String(localized: "静态分配"), "Static Lease"]
        case .igmp:
            return ["IPTV", "IGMP Snooping", String(localized: "组播"), "Multicast"]
        case .ipv6:
            return ["NAT6", "Passthrough", "SLAAC", "DHCPv6"]
        case .dns:
            return ["DoT", "DoH", "Hosts", "DNS", String(localized: "加密 DNS"), String(localized: "自定义域名")]
        case .adGuardHome:
            return [String(localized: "广告拦截"), String(localized: "去广告"), String(localized: "广告过滤"), "AdGuard", "DNS"]
        case .natAcceleration:
            return ["NetNat", "NAT Offload", String(localized: "硬件加速"), String(localized: "流量卸载")]
        case .qos:
            return [String(localized: "限速"), String(localized: "带宽"), String(localized: "流量控制"), String(localized: "优先级"), "DPI QoS"]
        case .sqm:
            return [String(localized: "限速"), String(localized: "带宽"), String(localized: "流量控制"), "Bufferbloat", String(localized: "缓冲膨胀"), "CAKE", "FQ_CODEL"]
        case .acl:
            return ["ACL", String(localized: "访问控制"), String(localized: "防火墙"), String(localized: "规则")]
        case .firewall:
            return [String(localized: "防火墙"), String(localized: "端口转发"), String(localized: "端口映射"), "DMZ", "Port Forwarding"]
        case .openPorts:
            return [String(localized: "防火墙"), String(localized: "端口"), "Open Ports"]
        case .natAndUPnP:
            return ["UPnP", String(localized: "NAT 穿透"), "Full Cone NAT", "SIP ALG", "netadvanced", "upnp", String(localized: "自动端口映射")]
        case .parentalControl:
            return [String(localized: "儿童"), String(localized: "时间限制"), String(localized: "断网"), "DPI"]
        case .contentProtection:
            return [String(localized: "网站过滤"), String(localized: "拦截"), String(localized: "安全防护"), "DPI"]
        case .vpnDashboard:
            return [String(localized: "VPN 仪表盘"), String(localized: "策略路由"), "Kill Switch", "VPN", String(localized: "分流")]
        case .wireGuardClient:
            return ["VPN", "WireGuard", "WG", "AmneziaWG", "vpn-client"]
        case .openVPNClient:
            return ["VPN", "OpenVPN", "OVPN", "ovpn", "vpn-client"]
        case .wireGuardServer:
            return ["VPN", "WireGuard", "WG", String(localized: "服务器")]
        case .openVPNServer:
            return ["VPN", "OpenVPN", "OVPN", String(localized: "服务器")]
        case .tor:
            return ["Tor", String(localized: "洋葱路由"), String(localized: "匿名")]
        case .tailscale:
            return [String(localized: "异地组网"), String(localized: "内网穿透"), "Exit Node", "Mesh VPN"]
        case .zeroTier:
            return [String(localized: "异地组网"), String(localized: "内网穿透"), "SD-WAN", "Mesh VPN"]
        case .dynamicDNS:
            return ["DDNS", String(localized: "域名"), String(localized: "公网"), String(localized: "远程访问")]
        case .goodCloud:
            return [String(localized: "云管理"), String(localized: "远程管理"), "Cloud"]
        case .networkStorage:
            return ["NAS", "SMB", "Samba", "WebDAV", "DLNA", String(localized: "文件共享"), "USB"]
        case .plugins:
            return [String(localized: "插件"), "opkg", String(localized: "软件源"), String(localized: "安装"), "Packages"]
        case .managementControl:
            return ["SSH", "HTTPS", "HTTP", String(localized: "端口"), String(localized: "远程管理"), String(localized: "后台访问"), "LuCI"]
        case .adminPassword:
            return ["root", "Password", String(localized: "密码"), String(localized: "登录密码")]
        case .securityScan:
            return [String(localized: "体检"), String(localized: "安全检测"), String(localized: "漏洞"), String(localized: "风险")]
        case .switchButton:
            return [String(localized: "拨动开关"), String(localized: "散热风扇"), "LED", "USB", "USB 3.0"]
        case .timezone:
            return ["NTP", String(localized: "时间"), String(localized: "时钟"), "UTC", "Time Zone"]
        case .timedTask:
            return ["Cron", String(localized: "计划任务"), String(localized: "定时重启"), String(localized: "定时开关"), "LED", "Wi-Fi"]
        case .upgrade:
            return ["OTA", String(localized: "刷机"), String(localized: "更新"), String(localized: "版本"), "DPI"]
        case .reset:
            return [String(localized: "重启"), String(localized: "恢复出厂设置"), "Reboot", "Factory Reset"]
        case .networkQuality:
            return [String(localized: "测速"), "Bufferbloat", String(localized: "缓冲膨胀"), "Ping", "Speedtest", String(localized: "延迟")]
        case .logView:
            return ["Log", "Syslog", "Kernel", String(localized: "崩溃日志"), String(localized: "内核日志"), String(localized: "导出")]
        case .advancedLuCI:
            return ["OpenWrt", "LuCI", String(localized: "高级"), "WebUI"]
        case .connectionSettings:
            return ["Keychain", "HTTPS", String(localized: "路由器地址"), String(localized: "登录凭据"), "Host", "TLS"]
        case .sdk4Plugin:
            return [String(localized: "插件"), "SDK4"]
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
        case .connectivity: return String(localized: "接入与无线")
        case .localNetwork: return String(localized: "本地网络与流量")
        case .securityControl: return String(localized: "防火墙与管控")
        case .vpnRemote: return String(localized: "VPN 与远程访问")
        case .extensions: return String(localized: "扩展服务")
        case .system: return String(localized: "系统与运维")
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
        case .overview: return String(localized: "系统概览")
        case .clientsHub: return String(localized: "客户端与统计")
        case .internetHub: return String(localized: "互联网")
        case .wirelessHub: return String(localized: "无线网络")
        case .networkMode: return String(localized: "工作模式")
        case .ethernetPorts: return String(localized: "物理网口")
        case .lanHub: return String(localized: "局域网与子网")
        case .ipv6: return "IPv6"
        case .dnsHub: return String(localized: "DNS 与广告过滤")
        case .trafficAccelerationHub: return String(localized: "流量与加速")
        case .firewallPortsHub: return String(localized: "防火墙与端口")
        case .accessProtectionHub: return String(localized: "上网管控")
        case .vpnClientHub: return String(localized: "VPN 客户端")
        case .vpnServerHub: return String(localized: "VPN 服务器")
        case .tor: return String(localized: "Tor 匿名网络")
        case .remoteAccessHub: return String(localized: "异地组网与远程")
        case .networkStorage: return String(localized: "网络存储")
        case .plugins: return String(localized: "软件包")
        case .sdk4Plugin(let entry): return entry.displayTitle
        case .systemSecurityHub: return String(localized: "安全与访问")
        case .hardwareHub: return String(localized: "硬件与外设")
        case .timeScheduleHub: return String(localized: "时间与定时")
        case .firmwareMaintenanceHub: return String(localized: "固件与维护")
        case .diagnosticsHub: return String(localized: "诊断与日志")
        case .advancedLuCI: return String(localized: "高级设置 (LuCI)")
        }
    }

    /// Capability-aware display title so composite hubs never advertise hidden tabs.
    func displayTitle(visibleTabs: [SidebarDestination]) -> String {
        switch self {
        case .dnsHub:
            return visibleTabs.contains(.adGuardHome) ? title : "DNS"
        case .lanHub:
            return visibleTabs.contains(.vlan) ? title : String(localized: "局域网与组播")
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
