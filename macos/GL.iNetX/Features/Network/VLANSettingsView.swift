import SwiftUI

enum VLANSectionMode: Equatable, Sendable {
    case subnets
    case staticBinds
}

struct VLANSettingsView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: NetworkF29ViewModel
    let mode: VLANSectionMode

    init(
        appViewModel: RouterAppViewModel,
        viewModel: NetworkF29ViewModel,
        mode: VLANSectionMode = .subnets
    ) {
        self._appViewModel = Bindable(appViewModel)
        self._viewModel = Bindable(viewModel)
        self.mode = mode
    }

    @State private var editorContext: NetworkVLANEditorContext?
    @State private var deletingSubnet: NetworkVLANSubnet?
    @State private var staticBindEditorContext: NetworkStaticBindEditorContext?
    @State private var deletingStaticBind: NetworkVLANStaticBindEntry?
    @State private var staticBindSearchQuery: String = ""
    @State private var isConfirmingClearAllStaticBinds = false

    private var reloadTrigger: NetworkReloadTrigger {
        NetworkReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var supportsVLAN: Bool {
        appViewModel.systemInfo?.supportsVLAN ?? true
    }

    private var isOperationLocked: Bool {
        !viewModel.isRouterMode || viewModel.isTapS2sActive
    }

    private var isInitialLoading: Bool {
        switch mode {
        case .subnets:
            return viewModel.isLoadingVLAN && !viewModel.hasLoadedVLAN
        case .staticBinds:
            return viewModel.isLoadingStaticBind && !viewModel.hasLoadedStaticBind
        }
    }

    private var initialErrorMessage: String? {
        switch mode {
        case .subnets:
            return viewModel.hasLoadedVLAN ? nil : viewModel.vlanErrorMessage
        case .staticBinds:
            return viewModel.hasLoadedStaticBind ? nil : viewModel.staticBindErrorMessage
        }
    }

    var body: some View {
        LoadingStateView(
            isLoading: isInitialLoading,
            errorMessage: initialErrorMessage,
            retryAction: {
                await reloadCurrentMode(isBackgroundRefresh: false)
            }
        ) {
            PageScrollContainer(maxWidth: .wide) {
                NetworkNonRouterModeBanner(
                    systemStatus: viewModel.systemStatus,
                    featureName: mode == .subnets ? "子网与 VLAN" : "静态 IP 保留"
                )

                if mode == .subnets {
                    overviewHeaderCard
                    subnetsSection
                } else {
                    staticReservationsSection
                }
            }
        }
        .navigationTitle(mode == .subnets ? "子网与 VLAN" : "静态 IP 保留")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if mode == .subnets && supportsVLAN {
                    Button {
                        editorContext = .createCustom
                    } label: {
                        Label("添加子网", systemImage: "plus")
                    }
                    .disabled(isOperationLocked || viewModel.isSavingVLAN)
                } else if mode == .staticBinds {
                    Button {
                        staticBindEditorContext = .add
                    } label: {
                        Label("添加静态保留", systemImage: "plus")
                    }
                    .disabled(isOperationLocked || viewModel.isSavingStaticBind)
                }

                ToolbarRefreshControls(
                    isRefreshing: mode == .subnets ? viewModel.isRefreshingVLAN : viewModel.isRefreshingStaticBind,
                    isDisabled: mode == .subnets
                        ? (viewModel.isLoadingVLAN || viewModel.isRefreshingVLAN)
                        : (viewModel.isLoadingStaticBind || viewModel.isRefreshingStaticBind)
                ) {
                    await reloadCurrentMode(
                        isBackgroundRefresh: mode == .subnets ? viewModel.hasLoadedVLAN : viewModel.hasLoadedStaticBind
                    )
                }
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            await reloadCurrentMode(
                isBackgroundRefresh: mode == .subnets ? viewModel.hasLoadedVLAN : viewModel.hasLoadedStaticBind
            )
        }
        .sheet(item: $editorContext) { context in
            NetworkVLANEditorSheet(
                context: context,
                supportsVLAN: supportsVLAN,
                isLocked: isOperationLocked,
                viewModel: viewModel
            )
        }
        .sheet(item: $staticBindEditorContext) { context in
            NetworkStaticBindEditorSheet(
                context: context,
                systemInfo: appViewModel.systemInfo,
                viewModel: viewModel
            )
        }
        .alert("删除自定义子网", isPresented: Binding(
            get: { deletingSubnet != nil },
            set: { if !$0 { deletingSubnet = nil } }
        )) {
            Button("取消", role: .cancel) { deletingSubnet = nil }
            Button("删除", role: .destructive) {
                if let target = deletingSubnet {
                    deletingSubnet = nil
                    Task {
                        await viewModel.removeCustomSubnet(name: target.displayName)
                    }
                }
            }
        } message: {
            Text("确定要删除自定义子网 \"\(deletingSubnet?.localizedTitle ?? "")\" 吗？请确保该子网已解除所有端口或设备绑定。")
        }
        .alert("删除静态 IP 保留", isPresented: Binding(
            get: { deletingStaticBind != nil },
            set: { if !$0 { deletingStaticBind = nil } }
        )) {
            Button("取消", role: .cancel) { deletingStaticBind = nil }
            Button("删除", role: .destructive) {
                if let entry = deletingStaticBind {
                    deletingStaticBind = nil
                    Task {
                        await viewModel.removeStaticBind(
                            mac: entry.normalizedMAC,
                            mode: 0,
                            systemInfo: appViewModel.systemInfo
                        )
                    }
                }
            }
        } message: {
            Text("确定要移除设备 \(deletingStaticBind?.normalizedMAC ?? "") (\(deletingStaticBind?.ip ?? "")) 的静态 IP 保留吗？")
        }
        .alert("清空所有静态 IP 保留", isPresented: $isConfirmingClearAllStaticBinds) {
            Button("取消", role: .cancel) {}
            Button("全部清空", role: .destructive) {
                Task {
                    await viewModel.removeStaticBind(
                        mac: nil,
                        mode: 1,
                        systemInfo: appViewModel.systemInfo
                    )
                }
            }
        } message: {
            Text("确定要清空主网络下全部 \(viewModel.staticBindList.count) 条静态 IP 保留记录吗？")
        }
    }

    private func reloadCurrentMode(isBackgroundRefresh: Bool) async {
        switch mode {
        case .subnets:
            await viewModel.loadVLANData(
                systemInfo: appViewModel.systemInfo,
                isBackgroundRefresh: isBackgroundRefresh
            )
        case .staticBinds:
            await viewModel.loadStaticIPReservationData(
                systemInfo: appViewModel.systemInfo,
                isBackgroundRefresh: isBackgroundRefresh
            )
        }
    }

    // MARK: - Overview Header

    private var overviewHeaderCard: some View {
        SectionCardView(
            title: "子网与 VLAN 拓扑概览",
            systemImage: "square.split.2x2",
            subtitle: supportsVLAN
                ? "管理固定子网（主网络、访客网络、IoT）及自定义 802.1Q VLAN 子网的 DHCP 地址池、隔离策略与端口绑定。"
                : "管理主网络与扩展子网的局域网 IP、DHCP 服务与地址保留。"
        ) {
            FlowLayout(spacing: 20) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("已配置子网")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("\(viewModel.subnets.count)")
                        .font(.title3.weight(.semibold))
                        .monospacedDigit()
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("主网络地址")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(viewModel.mainSubnet?.ip ?? "--")
                        .font(.title3.weight(.semibold))
                        .monospacedDigit()
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("静态 IP 保留")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("\(viewModel.staticBindList.count)")
                        .font(.title3.weight(.semibold))
                        .monospacedDigit()
                }
                if !viewModel.wanInfoSummary.isEmpty {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("当前 WAN 网段")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(viewModel.wanInfoSummary)
                            .font(.callout.weight(.medium))
                            .monospacedDigit()
                    }
                }
            }
        }
    }

    // MARK: - Subnets Cards

    private static let subnetGridColumns = [
        GridItem(.adaptive(minimum: 340, maximum: 560), spacing: 16, alignment: .topLeading)
    ]

    private var subnetsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("子网列表")
                .font(.headline)

            if viewModel.subnets.isEmpty {
                SectionCardView(title: "暂无子网配置", systemImage: "tray") {
                    Text("未获取到子网列表，请点击右上角刷新重试。")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            } else {
                LazyVGrid(
                    columns: Self.subnetGridColumns,
                    spacing: 16
                ) {
                    ForEach(viewModel.subnets) { subnet in
                        subnetCard(for: subnet)
                    }
                }
            }
        }
    }

    private func subnetCard(for subnet: NetworkVLANSubnet) -> some View {
        SectionCardView(
            title: subnet.localizedTitle,
            systemImage: subnet.isMain ? "house.fill" : (subnet.isFixedSubnet ? "wifi" : "square.stack.3d.up"),
            subtitle: subnet.network.map { "接口名：\($0)" }
        ) {
            VStack(alignment: .leading, spacing: 10) {
                FlowLayout(spacing: 6) {
                    if supportsVLAN {
                        StatusBadgeView(text: "VLAN \(subnet.vlanID)", tone: .accent)
                    }
                    StatusBadgeView(
                        text: subnet.enabled ? "已启用" : "已禁用",
                        tone: subnet.enabled ? .positive : .neutral
                    )
                    if subnet.isolate {
                        StatusBadgeView(text: "客户端隔离", tone: .warning)
                    }
                    if !subnet.isMain && subnet.wanAccessMode != .unrestricted {
                        StatusBadgeView(
                            text: subnet.wanAccessMode.title,
                            tone: subnet.wanAccessMode == .blockInternet ? .critical : .warning
                        )
                    }
                }

                Divider()

                KeyValueRow(
                    label: subnet.isMain ? "路由器 IP" : "网关 IP",
                    value: subnet.ip,
                    monospaced: true
                )
                KeyValueRow(label: "子网掩码", value: subnet.netmask, monospaced: true)
                KeyValueRow(
                    label: "DHCP 地址池",
                    value: subnet.dhcpEnable ? subnet.dhcpRangeDisplay : "已关闭",
                    monospaced: true
                )
                if subnet.dhcpEnable {
                    KeyValueRow(label: "租约时长", value: subnet.leasetime, monospaced: true)
                }

                if !subnet.bindPorts.isEmpty {
                    let portNames = subnet.bindPorts.map { portName in
                        viewModel.bindablePorts.first(where: { $0.name == portName })?.silk ?? portName
                    }.joined(separator: ", ")
                    KeyValueRow(label: "绑定物理端口", value: portNames)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("关联接口")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if subnet.ifaces.isEmpty {
                        Text("暂无关联接口")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    } else {
                        FlowLayout(spacing: 8) {
                            ForEach(subnet.ifaces) { iface in
                                StatusBadgeView(
                                    text: iface.name,
                                    tone: iface.isUp ? .positive : .neutral,
                                    systemImage: iface.connType == "wifi" ? "wifi" : "cable.connector"
                                )
                            }
                        }
                    }
                }

                Divider()

                HStack {
                    if !subnet.isFixedSubnet {
                        Button(role: .destructive) {
                            deletingSubnet = subnet
                        } label: {
                            Label("删除", systemImage: "trash")
                        }
                        .buttonStyle(.bordered)
                        .disabled(isOperationLocked || viewModel.isSavingVLAN)
                    }
                    Spacer()
                    Button {
                        editorContext = .edit(subnet)
                    } label: {
                        Label("编辑", systemImage: "slider.horizontal.3")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(viewModel.isSavingVLAN)
                }
            }
        }
    }

    // MARK: - Static IP Reservations (Main Subnet)

    private var staticReservationsSection: some View {
        let trimmedQuery = staticBindSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filteredBinds: [NetworkVLANStaticBindEntry] = if trimmedQuery.isEmpty {
            viewModel.staticBindList
        } else {
            viewModel.staticBindList.filter { entry in
                entry.ip.lowercased().contains(trimmedQuery)
                    || entry.normalizedMAC.lowercased().contains(trimmedQuery)
                    || (entry.hostname?.lowercased().contains(trimmedQuery) ?? false)
                    || (entry.name?.lowercased().contains(trimmedQuery) ?? false)
            }
        }

        return SectionCardView(
            title: "静态 IP 地址保留（主网络 Main）",
            systemImage: "pin.fill",
            subtitle: "为指定 MAC 地址的客户端分配固定内网 IPv4 地址（归属主网络 \(viewModel.effectiveMainRouterIP ?? "192.168.8.1")）。"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    if !viewModel.staticBindList.isEmpty {
                        HStack(spacing: 6) {
                            Image(systemName: "magnifyingglass")
                                .foregroundStyle(.secondary)
                            TextField("搜索 IP、MAC、主机名或备注...", text: $staticBindSearchQuery)
                                .textFieldStyle(.plain)
                            if !staticBindSearchQuery.isEmpty {
                                Button {
                                    staticBindSearchQuery = ""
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

                    Spacer()
                    if !viewModel.staticBindList.isEmpty {
                        Button(role: .destructive) {
                            isConfirmingClearAllStaticBinds = true
                        } label: {
                            Label("清空全部", systemImage: "trash")
                        }
                        .buttonStyle(.bordered)
                        .disabled(isOperationLocked || viewModel.isSavingStaticBind)
                    }
                    Button {
                        staticBindEditorContext = .add
                    } label: {
                        Label("添加静态保留", systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isOperationLocked || viewModel.isSavingStaticBind)
                }

                if viewModel.staticBindList.isEmpty {
                    EmptyInlineStateView(
                        title: "当前主网络暂无静态 IP 保留规则",
                        systemImage: "pin",
                        description: "点击“添加静态保留”为常用设备固定内网 IP。"
                    )
                } else if filteredBinds.isEmpty {
                    EmptyInlineStateView(
                        title: "未找到匹配的静态保留条目",
                        systemImage: "magnifyingglass",
                        description: "请尝试调整搜索关键词。"
                    )
                } else {
                    let lastBindID = filteredBinds.last?.id
                    LazyVStack(alignment: .leading, spacing: 6) {
                        ForEach(filteredBinds) { entry in
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 2) {
                                    FlowLayout(spacing: 8) {
                                        Text(entry.ip)
                                            .font(.callout.weight(.semibold))
                                            .monospacedDigit()
                                        if let hostname = entry.hostname, !hostname.isEmpty {
                                            StatusBadgeView(text: hostname, tone: .neutral)
                                        }
                                        if let name = entry.name, !name.isEmpty {
                                            StatusBadgeView(text: name, tone: .accent)
                                        }
                                    }
                                    Text(entry.normalizedMAC)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .monospaced()
                                }
                                Spacer()
                                Button("编辑") {
                                    staticBindEditorContext = .edit(entry)
                                }
                                .buttonStyle(.bordered)
                                .disabled(isOperationLocked || viewModel.isSavingStaticBind)

                                Button(role: .destructive) {
                                    deletingStaticBind = entry
                                } label: {
                                    Image(systemName: "trash")
                                }
                                .buttonStyle(.bordered)
                                .accessibilityLabel("删除静态绑定")
                                .disabled(isOperationLocked || viewModel.isSavingStaticBind)
                            }
                            .padding(.vertical, 6)
                            if entry.id != lastBindID {
                                Divider()
                            }
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Subnet Editor Context & Sheet

private enum NetworkVLANEditorContext: Identifiable {
    case createCustom
    case edit(NetworkVLANSubnet)

    var id: String {
        switch self {
        case .createCustom: return "create-custom"
        case .edit(let subnet): return "edit-\(subnet.id)"
        }
    }
}

private struct NetworkVLANEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    let context: NetworkVLANEditorContext
    let supportsVLAN: Bool
    let isLocked: Bool
    @Bindable var viewModel: NetworkF29ViewModel

    @State private var displayName: String = ""
    @State private var enabled: Bool = true
    @State private var ip: String = ""
    @State private var netmask: String = "255.255.255.0"
    @State private var vlanIDText: String = "20"
    @State private var isolate: Bool = false
    @State private var wanAccessMode: NetworkWANAccessMode = .unrestricted
    @State private var bindPorts: Set<String> = []

    @State private var dhcpEnable: Bool = true
    @State private var dhcpStartIP: String = ""
    @State private var dhcpEndIP: String = ""
    @State private var showAdvancedDHCP: Bool = false
    @State private var leaseMinutesText: String = "720"
    @State private var gateway: String = ""
    @State private var dns1: String = ""
    @State private var dns2: String = ""
    private struct EditableLPREntry: Identifiable, Equatable {
        let id = UUID()
        var address: String
    }

    @State private var lprEntries: [EditableLPREntry] = []
    @State private var validationError: String?

    private var editingSubnet: NetworkVLANSubnet? {
        if case .edit(let subnet) = context { return subnet }
        return nil
    }

    private var isCustom: Bool {
        guard let editingSubnet else { return true }
        return !editingSubnet.isFixedSubnet
    }

    private var isMain: Bool {
        editingSubnet?.isMain ?? false
    }

    private var sheetTitle: String {
        guard let editingSubnet else { return "添加自定义子网" }
        return "编辑 \(editingSubnet.localizedTitle)"
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(sheetTitle)
                    .font(.title3.weight(.semibold))
                Spacer()
            }
            .padding()

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let validationError {
                        NetworkWarningBanner(
                            tone: .critical,
                            title: "参数校验未通过",
                            message: validationError
                        )
                    }

                    basicSettingsCard
                    dhcpSettingsCard
                }
                .padding()
            }

            Divider()

            HStack {
                Spacer()
                Button("取消") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                SaveActionButton(
                    title: "应用",
                    savingTitle: "正在提交...",
                    isSaving: viewModel.isSavingVLAN,
                    isDisabled: isLocked
                ) {
                    await submit()
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(minWidth: 580, minHeight: 620)
        .onAppear {
            loadInitialDraft()
        }
        .task {
            if editingSubnet == nil && ip.isEmpty {
                if let recommended = await viewModel.fetchRecommendedIP() {
                    ip = recommended
                    syncDHCPPoolIfNeeded(forceIfEmptyOrInvalid: true)
                }
            }
        }
    }

    private var basicSettingsCard: some View {
        SectionCardView(title: "基本网络设置", systemImage: "network") {
            VStack(alignment: .leading, spacing: 12) {
                if isCustom {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("子网名称")
                            .font(.callout.weight(.medium))
                        TextField("例如：office 或 vlan20 (1~32 字符)", text: $displayName)
                            .textFieldStyle(.roundedBorder)
                    }
                }

                if editingSubnet?.isGuestOrIoT == true {
                    Toggle("启用该子网", isOn: $enabled)
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(isMain ? "路由器 IP" : "网关 IP")
                            .font(.callout.weight(.medium))
                        Spacer()
                        if isCustom {
                            Button {
                                Task {
                                    if let rec = await viewModel.fetchRecommendedIP() {
                                        ip = rec
                                        syncDHCPPoolIfNeeded(forceIfEmptyOrInvalid: true)
                                    }
                                }
                            } label: {
                                if viewModel.isFetchingRecommendedIP {
                                    ProgressView().controlSize(.small)
                                } else {
                                    Text("获取推荐 IP")
                                        .font(.caption)
                                }
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                    TextField("192.168.8.1", text: $ip)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.body, design: .monospaced))
                        .onChange(of: ip) { _, _ in
                            syncDHCPPoolIfNeeded(forceIfEmptyOrInvalid: true)
                        }
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("子网掩码")
                            .font(.callout.weight(.medium))
                        Spacer()
                        Menu("常用预设") {
                            ForEach(NetworkVLANHelpers.netmaskPresets, id: \.mask) { preset in
                                Button(preset.label) {
                                    netmask = preset.mask
                                    syncDHCPPoolIfNeeded(forceIfEmptyOrInvalid: true)
                                }
                            }
                        }
                        .menuStyle(.borderlessButton)
                        .fixedSize()
                    }
                    TextField("255.255.255.0", text: $netmask)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.body, design: .monospaced))
                        .onChange(of: netmask) { _, _ in
                            syncDHCPPoolIfNeeded(forceIfEmptyOrInvalid: true)
                        }
                }

                if supportsVLAN {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("VLAN ID")
                            .font(.callout.weight(.medium))
                        if isMain {
                            Text("1（主网络固定为 VLAN 1）")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        } else {
                            TextField("9 ~ 4000", text: $vlanIDText)
                                .textFieldStyle(.roundedBorder)
                                .monospacedDigit()
                        }
                    }
                }

                Toggle("启用客户端隔离 (AP/VLAN Isolation)", isOn: $isolate)

                if !isMain {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("WAN 访问限制策略")
                            .font(.callout.weight(.medium))
                        Picker("WAN 访问策略", selection: $wanAccessMode) {
                            ForEach(NetworkWANAccessMode.allCases) { mode in
                                Text(localizedDisplayString(mode.title)).tag(mode)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.segmented)

                        if wanAccessMode == .blockWANSubnet && !viewModel.wanInfoSummary.isEmpty {
                            Text("提示：该子网设备将无法访问当前 WAN 上级网段 (\(viewModel.wanInfoSummary))。")
                                .font(.caption)
                                .foregroundStyle(.orange)
                        }
                    }
                }

                if !viewModel.bindablePorts.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("绑定物理端口")
                            .font(.callout.weight(.medium))
                        ForEach(viewModel.bindablePorts) { port in
                            Toggle(
                                "\(port.silk) (\(port.name))",
                                isOn: Binding(
                                    get: { bindPorts.contains(port.name) },
                                    set: { isSelected in
                                        if isSelected {
                                            bindPorts.insert(port.name)
                                        } else {
                                            bindPorts.remove(port.name)
                                        }
                                    }
                                )
                            )
                        }
                    }
                }
            }
        }
    }

    private var dhcpSettingsCard: some View {
        SectionCardView(
            title: "DHCP 服务器",
            systemImage: "server.rack",
            showsContent: dhcpEnable,
            headerAccessory: {
                Toggle("启用 DHCP 服务器", isOn: $dhcpEnable)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .onChange(of: dhcpEnable) { _, enabledNow in
                        if enabledNow {
                            syncDHCPPoolIfNeeded(forceIfEmptyOrInvalid: true)
                        }
                    }
            }
        ) {
            VStack(alignment: .leading, spacing: 12) {
                if dhcpEnable {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("起始 IP 地址")
                                .font(.callout.weight(.medium))
                            TextField("192.168.8.100", text: $dhcpStartIP)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(.body, design: .monospaced))
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text("结束 IP 地址")
                                .font(.callout.weight(.medium))
                            TextField("192.168.8.249", text: $dhcpEndIP)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(.body, design: .monospaced))
                        }
                    }

                    DisclosureGroup("高级 DHCP 选项", isExpanded: $showAdvancedDHCP) {
                        VStack(alignment: .leading, spacing: 10) {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text("租约时间（分钟）")
                                        .font(.callout.weight(.medium))
                                    Spacer()
                                    Menu("预设时长") {
                                        ForEach(NetworkVLANHelpers.leasePresetsMinutes, id: \.self) { mins in
                                            Button(NetworkVLANHelpers.leaseLabel(forMinutes: mins)) {
                                                leaseMinutesText = String(mins)
                                            }
                                        }
                                    }
                                    .menuStyle(.borderlessButton)
                                    .fixedSize()
                                }
                                TextField("720 (范围 2 ~ 71582788)", text: $leaseMinutesText)
                                    .textFieldStyle(.roundedBorder)
                                    .monospacedDigit()
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                Text("默认网关（Option 3，可选）")
                                    .font(.callout.weight(.medium))
                                TextField("留空则默认使用路由器本机地址", text: $gateway)
                                    .textFieldStyle(.roundedBorder)
                                    .font(.system(.body, design: .monospaced))
                            }

                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("DNS 1（可选）")
                                        .font(.callout.weight(.medium))
                                    TextField("例如 223.5.5.5", text: $dns1)
                                        .textFieldStyle(.roundedBorder)
                                        .font(.system(.body, design: .monospaced))
                                }
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("DNS 2（可选）")
                                        .font(.callout.weight(.medium))
                                    TextField("例如 119.29.29.29", text: $dns2)
                                        .textFieldStyle(.roundedBorder)
                                        .font(.system(.body, design: .monospaced))
                                }
                            }

                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text("LPR 打印服务器（最多 5 个，可选）")
                                        .font(.callout.weight(.medium))
                                    Spacer()
                                    if lprEntries.count < 5 {
                                        Button {
                                            lprEntries.append(EditableLPREntry(address: ""))
                                        } label: {
                                            Label("添加", systemImage: "plus")
                                                .font(.caption)
                                        }
                                        .buttonStyle(.bordered)
                                    }
                                }
                                ForEach($lprEntries) { $entry in
                                    HStack {
                                        TextField("LPR IPv4 地址", text: $entry.address)
                                            .textFieldStyle(.roundedBorder)
                                        Button(role: .destructive) {
                                            lprEntries.removeAll { $0.id == entry.id }
                                        } label: {
                                            Image(systemName: "trash")
                                        }
                                        .buttonStyle(.bordered)
                                        .accessibilityLabel("删除 LPR 服务器")
                                    }
                                }
                            }
                        }
                        .padding(.top, 8)
                    }
                }
            }
        }
    }

    private func loadInitialDraft() {
        validationError = nil
        if let subnet = editingSubnet {
            displayName = subnet.displayName
            enabled = subnet.enabled
            ip = subnet.ip
            netmask = subnet.netmask.isEmpty ? "255.255.255.0" : subnet.netmask
            vlanIDText = String(subnet.vlanID)
            isolate = subnet.isolate
            wanAccessMode = subnet.wanAccessMode
            bindPorts = Set(subnet.bindPorts)
            dhcpEnable = subnet.dhcpEnable
            dhcpStartIP = subnet.dhcpStartIP
            dhcpEndIP = subnet.dhcpEndIP
            leaseMinutesText = String(NetworkVLANHelpers.leaseMinutes(fromWire: subnet.leasetime))
            gateway = subnet.gateway
            dns1 = subnet.dns.count > 0 ? subnet.dns[0] : ""
            dns2 = subnet.dns.count > 1 ? subnet.dns[1] : ""
            lprEntries = subnet.lpr.map { EditableLPREntry(address: $0) }
            showAdvancedDHCP = !subnet.gateway.isEmpty || !subnet.dns.isEmpty || !subnet.lpr.isEmpty
        } else {
            let usedIDs = Set(viewModel.subnets.map(\.vlanID))
            let nextVLANID = (9...4000).first { !usedIDs.contains($0) } ?? 20
            displayName = ""
            enabled = true
            ip = ""
            netmask = "255.255.255.0"
            vlanIDText = String(nextVLANID)
            isolate = false
            wanAccessMode = .unrestricted
            bindPorts = []
            dhcpEnable = true
            dhcpStartIP = ""
            dhcpEndIP = ""
            leaseMinutesText = "720"
            gateway = ""
            dns1 = ""
            dns2 = ""
            lprEntries = []
            showAdvancedDHCP = false
        }
    }

    private func syncDHCPPoolIfNeeded(forceIfEmptyOrInvalid: Bool) {
        guard dhcpEnable else { return }
        let trimmedIP = ip.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedMask = netmask.trimmingCharacters(in: .whitespacesAndNewlines)
        guard NetworkVLANHelpers.validateNetmask(trimmedMask, forIP: trimmedIP) == nil,
              NetworkValidation.isPrivateGatewayIPv4(trimmedIP)
        else {
            return
        }

        let currentStart = dhcpStartIP.trimmingCharacters(in: .whitespacesAndNewlines)
        let currentEnd = dhcpEndIP.trimmingCharacters(in: .whitespacesAndNewlines)
        let currentValid = !currentStart.isEmpty
            && !currentEnd.isEmpty
            && NetworkValidation.isIPv4(currentStart, inSubnetIP: trimmedIP, netmask: trimmedMask)
            && NetworkValidation.isIPv4(currentEnd, inSubnetIP: trimmedIP, netmask: trimmedMask)

        if currentValid && !forceIfEmptyOrInvalid {
            return
        }
        if !currentValid, let pool = NetworkVLANHelpers.computeDHCPPool(ip: trimmedIP, netmask: trimmedMask) {
            dhcpStartIP = pool.startIP
            dhcpEndIP = pool.endIP
        }
    }

    private func submit() async {
        let parsedVLANID = isMain ? 1 : (Int(vlanIDText.trimmingCharacters(in: .whitespacesAndNewlines)) ?? -1)
        let parsedLeaseMinutes = Int(leaseMinutesText.trimmingCharacters(in: .whitespacesAndNewlines)) ?? -1

        if let error = NetworkVLANHelpers.validateSubnetDraft(
            isCustom: isCustom,
            isMain: isMain,
            supportsVLAN: supportsVLAN,
            displayName: displayName,
            ip: ip,
            netmask: netmask,
            vlanID: parsedVLANID,
            dhcpEnable: dhcpEnable,
            dhcpStartIP: dhcpStartIP,
            dhcpEndIP: dhcpEndIP,
            leaseMinutes: parsedLeaseMinutes,
            gateway: gateway,
            dns1: dns1,
            dns2: dns2,
            lprList: lprEntries.map(\.address),
            existingSubnets: viewModel.subnets,
            editingOriginalVLANID: editingSubnet?.vlanID
        ) {
            validationError = error
            return
        }

        validationError = nil
        let trimmedIP = ip.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedMask = netmask.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedGateway = gateway.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDNS = [dns1, dns2].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        let trimmedLPR = lprEntries.map { $0.address.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        let wireLease = NetworkVLANHelpers.wireLeaseTime(fromMinutes: parsedLeaseMinutes)
        let orderedBindPorts = viewModel.bindablePorts.map(\.name).filter { bindPorts.contains($0) }

        let success: Bool
        if let editingSubnet {
            if editingSubnet.isFixedSubnet {
                let params = NetworkSetFixedSubnetParams(
                    displayName: editingSubnet.displayName,
                    ip: trimmedIP,
                    gateway: trimmedGateway,
                    netmask: trimmedMask,
                    dhcpEnable: dhcpEnable,
                    leasetime: wireLease,
                    isolate: isolate,
                    dns: trimmedDNS,
                    lpr: trimmedLPR,
                    dhcpStartIP: dhcpStartIP.trimmingCharacters(in: .whitespacesAndNewlines),
                    dhcpEndIP: dhcpEndIP.trimmingCharacters(in: .whitespacesAndNewlines),
                    bindPorts: orderedBindPorts,
                    enabled: editingSubnet.isMain ? nil : enabled,
                    vlanID: editingSubnet.isMain ? nil : parsedVLANID,
                    transferEnable: editingSubnet.isMain ? nil : editingSubnet.transferEnable,
                    wanAccessMode: editingSubnet.isMain ? nil : wanAccessMode.rawValue
                )
                success = await viewModel.saveFixedSubnet(params, previousMainIP: editingSubnet.isMain ? editingSubnet.ip : nil)
            } else {
                let trimmedNewName = String(displayName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(32))
                let params = NetworkUpdateCustomSubnetParams(
                    name: editingSubnet.displayName,
                    displayName: trimmedNewName,
                    ip: trimmedIP,
                    gateway: trimmedGateway,
                    netmask: trimmedMask,
                    vlanID: parsedVLANID,
                    wanAccessMode: wanAccessMode.rawValue,
                    dhcpEnable: dhcpEnable,
                    leasetime: wireLease,
                    isolate: isolate,
                    dns: trimmedDNS,
                    lpr: trimmedLPR,
                    transferEnable: editingSubnet.transferEnable,
                    dhcpStartIP: dhcpStartIP.trimmingCharacters(in: .whitespacesAndNewlines),
                    dhcpEndIP: dhcpEndIP.trimmingCharacters(in: .whitespacesAndNewlines),
                    bindPorts: orderedBindPorts
                )
                success = await viewModel.updateCustomSubnet(params)
            }
        } else {
            let trimmedName = String(displayName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(32))
            let params = NetworkAddCustomSubnetParams(
                name: trimmedName,
                ip: trimmedIP,
                gateway: trimmedGateway,
                netmask: trimmedMask,
                vlanID: parsedVLANID,
                wanAccessMode: wanAccessMode.rawValue,
                dhcpEnable: dhcpEnable,
                leasetime: wireLease,
                isolate: isolate,
                dns: trimmedDNS,
                lpr: trimmedLPR,
                transferEnable: 0,
                dhcpStartIP: dhcpStartIP.trimmingCharacters(in: .whitespacesAndNewlines),
                dhcpEndIP: dhcpEndIP.trimmingCharacters(in: .whitespacesAndNewlines),
                bindPorts: orderedBindPorts
            )
            success = await viewModel.addCustomSubnet(params)
        }

        if success {
            dismiss()
        }
    }
}

// MARK: - Static Bind Editor Sheet

private enum NetworkStaticBindEditorContext: Identifiable {
    case add
    case edit(NetworkVLANStaticBindEntry)

    var id: String {
        switch self {
        case .add: return "add-static-bind"
        case .edit(let entry): return "edit-\(entry.id)"
        }
    }
}

private struct NetworkStaticBindEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    let context: NetworkStaticBindEditorContext
    let systemInfo: SystemInfoResponse?
    @Bindable var viewModel: NetworkF29ViewModel

    @State private var mac: String = ""
    @State private var ip: String = ""
    @State private var hostname: String = ""
    @State private var name: String = ""
    @State private var validationError: String?

    private var editingEntry: NetworkVLANStaticBindEntry? {
        if case .edit(let entry) = context { return entry }
        return nil
    }

    private var isEditing: Bool {
        editingEntry != nil
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(isEditing ? "编辑静态 IP 保留" : "添加静态 IP 保留")
                    .font(.title3.weight(.semibold))
                Spacer()
            }
            .padding()

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let validationError {
                        NetworkWarningBanner(
                            tone: .critical,
                            title: "参数校验未通过",
                            message: validationError
                        )
                    }

                    if !isEditing && !viewModel.availableClients.isEmpty {
                        HStack {
                            Text("从已发现客户端快速填充：")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                            Menu("选择客户端") {
                                ForEach(viewModel.availableClients) { client in
                                    let detail = client.ip.isEmpty ? client.normalizedMAC : client.ip
                                    Button("\(client.displayName) (\(detail))") {
                                        mac = client.normalizedMAC
                                        if !client.ip.isEmpty {
                                            ip = client.ip
                                        }
                                        if let alias = client.alias, !alias.isEmpty {
                                            name = alias
                                        } else if !client.name.isEmpty {
                                            name = client.name
                                        }
                                    }
                                }
                            }
                            .menuStyle(.borderlessButton)
                        }
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("MAC 地址")
                            .font(.callout.weight(.medium))
                        TextField("AA:BB:CC:DD:EE:FF", text: $mac)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(.body, design: .monospaced))
                            .disabled(isEditing)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("预留 IP 地址")
                            .font(.callout.weight(.medium))
                        TextField("例如 192.168.8.120", text: $ip)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(.body, design: .monospaced))
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("主机名（可选）")
                            .font(.callout.weight(.medium))
                        TextField("2~63 位字母、数字或连字符", text: $hostname)
                            .textFieldStyle(.roundedBorder)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("备注名称（可选）")
                            .font(.callout.weight(.medium))
                        TextField("最多 32 个字符", text: $name)
                            .textFieldStyle(.roundedBorder)
                    }
                }
                .padding()
            }

            Divider()

            HStack {
                Spacer()
                Button("取消") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                SaveActionButton(
                    title: isEditing ? "保存" : "添加",
                    savingTitle: "正在提交...",
                    isSaving: viewModel.isSavingStaticBind
                ) {
                    await submit()
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(minWidth: 460, minHeight: 420)
        .onAppear {
            if let entry = editingEntry {
                mac = entry.normalizedMAC
                ip = entry.ip
                hostname = entry.hostname ?? ""
                name = entry.name ?? ""
            }
        }
    }

    private func submit() async {
        let routerIP = viewModel.effectiveMainRouterIP ?? ""
        let netmask = viewModel.effectiveMainNetmask ?? ""

        if let error = NetworkVLANHelpers.validateStaticBindDraft(
            mac: mac,
            ip: ip,
            hostname: hostname,
            name: name,
            routerIP: routerIP,
            netmask: netmask,
            existingEntries: viewModel.staticBindList,
            isEditing: isEditing
        ) {
            validationError = error
            return
        }

        validationError = nil
        let success: Bool
        if isEditing {
            success = await viewModel.setStaticBind(
                mac: mac,
                ip: ip,
                hostname: hostname,
                name: name,
                systemInfo: systemInfo
            )
        } else {
            success = await viewModel.addStaticBind(
                mac: mac,
                ip: ip,
                hostname: hostname,
                name: name,
                systemInfo: systemInfo
            )
        }
        if success {
            dismiss()
        }
    }
}
