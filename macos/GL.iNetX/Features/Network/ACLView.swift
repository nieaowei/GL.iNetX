import SwiftUI

struct ACLView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: NetworkF210ViewModel

    @State private var editorContext: NetworkACLRuleEditorContext?
    @State private var deletingRule: NetworkACLRuleItem?
    @State private var isConfirmingDeleteAll: Bool = false

    @State private var isReordering: Bool = false
    @State private var draftOrderList: [NetworkACLRuleItem] = []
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

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingACL && !viewModel.hasLoadedACL,
            errorMessage: viewModel.hasLoadedACL ? nil : viewModel.aclErrorMessage,
            retryAction: {
                await viewModel.loadACLData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
            }
        ) {
            PageScrollContainer(maxWidth: .standard) {
                NetworkNonRouterModeBanner(
                    systemStatus: viewModel.systemStatus,
                    featureName: "访问控制 (ACL)"
                )

                aclRulesCard
            }
        }
        .navigationTitle("访问控制 (ACL)")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if viewModel.isRefreshingACL {
                    ProgressView()
                        .controlSize(.small)
                }
                Button {
                    editorContext = .create
                } label: {
                    Label("添加规则", systemImage: "plus")
                }
                .disabled(isOperationLocked || isReordering || viewModel.isSavingACL)

                Button {
                    Task {
                        await viewModel.loadACLData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
                    }
                } label: {
                    Label("刷新", systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.isLoadingACL || viewModel.isRefreshingACL)
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            await viewModel.loadACLData(
                systemInfo: appViewModel.systemInfo,
                isBackgroundRefresh: viewModel.hasLoadedACL
            )
        }
        .onChange(of: viewModel.aclRuleList) { _, newList in
            if !isReordering {
                draftOrderList = newList
            }
        }
        .sheet(item: $editorContext) { context in
            NetworkACLRuleEditorSheet(
                context: context,
                zones: viewModel.aclZones,
                existingRules: viewModel.aclRuleList,
                ipv4Entries: viewModel.arpEntries,
                ipv6Entries: viewModel.ipv6NeighEntries,
                isLocked: isOperationLocked,
                viewModel: viewModel
            )
        }
        .alert("删除 ACL 规则", isPresented: Binding(
            get: { deletingRule != nil },
            set: { if !$0 { deletingRule = nil } }
        )) {
            Button("取消", role: .cancel) { deletingRule = nil }
            Button("删除", role: .destructive) {
                if let rule = deletingRule {
                    deletingRule = nil
                    Task {
                        await viewModel.deleteACLRule(id: rule.id, deleteAll: false)
                    }
                }
            }
        } message: {
            Text("确定要删除 ACL 规则 \"\(deletingRule?.name ?? "")\" 吗？")
        }
        .alert("清空所有 ACL 规则", isPresented: $isConfirmingDeleteAll) {
            Button("取消", role: .cancel) {}
            Button("全部清空", role: .destructive) {
                Task {
                    await viewModel.deleteACLRule(id: nil, deleteAll: true)
                }
            }
        } message: {
            Text("确定要删除全部 \(viewModel.aclRuleList.count) 条 ACL 访问控制规则吗？")
        }
    }

    private var aclRulesCard: some View {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let baseRules = isReordering ? draftOrderList : viewModel.aclRuleList
        let displayedRules = (isReordering || q.isEmpty)
            ? baseRules
            : baseRules.filter {
                $0.name.localizedCaseInsensitiveContains(q)
                    || $0.src.localizedCaseInsensitiveContains(q)
                    || $0.dest.localizedCaseInsensitiveContains(q)
                    || $0.srcIPDisplay.localizedCaseInsensitiveContains(q)
                    || $0.destIPDisplay.localizedCaseInsensitiveContains(q)
            }

        return SectionCardView(
            title: "ACL 访问控制规则 (\(viewModel.aclRuleList.count))",
            systemImage: "checklist.checked",
            subtitle: "按顺序匹配区域间（LAN / WAN / Guest / IoT / VPN）的 IPv4/IPv6 与端口流量，执行允许 (ACCEPT) 或拒绝 (DROP) 策略。",
            headerAccessory: {
                HStack(spacing: 8) {
                    if isReordering {
                        Button("取消排序") {
                            isReordering = false
                            draftOrderList = viewModel.aclRuleList
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(viewModel.isSavingACL)

                        SaveActionButton(
                            title: "应用优先级",
                            savingTitle: "正在保存...",
                            isSaving: viewModel.isSavingACL
                        ) {
                            let ids = draftOrderList.map(\.id)
                            if await viewModel.orderACLRules(idList: ids) {
                                isReordering = false
                            }
                        }
                        .controlSize(.small)
                    } else {
                        if viewModel.aclRuleList.count > 1 {
                            Button {
                                draftOrderList = viewModel.aclRuleList
                                isReordering = true
                            } label: {
                                Label("调整优先级", systemImage: "arrow.up.arrow.down")
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(isOperationLocked || viewModel.isSavingACL)
                        }

                        if !viewModel.aclRuleList.isEmpty {
                            Button(role: .destructive) {
                                isConfirmingDeleteAll = true
                            } label: {
                                Label("清空", systemImage: "trash")
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(isOperationLocked || viewModel.isSavingACL)
                        }
                    }
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 12) {
                if !isReordering && !viewModel.aclRuleList.isEmpty {
                    TextField("搜索规则名称、区域或 IP...", text: $searchQuery)
                        .textFieldStyle(.roundedBorder)
                }

                if viewModel.aclRuleList.isEmpty {
                    EmptyInlineStateView(
                        title: "暂无 ACL 规则",
                        systemImage: "checklist.checked",
                        description: "点击右上角“添加规则”创建访问控制策略。"
                    )
                } else if displayedRules.isEmpty {
                    EmptyInlineStateView(
                        title: "未找到匹配的 ACL 规则",
                        systemImage: "magnifyingglass"
                    )
                } else {
                    LazyVStack(spacing: 8) {
                        ForEach(Array(displayedRules.enumerated()), id: \.element.id) { index, rule in
                            aclRuleRow(rule: rule, index: index, total: displayedRules.count)
                        }
                    }
                }
            }
        }
    }

    private func aclRuleRow(rule: NetworkACLRuleItem, index: Int, total: Int) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Text("#\(index + 1)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 28, alignment: .leading)

            VStack(alignment: .leading, spacing: 4) {
                FlowLayout(spacing: 6, lineSpacing: 4) {
                    Text(rule.name.isEmpty ? "未命名规则" : rule.name)
                        .font(.headline)
                    StatusBadgeView(
                        text: rule.resolvedTarget == .accept ? "允许" : "拒绝",
                        tone: rule.resolvedTarget == .accept ? .positive : .critical
                    )
                    StatusBadgeView(text: rule.resolvedProtocol.title, tone: .accent)
                    StatusBadgeView(text: rule.resolvedFamily.title, tone: .neutral)
                }

                let srcPortSuffix = rule.resolvedProtocol.supportsPorts
                    ? " : \(rule.srcPort.isEmpty ? "Any" : rule.srcPort)"
                    : ""
                let destPortSuffix = rule.resolvedProtocol.supportsPorts
                    ? " : \(rule.destPort.isEmpty ? "Any" : rule.destPort)"
                    : ""
                Text("\(NetworkF210Validation.zoneDisplayTitle(rule.src)) [\(rule.srcIPDisplay)\(srcPortSuffix)]  →  \(NetworkF210Validation.zoneDisplayTitle(rule.dest)) [\(rule.destIPDisplay)\(destPortSuffix)]")
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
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
                .accessibilityLabel("上移规则")
                .disabled(index == 0 || viewModel.isSavingACL)

                Button {
                    guard index + 1 < total else { return }
                    draftOrderList.swapAt(index, index + 1)
                } label: {
                    Image(systemName: "arrow.down")
                }
                .buttonStyle(.bordered)
                .accessibilityLabel("下移规则")
                .disabled(index + 1 >= total || viewModel.isSavingACL)
            } else {
                Toggle("", isOn: Binding(
                    get: { rule.enabled },
                    set: { newEnabled in
                        let params = NetworkACLEditRuleParams(
                            id: rule.id,
                            name: rule.name,
                            family: rule.family,
                            proto: rule.proto,
                            src: rule.src,
                            srcIP: rule.srcIP,
                            srcPort: rule.resolvedProtocol.supportsPorts ? rule.srcPort : nil,
                            dest: rule.dest,
                            destIP: rule.destIP,
                            destPort: rule.resolvedProtocol.supportsPorts ? rule.destPort : nil,
                            target: rule.target,
                            enabled: newEnabled
                        )
                        Task {
                            await viewModel.editACLRule(params)
                        }
                    }
                ))
                .labelsHidden()
                .disabled(isOperationLocked || viewModel.isSavingACL)

                Button("编辑") {
                    editorContext = .edit(rule)
                }
                .buttonStyle(.bordered)
                .disabled(isOperationLocked || viewModel.isSavingACL)

                Button(role: .destructive) {
                    deletingRule = rule
                } label: {
                    Image(systemName: "trash")
                }
                .buttonStyle(.bordered)
                .accessibilityLabel("删除规则")
                .disabled(isOperationLocked || viewModel.isSavingACL)
            }
        }
        .padding(10)
        .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
    }
}

// MARK: - ACL Rule Editor Sheet

private enum NetworkACLRuleEditorContext: Identifiable {
    case create
    case edit(NetworkACLRuleItem)

    var id: String {
        switch self {
        case .create: return "create"
        case .edit(let item): return "edit-\(item.id.stringValue)"
        }
    }
}

private struct NetworkACLRuleEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    let context: NetworkACLRuleEditorContext
    let zones: NetworkACLZoneListResponse
    let existingRules: [NetworkACLRuleItem]
    let ipv4Entries: [NetworkARPListEntry]
    let ipv6Entries: [NetworkARPListEntry]
    let isLocked: Bool
    @Bindable var viewModel: NetworkF210ViewModel

    @State private var name: String
    @State private var family: NetworkACLFamily
    @State private var proto: NetworkACLProtocol
    @State private var target: NetworkACLTarget
    @State private var srcZone: String
    @State private var srcIPs: [String]
    @State private var srcPort: String
    @State private var destZone: String
    @State private var destIPs: [String]
    @State private var destPort: String
    @State private var enabled: Bool
    @State private var validationError: String?

    init(
        context: NetworkACLRuleEditorContext,
        zones: NetworkACLZoneListResponse,
        existingRules: [NetworkACLRuleItem],
        ipv4Entries: [NetworkARPListEntry],
        ipv6Entries: [NetworkARPListEntry],
        isLocked: Bool,
        viewModel: NetworkF210ViewModel
    ) {
        self.context = context
        self.zones = zones
        self.existingRules = existingRules
        self.ipv4Entries = ipv4Entries
        self.ipv6Entries = ipv6Entries
        self.isLocked = isLocked
        self.viewModel = viewModel

        let defaultSrc = zones.externals.contains("lan") ? "lan" : (zones.externals.first ?? "lan")
        let defaultDest = zones.internals.contains("wan") ? "wan" : (zones.internals.first ?? "wan")

        switch context {
        case .create:
            _name = State(initialValue: "")
            _family = State(initialValue: .ipv4AndIPv6)
            _proto = State(initialValue: .any)
            _target = State(initialValue: .accept)
            _srcZone = State(initialValue: defaultSrc)
            _srcIPs = State(initialValue: [""])
            _srcPort = State(initialValue: "")
            _destZone = State(initialValue: defaultDest)
            _destIPs = State(initialValue: [""])
            _destPort = State(initialValue: "")
            _enabled = State(initialValue: true)
        case .edit(let item):
            _name = State(initialValue: item.name)
            _family = State(initialValue: item.resolvedFamily)
            _proto = State(initialValue: item.resolvedProtocol)
            _target = State(initialValue: item.resolvedTarget)
            _srcZone = State(initialValue: item.src.isEmpty ? defaultSrc : item.src)
            _srcIPs = State(initialValue: item.srcIP.isEmpty ? [""] : item.srcIP)
            _srcPort = State(initialValue: item.srcPort)
            _destZone = State(initialValue: item.dest.isEmpty ? defaultDest : item.dest)
            _destIPs = State(initialValue: item.destIP.isEmpty ? [""] : item.destIP)
            _destPort = State(initialValue: item.destPort)
            _enabled = State(initialValue: item.enabled)
        }
    }

    private var isEditing: Bool {
        if case .edit = context { return true }
        return false
    }

    private var editingRuleID: NetworkFlexibleID? {
        if case .edit(let rule) = context { return rule.id }
        return nil
    }

    private var srcZoneOptions: [String] {
        var list = zones.externals.isEmpty ? ["lan", "wan", "guest", "iot"] : zones.externals
        if !list.contains(srcZone) && !srcZone.isEmpty { list.append(srcZone) }
        return list
    }

    private var destZoneOptions: [String] {
        var list = zones.internals.isEmpty ? ["lan", "wan", "guest", "iot"] : zones.internals
        if !list.contains(destZone) && !destZone.isEmpty { list.append(destZone) }
        return list
    }

    private var neighborIPOptions: [NetworkARPListEntry] {
        switch family {
        case .ipv4: return ipv4Entries
        case .ipv6: return ipv6Entries
        case .ipv4AndIPv6: return ipv4Entries + ipv6Entries
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(isEditing ? "编辑 ACL 规则" : "添加 ACL 规则")
                    .font(.headline)
                Spacer()
            }
            .padding()

            Divider()

            Form {
                Section("基本设置") {
                    TextField("规则名称", text: $name, prompt: Text("1~32 字符，不可重复"))
                        .disabled(isLocked)

                    Picker("执行动作", selection: $target) {
                        ForEach(NetworkACLTarget.allCases) { item in
                            Text(localizedDisplayString(item.title)).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    .disabled(isLocked)

                    Picker("IP 协议族", selection: $family) {
                        ForEach(NetworkACLFamily.allCases) { item in
                            Text(localizedDisplayString(item.title)).tag(item)
                        }
                    }
                    .disabled(isLocked)

                    Picker("传输协议", selection: $proto) {
                        ForEach(NetworkACLProtocol.allCases) { item in
                            Text(localizedDisplayString(item.title)).tag(item)
                        }
                    }
                    .disabled(isLocked)

                    Toggle("启用此规则", isOn: $enabled)
                        .disabled(isLocked)
                }

                Section("源流量 (Source)") {
                    Picker("源区域", selection: $srcZone) {
                        ForEach(srcZoneOptions, id: \.self) { zone in
                            Text(NetworkF210Validation.zoneDisplayTitle(zone)).tag(zone)
                        }
                    }
                    .disabled(isLocked)

                    ipListEditor(title: "源 IP / CIDR（留空表示 Any）", list: $srcIPs)

                    if proto.supportsPorts {
                        portField(title: "源端口（留空=Any，如 80 或 8000-8010）", text: $srcPort)
                    }
                }

                Section("目标流量 (Destination)") {
                    Picker("目标区域", selection: $destZone) {
                        ForEach(destZoneOptions, id: \.self) { zone in
                            Text(NetworkF210Validation.zoneDisplayTitle(zone)).tag(zone)
                        }
                    }
                    .disabled(isLocked)

                    ipListEditor(title: "目标 IP / CIDR（留空表示 Any）", list: $destIPs)

                    if proto.supportsPorts {
                        portField(title: "目标端口（留空=Any，如 443 或 8000-8010）", text: $destPort)
                    }
                }

                if let validationError {
                    Section {
                        Text(validationError)
                            .font(.callout)
                            .foregroundStyle(.red)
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
                    isSaving: viewModel.isSavingACL,
                    isDisabled: isLocked
                ) {
                    await submit()
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(minWidth: 560, minHeight: 540)
    }

    private func ipListEditor(title: String, list: Binding<[String]>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if list.wrappedValue.count < 129 {
                    Button {
                        list.wrappedValue.append("")
                    } label: {
                        Label("增加地址", systemImage: "plus.circle")
                    }
                    .buttonStyle(.borderless)
                    .disabled(isLocked)
                }
            }

            let neighbors = neighborIPOptions
            ForEach(list.wrappedValue.indices, id: \.self) { idx in
                HStack(spacing: 8) {
                    TextField("IP 或 CIDR（留空 = Any）", text: Binding(
                        get: { list.wrappedValue[idx] },
                        set: { list.wrappedValue[idx] = $0 }
                    ))
                    .textFieldStyle(.roundedBorder)
                    .font(.system(.body, design: .monospaced))
                    .disabled(isLocked)

                    if !neighbors.isEmpty {
                        Menu("选择") {
                            ForEach(neighbors) { entry in
                                Button(entry.displayLabel) {
                                    list.wrappedValue[idx] = entry.ip
                                }
                            }
                        }
                        .disabled(isLocked)
                    }

                    if list.wrappedValue.count > 1 {
                        Button(role: .destructive) {
                            list.wrappedValue.remove(at: idx)
                        } label: {
                            Image(systemName: "minus.circle")
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("移除条目")
                        .disabled(isLocked)
                    }
                }
            }
        }
    }

    private func portField(title: String, text: Binding<String>) -> some View {
        HStack(spacing: 8) {
            TextField(title, text: text)
                .textFieldStyle(.roundedBorder)
                .font(.system(.body, design: .monospaced))
                .disabled(isLocked)

            Menu("常用端口") {
                Button("任意端口 (Any)") {
                    text.wrappedValue = ""
                }
                Divider()
                ForEach(NetworkACLPortPreset.presets) { preset in
                    Button("\(preset.name) (\(preset.port))") {
                        text.wrappedValue = preset.port
                    }
                }
            }
            .disabled(isLocked)
        }
    }

    private func submit() async {
        validationError = nil
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)

        if let error = NetworkF210Validation.validateACLDraft(
            name: trimmedName,
            family: family,
            proto: proto,
            srcZone: srcZone,
            srcIPs: srcIPs,
            srcPort: srcPort,
            destZone: destZone,
            destIPs: destIPs,
            destPort: destPort,
            existingRules: existingRules,
            editingRuleID: editingRuleID
        ) {
            validationError = error
            return
        }

        let cleanSrcIPs = NetworkF210Validation.sanitizeACLIPList(srcIPs)
        let cleanDestIPs = NetworkF210Validation.sanitizeACLIPList(destIPs)
        let resolvedSrcPort: String? = proto.supportsPorts ? srcPort.trimmingCharacters(in: .whitespacesAndNewlines) : nil
        let resolvedDestPort: String? = proto.supportsPorts ? destPort.trimmingCharacters(in: .whitespacesAndNewlines) : nil

        let success: Bool
        switch context {
        case .create:
            let params = NetworkACLAddRuleParams(
                name: trimmedName,
                family: family.rawValue,
                proto: proto.rawValue,
                src: srcZone,
                srcIP: cleanSrcIPs,
                srcPort: resolvedSrcPort,
                dest: destZone,
                destIP: cleanDestIPs,
                destPort: resolvedDestPort,
                target: target.rawValue,
                enabled: enabled
            )
            success = await viewModel.addACLRule(params)
        case .edit(let existing):
            let params = NetworkACLEditRuleParams(
                id: existing.id,
                name: trimmedName,
                family: family.rawValue,
                proto: proto.rawValue,
                src: srcZone,
                srcIP: cleanSrcIPs,
                srcPort: resolvedSrcPort,
                dest: destZone,
                destIP: cleanDestIPs,
                destPort: resolvedDestPort,
                target: target.rawValue,
                enabled: enabled
            )
            success = await viewModel.editACLRule(params)
        }

        if success {
            dismiss()
        }
    }
}
