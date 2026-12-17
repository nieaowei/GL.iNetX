import SwiftUI

struct NetworkModeView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: InternetViewModel
    @Bindable var edgeRouterViewModel: NetworkF211ViewModel

    @State private var showApplyConfirmation = false
    @State private var showBridgeWiFiSheet = false
    @State private var hasLoadedOnce = false
    @State private var isValidatingPreconditions = false

    private var availableModes: [NetworkModeOption] {
        NetworkModeOption.availableModes(for: appViewModel.systemInfo)
    }

    private var supportsSecondWAN: Bool {
        appViewModel.systemInfo?.supportsSecondWAN ?? false
    }

    private var isRefreshingAny: Bool {
        viewModel.netmodeIsLoading
            || edgeRouterViewModel.isLoadingEdgeRouter
            || edgeRouterViewModel.isRefreshingEdgeRouter
    }

    private var reloadTrigger: InternetReloadTrigger {
        InternetReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.netmodeIsLoading && !hasLoadedOnce,
            errorMessage: hasLoadedOnce ? nil : viewModel.netmodeErrorMessage,
            retryAction: {
                await reloadAll(isBackgroundEdgeRefresh: false)
            }
        ) {
            PageScrollContainer(maxWidth: .standard) {
                if let lanip = viewModel.lastRouterLANIP, !lanip.isEmpty {
                    SectionCardView(
                        title: L10n.Internet.routerModeManagementAddressUpdated,
                        systemImage: "network"
                    ) {
                        HStack {
                            Text(L10n.Internet.currentRouterAdminAddress(lanip))
                                .font(.callout)
                                .textSelection(.enabled)
                            Spacer()
                            Button(L10n.Internet.updateConnectionAddress) {
                                appViewModel.host = lanip
                                appViewModel.toastManager.showInfo(L10n.Internet.updatedConnectionAddressTo(lanip))
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    }
                }

                InlineBannerView(
                    tone: .warning,
                    title: "",
                    message: L10n.Internet.changingNetworkModeWillReset
                )

                SectionCardView(
                    title: L10n.Common.networkMode,
                    systemImage: "point.3.connected.trianglepath.dotted",
                    subtitle: L10n.Internet.selectRouterSOperatingRole,
                    headerAccessory: {
                        StatusBadgeView(text: viewModel.currentNetworkMode.title, tone: .accent)
                    }
                ) {
                    VStack(alignment: .leading, spacing: 14) {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(availableModes) { mode in
                                NetworkModeOptionRow(
                                    mode: mode,
                                    isSelected: viewModel.selectedNetworkMode == mode
                                ) {
                                    viewModel.selectedNetworkMode = mode
                                }
                            }
                        }

                        HStack {
                            Spacer()
                            if viewModel.selectedNetworkMode.requiresWiFiSelection {
                                Button {
                                    Task {
                                        isValidatingPreconditions = true
                                        defer { isValidatingPreconditions = false }
                                        if let error = await viewModel.validatePreconditionsForMode(
                                            viewModel.selectedNetworkMode,
                                            supportsSecondWAN: supportsSecondWAN
                                        ) {
                                            appViewModel.toastManager.showError(error)
                                        } else {
                                            showBridgeWiFiSheet = true
                                            await viewModel.scanWiFiForBridgeMode(refresh: true)
                                        }
                                    }
                                } label: {
                                    HStack(spacing: 6) {
                                        if isValidatingPreconditions {
                                            ProgressView().controlSize(.small)
                                        }
                                        Text(isValidatingPreconditions ? L10n.Internet.checkingPrerequisites : L10n.Internet.nextSelectUpstreamWifi)
                                    }
                                }
                                .buttonStyle(.borderedProminent)
                                .disabled(viewModel.netmodeIsSaving || isValidatingPreconditions)
                            } else {
                                SaveActionButton(
                                    title: L10n.Common.apply,
                                    savingTitle: L10n.Internet.switching,
                                    isSaving: viewModel.netmodeIsSaving,
                                    isDisabled: viewModel.selectedNetworkMode == viewModel.currentNetworkMode
                                ) {
                                    showApplyConfirmation = true
                                }
                            }
                        }
                    }
                }

                EdgeRouterSectionView(
                    appViewModel: appViewModel,
                    viewModel: edgeRouterViewModel,
                    currentNetworkMode: viewModel.currentNetworkMode
                )
            }
        }
        .navigationTitle(L10n.Common.operatingMode)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                ToolbarRefreshControls(isRefreshing: isRefreshingAny) {
                    await reloadAll(isBackgroundEdgeRefresh: false)
                }
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            await reloadAll(isBackgroundEdgeRefresh: edgeRouterViewModel.hasLoadedEdgeRouter)
        }
        .onDisappear {
            edgeRouterViewModel.stopEdgeRouterStatusPolling()
        }
        .alert(L10n.Internet.switchNetworkMode, isPresented: $showApplyConfirmation) {
            Button(L10n.Common.cancel, role: .cancel) {}
            Button(L10n.Common.switchLabel) {
                let targetMode = viewModel.selectedNetworkMode
                Task {
                    let success = await viewModel.applyNetworkMode(
                        targetMode,
                        supportsSecondWAN: supportsSecondWAN
                    )
                    if success {
                        await handleModeSwitched(to: targetMode)
                    }
                }
            }
        } message: {
            Text(L10n.Internet.switchRouterNetworkConnectivityWill(viewModel.selectedNetworkMode.title))
        }
        .alert(
            L10n.Internet.networkModeSwitched,
            isPresented: Binding(
                get: { viewModel.postBridgeAccessGuidance != nil },
                set: { if !$0 { viewModel.postBridgeAccessGuidance = nil } }
            )
        ) {
            Button(L10n.Internet.ok) {
                viewModel.postBridgeAccessGuidance = nil
            }
        } message: {
            Text(viewModel.postBridgeAccessGuidance ?? "")
        }
        .sheet(isPresented: $showBridgeWiFiSheet) {
            BridgeWiFiPickerSheet(
                appViewModel: appViewModel,
                viewModel: viewModel,
                targetMode: viewModel.selectedNetworkMode,
                supportsSecondWAN: supportsSecondWAN,
                isPresented: $showBridgeWiFiSheet,
                onModeSwitched: { switchedMode in
                    await handleModeSwitched(to: switchedMode)
                }
            )
        }
    }

    private func reloadAll(isBackgroundEdgeRefresh: Bool) async {
        async let modeTask: Void = viewModel.loadNetworkMode()
        async let edgeTask: Void = edgeRouterViewModel.loadEdgeRouterData(
            systemInfo: appViewModel.systemInfo,
            isBackgroundRefresh: isBackgroundEdgeRefresh
        )
        _ = await (modeTask, edgeTask)
        hasLoadedOnce = true
    }

    private func handleModeSwitched(to targetMode: NetworkModeOption) async {
        await appViewModel.refreshSystemStatus()
        if targetMode == .router {
            await edgeRouterViewModel.loadEdgeRouterData(
                systemInfo: appViewModel.systemInfo,
                isBackgroundRefresh: false
            )
        } else {
            edgeRouterViewModel.stopEdgeRouterStatusPolling()
        }
    }
}

private struct BridgeWiFiPickerSheet: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: InternetViewModel
    let targetMode: NetworkModeOption
    let supportsSecondWAN: Bool
    @Binding var isPresented: Bool
    let onModeSwitched: @MainActor (NetworkModeOption) async -> Void

    @State private var selectedAP: RepeaterScanAP?
    @State private var keyInput = ""
    @State private var identityInput = ""
    @State private var searchQuery = ""

    private var filteredAPs: [RepeaterScanAP] {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return viewModel.bridgeScanAPs }
        return viewModel.bridgeScanAPs.filter {
            $0.ssid.localizedCaseInsensitiveContains(q)
                || $0.bssid.localizedCaseInsensitiveContains(q)
                || $0.band.localizedCaseInsensitiveContains(q)
        }
    }

    private var supportsEAP: Bool {
        appViewModel.systemInfo?.softwareFeature?.repeaterEap ?? true
    }

    private var isSubmitDisabled: Bool {
        guard let ap = selectedAP else { return true }
        switch ap.securityMode {
        case .open:
            return false
        case .psk:
            return keyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .enterpriseEAP:
            if !supportsEAP { return true }
            return identityInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                || keyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(L10n.Internet.selectUpstreamWifi(targetMode.title))
                    .font(.headline)
                Spacer()
                if viewModel.bridgeIsScanning {
                    ProgressView().controlSize(.small)
                }
                Button {
                    Task { await viewModel.scanWiFiForBridgeMode(refresh: true) }
                } label: {
                    Label(L10n.Common.rescan, systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.bridgeIsScanning)
            }

            Divider()

            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField(L10n.Internet.searchSsidBssidOrBand, text: $searchQuery)
                    .textFieldStyle(.roundedBorder)
                if !searchQuery.isEmpty {
                    Button {
                        searchQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L10n.Common.clearSearch)
                }
            }

            LoadingStateView(
                isLoading: viewModel.bridgeIsScanning && viewModel.bridgeScanAPs.isEmpty,
                errorMessage: viewModel.bridgeScanError,
                isEmpty: viewModel.bridgeScanAPs.isEmpty,
                loadingMessage: L10n.Internet.scanningUpstreamWifiNetworks,
                emptyTitle: L10n.Internet.noAvailableWifiFound,
                emptySystemImage: "wifi.slash",
                retryAction: {
                    await viewModel.scanWiFiForBridgeMode(refresh: true)
                }
            ) {
                let aps = filteredAPs
                if aps.isEmpty {
                    EmptyInlineStateView(
                        title: L10n.Internet.noMatchingWifiFound,
                        systemImage: "magnifyingglass",
                        description: L10n.Internet.noScanResultsMatching(searchQuery)
                    )
                    .frame(maxHeight: .infinity)
                } else {
                    List(aps) { ap in
                        Button {
                            selectedAP = ap
                            keyInput = ""
                            identityInput = ""
                        } label: {
                            HStack {
                                Image(systemName: ap.securityMode == .open ? "wifi" : "lock.fill")
                                    .foregroundStyle(selectedAP?.id == ap.id ? Color.accentColor : Color.secondary)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(ap.ssid.isEmpty ? L10n.Internet.hiddenNetwork : ap.ssid)
                                        .font(.callout.weight(.medium))
                                    Text(L10n.Internet.channel(ap.band.uppercased(), ap.channel, ap.securityMode.title))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(L10n.verbatim("\(ap.signal) dBm"))
                                    .font(.caption)
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                            .padding(6)
                            .background(
                                selectedAP?.id == ap.id ? Color.accentColor.opacity(0.12) : Color.clear,
                                in: RoundedRectangle(cornerRadius: 6)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if let ap = selectedAP {
                Divider()
                VStack(alignment: .leading, spacing: 8) {
                    Text(L10n.Internet.targetNetwork(ap.ssid, ap.securityMode.title))
                        .font(.callout.weight(.medium))
                    if ap.securityMode == .enterpriseEAP {
                        if supportsEAP {
                            TextField(L10n.Internet.n8021xIdentityUsername, text: $identityInput)
                                .textFieldStyle(.roundedBorder)
                            RevealableSecureField(L10n.Common.password, text: $keyInput, prompt: L10n.Common.password)
                        } else {
                            Text(L10n.Internet.currentFirmwareDoesNotSupport)
                                .font(.callout)
                                .foregroundStyle(.red)
                        }
                    } else if ap.securityMode == .psk {
                        RevealableSecureField(L10n.Common.wifiPassword, text: $keyInput, prompt: L10n.Common.wifiPassword)
                    }
                }
            }

            HStack {
                Spacer()
                Button(L10n.Common.cancel) { isPresented = false }
                    .keyboardShortcut(.cancelAction)
                SaveActionButton(
                    title: L10n.Internet.switchConnect,
                    savingTitle: L10n.Internet.switching,
                    isSaving: viewModel.netmodeIsSaving,
                    isDisabled: isSubmitDisabled
                ) {
                    guard let ap = selectedAP else { return }
                    let success = await viewModel.applyNetworkMode(
                        targetMode,
                        ap: ap,
                        key: keyInput,
                        identity: identityInput,
                        supportsSecondWAN: supportsSecondWAN,
                        supportsEAP: supportsEAP
                    )
                    if success {
                        isPresented = false
                        await onModeSwitched(targetMode)
                    }
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(minWidth: 560, minHeight: 500)
    }
}

private struct NetworkModeOptionRow: View {
    let mode: NetworkModeOption
    let isSelected: Bool
    let onSelect: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: onSelect) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                    .padding(.top, 2)
                VStack(alignment: .leading, spacing: 3) {
                    Text(mode.title)
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text(mode.description)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                }
                Spacer()
            }
            .padding(10)
            .background(
                isSelected
                    ? Color.accentColor.opacity(0.09)
                    : (isHovered ? Color.primary.opacity(0.06) : Color.primary.opacity(0.03)),
                in: RoundedRectangle(cornerRadius: 8)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(
                        isSelected ? Color.accentColor.opacity(0.35) : Color.clear,
                        lineWidth: 1
                    )
            )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            if isHovered != hovering {
                isHovered = hovering
            }
        }
    }
}
