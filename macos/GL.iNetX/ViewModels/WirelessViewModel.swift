import Foundation
import Observation

@MainActor
@Observable
final class WirelessViewModel {
    struct BandRadioDraft: Equatable, Sendable {
        var txpower: String
        var hwmode: String
        var htmode: String
        var channel: Int
    }

    struct MLOFormDraft: Equatable, Sendable {
        var isInitialized: Bool = false
        var mloEnable: Bool = false
        var selectedBands: Set<String> = ["2g", "5g"]
        var ssid: String = ""
        var encryption: String = "sae-mixed"
        var key: String = ""
        var hidden: Bool = false
        var randomBssid: Bool = true
    }

    let rpcClient: RPCClient
    let toastManager: ToastManager
    let postSaveRefreshDelay: Duration
    let onboardingPollInterval: Duration
    let onboardingPollTimeout: Duration

    // MARK: - F2.5 Wireless State

    var isLoadingWireless = false
    var wirelessErrorMessage: String?
    var isSavingWireless = false

    var bands: [WifiBandConfig] = []
    var statusItems: [WifiStatusItem] = []
    var bandMode: WifiBandMode?
    var wirelessCountry: String?
    var dfsSupport: Bool = false
    var useEnvironment: Int = 0
    var isWifiSleep: Bool = false
    var mloResult: WifiMLOResult?
    var bandDrafts: [String: BandRadioDraft] = [:]
    var mloDraft = MLOFormDraft()

    // MARK: - F2.6 EasyMesh State

    var isLoadingMesh = false
    var meshErrorMessage: String?
    var isSavingMeshConfig = false
    var isRunningMeshAction = false

    var meshConfig: MeshConfigResponse?
    var meshLANStatus: MeshLANStatusResponse?
    var meshConnectionStatus: MeshConnectionStatusResponse? {
        didSet { cachedUpgradeStatusByUpperMAC = meshConnectionStatus?.upgradeStatusByUpperMAC ?? [:] }
    }
    var meshTopologyRoot: MeshTopologyNode? {
        didSet {
            cachedFlattenedTopologyNodes = meshTopologyRoot?.flattenedNodes() ?? []
            cachedSonNodesCount = meshTopologyRoot?.sonNodesCount ?? 0
        }
    }
    var meshFirmwareVersions: [String: MeshFirmwareVersionItem] = [:]
    var meshDisabledErrorObserved = false
    var selectedMeshMode: MeshMode = .controller
    var lastMeshResetIP: String?

    @ObservationIgnored private(set) var cachedFlattenedTopologyNodes: [FlattenedMeshNode] = []
    @ObservationIgnored private(set) var cachedSonNodesCount: Int = 0
    @ObservationIgnored private(set) var cachedUpgradeStatusByUpperMAC: [String: MeshUpgradeProgressItem] = [:]

    // Onboarding Scan State
    var isScanningOnboarding = false
    var onboardingScanStatus: String = "idle"
    var onboardingScannedNodes: [MeshScanNode] = []
    var onboardingErrorMessage: String?
    var isAddingNodes = false
    @ObservationIgnored private let onboardingScanBox = PollingTaskBox()
    @ObservationIgnored private var onboardingScanGeneration = 0
    @ObservationIgnored private var wirelessLoadGeneration = 0
    @ObservationIgnored private var easyMeshLoadGeneration = 0

    init(
        rpcClient: RPCClient,
        toastManager: ToastManager,
        postSaveRefreshDelay: Duration = .seconds(5),
        onboardingPollInterval: Duration = .seconds(1),
        onboardingPollTimeout: Duration = .seconds(60)
    ) {
        self.rpcClient = rpcClient
        self.toastManager = toastManager
        self.postSaveRefreshDelay = postSaveRefreshDelay
        self.onboardingPollInterval = onboardingPollInterval
        self.onboardingPollTimeout = onboardingPollTimeout
    }

    deinit {
        onboardingScanBox.cancel()
    }

    func stopAllPolling() {
        cancelOnboardingScan()
    }

    // MARK: - F2.5 Wireless Loading & Helpers

    func loadWireless(systemInfo: SystemInfoResponse? = nil) async {
        wirelessLoadGeneration &+= 1
        let generation = wirelessLoadGeneration
        isLoadingWireless = true
        wirelessErrorMessage = nil
        defer {
            if wirelessLoadGeneration == generation {
                isLoadingWireless = false
            }
        }

        do {
            let shouldLoadMLO = systemInfo?.supportsMLO ?? true
            async let configTask: WifiGetConfigResponse = rpcClient.call(
                module: "wifi",
                method: "get_config"
            )
            async let statusTask: WifiStatusResponse? = try? rpcClient.call(
                module: "wifi",
                method: "get_status"
            )
            async let envTask: Void = refreshEnvironmentConfig()
            async let lpmTask: Void = refreshLPMStatus()
            async let mloTask: Void = shouldLoadMLO ? refreshMLOConfig() : ()

            let configResponse = try await configTask
            let statusResponse = await statusTask
            _ = await (envTask, lpmTask, mloTask)
            guard !Task.isCancelled, wirelessLoadGeneration == generation else { return }

            applyWirelessConfig(configResponse)
            if let statusResponse {
                let supportedDevices = Set(bands.map(\.device))
                let filtered = statusResponse.filteredItems(supportedDevices: supportedDevices)
                if statusItems != filtered {
                    statusItems = filtered
                }
            }
            if !shouldLoadMLO && mloResult != nil {
                mloResult = nil
            }
        } catch {
            guard !error.isCancellationError, wirelessLoadGeneration == generation else { return }
            wirelessErrorMessage = error.localizedDescription
        }
    }

    func refreshWirelessStatusOnly() async {
        do {
            let statusResponse: WifiStatusResponse = try await rpcClient.call(
                module: "wifi",
                method: "get_status"
            )
            let supportedDevices = Set(bands.map(\.device))
            statusItems = statusResponse.filteredItems(supportedDevices: supportedDevices)
        } catch {
            // Keep prior status if transient refresh fails.
        }
    }

    func statusItem(for band: WifiBandConfig) -> WifiStatusItem? {
        if let byDevice = statusItems.first(where: { $0.name == band.device }) {
            return byDevice
        }
        return statusItems.first(where: { $0.normalizedBand == band.normalizedBand })
    }

    func draft(for band: WifiBandConfig) -> BandRadioDraft {
        bandDrafts[band.id] ?? normalizedDraft(for: band, dfsSupport: dfsSupport)
    }

    func updateDraft(for band: WifiBandConfig, _ mutate: (inout BandRadioDraft) -> Void) {
        var current = draft(for: band)
        mutate(&current)

        let validHtmodes = band.htmodeOptions(for: current.hwmode)
        if !validHtmodes.isEmpty && !validHtmodes.contains(current.htmode) {
            current.htmode = validHtmodes.last ?? current.htmode
        }

        let validChannels = band.channelOptions(for: current.htmode, dfsSupport: dfsSupport)
        if !validChannels.contains(where: { $0.channel == current.channel }) {
            current.channel = 0
        }

        bandDrafts[band.id] = current
    }

    func needsDFSConfirmation(band: WifiBandConfig, draft: BandRadioDraft) -> Bool {
        guard band.normalizedBand == "5g", dfsSupport, band.htmode != "160" else {
            return false
        }
        let oldIsDFS = band.channels.first(where: { $0.channel == band.channel })?.dfs ?? false
        let newIsDFS = band.channels.first(where: { $0.channel == draft.channel })?.dfs ?? false
        return (!oldIsDFS && newIsDFS) || draft.htmode == "160"
    }

    // MARK: - F2.5 Wireless Mutations

    func saveBandRadioSettings(band: WifiBandConfig) async -> Bool {
        guard let mainIface = band.mainIface else {
            toastManager.showError(L10n.Wireless.primaryNetworkInterfaceNotFound(band.displayBandTitle))
            return false
        }

        let currentDraft = draft(for: band)
        guard !isSavingWireless else { return false }
        isSavingWireless = true
        defer { isSavingWireless = false }

        do {
            let params = WifiSetConfigParams(
                init: mainIface.`init`,
                ifaceName: mainIface.name,
                ssid: mainIface.ssid,
                encryption: mainIface.encryption,
                key: mainIface.encryption.lowercased() == "none" ? nil : mainIface.key,
                hidden: mainIface.hidden,
                randomBssid: mainIface.randomBssid,
                device: band.device,
                txpower: currentDraft.txpower,
                hwmode: currentDraft.hwmode,
                htmode: currentDraft.htmode,
                channel: currentDraft.channel,
                usemode: bandMode?.usemode
            )
            try await rpcClient.callVoid(
                module: "wifi",
                method: "set_config",
                params: params,
                timeoutInterval: 60
            )
            await sleepPostSaveDelay()
            await reloadWirelessAfterSave()
            toastManager.showSuccess(L10n.Wireless.savedRadioSettings(band.displayBandTitle))
            return true
        } catch {
            toastManager.showError(error.localizedDescription)
            return false
        }
    }

    func setTxPower(device: String, txpower: String) async -> Bool {
        guard !isSavingWireless else { return false }
        isSavingWireless = true
        defer { isSavingWireless = false }

        do {
            try await rpcClient.callVoid(
                module: "wifi",
                method: "set_txpower",
                params: WifiSetTxPowerParams(device: device, txpower: txpower),
                timeoutInterval: 20
            )
            await reloadWirelessAfterSave()
            toastManager.showSuccess(L10n.Wireless.transmitPowerUpdated)
            return true
        } catch {
            toastManager.showError(error.localizedDescription)
            return false
        }
    }

    func toggleIfaceEnabled(iface: WifiIfaceConfig, enabled: Bool) async -> Bool {
        guard !isSavingWireless else { return false }
        isSavingWireless = true
        defer { isSavingWireless = false }

        do {
            let params = WifiSetConfigParams(
                init: iface.`init`,
                ifaceName: iface.name,
                enabled: enabled
            )
            try await rpcClient.callVoid(
                module: "wifi",
                method: "set_config",
                params: params,
                timeoutInterval: 60
            )
            await sleepPostSaveDelay()
            await reloadWirelessAfterSave()
            toastManager.showSuccess(enabled ? L10n.Wireless.enabled(iface.ssid) : L10n.Wireless.turnedOff(iface.ssid))
            return true
        } catch {
            toastManager.showError(error.localizedDescription)
            return false
        }
    }

    func saveIfaceConfig(
        iface: WifiIfaceConfig,
        enabled: Bool,
        ssid: String,
        encryption: String,
        key: String,
        hidden: Bool,
        randomBssid: Bool
    ) async -> Bool {
        if let ssidError = WifiValidation.validateSSID(ssid) {
            toastManager.showError(ssidError)
            return false
        }
        if let keyError = WifiValidation.validateKey(key, encryption: encryption) {
            toastManager.showError(keyError)
            return false
        }

        guard !isSavingWireless else { return false }
        isSavingWireless = true
        defer { isSavingWireless = false }

        do {
            let params = WifiSetConfigParams(
                init: true,
                ifaceName: iface.name,
                enabled: enabled,
                ssid: ssid,
                encryption: encryption,
                key: encryption.lowercased() == "none" ? nil : key,
                hidden: hidden,
                randomBssid: randomBssid
            )
            try await rpcClient.callVoid(
                module: "wifi",
                method: "set_config",
                params: params,
                timeoutInterval: 60
            )
            await sleepPostSaveDelay()
            await reloadWirelessAfterSave()
            toastManager.showSuccess(L10n.Wireless.savedConfiguration(ssid))
            return true
        } catch {
            toastManager.showError(error.localizedDescription)
            return false
        }
    }

    func deleteGuestOrIoTIface(iface: WifiIfaceConfig) async -> Bool {
        guard iface.guest || iface.iot else {
            toastManager.showError(L10n.Wireless.mainNetworkInterfaceCannotDeleted)
            return false
        }

        guard !isSavingWireless else { return false }
        isSavingWireless = true
        defer { isSavingWireless = false }

        do {
            let params = WifiSetConfigParams(
                init: false,
                ifaceName: iface.name,
                enabled: false
            )
            try await rpcClient.callVoid(
                module: "wifi",
                method: "set_config",
                params: params,
                timeoutInterval: 60
            )
            await sleepPostSaveDelay()
            await reloadWirelessAfterSave()
            toastManager.showSuccess(L10n.Wireless.resetFormatted(iface.role.title))
            return true
        } catch {
            toastManager.showError(error.localizedDescription)
            return false
        }
    }

    func saveMLOConfig() async -> Bool {
        let isInit = mloResult?.primaryIface?.`init` ?? mloDraft.isInitialized
        if isInit && !mloDraft.mloEnable {
            return await toggleMLOEnabled(false)
        }

        let supportedBands = Set(mloResult?.supportedMT3600BEBands ?? ["2g", "5g"])
        let filteredSelection = mloDraft.selectedBands
            .map { $0.lowercased() }
            .filter { supportedBands.contains($0) }
        let sortedBands = WifiMLOResult.sortedBands(Array(Set(filteredSelection)))

        if mloDraft.mloEnable && sortedBands.count < 2 {
            toastManager.showError(L10n.Wireless.selectLeast2BandsEnableWifi7Mlo)
            return false
        }
        if let ssidError = WifiValidation.validateSSID(mloDraft.ssid) {
            toastManager.showError(ssidError)
            return false
        }
        if let keyError = WifiValidation.validateKey(mloDraft.key, encryption: mloDraft.encryption) {
            toastManager.showError(keyError)
            return false
        }

        guard !isSavingWireless else { return false }
        isSavingWireless = true
        defer { isSavingWireless = false }

        do {
            let ifaceName = mloResult?.primaryIface?.name ?? "mld0"
            let params = WifiSetMLOConfigParams(
                init: true,
                name: ifaceName,
                mloEnable: mloDraft.mloEnable,
                mloBand: sortedBands,
                ssid: mloDraft.ssid,
                encryption: mloDraft.encryption,
                key: mloDraft.encryption.lowercased() == "none" ? nil : mloDraft.key,
                hidden: mloDraft.hidden,
                randomBssid: mloDraft.randomBssid
            )
            try await rpcClient.callVoid(
                module: "wifi",
                method: "set_mlo_config",
                params: params,
                timeoutInterval: 20
            )
            await sleepPostSaveDelay()
            await refreshMLOConfig()
            toastManager.showSuccess(L10n.Wireless.savedWifi7MloSettings)
            return true
        } catch {
            toastManager.showError(error.localizedDescription)
            return false
        }
    }

    func toggleMLOEnabled(_ enabled: Bool) async -> Bool {
        let ifaceName = mloResult?.primaryIface?.name ?? "mld0"
        let isInit = mloResult?.primaryIface?.`init` ?? mloDraft.isInitialized

        if enabled && !isInit {
            mloDraft.mloEnable = true
            return await saveMLOConfig()
        }

        guard !isSavingWireless else { return false }
        isSavingWireless = true
        defer { isSavingWireless = false }

        do {
            let params = WifiSetMLOConfigParams(
                init: isInit,
                name: ifaceName,
                mloEnable: enabled
            )
            try await rpcClient.callVoid(
                module: "wifi",
                method: "set_mlo_config",
                params: params,
                timeoutInterval: 20
            )
            await sleepPostSaveDelay()
            await refreshMLOConfig()
            toastManager.showSuccess(enabled ? L10n.Wireless.wifi7MloEnabled : L10n.Wireless.wifi7MloTurnedOff)
            return true
        } catch {
            toastManager.showError(error.localizedDescription)
            return false
        }
    }

    func deleteMLOConfig() async -> Bool {
        let ifaceName = mloResult?.primaryIface?.name ?? "mld0"
        guard !isSavingWireless else { return false }
        isSavingWireless = true
        defer { isSavingWireless = false }

        do {
            let params = WifiSetMLOConfigParams(
                init: false,
                name: ifaceName,
                mloEnable: false
            )
            try await rpcClient.callVoid(
                module: "wifi",
                method: "set_mlo_config",
                params: params,
                timeoutInterval: 20
            )
            await sleepPostSaveDelay()
            await refreshMLOConfig()
            toastManager.showSuccess(L10n.Wireless.resetWifi7MloConfiguration)
            return true
        } catch {
            toastManager.showError(error.localizedDescription)
            return false
        }
    }

    func saveEnvironmentConfig(_ environment: Int) async -> Bool {
        guard !isSavingWireless else { return false }
        let normalized = environment == 1 ? 1 : 0
        isSavingWireless = true
        defer { isSavingWireless = false }

        do {
            try await rpcClient.callVoid(
                module: "wifi",
                method: "set_environment_config",
                params: WifiEnvironmentConfig(useEnvironment: normalized)
            )
            useEnvironment = normalized
            if normalized == 1 {
                await reloadWirelessAfterSave()
            }
            toastManager.showSuccess(normalized == 1 ? L10n.Wireless.switchedToIndoorMode : L10n.Wireless.switchedToOutdoorMode)
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(error.localizedDescription)
            }
            return false
        }
    }

    // MARK: - F2.5 Private Helpers

    private func applyWirelessConfig(_ configResponse: WifiGetConfigResponse) {
        let supported = configResponse.res
            .filter(\.isSupportedMT3600BEBand)
            .sorted { $0.bandSortRank < $1.bandSortRank }
        let nextDFSSupport = configResponse.dfsSupport ?? false
        bands = supported
        bandMode = configResponse.bandmode
        wirelessCountry = configResponse.wirelessCountry
        dfsSupport = nextDFSSupport

        var nextDrafts: [String: BandRadioDraft] = [:]
        for band in supported {
            nextDrafts[band.id] = normalizedDraft(for: band, dfsSupport: nextDFSSupport)
        }
        bandDrafts = nextDrafts
    }

    private func normalizedDraft(for band: WifiBandConfig, dfsSupport: Bool) -> BandRadioDraft {
        let resolvedTxPower = band.txpower.isEmpty ? "Max" : band.txpower
        let resolvedHwmode: String
        if !band.hwmodes.isEmpty, !band.hwmodes.contains(band.hwmode) {
            resolvedHwmode = band.hwmodes.last ?? band.hwmode
        } else {
            resolvedHwmode = band.hwmode
        }

        let validHtmodes = band.htmodeOptions(for: resolvedHwmode)
        let resolvedHtmode: String
        if !validHtmodes.isEmpty, !validHtmodes.contains(band.htmode) {
            resolvedHtmode = validHtmodes.last ?? band.htmode
        } else {
            resolvedHtmode = band.htmode
        }

        let validChannels = band.channelOptions(for: resolvedHtmode, dfsSupport: dfsSupport)
        let resolvedChannel = validChannels.contains(where: { $0.channel == band.channel }) ? band.channel : 0

        return BandRadioDraft(
            txpower: resolvedTxPower,
            hwmode: resolvedHwmode,
            htmode: resolvedHtmode,
            channel: resolvedChannel
        )
    }

    private func reloadWirelessAfterSave() async {
        if let configResponse: WifiGetConfigResponse = try? await rpcClient.call(
            module: "wifi",
            method: "get_config"
        ) {
            applyWirelessConfig(configResponse)
        }
        await refreshWirelessStatusOnly()
    }

    private func refreshEnvironmentConfig() async {
        do {
            let env: WifiEnvironmentConfig = try await rpcClient.call(
                module: "wifi",
                method: "get_environment_config"
            )
            useEnvironment = env.useEnvironment
        } catch {
            // Optional on firmware variants without environment_support.
        }
    }

    private func refreshLPMStatus() async {
        do {
            let lpm: LPMStatusResponse = try await rpcClient.call(
                module: "lpm",
                method: "get_status"
            )
            isWifiSleep = lpm.isWifiSleep
        } catch let error where Self.isMethodNotFoundError(error) {
            isWifiSleep = false
        } catch {
            // Do not fail Wireless page if optional LPM check fails.
            isWifiSleep = false
        }
    }

    private func refreshMLOConfig() async {
        do {
            let mloResponse: WifiMLOConfigResponse = try await rpcClient.call(
                module: "wifi",
                method: "get_mlo_config"
            )
            mloResult = mloResponse.res
            if let res = mloResponse.res, let iface = res.primaryIface {
                let supported = Set(res.supportedMT3600BEBands)
                let initialBands = Set(iface.mloBand.map { $0.lowercased() }.filter { supported.contains($0) })
                mloDraft = MLOFormDraft(
                    isInitialized: iface.`init`,
                    mloEnable: iface.mloEnable,
                    selectedBands: initialBands.isEmpty ? supported : initialBands,
                    ssid: iface.ssid,
                    encryption: iface.encryption.isEmpty ? "sae-mixed" : iface.encryption,
                    key: iface.key,
                    hidden: iface.hidden,
                    randomBssid: res.effectiveRandomBssid(for: iface)
                )
            } else {
                let supported = Set(mloResponse.res?.supportedMT3600BEBands ?? ["2g", "5g"])
                mloDraft = MLOFormDraft(
                    selectedBands: supported.isEmpty ? ["2g", "5g"] : supported,
                    randomBssid: mloResponse.res?.randomBssid ?? true
                )
            }
        } catch let error where Self.isMethodNotFoundError(error) || Self.isUnsupportedFeatureError(error) {
            mloResult = nil
            mloDraft = MLOFormDraft()
        } catch {
            // Preserve page load even if MLO query is unavailable.
        }
    }

    private func sleepPostSaveDelay() async {
        if postSaveRefreshDelay > .zero {
            try? await Task.sleep(for: postSaveRefreshDelay)
        }
    }

    static func isMethodNotFoundError(_ error: Error) -> Bool {
        switch error {
        case RPCError.rpcError(let code, _), RPCError.apiError(let code, _):
            return code == -32601
        default:
            return false
        }
    }

    static func isUnsupportedFeatureError(_ error: Error) -> Bool {
        switch error {
        case RPCError.rpcError(let code, _), RPCError.apiError(let code, _):
            return code == -4
        default:
            return false
        }
    }

    // MARK: - F2.6 EasyMesh Loading & Error Classification

    static func isMeshDisabledError(_ error: Error) -> Bool {
        switch error {
        case RPCError.apiError(let code, _), RPCError.rpcError(let code, _):
            return code == 20026001 || code == 20026007 || code == 20026012
        default:
            return false
        }
    }

    static func isMeshOperationInProgressError(_ error: Error) -> Bool {
        switch error {
        case RPCError.apiError(let code, _), RPCError.rpcError(let code, _):
            return code == 20026021
        default:
            return false
        }
    }

    var isMeshGracefullyDisabled: Bool {
        if let meshConfig {
            return !meshConfig.enabled
        }
        return meshDisabledErrorObserved && meshConnectionStatus == nil && meshTopologyRoot == nil
    }

    var flattenedTopologyNodes: [FlattenedMeshNode] {
        _ = meshTopologyRoot
        return cachedFlattenedTopologyNodes
    }

    var topologySonNodesCount: Int {
        _ = meshTopologyRoot
        return cachedSonNodesCount
    }

    var upgradeStatusByUpperMAC: [String: MeshUpgradeProgressItem] {
        _ = meshConnectionStatus
        return cachedUpgradeStatusByUpperMAC
    }

    func loadEasyMesh(systemStatusMode: Int? = nil) async {
        easyMeshLoadGeneration &+= 1
        let generation = easyMeshLoadGeneration
        isLoadingMesh = true
        meshErrorMessage = nil
        meshDisabledErrorObserved = false
        defer {
            if easyMeshLoadGeneration == generation {
                isLoadingMesh = false
            }
        }

        do {
            var config: MeshConfigResponse = try await rpcClient.call(
                module: "mesh",
                method: "get_config"
            )
            guard !Task.isCancelled, easyMeshLoadGeneration == generation else { return }
            var resolvedMode = systemStatusMode
            if resolvedMode == nil && config.mode.isEmpty {
                let sysStatus: SystemStatusResponse? = try? await rpcClient.call(
                    module: "system",
                    method: "get_status"
                )
                guard !Task.isCancelled, easyMeshLoadGeneration == generation else { return }
                resolvedMode = sysStatus?.system?.mode
            }
            if resolvedMode == RouterMode.agent.rawValue && config.mode.isEmpty {
                config = MeshConfigResponse(enabled: true, mode: MeshMode.agent.rawValue)
            }
            meshConfig = config
            selectedMeshMode = config.normalizedMode

            await refreshMeshLANStatus()
            guard !Task.isCancelled, easyMeshLoadGeneration == generation else { return }

            guard config.enabled else {
                meshConnectionStatus = nil
                meshTopologyRoot = nil
                meshFirmwareVersions = [:]
                return
            }

            await refreshEnabledMeshDetails()
        } catch let error where Self.isMeshDisabledError(error) {
            guard easyMeshLoadGeneration == generation else { return }
            meshDisabledErrorObserved = true
            meshConfig = nil
            meshConnectionStatus = nil
            meshTopologyRoot = nil
            meshFirmwareVersions = [:]
            meshErrorMessage = nil
        } catch {
            guard !error.isCancellationError, easyMeshLoadGeneration == generation else { return }
            meshErrorMessage = error.localizedDescription
        }
    }

    func refreshEnabledMeshDetails() async {
        enum MeshFetchResult<T: Sendable>: Sendable {
            case success(T)
            case failed(Error)
        }

        async let statusTask: MeshFetchResult<MeshConnectionStatusResponse> = {
            do {
                let status: MeshConnectionStatusResponse = try await rpcClient.call(
                    module: "mesh",
                    method: "get_connection_status"
                )
                return .success(status)
            } catch {
                return .failed(error)
            }
        }()

        async let topologyTask: MeshFetchResult<MeshTopologyNode> = {
            do {
                let topology: MeshTopologyNode = try await rpcClient.call(
                    module: "mesh",
                    method: "get_topology"
                )
                return .success(topology)
            } catch {
                return .failed(error)
            }
        }()

        async let fwTask: Void = queryFirmwareVersions(showToastOnError: false)

        let (statusResult, topologyResult, _) = await (statusTask, topologyTask, fwTask)

        switch statusResult {
        case .success(let status):
            if meshConnectionStatus != status {
                meshConnectionStatus = status
            }
        case .failed(let error):
            if Self.isMeshDisabledError(error) {
                meshDisabledErrorObserved = true
                meshConnectionStatus = nil
            }
        }

        switch topologyResult {
        case .success(let topology):
            if meshTopologyRoot != topology {
                meshTopologyRoot = topology
            }
        case .failed(let error):
            if Self.isMeshDisabledError(error) {
                meshDisabledErrorObserved = true
                meshTopologyRoot = nil
            }
        }
    }

    func refreshMeshLANStatus() async {
        do {
            let lan: MeshLANStatusResponse = try await rpcClient.call(
                module: "mesh",
                method: "get_lan_status"
            )
            meshLANStatus = lan
        } catch {
            // Optional diagnostic readout
        }
    }

    // MARK: - F2.6 EasyMesh Actions

    @discardableResult
    func saveMeshConfig(enabled: Bool, mode: MeshMode) async -> MeshSetConfigResponse? {
        isSavingMeshConfig = true
        defer { isSavingMeshConfig = false }

        do {
            let response: MeshSetConfigResponse = try await rpcClient.call(
                module: "mesh",
                method: "set_config",
                params: MeshSetConfigParams(enabled: enabled, mode: mode.rawValue),
                timeoutInterval: 15
            )
            lastMeshResetIP = response.ip
            meshConfig = MeshConfigResponse(enabled: enabled, mode: mode.rawValue)
            selectedMeshMode = mode

            if enabled {
                toastManager.showSuccess(L10n.Wireless.easymeshEnabled(mode.title))
                await loadEasyMesh()
            } else {
                meshConnectionStatus = nil
                meshTopologyRoot = nil
                meshFirmwareVersions = [:]
                if let ip = response.ip, !ip.isEmpty {
                    toastManager.showSuccess(L10n.Wireless.easymeshTurnedOffManagementIp(ip))
                } else {
                    toastManager.showSuccess(L10n.Wireless.easymeshTurnedOff)
                }
            }
            return response
        } catch let error where Self.isMeshOperationInProgressError(error) {
            toastManager.showInfo(L10n.Wireless.currentEasymeshOperationStillProgress)
            return nil
        } catch {
            toastManager.showError(error.localizedDescription)
            return nil
        }
    }

    func startTopologyOptimization() async -> Bool {
        guard !isRunningMeshAction else { return false }
        isRunningMeshAction = true
        defer { isRunningMeshAction = false }

        do {
            try await rpcClient.callVoid(
                module: "mesh",
                method: "start_topology_optimization"
            )
            toastManager.showSuccess(L10n.Wireless.easymeshTopologyOptimizationTriggered)
            await refreshEnabledMeshDetails()
            return true
        } catch let error where Self.isMeshOperationInProgressError(error) {
            toastManager.showInfo(L10n.Wireless.currentEasymeshOperationStillProgress)
            return false
        } catch let error where Self.isMeshDisabledError(error) {
            meshDisabledErrorObserved = true
            toastManager.showInfo(L10n.Wireless.easymeshDisabledTopologyOptimizationCannot)
            return false
        } catch {
            if !error.isCancellationError {
                toastManager.showError(error.localizedDescription)
            }
            return false
        }
    }

    func startOnboardingScan() {
        onboardingScanGeneration &+= 1
        let generation = onboardingScanGeneration
        onboardingScanBox.cancel()
        isScanningOnboarding = true
        onboardingErrorMessage = nil
        onboardingScanStatus = "scanning"
        onboardingScannedNodes = []
        let pollInterval = onboardingPollInterval
        let pollTimeout = onboardingPollTimeout
        let task = Task<Void, Never> { [weak self] in
            defer {
                if let self, generation == self.onboardingScanGeneration {
                    self.isScanningOnboarding = false
                }
            }
            do {
                guard let self, generation == self.onboardingScanGeneration, !Task.isCancelled else { return }
                let started = await self.triggerOnboardingScanStep(generation: generation)
                guard started else { return }
            }
            let deadline = ContinuousClock.now + pollTimeout
            while !Task.isCancelled {
                guard let self, generation == self.onboardingScanGeneration else { return }
                let shouldContinue = await self.pollOnboardingScanOnce(generation: generation, deadline: deadline)
                guard shouldContinue, !Task.isCancelled else { return }
                try? await Task.sleep(for: pollInterval)
            }
        }
        onboardingScanBox.setTask(task)
    }

    private func triggerOnboardingScanStep(generation: Int) async -> Bool {
        do {
            try await rpcClient.callVoid(
                module: "mesh",
                method: "trigger_onbd_scan"
            )
            return generation == onboardingScanGeneration && !Task.isCancelled
        } catch let error where Self.isMeshDisabledError(error) {
            guard generation == onboardingScanGeneration, !Task.isCancelled else { return false }
            meshDisabledErrorObserved = true
            onboardingScanStatus = "disabled"
            return false
        } catch {
            guard generation == onboardingScanGeneration, !Task.isCancelled, !error.isCancellationError else { return false }
            onboardingScanStatus = "failed"
            onboardingErrorMessage = error.localizedDescription
            toastManager.showError(error.localizedDescription)
            return false
        }
    }

    private func pollOnboardingScanOnce(generation: Int, deadline: ContinuousClock.Instant) async -> Bool {
        do {
            let status: MeshOnboardingScanStatusResponse = try await rpcClient.call(
                module: "mesh",
                method: "get_onbd_scan_status"
            )
            guard generation == onboardingScanGeneration, !Task.isCancelled else { return false }
            if onboardingScanStatus != status.status {
                onboardingScanStatus = status.status
            }
            if onboardingScannedNodes != status.nodes {
                onboardingScannedNodes = status.nodes
            }

            let normalized = status.status.lowercased()
            if normalized == "succ" || normalized == "failed" {
                if normalized == "failed" && status.nodes.isEmpty {
                    onboardingErrorMessage = L10n.Wireless.noAvailableMeshSubNodes
                }
                return false
            }
        } catch let error where Self.isMeshDisabledError(error) {
            guard generation == onboardingScanGeneration, !Task.isCancelled else { return false }
            meshDisabledErrorObserved = true
            onboardingScanStatus = "disabled"
            return false
        } catch {
            guard generation == onboardingScanGeneration, !Task.isCancelled, !error.isCancellationError else { return false }
            onboardingScanStatus = "failed"
            onboardingErrorMessage = error.localizedDescription
            return false
        }

        if ContinuousClock.now >= deadline {
            guard generation == onboardingScanGeneration, !Task.isCancelled else { return false }
            onboardingScanStatus = "timeout"
            onboardingErrorMessage = L10n.Wireless.scanningNearbyNodesTimedOut
            return false
        }
        return true
    }

    func cancelOnboardingScan() {
        onboardingScanGeneration &+= 1
        onboardingScanBox.cancel()
        isScanningOnboarding = false
    }

    func runOnboardingScanLoop() async {
        onboardingScanGeneration &+= 1
        let generation = onboardingScanGeneration
        await runOnboardingScanLoop(generation: generation)
    }

    private func runOnboardingScanLoop(generation: Int) async {
        guard generation == onboardingScanGeneration, !Task.isCancelled else { return }
        if !isScanningOnboarding { isScanningOnboarding = true }
        if onboardingErrorMessage != nil { onboardingErrorMessage = nil }
        if onboardingScanStatus != "scanning" { onboardingScanStatus = "scanning" }
        if !onboardingScannedNodes.isEmpty { onboardingScannedNodes = [] }
        defer {
            if generation == onboardingScanGeneration {
                isScanningOnboarding = false
            }
        }

        do {
            try await rpcClient.callVoid(
                module: "mesh",
                method: "trigger_onbd_scan"
            )
            guard generation == onboardingScanGeneration, !Task.isCancelled else { return }
        } catch let error where Self.isMeshDisabledError(error) {
            guard generation == onboardingScanGeneration, !Task.isCancelled else { return }
            meshDisabledErrorObserved = true
            onboardingScanStatus = "disabled"
            return
        } catch {
            guard generation == onboardingScanGeneration, !Task.isCancelled else { return }
            onboardingScanStatus = "failed"
            onboardingErrorMessage = error.localizedDescription
            toastManager.showError(error.localizedDescription)
            return
        }

        let deadline = ContinuousClock.now + onboardingPollTimeout
        while !Task.isCancelled && generation == onboardingScanGeneration {
            do {
                let status: MeshOnboardingScanStatusResponse = try await rpcClient.call(
                    module: "mesh",
                    method: "get_onbd_scan_status"
                )
                guard generation == onboardingScanGeneration, !Task.isCancelled else { return }
                if onboardingScanStatus != status.status {
                    onboardingScanStatus = status.status
                }
                if onboardingScannedNodes != status.nodes {
                    onboardingScannedNodes = status.nodes
                }

                let normalized = status.status.lowercased()
                if normalized == "succ" || normalized == "failed" {
                    if normalized == "failed" && status.nodes.isEmpty {
                        onboardingErrorMessage = L10n.Wireless.noAvailableMeshSubNodes
                    }
                    return
                }
            } catch let error where Self.isMeshDisabledError(error) {
                guard generation == onboardingScanGeneration, !Task.isCancelled else { return }
                meshDisabledErrorObserved = true
                onboardingScanStatus = "disabled"
                return
            } catch {
                guard generation == onboardingScanGeneration, !Task.isCancelled else { return }
                onboardingScanStatus = "failed"
                onboardingErrorMessage = error.localizedDescription
                return
            }

            if ContinuousClock.now >= deadline {
                guard generation == onboardingScanGeneration, !Task.isCancelled else { return }
                onboardingScanStatus = "timeout"
                onboardingErrorMessage = L10n.Wireless.scanningNearbyNodesTimedOut
                return
            }

            try? await Task.sleep(for: onboardingPollInterval)
        }
    }

    func addNodes(macs: [String]) async -> Bool {
        let cleaned = macs.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        guard !cleaned.isEmpty else {
            toastManager.showError(L10n.Wireless.selectLeastOneNodeAdd)
            return false
        }

        isAddingNodes = true
        defer { isAddingNodes = false }

        do {
            try await rpcClient.callVoid(
                module: "mesh",
                method: "add_nodes",
                params: MeshMacListParams(maclist: cleaned),
                timeoutInterval: 180
            )
            toastManager.showSuccess(L10n.Wireless.addedMeshNodes(cleaned.count))
            await loadEasyMesh()
            return true
        } catch {
            toastManager.showError(error.localizedDescription)
            return false
        }
    }

    func removeNodes(macs: [String]) async -> Bool {
        let cleaned = macs.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        guard !cleaned.isEmpty else { return false }

        guard !isRunningMeshAction else { return false }
        isRunningMeshAction = true
        defer { isRunningMeshAction = false }

        do {
            try await rpcClient.callVoid(
                module: "mesh",
                method: "remove_nodes",
                params: MeshMacListParams(maclist: cleaned),
                timeoutInterval: 30
            )
            toastManager.showSuccess(L10n.Wireless.selectedNodeRemoved)
            await loadEasyMesh()
            return true
        } catch {
            toastManager.showError(error.localizedDescription)
            return false
        }
    }

    func rebootNodes(macs: [String]) async -> Bool {
        let cleaned = macs.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        guard !cleaned.isEmpty else { return false }

        guard !isRunningMeshAction else { return false }
        isRunningMeshAction = true
        defer { isRunningMeshAction = false }

        do {
            try await rpcClient.callVoid(
                module: "mesh",
                method: "reboot_nodes",
                params: MeshMacListParams(maclist: cleaned)
            )
            toastManager.showSuccess(L10n.Wireless.rebootCommandSentToNode)
            await refreshEnabledMeshDetails()
            return true
        } catch {
            toastManager.showError(error.localizedDescription)
            return false
        }
    }

    func setNodeLED(mac: String, enabled: Bool) async -> Bool {
        guard !isRunningMeshAction else { return false }
        isRunningMeshAction = true
        defer { isRunningMeshAction = false }

        do {
            let params = MeshNodeOptParams(
                mac: mac,
                opts: [
                    MeshNodeOptFunction(
                        function: "set_led",
                        params: MeshNodeLEDParams(enabled: enabled)
                    )
                ]
            )
            try await rpcClient.callVoid(
                module: "mesh",
                method: "node_opt",
                params: params,
                timeoutInterval: 30
            )
            toastManager.showSuccess(enabled ? L10n.Wireless.nodeLedTurnedOn : L10n.Wireless.nodeLedTurnedOff)
            await refreshEnabledMeshDetails()
            return true
        } catch {
            toastManager.showError(error.localizedDescription)
            return false
        }
    }

    func setNodeName(mac: String, name: String) async -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let byteCount = trimmed.utf8.count
        guard (1...32).contains(byteCount) else {
            toastManager.showError(L10n.Wireless.nodeNameMust132(byteCount))
            return false
        }

        guard !isRunningMeshAction else { return false }
        isRunningMeshAction = true
        defer { isRunningMeshAction = false }

        do {
            try await rpcClient.callVoid(
                module: "mesh",
                method: "set_node_name",
                params: MeshSetNodeNameParams(mac: mac, nodeName: trimmed)
            )
            toastManager.showSuccess(L10n.Wireless.nodeNameUpdated)
            await refreshEnabledMeshDetails()
            return true
        } catch {
            toastManager.showError(error.localizedDescription)
            return false
        }
    }

    func queryFirmwareVersions(showToastOnError: Bool = true) async {
        do {
            let response: MeshFirmwareVersionsResponse = try await rpcClient.call(
                module: "mesh",
                method: "query_firmware_versions",
                timeoutInterval: 30
            )
            var map: [String: MeshFirmwareVersionItem] = [:]
            for item in response.versions {
                map[item.mac.uppercased()] = item
            }
            meshFirmwareVersions = map
        } catch {
            if showToastOnError {
                toastManager.showError(error.localizedDescription)
            }
        }
    }

    func upgradeNodeFirmware(mac: String) async -> Bool {
        guard !isRunningMeshAction else { return false }
        isRunningMeshAction = true
        defer { isRunningMeshAction = false }

        do {
            try await rpcClient.callVoid(
                module: "mesh",
                method: "upgrade_start_req",
                params: MeshUpgradeStartParams(mac: mac)
            )
            toastManager.showSuccess(L10n.Wireless.nodeFirmwareUpgradeStarted)
            await refreshEnabledMeshDetails()
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(error.localizedDescription)
            }
            return false
        }
    }
}
