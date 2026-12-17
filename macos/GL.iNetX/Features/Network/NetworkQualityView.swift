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
                    featureName: L10n.Network.Quality.networkQualityMonitor,
                    checkTapS2s: false
                )

                monitoringConfigCard

                if let streamError = viewModel.networkQualityStreamErrorMessage, !streamError.isEmpty {
                    InlineBannerView(tone: .warning, title: "", message: L10n.Network.Quality.realTimeStreamError(streamError))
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
        .navigationTitle(L10n.Common.networkQuality)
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
                    Label(L10n.Common.refresh, systemImage: "arrow.clockwise")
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
            title: L10n.Network.Quality.continuousNetworkQualityMonitoringSettings,
            systemImage: "antenna.radiowaves.left.and.right",
            subtitle: L10n.Network.Quality.configureWanConnectivityProbeTargets,
            showsContent: draftEnabled,
            headerAccessory: {
                HStack(spacing: 8) {
                    StatusBadgeView(
                        text: viewModel.networkQualityConfig.enabled ? L10n.Network.Quality.monitoringActive : L10n.Network.Quality.monitoringOff,
                        tone: viewModel.networkQualityConfig.enabled ? .positive : .neutral
                    )
                    if viewModel.isSavingNetworkQuality {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Toggle(
                        L10n.Network.Quality.enableContinuousNetworkMonitoring,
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
                            Text(L10n.Network.Quality.pingTarget)
                                .font(.callout.weight(.medium))
                            Spacer()
                            if !viewModel.networkQualityConfig.presetTargets.isEmpty {
                                Menu(L10n.Network.Quality.presetTargets) {
                                    ForEach(viewModel.networkQualityConfig.presetTargets) { target in
                                        Button(L10n.verbatim("\(target.name) (\(target.value))")) {
                                            draftPingAddress = target.value
                                        }
                                    }
                                }
                                .controlSize(.small)
                            }
                        }
                        TextField(L10n.Network.Quality.eGBaiduComCloudflare, text: $draftPingAddress)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(.body, design: .monospaced))
                            .disabled(isOperationLocked)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(L10n.Network.Quality.dnsProbeDomain)
                                .font(.callout.weight(.medium))
                            Spacer()
                            if !viewModel.networkQualityConfig.presetTargets.isEmpty {
                                Menu(L10n.Network.Quality.presetDomains) {
                                    ForEach(viewModel.networkQualityConfig.presetTargets) { target in
                                        Button(L10n.verbatim("\(target.name) (\(target.value))")) {
                                            draftDNSProbeDomain = target.value
                                        }
                                    }
                                }
                                .controlSize(.small)
                            }
                        }
                        TextField(L10n.Network.Quality.eGBaiduComGoogle, text: $draftDNSProbeDomain)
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
                        Label(L10n.Network.Quality.clickApplyRightStartContinuous, systemImage: "info.circle")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    SaveActionButton(
                        title: L10n.Common.apply,
                        savingTitle: L10n.Common.saving,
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
            title: L10n.Network.Quality.realTimeQualityMetrics,
            systemImage: "waveform.path.ecg.rectangle",
            subtitle: L10n.Network.Quality.displaysOverallScoreResponseLatency,
            headerAccessory: {
                if viewModel.networkQualityConfig.enabled {
                    StatusBadgeView(
                        text: viewModel.isNetworkQualitySubscribed ? L10n.Common.liveChannelConnected : L10n.Common.liveChannelDisconnected,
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
                            Text(L10n.Network.Quality.receivingRealTimeQualityMetrics)
                                .font(.callout.weight(.medium))
                            Text(L10n.Network.Quality.routerPushesLatencyPacketLoss)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 10)
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        EmptyInlineStateView(
                            title: L10n.Network.Quality.realTimeMonitorStreamDisconnected,
                            systemImage: "waveform.path.ecg",
                            description: L10n.Network.Quality.clickBelowResubscribeRouterS
                        )
                        Button {
                            viewModel.startNetworkQualitySubscription(forceRestart: true)
                        } label: {
                            Label(L10n.Network.Quality.reconnect, systemImage: "arrow.triangle.2.circlepath")
                        }
                        .buttonStyle(.bordered)
                    }
                }
            } else {
                EmptyInlineStateView(
                    title: L10n.Network.Quality.noRealTimeQualityMetrics,
                    systemImage: "waveform.path.ecg",
                    description: draftEnabled
                        ? L10n.Network.Quality.clickApplyAboveStartContinuous
                        : L10n.Network.Quality.enableApplyContinuousNetworkQuality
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
                    Text(L10n.Network.Quality.networkQualityScore)
                        .font(.headline)
                    StatusBadgeView(text: status.scoreGradeLabel, tone: scoreTone)
                    StatusBadgeView(
                        text: isSubscribed ? L10n.Network.Quality.live : L10n.Common.liveChannelDisconnected,
                        tone: isSubscribed ? .positive : .neutral,
                        systemImage: isSubscribed ? "dot.radiowaves.left.and.right" : "wifi.slash"
                    )
                }

                FlowLayout(spacing: 14, lineSpacing: 4) {
                    Label(
                        L10n.Network.Quality.internetTarget(config.ethernetPingAddress.isEmpty ? "--" : config.ethernetPingAddress),
                        systemImage: "network"
                    )
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)

                    Label(
                        L10n.Network.Quality.dnsProbe(config.dnsProbeDomain.isEmpty ? "--" : config.dnsProbeDomain),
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
                label: L10n.Network.Quality.responsiveness,
                value: respScore.map { String(format: "%.0f", $0) } ?? "--",
                tint: respScore.map { NetworkQualityPalette.metricScoreColor($0) } ?? .secondary
            )
            kpiTile(
                label: L10n.Network.Quality.reliability,
                value: relScore.map { String(format: "%.0f", $0) } ?? "--",
                tint: relScore.map { NetworkQualityPalette.metricScoreColor($0) } ?? .secondary
            )
            kpiTile(
                label: L10n.Network.Quality.realTimeTotalRate,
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
                Text(L10n.verbatim("/ 100"))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 78, height: 78)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.Network.Quality.overallScore(Int(score.rounded())))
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
            title: L10n.Network.Quality.responsiveness,
            systemImage: "bolt.horizontal.circle",
            subtitle: L10n.Network.Quality.gatewayInternetDnsLookupLatency,
            minHeight: 236,
            headerAccessory: {
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(responsiveness?.score.map { String(format: "%.0f", $0) } ?? "--")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(NetworkQualityPalette.metricScoreColor(score))
                    Text(L10n.verbatim("/ 100"))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 9) {
                    latencyBarRow(
                        label: L10n.Network.Quality.wanGatewayLatency,
                        value: responsiveness?.wanGatewayLatency,
                        warning: 15,
                        danger: 50
                    )
                    latencyBarRow(
                        label: L10n.Network.Quality.internetLatency,
                        value: responsiveness?.internetLatency,
                        warning: 80,
                        danger: 200
                    )
                    latencyBarRow(
                        label: L10n.Network.Quality.dnsResolutionLatency,
                        value: responsiveness?.dnsLookupLatency,
                        warning: 60,
                        danger: 150
                    )
                }

                Divider()

                HStack(spacing: 8) {
                    summaryPill(
                        label: L10n.Network.Quality.typicalLatency,
                        value: responsiveness?.typicalLatency,
                        warning: 100,
                        danger: 200
                    )
                    summaryPill(
                        label: L10n.Network.Quality.worstLatency,
                        value: responsiveness?.worstLatency,
                        warning: 80,
                        danger: 200
                    )
                    summaryPill(
                        label: L10n.Network.Quality.jitter,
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
            title: L10n.Network.Quality.reliability,
            systemImage: "checkmark.shield",
            subtitle: L10n.Network.Quality.connectionStabilityPacketLossTimeline,
            minHeight: 236,
            headerAccessory: {
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(reliability?.score.map { String(format: "%.0f", $0) } ?? "--")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(NetworkQualityPalette.metricScoreColor(score))
                    Text(L10n.verbatim("/ 100"))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text(L10n.Network.Quality.connectionStatus)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(reliability?.localizedStatusLabel ?? "--")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(statusColor)
                    }

                    NetworkQualityHistorySegmentsBar(
                        segments: normalizedSlots(reliability?.status),
                        metricTitle: L10n.Network.Quality.connectionStatus
                    )
                    .equatable()
                }

                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text(L10n.Network.Quality.packetLoss)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(NetworkQualityFormatters.packetLossString(reliability?.packetLossPercent))
                            .font(.caption.weight(.semibold).monospacedDigit())
                            .foregroundStyle(reliability?.packetLossPercent != nil ? packetLossColor : .secondary)
                    }

                    NetworkQualityHistorySegmentsBar(
                        segments: normalizedSlots(reliability?.packetLoss),
                        metricTitle: L10n.Network.Quality.packetLoss
                    )
                    .equatable()
                }

                VStack(spacing: 6) {
                    HStack {
                        Text(L10n.Network.Quality.n30MinAgo)
                        Spacer()
                        Text(L10n.Network.Quality.nowV2)
                    }
                    .font(.caption2)
                    .foregroundStyle(.tertiary)

                    HStack(spacing: 10) {
                        legendDot(color: .green, label: L10n.Network.Quality.normal)
                        legendDot(color: .orange, label: L10n.Network.Quality.fluctuating)
                        legendDot(color: .red, label: L10n.Common.abnormal)
                        legendDot(color: Color.primary.opacity(0.16), label: L10n.Network.Quality.noData)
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
        .accessibilityLabel(L10n.Network.Quality.historyIntervals(metricTitle, segments.count))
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
        let timeText = minutesAgo == 0 ? L10n.Network.Quality.now : L10n.Network.Quality.mAgo(minutesAgo)
        let stateText: String = {
            switch state {
            case 0: return L10n.Network.Quality.normal
            case 1: return L10n.Network.Quality.slightJitter
            case 2: return L10n.Common.abnormal
            default: return L10n.Network.Quality.noSampleData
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
            title: L10n.Network.Quality.realTimeRate,
            systemImage: "arrow.up.arrow.down.circle",
            subtitle: L10n.Network.Quality.realTimeUploadDownloadThroughput,
            minHeight: 236,
            headerAccessory: {
                Button {
                    useBitUnit.toggle()
                } label: {
                    Text(useBitUnit ? L10n.verbatim("bps") : L10n.verbatim("B/s"))
                        .font(.caption2.weight(.semibold).monospaced())
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.primary.opacity(0.06), in: Capsule())
                }
                .buttonStyle(.plain)
                .help(L10n.Network.Quality.clickSwitchRateUnitB)
            }
        ) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(NetworkQualityFormatters.rateString(totalCurrent, useBits: useBitUnit))
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .monospacedDigit()
                        Text(L10n.Network.Quality.totalThroughput)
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
                        Text(L10n.Network.Quality.netnatHardwareAccelerationEnabledOffloaded)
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
            Text(L10n.verbatim("\(arrow) \(value)"))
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
                        x: .value(L10n.Common.time, idx),
                        y: .value(L10n.Common.downlink, val),
                        series: .value(L10n.Common.direction, L10n.Common.downlink)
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
                        x: .value(L10n.Common.time, idx),
                        y: .value(L10n.Common.downlink, val),
                        series: .value(L10n.Common.direction, L10n.Common.downlink)
                    )
                    .foregroundStyle(.blue)
                    .lineStyle(StrokeStyle(lineWidth: 1.8))
                    .interpolationMethod(.catmullRom)
                }

                ForEach(Array(uploadList.enumerated()), id: \.offset) { idx, val in
                    AreaMark(
                        x: .value(L10n.Common.time, idx),
                        y: .value(L10n.Common.uplink, val),
                        series: .value(L10n.Common.direction, L10n.Common.uplink)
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
                        x: .value(L10n.Common.time, idx),
                        y: .value(L10n.Common.uplink, val),
                        series: .value(L10n.Common.direction, L10n.Common.uplink)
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
                Text(L10n.Common.samplingRealTimeThroughputGraph)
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
            title: L10n.Network.Quality.bufferbloatSpeedtest,
            systemImage: "gauge.with.dots.needle.33percent",
            subtitle: L10n.Network.Quality.measuresLoadedDownloadUploadBandwidth,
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
                                    Text(L10n.Network.Quality.stopping)
                                }
                            } else {
                                Label(L10n.Network.Quality.stopSpeedTest, systemImage: "stop.circle.fill")
                            }
                        }
                        .buttonStyle(.bordered)
                        .disabled(isOperationLocked || !isMonitoringEnabled || isTriggering)
                    } else {
                        Button(action: onStart) {
                            if isTriggering {
                                HStack(spacing: 6) {
                                    ProgressView().controlSize(.small)
                                    Text(L10n.Network.Quality.startingSpeedTest)
                                }
                            } else {
                                Label(L10n.Network.Quality.startNetworkSpeedTest, systemImage: "play.circle.fill")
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
                    Text(L10n.Network.Quality.enableSaveContinuousNetworkQuality)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 260), spacing: 14, alignment: .top)],
                    alignment: .leading,
                    spacing: 14
                ) {
                    NetworkQualitySpeedtestMetricTile(
                        title: L10n.Network.Quality.downloadSpeed,
                        value: speedtest?.download,
                        samples: validDownloadPoints,
                        tint: .blue,
                        icon: "arrow.down.circle.fill"
                    )
                    .equatable()

                    NetworkQualitySpeedtestMetricTile(
                        title: L10n.Network.Quality.uploadSpeed,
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
                        Text(L10n.Network.Quality.speedtestPing)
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
                        Text(L10n.Network.Quality.bufferbloatGrade)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if let grade = speedtest?.displayBufferbloat {
                            StatusBadgeView(text: grade, tone: bufferbloatTone)
                        } else {
                            Text(L10n.verbatim("--"))
                                .font(.callout.weight(.semibold).monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }

                    Spacer()

                    if !isRunning {
                        Button(L10n.Network.Quality.stopSpeedTest, action: onStop)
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
                    Text(L10n.verbatim("Mbps"))
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }

            if samples.count >= 2, (samples.max() ?? 0) > 0 {
                let peak = max(samples.max() ?? 1, 1) * 1.18
                Chart {
                    ForEach(Array(samples.enumerated()), id: \.offset) { idx, mbps in
                        AreaMark(
                            x: .value(L10n.Network.Quality.sample, idx),
                            y: .value(L10n.Network.Quality.rate, mbps)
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
                            x: .value(L10n.Network.Quality.sample, idx),
                            y: .value(L10n.Network.Quality.rate, mbps)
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
                    Text(L10n.Network.Quality.noSpeedtestCurveDataYet)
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
