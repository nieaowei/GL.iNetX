import SwiftUI

struct EasyMeshView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: WirelessViewModel

    @State private var showOnboardingSheet = false
    @State private var showDisableConfirm = false
    @State private var renamingNode: MeshTopologyNode?
    @State private var renameDraft = ""
    @State private var removingNode: MeshTopologyNode?
    @State private var rebootingNode: MeshTopologyNode?
    @State private var upgradingNode: MeshTopologyNode?

    private var hasConfig: Bool {
        viewModel.meshConfig != nil
    }

    private var reloadTrigger: WirelessReloadTrigger {
        WirelessReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var isMeshEnabled: Bool {
        viewModel.meshConfig?.enabled == true
    }

    private var isControllerMode: Bool {
        viewModel.meshConfig?.normalizedMode == .controller
    }

    var body: some View {
        mainContent
            .navigationTitle("EasyMesh")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    ToolbarRefreshControls(isRefreshing: viewModel.isLoadingMesh) {
                        await viewModel.loadEasyMesh()
                    }
                }
            }
            .task(id: reloadTrigger) {
                if case .connecting = appViewModel.connectionState { return }
                await viewModel.loadEasyMesh()
            }
            .sheet(isPresented: $showOnboardingSheet) {
                EasyMeshOnboardingSheet(viewModel: viewModel)
            }
            .alert("确认关闭 EasyMesh？", isPresented: $showDisableConfirm) {
                Button("取消", role: .cancel) {}
                Button("确认关闭", role: .destructive) {
                    Task {
                        _ = await viewModel.saveMeshConfig(enabled: false, mode: viewModel.selectedMeshMode)
                    }
                }
            } message: {
                Text("关闭或重置 EasyMesh 将解散当前 Mesh 组网；若当前设备为子节点，可能恢复为独立路由器并更改管理 IP。")
            }
            .alert(
                "重命名节点",
                isPresented: Binding(
                    get: { renamingNode != nil },
                    set: { if !$0 { renamingNode = nil } }
                )
            ) {
                TextField("节点名称（1–32 字符）", text: $renameDraft)
                Button("取消", role: .cancel) { renamingNode = nil }
                Button("保存") {
                    if let target = renamingNode {
                        let trimmed = renameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                        renamingNode = nil
                        guard !trimmed.isEmpty else { return }
                        Task {
                            _ = await viewModel.setNodeName(mac: target.mac, name: String(trimmed.prefix(32)))
                        }
                    }
                }
                .disabled(renameDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            } message: {
                Text("请输入新的 Mesh 节点名称（1–32 字符）。")
            }
            .alert(
                "确认升级节点 \(upgradingNode?.displayName ?? "") 固件？",
                isPresented: Binding(
                    get: { upgradingNode != nil },
                    set: { if !$0 { upgradingNode = nil } }
                )
            ) {
                Button("取消", role: .cancel) { upgradingNode = nil }
                Button("确认升级") {
                    if let target = upgradingNode {
                        upgradingNode = nil
                        Task {
                            _ = await viewModel.upgradeNodeFirmware(mac: target.mac)
                        }
                    }
                }
            } message: {
                Text("升级期间子节点将下载固件并自动重启，过程可能需要数分钟，请勿断电。")
            }
            .alert(
                "确认移除节点 \(removingNode?.displayName ?? "")？",
                isPresented: Binding(
                    get: { removingNode != nil },
                    set: { if !$0 { removingNode = nil } }
                )
            ) {
                Button("取消", role: .cancel) { removingNode = nil }
                Button("确认移除", role: .destructive) {
                    if let target = removingNode {
                        removingNode = nil
                        Task {
                            _ = await viewModel.removeNodes(macs: [target.mac])
                        }
                    }
                }
            } message: {
                Text("该节点将从当前 EasyMesh 网络中移除并恢复未配对状态。")
            }
            .alert(
                "确认重启节点 \(rebootingNode?.displayName ?? "")？",
                isPresented: Binding(
                    get: { rebootingNode != nil },
                    set: { if !$0 { rebootingNode = nil } }
                )
            ) {
                Button("取消", role: .cancel) { rebootingNode = nil }
                Button("确认重启", role: .destructive) {
                    if let target = rebootingNode {
                        rebootingNode = nil
                        Task {
                            _ = await viewModel.rebootNodes(macs: [target.mac])
                        }
                    }
                }
            } message: {
                Text("重启期间该节点及其下挂客户端将短暂断网。")
            }
    }

    private var mainContent: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingMesh && !hasConfig && !viewModel.isMeshGracefullyDisabled,
            errorMessage: viewModel.isMeshGracefullyDisabled ? nil : viewModel.meshErrorMessage,
            retryAction: {
                await viewModel.loadEasyMesh()
            }
        ) {
            PageScrollContainer(maxWidth: .standard) {
                meshConfigCard

                if let lanStatus = viewModel.meshLANStatus {
                    meshLANCard(lanStatus)
                }

                if viewModel.isMeshGracefullyDisabled || !isMeshEnabled {
                    disabledEmptyStateCard
                } else {
                    meshStatusCard
                    meshTopologyCard
                }
            }
        }
    }

    private var meshConfigCard: some View {
        SectionCardView(
            title: "EasyMesh 组网配置",
            systemImage: "point.3.connected.trianglepath.dotted",
            subtitle: "配置路由器作为主路由 (Controller) 或 Mesh 子节点 (Agent)"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    StatusBadgeView(
                        text: isMeshEnabled ? "已启用" : "未启用",
                        tone: isMeshEnabled ? .positive : .neutral
                    )
                    if let config = viewModel.meshConfig {
                        StatusBadgeView(text: config.normalizedMode.title, tone: .accent)
                    }
                    Spacer()
                }

                HStack {
                    Text("设备角色")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Picker("设备角色", selection: $viewModel.selectedMeshMode) {
                        ForEach(MeshMode.allCases) { mode in
                            Text(localizedDisplayString(mode.title)).tag(mode)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 300)
                }

                if let resetIP = viewModel.lastMeshResetIP, !resetIP.isEmpty {
                    KeyValueRow(label: "重置后管理 IP", value: resetIP, monospaced: true)
                }

                HStack {
                    if isMeshEnabled {
                        Button("关闭 / 重置 Mesh", role: .destructive) {
                            showDisableConfirm = true
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.isSavingMeshConfig)
                    }

                    Spacer()

                    SaveActionButton(
                        title: isMeshEnabled ? "应用角色设置" : "启用 EasyMesh",
                        isSaving: viewModel.isSavingMeshConfig
                    ) {
                        _ = await viewModel.saveMeshConfig(enabled: true, mode: viewModel.selectedMeshMode)
                    }
                }
            }
        }
    }

    private func meshLANCard(_ lan: MeshLANStatusResponse) -> some View {
        SectionCardView(
            title: "LAN 网络信息",
            systemImage: "network",
            subtitle: "当前 Mesh 网络局域网地址、前缀、网关与 DNS 配置"
        ) {
            VStack(alignment: .leading, spacing: 8) {
                if let ip = lan.ip, !ip.isEmpty {
                    KeyValueRow(label: "LAN IP", value: ip, monospaced: true)
                }
                if let mask = lan.mask {
                    KeyValueRow(label: "子网前缀", value: "/\(mask)", monospaced: true)
                }
                if let gateway = lan.gateway, !gateway.isEmpty {
                    KeyValueRow(label: "网关", value: gateway, monospaced: true)
                }
                KeyValueRow(
                    label: "DNS 服务器",
                    value: lan.dns.isEmpty ? "无" : lan.dns.joined(separator: ", "),
                    monospaced: true
                )
            }
        }
    }

    private var disabledEmptyStateCard: some View {
        SectionCardView(
            title: "EasyMesh 当前未启用",
            systemImage: "wifi.exclamationmark",
            subtitle: "路由器尚未加入或创建 EasyMesh 网络"
        ) {
            VStack(alignment: .leading, spacing: 8) {
                Text("选择上方的设备角色并点击“启用 EasyMesh”，即可作为主路由组建 Mesh 网络或作为子节点加入现有网络。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var meshStatusCard: some View {
        SectionCardView(
            title: "组网运行状态",
            systemImage: "waveform.path.ecg",
            subtitle: "实时初始化、回程链路、配对与拓扑优化状态"
        ) {
            VStack(alignment: .leading, spacing: 8) {
                let status = viewModel.meshConnectionStatus
                FlowLayout(spacing: 8, lineSpacing: 6) {
                    StatusBadgeView(
                        text: status?.initialized == true ? "Mesh 服务已就绪" : "正在初始化",
                        tone: status?.initialized == true ? .positive : .warning
                    )
                    if let optState = status?.topologyOptimization?.state, !optState.isEmpty {
                        StatusBadgeView(
                            text: "拓扑优化：\(optState)",
                            tone: optState == "idle" ? .neutral : .accent
                        )
                    }
                    if let pairing = status?.pairingStatus, !pairing.isEmpty {
                        StatusBadgeView(text: "配对：\(pairing)", tone: .accent)
                    }
                }

                if let conn = status?.connection {
                    KeyValueRow(label: "回程连接状态", value: conn.status ?? "-")
                    if let type = conn.type, !type.isEmpty {
                        KeyValueRow(label: "回程链路类型", value: type)
                    }
                    if let signal = conn.signal {
                        KeyValueRow(label: "回程信号强度", value: "\(signal) dBm", monospaced: true)
                    }
                }

                if let code = status?.onbdCode?.code, !code.isEmpty {
                    let remainText = status?.onbdCode?.remain.map { "（剩余 \($0) 秒）" } ?? ""
                    KeyValueRow(label: "配对码", value: "\(code)\(remainText)", monospaced: true)
                }

                if let cntrMac = status?.cntrMac, !cntrMac.isEmpty {
                    KeyValueRow(label: "主路由 MAC", value: cntrMac, monospaced: true)
                }
            }
        }
    }

    private var meshTopologyCard: some View {
        SectionCardView(
            title: "Mesh 拓扑与节点管理",
            systemImage: "square.grid.3x3.topleft.filled",
            subtitle: "查看主从节点层级、客户端数、LED 灯控与固件升级"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                FlowLayout(spacing: 10, lineSpacing: 8) {
                    if isControllerMode {
                        Button {
                            showOnboardingSheet = true
                        } label: {
                            Label("扫描添加节点", systemImage: "plus.circle")
                        }
                        .buttonStyle(.borderedProminent)

                        if viewModel.topologySonNodesCount > 1 {
                            Button {
                                Task {
                                    _ = await viewModel.startTopologyOptimization()
                                }
                            } label: {
                                Label("优化拓扑", systemImage: "wand.and.stars")
                            }
                            .buttonStyle(.bordered)
                            .disabled(viewModel.isRunningMeshAction)
                        }
                    }

                    Button {
                        Task {
                            await viewModel.queryFirmwareVersions()
                        }
                    } label: {
                        Label("检查节点固件", systemImage: "arrow.down.circle")
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isRunningMeshAction)

                    if viewModel.isRunningMeshAction {
                        ProgressView().controlSize(.small)
                    }
                }

                let flattened = viewModel.flattenedTopologyNodes
                let upgradeMap = viewModel.upgradeStatusByUpperMAC
                if flattened.isEmpty {
                    Text("暂未获取到 Mesh 拓扑节点。")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                } else {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        ForEach(flattened) { item in
                            let upperMAC = item.node.mac.uppercased()
                            MeshTopologyNodeRowView(
                                item: item,
                                fwItem: viewModel.meshFirmwareVersions[upperMAC],
                                upgradeProgress: upgradeMap[upperMAC],
                                isRunningMeshAction: viewModel.isRunningMeshAction,
                                onToggleLED: { next in
                                    Task {
                                        _ = await viewModel.setNodeLED(mac: item.node.mac, enabled: next)
                                    }
                                },
                                onUpgrade: { upgradingNode = item.node },
                                onRename: {
                                    renameDraft = item.node.nodeName ?? item.node.displayName
                                    renamingNode = item.node
                                },
                                onReboot: { rebootingNode = item.node },
                                onRemove: { removingNode = item.node }
                            )
                        }
                    }
                }
            }
        }
    }
}

private struct MeshTopologyNodeRowView: View {
    let item: FlattenedMeshNode
    let fwItem: MeshFirmwareVersionItem?
    let upgradeProgress: MeshUpgradeProgressItem?
    let isRunningMeshAction: Bool
    let onToggleLED: (Bool) -> Void
    let onUpgrade: () -> Void
    let onRename: () -> Void
    let onReboot: () -> Void
    let onRemove: () -> Void

    @State private var isHovered = false

    var body: some View {
        let node = item.node
        let isRoot = item.level == 0

        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    FlowLayout(spacing: 6, lineSpacing: 4) {
                        Text(node.displayName)
                            .font(.body.weight(.semibold))
                        StatusBadgeView(
                            text: isRoot ? "主节点" : "子节点 L\(item.level)",
                            tone: isRoot ? .accent : .neutral
                        )
                        StatusBadgeView(
                            text: node.online ? "在线" : "离线",
                            tone: node.online ? .positive : .critical
                        )
                        if let conn = node.connection, !conn.isEmpty {
                            StatusBadgeView(text: conn, tone: .neutral)
                        }
                        if let signal = node.signal {
                            StatusBadgeView(text: "\(signal) dBm", tone: .neutral)
                        }
                    }

                    FlowLayout(spacing: 12, lineSpacing: 4) {
                        Text("MAC: \(node.mac)")
                            .monospaced()
                            .textSelection(.enabled)
                        if let ip = node.ip, !ip.isEmpty {
                            Text("IP: \(ip)")
                                .monospaced()
                                .textSelection(.enabled)
                        }
                        if let model = node.model, !model.isEmpty {
                            Text("型号: \(model)")
                        }
                        if let fw = node.firmwareVersion, !fw.isEmpty {
                            Text("固件: \(fw)")
                                .monospacedDigit()
                        }
                        Text("客户端: \(node.clients.count)")
                            .monospacedDigit()
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)

                    if let parentName = item.parentName {
                        Text("上级节点：\(parentName)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    if let upgradeProgress {
                        HStack(spacing: 8) {
                            StatusBadgeView(
                                text: "升级状态：\(upgradeProgress.statusDescription)",
                                tone: upgradeProgress.isInProgress ? .warning : .accent
                            )
                            if let percent = upgradeProgress.percent {
                                ProgressView(value: Double(min(max(percent, 0), 100)), total: 100)
                                    .frame(width: 120)
                            }
                        }
                    } else if let fwItem, fwItem.hasUpdate, let newVersion = fwItem.newVersion {
                        HStack(spacing: 8) {
                            StatusBadgeView(text: "发现新固件：\(newVersion)", tone: .warning)
                            Button("升级固件", action: onUpgrade)
                                .buttonStyle(.borderedProminent)
                                .controlSize(.small)
                                .disabled(isRunningMeshAction)
                        }
                    }
                }

                Spacer()

                HStack(spacing: 8) {
                    if let ledEnabled = node.ledEnabled {
                        Toggle(
                            "LED",
                            isOn: Binding(
                                get: { ledEnabled },
                                set: { onToggleLED($0) }
                            )
                        )
                        .toggleStyle(.switch)
                        .disabled(isRunningMeshAction || !node.online)
                    }

                    Button("重命名", action: onRename)
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(isRunningMeshAction)

                    if !isRoot {
                        Button("重启", action: onReboot)
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(isRunningMeshAction || !node.online)

                        Button("移除", role: .destructive, action: onRemove)
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(isRunningMeshAction)
                    }
                }
            }
        }
        .padding(12)
        .padding(.leading, CGFloat(min(item.level, 4) * 16))
        .background(
            isHovered ? Color.primary.opacity(0.06) : Color.primary.opacity(0.03),
            in: RoundedRectangle(cornerRadius: 8)
        )
        .onHover { hovering in
            if isHovered != hovering {
                isHovered = hovering
            }
        }
        .contextMenu {
            Button("复制 MAC 地址") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(node.mac, forType: .string)
            }
            if let ip = node.ip, !ip.isEmpty {
                Button("复制 IP 地址") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(ip, forType: .string)
                }
            }
            Divider()
            Button("重命名", action: onRename)
            if !isRoot {
                if node.online {
                    Button("重启节点", action: onReboot)
                }
                Button("移除节点", role: .destructive, action: onRemove)
            }
        }
    }
}
