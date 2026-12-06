import SwiftUI

struct OpenPortsView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: NetworkF210ViewModel

    @State private var searchQuery: String = ""
    @State private var editorContext: NetworkOpenPortEditorContext?
    @State private var deletingRule: NetworkFirewallOpenPortRule?
    @State private var isConfirmingDeleteAll: Bool = false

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
            isLoading: viewModel.isLoadingOpenPorts && !viewModel.hasLoadedOpenPorts,
            errorMessage: viewModel.hasLoadedOpenPorts ? nil : viewModel.openPortsErrorMessage,
            retryAction: {
                await viewModel.loadOpenPortsData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
            }
        ) {
            PageScrollContainer(maxWidth: .wide) {
                if let status = viewModel.systemStatus {
                    if status.isTapS2sActive {
                        NetworkWarningBanner(
                            tone: .warning,
                            title: "已启用 TAP-S2S VPN 桥接模式",
                            message: "当前存在活跃的 TAP-S2S 隧道，路由器开放端口的相关修改已被路由器锁定 (错误码 20016008)。"
                        )
                    } else if !status.isRouterMode {
                        NetworkWarningBanner(
                            tone: .info,
                            title: "当前处于\(status.systemModeTitle)",
                            message: "路由器开放端口在当前网络模式下仍可管理。"
                        )
                    }
                }

                openPortsCard
            }
        }
        .navigationTitle("路由器开放端口")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if viewModel.isRefreshingOpenPorts {
                    ProgressView()
                        .controlSize(.small)
                }
                Button {
                    editorContext = .create
                } label: {
                    Label("添加开放端口", systemImage: "plus")
                }
                .disabled(isTapS2sLocked || viewModel.isSavingOpenPort)

                Button {
                    Task {
                        await viewModel.loadOpenPortsData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
                    }
                } label: {
                    Label("刷新", systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.isLoadingOpenPorts || viewModel.isRefreshingOpenPorts)
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            await viewModel.loadOpenPortsData(
                systemInfo: appViewModel.systemInfo,
                isBackgroundRefresh: viewModel.hasLoadedOpenPorts
            )
        }
        .sheet(item: $editorContext) { context in
            NetworkOpenPortEditorSheet(
                context: context,
                isLocked: isTapS2sLocked,
                viewModel: viewModel
            )
        }
        .alert("删除开放端口规则", isPresented: Binding(
            get: { deletingRule != nil },
            set: { if !$0 { deletingRule = nil } }
        )) {
            Button("取消", role: .cancel) { deletingRule = nil }
            Button("删除", role: .destructive) {
                if let rule = deletingRule {
                    deletingRule = nil
                    Task {
                        await viewModel.removeOpenPortRule(id: rule.id, removeAll: false)
                    }
                }
            }
        } message: {
            Text("确定要删除开放端口规则 \"\(deletingRule?.displayName ?? "")\" (端口 \(deletingRule?.destPort ?? "")) 吗？")
        }
        .alert("清空开放端口规则", isPresented: $isConfirmingDeleteAll) {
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

    // MARK: - Open Ports Card

    private var openPortsCard: some View {
        let trimmedQuery = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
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
                            TextField("搜索规则名称、端口或协议...", text: $searchQuery)
                                .textFieldStyle(.plain)
                            if !searchQuery.isEmpty {
                                Button {
                                    searchQuery = ""
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("清除搜索")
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
                            isConfirmingDeleteAll = true
                        } label: {
                            Label("全部删除", systemImage: "trash")
                        }
                        .buttonStyle(.bordered)
                        .disabled(isTapS2sLocked || viewModel.isSavingOpenPort)
                    }

                    Button {
                        editorContext = .create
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
                editorContext = .edit(rule)
            }
            .buttonStyle(.bordered)
            .disabled(isTapS2sLocked || viewModel.isSavingOpenPort)

            Button(role: .destructive) {
                deletingRule = rule
            } label: {
                Image(systemName: "trash")
            }
            .buttonStyle(.bordered)
            .accessibilityLabel("删除开放端口规则")
            .disabled(isTapS2sLocked || viewModel.isSavingOpenPort)
        }
        .padding(10)
        .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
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
