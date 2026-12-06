import Foundation
import Observation

@MainActor
@Observable
final class SystemAdminViewModel {
    struct TimingConfiguration: Sendable {
        var onlineUpgradePollInterval: Duration
        var pingRetryInterval: Duration
        var maxPingAttempts: Int
        var rebootInitialDelay: Duration

        init(
            onlineUpgradePollInterval: Duration,
            pingRetryInterval: Duration,
            maxPingAttempts: Int,
            rebootInitialDelay: Duration = .zero
        ) {
            self.onlineUpgradePollInterval = onlineUpgradePollInterval
            self.pingRetryInterval = pingRetryInterval
            self.maxPingAttempts = maxPingAttempts
            self.rebootInitialDelay = rebootInitialDelay
        }

        static let production = TimingConfiguration(
            onlineUpgradePollInterval: .milliseconds(1500),
            pingRetryInterval: .seconds(2),
            maxPingAttempts: 90,
            rebootInitialDelay: .seconds(8)
        )
    }

    typealias WebSocketTopicSubscriber = @Sendable (String) async throws -> AsyncThrowingStream<Data, Error>

    let rpcClient: RPCClient
    let toastManager: ToastManager
    private let timing: TimingConfiguration
    private let webSocketSubscriber: WebSocketTopicSubscriber

    // MARK: - F4.1 Overview Controls State

    var fanStatus: FanStatusResponse?
    var fanConfig: FanConfigResponse?
    var fanTemperatureDraft: Int = 75
    var ledConfig: LEDConfigResponse?
    var ledTimerConfig: LEDPowerTimerConfig?
    var rebootTimerConfig: RebootTimerConfig?
    var ledEnableDraft: Bool = true
    var usbOptions: [USBInfoOption] = []
    var usbConfig: USBConfigResponse?
    var usbProtocolDraft: String = ""

    var isLoadingOverviewControls: Bool = false
    var hasLoadedOverviewControls: Bool = false
    var overviewControlsErrorMessage: String?
    var isSavingFan: Bool = false
    var isSavingLED: Bool = false
    var isSavingUSB: Bool = false

    // MARK: - F4.2 Firmware Upgrade & DPI Library State

    var upgradeConfig: UpgradeConfigResponse?
    var upgradeAutoCheckDraft: Bool = true
    var onlineCheckResult: OnlineFirmwareCheckResponse?
    var hasCheckedOnline: Bool = false
    var onlineUpgradeStatus: OnlineUpgradeStatusResponse?
    var isOnlineUpgrading: Bool = false
    var onlineUpgradeNeedsReboot: Bool = false
    var onlineUpgradeKeepConfig: Bool = true
    var onlineUpgradeKeepPackage: Bool = true

    var localSelectedFilename: String?
    var localCheckResult: LocalFirmwareCheckResponse?
    var isUploadingLocalFirmware: Bool = false
    var isCheckingLocalFirmware: Bool = false
    var localUpgradeKeepConfig: Bool = true
    var localUpgradeKeepPackage: Bool = true
    var isStartingLocalUpgrade: Bool = false
    var isWaitingForRebootRecovery: Bool = false
    var rebootRecoverySucceeded: Bool = false
    var rebootRecoveryTimeoutMessage: String?

    var dpiConfig: DPIConfigResponse?
    var dpiCheckResult: DPILibCheckResponse?
    var isCheckingDPI: Bool = false
    var isUpgradingDPI: Bool = false

    var isLoadingUpgrade: Bool = false
    var hasLoadedUpgrade: Bool = false
    var upgradeErrorMessage: String?
    var isSavingUpgradeConfig: Bool = false
    var isCheckingOnlineFirmware: Bool = false

    // MARK: - F4.3 Admin Password, Timezone, Scheduled Tasks State

    var isSavingPassword: Bool = false
    var passwordErrorMessage: String?

    var timezoneConfig: TimezoneConfigResponse?
    var timezoneList: [TimezoneListItem] = []
    var selectedZonenameDraft: String = ""
    var selectedTimezoneDraft: String = ""
    var isLoadingTimezone: Bool = false
    var hasLoadedTimezone: Bool = false
    var timezoneErrorMessage: String?
    var isSavingTimezone: Bool = false

    var ledTimerConfigDraft: LEDPowerTimerConfig = LEDPowerTimerConfig()
    var rebootTimerConfigDraft: RebootTimerConfig = RebootTimerConfig()
    var wifiBandTimerDrafts: [WiFiBandTimerDraft] = []
    var wifiFunc2G: String?
    var wifiFunc5G: String?
    var wifiFuncMLD: String?
    var isLoadingTimedTasks: Bool = false
    var hasLoadedTimedTasks: Bool = false
    var timedTasksErrorMessage: String?
    var isSavingLEDTimer: Bool = false
    var isSavingRebootTimer: Bool = false
    var isSavingWiFiTimer: Bool = false

    // MARK: - F4.4 Physical Toggle Switch State

    var switchFuncs: [SwitchButtonFuncItem] = []
    var switchConfig: SwitchButtonConfigResponse = SwitchButtonConfigResponse()
    var selectedSwitchFuncDraft: String = "none"
    var selectedSwitchSubFuncDraft: String?
    var vpnTunnels: [VPNTunnelSummary] = []
    var savedRepeaterAPs: [RepeaterSavedAP] = []
    var pendingSyncConfirmation: SwitchButtonPendingSyncConfirmation?
    var currentRouterMode: Int?
    var isLoadingSwitchButton: Bool = false
    var hasLoadedSwitchButton: Bool = false
    var switchButtonErrorMessage: String?
    var isSavingSwitchButton: Bool = false

    // MARK: - F4.5 System Logs (`logread.*`) State

    var selectedLogTab: SystemLogTab = .system
    var logModules: [String] = []
    var logLevelFilter: SystemLogLevel = .all
    var logSelectedModules: [String] = ["all"]
    var logKeywordFilter: String = ""
    var systemLogContent: BoundedLogContent = .empty
    var kernelLogContent: BoundedLogContent = .empty
    var crashLogContent: BoundedLogContent = .empty
    var cloudLogContent: BoundedLogContent = .empty
    var nginxLogContent: BoundedLogContent = .empty
    var isLoadingLogs: Bool = false
    var hasLoadedLogs: Bool = false
    var logsErrorMessage: String?
    var isExportingLogs: Bool = false
    var isClearingCrashLog: Bool = false

    // MARK: - F4.5 Security Scan (`security-scan.*` & `/ws?sid=`) State

    var securityScanStatus: SecurityScanStatusPayload?
    var isRequestingSecurityScan: Bool = false
    var pendingFixingItemID: String?
    var isWebSocketSubscribed: Bool = false
    var securityScanErrorMessage: String?

    // MARK: - F4.5 Reset & Reboot State

    var isRebootingRouter: Bool = false
    var isResettingFirmware: Bool = false
    var resetRebootActionLabel: String?

    // MARK: - Concurrency Guards & Polling Boxes

    @ObservationIgnored private var overviewControlsGeneration: Int = 0
    @ObservationIgnored private var upgradeGeneration: Int = 0
    @ObservationIgnored private var passwordGeneration: Int = 0
    @ObservationIgnored private var timezoneGeneration: Int = 0
    @ObservationIgnored private var timedTaskGeneration: Int = 0
    @ObservationIgnored private var switchButtonGeneration: Int = 0
    @ObservationIgnored private var logsGeneration: Int = 0

    @ObservationIgnored private let onlineUpgradePollBox = PollingTaskBox()
    @ObservationIgnored private let pingPollBox = PollingTaskBox()
    @ObservationIgnored private let securityScanTaskBox = PollingTaskBox()

    init(
        rpcClient: RPCClient,
        toastManager: ToastManager,
        timing: TimingConfiguration = .production,
        webSocketSubscriber: WebSocketTopicSubscriber? = nil
    ) {
        self.rpcClient = rpcClient
        self.toastManager = toastManager
        self.timing = timing
        self.webSocketSubscriber = webSocketSubscriber ?? { topic in
            try await rpcClient.subscribeWebSocketTopic(topic)
        }
    }

    func onDisappear() {
        stopUpgradePolling()
        stopPingPolling()
        stopSecurityScanSubscription()
    }

    func stopUpgradePolling() {
        onlineUpgradePollBox.cancel()
        isOnlineUpgrading = false
    }

    func stopPingPolling() {
        pingPollBox.cancel()
        isWaitingForRebootRecovery = false
        rebootRecoverySucceeded = false
        rebootRecoveryTimeoutMessage = nil
        resetRebootActionLabel = nil
    }

    func stopSecurityScanSubscription() {
        securityScanTaskBox.cancel()
        isWebSocketSubscribed = false
    }

    // MARK: - F4.1 Overview Controls

    func loadOverviewControls(
        systemInfo: SystemInfoResponse?,
        hasUSBPowerPlugin: Bool = false
    ) async {
        overviewControlsGeneration &+= 1
        let generation = overviewControlsGeneration

        let supportsFan = systemInfo?.supportsFan ?? false
        let supportsLED = systemInfo?.supportsLED ?? false
        let supportsUSB = (systemInfo?.supportsUSB3 ?? false) && !hasUSBPowerPlugin

        guard supportsFan || supportsLED || supportsUSB else {
            fanStatus = nil
            fanConfig = nil
            ledConfig = nil
            ledTimerConfig = nil
            usbOptions = []
            usbConfig = nil
            usbProtocolDraft = ""
            hasLoadedOverviewControls = true
            isLoadingOverviewControls = false
            overviewControlsErrorMessage = nil
            return
        }

        if !hasLoadedOverviewControls {
            isLoadingOverviewControls = true
        }
        overviewControlsErrorMessage = nil

        defer {
            if generation == overviewControlsGeneration {
                isLoadingOverviewControls = false
            }
        }

        async let fanStatusTask: FanStatusResponse? = supportsFan
            ? (try? await rpcClient.call(module: "fan", method: "get_status"))
            : nil
        async let fanConfigTask: FanConfigResponse? = supportsFan
            ? (try? await rpcClient.call(module: "fan", method: "get_config"))
            : nil
        async let ledConfigTask: LEDConfigResponse? = supportsLED
            ? (try? await rpcClient.call(module: "led", method: "get_config"))
            : nil
        async let ledTimerTask: LEDPowerTimerConfig? = supportsLED
            ? (try? await rpcClient.call(module: "timer", method: "get_led"))
            : nil
        async let usbInfoTask: [USBInfoOption]? = supportsUSB
            ? (try? await rpcClient.call(module: "system", method: "get_usb_info"))
            : nil
        async let usbConfigTask: USBConfigResponse? = supportsUSB
            ? (try? await rpcClient.call(module: "system", method: "get_usb_config"))
            : nil

        let (fStatus, fConfig, lConfig, lTimer, uInfo, uConfig) = await (
            fanStatusTask,
            fanConfigTask,
            ledConfigTask,
            ledTimerTask,
            usbInfoTask,
            usbConfigTask
        )

        guard generation == overviewControlsGeneration, !Task.isCancelled else { return }

        if supportsFan {
            fanStatus = fStatus
            if let fConfig {
                fanConfig = fConfig
                fanTemperatureDraft = fConfig.temperature
            }
        } else {
            fanStatus = nil
            fanConfig = nil
        }

        if supportsLED {
            if let lConfig {
                ledConfig = lConfig
                ledEnableDraft = lConfig.ledEnable
            }
            ledTimerConfig = lTimer
        } else {
            ledConfig = nil
            ledTimerConfig = nil
        }

        if supportsUSB {
            usbOptions = uInfo ?? []
            if let uConfig {
                usbConfig = uConfig
                usbProtocolDraft = uConfig.protocolType
            } else if let first = usbOptions.first {
                usbProtocolDraft = first.value
            }
        } else {
            usbOptions = []
            usbConfig = nil
        }

        hasLoadedOverviewControls = true
    }

    func refreshFanStatusIfSupported(systemInfo: SystemInfoResponse?) async {
        guard systemInfo?.supportsFan == true else { return }
        if let updated: FanStatusResponse = try? await rpcClient.call(module: "fan", method: "get_status") {
            if fanStatus != updated {
                fanStatus = updated
            }
        }
    }

    @discardableResult
    func saveFanConfig(temperature: Int, minimumTemperature: Int = 70) async -> Bool {
        guard !isSavingFan else { return false }
        guard SystemAdminValidation.validateFanTemperature(
            temperature,
            minimum: minimumTemperature,
            maximum: 90
        ) else {
            toastManager.showError("风扇目标温度需设置在 \(minimumTemperature)°C 至 90°C 之间。")
            return false
        }

        isSavingFan = true
        defer { isSavingFan = false }

        do {
            try await rpcClient.callVoid(
                module: "fan",
                method: "set_config",
                params: FanSetConfigParams(temperature: temperature)
            )
            fanTemperatureDraft = temperature
            if let updatedConfig: FanConfigResponse = try? await rpcClient.call(module: "fan", method: "get_config") {
                fanConfig = updatedConfig
                fanTemperatureDraft = updatedConfig.temperature
            } else {
                fanConfig = FanConfigResponse(temperature: temperature, warnTemperature: fanConfig?.warnTemperature)
            }
            if let updatedStatus: FanStatusResponse = try? await rpcClient.call(module: "fan", method: "get_status") {
                fanStatus = updatedStatus
            }
            toastManager.showSuccess("风扇温控阈值已更新为 \(temperature)°C")
            return true
        } catch {
            if !Self.isCancellationError(error) {
                toastManager.showError("保存风扇设置失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func setLEDEnabled(_ enabled: Bool) async -> Bool {
        guard !isSavingLED else { return false }
        isSavingLED = true
        let previous = ledConfig?.ledEnable ?? ledEnableDraft
        ledEnableDraft = enabled
        defer { isSavingLED = false }

        do {
            try await rpcClient.callVoid(
                module: "led",
                method: "set_config",
                params: LEDSetConfigParams(ledEnable: enabled)
            )
            ledConfig = LEDConfigResponse(ledEnable: enabled)
            ledEnableDraft = enabled
            toastManager.showSuccess(enabled ? "已开启路由器 LED 指示灯" : "已关闭路由器 LED 指示灯")
            return true
        } catch {
            ledEnableDraft = previous
            if !Self.isCancellationError(error) {
                toastManager.showError("切换 LED 状态失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func saveUSBProtocol(_ protocolType: String) async -> Bool {
        guard !isSavingUSB else { return false }
        let trimmed = protocolType.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            toastManager.showError("请选择有效的 USB 接口模式。")
            return false
        }

        isSavingUSB = true
        defer { isSavingUSB = false }

        do {
            try await rpcClient.callVoid(
                module: "system",
                method: "set_usb_config",
                params: USBSetConfigParams(protocolType: trimmed)
            )
            if let updated: USBConfigResponse = try? await rpcClient.call(module: "system", method: "get_usb_config") {
                usbConfig = updated
                usbProtocolDraft = updated.protocolType
            } else {
                usbConfig = USBConfigResponse(protocolType: trimmed)
                usbProtocolDraft = trimmed
            }
            toastManager.showSuccess("USB 接口模式已切换为 \(trimmed.uppercased())")
            return true
        } catch {
            if !Self.isCancellationError(error) {
                toastManager.showError("切换 USB 模式失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    // MARK: - F4.2 Firmware Upgrade & DPI Library Upgrade

    func loadUpgradeState() async {
        upgradeGeneration &+= 1
        let generation = upgradeGeneration

        if !hasLoadedUpgrade {
            isLoadingUpgrade = true
        }
        upgradeErrorMessage = nil
        if !isWaitingForRebootRecovery {
            rebootRecoverySucceeded = false
            rebootRecoveryTimeoutMessage = nil
        }

        defer {
            if generation == upgradeGeneration {
                isLoadingUpgrade = false
            }
        }

        do {
            async let cfgTask: UpgradeConfigResponse = rpcClient.call(module: "upgrade", method: "get_config")
            async let dpiTask: DPIConfigResponse? = try? await rpcClient.call(module: "dpi", method: "get_dpi_config")

            let cfg = try await cfgTask
            let dpi = await dpiTask
            guard generation == upgradeGeneration, !Task.isCancelled else { return }

            upgradeConfig = cfg
            upgradeAutoCheckDraft = cfg.upgradeEnable
            if let dpi {
                dpiConfig = dpi
            }
            hasLoadedUpgrade = true
        } catch {
            guard generation == upgradeGeneration else { return }
            if !Self.isCancellationError(error) {
                if !hasLoadedUpgrade {
                    upgradeErrorMessage = error.localizedDescription
                }
                toastManager.showError("加载固件升级配置失败：\(error.localizedDescription)")
            }
        }
    }

    @discardableResult
    func saveUpgradeAutoCheck(_ enabled: Bool) async -> Bool {
        guard !isSavingUpgradeConfig else { return false }
        isSavingUpgradeConfig = true
        let previous = upgradeAutoCheckDraft
        upgradeAutoCheckDraft = enabled
        defer { isSavingUpgradeConfig = false }

        do {
            try await rpcClient.callVoid(
                module: "upgrade",
                method: "set_config",
                params: UpgradeSetConfigParams(upgradeEnable: enabled)
            )
            upgradeConfig = UpgradeConfigResponse(upgradeEnable: enabled, prompt: upgradeConfig?.prompt)
            toastManager.showSuccess(enabled ? "已开启自动检测固件更新" : "已关闭自动检测固件更新")
            return true
        } catch {
            upgradeAutoCheckDraft = previous
            if !Self.isCancellationError(error) {
                toastManager.showError("保存自动更新设置失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func checkFirmwareOnline() async -> Bool {
        guard !isCheckingOnlineFirmware else { return false }
        isCheckingOnlineFirmware = true
        defer { isCheckingOnlineFirmware = false }

        do {
            let result: OnlineFirmwareCheckResponse = try await rpcClient.call(
                module: "upgrade",
                method: "check_firmware_online",
                timeoutInterval: 30
            )
            onlineCheckResult = result
            hasCheckedOnline = true
            if result.hasNewVersion, let version = result.versionNew {
                toastManager.showInfo("发现新版本固件：\(version)")
            } else {
                toastManager.showSuccess("当前固件已是最新版本")
            }
            return true
        } catch {
            if !Self.isCancellationError(error) {
                toastManager.showError("检查在线固件失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func startOnlineUpgrade(keepConfig: Bool, keepPackage: Bool) async -> Bool {
        guard !isOnlineUpgrading else { return false }
        isOnlineUpgrading = true
        onlineUpgradeNeedsReboot = false

        do {
            let startResp: OnlineUpgradeStartResponse = try await rpcClient.call(
                module: "upgrade",
                method: "upgrade_online",
                params: OnlineUpgradeParams(keepConfig: keepConfig, keepPackage: keepPackage),
                timeoutInterval: 30
            )
            if startResp.needRebootFlag == true {
                onlineUpgradeNeedsReboot = true
                isOnlineUpgrading = false
                toastManager.showInfo("设备当前可用内存不足，请先重启路由器后再执行在线升级。")
                return false
            }

            onlineUpgradeStatus = OnlineUpgradeStatusResponse(status: 1, percent: 0)
            startOnlineUpgradePolling()
            return true
        } catch {
            isOnlineUpgrading = false
            if !Self.isCancellationError(error) {
                toastManager.showError("启动在线升级失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    private func startOnlineUpgradePolling() {
        let token = onlineUpgradePollBox.nextGeneration()
        let interval = timing.onlineUpgradePollInterval
        let task = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                guard !Task.isCancelled,
                      let self,
                      self.onlineUpgradePollBox.isCurrent(token),
                      self.isOnlineUpgrading else { break }

                do {
                    let status: OnlineUpgradeStatusResponse = try await self.rpcClient.call(
                        module: "upgrade",
                        method: "get_online_upgrade_status",
                        timeoutInterval: 180
                    )
                    guard self.onlineUpgradePollBox.isCurrent(token) else { break }
                    if self.onlineUpgradeStatus != status {
                        self.onlineUpgradeStatus = status
                    }

                    if status.isReadyToInstall {
                        self.isOnlineUpgrading = false
                        self.onlineUpgradePollBox.cancel()
                        self.toastManager.showSuccess("在线固件下载校验完成，设备即将开始安装与重启。")
                        break
                    } else if status.isTerminalEndedOrFailed {
                        self.isOnlineUpgrading = false
                        self.onlineUpgradePollBox.cancel()
                        self.toastManager.showError(status.statusDescription)
                        break
                    }
                } catch {
                    if !Self.isCancellationError(error) {
                        self.isOnlineUpgrading = false
                        self.onlineUpgradePollBox.cancel()
                        self.toastManager.showError("查询在线升级进度失败：\(error.localizedDescription)")
                    }
                    break
                }
            }
        }
        onlineUpgradePollBox.setTask(task)
    }

    @discardableResult
    func cancelOnlineUpgrade() async -> Bool {
        onlineUpgradePollBox.cancel()
        do {
            try await rpcClient.callVoid(module: "upgrade", method: "upgrade_online_cancel")
            isOnlineUpgrading = false
            onlineUpgradeStatus = nil
            toastManager.showInfo("已取消在线升级。")
            return true
        } catch {
            isOnlineUpgrading = false
            if !Self.isCancellationError(error) {
                toastManager.showError("取消在线升级失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func uploadAndCheckLocalFirmware(fileURL: URL) async -> Bool {
        let accessing = fileURL.startAccessingSecurityScopedResource()
        defer {
            if accessing {
                fileURL.stopAccessingSecurityScopedResource()
            }
        }

        let fileData: Data
        do {
            fileData = try await Task.detached(priority: .userInitiated) {
                try Data(contentsOf: fileURL)
            }.value
        } catch {
            toastManager.showError("读取本地固件文件失败：\(error.localizedDescription)")
            return false
        }

        let filename = fileURL.lastPathComponent.isEmpty ? "firmware.img" : fileURL.lastPathComponent
        return await uploadAndCheckLocalFirmwareData(filename: filename, data: fileData)
    }

    @discardableResult
    func uploadAndCheckLocalFirmwareData(filename: String, data: Data) async -> Bool {
        guard !isUploadingLocalFirmware && !isCheckingLocalFirmware else { return false }
        guard !data.isEmpty else {
            toastManager.showError("固件文件为空，请重新选择。")
            return false
        }

        localSelectedFilename = filename
        localCheckResult = nil
        isUploadingLocalFirmware = true

        do {
            try await rpcClient.uploadData(
                toRemotePath: "/tmp/firmware.img",
                filename: filename,
                data: data,
                timeoutInterval: 180
            )
        } catch {
            isUploadingLocalFirmware = false
            if !Self.isCancellationError(error) {
                toastManager.showError(Self.mapFirmwareUploadError(error))
            }
            return false
        }

        isUploadingLocalFirmware = false
        isCheckingLocalFirmware = true
        defer { isCheckingLocalFirmware = false }

        do {
            let result: LocalFirmwareCheckResponse = try await rpcClient.call(
                module: "upgrade",
                method: "check_firmware_local",
                timeoutInterval: 180
            )
            localCheckResult = result
            localUpgradeKeepConfig = result.checkStatus.defaultKeepConfig
            localUpgradeKeepPackage = result.checkStatus.defaultKeepConfig

            if result.checkStatus == .pass {
                toastManager.showSuccess("固件校验通过：\(result.version ?? filename)")
            } else if result.checkStatus.isWarning {
                toastManager.showInfo(result.checkStatus.message)
            } else {
                toastManager.showError(result.checkStatus.message)
            }
            return true
        } catch {
            if !Self.isCancellationError(error) {
                toastManager.showError("固件校验失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func startLocalUpgrade(keepConfig: Bool, keepPackage: Bool) async -> Bool {
        guard !isStartingLocalUpgrade else { return false }
        guard let checkResult = localCheckResult, checkResult.checkStatus.allowsInstall else {
            toastManager.showError("当前固件未通过校验，禁止安装。")
            return false
        }

        isStartingLocalUpgrade = true
        rebootRecoverySucceeded = false
        rebootRecoveryTimeoutMessage = nil
        defer { isStartingLocalUpgrade = false }

        do {
            try await rpcClient.callVoid(
                module: "upgrade",
                method: "upgrade_local",
                params: LocalUpgradeParams(keepConfig: keepConfig, keepPackage: keepPackage),
                timeoutInterval: 30
            )
            toastManager.showSuccess("已开始刷入本地固件，路由器即将重启...")
            startRebootRecoveryPolling()
            return true
        } catch {
            if !Self.isCancellationError(error) {
                toastManager.showError("启动本地升级失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    private func startRebootRecoveryPolling(appViewModel: RouterAppViewModel? = nil) {
        let token = pingPollBox.nextGeneration()
        isWaitingForRebootRecovery = true
        rebootRecoverySucceeded = false
        rebootRecoveryTimeoutMessage = nil
        let initialDelay = timing.rebootInitialDelay
        let interval = timing.pingRetryInterval
        let maxAttempts = max(1, timing.maxPingAttempts)

        let task = Task { [weak self, weak appViewModel] in
            if initialDelay > .zero {
                try? await Task.sleep(for: initialDelay)
            }
            for _ in 0..<maxAttempts {
                try? await Task.sleep(for: interval)
                guard !Task.isCancelled,
                      let self,
                      self.pingPollBox.isCurrent(token) else { return }

                let reachable = await self.rpcClient.pingRouter(timeoutInterval: 5)
                guard self.pingPollBox.isCurrent(token), !Task.isCancelled else { return }
                if reachable {
                    self.isWaitingForRebootRecovery = false
                    self.rebootRecoverySucceeded = true
                    self.rebootRecoveryTimeoutMessage = nil
                    self.toastManager.showSuccess("路由器已恢复响应，请重新登录查看最新状态。")
                    return
                }
            }
            if let self, self.pingPollBox.isCurrent(token) {
                self.isWaitingForRebootRecovery = false
                self.rebootRecoveryTimeoutMessage = "等待路由器恢复响应超时（已持续探测 \(maxAttempts) 次），请检查设备电源或网络后手动重新连接。"
                self.toastManager.showInfo("等待路由器恢复响应超时，请确认设备已上线后手动重新连接。")
            }
            _ = appViewModel
        }
        pingPollBox.setTask(task)
    }

    @discardableResult
    func checkDPILibUpgrade() async -> Bool {
        guard !isCheckingDPI else { return false }
        isCheckingDPI = true
        defer { isCheckingDPI = false }

        do {
            let checkResp: DPILibCheckResponse = try await rpcClient.call(
                module: "dpi",
                method: "check_lib_upgrade",
                timeoutInterval: 30
            )
            dpiCheckResult = checkResp
            if checkResp.upgradeAvailable {
                toastManager.showInfo("发现新版本 DPI 特征库：\(checkResp.libNewVersion)")
            } else {
                toastManager.showSuccess("DPI 特征库已是最新版本")
            }
            return true
        } catch {
            if !Self.isCancellationError(error) {
                toastManager.showError("检查 DPI 特征库更新失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func upgradeDPILib() async -> Bool {
        guard !isUpgradingDPI else { return false }
        isUpgradingDPI = true
        defer { isUpgradingDPI = false }

        do {
            let resp: DPILibUpgradeResponse = try await rpcClient.call(
                module: "dpi",
                method: "set_lib_upgrade",
                timeoutInterval: 35
            )
            if resp.isSuccess {
                async let cfgTask: DPIConfigResponse? = try? await rpcClient.call(module: "dpi", method: "get_dpi_config")
                async let checkTask: DPILibCheckResponse? = try? await rpcClient.call(module: "dpi", method: "check_lib_upgrade")
                let (cfg, check) = await (cfgTask, checkTask)
                if let cfg { dpiConfig = cfg }
                if let check { dpiCheckResult = check }
                toastManager.showSuccess("DPI 特征库更新成功")
                return true
            } else if resp.isAlreadyLatest {
                toastManager.showInfo("DPI 特征库已是最新版本，无需更新")
                return true
            } else {
                toastManager.showError("DPI 特征库更新失败（状态码 \(resp.status)）")
                return false
            }
        } catch {
            if !Self.isCancellationError(error) {
                toastManager.showError("更新 DPI 特征库失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    // MARK: - F4.3 Admin Password

    @discardableResult
    func changeAdminPassword(
        username: String = "root",
        oldPassword: String,
        newPassword: String,
        confirmPassword: String,
        appViewModel: RouterAppViewModel? = nil
    ) async -> Bool {
        guard !isSavingPassword else { return false }
        passwordGeneration &+= 1
        let generation = passwordGeneration

        if let validationError = SystemAdminValidation.validatePasswordChange(
            oldPassword: oldPassword,
            newPassword: newPassword,
            confirmPassword: confirmPassword
        ) {
            passwordErrorMessage = validationError
            toastManager.showError(validationError)
            return false
        }

        passwordErrorMessage = nil
        isSavingPassword = true
        defer {
            if generation == passwordGeneration {
                isSavingPassword = false
            }
        }

        do {
            let trimmedUser = username.trimmingCharacters(in: .whitespacesAndNewlines)
            let effectiveUser = trimmedUser.isEmpty ? "root" : trimmedUser
            try await rpcClient.callVoid(
                module: "system",
                method: "set_password",
                params: SystemSetPasswordParams(
                    username: effectiveUser,
                    oldPassword: oldPassword,
                    newPassword: newPassword
                )
            )
            guard generation == passwordGeneration, !Task.isCancelled else { return false }

            // Poll /ping.svg briefly without triggering challenge/login using stale credentials.
            for attempt in 0..<3 {
                if await rpcClient.pingRouter(timeoutInterval: 5) {
                    break
                }
                if attempt < 2 {
                    try? await Task.sleep(for: timing.pingRetryInterval)
                }
            }

            if let appViewModel {
                await appViewModel.disconnectAfterPasswordChange()
            } else {
                await rpcClient.disconnect()
            }
            toastManager.showSuccess("管理员密码修改成功，请使用新密码重新登录。")
            return true
        } catch {
            guard generation == passwordGeneration else { return false }
            let message = Self.mapPasswordChangeError(error)
            passwordErrorMessage = message
            if !Self.isCancellationError(error) {
                toastManager.showError(message)
            }
            return false
        }
    }

    // MARK: - F4.3 Timezone

    func loadTimezone() async {
        timezoneGeneration &+= 1
        let generation = timezoneGeneration

        if !hasLoadedTimezone {
            isLoadingTimezone = true
        }
        timezoneErrorMessage = nil

        defer {
            if generation == timezoneGeneration {
                isLoadingTimezone = false
            }
        }

        do {
            async let configTask: TimezoneConfigResponse = rpcClient.call(module: "system", method: "get_timezone_config")
            async let listTask: TimezoneListResponse? = try? await rpcClient.call(module: "system", method: "get_timezone_list")

            let cfg = try await configTask
            let list = await listTask
            guard generation == timezoneGeneration, !Task.isCancelled else { return }

            timezoneConfig = cfg
            if let list {
                timezoneList = list.timezoneList
            }
            if let matched = timezoneList.first(where: { $0.matches(zonename: cfg.zonename) }) {
                selectedZonenameDraft = matched.zonename
                selectedTimezoneDraft = matched.timezone
            } else {
                selectedZonenameDraft = cfg.zonename
                selectedTimezoneDraft = cfg.timezone
            }
            hasLoadedTimezone = true
        } catch {
            guard generation == timezoneGeneration else { return }
            if !Self.isCancellationError(error) {
                if !hasLoadedTimezone {
                    timezoneErrorMessage = error.localizedDescription
                }
                toastManager.showError("加载时区配置失败：\(error.localizedDescription)")
            }
        }
    }

    @discardableResult
    func saveTimezone(
        zonename: String,
        timezone: String,
        syncLocalTime: Bool = false,
        localTimestamp: Int64? = nil
    ) async -> Bool {
        guard !isSavingTimezone else { return false }
        let trimmedZone = zonename.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedTZ = timezone.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedZone.isEmpty, !trimmedTZ.isEmpty else {
            toastManager.showError("请选择有效的时区。")
            return false
        }

        isSavingTimezone = true
        defer { isSavingTimezone = false }

        let localTimePayload: Int64? = syncLocalTime
            ? (localTimestamp ?? Int64(Date().timeIntervalSince1970))
            : nil

        do {
            try await rpcClient.callVoid(
                module: "system",
                method: "set_timezone_config",
                params: TimezoneSetConfigParams(
                    zonename: trimmedZone,
                    timezone: trimmedTZ,
                    localtime: localTimePayload
                )
            )
            if let updated: TimezoneConfigResponse = try? await rpcClient.call(module: "system", method: "get_timezone_config") {
                timezoneConfig = updated
                if let matched = timezoneList.first(where: { $0.matches(zonename: updated.zonename) }) {
                    selectedZonenameDraft = matched.zonename
                    selectedTimezoneDraft = matched.timezone
                } else {
                    selectedZonenameDraft = updated.zonename
                    selectedTimezoneDraft = updated.timezone
                }
            }
            toastManager.showSuccess(syncLocalTime ? "已同步本机时间与时区设置" : "时区设置已保存")
            return true
        } catch {
            if !Self.isCancellationError(error) {
                toastManager.showError("保存时区设置失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    // MARK: - F4.3 Scheduled Tasks (`timer.*`)

    func loadTimedTasks(systemInfo: SystemInfoResponse?) async {
        timedTaskGeneration &+= 1
        let generation = timedTaskGeneration

        if !hasLoadedTimedTasks {
            isLoadingTimedTasks = true
        }
        timedTasksErrorMessage = nil

        defer {
            if generation == timedTaskGeneration {
                isLoadingTimedTasks = false
            }
        }

        let supportsLED = systemInfo?.supportsLED ?? true
        // Explicitly never call timer.get_screen / timer.set_screen when supportsLCDSchedule == false.

        do {
            async let rebootTask: RebootTimerConfig = rpcClient.call(module: "timer", method: "get_reboot")
            async let wifiTask: WiFiTimerResponse = rpcClient.call(module: "timer", method: "get_wifi")
            async let ledTask: LEDPowerTimerConfig? = supportsLED
                ? (try? await rpcClient.call(module: "timer", method: "get_led"))
                : nil

            let (rebootCfg, wifiResp, ledCfg) = try await (rebootTask, wifiTask, ledTask)
            guard generation == timedTaskGeneration, !Task.isCancelled else { return }

            rebootTimerConfig = rebootCfg
            rebootTimerConfigDraft = rebootCfg
            wifiBandTimerDrafts = wifiResp.bandDrafts()
            wifiFunc2G = wifiResp.wifiFunc2G
            wifiFunc5G = wifiResp.wifiFunc5G
            wifiFuncMLD = wifiResp.wifiFuncMLD
            if let ledCfg {
                ledTimerConfig = ledCfg
                ledTimerConfigDraft = ledCfg
            }
            hasLoadedTimedTasks = true
        } catch {
            guard generation == timedTaskGeneration else { return }
            if !Self.isCancellationError(error) {
                if !hasLoadedTimedTasks {
                    timedTasksErrorMessage = error.localizedDescription
                }
                toastManager.showError("加载定时任务配置失败：\(error.localizedDescription)")
            }
        }
    }

    @discardableResult
    func saveLEDTimer(_ config: LEDPowerTimerConfig) async -> Bool {
        guard !isSavingLEDTimer else { return false }
        if config.enable && !config.hasDistinctOnOffTimes {
            toastManager.showError("开启 LED 定时任务时，开启时间与关闭时间不能相同。")
            return false
        }

        isSavingLEDTimer = true
        defer { isSavingLEDTimer = false }

        do {
            try await rpcClient.callVoid(
                module: "timer",
                method: "set_led",
                params: config
            )
            if let updated: LEDPowerTimerConfig = try? await rpcClient.call(module: "timer", method: "get_led") {
                ledTimerConfigDraft = updated
                ledTimerConfig = updated
            } else {
                ledTimerConfigDraft = config
                ledTimerConfig = config
            }
            toastManager.showSuccess("LED 定时任务已保存")
            return true
        } catch {
            if !Self.isCancellationError(error) {
                toastManager.showError("保存 LED 定时任务失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func saveRebootTimer(_ config: RebootTimerConfig) async -> Bool {
        guard !isSavingRebootTimer else { return false }
        isSavingRebootTimer = true
        defer { isSavingRebootTimer = false }

        do {
            try await rpcClient.callVoid(
                module: "timer",
                method: "set_reboot",
                params: config
            )
            if let updated: RebootTimerConfig = try? await rpcClient.call(module: "timer", method: "get_reboot") {
                rebootTimerConfigDraft = updated
                rebootTimerConfig = updated
            } else {
                rebootTimerConfigDraft = config
                rebootTimerConfig = config
            }
            toastManager.showSuccess("定时重启任务已保存")
            return true
        } catch {
            if !Self.isCancellationError(error) {
                toastManager.showError("保存定时重启失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func saveWiFiTimer(_ drafts: [WiFiBandTimerDraft]) async -> Bool {
        guard !isSavingWiFiTimer else { return false }
        let normalizedDrafts = drafts
            .filter { !$0.isUnsupportedBand }
            .map { draft in
                var copy = draft
                if copy.isMLD {
                    copy.activeFunc = WiFiTimerFunc.turnOnOff.rawValue
                }
                return copy
            }

        for draft in normalizedDrafts where !draft.hasDistinctTimesWhenEnabled {
            let errLabel = draft.isPowerSwitchActive
                ? "降功率时间与恢复时间"
                : "开启时间与关闭时间"
            toastManager.showError("\(draft.bandDisplayName) 的\(errLabel)不能相同。")
            return false
        }

        let payload = WiFiTimerSetParams(bandDrafts: normalizedDrafts)

        isSavingWiFiTimer = true
        defer { isSavingWiFiTimer = false }

        do {
            try await rpcClient.callVoid(
                module: "timer",
                method: "set_wifi",
                params: payload
            )
            if let updated: WiFiTimerResponse = try? await rpcClient.call(module: "timer", method: "get_wifi") {
                wifiBandTimerDrafts = updated.bandDrafts()
                wifiFunc2G = updated.wifiFunc2G
                wifiFunc5G = updated.wifiFunc5G
                wifiFuncMLD = updated.wifiFuncMLD
            } else {
                wifiBandTimerDrafts = normalizedDrafts
            }
            toastManager.showSuccess("Wi-Fi 定时任务已保存")
            return true
        } catch {
            if !Self.isCancellationError(error) {
                toastManager.showError("保存 Wi-Fi 定时任务失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    // MARK: - F4.4 Physical Toggle Switch (`switch-button.*`)

    func loadSwitchButton(
        systemInfo: SystemInfoResponse? = nil,
        systemMode: Int? = nil
    ) async {
        switchButtonGeneration &+= 1
        let generation = switchButtonGeneration

        if !hasLoadedSwitchButton {
            isLoadingSwitchButton = true
        }
        switchButtonErrorMessage = nil

        defer {
            if generation == switchButtonGeneration {
                isLoadingSwitchButton = false
            }
        }

        do {
            async let funcsTask: SwitchButtonFuncsResponse = rpcClient.call(module: "switch-button", method: "get_funcs")
            async let configTask: SwitchButtonConfigResponse = rpcClient.call(module: "switch-button", method: "get_config")
            async let vpnTask: VPNTunnelListResponse? = (systemInfo?.supportsVPN != false)
                ? (try? await rpcClient.call(module: "vpn-client", method: "get_tunnel"))
                : nil
            async let repeaterTask: RepeaterSavedAPListResponse? = try? await rpcClient.call(
                module: "repeater",
                method: "get_saved_ap_list"
            )

            let (funcsResp, cfgResp, vpnResp, repeaterResp) = try await (
                funcsTask,
                configTask,
                vpnTask,
                repeaterTask
            )
            guard generation == switchButtonGeneration, !Task.isCancelled else { return }

            currentRouterMode = systemMode
            switchFuncs = Self.filterSwitchFuncs(funcsResp.funcs, routerMode: systemMode)
            switchConfig = cfgResp
            selectedSwitchFuncDraft = cfgResp.funcName
            selectedSwitchSubFuncDraft = cfgResp.subFunc
            vpnTunnels = (vpnResp?.tunnels ?? []) + (vpnResp?.defaultTunnels ?? [])
            savedRepeaterAPs = repeaterResp?.res ?? []
            hasLoadedSwitchButton = true
        } catch {
            guard generation == switchButtonGeneration else { return }
            if !Self.isCancellationError(error) {
                if !hasLoadedSwitchButton {
                    switchButtonErrorMessage = error.localizedDescription
                }
                toastManager.showError("加载物理开关配置失败：\(error.localizedDescription)")
            }
        }
    }

    @discardableResult
    func applySwitchButton(funcName: String, subFunc: String?) async -> Bool {
        guard !isSavingSwitchButton else { return false }
        let effectiveSubFunc = normalizedSubFunc(for: funcName, candidate: subFunc)

        if funcName == "none" {
            return await performSetSwitchConfig(funcName: "none", subFunc: nil, sync: false)
        }

        isSavingSwitchButton = true
        do {
            let syncResp: SwitchButtonSyncCheckResponse = try await rpcClient.call(
                module: "switch-button",
                method: "check_sync_status",
                params: SwitchButtonSyncCheckParams(funcName: funcName, subFunc: effectiveSubFunc)
            )
            isSavingSwitchButton = false

            if let errMsg = syncResp.errMsg?.trimmingCharacters(in: .whitespacesAndNewlines), !errMsg.isEmpty {
                toastManager.showError("检查开关同步状态失败：\(errMsg)")
                return false
            }

            if syncResp.needsUserConfirmationToSync {
                pendingSyncConfirmation = SwitchButtonPendingSyncConfirmation(
                    funcName: funcName,
                    subFunc: effectiveSubFunc
                )
                return false
            }

            return await performSetSwitchConfig(funcName: funcName, subFunc: effectiveSubFunc, sync: false)
        } catch {
            isSavingSwitchButton = false
            if !Self.isCancellationError(error) {
                toastManager.showError("检查开关状态失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func confirmSwitchButtonSync(sync: Bool) async -> Bool {
        guard let pending = pendingSyncConfirmation else { return false }
        pendingSyncConfirmation = nil
        return await performSetSwitchConfig(
            funcName: pending.funcName,
            subFunc: pending.subFunc,
            sync: sync
        )
    }

    func cancelSwitchButtonSync() {
        pendingSyncConfirmation = nil
    }

    private func performSetSwitchConfig(funcName: String, subFunc: String?, sync: Bool) async -> Bool {
        guard !isSavingSwitchButton else { return false }
        isSavingSwitchButton = true
        defer { isSavingSwitchButton = false }

        do {
            try await rpcClient.callVoid(
                module: "switch-button",
                method: "set_config",
                params: SwitchButtonSetConfigParams(
                    funcName: funcName,
                    subFunc: subFunc,
                    sync: sync
                )
            )
            if let refreshed: SwitchButtonConfigResponse = try? await rpcClient.call(module: "switch-button", method: "get_config") {
                switchConfig = refreshed
                selectedSwitchFuncDraft = refreshed.funcName
                selectedSwitchSubFuncDraft = refreshed.subFunc
            } else {
                switchConfig = SwitchButtonConfigResponse(funcName: funcName, subFunc: subFunc)
                selectedSwitchFuncDraft = funcName
                selectedSwitchSubFuncDraft = subFunc
            }
            toastManager.showSuccess("物理开关功能已更新")
            return true
        } catch {
            if !Self.isCancellationError(error) {
                toastManager.showError("保存物理开关设置失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    func normalizedSubFunc(for funcName: String, candidate: String?) -> String? {
        guard let item = switchFuncs.first(where: { $0.funcName == funcName }),
              let subs = item.subFunc,
              !subs.isEmpty else {
            return nil
        }
        if let candidate, subs.contains(where: { $0.funcName == candidate }) {
            return candidate
        }
        return subs.first?.funcName
    }

    func displayLabel(forSwitchFunc funcName: String) -> String {
        switch funcName {
        case "none": return "无操作（禁用物理开关）"
        case "wifi": return "Wi-Fi 开关"
        case "led": return "LED 指示灯开关"
        case "adguardhome": return "AdGuard Home 开关"
        case "tor": return "Tor 服务开关"
        case "repeater": return "中继 (Repeater) 开关"
        case "vpn", "vpn_client", "wireguard", "openvpn": return "VPN 客户端开关"
        default: return funcName
        }
    }

    func displayLabel(forSwitchSubFunc subFunc: String, parentFunc: String) -> String {
        if subFunc == "main_wifi" {
            return "主 Wi-Fi（2.4G / 5G）"
        }
        if parentFunc.contains("vpn") {
            if let tunnel = vpnTunnels.first(where: { $0.tunnelID.stringValue == subFunc || $0.cfgID == subFunc }) {
                return tunnel.name.isEmpty ? "隧道 \(subFunc)" : "\(tunnel.name) (\(subFunc))"
            }
        }
        return subFunc
    }

    static func filterSwitchFuncs(
        _ funcs: [SwitchButtonFuncItem],
        routerMode: Int?
    ) -> [SwitchButtonFuncItem] {
        guard let routerMode, routerMode != 0 else {
            return funcs
        }
        // In non-router mode (AP / Relay / WDS), WebUI restricts switch-button to wifi (main_wifi) and led.
        return funcs.compactMap { item in
            guard item.funcName == "wifi" || item.funcName == "led" else {
                return nil
            }
            if item.funcName == "wifi", let subs = item.subFunc {
                let filteredSubs = subs.filter { $0.funcName == "main_wifi" }
                return SwitchButtonFuncItem(funcName: item.funcName, subFunc: filteredSubs)
            }
            return item
        }
    }

    // MARK: - F4.5 System Logs (`logread.*`)

    var activeLogContent: BoundedLogContent {
        switch selectedLogTab {
        case .system: return systemLogContent
        case .kernel: return kernelLogContent
        case .crash: return crashLogContent
        case .cloud: return cloudLogContent
        case .nginx: return nginxLogContent
        }
    }

    func updateLogKeywordInput(_ candidate: String) {
        if SystemAdminValidation.isValidLogKeyword(candidate) {
            logKeywordFilter = candidate
        }
    }

    func toggleLogModuleSelection(_ module: String) {
        if module == "all" {
            logSelectedModules = ["all"]
            return
        }
        var filtered = logSelectedModules.filter { $0 != "all" }
        if let idx = filtered.firstIndex(of: module) {
            filtered.remove(at: idx)
        } else {
            filtered.append(module)
        }
        logSelectedModules = filtered.isEmpty ? ["all"] : filtered
    }

    func loadLogsBootstrap(isMeshNode: Bool = false) async {
        logsGeneration &+= 1
        let generation = logsGeneration

        if isMeshNode && selectedLogTab == .cloud {
            selectedLogTab = .system
        }

        if !hasLoadedLogs {
            isLoadingLogs = true
        }
        logsErrorMessage = nil

        defer {
            if generation == logsGeneration {
                isLoadingLogs = false
            }
        }

        async let modulesTask: LogModuleListResponse? = try? await rpcClient.call(
            module: "logread",
            method: "get_module_name"
        )

        do {
            try await fetchLogForTab(selectedLogTab, generation: generation)
            let modulesResp = await modulesTask
            guard generation == logsGeneration, !Task.isCancelled else { return }
            if let modulesResp {
                logModules = modulesResp.modules
            }
            hasLoadedLogs = true
        } catch {
            guard generation == logsGeneration else { return }
            if !Self.isCancellationError(error) {
                if !hasLoadedLogs {
                    logsErrorMessage = error.localizedDescription
                }
                toastManager.showError("加载系统日志失败：\(error.localizedDescription)")
            }
        }
    }

    @discardableResult
    func fetchActiveLogTab(showSuccessToast: Bool = false, isMeshNode: Bool = false) async -> Bool {
        logsGeneration &+= 1
        let generation = logsGeneration

        if isMeshNode && selectedLogTab == .cloud {
            selectedLogTab = .system
        }

        isLoadingLogs = true
        logsErrorMessage = nil
        defer {
            if generation == logsGeneration {
                isLoadingLogs = false
            }
        }

        do {
            try await fetchLogForTab(selectedLogTab, generation: generation)
            guard generation == logsGeneration, !Task.isCancelled else { return false }
            hasLoadedLogs = true
            if showSuccessToast {
                toastManager.showSuccess("日志已刷新")
            }
            return true
        } catch {
            guard generation == logsGeneration else { return false }
            if !Self.isCancellationError(error) {
                if !hasLoadedLogs {
                    logsErrorMessage = error.localizedDescription
                }
                toastManager.showError("获取日志失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    private func fetchLogForTab(_ tab: SystemLogTab, generation: Int) async throws {
        switch tab {
        case .system:
            let effectiveModules = logSelectedModules.isEmpty ? ["all"] : logSelectedModules
            let effectiveKeyword = SystemAdminValidation.isValidLogKeyword(logKeywordFilter)
                ? logKeywordFilter
                : ""
            let resp: LogTextResponse = try await rpcClient.call(
                module: "logread",
                method: "get_system_log",
                params: LogSystemQueryParams(
                    level: logLevelFilter.rawValue,
                    module: effectiveModules,
                    keyword: effectiveKeyword
                ),
                timeoutInterval: 30
            )
            guard generation == logsGeneration, !Task.isCancelled else { return }
            let formatted = await Task.detached(priority: .userInitiated) {
                SystemAdminValidation.formatBoundedLog(resp.log)
            }.value
            guard generation == logsGeneration, !Task.isCancelled else { return }
            if systemLogContent != formatted {
                systemLogContent = formatted
            }

        case .kernel:
            let resp: LogTextResponse = try await rpcClient.call(
                module: "logread",
                method: "get_kernel_log",
                timeoutInterval: 30
            )
            guard generation == logsGeneration, !Task.isCancelled else { return }
            let formatted = await Task.detached(priority: .userInitiated) {
                SystemAdminValidation.formatBoundedLog(resp.log)
            }.value
            guard generation == logsGeneration, !Task.isCancelled else { return }
            if kernelLogContent != formatted {
                kernelLogContent = formatted
            }

        case .crash:
            let resp: LogTextResponse = try await rpcClient.call(
                module: "logread",
                method: "get_crash_log",
                timeoutInterval: 30
            )
            guard generation == logsGeneration, !Task.isCancelled else { return }
            let formatted = await Task.detached(priority: .userInitiated) {
                SystemAdminValidation.formatBoundedLog(resp.log)
            }.value
            guard generation == logsGeneration, !Task.isCancelled else { return }
            if crashLogContent != formatted {
                crashLogContent = formatted
            }

        case .cloud:
            let resp: LogTextResponse = try await rpcClient.call(
                module: "logread",
                method: "get_system_log",
                params: LogCloudQueryParams(module: "gl-cloud"),
                timeoutInterval: 30
            )
            guard generation == logsGeneration, !Task.isCancelled else { return }
            let formatted = await Task.detached(priority: .userInitiated) {
                SystemAdminValidation.formatBoundedLog(resp.log)
            }.value
            guard generation == logsGeneration, !Task.isCancelled else { return }
            if cloudLogContent != formatted {
                cloudLogContent = formatted
            }

        case .nginx:
            let resp: LogTextResponse = try await rpcClient.call(
                module: "logread",
                method: "get_nginx_log",
                params: LogNginxQueryParams(type: "error"),
                timeoutInterval: 30
            )
            guard generation == logsGeneration, !Task.isCancelled else { return }
            let formatted = await Task.detached(priority: .userInitiated) {
                SystemAdminValidation.formatBoundedLog(resp.log)
            }.value
            guard generation == logsGeneration, !Task.isCancelled else { return }
            if nginxLogContent != formatted {
                nginxLogContent = formatted
            }
        }
    }

    @discardableResult
    func clearCrashLog() async -> Bool {
        guard !isClearingCrashLog else { return false }
        isClearingCrashLog = true
        defer { isClearingCrashLog = false }

        do {
            try await rpcClient.callVoid(module: "logread", method: "remove_crash_log")
            crashLogContent = .empty
            toastManager.showSuccess("已清除崩溃日志")
            return true
        } catch {
            if !Self.isCancellationError(error) {
                toastManager.showError("清除崩溃日志失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    func exportLogs(includeDebug: Bool) async -> Data? {
        guard !isExportingLogs else { return nil }
        isExportingLogs = true
        defer { isExportingLogs = false }

        do {
            try await rpcClient.callVoid(
                module: "logread",
                method: "export_logs",
                params: LogExportParams(debugLogsEn: includeDebug),
                timeoutInterval: 180
            )
            let data = try await rpcClient.download(
                remotePath: "/tmp/logread.tar",
                filename: "logread.tar",
                deleteAfter: true,
                timeoutInterval: 180
            )
            toastManager.showSuccess("日志压缩包已生成，请选择保存位置")
            return data
        } catch {
            if !Self.isCancellationError(error) {
                toastManager.showError("导出日志失败：\(error.localizedDescription)")
            }
            return nil
        }
    }

    // MARK: - F4.5 Security Scan (`security-scan.*` & WebSocket `/ws?sid=`)

    var activeFixingSecurityItemID: String? {
        securityScanStatus?.activeFixingItemID ?? pendingFixingItemID
    }

    var isSecurityScanning: Bool {
        securityScanStatus?.isEffectivelyScanning ?? false
    }

    func visibleSecurityScanItems(systemInfo: SystemInfoResponse?) -> [SecurityScanItem] {
        let items = securityScanStatus?.items ?? []
        let supportsVPN = systemInfo?.softwareFeature?.vpn != false
        return items.filter { item in
            if item.id == "vpn_killswitch" {
                return supportsVPN
            }
            // Note: Never apply CN censorship to ddns/vpn/tailscale/zerotier per PROJECT.md
            return true
        }
    }

    func startSecurityScanSubscription() {
        let token = securityScanTaskBox.nextGeneration()
        isWebSocketSubscribed = true
        securityScanErrorMessage = nil

        let subscriber = self.webSocketSubscriber
        let task = Task { [weak self] in
            do {
                let stream = try await subscriber("security-scan.status")
                for try await payloadData in stream {
                    guard !Task.isCancelled,
                          let self,
                          self.securityScanTaskBox.isCurrent(token) else { break }

                    do {
                        let decoded = try await Task.detached(priority: .userInitiated) {
                            try SecurityScanStatusPayload.decodeFromWebSocketData(payloadData)
                        }.value
                        guard !Task.isCancelled, self.securityScanTaskBox.isCurrent(token) else { break }
                        if self.securityScanStatus != decoded {
                            self.securityScanStatus = decoded
                        }
                        if self.securityScanErrorMessage != nil {
                            self.securityScanErrorMessage = nil
                        }
                        if let pendingID = self.pendingFixingItemID,
                           let updatedItem = decoded.items.first(where: { $0.id == pendingID }),
                           updatedItem.resolvedStatus != .fixing {
                            self.pendingFixingItemID = nil
                        }
                    } catch {
                        // Keep stream alive if a single malformed frame arrives.
                        continue
                    }
                }
                if let self, self.securityScanTaskBox.isCurrent(token) {
                    self.isWebSocketSubscribed = false
                }
            } catch {
                if let self, self.securityScanTaskBox.isCurrent(token) {
                    self.isWebSocketSubscribed = false
                    if !Self.isCancellationError(error) {
                        self.securityScanErrorMessage = error.localizedDescription
                    }
                }
            }
        }
        securityScanTaskBox.setTask(task)
    }

    @discardableResult
    func startSecurityScan() async -> Bool {
        guard !isRequestingSecurityScan, !isSecurityScanning, activeFixingSecurityItemID == nil else {
            return false
        }
        isRequestingSecurityScan = true
        securityScanErrorMessage = nil
        defer { isRequestingSecurityScan = false }

        do {
            try await rpcClient.callVoid(
                module: "security-scan",
                method: "scan",
                timeoutInterval: 30
            )
            return true
        } catch {
            if !Self.isCancellationError(error) {
                securityScanErrorMessage = error.localizedDescription
                toastManager.showError("启动安全扫描失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func fixSecurityItem(_ item: SecurityScanItem) async -> Bool {
        guard activeFixingSecurityItemID == nil else { return false }
        pendingFixingItemID = item.id

        do {
            try await rpcClient.callVoid(
                module: "security-scan",
                method: "fix_item",
                params: SecurityScanFixItemParams(id: item.id, param: item.param ?? [:]),
                timeoutInterval: 30
            )
            toastManager.showSuccess("已提交修复：\(item.displayTitle)")
            // If WebSocket is not actively subscribed to clear pendingFixingItemID on status push,
            // release immediately; otherwise allow WS push (or a 10s fallback) to clear it.
            if !isWebSocketSubscribed {
                pendingFixingItemID = nil
            } else {
                let itemID = item.id
                Task { [weak self] in
                    try? await Task.sleep(for: .seconds(10))
                    if self?.pendingFixingItemID == itemID {
                        self?.pendingFixingItemID = nil
                    }
                }
            }
            return true
        } catch {
            pendingFixingItemID = nil
            if !Self.isCancellationError(error) {
                toastManager.showError("修复安全项失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    // MARK: - F4.5 Reset & Reboot (`system.reboot` / `system.reset_firmware`)

    @discardableResult
    func rebootRouter(appViewModel: RouterAppViewModel? = nil) async -> Bool {
        guard !isRebootingRouter && !isResettingFirmware else { return false }
        isRebootingRouter = true
        rebootRecoverySucceeded = false
        rebootRecoveryTimeoutMessage = nil
        resetRebootActionLabel = "正在重启路由器..."
        defer { isRebootingRouter = false }

        do {
            try await rpcClient.callVoid(
                module: "system",
                method: "reboot",
                params: SystemRebootParams(delay: 1),
                timeoutInterval: 15
            )
            if let appViewModel {
                await appViewModel.disconnect(preservingSystemAdmin: true, showToast: false)
            } else {
                await rpcClient.disconnect()
            }
            toastManager.showInfo("路由器正在重启，正在等待设备恢复响应...")
            startRebootRecoveryPolling(appViewModel: appViewModel)
            return true
        } catch {
            resetRebootActionLabel = nil
            if !Self.isCancellationError(error) {
                toastManager.showError("重启路由器失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func resetFirmware(appViewModel: RouterAppViewModel? = nil) async -> Bool {
        guard !isRebootingRouter && !isResettingFirmware else { return false }
        isResettingFirmware = true
        rebootRecoverySucceeded = false
        rebootRecoveryTimeoutMessage = nil
        resetRebootActionLabel = "正在恢复出厂设置..."
        defer { isResettingFirmware = false }

        do {
            try await rpcClient.callVoid(
                module: "system",
                method: "reset_firmware",
                timeoutInterval: 15
            )
            if let appViewModel {
                await appViewModel.disconnect(preservingSystemAdmin: true, showToast: false)
            } else {
                await rpcClient.disconnect()
            }
            toastManager.showInfo("路由器正在恢复出厂设置并重启，正在等待设备恢复响应...")
            startRebootRecoveryPolling(appViewModel: appViewModel)
            return true
        } catch {
            resetRebootActionLabel = nil
            if !Self.isCancellationError(error) {
                toastManager.showError("恢复出厂设置失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    // MARK: - Error Mapping Helpers

    private static func mapFirmwareUploadError(_ error: Error) -> String {
        if let rpcError = error as? RPCError {
            switch rpcError {
            case .httpError(let statusCode) where statusCode == 413:
                return "固件文件过大（HTTP 413），超出路由器允许范围。"
            case .httpError(let statusCode) where statusCode == 507:
                return "路由器可用内存不足（HTTP 507），建议重启后再上传固件。"
            case .apiError(_, let msg) where msg.localizedCaseInsensitiveContains("meoryLack") || msg.localizedCaseInsensitiveContains("memory"):
                return "路由器可用内存不足，请重启后再上传固件。"
            default:
                break
            }
        }
        return "上传固件失败：\(error.localizedDescription)"
    }

    private static func mapPasswordChangeError(_ error: Error) -> String {
        if let rpcError = error as? RPCError {
            switch rpcError {
            case .apiError(let code, _) where code == -1,
                 .rpcError(let code, _) where code == -1:
                return "当前管理员密码不正确，请检查后重试。"
            default:
                break
            }
        }
        return "修改管理员密码失败：\(error.localizedDescription)"
    }

    private static func isCancellationError(_ error: Error) -> Bool {
        error.isCancellationError
    }
}
