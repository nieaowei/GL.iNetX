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
    @State private var openPortSearchQuery: String = ""

    // Open Ports Draft
    @State private var openPortEditorContext: NetworkOpenPortEditorContext?
    @State private var deletingOpenPortRule: NetworkFirewallOpenPortRule?
    @State private var isConfirmingDeleteAllOpenPorts: Bool = false

    private var reloadTrigger: NetworkReloadTrigger {
        NetworkReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var isTapS2sLocked: Bool {
        viewModel.isTapS2sActive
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
                            ? "管理员本地访问控制与路由器开放端口在 Mesh 节点模式下可用；远程访问 (WAN) 已自动隐藏。"
                            : "管理员访问控制可在当前网络模式下继续管理本地访问端口与远程访问权限。"
                    )
                }

                localAccessCard

                if !viewModel.isAgentMode {
                    remoteAccessCard
                }

                openPortsCard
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
                        await viewModel.loadManagementControlData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
                    }
                } label: {
                    Label("刷新", systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.isLoadingManagement || viewModel.isRefreshingManagement)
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
        .sheet(item: $whitelistEditorContext) { context in
            NetworkWANWhitelistEditorSheet(context: context) { entry, editingIndex in
                if let editingIndex, draftWANWhitelist.indices.contains(editingIndex) {
                    draftWANWhitelist[editingIndex] = entry
                } else {
                    draftWANWhitelist.append(entry)
                }
            }
        }
        .sheet(item: $openPortEditorContext) { context in
            NetworkOpenPortEditorSheet(
                context: context,
                isLocked: isTapS2sLocked,
                viewModel: viewModel
            )
        }
        .alert("删除开放端口规则", isPresented: Binding(
            get: { deletingOpenPortRule != nil },
            set: { if !$0 { deletingOpenPortRule = nil } }
        )) {
            Button("取消", role: .cancel) { deletingOpenPortRule = nil }
            Button("删除", role: .destructive) {
                if let rule = deletingOpenPortRule {
                    deletingOpenPortRule = nil
                    Task {
                        await viewModel.removeOpenPortRule(id: rule.id, removeAll: false)
                    }
                }
            }
        } message: {
            Text("确定要删除开放端口规则 \"\(deletingOpenPortRule?.displayName ?? "")\" (端口 \(deletingOpenPortRule?.destPort ?? "")) 吗？")
        }
        .alert("清空开放端口规则", isPresented: $isConfirmingDeleteAllOpenPorts) {
            Button("取消", role: .cancel) {}
            Button("全部清空", role: .destructive) {
                Task {
                    await viewModel.removeOpenPortRule(id: nil, removeAll: true)
                }
            }
        } message: {
            Text("确定要删除所有可移除的开放端口规则吗？")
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

    // MARK: - Open Ports Card

    private var openPortsCard: some View {
        let trimmedQuery = openPortSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filteredRules: [NetworkFirewallOpenPortRule] = if trimmedQuery.isEmpty {
            viewModel.openPortRules
        } else {
            viewModel.openPortRules.filter { rule in
                rule.displayName.lowercased().contains(trimmedQuery)
                    || rule.destPort.lowercased().contains(trimmedQuery)
                    || rule.proto.lowercased().contains(trimmedQuery)
                    || rule.src.lowercased().contains(trimmedQuery)
            }
        }

        return SectionCardView(
            title: "路由器开放端口",
            systemImage: "network.badge.shield.half.filled",
            subtitle: "管理在路由器本机 WAN 防火墙上开放的入站服务端口（系统内置规则由路由器功能自动维护）。"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    if !viewModel.openPortRules.isEmpty {
                        HStack(spacing: 6) {
                            Image(systemName: "magnifyingglass")
                                .foregroundStyle(.secondary)
                            TextField("搜索规则名称、端口或协议...", text: $openPortSearchQuery)
                                .textFieldStyle(.plain)
                            if !openPortSearchQuery.isEmpty {
                                Button {
                                    openPortSearchQuery = ""
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                    }

                    Text("共 \(viewModel.openPortRules.count) 条开放端口规则")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                    Spacer()

                    if !viewModel.openPortRules.isEmpty {
                        Button(role: .destructive) {
                            isConfirmingDeleteAllOpenPorts = true
                        } label: {
                            Label("全部删除", systemImage: "trash")
                        }
                        .buttonStyle(.bordered)
                        .disabled(isTapS2sLocked || viewModel.isSavingOpenPort)
                    }

                    Button {
                        openPortEditorContext = .create
                    } label: {
                        Label("添加开放端口", systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isTapS2sLocked || viewModel.isSavingOpenPort)
                }

                Divider()

                if viewModel.openPortRules.isEmpty {
                    EmptyInlineStateView(
                        title: "当前没有开放的路由器端口规则",
                        systemImage: "network.badge.shield.half.filled",
                        description: "点击右上角“添加开放端口”创建规则。"
                    )
                } else if filteredRules.isEmpty {
                    EmptyInlineStateView(
                        title: "未找到匹配的开放端口规则",
                        systemImage: "magnifyingglass",
                        description: "请尝试调整搜索关键词。"
                    )
                } else {
                    LazyVStack(spacing: 8) {
                        ForEach(filteredRules) { rule in
                            openPortRow(rule)
                        }
                    }
                }
            }
        }
    }

    private func openPortRow(_ rule: NetworkFirewallOpenPortRule) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                FlowLayout(spacing: 6) {
                    Text(rule.displayName)
                        .font(.headline)
                    if rule.isSystemRule {
                        StatusBadgeView(text: "系统规则", tone: .warning)
                    }
                    StatusBadgeView(text: protocolLabel(rule.proto), tone: .accent)
                    StatusBadgeView(
                        text: rule.enabled ? "已启用" : "已禁用",
                        tone: rule.enabled ? .positive : .neutral
                    )
                }

                Text("区域：\(NetworkF210Validation.zoneDisplayTitle(rule.src)) · 端口：\(rule.destPort) · 动作：\(rule.target)")
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Toggle("", isOn: Binding(
                get: { rule.enabled },
                set: { newEnabled in
                    let params = NetworkFirewallSetOpenPortParams(
                        id: rule.id,
                        name: rule.name ?? "",
                        src: rule.src,
                        proto: rule.proto,
                        destPort: rule.destPort,
                        target: rule.target,
                        enabled: newEnabled
                    )
                    Task {
                        await viewModel.setOpenPortRule(params)
                    }
                }
            ))
            .labelsHidden()
            .disabled(isTapS2sLocked || viewModel.isSavingOpenPort)

            Button("编辑") {
                openPortEditorContext = .edit(rule)
            }
            .buttonStyle(.bordered)
            .disabled(isTapS2sLocked || viewModel.isSavingOpenPort)

            Button(role: .destructive) {
                deletingOpenPortRule = rule
            } label: {
                Image(systemName: "trash")
            }
            .buttonStyle(.bordered)
            .disabled(isTapS2sLocked || viewModel.isSavingOpenPort)
        }
        .padding(10)
        .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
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

    private func protocolLabel(_ proto: String) -> String {
        switch proto.lowercased() {
        case "tcp udp": return "TCP + UDP"
        case "tcp": return "TCP"
        case "udp": return "UDP"
        default: return proto.uppercased()
        }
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

// MARK: - Open Port Editor Sheet

private enum NetworkOpenPortEditorContext: Identifiable {
    case create
    case edit(NetworkFirewallOpenPortRule)

    var id: String {
        switch self {
        case .create: return "create"
        case .edit(let rule): return "edit-\(rule.id.stringValue)"
        }
    }
}

private struct NetworkOpenPortEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    let context: NetworkOpenPortEditorContext
    let isLocked: Bool
    @Bindable var viewModel: NetworkF210ViewModel

    @State private var name: String
    @State private var proto: String
    @State private var destPort: String
    @State private var enabled: Bool
    @State private var validationError: String?

    init(
        context: NetworkOpenPortEditorContext,
        isLocked: Bool,
        viewModel: NetworkF210ViewModel
    ) {
        self.context = context
        self.isLocked = isLocked
        self.viewModel = viewModel

        switch context {
        case .create:
            _name = State(initialValue: "")
            _proto = State(initialValue: "tcp udp")
            _destPort = State(initialValue: "")
            _enabled = State(initialValue: true)
        case .edit(let rule):
            _name = State(initialValue: rule.name ?? "")
            _proto = State(initialValue: rule.proto.isEmpty ? "tcp udp" : rule.proto)
            _destPort = State(initialValue: rule.destPort)
            _enabled = State(initialValue: rule.enabled)
        }
    }

    private var isEditing: Bool {
        if case .edit = context { return true }
        return false
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(isEditing ? "编辑开放端口规则" : "添加开放端口规则")
                    .font(.headline)
                Spacer()
            }
            .padding()

            Divider()

            Form {
                TextField("规则名称", text: $name, prompt: Text("必填，不能为 DMZ，最多 32 字符"))
                    .disabled(isLocked)

                Picker("协议", selection: $proto) {
                    Text("TCP + UDP").tag("tcp udp")
                    Text("TCP").tag("tcp")
                    Text("UDP").tag("udp")
                }
                .disabled(isLocked)

                TextField("开放端口号", text: $destPort, prompt: Text("1 ~ 65535"))
                    .font(.system(.body, design: .monospaced))
                    .monospacedDigit()
                    .disabled(isLocked)

                Toggle("启用此规则", isOn: $enabled)
                    .disabled(isLocked)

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

                SaveActionButton(
                    title: isEditing ? "保存修改" : "添加端口",
                    savingTitle: "正在提交...",
                    isSaving: viewModel.isSavingOpenPort,
                    isDisabled: isLocked
                ) {
                    await submit()
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(minWidth: 460, idealWidth: 480, minHeight: 340, idealHeight: 360)
    }

    private func submit() async {
        validationError = nil
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPort = destPort.trimmingCharacters(in: .whitespacesAndNewlines)

        if let error = NetworkF210Validation.validateOpenPortDraft(name: trimmedName, destPort: trimmedPort) {
            validationError = error
            return
        }

        let success: Bool
        switch context {
        case .create:
            let params = NetworkFirewallAddOpenPortParams(
                name: trimmedName,
                src: "wan",
                proto: proto,
                destPort: trimmedPort,
                target: "ACCEPT",
                enabled: enabled
            )
            success = await viewModel.addOpenPortRule(params)
        case .edit(let rule):
            let params = NetworkFirewallSetOpenPortParams(
                id: rule.id,
                name: trimmedName,
                src: rule.src.isEmpty ? "wan" : rule.src,
                proto: proto,
                destPort: trimmedPort,
                target: rule.target.isEmpty ? "ACCEPT" : rule.target,
                enabled: enabled
            )
            success = await viewModel.setOpenPortRule(params)
        }

        if success {
            dismiss()
        }
    }
}
