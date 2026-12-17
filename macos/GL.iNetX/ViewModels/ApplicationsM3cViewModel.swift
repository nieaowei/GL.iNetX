import Foundation
import Observation

@MainActor
@Observable
final class ApplicationsM3cViewModel {
    struct TimingConfiguration: Sendable {
        var ddnsApplyDelay: Duration
        var goodCloudLogPollInterval: Duration
        var pluginsRepoPollInterval: Duration
        var sdk4PollInterval: Duration

        static let production = TimingConfiguration(
            ddnsApplyDelay: .seconds(3),
            goodCloudLogPollInterval: .seconds(10),
            pluginsRepoPollInterval: .seconds(3),
            sdk4PollInterval: .seconds(5)
        )
    }

    let rpcClient: RPCClient
    let toastManager: ToastManager
    let timing: TimingConfiguration

    // MARK: - F3.6A DDNS State

    var ddnsConfig: DDNSConfigResponse = DDNSConfigResponse()
    var ddnsStatus: DDNSStatusResponse?
    var ddnsWANAccess: DDNSWANAccessStatus?
    var isLoadingDDNS: Bool = false
    var isRefreshingDDNS: Bool = false
    var hasLoadedDDNS: Bool = false
    var ddnsErrorMessage: String?
    var isSavingDDNS: Bool = false
    var isTestingDDNS: Bool = false

    // MARK: - F3.6B GoodCloud State

    var goodCloudConfig: GoodCloudConfigResponse = GoodCloudConfigResponse()
    var goodCloudBindURL: GoodCloudBindURLResponse?
    var goodCloudBindError: String?
    var goodCloudLogs: [GoodCloudLogEntry] = []
    var isLoadingGoodCloud: Bool = false
    var isRefreshingGoodCloud: Bool = false
    var hasLoadedGoodCloud: Bool = false
    var goodCloudErrorMessage: String?
    var isSavingGoodCloud: Bool = false
    var isFetchingGoodCloudBindURL: Bool = false
    var isUnbindingGoodCloud: Bool = false
    var isLoadingGoodCloudLogs: Bool = false

    // MARK: - F3.6C opkg Plugins State

    var repoStatus: PluginsRepoStatusResponse = PluginsRepoStatusResponse()
    var pluginPackages: [PluginsPackageItem] = []
    var installedLuCIApps: [PluginsPackageItem] = []
    var pluginCountSearch: Int?
    var pluginFilterStatus: PluginsFilterStatus = .all
    var pluginPage: Int = 1
    var pluginLimit: Int = 20
    var pluginSearchCondition: String = ""
    var pluginSearchInitials: String = ""
    var pluginSources: [PluginsSourceItem] = []
    var selectedPackageInfoTitle: String = ""
    var selectedPackageInfoText: String = ""
    var selectedPackageForInfo: PluginsPackageItem?
    var flashSpace: PluginsFlashSpaceStatus?
    var luciInstalledForPlugins: Bool = false

    var isLoadingPlugins: Bool = false
    var isRefreshingPlugins: Bool = false
    var hasLoadedPlugins: Bool = false
    var pluginsErrorMessage: String?
    var isUpdatingRepo: Bool = false
    var isLoadingPackageList: Bool = false
    var isMutatingPackage: Bool = false
    var isLoadingPackageInfo: Bool = false
    var isLoadingSources: Bool = false
    var isSavingSources: Bool = false

    // MARK: - F3.6D-1 Momo State

    var momoConfig: MomoConfigResponse = MomoConfigResponse()
    var momoStatus: MomoStatusResponse = MomoStatusResponse()
    var momoHints: MomoHintsResponse = MomoHintsResponse()
    var momoProxies: MomoProxiesResponse = MomoProxiesResponse()
    var momoProxyDelays: [String: Int] = [:]
    var momoProxyTesting: Set<String> = []
    var momoTestingGroup: String?
    var momoDashboardURL: URL?
    var momoProfileText: String = ""
    var momoProfileSource: String = ""
    var momoLogText: String = ""

    var isLoadingMomo: Bool = false
    var hasLoadedMomo: Bool = false
    var momoErrorMessage: String?
    var isBusyMomo: Bool = false
    var isLoadingMomoProxies: Bool = false
    var isLoadingMomoLog: Bool = false

    // MARK: - F3.6D-2 Avahi Daemon State

    var avahiConfig: AvahiConfigResponse = AvahiConfigResponse()
    var avahiStatus: AvahiStatusResponse = AvahiStatusResponse()
    var avahiLogText: String = ""
    var isLoadingAvahi: Bool = false
    var hasLoadedAvahi: Bool = false
    var avahiErrorMessage: String?
    var isBusyAvahi: Bool = false
    var isLoadingAvahiLogs: Bool = false

    // MARK: - F3.6D-3 UDP Discovery Relay State

    var udpRelayConfig: UDPRelayConfigResponse = UDPRelayConfigResponse()
    var udpRelayStatus: UDPRelayStatusResponse = UDPRelayStatusResponse()
    var udpRelayLogText: String = ""
    var isLoadingUDPRelay: Bool = false
    var hasLoadedUDPRelay: Bool = false
    var udpRelayErrorMessage: String?
    var isBusyUDPRelay: Bool = false
    var isLoadingUDPRelayLogs: Bool = false

    // MARK: - F3.6D-4 Generic SDK4 Fallback State

    var genericPluginModule: String = ""
    var genericPluginStatus: M3cJSONValue?
    var genericPluginConfig: M3cJSONValue?
    var genericPluginLogs: String?
    var isLoadingGenericPlugin: Bool = false
    var hasLoadedGenericPlugin: Bool = false
    var genericPluginErrorMessage: String?
    var isMutatingGenericPlugin: Bool = false

    // MARK: - Generations & Cancellation Boxes

    @ObservationIgnored var ddnsLoadGeneration: Int = 0
    @ObservationIgnored var isDDNSViewActive: Bool? = nil
    @ObservationIgnored let ddnsPollBox = PollingTaskBox()

    @ObservationIgnored var goodCloudLoadGeneration: Int = 0
    @ObservationIgnored var isGoodCloudViewActive: Bool? = nil
    @ObservationIgnored let goodCloudPollBox = PollingTaskBox()

    @ObservationIgnored var pluginsLoadGeneration: Int = 0
    @ObservationIgnored var pluginListGeneration: Int = 0
    @ObservationIgnored var isPluginsViewActive: Bool? = nil
    @ObservationIgnored let pluginsRepoPollBox = PollingTaskBox()

    @ObservationIgnored var momoLoadGeneration: Int = 0
    @ObservationIgnored var momoProxyTestGeneration: Int = 0
    @ObservationIgnored var isMomoViewActive: Bool? = nil
    @ObservationIgnored let momoPollBox = PollingTaskBox()

    @ObservationIgnored var avahiLoadGeneration: Int = 0
    @ObservationIgnored var isAvahiViewActive: Bool? = nil
    @ObservationIgnored let avahiPollBox = PollingTaskBox()

    @ObservationIgnored var udpRelayLoadGeneration: Int = 0
    @ObservationIgnored var isUDPRelayViewActive: Bool? = nil
    @ObservationIgnored let udpRelayPollBox = PollingTaskBox()

    @ObservationIgnored var genericLoadGeneration: Int = 0

    init(
        rpcClient: RPCClient,
        toastManager: ToastManager,
        timing: TimingConfiguration = .production
    ) {
        self.rpcClient = rpcClient
        self.toastManager = toastManager
        self.timing = timing
    }

    func stopAllPolling() {
        ddnsPollBox.cancel()
        goodCloudPollBox.cancel()
        pluginsRepoPollBox.cancel()
        momoPollBox.cancel()
        avahiPollBox.cancel()
        udpRelayPollBox.cancel()
    }

    // MARK: - F3.6A DDNS (`ddns.*`, `firewall.get_wan_access`)

    func activateDDNSView() {
        isDDNSViewActive = true
    }

    func deactivateDDNSView() {
        isDDNSViewActive = false
        ddnsLoadGeneration &+= 1
        ddnsPollBox.cancel()
    }

    func loadDDNS(isBackgroundRefresh: Bool = false) async {
        ddnsLoadGeneration &+= 1
        let generation = ddnsLoadGeneration

        if !hasLoadedDDNS && !isBackgroundRefresh {
            isLoadingDDNS = true
        } else {
            isRefreshingDDNS = true
        }
        ddnsErrorMessage = nil

        defer {
            if generation == ddnsLoadGeneration {
                isLoadingDDNS = false
                isRefreshingDDNS = false
            }
        }

        do {
            async let configTask: DDNSConfigResponse = rpcClient.call(module: "ddns", method: "get_config")
            async let wanTask: DDNSWANAccessStatus? = try? rpcClient.call(module: "firewall", method: "get_wan_access")
            let (config, wanAccess) = try await (configTask, wanTask)
            guard generation == ddnsLoadGeneration, !Task.isCancelled else { return }

            ddnsConfig = config
            if let wanAccess {
                ddnsWANAccess = wanAccess
            }
            hasLoadedDDNS = true

            if config.enableDDNS {
                if let status: DDNSStatusResponse = try? await rpcClient.call(module: "ddns", method: "get_status"),
                   generation == ddnsLoadGeneration,
                   !Task.isCancelled {
                    ddnsStatus = status
                }
            } else {
                ddnsStatus = nil
            }
        } catch {
            guard generation == ddnsLoadGeneration, !error.isCancellationError else { return }
            if !hasLoadedDDNS {
                ddnsErrorMessage = error.localizedDescription
            } else {
                toastManager.showError(L10n.Apps.failedToFetchDdnsSettings(error.localizedDescription))
            }
        }
    }

    @discardableResult
    func saveDDNS(enableDDNS: Bool) async -> Bool {
        guard !isSavingDDNS else { return false }
        isSavingDDNS = true
        defer { isSavingDDNS = false }

        do {
            try await rpcClient.callVoid(
                module: "ddns",
                method: "set_config",
                params: DDNSSetConfigParams(enableDDNS: enableDDNS)
            )
            ddnsConfig = DDNSConfigResponse(deviceID: ddnsConfig.deviceID, enableDDNS: enableDDNS)
            toastManager.showSuccess(enableDDNS ? L10n.Apps.dynamicDnsEnabledSyncingRecords : L10n.Apps.dynamicDnsTurnedOff)
            scheduleDDNSRefreshAfterApply()
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Apps.failedToSaveDdnsSettings(error.localizedDescription))
            }
            return false
        }
    }

    func runDDNSTest() async {
        guard !isTestingDDNS else { return }
        isTestingDDNS = true
        defer { isTestingDDNS = false }

        do {
            let status: DDNSStatusResponse = try await rpcClient.call(module: "ddns", method: "get_status")
            ddnsStatus = status
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Apps.ddnsResolutionTestFailed(error.localizedDescription))
            }
        }
    }

    func refreshDDNSWANAccess() async {
        if let wan: DDNSWANAccessStatus = try? await rpcClient.call(module: "firewall", method: "get_wan_access") {
            ddnsWANAccess = wan
        }
    }

    private func scheduleDDNSRefreshAfterApply() {
        guard isDDNSViewActive != false else {
            ddnsPollBox.cancel()
            return
        }
        let token = ddnsPollBox.nextGeneration()
        let delay = timing.ddnsApplyDelay
        let task = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled,
                  let self,
                  self.ddnsPollBox.isCurrent(token),
                  self.isDDNSViewActive != false else { return }
            await self.loadDDNS(isBackgroundRefresh: true)
        }
        ddnsPollBox.setTask(task)
    }

}
