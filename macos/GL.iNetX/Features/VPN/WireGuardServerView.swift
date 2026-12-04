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
            loadingMessage: "正在加载 WireGuard 服务器...",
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
        .navigationTitle("WireGuard 服务器")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                ToolbarRefreshControls(isRefreshing: viewModel.isRefreshingWGServer) {
                    await viewModel.loadWGServerData(isBackgroundRefresh: true)
                }

                if viewModel.wgConfig.initialization {
                    Button {
                        showOptionsSheet = true
                    } label: {
                        Label("服务器选项", systemImage: "slider.horizontal.3")
                    }

                    Button {
                        showRoutesSheet = true
                    } label: {
                        Label("静态路由", systemImage: "point.topleft.down.curvedto.point.bottomright.up")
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
                title: "WireGuard 服务器静态路由",
                routes: viewModel.wgRoutes,
                isSaving: viewModel.isSavingWGServer,
                onSave: { params in await viewModel.saveWGServerRoute(params) },
                onRemove: { id, flag in await viewModel.removeWGServerRoute(ruleID: id, routeFlag: flag) },
                toastManager: viewModel.toastManager
            )
        }
        .sheet(isPresented: $showLogSheet) {
            VPNLogViewerSheet(
                title: "WireGuard 服务器日志",
                logModule: $logModule,
                availableModules: [("wgserver", "WireGuard 服务器")],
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
                viewModel.toastManager.showError("导出 .conf 失败：\(error.localizedDescription)")
            } else {
                viewModel.toastManager.showSuccess("客户端配置文件已保存")
            }
        }
        .confirmationDialog("确认停止 WireGuard 服务器？", isPresented: $showConfirmStopServer, titleVisibility: .visible) {
            Button("停止服务器", role: .destructive) {
                Task { await viewModel.stopWGServer() }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("停止后所有已连接的 WireGuard 客户端将断开。")
        }
        .confirmationDialog("确认删除全部客户端节点？", isPresented: $showConfirmRemoveAllPeers, titleVisibility: .visible) {
            Button("全部删除", role: .destructive) {
                Task { await viewModel.removeWGServerPeer(peerID: nil, removeAll: true) }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将清空服务器下的全部客户端 Peer，已导出的配置文件将失效。")
        }
        .confirmationDialog(
            "确认删除客户端节点？",
            isPresented: Binding(get: { confirmDeletePeer != nil }, set: { if !$0 { confirmDeletePeer = nil } }),
            titleVisibility: .visible,
            presenting: confirmDeletePeer
        ) { peer in
            Button("删除「\(peer.name)」", role: .destructive) {
                confirmDeletePeer = nil
                Task { await viewModel.removeWGServerPeer(peerID: peer.peerID, removeAll: false) }
            }
            Button("取消", role: .cancel) { confirmDeletePeer = nil }
        }
    }

    private var initCard: some View {
        SectionCardView(
            title: "初始化 WireGuard 服务器",
            systemImage: "key.fill",
            subtitle: "首次使用需生成服务器公私钥对"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                Text("服务器尚未初始化密钥，点击下方按钮生成服务器密钥后即可启用并添加客户端节点。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                SaveActionButton(
                    title: "初始化服务器",
                    savingTitle: "正在生成密钥...",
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
        let statusText = st.status == 1 ? "运行中" : (st.status == 2 ? "启动中" : "已停止")

        return SectionCardView(
            title: "运行状态与流量统计",
            systemImage: "waveform.path.ecg",
            subtitle: st.tunnelIP.isEmpty ? "监听端口：\(viewModel.wgConfig.port)" : "隧道 IP：\(st.tunnelIP)"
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
                                Text(viewModel.isCheckingConnectivity ? "检测中..." : "端口连通性检测")
                            }
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.isCheckingConnectivity)

                        Button {
                            Task { await viewModel.startWGServer() }
                        } label: {
                            HStack(spacing: 6) {
                                if viewModel.isTogglingWGServer { ProgressView().controlSize(.small) }
                                Text(viewModel.isTogglingWGServer ? "启动中..." : "启动服务器")
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(viewModel.isTogglingWGServer)
                    } else {
                        Button("停止服务器", role: .destructive) {
                            showConfirmStopServer = true
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.isTogglingWGServer)
                    }

                    Button("查看日志") {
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
                    KeyValueRow(label: "连通性检测", value: check.summaryText)
                }

                if st.status == 1 {
                    Divider()
                    KeyValueRow(label: "已发送 (TX)", value: VPNValidation.formatBytes(st.txBytes), monospaced: true)
                    KeyValueRow(label: "已接收 (RX)", value: VPNValidation.formatBytes(st.rxBytes), monospaced: true)
                    KeyValueRow(label: "在线客户端节点", value: "\(viewModel.wgStatus.peers.count)", monospaced: true)
                }
            }
        }
    }

    private var configCard: some View {
        SectionCardView(
            title: "服务器参数配置",
            systemImage: "lock.laptopcomputer",
            subtitle: "修改端口、网段或密钥后需点击“应用”保存"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 10) {
                    GridRow {
                        Text("IPv4 地址段")
                            .foregroundStyle(.secondary)
                            .frame(width: 130, alignment: .leading)
                        TextField("10.0.0.1/24", text: $addressV4)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(.body, design: .monospaced))
                    }
                    GridRow {
                        Text("IPv6 地址段（可选）").foregroundStyle(.secondary)
                        TextField("fd00:db8:0:abc::1/64", text: $addressV6)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(.body, design: .monospaced))
                    }
                    GridRow {
                        Text("监听端口").foregroundStyle(.secondary)
                        TextField("51820", text: $portText)
                            .textFieldStyle(.roundedBorder)
                            .monospacedDigit()
                    }
                    GridRow {
                        Text("服务器私钥").foregroundStyle(.secondary)
                        HStack(spacing: 8) {
                            RevealableSecureField("44 位 Base64 私钥", text: $privateKey, prompt: "44 位 Base64 私钥")
                                .font(.system(.body, design: .monospaced))
                            CopyIconButton(text: privateKey, help: "复制服务器私钥", toastManager: viewModel.toastManager)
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
                                    Text("推导公钥")
                                }
                            }
                            .buttonStyle(.bordered)
                            .disabled(isDerivingPublicKey || privateKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                    }
                    GridRow {
                        Text("服务器公钥").foregroundStyle(.secondary)
                        HStack(spacing: 8) {
                            Text(publicKey.isEmpty ? "—" : publicKey)
                                .font(.system(.callout, design: .monospaced))
                                .textSelection(.enabled)
                            if !publicKey.isEmpty {
                                CopyIconButton(text: publicKey, help: "复制服务器公钥", toastManager: viewModel.toastManager)
                            }
                        }
                    }
                }

                if supportsObfuscation {
                    Divider()
                    Toggle("启用 AmneziaWG 流量混淆", isOn: $obfuscationEnabled)
                    if obfuscationEnabled {
                        Text("AmneziaWG 参数（Jc, Jmin, Jmax, S1..S4, H1..H4, I1..I5）")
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
            title: "客户端管理 (Peers)",
            systemImage: "person.2",
            subtitle: "添加客户端节点并生成 .conf 配置文件"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Button {
                        editingPeer = nil
                        showPeerEditor = true
                    } label: {
                        Label("添加客户端", systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)

                    Spacer()

                    if !viewModel.wgPeers.isEmpty {
                        Button("全部删除", role: .destructive) {
                            showConfirmRemoveAllPeers = true
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.isSavingWGServer)
                    }
                }

                if !viewModel.wgPeers.isEmpty {
                    TextField("搜索客户端名称或 IP...", text: $peerSearch)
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
                    EmptyInlineStateView(title: "尚未添加任何客户端节点", systemImage: "person.2")
                } else if filteredPeers.isEmpty {
                    EmptyInlineStateView(title: "未找到匹配的客户端节点", systemImage: "magnifyingglass")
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
                                            StatusBadgeView(text: "已弃用", tone: .warning)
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
                                        Text("导出配置")
                                    }
                                }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.small)
                                .disabled(viewModel.isSavingWGServer || exportingPeerID != nil)

                                Button("编辑") {
                                    editingPeer = peer
                                    showPeerEditor = true
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .disabled(viewModel.isSavingWGServer)

                                Button("删除", role: .destructive) {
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
                TextField("客户端名称", text: $name)
                TextField("AllowedIPs（可选，留空由路由器分配）", text: $allowedIPs)
                    .font(.system(.body, design: .monospaced))
                TextField("DNS（可选，示例：10.0.0.1）", text: $dns)
                    .font(.system(.body, design: .monospaced))
                TextField("PersistentKeepalive（秒，可选）", text: $keepaliveText)
                    .monospacedDigit()
                TextField("MTU（可选，68–65535）", text: $mtuText)
                    .monospacedDigit()
                Toggle("启用 PresharedKey", isOn: $presharedKeyEnable)
                if presharedKeyEnable {
                    TextField("PresharedKey（留空自动生成）", text: $presharedKey)
                        .font(.system(.body, design: .monospaced))
                }
            }
            .formStyle(.grouped)
            .navigationTitle(peer == nil ? "添加客户端节点" : "编辑客户端节点")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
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
                    Picker("服务器出口地址", selection: $selectedEndpointHost) {
                        Text("默认 (\(generated.endPoint))").tag("")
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
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(renderedText, forType: .string)
                        toastManager.showSuccess("已复制配置内容到剪贴板")
                    } label: {
                        Label("复制配置", systemImage: "doc.on.doc")
                    }
                    .buttonStyle(.bordered)

                    Button {
                        onSaveFile(renderedText)
                    } label: {
                        Label("保存为 .conf 文件", systemImage: "square.and.arrow.down")
                    }
                    .buttonStyle(.borderedProminent)

                    Spacer()
                }
            }
            .padding(16)
            .navigationTitle("客户端配置 — \(peerName)")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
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
                TextField("MTU（0 或留空为自动，范围 68–65535）", text: $mtuText)
                Toggle("允许访问本地网络 (Local Access)", isOn: $localAccess)
                Toggle("IP 伪装 (Masquerading)", isOn: $masq)
                Toggle("允许客户端间互访 (Client-to-Client)", isOn: $clientToClient)
            }
            .formStyle(.grouped)
            .navigationTitle("WireGuard 服务器高级选项")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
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
                Picker("协议族", selection: $routeFlag) {
                    Text("IPv4").tag(4)
                    Text("IPv6").tag(6)
                }
                .pickerStyle(.segmented)

                GroupBox("新增路由规则") {
                    VStack(spacing: 8) {
                        HStack(spacing: 8) {
                            TextField(routeFlag == 6 ? "目标网段（如 fd00::/64）" : "目标网段（如 192.168.50.0/24）", text: $dest)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(.body, design: .monospaced))
                            TextField("网关（可选）", text: $gateway)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(.body, design: .monospaced))
                        }
                        HStack(spacing: 10) {
                            TextField("Metric", text: $metricText)
                                .textFieldStyle(.roundedBorder)
                                .monospacedDigit()
                            TextField("MTU", text: $mtuText)
                                .textFieldStyle(.roundedBorder)
                                .monospacedDigit()
                            Picker("Scope", selection: $scope) {
                                Text("global").tag("global")
                                Text("link").tag("link")
                                Text("host").tag("host")
                                Text("nowhere").tag("nowhere")
                                if routeFlag == 6 { Text("site").tag("site") }
                            }
                            .frame(minWidth: 120)
                            Spacer()
                            SaveActionButton(
                                title: "添加",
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
                        EmptyInlineStateView(title: "暂无静态路由规则", systemImage: "point.topleft.down.curvedto.point.bottomright.up")
                    } else {
                        ForEach(currentRules) { rule in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(rule.dest).font(.headline.monospaced())
                                    Text("网关: \(rule.gateway.isEmpty ? "默认" : rule.gateway) · Metric: \(rule.metric) · MTU: \(rule.mtu)")
                                        .font(.caption)
                                        .monospacedDigit()
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button("删除", role: .destructive) {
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
                    Button("关闭") { dismiss() }
                        .keyboardShortcut(.cancelAction)
                }
            }
        }
        .frame(minWidth: 580, minHeight: 440)
        .confirmationDialog(
            "确认删除静态路由规则？",
            isPresented: Binding(get: { confirmDeleteRule != nil }, set: { if !$0 { confirmDeleteRule = nil } }),
            titleVisibility: .visible,
            presenting: confirmDeleteRule
        ) { rule in
            Button("删除「\(rule.dest)」", role: .destructive) {
                confirmDeleteRule = nil
                Task { _ = await onRemove(rule.ruleID, rule.routeFlag) }
            }
            Button("取消", role: .cancel) { confirmDeleteRule = nil }
        }
    }
}
