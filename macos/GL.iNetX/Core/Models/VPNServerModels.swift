import Foundation

// MARK: - Shared Server Helpers (Routes, Connectivity, Address List)

struct VPNAddressConflict: Decodable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { "\(address)-\(type)-\(interfaceName)" }
    let address: String
    let type: Int
    let tunnelID: Int?
    let interfaceName: String

    enum CodingKeys: String, CodingKey {
        case address
        case type
        case tunnelID = "tunnel_id"
        case interfaceName = "interface"
    }

    init(address: String, type: Int = 0, tunnelID: Int? = nil, interfaceName: String = "") {
        self.address = address
        self.type = type
        self.tunnelID = tunnelID
        self.interfaceName = interfaceName
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        address = (try? c.decodeIfPresent(String.self, forKey: .address)) ?? ""
        type = c.decodeVPNLossyInt(forKey: .type, default: 0)
        tunnelID = c.decodeVPNLossyInt(forKey: .tunnelID)
        interfaceName = (try? c.decodeIfPresent(String.self, forKey: .interfaceName)) ?? ""
    }

    var descriptionText: String {
        if interfaceName.isEmpty {
            return L10n.VPN.Server.addressConflict(address)
        }
        return L10n.VPN.Server.addressConflictsWithInterface(address, interfaceName)
    }
}

struct VPNServerRouteRule: Decodable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { "\(routeFlag)-\(ruleID)-\(dest)" }
    let ruleID: Int
    var dest: String
    var gateway: String
    var metric: Int
    var mtu: Int
    var scope: String
    var routeFlag: Int

    enum CodingKeys: String, CodingKey {
        case ruleID = "rule_id"
        case dest
        case gateway
        case metric
        case mtu
        case scope
        case routeFlag = "route_flag"
    }

    init(
        ruleID: Int = 0,
        dest: String = "",
        gateway: String = "",
        metric: Int = 0,
        mtu: Int = 0,
        scope: String = "global",
        routeFlag: Int = 4
    ) {
        self.ruleID = ruleID
        self.dest = dest
        self.gateway = gateway
        self.metric = metric
        self.mtu = mtu
        self.scope = scope
        self.routeFlag = routeFlag
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ruleID = c.decodeVPNLossyInt(forKey: .ruleID, default: 0)
        dest = (try? c.decodeIfPresent(String.self, forKey: .dest)) ?? ""
        gateway = (try? c.decodeIfPresent(String.self, forKey: .gateway)) ?? ""
        metric = c.decodeVPNLossyInt(forKey: .metric, default: 0)
        mtu = c.decodeVPNLossyInt(forKey: .mtu, default: 0)
        scope = (try? c.decodeIfPresent(String.self, forKey: .scope)) ?? "global"
        routeFlag = c.decodeVPNLossyInt(forKey: .routeFlag, default: 4)
    }
}

struct VPNServerRouteListResponse: Decodable, Equatable, Sendable {
    let ipv4RouteRules: [VPNServerRouteRule]
    let ipv6RouteRules: [VPNServerRouteRule]

    enum CodingKeys: String, CodingKey {
        case ipv4RouteRules = "ipv4_route_rules"
        case ipv6RouteRules = "ipv6_route_rules"
    }

    init(ipv4RouteRules: [VPNServerRouteRule] = [], ipv6RouteRules: [VPNServerRouteRule] = []) {
        self.ipv4RouteRules = ipv4RouteRules
        self.ipv6RouteRules = ipv6RouteRules
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ipv4RouteRules = (try? c.decodeIfPresent([VPNServerRouteRule].self, forKey: .ipv4RouteRules)) ?? []
        ipv6RouteRules = (try? c.decodeIfPresent([VPNServerRouteRule].self, forKey: .ipv6RouteRules)) ?? []
    }
}

struct VPNServerSaveRouteParams: Encodable, Sendable {
    let ruleID: Int?
    let dest: String
    let gateway: String
    let metric: Int
    let mtu: Int
    let scope: String?
    let routeFlag: Int

    enum CodingKeys: String, CodingKey {
        case ruleID = "rule_id"
        case dest
        case gateway
        case metric
        case mtu
        case scope
        case routeFlag = "route_flag"
    }
}

struct VPNServerRemoveRouteParams: Encodable, Sendable {
    let ruleID: Int
    let routeFlag: Int

    enum CodingKeys: String, CodingKey {
        case ruleID = "rule_id"
        case routeFlag = "route_flag"
    }
}

struct VPNAvailableAddressListResponse: Decodable, Equatable, Sendable {
    let domain: [String]
    let pubIP: [String]
    let wanIP: [String]

    enum CodingKeys: String, CodingKey {
        case domain
        case pubIP = "pub_ip"
        case wanIP = "wan_ip"
    }

    init(domain: [String] = [], pubIP: [String] = [], wanIP: [String] = []) {
        self.domain = domain
        self.pubIP = pubIP
        self.wanIP = wanIP
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        domain = (try? c.decodeIfPresent([String].self, forKey: .domain)) ?? []
        pubIP = (try? c.decodeIfPresent([String].self, forKey: .pubIP)) ?? []
        wanIP = (try? c.decodeIfPresent([String].self, forKey: .wanIP)) ?? []
    }

    var allUniqueAddresses: [String] {
        var seen = Set<String>()
        var result: [String] = []
        for item in domain + pubIP + wanIP where !item.isEmpty {
            if seen.insert(item).inserted {
                result.append(item)
            }
        }
        return result
    }
}

struct VPNServerConnectivityCheckParams: Encodable, Sendable {
    let interfaceName: String

    enum CodingKeys: String, CodingKey {
        case interfaceName = "interface"
    }
}

struct VPNServerConnectivityCheckResponse: Decodable, Equatable, Sendable {
    let reachable: Bool?
    let status: Int?
    let portOpen: Bool?
    let errCode: Int?
    let errMsg: String?

    enum CodingKeys: String, CodingKey {
        case reachable
        case result
        case status
        case portOpen = "port_open"
        case errCode = "err_code"
        case errMsg = "err_msg"
    }

    init(reachable: Bool? = nil, status: Int? = nil, portOpen: Bool? = nil, errCode: Int? = nil, errMsg: String? = nil) {
        self.reachable = reachable
        self.status = status
        self.portOpen = portOpen
        self.errCode = errCode
        self.errMsg = errMsg
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if c.contains(.reachable) {
            reachable = c.decodeVPNFlexibleBool(forKey: .reachable)
        } else if c.contains(.result) {
            reachable = c.decodeVPNFlexibleBool(forKey: .result)
        } else {
            reachable = nil
        }
        status = c.decodeVPNLossyInt(forKey: .status)
        portOpen = c.contains(.portOpen) ? c.decodeVPNFlexibleBool(forKey: .portOpen) : nil
        errCode = c.decodeVPNLossyInt(forKey: .errCode)
        errMsg = try? c.decodeIfPresent(String.self, forKey: .errMsg)
    }

    var summaryText: String {
        if let errMsg, !errMsg.isEmpty {
            return errMsg
        }
        if let portOpen {
            return portOpen ? L10n.VPN.Server.portReachableFromInternet : L10n.VPN.Server.portUnreachableInternetMayBehind
        }
        if let reachable {
            return reachable ? L10n.VPN.Server.serverPortReachableFromWan : L10n.VPN.Server.serverPortUnreachableFromWan
        }
        if let status {
            return status == 1 || status == 0 ? L10n.VPN.Server.connectivityCheckCompleteStatus(status) : L10n.VPN.Server.portUnreachableStatus(status)
        }
        return L10n.VPN.Server.connectivityCheckComplete
    }
}

// MARK: - F3.3A WireGuard Server (`wg-server.*`)

struct WGServerConfig: Decodable, Equatable, Sendable {
    let initialization: Bool
    var addressV4: String
    var addressV6: String
    var port: Int
    var privateKey: String
    var publicKey: String
    var obfuscation: Int
    var amnezia: String
    var localAccess: Bool

    enum CodingKeys: String, CodingKey {
        case initialization
        case addressV4 = "address_v4"
        case addressV6 = "address_v6"
        case port
        case privateKey = "private_key"
        case publicKey = "public_key"
        case obfuscation
        case amnezia
        case localAccess = "local_access"
    }

    init(
        initialization: Bool = false,
        addressV4: String = "10.0.0.1/24",
        addressV6: String = "",
        port: Int = 51820,
        privateKey: String = "",
        publicKey: String = "",
        obfuscation: Int = 0,
        amnezia: String = "",
        localAccess: Bool = false
    ) {
        self.initialization = initialization
        self.addressV4 = addressV4
        self.addressV6 = addressV6
        self.port = port
        self.privateKey = privateKey
        self.publicKey = publicKey
        self.obfuscation = obfuscation
        self.amnezia = amnezia
        self.localAccess = localAccess
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        initialization = c.decodeVPNFlexibleBool(forKey: .initialization, default: false)
        addressV4 = (try? c.decodeIfPresent(String.self, forKey: .addressV4)) ?? "10.0.0.1/24"
        addressV6 = (try? c.decodeIfPresent(String.self, forKey: .addressV6)) ?? ""
        port = c.decodeVPNLossyInt(forKey: .port, default: 51820)
        privateKey = (try? c.decodeIfPresent(String.self, forKey: .privateKey)) ?? ""
        publicKey = (try? c.decodeIfPresent(String.self, forKey: .publicKey)) ?? ""
        obfuscation = c.decodeVPNLossyInt(forKey: .obfuscation, default: 0)
        amnezia = (try? c.decodeIfPresent(String.self, forKey: .amnezia)) ?? ""
        localAccess = c.decodeVPNFlexibleBool(forKey: .localAccess, default: false)
    }
}

struct WGServerSetConfigParams: Encodable, Sendable {
    let addressV4: String
    let addressV6: String
    let port: Int
    let privateKey: String
    let obfuscation: Int
    let amnezia: String?

    enum CodingKeys: String, CodingKey {
        case addressV4 = "address_v4"
        case addressV6 = "address_v6"
        case port
        case privateKey = "private_key"
        case obfuscation
        case amnezia
    }
}

struct WGServerGeneratePublicKeyParams: Encodable, Sendable {
    let privateKey: String

    enum CodingKeys: String, CodingKey {
        case privateKey = "private_key"
    }
}

struct WGServerGeneratePublicKeyResponse: Decodable, Equatable, Sendable {
    let publicKey: String

    enum CodingKeys: String, CodingKey {
        case publicKey = "public_key"
    }
}

struct WGServerPeerItem: Decodable, Equatable, Hashable, Identifiable, Sendable {
    var id: Int { peerID }

    let peerID: Int
    var name: String
    var deprecated: Bool
    var allowedIPs: String
    var dns: String
    var presharedKeyEnable: Bool
    var presharedKey: String
    var persistentKeepalive: Int?
    var mtu: Int?
    var addressV4: String
    var addressV6: String

    enum CodingKeys: String, CodingKey {
        case peerID = "peer_id"
        case name
        case deprecated
        case allowedIPs = "allowed_ips"
        case dns
        case presharedKeyEnable = "presharedkey_enable"
        case presharedKey = "presharedkey"
        case presharedKeyAlt = "preshared_key"
        case persistentKeepalive = "persistent_keepalive"
        case mtu
        case addressV4 = "address_v4"
        case addressV6 = "address_v6"
    }

    init(
        peerID: Int,
        name: String,
        deprecated: Bool = false,
        allowedIPs: String = "",
        dns: String = "",
        presharedKeyEnable: Bool = false,
        presharedKey: String = "",
        persistentKeepalive: Int? = nil,
        mtu: Int? = nil,
        addressV4: String = "",
        addressV6: String = ""
    ) {
        self.peerID = peerID
        self.name = name
        self.deprecated = deprecated
        self.allowedIPs = allowedIPs
        self.dns = dns
        self.presharedKeyEnable = presharedKeyEnable
        self.presharedKey = presharedKey
        self.persistentKeepalive = persistentKeepalive
        self.mtu = mtu
        self.addressV4 = addressV4
        self.addressV6 = addressV6
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        peerID = c.decodeVPNLossyInt(forKey: .peerID, default: 0)
        name = (try? c.decodeIfPresent(String.self, forKey: .name)) ?? ""
        deprecated = c.decodeVPNFlexibleBool(forKey: .deprecated, default: false)
        allowedIPs = (try? c.decodeIfPresent(String.self, forKey: .allowedIPs)) ?? ""
        dns = (try? c.decodeIfPresent(String.self, forKey: .dns)) ?? ""
        presharedKeyEnable = c.decodeVPNFlexibleBool(forKey: .presharedKeyEnable, default: false)
        presharedKey = (try? c.decodeIfPresent(String.self, forKey: .presharedKey))
            ?? (try? c.decodeIfPresent(String.self, forKey: .presharedKeyAlt))
            ?? ""
        persistentKeepalive = c.decodeVPNLossyInt(forKey: .persistentKeepalive)
        mtu = c.decodeVPNLossyInt(forKey: .mtu)
        addressV4 = (try? c.decodeIfPresent(String.self, forKey: .addressV4)) ?? ""
        addressV6 = (try? c.decodeIfPresent(String.self, forKey: .addressV6)) ?? ""
    }
}

struct WGServerPeerListResponse: Decodable, Equatable, Sendable {
    let peers: [WGServerPeerItem]

    init(peers: [WGServerPeerItem] = []) {
        self.peers = peers
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        peers = (try? c.decodeIfPresent([WGServerPeerItem].self, forKey: .peers)) ?? []
    }

    private enum CodingKeys: String, CodingKey { case peers }
}

struct WGServerAddPeerParams: Encodable, Sendable {
    let name: String
    let allowedIPs: String?
    let dns: String?
    let presharedKeyEnable: Bool
    let presharedKey: String?
    let persistentKeepalive: Int?
    let mtu: Int?

    enum CodingKeys: String, CodingKey {
        case name
        case allowedIPs = "allowed_ips"
        case dns
        case presharedKeyEnable = "presharedkey_enable"
        case presharedKey = "presharedkey"
        case persistentKeepalive = "persistent_keepalive"
        case mtu
    }
}

struct WGServerSetPeerParams: Encodable, Sendable {
    let peerID: Int
    let name: String?
    let allowedIPs: String?
    let dns: String?
    let presharedKeyEnable: Bool?
    let presharedKey: String?
    let persistentKeepalive: Int?
    let mtu: Int?
    let deprecated: Bool?

    enum CodingKeys: String, CodingKey {
        case peerID = "peer_id"
        case name
        case allowedIPs = "allowed_ips"
        case dns
        case presharedKeyEnable = "presharedkey_enable"
        case presharedKey = "presharedkey"
        case persistentKeepalive = "persistent_keepalive"
        case mtu
        case deprecated
    }
}

struct WGServerAddPeerResponse: Decodable, Equatable, Sendable {
    let peerID: Int?

    enum CodingKeys: String, CodingKey {
        case peerID = "peer_id"
    }

    init(peerID: Int? = nil) {
        self.peerID = peerID
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        peerID = c.decodeVPNLossyInt(forKey: .peerID)
    }
}

struct WGServerRemovePeerParams: Encodable, Sendable {
    let peerID: Int?
    let all: Bool?

    enum CodingKeys: String, CodingKey {
        case peerID = "peer_id"
        case all
    }
}

struct WGServerPeerIDParams: Encodable, Sendable {
    let peerID: Int

    enum CodingKeys: String, CodingKey {
        case peerID = "peer_id"
    }
}

struct WGServerGeneratedPeerConfig: Decodable, Equatable, Sendable {
    let address: String
    let allowedIPs: String
    let dns: String
    let endPoint: String
    let listenPort: Int?
    let persistentKeepalive: Int?
    let privateKey: String
    let publicKey: String
    let mtu: Int?
    let presharedKey: String
    let amnezia: String

    enum CodingKeys: String, CodingKey {
        case address
        case allowedIPs = "allowed_ips"
        case dns
        case endPoint = "end_point"
        case listenPort = "listen_port"
        case persistentKeepalive = "persistent_keepalive"
        case privateKey = "private_key"
        case publicKey = "public_key"
        case mtu
        case presharedKey = "presharedkey"
        case amnezia
    }

    init(
        address: String = "",
        allowedIPs: String = "0.0.0.0/0, ::/0",
        dns: String = "",
        endPoint: String = "",
        listenPort: Int? = nil,
        persistentKeepalive: Int? = nil,
        privateKey: String = "",
        publicKey: String = "",
        mtu: Int? = 1420,
        presharedKey: String = "",
        amnezia: String = ""
    ) {
        self.address = address
        self.allowedIPs = allowedIPs
        self.dns = dns
        self.endPoint = endPoint
        self.listenPort = listenPort
        self.persistentKeepalive = persistentKeepalive
        self.privateKey = privateKey
        self.publicKey = publicKey
        self.mtu = mtu
        self.presharedKey = presharedKey
        self.amnezia = amnezia
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        address = (try? c.decodeIfPresent(String.self, forKey: .address)) ?? ""
        allowedIPs = (try? c.decodeIfPresent(String.self, forKey: .allowedIPs)) ?? ""
        dns = (try? c.decodeIfPresent(String.self, forKey: .dns)) ?? ""
        endPoint = (try? c.decodeIfPresent(String.self, forKey: .endPoint)) ?? ""
        listenPort = c.decodeVPNLossyInt(forKey: .listenPort)
        persistentKeepalive = c.decodeVPNLossyInt(forKey: .persistentKeepalive)
        privateKey = (try? c.decodeIfPresent(String.self, forKey: .privateKey)) ?? ""
        publicKey = (try? c.decodeIfPresent(String.self, forKey: .publicKey)) ?? ""
        mtu = c.decodeVPNLossyInt(forKey: .mtu)
        presharedKey = (try? c.decodeIfPresent(String.self, forKey: .presharedKey)) ?? ""
        amnezia = (try? c.decodeIfPresent(String.self, forKey: .amnezia)) ?? ""
    }

    func renderedConf(overrideEndpointHost: String? = nil) -> String {
        var ifaceLines = ["[Interface]"]
        if !address.isEmpty { ifaceLines.append("Address = \(address)") }
        if !privateKey.isEmpty { ifaceLines.append("PrivateKey = \(privateKey)") }
        if !dns.isEmpty { ifaceLines.append("DNS = \(dns)") }
        if let mtu, mtu > 0 { ifaceLines.append("MTU = \(mtu)") }
        if let listenPort, listenPort > 0 { ifaceLines.append("ListenPort = \(listenPort)") }
        let trimmedAmnezia = amnezia.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedAmnezia.isEmpty {
            ifaceLines.append(trimmedAmnezia)
        }

        let resolvedEndpoint: String
        if let host = overrideEndpointHost?.trimmingCharacters(in: .whitespacesAndNewlines), !host.isEmpty {
            if let colon = endPoint.lastIndex(of: ":") {
                let portSuffix = endPoint[colon...]
                let formattedHost = host.contains(":") && !host.hasPrefix("[") ? "[\(host)]" : host
                resolvedEndpoint = "\(formattedHost)\(portSuffix)"
            } else {
                resolvedEndpoint = host
            }
        } else {
            resolvedEndpoint = endPoint
        }

        var peerLines = ["[Peer]"]
        if !allowedIPs.isEmpty { peerLines.append("AllowedIPs = \(allowedIPs)") }
        if !resolvedEndpoint.isEmpty { peerLines.append("Endpoint = \(resolvedEndpoint)") }
        if let persistentKeepalive, persistentKeepalive > 0 {
            peerLines.append("PersistentKeepalive = \(persistentKeepalive)")
        }
        if !publicKey.isEmpty { peerLines.append("PublicKey = \(publicKey)") }
        if !presharedKey.isEmpty { peerLines.append("PresharedKey = \(presharedKey)") }

        return ifaceLines.joined(separator: "\n") + "\n\n" + peerLines.joined(separator: "\n")
    }
}

struct WGServerStatusServerInfo: Decodable, Equatable, Sendable {
    let status: Int
    let initialization: Bool
    let rxBytes: Int64
    let txBytes: Int64
    let tunnelIP: String
    let log: String

    enum CodingKeys: String, CodingKey {
        case status
        case initialization
        case rxBytes = "rx_bytes"
        case txBytes = "tx_bytes"
        case tunnelIP = "tunnel_ip"
        case log
    }

    init(
        status: Int = 0,
        initialization: Bool = false,
        rxBytes: Int64 = 0,
        txBytes: Int64 = 0,
        tunnelIP: String = "",
        log: String = ""
    ) {
        self.status = status
        self.initialization = initialization
        self.rxBytes = rxBytes
        self.txBytes = txBytes
        self.tunnelIP = tunnelIP
        self.log = log
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        status = c.decodeVPNLossyInt(forKey: .status, default: 0)
        initialization = c.decodeVPNFlexibleBool(forKey: .initialization, default: false)
        rxBytes = (try? c.decodeIfPresent(FlexibleInt64.self, forKey: .rxBytes))?.value ?? 0
        txBytes = (try? c.decodeIfPresent(FlexibleInt64.self, forKey: .txBytes))?.value ?? 0
        tunnelIP = (try? c.decodeIfPresent(String.self, forKey: .tunnelIP)) ?? ""
        log = (try? c.decodeIfPresent(String.self, forKey: .log)) ?? ""
    }
}

struct WGServerStatusPeerInfo: Decodable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { "\(peerID ?? 0)-\(name)" }
    let peerID: Int?
    let name: String
    let latestHandshake: Int64
    let rxBytes: Int64
    let txBytes: Int64
    let endpoint: String

    enum CodingKeys: String, CodingKey {
        case peerID = "peer_id"
        case name
        case latestHandshake = "latest_handshake"
        case rxBytes = "rx_bytes"
        case txBytes = "tx_bytes"
        case endpoint
    }

    init(
        peerID: Int? = nil,
        name: String = "",
        latestHandshake: Int64 = 0,
        rxBytes: Int64 = 0,
        txBytes: Int64 = 0,
        endpoint: String = ""
    ) {
        self.peerID = peerID
        self.name = name
        self.latestHandshake = latestHandshake
        self.rxBytes = rxBytes
        self.txBytes = txBytes
        self.endpoint = endpoint
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        peerID = c.decodeVPNLossyInt(forKey: .peerID)
        name = (try? c.decodeIfPresent(String.self, forKey: .name)) ?? ""
        latestHandshake = (try? c.decodeIfPresent(FlexibleInt64.self, forKey: .latestHandshake))?.value ?? 0
        rxBytes = (try? c.decodeIfPresent(FlexibleInt64.self, forKey: .rxBytes))?.value ?? 0
        txBytes = (try? c.decodeIfPresent(FlexibleInt64.self, forKey: .txBytes))?.value ?? 0
        endpoint = (try? c.decodeIfPresent(String.self, forKey: .endpoint)) ?? ""
    }
}

struct WGServerStatusResponse: Decodable, Equatable, Sendable {
    let server: WGServerStatusServerInfo
    let peers: [WGServerStatusPeerInfo]
    let conflictList: [VPNAddressConflict]

    enum CodingKeys: String, CodingKey {
        case server
        case peers
        case conflictList = "conflict_list"
    }

    init(
        server: WGServerStatusServerInfo = WGServerStatusServerInfo(),
        peers: [WGServerStatusPeerInfo] = [],
        conflictList: [VPNAddressConflict] = []
    ) {
        self.server = server
        self.peers = peers
        self.conflictList = conflictList
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        server = (try? c.decodeIfPresent(WGServerStatusServerInfo.self, forKey: .server)) ?? WGServerStatusServerInfo()
        peers = (try? c.decodeIfPresent([WGServerStatusPeerInfo].self, forKey: .peers)) ?? []
        conflictList = (try? c.decodeIfPresent([VPNAddressConflict].self, forKey: .conflictList)) ?? []
    }
}

struct WGServerSetting: Codable, Equatable, Sendable {
    var mtu: Int
    var localAccess: Bool
    var masq: Bool
    var clientToClient: Bool

    enum CodingKeys: String, CodingKey {
        case mtu
        case localAccess = "local_access"
        case masq
        case clientToClient = "client_to_client"
    }

    init(mtu: Int = 0, localAccess: Bool = false, masq: Bool = true, clientToClient: Bool = false) {
        self.mtu = mtu
        self.localAccess = localAccess
        self.masq = masq
        self.clientToClient = clientToClient
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        mtu = c.decodeVPNLossyInt(forKey: .mtu, default: 0)
        localAccess = c.decodeVPNFlexibleBool(forKey: .localAccess, default: false)
        masq = c.decodeVPNFlexibleBool(forKey: .masq, default: true)
        clientToClient = c.decodeVPNFlexibleBool(forKey: .clientToClient, default: false)
    }
}

// MARK: - F3.3B OpenVPN Server (`ovpn-server.*`)

struct OVPNServerConfig: Decodable, Equatable, Sendable {
    let initialization: Bool
    var mode: String
    var proto: String
    var port: Int
    var subnetV4: String
    var mask: String
    var subnetV6: String
    var tapAddress: String
    var tapMask: String
    var start: String
    var end: String
    var clientAuth: Int
    var accessScope: Int
    var auth: String
    var cipher: String
    var lzo: Bool
    var hmac: Bool
    var ta: String
    var ca: String
    var cert: String
    var key: String
    var dh: String
    var clientToClient: Bool
    var verb: String
    var localAccess: Bool

    enum CodingKeys: String, CodingKey {
        case initialization
        case mode
        case proto
        case port
        case subnetV4 = "subnetv4"
        case mask
        case subnetV6 = "subnetv6"
        case tapAddress = "tap_address"
        case tapMask = "tap_mask"
        case start
        case end
        case clientAuth = "client_auth"
        case accessScope = "access_scope"
        case auth
        case cipher
        case lzo
        case hmac
        case ta
        case ca
        case cert
        case key
        case dh
        case clientToClient = "client_to_client"
        case verb
        case localAccess = "local_access"
    }

    init(
        initialization: Bool = false,
        mode: String = "tun",
        proto: String = "tcp",
        port: Int = 1194,
        subnetV4: String = "10.8.0.0",
        mask: String = "255.255.255.0",
        subnetV6: String = "",
        tapAddress: String = "",
        tapMask: String = "255.255.255.0",
        start: String = "",
        end: String = "",
        clientAuth: Int = 1,
        accessScope: Int = 0,
        auth: String = "SHA256",
        cipher: String = "AES-256-GCM",
        lzo: Bool = false,
        hmac: Bool = false,
        ta: String = "",
        ca: String = "",
        cert: String = "",
        key: String = "",
        dh: String = "",
        clientToClient: Bool = false,
        verb: String = "0",
        localAccess: Bool = false
    ) {
        self.initialization = initialization
        self.mode = mode
        self.proto = proto
        self.port = port
        self.subnetV4 = subnetV4
        self.mask = mask
        self.subnetV6 = subnetV6
        self.tapAddress = tapAddress
        self.tapMask = tapMask
        self.start = start
        self.end = end
        self.clientAuth = clientAuth
        self.accessScope = accessScope
        self.auth = auth
        self.cipher = cipher
        self.lzo = lzo
        self.hmac = hmac
        self.ta = ta
        self.ca = ca
        self.cert = cert
        self.key = key
        self.dh = dh
        self.clientToClient = clientToClient
        self.verb = verb
        self.localAccess = localAccess
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        initialization = c.decodeVPNFlexibleBool(forKey: .initialization, default: false)
        mode = (try? c.decodeIfPresent(String.self, forKey: .mode)) ?? "tun"
        proto = (try? c.decodeIfPresent(String.self, forKey: .proto)) ?? "tcp"
        port = c.decodeVPNLossyInt(forKey: .port, default: 1194)
        subnetV4 = (try? c.decodeIfPresent(String.self, forKey: .subnetV4)) ?? "10.8.0.0"
        mask = (try? c.decodeIfPresent(String.self, forKey: .mask)) ?? "255.255.255.0"
        subnetV6 = (try? c.decodeIfPresent(String.self, forKey: .subnetV6)) ?? ""
        tapAddress = (try? c.decodeIfPresent(String.self, forKey: .tapAddress)) ?? ""
        tapMask = (try? c.decodeIfPresent(String.self, forKey: .tapMask)) ?? "255.255.255.0"
        start = (try? c.decodeIfPresent(String.self, forKey: .start)) ?? ""
        end = (try? c.decodeIfPresent(String.self, forKey: .end)) ?? ""
        clientAuth = c.decodeVPNLossyInt(forKey: .clientAuth, default: 1)
        accessScope = c.decodeVPNLossyInt(forKey: .accessScope, default: 0)
        auth = (try? c.decodeIfPresent(String.self, forKey: .auth)) ?? "SHA256"
        cipher = (try? c.decodeIfPresent(String.self, forKey: .cipher)) ?? "AES-256-GCM"
        lzo = c.decodeVPNFlexibleBool(forKey: .lzo, default: false)
        hmac = c.decodeVPNFlexibleBool(forKey: .hmac, default: false)
        ta = (try? c.decodeIfPresent(String.self, forKey: .ta)) ?? ""
        ca = (try? c.decodeIfPresent(String.self, forKey: .ca)) ?? ""
        cert = (try? c.decodeIfPresent(String.self, forKey: .cert)) ?? ""
        key = (try? c.decodeIfPresent(String.self, forKey: .key)) ?? ""
        dh = (try? c.decodeIfPresent(String.self, forKey: .dh)) ?? ""
        clientToClient = c.decodeVPNFlexibleBool(forKey: .clientToClient, default: false)
        verb = c.decodeVPNLossyString(forKey: .verb) ?? "0"
        localAccess = c.decodeVPNFlexibleBool(forKey: .localAccess, default: false)
    }

    var subnetV4CIDR: String {
        guard !subnetV4.isEmpty else { return "" }
        if subnetV4.contains("/") { return subnetV4 }
        if let prefix = VPNValidation.netmaskToCIDRPrefix(mask) {
            return "\(subnetV4)/\(prefix)"
        }
        return "\(subnetV4)/24"
    }
}

struct OVPNServerGenerateCertParams: Encodable, Sendable {
    let ca: String?
    let dh: String?
}

struct OVPNServerSetConfigParams: Encodable, Sendable {
    let mode: String
    let proto: String
    let port: Int
    let subnetV4: String?
    let mask: String?
    let subnetV6: String?
    let tapAddress: String?
    let tapMask: String?
    let start: String?
    let end: String?
    let clientAuth: Int
    let auth: String
    let cipher: String
    let lzo: Bool
    let hmac: Bool
    let ta: String?
    let ca: String?
    let cert: String?
    let key: String?
    let dh: String?
    let clientToClient: Bool
    let verb: String

    enum CodingKeys: String, CodingKey {
        case mode
        case proto
        case port
        case subnetV4 = "subnetv4"
        case mask
        case subnetV6 = "subnetv6"
        case tapAddress = "tap_address"
        case tapMask = "tap_mask"
        case start
        case end
        case clientAuth = "client_auth"
        case auth
        case cipher
        case lzo
        case hmac
        case ta
        case ca
        case cert
        case key
        case dh
        case clientToClient = "client_to_client"
        case verb
    }
}

struct OVPNServerExportConfigParams: Encodable, Sendable {
    let address: [String]
}

struct OVPNServerUserItem: Codable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { username }
    let username: String
    let password: String
}

struct OVPNServerUserListResponse: Decodable, Equatable, Sendable {
    let userList: [OVPNServerUserItem]

    enum CodingKeys: String, CodingKey {
        case userList = "user_list"
    }

    init(userList: [OVPNServerUserItem] = []) {
        self.userList = userList
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        userList = (try? c.decodeIfPresent([OVPNServerUserItem].self, forKey: .userList)) ?? []
    }
}

struct OVPNServerRemoveUserParams: Encodable, Sendable {
    let username: String?
    let password: String?
    let all: Bool?
}

struct OVPNServerStatusResponse: Decodable, Equatable, Sendable {
    let status: Int
    let initialization: Bool
    let rxBytes: Int64
    let txBytes: Int64
    let tunnelIP: String
    let log: String
    let conflictList: [VPNAddressConflict]

    enum CodingKeys: String, CodingKey {
        case status
        case initialization
        case rxBytes = "rx_bytes"
        case txBytes = "tx_bytes"
        case tunnelIP = "tunnel_ip"
        case log
        case conflictList = "conflict_list"
    }

    init(
        status: Int = 0,
        initialization: Bool = false,
        rxBytes: Int64 = 0,
        txBytes: Int64 = 0,
        tunnelIP: String = "",
        log: String = "",
        conflictList: [VPNAddressConflict] = []
    ) {
        self.status = status
        self.initialization = initialization
        self.rxBytes = rxBytes
        self.txBytes = txBytes
        self.tunnelIP = tunnelIP
        self.log = log
        self.conflictList = conflictList
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        status = c.decodeVPNLossyInt(forKey: .status, default: 0)
        initialization = c.decodeVPNFlexibleBool(forKey: .initialization, default: false)
        rxBytes = (try? c.decodeIfPresent(FlexibleInt64.self, forKey: .rxBytes))?.value ?? 0
        txBytes = (try? c.decodeIfPresent(FlexibleInt64.self, forKey: .txBytes))?.value ?? 0
        tunnelIP = (try? c.decodeIfPresent(String.self, forKey: .tunnelIP)) ?? ""
        log = (try? c.decodeIfPresent(String.self, forKey: .log)) ?? ""
        conflictList = (try? c.decodeIfPresent([VPNAddressConflict].self, forKey: .conflictList)) ?? []
    }
}

struct OVPNServerSetting: Codable, Equatable, Sendable {
    var mtu: Int
    var localAccess: Bool
    var masq: Bool

    enum CodingKeys: String, CodingKey {
        case mtu
        case localAccess = "local_access"
        case masq
    }

    init(mtu: Int = 0, localAccess: Bool = false, masq: Bool = true) {
        self.mtu = mtu
        self.localAccess = localAccess
        self.masq = masq
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        mtu = c.decodeVPNLossyInt(forKey: .mtu, default: 0)
        localAccess = c.decodeVPNFlexibleBool(forKey: .localAccess, default: false)
        masq = c.decodeVPNFlexibleBool(forKey: .masq, default: true)
    }
}

// MARK: - F3.3C Tor (`tor.*`)

struct TorConfig: Decodable, Equatable, Sendable {
    var enable: Bool
    var manual: Bool
    var countries: [String]

    enum CodingKeys: String, CodingKey {
        case enable
        case manual
        case countries
    }

    init(enable: Bool = false, manual: Bool = false, countries: [String] = []) {
        self.enable = enable
        self.manual = manual
        self.countries = countries
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enable = c.decodeVPNFlexibleBool(forKey: .enable, default: false)
        manual = c.decodeVPNFlexibleBool(forKey: .manual, default: false)
        countries = (try? c.decodeIfPresent([String].self, forKey: .countries)) ?? []
    }
}

struct TorSetConfigParams: Encodable, Sendable {
    let enable: Bool
    let manual: Bool
    let countries: [String]?
}

struct TorStatusPayload: Decodable, Equatable, Sendable {
    let status: Int
    let log: String?

    enum CodingKeys: String, CodingKey {
        case status
        case log
    }

    init(status: Int = 0, log: String? = nil) {
        self.status = status
        self.log = log
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        status = c.decodeVPNLossyInt(forKey: .status, default: 0)
        log = try? c.decodeIfPresent(String.self, forKey: .log)
    }
}

struct TorCountryOption: Identifiable, Hashable, Sendable {
    var id: String { code }
    let code: String
    let localizedName: String

    static let allCountries: [TorCountryOption] = {
        let zhLocale = Locale(identifier: "zh_Hans_CN")
        let enLocale = Locale(identifier: "en_US")
        return Locale.Region.isoRegions
            .map(\.identifier)
            .filter { $0.count == 2 && $0.allSatisfy(\.isASCII) }
            .sorted()
            .map { code in
                let name = zhLocale.localizedString(forRegionCode: code)
                    ?? enLocale.localizedString(forRegionCode: code)
                    ?? code
                return TorCountryOption(code: code, localizedName: name)
            }
    }()
}
