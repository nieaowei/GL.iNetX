import SwiftUI

private enum SecurityScanItemFilter: String, CaseIterable, Identifiable {
    case all
    case risks
    case safe

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "全部项目"
        case .risks: return "风险与建议"
        case .safe: return "安全项"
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

    private var visibleItems: [SecurityScanItem] {
        viewModel.visibleSecurityScanItems(systemInfo: appViewModel.systemInfo)
    }

    private var filteredItems: [SecurityScanItem] {
        let sorted = visibleItems.sorted { lhs, rhs in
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
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                scoreSummaryCard
                scanItemsCard
            }
            .padding(24)
        }
        .navigationTitle("安全扫描")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    Task {
                        if !viewModel.isWebSocketSubscribed {
                            viewModel.startSecurityScanSubscription()
                        }
                        await viewModel.startSecurityScan()
                    }
                } label: {
                    if viewModel.isRequestingSecurityScan || viewModel.isSecurityScanning {
                        HStack(spacing: 6) {
                            ProgressView().controlSize(.small)
                            Text("扫描中...")
                        }
                    } else {
                        Label("重新扫描", systemImage: "shield.lefthalf.filled")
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
            if viewModel.securityScanStatus == nil {
                await viewModel.startSecurityScan()
            }
        }
        .onDisappear {
            viewModel.stopSecurityScanSubscription()
        }
        .confirmationDialog(
            "确认执行安全修复",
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
            Button("取消", role: .cancel) {
                pendingConfirmFixItem = nil
            }
        } message: {
            if let item = pendingConfirmFixItem {
                Text("确认对「\(item.displayTitle)」执行自动安全修复？\n\(item.displayDescription)")
            }
        }
    }

    private var scoreSummaryCard: some View {
        let score = statusPayload?.score ?? 100
        let level = statusPayload?.resolvedLevel ?? SecurityScanLevel(rawValueOrScore: nil, score: score)
        let tone: StatusBadgeView.StatusTone = {
            switch level {
            case .safe: return .positive
            case .suggestion: return .warning
            case .danger: return .critical
            }
        }()

        return SectionCardView(
            title: "路由器安全体检概览",
            systemImage: "checkmark.shield",
            subtitle: "通过 WebSocket (/ws?sid=) 实时接收安全检测进度与项修复结果"
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 20) {
                    VStack(spacing: 4) {
                        Text("\(score)")
                            .font(.system(size: 40, weight: .bold, design: .rounded))
                            .foregroundStyle(scoreColor(level))
                        Text("安全评分")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(width: 96, height: 84)
                    .background(scoreColor(level).opacity(0.1), in: RoundedRectangle(cornerRadius: 12))

                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            StatusBadgeView(
                                text: viewModel.isSecurityScanning ? "正在扫描..." : level.label,
                                tone: viewModel.isSecurityScanning ? .accent : tone
                            )
                            StatusBadgeView(
                                text: viewModel.isWebSocketSubscribed ? "实时通道已连接" : "实时通道未连接",
                                tone: viewModel.isWebSocketSubscribed ? .positive : .neutral
                            )
                        }

                        if let payload = statusPayload {
                            HStack(spacing: 12) {
                                Label("高风险：\(payload.highRiskCount)", systemImage: "exclamationmark.octagon")
                                    .foregroundStyle(payload.highRiskCount > 0 ? .red : .secondary)
                                Label("建议优化：\(payload.mediumRiskCount)", systemImage: "exclamationmark.triangle")
                                    .foregroundStyle(payload.mediumRiskCount > 0 ? .orange : .secondary)
                                Label("安全项：\(payload.safeCount)", systemImage: "checkmark.circle")
                                    .foregroundStyle(.green)
                            }
                            .font(.callout)
                        } else {
                            Text("正在等待路由器推送安全扫描状态...")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                        }

                        if let scanTime = statusPayload?.formattedLastScanTime {
                            Text("上次扫描时间：\(scanTime)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Spacer()

                    Button("立即扫描") {
                        Task {
                            if !viewModel.isWebSocketSubscribed {
                                viewModel.startSecurityScanSubscription()
                            }
                            await viewModel.startSecurityScan()
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(
                        viewModel.isRequestingSecurityScan
                            || viewModel.isSecurityScanning
                            || viewModel.activeFixingSecurityItemID != nil
                    )
                }

                if let err = viewModel.securityScanErrorMessage, !err.isEmpty {
                    StatusBadgeView(text: "通道异常：\(err)", tone: .warning, systemImage: "wifi.exclamationmark")
                }
            }
        }
    }

    private var scanItemsCard: some View {
        SectionCardView(
            title: "安全检测项目",
            systemImage: "list.bullet.clipboard",
            subtitle: "共 \(visibleItems.count) 项检测指标"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                Picker("过滤", selection: $itemFilter) {
                    ForEach(SecurityScanItemFilter.allCases) { filter in
                        Text(filter.title).tag(filter)
                    }
                }
                .pickerStyle(.segmented)

                if filteredItems.isEmpty {
                    ContentUnavailableView(
                        viewModel.isSecurityScanning ? "正在扫描安全项..." : "暂无匹配的安全项目",
                        systemImage: "shield",
                        description: Text(
                            statusPayload == nil
                                ? "点击「立即扫描」开始全面安全体检。"
                                : "当前筛选条件下没有需要处理的项目。"
                        )
                    )
                    .frame(maxWidth: .infinity, minHeight: 160)
                } else {
                    ForEach(filteredItems) { item in
                        scanItemRow(item)
                    }
                }
            }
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
                HStack(spacing: 8) {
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
                        appViewModel.selectedDestination = destination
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
