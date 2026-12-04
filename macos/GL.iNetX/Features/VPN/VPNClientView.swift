import SwiftUI
import UniformTypeIdentifiers

private enum VPNClientTab: String, CaseIterable, Identifiable {
    case wireguard = "WireGuard"
    case openvpn = "OpenVPN"

    var id: String { rawValue }
}

enum OVPNAuthPromptMode: Identifiable, Equatable, Sendable {
    case pendingUpload(groupID: Int, groupName: String, check: OVPNClientCheckConfigResponse)
    case editGroup(OVPNClientGroupItem)

    var id: String {
        switch self {
        case .pendingUpload(let groupID, _, _):
            return "pendingUpload-\(groupID)"
        case .editGroup(let group):
            return "editGroup-\(group.groupID)"
        }
    }
}

struct VPNClientView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: VPNViewModel

    @State private var activeTab: VPNClientTab = .wireguard

    // Group management
    @State private var showAddGroupSheet = false
    @State private var newGroupName = ""
    @State private var renameGroupTarget: (id: Int, name: String, isWG: Bool)?
    @State private var renameGroupText = ""

    // File importer
    @State private var showWGFileImporter = false
    @State private var showOVPNFileImporter = false
    @State private var ovpnAuthPromptMode: OVPNAuthPromptMode?
    @State private var ovpnAskpassInput = ""
    @State private var ovpnUsernameInput = ""
    @State private var ovpnPasswordInput = ""

    // Manual WG peer editor
    @State private var showWGPeerEditor = false
    @State private var editingWGPeer: WGClientPeerItem?

    // Rename OVPN config
    @State private var renameOVPNTarget: OVPNClientConfigItem?
    @State private var renameOVPNText = ""

    // Provider credentials
    @State private var providerUsername = ""
    @State private var providerPassword = ""

    // Search & confirmations
    @State private var wgPeerSearch = ""
    @State private var ovpnConfigSearch = ""
    @State private var isGeneratingWGKeypair = false
    @State private var confirmDeleteWGGroup: WGClientGroupItem?
    @State private var confirmLogoutWGGroup: WGClientGroupItem?
    @State private var confirmClearAllWGGroup: WGClientGroupItem?
    @State private var confirmDeleteWGPeer: (groupID: Int, peer: WGClientPeerItem)?
    @State private var confirmDeleteOVPNGroup: OVPNClientGroupItem?
    @State private var confirmClearOVPNCredsGroup: OVPNClientGroupItem?
    @State private var confirmClearAllOVPNGroup: OVPNClientGroupItem?
    @State private var confirmDeleteOVPNConfig: (groupID: Int, item: OVPNClientConfigItem)?

    private var reloadTrigger: VPNReloadTrigger {
        VPNReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var supportsObfuscation: Bool {
        appViewModel.systemInfo?.softwareFeature?.obfuscation == true
    }

    var body: some View {
        Group {
            if activeTab == .wireguard {
                wireGuardBody
            } else {
                openVPNBody
            }
        }
        .navigationTitle("VPN 客户端")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    newGroupName = ""
                    showAddGroupSheet = true
                } label: {
                    Label("新建分组", systemImage: "plus")
                }
                .help(activeTab == .wireguard ? "新建自定义分组" : "新建分组")

                ToolbarRefreshControls(
                    isRefreshing: activeTab == .wireguard ? viewModel.isRefreshingWGClient : viewModel.isRefreshingOVPNClient
                ) {
                    if activeTab == .wireguard {
                        await viewModel.loadWGClientData(isBackgroundRefresh: true)
                    } else {
                        await viewModel.loadOVPNClientData(isBackgroundRefresh: true)
                    }
                }
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            async let wg: Void = viewModel.loadWGClientData()
            async let ovpn: Void = viewModel.loadOVPNClientData()
            _ = await (wg, ovpn)
        }
        .fileImporter(
            isPresented: $showWGFileImporter,
            allowedContentTypes: allowedConfigTypes(includeOVPN: false),
            allowsMultipleSelection: false
        ) { result in
            handleFileImport(result: result, isWireGuard: true)
        }
        .fileImporter(
            isPresented: $showOVPNFileImporter,
            allowedContentTypes: allowedConfigTypes(includeOVPN: true),
            allowsMultipleSelection: false
        ) { result in
            handleFileImport(result: result, isWireGuard: false)
        }
        .sheet(isPresented: $showAddGroupSheet) {
            groupNameSheet(
                title: activeTab == .wireguard ? "新建 WireGuard 分组" : "新建 OpenVPN 分组",
                name: $newGroupName,
                isSaving: activeTab == .wireguard ? viewModel.isSavingWGClient : viewModel.isSavingOVPNClient
            ) {
                let ok: Bool
                if activeTab == .wireguard {
                    ok = await viewModel.addWGGroup(name: newGroupName)
                } else {
                    ok = await viewModel.addOVPNGroup(name: newGroupName)
                }
                if ok {
                    newGroupName = ""
                    showAddGroupSheet = false
                }
            }
        }
        .sheet(isPresented: Binding(
            get: { renameGroupTarget != nil },
            set: { if !$0 { renameGroupTarget = nil } }
        )) {
            if let target = renameGroupTarget {
                groupNameSheet(
                    title: "重命名分组",
                    name: $renameGroupText,
                    isSaving: target.isWG ? viewModel.isSavingWGClient : viewModel.isSavingOVPNClient
                ) {
                    let ok: Bool
                    if target.isWG {
                        ok = await viewModel.renameWGGroup(groupID: target.id, name: renameGroupText, currentName: target.name)
                    } else {
                        ok = await viewModel.updateOVPNGroup(groupID: target.id, groupName: renameGroupText, currentName: target.name)
                    }
                    if ok {
                        renameGroupTarget = nil
                    }
                }
            }
        }
        .sheet(isPresented: $showWGPeerEditor) {
            if let group = viewModel.selectedWGGroup {
                WGClientPeerEditorSheet(
                    viewModel: viewModel,
                    groupID: group.groupID,
                    peer: editingWGPeer,
                    supportsObfuscation: supportsObfuscation
                )
            }
        }
        .sheet(item: $renameOVPNTarget) { item in
            groupNameSheet(
                title: "重命名 OpenVPN 配置",
                name: $renameOVPNText,
                isSaving: viewModel.isSavingOVPNClient
            ) {
                if let group = viewModel.selectedOVPNGroup {
                    let ok = await viewModel.renameOVPNConfig(
                        groupID: group.groupID,
                        clientID: item.clientID,
                        newName: renameOVPNText,
                        currentName: item.name
                    )
                    if ok {
                        renameOVPNTarget = nil
                    }
                }
            }
        }
        .sheet(item: $ovpnAuthPromptMode) { mode in
            ovpnAuthPromptSheet(mode: mode)
        }
        .onChange(of: ovpnAuthPromptMode) { oldValue, newValue in
            if newValue == nil, case .pendingUpload = oldValue {
                viewModel.clearPendingOVPNUpload()
            }
        }
        .confirmationDialog(
            "确认删除 WireGuard 分组？",
            isPresented: Binding(get: { confirmDeleteWGGroup != nil }, set: { if !$0 { confirmDeleteWGGroup = nil } }),
            titleVisibility: .visible,
            presenting: confirmDeleteWGGroup
        ) { group in
            Button("删除「\(group.groupName)」", role: .destructive) {
                confirmDeleteWGGroup = nil
                Task { await viewModel.removeWGGroup(groupID: group.groupID) }
            }
            Button("取消", role: .cancel) { confirmDeleteWGGroup = nil }
        } message: { group in
            Text("将永久删除该分组及其内部的所有节点配置。")
        }
        .confirmationDialog(
            "确认退出服务商账号？",
            isPresented: Binding(get: { confirmLogoutWGGroup != nil }, set: { if !$0 { confirmLogoutWGGroup = nil } }),
            titleVisibility: .visible,
            presenting: confirmLogoutWGGroup
        ) { group in
            Button("退出账号", role: .destructive) {
                confirmLogoutWGGroup = nil
                Task { await viewModel.clearWGUserPass(groupID: group.groupID) }
            }
            Button("取消", role: .cancel) { confirmLogoutWGGroup = nil }
        }
        .confirmationDialog(
            "确认清空分组内所有节点？",
            isPresented: Binding(get: { confirmClearAllWGGroup != nil }, set: { if !$0 { confirmClearAllWGGroup = nil } }),
            titleVisibility: .visible,
            presenting: confirmClearAllWGGroup
        ) { group in
            Button("清空全部", role: .destructive) {
                confirmClearAllWGGroup = nil
                Task { await viewModel.deleteWGPeers(groupID: group.groupID, clearAll: true) }
            }
            Button("取消", role: .cancel) { confirmClearAllWGGroup = nil }
        }
        .confirmationDialog(
            "确认删除节点？",
            isPresented: Binding(get: { confirmDeleteWGPeer != nil }, set: { if !$0 { confirmDeleteWGPeer = nil } }),
            titleVisibility: .visible
        ) {
            if let target = confirmDeleteWGPeer {
                Button("删除「\(target.peer.name)」", role: .destructive) {
                    confirmDeleteWGPeer = nil
                    Task { await viewModel.deleteWGPeers(groupID: target.groupID, peerID: target.peer.peerID, clearAll: false) }
                }
            }
            Button("取消", role: .cancel) { confirmDeleteWGPeer = nil }
        }
        .confirmationDialog(
            "确认删除 OpenVPN 分组？",
            isPresented: Binding(get: { confirmDeleteOVPNGroup != nil }, set: { if !$0 { confirmDeleteOVPNGroup = nil } }),
            titleVisibility: .visible,
            presenting: confirmDeleteOVPNGroup
        ) { group in
            Button("删除「\(group.groupName)」", role: .destructive) {
                confirmDeleteOVPNGroup = nil
                Task { await viewModel.removeOVPNGroup(groupID: group.groupID) }
            }
            Button("取消", role: .cancel) { confirmDeleteOVPNGroup = nil }
        }
        .confirmationDialog(
            "确认清除认证凭据？",
            isPresented: Binding(get: { confirmClearOVPNCredsGroup != nil }, set: { if !$0 { confirmClearOVPNCredsGroup = nil } }),
            titleVisibility: .visible,
            presenting: confirmClearOVPNCredsGroup
        ) { group in
            Button("清除凭据", role: .destructive) {
                confirmClearOVPNCredsGroup = nil
                Task { await viewModel.clearOVPNUserPass(groupID: group.groupID) }
            }
            Button("取消", role: .cancel) { confirmClearOVPNCredsGroup = nil }
        }
        .confirmationDialog(
            "确认清空分组内所有 OpenVPN 配置？",
            isPresented: Binding(get: { confirmClearAllOVPNGroup != nil }, set: { if !$0 { confirmClearAllOVPNGroup = nil } }),
            titleVisibility: .visible,
            presenting: confirmClearAllOVPNGroup
        ) { group in
            Button("清空全部", role: .destructive) {
                confirmClearAllOVPNGroup = nil
                Task { await viewModel.deleteOVPNConfigs(groupID: group.groupID, clearAll: true) }
            }
            Button("取消", role: .cancel) { confirmClearAllOVPNGroup = nil }
        }
        .confirmationDialog(
            "确认删除 OpenVPN 配置？",
            isPresented: Binding(get: { confirmDeleteOVPNConfig != nil }, set: { if !$0 { confirmDeleteOVPNConfig = nil } }),
            titleVisibility: .visible
        ) {
            if let target = confirmDeleteOVPNConfig {
                Button("删除「\(target.item.name)」", role: .destructive) {
                    confirmDeleteOVPNConfig = nil
                    Task { await viewModel.deleteOVPNConfigs(groupID: target.groupID, clientID: target.item.clientID, clearAll: false) }
                }
            }
            Button("取消", role: .cancel) { confirmDeleteOVPNConfig = nil }
        }
    }

    // MARK: - Protocol Switcher Bar

    private var protocolSwitcherBar: some View {
        HStack {
            ToolbarSegmentedPicker(
                "客户端协议",
                selection: $activeTab,
                data: VPNClientTab.allCases,
                title: \.rawValue
            )
            Spacer()
        }
    }

    // MARK: - WireGuard Client View

    private var wireGuardBody: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingWGClient && !viewModel.hasLoadedWGClient,
            errorMessage: viewModel.hasLoadedWGClient ? nil : viewModel.wgClientErrorMessage,
            loadingMessage: "正在加载 WireGuard 客户端配置...",
            retryAction: { await viewModel.loadWGClientData() }
        ) {
            PageScrollContainer(maxWidth: .standard, spacing: 18) {
                protocolSwitcherBar
                wgGroupsCard
                if let group = viewModel.selectedWGGroup {
                    if group.isProvider {
                        wgProviderCard(group)
                    }
                    wgPeersCard(group)
                }
            }
        }
    }

    private var wgGroupsCard: some View {
        SectionCardView(
            title: "WireGuard 配置分组",
            systemImage: "folder",
            subtitle: "当前剩余可用服务器节点/配置容量：\(viewModel.wgMaxClient)"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Button {
                        newGroupName = ""
                        showAddGroupSheet = true
                    } label: {
                        Label("新建自定义分组", systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)

                    Spacer()

                    if let group = viewModel.selectedWGGroup, group.isCustom {
                        Button("重命名") {
                            renameGroupText = group.groupName
                            renameGroupTarget = (group.groupID, group.groupName, true)
                        }
                        .buttonStyle(.bordered)

                        Button("删除分组", role: .destructive) {
                            confirmDeleteWGGroup = group
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.isSavingWGClient)
                    }
                }

                if viewModel.wgGroups.isEmpty {
                    Text("暂无 WireGuard 分组，请先创建一个分组。")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(viewModel.wgGroups) { group in
                                let isSelected = viewModel.selectedWGGroup?.groupID == group.groupID
                                Button {
                                    Task { await viewModel.loadWGConfigs(forGroupID: group.groupID) }
                                } label: {
                                    HStack(spacing: 6) {
                                        Text(group.groupName)
                                        Text("(\(group.peerCount))")
                                            .foregroundStyle(.secondary)
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(
                                        isSelected ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.10),
                                        in: Capsule()
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
        }
    }

    private func wgProviderCard(_ group: WGClientGroupItem) -> some View {
        SectionCardView(
            title: "\(group.groupName) 服务商账号",
            systemImage: "person.badge.key",
            subtitle: group.isThirdPartyAzireOrMullvad ? "使用 wg-client 第三方接口拉取配置" : "使用 wg_client 服务商接口同步节点"
        ) {
            VStack(alignment: .leading, spacing: 10) {
                if let user = group.username, !user.isEmpty {
                    KeyValueRow(label: "已绑定账号", value: user)
                    HStack(spacing: 10) {
                        Button {
                            Task { await viewModel.updateWGProviderConfig(group: group) }
                        } label: {
                            HStack(spacing: 6) {
                                if viewModel.isSavingWGClient {
                                    ProgressView().controlSize(.small)
                                }
                                Text(viewModel.isSavingWGClient ? "正在同步..." : "同步节点配置")
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(viewModel.isSavingWGClient)

                        Button("退出账号", role: .destructive) {
                            confirmLogoutWGGroup = group
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.isSavingWGClient)
                    }
                } else {
                    FlowLayout(spacing: 10, lineSpacing: 8) {
                        TextField("账号 / Token", text: $providerUsername)
                            .textFieldStyle(.roundedBorder)
                            .frame(minWidth: 160, maxWidth: 260)
                        RevealableSecureField("密码（如需要）", text: $providerPassword, prompt: "密码（如需要）")
                            .frame(minWidth: 160, maxWidth: 260)
                        SaveActionButton(
                            title: "绑定",
                            savingTitle: "绑定中...",
                            isSaving: viewModel.isSavingWGClient,
                            isDisabled: providerUsername.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        ) {
                            let ok = await viewModel.createWGProviderAccount(
                                groupID: group.groupID,
                                username: providerUsername,
                                password: providerPassword
                            )
                            if ok {
                                providerUsername = ""
                                providerPassword = ""
                            }
                        }
                    }
                }
            }
        }
    }

    private func wgPeersCard(_ group: WGClientGroupItem) -> some View {
        SectionCardView(
            title: "节点列表 — \(group.groupName)",
            systemImage: "network.badge.shield.half.filled",
            subtitle: "支持导入 .conf / .zip / .tar / .gz / .txt 文件或手动填写 INI 配置"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    if group.isCustom {
                        Button {
                            showWGFileImporter = true
                        } label: {
                            Label(viewModel.isUploadingWGConfig ? "正在上传校验..." : "上传配置文件", systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(viewModel.isUploadingWGConfig)

                        Button {
                            editingWGPeer = nil
                            showWGPeerEditor = true
                        } label: {
                            Label("手动添加节点", systemImage: "plus")
                        }
                        .buttonStyle(.bordered)
                    }

                    Spacer()

                    if !viewModel.wgConfigList.peers.isEmpty && group.isCustom {
                        Button("清空全部", role: .destructive) {
                            confirmClearAllWGGroup = group
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.isSavingWGClient)
                    }
                }

                if let check = viewModel.wgPendingUploadCheck, viewModel.wgPendingUploadGroupID == group.groupID {
                    uploadCheckBanner(
                        passed: check.passed,
                        unpassed: check.unpassed,
                        conflict: check.conflict,
                        isSubmitting: viewModel.isUploadingWGConfig
                    ) {
                        Task { await viewModel.confirmWGUpload(groupID: group.groupID) }
                    }
                }

                if !viewModel.wgConfigList.peers.isEmpty {
                    TextField("搜索节点名称、Endpoint 或地址...", text: $wgPeerSearch)
                        .textFieldStyle(.roundedBorder)
                }

                let pq = wgPeerSearch.trimmingCharacters(in: .whitespacesAndNewlines)
                let filteredPeers = pq.isEmpty
                    ? viewModel.wgConfigList.peers
                    : viewModel.wgConfigList.peers.filter {
                        $0.name.localizedCaseInsensitiveContains(pq)
                            || $0.endPoint.localizedCaseInsensitiveContains(pq)
                            || $0.addressV4.localizedCaseInsensitiveContains(pq)
                    }

                if viewModel.wgConfigList.peers.isEmpty {
                    EmptyInlineStateView(title: "当前分组暂无节点配置", systemImage: "network.slash")
                } else if filteredPeers.isEmpty {
                    EmptyInlineStateView(title: "未找到匹配的节点", systemImage: "magnifyingglass")
                } else {
                    let lastPeerID = filteredPeers.last?.id
                    LazyVStack(alignment: .leading, spacing: 6) {
                        ForEach(filteredPeers) { peer in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack(spacing: 8) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(peer.name)
                                            .font(.headline)
                                            .lineLimit(1)
                                        HStack(spacing: 6) {
                                            Text("Endpoint: \(peer.endPoint.isEmpty ? "—" : peer.endPoint) · Address: \(peer.addressV4)")
                                                .font(.caption.monospaced())
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                                .truncationMode(.middle)
                                            if !peer.endPoint.isEmpty {
                                                CopyIconButton(text: peer.endPoint, help: "复制 Endpoint", toastManager: viewModel.toastManager)
                                            }
                                        }
                                    }
                                    Spacer()
                                    Button("连接") {
                                        Task {
                                            await viewModel.quickConnectProfile(
                                                viaType: .wireguard,
                                                groupID: group.groupID,
                                                configID: peer.peerID
                                            )
                                        }
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .controlSize(.small)
                                    .disabled(viewModel.isSavingWGClient)

                                    if group.isCustom {
                                        Button("编辑") {
                                            editingWGPeer = peer
                                            showWGPeerEditor = true
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.small)
                                        .disabled(viewModel.isSavingWGClient)

                                        Button("删除", role: .destructive) {
                                            confirmDeleteWGPeer = (group.groupID, peer)
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.small)
                                        .disabled(viewModel.isSavingWGClient)
                                    }
                                }
                            }
                            .padding(.vertical, 4)
                            if peer.id != lastPeerID {
                                Divider()
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - OpenVPN Client View

    private var openVPNBody: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingOVPNClient && !viewModel.hasLoadedOVPNClient,
            errorMessage: viewModel.hasLoadedOVPNClient ? nil : viewModel.ovpnClientErrorMessage,
            loadingMessage: "正在加载 OpenVPN 客户端配置...",
            retryAction: { await viewModel.loadOVPNClientData() }
        ) {
            PageScrollContainer(maxWidth: .standard, spacing: 18) {
                protocolSwitcherBar
                ovpnGroupsCard
                if let group = viewModel.selectedOVPNGroup {
                    ovpnConfigsCard(group)
                }
            }
        }
    }

    private var ovpnGroupsCard: some View {
        SectionCardView(
            title: "OpenVPN 配置分组",
            systemImage: "folder",
            subtitle: "支持导入 .ovpn / .conf / 压缩包，并自动处理私钥密码 (needinfo) 与账号认证 (needauth)"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Button {
                        newGroupName = ""
                        showAddGroupSheet = true
                    } label: {
                        Label("新建分组", systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)

                    Spacer()

                    if let group = viewModel.selectedOVPNGroup {
                        if !group.isProvider {
                            Button("重命名") {
                                renameGroupText = group.groupName
                                renameGroupTarget = (group.groupID, group.groupName, false)
                            }
                            .buttonStyle(.bordered)

                            Button("删除分组", role: .destructive) {
                                confirmDeleteOVPNGroup = group
                            }
                            .buttonStyle(.bordered)
                            .disabled(viewModel.isSavingOVPNClient)
                        }
                    }
                }

                if viewModel.ovpnGroups.isEmpty {
                    Text("暂无 OpenVPN 分组。")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(viewModel.ovpnGroups) { group in
                                let isSelected = viewModel.selectedOVPNGroup?.groupID == group.groupID
                                Button {
                                    Task { await viewModel.loadOVPNConfigs(forGroupID: group.groupID) }
                                } label: {
                                    HStack(spacing: 6) {
                                        Text(group.groupName)
                                        Text("(\(group.clientCount))")
                                            .foregroundStyle(.secondary)
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(
                                        isSelected ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.10),
                                        in: Capsule()
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
        }
    }

    private func ovpnConfigsCard(_ group: OVPNClientGroupItem) -> some View {
        SectionCardView(
            title: "配置文件列表 — \(group.groupName)",
            systemImage: "doc.badge.gearshape",
            subtitle: group.workMode.isEmpty ? nil : "工作模式：\(group.workMode)"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    if !group.isProvider {
                        Button {
                            showOVPNFileImporter = true
                        } label: {
                            Label(viewModel.isUploadingOVPNConfig ? "正在上传校验..." : "上传 .ovpn / 压缩包", systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(viewModel.isUploadingOVPNConfig)
                    }

                    if group.hasAuthPrompt {
                        Button("修改认证凭据") {
                            ovpnAskpassInput = group.askpass
                            ovpnUsernameInput = group.username
                            ovpnPasswordInput = group.password
                            ovpnAuthPromptMode = .editGroup(group)
                        }
                        .buttonStyle(.bordered)

                        Button("清除凭据", role: .destructive) {
                            confirmClearOVPNCredsGroup = group
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.isSavingOVPNClient)
                    }

                    Spacer()

                    if !viewModel.ovpnConfigList.clients.isEmpty && !group.isProvider {
                        Button("清空全部", role: .destructive) {
                            confirmClearAllOVPNGroup = group
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.isSavingOVPNClient)
                    }
                }

                if let check = viewModel.ovpnPendingUploadCheck, viewModel.ovpnPendingUploadGroupID == group.groupID {
                    uploadCheckBanner(
                        passed: check.passed,
                        unpassed: check.unpassed,
                        conflict: check.conflict,
                        extraNote: (check.requiresAskpass || check.requiresAuth) ? "检测到需要填写认证凭据，请补充后确认导入。" : nil,
                        isSubmitting: viewModel.isUploadingOVPNConfig
                    ) {
                        if check.requiresAskpass || check.requiresAuth {
                            ovpnAskpassInput = ""
                            ovpnUsernameInput = ""
                            ovpnPasswordInput = ""
                            ovpnAuthPromptMode = .pendingUpload(groupID: group.groupID, groupName: group.groupName, check: check)
                        } else {
                            Task { await viewModel.confirmOVPNUpload(groupID: group.groupID) }
                        }
                    }
                }

                if !viewModel.ovpnConfigList.clients.isEmpty {
                    TextField("搜索配置文件名称或服务器地址...", text: $ovpnConfigSearch)
                        .textFieldStyle(.roundedBorder)
                }

                let cq = ovpnConfigSearch.trimmingCharacters(in: .whitespacesAndNewlines)
                let filteredClients = cq.isEmpty
                    ? viewModel.ovpnConfigList.clients
                    : viewModel.ovpnConfigList.clients.filter {
                        $0.name.localizedCaseInsensitiveContains(cq)
                            || ($0.host?.localizedCaseInsensitiveContains(cq) ?? false)
                    }

                if viewModel.ovpnConfigList.clients.isEmpty {
                    EmptyInlineStateView(title: "当前分组暂无 OpenVPN 配置文件", systemImage: "doc")
                } else if filteredClients.isEmpty {
                    EmptyInlineStateView(title: "未找到匹配的配置文件", systemImage: "magnifyingglass")
                } else {
                    let lastClientID = filteredClients.last?.id
                    LazyVStack(alignment: .leading, spacing: 6) {
                        ForEach(filteredClients) { client in
                            HStack(spacing: 8) {
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text(client.name)
                                            .font(.headline)
                                            .lineLimit(1)
                                        if client.tap {
                                            StatusBadgeView(text: "TAP", tone: .accent)
                                        }
                                    }
                                    if let host = client.host, !host.isEmpty {
                                        HStack(spacing: 6) {
                                            Text("\(client.proto?.uppercased() ?? "OVPN") · \(host)\(client.port.map { ":\($0)" } ?? "")")
                                                .font(.caption.monospaced())
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                                .truncationMode(.middle)
                                            CopyIconButton(text: host, help: "复制服务器地址", toastManager: viewModel.toastManager)
                                        }
                                    }
                                }
                                Spacer()

                                Button("连接") {
                                    Task {
                                        await viewModel.quickConnectProfile(
                                            viaType: .openvpn,
                                            groupID: group.groupID,
                                            configID: client.clientID
                                        )
                                    }
                                }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.small)
                                .disabled(viewModel.isSavingOVPNClient)

                                Button("重命名") {
                                    renameOVPNText = client.name
                                    renameOVPNTarget = client
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .disabled(viewModel.isSavingOVPNClient)

                                if !group.isProvider {
                                    Button("删除", role: .destructive) {
                                        confirmDeleteOVPNConfig = (group.groupID, client)
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                    .disabled(viewModel.isSavingOVPNClient)
                                }
                            }
                            .padding(.vertical, 4)
                            if client.id != lastClientID {
                                Divider()
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Helpers & Sheets

    private func uploadCheckBanner(
        passed: [String],
        unpassed: [String],
        conflict: Bool,
        extraNote: String? = nil,
        isSubmitting: Bool = false,
        onConfirm: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("文件校验结果：通过 \(passed.count) 个，未通过 \(unpassed.count) 个")
                .font(.subheadline.weight(.medium))
            if conflict {
                Text("存在同名配置冲突，确认导入将覆盖或跳过冲突项。")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
            if let extraNote {
                Text(extraNote)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if !unpassed.isEmpty {
                Text("未通过：\(unpassed.joined(separator: ", "))")
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            Button {
                onConfirm()
            } label: {
                HStack(spacing: 6) {
                    if isSubmitting { ProgressView().controlSize(.small) }
                    Text(isSubmitting ? "正在导入..." : "确认导入")
                }
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .disabled(isSubmitting)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
    }

    private func ovpnAuthPromptSheet(mode: OVPNAuthPromptMode) -> some View {
        let showAskpass: Bool
        let showAuth: Bool
        let actionTitle: String
        let isSaving: Bool

        switch mode {
        case .pendingUpload(_, _, let check):
            showAskpass = check.requiresAskpass
            showAuth = check.requiresAuth
            actionTitle = "确认导入"
            isSaving = viewModel.isUploadingOVPNConfig
        case .editGroup(let group):
            showAskpass = group.askpassExist
            showAuth = group.authType != 0
            actionTitle = "保存"
            isSaving = viewModel.isSavingOVPNClient
        }

        return NavigationStack {
            Form {
                if showAskpass {
                    Section("私钥保护密码 (Askpass)") {
                        SecureField("Private Key Passphrase", text: $ovpnAskpassInput)
                    }
                }
                if showAuth {
                    Section("账号认证 (Username / Password)") {
                        TextField("用户名", text: $ovpnUsernameInput)
                        SecureField("密码", text: $ovpnPasswordInput)
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("OpenVPN 认证信息")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        if case .pendingUpload = mode {
                            viewModel.clearPendingOVPNUpload()
                        }
                        ovpnAuthPromptMode = nil
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    SaveActionButton(title: actionTitle, isSaving: isSaving) {
                        let ok: Bool
                        switch mode {
                        case .pendingUpload(let groupID, let groupName, _):
                            ok = await viewModel.confirmOVPNUpload(
                                groupID: groupID,
                                groupName: groupName,
                                askpass: ovpnAskpassInput.isEmpty ? nil : ovpnAskpassInput,
                                username: ovpnUsernameInput.isEmpty ? nil : ovpnUsernameInput,
                                password: ovpnPasswordInput.isEmpty ? nil : ovpnPasswordInput
                            )
                        case .editGroup(let group):
                            ok = await viewModel.updateOVPNGroup(
                                groupID: group.groupID,
                                groupName: group.groupName,
                                currentName: group.groupName,
                                username: ovpnUsernameInput.isEmpty ? nil : ovpnUsernameInput,
                                password: ovpnPasswordInput.isEmpty ? nil : ovpnPasswordInput,
                                askpass: ovpnAskpassInput.isEmpty ? nil : ovpnAskpassInput
                            )
                        }
                        if ok {
                            ovpnAuthPromptMode = nil
                        }
                    }
                }
            }
        }
        .frame(minWidth: 400, minHeight: 280)
    }

    private func groupNameSheet(
        title: String,
        name: Binding<String>,
        isSaving: Bool,
        onSave: @escaping @MainActor () async -> Void
    ) -> some View {
        VPNGroupNameSheet(title: title, name: name, isSaving: isSaving, onSave: onSave)
    }

    private static let cachedWGConfigTypes: [UTType] = {
        var types: [UTType] = [.plainText, .zip, .gzip]
        if let conf = UTType(filenameExtension: "conf") { types.append(conf) }
        if let tar = UTType(filenameExtension: "tar") { types.append(tar) }
        return types
    }()

    private static let cachedOVPNConfigTypes: [UTType] = {
        var types = cachedWGConfigTypes
        if let ovpn = UTType(filenameExtension: "ovpn") { types.append(ovpn) }
        return types
    }()

    private func allowedConfigTypes(includeOVPN: Bool) -> [UTType] {
        includeOVPN ? Self.cachedOVPNConfigTypes : Self.cachedWGConfigTypes
    }

    private func handleFileImport(result: Result<[URL], Error>, isWireGuard: Bool) {
        switch result {
        case .failure(let error):
            viewModel.toastManager.showError("选择文件失败：\(error.localizedDescription)")
        case .success(let urls):
            guard let url = urls.first else { return }
            let accessing = url.startAccessingSecurityScopedResource()
            defer {
                if accessing { url.stopAccessingSecurityScopedResource() }
            }
            do {
                let data = try Data(contentsOf: url)
                let filename = url.lastPathComponent
                Task {
                    if isWireGuard {
                        guard let groupID = viewModel.selectedWGGroup?.groupID else { return }
                        _ = await viewModel.uploadWGConfigFile(filename: filename, data: data, groupID: groupID)
                    } else {
                        guard let groupID = viewModel.selectedOVPNGroup?.groupID else { return }
                        if let check = await viewModel.uploadOVPNConfigFile(filename: filename, data: data, groupID: groupID),
                           check.requiresAskpass || check.requiresAuth {
                            ovpnAskpassInput = ""
                            ovpnUsernameInput = ""
                            ovpnPasswordInput = ""
                            let groupName = viewModel.ovpnGroups.first(where: { $0.groupID == groupID })?.groupName ?? ""
                            ovpnAuthPromptMode = .pendingUpload(groupID: groupID, groupName: groupName, check: check)
                        }
                    }
                }
            } catch {
                viewModel.toastManager.showError("读取本地文件失败：\(error.localizedDescription)")
            }
        }
    }
}

// MARK: - Manual WireGuard Peer Editor Sheet

private struct WGClientPeerEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var viewModel: VPNViewModel
    let groupID: Int
    let peer: WGClientPeerItem?
    let supportsObfuscation: Bool

    @State private var name = ""
    @State private var rawINIText = ""
    @State private var addressV4 = ""
    @State private var addressV6 = ""
    @State private var listenPortText = ""
    @State private var privateKey = ""
    @State private var derivedPublicKey = ""
    @State private var dns = ""
    @State private var mtuText = ""
    @State private var allowedIPs = "0.0.0.0/0, ::/0"
    @State private var endPoint = ""
    @State private var keepaliveText = "25"
    @State private var peerPublicKey = ""
    @State private var presharedKeyEnable = false
    @State private var presharedKey = ""
    @State private var amnezia = ""
    @State private var isGeneratingKeypair = false

    var body: some View {
        NavigationStack {
            Form {
                Section("节点名称与快速 INI 解析") {
                    TextField("节点名称", text: $name)
                    TextEditor(text: $rawINIText)
                        .font(.system(.caption, design: .monospaced))
                        .frame(minHeight: 80)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(Color.primary.opacity(0.14), lineWidth: 1)
                        )
                    HStack {
                        Button("从上方 INI 文本解析填充") {
                            applyParsedINI()
                        }
                        .buttonStyle(.bordered)

                        Spacer()

                        Button {
                            Task {
                                isGeneratingKeypair = true
                                defer { isGeneratingKeypair = false }
                                if let pair = await viewModel.generateWGKeypair() {
                                    privateKey = pair.privateKey
                                    derivedPublicKey = pair.publicKey
                                }
                            }
                        } label: {
                            HStack(spacing: 6) {
                                if isGeneratingKeypair { ProgressView().controlSize(.small) }
                                Text(isGeneratingKeypair ? "生成中..." : "生成密钥对")
                            }
                        }
                        .buttonStyle(.bordered)
                        .disabled(isGeneratingKeypair || viewModel.isSavingWGClient)
                    }
                }

                Section("[Interface] 接口配置") {
                    TextField("Address (IPv4 CIDR)", text: $addressV4)
                        .font(.system(.body, design: .monospaced))
                    TextField("Address (IPv6 CIDR，可选)", text: $addressV6)
                        .font(.system(.body, design: .monospaced))
                    TextField("PrivateKey (44 位 Base64)", text: $privateKey)
                        .font(.system(.body, design: .monospaced))
                    if !derivedPublicKey.isEmpty {
                        KeyValueRow(label: "本机公钥", value: derivedPublicKey, monospaced: true)
                    }
                    TextField("DNS（可选，逗号分隔）", text: $dns)
                        .font(.system(.body, design: .monospaced))
                    TextField("ListenPort（可选，1–65535）", text: $listenPortText)
                        .monospacedDigit()
                    TextField("MTU（可选，68–65535）", text: $mtuText)
                        .monospacedDigit()
                }

                Section("[Peer] 对端配置") {
                    TextField("PublicKey (对端公钥，44 位 Base64)", text: $peerPublicKey)
                        .font(.system(.body, design: .monospaced))
                    TextField("Endpoint (host:port)", text: $endPoint)
                        .font(.system(.body, design: .monospaced))
                    TextField("AllowedIPs", text: $allowedIPs)
                        .font(.system(.body, design: .monospaced))
                    TextField("PersistentKeepalive（秒，可选）", text: $keepaliveText)
                        .monospacedDigit()
                    Toggle("启用 PresharedKey", isOn: $presharedKeyEnable)
                    if presharedKeyEnable {
                        TextField("PresharedKey", text: $presharedKey)
                            .font(.system(.body, design: .monospaced))
                    }
                }

                if supportsObfuscation {
                    Section("AmneziaWG 混淆参数（可选）") {
                        TextEditor(text: $amnezia)
                            .font(.system(.caption, design: .monospaced))
                            .frame(minHeight: 70)
                            .overlay(
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(Color.primary.opacity(0.14), lineWidth: 1)
                            )
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(peer == nil ? "添加 WireGuard 节点" : "编辑 WireGuard 节点")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                        .keyboardShortcut(.cancelAction)
                }
                ToolbarItem(placement: .confirmationAction) {
                    SaveActionButton(
                        isSaving: viewModel.isSavingWGClient,
                        isDisabled: name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    ) {
                        let listenPortResult = VPNValidation.parseOptionalIntField(listenPortText, fieldName: "ListenPort")
                        if let err = listenPortResult.error {
                            viewModel.toastManager.showError(err)
                            return
                        }
                        let mtuResult = VPNValidation.parseOptionalIntField(mtuText, fieldName: "MTU")
                        if let err = mtuResult.error {
                            viewModel.toastManager.showError(err)
                            return
                        }
                        let keepaliveResult = VPNValidation.parseOptionalIntField(keepaliveText, fieldName: "PersistentKeepalive")
                        if let err = keepaliveResult.error {
                            viewModel.toastManager.showError(err)
                            return
                        }
                        let ok = await viewModel.saveWGPeer(
                            groupID: groupID,
                            peerID: peer?.peerID,
                            name: name,
                            currentName: peer?.name,
                            addressV4: addressV4,
                            addressV6: addressV6,
                            privateKey: privateKey,
                            listenPort: listenPortResult.value,
                            dns: dns,
                            mtu: mtuResult.value,
                            allowedIPs: allowedIPs,
                            endPoint: endPoint,
                            persistentKeepalive: keepaliveResult.value,
                            publicKey: peerPublicKey,
                            presharedKeyEnable: presharedKeyEnable,
                            presharedKey: presharedKey,
                            amnezia: amnezia,
                            includeAmnezia: supportsObfuscation
                        )
                        if ok { dismiss() }
                    }
                }
            }
        }
        .frame(minWidth: 560, minHeight: 580)
        .onAppear {
            if let peer {
                name = peer.name
                addressV4 = peer.addressV4
                addressV6 = peer.addressV6
                privateKey = peer.privateKey
                dns = peer.dns
                listenPortText = peer.listenPort.map(String.init) ?? ""
                mtuText = peer.mtu.map(String.init) ?? ""
                allowedIPs = peer.allowedIPs
                endPoint = peer.endPoint
                keepaliveText = peer.persistentKeepalive.map(String.init) ?? ""
                peerPublicKey = peer.publicKey
                presharedKeyEnable = peer.presharedKeyEnable
                presharedKey = peer.presharedKey
                amnezia = peer.amnezia
                rawINIText = WireGuardConfigParser.serialize(
                    WireGuardParsedConfig(
                        addressV4: peer.addressV4,
                        addressV6: peer.addressV6,
                        listenPort: peer.listenPort,
                        privateKey: peer.privateKey,
                        dns: peer.dns,
                        mtu: peer.mtu,
                        allowedIPs: peer.allowedIPs,
                        endPoint: peer.endPoint,
                        persistentKeepalive: peer.persistentKeepalive,
                        publicKey: peer.publicKey,
                        presharedKey: peer.presharedKey,
                        amnezia: peer.amnezia
                    ),
                    includeAmnezia: supportsObfuscation
                )
            }
        }
    }

    private func applyParsedINI() {
        let parsed = WireGuardConfigParser.parse(rawINIText)
        addressV4 = parsed.addressV4
        addressV6 = parsed.addressV6
        listenPortText = parsed.listenPort.map(String.init) ?? ""
        privateKey = parsed.privateKey
        dns = parsed.dns
        mtuText = parsed.mtu.map(String.init) ?? ""
        allowedIPs = parsed.allowedIPs.isEmpty ? "0.0.0.0/0, ::/0" : parsed.allowedIPs
        endPoint = parsed.endPoint
        keepaliveText = parsed.persistentKeepalive.map(String.init) ?? ""
        peerPublicKey = parsed.publicKey
        presharedKey = parsed.presharedKey
        presharedKeyEnable = !parsed.presharedKey.isEmpty
        if supportsObfuscation {
            amnezia = parsed.amnezia
        }
    }
}

private struct VPNGroupNameSheet: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    @Binding var name: String
    let isSaving: Bool
    let onSave: @MainActor () async -> Void

    var body: some View {
        NavigationStack {
            Form {
                TextField("名称", text: $name)
            }
            .formStyle(.grouped)
            .navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                        .keyboardShortcut(.cancelAction)
                }
                ToolbarItem(placement: .confirmationAction) {
                    SaveActionButton(
                        title: "确定",
                        isSaving: isSaving,
                        isDisabled: name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    ) {
                        await onSave()
                    }
                }
            }
        }
        .frame(minWidth: 360, minHeight: 180)
    }
}
