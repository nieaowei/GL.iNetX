import SwiftUI

struct FirewallView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: NetworkF210ViewModel

    @State private var draftDMZEnabled: Bool = false
    @State private var draftDMZIP: String = ""
    @State private var draftDMZPriority: Bool = true
    @State private var dmzValidationError: String?

    @State private var editorContext: NetworkPortForwardEditorContext?
    @State private var deletingRule: NetworkFirewallPortForwardItem?
    @State private var isConfirmingDeleteAll: Bool = false

    @State private var isReordering: Bool = false
    @State private var draftOrderList: [NetworkFirewallPortForwardItem] = []
    @State private var searchQuery: String = ""

    private var reloadTrigger: NetworkReloadTrigger {
        NetworkReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var isOperationLocked: Bool {
        !viewModel.isRouterMode || viewModel.isTapS2sActive
    }

    private var mergedIPOptions: [(ip: String, label: String)] {
        var seen: Set<String> = []
        var result: [(ip: String, label: String)] = []
        for entry in viewModel.arpEntries where !entry.ip.isEmpty {
            if seen.insert(entry.ip).inserted {
                result.append((entry.ip, entry.displayLabel))
            }
        }
        for client in viewModel.availableClients where !client.ip.isEmpty {
            if seen.insert(client.ip).inserted {
                result.append((client.ip, "\(client.ip) · \(client.displayName) (\(client.normalizedMAC))"))
            }
        }
        return result
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingFirewall && !viewModel.hasLoadedFirewall,
            errorMessage: viewModel.hasLoadedFirewall ? nil : viewModel.firewallErrorMessage,
            retryAction: {
                await viewModel.loadFirewallData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
            }
        ) {
            PageScrollContainer(maxWidth: .wide) {
                NetworkNonRouterModeBanner(
                    systemStatus: viewModel.systemStatus,
                    featureName: "端口转发与 DMZ"
                )

                dmzCard
                portForwardSection
            }
        }
        .navigationTitle("端口转发与 DMZ")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if viewModel.isRefreshingFirewall {
                    ProgressView()
                        .controlSize(.small)
                }
                Button {
                    editorContext = .create
                } label: {
                    Label("添加端口转发", systemImage: "plus")
                }
                .disabled(isOperationLocked || isReordering || viewModel.isSavingPortForward)

                Button {
                    Task {
                        await viewModel.loadFirewallData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
                    }
                } label: {
                    Label("刷新", systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.isLoadingFirewall || viewModel.isRefreshingFirewall)
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            syncDMZDraft()
            await viewModel.loadFirewallData(
                systemInfo: appViewModel.systemInfo,
                isBackgroundRefresh: viewModel.hasLoadedFirewall
            )
            syncDMZDraft()
        }
        .onChange(of: viewModel.dmzConfig) { _, _ in
            syncDMZDraft()
        }
        .onChange(of: viewModel.portForwardList) { _, newList in
            if !isReordering {
                draftOrderList = newList
            }
        }
        .sheet(item: $editorContext) { context in
            NetworkPortForwardEditorSheet(
                context: context,
                zones: viewModel.firewallZones,
                ipOptions: mergedIPOptions,
                isLocked: isOperationLocked,
                viewModel: viewModel
            )
        }
        .alert("删除端口转发规则", isPresented: Binding(
            get: { deletingRule != nil },
            set: { if !$0 { deletingRule = nil } }
        )) {
            Button("取消", role: .cancel) { deletingRule = nil }
            Button("删除", role: .destructive) {
                if let rule = deletingRule {
                    deletingRule = nil
                    Task {
                        await viewModel.removePortForward(id: rule.id, removeAll: false)
                    }
                }
            }
        } message: {
            Text("确定要删除端口转发规则 \"\(deletingRule?.displayName ?? "")\" 吗？")
        }
        .alert("清空所有端口转发规则", isPresented: $isConfirmingDeleteAll) {
            Button("取消", role: .cancel) {}
            Button("全部清空", role: .destructive) {
                Task {
                    await viewModel.removePortForward(id: nil, removeAll: true)
                }
            }
        } message: {
            Text("确定要删除全部 \(viewModel.portForwardList.count) 条端口转发规则吗？此操作不可撤销。")
        }
    }

    // MARK: - DMZ Card

    private var dmzCard: some View {
        SectionCardView(
            title: "DMZ 主机",
            systemImage: "shield.lefthalf.filled",
            subtitle: "将指定局域网主机完全暴露至公网（未匹配到端口转发规则的入站流量将直接转发到该主机）。",
            showsContent: draftDMZEnabled,
            headerAccessory: {
                HStack(spacing: 8) {
                    if viewModel.isSavingDMZ {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Toggle(
                        "启用 DMZ",
                        isOn: Binding(
                            get: { draftDMZEnabled },
                            set: { newValue in
                                draftDMZEnabled = newValue
                                if !newValue {
                                    dmzValidationError = nil
                                    if viewModel.dmzConfig.enabled {
                                        Task {
                                            let ok = await viewModel.saveDMZ(
                                                enabled: false,
                                                destIP: draftDMZIP,
                                                priority: draftDMZPriority
                                            )
                                            if !ok {
                                                syncDMZDraft()
                                            }
                                        }
                                    }
                                }
                            }
                        )
                    )
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .disabled(isOperationLocked)
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 12) {
                if draftDMZEnabled {
                    HStack(spacing: 10) {
                        TextField("DMZ 主机 IPv4 地址 (例如 192.168.8.50)", text: $draftDMZIP)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(.body, design: .monospaced))
                            .disabled(isOperationLocked)

                        if !mergedIPOptions.isEmpty {
                            Menu("选择设备 IP") {
                                ForEach(mergedIPOptions, id: \.ip) { option in
                                    Button(option.label) {
                                        draftDMZIP = option.ip
                                    }
                                }
                            }
                            .disabled(isOperationLocked)
                        }
                    }

                    Toggle("DMZ 规则优先级高于端口转发规则", isOn: $draftDMZPriority)
                        .disabled(isOperationLocked)
                    Text(draftDMZPriority
                         ? "当前配置：优先匹配 DMZ 转发，再匹配下方端口转发规则。"
                         : "当前配置：优先匹配端口转发规则，未命中时再转发至 DMZ 主机。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if let dmzValidationError {
                    InlineBannerView(tone: .critical, title: "", message: dmzValidationError)
                }

                HStack {
                    Spacer()
                    SaveActionButton(
                        title: "应用 DMZ 设置",
                        savingTitle: "正在保存...",
                        isSaving: viewModel.isSavingDMZ,
                        isDisabled: isOperationLocked
                    ) {
                        dmzValidationError = NetworkF210Validation.validateDMZ(
                            enabled: draftDMZEnabled,
                            destIP: draftDMZIP,
                            lanIP: viewModel.lanIP
                        )
                        guard dmzValidationError == nil else { return }
                        await viewModel.saveDMZ(
                            enabled: draftDMZEnabled,
                            destIP: draftDMZIP,
                            priority: draftDMZPriority
                        )
                    }
                }
            }
        }
    }

    // MARK: - Port Forwarding Section

    private var portForwardSection: some View {
        let trimmedQuery = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let baseRules = isReordering ? draftOrderList : viewModel.portForwardList
        let displayedRules: [NetworkFirewallPortForwardItem] = if isReordering || trimmedQuery.isEmpty {
            baseRules
        } else {
            baseRules.filter { rule in
                rule.displayName.lowercased().contains(trimmedQuery)
                    || rule.destIP.lowercased().contains(trimmedQuery)
                    || rule.srcDport.lowercased().contains(trimmedQuery)
                    || rule.destPort.lowercased().contains(trimmedQuery)
                    || rule.proto.lowercased().contains(trimmedQuery)
            }
        }

        return SectionCardView(
            title: "端口转发规则",
            systemImage: "arrow.triangle.branch",
            subtitle: "将 WAN / VPN 等外部区域的端口流量转发到内网指定主机和端口（单次端口范围跨度不超过 99）。"
        ) {
            HStack(spacing: 8) {
                if isReordering {
                    Button("取消排序") {
                        isReordering = false
                        draftOrderList = viewModel.portForwardList
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(viewModel.isSavingPortForward)

                    SaveActionButton(
                        title: "应用优先级",
                        savingTitle: "正在保存...",
                        isSaving: viewModel.isSavingPortForward
                    ) {
                        let ids = draftOrderList.map(\.id)
                        if await viewModel.orderPortForwards(idList: ids) {
                            isReordering = false
                        }
                    }
                } else {
                    if viewModel.portForwardList.count > 1 {
                        Button {
                            searchQuery = ""
                            draftOrderList = viewModel.portForwardList
                            isReordering = true
                        } label: {
                            Label("调整优先级", systemImage: "arrow.up.arrow.down")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(isOperationLocked || viewModel.isSavingPortForward)
                    }

                    if !viewModel.portForwardList.isEmpty {
                        Button(role: .destructive) {
                            isConfirmingDeleteAll = true
                        } label: {
                            Label("清空", systemImage: "trash")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(isOperationLocked || viewModel.isSavingPortForward)
                    }
                }
            }
        } content: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    if !isReordering && !viewModel.portForwardList.isEmpty {
                        HStack(spacing: 6) {
                            Image(systemName: "magnifyingglass")
                                .foregroundStyle(.secondary)
                            TextField("搜索规则名称、端口或内部 IP...", text: $searchQuery)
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

                    Text("共 \(viewModel.portForwardList.count) 条规则")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()

                    Spacer()
                }

                Divider()

                if viewModel.portForwardList.isEmpty {
                    EmptyInlineStateView(
                        title: "暂无端口转发规则",
                        systemImage: "arrow.triangle.branch",
                        description: "点击右上角工具栏“添加端口转发”创建规则。"
                    )
                } else if displayedRules.isEmpty {
                    EmptyInlineStateView(
                        title: "未找到匹配的规则",
                        systemImage: "magnifyingglass",
                        description: "请尝试调整搜索关键词。"
                    )
                } else {
                    LazyVStack(spacing: 8) {
                        ForEach(Array(displayedRules.enumerated()), id: \.element.id) { index, rule in
                            portForwardRow(rule: rule, index: index, total: displayedRules.count)
                        }
                    }
                }
            }
        }
    }

    private func portForwardRow(rule: NetworkFirewallPortForwardItem, index: Int, total: Int) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Text("#\(index + 1)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 28, alignment: .leading)

            VStack(alignment: .leading, spacing: 4) {
                FlowLayout(spacing: 6) {
                    Text(rule.displayName)
                        .font(.headline)
                    StatusBadgeView(text: protocolLabel(rule.proto), tone: .accent)
                    StatusBadgeView(
                        text: rule.enabled ? "已启用" : "已禁用",
                        tone: rule.enabled ? .positive : .neutral
                    )
                }

                Text("\(NetworkF210Validation.zoneDisplayTitle(rule.src)) : \(rule.srcDport)  →  \(NetworkF210Validation.zoneDisplayTitle(rule.dest)) \(rule.destIP):\(rule.destPort)")
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if isReordering {
                Button {
                    guard index > 0 else { return }
                    draftOrderList.swapAt(index, index - 1)
                } label: {
                    Image(systemName: "arrow.up")
                }
                .buttonStyle(.bordered)
                .accessibilityLabel("上移转发规则")
                .disabled(index == 0 || viewModel.isSavingPortForward)

                Button {
                    guard index + 1 < total else { return }
                    draftOrderList.swapAt(index, index + 1)
                } label: {
                    Image(systemName: "arrow.down")
                }
                .buttonStyle(.bordered)
                .accessibilityLabel("下移转发规则")
                .disabled(index + 1 >= total || viewModel.isSavingPortForward)
            } else {
                Toggle("", isOn: Binding(
                    get: { rule.enabled },
                    set: { newEnabled in
                        let params = NetworkFirewallSetPortForwardParams(
                            id: rule.id,
                            name: rule.name ?? "",
                            proto: rule.proto,
                            dest: rule.dest,
                            destIP: rule.destIP,
                            destPort: rule.destPort,
                            src: rule.src,
                            srcDport: rule.srcDport,
                            enabled: newEnabled
                        )
                        Task {
                            await viewModel.setPortForward(params)
                        }
                    }
                ))
                .labelsHidden()
                .disabled(isOperationLocked || viewModel.isSavingPortForward)

                Button("编辑") {
                    editorContext = .edit(rule)
                }
                .buttonStyle(.bordered)
                .disabled(isOperationLocked || viewModel.isSavingPortForward)

                Button(role: .destructive) {
                    deletingRule = rule
                } label: {
                    Image(systemName: "trash")
                }
                .buttonStyle(.bordered)
                .accessibilityLabel("删除转发规则")
                .disabled(isOperationLocked || viewModel.isSavingPortForward)
            }
        }
        .padding(10)
        .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
    }

    private func syncDMZDraft() {
        draftDMZEnabled = viewModel.dmzConfig.enabled
        draftDMZIP = viewModel.dmzConfig.destIP ?? ""
        draftDMZPriority = viewModel.dmzConfig.priority ?? true
        dmzValidationError = nil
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

// MARK: - Port Forward Editor Sheet

private enum NetworkPortForwardEditorContext: Identifiable {
    case create
    case edit(NetworkFirewallPortForwardItem)

    var id: String {
        switch self {
        case .create: return "create"
        case .edit(let item): return "edit-\(item.id.stringValue)"
        }
    }
}

private struct NetworkPortForwardEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    let context: NetworkPortForwardEditorContext
    let zones: NetworkFirewallZoneListResponse
    let ipOptions: [(ip: String, label: String)]
    let isLocked: Bool
    @Bindable var viewModel: NetworkF210ViewModel

    @State private var name: String
    @State private var proto: String
    @State private var srcZone: String
    @State private var srcDport: String
    @State private var destZone: String
    @State private var destIP: String
    @State private var destPort: String
    @State private var enabled: Bool
    @State private var validationError: String?

    init(
        context: NetworkPortForwardEditorContext,
        zones: NetworkFirewallZoneListResponse,
        ipOptions: [(ip: String, label: String)],
        isLocked: Bool,
        viewModel: NetworkF210ViewModel
    ) {
        self.context = context
        self.zones = zones
        self.ipOptions = ipOptions
        self.isLocked = isLocked
        self.viewModel = viewModel

        let defaultExternal = zones.externals.contains("wan") ? "wan" : (zones.externals.first ?? "wan")
        let defaultInternal = zones.internals.contains("lan") ? "lan" : (zones.internals.first ?? "lan")

        switch context {
        case .create:
            _name = State(initialValue: "")
            _proto = State(initialValue: "tcp udp")
            _srcZone = State(initialValue: defaultExternal)
            _srcDport = State(initialValue: "")
            _destZone = State(initialValue: defaultInternal)
            _destIP = State(initialValue: "")
            _destPort = State(initialValue: "")
            _enabled = State(initialValue: true)
        case .edit(let item):
            _name = State(initialValue: item.name ?? "")
            _proto = State(initialValue: item.proto.isEmpty ? "tcp udp" : item.proto)
            _srcZone = State(initialValue: item.src.isEmpty ? defaultExternal : item.src)
            _srcDport = State(initialValue: item.srcDport)
            _destZone = State(initialValue: item.dest.isEmpty ? defaultInternal : item.dest)
            _destIP = State(initialValue: item.destIP)
            _destPort = State(initialValue: item.destPort)
            _enabled = State(initialValue: item.enabled)
        }
    }

    private var externalOptions: [String] {
        var list = zones.externals.isEmpty ? ["wan", "lan", "guest"] : zones.externals
        if !list.contains(srcZone) && !srcZone.isEmpty {
            list.append(srcZone)
        }
        return list
    }

    private var internalOptions: [String] {
        var list = zones.internals.isEmpty ? ["lan", "wan", "guest"] : zones.internals
        if !list.contains(destZone) && !destZone.isEmpty {
            list.append(destZone)
        }
        return list
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(isEditing ? "编辑端口转发规则" : "添加端口转发规则")
                    .font(.headline)
                Spacer()
            }
            .padding()

            Divider()

            Form {
                Section("基本信息") {
                    TextField("规则名称", text: $name, prompt: Text("可选，不能为 DMZ，最多 32 字符"))
                        .disabled(isLocked)

                    Picker("协议", selection: $proto) {
                        Text("TCP + UDP").tag("tcp udp")
                        Text("TCP").tag("tcp")
                        Text("UDP").tag("udp")
                    }
                    .disabled(isLocked)

                    Toggle("启用此规则", isOn: $enabled)
                        .disabled(isLocked)
                }

                Section("外部入站") {
                    Picker("外部区域", selection: $srcZone) {
                        ForEach(externalOptions, id: \.self) { zone in
                            Text(NetworkF210Validation.zoneDisplayTitle(zone)).tag(zone)
                        }
                    }
                    .disabled(isLocked)

                    TextField("外部端口", text: $srcDport, prompt: Text("如 80 或 8000-8010（跨度 ≤ 99）"))
                        .font(.system(.body, design: .monospaced))
                        .disabled(isLocked)
                }

                Section("内部目标") {
                    Picker("内部区域", selection: $destZone) {
                        ForEach(internalOptions, id: \.self) { zone in
                            Text(NetworkF210Validation.zoneDisplayTitle(zone)).tag(zone)
                        }
                    }
                    .disabled(isLocked)

                    LabeledContent("内部主机 IPv4") {
                        HStack(spacing: 8) {
                            TextField("", text: $destIP, prompt: Text("例如 192.168.8.50"))
                                .labelsHidden()
                                .font(.system(.body, design: .monospaced))
                                .disabled(isLocked)

                            if !ipOptions.isEmpty {
                                Menu("选择 IP") {
                                    ForEach(ipOptions, id: \.ip) { option in
                                        Button(option.label) {
                                            destIP = option.ip
                                        }
                                    }
                                }
                                .disabled(isLocked)
                            }
                        }
                    }

                    TextField("内部端口", text: $destPort, prompt: Text("留空则与外部端口保持一致"))
                        .font(.system(.body, design: .monospaced))
                        .disabled(isLocked)
                }

                if let validationError {
                    Section {
                        InlineBannerView(tone: .critical, title: "", message: validationError)
                    }
                }
            }
            .formStyle(.grouped)

            Divider()

            HStack {
                Spacer()
                Button("取消") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                SaveActionButton(
                    title: isEditing ? "保存修改" : "添加规则",
                    savingTitle: "正在提交...",
                    isSaving: viewModel.isSavingPortForward,
                    isDisabled: isLocked
                ) {
                    await submit()
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(minWidth: 540, idealWidth: 560, minHeight: 500, idealHeight: 540)
    }

    private var isEditing: Bool {
        if case .edit = context { return true }
        return false
    }

    private func submit() async {
        validationError = nil
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedSrcPort = srcDport.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDestIP = destIP.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedDestPort = destPort.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? trimmedSrcPort
            : destPort.trimmingCharacters(in: .whitespacesAndNewlines)

        if let error = NetworkF210Validation.validatePortForwardDraft(
            name: trimmedName,
            srcZone: srcZone,
            srcDport: trimmedSrcPort,
            destZone: destZone,
            destIP: trimmedDestIP,
            destPort: resolvedDestPort
        ) {
            validationError = error
            return
        }

        let success: Bool
        switch context {
        case .create:
            let params = NetworkFirewallAddPortForwardParams(
                name: trimmedName,
                proto: proto,
                dest: destZone,
                destIP: trimmedDestIP,
                destPort: resolvedDestPort,
                src: srcZone,
                srcDport: trimmedSrcPort,
                enabled: enabled
            )
            success = await viewModel.addPortForward(params)
        case .edit(let existing):
            let params = NetworkFirewallSetPortForwardParams(
                id: existing.id,
                name: trimmedName,
                proto: proto,
                dest: destZone,
                destIP: trimmedDestIP,
                destPort: resolvedDestPort,
                src: srcZone,
                srcDport: trimmedSrcPort,
                enabled: enabled
            )
            success = await viewModel.setPortForward(params)
        }

        if success {
            dismiss()
        }
    }
}
