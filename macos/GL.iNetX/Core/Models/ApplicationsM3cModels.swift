import Foundation

// MARK: - Reload Trigger & Shared Tolerant Primitives

struct AppsM3cReloadTrigger: Equatable, Sendable {
    let connectionState: ConnectionState
    let systemInfo: SystemInfoResponse?
}

/// Lossless, Sendable dynamic JSON value used for schema-driven SDK4 plugins (`momo`, `avahi-daemon`, generic fallback).
enum M3cJSONValue: Codable, Equatable, Hashable, Sendable {
    case string(String)
    case int(Int64)
    case double(Double)
    case bool(Bool)
    case array([M3cJSONValue])
    case object([String: M3cJSONValue])
    case null

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let boolVal = try? container.decode(Bool.self) {
            self = .bool(boolVal)
        } else if let intVal = try? container.decode(Int64.self) {
            self = .int(intVal)
        } else if let doubleVal = try? container.decode(Double.self) {
            self = .double(doubleVal)
        } else if let strVal = try? container.decode(String.self) {
            self = .string(strVal)
        } else if let arrVal = try? container.decode([M3cJSONValue].self) {
            self = .array(arrVal)
        } else if let objVal = try? container.decode([String: M3cJSONValue].self) {
            self = .object(objVal)
        } else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unsupported JSON value")
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let value): try container.encode(value)
        case .int(let value): try container.encode(value)
        case .double(let value): try container.encode(value)
        case .bool(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .object(let value): try container.encode(value)
        case .null: try container.encodeNil()
        }
    }

    var stringValue: String {
        switch self {
        case .string(let value): return value
        case .int(let value): return String(value)
        case .double(let value): return String(value)
        case .bool(let value): return value ? "1" : "0"
        case .array(let arr): return arr.map(\.stringValue).joined(separator: ", ")
        case .object: return prettyJSONString
        case .null: return ""
        }
    }

    var stringArrayValue: [String] {
        switch self {
        case .array(let arr):
            return arr.map(\.stringValue).filter { !$0.isEmpty }
        case .string(let value):
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? [] : [trimmed]
        case .int(let value):
            return [String(value)]
        case .double(let value):
            return [String(value)]
        case .bool(let value):
            return [value ? "1" : "0"]
        case .object, .null:
            return []
        }
    }

    var boolValue: Bool? {
        switch self {
        case .bool(let value): return value
        case .int(let value): return value != 0
        case .string(let value):
            switch value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
            case "1", "true", "yes", "on": return true
            case "0", "false", "no", "off": return false
            default: return nil
            }
        default:
            return nil
        }
    }
}

private final class M3cFormattersBox: @unchecked Sendable {
    static let shared = M3cFormattersBox()

    private let lock = NSLock()
    private let zhDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter
    }()
    private let fileByteFormatter: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter
    }()
    private let prettyEncoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }()

    func formatDate(_ date: Date) -> String {
        lock.lock()
        defer { lock.unlock() }
        return zhDateFormatter.string(from: date)
    }

    func formatFileBytes(_ bytes: Int64) -> String {
        lock.lock()
        defer { lock.unlock() }
        return fileByteFormatter.string(fromByteCount: bytes)
    }

    func encodePretty<T: Encodable>(_ value: T) -> Data? {
        lock.lock()
        defer { lock.unlock() }
        return try? prettyEncoder.encode(value)
    }
}

extension M3cJSONValue {
    var prettyJSONString: String {
        guard let data = M3cFormattersBox.shared.encodePretty(self),
              let text = String(data: data, encoding: .utf8)
        else {
            return "{}"
        }
        return text
    }
}

private extension KeyedDecodingContainer {
    func decodeM3cString(forKey key: Key, default defaultValue: String = "") -> String {
        if let str = try? decodeIfPresent(String.self, forKey: key) {
            return str
        }
        if let intVal = try? decodeIfPresent(Int64.self, forKey: key) {
            return String(intVal)
        }
        if let boolVal = try? decodeIfPresent(Bool.self, forKey: key) {
            return boolVal ? "true" : "false"
        }
        return defaultValue
    }

    func decodeM3cOptionalString(forKey key: Key) -> String? {
        if let str = try? decodeIfPresent(String.self, forKey: key) {
            return str
        }
        if let intVal = try? decodeIfPresent(Int64.self, forKey: key) {
            return String(intVal)
        }
        return nil
    }

    func decodeM3cInt(forKey key: Key, default defaultValue: Int = 0) -> Int {
        if let intVal = try? decodeIfPresent(Int.self, forKey: key) {
            return intVal
        }
        if let strVal = try? decodeIfPresent(String.self, forKey: key),
           let parsed = Int(strVal.trimmingCharacters(in: .whitespacesAndNewlines)) {
            return parsed
        }
        return defaultValue
    }

    func decodeM3cOptionalInt(forKey key: Key) -> Int? {
        if let intVal = try? decodeIfPresent(Int.self, forKey: key) {
            return intVal
        }
        if let strVal = try? decodeIfPresent(String.self, forKey: key),
           let parsed = Int(strVal.trimmingCharacters(in: .whitespacesAndNewlines)) {
            return parsed
        }
        return nil
    }

    func decodeM3cInt64(forKey key: Key, default defaultValue: Int64 = 0) -> Int64 {
        if let intVal = try? decodeIfPresent(FlexibleInt64.self, forKey: key)?.value {
            return intVal
        }
        return defaultValue
    }

    func decodeM3cOptionalInt64(forKey key: Key) -> Int64? {
        try? decodeIfPresent(FlexibleInt64.self, forKey: key)?.value
    }

    func decodeM3cBool(forKey key: Key, default defaultValue: Bool = false) -> Bool {
        (try? decodeIfPresent(FlexibleBool.self, forKey: key)?.value) ?? defaultValue
    }
}

// MARK: - F3.6A Dynamic DNS (`ddns.*`, `firewall.get_wan_access`)

struct DDNSConfigResponse: Decodable, Equatable, Sendable {
    let deviceID: String
    let enableDDNS: Bool

    enum CodingKeys: String, CodingKey {
        case deviceID = "device_id"
        case enableDDNS = "enable_ddns"
    }

    init(deviceID: String = "", enableDDNS: Bool = false) {
        self.deviceID = deviceID
        self.enableDDNS = enableDDNS
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        deviceID = c.decodeM3cString(forKey: .deviceID)
        enableDDNS = c.decodeM3cBool(forKey: .enableDDNS, default: false)
    }

    var fullDomain: String {
        let trimmed = deviceID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        return "\(trimmed).glddns.com"
    }
}

struct DDNSSetConfigParams: Encodable, Equatable, Sendable {
    let enableDDNS: Bool

    enum CodingKeys: String, CodingKey {
        case enableDDNS = "enable_ddns"
    }
}

struct DDNSInterfaceIP: Decodable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { interface }
    let interface: String
    let ip: [String]

    enum CodingKeys: String, CodingKey {
        case interface
        case ip
    }

    init(interface: String, ip: [String]) {
        self.interface = interface
        self.ip = ip
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        interface = c.decodeM3cString(forKey: .interface)
        ip = (try? c.decodeIfPresent([String].self, forKey: .ip)) ?? []
    }

    var displayInterfaceName: String {
        let lower = interface.lowercased()
        let base: String
        if lower.hasPrefix("wan") {
            base = "有线 WAN"
        } else if lower.hasPrefix("secondwan") {
            base = "有线 WAN 2"
        } else if lower.hasPrefix("usbwan") {
            base = "USB 网络"
        } else if lower.hasPrefix("tethering") {
            base = "USB 网络共享"
        } else if lower.hasPrefix("wwan") {
            base = "中继 WWAN"
        } else if lower.hasPrefix("modem") || lower.hasPrefix("simo") {
            base = "蜂窝移动网络"
        } else {
            base = interface
        }
        return lower.hasSuffix("6") ? "\(base) (IPv6)" : base
    }
}

struct DDNSStatusResponse: Decodable, Equatable, Sendable {
    let ddns: String?
    let ddnsv6: String?
    let status: Int
    let ips: [DDNSInterfaceIP]

    enum CodingKeys: String, CodingKey {
        case ddns
        case ddnsv6
        case status
        case ips
    }

    init(ddns: String? = nil, ddnsv6: String? = nil, status: Int = 1, ips: [DDNSInterfaceIP] = []) {
        self.ddns = ddns
        self.ddnsv6 = ddnsv6
        self.status = status
        self.ips = ips
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ddns = c.decodeM3cOptionalString(forKey: .ddns)
        ddnsv6 = c.decodeM3cOptionalString(forKey: .ddnsv6)
        status = c.decodeM3cInt(forKey: .status, default: 1)
        ips = (try? c.decodeIfPresent([DDNSInterfaceIP].self, forKey: .ips)) ?? []
    }

    var statusTitle: String {
        switch status {
        case 0: return "解析正常"
        case 2: return "解析 IP 与设备 WAN IP 不一致"
        default: return "尚未解析到 DNS 记录"
        }
    }

    var statusDescription: String {
        switch status {
        case 0:
            return "DDNS 域名已正确解析为本设备的公网 IP。"
        case 2:
            return "从 DDNS 域名解析得到的 IP 地址与本设备的 WAN IP 不同。若路由器位于上级 NAT/光猫之后，请在上级路由器设置端口转发；如启用了 VPN 客户端，请确保 GL.iNet 服务不走 VPN。"
        default:
            return "未能在 DNS 服务器中找到此 DDNS 域名的 DNS 记录。记录同步通常需要最多 10 分钟，请确认互联网连接正常后重试。"
        }
    }
}

struct DDNSWANAccessStatus: Decodable, Equatable, Sendable {
    let enableHTTPS: Bool
    let enableSSH: Bool
    let enablePING: Bool
    let enableWhitelist: Bool

    enum CodingKeys: String, CodingKey {
        case enableHTTPS = "enable_https"
        case enableSSH = "enable_ssh"
        case enablePING = "enable_ping"
        case enableWhitelist = "enable_whitelist"
    }

    init(
        enableHTTPS: Bool = false,
        enableSSH: Bool = false,
        enablePING: Bool = false,
        enableWhitelist: Bool = false
    ) {
        self.enableHTTPS = enableHTTPS
        self.enableSSH = enableSSH
        self.enablePING = enablePING
        self.enableWhitelist = enableWhitelist
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enableHTTPS = c.decodeM3cBool(forKey: .enableHTTPS, default: false)
        enableSSH = c.decodeM3cBool(forKey: .enableSSH, default: false)
        enablePING = c.decodeM3cBool(forKey: .enablePING, default: false)
        enableWhitelist = c.decodeM3cBool(forKey: .enableWhitelist, default: false)
    }
}

// MARK: - F3.6B GoodCloud (`cloud.*`, `logread.get_system_log`)

struct GoodCloudConfigResponse: Decodable, Equatable, Sendable {
    let cloudEnable: Bool
    let cloudURL: String
    let awURL: String
    let awAPIURL: String
    let tokenInvalid: Bool
    let tokenStatus: Int
    let bindtype: String
    let rttyWeb: Bool
    let rttySSH: Bool
    let username: String?
    let email: String?
    let bindtime: Int64?

    enum CodingKeys: String, CodingKey {
        case cloudEnable = "cloud_enable"
        case cloudURL = "cloud_url"
        case awURL = "aw_url"
        case awAPIURL = "aw_api_url"
        case tokenInvalid = "token_invalid"
        case tokenStatus = "token_status"
        case bindtype
        case rttyWeb = "rtty_web"
        case rttySSH = "rtty_ssh"
        case username
        case email
        case bindtime
    }

    init(
        cloudEnable: Bool = false,
        cloudURL: String = "",
        awURL: String = "",
        awAPIURL: String = "",
        tokenInvalid: Bool = false,
        tokenStatus: Int = 0,
        bindtype: String = "",
        rttyWeb: Bool = false,
        rttySSH: Bool = false,
        username: String? = nil,
        email: String? = nil,
        bindtime: Int64? = nil
    ) {
        self.cloudEnable = cloudEnable
        self.cloudURL = cloudURL
        self.awURL = awURL
        self.awAPIURL = awAPIURL
        self.tokenInvalid = tokenInvalid
        self.tokenStatus = tokenStatus
        self.bindtype = bindtype
        self.rttyWeb = rttyWeb
        self.rttySSH = rttySSH
        self.username = username
        self.email = email
        self.bindtime = bindtime
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        cloudEnable = c.decodeM3cBool(forKey: .cloudEnable, default: false)
        cloudURL = c.decodeM3cString(forKey: .cloudURL)
        awURL = c.decodeM3cString(forKey: .awURL)
        awAPIURL = c.decodeM3cString(forKey: .awAPIURL)
        tokenInvalid = c.decodeM3cBool(forKey: .tokenInvalid, default: false)
        tokenStatus = c.decodeM3cInt(forKey: .tokenStatus, default: 0)
        bindtype = c.decodeM3cString(forKey: .bindtype)
        rttyWeb = c.decodeM3cBool(forKey: .rttyWeb, default: false)
        rttySSH = c.decodeM3cBool(forKey: .rttySSH, default: false)
        username = c.decodeM3cOptionalString(forKey: .username)
        email = c.decodeM3cOptionalString(forKey: .email)
        bindtime = c.decodeM3cOptionalInt64(forKey: .bindtime)
    }

    /// Mirrors WebUI getter `cloudBound`: `cloud_enable && !token_invalid && Boolean(username)`.
    var isBound: Bool {
        cloudEnable && !tokenInvalid && !(username?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
    }

    var tokenStatusDescription: String {
        switch tokenStatus {
        case 0: return "未连接 / 初始化"
        case 1: return "等待绑定"
        case 2: return "已绑定且在线"
        case 3: return "Token 验证中"
        case 4: return "Token 无效或过期"
        case 5: return "连接异常"
        default: return "状态 (\(tokenStatus))"
        }
    }

    var formattedBindTime: String? {
        guard let bindtime, bindtime > 0 else { return nil }
        let seconds = bindtime > 10_000_000_000 ? TimeInterval(bindtime) / 1000.0 : TimeInterval(bindtime)
        return M3cFormattersBox.shared.formatDate(Date(timeIntervalSince1970: seconds))
    }

    static func defaultServerURL(forCountryCode countryCode: String?) -> String {
        let code = (countryCode ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return code == "cn" ? "https://cloud.gl-inet.cn" : "https://www.goodcloud.xyz"
    }

    static let serverPresets: [(label: String, url: String)] = [
        ("中国大陆 (cloud.gl-inet.cn)", "https://cloud.gl-inet.cn"),
        ("国际 / GoodCloud (www.goodcloud.xyz)", "https://www.goodcloud.xyz")
    ]
}

struct GoodCloudSetConfigParams: Encodable, Equatable, Sendable {
    let cloudEnable: Bool
    let url: String?

    enum CodingKeys: String, CodingKey {
        case cloudEnable = "cloud_enable"
        case url
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(cloudEnable, forKey: .cloudEnable)
        if cloudEnable, let url, !url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            try c.encode(url.trimmingCharacters(in: .whitespacesAndNewlines), forKey: .url)
        }
    }
}

struct GoodCloudBindURLResponse: Decodable, Equatable, Sendable {
    let url: String?
    let rebind: Bool?

    enum CodingKeys: String, CodingKey {
        case url
        case rebind
    }

    init(url: String? = nil, rebind: Bool? = nil) {
        self.url = url
        self.rebind = rebind
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        url = c.decodeM3cOptionalString(forKey: .url)
        if c.contains(.rebind) {
            rebind = c.decodeM3cBool(forKey: .rebind, default: false)
        } else {
            rebind = nil
        }
    }

    /// Mirrors `gl-sdk4-ui-home.common.js.gz`: appends `&type=3` (rebind) or `&type=0` when query parameters are present.
    var resolvedServiceURL: String? {
        guard let url, !url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        let parts = url.split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false)
        if parts.count == 2, parts[1].contains("=") {
            let typeVal = (rebind == true) ? 3 : 0
            return "\(url)&type=\(typeVal)"
        }
        return url
    }
}

struct GoodCloudLogEntry: Equatable, Hashable, Identifiable, Sendable {
    let id: Int
    let timestamp: String
    let message: String
}

struct GoodCloudSystemLogResponse: Decodable, Equatable, Sendable {
    let log: String

    enum CodingKeys: String, CodingKey {
        case log
    }

    init(log: String = "") {
        self.log = log
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        log = c.decodeM3cString(forKey: .log)
    }

    var parsedEntries: [GoodCloudLogEntry] {
        let lines = log
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .reversed()

        return lines.enumerated().map { index, line in
            // Typical syslog timestamp prefix: "Mon Dec  1 12:34:56 2026 ..."
            let pattern = #"^([A-Z][a-z]{2}\s+[A-Z][a-z]{2}\s+\d+\s+\d{2}:\d{2}:\d{2}(?:\s+\d{4})?)\s+(.*)$"#
            if let regex = try? NSRegularExpression(pattern: pattern),
               let match = regex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)),
               let timeRange = Range(match.range(at: 1), in: line),
               let msgRange = Range(match.range(at: 2), in: line) {
                return GoodCloudLogEntry(
                    id: index,
                    timestamp: String(line[timeRange]),
                    message: String(line[msgRange])
                )
            }
            return GoodCloudLogEntry(id: index, timestamp: "", message: line)
        }
    }
}

struct GoodCloudGetLogParams: Encodable, Equatable, Sendable {
    let module: String
}

// MARK: - F3.6C opkg Plugins (`plugins.*`)

enum PluginsFilterStatus: Int, CaseIterable, Identifiable, Hashable, Sendable {
    /// CRITICAL: Router rejects `status: ""` with `-32602 Invalid params`. All MUST pass `4`.
    case all = 4
    case notInstalled = 0
    case installed = 1
    case updatable = 2
    case userRetention = 3

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .all: return "所有"
        case .notInstalled: return "未安装"
        case .installed: return "已安装"
        case .updatable: return "可用更新"
        case .userRetention: return "用户保留"
        }
    }

    func count(in repo: PluginsRepoStatusResponse) -> Int {
        switch self {
        case .all: return repo.countAll
        case .notInstalled: return repo.countNotInstalled
        case .installed: return repo.countInstalled
        case .updatable: return repo.countUpdatable
        case .userRetention: return repo.countReserve
        }
    }
}

struct PluginsRepoStatusResponse: Decodable, Equatable, Sendable {
    let status: Int
    let countAll: Int
    let countInstalled: Int
    let countNotInstalled: Int
    let countReserve: Int
    let countUpdatable: Int
    let timeLastUpdate: Int64
    let timeCurrent: Int64

    enum CodingKeys: String, CodingKey {
        case status
        case countAll = "count_all"
        case countInstalled = "count_installed"
        case countNotInstalled = "count_not_installed"
        case countReserve = "count_reserve"
        case countUpdatable = "count_updatable"
        case timeLastUpdate = "time_last_update"
        case timeCurrent = "time_current"
    }

    init(
        status: Int = 2,
        countAll: Int = 0,
        countInstalled: Int = 0,
        countNotInstalled: Int = 0,
        countReserve: Int = 0,
        countUpdatable: Int = 0,
        timeLastUpdate: Int64 = 0,
        timeCurrent: Int64 = 0
    ) {
        self.status = status
        self.countAll = countAll
        self.countInstalled = countInstalled
        self.countNotInstalled = countNotInstalled
        self.countReserve = countReserve
        self.countUpdatable = countUpdatable
        self.timeLastUpdate = timeLastUpdate
        self.timeCurrent = timeCurrent
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        status = c.decodeM3cInt(forKey: .status, default: 2)
        countAll = c.decodeM3cInt(forKey: .countAll, default: 0)
        countInstalled = c.decodeM3cInt(forKey: .countInstalled, default: 0)
        countNotInstalled = c.decodeM3cInt(forKey: .countNotInstalled, default: 0)
        countReserve = c.decodeM3cInt(forKey: .countReserve, default: 0)
        countUpdatable = c.decodeM3cInt(forKey: .countUpdatable, default: 0)
        timeLastUpdate = c.decodeM3cInt64(forKey: .timeLastUpdate, default: 0)
        timeCurrent = c.decodeM3cInt64(forKey: .timeCurrent, default: 0)
    }

    var isUpdating: Bool { status == 1 }
    var isFailed: Bool { status == 0 }

    var shouldAutoRefresh: Bool {
        timeLastUpdate == 0 || (timeCurrent - timeLastUpdate > 86_400)
    }

    var formattedLastUpdate: String {
        guard timeLastUpdate > 0 else { return "从未刷新" }
        return M3cFormattersBox.shared.formatDate(Date(timeIntervalSince1970: TimeInterval(timeLastUpdate)))
    }
}

struct PluginsGetListParams: Encodable, Equatable, Sendable {
    let status: Int
    let limit: Int
    let page: Int
    let searchCondition: String?
    let searchInitials: String?

    enum CodingKeys: String, CodingKey {
        case status
        case limit
        case page
        case searchCondition = "search_condition"
        case searchInitials = "search_initials"
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(status, forKey: .status)
        try c.encode(limit, forKey: .limit)
        try c.encode(page, forKey: .page)
        if let searchCondition, !searchCondition.isEmpty {
            try c.encode(searchCondition, forKey: .searchCondition)
        }
        if let searchInitials, !searchInitials.isEmpty {
            try c.encode(searchInitials, forKey: .searchInitials)
        }
    }
}

struct PluginsPackageItem: Decodable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { name }

    let name: String
    let version: String
    let newVersion: String?
    let size: Int64?
    let status: Int
    let uninstallable: Bool

    enum CodingKeys: String, CodingKey {
        case name
        case version
        case newVersion = "new_version"
        case size
        case status
        case uninstallable
    }

    init(
        name: String,
        version: String = "",
        newVersion: String? = nil,
        size: Int64? = nil,
        status: Int = 0,
        uninstallable: Bool = true
    ) {
        self.name = name
        self.version = version
        self.newVersion = newVersion
        self.size = size
        self.status = status
        self.uninstallable = uninstallable
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = c.decodeM3cString(forKey: .name)
        version = c.decodeM3cString(forKey: .version)
        newVersion = c.decodeM3cOptionalString(forKey: .newVersion)
        size = c.decodeM3cOptionalInt64(forKey: .size)
        status = c.decodeM3cInt(forKey: .status, default: 0)
        uninstallable = c.decodeM3cBool(forKey: .uninstallable, default: true)
    }

    var isInstalled: Bool { status == 1 || status == 2 }
    var isUpdatable: Bool { status == 2 }
    var isUserRetention: Bool { status == 3 }
    var isNotInstalled: Bool { status == 0 }
    var isSystemPackage: Bool { !uninstallable }

    /// Detects third-party LuCI plugins (`luci-app-*`) that render inside LuCI (`F3.7`).
    var isLuCIApp: Bool {
        name.lowercased().hasPrefix("luci-app-")
    }

    var luciServiceSlug: String? {
        guard isLuCIApp else { return nil }
        let suffix = String(name.dropFirst("luci-app-".count))
        return suffix.isEmpty ? nil : suffix
    }

    var suggestedLuCISubpath: String? {
        guard let slug = luciServiceSlug else { return nil }
        return "admin/services/\(slug)"
    }

    var formattedSize: String {
        guard let size, size > 0 else { return "未知" }
        return M3cFormattersBox.shared.formatFileBytes(size)
    }
}

struct PluginsPackageListResponse: Decodable, Equatable, Sendable {
    let packages: [PluginsPackageItem]
    let countSearch: Int?

    enum CodingKeys: String, CodingKey {
        case packages
        case countSearch = "count_search"
    }

    init(packages: [PluginsPackageItem] = [], countSearch: Int? = nil) {
        self.packages = packages
        self.countSearch = countSearch
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        packages = (try? c.decodeIfPresent([PluginsPackageItem].self, forKey: .packages)) ?? []
        countSearch = c.decodeM3cOptionalInt(forKey: .countSearch)
    }
}

struct PluginsPackageNameParams: Encodable, Equatable, Sendable {
    let name: String
}

struct PluginsPackageInfoResponse: Decodable, Equatable, Sendable {
    let info: String

    enum CodingKeys: String, CodingKey {
        case info
    }

    init(info: String = "") {
        self.info = info
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        info = c.decodeM3cString(forKey: .info)
    }
}

struct PluginsInstallParams: Encodable, Equatable, Sendable {
    let name: [String]
}

struct PluginsRemoveParams: Encodable, Equatable, Sendable {
    let name: String
    let force: Bool
}

struct PluginsActionResponse: Decodable, Equatable, Sendable {
    let info: String?
    let errMsg: String?
    let errCode: Int?

    enum CodingKeys: String, CodingKey {
        case info
        case errMsg = "err_msg"
        case errCode = "err_code"
    }

    init(info: String? = nil, errMsg: String? = nil, errCode: Int? = nil) {
        self.info = info
        self.errMsg = errMsg
        self.errCode = errCode
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        info = c.decodeM3cOptionalString(forKey: .info)
        errMsg = c.decodeM3cOptionalString(forKey: .errMsg)
        errCode = c.decodeM3cOptionalInt(forKey: .errCode)
    }
}

struct PluginsSourceItem: Codable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { "\(name)|\(url)|\(system)" }

    var name: String
    var url: String
    let system: Bool

    enum CodingKeys: String, CodingKey {
        case name
        case url
        case system
    }

    init(name: String, url: String, system: Bool = false) {
        self.name = name
        self.url = url
        self.system = system
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = c.decodeM3cString(forKey: .name)
        url = c.decodeM3cString(forKey: .url)
        system = c.decodeM3cBool(forKey: .system, default: false)
    }
}

struct PluginsConfigResponse: Decodable, Equatable, Sendable {
    let source: [PluginsSourceItem]

    enum CodingKeys: String, CodingKey {
        case source
    }

    init(source: [PluginsSourceItem] = []) {
        self.source = source
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        source = (try? c.decodeIfPresent([PluginsSourceItem].self, forKey: .source)) ?? []
    }
}

struct PluginsEditableSource: Encodable, Equatable, Sendable {
    let name: String
    let url: String
}

struct PluginsSetConfigParams: Encodable, Equatable, Sendable {
    let source: [PluginsEditableSource]

    /// Mirrors `gl-sdk4-ui-plugins.common.js.gz`: excludes `system == true` sources before `plugins.set_config`.
    init(sources: [PluginsSourceItem]) {
        self.source = sources
            .filter { !$0.system }
            .map { PluginsEditableSource(name: $0.name, url: $0.url) }
    }
}

struct PluginsFlashSpaceStatus: Decodable, Equatable, Sendable {
    struct SystemFlashDetail: Decodable, Equatable, Sendable {
        let flashFree: Int64?
        let flashTotal: Int64?

        enum CodingKeys: String, CodingKey {
            case flashFree = "flash_free"
            case flashTotal = "flash_total"
        }

        init(flashFree: Int64? = nil, flashTotal: Int64? = nil) {
            self.flashFree = flashFree
            self.flashTotal = flashTotal
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            flashFree = c.decodeM3cOptionalInt64(forKey: .flashFree)
            flashTotal = c.decodeM3cOptionalInt64(forKey: .flashTotal)
        }
    }

    let system: SystemFlashDetail?

    var freeRatioPercent: Double? {
        guard let free = system?.flashFree, let total = system?.flashTotal, total > 0 else {
            return nil
        }
        return Double(free) / Double(total) * 100.0
    }
}

// MARK: - F3.6D SDK4 Plugins: Shared Localization & Service Action

struct SDK4LocalizedLabel: Decodable, Equatable, Hashable, Sendable {
    let zh: String
    let en: String

    init(zh: String = "", en: String = "") {
        self.zh = zh
        self.en = en
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let array = try? container.decode([String].self) {
            self.zh = array.first ?? ""
            self.en = array.count > 1 ? array[1] : (array.first ?? "")
            return
        }
        if let text = try? container.decode(String.self) {
            self.zh = text
            self.en = text
            return
        }
        self.zh = ""
        self.en = ""
    }

    var displayText: String {
        let trimmedZh = zh.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedZh.isEmpty ? en : trimmedZh
    }
}

struct SDK4ServiceActionParams: Encodable, Equatable, Sendable {
    let action: String
}

// MARK: - F3.6D-1 Momo (`momo.*`)

struct MomoChoiceItem: Decodable, Equatable, Hashable, Sendable, Identifiable {
    var id: String { value }
    let value: String
    let label: String

    enum CodingKeys: String, CodingKey {
        case value
        case label
    }

    init(value: String, label: String? = nil) {
        self.value = value
        self.label = label ?? value
    }

    init(from decoder: Decoder) throws {
        if let str = try? decoder.singleValueContainer().decode(String.self) {
            self.value = str
            self.label = str
            return
        }
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.value = c.decodeM3cString(forKey: .value)
        if let localized = try? c.decodeIfPresent(SDK4LocalizedLabel.self, forKey: .label),
           !localized.displayText.isEmpty {
            self.label = localized.displayText
        } else {
            let fallback = c.decodeM3cString(forKey: .label)
            self.label = fallback.isEmpty ? self.value : fallback
        }
    }
}

struct MomoSchemaField: Decodable, Equatable, Identifiable, Sendable {
    var id: String { key }
    let key: String
    let kind: String
    let label: SDK4LocalizedLabel
    let optional: Bool
    let hint: String?
    let values: [String]?
    let choices: [MomoChoiceItem]?

    enum CodingKeys: String, CodingKey {
        case key, kind, label, optional, hint, values, choices
    }

    init(
        key: String,
        kind: String = "text",
        label: SDK4LocalizedLabel = SDK4LocalizedLabel(),
        optional: Bool = false,
        hint: String? = nil,
        values: [String]? = nil,
        choices: [MomoChoiceItem]? = nil
    ) {
        self.key = key
        self.kind = kind
        self.label = label
        self.optional = optional
        self.hint = hint
        self.values = values
        self.choices = choices
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        key = c.decodeM3cString(forKey: .key)
        kind = c.decodeM3cString(forKey: .kind, default: "text")
        label = (try? c.decodeIfPresent(SDK4LocalizedLabel.self, forKey: .label)) ?? SDK4LocalizedLabel(zh: key, en: key)
        optional = c.decodeM3cBool(forKey: .optional, default: false)
        hint = c.decodeM3cOptionalString(forKey: .hint)
        values = try? c.decodeIfPresent([String].self, forKey: .values)
        choices = try? c.decodeIfPresent([MomoChoiceItem].self, forKey: .choices)
    }
}

struct MomoSchemaGroup: Decodable, Equatable, Identifiable, Sendable {
    var id: String { key }
    let key: String
    let label: SDK4LocalizedLabel
    let fields: [MomoSchemaField]

    enum CodingKeys: String, CodingKey {
        case key, label, fields
    }

    init(key: String, label: SDK4LocalizedLabel = SDK4LocalizedLabel(), fields: [MomoSchemaField] = []) {
        self.key = key
        self.label = label
        self.fields = fields
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        key = c.decodeM3cString(forKey: .key)
        label = (try? c.decodeIfPresent(SDK4LocalizedLabel.self, forKey: .label)) ?? SDK4LocalizedLabel(zh: key, en: key)
        fields = (try? c.decodeIfPresent([MomoSchemaField].self, forKey: .fields)) ?? []
    }
}

struct MomoSchemaSection: Decodable, Equatable, Identifiable, Sendable {
    var id: String { "\(tab).\(key)" }
    let tab: String
    let key: String
    let label: SDK4LocalizedLabel
    let groups: [MomoSchemaGroup]

    enum CodingKeys: String, CodingKey {
        case tab, key, label, groups
    }

    init(tab: String, key: String, label: SDK4LocalizedLabel = SDK4LocalizedLabel(), groups: [MomoSchemaGroup] = []) {
        self.tab = tab
        self.key = key
        self.label = label
        self.groups = groups
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        tab = c.decodeM3cString(forKey: .tab)
        key = c.decodeM3cString(forKey: .key)
        label = (try? c.decodeIfPresent(SDK4LocalizedLabel.self, forKey: .label)) ?? SDK4LocalizedLabel(zh: key, en: key)
        groups = (try? c.decodeIfPresent([MomoSchemaGroup].self, forKey: .groups)) ?? []
    }
}

struct MomoRuleSchema: Decodable, Equatable, Sendable {
    let label: SDK4LocalizedLabel
    let fields: [MomoSchemaField]

    enum CodingKeys: String, CodingKey {
        case label, fields
    }

    init(label: SDK4LocalizedLabel = SDK4LocalizedLabel(), fields: [MomoSchemaField] = []) {
        self.label = label
        self.fields = fields
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        label = (try? c.decodeIfPresent(SDK4LocalizedLabel.self, forKey: .label)) ?? SDK4LocalizedLabel()
        fields = (try? c.decodeIfPresent([MomoSchemaField].self, forKey: .fields)) ?? []
    }
}

struct MomoSchema: Decodable, Equatable, Sendable {
    let sections: [MomoSchemaSection]
    let rules: [String: MomoRuleSchema]
    let subscription: MomoRuleSchema?

    enum CodingKeys: String, CodingKey {
        case sections, rules, subscription
    }

    init(
        sections: [MomoSchemaSection] = [],
        rules: [String: MomoRuleSchema] = [:],
        subscription: MomoRuleSchema? = nil
    ) {
        self.sections = sections
        self.rules = rules
        self.subscription = subscription
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        sections = (try? c.decodeIfPresent([MomoSchemaSection].self, forKey: .sections)) ?? []
        rules = (try? c.decodeIfPresent([String: MomoRuleSchema].self, forKey: .rules)) ?? [:]
        subscription = try? c.decodeIfPresent(MomoRuleSchema.self, forKey: .subscription)
    }
}

struct MomoProfileOption: Decodable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { value }
    let value: String
    let label: String

    var isLocalFile: Bool { value.hasPrefix("file:") }
    var isSubscription: Bool { value.hasPrefix("subscription:") }
}

struct MomoSubscriptionItem: Codable, Equatable, Hashable, Identifiable, Sendable {
    var id: String
    var name: String
    var url: String
    var infoURL: String?
    var userAgent: String?
    var prefer: String?
    var used: String?
    var total: String?
    var expire: String?
    var update: String?

    enum CodingKeys: String, CodingKey {
        case id, name, url
        case infoURL = "info_url"
        case userAgent = "user_agent"
        case prefer, used, total, expire, update
    }

    init(
        id: String = "",
        name: String = "",
        url: String = "",
        infoURL: String? = nil,
        userAgent: String? = "sing-box",
        prefer: String? = "remote",
        used: String? = nil,
        total: String? = nil,
        expire: String? = nil,
        update: String? = nil
    ) {
        self.id = id
        self.name = name
        self.url = url
        self.infoURL = infoURL
        self.userAgent = userAgent
        self.prefer = prefer
        self.used = used
        self.total = total
        self.expire = expire
        self.update = update
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.decodeM3cString(forKey: .id)
        name = c.decodeM3cString(forKey: .name)
        url = c.decodeM3cString(forKey: .url)
        infoURL = c.decodeM3cOptionalString(forKey: .infoURL)
        userAgent = c.decodeM3cOptionalString(forKey: .userAgent)
        prefer = c.decodeM3cOptionalString(forKey: .prefer)
        used = c.decodeM3cOptionalString(forKey: .used)
        total = c.decodeM3cOptionalString(forKey: .total)
        expire = c.decodeM3cOptionalString(forKey: .expire)
        update = c.decodeM3cOptionalString(forKey: .update)
    }
}

struct MomoVersionInfo: Decodable, Equatable, Sendable {
    let core: String?
    let app: String?
    let ui: String?
}

struct MomoConfigResponse: Decodable, Equatable, Sendable {
    let schema: MomoSchema
    let settings: [String: [String: M3cJSONValue]]
    let rules: [String: [[String: M3cJSONValue]]]
    let profiles: [MomoProfileOption]
    let subscriptions: [MomoSubscriptionItem]
    let version: MomoVersionInfo?

    enum CodingKeys: String, CodingKey {
        case schema, settings, rules, profiles, subscriptions, version
    }

    init(
        schema: MomoSchema = MomoSchema(),
        settings: [String: [String: M3cJSONValue]] = [:],
        rules: [String: [[String: M3cJSONValue]]] = [:],
        profiles: [MomoProfileOption] = [],
        subscriptions: [MomoSubscriptionItem] = [],
        version: MomoVersionInfo? = nil
    ) {
        self.schema = schema
        self.settings = settings
        self.rules = rules
        self.profiles = profiles
        self.subscriptions = subscriptions
        self.version = version
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        schema = (try? c.decodeIfPresent(MomoSchema.self, forKey: .schema)) ?? MomoSchema()
        // Note: router may return `[]` for an empty section object; tolerate cleanly.
        if let rawSettings = try? c.decodeIfPresent([String: M3cJSONValue].self, forKey: .settings) {
            var parsed: [String: [String: M3cJSONValue]] = [:]
            for (k, val) in rawSettings {
                if case .object(let dict) = val {
                    parsed[k] = dict
                } else {
                    parsed[k] = [:]
                }
            }
            settings = parsed
        } else {
            settings = [:]
        }
        rules = (try? c.decodeIfPresent([String: [[String: M3cJSONValue]]].self, forKey: .rules)) ?? [:]
        profiles = (try? c.decodeIfPresent([MomoProfileOption].self, forKey: .profiles)) ?? []
        subscriptions = (try? c.decodeIfPresent([MomoSubscriptionItem].self, forKey: .subscriptions)) ?? []
        version = try? c.decodeIfPresent(MomoVersionInfo.self, forKey: .version)
    }
}

struct MomoStatusResponse: Decodable, Equatable, Sendable {
    let enabled: Bool
    let running: Bool
    let clashAPI: Bool
    let uiVersion: String?

    enum CodingKeys: String, CodingKey {
        case enabled, running
        case clashAPI = "clash_api"
        case uiVersion = "ui_version"
    }

    init(enabled: Bool = false, running: Bool = false, clashAPI: Bool = false, uiVersion: String? = nil) {
        self.enabled = enabled
        self.running = running
        self.clashAPI = clashAPI
        self.uiVersion = uiVersion
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enabled = c.decodeM3cBool(forKey: .enabled, default: false)
        running = c.decodeM3cBool(forKey: .running, default: false)
        clashAPI = c.decodeM3cBool(forKey: .clashAPI, default: false)
        uiVersion = c.decodeM3cOptionalString(forKey: .uiVersion)
    }
}

struct MomoHintsResponse: Decodable, Equatable, Sendable {
    let hints: [String: [MomoChoiceItem]]

    init(hints: [String: [MomoChoiceItem]] = [:]) {
        self.hints = hints
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = (try? container.decode([String: M3cJSONValue].self)) ?? [:]
        var mapped: [String: [MomoChoiceItem]] = [:]
        for (key, value) in raw {
            guard case .array(let items) = value else { continue }
            mapped[key] = items.compactMap { item in
                switch item {
                case .string(let s):
                    return MomoChoiceItem(value: s, label: s)
                case .object(let dict):
                    let v = dict["value"]?.stringValue ?? ""
                    let l = dict["label"]?.stringValue ?? v
                    return v.isEmpty ? nil : MomoChoiceItem(value: v, label: l)
                default:
                    return nil
                }
            }
        }
        self.hints = mapped
    }
}

struct MomoDashboardResponse: Decodable, Equatable, Sendable {
    let host: String?
    let port: Int
    let secret: String?

    enum CodingKeys: String, CodingKey {
        case host, port, secret
    }

    init(host: String? = nil, port: Int = 9095, secret: String? = nil) {
        self.host = host
        self.port = port
        self.secret = secret
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        host = c.decodeM3cOptionalString(forKey: .host)
        port = c.decodeM3cInt(forKey: .port, default: 9095)
        secret = c.decodeM3cOptionalString(forKey: .secret)
    }

    func buildDashboardURL(routerHost: String) -> URL? {
        guard let rawHost = RouterCredentials(host: routerHost).baseURL?.host?
            .trimmingCharacters(in: .whitespacesAndNewlines),
              !rawHost.isEmpty,
              port > 0
        else {
            return nil
        }
        let cleanHost = (rawHost.hasPrefix("[") && rawHost.hasSuffix("]"))
            ? String(rawHost.dropFirst().dropLast())
            : rawHost
        guard !cleanHost.isEmpty, !cleanHost.utf8.contains(0) else {
            return nil
        }

        let bracketedHost: String
        if cleanHost.contains(":") {
            let ipPart: String
            if let percentIndex = cleanHost.firstIndex(of: "%") {
                ipPart = String(cleanHost[..<percentIndex])
                let rawZone = String(cleanHost[cleanHost.index(after: percentIndex)...])
                let zoneID = rawZone.hasPrefix("25") ? String(rawZone.dropFirst(2)) : rawZone
                guard !zoneID.isEmpty,
                      zoneID.allSatisfy({ ch in
                          ch.isASCII && (ch.isLetter || ch.isNumber || ch == "-" || ch == "_" || ch == ".")
                      })
                else {
                    return nil
                }
            } else {
                ipPart = cleanHost
            }

            var addr6 = in6_addr()
            guard !ipPart.isEmpty, inet_pton(AF_INET6, ipPart, &addr6) == 1 else {
                return nil
            }
            bracketedHost = "[\(cleanHost)]"
        } else {
            bracketedHost = cleanHost
        }

        var components = URLComponents()
        components.scheme = "http"
        components.host = bracketedHost
        components.port = port
        components.path = "/ui/"
        components.queryItems = [
            URLQueryItem(name: "host", value: bracketedHost),
            URLQueryItem(name: "hostname", value: bracketedHost),
            URLQueryItem(name: "port", value: String(port)),
            URLQueryItem(name: "secret", value: secret ?? "")
        ]
        return components.url
    }
}

struct MomoProxyNode: Decodable, Equatable, Sendable {
    let type: String?
    let name: String?
    let all: [String]
    let now: String?
    let delay: Int?

    enum CodingKeys: String, CodingKey {
        case type, name, all, now, delay
    }

    init(type: String? = nil, name: String? = nil, all: [String] = [], now: String? = nil, delay: Int? = nil) {
        self.type = type
        self.name = name
        self.all = all
        self.now = now
        self.delay = delay
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        type = c.decodeM3cOptionalString(forKey: .type)
        name = c.decodeM3cOptionalString(forKey: .name)
        all = (try? c.decodeIfPresent([String].self, forKey: .all)) ?? []
        now = c.decodeM3cOptionalString(forKey: .now)
        delay = c.decodeM3cOptionalInt(forKey: .delay)
    }
}

struct MomoProxiesResponse: Decodable, Equatable, Sendable {
    let enabled: Bool
    let groups: [String]
    let proxies: [String: MomoProxyNode]
    let mode: String
    let modes: [String]

    enum CodingKeys: String, CodingKey {
        case enabled, groups, proxies, mode, modes
    }

    init(
        enabled: Bool = false,
        groups: [String] = [],
        proxies: [String: MomoProxyNode] = [:],
        mode: String = "",
        modes: [String] = []
    ) {
        self.enabled = enabled
        self.groups = groups
        self.proxies = proxies
        self.mode = mode
        self.modes = modes
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enabled = c.decodeM3cBool(forKey: .enabled, default: false)
        groups = (try? c.decodeIfPresent([String].self, forKey: .groups)) ?? []
        proxies = (try? c.decodeIfPresent([String: MomoProxyNode].self, forKey: .proxies)) ?? [:]
        mode = c.decodeM3cString(forKey: .mode)
        modes = (try? c.decodeIfPresent([String].self, forKey: .modes)) ?? []
    }
}

struct MomoSetConfigParams: Encodable, Equatable, Sendable {
    let settings: [String: [String: M3cJSONValue]]
    let apply: Bool
    let rules: [String: [[String: M3cJSONValue]]]?
}

struct MomoSelectProxyParams: Encodable, Equatable, Sendable {
    let group: String
    let name: String
}

struct MomoSetClashModeParams: Encodable, Equatable, Sendable {
    let mode: String
}

struct MomoTestProxyParams: Encodable, Equatable, Sendable {
    let name: String
}

struct MomoTestProxyResponse: Decodable, Equatable, Sendable {
    let delay: Int

    enum CodingKeys: String, CodingKey {
        case delay
    }

    init(delay: Int = 0) {
        self.delay = delay
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        delay = c.decodeM3cInt(forKey: .delay, default: 0)
    }
}

struct MomoSaveSubscriptionParams: Encodable, Equatable, Sendable {
    let id: String
    let name: String
    let url: String
    let infoURL: String
    let userAgent: String
    let prefer: String

    enum CodingKeys: String, CodingKey {
        case id, name, url
        case infoURL = "info_url"
        case userAgent = "user_agent"
        case prefer
    }
}

struct MomoSubscriptionIDParams: Encodable, Equatable, Sendable {
    let id: String
}

struct MomoReorderSubscriptionsParams: Encodable, Equatable, Sendable {
    let ids: [String]
}

struct MomoGetProfileParams: Encodable, Equatable, Sendable {
    let source: String
}

struct MomoSaveProfileParams: Encodable, Equatable, Sendable {
    let source: String
    let text: String
    let preferLocal: Bool

    enum CodingKeys: String, CodingKey {
        case source, text
        case preferLocal = "prefer_local"
    }
}

struct MomoRenameProfileParams: Encodable, Equatable, Sendable {
    let name: String
    let newName: String

    enum CodingKeys: String, CodingKey {
        case name
        case newName = "new_name"
    }
}

struct MomoRenameProfileResponse: Decodable, Equatable, Sendable {
    let source: String
}

struct MomoDeleteProfileParams: Encodable, Equatable, Sendable {
    let name: String
}

struct MomoPrepareDownloadParams: Encodable, Equatable, Sendable {
    let name: String
    let text: String
}

struct MomoPrepareDownloadResponse: Decodable, Equatable, Sendable {
    let path: String
}

struct MomoLogKindParams: Encodable, Equatable, Sendable {
    let kind: String
}

struct MomoTextResponse: Decodable, Equatable, Sendable {
    let text: String

    enum CodingKeys: String, CodingKey {
        case text
    }

    init(text: String = "") {
        self.text = text
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        text = c.decodeM3cString(forKey: .text)
    }
}

// MARK: - F3.6D-2 Avahi Daemon (`avahi-daemon.*`)

struct AvahiSchemaField: Decodable, Equatable, Identifiable, Sendable {
    var id: String { key }
    let key: String
    let kind: String
    let label: SDK4LocalizedLabel
    let defaultValue: String?
    let values: [String]?

    enum CodingKeys: String, CodingKey {
        case key, kind, label
        case defaultValue = "default"
        case values
    }

    init(
        key: String,
        kind: String = "text",
        label: SDK4LocalizedLabel = SDK4LocalizedLabel(),
        defaultValue: String? = nil,
        values: [String]? = nil
    ) {
        self.key = key
        self.kind = kind
        self.label = label
        self.defaultValue = defaultValue
        self.values = values
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        key = c.decodeM3cString(forKey: .key)
        kind = c.decodeM3cString(forKey: .kind, default: "text")
        label = (try? c.decodeIfPresent(SDK4LocalizedLabel.self, forKey: .label)) ?? SDK4LocalizedLabel(zh: key, en: key)
        defaultValue = c.decodeM3cOptionalString(forKey: .defaultValue)
        values = try? c.decodeIfPresent([String].self, forKey: .values)
    }
}

struct AvahiSchemaSection: Decodable, Equatable, Identifiable, Sendable {
    var id: String { "\(tab).\(key)" }
    let tab: String
    let key: String
    let label: SDK4LocalizedLabel
    let fields: [AvahiSchemaField]

    enum CodingKeys: String, CodingKey {
        case tab, key, label, fields
    }

    init(tab: String, key: String, label: SDK4LocalizedLabel = SDK4LocalizedLabel(), fields: [AvahiSchemaField] = []) {
        self.tab = tab
        self.key = key
        self.label = label
        self.fields = fields
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        tab = c.decodeM3cString(forKey: .tab)
        key = c.decodeM3cString(forKey: .key)
        label = (try? c.decodeIfPresent(SDK4LocalizedLabel.self, forKey: .label)) ?? SDK4LocalizedLabel(zh: key, en: key)
        fields = (try? c.decodeIfPresent([AvahiSchemaField].self, forKey: .fields)) ?? []
    }
}

struct AvahiUmdnsStatus: Decodable, Equatable, Sendable {
    let installed: Bool
    let running: Bool
    let enabled: Bool

    enum CodingKeys: String, CodingKey {
        case installed, running, enabled
    }

    init(installed: Bool = false, running: Bool = false, enabled: Bool = false) {
        self.installed = installed
        self.running = running
        self.enabled = enabled
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        installed = c.decodeM3cBool(forKey: .installed, default: false)
        running = c.decodeM3cBool(forKey: .running, default: false)
        enabled = c.decodeM3cBool(forKey: .enabled, default: false)
    }
}

struct AvahiStatusResponse: Decodable, Equatable, Sendable {
    let installed: Bool
    let running: Bool
    let enabled: Bool
    let version: String?
    let uiVersion: String?
    let umdns: AvahiUmdnsStatus?

    enum CodingKeys: String, CodingKey {
        case installed, running, enabled, version
        case uiVersion = "ui_version"
        case umdns
    }

    init(
        installed: Bool = false,
        running: Bool = false,
        enabled: Bool = false,
        version: String? = nil,
        uiVersion: String? = nil,
        umdns: AvahiUmdnsStatus? = nil
    ) {
        self.installed = installed
        self.running = running
        self.enabled = enabled
        self.version = version
        self.uiVersion = uiVersion
        self.umdns = umdns
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        installed = c.decodeM3cBool(forKey: .installed, default: false)
        running = c.decodeM3cBool(forKey: .running, default: false)
        enabled = c.decodeM3cBool(forKey: .enabled, default: false)
        version = c.decodeM3cOptionalString(forKey: .version)
        uiVersion = c.decodeM3cOptionalString(forKey: .uiVersion)
        umdns = try? c.decodeIfPresent(AvahiUmdnsStatus.self, forKey: .umdns)
    }
}

struct AvahiConfigResponse: Decodable, Equatable, Sendable {
    let schema: [AvahiSchemaSection]
    let settings: [String: [String: String]]
    let revision: String
    let interfaces: [String]

    enum CodingKeys: String, CodingKey {
        case schema, settings, revision, interfaces
    }

    init(
        schema: [AvahiSchemaSection] = [],
        settings: [String: [String: String]] = [:],
        revision: String = "",
        interfaces: [String] = []
    ) {
        self.schema = schema
        self.settings = settings
        self.revision = revision
        self.interfaces = interfaces
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        schema = (try? c.decodeIfPresent([AvahiSchemaSection].self, forKey: .schema)) ?? []
        if let rawSettings = try? c.decodeIfPresent([String: [String: M3cJSONValue]].self, forKey: .settings) {
            var mapped: [String: [String: String]] = [:]
            for (section, dict) in rawSettings {
                mapped[section] = dict.mapValues(\.stringValue)
            }
            settings = mapped
        } else {
            settings = [:]
        }
        revision = c.decodeM3cString(forKey: .revision)
        interfaces = (try? c.decodeIfPresent([String].self, forKey: .interfaces)) ?? []
    }
}

struct AvahiSetConfigParams: Encodable, Equatable, Sendable {
    let settings: [String: [String: String]]
    let revision: String
    let apply: Bool
}

struct AvahiSetConfigResponse: Decodable, Equatable, Sendable {
    let revision: String?
    let stopped: Bool?
    let warning: String?
}

struct AvahiUmdnsActionResponse: Decodable, Equatable, Sendable {
    let missing: Bool?
}

// MARK: - F3.6D-3 UDP Discovery Relay (`udp-discovery-relay.*`)

struct UDPRelayRule: Codable, Equatable, Hashable, Identifiable, Sendable {
    var id: String
    var name: String
    var enabled: Bool
    var `protocol`: String
    var direction: String
    var port: Int
    var multicast: String
    var network: [String]
    var input: [String]
    var output: [String]
    var logLevel: String

    enum CodingKeys: String, CodingKey {
        case id, name, enabled
        case `protocol` = "protocol"
        case direction, port, multicast, network, input, output
        case logLevel = "log_level"
    }

    init(
        id: String = "r\(Int(Date().timeIntervalSince1970))",
        name: String = "LocalSend",
        enabled: Bool = true,
        protocol: String = "udp",
        direction: String = "bidirectional",
        port: Int = 53317,
        multicast: String = "224.0.0.167",
        network: [String] = [],
        input: [String] = [],
        output: [String] = [],
        logLevel: String = "info"
    ) {
        self.id = id
        self.name = name
        self.enabled = enabled
        self.protocol = `protocol`
        self.direction = direction
        self.port = port
        self.multicast = multicast
        self.network = network
        self.input = input
        self.output = output
        self.logLevel = logLevel
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.decodeM3cString(forKey: .id, default: UUID().uuidString)
        name = c.decodeM3cString(forKey: .name)
        enabled = c.decodeM3cBool(forKey: .enabled, default: true)
        `protocol` = c.decodeM3cString(forKey: .protocol, default: "udp")
        direction = c.decodeM3cString(forKey: .direction, default: "bidirectional")
        port = c.decodeM3cInt(forKey: .port, default: 53317)
        multicast = c.decodeM3cString(forKey: .multicast, default: "224.0.0.167")
        network = (try? c.decodeIfPresent([String].self, forKey: .network)) ?? []
        input = (try? c.decodeIfPresent([String].self, forKey: .input)) ?? []
        output = (try? c.decodeIfPresent([String].self, forKey: .output)) ?? []
        logLevel = c.decodeM3cString(forKey: .logLevel, default: "info")
    }
}

struct UDPRelaySettings: Codable, Equatable, Sendable {
    var enabled: Bool
    var logLevel: String
    var loopProtection: Bool
    var maxPacketSize: Int
    var rules: [UDPRelayRule]

    enum CodingKeys: String, CodingKey {
        case enabled
        case logLevel = "log_level"
        case loopProtection = "loop_protection"
        case maxPacketSize = "max_packet_size"
        case rules
    }

    init(
        enabled: Bool = false,
        logLevel: String = "info",
        loopProtection: Bool = true,
        maxPacketSize: Int = 1400,
        rules: [UDPRelayRule] = []
    ) {
        self.enabled = enabled
        self.logLevel = logLevel
        self.loopProtection = loopProtection
        self.maxPacketSize = maxPacketSize
        self.rules = rules
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enabled = c.decodeM3cBool(forKey: .enabled, default: false)
        logLevel = c.decodeM3cString(forKey: .logLevel, default: "info")
        loopProtection = c.decodeM3cBool(forKey: .loopProtection, default: true)
        maxPacketSize = c.decodeM3cInt(forKey: .maxPacketSize, default: 1400)
        rules = (try? c.decodeIfPresent([UDPRelayRule].self, forKey: .rules)) ?? []
    }
}

struct UDPRelayConfigResponse: Decodable, Equatable, Sendable {
    let interfaces: [String]
    let revision: String
    let settings: UDPRelaySettings

    enum CodingKeys: String, CodingKey {
        case interfaces, revision, settings
    }

    init(
        interfaces: [String] = [],
        revision: String = "",
        settings: UDPRelaySettings = UDPRelaySettings()
    ) {
        self.interfaces = interfaces
        self.revision = revision
        self.settings = settings
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        interfaces = (try? c.decodeIfPresent([String].self, forKey: .interfaces)) ?? []
        revision = c.decodeM3cString(forKey: .revision)
        settings = (try? c.decodeIfPresent(UDPRelaySettings.self, forKey: .settings)) ?? UDPRelaySettings()
    }
}

struct UDPRelayMetrics: Decodable, Equatable, Sendable {
    let pid: Int?
    let uptimeSeconds: Int?
    let rssBytes: Int64?
    let activeRules: Int?
    let received: Int64?
    let forwarded: Int64?
    let dropped: Int64?
    let loopFiltered: Int64?
    let interfaces: [String]
    let recentErrors: [String]
    let version: String?

    enum CodingKeys: String, CodingKey {
        case pid
        case uptimeSeconds = "uptime_seconds"
        case rssBytes = "rss_bytes"
        case activeRules = "active_rules"
        case received, forwarded, dropped
        case loopFiltered = "loop_filtered"
        case interfaces
        case recentErrors = "recent_errors"
        case version
    }

    init(
        pid: Int? = nil,
        uptimeSeconds: Int? = nil,
        rssBytes: Int64? = nil,
        activeRules: Int? = nil,
        received: Int64? = nil,
        forwarded: Int64? = nil,
        dropped: Int64? = nil,
        loopFiltered: Int64? = nil,
        interfaces: [String] = [],
        recentErrors: [String] = [],
        version: String? = nil
    ) {
        self.pid = pid
        self.uptimeSeconds = uptimeSeconds
        self.rssBytes = rssBytes
        self.activeRules = activeRules
        self.received = received
        self.forwarded = forwarded
        self.dropped = dropped
        self.loopFiltered = loopFiltered
        self.interfaces = interfaces
        self.recentErrors = recentErrors
        self.version = version
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        pid = c.decodeM3cOptionalInt(forKey: .pid)
        uptimeSeconds = c.decodeM3cOptionalInt(forKey: .uptimeSeconds)
        rssBytes = c.decodeM3cOptionalInt64(forKey: .rssBytes)
        activeRules = c.decodeM3cOptionalInt(forKey: .activeRules)
        received = c.decodeM3cOptionalInt64(forKey: .received)
        forwarded = c.decodeM3cOptionalInt64(forKey: .forwarded)
        dropped = c.decodeM3cOptionalInt64(forKey: .dropped)
        loopFiltered = c.decodeM3cOptionalInt64(forKey: .loopFiltered)
        interfaces = (try? c.decodeIfPresent([String].self, forKey: .interfaces)) ?? []
        recentErrors = (try? c.decodeIfPresent([String].self, forKey: .recentErrors)) ?? []
        version = c.decodeM3cOptionalString(forKey: .version)
    }

    var formattedUptime: String {
        guard let uptimeSeconds else { return "—" }
        let d = uptimeSeconds / 86_400
        let h = (uptimeSeconds % 86_400) / 3_600
        let m = (uptimeSeconds % 3_600) / 60
        let s = uptimeSeconds % 60
        if d > 0 { return "\(d)d \(h)h" }
        if h > 0 { return "\(h)h \(m)m" }
        if m > 0 { return "\(m)m \(s)s" }
        return "\(s)s"
    }

    var formattedRSS: String {
        guard let rssBytes else { return "—" }
        if rssBytes < 1024 { return "\(rssBytes) B" }
        if rssBytes < 1_048_576 { return String(format: "%.1f KiB", Double(rssBytes) / 1024.0) }
        return String(format: "%.1f MiB", Double(rssBytes) / 1_048_576.0)
    }
}

struct UDPRelayStatusResponse: Decodable, Equatable, Sendable {
    let enabled: Bool
    let running: Bool
    let version: String?
    let metricsAvailable: Bool
    let metrics: UDPRelayMetrics?

    enum CodingKeys: String, CodingKey {
        case enabled, running, version
        case metricsAvailable = "metrics_available"
        case metrics
    }

    init(
        enabled: Bool = false,
        running: Bool = false,
        version: String? = nil,
        metricsAvailable: Bool = false,
        metrics: UDPRelayMetrics? = nil
    ) {
        self.enabled = enabled
        self.running = running
        self.version = version
        self.metricsAvailable = metricsAvailable
        self.metrics = metrics
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enabled = c.decodeM3cBool(forKey: .enabled, default: false)
        running = c.decodeM3cBool(forKey: .running, default: false)
        version = c.decodeM3cOptionalString(forKey: .version)
        metricsAvailable = c.decodeM3cBool(forKey: .metricsAvailable, default: false)
        metrics = try? c.decodeIfPresent(UDPRelayMetrics.self, forKey: .metrics)
    }
}

struct UDPRelaySetConfigParams: Encodable, Equatable, Sendable {
    let settings: UDPRelaySettings
    let revision: String
    let apply: Bool
}

struct UDPRelaySetConfigResponse: Decodable, Equatable, Sendable {
    let revision: String?
    let applied: Bool?
    let warning: String?
}

struct UDPRelayResetParams: Encodable, Equatable, Sendable {
    let revision: String
}

// MARK: - M3c Validation & Error Mapping

enum AppsM3cValidation {
    static let pluginSourceNameRegex = #"^[!@#$%&*()+=,._\-\/\\\[\]^|<>?{}:;"'`~a-zA-Z0-9]+$"#
    static let protectedUDPPorts: Set<Int> = [53, 67, 68, 1900, 5353]

    static func validatePluginSource(name: String, url: String, existing: [PluginsSourceItem]) -> String? {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedURL = url.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmedName.isEmpty, trimmedName.count <= 100 else {
            return "软件源名称长度必须在 1 到 100 个字符之间。"
        }
        guard trimmedName.range(of: pluginSourceNameRegex, options: .regularExpression) != nil else {
            return "软件源名称包含不支持的字符（不能含空格或中文）。"
        }
        if existing.contains(where: { $0.name == trimmedName }) {
            return "软件源名称 \"\(trimmedName)\" 已存在。"
        }
        guard !trimmedURL.isEmpty, trimmedURL.count <= 1024,
              trimmedURL.range(of: #"^[a-zA-Z]+://[^\s]+$"#, options: .regularExpression) != nil
        else {
            return "请输入有效的软件源 URL（例如 https://...，不超过 1024 字符）。"
        }
        return nil
    }

    static func validateUDPRelayRule(
        _ rule: UDPRelayRule,
        existingRules: [UDPRelayRule],
        editingIndex: Int?
    ) -> String? {
        let trimmedName = rule.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedName.isEmpty || trimmedName.count > 80 {
            return "规则名称长度必须在 1 到 80 个字符之间。"
        }
        if rule.port < 1 || rule.port > 65535 {
            return "UDP 端口必须在 1 到 65535 之间。"
        }
        if protectedUDPPorts.contains(rule.port) {
            return "端口 \(rule.port) 为 DNS/DHCP/SSDP/mDNS 保留端口，不能用于中继。"
        }
        let octets = rule.multicast.split(separator: ".", omittingEmptySubsequences: false)
        let validIPv4 = octets.count == 4 && octets.allSatisfy { part in
            !part.isEmpty && part.allSatisfy(\.isNumber) && (Int(part).map { (0...255).contains($0) } ?? false)
        }
        guard validIPv4, let firstOctet = Int(octets[0]),
              ((224...239).contains(firstOctet) || rule.multicast == "255.255.255.255"),
              rule.multicast != "224.0.0.251"
        else {
            return "请输入有效的 IPv4 组播地址 (224.0.0.0–239.255.255.255) 或广播地址 255.255.255.255（不支持 mDNS 224.0.0.251）。"
        }
        if rule.direction == "bidirectional" {
            if rule.network.count < 2 || rule.network.count > 16 {
                return "双向规则请选择 2 到 16 个不同的逻辑网络。"
            }
        } else {
            if rule.input.isEmpty {
                return "单向规则请至少选择一个输入网络。"
            }
            if rule.output.isEmpty || rule.output.contains(where: { rule.input.contains($0) }) {
                return "请选择输出网络，且不能与输入网络重复。"
            }
        }
        if rule.enabled {
            let conflict = existingRules.enumerated().contains { idx, other in
                idx != editingIndex && other.enabled && other.port == rule.port && other.multicast == rule.multicast
            }
            if conflict {
                return "已有启用的规则使用相同的地址 \(rule.multicast) 和端口 \(rule.port)。"
            }
        }
        return nil
    }

    static func validateMomoProfileFilename(_ name: String) -> String? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "请输入配置文件名。" }
        guard !trimmed.hasPrefix("."), !trimmed.contains("..") else {
            return "文件名不能以 '.' 开头或包含 '..'。"
        }
        let invalidChars = CharacterSet(charactersIn: "\\/:\u{007f}").union(.controlCharacters)
        if trimmed.rangeOfCharacter(from: invalidChars) != nil {
            return "文件名不能包含斜杠、冒号或控制字符。"
        }
        return nil
    }

    static func sanitizeDownloadFilename(_ filename: String, fallback: String = "momo_export.yaml") -> String {
        let normalized = filename
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\\", with: "/")
        guard let rawLast = normalized.split(separator: "/", omittingEmptySubsequences: false).last.map(String.init) else {
            return fallback
        }
        var sanitized = rawLast
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "..", with: "")
        sanitized = String(sanitized.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) && $0 != ":" })
        while sanitized.hasPrefix(".") {
            sanitized.removeFirst()
        }
        return sanitized.isEmpty ? fallback : sanitized
    }
}

enum AppsM3cErrorMapper {
    static func isCancellationError(_ error: Error) -> Bool {
        if error is CancellationError { return true }
        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled {
            return true
        }
        if case let RPCError.networkError(msg) = error, msg.lowercased().contains("cancelled") {
            return true
        }
        return false
    }

    static func errorCode(from error: Error) -> Int? {
        switch error {
        case let RPCError.apiError(code, _): return code
        case let RPCError.rpcError(code, _): return code
        default: return nil
        }
    }

    static func mapPluginError(_ error: Error, defaultPrefix: String) -> String {
        if let code = errorCode(from: error) {
            switch code {
            case -2:
                return "无互联网连接，无法更新软件仓库 (-2)。"
            case 20002501:
                return "设备可用存储/内存空间不足，无法安装软件包 (20002501)。"
            default:
                break
            }
        }
        return "\(defaultPrefix)：\(error.localizedDescription)"
    }
}
