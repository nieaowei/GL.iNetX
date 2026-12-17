import Foundation

// MARK: - System Status Extension Model for Clients & DPI (`system.get_status`)

struct DPIBaseServiceInfo: Decodable, Equatable, Sendable {
    let status: ClientsFlexibleInt
    let libUpdateTime: String?
    let libVersion: String?

    var isActivated: Bool {
        status.value != 0
    }

    enum CodingKeys: String, CodingKey {
        case status
        case libUpdateTime = "lib_update_time"
        case libVersion = "lib_version"
    }

    init(
        status: ClientsFlexibleInt = ClientsFlexibleInt(0),
        libUpdateTime: String? = nil,
        libVersion: String? = nil
    ) {
        self.status = status
        self.libUpdateTime = libUpdateTime
        self.libVersion = libVersion
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        status = (try? c.decodeIfPresent(ClientsFlexibleInt.self, forKey: .status)) ?? ClientsFlexibleInt(0)
        libUpdateTime = try? c.decodeIfPresent(String.self, forKey: .libUpdateTime)
        libVersion = try? c.decodeIfPresent(String.self, forKey: .libVersion)
    }
}

struct ClientsSystemDetail: Decodable, Equatable, Sendable {
    let mode: Int?
    let netnatEnabled: Bool
    let sqmEnabled: Bool
    let prioEnabled: Bool
    let qosEnabled: Bool
    let contentProtectionEnabled: Bool
    let flowStatisticsEnabled: Bool
    let timeSyncStatus: Bool
    let lanIP: String?
    let lanNetmask: String?
    let dpiInfo: DPIBaseServiceInfo?

    enum CodingKeys: String, CodingKey {
        case mode
        case netnatEnabled = "netnat_enabled"
        case sqmEnabled = "sqm_enabled"
        case prioEnabled = "prio_enabled"
        case qosEnabled = "qos_enabled"
        case contentProtectionEnabled = "content_protection_enabled"
        case flowStatisticsEnabled = "flow_statistics_enabled"
        case timeSyncStatus = "time_sync_status"
        case lanIP = "lan_ip"
        case lanNetmask = "lan_netmask"
        case dpiInfo = "dpi_info"
    }

    init(
        mode: Int? = 0,
        netnatEnabled: Bool = false,
        sqmEnabled: Bool = false,
        prioEnabled: Bool = false,
        qosEnabled: Bool = false,
        contentProtectionEnabled: Bool = false,
        flowStatisticsEnabled: Bool = false,
        timeSyncStatus: Bool = true,
        lanIP: String? = nil,
        lanNetmask: String? = nil,
        dpiInfo: DPIBaseServiceInfo? = nil
    ) {
        self.mode = mode
        self.netnatEnabled = netnatEnabled
        self.sqmEnabled = sqmEnabled
        self.prioEnabled = prioEnabled
        self.qosEnabled = qosEnabled
        self.contentProtectionEnabled = contentProtectionEnabled
        self.flowStatisticsEnabled = flowStatisticsEnabled
        self.timeSyncStatus = timeSyncStatus
        self.lanIP = lanIP
        self.lanNetmask = lanNetmask
        self.dpiInfo = dpiInfo
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        mode = c.decodeLossyOptionalInt(forKey: .mode)
        netnatEnabled = c.decodeFlexibleBoolValue(forKey: .netnatEnabled, default: false)
        sqmEnabled = c.decodeFlexibleBoolValue(forKey: .sqmEnabled, default: false)
        prioEnabled = c.decodeFlexibleBoolValue(forKey: .prioEnabled, default: false)
        qosEnabled = c.decodeFlexibleBoolValue(forKey: .qosEnabled, default: false)
        contentProtectionEnabled = c.decodeFlexibleBoolValue(forKey: .contentProtectionEnabled, default: false)
        flowStatisticsEnabled = c.decodeFlexibleBoolValue(forKey: .flowStatisticsEnabled, default: false)
        timeSyncStatus = c.decodeFlexibleBoolValue(forKey: .timeSyncStatus, default: false)
        lanIP = try? c.decodeIfPresent(String.self, forKey: .lanIP)
        lanNetmask = try? c.decodeIfPresent(String.self, forKey: .lanNetmask)
        dpiInfo = try? c.decodeIfPresent(EmptyArrayOrObject<DPIBaseServiceInfo>.self, forKey: .dpiInfo)?.value
    }
}

struct ClientsNetworkStatusItem: Decodable, Equatable, Sendable {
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
        interface = try? c.decodeIfPresent(String.self, forKey: .interface)
        online = c.decodeFlexibleBoolValue(forKey: .online, default: false)
        up = c.decodeFlexibleBoolValue(forKey: .up, default: false)
    }
}

struct ClientsSystemStatusResponse: Decodable, Equatable, Sendable {
    let system: ClientsSystemDetail?
    let network: [ClientsNetworkStatusItem]

    enum CodingKeys: String, CodingKey {
        case system
        case network
    }

    init(system: ClientsSystemDetail? = nil, network: [ClientsNetworkStatusItem] = []) {
        self.system = system
        self.network = network
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        system = try? c.decodeIfPresent(ClientsSystemDetail.self, forKey: .system)
        network = (try? c.decodeIfPresent([ClientsNetworkStatusItem].self, forKey: .network)) ?? []
    }

    var systemMode: Int {
        system?.mode ?? 0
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

    var netnatEnabled: Bool {
        system?.netnatEnabled ?? false
    }

    var sqmEnabled: Bool {
        system?.sqmEnabled ?? false
    }

    var prioEnabled: Bool {
        system?.prioEnabled ?? false
    }

    var supportsSpeedLimitMode: Bool {
        [0, 6].contains(systemMode)
    }

    var supportsStaticBindMode: Bool {
        systemMode == 0
    }

    var supportsAccessControlMode: Bool {
        [0, 2, 6].contains(systemMode)
    }

    var speedLimitConflictReasons: [String] {
        var reasons: [String] = []
        if netnatEnabled {
            reasons.append(L10n.Clients.networkAccelerationNetnat)
        }
        if sqmEnabled {
            reasons.append(L10n.Common.sqmQueueManagement)
        }
        if prioEnabled {
            reasons.append(L10n.Clients.dpiQosPriority)
        }
        return reasons
    }

    var isSpeedLimitBlockedByConflict: Bool {
        !speedLimitConflictReasons.isEmpty
    }
}


// MARK: - F2.7 Client Device Class & Link Type Metadata

enum ClientDeviceClass: String, CaseIterable, Identifiable, Codable, Sendable {
    case computer
    case phone
    case pad
    case camera
    case watch
    case laptop
    case printer
    case sound
    case television
    case smartappliances
    case games
    case gateway
    case nas
    case server
    case `switch`
    case unknown

    var id: String { rawValue }

    static var selectableCases: [ClientDeviceClass] {
        [
            .computer, .phone, .pad, .camera, .watch,
            .laptop, .printer, .sound, .television, .smartappliances,
            .games, .gateway, .nas, .server, .switch
        ]
    }

    init(rawClass: String?) {
        let normalized = (rawClass ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        self = ClientDeviceClass(rawValue: normalized) ?? .unknown
    }

    var rpcValue: String {
        self == .unknown ? "" : rawValue
    }

    var title: String {
        switch self {
        case .computer: return L10n.Clients.desktop
        case .phone: return L10n.Clients.phone
        case .pad: return L10n.Clients.tablet
        case .camera: return L10n.Clients.camera
        case .watch: return L10n.Clients.smartwatch
        case .laptop: return L10n.Clients.laptop
        case .printer: return L10n.Clients.printer
        case .sound: return L10n.Clients.smartSpeaker
        case .television: return L10n.Clients.tv
        case .smartappliances: return L10n.Clients.smartHome
        case .games: return L10n.Clients.gameConsole
        case .gateway: return L10n.Clients.gatewayRouter
        case .nas: return L10n.Clients.nasStorage
        case .server: return L10n.Common.server
        case .switch: return L10n.Clients.switchLabel
        case .unknown: return L10n.Clients.defaultDevice
        }
    }

    var systemImage: String {
        switch self {
        case .computer: return "desktopcomputer"
        case .phone: return "iphone"
        case .pad: return "ipad"
        case .camera: return "web.camera"
        case .watch: return "applewatch"
        case .laptop: return "laptopcomputer"
        case .printer: return "printer"
        case .sound: return "hifispeaker"
        case .television: return "tv"
        case .smartappliances: return "homekit"
        case .games: return "gamecontroller"
        case .gateway: return "wifi.router"
        case .nas: return "externaldrive.connected.to.line.below"
        case .server: return "server.rack"
        case .switch: return "network"
        case .unknown: return "macpro.gen3"
        }
    }
}

struct ClientLinkDescriptor: Equatable, Sendable {
    let type: Int
    let iconKey: String
    let label: String
    let systemImage: String
    let isGuestOrIoT: Bool

    static func resolve(type: Int, isMLO: Bool) -> ClientLinkDescriptor {
        let mloSuffix = isMLO ? "-mlo" : ""
        let mainTypes: Set<Int> = [0, 1, 2, 8, 9, 11]
        let isGuestOrIoT = !mainTypes.contains(type)

        switch type {
        case 0:
            return ClientLinkDescriptor(type: type, iconKey: "wifi\(mloSuffix)-2g", label: "2.4 GHz Wi-Fi", systemImage: "wifi", isGuestOrIoT: isGuestOrIoT)
        case 1:
            return ClientLinkDescriptor(type: type, iconKey: "wifi\(mloSuffix)-5g", label: "5 GHz Wi-Fi", systemImage: "wifi", isGuestOrIoT: isGuestOrIoT)
        case 2:
            return ClientLinkDescriptor(type: type, iconKey: "lan", label: L10n.Clients.ethernet, systemImage: "cable.connector", isGuestOrIoT: isGuestOrIoT)
        case 3:
            return ClientLinkDescriptor(type: type, iconKey: "guest-wifi\(mloSuffix)-2g", label: L10n.Clients.n2g4GuestWifi, systemImage: "wifi.circle", isGuestOrIoT: isGuestOrIoT)
        case 4:
            return ClientLinkDescriptor(type: type, iconKey: "guest-wifi\(mloSuffix)-5g", label: L10n.Clients.n5gGuestWifi, systemImage: "wifi.circle", isGuestOrIoT: isGuestOrIoT)
        case 7:
            return ClientLinkDescriptor(type: type, iconKey: "edgerouter", label: "EdgeRouter", systemImage: "point.3.connected.trianglepath.dotted", isGuestOrIoT: isGuestOrIoT)
        case 8:
            return ClientLinkDescriptor(type: type, iconKey: "ovpn-tap", label: "OpenVPN TAP", systemImage: "lock.shield", isGuestOrIoT: isGuestOrIoT)
        case 9:
            return ClientLinkDescriptor(type: type, iconKey: "wifi-mlo", label: "MLO Wi-Fi", systemImage: "wifi", isGuestOrIoT: isGuestOrIoT)
        case 10:
            return ClientLinkDescriptor(type: type, iconKey: "guest-wifi-mlo", label: L10n.Clients.mloGuestWifi, systemImage: "wifi.circle", isGuestOrIoT: isGuestOrIoT)
        case 11:
            return ClientLinkDescriptor(type: type, iconKey: "wifi\(mloSuffix)-6g", label: "6 GHz Wi-Fi", systemImage: "wifi", isGuestOrIoT: isGuestOrIoT)
        case 12:
            return ClientLinkDescriptor(type: type, iconKey: "guest-wifi\(mloSuffix)-6g", label: L10n.Clients.n6gGuestWifi, systemImage: "wifi.circle", isGuestOrIoT: isGuestOrIoT)
        case 13:
            return ClientLinkDescriptor(type: type, iconKey: "USB", label: L10n.Common.usbTethering, systemImage: "cable.connector.horizontal", isGuestOrIoT: isGuestOrIoT)
        case 15:
            return ClientLinkDescriptor(type: type, iconKey: "wifi-iot-2g", label: "2.4 GHz IoT Wi-Fi", systemImage: "sensor.tag.radiowaves.forward", isGuestOrIoT: isGuestOrIoT)
        case 16:
            return ClientLinkDescriptor(type: type, iconKey: "wifi-iot-5g", label: "5 GHz IoT Wi-Fi", systemImage: "sensor.tag.radiowaves.forward", isGuestOrIoT: isGuestOrIoT)
        case 17:
            return ClientLinkDescriptor(type: type, iconKey: "lan-guest", label: L10n.Clients.guestVlan, systemImage: "cable.connector", isGuestOrIoT: isGuestOrIoT)
        case 18:
            return ClientLinkDescriptor(type: type, iconKey: "lan-iot", label: "IoT VLAN", systemImage: "cable.connector", isGuestOrIoT: isGuestOrIoT)
        case 19:
            return ClientLinkDescriptor(type: type, iconKey: "lan-customize", label: L10n.Clients.customVlan, systemImage: "cable.connector", isGuestOrIoT: isGuestOrIoT)
        case 20:
            return ClientLinkDescriptor(type: type, iconKey: "wifi-s1g", label: "HaLow (S1G)", systemImage: "antenna.radiowaves.left.and.right", isGuestOrIoT: isGuestOrIoT)
        default:
            return ClientLinkDescriptor(type: type, iconKey: "unknown", label: L10n.Clients.unknownConnection(type), systemImage: "network", isGuestOrIoT: isGuestOrIoT)
        }
    }
}

// MARK: - F2.7 Clients Models (`clients.*`)

enum ClientSortField: String, CaseIterable, Identifiable, Sendable {
    case onlineTime = "online_time"
    case name = "name"
    case ip = "ip"
    case tx = "tx"
    case rx = "rx"
    case lanGuest = "lan_guest"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .onlineTime: return L10n.Clients.connectionTime
        case .name: return L10n.Clients.deviceName
        case .ip: return L10n.Common.ipAddress
        case .tx: return L10n.Clients.uploadSpeed
        case .rx: return L10n.Clients.downloadSpeed
        case .lanGuest: return L10n.Clients.network
        }
    }
}

enum ClientSortOrder: String, CaseIterable, Identifiable, Sendable {
    case ascending
    case descending

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ascending: return L10n.Clients.ascending
        case .descending: return L10n.Clients.descending
        }
    }
}

struct ClientInfo: Decodable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { normalizedMAC }

    let mac: String
    let ip: String
    let ipv6: [String]
    let name: String
    let alias: String?
    let deviceClass: String?
    let type: Int
    let iface: String?
    let isMld: Bool
    let remote: Bool
    let online: Bool
    let blocked: Bool
    let onlineTime: Int64
    let lastUpdateRate: Int64?
    let tx: FlexibleInt64
    let rx: FlexibleInt64
    let limitTx: FlexibleInt64
    let limitRx: FlexibleInt64
    let totalTx: FlexibleInt64
    let totalRx: FlexibleInt64
    let totalTxInit: FlexibleInt64?
    let totalRxInit: FlexibleInt64?

    enum CodingKeys: String, CodingKey {
        case mac
        case ip
        case ipv6
        case name
        case alias
        case deviceClass = "class"
        case type
        case iface
        case isMld = "is_mld"
        case remote
        case online
        case blocked
        case onlineTime = "online_time"
        case lastUpdateRate = "last_update_rate"
        case tx
        case rx
        case limitTx = "limit_tx"
        case limitRx = "limit_rx"
        case totalTx = "total_tx"
        case totalRx = "total_rx"
        case totalTxInit = "total_tx_init"
        case totalRxInit = "total_rx_init"
    }

    init(
        mac: String,
        ip: String = "",
        ipv6: [String] = [],
        name: String = "",
        alias: String? = nil,
        deviceClass: String? = nil,
        type: Int = 2,
        iface: String? = nil,
        isMld: Bool = false,
        remote: Bool = false,
        online: Bool = true,
        blocked: Bool = false,
        onlineTime: Int64 = 0,
        lastUpdateRate: Int64? = nil,
        tx: FlexibleInt64 = 0,
        rx: FlexibleInt64 = 0,
        limitTx: FlexibleInt64 = 0,
        limitRx: FlexibleInt64 = 0,
        totalTx: FlexibleInt64 = 0,
        totalRx: FlexibleInt64 = 0,
        totalTxInit: FlexibleInt64? = nil,
        totalRxInit: FlexibleInt64? = nil
    ) {
        self.mac = mac
        self.ip = ip
        self.ipv6 = ipv6
        self.name = name
        self.alias = alias
        self.deviceClass = deviceClass
        self.type = type
        self.iface = iface
        self.isMld = isMld
        self.remote = remote
        self.online = online
        self.blocked = blocked
        self.onlineTime = onlineTime
        self.lastUpdateRate = lastUpdateRate
        self.tx = tx
        self.rx = rx
        self.limitTx = limitTx
        self.limitRx = limitRx
        self.totalTx = totalTx
        self.totalRx = totalRx
        self.totalTxInit = totalTxInit
        self.totalRxInit = totalRxInit
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        mac = try c.decode(String.self, forKey: .mac)
        ip = (try? c.decodeIfPresent(String.self, forKey: .ip)) ?? ""
        ipv6 = (try? c.decodeIfPresent([String].self, forKey: .ipv6)) ?? []
        name = (try? c.decodeIfPresent(String.self, forKey: .name)) ?? ""
        alias = try? c.decodeIfPresent(String.self, forKey: .alias)
        deviceClass = try? c.decodeIfPresent(String.self, forKey: .deviceClass)
        type = c.decodeLossyInt(forKey: .type, default: 2)
        iface = try? c.decodeIfPresent(String.self, forKey: .iface)
        isMld = c.decodeFlexibleBoolValue(forKey: .isMld, default: false)
        remote = c.decodeFlexibleBoolValue(forKey: .remote, default: false)
        online = c.decodeFlexibleBoolValue(forKey: .online, default: false)
        blocked = c.decodeFlexibleBoolValue(forKey: .blocked, default: false)
        onlineTime = c.decodeLossyFlexibleInt64(forKey: .onlineTime, default: 0).value
        lastUpdateRate = c.decodeLossyOptionalFlexibleInt64(forKey: .lastUpdateRate)?.value
        tx = c.decodeLossyFlexibleInt64(forKey: .tx, default: 0)
        rx = c.decodeLossyFlexibleInt64(forKey: .rx, default: 0)
        limitTx = c.decodeLossyFlexibleInt64(forKey: .limitTx, default: 0)
        limitRx = c.decodeLossyFlexibleInt64(forKey: .limitRx, default: 0)
        totalTx = c.decodeLossyFlexibleInt64(forKey: .totalTx, default: 0)
        totalRx = c.decodeLossyFlexibleInt64(forKey: .totalRx, default: 0)
        totalTxInit = c.decodeLossyOptionalFlexibleInt64(forKey: .totalTxInit)
        totalRxInit = c.decodeLossyOptionalFlexibleInt64(forKey: .totalRxInit)
    }

    var normalizedMAC: String {
        ClientsValidation.normalizeMAC(mac) ?? mac.uppercased()
    }

    var displayName: String {
        if let alias, !alias.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return alias.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedName.isEmpty ? L10n.Clients.unknownDevice : trimmedName
    }

    var briefIP: String {
        if !ip.isEmpty {
            return ip
        }
        return ipv6.first ?? ""
    }

    var isExcludedType: Bool {
        type == 5 || type == 6
    }

    var isRandomMAC: Bool {
        ClientsValidation.isRandomMAC(normalizedMAC)
    }

    var resolvedDeviceClass: ClientDeviceClass {
        ClientDeviceClass(rawClass: deviceClass)
    }

    var linkDescriptor: ClientLinkDescriptor {
        ClientLinkDescriptor.resolve(type: type, isMLO: isMld)
    }

    var effectiveTxBytesPerSec: Int64 {
        online ? max(0, tx.value) : 0
    }

    var effectiveRxBytesPerSec: Int64 {
        online ? max(0, rx.value) : 0
    }

    var hasSpeedLimit: Bool {
        limitTx.value > 0 || limitRx.value > 0
    }
}

struct ClientsListResponse: Decodable, Equatable, Sendable {
    let clients: [ClientInfo]

    init(clients: [ClientInfo] = []) {
        self.clients = clients
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        clients = (try? c.decodeIfPresent([ClientInfo].self, forKey: .clients)) ?? []
    }

    private enum CodingKeys: String, CodingKey {
        case clients
    }
}

struct ClientsStatusResponse: Decodable, Equatable, Sendable {
    let cableTotal: Int
    let wirelessTotal: Int
    let usbethTotal: Int?
    let autoRemoveOffline: Bool

    enum CodingKeys: String, CodingKey {
        case cableTotal = "cable_total"
        case wirelessTotal = "wireless_total"
        case usbethTotal = "usbeth_total"
        case autoRemoveOffline = "auto_remove_offline"
    }

    init(
        cableTotal: Int = 0,
        wirelessTotal: Int = 0,
        usbethTotal: Int? = nil,
        autoRemoveOffline: Bool = false
    ) {
        self.cableTotal = cableTotal
        self.wirelessTotal = wirelessTotal
        self.usbethTotal = usbethTotal
        self.autoRemoveOffline = autoRemoveOffline
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        cableTotal = c.decodeLossyInt(forKey: .cableTotal, default: 0)
        wirelessTotal = c.decodeLossyInt(forKey: .wirelessTotal, default: 0)
        usbethTotal = c.decodeLossyOptionalInt(forKey: .usbethTotal)
        autoRemoveOffline = c.decodeFlexibleBoolValue(forKey: .autoRemoveOffline, default: false)
    }
}

struct ClientsSetInfoParams: Encodable, Equatable, Sendable {
    let mac: String
    let alias: String
    let deviceClass: String

    enum CodingKeys: String, CodingKey {
        case mac
        case alias
        case deviceClass = "class"
    }
}

struct ClientsRemoveOfflineParams: Encodable, Equatable, Sendable {
    let mac: String
}

struct ClientsSetCacheOfflineParams: Encodable, Equatable, Sendable {
    let autoRemoveOffline: Bool

    enum CodingKeys: String, CodingKey {
        case autoRemoveOffline = "auto_remove_offline"
    }
}

// MARK: - F2.7 Per-Client Speed Limit (`qos.*`)

struct QoSSetSpeedLimitParams: Encodable, Equatable, Sendable {
    let mac: String
    let download: Int64
    let upload: Int64
}

struct QoSRemoveSpeedLimitParams: Encodable, Equatable, Sendable {
    let mac: String
}

