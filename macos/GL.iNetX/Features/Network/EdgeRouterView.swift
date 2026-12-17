import SwiftUI

struct EdgeRouterSectionView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: NetworkF211ViewModel
    let currentNetworkMode: NetworkModeOption

    @State private var draftEnable: Bool = false
    @State private var draftIgnore: Bool = true
    @State private var draftIP: String = ""
    @State private var draftNetmask: String = "255.255.255.0"
    @State private var draftGateway: String = ""
    @State private var draftDNS1: String = ""
    @State private var draftDNS2: String = ""
    @State private var validationError: String?
    @State private var isProbingStatus: Bool = false

    private var isInRouterMode: Bool {
        currentNetworkMode == .router && viewModel.isRouterMode
    }

    private var nonRouterModeTitle: String {
        if let status = viewModel.systemStatus, !status.isRouterMode {
            return status.systemModeTitle
        }
        return currentNetworkMode.title
    }

    private var isOperationLocked: Bool {
        !isInRouterMode || viewModel.isTapS2sActive || viewModel.isSavingEdgeRouter
    }

    private var statusTone: StatusBadgeView.StatusTone {
        switch viewModel.edgeRouterStatus.detectedState {
        case .upstreamPointsToEdgeRouter:
            return .positive
        case .upstreamDHCPActive:
            return viewModel.edgeRouterStatus.valid ? .accent : .warning
        case .upstreamDHCPClosed, .cableDisconnected:
            return .warning
        case .loading:
            return .neutral
        }
    }

    var body: some View {
        Group {
            if !isInRouterMode {
                SectionCardView(
                    title: L10n.Network.dropinGateway,
                    systemImage: "rectangle.connected.to.line.below",
                    subtitle: L10n.Network.currentlyDropinGatewayOnlyAvailable(nonRouterModeTitle),
                    showsContent: false,
                    headerAccessory: {
                        StatusBadgeView(text: L10n.Network.routerModeOnly, tone: .neutral)
                    }
                ) {
                    EmptyView()
                }
            } else if viewModel.isLoadingEdgeRouter && !viewModel.hasLoadedEdgeRouter {
                SectionCardView(
                    title: L10n.Network.dropinGateway,
                    systemImage: "rectangle.connected.to.line.below",
                    subtitle: L10n.Network.routerModeExtensionActDrop,
                    showsContent: false,
                    headerAccessory: {
                        ProgressView()
                            .controlSize(.small)
                    }
                ) {
                    EmptyView()
                }
            } else if !viewModel.hasLoadedEdgeRouter, let errorMessage = viewModel.edgeRouterErrorMessage {
                SectionCardView(
                    title: L10n.Network.dropinGateway,
                    systemImage: "rectangle.connected.to.line.below",
                    subtitle: L10n.Network.routerModeExtensionActDrop
                ) {
                    InlineBannerView(
                        tone: .critical,
                        title: L10n.Network.failedLoadDropinGatewaySettings,
                        message: errorMessage,
                        actionTitle: L10n.Common.retry
                    ) {
                        Task {
                            await viewModel.loadEdgeRouterData(
                                systemInfo: appViewModel.systemInfo,
                                isBackgroundRefresh: false
                            )
                            syncDraftFromConfig()
                        }
                    }
                }
            } else {
                if viewModel.isTapS2sActive {
                    NetworkNonRouterModeBanner(
                        systemStatus: viewModel.systemStatus,
                        featureName: L10n.Network.dropinGateway
                    )
                }

                SectionCardView(
                    title: L10n.Network.dropinGateway,
                    systemImage: "rectangle.connected.to.line.below",
                    subtitle: L10n.Network.routerModeExtensionActDrop,
                    showsContent: draftEnable,
                    headerAccessory: {
                        HStack(spacing: 8) {
                            if viewModel.isSavingEdgeRouter {
                                ProgressView()
                                    .controlSize(.small)
                            }
                            if viewModel.edgeRouterConfig.enable {
                                StatusBadgeView(text: L10n.Common.enabled, tone: .positive)
                            }
                            Toggle(
                                L10n.Network.enableDropinGatewayMode,
                                isOn: Binding(
                                    get: { draftEnable },
                                    set: { newValue in
                                        draftEnable = newValue
                                        if newValue && draftIP.isEmpty {
                                            Task {
                                                await viewModel.refreshEdgeRouterStatusOnce()
                                            }
                                        } else if !newValue && viewModel.edgeRouterConfig.enable {
                                            validationError = nil
                                            Task {
                                                let ok = await viewModel.saveEdgeRouterConfig(.disabled())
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
                        if draftEnable {
                            Picker(L10n.Network.trafficRoutingMode, selection: $draftIgnore) {
                                Text(L10n.Network.changeClientGatewayDnsRecommended).tag(true)
                                Text(L10n.Network.pointUpstreamRouterSDhcp).tag(false)
                            }
                            .pickerStyle(.radioGroup)
                            .disabled(isOperationLocked)

                            Divider()

                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Text(L10n.Network.dropinGatewayStaticNetworkSettings)
                                        .font(.callout.weight(.medium))
                                    Spacer()
                                    if let detectedIP = viewModel.edgeRouterStatus.ip, !detectedIP.isEmpty {
                                        Button(L10n.Network.fillWithDetectedUpstreamSettings) {
                                            applyDetectedSuggestion()
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.small)
                                        .disabled(isOperationLocked)
                                    }
                                }

                                LabeledContent(L10n.Network.staticIpAddress) {
                                    TextField(L10n.Network.eG1921681, text: $draftIP)
                                        .textFieldStyle(.roundedBorder)
                                        .font(.system(.body, design: .monospaced))
                                        .frame(maxWidth: 300)
                                        .disabled(isOperationLocked)
                                }

                                LabeledContent(L10n.Network.subnetMask30) {
                                    TextField(L10n.verbatim("255.255.255.0"), text: $draftNetmask)
                                        .textFieldStyle(.roundedBorder)
                                        .font(.system(.body, design: .monospaced))
                                        .frame(maxWidth: 300)
                                        .disabled(isOperationLocked)
                                }

                                LabeledContent(L10n.Network.upstreamGatewayIp) {
                                    TextField(L10n.Common.eG1921681, text: $draftGateway)
                                        .textFieldStyle(.roundedBorder)
                                        .font(.system(.body, design: .monospaced))
                                        .frame(maxWidth: 300)
                                        .disabled(isOperationLocked)
                                }

                                LabeledContent(L10n.Network.primaryDnsServerRequired) {
                                    TextField(L10n.Common.eG1921681, text: $draftDNS1)
                                        .textFieldStyle(.roundedBorder)
                                        .font(.system(.body, design: .monospaced))
                                        .frame(maxWidth: 300)
                                        .disabled(isOperationLocked)
                                }

                                LabeledContent(L10n.Network.secondaryDnsServerOptional) {
                                    TextField(L10n.Common.eG22355, text: $draftDNS2)
                                        .textFieldStyle(.roundedBorder)
                                        .font(.system(.body, design: .monospaced))
                                        .frame(maxWidth: 300)
                                        .disabled(isOperationLocked)
                                }
                            }
                        }

                        if let validationError {
                            Text(validationError)
                                .font(.callout)
                                .foregroundStyle(.red)
                        }

                        HStack {
                            StatusBadgeView(
                                text: viewModel.edgeRouterConfig.enable ? L10n.Network.dropinGatewayEnabled : L10n.Common.disabledV2,
                                tone: viewModel.edgeRouterConfig.enable ? .positive : .neutral
                            )
                            Spacer()
                            SaveActionButton(
                                title: L10n.Common.apply,
                                savingTitle: L10n.Common.saving,
                                isSaving: viewModel.isSavingEdgeRouter,
                                isDisabled: isOperationLocked
                            ) {
                                await submit()
                            }
                        }
                    }
                }

                if viewModel.edgeRouterConfig.enable {
                    SectionCardView(
                        title: L10n.Network.upstreamNetworkProbeStatus,
                        systemImage: "waveform.path.ecg.rectangle",
                        subtitle: L10n.Network.pollsUpstreamDhcpEthernetLink
                    ) {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                StatusBadgeView(
                                    text: viewModel.edgeRouterStatus.detectedState.title,
                                    tone: statusTone
                                )
                                if viewModel.edgeRouterStatus.detected == 2 && !viewModel.edgeRouterStatus.valid {
                                    StatusBadgeView(text: L10n.Network.configurationMayConflictUpstreamSubnet, tone: .warning)
                                }
                                Spacer()
                                Button {
                                    Task {
                                        isProbingStatus = true
                                        defer { isProbingStatus = false }
                                        await viewModel.refreshEdgeRouterStatusOnce()
                                    }
                                } label: {
                                    HStack(spacing: 4) {
                                        if isProbingStatus { ProgressView().controlSize(.small) }
                                        Text(isProbingStatus ? L10n.Network.probing : L10n.Network.probeNow)
                                    }
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .disabled(isProbingStatus)
                            }

                            if let ip = viewModel.edgeRouterStatus.ip, !ip.isEmpty {
                                Divider()
                                KeyValueRow(label: L10n.Network.probeAssignedIp, value: ip, monospaced: true)
                                if let mask = viewModel.edgeRouterStatus.netmask, !mask.isEmpty {
                                    KeyValueRow(label: L10n.Common.subnetMask, value: mask, monospaced: true)
                                }
                                if let gw = viewModel.edgeRouterStatus.gateway, !gw.isEmpty {
                                    KeyValueRow(label: L10n.Network.upstreamGateway, value: gw, monospaced: true)
                                }
                                if !viewModel.edgeRouterStatus.dns.isEmpty {
                                    KeyValueRow(
                                        label: L10n.Network.upstreamDns,
                                        value: viewModel.edgeRouterStatus.dns.joined(separator: ", "),
                                        monospaced: true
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
        .onChange(of: viewModel.edgeRouterConfig) { _, _ in
            syncDraftFromConfig()
        }
        .onChange(of: viewModel.hasLoadedEdgeRouter) { _, loaded in
            if loaded {
                syncDraftFromConfig()
            }
        }
        .onChange(of: isInRouterMode) { _, inRouter in
            if !inRouter {
                viewModel.stopEdgeRouterStatusPolling()
            }
        }
    }

    private func syncDraftFromConfig() {
        let cfg = viewModel.edgeRouterConfig
        draftEnable = cfg.enable
        draftIgnore = cfg.ignore
        draftIP = cfg.ip ?? viewModel.edgeRouterStatus.ip ?? ""
        draftNetmask = cfg.netmask ?? viewModel.edgeRouterStatus.netmask ?? "255.255.255.0"
        draftGateway = cfg.gateway ?? viewModel.edgeRouterStatus.gateway ?? ""
        draftDNS1 = cfg.dns.first ?? viewModel.edgeRouterStatus.dns.first ?? ""
        draftDNS2 = cfg.dns.count > 1 ? cfg.dns[1] : (viewModel.edgeRouterStatus.dns.count > 1 ? viewModel.edgeRouterStatus.dns[1] : "")
        validationError = nil
    }

    private func applyDetectedSuggestion() {
        let st = viewModel.edgeRouterStatus
        if let ip = st.ip, !ip.isEmpty { draftIP = ip }
        if let mask = st.netmask, !mask.isEmpty { draftNetmask = mask }
        if let gw = st.gateway, !gw.isEmpty { draftGateway = gw }
        if let d1 = st.dns.first, !d1.isEmpty { draftDNS1 = d1 }
        if st.dns.count > 1 { draftDNS2 = st.dns[1] }
    }

    private func submit() async {
        validationError = nil
        if !draftEnable {
            await viewModel.saveEdgeRouterConfig(.disabled())
            return
        }

        if let err = NetworkF211Validation.validateEdgeRouter(
            enable: true,
            ip: draftIP,
            netmask: draftNetmask,
            gateway: draftGateway,
            dns1: draftDNS1,
            dns2: draftDNS2
        ) {
            validationError = err
            return
        }

        let trimmedDNS1 = draftDNS1.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDNS2 = draftDNS2.trimmingCharacters(in: .whitespacesAndNewlines)
        let dnsList = trimmedDNS2.isEmpty ? [trimmedDNS1] : [trimmedDNS1, trimmedDNS2]

        let params = NetworkEdgeRouterSetConfigParams(
            enable: true,
            ip: draftIP.trimmingCharacters(in: .whitespacesAndNewlines),
            netmask: draftNetmask.trimmingCharacters(in: .whitespacesAndNewlines),
            gateway: draftGateway.trimmingCharacters(in: .whitespacesAndNewlines),
            ignore: draftIgnore,
            dns: dnsList
        )
        await viewModel.saveEdgeRouterConfig(params)
    }
}
