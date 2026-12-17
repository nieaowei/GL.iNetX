import SwiftUI

struct UPnPSectionView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: NetworkF211ViewModel

    @State private var draftEnabled: Bool = false
    @State private var currentPage: Int = 1
    @State private var searchQuery: String = ""
    @State private var deletingMapping: NetworkUPnPMappingItem?

    private let pageSize = 20

    private var isOperationLocked: Bool {
        !viewModel.isRouterMode || viewModel.isTapS2sActive
    }

    private func computeFilteredMappings() -> [NetworkUPnPMappingItem] {
        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return viewModel.upnpMappings }
        return viewModel.upnpMappings.filter { item in
            item.displayDescription.localizedCaseInsensitiveContains(trimmed)
                || item.protocolName.localizedCaseInsensitiveContains(trimmed)
                || String(item.externalPort).contains(trimmed)
                || item.internalTargetDisplay.localizedCaseInsensitiveContains(trimmed)
        }
    }

    var body: some View {
        Group {
            if viewModel.isLoadingUPnP && !viewModel.hasLoadedUPnP {
                SectionCardView(
                    title: L10n.Network.NAT.upnpSettings,
                    systemImage: "arrow.left.arrow.right.circle",
                    subtitle: L10n.Network.NAT.automaticallyRespondsIgdPortMapping,
                    showsContent: false,
                    headerAccessory: {
                        ProgressView()
                            .controlSize(.small)
                    }
                ) {
                    EmptyView()
                }
            } else if !viewModel.hasLoadedUPnP, let errorMessage = viewModel.upnpErrorMessage {
                SectionCardView(
                    title: L10n.Network.NAT.upnpSettings,
                    systemImage: "arrow.left.arrow.right.circle",
                    subtitle: L10n.Network.NAT.automaticallyRespondsIgdPortMapping
                ) {
                    InlineBannerView(
                        tone: .critical,
                        title: L10n.Network.NAT.failedToLoadUpnpConfiguration,
                        message: errorMessage,
                        actionTitle: L10n.Common.retry
                    ) {
                        Task {
                            await viewModel.loadUPnPData(
                                systemInfo: appViewModel.systemInfo,
                                isBackgroundRefresh: false
                            )
                            syncDraftFromConfig()
                        }
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    if viewModel.isTapS2sActive {
                        NetworkWarningBanner(
                            tone: .warning,
                            title: L10n.Network.tapS2sVpnBridgeMode,
                            message: L10n.Network.NAT.activeTapS2sTunnelPresent
                        )
                    }

                    NetworkWarningBanner(
                        tone: .info,
                        title: L10n.Network.NAT.securityRiskNotice,
                        message: L10n.Network.NAT.upnpIgdLetsLanApps
                    )

                    SectionCardView(
                        title: L10n.Network.NAT.upnpSettings,
                        systemImage: "arrow.left.arrow.right.circle",
                        subtitle: L10n.Network.NAT.automaticallyRespondsIgdPortMapping,
                        showsContent: viewModel.upnpConfig.enabled,
                        headerAccessory: {
                            HStack(spacing: 8) {
                                if viewModel.isSavingUPnP {
                                    ProgressView()
                                        .controlSize(.small)
                                }
                                Toggle(
                                    L10n.Network.NAT.enableUpnp,
                                    isOn: Binding(
                                        get: { draftEnabled },
                                        set: { newValue in
                                            draftEnabled = newValue
                                            Task {
                                                let ok = await viewModel.saveUPnPConfig(enabled: newValue)
                                                if !ok {
                                                    syncDraftFromConfig()
                                                }
                                            }
                                        }
                                    )
                                )
                                .labelsHidden()
                                .toggleStyle(.switch)
                                .disabled(isOperationLocked || viewModel.isSavingUPnP)
                            }
                        }
                    ) {
                        HStack {
                            StatusBadgeView(
                                text: L10n.Common.on,
                                tone: .positive
                            )
                            Text(L10n.Network.NAT.policyMode(viewModel.upnpConfig.policyMode))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                        }
                    }

                    if viewModel.upnpConfig.enabled {
                        SectionCardView(
                            title: L10n.Network.NAT.currentAutoMappedPorts(viewModel.upnpMappings.count),
                            systemImage: "list.bullet.rectangle",
                            subtitle: L10n.Network.NAT.theseEntriesWereAutomaticallyCreated
                        ) {
                            if viewModel.upnpMappings.isEmpty {
                                EmptyInlineStateView(
                                    title: L10n.Network.NAT.noActiveUpnpPortMappings,
                                    systemImage: "list.bullet.rectangle",
                                    description: L10n.Network.NAT.entriesWillAppearHereWhen
                                )
                            } else {
                                let filtered = computeFilteredMappings()
                                let pages = max(1, Int(ceil(Double(filtered.count) / Double(pageSize))))
                                let clampedPage = min(max(1, currentPage), pages)
                                let start = (clampedPage - 1) * pageSize
                                let end = min(filtered.count, start + pageSize)
                                let paged: [NetworkUPnPMappingItem] = start < end ? Array(filtered[start..<end]) : []

                                VStack(spacing: 10) {
                                    HStack(spacing: 6) {
                                        Image(systemName: "magnifyingglass")
                                            .foregroundStyle(.secondary)
                                        TextField(L10n.Network.NAT.searchDescriptionProtocolExternalPort, text: $searchQuery)
                                            .textFieldStyle(.plain)
                                            .onChange(of: searchQuery) { _, _ in
                                                currentPage = 1
                                            }
                                        if !searchQuery.isEmpty {
                                            Button {
                                                searchQuery = ""
                                                currentPage = 1
                                            } label: {
                                                Image(systemName: "xmark.circle.fill")
                                                    .foregroundStyle(.secondary)
                                            }
                                            .buttonStyle(.plain)
                                            .accessibilityLabel(L10n.Common.clearSearch)
                                        }
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))

                                    if paged.isEmpty {
                                        EmptyInlineStateView(
                                            title: L10n.Network.NAT.noMatchingUpnpMappingsFound,
                                            systemImage: "magnifyingglass",
                                            description: L10n.Network.tryAdjustingYourSearchKeywords
                                        )
                                    } else {
                                        LazyVStack(spacing: 8) {
                                            ForEach(paged) { item in
                                                upnpMappingRow(item)
                                            }
                                        }
                                    }

                                    if pages > 1 {
                                        HStack {
                                            Text(L10n.Network.NAT.pageOf(clampedPage, pages))
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                            Spacer()
                                            Button(L10n.Common.previous) {
                                                currentPage = max(1, currentPage - 1)
                                            }
                                            .disabled(currentPage <= 1)
                                            Button(L10n.Common.next) {
                                                currentPage = min(pages, currentPage + 1)
                                            }
                                            .disabled(currentPage >= pages)
                                        }
                                        .padding(.top, 4)
                                    }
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
        .onChange(of: viewModel.upnpConfig) { _, _ in
            syncDraftFromConfig()
        }
        .onChange(of: viewModel.hasLoadedUPnP) { _, loaded in
            if loaded {
                syncDraftFromConfig()
            }
        }
        .onChange(of: viewModel.upnpMappings.count) { _, _ in
            let pages = max(1, Int(ceil(Double(computeFilteredMappings().count) / Double(pageSize))))
            if currentPage > pages {
                currentPage = pages
            }
        }
        .onDisappear {
            viewModel.stopUPnPMappingPolling()
        }
        .confirmationDialog(
            L10n.Network.NAT.deleteUpnpMapping,
            isPresented: Binding(
                get: { deletingMapping != nil },
                set: { if !$0 { deletingMapping = nil } }
            ),
            titleVisibility: .visible,
            presenting: deletingMapping
        ) { item in
            Button(L10n.Common.delete, role: .destructive) {
                deletingMapping = nil
                Task {
                    await viewModel.deleteUPnPMapping(item)
                }
            }
            Button(L10n.Common.cancel, role: .cancel) {
                deletingMapping = nil
            }
        } message: { item in
            Text(L10n.Network.NAT.deleteExternalPort(item.displayDescription, item.externalPort, item.internalTargetDisplay))
        }
    }

    private func syncDraftFromConfig() {
        draftEnabled = viewModel.upnpConfig.enabled
    }

    private func upnpMappingRow(_ item: NetworkUPnPMappingItem) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(item.displayDescription)
                        .font(.body.weight(.medium))
                    StatusBadgeView(text: item.protocolName.uppercased(), tone: .accent)
                }
                FlowLayout(spacing: 12) {
                    Text(L10n.Network.NAT.externalPort(item.externalPort))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                    Text(L10n.Network.NAT.internalDestination(item.internalTargetDisplay))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospaced()
                    Text(L10n.Network.NAT.lease(item.formattedLease))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Button(role: .destructive) {
                deletingMapping = item
            } label: {
                Image(systemName: "trash")
            }
            .buttonStyle(.bordered)
            .disabled(isOperationLocked || viewModel.isDeletingUPnPMapping)
            .help(L10n.Network.NAT.deleteThisUpnpMapping)
            .accessibilityLabel(L10n.Network.NAT.deleteThisUpnpMapping)
        }
        .padding(10)
        .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
    }
}

struct UPnPSettingsView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: NetworkF211ViewModel

    var body: some View {
        NATAndUPnPView(appViewModel: appViewModel, viewModel: viewModel)
    }
}

// MARK: - IGMP Snooping View

struct IGMPSettingsView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: NetworkF211ViewModel

    @State private var draftEnable: Bool = false
    @State private var draftVersion: Int = 3

    private var reloadTrigger: NetworkReloadTrigger {
        NetworkReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var isOperationLocked: Bool {
        !viewModel.isRouterMode || viewModel.isTapS2sActive || viewModel.isSettlingIGMP
    }

    private var hasUnsavedChanges: Bool {
        viewModel.hasLoadedIGMP && (
            draftEnable != viewModel.igmpConfig.enable || draftVersion != viewModel.igmpConfig.version
        )
    }

    private var shouldWarnUnsavedChanges: Bool {
        hasUnsavedChanges && !viewModel.isSavingIGMP && !viewModel.isSettlingIGMP
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingIGMP && !viewModel.hasLoadedIGMP,
            errorMessage: viewModel.hasLoadedIGMP ? nil : viewModel.igmpErrorMessage,
            retryAction: {
                await viewModel.loadIGMPData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
            }
        ) {
            PageScrollContainer(maxWidth: .standard) {
                NetworkNonRouterModeBanner(
                    systemStatus: viewModel.systemStatus,
                    featureName: "IGMP Snooping"
                )

                    if viewModel.isSettlingIGMP {
                        NetworkWarningBanner(
                            tone: .info,
                            title: L10n.Network.NAT.restartingIgmpProxyNetworkInterfaces,
                            message: L10n.Network.NAT.routerNeeds15SecondsRebuild
                        )
                    }

                    SectionCardView(
                        title: L10n.Network.NAT.igmpSnoopingMulticastProxy,
                        systemImage: "dot.radiowaves.left.and.right",
                        subtitle: L10n.Network.NAT.optimizeIptvLanMulticastDistribution,
                        showsContent: draftEnable,
                        headerAccessory: {
                            HStack(spacing: 8) {
                                if viewModel.isSavingIGMP || viewModel.isSettlingIGMP {
                                    ProgressView()
                                        .controlSize(.small)
                                }
                                Toggle(
                                    L10n.Network.NAT.enableIgmpSnooping,
                                    isOn: Binding(
                                        get: { draftEnable },
                                        set: { newValue in
                                            draftEnable = newValue
                                            if !newValue && viewModel.igmpConfig.enable {
                                                Task {
                                                    let ok = await viewModel.saveIGMPConfig(enable: false, version: draftVersion)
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
                                .disabled(isOperationLocked || viewModel.isSavingIGMP)
                            }
                        }
                    ) {
                        VStack(alignment: .leading, spacing: 14) {
                            Picker(L10n.Network.NAT.igmpVersion, selection: $draftVersion) {
                                Text(L10n.verbatim("IGMP v1")).tag(1)
                                Text(L10n.verbatim("IGMP v2")).tag(2)
                                Text(L10n.Network.NAT.igmpV3Recommended).tag(3)
                            }
                            .pickerStyle(.segmented)
                            .disabled(!draftEnable || isOperationLocked || viewModel.isSavingIGMP)

                            Text(L10n.Network.NAT.afterChangingIgmpSettingsRouter)
                                .font(.caption)
                                .foregroundStyle(.secondary)

                            HStack {
                                StatusBadgeView(
                                    text: viewModel.igmpConfig.enable ? L10n.Network.NAT.enabledV(viewModel.igmpConfig.version) : L10n.Common.off,
                                    tone: viewModel.igmpConfig.enable ? .positive : .neutral
                                )
                                Spacer()
                                SaveActionButton(
                                    title: L10n.Common.apply,
                                    savingTitle: viewModel.isSettlingIGMP ? L10n.Network.NAT.waitingToTakeEffect15s : L10n.Common.saving,
                                    isSaving: viewModel.isSavingIGMP || viewModel.isSettlingIGMP,
                                    isDisabled: isOperationLocked || !hasUnsavedChanges
                                ) {
                                    await viewModel.saveIGMPConfig(enable: draftEnable, version: draftVersion)
                                }
                            }
                        }
                    }
            }
        }
        .navigationTitle(L10n.Common.igmpMulticast)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if viewModel.isRefreshingIGMP {
                    ProgressView()
                        .controlSize(.small)
                }
                Button {
                    Task {
                        await viewModel.loadIGMPData(
                            systemInfo: appViewModel.systemInfo,
                            isBackgroundRefresh: viewModel.hasLoadedIGMP
                        )
                        syncDraftFromConfig()
                    }
                } label: {
                    Label(L10n.Common.refresh, systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.isLoadingIGMP || viewModel.isRefreshingIGMP || viewModel.isSettlingIGMP)
            }
        }
        .onAppear {
            if viewModel.hasLoadedIGMP {
                syncDraftFromConfig()
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            await viewModel.loadIGMPData(
                systemInfo: appViewModel.systemInfo,
                isBackgroundRefresh: viewModel.hasLoadedIGMP
            )
            syncDraftFromConfig()
        }
        .onChange(of: viewModel.igmpConfig) { _, _ in
            syncDraftFromConfig()
        }
        .onChange(of: shouldWarnUnsavedChanges) { _, dirty in
            appViewModel.setUnsavedChanges(dirty, forPage: L10n.Common.igmpMulticast)
        }
        .onDisappear {
            appViewModel.setUnsavedChanges(false, forPage: L10n.Common.igmpMulticast)
        }
    }

    private func syncDraftFromConfig() {
        draftEnable = viewModel.igmpConfig.enable
        draftVersion = viewModel.igmpConfig.version
    }
}
