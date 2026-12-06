import SwiftUI

struct VPNDashboardView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: VPNViewModel

    @State private var showAddSheet = false
    @State private var editingTunnel: VPNDashboardTunnel?
    @State private var optionsTunnel: VPNDashboardTunnel?
    @State private var showPrioritySheet = false
    @State private var showLogSheet = false
    @State private var logModule = "wgclient"
    @State private var deletingTunnel: VPNDashboardTunnel?
    @State private var stoppingTunnel: VPNDashboardTunnel?
    @State private var showConfirmKillSwitch = false

    private var reloadTrigger: VPNReloadTrigger {
        VPNReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingDashboard && !viewModel.hasLoadedDashboard,
            errorMessage: viewModel.hasLoadedDashboard ? nil : viewModel.dashboardErrorMessage,
            loadingMessage: "正在加载 VPN 策略与连接...",
            retryAction: {
                await viewModel.loadDashboardData()
            }
        ) {
            PageScrollContainer(maxWidth: .wide, spacing: 18) {
                overviewCard
                tunnelsCard
                defaultFallbackCard
            }
        }
        .navigationTitle("策略与连接")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    showAddSheet = true
                } label: {
                    Label("添加策略隧道", systemImage: "plus")
                }
                .disabled(!viewModel.canAddTunnel)

                ToolbarRefreshControls(isRefreshing: viewModel.isRefreshingDashboard) {
                    await viewModel.loadDashboardData(isBackgroundRefresh: true)
                }
            }
        }
        .task(id: reloadTrigger) {
            guard appViewModel.connectionState.isConnected else {
                viewModel.stopDashboardPolling()
                return
            }
            await viewModel.loadDashboardData(isBackgroundRefresh: viewModel.hasLoadedDashboard)
            guard !Task.isCancelled else { return }
            viewModel.startDashboardPolling()
        }
        .onDisappear {
            viewModel.stopDashboardPolling()
        }
        .sheet(isPresented: $showAddSheet) {
            TunnelPolicyEditorSheet(
                viewModel: viewModel,
                tunnel: nil
            )
        }
        .sheet(item: $editingTunnel) { tunnel in
            TunnelPolicyEditorSheet(
                viewModel: viewModel,
                tunnel: tunnel
            )
        }
        .sheet(item: $optionsTunnel) { tunnel in
            TunnelOptionsSheet(
                viewModel: viewModel,
                tunnel: tunnel
            )
        }
        .sheet(isPresented: $showPrioritySheet) {
            TunnelPrioritySheet(viewModel: viewModel)
        }
        .sheet(isPresented: $showLogSheet) {
            VPNLogViewerSheet(
                title: "VPN 客户端运行日志",
                logModule: $logModule,
                availableModules: [("wgclient", "WireGuard 客户端"), ("ovpnclient", "OpenVPN 客户端")],
                logText: viewModel.systemLogText,
                isLoading: viewModel.isLoadingLog,
                toastManager: viewModel.toastManager,
                onRefresh: { module in
                    await viewModel.fetchSystemLog(module: module, lines: 20)
                }
            )
        }
        .confirmationDialog(
            "确认删除策略隧道？",
            isPresented: Binding(
                get: { deletingTunnel != nil },
                set: { if !$0 { deletingTunnel = nil } }
            ),
            titleVisibility: .visible,
            presenting: deletingTunnel
        ) { tunnel in
            Button("删除「\(tunnel.name)」", role: .destructive) {
                deletingTunnel = nil
                Task { await viewModel.removeTunnel(tunnel) }
            }
            Button("取消", role: .cancel) { deletingTunnel = nil }
        } message: { tunnel in
            Text("删除策略隧道「\(tunnel.name)」后，匹配的流量将回退到默认路由策略。")
        }
        .confirmationDialog(
            "确认停止 VPN 隧道？",
            isPresented: Binding(
                get: { stoppingTunnel != nil },
                set: { if !$0 { stoppingTunnel = nil } }
            ),
            titleVisibility: .visible,
            presenting: stoppingTunnel
        ) { tunnel in
            Button("停止「\(tunnel.name)」", role: .destructive) {
                stoppingTunnel = nil
                Task { await viewModel.stopTunnel(tunnelID: tunnel.tunnelID) }
            }
            Button("取消", role: .cancel) { stoppingTunnel = nil }
        } message: { tunnel in
            Text("停止策略隧道「\(tunnel.name)」将立即中断经由该隧道转发的客户端流量。")
        }
        .confirmationDialog(
            "确认启用全局拦截（Kill Switch）？",
            isPresented: $showConfirmKillSwitch,
            titleVisibility: .visible
        ) {
            Button("拦截非 VPN 流量", role: .destructive) {
                Task { await viewModel.setDefaultTunnelFallback(enabled: false) }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("开启后，未命中上方任何 VPN 策略隧道的网络流量将被全部丢弃，直连设备将无法访问互联网。")
        }
    }

    private var overviewCard: some View {
        SectionCardView(
            title: "VPN 全局状态",
            systemImage: "shield.lefthalf.filled",
            subtitle: "多隧道策略路由总览（最多支持 \(viewModel.tunnelResponse.maxTunnels) 条并发隧道）"
        ) {
            VStack(alignment: .leading, spacing: 10) {
                FlowLayout(spacing: 10, lineSpacing: 8) {
                    StatusBadgeView(
                        text: viewModel.tunnelResponse.globalEnabled ? "全局 VPN 已激活" : "当前无活跃策略隧道",
                        tone: viewModel.tunnelResponse.globalEnabled ? .positive : .neutral,
                        systemImage: viewModel.tunnelResponse.globalEnabled ? "checkmark.shield.fill" : "shield"
                    )
                    StatusBadgeView(
                        text: "隧道数 \(viewModel.tunnelResponse.tunnels.count)/\(viewModel.tunnelResponse.maxTunnels)",
                        tone: .accent
                    )
                }

                Divider()

                KeyValueRow(
                    label: "可用 WireGuard 配置分组",
                    value: "\(viewModel.allConfigs.wireguard.count) 组",
                    monospaced: true
                )
                KeyValueRow(
                    label: "可用 OpenVPN 配置分组",
                    value: "\(viewModel.allConfigs.openvpn.count) 组",
                    monospaced: true
                )
                KeyValueRow(
                    label: "可选源接口数量",
                    value: "\(viewModel.connectionMethods.connectionMethods.count) 个",
                    monospaced: true
                )
            }
        }
    }

    private var tunnelsCard: some View {
        SectionCardView(
            title: "策略隧道列表",
            systemImage: "point.3.connected.trianglepath.dotted",
            subtitle: "流量按隧道从上到下依次匹配；可使用右侧“优先级”调整顺序",
            headerAccessory: {
                HStack(spacing: 8) {
                    Button {
                        showPrioritySheet = true
                    } label: {
                        Label("优先级", systemImage: "arrow.up.arrow.down")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(viewModel.tunnelResponse.tunnels.count < 2)

                    Button {
                        showLogSheet = true
                        Task { await viewModel.fetchSystemLog(module: logModule, lines: 20) }
                    } label: {
                        Label("查看日志", systemImage: "doc.text.magnifyingglass")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help("查看 VPN 客户端运行日志")
                }
            }
        ) {
            if viewModel.tunnelResponse.tunnels.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("尚未配置任何 VPN 策略隧道。")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    HStack(spacing: 10) {
                        Button("创建策略隧道") {
                            showAddSheet = true
                        }
                        .buttonStyle(.borderedProminent)

                        Button("前往配置 WireGuard") {
                            appViewModel.requestNavigation(to: .wireGuardClient)
                        }
                        .buttonStyle(.bordered)

                        Button("前往配置 OpenVPN") {
                            appViewModel.requestNavigation(to: .openVPNClient)
                        }
                        .buttonStyle(.bordered)
                    }
                }
            } else {
                VStack(spacing: 12) {
                    ForEach(Array(viewModel.tunnelResponse.tunnels.enumerated()), id: \.element.id) { index, tunnel in
                        tunnelRow(tunnel, priorityIndex: index + 1)
                        if index < viewModel.tunnelResponse.tunnels.count - 1 {
                            Divider()
                        }
                    }
                }
            }
        }
    }

    private func tunnelRow(_ tunnel: VPNDashboardTunnel, priorityIndex: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 10) {
                Text("#\(priorityIndex)")
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Color.secondary.opacity(0.14), in: Capsule())

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        Text(tunnel.name)
                            .font(.headline)
                        StatusBadgeView(
                            text: tunnel.via.policyType.title,
                            tone: tunnel.via.policyType == .novpn ? .neutral : .accent
                        )
                        if tunnel.killswitch {
                            StatusBadgeView(text: "Kill Switch", tone: .warning)
                        }
                    }
                    Text("规则：\(describeFrom(tunnel.from))  →  \(describeTo(tunnel.to))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Toggle("启用", isOn: Binding(
                    get: { tunnel.enabled },
                    set: { newValue in
                        Task { await viewModel.toggleTunnel(tunnel, enabled: newValue) }
                    }
                ))
                .labelsHidden()
                .disabled(viewModel.isSavingTunnel || !tunnel.hasSelectedConfig)
            }

            if !tunnel.hasSelectedConfig {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Text("此隧道尚未绑定 WireGuard / OpenVPN 配置，请先编辑隧道或前往 VPN 客户端导入配置。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("前往客户端") {
                        appViewModel.requestNavigation(
                            to: tunnel.via.policyType == .openvpn ? .openVPNClient : .wireGuardClient
                        )
                    }
                    .font(.caption)
                    .buttonStyle(.bordered)
                }
                .padding(8)
                .background(Color.orange.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
            }

            HStack(spacing: 8) {
                Button("编辑规则") {
                    editingTunnel = tunnel
                }
                .buttonStyle(.bordered)

                Button("高级选项") {
                    optionsTunnel = tunnel
                }
                .buttonStyle(.bordered)

                if tunnel.enabled {
                    Button("停止连接") {
                        stoppingTunnel = tunnel
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isSavingTunnel)
                }

                Spacer()

                Button("删除", role: .destructive) {
                    deletingTunnel = tunnel
                }
                .buttonStyle(.bordered)
                .disabled(viewModel.isSavingTunnel)
            }
            .controlSize(.small)
        }
    }

    private var defaultFallbackCard: some View {
        let defaultTunnel = viewModel.tunnelResponse.defaultTunnels.first
        let allowFallback = defaultTunnel?.enabled ?? true
        return SectionCardView(
            title: "其他未匹配流量（默认兜底策略）",
            systemImage: "arrow.triangle.branch",
            subtitle: defaultTunnel?.name ?? "last sort default policy"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(allowFallback ? "允许使用非 VPN 网络（直连）" : "拦截所有非 VPN 流量（全局 Kill Switch）")
                            .font(.subheadline.weight(.medium))
                        Text(allowFallback
                             ? "未命中上方策略隧道的设备或目标将直接通过 WAN 出口访问。"
                             : "未命中上方策略隧道的所有流量将被丢弃，防止明文泄漏。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    StatusBadgeView(
                        text: defaultTunnel?.via.type ?? "novpn",
                        tone: allowFallback ? .positive : .warning
                    )
                }

                FlowLayout(spacing: 10, lineSpacing: 8) {
                    Button("允许非 VPN 流量") {
                        Task { await viewModel.setDefaultTunnelFallback(enabled: true) }
                    }
                    .buttonStyle(.bordered)
                    .disabled(allowFallback || viewModel.isSavingTunnel)

                    Button("拦截非 VPN 流量") {
                        showConfirmKillSwitch = true
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.orange)
                    .disabled(!allowFallback || viewModel.isSavingTunnel)

                    if viewModel.isSavingTunnel {
                        ProgressView().controlSize(.small)
                    }
                }
            }
        }
    }

    private func describeFrom(_ from: VPNDashboardPolicyFrom) -> String {
        switch from.policyType {
        case .default:
            return "所有客户端"
        case .interface:
            let list = from.interfaceList ?? []
            return list.isEmpty ? "接口（未选择）" : "接口：\(list.joined(separator: ", "))"
        case .mac:
            let count = from.macList?.count ?? 0
            return "指定 \(count) 台设备"
        case .excludeMAC:
            let count = from.macList?.count ?? 0
            return "排除 \(count) 台设备"
        }
    }

    private func describeTo(_ to: VPNDashboardPolicyTo) -> String {
        switch to.policyType {
        case .default:
            return "所有目标"
        case .domain:
            if to.manual == false {
                return "指定订阅域名"
            }
            return "指定域名/IP（\(to.domainListLen ?? 0) 条）"
        case .excludeDomain:
            if to.manual == false {
                return "排除订阅域名"
            }
            return "排除域名/IP（\(to.domainListLen ?? 0) 条）"
        }
    }
}

// MARK: - Policy Tunnel Editor Sheet

private struct TunnelPolicyEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var viewModel: VPNViewModel
    let tunnel: VPNDashboardTunnel?

    @State private var name: String
    @State private var viaType: VPNPolicyViaType
    @State private var selectedGroupID: Int?
    @State private var selectedConfigIDs: Set<Int>
    @State private var fromType: VPNPolicyFromType
    @State private var selectedInterfaces: Set<String>
    @State private var selectedMACs: Set<String>
    @State private var manualMACInput: String = ""
    @State private var clientSearchQuery: String = ""
    @State private var toType: VPNPolicyToType
    @State private var domainManual: Bool
    @State private var domainList: String
    @State private var domainURL: String

    init(viewModel: VPNViewModel, tunnel: VPNDashboardTunnel?) {
        self._viewModel = Bindable(viewModel)
        self.tunnel = tunnel

        if let tunnel {
            let initialVia = tunnel.via.policyType
            let groups: [VPNDashboardConfigGroupSummary]
            switch initialVia {
            case .wireguard: groups = viewModel.allConfigs.wireguard
            case .openvpn: groups = viewModel.allConfigs.openvpn
            case .novpn: groups = []
            }
            _name = State(initialValue: tunnel.name)
            _viaType = State(initialValue: initialVia)
            _selectedGroupID = State(initialValue: tunnel.via.configs.first?.groupID ?? groups.first?.groupID)
            _selectedConfigIDs = State(initialValue: Set(tunnel.via.configs.first?.idList ?? []))
            _fromType = State(initialValue: tunnel.from.policyType)
            _selectedInterfaces = State(initialValue: Set(tunnel.from.interfaceList ?? []))
            _selectedMACs = State(initialValue: Set(tunnel.from.macList ?? []))
            _toType = State(initialValue: tunnel.to.policyType)
            _domainManual = State(initialValue: tunnel.to.manual ?? true)
            _domainList = State(initialValue: tunnel.to.domainList ?? "")
            _domainURL = State(initialValue: tunnel.to.url ?? "")
        } else {
            let firstGroup = viewModel.allConfigs.wireguard.first
            _name = State(initialValue: "")
            _viaType = State(initialValue: .wireguard)
            _selectedGroupID = State(initialValue: firstGroup?.groupID)
            _selectedConfigIDs = State(initialValue: Set(firstGroup?.entries.prefix(1).map(\.entryID) ?? []))
            _fromType = State(initialValue: .default)
            _selectedInterfaces = State(initialValue: [])
            _selectedMACs = State(initialValue: [])
            _toType = State(initialValue: .default)
            _domainManual = State(initialValue: true)
            _domainList = State(initialValue: "")
            _domainURL = State(initialValue: "")
        }
    }

    private var availableGroups: [VPNDashboardConfigGroupSummary] {
        switch viaType {
        case .wireguard: return viewModel.allConfigs.wireguard
        case .openvpn: return viewModel.allConfigs.openvpn
        case .novpn: return []
        }
    }

    private var activeGroup: VPNDashboardConfigGroupSummary? {
        if let selectedGroupID, let match = availableGroups.first(where: { $0.groupID == selectedGroupID }) {
            return match
        }
        return availableGroups.first
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("基本信息") {
                    TextField("隧道名称（留空则自动生成）", text: $name)
                }

                Section("1. 出口链路 (Via)") {
                    Picker("VPN 类型", selection: $viaType) {
                        ForEach(VPNPolicyViaType.allCases) { item in
                            Text(localizedDisplayString(item.title)).tag(item)
                        }
                    }
                    .onChange(of: viaType) { _, _ in
                        selectedGroupID = availableGroups.first?.groupID
                        selectedConfigIDs = Set(availableGroups.first?.entries.prefix(1).map(\.entryID) ?? [])
                    }

                    if viaType != .novpn {
                        if availableGroups.isEmpty {
                            Text("当前没有可用的 \(viaType.title) 配置，请先在 VPN 客户端页面添加配置。")
                                .font(.caption)
                                .foregroundStyle(.orange)
                        } else {
                            Picker("配置分组", selection: Binding(
                                get: { activeGroup?.groupID ?? 0 },
                                set: { newGroupID in
                                    selectedGroupID = newGroupID
                                    let entries = availableGroups.first(where: { $0.groupID == newGroupID })?.entries ?? []
                                    selectedConfigIDs = Set(entries.prefix(1).map(\.entryID))
                                }
                            )) {
                                ForEach(availableGroups) { group in
                                    Text(group.groupName).tag(group.groupID)
                                }
                            }

                            if let entries = activeGroup?.entries, !entries.isEmpty {
                                ForEach(entries) { entry in
                                    Toggle(entry.name, isOn: Binding(
                                        get: { selectedConfigIDs.contains(entry.entryID) },
                                        set: { isOn in
                                            if isOn {
                                                selectedConfigIDs.insert(entry.entryID)
                                            } else {
                                                selectedConfigIDs.remove(entry.entryID)
                                            }
                                        }
                                    ))
                                }
                            } else {
                                Text("所选分组内暂无节点配置。")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                Section("2. 源设备匹配 (From)") {
                    Picker("匹配模式", selection: $fromType) {
                        ForEach(VPNPolicyFromType.allCases) { mode in
                            Text(localizedDisplayString(mode.title)).tag(mode)
                        }
                    }

                    if fromType == .interface {
                        let methods = viewModel.connectionMethods.connectionMethods
                        if methods.isEmpty {
                            Text("暂无可选接口。")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(methods, id: \.self) { method in
                                let label = viewModel.connectionMethods.connectionVLANInfos[method]?.name ?? method
                                Toggle("\(label) (\(method))", isOn: Binding(
                                    get: { selectedInterfaces.contains(method) },
                                    set: { isOn in
                                        if isOn { selectedInterfaces.insert(method) } else { selectedInterfaces.remove(method) }
                                    }
                                ))
                            }
                        }
                    } else if fromType == .mac || fromType == .excludeMAC {
                        Text(fromType == .excludeMAC
                             ? "选中的设备将不走此 VPN 策略（提交时统一编码为 mac_list）。"
                             : "仅选中的设备流量会走此 VPN 策略。")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        if !viewModel.availableClients.isEmpty {
                            TextField("筛选已有设备名称或 MAC...", text: $clientSearchQuery)
                        }

                        let cq = clientSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
                        let matchingClients = cq.isEmpty
                            ? viewModel.availableClients
                            : viewModel.availableClients.filter {
                                $0.displayName.localizedCaseInsensitiveContains(cq)
                                    || $0.mac.localizedCaseInsensitiveContains(cq)
                            }

                        ForEach(matchingClients) { client in
                            let normalized = VPNValidation.normalizeMAC(client.mac) ?? client.mac.uppercased()
                            Toggle("\(client.displayName) (\(normalized))", isOn: Binding(
                                get: { selectedMACs.contains(normalized) },
                                set: { isOn in
                                    if isOn { selectedMACs.insert(normalized) } else { selectedMACs.remove(normalized) }
                                }
                            ))
                        }

                        HStack {
                            TextField("手动添加 MAC（AA:BB:CC:DD:EE:FF）", text: $manualMACInput)
                                .font(.system(.body, design: .monospaced))
                            Button("添加") {
                                if let normalized = VPNValidation.normalizeMAC(manualMACInput) {
                                    selectedMACs.insert(normalized)
                                    manualMACInput = ""
                                } else {
                                    viewModel.toastManager.showError("MAC 地址格式无效。")
                                }
                            }
                            .buttonStyle(.bordered)
                            .disabled(VPNValidation.normalizeMAC(manualMACInput) == nil)
                        }

                        if !selectedMACs.isEmpty {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("已选 MAC (\(selectedMACs.count))，点击 × 移除")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                FlowLayout(spacing: 6, lineSpacing: 6) {
                                    ForEach(selectedMACs.sorted(), id: \.self) { mac in
                                        HStack(spacing: 4) {
                                            Text(mac)
                                                .font(.caption.monospaced())
                                            Button {
                                                selectedMACs.remove(mac)
                                            } label: {
                                                Image(systemName: "xmark.circle.fill")
                                                    .font(.caption2)
                                                    .foregroundStyle(.secondary)
                                            }
                                            .buttonStyle(.plain)
                                            .help("移除 \(mac)")
                                            .accessibilityLabel("移除 \(mac)")
                                        }
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(Color.secondary.opacity(0.12), in: Capsule())
                                    }
                                }
                            }
                        }
                    }
                }

                Section("3. 目标域名 / IP (To)") {
                    Picker("目标过滤", selection: $toType) {
                        ForEach(VPNPolicyToType.allCases) { mode in
                            Text(localizedDisplayString(mode.title)).tag(mode)
                        }
                    }

                    if toType != .default {
                        Picker("来源方式", selection: $domainManual) {
                            Text("手动输入").tag(true)
                            Text("在线规则 URL").tag(false)
                        }
                        .pickerStyle(.segmented)

                        if domainManual {
                            TextEditor(text: $domainList)
                                .font(.system(.body, design: .monospaced))
                                .frame(minHeight: 90)
                            Text("每行或以逗号分隔输入域名、IP 或 CIDR（如 google.com, 192.168.10.0/24）。")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            HStack {
                                TextField("规则 URL（https://...）", text: $domainURL)
                                    .font(.system(.body, design: .monospaced))
                                Button {
                                    Task { await viewModel.checkDomainOnline(url: domainURL) }
                                } label: {
                                    HStack(spacing: 6) {
                                        if viewModel.isCheckingDomain {
                                            ProgressView().controlSize(.small)
                                        }
                                        Text(viewModel.isCheckingDomain ? "检查中..." : "检查有效性")
                                    }
                                }
                                .disabled(viewModel.isCheckingDomain || domainURL.isEmpty)
                            }
                            if let check = viewModel.domainCheckResult {
                                Text("检查结果：有效 \(check.success) 条，失败 \(check.failed) 条")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(tunnel == nil ? "添加策略隧道" : "编辑策略隧道")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                        .keyboardShortcut(.cancelAction)
                }
                ToolbarItem(placement: .confirmationAction) {
                    SaveActionButton(
                        title: tunnel == nil ? "创建" : "保存",
                        isSaving: viewModel.isSavingTunnel
                    ) {
                        await submit()
                    }
                    .keyboardShortcut(.defaultAction)
                }
            }
        }
        .frame(minWidth: 560, minHeight: 540)
    }

    private func submit() async {
        let from = VPNDashboardPolicyFrom(
            type: fromType.rawValue,
            interfaceList: fromType == .interface ? Array(selectedInterfaces).sorted() : nil,
            macList: (fromType == .mac || fromType == .excludeMAC) ? Array(selectedMACs).sorted() : nil
        )
        let to = VPNDashboardPolicyTo(
            type: toType.rawValue,
            manual: toType == .default ? nil : domainManual,
            domainList: (toType != .default && domainManual) ? domainList : nil,
            url: (toType != .default && !domainManual) ? domainURL.trimmingCharacters(in: .whitespacesAndNewlines) : nil
        )
        let via: VPNDashboardPolicyVia
        if viaType == .novpn {
            via = VPNDashboardPolicyVia(type: "novpn", configs: [])
        } else {
            let groupID = activeGroup?.groupID ?? selectedGroupID ?? 0
            via = VPNDashboardPolicyVia(
                type: viaType.rawValue,
                configs: groupID > 0 && !selectedConfigIDs.isEmpty
                    ? [VPNDashboardPolicyViaConfigRef(groupID: groupID, idList: selectedConfigIDs.sorted())]
                    : []
            )
        }

        let success: Bool
        if let tunnel {
            success = await viewModel.updateTunnel(
                tunnelID: tunnel.tunnelID,
                name: name,
                currentName: tunnel.name,
                enabled: tunnel.enabled,
                from: from,
                to: to,
                via: via
            )
        } else {
            success = await viewModel.addTunnel(
                name: name,
                from: from,
                to: to,
                via: via,
                enabled: true
            )
        }
        if success {
            dismiss()
        }
    }
}

// MARK: - Options, Priority & Log Sheets

private struct TunnelOptionsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var viewModel: VPNViewModel
    let tunnel: VPNDashboardTunnel

    @State private var mtuText: String = ""
    @State private var localAccess: Bool = false
    @State private var masq: Bool = true
    @State private var servicePolicy: Bool = false
    @State private var killswitch: Bool = false

    private var mtuValidationError: String? {
        let trimmed = mtuText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        guard let val = Int(trimmed) else { return "MTU 必须为整数。" }
        if val != 0 && !(68...65535).contains(val) {
            return "MTU 必须为 0（自动）或 68–65535。"
        }
        return nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("隧道高级选项 — \(tunnel.name)") {
                    TextField("MTU（留空或 0 表示自动，范围 68–65535）", text: $mtuText)
                        .monospacedDigit()
                    if let mtuValidationError {
                        Text(mtuValidationError)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                    Toggle("Kill Switch（断线阻断非 VPN 流量）", isOn: $killswitch)
                    Toggle("IP 伪装 (Masquerading)", isOn: $masq)
                    Toggle("允许访问路由器本地网络", isOn: $localAccess)
                    Toggle("路由服务策略 (Service Policy)", isOn: $servicePolicy)
                }
            }
            .formStyle(.grouped)
            .navigationTitle("隧道高级选项")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                        .keyboardShortcut(.cancelAction)
                }
                ToolbarItem(placement: .confirmationAction) {
                    SaveActionButton(
                        isSaving: viewModel.isSavingTunnel,
                        isDisabled: mtuValidationError != nil
                    ) {
                        let mtuResult = VPNValidation.parseIntField(mtuText, defaultValue: 0, fieldName: "MTU")
                        if let err = mtuResult.error {
                            viewModel.toastManager.showError(err)
                            return
                        }
                        let ok = await viewModel.saveTunnelOptions(
                            tunnelID: tunnel.tunnelID,
                            mtu: mtuResult.value,
                            localAccess: localAccess,
                            masq: masq,
                            servicePolicy: servicePolicy,
                            killswitch: killswitch
                        )
                        if ok { dismiss() }
                    }
                    .keyboardShortcut(.defaultAction)
                }
            }
        }
        .frame(minWidth: 440, minHeight: 320)
        .onAppear {
            if let mtu = tunnel.options?.mtu, mtu > 0 {
                mtuText = String(mtu)
            }
            localAccess = tunnel.options?.localAccess ?? false
            masq = tunnel.options?.masq ?? true
            servicePolicy = tunnel.options?.servicePolicy ?? false
            killswitch = tunnel.killswitch
        }
    }
}

private struct TunnelPrioritySheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var viewModel: VPNViewModel
    @State private var ordered: [VPNDashboardTunnel] = []

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 0) {
                Text("拖拽行或使用右侧箭头按钮调整隧道匹配优先级，越靠前优先级越高。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                Divider()
                List {
                    ForEach(Array(ordered.enumerated()), id: \.element.id) { index, item in
                        HStack {
                            Image(systemName: "line.3.horizontal")
                                .foregroundStyle(.secondary)
                            Text("#\(index + 1)")
                                .font(.caption.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                            VStack(alignment: .leading) {
                                Text(item.name).font(.headline)
                                Text(item.via.policyType.title)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if let cfgID = item.cfgID {
                                Text(cfgID)
                                    .font(.caption.monospaced())
                                    .foregroundStyle(.secondary)
                            }
                            Button {
                                ordered.swapAt(index, index - 1)
                            } label: {
                                Image(systemName: "arrow.up")
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(index == 0)
                            .help("上移")
                            .accessibilityLabel("上移隧道优先级")

                            Button {
                                ordered.swapAt(index, index + 1)
                            } label: {
                                Image(systemName: "arrow.down")
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(index == ordered.count - 1)
                            .help("下移")
                            .accessibilityLabel("下移隧道优先级")
                        }
                    }
                    .onMove { fromOffsets, toOffset in
                        ordered.move(fromOffsets: fromOffsets, toOffset: toOffset)
                    }
                }
            }
            .navigationTitle("调整策略优先级")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                        .keyboardShortcut(.cancelAction)
                }
                ToolbarItem(placement: .confirmationAction) {
                    SaveActionButton(isSaving: viewModel.isSavingTunnel) {
                        let ok = await viewModel.reorderTunnels(ordered)
                        if ok { dismiss() }
                    }
                    .keyboardShortcut(.defaultAction)
                }
            }
        }
        .frame(minWidth: 460, minHeight: 380)
        .onAppear {
            ordered = viewModel.tunnelResponse.tunnels
        }
    }
}

struct VPNLogViewerSheet: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    @Binding var logModule: String
    let availableModules: [(String, String)]
    let logText: String
    let isLoading: Bool
    var toastManager: ToastManager? = nil
    let onRefresh: @MainActor (String) async -> Void

    @State private var filterText = ""

    private var displayedLogText: String {
        let q = filterText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return logText }
        return logText
            .components(separatedBy: .newlines)
            .filter { $0.localizedCaseInsensitiveContains(q) }
            .joined(separator: "\n")
    }

    var body: some View {
        let filteredLog = displayedLogText

        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    if availableModules.count > 1 {
                        Picker("日志模块", selection: $logModule) {
                            ForEach(availableModules, id: \.0) { mod in
                                Text(mod.1).tag(mod.0)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(maxWidth: 320)
                        .onChange(of: logModule) { _, newValue in
                            Task { await onRefresh(newValue) }
                        }
                    }

                    TextField("过滤日志关键字...", text: $filterText)
                        .textFieldStyle(.roundedBorder)

                    CopyIconButton(
                        text: filteredLog,
                        help: "复制当前日志",
                        toastManager: toastManager
                    )
                }

                if isLoading {
                    ProgressView("正在读取日志...")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if filteredLog.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    ContentUnavailableView(
                        filterText.isEmpty ? "暂无日志" : "未找到匹配的日志行",
                        systemImage: "doc.text"
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    LogTextView(text: filteredLog, wrapLines: true, scrollToBottomOnChange: false)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(Color.primary.opacity(0.1), lineWidth: 1)
                        )
                }
            }
            .padding(16)
            .navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                        .keyboardShortcut(.cancelAction)
                }
                ToolbarItem(placement: .primaryAction) {
                    ToolbarRefreshControls(isRefreshing: isLoading) {
                        await onRefresh(logModule)
                    }
                }
            }
        }
        .frame(minWidth: 560, minHeight: 420)
    }
}
