import SwiftUI

enum VLANSectionMode: Equatable, Sendable {
    case subnets
    case staticBinds
}

struct VLANSettingsView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: NetworkF29ViewModel
    let mode: VLANSectionMode

    init(
        appViewModel: RouterAppViewModel,
        viewModel: NetworkF29ViewModel,
        mode: VLANSectionMode = .subnets
    ) {
        self._appViewModel = Bindable(appViewModel)
        self._viewModel = Bindable(viewModel)
        self.mode = mode
    }

    @State private var editorContext: NetworkVLANEditorContext?
    @State private var deletingSubnet: NetworkVLANSubnet?
    @State private var staticBindEditorContext: NetworkStaticBindEditorContext?
    @State private var deletingStaticBind: NetworkVLANStaticBindEntry?
    @State private var staticBindSearchQuery: String = ""
    @State private var isConfirmingClearAllStaticBinds = false

    private var reloadTrigger: NetworkReloadTrigger {
        NetworkReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var supportsVLAN: Bool {
        appViewModel.systemInfo?.supportsVLAN ?? true
    }

    private var isOperationLocked: Bool {
        !viewModel.isRouterMode || viewModel.isTapS2sActive
    }

    private var isInitialLoading: Bool {
        switch mode {
        case .subnets:
            return viewModel.isLoadingVLAN && !viewModel.hasLoadedVLAN
        case .staticBinds:
            return viewModel.isLoadingStaticBind && !viewModel.hasLoadedStaticBind
        }
    }

    private var initialErrorMessage: String? {
        switch mode {
        case .subnets:
            return viewModel.hasLoadedVLAN ? nil : viewModel.vlanErrorMessage
        case .staticBinds:
            return viewModel.hasLoadedStaticBind ? nil : viewModel.staticBindErrorMessage
        }
    }

    var body: some View {
        LoadingStateView(
            isLoading: isInitialLoading,
            errorMessage: initialErrorMessage,
            retryAction: {
                await reloadCurrentMode(isBackgroundRefresh: false)
            }
        ) {
            PageScrollContainer(maxWidth: .wide) {
                NetworkNonRouterModeBanner(
                    systemStatus: viewModel.systemStatus,
                    featureName: mode == .subnets ? L10n.Common.subnetsVlan : L10n.Common.staticIpReservations
                )

                if mode == .subnets {
                    overviewHeaderCard
                    subnetsSection
                } else {
                    staticReservationsSection
                }
            }
        }
        .navigationTitle(mode == .subnets ? L10n.Common.subnetsVlan : L10n.Common.staticIpReservations)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if mode == .subnets && supportsVLAN {
                    Button {
                        editorContext = .createCustom
                    } label: {
                        Label(L10n.Network.VLAN.addSubnet, systemImage: "plus")
                    }
                    .disabled(isOperationLocked || viewModel.isSavingVLAN)
                } else if mode == .staticBinds {
                    Button {
                        staticBindEditorContext = .add
                    } label: {
                        Label(L10n.Network.VLAN.addStaticReservation, systemImage: "plus")
                    }
                    .disabled(isOperationLocked || viewModel.isSavingStaticBind)
                }

                ToolbarRefreshControls(
                    isRefreshing: mode == .subnets ? viewModel.isRefreshingVLAN : viewModel.isRefreshingStaticBind,
                    isDisabled: mode == .subnets
                        ? (viewModel.isLoadingVLAN || viewModel.isRefreshingVLAN)
                        : (viewModel.isLoadingStaticBind || viewModel.isRefreshingStaticBind)
                ) {
                    await reloadCurrentMode(
                        isBackgroundRefresh: mode == .subnets ? viewModel.hasLoadedVLAN : viewModel.hasLoadedStaticBind
                    )
                }
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            await reloadCurrentMode(
                isBackgroundRefresh: mode == .subnets ? viewModel.hasLoadedVLAN : viewModel.hasLoadedStaticBind
            )
        }
        .sheet(item: $editorContext) { context in
            NetworkVLANEditorSheet(
                context: context,
                supportsVLAN: supportsVLAN,
                isLocked: isOperationLocked,
                viewModel: viewModel
            )
        }
        .sheet(item: $staticBindEditorContext) { context in
            NetworkStaticBindEditorSheet(
                context: context,
                systemInfo: appViewModel.systemInfo,
                viewModel: viewModel
            )
        }
        .alert(L10n.Network.VLAN.deleteCustomSubnet, isPresented: Binding(
            get: { deletingSubnet != nil },
            set: { if !$0 { deletingSubnet = nil } }
        )) {
            Button(L10n.Common.cancel, role: .cancel) { deletingSubnet = nil }
            Button(L10n.Common.delete, role: .destructive) {
                if let target = deletingSubnet {
                    deletingSubnet = nil
                    Task {
                        await viewModel.removeCustomSubnet(name: target.displayName)
                    }
                }
            }
        } message: {
            Text(L10n.Network.VLAN.deleteCustomSubnetMakeSure(deletingSubnet?.localizedTitle ?? ""))
        }
        .alert(L10n.Network.VLAN.deleteStaticIpReservation, isPresented: Binding(
            get: { deletingStaticBind != nil },
            set: { if !$0 { deletingStaticBind = nil } }
        )) {
            Button(L10n.Common.cancel, role: .cancel) { deletingStaticBind = nil }
            Button(L10n.Common.delete, role: .destructive) {
                if let entry = deletingStaticBind {
                    deletingStaticBind = nil
                    Task {
                        await viewModel.removeStaticBind(
                            mac: entry.normalizedMAC,
                            mode: 0,
                            systemInfo: appViewModel.systemInfo
                        )
                    }
                }
            }
        } message: {
            Text(L10n.Network.VLAN.removeStaticIpReservationFor(deletingStaticBind?.normalizedMAC ?? "", deletingStaticBind?.ip ?? ""))
        }
        .alert(L10n.Network.VLAN.clearAllStaticIpReservations, isPresented: $isConfirmingClearAllStaticBinds) {
            Button(L10n.Common.cancel, role: .cancel) {}
            Button(L10n.Network.clearAll, role: .destructive) {
                Task {
                    await viewModel.removeStaticBind(
                        mac: nil,
                        mode: 1,
                        systemInfo: appViewModel.systemInfo
                    )
                }
            }
        } message: {
            Text(L10n.Network.VLAN.clearAllStaticIpReservationsMainNetwork(viewModel.staticBindList.count))
        }
    }

    private func reloadCurrentMode(isBackgroundRefresh: Bool) async {
        switch mode {
        case .subnets:
            await viewModel.loadVLANData(
                systemInfo: appViewModel.systemInfo,
                isBackgroundRefresh: isBackgroundRefresh
            )
        case .staticBinds:
            await viewModel.loadStaticIPReservationData(
                systemInfo: appViewModel.systemInfo,
                isBackgroundRefresh: isBackgroundRefresh
            )
        }
    }

    // MARK: - Overview Header

    private var overviewHeaderCard: some View {
        SectionCardView(
            title: L10n.Network.VLAN.subnetVlanTopology,
            systemImage: "square.split.2x2",
            subtitle: supportsVLAN
                ? L10n.Network.VLAN.manageDhcpPoolsIsolationPolicies
                : L10n.Network.VLAN.manageLanIpDhcpService
        ) {
            FlowLayout(spacing: 20) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.Network.VLAN.configuredSubnets)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(L10n.verbatim("\(viewModel.subnets.count)"))
                        .font(.title3.weight(.semibold))
                        .monospacedDigit()
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.Network.VLAN.mainNetworkAddress)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(viewModel.mainSubnet?.ip ?? "--")
                        .font(.title3.weight(.semibold))
                        .monospacedDigit()
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.Common.staticIpReservations)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(L10n.verbatim("\(viewModel.staticBindList.count)"))
                        .font(.title3.weight(.semibold))
                        .monospacedDigit()
                }
                if !viewModel.wanInfoSummary.isEmpty {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.Network.VLAN.currentWanSubnet)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(viewModel.wanInfoSummary)
                            .font(.callout.weight(.medium))
                            .monospacedDigit()
                    }
                }
            }
        }
    }

    // MARK: - Subnets Cards

    private static let subnetGridColumns = [
        GridItem(.adaptive(minimum: 340, maximum: 560), spacing: 16, alignment: .topLeading)
    ]

    private var subnetsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.Network.VLAN.subnetList)
                .font(.headline)

            if viewModel.subnets.isEmpty {
                SectionCardView(title: L10n.Network.VLAN.noSubnetConfigs, systemImage: "tray") {
                    Text(L10n.Network.VLAN.failedRetrieveSubnetListClick)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            } else {
                LazyVGrid(
                    columns: Self.subnetGridColumns,
                    spacing: 16
                ) {
                    ForEach(viewModel.subnets) { subnet in
                        subnetCard(for: subnet)
                    }
                }
            }
        }
    }

    private func subnetCard(for subnet: NetworkVLANSubnet) -> some View {
        SectionCardView(
            title: subnet.localizedTitle,
            systemImage: subnet.isMain ? "house.fill" : (subnet.isFixedSubnet ? "wifi" : "square.stack.3d.up"),
            subtitle: subnet.network.map { L10n.Network.VLAN.interface($0) }
        ) {
            VStack(alignment: .leading, spacing: 10) {
                FlowLayout(spacing: 6) {
                    if supportsVLAN {
                        StatusBadgeView(text: "VLAN \(subnet.vlanID)", tone: .accent)
                    }
                    StatusBadgeView(
                        text: subnet.enabled ? L10n.Common.enabled : L10n.Common.disabled,
                        tone: subnet.enabled ? .positive : .neutral
                    )
                    if subnet.isolate {
                        StatusBadgeView(text: L10n.Network.VLAN.clientIsolation, tone: .warning)
                    }
                    if !subnet.isMain && subnet.wanAccessMode != .unrestricted {
                        StatusBadgeView(
                            text: subnet.wanAccessMode.title,
                            tone: subnet.wanAccessMode == .blockInternet ? .critical : .warning
                        )
                    }
                }

                Divider()

                KeyValueRow(
                    label: subnet.isMain ? L10n.Network.VLAN.routerIp : L10n.Network.VLAN.gatewayIp,
                    value: subnet.ip,
                    monospaced: true
                )
                KeyValueRow(label: L10n.Common.subnetMask, value: subnet.netmask, monospaced: true)
                KeyValueRow(
                    label: L10n.Network.VLAN.dhcpAddressPool,
                    value: subnet.dhcpEnable ? subnet.dhcpRangeDisplay : L10n.Common.off,
                    monospaced: true
                )
                if subnet.dhcpEnable {
                    KeyValueRow(label: L10n.Network.VLAN.leaseTime, value: subnet.leasetime, monospaced: true)
                }

                if !subnet.bindPorts.isEmpty {
                    let portNames = subnet.bindPorts.map { portName in
                        viewModel.bindablePorts.first(where: { $0.name == portName })?.silk ?? portName
                    }.joined(separator: ", ")
                    KeyValueRow(label: L10n.Network.VLAN.bindPhysicalPort, value: portNames)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.Network.VLAN.associatedInterface)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if subnet.ifaces.isEmpty {
                        Text(L10n.Network.VLAN.noAssociatedInterfaces)
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    } else {
                        FlowLayout(spacing: 8) {
                            ForEach(subnet.ifaces) { iface in
                                StatusBadgeView(
                                    text: iface.name,
                                    tone: iface.isUp ? .positive : .neutral,
                                    systemImage: iface.connType == "wifi" ? "wifi" : "cable.connector"
                                )
                            }
                        }
                    }
                }

                Divider()

                HStack {
                    if !subnet.isFixedSubnet {
                        Button(role: .destructive) {
                            deletingSubnet = subnet
                        } label: {
                            Label(L10n.Common.delete, systemImage: "trash")
                        }
                        .buttonStyle(.bordered)
                        .disabled(isOperationLocked || viewModel.isSavingVLAN)
                    }
                    Spacer()
                    Button {
                        editorContext = .edit(subnet)
                    } label: {
                        Label(L10n.Common.edit, systemImage: "slider.horizontal.3")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(viewModel.isSavingVLAN)
                }
            }
        }
    }

    // MARK: - Static IP Reservations (Main Subnet)

    private var staticReservationsSection: some View {
        let trimmedQuery = staticBindSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filteredBinds: [NetworkVLANStaticBindEntry] = if trimmedQuery.isEmpty {
            viewModel.staticBindList
        } else {
            viewModel.staticBindList.filter { entry in
                entry.ip.lowercased().contains(trimmedQuery)
                    || entry.normalizedMAC.lowercased().contains(trimmedQuery)
                    || (entry.hostname?.lowercased().contains(trimmedQuery) ?? false)
                    || (entry.name?.lowercased().contains(trimmedQuery) ?? false)
            }
        }

        return SectionCardView(
            title: L10n.Network.VLAN.staticIpAddressReservationMain,
            systemImage: "pin.fill",
            subtitle: L10n.Network.VLAN.assignStaticLocalIpv4Address(viewModel.effectiveMainRouterIP ?? "192.168.8.1")
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    if !viewModel.staticBindList.isEmpty {
                        HStack(spacing: 6) {
                            Image(systemName: "magnifyingglass")
                                .foregroundStyle(.secondary)
                            TextField(L10n.Network.VLAN.searchIpMacHostnameNote, text: $staticBindSearchQuery)
                                .textFieldStyle(.plain)
                            if !staticBindSearchQuery.isEmpty {
                                Button {
                                    staticBindSearchQuery = ""
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(L10n.Common.clearSearch)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                    }

                    Spacer()
                    if !viewModel.staticBindList.isEmpty {
                        Button(role: .destructive) {
                            isConfirmingClearAllStaticBinds = true
                        } label: {
                            Label(L10n.Common.clearAll, systemImage: "trash")
                        }
                        .buttonStyle(.bordered)
                        .disabled(isOperationLocked || viewModel.isSavingStaticBind)
                    }
                    Button {
                        staticBindEditorContext = .add
                    } label: {
                        Label(L10n.Network.VLAN.addStaticReservation, systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isOperationLocked || viewModel.isSavingStaticBind)
                }

                if viewModel.staticBindList.isEmpty {
                    EmptyInlineStateView(
                        title: L10n.Network.VLAN.noStaticIpReservationRules,
                        systemImage: "pin",
                        description: L10n.Network.VLAN.clickAddStaticLeaseReserve
                    )
                } else if filteredBinds.isEmpty {
                    EmptyInlineStateView(
                        title: L10n.Network.VLAN.noMatchingStaticReservationEntries,
                        systemImage: "magnifyingglass",
                        description: L10n.Network.tryAdjustingYourSearchKeywords
                    )
                } else {
                    let lastBindID = filteredBinds.last?.id
                    LazyVStack(alignment: .leading, spacing: 6) {
                        ForEach(filteredBinds) { entry in
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 2) {
                                    FlowLayout(spacing: 8) {
                                        Text(entry.ip)
                                            .font(.callout.weight(.semibold))
                                            .monospacedDigit()
                                        if let hostname = entry.hostname, !hostname.isEmpty {
                                            StatusBadgeView(text: hostname, tone: .neutral)
                                        }
                                        if let name = entry.name, !name.isEmpty {
                                            StatusBadgeView(text: name, tone: .accent)
                                        }
                                    }
                                    Text(entry.normalizedMAC)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .monospaced()
                                }
                                Spacer()
                                Button(L10n.Common.edit) {
                                    staticBindEditorContext = .edit(entry)
                                }
                                .buttonStyle(.bordered)
                                .disabled(isOperationLocked || viewModel.isSavingStaticBind)

                                Button(role: .destructive) {
                                    deletingStaticBind = entry
                                } label: {
                                    Image(systemName: "trash")
                                }
                                .buttonStyle(.bordered)
                                .accessibilityLabel(L10n.Network.VLAN.deleteStaticBinding)
                                .disabled(isOperationLocked || viewModel.isSavingStaticBind)
                            }
                            .padding(.vertical, 6)
                            if entry.id != lastBindID {
                                Divider()
                            }
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Subnet Editor Context & Sheet

private enum NetworkVLANEditorContext: Identifiable {
    case createCustom
    case edit(NetworkVLANSubnet)

    var id: String {
        switch self {
        case .createCustom: return "create-custom"
        case .edit(let subnet): return "edit-\(subnet.id)"
        }
    }
}

private struct NetworkVLANEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    let context: NetworkVLANEditorContext
    let supportsVLAN: Bool
    let isLocked: Bool
    @Bindable var viewModel: NetworkF29ViewModel

    @State private var displayName: String = ""
    @State private var enabled: Bool = true
    @State private var ip: String = ""
    @State private var netmask: String = "255.255.255.0"
    @State private var vlanIDText: String = "20"
    @State private var isolate: Bool = false
    @State private var wanAccessMode: NetworkWANAccessMode = .unrestricted
    @State private var bindPorts: Set<String> = []

    @State private var dhcpEnable: Bool = true
    @State private var dhcpStartIP: String = ""
    @State private var dhcpEndIP: String = ""
    @State private var showAdvancedDHCP: Bool = false
    @State private var leaseMinutesText: String = "720"
    @State private var gateway: String = ""
    @State private var dns1: String = ""
    @State private var dns2: String = ""
    private struct EditableLPREntry: Identifiable, Equatable {
        let id = UUID()
        var address: String
    }

    @State private var lprEntries: [EditableLPREntry] = []
    @State private var validationError: String?

    private var editingSubnet: NetworkVLANSubnet? {
        if case .edit(let subnet) = context { return subnet }
        return nil
    }

    private var isCustom: Bool {
        guard let editingSubnet else { return true }
        return !editingSubnet.isFixedSubnet
    }

    private var isMain: Bool {
        editingSubnet?.isMain ?? false
    }

    private var sheetTitle: String {
        guard let editingSubnet else { return L10n.Network.VLAN.addCustomSubnet }
        return L10n.Network.VLAN.edit(editingSubnet.localizedTitle)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(sheetTitle)
                    .font(.title3.weight(.semibold))
                Spacer()
            }
            .padding()

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let validationError {
                        NetworkWarningBanner(
                            tone: .critical,
                            title: L10n.Network.VLAN.parameterValidationFailed,
                            message: validationError
                        )
                    }

                    basicSettingsCard
                    dhcpSettingsCard
                }
                .padding()
            }

            Divider()

            HStack {
                Spacer()
                Button(L10n.Common.cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                SaveActionButton(
                    title: L10n.Common.apply,
                    savingTitle: L10n.Common.submitting,
                    isSaving: viewModel.isSavingVLAN,
                    isDisabled: isLocked
                ) {
                    await submit()
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(minWidth: 580, minHeight: 620)
        .onAppear {
            loadInitialDraft()
        }
        .task {
            if editingSubnet == nil && ip.isEmpty {
                if let recommended = await viewModel.fetchRecommendedIP() {
                    ip = recommended
                    syncDHCPPoolIfNeeded(forceIfEmptyOrInvalid: true)
                }
            }
        }
    }

    private var basicSettingsCard: some View {
        SectionCardView(title: L10n.Network.VLAN.basicNetworkSettings, systemImage: "network") {
            VStack(alignment: .leading, spacing: 12) {
                if isCustom {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L10n.Network.VLAN.subnetName)
                            .font(.callout.weight(.medium))
                        TextField(L10n.Network.VLAN.eGOfficeVlan201, text: $displayName)
                            .textFieldStyle(.roundedBorder)
                    }
                }

                if editingSubnet?.isGuestOrIoT == true {
                    Toggle(L10n.Network.VLAN.enableThisSubnet, isOn: $enabled)
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(isMain ? L10n.Network.VLAN.routerIp : L10n.Network.VLAN.gatewayIp)
                            .font(.callout.weight(.medium))
                        Spacer()
                        if isCustom {
                            Button {
                                Task {
                                    if let rec = await viewModel.fetchRecommendedIP() {
                                        ip = rec
                                        syncDHCPPoolIfNeeded(forceIfEmptyOrInvalid: true)
                                    }
                                }
                            } label: {
                                if viewModel.isFetchingRecommendedIP {
                                    ProgressView().controlSize(.small)
                                } else {
                                    Text(L10n.Network.VLAN.getRecommendedIp)
                                        .font(.caption)
                                }
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                    TextField(L10n.verbatim("192.168.8.1"), text: $ip)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.body, design: .monospaced))
                        .onChange(of: ip) { _, _ in
                            syncDHCPPoolIfNeeded(forceIfEmptyOrInvalid: true)
                        }
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(L10n.Common.subnetMask)
                            .font(.callout.weight(.medium))
                        Spacer()
                        Menu(L10n.Network.VLAN.commonPresets) {
                            ForEach(NetworkVLANHelpers.netmaskPresets, id: \.mask) { preset in
                                Button(preset.label) {
                                    netmask = preset.mask
                                    syncDHCPPoolIfNeeded(forceIfEmptyOrInvalid: true)
                                }
                            }
                        }
                        .menuStyle(.borderlessButton)
                        .fixedSize()
                    }
                    TextField(L10n.verbatim("255.255.255.0"), text: $netmask)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.body, design: .monospaced))
                        .onChange(of: netmask) { _, _ in
                            syncDHCPPoolIfNeeded(forceIfEmptyOrInvalid: true)
                        }
                }

                if supportsVLAN {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L10n.verbatim("VLAN ID"))
                            .font(.callout.weight(.medium))
                        if isMain {
                            Text(L10n.Network.VLAN.n1MainNetworkFixedVlan)
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        } else {
                            TextField(L10n.verbatim("9 ~ 4000"), text: $vlanIDText)
                                .textFieldStyle(.roundedBorder)
                                .monospacedDigit()
                        }
                    }
                }

                Toggle(L10n.Network.VLAN.enableClientIsolationApVlan, isOn: $isolate)

                if !isMain {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(L10n.Network.VLAN.wanAccessRestrictionPolicy)
                            .font(.callout.weight(.medium))
                        Picker(L10n.Network.VLAN.wanAccessPolicy, selection: $wanAccessMode) {
                            ForEach(NetworkWANAccessMode.allCases) { mode in
                                Text(mode.title).tag(mode)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.segmented)

                        if wanAccessMode == .blockWANSubnet && !viewModel.wanInfoSummary.isEmpty {
                            Text(L10n.Network.VLAN.noteDevicesSubnetWillNot(viewModel.wanInfoSummary))
                                .font(.caption)
                                .foregroundStyle(.orange)
                        }
                    }
                }

                if !viewModel.bindablePorts.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(L10n.Network.VLAN.bindPhysicalPort)
                            .font(.callout.weight(.medium))
                        ForEach(viewModel.bindablePorts) { port in
                            Toggle(
                                L10n.verbatim("\(port.silk) (\(port.name))"),
                                isOn: Binding(
                                    get: { bindPorts.contains(port.name) },
                                    set: { isSelected in
                                        if isSelected {
                                            bindPorts.insert(port.name)
                                        } else {
                                            bindPorts.remove(port.name)
                                        }
                                    }
                                )
                            )
                        }
                    }
                }
            }
        }
    }

    private var dhcpSettingsCard: some View {
        SectionCardView(
            title: L10n.Network.VLAN.dhcpServer,
            systemImage: "server.rack",
            showsContent: dhcpEnable,
            headerAccessory: {
                Toggle(L10n.Network.VLAN.enableDhcpServer, isOn: $dhcpEnable)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .onChange(of: dhcpEnable) { _, enabledNow in
                        if enabledNow {
                            syncDHCPPoolIfNeeded(forceIfEmptyOrInvalid: true)
                        }
                    }
            }
        ) {
            VStack(alignment: .leading, spacing: 12) {
                if dhcpEnable {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(L10n.Network.VLAN.startIpAddress)
                                .font(.callout.weight(.medium))
                            TextField(L10n.verbatim("192.168.8.100"), text: $dhcpStartIP)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(.body, design: .monospaced))
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text(L10n.Network.VLAN.endIpAddress)
                                .font(.callout.weight(.medium))
                            TextField(L10n.verbatim("192.168.8.249"), text: $dhcpEndIP)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(.body, design: .monospaced))
                        }
                    }

                    DisclosureGroup(L10n.Network.VLAN.advancedDhcpOptions, isExpanded: $showAdvancedDHCP) {
                        VStack(alignment: .leading, spacing: 10) {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(L10n.Network.VLAN.leaseTimeMin)
                                        .font(.callout.weight(.medium))
                                    Spacer()
                                    Menu(L10n.Network.VLAN.presetDuration) {
                                        ForEach(NetworkVLANHelpers.leasePresetsMinutes, id: \.self) { mins in
                                            Button(NetworkVLANHelpers.leaseLabel(forMinutes: mins)) {
                                                leaseMinutesText = String(mins)
                                            }
                                        }
                                    }
                                    .menuStyle(.borderlessButton)
                                    .fixedSize()
                                }
                                TextField(L10n.Network.VLAN.n720Range271582788, text: $leaseMinutesText)
                                    .textFieldStyle(.roundedBorder)
                                    .monospacedDigit()
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                Text(L10n.Network.VLAN.defaultGatewayOption3Optional)
                                    .font(.callout.weight(.medium))
                                TextField(L10n.Network.VLAN.leaveBlankUseRouterAddress, text: $gateway)
                                    .textFieldStyle(.roundedBorder)
                                    .font(.system(.body, design: .monospaced))
                            }

                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(L10n.Network.VLAN.dns1Optional)
                                        .font(.callout.weight(.medium))
                                    TextField(L10n.Common.eG22355, text: $dns1)
                                        .textFieldStyle(.roundedBorder)
                                        .font(.system(.body, design: .monospaced))
                                }
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(L10n.Network.dns2Optional)
                                        .font(.callout.weight(.medium))
                                    TextField(L10n.Network.VLAN.eG1192929, text: $dns2)
                                        .textFieldStyle(.roundedBorder)
                                        .font(.system(.body, design: .monospaced))
                                }
                            }

                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(L10n.Network.VLAN.lprPrintServersUp5)
                                        .font(.callout.weight(.medium))
                                    Spacer()
                                    if lprEntries.count < 5 {
                                        Button {
                                            lprEntries.append(EditableLPREntry(address: ""))
                                        } label: {
                                            Label(L10n.Common.add, systemImage: "plus")
                                                .font(.caption)
                                        }
                                        .buttonStyle(.bordered)
                                    }
                                }
                                ForEach($lprEntries) { $entry in
                                    HStack {
                                        TextField(L10n.Network.VLAN.lprIpv4Address, text: $entry.address)
                                            .textFieldStyle(.roundedBorder)
                                        Button(role: .destructive) {
                                            lprEntries.removeAll { $0.id == entry.id }
                                        } label: {
                                            Image(systemName: "trash")
                                        }
                                        .buttonStyle(.bordered)
                                        .accessibilityLabel(L10n.Network.VLAN.deleteLprServer)
                                    }
                                }
                            }
                        }
                        .padding(.top, 8)
                    }
                }
            }
        }
    }

    private func loadInitialDraft() {
        validationError = nil
        if let subnet = editingSubnet {
            displayName = subnet.displayName
            enabled = subnet.enabled
            ip = subnet.ip
            netmask = subnet.netmask.isEmpty ? "255.255.255.0" : subnet.netmask
            vlanIDText = String(subnet.vlanID)
            isolate = subnet.isolate
            wanAccessMode = subnet.wanAccessMode
            bindPorts = Set(subnet.bindPorts)
            dhcpEnable = subnet.dhcpEnable
            dhcpStartIP = subnet.dhcpStartIP
            dhcpEndIP = subnet.dhcpEndIP
            leaseMinutesText = String(NetworkVLANHelpers.leaseMinutes(fromWire: subnet.leasetime))
            gateway = subnet.gateway
            dns1 = subnet.dns.count > 0 ? subnet.dns[0] : ""
            dns2 = subnet.dns.count > 1 ? subnet.dns[1] : ""
            lprEntries = subnet.lpr.map { EditableLPREntry(address: $0) }
            showAdvancedDHCP = !subnet.gateway.isEmpty || !subnet.dns.isEmpty || !subnet.lpr.isEmpty
        } else {
            let usedIDs = Set(viewModel.subnets.map(\.vlanID))
            let nextVLANID = (9...4000).first { !usedIDs.contains($0) } ?? 20
            displayName = ""
            enabled = true
            ip = ""
            netmask = "255.255.255.0"
            vlanIDText = String(nextVLANID)
            isolate = false
            wanAccessMode = .unrestricted
            bindPorts = []
            dhcpEnable = true
            dhcpStartIP = ""
            dhcpEndIP = ""
            leaseMinutesText = "720"
            gateway = ""
            dns1 = ""
            dns2 = ""
            lprEntries = []
            showAdvancedDHCP = false
        }
    }

    private func syncDHCPPoolIfNeeded(forceIfEmptyOrInvalid: Bool) {
        guard dhcpEnable else { return }
        let trimmedIP = ip.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedMask = netmask.trimmingCharacters(in: .whitespacesAndNewlines)
        guard NetworkVLANHelpers.validateNetmask(trimmedMask, forIP: trimmedIP) == nil,
              NetworkValidation.isPrivateGatewayIPv4(trimmedIP)
        else {
            return
        }

        let currentStart = dhcpStartIP.trimmingCharacters(in: .whitespacesAndNewlines)
        let currentEnd = dhcpEndIP.trimmingCharacters(in: .whitespacesAndNewlines)
        let currentValid = !currentStart.isEmpty
            && !currentEnd.isEmpty
            && NetworkValidation.isIPv4(currentStart, inSubnetIP: trimmedIP, netmask: trimmedMask)
            && NetworkValidation.isIPv4(currentEnd, inSubnetIP: trimmedIP, netmask: trimmedMask)

        if currentValid && !forceIfEmptyOrInvalid {
            return
        }
        if !currentValid, let pool = NetworkVLANHelpers.computeDHCPPool(ip: trimmedIP, netmask: trimmedMask) {
            dhcpStartIP = pool.startIP
            dhcpEndIP = pool.endIP
        }
    }

    private func submit() async {
        let parsedVLANID = isMain ? 1 : (Int(vlanIDText.trimmingCharacters(in: .whitespacesAndNewlines)) ?? -1)
        let parsedLeaseMinutes = Int(leaseMinutesText.trimmingCharacters(in: .whitespacesAndNewlines)) ?? -1

        if let error = NetworkVLANHelpers.validateSubnetDraft(
            isCustom: isCustom,
            isMain: isMain,
            supportsVLAN: supportsVLAN,
            displayName: displayName,
            ip: ip,
            netmask: netmask,
            vlanID: parsedVLANID,
            dhcpEnable: dhcpEnable,
            dhcpStartIP: dhcpStartIP,
            dhcpEndIP: dhcpEndIP,
            leaseMinutes: parsedLeaseMinutes,
            gateway: gateway,
            dns1: dns1,
            dns2: dns2,
            lprList: lprEntries.map(\.address),
            existingSubnets: viewModel.subnets,
            editingOriginalVLANID: editingSubnet?.vlanID
        ) {
            validationError = error
            return
        }

        validationError = nil
        let trimmedIP = ip.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedMask = netmask.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedGateway = gateway.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDNS = [dns1, dns2].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        let trimmedLPR = lprEntries.map { $0.address.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        let wireLease = NetworkVLANHelpers.wireLeaseTime(fromMinutes: parsedLeaseMinutes)
        let orderedBindPorts = viewModel.bindablePorts.map(\.name).filter { bindPorts.contains($0) }

        let success: Bool
        if let editingSubnet {
            if editingSubnet.isFixedSubnet {
                let params = NetworkSetFixedSubnetParams(
                    displayName: editingSubnet.displayName,
                    ip: trimmedIP,
                    gateway: trimmedGateway,
                    netmask: trimmedMask,
                    dhcpEnable: dhcpEnable,
                    leasetime: wireLease,
                    isolate: isolate,
                    dns: trimmedDNS,
                    lpr: trimmedLPR,
                    dhcpStartIP: dhcpStartIP.trimmingCharacters(in: .whitespacesAndNewlines),
                    dhcpEndIP: dhcpEndIP.trimmingCharacters(in: .whitespacesAndNewlines),
                    bindPorts: orderedBindPorts,
                    enabled: editingSubnet.isMain ? nil : enabled,
                    vlanID: editingSubnet.isMain ? nil : parsedVLANID,
                    transferEnable: editingSubnet.isMain ? nil : editingSubnet.transferEnable,
                    wanAccessMode: editingSubnet.isMain ? nil : wanAccessMode.rawValue
                )
                success = await viewModel.saveFixedSubnet(params, previousMainIP: editingSubnet.isMain ? editingSubnet.ip : nil)
            } else {
                let trimmedNewName = String(displayName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(32))
                let params = NetworkUpdateCustomSubnetParams(
                    name: editingSubnet.displayName,
                    displayName: trimmedNewName,
                    ip: trimmedIP,
                    gateway: trimmedGateway,
                    netmask: trimmedMask,
                    vlanID: parsedVLANID,
                    wanAccessMode: wanAccessMode.rawValue,
                    dhcpEnable: dhcpEnable,
                    leasetime: wireLease,
                    isolate: isolate,
                    dns: trimmedDNS,
                    lpr: trimmedLPR,
                    transferEnable: editingSubnet.transferEnable,
                    dhcpStartIP: dhcpStartIP.trimmingCharacters(in: .whitespacesAndNewlines),
                    dhcpEndIP: dhcpEndIP.trimmingCharacters(in: .whitespacesAndNewlines),
                    bindPorts: orderedBindPorts
                )
                success = await viewModel.updateCustomSubnet(params)
            }
        } else {
            let trimmedName = String(displayName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(32))
            let params = NetworkAddCustomSubnetParams(
                name: trimmedName,
                ip: trimmedIP,
                gateway: trimmedGateway,
                netmask: trimmedMask,
                vlanID: parsedVLANID,
                wanAccessMode: wanAccessMode.rawValue,
                dhcpEnable: dhcpEnable,
                leasetime: wireLease,
                isolate: isolate,
                dns: trimmedDNS,
                lpr: trimmedLPR,
                transferEnable: 0,
                dhcpStartIP: dhcpStartIP.trimmingCharacters(in: .whitespacesAndNewlines),
                dhcpEndIP: dhcpEndIP.trimmingCharacters(in: .whitespacesAndNewlines),
                bindPorts: orderedBindPorts
            )
            success = await viewModel.addCustomSubnet(params)
        }

        if success {
            dismiss()
        }
    }
}

// MARK: - Static Bind Editor Sheet

private enum NetworkStaticBindEditorContext: Identifiable {
    case add
    case edit(NetworkVLANStaticBindEntry)

    var id: String {
        switch self {
        case .add: return "add-static-bind"
        case .edit(let entry): return "edit-\(entry.id)"
        }
    }
}

private struct NetworkStaticBindEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    let context: NetworkStaticBindEditorContext
    let systemInfo: SystemInfoResponse?
    @Bindable var viewModel: NetworkF29ViewModel

    @State private var mac: String = ""
    @State private var ip: String = ""
    @State private var hostname: String = ""
    @State private var name: String = ""
    @State private var validationError: String?

    private var editingEntry: NetworkVLANStaticBindEntry? {
        if case .edit(let entry) = context { return entry }
        return nil
    }

    private var isEditing: Bool {
        editingEntry != nil
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(isEditing ? L10n.Network.VLAN.editStaticIpReservation : L10n.Network.VLAN.addStaticIpReservation)
                    .font(.title3.weight(.semibold))
                Spacer()
            }
            .padding()

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let validationError {
                        NetworkWarningBanner(
                            tone: .critical,
                            title: L10n.Network.VLAN.parameterValidationFailed,
                            message: validationError
                        )
                    }

                    if !isEditing && !viewModel.availableClients.isEmpty {
                        HStack {
                            Text(L10n.Network.VLAN.quickFillFromDiscoveredClients)
                                .font(.callout)
                                .foregroundStyle(.secondary)
                            Menu(L10n.Network.VLAN.selectClient) {
                                ForEach(viewModel.availableClients) { client in
                                    let detail = client.ip.isEmpty ? client.normalizedMAC : client.ip
                                    Button(L10n.verbatim("\(client.displayName) (\(detail))")) {
                                        mac = client.normalizedMAC
                                        if !client.ip.isEmpty {
                                            ip = client.ip
                                        }
                                        if let alias = client.alias, !alias.isEmpty {
                                            name = alias
                                        } else if !client.name.isEmpty {
                                            name = client.name
                                        }
                                    }
                                }
                            }
                            .menuStyle(.borderlessButton)
                        }
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(L10n.Common.macAddress)
                            .font(.callout.weight(.medium))
                        TextField(L10n.verbatim("AA:BB:CC:DD:EE:FF"), text: $mac)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(.body, design: .monospaced))
                            .disabled(isEditing)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(L10n.Network.VLAN.reservedIpAddress)
                            .font(.callout.weight(.medium))
                        TextField(L10n.Network.VLAN.eG1921688, text: $ip)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(.body, design: .monospaced))
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(L10n.Common.hostnameOptional)
                            .font(.callout.weight(.medium))
                        TextField(L10n.Network.VLAN.n263LettersDigitsHyphens, text: $hostname)
                            .textFieldStyle(.roundedBorder)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(L10n.Network.VLAN.remarkOptional)
                            .font(.callout.weight(.medium))
                        TextField(L10n.Network.VLAN.upTo32Characters, text: $name)
                            .textFieldStyle(.roundedBorder)
                    }
                }
                .padding()
            }

            Divider()

            HStack {
                Spacer()
                Button(L10n.Common.cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                SaveActionButton(
                    title: isEditing ? L10n.Common.save : L10n.Common.add,
                    savingTitle: L10n.Common.submitting,
                    isSaving: viewModel.isSavingStaticBind
                ) {
                    await submit()
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(minWidth: 460, minHeight: 420)
        .onAppear {
            if let entry = editingEntry {
                mac = entry.normalizedMAC
                ip = entry.ip
                hostname = entry.hostname ?? ""
                name = entry.name ?? ""
            }
        }
    }

    private func submit() async {
        let routerIP = viewModel.effectiveMainRouterIP ?? ""
        let netmask = viewModel.effectiveMainNetmask ?? ""

        if let error = NetworkVLANHelpers.validateStaticBindDraft(
            mac: mac,
            ip: ip,
            hostname: hostname,
            name: name,
            routerIP: routerIP,
            netmask: netmask,
            existingEntries: viewModel.staticBindList,
            isEditing: isEditing
        ) {
            validationError = error
            return
        }

        validationError = nil
        let success: Bool
        if isEditing {
            success = await viewModel.setStaticBind(
                mac: mac,
                ip: ip,
                hostname: hostname,
                name: name,
                systemInfo: systemInfo
            )
        } else {
            success = await viewModel.addStaticBind(
                mac: mac,
                ip: ip,
                hostname: hostname,
                name: name,
                systemInfo: systemInfo
            )
        }
        if success {
            dismiss()
        }
    }
}
