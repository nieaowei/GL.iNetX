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
        .navigationTitle(L10n.Common.appTrafficStatistics)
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
        .alert(L10n.Clients.networkAccelerationNetnatConflict, isPresented: $isShowingNetNatAlert) {
            Button(L10n.Clients.Flow.enableAnyway) {
                Task {
                    _ = await viewModel.saveFlowStatisticsRule(
                        enable: draftEnable,
                        timeframe: draftTimeframe,
                        systemInfo: appViewModel.systemInfo
                    )
                }
            }
            Button(L10n.Common.cancel, role: .cancel) {}
        } message: {
            Text(L10n.Clients.Flow.networkAccelerationNetnatCurrentlyEnabled)
        }
        .confirmationDialog(L10n.Clients.Flow.clearAllHistoricalFlowStatistics, isPresented: $isConfirmingClear) {
            Button(L10n.Clients.Flow.clearData, role: .destructive) {
                Task {
                    await viewModel.clearFlowStatistics(systemInfo: appViewModel.systemInfo)
                }
            }
            Button(L10n.Common.cancel, role: .cancel) {}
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
            title: L10n.Clients.hardwareAccelerationNetnatEnabled,
            systemImage: "exclamationmark.triangle.fill",
            headerAccessory: {
                Button(L10n.Clients.goToNetworkAcceleration) {
                    appViewModel.requestNavigation(to: .natAcceleration)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        ) {
            Text(L10n.Clients.Flow.netnatAccelerationCurrentlyEnabledSo(SidebarDestination.natAcceleration.breadcrumbPath))
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }

    private var ruleControlCard: some View {
        SectionCardView(
            title: L10n.Clients.Flow.trafficStatisticsSettings,
            systemImage: "chart.bar.xaxis",
            subtitle: L10n.Clients.Flow.automaticallyRefreshesAppTrafficStats,
            showsContent: draftEnable,
            headerAccessory: {
                HStack(spacing: 8) {
                    if viewModel.isSavingFlowStats {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Toggle(
                        L10n.Clients.Flow.enableAppTrafficStatistics,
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
                    Picker(L10n.Clients.Flow.statisticsPeriod, selection: $draftTimeframe) {
                        ForEach(FlowTimeframe.allCases) { tf in
                            Text(tf.title).tag(tf)
                        }
                    }
                    .frame(minWidth: 200, maxWidth: 260)

                    Picker(
                        L10n.Clients.Flow.filterClients,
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
                        Text(L10n.Clients.Flow.allClients).tag("")
                        ForEach(viewModel.visibleClients) { client in
                            Text(L10n.verbatim("\(client.displayName) (\(client.normalizedMAC))"))
                                .tag(client.normalizedMAC)
                        }
                    }
                    .frame(minWidth: 220, maxWidth: 340)
                }

                HStack {
                    Button(L10n.Clients.Flow.clearStatistics, role: .destructive) {
                        isConfirmingClear = true
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isSavingFlowStats)

                    Spacer()

                    SaveActionButton(
                        title: L10n.Common.apply,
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
            title: L10n.Clients.Flow.top10AppsByTraffic,
            systemImage: "chart.bar.fill",
            subtitle: viewModel.flowRule.enable ? L10n.Clients.Flow.sortByTotalTraffic : L10n.Clients.Flow.showsHistoricalEmptyDataWhen
        ) {
            if viewModel.topAppStats.topApps.isEmpty {
                Text(L10n.Clients.Flow.noTopAppTrafficData)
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
                            label: L10n.Clients.Flow.otherAppsSummary,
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
            title: L10n.Clients.Flow.allAppTrafficDetails,
            systemImage: "list.bullet.rectangle",
            subtitle: L10n.Clients.Flow.clickAppViewDeviceTraffic,
            headerAccessory: {
                if !allApps.isEmpty {
                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(.secondary)
                        TextField(L10n.Clients.searchApps, text: $appSearchQuery)
                            .textFieldStyle(.plain)
                        if !appSearchQuery.isEmpty {
                            Button {
                                appSearchQuery = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(L10n.Common.clearSearch)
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
                EmptyInlineStateView(title: L10n.Clients.Flow.noAppTrafficRecords, systemImage: "chart.bar.xaxis")
            } else if filtered.isEmpty {
                EmptyInlineStateView(
                    title: L10n.Clients.noMatchingAppsFound,
                    systemImage: "magnifyingglass",
                    description: L10n.Clients.Flow.noAppRecordsMatching(appSearchQuery)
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
                        Text(entry.isTotalRow ? L10n.Clients.Flow.totalTraffic : entry.label)
                            .font(.callout.weight(entry.isTotalRow ? .bold : .medium))
                        if !entry.isTotalRow {
                            Text(String(format: "%.1f%%", percentage))
                                .font(.caption)
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                    }
                    Text(
                        L10n.Clients.Flow.devicesLastActive(entry.displayTotalClient, entry.displayLastClient)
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
                        L10n.verbatim("↓ \(ClientsValidation.formatBytes(entry.download.value)) · ↑ \(ClientsValidation.formatBytes(entry.upload.value))")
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
                    StatusBadgeView(text: L10n.Clients.Flow.blockedInContentFilter, tone: .critical)
                }
            }

            if viewModel.isLoadingAppDetail {
                ProgressView(L10n.Clients.Flow.loadingAppDetails)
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
                            label: L10n.Clients.Flow.downloadTraffic,
                            value: ClientsValidation.formatBytes(detail.totalDownload.value),
                            monospaced: true
                        )
                        KeyValueRow(
                            label: L10n.Clients.Flow.uploadTraffic,
                            value: ClientsValidation.formatBytes(detail.totalUpload.value),
                            monospaced: true
                        )

                        if !entry.isUnclassifiedOrTotal {
                            HStack {
                                Text(L10n.Clients.Flow.quickContentFilterBlock)
                                    .font(.callout)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                SaveActionButton(
                                    title: detail.applicationBlock ? L10n.Clients.Flow.unblockApp : L10n.Clients.Flow.blockThisApp,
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
                                Text(L10n.Clients.Flow.noteEnableMasterSwitchContent)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }

                        Divider()
                        Text(L10n.Clients.Flow.trafficByDevice(detail.clients.count))
                            .font(.headline)

                        if detail.clients.isEmpty {
                            Text(L10n.Clients.Flow.noPerDeviceBreakdownAvailable)
                                .font(.callout)
                                .foregroundStyle(.secondary)
                        } else {
                            LazyVStack(alignment: .leading, spacing: 10) {
                                ForEach(detail.clients) { client in
                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(client.hostname.isEmpty ? L10n.Clients.unknownDevice : client.hostname)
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
                                            L10n.Clients.Flow.total(ClientsValidation.formatBytes(client.total.value), ClientsValidation.formatBytes(client.download.value), ClientsValidation.formatBytes(client.upload.value))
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
                    title: L10n.Clients.Flow.noAppDetails,
                    systemImage: "exclamationmark.circle",
                    description: L10n.Clients.Flow.failedRetrieveDeviceTrafficBreakdown
                )
                .frame(maxWidth: .infinity, minHeight: 160)
            }

            HStack {
                Spacer()
                Button(L10n.Common.close) { dismiss() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(20)
        .frame(minWidth: 520, minHeight: 360)
    }
}
