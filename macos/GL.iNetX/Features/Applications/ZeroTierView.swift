import SwiftUI

struct ZeroTierView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: ApplicationsViewModel

    @State private var enabled: Bool = false
    @State private var networkID: String = ""
    @State private var lanEnabled: Bool = false
    @State private var wanEnabled: Bool = false

    private var reloadTrigger: AppsReloadTrigger {
        AppsReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var networkIDValidationMessage: String? {
        AppsValidation.validateZeroTierNetworkID(networkID, enabled: enabled)
    }

    private var hasUnsavedChanges: Bool {
        let cfg = viewModel.zeroTierConfig
        let trimmedID = networkID.trimmingCharacters(in: .whitespacesAndNewlines)
        return enabled != cfg.enabled
            || trimmedID != cfg.id
            || lanEnabled != cfg.lanEnabled
            || wanEnabled != cfg.wanEnabled
    }

    private var shouldWarnUnsavedChanges: Bool {
        viewModel.hasLoadedZeroTier && !viewModel.isSavingZeroTier && hasUnsavedChanges
    }

    private var interfaceRouteRows: [(label: String, dest: String, via: String)] {
        guard let status = viewModel.zeroTierStatus,
              let ztIP = status.zerotierIP,
              !ztIP.isEmpty
        else {
            return []
        }
        var rows: [(String, String, String)] = []
        if viewModel.zeroTierConfig.lanEnabled, let lanIP = status.lanIP, !lanIP.isEmpty {
            rows.append(("LAN", lanIP, ztIP))
        }
        if viewModel.zeroTierConfig.wanEnabled {
            if let wanIP = status.wanIP, !wanIP.isEmpty {
                let wanLabel = (status.secondwanIP?.isEmpty == false) ? L10n.Apps.ZeroTier.wanEthernet1 : L10n.Apps.ZeroTier.wanEthernet
                rows.append((wanLabel, wanIP, ztIP))
            }
            if let secondWANIP = status.secondwanIP, !secondWANIP.isEmpty {
                rows.append((L10n.Apps.ZeroTier.wanEthernet2, secondWANIP, ztIP))
            }
            if let usbWANIP = status.usbwanIP, !usbWANIP.isEmpty {
                rows.append(("WAN (USB)", usbWANIP, ztIP))
            }
            if let wwanIP = status.wwanIP, !wwanIP.isEmpty {
                rows.append((L10n.Apps.ZeroTier.wanRepeater, wwanIP, ztIP))
            }
        }
        return rows
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingZeroTier && !viewModel.hasLoadedZeroTier,
            errorMessage: viewModel.hasLoadedZeroTier ? nil : viewModel.zeroTierErrorMessage,
            loadingMessage: L10n.Apps.ZeroTier.loadingZerotierSettings,
            retryAction: { await viewModel.loadZeroTier() }
        ) {
            PageScrollContainer(maxWidth: .standard, spacing: 18) {
                statusCard
                configCard
            }
        }
        .navigationTitle(L10n.verbatim("ZeroTier"))
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                ToolbarRefreshControls(isRefreshing: viewModel.isRefreshingZeroTier) {
                    await viewModel.loadZeroTier(isBackgroundRefresh: true)
                    syncFormFromConfig()
                }
            }
        }
        .onAppear {
            if viewModel.hasLoadedZeroTier {
                syncFormFromConfig()
            }
            viewModel.activateZeroTierView()
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            viewModel.activateZeroTierView()
            await viewModel.loadZeroTier()
            syncFormFromConfig()
        }
        .onChange(of: viewModel.zeroTierConfig) { _, _ in
            syncFormFromConfig()
        }
        .onChange(of: shouldWarnUnsavedChanges) { _, dirty in
            appViewModel.setUnsavedChanges(dirty, forPage: "ZeroTier")
        }
        .onDisappear {
            appViewModel.setUnsavedChanges(false, forPage: "ZeroTier")
            viewModel.deactivateZeroTierView()
        }
    }

    private var statusCard: some View {
        let connState = ZeroTierConnectionState(
            statusCode: viewModel.zeroTierStatus?.status,
            enabled: viewModel.zeroTierConfig.enabled
        )

        return SectionCardView(
            title: L10n.Apps.ZeroTier.zerotierStatus,
            systemImage: "circle.grid.cross",
            subtitle: L10n.Apps.ZeroTier.buildSoftwareDefinedVirtualLan
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    StatusBadgeView(text: connState.label, tone: connState.tone)
                    Spacer()
                }

                if !viewModel.zeroTierConfig.enabled {
                    HStack {
                        Text(L10n.Apps.ZeroTier.getStartedCreateNetworkZerotier)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                        Spacer()
                        if let portalURL = URL(string: "https://my.zerotier.com/") {
                            Link(L10n.Apps.ZeroTier.openZerotierCentral, destination: portalURL)
                                .font(.callout)
                        }
                    }
                } else {
                    switch connState {
                    case .unauthorized:
                        HStack {
                            Text(L10n.Apps.ZeroTier.joinRequestSentAuthorizeDevice)
                                .font(.callout)
                                .foregroundStyle(.orange)
                            Spacer()
                            if let url = URL(string: "https://my.zerotier.com/network/\(viewModel.zeroTierConfig.id)") {
                                Link(L10n.Apps.ZeroTier.goToAuthorization, destination: url)
                                    .buttonStyle(.bordered)
                            }
                        }

                    case .notFound:
                        Text(L10n.Apps.ZeroTier.zerotierNetworkNotFoundVerify)
                            .font(.callout)
                            .foregroundStyle(.red)

                    case .online:
                        if let ztIP = viewModel.zeroTierStatus?.zerotierIP, !ztIP.isEmpty {
                            KeyValueRow(label: L10n.Apps.ZeroTier.zerotierVirtualIp, value: ztIP, monospaced: true)
                        }
                        if !interfaceRouteRows.isEmpty {
                            Divider()
                            VStack(alignment: .leading, spacing: 6) {
                                Text(L10n.Apps.ZeroTier.zerotierManagedRoutesReference)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                ForEach(Array(interfaceRouteRows.enumerated()), id: \.offset) { _, row in
                                    HStack(spacing: 8) {
                                        Text(row.label)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .frame(width: 110, alignment: .leading)
                                        Text(row.dest)
                                            .font(.caption.monospaced())
                                            .textSelection(.enabled)
                                        Image(systemName: "arrow.right")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                        Text(row.via)
                                            .font(.caption.monospaced())
                                            .textSelection(.enabled)
                                        Spacer()
                                        CopyIconButton(
                                            text: "\(row.dest) via \(row.via)",
                                            help: L10n.Apps.ZeroTier.copyRouteMapping,
                                            toastManager: appViewModel.toastManager
                                        )
                                    }
                                }
                            }
                        }

                    default:
                        EmptyView()
                    }
                }
            }
        }
    }

    private var configCard: some View {
        SectionCardView(
            title: L10n.Apps.ZeroTier.zerotierSettings,
            systemImage: "network",
            showsContent: enabled,
            headerAccessory: {
                HStack(spacing: 8) {
                    if viewModel.isSavingZeroTier {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Toggle(
                        L10n.Apps.ZeroTier.enableZerotier,
                        isOn: Binding(
                            get: { enabled },
                            set: { newValue in
                                enabled = newValue
                                if !newValue && viewModel.zeroTierConfig.enabled {
                                    Task {
                                        let ok = await viewModel.saveZeroTierConfig(
                                            enabled: false,
                                            networkID: networkID,
                                            lanEnabled: lanEnabled,
                                            wanEnabled: wanEnabled
                                        )
                                        if !ok {
                                            syncFormFromConfig()
                                        }
                                    }
                                }
                            }
                        )
                    )
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .disabled(viewModel.isSavingZeroTier)
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 14) {
                if enabled {
                    Toggle(L10n.Apps.ZeroTier.allowRemoteAccessToWan, isOn: $wanEnabled)
                    Toggle(L10n.Apps.ZeroTier.allowRemoteAccessToLan, isOn: $lanEnabled)

                    VStack(alignment: .leading, spacing: 6) {
                        Text(L10n.verbatim("Network ID"))
                            .font(.callout.weight(.medium))
                        HStack(spacing: 8) {
                            TextField(L10n.Apps.ZeroTier.eG8056c2e21c00000116Digit, text: $networkID)
                                .textFieldStyle(.roundedBorder)
                                .font(.body.monospaced())
                            CopyIconButton(text: networkID, help: L10n.Apps.ZeroTier.copyNetworkId, toastManager: appViewModel.toastManager)
                        }
                        if let msg = networkIDValidationMessage {
                            Text(msg)
                                .font(.caption)
                                .foregroundStyle(.red)
                        }
                    }
                }

                HStack {
                    Spacer()
                    SaveActionButton(
                        title: L10n.Common.apply,
                        savingTitle: L10n.Common.applying,
                        isSaving: viewModel.isSavingZeroTier,
                        isDisabled: !hasUnsavedChanges || networkIDValidationMessage != nil
                    ) {
                        await viewModel.saveZeroTierConfig(
                            enabled: enabled,
                            networkID: networkID,
                            lanEnabled: lanEnabled,
                            wanEnabled: wanEnabled
                        )
                    }
                }
            }
        }
    }

    private func syncFormFromConfig() {
        let cfg = viewModel.zeroTierConfig
        enabled = cfg.enabled
        networkID = cfg.id
        lanEnabled = cfg.lanEnabled
        wanEnabled = cfg.wanEnabled
    }
}
