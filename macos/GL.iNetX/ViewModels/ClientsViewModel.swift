import Foundation
import Observation

@MainActor
@Observable
final class ClientsViewModel {
    struct ParentalGroupDraft: Equatable, Sendable {
        var name: String = ""
        var enabled: Bool = true
        var selectedMACs: Set<String> = []
        var selectedCategories: Set<String> = []
        var selectedApps: Set<String> = []
        var blacklistText: String = ""
        var schedulesEnabled: Bool = false
        var scheduleMode: ParentalScheduleMode = .everyday
        var everydaySchedule: ParentalScheduleEntry = ParentalScheduleEntry(
            week: 0,
            enabled: true,
            begin: "22:00",
            end: "07:00"
        )
        var customSchedules: [ParentalScheduleEntry] = ParentalScheduleEntry.defaultCustomSchedules()

        init() {}

        init(from group: ParentalControlGroup) {
            self.name = group.name
            self.enabled = group.enabled
            self.selectedMACs = Set(group.macs.compactMap { ClientsValidation.normalizeMAC($0) ?? ($0.isEmpty ? nil : $0.uppercased()) })
            self.selectedCategories = Set(group.category)
            self.selectedApps = Set(group.apps)
            self.blacklistText = group.blacklist.joined(separator: "\n")
            self.schedulesEnabled = group.schedulesEnabled
            self.scheduleMode = group.scheduleMode

            if group.scheduleMode == .everyday {
                self.everydaySchedule = group.schedules.first(where: { $0.week == 0 })
                    ?? group.schedules.first
                    ?? ParentalScheduleEntry(week: 0, enabled: true, begin: "22:00", end: "07:00")
            } else {
                var byWeek: [Int: ParentalScheduleEntry] = [:]
                for entry in group.schedules {
                    byWeek[entry.week] = entry
                }
                self.customSchedules = ParentalScheduleEntry.customWeekdayOrder.map { week in
                    byWeek[week] ?? ParentalScheduleEntry(week: week, enabled: false, begin: "22:00", end: "07:00")
                }
            }
        }

        func resolvedSchedules() -> [ParentalScheduleEntry] {
            switch scheduleMode {
            case .everyday:
                var item = everydaySchedule
                item.week = 0
                return [item]
            case .customize:
                return customSchedules
            }
        }
    }

    let rpcClient: RPCClient
    let toastManager: ToastManager
    let pollInterval: Duration
    let flowPollInterval: Duration

    // MARK: - Shared Router Status & Capability State

    var systemStatus: ClientsSystemStatusResponse?

    // MARK: - F2.7 Clients State

    var isLoadingClients = false
    var isRefreshingClients = false
    var hasLoadedClients = false
    var clientsErrorMessage: String?
    var lastBackgroundRefreshError: String?
    var isSavingClientAction = false

    var rawClients: [ClientInfo] = [] {
        didSet { rebuildClientSnapshotCache() }
    }
    var clientsStatus: ClientsStatusResponse = ClientsStatusResponse()
    var accessControlConfig: BlackWhiteListConfigResponse = BlackWhiteListConfigResponse() {
        didSet { rebuildAccessControlCache() }
    }
    var staticBindEntries: [StaticBindEntry] = [] {
        didSet { rebuildStaticBindCache() }
    }
    var vlanSubnets: [VLANSubnetEntry] = []
    var vpnUsingStatuses: [String: VPNClientUsingStatusItem] = [:]
    var vpnTunnelConfig: VPNTunnelListResponse = VPNTunnelListResponse()

    @ObservationIgnored private var cachedVisibleClients: [ClientInfo] = []
    @ObservationIgnored private var cachedOnlineTotalCount: Int = 0
    @ObservationIgnored private var cachedOfflineTotalCount: Int = 0
    @ObservationIgnored private var cachedSelfClientMAC: String?
    @ObservationIgnored private var cachedActiveAccessMACSet: Set<String> = []
    @ObservationIgnored private var cachedStaticBindByMAC: [String: StaticBindEntry] = [:]

    private func rebuildClientSnapshotCache() {
        var visible: [ClientInfo] = []
        visible.reserveCapacity(rawClients.count)
        var onlineCount = 0
        var offlineCount = 0
        var remoteMAC: String?
        for client in rawClients where !client.isExcludedType {
            visible.append(client)
            if client.online {
                onlineCount += 1
            } else {
                offlineCount += 1
            }
            if remoteMAC == nil && client.remote {
                remoteMAC = client.normalizedMAC
            }
        }
        cachedVisibleClients = visible
        cachedOnlineTotalCount = onlineCount
        cachedOfflineTotalCount = offlineCount
        cachedSelfClientMAC = remoteMAC
    }

    private func rebuildAccessControlCache() {
        cachedActiveAccessMACSet = Set(accessControlConfig.activeMACList)
    }

    private func rebuildStaticBindCache() {
        var map: [String: StaticBindEntry] = [:]
        map.reserveCapacity(staticBindEntries.count)
        for entry in staticBindEntries {
            let mac = entry.normalizedMAC
            if map[mac] == nil {
                map[mac] = entry
            }
        }
        cachedStaticBindByMAC = map
    }

    var searchQuery: String = ""
    var sortField: ClientSortField = .onlineTime
    var sortOrder: ClientSortOrder = .descending
    var useBitSpeedUnit: Bool = false
    var isAutoRefreshEnabled: Bool = true
    var offlinePageLimit: Int = 50

    @ObservationIgnored private let clientsPollingBox = PollingTaskBox()
    @ObservationIgnored private var clientsLoadGeneration = 0
    @ObservationIgnored private var hasLoadedStaticClientConfigs = false

    // MARK: - F2.8 DPI & Flow Statistics State

    var isActivatingDPI = false
    var isLoadingFlowStats = false
    var isRefreshingFlowStats = false
    var hasLoadedFlowStats = false
    var flowErrorMessage: String?
    var lastFlowBackgroundError: String?
    var isSavingFlowStats = false

    var flowRule: FlowStatisticsRuleResponse = FlowStatisticsRuleResponse()
    var selectedFlowTimeframe: FlowTimeframe = .day
    var selectedFlowClientMAC: String? = nil
    var topAppStats: TopAppFlowStatsResponse = TopAppFlowStatsResponse()
    var flowStats: FlowStatsResponse = FlowStatsResponse()
    var dpiStats: DPIStatsResponse = DPIStatsResponse()
    var isLoadingAppDetail = false
    var selectedAppDetail: AppFlowDetailResponse?

    @ObservationIgnored private let flowPollingBox = PollingTaskBox()
    @ObservationIgnored private var flowPollingGeneration = 0
    @ObservationIgnored private var flowLoadGeneration = 0
    @ObservationIgnored private var appFlowDetailLoadGeneration = 0

    // MARK: - F2.8 Content Protection State

    var isLoadingContentProtection = false
    var hasLoadedContentProtection = false
    var contentProtectionErrorMessage: String?
    var isSavingContentProtection = false

    var contentProtectionConfig: ContentProtectionConfigResponse = ContentProtectionConfigResponse()
    var contentProtectionCategories: [DPIAppCategory] = []
    @ObservationIgnored private var contentProtectionLoadGeneration = 0

    // MARK: - F2.8 Parental Control State

    var isLoadingParentalControl = false
    var hasLoadedParentalControl = false
    var parentalControlErrorMessage: String?
    var isSavingParentalControl = false

    var parentalControlConfig: ParentalControlConfigResponse = ParentalControlConfigResponse()
    var parentalAppCategories: [DPIAppCategory] = []
    @ObservationIgnored private var parentalLoadGeneration = 0

    init(
        rpcClient: RPCClient,
        toastManager: ToastManager,
        pollInterval: Duration = .seconds(5),
        flowPollInterval: Duration = .seconds(15)
    ) {
        self.rpcClient = rpcClient
        self.toastManager = toastManager
        self.pollInterval = pollInterval
        self.flowPollInterval = flowPollInterval
    }

    deinit {
        clientsPollingBox.cancel()
        flowPollingBox.cancel()
    }

    // MARK: - Derived Capability & Grouping Computed Properties

    var visibleClients: [ClientInfo] {
        _ = rawClients
        return cachedVisibleClients
    }

    var filteredClients: [ClientInfo] {
        let visible = visibleClients
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return visible }
        return visible.filter { client in
            client.displayName.localizedCaseInsensitiveContains(query)
                || client.name.localizedCaseInsensitiveContains(query)
                || (client.alias?.localizedCaseInsensitiveContains(query) ?? false)
                || client.normalizedMAC.localizedCaseInsensitiveContains(query)
                || client.ip.localizedCaseInsensitiveContains(query)
                || client.ipv6.contains(where: { $0.localizedCaseInsensitiveContains(query) })
        }
    }

    var onlineClients: [ClientInfo] {
        let list = filteredClients.filter(\.online)
        return sortedClients(list, pinRemoteSelf: true)
    }

    var offlineClients: [ClientInfo] {
        let list = filteredClients.filter { !$0.online }
        return sortedClients(list, pinRemoteSelf: false)
    }

    var visibleOfflineClients: [ClientInfo] {
        Array(offlineClients.prefix(offlinePageLimit))
    }

    var selfClientMAC: String? {
        _ = rawClients
        return cachedSelfClientMAC
    }

    var onlineTotalCount: Int {
        _ = rawClients
        return cachedOnlineTotalCount
    }

    var offlineTotalCount: Int {
        _ = rawClients
        return cachedOfflineTotalCount
    }

    var isDPIActivated: Bool {
        systemStatus?.isDPIActivated ?? false
    }

    var isNetworkOnlineForDPI: Bool {
        systemStatus?.isNetworkOnline ?? false
    }

    var isTimeSyncedForDPI: Bool {
        systemStatus?.isTimeSynced ?? false
    }

    var canActivateDPI: Bool {
        isNetworkOnlineForDPI && isTimeSyncedForDPI
    }

    func staticBindModuleName(systemInfo: SystemInfoResponse?) -> String {
        let supportsVLAN = systemInfo?.supportsVLAN ?? true
        return supportsVLAN ? "vlan_subnet" : "lan"
    }

    func supportsVPNFeature(systemInfo: SystemInfoResponse?) -> Bool {
        let mode = systemStatus?.systemMode ?? 0
        return (systemInfo?.supportsVPN ?? true) && mode == 0
    }

    func isSpeedLimitAvailable() -> Bool {
        guard let systemStatus else { return true }
        return systemStatus.supportsSpeedLimitMode && !systemStatus.isSpeedLimitBlockedByConflict
    }

    func speedLimitDisableReasons() -> [String] {
        var reasons: [String] = []
        if let systemStatus {
            if !systemStatus.supportsSpeedLimitMode {
                reasons.append(L10n.Clients.perDeviceSpeedLimitNot)
            }
            reasons.append(contentsOf: systemStatus.speedLimitConflictReasons)
        }
        return reasons
    }

    func staticBindEntry(for client: ClientInfo) -> StaticBindEntry? {
        _ = staticBindEntries
        return cachedStaticBindByMAC[client.normalizedMAC]
    }

    func staticBindWarning(for client: ClientInfo) -> StaticBindWarning? {
        staticBindWarning(for: client, bindEntry: staticBindEntry(for: client))
    }

    func staticBindWarning(for client: ClientInfo, bindEntry: StaticBindEntry?) -> StaticBindWarning? {
        if let reserved = bindEntry {
            if let lanIP = systemStatus?.system?.lanIP,
               let lanNetmask = systemStatus?.system?.lanNetmask,
               !lanIP.isEmpty,
               !lanNetmask.isEmpty,
               !ClientsValidation.isIPv4(reserved.ip, inSubnetIP: lanIP, netmask: lanNetmask) {
                return .differentSubnet(reservedIP: reserved.ip)
            }
            if !client.ip.isEmpty && reserved.ip != client.ip {
                return .differentActiveIP(reservedIP: reserved.ip)
            }
            return nil
        } else if client.ip.isEmpty {
            return .noIPv4
        }
        return nil
    }

    func isAccessBlocked(client: ClientInfo) -> Bool {
        _ = accessControlConfig
        return cachedActiveAccessMACSet.contains(client.normalizedMAC)
    }

    func isAccessSwitchDisabled(client: ClientInfo, isBlocked: Bool? = nil) -> Bool {
        if client.remote {
            return true
        }
        let isCurrentlyInList = isBlocked ?? isAccessBlocked(client: client)
        let overLimit = accessControlConfig.activeMACList.count >= ClientsValidation.maxAccessControlMACCount
        return overLimit && !isCurrentlyInList
    }

    func vpnUsingItem(for client: ClientInfo) -> VPNClientUsingStatusItem? {
        vpnUsingStatuses[client.normalizedMAC]
    }

    func hasActionableVPNTunnels(for client: ClientInfo) -> Bool {
        vpnTunnelConfig.tunnels.contains { $0.isActionable(for: client.normalizedMAC) }
    }

    func initialVPNTunnelSelection(for mac: String) -> Set<ClientsFlexibleID> {
        Set(
            vpnTunnelConfig.tunnels
                .filter { $0.isIncludedInMACList(for: mac) }
                .map(\.tunnelID)
        )
    }

    func orderedVPNTunnelIDs(selectedIDs: Set<ClientsFlexibleID>) -> [ClientsFlexibleID] {
        vpnTunnelConfig.tunnels
            .map(\.tunnelID)
            .filter { selectedIDs.contains($0) }
    }

    func hasRandomMACWarning(for client: ClientInfo) -> Bool {
        guard client.isRandomMAC else { return false }
        return client.hasSpeedLimit
            || isAccessBlocked(client: client)
            || staticBindEntry(for: client) != nil
    }

    // MARK: - F2.7 Clients Loading & Polling

    func startClientsPolling(systemInfo: SystemInfoResponse?) {
        let token = clientsPollingBox.nextGeneration()
        let interval = pollInterval

        let task = Task<Void, Never> { [weak self] in
            defer {
                self?.clientsPollingBox.clearIfCurrent(token)
            }
            if let initialSelf = self {
                guard !Task.isCancelled, initialSelf.clientsPollingBox.isCurrent(token) else { return }
                if !initialSelf.hasLoadedClients || initialSelf.isAutoRefreshEnabled {
                    await initialSelf.loadClients(
                        systemInfo: systemInfo,
                        isBackgroundRefresh: initialSelf.hasLoadedClients,
                        includeStaticConfig: true
                    )
                }
            } else {
                return
            }
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                guard !Task.isCancelled,
                      let self,
                      self.clientsPollingBox.isCurrent(token),
                      self.isAutoRefreshEnabled
                else {
                    break
                }
                await self.loadClients(
                    systemInfo: systemInfo,
                    isBackgroundRefresh: true,
                    includeStaticConfig: !self.hasLoadedStaticClientConfigs
                )
            }
        }
        clientsPollingBox.setTask(task)
    }

    func stopAllPolling() {
        stopClientsPolling()
        stopFlowPolling()
    }

    func stopClientsPolling() {
        clientsLoadGeneration &+= 1
        clientsPollingBox.cancel()
        isLoadingClients = false
        isRefreshingClients = false
    }

    func loadClients(
        systemInfo: SystemInfoResponse?,
        isBackgroundRefresh: Bool = false,
        includeStaticConfig: Bool = true
    ) async {
        clientsLoadGeneration &+= 1
        let loadGeneration = clientsLoadGeneration

        if !isBackgroundRefresh {
            if !hasLoadedClients {
                isLoadingClients = true
            } else {
                isRefreshingClients = true
            }
            if clientsErrorMessage != nil {
                clientsErrorMessage = nil
            }
        }

        defer {
            if clientsLoadGeneration == loadGeneration {
                if isRefreshingClients { isRefreshingClients = false }
                if isLoadingClients { isLoadingClients = false }
            }
        }

        do {
            let shouldFetchStatic = includeStaticConfig || !hasLoadedStaticClientConfigs
            let bindModule = staticBindModuleName(systemInfo: systemInfo)
            let fetchSubnets = shouldFetchStatic && bindModule == "vlan_subnet"

            async let statusTask: ClientsSystemStatusResponse? = try? rpcClient.call(
                module: "system",
                method: "get_status"
            )
            async let listTask: ClientsListResponse = rpcClient.call(
                module: "clients",
                method: "get_list"
            )
            async let cStatusTask: ClientsStatusResponse? = try? rpcClient.call(
                module: "clients",
                method: "get_status"
            )
            async let aclTask: BlackWhiteListConfigResponse? = shouldFetchStatic
                ? (try? rpcClient.call(module: "black_white_list", method: "get_config"))
                : nil
            async let bindTask: StaticBindListResponse? = shouldFetchStatic
                ? (try? rpcClient.call(module: bindModule, method: "get_static_bind_list"))
                : nil
            async let subnetsTask: VLANSubnetsResponse? = fetchSubnets
                ? (try? rpcClient.call(module: "vlan_subnet", method: "get_subnets"))
                : nil

            let (statusResp, listResponse, cStatus, aclConfig, bindResp, subnetsResp) = try await (
                statusTask,
                listTask,
                cStatusTask,
                aclTask,
                bindTask,
                subnetsTask
            )
            guard !Task.isCancelled, clientsLoadGeneration == loadGeneration else { return }

            let effectiveMode = statusResp?.systemMode ?? systemStatus?.systemMode ?? 0
            let vpnEnabled = (systemInfo?.supportsVPN ?? true) && effectiveMode == 0

            let vpnList: [VPNClientUsingStatusItem]?
            let tunnelsResp: VPNTunnelListResponse?
            if vpnEnabled {
                async let vpnListTask: [VPNClientUsingStatusItem]? = try? rpcClient.call(
                    module: "vpn-client",
                    method: "get_vpn_using_status"
                )
                async let tunnelsTask: VPNTunnelListResponse? = shouldFetchStatic
                    ? (try? rpcClient.call(module: "vpn-client", method: "get_tunnel"))
                    : nil
                (vpnList, tunnelsResp) = await (vpnListTask, tunnelsTask)
            } else {
                vpnList = nil
                tunnelsResp = nil
            }
            guard !Task.isCancelled, clientsLoadGeneration == loadGeneration else { return }

            // Commit all @Observable mutations in one single synchronous batch with equality guards.
            if let statusResp, self.systemStatus != statusResp {
                self.systemStatus = statusResp
            }
            if self.rawClients != listResponse.clients {
                self.rawClients = listResponse.clients
            }
            if let cStatus, self.clientsStatus != cStatus {
                self.clientsStatus = cStatus
            }
            if let aclConfig, self.accessControlConfig != aclConfig {
                self.accessControlConfig = aclConfig
            }
            if let bindResp, self.staticBindEntries != bindResp.staticBindList {
                self.staticBindEntries = bindResp.staticBindList
            }
            if let subnetsResp, self.vlanSubnets != subnetsResp.subnets {
                self.vlanSubnets = subnetsResp.subnets
            }
            if vpnEnabled {
                if let vpnList {
                    let nextMap = Dictionary(
                        vpnList.map { ($0.normalizedMAC, $0) },
                        uniquingKeysWith: { _, latest in latest }
                    )
                    if self.vpnUsingStatuses != nextMap {
                        self.vpnUsingStatuses = nextMap
                    }
                }
                if let tunnelsResp, self.vpnTunnelConfig != tunnelsResp {
                    self.vpnTunnelConfig = tunnelsResp
                }
            } else {
                if !self.vpnUsingStatuses.isEmpty {
                    self.vpnUsingStatuses = [:]
                }
                let emptyTunnels = VPNTunnelListResponse()
                if self.vpnTunnelConfig != emptyTunnels {
                    self.vpnTunnelConfig = emptyTunnels
                }
            }

            if shouldFetchStatic {
                self.hasLoadedStaticClientConfigs = true
            }
            if !self.hasLoadedClients { self.hasLoadedClients = true }
            if self.clientsErrorMessage != nil { self.clientsErrorMessage = nil }
            if self.lastBackgroundRefreshError != nil { self.lastBackgroundRefreshError = nil }
        } catch {
            guard !error.isCancellationError, clientsLoadGeneration == loadGeneration else {
                return
            }
            if isBackgroundRefresh {
                if self.lastBackgroundRefreshError != error.localizedDescription {
                    self.lastBackgroundRefreshError = error.localizedDescription
                }
            } else if !hasLoadedClients {
                self.clientsErrorMessage = error.localizedDescription
            } else {
                self.lastBackgroundRefreshError = error.localizedDescription
            }
        }
    }

    // MARK: - F2.7 Client Mutations

    func updateClientInfo(
        mac: String,
        alias: String,
        deviceClass: ClientDeviceClass,
        systemInfo: SystemInfoResponse?
    ) async -> Bool {
        if let err = ClientsValidation.validateAlias(alias) {
            toastManager.showError(err)
            return false
        }

        let normalized = ClientsValidation.normalizeMAC(mac) ?? mac.uppercased()
        isSavingClientAction = true
        defer { isSavingClientAction = false }

        do {
            try await rpcClient.callVoid(
                module: "clients",
                method: "set_info",
                params: ClientsSetInfoParams(
                    mac: normalized,
                    alias: alias.trimmingCharacters(in: .whitespacesAndNewlines),
                    deviceClass: deviceClass.rpcValue
                )
            )
            toastManager.showSuccess(L10n.Clients.deviceInfoUpdated)
            await loadClients(systemInfo: systemInfo, isBackgroundRefresh: true)
            return true
        } catch {
            toastManager.showError(L10n.Clients.failedToUpdateDeviceInfo(error.localizedDescription))
            return false
        }
    }

    func removeOfflineClient(mac: String, systemInfo: SystemInfoResponse?) async {
        let normalized = ClientsValidation.normalizeMAC(mac) ?? mac.uppercased()
        isSavingClientAction = true
        defer { isSavingClientAction = false }

        do {
            try await rpcClient.callVoid(
                module: "clients",
                method: "remove_offline",
                params: ClientsRemoveOfflineParams(mac: normalized)
            )
            toastManager.showSuccess(L10n.Clients.offlineDeviceRemoved)
            await loadClients(systemInfo: systemInfo, isBackgroundRefresh: true)
        } catch {
            toastManager.showError(L10n.Clients.failedToRemoveOfflineDevice(error.localizedDescription))
        }
    }

    func clearAllOfflineClients(systemInfo: SystemInfoResponse?) async {
        isSavingClientAction = true
        defer { isSavingClientAction = false }

        do {
            try await rpcClient.callVoid(
                module: "clients",
                method: "remove_offline",
                params: ClientsRemoveOfflineParams(mac: "FF:FF:FF:FF:FF:FF")
            )
            toastManager.showSuccess(L10n.Clients.clearedAllOfflineDevices)
            await loadClients(systemInfo: systemInfo, isBackgroundRefresh: true)
        } catch {
            toastManager.showError(L10n.Clients.failedToClearOfflineDevices(error.localizedDescription))
        }
    }

    func cleanTraffic(systemInfo: SystemInfoResponse?) async {
        isSavingClientAction = true
        defer { isSavingClientAction = false }

        do {
            try await rpcClient.callVoid(
                module: "clients",
                method: "clean_traffic"
            )
            toastManager.showSuccess(L10n.Clients.clientTrafficStatisticsReset)
            await loadClients(systemInfo: systemInfo, isBackgroundRefresh: true)
        } catch {
            toastManager.showError(L10n.Clients.failedToResetTrafficCounters(error.localizedDescription))
        }
    }

    func setAutoRemoveOffline(_ enabled: Bool, systemInfo: SystemInfoResponse?) async {
        isSavingClientAction = true
        defer { isSavingClientAction = false }

        do {
            try await rpcClient.callVoid(
                module: "clients",
                method: "set_cache_offline",
                params: ClientsSetCacheOfflineParams(autoRemoveOffline: enabled)
            )
            clientsStatus = ClientsStatusResponse(
                cableTotal: clientsStatus.cableTotal,
                wirelessTotal: clientsStatus.wirelessTotal,
                usbethTotal: clientsStatus.usbethTotal,
                autoRemoveOffline: enabled
            )
            toastManager.showSuccess(enabled ? L10n.Clients.autoCleanupOfOfflineDevicesTurnedOn : L10n.Clients.autoCleanupOfflineDevicesTurned)
            await loadClients(systemInfo: systemInfo, isBackgroundRefresh: true)
        } catch {
            toastManager.showError(L10n.Clients.failedToConfigureAutoCleanup(error.localizedDescription))
        }
    }

    // MARK: - F2.7 Speed Limit (`qos.*`)

    func setSpeedLimit(
        mac: String,
        downloadKBps: Int64,
        uploadKBps: Int64,
        systemInfo: SystemInfoResponse?
    ) async -> Bool {
        if let systemStatus, !systemStatus.supportsSpeedLimitMode {
            toastManager.showError(L10n.Clients.perDeviceSpeedLimitNotSupportedCurrent)
            return false
        }
        if let systemStatus, systemStatus.isSpeedLimitBlockedByConflict {
            toastManager.showError(L10n.Clients.speedLimitUnavailableDueConflicting(systemStatus.speedLimitConflictReasons.joined(separator: L10n.Common.listSeparator)))
            return false
        }
        guard (0...ClientsValidation.maxSpeedLimitKBps).contains(downloadKBps),
              (0...ClientsValidation.maxSpeedLimitKBps).contains(uploadKBps)
        else {
            toastManager.showError(L10n.Clients.speedLimitOutAllowedRange(ClientsValidation.maxSpeedLimitKBps))
            return false
        }

        let normalized = ClientsValidation.normalizeMAC(mac) ?? mac.uppercased()
        isSavingClientAction = true
        defer { isSavingClientAction = false }

        do {
            if downloadKBps == 0 && uploadKBps == 0 {
                try await rpcClient.callVoid(
                    module: "qos",
                    method: "remove_speed_limit_rule",
                    params: QoSRemoveSpeedLimitParams(mac: normalized),
                    timeoutInterval: 30
                )
                toastManager.showSuccess(L10n.Clients.deviceSpeedLimitRemoved)
            } else {
                try await rpcClient.callVoid(
                    module: "qos",
                    method: "set_speed_limit_rule",
                    params: QoSSetSpeedLimitParams(
                        mac: normalized,
                        download: downloadKBps,
                        upload: uploadKBps
                    ),
                    timeoutInterval: 30
                )
                toastManager.showSuccess(L10n.Clients.deviceSpeedLimitApplied)
            }
            await loadClients(systemInfo: systemInfo, isBackgroundRefresh: true)
            return true
        } catch {
            toastManager.showError(L10n.Clients.failedToSetSpeedLimit(error.localizedDescription))
            return false
        }
    }

    func removeSpeedLimit(mac: String, systemInfo: SystemInfoResponse?) async -> Bool {
        let normalized = ClientsValidation.normalizeMAC(mac) ?? mac.uppercased()
        isSavingClientAction = true
        defer { isSavingClientAction = false }

        do {
            try await rpcClient.callVoid(
                module: "qos",
                method: "remove_speed_limit_rule",
                params: QoSRemoveSpeedLimitParams(mac: normalized),
                timeoutInterval: 30
            )
            toastManager.showSuccess(L10n.Clients.deviceSpeedLimitRemovedV2)
            await loadClients(systemInfo: systemInfo, isBackgroundRefresh: true)
            return true
        } catch {
            toastManager.showError(L10n.Clients.failedToRemoveSpeedLimit(error.localizedDescription))
            return false
        }
    }

    // MARK: - F2.7 Access Control (`black_white_list.*`)

    func toggleClientAccess(
        client: ClientInfo,
        enabled: Bool,
        systemInfo: SystemInfoResponse?
    ) async {
        if client.remote {
            toastManager.showError(L10n.Clients.cannotBlockAccessCurrentManagement)
            return
        }
        let mode = accessControlConfig.resolvedMode
        if enabled && accessControlConfig.activeMACList.count >= ClientsValidation.maxAccessControlMACCount {
            toastManager.showError(L10n.Clients.accessControlListLimitReached(ClientsValidation.maxAccessControlMACCount))
            return
        }

        let normalized = client.normalizedMAC
        isSavingClientAction = true
        defer { isSavingClientAction = false }

        do {
            try await rpcClient.callVoid(
                module: "black_white_list",
                method: "set_single_mac",
                params: BlackWhiteListSetSingleMacParams(
                    mode: mode.rawValue,
                    operate: enabled ? "add" : "del",
                    mac: normalized
                )
            )
            toastManager.showSuccess(
                enabled
                    ? L10n.Clients.addedDeviceTo(mode.shortTitle)
                    : L10n.Clients.removedDeviceFrom(mode.shortTitle)
            )
            await loadClients(systemInfo: systemInfo, isBackgroundRefresh: true)
        } catch {
            toastManager.showError(L10n.Clients.failedToUpdateAccessControl(error.localizedDescription))
        }
    }

    func saveAccessControlConfig(
        mode: AccessControlMode,
        macs: [String],
        systemInfo: SystemInfoResponse?
    ) async -> Bool {
        let prepared = ClientsValidation.prepareAccessControlMACsForSave(
            mode: mode,
            macs: macs,
            selfMAC: selfClientMAC
        )
        if let validationError = prepared.error {
            toastManager.showError(validationError)
            return false
        }

        isSavingClientAction = true
        defer { isSavingClientAction = false }

        do {
            try await rpcClient.callVoid(
                module: "black_white_list",
                method: "set_config",
                params: BlackWhiteListSetConfigParams(mode: mode.rawValue, mac: prepared.macs)
            )
            toastManager.showSuccess(L10n.Clients.savedConfiguration(mode.shortTitle))
            await loadClients(systemInfo: systemInfo, isBackgroundRefresh: true)
            return true
        } catch {
            toastManager.showError(L10n.Clients.failedSaveAccessControlList(error.localizedDescription))
            return false
        }
    }

    // MARK: - F2.7 Static IP Bind (`vlan_subnet.*` / `lan.*`)

    func addStaticBind(
        name: String,
        mac: String,
        ip: String,
        hostname: String,
        oneClick: Bool,
        displayName: String? = nil,
        systemInfo: SystemInfoResponse?
    ) async -> Bool {
        guard let normalizedMAC = ClientsValidation.normalizeMAC(mac) else {
            toastManager.showError(L10n.Common.invalidMacAddressFormat)
            return false
        }
        let trimmedIP = ip.trimmingCharacters(in: .whitespacesAndNewlines)
        guard ClientsValidation.isValidIPv4(trimmedIP) else {
            toastManager.showError(L10n.Common.enterValidIpv4Address)
            return false
        }
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if let nameError = ClientsValidation.validateStaticBindName(trimmedName) {
            toastManager.showError(nameError)
            return false
        }
        let trimmedHost = hostname.trimmingCharacters(in: .whitespacesAndNewlines)
        if !oneClick, let hostError = ClientsValidation.validateHostname(trimmedHost) {
            toastManager.showError(hostError)
            return false
        }

        let module = staticBindModuleName(systemInfo: systemInfo)
        isSavingClientAction = true
        defer { isSavingClientAction = false }

        do {
            let params = AddStaticBindParams(
                name: trimmedName,
                mac: normalizedMAC,
                ip: trimmedIP,
                hostname: trimmedHost,
                oneClick: oneClick ? true : nil,
                displayName: oneClick ? nil : (displayName ?? "main")
            )
            try await rpcClient.callVoid(
                module: module,
                method: "add_static_bind",
                params: params
            )
            toastManager.showSuccess(L10n.Clients.addedStaticIpBinding(trimmedIP))
            await loadClients(systemInfo: systemInfo, isBackgroundRefresh: true)
            return true
        } catch {
            toastManager.showError(ClientsErrorMapper.mapStaticBindError(error))
            return false
        }
    }

    func updateStaticBind(
        mac: String,
        ip: String,
        hostname: String,
        name: String,
        displayName: String = "main",
        systemInfo: SystemInfoResponse?
    ) async -> Bool {
        guard let normalizedMAC = ClientsValidation.normalizeMAC(mac) else {
            toastManager.showError(L10n.Common.invalidMacAddressFormat)
            return false
        }
        let trimmedIP = ip.trimmingCharacters(in: .whitespacesAndNewlines)
        guard ClientsValidation.isValidIPv4(trimmedIP) else {
            toastManager.showError(L10n.Common.enterValidIpv4Address)
            return false
        }
        let trimmedHostname = hostname.trimmingCharacters(in: .whitespacesAndNewlines)
        if let hostError = ClientsValidation.validateHostname(trimmedHostname) {
            toastManager.showError(hostError)
            return false
        }
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if let nameError = ClientsValidation.validateStaticBindName(trimmedName) {
            toastManager.showError(nameError)
            return false
        }

        guard !isSavingClientAction else { return false }
        let module = staticBindModuleName(systemInfo: systemInfo)
        isSavingClientAction = true
        defer { isSavingClientAction = false }

        do {
            try await rpcClient.callVoid(
                module: module,
                method: "set_static_bind",
                params: SetStaticBindParams(
                    mac: normalizedMAC,
                    ip: trimmedIP,
                    hostname: trimmedHostname,
                    name: trimmedName,
                    displayName: displayName
                )
            )
            toastManager.showSuccess(L10n.Clients.staticIpBindingUpdated)
            await loadClients(systemInfo: systemInfo, isBackgroundRefresh: true)
            return true
        } catch {
            toastManager.showError(ClientsErrorMapper.mapStaticBindError(error))
            return false
        }
    }

    func removeStaticBind(
        mac: String?,
        mode: Int = 0,
        displayName: String? = nil,
        systemInfo: SystemInfoResponse?
    ) async -> Bool {
        let normalizedMAC = mac.flatMap { ClientsValidation.normalizeMAC($0) ?? $0.uppercased() }
        let module = staticBindModuleName(systemInfo: systemInfo)
        isSavingClientAction = true
        defer { isSavingClientAction = false }

        do {
            try await rpcClient.callVoid(
                module: module,
                method: "remove_static_bind",
                params: RemoveStaticBindParams(
                    mac: normalizedMAC,
                    mode: mode,
                    displayName: displayName
                )
            )
            toastManager.showSuccess(L10n.Clients.staticIpBindingRemoved)
            await loadClients(systemInfo: systemInfo, isBackgroundRefresh: true)
            return true
        } catch {
            toastManager.showError(ClientsErrorMapper.mapStaticBindError(error))
            return false
        }
    }

    // MARK: - F2.7 Per-MAC VPN Policy (`vpn-client.set_single_mac`)

    func setClientVPNTunnels(
        mac: String,
        tunnelIDs: [ClientsFlexibleID],
        systemInfo: SystemInfoResponse?
    ) async -> Bool {
        let normalized = ClientsValidation.normalizeMAC(mac) ?? mac.uppercased()
        isSavingClientAction = true
        defer { isSavingClientAction = false }

        do {
            try await rpcClient.callVoid(
                module: "vpn-client",
                method: "set_single_mac",
                params: VPNSetSingleMacParams(mac: normalized, tunnelIDList: tunnelIDs)
            )
            toastManager.showSuccess(L10n.Clients.deviceVpnTunnelPolicyUpdated)
            await loadClients(systemInfo: systemInfo, isBackgroundRefresh: true)
            return true
        } catch {
            toastManager.showError(L10n.Clients.failedToUpdateVpnPolicy(error.localizedDescription))
            return false
        }
    }

    // MARK: - F2.8 DPI Base Service Activation (`dpi.enable_dpi_base_service`)

    func enableDPIBaseService(
        service: DPIServiceType,
        systemInfo: SystemInfoResponse?
    ) async -> Bool {
        isActivatingDPI = true
        defer { isActivatingDPI = false }

        do {
            let response: DPIEnableBaseServiceResponse = try await rpcClient.call(
                module: "dpi",
                method: "enable_dpi_base_service",
                params: DPIEnableBaseServiceParams(enable: true, service: service.rawValue),
                timeoutInterval: 60
            )
            if let mappedError = ClientsErrorMapper.mapDPIEnableStatus(response.status.value) {
                toastManager.showError(mappedError)
                return false
            }

            if let refreshedStatus: ClientsSystemStatusResponse = try? await rpcClient.call(
                module: "system",
                method: "get_status"
            ) {
                self.systemStatus = refreshedStatus
            }

            toastManager.showSuccess(L10n.Clients.dpiEngineEnabled(service.title))
            switch service {
            case .flowStatistics:
                await loadFlowStatistics(systemInfo: systemInfo, isBackgroundRefresh: false)
            case .contentProtection:
                await loadContentProtection(systemInfo: systemInfo)
            case .qos:
                break
            }
            return true
        } catch {
            toastManager.showError(L10n.Common.failedEnableDpiBaseService(error.localizedDescription))
            return false
        }
    }

    // MARK: - F2.8 Flow Statistics (`flow_statistics.*`)

    func startFlowPolling(systemInfo: SystemInfoResponse?, performInitialLoad: Bool = true) {
        flowPollingGeneration &+= 1
        flowPollingBox.cancel()
        let generation = flowPollingGeneration
        let interval = flowPollInterval

        let task = Task<Void, Never> { [weak self] in
            if performInitialLoad {
                guard let self, !Task.isCancelled, generation == self.flowPollingGeneration else { return }
                await self.loadFlowStatistics(systemInfo: systemInfo, isBackgroundRefresh: self.hasLoadedFlowStats)
            }
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                guard !Task.isCancelled, let self, generation == self.flowPollingGeneration else { break }
                if self.isDPIActivated && self.flowRule.enable {
                    await self.loadFlowStatistics(systemInfo: systemInfo, isBackgroundRefresh: true)
                }
            }
        }
        flowPollingBox.setTask(task)
    }

    func stopFlowPolling() {
        flowPollingGeneration &+= 1
        flowLoadGeneration &+= 1
        flowPollingBox.cancel()
        isLoadingFlowStats = false
        isRefreshingFlowStats = false
    }

    func loadFlowStatistics(systemInfo: SystemInfoResponse?, isBackgroundRefresh: Bool = false) async {
        flowLoadGeneration &+= 1
        let loadGeneration = flowLoadGeneration

        if !isBackgroundRefresh {
            if !hasLoadedFlowStats {
                isLoadingFlowStats = true
            } else {
                isRefreshingFlowStats = true
            }
            if flowErrorMessage != nil {
                flowErrorMessage = nil
            }
        }

        defer {
            if flowLoadGeneration == loadGeneration {
                if isRefreshingFlowStats { isRefreshingFlowStats = false }
                if isLoadingFlowStats { isLoadingFlowStats = false }
            }
        }

        do {
            let needsClients = rawClients.isEmpty
            async let statusTask: ClientsSystemStatusResponse = rpcClient.call(
                module: "system",
                method: "get_status"
            )
            async let clientsTask: ClientsListResponse? = needsClients
                ? (try? rpcClient.call(module: "clients", method: "get_list"))
                : nil

            let (statusResp, listResp) = try await (statusTask, clientsTask)
            guard !Task.isCancelled, flowLoadGeneration == loadGeneration else { return }

            if self.systemStatus != statusResp {
                self.systemStatus = statusResp
            }
            if let listResp, self.rawClients != listResp.clients {
                self.rawClients = listResp.clients
            }

            guard statusResp.isDPIActivated else {
                if !self.hasLoadedFlowStats { self.hasLoadedFlowStats = true }
                if self.flowErrorMessage != nil { self.flowErrorMessage = nil }
                return
            }

            let targetClientMAC = selectedFlowClientMAC
            async let ruleTask: FlowStatisticsRuleResponse = rpcClient.call(
                module: "flow_statistics",
                method: "get_statistics_rule",
                params: FlowStatisticsSearchParams(searchClient: targetClientMAC)
            )
            async let topTask: EmptyArrayOrObject<TopAppFlowStatsResponse> = rpcClient.call(
                module: "flow_statistics",
                method: "get_top_app_flow_statistics",
                params: FlowTopAppsParams(top: "10", searchClient: targetClientMAC)
            )
            async let appsTask: EmptyArrayOrObject<FlowStatsResponse> = rpcClient.call(
                module: "flow_statistics",
                method: "get_flow_statistics",
                params: FlowStatisticsSearchParams(searchClient: targetClientMAC)
            )
            async let statsTask: DPIStatsResponse? = try? rpcClient.call(
                module: "dpi",
                method: "get_dpi_stats"
            )

            let (ruleResp, topResp, appsResp, statsResp) = try await (ruleTask, topTask, appsTask, statsTask)
            guard !Task.isCancelled, flowLoadGeneration == loadGeneration else { return }

            if self.flowRule != ruleResp {
                self.flowRule = ruleResp
            }
            if self.selectedFlowTimeframe != ruleResp.timeframe {
                self.selectedFlowTimeframe = ruleResp.timeframe
            }
            let nextTop = topResp.value ?? TopAppFlowStatsResponse()
            if self.topAppStats != nextTop {
                self.topAppStats = nextTop
            }
            let nextFlow = appsResp.value ?? FlowStatsResponse()
            if self.flowStats != nextFlow {
                self.flowStats = nextFlow
            }
            if let statsResp, self.dpiStats != statsResp {
                self.dpiStats = statsResp
            }

            if !self.hasLoadedFlowStats { self.hasLoadedFlowStats = true }
            if self.flowErrorMessage != nil { self.flowErrorMessage = nil }
            if self.lastFlowBackgroundError != nil { self.lastFlowBackgroundError = nil }
        } catch {
            guard !error.isCancellationError, flowLoadGeneration == loadGeneration else {
                return
            }
            if isBackgroundRefresh {
                if self.lastFlowBackgroundError != error.localizedDescription {
                    self.lastFlowBackgroundError = error.localizedDescription
                }
            } else if !hasLoadedFlowStats {
                self.flowErrorMessage = error.localizedDescription
            } else {
                self.lastFlowBackgroundError = error.localizedDescription
            }
        }
    }

    func saveFlowStatisticsRule(
        enable: Bool,
        timeframe: FlowTimeframe,
        systemInfo: SystemInfoResponse?
    ) async -> Bool {
        isSavingFlowStats = true
        defer { isSavingFlowStats = false }

        do {
            try await rpcClient.callVoid(
                module: "flow_statistics",
                method: "set_statistics_rule",
                params: FlowStatisticsSetRuleParams(
                    enable: enable,
                    time: timeframe.rawValue,
                    type: "app"
                )
            )
            self.selectedFlowTimeframe = timeframe
            self.flowRule = FlowStatisticsRuleResponse(enable: enable, type: "app", time: timeframe.rawValue)
            toastManager.showSuccess(enable ? L10n.Clients.trafficStatisticsSettingsApplied : L10n.Clients.trafficStatisticsTurnedOff)
            await loadFlowStatistics(systemInfo: systemInfo, isBackgroundRefresh: true)
            return true
        } catch {
            toastManager.showError(L10n.Clients.failedSaveTrafficStatisticsSettings(error.localizedDescription))
            return false
        }
    }

    func clearFlowStatistics(systemInfo: SystemInfoResponse?) async {
        isSavingFlowStats = true
        defer { isSavingFlowStats = false }

        do {
            try await rpcClient.callVoid(
                module: "flow_statistics",
                method: "clear_statistics"
            )
            toastManager.showSuccess(L10n.Clients.trafficStatisticsCleared)
            await loadFlowStatistics(systemInfo: systemInfo, isBackgroundRefresh: true)
        } catch {
            toastManager.showError(L10n.Clients.failedToClearStatistics(error.localizedDescription))
        }
    }

    func loadAppFlowDetail(entry: FlowAppEntry) async {
        appFlowDetailLoadGeneration &+= 1
        let loadGeneration = appFlowDetailLoadGeneration

        isLoadingAppDetail = true
        selectedAppDetail = nil
        defer {
            if appFlowDetailLoadGeneration == loadGeneration {
                isLoadingAppDetail = false
            }
        }

        do {
            let detail: AppFlowDetailResponse = try await rpcClient.call(
                module: "flow_statistics",
                method: "get_app_flow_statistics",
                params: FlowAppDetailParams(
                    applicationID: entry.applicationID,
                    applicationName: entry.applicationName,
                    searchClient: selectedFlowClientMAC
                )
            )
            guard !Task.isCancelled, appFlowDetailLoadGeneration == loadGeneration else { return }
            self.selectedAppDetail = detail
        } catch {
            guard !error.isCancellationError, appFlowDetailLoadGeneration == loadGeneration else { return }
            toastManager.showError(L10n.Clients.failedLoadAppTrafficDetails(error.localizedDescription))
        }
    }

    func toggleAppContentProtection(
        applicationName: String,
        currentlyBlocked: Bool
    ) async -> Bool {
        guard systemStatus?.system?.contentProtectionEnabled == true else {
            toastManager.showError(L10n.Clients.enableMasterContentFilteringSwitch)
            return false
        }
        isSavingFlowStats = true
        defer { isSavingFlowStats = false }

        let action = currentlyBlocked ? "del" : "add"
        do {
            try await rpcClient.callVoid(
                module: "dpi",
                method: "mod_app_content_protection",
                params: ModAppContentProtectionParams(action: action, app: applicationName)
            )
            if let existing = selectedAppDetail, existing.applicationName == applicationName {
                selectedAppDetail = AppFlowDetailResponse(
                    applicationID: existing.applicationID,
                    applicationName: existing.applicationName,
                    label: existing.label,
                    desc: existing.desc,
                    logo: existing.logo,
                    url: existing.url,
                    applicationBlock: !currentlyBlocked,
                    maxBytes: existing.maxBytes,
                    totalDownload: existing.totalDownload,
                    totalUpload: existing.totalUpload,
                    timeSeries: existing.timeSeries,
                    clients: existing.clients
                )
            }
            toastManager.showSuccess(currentlyBlocked ? L10n.Clients.removedAppFromContentFilter : L10n.Clients.addedAppContentFilterBlocklist)
            return true
        } catch {
            toastManager.showError(L10n.Clients.failedUpdateAppBlockingStatus(error.localizedDescription))
            return false
        }
    }

    // MARK: - F2.8 Content Protection (`dpi.*content_protection`, `dpi.get_apps`, `dpi.get_dpi_stats`)

    func loadContentProtection(systemInfo: SystemInfoResponse?) async {
        contentProtectionLoadGeneration &+= 1
        let loadGeneration = contentProtectionLoadGeneration

        if !hasLoadedContentProtection {
            isLoadingContentProtection = true
        }
        contentProtectionErrorMessage = nil
        defer {
            if contentProtectionLoadGeneration == loadGeneration {
                isLoadingContentProtection = false
            }
        }

        do {
            let statusResp: ClientsSystemStatusResponse = try await rpcClient.call(
                module: "system",
                method: "get_status"
            )
            guard !Task.isCancelled, contentProtectionLoadGeneration == loadGeneration else { return }
            self.systemStatus = statusResp

            guard statusResp.isDPIActivated else {
                self.hasLoadedContentProtection = true
                return
            }

            async let configTask: ContentProtectionConfigResponse = rpcClient.call(
                module: "dpi",
                method: "get_content_protection"
            )
            async let appsTask: [DPIAppCategory] = rpcClient.call(
                module: "dpi",
                method: "get_apps"
            )
            async let statsTask: DPIStatsResponse? = try? rpcClient.call(
                module: "dpi",
                method: "get_dpi_stats"
            )

            let (configResp, appsResp) = try await (configTask, appsTask)
            let statsResp = await statsTask
            guard !Task.isCancelled, contentProtectionLoadGeneration == loadGeneration else { return }

            self.contentProtectionConfig = configResp
            self.contentProtectionCategories = appsResp
            if let statsResp {
                self.dpiStats = statsResp
            }

            self.hasLoadedContentProtection = true
        } catch {
            guard !error.isCancellationError, contentProtectionLoadGeneration == loadGeneration else { return }
            if !hasLoadedContentProtection {
                self.contentProtectionErrorMessage = error.localizedDescription
            } else {
                toastManager.showError(L10n.Clients.failedToRefreshContentFiltering(error.localizedDescription))
            }
        }
    }

    func saveContentProtection(
        enable: Bool,
        categories: Set<String>,
        apps: Set<String>,
        domainText: String,
        systemInfo: SystemInfoResponse?
    ) async -> Bool {
        let validation = ClientsValidation.validateContentProtectionDomains(domainText)
        if let err = validation.error {
            toastManager.showError(err)
            return false
        }

        guard !isSavingContentProtection else { return false }
        isSavingContentProtection = true
        defer { isSavingContentProtection = false }

        do {
            try await rpcClient.callVoid(
                module: "dpi",
                method: "set_content_protection",
                params: SetContentProtectionParams(
                    enable: enable,
                    appList: apps.sorted(),
                    categoryList: categories.sorted(),
                    domainList: validation.entries
                )
            )
            toastManager.showSuccess(L10n.Clients.savedContentFilterConfiguration)
            await loadContentProtection(systemInfo: systemInfo)
            return true
        } catch {
            toastManager.showError(L10n.Clients.failedSaveContentFilteringSettings(error.localizedDescription))
            return false
        }
    }

    // MARK: - F2.8 Parental Control (`parental-control.*`)

    func loadParentalControl(systemInfo: SystemInfoResponse?) async {
        parentalLoadGeneration &+= 1
        let loadGeneration = parentalLoadGeneration

        if !hasLoadedParentalControl {
            isLoadingParentalControl = true
        }
        parentalControlErrorMessage = nil
        defer {
            if parentalLoadGeneration == loadGeneration {
                isLoadingParentalControl = false
            }
        }

        do {
            let statusResp: ClientsSystemStatusResponse? = try? await rpcClient.call(
                module: "system",
                method: "get_status"
            )
            guard !Task.isCancelled, parentalLoadGeneration == loadGeneration else { return }
            if let statusResp {
                self.systemStatus = statusResp
            }

            if rawClients.isEmpty {
                let listResp: ClientsListResponse? = try? await rpcClient.call(
                    module: "clients",
                    method: "get_list"
                )
                guard !Task.isCancelled, parentalLoadGeneration == loadGeneration else { return }
                if let listResp {
                    self.rawClients = listResp.clients
                }
            }

            let configResp: ParentalControlConfigResponse = try await rpcClient.call(
                module: "parental-control",
                method: "get_config"
            )
            guard !Task.isCancelled, parentalLoadGeneration == loadGeneration else { return }
            self.parentalControlConfig = configResp

            let appCats: [DPIAppCategory]? = try? await rpcClient.call(
                module: "parental-control",
                method: "get_app_list"
            )
            guard !Task.isCancelled, parentalLoadGeneration == loadGeneration else { return }
            if let appCats {
                self.parentalAppCategories = appCats
            }

            self.hasLoadedParentalControl = true
        } catch {
            guard !error.isCancellationError, parentalLoadGeneration == loadGeneration else { return }
            if !hasLoadedParentalControl {
                self.parentalControlErrorMessage = error.localizedDescription
            } else {
                toastManager.showError(L10n.Clients.failedToRefreshParentalControls(error.localizedDescription))
            }
        }
    }

    func setParentalControlEnabled(_ enabled: Bool, systemInfo: SystemInfoResponse?) async -> Bool {
        if enabled && (systemStatus?.netnatEnabled ?? false) {
            toastManager.showError(L10n.Clients.disableNetworkAccelerationNetnatBefore)
            return false
        }

        isSavingParentalControl = true
        defer { isSavingParentalControl = false }

        do {
            try await rpcClient.callVoid(
                module: "parental-control",
                method: "set_config",
                params: ParentalControlSetConfigParams(enable: enabled)
            )
            parentalControlConfig = ParentalControlConfigResponse(
                enable: enabled,
                groups: parentalControlConfig.groups,
                isInitialized: parentalControlConfig.isInitialized
            )
            toastManager.showSuccess(enabled ? L10n.Clients.parentalControlsEnabled : L10n.Clients.parentalControlsTurnedOff)
            await loadParentalControl(systemInfo: systemInfo)
            return true
        } catch {
            toastManager.showError(L10n.Clients.failedUpdateParentalControlToggle(error.localizedDescription))
            return false
        }
    }

    func addParentalControlGroup(
        _ draft: ParentalGroupDraft,
        systemInfo: SystemInfoResponse?
    ) async -> Bool {
        if parentalControlConfig.groups.count >= ClientsValidation.maxParentalGroups {
            toastManager.showError(L10n.Clients.youCanCreateUpParental(ClientsValidation.maxParentalGroups))
            return false
        }
        guard let validated = validateParentalGroupDraft(draft) else {
            return false
        }

        isSavingParentalControl = true
        defer { isSavingParentalControl = false }

        do {
            try await rpcClient.callVoid(
                module: "parental-control",
                method: "add_group",
                params: ParentalControlAddGroupParams(
                    name: validated.name,
                    enabled: draft.enabled,
                    macs: validated.macs,
                    apps: draft.selectedApps.sorted(),
                    blacklist: validated.blacklist,
                    category: draft.selectedCategories.sorted(),
                    schedulesEnabled: draft.schedulesEnabled,
                    schedulesDays: draft.scheduleMode.rawValue,
                    schedules: draft.resolvedSchedules()
                )
            )
            toastManager.showSuccess(L10n.Clients.addedParentalControlGroup(validated.name))
            await loadParentalControl(systemInfo: systemInfo)
            return true
        } catch {
            toastManager.showError(L10n.Clients.failedAddParentalControlGroup(error.localizedDescription))
            return false
        }
    }

    func updateParentalControlGroup(
        id: ClientsFlexibleID,
        draft: ParentalGroupDraft,
        systemInfo: SystemInfoResponse?
    ) async -> Bool {
        guard let validated = validateParentalGroupDraft(draft) else {
            return false
        }

        isSavingParentalControl = true
        defer { isSavingParentalControl = false }

        do {
            try await rpcClient.callVoid(
                module: "parental-control",
                method: "set_group",
                params: ParentalControlSetGroupParams(
                    id: id,
                    name: validated.name,
                    enabled: draft.enabled,
                    macs: validated.macs,
                    apps: draft.selectedApps.sorted(),
                    blacklist: validated.blacklist,
                    category: draft.selectedCategories.sorted(),
                    schedulesEnabled: draft.schedulesEnabled,
                    schedulesDays: draft.scheduleMode.rawValue,
                    schedules: draft.resolvedSchedules()
                )
            )
            toastManager.showSuccess(L10n.Clients.updatedGroup(validated.name))
            await loadParentalControl(systemInfo: systemInfo)
            return true
        } catch {
            toastManager.showError(L10n.Common.failedToUpdateGroup(error.localizedDescription))
            return false
        }
    }

    func toggleParentalControlGroupEnabled(
        id: ClientsFlexibleID,
        enabled: Bool,
        systemInfo: SystemInfoResponse?
    ) async {
        isSavingParentalControl = true
        defer { isSavingParentalControl = false }

        do {
            try await rpcClient.callVoid(
                module: "parental-control",
                method: "set_group",
                params: ParentalControlToggleGroupParams(id: id, enabled: enabled)
            )
            toastManager.showSuccess(enabled ? L10n.Clients.groupRulesEnabled : L10n.Clients.groupRulesDisabled)
            await loadParentalControl(systemInfo: systemInfo)
        } catch {
            toastManager.showError(L10n.Clients.failedToToggleGroupStatus(error.localizedDescription))
        }
    }

    func removeParentalControlGroup(
        id: ClientsFlexibleID,
        systemInfo: SystemInfoResponse?
    ) async {
        isSavingParentalControl = true
        defer { isSavingParentalControl = false }

        do {
            try await rpcClient.callVoid(
                module: "parental-control",
                method: "remove_group",
                params: ParentalControlRemoveGroupParams(id: id)
            )
            toastManager.showSuccess(L10n.Clients.parentalControlGroupDeleted)
            await loadParentalControl(systemInfo: systemInfo)
        } catch {
            toastManager.showError(L10n.Common.failedToDeleteGroup(error.localizedDescription))
        }
    }

    // MARK: - Private Helpers

    private func validateParentalGroupDraft(
        _ draft: ParentalGroupDraft
    ) -> (name: String, macs: [String], blacklist: [String])? {
        if let nameError = ClientsValidation.validateParentalGroupName(draft.name) {
            toastManager.showError(nameError)
            return nil
        }

        let normalizedMACs = draft.selectedMACs
            .compactMap { ClientsValidation.normalizeMAC($0) }
            .sorted()
        guard (ClientsValidation.minParentalGroupMACs...ClientsValidation.maxParentalGroupMACs).contains(normalizedMACs.count) else {
            toastManager.showError(
                L10n.Clients.eachGroupMustSelectDevices(ClientsValidation.minParentalGroupMACs, ClientsValidation.maxParentalGroupMACs, normalizedMACs.count)
            )
            return nil
        }

        let blacklistValidation = ClientsValidation.validateParentalBlacklist(draft.blacklistText)
        if let err = blacklistValidation.error {
            toastManager.showError(err)
            return nil
        }

        if let scheduleError = ClientsValidation.validateParentalSchedules(
            schedulesEnabled: draft.schedulesEnabled,
            schedules: draft.resolvedSchedules()
        ) {
            toastManager.showError(scheduleError)
            return nil
        }

        return (
            name: draft.name.trimmingCharacters(in: .whitespacesAndNewlines),
            macs: normalizedMACs,
            blacklist: blacklistValidation.entries
        )
    }

    private func sortedClients(_ list: [ClientInfo], pinRemoteSelf: Bool) -> [ClientInfo] {
        let ascending = sortOrder == .ascending
        var sorted = list.sorted { lhs, rhs in
            let comparison: ComparisonResult
            switch sortField {
            case .onlineTime:
                if lhs.onlineTime == rhs.onlineTime {
                    comparison = .orderedSame
                } else {
                    comparison = lhs.onlineTime < rhs.onlineTime ? .orderedAscending : .orderedDescending
                }
            case .name:
                comparison = lhs.displayName.localizedStandardCompare(rhs.displayName)
            case .ip:
                comparison = lhs.briefIP.localizedStandardCompare(rhs.briefIP)
            case .tx:
                if lhs.effectiveTxBytesPerSec == rhs.effectiveTxBytesPerSec {
                    comparison = .orderedSame
                } else {
                    comparison = lhs.effectiveTxBytesPerSec < rhs.effectiveTxBytesPerSec ? .orderedAscending : .orderedDescending
                }
            case .rx:
                if lhs.effectiveRxBytesPerSec == rhs.effectiveRxBytesPerSec {
                    comparison = .orderedSame
                } else {
                    comparison = lhs.effectiveRxBytesPerSec < rhs.effectiveRxBytesPerSec ? .orderedAscending : .orderedDescending
                }
            case .lanGuest:
                let lhsGuest = lhs.linkDescriptor.isGuestOrIoT ? 1 : 0
                let rhsGuest = rhs.linkDescriptor.isGuestOrIoT ? 1 : 0
                if lhsGuest == rhsGuest {
                    comparison = lhs.displayName.localizedStandardCompare(rhs.displayName)
                } else {
                    comparison = lhsGuest < rhsGuest ? .orderedAscending : .orderedDescending
                }
            }

            if comparison == .orderedSame {
                return lhs.normalizedMAC < rhs.normalizedMAC
            }
            return ascending ? (comparison == .orderedAscending) : (comparison == .orderedDescending)
        }

        if pinRemoteSelf && sortField == .onlineTime,
           let selfIndex = sorted.firstIndex(where: \.remote),
           selfIndex != 0 {
            let selfClient = sorted.remove(at: selfIndex)
            sorted.insert(selfClient, at: 0)
        }
        return sorted
    }
}
