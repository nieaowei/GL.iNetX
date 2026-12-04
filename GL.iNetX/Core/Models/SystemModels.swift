import Foundation

// MARK: - Tolerant Codable Primitives

private struct AnyCodingKey: CodingKey {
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

/// Marker protocol for RPC `Result` types that can be synthesized from a JSON `"result": null` response.
protocol NullResultRepresentable {
    static var nullResultValue: Self { get }
}

/// Decodes `{}` / `[]` / `null` cleanly for void/mutating JSON-RPC methods.
struct EmptyRPCResult: Codable, Equatable, Hashable, Sendable, NullResultRepresentable {
    static var nullResultValue: EmptyRPCResult { EmptyRPCResult() }

    init() {}

    init(from decoder: Decoder) throws {
        if let single = try? decoder.singleValueContainer(), single.decodeNil() {
            return
        }
        if (try? decoder.container(keyedBy: AnyCodingKey.self)) != nil {
            return
        }
        if (try? decoder.unkeyedContainer()) != nil {
            return
        }
        throw DecodingError.dataCorrupted(
            DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Expected object, array, or null for EmptyRPCResult")
        )
    }

    func encode(to encoder: Encoder) throws {
        _ = encoder.container(keyedBy: AnyCodingKey.self)
    }
}

/// Decodes a value `T` when JSON is `{...}` or returns `nil` when router returns `[]` or `null`.
struct EmptyArrayOrObject<T: Decodable & Sendable>: Decodable, Sendable, NullResultRepresentable {
    static var nullResultValue: EmptyArrayOrObject<T> { EmptyArrayOrObject(nil) }

    let value: T?

    init(_ value: T? = nil) {
        self.value = value
    }

    init(from decoder: Decoder) throws {
        if let single = try? decoder.singleValueContainer(), single.decodeNil() {
            self.value = nil
            return
        }
        if let unkeyed = try? decoder.unkeyedContainer(), unkeyed.isAtEnd {
            self.value = nil
            return
        }
        self.value = try T(from: decoder)
    }
}

extension Optional: NullResultRepresentable where Wrapped: Decodable {
    static var nullResultValue: Self { nil }
}

extension EmptyArrayOrObject: Equatable where T: Equatable {}
extension EmptyArrayOrObject: Hashable where T: Hashable {}

/// Decodes `Int64`, `Double`, or numeric `String` (e.g. `"130604476"` in `clients.get_list`).
struct FlexibleInt64: Codable, Equatable, Hashable, Sendable, ExpressibleByIntegerLiteral {
    let value: Int64

    init(_ value: Int64) {
        self.value = value
    }

    init(integerLiteral value: Int64) {
        self.value = value
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let intVal = try? container.decode(Int64.self) {
            self.value = intVal
            return
        }
        if let doubleVal = try? container.decode(Double.self),
           let safeVal = Self.safeInt64(from: doubleVal) {
            self.value = safeVal
            return
        }
        if let strVal = try? container.decode(String.self) {
            let trimmed = strVal.trimmingCharacters(in: .whitespacesAndNewlines)
            if let intVal = Int64(trimmed) {
                self.value = intVal
                return
            }
            if let doubleVal = Double(trimmed),
               let safeVal = Self.safeInt64(from: doubleVal) {
                self.value = safeVal
                return
            }
        }
        throw DecodingError.dataCorruptedError(in: container, debugDescription: "Expected Int64, Double, or numeric String")
    }

    private static func safeInt64(from doubleVal: Double) -> Int64? {
        // Double(Int64.max) rounds up to 2^63 (9223372036854775808.0), which traps in Int64(doubleVal).
        guard doubleVal.isFinite,
              doubleVal >= -9223372036854775808.0,
              doubleVal < 9223372036854775808.0
        else {
            return nil
        }
        return Int64(doubleVal)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(value)
    }
}

/// Decodes `Bool`, `0`/`1` `Int`, or `"true"`/`"false"`/`"1"`/`"0"` `String`.
struct FlexibleBool: Codable, Equatable, Hashable, Sendable, ExpressibleByBooleanLiteral {
    let value: Bool

    init(_ value: Bool) {
        self.value = value
    }

    init(booleanLiteral value: Bool) {
        self.value = value
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let boolVal = try? container.decode(Bool.self) {
            self.value = boolVal
            return
        }
        if let intVal = try? container.decode(Int.self) {
            self.value = intVal != 0
            return
        }
        if let strVal = try? container.decode(String.self) {
            switch strVal.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
            case "true", "1", "yes", "on":
                self.value = true
                return
            case "false", "0", "no", "off", "":
                self.value = false
                return
            default:
                break
            }
        }
        throw DecodingError.dataCorruptedError(in: container, debugDescription: "Expected Bool, Int, or Bool-like String")
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(value)
    }
}

// MARK: - Auth Models

struct ChallengeResponse: Decodable, Sendable {
    let alg: Int
    let salt: String
    let nonce: String
    let hashMethod: String?

    enum CodingKeys: String, CodingKey {
        case alg
        case salt
        case nonce
        case hashMethod = "hash-method"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let intAlg = try? container.decode(Int.self, forKey: .alg) {
            alg = intAlg
        } else {
            let strAlg = try container.decode(String.self, forKey: .alg)
            guard let parsed = Int(strAlg) else {
                throw DecodingError.dataCorruptedError(
                    forKey: .alg,
                    in: container,
                    debugDescription: "Invalid crypt algorithm: \(strAlg)"
                )
            }
            alg = parsed
        }
        salt = try container.decode(String.self, forKey: .salt)
        nonce = try container.decode(String.self, forKey: .nonce)
        hashMethod = try container.decodeIfPresent(String.self, forKey: .hashMethod)
    }
}

struct LoginResponse: Decodable, Sendable {
    let sid: String?
}

// MARK: - System RPC Models

struct SystemInfoResponse: Decodable, Equatable, Sendable {
    let model: String?
    let firmwareVersion: String?
    let firmwareType: String?
    let firmwareDate: String?
    let mac: String?
    let sn: String?
    let ddns: String?
    let cpuNum: Int?
    let boardInfo: BoardInfo?
    let countryCode: String?
    let firmwareCategory: String?
    let hiddenFeatures: [String]?
    let switchableWanPorts: Int?
    let hardwareFeature: HardwareFeature?
    let softwareFeature: SoftwareFeature?

    enum CodingKeys: String, CodingKey {
        case model
        case firmwareVersion = "firmware_version"
        case firmwareType = "firmware_type"
        case firmwareDate = "firmware_date"
        case mac
        case sn
        case ddns
        case cpuNum = "cpu_num"
        case boardInfo = "board_info"
        case countryCode = "country_code"
        case firmwareCategory = "firmware_category"
        case hiddenFeatures = "hidden_features"
        case switchableWanPorts = "switchable_wan_ports"
        case hardwareFeature = "hardware_feature"
        case softwareFeature = "software_feature"
    }

    init(
        model: String? = nil,
        firmwareVersion: String? = nil,
        firmwareType: String? = nil,
        firmwareDate: String? = nil,
        mac: String? = nil,
        sn: String? = nil,
        ddns: String? = nil,
        cpuNum: Int? = nil,
        boardInfo: BoardInfo? = nil,
        countryCode: String? = nil,
        firmwareCategory: String? = nil,
        hiddenFeatures: [String]? = nil,
        switchableWanPorts: Int? = nil,
        hardwareFeature: HardwareFeature? = nil,
        softwareFeature: SoftwareFeature? = nil
    ) {
        self.model = model
        self.firmwareVersion = firmwareVersion
        self.firmwareType = firmwareType
        self.firmwareDate = firmwareDate
        self.mac = mac
        self.sn = sn
        self.ddns = ddns
        self.cpuNum = cpuNum
        self.boardInfo = boardInfo
        self.countryCode = countryCode
        self.firmwareCategory = firmwareCategory
        self.hiddenFeatures = hiddenFeatures
        self.switchableWanPorts = switchableWanPorts
        self.hardwareFeature = hardwareFeature
        self.softwareFeature = softwareFeature
    }

    // MARK: - Capability Helpers

    var nasModuleName: String {
        softwareFeature?.ksmbd == true ? "ksmbd" : "nas-web"
    }

    var supportsFan: Bool {
        hardwareFeature?.fan ?? false
    }

    var supportsLED: Bool {
        hardwareFeature?.noled != true
    }

    var supportsLCDSchedule: Bool {
        (hardwareFeature?.screen ?? false) || (hardwareFeature?.lcdSched ?? false)
    }

    var supportsUSB: Bool {
        !(hardwareFeature?.usb?.isEmpty ?? true)
    }

    var supportsUSB3: Bool {
        !(hardwareFeature?.usb3?.isEmpty ?? true)
    }

    var supportsPhysicalSwitch: Bool {
        !(hardwareFeature?.switchButton?.isEmpty ?? true)
    }

    var supportsBuiltInModem: Bool {
        !(hardwareFeature?.buildInModem?.isEmpty ?? true)
    }

    var supportsMLO: Bool {
        softwareFeature?.mlo ?? false
    }

    var supportsSecondWAN: Bool {
        softwareFeature?.secondwan ?? false
    }

    var supportsMultiWAN: Bool {
        softwareFeature?.nomwan != true
    }

    var supportsPassthrough: Bool {
        softwareFeature?.passthrough ?? false
    }

    var supportsBark: Bool {
        softwareFeature?.bark ?? false
    }

    var supportsAstroWarpLite: Bool {
        softwareFeature?.astrowarpLite ?? false
    }

    var supportsVPN: Bool {
        softwareFeature?.vpn != false
    }

    var supportsAdGuard: Bool {
        softwareFeature?.adguard != false
    }

    var supportsTor: Bool {
        softwareFeature?.tor != false
    }

    var supportsNAS: Bool {
        softwareFeature?.nas != false
    }

    var supportsIPv6: Bool {
        softwareFeature?.ipv6 != false
    }

    var supportsVLAN: Bool {
        hardwareFeature?.novlan != true
    }
}

private extension KeyedDecodingContainer {
    func decodeFlexibleBoolIfPresent(forKey key: Key) throws -> Bool? {
        try decodeIfPresent(FlexibleBool.self, forKey: key)?.value
    }
}

struct HardwareFeature: Decodable, Equatable, Sendable {
    let wan: String?
    let lan: String?
    let radio: String?
    let wifiType: String?
    let usb: String?
    let usb3: String?
    let usbPower: String?
    let microsd: String?
    let buildInModem: String?
    let simo: Bool?
    let fan: Bool?
    let noled: Bool?
    let novlan: Bool?
    let nowds: Bool?
    let hwnat: Bool?
    let screen: Bool?
    let lcdSched: Bool?
    let mcu: Bool?
    let bluetooth: Bool?
    let gps: Bool?
    let rs485: Bool?
    let nand: Bool?
    let meshButton: Bool?
    let modemReset: Bool?
    let switchButton: String?
    let resetButton: String?
    let cellularUpgrade: Bool?

    enum CodingKeys: String, CodingKey {
        case wan
        case lan
        case radio
        case wifiType = "wifi_type"
        case usb
        case usb3
        case usbPower = "usb_power"
        case microsd
        case buildInModem = "build_in_modem"
        case simo
        case fan
        case noled
        case novlan
        case nowds
        case hwnat
        case screen
        case lcdSched = "lcd_sched"
        case mcu
        case bluetooth
        case gps
        case rs485
        case nand
        case meshButton = "mesh_button"
        case modemReset = "modem_reset"
        case switchButton = "switch_button"
        case resetButton = "reset_button"
        case cellularUpgrade = "cellular_upgrade"
    }

    init(
        wan: String? = nil,
        lan: String? = nil,
        radio: String? = nil,
        wifiType: String? = nil,
        usb: String? = nil,
        usb3: String? = nil,
        usbPower: String? = nil,
        microsd: String? = nil,
        buildInModem: String? = nil,
        simo: Bool? = nil,
        fan: Bool? = nil,
        noled: Bool? = nil,
        novlan: Bool? = nil,
        nowds: Bool? = nil,
        hwnat: Bool? = nil,
        screen: Bool? = nil,
        lcdSched: Bool? = nil,
        mcu: Bool? = nil,
        bluetooth: Bool? = nil,
        gps: Bool? = nil,
        rs485: Bool? = nil,
        nand: Bool? = nil,
        meshButton: Bool? = nil,
        modemReset: Bool? = nil,
        switchButton: String? = nil,
        resetButton: String? = nil,
        cellularUpgrade: Bool? = nil
    ) {
        self.wan = wan
        self.lan = lan
        self.radio = radio
        self.wifiType = wifiType
        self.usb = usb
        self.usb3 = usb3
        self.usbPower = usbPower
        self.microsd = microsd
        self.buildInModem = buildInModem
        self.simo = simo
        self.fan = fan
        self.noled = noled
        self.novlan = novlan
        self.nowds = nowds
        self.hwnat = hwnat
        self.screen = screen
        self.lcdSched = lcdSched
        self.mcu = mcu
        self.bluetooth = bluetooth
        self.gps = gps
        self.rs485 = rs485
        self.nand = nand
        self.meshButton = meshButton
        self.modemReset = modemReset
        self.switchButton = switchButton
        self.resetButton = resetButton
        self.cellularUpgrade = cellularUpgrade
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        wan = try container.decodeIfPresent(String.self, forKey: .wan)
        lan = try container.decodeIfPresent(String.self, forKey: .lan)
        radio = try container.decodeIfPresent(String.self, forKey: .radio)
        wifiType = try container.decodeIfPresent(String.self, forKey: .wifiType)
        usb = try container.decodeIfPresent(String.self, forKey: .usb)
        usb3 = try container.decodeIfPresent(String.self, forKey: .usb3)
        usbPower = try container.decodeIfPresent(String.self, forKey: .usbPower)
        microsd = try container.decodeIfPresent(String.self, forKey: .microsd)
        buildInModem = try container.decodeIfPresent(String.self, forKey: .buildInModem)
        simo = try container.decodeFlexibleBoolIfPresent(forKey: .simo)
        fan = try container.decodeFlexibleBoolIfPresent(forKey: .fan)
        noled = try container.decodeFlexibleBoolIfPresent(forKey: .noled)
        novlan = try container.decodeFlexibleBoolIfPresent(forKey: .novlan)
        nowds = try container.decodeFlexibleBoolIfPresent(forKey: .nowds)
        hwnat = try container.decodeFlexibleBoolIfPresent(forKey: .hwnat)
        screen = try container.decodeFlexibleBoolIfPresent(forKey: .screen)
        lcdSched = try container.decodeFlexibleBoolIfPresent(forKey: .lcdSched)
        mcu = try container.decodeFlexibleBoolIfPresent(forKey: .mcu)
        bluetooth = try container.decodeFlexibleBoolIfPresent(forKey: .bluetooth)
        gps = try container.decodeFlexibleBoolIfPresent(forKey: .gps)
        rs485 = try container.decodeFlexibleBoolIfPresent(forKey: .rs485)
        nand = try container.decodeFlexibleBoolIfPresent(forKey: .nand)
        meshButton = try container.decodeFlexibleBoolIfPresent(forKey: .meshButton)
        modemReset = try container.decodeFlexibleBoolIfPresent(forKey: .modemReset)
        switchButton = try container.decodeIfPresent(String.self, forKey: .switchButton)
        resetButton = try container.decodeIfPresent(String.self, forKey: .resetButton)
        cellularUpgrade = try container.decodeFlexibleBoolIfPresent(forKey: .cellularUpgrade)
    }

    func supportsHardwareKey(_ rawKey: String) -> Bool {
        let key = rawKey.trimmingCharacters(in: .whitespacesAndNewlines)
        switch key {
        case "wan": return !(wan ?? "").isEmpty
        case "lan": return !(lan ?? "").isEmpty
        case "radio": return !(radio ?? "").isEmpty
        case "wifi_type": return !(wifiType ?? "").isEmpty
        case "usb": return !(usb ?? "").isEmpty
        case "usb3": return !(usb3 ?? "").isEmpty
        case "usb_power": return !(usbPower ?? "").isEmpty
        case "microsd": return !(microsd ?? "").isEmpty
        case "build_in_modem": return !(buildInModem ?? "").isEmpty
        case "simo": return simo == true
        case "fan": return fan == true
        case "noled": return noled == true
        case "novlan": return novlan == true
        case "nowds": return nowds == true
        case "hwnat": return hwnat == true
        case "screen": return screen == true
        case "lcd_sched": return lcdSched == true
        case "mcu": return mcu == true
        case "bluetooth": return bluetooth == true
        case "gps": return gps == true
        case "rs485": return rs485 == true
        case "nand": return nand == true
        case "mesh_button": return meshButton == true
        case "modem_reset": return modemReset == true
        case "switch_button": return !(switchButton ?? "").isEmpty
        case "reset_button": return !(resetButton ?? "").isEmpty
        case "cellular_upgrade": return cellularUpgrade == true
        default: return false
        }
    }
}

struct SoftwareFeature: Decodable, Equatable, Sendable {
    let vpn: Bool?
    let obfuscation: Bool?
    let adguard: Bool?
    let tor: Bool?
    let mlo: Bool?
    let ipv6: Bool?
    let vlan: Bool?
    let nas: Bool?
    let ksmbd: Bool?
    let secondwan: Bool?
    let dfsSupport: Bool?
    let repeaterEap: Bool?
    let smsForward: Bool?
    let bark: Bool?
    let idsIps: Bool?
    let passthrough: Bool?
    let astrowarpLite: Bool?
    let nomwan: Bool?
    let cellularUpgrade: Bool?
    let minimumTemperature: Int?
    let cellularRef: String?

    enum CodingKeys: String, CodingKey {
        case vpn
        case obfuscation
        case adguard
        case tor
        case mlo
        case ipv6
        case vlan
        case nas
        case ksmbd
        case secondwan
        case dfsSupport = "dfs_support"
        case repeaterEap = "repeater_eap"
        case smsForward = "sms_forward"
        case bark
        case idsIps = "ids_ips"
        case passthrough
        case astrowarpLite = "astrowarp_lite"
        case nomwan
        case cellularUpgrade = "cellular_upgrade"
        case minimumTemperature = "minimum_temperature"
        case cellularRef = "cellular_ref"
    }

    init(
        vpn: Bool? = nil,
        obfuscation: Bool? = nil,
        adguard: Bool? = nil,
        tor: Bool? = nil,
        mlo: Bool? = nil,
        ipv6: Bool? = nil,
        vlan: Bool? = nil,
        nas: Bool? = nil,
        ksmbd: Bool? = nil,
        secondwan: Bool? = nil,
        dfsSupport: Bool? = nil,
        repeaterEap: Bool? = nil,
        smsForward: Bool? = nil,
        bark: Bool? = nil,
        idsIps: Bool? = nil,
        passthrough: Bool? = nil,
        astrowarpLite: Bool? = nil,
        nomwan: Bool? = nil,
        cellularUpgrade: Bool? = nil,
        minimumTemperature: Int? = nil,
        cellularRef: String? = nil
    ) {
        self.vpn = vpn
        self.obfuscation = obfuscation
        self.adguard = adguard
        self.tor = tor
        self.mlo = mlo
        self.ipv6 = ipv6
        self.vlan = vlan
        self.nas = nas
        self.ksmbd = ksmbd
        self.secondwan = secondwan
        self.dfsSupport = dfsSupport
        self.repeaterEap = repeaterEap
        self.smsForward = smsForward
        self.bark = bark
        self.idsIps = idsIps
        self.passthrough = passthrough
        self.astrowarpLite = astrowarpLite
        self.nomwan = nomwan
        self.cellularUpgrade = cellularUpgrade
        self.minimumTemperature = minimumTemperature
        self.cellularRef = cellularRef
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        vpn = try container.decodeFlexibleBoolIfPresent(forKey: .vpn)
        obfuscation = try container.decodeFlexibleBoolIfPresent(forKey: .obfuscation)
        adguard = try container.decodeFlexibleBoolIfPresent(forKey: .adguard)
        tor = try container.decodeFlexibleBoolIfPresent(forKey: .tor)
        mlo = try container.decodeFlexibleBoolIfPresent(forKey: .mlo)
        ipv6 = try container.decodeFlexibleBoolIfPresent(forKey: .ipv6)
        vlan = try container.decodeFlexibleBoolIfPresent(forKey: .vlan)
        nas = try container.decodeFlexibleBoolIfPresent(forKey: .nas)
        ksmbd = try container.decodeFlexibleBoolIfPresent(forKey: .ksmbd)
        secondwan = try container.decodeFlexibleBoolIfPresent(forKey: .secondwan)
        dfsSupport = try container.decodeFlexibleBoolIfPresent(forKey: .dfsSupport)
        repeaterEap = try container.decodeFlexibleBoolIfPresent(forKey: .repeaterEap)
        smsForward = try container.decodeFlexibleBoolIfPresent(forKey: .smsForward)
        bark = try container.decodeFlexibleBoolIfPresent(forKey: .bark)
        idsIps = try container.decodeFlexibleBoolIfPresent(forKey: .idsIps)
        passthrough = try container.decodeFlexibleBoolIfPresent(forKey: .passthrough)
        astrowarpLite = try container.decodeFlexibleBoolIfPresent(forKey: .astrowarpLite)
        nomwan = try container.decodeFlexibleBoolIfPresent(forKey: .nomwan)
        cellularUpgrade = try container.decodeFlexibleBoolIfPresent(forKey: .cellularUpgrade)
        minimumTemperature = try container.decodeIfPresent(Int.self, forKey: .minimumTemperature)
        cellularRef = try container.decodeIfPresent(String.self, forKey: .cellularRef)
    }
}

// MARK: - UI Menu List Models (`ui.get_menu_list`)

struct UIMenuCountryRule: Decodable, Equatable, Hashable, Sendable {
    let exclude: Bool?
    let codes: [String]?
}

struct UIMenuEntry: Decodable, Identifiable, Hashable, Sendable {
    var id: String { view }

    let view: String
    let alias: String?
    let parent: String?
    let level: Int?
    let index: Int?
    let parentIndex: Int?
    let icon: String?
    let title: String?
    let langHide: [String]?
    let hardware: String?
    let firmwareCategories: [String]?
    let showMode: [String]?
    let hiddenMode: [String]?
    let country: EmptyArrayOrObject<UIMenuCountryRule>?
    let globalSockets: [String]?

    enum CodingKeys: String, CodingKey {
        case view
        case alias
        case parent
        case level
        case index
        case parentIndex = "parent_index"
        case icon
        case title
        case langHide = "lang_hide"
        case hardware
        case firmwareCategories = "firmware_categories"
        case showMode = "show_mode"
        case hiddenMode = "hidden_mode"
        case country
        case globalSockets = "global_sockets"
    }

    private struct TitleObject: Decodable {
        let translate: String?
        let zhCN: String?
        let en: String?

        enum CodingKeys: String, CodingKey {
            case translate
            case zhCN = "zh-cn"
            case en
        }
    }

    init(
        view: String,
        alias: String? = nil,
        parent: String? = nil,
        level: Int? = nil,
        index: Int? = nil,
        parentIndex: Int? = nil,
        icon: String? = nil,
        title: String? = nil,
        langHide: [String]? = nil,
        hardware: String? = nil,
        firmwareCategories: [String]? = nil,
        showMode: [String]? = nil,
        hiddenMode: [String]? = nil,
        country: EmptyArrayOrObject<UIMenuCountryRule>? = nil,
        globalSockets: [String]? = nil
    ) {
        self.view = view
        self.alias = alias
        self.parent = parent
        self.level = level
        self.index = index
        self.parentIndex = parentIndex
        self.icon = icon
        self.title = title
        self.langHide = langHide
        self.hardware = hardware
        self.firmwareCategories = firmwareCategories
        self.showMode = showMode
        self.hiddenMode = hiddenMode
        self.country = country
        self.globalSockets = globalSockets
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        view = try container.decode(String.self, forKey: .view)
        alias = try container.decodeIfPresent(String.self, forKey: .alias)
        parent = try container.decodeIfPresent(String.self, forKey: .parent)
        level = try container.decodeIfPresent(Int.self, forKey: .level)
        index = try container.decodeIfPresent(Int.self, forKey: .index)
        parentIndex = try container.decodeIfPresent(Int.self, forKey: .parentIndex)
        icon = try container.decodeIfPresent(String.self, forKey: .icon)

        if let strTitle = try? container.decodeIfPresent(String.self, forKey: .title) {
            title = strTitle
        } else if let objTitle = try? container.decodeIfPresent(TitleObject.self, forKey: .title) {
            title = objTitle.zhCN ?? objTitle.translate ?? objTitle.en
        } else {
            title = nil
        }

        langHide = try container.decodeIfPresent([String].self, forKey: .langHide)
        hardware = try container.decodeIfPresent(String.self, forKey: .hardware)
        firmwareCategories = try container.decodeIfPresent([String].self, forKey: .firmwareCategories)
        showMode = try container.decodeIfPresent([String].self, forKey: .showMode)
        hiddenMode = try container.decodeIfPresent([String].self, forKey: .hiddenMode)
        country = try container.decodeIfPresent(EmptyArrayOrObject<UIMenuCountryRule>.self, forKey: .country)
        globalSockets = try container.decodeIfPresent([String].self, forKey: .globalSockets)
    }

    var displayTitle: String {
        if let title, !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return title
        }
        switch view {
        case "momo":
            return "Momo"
        case "avahi-daemon":
            return "Avahi mDNS"
        case "udp-discovery-relay":
            return "UDP 发现中继"
        default:
            if let alias, !alias.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return alias
            }
            return view
        }
    }
}

private struct LossyMenuEntry: Decodable {
    let entry: UIMenuEntry?

    init(from decoder: Decoder) throws {
        entry = try? UIMenuEntry(from: decoder)
    }
}

struct UIMenuListResponse: Decodable, Equatable, Sendable {
    let menus: [UIMenuEntry]

    enum CodingKeys: String, CodingKey {
        case menus
    }

    init(menus: [UIMenuEntry] = []) {
        self.menus = menus
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let decoded = (try? container.decodeIfPresent([LossyMenuEntry].self, forKey: .menus)) ?? []
        menus = decoded.compactMap(\.entry)
    }
}

struct BoardInfo: Decodable, Equatable, Sendable {
    let hostname: String?
    let model: String?
    let architecture: String?
    let openwrtVersion: String?
    let kernelVersion: String?

    enum CodingKeys: String, CodingKey {
        case hostname
        case model
        case architecture
        case openwrtVersion = "openwrt_version"
        case kernelVersion = "kernel_version"
    }
}

struct SystemStatusResponse: Decodable, Equatable, Sendable {
    let system: SystemStatusDetail?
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
        system: SystemStatusDetail? = nil,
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
        system = try? c.decodeIfPresent(SystemStatusDetail.self, forKey: .system)
        service = (try? c.decodeIfPresent([NetworkSystemServiceStatus].self, forKey: .service)) ?? []
        vpnclientStatus = (try? c.decodeIfPresent([NetworkVPNClientStatusItem].self, forKey: .vpnclientStatus)) ?? []
        network = (try? c.decodeIfPresent([NetworkStatusInterfaceItem].self, forKey: .network)) ?? []
    }
}

struct SystemStatusDetail: Decodable, Equatable, Sendable {
    let uptime: Double?
    let timestamp: Int?
    let tzoffset: String?
    let mode: Int?
    let cpu: CPUStatus?
    let loadAverage: [Double]?
    let memoryTotal: Int64?
    let memoryFree: Int64?
    let memoryBuffCache: Int64?
    let flashTotal: Int64?
    let flashFree: Int64?
    let flashApp: Int64?
    let lanIP: String?
    let guestIP: String?
    let netnatEnabled: Bool?
    let prioEnabled: Bool?
    let qosEnabled: Bool?
    let sqmEnabled: Bool?
    let flowStatisticsEnabled: Bool?
    let contentProtectionEnabled: Bool?
    let ipv6Enabled: Bool?
    let networkQualityEnabled: Bool?
    let timeSyncStatus: Bool?
    let dpiInfo: DPIBaseServiceInfo?

    enum CodingKeys: String, CodingKey {
        case uptime
        case timestamp
        case tzoffset
        case mode
        case cpu
        case loadAverage = "load_average"
        case memoryTotal = "memory_total"
        case memoryFree = "memory_free"
        case memoryBuffCache = "memory_buff_cache"
        case flashTotal = "flash_total"
        case flashFree = "flash_free"
        case flashApp = "flash_app"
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
        uptime: Double? = nil,
        timestamp: Int? = nil,
        tzoffset: String? = nil,
        mode: Int? = nil,
        cpu: CPUStatus? = nil,
        loadAverage: [Double]? = nil,
        memoryTotal: Int64? = nil,
        memoryFree: Int64? = nil,
        memoryBuffCache: Int64? = nil,
        flashTotal: Int64? = nil,
        flashFree: Int64? = nil,
        flashApp: Int64? = nil,
        lanIP: String? = nil,
        guestIP: String? = nil,
        netnatEnabled: Bool? = nil,
        prioEnabled: Bool? = nil,
        qosEnabled: Bool? = nil,
        sqmEnabled: Bool? = nil,
        flowStatisticsEnabled: Bool? = nil,
        contentProtectionEnabled: Bool? = nil,
        ipv6Enabled: Bool? = nil,
        networkQualityEnabled: Bool? = nil,
        timeSyncStatus: Bool? = nil,
        dpiInfo: DPIBaseServiceInfo? = nil
    ) {
        self.uptime = uptime
        self.timestamp = timestamp
        self.tzoffset = tzoffset
        self.mode = mode
        self.cpu = cpu
        self.loadAverage = loadAverage
        self.memoryTotal = memoryTotal
        self.memoryFree = memoryFree
        self.memoryBuffCache = memoryBuffCache
        self.flashTotal = flashTotal
        self.flashFree = flashFree
        self.flashApp = flashApp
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
        uptime = try? c.decodeIfPresent(Double.self, forKey: .uptime)
        timestamp = c.decodeNetworkLossyOptionalInt(forKey: .timestamp)
        tzoffset = c.decodeNetworkLossyOptionalString(forKey: .tzoffset)
        mode = c.decodeNetworkLossyOptionalInt(forKey: .mode)
        cpu = try? c.decodeIfPresent(CPUStatus.self, forKey: .cpu)
        loadAverage = try? c.decodeIfPresent([Double].self, forKey: .loadAverage)
        memoryTotal = (try? c.decodeIfPresent(FlexibleInt64.self, forKey: .memoryTotal))?.value
        memoryFree = (try? c.decodeIfPresent(FlexibleInt64.self, forKey: .memoryFree))?.value
        memoryBuffCache = (try? c.decodeIfPresent(FlexibleInt64.self, forKey: .memoryBuffCache))?.value
        flashTotal = (try? c.decodeIfPresent(FlexibleInt64.self, forKey: .flashTotal))?.value
        flashFree = (try? c.decodeIfPresent(FlexibleInt64.self, forKey: .flashFree))?.value
        flashApp = (try? c.decodeIfPresent(FlexibleInt64.self, forKey: .flashApp))?.value
        lanIP = c.decodeNetworkLossyOptionalString(forKey: .lanIP)
        guestIP = c.decodeNetworkLossyOptionalString(forKey: .guestIP)
        netnatEnabled = try? c.decodeFlexibleBoolIfPresent(forKey: .netnatEnabled)
        prioEnabled = try? c.decodeFlexibleBoolIfPresent(forKey: .prioEnabled)
        qosEnabled = try? c.decodeFlexibleBoolIfPresent(forKey: .qosEnabled)
        sqmEnabled = try? c.decodeFlexibleBoolIfPresent(forKey: .sqmEnabled)
        flowStatisticsEnabled = try? c.decodeFlexibleBoolIfPresent(forKey: .flowStatisticsEnabled)
        contentProtectionEnabled = try? c.decodeFlexibleBoolIfPresent(forKey: .contentProtectionEnabled)
        ipv6Enabled = try? c.decodeFlexibleBoolIfPresent(forKey: .ipv6Enabled)
        networkQualityEnabled = try? c.decodeFlexibleBoolIfPresent(forKey: .networkQualityEnabled)
        timeSyncStatus = try? c.decodeFlexibleBoolIfPresent(forKey: .timeSyncStatus)
        dpiInfo = try? c.decodeIfPresent(EmptyArrayOrObject<DPIBaseServiceInfo>.self, forKey: .dpiInfo)?.value
    }
}

struct CPUStatus: Decodable, Equatable, Sendable {
    let temperature: Double?
}

struct SystemLoadResponse: Decodable, Equatable, Sendable {
    let loadAverage: [Double]?
    let memoryTotal: Int64?
    let memoryFree: Int64?
    let memoryBuffCache: Int64?

    enum CodingKeys: String, CodingKey {
        case loadAverage = "load_average"
        case memoryTotal = "memory_total"
        case memoryFree = "memory_free"
        case memoryBuffCache = "memory_buff_cache"
    }
}

// MARK: - Aggregated Overview Snapshot

struct SystemOverviewSnapshot: Equatable, Sendable {
    let modelName: String
    let hostname: String
    let firmwareVersion: String
    let firmwareType: String?
    let firmwareDate: String?
    let architecture: String?
    let openwrtVersion: String?
    let kernelVersion: String?
    let macAddress: String?
    let serialNumber: String?
    let ddnsDomain: String?
    let cpuCoreCount: Int?
    let cpuTemperature: Double?
    let uptimeSeconds: Int
    let systemMode: Int?
    let loadAverage: [Double]
    let memoryTotalBytes: Int64?
    let memoryFreeBytes: Int64?
    let memoryBuffCacheBytes: Int64?
    let flashTotalBytes: Int64?
    let flashFreeBytes: Int64?
    let flashAppBytes: Int64?
    let lanIP: String?
    let guestIP: String?
    let timeSyncStatus: Bool?
    let netnatEnabled: Bool
    /// Critical GL.iNet mapping: `prio_enabled` = QoS active.
    let qosEnabled: Bool
    /// Critical GL.iNet mapping: `qos_enabled` = Per-client speed limit active.
    let clientSpeedLimitEnabled: Bool
    let sqmEnabled: Bool
    let ipv6Enabled: Bool
    let dpiActivated: Bool
    let contentProtectionEnabled: Bool
    let flowStatisticsEnabled: Bool
    let networkQualityEnabled: Bool
    let services: [NetworkSystemServiceStatus]
    let vpnClientStatuses: [NetworkVPNClientStatusItem]
    let networkInterfaces: [NetworkStatusInterfaceItem]

    init(
        info: SystemInfoResponse,
        status: SystemStatusResponse,
        load: SystemLoadResponse?
    ) {
        let rawModel = info.boardInfo?.model ?? info.model ?? "GL.iNet"
        self.modelName = rawModel.uppercased() == rawModel ? rawModel : rawModel
        self.hostname = info.boardInfo?.hostname ?? "GL.iNet"
        self.firmwareVersion = info.firmwareVersion ?? "--"
        self.firmwareType = info.firmwareType
        self.firmwareDate = info.firmwareDate
        self.architecture = info.boardInfo?.architecture
        self.openwrtVersion = info.boardInfo?.openwrtVersion
        self.kernelVersion = info.boardInfo?.kernelVersion
        self.macAddress = info.mac
        self.serialNumber = info.sn
        self.ddnsDomain = info.ddns
        self.cpuCoreCount = info.cpuNum
        self.cpuTemperature = status.system?.cpu?.temperature
        self.uptimeSeconds = max(0, Int((status.system?.uptime ?? 0).rounded(.down)))
        self.systemMode = status.system?.mode
        self.loadAverage = load?.loadAverage ?? status.system?.loadAverage ?? []
        self.memoryTotalBytes = load?.memoryTotal ?? status.system?.memoryTotal
        self.memoryFreeBytes = load?.memoryFree ?? status.system?.memoryFree
        self.memoryBuffCacheBytes = load?.memoryBuffCache ?? status.system?.memoryBuffCache
        self.flashTotalBytes = status.system?.flashTotal
        self.flashFreeBytes = status.system?.flashFree
        self.flashAppBytes = status.system?.flashApp
        self.lanIP = status.system?.lanIP
        self.guestIP = status.system?.guestIP
        self.timeSyncStatus = status.system?.timeSyncStatus
        self.netnatEnabled = status.system?.netnatEnabled ?? false
        self.qosEnabled = status.system?.prioEnabled ?? false
        self.clientSpeedLimitEnabled = status.system?.qosEnabled ?? false
        self.sqmEnabled = status.system?.sqmEnabled ?? false
        self.ipv6Enabled = status.system?.ipv6Enabled ?? false
        self.dpiActivated = status.system?.dpiInfo?.isActivated ?? false
        self.contentProtectionEnabled = status.system?.contentProtectionEnabled ?? false
        self.flowStatisticsEnabled = status.system?.flowStatisticsEnabled ?? false
        self.networkQualityEnabled = status.system?.networkQualityEnabled ?? false
        self.services = status.service
        self.vpnClientStatuses = status.vpnclientStatus
        self.networkInterfaces = status.network
    }

    var systemModeTitle: String {
        switch systemMode ?? 0 {
        case 0: return "路由模式"
        case 1: return "WDS 模式"
        case 2: return "中继模式"
        case 3: return "Mesh / AP"
        case 4: return "AP / 节点"
        case 6: return "旁路由模式"
        case 7: return "Mesh 节点"
        default: return "模式 \(systemMode ?? 0)"
        }
    }

    var isNetworkOnline: Bool {
        networkInterfaces.contains { $0.online && $0.up }
    }

    var formattedUptime: String {
        let days = uptimeSeconds / 86_400
        let hours = (uptimeSeconds % 86_400) / 3_600
        let minutes = (uptimeSeconds % 3_600) / 60
        if days > 0 {
            return "\(days) 天 \(hours) 小时 \(minutes) 分钟"
        }
        if hours > 0 {
            return "\(hours) 小时 \(minutes) 分钟"
        }
        return "\(minutes) 分钟"
    }

    var memoryUsedBytes: Int64? {
        guard let total = memoryTotalBytes, let free = memoryFreeBytes else { return nil }
        return max(0, total - free)
    }

    var memoryActiveBytes: Int64? {
        guard let total = memoryTotalBytes, let free = memoryFreeBytes else { return nil }
        let cache = max(0, memoryBuffCacheBytes ?? 0)
        return max(0, total - free - cache)
    }

    var memoryUsedRatio: Double? {
        guard let total = memoryTotalBytes, total > 0, let used = memoryUsedBytes else { return nil }
        return min(1.0, max(0.0, Double(used) / Double(total)))
    }

    var memoryActiveRatio: Double? {
        guard let total = memoryTotalBytes, total > 0, let active = memoryActiveBytes else { return nil }
        return min(1.0, max(0.0, Double(active) / Double(total)))
    }

    var memoryCacheRatio: Double? {
        guard let total = memoryTotalBytes, total > 0, let cache = memoryBuffCacheBytes else { return nil }
        return min(1.0, max(0.0, Double(cache) / Double(total)))
    }

    var flashUsedBytes: Int64? {
        guard let total = flashTotalBytes, let free = flashFreeBytes else { return nil }
        return max(0, total - free)
    }

    var flashSystemBytes: Int64? {
        guard let used = flashUsedBytes else { return nil }
        let app = max(0, flashAppBytes ?? 0)
        return max(0, used - app)
    }

    var flashUsedRatio: Double? {
        guard let total = flashTotalBytes, total > 0, let used = flashUsedBytes else { return nil }
        return min(1.0, max(0.0, Double(used) / Double(total)))
    }

    var flashAppRatio: Double? {
        guard let total = flashTotalBytes, total > 0, let app = flashAppBytes else { return nil }
        return min(1.0, max(0.0, Double(app) / Double(total)))
    }

    var flashSystemRatio: Double? {
        guard let total = flashTotalBytes, total > 0, let sys = flashSystemBytes else { return nil }
        return min(1.0, max(0.0, Double(sys) / Double(total)))
    }

    func serviceStatus(named name: String) -> Int? {
        services.first { $0.name == name }?.status
    }
}
