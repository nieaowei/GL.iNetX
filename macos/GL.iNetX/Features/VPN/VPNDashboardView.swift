import SwiftUI

struct VPNDashboardView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: VPNViewModel

    @State private var showAddSheet = false
    @State private var editingTunnel: VPNDashboardTunnel?
    @State private var optionsTunnel: VPNDashboardTunnel?
    @State private var showPrioritySheet = false
    @State private var showLogSheet = false
    @State private var logModule = "wgclient"
    @State private var deletingTunnel: VPNDashboardTunnel?
    @State private var stoppingTunnel: VPNDashboardTunnel?
    @State private var showConfirmKillSwitch = false

    private var reloadTrigger: VPNReloadTrigger {
        VPNReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingDashboard && !viewModel.hasLoadedDashboard,
            errorMessage: viewModel.hasLoadedDashboard ? nil : viewModel.dashboardErrorMessage,
            loadingMessage: L10n.VPN.Dashboard.loadingVpnPoliciesConnections,
            retryAction: {
                await viewModel.loadDashboardData()
            }
        ) {
            PageScrollContainer(maxWidth: .wide, spacing: 18) {
                overviewCard
                tunnelsCard
                defaultFallbackCard
            }
        }
        .navigationTitle(L10n.Common.policiesConnections)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    showAddSheet = true
                } label: {
                    Label(L10n.VPN.Dashboard.addPolicyTunnel, systemImage: "plus")
                }
                .disabled(!viewModel.canAddTunnel)

                ToolbarRefreshControls(isRefreshing: viewModel.isRefreshingDashboard) {
                    await viewModel.loadDashboardData(isBackgroundRefresh: true)
                }
            }
        }
        .task(id: reloadTrigger) {
            guard appViewModel.connectionState.isConnected else {
                viewModel.stopDashboardPolling()
                return
            }
            await viewModel.loadDashboardData(isBackgroundRefresh: viewModel.hasLoadedDashboard)
            guard !Task.isCancelled else { return }
            viewModel.startDashboardPolling()
        }
        .onDisappear {
            viewModel.stopDashboardPolling()
        }
        .sheet(isPresented: $showAddSheet) {
            TunnelPolicyEditorSheet(
                viewModel: viewModel,
                tunnel: nil
            )
        }
        .sheet(item: $editingTunnel) { tunnel in
            TunnelPolicyEditorSheet(
                viewModel: viewModel,
                tunnel: tunnel
            )
        }
        .sheet(item: $optionsTunnel) { tunnel in
            TunnelOptionsSheet(
                viewModel: viewModel,
                tunnel: tunnel
            )
        }
        .sheet(isPresented: $showPrioritySheet) {
            TunnelPrioritySheet(viewModel: viewModel)
        }
        .sheet(isPresented: $showLogSheet) {
            VPNLogViewerSheet(
                title: L10n.VPN.Dashboard.vpnClientLogs,
                logModule: $logModule,
                availableModules: [("wgclient", L10n.Common.wireguardClient), ("ovpnclient", L10n.Common.openvpnClient)],
                logText: viewModel.systemLogText,
                isLoading: viewModel.isLoadingLog,
                toastManager: viewModel.toastManager,
                onRefresh: { module in
                    await viewModel.fetchSystemLog(module: module, lines: 20)
                }
            )
        }
        .confirmationDialog(
            L10n.VPN.Dashboard.deletePolicyTunnel,
            isPresented: Binding(
                get: { deletingTunnel != nil },
                set: { if !$0 { deletingTunnel = nil } }
            ),
            titleVisibility: .visible,
            presenting: deletingTunnel
        ) { tunnel in
            Button(L10n.Common.deleteFormatted(tunnel.name), role: .destructive) {
                deletingTunnel = nil
                Task { await viewModel.removeTunnel(tunnel) }
            }
            Button(L10n.Common.cancel, role: .cancel) { deletingTunnel = nil }
        } message: { tunnel in
            Text(L10n.VPN.Dashboard.afterDeletingPolicyTunnelMatching(tunnel.name))
        }
        .confirmationDialog(
            L10n.VPN.Dashboard.stopVpnTunnel,
            isPresented: Binding(
                get: { stoppingTunnel != nil },
                set: { if !$0 { stoppingTunnel = nil } }
            ),
            titleVisibility: .visible,
            presenting: stoppingTunnel
        ) { tunnel in
            Button(L10n.VPN.Dashboard.stop(tunnel.name), role: .destructive) {
                stoppingTunnel = nil
                Task { await viewModel.stopTunnel(tunnelID: tunnel.tunnelID) }
            }
            Button(L10n.Common.cancel, role: .cancel) { stoppingTunnel = nil }
        } message: { tunnel in
            Text(L10n.VPN.Dashboard.stoppingPolicyTunnelWillImmediately(tunnel.name))
        }
        .confirmationDialog(
            L10n.VPN.Dashboard.enableKillSwitch,
            isPresented: $showConfirmKillSwitch,
            titleVisibility: .visible
        ) {
            Button(L10n.VPN.Dashboard.blockNonVpnTraffic, role: .destructive) {
                Task { await viewModel.setDefaultTunnelFallback(enabled: false) }
            }
            Button(L10n.Common.cancel, role: .cancel) {}
        } message: {
            Text(L10n.VPN.Dashboard.whenEnabledAllTrafficNot)
        }
    }

    private var overviewCard: some View {
        SectionCardView(
            title: L10n.VPN.Dashboard.globalVpnStatus,
            systemImage: "shield.lefthalf.filled",
            subtitle: L10n.VPN.Dashboard.multiTunnelPolicyRoutingOverview(viewModel.tunnelResponse.maxTunnels)
        ) {
            VStack(alignment: .leading, spacing: 10) {
                FlowLayout(spacing: 10, lineSpacing: 8) {
                    StatusBadgeView(
                        text: viewModel.tunnelResponse.globalEnabled ? L10n.VPN.Dashboard.globalVpnActive : L10n.VPN.Dashboard.noActivePolicyTunnels,
                        tone: viewModel.tunnelResponse.globalEnabled ? .positive : .neutral,
                        systemImage: viewModel.tunnelResponse.globalEnabled ? "checkmark.shield.fill" : "shield"
                    )
                    StatusBadgeView(
                        text: L10n.VPN.Dashboard.tunnels(viewModel.tunnelResponse.tunnels.count, viewModel.tunnelResponse.maxTunnels),
                        tone: .accent
                    )
                }

                Divider()

                KeyValueRow(
                    label: L10n.VPN.Dashboard.availableWireguardGroups,
                    value: L10n.VPN.Dashboard.groups(viewModel.allConfigs.wireguard.count),
                    monospaced: true
                )
                KeyValueRow(
                    label: L10n.VPN.Dashboard.availableOpenvpnGroups,
                    value: L10n.VPN.Dashboard.groups(viewModel.allConfigs.openvpn.count),
                    monospaced: true
                )
                KeyValueRow(
                    label: L10n.VPN.Dashboard.availableSourceInterfaces,
                    value: L10n.VPN.Dashboard.text(viewModel.connectionMethods.connectionMethods.count),
                    monospaced: true
                )
            }
        }
    }

    private var tunnelsCard: some View {
        SectionCardView(
            title: L10n.VPN.Dashboard.policyTunnelList,
            systemImage: "point.3.connected.trianglepath.dotted",
            subtitle: L10n.VPN.Dashboard.trafficMatchesTunnelsTopBottom,
            headerAccessory: {
                HStack(spacing: 8) {
                    Button {
                        showPrioritySheet = true
                    } label: {
                        Label(L10n.Common.priority, systemImage: "arrow.up.arrow.down")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(viewModel.tunnelResponse.tunnels.count < 2)

                    Button {
                        showLogSheet = true
                        Task { await viewModel.fetchSystemLog(module: logModule, lines: 20) }
                    } label: {
                        Label(L10n.VPN.viewLogs, systemImage: "doc.text.magnifyingglass")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help(L10n.VPN.Dashboard.viewVpnClientLogs)
                }
            }
        ) {
            if viewModel.tunnelResponse.tunnels.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text(L10n.VPN.Dashboard.noVpnPolicyTunnelsConfigured)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    HStack(spacing: 10) {
                        Button(L10n.VPN.Dashboard.createPolicyTunnel) {
                            showAddSheet = true
                        }
                        .buttonStyle(.borderedProminent)

                        Button(L10n.VPN.Dashboard.configureWireguard) {
                            appViewModel.requestNavigation(to: .wireGuardClient)
                        }
                        .buttonStyle(.bordered)

                        Button(L10n.VPN.Dashboard.configureOpenvpn) {
                            appViewModel.requestNavigation(to: .openVPNClient)
                        }
                        .buttonStyle(.bordered)
                    }
                }
            } else {
                VStack(spacing: 12) {
                    ForEach(Array(viewModel.tunnelResponse.tunnels.enumerated()), id: \.element.id) { index, tunnel in
                        tunnelRow(tunnel, priorityIndex: index + 1)
                        if index < viewModel.tunnelResponse.tunnels.count - 1 {
                            Divider()
                        }
                    }
                }
            }
        }
    }

    private func tunnelRow(_ tunnel: VPNDashboardTunnel, priorityIndex: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 10) {
                Text(L10n.verbatim("#\(priorityIndex)"))
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Color.secondary.opacity(0.14), in: Capsule())

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        Text(tunnel.name)
                            .font(.headline)
                        StatusBadgeView(
                            text: tunnel.via.policyType.title,
                            tone: tunnel.via.policyType == .novpn ? .neutral : .accent
                        )
                        if tunnel.killswitch {
                            StatusBadgeView(text: "Kill Switch", tone: .warning)
                        }
                    }
                    Text(L10n.VPN.Dashboard.rule(describeFrom(tunnel.from), describeTo(tunnel.to)))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Toggle(L10n.Common.enable, isOn: Binding(
                    get: { tunnel.enabled },
                    set: { newValue in
                        Task { await viewModel.toggleTunnel(tunnel, enabled: newValue) }
                    }
                ))
                .labelsHidden()
                .disabled(viewModel.isSavingTunnel || !tunnel.hasSelectedConfig)
            }

            if !tunnel.hasSelectedConfig {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Text(L10n.VPN.Dashboard.tunnelNotBoundWireguardOpenvpn)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button(L10n.VPN.Dashboard.goToClients) {
                        appViewModel.requestNavigation(
                            to: tunnel.via.policyType == .openvpn ? .openVPNClient : .wireGuardClient
                        )
                    }
                    .font(.caption)
                    .buttonStyle(.bordered)
                }
                .padding(8)
                .background(Color.orange.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
            }

            HStack(spacing: 8) {
                Button(L10n.VPN.Dashboard.editRule) {
                    editingTunnel = tunnel
                }
                .buttonStyle(.bordered)

                Button(L10n.VPN.Dashboard.advancedOptions) {
                    optionsTunnel = tunnel
                }
                .buttonStyle(.bordered)

                if tunnel.enabled {
                    Button(L10n.VPN.Dashboard.disconnect) {
                        stoppingTunnel = tunnel
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isSavingTunnel)
                }

                Spacer()

                Button(L10n.Common.delete, role: .destructive) {
                    deletingTunnel = tunnel
                }
                .buttonStyle(.bordered)
                .disabled(viewModel.isSavingTunnel)
            }
            .controlSize(.small)
        }
    }

    private var defaultFallbackCard: some View {
        let defaultTunnel = viewModel.tunnelResponse.defaultTunnels.first
        let allowFallback = defaultTunnel?.enabled ?? true
        return SectionCardView(
            title: L10n.VPN.Dashboard.otherUnmatchedTrafficDefaultFallback,
            systemImage: "arrow.triangle.branch",
            subtitle: defaultTunnel?.name ?? "last sort default policy"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(allowFallback ? L10n.VPN.Dashboard.allowNonVpnTrafficDirect : L10n.VPN.Dashboard.blockAllNonVpnTraffic)
                            .font(.subheadline.weight(.medium))
                        Text(allowFallback
                             ? L10n.VPN.Dashboard.devicesTargetsNotMatchingPolicy
                             : L10n.VPN.Dashboard.allTrafficNotMatchingPolicy)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    StatusBadgeView(
                        text: defaultTunnel?.via.type ?? "novpn",
                        tone: allowFallback ? .positive : .warning
                    )
                }

                FlowLayout(spacing: 10, lineSpacing: 8) {
                    Button(L10n.VPN.Dashboard.allowNonVpnTraffic) {
                        Task { await viewModel.setDefaultTunnelFallback(enabled: true) }
                    }
                    .buttonStyle(.bordered)
                    .disabled(allowFallback || viewModel.isSavingTunnel)

                    Button(L10n.VPN.Dashboard.blockNonVpnTraffic) {
                        showConfirmKillSwitch = true
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.orange)
                    .disabled(!allowFallback || viewModel.isSavingTunnel)

                    if viewModel.isSavingTunnel {
                        ProgressView().controlSize(.small)
                    }
                }
            }
        }
    }

    private func describeFrom(_ from: VPNDashboardPolicyFrom) -> String {
        switch from.policyType {
        case .default:
            return L10n.VPN.allClients
        case .interface:
            let list = from.interfaceList ?? []
            return list.isEmpty ? L10n.VPN.Dashboard.interfaceNoneSelected : L10n.Common.interface(list.joined(separator: ", "))
        case .mac:
            let count = from.macList?.count ?? 0
            return L10n.VPN.Dashboard.specifiedDevices(count)
        case .excludeMAC:
            let count = from.macList?.count ?? 0
            return L10n.VPN.Dashboard.excludedDevices(count)
        }
    }

    private func describeTo(_ to: VPNDashboardPolicyTo) -> String {
        switch to.policyType {
        case .default:
            return L10n.VPN.Dashboard.allTargets
        case .domain:
            if to.manual == false {
                return L10n.VPN.Dashboard.specifiedSubscriptionDomains
            }
            return L10n.VPN.Dashboard.specifiedDomainsIps(to.domainListLen ?? 0)
        case .excludeDomain:
            if to.manual == false {
                return L10n.VPN.Dashboard.excludeSubscriptionDomains
            }
            return L10n.VPN.Dashboard.excludedDomainsIps(to.domainListLen ?? 0)
        }
    }
}

// MARK: - Policy Tunnel Editor Sheet

private struct TunnelPolicyEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var viewModel: VPNViewModel
    let tunnel: VPNDashboardTunnel?

    @State private var name: String
    @State private var viaType: VPNPolicyViaType
    @State private var selectedGroupID: Int?
    @State private var selectedConfigIDs: Set<Int>
    @State private var fromType: VPNPolicyFromType
    @State private var selectedInterfaces: Set<String>
    @State private var selectedMACs: Set<String>
    @State private var manualMACInput: String = ""
    @State private var clientSearchQuery: String = ""
    @State private var toType: VPNPolicyToType
    @State private var domainManual: Bool
    @State private var domainList: String
    @State private var domainURL: String

    init(viewModel: VPNViewModel, tunnel: VPNDashboardTunnel?) {
        self._viewModel = Bindable(viewModel)
        self.tunnel = tunnel

        if let tunnel {
            let initialVia = tunnel.via.policyType
            let groups: [VPNDashboardConfigGroupSummary]
            switch initialVia {
            case .wireguard: groups = viewModel.allConfigs.wireguard
            case .openvpn: groups = viewModel.allConfigs.openvpn
            case .novpn: groups = []
            }
            _name = State(initialValue: tunnel.name)
            _viaType = State(initialValue: initialVia)
            _selectedGroupID = State(initialValue: tunnel.via.configs.first?.groupID ?? groups.first?.groupID)
            _selectedConfigIDs = State(initialValue: Set(tunnel.via.configs.first?.idList ?? []))
            _fromType = State(initialValue: tunnel.from.policyType)
            _selectedInterfaces = State(initialValue: Set(tunnel.from.interfaceList ?? []))
            _selectedMACs = State(initialValue: Set(tunnel.from.macList ?? []))
            _toType = State(initialValue: tunnel.to.policyType)
            _domainManual = State(initialValue: tunnel.to.manual ?? true)
            _domainList = State(initialValue: tunnel.to.domainList ?? "")
            _domainURL = State(initialValue: tunnel.to.url ?? "")
        } else {
            let firstGroup = viewModel.allConfigs.wireguard.first
            _name = State(initialValue: "")
            _viaType = State(initialValue: .wireguard)
            _selectedGroupID = State(initialValue: firstGroup?.groupID)
            _selectedConfigIDs = State(initialValue: Set(firstGroup?.entries.prefix(1).map(\.entryID) ?? []))
            _fromType = State(initialValue: .default)
            _selectedInterfaces = State(initialValue: [])
            _selectedMACs = State(initialValue: [])
            _toType = State(initialValue: .default)
            _domainManual = State(initialValue: true)
            _domainList = State(initialValue: "")
            _domainURL = State(initialValue: "")
        }
    }

    private var availableGroups: [VPNDashboardConfigGroupSummary] {
        switch viaType {
        case .wireguard: return viewModel.allConfigs.wireguard
        case .openvpn: return viewModel.allConfigs.openvpn
        case .novpn: return []
        }
    }

    private var activeGroup: VPNDashboardConfigGroupSummary? {
        if let selectedGroupID, let match = availableGroups.first(where: { $0.groupID == selectedGroupID }) {
            return match
        }
        return availableGroups.first
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(L10n.Common.basicInfo) {
                    TextField(L10n.VPN.Dashboard.tunnelNameAutoGeneratedIf, text: $name)
                }

                Section(L10n.VPN.Dashboard.n1EgressLinkVia) {
                    Picker(L10n.VPN.Dashboard.vpnType, selection: $viaType) {
                        ForEach(VPNPolicyViaType.allCases) { item in
                            Text(item.title).tag(item)
                        }
                    }
                    .onChange(of: viaType) { _, _ in
                        selectedGroupID = availableGroups.first?.groupID
                        selectedConfigIDs = Set(availableGroups.first?.entries.prefix(1).map(\.entryID) ?? [])
                    }

                    if viaType != .novpn {
                        if availableGroups.isEmpty {
                            Text(L10n.VPN.Dashboard.noProfilesAvailableAddProfile(viaType.title))
                                .font(.caption)
                                .foregroundStyle(.orange)
                        } else {
                            Picker(L10n.VPN.Dashboard.profileGroup, selection: Binding(
                                get: { activeGroup?.groupID ?? 0 },
                                set: { newGroupID in
                                    selectedGroupID = newGroupID
                                    let entries = availableGroups.first(where: { $0.groupID == newGroupID })?.entries ?? []
                                    selectedConfigIDs = Set(entries.prefix(1).map(\.entryID))
                                }
                            )) {
                                ForEach(availableGroups) { group in
                                    Text(group.groupName).tag(group.groupID)
                                }
                            }

                            if let entries = activeGroup?.entries, !entries.isEmpty {
                                ForEach(entries) { entry in
                                    Toggle(entry.name, isOn: Binding(
                                        get: { selectedConfigIDs.contains(entry.entryID) },
                                        set: { isOn in
                                            if isOn {
                                                selectedConfigIDs.insert(entry.entryID)
                                            } else {
                                                selectedConfigIDs.remove(entry.entryID)
                                            }
                                        }
                                    ))
                                }
                            } else {
                                Text(L10n.VPN.Dashboard.noServerProfilesSelectedGroup)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                Section(L10n.VPN.Dashboard.n2SourceDeviceFrom) {
                    Picker(L10n.VPN.Dashboard.matchMode, selection: $fromType) {
                        ForEach(VPNPolicyFromType.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }

                    if fromType == .interface {
                        let methods = viewModel.connectionMethods.connectionMethods
                        if methods.isEmpty {
                            Text(L10n.VPN.Dashboard.noInterfacesAvailable)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(methods, id: \.self) { method in
                                let label = viewModel.connectionMethods.connectionVLANInfos[method]?.name ?? method
                                Toggle(L10n.verbatim("\(label) (\(method))"), isOn: Binding(
                                    get: { selectedInterfaces.contains(method) },
                                    set: { isOn in
                                        if isOn { selectedInterfaces.insert(method) } else { selectedInterfaces.remove(method) }
                                    }
                                ))
                            }
                        }
                    } else if fromType == .mac || fromType == .excludeMAC {
                        Text(fromType == .excludeMAC
                             ? L10n.VPN.Dashboard.selectedDevicesWillBypassVpn
                             : L10n.VPN.Dashboard.onlyTrafficSelectedDevicesWill)
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        if !viewModel.availableClients.isEmpty {
                            TextField(L10n.Common.filterExistingDeviceNameMac, text: $clientSearchQuery)
                        }

                        let cq = clientSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
                        let matchingClients = cq.isEmpty
                            ? viewModel.availableClients
                            : viewModel.availableClients.filter {
                                $0.displayName.localizedCaseInsensitiveContains(cq)
                                    || $0.mac.localizedCaseInsensitiveContains(cq)
                            }

                        ForEach(matchingClients) { client in
                            let normalized = VPNValidation.normalizeMAC(client.mac) ?? client.mac.uppercased()
                            Toggle(L10n.verbatim("\(client.displayName) (\(normalized))"), isOn: Binding(
                                get: { selectedMACs.contains(normalized) },
                                set: { isOn in
                                    if isOn { selectedMACs.insert(normalized) } else { selectedMACs.remove(normalized) }
                                }
                            ))
                        }

                        HStack {
                            TextField(L10n.VPN.Dashboard.addMacManuallyAaBb, text: $manualMACInput)
                                .font(.system(.body, design: .monospaced))
                            Button(L10n.Common.add) {
                                if let normalized = VPNValidation.normalizeMAC(manualMACInput) {
                                    selectedMACs.insert(normalized)
                                    manualMACInput = ""
                                } else {
                                    viewModel.toastManager.showError(L10n.Common.invalidMacAddressFormat)
                                }
                            }
                            .buttonStyle(.bordered)
                            .disabled(VPNValidation.normalizeMAC(manualMACInput) == nil)
                        }

                        if !selectedMACs.isEmpty {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(L10n.VPN.Dashboard.selectedMacsClickToRemove(selectedMACs.count))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                FlowLayout(spacing: 6, lineSpacing: 6) {
                                    ForEach(selectedMACs.sorted(), id: \.self) { mac in
                                        HStack(spacing: 4) {
                                            Text(mac)
                                                .font(.caption.monospaced())
                                            Button {
                                                selectedMACs.remove(mac)
                                            } label: {
                                                Image(systemName: "xmark.circle.fill")
                                                    .font(.caption2)
                                                    .foregroundStyle(.secondary)
                                            }
                                            .buttonStyle(.plain)
                                            .help(L10n.VPN.Dashboard.remove(mac))
                                            .accessibilityLabel(L10n.VPN.Dashboard.remove(mac))
                                        }
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(Color.secondary.opacity(0.12), in: Capsule())
                                    }
                                }
                            }
                        }
                    }
                }

                Section(L10n.VPN.Dashboard.n3DestinationDomainIpTo) {
                    Picker(L10n.VPN.Dashboard.destinationFilter, selection: $toType) {
                        ForEach(VPNPolicyToType.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }

                    if toType != .default {
                        Picker(L10n.VPN.Dashboard.source, selection: $domainManual) {
                            Text(L10n.VPN.Dashboard.manualEntry).tag(true)
                            Text(L10n.VPN.Dashboard.onlineRuleUrl).tag(false)
                        }
                        .pickerStyle(.segmented)

                        if domainManual {
                            TextEditor(text: $domainList)
                                .font(.system(.body, design: .monospaced))
                                .frame(minHeight: 90)
                            Text(L10n.VPN.Dashboard.enterDomainsIpsCidrsSeparated)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            HStack {
                                TextField(L10n.VPN.Dashboard.ruleUrlHttps, text: $domainURL)
                                    .font(.system(.body, design: .monospaced))
                                Button {
                                    Task { await viewModel.checkDomainOnline(url: domainURL) }
                                } label: {
                                    HStack(spacing: 6) {
                                        if viewModel.isCheckingDomain {
                                            ProgressView().controlSize(.small)
                                        }
                                        Text(viewModel.isCheckingDomain ? L10n.Common.checking : L10n.VPN.Dashboard.checkValidity)
                                    }
                                }
                                .disabled(viewModel.isCheckingDomain || domainURL.isEmpty)
                            }
                            if let check = viewModel.domainCheckResult {
                                Text(L10n.VPN.Dashboard.checkResultValidFailed(check.success, check.failed))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(tunnel == nil ? L10n.VPN.Dashboard.addPolicyTunnel : L10n.VPN.Dashboard.editPolicyTunnel)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.Common.cancel) { dismiss() }
                        .keyboardShortcut(.cancelAction)
                }
                ToolbarItem(placement: .confirmationAction) {
                    SaveActionButton(
                        title: tunnel == nil ? L10n.Common.create : L10n.Common.save,
                        isSaving: viewModel.isSavingTunnel
                    ) {
                        await submit()
                    }
                    .keyboardShortcut(.defaultAction)
                }
            }
        }
        .frame(minWidth: 560, minHeight: 540)
    }

    private func submit() async {
        let from = VPNDashboardPolicyFrom(
            type: fromType.rawValue,
            interfaceList: fromType == .interface ? Array(selectedInterfaces).sorted() : nil,
            macList: (fromType == .mac || fromType == .excludeMAC) ? Array(selectedMACs).sorted() : nil
        )
        let to = VPNDashboardPolicyTo(
            type: toType.rawValue,
            manual: toType == .default ? nil : domainManual,
            domainList: (toType != .default && domainManual) ? domainList : nil,
            url: (toType != .default && !domainManual) ? domainURL.trimmingCharacters(in: .whitespacesAndNewlines) : nil
        )
        let via: VPNDashboardPolicyVia
        if viaType == .novpn {
            via = VPNDashboardPolicyVia(type: "novpn", configs: [])
        } else {
            let groupID = activeGroup?.groupID ?? selectedGroupID ?? 0
            via = VPNDashboardPolicyVia(
                type: viaType.rawValue,
                configs: groupID > 0 && !selectedConfigIDs.isEmpty
                    ? [VPNDashboardPolicyViaConfigRef(groupID: groupID, idList: selectedConfigIDs.sorted())]
                    : []
            )
        }

        let success: Bool
        if let tunnel {
            success = await viewModel.updateTunnel(
                tunnelID: tunnel.tunnelID,
                name: name,
                currentName: tunnel.name,
                enabled: tunnel.enabled,
                from: from,
                to: to,
                via: via
            )
        } else {
            success = await viewModel.addTunnel(
                name: name,
                from: from,
                to: to,
                via: via,
                enabled: true
            )
        }
        if success {
            dismiss()
        }
    }
}

// MARK: - Options, Priority & Log Sheets

private struct TunnelOptionsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var viewModel: VPNViewModel
    let tunnel: VPNDashboardTunnel

    @State private var mtuText: String = ""
    @State private var localAccess: Bool = false
    @State private var masq: Bool = true
    @State private var servicePolicy: Bool = false
    @State private var killswitch: Bool = false

    private var mtuValidationError: String? {
        let trimmed = mtuText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        guard let val = Int(trimmed) else { return L10n.VPN.Dashboard.mtuMustBeAnInteger }
        if val != 0 && !(68...65535).contains(val) {
            return L10n.VPN.Dashboard.mtuMust0Auto68
        }
        return nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(L10n.VPN.Dashboard.advancedTunnelOptionsFormatted(tunnel.name)) {
                    TextField(L10n.VPN.Dashboard.mtuBlank0AutoRange, text: $mtuText)
                        .monospacedDigit()
                    if let mtuValidationError {
                        Text(mtuValidationError)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                    Toggle(L10n.VPN.Dashboard.killSwitchBlockNonVpn, isOn: $killswitch)
                    Toggle(L10n.VPN.ipMasquerading, isOn: $masq)
                    Toggle(L10n.VPN.Dashboard.allowAccessRouterLocalNetwork, isOn: $localAccess)
                    Toggle(L10n.VPN.Dashboard.servicePolicy, isOn: $servicePolicy)
                }
            }
            .formStyle(.grouped)
            .navigationTitle(L10n.VPN.Dashboard.advancedTunnelOptions)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.Common.cancel) { dismiss() }
                        .keyboardShortcut(.cancelAction)
                }
                ToolbarItem(placement: .confirmationAction) {
                    SaveActionButton(
                        isSaving: viewModel.isSavingTunnel,
                        isDisabled: mtuValidationError != nil
                    ) {
                        let mtuResult = VPNValidation.parseIntField(mtuText, defaultValue: 0, fieldName: "MTU")
                        if let err = mtuResult.error {
                            viewModel.toastManager.showError(err)
                            return
                        }
                        let ok = await viewModel.saveTunnelOptions(
                            tunnelID: tunnel.tunnelID,
                            mtu: mtuResult.value,
                            localAccess: localAccess,
                            masq: masq,
                            servicePolicy: servicePolicy,
                            killswitch: killswitch
                        )
                        if ok { dismiss() }
                    }
                    .keyboardShortcut(.defaultAction)
                }
            }
        }
        .frame(minWidth: 440, minHeight: 320)
        .onAppear {
            if let mtu = tunnel.options?.mtu, mtu > 0 {
                mtuText = String(mtu)
            }
            localAccess = tunnel.options?.localAccess ?? false
            masq = tunnel.options?.masq ?? true
            servicePolicy = tunnel.options?.servicePolicy ?? false
            killswitch = tunnel.killswitch
        }
    }
}

private struct TunnelPrioritySheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var viewModel: VPNViewModel
    @State private var ordered: [VPNDashboardTunnel] = []

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 0) {
                Text(L10n.VPN.Dashboard.dragRowsUseRightArrow)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                Divider()
                List {
                    ForEach(Array(ordered.enumerated()), id: \.element.id) { index, item in
                        HStack {
                            Image(systemName: "line.3.horizontal")
                                .foregroundStyle(.secondary)
                            Text(L10n.verbatim("#\(index + 1)"))
                                .font(.caption.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                            VStack(alignment: .leading) {
                                Text(item.name).font(.headline)
                                Text(item.via.policyType.title)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if let cfgID = item.cfgID {
                                Text(cfgID)
                                    .font(.caption.monospaced())
                                    .foregroundStyle(.secondary)
                            }
                            Button {
                                ordered.swapAt(index, index - 1)
                            } label: {
                                Image(systemName: "arrow.up")
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(index == 0)
                            .help(L10n.Common.moveUp)
                            .accessibilityLabel(L10n.VPN.Dashboard.moveTunnelPriorityUp)

                            Button {
                                ordered.swapAt(index, index + 1)
                            } label: {
                                Image(systemName: "arrow.down")
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(index == ordered.count - 1)
                            .help(L10n.Common.moveDown)
                            .accessibilityLabel(L10n.VPN.Dashboard.moveTunnelPriorityDown)
                        }
                    }
                    .onMove { fromOffsets, toOffset in
                        ordered.move(fromOffsets: fromOffsets, toOffset: toOffset)
                    }
                }
            }
            .navigationTitle(L10n.VPN.Dashboard.adjustPolicyPriority)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.Common.cancel) { dismiss() }
                        .keyboardShortcut(.cancelAction)
                }
                ToolbarItem(placement: .confirmationAction) {
                    SaveActionButton(isSaving: viewModel.isSavingTunnel) {
                        let ok = await viewModel.reorderTunnels(ordered)
                        if ok { dismiss() }
                    }
                    .keyboardShortcut(.defaultAction)
                }
            }
        }
        .frame(minWidth: 460, minHeight: 380)
        .onAppear {
            ordered = viewModel.tunnelResponse.tunnels
        }
    }
}

struct VPNLogViewerSheet: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    @Binding var logModule: String
    let availableModules: [(String, String)]
    let logText: String
    let isLoading: Bool
    var toastManager: ToastManager? = nil
    let onRefresh: @MainActor (String) async -> Void

    @State private var filterText = ""

    private var displayedLogText: String {
        let q = filterText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return logText }
        return logText
            .components(separatedBy: .newlines)
            .filter { $0.localizedCaseInsensitiveContains(q) }
            .joined(separator: "\n")
    }

    var body: some View {
        let filteredLog = displayedLogText

        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    if availableModules.count > 1 {
                        Picker(L10n.VPN.Dashboard.logModule, selection: $logModule) {
                            ForEach(availableModules, id: \.0) { mod in
                                Text(mod.1).tag(mod.0)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(maxWidth: 320)
                        .onChange(of: logModule) { _, newValue in
                            Task { await onRefresh(newValue) }
                        }
                    }

                    TextField(L10n.VPN.Dashboard.filterLogKeywords, text: $filterText)
                        .textFieldStyle(.roundedBorder)

                    CopyIconButton(
                        text: filteredLog,
                        help: L10n.Common.copyCurrentLogs,
                        toastManager: toastManager
                    )
                }

                if isLoading {
                    ProgressView(L10n.VPN.Dashboard.readingLogs)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if filteredLog.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    ContentUnavailableView(
                        filterText.isEmpty ? L10n.Common.noLogs : L10n.VPN.Dashboard.noMatchingLogLinesFound,
                        systemImage: "doc.text"
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    LogTextView(text: filteredLog, wrapLines: true, scrollToBottomOnChange: false)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(Color.primary.opacity(0.1), lineWidth: 1)
                        )
                }
            }
            .padding(16)
            .navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.Common.close) { dismiss() }
                        .keyboardShortcut(.cancelAction)
                }
                ToolbarItem(placement: .primaryAction) {
                    ToolbarRefreshControls(isRefreshing: isLoading) {
                        await onRefresh(logModule)
                    }
                }
            }
        }
        .frame(minWidth: 560, minHeight: 420)
    }
}
