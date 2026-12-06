import Foundation
import Observation

@MainActor
@Observable
final class NetworkF29ViewModel {
    let rpcClient: RPCClient
    let toastManager: ToastManager

    // MARK: - Shared Status

    var systemStatus: NetworkSystemStatusResponse?

    // MARK: - F2.9.1 VLAN / LAN / DHCP / Static Bind State

    var subnets: [NetworkVLANSubnet] = []
    var bindablePorts: [NetworkVLANBindablePort] = []
    var wanInfoSummary: String = ""
    var wanInfoItems: [NetworkWANInfoItem] = []
    var staticBindList: [NetworkVLANStaticBindEntry] = []
    var availableClients: [ClientInfo] = []

    var isLoadingVLAN: Bool = false
    var isRefreshingVLAN: Bool = false
    var hasLoadedVLAN: Bool = false
    var vlanErrorMessage: String?
    var isSavingVLAN: Bool = false
    var isFetchingRecommendedIP: Bool = false

    var isLoadingStaticBind: Bool = false
    var isSavingStaticBind: Bool = false

    // MARK: - F2.9.2 DNS State

    var dnsConfig: NetworkDNSConfig = NetworkDNSConfig()
    var dnsProviders: [NetworkDNSProviderInfo] = []
    var wanDNSList: [NetworkWANDNSItem] = []
    var vpnDNSList: [NetworkVPNDNSItem] = []
    var hostsContent: String = ""
    var adGuardConfig: NetworkAdGuardHomeConfig?

    var isLoadingDNS: Bool = false
    var isRefreshingDNS: Bool = false
    var hasLoadedDNS: Bool = false
    var dnsErrorMessage: String?
    var isSavingDNS: Bool = false
    var isSavingHosts: Bool = false
    var isLoadingHosts: Bool = false

    // MARK: - Generation & Polling Guards

    @ObservationIgnored private var vlanLoadGeneration: Int = 0
    @ObservationIgnored private var staticBindLoadGeneration: Int = 0
    @ObservationIgnored private var dnsLoadGeneration: Int = 0
    @ObservationIgnored private var dnsPollingGeneration: Int = 0
    @ObservationIgnored private let dnsPollingBox = PollingTaskBox()

    @ObservationIgnored private let dnsPollInterval: Duration = .seconds(10)

    init(rpcClient: RPCClient, toastManager: ToastManager) {
        self.rpcClient = rpcClient
        self.toastManager = toastManager
    }

    deinit {
        dnsPollingBox.cancel()
    }

    // MARK: - Convenience Computed Properties

    var mainSubnet: NetworkVLANSubnet? {
        subnets.first { $0.isMain }
    }

    var isRouterMode: Bool {
        systemStatus?.isRouterMode ?? true
    }

    var isTapS2sActive: Bool {
        systemStatus?.isTapS2sActive ?? false
    }

    var isAdGuardHomeRunning: Bool {
        systemStatus?.isAdGuardHomeRunning ?? false
    }

    var isTorRunning: Bool {
        systemStatus?.isTorRunning ?? false
    }

    var isAstroWarpRunning: Bool {
        systemStatus?.isAstroWarpRunning ?? false
    }

    // MARK: - F2.9.1 VLAN Loading & Mutations

    func loadVLANData(systemInfo _: SystemInfoResponse? = nil, isBackgroundRefresh: Bool = false) async {
        vlanLoadGeneration &+= 1
        let loadGeneration = vlanLoadGeneration

        if isBackgroundRefresh {
            isRefreshingVLAN = true
        } else {
            if !hasLoadedVLAN {
                isLoadingVLAN = true
            }
            vlanErrorMessage = nil
        }

        defer {
            if vlanLoadGeneration == loadGeneration {
                isLoadingVLAN = false
                isRefreshingVLAN = false
            }
        }

        do {
            async let statusTask: NetworkSystemStatusResponse? = try? rpcClient.call(
                module: "system",
                method: "get_status"
            )
            async let subnetsTask: NetworkVLANSubnetsResponse = rpcClient.call(
                module: "vlan_subnet",
                method: "get_subnets"
            )
            async let wanTask: NetworkWANInfoResponse? = try? rpcClient.call(
                module: "vlan_subnet",
                method: "get_wan_info"
            )
            async let staticTask: NetworkVLANStaticBindListResponse? = try? rpcClient.call(
                module: "vlan_subnet",
                method: "get_static_bind_list"
            )
            async let clientsTask: ClientsListResponse? = try? rpcClient.call(
                module: "clients",
                method: "get_list"
            )

            let subnetsResp = try await subnetsTask
            let (statusResp, wanResp, staticResp, clientsResp) = await (
                statusTask,
                wanTask,
                staticTask,
                clientsTask
            )
            guard !Task.isCancelled, vlanLoadGeneration == loadGeneration else { return }

            if let statusResp {
                self.systemStatus = statusResp
            }
            self.subnets = subnetsResp.subnets
            self.bindablePorts = subnetsResp.bindablePorts
            if let wanResp {
                self.wanInfoItems = wanResp.wanInfo
                self.wanInfoSummary = wanResp.summaryText
            }
            if let staticResp {
                self.staticBindList = staticResp.staticBindList
            }
            if let clientsResp {
                self.availableClients = clientsResp.clients
            }

            self.hasLoadedVLAN = true
            self.vlanErrorMessage = nil
        } catch {
            guard !NetworkErrorMapper.isCancellationError(error),
                  vlanLoadGeneration == loadGeneration
            else {
                return
            }
            let message = error.localizedDescription
            self.vlanErrorMessage = message
            if isBackgroundRefresh || hasLoadedVLAN {
                toastManager.showError("刷新 VLAN 配置失败：\(message)")
            }
        }
    }

    func fetchRecommendedIP() async -> String? {
        isFetchingRecommendedIP = true
        defer { isFetchingRecommendedIP = false }
        do {
            let response: NetworkRecommendedIPResponse = try await rpcClient.call(
                module: "network",
                method: "get_recommended_ip"
            )
            return response.ip
        } catch {
            if !NetworkErrorMapper.isCancellationError(error) {
                toastManager.showError("获取推荐 IP 失败：\(error.localizedDescription)")
            }
            return nil
        }
    }

    @discardableResult
    func saveFixedSubnet(_ params: NetworkSetFixedSubnetParams, previousMainIP: String? = nil) async -> Bool {
        guard !isSavingVLAN else { return false }
        isSavingVLAN = true
        defer { isSavingVLAN = false }

        do {
            try await rpcClient.callVoid(
                module: "vlan_subnet",
                method: "set_fixed_subnet",
                params: params,
                timeoutInterval: 60
            )
            if params.displayName == "main", let previousMainIP, previousMainIP != params.ip {
                toastManager.showInfo("主网络 IP 已修改为 \(params.ip)，路由器网络正在重启，请确认管理地址。")
            } else {
                toastManager.showSuccess("子网配置已应用")
            }
            await loadVLANData(systemInfo: nil, isBackgroundRefresh: true)
            return true
        } catch {
            if !NetworkErrorMapper.isCancellationError(error) {
                toastManager.showError(NetworkErrorMapper.mapVLANMutationError(error, operation: .setFixedSubnet))
            }
            return false
        }
    }

    @discardableResult
    func addCustomSubnet(_ params: NetworkAddCustomSubnetParams) async -> Bool {
        guard !isSavingVLAN else { return false }
        isSavingVLAN = true
        defer { isSavingVLAN = false }

        do {
            try await rpcClient.callVoid(
                module: "vlan_subnet",
                method: "add_custom_subnet",
                params: params,
                timeoutInterval: 60
            )
            toastManager.showSuccess("已添加自定义子网 \(params.name)")
            await loadVLANData(systemInfo: nil, isBackgroundRefresh: true)
            return true
        } catch {
            if !NetworkErrorMapper.isCancellationError(error) {
                toastManager.showError(NetworkErrorMapper.mapVLANMutationError(error, operation: .addCustomSubnet))
            }
            return false
        }
    }

    @discardableResult
    func updateCustomSubnet(_ params: NetworkUpdateCustomSubnetParams) async -> Bool {
        guard !isSavingVLAN else { return false }
        isSavingVLAN = true
        defer { isSavingVLAN = false }

        do {
            try await rpcClient.callVoid(
                module: "vlan_subnet",
                method: "update_custom_subnet",
                params: params,
                timeoutInterval: 60
            )
            toastManager.showSuccess("子网 \(params.displayName) 配置已更新")
            await loadVLANData(systemInfo: nil, isBackgroundRefresh: true)
            return true
        } catch {
            if !NetworkErrorMapper.isCancellationError(error) {
                toastManager.showError(NetworkErrorMapper.mapVLANMutationError(error, operation: .updateCustomSubnet))
            }
            return false
        }
    }

    @discardableResult
    func removeCustomSubnet(name: String) async -> Bool {
        guard !isSavingVLAN else { return false }
        isSavingVLAN = true
        defer { isSavingVLAN = false }

        do {
            try await rpcClient.callVoid(
                module: "vlan_subnet",
                method: "remove_custom_subnet",
                params: NetworkRemoveCustomSubnetParams(name: name),
                timeoutInterval: 60
            )
            toastManager.showSuccess("已删除子网 \(name)")
            await loadVLANData(systemInfo: nil, isBackgroundRefresh: true)
            return true
        } catch {
            if !NetworkErrorMapper.isCancellationError(error) {
                toastManager.showError(NetworkErrorMapper.mapVLANMutationError(error, operation: .removeCustomSubnet))
            }
            return false
        }
    }

    // MARK: - Static IP Reservations (`vlan_subnet.*_static_bind`)

    func loadStaticBindList() async {
        staticBindLoadGeneration &+= 1
        let loadGeneration = staticBindLoadGeneration
        isLoadingStaticBind = true

        defer {
            if staticBindLoadGeneration == loadGeneration {
                isLoadingStaticBind = false
            }
        }

        do {
            let response: NetworkVLANStaticBindListResponse = try await rpcClient.call(
                module: "vlan_subnet",
                method: "get_static_bind_list"
            )
            guard !Task.isCancelled, staticBindLoadGeneration == loadGeneration else { return }
            self.staticBindList = response.staticBindList

            let clientsResp: ClientsListResponse? = try? await rpcClient.call(
                module: "clients",
                method: "get_list"
            )
            guard !Task.isCancelled, staticBindLoadGeneration == loadGeneration else { return }
            if let clientsResp {
                self.availableClients = clientsResp.clients
            }
        } catch {
            guard !NetworkErrorMapper.isCancellationError(error),
                  staticBindLoadGeneration == loadGeneration
            else {
                return
            }
            toastManager.showError("加载静态 IP 分配列表失败：\(error.localizedDescription)")
        }
    }

    @discardableResult
    func addStaticBind(mac: String, ip: String, hostname: String, name: String) async -> Bool {
        guard let normalizedMAC = NetworkValidation.normalizeMAC(mac) else {
            toastManager.showError("MAC 地址格式无效。")
            return false
        }
        let trimmedIP = ip.trimmingCharacters(in: .whitespacesAndNewlines)
        guard NetworkValidation.isValidIPv4(trimmedIP) else {
            toastManager.showError("请输入有效的 IPv4 地址。")
            return false
        }
        let trimmedHostname = hostname.trimmingCharacters(in: .whitespacesAndNewlines)
        if let hostError = Self.validateStaticBindHostname(trimmedHostname) {
            toastManager.showError(hostError)
            return false
        }
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if let nameError = Self.validateStaticBindName(trimmedName) {
            toastManager.showError(nameError)
            return false
        }

        isSavingStaticBind = true
        defer { isSavingStaticBind = false }

        do {
            let params = NetworkVLANAddStaticBindParams(
                mac: normalizedMAC,
                ip: trimmedIP,
                hostname: trimmedHostname,
                name: trimmedName,
                displayName: "main"
            )
            try await rpcClient.callVoid(
                module: "vlan_subnet",
                method: "add_static_bind",
                params: params
            )
            toastManager.showSuccess("已添加静态 IP 分配 (\(trimmedIP))")
            await loadStaticBindList()
            return true
        } catch {
            if !NetworkErrorMapper.isCancellationError(error) {
                toastManager.showError(NetworkErrorMapper.mapVLANMutationError(error, operation: .setStaticBind))
            }
            return false
        }
    }

    @discardableResult
    func setStaticBind(mac: String, ip: String, hostname: String, name: String) async -> Bool {
        guard let normalizedMAC = NetworkValidation.normalizeMAC(mac) else {
            toastManager.showError("MAC 地址格式无效。")
            return false
        }
        let trimmedIP = ip.trimmingCharacters(in: .whitespacesAndNewlines)
        guard NetworkValidation.isValidIPv4(trimmedIP) else {
            toastManager.showError("请输入有效的 IPv4 地址。")
            return false
        }
        let trimmedHostname = hostname.trimmingCharacters(in: .whitespacesAndNewlines)
        if let hostError = Self.validateStaticBindHostname(trimmedHostname) {
            toastManager.showError(hostError)
            return false
        }
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if let nameError = Self.validateStaticBindName(trimmedName) {
            toastManager.showError(nameError)
            return false
        }

        isSavingStaticBind = true
        defer { isSavingStaticBind = false }

        do {
            let params = NetworkVLANSetStaticBindParams(
                mac: normalizedMAC,
                ip: trimmedIP,
                hostname: trimmedHostname,
                name: trimmedName,
                displayName: "main"
            )
            try await rpcClient.callVoid(
                module: "vlan_subnet",
                method: "set_static_bind",
                params: params
            )
            toastManager.showSuccess("已更新静态 IP 分配 (\(trimmedIP))")
            await loadStaticBindList()
            return true
        } catch {
            if !NetworkErrorMapper.isCancellationError(error) {
                toastManager.showError(NetworkErrorMapper.mapVLANMutationError(error, operation: .setStaticBind))
            }
            return false
        }
    }

    private static func validateStaticBindHostname(_ hostname: String) -> String? {
        guard !hostname.isEmpty else { return nil }
        let pattern = #"^(?!^\d+$)(?=.{2,63}$)[a-zA-Z0-9]([a-zA-Z0-9-]*[a-zA-Z0-9])?$"#
        if hostname.range(of: pattern, options: .regularExpression) == nil {
            return "主机名格式无效（2~63 位字母、数字或连字符，不能全为数字）。"
        }
        return nil
    }

    private static func validateStaticBindName(_ name: String) -> String? {
        if name.count > 32 {
            return "备注名称长度不能超过 32 个字符。"
        }
        if name.contains(",") || name.contains("\"") {
            return "备注名称不能包含英文逗号 (,) 或双引号 (\")。"
        }
        return nil
    }

    @discardableResult
    func removeStaticBind(mac: String?, mode: Int = 0, displayName: String = "main") async -> Bool {
        guard !isSavingStaticBind else { return false }
        let normalizedMAC: String?
        if mode == 0 {
            guard let rawMAC = mac, let validMAC = NetworkValidation.normalizeMAC(rawMAC) else {
                toastManager.showError("MAC 地址格式无效。")
                return false
            }
            normalizedMAC = validMAC
        } else {
            normalizedMAC = mac
        }

        isSavingStaticBind = true
        defer { isSavingStaticBind = false }

        do {
            let params = NetworkVLANRemoveStaticBindParams(
                mode: mode,
                displayName: displayName,
                mac: normalizedMAC
            )
            try await rpcClient.callVoid(
                module: "vlan_subnet",
                method: "remove_static_bind",
                params: params
            )
            toastManager.showSuccess(mode == 1 ? "已清空所有静态 IP 分配" : "已移除静态 IP 分配")
            await loadStaticBindList()
            return true
        } catch {
            if !NetworkErrorMapper.isCancellationError(error) {
                toastManager.showError(NetworkErrorMapper.mapVLANMutationError(error, operation: .removeStaticBind))
            }
            return false
        }
    }

    // MARK: - F2.9.2 DNS Loading, Polling & Mutations

    func loadDNSData(systemInfo _: SystemInfoResponse? = nil, isBackgroundRefresh: Bool = false) async {
        dnsLoadGeneration &+= 1
        let loadGeneration = dnsLoadGeneration

        if isBackgroundRefresh {
            isRefreshingDNS = true
        } else {
            if !hasLoadedDNS {
                isLoadingDNS = true
            }
            dnsErrorMessage = nil
        }

        defer {
            if dnsLoadGeneration == loadGeneration {
                isLoadingDNS = false
                isRefreshingDNS = false
            }
        }

        do {
            async let statusTask: NetworkSystemStatusResponse? = try? rpcClient.call(
                module: "system",
                method: "get_status"
            )
            async let configTask: NetworkDNSConfig = rpcClient.call(
                module: "dns",
                method: "get_config"
            )
            async let providersTask: [NetworkDNSProviderInfo]? = try? rpcClient.call(
                module: "dns",
                method: "get_info",
                timeoutInterval: 20
            )
            async let wanTask: NetworkWANDNSResponse? = try? rpcClient.call(
                module: "dns",
                method: "get_wan_config"
            )
            async let vpnTask: NetworkVPNDNSResponse? = try? rpcClient.call(
                module: "dns",
                method: "get_vpn_dns"
            )
            async let hostTask: NetworkDNSHostResponse? = try? rpcClient.call(
                module: "dns",
                method: "get_host"
            )

            let configResp = try await configTask
            let (statusResp, providersResp, wanResp, vpnResp, hostResp) = await (
                statusTask,
                providersTask,
                wanTask,
                vpnTask,
                hostTask
            )
            guard !Task.isCancelled, dnsLoadGeneration == loadGeneration else { return }

            if let statusResp {
                self.systemStatus = statusResp
            }
            self.dnsConfig = configResp
            if let providersResp {
                self.dnsProviders = providersResp
            }
            if let wanResp {
                self.wanDNSList = wanResp.wanDNS
            }
            if let vpnResp {
                self.vpnDNSList = vpnResp.vpnDNS
            }
            if let hostResp {
                self.hostsContent = hostResp.content
            }

            if self.systemStatus?.isAdGuardHomeRunning == true {
                let agResp: NetworkAdGuardHomeConfig? = try? await rpcClient.call(
                    module: "adguardhome",
                    method: "get_config"
                )
                guard !Task.isCancelled, dnsLoadGeneration == loadGeneration else { return }
                self.adGuardConfig = agResp
            } else {
                self.adGuardConfig = nil
            }

            self.hasLoadedDNS = true
            self.dnsErrorMessage = nil
        } catch {
            guard !NetworkErrorMapper.isCancellationError(error),
                  dnsLoadGeneration == loadGeneration
            else {
                return
            }
            let message = NetworkErrorMapper.mapDNSError(error)
            self.dnsErrorMessage = message
            if isBackgroundRefresh || hasLoadedDNS {
                toastManager.showError("加载 DNS 配置失败：\(message)")
            }
        }
    }

    func startDNSPolling() {
        stopDNSPolling()
        dnsPollingGeneration &+= 1
        let generation = dnsPollingGeneration
        let interval = dnsPollInterval
        let task = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                guard !Task.isCancelled,
                      let self,
                      self.dnsPollingGeneration == generation else { break }
                await self.pollLiveDNSStatus(generation: generation)
            }
        }
        dnsPollingBox.setTask(task)
    }

    func stopDNSPolling() {
        dnsPollingGeneration &+= 1
        dnsPollingBox.cancel()
    }

    private func pollLiveDNSStatus(generation: Int) async {
        guard !Task.isCancelled, dnsPollingGeneration == generation else { return }
        async let wanTask: NetworkWANDNSResponse? = try? rpcClient.call(module: "dns", method: "get_wan_config")
        async let vpnTask: NetworkVPNDNSResponse? = try? rpcClient.call(module: "dns", method: "get_vpn_dns")
        let (wanResp, vpnResp) = await (wanTask, vpnTask)
        guard !Task.isCancelled, dnsPollingGeneration == generation else { return }
        if let wanResp, self.wanDNSList != wanResp.wanDNS {
            self.wanDNSList = wanResp.wanDNS
        }
        if let vpnResp, self.vpnDNSList != vpnResp.vpnDNS {
            self.vpnDNSList = vpnResp.vpnDNS
        }
    }

    @discardableResult
    func saveDNSOptions(rebindProtection: Bool, forceDNS: Bool) async -> Bool {
        guard !isSavingDNS else { return false }
        isSavingDNS = true
        defer { isSavingDNS = false }

        do {
            let params = NetworkDNSSetOptionsParams(
                rebindProtection: rebindProtection,
                forceDNS: forceDNS
            )
            try await rpcClient.callVoid(
                module: "dns",
                method: "set_config",
                params: params,
                timeoutInterval: 30
            )
            toastManager.showSuccess("DNS 选项已保存")
            await refreshDNSConfigOnly()
            return true
        } catch {
            if !NetworkErrorMapper.isCancellationError(error) {
                toastManager.showError(NetworkErrorMapper.mapDNSError(error))
            }
            return false
        }
    }

    @discardableResult
    func saveDNSOverrideVPN(_ overrideVPN: Bool) async -> Bool {
        guard !isSavingDNS else { return false }
        isSavingDNS = true
        defer { isSavingDNS = false }

        do {
            try await rpcClient.callVoid(
                module: "dns",
                method: "set_config",
                params: NetworkDNSSetOverrideVPNParams(overrideVPN: overrideVPN),
                timeoutInterval: 30
            )
            toastManager.showSuccess("VPN DNS 覆盖策略已更新")
            await refreshDNSConfigOnly()
            return true
        } catch {
            if !NetworkErrorMapper.isCancellationError(error) {
                toastManager.showError(NetworkErrorMapper.mapDNSError(error))
            }
            return false
        }
    }

    @discardableResult
    func saveDNSManualConfig(_ params: NetworkDNSSetManualParams) async -> Bool {
        if let validationError = NetworkDNSValidation.validateManualDNSParams(params) {
            toastManager.showError(validationError)
            return false
        }

        guard !isSavingDNS else { return false }
        isSavingDNS = true
        defer { isSavingDNS = false }

        do {
            try await rpcClient.callVoid(
                module: "dns",
                method: "set_config",
                params: params,
                timeoutInterval: 30
            )
            toastManager.showSuccess("DNS 设置已应用")
            await refreshDNSConfigOnly()
            return true
        } catch {
            if !NetworkErrorMapper.isCancellationError(error) {
                toastManager.showError(NetworkErrorMapper.mapDNSError(error))
            }
            return false
        }
    }

    private func refreshDNSConfigOnly() async {
        if let configResp: NetworkDNSConfig = try? await rpcClient.call(module: "dns", method: "get_config") {
            self.dnsConfig = configResp
        }
        if let wanResp: NetworkWANDNSResponse = try? await rpcClient.call(module: "dns", method: "get_wan_config") {
            self.wanDNSList = wanResp.wanDNS
        }
        if let vpnResp: NetworkVPNDNSResponse = try? await rpcClient.call(module: "dns", method: "get_vpn_dns") {
            self.vpnDNSList = vpnResp.vpnDNS
        }
    }

    func loadDNSHosts() async {
        isLoadingHosts = true
        defer { isLoadingHosts = false }
        do {
            let response: NetworkDNSHostResponse = try await rpcClient.call(
                module: "dns",
                method: "get_host"
            )
            self.hostsContent = response.content
        } catch {
            if !NetworkErrorMapper.isCancellationError(error) {
                toastManager.showError("加载 Hosts 失败：\(error.localizedDescription)")
            }
        }
    }

    @discardableResult
    func saveDNSHosts(_ content: String) async -> Bool {
        let invalidLines = NetworkDNSValidation.invalidHostLineNumbers(in: content)
        if !invalidLines.isEmpty {
            let preview = invalidLines.prefix(5).map(String.init).joined(separator: ", ")
            toastManager.showError("Hosts 第 \(preview) 行格式无效（格式应为：IP 地址 域名）。")
            return false
        }

        guard !isSavingHosts else { return false }
        isSavingHosts = true
        defer { isSavingHosts = false }

        do {
            try await rpcClient.callVoid(
                module: "dns",
                method: "set_host",
                params: NetworkDNSSetHostParams(content: content)
            )
            self.hostsContent = content
            toastManager.showSuccess("Hosts 文件已保存")
            return true
        } catch {
            if !NetworkErrorMapper.isCancellationError(error) {
                toastManager.showError("保存 Hosts 失败：\(error.localizedDescription)")
            }
            return false
        }
    }
}
