import SwiftUI
import UniformTypeIdentifiers

enum VPNClientProtocol: String, CaseIterable, Identifiable, Sendable {
    case wireguard = "WireGuard"
    case openvpn = "OpenVPN"

    var id: String { rawValue }
}

enum OVPNAuthPromptMode: Identifiable, Equatable, Sendable {
    case pendingUpload(groupID: Int, groupName: String, check: OVPNClientCheckConfigResponse)
    case editGroup(OVPNClientGroupItem)

    var id: String {
        switch self {
        case .pendingUpload(let groupID, _, _):
            return "pendingUpload-\(groupID)"
        case .editGroup(let group):
            return "editGroup-\(group.groupID)"
        }
    }
}

struct VPNClientView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: VPNViewModel
    let protocolType: VPNClientProtocol

    init(
        appViewModel: RouterAppViewModel,
        viewModel: VPNViewModel,
        protocolType: VPNClientProtocol = .wireguard
    ) {
        self._appViewModel = Bindable(appViewModel)
        self._viewModel = Bindable(viewModel)
        self.protocolType = protocolType
    }

    // Group management
    @State private var showAddGroupSheet = false
    @State private var newGroupName = ""
    @State private var renameGroupTarget: (id: Int, name: String, isWG: Bool)?
    @State private var renameGroupText = ""

    // File importer
    private enum FileImportTarget {
        case wireguard
        case openvpn
    }

    private struct WGPeerEditorRoute: Identifiable {
        let id = UUID()
        let groupID: Int
        let peer: WGClientPeerItem?
    }

    @State private var activeFileImportTarget: FileImportTarget?
    @State private var wgPeerEditorRoute: WGPeerEditorRoute?
    @State private var ovpnAuthPromptMode: OVPNAuthPromptMode?
    @State private var ovpnAskpassInput = ""
    @State private var ovpnUsernameInput = ""
    @State private var ovpnPasswordInput = ""

    // Rename OVPN config
    @State private var renameOVPNTarget: OVPNClientConfigItem?
    @State private var renameOVPNText = ""

    // Provider credentials
    @State private var providerUsername = ""
    @State private var providerPassword = ""

    // Search & confirmations
    @State private var wgPeerSearch = ""
    @State private var ovpnConfigSearch = ""
    @State private var confirmDeleteWGGroup: WGClientGroupItem?
    @State private var confirmLogoutWGGroup: WGClientGroupItem?
    @State private var confirmClearAllWGGroup: WGClientGroupItem?
    @State private var confirmDeleteWGPeer: (groupID: Int, peer: WGClientPeerItem)?
    @State private var confirmDeleteOVPNGroup: OVPNClientGroupItem?
    @State private var confirmClearOVPNCredsGroup: OVPNClientGroupItem?
    @State private var confirmClearAllOVPNGroup: OVPNClientGroupItem?
    @State private var confirmDeleteOVPNConfig: (groupID: Int, item: OVPNClientConfigItem)?

    private var reloadTrigger: VPNReloadTrigger {
        VPNReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var supportsObfuscation: Bool {
        appViewModel.systemInfo?.softwareFeature?.obfuscation == true
    }

    var body: some View {
        contentWithWGDialogs
            .confirmationDialog(
                L10n.VPN.Client.deleteOpenvpnGroup,
                isPresented: Binding(get: { confirmDeleteOVPNGroup != nil }, set: { if !$0 { confirmDeleteOVPNGroup = nil } }),
                titleVisibility: .visible,
                presenting: confirmDeleteOVPNGroup
            ) { group in
                Button(L10n.Common.deleteFormatted(group.groupName), role: .destructive) {
                    confirmDeleteOVPNGroup = nil
                    Task { await viewModel.removeOVPNGroup(groupID: group.groupID) }
                }
                Button(L10n.Common.cancel, role: .cancel) { confirmDeleteOVPNGroup = nil }
            }
            .confirmationDialog(
                L10n.VPN.Client.clearAuthenticationCredentials,
                isPresented: Binding(get: { confirmClearOVPNCredsGroup != nil }, set: { if !$0 { confirmClearOVPNCredsGroup = nil } }),
                titleVisibility: .visible,
                presenting: confirmClearOVPNCredsGroup
            ) { group in
                Button(L10n.Common.clearCredentials, role: .destructive) {
                    confirmClearOVPNCredsGroup = nil
                    Task { await viewModel.clearOVPNUserPass(groupID: group.groupID) }
                }
                Button(L10n.Common.cancel, role: .cancel) { confirmClearOVPNCredsGroup = nil }
            }
            .confirmationDialog(
                L10n.VPN.Client.clearAllOpenvpnProfilesGroup,
                isPresented: Binding(get: { confirmClearAllOVPNGroup != nil }, set: { if !$0 { confirmClearAllOVPNGroup = nil } }),
                titleVisibility: .visible,
                presenting: confirmClearAllOVPNGroup
            ) { group in
                Button(L10n.Common.clearAll, role: .destructive) {
                    confirmClearAllOVPNGroup = nil
                    Task { await viewModel.deleteOVPNConfigs(groupID: group.groupID, clearAll: true) }
                }
                Button(L10n.Common.cancel, role: .cancel) { confirmClearAllOVPNGroup = nil }
            }
            .confirmationDialog(
                L10n.VPN.Client.deleteOpenvpnProfile,
                isPresented: Binding(get: { confirmDeleteOVPNConfig != nil }, set: { if !$0 { confirmDeleteOVPNConfig = nil } }),
                titleVisibility: .visible
            ) {
                if let target = confirmDeleteOVPNConfig {
                    Button(L10n.Common.deleteFormatted(target.item.name), role: .destructive) {
                        confirmDeleteOVPNConfig = nil
                        Task { await viewModel.deleteOVPNConfigs(groupID: target.groupID, clientID: target.item.clientID, clearAll: false) }
                    }
                }
                Button(L10n.Common.cancel, role: .cancel) { confirmDeleteOVPNConfig = nil }
            }
    }

    private var baseContent: some View {
        Group {
            if protocolType == .wireguard {
                wireGuardBody
            } else {
                openVPNBody
            }
        }
        .navigationTitle(protocolType == .wireguard ? L10n.Common.wireguardClient : L10n.Common.openvpnClient)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    newGroupName = ""
                    showAddGroupSheet = true
                } label: {
                    Label(L10n.Common.newGroup, systemImage: "plus")
                }
                .help(protocolType == .wireguard ? L10n.VPN.Client.newCustomGroup : L10n.Common.newGroup)

                ToolbarRefreshControls(
                    isRefreshing: protocolType == .wireguard ? viewModel.isRefreshingWGClient : viewModel.isRefreshingOVPNClient
                ) {
                    if protocolType == .wireguard {
                        await viewModel.loadWGClientData(isBackgroundRefresh: true)
                    } else {
                        await viewModel.loadOVPNClientData(isBackgroundRefresh: true)
                    }
                }
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            if protocolType == .wireguard {
                await viewModel.loadWGClientData(isBackgroundRefresh: viewModel.hasLoadedWGClient)
            } else {
                await viewModel.loadOVPNClientData(isBackgroundRefresh: viewModel.hasLoadedOVPNClient)
            }
        }
        .fileImporter(
            isPresented: Binding(
                get: { activeFileImportTarget != nil },
                set: { if !$0 { activeFileImportTarget = nil } }
            ),
            allowedContentTypes: allowedConfigTypes(includeOVPN: activeFileImportTarget == .openvpn),
            allowsMultipleSelection: false
        ) { result in
            let isWG = activeFileImportTarget == .wireguard
            activeFileImportTarget = nil
            handleFileImport(result: result, isWireGuard: isWG)
        }
    }

    private var contentWithSheets: some View {
        baseContent
            .sheet(isPresented: $showAddGroupSheet) {
                groupNameSheet(
                    title: protocolType == .wireguard ? L10n.VPN.Client.newWireguardGroup : L10n.VPN.Client.newOpenvpnGroup,
                    name: $newGroupName,
                    isSaving: protocolType == .wireguard ? viewModel.isSavingWGClient : viewModel.isSavingOVPNClient
                ) {
                    let ok: Bool
                    if protocolType == .wireguard {
                        ok = await viewModel.addWGGroup(name: newGroupName)
                    } else {
                        ok = await viewModel.addOVPNGroup(name: newGroupName)
                    }
                    if ok {
                        newGroupName = ""
                        showAddGroupSheet = false
                    }
                }
            }
            .sheet(isPresented: Binding(
                get: { renameGroupTarget != nil },
                set: { if !$0 { renameGroupTarget = nil } }
            )) {
                if let target = renameGroupTarget {
                    groupNameSheet(
                        title: L10n.VPN.Client.renameGroup,
                        name: $renameGroupText,
                        isSaving: target.isWG ? viewModel.isSavingWGClient : viewModel.isSavingOVPNClient
                    ) {
                        let ok: Bool
                        if target.isWG {
                            ok = await viewModel.renameWGGroup(groupID: target.id, name: renameGroupText, currentName: target.name)
                        } else {
                            ok = await viewModel.updateOVPNGroup(groupID: target.id, groupName: renameGroupText, currentName: target.name)
                        }
                        if ok {
                            renameGroupTarget = nil
                        }
                    }
                }
            }
            .sheet(item: $wgPeerEditorRoute) { route in
                WGClientPeerEditorSheet(
                    viewModel: viewModel,
                    groupID: route.groupID,
                    peer: route.peer,
                    supportsObfuscation: supportsObfuscation
                )
            }
            .sheet(item: $renameOVPNTarget) { item in
                groupNameSheet(
                    title: L10n.VPN.Client.renameOpenvpnConfig,
                    name: $renameOVPNText,
                    isSaving: viewModel.isSavingOVPNClient
                ) {
                    if let group = viewModel.selectedOVPNGroup {
                        let ok = await viewModel.renameOVPNConfig(
                            groupID: group.groupID,
                            clientID: item.clientID,
                            newName: renameOVPNText,
                            currentName: item.name
                        )
                        if ok {
                            renameOVPNTarget = nil
                        }
                    }
                }
            }
            .sheet(item: $ovpnAuthPromptMode) { mode in
                ovpnAuthPromptSheet(mode: mode)
            }
            .onChange(of: ovpnAuthPromptMode) { oldValue, newValue in
                if newValue == nil, case .pendingUpload = oldValue {
                    viewModel.clearPendingOVPNUpload()
                }
            }
    }

    private var contentWithWGDialogs: some View {
        contentWithSheets
            .confirmationDialog(
                L10n.VPN.Client.deleteWireguardGroup,
                isPresented: Binding(get: { confirmDeleteWGGroup != nil }, set: { if !$0 { confirmDeleteWGGroup = nil } }),
                titleVisibility: .visible,
                presenting: confirmDeleteWGGroup
            ) { group in
                Button(L10n.Common.deleteFormatted(group.groupName), role: .destructive) {
                    confirmDeleteWGGroup = nil
                    Task { await viewModel.removeWGGroup(groupID: group.groupID) }
                }
                Button(L10n.Common.cancel, role: .cancel) { confirmDeleteWGGroup = nil }
            } message: { group in
                Text(L10n.VPN.Client.permanentlyDeletesGroupAllNode)
            }
            .confirmationDialog(
                L10n.VPN.Client.signOutOfProviderAccount,
                isPresented: Binding(get: { confirmLogoutWGGroup != nil }, set: { if !$0 { confirmLogoutWGGroup = nil } }),
                titleVisibility: .visible,
                presenting: confirmLogoutWGGroup
            ) { group in
                Button(L10n.VPN.Client.signOut, role: .destructive) {
                    confirmLogoutWGGroup = nil
                    Task { await viewModel.clearWGUserPass(groupID: group.groupID) }
                }
                Button(L10n.Common.cancel, role: .cancel) { confirmLogoutWGGroup = nil }
            }
            .confirmationDialog(
                L10n.VPN.Client.clearAllPeersGroup,
                isPresented: Binding(get: { confirmClearAllWGGroup != nil }, set: { if !$0 { confirmClearAllWGGroup = nil } }),
                titleVisibility: .visible,
                presenting: confirmClearAllWGGroup
            ) { group in
                Button(L10n.Common.clearAll, role: .destructive) {
                    confirmClearAllWGGroup = nil
                    Task { await viewModel.deleteWGPeers(groupID: group.groupID, clearAll: true) }
                }
                Button(L10n.Common.cancel, role: .cancel) { confirmClearAllWGGroup = nil }
            }
            .confirmationDialog(
                L10n.VPN.Client.deletePeer,
                isPresented: Binding(get: { confirmDeleteWGPeer != nil }, set: { if !$0 { confirmDeleteWGPeer = nil } }),
                titleVisibility: .visible
            ) {
                if let target = confirmDeleteWGPeer {
                    Button(L10n.Common.deleteFormatted(target.peer.name), role: .destructive) {
                        confirmDeleteWGPeer = nil
                        Task { await viewModel.deleteWGPeers(groupID: target.groupID, peerID: target.peer.peerID, clearAll: false) }
                    }
                }
                Button(L10n.Common.cancel, role: .cancel) { confirmDeleteWGPeer = nil }
            }
    }

    // MARK: - WireGuard Client View

    private var wireGuardBody: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingWGClient && !viewModel.hasLoadedWGClient,
            errorMessage: viewModel.hasLoadedWGClient ? nil : viewModel.wgClientErrorMessage,
            loadingMessage: L10n.VPN.Client.loadingWireguardClientSettings,
            retryAction: { await viewModel.loadWGClientData() }
        ) {
            PageScrollContainer(maxWidth: .standard, spacing: 18) {
                wgGroupsCard
                if let group = viewModel.selectedWGGroup {
                    if group.isProvider {
                        wgProviderCard(group)
                    }
                    wgPeersCard(group)
                }
            }
        }
    }

    private var wgGroupsCard: some View {
        SectionCardView(
            title: L10n.VPN.Client.wireguardProfileGroups,
            systemImage: "folder",
            subtitle: L10n.VPN.Client.remainingAvailableServerNodeConfig(viewModel.wgMaxClient)
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Button {
                        newGroupName = ""
                        showAddGroupSheet = true
                    } label: {
                        Label(L10n.VPN.Client.newCustomGroup, systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)

                    Spacer()

                    if let group = viewModel.selectedWGGroup, group.isCustom {
                        Button(L10n.Common.rename) {
                            renameGroupText = group.groupName
                            renameGroupTarget = (group.groupID, group.groupName, true)
                        }
                        .buttonStyle(.bordered)

                        Button(L10n.Common.deleteGroup, role: .destructive) {
                            confirmDeleteWGGroup = group
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.isSavingWGClient)
                    }
                }

                if viewModel.wgGroups.isEmpty {
                    Text(L10n.VPN.Client.noWireguardGroupsCreateGroup)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(viewModel.wgGroups) { group in
                                let isSelected = viewModel.selectedWGGroup?.groupID == group.groupID
                                Button {
                                    Task { await viewModel.loadWGConfigs(forGroupID: group.groupID) }
                                } label: {
                                    HStack(spacing: 6) {
                                        Text(group.groupName)
                                        Text(L10n.verbatim("(\(group.peerCount))"))
                                            .foregroundStyle(.secondary)
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(
                                        isSelected ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.10),
                                        in: Capsule()
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
        }
    }

    private func wgProviderCard(_ group: WGClientGroupItem) -> some View {
        SectionCardView(
            title: L10n.VPN.Client.providerAccount(group.groupName),
            systemImage: "person.badge.key",
            subtitle: group.isThirdPartyAzireOrMullvad ? L10n.VPN.Client.fetchConfigurationUsingThirdParty : L10n.VPN.Client.syncNodesUsingWgClient
        ) {
            VStack(alignment: .leading, spacing: 10) {
                if let user = group.username, !user.isEmpty {
                    KeyValueRow(label: L10n.VPN.Client.accountBound, value: user)
                    HStack(spacing: 10) {
                        Button {
                            Task { await viewModel.updateWGProviderConfig(group: group) }
                        } label: {
                            HStack(spacing: 6) {
                                if viewModel.isSavingWGClient {
                                    ProgressView().controlSize(.small)
                                }
                                Text(viewModel.isSavingWGClient ? L10n.Common.syncing : L10n.VPN.Client.syncNodeSettings)
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(viewModel.isSavingWGClient)

                        Button(L10n.VPN.Client.signOut, role: .destructive) {
                            confirmLogoutWGGroup = group
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.isSavingWGClient)
                    }
                } else {
                    FlowLayout(spacing: 10, lineSpacing: 8) {
                        RevealableSecureField(L10n.VPN.Client.accountToken, text: $providerUsername, prompt: L10n.VPN.Client.accountToken)
                            .frame(minWidth: 160, maxWidth: 260)
                        RevealableSecureField(L10n.VPN.Client.passwordIfRequired, text: $providerPassword, prompt: L10n.VPN.Client.passwordIfRequired)
                            .frame(minWidth: 160, maxWidth: 260)
                        SaveActionButton(
                            title: L10n.Common.bind,
                            savingTitle: L10n.VPN.Client.binding,
                            isSaving: viewModel.isSavingWGClient,
                            isDisabled: providerUsername.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        ) {
                            let ok = await viewModel.createWGProviderAccount(
                                groupID: group.groupID,
                                username: providerUsername,
                                password: providerPassword
                            )
                            if ok {
                                providerUsername = ""
                                providerPassword = ""
                            }
                        }
                    }
                }
            }
        }
    }

    private func wgPeersCard(_ group: WGClientGroupItem) -> some View {
        SectionCardView(
            title: L10n.VPN.Client.nodeList(group.groupName),
            systemImage: "network.badge.shield.half.filled",
            subtitle: L10n.VPN.Client.supportsImportingConfZipTar
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    if group.isCustom {
                        Button {
                            activeFileImportTarget = .wireguard
                        } label: {
                            Label(viewModel.isUploadingWGConfig ? L10n.VPN.Client.uploadingAndVerifying : L10n.VPN.Client.uploadConfigFile, systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(viewModel.isUploadingWGConfig)

                        Button {
                            wgPeerEditorRoute = WGPeerEditorRoute(groupID: group.groupID, peer: nil)
                        } label: {
                            Label(L10n.VPN.Client.addNodeManually, systemImage: "plus")
                        }
                        .buttonStyle(.bordered)
                    }

                    Spacer()

                    if !viewModel.wgConfigList.peers.isEmpty && group.isCustom {
                        Button(L10n.Common.clearAll, role: .destructive) {
                            confirmClearAllWGGroup = group
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.isSavingWGClient)
                    }
                }

                if let check = viewModel.wgPendingUploadCheck, viewModel.wgPendingUploadGroupID == group.groupID {
                    uploadCheckBanner(
                        passed: check.passed,
                        unpassed: check.unpassed,
                        conflict: check.conflict,
                        isSubmitting: viewModel.isUploadingWGConfig
                    ) {
                        Task { await viewModel.confirmWGUpload(groupID: group.groupID) }
                    }
                }

                if !viewModel.wgConfigList.peers.isEmpty {
                    TextField(L10n.VPN.Client.searchNodeNameEndpointAddress, text: $wgPeerSearch)
                        .textFieldStyle(.roundedBorder)
                }

                let pq = wgPeerSearch.trimmingCharacters(in: .whitespacesAndNewlines)
                let filteredPeers = pq.isEmpty
                    ? viewModel.wgConfigList.peers
                    : viewModel.wgConfigList.peers.filter {
                        $0.name.localizedCaseInsensitiveContains(pq)
                            || $0.endPoint.localizedCaseInsensitiveContains(pq)
                            || $0.addressV4.localizedCaseInsensitiveContains(pq)
                    }

                if viewModel.wgConfigList.peers.isEmpty {
                    EmptyInlineStateView(title: L10n.VPN.Client.noNodeConfigsGroup, systemImage: "network.slash")
                } else if filteredPeers.isEmpty {
                    EmptyInlineStateView(title: L10n.VPN.Client.noMatchingNodesFound, systemImage: "magnifyingglass")
                } else {
                    let lastPeerID = filteredPeers.last?.id
                    LazyVStack(alignment: .leading, spacing: 6) {
                        ForEach(filteredPeers) { peer in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack(spacing: 8) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(peer.name)
                                            .font(.headline)
                                            .lineLimit(1)
                                        HStack(spacing: 6) {
                                            Text(L10n.verbatim("Endpoint: \(peer.endPoint.isEmpty ? "—" : peer.endPoint) · Address: \(peer.addressV4)"))
                                                .font(.caption.monospaced())
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                                .truncationMode(.middle)
                                            if !peer.endPoint.isEmpty {
                                                CopyIconButton(text: peer.endPoint, help: L10n.VPN.Client.copyEndpoint, toastManager: viewModel.toastManager)
                                            }
                                        }
                                    }
                                    Spacer()
                                    Button(L10n.Common.connect) {
                                        Task {
                                            await viewModel.quickConnectProfile(
                                                viaType: .wireguard,
                                                groupID: group.groupID,
                                                configID: peer.peerID
                                            )
                                        }
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .controlSize(.small)
                                    .disabled(viewModel.isSavingWGClient)

                                    if group.isCustom {
                                        Button(L10n.Common.edit) {
                                            wgPeerEditorRoute = WGPeerEditorRoute(groupID: group.groupID, peer: peer)
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.small)
                                        .disabled(viewModel.isSavingWGClient)

                                        Button(L10n.Common.delete, role: .destructive) {
                                            confirmDeleteWGPeer = (group.groupID, peer)
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.small)
                                        .disabled(viewModel.isSavingWGClient)
                                    }
                                }
                            }
                            .padding(.vertical, 4)
                            if peer.id != lastPeerID {
                                Divider()
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - OpenVPN Client View

    private var openVPNBody: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingOVPNClient && !viewModel.hasLoadedOVPNClient,
            errorMessage: viewModel.hasLoadedOVPNClient ? nil : viewModel.ovpnClientErrorMessage,
            loadingMessage: L10n.VPN.Client.loadingOpenvpnClientSettings,
            retryAction: { await viewModel.loadOVPNClientData() }
        ) {
            PageScrollContainer(maxWidth: .standard, spacing: 18) {
                ovpnGroupsCard
                if let group = viewModel.selectedOVPNGroup {
                    ovpnConfigsCard(group)
                }
            }
        }
    }

    private var ovpnGroupsCard: some View {
        SectionCardView(
            title: L10n.VPN.Client.openvpnProfileGroups,
            systemImage: "folder",
            subtitle: L10n.VPN.Client.supportsImportingOvpnConfArchives
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Button {
                        newGroupName = ""
                        showAddGroupSheet = true
                    } label: {
                        Label(L10n.Common.newGroup, systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)

                    Spacer()

                    if let group = viewModel.selectedOVPNGroup {
                        if !group.isProvider {
                            Button(L10n.Common.rename) {
                                renameGroupText = group.groupName
                                renameGroupTarget = (group.groupID, group.groupName, false)
                            }
                            .buttonStyle(.bordered)

                            Button(L10n.Common.deleteGroup, role: .destructive) {
                                confirmDeleteOVPNGroup = group
                            }
                            .buttonStyle(.bordered)
                            .disabled(viewModel.isSavingOVPNClient)
                        }
                    }
                }

                if viewModel.ovpnGroups.isEmpty {
                    Text(L10n.VPN.Client.noOpenvpnGroups)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(viewModel.ovpnGroups) { group in
                                let isSelected = viewModel.selectedOVPNGroup?.groupID == group.groupID
                                Button {
                                    Task { await viewModel.loadOVPNConfigs(forGroupID: group.groupID) }
                                } label: {
                                    HStack(spacing: 6) {
                                        Text(group.groupName)
                                        Text(L10n.verbatim("(\(group.clientCount))"))
                                            .foregroundStyle(.secondary)
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(
                                        isSelected ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.10),
                                        in: Capsule()
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
        }
    }

    private func ovpnConfigsCard(_ group: OVPNClientGroupItem) -> some View {
        SectionCardView(
            title: L10n.VPN.Client.configFiles(group.groupName),
            systemImage: "doc.badge.gearshape",
            subtitle: group.workMode.isEmpty ? nil : L10n.VPN.Client.operatingMode(group.workMode)
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    if !group.isProvider {
                        Button {
                            activeFileImportTarget = .openvpn
                        } label: {
                            Label(viewModel.isUploadingOVPNConfig ? L10n.VPN.Client.uploadingAndVerifying : L10n.VPN.Client.uploadOvpnArchive, systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(viewModel.isUploadingOVPNConfig)
                    }

                    if group.hasAuthPrompt {
                        Button(L10n.VPN.Client.editCredentials) {
                            ovpnAskpassInput = group.askpass
                            ovpnUsernameInput = group.username
                            ovpnPasswordInput = group.password
                            ovpnAuthPromptMode = .editGroup(group)
                        }
                        .buttonStyle(.bordered)

                        Button(L10n.Common.clearCredentials, role: .destructive) {
                            confirmClearOVPNCredsGroup = group
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.isSavingOVPNClient)
                    }

                    Spacer()

                    if !viewModel.ovpnConfigList.clients.isEmpty && !group.isProvider {
                        Button(L10n.Common.clearAll, role: .destructive) {
                            confirmClearAllOVPNGroup = group
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.isSavingOVPNClient)
                    }
                }

                if let check = viewModel.ovpnPendingUploadCheck, viewModel.ovpnPendingUploadGroupID == group.groupID {
                    uploadCheckBanner(
                        passed: check.passed,
                        unpassed: check.unpassed,
                        conflict: check.conflict,
                        extraNote: (check.requiresAskpass || check.requiresAuth) ? L10n.VPN.Client.authenticationCredentialsRequiredEnterThem : nil,
                        isSubmitting: viewModel.isUploadingOVPNConfig
                    ) {
                        if check.requiresAskpass || check.requiresAuth {
                            ovpnAskpassInput = ""
                            ovpnUsernameInput = ""
                            ovpnPasswordInput = ""
                            ovpnAuthPromptMode = .pendingUpload(groupID: group.groupID, groupName: group.groupName, check: check)
                        } else {
                            Task { await viewModel.confirmOVPNUpload(groupID: group.groupID) }
                        }
                    }
                }

                if !viewModel.ovpnConfigList.clients.isEmpty {
                    TextField(L10n.VPN.Client.searchProfileNameServerAddress, text: $ovpnConfigSearch)
                        .textFieldStyle(.roundedBorder)
                }

                let cq = ovpnConfigSearch.trimmingCharacters(in: .whitespacesAndNewlines)
                let filteredClients = cq.isEmpty
                    ? viewModel.ovpnConfigList.clients
                    : viewModel.ovpnConfigList.clients.filter {
                        $0.name.localizedCaseInsensitiveContains(cq)
                            || ($0.host?.localizedCaseInsensitiveContains(cq) ?? false)
                    }

                if viewModel.ovpnConfigList.clients.isEmpty {
                    EmptyInlineStateView(title: L10n.VPN.Client.noOpenvpnConfigFilesGroup, systemImage: "doc")
                } else if filteredClients.isEmpty {
                    EmptyInlineStateView(title: L10n.VPN.Client.noMatchingConfigFilesFound, systemImage: "magnifyingglass")
                } else {
                    let lastClientID = filteredClients.last?.id
                    LazyVStack(alignment: .leading, spacing: 6) {
                        ForEach(filteredClients) { client in
                            HStack(spacing: 8) {
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text(client.name)
                                            .font(.headline)
                                            .lineLimit(1)
                                        if client.tap {
                                            StatusBadgeView(text: "TAP", tone: .accent)
                                        }
                                    }
                                    if let host = client.host, !host.isEmpty {
                                        HStack(spacing: 6) {
                                            Text(L10n.verbatim("\(client.proto?.uppercased() ?? "OVPN") · \(host)\(client.port.map { ":\($0)" } ?? "")"))
                                                .font(.caption.monospaced())
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                                .truncationMode(.middle)
                                            CopyIconButton(text: host, help: L10n.VPN.Client.copyServerAddress, toastManager: viewModel.toastManager)
                                        }
                                    }
                                }
                                Spacer()

                                Button(L10n.Common.connect) {
                                    Task {
                                        await viewModel.quickConnectProfile(
                                            viaType: .openvpn,
                                            groupID: group.groupID,
                                            configID: client.clientID
                                        )
                                    }
                                }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.small)
                                .disabled(viewModel.isSavingOVPNClient)

                                Button(L10n.Common.rename) {
                                    renameOVPNText = client.name
                                    renameOVPNTarget = client
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .disabled(viewModel.isSavingOVPNClient)

                                if !group.isProvider {
                                    Button(L10n.Common.delete, role: .destructive) {
                                        confirmDeleteOVPNConfig = (group.groupID, client)
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                    .disabled(viewModel.isSavingOVPNClient)
                                }
                            }
                            .padding(.vertical, 4)
                            if client.id != lastClientID {
                                Divider()
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Helpers & Sheets

    private func uploadCheckBanner(
        passed: [String],
        unpassed: [String],
        conflict: Bool,
        extraNote: String? = nil,
        isSubmitting: Bool = false,
        onConfirm: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L10n.VPN.Client.fileVerificationPassedFailed(passed.count, unpassed.count))
                .font(.subheadline.weight(.medium))
            if conflict {
                Text(L10n.VPN.Client.conflictingProfileNamesDetectedImporting)
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
            if let extraNote {
                Text(extraNote)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if !unpassed.isEmpty {
                Text(L10n.VPN.Client.failed(unpassed.joined(separator: ", ")))
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            Button {
                onConfirm()
            } label: {
                HStack(spacing: 6) {
                    if isSubmitting { ProgressView().controlSize(.small) }
                    Text(isSubmitting ? L10n.VPN.Client.importing : L10n.VPN.Client.importLabel)
                }
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .disabled(isSubmitting)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
    }

    private func ovpnAuthPromptSheet(mode: OVPNAuthPromptMode) -> some View {
        let showAskpass: Bool
        let showAuth: Bool
        let actionTitle: String
        let isSaving: Bool

        switch mode {
        case .pendingUpload(_, _, let check):
            showAskpass = check.requiresAskpass
            showAuth = check.requiresAuth
            actionTitle = L10n.VPN.Client.importLabel
            isSaving = viewModel.isUploadingOVPNConfig
        case .editGroup(let group):
            showAskpass = group.askpassExist
            showAuth = group.authType != 0
            actionTitle = L10n.Common.save
            isSaving = viewModel.isSavingOVPNClient
        }

        return NavigationStack {
            Form {
                if showAskpass {
                    Section(L10n.VPN.Client.privateKeyPassphraseAskpass) {
                        SecureField(L10n.verbatim("Private Key Passphrase"), text: $ovpnAskpassInput)
                    }
                }
                if showAuth {
                    Section(L10n.VPN.Client.accountAuthUsernamePassword) {
                        TextField(L10n.Common.username, text: $ovpnUsernameInput)
                        SecureField(L10n.Common.password, text: $ovpnPasswordInput)
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(L10n.VPN.Client.openvpnCredentials)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.Common.cancel) {
                        if case .pendingUpload = mode {
                            viewModel.clearPendingOVPNUpload()
                        }
                        ovpnAuthPromptMode = nil
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    SaveActionButton(title: actionTitle, isSaving: isSaving) {
                        let ok: Bool
                        switch mode {
                        case .pendingUpload(let groupID, let groupName, _):
                            ok = await viewModel.confirmOVPNUpload(
                                groupID: groupID,
                                groupName: groupName,
                                askpass: ovpnAskpassInput.isEmpty ? nil : ovpnAskpassInput,
                                username: ovpnUsernameInput.isEmpty ? nil : ovpnUsernameInput,
                                password: ovpnPasswordInput.isEmpty ? nil : ovpnPasswordInput
                            )
                        case .editGroup(let group):
                            ok = await viewModel.updateOVPNGroup(
                                groupID: group.groupID,
                                groupName: group.groupName,
                                currentName: group.groupName,
                                username: ovpnUsernameInput.isEmpty ? nil : ovpnUsernameInput,
                                password: ovpnPasswordInput.isEmpty ? nil : ovpnPasswordInput,
                                askpass: ovpnAskpassInput.isEmpty ? nil : ovpnAskpassInput
                            )
                        }
                        if ok {
                            ovpnAuthPromptMode = nil
                        }
                    }
                }
            }
        }
        .frame(minWidth: 400, minHeight: 280)
    }

    private func groupNameSheet(
        title: String,
        name: Binding<String>,
        isSaving: Bool,
        onSave: @escaping @MainActor () async -> Void
    ) -> some View {
        VPNGroupNameSheet(title: title, name: name, isSaving: isSaving, onSave: onSave)
    }

    private static let cachedWGConfigTypes: [UTType] = {
        var types: [UTType] = [.plainText, .zip, .gzip]
        if let conf = UTType(filenameExtension: "conf") { types.append(conf) }
        if let tar = UTType(filenameExtension: "tar") { types.append(tar) }
        return types
    }()

    private static let cachedOVPNConfigTypes: [UTType] = {
        var types = cachedWGConfigTypes
        if let ovpn = UTType(filenameExtension: "ovpn") { types.append(ovpn) }
        return types
    }()

    private func allowedConfigTypes(includeOVPN: Bool) -> [UTType] {
        includeOVPN ? Self.cachedOVPNConfigTypes : Self.cachedWGConfigTypes
    }

    private func handleFileImport(result: Result<[URL], Error>, isWireGuard: Bool) {
        switch result {
        case .failure(let error):
            viewModel.toastManager.showError(L10n.VPN.Client.failedToSelectFile(error.localizedDescription))
        case .success(let urls):
            guard let url = urls.first else { return }
            let accessing = url.startAccessingSecurityScopedResource()
            defer {
                if accessing { url.stopAccessingSecurityScopedResource() }
            }
            do {
                let data = try Data(contentsOf: url)
                let filename = url.lastPathComponent
                Task {
                    if isWireGuard {
                        guard let groupID = viewModel.selectedWGGroup?.groupID else { return }
                        _ = await viewModel.uploadWGConfigFile(filename: filename, data: data, groupID: groupID)
                    } else {
                        guard let groupID = viewModel.selectedOVPNGroup?.groupID else { return }
                        if let check = await viewModel.uploadOVPNConfigFile(filename: filename, data: data, groupID: groupID),
                           check.requiresAskpass || check.requiresAuth {
                            ovpnAskpassInput = ""
                            ovpnUsernameInput = ""
                            ovpnPasswordInput = ""
                            let groupName = viewModel.ovpnGroups.first(where: { $0.groupID == groupID })?.groupName ?? ""
                            ovpnAuthPromptMode = .pendingUpload(groupID: groupID, groupName: groupName, check: check)
                        }
                    }
                }
            } catch {
                viewModel.toastManager.showError(L10n.Common.failedToReadLocalFile(error.localizedDescription))
            }
        }
    }
}

// MARK: - Manual WireGuard Peer Editor Sheet

private struct WGClientPeerEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var viewModel: VPNViewModel
    let groupID: Int
    let peer: WGClientPeerItem?
    let supportsObfuscation: Bool

    @State private var name = ""
    @State private var rawINIText = ""
    @State private var addressV4 = ""
    @State private var addressV6 = ""
    @State private var listenPortText = ""
    @State private var privateKey = ""
    @State private var derivedPublicKey = ""
    @State private var dns = ""
    @State private var mtuText = ""
    @State private var allowedIPs = "0.0.0.0/0, ::/0"
    @State private var endPoint = ""
    @State private var keepaliveText = "25"
    @State private var peerPublicKey = ""
    @State private var presharedKeyEnable = false
    @State private var presharedKey = ""
    @State private var amnezia = ""
    @State private var isGeneratingKeypair = false

    var body: some View {
        NavigationStack {
            Form {
                Section(L10n.VPN.Client.peerNameQuickIniParser) {
                    TextField(L10n.VPN.Client.peerName, text: $name)
                    TextEditor(text: $rawINIText)
                        .font(.system(.caption, design: .monospaced))
                        .frame(minHeight: 80)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(Color.primary.opacity(0.14), lineWidth: 1)
                        )
                    HStack {
                        Button(L10n.VPN.Client.parseFillFromIniAbove) {
                            applyParsedINI()
                        }
                        .buttonStyle(.bordered)

                        Spacer()

                        Button {
                            Task {
                                isGeneratingKeypair = true
                                defer { isGeneratingKeypair = false }
                                if let pair = await viewModel.generateWGKeypair() {
                                    privateKey = pair.privateKey
                                    derivedPublicKey = pair.publicKey
                                }
                            }
                        } label: {
                            HStack(spacing: 6) {
                                if isGeneratingKeypair { ProgressView().controlSize(.small) }
                                Text(isGeneratingKeypair ? L10n.VPN.Client.generating : L10n.VPN.Client.generateKeyPair)
                            }
                        }
                        .buttonStyle(.bordered)
                        .disabled(isGeneratingKeypair || viewModel.isSavingWGClient)
                    }
                }

                Section(L10n.VPN.Client.interfaceConfiguration) {
                    TextField(L10n.verbatim("Address (IPv4 CIDR)"), text: $addressV4)
                        .font(.system(.body, design: .monospaced))
                    TextField(L10n.VPN.Client.addressIpv6CidrOptional, text: $addressV6)
                        .font(.system(.body, design: .monospaced))
                    RevealableSecureField(L10n.VPN.Client.privatekey44CharBase64, text: $privateKey, prompt: L10n.VPN.n44CharacterBase64PrivateKey)
                        .font(.system(.body, design: .monospaced))
                    if !derivedPublicKey.isEmpty {
                        KeyValueRow(label: L10n.VPN.Client.localPublicKey, value: derivedPublicKey, monospaced: true)
                    }
                    TextField(L10n.VPN.Client.dnsOptionalCommaSeparated, text: $dns)
                        .font(.system(.body, design: .monospaced))
                    TextField(L10n.VPN.Client.listenportOptional165535, text: $listenPortText)
                        .monospacedDigit()
                    TextField(L10n.VPN.mtuOptional6865535, text: $mtuText)
                        .monospacedDigit()
                }

                Section(L10n.VPN.Client.peerConfiguration) {
                    TextField(L10n.VPN.Client.publickeyPeerPublicKey44, text: $peerPublicKey)
                        .font(.system(.body, design: .monospaced))
                    TextField(L10n.verbatim("Endpoint (host:port)"), text: $endPoint)
                        .font(.system(.body, design: .monospaced))
                    TextField(L10n.verbatim("AllowedIPs"), text: $allowedIPs)
                        .font(.system(.body, design: .monospaced))
                    TextField(L10n.VPN.persistentkeepaliveSecOptional, text: $keepaliveText)
                        .monospacedDigit()
                    Toggle(L10n.VPN.enablePresharedkey, isOn: $presharedKeyEnable)
                    if presharedKeyEnable {
                        RevealableSecureField("PresharedKey", text: $presharedKey, prompt: L10n.VPN.Client.n44CharacterBase64PresharedKey)
                            .font(.system(.body, design: .monospaced))
                    }
                }

                if supportsObfuscation {
                    Section(L10n.VPN.Client.amneziawgObfuscationParametersOptional) {
                        TextEditor(text: $amnezia)
                            .font(.system(.caption, design: .monospaced))
                            .frame(minHeight: 70)
                            .overlay(
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(Color.primary.opacity(0.14), lineWidth: 1)
                            )
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(peer == nil ? L10n.VPN.Client.addWireguardPeer : L10n.VPN.Client.editWireguardPeer)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.Common.cancel) { dismiss() }
                        .keyboardShortcut(.cancelAction)
                }
                ToolbarItem(placement: .confirmationAction) {
                    SaveActionButton(
                        isSaving: viewModel.isSavingWGClient,
                        isDisabled: name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    ) {
                        let listenPortResult = VPNValidation.parseOptionalIntField(listenPortText, fieldName: "ListenPort")
                        if let err = listenPortResult.error {
                            viewModel.toastManager.showError(err)
                            return
                        }
                        let mtuResult = VPNValidation.parseOptionalIntField(mtuText, fieldName: "MTU")
                        if let err = mtuResult.error {
                            viewModel.toastManager.showError(err)
                            return
                        }
                        let keepaliveResult = VPNValidation.parseOptionalIntField(keepaliveText, fieldName: "PersistentKeepalive")
                        if let err = keepaliveResult.error {
                            viewModel.toastManager.showError(err)
                            return
                        }
                        let ok = await viewModel.saveWGPeer(
                            groupID: groupID,
                            peerID: peer?.peerID,
                            name: name,
                            currentName: peer?.name,
                            addressV4: addressV4,
                            addressV6: addressV6,
                            privateKey: privateKey,
                            listenPort: listenPortResult.value,
                            dns: dns,
                            mtu: mtuResult.value,
                            allowedIPs: allowedIPs,
                            endPoint: endPoint,
                            persistentKeepalive: keepaliveResult.value,
                            publicKey: peerPublicKey,
                            presharedKeyEnable: presharedKeyEnable,
                            presharedKey: presharedKey,
                            amnezia: amnezia,
                            includeAmnezia: supportsObfuscation
                        )
                        if ok { dismiss() }
                    }
                }
            }
        }
        .frame(minWidth: 560, minHeight: 580)
        .onAppear {
            if let peer {
                name = peer.name
                addressV4 = peer.addressV4
                addressV6 = peer.addressV6
                privateKey = peer.privateKey
                dns = peer.dns
                listenPortText = peer.listenPort.map(String.init) ?? ""
                mtuText = peer.mtu.map(String.init) ?? ""
                allowedIPs = peer.allowedIPs
                endPoint = peer.endPoint
                keepaliveText = peer.persistentKeepalive.map(String.init) ?? ""
                peerPublicKey = peer.publicKey
                presharedKeyEnable = peer.presharedKeyEnable
                presharedKey = peer.presharedKey
                amnezia = peer.amnezia
                // Keep rawINIText empty on edit so plaintext private/preshared keys are never dumped into a visible TextEditor.
                rawINIText = ""
            }
        }
    }

    private func applyParsedINI() {
        let parsed = WireGuardConfigParser.parse(rawINIText)
        addressV4 = parsed.addressV4
        addressV6 = parsed.addressV6
        listenPortText = parsed.listenPort.map(String.init) ?? ""
        privateKey = parsed.privateKey
        dns = parsed.dns
        mtuText = parsed.mtu.map(String.init) ?? ""
        allowedIPs = parsed.allowedIPs.isEmpty ? "0.0.0.0/0, ::/0" : parsed.allowedIPs
        endPoint = parsed.endPoint
        keepaliveText = parsed.persistentKeepalive.map(String.init) ?? ""
        peerPublicKey = parsed.publicKey
        presharedKey = parsed.presharedKey
        presharedKeyEnable = !parsed.presharedKey.isEmpty
        if supportsObfuscation {
            amnezia = parsed.amnezia
        }
    }
}

private struct VPNGroupNameSheet: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    @Binding var name: String
    let isSaving: Bool
    let onSave: @MainActor () async -> Void

    var body: some View {
        NavigationStack {
            Form {
                TextField(L10n.Common.name, text: $name)
            }
            .formStyle(.grouped)
            .navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.Common.cancel) { dismiss() }
                        .keyboardShortcut(.cancelAction)
                }
                ToolbarItem(placement: .confirmationAction) {
                    SaveActionButton(
                        title: L10n.Common.ok,
                        isSaving: isSaving,
                        isDisabled: name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    ) {
                        await onSave()
                    }
                    .keyboardShortcut(.defaultAction)
                }
            }
        }
        .frame(minWidth: 360, minHeight: 180)
    }
}
