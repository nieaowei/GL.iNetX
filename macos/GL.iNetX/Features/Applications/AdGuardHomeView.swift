import SwiftUI

struct AdGuardHomeView: View {
    private static let kpiGridColumns = [
        GridItem(.adaptive(minimum: 180), spacing: 12, alignment: .topLeading)
    ]
    private static let rankingGridColumns = [
        GridItem(.adaptive(minimum: 320), spacing: 16, alignment: .topLeading)
    ]

    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: ApplicationsViewModel

    @State private var enabled: Bool = false
    @State private var overrideVPN: Bool = false
    @State private var dnsEnabled: Bool = false
    @State private var isRefreshingStats: Bool = false

    private var reloadTrigger: AppsReloadTrigger {
        AppsReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var hasUnsavedChanges: Bool {
        if enabled != viewModel.adGuardConfig.enabled {
            return true
        }
        guard enabled else { return false }
        return overrideVPN != viewModel.adGuardConfig.overrideVPN
            || dnsEnabled != viewModel.adGuardConfig.dnsEnabled
    }

    private var shouldWarnUnsavedChanges: Bool {
        viewModel.hasLoadedAdGuard && !viewModel.isSavingAdGuard && hasUnsavedChanges
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingAdGuard && !viewModel.hasLoadedAdGuard,
            errorMessage: viewModel.hasLoadedAdGuard ? nil : viewModel.adGuardErrorMessage,
            loadingMessage: "正在加载 AdGuard Home 配置...",
            retryAction: {
                await viewModel.loadAdGuardHome()
                syncFormFromConfig()
            }
        ) {
            PageScrollContainer(maxWidth: .standard, spacing: 18) {
                overviewAndConfigCard

                if viewModel.adGuardConfig.enabled {
                    statsSection
                }
            }
        }
        .navigationTitle("AdGuard Home")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                ToolbarRefreshControls(isRefreshing: viewModel.isRefreshingAdGuard) {
                    await viewModel.loadAdGuardHome(isBackgroundRefresh: true)
                    syncFormFromConfig()
                }
            }
        }
        .onAppear {
            if viewModel.hasLoadedAdGuard {
                syncFormFromConfig()
            }
            viewModel.activateAdGuardView()
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            viewModel.activateAdGuardView()
            await viewModel.loadAdGuardHome()
            syncFormFromConfig()
        }
        .onChange(of: viewModel.adGuardConfig) { _, _ in
            syncFormFromConfig()
        }
        .onChange(of: viewModel.adGuardConfigSyncToken) { _, _ in
            syncFormFromConfig()
        }
        .onChange(of: shouldWarnUnsavedChanges) { _, dirty in
            appViewModel.setUnsavedChanges(dirty, forPage: "AdGuard Home")
        }
        .onDisappear {
            appViewModel.setUnsavedChanges(false, forPage: "AdGuard Home")
            viewModel.deactivateAdGuardView()
        }
    }

    private var overviewAndConfigCard: some View {
        SectionCardView(
            title: "AdGuard Home 服务设置",
            systemImage: "checkmark.shield",
            subtitle: "全网广告与追踪器拦截 DNS 服务器；启用后可通过上游规则过滤恶意域名",
            showsContent: enabled,
            headerAccessory: {
                HStack(spacing: 8) {
                    if viewModel.isSavingAdGuard {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Toggle(
                        "启用 AdGuard Home",
                        isOn: Binding(
                            get: { enabled },
                            set: { newValue in
                                enabled = newValue
                                if !newValue && viewModel.adGuardConfig.enabled {
                                    Task {
                                        let saved = await viewModel.saveAdGuardHomeConfig(
                                            enabled: false,
                                            dnsEnabled: dnsEnabled,
                                            overrideVPN: overrideVPN
                                        )
                                        if !saved {
                                            syncFormFromConfig()
                                        }
                                    }
                                }
                            }
                        )
                    )
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .disabled(viewModel.isSavingAdGuard)
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    StatusBadgeView(
                        text: viewModel.adGuardConfig.enabled ? "运行中" : "已停用",
                        tone: viewModel.adGuardConfig.enabled ? .positive : .neutral,
                        systemImage: viewModel.adGuardConfig.enabled ? "checkmark.circle.fill" : "pause.circle"
                    )
                    Spacer()
                    if viewModel.adGuardConfig.enabled, let adminURL = viewModel.adGuardAdminURL {
                        Link(destination: adminURL) {
                            Label("打开 AdGuard 管理界面", systemImage: "arrow.up.right.square")
                                .font(.callout)
                        }
                    }
                }

                Divider()

                Toggle("AdGuard Home 处理来自 VPN 客户端的请求", isOn: $overrideVPN)
                Toggle("AdGuard Home 处理客户端 DNS 请求", isOn: $dnsEnabled)

                Text("开启“处理客户端 DNS 请求”后，路由器将把局域网 DNS 请求交由 AdGuard Home 解析与过滤。")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if !viewModel.adGuardConfig.dns.isEmpty {
                    KeyValueRow(
                        label: "上游 DNS",
                        value: viewModel.adGuardConfig.dns.joined(separator: ", "),
                        monospaced: true
                    )
                }

                HStack {
                    Spacer()
                    SaveActionButton(
                        title: "应用",
                        savingTitle: "正在应用...",
                        isSaving: viewModel.isSavingAdGuard,
                        isDisabled: !hasUnsavedChanges
                    ) {
                        let saved = await viewModel.saveAdGuardHomeConfig(
                            enabled: enabled,
                            dnsEnabled: dnsEnabled,
                            overrideVPN: overrideVPN
                        )
                        if !saved {
                            syncFormFromConfig()
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var statsSection: some View {
        if viewModel.adGuardStatsUnavailable {
            SectionCardView(
                title: "统计概览",
                systemImage: "chart.bar",
                subtitle: "查询统计接口暂未就绪（HTTP 502），配置状态正常"
            ) {
                HStack(spacing: 12) {
                    Image(systemName: "clock.arrow.circlepath")
                        .foregroundStyle(.orange)
                    Text("AdGuard Home 正在启动或统计服务尚未响应，稍后将自动重试刷新。")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        Task {
                            isRefreshingStats = true
                            defer { isRefreshingStats = false }
                            await viewModel.refreshAdGuardHomeStats()
                        }
                    } label: {
                        HStack(spacing: 6) {
                            if isRefreshingStats { ProgressView().controlSize(.small) }
                            Text(isRefreshingStats ? "刷新中..." : "立即刷新统计")
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(isRefreshingStats)
                }
            }
        } else {
            let stats = viewModel.adGuardStats
            let intervalText = viewModel.adGuardStatsIntervalDays <= 1
                ? String(localized: "最近 24 小时")
                : String(localized: "最近 \(viewModel.adGuardStatsIntervalDays) 天")

            VStack(alignment: .leading, spacing: 16) {
                SectionCardView(
                    title: "DNS 查询统计",
                    systemImage: "chart.bar.xaxis",
                    subtitle: "\(intervalText) · 平均处理耗时 \(String(format: "%.2f", stats.avgProcessingTimeMs)) ms"
                ) {
                    LazyVGrid(
                        columns: Self.kpiGridColumns,
                        spacing: 12
                    ) {
                        adGuardKPICell(
                            title: "DNS 查询总数",
                            value: "\(stats.numDNSQueries)",
                            percentText: nil,
                            tint: .blue
                        )
                        adGuardKPICell(
                            title: "已被过滤拦截",
                            value: "\(stats.numBlockedFiltering)",
                            percentText: formatPercent(stats.numBlockedFiltering, total: stats.numDNSQueries),
                            tint: .red
                        )
                        adGuardKPICell(
                            title: "恶意/钓鱼拦截",
                            value: "\(stats.numReplacedSafebrowsing)",
                            percentText: formatPercent(stats.numReplacedSafebrowsing, total: stats.numDNSQueries),
                            tint: .green
                        )
                        adGuardKPICell(
                            title: "家长控制 / 安全搜索",
                            value: "\(stats.numReplacedParental + stats.numReplacedSafesearch)",
                            percentText: formatPercent(stats.numReplacedParental + stats.numReplacedSafesearch, total: stats.numDNSQueries),
                            tint: .orange
                        )
                    }

                    if !stats.dnsQueries.isEmpty {
                        Divider()
                            .padding(.vertical, 4)
                        AdGuardTrendBarChart(
                            queries: stats.dnsQueries,
                            blocked: stats.blockedFiltering,
                            timeUnits: stats.timeUnits
                        )
                    }
                }

                LazyVGrid(
                    columns: Self.rankingGridColumns,
                    alignment: .leading,
                    spacing: 16
                ) {
                    AdGuardRankingCard(
                        title: "热门请求域名",
                        subtitle: intervalText,
                        labelHeader: "域名",
                        entries: stats.topQueriedDomains,
                        total: stats.numDNSQueries,
                        tint: .green
                    )
                    AdGuardRankingCard(
                        title: "热门被拦截域名",
                        subtitle: intervalText,
                        labelHeader: "域名",
                        entries: stats.topBlockedDomains,
                        total: stats.numBlockedFiltering,
                        tint: .red
                    )
                }

                if !stats.topClients.isEmpty {
                    AdGuardRankingCard(
                        title: "活跃客户端",
                        subtitle: intervalText,
                        labelHeader: "客户端",
                        entries: stats.topClients,
                        total: stats.numDNSQueries,
                        tint: .blue
                    )
                }
            }
        }
    }

    private func adGuardKPICell(
        title: String,
        value: String,
        percentText: String?,
        tint: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(value)
                    .font(.title2.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(tint)
                if let percentText {
                    Text(percentText)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
    }

    private func formatPercent(_ count: Int, total: Int) -> String {
        guard total > 0 else { return "0.0%" }
        return String(format: "%.1f%%", Double(count) / Double(total) * 100.0)
    }

    private func syncFormFromConfig() {
        enabled = viewModel.adGuardConfig.enabled
        overrideVPN = viewModel.adGuardConfig.overrideVPN
        dnsEnabled = viewModel.adGuardConfig.dnsEnabled
    }
}

private struct AdGuardTrendBarChart: View {
    let queries: [Int]
    let blocked: [Int]
    let timeUnits: String

    var body: some View {
        let peak = max(1, queries.max() ?? 1)
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("请求趋势 (\(timeUnits == "days" ? "按天" : "按小时"))")
                    .font(.subheadline.weight(.medium))
                Spacer()
                HStack(spacing: 12) {
                    Label("总查询", systemImage: "square.fill")
                        .font(.caption)
                        .foregroundStyle(.blue.opacity(0.7))
                    Label("已拦截", systemImage: "square.fill")
                        .font(.caption)
                        .foregroundStyle(.red.opacity(0.85))
                }
            }

            HStack(alignment: .bottom, spacing: 3) {
                ForEach(Array(queries.enumerated()), id: \.offset) { index, total in
                    let blockedCount = index < blocked.count ? blocked[index] : 0
                    let totalRatio = CGFloat(total) / CGFloat(peak)
                    let blockedRatio = CGFloat(min(blockedCount, total)) / CGFloat(peak)
                    ZStack(alignment: .bottom) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color.blue.opacity(0.35))
                            .frame(height: max(2, 56 * totalRatio))
                        if blockedCount > 0 {
                            RoundedRectangle(cornerRadius: 2)
                                .fill(Color.red.opacity(0.85))
                                .frame(height: max(2, 56 * blockedRatio))
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 56, maxHeight: 56, alignment: .bottom)
                    .help("总计: \(total) · 拦截: \(blockedCount)")
                }
            }
            .frame(height: 60)
        }
    }
}

private struct AdGuardRankingCard: View {
    let title: String
    let subtitle: String
    let labelHeader: String
    let entries: [AdGuardHomeRankingEntry]
    let total: Int
    let tint: Color

    var body: some View {
        SectionCardView(title: title, systemImage: "list.number", subtitle: subtitle) {
            if entries.isEmpty {
                Text("暂无统计数据")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 12)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(labelHeader)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("请求次数")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                    }

                    ForEach(entries.prefix(10)) { entry in
                        let ratio = total > 0 ? min(1, max(0, Double(entry.count) / Double(total))) : 0
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                Text(entry.name)
                                    .font(.callout)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                    .textSelection(.enabled)
                                CopyIconButton(text: entry.name, help: "复制 \(labelHeader)")
                                Spacer()
                                Text("\(entry.count) (\(String(format: "%.1f%%", ratio * 100)))")
                                    .font(.caption)
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                            ProgressView(value: ratio)
                                .tint(tint.opacity(0.85))
                        }
                    }
                }
            }
        }
    }
}
