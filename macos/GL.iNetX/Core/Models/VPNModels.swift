import Foundation

// MARK: - Reload Trigger & Shared Helpers

struct VPNReloadTrigger: Equatable, Sendable {
    let connectionState: ConnectionState
    let systemInfo: SystemInfoResponse?
}

struct VPNFlexibleInt: Codable, Equatable, Hashable, Sendable, ExpressibleByIntegerLiteral {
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
           let safe = Self.safeInt(from: doubleVal) {
            self.value = safe
            return
        }
        if let strVal = try? container.decode(String.self) {
            let trimmed = strVal.trimmingCharacters(in: .whitespacesAndNewlines)
            if let intVal = Int(trimmed) {
                self.value = intVal
                return
            }
            if let doubleVal = Double(trimmed),
               let safe = Self.safeInt(from: doubleVal) {
                self.value = safe
                return
            }
        }
        throw DecodingError.dataCorruptedError(in: container, debugDescription: "Expected Int or numeric value for VPNFlexibleInt")
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(value)
    }

    private static func safeInt(from doubleVal: Double) -> Int? {
        guard doubleVal.isFinite,
              doubleVal >= -9223372036854775808.0,
              doubleVal < 9223372036854775808.0
        else {
            return nil
        }
        return Int(exactly: Int64(doubleVal))
    }
}

enum VPNFlexibleID: Codable, Equatable, Hashable, Sendable {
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
        if let doubleVal = try? container.decode(Double.self),
           doubleVal.isFinite,
           doubleVal >= -9223372036854775808.0,
           doubleVal < 9223372036854775808.0,
           let exact = Int(exactly: Int64(doubleVal)) {
            self = .int(exact)
            return
        }
        if let strVal = try? container.decode(String.self) {
            self = .string(strVal)
            return
        }
        throw DecodingError.dataCorruptedError(in: container, debugDescription: "Expected Int or String for VPNFlexibleID")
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

extension KeyedDecodingContainer {
    func decodeVPNFlexibleBool(forKey key: Key, default defaultValue: Bool = false) -> Bool {
        (try? decodeIfPresent(FlexibleBool.self, forKey: key))?.value ?? defaultValue
    }

    func decodeVPNLossyInt(forKey key: Key) -> Int? {
        if let intVal = try? decodeIfPresent(Int.self, forKey: key) {
            return intVal
        }
        if let flexVal = try? decodeIfPresent(VPNFlexibleInt.self, forKey: key) {
            return flexVal.value
        }
        return nil
    }

    func decodeVPNLossyInt(forKey key: Key, default defaultValue: Int) -> Int {
        decodeVPNLossyInt(forKey: key) ?? defaultValue
    }

    func decodeVPNLossyString(forKey key: Key) -> String? {
        if let str = try? decodeIfPresent(String.self, forKey: key) {
            return str
        }
        if let intVal = try? decodeIfPresent(Int64.self, forKey: key) {
            return String(intVal)
        }
        return nil
    }
}

// MARK: - Formatting, Validation & WireGuard INI Parser

enum VPNValidation {
    static func validateTunnelName(_ rawName: String, existingNames: [String] = [], currentName: String? = nil) -> String? {
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return "隧道名称不能为空或仅包含空白字符。"
        }
        if trimmed.utf8.count > 64 {
            return "隧道名称长度不能超过 64 字节。"
        }
        if trimmed.hasPrefix(".") {
            return "隧道名称不能以点号（.）开头。"
        }
        if trimmed.contains("~") || trimmed.contains("..") {
            return "隧道名称不能包含 ~ 或 ..。"
        }
        let normalizedCurrent = currentName?.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed != normalizedCurrent && existingNames.contains(trimmed) {
            return "隧道名称“\(trimmed)”已存在，请使用其他名称。"
        }
        return nil
    }

    static func validateConfigName(_ rawName: String, existingNames: [String] = [], currentName: String? = nil) -> String? {
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return "配置名称不能为空或仅包含空白字符。"
        }
        if trimmed.utf8.count > 64 {
            return "配置名称长度不能超过 64 字节。"
        }
        if trimmed.hasPrefix(".") {
            return "配置名称不能以点号（.）开头。"
        }
        if trimmed.contains("~") || trimmed.contains("..") {
            return "配置名称不能包含 ~ 或 ..。"
        }
        let normalizedCurrent = currentName?.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed != normalizedCurrent && existingNames.contains(trimmed) {
            return "配置名称“\(trimmed)”已存在。"
        }
        return nil
    }

    static func validateGroupName(_ rawName: String, existingNames: [String] = [], currentName: String? = nil) -> String? {
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return "分组名称不能为空或仅包含空白字符。"
        }
        if trimmed.utf8.count > 64 {
            return "分组名称长度不能超过 64 字节。"
        }
        if trimmed.hasPrefix(".") {
            return "分组名称不能以点号（.）开头。"
        }
        if trimmed.contains("~") || trimmed.contains("..") {
            return "分组名称不能包含 ~ 或 ..。"
        }
        let normalizedCurrent = currentName?.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed != normalizedCurrent && existingNames.contains(trimmed) {
            return "分组名称“\(trimmed)”已存在。"
        }
        return nil
    }

    static func validateMTU(_ mtu: Int?, allowZero: Bool = true, min: Int = 68, max: Int = 65535) -> String? {
        guard let mtu else { return nil }
        if allowZero && mtu == 0 { return nil }
        if !(min...max).contains(mtu) {
            return allowZero
                ? "MTU 必须为 0（自动）或介于 \(min)...\(max) 之间。"
                : "MTU 必须介于 \(min)...\(max) 之间。"
        }
        return nil
    }

    static func parseIntField(_ text: String, defaultValue: Int, fieldName: String) -> (value: Int, error: String?) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return (defaultValue, nil)
        }
        guard let parsed = Int(trimmed) else {
            return (defaultValue, "\(fieldName) 必须为有效整数。")
        }
        return (parsed, nil)
    }

    static func parseOptionalIntField(_ text: String, fieldName: String) -> (value: Int?, error: String?) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return (nil, nil)
        }
        guard let parsed = Int(trimmed) else {
            return (nil, "\(fieldName) 必须为有效整数。")
        }
        return (parsed, nil)
    }

    static func sanitizeUploadFilename(_ filename: String) -> String {
        let rawComponent = filename
            .split(whereSeparator: { $0 == "/" || $0 == "\\" })
            .last
            .map(String.init) ?? ""
        let base = rawComponent.trimmingCharacters(in: .whitespacesAndNewlines)
        let ext: String
        let stem: String
        if let dotIndex = base.lastIndex(of: "."), base.index(after: dotIndex) < base.endIndex {
            stem = String(base[..<dotIndex])
            ext = String(base[dotIndex...])
        } else {
            stem = base
            ext = ""
        }

        var cleaned = stem
        var previous: String
        repeat {
            previous = cleaned
            cleaned = cleaned
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: ".~.", with: "")
                .replacingOccurrences(of: "..", with: "")
                .replacingOccurrences(of: "~", with: "")
            while cleaned.hasPrefix(".") {
                cleaned.removeFirst()
            }
            while cleaned.hasSuffix(".") {
                cleaned.removeLast()
            }
            cleaned = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        } while cleaned != previous

        if cleaned.isEmpty {
            cleaned = "tmp"
        }
        return cleaned + ext
    }

    static func isValidBase64Key(_ value: String) -> Bool {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count == 44, trimmed.hasSuffix("="),
              let data = Data(base64Encoded: trimmed),
              data.count == 32
        else {
            return false
        }
        return true
    }

    static func isValidPort(_ port: Int) -> Bool {
        (1...65535).contains(port)
    }

    static func normalizeMAC(_ mac: String) -> String? {
        let cleaned = mac
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "-", with: ":")
            .uppercased()
        let parts = cleaned.split(separator: ":")
        guard parts.count == 6,
              parts.allSatisfy({ $0.count == 2 && $0.allSatisfy(\.isHexDigit) })
        else {
            return nil
        }
        return cleaned
    }

    static func isValidIPv4(_ value: String) -> Bool {
        let parts = value.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 4 else { return false }
        return parts.allSatisfy { part in
            guard let num = Int(part), (0...255).contains(num) else { return false }
            return String(num) == part
        }
    }

    static func isValidIPv4CIDR(_ value: String) -> Bool {
        let parts = value.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 2,
              isValidIPv4(String(parts[0])),
              let prefix = Int(parts[1]),
              (0...32).contains(prefix)
        else {
            return false
        }
        return true
    }

    static func isValidIPv6(_ value: String) -> Bool {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.contains(":"), !trimmed.contains("%") else { return false }
        var addr = in6_addr()
        return trimmed.withCString { inet_pton(AF_INET6, $0, &addr) } == 1
    }

    static func isValidIPv6CIDR(_ value: String) -> Bool {
        let parts = value.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 2,
              isValidIPv6(String(parts[0])),
              let prefix = Int(parts[1]),
              (0...128).contains(prefix)
        else {
            return false
        }
        return true
    }

    static func cidrPrefixToNetmask(_ prefix: Int) -> String? {
        guard (0...32).contains(prefix) else { return nil }
        let mask: UInt32 = prefix == 0 ? 0 : (0xFFFF_FFFF << (32 - prefix))
        return "\((mask >> 24) & 0xFF).\((mask >> 16) & 0xFF).\((mask >> 8) & 0xFF).\(mask & 0xFF)"
    }

    static func netmaskToCIDRPrefix(_ mask: String) -> Int? {
        let parts = mask.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 4 else { return nil }
        var raw: UInt32 = 0
        for part in parts {
            guard let octet = UInt32(part), octet <= 255 else { return nil }
            raw = (raw << 8) | octet
        }
        // Check contiguous 1s followed by 0s
        let inverted = ~raw
        guard (inverted & (inverted &+ 1)) == 0 else { return nil }
        return raw.nonzeroBitCount
    }

    private static let amneziaSignatureRegex: NSRegularExpression? = try? NSRegularExpression(
        pattern: #"^(?:(?:<b\s+0[xX][0-9a-fA-F]+\s*>|<[rt]\s*>|<r[cd]?\s+(?:[1-9]\d{0,2}|1000)\s*>))+$"#
    )

    static func validateAmnezia(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let bounds: [String: ClosedRange<Int>] = [
            "Jc": 1...128,
            "Jmin": 0...1279,
            "Jmax": 0...1279,
            "S1": 0...1132,
            "S2": 0...1188,
            "S3": 0...1216,
            "S4": 0...32,
            "H1": 5...2_147_483_647,
            "H2": 5...2_147_483_647,
            "H3": 5...2_147_483_647,
            "H4": 5...2_147_483_647
        ]
        let signatureKeys: Set<String> = ["I1", "I2", "I3", "I4", "I5"]
        var parsed: [String: String] = [:]
        for line in trimmed.components(separatedBy: .newlines) {
            let withoutComment: String
            if let commentIdx = line.firstIndex(of: "#") {
                withoutComment = String(line[..<commentIdx])
            } else {
                withoutComment = line
            }
            let clean = withoutComment.trimmingCharacters(in: .whitespaces)
            if clean.isEmpty || clean.hasPrefix(";") { continue }
            guard let eqIdx = clean.firstIndex(where: { $0 == "=" || $0 == ":" || $0 == "：" }) else {
                return "AmneziaWG 参数格式无效：\(clean)"
            }
            let rawKey = String(clean[..<eqIdx]).trimmingCharacters(in: .whitespaces)
            let key = WireGuardConfigParser.canonicalAmneziaKey(rawKey) ?? rawKey
            let val = String(clean[clean.index(after: eqIdx)...]).trimmingCharacters(in: .whitespaces)
            guard bounds[key] != nil || signatureKeys.contains(key) else {
                return "不支持的 AmneziaWG 参数键：\(rawKey)"
            }
            if let range = bounds[key] {
                if ["H1", "H2", "H3", "H4"].contains(key), val.contains("-") {
                    let parts = val.split(separator: "-", omittingEmptySubsequences: false)
                    guard parts.count == 2,
                          let low = Int(parts[0]), let high = Int(parts[1]),
                          range.contains(low), range.contains(high), low <= high
                    else {
                        return "\(key) 范围无效（允许 \(range.lowerBound)...\(range.upperBound)）。"
                    }
                } else {
                    guard let intVal = Int(val), range.contains(intVal) else {
                        return "\(key) 数值无效（允许 \(range.lowerBound)...\(range.upperBound)）。"
                    }
                }
            } else if signatureKeys.contains(key) {
                guard let regex = Self.amneziaSignatureRegex,
                      !val.isEmpty,
                      regex.firstMatch(in: val, range: NSRange(val.startIndex..., in: val)) != nil
                else {
                    return "\(key) 签名格式无效（示例：<b 0x1234>、<r 16>、<t>）。"
                }
            }
            parsed[key] = val
        }
        if let jminStr = parsed["Jmin"], let jmaxStr = parsed["Jmax"],
           let jmin = Int(jminStr), let jmax = Int(jmaxStr), jmin > jmax {
            return "Jmin 不能大于 Jmax。"
        }
        return nil
    }

    static func formatBytes(_ bytes: Int64) -> String {
        let clamped = max(0, bytes)
        let units = ["B", "KB", "MB", "GB", "TB"]
        var value = Double(clamped)
        var unitIndex = 0
        while value >= 1024 && unitIndex < units.count - 1 {
            value /= 1024
            unitIndex += 1
        }
        if unitIndex == 0 {
            return "\(clamped) B"
        }
        return String(format: value >= 100 ? "%.0f %@" : "%.1f %@", value, units[unitIndex])
    }
}

struct WireGuardParsedConfig: Equatable, Sendable {
    var addressV4: String = ""
    var addressV6: String = ""
    var listenPort: Int?
    var privateKey: String = ""
    var dns: String = ""
    var mtu: Int?
    var allowedIPs: String = "0.0.0.0/0, ::/0"
    var endPoint: String = ""
    var persistentKeepalive: Int?
    var publicKey: String = ""
    var presharedKey: String = ""
    var amnezia: String = ""
}

enum WireGuardConfigParser {
    private static let canonicalAmneziaKeyMap: [String: String] = [
        "jc": "Jc",
        "jmin": "Jmin",
        "jmax": "Jmax",
        "s1": "S1",
        "s2": "S2",
        "s3": "S3",
        "s4": "S4",
        "h1": "H1",
        "h2": "H2",
        "h3": "H3",
        "h4": "H4",
        "i1": "I1",
        "i2": "I2",
        "i3": "I3",
        "i4": "I4",
        "i5": "I5"
    ]

    static func canonicalAmneziaKey(_ rawKey: String) -> String? {
        canonicalAmneziaKeyMap[rawKey.lowercased()]
    }

    static func parse(_ rawText: String) -> WireGuardParsedConfig {
        var result = WireGuardParsedConfig()
        result.allowedIPs = ""
        var amneziaPairs: [(String, String)] = []

        for rawLine in rawText.components(separatedBy: .newlines) {
            let withoutComment: String
            if let commentIdx = rawLine.firstIndex(of: "#") {
                withoutComment = String(rawLine[..<commentIdx])
            } else {
                withoutComment = rawLine
            }
            let line = withoutComment.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty || line.hasPrefix(";") || line.hasPrefix("[") {
                continue
            }
            guard let sepIdx = line.firstIndex(where: { $0 == "=" || $0 == ":" || $0 == "：" }) else {
                continue
            }
            let key = String(line[..<sepIdx]).trimmingCharacters(in: .whitespaces)
            let value = String(line[line.index(after: sepIdx)...]).trimmingCharacters(in: .whitespaces)
            guard !value.isEmpty else { continue }

            if let canonicalKey = Self.canonicalAmneziaKey(key) {
                amneziaPairs.append((canonicalKey, value))
                continue
            }

            switch key.lowercased() {
            case "address":
                let addresses = value.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
                for item in addresses where !item.isEmpty {
                    if item.contains(":") {
                        let normalized = item.contains("/") ? item : "\(item)/128"
                        if result.addressV6.isEmpty {
                            result.addressV6 = normalized
                        } else {
                            result.addressV6 += ", \(normalized)"
                        }
                    } else {
                        let normalized = item.contains("/") ? item : "\(item)/32"
                        if result.addressV4.isEmpty {
                            result.addressV4 = normalized
                        } else {
                            result.addressV4 += ", \(normalized)"
                        }
                    }
                }
            case "listenport":
                if let port = Int(value), port > 0 {
                    result.listenPort = port
                }
            case "privatekey":
                result.privateKey = value
            case "dns":
                result.dns = value
            case "mtu":
                if let mtu = Int(value), mtu > 0 {
                    result.mtu = mtu
                }
            case "allowedips":
                if result.allowedIPs.isEmpty {
                    result.allowedIPs = value
                } else {
                    result.allowedIPs += ", \(value)"
                }
            case "endpoint":
                result.endPoint = value
            case "persistentkeepalive":
                if let ka = Int(value), ka > 0 {
                    result.persistentKeepalive = ka
                }
            case "publickey":
                result.publicKey = value
            case "presharedkey":
                result.presharedKey = value
            default:
                break
            }
        }

        if !amneziaPairs.isEmpty {
            result.amnezia = amneziaPairs.map { "\($0.0) = \($0.1)" }.joined(separator: "\n")
        }
        return result
    }

    static func serialize(_ config: WireGuardParsedConfig, includeAmnezia: Bool = true) -> String {
        var interfaceLines: [String] = ["[Interface]"]
        let addresses = [config.addressV4, config.addressV6]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        if !addresses.isEmpty {
            interfaceLines.append("Address = \(addresses.joined(separator: ", "))")
        }
        if let port = config.listenPort, port > 0 {
            interfaceLines.append("ListenPort = \(port)")
        }
        if !config.privateKey.isEmpty {
            interfaceLines.append("PrivateKey = \(config.privateKey)")
        }
        if !config.dns.isEmpty {
            interfaceLines.append("DNS = \(config.dns)")
        }
        if let mtu = config.mtu, mtu > 0 {
            interfaceLines.append("MTU = \(mtu)")
        }
        if includeAmnezia {
            let trimmedAmnezia = config.amnezia.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmedAmnezia.isEmpty {
                interfaceLines.append(trimmedAmnezia)
            }
        }

        var peerLines: [String] = ["[Peer]"]
        if !config.allowedIPs.isEmpty {
            peerLines.append("AllowedIPs = \(config.allowedIPs)")
        }
        if !config.endPoint.isEmpty {
            peerLines.append("Endpoint = \(config.endPoint)")
        }
        if let ka = config.persistentKeepalive, ka > 0 {
            peerLines.append("PersistentKeepalive = \(ka)")
        }
        if !config.publicKey.isEmpty {
            peerLines.append("PublicKey = \(config.publicKey)")
        }
        if !config.presharedKey.isEmpty {
            peerLines.append("PresharedKey = \(config.presharedKey)")
        }

        return interfaceLines.joined(separator: "\n") + "\n\n" + peerLines.joined(separator: "\n")
    }
}

// MARK: - F3.1 VPN Dashboard & Policy Routing (`vpn-client.*`)

enum VPNPolicyFromType: String, CaseIterable, Identifiable, Sendable {
    case `default` = "default"
    case interface = "interface"
    case mac = "mac"
    case excludeMAC = "exclude_mac"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .default: return "所有客户端"
        case .interface: return "按网络接口 / VLAN"
        case .mac: return "指定设备 (MAC)"
        case .excludeMAC: return "排除指定设备 (MAC)"
        }
    }
}

enum VPNPolicyToType: String, CaseIterable, Identifiable, Sendable {
    case `default` = "default"
    case domain = "domain"
    case excludeDomain = "exclude_domain"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .default: return "所有目标地址"
        case .domain: return "仅指定域名 / IP"
        case .excludeDomain: return "排除指定域名 / IP"
        }
    }
}

enum VPNPolicyViaType: String, CaseIterable, Identifiable, Sendable {
    case wireguard = "wireguard"
    case openvpn = "openvpn"
    case novpn = "novpn"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .wireguard: return "WireGuard 客户端"
        case .openvpn: return "OpenVPN 客户端"
        case .novpn: return "不使用 VPN (直连)"
        }
    }
}

struct VPNDashboardPolicyFrom: Codable, Equatable, Hashable, Sendable {
    var type: String
    var interfaceList: [String]?
    var macList: [String]?

    enum CodingKeys: String, CodingKey {
        case type
        case interfaceList = "interface_list"
        case macList = "mac_list"
    }

    init(
        type: String = "default",
        interfaceList: [String]? = nil,
        macList: [String]? = nil
    ) {
        self.type = type
        self.interfaceList = interfaceList
        self.macList = macList
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        type = (try? c.decodeIfPresent(String.self, forKey: .type)) ?? "default"
        interfaceList = try? c.decodeIfPresent([String].self, forKey: .interfaceList)
        let rawMacs = try? c.decodeIfPresent([String].self, forKey: .macList)
        macList = rawMacs?.map { VPNValidation.normalizeMAC($0) ?? $0.uppercased() }
    }

    /// Always encodes MAC addresses under `mac_list` (including `exclude_mac`, matching live router contract).
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(type, forKey: .type)
        switch type {
        case "interface":
            try c.encode(interfaceList ?? [], forKey: .interfaceList)
        case "mac", "exclude_mac":
            let normalized = (macList ?? []).map { VPNValidation.normalizeMAC($0) ?? $0.uppercased() }
            try c.encode(normalized, forKey: .macList)
        default:
            break
        }
    }

    var policyType: VPNPolicyFromType {
        VPNPolicyFromType(rawValue: type) ?? .default
    }
}

struct VPNDashboardPolicyTo: Codable, Equatable, Hashable, Sendable {
    var type: String
    var manual: Bool?
    var domainList: String?
    var domainListLen: Int?
    var url: String?

    enum CodingKeys: String, CodingKey {
        case type
        case manual
        case domainList = "domain_list"
        case domainListLen = "domain_list_len"
        case url
    }

    init(
        type: String = "default",
        manual: Bool? = nil,
        domainList: String? = nil,
        domainListLen: Int? = nil,
        url: String? = nil
    ) {
        self.type = type
        self.manual = manual
        self.domainList = domainList
        self.domainListLen = domainListLen
        self.url = url
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        type = (try? c.decodeIfPresent(String.self, forKey: .type)) ?? "default"
        manual = c.contains(.manual) ? c.decodeVPNFlexibleBool(forKey: .manual) : nil
        domainList = try? c.decodeIfPresent(String.self, forKey: .domainList)
        domainListLen = c.decodeVPNLossyInt(forKey: .domainListLen)
        url = try? c.decodeIfPresent(String.self, forKey: .url)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(type, forKey: .type)
        if type == "domain" || type == "exclude_domain" {
            let isManual = manual ?? true
            try c.encode(isManual, forKey: .manual)
            if isManual {
                try c.encode(domainList ?? "", forKey: .domainList)
            } else {
                try c.encode(url ?? "", forKey: .url)
            }
        }
    }

    var policyType: VPNPolicyToType {
        VPNPolicyToType(rawValue: type) ?? .default
    }
}

struct VPNDashboardPolicyViaConfigRef: Codable, Equatable, Hashable, Sendable {
    var groupID: Int
    var idList: [Int]

    enum CodingKeys: String, CodingKey {
        case groupID = "group_id"
        case idList = "id_list"
    }

    init(groupID: Int, idList: [Int]) {
        self.groupID = groupID
        self.idList = idList
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        groupID = c.decodeVPNLossyInt(forKey: .groupID, default: 0)
        if let ints = try? c.decodeIfPresent([Int].self, forKey: .idList) {
            idList = ints
        } else if let flex = try? c.decodeIfPresent([VPNFlexibleInt].self, forKey: .idList) {
            idList = flex.map(\.value)
        } else {
            idList = []
        }
    }
}

struct VPNDashboardPolicyVia: Codable, Equatable, Hashable, Sendable {
    var type: String
    var configs: [VPNDashboardPolicyViaConfigRef]

    enum CodingKeys: String, CodingKey {
        case type
        case via
        case configs
    }

    init(type: String = "novpn", configs: [VPNDashboardPolicyViaConfigRef] = []) {
        self.type = type
        self.configs = configs
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let decodedType = try? c.decodeIfPresent(String.self, forKey: .type)
        let decodedVia = try? c.decodeIfPresent(String.self, forKey: .via)
        self.type = (decodedType?.isEmpty == false ? decodedType : nil)
            ?? (decodedVia?.isEmpty == false ? decodedVia : nil)
            ?? "novpn"
        self.configs = (try? c.decodeIfPresent([VPNDashboardPolicyViaConfigRef].self, forKey: .configs)) ?? []
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(type, forKey: .type)
        if type != "novpn" {
            try c.encode(configs, forKey: .configs)
        }
    }

    var policyType: VPNPolicyViaType {
        VPNPolicyViaType(rawValue: type) ?? .novpn
    }
}

struct VPNDashboardTunnelOptions: Codable, Equatable, Hashable, Sendable {
    var mtu: Int?
    var localAccess: Bool
    var masq: Bool
    var servicePolicy: Bool
    var tunnelUsingOptions: Int?
    var optionsInUsed: Bool?

    enum CodingKeys: String, CodingKey {
        case mtu
        case localAccess = "local_access"
        case masq
        case servicePolicy = "service_policy"
        case tunnelUsingOptions = "tunnel_using_options"
        case optionsInUsed = "options_in_used"
    }

    init(
        mtu: Int? = nil,
        localAccess: Bool = false,
        masq: Bool = true,
        servicePolicy: Bool = false,
        tunnelUsingOptions: Int? = nil,
        optionsInUsed: Bool? = nil
    ) {
        self.mtu = mtu
        self.localAccess = localAccess
        self.masq = masq
        self.servicePolicy = servicePolicy
        self.tunnelUsingOptions = tunnelUsingOptions
        self.optionsInUsed = optionsInUsed
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        mtu = c.decodeVPNLossyInt(forKey: .mtu)
        localAccess = c.decodeVPNFlexibleBool(forKey: .localAccess, default: false)
        masq = c.decodeVPNFlexibleBool(forKey: .masq, default: true)
        servicePolicy = c.decodeVPNFlexibleBool(forKey: .servicePolicy, default: false)
        tunnelUsingOptions = c.decodeVPNLossyInt(forKey: .tunnelUsingOptions)
        optionsInUsed = c.contains(.optionsInUsed) ? c.decodeVPNFlexibleBool(forKey: .optionsInUsed) : nil
    }
}

struct VPNDashboardTunnel: Decodable, Equatable, Hashable, Identifiable, Sendable {
    var id: String {
        if let cfgID, !cfgID.isEmpty {
            return cfgID
        }
        return "tunnel-\(tunnelID)"
    }

    let cfgID: String?
    let tunnelID: Int
    var name: String
    var enabled: Bool
    var killswitch: Bool
    var from: VPNDashboardPolicyFrom
    var to: VPNDashboardPolicyTo
    var via: VPNDashboardPolicyVia
    var options: VPNDashboardTunnelOptions?

    enum CodingKeys: String, CodingKey {
        case cfgID = "id"
        case tunnelID = "tunnel_id"
        case name
        case enabled
        case killswitch
        case from
        case to
        case via
        case options
    }

    init(
        cfgID: String? = nil,
        tunnelID: Int,
        name: String,
        enabled: Bool = false,
        killswitch: Bool = false,
        from: VPNDashboardPolicyFrom = VPNDashboardPolicyFrom(),
        to: VPNDashboardPolicyTo = VPNDashboardPolicyTo(),
        via: VPNDashboardPolicyVia = VPNDashboardPolicyVia(),
        options: VPNDashboardTunnelOptions? = nil
    ) {
        self.cfgID = cfgID
        self.tunnelID = tunnelID
        self.name = name
        self.enabled = enabled
        self.killswitch = killswitch
        self.from = from
        self.to = to
        self.via = via
        self.options = options
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        cfgID = try? c.decodeIfPresent(String.self, forKey: .cfgID)
        tunnelID = c.decodeVPNLossyInt(forKey: .tunnelID, default: 0)
        name = (try? c.decodeIfPresent(String.self, forKey: .name)) ?? ""
        enabled = c.decodeVPNFlexibleBool(forKey: .enabled, default: false)
        killswitch = c.decodeVPNFlexibleBool(forKey: .killswitch, default: false)
        from = (try? c.decodeIfPresent(VPNDashboardPolicyFrom.self, forKey: .from)) ?? VPNDashboardPolicyFrom()
        to = (try? c.decodeIfPresent(VPNDashboardPolicyTo.self, forKey: .to)) ?? VPNDashboardPolicyTo()
        via = (try? c.decodeIfPresent(VPNDashboardPolicyVia.self, forKey: .via)) ?? VPNDashboardPolicyVia()
        options = try? c.decodeIfPresent(VPNDashboardTunnelOptions.self, forKey: .options)
    }

    var hasSelectedConfig: Bool {
        if via.policyType == .novpn { return true }
        return via.configs.contains { !$0.idList.isEmpty }
    }
}

struct VPNDashboardTunnelListResponse: Decodable, Equatable, Sendable {
    let maxTunnels: Int
    let globalEnabled: Bool
    let tunnels: [VPNDashboardTunnel]
    let defaultTunnels: [VPNDashboardTunnel]

    enum CodingKeys: String, CodingKey {
        case maxTunnels = "max_tunnels"
        case globalEnabled = "global_enabled"
        case tunnels
        case defaultTunnels = "default_tunnels"
    }

    init(
        maxTunnels: Int = 5,
        globalEnabled: Bool = false,
        tunnels: [VPNDashboardTunnel] = [],
        defaultTunnels: [VPNDashboardTunnel] = []
    ) {
        self.maxTunnels = maxTunnels
        self.globalEnabled = globalEnabled
        self.tunnels = tunnels
        self.defaultTunnels = defaultTunnels
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        maxTunnels = c.decodeVPNLossyInt(forKey: .maxTunnels, default: 5)
        globalEnabled = c.decodeVPNFlexibleBool(forKey: .globalEnabled, default: false)
        tunnels = (try? c.decodeIfPresent([VPNDashboardTunnel].self, forKey: .tunnels)) ?? []
        defaultTunnels = (try? c.decodeIfPresent([VPNDashboardTunnel].self, forKey: .defaultTunnels)) ?? []
    }
}

struct VPNDashboardConfigEntrySummary: Decodable, Equatable, Hashable, Identifiable, Sendable {
    var id: Int { entryID }
    let entryID: Int
    let name: String
    let deprecated: Bool

    enum CodingKeys: String, CodingKey {
        case peerID = "peer_id"
        case clientID = "client_id"
        case id
        case name
        case deprecated
    }

    init(entryID: Int, name: String, deprecated: Bool = false) {
        self.entryID = entryID
        self.name = name
        self.deprecated = deprecated
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        entryID = c.decodeVPNLossyInt(forKey: .peerID)
            ?? c.decodeVPNLossyInt(forKey: .clientID)
            ?? c.decodeVPNLossyInt(forKey: .id, default: 0)
        name = (try? c.decodeIfPresent(String.self, forKey: .name)) ?? ""
        deprecated = c.decodeVPNFlexibleBool(forKey: .deprecated, default: false)
    }
}

struct VPNDashboardConfigGroupSummary: Decodable, Equatable, Hashable, Identifiable, Sendable {
    var id: Int { groupID }
    let groupID: Int
    let groupName: String
    let groupType: Int
    let entries: [VPNDashboardConfigEntrySummary]

    enum CodingKeys: String, CodingKey {
        case groupID = "group_id"
        case groupName = "group_name"
        case groupType = "group_type"
        case peers
        case clients
        case configs
    }

    init(groupID: Int, groupName: String, groupType: Int = 3, entries: [VPNDashboardConfigEntrySummary] = []) {
        self.groupID = groupID
        self.groupName = groupName
        self.groupType = groupType
        self.entries = entries
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        groupID = c.decodeVPNLossyInt(forKey: .groupID, default: 0)
        groupName = (try? c.decodeIfPresent(String.self, forKey: .groupName)) ?? ""
        groupType = c.decodeVPNLossyInt(forKey: .groupType, default: 3)
        entries = (try? c.decodeIfPresent([VPNDashboardConfigEntrySummary].self, forKey: .peers))
            ?? (try? c.decodeIfPresent([VPNDashboardConfigEntrySummary].self, forKey: .clients))
            ?? (try? c.decodeIfPresent([VPNDashboardConfigEntrySummary].self, forKey: .configs))
            ?? []
    }
}

struct VPNDashboardAllConfigsContainer: Decodable, Equatable, Sendable {
    let wireguard: [VPNDashboardConfigGroupSummary]
    let openvpn: [VPNDashboardConfigGroupSummary]

    enum CodingKeys: String, CodingKey {
        case wireguard
        case openvpn
    }

    init(wireguard: [VPNDashboardConfigGroupSummary] = [], openvpn: [VPNDashboardConfigGroupSummary] = []) {
        self.wireguard = wireguard
        self.openvpn = openvpn
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        wireguard = (try? c.decodeIfPresent([VPNDashboardConfigGroupSummary].self, forKey: .wireguard)) ?? []
        openvpn = (try? c.decodeIfPresent([VPNDashboardConfigGroupSummary].self, forKey: .openvpn)) ?? []
    }
}

struct VPNDashboardAllConfigListResponse: Decodable, Equatable, Sendable {
    let configs: VPNDashboardAllConfigsContainer

    init(configs: VPNDashboardAllConfigsContainer = VPNDashboardAllConfigsContainer()) {
        self.configs = configs
    }
}

struct VPNDashboardVLANInfo: Decodable, Equatable, Hashable, Sendable {
    let name: String?
    let subnet: String?
    let interfaceName: String?

    enum CodingKeys: String, CodingKey {
        case name
        case subnet
        case interfaceName = "interface"
    }
}

struct VPNDashboardConnectionMethodsResponse: Decodable, Equatable, Sendable {
    let connectionMethods: [String]
    let connectionVLANInfos: [String: VPNDashboardVLANInfo]

    enum CodingKeys: String, CodingKey {
        case connectionMethods = "connection_methods"
        case connectionVLANInfos = "connection_vlan_infos"
    }

    init(connectionMethods: [String] = [], connectionVLANInfos: [String: VPNDashboardVLANInfo] = [:]) {
        self.connectionMethods = connectionMethods
        self.connectionVLANInfos = connectionVLANInfos
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        connectionMethods = (try? c.decodeIfPresent([String].self, forKey: .connectionMethods)) ?? []
        connectionVLANInfos = (try? c.decodeIfPresent(EmptyArrayOrObject<[String: VPNDashboardVLANInfo]>.self, forKey: .connectionVLANInfos))?.value ?? [:]
    }
}

struct VPNDashboardCheckDomainResponse: Decodable, Equatable, Sendable {
    let success: Int
    let failed: Int
    let invalidLines: [String]

    enum CodingKeys: String, CodingKey {
        case success
        case failed
        case invalidLines = "invalid_lines"
    }

    init(success: Int = 0, failed: Int = 0, invalidLines: [String] = []) {
        self.success = success
        self.failed = failed
        self.invalidLines = invalidLines
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        success = c.decodeVPNLossyInt(forKey: .success, default: 0)
        failed = c.decodeVPNLossyInt(forKey: .failed, default: 0)
        invalidLines = (try? c.decodeIfPresent([String].self, forKey: .invalidLines)) ?? []
    }
}

struct VPNDashboardAddTunnelParams: Encodable, Sendable {
    let name: String?
    let from: VPNDashboardPolicyFrom
    let to: VPNDashboardPolicyTo
    let via: VPNDashboardPolicyVia
    let enabled: Bool
}

struct VPNDashboardSetTunnelParams: Encodable, Sendable {
    let tunnelID: Int
    let name: String?
    let enabled: Bool?
    let from: VPNDashboardPolicyFrom?
    let to: VPNDashboardPolicyTo?
    let via: VPNDashboardPolicyVia?

    enum CodingKeys: String, CodingKey {
        case tunnelID = "tunnel_id"
        case name
        case enabled
        case from
        case to
        case via
    }
}

struct VPNDashboardRemoveTunnelParams: Encodable, Sendable {
    let tunnelID: Int

    enum CodingKeys: String, CodingKey {
        case tunnelID = "tunnel_id"
    }
}

struct VPNDashboardOrderTunnelParams: Encodable, Sendable {
    let idList: [String]

    enum CodingKeys: String, CodingKey {
        case idList = "id_list"
    }
}

struct VPNDashboardSetDefaultTunnelParams: Encodable, Sendable {
    let enabled: Bool
}

struct VPNDashboardSetOptionsParams: Encodable, Sendable {
    let tunnelID: Int
    let mtu: Int
    let localAccess: Bool
    let masq: Bool
    let servicePolicy: Bool
    let killswitch: Bool

    enum CodingKeys: String, CodingKey {
        case tunnelID = "tunnel_id"
        case mtu
        case localAccess = "local_access"
        case masq
        case servicePolicy = "service_policy"
        case killswitch
    }
}

struct VPNDashboardCheckDomainParams: Encodable, Sendable {
    let url: String
}

struct VPNDashboardSetTapS2SParams: Encodable, Sendable {
    let enabled: Bool
    let groupID: Int
    let clientID: Int

    enum CodingKeys: String, CodingKey {
        case enabled
        case groupID = "group_id"
        case clientID = "client_id"
    }
}

struct VPNDashboardStopParams: Encodable, Sendable {
    let tunnelID: Int?
    let groupID: Int?

    enum CodingKeys: String, CodingKey {
        case tunnelID = "tunnel_id"
        case groupID = "group_id"
    }
}

struct VPNLogReadParams: Encodable, Sendable {
    let module: String
    let lines: Int
}

struct VPNLogReadResponse: Decodable, Equatable, Sendable {
    let log: String

    init(log: String = "") {
        self.log = log
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        log = (try? c.decodeIfPresent(String.self, forKey: .log)) ?? ""
    }

    private enum CodingKeys: String, CodingKey {
        case log
    }
}

// MARK: - F3.2 WireGuard Client (`wg-client.*` & `wg_client.*`)

struct WGClientGroupItem: Decodable, Equatable, Hashable, Identifiable, Sendable {
    var id: Int { groupID }

    let groupID: Int
    var groupName: String
    let groupType: Int
    let authType: Int
    let peerCount: Int
    let procedure: Int
    let show: Bool
    let username: String?
    let password: String?

    enum CodingKeys: String, CodingKey {
        case groupID = "group_id"
        case groupName = "group_name"
        case groupType = "group_type"
        case authType = "auth_type"
        case peerCount = "peer_count"
        case procedure
        case show
        case username
        case password
    }

    init(
        groupID: Int,
        groupName: String,
        groupType: Int = 3,
        authType: Int = 0,
        peerCount: Int = 0,
        procedure: Int = 0,
        show: Bool = true,
        username: String? = nil,
        password: String? = nil
    ) {
        self.groupID = groupID
        self.groupName = groupName
        self.groupType = groupType
        self.authType = authType
        self.peerCount = peerCount
        self.procedure = procedure
        self.show = show
        self.username = username
        self.password = password
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        groupID = c.decodeVPNLossyInt(forKey: .groupID, default: 0)
        groupName = (try? c.decodeIfPresent(String.self, forKey: .groupName)) ?? ""
        groupType = c.decodeVPNLossyInt(forKey: .groupType, default: 3)
        authType = c.decodeVPNLossyInt(forKey: .authType, default: 0)
        peerCount = c.decodeVPNLossyInt(forKey: .peerCount, default: 0)
        procedure = c.decodeVPNLossyInt(forKey: .procedure, default: 0)
        show = c.decodeVPNFlexibleBool(forKey: .show, default: true)
        username = try? c.decodeIfPresent(String.self, forKey: .username)
        password = try? c.decodeIfPresent(String.self, forKey: .password)
    }

    var isProvider: Bool { groupType == 1 }
    var isCustom: Bool { groupType == 3 }
    var isThirdPartyAzireOrMullvad: Bool {
        ["AzireVPN", "Mullvad"].contains(groupName)
    }
}

struct WGClientGroupListResponse: Decodable, Equatable, Sendable {
    let groups: [WGClientGroupItem]

    init(groups: [WGClientGroupItem] = []) {
        self.groups = groups
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        groups = (try? c.decodeIfPresent([WGClientGroupItem].self, forKey: .groups)) ?? []
    }

    private enum CodingKeys: String, CodingKey { case groups }
}

struct WGClientPeerItem: Decodable, Equatable, Hashable, Identifiable, Sendable {
    var id: Int { peerID }

    let peerID: Int
    var name: String
    var addressV4: String
    var addressV6: String
    var privateKey: String
    var publicKey: String
    var presharedKeyEnable: Bool
    var presharedKey: String
    var listenPort: Int?
    var dns: String
    var mtu: Int?
    var allowedIPs: String
    var endPoint: String
    var persistentKeepalive: Int?
    var amnezia: String
    var deprecated: Bool

    enum CodingKeys: String, CodingKey {
        case peerID = "peer_id"
        case name
        case addressV4 = "address_v4"
        case addressV6 = "address_v6"
        case privateKey = "private_key"
        case publicKey = "public_key"
        case presharedKeyEnable = "presharedkey_enable"
        case presharedKey = "preshared_key"
        case listenPort = "listen_port"
        case dns
        case mtu
        case allowedIPs = "allowed_ips"
        case endPoint = "end_point"
        case persistentKeepalive = "persistent_keepalive"
        case amnezia
        case deprecated
    }

    init(
        peerID: Int,
        name: String,
        addressV4: String = "",
        addressV6: String = "",
        privateKey: String = "",
        publicKey: String = "",
        presharedKeyEnable: Bool = false,
        presharedKey: String = "",
        listenPort: Int? = nil,
        dns: String = "",
        mtu: Int? = nil,
        allowedIPs: String = "0.0.0.0/0, ::/0",
        endPoint: String = "",
        persistentKeepalive: Int? = 25,
        amnezia: String = "",
        deprecated: Bool = false
    ) {
        self.peerID = peerID
        self.name = name
        self.addressV4 = addressV4
        self.addressV6 = addressV6
        self.privateKey = privateKey
        self.publicKey = publicKey
        self.presharedKeyEnable = presharedKeyEnable
        self.presharedKey = presharedKey
        self.listenPort = listenPort
        self.dns = dns
        self.mtu = mtu
        self.allowedIPs = allowedIPs
        self.endPoint = endPoint
        self.persistentKeepalive = persistentKeepalive
        self.amnezia = amnezia
        self.deprecated = deprecated
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        peerID = c.decodeVPNLossyInt(forKey: .peerID, default: 0)
        name = (try? c.decodeIfPresent(String.self, forKey: .name)) ?? ""
        addressV4 = (try? c.decodeIfPresent(String.self, forKey: .addressV4)) ?? ""
        addressV6 = (try? c.decodeIfPresent(String.self, forKey: .addressV6)) ?? ""
        privateKey = (try? c.decodeIfPresent(String.self, forKey: .privateKey)) ?? ""
        publicKey = (try? c.decodeIfPresent(String.self, forKey: .publicKey)) ?? ""
        presharedKeyEnable = c.decodeVPNFlexibleBool(forKey: .presharedKeyEnable, default: false)
        presharedKey = (try? c.decodeIfPresent(String.self, forKey: .presharedKey)) ?? ""
        listenPort = c.decodeVPNLossyInt(forKey: .listenPort)
        dns = (try? c.decodeIfPresent(String.self, forKey: .dns)) ?? ""
        mtu = c.decodeVPNLossyInt(forKey: .mtu)
        allowedIPs = (try? c.decodeIfPresent(String.self, forKey: .allowedIPs)) ?? ""
        endPoint = (try? c.decodeIfPresent(String.self, forKey: .endPoint)) ?? ""
        persistentKeepalive = c.decodeVPNLossyInt(forKey: .persistentKeepalive)
        amnezia = (try? c.decodeIfPresent(String.self, forKey: .amnezia)) ?? ""
        deprecated = c.decodeVPNFlexibleBool(forKey: .deprecated, default: false)
    }
}

struct WGClientConfigListResponse: Decodable, Equatable, Sendable {
    let authType: Int?
    let publicKey: String?
    let peers: [WGClientPeerItem]

    enum CodingKeys: String, CodingKey {
        case authType = "auth_type"
        case publicKey = "public_key"
        case peers
    }

    init(authType: Int? = nil, publicKey: String? = nil, peers: [WGClientPeerItem] = []) {
        self.authType = authType
        self.publicKey = publicKey
        self.peers = peers
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        authType = c.decodeVPNLossyInt(forKey: .authType)
        publicKey = try? c.decodeIfPresent(String.self, forKey: .publicKey)
        peers = (try? c.decodeIfPresent([WGClientPeerItem].self, forKey: .peers)) ?? []
    }
}

struct WGClientGenKeyParams: Encodable, Sendable {
    let privateKey: String

    enum CodingKeys: String, CodingKey {
        case privateKey = "private_key"
    }
}

struct WGClientGenKeyResponse: Decodable, Equatable, Sendable {
    let publicKey: String
    let privateKey: String

    enum CodingKeys: String, CodingKey {
        case publicKey = "public_key"
        case privateKey = "private_key"
    }
}

struct WGClientMaxClientResponse: Decodable, Equatable, Sendable {
    let maxClient: Int

    enum CodingKeys: String, CodingKey {
        case maxClient = "max_client"
    }

    init(maxClient: Int = 1) {
        self.maxClient = maxClient
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        maxClient = c.decodeVPNLossyInt(forKey: .maxClient, default: 1)
    }
}

struct WGClientCheckConfigResponse: Decodable, Equatable, Sendable {
    let passed: [String]
    let unpassed: [String]
    let conflict: Bool
    let unzipErrCode: Int?

    enum CodingKeys: String, CodingKey {
        case passed
        case unpassed
        case conflict
        case unzipErrCode = "unzip_err_code"
    }

    init(passed: [String] = [], unpassed: [String] = [], conflict: Bool = false, unzipErrCode: Int? = nil) {
        self.passed = passed
        self.unpassed = unpassed
        self.conflict = conflict
        self.unzipErrCode = unzipErrCode
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        passed = Self.decodeNames(from: c, forKey: .passed)
        unpassed = Self.decodeNames(from: c, forKey: .unpassed)
        conflict = c.decodeVPNFlexibleBool(forKey: .conflict, default: false)
        unzipErrCode = c.decodeVPNLossyInt(forKey: .unzipErrCode)
    }

    private static func decodeNames(from container: KeyedDecodingContainer<CodingKeys>, forKey key: CodingKeys) -> [String] {
        if let strings = try? container.decodeIfPresent([String].self, forKey: key) {
            return strings
        }
        if let dicts = try? container.decodeIfPresent([[String: String]].self, forKey: key) {
            return dicts.compactMap { $0["name"] ?? $0["filename"] }
        }
        return []
    }
}

struct WGClientGroupIDParams: Encodable, Sendable {
    let groupID: Int

    enum CodingKeys: String, CodingKey {
        case groupID = "group_id"
    }
}

struct WGClientAddGroupParams: Encodable, Sendable {
    let groupName: String

    enum CodingKeys: String, CodingKey {
        case groupName = "group_name"
    }
}

struct WGClientSetGroupParams: Encodable, Sendable {
    let groupID: Int
    let groupName: String?
    let show: Bool?

    enum CodingKeys: String, CodingKey {
        case groupID = "group_id"
        case groupName = "group_name"
        case show
    }
}

struct WGClientSavePeerParams: Encodable, Sendable {
    let groupID: Int
    let peerID: Int?
    let name: String
    let addressV4: String
    let addressV6: String?
    let privateKey: String
    let listenPort: Int?
    let dns: String?
    let mtu: Int?
    let allowedIPs: String
    let endPoint: String
    let persistentKeepalive: Int?
    let publicKey: String
    let presharedKeyEnable: Bool
    let presharedKey: String?
    let amnezia: String?

    enum CodingKeys: String, CodingKey {
        case groupID = "group_id"
        case peerID = "peer_id"
        case name
        case addressV4 = "address_v4"
        case addressV6 = "address_v6"
        case privateKey = "private_key"
        case listenPort = "listen_port"
        case dns
        case mtu
        case allowedIPs = "allowed_ips"
        case endPoint = "end_point"
        case persistentKeepalive = "persistent_keepalive"
        case publicKey = "public_key"
        case presharedKeyEnable = "presharedkey_enable"
        case presharedKey = "preshared_key"
        case amnezia
    }
}

struct WGClientCheckConfigParams: Encodable, Sendable {
    let filename: String
    let groupID: Int

    enum CodingKeys: String, CodingKey {
        case filename
        case groupID = "group_id"
    }
}

struct WGClientClearConfigParams: Encodable, Sendable {
    let groupID: Int
    let peerID: Int?
    let clearAll: Bool

    enum CodingKeys: String, CodingKey {
        case groupID = "group_id"
        case peerID = "peer_id"
        case clearAll = "clear_all"
    }
}

struct WGClientProviderAccountParams: Encodable, Sendable {
    let groupID: Int
    let username: String
    let password: String

    enum CodingKeys: String, CodingKey {
        case groupID = "group_id"
        case username
        case password
    }
}

struct WGClientProviderUserInfoResponse: Decodable, Equatable, Sendable {
    let username: String?
    let expiresAt: String?
    let code: Int?

    enum CodingKeys: String, CodingKey {
        case username
        case expiresAt = "expires_at"
        case code
    }

    init(username: String? = nil, expiresAt: String? = nil, code: Int? = nil) {
        self.username = username
        self.expiresAt = expiresAt
        self.code = code
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        username = try? c.decodeIfPresent(String.self, forKey: .username)
        expiresAt = c.decodeVPNLossyString(forKey: .expiresAt)
        code = c.decodeVPNLossyInt(forKey: .code)
    }
}

struct WGClientProviderUpdateParams: Encodable, Sendable {
    let groupID: Int
    let updateAll: Bool

    enum CodingKeys: String, CodingKey {
        case groupID = "group_id"
        case updateAll = "update_all"
    }
}

// MARK: - F3.2 OpenVPN Client (`ovpn-client.*` & `ovpn_client.*`)

struct OVPNClientGroupItem: Decodable, Equatable, Hashable, Identifiable, Sendable {
    var id: Int { groupID }

    let groupID: Int
    var groupName: String
    let groupType: Int
    let authType: Int
    let clientCount: Int
    let askpassExist: Bool
    let askpass: String
    let username: String
    let password: String
    let procedure: Int
    let show: Bool
    let workMode: String

    enum CodingKeys: String, CodingKey {
        case groupID = "group_id"
        case groupName = "group_name"
        case groupType = "group_type"
        case authType = "auth_type"
        case clientCount = "client_count"
        case askpassExist = "askpass_exist"
        case askpass
        case username
        case password
        case procedure
        case show
        case workMode = "work_mode"
    }

    init(
        groupID: Int,
        groupName: String,
        groupType: Int = 3,
        authType: Int = 0,
        clientCount: Int = 0,
        askpassExist: Bool = false,
        askpass: String = "",
        username: String = "",
        password: String = "",
        procedure: Int = 0,
        show: Bool = true,
        workMode: String = ""
    ) {
        self.groupID = groupID
        self.groupName = groupName
        self.groupType = groupType
        self.authType = authType
        self.clientCount = clientCount
        self.askpassExist = askpassExist
        self.askpass = askpass
        self.username = username
        self.password = password
        self.procedure = procedure
        self.show = show
        self.workMode = workMode
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        groupID = c.decodeVPNLossyInt(forKey: .groupID, default: 0)
        groupName = (try? c.decodeIfPresent(String.self, forKey: .groupName)) ?? ""
        groupType = c.decodeVPNLossyInt(forKey: .groupType, default: 3)
        authType = c.decodeVPNLossyInt(forKey: .authType, default: 0)
        clientCount = c.decodeVPNLossyInt(forKey: .clientCount, default: 0)
        askpassExist = c.decodeVPNFlexibleBool(forKey: .askpassExist, default: false)
        askpass = (try? c.decodeIfPresent(String.self, forKey: .askpass)) ?? ""
        username = (try? c.decodeIfPresent(String.self, forKey: .username)) ?? ""
        password = (try? c.decodeIfPresent(String.self, forKey: .password)) ?? ""
        procedure = c.decodeVPNLossyInt(forKey: .procedure, default: 0)
        show = c.decodeVPNFlexibleBool(forKey: .show, default: true)
        workMode = (try? c.decodeIfPresent(String.self, forKey: .workMode)) ?? ""
    }

    var isProvider: Bool { groupType == 1 }
    var hasAuthPrompt: Bool { authType != 0 || askpassExist }
}

struct OVPNClientGroupListResponse: Decodable, Equatable, Sendable {
    let groups: [OVPNClientGroupItem]

    init(groups: [OVPNClientGroupItem] = []) {
        self.groups = groups
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        groups = (try? c.decodeIfPresent([OVPNClientGroupItem].self, forKey: .groups)) ?? []
    }

    private enum CodingKeys: String, CodingKey { case groups }
}

struct OVPNClientConfigItem: Decodable, Equatable, Hashable, Identifiable, Sendable {
    var id: Int { clientID }

    let clientID: Int
    var name: String
    let proto: String?
    let port: Int?
    let host: String?
    let tap: Bool
    let deprecated: Bool

    enum CodingKeys: String, CodingKey {
        case clientID = "client_id"
        case id
        case name
        case proto
        case port
        case host
        case remote
        case tap
        case deprecated
    }

    init(
        clientID: Int,
        name: String,
        proto: String? = nil,
        port: Int? = nil,
        host: String? = nil,
        tap: Bool = false,
        deprecated: Bool = false
    ) {
        self.clientID = clientID
        self.name = name
        self.proto = proto
        self.port = port
        self.host = host
        self.tap = tap
        self.deprecated = deprecated
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        clientID = c.decodeVPNLossyInt(forKey: .clientID)
            ?? c.decodeVPNLossyInt(forKey: .id, default: 0)
        name = (try? c.decodeIfPresent(String.self, forKey: .name)) ?? ""
        proto = try? c.decodeIfPresent(String.self, forKey: .proto)
        port = c.decodeVPNLossyInt(forKey: .port)
        host = (try? c.decodeIfPresent(String.self, forKey: .host))
            ?? (try? c.decodeIfPresent(String.self, forKey: .remote))
        tap = c.decodeVPNFlexibleBool(forKey: .tap, default: false)
        deprecated = c.decodeVPNFlexibleBool(forKey: .deprecated, default: false)
    }
}

struct OVPNClientConfigListResponse: Decodable, Equatable, Sendable {
    let clients: [OVPNClientConfigItem]

    init(clients: [OVPNClientConfigItem] = []) {
        self.clients = clients
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        clients = (try? c.decodeIfPresent([OVPNClientConfigItem].self, forKey: .clients)) ?? []
    }

    private enum CodingKeys: String, CodingKey { case clients }
}

struct OVPNClientCheckConfigResponse: Decodable, Equatable, Sendable {
    let passed: [String]
    let unpassed: [String]
    let needinfo: [String]
    let needauth: [String]
    let rootcert: [String]
    let conflict: Bool
    let rootcertStatus: Int
    let unzipErrCode: Int?

    enum CodingKeys: String, CodingKey {
        case passed
        case unpassed
        case needinfo
        case needauth
        case rootcert
        case conflict
        case rootcertStatus = "rootcert_status"
        case unzipErrCode = "unzip_err_code"
    }

    init(
        passed: [String] = [],
        unpassed: [String] = [],
        needinfo: [String] = [],
        needauth: [String] = [],
        rootcert: [String] = [],
        conflict: Bool = false,
        rootcertStatus: Int = 0,
        unzipErrCode: Int? = nil
    ) {
        self.passed = passed
        self.unpassed = unpassed
        self.needinfo = needinfo
        self.needauth = needauth
        self.rootcert = rootcert
        self.conflict = conflict
        self.rootcertStatus = rootcertStatus
        self.unzipErrCode = unzipErrCode
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        passed = Self.decodeStringList(from: c, forKey: .passed)
        unpassed = Self.decodeStringList(from: c, forKey: .unpassed)
        needinfo = Self.decodeStringList(from: c, forKey: .needinfo)
        needauth = Self.decodeStringList(from: c, forKey: .needauth)
        rootcert = Self.decodeStringList(from: c, forKey: .rootcert)
        conflict = c.decodeVPNFlexibleBool(forKey: .conflict, default: false)
        rootcertStatus = c.decodeVPNLossyInt(forKey: .rootcertStatus, default: 0)
        unzipErrCode = c.decodeVPNLossyInt(forKey: .unzipErrCode)
    }

    private static func decodeStringList(from container: KeyedDecodingContainer<CodingKeys>, forKey key: CodingKeys) -> [String] {
        if let strings = try? container.decodeIfPresent([String].self, forKey: key) {
            return strings
        }
        if let dicts = try? container.decodeIfPresent([[String: String]].self, forKey: key) {
            return dicts.compactMap { $0["name"] ?? $0["filename"] }
        }
        return []
    }

    var requiresAskpass: Bool { !needinfo.isEmpty }
    var requiresAuth: Bool { !needauth.isEmpty }
}

struct OVPNClientGroupIDParams: Encodable, Sendable {
    let groupID: Int

    enum CodingKeys: String, CodingKey {
        case groupID = "group_id"
    }
}

struct OVPNClientAddGroupParams: Encodable, Sendable {
    let groupName: String

    enum CodingKeys: String, CodingKey {
        case groupName = "group_name"
    }
}

struct OVPNClientSetGroupParams: Encodable, Sendable {
    let groupID: Int
    let groupName: String?
    let username: String?
    let password: String?
    let askpass: String?
    let workMode: String?
    let show: Bool?

    enum CodingKeys: String, CodingKey {
        case groupID = "group_id"
        case groupName = "group_name"
        case username
        case password
        case askpass
        case workMode = "work_mode"
        case show
    }
}

struct OVPNClientSetConfigNameParams: Encodable, Sendable {
    let groupID: Int
    let clientID: Int
    let name: String

    enum CodingKeys: String, CodingKey {
        case groupID = "group_id"
        case clientID = "client_id"
        case name
    }
}

struct OVPNClientCheckConfigParams: Encodable, Sendable {
    let filename: String
    let groupID: Int

    enum CodingKeys: String, CodingKey {
        case filename
        case groupID = "group_id"
    }
}

struct OVPNClientClearConfigParams: Encodable, Sendable {
    let groupID: Int
    let clientID: Int?
    let clearAll: Bool

    enum CodingKeys: String, CodingKey {
        case groupID = "group_id"
        case clientID = "client_id"
        case clearAll = "clear_all"
    }
}
