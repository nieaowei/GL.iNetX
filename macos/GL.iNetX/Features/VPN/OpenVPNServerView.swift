import SwiftUI
import UniformTypeIdentifiers

private struct VPNBinaryDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.data] }
    var data: Data

    init(data: Data = Data()) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

private enum OVPNPEMField: String, Identifiable {
    case ca, cert, key, dh, ta
    var id: String { rawValue }
    var title: String {
        switch self {
        case .ca: return L10n.VPN.OVPNServer.caRootCertificateCa
        case .cert: return L10n.VPN.OVPNServer.serverCertificateCert
        case .key: return L10n.VPN.OVPNServer.serverPrivateKeyKey
        case .dh: return L10n.VPN.OVPNServer.dhParametersDh
        case .ta: return L10n.VPN.OVPNServer.tlsAuthKeyTa
        }
    }
}

struct OpenVPNServerView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: VPNServerViewModel

    // Form fields
    @State private var mode = "tun"
    @State private var proto = "tcp"
    @State private var portText = "1194"
    @State private var subnetV4CIDR = "10.8.0.0/24"
    @State private var subnetV6 = ""
    @State private var tapAddress = ""
    @State private var tapMask = "255.255.255.0"
    @State private var tapStart = ""
    @State private var tapEnd = ""
    @State private var clientAuth = 1
    @State private var auth = "SHA256"
    @State private var cipher = "AES-256-GCM"
    @State private var lzo = false
    @State private var hmac = false
    @State private var ta = ""
    @State private var ca = ""
    @State private var cert = ""
    @State private var key = ""
    @State private var dh = ""
    @State private var clientToClient = false
    @State private var verb = "0"

    // Init cert fields
    @State private var initCA = ""
    @State private var initDH = ""

    // PEM file importer
    @State private var activePEMTarget: (field: OVPNPEMField, isInit: Bool)?
    @State private var showPEMImporter = false

    // Users
    @State private var newUsername = ""
    @State private var newPassword = ""

    // Export
    @State private var showExportSheet = false
    @State private var selectedExportAddresses: Set<String> = []
    @State private var customExportAddress = ""
    @State private var showOVPNExporter = false
    @State private var ovpnExportDoc = VPNBinaryDocument()

    // Sheets
    @State private var showOptionsSheet = false
    @State private var showRoutesSheet = false
    @State private var showLogSheet = false
    @State private var logModule = "ovpnserver"
    @State private var showConfirmStopServer = false
    @State private var confirmDeleteUser: OVPNServerUserItem?

    private var reloadTrigger: VPNReloadTrigger {
        VPNReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingOVPNServer && !viewModel.hasLoadedOVPNServer,
            errorMessage: viewModel.hasLoadedOVPNServer ? nil : viewModel.ovpnServerErrorMessage,
            loadingMessage: L10n.VPN.OVPNServer.loadingOpenvpnServer,
            retryAction: { await viewModel.loadOVPNServerData() }
        ) {
            PageScrollContainer(maxWidth: .standard, spacing: 18) {
                if !viewModel.ovpnConfig.initialization {
                    initCard
                } else {
                    statusCard
                    configCard
                    if clientAuth != 1 {
                        usersCard
                    }
                }
            }
        }
        .navigationTitle(L10n.Common.openvpnServer)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                ToolbarRefreshControls(isRefreshing: viewModel.isRefreshingOVPNServer) {
                    await viewModel.loadOVPNServerData(isBackgroundRefresh: true)
                }

                if viewModel.ovpnConfig.initialization {
                    Button {
                        if let first = viewModel.availableAddresses.allUniqueAddresses.first {
                            selectedExportAddresses = [first]
                        }
                        showExportSheet = true
                    } label: {
                        Label(L10n.VPN.OVPNServer.exportOvpn, systemImage: "square.and.arrow.down")
                    }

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
                viewModel.stopOVPNServerPolling()
                return
            }
            await viewModel.loadOVPNServerData(isBackgroundRefresh: viewModel.hasLoadedOVPNServer)
            syncFormFromConfig()
            guard !Task.isCancelled else { return }
            viewModel.startOVPNServerPolling()
        }
        .onChange(of: viewModel.ovpnConfig) { _, _ in
            syncFormFromConfig()
        }
        .onDisappear {
            viewModel.stopOVPNServerPolling()
        }
        .fileImporter(
            isPresented: $showPEMImporter,
            allowedContentTypes: allowedPEMTypes,
            allowsMultipleSelection: false
        ) { result in
            handlePEMImport(result)
        }
        .fileExporter(
            isPresented: $showOVPNExporter,
            document: ovpnExportDoc,
            contentType: .data,
            defaultFilename: "client.ovpn"
        ) { result in
            if case .failure(let error) = result {
                viewModel.toastManager.showError(L10n.VPN.OVPNServer.failedToSaveClientOvpn(error.localizedDescription))
            } else {
                viewModel.toastManager.showSuccess(L10n.VPN.OVPNServer.clientOvpnSaved)
            }
        }
        .sheet(isPresented: $showExportSheet) {
            exportSheet
        }
        .sheet(isPresented: $showOptionsSheet) {
            OVPNServerOptionsSheet(viewModel: viewModel)
        }
        .sheet(isPresented: $showRoutesSheet) {
            VPNServerRoutesSheet(
                title: L10n.VPN.OVPNServer.openvpnServerStaticRoutes,
                routes: viewModel.ovpnRoutes,
                isSaving: viewModel.isSavingOVPNServer,
                onSave: { params in await viewModel.saveOVPNServerRoute(params) },
                onRemove: { id, flag in await viewModel.removeOVPNServerRoute(ruleID: id, routeFlag: flag) },
                toastManager: viewModel.toastManager
            )
        }
        .sheet(isPresented: $showLogSheet) {
            VPNLogViewerSheet(
                title: L10n.VPN.OVPNServer.openvpnServerLog,
                logModule: $logModule,
                availableModules: [("ovpnserver", L10n.Common.openvpnServer)],
                logText: viewModel.serverLogText,
                isLoading: viewModel.isLoadingServerLog,
                toastManager: viewModel.toastManager,
                onRefresh: { module in await viewModel.fetchServerLog(module: module, lines: 20) }
            )
        }
        .confirmationDialog(L10n.VPN.OVPNServer.stopOpenvpnServer, isPresented: $showConfirmStopServer, titleVisibility: .visible) {
            Button(L10n.VPN.stopServer, role: .destructive) {
                Task { await viewModel.stopOVPNServer() }
            }
            Button(L10n.Common.cancel, role: .cancel) {}
        } message: {
            Text(L10n.VPN.OVPNServer.stoppingWillDisconnectAllConnected)
        }
        .confirmationDialog(
            L10n.VPN.OVPNServer.deleteOpenvpnUser,
            isPresented: Binding(get: { confirmDeleteUser != nil }, set: { if !$0 { confirmDeleteUser = nil } }),
            titleVisibility: .visible,
            presenting: confirmDeleteUser
        ) { user in
            Button(L10n.Common.deleteFormatted(user.username), role: .destructive) {
                confirmDeleteUser = nil
                Task { await viewModel.removeOVPNServerUser(user: user, removeAll: false) }
            }
            Button(L10n.Common.cancel, role: .cancel) { confirmDeleteUser = nil }
        }
    }

    private var initCard: some View {
        SectionCardView(
            title: L10n.VPN.OVPNServer.initializeOpenvpnCertificates,
            systemImage: "lock.doc",
            subtitle: L10n.VPN.OVPNServer.firstTimeUseRequiresGenerating
        ) {
            VStack(alignment: .leading, spacing: 12) {
                Text(L10n.VPN.OVPNServer.optionallyImportCustomCaRoot)
                    .font(.callout)
                    .foregroundStyle(.secondary)

                HStack(spacing: 10) {
                    Button(L10n.VPN.OVPNServer.importCaPemOptional) {
                        activePEMTarget = (.ca, true)
                        showPEMImporter = true
                    }
                    .buttonStyle(.bordered)
                    if !initCA.isEmpty {
                        StatusBadgeView(text: L10n.VPN.OVPNServer.caImported, tone: .positive)
                    }

                    Button(L10n.VPN.OVPNServer.importDhPemOptional) {
                        activePEMTarget = (.dh, true)
                        showPEMImporter = true
                    }
                    .buttonStyle(.bordered)
                    if !initDH.isEmpty {
                        StatusBadgeView(text: L10n.VPN.OVPNServer.dhImported, tone: .positive)
                    }
                }

                SaveActionButton(
                    title: L10n.VPN.OVPNServer.generateServerCertificate,
                    savingTitle: L10n.VPN.OVPNServer.generatingCertificate,
                    isSaving: viewModel.isGeneratingCert
                ) {
                    _ = await viewModel.generateOVPNServerCertificate(caPEM: initCA, dhPEM: initDH)
                }
            }
        }
    }

    private var statusCard: some View {
        let st = viewModel.ovpnStatus
        let statusTone: StatusBadgeView.StatusTone = st.status == 1 ? .positive : (st.status == 2 ? .warning : .neutral)
        let statusText = st.status == 1 ? L10n.Common.running : (st.status == 2 ? L10n.Common.starting : L10n.Common.stoppedV2)

        return SectionCardView(
            title: L10n.VPN.statusTrafficStatistics,
            systemImage: "waveform.path.ecg",
            subtitle: st.tunnelIP.isEmpty ? L10n.VPN.OVPNServer.port(viewModel.ovpnConfig.port, viewModel.ovpnConfig.proto.uppercased()) : L10n.VPN.tunnelIp(st.tunnelIP)
        ) {
            VStack(alignment: .leading, spacing: 12) {
                FlowLayout(spacing: 10, lineSpacing: 8) {
                    StatusBadgeView(text: statusText, tone: statusTone)

                    if st.status == 0 {
                        Button {
                            Task { await viewModel.checkServerConnectivity(interfaceName: "ovpnserver") }
                        } label: {
                            HStack(spacing: 6) {
                                if viewModel.isCheckingConnectivity { ProgressView().controlSize(.small) }
                                Text(viewModel.isCheckingConnectivity ? L10n.Common.checkingMessage : L10n.VPN.portConnectivityCheck)
                            }
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.isCheckingConnectivity)

                        Button {
                            Task { await viewModel.startOVPNServer() }
                        } label: {
                            HStack(spacing: 6) {
                                if viewModel.isTogglingOVPNServer { ProgressView().controlSize(.small) }
                                Text(viewModel.isTogglingOVPNServer ? L10n.VPN.starting : L10n.VPN.startServer)
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(viewModel.isTogglingOVPNServer)
                    } else {
                        Button(L10n.VPN.stopServer, role: .destructive) {
                            showConfirmStopServer = true
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.isTogglingOVPNServer)
                    }

                    Button(L10n.VPN.viewLogs) {
                        showLogSheet = true
                        Task { await viewModel.fetchServerLog(module: "ovpnserver", lines: 20) }
                    }
                    .buttonStyle(.bordered)
                }

                if !st.conflictList.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(st.conflictList) { conflict in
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
                }
            }
        }
    }

    private var configCard: some View {
        SectionCardView(
            title: L10n.VPN.OVPNServer.openvpnServerConfiguration,
            systemImage: "lock.rectangle.stack",
            subtitle: L10n.VPN.OVPNServer.supportsTunTapTapS2s
        ) {
            VStack(alignment: .leading, spacing: 12) {
                Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 10) {
                    GridRow {
                        Text(L10n.Common.operatingMode).foregroundStyle(.secondary)
                        Picker(L10n.Common.operatingMode, selection: $mode) {
                            Text(L10n.VPN.OVPNServer.tunRoutedMode).tag("tun")
                            Text(L10n.VPN.OVPNServer.tapBridgeMode).tag("tap")
                            Text(L10n.VPN.OVPNServer.tapS2sSiteToSite).tag("tap-s2s")
                        }
                        .labelsHidden()
                    }
                    GridRow {
                        Text(L10n.Common.transportProtocol).foregroundStyle(.secondary)
                        Picker(L10n.Common.transportProtocol, selection: $proto) {
                            Text(L10n.verbatim("TCP")).tag("tcp")
                            Text(L10n.verbatim("UDP")).tag("udp")
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                    }
                    GridRow {
                        Text(L10n.VPN.listenPort).foregroundStyle(.secondary)
                        TextField(L10n.verbatim("1194"), text: $portText)
                            .textFieldStyle(.roundedBorder)
                    }

                    if mode == "tap" {
                        GridRow {
                            Text(L10n.VPN.OVPNServer.tapInterfaceAddress).foregroundStyle(.secondary)
                            TextField(L10n.verbatim("10.8.0.1"), text: $tapAddress).textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text(L10n.Common.subnetMask).foregroundStyle(.secondary)
                            TextField(L10n.verbatim("255.255.255.0"), text: $tapMask).textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text(L10n.VPN.OVPNServer.dhcpStartIp).foregroundStyle(.secondary)
                            TextField(L10n.verbatim("10.8.0.10"), text: $tapStart).textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text(L10n.VPN.OVPNServer.dhcpEndIp).foregroundStyle(.secondary)
                            TextField(L10n.verbatim("10.8.0.200"), text: $tapEnd).textFieldStyle(.roundedBorder)
                        }
                    } else {
                        GridRow {
                            Text(L10n.VPN.OVPNServer.ipv4SubnetCidr).foregroundStyle(.secondary)
                            TextField(L10n.verbatim("10.8.0.0/24"), text: $subnetV4CIDR).textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text(L10n.VPN.OVPNServer.ipv6SubnetOptional).foregroundStyle(.secondary)
                            TextField(L10n.verbatim("fd00:8::/64"), text: $subnetV6).textFieldStyle(.roundedBorder)
                        }
                    }

                    GridRow {
                        Text(L10n.VPN.OVPNServer.clientAuthMode).foregroundStyle(.secondary)
                        Picker(L10n.VPN.OVPNServer.authMode, selection: $clientAuth) {
                            Text(L10n.VPN.OVPNServer.certificateOnly).tag(1)
                            Text(L10n.VPN.OVPNServer.usernamePasswordOnly).tag(2)
                            Text(L10n.VPN.OVPNServer.certificateUsernamePassword).tag(3)
                        }
                        .labelsHidden()
                    }
                    GridRow {
                        Text(L10n.VPN.OVPNServer.cipher).foregroundStyle(.secondary)
                        Picker(L10n.verbatim("Cipher"), selection: $cipher) {
                            Text(L10n.verbatim("AES-256-GCM")).tag("AES-256-GCM")
                            Text(L10n.verbatim("AES-128-GCM")).tag("AES-128-GCM")
                            Text(L10n.verbatim("AES-128-CBC")).tag("AES-128-CBC")
                            Text(L10n.verbatim("CHACHA20-POLY1305")).tag("CHACHA20-POLY1305")
                        }
                        .labelsHidden()
                    }
                    GridRow {
                        Text(L10n.VPN.OVPNServer.authDigestAlgorithm).foregroundStyle(.secondary)
                        Picker(L10n.verbatim("Auth"), selection: $auth) {
                            Text(L10n.verbatim("SHA256")).tag("SHA256")
                            Text(L10n.verbatim("SHA512")).tag("SHA512")
                        }
                        .labelsHidden()
                    }
                    GridRow {
                        Text(L10n.VPN.OVPNServer.logLevelVerb).foregroundStyle(.secondary)
                        Picker(L10n.verbatim("Verb"), selection: $verb) {
                            ForEach(0...11, id: \.self) { level in
                                Text(L10n.verbatim("\(level)")).tag("\(level)")
                            }
                        }
                        .labelsHidden()
                    }
                }

                Toggle(L10n.VPN.OVPNServer.enableLzoCompression, isOn: $lzo)
                Toggle(L10n.VPN.OVPNServer.enableHmacTlsAuth, isOn: $hmac)
                Toggle(L10n.VPN.allowClientToClientAccess, isOn: $clientToClient)

                Divider()

                VStack(alignment: .leading, spacing: 8) {
                    Text(L10n.VPN.OVPNServer.certificatesKeysOptionalPemOverride)
                        .font(.subheadline.weight(.medium))
                    FlowLayout(spacing: 8, lineSpacing: 8) {
                        ForEach([OVPNPEMField.ca, .cert, .key, .dh, .ta]) { field in
                            let hasContent: Bool = {
                                switch field {
                                case .ca: return !ca.isEmpty
                                case .cert: return !cert.isEmpty
                                case .key: return !key.isEmpty
                                case .dh: return !dh.isEmpty
                                case .ta: return !ta.isEmpty
                                }
                            }()
                            Button {
                                activePEMTarget = (field, false)
                                showPEMImporter = true
                            } label: {
                                HStack(spacing: 4) {
                                    if hasContent {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(.green)
                                    }
                                    Text(L10n.VPN.OVPNServer.importLabel(field.rawValue.uppercased()))
                                }
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                    }
                }

                HStack {
                    Spacer()
                    SaveActionButton(isSaving: viewModel.isSavingOVPNServer) {
                        let port = Int(portText.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
                        _ = await viewModel.saveOVPNServerConfig(
                            mode: mode,
                            proto: proto,
                            port: port,
                            subnetV4CIDR: subnetV4CIDR,
                            subnetV6: subnetV6,
                            tapAddress: tapAddress,
                            tapMask: tapMask,
                            tapStart: tapStart,
                            tapEnd: tapEnd,
                            clientAuth: clientAuth,
                            auth: auth,
                            cipher: cipher,
                            lzo: lzo,
                            hmac: hmac,
                            ta: ta,
                            ca: ca,
                            cert: cert,
                            key: key,
                            dh: dh,
                            clientToClient: clientToClient,
                            verb: verb
                        )
                    }
                }
            }
        }
    }

    private var usersCard: some View {
        SectionCardView(
            title: L10n.VPN.OVPNServer.openvpnAuthenticatedUsers,
            systemImage: "person.badge.shield.checkmark",
            subtitle: L10n.VPN.OVPNServer.usersOnlyRequiredWhenClient
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    TextField(L10n.Common.username, text: $newUsername)
                        .textFieldStyle(.roundedBorder)
                    RevealableSecureField(L10n.Common.password, text: $newPassword, prompt: L10n.Common.password)
                    SaveActionButton(
                        title: L10n.Common.addUser,
                        isSaving: viewModel.isSavingOVPNServer,
                        isDisabled: newUsername.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || newPassword.isEmpty
                    ) {
                        let ok = await viewModel.addOVPNServerUser(username: newUsername, password: newPassword)
                        if ok {
                            newUsername = ""
                            newPassword = ""
                        }
                    }
                }

                if viewModel.ovpnUsers.isEmpty {
                    EmptyInlineStateView(title: L10n.VPN.OVPNServer.noOpenvpnUsers, systemImage: "person.badge.shield.checkmark")
                } else {
                    let users = viewModel.ovpnUsers
                    let lastUserID = users.last?.id
                    LazyVStack(alignment: .leading, spacing: 6) {
                        ForEach(users) { user in
                            HStack {
                                Text(user.username)
                                    .font(.headline)
                                Spacer()
                                Button(L10n.Common.delete, role: .destructive) {
                                    confirmDeleteUser = user
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .disabled(viewModel.isSavingOVPNServer)
                            }
                            if user.id != lastUserID {
                                Divider()
                            }
                        }
                    }
                }
            }
        }
    }

    private var exportSheet: some View {
        NavigationStack {
            Form {
                Section(L10n.VPN.OVPNServer.selectServerAddressClientConnections) {
                    let addrs = viewModel.availableAddresses.allUniqueAddresses
                    if addrs.isEmpty {
                        Text(L10n.VPN.OVPNServer.noAvailableAddressDetectedAutomatically)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(addrs, id: \.self) { addr in
                            Toggle(addr, isOn: Binding(
                                get: { selectedExportAddresses.contains(addr) },
                                set: { isOn in
                                    if isOn { selectedExportAddresses.insert(addr) } else { selectedExportAddresses.remove(addr) }
                                }
                            ))
                        }
                    }
                    TextField(L10n.VPN.OVPNServer.additionalAddressOptionalDomainPublic, text: $customExportAddress)
                }
            }
            .formStyle(.grouped)
            .navigationTitle(L10n.VPN.OVPNServer.exportOpenvpnClientConfig)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.Common.cancel) { showExportSheet = false }
                        .keyboardShortcut(.cancelAction)
                }
                ToolbarItem(placement: .confirmationAction) {
                    SaveActionButton(
                        title: L10n.VPN.OVPNServer.generateDownload,
                        savingTitle: L10n.VPN.OVPNServer.exporting,
                        isSaving: viewModel.isExportingOVPN,
                        isDisabled: selectedExportAddresses.isEmpty
                            && customExportAddress.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    ) {
                        var list = Array(selectedExportAddresses)
                        let custom = customExportAddress.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !custom.isEmpty { list.append(custom) }
                        if let data = await viewModel.exportAndDownloadOVPNConfig(addresses: list) {
                            ovpnExportDoc = VPNBinaryDocument(data: data)
                            showExportSheet = false
                            showOVPNExporter = true
                        }
                    }
                }
            }
        }
        .frame(minWidth: 440, minHeight: 320)
    }

    private static let cachedPEMTypes: [UTType] = {
        var types: [UTType] = [.plainText, .data]
        for ext in ["pem", "crt", "cer", "key"] {
            if let t = UTType(filenameExtension: ext) { types.append(t) }
        }
        return types
    }()

    private var allowedPEMTypes: [UTType] {
        Self.cachedPEMTypes
    }

    private func handlePEMImport(_ result: Result<[URL], Error>) {
        guard let target = activePEMTarget else { return }
        switch result {
        case .failure(let error):
            viewModel.toastManager.showError(L10n.VPN.OVPNServer.failedToReadCertificateFile(error.localizedDescription))
        case .success(let urls):
            guard let url = urls.first else { return }
            let accessing = url.startAccessingSecurityScopedResource()
            defer {
                if accessing { url.stopAccessingSecurityScopedResource() }
            }
            do {
                let text = try String(contentsOf: url, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)
                if target.isInit {
                    if target.field == .ca { initCA = text }
                    if target.field == .dh { initDH = text }
                } else {
                    switch target.field {
                    case .ca:
                        ca = text
                        cert = ""
                        key = ""
                    case .cert: cert = text
                    case .key: key = text
                    case .dh: dh = text
                    case .ta: ta = text
                    }
                }
                viewModel.toastManager.showInfo(L10n.VPN.OVPNServer.loaded(target.field.title))
            } catch {
                viewModel.toastManager.showError(L10n.VPN.OVPNServer.failedToParsePemText(error.localizedDescription))
            }
        }
    }

    private func syncFormFromConfig() {
        let cfg = viewModel.ovpnConfig
        mode = cfg.mode
        proto = cfg.proto
        portText = String(cfg.port)
        subnetV4CIDR = cfg.subnetV4CIDR
        subnetV6 = cfg.subnetV6
        tapAddress = cfg.tapAddress
        tapMask = cfg.tapMask
        tapStart = cfg.start
        tapEnd = cfg.end
        clientAuth = cfg.clientAuth
        auth = cfg.auth
        cipher = cfg.cipher
        lzo = cfg.lzo
        hmac = cfg.hmac
        ta = cfg.ta
        ca = cfg.ca
        cert = cfg.cert
        key = cfg.key
        dh = cfg.dh
        clientToClient = cfg.clientToClient
        verb = cfg.verb
    }
}

private struct OVPNServerOptionsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var viewModel: VPNServerViewModel

    @State private var mtuText = ""
    @State private var localAccess = false
    @State private var masq = true

    var body: some View {
        NavigationStack {
            Form {
                TextField(L10n.VPN.OVPNServer.mtu0BlankAutoRange, text: $mtuText)
                    .monospacedDigit()
                Toggle(L10n.VPN.allowLocalNetworkAccess, isOn: $localAccess)
                Toggle(L10n.VPN.ipMasquerading, isOn: $masq)
            }
            .formStyle(.grouped)
            .navigationTitle(L10n.VPN.OVPNServer.advancedOpenvpnServerOptions)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.Common.cancel) { dismiss() }
                        .keyboardShortcut(.cancelAction)
                }
                ToolbarItem(placement: .confirmationAction) {
                    SaveActionButton(isSaving: viewModel.isSavingOVPNServer) {
                        let mtuResult = VPNValidation.parseIntField(mtuText, defaultValue: 0, fieldName: "MTU")
                        if let err = mtuResult.error {
                            viewModel.toastManager.showError(err)
                            return
                        }
                        let ok = await viewModel.saveOVPNServerSetting(
                            mtu: mtuResult.value,
                            localAccess: localAccess,
                            masq: masq
                        )
                        if ok { dismiss() }
                    }
                }
            }
        }
        .frame(minWidth: 420, minHeight: 240)
        .onAppear {
            mtuText = viewModel.ovpnSetting.mtu > 0 ? String(viewModel.ovpnSetting.mtu) : ""
            localAccess = viewModel.ovpnSetting.localAccess
            masq = viewModel.ovpnSetting.masq
        }
    }
}
