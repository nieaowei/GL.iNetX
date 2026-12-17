import AppKit
import SwiftUI
import UniformTypeIdentifiers

// MARK: - 1. Momo Native Plugin View (`momo.*`)

struct MomoPluginView: View {
    let entry: UIMenuEntry
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: ApplicationsM3cViewModel

    private struct EditableMomoRule: Identifiable, Equatable {
        let id: UUID
        var fields: [String: M3cJSONValue]

        init(id: UUID = UUID(), fields: [String: M3cJSONValue]) {
            self.id = id
            self.fields = fields
        }
    }

    @State private var activeTab: String = "general"
    @State private var draftSettings: [String: [String: M3cJSONValue]] = [:]
    @State private var draftRules: [String: [EditableMomoRule]] = [:]

    // Subscriptions editor
    @State private var editingSubscription: MomoSubscriptionItem?
    @State private var deleteSubscriptionTarget: MomoSubscriptionItem?

    // Profiles editor
    @State private var selectedProfileRef: String = ""
    @State private var profileFilename: String = ""
    @State private var profileText: String = ""
    @State private var preferLocal: Bool = true
    @State private var renameSourceName: String?
    @State private var renameTargetName: String = ""
    @State private var showRenameDialog: Bool = false
    @State private var deleteProfileFilename: String?
    @State private var showDeleteProfileConfirm: Bool = false
    @State private var showImportImporter: Bool = false

    // Proxies
    @State private var proxySearch: String = ""

    // Logs
    @State private var logKind: String = "app"
    @State private var logSearch: String = ""
    @State private var logErrorsOnly: Bool = false
    private static let proxyGridColumns = [
        GridItem(.adaptive(minimum: 170), spacing: 8, alignment: .topLeading)
    ]

    @State private var showConfirmRestartMomo = false
    @State private var cachedFilteredMomoLog: String = ""
    @State private var showConfirmClearMomoLog: Bool = false

    private var reloadTrigger: AppsM3cReloadTrigger {
        AppsM3cReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var availableTabs: [(id: String, shortTitle: String, title: String)] {
        var tabs: [(String, String, String)] = [
            ("general", L10n.Apps.basic, L10n.Common.basicSettings),
            ("proxy", L10n.Apps.Momo.proxy, L10n.Apps.Momo.proxySettings),
            ("mixin", L10n.Apps.Momo.override, L10n.Apps.Momo.overrideSettings),
            ("subscriptions", L10n.Apps.Momo.subscriptions, L10n.Apps.Momo.subscriptionManagement),
            ("files", L10n.Apps.Momo.configure, L10n.Apps.Momo.configFile),
            ("logs", L10n.Apps.logs, L10n.Apps.logs)
        ]
        if viewModel.momoStatus.clashAPI {
            tabs.append(("proxies", L10n.Apps.Momo.nodes, L10n.Apps.Momo.proxySwitch))
        }
        return tabs
    }

    private var tabSelectionBinding: Binding<String> {
        Binding(
            get: { activeTab },
            set: { newTab in
                activeTab = newTab
                if newTab == "proxies" {
                    Task { await viewModel.loadMomoProxies() }
                } else if newTab == "logs" {
                    Task { await viewModel.loadMomoLog(kind: logKind) }
                } else if newTab == "files" && profileText.isEmpty {
                    let initialSource = draftSettings["config"]?["profile"]?.stringValue ?? "runtime"
                    if !initialSource.isEmpty {
                        Task {
                            await viewModel.loadMomoProfile(source: initialSource)
                            selectedProfileRef = viewModel.momoProfileSource
                            profileText = viewModel.momoProfileText
                        }
                    }
                }
            }
        )
    }

    private var draftRulesPayload: [String: [[String: M3cJSONValue]]] {
        draftRules.mapValues { entries in entries.map(\.fields) }
    }

    private static func localFileName(from source: String) -> String? {
        guard source.hasPrefix("file:") else { return nil }
        let name = String(source.dropFirst("file:".count))
        return name.isEmpty ? nil : name
    }

    private var hasUnsavedConfigChanges: Bool {
        draftSettings != viewModel.momoConfig.settings || draftRulesPayload != viewModel.momoConfig.rules
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingMomo && !viewModel.hasLoadedMomo,
            errorMessage: viewModel.hasLoadedMomo ? nil : viewModel.momoErrorMessage,
            loadingMessage: L10n.Apps.Momo.loadingMomoSettings,
            retryAction: {
                await viewModel.loadMomo()
                syncDraftFromLoadedConfig()
            }
        ) {
            PageScrollContainer(maxWidth: .standard, spacing: 18) {
                statusHeaderCard
                tabContent
            }
        }
        .navigationTitle(entry.displayTitle)
        .toolbar {
            if viewModel.hasLoadedMomo {
                ToolbarItem(placement: .principal) {
                    ToolbarSegmentedPicker(
                        L10n.Apps.moduleSwitch,
                        selection: tabSelectionBinding,
                        data: availableTabs,
                        value: \.id,
                        title: \.shortTitle
                    )
                    .id(availableTabs.map(\.id))
                }
            }

            ToolbarItem(placement: .primaryAction) {
                ToolbarRefreshControls(isRefreshing: viewModel.isBusyMomo) {
                    await viewModel.loadMomo(isBackgroundRefresh: true)
                    syncDraftFromLoadedConfig()
                }
            }
        }
        .onAppear {
            viewModel.activateMomoView()
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            viewModel.activateMomoView()
            await viewModel.loadMomo()
            syncDraftFromLoadedConfig()
        }
        .onChange(of: viewModel.momoConfig) { oldValue, _ in
            if draftSettings == oldValue.settings && draftRulesPayload == oldValue.rules {
                syncDraftFromLoadedConfig()
            }
        }
        .onChange(of: hasUnsavedConfigChanges) { _, dirty in
            appViewModel.setUnsavedChanges(dirty, forPage: entry.displayTitle)
        }
        .onDisappear {
            appViewModel.setUnsavedChanges(false, forPage: entry.displayTitle)
            viewModel.deactivateMomoView()
        }
        .sheet(item: $editingSubscription) { sub in
            MomoSubscriptionEditorSheet(
                initial: sub,
                isBusy: viewModel.isBusyMomo,
                onSave: { updated in
                    if await viewModel.saveMomoSubscription(updated) {
                        editingSubscription = nil
                    }
                },
                onCancel: {
                    editingSubscription = nil
                }
            )
        }
        .confirmationDialog(
            L10n.Apps.Momo.deleteThisSubscription,
            isPresented: Binding(
                get: { deleteSubscriptionTarget != nil },
                set: { if !$0 { deleteSubscriptionTarget = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button(L10n.Apps.Momo.deleteSubscription, role: .destructive) {
                if let target = deleteSubscriptionTarget {
                    deleteSubscriptionTarget = nil
                    Task { await viewModel.deleteMomoSubscription(id: target.id) }
                }
            }
            Button(L10n.Common.cancel, role: .cancel) {
                deleteSubscriptionTarget = nil
            }
        }
        .alert(L10n.Apps.Momo.renameLocalProfile, isPresented: $showRenameDialog) {
            TextField(L10n.Apps.Momo.newFilenameEGProfile, text: $renameTargetName)
            Button(L10n.Common.rename) {
                guard let oldName = renameSourceName ?? Self.localFileName(from: selectedProfileRef) else { return }
                let targetNew = renameTargetName
                renameSourceName = nil
                Task {
                    if let newSource = await viewModel.renameMomoProfile(oldName: oldName, newName: targetNew) {
                        selectedProfileRef = newSource
                        profileFilename = targetNew
                    }
                }
            }
            Button(L10n.Common.cancel, role: .cancel) {
                renameSourceName = nil
            }
        }
        .confirmationDialog(
            L10n.Apps.Momo.deleteLocalConfigurationFile,
            isPresented: $showDeleteProfileConfirm,
            titleVisibility: .visible
        ) {
            Button(L10n.Apps.Momo.deleteFile, role: .destructive) {
                guard let name = deleteProfileFilename ?? Self.localFileName(from: selectedProfileRef) else { return }
                deleteProfileFilename = nil
                Task {
                    if await viewModel.deleteMomoProfile(name: name) {
                        selectedProfileRef = ""
                        profileFilename = ""
                        profileText = ""
                    }
                }
            }
            Button(L10n.Common.cancel, role: .cancel) {
                deleteProfileFilename = nil
            }
        }
        .fileImporter(
            isPresented: $showImportImporter,
            allowedContentTypes: [.json, .plainText],
            allowsMultipleSelection: false
        ) { result in
            handleImportedProfile(result)
        }
        .confirmationDialog(L10n.Apps.Momo.clearMomoLogs, isPresented: $showConfirmClearMomoLog, titleVisibility: .visible) {
            Button(L10n.Apps.Momo.clearLogs, role: .destructive) {
                Task { await viewModel.clearMomoLog(kind: logKind) }
            }
            Button(L10n.Common.cancel, role: .cancel) {}
        }
        .confirmationDialog(L10n.Apps.Momo.restartMomoService, isPresented: $showConfirmRestartMomo, titleVisibility: .visible) {
            Button(L10n.Apps.restartService, role: .destructive) {
                Task { await viewModel.performMomoServiceAction("restart") }
            }
            Button(L10n.Common.cancel, role: .cancel) {}
        } message: {
            Text(L10n.Apps.Momo.proxyTrafficWillBrieflyInterrupted)
        }
        .task(id: "\(viewModel.momoLogText.hashValue)|\(logSearch)|\(logErrorsOnly)") {
            let text = viewModel.momoLogText
            let query = logSearch
            let errorsOnly = logErrorsOnly
            if !query.isEmpty {
                try? await Task.sleep(for: .milliseconds(150))
            }
            guard !Task.isCancelled else { return }
            let result = await Task.detached(priority: .userInitiated) {
                SDK4PluginHelpers.filterLogText(text, query: query, errorsOnly: errorsOnly)
            }.value
            guard !Task.isCancelled else { return }
            cachedFilteredMomoLog = result
        }
    }

    private var statusHeaderCard: some View {
        let st = viewModel.momoStatus
        let ver = viewModel.momoConfig.version
        return SectionCardView(
            title: L10n.Apps.Momo.momoSingBoxServiceStatus,
            systemImage: "puzzlepiece",
            subtitle: L10n.Apps.Momo.toggleTopRightTakesEffect,
            headerAccessory: {
                Toggle(L10n.Apps.Momo.enableMomo, isOn: Binding(
                    get: { viewModel.momoStatus.enabled },
                    set: { newVal in
                        Task { await viewModel.setMomoEnabled(newVal) }
                    }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .disabled(viewModel.isBusyMomo)
            }
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    StatusBadgeView(
                        text: st.running ? L10n.Common.running : (st.enabled ? L10n.Apps.Momo.enabledNotRunning : L10n.Common.stoppedV2),
                        tone: st.running ? .positive : (st.enabled ? .warning : .neutral),
                        systemImage: st.running ? "checkmark.circle.fill" : "pause.circle"
                    )
                    Text(L10n.verbatim("Momo \(ver?.app ?? "—") · sing-box \(ver?.core ?? "—") · UI \(st.uiVersion ?? ver?.ui ?? "—")"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                }

                Divider()

                FlowLayout(spacing: 10, lineSpacing: 8) {
                    Button(L10n.Apps.restartService) {
                        showConfirmRestartMomo = true
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isBusyMomo || !st.enabled)

                    Button(L10n.Apps.Momo.reloadConfig) {
                        Task { await viewModel.performMomoServiceAction("reload") }
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isBusyMomo || !st.running)

                    Button(L10n.Apps.Momo.openControlPanel) {
                        Task {
                            let host = appViewModel.host
                            if let rawURL = await viewModel.fetchMomoDashboardURL(routerHost: host),
                               LuCINavigationPolicy.isAllowedWebScheme(rawURL) {
                                let (safeURL, extractedSecret) = SDK4PluginHelpers.extractSecretFromDashboardURL(rawURL)
                                if let secret = extractedSecret {
                                    SDK4PluginHelpers.copySensitiveSecret(secret)
                                    appViewModel.toastManager.showInfo(L10n.Apps.Momo.dashboardSecretSecurelyCopiedClears)
                                }
                                NSWorkspace.shared.open(safeURL)
                            }
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(viewModel.isBusyMomo || !st.running)

                    Button(L10n.Apps.Momo.updatePanel) {
                        Task { await viewModel.updateMomoDashboard() }
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isBusyMomo || !st.running)

                    if viewModel.isBusyMomo {
                        ProgressView().controlSize(.small)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var tabContent: some View {
        switch activeTab {
        case "general", "proxy", "mixin":
            schemaTabContent(tab: activeTab)
        case "subscriptions":
            subscriptionsTabContent
        case "files":
            filesTabContent
        case "proxies":
            proxiesTabContent
        case "logs":
            VStack(alignment: .leading, spacing: 18) {
                schemaTabContent(tab: "logs")
                logsViewerCard
            }
        default:
            EmptyView()
        }
    }

    private func schemaTabContent(tab: String) -> some View {
        let sections = viewModel.momoConfig.schema.sections.filter { $0.tab == tab }
        return VStack(alignment: .leading, spacing: 16) {
            ForEach(sections) { section in
                ForEach(section.groups) { group in
                    let groupFields = group.fields.filter { !(section.key == "config" && $0.key == "enabled") }
                    if !groupFields.isEmpty {
                        SectionCardView(
                            title: group.label.displayText,
                            systemImage: "slider.horizontal.3",
                            subtitle: section.label.displayText == group.label.displayText ? nil : section.label.displayText
                        ) {
                            VStack(alignment: .leading, spacing: 12) {
                                ForEach(groupFields) { field in
                                    momoFieldRow(
                                        field: field,
                                        sectionKey: section.key,
                                        isMixin: section.key == "mixin"
                                    )
                                    if field.id != groupFields.last?.id {
                                        Divider()
                                    }
                                }
                            }
                        }
                    }
                }
            }

            if tab == "proxy" {
                ForEach(Array(viewModel.momoConfig.schema.rules.keys.sorted()), id: \.self) { ruleKey in
                    if let ruleSchema = viewModel.momoConfig.schema.rules[ruleKey] {
                        momoRulesCard(ruleKey: ruleKey, schema: ruleSchema)
                    }
                }
            }

            if !sections.isEmpty || tab == "proxy" {
                HStack(spacing: 12) {
                    if hasUnsavedConfigChanges {
                        StatusBadgeView(text: L10n.Apps.Momo.unsavedChanges, tone: .warning)
                        Button(L10n.Apps.discardChanges) {
                            syncDraftFromLoadedConfig()
                        }
                        .buttonStyle(.bordered)
                    } else {
                        StatusBadgeView(text: L10n.Apps.configurationSynced, tone: .positive)
                    }

                    Spacer()

                    Button(L10n.Apps.Momo.saveOnly) {
                        Task {
                            await viewModel.saveMomoConfig(
                                settings: draftSettings,
                                rules: draftRulesPayload,
                                apply: false
                            )
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isBusyMomo || !hasUnsavedConfigChanges)

                    SaveActionButton(
                        title: L10n.Apps.saveApply,
                        savingTitle: L10n.Common.applying,
                        isSaving: viewModel.isBusyMomo,
                        isDisabled: false
                    ) {
                        await viewModel.saveMomoConfig(
                            settings: draftSettings,
                            rules: draftRulesPayload,
                            apply: true
                        )
                    }
                }
                .padding(.top, 4)
            }
        }
    }

    @ViewBuilder
    private func momoFieldRow(field: MomoSchemaField, sectionKey: String, isMixin: Bool) -> some View {
        let currentValue = draftSettings[sectionKey]?[field.key] ?? .null
        let binding = Binding<String>(
            get: { currentValue.stringValue },
            set: { newVal in
                var dict = draftSettings[sectionKey] ?? [:]
                dict[field.key] = .string(newVal)
                draftSettings[sectionKey] = dict
            }
        )

        if field.kind == "flag" {
            Toggle(field.label.displayText, isOn: Binding(
                get: { currentValue.stringValue == "1" || currentValue.boolValue == true },
                set: { newVal in
                    var dict = draftSettings[sectionKey] ?? [:]
                    dict[field.key] = .string(newVal ? "1" : "0")
                    draftSettings[sectionKey] = dict
                }
            ))
        } else if let choices = field.choices, !choices.isEmpty {
            HStack {
                Text(field.label.displayText)
                    .font(.callout)
                Spacer()
                Picker(L10n.verbatim(""), selection: binding) {
                    if field.optional {
                        Text(L10n.Apps.Momo.doNotOverrideDefault).tag("")
                    }
                    ForEach(choices) { choice in
                        Text(choice.label).tag(choice.value)
                    }
                }
                .labelsHidden()
                .frame(maxWidth: 280)
            }
        } else if field.kind == "enum" || field.kind == "tristate" || field.kind == "profile" {
            let options: [MomoChoiceItem] = {
                if field.kind == "profile" {
                    return viewModel.momoConfig.profiles.map { MomoChoiceItem(value: $0.value, label: $0.label) }
                }
                if field.kind == "tristate" {
                    return [MomoChoiceItem(value: "0", label: L10n.Common.close), MomoChoiceItem(value: "1", label: L10n.Common.enable)]
                }
                return (field.values ?? []).map { val in
                    let label = val == "local" ? L10n.Apps.Momo.local : (val == "remote" ? L10n.Apps.Momo.remote : val)
                    return MomoChoiceItem(value: val, label: label)
                }
            }()

            HStack {
                Text(field.label.displayText)
                    .font(.callout)
                Spacer()
                Picker(L10n.verbatim(""), selection: binding) {
                    if field.optional {
                        Text(isMixin ? L10n.Apps.Momo.doNotOverride : L10n.Common.disable).tag("")
                    }
                    ForEach(options) { opt in
                        Text(opt.label).tag(opt.value)
                    }
                }
                .labelsHidden()
                .frame(maxWidth: 280)
            }
        } else if field.kind == "list" {
            let listItems = currentValue.stringArrayValue
            let listBinding = Binding<String>(
                get: { listItems.joined(separator: ", ") },
                set: { newVal in
                    let parsed = newVal
                        .split(separator: ",")
                        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                        .filter { !$0.isEmpty }
                    var dict = draftSettings[sectionKey] ?? [:]
                    dict[field.key] = .array(parsed.map { .string($0) })
                    draftSettings[sectionKey] = dict
                }
            )
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(field.label.displayText)
                        .font(.callout)
                    Spacer()
                    TextField(L10n.Apps.Momo.commaSeparatedValues, text: listBinding)
                        .textFieldStyle(.roundedBorder)
                        .frame(maxWidth: 320)
                }
                if let hintName = field.hint,
                   let hintChoices = viewModel.momoHints.hints[hintName],
                   !hintChoices.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 4) {
                            ForEach(hintChoices.prefix(12)) { hint in
                                let isSelected = listItems.contains(hint.value)
                                Button(hint.label) {
                                    var updated = listItems
                                    if isSelected {
                                        updated.removeAll { $0 == hint.value }
                                    } else {
                                        updated.append(hint.value)
                                    }
                                    var dict = draftSettings[sectionKey] ?? [:]
                                    dict[field.key] = .array(updated.map { .string($0) })
                                    draftSettings[sectionKey] = dict
                                }
                                .buttonStyle(.bordered)
                                .tint(isSelected ? .accentColor : .secondary)
                                .controlSize(.mini)
                            }
                        }
                    }
                }
            }
        } else if field.kind == "secret" {
            HStack {
                Text(field.label.displayText)
                    .font(.callout)
                Spacer()
                SecureField(field.label.displayText, text: binding)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 280)
            }
        } else {
            HStack {
                Text(field.label.displayText)
                    .font(.callout)
                Spacer()
                TextField(field.optional && isMixin ? L10n.Apps.Momo.doNotOverride : field.label.displayText, text: binding)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 280)
            }
        }
    }

    private func momoRulesCard(ruleKey: String, schema: MomoRuleSchema) -> some View {
        let rules = draftRules[ruleKey] ?? []
        return SectionCardView(
            title: schema.label.displayText,
            systemImage: "list.bullet.rectangle",
            subtitle: L10n.Apps.Momo.rulesMatchedTopBottomClick
        ) {
            VStack(alignment: .leading, spacing: 10) {
                if rules.isEmpty {
                    Text(L10n.Apps.Momo.noAccessControlRulesAdded)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(Array(rules.enumerated()), id: \.element.id) { index, entry in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(L10n.verbatim("#\(index + 1)"))
                                    .font(.callout.weight(.semibold))
                                Spacer()
                                Button {
                                    moveRule(key: ruleKey, id: entry.id, offset: -1)
                                } label: {
                                    Image(systemName: "arrow.up")
                                }
                                .disabled(index == 0)
                                .accessibilityLabel(L10n.Apps.Momo.moveRuleUp(index + 1))

                                Button {
                                    moveRule(key: ruleKey, id: entry.id, offset: 1)
                                } label: {
                                    Image(systemName: "arrow.down")
                                }
                                .disabled(index == rules.count - 1)
                                .accessibilityLabel(L10n.Apps.Momo.moveRuleDown(index + 1))

                                Button(role: .destructive) {
                                    var arr = draftRules[ruleKey] ?? []
                                    arr.removeAll { $0.id == entry.id }
                                    draftRules[ruleKey] = arr
                                } label: {
                                    Image(systemName: "trash")
                                }
                                .accessibilityLabel(L10n.Apps.Momo.deleteRule(index + 1))
                            }

                            ForEach(schema.fields) { field in
                                momoRuleFieldRow(ruleKey: ruleKey, ruleID: entry.id, field: field, rule: entry.fields)
                            }
                        }
                        .padding(12)
                        .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 8))
                    }
                }

                Button(L10n.Common.addRule) {
                    var newRule: [String: M3cJSONValue] = [
                        "id": .string(""),
                        "enabled": .string("1"),
                        "dns": .string("0"),
                        "proxy": .string("0")
                    ]
                    for field in schema.fields where field.kind == "list" {
                        newRule[field.key] = .array([])
                    }
                    var arr = draftRules[ruleKey] ?? []
                    arr.append(EditableMomoRule(fields: newRule))
                    draftRules[ruleKey] = arr
                }
                .buttonStyle(.bordered)
            }
        }
    }

    @ViewBuilder
    private func momoRuleFieldRow(
        ruleKey: String,
        ruleID: UUID,
        field: MomoSchemaField,
        rule: [String: M3cJSONValue]
    ) -> some View {
        let value = rule[field.key] ?? .null
        if field.kind == "flag" {
            Toggle(field.label.displayText, isOn: Binding(
                get: { value.stringValue == "1" || value.boolValue == true },
                set: { newVal in
                    var arr = draftRules[ruleKey] ?? []
                    guard let idx = arr.firstIndex(where: { $0.id == ruleID }) else { return }
                    arr[idx].fields[field.key] = .string(newVal ? "1" : "0")
                    draftRules[ruleKey] = arr
                }
            ))
        } else if field.kind == "list" {
            HStack {
                Text(field.label.displayText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                TextField(
                    L10n.Apps.Momo.commaSeparated,
                    text: Binding(
                        get: { value.stringArrayValue.joined(separator: ", ") },
                        set: { newVal in
                            let items = newVal
                                .split(separator: ",")
                                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                                .filter { !$0.isEmpty }
                            var arr = draftRules[ruleKey] ?? []
                            guard let idx = arr.firstIndex(where: { $0.id == ruleID }) else { return }
                            arr[idx].fields[field.key] = .array(items.map { .string($0) })
                            draftRules[ruleKey] = arr
                        }
                    )
                )
                .textFieldStyle(.roundedBorder)
                .frame(maxWidth: 320)
            }
        } else {
            HStack {
                Text(field.label.displayText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                TextField(
                    field.label.displayText,
                    text: Binding(
                        get: { value.stringValue },
                        set: { newVal in
                            var arr = draftRules[ruleKey] ?? []
                            guard let idx = arr.firstIndex(where: { $0.id == ruleID }) else { return }
                            arr[idx].fields[field.key] = .string(newVal)
                            draftRules[ruleKey] = arr
                        }
                    )
                )
                .textFieldStyle(.roundedBorder)
                .frame(maxWidth: 320)
            }
        }
    }

    private var subscriptionsTabContent: some View {
        let activeProfile = viewModel.momoConfig.settings["config"]?["profile"]?.stringValue ?? ""
        return SectionCardView(
            title: L10n.Apps.Momo.subscriptionManagement,
            systemImage: "link",
            subtitle: L10n.Apps.Momo.manageRemoteProxyNodeSubscriptions
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Button {
                        editingSubscription = MomoSubscriptionItem()
                    } label: {
                        Label(L10n.Apps.Momo.addSubscription, systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)
                    Spacer()
                }

                if viewModel.momoConfig.subscriptions.isEmpty {
                    EmptyInlineStateView(
                        title: L10n.Apps.Momo.noSubscriptionsYet,
                        systemImage: "link",
                        description: L10n.Apps.Momo.clickAddSubscriptionAboveImport
                    )
                } else {
                    ForEach(Array(viewModel.momoConfig.subscriptions.enumerated()), id: \.element.id) { index, sub in
                        let isActive = activeProfile == "subscription:\(sub.id)"
                        VStack(alignment: .leading, spacing: 8) {
                            FlowLayout(spacing: 8, lineSpacing: 6) {
                                Text(sub.name.isEmpty ? sub.id : sub.name)
                                    .font(.callout.weight(.semibold))
                                if isActive {
                                    StatusBadgeView(text: L10n.Apps.Momo.inUse, tone: .positive)
                                }
                                StatusBadgeView(text: sub.prefer == "local" ? L10n.Apps.Momo.localPriority : L10n.Apps.Momo.remoteFirst, tone: .neutral)
                                if !sub.url.isEmpty {
                                    CopyIconButton(text: sub.url, help: L10n.Apps.Momo.copySubscriptionUrl, toastManager: appViewModel.toastManager)
                                }
                            }

                            HStack(spacing: 8) {
                                FlowLayout(spacing: 14, lineSpacing: 4) {
                                    Text(L10n.Apps.Momo.used(sub.used ?? "—"))
                                    Text(L10n.Apps.Momo.total(sub.total ?? "—"))
                                    Text(L10n.Apps.Momo.expires(sub.expire ?? "—"))
                                    Text(L10n.Apps.Momo.lastUpdated(sub.update ?? "—"))
                                }
                                .font(.caption)
                                .monospacedDigit()
                                .foregroundStyle(.secondary)

                                Spacer()

                                Button {
                                    reorderSubscription(at: index, offset: -1)
                                } label: {
                                    Image(systemName: "arrow.up")
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .help(L10n.Apps.Momo.moveSubscriptionUp)
                                .accessibilityLabel(L10n.Apps.Momo.moveSubscriptionUp)
                                .disabled(index == 0 || viewModel.isBusyMomo)

                                Button {
                                    reorderSubscription(at: index, offset: 1)
                                } label: {
                                    Image(systemName: "arrow.down")
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .help(L10n.Apps.Momo.moveSubscriptionDown)
                                .accessibilityLabel(L10n.Apps.Momo.moveSubscriptionDown)
                                .disabled(index == viewModel.momoConfig.subscriptions.count - 1 || viewModel.isBusyMomo)

                                Button(L10n.Common.update) {
                                    Task { await viewModel.updateMomoSubscription(id: sub.id) }
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .disabled(viewModel.isBusyMomo)

                                Button(L10n.Common.edit) {
                                    editingSubscription = sub
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .disabled(viewModel.isBusyMomo)

                                Button(L10n.Common.delete, role: .destructive) {
                                    deleteSubscriptionTarget = sub
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .disabled(viewModel.isBusyMomo || isActive)
                            }
                        }
                        .padding(12)
                        .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 8))
                    }
                }
            }
        }
    }

    private var filesTabContent: some View {
        let profileChoices = viewModel.momoConfig.profiles + [
            MomoProfileOption(value: "runtime", label: L10n.Apps.Momo.startupConfigReadOnlyAuto)
        ]
        let isLocalFile = selectedProfileRef.hasPrefix("file:")
        let isSubscription = selectedProfileRef.hasPrefix("subscription:")
        let targetSource: String = {
            if isSubscription || selectedProfileRef == "runtime" {
                return selectedProfileRef
            }
            let trimmed = profileFilename.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? "" : "file:\(trimmed)"
        }()

        return SectionCardView(
            title: L10n.Apps.Momo.configFileEditor,
            systemImage: "doc.text",
            subtitle: L10n.Apps.Momo.viewImportDownloadSaveLocal
        ) {
            VStack(alignment: .leading, spacing: 12) {
                FlowLayout(spacing: 10, lineSpacing: 8) {
                    Picker(L10n.Apps.Momo.selectProfile, selection: $selectedProfileRef) {
                        Text(L10n.Apps.Momo.selectAProfile).tag("")
                        ForEach(profileChoices) { option in
                            Text(option.label).tag(option.value)
                        }
                    }
                    .frame(minWidth: 200, maxWidth: 280)
                    .onChange(of: selectedProfileRef) { _, newValue in
                        guard !newValue.isEmpty else { return }
                        Task {
                            await viewModel.loadMomoProfile(source: newValue)
                            profileText = viewModel.momoProfileText
                            profileFilename = Self.localFileName(from: newValue) ?? ""
                        }
                    }

                    Button(L10n.Apps.Momo.load) {
                        Task {
                            await viewModel.loadMomoProfile(source: targetSource)
                            profileText = viewModel.momoProfileText
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(targetSource.isEmpty || viewModel.isBusyMomo)

                    Button(L10n.Apps.Momo.newFile) {
                        selectedProfileRef = ""
                        profileFilename = "profile.json"
                        profileText = "{\n  \"log\": { \"level\": \"info\" },\n  \"inbounds\": [],\n  \"outbounds\": []\n}\n"
                    }
                    .buttonStyle(.bordered)

                    Button(L10n.Apps.Momo.importJson) {
                        showImportImporter = true
                    }
                    .buttonStyle(.bordered)

                    Button(L10n.Apps.Momo.downloadFile) {
                        downloadCurrentProfile(targetSource: targetSource)
                    }
                    .buttonStyle(.bordered)
                    .disabled(profileText.isEmpty || viewModel.isBusyMomo)

                    if let localName = Self.localFileName(from: selectedProfileRef) {
                        Button(L10n.Common.rename) {
                            renameSourceName = localName
                            renameTargetName = localName
                            showRenameDialog = true
                        }
                        .buttonStyle(.bordered)

                        Button(L10n.Common.delete, role: .destructive) {
                            deleteProfileFilename = localName
                            showDeleteProfileConfirm = true
                        }
                        .buttonStyle(.bordered)
                        .disabled(selectedProfileRef == viewModel.momoConfig.settings["config"]?["profile"]?.stringValue)
                    }
                }

                if isSubscription {
                    Toggle(L10n.Apps.Momo.preferLocalChangesPreventRemote, isOn: $preferLocal)
                } else if !isLocalFile && selectedProfileRef != "runtime" {
                    HStack {
                        Text(L10n.Apps.Momo.filenameJson)
                            .font(.callout)
                        TextField(L10n.verbatim("profile.json"), text: $profileFilename)
                            .textFieldStyle(.roundedBorder)
                            .frame(maxWidth: 260)
                    }
                }

                if selectedProfileRef == "runtime" {
                    LogTextView(
                        text: profileText.isEmpty ? L10n.Apps.Momo.noRuntimeConfigurationAvailable : profileText,
                        wrapLines: true,
                        scrollToBottomOnChange: false
                    )
                    .frame(minHeight: 300, maxHeight: 420)
                    .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(Color.primary.opacity(0.12), lineWidth: 1)
                    )
                } else {
                    TextEditor(text: $profileText)
                        .font(.system(.caption, design: .monospaced))
                        .frame(minHeight: 300)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(Color.primary.opacity(0.12), lineWidth: 1)
                        )
                }

                if selectedProfileRef != "runtime" {
                    HStack {
                        Spacer()
                        Button(L10n.Apps.Momo.saveFile) {
                            Task {
                                await viewModel.saveMomoProfile(
                                    source: targetSource,
                                    text: profileText,
                                    preferLocal: preferLocal,
                                    activateAfterSave: false
                                )
                            }
                        }
                        .buttonStyle(.bordered)
                        .disabled(targetSource.isEmpty || profileText.isEmpty || viewModel.isBusyMomo)

                        SaveActionButton(
                            title: L10n.Apps.Momo.saveEnable,
                            savingTitle: L10n.Common.applying,
                            isSaving: viewModel.isBusyMomo,
                            isDisabled: targetSource.isEmpty || profileText.isEmpty
                        ) {
                            await viewModel.saveMomoProfile(
                                source: targetSource,
                                text: profileText,
                                preferLocal: preferLocal,
                                activateAfterSave: true
                            )
                        }
                    }
                }
            }
        }
    }

    private var proxiesTabContent: some View {
        let query = proxySearch.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let visibleGroups = viewModel.momoProxies.groups.compactMap { groupName -> (name: String, node: MomoProxyNode)? in
            guard let node = viewModel.momoProxies.proxies[groupName] else { return nil }
            if query.isEmpty { return (groupName, node) }
            let matchGroup = groupName.lowercased().contains(query)
            let matchChild = node.all.contains { $0.lowercased().contains(query) }
            return (matchGroup || matchChild) ? (groupName, node) : nil
        }

        return SectionCardView(
            title: L10n.Apps.Momo.proxyNodesPolicySwitching,
            systemImage: "arrow.triangle.branch",
            subtitle: L10n.Apps.Momo.changesTakeEffectImmediatelySync
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    TextField(L10n.Apps.Momo.searchProxyGroupsOrNodes, text: $proxySearch)
                        .textFieldStyle(.roundedBorder)

                    if !viewModel.momoProxies.modes.isEmpty {
                        Picker(L10n.Apps.Momo.operatingMode, selection: Binding(
                            get: { viewModel.momoProxies.mode },
                            set: { newMode in
                                Task { await viewModel.setMomoClashMode(newMode) }
                            }
                        )) {
                            ForEach(viewModel.momoProxies.modes, id: \.self) { mode in
                                Text(mode).tag(mode)
                            }
                        }
                        .frame(maxWidth: 180)
                    }

                    Button(L10n.Apps.Momo.refreshProxies) {
                        viewModel.momoProxyDelays.removeAll()
                        Task { await viewModel.loadMomoProxies() }
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isLoadingMomoProxies)
                }

                if visibleGroups.isEmpty {
                    Text(L10n.Apps.Momo.noMatchingProxyGroups)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 12)
                } else {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        ForEach(visibleGroups, id: \.name) { item in
                            let isSelector = item.node.type == "Selector"
                            let filteredNodes = item.node.all.filter { nodeName in
                                query.isEmpty || item.name.lowercased().contains(query) || nodeName.lowercased().contains(query)
                            }
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Text(item.name)
                                        .font(.callout.weight(.semibold))
                                    StatusBadgeView(text: item.node.type ?? "Group", tone: .neutral)
                                    if let current = item.node.now, !current.isEmpty {
                                        Text(L10n.Apps.Momo.current(current))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Button {
                                        Task {
                                            await viewModel.testMomoProxyGroup(
                                                groupName: item.name,
                                                nodes: item.node.all
                                            )
                                        }
                                    } label: {
                                        Label(
                                            viewModel.momoTestingGroup == item.name ? L10n.Apps.Momo.testingSpeed : L10n.Apps.Momo.testGroupSpeed,
                                            systemImage: "bolt.fill"
                                        )
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                    .disabled(viewModel.momoTestingGroup == item.name || viewModel.isBusyMomo)
                                }

                                LazyVGrid(
                                    columns: Self.proxyGridColumns,
                                    spacing: 8
                                ) {
                                    ForEach(filteredNodes, id: \.self) { nodeName in
                                        MomoProxyNodeCardView(
                                            groupName: item.name,
                                            nodeName: nodeName,
                                            isSelector: isSelector,
                                            isSelected: item.node.now == nodeName,
                                            viewModel: viewModel
                                        )
                                    }
                                }
                            }
                            .padding(12)
                            .background(Color.primary.opacity(0.02), in: RoundedRectangle(cornerRadius: 8))
                        }
                    }
                }
            }
        }
    }

    private var logsViewerCard: some View {
        let filteredLog = (logSearch.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !logErrorsOnly)
            ? viewModel.momoLogText
            : cachedFilteredMomoLog

        return SectionCardView(
            title: L10n.Apps.Momo.momoLog,
            systemImage: "doc.plaintext",
            subtitle: L10n.Apps.Momo.viewAppKernelLogsClear,
            headerAccessory: {
                CopyIconButton(text: filteredLog, help: L10n.Common.copyCurrentLogs, toastManager: appViewModel.toastManager)
            }
        ) {
            VStack(alignment: .leading, spacing: 12) {
                FlowLayout(spacing: 10, lineSpacing: 8) {
                    Picker(L10n.Apps.Momo.logType, selection: $logKind) {
                        Text(L10n.Apps.Momo.appLogs).tag("app")
                        Text(L10n.Common.kernelLog).tag("core")
                    }
                    .labelsHidden()
                    .frame(width: 140)
                    .onChange(of: logKind) { _, newKind in
                        Task { await viewModel.loadMomoLog(kind: newKind) }
                    }

                    TextField(L10n.Apps.Momo.filterKeywords, text: $logSearch)
                        .textFieldStyle(.roundedBorder)
                        .frame(minWidth: 160, maxWidth: 260)

                    Toggle(L10n.Apps.errorsWarningsOnly, isOn: $logErrorsOnly)

                    Button(L10n.Common.refresh) {
                        Task { await viewModel.loadMomoLog(kind: logKind) }
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isBusyMomo)

                    Button(L10n.Common.clear, role: .destructive) {
                        showConfirmClearMomoLog = true
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isBusyMomo)

                    Button(L10n.Apps.Momo.downloadFullLog) {
                        Task {
                            do {
                                let data = try await viewModel.prepareAndDownloadMomoFile(
                                    filename: "momo-\(logKind).log",
                                    text: viewModel.momoLogText
                                )
                                saveDataWithPanel(data: data, defaultName: "momo-\(logKind).log")
                            } catch {
                                appViewModel.toastManager.showError(L10n.Common.failedToExportLogs(error.localizedDescription))
                            }
                        }
                    }
                    .buttonStyle(.bordered)

                    Button(L10n.Apps.Momo.debugReport) {
                        Task {
                            do {
                                let data = try await viewModel.generateMomoDebugReport()
                                saveDataWithPanel(data: data, defaultName: "momo-debug.log")
                            } catch {
                                appViewModel.toastManager.showError(L10n.Apps.Momo.failedToGenerateDebugReport(error.localizedDescription))
                            }
                        }
                    }
                    .buttonStyle(.borderedProminent)
                }

                LogTextView(
                    text: filteredLog.isEmpty ? L10n.Apps.noLogEntries : filteredLog,
                    wrapLines: true,
                    scrollToBottomOnChange: false
                )
                .frame(minHeight: 240, maxHeight: 380)
                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
            }
        }
    }

    private func syncDraftFromLoadedConfig() {
        draftSettings = viewModel.momoConfig.settings
        draftRules = viewModel.momoConfig.rules.mapValues { list in
            list.map { EditableMomoRule(fields: $0) }
        }
    }

    private func moveRule(key: String, id: UUID, offset: Int) {
        var arr = draftRules[key] ?? []
        guard let index = arr.firstIndex(where: { $0.id == id }) else { return }
        let dest = index + offset
        guard arr.indices.contains(dest) else { return }
        let item = arr.remove(at: index)
        arr.insert(item, at: dest)
        draftRules[key] = arr
    }

    private func reorderSubscription(at index: Int, offset: Int) {
        var subs = viewModel.momoConfig.subscriptions
        let dest = index + offset
        guard subs.indices.contains(index), subs.indices.contains(dest) else { return }
        let item = subs.remove(at: index)
        subs.insert(item, at: dest)
        Task { await viewModel.reorderMomoSubscriptions(ids: subs.map(\.id)) }
    }

    private func handleImportedProfile(_ result: Result<[URL], Error>) {
        guard case let .success(urls) = result, let fileURL = urls.first else { return }
        let scoped = fileURL.startAccessingSecurityScopedResource()
        defer {
            if scoped { fileURL.stopAccessingSecurityScopedResource() }
        }
        do {
            let content = try String(contentsOf: fileURL, encoding: .utf8)
            selectedProfileRef = ""
            profileFilename = fileURL.lastPathComponent
            profileText = content
        } catch {
            appViewModel.toastManager.showError(L10n.Common.failedToReadLocalFile(error.localizedDescription))
        }
    }

    private func downloadCurrentProfile(targetSource: String) {
        let filename: String
        if !profileFilename.isEmpty {
            filename = profileFilename
        } else if targetSource == "runtime" {
            filename = "startup.json"
        } else {
            filename = targetSource.replacingOccurrences(of: ":", with: "-") + ".json"
        }
        Task {
            do {
                let data = try await viewModel.prepareAndDownloadMomoFile(
                    filename: filename,
                    text: profileText
                )
                saveDataWithPanel(data: data, defaultName: filename)
            } catch {
                appViewModel.toastManager.showError(L10n.Apps.Momo.failedToDownloadConfigFile(error.localizedDescription))
            }
        }
    }

    private func saveDataWithPanel(data: Data, defaultName: String) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = defaultName
        let handleResult: (NSApplication.ModalResponse) -> Void = { response in
            guard response == .OK, let dest = panel.url else { return }
            do {
                try data.write(to: dest)
                appViewModel.toastManager.showSuccess(L10n.Apps.Momo.savedTo(dest.lastPathComponent))
            } catch {
                appViewModel.toastManager.showError(L10n.Apps.Momo.failedToSaveFile(error.localizedDescription))
            }
        }
        if let window = NSApp.keyWindow {
            panel.beginSheetModal(for: window, completionHandler: handleResult)
        } else {
            panel.begin(completionHandler: handleResult)
        }
    }
}

private struct MomoSubscriptionEditorSheet: View {
    @State private var item: MomoSubscriptionItem
    let isBusy: Bool
    let onSave: @MainActor (MomoSubscriptionItem) async -> Void
    let onCancel: () -> Void

    init(
        initial: MomoSubscriptionItem,
        isBusy: Bool,
        onSave: @escaping @MainActor (MomoSubscriptionItem) async -> Void,
        onCancel: @escaping () -> Void
    ) {
        self._item = State(initialValue: initial)
        self.isBusy = isBusy
        self.onSave = onSave
        self.onCancel = onCancel
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(item.id.isEmpty ? L10n.Apps.Momo.addSubscription : L10n.Apps.Momo.editSubscription)
                .font(.headline)
            Divider()

            ScrollView {
                Form {
                    TextField(L10n.Apps.Momo.subscriptionName, text: $item.name, prompt: Text(L10n.Apps.Momo.eGPrimaryNodeSubscription))
                    TextField(L10n.Apps.Momo.subscriptionUrl, text: $item.url, prompt: Text(L10n.verbatim("https://...")))
                        .font(.system(.body, design: .monospaced))
                    TextField(
                        L10n.Apps.Momo.trafficInfoUrlOptional,
                        text: Binding(
                            get: { item.infoURL ?? "" },
                            set: { item.infoURL = $0 }
                        ),
                        prompt: Text(L10n.verbatim("https://..."))
                    )
                    .font(.system(.body, design: .monospaced))
                    TextField(
                        L10n.verbatim("User Agent"),
                        text: Binding(
                            get: { item.userAgent ?? "sing-box" },
                            set: { item.userAgent = $0 }
                        )
                    )

                    Picker(
                        L10n.Apps.Momo.profilePriority,
                        selection: Binding(
                            get: { item.prefer ?? "remote" },
                            set: { item.prefer = $0 }
                        )
                    ) {
                        Text(L10n.Apps.Momo.remoteFirst).tag("remote")
                        Text(L10n.Apps.Momo.localPriority).tag("local")
                    }
                }
                .formStyle(.grouped)
                .scrollDisabled(true)
            }

            HStack {
                Spacer()
                Button(L10n.Common.cancel, action: onCancel)
                    .buttonStyle(.bordered)
                    .keyboardShortcut(.cancelAction)
                SaveActionButton(
                    title: L10n.Common.save,
                    savingTitle: L10n.Apps.Momo.saving,
                    isSaving: isBusy,
                    isDisabled: item.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        || item.url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ) {
                    await onSave(item)
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(minWidth: 480, minHeight: 340)
    }
}


private struct MomoProxyNodeCardView: View {
    let groupName: String
    let nodeName: String
    let isSelector: Bool
    let isSelected: Bool
    let viewModel: ApplicationsM3cViewModel

    var body: some View {
        let nodeMeta = viewModel.momoProxies.proxies[nodeName]
        let delay = viewModel.momoProxyDelays[nodeName] ?? nodeMeta?.delay
        let isTesting = viewModel.momoProxyTesting.contains(nodeName)

        VStack(alignment: .leading, spacing: 4) {
            Button {
                if isSelector && !isSelected {
                    Task {
                        await viewModel.selectMomoProxy(group: groupName, name: nodeName)
                    }
                }
            } label: {
                Text((isSelected ? "✓ " : "") + nodeName)
                    .font(.caption.weight(isSelected ? .semibold : .regular))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .disabled(!isSelector || isSelected || viewModel.isBusyMomo)

            HStack {
                Text(nodeMeta?.type ?? "—")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    Task { await viewModel.testMomoProxy(name: nodeName) }
                } label: {
                    if isTesting {
                        Text(L10n.Apps.Momo.testingSpeed)
                            .font(.caption2)
                    } else if let delay {
                        Text(delay > 0 ? "\(delay) ms" : L10n.Apps.Momo.timeout)
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(delay == 0 ? .red : (delay < 300 ? .green : .orange))
                    } else {
                        Text(L10n.Apps.Momo.notTested)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .buttonStyle(.plain)
                .disabled(isTesting || viewModel.isBusyMomo)
            }
        }
        .padding(8)
        .background(
            isSelected ? Color.accentColor.opacity(0.12) : Color.primary.opacity(0.03),
            in: RoundedRectangle(cornerRadius: 6)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(
                    isSelected ? Color.accentColor : Color.primary.opacity(0.1),
                    lineWidth: 1
                )
        )
    }
}
