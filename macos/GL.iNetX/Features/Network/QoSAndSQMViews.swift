import SwiftUI

struct QoSSettingsView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: NetworkF211ViewModel

    @State private var draftEnable: Bool = false
    @State private var draftUpload: String = ""
    @State private var draftDownload: String = ""
    @State private var draftActiveMode: NetworkQoSActiveMode = .device
    @State private var draftDeviceMACs: [String] = []
    @State private var draftManualMAC: String = ""
    private struct EditableQoSAdvancedRule: Identifiable, Equatable {
        let id: UUID
        var rule: NetworkQoSAdvancedRule

        init(id: UUID = UUID(), rule: NetworkQoSAdvancedRule) {
            self.id = id
            self.rule = rule
        }
    }

    @State private var draftAppPriority: NetworkQoSAppPriority = NetworkQoSAppPriority()
    @State private var draftAdvancedRules: [EditableQoSAdvancedRule] = []

    @State private var validationError: String?
    @State private var showConflictAlert: Bool = false
    @State private var showCustomPrioritySheet: Bool = false
    @State private var ruleEditorContext: QoSRuleEditorContext?

    private struct QoSRuleEditorContext: Identifiable {
        let id = UUID()
        let editingRuleID: UUID?
        let rule: NetworkQoSAdvancedRule
    }

    private var reloadTrigger: NetworkReloadTrigger {
        NetworkReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var isOperationLocked: Bool {
        !viewModel.isRouterMode || viewModel.isTapS2sActive || viewModel.isSQMActive || viewModel.isSavingQoS
    }

    private var hasUnsavedQoSChanges: Bool {
        guard viewModel.hasLoadedQoS else { return false }
        let cfg = viewModel.qosConfig
        return draftEnable != cfg.enable
            || draftUpload != cfg.upload
            || draftDownload != cfg.download
            || draftActiveMode != cfg.resolvedActiveMode
            || draftAdvancedRules.map(\.rule) != cfg.advancedRules
    }

    private var canActivateDPI: Bool {
        viewModel.isNetworkOnline && viewModel.isTimeSynced && !viewModel.isActivatingDPI
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingQoS && !viewModel.hasLoadedQoS,
            errorMessage: viewModel.hasLoadedQoS ? nil : viewModel.qosErrorMessage,
            retryAction: {
                await viewModel.loadQoSData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
            }
        ) {
            PageScrollContainer(maxWidth: .standard) {
                NetworkNonRouterModeBanner(
                    systemStatus: viewModel.systemStatus,
                    featureName: L10n.Network.QoS.qosTrafficControl
                )

                if viewModel.isSQMActive {
                    NetworkWarningBanner(
                        tone: .warning,
                        title: L10n.Network.QoS.sqmQueueManagementIsEnabled,
                        message: L10n.Network.QoS.dpiQosSqmMutuallyExclusive(SidebarDestination.sqm.breadcrumbPath),
                        actionTitle: L10n.Network.QoS.goToSqm,
                        action: {
                            appViewModel.requestNavigation(to: .sqm)
                        }
                    )
                }

                if !viewModel.isDPIActivated {
                    dpiActivationCard
                } else {
                    if viewModel.isNetNATActive || viewModel.isSpeedLimitActive {
                        NetworkWarningBanner(
                            tone: .warning,
                            title: L10n.Network.QoS.relatedMutuallyExclusiveSettings,
                            message: L10n.Network.QoS.enablingQosWillAffectReview(qosWarningFeaturesText)
                        )
                    }
                    qosConfigurationCard
                    if let stats = viewModel.dpiStats {
                        dpiStatsSummaryCard(stats)
                    }
                }
            }
        }
        .navigationTitle(L10n.verbatim("QoS"))
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if viewModel.isRefreshingQoS {
                    ProgressView()
                        .controlSize(.small)
                }
                Button {
                    Task {
                        await viewModel.loadQoSData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
                    }
                } label: {
                    Label(L10n.Common.refresh, systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.isLoadingQoS || viewModel.isRefreshingQoS)
            }
        }
        .alert(L10n.Network.QoS.enableQosQuestion, isPresented: $showConflictAlert) {
            Button(L10n.Common.continueApply, role: .destructive) {
                Task { await submitQoS() }
            }
            Button(L10n.Common.cancel, role: .cancel) {}
        } message: {
            Text(L10n.Network.QoS.currentlyEnabledEnablingQosMay(qosWarningFeaturesText))
        }
        .sheet(isPresented: $showCustomPrioritySheet) {
            QoSCustomPrioritySheet(appPriority: $draftAppPriority)
        }
        .sheet(item: $ruleEditorContext) { context in
            let currentEditingIndex = context.editingRuleID.flatMap { targetID in
                draftAdvancedRules.firstIndex(where: { $0.id == targetID })
            }
            QoSAdvancedRuleEditorSheet(
                editingIndex: currentEditingIndex,
                initialRule: context.rule,
                existingRules: draftAdvancedRules.map(\.rule),
                subnets: viewModel.availableSubnets,
                clients: viewModel.availableClients
            ) { savedRule in
                if let targetID = context.editingRuleID,
                   let idx = draftAdvancedRules.firstIndex(where: { $0.id == targetID }) {
                    draftAdvancedRules[idx].rule = savedRule
                } else {
                    draftAdvancedRules.append(EditableQoSAdvancedRule(rule: savedRule))
                }
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            await viewModel.loadQoSData(
                systemInfo: appViewModel.systemInfo,
                isBackgroundRefresh: viewModel.hasLoadedQoS
            )
            syncDraftFromConfig()
        }
        .onChange(of: viewModel.qosConfig) { oldValue, _ in
            if draftEnable == oldValue.enable
                && draftActiveMode == oldValue.resolvedActiveMode
                && draftAdvancedRules.map(\.rule) == oldValue.advancedRules {
                syncDraftFromConfig()
            }
        }
        .onChange(of: hasUnsavedQoSChanges) { _, dirty in
            appViewModel.setUnsavedChanges(dirty, forPage: "QoS")
        }
        .onDisappear {
            appViewModel.setUnsavedChanges(false, forPage: "QoS")
            viewModel.stopSpeedtestPolling()
        }
    }

    private var qosWarningFeaturesText: String {
        var items: [String] = []
        if viewModel.isNetNATActive { items.append(L10n.Network.natAcceleration) }
        if viewModel.isSpeedLimitActive { items.append(L10n.Network.QoS.clientSpeedLimit) }
        return items.joined(separator: L10n.Common.listSeparator)
    }

    private var dpiActivationCard: some View {
        SectionCardView(
            title: L10n.Network.QoS.requiresActivatingDpiInspectionEngine,
            systemImage: "sparkles.rectangle.stack",
            subtitle: L10n.Network.QoS.qosAppDetectionPrioritizationRequire
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    StatusBadgeView(
                        text: viewModel.isNetworkOnline ? L10n.Network.QoS.internetOnline : L10n.Network.QoS.internetOffline,
                        tone: viewModel.isNetworkOnline ? .positive : .critical
                    )
                    StatusBadgeView(
                        text: viewModel.isTimeSynced ? L10n.Common.systemTimeSynced : L10n.Common.systemTimeNotSynced,
                        tone: viewModel.isTimeSynced ? .positive : .warning
                    )
                }

                if !viewModel.isNetworkOnline || !viewModel.isTimeSynced {
                    Text(L10n.Network.QoS.activatingDpiServiceRequiresInternet)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                HStack {
                    Spacer()
                    SaveActionButton(
                        title: L10n.Network.QoS.activateDpiService,
                        savingTitle: L10n.Network.QoS.activatingUpTo60s,
                        isSaving: viewModel.isActivatingDPI,
                        isDisabled: !canActivateDPI
                    ) {
                        await viewModel.activateDPIForQoS()
                    }
                }
            }
        }
    }

    private var qosConfigurationCard: some View {
        SectionCardView(
            title: L10n.Network.QoS.qosSmartPriority,
            systemImage: "speedometer",
            subtitle: L10n.Network.QoS.setWanUploadDownloadBandwidth,
            showsContent: draftEnable,
            headerAccessory: {
                HStack(spacing: 8) {
                    if viewModel.isSavingQoS {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Toggle(
                        L10n.Network.QoS.enableQos,
                        isOn: Binding(
                            get: { draftEnable },
                            set: { newValue in
                                draftEnable = newValue
                                if !newValue && viewModel.qosConfig.enable {
                                    validationError = nil
                                    Task {
                                        let ok = await submitQoS()
                                        if !ok {
                                            syncDraftFromConfig()
                                        }
                                    }
                                }
                            }
                        )
                    )
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .disabled(isOperationLocked)
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(L10n.Network.QoS.linkBandwidthReferenceMbps)
                            .font(.callout.weight(.medium))
                        Spacer()
                        Button {
                            Task {
                                if let result = await viewModel.runSpeedtest() {
                                    if result.uploadMbps >= 1 { draftUpload = String(result.uploadMbps) }
                                    if result.downloadMbps >= 1 { draftDownload = String(result.downloadMbps) }
                                }
                            }
                        } label: {
                            if viewModel.isRunningSpeedtest {
                                HStack(spacing: 6) {
                                    ProgressView()
                                        .controlSize(.small)
                                    Text(L10n.Network.QoS.testing(viewModel.speedtestProgress))
                                        .monospacedDigit()
                                }
                            } else {
                                Label(L10n.Network.QoS.autoFillViaSpeedTest, systemImage: "gauge.with.dots.needle.67percent")
                            }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(isOperationLocked || viewModel.isRunningSpeedtest)
                    }

                    FlowLayout(spacing: 16) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(L10n.Network.QoS.uploadBandwidth110000Mbps)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            TextField(L10n.Network.QoS.eG100, text: $draftUpload)
                                .textFieldStyle(.roundedBorder)
                                .monospacedDigit()
                                .frame(minWidth: 160, maxWidth: 220)
                                .disabled(isOperationLocked)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text(L10n.Network.QoS.downloadBandwidth110000Mbps)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            TextField(L10n.Network.QoS.eG500, text: $draftDownload)
                                .textFieldStyle(.roundedBorder)
                                .monospacedDigit()
                                .frame(minWidth: 160, maxWidth: 220)
                                .disabled(isOperationLocked)
                        }
                    }
                }

                Divider()

                Picker(L10n.Network.QoS.qosSchedulingMode, selection: $draftActiveMode) {
                    ForEach(NetworkQoSActiveMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .disabled(isOperationLocked)

                switch draftActiveMode {
                case .device:
                    devicePrioritySection
                case .app:
                    appPrioritySection
                case .advanced:
                    advancedRulesSection
                }

                if let validationError {
                    Text(validationError)
                        .font(.callout)
                        .foregroundStyle(.red)
                }

                HStack {
                    StatusBadgeView(
                        text: viewModel.qosConfig.enable ? L10n.Common.qosRunning : L10n.Network.QoS.qosDisabled,
                        tone: viewModel.qosConfig.enable ? .positive : .neutral
                    )
                    Spacer()
                    SaveActionButton(
                        title: L10n.Common.apply,
                        savingTitle: L10n.Common.saving,
                        isSaving: viewModel.isSavingQoS,
                        isDisabled: isOperationLocked
                    ) {
                        await handleSaveTap()
                    }
                }
            }
        }
    }

    private var devicePrioritySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(L10n.Network.QoS.highPriorityDevices10(draftDeviceMACs.count))
                    .font(.callout.weight(.medium))
                Spacer()
                if !viewModel.availableClients.isEmpty {
                    Menu(L10n.Network.QoS.addFromClients) {
                        ForEach(viewModel.availableClients) { client in
                            let mac = client.normalizedMAC
                            Button(L10n.verbatim("\(client.displayName) (\(mac))")) {
                                addDeviceMAC(mac)
                            }
                            .disabled(draftDeviceMACs.contains(mac) || draftDeviceMACs.count >= 10)
                        }
                    }
                }
            }

            HStack(spacing: 8) {
                TextField(L10n.Network.QoS.enterMacManuallyAaBb, text: $draftManualMAC)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(.body, design: .monospaced))
                    .frame(minWidth: 220, maxWidth: 320)
                    .disabled(isOperationLocked || draftDeviceMACs.count >= 10)
                Button(L10n.Common.add) {
                    if let normalized = NetworkValidation.normalizeMAC(draftManualMAC) {
                        addDeviceMAC(normalized)
                        draftManualMAC = ""
                        validationError = nil
                    } else {
                        validationError = L10n.Network.QoS.invalidMacAddressFormatUse
                    }
                }
                .buttonStyle(.bordered)
                .disabled(isOperationLocked || draftDeviceMACs.count >= 10)
            }

            if draftDeviceMACs.isEmpty {
                EmptyInlineStateView(
                    title: L10n.Network.QoS.noHighPriorityDevicesAdded,
                    systemImage: "desktopcomputer",
                    description: L10n.Network.QoS.selectClientListAboveEnter
                )
            } else {
                ForEach(draftDeviceMACs, id: \.self) { mac in
                    let clientName = viewModel.availableClients.first { $0.normalizedMAC == mac }?.displayName
                    HStack {
                        Text(clientName.map { "\($0) · \(mac)" } ?? mac)
                            .font(.system(.callout, design: .monospaced))
                        Spacer()
                        Button(role: .destructive) {
                            draftDeviceMACs.removeAll { $0 == mac }
                        } label: {
                            Image(systemName: "minus.circle")
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(L10n.Network.QoS.removePriorityDevice)
                        .disabled(isOperationLocked)
                    }
                    .padding(.vertical, 4)
                    .padding(.horizontal, 10)
                    .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6))
                }
            }
        }
    }

    private var appPrioritySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.Network.QoS.appPriorityPresets)
                .font(.callout.weight(.medium))

            ForEach(NetworkQoSAppPresetMode.allCases) { preset in
                HStack {
                    Button {
                        draftAppPriority.mode = preset.rawValue
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: draftAppPriority.mode == preset.rawValue ? "largecircle.fill.circle" : "circle")
                                .foregroundStyle(draftAppPriority.mode == preset.rawValue ? Color.accentColor : .secondary)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(preset.title)
                                    .font(.body.weight(.medium))
                                    .foregroundStyle(.primary)
                                Text(preset.subtitle)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .disabled(isOperationLocked)

                    Spacer()

                    if preset == .custom {
                        Button(L10n.Network.QoS.customCategoryPriorities) {
                            draftAppPriority.mode = NetworkQoSAppPresetMode.custom.rawValue
                            showCustomPrioritySheet = true
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(isOperationLocked)
                    }
                }
                .padding(8)
                .background(Color.secondary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
            }
        }
    }

    private var advancedRulesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(L10n.Network.QoS.advancedQosRules10(draftAdvancedRules.count))
                    .font(.callout.weight(.medium))
                Spacer()
                Button {
                    ruleEditorContext = QoSRuleEditorContext(
                        editingRuleID: nil,
                        rule: NetworkQoSAdvancedRule(ruleName: "", proto: "tcp udp", srcIP: "0.0.0.0/0", destPort: "")
                    )
                } label: {
                    Label(L10n.Common.addRule, systemImage: "plus")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(isOperationLocked || draftAdvancedRules.count >= 10)
            }

            if draftAdvancedRules.isEmpty {
                EmptyInlineStateView(
                    title: L10n.Network.QoS.noAdvancedQosRules,
                    systemImage: "slider.horizontal.3",
                    description: L10n.Network.QoS.clickAddRuleCreateCustom
                )
            } else {
                ForEach(draftAdvancedRules) { entry in
                    let rule = entry.rule
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 8) {
                                Text(rule.ruleName)
                                    .font(.body.weight(.medium))
                                StatusBadgeView(text: rule.proto.uppercased(), tone: .accent)
                            }
                            Text(L10n.Network.QoS.sourceDestPort(rule.displaySourceIP, rule.displayDestPort))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .monospaced()
                        }
                        Spacer()
                        Button {
                            ruleEditorContext = QoSRuleEditorContext(editingRuleID: entry.id, rule: entry.rule)
                        } label: {
                            Image(systemName: "pencil")
                        }
                        .buttonStyle(.bordered)
                        .disabled(isOperationLocked)
                        .accessibilityLabel(L10n.Network.QoS.editRule(rule.ruleName))

                        Button(role: .destructive) {
                            draftAdvancedRules.removeAll { $0.id == entry.id }
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.bordered)
                        .disabled(isOperationLocked)
                        .accessibilityLabel(L10n.Network.QoS.deleteRule(rule.ruleName))
                    }
                    .padding(8)
                    .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
                }
            }
        }
    }

    private func dpiStatsSummaryCard(_ stats: DPIStatsResponse) -> some View {
        SectionCardView(
            title: L10n.Network.QoS.dpiEngineStatistics,
            systemImage: "chart.bar.xaxis"
        ) {
            KeyValueRow(label: L10n.Network.QoS.qosAcceleratedPacketsFlows, value: "\(stats.qos.value)", monospaced: true)
        }
    }

    private func addDeviceMAC(_ mac: String) {
        guard draftDeviceMACs.count < 10, !draftDeviceMACs.contains(mac) else { return }
        draftDeviceMACs.append(mac)
    }

    private func syncDraftFromConfig() {
        let cfg = viewModel.qosConfig
        draftEnable = cfg.enable
        draftUpload = cfg.upload
        draftDownload = cfg.download
        draftActiveMode = cfg.resolvedActiveMode
        draftDeviceMACs = cfg.macs.compactMap { NetworkValidation.normalizeMAC($0) ?? $0.uppercased() }
        draftAppPriority = cfg.appPriority
        draftAdvancedRules = cfg.advancedRules.map { EditableQoSAdvancedRule(rule: $0) }
        validationError = nil
    }

    private func handleSaveTap() async {
        validationError = nil
        if let err = NetworkF211Validation.validateQoSSave(
            enable: draftEnable,
            uploadRaw: draftUpload,
            downloadRaw: draftDownload,
            macs: draftDeviceMACs,
            advancedRules: draftAdvancedRules.map(\.rule)
        ) {
            validationError = err
            return
        }
        if draftEnable && (viewModel.isNetNATActive || viewModel.isSpeedLimitActive) {
            showConflictAlert = true
            return
        }
        await submitQoS()
    }

    @discardableResult
    private func submitQoS() async -> Bool {
        let params = NetworkSetQoSParams(
            enable: draftEnable,
            upload: NetworkBandwidthSettingValue(fromString: draftUpload),
            download: NetworkBandwidthSettingValue(fromString: draftDownload),
            activeMode: draftActiveMode.rawValue,
            macs: draftDeviceMACs,
            appPriority: draftAppPriority,
            advancedRules: draftAdvancedRules.map(\.rule)
        )
        return await viewModel.saveQoSConfig(params)
    }
}

private struct QoSCustomPrioritySheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var appPriority: NetworkQoSAppPriority
    @State private var draftPriority: NetworkQoSAppPriority

    init(appPriority: Binding<NetworkQoSAppPriority>) {
        _appPriority = appPriority
        _draftPriority = State(initialValue: appPriority.wrappedValue)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(L10n.Network.QoS.customAppCategoryPriorities)
                    .font(.headline)
                Spacer()
            }
            .padding()

            Divider()

            List {
                ForEach(NetworkQoSAppCategory.allCases) { category in
                    HStack {
                        Text(category.title)
                        Spacer()
                        Picker(L10n.verbatim(""), selection: Binding(
                            get: { draftPriority.bucket(for: category) },
                            set: { draftPriority.setBucket($0, for: category) }
                        )) {
                            ForEach(NetworkQoSPriorityBucket.allCases) { bucket in
                                Text(bucket.title).tag(bucket)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 140)
                    }
                }
            }

            Divider()

            HStack {
                Spacer()
                Button(L10n.Common.cancel) {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button(L10n.Common.done) {
                    appPriority = draftPriority
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(minWidth: 460, idealWidth: 480, minHeight: 420, idealHeight: 480)
    }
}

private struct QoSAdvancedRuleEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    let editingIndex: Int?
    let existingRules: [NetworkQoSAdvancedRule]
    let subnets: [NetworkVLANSubnet]
    let clients: [ClientInfo]
    let onSave: (NetworkQoSAdvancedRule) -> Void

    @State private var ruleName: String
    @State private var proto: String
    @State private var srcIP: String
    @State private var destPort: String
    @State private var validationError: String?

    init(
        editingIndex: Int?,
        initialRule: NetworkQoSAdvancedRule,
        existingRules: [NetworkQoSAdvancedRule],
        subnets: [NetworkVLANSubnet],
        clients: [ClientInfo],
        onSave: @escaping (NetworkQoSAdvancedRule) -> Void
    ) {
        self.editingIndex = editingIndex
        self.existingRules = existingRules
        self.subnets = subnets
        self.clients = clients
        self.onSave = onSave
        _ruleName = State(initialValue: initialRule.ruleName)
        _proto = State(initialValue: initialRule.proto.isEmpty ? "tcp udp" : initialRule.proto)
        _srcIP = State(initialValue: initialRule.srcIP.isEmpty ? "0.0.0.0/0" : initialRule.srcIP)
        _destPort = State(initialValue: initialRule.destPort)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(editingIndex == nil ? L10n.Network.QoS.addAdvancedQosRule : L10n.Network.QoS.editAdvancedQosRule)
                    .font(.headline)
                Spacer()
            }
            .padding()

            Divider()

            Form {
                TextField(L10n.Common.ruleName, text: $ruleName, prompt: Text(L10n.Network.QoS.n164Bytes))

                Picker(L10n.Common.protocolLabel, selection: $proto) {
                    Text(L10n.verbatim("TCP + UDP")).tag("tcp udp")
                    Text(L10n.verbatim("TCP")).tag("tcp")
                    Text(L10n.verbatim("UDP")).tag("udp")
                }

                LabeledContent(L10n.Network.QoS.sourceAddress) {
                    VStack(alignment: .trailing, spacing: 6) {
                        TextField(L10n.verbatim(""), text: $srcIP, prompt: Text(L10n.Network.QoS.n00000))
                            .labelsHidden()
                            .font(.system(.body, design: .monospaced))

                        Menu(L10n.Network.QoS.quickSelectSourceAddress) {
                            Button(L10n.Network.QoS.anyAddress000) { srcIP = "0.0.0.0/0" }
                            if !subnets.isEmpty {
                                Divider()
                                ForEach(subnets) { subnet in
                                    if let cidrPrefix = NetworkValidation.cidrPrefix(fromNetmask: subnet.netmask) {
                                        Button(L10n.verbatim("\(subnet.localizedTitle) (\(subnet.ip)/\(cidrPrefix))")) {
                                            srcIP = "\(subnet.ip)/\(cidrPrefix)"
                                        }
                                    }
                                }
                            }
                            if !clients.isEmpty {
                                Divider()
                                ForEach(clients) { client in
                                    if !client.ip.isEmpty {
                                        Button(L10n.verbatim("\(client.displayName) (\(client.ip))")) {
                                            srcIP = client.ip
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                TextField(L10n.Network.QoS.destinationPort, text: $destPort, prompt: Text(L10n.Network.QoS.leaveBlankAnyEG))
                    .font(.system(.body, design: .monospaced))

                if let validationError {
                    InlineBannerView(tone: .critical, title: "", message: validationError)
                }
            }
            .formStyle(.grouped)

            Divider()

            HStack {
                Spacer()
                Button(L10n.Common.cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)

                Button(L10n.Network.QoS.saveRule) {
                    if let err = NetworkF211Validation.validateQoSAdvancedRuleDraft(
                        ruleName: ruleName,
                        proto: proto,
                        srcIP: srcIP,
                        destPort: destPort,
                        existingRules: existingRules,
                        editingIndex: editingIndex
                    ) {
                        validationError = err
                        return
                    }
                    onSave(NetworkQoSAdvancedRule(
                        ruleName: ruleName.trimmingCharacters(in: .whitespacesAndNewlines),
                        proto: proto,
                        srcIP: srcIP.trimmingCharacters(in: .whitespacesAndNewlines),
                        destPort: destPort.trimmingCharacters(in: .whitespacesAndNewlines)
                    ))
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(minWidth: 480, idealWidth: 500, minHeight: 380, idealHeight: 420)
    }
}

// MARK: - SQM View

struct SQMSettingsView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: NetworkF211ViewModel

    @State private var draftEnable: Bool = false
    @State private var draftQdisc: NetworkSQMQdisc = .cake
    @State private var draftAutorate: Bool = false
    @State private var draftUpload: String = ""
    @State private var draftDownload: String = ""
    @State private var draftReflectors: String = ""
    @State private var draftPingInterval: String = "0.3"
    @State private var draftNoPingers: String = "4"
    @State private var draftActiveThr: String = "2000"
    @State private var draftDLDelayThr: String = "30"
    @State private var draftULDelayThr: String = "30"

    @State private var validationError: String?
    @State private var showConflictAlert: Bool = false
    @State private var showResetSQMConfirm: Bool = false

    private var reloadTrigger: NetworkReloadTrigger {
        NetworkReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var isOperationLocked: Bool {
        !viewModel.isRouterMode || viewModel.isTapS2sActive || viewModel.isQoSActive || viewModel.isSavingSQM || viewModel.isResettingSQM
    }

    private var conflictFeaturesText: String {
        var items: [String] = []
        if viewModel.isNetNATActive { items.append(L10n.Network.natAcceleration) }
        if viewModel.isSpeedLimitActive { items.append(L10n.Network.QoS.clientSpeedLimit) }
        return items.joined(separator: L10n.Common.listSeparator)
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingSQM && !viewModel.hasLoadedSQM,
            errorMessage: viewModel.hasLoadedSQM ? nil : viewModel.sqmErrorMessage,
            retryAction: {
                await viewModel.loadSQMData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
            }
        ) {
            PageScrollContainer(maxWidth: .standard) {
                NetworkNonRouterModeBanner(
                    systemStatus: viewModel.systemStatus,
                    featureName: L10n.Network.QoS.sqmSmartQueueManagement
                )

                    if viewModel.isQoSActive {
                        NetworkWarningBanner(
                            tone: .warning,
                            title: L10n.Network.QoS.dpiQosIsEnabled,
                            message: L10n.Network.QoS.sqmDpiQosMutuallyExclusive(SidebarDestination.qos.breadcrumbPath),
                            actionTitle: L10n.Network.QoS.goToQos,
                            action: {
                                appViewModel.requestNavigation(to: .qos)
                            }
                        )
                    } else if viewModel.isNetNATActive || viewModel.isSpeedLimitActive {
                        NetworkWarningBanner(
                            tone: .warning,
                            title: L10n.Network.QoS.relatedMutuallyExclusiveSettings,
                            message: L10n.Network.QoS.enablingSqmWillAffect(conflictFeaturesText)
                        )
                    }

                    SectionCardView(
                        title: "SQM (Smart Queue Management)",
                        systemImage: "waveform.path.ecg",
                        subtitle: L10n.Network.QoS.reducesBufferbloatJitterUnderHeavy,
                        showsContent: draftEnable,
                        headerAccessory: {
                            HStack(spacing: 8) {
                                if viewModel.isSavingSQM {
                                    ProgressView()
                                        .controlSize(.small)
                                }
                                Toggle(
                                    L10n.Network.QoS.enableSqm,
                                    isOn: Binding(
                                        get: { draftEnable },
                                        set: { newValue in
                                            draftEnable = newValue
                                            if !newValue && viewModel.sqmConfig.enable {
                                                validationError = nil
                                                Task {
                                                    let ok = await submitSQM()
                                                    if !ok {
                                                        syncDraftFromConfig()
                                                    }
                                                }
                                            }
                                        }
                                    )
                                )
                                .labelsHidden()
                                .toggleStyle(.switch)
                                .disabled(isOperationLocked)
                            }
                        }
                    ) {
                        VStack(alignment: .leading, spacing: 16) {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Text(L10n.Network.QoS.targetDownUpBandwidthMbps)
                                        .font(.callout.weight(.medium))
                                    Spacer()
                                    Button {
                                        Task {
                                            if let result = await viewModel.runSpeedtest() {
                                                if result.uploadMbps >= 1 { draftUpload = String(result.uploadMbps) }
                                                if result.downloadMbps >= 1 { draftDownload = String(result.downloadMbps) }
                                            }
                                        }
                                    } label: {
                                        if viewModel.isRunningSpeedtest {
                                            HStack(spacing: 6) {
                                                ProgressView()
                                                    .controlSize(.small)
                                                Text(L10n.Network.QoS.testing(viewModel.speedtestProgress))
                                                    .monospacedDigit()
                                            }
                                        } else {
                                            Label(L10n.Network.QoS.autoFillViaSpeedTest, systemImage: "gauge.with.dots.needle.67percent")
                                        }
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                    .disabled(isOperationLocked || viewModel.isRunningSpeedtest)
                                }

                                FlowLayout(spacing: 16) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(L10n.Network.QoS.uploadBandwidth110000Mbps)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                        TextField(L10n.Network.QoS.eG100, text: $draftUpload)
                                            .textFieldStyle(.roundedBorder)
                                            .monospacedDigit()
                                            .frame(minWidth: 160, maxWidth: 220)
                                            .disabled(isOperationLocked)
                                    }
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(L10n.Network.QoS.downloadBandwidth110000Mbps)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                        TextField(L10n.Network.QoS.eG500, text: $draftDownload)
                                            .textFieldStyle(.roundedBorder)
                                            .monospacedDigit()
                                            .frame(minWidth: 160, maxWidth: 220)
                                            .disabled(isOperationLocked)
                                    }
                                }
                            }

                            Divider()

                            VStack(alignment: .leading, spacing: 8) {
                                Picker(L10n.Network.QoS.queueDisciplineQdisc, selection: $draftQdisc) {
                                    ForEach(NetworkSQMQdisc.allCases) { qdisc in
                                        Text(qdisc.title).tag(qdisc)
                                    }
                                }
                                .pickerStyle(.segmented)
                                .disabled(isOperationLocked)

                                Text(draftQdisc.description)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }

                            if draftQdisc == .cake {
                                Divider()

                                Toggle(L10n.Network.QoS.enableCakeAutorate, isOn: $draftAutorate)
                                    .disabled(isOperationLocked)

                                if draftAutorate {
                                    VStack(alignment: .leading, spacing: 10) {
                                        HStack {
                                            Text(L10n.Network.QoS.autorateProbeParameters)
                                                .font(.callout.weight(.medium))
                                            Spacer()
                                            Button {
                                                showResetSQMConfirm = true
                                            } label: {
                                                if viewModel.isResettingSQM {
                                                    HStack(spacing: 6) {
                                                        ProgressView()
                                                            .controlSize(.small)
                                                        Text(L10n.Network.QoS.restoring)
                                                    }
                                                } else {
                                                    Text(L10n.Network.QoS.resetDefaultParameters)
                                                }
                                            }
                                            .buttonStyle(.bordered)
                                            .controlSize(.small)
                                            .disabled(isOperationLocked)
                                        }

                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(L10n.Network.QoS.probeTargetIpsReflectorsComma)
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                            TextField(L10n.verbatim("223.5.5.5,223.6.6.6,119.29.29.29,180.76.76.76"), text: $draftReflectors)
                                                .textFieldStyle(.roundedBorder)
                                                .font(.system(.body, design: .monospaced))
                                                .disabled(isOperationLocked)
                                        }

                                        FlowLayout(spacing: 16) {
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text(L10n.Network.QoS.probeIntervalS)
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                                TextField(L10n.verbatim("0.3"), text: $draftPingInterval)
                                                    .textFieldStyle(.roundedBorder)
                                                    .monospacedDigit()
                                                    .frame(minWidth: 120, maxWidth: 160)
                                                    .disabled(isOperationLocked)
                                            }
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text(L10n.Network.QoS.concurrentProbes19)
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                                TextField(L10n.verbatim("4"), text: $draftNoPingers)
                                                    .textFieldStyle(.roundedBorder)
                                                    .monospacedDigit()
                                                    .frame(minWidth: 120, maxWidth: 160)
                                                    .disabled(isOperationLocked)
                                            }
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text(L10n.Network.QoS.idleDetectionThresholdKbps)
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                                TextField(L10n.verbatim("2000"), text: $draftActiveThr)
                                                    .textFieldStyle(.roundedBorder)
                                                    .monospacedDigit()
                                                    .frame(minWidth: 130, maxWidth: 170)
                                                    .disabled(isOperationLocked)
                                            }
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text(L10n.Network.QoS.downlinkLatencyThresholdMs)
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                                TextField(L10n.verbatim("30"), text: $draftDLDelayThr)
                                                    .textFieldStyle(.roundedBorder)
                                                    .monospacedDigit()
                                                    .frame(minWidth: 130, maxWidth: 170)
                                                    .disabled(isOperationLocked)
                                            }
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text(L10n.Network.QoS.uplinkLatencyThresholdMs)
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                                TextField(L10n.verbatim("30"), text: $draftULDelayThr)
                                                    .textFieldStyle(.roundedBorder)
                                                    .monospacedDigit()
                                                    .frame(minWidth: 130, maxWidth: 170)
                                                    .disabled(isOperationLocked)
                                            }
                                        }
                                    }
                                    .padding(12)
                                    .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
                                }
                            }

                            if let validationError {
                                Text(validationError)
                                    .font(.callout)
                                    .foregroundStyle(.red)
                            }

                            HStack {
                                StatusBadgeView(
                                    text: viewModel.sqmConfig.enable
                                        ? L10n.Network.QoS.sqmRunning(viewModel.sqmConfig.resolvedQdisc.rawValue)
                                        : L10n.Network.QoS.sqmDisabled,
                                    tone: viewModel.sqmConfig.enable ? .positive : .neutral
                                )
                                Spacer()
                                SaveActionButton(
                                    title: L10n.Common.apply,
                                    savingTitle: L10n.Common.saving,
                                    isSaving: viewModel.isSavingSQM,
                                    isDisabled: isOperationLocked
                                ) {
                                    await handleSaveTap()
                                }
                            }
                        }
                    }

                    InlineBannerView(
                        tone: .info,
                        title: L10n.Network.QoS.verifyBufferbloatOptimization,
                        message: L10n.Network.QoS.afterAdjustingSqmParametersGo(SidebarDestination.networkQuality.breadcrumbPath),
                        actionTitle: L10n.Network.QoS.goToNetworkQuality
                    ) {
                        appViewModel.requestNavigation(to: .networkQuality)
                    }
            }
        }
        .navigationTitle(L10n.verbatim("SQM"))
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if viewModel.isRefreshingSQM {
                    ProgressView()
                        .controlSize(.small)
                }
                Button {
                    Task {
                        await viewModel.loadSQMData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
                    }
                } label: {
                    Label(L10n.Common.refresh, systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.isLoadingSQM || viewModel.isRefreshingSQM)
            }
        }
        .alert(L10n.Network.QoS.enableSqmQuestion, isPresented: $showConflictAlert) {
            Button(L10n.Common.continueApply, role: .destructive) {
                Task { await submitSQM() }
            }
            Button(L10n.Common.cancel, role: .cancel) {}
        } message: {
            Text(L10n.Network.QoS.currentlyEnabledEnablingSqmMay(conflictFeaturesText))
        }
        .confirmationDialog(L10n.Network.QoS.resetSqmToDefaults, isPresented: $showResetSQMConfirm, titleVisibility: .visible) {
            Button(L10n.Common.resetToDefaults, role: .destructive) {
                Task { await viewModel.resetSQMConfig() }
            }
            Button(L10n.Common.cancel, role: .cancel) {}
        } message: {
            Text(L10n.Network.QoS.resetAutorateProbeTargetsThresholds)
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            await viewModel.loadSQMData(
                systemInfo: appViewModel.systemInfo,
                isBackgroundRefresh: viewModel.hasLoadedSQM
            )
            syncDraftFromConfig()
        }
        .onChange(of: viewModel.sqmConfig) { oldValue, _ in
            if draftEnable == oldValue.enable
                && draftQdisc == oldValue.resolvedQdisc
                && draftAutorate == oldValue.autorate
                && draftUpload == oldValue.upload
                && draftDownload == oldValue.download {
                syncDraftFromConfig()
            }
        }
        .onChange(of: hasUnsavedSQMChanges) { _, dirty in
            appViewModel.setUnsavedChanges(dirty, forPage: "SQM")
        }
        .onDisappear {
            appViewModel.setUnsavedChanges(false, forPage: "SQM")
            viewModel.stopSpeedtestPolling()
        }
    }

    private var hasUnsavedSQMChanges: Bool {
        guard viewModel.hasLoadedSQM else { return false }
        let cfg = viewModel.sqmConfig
        return draftEnable != cfg.enable
            || draftQdisc != cfg.resolvedQdisc
            || draftAutorate != cfg.autorate
            || draftUpload != cfg.upload
            || draftDownload != cfg.download
    }

    private func syncDraftFromConfig() {
        let cfg = viewModel.sqmConfig
        draftEnable = cfg.enable
        draftQdisc = cfg.resolvedQdisc
        draftAutorate = cfg.autorate
        draftUpload = cfg.upload
        draftDownload = cfg.download
        draftReflectors = cfg.reflectors
        draftPingInterval = String(cfg.pingInterval)
        draftNoPingers = String(cfg.noPingers)
        draftActiveThr = String(cfg.activeThr)
        draftDLDelayThr = String(cfg.dlDelayThr)
        draftULDelayThr = String(cfg.ulDelayThr)
        validationError = nil
    }

    private func handleSaveTap() async {
        validationError = nil
        if let err = NetworkF211Validation.validateSQMSave(
            enable: draftEnable,
            uploadRaw: draftUpload,
            downloadRaw: draftDownload,
            qdisc: draftQdisc,
            autorate: draftAutorate,
            reflectors: draftReflectors,
            pingIntervalRaw: draftPingInterval,
            noPingersRaw: draftNoPingers,
            activeThrRaw: draftActiveThr,
            dlDelayThrRaw: draftDLDelayThr,
            ulDelayThrRaw: draftULDelayThr
        ) {
            validationError = err
            return
        }
        if draftEnable && (viewModel.isNetNATActive || viewModel.isSpeedLimitActive) {
            showConflictAlert = true
            return
        }
        await submitSQM()
    }

    @discardableResult
    private func submitSQM() async -> Bool {
        let params = NetworkSQMSetConfigParams(
            enable: draftEnable,
            qdisc: draftQdisc.rawValue,
            autorate: draftQdisc == .cake ? draftAutorate : false,
            reflectors: draftReflectors.trimmingCharacters(in: .whitespacesAndNewlines),
            upload: NetworkBandwidthSettingValue(fromString: draftUpload),
            download: NetworkBandwidthSettingValue(fromString: draftDownload),
            pingInterval: Double(draftPingInterval.trimmingCharacters(in: .whitespacesAndNewlines)) ?? viewModel.sqmConfig.pingInterval,
            noPingers: Int(draftNoPingers.trimmingCharacters(in: .whitespacesAndNewlines)) ?? viewModel.sqmConfig.noPingers,
            activeThr: Int(draftActiveThr.trimmingCharacters(in: .whitespacesAndNewlines)) ?? viewModel.sqmConfig.activeThr,
            dlDelayThr: Int(draftDLDelayThr.trimmingCharacters(in: .whitespacesAndNewlines)) ?? viewModel.sqmConfig.dlDelayThr,
            ulDelayThr: Int(draftULDelayThr.trimmingCharacters(in: .whitespacesAndNewlines)) ?? viewModel.sqmConfig.ulDelayThr
        )
        return await viewModel.saveSQMConfig(params)
    }
}
