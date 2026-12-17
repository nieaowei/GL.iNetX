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
    let timing: TimingConfiguration
    let webSocketSubscriber: WebSocketTopicSubscriber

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

    @ObservationIgnored var overviewControlsGeneration: Int = 0
    @ObservationIgnored var upgradeGeneration: Int = 0
    @ObservationIgnored var passwordGeneration: Int = 0
    @ObservationIgnored var timezoneGeneration: Int = 0
    @ObservationIgnored var timedTaskGeneration: Int = 0
    @ObservationIgnored var switchButtonGeneration: Int = 0
    @ObservationIgnored var logsGeneration: Int = 0

    @ObservationIgnored let onlineUpgradePollBox = PollingTaskBox()
    @ObservationIgnored let pingPollBox = PollingTaskBox()
    @ObservationIgnored let securityScanTaskBox = PollingTaskBox()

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
            toastManager.showError(L10n.System.Admin.targetFanTemperatureMustBetween(minimumTemperature))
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
            toastManager.showSuccess(L10n.System.Admin.fanTemperatureThresholdUpdatedC(temperature))
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.System.Admin.failedToSaveFanSettings(error.localizedDescription))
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
            toastManager.showSuccess(enabled ? L10n.System.Admin.routerLedIndicatorsTurnedOn : L10n.System.Admin.routerLedIndicatorsTurnedOff)
            return true
        } catch {
            ledEnableDraft = previous
            if !error.isCancellationError {
                toastManager.showError(L10n.System.Admin.failedToToggleLedState(error.localizedDescription))
            }
            return false
        }
    }

    @discardableResult
    func saveUSBProtocol(_ protocolType: String) async -> Bool {
        guard !isSavingUSB else { return false }
        let trimmed = protocolType.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            toastManager.showError(L10n.System.Admin.selectValidUsbPortMode)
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
            toastManager.showSuccess(L10n.System.Admin.usbPortModeSwitchedTo(trimmed.uppercased()))
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.System.Admin.failedToSwitchUsbMode(error.localizedDescription))
            }
            return false
        }
    }

    // MARK: - Error Mapping Helpers

    static func mapFirmwareUploadError(_ error: Error) -> String {
        if let rpcError = error as? RPCError {
            switch rpcError {
            case .httpError(let statusCode) where statusCode == 413:
                return L10n.System.Admin.firmwareFileTooLargeHttp
            case .httpError(let statusCode) where statusCode == 507:
                return L10n.System.Admin.insufficientRouterMemoryHttp507
            case .apiError(_, let msg) where msg.localizedCaseInsensitiveContains("meoryLack") || msg.localizedCaseInsensitiveContains("memory"):
                return L10n.System.Admin.insufficientRouterMemoryRebootBefore
            default:
                break
            }
        }
        return L10n.System.Admin.failedToUploadFirmware(error.localizedDescription)
    }

    static func mapPasswordChangeError(_ error: Error) -> String {
        if let rpcError = error as? RPCError {
            switch rpcError {
            case .apiError(let code, _) where code == -1,
                 .rpcError(let code, _) where code == -1:
                return L10n.System.Admin.currentAdminPasswordIncorrectCheck
            default:
                break
            }
        }
        return L10n.System.Admin.failedToChangeAdministratorPassword(error.localizedDescription)
    }
}
