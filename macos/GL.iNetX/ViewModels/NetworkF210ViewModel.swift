import Foundation
import Observation

@MainActor
@Observable
final class NetworkF210ViewModel {
    let rpcClient: RPCClient
    let toastManager: ToastManager

    // MARK: - Shared Status

    var systemStatus: NetworkSystemStatusResponse?

    // MARK: - F2.10.1 Ethernet Ports State

    var ethernetPorts: [NetworkEthernetPortMerged] = []
    var ethernetSubnets: [NetworkVLANSubnet] = []
    var availableClients: [ClientInfo] = []

    var isLoadingEthernet: Bool = false
    var isRefreshingEthernet: Bool = false
    var hasLoadedEthernet: Bool = false
    var ethernetErrorMessage: String?
    var isSavingEthernet: Bool = false

    // MARK: - F2.10.2 Firewall & Port Forwarding State

    var dmzConfig: NetworkFirewallDMZConfig = NetworkFirewallDMZConfig()
    var firewallZones: NetworkFirewallZoneListResponse = NetworkFirewallZoneListResponse()
    var portForwardList: [NetworkFirewallPortForwardItem] = []
    var arpEntries: [NetworkARPListEntry] = []

    var isLoadingFirewall: Bool = false
    var isRefreshingFirewall: Bool = false
    var hasLoadedFirewall: Bool = false
    var firewallErrorMessage: String?
    var isSavingDMZ: Bool = false
    var isSavingPortForward: Bool = false

    // MARK: - F2.10.3 ACL State

    var aclZones: NetworkACLZoneListResponse = NetworkACLZoneListResponse()
    var aclRuleList: [NetworkACLRuleItem] = []
    var ipv6NeighEntries: [NetworkARPListEntry] = []

    var isLoadingACL: Bool = false
    var isRefreshingACL: Bool = false
    var hasLoadedACL: Bool = false
    var aclErrorMessage: String?
    var isSavingACL: Bool = false

    // MARK: - F2.10.4 Management Control State

    var localAccessConfig: NetworkLocalAccessConfig = NetworkLocalAccessConfig()
    var luciStatus: NetworkLuCIStatusResponse = NetworkLuCIStatusResponse()
    var wanAccessConfig: NetworkWANAccessConfig = NetworkWANAccessConfig()
    var openPortRules: [NetworkFirewallOpenPortRule] = []

    var isLoadingManagement: Bool = false
    var isRefreshingManagement: Bool = false
    var hasLoadedManagement: Bool = false
    var managementErrorMessage: String?
    var isSavingLocalAccess: Bool = false
    var isSavingWANAccess: Bool = false

    // MARK: - Open Ports State

    var isLoadingOpenPorts: Bool = false
    var isRefreshingOpenPorts: Bool = false
    var hasLoadedOpenPorts: Bool = false
    var openPortsErrorMessage: String?
    var isSavingOpenPort: Bool = false

    // MARK: - Per-Domain Generation Guards

    @ObservationIgnored private var ethernetLoadGeneration: Int = 0
    @ObservationIgnored private var firewallLoadGeneration: Int = 0
    @ObservationIgnored private var aclLoadGeneration: Int = 0
    @ObservationIgnored private var managementLoadGeneration: Int = 0
    @ObservationIgnored private var openPortsLoadGeneration: Int = 0

    init(rpcClient: RPCClient, toastManager: ToastManager) {
        self.rpcClient = rpcClient
        self.toastManager = toastManager
    }

    // MARK: - Shared Computed Helpers

    var isRouterMode: Bool {
        systemStatus?.isRouterMode ?? true
    }

    var isAgentMode: Bool {
        systemStatus?.systemMode == RouterMode.agent.rawValue
    }

    var isTapS2sActive: Bool {
        systemStatus?.isTapS2sActive ?? false
    }

    var lanIP: String? {
        systemStatus?.system?.lanIP
    }

    // MARK: - F2.10.1 Ethernet Ports (`cable.*`)

    func loadEthernetPortsData(systemInfo _: SystemInfoResponse? = nil, isBackgroundRefresh: Bool = false) async {
        ethernetLoadGeneration &+= 1
        let loadGeneration = ethernetLoadGeneration

        if isBackgroundRefresh {
            isRefreshingEthernet = true
        } else {
            if !hasLoadedEthernet {
                isLoadingEthernet = true
            }
            ethernetErrorMessage = nil
        }

        defer {
            if ethernetLoadGeneration == loadGeneration {
                isLoadingEthernet = false
                isRefreshingEthernet = false
            }
        }

        do {
            async let statusTask: NetworkSystemStatusResponse? = try? rpcClient.call(
                module: "system",
                method: "get_status"
            )
            async let configTask: NetworkEthernetPortsConfigResponse = rpcClient.call(
                module: "cable",
                method: "get_ports_config"
            )
            async let portStatusTask: NetworkEthernetPortsStatusResponse = rpcClient.call(
                module: "cable",
                method: "get_ports_status"
            )
            async let subnetsTask: NetworkVLANSubnetsResponse? = try? rpcClient.call(
                module: "vlan_subnet",
                method: "get_subnets"
            )
            async let clientsTask: ClientsListResponse? = try? rpcClient.call(
                module: "clients",
                method: "get_list"
            )

            let (configResp, portStatusResp) = try await (configTask, portStatusTask)
            let (statusResp, subnetsResp, clientsResp) = await (statusTask, subnetsTask, clientsTask)
            guard !Task.isCancelled, ethernetLoadGeneration == loadGeneration else { return }

            if let statusResp {
                self.systemStatus = statusResp
            }
            self.ethernetPorts = NetworkEthernetPortMerged.merge(
                configs: configResp.ports,
                statuses: portStatusResp.ports
            )
            if let subnetsResp {
                self.ethernetSubnets = subnetsResp.subnets
            }
            if let clientsResp {
                self.availableClients = clientsResp.clients
            }

            self.hasLoadedEthernet = true
            self.ethernetErrorMessage = nil
        } catch {
            guard !NetworkErrorMapper.isCancellationError(error),
                  ethernetLoadGeneration == loadGeneration
            else {
                return
            }
            let message = NetworkF210ErrorMapper.mapEthernetPortError(error)
            self.ethernetErrorMessage = message
            if isBackgroundRefresh || hasLoadedEthernet {
                toastManager.showError("加载网络端口失败：\(message)")
            }
        }
    }

    @discardableResult
    func saveEthernetPortConfig(_ params: NetworkEthernetSetPortConfigParams) async -> Bool {
        guard !isSavingEthernet else { return false }
        isSavingEthernet = true
        defer { isSavingEthernet = false }

        do {
            try await rpcClient.callVoid(
                module: "cable",
                method: "set_port_config",
                params: params,
                timeoutInterval: 60
            )
            toastManager.showSuccess("端口配置已应用")
            await loadEthernetPortsData(systemInfo: nil, isBackgroundRefresh: true)
            return true
        } catch {
            if !NetworkErrorMapper.isCancellationError(error) {
                toastManager.showError(NetworkF210ErrorMapper.mapEthernetPortError(error))
            }
            return false
        }
    }

    // MARK: - F2.10.2 Firewall & Port Forwarding (`firewall.*`)

    func loadFirewallData(systemInfo _: SystemInfoResponse? = nil, isBackgroundRefresh: Bool = false) async {
        firewallLoadGeneration &+= 1
        let loadGeneration = firewallLoadGeneration

        if isBackgroundRefresh {
            isRefreshingFirewall = true
        } else {
            if !hasLoadedFirewall {
                isLoadingFirewall = true
            }
            firewallErrorMessage = nil
        }

        defer {
            if firewallLoadGeneration == loadGeneration {
                isLoadingFirewall = false
                isRefreshingFirewall = false
            }
        }

        do {
            async let statusTask: NetworkSystemStatusResponse? = try? rpcClient.call(
                module: "system",
                method: "get_status"
            )
            async let dmzTask: NetworkFirewallDMZConfig = rpcClient.call(
                module: "firewall",
                method: "get_dmz"
            )
            async let zonesTask: NetworkFirewallZoneListResponse? = try? rpcClient.call(
                module: "firewall",
                method: "get_zone_list"
            )
            async let listTask: NetworkFirewallPortForwardListResponse = rpcClient.call(
                module: "firewall",
                method: "get_port_forward_list"
            )
            async let arpTask: NetworkARPListResponse? = try? rpcClient.call(
                module: "network",
                method: "get_arp_list"
            )
            async let clientsTask: ClientsListResponse? = try? rpcClient.call(
                module: "clients",
                method: "get_list"
            )

            let (dmzResp, listResp) = try await (dmzTask, listTask)
            let (statusResp, zonesResp, arpResp, clientsResp) = await (
                statusTask,
                zonesTask,
                arpTask,
                clientsTask
            )
            guard !Task.isCancelled, firewallLoadGeneration == loadGeneration else { return }

            if let statusResp {
                self.systemStatus = statusResp
            }
            self.dmzConfig = dmzResp
            if let zonesResp {
                self.firewallZones = zonesResp
            }
            self.portForwardList = listResp.res
            if let arpResp {
                self.arpEntries = arpResp.entries
            }
            if let clientsResp {
                self.availableClients = clientsResp.clients
            }

            self.hasLoadedFirewall = true
            self.firewallErrorMessage = nil
        } catch {
            guard !NetworkErrorMapper.isCancellationError(error),
                  firewallLoadGeneration == loadGeneration
            else {
                return
            }
            let message = error.localizedDescription
            self.firewallErrorMessage = message
            if isBackgroundRefresh || hasLoadedFirewall {
                toastManager.showError("加载防火墙配置失败：\(message)")
            }
        }
    }

    @discardableResult
    func saveDMZ(enabled: Bool, destIP: String, priority: Bool) async -> Bool {
        if let validationError = NetworkF210Validation.validateDMZ(enabled: enabled, destIP: destIP, lanIP: lanIP) {
            toastManager.showError(validationError)
            return false
        }

        guard !isSavingDMZ else { return false }
        isSavingDMZ = true
        defer { isSavingDMZ = false }

        do {
            let trimmedIP = destIP.trimmingCharacters(in: .whitespacesAndNewlines)
            let params = NetworkFirewallSetDMZParams(
                enabled: enabled,
                destIP: enabled ? trimmedIP : nil,
                priority: enabled ? priority : nil
            )
            try await rpcClient.callVoid(
                module: "firewall",
                method: "set_dmz",
                params: params,
                timeoutInterval: 30
            )
            toastManager.showSuccess("DMZ 设置已保存")
            if let refreshedDMZ: NetworkFirewallDMZConfig = try? await rpcClient.call(module: "firewall", method: "get_dmz") {
                self.dmzConfig = refreshedDMZ
            }
            if let refreshedForwards: NetworkFirewallPortForwardListResponse = try? await rpcClient.call(module: "firewall", method: "get_port_forward_list") {
                self.portForwardList = refreshedForwards.res
            }
            return true
        } catch {
            if !NetworkErrorMapper.isCancellationError(error) {
                toastManager.showError("保存 DMZ 失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func addPortForward(_ params: NetworkFirewallAddPortForwardParams) async -> Bool {
        if let validationError = NetworkF210Validation.validatePortForwardDraft(
            name: params.name,
            srcZone: params.src,
            srcDport: params.srcDport,
            destZone: params.dest,
            destIP: params.destIP,
            destPort: params.destPort
        ) {
            toastManager.showError(validationError)
            return false
        }

        guard !isSavingPortForward else { return false }
        isSavingPortForward = true
        defer { isSavingPortForward = false }

        do {
            let _: NetworkFirewallAddRuleResponse = try await rpcClient.call(
                module: "firewall",
                method: "add_port_forward",
                params: params,
                timeoutInterval: 30
            )
            toastManager.showSuccess("已添加端口转发规则")
            await refreshPortForwardListOnly()
            return true
        } catch {
            if !NetworkErrorMapper.isCancellationError(error) {
                toastManager.showError("添加端口转发失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func setPortForward(_ params: NetworkFirewallSetPortForwardParams) async -> Bool {
        if let validationError = NetworkF210Validation.validatePortForwardDraft(
            name: params.name,
            srcZone: params.src,
            srcDport: params.srcDport,
            destZone: params.dest,
            destIP: params.destIP,
            destPort: params.destPort
        ) {
            toastManager.showError(validationError)
            return false
        }

        guard !isSavingPortForward else { return false }
        isSavingPortForward = true
        defer { isSavingPortForward = false }

        do {
            try await rpcClient.callVoid(
                module: "firewall",
                method: "set_port_forward",
                params: params,
                timeoutInterval: 30
            )
            toastManager.showSuccess("端口转发规则已更新")
            await refreshPortForwardListOnly()
            return true
        } catch {
            if !NetworkErrorMapper.isCancellationError(error) {
                toastManager.showError("更新端口转发失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func removePortForward(id: NetworkFlexibleID?, removeAll: Bool = false) async -> Bool {
        guard !isSavingPortForward else { return false }
        isSavingPortForward = true
        defer { isSavingPortForward = false }

        do {
            let params: NetworkFirewallRemoveRuleParams
            if removeAll {
                params = .clearAll()
            } else if let id {
                params = .single(id: id)
            } else {
                return false
            }
            try await rpcClient.callVoid(
                module: "firewall",
                method: "remove_port_forward",
                params: params,
                timeoutInterval: 30
            )
            toastManager.showSuccess(removeAll ? "已清空所有端口转发规则" : "已删除端口转发规则")
            await refreshPortForwardListOnly()
            return true
        } catch {
            if !NetworkErrorMapper.isCancellationError(error) {
                toastManager.showError("删除端口转发失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func orderPortForwards(idList: [NetworkFlexibleID]) async -> Bool {
        guard !isSavingPortForward else { return false }
        isSavingPortForward = true
        defer { isSavingPortForward = false }

        do {
            try await rpcClient.callVoid(
                module: "firewall",
                method: "order_port_forward",
                params: NetworkFirewallOrderParams(idList: idList),
                timeoutInterval: 30
            )
            toastManager.showSuccess("端口转发优先级已更新")
            await refreshPortForwardListOnly()
            return true
        } catch {
            if !NetworkErrorMapper.isCancellationError(error) {
                toastManager.showError("调整优先级失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    private func refreshPortForwardListOnly() async {
        if let listResp: NetworkFirewallPortForwardListResponse = try? await rpcClient.call(
            module: "firewall",
            method: "get_port_forward_list"
        ) {
            self.portForwardList = listResp.res
        }
    }

    // MARK: - F2.10.3 Access Control List (`firewall.*acl*`)

    func loadACLData(systemInfo _: SystemInfoResponse? = nil, isBackgroundRefresh: Bool = false) async {
        aclLoadGeneration &+= 1
        let loadGeneration = aclLoadGeneration

        if isBackgroundRefresh {
            isRefreshingACL = true
        } else {
            if !hasLoadedACL {
                isLoadingACL = true
            }
            aclErrorMessage = nil
        }

        defer {
            if aclLoadGeneration == loadGeneration {
                isLoadingACL = false
                isRefreshingACL = false
            }
        }

        do {
            async let statusTask: NetworkSystemStatusResponse? = try? rpcClient.call(
                module: "system",
                method: "get_status"
            )
            async let zonesTask: NetworkACLZoneListResponse? = try? rpcClient.call(
                module: "firewall",
                method: "get_acl_zone_list"
            )
            async let rulesTask: [NetworkACLRuleItem] = rpcClient.call(
                module: "firewall",
                method: "get_acl_rule_list"
            )
            async let arpTask: NetworkARPListResponse? = try? rpcClient.call(
                module: "network",
                method: "get_arp_list"
            )
            async let ipv6Task: NetworkARPListResponse? = try? rpcClient.call(
                module: "network",
                method: "get_ipv6_neigh_list"
            )

            let rulesResp = try await rulesTask
            let (statusResp, zonesResp, arpResp, ipv6Resp) = await (
                statusTask,
                zonesTask,
                arpTask,
                ipv6Task
            )
            guard !Task.isCancelled, aclLoadGeneration == loadGeneration else { return }

            if let statusResp {
                self.systemStatus = statusResp
            }
            if let zonesResp {
                self.aclZones = zonesResp
            }
            self.aclRuleList = rulesResp
            if let arpResp {
                self.arpEntries = arpResp.entries
            }
            if let ipv6Resp {
                self.ipv6NeighEntries = ipv6Resp.entries
            }

            self.hasLoadedACL = true
            self.aclErrorMessage = nil
        } catch {
            guard !NetworkErrorMapper.isCancellationError(error),
                  aclLoadGeneration == loadGeneration
            else {
                return
            }
            let message = error.localizedDescription
            self.aclErrorMessage = message
            if isBackgroundRefresh || hasLoadedACL {
                toastManager.showError("加载 ACL 规则失败：\(message)")
            }
        }
    }

    @discardableResult
    func addACLRule(_ params: NetworkACLAddRuleParams) async -> Bool {
        guard let family = NetworkACLFamily(rawValue: params.family) else {
            toastManager.showError("无效的 ACL 协议族 (\(params.family))。")
            return false
        }
        guard let proto = NetworkACLProtocol(rawValue: params.proto) else {
            toastManager.showError("无效的 ACL 协议 (\(params.proto))。")
            return false
        }
        guard NetworkACLTarget(rawValue: params.target.uppercased()) != nil else {
            toastManager.showError("无效的 ACL 动作 (\(params.target))。")
            return false
        }
        if let validationError = NetworkF210Validation.validateACLDraft(
            name: params.name,
            family: family,
            proto: proto,
            srcZone: params.src,
            srcIPs: params.srcIP,
            srcPort: params.srcPort ?? "",
            destZone: params.dest,
            destIPs: params.destIP,
            destPort: params.destPort ?? "",
            existingRules: aclRuleList,
            editingRuleID: nil
        ) {
            toastManager.showError(validationError)
            return false
        }

        guard !isSavingACL else { return false }
        isSavingACL = true
        defer { isSavingACL = false }

        do {
            let _: EmptyRPCResult = try await rpcClient.call(
                module: "firewall",
                method: "add_acl_rule",
                params: params,
                timeoutInterval: 30
            )
            toastManager.showSuccess("已添加 ACL 规则 \(params.name)")
            await refreshACLListOnly()
            return true
        } catch {
            if !NetworkErrorMapper.isCancellationError(error) {
                toastManager.showError("添加 ACL 规则失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func editACLRule(_ params: NetworkACLEditRuleParams) async -> Bool {
        guard let family = NetworkACLFamily(rawValue: params.family) else {
            toastManager.showError("无效的 ACL 协议族 (\(params.family))。")
            return false
        }
        guard let proto = NetworkACLProtocol(rawValue: params.proto) else {
            toastManager.showError("无效的 ACL 协议 (\(params.proto))。")
            return false
        }
        guard NetworkACLTarget(rawValue: params.target.uppercased()) != nil else {
            toastManager.showError("无效的 ACL 动作 (\(params.target))。")
            return false
        }
        if let validationError = NetworkF210Validation.validateACLDraft(
            name: params.name,
            family: family,
            proto: proto,
            srcZone: params.src,
            srcIPs: params.srcIP,
            srcPort: params.srcPort ?? "",
            destZone: params.dest,
            destIPs: params.destIP,
            destPort: params.destPort ?? "",
            existingRules: aclRuleList,
            editingRuleID: params.id
        ) {
            toastManager.showError(validationError)
            return false
        }

        guard !isSavingACL else { return false }
        isSavingACL = true
        defer { isSavingACL = false }

        do {
            try await rpcClient.callVoid(
                module: "firewall",
                method: "edit_acl_rule",
                params: params,
                timeoutInterval: 30
            )
            toastManager.showSuccess("ACL 规则已更新")
            await refreshACLListOnly()
            return true
        } catch {
            if !NetworkErrorMapper.isCancellationError(error) {
                toastManager.showError("更新 ACL 规则失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func deleteACLRule(id: NetworkFlexibleID?, deleteAll: Bool = false) async -> Bool {
        guard !isSavingACL else { return false }
        isSavingACL = true
        defer { isSavingACL = false }

        do {
            let params: NetworkFirewallRemoveRuleParams
            if deleteAll {
                params = .clearAll()
            } else if let id {
                params = .single(id: id)
            } else {
                return false
            }
            try await rpcClient.callVoid(
                module: "firewall",
                method: "delete_acl_rule",
                params: params,
                timeoutInterval: 30
            )
            toastManager.showSuccess(deleteAll ? "已清空所有 ACL 规则" : "已删除 ACL 规则")
            await refreshACLListOnly()
            return true
        } catch {
            if !NetworkErrorMapper.isCancellationError(error) {
                toastManager.showError("删除 ACL 规则失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func orderACLRules(idList: [NetworkFlexibleID]) async -> Bool {
        guard !isSavingACL else { return false }
        isSavingACL = true
        defer { isSavingACL = false }

        do {
            try await rpcClient.callVoid(
                module: "firewall",
                method: "order_acl_rule",
                params: NetworkFirewallOrderParams(idList: idList),
                timeoutInterval: 30
            )
            toastManager.showSuccess("ACL 规则优先级已更新")
            await refreshACLListOnly()
            return true
        } catch {
            if !NetworkErrorMapper.isCancellationError(error) {
                toastManager.showError("调整 ACL 优先级失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    private func refreshACLListOnly() async {
        if let listResp: [NetworkACLRuleItem] = try? await rpcClient.call(
            module: "firewall",
            method: "get_acl_rule_list"
        ) {
            self.aclRuleList = listResp
        }
    }

    // MARK: - F2.10.4 Management Control (`local-access.*`, `luci.get_status`, `firewall.*`)

    func loadManagementControlData(systemInfo _: SystemInfoResponse? = nil, isBackgroundRefresh: Bool = false) async {
        managementLoadGeneration &+= 1
        let loadGeneration = managementLoadGeneration

        if isBackgroundRefresh {
            isRefreshingManagement = true
        } else {
            if !hasLoadedManagement {
                isLoadingManagement = true
            }
            managementErrorMessage = nil
        }

        defer {
            if managementLoadGeneration == loadGeneration {
                isLoadingManagement = false
                isRefreshingManagement = false
            }
        }

        do {
            async let statusTask: NetworkSystemStatusResponse? = try? rpcClient.call(
                module: "system",
                method: "get_status"
            )
            async let localTask: NetworkLocalAccessConfig = rpcClient.call(
                module: "local-access",
                method: "get_config"
            )
            async let luciTask: NetworkLuCIStatusResponse? = try? rpcClient.call(
                module: "luci",
                method: "get_status"
            )
            async let rulesTask: NetworkFirewallRuleListResponse = rpcClient.call(
                module: "firewall",
                method: "get_rule_list"
            )

            let (localResp, rulesResp) = try await (localTask, rulesTask)
            let (statusResp, luciResp) = await (statusTask, luciTask)
            guard !Task.isCancelled, managementLoadGeneration == loadGeneration else { return }

            if let statusResp {
                self.systemStatus = statusResp
            }
            self.localAccessConfig = localResp
            if let luciResp {
                self.luciStatus = luciResp
            }
            self.openPortRules = rulesResp.res
            self.hasLoadedOpenPorts = true

            if !isAgentMode {
                let wanResp: NetworkWANAccessConfig? = try? await rpcClient.call(
                    module: "firewall",
                    method: "get_wan_access"
                )
                guard !Task.isCancelled, managementLoadGeneration == loadGeneration else { return }
                if let wanResp {
                    self.wanAccessConfig = wanResp
                }
            }

            self.hasLoadedManagement = true
            self.managementErrorMessage = nil
        } catch {
            guard !NetworkErrorMapper.isCancellationError(error),
                  managementLoadGeneration == loadGeneration
            else {
                return
            }
            let message = NetworkF210ErrorMapper.mapLocalAccessError(error)
            self.managementErrorMessage = message
            if isBackgroundRefresh || hasLoadedManagement {
                toastManager.showError("加载管理员访问配置失败：\(message)")
            }
        }
    }

    @discardableResult
    func saveLocalAccessConfig(_ params: NetworkLocalAccessSetConfigParams) async -> Bool {
        guard params.sessionTimeout >= 60,
              params.sessionTimeout % 60 == 0,
              (1...180).contains(params.sessionTimeout / 60)
        else {
            toastManager.showError("会话超时时间必须为 60 秒的整数倍，且在 1 到 180 分钟（60~10800 秒）之间。")
            return false
        }

        if let validationError = NetworkF210Validation.validateLocalAccessPorts(
            httpPort: params.httpPort,
            httpsPort: params.httpsPort,
            luciHTTPPort: params.luciHTTPPort,
            luciHTTPSPort: params.luciHTTPSPort,
            sshPort: params.sshPort,
            sessionTimeoutMinutes: params.sessionTimeout / 60,
            isLuCIInstalled: luciStatus.isLuCIInstalled
        ) {
            toastManager.showError(validationError)
            return false
        }

        guard !isSavingLocalAccess else { return false }
        isSavingLocalAccess = true
        defer { isSavingLocalAccess = false }

        do {
            try await rpcClient.callVoid(
                module: "local-access",
                method: "set_config",
                params: params,
                timeoutInterval: 60
            )
            toastManager.showSuccess("本地管理访问配置已应用（若更改了管理端口或 HTTPS 策略，请确认连接端口）")
            if let refreshed: NetworkLocalAccessConfig = try? await rpcClient.call(module: "local-access", method: "get_config") {
                self.localAccessConfig = refreshed
            }
            return true
        } catch {
            if !NetworkErrorMapper.isCancellationError(error) {
                toastManager.showError(NetworkF210ErrorMapper.mapLocalAccessError(error))
            }
            return false
        }
    }

    @discardableResult
    func saveWANAccessConfig(_ params: NetworkSetWANAccessParams) async -> Bool {
        guard !isSavingWANAccess else { return false }
        isSavingWANAccess = true
        defer { isSavingWANAccess = false }

        do {
            try await rpcClient.callVoid(
                module: "firewall",
                method: "set_wan_access",
                params: params,
                timeoutInterval: 30
            )
            toastManager.showSuccess("远程访问 (WAN) 设置已保存")
            if let refreshedWAN: NetworkWANAccessConfig = try? await rpcClient.call(module: "firewall", method: "get_wan_access") {
                self.wanAccessConfig = refreshedWAN
            }
            await refreshOpenPortRulesOnly()
            return true
        } catch {
            if !NetworkErrorMapper.isCancellationError(error) {
                toastManager.showError("保存远程访问配置失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    // MARK: - Open Ports (`firewall.get_rule_list`, `add_rule`, `set_rule`, `remove_rule`)

    func loadOpenPortsData(systemInfo _: SystemInfoResponse? = nil, isBackgroundRefresh: Bool = false) async {
        openPortsLoadGeneration &+= 1
        let loadGeneration = openPortsLoadGeneration

        if isBackgroundRefresh {
            isRefreshingOpenPorts = true
        } else {
            if !hasLoadedOpenPorts {
                isLoadingOpenPorts = true
            }
            openPortsErrorMessage = nil
        }

        defer {
            if openPortsLoadGeneration == loadGeneration {
                isLoadingOpenPorts = false
                isRefreshingOpenPorts = false
            }
        }

        do {
            let statusResp: NetworkSystemStatusResponse? = try? await rpcClient.call(
                module: "system",
                method: "get_status"
            )
            guard !Task.isCancelled, openPortsLoadGeneration == loadGeneration else { return }
            if let statusResp {
                self.systemStatus = statusResp
            }

            let rulesResp: NetworkFirewallRuleListResponse = try await rpcClient.call(
                module: "firewall",
                method: "get_rule_list"
            )
            guard !Task.isCancelled, openPortsLoadGeneration == loadGeneration else { return }
            self.openPortRules = rulesResp.res
            self.hasLoadedOpenPorts = true
            self.openPortsErrorMessage = nil
        } catch {
            guard !NetworkErrorMapper.isCancellationError(error),
                  openPortsLoadGeneration == loadGeneration
            else {
                return
            }
            let message = error.localizedDescription
            self.openPortsErrorMessage = message
            if isBackgroundRefresh || hasLoadedOpenPorts {
                toastManager.showError("加载路由器开放端口失败：\(message)")
            }
        }
    }

    @discardableResult
    func addOpenPortRule(_ params: NetworkFirewallAddOpenPortParams) async -> Bool {
        if params.src.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            toastManager.showError("请选择源区域。")
            return false
        }
        if let validationError = NetworkF210Validation.validateOpenPortDraft(
            name: params.name,
            destPort: params.destPort
        ) {
            toastManager.showError(validationError)
            return false
        }

        guard !isSavingOpenPort else { return false }
        isSavingOpenPort = true
        defer { isSavingOpenPort = false }

        do {
            let _: NetworkFirewallAddRuleResponse = try await rpcClient.call(
                module: "firewall",
                method: "add_rule",
                params: params,
                timeoutInterval: 30
            )
            toastManager.showSuccess("已添加路由器开放端口 \(params.destPort)")
            await refreshOpenPortRulesOnly()
            return true
        } catch {
            if !NetworkErrorMapper.isCancellationError(error) {
                toastManager.showError("添加开放端口失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func setOpenPortRule(_ params: NetworkFirewallSetOpenPortParams) async -> Bool {
        if params.src.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            toastManager.showError("请选择源区域。")
            return false
        }
        if let validationError = NetworkF210Validation.validateOpenPortDraft(
            name: params.name,
            destPort: params.destPort
        ) {
            toastManager.showError(validationError)
            return false
        }

        guard !isSavingOpenPort else { return false }
        isSavingOpenPort = true
        defer { isSavingOpenPort = false }

        do {
            try await rpcClient.callVoid(
                module: "firewall",
                method: "set_rule",
                params: params,
                timeoutInterval: 30
            )
            toastManager.showSuccess("开放端口规则已更新")
            await refreshOpenPortRulesOnly()
            return true
        } catch {
            if !NetworkErrorMapper.isCancellationError(error) {
                toastManager.showError("更新开放端口失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func removeOpenPortRule(id: NetworkFlexibleID?, removeAll: Bool = false) async -> Bool {
        guard !isSavingOpenPort else { return false }
        isSavingOpenPort = true
        defer { isSavingOpenPort = false }

        do {
            let params: NetworkFirewallRemoveRuleParams
            if removeAll {
                params = .clearAll()
            } else if let id {
                params = .single(id: id)
            } else {
                return false
            }
            try await rpcClient.callVoid(
                module: "firewall",
                method: "remove_rule",
                params: params,
                timeoutInterval: 30
            )
            toastManager.showSuccess(removeAll ? "已清空自定义开放端口" : "已删除开放端口规则")
            await refreshOpenPortRulesOnly()
            return true
        } catch {
            if !NetworkErrorMapper.isCancellationError(error) {
                toastManager.showError("删除开放端口失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    private func refreshOpenPortRulesOnly() async {
        if let rulesResp: NetworkFirewallRuleListResponse = try? await rpcClient.call(
            module: "firewall",
            method: "get_rule_list"
        ) {
            self.openPortRules = rulesResp.res
            self.hasLoadedOpenPorts = true
        }
    }
}
