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
    private let timing: TimingConfiguration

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

    private var ddnsLoadGeneration: Int = 0
    private var isDDNSViewActive: Bool? = nil
    private let ddnsPollBox = M3cPollingTaskBox()

    private var goodCloudLoadGeneration: Int = 0
    private var isGoodCloudViewActive: Bool? = nil
    private let goodCloudPollBox = M3cPollingTaskBox()

    private var pluginsLoadGeneration: Int = 0
    private var pluginListGeneration: Int = 0
    private var isPluginsViewActive: Bool? = nil
    private let pluginsRepoPollBox = M3cPollingTaskBox()

    private var momoLoadGeneration: Int = 0
    private var momoProxyTestGeneration: Int = 0
    private var isMomoViewActive: Bool? = nil
    private let momoPollBox = M3cPollingTaskBox()

    private var avahiLoadGeneration: Int = 0
    private var isAvahiViewActive: Bool? = nil
    private let avahiPollBox = M3cPollingTaskBox()

    private var udpRelayLoadGeneration: Int = 0
    private var isUDPRelayViewActive: Bool? = nil
    private let udpRelayPollBox = M3cPollingTaskBox()

    private var genericLoadGeneration: Int = 0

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
            guard generation == ddnsLoadGeneration, !AppsM3cErrorMapper.isCancellationError(error) else { return }
            if !hasLoadedDDNS {
                ddnsErrorMessage = error.localizedDescription
            } else {
                toastManager.showError("获取 DDNS 配置失败：\(error.localizedDescription)")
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
            toastManager.showSuccess(enableDDNS ? "已启用动态 DNS，正在同步记录..." : "已关闭动态 DNS")
            scheduleDDNSRefreshAfterApply()
            return true
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError("保存 DDNS 设置失败：\(error.localizedDescription)")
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
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError("DDNS 解析测试失败：\(error.localizedDescription)")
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

    // MARK: - F3.6B GoodCloud (`cloud.*`, `logread.get_system_log`)

    func activateGoodCloudView() {
        isGoodCloudViewActive = true
    }

    func deactivateGoodCloudView() {
        isGoodCloudViewActive = false
        goodCloudLoadGeneration &+= 1
        goodCloudPollBox.cancel()
    }

    func loadGoodCloud(isBackgroundRefresh: Bool = false) async {
        guard isGoodCloudViewActive != false else { return }
        goodCloudLoadGeneration &+= 1
        let generation = goodCloudLoadGeneration

        if !hasLoadedGoodCloud && !isBackgroundRefresh {
            isLoadingGoodCloud = true
        } else {
            isRefreshingGoodCloud = true
        }
        goodCloudErrorMessage = nil

        defer {
            if generation == goodCloudLoadGeneration {
                isLoadingGoodCloud = false
                isRefreshingGoodCloud = false
            }
        }

        do {
            let config: GoodCloudConfigResponse = try await rpcClient.call(
                module: "cloud",
                method: "get_config"
            )
            guard generation == goodCloudLoadGeneration, isGoodCloudViewActive != false, !Task.isCancelled else { return }
            goodCloudConfig = config
            hasLoadedGoodCloud = true

            await refreshGoodCloudLogs()
            guard generation == goodCloudLoadGeneration, isGoodCloudViewActive != false, !Task.isCancelled else { return }
            startGoodCloudLogPolling()
        } catch {
            guard generation == goodCloudLoadGeneration, !AppsM3cErrorMapper.isCancellationError(error) else { return }
            if !hasLoadedGoodCloud {
                goodCloudErrorMessage = error.localizedDescription
            } else {
                toastManager.showError("刷新 GoodCloud 状态失败：\(error.localizedDescription)")
            }
        }
    }

    @discardableResult
    func saveGoodCloud(enabled: Bool, serverURL: String?, countryCode: String?) async -> Bool {
        guard !isSavingGoodCloud else { return false }
        isSavingGoodCloud = true
        defer { isSavingGoodCloud = false }
        let generation = goodCloudLoadGeneration

        let resolvedURL: String? = enabled
            ? {
                let trimmed = (serverURL ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                return trimmed.isEmpty
                    ? GoodCloudConfigResponse.defaultServerURL(forCountryCode: countryCode)
                    : trimmed
            }()
            : nil

        do {
            try await rpcClient.callVoid(
                module: "cloud",
                method: "set_config",
                params: GoodCloudSetConfigParams(cloudEnable: enabled, url: resolvedURL)
            )
            goodCloudBindError = nil
            toastManager.showSuccess(enabled ? "已启用 GoodCloud 服务" : "已停用 GoodCloud 服务")
            if isGoodCloudViewActive != false, generation == goodCloudLoadGeneration, !Task.isCancelled {
                await loadGoodCloud(isBackgroundRefresh: true)
            }
            return true
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError("更新 GoodCloud 配置失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func fetchGoodCloudBindURL() async -> GoodCloudBindURLResponse? {
        guard !isFetchingGoodCloudBindURL else { return goodCloudBindURL }
        isFetchingGoodCloudBindURL = true
        goodCloudBindError = nil
        defer { isFetchingGoodCloudBindURL = false }

        do {
            let resp: GoodCloudBindURLResponse = try await rpcClient.call(
                module: "cloud",
                method: "get_bind_url"
            )
            goodCloudBindURL = resp
            if resp.resolvedServiceURL == nil {
                goodCloudBindError = "未获取到有效绑定链接，请确认已启用云服务且设备可访问互联网。"
            }
            return resp
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                let code = AppsM3cErrorMapper.errorCode(from: error)
                let msg = code == -1
                    ? "获取绑定链接失败：请确认已启用 GoodCloud 且路由器联网正常 (-1)。"
                    : "获取绑定链接失败：\(error.localizedDescription)"
                goodCloudBindError = msg
                toastManager.showError(msg)
            }
            return nil
        }
    }

    @discardableResult
    func unbindGoodCloud() async -> Bool {
        guard !isUnbindingGoodCloud else { return false }
        isUnbindingGoodCloud = true
        defer { isUnbindingGoodCloud = false }
        let generation = goodCloudLoadGeneration

        do {
            try await rpcClient.callVoid(
                module: "cloud",
                method: "unbind",
                timeoutInterval: 30
            )
            goodCloudBindURL = nil
            toastManager.showSuccess("已解除 GoodCloud 设备绑定")
            if isGoodCloudViewActive != false, generation == goodCloudLoadGeneration, !Task.isCancelled {
                await loadGoodCloud(isBackgroundRefresh: true)
            }
            return true
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                let code = AppsM3cErrorMapper.errorCode(from: error)
                let msg = code == -1
                    ? "解除绑定失败：网络不可达 (-1)。"
                    : "解除绑定失败：\(error.localizedDescription)"
                toastManager.showError(msg)
            }
            return false
        }
    }

    func refreshGoodCloudLogs(isBackgroundPoll: Bool = false) async {
        guard !isLoadingGoodCloudLogs else { return }
        if !isBackgroundPoll {
            isLoadingGoodCloudLogs = true
        }
        defer {
            if isLoadingGoodCloudLogs {
                isLoadingGoodCloudLogs = false
            }
        }

        do {
            let resp: GoodCloudSystemLogResponse = try await rpcClient.call(
                module: "logread",
                method: "get_system_log",
                params: GoodCloudGetLogParams(module: "gl-cloud")
            )
            let parsed = resp.parsedEntries
            if goodCloudLogs != parsed {
                goodCloudLogs = parsed
            }
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) && !goodCloudLogs.isEmpty {
                goodCloudLogs = []
            }
        }
    }

    func startGoodCloudLogPolling() {
        guard isGoodCloudViewActive != false else {
            goodCloudPollBox.cancel()
            return
        }
        let token = goodCloudPollBox.nextGeneration()
        let interval = timing.goodCloudLogPollInterval
        let task = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                guard !Task.isCancelled,
                      let self,
                      self.goodCloudPollBox.isCurrent(token),
                      self.isGoodCloudViewActive != false else { break }
                await self.refreshGoodCloudLogs(isBackgroundPoll: true)
            }
        }
        goodCloudPollBox.setTask(task)
    }

    // MARK: - F3.6C opkg Plugins (`plugins.*`)

    func activatePluginsView() {
        isPluginsViewActive = true
    }

    func deactivatePluginsView() {
        isPluginsViewActive = false
        pluginsLoadGeneration &+= 1
        pluginsRepoPollBox.cancel()
    }

    func loadPlugins(isBackgroundRefresh: Bool = false) async {
        guard isPluginsViewActive != false else { return }
        pluginsLoadGeneration &+= 1
        let generation = pluginsLoadGeneration

        if !hasLoadedPlugins && !isBackgroundRefresh {
            isLoadingPlugins = true
        } else {
            isRefreshingPlugins = true
        }
        pluginsErrorMessage = nil

        defer {
            if generation == pluginsLoadGeneration {
                isLoadingPlugins = false
                isRefreshingPlugins = false
            }
        }

        do {
            async let repoTask: PluginsRepoStatusResponse = rpcClient.call(
                module: "plugins",
                method: "get_repository_status"
            )
            async let flashTask: PluginsFlashSpaceStatus? = try? rpcClient.call(
                module: "system",
                method: "get_status"
            )
            async let luciTask: LuCIStatusResponse? = try? rpcClient.call(
                module: "luci",
                method: "get_status"
            )

            let (repo, flash, luciResp) = try await (repoTask, flashTask, luciTask)
            guard generation == pluginsLoadGeneration, isPluginsViewActive != false, !Task.isCancelled else { return }

            repoStatus = repo
            if let flash { flashSpace = flash }
            if let luciResp { luciInstalledForPlugins = luciResp.installStatus == .installed }
            hasLoadedPlugins = true

            if repo.isUpdating {
                startPluginsRepoPolling()
            } else {
                pluginsRepoPollBox.cancel()
                await loadPluginList(resetPage: false)
                guard generation == pluginsLoadGeneration, isPluginsViewActive != false, !Task.isCancelled else { return }
                await refreshInstalledLuCIApps()
            }
        } catch {
            guard generation == pluginsLoadGeneration, !AppsM3cErrorMapper.isCancellationError(error) else { return }
            if !hasLoadedPlugins {
                pluginsErrorMessage = error.localizedDescription
            } else {
                toastManager.showError("加载软件包仓库状态失败：\(error.localizedDescription)")
            }
        }
    }

    func updateRepository() async {
        guard !isUpdatingRepo else { return }
        let generation = pluginsLoadGeneration
        isUpdatingRepo = true
        repoStatus = PluginsRepoStatusResponse(
            status: 1,
            countAll: repoStatus.countAll,
            countInstalled: repoStatus.countInstalled,
            countNotInstalled: repoStatus.countNotInstalled,
            countReserve: repoStatus.countReserve,
            countUpdatable: repoStatus.countUpdatable,
            timeLastUpdate: repoStatus.timeLastUpdate,
            timeCurrent: repoStatus.timeCurrent
        )
        defer { isUpdatingRepo = false }

        do {
            try await rpcClient.callVoid(
                module: "plugins",
                method: "update_repository",
                timeoutInterval: 180
            )
            toastManager.showSuccess("已触发软件仓库更新")
            guard isPluginsViewActive != false, generation == pluginsLoadGeneration, !Task.isCancelled else { return }
            await pollRepositoryAfterUpdate(expectedGeneration: generation)
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError(AppsM3cErrorMapper.mapPluginError(error, defaultPrefix: "更新软件仓库失败"))
            }
            guard isPluginsViewActive != false, generation == pluginsLoadGeneration, !Task.isCancelled else { return }
            await pollRepositoryAfterUpdate(expectedGeneration: generation)
        }
    }

    func loadPluginList(resetPage: Bool = false) async {
        guard isPluginsViewActive != false else { return }
        pluginListGeneration &+= 1
        let listGen = pluginListGeneration
        if resetPage {
            pluginPage = 1
        }
        isLoadingPackageList = true
        defer {
            if listGen == pluginListGeneration {
                isLoadingPackageList = false
            }
        }

        let trimmedSearch = pluginSearchCondition.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedInitial = pluginSearchInitials.trimmingCharacters(in: .whitespacesAndNewlines)

        let params = PluginsGetListParams(
            status: pluginFilterStatus.rawValue, // Always integer (`4` for All, never `""`)
            limit: pluginLimit,
            page: pluginPage,
            searchCondition: trimmedSearch.isEmpty ? nil : trimmedSearch,
            searchInitials: trimmedInitial.isEmpty ? nil : trimmedInitial
        )

        do {
            let resp: PluginsPackageListResponse = try await rpcClient.call(
                module: "plugins",
                method: "get_list",
                params: params
            )
            guard listGen == pluginListGeneration, isPluginsViewActive != false, !Task.isCancelled else { return }
            pluginPackages = resp.packages
            pluginCountSearch = resp.countSearch
        } catch {
            guard listGen == pluginListGeneration else { return }
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError("加载软件包列表失败：\(error.localizedDescription)")
            }
        }
    }

    func refreshInstalledLuCIApps() async {
        guard isPluginsViewActive != false else { return }
        let generation = pluginsLoadGeneration
        let params = PluginsGetListParams(
            status: PluginsFilterStatus.installed.rawValue,
            limit: 200,
            page: 1,
            searchCondition: "luci-app-",
            searchInitials: nil
        )
        if let resp: PluginsPackageListResponse = try? await rpcClient.call(
            module: "plugins",
            method: "get_list",
            params: params
        ) {
            guard isPluginsViewActive != false, generation == pluginsLoadGeneration, !Task.isCancelled else { return }
            installedLuCIApps = resp.packages.filter(\.isLuCIApp)
        }
        guard isPluginsViewActive != false, generation == pluginsLoadGeneration, !Task.isCancelled else { return }
        if let luciResp: LuCIStatusResponse = try? await rpcClient.call(module: "luci", method: "get_status") {
            guard isPluginsViewActive != false, generation == pluginsLoadGeneration, !Task.isCancelled else { return }
            luciInstalledForPlugins = luciResp.installStatus == .installed
        }
    }

    @discardableResult
    func fetchPackageInfo(for package: PluginsPackageItem) async -> Bool {
        guard !isLoadingPackageInfo else { return false }
        isLoadingPackageInfo = true
        selectedPackageForInfo = package
        selectedPackageInfoTitle = package.name
        defer { isLoadingPackageInfo = false }

        do {
            let resp: PluginsPackageInfoResponse = try await rpcClient.call(
                module: "plugins",
                method: "get_package_info",
                params: PluginsPackageNameParams(name: package.name)
            )
            selectedPackageInfoText = resp.info.isEmpty ? "暂无详细信息" : resp.info
            return true
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError("获取软件包信息失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func installPackage(name: String) async -> PluginsActionResponse? {
        guard !isMutatingPackage else { return nil }
        let generation = pluginsLoadGeneration
        isMutatingPackage = true
        defer { isMutatingPackage = false }

        do {
            let resp: PluginsActionResponse = try await rpcClient.call(
                module: "plugins",
                method: "install_package",
                params: PluginsInstallParams(name: [name]),
                timeoutInterval: 180
            )
            if let errMsg = resp.errMsg, !errMsg.isEmpty {
                toastManager.showError("安装失败：\(errMsg)")
            } else {
                toastManager.showSuccess("软件包 \(name) 安装成功")
            }
            if isPluginsViewActive != false, generation == pluginsLoadGeneration, !Task.isCancelled {
                await refreshAfterPackageMutation(packageName: name, expectedGeneration: generation)
            }
            return resp
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError(AppsM3cErrorMapper.mapPluginError(error, defaultPrefix: "安装软件包失败"))
            }
            return nil
        }
    }

    @discardableResult
    func removePackage(name: String, force: Bool) async -> PluginsActionResponse? {
        guard !isMutatingPackage else { return nil }
        let generation = pluginsLoadGeneration
        isMutatingPackage = true
        defer { isMutatingPackage = false }

        do {
            let resp: PluginsActionResponse = try await rpcClient.call(
                module: "plugins",
                method: "remove_package",
                params: PluginsRemoveParams(name: name, force: force),
                timeoutInterval: 180
            )
            if let errMsg = resp.errMsg, !errMsg.isEmpty {
                toastManager.showError("卸载失败：\(errMsg)")
            } else {
                toastManager.showSuccess("已卸载软件包 \(name)")
            }
            if isPluginsViewActive != false, generation == pluginsLoadGeneration, !Task.isCancelled {
                await refreshAfterPackageMutation(packageName: name, expectedGeneration: generation)
            }
            return resp
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError(AppsM3cErrorMapper.mapPluginError(error, defaultPrefix: "卸载软件包失败"))
            }
            return nil
        }
    }

    func loadPluginSources() async {
        guard !isLoadingSources else { return }
        isLoadingSources = true
        defer { isLoadingSources = false }

        do {
            let resp: PluginsConfigResponse = try await rpcClient.call(
                module: "plugins",
                method: "get_config"
            )
            pluginSources = resp.source
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError("加载软件源失败：\(error.localizedDescription)")
            }
        }
    }

    @discardableResult
    func savePluginSources(_ sources: [PluginsSourceItem]) async -> Bool {
        guard !isSavingSources else { return false }
        isSavingSources = true
        defer { isSavingSources = false }

        do {
            try await rpcClient.callVoid(
                module: "plugins",
                method: "set_config",
                params: PluginsSetConfigParams(sources: sources),
                timeoutInterval: 180
            )
            pluginSources = sources
            toastManager.showSuccess("已保存自定义软件源")
            return true
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError("保存软件源失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    private func refreshAfterPackageMutation(packageName: String, expectedGeneration: Int) async {
        guard isPluginsViewActive != false, expectedGeneration == pluginsLoadGeneration, !Task.isCancelled else { return }
        if let repo: PluginsRepoStatusResponse = try? await rpcClient.call(
            module: "plugins",
            method: "get_repository_status"
        ) {
            guard isPluginsViewActive != false, expectedGeneration == pluginsLoadGeneration, !Task.isCancelled else { return }
            repoStatus = repo
        }
        guard isPluginsViewActive != false, expectedGeneration == pluginsLoadGeneration, !Task.isCancelled else { return }
        if let flash: PluginsFlashSpaceStatus = try? await rpcClient.call(
            module: "system",
            method: "get_status"
        ) {
            guard isPluginsViewActive != false, expectedGeneration == pluginsLoadGeneration, !Task.isCancelled else { return }
            flashSpace = flash
        }
        guard isPluginsViewActive != false, expectedGeneration == pluginsLoadGeneration, !Task.isCancelled else { return }
        pluginFilterStatus = .all
        pluginSearchCondition = packageName
        pluginSearchInitials = ""
        await loadPluginList(resetPage: true)
        guard isPluginsViewActive != false, expectedGeneration == pluginsLoadGeneration, !Task.isCancelled else { return }
        await refreshInstalledLuCIApps()
    }

    private func pollRepositoryAfterUpdate(expectedGeneration: Int) async {
        guard isPluginsViewActive != false, expectedGeneration == pluginsLoadGeneration, !Task.isCancelled else { return }
        if let repo: PluginsRepoStatusResponse = try? await rpcClient.call(
            module: "plugins",
            method: "get_repository_status"
        ) {
            guard isPluginsViewActive != false, expectedGeneration == pluginsLoadGeneration, !Task.isCancelled else { return }
            repoStatus = repo
            if repo.isUpdating {
                startPluginsRepoPolling()
            } else {
                pluginsRepoPollBox.cancel()
                await loadPluginList(resetPage: true)
                guard isPluginsViewActive != false, expectedGeneration == pluginsLoadGeneration, !Task.isCancelled else { return }
                await refreshInstalledLuCIApps()
            }
        }
    }

    func startPluginsRepoPolling() {
        guard isPluginsViewActive != false else {
            pluginsRepoPollBox.cancel()
            return
        }
        let token = pluginsRepoPollBox.nextGeneration()
        let interval = timing.pluginsRepoPollInterval
        let task = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                guard !Task.isCancelled,
                      let self,
                      self.pluginsRepoPollBox.isCurrent(token),
                      self.isPluginsViewActive != false else { break }
                if let repo: PluginsRepoStatusResponse = try? await self.rpcClient.call(
                    module: "plugins",
                    method: "get_repository_status"
                ) {
                    guard self.pluginsRepoPollBox.isCurrent(token),
                          self.isPluginsViewActive != false else { break }
                    if self.repoStatus != repo {
                        self.repoStatus = repo
                    }
                    if !repo.isUpdating {
                        await self.loadPluginList(resetPage: true)
                        guard !Task.isCancelled,
                              self.pluginsRepoPollBox.isCurrent(token),
                              self.isPluginsViewActive != false else { break }
                        await self.refreshInstalledLuCIApps()
                        break
                    }
                }
            }
        }
        pluginsRepoPollBox.setTask(task)
    }

    // MARK: - F3.6D-1 Momo (`momo.*`)

    func activateMomoView() {
        isMomoViewActive = true
    }

    func deactivateMomoView() {
        isMomoViewActive = false
        momoLoadGeneration &+= 1
        momoProxyTestGeneration &+= 1
        momoPollBox.cancel()
    }

    func loadMomo(isBackgroundRefresh: Bool = false) async {
        guard isMomoViewActive != false else { return }
        momoLoadGeneration &+= 1
        let generation = momoLoadGeneration

        if !hasLoadedMomo && !isBackgroundRefresh {
            isLoadingMomo = true
        }
        momoErrorMessage = nil

        defer {
            if generation == momoLoadGeneration {
                isLoadingMomo = false
            }
        }

        do {
            async let configTask: MomoConfigResponse = rpcClient.call(module: "momo", method: "get_config", timeoutInterval: 30)
            async let statusTask: MomoStatusResponse = rpcClient.call(module: "momo", method: "get_status", timeoutInterval: 30)
            async let hintsTask: MomoHintsResponse? = try? rpcClient.call(module: "momo", method: "get_hints", timeoutInterval: 30)
            let (config, status, hints) = try await (configTask, statusTask, hintsTask)
            guard generation == momoLoadGeneration, isMomoViewActive != false, !Task.isCancelled else { return }

            momoConfig = config
            momoStatus = status
            if let hints { momoHints = hints }
            hasLoadedMomo = true

            if status.clashAPI {
                await loadMomoProxies()
            }
            guard generation == momoLoadGeneration, isMomoViewActive != false, !Task.isCancelled else { return }
            startMomoPolling()
        } catch {
            guard generation == momoLoadGeneration, !AppsM3cErrorMapper.isCancellationError(error) else { return }
            if !hasLoadedMomo {
                momoErrorMessage = error.localizedDescription
            } else {
                toastManager.showError("加载 Momo 配置失败：\(error.localizedDescription)")
            }
        }
    }

    func refreshMomoStatus() async {
        guard isMomoViewActive != false else { return }
        if let status: MomoStatusResponse = try? await rpcClient.call(module: "momo", method: "get_status", timeoutInterval: 30) {
            if momoStatus != status {
                momoStatus = status
            }
            if !status.clashAPI {
                momoProxyTestGeneration &+= 1
            }
        }
    }

    @discardableResult
    func setMomoEnabled(_ enabled: Bool) async -> Bool {
        guard !isBusyMomo else { return false }
        let generation = momoLoadGeneration
        isBusyMomo = true
        defer { isBusyMomo = false }

        do {
            try await rpcClient.callVoid(
                module: "momo",
                method: "set_config",
                params: MomoSetConfigParams(
                    settings: ["config": ["enabled": .string(enabled ? "1" : "0")]],
                    apply: true,
                    rules: nil
                ),
                timeoutInterval: 130
            )
            toastManager.showSuccess(enabled ? "已启用 Momo" : "已关闭 Momo")
            if isMomoViewActive != false, generation == momoLoadGeneration, !Task.isCancelled {
                await loadMomo(isBackgroundRefresh: true)
            }
            return true
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError("切换 Momo 服务失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func saveMomoConfig(
        settings: [String: [String: M3cJSONValue]],
        rules: [String: [[String: M3cJSONValue]]]?,
        apply: Bool
    ) async -> Bool {
        guard !isBusyMomo else { return false }
        let generation = momoLoadGeneration
        isBusyMomo = true
        defer { isBusyMomo = false }

        do {
            try await rpcClient.callVoid(
                module: "momo",
                method: "set_config",
                params: MomoSetConfigParams(settings: settings, apply: apply, rules: rules),
                timeoutInterval: apply ? 130 : 30
            )
            toastManager.showSuccess(apply ? "已保存并应用 Momo 配置" : "已保存 Momo 配置")
            if isMomoViewActive != false, generation == momoLoadGeneration, !Task.isCancelled {
                await loadMomo(isBackgroundRefresh: true)
            }
            return true
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError("保存 Momo 配置失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func performMomoServiceAction(_ action: String) async -> Bool {
        guard !isBusyMomo else { return false }
        let generation = momoLoadGeneration
        isBusyMomo = true
        defer { isBusyMomo = false }

        do {
            try await rpcClient.callVoid(
                module: "momo",
                method: "service",
                params: SDK4ServiceActionParams(action: action),
                timeoutInterval: 130
            )
            toastManager.showSuccess("已执行 Momo \(action) 操作")
            if isMomoViewActive != false, generation == momoLoadGeneration, !Task.isCancelled {
                await refreshMomoStatus()
            }
            return true
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError("执行 Momo 操作失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func fetchMomoDashboardURL(routerHost: String) async -> URL? {
        guard !isBusyMomo else { return nil }
        isBusyMomo = true
        defer { isBusyMomo = false }

        do {
            let resp: MomoDashboardResponse = try await rpcClient.call(
                module: "momo",
                method: "get_dashboard",
                timeoutInterval: 30
            )
            let url = resp.buildDashboardURL(routerHost: routerHost)
            momoDashboardURL = url
            return url
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError("获取 Momo 控制面板地址失败：\(error.localizedDescription)")
            }
            return nil
        }
    }

    @discardableResult
    func updateMomoDashboard() async -> Bool {
        guard !isBusyMomo else { return false }
        isBusyMomo = true
        defer { isBusyMomo = false }

        do {
            try await rpcClient.callVoid(
                module: "momo",
                method: "update_dashboard",
                timeoutInterval: 130
            )
            toastManager.showSuccess("Momo 控制面板已更新")
            return true
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError("更新控制面板失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    func loadMomoProxies() async {
        guard !isLoadingMomoProxies else { return }
        isLoadingMomoProxies = true
        defer { isLoadingMomoProxies = false }

        do {
            let resp: MomoProxiesResponse = try await rpcClient.call(
                module: "momo",
                method: "get_proxies",
                timeoutInterval: 30
            )
            momoProxies = resp
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError("加载代理列表失败：\(error.localizedDescription)")
            }
        }
    }

    @discardableResult
    func selectMomoProxy(group: String, name: String) async -> Bool {
        guard !isBusyMomo else { return false }
        isBusyMomo = true
        defer { isBusyMomo = false }

        do {
            try await rpcClient.callVoid(
                module: "momo",
                method: "select_proxy",
                params: MomoSelectProxyParams(group: group, name: name),
                timeoutInterval: 30
            )
            await loadMomoProxies()
            toastManager.showSuccess("已切换代理 \(group) -> \(name)")
            return true
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError("切换代理失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func setMomoClashMode(_ mode: String) async -> Bool {
        guard !isBusyMomo else { return false }
        isBusyMomo = true
        defer { isBusyMomo = false }

        do {
            try await rpcClient.callVoid(
                module: "momo",
                method: "set_clash_mode",
                params: MomoSetClashModeParams(mode: mode),
                timeoutInterval: 30
            )
            await loadMomoProxies()
            toastManager.showSuccess("运行模式已切换为 \(mode)")
            return true
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError("切换运行模式失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    func testMomoProxy(name: String) async {
        momoProxyTesting.insert(name)
        defer { momoProxyTesting.remove(name) }

        do {
            let resp: MomoTestProxyResponse = try await rpcClient.call(
                module: "momo",
                method: "test_proxy",
                params: MomoTestProxyParams(name: name),
                timeoutInterval: 15
            )
            momoProxyDelays[name] = resp.delay
        } catch {
            momoProxyDelays[name] = 0
        }
    }

    func testMomoProxyGroup(groupName: String, nodes: [String]) async {
        momoProxyTestGeneration &+= 1
        let gen = momoProxyTestGeneration
        momoTestingGroup = groupName
        defer {
            if momoProxyTestGeneration == gen {
                momoTestingGroup = nil
            }
        }

        let uniqueNodes = Array(NSOrderedSet(array: nodes).compactMap { $0 as? String })
        for node in uniqueNodes {
            guard !Task.isCancelled, momoProxyTestGeneration == gen, isMomoViewActive != false else { break }
            await testMomoProxy(name: node)
        }
        if momoProxyTestGeneration == gen, isMomoViewActive != false {
            toastManager.showSuccess("代理组 \(groupName) 测速完成")
        }
    }

    @discardableResult
    func saveMomoSubscription(_ item: MomoSubscriptionItem) async -> Bool {
        guard !isBusyMomo else { return false }
        let trimmedName = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedURL = item.url.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty,
              trimmedURL.hasPrefix("http://") || trimmedURL.hasPrefix("https://")
        else {
            toastManager.showError("请填写有效的订阅名称与 HTTP/HTTPS 订阅地址。")
            return false
        }

        let generation = momoLoadGeneration
        isBusyMomo = true
        defer { isBusyMomo = false }

        do {
            try await rpcClient.callVoid(
                module: "momo",
                method: "save_subscription",
                params: MomoSaveSubscriptionParams(
                    id: item.id,
                    name: trimmedName,
                    url: trimmedURL,
                    infoURL: item.infoURL ?? "",
                    userAgent: item.userAgent ?? "sing-box",
                    prefer: item.prefer ?? "remote"
                ),
                timeoutInterval: 30
            )
            toastManager.showSuccess("已保存订阅 \(trimmedName)")
            if isMomoViewActive != false, generation == momoLoadGeneration, !Task.isCancelled {
                await loadMomo(isBackgroundRefresh: true)
            }
            return true
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError("保存订阅失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func updateMomoSubscription(id: String) async -> Bool {
        guard !isBusyMomo else { return false }
        let generation = momoLoadGeneration
        isBusyMomo = true
        defer { isBusyMomo = false }

        do {
            try await rpcClient.callVoid(
                module: "momo",
                method: "update_subscription",
                params: MomoSubscriptionIDParams(id: id),
                timeoutInterval: 610
            )
            toastManager.showSuccess("订阅已更新")
            if isMomoViewActive != false, generation == momoLoadGeneration, !Task.isCancelled {
                await loadMomo(isBackgroundRefresh: true)
            }
            return true
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError("更新订阅失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func deleteMomoSubscription(id: String) async -> Bool {
        guard !isBusyMomo else { return false }
        let generation = momoLoadGeneration
        isBusyMomo = true
        defer { isBusyMomo = false }

        do {
            try await rpcClient.callVoid(
                module: "momo",
                method: "delete_subscription",
                params: MomoSubscriptionIDParams(id: id),
                timeoutInterval: 30
            )
            toastManager.showSuccess("已删除订阅")
            if isMomoViewActive != false, generation == momoLoadGeneration, !Task.isCancelled {
                await loadMomo(isBackgroundRefresh: true)
            }
            return true
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError("删除订阅失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func reorderMomoSubscriptions(ids: [String]) async -> Bool {
        guard !isBusyMomo else { return false }
        let generation = momoLoadGeneration
        isBusyMomo = true
        defer { isBusyMomo = false }

        do {
            try await rpcClient.callVoid(
                module: "momo",
                method: "reorder_subscriptions",
                params: MomoReorderSubscriptionsParams(ids: ids),
                timeoutInterval: 30
            )
            if isMomoViewActive != false, generation == momoLoadGeneration, !Task.isCancelled {
                await loadMomo(isBackgroundRefresh: true)
            }
            return true
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError("调整订阅顺序失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    func loadMomoProfile(source: String) async {
        guard !source.isEmpty else { return }
        isBusyMomo = true
        defer { isBusyMomo = false }

        do {
            let resp: MomoTextResponse = try await rpcClient.call(
                module: "momo",
                method: "get_profile",
                params: MomoGetProfileParams(source: source),
                timeoutInterval: 30
            )
            momoProfileSource = source
            momoProfileText = resp.text
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError("读取配置文件失败：\(error.localizedDescription)")
            }
        }
    }

    @discardableResult
    func saveMomoProfile(source: String, text: String, preferLocal: Bool, activateAfterSave: Bool) async -> Bool {
        guard !isBusyMomo else { return false }
        if source.hasPrefix("file:") {
            let filename = String(source.dropFirst("file:".count))
            if let err = AppsM3cValidation.validateMomoProfileFilename(filename) {
                toastManager.showError(err)
                return false
            }
        }
        let generation = momoLoadGeneration
        isBusyMomo = true
        defer { isBusyMomo = false }

        do {
            try await rpcClient.callVoid(
                module: "momo",
                method: "save_profile",
                params: MomoSaveProfileParams(source: source, text: text, preferLocal: preferLocal),
                timeoutInterval: 30
            )
            momoProfileSource = source
            momoProfileText = text

            if activateAfterSave {
                if source == "runtime" {
                    try await rpcClient.callVoid(
                        module: "momo",
                        method: "service",
                        params: SDK4ServiceActionParams(action: "reload"),
                        timeoutInterval: 130
                    )
                } else {
                    try await rpcClient.callVoid(
                        module: "momo",
                        method: "set_config",
                        params: MomoSetConfigParams(
                            settings: ["config": ["profile": .string(source)]],
                            apply: true,
                            rules: nil
                        ),
                        timeoutInterval: 130
                    )
                }
            }

            toastManager.showSuccess(activateAfterSave ? "配置已保存并应用" : "配置文件已保存")
            if isMomoViewActive != false, generation == momoLoadGeneration, !Task.isCancelled {
                await loadMomo(isBackgroundRefresh: true)
            }
            return true
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError("保存配置文件失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func renameMomoProfile(oldName: String, newName: String) async -> String? {
        if let err = AppsM3cValidation.validateMomoProfileFilename(newName) {
            toastManager.showError(err)
            return nil
        }
        guard !isBusyMomo else { return nil }
        let generation = momoLoadGeneration
        isBusyMomo = true
        defer { isBusyMomo = false }

        do {
            let resp: MomoRenameProfileResponse = try await rpcClient.call(
                module: "momo",
                method: "rename_profile",
                params: MomoRenameProfileParams(name: oldName, newName: newName),
                timeoutInterval: 30
            )
            momoProfileSource = resp.source
            toastManager.showSuccess("已重命名为 \(newName)")
            if isMomoViewActive != false, generation == momoLoadGeneration, !Task.isCancelled {
                await loadMomo(isBackgroundRefresh: true)
            }
            return resp.source
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError("重命名失败：\(error.localizedDescription)")
            }
            return nil
        }
    }

    @discardableResult
    func deleteMomoProfile(name: String) async -> Bool {
        guard !isBusyMomo else { return false }
        let generation = momoLoadGeneration
        isBusyMomo = true
        defer { isBusyMomo = false }

        do {
            try await rpcClient.callVoid(
                module: "momo",
                method: "delete_profile",
                params: MomoDeleteProfileParams(name: name),
                timeoutInterval: 30
            )
            if momoProfileSource == "file:\(name)" {
                momoProfileSource = ""
                momoProfileText = ""
            }
            toastManager.showSuccess("已删除本地配置 \(name)")
            if isMomoViewActive != false, generation == momoLoadGeneration, !Task.isCancelled {
                await loadMomo(isBackgroundRefresh: true)
            }
            return true
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError("删除配置文件失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    func prepareAndDownloadMomoFile(filename: String, text: String) async throws -> Data {
        let safeFilename = AppsM3cValidation.sanitizeDownloadFilename(filename)
        let prepared: MomoPrepareDownloadResponse = try await rpcClient.call(
            module: "momo",
            method: "prepare_download",
            params: MomoPrepareDownloadParams(name: safeFilename, text: text),
            timeoutInterval: 30
        )
        return try await rpcClient.download(
            remotePath: prepared.path,
            filename: safeFilename,
            deleteAfter: true,
            timeoutInterval: 60
        )
    }

    func generateMomoDebugReport() async throws -> Data {
        let debugResp: MomoTextResponse = try await rpcClient.call(
            module: "momo",
            method: "debug",
            timeoutInterval: 130
        )
        return try await prepareAndDownloadMomoFile(
            filename: "momo-debug.log",
            text: debugResp.text
        )
    }

    func loadMomoLog(kind: String) async {
        guard !isLoadingMomoLog else { return }
        isLoadingMomoLog = true
        defer { isLoadingMomoLog = false }

        do {
            let resp: MomoTextResponse = try await rpcClient.call(
                module: "momo",
                method: "get_log",
                params: MomoLogKindParams(kind: kind),
                timeoutInterval: 30
            )
            momoLogText = resp.text
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError("读取 Momo 日志失败：\(error.localizedDescription)")
            }
        }
    }

    func clearMomoLog(kind: String) async {
        guard !isBusyMomo else { return }
        isBusyMomo = true
        defer { isBusyMomo = false }

        do {
            try await rpcClient.callVoid(
                module: "momo",
                method: "clear_log",
                params: MomoLogKindParams(kind: kind),
                timeoutInterval: 30
            )
            momoLogText = ""
            toastManager.showSuccess("已清空日志")
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError("清空日志失败：\(error.localizedDescription)")
            }
        }
    }

    func startMomoPolling() {
        guard isMomoViewActive != false else {
            momoPollBox.cancel()
            return
        }
        let token = momoPollBox.nextGeneration()
        let interval = timing.sdk4PollInterval
        let task = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                guard !Task.isCancelled,
                      let self,
                      self.momoPollBox.isCurrent(token),
                      self.isMomoViewActive != false else { break }
                if !self.isBusyMomo {
                    await self.refreshMomoStatus()
                }
            }
        }
        momoPollBox.setTask(task)
    }

    // MARK: - F3.6D-2 Avahi Daemon (`avahi-daemon.*`, 65s timeout)

    func activateAvahiView() {
        isAvahiViewActive = true
    }

    func deactivateAvahiView() {
        isAvahiViewActive = false
        avahiLoadGeneration &+= 1
        avahiPollBox.cancel()
    }

    func loadAvahi(isBackgroundRefresh: Bool = false) async {
        avahiLoadGeneration &+= 1
        let generation = avahiLoadGeneration

        if !hasLoadedAvahi && !isBackgroundRefresh {
            isLoadingAvahi = true
        }
        avahiErrorMessage = nil

        defer {
            if generation == avahiLoadGeneration {
                isLoadingAvahi = false
            }
        }

        do {
            async let configTask: AvahiConfigResponse = rpcClient.call(
                module: "avahi-daemon",
                method: "get_config",
                timeoutInterval: 65
            )
            async let statusTask: AvahiStatusResponse = rpcClient.call(
                module: "avahi-daemon",
                method: "get_status",
                timeoutInterval: 65
            )
            let (config, status) = try await (configTask, statusTask)
            guard generation == avahiLoadGeneration, !Task.isCancelled else { return }

            avahiConfig = config
            avahiStatus = status
            hasLoadedAvahi = true
            startAvahiPolling()
        } catch {
            guard generation == avahiLoadGeneration, !AppsM3cErrorMapper.isCancellationError(error) else { return }
            if !hasLoadedAvahi {
                avahiErrorMessage = error.localizedDescription
            } else {
                toastManager.showError("加载 Avahi 配置失败：\(error.localizedDescription)")
            }
        }
    }

    func refreshAvahiStatus() async {
        guard isAvahiViewActive != false else { return }
        if let status: AvahiStatusResponse = try? await rpcClient.call(
            module: "avahi-daemon",
            method: "get_status",
            timeoutInterval: 65
        ) {
            if avahiStatus != status {
                avahiStatus = status
            }
        }
    }

    @discardableResult
    func saveAvahiConfig(settings: [String: [String: String]], apply: Bool) async -> Bool {
        guard !isBusyAvahi else { return false }
        let generation = avahiLoadGeneration
        isBusyAvahi = true
        defer { isBusyAvahi = false }

        do {
            let resp: AvahiSetConfigResponse = try await rpcClient.call(
                module: "avahi-daemon",
                method: "set_config",
                params: AvahiSetConfigParams(
                    settings: settings,
                    revision: avahiConfig.revision,
                    apply: apply
                ),
                timeoutInterval: 65
            )
            avahiConfig = AvahiConfigResponse(
                schema: avahiConfig.schema,
                settings: settings,
                revision: resp.revision ?? avahiConfig.revision,
                interfaces: avahiConfig.interfaces
            )
            if let warning = resp.warning, !warning.isEmpty {
                toastManager.showInfo("配置已保存（\(warning)）")
            } else if apply {
                toastManager.showSuccess(resp.stopped == true ? "配置已保存，下次启动服务时生效" : "配置已保存并应用")
            } else {
                toastManager.showSuccess("Avahi 配置已保存")
            }
            if isAvahiViewActive != false, generation == avahiLoadGeneration, !Task.isCancelled {
                await refreshAvahiStatus()
            }
            return true
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError("保存 Avahi 配置失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func performAvahiServiceAction(_ action: String) async -> Bool {
        guard !isBusyAvahi else { return false }
        let generation = avahiLoadGeneration
        isBusyAvahi = true
        defer { isBusyAvahi = false }

        do {
            try await rpcClient.callVoid(
                module: "avahi-daemon",
                method: "service",
                params: SDK4ServiceActionParams(action: action),
                timeoutInterval: 65
            )
            toastManager.showSuccess("Avahi 服务操作 (\(action)) 已完成")
            if isAvahiViewActive != false, generation == avahiLoadGeneration, !Task.isCancelled {
                await refreshAvahiStatus()
            }
            return true
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError("Avahi 服务操作失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func toggleAvahiUmdns() async -> Bool {
        guard let umdns = avahiStatus.umdns, umdns.installed, !isBusyAvahi else {
            return false
        }
        let generation = avahiLoadGeneration
        let enable = !umdns.running && !umdns.enabled
        isBusyAvahi = true
        defer { isBusyAvahi = false }

        do {
            let resp: AvahiUmdnsActionResponse = try await rpcClient.call(
                module: "avahi-daemon",
                method: enable ? "enable_umdns" : "disable_umdns",
                timeoutInterval: 65
            )
            if resp.missing == true {
                toastManager.showInfo("当前系统未安装 umdns")
            } else {
                toastManager.showSuccess(enable ? "已启用 umdns 服务" : "已禁用 umdns 服务（避免与 Avahi 冲突）")
            }
            if isAvahiViewActive != false, generation == avahiLoadGeneration, !Task.isCancelled {
                await refreshAvahiStatus()
            }
            return true
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError("切换 umdns 失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    func loadAvahiLogs() async {
        guard !isLoadingAvahiLogs else { return }
        isLoadingAvahiLogs = true
        defer { isLoadingAvahiLogs = false }

        do {
            let resp: MomoTextResponse = try await rpcClient.call(
                module: "avahi-daemon",
                method: "get_logs",
                timeoutInterval: 65
            )
            avahiLogText = resp.text
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError("读取 Avahi 日志失败：\(error.localizedDescription)")
            }
        }
    }

    func startAvahiPolling() {
        guard isAvahiViewActive != false else {
            avahiPollBox.cancel()
            return
        }
        let token = avahiPollBox.nextGeneration()
        let interval = timing.sdk4PollInterval
        let task = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                guard !Task.isCancelled,
                      let self,
                      self.avahiPollBox.isCurrent(token),
                      self.isAvahiViewActive != false else { break }
                if !self.isBusyAvahi {
                    await self.refreshAvahiStatus()
                }
            }
        }
        avahiPollBox.setTask(task)
    }

    // MARK: - F3.6D-3 UDP Discovery Relay (`udp-discovery-relay.*`, 30s timeout)

    func activateUDPRelayView() {
        isUDPRelayViewActive = true
    }

    func deactivateUDPRelayView() {
        isUDPRelayViewActive = false
        udpRelayLoadGeneration &+= 1
        udpRelayPollBox.cancel()
    }

    func loadUDPRelay(isBackgroundRefresh: Bool = false) async {
        guard isUDPRelayViewActive != false else { return }
        udpRelayLoadGeneration &+= 1
        let generation = udpRelayLoadGeneration

        if !hasLoadedUDPRelay && !isBackgroundRefresh {
            isLoadingUDPRelay = true
        }
        udpRelayErrorMessage = nil

        defer {
            if generation == udpRelayLoadGeneration {
                isLoadingUDPRelay = false
            }
        }

        do {
            async let configTask: UDPRelayConfigResponse = rpcClient.call(
                module: "udp-discovery-relay",
                method: "get_config",
                timeoutInterval: 30
            )
            async let statusTask: UDPRelayStatusResponse = rpcClient.call(
                module: "udp-discovery-relay",
                method: "get_status",
                timeoutInterval: 30
            )
            let (config, status) = try await (configTask, statusTask)
            guard generation == udpRelayLoadGeneration, isUDPRelayViewActive != false, !Task.isCancelled else { return }

            udpRelayConfig = config
            udpRelayStatus = status
            hasLoadedUDPRelay = true
            startUDPRelayPolling()
        } catch {
            guard generation == udpRelayLoadGeneration, !AppsM3cErrorMapper.isCancellationError(error) else { return }
            if !hasLoadedUDPRelay {
                udpRelayErrorMessage = error.localizedDescription
            } else {
                toastManager.showError("加载 UDP Discovery Relay 失败：\(error.localizedDescription)")
            }
        }
    }

    func refreshUDPRelayStatus() async {
        guard isUDPRelayViewActive != false else { return }
        if let status: UDPRelayStatusResponse = try? await rpcClient.call(
            module: "udp-discovery-relay",
            method: "get_status",
            timeoutInterval: 30
        ) {
            if udpRelayStatus != status {
                udpRelayStatus = status
            }
        }
    }

    @discardableResult
    func saveUDPRelayConfig(settings: UDPRelaySettings, apply: Bool) async -> Bool {
        guard !isBusyUDPRelay else { return false }
        let generation = udpRelayLoadGeneration
        isBusyUDPRelay = true
        defer { isBusyUDPRelay = false }

        do {
            let resp: UDPRelaySetConfigResponse = try await rpcClient.call(
                module: "udp-discovery-relay",
                method: "set_config",
                params: UDPRelaySetConfigParams(
                    settings: settings,
                    revision: udpRelayConfig.revision,
                    apply: apply
                ),
                timeoutInterval: 30
            )
            udpRelayConfig = UDPRelayConfigResponse(
                interfaces: udpRelayConfig.interfaces,
                revision: resp.revision ?? udpRelayConfig.revision,
                settings: settings
            )
            if let warning = resp.warning, !warning.isEmpty {
                toastManager.showInfo("配置已保存（\(warning)）")
            } else {
                toastManager.showSuccess(apply && resp.applied == true ? "配置已保存并重新加载" : "UDP 中继配置已保存")
            }
            if isUDPRelayViewActive != false, generation == udpRelayLoadGeneration, !Task.isCancelled {
                await refreshUDPRelayStatus()
            }
            return true
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError("保存 UDP 中继配置失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func resetUDPRelayConfig() async -> Bool {
        guard !isBusyUDPRelay else { return false }
        let generation = udpRelayLoadGeneration
        isBusyUDPRelay = true
        defer { isBusyUDPRelay = false }

        do {
            try await rpcClient.callVoid(
                module: "udp-discovery-relay",
                method: "reset",
                params: UDPRelayResetParams(revision: udpRelayConfig.revision),
                timeoutInterval: 30
            )
            toastManager.showSuccess("已恢复 LocalSend 默认配置")
            if isUDPRelayViewActive != false, generation == udpRelayLoadGeneration, !Task.isCancelled {
                await loadUDPRelay(isBackgroundRefresh: true)
            }
            return true
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError("恢复默认配置失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func performUDPRelayServiceAction(_ action: String) async -> Bool {
        guard !isBusyUDPRelay else { return false }
        let generation = udpRelayLoadGeneration
        isBusyUDPRelay = true
        defer { isBusyUDPRelay = false }

        do {
            try await rpcClient.callVoid(
                module: "udp-discovery-relay",
                method: "service",
                params: SDK4ServiceActionParams(action: action),
                timeoutInterval: 30
            )
            toastManager.showSuccess("UDP 中继服务操作 (\(action)) 已完成")
            if isUDPRelayViewActive != false, generation == udpRelayLoadGeneration, !Task.isCancelled {
                await refreshUDPRelayStatus()
            }
            return true
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError("UDP 中继操作失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    func loadUDPRelayLogs() async {
        guard !isLoadingUDPRelayLogs else { return }
        isLoadingUDPRelayLogs = true
        defer { isLoadingUDPRelayLogs = false }

        do {
            let resp: MomoTextResponse = try await rpcClient.call(
                module: "udp-discovery-relay",
                method: "get_logs",
                timeoutInterval: 30
            )
            udpRelayLogText = resp.text
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError("读取 UDP 中继日志失败：\(error.localizedDescription)")
            }
        }
    }

    func startUDPRelayPolling() {
        guard isUDPRelayViewActive != false else {
            udpRelayPollBox.cancel()
            return
        }
        let token = udpRelayPollBox.nextGeneration()
        let interval = timing.sdk4PollInterval
        let task = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                guard !Task.isCancelled,
                      let self,
                      self.udpRelayPollBox.isCurrent(token),
                      self.isUDPRelayViewActive != false else { break }
                if !self.isBusyUDPRelay {
                    await self.refreshUDPRelayStatus()
                }
            }
        }
        udpRelayPollBox.setTask(task)
    }

    // MARK: - F3.6D-4 Generic Unknown SDK4 Plugin Fallback

    func loadGenericSDK4Plugin(module: String) async {
        genericLoadGeneration &+= 1
        let generation = genericLoadGeneration
        genericPluginModule = module
        isLoadingGenericPlugin = true
        genericPluginErrorMessage = nil
        hasLoadedGenericPlugin = false
        genericPluginStatus = nil
        genericPluginConfig = nil
        genericPluginLogs = nil

        defer {
            if generation == genericLoadGeneration {
                isLoadingGenericPlugin = false
            }
        }

        async let statusTask: M3cJSONValue? = try? rpcClient.call(module: module, method: "get_status", timeoutInterval: 30)
        async let configTask: M3cJSONValue? = try? rpcClient.call(module: module, method: "get_config", timeoutInterval: 30)
        async let logsTask: MomoTextResponse? = try? rpcClient.call(module: module, method: "get_logs", timeoutInterval: 30)

        let (statusVal, configVal, logsVal) = await (statusTask, configTask, logsTask)
        guard generation == genericLoadGeneration, !Task.isCancelled else { return }

        genericPluginStatus = statusVal
        genericPluginConfig = configVal
        genericPluginLogs = logsVal?.text

        if statusVal == nil && configVal == nil {
            genericPluginErrorMessage = "插件模块 \"\(module)\" 未响应 get_status 或 get_config。"
        } else {
            hasLoadedGenericPlugin = true
        }
    }

    @discardableResult
    func performGenericSDK4ServiceAction(module: String, action: String) async -> Bool {
        guard !isMutatingGenericPlugin else { return false }
        isMutatingGenericPlugin = true
        defer { isMutatingGenericPlugin = false }

        do {
            try await rpcClient.callVoid(
                module: module,
                method: "service",
                params: SDK4ServiceActionParams(action: action),
                timeoutInterval: 30
            )
            await loadGenericSDK4Plugin(module: module)
            toastManager.showSuccess("已向 \(module) 发送 \(action) 指令")
            return true
        } catch {
            if !AppsM3cErrorMapper.isCancellationError(error) {
                toastManager.showError("执行插件服务操作失败：\(error.localizedDescription)")
            }
            return false
        }
    }
}

private final class M3cPollingTaskBox: @unchecked Sendable {
    private let lock = NSLock()
    private var task: Task<Void, Never>?
    private var generation: Int = 0

    deinit {
        lock.lock()
        task?.cancel()
        task = nil
        lock.unlock()
    }

    func nextGeneration() -> Int {
        lock.lock()
        defer { lock.unlock() }
        task?.cancel()
        task = nil
        generation &+= 1
        return generation
    }

    func isCurrent(_ expected: Int) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return generation == expected
    }

    func setTask(_ newTask: Task<Void, Never>) {
        lock.lock()
        defer { lock.unlock() }
        task?.cancel()
        task = newTask
    }

    func cancel() {
        lock.lock()
        defer { lock.unlock() }
        generation &+= 1
        task?.cancel()
        task = nil
    }
}
