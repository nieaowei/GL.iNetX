import Foundation
import Observation

@MainActor
@Observable
final class ApplicationsViewModel {
    struct TimingConfiguration: Sendable {
        var adGuardPollInterval: Duration
        var tailscalePollInterval: Duration
        var zeroTierPollInterval: Duration
        var nasDiskPollInterval: Duration
        var adGuardApplyDelay: Duration
        var tailscaleApplyDelay: Duration
        var zeroTierApplyDelay: Duration
        var nasStartDelay: Duration

        static let production = TimingConfiguration(
            adGuardPollInterval: .seconds(15),
            tailscalePollInterval: .seconds(5),
            zeroTierPollInterval: .seconds(5),
            nasDiskPollInterval: .seconds(60),
            adGuardApplyDelay: .seconds(3),
            tailscaleApplyDelay: .seconds(3),
            zeroTierApplyDelay: .seconds(3),
            nasStartDelay: .seconds(1)
        )
    }

    let rpcClient: RPCClient
    let toastManager: ToastManager
    private let timing: TimingConfiguration

    // MARK: - F3.4A AdGuard Home State

    var adGuardConfig: AdGuardHomeConfig = AdGuardHomeConfig()
    var adGuardConfigSyncToken: Int = 0
    var adGuardStats: AdGuardHomeStats = AdGuardHomeStats()
    var adGuardStatsIntervalDays: Int = 1
    var adGuardStatsUnavailable: Bool = false
    var adGuardAdminURL: URL?
    var isLoadingAdGuard: Bool = false
    var isRefreshingAdGuard: Bool = false
    var hasLoadedAdGuard: Bool = false
    var adGuardErrorMessage: String?
    var isSavingAdGuard: Bool = false

    // MARK: - F3.4B Tailscale State

    var tailscaleConfig: TailscaleConfig = TailscaleConfig()
    var tailscaleStatus: TailscaleStatus = TailscaleStatus()
    var tailscaleExitNodes: [TailscaleExitNodeItem] = []
    var tailscaleAuthURL: String?
    var isLoadingTailscale: Bool = false
    var isRefreshingTailscale: Bool = false
    var hasLoadedTailscale: Bool = false
    var tailscaleErrorMessage: String?
    var isSavingTailscale: Bool = false
    var isFetchingTailscaleAuthURL: Bool = false
    var isLoggingOutTailscale: Bool = false
    var isRefreshingTailscaleNodes: Bool = false

    // MARK: - F3.4C ZeroTier State

    var zeroTierConfig: ZeroTierConfig = ZeroTierConfig()
    var zeroTierStatus: ZeroTierStatus?
    var isLoadingZeroTier: Bool = false
    var isRefreshingZeroTier: Bool = false
    var hasLoadedZeroTier: Bool = false
    var zeroTierErrorMessage: String?
    var isSavingZeroTier: Bool = false

    // MARK: - F3.5 Network Storage (`nas-web` / `ksmbd`) State

    var nasServiceRunning: Bool = false
    var nasDisks: [NASDiskItem] = []
    var nasDiskCount: Int = 0
    var nasProtos: [NASProtoConfigItem] = []
    var nasUsers: [NASUserItem] = []
    var nasShares: [NASShareItem] = [] {
        didSet {
            cachedNASFlattenedShares = NASShareListResponse(share: nasShares).flattenedShares
        }
    }
    @ObservationIgnored private var cachedNASFlattenedShares: [NASShareFlatItem] = []
    @ObservationIgnored private let statsJSONDecoder = JSONDecoder()
    var nasDirectoryCache: [String: [NASFileEntry]] = [:]
    var nasLoadingDirectories: Set<String> = []
    var nasAdminUsername: String = "root"
    var nasRouterHost: String = "192.168.8.1"

    var isLoadingNAS: Bool = false
    var isRefreshingNAS: Bool = false
    var hasLoadedNAS: Bool = false
    var nasErrorMessage: String?
    var isStartingNAS: Bool = false
    var isSavingNASProtos: Bool = false
    var isMutatingNASUser: Bool = false
    var isMutatingNASShare: Bool = false
    var isEjectingNASDisk: Bool = false

    var nasFlattenedShares: [NASShareFlatItem] {
        _ = nasShares
        return cachedNASFlattenedShares
    }

    var nasShareSupportingProtos: [NASProtoConfigItem] {
        nasProtos.filter(\.supportsSharedFolders)
    }

    var nasUniqueSharedFolderCount: Int {
        Set(nasShares.map(\.n)).count
    }

    // MARK: - Generations & Polling

    private var adGuardLoadGeneration: Int = 0
    private var adGuardActiveLoadToken: Int = 0
    private var adGuardStopCount: Int = 0
    private var isAdGuardViewActive: Bool? = nil

    private var tailscaleLoadGeneration: Int = 0
    private var tailscaleActiveLoadToken: Int = 0
    private var tailscaleStopCount: Int = 0
    private var isTailscaleViewActive: Bool? = nil

    private var zeroTierLoadGeneration: Int = 0
    private var zeroTierActiveLoadToken: Int = 0
    private var zeroTierStopCount: Int = 0
    private var isZeroTierViewActive: Bool? = nil

    private var nasLoadGeneration: Int = 0
    private var nasActiveLoadToken: Int = 0
    private var nasStopCount: Int = 0
    private var isNASViewActive: Bool? = nil

    private let adGuardPollBox = AppsPollingTaskBox()
    private let tailscalePollBox = AppsPollingTaskBox()
    private let zeroTierPollBox = AppsPollingTaskBox()
    private let nasDiskPollBox = AppsPollingTaskBox()

    init(
        rpcClient: RPCClient,
        toastManager: ToastManager,
        timing: TimingConfiguration = .production
    ) {
        self.rpcClient = rpcClient
        self.toastManager = toastManager
        self.timing = timing
    }

    deinit {
        adGuardPollBox.cancel()
        tailscalePollBox.cancel()
        zeroTierPollBox.cancel()
        nasDiskPollBox.cancel()
    }

    func activateAdGuardView() {
        isAdGuardViewActive = true
    }

    func deactivateAdGuardView() {
        isAdGuardViewActive = false
        stopAdGuardPolling()
    }

    func activateTailscaleView() {
        isTailscaleViewActive = true
    }

    func deactivateTailscaleView() {
        isTailscaleViewActive = false
        stopTailscalePolling()
    }

    func activateZeroTierView() {
        isZeroTierViewActive = true
    }

    func deactivateZeroTierView() {
        isZeroTierViewActive = false
        stopZeroTierPolling()
    }

    func activateNASView() {
        isNASViewActive = true
    }

    func deactivateNASView() {
        isNASViewActive = false
        stopNASDiskPolling()
    }

    func stopAllPolling() {
        stopAdGuardPolling()
        stopTailscalePolling()
        stopZeroTierPolling()
        stopNASDiskPolling()
    }

    // MARK: - F3.4A AdGuard Home (`adguardhome.*` + `/control/stats*`)

    func loadAdGuardHome(isBackgroundRefresh: Bool = false, allowPolling: Bool = true) async {
        adGuardLoadGeneration &+= 1
        adGuardActiveLoadToken &+= 1
        let loadGeneration = adGuardLoadGeneration
        let activeLoadToken = adGuardActiveLoadToken
        let entryStopCount = adGuardStopCount

        if isBackgroundRefresh {
            isRefreshingAdGuard = true
        } else {
            if !hasLoadedAdGuard {
                isLoadingAdGuard = true
            }
            adGuardErrorMessage = nil
        }

        defer {
            if adGuardActiveLoadToken == activeLoadToken {
                isLoadingAdGuard = false
                isRefreshingAdGuard = false
            }
        }

        do {
            let config: AdGuardHomeConfig = try await rpcClient.call(
                module: "adguardhome",
                method: "get_config"
            )
            guard !Task.isCancelled, adGuardLoadGeneration == loadGeneration else { return }

            self.adGuardConfig = config
            self.adGuardConfigSyncToken &+= 1
            self.adGuardAdminURL = await computeAdGuardAdminURL()
            self.hasLoadedAdGuard = true
            self.adGuardErrorMessage = nil

            if config.enabled {
                await refreshAdGuardHomeStats()
                guard allowPolling,
                      !Task.isCancelled,
                      adGuardLoadGeneration == loadGeneration,
                      adGuardStopCount == entryStopCount,
                      isAdGuardViewActive != false
                else {
                    return
                }
                startAdGuardPolling()
            } else {
                adGuardPollBox.cancel()
                self.adGuardStats = AdGuardHomeStats()
                self.adGuardStatsIntervalDays = 1
                self.adGuardStatsUnavailable = false
            }
        } catch {
            guard !AppsErrorMapper.isCancellationError(error),
                  adGuardLoadGeneration == loadGeneration
            else {
                return
            }
            let message = error.localizedDescription
            self.adGuardErrorMessage = message
            if isBackgroundRefresh || hasLoadedAdGuard {
                toastManager.showError("加载 AdGuard Home 配置失败：\(message)")
            }
        }
    }

    @discardableResult
    func saveAdGuardHomeConfig(enabled: Bool, dnsEnabled: Bool, overrideVPN: Bool) async -> Bool {
        isSavingAdGuard = true
        defer { isSavingAdGuard = false }

        if !enabled {
            adGuardPollBox.cancel()
        }
        let entryStopCount = adGuardStopCount

        let params = AdGuardHomeSetConfigParams(
            enabled: enabled,
            dnsEnabled: enabled ? dnsEnabled : nil,
            overrideVPN: enabled ? overrideVPN : nil
        )

        do {
            try await rpcClient.callVoid(
                module: "adguardhome",
                method: "set_config",
                params: params,
                timeoutInterval: 30
            )
            if timing.adGuardApplyDelay > .zero {
                try? await Task.sleep(for: timing.adGuardApplyDelay)
                if Task.isCancelled { return false }
            }
            toastManager.showSuccess(enabled ? "已应用 AdGuard Home 配置" : "已停用 AdGuard Home")
            let canPoll = !Task.isCancelled
                && adGuardStopCount == entryStopCount
                && isAdGuardViewActive != false
            await loadAdGuardHome(isBackgroundRefresh: true, allowPolling: canPoll)
            return true
        } catch {
            if AppsErrorMapper.isCancellationError(error) {
                return false
            }
            // WebUI suppresses err_code == 1 cleanly without showing an error alert.
            if AppsErrorMapper.errorCode(from: error) == 1 {
                let canPoll = !Task.isCancelled
                    && adGuardStopCount == entryStopCount
                    && isAdGuardViewActive != false
                await loadAdGuardHome(isBackgroundRefresh: true, allowPolling: canPoll)
                return false
            }
            toastManager.showError("保存 AdGuard Home 配置失败：\(error.localizedDescription)")
            return false
        }
    }

    func refreshAdGuardHomeStats() async {
        guard adGuardConfig.enabled else {
            adGuardStatsUnavailable = false
            return
        }

        let timestamp = String(Int(Date().timeIntervalSince1970 * 1000))
        let query = [URLQueryItem(name: "_", value: timestamp)]

        do {
            async let infoDataTask = rpcClient.getRawHTTP(path: "/control/stats_info", queryItems: query)
            async let statsDataTask = rpcClient.getRawHTTP(path: "/control/stats", queryItems: query)
            let (infoData, statsData) = try await (infoDataTask, statsDataTask)
            guard !Task.isCancelled else { return }

            let info = try statsJSONDecoder.decode(AdGuardHomeStatsInfo.self, from: infoData)
            let stats = try statsJSONDecoder.decode(AdGuardHomeStats.self, from: statsData)
            let nextDays = max(1, info.interval)
            if self.adGuardStatsIntervalDays != nextDays {
                self.adGuardStatsIntervalDays = nextDays
            }
            if self.adGuardStats != stats {
                self.adGuardStats = stats
            }
            if self.adGuardStatsUnavailable {
                self.adGuardStatsUnavailable = false
            }
        } catch {
            guard !AppsErrorMapper.isCancellationError(error) else { return }
            if !self.adGuardStatsUnavailable {
                self.adGuardStatsUnavailable = true
            }
        }
    }

    func startAdGuardPolling() {
        guard adGuardConfig.enabled, isAdGuardViewActive != false else {
            adGuardPollBox.cancel()
            return
        }
        let generation = adGuardPollBox.nextGeneration()
        let interval = timing.adGuardPollInterval
        let task = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                guard !Task.isCancelled, let self else { break }
                guard self.adGuardPollBox.isCurrent(generation),
                      self.adGuardConfig.enabled,
                      self.isAdGuardViewActive != false else { break }
                await self.refreshAdGuardHomeStats()
            }
        }
        adGuardPollBox.setTask(task)
    }

    func stopAdGuardPolling() {
        adGuardLoadGeneration &+= 1
        adGuardStopCount &+= 1
        adGuardPollBox.cancel()
    }

    private func computeAdGuardAdminURL() async -> URL? {
        guard let credentials = await rpcClient.currentCredentials,
              let baseURL = credentials.baseURL,
              let host = baseURL.host,
              !host.isEmpty
        else {
            return nil
        }
        let lowerHost = host.lowercased()
        if lowerHost.hasPrefix("rtty-web") || lowerHost.hasPrefix("rttys-web") {
            return nil
        }
        var components = URLComponents()
        components.scheme = "http"
        components.host = host
        components.port = 3000
        return components.url
    }

    // MARK: - F3.4B Tailscale (`tailscale.*`)

    func loadTailscale(isBackgroundRefresh: Bool = false, allowPolling: Bool = true) async {
        tailscaleLoadGeneration &+= 1
        tailscaleActiveLoadToken &+= 1
        let loadGeneration = tailscaleLoadGeneration
        let activeLoadToken = tailscaleActiveLoadToken
        let entryStopCount = tailscaleStopCount

        if isBackgroundRefresh {
            isRefreshingTailscale = true
        } else {
            if !hasLoadedTailscale {
                isLoadingTailscale = true
            }
            tailscaleErrorMessage = nil
        }

        defer {
            if tailscaleActiveLoadToken == activeLoadToken {
                isLoadingTailscale = false
                isRefreshingTailscale = false
            }
        }

        do {
            let config: TailscaleConfig = try await rpcClient.call(
                module: "tailscale",
                method: "get_config"
            )
            guard !Task.isCancelled, tailscaleLoadGeneration == loadGeneration else { return }

            self.tailscaleConfig = config
            self.hasLoadedTailscale = true
            self.tailscaleErrorMessage = nil

            if config.enabled {
                await refreshTailscaleStatus()
                guard !Task.isCancelled, tailscaleLoadGeneration == loadGeneration else { return }
                await refreshTailscaleExitNodes(showSuccessToast: false)
                guard allowPolling,
                      !Task.isCancelled,
                      tailscaleLoadGeneration == loadGeneration,
                      tailscaleStopCount == entryStopCount,
                      isTailscaleViewActive != false
                else {
                    return
                }
                startTailscalePolling()
            } else {
                tailscalePollBox.cancel()
                self.tailscaleStatus = TailscaleStatus()
                self.tailscaleExitNodes = []
                self.tailscaleAuthURL = nil
            }
        } catch {
            guard !AppsErrorMapper.isCancellationError(error),
                  tailscaleLoadGeneration == loadGeneration
            else {
                return
            }
            let message = error.localizedDescription
            self.tailscaleErrorMessage = message
            if isBackgroundRefresh || hasLoadedTailscale {
                toastManager.showError("加载 Tailscale 配置失败：\(message)")
            }
        }
    }

    func refreshTailscaleStatus() async {
        do {
            let status: TailscaleStatus = try await rpcClient.call(
                module: "tailscale",
                method: "get_status"
            )
            guard !Task.isCancelled else { return }
            if self.tailscaleStatus != status {
                self.tailscaleStatus = status
            }
        } catch {
            // Keep existing status during background polling.
        }
    }

    func refreshTailscaleExitNodes(showSuccessToast: Bool = false) async {
        isRefreshingTailscaleNodes = true
        defer { isRefreshingTailscaleNodes = false }

        do {
            let response: EmptyArrayOrObject<TailscaleExitNodeListResponse> = try await rpcClient.call(
                module: "tailscale",
                method: "get_exit_node_list"
            )
            guard !Task.isCancelled else { return }
            self.tailscaleExitNodes = response.value?.exitNodeList ?? []
            if showSuccessToast {
                toastManager.showSuccess("已刷新出口节点列表")
            }
        } catch {
            if showSuccessToast && !AppsErrorMapper.isCancellationError(error) {
                toastManager.showError("刷新出口节点失败：\(error.localizedDescription)")
            }
        }
    }

    @discardableResult
    func saveTailscaleConfig(_ params: TailscaleSetConfigParams) async -> Bool {
        if params.enabled,
           let exitNodeIP = params.exitNodeIP,
           exitNodeIP.isEmpty == false,
           exitNodeIP.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            toastManager.showError("请选择有效的 Tailscale 出口节点。")
            return false
        }

        isSavingTailscale = true
        defer { isSavingTailscale = false }

        if !params.enabled {
            tailscalePollBox.cancel()
        }
        let entryStopCount = tailscaleStopCount

        do {
            try await rpcClient.callVoid(
                module: "tailscale",
                method: "set_config",
                params: params,
                timeoutInterval: 30
            )
            if timing.tailscaleApplyDelay > .zero {
                try? await Task.sleep(for: timing.tailscaleApplyDelay)
                if Task.isCancelled { return false }
            }
            toastManager.showSuccess(params.enabled ? "已应用 Tailscale 配置" : "已停用 Tailscale")
            let canPoll = !Task.isCancelled
                && tailscaleStopCount == entryStopCount
                && isTailscaleViewActive != false
            await loadTailscale(isBackgroundRefresh: true, allowPolling: canPoll)
            return true
        } catch {
            if !AppsErrorMapper.isCancellationError(error) {
                toastManager.showError("保存 Tailscale 配置失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func fetchTailscaleAuthURL() async -> String? {
        isFetchingTailscaleAuthURL = true
        defer { isFetchingTailscaleAuthURL = false }

        do {
            let response: TailscaleAuthURLResponse = try await rpcClient.call(
                module: "tailscale",
                method: "get_auth_url",
                timeoutInterval: 30
            )
            let trimmed = response.authURL.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else {
                toastManager.showError("未能获取有效的 Tailscale 授权链接。")
                return nil
            }
            self.tailscaleAuthURL = trimmed
            return trimmed
        } catch {
            if !AppsErrorMapper.isCancellationError(error) {
                toastManager.showError("获取 Tailscale 授权链接失败：\(error.localizedDescription)")
            }
            return nil
        }
    }

    @discardableResult
    func logoutTailscale() async -> Bool {
        isLoggingOutTailscale = true
        defer { isLoggingOutTailscale = false }

        do {
            try await rpcClient.callVoid(
                module: "tailscale",
                method: "logout",
                timeoutInterval: 30
            )
            self.tailscaleStatus = TailscaleStatus(
                status: 1,
                loginName: nil,
                addressV4: nil,
                dns: self.tailscaleStatus.dns
            )
            self.tailscaleAuthURL = nil
            toastManager.showSuccess("已退出 Tailscale 登录")
            await refreshTailscaleStatus()
            return true
        } catch {
            if !AppsErrorMapper.isCancellationError(error) {
                toastManager.showError("退出 Tailscale 失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    func startTailscalePolling() {
        guard tailscaleConfig.enabled, isTailscaleViewActive != false else {
            tailscalePollBox.cancel()
            return
        }
        let generation = tailscalePollBox.nextGeneration()
        let interval = timing.tailscalePollInterval
        let task = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                guard !Task.isCancelled, let self else { break }
                guard self.tailscalePollBox.isCurrent(generation),
                      self.tailscaleConfig.enabled,
                      self.isTailscaleViewActive != false else { break }
                await self.refreshTailscaleStatus()
            }
        }
        tailscalePollBox.setTask(task)
    }

    func stopTailscalePolling() {
        tailscaleLoadGeneration &+= 1
        tailscaleStopCount &+= 1
        tailscalePollBox.cancel()
    }

    // MARK: - F3.4C ZeroTier (`zerotier.*`)

    func loadZeroTier(isBackgroundRefresh: Bool = false, allowPolling: Bool = true) async {
        zeroTierLoadGeneration &+= 1
        zeroTierActiveLoadToken &+= 1
        let loadGeneration = zeroTierLoadGeneration
        let activeLoadToken = zeroTierActiveLoadToken
        let entryStopCount = zeroTierStopCount

        if isBackgroundRefresh {
            isRefreshingZeroTier = true
        } else {
            if !hasLoadedZeroTier {
                isLoadingZeroTier = true
            }
            zeroTierErrorMessage = nil
        }

        defer {
            if zeroTierActiveLoadToken == activeLoadToken {
                isLoadingZeroTier = false
                isRefreshingZeroTier = false
            }
        }

        do {
            let config: ZeroTierConfig = try await rpcClient.call(
                module: "zerotier",
                method: "get_config"
            )
            guard !Task.isCancelled, zeroTierLoadGeneration == loadGeneration else { return }

            self.zeroTierConfig = config
            self.hasLoadedZeroTier = true
            self.zeroTierErrorMessage = nil

            if config.enabled {
                await refreshZeroTierStatus()
                guard allowPolling,
                      !Task.isCancelled,
                      zeroTierLoadGeneration == loadGeneration,
                      zeroTierStopCount == entryStopCount,
                      isZeroTierViewActive != false
                else {
                    return
                }
                startZeroTierPolling()
            } else {
                zeroTierPollBox.cancel()
                self.zeroTierStatus = nil
            }
        } catch {
            guard !AppsErrorMapper.isCancellationError(error),
                  zeroTierLoadGeneration == loadGeneration
            else {
                return
            }
            let message = error.localizedDescription
            self.zeroTierErrorMessage = message
            if isBackgroundRefresh || hasLoadedZeroTier {
                toastManager.showError("加载 ZeroTier 配置失败：\(message)")
            }
        }
    }

    func refreshZeroTierStatus() async {
        do {
            let response: EmptyArrayOrObject<ZeroTierStatus> = try await rpcClient.call(
                module: "zerotier",
                method: "get_status"
            )
            guard !Task.isCancelled else { return }
            if self.zeroTierStatus != response.value {
                self.zeroTierStatus = response.value
            }
        } catch {
            // Keep prior status during background polling.
        }
    }

    @discardableResult
    func saveZeroTierConfig(
        enabled: Bool,
        networkID: String,
        lanEnabled: Bool,
        wanEnabled: Bool
    ) async -> Bool {
        let trimmedID = networkID.trimmingCharacters(in: .whitespacesAndNewlines)
        if let validationError = AppsValidation.validateZeroTierNetworkID(trimmedID, enabled: enabled) {
            toastManager.showError(validationError)
            return false
        }

        isSavingZeroTier = true
        defer { isSavingZeroTier = false }

        if !enabled {
            zeroTierPollBox.cancel()
        }
        let entryStopCount = zeroTierStopCount

        let params = ZeroTierSetConfigParams(
            enabled: enabled,
            id: enabled ? trimmedID : nil,
            lanEnabled: enabled ? lanEnabled : nil,
            wanEnabled: enabled ? wanEnabled : nil
        )

        do {
            try await rpcClient.callVoid(
                module: "zerotier",
                method: "set_config",
                params: params,
                timeoutInterval: 30
            )
            if timing.zeroTierApplyDelay > .zero {
                try? await Task.sleep(for: timing.zeroTierApplyDelay)
                if Task.isCancelled { return false }
            }
            toastManager.showSuccess(enabled ? "已应用 ZeroTier 配置" : "已停用 ZeroTier")
            let canPoll = !Task.isCancelled
                && zeroTierStopCount == entryStopCount
                && isZeroTierViewActive != false
            await loadZeroTier(isBackgroundRefresh: true, allowPolling: canPoll)
            return true
        } catch {
            if !AppsErrorMapper.isCancellationError(error) {
                toastManager.showError("保存 ZeroTier 配置失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    func startZeroTierPolling() {
        guard zeroTierConfig.enabled, isZeroTierViewActive != false else {
            zeroTierPollBox.cancel()
            return
        }
        let generation = zeroTierPollBox.nextGeneration()
        let interval = timing.zeroTierPollInterval
        let task = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                guard !Task.isCancelled, let self else { break }
                guard self.zeroTierPollBox.isCurrent(generation),
                      self.zeroTierConfig.enabled,
                      self.isZeroTierViewActive != false else { break }
                await self.refreshZeroTierStatus()
            }
        }
        zeroTierPollBox.setTask(task)
    }

    func stopZeroTierPolling() {
        zeroTierLoadGeneration &+= 1
        zeroTierStopCount &+= 1
        zeroTierPollBox.cancel()
    }

    // MARK: - F3.5 Network Storage (`nas-web` / `ksmbd`)

    func loadNAS(module: String, isBackgroundRefresh: Bool = false, allowPolling: Bool = true) async {
        nasLoadGeneration &+= 1
        nasActiveLoadToken &+= 1
        let loadGeneration = nasLoadGeneration
        let activeLoadToken = nasActiveLoadToken
        let entryStopCount = nasStopCount

        if isBackgroundRefresh {
            isRefreshingNAS = true
        } else {
            if !hasLoadedNAS {
                isLoadingNAS = true
            }
            nasErrorMessage = nil
        }

        defer {
            if nasActiveLoadToken == activeLoadToken {
                isLoadingNAS = false
                isRefreshingNAS = false
            }
        }

        if let credentials = await rpcClient.currentCredentials {
            nasAdminUsername = credentials.username
            if let parsedHost = credentials.baseURL?.host, !parsedHost.isEmpty {
                nasRouterHost = parsedHost
            } else {
                nasRouterHost = credentials.host
            }
        }

        do {
            async let statusCall: NASStatusResponse = rpcClient.call(module: module, method: "get_status")
            async let diskCall: NASDiskListResponse = rpcClient.call(module: module, method: "get_disk_list")

            let (statusResp, diskResp) = try await (statusCall, diskCall)
            guard !Task.isCancelled, nasLoadGeneration == loadGeneration else { return }

            self.nasDisks = diskResp.disk
            self.nasDiskCount = diskResp.diskNumber
            self.nasDirectoryCache.removeAll()

            if statusResp.enable {
                do {
                    async let protosCall: NASProtoConfigListResponse = rpcClient.call(module: module, method: "get_proto_config")
                    async let usersCall: NASUserListResponse = rpcClient.call(module: module, method: "get_user_list")
                    async let sharesCall: NASShareListResponse = rpcClient.call(module: module, method: "get_share_list")

                    let (protosResp, usersResp, sharesResp) = try await (protosCall, usersCall, sharesCall)
                    guard !Task.isCancelled, nasLoadGeneration == loadGeneration else { return }

                    self.nasServiceRunning = true
                    self.nasProtos = protosResp.res
                    self.nasUsers = usersResp.list
                    self.nasShares = sharesResp.share
                } catch {
                    if AppsErrorMapper.isNASStoppedError(error) {
                        // Router returns RPC error code 1 ("Unknown") if NAS is stopped mid-load.
                        self.nasServiceRunning = false
                        self.nasProtos = []
                        self.nasUsers = []
                        self.nasShares = []
                    } else {
                        throw error
                    }
                }
            } else {
                self.nasServiceRunning = false
                self.nasProtos = []
                self.nasUsers = []
                self.nasShares = []
            }

            self.hasLoadedNAS = true
            self.nasErrorMessage = nil
            guard allowPolling,
                  !Task.isCancelled,
                  nasLoadGeneration == loadGeneration,
                  nasStopCount == entryStopCount,
                  isNASViewActive != false
            else {
                return
            }
            startNASDiskPolling(module: module)
        } catch {
            guard !AppsErrorMapper.isCancellationError(error),
                  nasLoadGeneration == loadGeneration
            else {
                return
            }
            let message = error.localizedDescription
            self.nasErrorMessage = message
            if isBackgroundRefresh || hasLoadedNAS {
                toastManager.showError("加载网络存储状态失败：\(message)")
            }
        }
    }

    @discardableResult
    func startNAS(module: String) async -> Bool {
        isStartingNAS = true
        defer { isStartingNAS = false }

        let entryStopCount = nasStopCount

        do {
            try await rpcClient.callVoid(module: module, method: "start", timeoutInterval: 20)
            if timing.nasStartDelay > .zero {
                try? await Task.sleep(for: timing.nasStartDelay)
                if Task.isCancelled { return false }
            }
            toastManager.showSuccess("已启动网络存储服务")
            let canPoll = !Task.isCancelled
                && nasStopCount == entryStopCount
                && isNASViewActive != false
            await loadNAS(module: module, isBackgroundRefresh: true, allowPolling: canPoll)
            return true
        } catch {
            if !AppsErrorMapper.isCancellationError(error) {
                toastManager.showError("启动网络存储服务失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    func refreshNASDisks(module: String) async {
        do {
            let diskResp: NASDiskListResponse = try await rpcClient.call(module: module, method: "get_disk_list")
            guard !Task.isCancelled else { return }
            if self.nasDisks != diskResp.disk {
                self.nasDisks = diskResp.disk
            }
            if self.nasDiskCount != diskResp.diskNumber {
                self.nasDiskCount = diskResp.diskNumber
            }
        } catch {
            // Keep prior disk list on transient background refresh error.
        }
    }

    @discardableResult
    func ejectNASDisk(module: String, devName: String) async -> Bool {
        isEjectingNASDisk = true
        defer { isEjectingNASDisk = false }

        let entryStopCount = nasStopCount

        do {
            try await rpcClient.callVoid(
                module: module,
                method: "eject_disk",
                params: NASEjectDiskParams(devName: devName),
                timeoutInterval: 20
            )
            nasDirectoryCache.removeAll()
            toastManager.showSuccess("已安全弹出磁盘 \(devName)")
            let canPoll = !Task.isCancelled
                && nasStopCount == entryStopCount
                && isNASViewActive != false
            await loadNAS(module: module, isBackgroundRefresh: true, allowPolling: canPoll)
            return true
        } catch {
            if !AppsErrorMapper.isCancellationError(error) {
                toastManager.showError("安全弹出失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func saveNASProtoConfig(
        module: String,
        protos: [NASProtoConfigItem],
        portInputs: [String: String] = [:]
    ) async -> Bool {
        var updatedProtos = protos
        for idx in updatedProtos.indices {
            let proto = updatedProtos[idx]
            if let portText = portInputs[proto.name] {
                guard let parsedPort = AppsValidation.parsePort(portText) else {
                    toastManager.showError("\(proto.displayName) 端口必须为 1–65535 之间的有效整数。")
                    return false
                }
                updatedProtos[idx].port = parsedPort
            } else if let existingPort = proto.port, !(1...65535).contains(existingPort) {
                toastManager.showError("\(proto.displayName) 端口必须为 1–65535 之间的有效整数。")
                return false
            }

            if updatedProtos[idx].name.lowercased() == "webdav",
               let resolvedPort = updatedProtos[idx].port,
               let blockedErr = AppsValidation.validateWebDAVPort(resolvedPort, enabled: updatedProtos[idx].enable) {
                toastManager.showError(blockedErr)
                return false
            }
        }

        isSavingNASProtos = true
        defer { isSavingNASProtos = false }

        do {
            try await rpcClient.callVoid(
                module: module,
                method: "set_proto_config",
                params: NASSetProtoConfigParams(protos: updatedProtos),
                timeoutInterval: 30
            )
            let refreshed: NASProtoConfigListResponse = try await rpcClient.call(
                module: module,
                method: "get_proto_config"
            )
            self.nasProtos = refreshed.res
            toastManager.showSuccess("已保存文件服务协议配置")
            return true
        } catch {
            if !AppsErrorMapper.isCancellationError(error) {
                if AppsErrorMapper.errorCode(from: error) == -1 {
                    toastManager.showError("端口被占用，请更换其他端口 [-1]。")
                } else {
                    toastManager.showError("保存协议配置失败：\(error.localizedDescription)")
                }
            }
            return false
        }
    }

    @discardableResult
    func addNASUser(module: String, name: String, password: String) async -> Bool {
        if let usernameErr = AppsValidation.validateNASUsername(
            name,
            adminUsername: nasAdminUsername,
            existingUsers: nasUsers,
            isEditing: false
        ) {
            toastManager.showError(usernameErr)
            return false
        }
        if let pwdErr = AppsValidation.validateNASPassword(password) {
            toastManager.showError(pwdErr)
            return false
        }

        isMutatingNASUser = true
        defer { isMutatingNASUser = false }

        do {
            try await rpcClient.callVoid(
                module: module,
                method: "add_user",
                params: NASUserMutationParams(name: name, password: password)
            )
            await refreshNASUsers(module: module)
            toastManager.showSuccess("已添加用户 \(name)")
            return true
        } catch {
            if !AppsErrorMapper.isCancellationError(error) {
                toastManager.showError("添加用户失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func updateNASUserPassword(module: String, name: String, password: String) async -> Bool {
        if let pwdErr = AppsValidation.validateNASPassword(password) {
            toastManager.showError(pwdErr)
            return false
        }

        isMutatingNASUser = true
        defer { isMutatingNASUser = false }

        do {
            try await rpcClient.callVoid(
                module: module,
                method: "set_user_pwd",
                params: NASUserMutationParams(name: name, password: password)
            )
            await refreshNASUsers(module: module)
            toastManager.showSuccess("已更新用户 \(name) 的密码")
            return true
        } catch {
            if !AppsErrorMapper.isCancellationError(error) {
                toastManager.showError("修改用户密码失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func removeNASUser(module: String, name: String?, removeAll: Bool = false) async -> Bool {
        let params: NASRemoveUserParams
        if removeAll {
            params = .removeAll
        } else if let name, !name.isEmpty {
            params = NASRemoveUserParams(name: name)
        } else {
            return false
        }

        isMutatingNASUser = true
        defer { isMutatingNASUser = false }

        do {
            try await rpcClient.callVoid(
                module: module,
                method: "remove_user",
                params: params
            )
            await refreshNASUsers(module: module)
            await refreshNASShares(module: module)
            toastManager.showSuccess(removeAll ? "已删除所有用户" : "已删除用户 \(name ?? "")")
            return true
        } catch {
            if !AppsErrorMapper.isCancellationError(error) {
                toastManager.showError("删除用户失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func loadNASDirectory(module: String, path: String) async -> [NASFileEntry] {
        nasLoadingDirectories.insert(path)
        defer { nasLoadingDirectories.remove(path) }

        do {
            let resp: NASFileListResponse = try await rpcClient.call(
                module: module,
                method: "get_file_list",
                params: NASGetFileListParams(path: path)
            )
            nasDirectoryCache[path] = resp.files
            return resp.files
        } catch {
            if !AppsErrorMapper.isCancellationError(error) {
                toastManager.showError("读取目录失败：\(error.localizedDescription)")
            }
            return nasDirectoryCache[path] ?? []
        }
    }

    @discardableResult
    func addNASShare(module: String, params: NASAddShareParams) async -> Bool {
        guard !params.file.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            toastManager.showError("请选择要共享的文件夹路径。")
            return false
        }
        if nasShares.first(where: { $0.n == params.file })?.protos.contains(where: { $0.name == params.proto }) == true {
            toastManager.showError("该目录已存在 \(params.proto.uppercased()) 共享。")
            return false
        }
        if let nameErr = AppsValidation.validateNASShareName(
            params.shareName ?? "",
            proto: params.proto,
            currentShareID: nil,
            existingShares: nasFlattenedShares
        ) {
            toastManager.showError(nameErr)
            return false
        }

        isMutatingNASShare = true
        defer { isMutatingNASShare = false }

        do {
            try await rpcClient.callVoid(
                module: module,
                method: "add_share",
                params: params,
                timeoutInterval: 35
            )
            await refreshNASShares(module: module)
            toastManager.showSuccess("已添加共享文件夹")
            return true
        } catch {
            if !AppsErrorMapper.isCancellationError(error) {
                if AppsErrorMapper.errorCode(from: error) == -2 {
                    toastManager.showError("共享文件夹数量已达上限（最多 10 个）[-2]。")
                } else {
                    toastManager.showError("添加共享失败：\(error.localizedDescription)")
                }
            }
            return false
        }
    }

    @discardableResult
    func updateNASShare(module: String, params: NASSetShareParams) async -> Bool {
        if let nameErr = AppsValidation.validateNASShareName(
            params.shareName ?? "",
            proto: params.proto,
            currentShareID: params.shareID,
            existingShares: nasFlattenedShares
        ) {
            toastManager.showError(nameErr)
            return false
        }

        isMutatingNASShare = true
        defer { isMutatingNASShare = false }

        do {
            try await rpcClient.callVoid(
                module: module,
                method: "set_share",
                params: params,
                timeoutInterval: 35
            )
            await refreshNASShares(module: module)
            toastManager.showSuccess("已更新共享设置")
            return true
        } catch {
            if !AppsErrorMapper.isCancellationError(error) {
                toastManager.showError("更新共享失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func removeNASShare(
        module: String,
        shareID: AppsFlexibleID? = nil,
        proto: String? = nil,
        removeAll: Bool = false
    ) async -> Bool {
        let params: NASRemoveShareParams
        if removeAll {
            params = .removeAll
        } else if let shareID, let proto, !proto.isEmpty {
            params = NASRemoveShareParams(shareID: shareID, proto: proto)
        } else {
            return false
        }

        isMutatingNASShare = true
        defer { isMutatingNASShare = false }

        do {
            try await rpcClient.callVoid(
                module: module,
                method: "remove_share",
                params: params
            )
            await refreshNASShares(module: module)
            toastManager.showSuccess(removeAll ? "已移除所有共享文件夹" : "已移除共享文件夹")
            return true
        } catch {
            if !AppsErrorMapper.isCancellationError(error) {
                toastManager.showError("移除共享失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    private func refreshNASUsers(module: String) async {
        if let resp: NASUserListResponse = try? await rpcClient.call(module: module, method: "get_user_list") {
            self.nasUsers = resp.list
        }
    }

    private func refreshNASShares(module: String) async {
        if let resp: NASShareListResponse = try? await rpcClient.call(module: module, method: "get_share_list") {
            self.nasShares = resp.share
        }
    }

    func startNASDiskPolling(module: String) {
        guard isNASViewActive != false else {
            nasDiskPollBox.cancel()
            return
        }
        let generation = nasDiskPollBox.nextGeneration()
        let interval = timing.nasDiskPollInterval
        let task = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                guard !Task.isCancelled, let self else { break }
                guard self.nasDiskPollBox.isCurrent(generation),
                      self.isNASViewActive != false else { break }
                await self.refreshNASDisks(module: module)
            }
        }
        nasDiskPollBox.setTask(task)
    }

    func stopNASDiskPolling() {
        nasLoadGeneration &+= 1
        nasStopCount &+= 1
        nasDiskPollBox.cancel()
    }
}

private final class AppsPollingTaskBox: @unchecked Sendable {
    private let lock = NSLock()
    private var task: Task<Void, Never>?
    private var generation: Int = 0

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
