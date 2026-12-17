import SwiftUI

// MARK: - 3. UDP Discovery Relay Native Plugin View (`udp-discovery-relay.*`)

struct UDPDiscoveryRelayPluginView: View {
    let entry: UIMenuEntry
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: ApplicationsM3cViewModel

    @State private var activeTab: String = "dashboard"
    @State private var draftSettings: UDPRelaySettings = UDPRelaySettings()
    @State private var ruleSearch: String = ""
    private static let metricsGridColumns = [
        GridItem(.adaptive(minimum: 160), spacing: 10, alignment: .topLeading)
    ]

    @State private var pendingServiceAction: String?
    @State private var cachedFilteredUDPLog: String = ""
    @State private var editingRuleContext: UDPRelayRuleEditContext?
    @State private var showResetConfirm: Bool = false
    @State private var logSearch: String = ""
    @State private var logErrorsOnly: Bool = false

    private var reloadTrigger: AppsM3cReloadTrigger {
        AppsM3cReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var tabSelectionBinding: Binding<String> {
        Binding(
            get: { activeTab },
            set: { newTab in
                activeTab = newTab
                if newTab == "logs" {
                    Task { await viewModel.loadUDPRelayLogs() }
                }
            }
        )
    }

    private var hasUnsavedChanges: Bool {
        draftSettings != viewModel.udpRelayConfig.settings
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingUDPRelay && !viewModel.hasLoadedUDPRelay,
            errorMessage: viewModel.hasLoadedUDPRelay ? nil : viewModel.udpRelayErrorMessage,
            loadingMessage: L10n.Apps.UDPRelay.loadingUdpDiscoveryRelay,
            retryAction: {
                await viewModel.loadUDPRelay()
                draftSettings = viewModel.udpRelayConfig.settings
            }
        ) {
            PageScrollContainer(maxWidth: .wide, spacing: 18) {
                serviceCard
                switch activeTab {
                case "dashboard":
                    dashboardTab
                case "rules":
                    rulesTab
                default:
                    logsTab
                }
                footerBar
            }
        }
        .navigationTitle(entry.displayTitle)
        .toolbar {
            if viewModel.hasLoadedUDPRelay {
                ToolbarItem(placement: .principal) {
                    ToolbarSegmentedPicker(
                        L10n.Apps.moduleSwitch,
                        selection: tabSelectionBinding,
                        items: [
                            .init(value: "dashboard", title: L10n.Apps.UDPRelay.overview),
                            .init(value: "rules", title: L10n.Apps.UDPRelay.rules(draftSettings.rules.count)),
                            .init(value: "logs", title: L10n.Apps.logs)
                        ]
                    )
                }
            }

            ToolbarItem(placement: .primaryAction) {
                ToolbarRefreshControls(isRefreshing: viewModel.isBusyUDPRelay) {
                    await viewModel.loadUDPRelay(isBackgroundRefresh: true)
                    draftSettings = viewModel.udpRelayConfig.settings
                }
            }
        }
        .onAppear {
            viewModel.activateUDPRelayView()
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            viewModel.activateUDPRelayView()
            await viewModel.loadUDPRelay()
            draftSettings = viewModel.udpRelayConfig.settings
        }
        .onChange(of: viewModel.udpRelayConfig) { oldValue, newValue in
            if draftSettings == oldValue.settings {
                draftSettings = newValue.settings
            }
        }
        .onChange(of: hasUnsavedChanges) { _, dirty in
            appViewModel.setUnsavedChanges(dirty, forPage: entry.displayTitle)
        }
        .onDisappear {
            appViewModel.setUnsavedChanges(false, forPage: entry.displayTitle)
            viewModel.deactivateUDPRelayView()
        }
        .confirmationDialog(
            pendingServiceAction == "stop" ? L10n.Apps.UDPRelay.stopUdpDiscoveryRelay : L10n.Apps.UDPRelay.restartUdpDiscoveryRelay,
            isPresented: Binding(
                get: { pendingServiceAction != nil },
                set: { if !$0 { pendingServiceAction = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button(pendingServiceAction == "stop" ? L10n.Apps.stopService : L10n.Apps.restartService, role: .destructive) {
                if let action = pendingServiceAction {
                    pendingServiceAction = nil
                    Task { await viewModel.performUDPRelayServiceAction(action) }
                }
            }
            Button(L10n.Common.cancel, role: .cancel) { pendingServiceAction = nil }
        } message: {
            Text(L10n.Apps.UDPRelay.crossSubnetUdpBroadcastMulticast)
        }
        .task(id: "\(viewModel.udpRelayLogText.hashValue)|\(logSearch)|\(logErrorsOnly)") {
            let text = viewModel.udpRelayLogText
            let query = logSearch
            let errorsOnly = logErrorsOnly
            if !query.isEmpty {
                try? await Task.sleep(for: .milliseconds(150))
            }
            guard !Task.isCancelled else { return }
            let result = await Task.detached(priority: .userInitiated) {
                SDK4PluginHelpers.filterLogText(
                    text,
                    query: query,
                    errorsOnly: errorsOnly,
                    errorKeywords: ["error", "failed", "rejected"]
                )
            }.value
            guard !Task.isCancelled else { return }
            cachedFilteredUDPLog = result
        }
        .sheet(item: $editingRuleContext) { ctx in
            let currentIndex = ctx.editingRuleID.flatMap { targetID in
                draftSettings.rules.firstIndex(where: { $0.id == targetID })
            }
            UDPRelayRuleEditorSheet(
                rule: ctx.rule,
                availableInterfaces: viewModel.udpRelayConfig.interfaces,
                existingRules: draftSettings.rules,
                editingIndex: currentIndex,
                onSave: { updated in
                    if let targetID = ctx.editingRuleID,
                       let idx = draftSettings.rules.firstIndex(where: { $0.id == targetID }) {
                        draftSettings.rules[idx] = updated
                    } else {
                        draftSettings.rules.append(updated)
                    }
                    editingRuleContext = nil
                },
                onCancel: {
                    editingRuleContext = nil
                }
            )
        }
        .confirmationDialog(
            L10n.Apps.UDPRelay.restoreLocalsendDefaultConfiguration,
            isPresented: $showResetConfirm,
            titleVisibility: .visible
        ) {
            Button(L10n.Common.resetToDefaults, role: .destructive) {
                Task {
                    if await viewModel.resetUDPRelayConfig() {
                        draftSettings = viewModel.udpRelayConfig.settings
                    }
                }
            }
            Button(L10n.Common.cancel, role: .cancel) {}
        } message: {
            Text(L10n.Apps.UDPRelay.willReplaceCurrentRelayRules)
        }
    }

    private var serviceCard: some View {
        let st = viewModel.udpRelayStatus
        return SectionCardView(
            title: L10n.Apps.UDPRelay.udpDiscoveryRelayService,
            systemImage: "arrow.left.arrow.right.circle",
            subtitle: L10n.Apps.UDPRelay.relayUdpDiscoveryPacketsAcross
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    StatusBadgeView(
                        text: st.running ? L10n.Common.running : L10n.Common.stoppedV2,
                        tone: st.running ? .positive : (draftSettings.enabled ? .warning : .neutral),
                        systemImage: st.running ? "checkmark.circle.fill" : "pause.circle"
                    )
                    Text(L10n.Apps.version(st.version ?? st.metrics?.version ?? "—"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if let pid = st.metrics?.pid {
                        Text(L10n.verbatim("PID: \(pid)"))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }

                Divider()

                HStack(spacing: 10) {
                    Toggle(L10n.Apps.startOnBoot, isOn: Binding(
                        get: { viewModel.udpRelayStatus.enabled },
                        set: { newVal in
                            Task { await viewModel.performUDPRelayServiceAction(newVal ? "enable" : "disable") }
                        }
                    ))
                    .disabled(viewModel.isBusyUDPRelay)

                    Spacer()

                    Button(L10n.Apps.start) {
                        Task { await viewModel.performUDPRelayServiceAction("start") }
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isBusyUDPRelay || st.running)

                    Button(L10n.Common.stop) {
                        pendingServiceAction = "stop"
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isBusyUDPRelay || !st.running)

                    Button(L10n.Common.restart) {
                        pendingServiceAction = "restart"
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isBusyUDPRelay || !st.running)
                }
            }
        }
    }

    private var dashboardTab: some View {
        let m = viewModel.udpRelayStatus.metrics
        return VStack(alignment: .leading, spacing: 16) {
            SectionCardView(
                title: L10n.Apps.UDPRelay.realTimeForwardingMetrics,
                systemImage: "speedometer",
                subtitle: viewModel.udpRelayStatus.metricsAvailable ? L10n.Apps.UDPRelay.liveStatisticsUdpDiscoveryRelay : L10n.Apps.UDPRelay.waitingForDaemonStatistics
            ) {
                VStack(alignment: .leading, spacing: 12) {
                    LazyVGrid(
                        columns: Self.metricsGridColumns,
                        spacing: 10
                    ) {
                        metricCell(title: L10n.Apps.UDPRelay.packetsReceived, value: m?.received.map(String.init) ?? "—", tint: .blue)
                        metricCell(title: L10n.Apps.UDPRelay.forwardedPackets, value: m?.forwarded.map(String.init) ?? "—", tint: .green)
                        metricCell(title: L10n.Apps.UDPRelay.activeRules, value: m?.activeRules.map(String.init) ?? "—", tint: .accentColor)
                        metricCell(title: L10n.Apps.UDPRelay.uptime, value: m?.formattedUptime ?? "—", tint: .secondary)
                        metricCell(title: L10n.Apps.UDPRelay.droppedPackets, value: m?.dropped.map(String.init) ?? "—", tint: (m?.dropped ?? 0) > 0 ? .orange : .secondary)
                        metricCell(title: L10n.Apps.UDPRelay.loopFiltering, value: m?.loopFiltered.map(String.init) ?? "—", tint: .secondary)
                        metricCell(title: L10n.Common.memoryUsage, value: m?.formattedRSS ?? "—", tint: .secondary)
                        metricCell(title: L10n.Common.version, value: viewModel.udpRelayStatus.version ?? m?.version ?? "—", tint: .secondary)
                    }

                    if let m, !m.interfaces.isEmpty {
                        Divider()
                        KeyValueRow(label: L10n.Apps.UDPRelay.activeInterfaces, value: m.interfaces.joined(separator: " · "), monospaced: true)
                    }

                    if let m, !m.recentErrors.isEmpty {
                        Divider()
                        Text(L10n.Apps.UDPRelay.recentError)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.red)
                        ForEach(m.recentErrors, id: \.self) { err in
                            Text(err)
                                .font(.caption)
                                .monospaced()
                                .foregroundStyle(.red)
                        }
                    }
                }
            }

            SectionCardView(
                title: L10n.Apps.UDPRelay.globalRelaySettings,
                systemImage: "gearshape",
                headerAccessory: {
                    Toggle(L10n.Apps.UDPRelay.enableRepeaterProfile, isOn: $draftSettings.enabled)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }
            ) {
                VStack(alignment: .leading, spacing: 12) {
                    Toggle(L10n.Apps.UDPRelay.loopProtection, isOn: $draftSettings.loopProtection)

                    HStack {
                        Text(L10n.Apps.UDPRelay.logLevel)
                            .font(.callout)
                        Spacer()
                        Picker(L10n.verbatim(""), selection: $draftSettings.logLevel) {
                            ForEach(["off", "error", "warn", "info", "debug"], id: \.self) { level in
                                Text(level).tag(level)
                            }
                        }
                        .labelsHidden()
                        .frame(maxWidth: 160)
                    }

                    HStack {
                        Text(L10n.Apps.UDPRelay.maxUdpPayloadBytes)
                            .font(.callout)
                        Spacer()
                        TextField(L10n.verbatim("1400"), value: $draftSettings.maxPacketSize, format: .number)
                            .textFieldStyle(.roundedBorder)
                            .frame(maxWidth: 160)
                    }

                    HStack {
                        Spacer()
                        Button(L10n.Apps.UDPRelay.resetLocalsendToDefaults, role: .destructive) {
                            showResetConfirm = true
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
        }
    }

    private func metricCell(title: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .font(.title3.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(tint)
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 8))
    }

    private var rulesTab: some View {
        let query = ruleSearch.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filteredRules = draftSettings.rules.filter { rule in
            guard !query.isEmpty else { return true }
            let hay = ([rule.name, "\(rule.port)", rule.multicast] + rule.network + rule.input + rule.output)
                .joined(separator: " ")
                .lowercased()
            return hay.contains(query)
        }

        return SectionCardView(
            title: L10n.Apps.UDPRelay.relayRules32(draftSettings.rules.count),
            systemImage: "list.bullet",
            subtitle: L10n.Apps.UDPRelay.selectLeast2DistinctLogical
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    TextField(L10n.Apps.UDPRelay.searchRuleNamePortNetwork, text: $ruleSearch)
                        .textFieldStyle(.roundedBorder)

                    Button(L10n.Apps.UDPRelay.addLocalsend) {
                        editingRuleContext = UDPRelayRuleEditContext(
                            editingRuleID: nil,
                            rule: UDPRelayRule(
                                id: "r\(UUID().uuidString.prefix(8).lowercased())",
                                name: "LocalSend",
                                enabled: true,
                                protocol: "udp",
                                direction: "bidirectional",
                                port: 53317,
                                multicast: "224.0.0.167"
                            )
                        )
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(draftSettings.rules.count >= 32)

                    Button(L10n.Apps.UDPRelay.addCustomUdp) {
                        editingRuleContext = UDPRelayRuleEditContext(
                            editingRuleID: nil,
                            rule: UDPRelayRule(
                                id: "r\(UUID().uuidString.prefix(8).lowercased())",
                                name: "UDP",
                                enabled: true,
                                protocol: "udp",
                                direction: "bidirectional",
                                port: 12345,
                                multicast: "255.255.255.255"
                            )
                        )
                    }
                    .buttonStyle(.bordered)
                    .disabled(draftSettings.rules.count >= 32)
                }

                if filteredRules.isEmpty {
                    EmptyInlineStateView(
                        title: draftSettings.rules.isEmpty ? L10n.Apps.UDPRelay.noRelayRules : L10n.Common.noMatchingRulesFound,
                        systemImage: draftSettings.rules.isEmpty ? "list.bullet" : "magnifyingglass",
                        description: draftSettings.rules.isEmpty ? L10n.Apps.UDPRelay.clickButtonAboveAddLocalsend : L10n.Apps.UDPRelay.noRulesMatching(ruleSearch)
                    )
                } else {
                    ForEach(filteredRules) { rule in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(rule.name.isEmpty ? rule.id : rule.name)
                                    .font(.callout.weight(.semibold))
                                StatusBadgeView(
                                    text: rule.enabled ? L10n.Common.enabled : L10n.Common.stopped,
                                    tone: rule.enabled ? .positive : .neutral
                                )
                                Text(L10n.verbatim("UDP \(rule.port) · \(rule.multicast)"))
                                    .font(.caption.monospaced())
                                    .foregroundStyle(.secondary)
                                Spacer()

                                Toggle(L10n.verbatim(""), isOn: Binding(
                                    get: {
                                        draftSettings.rules.first(where: { $0.id == rule.id })?.enabled ?? rule.enabled
                                    },
                                    set: { newValue in
                                        if let idx = draftSettings.rules.firstIndex(where: { $0.id == rule.id }) {
                                            draftSettings.rules[idx].enabled = newValue
                                        }
                                    }
                                ))
                                .labelsHidden()

                                Button(L10n.Common.edit) {
                                    if let currentRule = draftSettings.rules.first(where: { $0.id == rule.id }) {
                                        editingRuleContext = UDPRelayRuleEditContext(
                                            editingRuleID: currentRule.id,
                                            rule: currentRule
                                        )
                                    }
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)

                                Button(L10n.Common.delete, role: .destructive) {
                                    draftSettings.rules.removeAll { $0.id == rule.id }
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }

                            if rule.direction == "oneway" {
                                Text(L10n.Apps.UDPRelay.oneWay(rule.input.joined(separator: ", "), rule.output.joined(separator: ", ")))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            } else {
                                Text(L10n.Apps.UDPRelay.bidirectional(rule.network.joined(separator: ", ")))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(12)
                        .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 8))
                    }
                }
            }
        }
    }

    private var logsTab: some View {
        let filtered = (logSearch.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !logErrorsOnly)
            ? viewModel.udpRelayLogText
            : cachedFilteredUDPLog

        return SectionCardView(title: L10n.Apps.UDPRelay.udpDiscoveryRelayLog, systemImage: "doc.plaintext") {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    TextField(L10n.Apps.searchLogKeywords, text: $logSearch)
                        .textFieldStyle(.roundedBorder)
                    Toggle(L10n.Apps.UDPRelay.errorsOnly, isOn: $logErrorsOnly)
                    Button(L10n.Common.refresh) {
                        Task { await viewModel.loadUDPRelayLogs() }
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isLoadingUDPRelayLogs)
                }

                LogTextView(
                    text: filtered.isEmpty ? L10n.Common.noLogs : filtered,
                    wrapLines: true,
                    scrollToBottomOnChange: false
                )
                .frame(minHeight: 240, maxHeight: 360)
                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
            }
        }
    }

    private var footerBar: some View {
        HStack(spacing: 12) {
            if hasUnsavedChanges {
                StatusBadgeView(text: L10n.Apps.unsavedChanges, tone: .warning)
                Button(L10n.Apps.discardChanges) {
                    draftSettings = viewModel.udpRelayConfig.settings
                }
                .buttonStyle(.bordered)
            } else {
                StatusBadgeView(text: L10n.Apps.configurationSynced, tone: .positive)
            }
            Spacer()
            Button(L10n.Common.save) {
                Task { await viewModel.saveUDPRelayConfig(settings: draftSettings, apply: false) }
            }
            .buttonStyle(.bordered)
            .disabled(viewModel.isBusyUDPRelay || !hasUnsavedChanges)

            SaveActionButton(
                title: L10n.Apps.saveApply,
                savingTitle: L10n.Common.applying,
                isSaving: viewModel.isBusyUDPRelay
            ) {
                await viewModel.saveUDPRelayConfig(settings: draftSettings, apply: true)
            }
        }
    }
}

private struct UDPRelayRuleEditContext: Identifiable {
    let id = UUID()
    let editingRuleID: String?
    let rule: UDPRelayRule
}

private struct UDPRelayRuleEditorSheet: View {
    @State private var rule: UDPRelayRule
    let availableInterfaces: [String]
    let existingRules: [UDPRelayRule]
    let editingIndex: Int?
    let onSave: (UDPRelayRule) -> Void
    let onCancel: () -> Void

    @State private var validationError: String?

    init(
        rule: UDPRelayRule,
        availableInterfaces: [String],
        existingRules: [UDPRelayRule],
        editingIndex: Int?,
        onSave: @escaping (UDPRelayRule) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self._rule = State(initialValue: rule)
        self.availableInterfaces = availableInterfaces
        self.existingRules = existingRules
        self.editingIndex = editingIndex
        self.onSave = onSave
        self.onCancel = onCancel
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(editingIndex == nil ? L10n.Apps.UDPRelay.newRelayRule : L10n.Apps.UDPRelay.editRelayRule)
                .font(.headline)
            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        TextField(L10n.Common.ruleName, text: $rule.name)
                            .textFieldStyle(.roundedBorder)
                        Toggle(L10n.Common.enable, isOn: $rule.enabled)
                    }

                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                        GridRow {
                            Text(L10n.Apps.UDPRelay.udpPort)
                                .foregroundStyle(.secondary)
                                .frame(width: 100, alignment: .leading)
                            TextField(L10n.verbatim("53317"), value: $rule.port, format: .number)
                                .textFieldStyle(.roundedBorder)
                                .monospacedDigit()
                        }
                        GridRow {
                            Text(L10n.Apps.UDPRelay.multicastBroadcastIp)
                                .foregroundStyle(.secondary)
                            TextField(L10n.verbatim("224.0.0.167"), text: $rule.multicast)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(.body, design: .monospaced))
                        }
                    }

                    Picker(L10n.Apps.UDPRelay.direction, selection: $rule.direction) {
                        Text(L10n.Apps.UDPRelay.bidirectionalBidirectional).tag("bidirectional")
                        Text(L10n.Apps.UDPRelay.oneWayOneway).tag("oneway")
                    }
                    .pickerStyle(.segmented)

                    if rule.direction == "bidirectional" {
                        interfaceSelector(title: L10n.Apps.UDPRelay.participatingNetworksAtLeast2, selection: $rule.network)
                    } else {
                        interfaceSelector(title: L10n.Apps.UDPRelay.inputNetwork, selection: $rule.input)
                        interfaceSelector(title: L10n.Apps.UDPRelay.outputNetwork, selection: $rule.output)
                    }

                    if let validationError {
                        InlineBannerView(tone: .critical, title: "", message: validationError)
                    }
                }
            }

            HStack {
                Spacer()
                Button(L10n.Common.cancel, action: onCancel)
                    .buttonStyle(.bordered)
                    .keyboardShortcut(.cancelAction)
                Button(L10n.Apps.UDPRelay.doneEditing) {
                    var normalized = rule
                    if normalized.direction == "oneway" {
                        normalized.network = []
                    } else {
                        normalized.input = []
                        normalized.output = []
                    }
                    if let err = AppsM3cValidation.validateUDPRelayRule(
                        normalized,
                        existingRules: existingRules,
                        editingIndex: editingIndex
                    ) {
                        validationError = err
                        return
                    }
                    onSave(normalized)
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(minWidth: 520, minHeight: 420)
    }

    private func interfaceSelector(title: String, selection: Binding<[String]>) -> some View {
        let all = Array(NSOrderedSet(array: availableInterfaces + selection.wrappedValue).compactMap { $0 as? String })
        return VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(all, id: \.self) { iface in
                        let isSelected = selection.wrappedValue.contains(iface)
                        Button(iface) {
                            var list = selection.wrappedValue
                            if isSelected {
                                list.removeAll { $0 == iface }
                            } else {
                                list.append(iface)
                            }
                            selection.wrappedValue = list
                        }
                        .buttonStyle(.bordered)
                        .tint(isSelected ? .accentColor : .secondary)
                        .controlSize(.small)
                    }
                }
            }
        }
    }
}

