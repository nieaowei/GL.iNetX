import Charts
import SwiftUI

struct NetworkQualityView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: NetworkF211ViewModel

    @State private var draftEnabled: Bool = false
    @State private var draftPingAddress: String = ""
    @State private var draftDNSProbeDomain: String = ""
    @State private var validationError: String?
    @State private var useBitSpeedUnit: Bool = false

    private var reloadTrigger: NetworkReloadTrigger {
        NetworkReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var isOperationLocked: Bool {
        !viewModel.isRouterMode || viewModel.isSavingNetworkQuality
    }

    private var metricGridColumns: [GridItem] {
        [GridItem(.adaptive(minimum: 310), spacing: 14, alignment: .top)]
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingNetworkQuality && !viewModel.hasLoadedNetworkQuality,
            errorMessage: viewModel.hasLoadedNetworkQuality ? nil : viewModel.networkQualityErrorMessage,
            retryAction: {
                await viewModel.loadNetworkQualityData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
            }
        ) {
            PageScrollContainer(maxWidth: .wide, spacing: 16) {
                NetworkNonRouterModeBanner(
                    systemStatus: viewModel.systemStatus,
                    featureName: "网络质量监测",
                    checkTapS2s: false
                )

                monitoringConfigCard

                if let streamError = viewModel.networkQualityStreamErrorMessage, !streamError.isEmpty {
                    InlineBannerView(tone: .warning, title: "", message: "实时通道异常：\(streamError)")
                }

                if let status = viewModel.networkQualityStatus, viewModel.networkQualityConfig.enabled {
                    NetworkQualityOverviewHeroCard(
                        status: status,
                        config: viewModel.networkQualityConfig,
                        isSubscribed: viewModel.isNetworkQualitySubscribed,
                        useBitUnit: useBitSpeedUnit
                    )

                    LazyVGrid(columns: metricGridColumns, alignment: .leading, spacing: 14) {
                        NetworkQualityResponsivenessCard(responsiveness: status.responsiveness)
                        NetworkQualityReliabilityCard(reliability: status.reliability)
                        NetworkQualityRateCard(
                            rate: status.rate,
                            isNetNATActive: viewModel.isNetNATActive,
                            useBitUnit: $useBitSpeedUnit
                        )
                    }
                } else {
                    telemetryStatePlaceholderCard
                }

                NetworkQualitySpeedtestCard(
                    speedtest: viewModel.networkQualityStatus?.speedtest,
                    isMonitoringEnabled: viewModel.networkQualityConfig.enabled,
                    isOperationLocked: isOperationLocked,
                    isTriggering: viewModel.isTriggeringQualitySpeedtest,
                    onStart: {
                        Task {
                            await viewModel.setNetworkQualitySpeedtest(enable: true)
                        }
                    },
                    onStop: {
                        Task {
                            await viewModel.setNetworkQualitySpeedtest(enable: false)
                        }
                    }
                )
            }
        }
        .navigationTitle("网络质量")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if viewModel.isRefreshingNetworkQuality {
                    ProgressView()
                        .controlSize(.small)
                }
                Button {
                    Task {
                        await viewModel.loadNetworkQualityData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
                    }
                } label: {
                    Label("刷新", systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.isLoadingNetworkQuality || viewModel.isRefreshingNetworkQuality)
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            viewModel.activateNetworkQualityTelemetry()
            await viewModel.loadNetworkQualityData(
                systemInfo: appViewModel.systemInfo,
                isBackgroundRefresh: viewModel.hasLoadedNetworkQuality
            )
            syncDraftFromConfig()
        }
        .onDisappear {
            viewModel.deactivateNetworkQualityTelemetry()
        }
        .onChange(of: viewModel.networkQualityConfig) { _, _ in
            syncDraftFromConfig()
        }
    }

    // MARK: - Top Configuration Card

    private var monitoringConfigCard: some View {
        SectionCardView(
            title: "持续网络质量监测设置",
            systemImage: "antenna.radiowaves.left.and.right",
            subtitle: "配置外网连通性探测目标与 DNS 解析探针域名。",
            showsContent: draftEnabled,
            headerAccessory: {
                HStack(spacing: 8) {
                    StatusBadgeView(
                        text: viewModel.networkQualityConfig.enabled ? "监测运行中" : "监测已关闭",
                        tone: viewModel.networkQualityConfig.enabled ? .positive : .neutral
                    )
                    if viewModel.isSavingNetworkQuality {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Toggle(
                        "启用网络质量持续监测",
                        isOn: Binding(
                            get: { draftEnabled },
                            set: { newValue in
                                draftEnabled = newValue
                                if !newValue && viewModel.networkQualityConfig.enabled {
                                    validationError = nil
                                    let params = NetworkQualitySetConfigParams(
                                        enabled: false,
                                        ethernetPingAddress: draftPingAddress.trimmingCharacters(in: .whitespacesAndNewlines),
                                        dnsProbeDomain: draftDNSProbeDomain.trimmingCharacters(in: .whitespacesAndNewlines),
                                        presetTargets: viewModel.networkQualityConfig.presetTargets
                                    )
                                    Task {
                                        let ok = await viewModel.saveNetworkQualityConfig(params)
                                        if !ok {
                                            syncDraftFromConfig()
                                        }
                                    }
                                }
                            }
                        )
                    )
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .disabled(isOperationLocked)
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 12) {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 280), spacing: 14, alignment: .top)],
                    alignment: .leading,
                    spacing: 12
                ) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("连通性探测地址 (Ping Target)")
                                .font(.callout.weight(.medium))
                            Spacer()
                            if !viewModel.networkQualityConfig.presetTargets.isEmpty {
                                Menu("预设目标") {
                                    ForEach(viewModel.networkQualityConfig.presetTargets) { target in
                                        Button("\(target.name) (\(target.value))") {
                                            draftPingAddress = target.value
                                        }
                                    }
                                }
                                .controlSize(.small)
                            }
                        }
                        TextField("例如 baidu.com 或 cloudflare.com", text: $draftPingAddress)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(.body, design: .monospaced))
                            .disabled(isOperationLocked)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("DNS 探测域名")
                                .font(.callout.weight(.medium))
                            Spacer()
                            if !viewModel.networkQualityConfig.presetTargets.isEmpty {
                                Menu("预设域名") {
                                    ForEach(viewModel.networkQualityConfig.presetTargets) { target in
                                        Button("\(target.name) (\(target.value))") {
                                            draftDNSProbeDomain = target.value
                                        }
                                    }
                                }
                                .controlSize(.small)
                            }
                        }
                        TextField("例如 baidu.com 或 google.com", text: $draftDNSProbeDomain)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(.body, design: .monospaced))
                            .disabled(isOperationLocked)
                    }
                }

                if let validationError {
                    Text(validationError)
                        .font(.callout)
                        .foregroundStyle(.red)
                }

                HStack {
                    if draftEnabled && !viewModel.networkQualityConfig.enabled {
                        Label("请点击右侧「应用」以启动持续监测", systemImage: "info.circle")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    SaveActionButton(
                        title: "应用",
                        savingTitle: "正在保存...",
                        isSaving: viewModel.isSavingNetworkQuality,
                        isDisabled: isOperationLocked
                    ) {
                        await submit()
                    }
                }
            }
        }
    }

    // MARK: - Waiting / Disconnected / Disabled Placeholder Card

    private var telemetryStatePlaceholderCard: some View {
        SectionCardView(
            title: "实时质量指标",
            systemImage: "waveform.path.ecg.rectangle",
            subtitle: "展示综合评分、响应延迟、可靠性丢包历史与实时吞吐曲线。",
            headerAccessory: {
                if viewModel.networkQualityConfig.enabled {
                    StatusBadgeView(
                        text: viewModel.isNetworkQualitySubscribed ? "实时通道已连接" : "实时通道未连接",
                        tone: viewModel.isNetworkQualitySubscribed ? .positive : .neutral
                    )
                }
            }
        ) {
            if viewModel.networkQualityConfig.enabled {
                if viewModel.isNetworkQualitySubscribed {
                    HStack(spacing: 12) {
                        ProgressView()
                            .controlSize(.small)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("正在接收实时质量指标...")
                                .font(.callout.weight(.medium))
                            Text("路由器每秒推送一次延迟、丢包率与实时速率数据，请稍候。")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 10)
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        EmptyInlineStateView(
                            title: "实时监测通道未连接",
                            systemImage: "waveform.path.ecg",
                            description: "点击下方按钮重新订阅路由器实时质量推送通道。"
                        )
                        Button {
                            viewModel.startNetworkQualitySubscription(forceRestart: true)
                        } label: {
                            Label("重新连接", systemImage: "arrow.triangle.2.circlepath")
                        }
                        .buttonStyle(.bordered)
                    }
                }
            } else {
                EmptyInlineStateView(
                    title: "暂未收到实时质量指标",
                    systemImage: "waveform.path.ecg",
                    description: draftEnabled
                        ? "请点击上方「应用」启动持续监测，启用后系统将实时刷新质量评分、响应延迟、丢包历史与吞吐曲线。"
                        : "开启上方“网络质量持续监测”并应用后，系统将实时刷新质量评分、响应延迟、丢包历史与吞吐曲线。"
                )
            }
        }
    }

    // MARK: - Form Actions

    private func syncDraftFromConfig() {
        let cfg = viewModel.networkQualityConfig
        draftEnabled = cfg.enabled
        draftPingAddress = cfg.ethernetPingAddress
        draftDNSProbeDomain = cfg.dnsProbeDomain
        validationError = nil
    }

    private func submit() async {
        validationError = nil
        if let err = NetworkF211Validation.validateNetworkQuality(
            enabled: draftEnabled,
            ethernetPingAddress: draftPingAddress,
            dnsProbeDomain: draftDNSProbeDomain
        ) {
            validationError = err
            return
        }

        let params = NetworkQualitySetConfigParams(
            enabled: draftEnabled,
            ethernetPingAddress: draftPingAddress.trimmingCharacters(in: .whitespacesAndNewlines),
            dnsProbeDomain: draftDNSProbeDomain.trimmingCharacters(in: .whitespacesAndNewlines),
            presetTargets: viewModel.networkQualityConfig.presetTargets
        )
        await viewModel.saveNetworkQualityConfig(params)
    }
}

// MARK: - Hero Overview Card (Circular Score Gauge + Quick KPIs)

private struct NetworkQualityOverviewHeroCard: View {
    let status: NetworkQualityStatusPayload
    let config: NetworkQualityConfig
    let isSubscribed: Bool
    let useBitUnit: Bool

    private var scoreValue: Double {
        min(100, max(0, status.score ?? 0))
    }

    private var scoreColor: Color {
        NetworkQualityPalette.scoreColor(scoreValue)
    }

    private var scoreTone: StatusBadgeView.StatusTone {
        if scoreValue >= 80 { return .positive }
        if scoreValue >= 65 { return .warning }
        return .critical
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 20) {
                scoreRingAndMeta
                Spacer(minLength: 12)
                quickKPITiles
            }
            VStack(alignment: .leading, spacing: 14) {
                scoreRingAndMeta
                quickKPITiles
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
                .shadow(color: .black.opacity(0.03), radius: 2, y: 1)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.primary.opacity(0.07), lineWidth: 1)
        }
    }

    private var scoreRingAndMeta: some View {
        HStack(alignment: .center, spacing: 16) {
            NetworkQualityScoreRing(score: scoreValue, color: scoreColor)
                .equatable()

            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 8) {
                    Text("网络质量综合评分")
                        .font(.headline)
                    StatusBadgeView(text: status.scoreGradeLabel, tone: scoreTone)
                    StatusBadgeView(
                        text: isSubscribed ? "实时更新中" : "实时通道未连接",
                        tone: isSubscribed ? .positive : .neutral,
                        systemImage: isSubscribed ? "dot.radiowaves.left.and.right" : "wifi.slash"
                    )
                }

                FlowLayout(spacing: 14, lineSpacing: 4) {
                    Label(
                        "外网探测：\(config.ethernetPingAddress.isEmpty ? "--" : config.ethernetPingAddress)",
                        systemImage: "network"
                    )
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)

                    Label(
                        "DNS 探针：\(config.dnsProbeDomain.isEmpty ? "--" : config.dnsProbeDomain)",
                        systemImage: "magnifyingglass.circle"
                    )
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var quickKPITiles: some View {
        HStack(spacing: 10) {
            let respScore = status.responsiveness?.score
            let relScore = status.reliability?.score
            let totalRate = status.rate?.effectiveTotalCurrent

            kpiTile(
                label: "响应性",
                value: respScore.map { String(format: "%.0f", $0) } ?? "--",
                tint: respScore.map { NetworkQualityPalette.metricScoreColor($0) } ?? .secondary
            )
            kpiTile(
                label: "可靠性",
                value: relScore.map { String(format: "%.0f", $0) } ?? "--",
                tint: relScore.map { NetworkQualityPalette.metricScoreColor($0) } ?? .secondary
            )
            kpiTile(
                label: "实时总速率",
                value: NetworkQualityFormatters.rateString(totalRate, useBits: useBitUnit),
                tint: .primary
            )
        }
    }

    private func kpiTile(label: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(.title3, design: .rounded).weight(.semibold).monospacedDigit())
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(minWidth: 92, alignment: .leading)
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Color.primary.opacity(0.06), lineWidth: 1)
        )
    }
}

private struct NetworkQualityScoreRing: View, Equatable {
    let score: Double
    let color: Color

    private var progress: Double {
        min(1, max(0, score / 100.0))
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(color.opacity(0.16), lineWidth: 8)

            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    AngularGradient(
                        colors: [color.opacity(0.72), color],
                        center: .center,
                        startAngle: .degrees(0),
                        endAngle: .degrees(360 * max(0.05, progress))
                    ),
                    style: StrokeStyle(lineWidth: 8, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.35), value: progress)

            VStack(spacing: 0) {
                Text(String(format: "%.0f", score))
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(color)
                Text("/ 100")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 78, height: 78)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("综合评分 \(Int(score.rounded())) 分")
    }
}

// MARK: - Card 1: Responsiveness (Latency Threshold Bars + Summary Pills)

private struct NetworkQualityResponsivenessCard: View {
    let responsiveness: NetworkQualityResponsiveness?

    private var score: Double {
        responsiveness?.score ?? 0
    }

    var body: some View {
        SectionCardView(
            title: "响应性",
            systemImage: "bolt.horizontal.circle",
            subtitle: "网关、外网与 DNS 解析延迟分布",
            minHeight: 236,
            headerAccessory: {
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(responsiveness?.score.map { String(format: "%.0f", $0) } ?? "--")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(NetworkQualityPalette.metricScoreColor(score))
                    Text("/ 100")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 9) {
                    latencyBarRow(
                        label: "WAN 网关延迟",
                        value: responsiveness?.wanGatewayLatency,
                        warning: 15,
                        danger: 50
                    )
                    latencyBarRow(
                        label: "互联网延迟",
                        value: responsiveness?.internetLatency,
                        warning: 80,
                        danger: 200
                    )
                    latencyBarRow(
                        label: "DNS 解析延迟",
                        value: responsiveness?.dnsLookupLatency,
                        warning: 60,
                        danger: 150
                    )
                }

                Divider()

                HStack(spacing: 8) {
                    summaryPill(
                        label: "典型延迟",
                        value: responsiveness?.typicalLatency,
                        warning: 100,
                        danger: 200
                    )
                    summaryPill(
                        label: "最差延迟",
                        value: responsiveness?.worstLatency,
                        warning: 80,
                        danger: 200
                    )
                    summaryPill(
                        label: "抖动",
                        value: responsiveness?.jitterLatency,
                        warning: 30,
                        danger: 60
                    )
                }
            }
        }
    }

    private func latencyBarRow(label: String, value: Double?, warning: Double, danger: Double) -> some View {
        let color = NetworkQualityPalette.latencyColor(value, warning: warning, danger: danger)
        let ratio = normalizedLatencyRatio(value, danger: danger)

        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(label)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(NetworkQualityFormatters.msString(value))
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(value != nil ? color : .secondary)
            }

            GeometryReader { proxy in
                let width = max(0, proxy.size.width)
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.primary.opacity(0.08))
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [color.opacity(0.75), color],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: value != nil ? max(6, width * ratio) : 0)
                        .animation(.easeOut(duration: 0.25), value: ratio)
                }
            }
            .frame(height: 6)
        }
    }

    private func summaryPill(label: String, value: Double?, warning: Double, danger: Double) -> some View {
        let color: Color = {
            guard let value, value >= 0 else { return .secondary }
            if value > danger { return .red }
            if value > warning { return .orange }
            return .primary
        }()

        return VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(NetworkQualityFormatters.msString(value))
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    /// Log-scaled fill ratio so 1ms remains visible while 50ms-1000ms differentiate smoothly.
    private func normalizedLatencyRatio(_ value: Double?, danger: Double) -> Double {
        guard let value, value >= 0 else { return 0 }
        let upper = max(danger * 1.6, 100)
        let ratio = log1p(value) / log1p(upper)
        return min(1.0, max(0.06, ratio))
    }
}

// MARK: - Card 2: Reliability (30-Slot Uptime & Packet Loss Segmented Bars)

private struct NetworkQualityReliabilityCard: View {
    let reliability: NetworkQualityReliability?

    private var score: Double {
        reliability?.score ?? 0
    }

    private var packetLossPercent: Double {
        max(0, reliability?.packetLossPercent ?? 0)
    }

    private var packetLossColor: Color {
        if packetLossPercent >= 5 { return .red }
        if packetLossPercent >= 0.5 { return .orange }
        return .green
    }

    private var statusColor: Color {
        switch (reliability?.statusLabel ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "responsive", "stable":
            return .green
        case "variable":
            return .orange
        case "unstable", "failing":
            return .red
        default:
            return .secondary
        }
    }

    var body: some View {
        SectionCardView(
            title: "可靠性",
            systemImage: "checkmark.shield",
            subtitle: "近 30 分钟连接稳定性与丢包时间线",
            minHeight: 236,
            headerAccessory: {
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(reliability?.score.map { String(format: "%.0f", $0) } ?? "--")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(NetworkQualityPalette.metricScoreColor(score))
                    Text("/ 100")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("连接状态")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(reliability?.localizedStatusLabel ?? "--")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(statusColor)
                    }

                    NetworkQualityHistorySegmentsBar(
                        segments: normalizedSlots(reliability?.status),
                        metricTitle: "连接状态"
                    )
                    .equatable()
                }

                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("丢包率")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(NetworkQualityFormatters.packetLossString(reliability?.packetLossPercent))
                            .font(.caption.weight(.semibold).monospacedDigit())
                            .foregroundStyle(reliability?.packetLossPercent != nil ? packetLossColor : .secondary)
                    }

                    NetworkQualityHistorySegmentsBar(
                        segments: normalizedSlots(reliability?.packetLoss),
                        metricTitle: "丢包率"
                    )
                    .equatable()
                }

                VStack(spacing: 6) {
                    HStack {
                        Text("30 分钟前")
                        Spacer()
                        Text("现在")
                    }
                    .font(.caption2)
                    .foregroundStyle(.tertiary)

                    HStack(spacing: 10) {
                        legendDot(color: .green, label: "正常")
                        legendDot(color: .orange, label: "波动")
                        legendDot(color: .red, label: "异常")
                        legendDot(color: Color.primary.opacity(0.16), label: "无数据")
                        Spacer()
                    }
                }
            }
        }
    }

    private func legendDot(color: Color, label: String) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(color)
                .frame(width: 7, height: 7)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    private func normalizedSlots(_ raw: [Int]?) -> [Int] {
        let count = 30
        guard let raw, !raw.isEmpty else {
            return Array(repeating: -1, count: count)
        }
        if raw.count >= count {
            return Array(raw.suffix(count))
        }
        return Array(repeating: -1, count: count - raw.count) + raw
    }
}

private struct NetworkQualityHistorySegmentsBar: View, Equatable {
    let segments: [Int]
    let metricTitle: String

    var body: some View {
        HStack(spacing: 2.5) {
            ForEach(Array(segments.enumerated()), id: \.offset) { index, state in
                RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                    .fill(segmentColor(for: state))
                    .frame(maxWidth: .infinity, minHeight: 20, maxHeight: 20)
                    .help(segmentTooltip(index: index, state: state))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(metricTitle)历史记录，共 \(segments.count) 个时间段")
    }

    private func segmentColor(for state: Int) -> Color {
        switch state {
        case 0: return .green
        case 1: return .orange
        case 2: return .red
        default: return Color.primary.opacity(0.10)
        }
    }

    private func segmentTooltip(index: Int, state: Int) -> String {
        let minutesAgo = max(0, segments.count - 1 - index)
        let timeText = minutesAgo == 0 ? "当前" : "\(minutesAgo) 分钟前"
        let stateText: String = {
            switch state {
            case 0: return "正常"
            case 1: return "轻微波动"
            case 2: return "异常"
            default: return "无采样数据"
            }
        }()
        return "\(metricTitle)（\(timeText)）：\(stateText)"
    }
}

// MARK: - Card 3: Real-Time Throughput Rate (Dual-Series Swift Chart)

private struct NetworkQualityRateCard: View {
    let rate: NetworkQualityRate?
    let isNetNATActive: Bool
    @Binding var useBitUnit: Bool

    private var downloadCurrent: Double {
        max(0, rate?.effectiveDownloadCurrent ?? 0)
    }

    private var uploadCurrent: Double {
        max(0, rate?.effectiveUploadCurrent ?? 0)
    }

    private var totalCurrent: Double {
        max(0, rate?.effectiveTotalCurrent ?? (downloadCurrent + uploadCurrent))
    }

    private var downloadSeries: [Double] {
        (rate?.downloadList ?? []).map { max(0, $0) }
    }

    private var uploadSeries: [Double] {
        (rate?.uploadList ?? []).map { max(0, $0) }
    }

    var body: some View {
        SectionCardView(
            title: "实时速率",
            systemImage: "arrow.up.arrow.down.circle",
            subtitle: "最近 30 秒实时上下行吞吐趋势",
            minHeight: 236,
            headerAccessory: {
                Button {
                    useBitUnit.toggle()
                } label: {
                    Text(useBitUnit ? "bps" : "B/s")
                        .font(.caption2.weight(.semibold).monospaced())
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.primary.opacity(0.06), in: Capsule())
                }
                .buttonStyle(.plain)
                .help("点击切换速率单位（B/s / bps）")
            }
        ) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(NetworkQualityFormatters.rateString(totalCurrent, useBits: useBitUnit))
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .monospacedDigit()
                        Text("总吞吐速率")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    HStack(spacing: 12) {
                        rateDirectionBadge(
                            color: .blue,
                            arrow: "↓",
                            value: NetworkQualityFormatters.rateString(downloadCurrent, useBits: useBitUnit)
                        )
                        rateDirectionBadge(
                            color: .green,
                            arrow: "↑",
                            value: NetworkQualityFormatters.rateString(uploadCurrent, useBits: useBitUnit)
                        )
                    }
                }

                NetworkQualityRateChartView(
                    downloadList: downloadSeries,
                    uploadList: uploadSeries,
                    useBitUnit: useBitUnit
                )
                .equatable()

                if isNetNATActive {
                    HStack(spacing: 5) {
                        Image(systemName: "bolt.horizontal")
                            .font(.caption2)
                        Text("已开启 NetNAT 硬件加速，硬件直通流量可能不计入实时速率。")
                            .font(.caption2)
                            .lineLimit(2)
                    }
                    .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func rateDirectionBadge(color: Color, arrow: String, value: String) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)
            Text("\(arrow) \(value)")
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(.primary)
                .lineLimit(1)
        }
    }
}

private struct NetworkQualityRateChartView: View, Equatable {
    let downloadList: [Double]
    let uploadList: [Double]
    let useBitUnit: Bool

    private var pointCount: Int {
        max(downloadList.count, uploadList.count)
    }

    var body: some View {
        if pointCount >= 2 {
            let maxPeak = max(
                downloadList.max() ?? 0,
                uploadList.max() ?? 0,
                1024
            )
            let yMax = maxPeak * 1.18

            Chart {
                ForEach(Array(downloadList.enumerated()), id: \.offset) { idx, val in
                    AreaMark(
                        x: .value("时间", idx),
                        y: .value("下行", val),
                        series: .value("方向", "下行")
                    )
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.blue.opacity(0.26), .blue.opacity(0.02)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .interpolationMethod(.catmullRom)

                    LineMark(
                        x: .value("时间", idx),
                        y: .value("下行", val),
                        series: .value("方向", "下行")
                    )
                    .foregroundStyle(.blue)
                    .lineStyle(StrokeStyle(lineWidth: 1.8))
                    .interpolationMethod(.catmullRom)
                }

                ForEach(Array(uploadList.enumerated()), id: \.offset) { idx, val in
                    AreaMark(
                        x: .value("时间", idx),
                        y: .value("上行", val),
                        series: .value("方向", "上行")
                    )
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.green.opacity(0.18), .green.opacity(0.01)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .interpolationMethod(.catmullRom)

                    LineMark(
                        x: .value("时间", idx),
                        y: .value("上行", val),
                        series: .value("方向", "上行")
                    )
                    .foregroundStyle(.green)
                    .lineStyle(StrokeStyle(lineWidth: 1.5))
                    .interpolationMethod(.catmullRom)
                }
            }
            .chartYScale(domain: 0...yMax)
            .chartXAxis(.hidden)
            .chartYAxis {
                AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [2, 3]))
                        .foregroundStyle(Color.primary.opacity(0.08))
                    if let raw = value.as(Double.self) {
                        AxisValueLabel {
                            Text(NetworkQualityFormatters.rateString(raw, useBits: useBitUnit))
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.tertiary)
                        }
                    }
                }
            }
            .frame(height: 108)
            .animation(nil, value: downloadList)
            .animation(nil, value: uploadList)
        } else {
            HStack(spacing: 6) {
                ProgressView()
                    .controlSize(.mini)
                Text("正在采样实时吞吐曲线...")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            .frame(maxWidth: .infinity, minHeight: 108, alignment: .center)
            .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
    }
}

// MARK: - Card 4: Bufferbloat Speedtest Dashboard (Dual Trend Charts + Controls)

private struct NetworkQualitySpeedtestCard: View {
    let speedtest: NetworkQualitySpeedtestMetrics?
    let isMonitoringEnabled: Bool
    let isOperationLocked: Bool
    let isTriggering: Bool
    let onStart: () -> Void
    let onStop: () -> Void

    private var isRunning: Bool {
        speedtest?.state?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "running"
    }

    private var stateTone: StatusBadgeView.StatusTone {
        switch (speedtest?.state ?? "idle").trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "running": return .accent
        case "success": return .positive
        case "failed": return .critical
        default: return .neutral
        }
    }

    private var bufferbloatTone: StatusBadgeView.StatusTone {
        guard let grade = speedtest?.displayBufferbloat?.uppercased() else { return .neutral }
        if grade == "A+" || grade == "A" { return .positive }
        if grade == "B" || grade == "C" { return .warning }
        return .critical
    }

    private var validDownloadPoints: [Double] {
        (speedtest?.downloadList ?? []).filter { $0 >= 0 }
    }

    private var validUploadPoints: [Double] {
        (speedtest?.uploadList ?? []).filter { $0 >= 0 }
    }

    var body: some View {
        SectionCardView(
            title: "缓冲膨胀测速 (Bufferbloat Speedtest)",
            systemImage: "gauge.with.dots.needle.33percent",
            subtitle: "测量满载上下行带宽、测速延迟及缓冲膨胀等级（单次测速超时约 60 秒）。",
            headerAccessory: {
                HStack(spacing: 8) {
                    if let speedtest {
                        StatusBadgeView(text: speedtest.localizedStateLabel, tone: stateTone)
                    }

                    if isRunning {
                        Button(role: .destructive, action: onStop) {
                            if isTriggering {
                                HStack(spacing: 6) {
                                    ProgressView().controlSize(.small)
                                    Text("正在停止...")
                                }
                            } else {
                                Label("停止测速", systemImage: "stop.circle.fill")
                            }
                        }
                        .buttonStyle(.bordered)
                        .disabled(isOperationLocked || !isMonitoringEnabled || isTriggering)
                    } else {
                        Button(action: onStart) {
                            if isTriggering {
                                HStack(spacing: 6) {
                                    ProgressView().controlSize(.small)
                                    Text("正在发起测速...")
                                }
                            } else {
                                Label("开始网络质量测速", systemImage: "play.circle.fill")
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(isOperationLocked || !isMonitoringEnabled || isTriggering)
                    }
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 14) {
                if !isMonitoringEnabled {
                    Text("请先开启并保存上方的“网络质量持续监测”后再运行缓冲膨胀测速。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 260), spacing: 14, alignment: .top)],
                    alignment: .leading,
                    spacing: 14
                ) {
                    NetworkQualitySpeedtestMetricTile(
                        title: "测速下行",
                        value: speedtest?.download,
                        samples: validDownloadPoints,
                        tint: .blue,
                        icon: "arrow.down.circle.fill"
                    )
                    .equatable()

                    NetworkQualitySpeedtestMetricTile(
                        title: "测速上行",
                        value: speedtest?.upload,
                        samples: validUploadPoints,
                        tint: .green,
                        icon: "arrow.up.circle.fill"
                    )
                    .equatable()
                }

                HStack(spacing: 16) {
                    HStack(spacing: 6) {
                        Image(systemName: "timer")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("测速延迟")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(NetworkQualityFormatters.msString(speedtest?.ping))
                            .font(.callout.weight(.semibold).monospacedDigit())
                    }

                    Divider()
                        .frame(height: 14)

                    HStack(spacing: 6) {
                        Image(systemName: "waveform.path.ecg")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("缓冲膨胀等级")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if let grade = speedtest?.displayBufferbloat {
                            StatusBadgeView(text: grade, tone: bufferbloatTone)
                        } else {
                            Text("--")
                                .font(.callout.weight(.semibold).monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }

                    Spacer()

                    if !isRunning {
                        Button("停止测速", action: onStop)
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(isOperationLocked || !isMonitoringEnabled || isTriggering)
                            .opacity(0.85)
                    }
                }
                .padding(.top, 2)
            }
        }
    }
}

private struct NetworkQualitySpeedtestMetricTile: View, Equatable {
    let title: String
    let value: Double?
    let samples: [Double]
    let tint: Color
    let icon: String

    private var formattedSpeed: String {
        guard let value, value >= 0 else { return "--" }
        return String(format: "%.1f", value)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center) {
                Label(title, systemImage: icon)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                Spacer()
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(formattedSpeed)
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(value != nil ? .primary : .secondary)
                    Text("Mbps")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }

            if samples.count >= 2, (samples.max() ?? 0) > 0 {
                let peak = max(samples.max() ?? 1, 1) * 1.18
                Chart {
                    ForEach(Array(samples.enumerated()), id: \.offset) { idx, mbps in
                        AreaMark(
                            x: .value("采样", idx),
                            y: .value("速率", mbps)
                        )
                        .foregroundStyle(
                            LinearGradient(
                                colors: [tint.opacity(0.28), tint.opacity(0.02)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .interpolationMethod(.catmullRom)

                        LineMark(
                            x: .value("采样", idx),
                            y: .value("速率", mbps)
                        )
                        .foregroundStyle(tint)
                        .lineStyle(StrokeStyle(lineWidth: 2))
                        .interpolationMethod(.catmullRom)
                    }
                }
                .chartYScale(domain: 0...peak)
                .chartXAxis(.hidden)
                .chartYAxis {
                    AxisMarks(position: .trailing, values: .automatic(desiredCount: 2)) { mark in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [2, 3]))
                            .foregroundStyle(Color.primary.opacity(0.07))
                        if let raw = mark.as(Double.self) {
                            AxisValueLabel {
                                Text(String(format: "%.0f", raw))
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.tertiary)
                            }
                        }
                    }
                }
                .frame(height: 68)
                .animation(nil, value: samples)
            } else {
                HStack {
                    Text("暂无测速曲线数据")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
                .frame(maxWidth: .infinity, minHeight: 68, alignment: .center)
                .background(Color.primary.opacity(0.025), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
        }
        .padding(12)
        .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Color.primary.opacity(0.06), lineWidth: 1)
        )
    }
}

// MARK: - Shared Formatting & Semantic Palette

private enum NetworkQualityFormatters {
    static func msString(_ val: Double?) -> String {
        guard let val, val >= 0 else { return "--" }
        return String(format: "%.1f ms", val)
    }

    static func packetLossString(_ loss: Double?) -> String {
        guard let loss else { return "--" }
        let clamped = max(0, loss)
        if clamped == 0 {
            return "0.0%"
        }
        return clamped < 1 ? String(format: "%.2f%%", clamped) : String(format: "%.1f%%", clamped)
    }

    static func rateString(_ bytesPerSec: Double?, useBits: Bool) -> String {
        guard let bytesPerSec, bytesPerSec >= 0 else { return "--" }
        return ClientsValidation.formatSpeed(Int64(bytesPerSec.rounded()), useBits: useBits)
    }
}

private enum NetworkQualityPalette {
    static func scoreColor(_ score: Double) -> Color {
        if score >= 80 { return .green }
        if score >= 65 { return .orange }
        return .red
    }

    static func metricScoreColor(_ score: Double) -> Color {
        if score >= 85 { return .green }
        if score >= 65 { return .orange }
        return .red
    }

    static func latencyColor(_ value: Double?, warning: Double, danger: Double) -> Color {
        guard let value, value >= 0 else { return .secondary }
        if value > danger { return .red }
        if value > warning { return .orange }
        return .green
    }
}
