import SwiftUI

struct UPnPSettingsView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: NetworkF211ViewModel

    @State private var draftEnabled: Bool = false
    @State private var currentPage: Int = 1
    @State private var searchQuery: String = ""
    @State private var deletingMapping: NetworkUPnPMappingItem?

    private let pageSize = 20

    private var reloadTrigger: NetworkReloadTrigger {
        NetworkReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var isOperationLocked: Bool {
        !viewModel.isRouterMode || viewModel.isTapS2sActive
    }

    private var filteredMappings: [NetworkUPnPMappingItem] {
        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return viewModel.upnpMappings }
        return viewModel.upnpMappings.filter { item in
            item.displayDescription.lowercased().contains(trimmed)
                || item.protocolName.lowercased().contains(trimmed)
                || String(item.externalPort).contains(trimmed)
                || item.internalTargetDisplay.lowercased().contains(trimmed)
        }
    }

    private var totalPages: Int {
        max(1, Int(ceil(Double(filteredMappings.count) / Double(pageSize))))
    }

    private var pagedMappings: [NetworkUPnPMappingItem] {
        let clampedPage = min(max(1, currentPage), totalPages)
        let start = (clampedPage - 1) * pageSize
        let end = min(filteredMappings.count, start + pageSize)
        guard start < end else { return [] }
        return Array(filteredMappings[start..<end])
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingUPnP && !viewModel.hasLoadedUPnP,
            errorMessage: viewModel.hasLoadedUPnP ? nil : viewModel.upnpErrorMessage,
            retryAction: {
                await viewModel.loadUPnPData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
            }
        ) {
            PageScrollContainer(maxWidth: .standard) {
                NetworkNonRouterModeBanner(
                    systemStatus: viewModel.systemStatus,
                    featureName: "UPnP 端口映射"
                )

                    NetworkWarningBanner(
                        tone: .info,
                        title: "安全风险提示",
                        message: "UPnP (IGD) 允许局域网内的软件或游戏主机自动向路由器申请外网端口映射。启用后可能扩大内网服务的外部暴露面，请仅在可信局域网环境开启。"
                    )

                    SectionCardView(
                        title: "UPnP 服务设置",
                        systemImage: "arrow.left.arrow.right.circle",
                        subtitle: "自动响应局域网设备的 IGD 端口映射请求（每 5 秒自动刷新映射列表）。",
                        showsContent: viewModel.upnpConfig.enabled,
                        headerAccessory: {
                            HStack(spacing: 8) {
                                if viewModel.isSavingUPnP {
                                    ProgressView()
                                        .controlSize(.small)
                                }
                                Toggle(
                                    "启用 UPnP",
                                    isOn: Binding(
                                        get: { draftEnabled },
                                        set: { newValue in
                                            draftEnabled = newValue
                                            Task {
                                                let ok = await viewModel.saveUPnPConfig(enabled: newValue)
                                                if !ok {
                                                    syncDraftFromConfig()
                                                }
                                            }
                                        }
                                    )
                                )
                                .labelsHidden()
                                .toggleStyle(.switch)
                                .disabled(isOperationLocked || viewModel.isSavingUPnP)
                            }
                        }
                    ) {
                        HStack {
                            StatusBadgeView(
                                text: "已开启",
                                tone: .positive
                            )
                            Text("策略模式：\(viewModel.upnpConfig.policyMode)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                        }
                    }

                    if viewModel.upnpConfig.enabled {
                        SectionCardView(
                            title: "当前自动映射端口 (\(viewModel.upnpMappings.count))",
                            systemImage: "list.bullet.rectangle",
                            subtitle: "以下条目由局域网设备通过 UPnP 自动创建。"
                        ) {
                            if viewModel.upnpMappings.isEmpty {
                                EmptyInlineStateView(
                                    title: "暂无活跃的 UPnP 端口映射条目",
                                    systemImage: "list.bullet.rectangle",
                                    description: "当支持 UPnP 的局域网设备发起端口请求时，条目将显示在此处。"
                                )
                            } else {
                                VStack(spacing: 10) {
                                    HStack(spacing: 6) {
                                        Image(systemName: "magnifyingglass")
                                            .foregroundStyle(.secondary)
                                        TextField("搜索描述、协议、外部端口或内网目标...", text: $searchQuery)
                                            .textFieldStyle(.plain)
                                            .onChange(of: searchQuery) { _, _ in
                                                currentPage = 1
                                            }
                                        if !searchQuery.isEmpty {
                                            Button {
                                                searchQuery = ""
                                                currentPage = 1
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

                                    if pagedMappings.isEmpty {
                                        EmptyInlineStateView(
                                            title: "未找到匹配的 UPnP 映射",
                                            systemImage: "magnifyingglass",
                                            description: "请尝试调整搜索关键词。"
                                        )
                                    } else {
                                        ForEach(pagedMappings) { item in
                                            HStack(spacing: 12) {
                                                VStack(alignment: .leading, spacing: 4) {
                                                    HStack(spacing: 8) {
                                                        Text(item.displayDescription)
                                                            .font(.body.weight(.medium))
                                                        StatusBadgeView(text: item.protocolName.uppercased(), tone: .accent)
                                                    }
                                                    FlowLayout(spacing: 12) {
                                                        Text("外部端口：\(item.externalPort)")
                                                            .font(.caption)
                                                            .foregroundStyle(.secondary)
                                                            .monospacedDigit()
                                                        Text("内部目标：\(item.internalTargetDisplay)")
                                                            .font(.caption)
                                                            .foregroundStyle(.secondary)
                                                            .monospaced()
                                                        Text("租期：\(item.formattedLease)")
                                                            .font(.caption)
                                                            .foregroundStyle(.secondary)
                                                    }
                                                }
                                                Spacer()
                                                Button(role: .destructive) {
                                                    deletingMapping = item
                                                } label: {
                                                    Image(systemName: "trash")
                                                }
                                                .buttonStyle(.bordered)
                                                .disabled(isOperationLocked || viewModel.isDeletingUPnPMapping)
                                                .help("删除此 UPnP 映射")
                                            }
                                            .padding(10)
                                            .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
                                        }
                                    }

                                    if totalPages > 1 {
                                        HStack {
                                            Text("第 \(min(currentPage, totalPages)) / \(totalPages) 页")
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                            Spacer()
                                            Button("上一页") {
                                                currentPage = max(1, currentPage - 1)
                                            }
                                            .disabled(currentPage <= 1)
                                            Button("下一页") {
                                                currentPage = min(totalPages, currentPage + 1)
                                            }
                                            .disabled(currentPage >= totalPages)
                                        }
                                        .padding(.top, 4)
                                    }
                                }
                            }
                        }
                    }
            }
        }
        .navigationTitle("UPnP")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if viewModel.isRefreshingUPnP {
                    ProgressView()
                        .controlSize(.small)
                }
                Button {
                    Task {
                        await viewModel.loadUPnPData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
                    }
                } label: {
                    Label("刷新", systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.isLoadingUPnP || viewModel.isRefreshingUPnP)
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            await viewModel.loadUPnPData(
                systemInfo: appViewModel.systemInfo,
                isBackgroundRefresh: viewModel.hasLoadedUPnP
            )
            syncDraftFromConfig()
        }
        .onChange(of: viewModel.upnpConfig) { _, _ in
            syncDraftFromConfig()
        }
        .onChange(of: viewModel.upnpMappings.count) { _, _ in
            if currentPage > totalPages {
                currentPage = totalPages
            }
        }
        .onDisappear {
            viewModel.stopUPnPMappingPolling()
        }
        .confirmationDialog(
            "删除 UPnP 映射",
            isPresented: Binding(
                get: { deletingMapping != nil },
                set: { if !$0 { deletingMapping = nil } }
            ),
            titleVisibility: .visible,
            presenting: deletingMapping
        ) { item in
            Button("删除", role: .destructive) {
                deletingMapping = nil
                Task {
                    await viewModel.deleteUPnPMapping(item)
                }
            }
            Button("取消", role: .cancel) {
                deletingMapping = nil
            }
        } message: { item in
            Text("确定要删除 “\(item.displayDescription)”（外部端口 \(item.externalPort) → \(item.internalTargetDisplay)）吗？")
        }
    }

    private func syncDraftFromConfig() {
        draftEnabled = viewModel.upnpConfig.enabled
    }
}

// MARK: - IGMP Snooping View

struct IGMPSettingsView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: NetworkF211ViewModel

    @State private var draftEnable: Bool = false
    @State private var draftVersion: Int = 3

    private var reloadTrigger: NetworkReloadTrigger {
        NetworkReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var isOperationLocked: Bool {
        !viewModel.isRouterMode || viewModel.isTapS2sActive || viewModel.isSettlingIGMP
    }

    private var hasUnsavedChanges: Bool {
        draftEnable != viewModel.igmpConfig.enable || draftVersion != viewModel.igmpConfig.version
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingIGMP && !viewModel.hasLoadedIGMP,
            errorMessage: viewModel.hasLoadedIGMP ? nil : viewModel.igmpErrorMessage,
            retryAction: {
                await viewModel.loadIGMPData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
            }
        ) {
            PageScrollContainer(maxWidth: .standard) {
                NetworkNonRouterModeBanner(
                    systemStatus: viewModel.systemStatus,
                    featureName: "IGMP Snooping"
                )

                    if viewModel.isSettlingIGMP {
                        NetworkWarningBanner(
                            tone: .info,
                            title: "正在重启 IGMP 代理与网络接口",
                            message: "路由器需要约 15 秒完成组播转发状态重建，界面将在完成后自动刷新。"
                        )
                    }

                    SectionCardView(
                        title: "IGMP Snooping / 组播代理",
                        systemImage: "dot.radiowaves.left.and.right",
                        subtitle: "优化 IPTV 与局域网组播流分发，避免组播数据包向未订阅设备泛洪。",
                        showsContent: draftEnable,
                        headerAccessory: {
                            HStack(spacing: 8) {
                                if viewModel.isSavingIGMP || viewModel.isSettlingIGMP {
                                    ProgressView()
                                        .controlSize(.small)
                                }
                                Toggle(
                                    "启用 IGMP Snooping",
                                    isOn: Binding(
                                        get: { draftEnable },
                                        set: { newValue in
                                            draftEnable = newValue
                                            if !newValue && viewModel.igmpConfig.enable {
                                                Task {
                                                    let ok = await viewModel.saveIGMPConfig(enable: false, version: draftVersion)
                                                    if !ok {
                                                        syncDraftFromConfig()
                                                    }
                                                }
                                            }
                                        }
                                    )
                                )
                                .labelsHidden()
                                .toggleStyle(.switch)
                                .disabled(isOperationLocked || viewModel.isSavingIGMP)
                            }
                        }
                    ) {
                        VStack(alignment: .leading, spacing: 14) {
                            Picker("IGMP 协议版本", selection: $draftVersion) {
                                Text("IGMP v1").tag(1)
                                Text("IGMP v2").tag(2)
                                Text("IGMP v3 (推荐)").tag(3)
                            }
                            .pickerStyle(.segmented)
                            .disabled(!draftEnable || isOperationLocked || viewModel.isSavingIGMP)

                            Text("修改 IGMP 配置后，路由器需约 15 秒应用变更，期间操作按钮将被暂时锁定。")
                                .font(.caption)
                                .foregroundStyle(.secondary)

                            HStack {
                                StatusBadgeView(
                                    text: viewModel.igmpConfig.enable ? "已启用 (v\(viewModel.igmpConfig.version))" : "已关闭",
                                    tone: viewModel.igmpConfig.enable ? .positive : .neutral
                                )
                                Spacer()
                                SaveActionButton(
                                    title: "应用",
                                    savingTitle: viewModel.isSettlingIGMP ? "等待生效 (15s)..." : "正在保存...",
                                    isSaving: viewModel.isSavingIGMP || viewModel.isSettlingIGMP,
                                    isDisabled: isOperationLocked || !hasUnsavedChanges
                                ) {
                                    await viewModel.saveIGMPConfig(enable: draftEnable, version: draftVersion)
                                }
                            }
                        }
                    }
            }
        }
        .navigationTitle("IGMP Snooping")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if viewModel.isRefreshingIGMP {
                    ProgressView()
                        .controlSize(.small)
                }
                Button {
                    Task {
                        await viewModel.loadIGMPData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
                    }
                } label: {
                    Label("刷新", systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.isLoadingIGMP || viewModel.isRefreshingIGMP || viewModel.isSettlingIGMP)
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            await viewModel.loadIGMPData(
                systemInfo: appViewModel.systemInfo,
                isBackgroundRefresh: viewModel.hasLoadedIGMP
            )
            syncDraftFromConfig()
        }
        .onChange(of: viewModel.igmpConfig) { _, _ in
            syncDraftFromConfig()
        }
    }

    private func syncDraftFromConfig() {
        draftEnable = viewModel.igmpConfig.enable
        draftVersion = viewModel.igmpConfig.version
    }
}
