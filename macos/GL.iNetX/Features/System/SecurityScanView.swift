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
        .navigationTitle("安全扫描")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    triggerSecurityScan()
                } label: {
                    if viewModel.isRequestingSecurityScan || viewModel.isSecurityScanning {
                        HStack(spacing: 6) {
                            ProgressView().controlSize(.small)
                            Text("扫描中...")
                        }
                    } else {
                        Label(
                            statusPayload == nil ? "开始扫描" : "重新扫描",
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
            title: "路由器安全体检概览",
            systemImage: "checkmark.shield",
            subtitle: "实时接收安全检测进度与项修复结果"
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 20) {
                    VStack(spacing: 4) {
                        if hasPayload {
                            Text("\(score)")
                                .font(.system(size: 40, weight: .bold, design: .rounded))
                                .foregroundStyle(boxColor)
                                .monospacedDigit()
                        } else if isScanning {
                            ProgressView()
                                .frame(height: 44)
                        } else {
                            Text("--")
                                .font(.system(size: 36, weight: .bold, design: .rounded))
                                .foregroundStyle(.secondary)
                        }
                        Text("安全评分")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(width: 96, height: 84)
                    .background(boxColor.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))

                    VStack(alignment: .leading, spacing: 8) {
                        FlowLayout(spacing: 8) {
                            StatusBadgeView(
                                text: isScanning ? "正在扫描..." : (hasPayload ? level.label : "未扫描"),
                                tone: isScanning ? .accent : tone
                            )
                            StatusBadgeView(
                                text: viewModel.isWebSocketSubscribed ? "实时通道已连接" : "实时通道未连接",
                                tone: viewModel.isWebSocketSubscribed ? .positive : .neutral
                            )
                        }

                        if let payload = statusPayload {
                            FlowLayout(spacing: 12) {
                                Label("高风险：\(payload.highRiskCount)", systemImage: "exclamationmark.octagon")
                                    .foregroundStyle(payload.highRiskCount > 0 ? .red : .secondary)
                                Label("建议优化：\(payload.mediumRiskCount)", systemImage: "exclamationmark.triangle")
                                    .foregroundStyle(payload.mediumRiskCount > 0 ? .orange : .secondary)
                                Label("安全项：\(payload.safeCount)", systemImage: "checkmark.circle")
                                    .foregroundStyle(.green)
                            }
                            .font(.callout)
                            .monospacedDigit()
                        } else {
                            Text(
                                isScanning
                                    ? "正在执行安全扫描，等待路由器返回检测结果..."
                                    : "尚未执行安全扫描，点击「开始扫描」对路由器进行全面安全体检。"
                            )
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
                }

                if let err = viewModel.securityScanErrorMessage, !err.isEmpty {
                    InlineBannerView(tone: .warning, title: "", message: "通道异常：\(err)")
                }
            }
        }
    }

    private var scanItemsCard: some View {
        let visible = viewModel.visibleSecurityScanItems(systemInfo: appViewModel.systemInfo)
        let filtered = filteredScanItems(from: visible)

        return SectionCardView(
            title: "安全检测项目",
            systemImage: "list.bullet.clipboard",
            subtitle: "共 \(visible.count) 项检测指标"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                Picker("过滤", selection: $itemFilter) {
                    ForEach(SecurityScanItemFilter.allCases) { filter in
                        Text(localizedDisplayString(filter.title)).tag(filter)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)

                if filtered.isEmpty {
                    let isScanning = viewModel.isSecurityScanning || viewModel.isRequestingSecurityScan
                    ContentUnavailableView {
                        Label(
                            isScanning
                                ? "正在扫描安全项..."
                                : (statusPayload == nil ? "尚未进行安全扫描" : "暂无匹配的安全项目"),
                            systemImage: "shield"
                        )
                    } description: {
                        Text(
                            isScanning
                                ? "路由器正在检查系统与网络安全配置，请稍候..."
                                : (statusPayload == nil
                                    ? "安全扫描不会自动运行，点击下方按钮或右上角「开始扫描」即可开始体检。"
                                    : "当前筛选条件下没有需要处理的项目。")
                        )
                    } actions: {
                        if statusPayload == nil && !isScanning {
                            Button {
                                triggerSecurityScan()
                            } label: {
                                Label("开始扫描", systemImage: "shield.lefthalf.filled")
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
                    Text(localizedDisplayString(item.displayTitle))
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
