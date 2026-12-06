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
                    ToolbarSegmentedPicker(
                        "模块切换",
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
            pendingServiceAction == "stop" ? "确认停止 Avahi 服务？" : "确认重启 Avahi 服务？",
            isPresented: Binding(
                get: { pendingServiceAction != nil },
                set: { if !$0 { pendingServiceAction = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button(pendingServiceAction == "stop" ? "停止服务" : "重启服务", role: .destructive) {
                if let action = pendingServiceAction {
                    pendingServiceAction = nil
                    Task { await viewModel.performAvahiServiceAction(action) }
                }
            }
            Button("取消", role: .cancel) { pendingServiceAction = nil }
        } message: {
            Text("停止或重启 Avahi 将短暂中断局域网 mDNS / DNS-SD 服务发现。")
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
                        pendingServiceAction = "stop"
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isBusyAvahi || !st.running)

                    Button("重启") {
                        pendingServiceAction = "restart"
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
        let filtered = (logSearch.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !logErrorsOnly)
            ? viewModel.avahiLogText
            : cachedFilteredAvahiLog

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

                LogTextView(
                    text: filtered.isEmpty ? "暂无日志记录" : filtered,
                    wrapLines: true,
                    scrollToBottomOnChange: false
                )
                .frame(minHeight: 240, maxHeight: 360)
                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
            }
        }
    }
}

