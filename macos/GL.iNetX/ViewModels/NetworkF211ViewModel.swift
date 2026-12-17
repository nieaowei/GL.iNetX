import Foundation
import Observation

@MainActor
@Observable
final class NetworkF211ViewModel {
    struct TimingConfiguration: Sendable {
        var upnpPollInterval: Duration
        var edgeRouterPollInterval: Duration
        var speedtestPollInterval: Duration
        var ipv6PostSaveDelay: Duration
        var igmpSettleDelay: Duration
        var netAdvancedSettleDelay: Duration
        var networkQualityEnableDelay: Duration

        static let production = TimingConfiguration(
            upnpPollInterval: .seconds(5),
            edgeRouterPollInterval: .seconds(10),
            speedtestPollInterval: .seconds(1),
            ipv6PostSaveDelay: .seconds(10),
            igmpSettleDelay: .seconds(15),
            netAdvancedSettleDelay: .seconds(2),
            networkQualityEnableDelay: .seconds(3)
        )
    }

    typealias WebSocketTopicSubscriber = @Sendable (String) async throws -> AsyncThrowingStream<Data, Error>

    let rpcClient: RPCClient
    let toastManager: ToastManager
    private let timing: TimingConfiguration
    private let webSocketSubscriber: WebSocketTopicSubscriber

    // MARK: - Shared Status

    var systemStatus: NetworkSystemStatusResponse?

    // MARK: - F2.11.1 UPnP State

    var upnpConfig: NetworkUPnPConfig = NetworkUPnPConfig()
    var upnpMappings: [NetworkUPnPMappingItem] = []
    var isLoadingUPnP: Bool = false
    var isRefreshingUPnP: Bool = false
    var hasLoadedUPnP: Bool = false
    var upnpErrorMessage: String?
    var isSavingUPnP: Bool = false
    var isDeletingUPnPMapping: Bool = false

    // MARK: - F2.11.2 IPv6 State

    var ipv6Config: NetworkIPv6Config = NetworkIPv6Config()
    var isLoadingIPv6: Bool = false
    var isRefreshingIPv6: Bool = false
    var hasLoadedIPv6: Bool = false
    var ipv6ErrorMessage: String?
    var isSavingIPv6: Bool = false
    var isReloadingIPv6: Bool = false

    // MARK: - F2.11.3 IGMP State

    var igmpConfig: NetworkIGMPConfig = NetworkIGMPConfig()
    var isLoadingIGMP: Bool = false
    var isRefreshingIGMP: Bool = false
    var hasLoadedIGMP: Bool = false
    var igmpErrorMessage: String?
    var isSavingIGMP: Bool = false
    var isSettlingIGMP: Bool = false

    // MARK: - F2.11.4 EdgeRouter State

    var edgeRouterConfig: NetworkEdgeRouterConfig = NetworkEdgeRouterConfig()
    var edgeRouterStatus: NetworkEdgeRouterStatus = NetworkEdgeRouterStatus()
    var isLoadingEdgeRouter: Bool = false
    var isRefreshingEdgeRouter: Bool = false
    var hasLoadedEdgeRouter: Bool = false
    var edgeRouterErrorMessage: String?
    var isSavingEdgeRouter: Bool = false

    // MARK: - F2.11.5 NAT Acceleration State

    var netNATConfig: NetworkNetNATConfig = NetworkNetNATConfig()
    var isLoadingNetNAT: Bool = false
    var isRefreshingNetNAT: Bool = false
    var hasLoadedNetNAT: Bool = false
    var netNATErrorMessage: String?
    var isSavingNetNAT: Bool = false

    // MARK: - F2.11.6 NAT & SIP ALG State

    var netAdvanceConfig: NetworkAdvanceConfig = NetworkAdvanceConfig()
    var isLoadingNetAdvanced: Bool = false
    var isRefreshingNetAdvanced: Bool = false
    var hasLoadedNetAdvanced: Bool = false
    var netAdvancedErrorMessage: String?
    var isSavingNetAdvanced: Bool = false
    var isSettlingNetAdvanced: Bool = false

    // MARK: - F2.11.7 QoS & Speedtest State

    var qosConfig: NetworkQoSConfig = NetworkQoSConfig()
    var dpiStats: DPIStatsResponse?
    var availableClients: [ClientInfo] = []
    var availableSubnets: [NetworkVLANSubnet] = []
    var isLoadingQoS: Bool = false
    var isRefreshingQoS: Bool = false
    var hasLoadedQoS: Bool = false
    var qosErrorMessage: String?
    var isActivatingDPI: Bool = false
    var isSavingQoS: Bool = false

    var isRunningSpeedtest: Bool = false
    var speedtestProgress: Int = 0
    var lastSpeedtestResult: NetworkSpeedtestStatusResponse?

    // MARK: - F2.11.8 SQM State

    var sqmConfig: NetworkSQMConfig = NetworkSQMConfig()
    var isLoadingSQM: Bool = false
    var isRefreshingSQM: Bool = false
    var hasLoadedSQM: Bool = false
    var sqmErrorMessage: String?
    var isSavingSQM: Bool = false
    var isResettingSQM: Bool = false

    // MARK: - F2.11.9 Network Quality State

    var networkQualityConfig: NetworkQualityConfig = NetworkQualityConfig()
    var networkQualityStatus: NetworkQualityStatusPayload?
    var isNetworkQualitySubscribed: Bool = false
    var networkQualityStreamErrorMessage: String?
    var isLoadingNetworkQuality: Bool = false
    var isRefreshingNetworkQuality: Bool = false
    var hasLoadedNetworkQuality: Bool = false
    var networkQualityErrorMessage: String?
    var isSavingNetworkQuality: Bool = false
    var isTriggeringQualitySpeedtest: Bool = false

    // MARK: - Per-Domain Generation Guards & Polling Tasks

    @ObservationIgnored private var upnpLoadGeneration: Int = 0
    @ObservationIgnored private var ipv6LoadGeneration: Int = 0
    @ObservationIgnored private var igmpLoadGeneration: Int = 0
    @ObservationIgnored private var edgeRouterLoadGeneration: Int = 0
    @ObservationIgnored private var netNATLoadGeneration: Int = 0
    @ObservationIgnored private var netAdvancedLoadGeneration: Int = 0
    @ObservationIgnored private var qosLoadGeneration: Int = 0
    @ObservationIgnored private var sqmLoadGeneration: Int = 0
    @ObservationIgnored private var networkQualityLoadGeneration: Int = 0
    @ObservationIgnored private var isUPnPPollingAllowed: Bool = true
    @ObservationIgnored private var isEdgeRouterPollingAllowed: Bool = true
    @ObservationIgnored private var isNetworkQualityViewActive: Bool = false

    @ObservationIgnored private let upnpPollBox = PollingTaskBox()
    @ObservationIgnored private let edgeRouterPollBox = PollingTaskBox()
    @ObservationIgnored private let speedtestPollBox = PollingTaskBox()
    @ObservationIgnored private let networkQualityStreamBox = PollingTaskBox()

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

    deinit {
        upnpPollBox.cancel()
        edgeRouterPollBox.cancel()
        speedtestPollBox.cancel()
        networkQualityStreamBox.cancel()
    }

    // MARK: - Shared Capability & Mutual-Exclusion Helpers

    var isRouterMode: Bool {
        systemStatus?.isRouterMode ?? true
    }

    var isTapS2sActive: Bool {
        systemStatus?.isTapS2sActive ?? false
    }

    var isNetworkOnline: Bool {
        systemStatus?.isNetworkOnline ?? false
    }

    var isTimeSynced: Bool {
        systemStatus?.isTimeSynced ?? false
    }

    var isDPIActivated: Bool {
        systemStatus?.isDPIActivated ?? false
    }

    /// `system.get_status.system.prio_enabled` == QoS active (blocks SQM).
    var isQoSActive: Bool {
        systemStatus?.qosEnable ?? false
    }

    /// `system.get_status.system.qos_enabled` == Client Speed Limit active (blocks NetNAT / warns QoS & SQM).
    var isSpeedLimitActive: Bool {
        systemStatus?.speedLimitEnabled ?? false
    }

    var isSQMActive: Bool {
        systemStatus?.sqmEnabled ?? false
    }

    var isNetNATActive: Bool {
        systemStatus?.netnatEnabled ?? false
    }

    private func refreshSystemStatusSilently() async -> NetworkSystemStatusResponse? {
        if let status: NetworkSystemStatusResponse = try? await rpcClient.call(
            module: "system",
            method: "get_status"
        ) {
            self.systemStatus = status
            return status
        }
        return nil
    }

    // MARK: - F2.11.1 UPnP (`upnp.*`)

    func loadUPnPData(systemInfo _: SystemInfoResponse? = nil, isBackgroundRefresh: Bool = false) async {
        isUPnPPollingAllowed = true
        upnpLoadGeneration &+= 1
        let loadGeneration = upnpLoadGeneration

        if isBackgroundRefresh {
            isRefreshingUPnP = true
        } else {
            if !hasLoadedUPnP {
                isLoadingUPnP = true
            }
            upnpErrorMessage = nil
        }

        defer {
            if upnpLoadGeneration == loadGeneration {
                isLoadingUPnP = false
                isRefreshingUPnP = false
            }
        }

        do {
            let statusResp = await refreshSystemStatusSilently()
            guard !Task.isCancelled, upnpLoadGeneration == loadGeneration else { return }
            if let statusResp {
                self.systemStatus = statusResp
            }

            let configResp: NetworkUPnPConfig = try await rpcClient.call(
                module: "upnp",
                method: "get_config",
                timeoutInterval: 30
            )
            guard !Task.isCancelled, upnpLoadGeneration == loadGeneration else { return }
            self.upnpConfig = configResp

            if configResp.enabled {
                let mappingResp: NetworkUPnPMappingListResponse = try await rpcClient.call(
                    module: "upnp",
                    method: "get_mapping_list",
                    timeoutInterval: 30
                )
                guard !Task.isCancelled, upnpLoadGeneration == loadGeneration else { return }
                self.upnpMappings = mappingResp.mappings
                startUPnPMappingPolling()
            } else {
                self.upnpMappings = []
                upnpPollBox.cancel()
            }

            self.hasLoadedUPnP = true
            self.upnpErrorMessage = nil
        } catch {
            guard !error.isCancellationError,
                  upnpLoadGeneration == loadGeneration
            else {
                return
            }
            let message = error.localizedDescription
            self.upnpErrorMessage = message
            if isBackgroundRefresh || hasLoadedUPnP {
                toastManager.showError(L10n.Network.Mode.failedToLoadUpnpConfiguration(message))
            }
        }
    }

    @discardableResult
    func saveUPnPConfig(enabled: Bool) async -> Bool {
        guard !isSavingUPnP else { return false }
        isSavingUPnP = true
        defer { isSavingUPnP = false }
        let capturedGeneration = upnpLoadGeneration

        do {
            let params = NetworkUPnPSetConfigParams(enabled: enabled, policyMode: "all", rules: [])
            try await rpcClient.callVoid(
                module: "upnp",
                method: "set_config",
                params: params,
                timeoutInterval: 30
            )
            self.upnpConfig = NetworkUPnPConfig(enabled: enabled, policyMode: "all", rules: [])
            if enabled {
                await refreshUPnPMappingsOnce()
                if isUPnPPollingAllowed && upnpLoadGeneration == capturedGeneration && !Task.isCancelled {
                    startUPnPMappingPolling()
                }
            } else {
                self.upnpMappings = []
                upnpPollBox.cancel()
            }
            toastManager.showSuccess(enabled ? L10n.Network.Mode.upnpTurnedOn : L10n.Network.Mode.upnpTurnedOff)
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Network.Mode.failedToSaveUpnpSettings(error.localizedDescription))
            }
            return false
        }
    }

    @discardableResult
    func deleteUPnPMapping(_ mapping: NetworkUPnPMappingItem) async -> Bool {
        isDeletingUPnPMapping = true
        defer { isDeletingUPnPMapping = false }

        do {
            let params = NetworkUPnPDeleteMappingParams(
                protocolName: mapping.protocolName,
                externalPort: mapping.externalPort
            )
            try await rpcClient.callVoid(
                module: "upnp",
                method: "delete_mapping",
                params: params,
                timeoutInterval: 30
            )
            toastManager.showSuccess(L10n.Network.Mode.deletedUpnpMapping(mapping.protocolName, mapping.externalPort))
            await refreshUPnPMappingsOnce()
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Network.Mode.failedToDeleteUpnpMapping(error.localizedDescription))
            }
            return false
        }
    }

    func refreshUPnPMappingsOnce() async {
        guard upnpConfig.enabled else { return }
        if let resp: NetworkUPnPMappingListResponse = try? await rpcClient.call(
            module: "upnp",
            method: "get_mapping_list",
            timeoutInterval: 30
        ) {
            self.upnpMappings = resp.mappings
        }
    }

    func startUPnPMappingPolling() {
        guard upnpConfig.enabled else {
            stopUPnPMappingPolling()
            return
        }
        let interval = timing.upnpPollInterval
        let generation = upnpPollBox.nextGeneration()
        let task = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                guard !Task.isCancelled, let self, self.upnpPollBox.isCurrent(generation) else { return }
                guard self.upnpConfig.enabled else {
                    self.stopUPnPMappingPolling()
                    return
                }
                if let resp: NetworkUPnPMappingListResponse = try? await self.rpcClient.call(
                    module: "upnp",
                    method: "get_mapping_list",
                    timeoutInterval: 30
                ) {
                    guard !Task.isCancelled, self.upnpPollBox.isCurrent(generation) else { return }
                    if self.upnpMappings != resp.mappings {
                        self.upnpMappings = resp.mappings
                    }
                }
            }
        }
        upnpPollBox.setTask(task)
    }

    func stopUPnPMappingPolling() {
        isUPnPPollingAllowed = false
        upnpLoadGeneration &+= 1
        upnpPollBox.cancel()
    }

    // MARK: - F2.11.2 IPv6 (`ipv6.*`)

    func loadIPv6Data(systemInfo _: SystemInfoResponse? = nil, isBackgroundRefresh: Bool = false) async {
        ipv6LoadGeneration &+= 1
        let loadGeneration = ipv6LoadGeneration

        if isBackgroundRefresh {
            isRefreshingIPv6 = true
        } else {
            if !hasLoadedIPv6 {
                isLoadingIPv6 = true
            }
            ipv6ErrorMessage = nil
        }

        defer {
            if ipv6LoadGeneration == loadGeneration {
                isLoadingIPv6 = false
                isRefreshingIPv6 = false
            }
        }

        do {
            _ = await refreshSystemStatusSilently()
            guard !Task.isCancelled, ipv6LoadGeneration == loadGeneration else { return }

            let cfg: NetworkIPv6Config = try await rpcClient.call(
                module: "ipv6",
                method: "get_ipv6",
                timeoutInterval: 30
            )
            guard !Task.isCancelled, ipv6LoadGeneration == loadGeneration else { return }
            self.ipv6Config = cfg
            self.hasLoadedIPv6 = true
            self.ipv6ErrorMessage = nil
        } catch {
            guard !error.isCancellationError,
                  ipv6LoadGeneration == loadGeneration
            else {
                return
            }
            let message = error.localizedDescription
            self.ipv6ErrorMessage = message
            if isBackgroundRefresh || hasLoadedIPv6 {
                toastManager.showError(L10n.Network.Mode.failedToLoadIpv6Configuration(message))
            }
        }
    }

    @discardableResult
    func saveIPv6Config(_ params: NetworkIPv6SetParams) async -> Bool {
        if let validationError = NetworkF211Validation.validateIPv6(
            enable: params.enable,
            lanMode: params.lanMode,
            lanDNSMode: params.lanDNSMode,
            lanIP: params.lanIP ?? "",
            lanDNS1: params.lanDNS1 ?? "",
            lanDNS2: params.lanDNS2 ?? ""
        ) {
            toastManager.showError(validationError)
            return false
        }

        isSavingIPv6 = true
        defer { isSavingIPv6 = false }

        do {
            try await rpcClient.callVoid(
                module: "ipv6",
                method: "set_ipv6",
                params: params,
                timeoutInterval: 30
            )
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Network.Mode.failedToSaveIpv6Settings(error.localizedDescription))
            }
            return false
        }

        isReloadingIPv6 = true
        defer { isReloadingIPv6 = false }

        try? await Task.sleep(for: timing.ipv6PostSaveDelay)
        guard !Task.isCancelled else { return false }

        // Retry `ipv6.get_ipv6` up to 3 times while network stack restarts
        var refreshed: NetworkIPv6Config?
        for attempt in 0..<3 {
            if let cfg: NetworkIPv6Config = try? await rpcClient.call(
                module: "ipv6",
                method: "get_ipv6",
                timeoutInterval: 30
            ) {
                refreshed = cfg
                break
            }
            if attempt < 2 {
                try? await Task.sleep(for: .milliseconds(500))
                if Task.isCancelled { return false }
            }
        }
        if let refreshed {
            self.ipv6Config = refreshed
        }
        _ = await refreshSystemStatusSilently()
        toastManager.showSuccess(L10n.Network.Mode.ipv6SettingsApplied)
        return true
    }

    // MARK: - F2.11.3 IGMP Snooping (`igmp.*`)

    func loadIGMPData(systemInfo _: SystemInfoResponse? = nil, isBackgroundRefresh: Bool = false) async {
        igmpLoadGeneration &+= 1
        let loadGeneration = igmpLoadGeneration

        if isBackgroundRefresh {
            isRefreshingIGMP = true
        } else {
            if !hasLoadedIGMP {
                isLoadingIGMP = true
            }
            igmpErrorMessage = nil
        }

        defer {
            if igmpLoadGeneration == loadGeneration {
                isLoadingIGMP = false
                isRefreshingIGMP = false
            }
        }

        do {
            _ = await refreshSystemStatusSilently()
            guard !Task.isCancelled, igmpLoadGeneration == loadGeneration else { return }

            let cfg: NetworkIGMPConfig = try await rpcClient.call(
                module: "igmp",
                method: "get_config"
            )
            guard !Task.isCancelled, igmpLoadGeneration == loadGeneration else { return }
            self.igmpConfig = cfg
            self.hasLoadedIGMP = true
            self.igmpErrorMessage = nil
        } catch {
            guard !error.isCancellationError,
                  igmpLoadGeneration == loadGeneration
            else {
                return
            }
            let message = error.localizedDescription
            self.igmpErrorMessage = message
            if isBackgroundRefresh || hasLoadedIGMP {
                toastManager.showError(L10n.Network.Mode.failedToLoadIgmpConfiguration(message))
            }
        }
    }

    @discardableResult
    func saveIGMPConfig(enable: Bool, version: Int) async -> Bool {
        let clampedVersion = (1...3).contains(version) ? version : 3
        guard !isSavingIGMP else { return false }
        isSavingIGMP = true
        defer { isSavingIGMP = false }

        do {
            try await rpcClient.callVoid(
                module: "igmp",
                method: "set_config",
                params: NetworkIGMPSetConfigParams(enable: enable, version: clampedVersion),
                timeoutInterval: 30
            )
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Network.Mode.failedToSaveIgmpSettings(error.localizedDescription))
            }
            return false
        }

        isSettlingIGMP = true
        defer { isSettlingIGMP = false }

        try? await Task.sleep(for: timing.igmpSettleDelay)
        guard !Task.isCancelled else { return false }

        if let refreshed: NetworkIGMPConfig = try? await rpcClient.call(
            module: "igmp",
            method: "get_config"
        ) {
            self.igmpConfig = refreshed
        } else {
            self.igmpConfig = NetworkIGMPConfig(enable: enable, version: clampedVersion)
        }
        toastManager.showSuccess(L10n.Network.Mode.igmpSnoopingSettingsApplied)
        return true
    }

    // MARK: - F2.11.4 EdgeRouter (`edgerouter.*`)

    func loadEdgeRouterData(systemInfo _: SystemInfoResponse? = nil, isBackgroundRefresh: Bool = false) async {
        isEdgeRouterPollingAllowed = true
        edgeRouterLoadGeneration &+= 1
        let loadGeneration = edgeRouterLoadGeneration

        if isBackgroundRefresh {
            isRefreshingEdgeRouter = true
        } else {
            if !hasLoadedEdgeRouter {
                isLoadingEdgeRouter = true
            }
            edgeRouterErrorMessage = nil
        }

        defer {
            if edgeRouterLoadGeneration == loadGeneration {
                isLoadingEdgeRouter = false
                isRefreshingEdgeRouter = false
            }
        }

        do {
            _ = await refreshSystemStatusSilently()
            guard !Task.isCancelled, edgeRouterLoadGeneration == loadGeneration else { return }

            let cfg: NetworkEdgeRouterConfig = try await rpcClient.call(
                module: "edgerouter",
                method: "get_config"
            )
            guard !Task.isCancelled, edgeRouterLoadGeneration == loadGeneration else { return }
            self.edgeRouterConfig = cfg

            if cfg.enable {
                if let st: NetworkEdgeRouterStatus = try? await rpcClient.call(
                    module: "edgerouter",
                    method: "get_status"
                ) {
                    guard !Task.isCancelled, edgeRouterLoadGeneration == loadGeneration else { return }
                    self.edgeRouterStatus = st
                }
                startEdgeRouterStatusPolling()
            } else {
                self.edgeRouterStatus = NetworkEdgeRouterStatus(detected: -1)
                edgeRouterPollBox.cancel()
            }

            self.hasLoadedEdgeRouter = true
            self.edgeRouterErrorMessage = nil
        } catch {
            guard !error.isCancellationError,
                  edgeRouterLoadGeneration == loadGeneration
            else {
                return
            }
            let message = error.localizedDescription
            self.edgeRouterErrorMessage = message
            if isBackgroundRefresh || hasLoadedEdgeRouter {
                toastManager.showError(L10n.Network.Mode.failedLoadDropinGatewaySettings(message))
            }
        }
    }

    @discardableResult
    func saveEdgeRouterConfig(_ params: NetworkEdgeRouterSetConfigParams) async -> Bool {
        if params.enable {
            let dns1 = params.dns?.first ?? ""
            let dns2 = (params.dns?.count ?? 0) > 1 ? (params.dns?[1] ?? "") : ""
            if let validationError = NetworkF211Validation.validateEdgeRouter(
                enable: true,
                ip: params.ip ?? "",
                netmask: params.netmask ?? "",
                gateway: params.gateway ?? "",
                dns1: dns1,
                dns2: dns2
            ) {
                toastManager.showError(validationError)
                return false
            }
        }

        guard !isSavingEdgeRouter else { return false }
        isSavingEdgeRouter = true
        defer { isSavingEdgeRouter = false }

        do {
            try await rpcClient.callVoid(
                module: "edgerouter",
                method: "set_config",
                params: params,
                timeoutInterval: 30
            )
            toastManager.showSuccess(params.enable ? L10n.Network.Mode.dropinGatewaySettingsSaved : L10n.Network.Mode.dropinGatewayModeTurnedOff)
            await loadEdgeRouterData(systemInfo: nil, isBackgroundRefresh: true)
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Network.Mode.failedSaveBypassRouterSettings(error.localizedDescription))
            }
            return false
        }
    }

    func refreshEdgeRouterStatusOnce() async {
        if let st: NetworkEdgeRouterStatus = try? await rpcClient.call(
            module: "edgerouter",
            method: "get_status"
        ) {
            self.edgeRouterStatus = st
        }
    }

    func startEdgeRouterStatusPolling() {
        let interval = timing.edgeRouterPollInterval
        let generation = edgeRouterPollBox.nextGeneration()
        let task = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                guard !Task.isCancelled, let self, self.edgeRouterPollBox.isCurrent(generation) else { return }
                if let st: NetworkEdgeRouterStatus = try? await self.rpcClient.call(
                    module: "edgerouter",
                    method: "get_status"
                ) {
                    guard !Task.isCancelled, self.edgeRouterPollBox.isCurrent(generation) else { return }
                    if self.edgeRouterStatus != st {
                        self.edgeRouterStatus = st
                    }
                }
            }
        }
        edgeRouterPollBox.setTask(task)
    }

    func stopEdgeRouterStatusPolling() {
        isEdgeRouterPollingAllowed = false
        edgeRouterLoadGeneration &+= 1
        edgeRouterPollBox.cancel()
    }

    // MARK: - F2.11.5 NAT Acceleration (`network.get_netnat_config` / `set_netnat_config`)

    func loadNetNATData(systemInfo _: SystemInfoResponse? = nil, isBackgroundRefresh: Bool = false) async {
        netNATLoadGeneration &+= 1
        let loadGeneration = netNATLoadGeneration

        if isBackgroundRefresh {
            isRefreshingNetNAT = true
        } else {
            if !hasLoadedNetNAT {
                isLoadingNetNAT = true
            }
            netNATErrorMessage = nil
        }

        defer {
            if netNATLoadGeneration == loadGeneration {
                isLoadingNetNAT = false
                isRefreshingNetNAT = false
            }
        }

        do {
            _ = await refreshSystemStatusSilently()
            guard !Task.isCancelled, netNATLoadGeneration == loadGeneration else { return }

            let cfg: NetworkNetNATConfig = try await rpcClient.call(
                module: "network",
                method: "get_netnat_config"
            )
            guard !Task.isCancelled, netNATLoadGeneration == loadGeneration else { return }
            self.netNATConfig = cfg
            self.hasLoadedNetNAT = true
            self.netNATErrorMessage = nil
        } catch {
            guard !error.isCancellationError,
                  netNATLoadGeneration == loadGeneration
            else {
                return
            }
            let message = error.localizedDescription
            self.netNATErrorMessage = message
            if isBackgroundRefresh || hasLoadedNetNAT {
                toastManager.showError(L10n.Network.Mode.failedLoadNetworkAccelerationSettings(message))
            }
        }
    }

    @discardableResult
    func saveNetNATConfig(enable: Bool, actype: Int, wifiReload: Bool) async -> Bool {
        if enable && netNATConfig.hasAnyConflictingFeatureEnabled(systemStatus: systemStatus) {
            let conflicts = netNATConfig.activeConflictDescriptions(systemStatus: systemStatus).joined(separator: L10n.Common.listSeparator)
            toastManager.showError(L10n.Network.Mode.conflictingFeatureActiveDisableBefore(conflicts))
            return false
        }

        guard !isSavingNetNAT else { return false }
        isSavingNetNAT = true
        defer { isSavingNetNAT = false }

        do {
            try await rpcClient.callVoid(
                module: "network",
                method: "set_netnat_config",
                params: NetworkSetNetNATConfigParams(
                    enable: enable,
                    actype: actype,
                    wifiReload: wifiReload
                ),
                timeoutInterval: 30
            )
            toastManager.showSuccess(L10n.Network.Mode.networkAccelerationSettingsApplied)
            await loadNetNATData(systemInfo: nil, isBackgroundRefresh: true)
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(NetworkF211ErrorMapper.mapNetNATError(error))
            }
            return false
        }
    }

    // MARK: - F2.11.6 NAT & SIP ALG (`network.get_advance_config` / `set_advance_config`)

    func loadNetAdvancedData(systemInfo _: SystemInfoResponse? = nil, isBackgroundRefresh: Bool = false) async {
        netAdvancedLoadGeneration &+= 1
        let loadGeneration = netAdvancedLoadGeneration

        if isBackgroundRefresh {
            isRefreshingNetAdvanced = true
        } else {
            if !hasLoadedNetAdvanced {
                isLoadingNetAdvanced = true
            }
            netAdvancedErrorMessage = nil
        }

        defer {
            if netAdvancedLoadGeneration == loadGeneration {
                isLoadingNetAdvanced = false
                isRefreshingNetAdvanced = false
            }
        }

        do {
            _ = await refreshSystemStatusSilently()
            guard !Task.isCancelled, netAdvancedLoadGeneration == loadGeneration else { return }

            let cfg: NetworkAdvanceConfig = try await rpcClient.call(
                module: "network",
                method: "get_advance_config"
            )
            guard !Task.isCancelled, netAdvancedLoadGeneration == loadGeneration else { return }
            self.netAdvanceConfig = cfg
            self.hasLoadedNetAdvanced = true
            self.netAdvancedErrorMessage = nil
        } catch {
            guard !error.isCancellationError,
                  netAdvancedLoadGeneration == loadGeneration
            else {
                return
            }
            let message = error.localizedDescription
            self.netAdvancedErrorMessage = message
            if isBackgroundRefresh || hasLoadedNetAdvanced {
                toastManager.showError(L10n.Network.Mode.failedLoadNatSipAlg(message))
            }
        }
    }

    @discardableResult
    func saveNetAdvancedConfig(natEnable: Bool, sipEnable: Bool) async -> Bool {
        guard !isSavingNetAdvanced else { return false }
        isSavingNetAdvanced = true
        defer { isSavingNetAdvanced = false }

        do {
            try await rpcClient.callVoid(
                module: "network",
                method: "set_advance_config",
                params: NetworkSetAdvanceConfigParams(
                    natEnable: natEnable ? 1 : 0,
                    sipEnable: sipEnable ? 1 : 0
                ),
                timeoutInterval: 30
            )
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Network.Mode.failedToSaveNatSettings(error.localizedDescription))
            }
            return false
        }

        isSettlingNetAdvanced = true
        defer { isSettlingNetAdvanced = false }

        try? await Task.sleep(for: timing.netAdvancedSettleDelay)
        guard !Task.isCancelled else { return false }

        if let refreshed: NetworkAdvanceConfig = try? await rpcClient.call(
            module: "network",
            method: "get_advance_config"
        ) {
            self.netAdvanceConfig = refreshed
        } else {
            self.netAdvanceConfig = NetworkAdvanceConfig(
                natEnable: natEnable ? 1 : 0,
                sipEnable: sipEnable ? 1 : 0
            )
        }
        toastManager.showSuccess(L10n.Network.Mode.natSipAlgSettingsApplied)
        return true
    }

    // MARK: - F2.11.7 QoS & Speedtest (`dpi.*`, `speedtest.*`)

    func loadQoSData(systemInfo _: SystemInfoResponse? = nil, isBackgroundRefresh: Bool = false) async {
        qosLoadGeneration &+= 1
        let loadGeneration = qosLoadGeneration

        if isBackgroundRefresh {
            isRefreshingQoS = true
        } else {
            if !hasLoadedQoS {
                isLoadingQoS = true
            }
            qosErrorMessage = nil
        }

        defer {
            if qosLoadGeneration == loadGeneration {
                isLoadingQoS = false
                isRefreshingQoS = false
            }
        }

        do {
            let statusResp: NetworkSystemStatusResponse = try await rpcClient.call(
                module: "system",
                method: "get_status"
            )
            guard !Task.isCancelled, qosLoadGeneration == loadGeneration else { return }
            self.systemStatus = statusResp

            guard statusResp.isDPIActivated, !statusResp.sqmEnabled else {
                self.hasLoadedQoS = true
                self.qosErrorMessage = nil
                return
            }

            async let qosTask: NetworkQoSConfig = rpcClient.call(
                module: "dpi",
                method: "get_qos"
            )
            async let statsTask: DPIStatsResponse? = try? rpcClient.call(
                module: "dpi",
                method: "get_dpi_stats"
            )
            async let clientsTask: ClientsListResponse? = try? rpcClient.call(
                module: "clients",
                method: "get_list"
            )
            async let subnetsTask: NetworkVLANSubnetsResponse? = try? rpcClient.call(
                module: "vlan_subnet",
                method: "get_subnets"
            )

            let qosResp = try await qosTask
            let (statsResp, clientsResp, subnetsResp) = await (statsTask, clientsTask, subnetsTask)
            guard !Task.isCancelled, qosLoadGeneration == loadGeneration else { return }

            self.qosConfig = qosResp
            if let statsResp {
                self.dpiStats = statsResp
            }
            if let clientsResp {
                self.availableClients = clientsResp.clients
            }
            if let subnetsResp {
                self.availableSubnets = subnetsResp.subnets
            }

            self.hasLoadedQoS = true
            self.qosErrorMessage = nil
        } catch {
            guard !error.isCancellationError,
                  qosLoadGeneration == loadGeneration
            else {
                return
            }
            let message = error.localizedDescription
            self.qosErrorMessage = message
            if isBackgroundRefresh || hasLoadedQoS {
                toastManager.showError(L10n.Network.Mode.failedToLoadQosConfiguration(message))
            }
        }
    }

    @discardableResult
    func activateDPIForQoS() async -> Bool {
        isActivatingDPI = true
        defer { isActivatingDPI = false }

        do {
            let params = DPIEnableBaseServiceParams(
                enable: true,
                service: DPIServiceType.qos.rawValue
            )
            let response: DPIEnableBaseServiceResponse = try await rpcClient.call(
                module: "dpi",
                method: "enable_dpi_base_service",
                params: params,
                timeoutInterval: 60
            )
            if response.status.value != 0 {
                toastManager.showError(NetworkF211ErrorMapper.mapDPIEnableStatus(response.status.value))
                return false
            }
            toastManager.showSuccess(L10n.Network.Mode.dpiBaseServiceEnabled)
            await loadQoSData(systemInfo: nil, isBackgroundRefresh: true)
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Common.failedEnableDpiBaseService(error.localizedDescription))
            }
            return false
        }
    }

    @discardableResult
    func saveQoSConfig(_ params: NetworkSetQoSParams) async -> Bool {
        if let validationError = NetworkF211Validation.validateQoSSave(
            enable: params.enable,
            uploadRaw: params.upload.stringValue,
            downloadRaw: params.download.stringValue,
            macs: params.macs,
            advancedRules: params.advancedRules
        ) {
            toastManager.showError(validationError)
            return false
        }

        guard !isSavingQoS else { return false }
        isSavingQoS = true
        defer { isSavingQoS = false }

        do {
            try await rpcClient.callVoid(
                module: "dpi",
                method: "set_qos",
                params: params,
                timeoutInterval: 30
            )
            toastManager.showSuccess(L10n.Network.Mode.qosSettingsSaved)
            await loadQoSData(systemInfo: nil, isBackgroundRefresh: true)
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Network.Mode.failedToSaveQosSettings(error.localizedDescription))
            }
            return false
        }
    }

    // MARK: - Speedtest (`speedtest.start`, `speedtest.get_status`)

    func runSpeedtest() async -> (uploadMbps: Int, downloadMbps: Int)? {
        speedtestPollBox.cancel()
        let generation = speedtestPollBox.nextGeneration()
        isRunningSpeedtest = true
        speedtestProgress = 0
        lastSpeedtestResult = nil

        defer {
            if speedtestPollBox.isCurrent(generation) {
                isRunningSpeedtest = false
            }
        }

        do {
            try await rpcClient.callVoid(
                module: "speedtest",
                method: "start",
                params: NetworkSpeedtestStartParams(mode: "all"),
                timeoutInterval: 30
            )
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Network.Mode.failedToStartSpeedTest(error.localizedDescription))
            }
            return nil
        }

        for _ in 0..<20 {
            if Task.isCancelled || !speedtestPollBox.isCurrent(generation) {
                return nil
            }
            try? await Task.sleep(for: timing.speedtestPollInterval)
            if Task.isCancelled || !speedtestPollBox.isCurrent(generation) {
                return nil
            }

            do {
                let status: NetworkSpeedtestStatusResponse = try await rpcClient.call(
                    module: "speedtest",
                    method: "get_status",
                    timeoutInterval: 15
                )
                guard !Task.isCancelled, speedtestPollBox.isCurrent(generation) else { return nil }
                self.speedtestProgress = status.progress
                self.lastSpeedtestResult = status

                switch status.state {
                case "finished":
                    let up = max(0, Int(floor(status.upload?.average ?? 0)))
                    let down = max(0, Int(floor(status.download?.average ?? 0)))
                    if up < 1 || down < 1 {
                        toastManager.showInfo(L10n.Network.Mode.speedTestCompletedButDetected)
                    } else {
                        toastManager.showSuccess(L10n.Network.Mode.speedTestCompletedUploadMbps(up, down))
                    }
                    return (uploadMbps: up, downloadMbps: down)
                case "failed":
                    toastManager.showError(L10n.Network.Mode.bandwidthSpeedTestFailedCheck)
                    return nil
                default:
                    continue
                }
            } catch {
                if error.isCancellationError {
                    return nil
                }
            }
        }

        toastManager.showError(L10n.Network.Mode.bandwidthSpeedTestTimedOut)
        return nil
    }

    func stopSpeedtestPolling() {
        speedtestPollBox.cancel()
        isRunningSpeedtest = false
    }

    // MARK: - F2.11.8 SQM (`sqm.*`)

    func loadSQMData(systemInfo _: SystemInfoResponse? = nil, isBackgroundRefresh: Bool = false) async {
        sqmLoadGeneration &+= 1
        let loadGeneration = sqmLoadGeneration

        if isBackgroundRefresh {
            isRefreshingSQM = true
        } else {
            if !hasLoadedSQM {
                isLoadingSQM = true
            }
            sqmErrorMessage = nil
        }

        defer {
            if sqmLoadGeneration == loadGeneration {
                isLoadingSQM = false
                isRefreshingSQM = false
            }
        }

        do {
            let statusResp: NetworkSystemStatusResponse = try await rpcClient.call(
                module: "system",
                method: "get_status"
            )
            guard !Task.isCancelled, sqmLoadGeneration == loadGeneration else { return }
            self.systemStatus = statusResp

            guard !statusResp.qosEnable else {
                self.hasLoadedSQM = true
                self.sqmErrorMessage = nil
                return
            }

            let cfg: NetworkSQMConfig = try await rpcClient.call(
                module: "sqm",
                method: "get_config"
            )
            guard !Task.isCancelled, sqmLoadGeneration == loadGeneration else { return }
            self.sqmConfig = cfg
            self.hasLoadedSQM = true
            self.sqmErrorMessage = nil
        } catch {
            guard !error.isCancellationError,
                  sqmLoadGeneration == loadGeneration
            else {
                return
            }
            let message = error.localizedDescription
            self.sqmErrorMessage = message
            if isBackgroundRefresh || hasLoadedSQM {
                toastManager.showError(L10n.Network.Mode.failedToLoadSqmConfiguration(message))
            }
        }
    }

    @discardableResult
    func saveSQMConfig(_ params: NetworkSQMSetConfigParams) async -> Bool {
        if let validationError = NetworkF211Validation.validateSQMSave(
            enable: params.enable,
            uploadRaw: params.upload.stringValue,
            downloadRaw: params.download.stringValue,
            qdisc: NetworkSQMQdisc(rawValue: params.qdisc) ?? .cake,
            autorate: params.autorate,
            reflectors: params.reflectors,
            pingIntervalRaw: String(params.pingInterval),
            noPingersRaw: String(params.noPingers),
            activeThrRaw: String(params.activeThr),
            dlDelayThrRaw: String(params.dlDelayThr),
            ulDelayThrRaw: String(params.ulDelayThr)
        ) {
            toastManager.showError(validationError)
            return false
        }

        guard !isSavingSQM else { return false }
        isSavingSQM = true
        defer { isSavingSQM = false }

        do {
            try await rpcClient.callVoid(
                module: "sqm",
                method: "set_config",
                params: params,
                timeoutInterval: 30
            )
            toastManager.showSuccess(L10n.Network.Mode.sqmSettingsSaved)
            await loadSQMData(systemInfo: nil, isBackgroundRefresh: true)
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Network.Mode.failedToSaveSqmSettings(error.localizedDescription))
            }
            return false
        }
    }

    @discardableResult
    func resetSQMConfig() async -> Bool {
        isResettingSQM = true
        defer { isResettingSQM = false }

        do {
            try await rpcClient.callVoid(
                module: "sqm",
                method: "reset_config",
                timeoutInterval: 30
            )
            toastManager.showSuccess(L10n.Network.Mode.sqmAdvancedProbeSettingsReset)
            await loadSQMData(systemInfo: nil, isBackgroundRefresh: true)
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Network.Mode.failedToResetSqmSettings(error.localizedDescription))
            }
            return false
        }
    }

    // MARK: - F2.11.9 Network Quality (`network-quality.*` & WebSocket `network_quality.status`)

    func activateNetworkQualityTelemetry() {
        isNetworkQualityViewActive = true
        if networkQualityConfig.enabled {
            startNetworkQualitySubscription()
        }
    }

    func deactivateNetworkQualityTelemetry() {
        isNetworkQualityViewActive = false
        stopNetworkQualitySubscription(clearStatus: false)
    }

    func startNetworkQualitySubscription(forceRestart: Bool = false) {
        if !forceRestart && isNetworkQualitySubscribed {
            return
        }

        let token = networkQualityStreamBox.nextGeneration()
        isNetworkQualitySubscribed = true
        networkQualityStreamErrorMessage = nil

        let subscriber = self.webSocketSubscriber
        let task = Task { [weak self] in
            do {
                let stream = try await subscriber("network_quality.status")
                for try await payloadData in stream {
                    guard !Task.isCancelled,
                          let self,
                          self.networkQualityStreamBox.isCurrent(token) else { break }

                    do {
                        let decoded = try await Task.detached(priority: .userInitiated) {
                            try NetworkQualityStatusPayload.decodeFromWebSocketData(payloadData)
                        }.value
                        guard !Task.isCancelled, self.networkQualityStreamBox.isCurrent(token) else { break }
                        if self.networkQualityStatus != decoded {
                            self.networkQualityStatus = decoded
                        }
                        if self.networkQualityStreamErrorMessage != nil {
                            self.networkQualityStreamErrorMessage = nil
                        }
                    } catch {
                        // Keep stream alive if a single malformed frame arrives.
                        continue
                    }
                }
                if let self, self.networkQualityStreamBox.isCurrent(token) {
                    self.isNetworkQualitySubscribed = false
                }
            } catch {
                if let self, self.networkQualityStreamBox.isCurrent(token) {
                    self.isNetworkQualitySubscribed = false
                    if !error.isCancellationError {
                        self.networkQualityStreamErrorMessage = error.localizedDescription
                    }
                }
            }
        }
        networkQualityStreamBox.setTask(task)
    }

    func stopNetworkQualitySubscription(clearStatus: Bool = false) {
        networkQualityStreamBox.cancel()
        isNetworkQualitySubscribed = false
        networkQualityStreamErrorMessage = nil
        if clearStatus {
            networkQualityStatus = nil
        }
    }

    func loadNetworkQualityData(
        systemInfo _: SystemInfoResponse? = nil,
        isBackgroundRefresh: Bool = false,
        forceRestartSubscription: Bool = false
    ) async {
        networkQualityLoadGeneration &+= 1
        let loadGeneration = networkQualityLoadGeneration

        if isBackgroundRefresh {
            isRefreshingNetworkQuality = true
        } else {
            if !hasLoadedNetworkQuality {
                isLoadingNetworkQuality = true
            }
            networkQualityErrorMessage = nil
        }

        defer {
            if networkQualityLoadGeneration == loadGeneration {
                isLoadingNetworkQuality = false
                isRefreshingNetworkQuality = false
            }
        }

        do {
            _ = await refreshSystemStatusSilently()
            guard !Task.isCancelled, networkQualityLoadGeneration == loadGeneration else { return }

            let cfg: NetworkQualityConfig = try await rpcClient.call(
                module: "network-quality",
                method: "get_config"
            )
            guard !Task.isCancelled, networkQualityLoadGeneration == loadGeneration else { return }
            self.networkQualityConfig = cfg
            self.hasLoadedNetworkQuality = true
            self.networkQualityErrorMessage = nil

            if cfg.enabled {
                if isNetworkQualityViewActive || isNetworkQualitySubscribed {
                    startNetworkQualitySubscription(
                        forceRestart: forceRestartSubscription || !isBackgroundRefresh || !isNetworkQualitySubscribed
                    )
                }
            } else {
                stopNetworkQualitySubscription(clearStatus: true)
            }
        } catch {
            guard !error.isCancellationError,
                  networkQualityLoadGeneration == loadGeneration
            else {
                return
            }
            let message = error.localizedDescription
            self.networkQualityErrorMessage = message
            if isBackgroundRefresh || hasLoadedNetworkQuality {
                toastManager.showError(L10n.Network.Mode.failedLoadNetworkQualityMonitoring(message))
            }
        }
    }

    @discardableResult
    func saveNetworkQualityConfig(_ params: NetworkQualitySetConfigParams) async -> Bool {
        if let validationError = NetworkF211Validation.validateNetworkQuality(
            enabled: params.enabled,
            ethernetPingAddress: params.ethernetPingAddress,
            dnsProbeDomain: params.dnsProbeDomain
        ) {
            toastManager.showError(validationError)
            return false
        }

        guard !isSavingNetworkQuality else { return false }
        isSavingNetworkQuality = true
        defer { isSavingNetworkQuality = false }

        do {
            try await rpcClient.callVoid(
                module: "network-quality",
                method: "set_config",
                params: params,
                timeoutInterval: 30
            )
            if params.enabled {
                try? await Task.sleep(for: timing.networkQualityEnableDelay)
                if Task.isCancelled { return false }
            }
            toastManager.showSuccess(L10n.Network.Mode.networkQualityMonitorSettingsApplied)
            await loadNetworkQualityData(
                systemInfo: nil,
                isBackgroundRefresh: true,
                forceRestartSubscription: true
            )
            if !params.enabled && !self.networkQualityConfig.enabled {
                stopNetworkQualitySubscription(clearStatus: true)
            }
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Network.Mode.failedSaveNetworkQualityMonitor(error.localizedDescription))
            }
            return false
        }
    }

    @discardableResult
    func setNetworkQualitySpeedtest(enable: Bool) async -> Bool {
        isTriggeringQualitySpeedtest = true
        defer { isTriggeringQualitySpeedtest = false }

        do {
            try await rpcClient.callVoid(
                module: "network-quality",
                method: "set_speedtest",
                params: NetworkQualitySetSpeedtestParams(enable: enable),
                timeoutInterval: 60
            )
            if networkQualityConfig.enabled && (isNetworkQualityViewActive || isNetworkQualitySubscribed) {
                startNetworkQualitySubscription(forceRestart: true)
            }
            toastManager.showSuccess(enable ? L10n.Network.Mode.bufferbloatNetworkQualityTestStarted : L10n.Network.Mode.bufferbloatSpeedTestStopped)
            return true
        } catch {
            if !error.isCancellationError {
                if networkQualityConfig.enabled && (isNetworkQualityViewActive || isNetworkQualitySubscribed) {
                    startNetworkQualitySubscription(forceRestart: true)
                }
                toastManager.showError(L10n.Network.Mode.speedTestControlFailed(error.localizedDescription))
            }
            return false
        }
    }

    func stopAllPolling() {
        stopUPnPMappingPolling()
        stopEdgeRouterStatusPolling()
        stopSpeedtestPolling()
        deactivateNetworkQualityTelemetry()
    }
}
