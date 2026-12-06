import SwiftUI

struct ManagementControlView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: NetworkF210ViewModel

    // Local Access Draft
    @State private var draftRedirectHTTPS: Bool = false
    @State private var draftHTTPPortText: String = "80"
    @State private var draftHTTPSPortText: String = "443"
    @State private var draftLuCIRedirectHTTPS: Bool = false
    @State private var draftLuCIHTTPPortText: String = "8080"
    @State private var draftLuCIHTTPSPortText: String = "8443"
    @State private var draftSSHEnabled: Bool = true
    @State private var draftSSHPortText: String = "22"
    @State private var draftSessionTimeoutMinutesText: String = "5"
    @State private var localAccessValidationError: String?

    // WAN Access Draft
    @State private var draftWANHTTPS: Bool = false
    @State private var draftWANPING: Bool = false
    @State private var draftWANSSH: Bool = false
    @State private var draftWANWhitelistEnabled: Bool = false
    @State private var draftWANWhitelist: [NetworkWANAccessWhitelistEntry] = []
    @State private var whitelistEditorContext: NetworkWhitelistEditorContext?

    private var reloadTrigger: NetworkReloadTrigger {
        NetworkReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var isTapS2sLocked: Bool {
        viewModel.isTapS2sActive
    }

    private var hasUnsavedLocalAccessChanges: Bool {
        let cfg = viewModel.localAccessConfig
        if draftRedirectHTTPS != cfg.redirectHTTPS
            || draftHTTPPortText.trimmingCharacters(in: .whitespacesAndNewlines) != String(cfg.httpPort)
            || draftHTTPSPortText.trimmingCharacters(in: .whitespacesAndNewlines) != String(cfg.httpsPort)
            || draftSSHEnabled != cfg.sshEnabled
            || draftSSHPortText.trimmingCharacters(in: .whitespacesAndNewlines) != String(cfg.sshPort)
            || draftSessionTimeoutMinutesText.trimmingCharacters(in: .whitespacesAndNewlines) != String(cfg.sessionTimeoutMinutes) {
            return true
        }
        if viewModel.luciStatus.isLuCIInstalled {
            if draftLuCIRedirectHTTPS != cfg.luciRedirectHTTPS
                || draftLuCIHTTPPortText.trimmingCharacters(in: .whitespacesAndNewlines) != String(cfg.luciHTTPPort)
                || draftLuCIHTTPSPortText.trimmingCharacters(in: .whitespacesAndNewlines) != String(cfg.luciHTTPSPort) {
                return true
            }
        }
        return false
    }

    private var hasUnsavedWANAccessChanges: Bool {
        guard !viewModel.isAgentMode else { return false }
        let cfg = viewModel.wanAccessConfig
        return draftWANHTTPS != cfg.enableHTTPS
            || draftWANPING != cfg.enablePING
            || draftWANSSH != cfg.enableSSH
            || draftWANWhitelistEnabled != cfg.enableWhitelist
            || draftWANWhitelist != cfg.whitelist
    }

    private var shouldWarnUnsavedChanges: Bool {
        viewModel.hasLoadedManagement
            && !viewModel.isSavingLocalAccess
            && !viewModel.isSavingWANAccess
            && (hasUnsavedLocalAccessChanges || hasUnsavedWANAccessChanges)
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingManagement && !viewModel.hasLoadedManagement,
            errorMessage: viewModel.hasLoadedManagement ? nil : viewModel.managementErrorMessage,
            retryAction: {
                await viewModel.loadManagementControlData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
            }
        ) {
            PageScrollContainer(maxWidth: .standard) {
                if let status = viewModel.systemStatus, !status.isRouterMode {
                    NetworkWarningBanner(
                        tone: .info,
                        title: "当前处于\(status.systemModeTitle)",
                        message: viewModel.isAgentMode
                            ? "管理员本地访问控制在 Mesh 节点模式下可用；远程访问 (WAN) 已自动隐藏。"
                            : "管理员访问控制可在当前网络模式下继续管理本地访问端口与远程访问权限。"
                    )
                }

                localAccessCard

                if !viewModel.isAgentMode {
                    remoteAccessCard
                }
            }
        }
        .navigationTitle("管理员访问")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if viewModel.isRefreshingManagement {
                    ProgressView()
                        .controlSize(.small)
                }
                Button {
                    Task {
                        await viewModel.loadManagementControlData(
                            systemInfo: appViewModel.systemInfo,
                            isBackgroundRefresh: viewModel.hasLoadedManagement
                        )
                        syncLocalAccessDraft()
                        syncWANAccessDraft()
                    }
                } label: {
                    Label("刷新", systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.isLoadingManagement || viewModel.isRefreshingManagement)
            }
        }
        .onAppear {
            if viewModel.hasLoadedManagement {
                syncLocalAccessDraft()
                syncWANAccessDraft()
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            syncLocalAccessDraft()
            syncWANAccessDraft()
            await viewModel.loadManagementControlData(
                systemInfo: appViewModel.systemInfo,
                isBackgroundRefresh: viewModel.hasLoadedManagement
            )
            syncLocalAccessDraft()
            syncWANAccessDraft()
        }
        .onChange(of: viewModel.localAccessConfig) { _, _ in
            syncLocalAccessDraft()
        }
        .onChange(of: viewModel.wanAccessConfig) { _, _ in
            syncWANAccessDraft()
        }
        .onChange(of: shouldWarnUnsavedChanges) { _, dirty in
            appViewModel.setUnsavedChanges(dirty, forPage: "管理员访问")
        }
        .onDisappear {
            appViewModel.setUnsavedChanges(false, forPage: "管理员访问")
        }
        .sheet(item: $whitelistEditorContext) { context in
            NetworkWANWhitelistEditorSheet(context: context) { entry, editingIndex in
                if let editingIndex, draftWANWhitelist.indices.contains(editingIndex) {
                    draftWANWhitelist[editingIndex] = entry
                } else {
                    draftWANWhitelist.append(entry)
                }
            }
        }
    }

    // MARK: - Local Access Card

    private var localAccessCard: some View {
        SectionCardView(
            title: "本地访问与管理端口",
            systemImage: "key.viewfinder",
            subtitle: "配置 Web 管理后台、LuCI（若已安装）及 SSH 端口、HTTPS 强制跳转与会话超时时间（5 个端口必须互不相同）。"
        ) {
            VStack(alignment: .leading, spacing: 14) {
                Toggle("强制将管理后台 HTTP 重定向至 HTTPS", isOn: $draftRedirectHTTPS)

                HStack(spacing: 16) {
                    portInputField(label: "管理后台 HTTP 端口", text: $draftHTTPPortText)
                    portInputField(label: "管理后台 HTTPS 端口", text: $draftHTTPSPortText)
                }

                if viewModel.luciStatus.isLuCIInstalled {
                    Divider()
                    Toggle("强制将 LuCI HTTP 重定向至 HTTPS", isOn: $draftLuCIRedirectHTTPS)
                    HStack(spacing: 16) {
                        portInputField(label: "LuCI HTTP 端口", text: $draftLuCIHTTPPortText)
                        portInputField(label: "LuCI HTTPS 端口", text: $draftLuCIHTTPSPortText)
                    }
                } else {
                    Text("未检测到已激活的 LuCI 套件 (status: \(viewModel.luciStatus.status))，已自动隐藏 LuCI 端口配置。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Divider()

                Toggle("启用本地 SSH 服务", isOn: $draftSSHEnabled)

                FlowLayout(spacing: 16) {
                    portInputField(label: "SSH 端口", text: $draftSSHPortText)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("登录会话超时 (1~180 分钟)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        HStack(spacing: 8) {
                            TextField("分钟", text: $draftSessionTimeoutMinutesText)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(.body, design: .monospaced))
                                .monospacedDigit()
                                .frame(minWidth: 80, maxWidth: 110)
                            Text("分钟")
                                .foregroundStyle(.secondary)
                            Menu("预设") {
                                ForEach(NetworkF210Validation.sessionTimeoutPresetsMinutes, id: \.self) { mins in
                                    Button("\(mins) 分钟") {
                                        draftSessionTimeoutMinutesText = String(mins)
                                    }
                                }
                            }
                        }
                    }
                }

                if let localAccessValidationError {
                    Text(localAccessValidationError)
                        .font(.callout)
                        .foregroundStyle(.red)
                }

                HStack {
                    Spacer()
                    SaveActionButton(
                        title: "应用本地访问设置",
                        savingTitle: "正在应用...",
                        isSaving: viewModel.isSavingLocalAccess
                    ) {
                        await submitLocalAccess()
                    }
                }
            }
        }
    }

    private func portInputField(label: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            TextField("1~65535", text: text)
                .textFieldStyle(.roundedBorder)
                .font(.system(.body, design: .monospaced))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Remote Access (WAN) Card

    private var remoteAccessCard: some View {
        SectionCardView(
            title: "远程访问 (WAN)",
            systemImage: "globe.badge.chevron.backward",
            subtitle: "控制从广域网 (WAN) 访问路由器的 PING、HTTPS 与 SSH 权限及来源 IP 白名单。"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                Toggle("允许通过 WAN 口 PING 路由器", isOn: $draftWANPING)
                Toggle("允许通过 WAN 口访问管理后台 (HTTPS)", isOn: $draftWANHTTPS)

                VStack(alignment: .leading, spacing: 4) {
                    Toggle("允许通过 WAN 口访问 SSH", isOn: $draftWANSSH)
                        .disabled(!viewModel.localAccessConfig.sshEnabled)
                    if !viewModel.localAccessConfig.sshEnabled {
                        Text("本地 SSH 服务当前已禁用，请先在上方“本地访问与管理端口”中启用并应用 SSH 后再开启 WAN SSH。")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }

                Divider()

                Toggle("启用远程访问 IP 白名单限制", isOn: $draftWANWhitelistEnabled)

                if draftWANWhitelistEnabled {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("允许的远程 IP 地址 (\(draftWANWhitelist.count))")
                                .font(.callout.weight(.medium))
                            Spacer()
                            Button {
                                whitelistEditorContext = .create
                            } label: {
                                Label("添加白名单 IP", systemImage: "plus")
                            }
                            .buttonStyle(.bordered)
                        }

                        if draftWANWhitelist.isEmpty {
                            EmptyInlineStateView(
                                title: "白名单为空",
                                systemImage: "checklist",
                                description: "点击右上角添加允许访问的 IPv4/IPv6 地址。"
                            )
                        } else {
                            VStack(spacing: 6) {
                                ForEach(Array(draftWANWhitelist.enumerated()), id: \.offset) { index, entry in
                                    HStack(spacing: 10) {
                                        Text(entry.ipaddr)
                                            .font(.callout.monospaced())
                                        if !entry.name.isEmpty {
                                            Text("(\(entry.name))")
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        Button("编辑") {
                                            whitelistEditorContext = .edit(index: index, entry: entry)
                                        }
                                        .buttonStyle(.bordered)
                                        Button(role: .destructive) {
                                            draftWANWhitelist.remove(at: index)
                                        } label: {
                                            Image(systemName: "trash")
                                        }
                                        .buttonStyle(.bordered)
                                        .accessibilityLabel("移除白名单条目")
                                    }
                                    .padding(8)
                                    .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
                                }
                            }
                        }
                    }
                }

                HStack {
                    Spacer()
                    SaveActionButton(
                        title: "应用远程访问设置",
                        savingTitle: "正在保存...",
                        isSaving: viewModel.isSavingWANAccess
                    ) {
                        let effectiveSSH = viewModel.localAccessConfig.sshEnabled ? draftWANSSH : false
                        let params = NetworkSetWANAccessParams(
                            enableHTTPS: draftWANHTTPS,
                            enablePING: draftWANPING,
                            enableSSH: effectiveSSH,
                            enableWhitelist: draftWANWhitelistEnabled,
                            whitelist: draftWANWhitelist
                        )
                        await viewModel.saveWANAccessConfig(params)
                    }
                }
            }
        }
    }

    // MARK: - Sync & Submit Helpers

    private func syncLocalAccessDraft() {
        let cfg = viewModel.localAccessConfig
        draftRedirectHTTPS = cfg.redirectHTTPS
        draftHTTPPortText = String(cfg.httpPort)
        draftHTTPSPortText = String(cfg.httpsPort)
        draftLuCIRedirectHTTPS = cfg.luciRedirectHTTPS
        draftLuCIHTTPPortText = String(cfg.luciHTTPPort)
        draftLuCIHTTPSPortText = String(cfg.luciHTTPSPort)
        draftSSHEnabled = cfg.sshEnabled
        draftSSHPortText = String(cfg.sshPort)
        draftSessionTimeoutMinutesText = String(cfg.sessionTimeoutMinutes)
        localAccessValidationError = nil
    }

    private func syncWANAccessDraft() {
        let cfg = viewModel.wanAccessConfig
        draftWANHTTPS = cfg.enableHTTPS
        draftWANPING = cfg.enablePING
        draftWANSSH = cfg.enableSSH
        draftWANWhitelistEnabled = cfg.enableWhitelist
        draftWANWhitelist = cfg.whitelist
    }

    private func submitLocalAccess() async {
        localAccessValidationError = nil
        guard let httpPort = Int(draftHTTPPortText.trimmingCharacters(in: .whitespacesAndNewlines)),
              let httpsPort = Int(draftHTTPSPortText.trimmingCharacters(in: .whitespacesAndNewlines)),
              let luciHTTPPort = Int(draftLuCIHTTPPortText.trimmingCharacters(in: .whitespacesAndNewlines)),
              let luciHTTPSPort = Int(draftLuCIHTTPSPortText.trimmingCharacters(in: .whitespacesAndNewlines)),
              let sshPort = Int(draftSSHPortText.trimmingCharacters(in: .whitespacesAndNewlines)),
              let timeoutMinutes = Int(draftSessionTimeoutMinutesText.trimmingCharacters(in: .whitespacesAndNewlines))
        else {
            localAccessValidationError = "所有端口和超时时间均须填写有效整数。"
            return
        }

        if let error = NetworkF210Validation.validateLocalAccessPorts(
            httpPort: httpPort,
            httpsPort: httpsPort,
            luciHTTPPort: luciHTTPPort,
            luciHTTPSPort: luciHTTPSPort,
            sshPort: sshPort,
            sessionTimeoutMinutes: timeoutMinutes,
            isLuCIInstalled: viewModel.luciStatus.isLuCIInstalled
        ) {
            localAccessValidationError = error
            return
        }

        let params = NetworkLocalAccessSetConfigParams(
            redirectHTTPS: draftRedirectHTTPS,
            httpPort: httpPort,
            httpsPort: httpsPort,
            luciRedirectHTTPS: draftLuCIRedirectHTTPS,
            luciHTTPPort: luciHTTPPort,
            luciHTTPSPort: luciHTTPSPort,
            sshPort: sshPort,
            sessionTimeout: timeoutMinutes * 60,
            sshEnabled: draftSSHEnabled
        )
        await viewModel.saveLocalAccessConfig(params)
    }
}

// MARK: - Whitelist Editor Sheet

private enum NetworkWhitelistEditorContext: Identifiable {
    case create
    case edit(index: Int, entry: NetworkWANAccessWhitelistEntry)

    var id: String {
        switch self {
        case .create: return "create"
        case .edit(let index, _): return "edit-\(index)"
        }
    }
}

private struct NetworkWANWhitelistEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    let context: NetworkWhitelistEditorContext
    let onSave: (NetworkWANAccessWhitelistEntry, Int?) -> Void

    @State private var ipaddr: String
    @State private var name: String
    @State private var validationError: String?

    init(
        context: NetworkWhitelistEditorContext,
        onSave: @escaping (NetworkWANAccessWhitelistEntry, Int?) -> Void
    ) {
        self.context = context
        self.onSave = onSave
        switch context {
        case .create:
            _ipaddr = State(initialValue: "")
            _name = State(initialValue: "")
        case .edit(_, let entry):
            _ipaddr = State(initialValue: entry.ipaddr)
            _name = State(initialValue: entry.name)
        }
    }

    private var editingIndex: Int? {
        if case .edit(let index, _) = context { return index }
        return nil
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(editingIndex == nil ? "添加白名单 IP" : "编辑白名单 IP")
                    .font(.headline)
                Spacer()
            }
            .padding()

            Divider()

            Form {
                TextField("IP 地址", text: $ipaddr, prompt: Text("IPv4 或 IPv6"))
                    .font(.system(.body, design: .monospaced))

                TextField("备注名称", text: $name, prompt: Text("可选，最多 64 字符"))

                if let validationError {
                    InlineBannerView(tone: .critical, title: "", message: validationError)
                }
            }
            .formStyle(.grouped)

            Divider()

            HStack {
                Spacer()
                Button("取消") { dismiss() }
                    .keyboardShortcut(.cancelAction)

                Button("确定") {
                    let trimmedIP = ipaddr.trimmingCharacters(in: .whitespacesAndNewlines)
                    let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    if let error = NetworkF210Validation.validateWANWhitelistEntry(ipaddr: trimmedIP, name: trimmedName) {
                        validationError = error
                        return
                    }
                    onSave(NetworkWANAccessWhitelistEntry(ipaddr: trimmedIP, name: trimmedName), editingIndex)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(minWidth: 440, idealWidth: 460, minHeight: 280, idealHeight: 300)
    }
}
