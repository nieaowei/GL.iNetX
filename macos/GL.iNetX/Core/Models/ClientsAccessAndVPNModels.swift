import Foundation

// MARK: - F2.7 Black / White List Access Control (`black_white_list.*`)

enum AccessControlMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case black
    case white

    var id: String { rawValue }

    var title: String {
        switch self {
        case .black: return "黑名单模式 (禁止列表设备接入)"
        case .white: return "白名单模式 (仅允许列表设备接入)"
        }
    }

    var shortTitle: String {
        switch self {
        case .black: return "黑名单"
        case .white: return "白名单"
        }
    }
}

struct BlackWhiteListConfigResponse: Decodable, Equatable, Sendable {
    let mode: String
    let blackMac: [String]
    let whiteMac: [String]

    enum CodingKeys: String, CodingKey {
        case mode
        case blackMac = "black_mac"
        case whiteMac = "white_mac"
    }

    init(mode: String = "black", blackMac: [String] = [], whiteMac: [String] = []) {
        self.mode = mode
        self.blackMac = blackMac
        self.whiteMac = whiteMac
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        mode = (try? c.decodeIfPresent(String.self, forKey: .mode)) ?? "black"
        blackMac = ((try? c.decodeIfPresent([String].self, forKey: .blackMac)) ?? [])
            .compactMap { ClientsValidation.normalizeMAC($0) ?? ($0.isEmpty ? nil : $0.uppercased()) }
        whiteMac = ((try? c.decodeIfPresent([String].self, forKey: .whiteMac)) ?? [])
            .compactMap { ClientsValidation.normalizeMAC($0) ?? ($0.isEmpty ? nil : $0.uppercased()) }
    }

    var resolvedMode: AccessControlMode {
        AccessControlMode(rawValue: mode.lowercased()) ?? .black
    }

    var activeMACList: [String] {
        resolvedMode == .white ? whiteMac : blackMac
    }
}

struct BlackWhiteListSetConfigParams: Encodable, Equatable, Sendable {
    let mode: String
    let mac: [String]
}

struct BlackWhiteListSetSingleMacParams: Encodable, Equatable, Sendable {
    let mode: String
    let operate: String
    let mac: String
}

// MARK: - F2.7 Static IP Reservation (`vlan_subnet.*` / `lan.*`)

struct StaticBindEntry: Codable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { "\(normalizedMAC)-\(ip)" }

    let mac: String
    let ip: String
    let hostname: String?
    let name: String?
    let displayName: String?

    enum CodingKeys: String, CodingKey {
        case mac
        case ip
        case hostname
        case name
        case displayName = "display_name"
    }

    init(
        mac: String,
        ip: String,
        hostname: String? = nil,
        name: String? = nil,
        displayName: String? = nil
    ) {
        self.mac = mac
        self.ip = ip
        self.hostname = hostname
        self.name = name
        self.displayName = displayName
    }

    var normalizedMAC: String {
        ClientsValidation.normalizeMAC(mac) ?? mac.uppercased()
    }
}

struct StaticBindListResponse: Decodable, Equatable, Sendable {
    let staticBindList: [StaticBindEntry]

    enum CodingKeys: String, CodingKey {
        case staticBindList = "static_bind_list"
    }

    init(staticBindList: [StaticBindEntry] = []) {
        self.staticBindList = staticBindList
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        staticBindList = (try? c.decodeIfPresent([StaticBindEntry].self, forKey: .staticBindList)) ?? []
    }
}

struct VLANSubnetEntry: Decodable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { displayName ?? name ?? ip ?? network ?? "\(vlanID ?? -1)" }

    let displayName: String?
    let name: String?
    let network: String?
    let ip: String?
    let gateway: String?
    let netmask: String?
    let vlanID: Int?
    let enabled: Bool
    let dhcpStartIP: String?
    let dhcpEndIP: String?

    enum CodingKeys: String, CodingKey {
        case displayName = "display_name"
        case name
        case network
        case ip
        case gateway
        case netmask
        case vlanID = "vlan_id"
        case enabled
        case dhcpStartIP = "dhcp_start_ip"
        case dhcpEndIP = "dhcp_end_ip"
    }

    init(
        displayName: String? = nil,
        name: String? = nil,
        network: String? = nil,
        ip: String? = nil,
        gateway: String? = nil,
        netmask: String? = nil,
        vlanID: Int? = nil,
        enabled: Bool = true,
        dhcpStartIP: String? = nil,
        dhcpEndIP: String? = nil
    ) {
        self.displayName = displayName
        self.name = name
        self.network = network
        self.ip = ip
        self.gateway = gateway
        self.netmask = netmask
        self.vlanID = vlanID
        self.enabled = enabled
        self.dhcpStartIP = dhcpStartIP
        self.dhcpEndIP = dhcpEndIP
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        displayName = try? c.decodeIfPresent(String.self, forKey: .displayName)
        name = try? c.decodeIfPresent(String.self, forKey: .name)
        network = try? c.decodeIfPresent(String.self, forKey: .network)
        ip = try? c.decodeIfPresent(String.self, forKey: .ip)
        gateway = try? c.decodeIfPresent(String.self, forKey: .gateway)
        netmask = try? c.decodeIfPresent(String.self, forKey: .netmask)
        vlanID = c.decodeLossyOptionalInt(forKey: .vlanID)
        enabled = c.decodeFlexibleBoolValue(forKey: .enabled, default: true)
        dhcpStartIP = try? c.decodeIfPresent(String.self, forKey: .dhcpStartIP)
        dhcpEndIP = try? c.decodeIfPresent(String.self, forKey: .dhcpEndIP)
    }
}

struct VLANSubnetsResponse: Decodable, Equatable, Sendable {
    let subnets: [VLANSubnetEntry]

    init(subnets: [VLANSubnetEntry] = []) {
        self.subnets = subnets
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        subnets = (try? c.decodeIfPresent([VLANSubnetEntry].self, forKey: .subnets)) ?? []
    }

    private enum CodingKeys: String, CodingKey {
        case subnets
    }
}

struct AddStaticBindParams: Encodable, Equatable, Sendable {
    let name: String
    let mac: String
    let ip: String
    let hostname: String
    let oneClick: Bool?
    let displayName: String?

    enum CodingKeys: String, CodingKey {
        case name
        case mac
        case ip
        case hostname
        case oneClick = "one_click"
        case displayName = "display_name"
    }
}

struct SetStaticBindParams: Encodable, Equatable, Sendable {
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

struct RemoveStaticBindParams: Encodable, Equatable, Sendable {
    let mac: String?
    let mode: Int
    let displayName: String?

    enum CodingKeys: String, CodingKey {
        case mac
        case mode
        case displayName = "display_name"
    }
}

enum StaticBindWarning: Equatable, Sendable {
    case noIPv4
    case differentSubnet(reservedIP: String)
    case differentActiveIP(reservedIP: String)

    var message: String {
        switch self {
        case .noIPv4:
            return "设备当前无 IPv4 地址，无法一键绑定。"
        case .differentSubnet(let reservedIP):
            return "已绑定 IP (\(reservedIP)) 与当前局域网子网不一致。"
        case .differentActiveIP(let reservedIP):
            return "静态绑定 IP (\(reservedIP)) 与当前 IP 不一致，将在下次连接时生效。"
        }
    }
}

enum ClientsErrorMapper {
    static func mapStaticBindError(_ error: Error) -> String {
        if case let RPCError.rpcError(code, _) = error {
            return mapStaticBindCode(code) ?? error.localizedDescription
        }
        if case let RPCError.apiError(code, _) = error {
            return mapStaticBindCode(code) ?? error.localizedDescription
        }
        return error.localizedDescription
    }

    static func mapStaticBindCode(_ code: Int) -> String? {
        switch code {
        case -1:
            return "静态 IP 不在目标子网网段内或参数非法 (-1)。"
        case -21:
            return "无法确定设备所属的目标子网 (-21)。"
        case -22:
            return "静态 IP 超出子网可分配范围 (-22)。"
        case -23:
            return "静态 IP 不能设置为路由器网关/接口地址 (-23)。"
        default:
            return nil
        }
    }

    static func mapDPIEnableStatus(_ status: Int) -> String? {
        switch status {
        case 0:
            return nil
        case -1, -2, -7:
            return "DPI 服务激活请求失败（错误码 \(status)）。"
        case -3:
            return "DPI 云端返回空数据，请检查网络连接后重试 (-3)。"
        case -4:
            return "DPI 配置数据格式解析异常 (-4)。"
        case -5:
            return "当前设备缺少 DPI 授权许可 (-5)。"
        case -8:
            return "未获取到 DPI 配置档案 (-8)。"
        case -9:
            return "未获取到设备 DPI 标识信息 (-9)。"
        case -10:
            return "DPI 激活请求网络超时，请检查路由器联网状态 (-10)。"
        default:
            return "DPI 基础服务启用失败（状态码 \(status)）。"
        }
    }
}

// MARK: - F2.7 Per-Client VPN Policy (`vpn-client.*`)

enum VPNUsingState: Int, Sendable {
    case notUse = 0
    case using = 1
    case usingWarn = 2
    case notEffect = 3
    case useFail = 4

    var badgeText: String? {
        switch self {
        case .notUse: return nil
        case .using: return "VPN 已连接"
        case .usingWarn: return "VPN 连接警告"
        case .notEffect: return "VPN 未生效"
        case .useFail: return "VPN 连接失败"
        }
    }

    var badgeTone: StatusBadgeView.StatusTone {
        switch self {
        case .notUse: return .neutral
        case .using: return .positive
        case .usingWarn, .useFail: return .warning
        case .notEffect: return .neutral
        }
    }
}

struct VPNClientUsingStatusItem: Decodable, Equatable, Hashable, Sendable {
    let mac: String
    let status: ClientsFlexibleInt

    enum CodingKeys: String, CodingKey {
        case mac
        case status
    }

    init(mac: String, status: ClientsFlexibleInt) {
        self.mac = mac
        self.status = status
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        mac = try c.decode(String.self, forKey: .mac)
        status = (try? c.decodeIfPresent(ClientsFlexibleInt.self, forKey: .status)) ?? ClientsFlexibleInt(0)
    }

    var normalizedMAC: String {
        ClientsValidation.normalizeMAC(mac) ?? mac.uppercased()
    }

    var usingState: VPNUsingState {
        VPNUsingState(rawValue: status.value) ?? .notUse
    }
}

struct VPNTunnelFrom: Decodable, Equatable, Hashable, Sendable {
    let type: String
    let macList: [String]

    enum CodingKeys: String, CodingKey {
        case type
        case macList = "mac_list"
    }

    init(type: String = "default", macList: [String] = []) {
        self.type = type
        self.macList = macList
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        type = (try? c.decodeIfPresent(String.self, forKey: .type)) ?? "default"
        macList = ((try? c.decodeIfPresent([String].self, forKey: .macList)) ?? [])
            .compactMap { ClientsValidation.normalizeMAC($0) ?? ($0.isEmpty ? nil : $0.uppercased()) }
    }
}

struct VPNTunnelVia: Decodable, Equatable, Hashable, Sendable {
    let via: String?
}

struct VPNTunnelSummary: Decodable, Equatable, Hashable, Identifiable, Sendable {
    var id: String {
        if let cfgID, !cfgID.isEmpty {
            return cfgID
        }
        return "\(tunnelID.stringValue)-\(name)"
    }

    let cfgID: String?
    let tunnelID: ClientsFlexibleID
    let name: String
    let enabled: Bool
    let killswitch: Bool
    let from: VPNTunnelFrom
    let via: VPNTunnelVia?

    enum CodingKeys: String, CodingKey {
        case cfgID = "id"
        case tunnelID = "tunnel_id"
        case name
        case enabled
        case killswitch
        case from
        case via
    }

    init(
        cfgID: String? = nil,
        tunnelID: ClientsFlexibleID,
        name: String = "",
        enabled: Bool = true,
        killswitch: Bool = false,
        from: VPNTunnelFrom = VPNTunnelFrom(),
        via: VPNTunnelVia? = nil
    ) {
        self.cfgID = cfgID
        self.tunnelID = tunnelID
        self.name = name
        self.enabled = enabled
        self.killswitch = killswitch
        self.from = from
        self.via = via
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        cfgID = try? c.decodeIfPresent(String.self, forKey: .cfgID)
        tunnelID = (try? c.decode(ClientsFlexibleID.self, forKey: .tunnelID)) ?? ClientsFlexibleID(0)
        name = (try? c.decodeIfPresent(String.self, forKey: .name)) ?? ""
        enabled = c.decodeFlexibleBoolValue(forKey: .enabled, default: false)
        killswitch = c.decodeFlexibleBoolValue(forKey: .killswitch, default: false)
        from = (try? c.decodeIfPresent(VPNTunnelFrom.self, forKey: .from)) ?? VPNTunnelFrom()
        via = try? c.decodeIfPresent(VPNTunnelVia.self, forKey: .via)
    }

    enum ImmutableReason: Equatable, Sendable {
        case mode
        case currentMacOnly

        var description: String {
            switch self {
            case .mode:
                return "策略类型不是按 MAC 匹配"
            case .currentMacOnly:
                return "该策略当前仅包含此设备，不能移除唯一 MAC"
            }
        }
    }

    var fromModeLabel: String {
        switch from.type {
        case "mac":
            return "按 MAC 允许"
        case "exclude_mac":
            return "排除 MAC"
        case "default":
            return "默认策略"
        case "interface":
            return "按接口匹配"
        default:
            return from.type
        }
    }

    var singleMacActionHint: String? {
        switch from.type {
        case "mac":
            return "勾选即加入该隧道的 MAC 列表（流量走此 VPN）"
        case "exclude_mac":
            return "勾选即加入该隧道的排除列表（流量不走此 VPN）"
        default:
            return nil
        }
    }

    func isIncludedInMACList(for mac: String) -> Bool {
        guard from.type == "mac" || from.type == "exclude_mac" else {
            return false
        }
        let target = ClientsValidation.normalizeMAC(mac) ?? mac.uppercased()
        return from.macList.contains(target)
    }

    func isSelected(for mac: String) -> Bool {
        isIncludedInMACList(for: mac)
    }

    func immutableReason(for mac: String) -> ImmutableReason? {
        let target = ClientsValidation.normalizeMAC(mac) ?? mac.uppercased()
        if from.type != "mac" && from.type != "exclude_mac" {
            return .mode
        }
        if from.macList.count == 1 && from.macList[0] == target {
            return .currentMacOnly
        }
        return nil
    }

    func isActionable(for mac: String) -> Bool {
        immutableReason(for: mac) == nil
    }
}

struct VPNTunnelListResponse: Decodable, Equatable, Sendable {
    let maxTunnels: Int?
    let globalEnabled: Bool
    let tunnels: [VPNTunnelSummary]
    let defaultTunnels: [VPNTunnelSummary]

    enum CodingKeys: String, CodingKey {
        case maxTunnels = "max_tunnels"
        case globalEnabled = "global_enabled"
        case tunnels
        case defaultTunnels = "default_tunnels"
    }

    init(
        maxTunnels: Int? = nil,
        globalEnabled: Bool = false,
        tunnels: [VPNTunnelSummary] = [],
        defaultTunnels: [VPNTunnelSummary] = []
    ) {
        self.maxTunnels = maxTunnels
        self.globalEnabled = globalEnabled
        self.tunnels = tunnels
        self.defaultTunnels = defaultTunnels
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        maxTunnels = c.decodeLossyOptionalInt(forKey: .maxTunnels)
        globalEnabled = c.decodeFlexibleBoolValue(forKey: .globalEnabled, default: false)
        tunnels = (try? c.decodeIfPresent([VPNTunnelSummary].self, forKey: .tunnels)) ?? []
        defaultTunnels = (try? c.decodeIfPresent([VPNTunnelSummary].self, forKey: .defaultTunnels)) ?? []
    }
}

struct VPNSetSingleMacParams: Encodable, Equatable, Sendable {
    let mac: String
    let tunnelIDList: [ClientsFlexibleID]

    enum CodingKeys: String, CodingKey {
        case mac
        case tunnelIDList = "tunnel_id_list"
    }
}

