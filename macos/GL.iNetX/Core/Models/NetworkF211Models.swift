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
        return trimmed.isEmpty ? L10n.Network.Mode.unknownApp : trimmed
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
        case .native: return L10n.Network.Mode.native
        case .relay: return L10n.Network.Mode.passthrough
        case .nat6: return "NAT6"
        case .staticMode: return L10n.Network.Mode.staticIpv6
        }
    }

    var description: String {
        switch self {
        case .native: return L10n.Network.Mode.assignIpv6AddressesLanDevices
        case .relay: return L10n.Network.Mode.passthroughWanIpv6NeighborDiscovery
        case .nat6: return L10n.Network.Mode.assignPrivateIpv6PrefixLan
        case .staticMode: return L10n.Network.Mode.manuallySpecifyLanIpv6Prefix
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
        case .loading: return L10n.Network.Mode.detectingUpstreamNetworkEnvironment
        case .upstreamDHCPClosed: return L10n.Network.Mode.upstreamRouterDhcpIsDisabled
        case .upstreamPointsToEdgeRouter: return L10n.Network.Mode.upstreamDhcpGatewayPointsBypass
        case .upstreamDHCPActive: return L10n.Network.Mode.upstreamRouterDhcpServerDetected
        case .cableDisconnected: return L10n.Network.Mode.wanCableDisconnected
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
        case .auto: return L10n.Common.autoV2
        case .hardware: return L10n.Network.Mode.hardwareNat
        case .software: return L10n.Network.Mode.softwareNat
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
            reasons.append(L10n.Network.Mode.clientSpeedLimit)
        }
        if systemStatus?.isParentalControlRunning == true {
            reasons.append(L10n.Common.parentalControl)
        }
        if systemStatus?.system?.contentProtectionEnabled == true {
            reasons.append(L10n.Common.contentFiltering)
        }
        if systemStatus?.system?.flowStatisticsEnabled == true {
            reasons.append(L10n.Common.trafficStatistics)
        }
        if systemStatus?.qosEnable == true {
            reasons.append(L10n.Network.Mode.qosPriority)
        }
        if systemStatus?.sqmEnabled == true {
            reasons.append(L10n.Common.sqmQueueManagement)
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
        case .device: return L10n.Network.Mode.devicePriority
        case .app: return L10n.Network.Mode.appPriorityApplication
        case .advanced: return L10n.Network.Mode.advancedRules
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
        case .meeting: return L10n.Network.Mode.videoConferencingPriority
        case .gaming: return L10n.Network.Mode.gamingPriority
        case .web: return L10n.Network.Mode.webBrowsingPriority
        case .video: return L10n.Network.Mode.streamingVideoPriority
        case .custom: return L10n.Network.Mode.customPriority
        }
    }

    var subtitle: String {
        switch self {
        case .meeting: return L10n.Network.Mode.prioritizeOnlineMeetingsRemoteWork
        case .gaming: return L10n.Network.Mode.prioritizeLowLatencyPacketsOnline
        case .web: return L10n.Network.Mode.prioritizeWebBrowsingResponsiveness
        case .video: return L10n.Network.Mode.prioritizeHdStreamingMediaPlayback
        case .custom: return L10n.Network.Mode.manuallyAssign10AppCategories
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
        case .dangerousWebsite: return L10n.Network.Mode.highRiskWebsites
        case .education: return L10n.Network.Mode.onlineEducation
        case .meeting: return L10n.Network.Mode.videoConferencing
        case .work: return L10n.Common.officeCollaboration
        case .webpage: return L10n.Common.webBrowsing
        case .game: return L10n.Common.gamingEntertainment
        case .socialEntertainment: return L10n.Common.socialMedia
        case .shopping: return L10n.Common.onlineShopping
        case .advertisement: return L10n.Common.adTracking
        case .other: return L10n.Common.otherApps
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
        case .high: return L10n.Network.Mode.highPriority
        case .middle: return L10n.Network.Mode.mediumPriority
        case .low: return L10n.Network.Mode.lowPriority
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
        case .cake: return L10n.Network.Mode.cakeRecommended
        case .fqCodel: return "FQ_CoDel"
        }
    }

    var description: String {
        switch self {
        case .cake: return L10n.Network.Mode.supportsFlowIsolationAckFiltering
        case .fqCodel: return L10n.Network.Mode.classicLightweightFairQueuingAlgorithm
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
            return L10n.Network.Mode.responsive
        case "stable":
            return L10n.Network.Mode.stable
        case "variable":
            return L10n.Network.Mode.variable
        case "unstable":
            return L10n.Network.Mode.unstable
        case "failing":
            return L10n.Network.Mode.failing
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
            return L10n.Network.Mode.testing
        case "success":
            return L10n.Network.Mode.completed
        case "failed":
            return L10n.Network.Mode.testFailed
        case "idle", "":
            return L10n.Network.Mode.idle
        default:
            return state ?? L10n.Network.Mode.idle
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
        guard let score else { return L10n.Network.Mode.waitingToMeasure }
        if score >= 90 { return L10n.Network.Mode.rockSolid }
        if score >= 80 { return L10n.Network.Mode.healthy }
        if score >= 65 { return L10n.Network.Mode.fluctuating }
        if score >= 45 { return L10n.Network.Mode.degraded }
        return L10n.Network.Mode.critical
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
                return L10n.Network.Mode.staticLanIpv6MustValid
            }
            let parts = trimmedIP.split(separator: "/")
            guard parts.count == 2, let prefix = Int(parts[1]), (48...64).contains(prefix) else {
                return L10n.Network.Mode.staticLanIpv6PrefixLength
            }
        }
        if lanMode != .relay && !lanDNSMode {
            let trimmedDNS1 = lanDNS1.trimmingCharacters(in: .whitespacesAndNewlines)
            guard NetworkValidation.isValidIPv6(trimmedDNS1) else {
                return L10n.Network.Mode.manualIpv6Dns1Required
            }
            let trimmedDNS2 = lanDNS2.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmedDNS2.isEmpty && !NetworkValidation.isValidIPv6(trimmedDNS2) {
                return L10n.Network.Mode.manualIpv6Dns2Must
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
            return L10n.Network.Mode.enterValidBypassRouterStatic
        }
        let trimmedMask = netmask.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let cidr = NetworkValidation.cidrPrefix(fromNetmask: trimmedMask), cidr <= 30 else {
            return L10n.Network.Mode.invalidSubnetMaskPrefixLength
        }
        let trimmedGW = gateway.trimmingCharacters(in: .whitespacesAndNewlines)
        guard NetworkValidation.isValidIPv4(trimmedGW, disallowSpecial: true) else {
            return L10n.Network.Mode.enterValidUpstreamGatewayIpv4
        }
        let trimmedDNS1 = dns1.trimmingCharacters(in: .whitespacesAndNewlines)
        guard NetworkValidation.isValidIPv4(trimmedDNS1, disallowSpecial: true) else {
            return L10n.Network.Mode.dns1RequiredMustValid
        }
        let trimmedDNS2 = dns2.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedDNS2.isEmpty && !NetworkValidation.isValidIPv4(trimmedDNS2, disallowSpecial: true) {
            return L10n.Network.Mode.dns2MustValidIpv4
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
                return L10n.Network.Mode.uploadBandwidthMustBetween1
            }
            guard let downVal = Int(trimmedDown), (1...10_000).contains(downVal) else {
                return L10n.Network.Mode.downloadBandwidthMustBetween1
            }
        }
        if macs.count > 10 {
            return L10n.Network.Mode.up10HighPriorityDevices(macs.count)
        }
        if advancedRules.count > 10 {
            return L10n.Network.Mode.up10AdvancedQosRules(advancedRules.count)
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
            return L10n.Network.Mode.pleaseEnterARuleName
        }
        if trimmedName.utf8.count > 64 {
            return L10n.Network.Mode.ruleNameCannotExceed64(trimmedName.utf8.count)
        }
        for (idx, rule) in existingRules.enumerated() {
            if let editingIndex, idx == editingIndex { continue }
            if rule.ruleName.trimmingCharacters(in: .whitespacesAndNewlines) == trimmedName {
                return L10n.Network.Mode.ruleNameAlreadyExists(trimmedName)
            }
        }
        guard ["tcp", "udp", "tcp udp"].contains(proto) else {
            return L10n.Network.Mode.invalidProtocolOnlyTcpUdp
        }
        let trimmedSrc = srcIP.trimmingCharacters(in: .whitespacesAndNewlines)
        let validSrc = trimmedSrc == "0.0.0.0/0"
            || NetworkValidation.isValidIPv4(trimmedSrc, disallowSpecial: true)
            || NetworkValidation.isValidIPv4CIDR(trimmedSrc, disallowSpecial: true)
        guard validSrc else {
            return L10n.Network.Mode.invalidSourceAddressSelectAny
        }
        let trimmedPort = destPort.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedPort.isEmpty && NetworkF210Validation.parsePortOrRange(trimmedPort) == nil {
            return L10n.Network.Mode.invalidDestinationPortFormatLeave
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
                return L10n.Network.Mode.sqmUploadBandwidthMustBetween
            }
            guard let downVal = Int(trimmedDown), (1...10_000).contains(downVal) else {
                return L10n.Network.Mode.sqmDownloadBandwidthMustBetween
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
                return L10n.Network.Mode.numberProbeTargetIpsReflectors
            }
            for ip in reflectorList {
                guard NetworkValidation.isValidIPv4(ip, disallowSpecial: true) else {
                    return L10n.Network.Mode.invalidProbeTargetIpFormat(ip)
                }
            }
            guard let pingInterval = Double(pingIntervalRaw.trimmingCharacters(in: .whitespacesAndNewlines)),
                  pingInterval.isFinite,
                  pingInterval > 0
            else {
                return L10n.Network.Mode.pingIntervalMustGreaterThan
            }
            guard let noPingers = Int(noPingersRaw.trimmingCharacters(in: .whitespacesAndNewlines)),
                  (1...9).contains(noPingers),
                  noPingers <= reflectorList.count
            else {
                return L10n.Network.Mode.concurrentProbesMustBetween1(reflectorList.count)
            }
            let minBandwidth = min(parsedUpload ?? 0, parsedDownload ?? 0)
            let maxActiveThr = 250 * minBandwidth
            guard minBandwidth >= 1,
                  let activeThr = Int(activeThrRaw.trimmingCharacters(in: .whitespacesAndNewlines)),
                  (1...maxActiveThr).contains(activeThr)
            else {
                return L10n.Network.Mode.activeThresholdMustIntegerBetween(max(1, maxActiveThr))
            }
            guard let dlDelay = Int(dlDelayThrRaw.trimmingCharacters(in: .whitespacesAndNewlines)), dlDelay >= 1 else {
                return L10n.Network.Mode.downlinkLatencyThresholdMustPositive
            }
            guard let ulDelay = Int(ulDelayThrRaw.trimmingCharacters(in: .whitespacesAndNewlines)), ulDelay >= 1 else {
                return L10n.Network.Mode.uplinkLatencyThresholdMustPositive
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
            return L10n.Network.Mode.invalidConnectivityProbeDomainMust
        }
        let trimmedDNS = dnsProbeDomain.trimmingCharacters(in: .whitespacesAndNewlines)
        guard NetworkValidation.isValidProbeDomain(trimmedDNS) else {
            return L10n.Network.Mode.invalidDnsProbeDomainMust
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
            return L10n.Network.Mode.disableParentalControlsQosDpi
        default:
            return error.localizedDescription
        }
    }

    static func mapDPIEnableStatus(_ status: Int) -> String {
        switch status {
        case 0:
            return L10n.Network.Mode.dpiBaseServiceActivated
        case -1, -2, -7:
            return L10n.Network.Mode.dpiBaseServiceActivationRequest(status)
        case -3:
            return L10n.Network.Mode.failedActivateDpiServiceHttp
        case -4:
            return L10n.Network.Mode.failedActivateDpiServiceFailed
        case -5:
            return L10n.Network.Mode.failedActivateDpiServiceMissingValid
        case -8:
            return L10n.Network.Mode.failedActivateDpiServiceMissing
        case -9:
            return L10n.Network.Mode.failedActivateDpiServiceResponse
        case -10:
            return L10n.Network.Mode.failedActivateDpiServiceNetwork
        default:
            return L10n.Network.Mode.failedActivateDpiServiceStatus(status)
        }
    }
}
