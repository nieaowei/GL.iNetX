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
            loadingMessage: L10n.Apps.AdGuard.loadingAdguardHomeSettings,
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
        .navigationTitle(L10n.verbatim("AdGuard Home"))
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
            title: L10n.Apps.AdGuard.adguardHomeSettings,
            systemImage: "checkmark.shield",
            subtitle: L10n.Apps.AdGuard.networkWideAdTrackerBlocking,
            showsContent: enabled,
            headerAccessory: {
                HStack(spacing: 8) {
                    if viewModel.isSavingAdGuard {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Toggle(
                        L10n.Apps.AdGuard.enableAdguardHome,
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
                        text: viewModel.adGuardConfig.enabled ? L10n.Common.running : L10n.Common.stopped,
                        tone: viewModel.adGuardConfig.enabled ? .positive : .neutral,
                        systemImage: viewModel.adGuardConfig.enabled ? "checkmark.circle.fill" : "pause.circle"
                    )
                    Spacer()
                    if viewModel.adGuardConfig.enabled, let adminURL = viewModel.adGuardAdminURL {
                        Link(destination: adminURL) {
                            Label(L10n.Apps.AdGuard.openAdguardDashboard, systemImage: "arrow.up.right.square")
                                .font(.callout)
                        }
                    }
                }

                Divider()

                Toggle(L10n.Apps.AdGuard.adguardHomeHandlesRequestsVpn, isOn: $overrideVPN)
                Toggle(L10n.Apps.AdGuard.adguardHomeHandlesClientDns, isOn: $dnsEnabled)

                Text(L10n.Apps.AdGuard.whenHandleClientDnsRequests)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if !viewModel.adGuardConfig.dns.isEmpty {
                    KeyValueRow(
                        label: L10n.Apps.AdGuard.upstreamDns,
                        value: viewModel.adGuardConfig.dns.joined(separator: ", "),
                        monospaced: true
                    )
                }

                HStack {
                    Spacer()
                    SaveActionButton(
                        title: L10n.Common.apply,
                        savingTitle: L10n.Common.applying,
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
                title: L10n.Apps.AdGuard.statisticsOverview,
                systemImage: "chart.bar",
                subtitle: L10n.Apps.AdGuard.statisticsEndpointNotReadyYet
            ) {
                HStack(spacing: 12) {
                    Image(systemName: "clock.arrow.circlepath")
                        .foregroundStyle(.orange)
                    Text(L10n.Apps.AdGuard.adguardHomeStartingStatsNot)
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
                            Text(isRefreshingStats ? L10n.Apps.AdGuard.refreshing : L10n.Apps.AdGuard.refreshStatisticsNow)
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(isRefreshingStats)
                }
            }
        } else {
            let stats = viewModel.adGuardStats
            let intervalText = viewModel.adGuardStatsIntervalDays <= 1
                ? L10n.Common.last24Hours
                : L10n.Apps.AdGuard.lastDays(viewModel.adGuardStatsIntervalDays)

            VStack(alignment: .leading, spacing: 16) {
                SectionCardView(
                    title: L10n.Apps.AdGuard.dnsQueryStatistics,
                    systemImage: "chart.bar.xaxis",
                    subtitle: L10n.Apps.AdGuard.avgProcessingTimeMs(intervalText, String(format: "%.2f", stats.avgProcessingTimeMs))
                ) {
                    LazyVGrid(
                        columns: Self.kpiGridColumns,
                        spacing: 12
                    ) {
                        adGuardKPICell(
                            title: L10n.Apps.AdGuard.totalDnsQueries,
                            value: "\(stats.numDNSQueries)",
                            percentText: nil,
                            tint: .blue
                        )
                        adGuardKPICell(
                            title: L10n.Apps.AdGuard.blockedByFilter,
                            value: "\(stats.numBlockedFiltering)",
                            percentText: formatPercent(stats.numBlockedFiltering, total: stats.numDNSQueries),
                            tint: .red
                        )
                        adGuardKPICell(
                            title: L10n.Apps.AdGuard.malwarePhishingBlocking,
                            value: "\(stats.numReplacedSafebrowsing)",
                            percentText: formatPercent(stats.numReplacedSafebrowsing, total: stats.numDNSQueries),
                            tint: .green
                        )
                        adGuardKPICell(
                            title: L10n.Apps.AdGuard.parentalControlsSafesearch,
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
                        title: L10n.Apps.AdGuard.topRequestedDomains,
                        subtitle: intervalText,
                        labelHeader: L10n.Common.domain,
                        entries: stats.topQueriedDomains,
                        total: stats.numDNSQueries,
                        tint: .green
                    )
                    AdGuardRankingCard(
                        title: L10n.Apps.AdGuard.topBlockedDomains,
                        subtitle: intervalText,
                        labelHeader: L10n.Common.domain,
                        entries: stats.topBlockedDomains,
                        total: stats.numBlockedFiltering,
                        tint: .red
                    )
                }

                if !stats.topClients.isEmpty {
                    AdGuardRankingCard(
                        title: L10n.Apps.AdGuard.activeClients,
                        subtitle: intervalText,
                        labelHeader: L10n.Common.clients,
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
                Text(L10n.Apps.AdGuard.requestTrend(timeUnits == "days" ? L10n.Apps.AdGuard.byDay : L10n.Apps.AdGuard.byHour))
                    .font(.subheadline.weight(.medium))
                Spacer()
                HStack(spacing: 12) {
                    Label(L10n.Apps.AdGuard.totalQueries, systemImage: "square.fill")
                        .font(.caption)
                        .foregroundStyle(.blue.opacity(0.7))
                    Label(L10n.Apps.AdGuard.blocked, systemImage: "square.fill")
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
                    .help(L10n.Apps.AdGuard.totalBlocked(total, blockedCount))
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
                Text(L10n.Apps.AdGuard.noStatisticsAvailable)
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
                        Text(L10n.Apps.AdGuard.requests)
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
                                CopyIconButton(text: entry.name, help: L10n.Common.copyFormatted(labelHeader))
                                Spacer()
                                Text(L10n.verbatim("\(entry.count) (\(String(format: "%.1f%%", ratio * 100)))"))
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
