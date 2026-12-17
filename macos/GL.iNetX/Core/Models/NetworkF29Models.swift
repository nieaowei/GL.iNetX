import Foundation

// MARK: - F2.9.1 LAN / DHCP / VLAN Models (`vlan_subnet.*`, `network.get_recommended_ip`)

enum NetworkWANAccessMode: Int, Codable, CaseIterable, Identifiable, Sendable {
    case unrestricted = 0
    case blockWANSubnet = 1
    case blockInternet = 2

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .unrestricted: return L10n.Network.Mode.unlimited
        case .blockWANSubnet: return L10n.Network.Mode.blockWanSubnetAccess
        case .blockInternet: return L10n.Network.Mode.blockInternetAccess
        }
    }
}

struct NetworkVLANInterface: Codable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { "\(name)-\(connType ?? "")-\(portGroup ?? "")-\(portIndex?.value ?? "")" }

    let name: String
    let connType: String?
    let state: String?
    let portGroup: String?
    let portIndex: NetworkFlexibleString?

    enum CodingKeys: String, CodingKey {
        case name
        case connType = "conn_type"
        case state
        case portGroup = "port_group"
        case portIndex = "port_index"
    }

    init(
        name: String,
        connType: String? = nil,
        state: String? = nil,
        portGroup: String? = nil,
        portIndex: NetworkFlexibleString? = nil
    ) {
        self.name = name
        self.connType = connType
        self.state = state
        self.portGroup = portGroup
        self.portIndex = portIndex
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = c.decodeNetworkLossyString(forKey: .name)
        connType = c.decodeNetworkLossyOptionalString(forKey: .connType)
        state = c.decodeNetworkLossyOptionalString(forKey: .state)
        portGroup = c.decodeNetworkLossyOptionalString(forKey: .portGroup)
        portIndex = try? c.decodeIfPresent(NetworkFlexibleString.self, forKey: .portIndex)
    }

    var isUp: Bool {
        state?.lowercased() == "up"
    }
}

struct NetworkVLANPortBinding: Codable, Equatable, Hashable, Sendable {
    let vlanID: Int
    let bindPorts: [String]

    enum CodingKeys: String, CodingKey {
        case vlanID = "vlan_id"
        case bindPorts = "bind_ports"
    }

    init(vlanID: Int, bindPorts: [String] = []) {
        self.vlanID = vlanID
        self.bindPorts = bindPorts
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        vlanID = c.decodeNetworkLossyInt(forKey: .vlanID, default: 0)
        bindPorts = (try? c.decodeIfPresent([String].self, forKey: .bindPorts)) ?? []
    }
}

struct NetworkVLANBindablePort: Codable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { name }

    let name: String
    let silk: String

    enum CodingKeys: String, CodingKey {
        case name
        case silk
    }

    init(name: String, silk: String) {
        self.name = name
        self.silk = silk
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = c.decodeNetworkLossyString(forKey: .name)
        silk = c.decodeNetworkLossyString(forKey: .silk, default: name)
    }
}

struct NetworkVLANSubnet: Codable, Equatable, Hashable, Identifiable, Sendable {
    static let fixedNames: [String] = ["main", "guest", "iot"]

    var id: String { "\(vlanID)-\(displayName)" }

    let displayName: String
    let name: String
    let network: String?
    let ip: String
    let gateway: String
    let netmask: String
    let vlanID: Int
    let enabled: Bool
    let dhcpEnable: Bool
    let dhcpStart: Int?
    let dhcpLimit: Int?
    let dhcpStartIP: String
    let dhcpEndIP: String
    let leasetime: String
    let isolate: Bool
    let dns: [String]
    let lpr: [String]
    let wanAccessMode: NetworkWANAccessMode
    let transferEnable: Int
    let ifaces: [NetworkVLANInterface]
    var bindPorts: [String]

    enum CodingKeys: String, CodingKey {
        case displayName = "display_name"
        case name
        case network
        case ip
        case gateway
        case netmask
        case vlanID = "vlan_id"
        case enabled
        case dhcpEnable = "dhcp_enable"
        case dhcpStart = "dhcp_start"
        case dhcpLimit = "dhcp_limit"
        case dhcpStartIP = "dhcp_start_ip"
        case dhcpEndIP = "dhcp_end_ip"
        case leasetime
        case isolate
        case dns
        case lpr
        case wanAccessMode = "wan_access_mode"
        case transferEnable = "transfer_enable"
        case ifaces
        case bindPorts = "bind_ports"
    }

    init(
        displayName: String,
        name: String? = nil,
        network: String? = nil,
        ip: String,
        gateway: String = "",
        netmask: String = "255.255.255.0",
        vlanID: Int,
        enabled: Bool = true,
        dhcpEnable: Bool = true,
        dhcpStart: Int? = nil,
        dhcpLimit: Int? = nil,
        dhcpStartIP: String = "",
        dhcpEndIP: String = "",
        leasetime: String = "12h",
        isolate: Bool = false,
        dns: [String] = [],
        lpr: [String] = [],
        wanAccessMode: NetworkWANAccessMode = .unrestricted,
        transferEnable: Int = 0,
        ifaces: [NetworkVLANInterface] = [],
        bindPorts: [String] = []
    ) {
        self.displayName = displayName
        self.name = name ?? displayName
        self.network = network
        self.ip = ip
        self.gateway = gateway
        self.netmask = netmask
        self.vlanID = vlanID
        self.enabled = enabled
        self.dhcpEnable = dhcpEnable
        self.dhcpStart = dhcpStart
        self.dhcpLimit = dhcpLimit
        self.dhcpStartIP = dhcpStartIP
        self.dhcpEndIP = dhcpEndIP
        self.leasetime = leasetime
        self.isolate = isolate
        self.dns = dns
        self.lpr = lpr
        self.wanAccessMode = wanAccessMode
        self.transferEnable = transferEnable
        self.ifaces = ifaces
        self.bindPorts = bindPorts
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let rawDisplayName = c.decodeNetworkLossyOptionalString(forKey: .displayName)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let rawName = c.decodeNetworkLossyOptionalString(forKey: .name)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedDisplayName = (rawDisplayName?.isEmpty == false ? rawDisplayName : rawName) ?? ""
        displayName = resolvedDisplayName
        name = (rawName?.isEmpty == false ? rawName : resolvedDisplayName) ?? resolvedDisplayName
        network = c.decodeNetworkLossyOptionalString(forKey: .network)
        ip = c.decodeNetworkLossyString(forKey: .ip)
        gateway = c.decodeNetworkLossyString(forKey: .gateway)
        netmask = c.decodeNetworkLossyString(forKey: .netmask, default: "255.255.255.0")
        vlanID = c.decodeNetworkLossyInt(forKey: .vlanID, default: 1)
        enabled = c.decodeNetworkFlexibleBoolValue(forKey: .enabled, default: true)
        dhcpEnable = c.decodeNetworkFlexibleBoolValue(forKey: .dhcpEnable, default: true)
        dhcpStart = c.decodeNetworkLossyOptionalInt(forKey: .dhcpStart)
        dhcpLimit = c.decodeNetworkLossyOptionalInt(forKey: .dhcpLimit)
        dhcpStartIP = c.decodeNetworkLossyString(forKey: .dhcpStartIP)
        dhcpEndIP = c.decodeNetworkLossyString(forKey: .dhcpEndIP)
        leasetime = c.decodeNetworkLossyString(forKey: .leasetime, default: "12h")
        isolate = c.decodeNetworkFlexibleBoolValue(forKey: .isolate, default: false)
        dns = (try? c.decodeIfPresent([String].self, forKey: .dns)) ?? []
        lpr = (try? c.decodeIfPresent([String].self, forKey: .lpr)) ?? []
        let rawWANMode = c.decodeNetworkLossyInt(forKey: .wanAccessMode, default: 0)
        wanAccessMode = NetworkWANAccessMode(rawValue: rawWANMode) ?? .unrestricted
        transferEnable = c.decodeNetworkLossyInt(forKey: .transferEnable, default: 0)
        ifaces = (try? c.decodeIfPresent([NetworkVLANInterface].self, forKey: .ifaces)) ?? []
        bindPorts = (try? c.decodeIfPresent([String].self, forKey: .bindPorts)) ?? []
    }

    var isFixedSubnet: Bool {
        Self.fixedNames.contains(displayName)
    }

    var isMain: Bool {
        displayName == "main"
    }

    var isGuestOrIoT: Bool {
        displayName == "guest" || displayName == "iot"
    }

    var localizedTitle: String {
        switch displayName {
        case "main": return L10n.Network.Mode.mainNetwork
        case "guest": return L10n.Network.Mode.guestNetwork
        case "iot": return L10n.Common.iotNetwork
        default: return displayName.isEmpty ? "VLAN \(vlanID)" : displayName
        }
    }

    var dhcpRangeDisplay: String {
        let start = dhcpStartIP.trimmingCharacters(in: .whitespacesAndNewlines)
        let end = dhcpEndIP.trimmingCharacters(in: .whitespacesAndNewlines)
        if start.isEmpty && end.isEmpty { return "--" }
        if start.isEmpty { return end }
        if end.isEmpty { return start }
        return "\(start) ~ \(end)"
    }
}

struct NetworkVLANSubnetsResponse: Decodable, Equatable, Sendable {
    let subnets: [NetworkVLANSubnet]
    let vlanPortBindings: [NetworkVLANPortBinding]
    let bindablePorts: [NetworkVLANBindablePort]

    enum CodingKeys: String, CodingKey {
        case subnets
        case vlanPortBindings = "vlan_port_bindings"
        case bindablePorts = "bindable_ports"
    }

    init(
        subnets: [NetworkVLANSubnet] = [],
        vlanPortBindings: [NetworkVLANPortBinding] = [],
        bindablePorts: [NetworkVLANBindablePort] = []
    ) {
        self.vlanPortBindings = vlanPortBindings
        self.bindablePorts = bindablePorts
        self.subnets = Self.normalizeAndJoin(subnets: subnets, bindings: vlanPortBindings)
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let rawSubnets = (try? c.decodeIfPresent([NetworkVLANSubnet].self, forKey: .subnets)) ?? []
        let rawBindings = (try? c.decodeIfPresent([NetworkVLANPortBinding].self, forKey: .vlanPortBindings)) ?? []
        let rawBindable = (try? c.decodeIfPresent([NetworkVLANBindablePort].self, forKey: .bindablePorts)) ?? []

        self.vlanPortBindings = rawBindings
        self.bindablePorts = rawBindable
        self.subnets = Self.normalizeAndJoin(subnets: rawSubnets, bindings: rawBindings)
    }

    private static func normalizeAndJoin(
        subnets: [NetworkVLANSubnet],
        bindings: [NetworkVLANPortBinding]
    ) -> [NetworkVLANSubnet] {
        var bindingMap: [Int: [String]] = [:]
        for binding in bindings {
            bindingMap[binding.vlanID] = binding.bindPorts
        }
        let merged: [NetworkVLANSubnet] = subnets.map { subnet in
            var copy = subnet
            if let ports = bindingMap[subnet.vlanID] {
                copy.bindPorts = ports
            }
            return copy
        }
        let fixed = merged.filter(\.isFixedSubnet)
        let custom = merged.filter { !$0.isFixedSubnet }.sorted { $0.vlanID < $1.vlanID }
        return fixed + custom
    }
}

struct NetworkRecommendedIPResponse: Decodable, Equatable, Sendable {
    let ip: String
}

struct NetworkWANInfoEntry: Decodable, Equatable, Hashable, Sendable {
    let broadcast: String?
    let network: String?
    let netmask: String?
    let prefix: Int?
    let ipaddr: String?

    enum CodingKeys: String, CodingKey {
        case broadcast
        case network
        case netmask
        case prefix
        case ipaddr
    }

    init(
        broadcast: String? = nil,
        network: String? = nil,
        netmask: String? = nil,
        prefix: Int? = nil,
        ipaddr: String? = nil
    ) {
        self.broadcast = broadcast
        self.network = network
        self.netmask = netmask
        self.prefix = prefix
        self.ipaddr = ipaddr
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        broadcast = c.decodeNetworkLossyOptionalString(forKey: .broadcast)
        network = c.decodeNetworkLossyOptionalString(forKey: .network)
        netmask = c.decodeNetworkLossyOptionalString(forKey: .netmask)
        prefix = c.decodeNetworkLossyOptionalInt(forKey: .prefix)
        ipaddr = c.decodeNetworkLossyOptionalString(forKey: .ipaddr)
    }
}

struct NetworkWANInfoItem: Decodable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { interface }

    let interface: String
    let info: NetworkWANInfoEntry?

    enum CodingKeys: String, CodingKey {
        case interface
        case info
    }

    init(interface: String, info: NetworkWANInfoEntry? = nil) {
        self.interface = interface
        self.info = info
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        interface = c.decodeNetworkLossyString(forKey: .interface)
        info = try? c.decodeIfPresent(EmptyArrayOrObject<NetworkWANInfoEntry>.self, forKey: .info)?.value
    }

    var cidrSummary: String? {
        guard let network = info?.network, !network.isEmpty,
              let prefix = info?.prefix
        else {
            return nil
        }
        return "\(network)/\(prefix)"
    }
}

struct NetworkWANInfoResponse: Decodable, Equatable, Sendable {
    let wanInfo: [NetworkWANInfoItem]

    enum CodingKeys: String, CodingKey {
        case wanInfo = "wan_info"
    }

    init(wanInfo: [NetworkWANInfoItem] = []) {
        self.wanInfo = wanInfo
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        wanInfo = (try? c.decodeIfPresent([NetworkWANInfoItem].self, forKey: .wanInfo)) ?? []
    }

    var summaryText: String {
        var seen: Set<String> = []
        let cidrs = wanInfo.compactMap(\.cidrSummary).filter { seen.insert($0).inserted }
        return cidrs.joined(separator: ", ")
    }
}

// MARK: - VLAN Mutation Payloads

struct NetworkSetFixedSubnetParams: Encodable, Equatable, Sendable {
    let displayName: String
    let ip: String
    let gateway: String
    let netmask: String
    let dhcpEnable: Bool
    let leasetime: String
    let isolate: Bool
    let dns: [String]
    let lpr: [String]
    let dhcpStartIP: String
    let dhcpEndIP: String
    let bindPorts: [String]
    // Sent ONLY for "guest" or "iot"
    let enabled: Bool?
    let vlanID: Int?
    let transferEnable: Int?
    let wanAccessMode: Int?

    enum CodingKeys: String, CodingKey {
        case displayName = "display_name"
        case ip
        case gateway
        case netmask
        case dhcpEnable = "dhcp_enable"
        case leasetime
        case isolate
        case dns
        case lpr
        case dhcpStartIP = "dhcp_start_ip"
        case dhcpEndIP = "dhcp_end_ip"
        case bindPorts = "bind_ports"
        case enabled
        case vlanID = "vlan_id"
        case transferEnable = "transfer_enable"
        case wanAccessMode = "wan_access_mode"
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(displayName, forKey: .displayName)
        try c.encode(ip, forKey: .ip)
        try c.encode(gateway, forKey: .gateway)
        try c.encode(netmask, forKey: .netmask)
        try c.encode(dhcpEnable, forKey: .dhcpEnable)
        try c.encode(leasetime, forKey: .leasetime)
        try c.encode(isolate, forKey: .isolate)
        try c.encode(dns, forKey: .dns)
        try c.encode(lpr, forKey: .lpr)
        try c.encode(dhcpStartIP, forKey: .dhcpStartIP)
        try c.encode(dhcpEndIP, forKey: .dhcpEndIP)
        try c.encode(bindPorts, forKey: .bindPorts)

        if displayName != "main" {
            try c.encode(enabled ?? true, forKey: .enabled)
            if let vlanID {
                try c.encode(vlanID, forKey: .vlanID)
            }
            try c.encode(transferEnable ?? 0, forKey: .transferEnable)
            try c.encode(wanAccessMode ?? 0, forKey: .wanAccessMode)
        }
    }
}

struct NetworkAddCustomSubnetParams: Encodable, Equatable, Sendable {
    let name: String
    let ip: String
    let gateway: String
    let netmask: String
    let vlanID: Int
    let wanAccessMode: Int
    let dhcpEnable: Bool
    let leasetime: String
    let isolate: Bool
    let dns: [String]
    let lpr: [String]
    let transferEnable: Int
    let dhcpStartIP: String
    let dhcpEndIP: String
    let bindPorts: [String]

    enum CodingKeys: String, CodingKey {
        case name
        case ip
        case gateway
        case netmask
        case vlanID = "vlan_id"
        case wanAccessMode = "wan_access_mode"
        case dhcpEnable = "dhcp_enable"
        case leasetime
        case isolate
        case dns
        case lpr
        case transferEnable = "transfer_enable"
        case dhcpStartIP = "dhcp_start_ip"
        case dhcpEndIP = "dhcp_end_ip"
        case bindPorts = "bind_ports"
    }
}

struct NetworkUpdateCustomSubnetParams: Encodable, Equatable, Sendable {
    let name: String
    let displayName: String
    let ip: String
    let gateway: String
    let netmask: String
    let vlanID: Int
    let wanAccessMode: Int
    let dhcpEnable: Bool
    let leasetime: String
    let isolate: Bool
    let dns: [String]
    let lpr: [String]
    let transferEnable: Int
    let dhcpStartIP: String
    let dhcpEndIP: String
    let bindPorts: [String]

    enum CodingKeys: String, CodingKey {
        case name
        case displayName = "display_name"
        case ip
        case gateway
        case netmask
        case vlanID = "vlan_id"
        case wanAccessMode = "wan_access_mode"
        case dhcpEnable = "dhcp_enable"
        case leasetime
        case isolate
        case dns
        case lpr
        case transferEnable = "transfer_enable"
        case dhcpStartIP = "dhcp_start_ip"
        case dhcpEndIP = "dhcp_end_ip"
        case bindPorts = "bind_ports"
    }
}

struct NetworkRemoveCustomSubnetParams: Encodable, Equatable, Sendable {
    let name: String
}

// MARK: - Static IP Reservations (`vlan_subnet.*_static_bind`)

struct NetworkVLANStaticBindEntry: Codable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { "\(normalizedMAC)-\(ip)" }

    let mac: String
    let ip: String
    let hostname: String?
    let name: String?

    var normalizedMAC: String {
        NetworkValidation.normalizeMAC(mac) ?? mac.uppercased()
    }
}

struct NetworkVLANStaticBindListResponse: Decodable, Equatable, Sendable {
    let staticBindList: [NetworkVLANStaticBindEntry]

    enum CodingKeys: String, CodingKey {
        case staticBindList = "static_bind_list"
    }

    init(staticBindList: [NetworkVLANStaticBindEntry] = []) {
        self.staticBindList = staticBindList
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        staticBindList = (try? c.decodeIfPresent([NetworkVLANStaticBindEntry].self, forKey: .staticBindList)) ?? []
    }
}

/// Resilient decoder for `lan.get_config` on non-VLAN routers so Static IP Reservations
/// can still validate the main LAN gateway IP and subnet mask.
struct NetworkLANMainConfigResponse: Decodable, Equatable, Sendable {
    struct Entry: Decodable, Equatable, Sendable {
        let type: String?
        let ip: String
        let netmask: String

        enum CodingKeys: String, CodingKey {
            case type
            case ip
            case mask
            case netmask
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            type = try? c.decodeIfPresent(String.self, forKey: .type)
            ip = (try? c.decodeIfPresent(String.self, forKey: .ip)) ?? ""
            netmask = (try? c.decodeIfPresent(String.self, forKey: .netmask))
                ?? (try? c.decodeIfPresent(String.self, forKey: .mask))
                ?? ""
        }
    }

    let ip: String?
    let netmask: String?

    enum CodingKeys: String, CodingKey {
        case res
        case ip
        case mask
        case netmask
    }

    init(ip: String? = nil, netmask: String? = nil) {
        self.ip = ip
        self.netmask = netmask
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if let entries = try? c.decodeIfPresent([Entry].self, forKey: .res), !entries.isEmpty {
            let main = entries.first { ($0.type ?? "").lowercased() == "lan" } ?? entries.first
            let resolvedIP = main?.ip.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let resolvedMask = main?.netmask.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            self.ip = resolvedIP.isEmpty ? nil : resolvedIP
            self.netmask = resolvedMask.isEmpty ? nil : resolvedMask
            return
        }
        let rawIP = (try? c.decodeIfPresent(String.self, forKey: .ip))?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let rawMask = ((try? c.decodeIfPresent(String.self, forKey: .netmask))
            ?? (try? c.decodeIfPresent(String.self, forKey: .mask)))?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        self.ip = rawIP.isEmpty ? nil : rawIP
        self.netmask = rawMask.isEmpty ? nil : rawMask
    }
}

struct NetworkVLANAddStaticBindParams: Encodable, Equatable, Sendable {
    let mac: String
    let ip: String
    let hostname: String
    let name: String
    let displayName: String

    enum CodingKeys: String, CodingKey {
        case mac
        case ip
        case hostname
        case name
        case displayName = "display_name"
    }
}

struct NetworkVLANSetStaticBindParams: Encodable, Equatable, Sendable {
    let mac: String
    let ip: String
    let hostname: String
    let name: String
    let displayName: String

    enum CodingKeys: String, CodingKey {
        case mac
        case ip
        case hostname
        case name
        case displayName = "display_name"
    }
}

struct NetworkVLANRemoveStaticBindParams: Encodable, Equatable, Sendable {
    let mode: Int
    let displayName: String
    let mac: String?

    enum CodingKeys: String, CodingKey {
        case mode
        case displayName = "display_name"
        case mac
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(mode, forKey: .mode)
        try c.encode(displayName, forKey: .displayName)
        if let mac {
            try c.encode(mac, forKey: .mac)
        }
    }
}

// MARK: - VLAN Helpers & Validators

enum NetworkVLANHelpers {
    static let leasePresetsMinutes: [Int] = [2, 30, 120, 720, 1440, 2880]
    static let minLeaseMinutes = 2
    static let maxLeaseMinutes = 71_582_788

    static let netmaskPresets: [(label: String, mask: String)] = [
        ("255.255.255.0 (/24)", "255.255.255.0"),
        ("255.255.0.0 (/16)", "255.255.0.0"),
        ("255.0.0.0 (/8)", "255.0.0.0")
    ]

    static func leaseMinutes(fromWire raw: String) -> Int {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return 720 }
        if trimmed.hasSuffix("h"), let hours = Int(trimmed.dropLast()), hours > 0 {
            return min(maxLeaseMinutes, max(minLeaseMinutes, hours * 60))
        }
        if trimmed.hasSuffix("m"), let mins = Int(trimmed.dropLast()), mins > 0 {
            return min(maxLeaseMinutes, max(minLeaseMinutes, mins))
        }
        if trimmed.hasSuffix("d"), let days = Int(trimmed.dropLast()), days > 0 {
            return min(maxLeaseMinutes, max(minLeaseMinutes, days * 1440))
        }
        if let mins = Int(trimmed), mins > 0 {
            return min(maxLeaseMinutes, max(minLeaseMinutes, mins))
        }
        return 720
    }

    static func wireLeaseTime(fromMinutes minutes: Int) -> String {
        let clamped = min(maxLeaseMinutes, max(minLeaseMinutes, minutes))
        if clamped >= 60 {
            return "\(clamped / 60)h"
        }
        return "\(clamped)m"
    }

    static func leaseLabel(forMinutes minutes: Int) -> String {
        if minutes >= 1440 && minutes % 1440 == 0 {
            return L10n.Network.Mode.minD(minutes, minutes / 1440)
        }
        if minutes >= 60 && minutes % 60 == 0 {
            return L10n.Network.Mode.minH(minutes, minutes / 60)
        }
        return L10n.Common.min(minutes)
    }

    /// Matches WebUI `computeDhcpPoolFromIp` in `gl-sdk4-ui-vlan.common.js.gz`.
    static func computeDHCPPool(ip: String, netmask: String) -> (startIP: String, endIP: String)? {
        guard let ipVal = NetworkValidation.ipv4UInt32(ip),
              let block = NetworkValidation.ipv4Range(ip: ip, netmask: netmask)
        else {
            return nil
        }

        let octets = ip.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: ".")
        if octets.count == 4 {
            let candidate100 = "\(octets[0]).\(octets[1]).\(octets[2]).100"
            if let startVal = NetworkValidation.ipv4UInt32(candidate100),
               startVal >= block.firstHost && startVal <= block.lastHost {
                let endVal = startVal + 149
                if endVal <= block.lastHost {
                    return (candidate100, NetworkValidation.uint32ToIPv4(endVal))
                }
            }
        }

        let nextIP = ipVal + 1
        if nextIP <= block.lastHost {
            let endVal = min(block.lastHost, nextIP + 149)
            if nextIP < endVal {
                return (NetworkValidation.uint32ToIPv4(nextIP), NetworkValidation.uint32ToIPv4(endVal))
            }
        }

        let endVal = block.lastHost
        let startVal = endVal >= block.firstHost + 149 ? endVal - 149 : block.firstHost
        guard startVal < endVal else { return nil }
        return (NetworkValidation.uint32ToIPv4(startVal), NetworkValidation.uint32ToIPv4(endVal))
    }

    static func is10_0_0_x(_ ip: String) -> Bool {
        let parts = ip.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: ".").compactMap { Int($0) }
        guard parts.count == 4 else { return false }
        return parts[0] == 10 && parts[1] == 0 && parts[2] == 0
    }

    static func validateNetmask(_ mask: String, forIP ip: String) -> String? {
        let trimmedMask = mask.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedIP = ip.trimmingCharacters(in: .whitespacesAndNewlines)
        guard NetworkValidation.isValidNetmask(trimmedMask),
              let cidr = NetworkValidation.cidrPrefix(fromNetmask: trimmedMask)
        else {
            return L10n.Common.invalidSubnetMaskFormat
        }
        guard (8...30).contains(cidr) else {
            return L10n.Network.Mode.subnetMaskPrefixLengthMust(cidr)
        }
        if cidr == 8 && !is10_0_0_x(trimmedIP) {
            return L10n.Network.Mode.n8255000
        }
        if trimmedIP.hasPrefix("192.") && cidr < 16 {
            return L10n.Network.Mode.subnetMask192168X
        }
        if trimmedIP.hasPrefix("172.") && cidr < 12 {
            return L10n.Network.Mode.subnetMask1721631
        }
        return nil
    }

    static func validateSubnetDraft(
        isCustom: Bool,
        isMain: Bool,
        supportsVLAN: Bool,
        displayName: String,
        ip: String,
        netmask: String,
        vlanID: Int,
        dhcpEnable: Bool,
        dhcpStartIP: String,
        dhcpEndIP: String,
        leaseMinutes: Int,
        gateway: String,
        dns1: String,
        dns2: String,
        lprList: [String],
        existingSubnets: [NetworkVLANSubnet],
        editingOriginalVLANID: Int?
    ) -> String? {
        let trimmedName = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        if isCustom {
            if trimmedName.isEmpty {
                return L10n.Network.Mode.enterCustomSubnetName
            }
            if trimmedName.count > 32 {
                return L10n.Network.Mode.subnetNameCannotExceed32
            }
            let duplicateName = existingSubnets.contains { peer in
                if let editingOriginalVLANID, peer.vlanID == editingOriginalVLANID {
                    return false
                }
                return peer.displayName.trimmingCharacters(in: .whitespacesAndNewlines) == trimmedName
            }
            if duplicateName {
                return L10n.Network.Mode.subnetNameAlreadyExists(trimmedName)
            }
        }

        let trimmedIP = ip.trimmingCharacters(in: .whitespacesAndNewlines)
        guard NetworkValidation.isPrivateGatewayIPv4(trimmedIP) else {
            return L10n.Network.Mode.enterValidPrivateIpv4Address
        }

        let trimmedMask = netmask.trimmingCharacters(in: .whitespacesAndNewlines)
        if let maskErr = validateNetmask(trimmedMask, forIP: trimmedIP) {
            return maskErr
        }

        for peer in existingSubnets {
            if let editingOriginalVLANID, peer.vlanID == editingOriginalVLANID {
                continue
            }
            if peer.ip.trimmingCharacters(in: .whitespacesAndNewlines) == trimmedIP
                || NetworkValidation.doIPv4SubnetsOverlap(ip1: trimmedIP, mask1: trimmedMask, ip2: peer.ip, mask2: peer.netmask) {
                return L10n.Network.Mode.subnetConflictsWithExistingSubnet(peer.localizedTitle, peer.ip, peer.netmask)
            }
        }

        if supportsVLAN && !isMain {
            guard (9...4000).contains(vlanID) else {
                return L10n.Network.Mode.vlanIdMustBetween9
            }
            let duplicateVLAN = existingSubnets.contains { peer in
                if let editingOriginalVLANID, peer.vlanID == editingOriginalVLANID {
                    return false
                }
                return peer.vlanID == vlanID
            }
            if duplicateVLAN {
                return L10n.Network.Mode.vlanIdAlreadyUseAnother(vlanID)
            }
        }

        if dhcpEnable {
            let trimmedStart = dhcpStartIP.trimmingCharacters(in: .whitespacesAndNewlines)
            let trimmedEnd = dhcpEndIP.trimmingCharacters(in: .whitespacesAndNewlines)
            guard NetworkValidation.isPrivateGatewayIPv4(trimmedStart),
                  NetworkValidation.isPrivateGatewayIPv4(trimmedEnd)
            else {
                return L10n.Network.Mode.enterValidDhcpStartEnd
            }
            guard NetworkValidation.isIPv4(trimmedStart, inSubnetIP: trimmedIP, netmask: trimmedMask),
                  NetworkValidation.isIPv4(trimmedEnd, inSubnetIP: trimmedIP, netmask: trimmedMask)
            else {
                return L10n.Network.Mode.dhcpStartEndAddressesMust
            }
            guard let startVal = NetworkValidation.ipv4UInt32(trimmedStart),
                  let endVal = NetworkValidation.ipv4UInt32(trimmedEnd),
                  startVal < endVal
            else {
                return L10n.Network.Mode.dhcpStartIpMustLess
            }
            guard (minLeaseMinutes...maxLeaseMinutes).contains(leaseMinutes) else {
                return L10n.Network.Mode.dhcpLeaseTimeMustBetween(minLeaseMinutes, maxLeaseMinutes)
            }

            let trimmedGateway = gateway.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmedGateway.isEmpty && !NetworkValidation.isPrivateGatewayIPv4(trimmedGateway) {
                return L10n.Network.Mode.dhcpDefaultGatewayOption3
            }

            let trimmedDNS1 = dns1.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmedDNS1.isEmpty && !NetworkValidation.isValidIPv4(trimmedDNS1) {
                return L10n.Network.Mode.dhcpDns1MustValid
            }

            let trimmedDNS2 = dns2.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmedDNS2.isEmpty && !NetworkValidation.isValidIPv4(trimmedDNS2) {
                return L10n.Network.Mode.dhcpDns2MustValid
            }

            let nonEmptyLPR = lprList.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            if nonEmptyLPR.count > 5 {
                return L10n.Network.Mode.up5LprServerAddresses
            }
            var seenLPR: Set<String> = []
            for item in nonEmptyLPR {
                guard NetworkValidation.isValidIPv4(item) else {
                    return L10n.Network.Mode.lprServerAddressNotValid(item)
                }
                if !seenLPR.insert(item).inserted {
                    return L10n.Network.Mode.duplicateLprServerAddress(item)
                }
            }
        }

        return nil
    }

    static func validateStaticBindDraft(
        mac: String,
        ip: String,
        hostname: String,
        name: String,
        routerIP: String,
        netmask: String,
        existingEntries: [NetworkVLANStaticBindEntry],
        isEditing: Bool
    ) -> String? {
        guard let normalizedMAC = NetworkValidation.normalizeMAC(mac) else {
            return L10n.Network.Mode.enterValidMacAddressE
        }
        if !isEditing && existingEntries.contains(where: { $0.normalizedMAC == normalizedMAC }) {
            return L10n.Network.Mode.staticReservationAlreadyExistsMac(normalizedMAC)
        }

        let trimmedIP = ip.trimmingCharacters(in: .whitespacesAndNewlines)
        guard NetworkValidation.isValidIPv4(trimmedIP) else {
            return L10n.Common.enterValidIpv4Address
        }
        if !routerIP.isEmpty && !netmask.isEmpty {
            if trimmedIP == routerIP.trimmingCharacters(in: .whitespacesAndNewlines) {
                return L10n.Network.Mode.reservedIpCannotSameMain(routerIP)
            }
            if !NetworkValidation.isIPv4(trimmedIP, inSubnetIP: routerIP, netmask: netmask) {
                return L10n.Network.Mode.reservedIpMustWithinMain(routerIP, netmask)
            }
        }

        let duplicateIP = existingEntries.contains { entry in
            if isEditing && entry.normalizedMAC == normalizedMAC { return false }
            return entry.ip == trimmedIP
        }
        if duplicateIP {
            return L10n.Network.Mode.ipAddressAlreadyUsedAnother(trimmedIP)
        }

        let trimmedHostname = hostname.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedHostname.isEmpty {
            let pattern = #"^(?!^\d+$)(?=.{2,63}$)[a-zA-Z0-9]([a-zA-Z0-9-]*[a-zA-Z0-9])?$"#
            if trimmedHostname.range(of: pattern, options: .regularExpression) == nil {
                return L10n.Common.invalidHostname263Letters
            }
            let duplicateHost = existingEntries.contains { entry in
                if isEditing && entry.normalizedMAC == normalizedMAC { return false }
                return (entry.hostname ?? "").caseInsensitiveCompare(trimmedHostname) == .orderedSame
            }
            if duplicateHost {
                return L10n.Network.Mode.hostnameAlreadyUsedAnotherEntry(trimmedHostname)
            }
        }

        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedName.count > 32 {
            return L10n.Network.Mode.remarkCannotExceed32Characters
        }
        if trimmedName.contains(",") || trimmedName.contains("\"") {
            return L10n.Network.Mode.remarkCannotContainCommasDouble
        }

        return nil
    }
}

// MARK: - F2.9.2 DNS Models (`dns.*`, `adguardhome.get_config`)

enum NetworkDNSManualType: String, Codable, CaseIterable, Identifiable, Sendable {
    case manual = "manual"
    case secure = "secure"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .manual: return L10n.Network.Mode.manualDnsStatic
        case .secure: return L10n.Common.encryptedDns
        }
    }
}

enum NetworkDNSProtocol: String, Codable, CaseIterable, Identifiable, Sendable {
    case dot = "dot"
    case doh = "doh"
    case doq = "doq"
    case odoh = "odoh"
    case dnscrypt = "dnscrypt"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dot: return "DNS over TLS (DoT)"
        case .doh: return "DNS over HTTPS (DoH)"
        case .doq: return "DNS over QUIC (DoQ)"
        case .odoh: return "Oblivious DoH (ODoH)"
        case .dnscrypt: return "DNSCrypt"
        }
    }

    var shortLabel: String {
        switch self {
        case .dot: return "DoT"
        case .doh: return "DoH"
        case .doq: return "DoQ"
        case .odoh: return "ODoH"
        case .dnscrypt: return "DNSCrypt"
        }
    }

    var urlHint: String {
        switch self {
        case .dot: return L10n.Network.Mode.tlsDnsServerPortSdns
        case .doh: return L10n.Network.Mode.httpsDnsServerPathSdns
        case .doq: return L10n.Network.Mode.quicDnsServerPortSdns
        case .odoh: return "sdns://..."
        case .dnscrypt: return "sdns://..."
        }
    }
}

struct NetworkDNSServerItem: Codable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { name }

    let name: String
    let description: String?
    let address: [String]
    let address6: [String]
    let urlDot: String?
    let urlDoh: String?
    let urlDoq: String?

    enum CodingKeys: String, CodingKey {
        case name
        case description
        case address
        case address6
        case urlDot = "url_dot"
        case urlDoh = "url_doh"
        case urlDoq = "url_doq"
    }

    init(
        name: String,
        description: String? = nil,
        address: [String] = [],
        address6: [String] = [],
        urlDot: String? = nil,
        urlDoh: String? = nil,
        urlDoq: String? = nil
    ) {
        self.name = name
        self.description = description
        self.address = address
        self.address6 = address6
        self.urlDot = urlDot
        self.urlDoh = urlDoh
        self.urlDoq = urlDoq
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = c.decodeNetworkLossyString(forKey: .name)
        description = c.decodeNetworkLossyOptionalString(forKey: .description)
        address = (try? c.decodeIfPresent([String].self, forKey: .address)) ?? []
        address6 = (try? c.decodeIfPresent([String].self, forKey: .address6)) ?? []
        urlDot = c.decodeNetworkLossyOptionalString(forKey: .urlDot)
        urlDoh = c.decodeNetworkLossyOptionalString(forKey: .urlDoh)
        urlDoq = c.decodeNetworkLossyOptionalString(forKey: .urlDoq)
    }

    func url(for proto: String) -> String? {
        switch proto {
        case "dot": return urlDot
        case "doh": return urlDoh
        case "doq": return urlDoq
        default: return nil
        }
    }

    var displayTitle: String {
        if let description, !description.isEmpty {
            return "\(name) — \(description)"
        }
        return name
    }
}

struct NetworkDNSProviderInfo: Codable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { provider }

    let provider: String
    let supProto: [String]
    let serverList: [NetworkDNSServerItem]
    let secureManualList: [String]?
    let protoManual: String?

    enum CodingKeys: String, CodingKey {
        case provider
        case supProto = "sup_proto"
        case serverList = "server_list"
        case secureManualList = "secure_manual_list"
        case protoManual = "proto_manual"
    }

    init(
        provider: String,
        supProto: [String] = [],
        serverList: [NetworkDNSServerItem] = [],
        secureManualList: [String]? = nil,
        protoManual: String? = nil
    ) {
        self.provider = provider
        self.supProto = supProto
        self.serverList = serverList
        self.secureManualList = secureManualList
        self.protoManual = protoManual
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        provider = c.decodeNetworkLossyString(forKey: .provider)
        supProto = (try? c.decodeIfPresent([String].self, forKey: .supProto)) ?? []
        serverList = (try? c.decodeIfPresent([NetworkDNSServerItem].self, forKey: .serverList)) ?? []
        secureManualList = try? c.decodeIfPresent([String].self, forKey: .secureManualList)
        protoManual = c.decodeNetworkLossyOptionalString(forKey: .protoManual)
    }

    var displayName: String {
        Self.labelMap[provider] ?? provider
    }

    static let labelMap: [String: String] = [
        "controld": "Control D",
        "quad9": "Quad9",
        "cleanbrowsing": "CleanBrowsing",
        "nextdns": "NextDNS",
        "cloudflare": "Cloudflare",
        "adguard_dns": "AdGuard DNS",
        "google_dns": "Google DNS",
        "opendns": "OpenDNS",
        "manual": L10n.Network.Mode.manual
    ]
}

struct NetworkDNSConfig: Decodable, Equatable, Sendable {
    let manualEnable: Bool
    let overrideVPN: Bool
    let manualLocalDNS: Bool
    let manualType: String
    let mode: String
    let manualList: [String]
    let provider: String
    let proto: String
    let protoManual: String
    let controldType: Int
    let controldID: String
    let nextdnsID: String
    let serversList: [String]
    let secureManualList: [String]
    let proxyList: [String]
    let rebindProtection: Bool
    let forceDNS: Bool

    enum CodingKeys: String, CodingKey {
        case manualEnable = "manual_enable"
        case overrideVPN = "override_vpn"
        case manualLocalDNS = "manual_local_dns"
        case manualType = "manual_type"
        case mode
        case manualList = "manual_list"
        case provider
        case proto
        case protoManual = "proto_manual"
        case controldType = "controld_type"
        case controldID = "controld_id"
        case nextdnsID = "nextdns_id"
        case serversList = "servers_list"
        case secureManualList = "secure_manual_list"
        case proxyList = "proxy_list"
        case rebindProtection = "rebind_protection"
        case forceDNS = "force_dns"
    }

    init(
        manualEnable: Bool = false,
        overrideVPN: Bool = true,
        manualLocalDNS: Bool = false,
        manualType: String = "manual",
        mode: String = "auto",
        manualList: [String] = [],
        provider: String = "",
        proto: String = "",
        protoManual: String = "",
        controldType: Int = 1,
        controldID: String = "",
        nextdnsID: String = "",
        serversList: [String] = [],
        secureManualList: [String] = [],
        proxyList: [String] = [],
        rebindProtection: Bool = false,
        forceDNS: Bool = false
    ) {
        self.manualEnable = manualEnable
        self.overrideVPN = overrideVPN
        self.manualLocalDNS = manualLocalDNS
        self.manualType = manualType
        self.mode = mode
        self.manualList = manualList
        self.provider = provider
        self.proto = proto
        self.protoManual = protoManual
        self.controldType = controldType
        self.controldID = controldID
        self.nextdnsID = nextdnsID
        self.serversList = serversList
        self.secureManualList = secureManualList
        self.proxyList = proxyList
        self.rebindProtection = rebindProtection
        self.forceDNS = forceDNS
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        manualEnable = c.decodeNetworkFlexibleBoolValue(forKey: .manualEnable, default: false)
        overrideVPN = c.decodeNetworkFlexibleBoolValue(forKey: .overrideVPN, default: true)
        manualLocalDNS = c.decodeNetworkFlexibleBoolValue(forKey: .manualLocalDNS, default: false)
        manualType = c.decodeNetworkLossyString(forKey: .manualType, default: "manual")
        mode = c.decodeNetworkLossyString(forKey: .mode, default: "auto")
        manualList = (try? c.decodeIfPresent([String].self, forKey: .manualList)) ?? []
        provider = c.decodeNetworkLossyString(forKey: .provider)
        proto = c.decodeNetworkLossyString(forKey: .proto)
        protoManual = c.decodeNetworkLossyString(forKey: .protoManual)
        controldType = c.decodeNetworkLossyInt(forKey: .controldType, default: 1)
        controldID = c.decodeNetworkLossyString(forKey: .controldID)
        nextdnsID = c.decodeNetworkLossyString(forKey: .nextdnsID)
        serversList = (try? c.decodeIfPresent([String].self, forKey: .serversList)) ?? []
        secureManualList = (try? c.decodeIfPresent([String].self, forKey: .secureManualList)) ?? []
        proxyList = (try? c.decodeIfPresent([String].self, forKey: .proxyList)) ?? []
        rebindProtection = c.decodeNetworkFlexibleBoolValue(forKey: .rebindProtection, default: false)
        forceDNS = c.decodeNetworkFlexibleBoolValue(forKey: .forceDNS, default: false)
    }

    var resolvedManualType: NetworkDNSManualType {
        NetworkDNSManualType(rawValue: manualType) ?? .manual
    }

    var resolvedProvider: String {
        provider.isEmpty ? "controld" : provider
    }

    var resolvedProtocol: String {
        if provider == "manual" {
            return protoManual.isEmpty ? (proto.isEmpty ? "dot" : proto) : protoManual
        }
        return proto.isEmpty ? "dot" : proto
    }
}

// MARK: - DNS Mutation Payloads (`dns.set_config`)

struct NetworkDNSSetOptionsParams: Encodable, Equatable, Sendable {
    let rebindProtection: Bool
    let forceDNS: Bool

    enum CodingKeys: String, CodingKey {
        case rebindProtection = "rebind_protection"
        case forceDNS = "force_dns"
    }
}

struct NetworkDNSSetOverrideVPNParams: Encodable, Equatable, Sendable {
    let overrideVPN: Bool

    enum CodingKeys: String, CodingKey {
        case overrideVPN = "override_vpn"
    }
}

struct NetworkDNSSetManualParams: Encodable, Equatable, Sendable {
    let manualEnable: Bool
    let overrideVPN: Bool
    let manualLocalDNS: Bool
    let manualType: NetworkDNSManualType
    let manualList: [String]
    let provider: String
    let proto: String
    let controldType: Int
    let controldID: String
    let freeControlDID: String
    let nextdnsID: String
    let dnsServer: String
    let secureManualList: [String]

    enum CodingKeys: String, CodingKey {
        case manualEnable = "manual_enable"
        case overrideVPN = "override_vpn"
        case manualLocalDNS = "manual_local_dns"
        case mode
        case manualList = "manual_list"
        case provider
        case proto
        case controldType = "controld_type"
        case controldID = "controld_id"
        case serversList = "servers_list"
        case secureManualList = "secure_manual_list"
        case nextdnsID = "nextdns_id"
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(manualEnable, forKey: .manualEnable)
        try c.encode(overrideVPN, forKey: .overrideVPN)
        try c.encode(manualLocalDNS, forKey: .manualLocalDNS)
        try c.encode(manualEnable ? manualType.rawValue : "auto", forKey: .mode)

        guard manualEnable else { return }

        switch manualType {
        case .manual:
            let nonEmpty = manualList.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            try c.encode(nonEmpty, forKey: .manualList)
        case .secure:
            try c.encode(provider, forKey: .provider)
            try c.encode(proto, forKey: .proto)
            switch provider {
            case "controld":
                try c.encode(controldType, forKey: .controldType)
                if controldType == 0 {
                    try c.encode(controldID.trimmingCharacters(in: .whitespacesAndNewlines), forKey: .controldID)
                } else {
                    let freeID = freeControlDID.trimmingCharacters(in: .whitespacesAndNewlines)
                    try c.encode([freeID.isEmpty ? "p0" : freeID], forKey: .serversList)
                }
            case "manual":
                let list = secureManualList.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
                try c.encode(list, forKey: .secureManualList)
            case "nextdns":
                try c.encode(nextdnsID.trimmingCharacters(in: .whitespacesAndNewlines), forKey: .nextdnsID)
            default:
                let selected = dnsServer.trimmingCharacters(in: .whitespacesAndNewlines)
                try c.encode(selected.isEmpty ? [] : [selected], forKey: .serversList)
            }
        }
    }
}

// MARK: - WAN DNS, VPN DNS, Hosts, AdGuard Home

struct NetworkWANDNSItem: Decodable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { interface }

    let interface: String
    let dns: [String]

    enum CodingKeys: String, CodingKey {
        case interface
        case dns
    }

    init(interface: String, dns: [String] = []) {
        self.interface = interface
        self.dns = dns
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        interface = c.decodeNetworkLossyString(forKey: .interface)
        dns = (try? c.decodeIfPresent([String].self, forKey: .dns)) ?? []
    }

    var displayInterfaceName: String {
        switch interface {
        case "wan": return L10n.Common.ethernetWan
        case "wan6": return L10n.Network.Mode.ethernetWan6Ipv6
        case "wwan": return L10n.Network.Mode.repeaterWwan
        case "tethering": return L10n.Common.usbTethering
        case "secondwan": return L10n.Network.Mode.secondaryWanWan2
        case "modem": return L10n.Network.Mode.cellularModem
        default: return interface
        }
    }
}

struct NetworkWANDNSResponse: Decodable, Equatable, Sendable {
    let wanDNS: [NetworkWANDNSItem]

    enum CodingKeys: String, CodingKey {
        case wanDNS = "wan_dns"
    }

    init(wanDNS: [NetworkWANDNSItem] = []) {
        self.wanDNS = wanDNS
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        wanDNS = (try? c.decodeIfPresent([NetworkWANDNSItem].self, forKey: .wanDNS)) ?? []
    }
}

struct NetworkVPNDNSItem: Decodable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { tunnelID.stringValue }

    let tunnelID: NetworkFlexibleID
    let dns: [String]

    enum CodingKeys: String, CodingKey {
        case tunnelID = "tunnel_id"
        case dns
    }

    init(tunnelID: NetworkFlexibleID, dns: [String] = []) {
        self.tunnelID = tunnelID
        self.dns = dns
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        tunnelID = (try? c.decode(NetworkFlexibleID.self, forKey: .tunnelID)) ?? NetworkFlexibleID("")
        dns = (try? c.decodeIfPresent([String].self, forKey: .dns)) ?? []
    }
}

struct NetworkVPNDNSResponse: Decodable, Equatable, Sendable {
    let vpnDNS: [NetworkVPNDNSItem]

    enum CodingKeys: String, CodingKey {
        case vpnDNS = "vpn_dns"
    }

    init(vpnDNS: [NetworkVPNDNSItem] = []) {
        self.vpnDNS = vpnDNS
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        vpnDNS = (try? c.decodeIfPresent([NetworkVPNDNSItem].self, forKey: .vpnDNS)) ?? []
    }
}

struct NetworkDNSHostResponse: Decodable, Equatable, Sendable {
    let content: String

    init(content: String = "") {
        self.content = content
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        content = c.decodeNetworkLossyString(forKey: .content)
    }

    private enum CodingKeys: String, CodingKey {
        case content
    }
}

struct NetworkDNSSetHostParams: Encodable, Equatable, Sendable {
    let content: String
}

struct NetworkAdGuardHomeConfig: Decodable, Equatable, Sendable {
    let enabled: Bool
    let dns: [String]
    let dnsEnabled: Bool
    let overrideVPN: Bool

    enum CodingKeys: String, CodingKey {
        case enabled
        case dns
        case dnsEnabled = "dns_enabled"
        case overrideVPN = "override_vpn"
    }

    init(
        enabled: Bool = false,
        dns: [String] = [],
        dnsEnabled: Bool = false,
        overrideVPN: Bool = true
    ) {
        self.enabled = enabled
        self.dns = dns
        self.dnsEnabled = dnsEnabled
        self.overrideVPN = overrideVPN
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enabled = c.decodeNetworkFlexibleBoolValue(forKey: .enabled, default: false)
        dns = (try? c.decodeIfPresent([String].self, forKey: .dns)) ?? []
        dnsEnabled = c.decodeNetworkFlexibleBoolValue(forKey: .dnsEnabled, default: false)
        overrideVPN = c.decodeNetworkFlexibleBoolValue(forKey: .overrideVPN, default: true)
    }
}

// MARK: - DNS Presets (Global & CN from `gl-sdk4-ui-dnsview.common.js.gz`)

struct NetworkDNSPreset: Equatable, Hashable, Identifiable, Sendable {
    var id: String { label }

    let label: String
    let dns1: String
    let dns2: String
    let dns3: String
    let dns4: String

    static let cnPresets: [NetworkDNSPreset] = [
        NetworkDNSPreset(label: L10n.Network.Mode.alibabaPublicDns, dns1: "223.5.5.5", dns2: "223.6.6.6", dns3: "2400:3200::1", dns4: "2400:3200:baba::1"),
        NetworkDNSPreset(label: L10n.Network.Mode.dnspodPublicDns, dns1: "119.29.29.29", dns2: "182.254.118.118", dns3: "2402:4e00::", dns4: "2402:4e00:1000::"),
        NetworkDNSPreset(label: L10n.Network.Mode.baiduPublicDns, dns1: "180.76.76.76", dns2: "2400:da00::6666", dns3: "", dns4: ""),
        NetworkDNSPreset(label: "114 DNS", dns1: "114.114.114.114", dns2: "114.114.115.115", dns3: "240C::6644", dns4: "240C::6645"),
        NetworkDNSPreset(label: L10n.Network.Mode.n114DnsAdultFilter, dns1: "114.114.114.119", dns2: "114.114.115.119", dns3: "240C::6649", dns4: "240C::664A"),
        NetworkDNSPreset(label: "CNNIC SDNS", dns1: "1.2.4.8", dns2: "210.2.4.8", dns3: "240C::6666", dns4: "240C::6644")
    ]

    static let globalPresets: [NetworkDNSPreset] = [
        NetworkDNSPreset(label: "Google Public DNS", dns1: "8.8.8.8", dns2: "8.8.4.4", dns3: "2001:4860:4860::8888", dns4: "2001:4860:4860::8844"),
        NetworkDNSPreset(label: "OpenDNS", dns1: "208.67.222.222", dns2: "208.67.220.220", dns3: "2620:119:35::35", dns4: "2620:119:53::53"),
        NetworkDNSPreset(label: "Cloudflare", dns1: "1.1.1.1", dns2: "1.0.0.1", dns3: "2606:4700:4700::1111", dns4: "2606:4700:4700::1001"),
        NetworkDNSPreset(label: "Norton ConnectSafe Basic", dns1: "199.85.126.10", dns2: "199.85.127.10", dns3: "", dns4: ""),
        NetworkDNSPreset(label: "Comodo Secure", dns1: "8.26.56.26", dns2: "8.20.247.20", dns3: "", dns4: ""),
        NetworkDNSPreset(label: "Comodo", dns1: "156.154.70.22", dns2: "156.154.71.22", dns3: "", dns4: ""),
        NetworkDNSPreset(label: "DNS WATCH", dns1: "84.200.69.80", dns2: "84.200.70.40", dns3: "2001:1608:10:25::1c04:b12f", dns4: "2001:1608:10:25::9249:d69b"),
        NetworkDNSPreset(label: "AdGuard (No Block)", dns1: "94.140.14.140", dns2: "94.140.15.150", dns3: "2a00:5a60::ad1:0ff", dns4: "2a00:5a60::ad2:0ff"),
        NetworkDNSPreset(label: "AdGuard (Block)", dns1: "94.140.14.14", dns2: "94.140.15.15", dns3: "2a00:5a60::bad1:0ff", dns4: "2a00:5a60::bad2:0ff"),
        NetworkDNSPreset(label: "AdGuard (Family)", dns1: "94.140.14.16", dns2: "94.140.14.17", dns3: "2a10:50c0::bad1:ff", dns4: "2a10:50c0::bad2:ff"),
        NetworkDNSPreset(label: "Quad9 Security", dns1: "9.9.9.9", dns2: "149.112.112.112", dns3: "2620:fe::fe", dns4: "2620:fe::9"),
        NetworkDNSPreset(label: "Quad9 No Security", dns1: "9.9.9.10", dns2: "149.112.112.10", dns3: "2620:fe::10", dns4: "2620:fe::fe:10")
    ]
}

// MARK: - DNS Validation Helpers

enum NetworkDNSValidation {
    static func isValidStaticDNSEntry(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        if trimmed.contains("#") {
            let parts = trimmed.split(separator: "#", omittingEmptySubsequences: false)
            guard parts.count == 2 else { return false }
            let ipPart = String(parts[0])
            let portPart = String(parts[1])
            let validIP = NetworkValidation.isValidIPv4(ipPart, disallowSpecial: true) || NetworkValidation.isValidIPv6(ipPart)
            return validIP && NetworkValidation.isValidPort(portPart)
        }
        return NetworkValidation.isValidIPv4(trimmed, disallowSpecial: true) || NetworkValidation.isValidIPv6(trimmed)
    }

    static func validateControlDFreeID(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.range(of: #"^[0-9A-Za-z-]+$"#, options: .regularExpression) != nil else {
            return L10n.Network.Mode.controlDFreeIdMay
        }
        guard (2...100).contains(trimmed.count) else {
            return L10n.Network.Mode.controlDFreeIdMust
        }
        return nil
    }

    static func validateControlDPremiumID(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.range(of: #"^[0-9A-Za-z]+$"#, options: .regularExpression) != nil else {
            return L10n.Network.Mode.controlDResolverIdMay
        }
        guard (2...32).contains(trimmed.count) else {
            return L10n.Network.Mode.controlDResolverIdMust
        }
        return nil
    }

    static func validateNextDNSID(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        guard trimmed.range(of: #"^[0-9A-Za-z][0-9A-Za-z-]*[0-9A-Za-z]$"#, options: .regularExpression) != nil else {
            return L10n.Network.Mode.invalidNextdnsIdMustStart
        }
        if trimmed.contains("-") {
            let parts = trimmed.split(separator: "-", omittingEmptySubsequences: true)
            guard let first = parts.first, !first.isEmpty,
                  let last = parts.last, last.count > 5 else {
                return L10n.Network.Mode.nextdnsIdSuffixAfterHyphen
            }
        } else if trimmed.count <= 5 {
            return L10n.Network.Mode.nextdnsIdMustLongerThan
        }
        return nil
    }

    static func validateEncryptedServerAddress(_ raw: String, protocolName: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return L10n.Network.Mode.enterEncryptedDnsServerAddress
        }
        if trimmed.hasPrefix("sdns://") {
            return trimmed.count > 7 ? nil : L10n.Network.Mode.incompleteSdnsAddress
        }

        let urlPattern = #"^((tls?|https?|quic?):\/\/)(([a-zA-Z0-9-]+\.){1,}([a-zA-Z0-9-])+)(:(6553[0-5]|655[0-2][0-9]|65[0-4][0-9]{2}|6[0-4][0-9]{3}|[1-5][0-9]{4}|[1-9][0-9]{0,3}))?(\/[^\s?]*)?(\?[^\s]*)?$"#
        let matchesURL = trimmed.range(of: urlPattern, options: .regularExpression) != nil

        switch protocolName {
        case "dot":
            if trimmed.hasPrefix("tls://") && matchesURL { return nil }
            return L10n.Network.Mode.dotServerAddressMustStart
        case "doh":
            if trimmed.hasPrefix("https://") && matchesURL { return nil }
            return L10n.Network.Mode.dohServerAddressMustStart
        case "doq":
            if trimmed.hasPrefix("quic://") && matchesURL { return nil }
            return L10n.Network.Mode.doqServerAddressMustStart
        default:
            return L10n.Network.Mode.protocolOnlySupportsSdnsAddresses
        }
    }

    static func validateHostsLine(_ line: String) -> Bool {
        let tokens = line.split(whereSeparator: \.isWhitespace).map(String.init)
        if tokens.isEmpty { return true }
        if tokens.count < 2 { return false }
        let ip = tokens[0]
        return NetworkValidation.isValidIPv4(ip, disallowSpecial: false) || NetworkValidation.isValidIPv6(ip)
    }

    static func invalidHostLineNumbers(in content: String) -> [Int] {
        let normalized = content.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        let lines = normalized.components(separatedBy: "\n")
        var invalid: [Int] = []
        for (idx, line) in lines.enumerated() {
            if !validateHostsLine(line) {
                invalid.append(idx + 1)
            }
        }
        return invalid
    }

    static func validateManualDNSParams(_ params: NetworkDNSSetManualParams) -> String? {
        guard params.manualEnable else { return nil }
        switch params.manualType {
        case .manual:
            let nonEmpty = params.manualList.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            guard let first = nonEmpty.first, isValidStaticDNSEntry(first) else {
                return L10n.Network.Mode.dns1RequiredMustValidIpv4Ipv6Ip
            }
            for entry in nonEmpty.dropFirst() where !isValidStaticDNSEntry(entry) {
                return L10n.Network.Mode.invalidDnsAddressFormat(entry)
            }
            return nil
        case .secure:
            switch params.provider {
            case "controld":
                if params.controldType == 0 {
                    return validateControlDPremiumID(params.controldID)
                } else {
                    return validateControlDFreeID(params.freeControlDID)
                }
            case "nextdns":
                return validateNextDNSID(params.nextdnsID)
            case "manual":
                let servers = params.secureManualList.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
                if servers.isEmpty {
                    return L10n.Network.Mode.addLeastOneManualEncrypted
                }
                if servers.count > 5 {
                    return L10n.Network.Mode.up5ManualEncryptedDns
                }
                for server in servers {
                    if let err = validateEncryptedServerAddress(server, protocolName: params.proto) {
                        return err
                    }
                }
                return nil
            default:
                if params.dnsServer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    return L10n.Network.Mode.selectEncryptedDnsServer
                }
                return nil
            }
        }
    }
}
