import SwiftUI

struct FlowStatisticsView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: ClientsViewModel

    @State private var draftEnable: Bool
    @State private var draftTimeframe: FlowTimeframe
    @State private var isShowingNetNatAlert = false
    @State private var isConfirmingClear = false
    @State private var activeAppEntry: FlowAppEntry?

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
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if viewModel.systemStatus?.netnatEnabled == true {
                            netNatWarningCard
                        }

                        ruleControlCard
                        topAppsCard
                        allAppsCard
                    }
                    .padding(24)
                }
            }
        }
        .navigationTitle("数据统计")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if viewModel.isRefreshingFlowStats {
                    ProgressView()
                        .controlSize(.small)
                }
                Button {
                    Task {
                        await viewModel.loadFlowStatistics(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
                    }
                } label: {
                    Label("刷新", systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.isLoadingFlowStats)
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
        .onChange(of: viewModel.flowRule) { _, _ in
            syncDraftFromRule()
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
            Text("路由器当前开启了网络加速 (NetNat)，部分硬件加速流量可能无法被 DPI 数据统计捕获。是否继续应用？")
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
            systemImage: "exclamationmark.triangle.fill"
        ) {
            Text("当前处于 NetNat 加速模式，部分转发流量可能绕过 DPI 引擎；如需完整应用流量统计，请在「网络 -> 网络加速」中关闭。")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }

    private var ruleControlCard: some View {
        SectionCardView(
            title: "流量统计配置",
            systemImage: "chart.bar.xaxis",
            subtitle: "开启后每 15 秒自动刷新应用流量统计"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                Toggle("启用应用流量统计", isOn: $draftEnable)
                    .toggleStyle(.switch)

                HStack(spacing: 16) {
                    Picker("统计周期", selection: $draftTimeframe) {
                        ForEach(FlowTimeframe.allCases) { tf in
                            Text(tf.title).tag(tf)
                        }
                    }
                    .frame(width: 240)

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
                    .frame(minWidth: 260)

                    Spacer()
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
        SectionCardView(
            title: "全部应用流量明细",
            systemImage: "list.bullet.rectangle",
            subtitle: "点击具体应用查看设备流量分布或快捷屏蔽"
        ) {
            if viewModel.flowStats.applications.isEmpty {
                Text("暂无应用流量记录。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 6)
            } else {
                VStack(spacing: 8) {
                    ForEach(viewModel.flowStats.applications) { entry in
                        let percentage = Double(entry.total.value) / Double(totalFlowBytes) * 100.0
                        Button {
                            if !entry.isTotalRow {
                                activeAppEntry = entry
                                Task {
                                    await viewModel.loadAppFlowDetail(entry: entry)
                                }
                            }
                        } label: {
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 6) {
                                        Text(entry.isTotalRow ? "总流量合计" : entry.label)
                                            .font(.callout.weight(entry.isTotalRow ? .bold : .medium))
                                        if !entry.isTotalRow {
                                            Text(String(format: "%.1f%%", percentage))
                                                .font(.caption)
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
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        if entry.id != viewModel.flowStats.applications.last?.id {
                            Divider()
                        }
                    }
                }
            }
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
                .frame(minHeight: 220, maxHeight: 360)
            }

            HStack {
                Spacer()
                Button("关闭") { dismiss() }
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(width: 520)
    }
}
