import Foundation
import Observation

enum VPNErrorHelper {
    static func isCancellationError(_ error: Error) -> Bool {
        error.isCancellationError
    }

    static func mapMessage(_ error: Error) -> String {
        if let rpcError = error as? RPCError {
            switch rpcError {
            case .apiError(let code, let message):
                switch code {
                case 20001024:
                    return "私钥格式或内容无效（错误码 20001024）。"
                case 20001201:
                    return "压缩包解压失败（错误码 20001201）。"
                case 20001206:
                    return "密钥格式无效（错误码 20001206）。"
                case 20001219:
                    return "上传配置文件过大，超出路由器限制（错误码 20001219）。"
                default:
                    return "\(message)（错误码 \(code)）"
                }
            default:
                return rpcError.localizedDescription
            }
        }
        return error.localizedDescription
    }
}

@MainActor
@Observable
final class VPNViewModel {
    struct TimingConfiguration: Sendable {
        var dashboardPollInterval: Duration

        static let production = TimingConfiguration(
            dashboardPollInterval: .seconds(10)
        )
    }

    let rpcClient: RPCClient
    let toastManager: ToastManager
    private let timing: TimingConfiguration

    // MARK: - F3.1 Dashboard & Policy Routing State

    var tunnelResponse: VPNDashboardTunnelListResponse = VPNDashboardTunnelListResponse()
    var allConfigs: VPNDashboardAllConfigsContainer = VPNDashboardAllConfigsContainer()
    var connectionMethods: VPNDashboardConnectionMethodsResponse = VPNDashboardConnectionMethodsResponse()
    var availableClients: [ClientInfo] = []
    var systemLogText: String = ""
    var domainCheckResult: VPNDashboardCheckDomainResponse?

    var isLoadingDashboard: Bool = false
    var isRefreshingDashboard: Bool = false
    var hasLoadedDashboard: Bool = false
    var dashboardErrorMessage: String?

    var isSavingTunnel: Bool = false
    var isCheckingDomain: Bool = false
    var isLoadingLog: Bool = false

    // MARK: - F3.2 WireGuard Client State

    var wgGroups: [WGClientGroupItem] = []
    var selectedWGGroupID: Int?
    var wgConfigList: WGClientConfigListResponse = WGClientConfigListResponse()
    var wgMaxClient: Int = 1
    var wgPendingUploadCheck: WGClientCheckConfigResponse?
    var wgPendingUploadGroupID: Int?
    var wgProviderUserInfo: WGClientProviderUserInfoResponse?

    var isLoadingWGClient: Bool = false
    var isRefreshingWGClient: Bool = false
    var hasLoadedWGClient: Bool = false
    var wgClientErrorMessage: String?
    var isSavingWGClient: Bool = false
    var isUploadingWGConfig: Bool = false

    // MARK: - F3.2 OpenVPN Client State

    var ovpnGroups: [OVPNClientGroupItem] = []
    var selectedOVPNGroupID: Int?
    var ovpnConfigList: OVPNClientConfigListResponse = OVPNClientConfigListResponse()
    var ovpnPendingUploadCheck: OVPNClientCheckConfigResponse?
    var ovpnPendingUploadGroupID: Int?

    var isLoadingOVPNClient: Bool = false
    var isRefreshingOVPNClient: Bool = false
    var hasLoadedOVPNClient: Bool = false
    var ovpnClientErrorMessage: String?
    var isSavingOVPNClient: Bool = false
    var isUploadingOVPNConfig: Bool = false

    // MARK: - Generations & Polling

    @ObservationIgnored private var dashboardLoadGeneration: Int = 0
    @ObservationIgnored private var wgLoadGeneration: Int = 0
    @ObservationIgnored private var wgConfigLoadGeneration: Int = 0
    @ObservationIgnored private var ovpnLoadGeneration: Int = 0
    @ObservationIgnored private var ovpnConfigLoadGeneration: Int = 0
    @ObservationIgnored private let dashboardPollBox = PollingTaskBox()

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
        dashboardPollBox.cancel()
    }

    // MARK: - Computed Helpers

    var defaultTunnelFallbackEnabled: Bool {
        tunnelResponse.defaultTunnels.first?.enabled ?? true
    }

    var canAddTunnel: Bool {
        tunnelResponse.tunnels.count < max(1, tunnelResponse.maxTunnels)
    }

    var selectedWGGroup: WGClientGroupItem? {
        guard let selectedWGGroupID else { return wgGroups.first }
        return wgGroups.first(where: { $0.groupID == selectedWGGroupID }) ?? wgGroups.first
    }

    var selectedOVPNGroup: OVPNClientGroupItem? {
        guard let selectedOVPNGroupID else { return ovpnGroups.first }
        return ovpnGroups.first(where: { $0.groupID == selectedOVPNGroupID }) ?? ovpnGroups.first
    }

    // MARK: - F3.1 Dashboard & Policy Routing (`vpn-client.*`)

    func loadDashboardData(isBackgroundRefresh: Bool = false) async {
        dashboardLoadGeneration &+= 1
        let loadGen = dashboardLoadGeneration

        if isBackgroundRefresh {
            isRefreshingDashboard = true
        } else {
            if !hasLoadedDashboard {
                isLoadingDashboard = true
            }
            dashboardErrorMessage = nil
        }

        defer {
            if dashboardLoadGeneration == loadGen {
                isLoadingDashboard = false
                isRefreshingDashboard = false
            }
        }

        do {
            async let tunnelTask: VPNDashboardTunnelListResponse = rpcClient.call(
                module: "vpn-client",
                method: "get_tunnel"
            )
            async let configsTask: VPNDashboardAllConfigListResponse = rpcClient.call(
                module: "vpn-client",
                method: "get_all_config_list"
            )
            async let methodsTask: VPNDashboardConnectionMethodsResponse = rpcClient.call(
                module: "vpn-client",
                method: "get_connection_methods"
            )

            let (tunnels, configsResp, methods) = try await (tunnelTask, configsTask, methodsTask)
            guard !Task.isCancelled, dashboardLoadGeneration == loadGen else { return }

            if self.tunnelResponse != tunnels {
                self.tunnelResponse = tunnels
            }
            if self.allConfigs != configsResp.configs {
                self.allConfigs = configsResp.configs
            }
            if self.connectionMethods != methods {
                self.connectionMethods = methods
            }

            if let clientsResp: ClientsListResponse = try? await rpcClient.call(
                module: "clients",
                method: "get_list"
            ) {
                guard !Task.isCancelled, dashboardLoadGeneration == loadGen else { return }
                if self.availableClients != clientsResp.clients {
                    self.availableClients = clientsResp.clients
                }
            }

            if !self.hasLoadedDashboard { self.hasLoadedDashboard = true }
            if self.dashboardErrorMessage != nil { self.dashboardErrorMessage = nil }
        } catch {
            guard !VPNErrorHelper.isCancellationError(error), dashboardLoadGeneration == loadGen else { return }
            let message = VPNErrorHelper.mapMessage(error)
            self.dashboardErrorMessage = message
            if isBackgroundRefresh || hasLoadedDashboard {
                toastManager.showError("加载 VPN 策略与连接失败：\(message)")
            }
        }
    }

    func startDashboardPolling() {
        let interval = timing.dashboardPollInterval
        let generation = dashboardPollBox.nextGeneration()
        let task = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                guard !Task.isCancelled, let self, self.dashboardPollBox.isCurrent(generation) else { return }
                if let resp: VPNDashboardTunnelListResponse = try? await self.rpcClient.call(
                    module: "vpn-client",
                    method: "get_tunnel"
                ) {
                    guard !Task.isCancelled, self.dashboardPollBox.isCurrent(generation) else { return }
                    if self.tunnelResponse != resp {
                        self.tunnelResponse = resp
                    }
                }
            }
        }
        dashboardPollBox.setTask(task)
    }

    func stopDashboardPolling() {
        dashboardPollBox.cancel()
    }

    @discardableResult
    func addTunnel(
        name: String,
        from: VPNDashboardPolicyFrom,
        to: VPNDashboardPolicyTo,
        via: VPNDashboardPolicyVia,
        enabled: Bool = true
    ) async -> Bool {
        if !canAddTunnel {
            toastManager.showError("已达到最大策略隧道数量限制（\(tunnelResponse.maxTunnels)）。")
            return false
        }
        let existingNames = tunnelResponse.tunnels.map(\.name)
        let resolvedName: String
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            resolvedName = nextAutoTunnelName(existing: existingNames)
        } else {
            if let err = VPNValidation.validateTunnelName(trimmed, existingNames: existingNames) {
                toastManager.showError(err)
                return false
            }
            resolvedName = trimmed
        }

        isSavingTunnel = true
        defer { isSavingTunnel = false }

        do {
            let params = VPNDashboardAddTunnelParams(
                name: resolvedName,
                from: from,
                to: to,
                via: via,
                enabled: enabled
            )
            try await rpcClient.callVoid(
                module: "vpn-client",
                method: "add_tunnel",
                params: params,
                timeoutInterval: 30
            )
            toastManager.showSuccess("已添加策略隧道“\(resolvedName)”")
            await loadDashboardData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("添加策略隧道失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    @discardableResult
    func updateTunnel(
        tunnelID: Int,
        name: String? = nil,
        currentName: String? = nil,
        enabled: Bool? = nil,
        from: VPNDashboardPolicyFrom? = nil,
        to: VPNDashboardPolicyTo? = nil,
        via: VPNDashboardPolicyVia? = nil
    ) async -> Bool {
        if let name {
            let existingNames = tunnelResponse.tunnels.map(\.name)
            if let err = VPNValidation.validateTunnelName(name, existingNames: existingNames, currentName: currentName) {
                toastManager.showError(err)
                return false
            }
        }

        isSavingTunnel = true
        defer { isSavingTunnel = false }

        do {
            let params = VPNDashboardSetTunnelParams(
                tunnelID: tunnelID,
                name: name?.trimmingCharacters(in: .whitespacesAndNewlines),
                enabled: enabled,
                from: from,
                to: to,
                via: via
            )
            try await rpcClient.callVoid(
                module: "vpn-client",
                method: "set_tunnel",
                params: params,
                timeoutInterval: 30
            )
            toastManager.showSuccess("策略隧道设置已应用")
            await loadDashboardData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("更新策略隧道失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    @discardableResult
    func toggleTunnel(_ tunnel: VPNDashboardTunnel, enabled: Bool) async -> Bool {
        await updateTunnel(
            tunnelID: tunnel.tunnelID,
            enabled: enabled,
            via: tunnel.via
        )
    }

    @discardableResult
    func removeTunnel(_ tunnel: VPNDashboardTunnel) async -> Bool {
        isSavingTunnel = true
        defer { isSavingTunnel = false }

        do {
            try await rpcClient.callVoid(
                module: "vpn-client",
                method: "remove_tunnel",
                params: VPNDashboardRemoveTunnelParams(tunnelID: tunnel.tunnelID),
                timeoutInterval: 30
            )
            toastManager.showSuccess("已删除策略隧道“\(tunnel.name)”")
            await loadDashboardData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("删除策略隧道失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    @discardableResult
    func reorderTunnels(_ orderedTunnels: [VPNDashboardTunnel]) async -> Bool {
        let idList = orderedTunnels.compactMap(\.cfgID).filter { !$0.isEmpty }
        guard !idList.isEmpty else {
            toastManager.showError("当前隧道缺少 UCI 配置 ID，无法排序。")
            return false
        }

        isSavingTunnel = true
        defer { isSavingTunnel = false }

        do {
            try await rpcClient.callVoid(
                module: "vpn-client",
                method: "order_tunnel",
                params: VPNDashboardOrderTunnelParams(idList: idList),
                timeoutInterval: 30
            )
            toastManager.showSuccess("隧道优先级已更新")
            await loadDashboardData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("调整优先级失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    @discardableResult
    func setDefaultTunnelFallback(enabled: Bool) async -> Bool {
        isSavingTunnel = true
        defer { isSavingTunnel = false }

        do {
            try await rpcClient.callVoid(
                module: "vpn-client",
                method: "set_default_tunnel",
                params: VPNDashboardSetDefaultTunnelParams(enabled: enabled),
                timeoutInterval: 30
            )
            toastManager.showSuccess(enabled ? "其他流量允许走非 VPN 链路" : "已开启全局兜底拦截（Block Non-VPN）")
            await loadDashboardData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("保存默认流量策略失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    @discardableResult
    func saveTunnelOptions(
        tunnelID: Int,
        mtu: Int,
        localAccess: Bool,
        masq: Bool,
        servicePolicy: Bool,
        killswitch: Bool
    ) async -> Bool {
        if let err = VPNValidation.validateMTU(mtu, allowZero: true, min: 68, max: 65535) {
            toastManager.showError(err)
            return false
        }

        isSavingTunnel = true
        defer { isSavingTunnel = false }

        do {
            let params = VPNDashboardSetOptionsParams(
                tunnelID: tunnelID,
                mtu: mtu,
                localAccess: localAccess,
                masq: masq,
                servicePolicy: servicePolicy,
                killswitch: killswitch
            )
            try await rpcClient.callVoid(
                module: "vpn-client",
                method: "set_options",
                params: params,
                timeoutInterval: 30
            )
            toastManager.showSuccess("隧道高级选项已保存")
            await loadDashboardData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("保存隧道选项失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    func checkDomainOnline(url: String) async {
        let trimmed = url.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, URL(string: trimmed) != nil else {
            toastManager.showError("请输入有效的规则订阅 URL。")
            return
        }

        isCheckingDomain = true
        defer { isCheckingDomain = false }

        do {
            let result: VPNDashboardCheckDomainResponse = try await rpcClient.call(
                module: "vpn-client",
                method: "check_domain_online",
                params: VPNDashboardCheckDomainParams(url: trimmed),
                timeoutInterval: 30
            )
            self.domainCheckResult = result
            toastManager.showInfo("域名检查完成：成功 \(result.success) 条，失败 \(result.failed) 条")
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("在线域名检查失败：\(VPNErrorHelper.mapMessage(error))")
            }
        }
    }

    @discardableResult
    func setTapS2S(enabled: Bool, groupID: Int, clientID: Int) async -> Bool {
        isSavingTunnel = true
        defer { isSavingTunnel = false }

        do {
            try await rpcClient.callVoid(
                module: "vpn-client",
                method: "set_tap_s2s",
                params: VPNDashboardSetTapS2SParams(enabled: enabled, groupID: groupID, clientID: clientID),
                timeoutInterval: 30
            )
            toastManager.showSuccess(enabled ? "已开启 TAP-S2S" : "已关闭 TAP-S2S")
            await loadDashboardData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("操作 TAP-S2S 失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    @discardableResult
    func stopTunnel(tunnelID: Int?, groupID: Int? = nil) async -> Bool {
        isSavingTunnel = true
        defer { isSavingTunnel = false }

        do {
            try await rpcClient.callVoid(
                module: "vpn-client",
                method: "stop",
                params: VPNDashboardStopParams(tunnelID: tunnelID, groupID: groupID),
                timeoutInterval: 30
            )
            toastManager.showSuccess("已断开 VPN 隧道")
            await loadDashboardData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("停止隧道失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    func fetchSystemLog(module: String, lines: Int = 20) async {
        isLoadingLog = true
        defer { isLoadingLog = false }

        do {
            let resp: VPNLogReadResponse = try await rpcClient.call(
                module: "logread",
                method: "get_system_log",
                params: VPNLogReadParams(module: module, lines: lines)
            )
            self.systemLogText = resp.log
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("读取日志失败：\(VPNErrorHelper.mapMessage(error))")
            }
        }
    }

    private func nextAutoTunnelName(existing: [String]) -> String {
        var idx = 1
        while existing.contains("Tunnel \(idx)") {
            idx += 1
        }
        return "Tunnel \(idx)"
    }

    // MARK: - F3.2 WireGuard Client (`wg-client.*` & `wg_client.*`)

    func loadWGClientData(isBackgroundRefresh: Bool = false) async {
        wgLoadGeneration &+= 1
        let loadGen = wgLoadGeneration

        if isBackgroundRefresh {
            isRefreshingWGClient = true
        } else {
            if !hasLoadedWGClient {
                isLoadingWGClient = true
            }
            wgClientErrorMessage = nil
        }

        defer {
            if wgLoadGeneration == loadGen {
                isLoadingWGClient = false
                isRefreshingWGClient = false
            }
        }

        do {
            async let groupsTask: WGClientGroupListResponse = rpcClient.call(
                module: "wg-client",
                method: "get_group_list"
            )
            async let maxTask: WGClientMaxClientResponse = rpcClient.call(
                module: "wg_client",
                method: "get_max_client"
            )
            let groupsResp = try await groupsTask
            let maxResp = (try? await maxTask) ?? WGClientMaxClientResponse(maxClient: 1)
            guard !Task.isCancelled, wgLoadGeneration == loadGen else { return }

            self.wgGroups = groupsResp.groups
            self.wgMaxClient = maxResp.maxClient

            if let currentID = selectedWGGroupID,
               groupsResp.groups.contains(where: { $0.groupID == currentID }) {
                await loadWGConfigs(forGroupID: currentID)
            } else if let firstGroup = groupsResp.groups.first(where: { $0.show || $0.isCustom }) ?? groupsResp.groups.first {
                self.selectedWGGroupID = firstGroup.groupID
                await loadWGConfigs(forGroupID: firstGroup.groupID)
            } else {
                self.selectedWGGroupID = nil
                self.wgConfigList = WGClientConfigListResponse()
                clearPendingWGUpload()
            }

            self.hasLoadedWGClient = true
            self.wgClientErrorMessage = nil
        } catch {
            guard !VPNErrorHelper.isCancellationError(error), wgLoadGeneration == loadGen else { return }
            let message = VPNErrorHelper.mapMessage(error)
            self.wgClientErrorMessage = message
            if isBackgroundRefresh || hasLoadedWGClient {
                toastManager.showError("加载 WireGuard 客户端失败：\(message)")
            }
        }
    }

    func loadWGConfigs(forGroupID groupID: Int) async {
        wgConfigLoadGeneration &+= 1
        let generation = wgConfigLoadGeneration
        if selectedWGGroupID != groupID || wgPendingUploadGroupID != groupID {
            clearPendingWGUpload()
        }
        selectedWGGroupID = groupID
        do {
            let list: WGClientConfigListResponse = try await rpcClient.call(
                module: "wg-client",
                method: "get_config_list",
                params: WGClientGroupIDParams(groupID: groupID)
            )
            guard !Task.isCancelled, wgConfigLoadGeneration == generation else { return }
            self.wgConfigList = list
        } catch {
            if !VPNErrorHelper.isCancellationError(error), wgConfigLoadGeneration == generation {
                toastManager.showError("获取 WireGuard 配置列表失败：\(VPNErrorHelper.mapMessage(error))")
            }
        }
    }

    @discardableResult
    func addWGGroup(name: String) async -> Bool {
        let existing = wgGroups.map(\.groupName)
        if let err = VPNValidation.validateGroupName(name, existingNames: existing) {
            toastManager.showError(err)
            return false
        }

        isSavingWGClient = true
        defer { isSavingWGClient = false }

        do {
            try await rpcClient.callVoid(
                module: "wg-client",
                method: "add_group",
                params: WGClientAddGroupParams(groupName: name.trimmingCharacters(in: .whitespacesAndNewlines))
            )
            toastManager.showSuccess("已创建 WireGuard 分组")
            await loadWGClientData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("创建分组失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    @discardableResult
    func renameWGGroup(groupID: Int, name: String, currentName: String) async -> Bool {
        let existing = wgGroups.map(\.groupName)
        if let err = VPNValidation.validateGroupName(name, existingNames: existing, currentName: currentName) {
            toastManager.showError(err)
            return false
        }

        isSavingWGClient = true
        defer { isSavingWGClient = false }

        do {
            try await rpcClient.callVoid(
                module: "wg-client",
                method: "set_group",
                params: WGClientSetGroupParams(
                    groupID: groupID,
                    groupName: name.trimmingCharacters(in: .whitespacesAndNewlines),
                    show: nil
                )
            )
            toastManager.showSuccess("分组名称已更新")
            await loadWGClientData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("重命名分组失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    @discardableResult
    func removeWGGroup(groupID: Int) async -> Bool {
        isSavingWGClient = true
        defer { isSavingWGClient = false }

        do {
            try await rpcClient.callVoid(
                module: "wg-client",
                method: "remove_group",
                params: WGClientGroupIDParams(groupID: groupID)
            )
            if selectedWGGroupID == groupID {
                selectedWGGroupID = nil
            }
            if wgPendingUploadGroupID == groupID || selectedWGGroupID == nil {
                clearPendingWGUpload()
            }
            toastManager.showSuccess("已删除 WireGuard 分组")
            await loadWGClientData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("删除分组失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    /// Generates a WireGuard keypair or derives the public key using `wg_client.gen_key`.
    func generateWGKeypair(privateKey: String = "") async -> WGClientGenKeyResponse? {
        do {
            let resp: WGClientGenKeyResponse = try await rpcClient.call(
                module: "wg_client",
                method: "gen_key",
                params: WGClientGenKeyParams(privateKey: privateKey)
            )
            return resp
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("生成密钥失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return nil
        }
    }

    @discardableResult
    func saveWGPeer(
        groupID: Int,
        peerID: Int?,
        name: String,
        currentName: String? = nil,
        addressV4: String,
        addressV6: String,
        privateKey: String,
        listenPort: Int?,
        dns: String,
        mtu: Int?,
        allowedIPs: String,
        endPoint: String,
        persistentKeepalive: Int?,
        publicKey: String,
        presharedKeyEnable: Bool,
        presharedKey: String,
        amnezia: String,
        includeAmnezia: Bool
    ) async -> Bool {
        let existingNames = wgConfigList.peers.map(\.name)
        if let err = VPNValidation.validateConfigName(name, existingNames: existingNames, currentName: currentName) {
            toastManager.showError(err)
            return false
        }
        guard VPNValidation.isValidBase64Key(privateKey) else {
            toastManager.showError("PrivateKey 必须是有效的 44 位 Base64 WireGuard 密钥。")
            return false
        }
        guard VPNValidation.isValidBase64Key(publicKey) else {
            toastManager.showError("PublicKey 必须是有效的 44 位 Base64 WireGuard 密钥。")
            return false
        }
        if presharedKeyEnable, !presharedKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           !VPNValidation.isValidBase64Key(presharedKey) {
            toastManager.showError("PresharedKey 必须是有效的 44 位 Base64 密钥。")
            return false
        }
        if let listenPort, !VPNValidation.isValidPort(listenPort) {
            toastManager.showError("ListenPort 必须介于 1...65535。")
            return false
        }
        if let ka = persistentKeepalive, !(1...65535).contains(ka) {
            toastManager.showError("PersistentKeepalive 必须介于 1...65535。")
            return false
        }
        if let err = VPNValidation.validateMTU(mtu, allowZero: false, min: 68, max: 65535) {
            toastManager.showError(err)
            return false
        }
        if includeAmnezia, let err = VPNValidation.validateAmnezia(amnezia) {
            toastManager.showError(err)
            return false
        }
        if endPoint.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            toastManager.showError("Endpoint 不能为空。")
            return false
        }
        let trimmedAddressV4 = addressV4.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedAddressV4.isEmpty && !VPNValidation.isValidIPv4CIDR(trimmedAddressV4) && !VPNValidation.isValidIPv4(trimmedAddressV4) {
            toastManager.showError("Address (IPv4) 格式无效（示例：10.0.0.2/32）。")
            return false
        }
        let trimmedAddressV6 = addressV6.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedAddressV6.isEmpty && !VPNValidation.isValidIPv6CIDR(trimmedAddressV6) && !VPNValidation.isValidIPv6(trimmedAddressV6) {
            toastManager.showError("Address (IPv6) 格式无效（示例：fd00::2/128）。")
            return false
        }
        let trimmedDNS = dns.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedDNS.isEmpty {
            let dnsParts = trimmedDNS.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            for entry in dnsParts where !VPNValidation.isValidIPv4(entry) && !VPNValidation.isValidIPv6(entry) {
                toastManager.showError("DNS 地址格式无效：\(entry)")
                return false
            }
        }
        let trimmedAllowedIPs = allowedIPs.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedAllowedIPs.isEmpty {
            let cidrParts = trimmedAllowedIPs.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            for entry in cidrParts where !VPNValidation.isValidIPv4CIDR(entry) && !VPNValidation.isValidIPv6CIDR(entry) && !VPNValidation.isValidIPv4(entry) && !VPNValidation.isValidIPv6(entry) {
                toastManager.showError("AllowedIPs 格式无效：\(entry)")
                return false
            }
        }

        guard !isSavingWGClient else { return false }
        isSavingWGClient = true
        defer { isSavingWGClient = false }

        let params = WGClientSavePeerParams(
            groupID: groupID,
            peerID: peerID,
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            addressV4: addressV4.trimmingCharacters(in: .whitespacesAndNewlines),
            addressV6: addressV6.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : addressV6.trimmingCharacters(in: .whitespacesAndNewlines),
            privateKey: privateKey.trimmingCharacters(in: .whitespacesAndNewlines),
            listenPort: listenPort,
            dns: dns.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : dns.trimmingCharacters(in: .whitespacesAndNewlines),
            mtu: mtu,
            allowedIPs: allowedIPs.trimmingCharacters(in: .whitespacesAndNewlines),
            endPoint: endPoint.trimmingCharacters(in: .whitespacesAndNewlines),
            persistentKeepalive: persistentKeepalive,
            publicKey: publicKey.trimmingCharacters(in: .whitespacesAndNewlines),
            presharedKeyEnable: presharedKeyEnable,
            presharedKey: presharedKeyEnable ? presharedKey.trimmingCharacters(in: .whitespacesAndNewlines) : nil,
            amnezia: includeAmnezia && !amnezia.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? amnezia.trimmingCharacters(in: .whitespacesAndNewlines)
                : nil
        )

        do {
            try await rpcClient.callVoid(
                module: "wg-client",
                method: peerID == nil ? "add_config" : "set_config",
                params: params
            )
            toastManager.showSuccess(peerID == nil ? "已添加 WireGuard 节点" : "WireGuard 节点已更新")
            await loadWGClientData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("保存 WireGuard 节点失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    func clearPendingWGUpload() {
        wgPendingUploadCheck = nil
        wgPendingUploadGroupID = nil
    }

    func clearPendingOVPNUpload() {
        ovpnPendingUploadCheck = nil
        ovpnPendingUploadGroupID = nil
    }

    @discardableResult
    func uploadWGConfigFile(filename: String, data: Data, groupID: Int) async -> WGClientCheckConfigResponse? {
        let sanitized = VPNValidation.sanitizeUploadFilename(filename)
        clearPendingWGUpload()
        isUploadingWGConfig = true
        defer { isUploadingWGConfig = false }

        do {
            try await rpcClient.uploadData(
                toRemotePath: "/tmp/wg_upload/\(sanitized)",
                filename: sanitized,
                data: data,
                timeoutInterval: 60
            )
            let checkRes: WGClientCheckConfigResponse = try await rpcClient.call(
                module: "wg-client",
                method: "check_config",
                params: WGClientCheckConfigParams(filename: sanitized, groupID: groupID),
                timeoutInterval: 300
            )
            if let unzipErr = checkRes.unzipErrCode, unzipErr != 0 {
                clearPendingWGUpload()
                if unzipErr == 20001219 {
                    toastManager.showError("上传的配置文件超出大小限制（错误码 20001219）。")
                } else {
                    toastManager.showError("解压配置文件失败（错误码 \(String(unzipErr))）。")
                }
                return checkRes
            }
            self.wgPendingUploadCheck = checkRes
            self.wgPendingUploadGroupID = groupID
            if !checkRes.passed.isEmpty && checkRes.unpassed.isEmpty && !checkRes.conflict {
                await confirmWGUpload(groupID: groupID)
            }
            return checkRes
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("上传 WireGuard 配置失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return nil
        }
    }

    @discardableResult
    func confirmWGUpload(groupID: Int) async -> Bool {
        isUploadingWGConfig = true
        defer { isUploadingWGConfig = false }

        do {
            try await rpcClient.callVoid(
                module: "wg-client",
                method: "confirm_config",
                params: WGClientGroupIDParams(groupID: groupID),
                timeoutInterval: 300
            )
            self.wgPendingUploadCheck = nil
            self.wgPendingUploadGroupID = nil
            toastManager.showSuccess("WireGuard 配置已导入")
            await loadWGClientData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("确认导入失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    @discardableResult
    func deleteWGPeers(groupID: Int, peerID: Int? = nil, clearAll: Bool = false) async -> Bool {
        isSavingWGClient = true
        defer { isSavingWGClient = false }

        do {
            try await rpcClient.callVoid(
                module: "wg-client",
                method: "clear_config_list",
                params: WGClientClearConfigParams(groupID: groupID, peerID: peerID, clearAll: clearAll)
            )
            if clearAll && wgPendingUploadGroupID == groupID {
                clearPendingWGUpload()
            }
            toastManager.showSuccess(clearAll ? "已清空分组配置" : "已删除 WireGuard 节点")
            await loadWGClientData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("删除配置失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    @discardableResult
    func createWGProviderAccount(groupID: Int, username: String, password: String) async -> Bool {
        isSavingWGClient = true
        defer { isSavingWGClient = false }

        do {
            try await rpcClient.callVoid(
                module: "wg_client",
                method: "create_provider_account",
                params: WGClientProviderAccountParams(groupID: groupID, username: username, password: password)
            )
            toastManager.showSuccess("服务商账号已绑定")
            await loadWGClientData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("登录服务商失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    func updateWGProviderConfig(group: WGClientGroupItem) async {
        isSavingWGClient = true
        defer { isSavingWGClient = false }

        do {
            if group.isThirdPartyAzireOrMullvad {
                try await rpcClient.callVoid(
                    module: "wg-client",
                    method: "get_recommend_config",
                    params: WGClientGroupIDParams(groupID: group.groupID),
                    timeoutInterval: 180
                )
            } else {
                try await rpcClient.callVoid(
                    module: "wg_client",
                    method: "update_provider_config",
                    params: WGClientProviderUpdateParams(groupID: group.groupID, updateAll: true),
                    timeoutInterval: 180
                )
            }
            toastManager.showSuccess("已同步服务商配置")
            await loadWGClientData(isBackgroundRefresh: true)
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("拉取服务商配置失败：\(VPNErrorHelper.mapMessage(error))")
            }
        }
    }

    func clearWGUserPass(groupID: Int) async {
        isSavingWGClient = true
        defer { isSavingWGClient = false }

        do {
            try await rpcClient.callVoid(
                module: "wg-client",
                method: "clear_user_pass",
                params: WGClientGroupIDParams(groupID: groupID)
            )
            if wgPendingUploadGroupID == groupID {
                clearPendingWGUpload()
            }
            toastManager.showSuccess("已退出服务商账号")
            await loadWGClientData(isBackgroundRefresh: true)
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("退出账号失败：\(VPNErrorHelper.mapMessage(error))")
            }
        }
    }

    // MARK: - F3.2 OpenVPN Client (`ovpn-client.*` & `ovpn_client.*`)

    func loadOVPNClientData(isBackgroundRefresh: Bool = false) async {
        ovpnLoadGeneration &+= 1
        let loadGen = ovpnLoadGeneration

        if isBackgroundRefresh {
            isRefreshingOVPNClient = true
        } else {
            if !hasLoadedOVPNClient {
                isLoadingOVPNClient = true
            }
            ovpnClientErrorMessage = nil
        }

        defer {
            if ovpnLoadGeneration == loadGen {
                isLoadingOVPNClient = false
                isRefreshingOVPNClient = false
            }
        }

        do {
            let groupsResp: OVPNClientGroupListResponse = try await rpcClient.call(
                module: "ovpn-client",
                method: "get_group_list"
            )
            guard !Task.isCancelled, ovpnLoadGeneration == loadGen else { return }
            self.ovpnGroups = groupsResp.groups

            if let currentID = selectedOVPNGroupID,
               groupsResp.groups.contains(where: { $0.groupID == currentID }) {
                await loadOVPNConfigs(forGroupID: currentID)
            } else if let firstGroup = groupsResp.groups.first(where: { $0.show || !$0.isProvider }) ?? groupsResp.groups.first {
                self.selectedOVPNGroupID = firstGroup.groupID
                await loadOVPNConfigs(forGroupID: firstGroup.groupID)
            } else {
                self.selectedOVPNGroupID = nil
                self.ovpnConfigList = OVPNClientConfigListResponse()
                clearPendingOVPNUpload()
            }

            self.hasLoadedOVPNClient = true
            self.ovpnClientErrorMessage = nil
        } catch {
            guard !VPNErrorHelper.isCancellationError(error), ovpnLoadGeneration == loadGen else { return }
            let message = VPNErrorHelper.mapMessage(error)
            self.ovpnClientErrorMessage = message
            if isBackgroundRefresh || hasLoadedOVPNClient {
                toastManager.showError("加载 OpenVPN 客户端失败：\(message)")
            }
        }
    }

    func loadOVPNConfigs(forGroupID groupID: Int) async {
        ovpnConfigLoadGeneration &+= 1
        let generation = ovpnConfigLoadGeneration
        if selectedOVPNGroupID != groupID || ovpnPendingUploadGroupID != groupID {
            clearPendingOVPNUpload()
        }
        selectedOVPNGroupID = groupID
        do {
            let list: OVPNClientConfigListResponse = try await rpcClient.call(
                module: "ovpn-client",
                method: "get_config_list",
                params: OVPNClientGroupIDParams(groupID: groupID),
                timeoutInterval: 30
            )
            guard !Task.isCancelled, ovpnConfigLoadGeneration == generation else { return }
            self.ovpnConfigList = list
        } catch {
            if !VPNErrorHelper.isCancellationError(error), ovpnConfigLoadGeneration == generation {
                toastManager.showError("获取 OpenVPN 配置列表失败：\(VPNErrorHelper.mapMessage(error))")
            }
        }
    }

    @discardableResult
    func addOVPNGroup(name: String) async -> Bool {
        let existing = ovpnGroups.map(\.groupName)
        if let err = VPNValidation.validateGroupName(name, existingNames: existing) {
            toastManager.showError(err)
            return false
        }

        isSavingOVPNClient = true
        defer { isSavingOVPNClient = false }

        do {
            try await rpcClient.callVoid(
                module: "ovpn-client",
                method: "add_group",
                params: OVPNClientAddGroupParams(groupName: name.trimmingCharacters(in: .whitespacesAndNewlines))
            )
            toastManager.showSuccess("已创建 OpenVPN 分组")
            await loadOVPNClientData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("创建分组失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    @discardableResult
    func updateOVPNGroup(
        groupID: Int,
        groupName: String? = nil,
        currentName: String? = nil,
        username: String? = nil,
        password: String? = nil,
        askpass: String? = nil,
        workMode: String? = nil
    ) async -> Bool {
        if let groupName {
            let existing = ovpnGroups.map(\.groupName)
            if let err = VPNValidation.validateGroupName(groupName, existingNames: existing, currentName: currentName) {
                toastManager.showError(err)
                return false
            }
        }

        isSavingOVPNClient = true
        defer { isSavingOVPNClient = false }

        do {
            let params = OVPNClientSetGroupParams(
                groupID: groupID,
                groupName: groupName?.trimmingCharacters(in: .whitespacesAndNewlines),
                username: username,
                password: password,
                askpass: askpass,
                workMode: workMode,
                show: nil
            )
            try await rpcClient.callVoid(
                module: "ovpn-client",
                method: "set_group",
                params: params
            )
            toastManager.showSuccess("OpenVPN 分组设置已更新")
            await loadOVPNClientData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("更新分组失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    @discardableResult
    func removeOVPNGroup(groupID: Int) async -> Bool {
        isSavingOVPNClient = true
        defer { isSavingOVPNClient = false }

        do {
            try await rpcClient.callVoid(
                module: "ovpn-client",
                method: "remove_group",
                params: OVPNClientGroupIDParams(groupID: groupID)
            )
            if selectedOVPNGroupID == groupID {
                selectedOVPNGroupID = nil
            }
            if ovpnPendingUploadGroupID == groupID || selectedOVPNGroupID == nil {
                clearPendingOVPNUpload()
            }
            toastManager.showSuccess("已删除 OpenVPN 分组")
            await loadOVPNClientData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("删除分组失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    @discardableResult
    func renameOVPNConfig(groupID: Int, clientID: Int, newName: String, currentName: String) async -> Bool {
        let existing = ovpnConfigList.clients.map(\.name)
        if let err = VPNValidation.validateConfigName(newName, existingNames: existing, currentName: currentName) {
            toastManager.showError(err)
            return false
        }

        isSavingOVPNClient = true
        defer { isSavingOVPNClient = false }

        do {
            try await rpcClient.callVoid(
                module: "ovpn_client",
                method: "set_config_name",
                params: OVPNClientSetConfigNameParams(
                    groupID: groupID,
                    clientID: clientID,
                    name: newName.trimmingCharacters(in: .whitespacesAndNewlines)
                )
            )
            toastManager.showSuccess("配置名称已修改")
            await loadOVPNClientData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("重命名配置失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    @discardableResult
    func uploadOVPNConfigFile(filename: String, data: Data, groupID: Int) async -> OVPNClientCheckConfigResponse? {
        let sanitized = VPNValidation.sanitizeUploadFilename(filename)
        clearPendingOVPNUpload()
        isUploadingOVPNConfig = true
        defer { isUploadingOVPNConfig = false }

        do {
            try await rpcClient.uploadData(
                toRemotePath: "/tmp/ovpn_upload/\(sanitized)",
                filename: sanitized,
                data: data,
                timeoutInterval: 60
            )
            let checkRes: OVPNClientCheckConfigResponse = try await rpcClient.call(
                module: "ovpn-client",
                method: "check_config",
                params: OVPNClientCheckConfigParams(filename: sanitized, groupID: groupID),
                timeoutInterval: 300
            )
            if let unzipErr = checkRes.unzipErrCode, unzipErr != 0 {
                clearPendingOVPNUpload()
                toastManager.showError("解压 OpenVPN 配置失败（错误码 \(String(unzipErr))）。")
                return checkRes
            }
            self.ovpnPendingUploadCheck = checkRes
            self.ovpnPendingUploadGroupID = groupID
            if !checkRes.requiresAskpass && !checkRes.requiresAuth && !checkRes.conflict && checkRes.rootcertStatus == 0 && !checkRes.passed.isEmpty && checkRes.unpassed.isEmpty {
                await confirmOVPNUpload(groupID: groupID)
            }
            return checkRes
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("上传 OpenVPN 配置失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return nil
        }
    }

    @discardableResult
    func confirmOVPNUpload(
        groupID: Int,
        groupName: String? = nil,
        askpass: String? = nil,
        username: String? = nil,
        password: String? = nil
    ) async -> Bool {
        isUploadingOVPNConfig = true
        defer { isUploadingOVPNConfig = false }

        do {
            if askpass != nil || username != nil || password != nil {
                try await rpcClient.callVoid(
                    module: "ovpn-client",
                    method: "set_group",
                    params: OVPNClientSetGroupParams(
                        groupID: groupID,
                        groupName: groupName,
                        username: username,
                        password: password,
                        askpass: askpass,
                        workMode: nil,
                        show: nil
                    )
                )
            }
            try await rpcClient.callVoid(
                module: "ovpn-client",
                method: "confirm_config",
                params: OVPNClientGroupIDParams(groupID: groupID),
                timeoutInterval: 300
            )
            self.ovpnPendingUploadCheck = nil
            self.ovpnPendingUploadGroupID = nil
            toastManager.showSuccess("OpenVPN 配置已导入")
            await loadOVPNClientData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("确认 OpenVPN 导入失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    @discardableResult
    func deleteOVPNConfigs(groupID: Int, clientID: Int? = nil, clearAll: Bool = false) async -> Bool {
        isSavingOVPNClient = true
        defer { isSavingOVPNClient = false }

        do {
            try await rpcClient.callVoid(
                module: "ovpn-client",
                method: "clear_config_list",
                params: OVPNClientClearConfigParams(groupID: groupID, clientID: clientID, clearAll: clearAll)
            )
            if clearAll && ovpnPendingUploadGroupID == groupID {
                clearPendingOVPNUpload()
            }
            toastManager.showSuccess(clearAll ? "已清空分组配置" : "已删除 OpenVPN 配置")
            await loadOVPNClientData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("删除配置失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    func clearOVPNUserPass(groupID: Int) async {
        isSavingOVPNClient = true
        defer { isSavingOVPNClient = false }

        do {
            try await rpcClient.callVoid(
                module: "ovpn-client",
                method: "clear_user_pass",
                params: OVPNClientGroupIDParams(groupID: groupID)
            )
            if ovpnPendingUploadGroupID == groupID {
                clearPendingOVPNUpload()
            }
            toastManager.showSuccess("已清除分组凭据")
            await loadOVPNClientData(isBackgroundRefresh: true)
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("清除凭据失败：\(VPNErrorHelper.mapMessage(error))")
            }
        }
    }

    @discardableResult
    func quickConnectProfile(viaType: VPNPolicyViaType, groupID: Int, configID: Int) async -> Bool {
        isSavingTunnel = true
        defer { isSavingTunnel = false }

        do {
            let tunnelsResp: VPNDashboardTunnelListResponse = try await rpcClient.call(
                module: "vpn-client",
                method: "get_tunnel"
            )
            self.tunnelResponse = tunnelsResp

            let via = VPNDashboardPolicyVia(
                type: viaType.rawValue,
                configs: [VPNDashboardPolicyViaConfigRef(groupID: groupID, idList: [configID])]
            )

            // Only reuse an existing tunnel if it is a default policy tunnel or already points to this profile,
            // preventing accidental overwrite of a user-defined custom policy tunnel.
            let reusableTunnel = tunnelsResp.tunnels.first(where: { tunnel in
                (tunnel.from.policyType == .default && tunnel.to.policyType == .default)
                    || (tunnel.via.policyType == viaType
                        && tunnel.via.configs.first?.groupID == groupID
                        && tunnel.via.configs.first?.idList == [configID])
            })
            if let existing = reusableTunnel {
                try await rpcClient.callVoid(
                    module: "vpn-client",
                    method: "set_tunnel",
                    params: VPNDashboardSetTunnelParams(
                        tunnelID: existing.tunnelID,
                        name: nil,
                        enabled: true,
                        from: nil,
                        to: nil,
                        via: via
                    ),
                    timeoutInterval: 30
                )
            } else {
                try await rpcClient.callVoid(
                    module: "vpn-client",
                    method: "add_tunnel",
                    params: VPNDashboardAddTunnelParams(
                        name: "Tunnel \(tunnelsResp.tunnels.count + 1)",
                        from: VPNDashboardPolicyFrom(type: "default"),
                        to: VPNDashboardPolicyTo(type: "default"),
                        via: via,
                        enabled: true
                    ),
                    timeoutInterval: 30
                )
            }

            toastManager.showSuccess("已发起 VPN 连接")
            await loadDashboardData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("启动 VPN 连接失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }
}
