import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct VPNTextDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.plainText] }
    var text: String

    init(text: String = "") {
        self.text = text
    }

    init(configuration: ReadConfiguration) throws {
        if let data = configuration.file.regularFileContents,
           let str = String(data: data, encoding: .utf8) {
            text = str
        } else {
            text = ""
        }
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}

struct WireGuardServerView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: VPNServerViewModel

    // Server Config form state
    @State private var addressV4 = "10.0.0.1/24"
    @State private var addressV6 = ""
    @State private var portText = "51820"
    @State private var privateKey = ""
    @State private var publicKey = ""
    @State private var obfuscationEnabled = false
    @State private var amnezia = ""

    // Sheets
    @State private var showPeerEditor = false
    @State private var editingPeer: WGServerPeerItem?
    @State private var showGeneratedPeerSheet = false
    @State private var showOptionsSheet = false
    @State private var showRoutesSheet = false
    @State private var showLogSheet = false
    @State private var logModule = "wgserver"
    @State private var showFileExporter = false
    @State private var exportDoc = VPNTextDocument()
    @State private var peerSearch = ""
    @State private var showConfirmStopServer = false
    @State private var showConfirmRemoveAllPeers = false
    @State private var confirmDeletePeer: WGServerPeerItem?
    @State private var isDerivingPublicKey = false
    @State private var exportingPeerID: Int?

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
        LoadingStateView(
            isLoading: viewModel.isLoadingWGServer && !viewModel.hasLoadedWGServer,
            errorMessage: viewModel.hasLoadedWGServer ? nil : viewModel.wgServerErrorMessage,
            loadingMessage: L10n.VPN.WGServer.loadingWireguardServer,
            retryAction: { await viewModel.loadWGServerData() }
        ) {
            PageScrollContainer(maxWidth: .standard, spacing: 18) {
                if !viewModel.wgConfig.initialization {
                    initCard
                } else {
                    statusCard
                    configCard
                    peersCard
                }
            }
        }
        .navigationTitle(L10n.Common.wireguardServer)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                ToolbarRefreshControls(isRefreshing: viewModel.isRefreshingWGServer) {
                    await viewModel.loadWGServerData(isBackgroundRefresh: true)
                }

                if viewModel.wgConfig.initialization {
                    Button {
                        showOptionsSheet = true
                    } label: {
                        Label(L10n.VPN.serverOptions, systemImage: "slider.horizontal.3")
                    }

                    Button {
                        showRoutesSheet = true
                    } label: {
                        Label(L10n.VPN.staticRoutes, systemImage: "point.topleft.down.curvedto.point.bottomright.up")
                    }
                }
            }
        }
        .task(id: reloadTrigger) {
            guard appViewModel.connectionState.isConnected else {
                viewModel.stopWGServerPolling()
                return
            }
            await viewModel.loadWGServerData(isBackgroundRefresh: viewModel.hasLoadedWGServer)
            syncFormFromConfig()
            guard !Task.isCancelled else { return }
            viewModel.startWGServerPolling()
        }
        .onChange(of: viewModel.wgConfig) { _, _ in
            syncFormFromConfig()
        }
        .onDisappear {
            viewModel.stopWGServerPolling()
        }
        .sheet(isPresented: $showPeerEditor) {
            WGServerPeerEditorSheet(viewModel: viewModel, peer: editingPeer)
        }
        .sheet(isPresented: $showGeneratedPeerSheet) {
            if let generated = viewModel.wgGeneratedPeerConfig {
                WGServerGeneratedConfigSheet(
                    peerName: viewModel.wgGeneratedPeerName,
                    generated: generated,
                    addressOptions: viewModel.availableAddresses.allUniqueAddresses,
                    onSaveFile: { text in
                        exportDoc = VPNTextDocument(text: text)
                        showFileExporter = true
                    },
                    toastManager: viewModel.toastManager
                )
            }
        }
        .sheet(isPresented: $showOptionsSheet) {
            WGServerOptionsSheet(viewModel: viewModel)
        }
        .sheet(isPresented: $showRoutesSheet) {
            VPNServerRoutesSheet(
                title: L10n.VPN.WGServer.wireguardServerStaticRoutes,
                routes: viewModel.wgRoutes,
                isSaving: viewModel.isSavingWGServer,
                onSave: { params in await viewModel.saveWGServerRoute(params) },
                onRemove: { id, flag in await viewModel.removeWGServerRoute(ruleID: id, routeFlag: flag) },
                toastManager: viewModel.toastManager
            )
        }
        .sheet(isPresented: $showLogSheet) {
            VPNLogViewerSheet(
                title: L10n.VPN.WGServer.wireguardServerLogs,
                logModule: $logModule,
                availableModules: [("wgserver", L10n.Common.wireguardServer)],
                logText: viewModel.serverLogText,
                isLoading: viewModel.isLoadingServerLog,
                toastManager: viewModel.toastManager,
                onRefresh: { module in await viewModel.fetchServerLog(module: module, lines: 20) }
            )
        }
        .fileExporter(
            isPresented: $showFileExporter,
            document: exportDoc,
            contentType: .plainText,
            defaultFilename: "\(viewModel.wgGeneratedPeerName.isEmpty ? "wg_client" : viewModel.wgGeneratedPeerName).conf"
        ) { result in
            if case .failure(let error) = result {
                viewModel.toastManager.showError(L10n.VPN.WGServer.failedToExportConf(error.localizedDescription))
            } else {
                viewModel.toastManager.showSuccess(L10n.VPN.WGServer.clientProfileSaved)
            }
        }
        .confirmationDialog(L10n.VPN.WGServer.stopWireguardServer, isPresented: $showConfirmStopServer, titleVisibility: .visible) {
            Button(L10n.VPN.stopServer, role: .destructive) {
                Task { await viewModel.stopWGServer() }
            }
            Button(L10n.Common.cancel, role: .cancel) {}
        } message: {
            Text(L10n.VPN.WGServer.stoppingWillDisconnectAllConnected)
        }
        .confirmationDialog(L10n.VPN.WGServer.deleteAllClientPeers, isPresented: $showConfirmRemoveAllPeers, titleVisibility: .visible) {
            Button(L10n.Common.deleteAll, role: .destructive) {
                Task { await viewModel.removeWGServerPeer(peerID: nil, removeAll: true) }
            }
            Button(L10n.Common.cancel, role: .cancel) {}
        } message: {
            Text(L10n.VPN.WGServer.clearsAllClientPeersUnder)
        }
        .confirmationDialog(
            L10n.VPN.WGServer.deleteClientPeer,
            isPresented: Binding(get: { confirmDeletePeer != nil }, set: { if !$0 { confirmDeletePeer = nil } }),
            titleVisibility: .visible,
            presenting: confirmDeletePeer
        ) { peer in
            Button(L10n.Common.deleteFormatted(peer.name), role: .destructive) {
                confirmDeletePeer = nil
                Task { await viewModel.removeWGServerPeer(peerID: peer.peerID, removeAll: false) }
            }
            Button(L10n.Common.cancel, role: .cancel) { confirmDeletePeer = nil }
        }
    }

    private var initCard: some View {
        SectionCardView(
            title: L10n.VPN.WGServer.initializeWireguardServer,
            systemImage: "key.fill",
            subtitle: L10n.VPN.WGServer.firstTimeUseRequiresGenerating
        ) {
            VStack(alignment: .leading, spacing: 12) {
                Text(L10n.VPN.WGServer.serverKeysHaveNotBeen)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                SaveActionButton(
                    title: L10n.VPN.WGServer.initializeServer,
                    savingTitle: L10n.VPN.WGServer.generatingKeys,
                    isSaving: viewModel.isSavingWGServer
                ) {
                    _ = await viewModel.generateWGServerKey()
                }
            }
        }
    }

    private var statusCard: some View {
        let st = viewModel.wgStatus.server
        let statusTone: StatusBadgeView.StatusTone = st.status == 1 ? .positive : (st.status == 2 ? .warning : .neutral)
        let statusText = st.status == 1 ? L10n.Common.running : (st.status == 2 ? L10n.Common.starting : L10n.Common.stoppedV2)

        return SectionCardView(
            title: L10n.VPN.statusTrafficStatistics,
            systemImage: "waveform.path.ecg",
            subtitle: st.tunnelIP.isEmpty ? L10n.VPN.WGServer.listeningPort(viewModel.wgConfig.port) : L10n.VPN.tunnelIp(st.tunnelIP)
        ) {
            VStack(alignment: .leading, spacing: 12) {
                FlowLayout(spacing: 10, lineSpacing: 8) {
                    StatusBadgeView(text: statusText, tone: statusTone)
                    if st.status == 0 {
                        Button {
                            Task { await viewModel.checkServerConnectivity(interfaceName: "wgserver") }
                        } label: {
                            HStack(spacing: 6) {
                                if viewModel.isCheckingConnectivity { ProgressView().controlSize(.small) }
                                Text(viewModel.isCheckingConnectivity ? L10n.Common.checkingMessage : L10n.VPN.portConnectivityCheck)
                            }
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.isCheckingConnectivity)

                        Button {
                            Task { await viewModel.startWGServer() }
                        } label: {
                            HStack(spacing: 6) {
                                if viewModel.isTogglingWGServer { ProgressView().controlSize(.small) }
                                Text(viewModel.isTogglingWGServer ? L10n.VPN.starting : L10n.VPN.startServer)
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(viewModel.isTogglingWGServer)
                    } else {
                        Button(L10n.VPN.stopServer, role: .destructive) {
                            showConfirmStopServer = true
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.isTogglingWGServer)
                    }

                    Button(L10n.VPN.viewLogs) {
                        showLogSheet = true
                        Task { await viewModel.fetchServerLog(module: "wgserver", lines: 20) }
                    }
                    .buttonStyle(.bordered)
                }

                if !viewModel.wgStatus.conflictList.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(viewModel.wgStatus.conflictList) { conflict in
                            Label(conflict.descriptionText, systemImage: "exclamationmark.triangle.fill")
                                .font(.caption)
                                .foregroundStyle(.orange)
                        }
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.orange.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                }

                if let check = viewModel.connectivityCheckResult {
                    KeyValueRow(label: L10n.VPN.connectivityCheck, value: check.summaryText)
                }

                if st.status == 1 {
                    Divider()
                    KeyValueRow(label: L10n.VPN.sentTx, value: VPNValidation.formatBytes(st.txBytes), monospaced: true)
                    KeyValueRow(label: L10n.VPN.receivedRx, value: VPNValidation.formatBytes(st.rxBytes), monospaced: true)
                    KeyValueRow(label: L10n.VPN.WGServer.onlineClientPeers, value: "\(viewModel.wgStatus.peers.count)", monospaced: true)
                }
            }
        }
    }

    private var configCard: some View {
        SectionCardView(
            title: L10n.VPN.WGServer.serverSettings,
            systemImage: "lock.laptopcomputer",
            subtitle: L10n.VPN.WGServer.clickApplySaveChangesPort
        ) {
            VStack(alignment: .leading, spacing: 12) {
                Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 10) {
                    GridRow {
                        Text(L10n.VPN.WGServer.ipv4Range)
                            .foregroundStyle(.secondary)
                            .frame(width: 130, alignment: .leading)
                        TextField(L10n.verbatim("10.0.0.1/24"), text: $addressV4)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(.body, design: .monospaced))
                    }
                    GridRow {
                        Text(L10n.VPN.WGServer.ipv6RangeOptional).foregroundStyle(.secondary)
                        TextField(L10n.verbatim("fd00:db8:0:abc::1/64"), text: $addressV6)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(.body, design: .monospaced))
                    }
                    GridRow {
                        Text(L10n.VPN.listenPort).foregroundStyle(.secondary)
                        TextField(L10n.verbatim("51820"), text: $portText)
                            .textFieldStyle(.roundedBorder)
                            .monospacedDigit()
                    }
                    GridRow {
                        Text(L10n.VPN.WGServer.serverPrivateKey).foregroundStyle(.secondary)
                        HStack(spacing: 8) {
                            RevealableSecureField(L10n.VPN.n44CharacterBase64PrivateKey, text: $privateKey, prompt: L10n.VPN.n44CharacterBase64PrivateKey)
                                .font(.system(.body, design: .monospaced))
                            CopyIconButton(text: privateKey, help: L10n.VPN.WGServer.copyServerPrivateKey, toastManager: viewModel.toastManager, isSensitive: true)
                            Button {
                                Task {
                                    isDerivingPublicKey = true
                                    defer { isDerivingPublicKey = false }
                                    if let pub = await viewModel.generateWGServerPublicKey(privateKey: privateKey) {
                                        publicKey = pub
                                    }
                                }
                            } label: {
                                HStack(spacing: 4) {
                                    if isDerivingPublicKey { ProgressView().controlSize(.small) }
                                    Text(L10n.VPN.WGServer.derivePublicKey)
                                }
                            }
                            .buttonStyle(.bordered)
                            .disabled(isDerivingPublicKey || privateKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                    }
                    GridRow {
                        Text(L10n.VPN.WGServer.serverPublicKey).foregroundStyle(.secondary)
                        HStack(spacing: 8) {
                            Text(publicKey.isEmpty ? "—" : publicKey)
                                .font(.system(.callout, design: .monospaced))
                                .textSelection(.enabled)
                            if !publicKey.isEmpty {
                                CopyIconButton(text: publicKey, help: L10n.VPN.WGServer.copyServerPublicKey, toastManager: viewModel.toastManager)
                            }
                        }
                    }
                }

                if supportsObfuscation {
                    Divider()
                    Toggle(L10n.VPN.WGServer.enableAmneziawgObfuscation, isOn: $obfuscationEnabled)
                    if obfuscationEnabled {
                        Text(L10n.VPN.WGServer.amneziawgParametersJcJminJmax)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        TextEditor(text: $amnezia)
                            .font(.system(.caption, design: .monospaced))
                            .frame(minHeight: 80)
                            .overlay(
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(Color.primary.opacity(0.14), lineWidth: 1)
                            )
                    }
                }

                HStack {
                    Spacer()
                    SaveActionButton(isSaving: viewModel.isSavingWGServer) {
                        let port = Int(portText.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
                        _ = await viewModel.saveWGServerConfig(
                            addressV4: addressV4,
                            addressV6: addressV6,
                            port: port,
                            privateKey: privateKey,
                            obfuscationEnabled: obfuscationEnabled,
                            amnezia: amnezia,
                            supportsObfuscation: supportsObfuscation
                        )
                    }
                }
            }
        }
    }

    private var peersCard: some View {
        SectionCardView(
            title: L10n.VPN.WGServer.clientManagementPeers,
            systemImage: "person.2",
            subtitle: L10n.VPN.WGServer.addClientPeerGenerateConf
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Button {
                        editingPeer = nil
                        showPeerEditor = true
                    } label: {
                        Label(L10n.VPN.WGServer.addClient, systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)

                    Spacer()

                    if !viewModel.wgPeers.isEmpty {
                        Button(L10n.Common.deleteAll, role: .destructive) {
                            showConfirmRemoveAllPeers = true
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.isSavingWGServer)
                    }
                }

                if !viewModel.wgPeers.isEmpty {
                    TextField(L10n.VPN.WGServer.searchClientNameOrIp, text: $peerSearch)
                        .textFieldStyle(.roundedBorder)
                }

                let pq = peerSearch.trimmingCharacters(in: .whitespacesAndNewlines)
                let filteredPeers = pq.isEmpty
                    ? viewModel.wgPeers
                    : viewModel.wgPeers.filter {
                        $0.name.localizedCaseInsensitiveContains(pq)
                            || $0.addressV4.localizedCaseInsensitiveContains(pq)
                            || $0.allowedIPs.localizedCaseInsensitiveContains(pq)
                    }

                if viewModel.wgPeers.isEmpty {
                    EmptyInlineStateView(title: L10n.VPN.WGServer.noClientNodesAddedYet, systemImage: "person.2")
                } else if filteredPeers.isEmpty {
                    EmptyInlineStateView(title: L10n.VPN.WGServer.noMatchingClientNodesFound, systemImage: "magnifyingglass")
                } else {
                    let lastPeerID = filteredPeers.last?.id
                    LazyVStack(alignment: .leading, spacing: 6) {
                        ForEach(filteredPeers) { peer in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 8) {
                                        Text(peer.name)
                                            .font(.headline)
                                        if peer.deprecated {
                                            StatusBadgeView(text: L10n.VPN.WGServer.deprecated, tone: .warning)
                                        }
                                    }
                                    let sub = [peer.addressV4, peer.allowedIPs].filter { !$0.isEmpty }.joined(separator: " · ")
                                    if !sub.isEmpty {
                                        Text(sub)
                                            .font(.caption.monospaced())
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                Spacer()

                                Button {
                                    Task {
                                        exportingPeerID = peer.peerID
                                        defer { exportingPeerID = nil }
                                        if await viewModel.generateWGServerPeerConfig(peerID: peer.peerID, peerName: peer.name) != nil {
                                            showGeneratedPeerSheet = true
                                        }
                                    }
                                } label: {
                                    HStack(spacing: 4) {
                                        if exportingPeerID == peer.peerID { ProgressView().controlSize(.small) }
                                        Text(L10n.VPN.WGServer.exportConfig)
                                    }
                                }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.small)
                                .disabled(viewModel.isSavingWGServer || exportingPeerID != nil)

                                Button(L10n.Common.edit) {
                                    editingPeer = peer
                                    showPeerEditor = true
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .disabled(viewModel.isSavingWGServer)

                                Button(L10n.Common.delete, role: .destructive) {
                                    confirmDeletePeer = peer
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .disabled(viewModel.isSavingWGServer)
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

    private func syncFormFromConfig() {
        addressV4 = viewModel.wgConfig.addressV4
        addressV6 = viewModel.wgConfig.addressV6
        portText = String(viewModel.wgConfig.port)
        privateKey = viewModel.wgConfig.privateKey
        publicKey = viewModel.wgConfig.publicKey
        obfuscationEnabled = viewModel.wgConfig.obfuscation != 0
        amnezia = viewModel.wgConfig.amnezia
    }
}

// MARK: - WireGuard Server Sheets

private struct WGServerPeerEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var viewModel: VPNServerViewModel
    let peer: WGServerPeerItem?

    @State private var name = ""
    @State private var allowedIPs = ""
    @State private var dns = ""
    @State private var presharedKeyEnable = false
    @State private var presharedKey = ""
    @State private var keepaliveText = ""
    @State private var mtuText = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField(L10n.VPN.WGServer.clientName, text: $name)
                TextField(L10n.VPN.WGServer.allowedipsOptionalAutoAssignedRouter, text: $allowedIPs)
                    .font(.system(.body, design: .monospaced))
                TextField(L10n.VPN.WGServer.dnsOptionalEG10, text: $dns)
                    .font(.system(.body, design: .monospaced))
                TextField(L10n.VPN.persistentkeepaliveSecOptional, text: $keepaliveText)
                    .monospacedDigit()
                TextField(L10n.VPN.mtuOptional6865535, text: $mtuText)
                    .monospacedDigit()
                Toggle(L10n.VPN.enablePresharedkey, isOn: $presharedKeyEnable)
                if presharedKeyEnable {
                    TextField(L10n.VPN.WGServer.presharedkeyAutoGeneratedIfBlank, text: $presharedKey)
                        .font(.system(.body, design: .monospaced))
                }
            }
            .formStyle(.grouped)
            .navigationTitle(peer == nil ? L10n.VPN.WGServer.addClientPeer : L10n.VPN.WGServer.editClientPeer)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.Common.cancel) { dismiss() }
                        .keyboardShortcut(.cancelAction)
                }
                ToolbarItem(placement: .confirmationAction) {
                    SaveActionButton(
                        isSaving: viewModel.isSavingWGServer,
                        isDisabled: name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    ) {
                        let keepaliveResult = VPNValidation.parseOptionalIntField(keepaliveText, fieldName: "PersistentKeepalive")
                        if let err = keepaliveResult.error {
                            viewModel.toastManager.showError(err)
                            return
                        }
                        let mtuResult = VPNValidation.parseOptionalIntField(mtuText, fieldName: "MTU")
                        if let err = mtuResult.error {
                            viewModel.toastManager.showError(err)
                            return
                        }
                        let ok = await viewModel.addOrUpdateWGServerPeer(
                            peerID: peer?.peerID,
                            name: name,
                            currentName: peer?.name,
                            allowedIPs: allowedIPs,
                            dns: dns,
                            presharedKeyEnable: presharedKeyEnable,
                            presharedKey: presharedKey,
                            persistentKeepalive: keepaliveResult.value,
                            mtu: mtuResult.value
                        )
                        if ok { dismiss() }
                    }
                }
            }
        }
        .frame(minWidth: 460, minHeight: 360)
        .onAppear {
            if let peer {
                name = peer.name
                allowedIPs = peer.allowedIPs
                dns = peer.dns
                presharedKeyEnable = peer.presharedKeyEnable
                presharedKey = peer.presharedKey
                keepaliveText = peer.persistentKeepalive.map(String.init) ?? ""
                mtuText = peer.mtu.map(String.init) ?? ""
            }
        }
    }
}

private struct WGServerGeneratedConfigSheet: View {
    @Environment(\.dismiss) private var dismiss
    let peerName: String
    let generated: WGServerGeneratedPeerConfig
    let addressOptions: [String]
    let onSaveFile: (String) -> Void
    let toastManager: ToastManager

    @State private var selectedEndpointHost: String = ""

    private var renderedText: String {
        generated.renderedConf(overrideEndpointHost: selectedEndpointHost.isEmpty ? nil : selectedEndpointHost)
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                if !addressOptions.isEmpty {
                    Picker(L10n.VPN.WGServer.serverExitAddress, selection: $selectedEndpointHost) {
                        Text(L10n.VPN.WGServer.defaultLabel(generated.endPoint)).tag("")
                        ForEach(addressOptions, id: \.self) { addr in
                            Text(addr).tag(addr)
                        }
                    }
                }

                ScrollView {
                    Text(renderedText)
                        .font(.system(.callout, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                }
                .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))

                HStack {
                    Button {
                        SensitivePasteboard.copy(renderedText)
                        toastManager.showSuccess(L10n.VPN.WGServer.configurationSecurelyCopiedClipboardClears)
                    } label: {
                        Label(L10n.VPN.WGServer.copyConfig, systemImage: "doc.on.doc")
                    }
                    .buttonStyle(.bordered)

                    Button {
                        onSaveFile(renderedText)
                    } label: {
                        Label(L10n.VPN.WGServer.saveAsConfFile, systemImage: "square.and.arrow.down")
                    }
                    .buttonStyle(.borderedProminent)

                    Spacer()
                }
            }
            .padding(16)
            .navigationTitle(L10n.VPN.WGServer.clientConfig(peerName))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.Common.close) { dismiss() }
                        .keyboardShortcut(.cancelAction)
                }
            }
        }
        .frame(minWidth: 520, minHeight: 420)
    }
}

private struct WGServerOptionsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var viewModel: VPNServerViewModel

    @State private var mtuText = ""
    @State private var localAccess = false
    @State private var masq = true
    @State private var clientToClient = false

    var body: some View {
        NavigationStack {
            Form {
                TextField(L10n.VPN.WGServer.mtu0BlankAutoRange, text: $mtuText)
                Toggle(L10n.VPN.allowLocalNetworkAccess, isOn: $localAccess)
                Toggle(L10n.VPN.ipMasquerading, isOn: $masq)
                Toggle(L10n.VPN.allowClientToClientAccess, isOn: $clientToClient)
            }
            .formStyle(.grouped)
            .navigationTitle(L10n.VPN.WGServer.advancedWireguardServerOptions)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.Common.cancel) { dismiss() }
                        .keyboardShortcut(.cancelAction)
                }
                ToolbarItem(placement: .confirmationAction) {
                    SaveActionButton(isSaving: viewModel.isSavingWGServer) {
                        let mtuResult = VPNValidation.parseIntField(mtuText, defaultValue: 0, fieldName: "MTU")
                        if let err = mtuResult.error {
                            viewModel.toastManager.showError(err)
                            return
                        }
                        let ok = await viewModel.saveWGServerSetting(
                            mtu: mtuResult.value,
                            localAccess: localAccess,
                            masq: masq,
                            clientToClient: clientToClient
                        )
                        if ok { dismiss() }
                    }
                }
            }
        }
        .frame(minWidth: 420, minHeight: 280)
        .onAppear {
            mtuText = viewModel.wgSetting.mtu > 0 ? String(viewModel.wgSetting.mtu) : ""
            localAccess = viewModel.wgSetting.localAccess
            masq = viewModel.wgSetting.masq
            clientToClient = viewModel.wgSetting.clientToClient
        }
    }
}

struct VPNServerRoutesSheet: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    let routes: VPNServerRouteListResponse
    let isSaving: Bool
    let onSave: @MainActor (VPNServerSaveRouteParams) async -> Bool
    let onRemove: @MainActor (Int, Int) async -> Bool
    var toastManager: ToastManager? = nil

    @State private var routeFlag = 4
    @State private var dest = ""
    @State private var gateway = ""
    @State private var metricText = "0"
    @State private var mtuText = "0"
    @State private var scope = "global"
    @State private var validationError: String?
    @State private var confirmDeleteRule: VPNServerRouteRule?

    private var currentRules: [VPNServerRouteRule] {
        routeFlag == 6 ? routes.ipv6RouteRules : routes.ipv4RouteRules
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                Picker(L10n.VPN.WGServer.protocolFamily, selection: $routeFlag) {
                    Text(L10n.verbatim("IPv4")).tag(4)
                    Text(L10n.verbatim("IPv6")).tag(6)
                }
                .pickerStyle(.segmented)

                GroupBox(L10n.VPN.WGServer.addRouteRule) {
                    VStack(spacing: 8) {
                        HStack(spacing: 8) {
                            TextField(routeFlag == 6 ? L10n.VPN.WGServer.destinationSubnetEGFd00 : L10n.VPN.WGServer.destinationSubnetEG192, text: $dest)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(.body, design: .monospaced))
                            TextField(L10n.VPN.WGServer.gatewayOptional, text: $gateway)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(.body, design: .monospaced))
                        }
                        HStack(spacing: 10) {
                            TextField(L10n.verbatim("Metric"), text: $metricText)
                                .textFieldStyle(.roundedBorder)
                                .monospacedDigit()
                            TextField(L10n.verbatim("MTU"), text: $mtuText)
                                .textFieldStyle(.roundedBorder)
                                .monospacedDigit()
                            Picker(L10n.verbatim("Scope"), selection: $scope) {
                                Text(L10n.verbatim("global")).tag("global")
                                Text(L10n.verbatim("link")).tag("link")
                                Text(L10n.verbatim("host")).tag("host")
                                Text(L10n.verbatim("nowhere")).tag("nowhere")
                                if routeFlag == 6 { Text(L10n.verbatim("site")).tag("site") }
                            }
                            .frame(minWidth: 120)
                            Spacer()
                            SaveActionButton(
                                title: L10n.Common.add,
                                isSaving: isSaving,
                                isDisabled: dest.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            ) {
                                validationError = nil
                                let metricResult = VPNValidation.parseIntField(metricText, defaultValue: 0, fieldName: "Metric")
                                if let err = metricResult.error {
                                    validationError = err
                                    toastManager?.showError(err)
                                    return
                                }
                                let mtuResult = VPNValidation.parseIntField(mtuText, defaultValue: 0, fieldName: "MTU")
                                if let err = mtuResult.error {
                                    validationError = err
                                    toastManager?.showError(err)
                                    return
                                }
                                let params = VPNServerSaveRouteParams(
                                    ruleID: nil,
                                    dest: dest.trimmingCharacters(in: .whitespacesAndNewlines),
                                    gateway: gateway.trimmingCharacters(in: .whitespacesAndNewlines),
                                    metric: metricResult.value,
                                    mtu: mtuResult.value,
                                    scope: scope,
                                    routeFlag: routeFlag
                                )
                                if await onSave(params) {
                                    dest = ""
                                    gateway = ""
                                }
                            }
                        }
                        if let validationError {
                            Text(validationError)
                                .font(.caption)
                                .foregroundStyle(.red)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(8)
                }

                List {
                    if currentRules.isEmpty {
                        EmptyInlineStateView(title: L10n.VPN.WGServer.noStaticRouteRules, systemImage: "point.topleft.down.curvedto.point.bottomright.up")
                    } else {
                        ForEach(currentRules) { rule in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(rule.dest).font(.headline.monospaced())
                                    Text(L10n.VPN.WGServer.gatewayMetricMtu(rule.gateway.isEmpty ? L10n.Common.defaultOption : rule.gateway, rule.metric, rule.mtu))
                                        .font(.caption)
                                        .monospacedDigit()
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button(L10n.Common.delete, role: .destructive) {
                                    confirmDeleteRule = rule
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .disabled(isSaving)
                            }
                        }
                    }
                }
            }
            .padding(16)
            .navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.Common.close) { dismiss() }
                        .keyboardShortcut(.cancelAction)
                }
            }
        }
        .frame(minWidth: 580, minHeight: 440)
        .confirmationDialog(
            L10n.VPN.WGServer.deleteStaticRoute,
            isPresented: Binding(get: { confirmDeleteRule != nil }, set: { if !$0 { confirmDeleteRule = nil } }),
            titleVisibility: .visible,
            presenting: confirmDeleteRule
        ) { rule in
            Button(L10n.Common.deleteFormatted(rule.dest), role: .destructive) {
                confirmDeleteRule = nil
                Task { _ = await onRemove(rule.ruleID, rule.routeFlag) }
            }
            Button(L10n.Common.cancel, role: .cancel) { confirmDeleteRule = nil }
        }
    }
}
