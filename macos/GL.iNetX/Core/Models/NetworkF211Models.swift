import Foundation

// MARK: - Shared F2.11 Helpers

/// Encodes integer Mbps when set, or empty string `""` when unset/disabled (matching live router `dpi.get_qos` / `sqm.get_config`).
enum NetworkBandwidthSettingValue: Codable, Equatable, Hashable, Sendable {
    case integer(Int)
    case empty

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let intVal = try? container.decode(Int.self) {
            self = .integer(intVal)
            return
        }
        if let strVal = try? container.decode(String.self) {
            let trimmed = strVal.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                self = .empty
                return
            }
            if let intVal = Int(trimmed) {
                self = .integer(intVal)
                return
            }
        }
        self = .empty
    }

    init(fromString raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            self = .empty
        } else if let intVal = Int(trimmed) {
            self = .integer(intVal)
        } else {
            self = .empty
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .integer(let val):
            try container.encode(val)
        case .empty:
            try container.encode("")
        }
    }

    var intValue: Int? {
        if case .integer(let val) = self { return val }
        return nil
    }

    var stringValue: String {
        if case .integer(let val) = self { return String(val) }
        return ""
    }
}

// MARK: - F2.11.1 UPnP (`upnp.*`)

struct NetworkUPnPConfig: Decodable, Equatable, Sendable {
    let enabled: Bool
    let policyMode: String
    let rules: [String]

    enum CodingKeys: String, CodingKey {
        case enabled
        case policyMode = "policy_mode"
        case rules
    }

    init(enabled: Bool = false, policyMode: String = "all", rules: [String] = []) {
        self.enabled = enabled
        self.policyMode = policyMode
        self.rules = rules
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enabled = c.decodeNetworkFlexibleBoolValue(forKey: .enabled, default: false)
        policyMode = c.decodeNetworkLossyString(forKey: .policyMode, default: "all")
        if let arr = try? c.decodeIfPresent([NetworkFlexibleString].self, forKey: .rules) {
            rules = arr.map(\.value)
        } else {
            rules = []
        }
    }
}

struct NetworkUPnPSetConfigParams: Encodable, Equatable, Sendable {
    let enabled: Bool
    let policyMode: String
    let rules: [String]

    enum CodingKeys: String, CodingKey {
        case enabled
        case policyMode = "policy_mode"
        case rules
    }

    init(enabled: Bool, policyMode: String = "all", rules: [String] = []) {
        self.enabled = enabled
        self.policyMode = policyMode
        self.rules = rules
    }
}

struct NetworkUPnPMappingItem: Decodable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { "\(protocolName.uppercased())-\(externalPort)-\(internalIP)-\(internalPort)" }

    let description: String?
    let protocolName: String
    let externalPort: Int
    let internalIP: String
    let internalPort: Int
    let lease: Int?

    enum CodingKeys: String, CodingKey {
        case description
        case protocolName = "protocol"
        case externalPort = "external_port"
        case internalIP = "internal_ip"
        case internalPort = "internal_port"
        case lease
    }

    init(
        description: String? = nil,
        protocolName: String,
        externalPort: Int,
        internalIP: String,
        internalPort: Int,
        lease: Int? = nil
    ) {
        self.description = description
        self.protocolName = protocolName
        self.externalPort = externalPort
        self.internalIP = internalIP
        self.internalPort = internalPort
        self.lease = lease
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        description = c.decodeNetworkLossyOptionalString(forKey: .description)
        protocolName = c.decodeNetworkLossyString(forKey: .protocolName, default: "TCP")
        externalPort = c.decodeNetworkLossyInt(forKey: .externalPort, default: 0)
        internalIP = c.decodeNetworkLossyString(forKey: .internalIP)
        internalPort = c.decodeNetworkLossyInt(forKey: .internalPort, default: 0)
        lease = c.decodeNetworkLossyOptionalInt(forKey: .lease)
    }

    var displayDescription: String {
        let trimmed = description?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? "未知应用" : trimmed
    }

    var internalTargetDisplay: String {
        "\(internalIP):\(internalPort)"
    }

    var formattedLease: String {
        guard let lease else { return "-" }
        if lease <= 0 { return "0s" }
        let days = lease / 86_400
        let hours = (lease % 86_400) / 3_600
        let minutes = (lease % 3_600) / 60
        let seconds = lease % 60
        var parts: [String] = []
        if days > 0 { parts.append("\(days)d") }
        if hours > 0 { parts.append("\(hours)h") }
        if minutes > 0 { parts.append("\(minutes)m") }
        if parts.isEmpty || (days == 0 && seconds > 0) {
            parts.append("\(seconds)s")
        }
        return parts.joined(separator: " ")
    }
}

struct NetworkUPnPMappingListResponse: Decodable, Equatable, Sendable {
    let mappings: [NetworkUPnPMappingItem]

    enum CodingKeys: String, CodingKey {
        case mappings
    }

    init(mappings: [NetworkUPnPMappingItem] = []) {
        self.mappings = mappings
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        mappings = (try? c.decodeIfPresent([NetworkUPnPMappingItem].self, forKey: .mappings)) ?? []
    }
}

struct NetworkUPnPDeleteMappingParams: Encodable, Equatable, Sendable {
    let protocolName: String
    let externalPort: Int

    enum CodingKeys: String, CodingKey {
        case protocolName = "protocol"
        case externalPort = "external_port"
    }
}

// MARK: - F2.11.2 IPv6 (`ipv6.*`)

enum NetworkIPv6LANMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case native = "native"
    case relay = "relay"
    case nat6 = "nat6"
    case staticMode = "static"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .native: return "原生 (Native)"
        case .relay: return "中继透传 (Passthrough)"
        case .nat6: return "NAT6"
        case .staticMode: return "静态 IPv6 (Static)"
        }
    }

    var description: String {
        switch self {
        case .native: return "直接通过上级路由器分发前缀 (PD) 为局域网设备分配 IPv6 地址。"
        case .relay: return "将 WAN 侧 IPv6 邻居发现/DHCPv6 透传至 LAN（强制使用自动 DNS）。"
        case .nat6: return "对内网设备使用私有 IPv6 前缀并通过 NAT6 转发至外网。"
        case .staticMode: return "手动指定局域网 IPv6 前缀与网关地址（前缀范围 /48 ~ /64）。"
        }
    }
}

struct NetworkIPv6Config: Decodable, Equatable, Sendable {
    static let defaultStaticLANIP = "fd05:0e25:8607::1/64"

    let enable: Bool
    let lanMode: String
    let lanDNSMode: Bool
    let lanIP: String?
    let lanDNS1: String?
    let lanDNS2: String?

    enum CodingKeys: String, CodingKey {
        case enable
        case lanMode = "lan_mode"
        case lanDNSMode = "lan_dns_mode"
        case lanIP = "lan_ip"
        case lanDNS1 = "lan_dns1"
        case lanDNS2 = "lan_dns2"
    }

    init(
        enable: Bool = false,
        lanMode: String = "native",
        lanDNSMode: Bool = true,
        lanIP: String? = nil,
        lanDNS1: String? = nil,
        lanDNS2: String? = nil
    ) {
        self.enable = enable
        self.lanMode = lanMode
        self.lanDNSMode = lanDNSMode
        self.lanIP = lanIP
        self.lanDNS1 = lanDNS1
        self.lanDNS2 = lanDNS2
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enable = c.decodeNetworkFlexibleBoolValue(forKey: .enable, default: false)
        lanMode = c.decodeNetworkLossyString(forKey: .lanMode, default: "native")
        lanDNSMode = c.decodeNetworkFlexibleBoolValue(forKey: .lanDNSMode, default: true)
        lanIP = c.decodeNetworkLossyOptionalString(forKey: .lanIP)
        lanDNS1 = c.decodeNetworkLossyOptionalString(forKey: .lanDNS1)
        lanDNS2 = c.decodeNetworkLossyOptionalString(forKey: .lanDNS2)
    }

    var resolvedLANMode: NetworkIPv6LANMode {
        NetworkIPv6LANMode(rawValue: lanMode) ?? .native
    }

    var effectiveLANIP: String {
        let trimmed = lanIP?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? Self.defaultStaticLANIP : trimmed
    }
}

struct NetworkIPv6SetParams: Encodable, Equatable, Sendable {
    let enable: Bool
    let lanMode: NetworkIPv6LANMode
    let lanDNSMode: Bool
    let lanIP: String?
    let lanDNS1: String?
    let lanDNS2: String?

    enum CodingKeys: String, CodingKey {
        case enable
        case lanMode = "lan_mode"
        case lanDNSMode = "lan_dns_mode"
        case lanIP = "lan_ip"
        case lanDNS1 = "lan_dns1"
        case lanDNS2 = "lan_dns2"
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(enable, forKey: .enable)
        guard enable else { return }

        try c.encode(lanMode.rawValue, forKey: .lanMode)
        if lanMode == .relay {
            // Relay / Passthrough forces auto DNS (`lan_dns_mode = true`) and hides manual DNS/static IP.
            try c.encode(true, forKey: .lanDNSMode)
            return
        }

        try c.encode(lanDNSMode, forKey: .lanDNSMode)
        if lanMode == .staticMode, let lanIP {
            try c.encode(lanIP.trimmingCharacters(in: .whitespacesAndNewlines), forKey: .lanIP)
        }
        if !lanDNSMode {
            let trimmed1 = lanDNS1?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let trimmed2 = lanDNS2?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            try c.encode(trimmed1, forKey: .lanDNS1)
            if !trimmed2.isEmpty {
                try c.encode(trimmed2, forKey: .lanDNS2)
            }
        }
    }
}

// MARK: - F2.11.3 IGMP Snooping (`igmp.*`)

struct NetworkIGMPConfig: Decodable, Equatable, Sendable {
    let enable: Bool
    let version: Int

    enum CodingKeys: String, CodingKey {
        case enable
        case version
    }

    init(enable: Bool = false, version: Int = 3) {
        self.enable = enable
        self.version = version
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enable = c.decodeNetworkFlexibleBoolValue(forKey: .enable, default: false)
        let rawVersion = c.decodeNetworkLossyInt(forKey: .version, default: 3)
        version = (1...3).contains(rawVersion) ? rawVersion : 3
    }
}

struct NetworkIGMPSetConfigParams: Encodable, Equatable, Sendable {
    let enable: Bool
    let version: Int
}

// MARK: - F2.11.4 EdgeRouter / Drop-in Gateway (`edgerouter.*`)

enum NetworkEdgeRouterDetectedState: Int, Sendable {
    case loading = -1
    case upstreamDHCPClosed = 0
    case upstreamPointsToEdgeRouter = 1
    case upstreamDHCPActive = 2
    case cableDisconnected = 3

    var title: String {
        switch self {
        case .loading: return "正在检测上级网络环境..."
        case .upstreamDHCPClosed: return "上级路由器 DHCP 已关闭"
        case .upstreamPointsToEdgeRouter: return "上级 DHCP 网关已指向本旁路由"
        case .upstreamDHCPActive: return "检测到上级路由器 DHCP 正在运行"
        case .cableDisconnected: return "WAN 网线未连接"
        }
    }
}

struct NetworkEdgeRouterConfig: Decodable, Equatable, Sendable {
    let enable: Bool
    let ignore: Bool
    let ip: String?
    let netmask: String?
    let gateway: String?
    let dns: [String]

    enum CodingKeys: String, CodingKey {
        case enable
        case ignore
        case ip
        case netmask
        case gateway
        case dns
    }

    init(
        enable: Bool = false,
        ignore: Bool = true,
        ip: String? = nil,
        netmask: String? = nil,
        gateway: String? = nil,
        dns: [String] = []
    ) {
        self.enable = enable
        self.ignore = ignore
        self.ip = ip
        self.netmask = netmask
        self.gateway = gateway
        self.dns = dns
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enable = c.decodeNetworkFlexibleBoolValue(forKey: .enable, default: false)
        ignore = c.decodeNetworkFlexibleBoolValue(forKey: .ignore, default: true)
        ip = c.decodeNetworkLossyOptionalString(forKey: .ip)
        netmask = c.decodeNetworkLossyOptionalString(forKey: .netmask)
        gateway = c.decodeNetworkLossyOptionalString(forKey: .gateway)
        dns = (try? c.decodeIfPresent([String].self, forKey: .dns)) ?? []
    }
}

struct NetworkEdgeRouterSetConfigParams: Encodable, Equatable, Sendable {
    let enable: Bool
    let ip: String?
    let netmask: String?
    let gateway: String?
    let ignore: Bool?
    let dns: [String]?

    enum CodingKeys: String, CodingKey {
        case enable
        case ip
        case netmask
        case gateway
        case ignore
        case dns
    }

    static func disabled() -> NetworkEdgeRouterSetConfigParams {
        NetworkEdgeRouterSetConfigParams(enable: false, ip: nil, netmask: nil, gateway: nil, ignore: nil, dns: nil)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(enable, forKey: .enable)
        guard enable else { return }

        try c.encode(ip ?? "", forKey: .ip)
        try c.encode(netmask ?? "", forKey: .netmask)
        try c.encode(gateway ?? "", forKey: .gateway)
        try c.encode(ignore ?? true, forKey: .ignore)
        try c.encode(dns ?? [], forKey: .dns)
    }
}

struct NetworkEdgeRouterStatus: Decodable, Equatable, Sendable {
    let detected: Int
    let valid: Bool
    let ip: String?
    let netmask: String?
    let gateway: String?
    let dns: [String]

    enum CodingKeys: String, CodingKey {
        case detected
        case valid
        case ip
        case netmask
        case gateway
        case dns
    }

    init(
        detected: Int = -1,
        valid: Bool = true,
        ip: String? = nil,
        netmask: String? = nil,
        gateway: String? = nil,
        dns: [String] = []
    ) {
        self.detected = detected
        self.valid = valid
        self.ip = ip
        self.netmask = netmask
        self.gateway = gateway
        self.dns = dns
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let det = c.decodeNetworkLossyInt(forKey: .detected, default: -1)
        detected = det
        if det == 2 {
            valid = c.decodeNetworkFlexibleBoolValue(forKey: .valid, default: false)
        } else {
            valid = true
        }
        ip = c.decodeNetworkLossyOptionalString(forKey: .ip)
        netmask = c.decodeNetworkLossyOptionalString(forKey: .netmask)
        gateway = c.decodeNetworkLossyOptionalString(forKey: .gateway)
        dns = (try? c.decodeIfPresent([String].self, forKey: .dns)) ?? []
    }

    var detectedState: NetworkEdgeRouterDetectedState {
        NetworkEdgeRouterDetectedState(rawValue: detected) ?? .loading
    }
}

// MARK: - F2.11.5 NAT Acceleration (`network.get_netnat_config` / `set_netnat_config`)

enum NetworkNetNATType: Int, Codable, CaseIterable, Identifiable, Sendable {
    case auto = 0
    case hardware = 1
    case software = 2

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .auto: return "自动 (Auto)"
        case .hardware: return "硬件 NAT (Hardware NAT)"
        case .software: return "软件 NAT (Software NAT)"
        }
    }
}

struct NetworkNetNATConfig: Decodable, Equatable, Sendable {
    let enable: Bool
    let actype: Int
    let wifiReload: Bool
    let list: [Int]
    let conflictFeatures: [String]
    let qosEnabled: Bool
    let dpiEnabled: Bool

    enum CodingKeys: String, CodingKey {
        case enable
        case actype
        case wifiReload = "wifi_reload"
        case list
        case conflictFeatures = "conflict_features"
        case qosEnabled = "qos_enabled"
        case dpiEnabled = "dpi_enabled"
    }

    init(
        enable: Bool = false,
        actype: Int = 1,
        wifiReload: Bool = false,
        list: [Int] = [1],
        conflictFeatures: [String] = [],
        qosEnabled: Bool = false,
        dpiEnabled: Bool = false
    ) {
        self.enable = enable
        self.actype = actype
        self.wifiReload = wifiReload
        self.list = list
        self.conflictFeatures = conflictFeatures
        self.qosEnabled = qosEnabled
        self.dpiEnabled = dpiEnabled
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enable = c.decodeNetworkFlexibleBoolValue(forKey: .enable, default: false)
        actype = c.decodeNetworkLossyInt(forKey: .actype, default: 0)
        wifiReload = c.decodeNetworkFlexibleBoolValue(forKey: .wifiReload, default: false)
        if let rawList = try? c.decodeIfPresent([NetworkFlexibleInt].self, forKey: .list) {
            list = rawList.map(\.value)
        } else {
            list = []
        }
        conflictFeatures = (try? c.decodeIfPresent([String].self, forKey: .conflictFeatures)) ?? []
        qosEnabled = c.decodeNetworkFlexibleBoolValue(forKey: .qosEnabled, default: false)
        dpiEnabled = c.decodeNetworkFlexibleBoolValue(forKey: .dpiEnabled, default: false)
    }

    var availableTypes: [NetworkNetNATType] {
        let mapped = list.compactMap { NetworkNetNATType(rawValue: $0) }
        return mapped.isEmpty ? [NetworkNetNATType(rawValue: actype) ?? .hardware] : mapped
    }

    func hasAstroWarpConflict(systemStatus: NetworkSystemStatusResponse?) -> Bool {
        let isMPTunActive = (systemStatus?.serviceStatus(named: "mptun") == 1)
            || (systemStatus?.isAstroWarpRunning ?? false)
        return conflictFeatures.contains("mptun") && isMPTunActive
    }

    /// Mirrors `all_enabled` mutual exclusion rule in `gl-sdk4-ui-netnat.common.js.gz`:
    /// `qos_enabled || parentalControl || contentProtection || flowStatistics || prio_enabled || sqm_enabled`.
    func activeConflictDescriptions(systemStatus: NetworkSystemStatusResponse?) -> [String] {
        var reasons: [String] = []
        if qosEnabled || (systemStatus?.speedLimitEnabled ?? false) {
            reasons.append("客户端限速")
        }
        if systemStatus?.isParentalControlRunning == true {
            reasons.append("家长控制")
        }
        if systemStatus?.system?.contentProtectionEnabled == true {
            reasons.append("内容过滤")
        }
        if systemStatus?.system?.flowStatisticsEnabled == true {
            reasons.append("流量统计")
        }
        if systemStatus?.qosEnable == true {
            reasons.append("QoS 优先级")
        }
        if systemStatus?.sqmEnabled == true {
            reasons.append("SQM 队列管理")
        }
        return reasons
    }

    func hasAnyConflictingFeatureEnabled(systemStatus: NetworkSystemStatusResponse?) -> Bool {
        !activeConflictDescriptions(systemStatus: systemStatus).isEmpty
    }
}

struct NetworkSetNetNATConfigParams: Encodable, Equatable, Sendable {
    let enable: Bool
    let actype: Int
    let wifiReload: Bool

    enum CodingKeys: String, CodingKey {
        case enable
        case actype
        case wifiReload = "wifi_reload"
    }
}

// MARK: - F2.11.6 NAT & SIP ALG (`network.get_advance_config` / `set_advance_config`)

struct NetworkAdvanceConfig: Decodable, Equatable, Sendable {
    let natEnable: Int
    let sipEnable: Int

    enum CodingKeys: String, CodingKey {
        case natEnable = "nat_enable"
        case sipEnable = "sip_enable"
    }

    init(natEnable: Int = 0, sipEnable: Int = 0) {
        self.natEnable = natEnable
        self.sipEnable = sipEnable
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if let boolNat = c.decodeNetworkFlexibleBoolIfPresent(forKey: .natEnable) {
            natEnable = boolNat ? 1 : 0
        } else {
            natEnable = c.decodeNetworkLossyInt(forKey: .natEnable, default: 0)
        }
        if let boolSip = c.decodeNetworkFlexibleBoolIfPresent(forKey: .sipEnable) {
            sipEnable = boolSip ? 1 : 0
        } else {
            sipEnable = c.decodeNetworkLossyInt(forKey: .sipEnable, default: 0)
        }
    }

    var isFullConeNATEnabled: Bool { natEnable == 1 }
    var isSIPALGEnabled: Bool { sipEnable == 1 }
}

struct NetworkSetAdvanceConfigParams: Encodable, Equatable, Sendable {
    let natEnable: Int
    let sipEnable: Int

    enum CodingKeys: String, CodingKey {
        case natEnable = "nat_enable"
        case sipEnable = "sip_enable"
    }
}

// MARK: - F2.11.7 QoS & Speedtest (`dpi.*`, `speedtest.*`)

enum NetworkQoSActiveMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case device = "device"
    case app = "app"
    case advanced = "advanced"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .device: return "设备优先级 (Device)"
        case .app: return "应用优先级 (Application)"
        case .advanced: return "高级规则 (Advanced)"
        }
    }
}

enum NetworkQoSAppPresetMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case meeting = "1"
    case gaming = "2"
    case web = "3"
    case video = "4"
    case custom = "5"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .meeting: return "视频会议优先"
        case .gaming: return "游戏娱乐优先"
        case .web: return "网页浏览优先"
        case .video: return "流媒体视频优先"
        case .custom: return "自定义优先级"
        }
    }

    var subtitle: String {
        switch self {
        case .meeting: return "优先保障在线会议与远程办公流量"
        case .gaming: return "优先保障在线游戏低延迟数据包"
        case .web: return "优先保障网页访问与日常浏览响应"
        case .video: return "优先保障高清流媒体与影音播放"
        case .custom: return "手动将 10 个应用分类分配至高/中/低优先级"
        }
    }
}

enum NetworkQoSAppCategory: String, CaseIterable, Identifiable, Sendable {
    case dangerousWebsite = "dangerous_website"
    case education = "education"
    case meeting = "meeting"
    case work = "work"
    case webpage = "webpage"
    case game = "game"
    case socialEntertainment = "social_entertainment"
    case shopping = "shopping"
    case advertisement = "advertisement"
    case other = "other"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dangerousWebsite: return "高风险网站"
        case .education: return "在线教育"
        case .meeting: return "视频会议"
        case .work: return "办公协作"
        case .webpage: return "网页浏览"
        case .game: return "游戏娱乐"
        case .socialEntertainment: return "社交与影音"
        case .shopping: return "网上购物"
        case .advertisement: return "广告追踪"
        case .other: return "其他应用"
        }
    }
}

enum NetworkQoSPriorityBucket: String, CaseIterable, Identifiable, Sendable {
    case high
    case middle
    case low

    var id: String { rawValue }

    var title: String {
        switch self {
        case .high: return "高优先级"
        case .middle: return "中优先级"
        case .low: return "低优先级"
        }
    }
}

struct NetworkQoSAppPriority: Codable, Equatable, Sendable {
    var mode: String
    var high: [String]
    var middle: [String]
    var low: [String]

    enum CodingKeys: String, CodingKey {
        case mode
        case high
        case middle
        case low
    }

    init(
        mode: String = "1",
        high: [String] = [],
        middle: [String] = [],
        low: [String] = []
    ) {
        self.mode = mode
        self.high = high
        self.middle = middle
        self.low = low
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        mode = c.decodeNetworkLossyString(forKey: .mode, default: "1")
        high = (try? c.decodeIfPresent([String].self, forKey: .high)) ?? []
        middle = (try? c.decodeIfPresent([String].self, forKey: .middle)) ?? []
        low = (try? c.decodeIfPresent([String].self, forKey: .low)) ?? []
    }

    var resolvedPresetMode: NetworkQoSAppPresetMode {
        NetworkQoSAppPresetMode(rawValue: mode) ?? .meeting
    }

    func bucket(for category: NetworkQoSAppCategory) -> NetworkQoSPriorityBucket {
        if high.contains(category.rawValue) { return .high }
        if low.contains(category.rawValue) { return .low }
        return .middle
    }

    mutating func setBucket(_ bucket: NetworkQoSPriorityBucket, for category: NetworkQoSAppCategory) {
        let key = category.rawValue
        high.removeAll { $0 == key }
        middle.removeAll { $0 == key }
        low.removeAll { $0 == key }
        switch bucket {
        case .high: high.append(key)
        case .middle: middle.append(key)
        case .low: low.append(key)
        }
    }
}

struct NetworkQoSAdvancedRule: Codable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { "\(ruleName)|\(proto)|\(srcIP)|\(destPort)" }

    var ruleName: String
    var proto: String
    var srcIP: String
    var destPort: String

    enum CodingKeys: String, CodingKey {
        case ruleName = "rule_name"
        case proto
        case srcIP = "src_ip"
        case destPort = "dest_port"
    }

    init(
        ruleName: String,
        proto: String = "tcp udp",
        srcIP: String = "0.0.0.0/0",
        destPort: String = ""
    ) {
        self.ruleName = ruleName
        self.proto = proto
        self.srcIP = srcIP
        self.destPort = destPort
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ruleName = c.decodeNetworkLossyString(forKey: .ruleName)
        proto = c.decodeNetworkLossyString(forKey: .proto, default: "tcp udp")
        srcIP = c.decodeNetworkLossyString(forKey: .srcIP, default: "0.0.0.0/0")
        destPort = c.decodeNetworkLossyString(forKey: .destPort)
    }

    var displaySourceIP: String {
        srcIP == "0.0.0.0/0" || srcIP.isEmpty ? "Any (0.0.0.0/0)" : srcIP
    }

    var displayDestPort: String {
        destPort.isEmpty ? "Any" : destPort
    }
}

struct NetworkQoSConfig: Decodable, Equatable, Sendable {
    let enable: Bool
    let upload: String
    let download: String
    let activeMode: String
    let macs: [String]
    let appPriority: NetworkQoSAppPriority
    let advancedRules: [NetworkQoSAdvancedRule]

    enum CodingKeys: String, CodingKey {
        case enable
        case upload
        case download
        case activeMode = "active_mode"
        case macs
        case appPriority = "app_priority"
        case advancedRules = "advanced_rules"
    }

    init(
        enable: Bool = false,
        upload: String = "",
        download: String = "",
        activeMode: String = "device",
        macs: [String] = [],
        appPriority: NetworkQoSAppPriority = NetworkQoSAppPriority(),
        advancedRules: [NetworkQoSAdvancedRule] = []
    ) {
        self.enable = enable
        self.upload = upload
        self.download = download
        self.activeMode = activeMode
        self.macs = macs
        self.appPriority = appPriority
        self.advancedRules = advancedRules
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enable = c.decodeNetworkFlexibleBoolValue(forKey: .enable, default: false)
        upload = c.decodeNetworkLossyString(forKey: .upload)
        download = c.decodeNetworkLossyString(forKey: .download)
        activeMode = c.decodeNetworkLossyString(forKey: .activeMode, default: "device")
        macs = (try? c.decodeIfPresent([String].self, forKey: .macs)) ?? []
        appPriority = (try? c.decodeIfPresent(NetworkQoSAppPriority.self, forKey: .appPriority)) ?? NetworkQoSAppPriority()
        advancedRules = (try? c.decodeIfPresent([NetworkQoSAdvancedRule].self, forKey: .advancedRules)) ?? []
    }

    var resolvedActiveMode: NetworkQoSActiveMode {
        NetworkQoSActiveMode(rawValue: activeMode) ?? .device
    }
}

struct NetworkSetQoSParams: Encodable, Equatable, Sendable {
    let enable: Bool
    let upload: NetworkBandwidthSettingValue
    let download: NetworkBandwidthSettingValue
    let activeMode: String
    let macs: [String]
    let appPriority: NetworkQoSAppPriority
    let advancedRules: [NetworkQoSAdvancedRule]

    enum CodingKeys: String, CodingKey {
        case enable
        case upload
        case download
        case activeMode = "active_mode"
        case macs
        case appPriority = "app_priority"
        case advancedRules = "advanced_rules"
    }
}

struct NetworkSpeedtestStartParams: Encodable, Equatable, Sendable {
    let mode: String

    init(mode: String = "all") {
        self.mode = mode
    }
}

struct NetworkSpeedtestDirection: Decodable, Equatable, Sendable {
    let average: Double?

    enum CodingKeys: String, CodingKey {
        case average
    }

    init(average: Double? = nil) {
        self.average = average
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if let d = try? c.decodeIfPresent(Double.self, forKey: .average) {
            average = d
        } else if let s = try? c.decodeIfPresent(String.self, forKey: .average), let d = Double(s) {
            average = d
        } else {
            average = nil
        }
    }
}

struct NetworkSpeedtestStatusResponse: Decodable, Equatable, Sendable {
    let state: String
    let progress: Int
    let upload: NetworkSpeedtestDirection?
    let download: NetworkSpeedtestDirection?

    enum CodingKeys: String, CodingKey {
        case state
        case progress
        case upload
        case download
    }

    init(
        state: String = "not_found",
        progress: Int = 0,
        upload: NetworkSpeedtestDirection? = nil,
        download: NetworkSpeedtestDirection? = nil
    ) {
        self.state = state
        self.progress = progress
        self.upload = upload
        self.download = download
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        state = c.decodeNetworkLossyString(forKey: .state, default: "not_found")
        progress = c.decodeNetworkLossyInt(forKey: .progress, default: 0)
        upload = try? c.decodeIfPresent(EmptyArrayOrObject<NetworkSpeedtestDirection>.self, forKey: .upload)?.value
        download = try? c.decodeIfPresent(EmptyArrayOrObject<NetworkSpeedtestDirection>.self, forKey: .download)?.value
    }
}

// MARK: - F2.11.8 SQM (`sqm.*`)

enum NetworkSQMQdisc: String, Codable, CaseIterable, Identifiable, Sendable {
    case cake = "cake"
    case fqCodel = "fq_codel"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cake: return "CAKE (推荐)"
        case .fqCodel: return "FQ_CoDel"
        }
    }

    var description: String {
        switch self {
        case .cake: return "支持流隔离、ACK 过滤与动态速率自适应 (Autorate)，适合大多数家庭宽带。"
        case .fqCodel: return "经典轻量级公平队列算法，适合固定带宽链路并降低 CPU 开销。"
        }
    }
}

struct NetworkSQMConfig: Decodable, Equatable, Sendable {
    let enable: Bool
    let qdisc: String
    let autorate: Bool
    let reflectors: String
    let upload: String
    let download: String
    let pingInterval: Double
    let noPingers: Int
    let activeThr: Int
    let dlDelayThr: Int
    let ulDelayThr: Int

    enum CodingKeys: String, CodingKey {
        case enable
        case qdisc
        case autorate
        case reflectors
        case upload
        case download
        case pingInterval = "ping_interval"
        case noPingers = "no_pingers"
        case activeThr = "active_thr"
        case dlDelayThr = "dl_delay_thr"
        case ulDelayThr = "ul_delay_thr"
    }

    init(
        enable: Bool = false,
        qdisc: String = "cake",
        autorate: Bool = false,
        reflectors: String = "223.5.5.5,223.6.6.6,119.29.29.29,180.76.76.76",
        upload: String = "",
        download: String = "",
        pingInterval: Double = 0.3,
        noPingers: Int = 4,
        activeThr: Int = 2000,
        dlDelayThr: Int = 30,
        ulDelayThr: Int = 30
    ) {
        self.enable = enable
        self.qdisc = qdisc
        self.autorate = autorate
        self.reflectors = reflectors
        self.upload = upload
        self.download = download
        self.pingInterval = pingInterval
        self.noPingers = noPingers
        self.activeThr = activeThr
        self.dlDelayThr = dlDelayThr
        self.ulDelayThr = ulDelayThr
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enable = c.decodeNetworkFlexibleBoolValue(forKey: .enable, default: false)
        qdisc = c.decodeNetworkLossyString(forKey: .qdisc, default: "cake")
        autorate = c.decodeNetworkFlexibleBoolValue(forKey: .autorate, default: false)
        reflectors = c.decodeNetworkLossyString(forKey: .reflectors)
        upload = c.decodeNetworkLossyString(forKey: .upload)
        download = c.decodeNetworkLossyString(forKey: .download)
        if let d = try? c.decodeIfPresent(Double.self, forKey: .pingInterval), d.isFinite {
            pingInterval = d
        } else if let s = try? c.decodeIfPresent(String.self, forKey: .pingInterval), let d = Double(s), d.isFinite {
            pingInterval = d
        } else {
            pingInterval = 0.3
        }
        noPingers = c.decodeNetworkLossyInt(forKey: .noPingers, default: 4)
        activeThr = c.decodeNetworkLossyInt(forKey: .activeThr, default: 2000)
        dlDelayThr = c.decodeNetworkLossyInt(forKey: .dlDelayThr, default: 30)
        ulDelayThr = c.decodeNetworkLossyInt(forKey: .ulDelayThr, default: 30)
    }

    var resolvedQdisc: NetworkSQMQdisc {
        NetworkSQMQdisc(rawValue: qdisc) ?? .cake
    }
}

struct NetworkSQMSetConfigParams: Encodable, Equatable, Sendable {
    let enable: Bool
    let qdisc: String
    let autorate: Bool
    let reflectors: String
    let upload: NetworkBandwidthSettingValue
    let download: NetworkBandwidthSettingValue
    let pingInterval: Double
    let noPingers: Int
    let activeThr: Int
    let dlDelayThr: Int
    let ulDelayThr: Int

    enum CodingKeys: String, CodingKey {
        case enable
        case qdisc
        case autorate
        case reflectors
        case upload
        case download
        case pingInterval = "ping_interval"
        case noPingers = "no_pingers"
        case activeThr = "active_thr"
        case dlDelayThr = "dl_delay_thr"
        case ulDelayThr = "ul_delay_thr"
    }
}

// MARK: - F2.11.9 Network Quality (`network-quality.*`, `network_quality.status`)

struct NetworkQualityPresetTarget: Codable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { "\(value)-\(name)" }

    let name: String
    let value: String
}

struct NetworkQualityConfig: Decodable, Equatable, Sendable {
    let enabled: Bool
    let ethernetPingAddress: String
    let dnsProbeDomain: String
    let presetTargets: [NetworkQualityPresetTarget]

    enum CodingKeys: String, CodingKey {
        case enabled
        case ethernetPingAddress = "ethernet_ping_address"
        case dnsProbeDomain = "dns_probe_domain"
        case presetTargets = "preset_targets"
    }

    init(
        enabled: Bool = false,
        ethernetPingAddress: String = "",
        dnsProbeDomain: String = "",
        presetTargets: [NetworkQualityPresetTarget] = []
    ) {
        self.enabled = enabled
        self.ethernetPingAddress = ethernetPingAddress
        self.dnsProbeDomain = dnsProbeDomain
        self.presetTargets = presetTargets
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enabled = c.decodeNetworkFlexibleBoolValue(forKey: .enabled, default: false)
        ethernetPingAddress = c.decodeNetworkLossyString(forKey: .ethernetPingAddress)
        dnsProbeDomain = c.decodeNetworkLossyString(forKey: .dnsProbeDomain)
        presetTargets = (try? c.decodeIfPresent([NetworkQualityPresetTarget].self, forKey: .presetTargets)) ?? []
    }
}

struct NetworkQualitySetConfigParams: Encodable, Equatable, Sendable {
    let enabled: Bool
    let ethernetPingAddress: String
    let dnsProbeDomain: String
    let presetTargets: [NetworkQualityPresetTarget]

    enum CodingKeys: String, CodingKey {
        case enabled
        case ethernetPingAddress = "ethernet_ping_address"
        case dnsProbeDomain = "dns_probe_domain"
        case presetTargets = "preset_targets"
    }
}

struct NetworkQualitySetSpeedtestParams: Encodable, Equatable, Sendable {
    let enable: Bool
}

struct NetworkQualityResponsiveness: Codable, Equatable, Sendable {
    let score: Double?
    let wanGatewayLatency: Double?
    let internetLatency: Double?
    let dnsLookupLatency: Double?
    let typicalLatency: Double?
    let worstLatency: Double?
    let jitterLatency: Double?

    enum CodingKeys: String, CodingKey {
        case score
        case wanGatewayLatency = "wan_gateway_latency"
        case internetLatency = "internet_latency"
        case dnsLookupLatency = "dns_lookup_latency"
        case typicalLatency = "typical_latency"
        case worstLatency = "worst_latency"
        case jitterLatency = "jitter_latency"
    }
}

struct NetworkQualityReliability: Codable, Equatable, Sendable {
    let score: Double?
    let statusLabel: String?
    let packetLossPercent: Double?
    let status: [Int]?
    let packetLoss: [Int]?

    enum CodingKeys: String, CodingKey {
        case score
        case statusLabel = "status_label"
        case packetLossPercent = "packet_loss_percent"
        case status
        case packetLoss = "packet_loss"
    }

    var localizedStatusLabel: String {
        guard let raw = statusLabel?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return "--"
        }
        switch raw.lowercased() {
        case "responsive":
            return "响应迅速 (Responsive)"
        case "stable":
            return "稳定 (Stable)"
        case "variable":
            return "波动 (Variable)"
        case "unstable":
            return "不稳定 (Unstable)"
        case "failing":
            return "异常 (Failing)"
        default:
            return raw
        }
    }
}

struct NetworkQualityRate: Codable, Equatable, Sendable {
    let uploadList: [Double]?
    let downloadList: [Double]?
    let uploadCurrent: Double?
    let downloadCurrent: Double?
    let totalCurrent: Double?

    enum CodingKeys: String, CodingKey {
        case uploadList = "upload_list"
        case downloadList = "download_list"
        case uploadCurrent = "upload_current"
        case downloadCurrent = "download_current"
        case totalCurrent = "total_current"
    }

    init(
        uploadList: [Double]? = nil,
        downloadList: [Double]? = nil,
        uploadCurrent: Double? = nil,
        downloadCurrent: Double? = nil,
        totalCurrent: Double? = nil
    ) {
        self.uploadList = uploadList
        self.downloadList = downloadList
        self.uploadCurrent = uploadCurrent
        self.downloadCurrent = downloadCurrent
        self.totalCurrent = totalCurrent
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let decodedUploadList = Self.decodeDoubleArrayIfPresent(in: c, forKey: .uploadList)
        let decodedDownloadList = Self.decodeDoubleArrayIfPresent(in: c, forKey: .downloadList)

        let uploadCurrentArray = Self.decodeDoubleArrayIfPresent(in: c, forKey: .uploadCurrent)
        let downloadCurrentArray = Self.decodeDoubleArrayIfPresent(in: c, forKey: .downloadCurrent)

        self.uploadList = decodedUploadList ?? uploadCurrentArray
        self.downloadList = decodedDownloadList ?? downloadCurrentArray
        self.uploadCurrent = Self.decodeFlexibleDoubleIfPresent(in: c, forKey: .uploadCurrent) ?? uploadCurrentArray?.last
        self.downloadCurrent = Self.decodeFlexibleDoubleIfPresent(in: c, forKey: .downloadCurrent) ?? downloadCurrentArray?.last
        self.totalCurrent = Self.decodeFlexibleDoubleIfPresent(in: c, forKey: .totalCurrent)
    }

    var effectiveDownloadCurrent: Double? {
        downloadCurrent ?? downloadList?.last
    }

    var effectiveUploadCurrent: Double? {
        uploadCurrent ?? uploadList?.last
    }

    var effectiveTotalCurrent: Double? {
        if let totalCurrent {
            return totalCurrent
        }
        if effectiveDownloadCurrent != nil || effectiveUploadCurrent != nil {
            return (effectiveDownloadCurrent ?? 0) + (effectiveUploadCurrent ?? 0)
        }
        return nil
    }

    private static func decodeFlexibleDoubleIfPresent(
        in container: KeyedDecodingContainer<CodingKeys>,
        forKey key: CodingKeys
    ) -> Double? {
        if let val = try? container.decodeIfPresent(Double.self, forKey: key) {
            return val
        }
        if let str = try? container.decodeIfPresent(String.self, forKey: key) {
            return Double(str.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        return nil
    }

    private static func decodeDoubleArrayIfPresent(
        in container: KeyedDecodingContainer<CodingKeys>,
        forKey key: CodingKeys
    ) -> [Double]? {
        if let arr = try? container.decodeIfPresent([Double].self, forKey: key) {
            return arr
        }
        return nil
    }
}

struct NetworkQualitySpeedtestMetrics: Codable, Equatable, Sendable {
    let state: String?
    let download: Double?
    let upload: Double?
    let downloadList: [Double]?
    let uploadList: [Double]?
    let ping: Double?
    let bufferbloat: String?

    enum CodingKeys: String, CodingKey {
        case state
        case download
        case upload
        case downloadList = "download_list"
        case uploadList = "upload_list"
        case ping
        case bufferbloat
    }

    init(
        state: String? = nil,
        download: Double? = nil,
        upload: Double? = nil,
        downloadList: [Double]? = nil,
        uploadList: [Double]? = nil,
        ping: Double? = nil,
        bufferbloat: String? = nil
    ) {
        self.state = state
        self.download = download
        self.upload = upload
        self.downloadList = downloadList
        self.uploadList = uploadList
        self.ping = ping
        self.bufferbloat = bufferbloat
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        state = try c.decodeIfPresent(String.self, forKey: .state)
        download = Self.decodeFlexibleDoubleIfPresent(in: c, forKey: .download)
        upload = Self.decodeFlexibleDoubleIfPresent(in: c, forKey: .upload)
        downloadList = try? c.decodeIfPresent([Double].self, forKey: .downloadList)
        uploadList = try? c.decodeIfPresent([Double].self, forKey: .uploadList)
        ping = Self.decodeFlexibleDoubleIfPresent(in: c, forKey: .ping)
        if let str = try? c.decodeIfPresent(String.self, forKey: .bufferbloat) {
            bufferbloat = str
        } else if let intVal = try? c.decodeIfPresent(Int.self, forKey: .bufferbloat) {
            bufferbloat = String(intVal)
        } else if let dblVal = try? c.decodeIfPresent(Double.self, forKey: .bufferbloat) {
            bufferbloat = dblVal.rounded() == dblVal ? String(Int(dblVal)) : String(dblVal)
        } else {
            bufferbloat = nil
        }
    }

    var displayBufferbloat: String? {
        guard let raw = bufferbloat?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return nil
        }
        return raw
    }

    var localizedStateLabel: String {
        switch (state ?? "idle").trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "running":
            return "测速中"
        case "success":
            return "已完成"
        case "failed":
            return "测速失败"
        case "idle", "":
            return "空闲"
        default:
            return state ?? "空闲"
        }
    }

    private static func decodeFlexibleDoubleIfPresent(
        in container: KeyedDecodingContainer<CodingKeys>,
        forKey key: CodingKeys
    ) -> Double? {
        if let val = try? container.decodeIfPresent(Double.self, forKey: key) {
            return val
        }
        if let str = try? container.decodeIfPresent(String.self, forKey: key) {
            return Double(str.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        return nil
    }
}

/// Models WebSocket topic `network_quality.status` payload.
struct NetworkQualityStatusPayload: Codable, Equatable, Sendable {
    let score: Double?
    let responsiveness: NetworkQualityResponsiveness?
    let reliability: NetworkQualityReliability?
    let rate: NetworkQualityRate?
    let speedtest: NetworkQualitySpeedtestMetrics?

    var scoreGradeLabel: String {
        guard let score else { return "等待测量" }
        if score >= 90 { return "极佳 (Rock Solid)" }
        if score >= 80 { return "健康 (Healthy)" }
        if score >= 65 { return "波动 (Fluctuating)" }
        if score >= 45 { return "降级 (Degraded)" }
        return "严重异常 (Critical)"
    }

    /// Decodes either a direct `NetworkQualityStatusPayload` JSON or a WebSocket envelope `{"name":"network_quality.status","data":{...}}`.
    static func decodeFromWebSocketData(_ data: Data) throws -> NetworkQualityStatusPayload {
        if let json = (try? JSONSerialization.jsonObject(with: data, options: [])) as? [String: Any],
           let name = json["name"] as? String {
            guard name == "network_quality.status" else {
                throw DecodingError.dataCorrupted(
                    DecodingError.Context(
                        codingPath: [],
                        debugDescription: "Unexpected WebSocket topic name for network_quality.status"
                    )
                )
            }
            guard let inner = json["data"], !(inner is NSNull), JSONSerialization.isValidJSONObject(inner) else {
                throw DecodingError.valueNotFound(
                    NetworkQualityStatusPayload.self,
                    DecodingError.Context(
                        codingPath: [],
                        debugDescription: "Missing data object in network_quality.status envelope"
                    )
                )
            }
            let innerData = try JSONSerialization.data(withJSONObject: inner, options: [])
            return try JSONDecoder().decode(NetworkQualityStatusPayload.self, from: innerData)
        }
        return try JSONDecoder().decode(NetworkQualityStatusPayload.self, from: data)
    }
}

// MARK: - F2.11 Validation Helpers

enum NetworkF211Validation {
    static func validateIPv6(
        enable: Bool,
        lanMode: NetworkIPv6LANMode,
        lanDNSMode: Bool,
        lanIP: String,
        lanDNS1: String,
        lanDNS2: String
    ) -> String? {
        guard enable else { return nil }
        if lanMode == .staticMode {
            let trimmedIP = lanIP.trimmingCharacters(in: .whitespacesAndNewlines)
            guard NetworkValidation.isValidIPv6CIDR(trimmedIP) else {
                return "静态 LAN IPv6 必须为有效的 IPv6 CIDR 格式（例如 fd05:0e25:8607::1/64）。"
            }
            let parts = trimmedIP.split(separator: "/")
            guard parts.count == 2, let prefix = Int(parts[1]), (48...64).contains(prefix) else {
                return "静态 LAN IPv6 前缀长度必须在 /48 到 /64 之间。"
            }
        }
        if lanMode != .relay && !lanDNSMode {
            let trimmedDNS1 = lanDNS1.trimmingCharacters(in: .whitespacesAndNewlines)
            guard NetworkValidation.isValidIPv6(trimmedDNS1) else {
                return "手动 IPv6 DNS 1 为必填项且须为有效的 IPv6 地址。"
            }
            let trimmedDNS2 = lanDNS2.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmedDNS2.isEmpty && !NetworkValidation.isValidIPv6(trimmedDNS2) {
                return "手动 IPv6 DNS 2 必须为有效的 IPv6 地址。"
            }
        }
        return nil
    }

    static func validateEdgeRouter(
        enable: Bool,
        ip: String,
        netmask: String,
        gateway: String,
        dns1: String,
        dns2: String
    ) -> String? {
        guard enable else { return nil }
        let trimmedIP = ip.trimmingCharacters(in: .whitespacesAndNewlines)
        guard NetworkValidation.isValidIPv4(trimmedIP, disallowSpecial: true) else {
            return "请输入有效的旁路由静态 IPv4 地址。"
        }
        let trimmedMask = netmask.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let cidr = NetworkValidation.cidrPrefix(fromNetmask: trimmedMask), cidr <= 30 else {
            return "子网掩码无效或前缀长度大于 /30（需预留主机地址）。"
        }
        let trimmedGW = gateway.trimmingCharacters(in: .whitespacesAndNewlines)
        guard NetworkValidation.isValidIPv4(trimmedGW, disallowSpecial: true) else {
            return "请输入有效的上级网关 IPv4 地址。"
        }
        let trimmedDNS1 = dns1.trimmingCharacters(in: .whitespacesAndNewlines)
        guard NetworkValidation.isValidIPv4(trimmedDNS1, disallowSpecial: true) else {
            return "DNS 1 为必填项且须为有效的 IPv4 地址。"
        }
        let trimmedDNS2 = dns2.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedDNS2.isEmpty && !NetworkValidation.isValidIPv4(trimmedDNS2, disallowSpecial: true) {
            return "DNS 2 必须为有效的 IPv4 地址。"
        }
        return nil
    }

    static func validateQoSSave(
        enable: Bool,
        uploadRaw: String,
        downloadRaw: String,
        macs: [String],
        advancedRules: [NetworkQoSAdvancedRule]
    ) -> String? {
        let trimmedUp = uploadRaw.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDown = downloadRaw.trimmingCharacters(in: .whitespacesAndNewlines)
        if enable || !trimmedUp.isEmpty || !trimmedDown.isEmpty {
            guard let upVal = Int(trimmedUp), (1...10_000).contains(upVal) else {
                return "上传带宽必须在 1 到 10000 Mbps 之间。"
            }
            guard let downVal = Int(trimmedDown), (1...10_000).contains(downVal) else {
                return "下载带宽必须在 1 到 10000 Mbps 之间。"
            }
        }
        if macs.count > 10 {
            return "高优先级设备最多支持 10 台（当前 \(macs.count) 台）。"
        }
        if advancedRules.count > 10 {
            return "QoS 高级规则最多支持 10 条（当前 \(advancedRules.count) 条）。"
        }
        return nil
    }

    static func validateQoSAdvancedRuleDraft(
        ruleName: String,
        proto: String,
        srcIP: String,
        destPort: String,
        existingRules: [NetworkQoSAdvancedRule],
        editingIndex: Int?
    ) -> String? {
        let trimmedName = ruleName.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedName.isEmpty {
            return "请输入规则名称。"
        }
        if trimmedName.utf8.count > 64 {
            return "规则名称长度不能超过 64 字节（当前 \(trimmedName.utf8.count) 字节）。"
        }
        for (idx, rule) in existingRules.enumerated() {
            if let editingIndex, idx == editingIndex { continue }
            if rule.ruleName.trimmingCharacters(in: .whitespacesAndNewlines) == trimmedName {
                return "规则名称 \"\(trimmedName)\" 已存在。"
            }
        }
        guard ["tcp", "udp", "tcp udp"].contains(proto) else {
            return "协议类型无效，仅支持 TCP、UDP 或 TCP+UDP。"
        }
        let trimmedSrc = srcIP.trimmingCharacters(in: .whitespacesAndNewlines)
        let validSrc = trimmedSrc == "0.0.0.0/0"
            || NetworkValidation.isValidIPv4(trimmedSrc, disallowSpecial: true)
            || NetworkValidation.isValidIPv4CIDR(trimmedSrc, disallowSpecial: true)
        guard validSrc else {
            return "源地址无效，请选择任意 (0.0.0.0/0)、子网 CIDR 或有效设备 IPv4 地址。"
        }
        let trimmedPort = destPort.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedPort.isEmpty && NetworkF210Validation.parsePortOrRange(trimmedPort) == nil {
            return "目标端口格式无效，请留空表示任意端口，或输入 1~65535 的端口/范围。"
        }
        return nil
    }

    static func validateSQMSave(
        enable: Bool,
        uploadRaw: String,
        downloadRaw: String,
        qdisc: NetworkSQMQdisc,
        autorate: Bool,
        reflectors: String,
        pingIntervalRaw: String,
        noPingersRaw: String,
        activeThrRaw: String,
        dlDelayThrRaw: String,
        ulDelayThrRaw: String
    ) -> String? {
        let trimmedUp = uploadRaw.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDown = downloadRaw.trimmingCharacters(in: .whitespacesAndNewlines)
        var parsedUpload: Int?
        var parsedDownload: Int?

        if enable || !trimmedUp.isEmpty || !trimmedDown.isEmpty {
            guard let upVal = Int(trimmedUp), (1...10_000).contains(upVal) else {
                return "SQM 上传带宽必须在 1 到 10000 Mbps 之间。"
            }
            guard let downVal = Int(trimmedDown), (1...10_000).contains(downVal) else {
                return "SQM 下载带宽必须在 1 到 10000 Mbps 之间。"
            }
            parsedUpload = upVal
            parsedDownload = downVal
        }

        if enable && qdisc == .cake && autorate {
            let reflectorList = reflectors
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            guard (1...9).contains(reflectorList.count) else {
                return "探测目标 IP (Reflectors) 数量必须在 1 到 9 个之间。"
            }
            for ip in reflectorList {
                guard NetworkValidation.isValidIPv4(ip, disallowSpecial: true) else {
                    return "探测目标 IP \"\(ip)\" 格式无效。"
                }
            }
            guard let pingInterval = Double(pingIntervalRaw.trimmingCharacters(in: .whitespacesAndNewlines)),
                  pingInterval.isFinite,
                  pingInterval > 0
            else {
                return "探测间隔 (Ping Interval) 必须大于 0。"
            }
            guard let noPingers = Int(noPingersRaw.trimmingCharacters(in: .whitespacesAndNewlines)),
                  (1...9).contains(noPingers),
                  noPingers <= reflectorList.count
            else {
                return "并发探测器数量必须在 1 到 9 之间且不能超过 Reflectors 数量 (\(reflectorList.count))。"
            }
            let minBandwidth = min(parsedUpload ?? 0, parsedDownload ?? 0)
            let maxActiveThr = 250 * minBandwidth
            guard minBandwidth >= 1,
                  let activeThr = Int(activeThrRaw.trimmingCharacters(in: .whitespacesAndNewlines)),
                  (1...maxActiveThr).contains(activeThr)
            else {
                return "空闲检测阈值 (Active Threshold) 必须为 1 到 \(max(1, maxActiveThr)) 之间的整数（250 × 最小上下行带宽）。"
            }
            guard let dlDelay = Int(dlDelayThrRaw.trimmingCharacters(in: .whitespacesAndNewlines)), dlDelay >= 1 else {
                return "下行延迟阈值须为正整数 (ms)。"
            }
            guard let ulDelay = Int(ulDelayThrRaw.trimmingCharacters(in: .whitespacesAndNewlines)), ulDelay >= 1 else {
                return "上行延迟阈值须为正整数 (ms)。"
            }
        }
        return nil
    }

    static func validateNetworkQuality(
        enabled: Bool,
        ethernetPingAddress: String,
        dnsProbeDomain: String
    ) -> String? {
        guard enabled else { return nil }
        let trimmedPing = ethernetPingAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        guard NetworkValidation.isValidProbeDomain(trimmedPing) else {
            return "连通性探测域名格式无效（需为 4~253 字符的有效域名，如 baidu.com）。"
        }
        let trimmedDNS = dnsProbeDomain.trimmingCharacters(in: .whitespacesAndNewlines)
        guard NetworkValidation.isValidProbeDomain(trimmedDNS) else {
            return "DNS 探测域名格式无效（需为 4~253 字符的有效域名，如 baidu.com）。"
        }
        return nil
    }
}

// MARK: - F2.11 Error Mapper

enum NetworkF211ErrorMapper {
    static func mapNetNATError(_ error: Error) -> String {
        guard let (code, _) = NetworkErrorMapper.extractRPCError(error) else {
            return error.localizedDescription
        }
        switch code {
        case -1:
            return "在更改网络加速设置前，请先关闭家长控制、QoS 或 DPI 相关功能 (-1)。"
        default:
            return error.localizedDescription
        }
    }

    static func mapDPIEnableStatus(_ status: Int) -> String {
        switch status {
        case 0:
            return "DPI 基础服务已激活"
        case -1, -2, -7:
            return "激活 DPI 基础服务请求失败 (\(status))。"
        case -3:
            return "激活 DPI 服务失败：HTTP 未返回有效数据 (-3)。"
        case -4:
            return "激活 DPI 服务失败：响应 JSON 解析失败 (-4)。"
        case -5:
            return "激活 DPI 服务失败：缺少有效授权许可 (-5)。"
        case -8:
            return "激活 DPI 服务失败：缺少配置文件 (-8)。"
        case -9:
            return "激活 DPI 服务失败：响应缺少服务信息字段 (-9)。"
        case -10:
            return "激活 DPI 服务失败：网络请求超时 (-10)。"
        default:
            return "激活 DPI 服务失败，返回状态码 \(status)。"
        }
    }
}
