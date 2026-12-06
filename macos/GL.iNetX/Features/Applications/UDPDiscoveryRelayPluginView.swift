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
                    ToolbarSegmentedPicker(
                        "模块切换",
                        selection: tabSelectionBinding,
                        items: [
                            .init(value: "dashboard", title: "概览"),
                            .init(value: "rules", title: "规则 (\(draftSettings.rules.count))"),
                            .init(value: "logs", title: "日志")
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
            pendingServiceAction == "stop" ? "确认停止 UDP 发现中继？" : "确认重启 UDP 发现中继？",
            isPresented: Binding(
                get: { pendingServiceAction != nil },
                set: { if !$0 { pendingServiceAction = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button(pendingServiceAction == "stop" ? "停止服务" : "重启服务", role: .destructive) {
                if let action = pendingServiceAction {
                    pendingServiceAction = nil
                    Task { await viewModel.performUDPRelayServiceAction(action) }
                }
            }
            Button("取消", role: .cancel) { pendingServiceAction = nil }
        } message: {
            Text("停止或重启期间，跨子网 UDP 广播/组播转发将暂时中断。")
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
                        pendingServiceAction = "stop"
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isBusyUDPRelay || !st.running)

                    Button("重启") {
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
                title: "实时转发指标",
                systemImage: "speedometer",
                subtitle: viewModel.udpRelayStatus.metricsAvailable ? "来自 udp-discovery-relay 守护进程实时统计" : "等待守护进程统计..."
            ) {
                VStack(alignment: .leading, spacing: 12) {
                    LazyVGrid(
                        columns: Self.metricsGridColumns,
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
        let filteredRules = draftSettings.rules.filter { rule in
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

                    Button("添加自定义 UDP") {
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
                        title: draftSettings.rules.isEmpty ? "暂无中继规则" : "未找到匹配的规则",
                        systemImage: draftSettings.rules.isEmpty ? "list.bullet" : "magnifyingglass",
                        description: draftSettings.rules.isEmpty ? "点击上方按钮添加 LocalSend 或自定义 UDP 转发规则。" : "没有符合“\(ruleSearch)”的规则。"
                    )
                } else {
                    ForEach(filteredRules) { rule in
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

                                Button("编辑") {
                                    if let currentRule = draftSettings.rules.first(where: { $0.id == rule.id }) {
                                        editingRuleContext = UDPRelayRuleEditContext(
                                            editingRuleID: currentRule.id,
                                            rule: currentRule
                                        )
                                    }
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)

                                Button("删除", role: .destructive) {
                                    draftSettings.rules.removeAll { $0.id == rule.id }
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
        let filtered = (logSearch.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !logErrorsOnly)
            ? viewModel.udpRelayLogText
            : cachedFilteredUDPLog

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

                LogTextView(
                    text: filtered.isEmpty ? "暂无日志" : filtered,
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

