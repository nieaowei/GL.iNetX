import Foundation

// MARK: - Tolerant M2.3 Primitives

/// Decodes `String`, `Int`, or `Int64` into a canonical string + optional integer value.
/// Used for polymorphic RPC identifiers such as `application_id` (`"-1"`, `"0"`, `102`)
/// and `parental-control` group IDs.
struct ClientsFlexibleID: Codable, Equatable, Hashable, Sendable {
    let stringValue: String
    let intValue: Int?

    init(_ stringValue: String) {
        self.stringValue = stringValue
        self.intValue = Int(stringValue)
    }

    init(_ intValue: Int) {
        self.stringValue = String(intValue)
        self.intValue = intValue
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let intVal = try? container.decode(Int.self) {
            self.stringValue = String(intVal)
            self.intValue = intVal
            return
        }
        if let int64Val = try? container.decode(Int64.self) {
            self.stringValue = String(int64Val)
            self.intValue = Int(exactly: int64Val)
            return
        }
        if let strVal = try? container.decode(String.self) {
            let trimmed = strVal.trimmingCharacters(in: .whitespacesAndNewlines)
            self.stringValue = trimmed
            self.intValue = Int(trimmed)
            return
        }
        throw DecodingError.dataCorruptedError(
            in: container,
            debugDescription: "Expected String or Int for ClientsFlexibleID"
        )
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        if let intValue {
            try container.encode(intValue)
        } else {
            try container.encode(stringValue)
        }
    }
}

/// Decodes `Int`, finite in-range `Double`, or numeric `String` safely without trapping on `2^63` (`9223372036854775808.0`).
struct ClientsFlexibleInt: Codable, Equatable, Hashable, Sendable, ExpressibleByIntegerLiteral {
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
           let safeVal = Self.safeInt(from: doubleVal) {
            self.value = safeVal
            return
        }
        if let strVal = try? container.decode(String.self) {
            let trimmed = strVal.trimmingCharacters(in: .whitespacesAndNewlines)
            if let intVal = Int(trimmed) {
                self.value = intVal
                return
            }
            if let doubleVal = Double(trimmed),
               let safeVal = Self.safeInt(from: doubleVal) {
                self.value = safeVal
                return
            }
        }
        throw DecodingError.dataCorruptedError(
            in: container,
            debugDescription: "Expected Int, finite in-range Double, or numeric String"
        )
    }

    private static func safeInt(from doubleVal: Double) -> Int? {
        // Double(Int64.max) rounds up to 2^63 (9223372036854775808.0), which traps in Int(doubleVal).
        guard doubleVal.isFinite,
              doubleVal >= -9223372036854775808.0,
              doubleVal < 9223372036854775808.0
        else {
            return nil
        }
        return Int(exactly: Int64(doubleVal))
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(value)
    }
}

private extension KeyedDecodingContainer {
    func decodeFlexibleBoolIfPresent(forKey key: Key) -> Bool? {
        guard contains(key) else { return nil }
        if (try? decodeNil(forKey: key)) == true { return nil }
        return (try? decode(FlexibleBool.self, forKey: key))?.value
    }

    func decodeFlexibleBoolValue(forKey key: Key, default defaultValue: Bool = false) -> Bool {
        decodeFlexibleBoolIfPresent(forKey: key) ?? defaultValue
    }

    func decodeLossyInt(forKey key: Key, default defaultValue: Int = 0) -> Int {
        guard contains(key) else { return defaultValue }
        if (try? decodeNil(forKey: key)) == true { return defaultValue }
        return (try? decode(ClientsFlexibleInt.self, forKey: key))?.value ?? defaultValue
    }

    func decodeLossyOptionalInt(forKey key: Key) -> Int? {
        guard contains(key) else { return nil }
        if (try? decodeNil(forKey: key)) == true { return nil }
        return (try? decode(ClientsFlexibleInt.self, forKey: key))?.value
    }

    func decodeLossyFlexibleInt64(forKey key: Key, default defaultValue: Int64 = 0) -> FlexibleInt64 {
        guard contains(key) else { return FlexibleInt64(defaultValue) }
        if (try? decodeNil(forKey: key)) == true { return FlexibleInt64(defaultValue) }
        return (try? decode(FlexibleInt64.self, forKey: key)) ?? FlexibleInt64(defaultValue)
    }

    func decodeLossyOptionalFlexibleInt64(forKey key: Key) -> FlexibleInt64? {
        guard contains(key) else { return nil }
        if (try? decodeNil(forKey: key)) == true { return nil }
        return try? decode(FlexibleInt64.self, forKey: key)
    }
}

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
            reasons.append("网络加速 (NetNat)")
        }
        if sqmEnabled {
            reasons.append("SQM 队列管理")
        }
        if prioEnabled {
            reasons.append("DPI QoS 优先级")
        }
        return reasons
    }

    var isSpeedLimitBlockedByConflict: Bool {
        !speedLimitConflictReasons.isEmpty
    }
}

// MARK: - Formatting & Validation Helpers

enum ClientsValidation {
    static let maxAccessControlMACCount = 1000
    static let maxAliasLength = 32
    static let maxSpeedLimitKBps: Int64 = 1_073_741_824
    static let maxDomainLines = 10_000
    static let maxParentalGroups = 10
    static let minParentalGroupMACs = 1
    static let maxParentalGroupMACs = 128
    static let maxParentalGroupNameUTF8Bytes = 64

    // MARK: Formatting

    static func formatBytes(_ bytes: Int64) -> String {
        let clamped = max(0, bytes)
        let units = ["B", "KB", "MB", "GB", "TB"]
        var value = Double(clamped)
        var unitIndex = 0
        while value >= 1024, unitIndex < units.count - 1 {
            value /= 1024
            unitIndex += 1
        }
        if unitIndex == 0 {
            return "\(clamped) B"
        }
        return String(format: "%.2f %@", value, units[unitIndex])
    }

    static func formatSpeed(_ bytesPerSecond: Int64, useBits: Bool = false) -> String {
        let clamped = max(0, bytesPerSecond)
        if useBits {
            let units = ["bps", "Kbps", "Mbps", "Gbps"]
            var value = Double(clamped) * 8.0
            var unitIndex = 0
            while value >= 1000, unitIndex < units.count - 1 {
                value /= 1000
                unitIndex += 1
            }
            if unitIndex == 0 {
                return "\(Int64(value)) bps"
            }
            return String(format: "%.2f %@", value, units[unitIndex])
        } else {
            let units = ["B/s", "KB/s", "MB/s", "GB/s"]
            var value = Double(clamped)
            var unitIndex = 0
            while value >= 1024, unitIndex < units.count - 1 {
                value /= 1024
                unitIndex += 1
            }
            if unitIndex == 0 {
                return "\(clamped) B/s"
            }
            return String(format: "%.2f %@", value, units[unitIndex])
        }
    }

    static func formatSpeedLimitKBps(_ kbps: Int64) -> String {
        guard kbps > 0 else { return "不限速" }
        if kbps >= 1024 {
            let mbps = Double(kbps) / 1024.0
            if kbps % 1024 == 0 {
                return "\(kbps / 1024) MB/s"
            }
            return String(format: "%.1f MB/s", mbps)
        }
        return "\(kbps) KB/s"
    }

    // MARK: MAC Validation & Normalization

    static func normalizeMAC(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let utf8 = Array(trimmed.utf8)
        guard utf8.count == 17 else { return nil }
        var normalized = [UInt8](repeating: 0, count: 17)
        for index in 0..<17 {
            let byte = utf8[index]
            if index % 3 == 2 {
                guard byte == 0x3A || byte == 0x2D else { return nil } // ':' or '-'
                normalized[index] = 0x3A // ':'
            } else {
                if byte >= 0x30 && byte <= 0x39 { // '0'...'9'
                    normalized[index] = byte
                } else if byte >= 0x41 && byte <= 0x46 { // 'A'...'F'
                    normalized[index] = byte
                } else if byte >= 0x61 && byte <= 0x66 { // 'a'...'f'
                    normalized[index] = byte - 32
                } else {
                    return nil
                }
            }
        }
        return String(decoding: normalized, as: UTF8.self)
    }

    static func isValidMAC(_ raw: String) -> Bool {
        normalizeMAC(raw) != nil
    }

    static func isRandomMAC(_ mac: String) -> Bool {
        let normalized = mac.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard normalized.count >= 2 else { return false }
        let secondChar = normalized[normalized.index(after: normalized.startIndex)]
        return secondChar == "2" || secondChar == "6" || secondChar == "A" || secondChar == "E"
    }

    static func parseBulkMACs(
        _ text: String,
        maxCount: Int = maxAccessControlMACCount
    ) -> (valid: [String], invalid: [String], exceedsLimit: Bool) {
        let cleanedScalars = text.unicodeScalars.filter { scalar in
            scalar == "\n" || scalar == "\r" || scalar == "\t" || scalar == " " || (scalar.value >= 0x20 && scalar.value <= 0x7E)
        }
        let cleanedText = String(String.UnicodeScalarView(cleanedScalars))
        let tokens = cleanedText
            .components(separatedBy: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ",;")))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        var valid: [String] = []
        var seen: Set<String> = []
        var invalid: [String] = []

        for token in tokens {
            if let normalized = normalizeMAC(token) {
                if seen.insert(normalized).inserted {
                    valid.append(normalized)
                }
            } else {
                invalid.append(token)
            }
        }

        return (valid: valid, invalid: invalid, exceedsLimit: valid.count > maxCount)
    }

    static func validateAccessControlList(
        mode: AccessControlMode,
        macs: [String],
        selfMAC: String?
    ) -> String? {
        if macs.count > maxAccessControlMACCount {
            return "访问控制列表最多支持 \(maxAccessControlMACCount) 个 MAC 地址（当前 \(macs.count) 个）。"
        }
        for mac in macs where !isValidMAC(mac) {
            return "包含无效的 MAC 地址：\(mac)。"
        }
        let normalizedSet = Set(macs.compactMap { normalizeMAC($0) })
        if let selfMAC, let normalizedSelf = normalizeMAC(selfMAC) {
            switch mode {
            case .black:
                if normalizedSet.contains(normalizedSelf) {
                    return "不能将当前管理设备 (\(normalizedSelf)) 加入黑名单，否则将导致断开连接。"
                }
            case .white:
                if !normalizedSet.contains(normalizedSelf) {
                    return "白名单模式下必须包含当前管理设备 (\(normalizedSelf))，否则将导致管理端被拦截。"
                }
            }
        }
        return nil
    }

    static func prepareAccessControlMACsForSave(
        mode: AccessControlMode,
        macs: [String],
        selfMAC: String?
    ) -> (macs: [String], error: String?) {
        var unique: [String] = []
        var seen: Set<String> = []
        for rawMAC in macs {
            guard let normalized = normalizeMAC(rawMAC) else {
                return ([], "包含无效的 MAC 地址：\(rawMAC)。")
            }
            if seen.insert(normalized).inserted {
                unique.append(normalized)
            }
        }

        if mode == .white,
           let selfMAC,
           let normalizedSelf = normalizeMAC(selfMAC),
           !seen.contains(normalizedSelf) {
            if unique.count >= maxAccessControlMACCount {
                return (
                    [],
                    "白名单模式下将自动包含当前管理设备 (\(normalizedSelf))，其余设备最多支持 \(maxAccessControlMACCount - 1) 个（当前 \(unique.count) 个）。"
                )
            }
            unique.insert(normalizedSelf, at: 0)
        }

        if let validationError = validateAccessControlList(mode: mode, macs: unique, selfMAC: selfMAC) {
            return ([], validationError)
        }
        return (unique, nil)
    }

    // MARK: Alias & Static Bind Validation

    static func validateAlias(_ alias: String) -> String? {
        if alias.count > maxAliasLength {
            return "设备别名长度不能超过 \(maxAliasLength) 个字符（当前 \(alias.count) 个）。"
        }
        if alias.contains(",") || alias.contains("\"") {
            return "设备别名不能包含英文逗号 (,) 或双引号 (\")。"
        }
        return nil
    }

    static func validateStaticBindName(_ name: String) -> String? {
        if name.count > maxAliasLength {
            return "名称长度不能超过 \(maxAliasLength) 个字符。"
        }
        if name.contains(",") || name.contains("\"") {
            return "名称不能包含英文逗号 (,) 或双引号 (\")。"
        }
        return nil
    }

    static func validateHostname(_ hostname: String) -> String? {
        let trimmed = hostname.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let pattern = #"^(?!^\d+$)(?=.{2,63}$)[a-zA-Z0-9]([a-zA-Z0-9-]*[a-zA-Z0-9])?$"#
        if trimmed.range(of: pattern, options: .regularExpression) == nil {
            return "主机名格式无效（2~63 位字母、数字或连字符，不能全为数字）。"
        }
        return nil
    }

    static func validateSpeedLimitInput(_ input: String) -> (value: Int64?, error: String?) {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return (0, nil)
        }
        guard trimmed.allSatisfy(\.isNumber), let parsed = Int64(trimmed) else {
            return (nil, "限速值必须为非负整数（KB/s）。")
        }
        if parsed < 0 || parsed > maxSpeedLimitKBps {
            return (nil, "限速值必须在 0 到 \(maxSpeedLimitKBps) KB/s 之间。")
        }
        return (parsed, nil)
    }

    // MARK: IP / CIDR / Domain / Parental Blacklist Validators

    static func isValidIPv4(_ raw: String) -> Bool {
        let parts = raw.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 4 else { return false }
        for part in parts {
            guard !part.isEmpty, part.count <= 3, part.allSatisfy(\.isNumber) else { return false }
            if part.count > 1 && part.first == "0" { return false }
            guard let octet = Int(part), (0...255).contains(octet) else { return false }
        }
        return true
    }

    static func ipv4UInt32(_ raw: String) -> UInt32? {
        guard isValidIPv4(raw) else { return nil }
        let octets = raw.split(separator: ".").compactMap { UInt32($0) }
        guard octets.count == 4 else { return nil }
        return (octets[0] << 24) | (octets[1] << 16) | (octets[2] << 8) | octets[3]
    }

    static func isIPv4(_ ip: String, inSubnetIP subnetIP: String, netmask: String) -> Bool {
        guard let ipVal = ipv4UInt32(ip),
              let subVal = ipv4UInt32(subnetIP),
              let maskVal = ipv4UInt32(netmask)
        else {
            return false
        }
        return (ipVal & maskVal) == (subVal & maskVal)
    }

    static func isValidIPv4CIDR(_ raw: String) -> Bool {
        let parts = raw.split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 2,
              isValidIPv4(String(parts[0])),
              let prefix = Int(parts[1]),
              (0...32).contains(prefix)
        else {
            return false
        }
        return true
    }

    static func isValidIPv6(_ raw: String) -> Bool {
        var addr = in6_addr()
        return raw.withCString { inet_pton(AF_INET6, $0, &addr) == 1 }
    }

    static func isValidIPv6CIDR(_ raw: String) -> Bool {
        let parts = raw.split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 2,
              isValidIPv6(String(parts[0])),
              let prefix = Int(parts[1]),
              (0...128).contains(prefix)
        else {
            return false
        }
        return true
    }

    static func isValidDomain(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 253 else { return false }
        let pattern = #"^([a-zA-Z0-9][-a-zA-Z0-9]{0,62}(\.[a-zA-Z0-9][-a-zA-Z0-9]{0,62})+\.?)$"#
        return trimmed.range(of: pattern, options: .regularExpression) != nil
    }

    static func isValidParentalProtocolRule(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let pattern = #"^\[([a-zA-Z]+);;(\d+);([^;]*);;\]$"#
        return trimmed.range(of: pattern, options: .regularExpression) != nil
    }

    private static func splitNormalizedLines(_ text: String) -> [String] {
        var normalized = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        while normalized.hasSuffix("\n") {
            normalized.removeLast()
        }
        if normalized.isEmpty {
            return []
        }
        return normalized.components(separatedBy: "\n")
    }

    static func cleanDomainLines(_ text: String) -> String {
        let lines = splitNormalizedLines(text)
        let cleaned: [String] = lines.map { rawLine in
            let trimmed = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty || trimmed.hasPrefix("#") {
                return trimmed
            }
            let commentSplit = trimmed.components(separatedBy: " #")
            let body = commentSplit[0].trimmingCharacters(in: .whitespacesAndNewlines)
            let commentSuffix = commentSplit.count > 1 ? " #" + commentSplit.dropFirst().joined(separator: " #") : ""

            if isValidIPv4CIDR(body) || isValidIPv6CIDR(body) {
                return body + commentSuffix
            }

            var candidate = body
            if let schemeRange = candidate.range(of: "://") {
                candidate = String(candidate[schemeRange.upperBound...])
                    .trimmingCharacters(in: .whitespacesAndNewlines)
            }

            if isValidIPv4CIDR(candidate) || isValidIPv6CIDR(candidate) {
                return candidate + commentSuffix
            }

            if let queryOrFragIndex = candidate.firstIndex(where: { $0 == "?" || $0 == "#" }) {
                candidate = String(candidate[..<queryOrFragIndex])
            }

            if isValidIPv4CIDR(candidate) || isValidIPv6CIDR(candidate) {
                return candidate + commentSuffix
            }

            if let slashIndex = candidate.firstIndex(of: "/") {
                let prefixCandidate = String(candidate[..<slashIndex]).trimmingCharacters(in: .whitespacesAndNewlines)
                let afterSlash = String(candidate[candidate.index(after: slashIndex)...])
                let maskDigits = afterSlash.prefix(while: \.isNumber)
                if !maskDigits.isEmpty {
                    let potentialCIDR = "\(prefixCandidate)/\(maskDigits)"
                    if isValidIPv4CIDR(potentialCIDR) || isValidIPv6CIDR(potentialCIDR) {
                        return potentialCIDR + commentSuffix
                    }
                }
                candidate = prefixCandidate
            }

            if candidate.hasPrefix("["),
               let closeBracket = candidate.firstIndex(of: "]") {
                let inner = String(candidate[candidate.index(after: candidate.startIndex)..<closeBracket])
                if isValidIPv6(inner) {
                    candidate = inner
                }
            } else if !candidate.contains("[") && candidate.filter({ $0 == ":" }).count == 1,
                      let colonIndex = candidate.lastIndex(of: ":") {
                candidate = String(candidate[..<colonIndex])
            }
            return candidate + commentSuffix
        }
        return cleaned.joined(separator: "\n")
    }

    static func validateContentProtectionDomains(_ text: String) -> (entries: [String], error: String?) {
        let lines = splitNormalizedLines(text)
        if lines.count > maxDomainLines {
            return ([], "域名/IP 黑名单最多支持 \(maxDomainLines) 行（当前 \(lines.count) 行）。")
        }

        let forbiddenIPs: Set<String> = ["0.0.0.0", "255.255.255.255", "127.0.0.1"]
        var entries: [String] = []

        for (index, rawLine) in lines.enumerated() {
            let trimmed = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { continue }
            if trimmed.hasPrefix("#") {
                entries.append(trimmed)
                continue
            }

            let candidate = trimmed.components(separatedBy: " #")[0].trimmingCharacters(in: .whitespacesAndNewlines)
            if candidate.isEmpty { continue }

            let valid: Bool
            if isValidIPv4(candidate) {
                if forbiddenIPs.contains(candidate) {
                    return ([], "第 \(index + 1) 行包含受保护的特殊 IP：\(candidate)。")
                }
                valid = true
            } else if isValidIPv4CIDR(candidate) || isValidIPv6(candidate) || isValidIPv6CIDR(candidate) || isValidDomain(candidate) {
                valid = true
            } else {
                valid = false
            }

            guard valid else {
                return ([], "第 \(index + 1) 行格式无效：\(candidate)。仅支持域名、IPv4/IPv6 或 CIDR。")
            }
            entries.append(trimmed)
        }

        return (entries, nil)
    }

    static func validateParentalBlacklist(_ text: String) -> (entries: [String], error: String?) {
        let lines = splitNormalizedLines(text)
        if lines.count > maxDomainLines {
            return ([], "黑名单规则最多支持 \(maxDomainLines) 行（当前 \(lines.count) 行）。")
        }

        var entries: [String] = []
        for (index, rawLine) in lines.enumerated() {
            let trimmed = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { continue }
            if trimmed.hasPrefix("#") {
                entries.append(trimmed)
                continue
            }

            let candidate = trimmed.components(separatedBy: " #")[0].trimmingCharacters(in: .whitespacesAndNewlines)
            if candidate.isEmpty { continue }

            if isValidIPv4(candidate) || isValidIPv4CIDR(candidate) || isValidIPv6(candidate) || isValidIPv6CIDR(candidate) {
                return ([], "第 \(index + 1) 行不允许使用 IP 或 CIDR (\(candidate))，家长控制仅支持域名或 [proto;;port;keyword;;] 规则。")
            }

            guard isValidDomain(candidate) || isValidParentalProtocolRule(candidate) else {
                return ([], "第 \(index + 1) 行格式无效：\(candidate)。请填写域名或 [tcp;;443;keyword;;] 格式。")
            }
            entries.append(trimmed)
        }

        return (entries, nil)
    }

    static func isValidScheduleTime(_ raw: String) -> Bool {
        let pattern = #"^([01]\d|2[0-3]):[0-5]\d$"#
        return raw.range(of: pattern, options: .regularExpression) != nil
    }

    static func validateParentalSchedules(
        schedulesEnabled: Bool,
        schedules: [ParentalScheduleEntry]
    ) -> String? {
        guard schedulesEnabled else { return nil }
        for entry in schedules {
            if !isValidScheduleTime(entry.begin) || !isValidScheduleTime(entry.end) {
                return "\(entry.weekTitle)的时段格式无效（\(entry.begin) - \(entry.end)），请使用 24 小时制 HH:mm（00:00 ~ 23:59）。"
            }
        }
        return nil
    }

    static func validateParentalGroupName(_ name: String) -> String? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return "分组名称不能为空。"
        }
        if trimmed.utf8.count > maxParentalGroupNameUTF8Bytes {
            return "分组名称长度不能超过 \(maxParentalGroupNameUTF8Bytes) 个字节（当前 \(trimmed.utf8.count) 字节）。"
        }
        return nil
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
        case .computer: return "台式电脑"
        case .phone: return "手机"
        case .pad: return "平板电脑"
        case .camera: return "摄像头"
        case .watch: return "智能手表"
        case .laptop: return "笔记本电脑"
        case .printer: return "打印机"
        case .sound: return "智能音箱"
        case .television: return "电视"
        case .smartappliances: return "智能家居"
        case .games: return "游戏主机"
        case .gateway: return "网关/路由器"
        case .nas: return "NAS 存储"
        case .server: return "服务器"
        case .switch: return "交换机"
        case .unknown: return "默认设备"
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
            return ClientLinkDescriptor(type: type, iconKey: "lan", label: "有线以太网", systemImage: "cable.connector", isGuestOrIoT: isGuestOrIoT)
        case 3:
            return ClientLinkDescriptor(type: type, iconKey: "guest-wifi\(mloSuffix)-2g", label: "2.4 GHz 访客 Wi-Fi", systemImage: "wifi.circle", isGuestOrIoT: isGuestOrIoT)
        case 4:
            return ClientLinkDescriptor(type: type, iconKey: "guest-wifi\(mloSuffix)-5g", label: "5 GHz 访客 Wi-Fi", systemImage: "wifi.circle", isGuestOrIoT: isGuestOrIoT)
        case 7:
            return ClientLinkDescriptor(type: type, iconKey: "edgerouter", label: "EdgeRouter", systemImage: "point.3.connected.trianglepath.dotted", isGuestOrIoT: isGuestOrIoT)
        case 8:
            return ClientLinkDescriptor(type: type, iconKey: "ovpn-tap", label: "OpenVPN TAP", systemImage: "lock.shield", isGuestOrIoT: isGuestOrIoT)
        case 9:
            return ClientLinkDescriptor(type: type, iconKey: "wifi-mlo", label: "MLO Wi-Fi", systemImage: "wifi", isGuestOrIoT: isGuestOrIoT)
        case 10:
            return ClientLinkDescriptor(type: type, iconKey: "guest-wifi-mlo", label: "MLO 访客 Wi-Fi", systemImage: "wifi.circle", isGuestOrIoT: isGuestOrIoT)
        case 11:
            return ClientLinkDescriptor(type: type, iconKey: "wifi\(mloSuffix)-6g", label: "6 GHz Wi-Fi", systemImage: "wifi", isGuestOrIoT: isGuestOrIoT)
        case 12:
            return ClientLinkDescriptor(type: type, iconKey: "guest-wifi\(mloSuffix)-6g", label: "6 GHz 访客 Wi-Fi", systemImage: "wifi.circle", isGuestOrIoT: isGuestOrIoT)
        case 13:
            return ClientLinkDescriptor(type: type, iconKey: "USB", label: "USB 网络共享", systemImage: "cable.connector.horizontal", isGuestOrIoT: isGuestOrIoT)
        case 15:
            return ClientLinkDescriptor(type: type, iconKey: "wifi-iot-2g", label: "2.4 GHz IoT Wi-Fi", systemImage: "sensor.tag.radiowaves.forward", isGuestOrIoT: isGuestOrIoT)
        case 16:
            return ClientLinkDescriptor(type: type, iconKey: "wifi-iot-5g", label: "5 GHz IoT Wi-Fi", systemImage: "sensor.tag.radiowaves.forward", isGuestOrIoT: isGuestOrIoT)
        case 17:
            return ClientLinkDescriptor(type: type, iconKey: "lan-guest", label: "访客 VLAN", systemImage: "cable.connector", isGuestOrIoT: isGuestOrIoT)
        case 18:
            return ClientLinkDescriptor(type: type, iconKey: "lan-iot", label: "IoT VLAN", systemImage: "cable.connector", isGuestOrIoT: isGuestOrIoT)
        case 19:
            return ClientLinkDescriptor(type: type, iconKey: "lan-customize", label: "自定义 VLAN", systemImage: "cable.connector", isGuestOrIoT: isGuestOrIoT)
        case 20:
            return ClientLinkDescriptor(type: type, iconKey: "wifi-s1g", label: "HaLow (S1G)", systemImage: "antenna.radiowaves.left.and.right", isGuestOrIoT: isGuestOrIoT)
        default:
            return ClientLinkDescriptor(type: type, iconKey: "unknown", label: "未知连接 (\(type))", systemImage: "network", isGuestOrIoT: isGuestOrIoT)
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
        case .onlineTime: return "连接时间"
        case .name: return "设备名称"
        case .ip: return "IP 地址"
        case .tx: return "上传速度"
        case .rx: return "下载速度"
        case .lanGuest: return "所属网络"
        }
    }
}

enum ClientSortOrder: String, CaseIterable, Identifiable, Sendable {
    case ascending
    case descending

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ascending: return "升序"
        case .descending: return "降序"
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
        return trimmedName.isEmpty ? "未知设备" : trimmedName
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

// MARK: - F2.8 DPI Base Service & App Catalog (`dpi.*`)

enum DPIServiceType: String, CaseIterable, Identifiable, Sendable {
    case flowStatistics = "flow-statistics"
    case contentProtection = "content-protection"
    case qos = "qos"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .flowStatistics: return "数据统计"
        case .contentProtection: return "内容过滤"
        case .qos: return "QoS"
        }
    }
}

struct DPIEnableBaseServiceParams: Encodable, Equatable, Sendable {
    let enable: Bool
    let service: String
}

struct DPIEnableBaseServiceResponse: Decodable, Equatable, Sendable {
    let status: ClientsFlexibleInt

    init(status: ClientsFlexibleInt = ClientsFlexibleInt(0)) {
        self.status = status
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        status = (try? c.decode(ClientsFlexibleInt.self, forKey: .status)) ?? ClientsFlexibleInt(0)
    }

    private enum CodingKeys: String, CodingKey {
        case status
    }
}

struct DPIStatsResponse: Decodable, Equatable, Sendable {
    let qos: FlexibleInt64
    let contentProtectionAll: FlexibleInt64
    let trafficDay: FlexibleInt64
    let contentProtectionDay: FlexibleInt64

    enum CodingKeys: String, CodingKey {
        case qos
        case contentProtectionAll = "content_protection_all"
        case trafficDay = "traffic_day"
        case contentProtectionDay = "content_protection_day"
    }

    init(
        qos: FlexibleInt64 = 0,
        contentProtectionAll: FlexibleInt64 = 0,
        trafficDay: FlexibleInt64 = 0,
        contentProtectionDay: FlexibleInt64 = 0
    ) {
        self.qos = qos
        self.contentProtectionAll = contentProtectionAll
        self.trafficDay = trafficDay
        self.contentProtectionDay = contentProtectionDay
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        qos = c.decodeLossyFlexibleInt64(forKey: .qos, default: 0)
        contentProtectionAll = c.decodeLossyFlexibleInt64(forKey: .contentProtectionAll, default: 0)
        trafficDay = c.decodeLossyFlexibleInt64(forKey: .trafficDay, default: 0)
        contentProtectionDay = c.decodeLossyFlexibleInt64(forKey: .contentProtectionDay, default: 0)
    }
}

struct DPIAppItem: Codable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { name }

    let name: String
    let label: String
    let icon: String?

    init(name: String, label: String? = nil, icon: String? = nil) {
        self.name = name
        self.label = label ?? name
        self.icon = icon
    }

    init(from decoder: Decoder) throws {
        if let single = try? decoder.singleValueContainer(),
           let str = try? single.decode(String.self) {
            self.name = str
            self.label = str
            self.icon = nil
            return
        }
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let decodedName = (try? c.decode(String.self, forKey: .name)) ?? ""
        self.name = decodedName
        let decodedLabel = try? c.decodeIfPresent(String.self, forKey: .label)
        self.label = (decodedLabel?.isEmpty == false ? decodedLabel : nil) ?? decodedName
        self.icon = try? c.decodeIfPresent(String.self, forKey: .icon)
    }

    private enum CodingKeys: String, CodingKey {
        case name, label, icon
    }
}

struct DPIAppCategory: Decodable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { categoryName }

    let categoryName: String
    let apps: [DPIAppItem]

    enum CodingKeys: String, CodingKey {
        case categoryName = "category_name"
        case apps
    }

    init(categoryName: String, apps: [DPIAppItem] = []) {
        self.categoryName = categoryName
        self.apps = apps
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        categoryName = (try? c.decode(String.self, forKey: .categoryName)) ?? ""
        apps = (try? c.decodeIfPresent([DPIAppItem].self, forKey: .apps)) ?? []
    }

    var isStandaloneCategory: Bool {
        apps.isEmpty
    }

    var displayTitle: String {
        Self.localizedTitle(for: categoryName)
    }

    static func localizedTitle(for key: String) -> String {
        switch key.lowercased() {
        case "adult", "sexual_content": return "成人内容"
        case "gambling": return "赌博网站"
        case "malware", "malicious_content": return "恶意软件与钓鱼"
        case "education": return "教育学习"
        case "meeting": return "在线会议"
        case "work": return "办公协作"
        case "webpage": return "网页浏览"
        case "game": return "游戏娱乐"
        case "social_entertainment": return "社交与影音"
        case "shopping": return "网上购物"
        case "advertisement": return "广告追踪"
        case "other": return "其他应用"
        default: return key
        }
    }
}

// MARK: - F2.8 Flow Statistics (`flow_statistics.*`)

enum FlowTimeframe: String, CaseIterable, Identifiable, Codable, Sendable {
    case hour
    case day
    case week

    var id: String { rawValue }

    var title: String {
        switch self {
        case .hour: return "最近 1 小时"
        case .day: return "最近 24 小时"
        case .week: return "最近 7 天"
        }
    }
}

struct FlowStatisticsRuleResponse: Decodable, Equatable, Sendable {
    let enable: Bool
    let type: String
    let time: String

    init(enable: Bool = false, type: String = "app", time: String = "day") {
        self.enable = enable
        self.type = type
        self.time = time
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enable = c.decodeFlexibleBoolValue(forKey: .enable, default: false)
        type = (try? c.decodeIfPresent(String.self, forKey: .type)) ?? "app"
        time = (try? c.decodeIfPresent(String.self, forKey: .time)) ?? "day"
    }

    private enum CodingKeys: String, CodingKey {
        case enable, type, time
    }

    var timeframe: FlowTimeframe {
        FlowTimeframe(rawValue: time.lowercased()) ?? .day
    }
}

struct FlowStatisticsSearchParams: Encodable, Equatable, Sendable {
    let searchClient: String?

    enum CodingKeys: String, CodingKey {
        case searchClient = "search_client"
    }
}

struct FlowStatisticsSetRuleParams: Encodable, Equatable, Sendable {
    let enable: Bool
    let time: String
    let type: String
}

struct FlowTopAppsParams: Encodable, Equatable, Sendable {
    let top: String
    let searchClient: String?

    enum CodingKeys: String, CodingKey {
        case top
        case searchClient = "search_client"
    }
}

struct FlowAppDetailParams: Encodable, Equatable, Sendable {
    let applicationID: ClientsFlexibleID
    let applicationName: String
    let searchClient: String?

    enum CodingKeys: String, CodingKey {
        case applicationID = "application_id"
        case applicationName = "application_name"
        case searchClient = "search_client"
    }
}

struct FlowTimeSeriesPoint: Decodable, Equatable, Hashable, Identifiable, Sendable {
    var id: Int64 { startTime.value }

    let startTime: FlexibleInt64
    let endTime: FlexibleInt64?
    let total: FlexibleInt64
    let download: FlexibleInt64?
    let upload: FlexibleInt64?

    enum CodingKeys: String, CodingKey {
        case startTime = "start_time"
        case endTime = "end_time"
        case total
        case download
        case upload
    }

    init(
        startTime: FlexibleInt64,
        endTime: FlexibleInt64? = nil,
        total: FlexibleInt64 = 0,
        download: FlexibleInt64? = nil,
        upload: FlexibleInt64? = nil
    ) {
        self.startTime = startTime
        self.endTime = endTime
        self.total = total
        self.download = download
        self.upload = upload
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        startTime = c.decodeLossyFlexibleInt64(forKey: .startTime, default: 0)
        endTime = c.decodeLossyOptionalFlexibleInt64(forKey: .endTime)
        total = c.decodeLossyFlexibleInt64(forKey: .total, default: 0)
        download = c.decodeLossyOptionalFlexibleInt64(forKey: .download)
        upload = c.decodeLossyOptionalFlexibleInt64(forKey: .upload)
    }
}

struct FlowClientTrafficItem: Decodable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { mac.isEmpty ? hostname : mac }

    let mac: String
    let hostname: String
    let download: FlexibleInt64
    let upload: FlexibleInt64
    let total: FlexibleInt64
    let lastActiveTime: Int64?

    enum CodingKeys: String, CodingKey {
        case mac
        case macAddress = "mac_address"
        case hostname
        case name
        case deviceName = "device_name"
        case download
        case totalDownload = "total_download"
        case upload
        case totalUpload = "total_upload"
        case total
        case lastActiveTime = "last_active_time"
    }

    init(
        mac: String = "",
        hostname: String = "",
        download: FlexibleInt64 = 0,
        upload: FlexibleInt64 = 0,
        total: FlexibleInt64? = nil,
        lastActiveTime: Int64? = nil
    ) {
        self.mac = mac
        self.hostname = hostname
        self.download = download
        self.upload = upload
        self.total = total ?? FlexibleInt64(download.value + upload.value)
        self.lastActiveTime = lastActiveTime
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let rawMac = (try? c.decodeIfPresent(String.self, forKey: .mac))
            ?? (try? c.decodeIfPresent(String.self, forKey: .macAddress))
            ?? ""
        let rawName = (try? c.decodeIfPresent(String.self, forKey: .hostname))
            ?? (try? c.decodeIfPresent(String.self, forKey: .name))
            ?? (try? c.decodeIfPresent(String.self, forKey: .deviceName))
            ?? ""
        let dl = c.decodeLossyOptionalFlexibleInt64(forKey: .download)
            ?? c.decodeLossyFlexibleInt64(forKey: .totalDownload, default: 0)
        let ul = c.decodeLossyOptionalFlexibleInt64(forKey: .upload)
            ?? c.decodeLossyFlexibleInt64(forKey: .totalUpload, default: 0)
        let tot = c.decodeLossyOptionalFlexibleInt64(forKey: .total)
            ?? FlexibleInt64(dl.value + ul.value)

        self.mac = ClientsValidation.normalizeMAC(rawMac) ?? rawMac.uppercased()
        self.hostname = rawName
        self.download = dl
        self.upload = ul
        self.total = tot
        self.lastActiveTime = c.decodeLossyOptionalFlexibleInt64(forKey: .lastActiveTime)?.value
    }

    func withMACKey(_ key: String) -> FlowClientTrafficItem {
        let resolvedMac = mac.isEmpty ? (ClientsValidation.normalizeMAC(key) ?? key.uppercased()) : mac
        return FlowClientTrafficItem(
            mac: resolvedMac,
            hostname: hostname,
            download: download,
            upload: upload,
            total: total,
            lastActiveTime: lastActiveTime
        )
    }

    fileprivate static func decodeClientsList<K: CodingKey>(
        from container: KeyedDecodingContainer<K>,
        keys: [K]
    ) -> [FlowClientTrafficItem] {
        for key in keys {
            guard container.contains(key) else { continue }
            if let array = try? container.decodeIfPresent([FlowClientTrafficItem].self, forKey: key), !array.isEmpty {
                return array
            }
            if let dict = try? container.decodeIfPresent([String: FlowClientTrafficItem].self, forKey: key), !dict.isEmpty {
                return dict.map { $0.value.withMACKey($0.key) }
                    .sorted { $0.total.value > $1.total.value }
            }
        }
        return []
    }
}

struct TopAppEntry: Decodable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { "\(applicationID.stringValue)-\(applicationName)" }

    let applicationID: ClientsFlexibleID
    let applicationName: String
    let label: String
    let total: FlexibleInt64
    let download: FlexibleInt64
    let upload: FlexibleInt64
    let timeSeries: [FlowTimeSeriesPoint]
    let clients: [FlowClientTrafficItem]

    enum CodingKeys: String, CodingKey {
        case applicationID = "application_id"
        case applicationName = "application_name"
        case label
        case total
        case download
        case upload
        case timeSeries = "time_series"
        case macAddresses = "mac_addresses"
        case clients
        case macList
        case devices
    }

    init(
        applicationID: ClientsFlexibleID,
        applicationName: String,
        label: String,
        total: FlexibleInt64 = 0,
        download: FlexibleInt64 = 0,
        upload: FlexibleInt64 = 0,
        timeSeries: [FlowTimeSeriesPoint] = [],
        clients: [FlowClientTrafficItem] = []
    ) {
        self.applicationID = applicationID
        self.applicationName = applicationName
        self.label = label
        self.total = total
        self.download = download
        self.upload = upload
        self.timeSeries = timeSeries
        self.clients = clients
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        applicationID = (try? c.decode(ClientsFlexibleID.self, forKey: .applicationID)) ?? ClientsFlexibleID("0")
        let appName = (try? c.decodeIfPresent(String.self, forKey: .applicationName)) ?? ""
        applicationName = appName
        let rawLabel = try? c.decodeIfPresent(String.self, forKey: .label)
        label = (rawLabel?.isEmpty == false ? rawLabel : nil) ?? appName
        let series = (try? c.decodeIfPresent([FlowTimeSeriesPoint].self, forKey: .timeSeries)) ?? []
        timeSeries = series
        let seriesSum = series.reduce(Int64(0)) { $0 + $1.total.value }
        total = c.decodeLossyOptionalFlexibleInt64(forKey: .total) ?? FlexibleInt64(seriesSum)
        download = c.decodeLossyFlexibleInt64(forKey: .download, default: 0)
        upload = c.decodeLossyFlexibleInt64(forKey: .upload, default: 0)
        clients = FlowClientTrafficItem.decodeClientsList(
            from: c,
            keys: [.macAddresses, .clients, .macList, .devices]
        )
    }
}

struct TopAppOthers: Decodable, Equatable, Sendable {
    let download: FlexibleInt64
    let upload: FlexibleInt64
    let total: FlexibleInt64
    let clients: [FlowClientTrafficItem]

    enum CodingKeys: String, CodingKey {
        case download, upload, total
        case macAddresses = "mac_addresses"
        case clients, macList, devices
    }

    init(
        download: FlexibleInt64 = 0,
        upload: FlexibleInt64 = 0,
        total: FlexibleInt64 = 0,
        clients: [FlowClientTrafficItem] = []
    ) {
        self.download = download
        self.upload = upload
        self.total = total
        self.clients = clients
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        download = c.decodeLossyFlexibleInt64(forKey: .download, default: 0)
        upload = c.decodeLossyFlexibleInt64(forKey: .upload, default: 0)
        total = c.decodeLossyOptionalFlexibleInt64(forKey: .total) ?? FlexibleInt64(download.value + upload.value)
        clients = FlowClientTrafficItem.decodeClientsList(
            from: c,
            keys: [.macAddresses, .clients, .macList, .devices]
        )
    }
}

struct TopAppFlowStatsResponse: Decodable, Equatable, Sendable {
    let maxBytes: FlexibleInt64
    let topApps: [TopAppEntry]
    let others: TopAppOthers?

    enum CodingKeys: String, CodingKey {
        case maxBytes = "max_bytes"
        case topApps = "top_apps"
        case others
    }

    init(
        maxBytes: FlexibleInt64 = 0,
        topApps: [TopAppEntry] = [],
        others: TopAppOthers? = nil
    ) {
        self.maxBytes = maxBytes
        self.topApps = topApps
        self.others = others
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        maxBytes = c.decodeLossyFlexibleInt64(forKey: .maxBytes, default: 0)
        topApps = (try? c.decodeIfPresent([TopAppEntry].self, forKey: .topApps)) ?? []
        others = try? c.decodeIfPresent(EmptyArrayOrObject<TopAppOthers>.self, forKey: .others)?.value
    }
}

struct FlowAppEntry: Decodable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { "\(applicationID.stringValue)-\(applicationName)" }

    let applicationID: ClientsFlexibleID
    let applicationName: String
    let label: String
    let icon: String?
    let download: FlexibleInt64
    let upload: FlexibleInt64
    let total: FlexibleInt64
    let lastClient: String?
    let totalClient: Int?

    enum CodingKeys: String, CodingKey {
        case applicationID = "application_id"
        case applicationName = "application_name"
        case label
        case icon
        case download
        case upload
        case total
        case lastClient = "last_client"
        case totalClient = "total_client"
    }

    init(
        applicationID: ClientsFlexibleID,
        applicationName: String,
        label: String,
        icon: String? = nil,
        download: FlexibleInt64 = 0,
        upload: FlexibleInt64 = 0,
        total: FlexibleInt64 = 0,
        lastClient: String? = nil,
        totalClient: Int? = nil
    ) {
        self.applicationID = applicationID
        self.applicationName = applicationName
        self.label = label
        self.icon = icon
        self.download = download
        self.upload = upload
        self.total = total
        self.lastClient = lastClient
        self.totalClient = totalClient
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        applicationID = (try? c.decode(ClientsFlexibleID.self, forKey: .applicationID)) ?? ClientsFlexibleID("0")
        let appName = (try? c.decodeIfPresent(String.self, forKey: .applicationName)) ?? ""
        applicationName = appName
        let rawLabel = try? c.decodeIfPresent(String.self, forKey: .label)
        label = (rawLabel?.isEmpty == false ? rawLabel : nil) ?? appName
        icon = try? c.decodeIfPresent(String.self, forKey: .icon)
        download = c.decodeLossyFlexibleInt64(forKey: .download, default: 0)
        upload = c.decodeLossyFlexibleInt64(forKey: .upload, default: 0)
        total = c.decodeLossyFlexibleInt64(forKey: .total, default: 0)
        lastClient = try? c.decodeIfPresent(String.self, forKey: .lastClient)
        totalClient = c.decodeLossyOptionalInt(forKey: .totalClient)
    }

    var isTotalRow: Bool {
        applicationID.stringValue == "-1" || applicationName == "all_traffic"
    }

    var isUnclassifiedOrTotal: Bool {
        applicationID.stringValue == "0" || applicationID.stringValue == "-1" || applicationName == "unclassified" || isTotalRow
    }

    var displayLastClient: String {
        if isTotalRow { return "/" }
        guard let lastClient, !lastClient.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return "未知设备"
        }
        return lastClient
    }

    var displayTotalClient: String {
        if isTotalRow { return "/" }
        guard let totalClient else { return "0" }
        return "\(totalClient)"
    }
}

struct FlowStatsResponse: Decodable, Equatable, Sendable {
    let applications: [FlowAppEntry]

    init(applications: [FlowAppEntry] = []) {
        self.applications = applications
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        applications = (try? c.decodeIfPresent([FlowAppEntry].self, forKey: .applications)) ?? []
    }

    private enum CodingKeys: String, CodingKey {
        case applications
    }
}

struct AppFlowDetailResponse: Decodable, Equatable, Sendable {
    let applicationID: ClientsFlexibleID
    let applicationName: String
    let label: String
    let desc: String?
    let logo: String?
    let url: String?
    let applicationBlock: Bool
    let maxBytes: FlexibleInt64
    let totalDownload: FlexibleInt64
    let totalUpload: FlexibleInt64
    let timeSeries: [FlowTimeSeriesPoint]
    let clients: [FlowClientTrafficItem]

    enum CodingKeys: String, CodingKey {
        case applicationID = "application_id"
        case applicationName = "application_name"
        case label
        case desc
        case logo
        case url
        case applicationBlock = "application_block"
        case maxBytes = "max_bytes"
        case totalDownload = "total_download"
        case totalUpload = "total_upload"
        case timeSeries = "time_series"
        case macAddresses = "mac_addresses"
        case clients
        case macList
        case devices
    }

    init(
        applicationID: ClientsFlexibleID,
        applicationName: String,
        label: String? = nil,
        desc: String? = nil,
        logo: String? = nil,
        url: String? = nil,
        applicationBlock: Bool = false,
        maxBytes: FlexibleInt64 = 0,
        totalDownload: FlexibleInt64 = 0,
        totalUpload: FlexibleInt64 = 0,
        timeSeries: [FlowTimeSeriesPoint] = [],
        clients: [FlowClientTrafficItem] = []
    ) {
        self.applicationID = applicationID
        self.applicationName = applicationName
        self.label = label ?? applicationName
        self.desc = desc
        self.logo = logo
        self.url = url
        self.applicationBlock = applicationBlock
        self.maxBytes = maxBytes
        self.totalDownload = totalDownload
        self.totalUpload = totalUpload
        self.timeSeries = timeSeries
        self.clients = clients
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        applicationID = (try? c.decode(ClientsFlexibleID.self, forKey: .applicationID)) ?? ClientsFlexibleID("0")
        let appName = (try? c.decodeIfPresent(String.self, forKey: .applicationName)) ?? ""
        applicationName = appName
        let rawLabel = try? c.decodeIfPresent(String.self, forKey: .label)
        label = (rawLabel?.isEmpty == false ? rawLabel : nil) ?? appName
        desc = try? c.decodeIfPresent(String.self, forKey: .desc)
        logo = try? c.decodeIfPresent(String.self, forKey: .logo)
        url = try? c.decodeIfPresent(String.self, forKey: .url)
        applicationBlock = c.decodeFlexibleBoolValue(forKey: .applicationBlock, default: false)
        maxBytes = c.decodeLossyFlexibleInt64(forKey: .maxBytes, default: 0)
        totalDownload = c.decodeLossyFlexibleInt64(forKey: .totalDownload, default: 0)
        totalUpload = c.decodeLossyFlexibleInt64(forKey: .totalUpload, default: 0)
        timeSeries = (try? c.decodeIfPresent([FlowTimeSeriesPoint].self, forKey: .timeSeries)) ?? []
        clients = FlowClientTrafficItem.decodeClientsList(
            from: c,
            keys: [.macAddresses, .clients, .macList, .devices]
        )
    }
}

struct ModAppContentProtectionParams: Encodable, Equatable, Sendable {
    let action: String
    let app: String
}

// MARK: - F2.8 Content Protection (`dpi.*content_protection`)

struct ContentProtectionConfigResponse: Decodable, Equatable, Sendable {
    let enable: Bool
    let categoryList: [String]
    let appList: [DPIAppItem]
    let domainList: [String]

    enum CodingKeys: String, CodingKey {
        case enable
        case categoryList = "category_list"
        case appList = "app_list"
        case domainList = "domain_list"
    }

    init(
        enable: Bool = false,
        categoryList: [String] = [],
        appList: [DPIAppItem] = [],
        domainList: [String] = []
    ) {
        self.enable = enable
        self.categoryList = categoryList
        self.appList = appList
        self.domainList = domainList
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enable = c.decodeFlexibleBoolValue(forKey: .enable, default: false)
        categoryList = (try? c.decodeIfPresent([String].self, forKey: .categoryList)) ?? []
        appList = (try? c.decodeIfPresent([DPIAppItem].self, forKey: .appList)) ?? []
        domainList = (try? c.decodeIfPresent([String].self, forKey: .domainList)) ?? []
    }
}

struct SetContentProtectionParams: Encodable, Equatable, Sendable {
    let enable: Bool
    let appList: [String]
    let categoryList: [String]
    let domainList: [String]

    enum CodingKeys: String, CodingKey {
        case enable
        case appList = "app_list"
        case categoryList = "category_list"
        case domainList = "domain_list"
    }
}

// MARK: - F2.8 Parental Control (`parental-control.*`)

enum ParentalScheduleMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case everyday
    case customize

    var id: String { rawValue }

    var title: String {
        switch self {
        case .everyday: return "每天"
        case .customize: return "自定义星期"
        }
    }
}

struct ParentalScheduleEntry: Codable, Equatable, Hashable, Identifiable, Sendable {
    var id: Int { week }

    var week: Int
    var enabled: Bool
    var begin: String
    var end: String

    init(week: Int, enabled: Bool = true, begin: String = "22:00", end: String = "07:00") {
        self.week = week
        self.enabled = enabled
        self.begin = begin
        self.end = end
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        week = c.decodeLossyInt(forKey: .week, default: 0)
        enabled = c.decodeFlexibleBoolValue(forKey: .enabled, default: false)
        begin = (try? c.decodeIfPresent(String.self, forKey: .begin)) ?? "22:00"
        end = (try? c.decodeIfPresent(String.self, forKey: .end)) ?? "07:00"
    }

    private enum CodingKeys: String, CodingKey {
        case week, enabled, begin, end
    }

    var isOvernight: Bool {
        begin >= end
    }

    var weekTitle: String {
        Self.weekdayLabel(for: week)
    }

    static let customWeekdayOrder: [Int] = [7, 1, 2, 3, 4, 5, 6]

    static func defaultEverydaySchedules() -> [ParentalScheduleEntry] {
        [ParentalScheduleEntry(week: 0, enabled: true, begin: "22:00", end: "07:00")]
    }

    static func defaultCustomSchedules() -> [ParentalScheduleEntry] {
        customWeekdayOrder.map { day in
            ParentalScheduleEntry(week: day, enabled: false, begin: "22:00", end: "07:00")
        }
    }

    static func weekdayLabel(for week: Int) -> String {
        switch week {
        case 0: return "每天"
        case 1: return "周一"
        case 2: return "周二"
        case 3: return "周三"
        case 4: return "周四"
        case 5: return "周五"
        case 6: return "周六"
        case 7: return "周日"
        default: return "星期 \(week)"
        }
    }
}

struct ParentalControlGroup: Codable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { groupID.stringValue }

    let groupID: ClientsFlexibleID
    let name: String
    let enabled: Bool
    let macs: [String]
    let apps: [String]
    let blacklist: [String]
    let category: [String]
    let schedulesEnabled: Bool
    let schedulesDays: String
    let schedules: [ParentalScheduleEntry]

    enum CodingKeys: String, CodingKey {
        case groupID = "id"
        case name
        case enabled
        case macs
        case apps
        case blacklist
        case category
        case schedulesEnabled = "schedules_enabled"
        case schedulesDays = "schedules_days"
        case schedules
    }

    init(
        groupID: ClientsFlexibleID,
        name: String,
        enabled: Bool = true,
        macs: [String] = [],
        apps: [String] = [],
        blacklist: [String] = [],
        category: [String] = [],
        schedulesEnabled: Bool = false,
        schedulesDays: String = "everyday",
        schedules: [ParentalScheduleEntry] = ParentalScheduleEntry.defaultEverydaySchedules()
    ) {
        self.groupID = groupID
        self.name = name
        self.enabled = enabled
        self.macs = macs
        self.apps = apps
        self.blacklist = blacklist
        self.category = category
        self.schedulesEnabled = schedulesEnabled
        self.schedulesDays = schedulesDays
        self.schedules = schedules
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        groupID = (try? c.decode(ClientsFlexibleID.self, forKey: .groupID)) ?? ClientsFlexibleID("0")
        name = (try? c.decodeIfPresent(String.self, forKey: .name)) ?? ""
        enabled = c.decodeFlexibleBoolValue(forKey: .enabled, default: false)
        macs = ((try? c.decodeIfPresent([String].self, forKey: .macs)) ?? [])
            .compactMap { ClientsValidation.normalizeMAC($0) ?? ($0.isEmpty ? nil : $0.uppercased()) }
        apps = (try? c.decodeIfPresent([String].self, forKey: .apps)) ?? []
        blacklist = (try? c.decodeIfPresent([String].self, forKey: .blacklist)) ?? []
        category = (try? c.decodeIfPresent([String].self, forKey: .category)) ?? []
        schedulesEnabled = c.decodeFlexibleBoolValue(forKey: .schedulesEnabled, default: false)
        schedulesDays = (try? c.decodeIfPresent(String.self, forKey: .schedulesDays)) ?? "everyday"
        schedules = (try? c.decodeIfPresent([ParentalScheduleEntry].self, forKey: .schedules)) ?? []
    }

    var scheduleMode: ParentalScheduleMode {
        ParentalScheduleMode(rawValue: schedulesDays.lowercased()) ?? .everyday
    }
}

struct ParentalControlConfigResponse: Decodable, Equatable, Sendable {
    let enable: Bool
    let groups: [ParentalControlGroup]
    let isInitialized: Bool

    enum CodingKeys: String, CodingKey {
        case enable
        case groups
        case isInitialized = "init"
    }

    init(enable: Bool = false, groups: [ParentalControlGroup] = [], isInitialized: Bool = true) {
        self.enable = enable
        self.groups = groups
        self.isInitialized = isInitialized
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enable = c.decodeFlexibleBoolValue(forKey: .enable, default: false)
        groups = (try? c.decodeIfPresent([ParentalControlGroup].self, forKey: .groups)) ?? []
        isInitialized = c.decodeFlexibleBoolValue(forKey: .isInitialized, default: true)
    }
}

struct ParentalControlSetConfigParams: Encodable, Equatable, Sendable {
    let enable: Bool
}

struct ParentalControlAddGroupParams: Encodable, Equatable, Sendable {
    let name: String
    let enabled: Bool
    let macs: [String]
    let apps: [String]
    let blacklist: [String]
    let category: [String]
    let schedulesEnabled: Bool
    let schedulesDays: String
    let schedules: [ParentalScheduleEntry]

    enum CodingKeys: String, CodingKey {
        case name
        case enabled
        case macs
        case apps
        case blacklist
        case category
        case schedulesEnabled = "schedules_enabled"
        case schedulesDays = "schedules_days"
        case schedules
    }
}

struct ParentalControlSetGroupParams: Encodable, Equatable, Sendable {
    let id: ClientsFlexibleID
    let name: String
    let enabled: Bool
    let macs: [String]
    let apps: [String]
    let blacklist: [String]
    let category: [String]
    let schedulesEnabled: Bool
    let schedulesDays: String
    let schedules: [ParentalScheduleEntry]

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case enabled
        case macs
        case apps
        case blacklist
        case category
        case schedulesEnabled = "schedules_enabled"
        case schedulesDays = "schedules_days"
        case schedules
    }
}

struct ParentalControlToggleGroupParams: Encodable, Equatable, Sendable {
    let id: ClientsFlexibleID
    let enabled: Bool
}

struct ParentalControlRemoveGroupParams: Encodable, Equatable, Sendable {
    let id: ClientsFlexibleID
}
