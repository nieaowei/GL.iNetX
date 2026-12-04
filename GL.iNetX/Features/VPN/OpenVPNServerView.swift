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
        case .ca: return "CA 根证书 (ca)"
        case .cert: return "服务器证书 (cert)"
        case .key: return "服务器私钥 (key)"
        case .dh: return "DH 参数 (dh)"
        case .ta: return "TLS Auth 密钥 (ta)"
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
            loadingMessage: "正在加载 OpenVPN 服务器...",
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
        .navigationTitle("OpenVPN 服务器")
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
                        Label("导出 .ovpn", systemImage: "square.and.arrow.down")
                    }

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
                viewModel.toastManager.showError("保存 client.ovpn 失败：\(error.localizedDescription)")
            } else {
                viewModel.toastManager.showSuccess("client.ovpn 已保存")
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
                title: "OpenVPN 服务器静态路由",
                routes: viewModel.ovpnRoutes,
                isSaving: viewModel.isSavingOVPNServer,
                onSave: { params in await viewModel.saveOVPNServerRoute(params) },
                onRemove: { id, flag in await viewModel.removeOVPNServerRoute(ruleID: id, routeFlag: flag) },
                toastManager: viewModel.toastManager
            )
        }
        .sheet(isPresented: $showLogSheet) {
            VPNLogViewerSheet(
                title: "OpenVPN 服务器日志",
                logModule: $logModule,
                availableModules: [("ovpnserver", "OpenVPN 服务器")],
                logText: viewModel.serverLogText,
                isLoading: viewModel.isLoadingServerLog,
                toastManager: viewModel.toastManager,
                onRefresh: { module in await viewModel.fetchServerLog(module: module, lines: 20) }
            )
        }
        .confirmationDialog("确认停止 OpenVPN 服务器？", isPresented: $showConfirmStopServer, titleVisibility: .visible) {
            Button("停止服务器", role: .destructive) {
                Task { await viewModel.stopOVPNServer() }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("停止后所有已连接的 OpenVPN 客户端将断开。")
        }
        .confirmationDialog(
            "确认删除 OpenVPN 用户？",
            isPresented: Binding(get: { confirmDeleteUser != nil }, set: { if !$0 { confirmDeleteUser = nil } }),
            titleVisibility: .visible,
            presenting: confirmDeleteUser
        ) { user in
            Button("删除「\(user.username)」", role: .destructive) {
                confirmDeleteUser = nil
                Task { await viewModel.removeOVPNServerUser(user: user, removeAll: false) }
            }
            Button("取消", role: .cancel) { confirmDeleteUser = nil }
        }
    }

    private var initCard: some View {
        SectionCardView(
            title: "初始化 OpenVPN 证书",
            systemImage: "lock.doc",
            subtitle: "首次使用需生成 CA 根证书与 DH 参数（约耗时 30–120 秒）"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                Text("您也可以选择导入自定义的 CA 根证书或 DH 参数文本；留空则由路由器自动生成。")
                    .font(.callout)
                    .foregroundStyle(.secondary)

                HStack(spacing: 10) {
                    Button("导入 CA PEM（可选）") {
                        activePEMTarget = (.ca, true)
                        showPEMImporter = true
                    }
                    .buttonStyle(.bordered)
                    if !initCA.isEmpty {
                        StatusBadgeView(text: "已导入 CA", tone: .positive)
                    }

                    Button("导入 DH PEM（可选）") {
                        activePEMTarget = (.dh, true)
                        showPEMImporter = true
                    }
                    .buttonStyle(.bordered)
                    if !initDH.isEmpty {
                        StatusBadgeView(text: "已导入 DH", tone: .positive)
                    }
                }

                SaveActionButton(
                    title: "生成服务器证书",
                    savingTitle: "正在生成证书...",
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
        let statusText = st.status == 1 ? "运行中" : (st.status == 2 ? "启动中" : "已停止")

        return SectionCardView(
            title: "运行状态与流量统计",
            systemImage: "waveform.path.ecg",
            subtitle: st.tunnelIP.isEmpty ? "端口：\(viewModel.ovpnConfig.port) (\(viewModel.ovpnConfig.proto.uppercased()))" : "隧道 IP：\(st.tunnelIP)"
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
                                Text(viewModel.isCheckingConnectivity ? "检测中..." : "端口连通性检测")
                            }
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.isCheckingConnectivity)

                        Button {
                            Task { await viewModel.startOVPNServer() }
                        } label: {
                            HStack(spacing: 6) {
                                if viewModel.isTogglingOVPNServer { ProgressView().controlSize(.small) }
                                Text(viewModel.isTogglingOVPNServer ? "启动中..." : "启动服务器")
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(viewModel.isTogglingOVPNServer)
                    } else {
                        Button("停止服务器", role: .destructive) {
                            showConfirmStopServer = true
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.isTogglingOVPNServer)
                    }

                    Button("查看日志") {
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
                    KeyValueRow(label: "连通性检测", value: check.summaryText)
                }

                if st.status == 1 {
                    Divider()
                    KeyValueRow(label: "已发送 (TX)", value: VPNValidation.formatBytes(st.txBytes), monospaced: true)
                    KeyValueRow(label: "已接收 (RX)", value: VPNValidation.formatBytes(st.rxBytes), monospaced: true)
                }
            }
        }
    }

    private var configCard: some View {
        SectionCardView(
            title: "OpenVPN 服务器配置",
            systemImage: "lock.rectangle.stack",
            subtitle: "支持 TUN / TAP / TAP-S2S 模式与自定义证书/密钥"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 10) {
                    GridRow {
                        Text("工作模式").foregroundStyle(.secondary)
                        Picker("工作模式", selection: $mode) {
                            Text("TUN (路由模式)").tag("tun")
                            Text("TAP (桥接模式)").tag("tap")
                            Text("TAP-S2S (站点互联)").tag("tap-s2s")
                        }
                        .labelsHidden()
                    }
                    GridRow {
                        Text("传输协议").foregroundStyle(.secondary)
                        Picker("传输协议", selection: $proto) {
                            Text("TCP").tag("tcp")
                            Text("UDP").tag("udp")
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                    }
                    GridRow {
                        Text("监听端口").foregroundStyle(.secondary)
                        TextField("1194", text: $portText)
                            .textFieldStyle(.roundedBorder)
                    }

                    if mode == "tap" {
                        GridRow {
                            Text("TAP 接口地址").foregroundStyle(.secondary)
                            TextField("10.8.0.1", text: $tapAddress).textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text("子网掩码").foregroundStyle(.secondary)
                            TextField("255.255.255.0", text: $tapMask).textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text("DHCP 起始 IP").foregroundStyle(.secondary)
                            TextField("10.8.0.10", text: $tapStart).textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text("DHCP 结束 IP").foregroundStyle(.secondary)
                            TextField("10.8.0.200", text: $tapEnd).textFieldStyle(.roundedBorder)
                        }
                    } else {
                        GridRow {
                            Text("IPv4 子网 (CIDR)").foregroundStyle(.secondary)
                            TextField("10.8.0.0/24", text: $subnetV4CIDR).textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text("IPv6 子网（可选）").foregroundStyle(.secondary)
                            TextField("fd00:8::/64", text: $subnetV6).textFieldStyle(.roundedBorder)
                        }
                    }

                    GridRow {
                        Text("客户端认证模式").foregroundStyle(.secondary)
                        Picker("认证模式", selection: $clientAuth) {
                            Text("仅证书").tag(1)
                            Text("仅账号密码").tag(2)
                            Text("证书 + 账号密码").tag(3)
                        }
                        .labelsHidden()
                    }
                    GridRow {
                        Text("加密算法 (Cipher)").foregroundStyle(.secondary)
                        Picker("Cipher", selection: $cipher) {
                            Text("AES-256-GCM").tag("AES-256-GCM")
                            Text("AES-128-GCM").tag("AES-128-GCM")
                            Text("AES-128-CBC").tag("AES-128-CBC")
                            Text("CHACHA20-POLY1305").tag("CHACHA20-POLY1305")
                        }
                        .labelsHidden()
                    }
                    GridRow {
                        Text("摘要算法 (Auth)").foregroundStyle(.secondary)
                        Picker("Auth", selection: $auth) {
                            Text("SHA256").tag("SHA256")
                            Text("SHA512").tag("SHA512")
                        }
                        .labelsHidden()
                    }
                    GridRow {
                        Text("日志级别 (Verb)").foregroundStyle(.secondary)
                        Picker("Verb", selection: $verb) {
                            ForEach(0...11, id: \.self) { level in
                                Text("\(level)").tag("\(level)")
                            }
                        }
                        .labelsHidden()
                    }
                }

                Toggle("启用 LZO 压缩", isOn: $lzo)
                Toggle("启用 HMAC TLS-Auth 防护", isOn: $hmac)
                Toggle("允许客户端间互访 (Client-to-Client)", isOn: $clientToClient)

                Divider()

                VStack(alignment: .leading, spacing: 8) {
                    Text("证书与密钥（可选覆盖导入 PEM 文本）")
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
                                    Text("导入 \(field.rawValue.uppercased())")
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
            title: "OpenVPN 认证用户列表",
            systemImage: "person.badge.shield.checkmark",
            subtitle: "仅当客户端认证模式包含“账号密码”时需要配置用户"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    TextField("用户名", text: $newUsername)
                        .textFieldStyle(.roundedBorder)
                    RevealableSecureField("密码", text: $newPassword, prompt: "密码")
                    SaveActionButton(
                        title: "添加用户",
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
                    EmptyInlineStateView(title: "暂无 OpenVPN 用户", systemImage: "person.badge.shield.checkmark")
                } else {
                    let users = viewModel.ovpnUsers
                    let lastUserID = users.last?.id
                    LazyVStack(alignment: .leading, spacing: 6) {
                        ForEach(users) { user in
                            HStack {
                                Text(user.username)
                                    .font(.headline)
                                Spacer()
                                Button("删除", role: .destructive) {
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
                Section("选择客户端连接使用的服务器地址") {
                    let addrs = viewModel.availableAddresses.allUniqueAddresses
                    if addrs.isEmpty {
                        Text("未检测到自动可用地址，请手动填写。")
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
                    TextField("附加地址（可选，域名或公网 IP）", text: $customExportAddress)
                }
            }
            .formStyle(.grouped)
            .navigationTitle("导出 OpenVPN 客户端配置")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { showExportSheet = false }
                        .keyboardShortcut(.cancelAction)
                }
                ToolbarItem(placement: .confirmationAction) {
                    SaveActionButton(
                        title: "生成并下载",
                        savingTitle: "正在导出...",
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
            viewModel.toastManager.showError("读取证书文件失败：\(error.localizedDescription)")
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
                viewModel.toastManager.showInfo("已载入 \(target.field.title)")
            } catch {
                viewModel.toastManager.showError("解析 PEM 文本失败：\(error.localizedDescription)")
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
                TextField("MTU（0 或留空为自动，范围 576–65000）", text: $mtuText)
                    .monospacedDigit()
                Toggle("允许访问本地网络 (Local Access)", isOn: $localAccess)
                Toggle("IP 伪装 (Masquerading)", isOn: $masq)
            }
            .formStyle(.grouped)
            .navigationTitle("OpenVPN 服务器高级选项")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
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
