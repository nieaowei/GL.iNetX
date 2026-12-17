import SwiftUI

private enum SecurityScanItemFilter: String, CaseIterable, Identifiable {
    case all
    case risks
    case safe

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return L10n.System.Security.allItems
        case .risks: return L10n.System.Security.risksRecommendations
        case .safe: return L10n.System.Security.safe
        }
    }
}

struct SecurityScanView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: SystemAdminViewModel

    @State private var itemFilter: SecurityScanItemFilter = .all
    @State private var pendingConfirmFixItem: SecurityScanItem?

    private var reloadTrigger: SystemAdminReloadTrigger {
        SystemAdminReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo,
            hasUSBPowerPlugin: appViewModel.hasUSBPowerPlugin
        )
    }

    private var statusPayload: SecurityScanStatusPayload? {
        viewModel.securityScanStatus
    }

    private func filteredScanItems(from visible: [SecurityScanItem]) -> [SecurityScanItem] {
        let sorted = visible.sorted { lhs, rhs in
            lhs.resolvedStatus.sortOrder < rhs.resolvedStatus.sortOrder
        }
        switch itemFilter {
        case .all:
            return sorted
        case .risks:
            return sorted.filter { $0.resolvedStatus.isIssue }
        case .safe:
            return sorted.filter { $0.resolvedStatus == .safe }
        }
    }

    var body: some View {
        PageScrollContainer(maxWidth: .standard, spacing: 18) {
            scoreSummaryCard
            scanItemsCard
        }
        .navigationTitle(L10n.Common.securityScan)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    triggerSecurityScan()
                } label: {
                    if viewModel.isRequestingSecurityScan || viewModel.isSecurityScanning {
                        HStack(spacing: 6) {
                            ProgressView().controlSize(.small)
                            Text(L10n.System.scanning)
                        }
                    } else {
                        Label(
                            statusPayload == nil ? L10n.System.Security.startScan : L10n.Common.rescan,
                            systemImage: "shield.lefthalf.filled"
                        )
                    }
                }
                .disabled(
                    viewModel.isRequestingSecurityScan
                        || viewModel.isSecurityScanning
                        || viewModel.activeFixingSecurityItemID != nil
                )
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            viewModel.startSecurityScanSubscription()
        }
        .onDisappear {
            viewModel.stopSecurityScanSubscription()
        }
        .confirmationDialog(
            L10n.System.Security.applySecurityFix,
            isPresented: Binding(
                get: { pendingConfirmFixItem != nil },
                set: { if !$0 { pendingConfirmFixItem = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let item = pendingConfirmFixItem {
                Button(item.actionButtonTitle, role: .destructive) {
                    pendingConfirmFixItem = nil
                    Task { await viewModel.fixSecurityItem(item) }
                }
            }
            Button(L10n.Common.cancel, role: .cancel) {
                pendingConfirmFixItem = nil
            }
        } message: {
            if let item = pendingConfirmFixItem {
                Text(L10n.System.Security.applyAutomaticSecurityFixFor(item.displayTitle, item.displayDescription))
            }
        }
    }

    private var scoreSummaryCard: some View {
        let hasPayload = statusPayload != nil
        let isScanning = viewModel.isSecurityScanning || viewModel.isRequestingSecurityScan
        let score = statusPayload?.score ?? 0
        let level = statusPayload?.resolvedLevel ?? SecurityScanLevel(rawValueOrScore: nil, score: score)
        let tone: StatusBadgeView.StatusTone = {
            guard hasPayload else { return .neutral }
            switch level {
            case .safe: return .positive
            case .suggestion: return .warning
            case .danger: return .critical
            }
        }()
        let boxColor: Color = hasPayload ? scoreColor(level) : .secondary

        return SectionCardView(
            title: L10n.System.Security.routerSecurityHealthOverview,
            systemImage: "checkmark.shield",
            subtitle: L10n.System.Security.receiveRealTimeSecurityScan
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 20) {
                    VStack(spacing: 4) {
                        if hasPayload {
                            Text(L10n.verbatim("\(score)"))
                                .font(.system(size: 40, weight: .bold, design: .rounded))
                                .foregroundStyle(boxColor)
                                .monospacedDigit()
                        } else if isScanning {
                            ProgressView()
                                .frame(height: 44)
                        } else {
                            Text(L10n.verbatim("--"))
                                .font(.system(size: 36, weight: .bold, design: .rounded))
                                .foregroundStyle(.secondary)
                        }
                        Text(L10n.System.Security.securityScore)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(width: 96, height: 84)
                    .background(boxColor.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))

                    VStack(alignment: .leading, spacing: 8) {
                        FlowLayout(spacing: 8) {
                            StatusBadgeView(
                                text: isScanning ? L10n.System.Security.scanning : (hasPayload ? level.label : L10n.System.Security.notScanned),
                                tone: isScanning ? .accent : tone
                            )
                            StatusBadgeView(
                                text: viewModel.isWebSocketSubscribed ? L10n.Common.liveChannelConnected : L10n.Common.liveChannelDisconnected,
                                tone: viewModel.isWebSocketSubscribed ? .positive : .neutral
                            )
                        }

                        if let payload = statusPayload {
                            FlowLayout(spacing: 12) {
                                Label(L10n.System.Security.highRisk(payload.highRiskCount), systemImage: "exclamationmark.octagon")
                                    .foregroundStyle(payload.highRiskCount > 0 ? .red : .secondary)
                                Label(L10n.System.Security.suggestedOptimizations(payload.mediumRiskCount), systemImage: "exclamationmark.triangle")
                                    .foregroundStyle(payload.mediumRiskCount > 0 ? .orange : .secondary)
                                Label(L10n.System.Security.safeItems(payload.safeCount), systemImage: "checkmark.circle")
                                    .foregroundStyle(.green)
                            }
                            .font(.callout)
                            .monospacedDigit()
                        } else {
                            Text(
                                isScanning
                                    ? L10n.System.Security.runningSecurityScanWaitingRouter
                                    : L10n.System.Security.noSecurityScanRunYet
                            )
                            .font(.callout)
                            .foregroundStyle(.secondary)
                        }

                        if let scanTime = statusPayload?.formattedLastScanTime {
                            Text(L10n.System.Security.lastScanned(scanTime))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Spacer()
                }

                if let err = viewModel.securityScanErrorMessage, !err.isEmpty {
                    InlineBannerView(tone: .warning, title: "", message: L10n.System.Security.channelError(err))
                }
            }
        }
    }

    private var scanItemsCard: some View {
        let visible = viewModel.visibleSecurityScanItems(systemInfo: appViewModel.systemInfo)
        let filtered = filteredScanItems(from: visible)

        return SectionCardView(
            title: L10n.System.Security.securityCheckItems,
            systemImage: "list.bullet.clipboard",
            subtitle: L10n.System.Security.checkItemsInTotal(visible.count)
        ) {
            VStack(alignment: .leading, spacing: 12) {
                Picker(L10n.System.Security.filter, selection: $itemFilter) {
                    ForEach(SecurityScanItemFilter.allCases) { filter in
                        Text(filter.title).tag(filter)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)

                if filtered.isEmpty {
                    let isScanning = viewModel.isSecurityScanning || viewModel.isRequestingSecurityScan
                    ContentUnavailableView {
                        Label(
                            isScanning
                                ? L10n.System.Security.scanningSecurityItems
                                : (statusPayload == nil ? L10n.System.Security.notYetScanned : L10n.System.Security.noMatchingSecurityItems),
                            systemImage: "shield"
                        )
                    } description: {
                        Text(
                            isScanning
                                ? L10n.System.Security.checkingSystemNetworkSecuritySettings
                                : (statusPayload == nil
                                    ? L10n.System.Security.securityScanDoesNotRun
                                    : L10n.System.Security.noItemsProcessUnderCurrent)
                        )
                    } actions: {
                        if statusPayload == nil && !isScanning {
                            Button {
                                triggerSecurityScan()
                            } label: {
                                Label(L10n.System.Security.startScan, systemImage: "shield.lefthalf.filled")
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(viewModel.activeFixingSecurityItemID != nil)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 160)
                } else {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        ForEach(filtered) { item in
                            scanItemRow(item)
                        }
                    }
                }
            }
        }
    }

    private func triggerSecurityScan() {
        Task {
            if !viewModel.isWebSocketSubscribed {
                viewModel.startSecurityScanSubscription()
            }
            await viewModel.startSecurityScan()
        }
    }

    private func scanItemRow(_ item: SecurityScanItem) -> some View {
        let status = item.resolvedStatus
        let isThisFixing = viewModel.activeFixingSecurityItemID == item.id || status == .fixing
        let tone: StatusBadgeView.StatusTone = {
            switch status {
            case .safe: return .positive
            case .suggestion: return .warning
            case .danger, .fixing: return .critical
            case .scanning: return .accent
            case .unknown: return .neutral
            }
        }()

        return HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                FlowLayout(spacing: 8) {
                    Text(item.displayTitle)
                        .font(.body.weight(.medium))
                    if let category = item.metadata?.category {
                        StatusBadgeView(text: category.title, tone: .neutral)
                    }
                    StatusBadgeView(text: status.label, tone: tone)
                }

                let desc = item.displayDescription
                if !desc.isEmpty && status != .safe {
                    Text(desc)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            if status.isIssue && !viewModel.isSecurityScanning {
                if isThisFixing {
                    ProgressView()
                        .controlSize(.small)
                } else if item.isJumpAction, let destination = item.metadata?.jumpDestination {
                    Button(item.actionButtonTitle) {
                        appViewModel.requestNavigation(to: destination)
                    }
                    .buttonStyle(.bordered)
                } else {
                    Button(item.actionButtonTitle) {
                        if item.metadata?.confirmable == true {
                            pendingConfirmFixItem = item
                        } else {
                            Task { await viewModel.fixSecurityItem(item) }
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(viewModel.activeFixingSecurityItemID != nil)
                }
            }
        }
        .padding(12)
        .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 8))
    }

    private func scoreColor(_ level: SecurityScanLevel) -> Color {
        switch level {
        case .safe: return .green
        case .suggestion: return .orange
        case .danger: return .red
        }
    }
}
