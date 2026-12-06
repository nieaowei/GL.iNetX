import SwiftUI

struct NATAccelerationView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: NetworkF211ViewModel

    @State private var draftEnable: Bool = false
    @State private var draftActype: Int = 1
    @State private var draftWiFiReload: Bool = false

    private var reloadTrigger: NetworkReloadTrigger {
        NetworkReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var hasAstroWarpConflict: Bool {
        viewModel.netNATConfig.hasAstroWarpConflict(systemStatus: viewModel.systemStatus)
    }

    private var conflictDescriptions: [String] {
        viewModel.netNATConfig.activeConflictDescriptions(systemStatus: viewModel.systemStatus)
    }

    private var hasAnyConflictingFeature: Bool {
        !conflictDescriptions.isEmpty
    }

    private var isOperationLocked: Bool {
        !viewModel.isRouterMode || hasAstroWarpConflict || viewModel.isSavingNetNAT
    }

    private var isToggleDisabled: Bool {
        isOperationLocked || (hasAnyConflictingFeature && !viewModel.netNATConfig.enable)
    }

    private var hasChanges: Bool {
        draftEnable != viewModel.netNATConfig.enable
            || draftActype != viewModel.netNATConfig.actype
            || draftWiFiReload != viewModel.netNATConfig.wifiReload
    }

    private var isApplyDisabled: Bool {
        isOperationLocked || (hasAnyConflictingFeature && draftEnable) || !hasChanges
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingNetNAT && !viewModel.hasLoadedNetNAT,
            errorMessage: viewModel.hasLoadedNetNAT ? nil : viewModel.netNATErrorMessage,
            retryAction: {
                await viewModel.loadNetNATData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
            }
        ) {
            PageScrollContainer(maxWidth: .standard) {
                NetworkNonRouterModeBanner(
                    systemStatus: viewModel.systemStatus,
                    featureName: "网络加速 (NAT Acceleration)",
                    checkTapS2s: false
                )

                    if hasAstroWarpConflict {
                        NetworkWarningBanner(
                            tone: .critical,
                            title: "AstroWarp 正在运行，网络加速不可用",
                            message: "检测到 mptun 与 NAT 硬件加速存在冲突。如需开启网络加速，请先停止 AstroWarp 服务。"
                        )
                    } else {
                        if hasAnyConflictingFeature {
                            NetworkWarningBanner(
                                tone: .warning,
                                title: "检测到互斥功能已开启",
                                message: "当前已开启：\(conflictDescriptions.joined(separator: "、"))。网络加速与 DPI / QoS / SQM / 客户端限速互斥，开启网络加速前请先关闭这些功能。"
                            )
                        }

                        SectionCardView(
                            title: "网络加速 (NAT Offload)",
                            systemImage: "bolt.horizontal",
                            subtitle: "通过硬件或软件路径卸载 NAT 转发计算，显著提升千兆及以上带宽吞吐并降低 CPU 占用。",
                            showsContent: draftEnable,
                            headerAccessory: {
                                HStack(spacing: 8) {
                                    if viewModel.isSavingNetNAT {
                                        ProgressView()
                                            .controlSize(.small)
                                    }
                                    Toggle(
                                        "启用网络加速",
                                        isOn: Binding(
                                            get: { draftEnable },
                                            set: { newValue in
                                                draftEnable = newValue
                                                if !newValue && viewModel.netNATConfig.enable {
                                                    Task {
                                                        let ok = await viewModel.saveNetNATConfig(
                                                            enable: false,
                                                            actype: draftActype,
                                                            wifiReload: draftWiFiReload
                                                        )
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
                                    .disabled(isToggleDisabled)
                                }
                            }
                        ) {
                            VStack(alignment: .leading, spacing: 14) {
                                if draftEnable {
                                    let types = viewModel.netNATConfig.availableTypes
                                    if types.count > 1 {
                                        Picker("加速方式", selection: $draftActype) {
                                            ForEach(types) { type in
                                                Text(localizedDisplayString(type.title)).tag(type.rawValue)
                                            }
                                        }
                                        .pickerStyle(.segmented)
                                        .disabled(isOperationLocked)
                                    } else if let sole = types.first {
                                        KeyValueRow(label: "加速模式", value: sole.title)
                                    }

                                    Toggle("应用时重载无线接口 (Wi-Fi Reload)", isOn: $draftWiFiReload)
                                        .disabled(isOperationLocked)
                                }

                                HStack {
                                    StatusBadgeView(
                                        text: viewModel.netNATConfig.enable
                                            ? "已开启 · \((NetworkNetNATType(rawValue: viewModel.netNATConfig.actype) ?? .hardware).title)"
                                            : "已关闭",
                                        tone: viewModel.netNATConfig.enable ? .positive : .neutral
                                    )
                                    if viewModel.netNATConfig.dpiEnabled {
                                        StatusBadgeView(text: "DPI 引擎就绪", tone: .accent)
                                    }
                                    Spacer()
                                    SaveActionButton(
                                        title: "应用",
                                        savingTitle: "正在保存...",
                                        isSaving: viewModel.isSavingNetNAT,
                                        isDisabled: isApplyDisabled
                                    ) {
                                        await viewModel.saveNetNATConfig(
                                            enable: draftEnable,
                                            actype: draftActype,
                                            wifiReload: draftWiFiReload
                                        )
                                    }
                                }
                            }
                        }
                    }
            }
        }
        .navigationTitle("网络加速")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if viewModel.isRefreshingNetNAT {
                    ProgressView()
                        .controlSize(.small)
                }
                Button {
                    Task {
                        await viewModel.loadNetNATData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
                    }
                } label: {
                    Label("刷新", systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.isLoadingNetNAT || viewModel.isRefreshingNetNAT)
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            await viewModel.loadNetNATData(
                systemInfo: appViewModel.systemInfo,
                isBackgroundRefresh: viewModel.hasLoadedNetNAT
            )
            syncDraftFromConfig()
        }
        .onChange(of: viewModel.netNATConfig) { _, _ in
            syncDraftFromConfig()
        }
    }

    private func syncDraftFromConfig() {
        let cfg = viewModel.netNATConfig
        draftEnable = cfg.enable
        draftActype = cfg.actype
        draftWiFiReload = cfg.wifiReload
    }
}

// MARK: - Combined NAT & UPnP View

struct NATAndUPnPView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: NetworkF211ViewModel

    private var reloadTrigger: NetworkReloadTrigger {
        NetworkReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var isRefreshingAny: Bool {
        viewModel.isRefreshingNetAdvanced || viewModel.isRefreshingUPnP
    }

    private var isRefreshDisabled: Bool {
        (viewModel.isLoadingNetAdvanced || viewModel.isRefreshingNetAdvanced || viewModel.isSettlingNetAdvanced)
            && (viewModel.isLoadingUPnP || viewModel.isRefreshingUPnP)
    }

    var body: some View {
        PageScrollContainer(maxWidth: .standard, spacing: 18) {
            NetworkNonRouterModeBanner(
                systemStatus: viewModel.systemStatus,
                featureName: "NAT 与 UPnP",
                checkTapS2s: false
            )

            NATAdvancedSectionView(appViewModel: appViewModel, viewModel: viewModel)
            UPnPSectionView(appViewModel: appViewModel, viewModel: viewModel)
        }
        .navigationTitle("NAT 与 UPnP")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                ToolbarRefreshControls(
                    isRefreshing: isRefreshingAny,
                    isDisabled: isRefreshDisabled
                ) {
                    await reloadAll(isBackgroundRefresh: nil)
                }
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            await reloadAll(isBackgroundRefresh: nil)
        }
        .onDisappear {
            viewModel.stopUPnPMappingPolling()
            appViewModel.setUnsavedChanges(false, forPage: "NAT 与 UPnP")
        }
    }

    private func reloadAll(isBackgroundRefresh: Bool?) async {
        let info = appViewModel.systemInfo
        let shouldReloadNAT = !viewModel.isLoadingNetAdvanced
            && !viewModel.isRefreshingNetAdvanced
            && !viewModel.isSettlingNetAdvanced
        let shouldReloadUPnP = !viewModel.isLoadingUPnP && !viewModel.isRefreshingUPnP
        let natBackground = isBackgroundRefresh ?? viewModel.hasLoadedNetAdvanced
        let upnpBackground = isBackgroundRefresh ?? viewModel.hasLoadedUPnP

        async let natTask: Void = {
            guard shouldReloadNAT else { return }
            await viewModel.loadNetAdvancedData(
                systemInfo: info,
                isBackgroundRefresh: natBackground
            )
        }()
        async let upnpTask: Void = {
            guard shouldReloadUPnP else { return }
            await viewModel.loadUPnPData(
                systemInfo: info,
                isBackgroundRefresh: upnpBackground
            )
        }()
        _ = await (natTask, upnpTask)
    }
}

// MARK: - NAT & SIP ALG Section View

struct NATAdvancedSectionView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: NetworkF211ViewModel

    @State private var draftNATEnable: Bool = false
    @State private var draftSIPEnable: Bool = false

    private var isOperationLocked: Bool {
        !viewModel.isRouterMode || viewModel.isSavingNetAdvanced || viewModel.isSettlingNetAdvanced
    }

    private var hasChanges: Bool {
        viewModel.hasLoadedNetAdvanced && (
            draftNATEnable != viewModel.netAdvanceConfig.isFullConeNATEnabled
                || draftSIPEnable != viewModel.netAdvanceConfig.isSIPALGEnabled
        )
    }

    private var shouldWarnUnsavedChanges: Bool {
        hasChanges && !viewModel.isSavingNetAdvanced && !viewModel.isSettlingNetAdvanced
    }

    var body: some View {
        Group {
            if viewModel.isLoadingNetAdvanced && !viewModel.hasLoadedNetAdvanced {
                SectionCardView(
                    title: "Full Cone NAT 与 SIP ALG",
                    systemImage: "slider.horizontal.3",
                    subtitle: "控制端口地址转换类型以及 VoIP/SIP 协议应用层网关穿透。",
                    showsContent: false,
                    headerAccessory: {
                        ProgressView()
                            .controlSize(.small)
                    }
                ) {
                    EmptyView()
                }
            } else if !viewModel.hasLoadedNetAdvanced, let errorMessage = viewModel.netAdvancedErrorMessage {
                SectionCardView(
                    title: "Full Cone NAT 与 SIP ALG",
                    systemImage: "slider.horizontal.3",
                    subtitle: "控制端口地址转换类型以及 VoIP/SIP 协议应用层网关穿透。"
                ) {
                    InlineBannerView(
                        tone: .critical,
                        title: "加载 NAT 穿透配置失败",
                        message: errorMessage,
                        actionTitle: "重试"
                    ) {
                        Task {
                            await viewModel.loadNetAdvancedData(
                                systemInfo: appViewModel.systemInfo,
                                isBackgroundRefresh: false
                            )
                            syncDraftFromConfig()
                        }
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    if viewModel.isSettlingNetAdvanced {
                        NetworkWarningBanner(
                            tone: .info,
                            title: "正在应用 NAT / SIP ALG 设置",
                            message: "路由器需要约 2 秒完成防火墙连接跟踪模块重载。"
                        )
                    }

                    SectionCardView(
                        title: "Full Cone NAT 与 SIP ALG",
                        systemImage: "slider.horizontal.3",
                        subtitle: "控制端口地址转换类型以及 VoIP/SIP 协议应用层网关穿透。"
                    ) {
                        VStack(alignment: .leading, spacing: 16) {
                            VStack(alignment: .leading, spacing: 4) {
                                Toggle("启用 Full Cone NAT (全锥形 NAT)", isOn: $draftNATEnable)
                                    .disabled(isOperationLocked)
                                Text("改善 P2P 下载、在线联机游戏主机 (NAT Type A/Open) 的端到端连接成功率。")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }

                            Divider()

                            VStack(alignment: .leading, spacing: 4) {
                                Toggle("启用 SIP ALG", isOn: $draftSIPEnable)
                                    .disabled(isOperationLocked)
                                Text("协助传统 SIP/VoIP 终端穿透 NAT；若使用现代 WebRTC/STUN 或云 PBX 遇到单通/断线问题，建议关闭。")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }

                            HStack {
                                StatusBadgeView(
                                    text: viewModel.netAdvanceConfig.isFullConeNATEnabled ? "Full Cone NAT 已开启" : "对称 NAT (默认)",
                                    tone: viewModel.netAdvanceConfig.isFullConeNATEnabled ? .positive : .neutral
                                )
                                StatusBadgeView(
                                    text: viewModel.netAdvanceConfig.isSIPALGEnabled ? "SIP ALG 已开启" : "SIP ALG 已关闭",
                                    tone: viewModel.netAdvanceConfig.isSIPALGEnabled ? .accent : .neutral
                                )
                                Spacer()
                                SaveActionButton(
                                    title: "应用",
                                    savingTitle: viewModel.isSettlingNetAdvanced ? "生效中..." : "正在保存...",
                                    isSaving: viewModel.isSavingNetAdvanced || viewModel.isSettlingNetAdvanced,
                                    isDisabled: isOperationLocked || !hasChanges
                                ) {
                                    await viewModel.saveNetAdvancedConfig(
                                        natEnable: draftNATEnable,
                                        sipEnable: draftSIPEnable
                                    )
                                }
                            }
                        }
                    }
                }
            }
        }
        .onAppear {
            syncDraftFromConfig()
        }
        .onChange(of: viewModel.netAdvanceConfig) { _, _ in
            syncDraftFromConfig()
        }
        .onChange(of: viewModel.hasLoadedNetAdvanced) { _, loaded in
            if loaded {
                syncDraftFromConfig()
            }
        }
        .onChange(of: shouldWarnUnsavedChanges) { _, dirty in
            appViewModel.setUnsavedChanges(dirty, forPage: "NAT 与 UPnP")
        }
        .onDisappear {
            appViewModel.setUnsavedChanges(false, forPage: "NAT 与 UPnP")
        }
    }

    private func syncDraftFromConfig() {
        draftNATEnable = viewModel.netAdvanceConfig.isFullConeNATEnabled
        draftSIPEnable = viewModel.netAdvanceConfig.isSIPALGEnabled
    }
}

// MARK: - Standalone Legacy Wrapper (kept for direct previews/tests if needed)

struct NATAdvancedView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: NetworkF211ViewModel

    var body: some View {
        NATAndUPnPView(appViewModel: appViewModel, viewModel: viewModel)
    }
}
