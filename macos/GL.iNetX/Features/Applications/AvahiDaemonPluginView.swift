import SwiftUI

// MARK: - 2. Avahi Daemon Native Plugin View (`avahi-daemon.*`)

struct AvahiDaemonPluginView: View {
    let entry: UIMenuEntry
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: ApplicationsM3cViewModel

    @State private var activeTab: String = "general"
    @State private var draftSettings: [String: [String: String]] = [:]
    @State private var logSearch: String = ""
    @State private var logErrorsOnly: Bool = false
    @State private var cachedFilteredAvahiLog: String = ""
    @State private var pendingServiceAction: String?

    private let tabs: [(id: String, shortTitle: String, title: String)] = [
        ("general", L10n.Apps.basic, L10n.Common.basicSettings),
        ("publish", L10n.Apps.Avahi.release, L10n.Apps.Avahi.servicePublishing),
        ("reflector", L10n.Apps.Avahi.reflector, L10n.Apps.Avahi.mdnsReflector),
        ("advanced", L10n.Common.advanced, L10n.Common.advancedSettings),
        ("logs", L10n.Apps.logs, L10n.Apps.logs)
    ]

    private var tabSelectionBinding: Binding<String> {
        Binding(
            get: { activeTab },
            set: { newTab in
                activeTab = newTab
                if newTab == "logs" {
                    Task { await viewModel.loadAvahiLogs() }
                }
            }
        )
    }

    private var reloadTrigger: AppsM3cReloadTrigger {
        AppsM3cReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var hasUnsavedChanges: Bool {
        draftSettings != viewModel.avahiConfig.settings
    }

    private var showReflectorWarning: Bool {
        activeTab == "reflector"
            && draftSettings["reflector"]?["enable-reflector"] == "yes"
            && (draftSettings["server"]?["allow-interfaces"]?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingAvahi && !viewModel.hasLoadedAvahi,
            errorMessage: viewModel.hasLoadedAvahi ? nil : viewModel.avahiErrorMessage,
            loadingMessage: L10n.Apps.Avahi.loadingAvahiDaemonSettings,
            retryAction: {
                await viewModel.loadAvahi()
                draftSettings = viewModel.avahiConfig.settings
            }
        ) {
            PageScrollContainer(maxWidth: .wide, spacing: 18) {
                statusHeaderCard
                if activeTab == "logs" {
                    logsCard
                } else {
                    schemaFormContent
                }
            }
        }
        .navigationTitle(entry.displayTitle)
        .toolbar {
            if viewModel.hasLoadedAvahi {
                ToolbarItem(placement: .principal) {
                    ToolbarSegmentedPicker(
                        L10n.Apps.moduleSwitch,
                        selection: tabSelectionBinding,
                        data: tabs,
                        value: \.id,
                        title: \.shortTitle
                    )
                    .id(tabs.map(\.id))
                }
            }

            ToolbarItem(placement: .primaryAction) {
                ToolbarRefreshControls(isRefreshing: viewModel.isBusyAvahi) {
                    await viewModel.loadAvahi(isBackgroundRefresh: true)
                    draftSettings = viewModel.avahiConfig.settings
                }
            }
        }
        .onAppear {
            viewModel.activateAvahiView()
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            viewModel.activateAvahiView()
            await viewModel.loadAvahi()
            draftSettings = viewModel.avahiConfig.settings
        }
        .onChange(of: viewModel.avahiConfig) { oldValue, newValue in
            if draftSettings == oldValue.settings {
                draftSettings = newValue.settings
            }
        }
        .onChange(of: hasUnsavedChanges) { _, dirty in
            appViewModel.setUnsavedChanges(dirty, forPage: entry.displayTitle)
        }
        .onDisappear {
            appViewModel.setUnsavedChanges(false, forPage: entry.displayTitle)
            viewModel.deactivateAvahiView()
        }
        .confirmationDialog(
            pendingServiceAction == "stop" ? L10n.Apps.Avahi.stopAvahiService : L10n.Apps.Avahi.restartAvahiService,
            isPresented: Binding(
                get: { pendingServiceAction != nil },
                set: { if !$0 { pendingServiceAction = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button(pendingServiceAction == "stop" ? L10n.Apps.stopService : L10n.Apps.restartService, role: .destructive) {
                if let action = pendingServiceAction {
                    pendingServiceAction = nil
                    Task { await viewModel.performAvahiServiceAction(action) }
                }
            }
            Button(L10n.Common.cancel, role: .cancel) { pendingServiceAction = nil }
        } message: {
            Text(L10n.Apps.Avahi.stoppingRestartingAvahiWillBriefly)
        }
        .task(id: "\(viewModel.avahiLogText.hashValue)|\(logSearch)|\(logErrorsOnly)") {
            let text = viewModel.avahiLogText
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
                    errorKeywords: ["error", "warn", "fail", "denied", "conflict"]
                )
            }.value
            guard !Task.isCancelled else { return }
            cachedFilteredAvahiLog = result
        }
    }

    private var statusHeaderCard: some View {
        let st = viewModel.avahiStatus
        return SectionCardView(
            title: L10n.Apps.Avahi.avahiMdnsDnsSdService,
            systemImage: "bonjour",
            subtitle: L10n.Apps.Avahi.manageMdnsDnsSdDevice
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    StatusBadgeView(
                        text: st.running ? L10n.Common.running : L10n.Common.notRunning,
                        tone: st.running ? .positive : .neutral,
                        systemImage: st.running ? "checkmark.circle.fill" : "pause.circle"
                    )
                    Text(L10n.verbatim("Avahi \(st.version ?? "—") · UI \(st.uiVersion ?? "—")"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if let umdns = st.umdns, umdns.installed {
                        let umdnsActive = umdns.running || umdns.enabled
                        StatusBadgeView(
                            text: umdnsActive ? L10n.Apps.Avahi.umdnsRunningRecommendedToDisable : L10n.Apps.Avahi.umdnsDisabled,
                            tone: umdnsActive ? .warning : .positive
                        )
                    }
                    Spacer()
                }

                Divider()

                FlowLayout(spacing: 10, lineSpacing: 8) {
                    Toggle(L10n.Apps.startOnBoot, isOn: Binding(
                        get: { viewModel.avahiStatus.enabled },
                        set: { newVal in
                            Task { await viewModel.performAvahiServiceAction(newVal ? "enable" : "disable") }
                        }
                    ))
                    .disabled(viewModel.isBusyAvahi)

                    Button(L10n.Apps.start) {
                        Task { await viewModel.performAvahiServiceAction("start") }
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isBusyAvahi || st.running)

                    Button(L10n.Common.stop) {
                        pendingServiceAction = "stop"
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isBusyAvahi || !st.running)

                    Button(L10n.Common.restart) {
                        pendingServiceAction = "restart"
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isBusyAvahi || !st.running)

                    if let umdns = st.umdns, umdns.installed {
                        let umdnsActive = umdns.running || umdns.enabled
                        Button(umdnsActive ? L10n.Apps.Avahi.disableUmdns : L10n.Apps.Avahi.enableUmdns) {
                            Task { await viewModel.toggleAvahiUmdns() }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(viewModel.isBusyAvahi)
                    }

                    if viewModel.isBusyAvahi {
                        ProgressView().controlSize(.small)
                    }
                }
            }
        }
    }

    private var schemaFormContent: some View {
        let sections = viewModel.avahiConfig.schema.filter { $0.tab == activeTab }
        return VStack(alignment: .leading, spacing: 16) {
            if showReflectorWarning {
                SectionCardView(title: L10n.Apps.Avahi.securityWarning, systemImage: "exclamationmark.triangle") {
                    HStack {
                        Text(L10n.Apps.Avahi.mdnsReflectionEnabledWithoutRestricting)
                            .font(.callout)
                            .foregroundStyle(.orange)
                        Spacer()
                        Button(L10n.Apps.Avahi.goToBasicSettings) {
                            activeTab = "general"
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }

            ForEach(sections) { section in
                SectionCardView(
                    title: section.label.displayText,
                    systemImage: "slider.horizontal.3",
                    subtitle: L10n.Apps.Avahi.selectDefaultLeaveBlankUse
                ) {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(section.fields) { field in
                            avahiFieldRow(sectionKey: section.key, field: field)
                            if field.id != section.fields.last?.id {
                                Divider()
                            }
                        }
                    }
                }
            }

            HStack(spacing: 12) {
                if hasUnsavedChanges {
                    StatusBadgeView(text: L10n.Apps.unsavedChanges, tone: .warning)
                    Button(L10n.Apps.discardChanges) {
                        draftSettings = viewModel.avahiConfig.settings
                    }
                    .buttonStyle(.bordered)
                } else {
                    StatusBadgeView(text: L10n.Apps.configurationSynced, tone: .positive)
                }

                Spacer()

                Button(L10n.Common.save) {
                    Task {
                        await viewModel.saveAvahiConfig(settings: draftSettings, apply: false)
                    }
                }
                .buttonStyle(.bordered)
                .disabled(viewModel.isBusyAvahi || !hasUnsavedChanges)

                SaveActionButton(
                    title: L10n.Apps.saveApply,
                    savingTitle: L10n.Common.applying,
                    isSaving: viewModel.isBusyAvahi
                ) {
                    await viewModel.saveAvahiConfig(settings: draftSettings, apply: true)
                }
            }
        }
    }

    @ViewBuilder
    private func avahiFieldRow(sectionKey: String, field: AvahiSchemaField) -> some View {
        let value = draftSettings[sectionKey]?[field.key] ?? ""
        let defaultLabel = L10n.Apps.Avahi.defaultLabel(field.defaultValue?.isEmpty == false ? (field.defaultValue ?? "") : L10n.Apps.Avahi.systemDefault)
        let binding = Binding<String>(
            get: { draftSettings[sectionKey]?[field.key] ?? "" },
            set: { newVal in
                var dict = draftSettings[sectionKey] ?? [:]
                dict[field.key] = newVal
                draftSettings[sectionKey] = dict
            }
        )

        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(field.label.displayText)
                        .font(.callout)
                    Text(field.key)
                        .font(.caption2)
                        .monospaced()
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if !value.isEmpty {
                    Button(L10n.Common.resetToDefaults) {
                        var dict = draftSettings[sectionKey] ?? [:]
                        dict[field.key] = ""
                        draftSettings[sectionKey] = dict
                    }
                    .buttonStyle(.link)
                    .font(.caption)
                }

                if field.kind == "bool" || field.kind == "enum" {
                    let options = field.values ?? ["yes", "no"]
                    Picker(L10n.verbatim(""), selection: binding) {
                        Text(defaultLabel).tag("")
                        ForEach(options, id: \.self) { opt in
                            Text(opt == "yes" ? L10n.Apps.Avahi.yesYes : (opt == "no" ? L10n.Apps.Avahi.noNo : opt)).tag(opt)
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: 240)
                } else {
                    TextField(defaultLabel, text: binding)
                        .textFieldStyle(.roundedBorder)
                        .frame(maxWidth: 280)
                }
            }

            if field.kind == "interfaces" && !viewModel.avahiConfig.interfaces.isEmpty {
                let selected = value
                    .split(separator: ",")
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 4) {
                        ForEach(viewModel.avahiConfig.interfaces, id: \.self) { iface in
                            let isChosen = selected.contains(iface)
                            Button(iface) {
                                var updated = selected
                                if isChosen {
                                    updated.removeAll { $0 == iface }
                                } else {
                                    updated.append(iface)
                                }
                                var dict = draftSettings[sectionKey] ?? [:]
                                dict[field.key] = updated.joined(separator: ", ")
                                draftSettings[sectionKey] = dict
                            }
                            .buttonStyle(.bordered)
                            .tint(isChosen ? .accentColor : .secondary)
                            .controlSize(.mini)
                        }
                    }
                }
            }
        }
    }

    private var logsCard: some View {
        let filtered = (logSearch.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !logErrorsOnly)
            ? viewModel.avahiLogText
            : cachedFilteredAvahiLog

        return SectionCardView(
            title: L10n.Apps.Avahi.avahiSystemLog,
            systemImage: "doc.plaintext",
            subtitle: L10n.Apps.Avahi.showLast200SystemLog,
            headerAccessory: {
                CopyIconButton(text: filtered, help: L10n.Apps.copyLogs, toastManager: appViewModel.toastManager)
            }
        ) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    TextField(L10n.Apps.searchLogKeywords, text: $logSearch)
                        .textFieldStyle(.roundedBorder)
                    Toggle(L10n.Apps.errorsWarningsOnly, isOn: $logErrorsOnly)
                    Button {
                        Task { await viewModel.loadAvahiLogs() }
                    } label: {
                        HStack(spacing: 4) {
                            if viewModel.isLoadingAvahiLogs { ProgressView().controlSize(.small) }
                            Text(L10n.Common.refresh)
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isLoadingAvahiLogs)
                }

                LogTextView(
                    text: filtered.isEmpty ? L10n.Apps.noLogEntries : filtered,
                    wrapLines: true,
                    scrollToBottomOnChange: false
                )
                .frame(minHeight: 240, maxHeight: 360)
                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
            }
        }
    }
}

