import SwiftUI

struct NetworkQualityView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: NetworkF211ViewModel

    @State private var draftEnabled: Bool = false
    @State private var draftPingAddress: String = ""
    @State private var draftDNSProbeDomain: String = ""
    @State private var validationError: String?

    private var reloadTrigger: NetworkReloadTrigger {
        NetworkReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var isOperationLocked: Bool {
        !viewModel.isRouterMode || viewModel.isSavingNetworkQuality
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingNetworkQuality && !viewModel.hasLoadedNetworkQuality,
            errorMessage: viewModel.hasLoadedNetworkQuality ? nil : viewModel.networkQualityErrorMessage,
            retryAction: {
                await viewModel.loadNetworkQualityData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
            }
        ) {
            PageScrollContainer(maxWidth: .standard) {
                NetworkNonRouterModeBanner(
                    systemStatus: viewModel.systemStatus,
                    featureName: "网络质量监测",
                    checkTapS2s: false
                )

                    SectionCardView(
                        title: "持续网络质量监测设置",
                        systemImage: "antenna.radiowaves.left.and.right",
                        subtitle: "配置外网连通性探测目标与 DNS 解析探针域名。",
                        showsContent: draftEnabled,
                        headerAccessory: {
                            HStack(spacing: 8) {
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
                        VStack(alignment: .leading, spacing: 14) {
                            VStack(alignment: .leading, spacing: 10) {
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
                                    }
                                }
                                TextField("例如 baidu.com 或 cloudflare.com", text: $draftPingAddress)
                                    .textFieldStyle(.roundedBorder)
                                    .font(.system(.body, design: .monospaced))
                                    .disabled(isOperationLocked)
                            }

                            VStack(alignment: .leading, spacing: 10) {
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
                                    }
                                }
                                TextField("例如 baidu.com 或 google.com", text: $draftDNSProbeDomain)
                                    .textFieldStyle(.roundedBorder)
                                    .font(.system(.body, design: .monospaced))
                                    .disabled(isOperationLocked)
                            }

                            if let validationError {
                                Text(validationError)
                                    .font(.callout)
                                    .foregroundStyle(.red)
                            }

                            HStack {
                                StatusBadgeView(
                                    text: viewModel.networkQualityConfig.enabled ? "监测运行中" : "监测已关闭",
                                    tone: viewModel.networkQualityConfig.enabled ? .positive : .neutral
                                )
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

                    bufferbloatSpeedtestCard
                    telemetryPreviewCard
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

    private var bufferbloatSpeedtestCard: some View {
        SectionCardView(
            title: "缓冲膨胀测速 (Bufferbloat Speedtest)",
            systemImage: "gauge.with.dots.needle.33percent",
            subtitle: "触发路由器执行网络质量与缓冲膨胀测速（单次测速超时约 60 秒）。"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                if !viewModel.networkQualityConfig.enabled {
                    Text("请先开启并保存上方的“网络质量持续监测”后再运行缓冲膨胀测速。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                HStack {
                    Button {
                        Task {
                            await viewModel.setNetworkQualitySpeedtest(enable: true)
                        }
                    } label: {
                        if viewModel.isTriggeringQualitySpeedtest {
                            HStack(spacing: 6) {
                                ProgressView().controlSize(.small)
                                Text("正在发起测速...")
                            }
                        } else {
                            Label("开始网络质量测速", systemImage: "play.circle.fill")
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(
                        isOperationLocked
                            || !viewModel.networkQualityConfig.enabled
                            || viewModel.isTriggeringQualitySpeedtest
                            || viewModel.networkQualityStatus?.speedtest?.state?.lowercased() == "running"
                    )

                    Button("停止测速") {
                        Task {
                            await viewModel.setNetworkQualitySpeedtest(enable: false)
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(isOperationLocked || !viewModel.networkQualityConfig.enabled || viewModel.isTriggeringQualitySpeedtest)

                    Spacer()
                }
            }
        }
    }

    private var telemetryPreviewCard: some View {
        SectionCardView(
            title: "实时质量指标",
            systemImage: "waveform.path.ecg.rectangle",
            subtitle: "展示质量评分、响应延迟、可靠性丢包与实时速率指标。",
            headerAccessory: {
                if viewModel.networkQualityConfig.enabled {
                    StatusBadgeView(
                        text: viewModel.isNetworkQualitySubscribed ? "实时通道已连接" : "实时通道未连接",
                        tone: viewModel.isNetworkQualitySubscribed ? .positive : .neutral
                    )
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 12) {
                if viewModel.isNetNATActive {
                    NetworkWarningBanner(
                        tone: .info,
                        title: "已启用网络加速 (NetNAT)",
                        message: "硬件加速路径下部分流量不经过内核慢路径统计，实时速率读数可能偏低或不可见。"
                    )
                }

                if let streamError = viewModel.networkQualityStreamErrorMessage, !streamError.isEmpty {
                    InlineBannerView(tone: .warning, title: "", message: "实时通道异常：\(streamError)")
                }

                if let status = viewModel.networkQualityStatus {
                    HStack(spacing: 12) {
                        StatusBadgeView(
                            text: status.scoreGradeLabel,
                            tone: (status.score ?? 0) >= 80 ? .positive : ((status.score ?? 0) >= 65 ? .warning : .critical)
                        )
                        if let score = status.score {
                            Text(String(format: "综合评分：%.0f", score))
                                .font(.headline.monospacedDigit())
                        }
                    }

                    if let resp = status.responsiveness {
                        Divider()
                        if let respScore = resp.score {
                            KeyValueRow(label: "响应性评分", value: String(format: "%.0f", respScore), monospaced: true)
                        }
                        KeyValueRow(label: "WAN 网关延迟", value: formatMs(resp.wanGatewayLatency), monospaced: true)
                        KeyValueRow(label: "互联网延迟", value: formatMs(resp.internetLatency), monospaced: true)
                        KeyValueRow(label: "DNS 解析延迟", value: formatMs(resp.dnsLookupLatency), monospaced: true)
                        if let typical = resp.typicalLatency {
                            KeyValueRow(label: "典型延迟", value: formatMs(typical), monospaced: true)
                        }
                        if let worst = resp.worstLatency {
                            KeyValueRow(label: "最差延迟", value: formatMs(worst), monospaced: true)
                        }
                        KeyValueRow(label: "抖动 (Jitter)", value: formatMs(resp.jitterLatency), monospaced: true)
                    }

                    if let rel = status.reliability {
                        Divider()
                        if let relScore = rel.score {
                            KeyValueRow(label: "可靠性评分", value: String(format: "%.0f", relScore), monospaced: true)
                        }
                        KeyValueRow(label: "可靠性状态", value: rel.localizedStatusLabel)
                        if let loss = rel.packetLossPercent {
                            KeyValueRow(label: "丢包率", value: formatPacketLoss(loss), monospaced: true)
                        }
                    }

                    if let rate = status.rate {
                        Divider()
                        KeyValueRow(label: "实时下行速率", value: formatBytesPerSecond(rate.effectiveDownloadCurrent), monospaced: true)
                        KeyValueRow(label: "实时上行速率", value: formatBytesPerSecond(rate.effectiveUploadCurrent), monospaced: true)
                        KeyValueRow(label: "实时总速率", value: formatBytesPerSecond(rate.effectiveTotalCurrent), monospaced: true)
                    }

                    if let st = status.speedtest {
                        Divider()
                        KeyValueRow(label: "测速状态", value: st.localizedStateLabel)
                        if let down = st.download, down >= 0 {
                            KeyValueRow(label: "测速下行", value: String(format: "%.1f Mbps", down), monospaced: true)
                        }
                        if let up = st.upload, up >= 0 {
                            KeyValueRow(label: "测速上行", value: String(format: "%.1f Mbps", up), monospaced: true)
                        }
                        if let ping = st.ping, ping > 0 {
                            KeyValueRow(label: "测速延迟", value: formatMs(ping), monospaced: true)
                        }
                        if let bloat = st.displayBufferbloat {
                            KeyValueRow(label: "缓冲膨胀等级", value: bloat, monospaced: true)
                        }
                    }
                } else if viewModel.networkQualityConfig.enabled {
                    if viewModel.isNetworkQualitySubscribed {
                        HStack(spacing: 10) {
                            ProgressView()
                                .controlSize(.small)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("正在接收实时质量指标...")
                                    .font(.callout.weight(.medium))
                                Text("路由器每秒推送一次延迟、丢包率与实时速率数据，请稍候。")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 8)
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
                            ? "请点击上方「应用」启动持续监测，启用后系统将实时刷新响应延迟、丢包率与上下行速率。"
                            : "开启上方“网络质量持续监测”并应用后，系统将实时刷新响应延迟、丢包率与上下行速率。"
                    )
                }
            }
        }
    }

    private func formatMs(_ val: Double?) -> String {
        guard let val, val >= 0 else { return "--" }
        return String(format: "%.1f ms", val)
    }

    private func formatPacketLoss(_ loss: Double) -> String {
        let clamped = max(0, loss)
        if clamped == 0 {
            return "0.0%"
        }
        return clamped < 1 ? String(format: "%.2f%%", clamped) : String(format: "%.1f%%", clamped)
    }

    private func formatBytesPerSecond(_ bytesPerSec: Double?) -> String {
        guard let bytesPerSec, bytesPerSec >= 0 else { return "--" }
        return ClientsValidation.formatSpeed(Int64(bytesPerSec.rounded()), useBits: false)
    }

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
