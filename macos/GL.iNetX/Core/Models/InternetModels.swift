import Foundation

// MARK: - Internet Tolerant Codable Helpers

/// Decodes `Int`, finite `Double`, or numeric `String` (e.g. `"100"` -> `100`), encodes `Int`.
struct FlexibleInt: Codable, Equatable, Hashable, Sendable, ExpressibleByIntegerLiteral {
    let value: Int

    init(_ value: Int) {
        self.value = value
    }

    init(integerLiteral value: Int) {
        self.value = value
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let intVal = try? container.decode(Int.self) {
            self.value = intVal
            return
        }
        if let doubleVal = try? container.decode(Double.self),
           doubleVal.isFinite,
           doubleVal >= Double(Int.min),
           doubleVal <= Double(Int.max) {
            self.value = Int(doubleVal)
            return
        }
        if let strVal = try? container.decode(String.self) {
            let trimmed = strVal.trimmingCharacters(in: .whitespacesAndNewlines)
            if let intVal = Int(trimmed) {
                self.value = intVal
                return
            }
            if let doubleVal = Double(trimmed),
               doubleVal.isFinite,
               doubleVal >= Double(Int.min),
               doubleVal <= Double(Int.max) {
                self.value = Int(doubleVal)
                return
            }
        }
        throw DecodingError.dataCorruptedError(
            in: container,
            debugDescription: "Expected Int, finite Double, or numeric String"
        )
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(value)
    }
}

private extension KeyedDecodingContainer {
    func decodeLossyFlexibleIntIfPresent(forKey key: Key) -> FlexibleInt? {
        guard contains(key) else { return nil }
        if (try? decodeNil(forKey: key)) == true { return nil }
        return try? decode(FlexibleInt.self, forKey: key)
    }
}

private struct AnyInternetCodingKey: CodingKey {
    var stringValue: String
    var intValue: Int?

    init?(stringValue: String) {
        self.stringValue = stringValue
        self.intValue = nil
    }

    init?(intValue: Int) {
        self.stringValue = String(intValue)
        self.intValue = intValue
    }
}

// MARK: - F2.1 Ethernet WAN / WAN2 / USBWAN (`cable.*`, `network.check_wan_cable`)

enum CableWANType: String, CaseIterable, Identifiable, Sendable {
    case wan
    case secondwan
    case usbwan

    var id: String { rawValue }

    var title: String {
        switch self {
        case .wan: return "以太网 WAN"
        case .secondwan: return "以太网 WAN 2"
        case .usbwan: return "USB 以太网 WAN"
        }
    }

    var isSecondWAN: Bool { self == .secondwan }
    var isUSBWAN: Bool { self == .usbwan }
}

enum CableProtocol: String, CaseIterable, Identifiable, Codable, Sendable {
    case dhcp
    case pppoe
    case staticIP = "static"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dhcp: return "DHCP"
        case .pppoe: return "PPPoE"
        case .staticIP: return "静态 IP"
        }
    }
}

struct CableGetConfigParams: Encodable, Equatable, Sendable {
    let secondwan: Bool
    let usbwan: Bool
}

struct CableIPv4Config: Codable, Equatable, Sendable {
    var ip: String
    var netmask: String
    var gateway: String
    var dns: [String]

    init(ip: String = "", netmask: String = "", gateway: String = "", dns: [String] = []) {
        self.ip = ip
        self.netmask = netmask
        self.gateway = gateway
        self.dns = dns
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ip = try c.decodeIfPresent(String.self, forKey: .ip) ?? ""
        netmask = try c.decodeIfPresent(String.self, forKey: .netmask) ?? ""
        gateway = try c.decodeIfPresent(String.self, forKey: .gateway) ?? ""
        dns = try c.decodeIfPresent([String].self, forKey: .dns) ?? []
    }

    private enum CodingKeys: String, CodingKey {
        case ip, netmask, gateway, dns
    }
}

struct CableIPv6Config: Codable, Equatable, Sendable {
    var ip: String
    var gateway: String
    var dns: [String]

    init(ip: String = "", gateway: String = "", dns: [String] = []) {
        self.ip = ip
        self.gateway = gateway
        self.dns = dns
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ip = try c.decodeIfPresent(String.self, forKey: .ip) ?? ""
        gateway = try c.decodeIfPresent(String.self, forKey: .gateway) ?? ""
        dns = try c.decodeIfPresent([String].self, forKey: .dns) ?? []
    }

    private enum CodingKeys: String, CodingKey {
        case ip, gateway, dns
    }
}

struct CableConfigResponse: Decodable, Equatable, Sendable {
    let protocolType: String
    let ipv4: CableIPv4Config?
    let ipv6: CableIPv6Config?
    let username: String?
    let password: String?
    let vlanid: FlexibleInt?
    let ttl: FlexibleInt?
    let ttlIPv6: FlexibleInt?
    let mtu: FlexibleInt?

    enum CodingKeys: String, CodingKey {
        case protocolType = "protocol"
        case ipv4
        case ipv6
        case username
        case password
        case vlanid
        case ttl
        case ttlIPv6 = "ttl_ipv6"
        case mtu
    }

    init(
        protocolType: String = "dhcp",
        ipv4: CableIPv4Config? = nil,
        ipv6: CableIPv6Config? = nil,
        username: String? = nil,
        password: String? = nil,
        vlanid: FlexibleInt? = nil,
        ttl: FlexibleInt? = nil,
        ttlIPv6: FlexibleInt? = nil,
        mtu: FlexibleInt? = nil
    ) {
        self.protocolType = protocolType
        self.ipv4 = ipv4
        self.ipv6 = ipv6
        self.username = username
        self.password = password
        self.vlanid = vlanid
        self.ttl = ttl
        self.ttlIPv6 = ttlIPv6
        self.mtu = mtu
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        protocolType = try c.decodeIfPresent(String.self, forKey: .protocolType) ?? "dhcp"
        ipv4 = try c.decodeIfPresent(EmptyArrayOrObject<CableIPv4Config>.self, forKey: .ipv4)?.value

        if let wrapped = try? c.decodeIfPresent(EmptyArrayOrObject<CableIPv6Config>.self, forKey: .ipv6) {
            ipv6 = wrapped.value
        } else if let list = try? c.decodeIfPresent([CableIPv6Config].self, forKey: .ipv6) {
            ipv6 = list.first
        } else {
            ipv6 = nil
        }

        username = try c.decodeIfPresent(String.self, forKey: .username)
        password = try c.decodeIfPresent(String.self, forKey: .password)
        vlanid = c.decodeLossyFlexibleIntIfPresent(forKey: .vlanid)
        ttl = c.decodeLossyFlexibleIntIfPresent(forKey: .ttl)
        ttlIPv6 = c.decodeLossyFlexibleIntIfPresent(forKey: .ttlIPv6)
        mtu = c.decodeLossyFlexibleIntIfPresent(forKey: .mtu)
    }
}

struct CableSetConfigParams: Encodable, Equatable, Sendable {
    let protocolType: String
    let secondwan: Bool?
    let usbwan: Bool?
    let username: String?
    let password: String?
    let ipv4: CableIPv4Config?
    let ipv6: CableIPv6Config?
    let vlanid: Int?
    let ttl: Int?
    let ttlIPv6: Int?
    let mtu: Int?

    enum CodingKeys: String, CodingKey {
        case protocolType = "protocol"
        case secondwan
        case usbwan
        case username
        case password
        case ipv4
        case ipv6
        case vlanid
        case ttl
        case ttlIPv6 = "ttl_ipv6"
        case mtu
    }

    init(
        protocolType: String,
        secondwan: Bool? = nil,
        usbwan: Bool? = nil,
        username: String? = nil,
        password: String? = nil,
        ipv4: CableIPv4Config? = nil,
        ipv6: CableIPv6Config? = nil,
        vlanid: Int? = nil,
        ttl: Int? = nil,
        ttlIPv6: Int? = nil,
        mtu: Int? = nil
    ) {
        self.protocolType = protocolType
        self.secondwan = secondwan
        self.usbwan = usbwan
        self.username = username
        self.password = password
        self.ipv4 = ipv4
        self.ipv6 = ipv6
        self.vlanid = vlanid
        self.ttl = ttl
        self.ttlIPv6 = ttlIPv6
        self.mtu = mtu
    }
}

struct CableIPv4Status: Codable, Equatable, Sendable {
    let ip: String?
    let gateway: String?
    let dns: [String]?

    init(ip: String? = nil, gateway: String? = nil, dns: [String]? = nil) {
        self.ip = ip
        self.gateway = gateway
        self.dns = dns
    }
}

struct CableIPv6Status: Codable, Equatable, Sendable {
    let ip: String?
    let gateway: String?
    let dns: [String]?

    init(ip: String? = nil, gateway: String? = nil, dns: [String]? = nil) {
        self.ip = ip
        self.gateway = gateway
        self.dns = dns
    }
}

struct CableNestedWANStatus: Decodable, Equatable, Sendable {
    let status: Int?
    let mode: Int?
    let protocolType: String?
    let ipv4: CableIPv4Status?
    let ipv6: [CableIPv6Status]?
    let log: String?
    let errCode: Int?
    let errMsg: String?

    var isSupported: Bool {
        errCode == nil
    }

    enum CodingKeys: String, CodingKey {
        case status
        case mode
        case protocolType = "protocol"
        case ipv4
        case ipv6
        case log
        case errCode = "err_code"
        case errMsg = "err_msg"
    }

    init(
        status: Int? = nil,
        mode: Int? = nil,
        protocolType: String? = nil,
        ipv4: CableIPv4Status? = nil,
        ipv6: [CableIPv6Status]? = nil,
        log: String? = nil,
        errCode: Int? = nil,
        errMsg: String? = nil
    ) {
        self.status = status
        self.mode = mode
        self.protocolType = protocolType
        self.ipv4 = ipv4
        self.ipv6 = ipv6
        self.log = log
        self.errCode = errCode
        self.errMsg = errMsg
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        status = try c.decodeIfPresent(Int.self, forKey: .status)
        mode = try c.decodeIfPresent(Int.self, forKey: .mode)
        protocolType = try c.decodeIfPresent(String.self, forKey: .protocolType)
        ipv4 = try c.decodeIfPresent(EmptyArrayOrObject<CableIPv4Status>.self, forKey: .ipv4)?.value
        ipv6 = Self.decodeIPv6Array(from: c, forKey: .ipv6)
        log = try c.decodeIfPresent(String.self, forKey: .log)
        errCode = try c.decodeIfPresent(Int.self, forKey: .errCode)
        errMsg = try c.decodeIfPresent(String.self, forKey: .errMsg)
    }

    fileprivate static func decodeIPv6Array<K: CodingKey>(
        from container: KeyedDecodingContainer<K>,
        forKey key: K
    ) -> [CableIPv6Status]? {
        if let array = try? container.decodeIfPresent([CableIPv6Status].self, forKey: key) {
            return array
        }
        if let single = try? container.decodeIfPresent(CableIPv6Status.self, forKey: key) {
            return [single]
        }
        return nil
    }
}

struct CableStatusResponse: Decodable, Equatable, Sendable {
    let status: Int?
    let mode: Int?
    let protocolType: String?
    let ipv4: CableIPv4Status?
    let ipv6: [CableIPv6Status]?
    let log: String?
    let passthrough: CableIPv4Status?
    let secondwan: CableNestedWANStatus?
    let usbwan: CableNestedWANStatus?
    let noLan: Int?

    enum CodingKeys: String, CodingKey {
        case status
        case mode
        case protocolType = "protocol"
        case ipv4
        case ipv6
        case log
        case passthrough
        case secondwan
        case usbwan
        case noLan = "no_lan"
    }

    init(
        status: Int? = nil,
        mode: Int? = nil,
        protocolType: String? = nil,
        ipv4: CableIPv4Status? = nil,
        ipv6: [CableIPv6Status]? = nil,
        log: String? = nil,
        passthrough: CableIPv4Status? = nil,
        secondwan: CableNestedWANStatus? = nil,
        usbwan: CableNestedWANStatus? = nil,
        noLan: Int? = nil
    ) {
        self.status = status
        self.mode = mode
        self.protocolType = protocolType
        self.ipv4 = ipv4
        self.ipv6 = ipv6
        self.log = log
        self.passthrough = passthrough
        self.secondwan = secondwan
        self.usbwan = usbwan
        self.noLan = noLan
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        status = try c.decodeIfPresent(Int.self, forKey: .status)
        mode = try c.decodeIfPresent(Int.self, forKey: .mode)
        protocolType = try c.decodeIfPresent(String.self, forKey: .protocolType)
        ipv4 = try c.decodeIfPresent(EmptyArrayOrObject<CableIPv4Status>.self, forKey: .ipv4)?.value
        ipv6 = CableNestedWANStatus.decodeIPv6Array(from: c, forKey: .ipv6)
        log = try c.decodeIfPresent(String.self, forKey: .log)
        passthrough = try c.decodeIfPresent(EmptyArrayOrObject<CableIPv4Status>.self, forKey: .passthrough)?.value
        secondwan = try c.decodeIfPresent(EmptyArrayOrObject<CableNestedWANStatus>.self, forKey: .secondwan)?.value
        usbwan = try c.decodeIfPresent(EmptyArrayOrObject<CableNestedWANStatus>.self, forKey: .usbwan)?.value
        noLan = try c.decodeIfPresent(Int.self, forKey: .noLan)
    }

    func nestedStatus(for wanType: CableWANType) -> CableNestedWANStatus? {
        switch wanType {
        case .wan:
            return CableNestedWANStatus(
                status: status,
                mode: mode,
                protocolType: protocolType,
                ipv4: ipv4,
                ipv6: ipv6,
                log: log
            )
        case .secondwan:
            return secondwan
        case .usbwan:
            return usbwan
        }
    }
}

struct CableInitStatusResponse: Decodable, Equatable, Sendable {
    let wan: Bool?
    let proto: String?
    let internet: Bool?
    let lan: Bool?
}

struct CableProtoDetectResponse: Decodable, Equatable, Sendable {
    let suggestProto: String?
    let internet: Bool?

    enum CodingKeys: String, CodingKey {
        case suggestProto = "suggest_proto"
        case internet
    }
}

struct CablePortMacConfig: Codable, Equatable, Sendable {
    let mode: String?
    let macaddr: String?
    let defmacaddr: String?
}

struct CablePortConfigItem: Decodable, Equatable, Identifiable, Sendable {
    var id: String { name }

    let name: String
    let mode: String
    let defaultMode: String?
    let silk: String?
    let portOrientation: String?
    let portGroup: String?
    let supportWan: String?
    let macaddr: CablePortMacConfig?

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
        macaddr: CablePortMacConfig? = nil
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
        name = try c.decode(String.self, forKey: .name)
        mode = try c.decode(String.self, forKey: .mode)
        defaultMode = try c.decodeIfPresent(String.self, forKey: .defaultMode)
        silk = try c.decodeIfPresent(String.self, forKey: .silk)
        portOrientation = try c.decodeIfPresent(String.self, forKey: .portOrientation)
        portGroup = try c.decodeIfPresent(String.self, forKey: .portGroup)
        supportWan = try c.decodeIfPresent(String.self, forKey: .supportWan)
        macaddr = try c.decodeIfPresent(EmptyArrayOrObject<CablePortMacConfig>.self, forKey: .macaddr)?.value
    }
}

struct CablePortsConfigResponse: Decodable, Equatable, Sendable {
    let ports: [CablePortConfigItem]

    init(ports: [CablePortConfigItem] = []) {
        self.ports = ports
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ports = try c.decodeIfPresent([CablePortConfigItem].self, forKey: .ports) ?? []
    }

    private enum CodingKeys: String, CodingKey {
        case ports
    }
}

/// Shared across F2.1 (`cable.*`) and F2.4 (`netmode.*`) pre-flight checks.
struct CheckWANCableRequest: Encodable, Equatable, Sendable {
    let secondwan: Bool?
    let usbwan: Bool?

    init(secondwan: Bool? = nil, usbwan: Bool? = nil) {
        self.secondwan = secondwan
        self.usbwan = usbwan
    }
}

struct CheckWANCableResponse: Decodable, Equatable, Sendable {
    let cableEnabled: Bool
    let cableInserted: Bool?
    let maccloneEnabled: Bool

    enum CodingKeys: String, CodingKey {
        case cableEnabled = "cable_enabled"
        case cableInserted = "cable_inserted"
        case maccloneEnabled = "macclone_enabled"
    }

    init(cableEnabled: Bool = false, cableInserted: Bool? = nil, maccloneEnabled: Bool = false) {
        self.cableEnabled = cableEnabled
        self.cableInserted = cableInserted
        self.maccloneEnabled = maccloneEnabled
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        cableEnabled = try c.decodeIfPresent(Bool.self, forKey: .cableEnabled) ?? false
        cableInserted = try c.decodeIfPresent(Bool.self, forKey: .cableInserted)
        maccloneEnabled = try c.decodeIfPresent(Bool.self, forKey: .maccloneEnabled) ?? false
    }
}

// MARK: - F2.2 Wi-Fi Repeater (`repeater.*`)

private struct RepeaterMacAddressObject: Decodable {
    let macaddr: String?
}

private struct RepeaterIPv6ObjectShape: Decodable {
    let ip: [String]?
    let gateway: String?
    let dns: [String]?
}

struct RepeaterConfigResponse: Decodable, Equatable, Sendable {
    let auto: Bool
    let lockBand: String?
    let dfsSupport: Bool?
    let smartReconnect: Bool?
    let ttl: FlexibleInt?
    let ttlIPv6: FlexibleInt?
    let mtu: FlexibleInt?
    let macaddr: String?

    enum CodingKeys: String, CodingKey {
        case auto
        case lockBand = "lock_band"
        case dfsSupport = "dfs_support"
        case smartReconnect = "smart_reconnect"
        case ttl
        case ttlIPv6 = "ttl_ipv6"
        case mtu
        case macaddr
    }

    init(
        auto: Bool = true,
        lockBand: String? = nil,
        dfsSupport: Bool? = nil,
        smartReconnect: Bool? = nil,
        ttl: FlexibleInt? = nil,
        ttlIPv6: FlexibleInt? = nil,
        mtu: FlexibleInt? = nil,
        macaddr: String? = nil
    ) {
        self.auto = auto
        self.lockBand = lockBand
        self.dfsSupport = dfsSupport
        self.smartReconnect = smartReconnect
        self.ttl = ttl
        self.ttlIPv6 = ttlIPv6
        self.mtu = mtu
        self.macaddr = macaddr
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        auto = try c.decodeIfPresent(Bool.self, forKey: .auto) ?? false
        lockBand = try c.decodeIfPresent(String.self, forKey: .lockBand)
        dfsSupport = try c.decodeIfPresent(Bool.self, forKey: .dfsSupport)
        smartReconnect = try c.decodeIfPresent(Bool.self, forKey: .smartReconnect)
        ttl = c.decodeLossyFlexibleIntIfPresent(forKey: .ttl)
        ttlIPv6 = c.decodeLossyFlexibleIntIfPresent(forKey: .ttlIPv6)
        mtu = c.decodeLossyFlexibleIntIfPresent(forKey: .mtu)

        if let macStr = try? c.decodeIfPresent(String.self, forKey: .macaddr) {
            macaddr = macStr
        } else if let macObj = try? c.decodeIfPresent(RepeaterMacAddressObject.self, forKey: .macaddr) {
            macaddr = macObj.macaddr
        } else {
            macaddr = nil
        }
    }
}

struct RepeaterSetConfigParams: Encodable, Equatable, Sendable {
    let auto: Bool
    /// Pass `nil` when unlocked (`""`) so `"lock_band"` is omitted from encoded JSON.
    let lockBand: String?

    enum CodingKeys: String, CodingKey {
        case auto
        case lockBand = "lock_band"
    }
}

struct RepeaterPortalInfo: Codable, Equatable, Sendable {
    let voucher: String?
    let password: String?
    let authMode: Int?
    let username: String?

    enum CodingKeys: String, CodingKey {
        case voucher
        case password
        case authMode = "auth_mode"
        case username
    }
}

struct RepeaterMacConfig: Codable, Equatable, Sendable {
    var mode: String
    var macaddr: String?
    var update: String?
    var period: Int?

    init(mode: String = "default", macaddr: String? = nil, update: String? = nil, period: Int? = nil) {
        self.mode = mode
        self.macaddr = macaddr
        self.update = update
        self.period = period
    }
}

struct RepeaterActiveConfig: Decodable, Equatable, Sendable {
    let ssid: String?
    let autoPortal: Bool?
    let disguise: Bool?
    let macaddr: RepeaterMacConfig?

    enum CodingKeys: String, CodingKey {
        case ssid
        case autoPortal = "auto_portal"
        case disguise
        case macaddr
    }

    init(
        ssid: String? = nil,
        autoPortal: Bool? = nil,
        disguise: Bool? = nil,
        macaddr: RepeaterMacConfig? = nil
    ) {
        self.ssid = ssid
        self.autoPortal = autoPortal
        self.disguise = disguise
        self.macaddr = macaddr
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ssid = try c.decodeIfPresent(String.self, forKey: .ssid)
        autoPortal = try c.decodeIfPresent(Bool.self, forKey: .autoPortal)
        disguise = try c.decodeIfPresent(Bool.self, forKey: .disguise)
        macaddr = try c.decodeIfPresent(EmptyArrayOrObject<RepeaterMacConfig>.self, forKey: .macaddr)?.value
    }
}

struct RepeaterStatusResponse: Decodable, Equatable, Sendable {
    let state: Int
    let running: Bool?
    let stateS: String?
    let failType: String?
    let eap: Bool?
    let ssid: String?
    let bssid: String?
    let band: String?
    let channel: Int?
    let signal: Int?
    let dfs: Bool?
    let portal: Bool?
    let portalURL: String?
    let bareMode: Bool?
    let mloDevice: String?
    let portalInfo: RepeaterPortalInfo?
    let config: RepeaterActiveConfig?
    let ipv4: CableIPv4Status?
    let ipv6Entries: [CableIPv6Status]

    enum CodingKeys: String, CodingKey {
        case state
        case running
        case stateS = "state_s"
        case failType = "fail_type"
        case eap
        case ssid
        case bssid
        case band
        case channel
        case signal
        case dfs
        case portal
        case portalURL = "portal_url"
        case bareMode = "bare_mode"
        case mloDevice = "mlo_device"
        case portalInfo = "portal_info"
        case config
        case ipv4
        case ipv6
    }

    init(
        state: Int = 0,
        running: Bool? = nil,
        stateS: String? = nil,
        failType: String? = nil,
        eap: Bool? = nil,
        ssid: String? = nil,
        bssid: String? = nil,
        band: String? = nil,
        channel: Int? = nil,
        signal: Int? = nil,
        dfs: Bool? = nil,
        portal: Bool? = nil,
        portalURL: String? = nil,
        bareMode: Bool? = nil,
        mloDevice: String? = nil,
        portalInfo: RepeaterPortalInfo? = nil,
        config: RepeaterActiveConfig? = nil,
        ipv4: CableIPv4Status? = nil,
        ipv6Entries: [CableIPv6Status] = []
    ) {
        self.state = state
        self.running = running
        self.stateS = stateS
        self.failType = failType
        self.eap = eap
        self.ssid = ssid
        self.bssid = bssid
        self.band = band
        self.channel = channel
        self.signal = signal
        self.dfs = dfs
        self.portal = portal
        self.portalURL = portalURL
        self.bareMode = bareMode
        self.mloDevice = mloDevice
        self.portalInfo = portalInfo
        self.config = config
        self.ipv4 = ipv4
        self.ipv6Entries = ipv6Entries
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        state = try c.decodeIfPresent(Int.self, forKey: .state) ?? 0
        running = try c.decodeIfPresent(Bool.self, forKey: .running)
        stateS = try c.decodeIfPresent(String.self, forKey: .stateS)
        failType = try c.decodeIfPresent(String.self, forKey: .failType)
        eap = try c.decodeIfPresent(Bool.self, forKey: .eap)
        ssid = try c.decodeIfPresent(String.self, forKey: .ssid)
        bssid = try c.decodeIfPresent(String.self, forKey: .bssid)
        band = try c.decodeIfPresent(String.self, forKey: .band)
        channel = try c.decodeIfPresent(Int.self, forKey: .channel)
        signal = try c.decodeIfPresent(Int.self, forKey: .signal)
        dfs = try c.decodeIfPresent(Bool.self, forKey: .dfs)
        portal = try c.decodeIfPresent(Bool.self, forKey: .portal)
        portalURL = try c.decodeIfPresent(String.self, forKey: .portalURL)
        bareMode = try c.decodeIfPresent(Bool.self, forKey: .bareMode)
        mloDevice = try c.decodeIfPresent(String.self, forKey: .mloDevice)
        portalInfo = try c.decodeIfPresent(EmptyArrayOrObject<RepeaterPortalInfo>.self, forKey: .portalInfo)?.value
        config = try c.decodeIfPresent(EmptyArrayOrObject<RepeaterActiveConfig>.self, forKey: .config)?.value
        ipv4 = try c.decodeIfPresent(EmptyArrayOrObject<CableIPv4Status>.self, forKey: .ipv4)?.value

        if let array = try? c.decodeIfPresent([CableIPv6Status].self, forKey: .ipv6) {
            ipv6Entries = array
        } else if let obj = try? c.decodeIfPresent(RepeaterIPv6ObjectShape.self, forKey: .ipv6) {
            let ips = obj.ip ?? []
            if ips.isEmpty {
                if obj.gateway != nil || !(obj.dns?.isEmpty ?? true) {
                    ipv6Entries = [CableIPv6Status(ip: nil, gateway: obj.gateway, dns: obj.dns)]
                } else {
                    ipv6Entries = []
                }
            } else {
                ipv6Entries = ips.map { CableIPv6Status(ip: $0, gateway: obj.gateway, dns: obj.dns) }
            }
        } else {
            ipv6Entries = []
        }
    }
}

enum RepeaterSecurityMode: String, CaseIterable, Identifiable, Sendable {
    case open
    case psk
    case enterpriseEAP

    var id: String { rawValue }

    var title: String {
        switch self {
        case .open: return "开放网络"
        case .psk: return "WPA/WPA2/WPA3 PSK"
        case .enterpriseEAP: return "802.1X 企业认证"
        }
    }
}

struct RepeaterEncryption: Codable, Equatable, Sendable {
    let enabled: Bool?
    let description: String?

    var securityMode: RepeaterSecurityMode {
        guard enabled == true else { return .open }
        if let desc = description,
           desc.localizedCaseInsensitiveContains("802.1X")
           || desc.localizedCaseInsensitiveContains("EAP") {
            return .enterpriseEAP
        }
        return .psk
    }

    init(enabled: Bool? = nil, description: String? = nil) {
        self.enabled = enabled
        self.description = description
    }

    init(from decoder: Decoder) throws {
        if let unkeyed = try? decoder.unkeyedContainer(), unkeyed.isAtEnd {
            enabled = false
            description = nil
            return
        }
        if let single = try? decoder.singleValueContainer(),
           let str = try? single.decode(String.self) {
            let trimmed = str.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty || trimmed.caseInsensitiveCompare("none") == .orderedSame {
                enabled = false
                description = trimmed
            } else {
                enabled = true
                description = trimmed
            }
            return
        }

        let c = try decoder.container(keyedBy: CodingKeys.self)
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled)
        description = try c.decodeIfPresent(String.self, forKey: .description)
    }

    private enum CodingKeys: String, CodingKey {
        case enabled, description
    }
}

/// Shared between F2.2 (`repeater.*`) and F2.4 (`netmode.*` Relay/WDS).
struct RepeaterScanAP: Decodable, Equatable, Identifiable, Sendable {
    var id: String { "\(ssid)|\(bssid)|\(band)|\(channel)" }

    let ssid: String
    let bssid: String
    let band: String
    let channel: Int
    let signal: Int
    let dfs: Bool?
    let saved: Bool?
    let mloSupport: Bool?
    let device: String?
    let encryption: RepeaterEncryption?

    var securityMode: RepeaterSecurityMode {
        encryption?.securityMode ?? .open
    }

    enum CodingKeys: String, CodingKey {
        case ssid
        case bssid
        case band
        case channel
        case signal
        case dfs
        case saved
        case mloSupport = "mlo_support"
        case device
        case encryption
    }

    init(
        ssid: String,
        bssid: String = "",
        band: String = "2g",
        channel: Int = 1,
        signal: Int = -60,
        dfs: Bool? = nil,
        saved: Bool? = nil,
        mloSupport: Bool? = nil,
        device: String? = nil,
        encryption: RepeaterEncryption? = nil
    ) {
        self.ssid = ssid
        self.bssid = bssid
        self.band = band
        self.channel = channel
        self.signal = signal
        self.dfs = dfs
        self.saved = saved
        self.mloSupport = mloSupport
        self.device = device
        self.encryption = encryption
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ssid = try c.decodeIfPresent(String.self, forKey: .ssid) ?? ""
        bssid = try c.decodeIfPresent(String.self, forKey: .bssid) ?? ""
        band = try c.decodeIfPresent(String.self, forKey: .band) ?? ""
        channel = try c.decodeIfPresent(Int.self, forKey: .channel) ?? 0
        signal = try c.decodeIfPresent(Int.self, forKey: .signal) ?? -100
        dfs = try c.decodeIfPresent(Bool.self, forKey: .dfs)
        saved = try c.decodeIfPresent(Bool.self, forKey: .saved)
        mloSupport = try c.decodeIfPresent(Bool.self, forKey: .mloSupport)
        device = try c.decodeIfPresent(String.self, forKey: .device)
        encryption = try c.decodeIfPresent(RepeaterEncryption.self, forKey: .encryption)
    }
}

struct RepeaterScanParams: Encodable, Equatable, Sendable {
    let allBand: Bool?
    let refresh: Bool?
    let dfs: Bool?

    enum CodingKeys: String, CodingKey {
        case allBand = "all_band"
        case refresh
        case dfs
    }

    init(allBand: Bool? = nil, refresh: Bool? = nil, dfs: Bool? = nil) {
        self.allBand = allBand
        self.refresh = refresh
        self.dfs = dfs
    }
}

struct RepeaterScanResponse: Decodable, Equatable, Sendable {
    let res: [RepeaterScanAP]

    init(res: [RepeaterScanAP] = []) {
        self.res = res
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        res = try c.decodeIfPresent([RepeaterScanAP].self, forKey: .res) ?? []
    }

    private enum CodingKeys: String, CodingKey {
        case res
    }
}

struct RepeaterSavedAP: Decodable, Equatable, Identifiable, Sendable {
    var id: String { ssid }

    let ssid: String
    let bssid: String?
    let band: String?
    let channel: Int?
    let key: String?
    let identity: String?
    let protocolType: String?
    let ip: String?
    let netmask: String?
    let gateway: String?
    let dns: [String]?
    let ttl: FlexibleInt?
    let ttlIPv6: FlexibleInt?
    let mtu: FlexibleInt?
    let disguise: Bool?
    let autoPortal: Bool?
    let dfs: Bool?
    let macaddr: RepeaterMacConfig?
    let portalInfo: RepeaterPortalInfo?

    enum CodingKeys: String, CodingKey {
        case ssid
        case bssid
        case band
        case channel
        case key
        case identity
        case protocolType = "protocol"
        case ip
        case netmask
        case gateway
        case dns
        case ttl
        case ttlIPv6 = "ttl_ipv6"
        case mtu
        case disguise
        case autoPortal = "auto_portal"
        case dfs
        case macaddr
        case portalInfo = "portal_info"
    }

    init(
        ssid: String,
        bssid: String? = nil,
        band: String? = nil,
        channel: Int? = nil,
        key: String? = nil,
        identity: String? = nil,
        protocolType: String? = nil,
        ip: String? = nil,
        netmask: String? = nil,
        gateway: String? = nil,
        dns: [String]? = nil,
        ttl: FlexibleInt? = nil,
        ttlIPv6: FlexibleInt? = nil,
        mtu: FlexibleInt? = nil,
        disguise: Bool? = nil,
        autoPortal: Bool? = nil,
        dfs: Bool? = nil,
        macaddr: RepeaterMacConfig? = nil,
        portalInfo: RepeaterPortalInfo? = nil
    ) {
        self.ssid = ssid
        self.bssid = bssid
        self.band = band
        self.channel = channel
        self.key = key
        self.identity = identity
        self.protocolType = protocolType
        self.ip = ip
        self.netmask = netmask
        self.gateway = gateway
        self.dns = dns
        self.ttl = ttl
        self.ttlIPv6 = ttlIPv6
        self.mtu = mtu
        self.disguise = disguise
        self.autoPortal = autoPortal
        self.dfs = dfs
        self.macaddr = macaddr
        self.portalInfo = portalInfo
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ssid = try c.decode(String.self, forKey: .ssid)
        bssid = try c.decodeIfPresent(String.self, forKey: .bssid)
        band = try c.decodeIfPresent(String.self, forKey: .band)
        channel = try c.decodeIfPresent(Int.self, forKey: .channel)
        key = try c.decodeIfPresent(String.self, forKey: .key)
        identity = try c.decodeIfPresent(String.self, forKey: .identity)
        protocolType = try c.decodeIfPresent(String.self, forKey: .protocolType)
        ip = try c.decodeIfPresent(String.self, forKey: .ip)
        netmask = try c.decodeIfPresent(String.self, forKey: .netmask)
        gateway = try c.decodeIfPresent(String.self, forKey: .gateway)
        dns = try c.decodeIfPresent([String].self, forKey: .dns)
        ttl = c.decodeLossyFlexibleIntIfPresent(forKey: .ttl)
        ttlIPv6 = c.decodeLossyFlexibleIntIfPresent(forKey: .ttlIPv6)
        mtu = c.decodeLossyFlexibleIntIfPresent(forKey: .mtu)
        disguise = try c.decodeIfPresent(Bool.self, forKey: .disguise)
        autoPortal = try c.decodeIfPresent(Bool.self, forKey: .autoPortal)
        dfs = try c.decodeIfPresent(Bool.self, forKey: .dfs)
        macaddr = try c.decodeIfPresent(EmptyArrayOrObject<RepeaterMacConfig>.self, forKey: .macaddr)?.value
        portalInfo = try c.decodeIfPresent(EmptyArrayOrObject<RepeaterPortalInfo>.self, forKey: .portalInfo)?.value
    }
}

struct RepeaterSavedAPListResponse: Decodable, Equatable, Sendable {
    let res: [RepeaterSavedAP]

    init(res: [RepeaterSavedAP] = []) {
        self.res = res
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        res = try c.decodeIfPresent([RepeaterSavedAP].self, forKey: .res) ?? []
    }

    private enum CodingKeys: String, CodingKey {
        case res
    }
}

struct RepeaterConnectParams: Encodable, Equatable, Sendable {
    let ssid: String
    let remember: Bool
    let protocolType: String
    let disguise: Bool
    let autoPortal: Bool
    let key: String?
    let identity: String?
    let bssid: String?
    let band: String?
    let channel: Int?
    let device: String?
    let macaddr: RepeaterMacConfig?
    let ip: String?
    let netmask: String?
    let gateway: String?
    let dns: [String]?
    let ttl: Int?
    let ttlIPv6: Int?
    let mtu: Int?

    enum CodingKeys: String, CodingKey {
        case ssid
        case remember
        case protocolType = "protocol"
        case disguise
        case autoPortal = "auto_portal"
        case key
        case identity
        case bssid
        case band
        case channel
        case device
        case macaddr
        case ip
        case netmask
        case gateway
        case dns
        case ttl
        case ttlIPv6 = "ttl_ipv6"
        case mtu
    }
}

struct RepeaterRemoveSavedAPParams: Encodable, Equatable, Sendable {
    let ssid: String
}

struct RepeaterChannelPrompt: Codable, Equatable, Sendable {
    let chanPromptEn: Bool?
    let popupPromptEn: Bool?

    enum CodingKeys: String, CodingKey {
        case chanPromptEn = "chan_prompt_en"
        case popupPromptEn = "popup_prompt_en"
    }
}

// MARK: - F2.3 USB Tethering (`tethering.*`) & Conditional USB Modem (`modem.*`)

struct TetheringDevice: Decodable, Equatable, Identifiable, Sendable {
    var id: String { device }

    let device: String
    let use: Bool
    /// `0` = Android, `1` = iOS, `2` = Unknown
    let type: Int

    var deviceTypeLabel: String {
        switch type {
        case 0: return "Android"
        case 1: return "iOS"
        default: return "USB 设备"
        }
    }
}

struct TetheringStatusResponse: Decodable, Equatable, Sendable {
    /// `0` = disconnected, `1` = connected, `2` = connecting
    let status: Int
    let devices: [TetheringDevice]
    let ipv4: CableIPv4Status?
    let ipv6: CableIPv6Status?

    enum CodingKeys: String, CodingKey {
        case status, devices, ipv4, ipv6
    }

    init(
        status: Int = 0,
        devices: [TetheringDevice] = [],
        ipv4: CableIPv4Status? = nil,
        ipv6: CableIPv6Status? = nil
    ) {
        self.status = status
        self.devices = devices
        self.ipv4 = ipv4
        self.ipv6 = ipv6
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        status = try c.decodeIfPresent(Int.self, forKey: .status) ?? 0
        devices = try c.decodeIfPresent([TetheringDevice].self, forKey: .devices) ?? []
        ipv4 = try c.decodeIfPresent(EmptyArrayOrObject<CableIPv4Status>.self, forKey: .ipv4)?.value
        if let single = try? c.decodeIfPresent(CableIPv6Status.self, forKey: .ipv6) {
            ipv6 = single
        } else if let list = try? c.decodeIfPresent([CableIPv6Status].self, forKey: .ipv6) {
            ipv6 = list.first
        } else {
            ipv6 = nil
        }
    }
}

struct TetheringConfig: Decodable, Equatable, Sendable {
    let device: String?
    let ttl: FlexibleInt?
    let ttlIPv6: FlexibleInt?
    let mtu: FlexibleInt?

    enum CodingKeys: String, CodingKey {
        case device
        case ttl
        case ttlIPv6 = "ttl_ipv6"
        case mtu
    }

    init(
        device: String? = nil,
        ttl: FlexibleInt? = nil,
        ttlIPv6: FlexibleInt? = nil,
        mtu: FlexibleInt? = nil
    ) {
        self.device = device
        self.ttl = ttl
        self.ttlIPv6 = ttlIPv6
        self.mtu = mtu
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        device = try c.decodeIfPresent(String.self, forKey: .device)
        ttl = c.decodeLossyFlexibleIntIfPresent(forKey: .ttl)
        ttlIPv6 = c.decodeLossyFlexibleIntIfPresent(forKey: .ttlIPv6)
        mtu = c.decodeLossyFlexibleIntIfPresent(forKey: .mtu)
    }
}

struct TetheringConnectParams: Encodable, Equatable, Sendable {
    let device: String
    let ttl: Int?
    let ttlIPv6: Int?
    let mtu: Int?

    enum CodingKeys: String, CodingKey {
        case device
        case ttl
        case ttlIPv6 = "ttl_ipv6"
        case mtu
    }
}

// MARK: Conditional USB Cellular Modem (`modem.*`)

struct ModemSimCardInfo: Decodable, Equatable, Identifiable, Sendable {
    var id: Int { slot }

    let slot: Int
    /// `0` = Physical SIM, `1` = eSIM (excluded on MT3600BE)
    let type: Int?
    let status: Int?
    let iccid: String?
    let carrier: String?
    let phoneNumber: String?
    let apn: String?
    let dialStatus: Int?
    let technology: Int?
    let pinCounter: Int?
    let trafficTotal: FlexibleInt64?
    let trafficThreshold: FlexibleInt64?
    let name: String?

    enum CodingKeys: String, CodingKey {
        case slot
        case type
        case status
        case iccid
        case carrier
        case phoneNumber = "phone_number"
        case apn
        case dialStatus = "dial_status"
        case technology
        case pinCounter = "pin_counter"
        case trafficTotal = "traffic_total"
        case trafficThreshold = "traffic_threshold"
        case name
    }
}

struct ModemDeviceInfo: Decodable, Equatable, Identifiable, Sendable {
    var id: String { bus }

    let bus: String
    /// `0` = built-in, `1` = USB modem, `2` = unsupported
    let type: Int?
    let vendor: String?
    let name: String?
    let version: String?
    let status: Int?
    let currentSimSlot: Int?
    let dialEnable: Bool?
    let simcard: [ModemSimCardInfo]?

    enum CodingKeys: String, CodingKey {
        case bus
        case type
        case vendor
        case name
        case version
        case status
        case currentSimSlot = "current_sim_slot"
        case dialEnable = "dial_enable"
        case simcard
    }
}

/// Decodes BOTH top-level `[ModemDeviceInfo]` (live MT3600BE returns `[]`) AND `{"modems": [...]}`.
struct ModemModemsInfoResult: Decodable, Equatable, Sendable, NullResultRepresentable {
    static var nullResultValue: ModemModemsInfoResult { ModemModemsInfoResult(modems: []) }

    let modems: [ModemDeviceInfo]

    init(modems: [ModemDeviceInfo] = []) {
        self.modems = modems
    }

    init(from decoder: Decoder) throws {
        if let single = try? decoder.singleValueContainer(), single.decodeNil() {
            modems = []
            return
        }
        if let list = try? [ModemDeviceInfo](from: decoder) {
            modems = list
            return
        }
        let c = try decoder.container(keyedBy: CodingKeys.self)
        modems = try c.decodeIfPresent([ModemDeviceInfo].self, forKey: .modems) ?? []
    }

    private enum CodingKeys: String, CodingKey {
        case modems
    }
}

struct ModemSimStatusResult: Decodable, Equatable, Sendable {
    let sims: [ModemSimCardInfo]?
}

struct ModemActiveSlotParam: Encodable, Equatable, Sendable {
    let bus: String
    let slot: Int
    let iccid: String
}

struct ModemProfileListParams: Encodable, Equatable, Sendable {
    let activeSlots: [ModemActiveSlotParam]

    enum CodingKeys: String, CodingKey {
        case activeSlots = "active_slots"
    }
}

struct ModemProfile: Codable, Equatable, Identifiable, Sendable {
    var id: String { "\(profileID?.value ?? -1)-\(name)" }

    let profileID: FlexibleInt?
    let name: String
    let apn: String?
    let protocolType: String?
    let device: String?
    let service: String?
    let auth: String?
    let username: String?
    let password: String?
    let dialNumber: String?
    let ipType: Int?
    let roaming: Bool?
    let ttl: Int?
    let hl: Int?
    let mtu: Int?
    let networkMode: String?

    enum CodingKeys: String, CodingKey {
        case profileID = "id"
        case name
        case apn
        case protocolType = "protocol"
        case device
        case service
        case auth
        case username
        case password
        case dialNumber = "dial_number"
        case ipType = "ip_type"
        case roaming
        case ttl
        case hl
        case mtu
        case networkMode = "network_mode"
    }
}

struct ModemSimConfig: Codable, Equatable, Sendable {
    var protocolType: String?
    var apn: String?
    var ttl: FlexibleInt?
    var hl: FlexibleInt?
    var mtu: FlexibleInt?
    var ipType: Int?
    var auth: String?
    var username: String?
    var password: String?
    var dialNumber: String?
    var roaming: Bool?
    var rrcSeg: Bool?
    var device: String?
    var service: String?

    enum CodingKeys: String, CodingKey {
        case protocolType = "protocol"
        case apn
        case ttl
        case hl
        case mtu
        case ipType = "ip_type"
        case auth
        case username
        case password
        case dialNumber = "dial_number"
        case roaming
        case rrcSeg = "rrc_seg"
        case device
        case service
    }

    init(
        protocolType: String? = nil,
        apn: String? = nil,
        ttl: FlexibleInt? = nil,
        hl: FlexibleInt? = nil,
        mtu: FlexibleInt? = nil,
        ipType: Int? = nil,
        auth: String? = nil,
        username: String? = nil,
        password: String? = nil,
        dialNumber: String? = nil,
        roaming: Bool? = nil,
        rrcSeg: Bool? = nil,
        device: String? = nil,
        service: String? = nil
    ) {
        self.protocolType = protocolType
        self.apn = apn
        self.ttl = ttl
        self.hl = hl
        self.mtu = mtu
        self.ipType = ipType
        self.auth = auth
        self.username = username
        self.password = password
        self.dialNumber = dialNumber
        self.roaming = roaming
        self.rrcSeg = rrcSeg
        self.device = device
        self.service = service
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        protocolType = try c.decodeIfPresent(String.self, forKey: .protocolType)
        apn = try c.decodeIfPresent(String.self, forKey: .apn)
        ttl = c.decodeLossyFlexibleIntIfPresent(forKey: .ttl)
        hl = c.decodeLossyFlexibleIntIfPresent(forKey: .hl)
        mtu = c.decodeLossyFlexibleIntIfPresent(forKey: .mtu)
        ipType = try c.decodeIfPresent(Int.self, forKey: .ipType)
        auth = try c.decodeIfPresent(String.self, forKey: .auth)
        username = try c.decodeIfPresent(String.self, forKey: .username)
        password = try c.decodeIfPresent(String.self, forKey: .password)
        dialNumber = try c.decodeIfPresent(String.self, forKey: .dialNumber)
        roaming = try c.decodeIfPresent(Bool.self, forKey: .roaming)
        rrcSeg = try c.decodeIfPresent(Bool.self, forKey: .rrcSeg)
        device = try c.decodeIfPresent(String.self, forKey: .device)
        service = try c.decodeIfPresent(String.self, forKey: .service)
    }
}

struct ModemProfileListResponse: Decodable, Equatable, Sendable {
    let activeSlots: [ModemSimConfig]
    let customProfiles: [ModemProfile]

    enum CodingKeys: String, CodingKey {
        case activeSlots = "active_slots"
        case customProfiles = "custom_profiles"
    }

    init(activeSlots: [ModemSimConfig] = [], customProfiles: [ModemProfile] = []) {
        self.activeSlots = activeSlots
        self.customProfiles = customProfiles
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        activeSlots = try c.decodeIfPresent([ModemSimConfig].self, forKey: .activeSlots) ?? []
        customProfiles = try c.decodeIfPresent([ModemProfile].self, forKey: .customProfiles) ?? []
    }
}

struct ModemSlotParams: Encodable, Equatable, Sendable {
    let bus: String
    let slot: Int
}

struct ModemSimConfigRequest: Encodable, Equatable, Sendable {
    let bus: String
    let slot: Int
    let iccid: String
}

struct ModemSetSimConfigParams: Encodable, Equatable, Sendable {
    let bus: String
    let slot: Int
    let iccid: String
    let apn: String
    let ttl: Int?
    let hl: Int?
    let mtu: Int?
    let ipType: Int?
    let roaming: Bool?
    let rrcSeg: Bool?
    let protocolType: String?
    let device: String?
    let service: String?
    let auth: String?
    let username: String?
    let password: String?
    let dialNumber: String?

    enum CodingKeys: String, CodingKey {
        case bus, slot, iccid, apn, ttl, hl, mtu
        case ipType = "ip_type"
        case roaming
        case rrcSeg = "rrc_seg"
        case protocolType = "protocol"
        case device, service, auth, username, password
        case dialNumber = "dial_number"
    }
}

struct ModemPinCodeParams: Encodable, Equatable, Sendable {
    let bus: String
    let iccid: String
    let pinCode: String

    enum CodingKeys: String, CodingKey {
        case bus
        case iccid
        case pinCode = "pin_code"
    }
}

struct ModemATCommandParams: Encodable, Equatable, Sendable {
    let bus: String
    let command: String
    let slot: Int
}

struct ModemATCommandResponse: Decodable, Equatable, Sendable {
    let response: String?
}

struct ModemRebootParams: Encodable, Equatable, Sendable {
    let bus: String
    let hwReboot: Bool?

    enum CodingKeys: String, CodingKey {
        case bus
        case hwReboot = "hw_reboot"
    }
}

struct ModemRebootResponse: Decodable, Equatable, Sendable {
    let waitTime: Int?

    enum CodingKeys: String, CodingKey {
        case waitTime = "wait_time"
    }
}

struct ModemTrafficConfigRequest: Encodable, Equatable, Sendable {
    let bus: String
    let slot: Int?
    let type: Int?
}

struct FlexibleStringOrInt: Codable, Equatable, Hashable, Sendable {
    let stringValue: String

    init(_ value: String) {
        self.stringValue = value
    }

    init(_ value: Int) {
        self.stringValue = String(value)
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let s = try? c.decode(String.self) {
            self.stringValue = s
            return
        }
        if let i = try? c.decode(Int.self) {
            self.stringValue = String(i)
            return
        }
        throw DecodingError.dataCorruptedError(in: c, debugDescription: "Expected String or Int")
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(stringValue)
    }
}

struct ModemTrafficStats: Codable, Equatable, Sendable {
    var slot: Int?
    var type: Int?
    var trafficTotal: FlexibleInt64?

    enum CodingKeys: String, CodingKey {
        case slot, type
        case trafficTotal = "traffic_total"
    }

    init(slot: Int? = nil, type: Int? = nil, trafficTotal: FlexibleInt64? = nil) {
        self.slot = slot
        self.type = type
        self.trafficTotal = trafficTotal
    }
}

struct ModemTrafficLimit: Codable, Equatable, Sendable {
    var enable: Bool
    var threshold: FlexibleInt64?
    var unit: String?
    var resetPeriod: String?
    var hour: FlexibleStringOrInt?
    var day: FlexibleStringOrInt?
    var month: FlexibleStringOrInt?
    var slot: Int?
    var type: Int?
    var saveToFlash: Bool?

    enum CodingKeys: String, CodingKey {
        case enable, threshold, unit, hour, day, month, slot, type
        case resetPeriod = "reset_period"
        case saveToFlash = "save_to_flash"
    }

    init(
        enable: Bool = false,
        threshold: FlexibleInt64? = nil,
        unit: String? = "GB",
        resetPeriod: String? = "month",
        hour: FlexibleStringOrInt? = FlexibleStringOrInt("0"),
        day: FlexibleStringOrInt? = FlexibleStringOrInt("1"),
        month: FlexibleStringOrInt? = nil,
        slot: Int? = nil,
        type: Int? = nil,
        saveToFlash: Bool? = false
    ) {
        self.enable = enable
        self.threshold = threshold
        self.unit = unit
        self.resetPeriod = resetPeriod
        self.hour = hour
        self.day = day
        self.month = month
        self.slot = slot
        self.type = type
        self.saveToFlash = saveToFlash
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enable = try c.decodeIfPresent(Bool.self, forKey: .enable) ?? false
        threshold = try c.decodeIfPresent(FlexibleInt64.self, forKey: .threshold)
        unit = try c.decodeIfPresent(String.self, forKey: .unit)
        resetPeriod = try c.decodeIfPresent(String.self, forKey: .resetPeriod)
        hour = try c.decodeIfPresent(FlexibleStringOrInt.self, forKey: .hour)
        day = try c.decodeIfPresent(FlexibleStringOrInt.self, forKey: .day)
        month = try c.decodeIfPresent(FlexibleStringOrInt.self, forKey: .month)
        slot = try c.decodeIfPresent(Int.self, forKey: .slot)
        type = try c.decodeIfPresent(Int.self, forKey: .type)
        saveToFlash = try c.decodeIfPresent(Bool.self, forKey: .saveToFlash)
    }
}

struct ModemTrafficConfigResponse: Decodable, Equatable, Sendable {
    var traffic: ModemTrafficStats?
    var limit: ModemTrafficLimit?

    enum CodingKeys: String, CodingKey {
        case traffic, limit
    }

    init(traffic: ModemTrafficStats? = nil, limit: ModemTrafficLimit? = nil) {
        self.traffic = traffic
        self.limit = limit
    }

    init(from decoder: Decoder) throws {
        if let unkeyed = try? decoder.unkeyedContainer(), unkeyed.isAtEnd {
            traffic = nil
            limit = nil
            return
        }
        let c = try decoder.container(keyedBy: CodingKeys.self)
        traffic = try c.decodeIfPresent(EmptyArrayOrObject<ModemTrafficStats>.self, forKey: .traffic)?.value
        limit = try c.decodeIfPresent(EmptyArrayOrObject<ModemTrafficLimit>.self, forKey: .limit)?.value
    }
}

struct ModemSetTrafficConfigParams: Encodable, Equatable, Sendable {
    let bus: String
    let slot: Int
    let type: Int
    let traffic: ModemTrafficStats
    let limit: ModemTrafficLimit
}

struct ModemSlotFailoverRequest: Encodable, Equatable, Sendable {
    let bus: String
}

struct ModemSlotFailoverConfig: Codable, Equatable, Sendable {
    var bus: String?
    var enableSwitch: Bool
    var slotPriority: [Int]
    var enableTiming: Bool
    var hour: String
    var min: String

    enum CodingKeys: String, CodingKey {
        case bus
        case enableSwitch = "enable_switch"
        case slotPriority = "slot_priority"
        case enableTiming = "enable_timing"
        case hour
        case min
    }

    init(
        bus: String? = nil,
        enableSwitch: Bool = false,
        slotPriority: [Int] = [],
        enableTiming: Bool = false,
        hour: String = "00",
        min: String = "00"
    ) {
        self.bus = bus
        self.enableSwitch = enableSwitch
        self.slotPriority = slotPriority
        self.enableTiming = enableTiming
        self.hour = hour
        self.min = min
    }

    init(from decoder: Decoder) throws {
        if let unkeyed = try? decoder.unkeyedContainer(), unkeyed.isAtEnd {
            bus = nil
            enableSwitch = false
            slotPriority = []
            enableTiming = false
            hour = "00"
            min = "00"
            return
        }
        let c = try decoder.container(keyedBy: CodingKeys.self)
        bus = try c.decodeIfPresent(String.self, forKey: .bus)
        enableSwitch = try c.decodeIfPresent(Bool.self, forKey: .enableSwitch) ?? false
        slotPriority = try c.decodeIfPresent([Int].self, forKey: .slotPriority) ?? []
        enableTiming = try c.decodeIfPresent(Bool.self, forKey: .enableTiming) ?? false
        hour = try c.decodeIfPresent(String.self, forKey: .hour) ?? "00"
        min = try c.decodeIfPresent(String.self, forKey: .min) ?? "00"
    }
}

struct ModemSetProfileParams: Encodable, Equatable, Sendable {
    /// `1` = add, `2` = update
    let action: Int
    let id: Int?
    let name: String
    let apn: String
    let auth: String?
    let username: String?
    let password: String?
    let dialNumber: String?
    let ipType: Int?

    enum CodingKeys: String, CodingKey {
        case action, id, name, apn, auth, username, password
        case dialNumber = "dial_number"
        case ipType = "ip_type"
    }
}

struct ModemRemoveProfileParams: Encodable, Equatable, Sendable {
    let id: Int
}

struct ModemDebugRequest: Encodable, Equatable, Sendable {
    let bus: String
}

struct ModemDebugResponse: Decodable, Equatable, Sendable {
    let rawLines: [String]

    init(rawLines: [String] = []) {
        self.rawLines = rawLines
    }

    init(from decoder: Decoder) throws {
        if let container = try? decoder.container(keyedBy: AnyInternetCodingKey.self) {
            var lines: [String] = []
            for key in container.allKeys.sorted(by: { $0.stringValue < $1.stringValue }) {
                if let str = try? container.decode(String.self, forKey: key) {
                    lines.append("\(key.stringValue): \(str)")
                } else if let intVal = try? container.decode(Int.self, forKey: key) {
                    lines.append("\(key.stringValue): \(intVal)")
                } else if let boolVal = try? container.decode(Bool.self, forKey: key) {
                    lines.append("\(key.stringValue): \(boolVal)")
                }
            }
            rawLines = lines
        } else if let str = try? decoder.singleValueContainer().decode(String.self) {
            rawLines = [str]
        } else {
            rawLines = []
        }
    }
}

// MARK: - Lightweight System Mode Snapshot

struct InternetSystemStatusSnapshot: Decodable, Equatable, Sendable {
    struct ModeContainer: Decodable, Equatable, Sendable {
        let mode: Int?

        init(mode: Int? = nil) {
            self.mode = mode
        }
    }

    let system: ModeContainer?

    init(system: ModeContainer? = nil) {
        self.system = system
    }

    init(from decoder: Decoder) throws {
        if let unkeyed = try? decoder.unkeyedContainer(), unkeyed.isAtEnd {
            system = nil
            return
        }
        let c = try decoder.container(keyedBy: CodingKeys.self)
        system = try c.decodeIfPresent(EmptyArrayOrObject<ModeContainer>.self, forKey: .system)?.value
    }

    private enum CodingKeys: String, CodingKey {
        case system
    }
}

// MARK: - F2.4 Multi-WAN (`kmwan.*`)

enum MultiWANMode: Int, Codable, CaseIterable, Identifiable, Sendable {
    case failover = 0
    case loadBalance = 1

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .failover: return "故障转移"
        case .loadBalance: return "负载均衡"
        }
    }

    var description: String {
        switch self {
        case .failover:
            return "当正在使用的接口故障时，路由器会自动切换到优先级最高的可用接口。"
        case .loadBalance:
            return "同时使用多个接口，按负载比例为新建立的连接分配接口以提升总带宽。"
        }
    }
}

enum MultiWANTrackProto: Int, Codable, CaseIterable, Identifiable, Sendable {
    case ipv4 = 0
    case ipv6 = 1
    case both = 2

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .ipv4: return "IPv4"
        case .ipv6: return "IPv6"
        case .both: return "同时 (IPv4 & IPv6)"
        }
    }
}

enum MultiWANTrackMethod: Int, Codable, CaseIterable, Identifiable, Sendable {
    case ping = 0
    case http = 1

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .ping: return "Ping"
        case .http: return "HTTP"
        }
    }
}

/// Verified against `gl-sdk4-ui-multiwan.common.js.gz` & `gl-sdk4-ui-multiwan.zh-cn.json`:
/// `0` = 低数据 (lowData), `1` = 普通 (normal, live default), `2` = 严格 (strict).
enum MultiWANTrackMode: Int, Codable, CaseIterable, Identifiable, Sendable {
    case lowData = 0
    case normal = 1
    case strict = 2

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .lowData: return "低数据"
        case .normal: return "普通"
        case .strict: return "严格"
        }
    }
}

enum MultiWANSensitivityLevel: String, Codable, CaseIterable, Identifiable, Sendable {
    case low
    case medium
    case high
    case custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .low: return "低"
        case .medium: return "中"
        case .high: return "高"
        case .custom: return "自定义"
        }
    }
}

struct MultiWANInterfaceConfig: Codable, Equatable, Identifiable, Sendable {
    var id: String { interface }

    let interface: String
    var metric: Int
    var weight: Int
    var enableCheck: Bool
    var trackProto: Int
    var trackMethod: Int
    var trackMode: Int
    var trackIPv4: [String]
    var trackIPv6: [String]
    var enableSSL: Bool

    enum CodingKeys: String, CodingKey {
        case interface
        case metric
        case weight
        case enableCheck = "enable_check"
        case trackProto = "track_proto"
        case trackMethod = "track_method"
        case trackMode = "track_mode"
        case trackIPv4 = "track_ipv4"
        case trackIPv6 = "track_ipv6"
        case enableSSL = "enable_ssl"
    }

    init(
        interface: String,
        metric: Int = 10,
        weight: Int = 1,
        enableCheck: Bool = true,
        trackProto: Int = MultiWANTrackProto.both.rawValue,
        trackMethod: Int = MultiWANTrackMethod.ping.rawValue,
        trackMode: Int = MultiWANTrackMode.normal.rawValue,
        trackIPv4: [String] = [],
        trackIPv6: [String] = [],
        enableSSL: Bool = false
    ) {
        self.interface = interface
        self.metric = metric
        self.weight = weight
        self.enableCheck = enableCheck
        self.trackProto = trackProto
        self.trackMethod = trackMethod
        self.trackMode = trackMode
        self.trackIPv4 = trackIPv4
        self.trackIPv6 = trackIPv6
        self.enableSSL = enableSSL
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        interface = try c.decode(String.self, forKey: .interface)
        metric = try c.decodeIfPresent(Int.self, forKey: .metric) ?? 10
        weight = try c.decodeIfPresent(Int.self, forKey: .weight) ?? 1
        enableCheck = try c.decodeIfPresent(Bool.self, forKey: .enableCheck) ?? true
        trackProto = try c.decodeIfPresent(Int.self, forKey: .trackProto) ?? MultiWANTrackProto.both.rawValue
        trackMethod = try c.decodeIfPresent(Int.self, forKey: .trackMethod) ?? MultiWANTrackMethod.ping.rawValue
        trackMode = try c.decodeIfPresent(Int.self, forKey: .trackMode) ?? MultiWANTrackMode.normal.rawValue
        trackIPv4 = try c.decodeIfPresent([String].self, forKey: .trackIPv4) ?? []
        trackIPv6 = try c.decodeIfPresent([String].self, forKey: .trackIPv6) ?? []
        enableSSL = try c.decodeIfPresent(Bool.self, forKey: .enableSSL) ?? false
    }
}

struct MultiWANConfigResponse: Decodable, Equatable, Sendable {
    let mode: Int
    let interfaces: [MultiWANInterfaceConfig]

    init(mode: Int = 0, interfaces: [MultiWANInterfaceConfig] = []) {
        self.mode = mode
        self.interfaces = interfaces
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        mode = try c.decodeIfPresent(Int.self, forKey: .mode) ?? 0
        interfaces = try c.decodeIfPresent([MultiWANInterfaceConfig].self, forKey: .interfaces) ?? []
    }

    private enum CodingKeys: String, CodingKey {
        case mode, interfaces
    }
}

struct MultiWANInterfaceConfigUpdate: Encodable, Equatable, Sendable {
    let interface: String
    let metric: Int?
    let weight: Int?

    init(interface: String, metric: Int? = nil, weight: Int? = nil) {
        self.interface = interface
        self.metric = metric
        self.weight = weight
    }
}

struct MultiWANSetConfigRequest: Encodable, Equatable, Sendable {
    let mode: Int
    let interfaces: [MultiWANInterfaceConfigUpdate]
}

struct MultiWANSetInterfaceRequest: Encodable, Equatable, Sendable {
    let interface: String
    let enableCheck: Bool
    let trackProto: Int?
    let trackMethod: Int?
    let trackMode: Int?
    let trackIPv4: [String]?
    let trackIPv6: [String]?
    let enableSSL: Bool?

    enum CodingKeys: String, CodingKey {
        case interface
        case enableCheck = "enable_check"
        case trackProto = "track_proto"
        case trackMethod = "track_method"
        case trackMode = "track_mode"
        case trackIPv4 = "track_ipv4"
        case trackIPv6 = "track_ipv6"
        case enableSSL = "enable_ssl"
    }
}

struct MultiWANInterfaceStatus: Decodable, Equatable, Identifiable, Sendable {
    var id: String { interface }

    let interface: String
    let statusV4: Int
    let statusV6: Int

    enum CodingKeys: String, CodingKey {
        case interface
        case statusV4 = "status_v4"
        case statusV6 = "status_v6"
    }
}

struct MultiWANStatusResponse: Decodable, Equatable, Sendable {
    let interfaces: [MultiWANInterfaceStatus]

    init(interfaces: [MultiWANInterfaceStatus] = []) {
        self.interfaces = interfaces
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        interfaces = try c.decodeIfPresent([MultiWANInterfaceStatus].self, forKey: .interfaces) ?? []
    }

    private enum CodingKeys: String, CodingKey {
        case interfaces
    }
}

struct MultiWANSensitivity: Codable, Equatable, Sendable {
    var level: String
    var val: Int

    init(level: String = "medium", val: Int = 3) {
        self.level = level
        self.val = val
    }
}

struct MultiWANSensitivityEnvelope: Codable, Equatable, Sendable {
    var sensitivity: MultiWANSensitivity

    init(sensitivity: MultiWANSensitivity = MultiWANSensitivity()) {
        self.sensitivity = sensitivity
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        sensitivity = try c.decodeIfPresent(EmptyArrayOrObject<MultiWANSensitivity>.self, forKey: .sensitivity)?.value
            ?? MultiWANSensitivity(level: "medium", val: 3)
    }

    private enum CodingKeys: String, CodingKey {
        case sensitivity
    }
}

// MARK: - F2.4 Network Mode (`netmode.*`)

enum NetworkModeOption: String, Codable, CaseIterable, Identifiable, Sendable {
    case router
    case ap
    case relay
    case wds
    case passthrough // Excluded on MT3600BE when softwareFeature?.passthrough != true

    var id: String { rawValue }

    var title: String {
        switch self {
        case .router: return "路由模式"
        case .ap: return "AP 模式 (有线桥接)"
        case .relay: return "无线扩展模式 (Relay)"
        case .wds: return "WDS 模式"
        case .passthrough: return "IP Passthrough"
        }
    }

    var description: String {
        switch self {
        case .router:
            return "创建您自己的私有网络。本路由器将充当 NAT、防火墙和 DHCP 服务器。"
        case .ap:
            return "通过有线连接到上级网络并扩展无线网络（关闭 NAT 与 DHCP）。"
        case .relay:
            return "以无线中继方式扩展现有 Wi-Fi 网络的覆盖范围。"
        case .wds:
            return "与无线扩展类似，如果您的主路由器支持 WDS 模式，请选择 WDS。"
        case .passthrough:
            return "将运营商 IP 地址透传到 LAN 口。"
        }
    }

    var requiresWiFiSelection: Bool {
        self == .relay || self == .wds
    }

    /// Capability gating aligned with `gl-sdk4-ui-bridge.common.js.gz` and MT3600BE hardware/software features.
    /// Always excludes `.passthrough` when `systemInfo?.supportsPassthrough != true`.
    static func availableModes(for systemInfo: SystemInfoResponse?) -> [NetworkModeOption] {
        let hidden = Set(systemInfo?.hiddenFeatures ?? [])
        let hasRadio = !(systemInfo?.hardwareFeature?.radio?.isEmpty ?? false)
        let noWDS = systemInfo?.hardwareFeature?.nowds == true
        let supportsPassthrough = systemInfo?.supportsPassthrough == true

        var modes: [NetworkModeOption] = [.router]
        if !hidden.contains("ap") {
            modes.append(.ap)
        }
        if hasRadio && !hidden.contains("relay") {
            modes.append(.relay)
        }
        if hasRadio && !noWDS && !hidden.contains("wds") {
            modes.append(.wds)
        }
        if supportsPassthrough && !hidden.contains("passthrough") {
            modes.append(.passthrough)
        }
        return modes
    }
}

struct NetmodeGetResponse: Decodable, Equatable, Sendable {
    let mode: String
    let mask: String?
    let mac: String?
}

struct NetmodeSetRequest: Encodable, Equatable, Sendable {
    let mode: String
    let mask: String?
    let mac: String?
    let ssid: String?
    let bssid: String?
    let channel: Int?
    let band: String?
    let key: String?
    let identity: String?
    let encryption: String?
    let type: Int?

    init(
        mode: String,
        mask: String? = nil,
        mac: String? = nil,
        ssid: String? = nil,
        bssid: String? = nil,
        channel: Int? = nil,
        band: String? = nil,
        key: String? = nil,
        identity: String? = nil,
        encryption: String? = nil,
        type: Int? = nil
    ) {
        self.mode = mode
        self.mask = mask
        self.mac = mac
        self.ssid = ssid
        self.bssid = bssid
        self.channel = channel
        self.band = band
        self.key = key
        self.identity = identity
        self.encryption = encryption
        self.type = type
    }
}

struct NetmodeSetResponse: Decodable, Equatable, Sendable {
    let lanip: String?
}
