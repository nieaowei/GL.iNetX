import Foundation
import Darwin

// MARK: - Tolerant M2.4 Primitives
// `NetworkFlexibleInt`, `NetworkFlexibleID`, and `NetworkFlexibleString` are aliased in `Core/Shared/FlexibleCodable.swift`.

// MARK: - Internal KeyedDecodingContainer Helpers

extension KeyedDecodingContainer {
    func decodeNetworkFlexibleBoolIfPresent(forKey key: Key) -> Bool? {
        decodeFlexibleBoolIfPresent(forKey: key)
    }

    func decodeNetworkFlexibleBoolValue(forKey key: Key, default defaultValue: Bool = false) -> Bool {
        decodeFlexibleBool(forKey: key, default: defaultValue)
    }

    func decodeNetworkLossyInt(forKey key: Key, default defaultValue: Int = 0) -> Int {
        decodeLossyInt(forKey: key, default: defaultValue)
    }

    func decodeNetworkLossyOptionalInt(forKey key: Key) -> Int? {
        decodeLossyIntIfPresent(forKey: key)
    }

    func decodeNetworkLossyOptionalString(forKey key: Key) -> String? {
        decodeLossyStringIfPresent(forKey: key)
    }

    func decodeNetworkLossyString(forKey key: Key, default defaultValue: String = "") -> String {
        decodeLossyString(forKey: key, default: defaultValue)
    }
}

// MARK: - Shared `system.get_status` Response for M2.4 (`NetworkSystemStatusResponse`)

struct NetworkSystemServiceStatus: Decodable, Equatable, Hashable, Sendable {
    let name: String
    let status: Int

    enum CodingKeys: String, CodingKey {
        case name
        case status
    }

    init(name: String, status: Int = 0) {
        self.name = name
        self.status = status
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = c.decodeNetworkLossyString(forKey: .name)
        status = c.decodeNetworkLossyInt(forKey: .status, default: 0)
    }
}

struct NetworkVPNClientStatusItem: Decodable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { tunnelID?.stringValue ?? name ?? type ?? "vpn-client" }

    let tunnelID: NetworkFlexibleID?
    let name: String?
    let type: String?
    let status: Int?
    let enabled: Bool

    enum CodingKeys: String, CodingKey {
        case tunnelID = "tunnel_id"
        case name
        case type
        case status
        case enabled
    }

    init(
        tunnelID: NetworkFlexibleID? = nil,
        name: String? = nil,
        type: String? = nil,
        status: Int? = nil,
        enabled: Bool = false
    ) {
        self.tunnelID = tunnelID
        self.name = name
        self.type = type
        self.status = status
        self.enabled = enabled
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        tunnelID = try? c.decodeIfPresent(NetworkFlexibleID.self, forKey: .tunnelID)
        name = c.decodeNetworkLossyOptionalString(forKey: .name)
        type = c.decodeNetworkLossyOptionalString(forKey: .type)
        status = c.decodeNetworkLossyOptionalInt(forKey: .status)
        enabled = c.decodeNetworkFlexibleBoolValue(forKey: .enabled, default: false)
    }
}

struct NetworkStatusInterfaceItem: Decodable, Equatable, Sendable {
    let interface: String?
    let online: Bool
    let up: Bool

    enum CodingKeys: String, CodingKey {
        case interface
        case online
        case up
    }

    init(interface: String? = nil, online: Bool = false, up: Bool = false) {
        self.interface = interface
        self.online = online
        self.up = up
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        interface = c.decodeNetworkLossyOptionalString(forKey: .interface)
        online = c.decodeNetworkFlexibleBoolValue(forKey: .online, default: false)
        up = c.decodeNetworkFlexibleBoolValue(forKey: .up, default: false)
    }
}

struct NetworkSystemDetail: Decodable, Equatable, Sendable {
    let mode: Int?
    let lanIP: String?
    let guestIP: String?
    let netnatEnabled: Bool
    let prioEnabled: Bool
    let qosEnabled: Bool
    let sqmEnabled: Bool
    let flowStatisticsEnabled: Bool
    let contentProtectionEnabled: Bool
    let ipv6Enabled: Bool
    let networkQualityEnabled: Bool
    let timeSyncStatus: Bool
    let dpiInfo: DPIBaseServiceInfo?

    enum CodingKeys: String, CodingKey {
        case mode
        case lanIP = "lan_ip"
        case guestIP = "guest_ip"
        case netnatEnabled = "netnat_enabled"
        case prioEnabled = "prio_enabled"
        case qosEnabled = "qos_enabled"
        case sqmEnabled = "sqm_enabled"
        case flowStatisticsEnabled = "flow_statistics_enabled"
        case contentProtectionEnabled = "content_protection_enabled"
        case ipv6Enabled = "ipv6_enabled"
        case networkQualityEnabled = "network_quality_enabled"
        case timeSyncStatus = "time_sync_status"
        case dpiInfo = "dpi_info"
    }

    init(
        mode: Int? = 0,
        lanIP: String? = nil,
        guestIP: String? = nil,
        netnatEnabled: Bool = false,
        prioEnabled: Bool = false,
        qosEnabled: Bool = false,
        sqmEnabled: Bool = false,
        flowStatisticsEnabled: Bool = false,
        contentProtectionEnabled: Bool = false,
        ipv6Enabled: Bool = false,
        networkQualityEnabled: Bool = false,
        timeSyncStatus: Bool = false,
        dpiInfo: DPIBaseServiceInfo? = nil
    ) {
        self.mode = mode
        self.lanIP = lanIP
        self.guestIP = guestIP
        self.netnatEnabled = netnatEnabled
        self.prioEnabled = prioEnabled
        self.qosEnabled = qosEnabled
        self.sqmEnabled = sqmEnabled
        self.flowStatisticsEnabled = flowStatisticsEnabled
        self.contentProtectionEnabled = contentProtectionEnabled
        self.ipv6Enabled = ipv6Enabled
        self.networkQualityEnabled = networkQualityEnabled
        self.timeSyncStatus = timeSyncStatus
        self.dpiInfo = dpiInfo
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        mode = c.decodeNetworkLossyOptionalInt(forKey: .mode)
        lanIP = c.decodeNetworkLossyOptionalString(forKey: .lanIP)
        guestIP = c.decodeNetworkLossyOptionalString(forKey: .guestIP)
        netnatEnabled = c.decodeNetworkFlexibleBoolValue(forKey: .netnatEnabled, default: false)
        prioEnabled = c.decodeNetworkFlexibleBoolValue(forKey: .prioEnabled, default: false)
        qosEnabled = c.decodeNetworkFlexibleBoolValue(forKey: .qosEnabled, default: false)
        sqmEnabled = c.decodeNetworkFlexibleBoolValue(forKey: .sqmEnabled, default: false)
        flowStatisticsEnabled = c.decodeNetworkFlexibleBoolValue(forKey: .flowStatisticsEnabled, default: false)
        contentProtectionEnabled = c.decodeNetworkFlexibleBoolValue(forKey: .contentProtectionEnabled, default: false)
        ipv6Enabled = c.decodeNetworkFlexibleBoolValue(forKey: .ipv6Enabled, default: false)
        networkQualityEnabled = c.decodeNetworkFlexibleBoolValue(forKey: .networkQualityEnabled, default: false)
        timeSyncStatus = c.decodeNetworkFlexibleBoolValue(forKey: .timeSyncStatus, default: false)
        dpiInfo = try? c.decodeIfPresent(EmptyArrayOrObject<DPIBaseServiceInfo>.self, forKey: .dpiInfo)?.value
    }
}

struct NetworkSystemStatusResponse: Decodable, Equatable, Sendable {
    let system: NetworkSystemDetail?
    let service: [NetworkSystemServiceStatus]
    let vpnclientStatus: [NetworkVPNClientStatusItem]
    let network: [NetworkStatusInterfaceItem]

    enum CodingKeys: String, CodingKey {
        case system
        case service
        case vpnclientStatus = "vpnclient_status"
        case network
    }

    init(
        system: NetworkSystemDetail? = nil,
        service: [NetworkSystemServiceStatus] = [],
        vpnclientStatus: [NetworkVPNClientStatusItem] = [],
        network: [NetworkStatusInterfaceItem] = []
    ) {
        self.system = system
        self.service = service
        self.vpnclientStatus = vpnclientStatus
        self.network = network
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        system = try? c.decodeIfPresent(NetworkSystemDetail.self, forKey: .system)
        service = (try? c.decodeIfPresent([NetworkSystemServiceStatus].self, forKey: .service)) ?? []
        vpnclientStatus = (try? c.decodeIfPresent([NetworkVPNClientStatusItem].self, forKey: .vpnclientStatus)) ?? []
        network = (try? c.decodeIfPresent([NetworkStatusInterfaceItem].self, forKey: .network)) ?? []
    }

    var systemMode: Int {
        system?.mode ?? 0
    }

    var isRouterMode: Bool {
        systemMode == 0
    }

    var systemModeTitle: String {
        RouterMode.displayTitle(for: systemMode)
    }

    var isNetworkOnline: Bool {
        network.contains { $0.online && $0.up }
    }

    var isTimeSynced: Bool {
        system?.timeSyncStatus ?? false
    }

    var isDPIActivated: Bool {
        system?.dpiInfo?.isActivated ?? false
    }

    /// Critical mapping from `app.js` module `4360`: `prio_enabled` = QoS active.
    var qosEnable: Bool {
        system?.prioEnabled ?? false
    }

    /// Critical mapping from `app.js` module `4360`: `qos_enabled` = Clients speed limit active.
    var speedLimitEnabled: Bool {
        system?.qosEnabled ?? false
    }

    var netnatEnabled: Bool {
        system?.netnatEnabled ?? false
    }

    var sqmEnabled: Bool {
        system?.sqmEnabled ?? false
    }

    func serviceStatus(named name: String) -> Int? {
        service.first { $0.name == name }?.status
    }

    var isAdGuardHomeRunning: Bool {
        serviceStatus(named: "adguard") == 1
    }

    var isTorRunning: Bool {
        serviceStatus(named: "tor") == 1
    }

    var isParentalControlRunning: Bool {
        serviceStatus(named: "parental_control") == 1
    }

    var isAstroWarpRunning: Bool {
        serviceStatus(named: "astrowarp") == 1 || serviceStatus(named: "goodpas") == 1
    }

    var isTapS2sActive: Bool {
        vpnclientStatus.contains { item in
            item.type == "tap-s2s" && (item.enabled || item.status == 1)
        }
    }

    var isAnyVPNTunnelActive: Bool {
        vpnclientStatus.contains { $0.enabled || $0.status == 1 }
    }
}

// MARK: - Network Validation Primitives

enum NetworkValidation {
    static let disallowedSpecialIPs: Set<String> = [
        "0.0.0.0",
        "255.255.255.255",
        "127.0.0.1"
    ]

    static func isValidIPv4(_ raw: String, disallowSpecial: Bool = true) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = trimmed.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 4 else { return false }
        for part in parts {
            guard !part.isEmpty, part.count <= 3, part.allSatisfy(\.isNumber) else { return false }
            if part.count > 1 && part.first == "0" { return false }
            guard let octet = Int(part), (0...255).contains(octet) else { return false }
        }
        if disallowSpecial && disallowedSpecialIPs.contains(trimmed) {
            return false
        }
        return true
    }

    static func ipv4UInt32(_ raw: String) -> UInt32? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isValidIPv4(trimmed, disallowSpecial: false) else { return nil }
        let octets = trimmed.split(separator: ".").compactMap { UInt32($0) }
        guard octets.count == 4 else { return nil }
        return (octets[0] << 24) | (octets[1] << 16) | (octets[2] << 8) | octets[3]
    }

    static func uint32ToIPv4(_ value: UInt32) -> String {
        let a = (value >> 24) & 0xFF
        let b = (value >> 16) & 0xFF
        let c = (value >> 8) & 0xFF
        let d = value & 0xFF
        return "\(a).\(b).\(c).\(d)"
    }

    /// Matches WebUI `checkPrivateIpGateway` (`privateIpGatewayReg`):
    /// RFC1918 `10.x.x.1-254`, `172.16-31.x.1-254`, `192.168.x.1-254`.
    static func isPrivateGatewayIPv4(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isValidIPv4(trimmed, disallowSpecial: true) else { return false }
        let octets = trimmed.split(separator: ".").compactMap { Int($0) }
        guard octets.count == 4 else { return false }
        let (a, b, _, d) = (octets[0], octets[1], octets[2], octets[3])
        guard (1...254).contains(d) else { return false }
        if a == 10 { return true }
        if a == 172 && (16...31).contains(b) { return true }
        if a == 192 && b == 168 { return true }
        return false
    }

    static func isValidNetmask(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let pattern = #"^(254|252|248|240|224|192|128)\.0\.0\.0$|^(255\.(254|252|248|240|224|192|128|0)\.0\.0)$|^(255\.255\.(254|252|248|240|224|192|128|0)\.0)$|^(255\.255\.255\.(254|252|248|240|224|192|128|0))$"#
        return trimmed.range(of: pattern, options: .regularExpression) != nil
    }

    static func cidrPrefix(fromNetmask mask: String) -> Int? {
        guard isValidNetmask(mask), let maskVal = ipv4UInt32(mask) else { return nil }
        return maskVal.nonzeroBitCount
    }

    static func netmask(fromCIDRPrefix prefix: Int) -> String? {
        guard (1...31).contains(prefix) else { return nil }
        let maskVal: UInt32 = prefix == 0 ? 0 : (~UInt32(0) << (32 - prefix))
        return uint32ToIPv4(maskVal)
    }

    static func isValidIPv4CIDR(_ raw: String, disallowSpecial: Bool = true) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = trimmed.split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 2,
              isValidIPv4(String(parts[0]), disallowSpecial: disallowSpecial),
              let prefix = Int(parts[1]),
              (0...32).contains(prefix)
        else {
            return false
        }
        return true
    }

    static func isValidIPv6(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains("%") else { return false }
        var addr = in6_addr()
        return trimmed.withCString { inet_pton(AF_INET6, $0, &addr) == 1 }
    }

    static func isValidIPv6CIDR(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = trimmed.split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 2,
              isValidIPv6(String(parts[0])),
              let prefix = Int(parts[1]),
              (0...128).contains(prefix)
        else {
            return false
        }
        return true
    }

    static func isValidPort(_ port: Int) -> Bool {
        (1...65535).contains(port)
    }

    static func isValidPort(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.allSatisfy(\.isNumber), let port = Int(trimmed) else {
            return false
        }
        return isValidPort(port)
    }

    static func isValidDomain(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 253 else { return false }
        let pattern = #"^([a-zA-Z0-9][-a-zA-Z0-9]{0,62}(\.[a-zA-Z0-9][-a-zA-Z0-9]{0,62})+\.?)$"#
        return trimmed.range(of: pattern, options: .regularExpression) != nil
    }

    static func isValidProbeDomain(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let pattern = #"^(?=.{4,253}$)(?:[a-zA-Z0-9](?:[-a-zA-Z0-9]{0,61}[a-zA-Z0-9])?\.)+[a-zA-Z]{2,63}$"#
        return trimmed.range(of: pattern, options: .regularExpression) != nil
    }

    static func normalizeMAC(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let pattern = #"^([0-9a-fA-F]{2})(([:-][0-9a-fA-F]{2}){5})$"#
        guard trimmed.range(of: pattern, options: .regularExpression) != nil else {
            return nil
        }
        return trimmed.replacingOccurrences(of: "-", with: ":").uppercased()
    }

    static func isValidMAC(_ raw: String) -> Bool {
        normalizeMAC(raw) != nil
    }

    /// Matches WebUI `checkDeviceMac`: unicast MAC (LSB of first octet == 0, i.e., second hex char in `0,2,4,6,8,a,c,e`).
    static func isValidUnicastDeviceMAC(_ raw: String) -> Bool {
        guard let normalized = normalizeMAC(raw),
              normalized.count >= 2,
              normalized != "00:00:00:00:00:00"
        else {
            return false
        }
        let secondChar = normalized[normalized.index(after: normalized.startIndex)]
        return ["0", "2", "4", "6", "8", "A", "C", "E"].contains(secondChar)
    }

    /// Matches WebUI `isExistCommonChar`: rejects `% < > = ' ; # * / ~ $`
    static func containsDisallowedCommonChar(_ raw: String) -> Bool {
        let disallowed = CharacterSet(charactersIn: "%<>=';#*/~$")
        return raw.rangeOfCharacter(from: disallowed) != nil
    }

    static func ipv4Range(ip: String, netmask: String) -> (network: UInt32, broadcast: UInt32, firstHost: UInt32, lastHost: UInt32)? {
        guard let ipVal = ipv4UInt32(ip),
              isValidNetmask(netmask),
              let maskVal = ipv4UInt32(netmask)
        else {
            return nil
        }
        let network = ipVal & maskVal
        let broadcast = network | ~maskVal
        guard broadcast > network + 1 else {
            return nil
        }
        return (network: network, broadcast: broadcast, firstHost: network + 1, lastHost: broadcast - 1)
    }

    static func isIPv4(_ ip: String, inSubnetIP subnetIP: String, netmask: String) -> Bool {
        guard let ipVal = ipv4UInt32(ip),
              let subVal = ipv4UInt32(subnetIP),
              isValidNetmask(netmask),
              let maskVal = ipv4UInt32(netmask)
        else {
            return false
        }
        return (ipVal & maskVal) == (subVal & maskVal)
    }

    static func doIPv4SubnetsOverlap(ip1: String, mask1: String, ip2: String, mask2: String) -> Bool {
        guard let r1 = ipv4Range(ip: ip1, netmask: mask1),
              let r2 = ipv4Range(ip: ip2, netmask: mask2)
        else {
            return false
        }
        return r1.network <= r2.broadcast && r2.network <= r1.broadcast
    }
}

// MARK: - Network Error Mapper

enum NetworkVLANMutationOperation: Sendable {
    case setFixedSubnet
    case addCustomSubnet
    case updateCustomSubnet
    case removeCustomSubnet
    case setStaticBind
    case removeStaticBind
}

enum NetworkErrorMapper {
    static func extractRPCError(_ error: Error) -> (code: Int, message: String)? {
        if case let RPCError.apiError(code, message) = error {
            return (code, message)
        }
        if case let RPCError.rpcError(code, message) = error {
            return (code, message)
        }
        return nil
    }

    static func mapVLANMutationError(_ error: Error, operation: NetworkVLANMutationOperation) -> String {
        guard let (code, _) = extractRPCError(error) else {
            return error.localizedDescription
        }
        switch operation {
        case .setStaticBind:
            switch code {
            case -1: return L10n.Network.Mode.reservedIpAddressOutsideCurrent
            case -23: return L10n.Network.Mode.reservedIpAddressConflictsCurrent
            default: return error.localizedDescription
            }
        case .removeStaticBind:
            switch code {
            case -1: return L10n.Network.Mode.invalidParameterFailedDeleteStatic
            default: return error.localizedDescription
            }
        case .removeCustomSubnet:
            switch code {
            case -1: return L10n.Network.Mode.invalidParameterOperationFailed1
            case -16: return L10n.Network.Mode.subnetStillHasPortDevice
            case -17: return L10n.Network.Mode.builtSubnetsMainGuestIot
            case -20: return L10n.Network.Mode.specifiedSubnetNotFound20
            case 1005: return L10n.Network.Mode.subnetBoundEthernetPortCannot
            case 1006: return L10n.Network.Mode.defaultSubnetCannotDeleted1006
            case 1008: return L10n.Network.Mode.displayNameConflictSubnetDoes
            case 20016008: return L10n.Network.Mode.tapS2sModeEnabledAction
            default: return error.localizedDescription
            }
        case .setFixedSubnet, .addCustomSubnet, .updateCustomSubnet:
            switch code {
            case -1: return L10n.Network.Mode.invalidParameterOperationFailed1
            case -7: return L10n.Network.Mode.subnetAddressConflictsWanSubnet
            case -8: return L10n.Network.Mode.subnetAddressConflictsMainNetwork
            case -9: return L10n.Network.Mode.subnetAddressConflictsGuestNetwork
            case -11: return L10n.Network.Mode.subnetAddressConflictsIotNetwork
            case -12, 1001: return L10n.Network.Mode.vlanIdOutValidRange(code)
            case -13, 1002: return L10n.Network.Mode.vlanIdAlreadyUseAnotherSubnet(code)
            case -14, 1003: return L10n.Network.Mode.subnetAddressConflict(code)
            case -15, 1004: return L10n.Network.Mode.invalidDhcpPoolLeaseTime(code)
            case -18, 1007: return L10n.Network.Mode.maximumNumberCustomSubnetsReached(code)
            case -19: return L10n.Network.Mode.subnetDisplayNameAlreadyExists
            case -20: return L10n.Network.Mode.specifiedSubnetNotFound20
            case 1008: return L10n.Network.Mode.displayNameConflictSubnetDoes
            case 20016008: return L10n.Network.Mode.tapS2sModeEnabledAction
            default: return error.localizedDescription
            }
        }
    }

    static func mapDNSError(_ error: Error) -> String {
        guard let (code, _) = extractRPCError(error) else {
            return error.localizedDescription
        }
        switch code {
        case -4:
            return L10n.Network.Mode.dnsProtocolValidationFailedSelected
        case -5:
            return L10n.Network.Mode.dnsParameterValidationFailedCheck
        default:
            return error.localizedDescription
        }
    }
}
