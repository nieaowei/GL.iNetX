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
            .navigationTitle(L10n.verbatim("EasyMesh"))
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
            .alert(L10n.Wireless.EasyMesh.turnOffEasymesh, isPresented: $showDisableConfirm) {
                Button(L10n.Common.cancel, role: .cancel) {}
                Button(L10n.Wireless.EasyMesh.turnOff, role: .destructive) {
                    Task {
                        _ = await viewModel.saveMeshConfig(enabled: false, mode: viewModel.selectedMeshMode)
                    }
                }
            } message: {
                Text(L10n.Wireless.EasyMesh.disablingResettingEasymeshWillDissolve)
            }
            .alert(
                L10n.Wireless.EasyMesh.renameNode,
                isPresented: Binding(
                    get: { renamingNode != nil },
                    set: { if !$0 { renamingNode = nil } }
                )
            ) {
                TextField(L10n.Wireless.EasyMesh.nodeName132Characters, text: $renameDraft)
                Button(L10n.Common.cancel, role: .cancel) { renamingNode = nil }
                Button(L10n.Common.save) {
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
                Text(L10n.Wireless.EasyMesh.enterNewMeshNodeName)
            }
            .alert(
                L10n.Wireless.EasyMesh.upgradeFirmwareForNode(upgradingNode?.displayName ?? ""),
                isPresented: Binding(
                    get: { upgradingNode != nil },
                    set: { if !$0 { upgradingNode = nil } }
                )
            ) {
                Button(L10n.Common.cancel, role: .cancel) { upgradingNode = nil }
                Button(L10n.Wireless.EasyMesh.upgrade) {
                    if let target = upgradingNode {
                        upgradingNode = nil
                        Task {
                            _ = await viewModel.upgradeNodeFirmware(mac: target.mac)
                        }
                    }
                }
            } message: {
                Text(L10n.Wireless.EasyMesh.subNodesWillDownloadFirmware)
            }
            .alert(
                L10n.Wireless.EasyMesh.removeNodeFormatted(removingNode?.displayName ?? ""),
                isPresented: Binding(
                    get: { removingNode != nil },
                    set: { if !$0 { removingNode = nil } }
                )
            ) {
                Button(L10n.Common.cancel, role: .cancel) { removingNode = nil }
                Button(L10n.Wireless.EasyMesh.remove, role: .destructive) {
                    if let target = removingNode {
                        removingNode = nil
                        Task {
                            _ = await viewModel.removeNodes(macs: [target.mac])
                        }
                    }
                }
            } message: {
                Text(L10n.Wireless.EasyMesh.nodeWillRemovedCurrentEasymesh)
            }
            .alert(
                L10n.Wireless.EasyMesh.rebootNodeFormatted(rebootingNode?.displayName ?? ""),
                isPresented: Binding(
                    get: { rebootingNode != nil },
                    set: { if !$0 { rebootingNode = nil } }
                )
            ) {
                Button(L10n.Common.cancel, role: .cancel) { rebootingNode = nil }
                Button(L10n.Common.reboot, role: .destructive) {
                    if let target = rebootingNode {
                        rebootingNode = nil
                        Task {
                            _ = await viewModel.rebootNodes(macs: [target.mac])
                        }
                    }
                }
            } message: {
                Text(L10n.Wireless.EasyMesh.nodeItsConnectedClientsWill)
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
            title: L10n.Wireless.EasyMesh.easymeshConfiguration,
            systemImage: "point.3.connected.trianglepath.dotted",
            subtitle: L10n.Wireless.EasyMesh.configureRouterMainRouterController
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    StatusBadgeView(
                        text: isMeshEnabled ? L10n.Common.enabled : L10n.Common.disabledV2,
                        tone: isMeshEnabled ? .positive : .neutral
                    )
                    if let config = viewModel.meshConfig {
                        StatusBadgeView(text: config.normalizedMode.title, tone: .accent)
                    }
                    Spacer()
                }

                HStack {
                    Text(L10n.Wireless.EasyMesh.deviceRole)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Picker(L10n.Wireless.EasyMesh.deviceRole, selection: $viewModel.selectedMeshMode) {
                        ForEach(MeshMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 300)
                }

                if let resetIP = viewModel.lastMeshResetIP, !resetIP.isEmpty {
                    KeyValueRow(label: L10n.Wireless.EasyMesh.adminIpAfterReset, value: resetIP, monospaced: true)
                }

                HStack {
                    if isMeshEnabled {
                        Button(L10n.Wireless.EasyMesh.disableResetMesh, role: .destructive) {
                            showDisableConfirm = true
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.isSavingMeshConfig)
                    }

                    Spacer()

                    SaveActionButton(
                        title: isMeshEnabled ? L10n.Wireless.EasyMesh.applyRoleSettings : L10n.Wireless.EasyMesh.enableEasymesh,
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
            title: L10n.Wireless.EasyMesh.lanInformation,
            systemImage: "network",
            subtitle: L10n.Wireless.EasyMesh.currentMeshNetworkLanAddress
        ) {
            VStack(alignment: .leading, spacing: 8) {
                if let ip = lan.ip, !ip.isEmpty {
                    KeyValueRow(label: "LAN IP", value: ip, monospaced: true)
                }
                if let mask = lan.mask {
                    KeyValueRow(label: L10n.Wireless.EasyMesh.subnetPrefix, value: "/\(mask)", monospaced: true)
                }
                if let gateway = lan.gateway, !gateway.isEmpty {
                    KeyValueRow(label: L10n.Wireless.EasyMesh.gateway, value: gateway, monospaced: true)
                }
                KeyValueRow(
                    label: L10n.Common.dnsServer,
                    value: lan.dns.isEmpty ? L10n.Common.none : lan.dns.joined(separator: ", "),
                    monospaced: true
                )
            }
        }
    }

    private var disabledEmptyStateCard: some View {
        SectionCardView(
            title: L10n.Wireless.EasyMesh.easymeshIsCurrentlyDisabled,
            systemImage: "wifi.exclamationmark",
            subtitle: L10n.Wireless.EasyMesh.routerHasNotJoinedCreated
        ) {
            VStack(alignment: .leading, spacing: 8) {
                Text(L10n.Wireless.EasyMesh.selectDeviceRoleAboveClick)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var meshStatusCard: some View {
        SectionCardView(
            title: L10n.Wireless.EasyMesh.networkingStatus,
            systemImage: "waveform.path.ecg",
            subtitle: L10n.Wireless.EasyMesh.realTimeInitializationBackhaulLink
        ) {
            VStack(alignment: .leading, spacing: 8) {
                let status = viewModel.meshConnectionStatus
                FlowLayout(spacing: 8, lineSpacing: 6) {
                    StatusBadgeView(
                        text: status?.initialized == true ? L10n.Wireless.EasyMesh.meshServiceReady : L10n.Wireless.EasyMesh.initializing,
                        tone: status?.initialized == true ? .positive : .warning
                    )
                    if let optState = status?.topologyOptimization?.state, !optState.isEmpty {
                        StatusBadgeView(
                            text: L10n.Wireless.EasyMesh.topologyOptimization(optState),
                            tone: optState == "idle" ? .neutral : .accent
                        )
                    }
                    if let pairing = status?.pairingStatus, !pairing.isEmpty {
                        StatusBadgeView(text: L10n.Wireless.EasyMesh.pairing(pairing), tone: .accent)
                    }
                }

                if let conn = status?.connection {
                    KeyValueRow(label: L10n.Wireless.EasyMesh.backhaulConnectionStatus, value: conn.status ?? "-")
                    if let type = conn.type, !type.isEmpty {
                        KeyValueRow(label: L10n.Wireless.EasyMesh.backhaulLinkType, value: type)
                    }
                    if let signal = conn.signal {
                        KeyValueRow(label: L10n.Wireless.EasyMesh.backhaulSignalStrength, value: "\(signal) dBm", monospaced: true)
                    }
                }

                if let code = status?.onbdCode?.code, !code.isEmpty {
                    let remainText = status?.onbdCode?.remain.map { L10n.Wireless.EasyMesh.sRemaining($0) } ?? ""
                    KeyValueRow(label: L10n.Wireless.EasyMesh.pairingCode, value: "\(code)\(remainText)", monospaced: true)
                }

                if let cntrMac = status?.cntrMac, !cntrMac.isEmpty {
                    KeyValueRow(label: L10n.Wireless.EasyMesh.mainRouterMac, value: cntrMac, monospaced: true)
                }
            }
        }
    }

    private var meshTopologyCard: some View {
        SectionCardView(
            title: L10n.Wireless.EasyMesh.meshTopologyNodes,
            systemImage: "square.grid.3x3.topleft.filled",
            subtitle: L10n.Wireless.EasyMesh.viewMainSubNodeHierarchy
        ) {
            VStack(alignment: .leading, spacing: 12) {
                FlowLayout(spacing: 10, lineSpacing: 8) {
                    if isControllerMode {
                        Button {
                            showOnboardingSheet = true
                        } label: {
                            Label(L10n.Wireless.EasyMesh.scanToAddNode, systemImage: "plus.circle")
                        }
                        .buttonStyle(.borderedProminent)

                        if viewModel.topologySonNodesCount > 1 {
                            Button {
                                Task {
                                    _ = await viewModel.startTopologyOptimization()
                                }
                            } label: {
                                Label(L10n.Wireless.EasyMesh.optimizeTopology, systemImage: "wand.and.stars")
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
                        Label(L10n.Wireless.EasyMesh.checkNodeFirmware, systemImage: "arrow.down.circle")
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
                    Text(L10n.Wireless.EasyMesh.noMeshTopologyNodesAvailable)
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
                            text: isRoot ? L10n.Common.primaryNode : L10n.Wireless.EasyMesh.agentL(item.level),
                            tone: isRoot ? .accent : .neutral
                        )
                        StatusBadgeView(
                            text: node.online ? L10n.Common.online : L10n.Common.offline,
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
                        Text(L10n.verbatim("MAC: \(node.mac)"))
                            .monospaced()
                            .textSelection(.enabled)
                        if let ip = node.ip, !ip.isEmpty {
                            Text(L10n.verbatim("IP: \(ip)"))
                                .monospaced()
                                .textSelection(.enabled)
                        }
                        if let model = node.model, !model.isEmpty {
                            Text(L10n.Wireless.EasyMesh.model(model))
                        }
                        if let fw = node.firmwareVersion, !fw.isEmpty {
                            Text(L10n.Wireless.EasyMesh.firmware(fw))
                                .monospacedDigit()
                        }
                        Text(L10n.Wireless.EasyMesh.clients(node.clients.count))
                            .monospacedDigit()
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)

                    if let parentName = item.parentName {
                        Text(L10n.Wireless.EasyMesh.upstreamNode(parentName))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    if let upgradeProgress {
                        HStack(spacing: 8) {
                            StatusBadgeView(
                                text: L10n.Wireless.EasyMesh.upgradeStatus(upgradeProgress.statusDescription),
                                tone: upgradeProgress.isInProgress ? .warning : .accent
                            )
                            if let percent = upgradeProgress.percent {
                                ProgressView(value: Double(min(max(percent, 0), 100)), total: 100)
                                    .frame(width: 120)
                            }
                        }
                    } else if let fwItem, fwItem.hasUpdate, let newVersion = fwItem.newVersion {
                        HStack(spacing: 8) {
                            StatusBadgeView(text: L10n.Wireless.EasyMesh.newFirmwareAvailable(newVersion), tone: .warning)
                            Button(L10n.Wireless.EasyMesh.upgradeFirmware, action: onUpgrade)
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
                            L10n.verbatim("LED"),
                            isOn: Binding(
                                get: { ledEnabled },
                                set: { onToggleLED($0) }
                            )
                        )
                        .toggleStyle(.switch)
                        .disabled(isRunningMeshAction || !node.online)
                    }

                    Button(L10n.Common.rename, action: onRename)
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(isRunningMeshAction)

                    if !isRoot {
                        Button(L10n.Common.restart, action: onReboot)
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(isRunningMeshAction || !node.online)

                        Button(L10n.Common.remove, role: .destructive, action: onRemove)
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
            Button(L10n.Common.copyMacAddress) {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(node.mac, forType: .string)
            }
            if let ip = node.ip, !ip.isEmpty {
                Button(L10n.Common.copyIpAddress) {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(ip, forType: .string)
                }
            }
            Divider()
            Button(L10n.Common.rename, action: onRename)
            if !isRoot {
                if node.online {
                    Button(L10n.Wireless.EasyMesh.rebootNode, action: onReboot)
                }
                Button(L10n.Wireless.EasyMesh.removeNode, role: .destructive, action: onRemove)
            }
        }
    }
}
