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
                    featureName: L10n.Network.natAcceleration,
                    checkTapS2s: false
                )

                    if hasAstroWarpConflict {
                        NetworkWarningBanner(
                            tone: .critical,
                            title: L10n.Network.NAT.astrowarpRunningNetworkAcceleration,
                            message: L10n.Network.NAT.conflictDetectedBetweenMptunNat
                        )
                    } else {
                        if hasAnyConflictingFeature {
                            NetworkWarningBanner(
                                tone: .warning,
                                title: L10n.Network.NAT.conflictingFeatureDetectedAsEnabled,
                                message: L10n.Network.NAT.currentlyEnabledNetworkAccelerationConflicts(conflictDescriptions.joined(separator: L10n.Common.listSeparator))
                            )
                        }

                        SectionCardView(
                            title: L10n.Network.NAT.natOffload,
                            systemImage: "bolt.horizontal",
                            subtitle: L10n.Network.NAT.offloadsNatForwardingViaHardware,
                            showsContent: draftEnable,
                            headerAccessory: {
                                HStack(spacing: 8) {
                                    if viewModel.isSavingNetNAT {
                                        ProgressView()
                                            .controlSize(.small)
                                    }
                                    Toggle(
                                        L10n.Network.NAT.enableNetworkAcceleration,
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
                                        Picker(L10n.Network.NAT.accelerationMode, selection: $draftActype) {
                                            ForEach(types) { type in
                                                Text(type.title).tag(type.rawValue)
                                            }
                                        }
                                        .pickerStyle(.segmented)
                                        .disabled(isOperationLocked)
                                    } else if let sole = types.first {
                                        KeyValueRow(label: L10n.Network.NAT.accelerationModeV2, value: sole.title)
                                    }

                                    Toggle(L10n.Network.NAT.reloadWifiInterfaceApplyWifi, isOn: $draftWiFiReload)
                                        .disabled(isOperationLocked)
                                }

                                HStack {
                                    StatusBadgeView(
                                        text: viewModel.netNATConfig.enable
                                            ? L10n.Network.on((NetworkNetNATType(rawValue: viewModel.netNATConfig.actype) ?? .hardware).title)
                                            : L10n.Common.off,
                                        tone: viewModel.netNATConfig.enable ? .positive : .neutral
                                    )
                                    if viewModel.netNATConfig.dpiEnabled {
                                        StatusBadgeView(text: L10n.Network.NAT.dpiEngineReady, tone: .accent)
                                    }
                                    Spacer()
                                    SaveActionButton(
                                        title: L10n.Common.apply,
                                        savingTitle: L10n.Common.saving,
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
        .navigationTitle(L10n.Common.networkAcceleration)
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
                    Label(L10n.Common.refresh, systemImage: "arrow.clockwise")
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
                featureName: L10n.Common.natUpnp,
                checkTapS2s: false
            )

            NATAdvancedSectionView(appViewModel: appViewModel, viewModel: viewModel)
            UPnPSectionView(appViewModel: appViewModel, viewModel: viewModel)
        }
        .navigationTitle(L10n.Common.natUpnp)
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
            appViewModel.setUnsavedChanges(false, forPage: L10n.Common.natUpnp)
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
                    title: L10n.Network.NAT.fullConeNatSipAlg,
                    systemImage: "slider.horizontal.3",
                    subtitle: L10n.Network.NAT.configurePortAddressTranslationNat,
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
                    title: L10n.Network.NAT.fullConeNatSipAlg,
                    systemImage: "slider.horizontal.3",
                    subtitle: L10n.Network.NAT.configurePortAddressTranslationNat
                ) {
                    InlineBannerView(
                        tone: .critical,
                        title: L10n.Network.NAT.failedLoadNatTraversalConfiguration,
                        message: errorMessage,
                        actionTitle: L10n.Common.retry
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
                            title: L10n.Network.NAT.applyingNatSipAlgSettings,
                            message: L10n.Network.NAT.routerNeeds2SecondsReload
                        )
                    }

                    SectionCardView(
                        title: L10n.Network.NAT.fullConeNatSipAlg,
                        systemImage: "slider.horizontal.3",
                        subtitle: L10n.Network.NAT.configurePortAddressTranslationNat
                    ) {
                        VStack(alignment: .leading, spacing: 16) {
                            VStack(alignment: .leading, spacing: 4) {
                                Toggle(L10n.Network.NAT.enableFullConeNat, isOn: $draftNATEnable)
                                    .disabled(isOperationLocked)
                                Text(L10n.Network.NAT.improvesPeerPeerConnectivityP2p)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }

                            Divider()

                            VStack(alignment: .leading, spacing: 4) {
                                Toggle(L10n.Network.NAT.enableSipAlg, isOn: $draftSIPEnable)
                                    .disabled(isOperationLocked)
                                Text(L10n.Network.NAT.helpsLegacySipVoipEndpoints)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }

                            HStack {
                                StatusBadgeView(
                                    text: viewModel.netAdvanceConfig.isFullConeNATEnabled ? L10n.Network.NAT.fullConeNatEnabled : L10n.Network.NAT.symmetricNatDefault,
                                    tone: viewModel.netAdvanceConfig.isFullConeNATEnabled ? .positive : .neutral
                                )
                                StatusBadgeView(
                                    text: viewModel.netAdvanceConfig.isSIPALGEnabled ? L10n.Network.NAT.sipAlgEnabled : L10n.Network.NAT.sipAlgDisabled,
                                    tone: viewModel.netAdvanceConfig.isSIPALGEnabled ? .accent : .neutral
                                )
                                Spacer()
                                SaveActionButton(
                                    title: L10n.Common.apply,
                                    savingTitle: viewModel.isSettlingNetAdvanced ? L10n.Network.NAT.takingEffect : L10n.Common.saving,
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
            appViewModel.setUnsavedChanges(dirty, forPage: L10n.Common.natUpnp)
        }
        .onDisappear {
            appViewModel.setUnsavedChanges(false, forPage: L10n.Common.natUpnp)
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
