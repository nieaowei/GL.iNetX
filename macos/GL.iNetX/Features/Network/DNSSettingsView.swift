import SwiftUI

struct DNSSettingsView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: NetworkF29ViewModel

    @State private var draftManualEnable: Bool = false
    @State private var draftOverrideVPN: Bool = true
    @State private var draftLocalDNS: Bool = false
    @State private var draftManualType: NetworkDNSManualType = .manual

    @State private var draftDNS1: String = ""
    @State private var draftDNS2: String = ""
    @State private var draftDNS3: String = ""
    @State private var draftDNS4: String = ""

    @State private var draftProvider: String = "controld"
    @State private var draftProto: String = "dot"
    @State private var draftControlDType: Int = 1
    @State private var draftControlDID: String = ""
    @State private var draftFreeControlDID: String = "p0"
    @State private var draftNextDNSID: String = ""
    private struct EditableSecureServerEntry: Identifiable, Equatable {
        let id: UUID
        var address: String

        init(id: UUID = UUID(), address: String) {
            self.id = id
            self.address = address
        }
    }

    @State private var draftSelectedServer: String = ""
    @State private var draftManualSecureServers: [EditableSecureServerEntry] = []
    @State private var newSecureServerInput: String = ""
    @State private var editingSecureServerID: UUID?

    private static let dnsCardsGridColumns = [
        GridItem(.adaptive(minimum: 340), spacing: 16, alignment: .topLeading)
    ]

    @State private var lastSyncedDNSConfig: NetworkDNSConfig?
    @State private var validationError: String?
    @State private var isShowingOptionsSheet = false
    @State private var isShowingHostsSheet = false

    private var reloadTrigger: NetworkReloadTrigger {
        NetworkReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var isOperationLocked: Bool {
        !viewModel.isRouterMode || viewModel.isTapS2sActive
    }

    private var isManualFormDisabled: Bool {
        isOperationLocked || viewModel.isAdGuardHomeRunning || viewModel.isTorRunning || viewModel.isAstroWarpRunning
    }

    private var activeProviderInfo: NetworkDNSProviderInfo? {
        viewModel.dnsProviders.first { $0.provider == draftProvider }
    }

    private var availableProviderIDs: [String] {
        if !viewModel.dnsProviders.isEmpty {
            return viewModel.dnsProviders.map(\.provider)
        }
        return ["controld", "quad9", "cleanbrowsing", "nextdns", "cloudflare", "adguard_dns", "google_dns", "opendns", "manual"]
    }

    private var availableProtocols: [String] {
        if let info = activeProviderInfo, !info.supProto.isEmpty {
            return info.supProto
        }
        if draftProvider == "manual" {
            return ["dot", "doh", "doq", "odoh", "dnscrypt"]
        }
        return ["dot", "doh"]
    }

    private var availableServers: [NetworkDNSServerItem] {
        activeProviderInfo?.serverList ?? []
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingDNS && !viewModel.hasLoadedDNS,
            errorMessage: viewModel.hasLoadedDNS ? nil : viewModel.dnsErrorMessage,
            retryAction: {
                await viewModel.loadDNSData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
            }
        ) {
            PageScrollContainer(maxWidth: .standard) {
                NetworkNonRouterModeBanner(
                    systemStatus: viewModel.systemStatus,
                    featureName: L10n.Common.dnsSettings
                )

                precedenceStatusBanner
                manualDNSConfigCard

                LazyVGrid(
                    columns: Self.dnsCardsGridColumns,
                    alignment: .leading,
                    spacing: 16
                ) {
                    wanDNSCard
                    vpnDNSCard
                }
            }
        }
        .navigationTitle(L10n.Common.dnsSettings)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if viewModel.isRefreshingDNS {
                    ProgressView()
                        .controlSize(.small)
                }
                Button {
                    isShowingOptionsSheet = true
                } label: {
                    Label(L10n.Network.DNS.dnsOptions, systemImage: "gearshape")
                }
                .disabled(isOperationLocked)

                Button {
                    isShowingHostsSheet = true
                } label: {
                    Label(L10n.Network.DNS.editHosts, systemImage: "doc.text")
                }
                .disabled(isOperationLocked)

                Button {
                    Task {
                        await viewModel.loadDNSData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
                    }
                } label: {
                    Label(L10n.Common.refresh, systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.isLoadingDNS || viewModel.isRefreshingDNS)
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            syncDraftFromConfig()
            await viewModel.loadDNSData(
                systemInfo: appViewModel.systemInfo,
                isBackgroundRefresh: viewModel.hasLoadedDNS
            )
            syncDraftFromConfig()
            if !Task.isCancelled && appViewModel.connectionState.isConnected {
                viewModel.startDNSPolling()
            } else {
                viewModel.stopDNSPolling()
            }
        }
        .onChange(of: hasUnsavedDNSChanges) { _, dirty in
            appViewModel.setUnsavedChanges(dirty, forPage: L10n.Common.dnsSettings)
        }
        .onDisappear {
            appViewModel.setUnsavedChanges(false, forPage: L10n.Common.dnsSettings)
            viewModel.stopDNSPolling()
        }
        .onChange(of: viewModel.dnsConfig) { oldValue, newValue in
            if lastSyncedDNSConfig == nil || draftMatchesConfig(oldValue) {
                syncDraftFromConfig()
                lastSyncedDNSConfig = newValue
            }
        }
        .sheet(isPresented: $isShowingOptionsSheet) {
            NetworkDNSOptionsSheet(
                appViewModel: appViewModel,
                viewModel: viewModel
            )
        }
        .sheet(isPresented: $isShowingHostsSheet) {
            NetworkDNSHostsSheet(viewModel: viewModel)
        }
    }

    // MARK: - Precedence & Status Banner

    @ViewBuilder
    private var precedenceStatusBanner: some View {
        if viewModel.isAstroWarpRunning {
            NetworkWarningBanner(
                tone: .info,
                title: L10n.Network.DNS.astrowarpIsManagingDns,
                message: L10n.Network.DNS.astrowarpCollaborativeModeActiveAll
            )
        } else if viewModel.isTorRunning && (appViewModel.systemInfo?.supportsVPN ?? true) {
            if appViewModel.visibleDestinationSet().contains(.tor) {
                NetworkWarningBanner(
                    tone: .info,
                    title: L10n.Network.DNS.torIsManagingDns,
                    message: L10n.Network.DNS.torEnabledAllDnsQueries,
                    actionTitle: L10n.Network.DNS.goToTorNetwork,
                    action: {
                        appViewModel.requestNavigation(to: .tor)
                    }
                )
            } else {
                NetworkWarningBanner(
                    tone: .info,
                    title: L10n.Network.DNS.torIsManagingDns,
                    message: L10n.Network.DNS.torEnabledAllDnsQueries
                )
            }
        } else if viewModel.isAdGuardHomeRunning && (appViewModel.systemInfo?.supportsVPN ?? true) {
            let upstream = viewModel.adGuardConfig?.dns.joined(separator: ", ") ?? ""
            let message = upstream.isEmpty
                ? L10n.Network.DNS.allClientDnsRequestsHandled
                : L10n.Network.DNS.allClientDnsQueriesHandled(upstream)
            if appViewModel.visibleDestinationSet().contains(.adGuardHome) {
                NetworkWarningBanner(
                    tone: .warning,
                    title: L10n.Network.DNS.adguardHomeIsManagingDns,
                    message: message,
                    actionTitle: L10n.Common.goToAdguardHome,
                    action: {
                        appViewModel.requestNavigation(to: .adGuardHome)
                    }
                )
            } else {
                NetworkWarningBanner(
                    tone: .warning,
                    title: L10n.Network.DNS.adguardHomeIsManagingDns,
                    message: message
                )
            }
        } else if viewModel.dnsConfig.manualEnable && !viewModel.dnsConfig.overrideVPN {
            NetworkWarningBanner(
                tone: .info,
                title: L10n.Network.DNS.vpnManualDnsSplitTunneling,
                message: L10n.Network.DNS.overrideDnsAllVpnClients,
                actionTitle: L10n.Network.DNS.switchToOverrideVpn,
                action: {
                    Task {
                        await viewModel.saveDNSOverrideVPN(true)
                    }
                }
            )
        } else if viewModel.dnsConfig.manualEnable {
            NetworkWarningBanner(
                tone: .positive,
                title: L10n.Network.DNS.manualDnsEnabledOverridesGlobal,
                message: viewModel.dnsConfig.resolvedManualType == .secure
                    ? L10n.Network.DNS.currentlyUsingEncryptedDns(NetworkDNSProviderInfo.labelMap[viewModel.dnsConfig.resolvedProvider] ?? viewModel.dnsConfig.resolvedProvider)
                    : L10n.Network.DNS.currentlyUsingCustomStaticDns
            )
        } else {
            NetworkWarningBanner(
                tone: .positive,
                title: L10n.Network.DNS.autoDnsMode,
                message: L10n.Network.DNS.routerAutomaticallyUsesDnsServers
            )
        }
    }

    // MARK: - Manual / Encrypted DNS Configuration Card

    private var manualDNSConfigCard: some View {
        SectionCardView(
            title: L10n.Network.DNS.dnsModeServerConfiguration,
            systemImage: "magnifyingglass.circle",
            subtitle: L10n.Network.DNS.supportsAutomaticDnsManualStatic
        ) {
            VStack(alignment: .leading, spacing: 14) {
                if let validationError {
                    NetworkWarningBanner(
                        tone: .critical,
                        title: L10n.Network.DNS.configurationValidationFailed,
                        message: validationError
                    )
                }

                Toggle(L10n.Network.DNS.enableManualDnsTurnOff, isOn: $draftManualEnable)
                    .disabled(isManualFormDisabled)

                if appViewModel.systemInfo?.supportsVPN ?? true {
                    Toggle(L10n.Network.DNS.overrideDnsSettingsAllVpn, isOn: $draftOverrideVPN)
                        .disabled(isManualFormDisabled)
                }

                Toggle(L10n.Network.DNS.allowResolutionViaLanLocal, isOn: $draftLocalDNS)
                    .disabled(isManualFormDisabled)

                if draftManualEnable {
                    Divider()

                    Picker(L10n.Network.DNS.dnsMode, selection: $draftManualType) {
                        ForEach(NetworkDNSManualType.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .disabled(isManualFormDisabled)

                    switch draftManualType {
                    case .manual:
                        staticDNSForm
                    case .secure:
                        encryptedDNSForm
                    }
                }

                Divider()

                HStack {
                    Spacer()
                    SaveActionButton(
                        title: L10n.Common.apply,
                        savingTitle: L10n.Common.applying,
                        isSaving: viewModel.isSavingDNS,
                        isDisabled: isManualFormDisabled
                    ) {
                        await applyManualConfig()
                    }
                }
            }
        }
    }

    private var staticDNSForm: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(L10n.Network.DNS.staticDnsServers)
                    .font(.callout.weight(.semibold))
                Spacer()
                Menu(L10n.Network.DNS.quickFillPreset) {
                    Section(L10n.Network.DNS.popularDomesticDns) {
                        ForEach(NetworkDNSPreset.cnPresets) { preset in
                            Button(preset.label) {
                                applyPreset(preset)
                            }
                        }
                    }
                    Section(L10n.Network.DNS.popularGlobalDns) {
                        ForEach(NetworkDNSPreset.globalPresets) { preset in
                            Button(preset.label) {
                                applyPreset(preset)
                            }
                        }
                    }
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .disabled(isManualFormDisabled)
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.Network.DNS.dns1Required)
                        .font(.caption.weight(.medium))
                    TextField(L10n.Network.DNS.eG22355, text: $draftDNS1)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.body, design: .monospaced))
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.Network.dns2Optional)
                        .font(.caption.weight(.medium))
                    TextField(L10n.Network.DNS.ipv4Ipv6IpPort, text: $draftDNS2)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.body, design: .monospaced))
                }
            }
            .disabled(isManualFormDisabled)

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.Network.DNS.dns3Optional)
                        .font(.caption.weight(.medium))
                    TextField(L10n.Network.DNS.ipv6OrFallbackIpv4, text: $draftDNS3)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.body, design: .monospaced))
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.Network.DNS.dns4Optional)
                        .font(.caption.weight(.medium))
                    TextField(L10n.Network.DNS.ipv6OrFallbackIpv4, text: $draftDNS4)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.body, design: .monospaced))
                }
            }
            .disabled(isManualFormDisabled)
        }
    }

    private var encryptedDNSForm: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.Network.DNS.encryptedDnsProvider)
                        .font(.caption.weight(.medium))
                    Picker(L10n.Network.DNS.provider, selection: $draftProvider) {
                        ForEach(availableProviderIDs, id: \.self) { provider in
                            Text(NetworkDNSProviderInfo.labelMap[provider] ?? provider).tag(provider)
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .onChange(of: draftProvider) { _, newProvider in
                        handleProviderChanged(to: newProvider)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.Common.transportProtocol)
                        .font(.caption.weight(.medium))
                    Picker(L10n.Common.protocolLabel, selection: $draftProto) {
                        ForEach(availableProtocols, id: \.self) { proto in
                            Text(NetworkDNSProtocol(rawValue: proto)?.title ?? proto.uppercased()).tag(proto)
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .onChange(of: draftProto) { _, _ in
                        validationError = nil
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .disabled(isManualFormDisabled)

            if draftProvider == "controld" {
                controldFields
            } else if draftProvider == "nextdns" {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.Network.DNS.nextdnsProfileIdOptional6)
                        .font(.caption.weight(.medium))
                    TextField(L10n.Network.DNS.eGAbc123DeviceAbc123, text: $draftNextDNSID)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.body, design: .monospaced))
                }
                .disabled(isManualFormDisabled)
            } else if draftProvider == "manual" {
                manualEncryptedServersEditor
            } else {
                standardEncryptedServerPicker
            }
        }
    }

    private var controldFields: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker(L10n.Network.DNS.controlDAccountType, selection: $draftControlDType) {
                Text(L10n.Network.DNS.freePresetNodes).tag(1)
                Text(L10n.Network.DNS.premiumResolverId).tag(0)
            }
            .pickerStyle(.segmented)
            .disabled(isManualFormDisabled)

            if draftControlDType == 0 {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.Network.DNS.resolverId232Alphanumeric)
                        .font(.caption.weight(.medium))
                    TextField(L10n.Network.DNS.enterControlDResolverId, text: $draftControlDID)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.body, design: .monospaced))
                }
                .disabled(isManualFormDisabled)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    if !availableServers.isEmpty {
                        Picker(L10n.Network.DNS.freeNodePresets, selection: $draftFreeControlDID) {
                            ForEach(availableServers) { item in
                                Text(item.displayTitle).tag(item.name)
                            }
                        }
                    }
                    Text(L10n.Network.DNS.freeIdDefaultP02)
                        .font(.caption.weight(.medium))
                    TextField(L10n.verbatim("p0"), text: $draftFreeControlDID)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.body, design: .monospaced))
                }
                .disabled(isManualFormDisabled)
            }
        }
    }

    private var standardEncryptedServerPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            if availableServers.isEmpty {
                Text(L10n.Network.DNS.providerReturnedNoServerList)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                Picker(L10n.Network.DNS.selectServerNode, selection: $draftSelectedServer) {
                    ForEach(availableServers) { item in
                        Text(item.displayTitle).tag(item.name)
                    }
                }
                .disabled(isManualFormDisabled)

                if let selected = availableServers.first(where: { $0.name == draftSelectedServer }) {
                    VStack(alignment: .leading, spacing: 4) {
                        if let url = selected.url(for: draftProto), !url.isEmpty {
                            KeyValueRow(label: L10n.Network.DNS.endpointUrl, value: url, monospaced: true)
                        }
                        if !selected.address.isEmpty {
                            KeyValueRow(label: L10n.Common.ipv4Address, value: selected.address.joined(separator: ", "), monospaced: true)
                        }
                        if !selected.address6.isEmpty {
                            KeyValueRow(label: L10n.Common.ipv6Address, value: selected.address6.joined(separator: ", "), monospaced: true)
                        }
                    }
                    .padding(10)
                    .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
                }
            }
        }
    }

    private var manualEncryptedServersEditor: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.Network.DNS.customEncryptedDnsServers1)
                .font(.caption.weight(.medium))

            Text(NetworkDNSProtocol(rawValue: draftProto)?.urlHint ?? "sdns://...")
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack {
                TextField(L10n.Network.DNS.enterServerUrlEG, text: $newSecureServerInput)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(.body, design: .monospaced))
                Button(editingSecureServerID == nil ? L10n.Common.add : L10n.Common.update) {
                    addOrUpdateManualSecureServer()
                }
                .buttonStyle(.borderedProminent)
                .disabled(isManualFormDisabled || (editingSecureServerID == nil && draftManualSecureServers.count >= 5))

                if editingSecureServerID != nil {
                    Button(L10n.Common.cancel) {
                        editingSecureServerID = nil
                        newSecureServerInput = ""
                    }
                    .buttonStyle(.bordered)
                }
            }
            .disabled(isManualFormDisabled)

            if draftManualSecureServers.isEmpty {
                Text(L10n.Network.DNS.noServerAddressAddedYet)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(draftManualSecureServers) { entry in
                    HStack {
                        Text(entry.address)
                            .font(.callout)
                            .monospaced()
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer()
                        Button(L10n.Common.edit) {
                            editingSecureServerID = entry.id
                            newSecureServerInput = entry.address
                        }
                        .buttonStyle(.bordered)
                        Button(role: .destructive) {
                            draftManualSecureServers.removeAll { $0.id == entry.id }
                            if editingSecureServerID == entry.id {
                                editingSecureServerID = nil
                                newSecureServerInput = ""
                            }
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.bordered)
                        .accessibilityLabel(L10n.Network.DNS.deleteServer(entry.address))
                    }
                    .padding(.vertical, 2)
                }
                .disabled(isManualFormDisabled)
            }
        }
    }

    // MARK: - WAN & VPN DNS Cards

    private var wanDNSCard: some View {
        SectionCardView(
            title: L10n.Network.DNS.wanInterfaceDns,
            systemImage: "network",
            subtitle: L10n.Network.DNS.dnsAddressesObtainedRouterUpstream
        ) {
            if viewModel.wanDNSList.isEmpty {
                Text(L10n.Network.DNS.noWanDnsRecords)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(viewModel.wanDNSList) { item in
                        KeyValueRow(
                            label: item.displayInterfaceName,
                            value: item.dns.isEmpty ? L10n.Network.DNS.unassigned : item.dns.joined(separator: ", "),
                            monospaced: true
                        )
                    }
                }
            }
        }
    }

    private var vpnDNSCard: some View {
        SectionCardView(
            title: L10n.Network.DNS.vpnTunnelDns,
            systemImage: "lock.shield",
            subtitle: L10n.Network.DNS.dnsServersPushedActiveVpn
        ) {
            if viewModel.vpnDNSList.isEmpty {
                Text(L10n.Network.DNS.noActiveVpnTunnelDns)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(viewModel.vpnDNSList) { item in
                        let matchedTunnel = viewModel.systemStatus?.vpnclientStatus.first {
                            $0.tunnelID?.stringValue == item.tunnelID.stringValue
                        }
                        let label = matchedTunnel?.name ?? L10n.Common.tunnel(item.tunnelID.stringValue)
                        KeyValueRow(
                            label: label,
                            value: item.dns.isEmpty ? "--" : item.dns.joined(separator: ", "),
                            monospaced: true
                        )
                    }
                }
            }
        }
    }

    // MARK: - Draft Helpers & Submission

    private var hasUnsavedDNSChanges: Bool {
        viewModel.hasLoadedDNS && !draftMatchesConfig(viewModel.dnsConfig)
    }

    private func draftMatchesConfig(_ cfg: NetworkDNSConfig) -> Bool {
        draftManualEnable == cfg.manualEnable
            && draftOverrideVPN == cfg.overrideVPN
            && draftLocalDNS == cfg.manualLocalDNS
            && draftManualType == cfg.resolvedManualType
            && draftDNS1 == (cfg.manualList.count > 0 ? cfg.manualList[0] : "")
            && draftDNS2 == (cfg.manualList.count > 1 ? cfg.manualList[1] : "")
            && draftDNS3 == (cfg.manualList.count > 2 ? cfg.manualList[2] : "")
            && draftDNS4 == (cfg.manualList.count > 3 ? cfg.manualList[3] : "")
            && draftProvider == cfg.resolvedProvider
            && draftProto == cfg.resolvedProtocol
            && draftControlDType == cfg.controldType
            && draftControlDID == cfg.controldID
            && draftNextDNSID == cfg.nextdnsID
            && draftManualSecureServers.map(\.address) == cfg.secureManualList
    }

    private func syncDraftFromConfig() {
        let cfg = viewModel.dnsConfig
        lastSyncedDNSConfig = cfg
        validationError = nil
        draftManualEnable = cfg.manualEnable
        draftOverrideVPN = cfg.overrideVPN
        draftLocalDNS = cfg.manualLocalDNS
        draftManualType = cfg.resolvedManualType

        draftDNS1 = cfg.manualList.count > 0 ? cfg.manualList[0] : ""
        draftDNS2 = cfg.manualList.count > 1 ? cfg.manualList[1] : ""
        draftDNS3 = cfg.manualList.count > 2 ? cfg.manualList[2] : ""
        draftDNS4 = cfg.manualList.count > 3 ? cfg.manualList[3] : ""

        let provider = cfg.resolvedProvider
        draftProvider = provider
        draftProto = cfg.resolvedProtocol
        draftControlDType = cfg.controldType
        draftControlDID = cfg.controldID
        draftNextDNSID = cfg.nextdnsID

        if provider == "controld" {
            draftFreeControlDID = cfg.serversList.first ?? "p0"
            draftSelectedServer = ""
        } else {
            draftFreeControlDID = "p0"
            let firstAvailable = viewModel.dnsProviders.first(where: { $0.provider == provider })?.serverList.first?.name ?? ""
            draftSelectedServer = cfg.serversList.first ?? firstAvailable
        }
        draftManualSecureServers = cfg.secureManualList.map { EditableSecureServerEntry(address: $0) }
        editingSecureServerID = nil
    }

    private func handleProviderChanged(to newProvider: String) {
        validationError = nil
        let supportedProtos = viewModel.dnsProviders.first(where: { $0.provider == newProvider })?.supProto ?? ["dot", "doh"]
        if !supportedProtos.contains(draftProto) {
            draftProto = supportedProtos.first ?? "dot"
        }
        if newProvider == "controld" {
            if draftFreeControlDID.isEmpty {
                draftFreeControlDID = "p0"
            }
        } else if newProvider != "nextdns" && newProvider != "manual" {
            let servers = viewModel.dnsProviders.first(where: { $0.provider == newProvider })?.serverList ?? []
            if !servers.contains(where: { $0.name == draftSelectedServer }) {
                draftSelectedServer = servers.first?.name ?? ""
            }
        }
    }

    private func applyPreset(_ preset: NetworkDNSPreset) {
        draftDNS1 = preset.dns1
        draftDNS2 = preset.dns2
        draftDNS3 = preset.dns3
        draftDNS4 = preset.dns4
        validationError = nil
    }

    private func addOrUpdateManualSecureServer() {
        let trimmed = newSecureServerInput.trimmingCharacters(in: .whitespacesAndNewlines)
        if let err = NetworkDNSValidation.validateEncryptedServerAddress(trimmed, protocolName: draftProto) {
            validationError = err
            return
        }
        let isDuplicate = draftManualSecureServers.contains { existing in
            if existing.id == editingSecureServerID { return false }
            return existing.address == trimmed
        }
        if isDuplicate {
            validationError = L10n.Network.DNS.serverAddressAlreadyList
            return
        }
        validationError = nil
        if let editID = editingSecureServerID,
           let editIdx = draftManualSecureServers.firstIndex(where: { $0.id == editID }) {
            draftManualSecureServers[editIdx].address = trimmed
            editingSecureServerID = nil
        } else {
            draftManualSecureServers.append(EditableSecureServerEntry(address: trimmed))
        }
        newSecureServerInput = ""
    }

    private func applyManualConfig() async {
        let params = NetworkDNSSetManualParams(
            manualEnable: draftManualEnable,
            overrideVPN: draftOverrideVPN,
            manualLocalDNS: draftLocalDNS,
            manualType: draftManualType,
            manualList: [draftDNS1, draftDNS2, draftDNS3, draftDNS4],
            provider: draftProvider,
            proto: draftProto,
            controldType: draftControlDType,
            controldID: draftControlDID,
            freeControlDID: draftFreeControlDID,
            nextdnsID: draftNextDNSID,
            dnsServer: draftSelectedServer,
            secureManualList: draftManualSecureServers.map(\.address)
        )
        if let error = NetworkDNSValidation.validateManualDNSParams(params) {
            validationError = error
            return
        }
        validationError = nil
        await viewModel.saveDNSManualConfig(params)
    }
}

// MARK: - DNS Options Sheet (`rebind_protection`, `force_dns`)

private struct NetworkDNSOptionsSheet: View {
    @Environment(\.dismiss) private var dismiss

    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: NetworkF29ViewModel

    @State private var rebindProtection: Bool = false
    @State private var forceDNS: Bool = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(L10n.Network.DNS.advancedDnsOptions)
                    .font(.title3.weight(.semibold))
                Spacer()
            }
            .padding()

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Toggle(isOn: $rebindProtection) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L10n.Network.DNS.dnsRebindProtection)
                                .font(.callout.weight(.medium))
                            Text(L10n.Network.DNS.blockPrivateIpResponsesPublic)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Divider()

                    Toggle(isOn: $forceDNS) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L10n.Network.DNS.forceAllClientsUseRouter)
                                .font(.callout.weight(.medium))
                            Text(L10n.Network.DNS.interceptDnsRequestsLanDevices)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    if (appViewModel.systemInfo?.supportsBark ?? false) && forceDNS {
                        NetworkWarningBanner(
                            tone: .warning,
                            title: L10n.Network.DNS.barkParentalControlsCompatibility,
                            message: L10n.Network.DNS.forceDnsMayOverrideBark
                        )
                    }
                }
                .padding()
            }

            Divider()

            HStack {
                Spacer()
                Button(L10n.Common.cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                SaveActionButton(
                    title: L10n.Common.save,
                    savingTitle: L10n.Common.saving,
                    isSaving: viewModel.isSavingDNS
                ) {
                    let ok = await viewModel.saveDNSOptions(
                        rebindProtection: rebindProtection,
                        forceDNS: forceDNS
                    )
                    if ok {
                        dismiss()
                    }
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(minWidth: 460, minHeight: 320)
        .onAppear {
            rebindProtection = viewModel.dnsConfig.rebindProtection
            forceDNS = viewModel.dnsConfig.forceDNS
        }
    }
}

// MARK: - DNS Hosts Editor Sheet (`dns.get_host` / `dns.set_host`)

private struct NetworkDNSHostsSheet: View {
    @Environment(\.dismiss) private var dismiss

    @Bindable var viewModel: NetworkF29ViewModel
    @State private var draftContent: String = ""
    @State private var invalidLines: [Int] = []

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(L10n.Network.DNS.editLocalHosts)
                    .font(.title3.weight(.semibold))
                Spacer()
                if viewModel.isLoadingHosts {
                    ProgressView().controlSize(.small)
                }
            }
            .padding()

            Divider()

            VStack(alignment: .leading, spacing: 12) {
                NetworkWarningBanner(
                    tone: .info,
                    title: L10n.Network.DNS.formatGuide,
                    message: L10n.Network.DNS.oneEntryPerLineIp
                )

                if !invalidLines.isEmpty {
                    let lineText = invalidLines.prefix(8).map(String.init).joined(separator: ", ")
                    NetworkWarningBanner(
                        tone: .critical,
                        title: L10n.Network.DNS.hostsSyntaxError,
                        message: L10n.Network.DNS.invalidFormatOnLineS(lineText)
                    )
                }

                ZStack {
                    TextEditor(text: $draftContent)
                        .font(.system(.callout, design: .monospaced))
                        .padding(6)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(invalidLines.isEmpty ? Color.primary.opacity(0.15) : Color.red, lineWidth: 1)
                        )
                        .onChange(of: draftContent) { _, newValue in
                            invalidLines = NetworkDNSValidation.invalidHostLineNumbers(in: newValue)
                        }

                    if viewModel.isLoadingHosts && draftContent.isEmpty {
                        ProgressView(L10n.Network.DNS.readingHosts)
                    }
                }
            }
            .padding()

            Divider()

            HStack {
                Button(L10n.Network.DNS.reload) {
                    Task {
                        await viewModel.loadDNSHosts()
                        draftContent = viewModel.hostsContent
                        invalidLines = NetworkDNSValidation.invalidHostLineNumbers(in: draftContent)
                    }
                }
                .disabled(viewModel.isLoadingHosts || viewModel.isSavingHosts)
                Spacer()
                Button(L10n.Common.cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                SaveActionButton(
                    title: L10n.Common.save,
                    savingTitle: L10n.Common.saving,
                    isSaving: viewModel.isSavingHosts,
                    isDisabled: !invalidLines.isEmpty || viewModel.isLoadingHosts
                ) {
                    invalidLines = NetworkDNSValidation.invalidHostLineNumbers(in: draftContent)
                    guard invalidLines.isEmpty else { return }
                    let ok = await viewModel.saveDNSHosts(draftContent)
                    if ok {
                        dismiss()
                    }
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(minWidth: 560, minHeight: 460)
        .onAppear {
            draftContent = viewModel.hostsContent
            invalidLines = NetworkDNSValidation.invalidHostLineNumbers(in: draftContent)
        }
        .task {
            await viewModel.loadDNSHosts()
            draftContent = viewModel.hostsContent
            invalidLines = NetworkDNSValidation.invalidHostLineNumbers(in: draftContent)
        }
    }
}
