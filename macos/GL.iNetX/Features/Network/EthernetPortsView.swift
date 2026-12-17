import SwiftUI

struct EthernetPortsView: View {
    private static let portsGridColumns = [
        GridItem(.adaptive(minimum: 340, maximum: 560), spacing: 16, alignment: .topLeading)
    ]

    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: NetworkF210ViewModel

    @State private var editingPort: NetworkEthernetPortMerged?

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

    private var wanCount: Int {
        viewModel.ethernetPorts.filter(\.isWANMode).count
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingEthernet && !viewModel.hasLoadedEthernet,
            errorMessage: viewModel.hasLoadedEthernet ? nil : viewModel.ethernetErrorMessage,
            retryAction: {
                await viewModel.loadEthernetPortsData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
            }
        ) {
            PageScrollContainer(maxWidth: .standard) {
                NetworkNonRouterModeBanner(
                    systemStatus: viewModel.systemStatus,
                    featureName: L10n.Common.ethernetPorts
                )

                overviewCard
                portsGridSection
            }
        }
        .navigationTitle(L10n.Common.ethernetPorts)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                ToolbarRefreshControls(
                    isRefreshing: viewModel.isRefreshingEthernet,
                    isDisabled: viewModel.isLoadingEthernet || viewModel.isRefreshingEthernet
                ) {
                    await viewModel.loadEthernetPortsData(
                        systemInfo: appViewModel.systemInfo,
                        isBackgroundRefresh: viewModel.hasLoadedEthernet
                    )
                }
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            await viewModel.loadEthernetPortsData(
                systemInfo: appViewModel.systemInfo,
                isBackgroundRefresh: viewModel.hasLoadedEthernet
            )
        }
        .sheet(item: $editingPort) { port in
            NetworkEthernetPortEditorSheet(
                port: port,
                allPorts: viewModel.ethernetPorts,
                subnets: viewModel.ethernetSubnets,
                clients: viewModel.availableClients,
                supportsVLAN: supportsVLAN,
                isLocked: isOperationLocked,
                viewModel: viewModel
            )
        }
    }

    private var overviewCard: some View {
        SectionCardView(
            title: L10n.Network.Ethernet.physicalPortsOverview,
            systemImage: "cable.connector",
            subtitle: L10n.Network.Ethernet.manageWanLanRoleSwitching
        ) {
            FlowLayout(spacing: 20, lineSpacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.Network.Ethernet.physicalPorts)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(L10n.verbatim("\(viewModel.ethernetPorts.count)"))
                        .font(.title3.weight(.semibold))
                        .monospacedDigit()
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.Network.Ethernet.currentWanPort)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(L10n.verbatim("\(wanCount) / 2"))
                        .font(.title3.weight(.semibold))
                        .monospacedDigit()
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.Network.Ethernet.connectedPorts)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(L10n.verbatim("\(viewModel.ethernetPorts.filter(\.isLinkUp).count)"))
                        .font(.title3.weight(.semibold))
                        .monospacedDigit()
                }
            }
        }
    }

    private var portsGridSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.Network.Ethernet.portStatusConfiguration)
                .font(.headline)

            if viewModel.ethernetPorts.isEmpty {
                SectionCardView(title: L10n.Network.Ethernet.noPortInformation, systemImage: "cable.connector") {
                    Text(L10n.Network.Ethernet.noEthernetPortDataDetected)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            } else {
                LazyVGrid(
                    columns: Self.portsGridColumns,
                    spacing: 16
                ) {
                    ForEach(viewModel.ethernetPorts) { port in
                        portCard(for: port)
                    }
                }
            }
        }
    }

    private func portCard(for port: NetworkEthernetPortMerged) -> some View {
        SectionCardView(
            title: "\(port.displaySilk) (\(port.name))",
            systemImage: port.isWANMode ? "globe" : "network",
            subtitle: port.portGroup.map { L10n.Network.Ethernet.portGroup($0) }
        ) {
            VStack(alignment: .leading, spacing: 10) {
                FlowLayout(spacing: 6, lineSpacing: 6) {
                    StatusBadgeView(
                        text: port.isWANMode ? L10n.Network.Ethernet.wanMode : L10n.Network.Ethernet.lanMode,
                        tone: port.isWANMode ? .accent : .neutral
                    )
                    StatusBadgeView(
                        text: port.linkStatusText,
                        tone: port.isLinkUp ? .positive : .neutral
                    )
                    if port.canSwitchMode {
                        StatusBadgeView(text: L10n.Network.Ethernet.supportsWanLanSwitching, tone: .neutral)
                    }
                }

                Divider()

                KeyValueRow(label: L10n.Network.Ethernet.linkSpeed, value: port.negotiatedRateText)

                if port.sfpOnline != nil {
                    KeyValueRow(
                        label: L10n.Network.Ethernet.sfpModule,
                        value: (port.sfpOnline == true) ? L10n.Network.Ethernet.inserted : L10n.Network.Ethernet.notInserted
                    )
                }

                if port.isWANMode {
                    if let mac = port.macaddr {
                        KeyValueRow(label: L10n.Network.Ethernet.macMode, value: mac.resolvedMode.title)
                        KeyValueRow(label: L10n.Network.Ethernet.currentMac, value: mac.effectiveDisplayMAC, monospaced: true)
                        if mac.resolvedMode == .random {
                            KeyValueRow(label: L10n.Network.Ethernet.randomizationPolicy, value: randomMACUpdateSummary(mac))
                        }
                    }
                } else if supportsVLAN {
                    KeyValueRow(label: L10n.Network.Ethernet.vlanMode, value: port.resolvedLANVLANMode.title)
                    if let pvid = port.pvid {
                        KeyValueRow(label: L10n.Network.Ethernet.nativeVlanPvid, value: vlanLabel(for: pvid))
                    }
                    if port.resolvedLANVLANMode == .multipleVLANs {
                        let tagsText = (port.trunkTag ?? []).map { vlanLabel(for: $0) }.joined(separator: ", ")
                        KeyValueRow(label: L10n.Network.Ethernet.allowTrunkVlan, value: tagsText.isEmpty ? L10n.Network.Ethernet.notConfigured : tagsText)
                    }
                }

                HStack {
                    Spacer()
                    Button {
                        editingPort = port
                    } label: {
                        Label(L10n.Network.Ethernet.configurePort, systemImage: "slider.horizontal.3")
                    }
                    .buttonStyle(.bordered)
                    .disabled(isOperationLocked || viewModel.isSavingEthernet)
                }
            }
        }
    }

    private func randomMACUpdateSummary(_ mac: NetworkEthernetMacConfig) -> String {
        switch mac.resolvedUpdateMode {
        case .none:
            return L10n.Network.doNotAutoUpdate
        case .reboot:
            return L10n.Network.updateOnEveryReboot
        case .time:
            let hours = mac.period ?? 168
            let days = max(1, hours / 24)
            return L10n.Network.Ethernet.updatesEveryDays(days)
        }
    }

    private func vlanLabel(for pvid: Int) -> String {
        if pvid == 0 {
            return L10n.Network.Ethernet.n0DropUntaggedPackets
        }
        if let subnet = viewModel.ethernetSubnets.first(where: { $0.vlanID == pvid }) {
            return "\(pvid) (\(subnet.localizedTitle))"
        }
        return "VLAN \(pvid)"
    }
}

// MARK: - Port Editor Sheet

private struct NetworkEthernetPortEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    let port: NetworkEthernetPortMerged
    let allPorts: [NetworkEthernetPortMerged]
    let subnets: [NetworkVLANSubnet]
    let clients: [ClientInfo]
    let supportsVLAN: Bool
    let isLocked: Bool
    @Bindable var viewModel: NetworkF210ViewModel

    @State private var targetMode: NetworkEthernetPortMode
    @State private var macMode: NetworkEthernetMACMode
    @State private var cloneMAC: String
    @State private var randomMAC: String
    @State private var autoUpdateMAC: Bool
    @State private var updateMode: NetworkEthernetMACUpdateMode
    @State private var updateDaysText: String

    @State private var lanVLANMode: NetworkEthernetLANVLANMode
    @State private var pvid: Int
    @State private var selectedTrunkTags: Set<Int>

    @State private var validationError: String?

    init(
        port: NetworkEthernetPortMerged,
        allPorts: [NetworkEthernetPortMerged],
        subnets: [NetworkVLANSubnet],
        clients: [ClientInfo],
        supportsVLAN: Bool,
        isLocked: Bool,
        viewModel: NetworkF210ViewModel
    ) {
        self.port = port
        self.allPorts = allPorts
        self.subnets = subnets
        self.clients = clients
        self.supportsVLAN = supportsVLAN
        self.isLocked = isLocked
        self.viewModel = viewModel

        let initialMode: NetworkEthernetPortMode = port.isWANMode ? .wan : .lan
        let macCfg = port.macaddr
        let initialMACMode = macCfg?.resolvedMode ?? .default
        let initialClone = (initialMACMode == .clone ? (macCfg?.macaddr ?? "") : "").uppercased()
        let initialRandomCandidate = (initialMACMode == .random ? (macCfg?.macaddr ?? "") : "").uppercased()
        let initialRandom = NetworkValidation.isValidUnicastDeviceMAC(initialRandomCandidate)
            ? initialRandomCandidate
            : NetworkF210Validation.generateRandomUnicastMAC()
        let initialUpdateMode = macCfg?.resolvedUpdateMode ?? .none
        let initialAutoUpdate = initialMACMode == .random && initialUpdateMode != .none
        let initialDays = max(1, min(180, (macCfg?.period ?? 168) / 24))

        let initialVLANMode = port.resolvedLANVLANMode
        let initialPVID = port.pvid ?? 1
        let initialTrunks = Set(port.trunkTag ?? [])

        _targetMode = State(initialValue: initialMode)
        _macMode = State(initialValue: initialMACMode)
        _cloneMAC = State(initialValue: initialClone)
        _randomMAC = State(initialValue: initialRandom)
        _autoUpdateMAC = State(initialValue: initialAutoUpdate)
        _updateMode = State(initialValue: initialUpdateMode == .none ? .time : initialUpdateMode)
        _updateDaysText = State(initialValue: String(initialDays))
        _lanVLANMode = State(initialValue: initialVLANMode)
        _pvid = State(initialValue: initialPVID)
        _selectedTrunkTags = State(initialValue: initialTrunks)
    }

    private var otherWANCount: Int {
        allPorts.filter { $0.name != port.name && $0.isWANMode }.count
    }

    private var availableSubnetsForVLAN: [NetworkVLANSubnet] {
        if subnets.isEmpty {
            return [NetworkVLANSubnet(displayName: "main", ip: "192.168.8.1", vlanID: 1)]
        }
        return subnets
    }

    private var availableTrunkSubnets: [NetworkVLANSubnet] {
        availableSubnetsForVLAN.filter { $0.vlanID != pvid }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(L10n.Network.Ethernet.configurePortFormatted(port.displaySilk, port.name))
                    .font(.headline)
                Spacer()
            }
            .padding()

            Divider()

            Form {
                Section(L10n.Common.operatingMode) {
                    if port.canSwitchMode {
                        Picker(L10n.Network.Ethernet.portMode, selection: $targetMode) {
                            Text(L10n.Network.Ethernet.wanMode).tag(NetworkEthernetPortMode.wan)
                            Text(L10n.Network.Ethernet.lanMode).tag(NetworkEthernetPortMode.lan)
                        }
                        .pickerStyle(.segmented)
                        .disabled(isLocked)

                        if targetMode == .wan && otherWANCount >= 2 {
                            Text(L10n.Network.Ethernet.n2WanPortsAlreadyActive)
                                .font(.caption)
                                .foregroundStyle(.red)
                        }
                        if port.isWANMode && targetMode == .lan {
                            Text(L10n.Network.Ethernet.noteUnplugEthernetCableBefore)
                                .font(.caption)
                                .foregroundStyle(.orange)
                        }
                    } else {
                        LabeledContent(L10n.Network.Ethernet.portMode) {
                            Text(targetMode.title)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                if targetMode == .wan && !port.isUSBPort && port.macaddr != nil {
                    Section(L10n.Network.Ethernet.wanMacAddressSettings) {
                        Picker(L10n.Network.Ethernet.macMode, selection: $macMode) {
                            ForEach(NetworkEthernetMACMode.allCases) { mode in
                                Text(mode.title).tag(mode)
                            }
                        }
                        .disabled(isLocked)
                        .onChange(of: macMode) { oldValue, newValue in
                            if newValue == .random && oldValue != .random {
                                randomMAC = NetworkF210Validation.generateRandomUnicastMAC()
                            }
                        }

                        if macMode == .default {
                            LabeledContent(L10n.Network.Ethernet.factoryMac) {
                                Text((port.macaddr?.defmacaddr ?? port.macaddr?.effectiveDisplayMAC ?? "--").uppercased())
                                    .font(.system(.body, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }
                        } else if macMode == .clone {
                            TextField(L10n.Network.Ethernet.cloneMacAddressAaBb, text: $cloneMAC)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(.body, design: .monospaced))
                                .disabled(isLocked)

                            if !clients.isEmpty {
                                Menu(L10n.Network.Ethernet.quickFillFromOnlineClients) {
                                    ForEach(clients) { client in
                                        Button(L10n.verbatim("\(client.displayName) — \(client.normalizedMAC)")) {
                                            cloneMAC = client.normalizedMAC
                                        }
                                    }
                                }
                            }
                        } else if macMode == .random {
                            LabeledContent(L10n.Network.Ethernet.randomUnicastMac) {
                                HStack(spacing: 8) {
                                    Text(randomMAC)
                                        .font(.system(.body, design: .monospaced))
                                    Button(L10n.Network.Ethernet.regenerate) {
                                        randomMAC = NetworkF210Validation.generateRandomUnicastMAC()
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                    .disabled(isLocked)
                                }
                            }

                            Toggle(L10n.Network.Ethernet.autoRotateRandomMac, isOn: $autoUpdateMAC)
                                .disabled(isLocked)

                            if autoUpdateMAC {
                                Picker(L10n.Network.Ethernet.updatePolicy, selection: $updateMode) {
                                    Text(L10n.Network.scheduledPeriodicUpdate).tag(NetworkEthernetMACUpdateMode.time)
                                    Text(L10n.Network.updateOnEveryReboot).tag(NetworkEthernetMACUpdateMode.reboot)
                                }
                                .disabled(isLocked)

                                if updateMode == .time {
                                    HStack {
                                        TextField(L10n.Network.Ethernet.updateInterval1180Days, text: $updateDaysText)
                                            .monospacedDigit()
                                            .frame(width: 120)
                                        Text(L10n.Network.Ethernet.days)
                                            .foregroundStyle(.secondary)
                                        Spacer()
                                        Menu(L10n.Network.preset) {
                                            ForEach(NetworkF210Validation.randomMACPeriodPresetsDays, id: \.self) { days in
                                                Button(L10n.Network.Ethernet.daysFormatted(days)) {
                                                    updateDaysText = String(days)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                if targetMode == .lan && supportsVLAN {
                    Section(L10n.Network.Ethernet.lanPortVlanSettings) {
                        Picker(L10n.Network.Ethernet.vlanMode, selection: $lanVLANMode) {
                            ForEach(NetworkEthernetLANVLANMode.allCases) { mode in
                                Text(mode.title).tag(mode)
                            }
                        }
                        .disabled(isLocked)
                        .onChange(of: lanVLANMode) { _, newValue in
                            if newValue == .standard && pvid == 0 {
                                pvid = 1
                            }
                        }

                        Picker(L10n.Network.Ethernet.nativeNetworkPvid, selection: $pvid) {
                            if lanVLANMode == .multipleVLANs {
                                Text(L10n.Network.Ethernet.n0DropUntaggedPacketsV2).tag(0)
                            }
                            ForEach(availableSubnetsForVLAN) { subnet in
                                Text(L10n.verbatim("\(subnet.vlanID) — \(subnet.localizedTitle)")).tag(subnet.vlanID)
                            }
                        }
                        .disabled(isLocked)
                        .onChange(of: pvid) { _, newPVID in
                            selectedTrunkTags.remove(newPVID)
                            if newPVID > 1 {
                                selectedTrunkTags.remove(1)
                            }
                        }

                        if lanVLANMode == .multipleVLANs {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(L10n.Network.Ethernet.allowedTrunkVlanTags)
                                    .font(.callout.weight(.medium))
                                ForEach(availableTrunkSubnets) { subnet in
                                    let disabledByMain = (subnet.vlanID == 1 && pvid > 1)
                                    Toggle(isOn: Binding(
                                        get: { selectedTrunkTags.contains(subnet.vlanID) },
                                        set: { isSelected in
                                            if isSelected {
                                                selectedTrunkTags.insert(subnet.vlanID)
                                            } else {
                                                selectedTrunkTags.remove(subnet.vlanID)
                                            }
                                        }
                                    )) {
                                        Text(L10n.verbatim("VLAN \(subnet.vlanID) — \(subnet.localizedTitle)"))
                                    }
                                    .disabled(isLocked || disabledByMain)
                                }
                                if pvid > 1 {
                                    Text(L10n.Network.Ethernet.whenPvid1PrimaryNetwork)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }

                if let validationError {
                    Section {
                        Text(validationError)
                            .font(.callout)
                            .foregroundStyle(.red)
                    }
                }
            }
            .formStyle(.grouped)

            Divider()

            HStack {
                Spacer()
                Button(L10n.Common.cancel) {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                SaveActionButton(
                    title: L10n.Common.saveConfiguration,
                    savingTitle: L10n.Common.applying,
                    isSaving: viewModel.isSavingEthernet,
                    isDisabled: isLocked
                ) {
                    await submit()
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(minWidth: 540, minHeight: 500)
    }

    private func submit() async {
        validationError = nil
        let days = Int(updateDaysText.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
        let sortedTrunks = selectedTrunkTags.sorted()

        if let error = NetworkF210Validation.validateEthernetPortSave(
            port: port,
            allPorts: allPorts,
            targetMode: targetMode,
            macMode: macMode,
            cloneMAC: cloneMAC,
            autoUpdateMAC: autoUpdateMAC,
            updateDays: days,
            lanVLANMode: lanVLANMode,
            pvid: pvid,
            trunkTags: sortedTrunks,
            supportsVLAN: supportsVLAN
        ) {
            validationError = error
            return
        }

        let macPayload: NetworkEthernetSetPortMACPayload?
        if targetMode == .wan && !port.isUSBPort && port.macaddr != nil {
            let resolvedMAC: String
            switch macMode {
            case .default:
                resolvedMAC = (port.macaddr?.defmacaddr ?? port.macaddr?.effectiveDisplayMAC ?? "").uppercased()
            case .clone:
                resolvedMAC = (NetworkValidation.normalizeMAC(cloneMAC) ?? cloneMAC).uppercased()
            case .random:
                if NetworkValidation.isValidUnicastDeviceMAC(randomMAC) {
                    resolvedMAC = randomMAC.uppercased()
                } else {
                    resolvedMAC = NetworkF210Validation.generateRandomUnicastMAC()
                }
            }

            let resolvedUpdate: String? = macMode == .random ? (autoUpdateMAC ? updateMode.rawValue : "none") : nil
            let resolvedPeriod: Int? = (macMode == .random && autoUpdateMAC && updateMode == .time) ? (days * 24) : nil
            macPayload = NetworkEthernetSetPortMACPayload(
                mode: macMode.rawValue,
                macaddr: resolvedMAC,
                update: resolvedUpdate,
                period: resolvedPeriod
            )
        } else {
            macPayload = nil
        }

        let params = NetworkEthernetSetPortConfigParams(
            name: port.name,
            mode: targetMode.rawValue,
            macaddr: macPayload,
            vlanMode: targetMode == .lan ? lanVLANMode.rawValue : nil,
            pvid: targetMode == .lan ? pvid : nil,
            trunkTag: (targetMode == .lan && lanVLANMode == .multipleVLANs) ? sortedTrunks : nil
        )

        if await viewModel.saveEthernetPortConfig(params) {
            dismiss()
        }
    }
}
