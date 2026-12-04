import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct SDK4PluginView: View {
    let entry: UIMenuEntry
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: ApplicationsM3cViewModel

    var body: some View {
        switch entry.view {
        case "momo":
            MomoPluginView(entry: entry, appViewModel: appViewModel, viewModel: viewModel)
        case "avahi-daemon":
            AvahiDaemonPluginView(entry: entry, appViewModel: appViewModel, viewModel: viewModel)
        case "udp-discovery-relay":
            UDPDiscoveryRelayPluginView(entry: entry, appViewModel: appViewModel, viewModel: viewModel)
        default:
            GenericSDK4PluginView(entry: entry, appViewModel: appViewModel, viewModel: viewModel)
                .id(entry.view)
        }
    }
}

// MARK: - 1. Momo Native Plugin View (`momo.*`)

private struct MomoPluginView: View {
    let entry: UIMenuEntry
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: ApplicationsM3cViewModel

    @State private var activeTab: String = "general"
    @State private var draftSettings: [String: [String: M3cJSONValue]] = [:]
    @State private var draftRules: [String: [[String: M3cJSONValue]]] = [:]

    // Subscriptions editor
    @State private var editingSubscription: MomoSubscriptionItem?
    @State private var deleteSubscriptionTarget: MomoSubscriptionItem?

    // Profiles editor
    @State private var selectedProfileRef: String = ""
    @State private var profileFilename: String = ""
    @State private var profileText: String = ""
    @State private var preferLocal: Bool = true
    @State private var renameTargetName: String = ""
    @State private var showRenameDialog: Bool = false
    @State private var showDeleteProfileConfirm: Bool = false
    @State private var showImportImporter: Bool = false

    // Proxies
    @State private var proxySearch: String = ""

    // Logs
    @State private var logKind: String = "app"
    @State private var logSearch: String = ""
    @State private var logErrorsOnly: Bool = false
    @State private var showConfirmClearMomoLog: Bool = false

    private var reloadTrigger: AppsM3cReloadTrigger {
        AppsM3cReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var availableTabs: [(id: String, shortTitle: String, title: String)] {
        var tabs: [(String, String, String)] = [
            ("general", "基本", "基本设置"),
            ("proxy", "代理", "代理设置"),
            ("mixin", "覆写", "覆写设置"),
            ("subscriptions", "订阅", "订阅管理"),
            ("files", "配置", "配置文件"),
            ("logs", "日志", "日志")
        ]
        if viewModel.momoStatus.clashAPI {
            tabs.append(("proxies", "节点", "代理切换"))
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

    private var hasUnsavedConfigChanges: Bool {
        draftSettings != viewModel.momoConfig.settings || draftRules != viewModel.momoConfig.rules
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingMomo && !viewModel.hasLoadedMomo,
            errorMessage: viewModel.hasLoadedMomo ? nil : viewModel.momoErrorMessage,
            loadingMessage: "正在加载 Momo 配置...",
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
                    Picker("模块切换", selection: tabSelectionBinding) {
                        ForEach(availableTabs, id: \.id) { tab in
                            Text(tab.shortTitle).tag(tab.id)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .fixedSize()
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
        .onChange(of: viewModel.momoConfig) { _, _ in
            if !hasUnsavedConfigChanges {
                syncDraftFromLoadedConfig()
            }
        }
        .onDisappear {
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
            "确定删除该订阅？",
            isPresented: Binding(
                get: { deleteSubscriptionTarget != nil },
                set: { if !$0 { deleteSubscriptionTarget = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("删除订阅", role: .destructive) {
                if let target = deleteSubscriptionTarget {
                    deleteSubscriptionTarget = nil
                    Task { await viewModel.deleteMomoSubscription(id: target.id) }
                }
            }
            Button("取消", role: .cancel) {
                deleteSubscriptionTarget = nil
            }
        }
        .alert("重命名本地配置文件", isPresented: $showRenameDialog) {
            TextField("新文件名 (如 profile.json)", text: $renameTargetName)
            Button("重命名") {
                let oldName = String(selectedProfileRef.dropFirst("file:".count))
                let targetNew = renameTargetName
                Task {
                    if let newSource = await viewModel.renameMomoProfile(oldName: oldName, newName: targetNew) {
                        selectedProfileRef = newSource
                        profileFilename = targetNew
                    }
                }
            }
            Button("取消", role: .cancel) {}
        }
        .confirmationDialog(
            "确定删除本地配置文件？",
            isPresented: $showDeleteProfileConfirm,
            titleVisibility: .visible
        ) {
            Button("删除文件", role: .destructive) {
                let name = String(selectedProfileRef.dropFirst("file:".count))
                Task {
                    if await viewModel.deleteMomoProfile(name: name) {
                        selectedProfileRef = ""
                        profileFilename = ""
                        profileText = ""
                    }
                }
            }
            Button("取消", role: .cancel) {}
        }
        .fileImporter(
            isPresented: $showImportImporter,
            allowedContentTypes: [.json, .plainText],
            allowsMultipleSelection: false
        ) { result in
            handleImportedProfile(result)
        }
        .confirmationDialog("确认清空 Momo 日志？", isPresented: $showConfirmClearMomoLog, titleVisibility: .visible) {
            Button("清空日志", role: .destructive) {
                Task { await viewModel.clearMomoLog(kind: logKind) }
            }
            Button("取消", role: .cancel) {}
        }
    }

    private var statusHeaderCard: some View {
        let st = viewModel.momoStatus
        let ver = viewModel.momoConfig.version
        return SectionCardView(
            title: "Momo (sing-box) 服务状态",
            systemImage: "puzzlepiece",
            subtitle: "右上角启用开关立即生效；其他配置修改后请点击“保存并应用”",
            headerAccessory: {
                Toggle("启用 Momo", isOn: Binding(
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
                        text: st.running ? "运行中" : (st.enabled ? "已启用，未运行" : "已停止"),
                        tone: st.running ? .positive : (st.enabled ? .warning : .neutral),
                        systemImage: st.running ? "checkmark.circle.fill" : "pause.circle"
                    )
                    Text("Momo \(ver?.app ?? "—") · sing-box \(ver?.core ?? "—") · UI \(st.uiVersion ?? ver?.ui ?? "—")")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                }

                Divider()

                FlowLayout(spacing: 10, lineSpacing: 8) {
                    Button("重启服务") {
                        Task { await viewModel.performMomoServiceAction("restart") }
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isBusyMomo || !st.enabled)

                    Button("重载配置") {
                        Task { await viewModel.performMomoServiceAction("reload") }
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isBusyMomo || !st.running)

                    Button("打开控制面板") {
                        Task {
                            let host = appViewModel.host
                            if let url = await viewModel.fetchMomoDashboardURL(routerHost: host) {
                                NSWorkspace.shared.open(url)
                            }
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(viewModel.isBusyMomo || !st.running)

                    Button("更新面板") {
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
                        StatusBadgeView(text: "有未保存修改", tone: .warning)
                        Button("撤销修改") {
                            syncDraftFromLoadedConfig()
                        }
                        .buttonStyle(.bordered)
                    } else {
                        StatusBadgeView(text: "配置已同步", tone: .positive)
                    }

                    Spacer()

                    Button("仅保存") {
                        Task {
                            await viewModel.saveMomoConfig(
                                settings: draftSettings,
                                rules: draftRules,
                                apply: false
                            )
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isBusyMomo || !hasUnsavedConfigChanges)

                    SaveActionButton(
                        title: "保存并应用",
                        savingTitle: "正在应用...",
                        isSaving: viewModel.isBusyMomo,
                        isDisabled: false
                    ) {
                        await viewModel.saveMomoConfig(
                            settings: draftSettings,
                            rules: draftRules,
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
                Picker("", selection: binding) {
                    if field.optional {
                        Text("不覆写 / 默认").tag("")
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
                    return [MomoChoiceItem(value: "0", label: "关闭"), MomoChoiceItem(value: "1", label: "启用")]
                }
                return (field.values ?? []).map { val in
                    let label = val == "local" ? "本地" : (val == "remote" ? "远程" : val)
                    return MomoChoiceItem(value: val, label: label)
                }
            }()

            HStack {
                Text(field.label.displayText)
                    .font(.callout)
                Spacer()
                Picker("", selection: binding) {
                    if field.optional {
                        Text(isMixin ? "不覆写" : "禁用").tag("")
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
                    TextField("逗号分隔多项", text: listBinding)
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
                TextField(field.optional && isMixin ? "不覆写" : field.label.displayText, text: binding)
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
            subtitle: "规则按从上到下顺序匹配，修改后请点击“保存并应用”"
        ) {
            VStack(alignment: .leading, spacing: 10) {
                if rules.isEmpty {
                    Text("暂未添加访问控制规则")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(Array(rules.enumerated()), id: \.offset) { index, rule in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("#\(index + 1)")
                                    .font(.callout.weight(.semibold))
                                Spacer()
                                Button {
                                    moveRule(key: ruleKey, index: index, offset: -1)
                                } label: {
                                    Image(systemName: "arrow.up")
                                }
                                .disabled(index == 0)

                                Button {
                                    moveRule(key: ruleKey, index: index, offset: 1)
                                } label: {
                                    Image(systemName: "arrow.down")
                                }
                                .disabled(index == rules.count - 1)

                                Button(role: .destructive) {
                                    var arr = draftRules[ruleKey] ?? []
                                    arr.remove(at: index)
                                    draftRules[ruleKey] = arr
                                } label: {
                                    Image(systemName: "trash")
                                }
                            }

                            ForEach(schema.fields) { field in
                                momoRuleFieldRow(ruleKey: ruleKey, index: index, field: field, rule: rule)
                            }
                        }
                        .padding(12)
                        .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 8))
                    }
                }

                Button("添加规则") {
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
                    arr.append(newRule)
                    draftRules[ruleKey] = arr
                }
                .buttonStyle(.bordered)
            }
        }
    }

    @ViewBuilder
    private func momoRuleFieldRow(
        ruleKey: String,
        index: Int,
        field: MomoSchemaField,
        rule: [String: M3cJSONValue]
    ) -> some View {
        let value = rule[field.key] ?? .null
        if field.kind == "flag" {
            Toggle(field.label.displayText, isOn: Binding(
                get: { value.stringValue == "1" || value.boolValue == true },
                set: { newVal in
                    var arr = draftRules[ruleKey] ?? []
                    guard index < arr.count else { return }
                    arr[index][field.key] = .string(newVal ? "1" : "0")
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
                    "逗号分隔",
                    text: Binding(
                        get: { value.stringArrayValue.joined(separator: ", ") },
                        set: { newVal in
                            let items = newVal
                                .split(separator: ",")
                                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                                .filter { !$0.isEmpty }
                            var arr = draftRules[ruleKey] ?? []
                            guard index < arr.count else { return }
                            arr[index][field.key] = .array(items.map { .string($0) })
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
                            guard index < arr.count else { return }
                            arr[index][field.key] = .string(newVal)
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
            title: "订阅管理",
            systemImage: "link",
            subtitle: "管理远程代理节点订阅，支持更新、优先级设置与排序"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Button {
                        editingSubscription = MomoSubscriptionItem()
                    } label: {
                        Label("添加订阅", systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)
                    Spacer()
                }

                if viewModel.momoConfig.subscriptions.isEmpty {
                    EmptyInlineStateView(
                        title: "还没有订阅",
                        systemImage: "link",
                        description: "点击上方“添加订阅”导入节点配置。"
                    )
                } else {
                    ForEach(Array(viewModel.momoConfig.subscriptions.enumerated()), id: \.element.id) { index, sub in
                        let isActive = activeProfile == "subscription:\(sub.id)"
                        VStack(alignment: .leading, spacing: 8) {
                            FlowLayout(spacing: 8, lineSpacing: 6) {
                                Text(sub.name.isEmpty ? sub.id : sub.name)
                                    .font(.callout.weight(.semibold))
                                if isActive {
                                    StatusBadgeView(text: "使用中", tone: .positive)
                                }
                                StatusBadgeView(text: sub.prefer == "local" ? "本地优先" : "远程优先", tone: .neutral)
                                if !sub.url.isEmpty {
                                    CopyIconButton(text: sub.url, help: "复制订阅地址", toastManager: appViewModel.toastManager)
                                }
                            }

                            HStack(spacing: 8) {
                                FlowLayout(spacing: 14, lineSpacing: 4) {
                                    Text("已用: \(sub.used ?? "—")")
                                    Text("总量: \(sub.total ?? "—")")
                                    Text("到期: \(sub.expire ?? "—")")
                                    Text("上次更新: \(sub.update ?? "—")")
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
                                .help("上移订阅")
                                .disabled(index == 0 || viewModel.isBusyMomo)

                                Button {
                                    reorderSubscription(at: index, offset: 1)
                                } label: {
                                    Image(systemName: "arrow.down")
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .help("下移订阅")
                                .disabled(index == viewModel.momoConfig.subscriptions.count - 1 || viewModel.isBusyMomo)

                                Button("更新") {
                                    Task { await viewModel.updateMomoSubscription(id: sub.id) }
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .disabled(viewModel.isBusyMomo)

                                Button("编辑") {
                                    editingSubscription = sub
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .disabled(viewModel.isBusyMomo)

                                Button("删除", role: .destructive) {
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
            MomoProfileOption(value: "runtime", label: "启动配置 (只读/自动生成)")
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
            title: "配置文件编辑器",
            systemImage: "doc.text",
            subtitle: "支持本地文件、订阅配置与启动配置的查看、导入、下载与保存"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                FlowLayout(spacing: 10, lineSpacing: 8) {
                    Picker("选择配置", selection: $selectedProfileRef) {
                        Text("请选择配置").tag("")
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
                            profileFilename = newValue.hasPrefix("file:")
                                ? String(newValue.dropFirst("file:".count))
                                : ""
                        }
                    }

                    Button("读取") {
                        Task {
                            await viewModel.loadMomoProfile(source: targetSource)
                            profileText = viewModel.momoProfileText
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(targetSource.isEmpty || viewModel.isBusyMomo)

                    Button("新建文件") {
                        selectedProfileRef = ""
                        profileFilename = "profile.json"
                        profileText = "{\n  \"log\": { \"level\": \"info\" },\n  \"inbounds\": [],\n  \"outbounds\": []\n}\n"
                    }
                    .buttonStyle(.bordered)

                    Button("导入 JSON") {
                        showImportImporter = true
                    }
                    .buttonStyle(.bordered)

                    Button("下载文件") {
                        downloadCurrentProfile(targetSource: targetSource)
                    }
                    .buttonStyle(.bordered)
                    .disabled(profileText.isEmpty || viewModel.isBusyMomo)

                    if isLocalFile {
                        Button("重命名") {
                            renameTargetName = String(selectedProfileRef.dropFirst("file:".count))
                            showRenameDialog = true
                        }
                        .buttonStyle(.bordered)

                        Button("删除", role: .destructive) {
                            showDeleteProfileConfirm = true
                        }
                        .buttonStyle(.bordered)
                        .disabled(selectedProfileRef == viewModel.momoConfig.settings["config"]?["profile"]?.stringValue)
                    }
                }

                if isSubscription {
                    Toggle("本地修改优先（避免重启被远程订阅覆盖）", isOn: $preferLocal)
                } else if !isLocalFile && selectedProfileRef != "runtime" {
                    HStack {
                        Text("文件名 (.json)")
                            .font(.callout)
                        TextField("profile.json", text: $profileFilename)
                            .textFieldStyle(.roundedBorder)
                            .frame(maxWidth: 260)
                    }
                }

                if selectedProfileRef == "runtime" {
                    ScrollView {
                        Text(profileText.isEmpty ? "暂无运行时配置内容" : profileText)
                            .font(.system(.caption, design: .monospaced))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(10)
                    }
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

                HStack {
                    Spacer()
                    Button("保存文件") {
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
                        title: selectedProfileRef == "runtime" ? "保存并重载" : "保存并启用",
                        savingTitle: "正在应用...",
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
            title: "代理节点与策略切换",
            systemImage: "arrow.triangle.branch",
            subtitle: "切换即时生效并与 Clash 控制面板实时同步"
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    TextField("搜索代理组或节点...", text: $proxySearch)
                        .textFieldStyle(.roundedBorder)

                    if !viewModel.momoProxies.modes.isEmpty {
                        Picker("运行模式", selection: Binding(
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

                    Button("刷新代理") {
                        viewModel.momoProxyDelays.removeAll()
                        Task { await viewModel.loadMomoProxies() }
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isLoadingMomoProxies)
                }

                if visibleGroups.isEmpty {
                    Text("没有匹配的代理组")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 12)
                } else {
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
                                    Text("当前：\(current)")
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
                                        viewModel.momoTestingGroup == item.name ? "测速中..." : "本组测速",
                                        systemImage: "bolt.fill"
                                    )
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .disabled(viewModel.momoTestingGroup == item.name || viewModel.isBusyMomo)
                            }

                            LazyVGrid(
                                columns: [GridItem(.adaptive(minimum: 170), spacing: 8, alignment: .topLeading)],
                                spacing: 8
                            ) {
                                ForEach(filteredNodes, id: \.self) { nodeName in
                                    let isSelected = item.node.now == nodeName
                                    let nodeMeta = viewModel.momoProxies.proxies[nodeName]
                                    let delay = viewModel.momoProxyDelays[nodeName] ?? nodeMeta?.delay
                                    let isTesting = viewModel.momoProxyTesting.contains(nodeName)

                                    VStack(alignment: .leading, spacing: 4) {
                                        Button {
                                            if isSelector && !isSelected {
                                                Task {
                                                    await viewModel.selectMomoProxy(group: item.name, name: nodeName)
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
                                                    Text("测速中...")
                                                        .font(.caption2)
                                                } else if let delay {
                                                    Text(delay > 0 ? "\(delay) ms" : "超时")
                                                        .font(.caption2.monospacedDigit())
                                                        .foregroundStyle(delay == 0 ? .red : (delay < 300 ? .green : .orange))
                                                } else {
                                                    Text("未测速")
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
                        }
                        .padding(12)
                        .background(Color.primary.opacity(0.02), in: RoundedRectangle(cornerRadius: 8))
                    }
                }
            }
        }
    }

    private var logsViewerCard: some View {
        let filteredLog: String = {
            let text = viewModel.momoLogText
            guard !text.isEmpty else { return "" }
            let query = logSearch.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if !logErrorsOnly && query.isEmpty { return text }
            return text
                .components(separatedBy: .newlines)
                .filter { line in
                    if logErrorsOnly && line.range(of: #"error|warn|fail|fatal|panic"#, options: [.regularExpression, .caseInsensitive]) == nil {
                        return false
                    }
                    if !query.isEmpty && !line.lowercased().contains(query) {
                        return false
                    }
                    return true
                }
                .joined(separator: "\n")
        }()

        return SectionCardView(
            title: "Momo 运行日志",
            systemImage: "doc.plaintext",
            subtitle: "查看应用/内核日志、清空日志或生成调试报告",
            headerAccessory: {
                CopyIconButton(text: filteredLog, help: "复制当前日志", toastManager: appViewModel.toastManager)
            }
        ) {
            VStack(alignment: .leading, spacing: 12) {
                FlowLayout(spacing: 10, lineSpacing: 8) {
                    Picker("日志类型", selection: $logKind) {
                        Text("应用日志").tag("app")
                        Text("内核日志").tag("core")
                    }
                    .labelsHidden()
                    .frame(width: 140)
                    .onChange(of: logKind) { _, newKind in
                        Task { await viewModel.loadMomoLog(kind: newKind) }
                    }

                    TextField("过滤关键词...", text: $logSearch)
                        .textFieldStyle(.roundedBorder)
                        .frame(minWidth: 160, maxWidth: 260)

                    Toggle("仅错误/警告", isOn: $logErrorsOnly)

                    Button("刷新") {
                        Task { await viewModel.loadMomoLog(kind: logKind) }
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isBusyMomo)

                    Button("清空", role: .destructive) {
                        showConfirmClearMomoLog = true
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isBusyMomo)

                    Button("下载完整日志") {
                        Task {
                            do {
                                let data = try await viewModel.prepareAndDownloadMomoFile(
                                    filename: "momo-\(logKind).log",
                                    text: viewModel.momoLogText
                                )
                                saveDataWithPanel(data: data, defaultName: "momo-\(logKind).log")
                            } catch {
                                appViewModel.toastManager.showError("导出日志失败：\(error.localizedDescription)")
                            }
                        }
                    }
                    .buttonStyle(.bordered)

                    Button("调试报告") {
                        Task {
                            do {
                                let data = try await viewModel.generateMomoDebugReport()
                                saveDataWithPanel(data: data, defaultName: "momo-debug.log")
                            } catch {
                                appViewModel.toastManager.showError("生成调试报告失败：\(error.localizedDescription)")
                            }
                        }
                    }
                    .buttonStyle(.borderedProminent)
                }

                ScrollView {
                    Text(filteredLog.isEmpty ? "暂无日志记录" : filteredLog)
                        .font(.system(.caption, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                }
                .frame(minHeight: 240, maxHeight: 380)
                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
            }
        }
    }

    private func syncDraftFromLoadedConfig() {
        draftSettings = viewModel.momoConfig.settings
        draftRules = viewModel.momoConfig.rules
    }

    private func moveRule(key: String, index: Int, offset: Int) {
        var arr = draftRules[key] ?? []
        let dest = index + offset
        guard arr.indices.contains(index), arr.indices.contains(dest) else { return }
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
            appViewModel.toastManager.showError("读取本地文件失败：\(error.localizedDescription)")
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
                appViewModel.toastManager.showError("下载配置文件失败：\(error.localizedDescription)")
            }
        }
    }

    private func saveDataWithPanel(data: Data, defaultName: String) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = defaultName
        if panel.runModal() == .OK, let dest = panel.url {
            do {
                try data.write(to: dest)
                appViewModel.toastManager.showSuccess("已保存至 \(dest.lastPathComponent)")
            } catch {
                appViewModel.toastManager.showError("保存文件失败：\(error.localizedDescription)")
            }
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
            Text(item.id.isEmpty ? "添加订阅" : "编辑订阅")
                .font(.headline)
            Divider()

            ScrollView {
                Form {
                    TextField("订阅名称", text: $item.name, prompt: Text("例如：主节点订阅"))
                    TextField("订阅地址", text: $item.url, prompt: Text("https://..."))
                        .font(.system(.body, design: .monospaced))
                    TextField(
                        "流量信息地址（可选）",
                        text: Binding(
                            get: { item.infoURL ?? "" },
                            set: { item.infoURL = $0 }
                        ),
                        prompt: Text("https://...")
                    )
                    .font(.system(.body, design: .monospaced))
                    TextField(
                        "User Agent",
                        text: Binding(
                            get: { item.userAgent ?? "sing-box" },
                            set: { item.userAgent = $0 }
                        )
                    )

                    Picker(
                        "配置优先级",
                        selection: Binding(
                            get: { item.prefer ?? "remote" },
                            set: { item.prefer = $0 }
                        )
                    ) {
                        Text("远程优先").tag("remote")
                        Text("本地优先").tag("local")
                    }
                }
                .formStyle(.grouped)
                .scrollDisabled(true)
            }

            HStack {
                Spacer()
                Button("取消", action: onCancel)
                    .buttonStyle(.bordered)
                    .keyboardShortcut(.cancelAction)
                SaveActionButton(
                    title: "保存",
                    savingTitle: "保存中...",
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

// MARK: - 2. Avahi Daemon Native Plugin View (`avahi-daemon.*`)

private struct AvahiDaemonPluginView: View {
    let entry: UIMenuEntry
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: ApplicationsM3cViewModel

    @State private var activeTab: String = "general"
    @State private var draftSettings: [String: [String: String]] = [:]
    @State private var logSearch: String = ""
    @State private var logErrorsOnly: Bool = false

    private let tabs: [(id: String, shortTitle: String, title: String)] = [
        ("general", "基本", "基本设置"),
        ("publish", "发布", "服务发布"),
        ("reflector", "反射", "mDNS 反射"),
        ("advanced", "高级", "高级设置"),
        ("logs", "日志", "日志")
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
            loadingMessage: "正在加载 Avahi Daemon 配置...",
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
                    Picker("模块切换", selection: tabSelectionBinding) {
                        ForEach(tabs, id: \.id) { tab in
                            Text(tab.shortTitle).tag(tab.id)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .fixedSize()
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
        .onChange(of: viewModel.avahiConfig) { _, newValue in
            if !hasUnsavedChanges {
                draftSettings = newValue.settings
            }
        }
        .onDisappear {
            viewModel.deactivateAvahiView()
        }
    }

    private var statusHeaderCard: some View {
        let st = viewModel.avahiStatus
        return SectionCardView(
            title: "Avahi mDNS / DNS-SD 服务",
            systemImage: "bonjour",
            subtitle: "管理局域网中的 mDNS / DNS-SD 设备发现与服务发布；为避免冲突，建议禁用 umdns"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    StatusBadgeView(
                        text: st.running ? "运行中" : "未运行",
                        tone: st.running ? .positive : .neutral,
                        systemImage: st.running ? "checkmark.circle.fill" : "pause.circle"
                    )
                    Text("Avahi \(st.version ?? "—") · UI \(st.uiVersion ?? "—")")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if let umdns = st.umdns, umdns.installed {
                        let umdnsActive = umdns.running || umdns.enabled
                        StatusBadgeView(
                            text: umdnsActive ? "umdns 运行中（建议禁用）" : "umdns 已禁用",
                            tone: umdnsActive ? .warning : .positive
                        )
                    }
                    Spacer()
                }

                Divider()

                FlowLayout(spacing: 10, lineSpacing: 8) {
                    Toggle("开机启动", isOn: Binding(
                        get: { viewModel.avahiStatus.enabled },
                        set: { newVal in
                            Task { await viewModel.performAvahiServiceAction(newVal ? "enable" : "disable") }
                        }
                    ))
                    .disabled(viewModel.isBusyAvahi)

                    Button("启动") {
                        Task { await viewModel.performAvahiServiceAction("start") }
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isBusyAvahi || st.running)

                    Button("停止") {
                        Task { await viewModel.performAvahiServiceAction("stop") }
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isBusyAvahi || !st.running)

                    Button("重启") {
                        Task { await viewModel.performAvahiServiceAction("restart") }
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isBusyAvahi || !st.running)

                    if let umdns = st.umdns, umdns.installed {
                        let umdnsActive = umdns.running || umdns.enabled
                        Button(umdnsActive ? "禁用 umdns" : "启用 umdns") {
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
                SectionCardView(title: "安全警告", systemImage: "exclamationmark.triangle") {
                    HStack {
                        Text("已启用 mDNS 反射且未限制允许接口，可能会将服务反射到 WAN。建议在“基本设置”中限制允许的接口。")
                            .font(.callout)
                            .foregroundStyle(.orange)
                        Spacer()
                        Button("前往基本设置") {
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
                    subtitle: "选择“默认”或清空文本将由 Avahi 使用系统默认值"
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
                    StatusBadgeView(text: "有未保存的修改", tone: .warning)
                    Button("撤销修改") {
                        draftSettings = viewModel.avahiConfig.settings
                    }
                    .buttonStyle(.bordered)
                } else {
                    StatusBadgeView(text: "配置已同步", tone: .positive)
                }

                Spacer()

                Button("保存") {
                    Task {
                        await viewModel.saveAvahiConfig(settings: draftSettings, apply: false)
                    }
                }
                .buttonStyle(.bordered)
                .disabled(viewModel.isBusyAvahi || !hasUnsavedChanges)

                SaveActionButton(
                    title: "保存并应用",
                    savingTitle: "正在应用...",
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
        let defaultLabel = "默认: \(field.defaultValue?.isEmpty == false ? (field.defaultValue ?? "") : "系统默认")"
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
                    Button("恢复默认") {
                        var dict = draftSettings[sectionKey] ?? [:]
                        dict[field.key] = ""
                        draftSettings[sectionKey] = dict
                    }
                    .buttonStyle(.link)
                    .font(.caption)
                }

                if field.kind == "bool" || field.kind == "enum" {
                    let options = field.values ?? ["yes", "no"]
                    Picker("", selection: binding) {
                        Text(defaultLabel).tag("")
                        ForEach(options, id: \.self) { opt in
                            Text(opt == "yes" ? "是 (yes)" : (opt == "no" ? "否 (no)" : opt)).tag(opt)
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
        let filtered: String = {
            let text = viewModel.avahiLogText
            guard !text.isEmpty else { return "" }
            let q = logSearch.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if !logErrorsOnly && q.isEmpty { return text }
            return text
                .components(separatedBy: .newlines)
                .filter { line in
                    if logErrorsOnly && line.range(of: #"error|warn|fail|denied|conflict"#, options: [.regularExpression, .caseInsensitive]) == nil {
                        return false
                    }
                    if !q.isEmpty && !line.lowercased().contains(q) {
                        return false
                    }
                    return true
                }
                .joined(separator: "\n")
        }()

        return SectionCardView(
            title: "Avahi 系统日志",
            systemImage: "doc.plaintext",
            subtitle: "显示系统日志中最近 200 条包含 avahi 的记录",
            headerAccessory: {
                CopyIconButton(text: filtered, help: "复制日志", toastManager: appViewModel.toastManager)
            }
        ) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    TextField("搜索日志关键词...", text: $logSearch)
                        .textFieldStyle(.roundedBorder)
                    Toggle("仅错误/警告", isOn: $logErrorsOnly)
                    Button {
                        Task { await viewModel.loadAvahiLogs() }
                    } label: {
                        HStack(spacing: 4) {
                            if viewModel.isLoadingAvahiLogs { ProgressView().controlSize(.small) }
                            Text("刷新")
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isLoadingAvahiLogs)
                }

                ScrollView {
                    Text(filtered.isEmpty ? "暂无日志记录" : filtered)
                        .font(.system(.caption, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                }
                .frame(minHeight: 240, maxHeight: 360)
                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
            }
        }
    }
}

// MARK: - 3. UDP Discovery Relay Native Plugin View (`udp-discovery-relay.*`)

private struct UDPDiscoveryRelayPluginView: View {
    let entry: UIMenuEntry
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: ApplicationsM3cViewModel

    @State private var activeTab: String = "dashboard"
    @State private var draftSettings: UDPRelaySettings = UDPRelaySettings()
    @State private var ruleSearch: String = ""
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
            loadingMessage: "正在加载 UDP Discovery Relay...",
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
                    Picker("模块切换", selection: tabSelectionBinding) {
                        Text("概览").tag("dashboard")
                        Text("规则 (\(draftSettings.rules.count))").tag("rules")
                        Text("日志").tag("logs")
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .fixedSize()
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
        .onChange(of: viewModel.udpRelayConfig) { _, newValue in
            if !hasUnsavedChanges {
                draftSettings = newValue.settings
            }
        }
        .onDisappear {
            viewModel.deactivateUDPRelayView()
        }
        .sheet(item: $editingRuleContext) { ctx in
            UDPRelayRuleEditorSheet(
                rule: ctx.rule,
                availableInterfaces: viewModel.udpRelayConfig.interfaces,
                existingRules: draftSettings.rules,
                editingIndex: ctx.index,
                onSave: { updated in
                    if let idx = ctx.index, draftSettings.rules.indices.contains(idx) {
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
            "确认恢复 LocalSend 默认配置？",
            isPresented: $showResetConfirm,
            titleVisibility: .visible
        ) {
            Button("恢复默认", role: .destructive) {
                Task {
                    if await viewModel.resetUDPRelayConfig() {
                        draftSettings = viewModel.udpRelayConfig.settings
                    }
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("这将使用 LocalSend 默认规则替换当前中继规则。")
        }
    }

    private var serviceCard: some View {
        let st = viewModel.udpRelayStatus
        return SectionCardView(
            title: "UDP 发现中继服务",
            systemImage: "arrow.left.arrow.right.circle",
            subtitle: "在已互通的 IPv4 子网之间中继 UDP 发现报文并保留设备源地址（如 LocalSend 跨子网发现）"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    StatusBadgeView(
                        text: st.running ? "运行中" : "已停止",
                        tone: st.running ? .positive : (draftSettings.enabled ? .warning : .neutral),
                        systemImage: st.running ? "checkmark.circle.fill" : "pause.circle"
                    )
                    Text("版本：\(st.version ?? st.metrics?.version ?? "—")")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if let pid = st.metrics?.pid {
                        Text("PID: \(pid)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }

                Divider()

                HStack(spacing: 10) {
                    Toggle("开机启动", isOn: Binding(
                        get: { viewModel.udpRelayStatus.enabled },
                        set: { newVal in
                            Task { await viewModel.performUDPRelayServiceAction(newVal ? "enable" : "disable") }
                        }
                    ))
                    .disabled(viewModel.isBusyUDPRelay)

                    Spacer()

                    Button("启动") {
                        Task { await viewModel.performUDPRelayServiceAction("start") }
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isBusyUDPRelay || st.running)

                    Button("停止") {
                        Task { await viewModel.performUDPRelayServiceAction("stop") }
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isBusyUDPRelay || !st.running)

                    Button("重启") {
                        Task { await viewModel.performUDPRelayServiceAction("restart") }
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
                title: "实时转发指标",
                systemImage: "speedometer",
                subtitle: viewModel.udpRelayStatus.metricsAvailable ? "来自 udp-discovery-relay 守护进程实时统计" : "等待守护进程统计..."
            ) {
                VStack(alignment: .leading, spacing: 12) {
                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: 160), spacing: 10, alignment: .topLeading)],
                        spacing: 10
                    ) {
                        metricCell(title: "接收报文", value: m?.received.map(String.init) ?? "—", tint: .blue)
                        metricCell(title: "转发报文", value: m?.forwarded.map(String.init) ?? "—", tint: .green)
                        metricCell(title: "活跃规则", value: m?.activeRules.map(String.init) ?? "—", tint: .accentColor)
                        metricCell(title: "运行时间", value: m?.formattedUptime ?? "—", tint: .secondary)
                        metricCell(title: "丢弃报文", value: m?.dropped.map(String.init) ?? "—", tint: (m?.dropped ?? 0) > 0 ? .orange : .secondary)
                        metricCell(title: "循环过滤", value: m?.loopFiltered.map(String.init) ?? "—", tint: .secondary)
                        metricCell(title: "内存占用", value: m?.formattedRSS ?? "—", tint: .secondary)
                        metricCell(title: "版本", value: viewModel.udpRelayStatus.version ?? m?.version ?? "—", tint: .secondary)
                    }

                    if let m, !m.interfaces.isEmpty {
                        Divider()
                        KeyValueRow(label: "活跃接口", value: m.interfaces.joined(separator: " · "), monospaced: true)
                    }

                    if let m, !m.recentErrors.isEmpty {
                        Divider()
                        Text("最近错误")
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
                title: "全局中继设置",
                systemImage: "gearshape",
                headerAccessory: {
                    Toggle("启用中继配置", isOn: $draftSettings.enabled)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }
            ) {
                VStack(alignment: .leading, spacing: 12) {
                    Toggle("循环过滤 (Loop Protection)", isOn: $draftSettings.loopProtection)

                    HStack {
                        Text("日志级别")
                            .font(.callout)
                        Spacer()
                        Picker("", selection: $draftSettings.logLevel) {
                            ForEach(["off", "error", "warn", "info", "debug"], id: \.self) { level in
                                Text(level).tag(level)
                            }
                        }
                        .labelsHidden()
                        .frame(maxWidth: 160)
                    }

                    HStack {
                        Text("最大 UDP 载荷 (字节)")
                            .font(.callout)
                        Spacer()
                        TextField("1400", value: $draftSettings.maxPacketSize, format: .number)
                            .textFieldStyle(.roundedBorder)
                            .frame(maxWidth: 160)
                    }

                    HStack {
                        Spacer()
                        Button("恢复 LocalSend 默认配置", role: .destructive) {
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
        let indexedRules = Array(draftSettings.rules.enumerated()).filter { _, rule in
            guard !query.isEmpty else { return true }
            let hay = ([rule.name, "\(rule.port)", rule.multicast] + rule.network + rule.input + rule.output)
                .joined(separator: " ")
                .lowercased()
            return hay.contains(query)
        }

        return SectionCardView(
            title: "中继规则 (\(draftSettings.rules.count) / 32)",
            systemImage: "list.bullet",
            subtitle: "双向规则至少选择 2 个不同逻辑网络；单向规则分别选择输入与输出网络"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    TextField("搜索规则名称、端口或网络...", text: $ruleSearch)
                        .textFieldStyle(.roundedBorder)

                    Button("添加 LocalSend") {
                        editingRuleContext = UDPRelayRuleEditContext(
                            index: nil,
                            rule: UDPRelayRule(
                                id: "r\(Int(Date().timeIntervalSince1970))\(draftSettings.rules.count)",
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

                    Button("添加自定义 UDP") {
                        editingRuleContext = UDPRelayRuleEditContext(
                            index: nil,
                            rule: UDPRelayRule(
                                id: "r\(Int(Date().timeIntervalSince1970))\(draftSettings.rules.count)",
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

                if indexedRules.isEmpty {
                    EmptyInlineStateView(
                        title: draftSettings.rules.isEmpty ? "暂无中继规则" : "未找到匹配的规则",
                        systemImage: draftSettings.rules.isEmpty ? "list.bullet" : "magnifyingglass",
                        description: draftSettings.rules.isEmpty ? "点击上方按钮添加 LocalSend 或自定义 UDP 转发规则。" : "没有符合“\(ruleSearch)”的规则。"
                    )
                } else {
                    ForEach(indexedRules, id: \.element.id) { index, rule in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(rule.name.isEmpty ? rule.id : rule.name)
                                    .font(.callout.weight(.semibold))
                                StatusBadgeView(
                                    text: rule.enabled ? "已启用" : "已停用",
                                    tone: rule.enabled ? .positive : .neutral
                                )
                                Text("UDP \(rule.port) · \(rule.multicast)")
                                    .font(.caption.monospaced())
                                    .foregroundStyle(.secondary)
                                Spacer()

                                Toggle("", isOn: Binding(
                                    get: { draftSettings.rules[index].enabled },
                                    set: { draftSettings.rules[index].enabled = $0 }
                                ))
                                .labelsHidden()

                                Button("编辑") {
                                    editingRuleContext = UDPRelayRuleEditContext(index: index, rule: rule)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)

                                Button("删除", role: .destructive) {
                                    draftSettings.rules.remove(at: index)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }

                            if rule.direction == "oneway" {
                                Text("单向：\(rule.input.joined(separator: ", ")) → \(rule.output.joined(separator: ", "))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            } else {
                                Text("双向：\(rule.network.joined(separator: ", "))")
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
        let filtered: String = {
            let text = viewModel.udpRelayLogText
            guard !text.isEmpty else { return "" }
            let q = logSearch.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if !logErrorsOnly && q.isEmpty { return text }
            return text
                .components(separatedBy: .newlines)
                .filter { line in
                    if logErrorsOnly && line.range(of: #"error|failed|rejected"#, options: [.regularExpression, .caseInsensitive]) == nil {
                        return false
                    }
                    if !q.isEmpty && !line.lowercased().contains(q) {
                        return false
                    }
                    return true
                }
                .joined(separator: "\n")
        }()

        return SectionCardView(title: "UDP Discovery Relay 日志", systemImage: "doc.plaintext") {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    TextField("搜索日志关键词...", text: $logSearch)
                        .textFieldStyle(.roundedBorder)
                    Toggle("仅错误", isOn: $logErrorsOnly)
                    Button("刷新") {
                        Task { await viewModel.loadUDPRelayLogs() }
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isLoadingUDPRelayLogs)
                }

                ScrollView {
                    Text(filtered.isEmpty ? "暂无日志" : filtered)
                        .font(.system(.caption, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                }
                .frame(minHeight: 240, maxHeight: 360)
                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
            }
        }
    }

    private var footerBar: some View {
        HStack(spacing: 12) {
            if hasUnsavedChanges {
                StatusBadgeView(text: "有未保存的修改", tone: .warning)
                Button("撤销修改") {
                    draftSettings = viewModel.udpRelayConfig.settings
                }
                .buttonStyle(.bordered)
            } else {
                StatusBadgeView(text: "配置已同步", tone: .positive)
            }
            Spacer()
            Button("保存") {
                Task { await viewModel.saveUDPRelayConfig(settings: draftSettings, apply: false) }
            }
            .buttonStyle(.bordered)
            .disabled(viewModel.isBusyUDPRelay || !hasUnsavedChanges)

            SaveActionButton(
                title: "保存并应用",
                savingTitle: "正在应用...",
                isSaving: viewModel.isBusyUDPRelay
            ) {
                await viewModel.saveUDPRelayConfig(settings: draftSettings, apply: true)
            }
        }
    }
}

private struct UDPRelayRuleEditContext: Identifiable {
    let id = UUID()
    let index: Int?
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
            Text(editingIndex == nil ? "新建中继规则" : "编辑中继规则")
                .font(.headline)
            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        TextField("规则名称", text: $rule.name)
                            .textFieldStyle(.roundedBorder)
                        Toggle("启用", isOn: $rule.enabled)
                    }

                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                        GridRow {
                            Text("UDP 端口")
                                .foregroundStyle(.secondary)
                                .frame(width: 100, alignment: .leading)
                            TextField("53317", value: $rule.port, format: .number)
                                .textFieldStyle(.roundedBorder)
                                .monospacedDigit()
                        }
                        GridRow {
                            Text("组播/广播 IP")
                                .foregroundStyle(.secondary)
                            TextField("224.0.0.167", text: $rule.multicast)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(.body, design: .monospaced))
                        }
                    }

                    Picker("转发方向", selection: $rule.direction) {
                        Text("双向 (bidirectional)").tag("bidirectional")
                        Text("单向 (oneway)").tag("oneway")
                    }
                    .pickerStyle(.segmented)

                    if rule.direction == "bidirectional" {
                        interfaceSelector(title: "参与网络（至少 2 个）", selection: $rule.network)
                    } else {
                        interfaceSelector(title: "输入网络", selection: $rule.input)
                        interfaceSelector(title: "输出网络", selection: $rule.output)
                    }

                    if let validationError {
                        InlineBannerView(tone: .critical, title: "", message: validationError)
                    }
                }
            }

            HStack {
                Spacer()
                Button("取消", action: onCancel)
                    .buttonStyle(.bordered)
                    .keyboardShortcut(.cancelAction)
                Button("完成编辑") {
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

// MARK: - 4. Generic Unknown SDK4 Plugin Fallback

private struct GenericSDK4PluginReloadTrigger: Equatable, Sendable {
    let view: String
    let connectionState: ConnectionState
    let systemInfo: SystemInfoResponse?
}

private struct GenericSDK4PluginView: View {
    let entry: UIMenuEntry
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: ApplicationsM3cViewModel

    private var reloadTrigger: GenericSDK4PluginReloadTrigger {
        GenericSDK4PluginReloadTrigger(
            view: entry.view,
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingGenericPlugin && !viewModel.hasLoadedGenericPlugin,
            errorMessage: viewModel.hasLoadedGenericPlugin ? nil : viewModel.genericPluginErrorMessage,
            loadingMessage: "正在探测 SDK4 插件 \(entry.displayTitle)...",
            retryAction: {
                await viewModel.loadGenericSDK4Plugin(module: entry.view)
            }
        ) {
            PageScrollContainer(maxWidth: .wide, spacing: 18) {
                SectionCardView(
                    title: entry.displayTitle,
                    systemImage: "puzzlepiece",
                    subtitle: "扩展插件模块：\(entry.view)"
                ) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 10) {
                            Button("启动服务") {
                                Task { await viewModel.performGenericSDK4ServiceAction(module: entry.view, action: "start") }
                            }
                            .buttonStyle(.bordered)
                            Button("停止服务") {
                                Task { await viewModel.performGenericSDK4ServiceAction(module: entry.view, action: "stop") }
                            }
                            .buttonStyle(.bordered)
                            Button("重启服务") {
                                Task { await viewModel.performGenericSDK4ServiceAction(module: entry.view, action: "restart") }
                            }
                            .buttonStyle(.bordered)
                            if viewModel.isMutatingGenericPlugin {
                                ProgressView().controlSize(.small)
                            }
                            Spacer()
                        }
                        .disabled(viewModel.isMutatingGenericPlugin)

                        if let statusVal = viewModel.genericPluginStatus {
                            Divider()
                            HStack {
                                Text("运行状态")
                                    .font(.subheadline.weight(.medium))
                                Spacer()
                                CopyIconButton(text: statusVal.prettyJSONString, help: "复制运行状态", toastManager: appViewModel.toastManager)
                            }
                            ScrollView {
                                Text(statusVal.prettyJSONString)
                                    .font(.caption.monospaced())
                                    .textSelection(.enabled)
                                    .padding(10)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .frame(maxHeight: 220)
                            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
                        }

                        if let configVal = viewModel.genericPluginConfig {
                            Divider()
                            HStack {
                                Text("配置信息")
                                    .font(.subheadline.weight(.medium))
                                Spacer()
                                CopyIconButton(text: configVal.prettyJSONString, help: "复制配置信息", toastManager: appViewModel.toastManager)
                            }
                            ScrollView {
                                Text(configVal.prettyJSONString)
                                    .font(.caption.monospaced())
                                    .textSelection(.enabled)
                                    .padding(10)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .frame(maxHeight: 220)
                            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
                        }

                        if let logs = viewModel.genericPluginLogs, !logs.isEmpty {
                            Divider()
                            HStack {
                                Text("运行日志")
                                    .font(.subheadline.weight(.medium))
                                Spacer()
                                CopyIconButton(text: logs, help: "复制运行日志", toastManager: appViewModel.toastManager)
                            }
                            ScrollView {
                                Text(logs)
                                    .font(.caption.monospaced())
                                    .textSelection(.enabled)
                                    .padding(10)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .frame(maxHeight: 260)
                            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
                        }
                    }
                }
            }
        }
        .navigationTitle(entry.displayTitle)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                ToolbarRefreshControls(isRefreshing: viewModel.isLoadingGenericPlugin) {
                    await viewModel.loadGenericSDK4Plugin(module: entry.view)
                }
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            await viewModel.loadGenericSDK4Plugin(module: entry.view)
        }
    }
}
