import Foundation

// MARK: - Reload Trigger & Shared Tolerant Primitives

struct AppsReloadTrigger: Equatable, Sendable {
    let connectionState: ConnectionState
    let systemInfo: SystemInfoResponse?
}

struct AppsFlexibleInt: Codable, Equatable, Hashable, Sendable, ExpressibleByIntegerLiteral {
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
        if let decimalVal = try? container.decode(Decimal.self) {
            if let safe = Self.safeInt(from: decimalVal) {
                self.value = safe
                return
            }
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Numeric value out of range or non-integer for AppsFlexibleInt"
            )
        }
        if let strVal = try? container.decode(String.self) {
            let trimmed = strVal.trimmingCharacters(in: .whitespacesAndNewlines)
            if let intVal = Int(trimmed) {
                self.value = intVal
                return
            }
            if let doubleVal = Double(trimmed),
               doubleVal.isFinite,
               !trimmed.lowercased().contains("x"),
               let decimalVal = Decimal(string: trimmed, locale: Locale(identifier: "en_US_POSIX")),
               let safe = Self.safeInt(from: decimalVal) {
                self.value = safe
                return
            }
        }
        throw DecodingError.dataCorruptedError(
            in: container,
            debugDescription: "Expected Int, Double, or numeric String for AppsFlexibleInt"
        )
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(value)
    }

    fileprivate static func safeInt(from decimal: Decimal) -> Int? {
        guard !decimal.isNaN else { return nil }
        var rounded = Decimal()
        var original = decimal
        NSDecimalRound(&rounded, &original, 0, .plain)
        guard rounded == decimal else { return nil }
        guard decimal >= Decimal(Int.min), decimal <= Decimal(Int.max) else {
            return nil
        }
        return Int(exactly: NSDecimalNumber(decimal: decimal).int64Value)
    }
}

enum AppsFlexibleID: Codable, Equatable, Hashable, Sendable {
    case int(Int)
    case string(String)

    var intValue: Int? {
        switch self {
        case .int(let value):
            return value
        case .string(let value):
            return Int(value.trimmingCharacters(in: .whitespacesAndNewlines))
        }
    }

    var stringValue: String {
        switch self {
        case .int(let value):
            return String(value)
        case .string(let value):
            return value
        }
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let intVal = try? container.decode(Int.self) {
            self = .int(intVal)
            return
        }
        if let decimalVal = try? container.decode(Decimal.self) {
            if let exact = AppsFlexibleInt.safeInt(from: decimalVal) {
                self = .int(exact)
                return
            }
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Numeric value out of range or non-integer for AppsFlexibleID"
            )
        }
        if let strVal = try? container.decode(String.self) {
            self = .string(strVal)
            return
        }
        throw DecodingError.dataCorruptedError(
            in: container,
            debugDescription: "Expected Int or String for AppsFlexibleID"
        )
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .int(let value):
            try container.encode(value)
        case .string(let value):
            try container.encode(value)
        }
    }
}

private extension KeyedDecodingContainer {
    func decodeAppsFlexibleBool(forKey key: Key, default defaultValue: Bool = false) -> Bool {
        (try? decodeIfPresent(FlexibleBool.self, forKey: key))?.value ?? defaultValue
    }

    func decodeAppsFlexibleIntIfPresent(forKey key: Key) -> Int? {
        (try? decodeIfPresent(AppsFlexibleInt.self, forKey: key))?.value
    }

    func decodeAppsFlexibleInt(forKey key: Key, default defaultValue: Int = 0) -> Int {
        decodeAppsFlexibleIntIfPresent(forKey: key) ?? defaultValue
    }

    func decodeAppsFlexibleDoubleIfPresent(forKey key: Key) -> Double? {
        if let doubleVal = try? decodeIfPresent(Double.self, forKey: key) {
            return doubleVal
        }
        if let intVal = try? decodeIfPresent(Int64.self, forKey: key) {
            return Double(intVal)
        }
        if let strVal = try? decodeIfPresent(String.self, forKey: key) {
            return Double(strVal.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        return nil
    }
}

enum AppsErrorMapper {
    static func isCancellationError(_ error: Error) -> Bool {
        if error is CancellationError {
            return true
        }
        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled {
            return true
        }
        if let rpcError = error as? RPCError,
           case .networkError(let msg) = rpcError {
            let lower = msg.lowercased()
            return lower == "cancelled" || lower == "canceled" || lower.contains("cancelled")
        }
        return false
    }

    static func errorCode(from error: Error) -> Int? {
        guard let rpcError = error as? RPCError else { return nil }
        switch rpcError {
        case .apiError(let code, _):
            return code
        case .rpcError(let code, _):
            return code
        default:
            return nil
        }
    }

    static func httpStatusCode(from error: Error) -> Int? {
        guard let rpcError = error as? RPCError else { return nil }
        if case .httpError(let statusCode) = rpcError {
            return statusCode
        }
        return nil
    }

    /// Stopped `nas-web` / `ksmbd` services return JSON-RPC `error: { code: 1, message: "Unknown" }`
    /// or API error `err_code: 1` for `get_proto_config`, `get_user_list`, and `get_share_list`.
    static func isNASStoppedError(_ error: Error) -> Bool {
        errorCode(from: error) == 1
    }
}

// MARK: - Validators (F3.4 & F3.5)

enum AppsValidation {
    static let webDAVBrowserBlockedPorts: Set<Int> = [
        1, 7, 9, 11, 13, 15, 17, 19, 20, 21, 22, 23, 25, 37, 42, 43, 53, 69, 77, 79,
        87, 95, 101, 102, 103, 104, 109, 110, 111, 113, 115, 117, 119, 123, 135, 137,
        139, 143, 161, 179, 389, 427, 465, 512, 513, 514, 515, 526, 530, 531, 532, 540,
        548, 554, 556, 563, 587, 601, 636, 989, 990, 993, 995, 1719, 1720, 1723, 2049,
        3659, 4045, 5060, 5061, 6000, 6566, 6665, 6666, 6667, 6668, 6669, 6697, 10080
    ]

    static func parsePort(_ text: String) -> Int? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.allSatisfy(\.isASCII), trimmed.allSatisfy(\.isNumber) else {
            return nil
        }
        guard let port = Int(trimmed), (1...65535).contains(port) else {
            return nil
        }
        return port
    }

    static func validatePort(_ text: String, fieldName: String = "端口") -> String? {
        guard parsePort(text) != nil else {
            return "\(fieldName)必须为 1–65535 之间的有效整数。"
        }
        return nil
    }

    static func validateWebDAVPort(_ port: Int, enabled: Bool) -> String? {
        guard enabled else { return nil }
        if webDAVBrowserBlockedPorts.contains(port) {
            return "WebDAV 端口 \(port) 属于浏览器默认屏蔽端口，请更换其他端口。"
        }
        return nil
    }

    static func validateZeroTierNetworkID(_ id: String, enabled: Bool) -> String? {
        guard enabled else { return nil }
        let trimmed = id.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count == 16,
              trimmed.allSatisfy({ $0.isASCII && ($0.isHexDigit) })
        else {
            return "启用 ZeroTier 时，Network ID 必须为 16 位十六进制字符（0–9、a–f）。"
        }
        return nil
    }

    static func validateNASUsername(
        _ name: String,
        adminUsername: String,
        existingUsers: [NASUserItem],
        isEditing: Bool
    ) -> String? {
        let isAlphaNum = !name.isEmpty && name.allSatisfy {
            $0.isASCII && ($0.isLetter || $0.isNumber)
        }
        if !name.isEmpty && !isAlphaNum {
            return "用户名只能包含英文字母和数字。"
        }
        if name.count < 4 || name.count > 64 {
            return "用户名长度必须为 4–64 个字符。"
        }
        if !adminUsername.isEmpty && name.lowercased() == adminUsername.lowercased() {
            return "不能使用路由器管理员用户名 \"\(name)\"。"
        }
        if !isEditing && existingUsers.contains(where: { $0.name == name }) {
            return "用户名 \"\(name)\" 已存在。"
        }
        return nil
    }

    static let nasPasswordAllowedSpecials = Set("!@#$%^&*()_+")

    static func meetsNASPasswordLength(_ password: String) -> Bool {
        password.count >= 10 && password.count <= 64
    }

    static func meetsNASPasswordAllowedChars(_ password: String) -> Bool {
        !password.isEmpty && password.allSatisfy { ch in
            ch.isASCII && (ch.isLetter || ch.isNumber || nasPasswordAllowedSpecials.contains(ch))
        }
    }

    static func meetsNASPasswordComplexity(_ password: String) -> Bool {
        let hasDigit = password.contains { $0.isASCII && $0.isNumber }
        let hasLower = password.contains { $0.isASCII && $0.isLowercase }
        let hasUpper = password.contains { $0.isASCII && $0.isUppercase }
        let hasSpecial = password.contains { nasPasswordAllowedSpecials.contains($0) }
        let classes = [hasDigit, hasLower, hasUpper, hasSpecial].filter { $0 }.count
        return classes >= 2
    }

    static func validateNASPassword(_ password: String) -> String? {
        guard meetsNASPasswordLength(password) else {
            return "密码长度必须为 10–64 个字符。"
        }
        guard meetsNASPasswordAllowedChars(password) else {
            return "密码只能包含数字、大小写字母或特殊字符 !@#$%^&*()_+。"
        }
        guard meetsNASPasswordComplexity(password) else {
            return "密码必须至少包含数字、小写字母、大写字母、特殊符号中的两种。"
        }
        return nil
    }

    static func validateNASShareName(
        _ name: String,
        proto: String,
        currentShareID: AppsFlexibleID? = nil,
        existingShares: [NASShareFlatItem]
    ) -> String? {
        guard proto.lowercased() == "samba" else {
            return nil
        }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return "请输入共享名称。"
        }
        if trimmed.utf8.count > 80 {
            return "共享名称不能超过 80 个字节。"
        }
        let forbiddenLeading = Set(".\\/:*?\"'<>|")
        if let first = trimmed.first, forbiddenLeading.contains(first) {
            return "共享名称不能以 . \\ / : * ? \" ' < > | 开头。"
        }
        let forbiddenInner = Set("\\/:*?\"'<>|]")
        if trimmed.contains(where: { forbiddenInner.contains($0) }) {
            return "共享名称不能包含 \\ / : * ? \" ' < > | ] 字符。"
        }
        let duplicate = existingShares.contains { item in
            if let currentShareID, item.shareID == currentShareID {
                return false
            }
            return item.proto == proto && item.shareName == trimmed
        }
        if duplicate {
            return "该协议下已存在名为 \"\(trimmed)\" 的共享。"
        }
        return nil
    }

    static func isPrivateIPv4Address(_ address: String) -> Bool {
        let host = address
            .split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
            .first
            .map(String.init)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let parts = host.split(separator: ".").compactMap { Int($0) }
        guard parts.count == 4, parts.allSatisfy({ (0...255).contains($0) }) else {
            return false
        }
        if parts[0] == 10 { return true }
        if parts[0] == 172 && (16...31).contains(parts[1]) { return true }
        if parts[0] == 192 && parts[1] == 168 { return true }
        if parts[0] == 127 { return true }
        return false
    }
}

// MARK: - F3.4A AdGuard Home (`adguardhome.*`, `/control/stats*`)

struct AdGuardHomeConfig: Decodable, Equatable, Sendable {
    var enabled: Bool
    var dnsEnabled: Bool
    var overrideVPN: Bool
    var dns: [String]

    enum CodingKeys: String, CodingKey {
        case enabled
        case dnsEnabled = "dns_enabled"
        case overrideVPN = "override_vpn"
        case dns
    }

    init(
        enabled: Bool = false,
        dnsEnabled: Bool = false,
        overrideVPN: Bool = false,
        dns: [String] = []
    ) {
        self.enabled = enabled
        self.dnsEnabled = dnsEnabled
        self.overrideVPN = overrideVPN
        self.dns = dns
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enabled = c.decodeAppsFlexibleBool(forKey: .enabled, default: false)
        dnsEnabled = c.decodeAppsFlexibleBool(forKey: .dnsEnabled, default: false)
        overrideVPN = c.decodeAppsFlexibleBool(forKey: .overrideVPN, default: false)
        dns = (try? c.decodeIfPresent([String].self, forKey: .dns)) ?? []
    }
}

struct AdGuardHomeSetConfigParams: Encodable, Equatable, Sendable {
    let enabled: Bool
    let dnsEnabled: Bool?
    let overrideVPN: Bool?

    enum CodingKeys: String, CodingKey {
        case enabled
        case dnsEnabled = "dns_enabled"
        case overrideVPN = "override_vpn"
    }

    init(enabled: Bool, dnsEnabled: Bool? = nil, overrideVPN: Bool? = nil) {
        self.enabled = enabled
        self.dnsEnabled = dnsEnabled
        self.overrideVPN = overrideVPN
    }
}

struct AdGuardHomeStatsInfo: Decodable, Equatable, Sendable {
    let interval: Int

    enum CodingKeys: String, CodingKey {
        case interval
    }

    init(interval: Int = 1) {
        self.interval = interval
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        interval = c.decodeAppsFlexibleInt(forKey: .interval, default: 1)
    }
}

struct AdGuardHomeRankingEntry: Identifiable, Equatable, Sendable {
    var id: String { name }
    let name: String
    let count: Int
}

struct AdGuardHomeStats: Decodable, Equatable, Sendable {
    let timeUnits: String
    let numDNSQueries: Int
    let numBlockedFiltering: Int
    let numReplacedSafebrowsing: Int
    let numReplacedSafesearch: Int
    let numReplacedParental: Int
    let avgProcessingTime: Double
    let topQueriedDomains: [AdGuardHomeRankingEntry]
    let topClients: [AdGuardHomeRankingEntry]
    let topBlockedDomains: [AdGuardHomeRankingEntry]
    let dnsQueries: [Int]
    let blockedFiltering: [Int]
    let replacedSafebrowsing: [Int]
    let replacedParental: [Int]

    var avgProcessingTimeMs: Double {
        avgProcessingTime * 1000.0
    }

    var blockedRatio: Double {
        guard numDNSQueries > 0 else { return 0 }
        return Double(numBlockedFiltering) / Double(numDNSQueries)
    }

    enum CodingKeys: String, CodingKey {
        case timeUnits = "time_units"
        case numDNSQueries = "num_dns_queries"
        case numBlockedFiltering = "num_blocked_filtering"
        case numReplacedSafebrowsing = "num_replaced_safebrowsing"
        case numReplacedSafesearch = "num_replaced_safesearch"
        case numReplacedParental = "num_replaced_parental"
        case avgProcessingTime = "avg_processing_time"
        case topQueriedDomains = "top_queried_domains"
        case topClients = "top_clients"
        case topBlockedDomains = "top_blocked_domains"
        case dnsQueries = "dns_queries"
        case blockedFiltering = "blocked_filtering"
        case replacedSafebrowsing = "replaced_safebrowsing"
        case replacedParental = "replaced_parental"
    }

    init(
        timeUnits: String = "hours",
        numDNSQueries: Int = 0,
        numBlockedFiltering: Int = 0,
        numReplacedSafebrowsing: Int = 0,
        numReplacedSafesearch: Int = 0,
        numReplacedParental: Int = 0,
        avgProcessingTime: Double = 0,
        topQueriedDomains: [AdGuardHomeRankingEntry] = [],
        topClients: [AdGuardHomeRankingEntry] = [],
        topBlockedDomains: [AdGuardHomeRankingEntry] = [],
        dnsQueries: [Int] = [],
        blockedFiltering: [Int] = [],
        replacedSafebrowsing: [Int] = [],
        replacedParental: [Int] = []
    ) {
        self.timeUnits = timeUnits
        self.numDNSQueries = numDNSQueries
        self.numBlockedFiltering = numBlockedFiltering
        self.numReplacedSafebrowsing = numReplacedSafebrowsing
        self.numReplacedSafesearch = numReplacedSafesearch
        self.numReplacedParental = numReplacedParental
        self.avgProcessingTime = avgProcessingTime
        self.topQueriedDomains = topQueriedDomains
        self.topClients = topClients
        self.topBlockedDomains = topBlockedDomains
        self.dnsQueries = dnsQueries
        self.blockedFiltering = blockedFiltering
        self.replacedSafebrowsing = replacedSafebrowsing
        self.replacedParental = replacedParental
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        timeUnits = (try? c.decodeIfPresent(String.self, forKey: .timeUnits)) ?? "hours"
        numDNSQueries = c.decodeAppsFlexibleInt(forKey: .numDNSQueries, default: 0)
        numBlockedFiltering = c.decodeAppsFlexibleInt(forKey: .numBlockedFiltering, default: 0)
        numReplacedSafebrowsing = c.decodeAppsFlexibleInt(forKey: .numReplacedSafebrowsing, default: 0)
        numReplacedSafesearch = c.decodeAppsFlexibleInt(forKey: .numReplacedSafesearch, default: 0)
        numReplacedParental = c.decodeAppsFlexibleInt(forKey: .numReplacedParental, default: 0)
        avgProcessingTime = c.decodeAppsFlexibleDoubleIfPresent(forKey: .avgProcessingTime) ?? 0
        topQueriedDomains = Self.decodeRankingList(from: c, forKey: .topQueriedDomains)
        topClients = Self.decodeRankingList(from: c, forKey: .topClients)
        topBlockedDomains = Self.decodeRankingList(from: c, forKey: .topBlockedDomains)
        dnsQueries = ((try? c.decodeIfPresent([AppsFlexibleInt].self, forKey: .dnsQueries)) ?? []).map(\.value)
        blockedFiltering = ((try? c.decodeIfPresent([AppsFlexibleInt].self, forKey: .blockedFiltering)) ?? []).map(\.value)
        replacedSafebrowsing = ((try? c.decodeIfPresent([AppsFlexibleInt].self, forKey: .replacedSafebrowsing)) ?? []).map(\.value)
        replacedParental = ((try? c.decodeIfPresent([AppsFlexibleInt].self, forKey: .replacedParental)) ?? []).map(\.value)
    }

    private static func decodeRankingList(
        from container: KeyedDecodingContainer<CodingKeys>,
        forKey key: CodingKeys
    ) -> [AdGuardHomeRankingEntry] {
        guard let rawMaps = try? container.decodeIfPresent([[String: AppsFlexibleInt]].self, forKey: key) else {
            return []
        }
        return rawMaps.compactMap { item in
            guard let (name, count) = item.first else { return nil }
            return AdGuardHomeRankingEntry(name: name, count: count.value)
        }.sorted { lhs, rhs in
            if lhs.count != rhs.count {
                return lhs.count > rhs.count
            }
            return lhs.name < rhs.name
        }
    }
}

// MARK: - F3.4B Tailscale (`tailscale.*`)

struct TailscaleConfig: Decodable, Equatable, Sendable {
    var enabled: Bool
    var wanEnabled: Bool
    var lanEnabled: Bool
    var runExitNode: Bool
    var masq: Bool
    var lanIP: String?
    var exitNodeIP: String?

    enum CodingKeys: String, CodingKey {
        case enabled
        case wanEnabled = "wan_enabled"
        case lanEnabled = "lan_enabled"
        case runExitNode = "run_exit_node"
        case masq
        case lanIP = "lan_ip"
        case exitNodeIP = "exit_node_ip"
    }

    init(
        enabled: Bool = false,
        wanEnabled: Bool = false,
        lanEnabled: Bool = false,
        runExitNode: Bool = false,
        masq: Bool = false,
        lanIP: String? = nil,
        exitNodeIP: String? = nil
    ) {
        self.enabled = enabled
        self.wanEnabled = wanEnabled
        self.lanEnabled = lanEnabled
        self.runExitNode = runExitNode
        self.masq = masq
        self.lanIP = lanIP
        self.exitNodeIP = exitNodeIP
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enabled = c.decodeAppsFlexibleBool(forKey: .enabled, default: false)
        wanEnabled = c.decodeAppsFlexibleBool(forKey: .wanEnabled, default: false)
        lanEnabled = c.decodeAppsFlexibleBool(forKey: .lanEnabled, default: false)
        runExitNode = c.decodeAppsFlexibleBool(forKey: .runExitNode, default: false)
        masq = c.decodeAppsFlexibleBool(forKey: .masq, default: false)
        lanIP = try? c.decodeIfPresent(String.self, forKey: .lanIP)
        exitNodeIP = try? c.decodeIfPresent(String.self, forKey: .exitNodeIP)
    }
}

struct TailscaleSetConfigParams: Encodable, Equatable, Sendable {
    let enabled: Bool
    let exitNodeIP: String?
    let runExitNode: Bool?
    let wanEnabled: Bool?
    let lanEnabled: Bool?
    let masq: Bool?

    enum CodingKeys: String, CodingKey {
        case enabled
        case exitNodeIP = "exit_node_ip"
        case runExitNode = "run_exit_node"
        case wanEnabled = "wan_enabled"
        case lanEnabled = "lan_enabled"
        case masq
    }

    init(
        enabled: Bool,
        exitNodeIP: String? = nil,
        runExitNode: Bool? = nil,
        wanEnabled: Bool? = nil,
        lanEnabled: Bool? = nil,
        masq: Bool? = nil
    ) {
        self.enabled = enabled
        self.exitNodeIP = exitNodeIP
        self.runExitNode = runExitNode
        self.wanEnabled = wanEnabled
        self.lanEnabled = lanEnabled
        self.masq = masq
    }
}

enum TailscaleConnectionState: Equatable, Sendable {
    case stopped
    case needAuth
    case needApproval
    case connected
    case connecting
    case unknown(Int)

    init(statusCode: Int?) {
        switch statusCode {
        case nil:
            self = .stopped
        case 1:
            self = .needAuth
        case 2:
            self = .needApproval
        case 3:
            self = .connected
        case 4:
            self = .connecting
        case let .some(code):
            self = .unknown(code)
        }
    }

    var label: String {
        switch self {
        case .stopped:
            return "未启动"
        case .needAuth:
            return "需要登录授权"
        case .needApproval:
            return "等待管理员批准"
        case .connected:
            return "已连接"
        case .connecting:
            return "正在连接..."
        case .unknown(let code):
            return "状态 (\(code))"
        }
    }

    var tone: StatusBadgeView.StatusTone {
        switch self {
        case .stopped:
            return .neutral
        case .needAuth, .needApproval, .connecting:
            return .warning
        case .connected:
            return .positive
        case .unknown:
            return .neutral
        }
    }
}

struct TailscaleStatus: Decodable, Equatable, Sendable {
    /// Optional because live router omits `status` when Tailscale is disabled (`{"dns": [...]}`).
    let status: Int?
    let loginName: String?
    let addressV4: String?
    let dns: [String]

    var connectionState: TailscaleConnectionState {
        TailscaleConnectionState(statusCode: status)
    }

    var hasPrivateDNSWarning: Bool {
        !dns.isEmpty && dns.allSatisfy { AppsValidation.isPrivateIPv4Address($0) }
    }

    enum CodingKeys: String, CodingKey {
        case status
        case loginName = "login_name"
        case addressV4 = "address_v4"
        case dns
    }

    init(
        status: Int? = nil,
        loginName: String? = nil,
        addressV4: String? = nil,
        dns: [String] = []
    ) {
        self.status = status
        self.loginName = loginName
        self.addressV4 = addressV4
        self.dns = dns
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        status = c.decodeAppsFlexibleIntIfPresent(forKey: .status)
        loginName = try? c.decodeIfPresent(String.self, forKey: .loginName)
        addressV4 = try? c.decodeIfPresent(String.self, forKey: .addressV4)
        dns = (try? c.decodeIfPresent([String].self, forKey: .dns)) ?? []
    }
}

struct TailscaleAuthURLResponse: Decodable, Equatable, Sendable {
    let authURL: String

    enum CodingKeys: String, CodingKey {
        case authURL = "auth_url"
    }
}

struct TailscaleExitNodeItem: Decodable, Identifiable, Equatable, Hashable, Sendable {
    var id: String { ip }
    let ip: String
    let location: String?
    let provider: String?

    var isMullvad: Bool {
        provider?.lowercased() == "mullvad"
    }
}

struct TailscaleExitNodeListResponse: Decodable, Equatable, Sendable {
    let exitNodeList: [TailscaleExitNodeItem]

    enum CodingKeys: String, CodingKey {
        case exitNodeList = "exit_node_list"
    }

    init(exitNodeList: [TailscaleExitNodeItem] = []) {
        self.exitNodeList = exitNodeList
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        exitNodeList = (try? c.decodeIfPresent([TailscaleExitNodeItem].self, forKey: .exitNodeList)) ?? []
    }
}

// MARK: - F3.4C ZeroTier (`zerotier.*`)

struct ZeroTierConfig: Decodable, Equatable, Sendable {
    var enabled: Bool
    var id: String
    var lanEnabled: Bool
    var wanEnabled: Bool

    enum CodingKeys: String, CodingKey {
        case enabled
        case id
        case lanEnabled = "lan_enabled"
        case wanEnabled = "wan_enabled"
    }

    init(
        enabled: Bool = false,
        id: String = "",
        lanEnabled: Bool = false,
        wanEnabled: Bool = false
    ) {
        self.enabled = enabled
        self.id = id
        self.lanEnabled = lanEnabled
        self.wanEnabled = wanEnabled
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enabled = c.decodeAppsFlexibleBool(forKey: .enabled, default: false)
        id = (try? c.decodeIfPresent(String.self, forKey: .id)) ?? ""
        lanEnabled = c.decodeAppsFlexibleBool(forKey: .lanEnabled, default: false)
        wanEnabled = c.decodeAppsFlexibleBool(forKey: .wanEnabled, default: false)
    }
}

struct ZeroTierSetConfigParams: Encodable, Equatable, Sendable {
    let enabled: Bool
    let id: String?
    let lanEnabled: Bool?
    let wanEnabled: Bool?

    enum CodingKeys: String, CodingKey {
        case enabled
        case id
        case lanEnabled = "lan_enabled"
        case wanEnabled = "wan_enabled"
    }

    init(
        enabled: Bool,
        id: String? = nil,
        lanEnabled: Bool? = nil,
        wanEnabled: Bool? = nil
    ) {
        self.enabled = enabled
        self.id = id
        self.lanEnabled = lanEnabled
        self.wanEnabled = wanEnabled
    }
}

enum ZeroTierConnectionState: Equatable, Sendable {
    case stopped
    case online
    case connecting
    case unauthorized
    case notFound
    case unknown(Int)

    init(statusCode: Int?, enabled: Bool) {
        guard enabled else {
            self = .stopped
            return
        }
        switch statusCode {
        case 0:
            self = .online
        case 1:
            self = .connecting
        case 2:
            self = .unauthorized
        case 3:
            self = .notFound
        case nil:
            self = .stopped
        case let .some(code):
            self = .unknown(code)
        }
    }

    var label: String {
        switch self {
        case .stopped:
            return "未启动"
        case .online:
            return "已接入网络"
        case .connecting:
            return "正在连接..."
        case .unauthorized:
            return "等待网络授权"
        case .notFound:
            return "未找到该网络"
        case .unknown(let code):
            return "状态 (\(code))"
        }
    }

    var tone: StatusBadgeView.StatusTone {
        switch self {
        case .stopped:
            return .neutral
        case .online:
            return .positive
        case .connecting, .unauthorized:
            return .warning
        case .notFound:
            return .critical
        case .unknown:
            return .neutral
        }
    }
}

struct ZeroTierStatus: Decodable, Equatable, Sendable {
    let status: Int?
    let zerotierIP: String?
    let lanIP: String?
    let wanIP: String?
    let wwanIP: String?
    let secondwanIP: String?
    let usbwanIP: String?

    enum CodingKeys: String, CodingKey {
        case status
        case zerotierIP = "zerotier_ip"
        case lanIP = "lan_ip"
        case wanIP = "wan_ip"
        case wwanIP = "wwan_ip"
        case secondwanIP = "secondwan_ip"
        case usbwanIP = "usbwan_ip"
    }

    init(
        status: Int? = nil,
        zerotierIP: String? = nil,
        lanIP: String? = nil,
        wanIP: String? = nil,
        wwanIP: String? = nil,
        secondwanIP: String? = nil,
        usbwanIP: String? = nil
    ) {
        self.status = status
        self.zerotierIP = zerotierIP
        self.lanIP = lanIP
        self.wanIP = wanIP
        self.wwanIP = wwanIP
        self.secondwanIP = secondwanIP
        self.usbwanIP = usbwanIP
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        status = c.decodeAppsFlexibleIntIfPresent(forKey: .status)
        zerotierIP = try? c.decodeIfPresent(String.self, forKey: .zerotierIP)
        lanIP = try? c.decodeIfPresent(String.self, forKey: .lanIP)
        wanIP = try? c.decodeIfPresent(String.self, forKey: .wanIP)
        wwanIP = try? c.decodeIfPresent(String.self, forKey: .wwanIP)
        secondwanIP = try? c.decodeIfPresent(String.self, forKey: .secondwanIP)
        usbwanIP = try? c.decodeIfPresent(String.self, forKey: .usbwanIP)
    }
}

// MARK: - F3.5 Network Storage (`nas-web.*` / `ksmbd.*`)

struct NASStatusResponse: Decodable, Equatable, Sendable {
    let enable: Bool

    enum CodingKeys: String, CodingKey {
        case enable
    }

    init(enable: Bool = false) {
        self.enable = enable
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enable = c.decodeAppsFlexibleBool(forKey: .enable, default: false)
    }
}

struct NASDiskPartition: Decodable, Identifiable, Equatable, Sendable {
    var id: String {
        if let uid, !uid.isEmpty { return uid }
        if !devName.isEmpty { return devName }
        return "\(diskName)-\(label)"
    }

    let uid: String?
    let devName: String
    let diskName: String
    let label: String
    let fsType: String
    let freeSizeMB: Double
    let totalLenMB: Double
    let mountPath: String?

    var isFAT32: Bool {
        fsType.lowercased().hasPrefix("fat")
    }

    var isExFAT: Bool {
        fsType.lowercased() == "exfat"
    }

    enum CodingKeys: String, CodingKey {
        case uid
        case devName = "dev_name"
        case diskName = "disk_name"
        case label
        case fsType = "fs_type"
        case freeSizeMB = "free_size"
        case totalLenMB = "total_len"
        case mountPath = "mount_path"
        case dir
    }

    init(
        uid: String? = nil,
        devName: String,
        diskName: String,
        label: String,
        fsType: String,
        freeSizeMB: Double,
        totalLenMB: Double,
        mountPath: String? = nil
    ) {
        self.uid = uid
        self.devName = devName
        self.diskName = diskName
        self.label = label
        self.fsType = fsType
        self.freeSizeMB = freeSizeMB
        self.totalLenMB = totalLenMB
        self.mountPath = mountPath
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        uid = try? c.decodeIfPresent(String.self, forKey: .uid)
        devName = (try? c.decodeIfPresent(String.self, forKey: .devName)) ?? ""
        diskName = (try? c.decodeIfPresent(String.self, forKey: .diskName)) ?? ""
        label = (try? c.decodeIfPresent(String.self, forKey: .label)) ?? ""
        fsType = (try? c.decodeIfPresent(String.self, forKey: .fsType)) ?? ""
        freeSizeMB = c.decodeAppsFlexibleDoubleIfPresent(forKey: .freeSizeMB) ?? 0
        totalLenMB = c.decodeAppsFlexibleDoubleIfPresent(forKey: .totalLenMB) ?? 0
        if let mp = try? c.decodeIfPresent(String.self, forKey: .mountPath) {
            mountPath = mp
        } else {
            mountPath = try? c.decodeIfPresent(String.self, forKey: .dir)
        }
    }
}

struct NASDiskItem: Decodable, Identifiable, Equatable, Sendable {
    let id: String
    let sdCard: Bool
    let part: [NASDiskPartition]

    enum CodingKeys: String, CodingKey {
        case sdCard = "sd_card"
        case part
    }

    init(sdCard: Bool = false, part: [NASDiskPartition] = []) {
        self.sdCard = sdCard
        self.part = part
        let joined = part.map(\.id).joined(separator: "|")
        self.id = joined.isEmpty ? "disk-\(sdCard ? "sd" : "usb")" : joined
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        sdCard = c.decodeAppsFlexibleBool(forKey: .sdCard, default: false)
        let decodedParts = (try? c.decodeIfPresent([NASDiskPartition].self, forKey: .part)) ?? []
        part = decodedParts
        let joined = decodedParts.map(\.id).joined(separator: "|")
        id = joined.isEmpty ? "disk-\(sdCard ? "sd" : "usb")" : joined
    }
}

struct NASDiskListResponse: Decodable, Equatable, Sendable {
    let disk: [NASDiskItem]
    let diskNumber: Int

    enum CodingKeys: String, CodingKey {
        case disk
        case diskNumber = "disk_number"
    }

    init(disk: [NASDiskItem] = [], diskNumber: Int = 0) {
        self.disk = disk
        self.diskNumber = diskNumber
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        disk = (try? c.decodeIfPresent([NASDiskItem].self, forKey: .disk)) ?? []
        diskNumber = c.decodeAppsFlexibleInt(forKey: .diskNumber, default: disk.count)
    }
}

struct NASEjectDiskParams: Encodable, Equatable, Sendable {
    let devName: String

    enum CodingKeys: String, CodingKey {
        case devName = "dev_name"
    }
}

struct NASProtoConfigItem: Codable, Identifiable, Equatable, Sendable {
    var id: String { name }

    let name: String
    var shareType: Int
    var enable: Bool
    var port: Int?
    var wanAccess: Bool?
    var sslEnable: Bool?
    var anonymous: Bool?
    var mediaDir: String?

    var displayName: String {
        switch name.lowercased() {
        case "samba":
            return "Samba"
        case "webdav":
            return "WebDAV"
        default:
            return name.uppercased()
        }
    }

    var supportsSharedFolders: Bool {
        shareType == 1
    }

    var supportsMediaDirectory: Bool {
        shareType == 2
    }

    enum CodingKeys: String, CodingKey {
        case name
        case shareType = "share_type"
        case enable
        case port
        case wanAccess = "wan_access"
        case sslEnable = "ssl_enable"
        case anonymous
        case mediaDir = "media_dir"
    }

    init(
        name: String,
        shareType: Int = 0,
        enable: Bool = false,
        port: Int? = nil,
        wanAccess: Bool? = nil,
        sslEnable: Bool? = nil,
        anonymous: Bool? = nil,
        mediaDir: String? = nil
    ) {
        self.name = name
        self.shareType = shareType
        self.enable = enable
        self.port = port
        self.wanAccess = wanAccess
        self.sslEnable = sslEnable
        self.anonymous = anonymous
        self.mediaDir = mediaDir
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = (try? c.decodeIfPresent(String.self, forKey: .name)) ?? ""
        shareType = c.decodeAppsFlexibleInt(forKey: .shareType, default: 0)
        enable = c.decodeAppsFlexibleBool(forKey: .enable, default: false)
        port = c.decodeAppsFlexibleIntIfPresent(forKey: .port)
        if c.contains(.wanAccess) {
            wanAccess = c.decodeAppsFlexibleBool(forKey: .wanAccess, default: false)
        } else {
            wanAccess = nil
        }
        if c.contains(.sslEnable) {
            sslEnable = c.decodeAppsFlexibleBool(forKey: .sslEnable, default: false)
        } else {
            sslEnable = nil
        }
        if c.contains(.anonymous) {
            anonymous = c.decodeAppsFlexibleBool(forKey: .anonymous, default: false)
        } else {
            anonymous = nil
        }
        mediaDir = try? c.decodeIfPresent(String.self, forKey: .mediaDir)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(name, forKey: .name)
        try c.encode(shareType, forKey: .shareType)
        try c.encode(enable ? 1 : 0, forKey: .enable)
        try c.encodeIfPresent(port, forKey: .port)
        if let wanAccess {
            try c.encode(wanAccess ? 1 : 0, forKey: .wanAccess)
        }
        if let sslEnable {
            try c.encode(sslEnable ? 1 : 0, forKey: .sslEnable)
        }
        if let anonymous {
            try c.encode(anonymous ? 1 : 0, forKey: .anonymous)
        }
        try c.encodeIfPresent(mediaDir, forKey: .mediaDir)
    }
}

struct NASProtoConfigListResponse: Decodable, Equatable, Sendable {
    let res: [NASProtoConfigItem]

    enum CodingKeys: String, CodingKey {
        case res
    }

    init(res: [NASProtoConfigItem] = []) {
        self.res = res
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        res = (try? c.decodeIfPresent([NASProtoConfigItem].self, forKey: .res)) ?? []
    }
}

struct NASSetProtoConfigParams: Encodable, Equatable, Sendable {
    let protos: [NASProtoConfigItem]
}

struct NASUserItem: Codable, Identifiable, Equatable, Sendable {
    var id: String { name }
    let name: String
    let password: String
}

struct NASUserListResponse: Decodable, Equatable, Sendable {
    let list: [NASUserItem]

    enum CodingKeys: String, CodingKey {
        case list
    }

    init(list: [NASUserItem] = []) {
        self.list = list
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        list = (try? c.decodeIfPresent([NASUserItem].self, forKey: .list)) ?? []
    }
}

struct NASUserMutationParams: Encodable, Equatable, Sendable {
    let name: String
    let password: String
}

struct NASRemoveUserParams: Encodable, Equatable, Sendable {
    let name: String?
    let all: Int?

    init(name: String) {
        self.name = name
        self.all = nil
    }

    static var removeAll: NASRemoveUserParams {
        NASRemoveUserParams(name: nil, all: 1)
    }

    private init(name: String?, all: Int?) {
        self.name = name
        self.all = all
    }
}

struct NASGetFileListParams: Encodable, Equatable, Sendable {
    let path: String
}

struct NASFileEntry: Decodable, Identifiable, Equatable, Sendable {
    var id: String { n }
    let n: String
    let haveDir: Bool

    var displayName: String {
        let trimmed = n.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if let last = trimmed.split(separator: "/").last {
            return String(last)
        }
        return n
    }

    var parentPath: String {
        let components = n.split(separator: "/").map(String.init)
        guard components.count > 1 else { return "" }
        return "/" + components.dropLast().joined(separator: "/")
    }

    enum CodingKeys: String, CodingKey {
        case n
        case haveDir = "have_dir"
    }

    init(n: String, haveDir: Bool = false) {
        self.n = n
        self.haveDir = haveDir
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        n = (try? c.decodeIfPresent(String.self, forKey: .n)) ?? ""
        haveDir = c.decodeAppsFlexibleBool(forKey: .haveDir, default: false)
    }
}

struct NASFileListResponse: Decodable, Equatable, Sendable {
    let files: [NASFileEntry]

    enum CodingKeys: String, CodingKey {
        case files
    }

    init(files: [NASFileEntry] = []) {
        self.files = files
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        files = (try? c.decodeIfPresent([NASFileEntry].self, forKey: .files)) ?? []
    }
}

struct NASShareUserAccess: Codable, Equatable, Hashable, Sendable {
    let name: String
    let readonly: Int

    var isReadonly: Bool {
        readonly != 0
    }

    enum CodingKeys: String, CodingKey {
        case name
        case readonly
    }

    init(name: String, readonly: Int) {
        self.name = name
        self.readonly = readonly
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = (try? c.decodeIfPresent(String.self, forKey: .name)) ?? ""
        if let intVal = c.decodeAppsFlexibleIntIfPresent(forKey: .readonly) {
            readonly = intVal
        } else {
            readonly = c.decodeAppsFlexibleBool(forKey: .readonly, default: false) ? 1 : 0
        }
    }
}

struct NASShareProtoItem: Codable, Equatable, Sendable {
    let name: String
    let shareName: String?
    let publicAccess: Int
    let publicReadonly: Int
    let enable: Bool
    let users: [NASShareUserAccess]

    enum CodingKeys: String, CodingKey {
        case name
        case shareName = "share_name"
        case publicAccess = "public"
        case publicReadonly = "public_readonly"
        case enable
        case users
    }

    init(
        name: String,
        shareName: String? = nil,
        publicAccess: Int = 0,
        publicReadonly: Int = 1,
        enable: Bool = true,
        users: [NASShareUserAccess] = []
    ) {
        self.name = name
        self.shareName = shareName
        self.publicAccess = publicAccess
        self.publicReadonly = publicReadonly
        self.enable = enable
        self.users = users
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = (try? c.decodeIfPresent(String.self, forKey: .name)) ?? ""
        shareName = try? c.decodeIfPresent(String.self, forKey: .shareName)
        if let pubInt = c.decodeAppsFlexibleIntIfPresent(forKey: .publicAccess) {
            publicAccess = pubInt
        } else {
            publicAccess = c.decodeAppsFlexibleBool(forKey: .publicAccess, default: false) ? 1 : 0
        }
        if let roInt = c.decodeAppsFlexibleIntIfPresent(forKey: .publicReadonly) {
            publicReadonly = roInt
        } else {
            publicReadonly = c.decodeAppsFlexibleBool(forKey: .publicReadonly, default: true) ? 1 : 0
        }
        enable = c.decodeAppsFlexibleBool(forKey: .enable, default: true)
        users = (try? c.decodeIfPresent([NASShareUserAccess].self, forKey: .users)) ?? []
    }
}

struct NASShareItem: Decodable, Identifiable, Equatable, Sendable {
    var id: String { "\(shareID.stringValue)-\(n)" }

    let shareID: AppsFlexibleID
    let n: String
    let fileOk: Bool
    let protos: [NASShareProtoItem]

    enum CodingKeys: String, CodingKey {
        case shareID = "share_id"
        case n
        case fileOk = "file_ok"
        case protos
    }

    init(
        shareID: AppsFlexibleID,
        n: String,
        fileOk: Bool = true,
        protos: [NASShareProtoItem] = []
    ) {
        self.shareID = shareID
        self.n = n
        self.fileOk = fileOk
        self.protos = protos
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        shareID = (try? c.decodeIfPresent(AppsFlexibleID.self, forKey: .shareID)) ?? .string("")
        n = (try? c.decodeIfPresent(String.self, forKey: .n)) ?? ""
        fileOk = c.decodeAppsFlexibleBool(forKey: .fileOk, default: true)
        protos = (try? c.decodeIfPresent([NASShareProtoItem].self, forKey: .protos)) ?? []
    }
}

struct NASShareFlatItem: Identifiable, Equatable, Sendable {
    var id: String { "\(shareID.stringValue)-\(proto)-\(file)" }

    let shareID: AppsFlexibleID
    let file: String
    let fileOk: Bool
    let proto: String
    let shareName: String
    let isPublic: Bool
    let isPublicReadonly: Bool
    let enable: Bool
    let users: [NASShareUserAccess]

    var displayProto: String {
        switch proto.lowercased() {
        case "samba": return "Samba"
        case "webdav": return "WebDAV"
        default: return proto.uppercased()
        }
    }

    var effectivePathForLink: String {
        if proto.lowercased() == "samba", !shareName.isEmpty {
            return "/\(shareName)"
        }
        return file
    }
}

struct NASShareListResponse: Decodable, Equatable, Sendable {
    let share: [NASShareItem]

    var flattenedShares: [NASShareFlatItem] {
        share.flatMap { entry in
            entry.protos.map { proto in
                NASShareFlatItem(
                    shareID: entry.shareID,
                    file: entry.n,
                    fileOk: entry.fileOk,
                    proto: proto.name,
                    shareName: proto.shareName ?? "",
                    isPublic: proto.publicAccess != 0,
                    isPublicReadonly: proto.publicReadonly != 0,
                    enable: proto.enable,
                    users: proto.users
                )
            }
        }
    }

    enum CodingKeys: String, CodingKey {
        case share
    }

    init(share: [NASShareItem] = []) {
        self.share = share
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        share = (try? c.decodeIfPresent([NASShareItem].self, forKey: .share)) ?? []
    }
}

struct NASAddShareParams: Encodable, Equatable, Sendable {
    let file: String
    let proto: String
    let shareName: String?
    let publicAccess: Int
    let publicReadonly: Int?
    let users: [NASShareUserAccess]?

    enum CodingKeys: String, CodingKey {
        case file
        case proto
        case shareName = "share_name"
        case publicAccess = "public"
        case publicReadonly = "public_readonly"
        case users
    }
}

struct NASSetShareParams: Encodable, Equatable, Sendable {
    let shareID: AppsFlexibleID
    let file: String
    let proto: String
    let shareName: String?
    let publicAccess: Int
    let publicReadonly: Int?
    let users: [NASShareUserAccess]?

    enum CodingKeys: String, CodingKey {
        case shareID = "share_id"
        case file
        case proto
        case shareName = "share_name"
        case publicAccess = "public"
        case publicReadonly = "public_readonly"
        case users
    }
}

struct NASRemoveShareParams: Encodable, Equatable, Sendable {
    let shareID: AppsFlexibleID?
    let proto: String?
    let all: Int?

    enum CodingKeys: String, CodingKey {
        case shareID = "share_id"
        case proto
        case all
    }

    init(shareID: AppsFlexibleID, proto: String) {
        self.shareID = shareID
        self.proto = proto
        self.all = nil
    }

    static var removeAll: NASRemoveShareParams {
        NASRemoveShareParams(shareID: nil, proto: nil, all: 1)
    }

    private init(shareID: AppsFlexibleID?, proto: String?, all: Int?) {
        self.shareID = shareID
        self.proto = proto
        self.all = all
    }
}

// MARK: - View Form State & Share Selection Logic

struct TailscaleFormState: Equatable, Sendable {
    var enabled: Bool = false
    var manualExitNode: Bool = false
    var selectedExitNodeIP: String = ""
    var runExitNode: Bool = false
    var wanEnabled: Bool = false
    var lanEnabled: Bool = false
    var masq: Bool = false

    mutating func sync(from config: TailscaleConfig) {
        enabled = config.enabled
        let exitIP = config.exitNodeIP ?? ""
        manualExitNode = !exitIP.isEmpty
        selectedExitNodeIP = exitIP
        runExitNode = config.runExitNode
        wanEnabled = config.wanEnabled
        lanEnabled = config.lanEnabled
        masq = config.masq
    }

    mutating func selectExitNode(_ newValue: String, exitNodes: [TailscaleExitNodeItem]) {
        selectedExitNodeIP = newValue
        guard !newValue.isEmpty else { return }
        wanEnabled = true
        if exitNodes.contains(where: { $0.ip == newValue && $0.isMullvad }) {
            masq = true
        } else {
            lanEnabled = true
        }
    }

    func hasUnsavedChanges(comparedTo config: TailscaleConfig) -> Bool {
        let currentManual = !(config.exitNodeIP ?? "").isEmpty
        return enabled != config.enabled
            || manualExitNode != currentManual
            || (manualExitNode ? selectedExitNodeIP : "") != (config.exitNodeIP ?? "")
            || runExitNode != config.runExitNode
            || wanEnabled != config.wanEnabled
            || lanEnabled != config.lanEnabled
            || masq != config.masq
    }

    func displayedExitNodes(
        from allNodes: [TailscaleExitNodeItem],
        filter: String
    ) -> [TailscaleExitNodeItem] {
        let query = filter.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filtered: [TailscaleExitNodeItem]
        if query.isEmpty {
            filtered = allNodes
        } else {
            filtered = allNodes.filter { node in
                node.ip.lowercased().contains(query)
                    || (node.location?.lowercased().contains(query) ?? false)
                    || (node.provider?.lowercased().contains(query) ?? false)
            }
        }
        guard manualExitNode,
              !selectedExitNodeIP.isEmpty,
              !filtered.contains(where: { $0.ip == selectedExitNodeIP })
        else {
            return filtered
        }
        if let activeNode = allNodes.first(where: { $0.ip == selectedExitNodeIP }) {
            return [activeNode] + filtered
        }
        return [TailscaleExitNodeItem(ip: selectedExitNodeIP, location: nil, provider: nil)] + filtered
    }
}

enum NASShareSelectionLogic {
    static func availableProtocols(
        supported: [NASProtoConfigItem],
        existingShares: [NASShareItem],
        selectedPath: String,
        isEditing: Bool
    ) -> [NASProtoConfigItem] {
        guard !isEditing, !selectedPath.isEmpty else {
            return supported
        }
        let existingForPath = Set(
            existingShares
                .first { $0.n == selectedPath }?
                .protos.map(\.name) ?? []
        )
        return supported.filter { !existingForPath.contains($0.name) }
    }

    static func shareLinks(
        for item: NASShareFlatItem,
        host: String,
        webDAVProto: NASProtoConfigItem?
    ) -> [(label: String, url: String)] {
        let urlHost = (host.contains(":") && !host.hasPrefix("[")) ? "[\(host)]" : host
        switch item.proto.lowercased() {
        case "samba":
            let winPath = "\\\\\(host)\(item.effectivePathForLink.replacingOccurrences(of: "/", with: "\\"))"
            let macPath = "smb://\(urlHost)\(item.effectivePathForLink)"
            return [("Finder / macOS SMB", macPath), ("Windows SMB", winPath)]
        case "webdav":
            let useSSL = webDAVProto?.sslEnable ?? false
            let scheme = useSSL ? "https" : "http"
            let portSuffix = (webDAVProto?.port ?? 0) > 0 ? ":\(webDAVProto?.port ?? 0)" : ""
            return [
                (useSSL ? "HTTPS" : "HTTP", "\(scheme)://\(urlHost)\(portSuffix)\(item.file)"),
                ("Dav", "dav://\(urlHost)\(portSuffix)\(item.file)")
            ]
        default:
            return [("路径", item.file)]
        }
    }
}
