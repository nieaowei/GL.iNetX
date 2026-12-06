import SwiftUI

struct FlowStatisticsView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: ClientsViewModel

    @State private var draftEnable: Bool
    @State private var draftTimeframe: FlowTimeframe
    @State private var isShowingNetNatAlert = false
    @State private var isConfirmingClear = false
    @State private var activeAppEntry: FlowAppEntry?
    @State private var appSearchQuery = ""

    private var filteredApplications: [FlowAppEntry] {
        let q = appSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return viewModel.flowStats.applications }
        return viewModel.flowStats.applications.filter {
            !$0.isTotalRow && $0.label.localizedCaseInsensitiveContains(q)
        }
    }

    init(appViewModel: RouterAppViewModel, viewModel: ClientsViewModel) {
        self._appViewModel = Bindable(appViewModel)
        self._viewModel = Bindable(viewModel)
        self._draftEnable = State(initialValue: viewModel.flowRule.enable)
        self._draftTimeframe = State(initialValue: viewModel.flowRule.timeframe)
    }

    private var reloadTrigger: ClientsReloadTrigger {
        ClientsReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var totalFlowBytes: Int64 {
        if let totalRow = viewModel.flowStats.applications.first(where: \.isTotalRow) {
            return max(1, totalRow.total.value)
        }
        let sum = viewModel.flowStats.applications.reduce(Int64(0)) { $0 + $1.total.value }
        return max(1, sum)
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingFlowStats && !viewModel.hasLoadedFlowStats,
            errorMessage: viewModel.hasLoadedFlowStats ? nil : viewModel.flowErrorMessage,
            retryAction: {
                await viewModel.loadFlowStatistics(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
            }
        ) {
            if !viewModel.isDPIActivated {
                DPIActivationGateCard(
                    service: .flowStatistics,
                    appViewModel: appViewModel,
                    viewModel: viewModel
                )
            } else {
                PageScrollContainer(maxWidth: .wide) {
                    if viewModel.systemStatus?.netnatEnabled == true {
                        netNatWarningCard
                    }

                    ruleControlCard
                    topAppsCard
                    allAppsCard
                }
            }
        }
        .navigationTitle("应用流量统计")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                ToolbarRefreshControls(
                    isRefreshing: viewModel.isRefreshingFlowStats || viewModel.isLoadingFlowStats
                ) {
                    await viewModel.loadFlowStatistics(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
                }
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            syncDraftFromRule()
            if appViewModel.connectionState.isConnected {
                await viewModel.loadFlowStatistics(
                    systemInfo: appViewModel.systemInfo,
                    isBackgroundRefresh: viewModel.hasLoadedFlowStats
                )
                syncDraftFromRule()
                if !Task.isCancelled {
                    viewModel.startFlowPolling(systemInfo: appViewModel.systemInfo, performInitialLoad: false)
                }
            } else {
                viewModel.stopFlowPolling()
                if !viewModel.hasLoadedFlowStats {
                    await viewModel.loadFlowStatistics(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
                    syncDraftFromRule()
                }
            }
        }
        .onDisappear {
            viewModel.stopFlowPolling()
        }
        .onChange(of: viewModel.flowRule) { oldValue, _ in
            if draftEnable == oldValue.enable && draftTimeframe == oldValue.timeframe {
                syncDraftFromRule()
            }
        }
        .alert("网络加速 (NetNat) 冲突提示", isPresented: $isShowingNetNatAlert) {
            Button("仍然开启") {
                Task {
                    _ = await viewModel.saveFlowStatisticsRule(
                        enable: draftEnable,
                        timeframe: draftTimeframe,
                        systemInfo: appViewModel.systemInfo
                    )
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("路由器当前开启了网络加速 (NetNat)，部分硬件加速流量可能无法被 DPI 应用流量统计捕获。是否继续应用？")
        }
        .confirmationDialog("确认清空所有历史流量统计数据？", isPresented: $isConfirmingClear) {
            Button("清空数据", role: .destructive) {
                Task {
                    await viewModel.clearFlowStatistics(systemInfo: appViewModel.systemInfo)
                }
            }
            Button("取消", role: .cancel) {}
        }
        .sheet(item: $activeAppEntry) { entry in
            AppFlowDetailSheet(entry: entry, viewModel: viewModel)
        }
    }

    private func syncDraftFromRule() {
        draftEnable = viewModel.flowRule.enable
        draftTimeframe = viewModel.flowRule.timeframe
    }

    private var netNatWarningCard: some View {
        SectionCardView(
            title: "硬件加速 (NetNat) 已启用",
            systemImage: "exclamationmark.triangle.fill",
            headerAccessory: {
                Button("前往网络加速") {
                    appViewModel.requestNavigation(to: .natAcceleration)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        ) {
            Text("当前处于 NetNat 加速模式，部分转发流量可能绕过 DPI 引擎；如需完整应用流量统计，请在「\(SidebarDestination.natAcceleration.breadcrumbPath)」中关闭。")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }

    private var ruleControlCard: some View {
        SectionCardView(
            title: "流量统计配置",
            systemImage: "chart.bar.xaxis",
            subtitle: "开启后每 15 秒自动刷新应用流量统计",
            showsContent: draftEnable,
            headerAccessory: {
                HStack(spacing: 8) {
                    if viewModel.isSavingFlowStats {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Toggle(
                        "启用应用流量统计",
                        isOn: Binding(
                            get: { draftEnable },
                            set: { newValue in
                                draftEnable = newValue
                                if !newValue && viewModel.flowRule.enable {
                                    Task {
                                        let ok = await viewModel.saveFlowStatisticsRule(
                                            enable: false,
                                            timeframe: draftTimeframe,
                                            systemInfo: appViewModel.systemInfo
                                        )
                                        if !ok {
                                            syncDraftFromRule()
                                        }
                                    }
                                }
                            }
                        )
                    )
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .disabled(viewModel.isSavingFlowStats)
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 12) {
                FlowLayout(spacing: 16, lineSpacing: 10) {
                    Picker("统计周期", selection: $draftTimeframe) {
                        ForEach(FlowTimeframe.allCases) { tf in
                            Text(localizedDisplayString(tf.title)).tag(tf)
                        }
                    }
                    .frame(minWidth: 200, maxWidth: 260)

                    Picker(
                        "筛选客户端",
                        selection: Binding(
                            get: { viewModel.selectedFlowClientMAC ?? "" },
                            set: { newValue in
                                viewModel.selectedFlowClientMAC = newValue.isEmpty ? nil : newValue
                                Task {
                                    await viewModel.loadFlowStatistics(
                                        systemInfo: appViewModel.systemInfo,
                                        isBackgroundRefresh: false
                                    )
                                }
                            }
                        )
                    ) {
                        Text("全部客户端").tag("")
                        ForEach(viewModel.visibleClients) { client in
                            Text("\(client.displayName) (\(client.normalizedMAC))")
                                .tag(client.normalizedMAC)
                        }
                    }
                    .frame(minWidth: 220, maxWidth: 340)
                }

                HStack {
                    Button("清空统计数据", role: .destructive) {
                        isConfirmingClear = true
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isSavingFlowStats)

                    Spacer()

                    SaveActionButton(
                        title: "应用",
                        isSaving: viewModel.isSavingFlowStats
                    ) {
                        if draftEnable && viewModel.systemStatus?.netnatEnabled == true && !viewModel.flowRule.enable {
                            isShowingNetNatAlert = true
                        } else {
                            _ = await viewModel.saveFlowStatisticsRule(
                                enable: draftEnable,
                                timeframe: draftTimeframe,
                                systemInfo: appViewModel.systemInfo
                            )
                        }
                    }
                }
            }
        }
    }

    private var topAppsCard: some View {
        SectionCardView(
            title: "Top 10 应用流量排行",
            systemImage: "chart.bar.fill",
            subtitle: viewModel.flowRule.enable ? "按总流量排序" : "流量统计未启用时显示历史或空数据"
        ) {
            if viewModel.topAppStats.topApps.isEmpty {
                Text("暂无 Top 应用流量数据。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 6)
            } else {
                let denominator = max(
                    1,
                    viewModel.topAppStats.topApps.map(\.total.value).max() ?? viewModel.topAppStats.maxBytes.value
                )
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(viewModel.topAppStats.topApps) { app in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(app.label)
                                    .font(.callout.weight(.medium))
                                Spacer()
                                Text(ClientsValidation.formatBytes(app.total.value))
                                    .font(.callout.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            ProgressView(
                                value: Double(min(app.total.value, denominator)),
                                total: Double(denominator)
                            )
                        }
                    }

                    if let others = viewModel.topAppStats.others, others.total.value > 0 {
                        Divider()
                        KeyValueRow(
                            label: "其他应用汇总",
                            value: ClientsValidation.formatBytes(others.total.value),
                            monospaced: true
                        )
                    }
                }
            }
        }
    }

    private var allAppsCard: some View {
        let allApps = viewModel.flowStats.applications
        let filtered = filteredApplications
        let totalBytes = totalFlowBytes
        let lastID = filtered.last?.id

        return SectionCardView(
            title: "全部应用流量明细",
            systemImage: "list.bullet.rectangle",
            subtitle: "点击具体应用查看设备流量分布或快捷屏蔽",
            headerAccessory: {
                if !allApps.isEmpty {
                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(.secondary)
                        TextField("搜索应用...", text: $appSearchQuery)
                            .textFieldStyle(.plain)
                        if !appSearchQuery.isEmpty {
                            Button {
                                appSearchQuery = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("清除搜索")
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(Color.primary.opacity(0.12), lineWidth: 1)
                    )
                    .frame(width: 200)
                }
            }
        ) {
            if allApps.isEmpty {
                EmptyInlineStateView(title: "暂无应用流量记录", systemImage: "chart.bar.xaxis")
            } else if filtered.isEmpty {
                EmptyInlineStateView(
                    title: "未找到匹配的应用",
                    systemImage: "magnifyingglass",
                    description: "没有符合“\(appSearchQuery)”的应用记录。"
                )
            } else {
                LazyVStack(spacing: 6) {
                    ForEach(filtered) { entry in
                        FlowApplicationRowView(
                            entry: entry,
                            percentage: Double(entry.total.value) / Double(totalBytes) * 100.0
                        ) {
                            if !entry.isTotalRow {
                                activeAppEntry = entry
                                Task {
                                    await viewModel.loadAppFlowDetail(entry: entry)
                                }
                            }
                        }

                        if entry.id != lastID {
                            Divider()
                        }
                    }
                }
            }
        }
    }
}

private struct FlowApplicationRowView: View {
    let entry: FlowAppEntry
    let percentage: Double
    let onTap: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(entry.isTotalRow ? "总流量合计" : entry.label)
                            .font(.callout.weight(entry.isTotalRow ? .bold : .medium))
                        if !entry.isTotalRow {
                            Text(String(format: "%.1f%%", percentage))
                                .font(.caption)
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                    }
                    Text(
                        "设备数：\(entry.displayTotalClient) · 最近活跃：\(entry.displayLastClient)"
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text(ClientsValidation.formatBytes(entry.total.value))
                        .font(.callout.weight(.medium))
                        .monospacedDigit()
                    Text(
                        "↓ \(ClientsValidation.formatBytes(entry.download.value)) · ↑ \(ClientsValidation.formatBytes(entry.upload.value))"
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                }

                if !entry.isTotalRow {
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(
                (!entry.isTotalRow && isHovered) ? Color.primary.opacity(0.05) : Color.clear,
                in: RoundedRectangle(cornerRadius: 6)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            guard !entry.isTotalRow, isHovered != hovering else { return }
            isHovered = hovering
        }
    }
}

struct AppFlowDetailSheet: View {
    let entry: FlowAppEntry
    @Bindable var viewModel: ClientsViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(viewModel.selectedAppDetail?.label ?? entry.label)
                    .font(.title3.bold())
                Spacer()
                if let detail = viewModel.selectedAppDetail, detail.applicationBlock {
                    StatusBadgeView(text: "已在内容过滤中屏蔽", tone: .critical)
                }
            }

            if viewModel.isLoadingAppDetail {
                ProgressView("正在加载应用详情...")
                    .frame(maxWidth: .infinity, minHeight: 160)
            } else if let detail = viewModel.selectedAppDetail {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        if let desc = detail.desc, !desc.isEmpty {
                            Text(desc)
                                .font(.callout)
                                .foregroundStyle(.secondary)
                        }

                        KeyValueRow(
                            label: "下载流量",
                            value: ClientsValidation.formatBytes(detail.totalDownload.value),
                            monospaced: true
                        )
                        KeyValueRow(
                            label: "上传流量",
                            value: ClientsValidation.formatBytes(detail.totalUpload.value),
                            monospaced: true
                        )

                        if !entry.isUnclassifiedOrTotal {
                            HStack {
                                Text("内容过滤快速拦截")
                                    .font(.callout)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                SaveActionButton(
                                    title: detail.applicationBlock ? "解除应用拦截" : "拦截此应用",
                                    isSaving: viewModel.isSavingFlowStats,
                                    isDisabled: viewModel.systemStatus?.system?.contentProtectionEnabled != true
                                ) {
                                    _ = await viewModel.toggleAppContentProtection(
                                        applicationName: detail.applicationName,
                                        currentlyBlocked: detail.applicationBlock
                                    )
                                }
                            }
                            if viewModel.systemStatus?.system?.contentProtectionEnabled != true {
                                Text("提示：需先在「内容过滤」页面开启总开关，方可快捷拦截单个应用。")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }

                        Divider()
                        Text("按设备流量分布 (\(detail.clients.count))")
                            .font(.headline)

                        if detail.clients.isEmpty {
                            Text("暂无设备维度明细。")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                        } else {
                            LazyVStack(alignment: .leading, spacing: 10) {
                                ForEach(detail.clients) { client in
                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(client.hostname.isEmpty ? "未知设备" : client.hostname)
                                                .font(.callout.weight(.medium))
                                            if !client.mac.isEmpty {
                                                Text(client.mac)
                                                    .font(.caption)
                                                    .monospaced()
                                                    .foregroundStyle(.secondary)
                                            }
                                        }
                                        Spacer()
                                        Text(
                                            "总 \(ClientsValidation.formatBytes(client.total.value)) (↓\(ClientsValidation.formatBytes(client.download.value)) / ↑\(ClientsValidation.formatBytes(client.upload.value)))"
                                        )
                                        .font(.caption)
                                        .monospacedDigit()
                                    }
                                }
                            }
                        }
                    }
                }
                .frame(minHeight: 220)
            } else {
                EmptyInlineStateView(
                    title: "暂无应用详情",
                    systemImage: "exclamationmark.circle",
                    description: "未能获取该应用的设备流量分布详情。"
                )
                .frame(maxWidth: .infinity, minHeight: 160)
            }

            HStack {
                Spacer()
                Button("关闭") { dismiss() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(20)
        .frame(minWidth: 520, minHeight: 360)
    }
}
