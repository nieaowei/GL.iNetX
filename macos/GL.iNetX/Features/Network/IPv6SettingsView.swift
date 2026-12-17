import SwiftUI

struct IPv6SettingsView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: NetworkF211ViewModel

    @State private var draftEnable: Bool = false
    @State private var draftLANMode: NetworkIPv6LANMode = .native
    @State private var draftAutoDNS: Bool = true
    @State private var draftLANIP: String = NetworkIPv6Config.defaultStaticLANIP
    @State private var draftDNS1: String = ""
    @State private var draftDNS2: String = ""
    @State private var validationError: String?
    @State private var showDisableConfirmation: Bool = false

    private var reloadTrigger: NetworkReloadTrigger {
        NetworkReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var isOperationLocked: Bool {
        !viewModel.isRouterMode || viewModel.isSavingIPv6 || viewModel.isReloadingIPv6
    }

    private var conflictFeatureText: String {
        var list = [L10n.Network.IPv6.portForwarding, L10n.Network.IPv6.goodcloudRemoteControl]
        if viewModel.systemStatus?.isAstroWarpRunning == true
            || viewModel.systemStatus?.serviceStatus(named: "mptun") == 1 {
            list.append("AstroWarp")
        }
        if viewModel.systemStatus?.vpnclientStatus.contains(where: { $0.type?.lowercased().contains("ovpn") == true }) == true {
            list.append("OpenVPN DCO")
        }
        return list.joined(separator: L10n.Common.listSeparator)
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingIPv6 && !viewModel.hasLoadedIPv6,
            errorMessage: viewModel.hasLoadedIPv6 ? nil : viewModel.ipv6ErrorMessage,
            retryAction: {
                await viewModel.loadIPv6Data(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
            }
        ) {
            PageScrollContainer(maxWidth: .standard) {
                NetworkNonRouterModeBanner(
                    systemStatus: viewModel.systemStatus,
                    featureName: L10n.Network.IPv6.ipv6Network,
                    checkTapS2s: false
                )

                    if viewModel.isReloadingIPv6 {
                        NetworkWarningBanner(
                            tone: .info,
                            title: L10n.Network.IPv6.reloadingIpv6Stack,
                            message: L10n.Network.IPv6.applyingNewIpv6SettingsStatus
                        )
                    }

                    NetworkWarningBanner(
                        tone: .warning,
                        title: L10n.Network.IPv6.featureCompatibility,
                        message: L10n.Network.IPv6.enablingSwitchingIpv6ModeMay(conflictFeatureText)
                    )

                    SectionCardView(
                        title: L10n.Network.IPv6.basicIpv6Configuration,
                        systemImage: "6.circle",
                        subtitle: L10n.Network.IPv6.configureLanIpv6AddressAssignment,
                        showsContent: draftEnable,
                        headerAccessory: {
                            HStack(spacing: 8) {
                                if viewModel.isSavingIPv6 || viewModel.isReloadingIPv6 {
                                    ProgressView()
                                        .controlSize(.small)
                                }
                                Toggle(
                                    L10n.Network.IPv6.enableIpv6,
                                    isOn: Binding(
                                        get: { draftEnable },
                                        set: { newValue in
                                            if !newValue {
                                                if viewModel.ipv6Config.enable {
                                                    showDisableConfirmation = true
                                                } else {
                                                    draftEnable = false
                                                }
                                            } else {
                                                draftEnable = true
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
                            if draftEnable {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text(L10n.Network.IPv6.lanIpv6Mode)
                                        .font(.callout.weight(.medium))
                                    Picker(L10n.Network.IPv6.lanIpv6Mode, selection: $draftLANMode) {
                                        ForEach(NetworkIPv6LANMode.allCases) { mode in
                                            Text(mode.title).tag(mode)
                                        }
                                    }
                                    .labelsHidden()
                                    .pickerStyle(.segmented)
                                    .disabled(isOperationLocked)
                                    .onChange(of: draftLANMode) { _, newMode in
                                        if newMode == .relay {
                                            draftAutoDNS = true
                                        }
                                        if newMode == .staticMode && draftLANIP.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                            draftLANIP = NetworkIPv6Config.defaultStaticLANIP
                                        }
                                    }

                                    Text(draftLANMode.description)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }

                                if draftLANMode == .staticMode {
                                    VStack(alignment: .leading, spacing: 6) {
                                        Text(L10n.Network.IPv6.staticLanIpv6AddressPrefix)
                                            .font(.callout.weight(.medium))
                                        TextField(L10n.Network.IPv6.eGFd050e258607, text: $draftLANIP)
                                            .textFieldStyle(.roundedBorder)
                                            .font(.system(.body, design: .monospaced))
                                            .disabled(isOperationLocked)
                                    }
                                }

                                if draftLANMode != .relay {
                                    Divider()

                                    VStack(alignment: .leading, spacing: 10) {
                                        Picker(L10n.Network.IPv6.ipv6DnsAcquisition, selection: $draftAutoDNS) {
                                            Text(L10n.Network.IPv6.automaticAuto).tag(true)
                                            Text(L10n.Network.IPv6.manual).tag(false)
                                        }
                                        .pickerStyle(.segmented)
                                        .disabled(isOperationLocked)

                                        if !draftAutoDNS {
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text(L10n.Network.IPv6.primaryIpv6DnsRequired)
                                                    .font(.caption.weight(.medium))
                                                TextField(L10n.Network.IPv6.eG240032001, text: $draftDNS1)
                                                    .textFieldStyle(.roundedBorder)
                                                    .font(.system(.body, design: .monospaced))
                                                    .disabled(isOperationLocked)
                                            }

                                            VStack(alignment: .leading, spacing: 4) {
                                                Text(L10n.Network.IPv6.secondaryIpv6DnsOptional)
                                                    .font(.caption.weight(.medium))
                                                TextField(L10n.Network.IPv6.eG24003200Baba, text: $draftDNS2)
                                                    .textFieldStyle(.roundedBorder)
                                                    .font(.system(.body, design: .monospaced))
                                                    .disabled(isOperationLocked)
                                            }
                                        }
                                    }
                                }
                            }

                            if let validationError {
                                InlineBannerView(tone: .critical, title: "", message: validationError)
                            }

                            HStack {
                                StatusBadgeView(
                                    text: viewModel.ipv6Config.enable
                                        ? L10n.Network.on(viewModel.ipv6Config.resolvedLANMode.title)
                                        : L10n.Common.off,
                                    tone: viewModel.ipv6Config.enable ? .positive : .neutral
                                )
                                Spacer()
                                SaveActionButton(
                                    title: L10n.Common.apply,
                                    savingTitle: viewModel.isReloadingIPv6 ? L10n.Network.IPv6.reloading10s : L10n.Common.saving,
                                    isSaving: viewModel.isSavingIPv6 || viewModel.isReloadingIPv6,
                                    isDisabled: isOperationLocked
                                ) {
                                    await handleSaveTap()
                                }
                            }
                        }
                    }
            }
        }
        .navigationTitle(L10n.verbatim("IPv6"))
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if viewModel.isRefreshingIPv6 {
                    ProgressView()
                        .controlSize(.small)
                }
                Button {
                    Task {
                        await viewModel.loadIPv6Data(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
                    }
                } label: {
                    Label(L10n.Common.refresh, systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.isLoadingIPv6 || viewModel.isRefreshingIPv6 || viewModel.isReloadingIPv6)
            }
        }
        .confirmationDialog(
            L10n.Network.IPv6.disableIpv6Question,
            isPresented: $showDisableConfirmation,
            titleVisibility: .visible
        ) {
            Button(L10n.Network.IPv6.disableIpv6, role: .destructive) {
                draftEnable = false
                Task {
                    let ok = await submitConfig()
                    if !ok {
                        syncDraftFromConfig()
                    }
                }
            }
            Button(L10n.Common.cancel, role: .cancel) {}
        } message: {
            Text(L10n.Network.IPv6.disablingIpv6StopsLanDevices)
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            await viewModel.loadIPv6Data(
                systemInfo: appViewModel.systemInfo,
                isBackgroundRefresh: viewModel.hasLoadedIPv6
            )
            syncDraftFromConfig()
        }
        .onChange(of: viewModel.ipv6Config) { _, _ in
            syncDraftFromConfig()
        }
    }

    private func syncDraftFromConfig() {
        let cfg = viewModel.ipv6Config
        draftEnable = cfg.enable
        draftLANMode = cfg.resolvedLANMode
        draftAutoDNS = cfg.resolvedLANMode == .relay ? true : cfg.lanDNSMode
        draftLANIP = cfg.effectiveLANIP
        draftDNS1 = cfg.lanDNS1 ?? ""
        draftDNS2 = cfg.lanDNS2 ?? ""
        validationError = nil
    }

    private func handleSaveTap() async {
        validationError = nil
        if viewModel.ipv6Config.enable && !draftEnable {
            showDisableConfirmation = true
            return
        }
        await submitConfig()
    }

    @discardableResult
    private func submitConfig() async -> Bool {
        let effectiveAutoDNS = draftLANMode == .relay ? true : draftAutoDNS
        if let err = NetworkF211Validation.validateIPv6(
            enable: draftEnable,
            lanMode: draftLANMode,
            lanDNSMode: effectiveAutoDNS,
            lanIP: draftLANIP,
            lanDNS1: draftDNS1,
            lanDNS2: draftDNS2
        ) {
            validationError = err
            return false
        }

        let params = NetworkIPv6SetParams(
            enable: draftEnable,
            lanMode: draftLANMode,
            lanDNSMode: effectiveAutoDNS,
            lanIP: draftLANMode == .staticMode ? draftLANIP.trimmingCharacters(in: .whitespacesAndNewlines) : nil,
            lanDNS1: (!effectiveAutoDNS && draftLANMode != .relay) ? draftDNS1.trimmingCharacters(in: .whitespacesAndNewlines) : nil,
            lanDNS2: (!effectiveAutoDNS && draftLANMode != .relay) ? draftDNS2.trimmingCharacters(in: .whitespacesAndNewlines) : nil
        )
        return await viewModel.saveIPv6Config(params)
    }
}
