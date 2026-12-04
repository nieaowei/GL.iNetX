import Foundation

// MARK: - Reload Trigger & Shared Decoding Helpers

struct SystemAdminReloadTrigger: Equatable, Sendable {
    let connectionState: ConnectionState
    let systemInfo: SystemInfoResponse?
    let hasUSBPowerPlugin: Bool

    init(
        connectionState: ConnectionState,
        systemInfo: SystemInfoResponse?,
        hasUSBPowerPlugin: Bool = false
    ) {
        self.connectionState = connectionState
        self.systemInfo = systemInfo
        self.hasUSBPowerPlugin = hasUSBPowerPlugin
    }
}

private extension KeyedDecodingContainer {
    func decodeTolerantIntIfPresent(forKey key: Key) -> Int? {
        if let intVal = try? decodeIfPresent(Int.self, forKey: key) {
            return intVal
        }
        if let doubleVal = try? decodeIfPresent(Double.self, forKey: key),
           doubleVal.isFinite {
            return Int(doubleVal)
        }
        if let strVal = try? decodeIfPresent(String.self, forKey: key),
           let parsed = Int(strVal.trimmingCharacters(in: .whitespacesAndNewlines)) {
            return parsed
        }
        return nil
    }

    func decodeTolerantInt64IfPresent(forKey key: Key) -> Int64? {
        if let int64Val = try? decodeIfPresent(Int64.self, forKey: key) {
            return int64Val
        }
        if let doubleVal = try? decodeIfPresent(Double.self, forKey: key),
           doubleVal.isFinite {
            return Int64(doubleVal)
        }
        if let strVal = try? decodeIfPresent(String.self, forKey: key),
           let parsed = Int64(strVal.trimmingCharacters(in: .whitespacesAndNewlines)) {
            return parsed
        }
        return nil
    }

    func decodeTolerantBoolIfPresent(forKey key: Key) -> Bool? {
        (try? decodeIfPresent(FlexibleBool.self, forKey: key))?.value
    }

    func decodeZeroPaddedTwoDigitsIfPresent(forKey key: Key) -> String? {
        if let strVal = try? decodeIfPresent(String.self, forKey: key) {
            let trimmed = strVal.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return nil }
            if let num = Int(trimmed) {
                return SystemAdminValidation.formatTwoDigits(num)
            }
            return trimmed
        }
        if let intVal = try? decodeIfPresent(Int.self, forKey: key) {
            return SystemAdminValidation.formatTwoDigits(intVal)
        }
        if let doubleVal = try? decodeIfPresent(Double.self, forKey: key), doubleVal.isFinite {
            return SystemAdminValidation.formatTwoDigits(Int(doubleVal))
        }
        return nil
    }
}

// MARK: - F4.1 Overview Controls (Fan, LED, USB)

struct FanStatusResponse: Codable, Equatable, Sendable {
    let speed: Int
    let status: Bool

    init(speed: Int = 0, status: Bool = false) {
        self.speed = speed
        self.status = status
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        speed = c.decodeTolerantIntIfPresent(forKey: .speed) ?? 0
        status = c.decodeTolerantBoolIfPresent(forKey: .status) ?? false
    }
}

struct FanConfigResponse: Codable, Equatable, Sendable {
    let temperature: Int
    let warnTemperature: Int?

    enum CodingKeys: String, CodingKey {
        case temperature
        case warnTemperature = "warn_temperature"
    }

    init(temperature: Int = 75, warnTemperature: Int? = nil) {
        self.temperature = temperature
        self.warnTemperature = warnTemperature
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        temperature = c.decodeTolerantIntIfPresent(forKey: .temperature) ?? 75
        warnTemperature = c.decodeTolerantIntIfPresent(forKey: .warnTemperature)
    }
}

struct FanSetConfigParams: Encodable, Equatable, Sendable {
    let temperature: Int
}

struct LEDConfigResponse: Codable, Equatable, Sendable {
    let ledEnable: Bool

    enum CodingKeys: String, CodingKey {
        case ledEnable = "led_enable"
    }

    init(ledEnable: Bool = true) {
        self.ledEnable = ledEnable
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ledEnable = c.decodeTolerantBoolIfPresent(forKey: .ledEnable) ?? false
    }
}

struct LEDSetConfigParams: Encodable, Equatable, Sendable {
    let ledEnable: Bool

    enum CodingKeys: String, CodingKey {
        case ledEnable = "led_enable"
    }
}

struct USBInfoOption: Codable, Identifiable, Equatable, Hashable, Sendable {
    var id: String { value }
    let value: String
    let label: String

    init(value: String, label: String) {
        self.value = value
        self.label = label
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        value = try c.decodeIfPresent(String.self, forKey: .value) ?? ""
        label = try c.decodeIfPresent(String.self, forKey: .label) ?? value
    }

    private enum CodingKeys: String, CodingKey {
        case value
        case label
    }
}

struct USBConfigResponse: Codable, Equatable, Sendable {
    let protocolType: String

    enum CodingKeys: String, CodingKey {
        case protocolType = "protocol"
    }

    init(protocolType: String = "usb3.0") {
        self.protocolType = protocolType
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        protocolType = try c.decodeIfPresent(String.self, forKey: .protocolType) ?? ""
    }
}

struct USBSetConfigParams: Encodable, Equatable, Sendable {
    let protocolType: String

    enum CodingKeys: String, CodingKey {
        case protocolType = "protocol"
    }
}

// MARK: - F4.2 Firmware Upgrade & DPI Library Upgrade

struct UpgradeConfigResponse: Codable, Equatable, Sendable {
    let upgradeEnable: Bool
    let prompt: Bool?

    enum CodingKeys: String, CodingKey {
        case upgradeEnable = "upgrade_enable"
        case prompt
    }

    init(upgradeEnable: Bool = true, prompt: Bool? = nil) {
        self.upgradeEnable = upgradeEnable
        self.prompt = prompt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        upgradeEnable = c.decodeTolerantBoolIfPresent(forKey: .upgradeEnable) ?? false
        prompt = c.decodeTolerantBoolIfPresent(forKey: .prompt)
    }
}

struct UpgradeSetConfigParams: Encodable, Equatable, Sendable {
    let upgradeEnable: Bool?
    let prompt: Bool?

    enum CodingKeys: String, CodingKey {
        case upgradeEnable = "upgrade_enable"
        case prompt
    }

    init(upgradeEnable: Bool? = nil, prompt: Bool? = nil) {
        self.upgradeEnable = upgradeEnable
        self.prompt = prompt
    }
}

struct OnlineFirmwareCheckResponse: Codable, Equatable, Sendable {
    let versionNew: String?
    let newFirmwareType: String?
    let releaseNote: String?
    let releaseNoteCN: String?

    enum CodingKeys: String, CodingKey {
        case versionNew = "version_new"
        case newFirmwareType = "new_firmware_type"
        case releaseNote = "release_note"
        case releaseNoteCN = "release_note_cn"
    }

    init(
        versionNew: String? = nil,
        newFirmwareType: String? = nil,
        releaseNote: String? = nil,
        releaseNoteCN: String? = nil
    ) {
        self.versionNew = versionNew
        self.newFirmwareType = newFirmwareType
        self.releaseNote = releaseNote
        self.releaseNoteCN = releaseNoteCN
    }

    var hasNewVersion: Bool {
        guard let versionNew else { return false }
        return !versionNew.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var preferredReleaseNote: String? {
        if let cn = releaseNoteCN?.trimmingCharacters(in: .whitespacesAndNewlines), !cn.isEmpty {
            return cn
        }
        if let note = releaseNote?.trimmingCharacters(in: .whitespacesAndNewlines), !note.isEmpty {
            return note
        }
        return nil
    }
}

struct OnlineUpgradeParams: Encodable, Equatable, Sendable {
    let keepConfig: Bool
    let keepPackage: Bool

    enum CodingKeys: String, CodingKey {
        case keepConfig = "keep_config"
        case keepPackage = "keep_package"
    }
}

struct OnlineUpgradeStartResponse: Codable, Equatable, Sendable {
    let needRebootFlag: Bool?

    enum CodingKeys: String, CodingKey {
        case needRebootFlag = "need_reboot_flag"
    }

    init(needRebootFlag: Bool? = nil) {
        self.needRebootFlag = needRebootFlag
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        needRebootFlag = c.decodeTolerantBoolIfPresent(forKey: .needRebootFlag)
    }
}

struct OnlineUpgradeStatusResponse: Codable, Equatable, Sendable {
    let status: Int
    let percent: Int?

    init(status: Int = 0, percent: Int? = nil) {
        self.status = status
        self.percent = percent
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        status = c.decodeTolerantIntIfPresent(forKey: .status) ?? 0
        percent = c.decodeTolerantIntIfPresent(forKey: .percent)
    }

    var isDownloading: Bool { status == 1 }
    var isReadyToInstall: Bool { status == 4 || status == 6 }
    var isTerminalEndedOrFailed: Bool { status == 2 || status == 5 || status == 7 || status == 9 }

    var statusDescription: String {
        switch status {
        case 1:
            if let percent {
                return "正在下载固件（\(percent)%）..."
            }
            return "正在下载固件..."
        case 4, 6:
            return "固件下载校验完成，正在准备安装..."
        case 2, 5, 7, 9:
            return "在线升级已结束或失败（状态码 \(status)）"
        default:
            return "状态码：\(status)"
        }
    }
}

/// Exact mapping of MT3600BE `gl-sdk4-ui-upgrade.common.js.gz` `check_firmware_local` status codes `0...11`.
enum LocalFirmwareCheckStatus: Int, CaseIterable, Equatable, Sendable {
    case pass = 0
    case oldVersion = 1
    case advisedNotKeepSetting = 2
    case unknownVersion = 3
    case firmwareLarge = 4
    case noFirmware = 5
    case sysupgradeTestFailed = 6
    case notSupported = 7
    case platformUnpass = 8
    case notGL = 9
    case unknownError = 10
    case versionTooOld = 11

    /// `0`: Pass; `1, 2, 3, 9`: Warning allowing install; `4, 5, 6, 7, 8, 10, 11`: Fatal block.
    var allowsInstall: Bool {
        switch self {
        case .pass, .oldVersion, .advisedNotKeepSetting, .unknownVersion, .notGL:
            return true
        case .firmwareLarge, .noFirmware, .sysupgradeTestFailed, .notSupported, .platformUnpass, .unknownError, .versionTooOld:
            return false
        }
    }

    var isWarning: Bool {
        switch self {
        case .oldVersion, .advisedNotKeepSetting, .unknownVersion, .notGL:
            return true
        default:
            return false
        }
    }

    var isFatalBlock: Bool {
        !allowsInstall
    }

    /// Per WebUI: `0 === status ? keep_config = true : keep_config = false`.
    var defaultKeepConfig: Bool {
        self == .pass
    }

    var message: String {
        switch self {
        case .pass:
            return "固件校验通过，可以安装。"
        case .oldVersion:
            return "当前上传的是旧版本固件，建议取消“保留配置”后再安装。"
        case .advisedNotKeepSetting:
            return "该固件与当前版本差异较大，不建议保留现有配置。"
        case .unknownVersion:
            return "无法识别的固件版本，建议谨慎操作并取消“保留配置”。"
        case .firmwareLarge:
            return "固件文件体积超出设备允许上限，无法安装。"
        case .noFirmware:
            return "未检测到有效的固件文件，请重新上传。"
        case .sysupgradeTestFailed:
            return "固件 sysupgrade 预检失败，禁止安装。"
        case .notSupported:
            return "当前路由器不支持此固件。"
        case .platformUnpass:
            return "硬件平台校验未通过，固件与本机型号不匹配。"
        case .notGL:
            return "检测到非 GL.iNet 官方固件，建议取消“保留配置”。"
        case .unknownError:
            return "固件校验出现未知错误，禁止安装。"
        case .versionTooOld:
            return "固件版本过低，不允许降级安装。"
        }
    }
}

struct LocalFirmwareCheckResponse: Codable, Equatable, Sendable {
    let status: Int
    let version: String?
    let firmwareType: String?
    let sha256: String?
    let releaseNote: String?
    let releaseNoteCN: String?

    enum CodingKeys: String, CodingKey {
        case status
        case version
        case firmwareType = "firmware_type"
        case sha256
        case releaseNote = "release_note"
        case releaseNoteCN = "release_note_cn"
    }

    init(
        status: Int = 0,
        version: String? = nil,
        firmwareType: String? = nil,
        sha256: String? = nil,
        releaseNote: String? = nil,
        releaseNoteCN: String? = nil
    ) {
        self.status = status
        self.version = version
        self.firmwareType = firmwareType
        self.sha256 = sha256
        self.releaseNote = releaseNote
        self.releaseNoteCN = releaseNoteCN
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        status = c.decodeTolerantIntIfPresent(forKey: .status) ?? LocalFirmwareCheckStatus.unknownError.rawValue
        version = try c.decodeIfPresent(String.self, forKey: .version)
        firmwareType = try c.decodeIfPresent(String.self, forKey: .firmwareType)
        sha256 = try c.decodeIfPresent(String.self, forKey: .sha256)
        releaseNote = try c.decodeIfPresent(String.self, forKey: .releaseNote)
        releaseNoteCN = try c.decodeIfPresent(String.self, forKey: .releaseNoteCN)
    }

    var checkStatus: LocalFirmwareCheckStatus {
        LocalFirmwareCheckStatus(rawValue: status) ?? .unknownError
    }

    var preferredReleaseNote: String? {
        if let cn = releaseNoteCN?.trimmingCharacters(in: .whitespacesAndNewlines), !cn.isEmpty {
            return cn
        }
        if let note = releaseNote?.trimmingCharacters(in: .whitespacesAndNewlines), !note.isEmpty {
            return note
        }
        return nil
    }
}

struct LocalUpgradeParams: Encodable, Equatable, Sendable {
    let keepConfig: Bool
    let keepPackage: Bool

    enum CodingKeys: String, CodingKey {
        case keepConfig = "keep_config"
        case keepPackage = "keep_package"
    }
}

struct DPIConfigResponse: Codable, Equatable, Sendable {
    let libVersion: String
    let otaVersion: String
    let libUpdateAuto: Bool?
    let otaUpdateAuto: Bool?

    enum CodingKeys: String, CodingKey {
        case libVersion = "lib_version"
        case otaVersion = "ota_version"
        case libUpdateAuto = "lib_update_auto"
        case otaUpdateAuto = "ota_update_auto"
    }

    init(
        libVersion: String = "",
        otaVersion: String = "",
        libUpdateAuto: Bool? = nil,
        otaUpdateAuto: Bool? = nil
    ) {
        self.libVersion = libVersion
        self.otaVersion = otaVersion
        self.libUpdateAuto = libUpdateAuto
        self.otaUpdateAuto = otaUpdateAuto
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        libVersion = try c.decodeIfPresent(String.self, forKey: .libVersion) ?? ""
        otaVersion = try c.decodeIfPresent(String.self, forKey: .otaVersion) ?? ""
        libUpdateAuto = c.decodeTolerantBoolIfPresent(forKey: .libUpdateAuto)
        otaUpdateAuto = c.decodeTolerantBoolIfPresent(forKey: .otaUpdateAuto)
    }
}

struct DPILibCheckResponse: Codable, Equatable, Sendable {
    let upgradeAvailable: Bool
    let libNewVersion: String

    enum CodingKeys: String, CodingKey {
        case upgradeAvailable = "upgrade_available"
        case libNewVersion = "lib_new_version"
    }

    init(upgradeAvailable: Bool = false, libNewVersion: String = "") {
        self.upgradeAvailable = upgradeAvailable
        self.libNewVersion = libNewVersion
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        upgradeAvailable = c.decodeTolerantBoolIfPresent(forKey: .upgradeAvailable) ?? false
        libNewVersion = try c.decodeIfPresent(String.self, forKey: .libNewVersion) ?? ""
    }
}

struct DPILibUpgradeResponse: Codable, Equatable, Sendable {
    let status: Int

    init(status: Int = 0) {
        self.status = status
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        status = c.decodeTolerantIntIfPresent(forKey: .status) ?? -1
    }

    var isSuccess: Bool { status == 0 }
    var isAlreadyLatest: Bool { status == -8 }
}

// MARK: - F4.3 Admin Password, Timezone, Scheduled Tasks

struct SystemSetPasswordParams: Encodable, Equatable, Sendable {
    let username: String
    let oldPassword: String
    let newPassword: String

    enum CodingKeys: String, CodingKey {
        case username
        case oldPassword = "old_password"
        case newPassword = "new_password"
    }
}

enum SystemAdminValidation {
    /// Allowed characters from `app.49f8bf32.js.gz`:
    /// `/^[!@#$%&*()+=,.\x20\x5f\x2d\x2f\x5c\x5b\x5d\x5e\x7c<>?{}:;"'`~a-zA-Z0-9]+$/`
    private static let allowedCharacterSet: CharacterSet = {
        var set = CharacterSet()
        set.insert(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789")
        set.insert(charactersIn: "!@#$%&*()+=,. _-/\\[]^|<>?{}:;\"'`~")
        return set
    }()

    /// Special characters without `_` (`\x5f`), `|` (`\x7c`), or space (`\x20`),
    /// matching the `\d` and `[a-z]` security branches of `passwordSecurityReg` in `app.49f8bf32.js.gz`.
    private static let securitySpecialNoUnderscoreSet = CharacterSet(
        charactersIn: "!@#$%&*()+=,.-/\\[]^<>?{}:;\"'`~"
    )

    /// Special characters including `_` (`\x5f`) while excluding `|` (`\x7c`) and space (`\x20`),
    /// matching the `[A-Z]` security branch of `passwordSecurityReg` in `app.49f8bf32.js.gz`.
    private static let securitySpecialWithUnderscoreSet = CharacterSet(
        charactersIn: "!@#$%&*()+=,._-/\\[]^<>?{}:;\"'`~"
    )

    static func matchesAllowCharacterReg(_ password: String) -> Bool {
        guard !password.isEmpty else { return false }
        return password.unicodeScalars.allSatisfy { allowedCharacterSet.contains($0) }
    }

    static func matchesPasswordSecurityReg(_ password: String) -> Bool {
        let scalars = password.unicodeScalars
        let hasDigit = scalars.contains { $0 >= "0" && $0 <= "9" }
        let hasLower = scalars.contains { $0 >= "a" && $0 <= "z" }
        let hasUpper = scalars.contains { $0 >= "A" && $0 <= "Z" }
        let hasSpecialNoUnderscore = scalars.contains { securitySpecialNoUnderscoreSet.contains($0) }
        let hasSpecialWithUnderscore = scalars.contains { securitySpecialWithUnderscoreSet.contains($0) }

        return (hasSpecialNoUnderscore && hasDigit)
            || (hasSpecialNoUnderscore && hasLower)
            || (hasSpecialWithUnderscore && hasUpper)
            || (hasDigit && hasLower)
            || (hasDigit && hasUpper)
            || (hasLower && hasUpper)
    }

    static func validatePasswordChange(
        oldPassword: String,
        newPassword: String,
        confirmPassword: String
    ) -> String? {
        if oldPassword.isEmpty {
            return "请输入当前管理员密码。"
        }
        if newPassword.count < 10 || newPassword.count > 63 {
            return "新密码长度必须为 10 至 63 个字符。"
        }
        if !matchesAllowCharacterReg(newPassword) {
            return "新密码包含不支持的字符（仅支持大小写字母、数字及常见 ASCII 符号）。"
        }
        if !matchesPasswordSecurityReg(newPassword) {
            return "新密码至少需包含大写字母、小写字母、数字和特殊字符中的两种。"
        }
        if newPassword == oldPassword {
            return "新密码不能与当前密码相同。"
        }
        if confirmPassword != newPassword {
            return "两次输入的新密码不一致。"
        }
        return nil
    }

    static func validateFanTemperature(
        _ temperature: Int,
        minimum: Int = 70,
        maximum: Int = 90
    ) -> Bool {
        temperature >= minimum && temperature <= maximum
    }

    static func formatTwoDigits(_ value: Int) -> String {
        let clamped = max(0, min(99, value))
        return String(format: "%02d", clamped)
    }

    static func parseHourMinute(hour: String, min: String) -> (hour: Int, minute: Int)? {
        guard let h = Int(hour.trimmingCharacters(in: .whitespacesAndNewlines)),
              let m = Int(min.trimmingCharacters(in: .whitespacesAndNewlines)),
              (0...23).contains(h),
              (0...59).contains(m) else {
            return nil
        }
        return (h, m)
    }

    static func dateFromHourMinute(hour: String, min: String, calendar: Calendar = .current) -> Date {
        let parsed = parseHourMinute(hour: hour, min: min) ?? (0, 0)
        var components = calendar.dateComponents([.year, .month, .day], from: Date())
        components.hour = parsed.hour
        components.minute = parsed.minute
        components.second = 0
        return calendar.date(from: components) ?? Date()
    }

    static func hourMinuteStrings(from date: Date, calendar: Calendar = .current) -> (hour: String, min: String) {
        let components = calendar.dateComponents([.hour, .minute], from: date)
        return (
            formatTwoDigits(components.hour ?? 0),
            formatTwoDigits(components.minute ?? 0)
        )
    }
}

struct TimezoneConfigResponse: Codable, Equatable, Sendable {
    let zonename: String
    let timezone: String
    let tzoffset: String?
    let autotimezoneEnabled: Bool?
    let localtime: Int64?
    let timestamp: Int64?

    enum CodingKeys: String, CodingKey {
        case zonename
        case timezone
        case tzoffset
        case autotimezoneEnabled = "autotimezone_enabled"
        case localtime
        case timestamp
    }

    init(
        zonename: String = "UTC",
        timezone: String = "UTC",
        tzoffset: String? = nil,
        autotimezoneEnabled: Bool? = nil,
        localtime: Int64? = nil,
        timestamp: Int64? = nil
    ) {
        self.zonename = zonename
        self.timezone = timezone
        self.tzoffset = tzoffset
        self.autotimezoneEnabled = autotimezoneEnabled
        self.localtime = localtime
        self.timestamp = timestamp
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        zonename = try c.decodeIfPresent(String.self, forKey: .zonename) ?? "UTC"
        timezone = try c.decodeIfPresent(String.self, forKey: .timezone) ?? "UTC"
        tzoffset = try c.decodeIfPresent(String.self, forKey: .tzoffset)
        autotimezoneEnabled = c.decodeTolerantBoolIfPresent(forKey: .autotimezoneEnabled)
        localtime = c.decodeTolerantInt64IfPresent(forKey: .localtime)
        timestamp = c.decodeTolerantInt64IfPresent(forKey: .timestamp)
    }
}

struct TimezoneListItem: Codable, Identifiable, Equatable, Hashable, Sendable {
    var id: String { zonename }
    let timezone: String
    let zonename: String
    let links: [String]?

    init(timezone: String, zonename: String, links: [String]? = nil) {
        self.timezone = timezone
        self.zonename = zonename
        self.links = links
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        timezone = try c.decodeIfPresent(String.self, forKey: .timezone) ?? ""
        zonename = try c.decodeIfPresent(String.self, forKey: .zonename) ?? ""
        links = try c.decodeIfPresent([String].self, forKey: .links)
    }

    func matches(zonename target: String) -> Bool {
        zonename == target || (links?.contains(target) ?? false)
    }
}

struct TimezoneListResponse: Codable, Equatable, Sendable {
    let timezoneList: [TimezoneListItem]

    enum CodingKeys: String, CodingKey {
        case timezoneList = "timezone_list"
    }

    init(timezoneList: [TimezoneListItem] = []) {
        self.timezoneList = timezoneList
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        timezoneList = (try? c.decodeIfPresent([TimezoneListItem].self, forKey: .timezoneList)) ?? []
    }
}

struct TimezoneSetConfigParams: Encodable, Equatable, Sendable {
    let zonename: String
    let timezone: String
    let localtime: Int64?

    init(zonename: String, timezone: String, localtime: Int64? = nil) {
        self.zonename = zonename
        self.timezone = timezone
        self.localtime = localtime
    }
}

struct LEDPowerTimerConfig: Codable, Equatable, Sendable {
    var enable: Bool
    var turnonHour: String
    var turnonMin: String
    var turnoffHour: String
    var turnoffMin: String
    var week: [Int]

    enum CodingKeys: String, CodingKey {
        case enable
        case turnonHour = "turnon_hour"
        case turnonMin = "turnon_min"
        case turnoffHour = "turnoff_hour"
        case turnoffMin = "turnoff_min"
        case week
    }

    init(
        enable: Bool = false,
        turnonHour: String = "07",
        turnonMin: String = "00",
        turnoffHour: String = "22",
        turnoffMin: String = "00",
        week: [Int] = [0, 1, 2, 3, 4, 5, 6]
    ) {
        self.enable = enable
        self.turnonHour = Self.normalizeTwoDigits(turnonHour, fallback: "07")
        self.turnonMin = Self.normalizeTwoDigits(turnonMin, fallback: "00")
        self.turnoffHour = Self.normalizeTwoDigits(turnoffHour, fallback: "22")
        self.turnoffMin = Self.normalizeTwoDigits(turnoffMin, fallback: "00")
        self.week = week.sorted()
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enable = c.decodeTolerantBoolIfPresent(forKey: .enable) ?? false
        turnonHour = c.decodeZeroPaddedTwoDigitsIfPresent(forKey: .turnonHour) ?? "07"
        turnonMin = c.decodeZeroPaddedTwoDigitsIfPresent(forKey: .turnonMin) ?? "00"
        turnoffHour = c.decodeZeroPaddedTwoDigitsIfPresent(forKey: .turnoffHour) ?? "22"
        turnoffMin = c.decodeZeroPaddedTwoDigitsIfPresent(forKey: .turnoffMin) ?? "00"
        let decodedWeek = (try? c.decodeIfPresent([Int].self, forKey: .week)) ?? [0, 1, 2, 3, 4, 5, 6]
        week = decodedWeek.sorted()
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(enable, forKey: .enable)
        try c.encode(Self.normalizeTwoDigits(turnonHour, fallback: "07"), forKey: .turnonHour)
        try c.encode(Self.normalizeTwoDigits(turnonMin, fallback: "00"), forKey: .turnonMin)
        try c.encode(Self.normalizeTwoDigits(turnoffHour, fallback: "22"), forKey: .turnoffHour)
        try c.encode(Self.normalizeTwoDigits(turnoffMin, fallback: "00"), forKey: .turnoffMin)
        try c.encode(week.sorted(), forKey: .week)
    }

    var hasDistinctOnOffTimes: Bool {
        Self.normalizeTwoDigits(turnonHour, fallback: "07") != Self.normalizeTwoDigits(turnoffHour, fallback: "22")
            || Self.normalizeTwoDigits(turnonMin, fallback: "00") != Self.normalizeTwoDigits(turnoffMin, fallback: "00")
    }

    private static func normalizeTwoDigits(_ raw: String, fallback: String) -> String {
        if let num = Int(raw.trimmingCharacters(in: .whitespacesAndNewlines)) {
            return SystemAdminValidation.formatTwoDigits(num)
        }
        return fallback
    }
}

struct RebootTimerConfig: Codable, Equatable, Sendable {
    var enable: Bool
    var hour: String
    var min: String
    var week: [Int]

    init(
        enable: Bool = false,
        hour: String = "03",
        min: String = "00",
        week: [Int] = [0, 1, 2, 3, 4, 5, 6]
    ) {
        self.enable = enable
        self.hour = Self.normalizeTwoDigits(hour, fallback: "03")
        self.min = Self.normalizeTwoDigits(min, fallback: "00")
        self.week = week.sorted()
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enable = c.decodeTolerantBoolIfPresent(forKey: .enable) ?? false
        hour = c.decodeZeroPaddedTwoDigitsIfPresent(forKey: .hour) ?? "03"
        min = c.decodeZeroPaddedTwoDigitsIfPresent(forKey: .min) ?? "00"
        let decodedWeek = (try? c.decodeIfPresent([Int].self, forKey: .week)) ?? [0, 1, 2, 3, 4, 5, 6]
        week = decodedWeek.sorted()
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(enable, forKey: .enable)
        try c.encode(Self.normalizeTwoDigits(hour, fallback: "03"), forKey: .hour)
        try c.encode(Self.normalizeTwoDigits(min, fallback: "00"), forKey: .min)
        try c.encode(week.sorted(), forKey: .week)
    }

    private enum CodingKeys: String, CodingKey {
        case enable
        case hour
        case min
        case week
    }

    private static func normalizeTwoDigits(_ raw: String, fallback: String) -> String {
        if let num = Int(raw.trimmingCharacters(in: .whitespacesAndNewlines)) {
            return SystemAdminValidation.formatTwoDigits(num)
        }
        return fallback
    }
}

enum WiFiTimerFunc: String, Codable, CaseIterable, Sendable {
    case turnOnOff = "turn_onoff"
    case powerSwitch = "power_switch"

    var label: String {
        switch self {
        case .turnOnOff: return "定时开关"
        case .powerSwitch: return "定时调节发射功率"
        }
    }
}

enum WiFiPowerLevel: String, Codable, CaseIterable, Sendable {
    case max = "Max"
    case high = "High"
    case medium = "Medium"
    case low = "Low"
}

struct WiFiTimerItem: Codable, Equatable, Identifiable, Sendable {
    var id: String { "\(band)-\(guest)-\(funcMode)" }

    let band: String
    let guest: Int
    var funcMode: String
    var enable: Bool
    var week: [Int]
    var turnonHour: String?
    var turnonMin: String?
    var turnoffHour: String?
    var turnoffMin: String?
    var switchHour: String?
    var switchMin: String?
    var switchPower: String?
    var restoreHour: String?
    var restoreMin: String?
    var restorePower: String?

    enum CodingKeys: String, CodingKey {
        case band
        case guest
        case funcMode = "func"
        case enable
        case week
        case turnonHour = "turnon_hour"
        case turnonMin = "turnon_min"
        case turnoffHour = "turnoff_hour"
        case turnoffMin = "turnoff_min"
        case switchHour = "switch_hour"
        case switchMin = "switch_min"
        case switchPower = "switch_power"
        case restoreHour = "restore_hour"
        case restoreMin = "restore_min"
        case restorePower = "restore_power"
    }

    init(
        band: String,
        guest: Int = 0,
        funcMode: String = WiFiTimerFunc.turnOnOff.rawValue,
        enable: Bool = false,
        week: [Int] = [0, 1, 2, 3, 4, 5, 6],
        turnonHour: String? = "07",
        turnonMin: String? = "00",
        turnoffHour: String? = "22",
        turnoffMin: String? = "00",
        switchHour: String? = nil,
        switchMin: String? = nil,
        switchPower: String? = nil,
        restoreHour: String? = nil,
        restoreMin: String? = nil,
        restorePower: String? = nil
    ) {
        self.band = band
        self.guest = guest
        self.funcMode = band.lowercased() == "mld" ? WiFiTimerFunc.turnOnOff.rawValue : funcMode
        self.enable = enable
        self.week = week.sorted()
        self.turnonHour = turnonHour.map { Self.normalizeOptionalTwoDigits($0) }
        self.turnonMin = turnonMin.map { Self.normalizeOptionalTwoDigits($0) }
        self.turnoffHour = turnoffHour.map { Self.normalizeOptionalTwoDigits($0) }
        self.turnoffMin = turnoffMin.map { Self.normalizeOptionalTwoDigits($0) }
        self.switchHour = switchHour.map { Self.normalizeOptionalTwoDigits($0) }
        self.switchMin = switchMin.map { Self.normalizeOptionalTwoDigits($0) }
        self.switchPower = switchPower
        self.restoreHour = restoreHour.map { Self.normalizeOptionalTwoDigits($0) }
        self.restoreMin = restoreMin.map { Self.normalizeOptionalTwoDigits($0) }
        self.restorePower = restorePower
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        band = try c.decodeIfPresent(String.self, forKey: .band) ?? ""
        if let guestInt = c.decodeTolerantIntIfPresent(forKey: .guest) {
            guest = guestInt
        } else if let guestBool = c.decodeTolerantBoolIfPresent(forKey: .guest) {
            guest = guestBool ? 1 : 0
        } else {
            guest = 0
        }
        let decodedFunc = try c.decodeIfPresent(String.self, forKey: .funcMode) ?? WiFiTimerFunc.turnOnOff.rawValue
        funcMode = band.lowercased() == "mld" ? WiFiTimerFunc.turnOnOff.rawValue : decodedFunc
        enable = c.decodeTolerantBoolIfPresent(forKey: .enable) ?? false
        week = ((try? c.decodeIfPresent([Int].self, forKey: .week)) ?? [0, 1, 2, 3, 4, 5, 6]).sorted()
        turnonHour = c.decodeZeroPaddedTwoDigitsIfPresent(forKey: .turnonHour)
        turnonMin = c.decodeZeroPaddedTwoDigitsIfPresent(forKey: .turnonMin)
        turnoffHour = c.decodeZeroPaddedTwoDigitsIfPresent(forKey: .turnoffHour)
        turnoffMin = c.decodeZeroPaddedTwoDigitsIfPresent(forKey: .turnoffMin)
        switchHour = c.decodeZeroPaddedTwoDigitsIfPresent(forKey: .switchHour)
        switchMin = c.decodeZeroPaddedTwoDigitsIfPresent(forKey: .switchMin)
        switchPower = try c.decodeIfPresent(String.self, forKey: .switchPower)
        restoreHour = c.decodeZeroPaddedTwoDigitsIfPresent(forKey: .restoreHour)
        restoreMin = c.decodeZeroPaddedTwoDigitsIfPresent(forKey: .restoreMin)
        restorePower = try c.decodeIfPresent(String.self, forKey: .restorePower)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        let effectiveFunc = isMLD ? WiFiTimerFunc.turnOnOff.rawValue : funcMode
        try c.encode(band, forKey: .band)
        try c.encode(guest, forKey: .guest)
        try c.encode(effectiveFunc, forKey: .funcMode)
        try c.encode(enable, forKey: .enable)
        try c.encode(week.sorted(), forKey: .week)
        if effectiveFunc == WiFiTimerFunc.powerSwitch.rawValue {
            try c.encodeIfPresent(switchHour.map(Self.normalizeOptionalTwoDigits), forKey: .switchHour)
            try c.encodeIfPresent(switchMin.map(Self.normalizeOptionalTwoDigits), forKey: .switchMin)
            try c.encodeIfPresent(switchPower, forKey: .switchPower)
            try c.encodeIfPresent(restoreHour.map(Self.normalizeOptionalTwoDigits), forKey: .restoreHour)
            try c.encodeIfPresent(restoreMin.map(Self.normalizeOptionalTwoDigits), forKey: .restoreMin)
            try c.encodeIfPresent(restorePower, forKey: .restorePower)
        } else {
            try c.encodeIfPresent(turnonHour.map(Self.normalizeOptionalTwoDigits), forKey: .turnonHour)
            try c.encodeIfPresent(turnonMin.map(Self.normalizeOptionalTwoDigits), forKey: .turnonMin)
            try c.encodeIfPresent(turnoffHour.map(Self.normalizeOptionalTwoDigits), forKey: .turnoffHour)
            try c.encodeIfPresent(turnoffMin.map(Self.normalizeOptionalTwoDigits), forKey: .turnoffMin)
        }
    }

    var isUnsupportedBand: Bool {
        let lower = band.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return lower == "6g" || lower == "s1g"
    }

    var isMLD: Bool {
        band.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "mld"
    }

    var supportsPowerSwitch: Bool {
        !isMLD && guest == 0
    }

    var bandDisplayName: String {
        switch band.uppercased() {
        case "2G": return guest == 1 ? "2.4G 访客 Wi-Fi" : "2.4G 主 Wi-Fi"
        case "5G": return guest == 1 ? "5G 访客 Wi-Fi" : "5G 主 Wi-Fi"
        case "MLD": return guest == 1 ? "MLO 访客 Wi-Fi (MLD)" : "MLO Wi-Fi (MLD)"
        default: return guest == 1 ? "\(band) 访客 Wi-Fi" : "\(band) Wi-Fi"
        }
    }

    var hasDistinctTimesWhenEnabled: Bool {
        guard enable else { return true }
        if funcMode == WiFiTimerFunc.powerSwitch.rawValue {
            guard let sH = switchHour.map(Self.normalizeOptionalTwoDigits),
                  let sM = switchMin.map(Self.normalizeOptionalTwoDigits),
                  let rH = restoreHour.map(Self.normalizeOptionalTwoDigits),
                  let rM = restoreMin.map(Self.normalizeOptionalTwoDigits) else {
                return false
            }
            return sH != rH || sM != rM
        }
        guard let onH = turnonHour.map(Self.normalizeOptionalTwoDigits),
              let onM = turnonMin.map(Self.normalizeOptionalTwoDigits),
              let offH = turnoffHour.map(Self.normalizeOptionalTwoDigits),
              let offM = turnoffMin.map(Self.normalizeOptionalTwoDigits) else {
            return false
        }
        return onH != offH || onM != offM
    }

    private static func normalizeOptionalTwoDigits(_ raw: String) -> String {
        if let num = Int(raw.trimmingCharacters(in: .whitespacesAndNewlines)) {
            return SystemAdminValidation.formatTwoDigits(num)
        }
        return raw
    }
}

struct WiFiTurnOnOffPreset: Equatable, Sendable {
    var enable: Bool
    var turnonHour: String
    var turnonMin: String
    var turnoffHour: String
    var turnoffMin: String
    var week: [Int]

    init(
        enable: Bool = false,
        turnonHour: String = "07",
        turnonMin: String = "00",
        turnoffHour: String = "22",
        turnoffMin: String = "00",
        week: [Int] = [0, 1, 2, 3, 4, 5, 6]
    ) {
        self.enable = enable
        self.turnonHour = Self.normalizeTwoDigits(turnonHour, fallback: "07")
        self.turnonMin = Self.normalizeTwoDigits(turnonMin, fallback: "00")
        self.turnoffHour = Self.normalizeTwoDigits(turnoffHour, fallback: "22")
        self.turnoffMin = Self.normalizeTwoDigits(turnoffMin, fallback: "00")
        self.week = week.sorted()
    }

    init(from item: WiFiTimerItem) {
        self.init(
            enable: item.enable,
            turnonHour: item.turnonHour ?? "07",
            turnonMin: item.turnonMin ?? "00",
            turnoffHour: item.turnoffHour ?? "22",
            turnoffMin: item.turnoffMin ?? "00",
            week: item.week
        )
    }

    var hasDistinctTimesWhenEnabled: Bool {
        guard enable else { return true }
        let onH = Self.normalizeTwoDigits(turnonHour, fallback: "07")
        let onM = Self.normalizeTwoDigits(turnonMin, fallback: "00")
        let offH = Self.normalizeTwoDigits(turnoffHour, fallback: "22")
        let offM = Self.normalizeTwoDigits(turnoffMin, fallback: "00")
        return onH != offH || onM != offM
    }

    func toWiFiTimerItem(band: String, guest: Int) -> WiFiTimerItem {
        WiFiTimerItem(
            band: band,
            guest: guest,
            funcMode: WiFiTimerFunc.turnOnOff.rawValue,
            enable: enable,
            week: week.sorted(),
            turnonHour: Self.normalizeTwoDigits(turnonHour, fallback: "07"),
            turnonMin: Self.normalizeTwoDigits(turnonMin, fallback: "00"),
            turnoffHour: Self.normalizeTwoDigits(turnoffHour, fallback: "22"),
            turnoffMin: Self.normalizeTwoDigits(turnoffMin, fallback: "00"),
            switchHour: nil,
            switchMin: nil,
            switchPower: nil,
            restoreHour: nil,
            restoreMin: nil,
            restorePower: nil
        )
    }

    private static func normalizeTwoDigits(_ raw: String, fallback: String) -> String {
        if let num = Int(raw.trimmingCharacters(in: .whitespacesAndNewlines)) {
            return SystemAdminValidation.formatTwoDigits(num)
        }
        return fallback
    }
}

struct WiFiPowerSwitchPreset: Equatable, Sendable {
    var enable: Bool
    var switchHour: String
    var switchMin: String
    var switchPower: String
    var restoreHour: String
    var restoreMin: String
    var restorePower: String
    var week: [Int]

    init(
        enable: Bool = false,
        switchHour: String = "22",
        switchMin: String = "00",
        switchPower: String = WiFiPowerLevel.low.rawValue,
        restoreHour: String = "07",
        restoreMin: String = "00",
        restorePower: String = WiFiPowerLevel.max.rawValue,
        week: [Int] = [0, 1, 2, 3, 4, 5, 6]
    ) {
        self.enable = enable
        self.switchHour = Self.normalizeTwoDigits(switchHour, fallback: "22")
        self.switchMin = Self.normalizeTwoDigits(switchMin, fallback: "00")
        self.switchPower = WiFiPowerLevel(rawValue: switchPower)?.rawValue ?? WiFiPowerLevel.low.rawValue
        self.restoreHour = Self.normalizeTwoDigits(restoreHour, fallback: "07")
        self.restoreMin = Self.normalizeTwoDigits(restoreMin, fallback: "00")
        self.restorePower = WiFiPowerLevel(rawValue: restorePower)?.rawValue ?? WiFiPowerLevel.max.rawValue
        self.week = week.sorted()
    }

    init(from item: WiFiTimerItem) {
        self.init(
            enable: item.enable,
            switchHour: item.switchHour ?? "22",
            switchMin: item.switchMin ?? "00",
            switchPower: item.switchPower ?? WiFiPowerLevel.low.rawValue,
            restoreHour: item.restoreHour ?? "07",
            restoreMin: item.restoreMin ?? "00",
            restorePower: item.restorePower ?? WiFiPowerLevel.max.rawValue,
            week: item.week
        )
    }

    var hasDistinctTimesWhenEnabled: Bool {
        guard enable else { return true }
        let sH = Self.normalizeTwoDigits(switchHour, fallback: "22")
        let sM = Self.normalizeTwoDigits(switchMin, fallback: "00")
        let rH = Self.normalizeTwoDigits(restoreHour, fallback: "07")
        let rM = Self.normalizeTwoDigits(restoreMin, fallback: "00")
        return sH != rH || sM != rM
    }

    func toWiFiTimerItem(band: String) -> WiFiTimerItem {
        WiFiTimerItem(
            band: band,
            guest: 0,
            funcMode: WiFiTimerFunc.powerSwitch.rawValue,
            enable: enable,
            week: week.sorted(),
            turnonHour: nil,
            turnonMin: nil,
            turnoffHour: nil,
            turnoffMin: nil,
            switchHour: Self.normalizeTwoDigits(switchHour, fallback: "22"),
            switchMin: Self.normalizeTwoDigits(switchMin, fallback: "00"),
            switchPower: switchPower,
            restoreHour: Self.normalizeTwoDigits(restoreHour, fallback: "07"),
            restoreMin: Self.normalizeTwoDigits(restoreMin, fallback: "00"),
            restorePower: restorePower
        )
    }

    private static func normalizeTwoDigits(_ raw: String, fallback: String) -> String {
        if let num = Int(raw.trimmingCharacters(in: .whitespacesAndNewlines)) {
            return SystemAdminValidation.formatTwoDigits(num)
        }
        return fallback
    }
}

struct WiFiBandTimerDraft: Equatable, Identifiable, Sendable {
    var id: String { band.uppercased() }

    let band: String
    var activeFunc: String {
        didSet {
            if isMLD {
                activeFunc = WiFiTimerFunc.turnOnOff.rawValue
            }
        }
    }
    var turnOnOff: WiFiTurnOnOffPreset
    var powerSwitch: WiFiPowerSwitchPreset
    var guestTurnOnOff: WiFiTurnOnOffPreset?

    init(
        band: String,
        activeFunc: String = WiFiTimerFunc.turnOnOff.rawValue,
        turnOnOff: WiFiTurnOnOffPreset = WiFiTurnOnOffPreset(),
        powerSwitch: WiFiPowerSwitchPreset = WiFiPowerSwitchPreset(),
        guestTurnOnOff: WiFiTurnOnOffPreset? = nil
    ) {
        let normalizedBand = band.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        self.band = normalizedBand
        if normalizedBand == "MLD" {
            self.activeFunc = WiFiTimerFunc.turnOnOff.rawValue
        } else if let validFunc = WiFiTimerFunc(rawValue: activeFunc) {
            self.activeFunc = validFunc.rawValue
        } else {
            self.activeFunc = WiFiTimerFunc.turnOnOff.rawValue
        }
        self.turnOnOff = turnOnOff
        self.powerSwitch = powerSwitch
        self.guestTurnOnOff = guestTurnOnOff
    }

    var isUnsupportedBand: Bool {
        let lower = band.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return lower == "6g" || lower == "s1g"
    }

    var isMLD: Bool {
        band.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "mld"
    }

    var supportsPowerSwitch: Bool {
        !isMLD
    }

    var effectiveActiveFunc: String {
        isMLD ? WiFiTimerFunc.turnOnOff.rawValue : activeFunc
    }

    var isPowerSwitchActive: Bool {
        supportsPowerSwitch && effectiveActiveFunc == WiFiTimerFunc.powerSwitch.rawValue
    }

    var bandDisplayName: String {
        switch band.uppercased() {
        case "2G": return "2.4G Wi-Fi"
        case "5G": return "5G Wi-Fi"
        case "MLD": return "MLO Wi-Fi (MLD)"
        default: return "\(band) Wi-Fi"
        }
    }

    var hasDistinctTimesWhenEnabled: Bool {
        if isPowerSwitchActive {
            return powerSwitch.hasDistinctTimesWhenEnabled
        }
        return turnOnOff.hasDistinctTimesWhenEnabled && (guestTurnOnOff?.hasDistinctTimesWhenEnabled ?? true)
    }

    func activeWiFiTimerItems() -> [WiFiTimerItem] {
        if isPowerSwitchActive {
            return [powerSwitch.toWiFiTimerItem(band: band)]
        }
        var items = [turnOnOff.toWiFiTimerItem(band: band, guest: 0)]
        if let guestTurnOnOff {
            items.append(guestTurnOnOff.toWiFiTimerItem(band: band, guest: 1))
        }
        return items
    }
}

struct WiFiTimerResponse: Decodable, Equatable, Sendable {
    let wifi: [WiFiTimerItem]
    let wifiFunc2G: String?
    let wifiFunc5G: String?
    let wifiFuncMLD: String?

    enum CodingKeys: String, CodingKey {
        case wifi
        case wifiFunc2G = "wifi_func_2g"
        case wifiFunc5G = "wifi_func_5g"
        case wifiFuncMLD = "wifi_func_mld"
    }

    init(
        wifi: [WiFiTimerItem] = [],
        wifiFunc2G: String? = nil,
        wifiFunc5G: String? = nil,
        wifiFuncMLD: String? = nil
    ) {
        self.wifi = wifi.filter { !$0.isUnsupportedBand }
        self.wifiFunc2G = wifiFunc2G
        self.wifiFunc5G = wifiFunc5G
        self.wifiFuncMLD = wifiFuncMLD
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let rawItems = (try? c.decodeIfPresent([WiFiTimerItem].self, forKey: .wifi)) ?? []
        wifi = rawItems.filter { !$0.isUnsupportedBand }
        wifiFunc2G = try c.decodeIfPresent(String.self, forKey: .wifiFunc2G)
        wifiFunc5G = try c.decodeIfPresent(String.self, forKey: .wifiFunc5G)
        wifiFuncMLD = try c.decodeIfPresent(String.self, forKey: .wifiFuncMLD)
    }

    func wifiFunc(forBand band: String) -> String? {
        switch band.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "2g": return wifiFunc2G
        case "5g": return wifiFunc5G
        case "mld": return wifiFuncMLD
        default: return nil
        }
    }

    func bandDrafts() -> [WiFiBandTimerDraft] {
        var encounterOrder: [String] = []
        var grouped: [String: [WiFiTimerItem]] = [:]

        for item in wifi where !item.isUnsupportedBand {
            let key = item.band.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            guard !key.isEmpty else { continue }
            if grouped[key] == nil {
                encounterOrder.append(key)
                grouped[key] = []
            }
            grouped[key]?.append(item)
        }

        let canonicalPriority: [String: Int] = ["2G": 0, "5G": 1, "MLD": 2]
        let sortedBands = encounterOrder.sorted { lhs, rhs in
            let lPrio = canonicalPriority[lhs]
            let rPrio = canonicalPriority[rhs]
            switch (lPrio, rPrio) {
            case let (l?, r?): return l < r
            case (_?, nil): return true
            case (nil, _?): return false
            case (nil, nil):
                return (encounterOrder.firstIndex(of: lhs) ?? 0) < (encounterOrder.firstIndex(of: rhs) ?? 0)
            }
        }

        return sortedBands.map { bandKey in
            let items = grouped[bandKey] ?? []
            let mainTurnOnOffItem = items.first { $0.guest == 0 && $0.funcMode != WiFiTimerFunc.powerSwitch.rawValue }
            let mainPowerSwitchItem = items.first { $0.guest == 0 && $0.funcMode == WiFiTimerFunc.powerSwitch.rawValue }
            let guestTurnOnOffItem = items.first { $0.guest == 1 && $0.funcMode != WiFiTimerFunc.powerSwitch.rawValue }

            let activeFuncCandidate = wifiFunc(forBand: bandKey)
                ?? items.first?.funcMode
                ?? WiFiTimerFunc.turnOnOff.rawValue

            return WiFiBandTimerDraft(
                band: bandKey,
                activeFunc: activeFuncCandidate,
                turnOnOff: mainTurnOnOffItem.map(WiFiTurnOnOffPreset.init(from:)) ?? WiFiTurnOnOffPreset(),
                powerSwitch: mainPowerSwitchItem.map(WiFiPowerSwitchPreset.init(from:)) ?? WiFiPowerSwitchPreset(),
                guestTurnOnOff: guestTurnOnOffItem.map(WiFiTurnOnOffPreset.init(from:))
            )
        }
    }
}

struct WiFiTimerSetParams: Encodable, Equatable, Sendable {
    let wifi: [WiFiTimerItem]

    init(wifi: [WiFiTimerItem]) {
        var seenKeys = Set<String>()
        var sanitizedItems: [WiFiTimerItem] = []

        for item in wifi where !item.isUnsupportedBand {
            var sanitized = item
            if sanitized.isMLD {
                sanitized.funcMode = WiFiTimerFunc.turnOnOff.rawValue
            }
            let dedupKey = "\(sanitized.band.trimmingCharacters(in: .whitespacesAndNewlines).uppercased())-\(sanitized.guest)"
            guard seenKeys.insert(dedupKey).inserted else { continue }
            sanitizedItems.append(sanitized)
        }

        self.wifi = sanitizedItems
    }

    init(bandDrafts: [WiFiBandTimerDraft]) {
        let items = bandDrafts
            .filter { !$0.isUnsupportedBand }
            .flatMap { $0.activeWiFiTimerItems() }
        self.init(wifi: items)
    }
}

// MARK: - F4.4 Physical Toggle Switch (`switch-button.*`)

struct SwitchButtonSubFunc: Codable, Identifiable, Equatable, Hashable, Sendable {
    var id: String { funcName }
    let funcName: String

    enum CodingKeys: String, CodingKey {
        case funcName = "func"
    }

    init(funcName: String) {
        self.funcName = funcName
    }
}

struct SwitchButtonFuncItem: Codable, Identifiable, Equatable, Hashable, Sendable {
    var id: String { funcName }
    let funcName: String
    let subFunc: [SwitchButtonSubFunc]?

    enum CodingKeys: String, CodingKey {
        case funcName = "func"
        case subFunc = "sub_func"
    }

    init(funcName: String, subFunc: [SwitchButtonSubFunc]? = nil) {
        self.funcName = funcName
        self.subFunc = subFunc
    }
}

struct SwitchButtonFuncsResponse: Codable, Equatable, Sendable {
    let funcs: [SwitchButtonFuncItem]

    init(funcs: [SwitchButtonFuncItem] = []) {
        self.funcs = funcs
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        funcs = (try? c.decodeIfPresent([SwitchButtonFuncItem].self, forKey: .funcs)) ?? []
    }

    private enum CodingKeys: String, CodingKey {
        case funcs
    }
}

struct SwitchButtonConfigResponse: Codable, Equatable, Sendable {
    let funcName: String
    let subFunc: String?

    enum CodingKeys: String, CodingKey {
        case funcName = "func"
        case subFunc = "sub_func"
    }

    init(funcName: String = "none", subFunc: String? = nil) {
        self.funcName = funcName
        self.subFunc = subFunc
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        funcName = try c.decodeIfPresent(String.self, forKey: .funcName) ?? "none"
        subFunc = try c.decodeIfPresent(String.self, forKey: .subFunc)
    }
}

struct SwitchButtonSyncCheckParams: Encodable, Equatable, Sendable {
    let funcName: String
    let subFunc: String?

    enum CodingKeys: String, CodingKey {
        case funcName = "func"
        case subFunc = "sub_func"
    }
}

struct SwitchButtonSyncCheckResponse: Codable, Equatable, Sendable {
    let syncStatus: Int
    let errCode: Int?
    let errMsg: String?

    enum CodingKeys: String, CodingKey {
        case syncStatus = "sync_status"
        case errCode = "err_code"
        case errMsg = "err_msg"
    }

    init(syncStatus: Int = 1, errCode: Int? = nil, errMsg: String? = nil) {
        self.syncStatus = syncStatus
        self.errCode = errCode
        self.errMsg = errMsg
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        syncStatus = c.decodeTolerantIntIfPresent(forKey: .syncStatus) ?? 1
        errCode = c.decodeTolerantIntIfPresent(forKey: .errCode)
        errMsg = try c.decodeIfPresent(String.self, forKey: .errMsg)
    }

    var needsUserConfirmationToSync: Bool {
        syncStatus == 0
    }
}

struct SwitchButtonSetConfigParams: Encodable, Equatable, Sendable {
    let funcName: String
    let subFunc: String?
    let sync: Bool

    enum CodingKeys: String, CodingKey {
        case funcName = "func"
        case subFunc = "sub_func"
        case sync
    }
}

struct SwitchButtonPendingSyncConfirmation: Equatable, Sendable {
    let funcName: String
    let subFunc: String?
}

// MARK: - F4.5 System Logs (`logread.*`)

enum SystemLogTab: String, CaseIterable, Identifiable, Sendable {
    case system
    case kernel
    case crash
    case cloud
    case nginx

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "系统日志"
        case .kernel: return "内核日志"
        case .crash: return "崩溃日志"
        case .cloud: return "云端日志"
        case .nginx: return "Nginx 错误日志"
        }
    }

    var shortTitle: String {
        switch self {
        case .system: return "系统"
        case .kernel: return "内核"
        case .crash: return "崩溃"
        case .cloud: return "云端"
        case .nginx: return "Nginx"
        }
    }

    static func visibleTabs(isMeshNode: Bool) -> [SystemLogTab] {
        if isMeshNode {
            return [.system, .kernel, .crash, .nginx]
        }
        return allCases
    }
}

enum SystemLogLevel: String, CaseIterable, Identifiable, Sendable {
    case all
    case info
    case error

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "全部级别"
        case .info: return "信息 (Info)"
        case .error: return "错误 (Error)"
        }
    }
}

struct LogModuleListResponse: Decodable, Equatable, Sendable {
    let modules: [String]

    init(modules: [String] = []) {
        self.modules = modules
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        modules = (try? c.decodeIfPresent([String].self, forKey: .modules)) ?? []
    }

    private enum CodingKeys: String, CodingKey {
        case modules
    }
}

struct LogTextResponse: Decodable, Equatable, Sendable {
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

struct LogSystemQueryParams: Encodable, Equatable, Sendable {
    let level: String
    let module: [String]
    let keyword: String
}

struct LogCloudQueryParams: Encodable, Equatable, Sendable {
    let module: String

    init(module: String = "gl-cloud") {
        self.module = module
    }
}

struct LogNginxQueryParams: Encodable, Equatable, Sendable {
    let type: String

    init(type: String = "error") {
        self.type = type
    }
}

struct LogExportParams: Encodable, Equatable, Sendable {
    let debugLogsEn: Bool

    enum CodingKeys: String, CodingKey {
        case debugLogsEn = "debug_logs_en"
    }
}

struct BoundedLogContent: Equatable, Sendable {
    static let defaultMaxLines = 800
    static let defaultMaxBytes = 262_144
    static let empty = BoundedLogContent(
        displayedText: "",
        totalLineCount: 0,
        displayedLineCount: 0,
        totalByteCount: 0,
        isTruncated: false
    )

    let displayedText: String
    let totalLineCount: Int
    let displayedLineCount: Int
    let totalByteCount: Int
    let isTruncated: Bool
}

extension SystemAdminValidation {
    /// Keyword regex from `gl-sdk4-ui-logview.common.js.gz`: `/^[A-Za-z0-9 .\-_:#/]*$/`
    static func isValidLogKeyword(_ keyword: String) -> Bool {
        guard !keyword.isEmpty else { return true }
        return keyword.unicodeScalars.allSatisfy { scalar in
            (scalar >= "A" && scalar <= "Z")
                || (scalar >= "a" && scalar <= "z")
                || (scalar >= "0" && scalar <= "9")
                || scalar == " "
                || scalar == "."
                || scalar == "-"
                || scalar == "_"
                || scalar == ":"
                || scalar == "#"
                || scalar == "/"
        }
    }

    /// Strips ANSI SGR escape sequences (`\u{1B}\[[0-9;]*m`) as in `logview.sgrReplace`.
    static func stripANSISGR(_ text: String) -> String {
        guard text.contains("\u{1B}[") else { return text }
        return text.replacingOccurrences(
            of: #"\x1B\[[0-9;]*m"#,
            with: "",
            options: .regularExpression
        )
    }

    /// Cleans ANSI SGR sequences and tails the last `maxLines` lines (and `maxBytes` UTF-8 bytes) so large (>1 MB) router logs render smoothly.
    static func formatBoundedLog(
        _ rawLog: String,
        maxLines: Int = BoundedLogContent.defaultMaxLines,
        maxBytes: Int = BoundedLogContent.defaultMaxBytes
    ) -> BoundedLogContent {
        let cleaned = stripANSISGR(rawLog)
        guard !cleaned.isEmpty else {
            return .empty
        }

        let effectiveMaxLines = max(1, maxLines)
        let effectiveMaxBytes = max(1, maxBytes)
        let totalByteCount = cleaned.utf8.count
        var lines = cleaned.split(separator: "\n", omittingEmptySubsequences: false)
        if lines.count > 1, lines.last?.isEmpty == true {
            lines.removeLast()
        }
        let totalLineCount = lines.count

        var isTruncated = totalLineCount > effectiveMaxLines
        let selectedLines = isTruncated ? Array(lines.suffix(effectiveMaxLines)) : lines
        var displayedText = selectedLines.joined(separator: "\n")
        var displayedLineCount = selectedLines.count

        let utf8 = displayedText.utf8
        if utf8.count > effectiveMaxBytes {
            let dropCount = utf8.count - effectiveMaxBytes
            var startIdx = utf8.index(utf8.startIndex, offsetBy: dropCount)
            while startIdx < utf8.endIndex && (utf8[startIdx] & 0xC0) == 0x80 {
                startIdx = utf8.index(after: startIdx)
            }
            displayedText = String(decoding: utf8[startIdx...], as: UTF8.self)
            isTruncated = true
            let suffixLines = displayedText.split(separator: "\n", omittingEmptySubsequences: false)
            displayedLineCount = suffixLines.count
        }

        return BoundedLogContent(
            displayedText: displayedText,
            totalLineCount: totalLineCount,
            displayedLineCount: displayedLineCount,
            totalByteCount: totalByteCount,
            isTruncated: isTruncated
        )
    }

    static func localizedLogModuleName(_ module: String) -> String {
        switch module {
        case "all": return "全部模块"
        case "modem": return "蜂窝网络"
        case "repeater": return "无线中继"
        case "wifi": return "无线"
        case "vpn": return "VPN"
        case "cloud": return "GoodCloud"
        case "ddns": return "动态 DNS"
        case "tethering": return "USB 网络共享"
        case "ipv6": return "IPv6"
        case "upgrade": return "固件升级"
        default: return module
        }
    }
}

// MARK: - F4.5 Security Scan (`security-scan.*` & `/ws?sid=`)

enum FlexibleJSONValue: Codable, Equatable, Hashable, Sendable {
    case string(String)
    case int(Int64)
    case double(Double)
    case bool(Bool)
    case object([String: FlexibleJSONValue])
    case array([FlexibleJSONValue])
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
        } else if let arrVal = try? container.decode([FlexibleJSONValue].self) {
            self = .array(arrVal)
        } else if let objVal = try? container.decode([String: FlexibleJSONValue].self) {
            self = .object(objVal)
        } else {
            throw DecodingError.typeMismatch(
                FlexibleJSONValue.self,
                DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Unsupported JSON value")
            )
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let v): try container.encode(v)
        case .int(let v): try container.encode(v)
        case .double(let v): try container.encode(v)
        case .bool(let v): try container.encode(v)
        case .object(let v): try container.encode(v)
        case .array(let v): try container.encode(v)
        case .null: try container.encodeNil()
        }
    }
}

enum SecurityScanItemStatus: String, Equatable, Sendable {
    case scanning = "1"
    case fixing = "2"
    case safe = "3"
    case suggestion = "4"
    case danger = "5"
    case unknown = "0"

    init(rawFlexibleString: String) {
        let normalized = rawFlexibleString.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        switch normalized {
        case "1", "scanning":
            self = .scanning
        case "2", "fixing":
            self = .fixing
        case "3", "safe", "ok", "pass":
            self = .safe
        case "4", "suggestion", "warning", "medium", "medium_risk":
            self = .suggestion
        case "5", "danger", "risk", "high", "high_risk", "critical":
            self = .danger
        default:
            self = .unknown
        }
    }

    var isIssue: Bool {
        self == .danger || self == .suggestion || self == .fixing
    }

    var sortOrder: Int {
        switch self {
        case .danger: return 0
        case .fixing: return 1
        case .suggestion: return 2
        case .scanning: return 3
        case .safe: return 4
        case .unknown: return 5
        }
    }

    var label: String {
        switch self {
        case .scanning: return "扫描中..."
        case .fixing: return "修复中..."
        case .safe: return "安全"
        case .suggestion: return "建议优化"
        case .danger: return "高风险"
        case .unknown: return "待检测"
        }
    }
}

enum SecurityScanLevel: String, Equatable, Sendable {
    case safe
    case suggestion
    case danger

    init(rawValueOrScore raw: String?, score: Int) {
        let normalized = raw?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
        switch normalized {
        case "safe":
            self = .safe
        case "suggestion", "warning":
            self = .suggestion
        case "danger", "risk":
            self = .danger
        default:
            if score >= 85 {
                self = .safe
            } else if score >= 60 {
                self = .suggestion
            } else {
                self = .danger
            }
        }
    }

    var label: String {
        switch self {
        case .safe: return "安全"
        case .suggestion: return "存在建议项"
        case .danger: return "存在安全风险"
        }
    }
}

enum SecurityScanCategory: String, CaseIterable, Equatable, Sendable {
    case wireless
    case accessControl = "access_control"
    case appSecurity = "app_security"
    case system

    var title: String {
        switch self {
        case .wireless: return "无线安全"
        case .accessControl: return "访问控制"
        case .appSecurity: return "应用安全"
        case .system: return "系统安全"
        }
    }
}

struct SecurityScanItemMetadata: Equatable, Sendable {
    let id: String
    let title: String
    let description: String
    let safeTitle: String?
    let fixButtonTitle: String
    let category: SecurityScanCategory
    let confirmable: Bool
    let jumpDestination: SidebarDestination?
}

enum SecurityScanCatalog {
    static let allItems: [SecurityScanItemMetadata] = [
        SecurityScanItemMetadata(
            id: "wifi_main",
            title: "主 Wi-Fi 安全加密",
            description: "当前主 Wi-Fi 未设置密码或加密方式较弱，建议前往无线设置开启 WPA2/WPA3 加密。",
            safeTitle: nil,
            fixButtonTitle: "前往设置",
            category: .wireless,
            confirmable: false,
            jumpDestination: .wireless
        ),
        SecurityScanItemMetadata(
            id: "dmz",
            title: "DMZ 主机暴露",
            description: "开启 DMZ 会将内网指定主机直接暴露到公网，存在较大入侵风险。",
            safeTitle: nil,
            fixButtonTitle: "关闭 DMZ",
            category: .accessControl,
            confirmable: true,
            jumpDestination: .firewall
        ),
        SecurityScanItemMetadata(
            id: "wan_ssh",
            title: "WAN 口 SSH 远程访问",
            description: "允许从广域网访问路由器 SSH 服务可能招致暴力破解攻击。",
            safeTitle: nil,
            fixButtonTitle: "禁用 WAN SSH",
            category: .accessControl,
            confirmable: true,
            jumpDestination: .managementControl
        ),
        SecurityScanItemMetadata(
            id: "wan_https",
            title: "WAN 口 HTTPS 远程管理",
            description: "已开放从广域网访问路由器后台 HTTPS 管理页面，建议在无需远程管理时关闭。",
            safeTitle: nil,
            fixButtonTitle: "禁用远程 HTTPS",
            category: .accessControl,
            confirmable: true,
            jumpDestination: .managementControl
        ),
        SecurityScanItemMetadata(
            id: "wan_ping",
            title: "WAN 口响应 Ping",
            description: "允许外部网络 Ping 路由器 WAN 口会增加设备在公网被扫描发现的概率。",
            safeTitle: nil,
            fixButtonTitle: "禁用 WAN Ping",
            category: .accessControl,
            confirmable: true,
            jumpDestination: .managementControl
        ),
        SecurityScanItemMetadata(
            id: "port_forward",
            title: "端口转发规则",
            description: "存在将公网端口映射到内网设备的端口转发规则，请确认均为必要且可信的服务。",
            safeTitle: nil,
            fixButtonTitle: "前往设置",
            category: .accessControl,
            confirmable: false,
            jumpDestination: .firewall
        ),
        SecurityScanItemMetadata(
            id: "acl_wan",
            title: "ACL 广域网入站规则",
            description: "检测到宽松或放行的 ACL 入站规则，建议检查访问控制策略。",
            safeTitle: nil,
            fixButtonTitle: "前往设置",
            category: .accessControl,
            confirmable: false,
            jumpDestination: .acl
        ),
        SecurityScanItemMetadata(
            id: "wan_open_ports",
            title: "路由器开放端口",
            description: "路由器当前向外部网络开放了自定义监听端口，建议关闭非必要开放端口。",
            safeTitle: nil,
            fixButtonTitle: "关闭开放端口",
            category: .accessControl,
            confirmable: false,
            jumpDestination: .managementControl
        ),
        SecurityScanItemMetadata(
            id: "upnp",
            title: "UPnP 自动端口映射",
            description: "开启 UPnP 允许局域网应用自动申请开放公网端口，建议按需关闭。",
            safeTitle: nil,
            fixButtonTitle: "关闭 UPnP",
            category: .accessControl,
            confirmable: true,
            jumpDestination: .upnp
        ),
        SecurityScanItemMetadata(
            id: "samba_wan",
            title: "Samba 公网共享访问",
            description: "检测到允许从广域网访问 Samba 文件共享，存在极高的数据泄露风险。",
            safeTitle: nil,
            fixButtonTitle: "禁用 Samba WAN 访问",
            category: .appSecurity,
            confirmable: true,
            jumpDestination: .networkStorage
        ),
        SecurityScanItemMetadata(
            id: "webdav_wan",
            title: "WebDAV 公网共享访问",
            description: "检测到允许从广域网访问 WebDAV 文件共享，建议仅限局域网使用。",
            safeTitle: nil,
            fixButtonTitle: "禁用 WebDAV WAN 访问",
            category: .appSecurity,
            confirmable: true,
            jumpDestination: .networkStorage
        ),
        SecurityScanItemMetadata(
            id: "dpi",
            title: "DPI 内容保护",
            description: "尚未开启 DPI 恶意网站与内容安全防护，建议开启以提升上网安全性。",
            safeTitle: nil,
            fixButtonTitle: "前往设置",
            category: .appSecurity,
            confirmable: false,
            jumpDestination: .contentProtection
        ),
        SecurityScanItemMetadata(
            id: "ddns",
            title: "动态 DNS (DDNS)",
            description: "开启 DDNS 会将设备域名绑定至公网 IP，如无需外网回连建议关闭。",
            safeTitle: nil,
            fixButtonTitle: "关闭 DDNS",
            category: .appSecurity,
            confirmable: true,
            jumpDestination: .dynamicDNS
        ),
        SecurityScanItemMetadata(
            id: "vpn_killswitch",
            title: "VPN 全局阻断开关 (Kill Switch)",
            description: "未开启 VPN 全局阻断开关时，VPN 意外断开可能导致真实流量泄漏。",
            safeTitle: nil,
            fixButtonTitle: "前往设置",
            category: .appSecurity,
            confirmable: false,
            jumpDestination: .vpnDashboard
        ),
        SecurityScanItemMetadata(
            id: "firmware_upgrade",
            title: "发现可用固件更新",
            description: "检测到新版本路由器固件，建议及时升级以获取最新安全补丁。",
            safeTitle: "固件已是最新版本",
            fixButtonTitle: "立即升级",
            category: .system,
            confirmable: false,
            jumpDestination: .upgrade
        ),
        SecurityScanItemMetadata(
            id: "latest_version",
            title: "固件版本检查",
            description: "建议定期检查并安装官方发布的最新固件版本。",
            safeTitle: nil,
            fixButtonTitle: "前往升级",
            category: .system,
            confirmable: false,
            jumpDestination: .upgrade
        ),
        SecurityScanItemMetadata(
            id: "admin_password",
            title: "管理员密码强度",
            description: "管理员密码过弱或为默认弱口令，建议立即修改为高强度密码。",
            safeTitle: nil,
            fixButtonTitle: "前往修改",
            category: .system,
            confirmable: false,
            jumpDestination: .adminPassword
        ),
        SecurityScanItemMetadata(
            id: "tailscale",
            title: "Tailscale 远程访问",
            description: "Tailscale 远程组网服务正在运行，请确认仅授权可信设备接入。",
            safeTitle: nil,
            fixButtonTitle: "关闭 Tailscale",
            category: .appSecurity,
            confirmable: true,
            jumpDestination: .tailscale
        ),
        SecurityScanItemMetadata(
            id: "zerotier",
            title: "ZeroTier 远程访问",
            description: "ZeroTier 虚拟局域网服务正在运行，请确认网络成员访问权限。",
            safeTitle: nil,
            fixButtonTitle: "关闭 ZeroTier",
            category: .appSecurity,
            confirmable: true,
            jumpDestination: .zeroTier
        )
    ]

    static let byID: [String: SecurityScanItemMetadata] = {
        Dictionary(uniqueKeysWithValues: allItems.map { ($0.id, $0) })
    }()

    static func metadata(for id: String) -> SecurityScanItemMetadata? {
        byID[id]
    }
}

struct SecurityScanItem: Codable, Identifiable, Equatable, Sendable {
    let id: String
    var status: String
    let param: [String: FlexibleJSONValue]?
    let isJump: FlexibleBool?
    let nowVersion: String?
    let newVersion: String?
    let name: String?
    let title: String?

    enum CodingKeys: String, CodingKey {
        case id
        case status
        case param
        case isJump = "is_jump"
        case nowVersion = "now_version"
        case newVersion = "new_version"
        case name
        case title
    }

    init(
        id: String,
        status: String,
        param: [String: FlexibleJSONValue]? = nil,
        isJump: FlexibleBool? = nil,
        nowVersion: String? = nil,
        newVersion: String? = nil,
        name: String? = nil,
        title: String? = nil
    ) {
        self.id = id
        self.status = status
        self.param = param
        self.isJump = isJump
        self.nowVersion = nowVersion
        self.newVersion = newVersion
        self.name = name
        self.title = title
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? ""
        if let strStatus = try? c.decodeIfPresent(String.self, forKey: .status) {
            status = strStatus
        } else if let intStatus = c.decodeTolerantIntIfPresent(forKey: .status) {
            status = String(intStatus)
        } else {
            status = "0"
        }
        param = try? c.decodeIfPresent([String: FlexibleJSONValue].self, forKey: .param)
        isJump = try? c.decodeIfPresent(FlexibleBool.self, forKey: .isJump)
        nowVersion = try? c.decodeIfPresent(String.self, forKey: .nowVersion)
        newVersion = try? c.decodeIfPresent(String.self, forKey: .newVersion)
        name = try? c.decodeIfPresent(String.self, forKey: .name)
        title = try? c.decodeIfPresent(String.self, forKey: .title)
    }

    var resolvedStatus: SecurityScanItemStatus {
        SecurityScanItemStatus(rawFlexibleString: status)
    }

    var metadata: SecurityScanItemMetadata? {
        SecurityScanCatalog.metadata(for: id)
    }

    var isJumpAction: Bool {
        if let isJump {
            return isJump.value
        }
        guard let meta = metadata else { return false }
        return (!meta.confirmable && meta.fixButtonTitle == "前往设置")
            || id == "wifi_main"
            || id == "port_forward"
            || id == "acl_wan"
            || id == "dpi"
            || id == "vpn_killswitch"
            || id == "firmware_upgrade"
            || id == "latest_version"
            || id == "admin_password"
    }

    var actionButtonTitle: String {
        if resolvedStatus == .fixing {
            return "修复中..."
        }
        if isJumpAction {
            if isJump?.value == true {
                return "前往设置"
            }
            return metadata?.fixButtonTitle ?? "前往设置"
        }
        return metadata?.fixButtonTitle ?? "修复"
    }

    var displayTitle: String {
        if let meta = metadata {
            if resolvedStatus == .safe, let safeTitle = meta.safeTitle {
                return safeTitle
            }
            return meta.title
        }
        return name ?? title ?? id
    }

    var displayDescription: String {
        var base = metadata?.description ?? ""
        if let nowVersion, !nowVersion.isEmpty, let newVersion, !newVersion.isEmpty {
            base += "（当前版本：\(nowVersion)，最新版本：\(newVersion)）"
        }
        return base
    }
}

struct SecurityScanStatusPayload: Decodable, Equatable, Sendable {
    let score: Int
    let level: String
    let highRiskCount: Int
    let mediumRiskCount: Int
    let safeCount: Int
    let scanning: Bool
    let lastScanTime: String?
    let lastResult: String?
    let items: [SecurityScanItem]

    enum CodingKeys: String, CodingKey, CaseIterable {
        case score
        case level
        case highRiskCount = "high_risk_count"
        case mediumRiskCount = "medium_risk_count"
        case safeCount = "safe_count"
        case scanning
        case lastScanTime = "last_scan_time"
        case lastResult = "last_result"
        case items
    }

    init(
        score: Int = 100,
        level: String = "",
        highRiskCount: Int = 0,
        mediumRiskCount: Int = 0,
        safeCount: Int = 0,
        scanning: Bool = false,
        lastScanTime: String? = nil,
        lastResult: String? = nil,
        items: [SecurityScanItem] = []
    ) {
        let clampedScore = min(100, max(0, score))
        self.score = clampedScore
        self.level = level.isEmpty ? SecurityScanLevel(rawValueOrScore: nil, score: clampedScore).rawValue : level
        self.highRiskCount = highRiskCount
        self.mediumRiskCount = mediumRiskCount
        self.safeCount = safeCount
        self.scanning = scanning
        self.lastScanTime = lastScanTime
        self.lastResult = lastResult
        self.items = items
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let hasExpectedKey = CodingKeys.allCases.contains { c.contains($0) }
        guard hasExpectedKey else {
            throw DecodingError.dataCorrupted(
                DecodingError.Context(
                    codingPath: decoder.codingPath,
                    debugDescription: "Missing expected security-scan.status payload keys"
                )
            )
        }
        let rawScore = c.decodeTolerantIntIfPresent(forKey: .score) ?? 100
        let clampedScore = min(100, max(0, rawScore))
        score = clampedScore
        let rawLevel = (try? c.decodeIfPresent(String.self, forKey: .level)) ?? ""
        level = rawLevel.isEmpty ? SecurityScanLevel(rawValueOrScore: nil, score: clampedScore).rawValue : rawLevel
        highRiskCount = c.decodeTolerantIntIfPresent(forKey: .highRiskCount) ?? 0
        mediumRiskCount = c.decodeTolerantIntIfPresent(forKey: .mediumRiskCount) ?? 0
        safeCount = c.decodeTolerantIntIfPresent(forKey: .safeCount) ?? 0
        scanning = c.decodeTolerantBoolIfPresent(forKey: .scanning) ?? false
        lastScanTime = Self.decodeFlexibleTimeString(in: c, forKey: .lastScanTime)
        lastResult = Self.decodeFlexibleTimeString(in: c, forKey: .lastResult)
        items = (try? c.decodeIfPresent([SecurityScanItem].self, forKey: .items)) ?? []
    }

    var resolvedLevel: SecurityScanLevel {
        SecurityScanLevel(rawValueOrScore: level, score: score)
    }

    var isEffectivelyScanning: Bool {
        if scanning { return true }
        let hasFixing = items.contains { $0.resolvedStatus == .fixing }
        return !hasFixing && items.contains { $0.resolvedStatus == .scanning }
    }

    var activeFixingItemID: String? {
        items.first(where: { $0.resolvedStatus == .fixing })?.id
    }

    var isExcellent: Bool {
        !isEffectivelyScanning && score == 100 && (highRiskCount + mediumRiskCount) == 0 && !items.isEmpty
    }

    var formattedLastScanTime: String? {
        let candidate = (lastScanTime?.isEmpty == false ? lastScanTime : lastResult)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let candidate, !candidate.isEmpty else { return nil }
        if let epoch = TimeInterval(candidate), epoch > 1_000_000_000, epoch < 100_000_000_000 {
            let date = Date(timeIntervalSince1970: epoch)
            return Self.scanTimeFormatter.string(from: date)
        }
        return candidate
    }

    /// Decodes either a direct `SecurityScanStatusPayload` JSON or a WebSocket envelope `{"name":"security-scan.status","data":{...}}`.
    static func decodeFromWebSocketData(_ data: Data) throws -> SecurityScanStatusPayload {
        if let dict = (try? JSONSerialization.jsonObject(with: data, options: [])) as? [String: Any],
           let nameValue = dict["name"] {
            guard let topicName = nameValue as? String,
                  topicName == "security-scan.status" else {
                throw DecodingError.dataCorrupted(
                    DecodingError.Context(
                        codingPath: [],
                        debugDescription: "Unexpected WebSocket topic name for security-scan.status"
                    )
                )
            }
            guard let inner = dict["data"],
                  inner is [String: Any],
                  let innerData = try? JSONSerialization.data(withJSONObject: inner, options: []) else {
                throw DecodingError.dataCorrupted(
                    DecodingError.Context(
                        codingPath: [],
                        debugDescription: "Missing or non-object data field in security-scan.status envelope"
                    )
                )
            }
            return try JSONDecoder().decode(SecurityScanStatusPayload.self, from: innerData)
        }
        return try JSONDecoder().decode(SecurityScanStatusPayload.self, from: data)
    }

    private static let scanTimeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .medium
        return formatter
    }()

    private static func decodeFlexibleTimeString(
        in container: KeyedDecodingContainer<CodingKeys>,
        forKey key: CodingKeys
    ) -> String? {
        if let str = try? container.decodeIfPresent(String.self, forKey: key) {
            return str
        }
        if let int64Val = try? container.decodeIfPresent(Int64.self, forKey: key) {
            return String(int64Val)
        }
        if let doubleVal = try? container.decodeIfPresent(Double.self, forKey: key), doubleVal.isFinite {
            return String(Int64(doubleVal))
        }
        return nil
    }
}

struct SecurityScanFixItemParams: Encodable, Equatable, Sendable {
    let id: String
    let param: [String: FlexibleJSONValue]

    init(id: String, param: [String: FlexibleJSONValue] = [:]) {
        self.id = id
        self.param = param
    }
}

// MARK: - F4.5 Reset & Reboot (`system.reboot` / `system.reset_firmware`)

struct SystemRebootParams: Encodable, Equatable, Sendable {
    let delay: Int

    init(delay: Int = 1) {
        self.delay = delay
    }
}
