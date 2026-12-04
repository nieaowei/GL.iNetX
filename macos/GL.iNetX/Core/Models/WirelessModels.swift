import Foundation

// MARK: - Tolerant Wireless Primitives

/// Decodes mixed `Int` or `Bool` values (e.g. `wifi.get_config` `htmodes` dictionary: `{"11ax/be": 40, "auto": true}`).
struct FlexibleIntOrBool: Codable, Equatable, Hashable, Sendable {
    let intValue: Int?
    let boolValue: Bool?

    init(intValue: Int? = nil, boolValue: Bool? = nil) {
        self.intValue = intValue
        self.boolValue = boolValue
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        // Decode Bool first so JSON `true`/`false` does not coerce to `1`/`0`.
        if let boolVal = try? container.decode(Bool.self) {
            self.intValue = nil
            self.boolValue = boolVal
            return
        }
        if let intVal = try? container.decode(Int.self) {
            self.intValue = intVal
            self.boolValue = nil
            return
        }
        if let doubleVal = try? container.decode(Double.self),
           doubleVal.isFinite,
           let intVal = Int(exactly: doubleVal.rounded(.towardZero)) {
            self.intValue = intVal
            self.boolValue = nil
            return
        }
        if let strVal = try? container.decode(String.self) {
            let trimmed = strVal.trimmingCharacters(in: .whitespacesAndNewlines)
            switch trimmed.lowercased() {
            case "true":
                self.intValue = nil
                self.boolValue = true
                return
            case "false":
                self.intValue = nil
                self.boolValue = false
                return
            default:
                if let intVal = Int(trimmed) {
                    self.intValue = intVal
                    self.boolValue = nil
                    return
                }
            }
        }
        throw DecodingError.dataCorruptedError(
            in: container,
            debugDescription: "Expected Int, Bool, or numeric/bool String for FlexibleIntOrBool"
        )
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        if let intValue {
            try container.encode(intValue)
        } else if let boolValue {
            try container.encode(boolValue)
        } else {
            try container.encodeNil()
        }
    }
}

private extension KeyedDecodingContainer {
    func decodeFlexibleBoolValue(forKey key: Key, default defaultValue: Bool = false) -> Bool {
        guard contains(key) else { return defaultValue }
        if (try? decodeNil(forKey: key)) == true { return defaultValue }
        if let value = try? decode(FlexibleBool.self, forKey: key) {
            return value.value
        }
        return defaultValue
    }

    func decodeFlexibleOptionalBool(forKey key: Key) -> Bool? {
        guard contains(key) else { return nil }
        if (try? decodeNil(forKey: key)) == true { return nil }
        return (try? decode(FlexibleBool.self, forKey: key))?.value
    }

    func decodeLossyIntValue(forKey key: Key, default defaultValue: Int = 0) -> Int {
        guard contains(key) else { return defaultValue }
        if (try? decodeNil(forKey: key)) == true { return defaultValue }
        if let intVal = try? decode(Int.self, forKey: key) { return intVal }
        if let strVal = try? decode(String.self, forKey: key), let parsed = Int(strVal.trimmingCharacters(in: .whitespacesAndNewlines)) {
            return parsed
        }
        return defaultValue
    }

    func decodeLossyOptionalInt(forKey key: Key) -> Int? {
        guard contains(key) else { return nil }
        if (try? decodeNil(forKey: key)) == true { return nil }
        if let intVal = try? decode(Int.self, forKey: key) { return intVal }
        if let strVal = try? decode(String.self, forKey: key), let parsed = Int(strVal.trimmingCharacters(in: .whitespacesAndNewlines)) {
            return parsed
        }
        return nil
    }
}

// MARK: - F2.5 Wireless Validation & Helpers

enum WifiValidation {
    static let defaultEncryptions = ["none", "psk2", "psk-mixed", "sae", "sae-mixed"]
    static let txPowerOptions = ["Max", "High", "Medium", "Low"]

    static func validateSSID(_ ssid: String) -> String? {
        if ssid.isEmpty {
            return "Wi-Fi 名称 (SSID) 不能为空。"
        }
        if ssid.utf8.count > 32 {
            return "Wi-Fi 名称 (SSID) 长度不能超过 32 个字节（当前 \(ssid.utf8.count) 字节）。"
        }
        return nil
    }

    static func validateKey(_ key: String, encryption: String) -> String? {
        let normalizedEnc = encryption.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if normalizedEnc == "none" || normalizedEnc.isEmpty {
            return nil
        }

        let isSAE = normalizedEnc.contains("sae")
        let scalars = key.unicodeScalars
        let allPrintableASCII = scalars.allSatisfy { scalar in
            scalar.isASCII && scalar.value >= 0x20 && scalar.value <= 0x7F
        }
        guard allPrintableASCII else {
            return "Wi-Fi 密码只能包含可见 ASCII 字符（不能包含中文或控制字符）。"
        }

        let length = key.utf8.count
        if (8...63).contains(length) {
            return nil
        }

        if length == 64 && !isSAE {
            let isHex = scalars.allSatisfy { scalar in
                (0x30...0x39).contains(scalar.value) // 0-9
                    || (0x41...0x46).contains(scalar.value) // A-F
                    || (0x61...0x66).contains(scalar.value) // a-f
            }
            if isHex {
                return nil
            }
            return "64 位密钥必须为十六进制字符（0-9, A-F, a-f）。"
        }

        if isSAE {
            return "WPA3-SAE 密码长度必须为 8 到 63 个字符。"
        }
        return "Wi-Fi 密码长度必须为 8 到 63 个字符，或 64 位十六进制密钥。"
    }

    static func encryptionTitle(_ encryption: String) -> String {
        switch encryption.lowercased() {
        case "none":
            return "开放 (无加密)"
        case "psk2":
            return "WPA2-PSK"
        case "psk-mixed":
            return "WPA/WPA2-PSK"
        case "sae":
            return "WPA3-SAE"
        case "sae-mixed":
            return "WPA2-PSK/WPA3-SAE"
        default:
            return encryption
        }
    }

    static func txPowerTitle(_ txPower: String) -> String {
        switch txPower {
        case "Max":
            return "最大 (Max)"
        case "High":
            return "高 (High)"
        case "Medium":
            return "中 (Medium)"
        case "Low":
            return "低 (Low)"
        default:
            return txPower
        }
    }

    static func htmodeTitle(_ htmode: String) -> String {
        if htmode.lowercased() == "auto" {
            return "自动 (Auto)"
        }
        return "\(htmode) MHz"
    }

    static func qrPayload(ssid: String, encryption: String, key: String, hidden: Bool) -> String {
        func escape(_ value: String) -> String {
            value
                .replacingOccurrences(of: "\\", with: "\\\\")
                .replacingOccurrences(of: ";", with: "\\;")
                .replacingOccurrences(of: ",", with: "\\,")
                .replacingOccurrences(of: "\"", with: "\\\"")
                .replacingOccurrences(of: ":", with: "\\:")
        }
        let type: String
        switch encryption.lowercased() {
        case "none", "":
            type = "nopass"
        case "sae":
            type = "SAE"
        default:
            type = "WPA"
        }
        var result = "WIFI:T:\(type);S:\(escape(ssid));"
        if type != "nopass" && !key.isEmpty {
            result += "P:\(escape(key));"
        }
        if hidden {
            result += "H:true;"
        }
        result += ";"
        return result
    }
}

// MARK: - F2.5 Wireless (`wifi.*`, `lpm.*`)

enum WifiIfaceRole: Equatable, Hashable, Sendable {
    case main
    case guest
    case iot

    var title: String {
        switch self {
        case .main: return "主网络"
        case .guest: return "访客网络"
        case .iot: return "IoT 网络"
        }
    }
}

struct WifiChannelInfo: Codable, Equatable, Hashable, Identifiable, Sendable {
    let channel: Int
    let dfs: Bool
    let psc: Bool

    var id: Int { channel }

    init(channel: Int, dfs: Bool = false, psc: Bool = false) {
        self.channel = channel
        self.dfs = dfs
        self.psc = psc
    }

    enum CodingKeys: String, CodingKey {
        case channel
        case dfs
        case psc
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.channel = container.decodeLossyIntValue(forKey: .channel)
        self.dfs = container.decodeFlexibleBoolValue(forKey: .dfs, default: false)
        self.psc = container.decodeFlexibleBoolValue(forKey: .psc, default: false)
    }
}

struct WifiChannelOption: Equatable, Hashable, Identifiable, Sendable {
    let channel: Int
    let dfs: Bool
    let label: String

    var id: Int { channel }
}

struct WifiIfaceConfig: Codable, Equatable, Hashable, Identifiable, Sendable {
    let name: String
    let `init`: Bool
    let enabled: Bool
    let guest: Bool
    let iot: Bool
    let ssid: String
    let encryption: String
    let encryptions: [String]?
    let key: String
    let hidden: Bool
    let randomBssid: Bool
    let bssid: String?

    var id: String { name }

    var role: WifiIfaceRole {
        if guest { return .guest }
        if iot { return .iot }
        return .main
    }

    init(
        name: String,
        `init`: Bool = false,
        enabled: Bool = false,
        guest: Bool = false,
        iot: Bool = false,
        ssid: String = "",
        encryption: String = "none",
        encryptions: [String]? = nil,
        key: String = "",
        hidden: Bool = false,
        randomBssid: Bool = false,
        bssid: String? = nil
    ) {
        self.name = name
        self.`init` = `init`
        self.enabled = enabled
        self.guest = guest
        self.iot = iot
        self.ssid = ssid
        self.encryption = encryption
        self.encryptions = encryptions
        self.key = key
        self.hidden = hidden
        self.randomBssid = randomBssid
        self.bssid = bssid
    }

    enum CodingKeys: String, CodingKey {
        case name
        case `init`
        case enabled
        case guest
        case iot
        case ssid
        case encryption
        case encryptions
        case key
        case hidden
        case randomBssid = "random_bssid"
        case bssid
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.name = (try? container.decode(String.self, forKey: .name)) ?? ""
        self.`init` = container.decodeFlexibleBoolValue(forKey: .`init`, default: false)
        self.enabled = container.decodeFlexibleBoolValue(forKey: .enabled, default: false)
        self.guest = container.decodeFlexibleBoolValue(forKey: .guest, default: false)
        self.iot = container.decodeFlexibleBoolValue(forKey: .iot, default: false)
        self.ssid = (try? container.decode(String.self, forKey: .ssid)) ?? ""
        self.encryption = (try? container.decode(String.self, forKey: .encryption)) ?? "none"
        self.encryptions = try? container.decodeIfPresent([String].self, forKey: .encryptions)
        self.key = (try? container.decode(String.self, forKey: .key)) ?? ""
        self.hidden = container.decodeFlexibleBoolValue(forKey: .hidden, default: false)
        self.randomBssid = container.decodeFlexibleBoolValue(forKey: .randomBssid, default: false)
        self.bssid = try? container.decodeIfPresent(String.self, forKey: .bssid)
    }
}

struct WifiBandMode: Codable, Equatable, Hashable, Sendable {
    let useband: String?
    let usemode: String?
}

struct WifiBandConfig: Codable, Equatable, Hashable, Identifiable, Sendable {
    let band: String
    let device: String
    let txpower: String
    let hwmode: String
    let hwmodes: [String]
    let htmode: String
    let htmodes: [String: FlexibleIntOrBool]
    let channel: Int
    let channels: [WifiChannelInfo]
    let encryptions: [String]
    let ifaces: [WifiIfaceConfig]

    var id: String { device.isEmpty ? normalizedBand : device }

    var normalizedBand: String { band.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }

    var isSupportedMT3600BEBand: Bool {
        normalizedBand == "2g" || normalizedBand == "5g"
    }

    var bandSortRank: Int {
        switch normalizedBand {
        case "2g": return 0
        case "5g": return 1
        case "6g": return 2
        default: return 3
        }
    }

    var displayBandTitle: String {
        switch normalizedBand {
        case "2g": return "2.4 GHz"
        case "5g": return "5 GHz"
        case "6g": return "6 GHz"
        case "s1g": return "Sub-1 GHz"
        default: return band
        }
    }

    var mainIface: WifiIfaceConfig? {
        ifaces.first(where: { !$0.guest && !$0.iot })
    }

    var guestIface: WifiIfaceConfig? {
        ifaces.first(where: \.guest)
    }

    var iotIface: WifiIfaceConfig? {
        ifaces.first(where: \.iot)
    }

    func effectiveEncryptions(for iface: WifiIfaceConfig? = nil) -> [String] {
        if !encryptions.isEmpty {
            return encryptions
        }
        if let ifaceEncryptions = iface?.encryptions, !ifaceEncryptions.isEmpty {
            return ifaceEncryptions
        }
        return WifiValidation.defaultEncryptions
    }

    /// Computes valid channel widths from `htmodes[selectedHwmode]` as powers of 2 (`10 * 2^k` from 20 up to `maxBW`)
    /// plus `"auto"` when `htmodes["auto"]?.boolValue == true`.
    func htmodeOptions(for selectedHwmode: String) -> [String] {
        var options: [String] = []
        if let maxBW = htmodes[selectedHwmode]?.intValue, maxBW >= 20 {
            var bw = 20
            while bw <= maxBW {
                options.append(String(bw))
                bw *= 2
            }
        }
        if htmodes["auto"]?.boolValue == true {
            options.append("auto")
        }
        if options.isEmpty && !htmode.isEmpty {
            options.append(htmode)
        }
        return options
    }

    /// Filters non-zero channels for the selected bandwidth (`htmode`) and `dfsSupport`, matching MT3600BE WebUI rules.
    func availableChannels(for selectedHtmode: String, dfsSupport: Bool) -> [WifiChannelInfo] {
        let filteredByBW: [WifiChannelInfo]
        if normalizedBand == "5g" {
            let numericDigits = selectedHtmode.filter(\.isNumber)
            let bw = Int(numericDigits) ?? 0
            let groupSize = bw / 20
            let channelGroups: [Int] = [
                36, 40, 44, 48,
                52, 56, 60, 64,
                100, 104, 108, 112,
                116, 120, 124, 128,
                132, 136, 140, 144,
                149, 153, 157, 161, 165
            ]
            let groupCountByBW: [Int: Int] = [40: 12, 80: 6, 160: 2]

            if groupSize > 1, let groupCount = groupCountByBW[bw] {
                let channelMap = Dictionary(uniqueKeysWithValues: channels.map { ($0.channel, $0) })
                var matched: [WifiChannelInfo] = []
                let limit = min(groupCount * groupSize, channelGroups.count)
                var index = 0
                while index + groupSize <= limit {
                    let slice = channelGroups[index..<(index + groupSize)]
                    if slice.allSatisfy({ channelMap[$0] != nil }) {
                        for ch in slice {
                            if let info = channelMap[ch] {
                                matched.append(info)
                            }
                        }
                    }
                    index += groupSize
                }
                filteredByBW = matched
            } else {
                filteredByBW = channels
            }
        } else {
            filteredByBW = channels
        }

        let filteredByDFS: [WifiChannelInfo]
        if normalizedBand == "5g" {
            filteredByDFS = filteredByBW.filter { dfsSupport || !$0.dfs }
        } else {
            filteredByDFS = filteredByBW
        }

        return filteredByDFS.sorted { $0.channel < $1.channel }
    }

    func channelOptions(for selectedHtmode: String, dfsSupport: Bool) -> [WifiChannelOption] {
        var result = [WifiChannelOption(channel: 0, dfs: false, label: "自动")]
        let numericDigits = selectedHtmode.filter(\.isNumber)
        let is160 = numericDigits == "160"
        for info in availableChannels(for: selectedHtmode, dfsSupport: dfsSupport) {
            let suffix = (normalizedBand == "5g" && info.dfs && !is160) ? " (DFS)" : ""
            result.append(WifiChannelOption(channel: info.channel, dfs: info.dfs, label: "\(info.channel)\(suffix)"))
        }
        return result
    }

    init(
        band: String,
        device: String,
        txpower: String = "Max",
        hwmode: String = "",
        hwmodes: [String] = [],
        htmode: String = "auto",
        htmodes: [String: FlexibleIntOrBool] = [:],
        channel: Int = 0,
        channels: [WifiChannelInfo] = [],
        encryptions: [String] = [],
        ifaces: [WifiIfaceConfig] = []
    ) {
        self.band = band
        self.device = device
        self.txpower = txpower
        self.hwmode = hwmode
        self.hwmodes = hwmodes
        self.htmode = htmode
        self.htmodes = htmodes
        self.channel = channel
        self.channels = channels
        self.encryptions = encryptions
        self.ifaces = ifaces
    }

    enum CodingKeys: String, CodingKey {
        case band
        case device
        case txpower
        case hwmode
        case hwmodes
        case htmode
        case htmodes
        case channel
        case channels
        case encryptions
        case ifaces
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.band = (try? container.decode(String.self, forKey: .band)) ?? ""
        self.device = (try? container.decode(String.self, forKey: .device)) ?? ""
        self.txpower = (try? container.decode(String.self, forKey: .txpower)) ?? "Max"
        self.hwmode = (try? container.decode(String.self, forKey: .hwmode)) ?? ""
        self.hwmodes = (try? container.decodeIfPresent([String].self, forKey: .hwmodes)) ?? []
        self.htmode = (try? container.decode(String.self, forKey: .htmode)) ?? "auto"
        self.htmodes = (try? container.decodeIfPresent([String: FlexibleIntOrBool].self, forKey: .htmodes)) ?? [:]
        self.channel = container.decodeLossyIntValue(forKey: .channel, default: 0)
        self.channels = (try? container.decodeIfPresent([WifiChannelInfo].self, forKey: .channels)) ?? []
        self.encryptions = (try? container.decodeIfPresent([String].self, forKey: .encryptions)) ?? []
        self.ifaces = (try? container.decodeIfPresent([WifiIfaceConfig].self, forKey: .ifaces)) ?? []
    }
}

struct WifiGetConfigResponse: Decodable, Equatable, Sendable {
    let res: [WifiBandConfig]
    let bandmode: WifiBandMode?
    let wirelessCountry: String?
    let dfsSupport: Bool?

    init(
        res: [WifiBandConfig] = [],
        bandmode: WifiBandMode? = nil,
        wirelessCountry: String? = nil,
        dfsSupport: Bool? = nil
    ) {
        self.res = res
        self.bandmode = bandmode
        self.wirelessCountry = wirelessCountry
        self.dfsSupport = dfsSupport
    }

    enum CodingKeys: String, CodingKey {
        case res
        case bandmode
        case wirelessCountry = "wireless_country"
        case dfsSupport = "dfs_support"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.res = (try? container.decodeIfPresent([WifiBandConfig].self, forKey: .res)) ?? []
        self.bandmode = (try? container.decodeIfPresent(EmptyArrayOrObject<WifiBandMode>.self, forKey: .bandmode))?.value
        self.wirelessCountry = try? container.decodeIfPresent(String.self, forKey: .wirelessCountry)
        self.dfsSupport = container.decodeFlexibleOptionalBool(forKey: .dfsSupport)
    }
}

struct WifiSetConfigParams: Encodable, Equatable, Sendable {
    let `init`: Bool
    let ifaceName: String
    let enabled: Bool?
    let ssid: String?
    let encryption: String?
    let key: String?
    let hidden: Bool?
    let randomBssid: Bool?
    let device: String?
    let txpower: String?
    let hwmode: String?
    let htmode: String?
    let chan6gOnlyPsc: Bool?
    let channel: Int?
    let usemode: String?

    init(
        `init`: Bool,
        ifaceName: String,
        enabled: Bool? = nil,
        ssid: String? = nil,
        encryption: String? = nil,
        key: String? = nil,
        hidden: Bool? = nil,
        randomBssid: Bool? = nil,
        device: String? = nil,
        txpower: String? = nil,
        hwmode: String? = nil,
        htmode: String? = nil,
        chan6gOnlyPsc: Bool? = nil,
        channel: Int? = nil,
        usemode: String? = nil
    ) {
        self.`init` = `init`
        self.ifaceName = ifaceName
        self.enabled = enabled
        self.ssid = ssid
        self.encryption = encryption
        self.key = key
        self.hidden = hidden
        self.randomBssid = randomBssid
        self.device = device
        self.txpower = txpower
        self.hwmode = hwmode
        self.htmode = htmode
        self.chan6gOnlyPsc = chan6gOnlyPsc
        self.channel = channel
        self.usemode = usemode
    }

    enum CodingKeys: String, CodingKey {
        case `init`
        case ifaceName = "iface_name"
        case enabled
        case ssid
        case encryption
        case key
        case hidden
        case randomBssid = "random_bssid"
        case device
        case txpower
        case hwmode
        case htmode
        case chan6gOnlyPsc = "chan_6g_only_psc"
        case channel
        case usemode
    }
}

struct WifiSetTxPowerParams: Encodable, Equatable, Sendable {
    let device: String
    let txpower: String
}

struct WifiStatusItem: Decodable, Equatable, Hashable, Identifiable, Sendable {
    let name: String
    let state: String
    let band: String?
    let channel: Int?

    var id: String { "\(name)-\(band ?? "")" }

    var normalizedBand: String? {
        band?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    var isSupportedMT3600BEStatus: Bool {
        if let normalizedBand, !normalizedBand.isEmpty {
            return normalizedBand == "2g" || normalizedBand == "5g"
        }
        return name.lowercased() != "halow0"
    }

    var stateTitle: String {
        switch state.lowercased() {
        case "ready": return "就绪"
        case "starting": return "启动中"
        case "cac": return "DFS 雷达检测中"
        case "conflict": return "信道冲突"
        default: return state
        }
    }

    init(name: String, state: String, band: String? = nil, channel: Int? = nil) {
        self.name = name
        self.state = state
        self.band = band
        self.channel = channel
    }

    enum CodingKeys: String, CodingKey {
        case name
        case state
        case band
        case channel
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.name = (try? container.decode(String.self, forKey: .name)) ?? ""
        self.state = (try? container.decode(String.self, forKey: .state)) ?? ""
        self.band = try? container.decodeIfPresent(String.self, forKey: .band)
        self.channel = container.decodeLossyOptionalInt(forKey: .channel)
    }
}

struct WifiStatusResponse: Decodable, Equatable, Sendable {
    let res: [WifiStatusItem]

    init(res: [WifiStatusItem] = []) {
        self.res = res
    }

    enum CodingKeys: String, CodingKey {
        case res
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.res = (try? container.decodeIfPresent([WifiStatusItem].self, forKey: .res)) ?? []
    }

    func filteredItems(supportedDevices: Set<String> = []) -> [WifiStatusItem] {
        res.filter { item in
            guard item.isSupportedMT3600BEStatus else { return false }
            if supportedDevices.isEmpty {
                return true
            }
            if let band = item.normalizedBand, (band == "2g" || band == "5g") {
                return true
            }
            return supportedDevices.contains(item.name)
        }
    }
}

struct WifiMLOIface: Codable, Equatable, Hashable, Identifiable, Sendable {
    let name: String
    let `init`: Bool
    let mloEnable: Bool
    let mloBand: [String]
    let ssid: String
    let encryption: String
    let encryptions: [String]?
    let key: String
    let hidden: Bool
    let randomBssid: Bool?
    let guest: Bool?

    var id: String { name }

    init(
        name: String = "mld0",
        `init`: Bool = false,
        mloEnable: Bool = false,
        mloBand: [String] = ["2g", "5g"],
        ssid: String = "",
        encryption: String = "sae-mixed",
        encryptions: [String]? = nil,
        key: String = "",
        hidden: Bool = false,
        randomBssid: Bool? = nil,
        guest: Bool? = nil
    ) {
        self.name = name
        self.`init` = `init`
        self.mloEnable = mloEnable
        self.mloBand = mloBand
        self.ssid = ssid
        self.encryption = encryption
        self.encryptions = encryptions
        self.key = key
        self.hidden = hidden
        self.randomBssid = randomBssid
        self.guest = guest
    }

    enum CodingKeys: String, CodingKey {
        case name
        case `init`
        case mloEnable = "mlo_enable"
        case mloBand = "mlo_band"
        case ssid
        case encryption
        case encryptions
        case key
        case hidden
        case randomBssid = "random_bssid"
        case guest
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.name = (try? container.decode(String.self, forKey: .name)) ?? "mld0"
        self.`init` = container.decodeFlexibleBoolValue(forKey: .`init`, default: false)
        self.mloEnable = container.decodeFlexibleBoolValue(forKey: .mloEnable, default: false)
        self.mloBand = (try? container.decodeIfPresent([String].self, forKey: .mloBand)) ?? []
        self.ssid = (try? container.decode(String.self, forKey: .ssid)) ?? ""
        self.encryption = (try? container.decode(String.self, forKey: .encryption)) ?? "sae-mixed"
        self.encryptions = try? container.decodeIfPresent([String].self, forKey: .encryptions)
        self.key = (try? container.decode(String.self, forKey: .key)) ?? ""
        self.hidden = container.decodeFlexibleBoolValue(forKey: .hidden, default: false)
        self.randomBssid = container.decodeFlexibleOptionalBool(forKey: .randomBssid)
        self.guest = container.decodeFlexibleOptionalBool(forKey: .guest)
    }
}

struct WifiMLOResult: Decodable, Equatable, Sendable {
    let mloBandsupport: [String]
    let randomBssid: Bool?
    let encryptions: [String]
    let ifaces: [WifiMLOIface]

    var primaryIface: WifiMLOIface? {
        ifaces.first(where: { $0.name == "mld0" }) ?? ifaces.first
    }

    var supportedMT3600BEBands: [String] {
        Self.sortedBands(mloBandsupport.filter { ["2g", "5g"].contains($0.lowercased()) })
    }

    func effectiveRandomBssid(for iface: WifiMLOIface) -> Bool {
        iface.randomBssid ?? randomBssid ?? true
    }

    func effectiveEncryptions(for iface: WifiMLOIface) -> [String] {
        if !encryptions.isEmpty {
            return encryptions
        }
        if let ifaceEncryptions = iface.encryptions, !ifaceEncryptions.isEmpty {
            return ifaceEncryptions
        }
        return WifiValidation.defaultEncryptions
    }

    static func sortedBands(_ bands: [String]) -> [String] {
        bands
            .map { $0.lowercased() }
            .sorted { lhs, rhs in
                let lNum = Int(lhs.filter(\.isNumber)) ?? Int.max
                let rNum = Int(rhs.filter(\.isNumber)) ?? Int.max
                if lNum != rNum {
                    return lNum < rNum
                }
                return lhs < rhs
            }
    }

    init(
        mloBandsupport: [String] = ["2g", "5g"],
        randomBssid: Bool? = nil,
        encryptions: [String] = [],
        ifaces: [WifiMLOIface] = []
    ) {
        self.mloBandsupport = mloBandsupport
        self.randomBssid = randomBssid
        self.encryptions = encryptions
        self.ifaces = ifaces
    }

    enum CodingKeys: String, CodingKey {
        case mloBandsupport = "mlo_bandsupport"
        case randomBssid = "random_bssid"
        case encryptions
        case ifaces
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.mloBandsupport = (try? container.decodeIfPresent([String].self, forKey: .mloBandsupport)) ?? []
        self.randomBssid = container.decodeFlexibleOptionalBool(forKey: .randomBssid)
        self.encryptions = (try? container.decodeIfPresent([String].self, forKey: .encryptions)) ?? []
        self.ifaces = (try? container.decodeIfPresent([WifiMLOIface].self, forKey: .ifaces)) ?? []
    }
}

struct WifiMLOConfigResponse: Decodable, Equatable, Sendable {
    let res: WifiMLOResult?

    init(res: WifiMLOResult? = nil) {
        self.res = res
    }

    enum CodingKeys: String, CodingKey {
        case res
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.res = (try? container.decodeIfPresent(EmptyArrayOrObject<WifiMLOResult>.self, forKey: .res))?.value
    }
}

struct WifiSetMLOConfigParams: Encodable, Equatable, Sendable {
    let `init`: Bool
    let name: String
    let mloEnable: Bool?
    let mloBand: [String]?
    let ssid: String?
    let encryption: String?
    let key: String?
    let hidden: Bool?
    let randomBssid: Bool?

    init(
        `init`: Bool,
        name: String = "mld0",
        mloEnable: Bool? = nil,
        mloBand: [String]? = nil,
        ssid: String? = nil,
        encryption: String? = nil,
        key: String? = nil,
        hidden: Bool? = nil,
        randomBssid: Bool? = nil
    ) {
        self.`init` = `init`
        self.name = name
        self.mloEnable = mloEnable
        self.mloBand = mloBand
        self.ssid = ssid
        self.encryption = encryption
        self.key = key
        self.hidden = hidden
        self.randomBssid = randomBssid
    }

    enum CodingKeys: String, CodingKey {
        case `init`
        case name
        case mloEnable = "mlo_enable"
        case mloBand = "mlo_band"
        case ssid
        case encryption
        case key
        case hidden
        case randomBssid = "random_bssid"
    }
}

struct WifiEnvironmentConfig: Codable, Equatable, Sendable {
    let useEnvironment: Int

    init(useEnvironment: Int = 0) {
        self.useEnvironment = useEnvironment
    }

    enum CodingKeys: String, CodingKey {
        case useEnvironment = "use_environment"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.useEnvironment = container.decodeLossyIntValue(forKey: .useEnvironment, default: 0)
    }
}

struct LPMStatusResponse: Decodable, Equatable, Sendable {
    let wifiSleep: Int?

    var isWifiSleep: Bool {
        (wifiSleep ?? 0) == 1
    }

    enum CodingKeys: String, CodingKey {
        case wifiSleep = "wifi_sleep"
    }

    init(wifiSleep: Int? = nil) {
        self.wifiSleep = wifiSleep
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.wifiSleep = container.decodeLossyOptionalInt(forKey: .wifiSleep)
    }
}

// MARK: - F2.6 EasyMesh (`mesh.*`)

enum MeshMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case controller
    case agent

    var id: String { rawValue }

    var title: String {
        switch self {
        case .controller:
            return "主路由 (Controller)"
        case .agent:
            return "子节点 (Agent)"
        }
    }
}

struct MeshConfigResponse: Codable, Equatable, Sendable {
    let enabled: Bool
    let mode: String

    var normalizedMode: MeshMode {
        MeshMode(rawValue: mode.lowercased()) ?? .controller
    }

    init(enabled: Bool = false, mode: String = "controller") {
        self.enabled = enabled
        self.mode = mode
    }

    enum CodingKeys: String, CodingKey {
        case enabled
        case mode
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.enabled = container.decodeFlexibleBoolValue(forKey: .enabled, default: false)
        self.mode = (try? container.decodeIfPresent(String.self, forKey: .mode)) ?? ""
    }
}

struct MeshSetConfigParams: Encodable, Equatable, Sendable {
    let enabled: Bool
    let mode: String
}

struct MeshSetConfigResponse: Decodable, Equatable, Sendable {
    let ip: String?
}

struct MeshBackhaulConnection: Decodable, Equatable, Sendable {
    let status: String?
    let type: String?
    let signal: Int?

    enum CodingKeys: String, CodingKey {
        case status
        case type
        case signal
    }

    init(status: String? = nil, type: String? = nil, signal: Int? = nil) {
        self.status = status
        self.type = type
        self.signal = signal
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.status = try? container.decodeIfPresent(String.self, forKey: .status)
        self.type = try? container.decodeIfPresent(String.self, forKey: .type)
        self.signal = container.decodeLossyOptionalInt(forKey: .signal)
    }
}

struct MeshTopologyOptimizationState: Decodable, Equatable, Sendable {
    let state: String?
}

struct MeshUpgradeProgressItem: Decodable, Equatable, Sendable {
    let status: Int?
    let percent: Int?

    var statusDescription: String {
        switch status {
        case 0: return "准备升级"
        case 1: return "正在下载 (\(percent ?? 0)%)"
        case 2: return "下载失败"
        case 3: return "下载完成"
        case 4: return "固件校验成功"
        case 5: return "固件校验失败"
        case 6: return "正在刷写升级"
        case 10: return "已是最新版本"
        default: return status.map { "状态 \($0)" } ?? "未知"
        }
    }

    var isInProgress: Bool {
        status == 0 || status == 1 || status == 3 || status == 4 || status == 6
    }

    init(status: Int? = nil, percent: Int? = nil) {
        self.status = status
        self.percent = percent
    }

    enum CodingKeys: String, CodingKey {
        case status
        case percent
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.status = container.decodeLossyOptionalInt(forKey: .status)
        self.percent = container.decodeLossyOptionalInt(forKey: .percent)
    }
}

struct MeshOnboardingCode: Decodable, Equatable, Sendable {
    let remain: Int?
    let code: String?

    enum CodingKeys: String, CodingKey {
        case remain
        case code
    }

    init(remain: Int? = nil, code: String? = nil) {
        self.remain = remain
        self.code = code
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.remain = container.decodeLossyOptionalInt(forKey: .remain)
        self.code = try? container.decodeIfPresent(String.self, forKey: .code)
    }
}

struct MeshConnectionStatusResponse: Decodable, Equatable, Sendable {
    let initialized: Bool?
    let connection: MeshBackhaulConnection?
    let topologyOptimization: MeshTopologyOptimizationState?
    let upgradeStatus: [String: MeshUpgradeProgressItem]?
    let pairingStatus: String?
    let onbdCode: MeshOnboardingCode?
    let aw: Bool?
    let cntrMac: String?
    let awEnabled: Bool?

    var upgradeStatusByUpperMAC: [String: MeshUpgradeProgressItem] {
        guard let upgradeStatus else { return [:] }
        var normalized: [String: MeshUpgradeProgressItem] = [:]
        for (mac, item) in upgradeStatus {
            normalized[mac.uppercased()] = item
        }
        return normalized
    }

    init(
        initialized: Bool? = nil,
        connection: MeshBackhaulConnection? = nil,
        topologyOptimization: MeshTopologyOptimizationState? = nil,
        upgradeStatus: [String: MeshUpgradeProgressItem]? = nil,
        pairingStatus: String? = nil,
        onbdCode: MeshOnboardingCode? = nil,
        aw: Bool? = nil,
        cntrMac: String? = nil,
        awEnabled: Bool? = nil
    ) {
        self.initialized = initialized
        self.connection = connection
        self.topologyOptimization = topologyOptimization
        self.upgradeStatus = upgradeStatus
        self.pairingStatus = pairingStatus
        self.onbdCode = onbdCode
        self.aw = aw
        self.cntrMac = cntrMac
        self.awEnabled = awEnabled
    }

    enum CodingKeys: String, CodingKey {
        case initialized
        case connection
        case topologyOptimization = "topology_optimization"
        case upgradeStatus = "upgrade_status"
        case pairingStatus = "pairing_status"
        case onbdCode = "onbd_code"
        case aw
        case cntrMac = "cntr_mac"
        case awEnabled = "aw_enabled"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.initialized = container.decodeFlexibleOptionalBool(forKey: .initialized)
        self.connection = (try? container.decodeIfPresent(EmptyArrayOrObject<MeshBackhaulConnection>.self, forKey: .connection))?.value
        self.topologyOptimization = (try? container.decodeIfPresent(EmptyArrayOrObject<MeshTopologyOptimizationState>.self, forKey: .topologyOptimization))?.value
        self.upgradeStatus = (try? container.decodeIfPresent(EmptyArrayOrObject<[String: MeshUpgradeProgressItem]>.self, forKey: .upgradeStatus))?.value
        self.pairingStatus = try? container.decodeIfPresent(String.self, forKey: .pairingStatus)
        self.onbdCode = (try? container.decodeIfPresent(EmptyArrayOrObject<MeshOnboardingCode>.self, forKey: .onbdCode))?.value
        self.aw = container.decodeFlexibleOptionalBool(forKey: .aw)
        self.cntrMac = try? container.decodeIfPresent(String.self, forKey: .cntrMac)
        self.awEnabled = container.decodeFlexibleOptionalBool(forKey: .awEnabled)
    }
}

struct MeshNodeLEDProperty: Decodable, Equatable, Sendable {
    let enabled: Bool?

    init(enabled: Bool? = nil) {
        self.enabled = enabled
    }

    enum CodingKeys: String, CodingKey {
        case enabled
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.enabled = container.decodeFlexibleOptionalBool(forKey: .enabled)
    }
}

struct MeshNodeProperties: Decodable, Equatable, Sendable {
    let led: MeshNodeLEDProperty?

    init(led: MeshNodeLEDProperty? = nil) {
        self.led = led
    }

    enum CodingKeys: String, CodingKey {
        case led
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.led = (try? container.decodeIfPresent(EmptyArrayOrObject<MeshNodeLEDProperty>.self, forKey: .led))?.value
    }
}

struct MeshNodeClient: Decodable, Equatable, Hashable, Identifiable, Sendable {
    let mac: String
    var id: String { mac.uppercased() }
}

struct FlattenedMeshNode: Identifiable, Equatable, Sendable {
    let node: MeshTopologyNode
    let level: Int
    let parentMAC: String?
    let parentName: String?

    var id: String { node.id }
}

struct MeshTopologyNode: Decodable, Equatable, Identifiable, Sendable {
    let mac: String
    let factoryMac: String?
    let nodeName: String?
    let hostname: String?
    let model: String?
    let ip: String?
    let redirectHttps: Bool?
    let httpPort: Int?
    let adminPanel: Bool?
    let firmwareVersion: String?
    let uptime: Int?
    let level: Int?
    let online: Bool
    let connection: String?
    let signal: Int?
    let properties: MeshNodeProperties?
    let clients: [MeshNodeClient]
    let sonNodes: [MeshTopologyNode]

    var id: String { mac.uppercased() }

    var displayName: String {
        if let nodeName, !nodeName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return nodeName
        }
        if let hostname, !hostname.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return hostname
        }
        if let model, !model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return model
        }
        return mac
    }

    var ledEnabled: Bool? {
        properties?.led?.enabled
    }

    var sonNodesCount: Int {
        sonNodes.reduce(sonNodes.count) { $0 + $1.sonNodesCount }
    }

    func flattenedNodes(level: Int = 0, parentMAC: String? = nil, parentName: String? = nil) -> [FlattenedMeshNode] {
        let currentLevel = self.level ?? level
        var result = [
            FlattenedMeshNode(
                node: self,
                level: currentLevel,
                parentMAC: parentMAC,
                parentName: parentName
            )
        ]
        for child in sonNodes {
            result.append(
                contentsOf: child.flattenedNodes(
                    level: currentLevel + 1,
                    parentMAC: mac,
                    parentName: displayName
                )
            )
        }
        return result
    }

    init(
        mac: String,
        factoryMac: String? = nil,
        nodeName: String? = nil,
        hostname: String? = nil,
        model: String? = nil,
        ip: String? = nil,
        redirectHttps: Bool? = nil,
        httpPort: Int? = nil,
        adminPanel: Bool? = nil,
        firmwareVersion: String? = nil,
        uptime: Int? = nil,
        level: Int? = nil,
        online: Bool = true,
        connection: String? = nil,
        signal: Int? = nil,
        properties: MeshNodeProperties? = nil,
        clients: [MeshNodeClient] = [],
        sonNodes: [MeshTopologyNode] = []
    ) {
        self.mac = mac
        self.factoryMac = factoryMac
        self.nodeName = nodeName
        self.hostname = hostname
        self.model = model
        self.ip = ip
        self.redirectHttps = redirectHttps
        self.httpPort = httpPort
        self.adminPanel = adminPanel
        self.firmwareVersion = firmwareVersion
        self.uptime = uptime
        self.level = level
        self.online = online
        self.connection = connection
        self.signal = signal
        self.properties = properties
        self.clients = clients
        self.sonNodes = sonNodes
    }

    enum CodingKeys: String, CodingKey {
        case mac
        case factoryMac = "factory_mac"
        case nodeName = "node_name"
        case hostname
        case model
        case ip
        case redirectHttps = "redirect_https"
        case httpPort = "http_port"
        case adminPanel = "admin_panel"
        case firmwareVersion = "firmware_version"
        case uptime
        case level
        case online
        case connection
        case signal
        case properties
        case clients
        case sonNodes = "son_nodes"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.mac = (try? container.decode(String.self, forKey: .mac)) ?? ""
        self.factoryMac = try? container.decodeIfPresent(String.self, forKey: .factoryMac)
        self.nodeName = try? container.decodeIfPresent(String.self, forKey: .nodeName)
        self.hostname = try? container.decodeIfPresent(String.self, forKey: .hostname)
        self.model = try? container.decodeIfPresent(String.self, forKey: .model)
        self.ip = try? container.decodeIfPresent(String.self, forKey: .ip)
        self.redirectHttps = container.decodeFlexibleOptionalBool(forKey: .redirectHttps)
        self.httpPort = container.decodeLossyOptionalInt(forKey: .httpPort)
        self.adminPanel = container.decodeFlexibleOptionalBool(forKey: .adminPanel)
        self.firmwareVersion = try? container.decodeIfPresent(String.self, forKey: .firmwareVersion)
        self.uptime = container.decodeLossyOptionalInt(forKey: .uptime)
        self.level = container.decodeLossyOptionalInt(forKey: .level)
        self.online = container.decodeFlexibleBoolValue(forKey: .online, default: false)
        self.connection = try? container.decodeIfPresent(String.self, forKey: .connection)
        self.signal = container.decodeLossyOptionalInt(forKey: .signal)
        self.properties = (try? container.decodeIfPresent(EmptyArrayOrObject<MeshNodeProperties>.self, forKey: .properties))?.value
        self.clients = (try? container.decodeIfPresent([MeshNodeClient].self, forKey: .clients)) ?? []
        self.sonNodes = (try? container.decodeIfPresent([MeshTopologyNode].self, forKey: .sonNodes)) ?? []
    }
}

struct MeshLANStatusResponse: Decodable, Equatable, Sendable {
    let ip: String?
    let mask: Int?
    let dns: [String]
    let gateway: String?

    init(ip: String? = nil, mask: Int? = nil, dns: [String] = [], gateway: String? = nil) {
        self.ip = ip
        self.mask = mask
        self.dns = dns
        self.gateway = gateway
    }

    enum CodingKeys: String, CodingKey {
        case ip
        case mask
        case dns
        case gateway
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.ip = try? container.decodeIfPresent(String.self, forKey: .ip)
        self.mask = container.decodeLossyOptionalInt(forKey: .mask)
        self.dns = (try? container.decodeIfPresent([String].self, forKey: .dns)) ?? []
        self.gateway = try? container.decodeIfPresent(String.self, forKey: .gateway)
    }
}

struct MeshScanNode: Decodable, Equatable, Hashable, Identifiable, Sendable {
    let mac: String
    let signal: Int?
    let name: String?
    let hostname: String?
    let model: String?

    var id: String { mac.uppercased() }

    var displayName: String {
        if let name, !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return name
        }
        if let hostname, !hostname.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return hostname
        }
        if let model, !model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return model
        }
        return mac
    }

    init(mac: String, signal: Int? = nil, name: String? = nil, hostname: String? = nil, model: String? = nil) {
        self.mac = mac
        self.signal = signal
        self.name = name
        self.hostname = hostname
        self.model = model
    }

    enum CodingKeys: String, CodingKey {
        case mac
        case signal
        case name
        case hostname
        case model
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.mac = (try? container.decode(String.self, forKey: .mac)) ?? ""
        self.signal = container.decodeLossyOptionalInt(forKey: .signal)
        self.name = try? container.decodeIfPresent(String.self, forKey: .name)
        self.hostname = try? container.decodeIfPresent(String.self, forKey: .hostname)
        self.model = try? container.decodeIfPresent(String.self, forKey: .model)
    }
}

struct MeshOnboardingScanStatusResponse: Decodable, Equatable, Sendable {
    let status: String
    let nodes: [MeshScanNode]

    init(status: String = "idle", nodes: [MeshScanNode] = []) {
        self.status = status
        self.nodes = nodes
    }

    enum CodingKeys: String, CodingKey {
        case status
        case nodes
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.status = (try? container.decodeIfPresent(String.self, forKey: .status)) ?? ""
        self.nodes = (try? container.decodeIfPresent([MeshScanNode].self, forKey: .nodes)) ?? []
    }
}

struct MeshMacListParams: Encodable, Equatable, Sendable {
    let maclist: [String]
}

struct MeshNodeLEDParams: Encodable, Equatable, Sendable {
    let enabled: Bool
}

struct MeshNodeOptFunction: Encodable, Equatable, Sendable {
    let function: String
    let params: MeshNodeLEDParams
}

struct MeshNodeOptParams: Encodable, Equatable, Sendable {
    let mac: String
    let opts: [MeshNodeOptFunction]
}

struct MeshSetNodeNameParams: Encodable, Equatable, Sendable {
    let mac: String
    let nodeName: String

    enum CodingKeys: String, CodingKey {
        case mac
        case nodeName = "node_name"
    }
}

struct MeshFirmwareVersionItem: Decodable, Equatable, Identifiable, Sendable {
    let mac: String
    let currentVersion: String?
    let newVersion: String?
    let releaseNote: String?
    let releaseNoteCn: String?

    var id: String { mac.uppercased() }

    var hasUpdate: Bool {
        guard let newVersion, !newVersion.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return false
        }
        return newVersion != currentVersion
    }

    init(
        mac: String,
        currentVersion: String? = nil,
        newVersion: String? = nil,
        releaseNote: String? = nil,
        releaseNoteCn: String? = nil
    ) {
        self.mac = mac
        self.currentVersion = currentVersion
        self.newVersion = newVersion
        self.releaseNote = releaseNote
        self.releaseNoteCn = releaseNoteCn
    }

    enum CodingKeys: String, CodingKey {
        case mac
        case currentVersion = "current_version"
        case newVersion = "new_version"
        case releaseNote = "release_note"
        case releaseNoteCn = "release_note_cn"
    }
}

struct MeshFirmwareVersionsResponse: Decodable, Equatable, Sendable {
    let versions: [MeshFirmwareVersionItem]

    init(versions: [MeshFirmwareVersionItem] = []) {
        self.versions = versions
    }

    enum CodingKeys: String, CodingKey {
        case versions
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.versions = (try? container.decodeIfPresent([MeshFirmwareVersionItem].self, forKey: .versions)) ?? []
    }
}

struct MeshUpgradeStartParams: Encodable, Equatable, Sendable {
    let mac: String
}
