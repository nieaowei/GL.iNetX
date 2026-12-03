import Foundation

// MARK: - Shared F2.10 Supporting Models (`network.get_arp_list`, `network.get_ipv6_neigh_list`)

struct NetworkARPListEntry: Decodable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { "\(ip)-\(normalizedMAC)" }

    let mac: String
    let device: String?
    let ip: String
    let onlineTime: Int64?
    let name: String?

    enum CodingKeys: String, CodingKey {
        case mac
        case device
        case ip
        case onlineTime = "online_time"
        case name
    }

    init(
        mac: String,
        device: String? = nil,
        ip: String,
        onlineTime: Int64? = nil,
        name: String? = nil
    ) {
        self.mac = mac
        self.device = device
        self.ip = ip
        self.onlineTime = onlineTime
        self.name = name
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        mac = c.decodeNetworkLossyString(forKey: .mac)
        device = c.decodeNetworkLossyOptionalString(forKey: .device)
        ip = c.decodeNetworkLossyString(forKey: .ip)
        onlineTime = (try? c.decodeIfPresent(FlexibleInt64.self, forKey: .onlineTime))?.value
        name = c.decodeNetworkLossyOptionalString(forKey: .name)
    }

    var normalizedMAC: String {
        NetworkValidation.normalizeMAC(mac) ?? mac.uppercased()
    }

    var displayLabel: String {
        let trimmedName = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !trimmedName.isEmpty {
            return "\(ip) · \(trimmedName) (\(normalizedMAC))"
        }
        if let device, !device.isEmpty {
            return "\(ip) · \(device) (\(normalizedMAC))"
        }
        return "\(ip) (\(normalizedMAC))"
    }
}

struct NetworkARPListResponse: Decodable, Equatable, Sendable {
    let entries: [NetworkARPListEntry]

    enum CodingKeys: String, CodingKey {
        case entries
    }

    init(entries: [NetworkARPListEntry] = []) {
        self.entries = entries
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        entries = (try? c.decodeIfPresent([NetworkARPListEntry].self, forKey: .entries)) ?? []
    }
}

// MARK: - F2.10.1 Ethernet Ports (`cable.*`)

enum NetworkEthernetPortMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case wan
    case lan

    var id: String { rawValue }

    var title: String {
        switch self {
        case .wan: return "WAN"
        case .lan: return "LAN"
        }
    }
}

enum NetworkEthernetMACMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case `default` = "default"
    case clone = "clone"
    case random = "random"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .default: return "出厂默认 MAC"
        case .clone: return "克隆客户端 MAC"
        case .random: return "随机 MAC"
        }
    }
}

enum NetworkEthernetMACUpdateMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case none
    case time
    case reboot

    var id: String { rawValue }

    var title: String {
        switch self {
        case .none: return "不自动更新"
        case .time: return "按周期定时更新"
        case .reboot: return "每次重启更新"
        }
    }
}

enum NetworkEthernetLANVLANMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case standard = "Standard"
    case multipleVLANs = "Multiple VLANs"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .standard: return "标准模式 (Standard)"
        case .multipleVLANs: return "多 VLAN 模式 (Multiple VLANs)"
        }
    }
}

struct NetworkEthernetMacConfig: Codable, Equatable, Hashable, Sendable {
    var mode: String
    var macaddr: String
    var defmacaddr: String?
    var update: String?
    var period: Int?

    enum CodingKeys: String, CodingKey {
        case mode
        case macaddr
        case defmacaddr
        case update
        case period
    }

    init(
        mode: String = "default",
        macaddr: String = "",
        defmacaddr: String? = nil,
        update: String? = nil,
        period: Int? = nil
    ) {
        self.mode = mode
        self.macaddr = macaddr
        self.defmacaddr = defmacaddr
        self.update = update
        self.period = period
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        mode = c.decodeNetworkLossyString(forKey: .mode, default: "default")
        macaddr = c.decodeNetworkLossyString(forKey: .macaddr)
        defmacaddr = c.decodeNetworkLossyOptionalString(forKey: .defmacaddr)
        update = c.decodeNetworkLossyOptionalString(forKey: .update)
        period = c.decodeNetworkLossyOptionalInt(forKey: .period)
    }

    var resolvedMode: NetworkEthernetMACMode {
        NetworkEthernetMACMode(rawValue: mode) ?? .default
    }

    var resolvedUpdateMode: NetworkEthernetMACUpdateMode {
        NetworkEthernetMACUpdateMode(rawValue: update ?? "none") ?? .none
    }

    var effectiveDisplayMAC: String {
        let candidate = mode == "default"
            ? (defmacaddr?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "")
            : macaddr.trimmingCharacters(in: .whitespacesAndNewlines)
        let fallback = defmacaddr?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let resolved = candidate.isEmpty ? fallback : candidate
        return resolved.uppercased()
    }
}

struct NetworkEthernetPortConfigItem: Decodable, Equatable, Hashable, Sendable {
    let name: String
    let mode: String
    let defaultMode: String?
    let silk: String?
    let portOrientation: String?
    let portGroup: String?
    let supportWan: String?
    let macaddr: NetworkEthernetMacConfig?

    enum CodingKeys: String, CodingKey {
        case name
        case mode
        case defaultMode = "default_mode"
        case silk
        case portOrientation = "port_orientation"
        case portGroup = "port_group"
        case supportWan = "support_wan"
        case macaddr
    }

    init(
        name: String,
        mode: String,
        defaultMode: String? = nil,
        silk: String? = nil,
        portOrientation: String? = nil,
        portGroup: String? = nil,
        supportWan: String? = nil,
        macaddr: NetworkEthernetMacConfig? = nil
    ) {
        self.name = name
        self.mode = mode
        self.defaultMode = defaultMode
        self.silk = silk
        self.portOrientation = portOrientation
        self.portGroup = portGroup
        self.supportWan = supportWan
        self.macaddr = macaddr
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = c.decodeNetworkLossyString(forKey: .name)
        mode = c.decodeNetworkLossyString(forKey: .mode, default: "lan")
        defaultMode = c.decodeNetworkLossyOptionalString(forKey: .defaultMode)
        silk = c.decodeNetworkLossyOptionalString(forKey: .silk)
        portOrientation = c.decodeNetworkLossyOptionalString(forKey: .portOrientation)
        portGroup = c.decodeNetworkLossyOptionalString(forKey: .portGroup)
        supportWan = c.decodeNetworkLossyOptionalString(forKey: .supportWan)
        macaddr = try? c.decodeIfPresent(EmptyArrayOrObject<NetworkEthernetMacConfig>.self, forKey: .macaddr)?.value
    }
}

struct NetworkEthernetPortsConfigResponse: Decodable, Equatable, Sendable {
    let ports: [NetworkEthernetPortConfigItem]

    enum CodingKeys: String, CodingKey {
        case ports
    }

    init(ports: [NetworkEthernetPortConfigItem] = []) {
        self.ports = ports
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ports = (try? c.decodeIfPresent([NetworkEthernetPortConfigItem].self, forKey: .ports)) ?? []
    }
}

struct NetworkEthernetPortStatusItem: Decodable, Equatable, Hashable, Sendable {
    let name: String
    let mode: String?
    let speed: Int?
    let duplex: String?
    let pvid: Int?
    let vlanMode: String?
    let trunkTag: [Int]?
    let sfpOnline: Bool?
    let sfpDisplaySpeed: Bool?

    enum CodingKeys: String, CodingKey {
        case name
        case mode
        case speed
        case duplex
        case pvid
        case vlanMode = "vlan_mode"
        case trunkTag = "trunk_tag"
        case sfpOnline = "sfp_online"
        case sfpDisplaySpeed = "sfp_display_speed"
    }

    init(
        name: String,
        mode: String? = nil,
        speed: Int? = nil,
        duplex: String? = nil,
        pvid: Int? = nil,
        vlanMode: String? = nil,
        trunkTag: [Int]? = nil,
        sfpOnline: Bool? = nil,
        sfpDisplaySpeed: Bool? = nil
    ) {
        self.name = name
        self.mode = mode
        self.speed = speed
        self.duplex = duplex
        self.pvid = pvid
        self.vlanMode = vlanMode
        self.trunkTag = trunkTag
        self.sfpOnline = sfpOnline
        self.sfpDisplaySpeed = sfpDisplaySpeed
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = c.decodeNetworkLossyString(forKey: .name)
        mode = c.decodeNetworkLossyOptionalString(forKey: .mode)
        speed = c.decodeNetworkLossyOptionalInt(forKey: .speed)
        duplex = c.decodeNetworkLossyOptionalString(forKey: .duplex)
        pvid = c.decodeNetworkLossyOptionalInt(forKey: .pvid)
        vlanMode = c.decodeNetworkLossyOptionalString(forKey: .vlanMode)
        if let rawTags = try? c.decodeIfPresent([NetworkFlexibleInt].self, forKey: .trunkTag) {
            trunkTag = rawTags.map(\.value)
        } else {
            trunkTag = nil
        }
        sfpOnline = c.decodeNetworkFlexibleBoolIfPresent(forKey: .sfpOnline)
        sfpDisplaySpeed = c.decodeNetworkFlexibleBoolIfPresent(forKey: .sfpDisplaySpeed)
    }
}

struct NetworkEthernetPortsStatusResponse: Decodable, Equatable, Sendable {
    let ports: [NetworkEthernetPortStatusItem]

    enum CodingKeys: String, CodingKey {
        case ports
    }

    init(ports: [NetworkEthernetPortStatusItem] = []) {
        self.ports = ports
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ports = (try? c.decodeIfPresent([NetworkEthernetPortStatusItem].self, forKey: .ports)) ?? []
    }
}

struct NetworkEthernetPortMerged: Equatable, Hashable, Identifiable, Sendable {
    var id: String { name }

    let name: String
    let mode: String
    let defaultMode: String?
    let silk: String?
    let portOrientation: String?
    let portGroup: String?
    let supportWan: String?
    let macaddr: NetworkEthernetMacConfig?
    let speed: Int?
    let duplex: String?
    let pvid: Int?
    let vlanMode: String?
    let trunkTag: [Int]?
    let sfpOnline: Bool?
    let sfpDisplaySpeed: Bool?

    static func merge(
        configs: [NetworkEthernetPortConfigItem],
        statuses: [NetworkEthernetPortStatusItem]
    ) -> [NetworkEthernetPortMerged] {
        let statusMap = Dictionary(statuses.map { ($0.name, $0) }, uniquingKeysWith: { _, latest in latest })
        return configs.map { cfg in
            let st = statusMap[cfg.name]
            return NetworkEthernetPortMerged(
                name: cfg.name,
                mode: st?.mode ?? cfg.mode,
                defaultMode: cfg.defaultMode,
                silk: cfg.silk,
                portOrientation: cfg.portOrientation,
                portGroup: cfg.portGroup,
                supportWan: cfg.supportWan,
                macaddr: cfg.macaddr,
                speed: st?.speed,
                duplex: st?.duplex,
                pvid: st?.pvid,
                vlanMode: st?.vlanMode,
                trunkTag: st?.trunkTag,
                sfpOnline: st?.sfpOnline,
                sfpDisplaySpeed: st?.sfpDisplaySpeed
            )
        }
    }

    var displaySilk: String {
        let trimmed = silk?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? name.uppercased() : trimmed
    }

    var isWANMode: Bool {
        mode.lowercased() == "wan"
    }

    var isUSBPort: Bool {
        displaySilk.uppercased().contains("USB") || name.lowercased().contains("usb")
    }

    var canSwitchMode: Bool {
        supportWan == "1"
    }

    var resolvedLANVLANMode: NetworkEthernetLANVLANMode {
        NetworkEthernetLANVLANMode(rawValue: vlanMode ?? "Standard") ?? .standard
    }

    var isLinkUp: Bool {
        if let sfpOnline, !sfpOnline {
            return false
        }
        return (speed ?? 0) > 0
    }

    var linkStatusText: String {
        if let sfpOnline, !sfpOnline {
            return "未插入光模块"
        }
        return isLinkUp ? "已连接" : "未连接"
    }

    var negotiatedRateText: String {
        if sfpOnline != nil && sfpDisplaySpeed == false {
            return (speed ?? 0) > 0 ? "已连接" : "未连接"
        }
        let spd = speed ?? 0
        let dup = (duplex ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard spd > 0 || !dup.isEmpty else {
            return "--"
        }
        if dup == "half" {
            return "\(spd) Mbps 半双工"
        }
        if dup == "full" || (dup.isEmpty && isUSBPort) {
            return "\(spd) Mbps 全双工"
        }
        return spd > 0 ? "\(spd) Mbps" : "--"
    }
}

struct NetworkEthernetSetPortMACPayload: Encodable, Equatable, Sendable {
    let mode: String
    let macaddr: String
    let update: String?
    let period: Int?

    enum CodingKeys: String, CodingKey {
        case mode
        case macaddr
        case update
        case period
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(mode, forKey: .mode)
        try c.encode(macaddr, forKey: .macaddr)
        if mode == "random" {
            let resolvedUpdate = update ?? "none"
            try c.encode(resolvedUpdate, forKey: .update)
            if resolvedUpdate != "none", let period, period > 0 {
                try c.encode(period, forKey: .period)
            }
        }
    }
}

struct NetworkEthernetSetPortConfigParams: Encodable, Equatable, Sendable {
    let name: String
    let mode: String
    let macaddr: NetworkEthernetSetPortMACPayload?
    let vlanMode: String?
    let pvid: Int?
    let trunkTag: [Int]?

    enum CodingKeys: String, CodingKey {
        case name
        case mode
        case macaddr
        case vlanMode = "vlan_mode"
        case pvid
        case trunkTag = "trunk_tag"
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(name, forKey: .name)
        try c.encode(mode, forKey: .mode)
        if mode == "wan" {
            if let macaddr {
                try c.encode(macaddr, forKey: .macaddr)
            }
        } else {
            try c.encode(vlanMode ?? NetworkEthernetLANVLANMode.standard.rawValue, forKey: .vlanMode)
            try c.encode(pvid ?? 1, forKey: .pvid)
            if vlanMode == NetworkEthernetLANVLANMode.multipleVLANs.rawValue {
                try c.encode(trunkTag ?? [], forKey: .trunkTag)
            }
        }
    }
}

// MARK: - F2.10.2 Firewall & Port Forwarding (`firewall.*`)

struct NetworkFirewallDMZConfig: Decodable, Equatable, Sendable {
    let enabled: Bool
    let destIP: String?
    let priority: Bool?

    enum CodingKeys: String, CodingKey {
        case enabled
        case destIP = "dest_ip"
        case priority
    }

    init(enabled: Bool = false, destIP: String? = nil, priority: Bool? = nil) {
        self.enabled = enabled
        self.destIP = destIP
        self.priority = priority
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enabled = c.decodeNetworkFlexibleBoolValue(forKey: .enabled, default: false)
        destIP = c.decodeNetworkLossyOptionalString(forKey: .destIP)
        priority = c.decodeNetworkFlexibleBoolIfPresent(forKey: .priority)
    }
}

struct NetworkFirewallSetDMZParams: Encodable, Equatable, Sendable {
    let enabled: Bool
    let destIP: String?
    let priority: Bool?

    enum CodingKeys: String, CodingKey {
        case enabled
        case destIP = "dest_ip"
        case priority
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(enabled, forKey: .enabled)
        if enabled {
            if let destIP {
                try c.encode(destIP, forKey: .destIP)
            }
            if let priority {
                try c.encode(priority, forKey: .priority)
            }
        }
    }
}

struct NetworkFirewallZoneListResponse: Decodable, Equatable, Sendable {
    let internals: [String]
    let externals: [String]

    enum CodingKeys: String, CodingKey {
        case internals
        case externals
    }

    init(internals: [String] = ["lan", "wan", "guest"], externals: [String] = ["lan", "wan", "guest"]) {
        self.internals = internals
        self.externals = externals
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        internals = (try? c.decodeIfPresent([String].self, forKey: .internals)) ?? ["lan", "wan", "guest"]
        externals = (try? c.decodeIfPresent([String].self, forKey: .externals)) ?? ["lan", "wan", "guest"]
    }
}

struct NetworkFirewallPortForwardItem: Decodable, Equatable, Hashable, Identifiable, Sendable {
    let id: NetworkFlexibleID
    let name: String?
    let proto: String
    let src: String
    let srcDport: String
    let dest: String
    let destIP: String
    let destPort: String
    let enabled: Bool

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case proto
        case src
        case srcDport = "src_dport"
        case dest
        case destIP = "dest_ip"
        case destPort = "dest_port"
        case enabled
    }

    init(
        id: NetworkFlexibleID,
        name: String? = nil,
        proto: String = "tcp udp",
        src: String = "wan",
        srcDport: String = "",
        dest: String = "lan",
        destIP: String = "",
        destPort: String = "",
        enabled: Bool = true
    ) {
        self.id = id
        self.name = name
        self.proto = proto
        self.src = src
        self.srcDport = srcDport
        self.dest = dest
        self.destIP = destIP
        self.destPort = destPort
        self.enabled = enabled
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(NetworkFlexibleID.self, forKey: .id)) ?? NetworkFlexibleID("")
        name = c.decodeNetworkLossyOptionalString(forKey: .name)
        proto = c.decodeNetworkLossyString(forKey: .proto, default: "tcp udp")
        src = c.decodeNetworkLossyString(forKey: .src, default: "wan")
        srcDport = c.decodeNetworkLossyString(forKey: .srcDport)
        dest = c.decodeNetworkLossyString(forKey: .dest, default: "lan")
        destIP = c.decodeNetworkLossyString(forKey: .destIP)
        destPort = c.decodeNetworkLossyString(forKey: .destPort)
        enabled = c.decodeNetworkFlexibleBoolValue(forKey: .enabled, default: true)
    }

    var displayName: String {
        let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? "未命名规则" : trimmed
    }
}

struct NetworkFirewallPortForwardListResponse: Decodable, Equatable, Sendable {
    let res: [NetworkFirewallPortForwardItem]

    enum CodingKeys: String, CodingKey {
        case res
    }

    init(res: [NetworkFirewallPortForwardItem] = []) {
        self.res = res
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        res = (try? c.decodeIfPresent([NetworkFirewallPortForwardItem].self, forKey: .res)) ?? []
    }
}

struct NetworkFirewallAddPortForwardParams: Encodable, Equatable, Sendable {
    let name: String
    let proto: String
    let dest: String
    let destIP: String
    let destPort: String
    let src: String
    let srcDport: String
    let enabled: Bool

    enum CodingKeys: String, CodingKey {
        case name
        case proto
        case dest
        case destIP = "dest_ip"
        case destPort = "dest_port"
        case src
        case srcDport = "src_dport"
        case enabled
    }
}

struct NetworkFirewallSetPortForwardParams: Encodable, Equatable, Sendable {
    let id: NetworkFlexibleID
    let name: String
    let proto: String
    let dest: String
    let destIP: String
    let destPort: String
    let src: String
    let srcDport: String
    let enabled: Bool

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case proto
        case dest
        case destIP = "dest_ip"
        case destPort = "dest_port"
        case src
        case srcDport = "src_dport"
        case enabled
    }
}

struct NetworkFirewallAddRuleResponse: Decodable, Equatable, Sendable {
    let id: NetworkFlexibleID?

    enum CodingKeys: String, CodingKey {
        case id
    }

    init(id: NetworkFlexibleID? = nil) {
        self.id = id
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try? c.decodeIfPresent(NetworkFlexibleID.self, forKey: .id)
    }
}

struct NetworkFirewallRemoveRuleParams: Encodable, Equatable, Sendable {
    let id: NetworkFlexibleID?
    let all: Bool?

    enum CodingKeys: String, CodingKey {
        case id
        case all
    }

    static func single(id: NetworkFlexibleID) -> NetworkFirewallRemoveRuleParams {
        NetworkFirewallRemoveRuleParams(id: id, all: nil)
    }

    static func clearAll() -> NetworkFirewallRemoveRuleParams {
        NetworkFirewallRemoveRuleParams(id: nil, all: true)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        if let all, all {
            try c.encode(true, forKey: .all)
        } else if let id {
            try c.encode(id, forKey: .id)
        }
    }
}

struct NetworkFirewallOrderParams: Encodable, Equatable, Sendable {
    let idList: [NetworkFlexibleID]

    enum CodingKeys: String, CodingKey {
        case idList = "id_list"
    }
}

// MARK: - F2.10.3 Access Control List (`firewall.*acl*`)

struct NetworkACLZoneListResponse: Decodable, Equatable, Sendable {
    let internals: [String]
    let externals: [String]

    enum CodingKeys: String, CodingKey {
        case internals
        case externals
    }

    init(
        internals: [String] = ["lan", "wan", "guest", "iot"],
        externals: [String] = ["lan", "wan", "guest", "iot"]
    ) {
        self.internals = internals
        self.externals = externals
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        internals = (try? c.decodeIfPresent([String].self, forKey: .internals)) ?? ["lan", "wan", "guest", "iot"]
        externals = (try? c.decodeIfPresent([String].self, forKey: .externals)) ?? ["lan", "wan", "guest", "iot"]
    }
}

enum NetworkACLFamily: String, Codable, CaseIterable, Identifiable, Sendable {
    case ipv4AndIPv6 = "ipv4 ipv6"
    case ipv4 = "ipv4"
    case ipv6 = "ipv6"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ipv4AndIPv6: return "IPv4 / IPv6"
        case .ipv4: return "仅 IPv4"
        case .ipv6: return "仅 IPv6"
        }
    }
}

enum NetworkACLProtocol: String, Codable, CaseIterable, Identifiable, Sendable {
    case any = ""
    case tcp = "tcp"
    case udp = "udp"
    case tcpUDP = "tcp udp"
    case icmp = "icmp"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .any: return "全部协议 (Any)"
        case .tcp: return "TCP"
        case .udp: return "UDP"
        case .tcpUDP: return "TCP + UDP"
        case .icmp: return "ICMP"
        }
    }

    var supportsPorts: Bool {
        switch self {
        case .tcp, .udp, .tcpUDP: return true
        case .any, .icmp: return false
        }
    }
}

enum NetworkACLTarget: String, Codable, CaseIterable, Identifiable, Sendable {
    case accept = "ACCEPT"
    case drop = "DROP"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .accept: return "允许 (ACCEPT)"
        case .drop: return "拒绝 (DROP)"
        }
    }
}

struct NetworkACLRuleItem: Decodable, Equatable, Hashable, Identifiable, Sendable {
    let id: NetworkFlexibleID
    let name: String
    let family: String
    let proto: String
    let src: String
    let srcIP: [String]
    let srcPort: String
    let dest: String
    let destIP: [String]
    let destPort: String
    let target: String
    let enabled: Bool

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case family
        case proto
        case src
        case srcIP = "src_ip"
        case srcPort = "src_port"
        case dest
        case destIP = "dest_ip"
        case destPort = "dest_port"
        case target
        case enabled
    }

    init(
        id: NetworkFlexibleID,
        name: String,
        family: String = "ipv4 ipv6",
        proto: String = "",
        src: String = "lan",
        srcIP: [String] = [""],
        srcPort: String = "",
        dest: String = "wan",
        destIP: [String] = [""],
        destPort: String = "",
        target: String = "ACCEPT",
        enabled: Bool = true
    ) {
        self.id = id
        self.name = name
        self.family = family
        self.proto = proto
        self.src = src
        self.srcIP = srcIP
        self.srcPort = srcPort
        self.dest = dest
        self.destIP = destIP
        self.destPort = destPort
        self.target = target
        self.enabled = enabled
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(NetworkFlexibleID.self, forKey: .id)) ?? NetworkFlexibleID("")
        name = c.decodeNetworkLossyString(forKey: .name)
        family = c.decodeNetworkLossyString(forKey: .family, default: "ipv4 ipv6")
        proto = c.decodeNetworkLossyString(forKey: .proto, default: "")
        src = c.decodeNetworkLossyString(forKey: .src, default: "lan")
        if let arr = try? c.decodeIfPresent([String].self, forKey: .srcIP), !arr.isEmpty {
            srcIP = arr
        } else if let single = c.decodeNetworkLossyOptionalString(forKey: .srcIP), !single.isEmpty {
            srcIP = [single]
        } else {
            srcIP = [""]
        }
        srcPort = c.decodeNetworkLossyString(forKey: .srcPort)
        dest = c.decodeNetworkLossyString(forKey: .dest, default: "wan")
        if let arr = try? c.decodeIfPresent([String].self, forKey: .destIP), !arr.isEmpty {
            destIP = arr
        } else if let single = c.decodeNetworkLossyOptionalString(forKey: .destIP), !single.isEmpty {
            destIP = [single]
        } else {
            destIP = [""]
        }
        destPort = c.decodeNetworkLossyString(forKey: .destPort)
        target = c.decodeNetworkLossyString(forKey: .target, default: "ACCEPT")
        enabled = c.decodeNetworkFlexibleBoolValue(forKey: .enabled, default: true)
    }

    var resolvedFamily: NetworkACLFamily {
        NetworkACLFamily(rawValue: family) ?? .ipv4AndIPv6
    }

    var resolvedProtocol: NetworkACLProtocol {
        NetworkACLProtocol(rawValue: proto) ?? .any
    }

    var resolvedTarget: NetworkACLTarget {
        NetworkACLTarget(rawValue: target.uppercased()) ?? .accept
    }

    var srcIPDisplay: String {
        let filtered = srcIP.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        return filtered.isEmpty ? "Any" : filtered.joined(separator: ", ")
    }

    var destIPDisplay: String {
        let filtered = destIP.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        return filtered.isEmpty ? "Any" : filtered.joined(separator: ", ")
    }
}

struct NetworkACLAddRuleParams: Encodable, Equatable, Sendable {
    let name: String
    let family: String
    let proto: String
    let src: String
    let srcIP: [String]
    let srcPort: String?
    let dest: String
    let destIP: [String]
    let destPort: String?
    let target: String
    let enabled: Bool

    enum CodingKeys: String, CodingKey {
        case name
        case family
        case proto
        case src
        case srcIP = "src_ip"
        case srcPort = "src_port"
        case dest
        case destIP = "dest_ip"
        case destPort = "dest_port"
        case target
        case enabled
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(name, forKey: .name)
        try c.encode(family, forKey: .family)
        try c.encode(proto, forKey: .proto)
        try c.encode(src, forKey: .src)
        try c.encode(srcIP, forKey: .srcIP)
        try c.encode(dest, forKey: .dest)
        try c.encode(destIP, forKey: .destIP)
        try c.encode(target, forKey: .target)
        try c.encode(enabled, forKey: .enabled)

        if (NetworkACLProtocol(rawValue: proto) ?? .any).supportsPorts {
            try c.encode(srcPort ?? "", forKey: .srcPort)
            try c.encode(destPort ?? "", forKey: .destPort)
        }
    }
}

struct NetworkACLEditRuleParams: Encodable, Equatable, Sendable {
    let id: NetworkFlexibleID
    let name: String
    let family: String
    let proto: String
    let src: String
    let srcIP: [String]
    let srcPort: String?
    let dest: String
    let destIP: [String]
    let destPort: String?
    let target: String
    let enabled: Bool

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case family
        case proto
        case src
        case srcIP = "src_ip"
        case srcPort = "src_port"
        case dest
        case destIP = "dest_ip"
        case destPort = "dest_port"
        case target
        case enabled
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(name, forKey: .name)
        try c.encode(family, forKey: .family)
        try c.encode(proto, forKey: .proto)
        try c.encode(src, forKey: .src)
        try c.encode(srcIP, forKey: .srcIP)
        try c.encode(dest, forKey: .dest)
        try c.encode(destIP, forKey: .destIP)
        try c.encode(target, forKey: .target)
        try c.encode(enabled, forKey: .enabled)

        if (NetworkACLProtocol(rawValue: proto) ?? .any).supportsPorts {
            try c.encode(srcPort ?? "", forKey: .srcPort)
            try c.encode(destPort ?? "", forKey: .destPort)
        }
    }
}

struct NetworkACLPortPreset: Identifiable, Hashable, Sendable {
    var id: String { port }
    let name: String
    let port: String

    static let presets: [NetworkACLPortPreset] = [
        NetworkACLPortPreset(name: "SSH", port: "22"),
        NetworkACLPortPreset(name: "Telnet", port: "23"),
        NetworkACLPortPreset(name: "HTTP", port: "80"),
        NetworkACLPortPreset(name: "HTTPS", port: "443"),
        NetworkACLPortPreset(name: "FTP", port: "21"),
        NetworkACLPortPreset(name: "SMTP", port: "25"),
        NetworkACLPortPreset(name: "POP3", port: "110"),
        NetworkACLPortPreset(name: "IMAP", port: "143"),
        NetworkACLPortPreset(name: "NTP", port: "123"),
        NetworkACLPortPreset(name: "SMTP SSL/TLS", port: "465"),
        NetworkACLPortPreset(name: "SMTP STARTTLS", port: "587"),
        NetworkACLPortPreset(name: "DNS", port: "53"),
        NetworkACLPortPreset(name: "SMB/CIFS", port: "445"),
        NetworkACLPortPreset(name: "NFS", port: "2049")
    ]
}

// MARK: - F2.10.4 Management Control (`local-access.*`, `luci.get_status`, `firewall.*wan_access*`, `firewall.*rule*`)

struct NetworkLocalAccessConfig: Decodable, Equatable, Sendable {
    let redirectHTTPS: Bool
    let httpPort: Int
    let httpsPort: Int
    let luciRedirectHTTPS: Bool
    let luciHTTPPort: Int
    let luciHTTPSPort: Int
    let sshPort: Int
    let sessionTimeoutSeconds: Int
    let sshEnabled: Bool

    enum CodingKeys: String, CodingKey {
        case redirectHTTPS = "redirect_https"
        case httpPort = "http_port"
        case httpsPort = "https_port"
        case luciRedirectHTTPS = "luci_redirect_https"
        case luciHTTPPort = "luci_http_port"
        case luciHTTPSPort = "luci_https_port"
        case sshPort = "ssh_port"
        case sessionTimeoutSeconds = "session_timeout"
        case sshEnabled = "ssh_enabled"
    }

    init(
        redirectHTTPS: Bool = false,
        httpPort: Int = 80,
        httpsPort: Int = 443,
        luciRedirectHTTPS: Bool = false,
        luciHTTPPort: Int = 8080,
        luciHTTPSPort: Int = 8443,
        sshPort: Int = 22,
        sessionTimeoutSeconds: Int = 300,
        sshEnabled: Bool = true
    ) {
        self.redirectHTTPS = redirectHTTPS
        self.httpPort = httpPort
        self.httpsPort = httpsPort
        self.luciRedirectHTTPS = luciRedirectHTTPS
        self.luciHTTPPort = luciHTTPPort
        self.luciHTTPSPort = luciHTTPSPort
        self.sshPort = sshPort
        self.sessionTimeoutSeconds = sessionTimeoutSeconds
        self.sshEnabled = sshEnabled
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        redirectHTTPS = c.decodeNetworkFlexibleBoolValue(forKey: .redirectHTTPS, default: false)
        httpPort = c.decodeNetworkLossyInt(forKey: .httpPort, default: 80)
        httpsPort = c.decodeNetworkLossyInt(forKey: .httpsPort, default: 443)
        luciRedirectHTTPS = c.decodeNetworkFlexibleBoolValue(forKey: .luciRedirectHTTPS, default: false)
        luciHTTPPort = c.decodeNetworkLossyInt(forKey: .luciHTTPPort, default: 8080)
        luciHTTPSPort = c.decodeNetworkLossyInt(forKey: .luciHTTPSPort, default: 8443)
        sshPort = c.decodeNetworkLossyInt(forKey: .sshPort, default: 22)
        sessionTimeoutSeconds = c.decodeNetworkLossyInt(forKey: .sessionTimeoutSeconds, default: 300)
        sshEnabled = c.decodeNetworkFlexibleBoolValue(forKey: .sshEnabled, default: false)
    }

    var sessionTimeoutMinutes: Int {
        guard sessionTimeoutSeconds > 0 else { return 5 }
        return max(1, min(180, sessionTimeoutSeconds / 60))
    }
}

struct NetworkLocalAccessSetConfigParams: Encodable, Equatable, Sendable {
    let redirectHTTPS: Bool
    let httpPort: Int
    let httpsPort: Int
    let luciRedirectHTTPS: Bool
    let luciHTTPPort: Int
    let luciHTTPSPort: Int
    let sshPort: Int
    let sessionTimeout: Int
    let sshEnabled: Bool

    enum CodingKeys: String, CodingKey {
        case redirectHTTPS = "redirect_https"
        case httpPort = "http_port"
        case httpsPort = "https_port"
        case luciRedirectHTTPS = "luci_redirect_https"
        case luciHTTPPort = "luci_http_port"
        case luciHTTPSPort = "luci_https_port"
        case sshPort = "ssh_port"
        case sessionTimeout = "session_timeout"
        case sshEnabled = "ssh_enabled"
    }
}

struct NetworkLuCIStatusResponse: Decodable, Equatable, Sendable {
    let status: Int

    enum CodingKeys: String, CodingKey {
        case status
    }

    init(status: Int = 0) {
        self.status = status
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        status = c.decodeNetworkLossyInt(forKey: .status, default: 0)
    }

    /// WebUI `management-control` constant `m = 2`: LuCI ports are shown ONLY when `status == 2`.
    var isLuCIInstalled: Bool {
        status == 2
    }
}

struct NetworkWANAccessWhitelistEntry: Codable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { "\(ipaddr)-\(name)" }

    var ipaddr: String
    var name: String

    enum CodingKeys: String, CodingKey {
        case ipaddr
        case name
    }

    init(ipaddr: String, name: String = "") {
        self.ipaddr = ipaddr
        self.name = name
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ipaddr = c.decodeNetworkLossyString(forKey: .ipaddr)
        name = c.decodeNetworkLossyString(forKey: .name)
    }
}

struct NetworkWANAccessConfig: Decodable, Equatable, Sendable {
    let enableHTTPS: Bool
    let enablePING: Bool
    let enableSSH: Bool
    let enableWhitelist: Bool
    let whitelist: [NetworkWANAccessWhitelistEntry]

    enum CodingKeys: String, CodingKey {
        case enableHTTPS = "enable_https"
        case enablePING = "enable_ping"
        case enableSSH = "enable_ssh"
        case enableWhitelist = "enable_whitelist"
        case whitelist
    }

    init(
        enableHTTPS: Bool = false,
        enablePING: Bool = false,
        enableSSH: Bool = false,
        enableWhitelist: Bool = false,
        whitelist: [NetworkWANAccessWhitelistEntry] = []
    ) {
        self.enableHTTPS = enableHTTPS
        self.enablePING = enablePING
        self.enableSSH = enableSSH
        self.enableWhitelist = enableWhitelist
        self.whitelist = whitelist
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enableHTTPS = c.decodeNetworkFlexibleBoolValue(forKey: .enableHTTPS, default: false)
        enablePING = c.decodeNetworkFlexibleBoolValue(forKey: .enablePING, default: false)
        enableSSH = c.decodeNetworkFlexibleBoolValue(forKey: .enableSSH, default: false)
        enableWhitelist = c.decodeNetworkFlexibleBoolValue(forKey: .enableWhitelist, default: false)
        whitelist = (try? c.decodeIfPresent([NetworkWANAccessWhitelistEntry].self, forKey: .whitelist)) ?? []
    }
}

struct NetworkSetWANAccessParams: Encodable, Equatable, Sendable {
    let enableHTTPS: Bool
    let enablePING: Bool
    let enableSSH: Bool
    let enableWhitelist: Bool
    let whitelist: [NetworkWANAccessWhitelistEntry]

    enum CodingKeys: String, CodingKey {
        case enableHTTPS = "enable_https"
        case enablePING = "enable_ping"
        case enableSSH = "enable_ssh"
        case enableWhitelist = "enable_whitelist"
        case whitelist
    }
}

struct NetworkFirewallOpenPortRule: Decodable, Equatable, Hashable, Identifiable, Sendable {
    let id: NetworkFlexibleID
    let name: String?
    let glPrio: String?
    let src: String
    let proto: String
    let destPort: String
    let target: String
    let enabled: Bool

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case glPrio = "gl_prio"
        case src
        case proto
        case destPort = "dest_port"
        case target
        case enabled
    }

    init(
        id: NetworkFlexibleID,
        name: String? = nil,
        glPrio: String? = nil,
        src: String = "wan",
        proto: String = "tcp udp",
        destPort: String = "",
        target: String = "ACCEPT",
        enabled: Bool = true
    ) {
        self.id = id
        self.name = name
        self.glPrio = glPrio
        self.src = src
        self.proto = proto
        self.destPort = destPort
        self.target = target
        self.enabled = enabled
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(NetworkFlexibleID.self, forKey: .id)) ?? NetworkFlexibleID("")
        name = c.decodeNetworkLossyOptionalString(forKey: .name)
        glPrio = c.decodeNetworkLossyOptionalString(forKey: .glPrio)
        src = c.decodeNetworkLossyString(forKey: .src, default: "wan")
        proto = c.decodeNetworkLossyString(forKey: .proto, default: "tcp udp")
        destPort = c.decodeNetworkLossyString(forKey: .destPort)
        target = c.decodeNetworkLossyString(forKey: .target, default: "ACCEPT")
        enabled = c.decodeNetworkFlexibleBoolValue(forKey: .enabled, default: true)
    }

    var isSystemRule: Bool {
        if let glPrio, !glPrio.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return true
        }
        return (name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "").isEmpty
    }

    var displayName: String {
        let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !trimmed.isEmpty {
            return trimmed
        }
        if let glPrio, !glPrio.isEmpty {
            return "系统内置规则 (优先级 \(glPrio))"
        }
        return "系统规则"
    }
}

struct NetworkFirewallRuleListResponse: Decodable, Equatable, Sendable {
    let res: [NetworkFirewallOpenPortRule]

    enum CodingKeys: String, CodingKey {
        case res
    }

    init(res: [NetworkFirewallOpenPortRule] = []) {
        self.res = res
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        res = (try? c.decodeIfPresent([NetworkFirewallOpenPortRule].self, forKey: .res)) ?? []
    }
}

struct NetworkFirewallAddOpenPortParams: Encodable, Equatable, Sendable {
    let name: String
    let src: String
    let proto: String
    let destPort: String
    let target: String
    let enabled: Bool

    enum CodingKeys: String, CodingKey {
        case name
        case src
        case proto
        case destPort = "dest_port"
        case target
        case enabled
    }
}

struct NetworkFirewallSetOpenPortParams: Encodable, Equatable, Sendable {
    let id: NetworkFlexibleID
    let name: String
    let src: String
    let proto: String
    let destPort: String
    let target: String
    let enabled: Bool

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case src
        case proto
        case destPort = "dest_port"
        case target
        case enabled
    }
}

// MARK: - F2.10 Validation & Helpers

enum NetworkF210Validation {
    static let sessionTimeoutPresetsMinutes: [Int] = [1, 5, 10, 15, 30, 60, 180]
    static let randomMACPeriodPresetsDays: [Int] = [3, 7, 14, 30, 90]

    /// Exact browser-restricted port set from `gl-sdk4-ui-management-control.common.js.gz`.
    static let browserRestrictedPorts: Set<Int> = [
        1, 7, 9, 11, 13, 15, 17, 19, 20, 21, 22, 23, 25, 37, 42, 43, 53, 69, 77, 79,
        87, 95, 101, 102, 103, 104, 109, 110, 111, 113, 115, 117, 119, 123, 135, 137, 139, 143,
        161, 179, 389, 427, 465, 512, 513, 514, 515, 526, 530, 531, 532, 540, 548, 554, 556,
        563, 587, 601, 636, 989, 990, 993, 995, 1719, 1720, 1723, 2049, 3659, 4045, 5060, 5061,
        6000, 6566, 6665, 6666, 6667, 6668, 6669, 6697, 10080
    ]

    static func zoneDisplayTitle(_ zone: String) -> String {
        switch zone.lowercased() {
        case "lan": return "LAN"
        case "wan": return "WAN"
        case "guest": return "访客网络 (Guest)"
        case "iot": return "IoT 网络"
        case "wgclient": return "WireGuard 客户端"
        case "ovpnclient": return "OpenVPN 客户端"
        default: return zone.uppercased()
        }
    }

    /// Parses single port (`80`) or port range (`8000-8010`). Returns `(start, end)` inclusive.
    static func parsePortOrRange(_ raw: String) -> (start: Int, end: Int, isRange: Bool)? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let parts = trimmed.split(separator: "-", omittingEmptySubsequences: false)
        if parts.count == 1 {
            guard let port = Int(parts[0]),
                  parts[0].allSatisfy(\.isNumber),
                  NetworkValidation.isValidPort(port)
            else {
                return nil
            }
            return (port, port, false)
        }
        if parts.count == 2 {
            guard parts[0].allSatisfy(\.isNumber),
                  parts[1].allSatisfy(\.isNumber),
                  let start = Int(parts[0]),
                  let end = Int(parts[1]),
                  NetworkValidation.isValidPort(start),
                  NetworkValidation.isValidPort(end),
                  start < end
            else {
                return nil
            }
            return (start, end, true)
        }
        return nil
    }

    // MARK: Ethernet Port Validation

    static func validateEthernetPortSave(
        port: NetworkEthernetPortMerged,
        allPorts: [NetworkEthernetPortMerged],
        targetMode: NetworkEthernetPortMode,
        macMode: NetworkEthernetMACMode,
        cloneMAC: String,
        autoUpdateMAC: Bool,
        updateDays: Int,
        lanVLANMode: NetworkEthernetLANVLANMode,
        pvid: Int,
        trunkTags: [Int],
        supportsVLAN: Bool
    ) -> String? {
        if targetMode == .wan {
            let currentWANCount = allPorts.filter { $0.name != port.name && $0.isWANMode }.count
            if currentWANCount >= 2 {
                return "最多只能同时配置 2 个 WAN 端口。"
            }
            if !port.isUSBPort && port.macaddr != nil {
                switch macMode {
                case .default:
                    break
                case .clone:
                    if !NetworkValidation.isValidUnicastDeviceMAC(cloneMAC) {
                        return "克隆 MAC 地址格式无效或为组播/全零地址，请填写有效的单播 MAC（例如 AA:BB:CC:DD:EE:FF）。"
                    }
                case .random:
                    if autoUpdateMAC && !(1...180).contains(updateDays) {
                        return "随机 MAC 自动更新周期必须在 1 到 180 天之间。"
                    }
                }
            }
        } else if supportsVLAN {
            if lanVLANMode == .standard && pvid == 0 {
                return "仅在“多 VLAN 模式 (Multiple VLANs)”下允许将 PVID 设为 0（丢弃未标记数据包）。"
            }
            if lanVLANMode == .multipleVLANs {
                if trunkTags.isEmpty {
                    return "多 VLAN 模式下请至少选择一个允许通过的 Trunk VLAN 标签。"
                }
                if trunkTags.contains(pvid) {
                    return "Trunk VLAN 标签列表中不能包含当前 PVID (\(pvid))。"
                }
            }
        }
        return nil
    }

    // MARK: DMZ & Port Forwarding Validation

    static func validateDMZ(enabled: Bool, destIP: String, lanIP: String?) -> String? {
        guard enabled else { return nil }
        let trimmedIP = destIP.trimmingCharacters(in: .whitespacesAndNewlines)
        guard NetworkValidation.isValidIPv4(trimmedIP, disallowSpecial: true) else {
            return "请输入有效的 DMZ 主机 IPv4 地址。"
        }
        if let lanIP, !lanIP.isEmpty, trimmedIP == lanIP.trimmingCharacters(in: .whitespacesAndNewlines) {
            return "DMZ 主机 IP 不能与路由器 LAN IP (\(lanIP)) 相同。"
        }
        return nil
    }

    static func validateFirewallRuleName(_ name: String, required: Bool = false) -> String? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if required && trimmed.isEmpty {
            return "请输入规则名称。"
        }
        if trimmed.count > 32 {
            return "规则名称不能超过 32 个字符。"
        }
        if trimmed == "DMZ" {
            return "规则名称不能为保留名称 \"DMZ\"。"
        }
        if NetworkValidation.containsDisallowedCommonChar(trimmed) {
            return "规则名称不能包含特殊字符 % < > = ' ; # * / ~ $。"
        }
        return nil
    }

    static func validatePortForwardDraft(
        name: String,
        srcZone: String,
        srcDport: String,
        destZone: String,
        destIP: String,
        destPort: String
    ) -> String? {
        if let nameError = validateFirewallRuleName(name, required: false) {
            return nameError
        }
        if srcZone.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
            destZone.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "请选择外部区域与内部区域。"
        }
        guard let parsedSrc = parsePortOrRange(srcDport) else {
            return "外部端口格式无效，请输入 1~65535 的端口或起始-结束端口范围（例如 80 或 8000-8010）。"
        }
        if parsedSrc.isRange && (parsedSrc.end - parsedSrc.start) > 99 {
            return "外部端口范围跨度不能超过 99（最多包含 100 个端口）。"
        }
        let trimmedDestIP = destIP.trimmingCharacters(in: .whitespacesAndNewlines)
        guard NetworkValidation.isValidIPv4(trimmedDestIP, disallowSpecial: true) else {
            return "请输入有效的内部主机 IPv4 地址。"
        }
        guard let parsedDest = parsePortOrRange(destPort) else {
            return "内部端口格式无效，请输入 1~65535 的端口或端口范围。"
        }
        if parsedDest.isRange && (parsedDest.end - parsedDest.start) > 99 {
            return "内部端口范围跨度不能超过 99（最多包含 100 个端口）。"
        }
        if !parsedSrc.isRange && parsedDest.isRange {
            return "外部为单个端口时，内部端口不能设置为端口范围。"
        }
        if parsedSrc.isRange && parsedDest.isRange &&
            (parsedSrc.end - parsedSrc.start) != (parsedDest.end - parsedDest.start) {
            return "外部端口范围与内部端口范围的跨度必须一致。"
        }
        return nil
    }

    // MARK: ACL Validation

    static func sanitizeACLIPList(_ rawList: [String]) -> [String] {
        var seen: Set<String> = []
        var cleaned: [String] = []
        for item in rawList {
            let trimmed = item.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            if seen.insert(trimmed).inserted {
                cleaned.append(trimmed)
            }
        }
        return cleaned.isEmpty ? [""] : cleaned
    }

    static func isValidACLAddress(_ raw: String, family: NetworkACLFamily) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return true }
        switch family {
        case .ipv4:
            return NetworkValidation.isValidIPv4(trimmed, disallowSpecial: true) ||
                NetworkValidation.isValidIPv4CIDR(trimmed, disallowSpecial: false)
        case .ipv6:
            return NetworkValidation.isValidIPv6(trimmed) ||
                NetworkValidation.isValidIPv6CIDR(trimmed)
        case .ipv4AndIPv6:
            return NetworkValidation.isValidIPv4(trimmed, disallowSpecial: true) ||
                NetworkValidation.isValidIPv4CIDR(trimmed, disallowSpecial: false) ||
                NetworkValidation.isValidIPv6(trimmed) ||
                NetworkValidation.isValidIPv6CIDR(trimmed)
        }
    }

    static func validateACLDraft(
        name: String,
        family: NetworkACLFamily,
        proto: NetworkACLProtocol,
        srcZone: String,
        srcIPs: [String],
        srcPort: String,
        destZone: String,
        destIPs: [String],
        destPort: String,
        existingRules: [NetworkACLRuleItem],
        editingRuleID: NetworkFlexibleID?
    ) -> String? {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedName.isEmpty {
            return "请输入 ACL 规则名称。"
        }
        let byteCount = trimmedName.utf8.count
        if byteCount < 1 || byteCount > 32 {
            return "ACL 规则名称长度必须在 1 到 32 字节之间（当前 \(byteCount) 字节）。"
        }
        let duplicate = existingRules.contains { rule in
            if let editingRuleID, rule.id == editingRuleID {
                return false
            }
            return rule.name.trimmingCharacters(in: .whitespacesAndNewlines) == trimmedName
        }
        if duplicate {
            return "ACL 规则名称 \"\(trimmedName)\" 已存在，请使用唯一名称。"
        }
        if srcZone.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
            destZone.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "请选择源区域与目标区域。"
        }

        let sanitizedSrc = sanitizeACLIPList(srcIPs)
        if sanitizedSrc.count > 129 {
            return "源 IP 地址数量不能超过 129 条。"
        }
        for ip in sanitizedSrc where !ip.isEmpty {
            if !isValidACLAddress(ip, family: family) {
                return "源地址 \"\(ip)\" 与所选协议族 (\(family.title)) 不匹配或格式无效。"
            }
        }

        let sanitizedDest = sanitizeACLIPList(destIPs)
        if sanitizedDest.count > 129 {
            return "目标 IP 地址数量不能超过 129 条。"
        }
        for ip in sanitizedDest where !ip.isEmpty {
            if !isValidACLAddress(ip, family: family) {
                return "目标地址 \"\(ip)\" 与所选协议族 (\(family.title)) 不匹配或格式无效。"
            }
        }

        if proto.supportsPorts {
            let trimmedSrcPort = srcPort.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmedSrcPort.isEmpty && parsePortOrRange(trimmedSrcPort) == nil {
                return "源端口格式无效，请留空表示任意端口，或输入 1~65535 的端口/范围。"
            }
            let trimmedDestPort = destPort.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmedDestPort.isEmpty && parsePortOrRange(trimmedDestPort) == nil {
                return "目标端口格式无效，请留空表示任意端口，或输入 1~65535 的端口/范围。"
            }
        }
        return nil
    }

    // MARK: Management Control Validation

    static func validateLocalAccessPorts(
        httpPort: Int,
        httpsPort: Int,
        luciHTTPPort: Int,
        luciHTTPSPort: Int,
        sshPort: Int,
        sessionTimeoutMinutes: Int,
        isLuCIInstalled: Bool
    ) -> String? {
        let httpPorts: [(String, Int)] = isLuCIInstalled
            ? [
                ("管理后台 HTTP 端口", httpPort),
                ("管理后台 HTTPS 端口", httpsPort),
                ("LuCI HTTP 端口", luciHTTPPort),
                ("LuCI HTTPS 端口", luciHTTPSPort)
            ]
            : [
                ("管理后台 HTTP 端口", httpPort),
                ("管理后台 HTTPS 端口", httpsPort)
            ]

        for (label, port) in httpPorts {
            guard NetworkValidation.isValidPort(port) else {
                return "\(label)必须在 1 到 65535 之间。"
            }
            if browserRestrictedPorts.contains(port) {
                return "\(label) (\(port)) 为浏览器安全限制端口，请更换其他端口。"
            }
        }

        if !isLuCIInstalled {
            guard NetworkValidation.isValidPort(luciHTTPPort),
                  NetworkValidation.isValidPort(luciHTTPSPort)
            else {
                return "LuCI 端口必须在 1 到 65535 之间。"
            }
        }

        guard NetworkValidation.isValidPort(sshPort) else {
            return "SSH 端口必须在 1 到 65535 之间。"
        }

        let allFivePorts = [httpPort, httpsPort, luciHTTPPort, luciHTTPSPort, sshPort]
        if Set(allFivePorts).count != allFivePorts.count {
            return "管理后台 HTTP/HTTPS、LuCI HTTP/HTTPS 与 SSH 的 5 个端口必须互不相同。"
        }

        guard (1...180).contains(sessionTimeoutMinutes) else {
            return "会话超时时间必须在 1 到 180 分钟之间。"
        }
        return nil
    }

    static func validateWANWhitelistEntry(ipaddr: String, name: String) -> String? {
        let trimmedIP = ipaddr.trimmingCharacters(in: .whitespacesAndNewlines)
        guard NetworkValidation.isValidIPv4(trimmedIP, disallowSpecial: true) ||
                NetworkValidation.isValidIPv6(trimmedIP)
        else {
            return "请输入有效的 IPv4 或 IPv6 地址。"
        }
        if name.trimmingCharacters(in: .whitespacesAndNewlines).count > 64 {
            return "白名单备注名称不能超过 64 个字符。"
        }
        return nil
    }

    static func validateOpenPortDraft(name: String, destPort: String) -> String? {
        if let nameError = validateFirewallRuleName(name, required: false) {
            return nameError
        }
        guard NetworkValidation.isValidPort(destPort) else {
            return "开放端口必须为 1 到 65535 之间的单个端口号。"
        }
        return nil
    }

    /// Generates a locally-administered unicast MAC address (bit 0 = 0, bit 1 = 1, e.g. `x2:xx:...`).
    static func generateRandomUnicastMAC() -> String {
        let firstOctet = (UInt8.random(in: 0...255) & 0xFC) | 0x02
        let octets = [firstOctet] + (0..<5).map { _ in UInt8.random(in: 0...255) }
        return octets.map { String(format: "%02X", $0) }.joined(separator: ":")
    }
}

// MARK: - F2.10 Error Mapper

enum NetworkF210ErrorMapper {
    static func mapEthernetPortError(_ error: Error) -> String {
        guard let (code, _) = NetworkErrorMapper.extractRPCError(error) else {
            return error.localizedDescription
        }
        switch code {
        case -3:
            return "从 WAN 切换为 LAN 模式前，请先拔出网线 (-3)。"
        case -4:
            return "当前设备不支持此操作或该端口受限 (-4)。"
        case 20015003:
            return "不支持的端口或无效的端口名称 (20015003)。"
        case 20015004:
            return "该端口不支持所选工作模式 (20015004)。"
        case 20015005...20015012:
            return "VLAN 参数校验失败，请检查 VLAN 模式、PVID 与允许通过的 VLAN 标签 (\(code))。"
        case 20015013:
            return "WAN VLAN 配置与双 WAN 模式冲突 (20015013)。"
        case 20015014:
            return "已达到最大 WAN 端口数量限制（最多 2 个）(20015014)。"
        case 20015015:
            return "该端口不允许切换为 WAN 模式 (20015015)。"
        case 20015016:
            return "切换为 LAN 模式前，请先拔出该端口网线 (20015016)。"
        case 20015017:
            return "无效的 MAC 地址模式 (20015017)。"
        case 20015018:
            return "secondwan 端口已存在，无法重复配置为 secondwan (20015018)。"
        case 20014007:
            return "当前已开启 TAP-S2S 模式，端口配置不可修改 (20014007)。"
        default:
            return error.localizedDescription
        }
    }

    static func mapLocalAccessError(_ error: Error) -> String {
        guard let (code, message) = NetworkErrorMapper.extractRPCError(error) else {
            return error.localizedDescription
        }
        let lowered = message.lowercased()
        switch code {
        case -1:
            return "管理后台 HTTP 端口已被占用，请更换其他端口 (-1)。"
        case -2:
            return "管理后台 HTTPS 端口已被占用，请更换其他端口 (-2)。"
        case -3:
            if lowered.contains("ssh") {
                return "SSH 端口已被占用，请更换其他端口 (-3)。"
            }
            if lowered.contains("https") {
                return "LuCI HTTPS 端口已被占用，请更换其他端口 (-3)。"
            }
            return "LuCI HTTP 端口已被占用，请更换其他端口 (-3)。"
        case -4:
            return "启用 SSH 需要使用强密码，请先在系统设置中修改弱密码 (-4)。"
        default:
            return error.localizedDescription
        }
    }
}
