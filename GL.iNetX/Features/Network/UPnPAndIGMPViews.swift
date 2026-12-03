import SwiftUI

struct UPnPSettingsView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: NetworkF211ViewModel

    @State private var draftEnabled: Bool = false
    @State private var currentPage: Int = 1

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

    private var totalPages: Int {
        max(1, Int(ceil(Double(viewModel.upnpMappings.count) / Double(pageSize))))
    }

    private var pagedMappings: [NetworkUPnPMappingItem] {
        let clampedPage = min(max(1, currentPage), totalPages)
        let start = (clampedPage - 1) * pageSize
        let end = min(viewModel.upnpMappings.count, start + pageSize)
        guard start < end else { return [] }
        return Array(viewModel.upnpMappings[start..<end])
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingUPnP && !viewModel.hasLoadedUPnP,
            errorMessage: viewModel.hasLoadedUPnP ? nil : viewModel.upnpErrorMessage,
            retryAction: {
                await viewModel.loadUPnPData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
            }
        ) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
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
                        subtitle: "自动响应局域网设备的 IGD 端口映射请求（每 5 秒自动刷新映射列表）。"
                    ) {
                        VStack(alignment: .leading, spacing: 14) {
                            Toggle("启用 UPnP", isOn: $draftEnabled)
                                .disabled(isOperationLocked || viewModel.isSavingUPnP)

                            HStack {
                                StatusBadgeView(
                                    text: viewModel.upnpConfig.enabled ? "已开启" : "已关闭",
                                    tone: viewModel.upnpConfig.enabled ? .positive : .neutral
                                )
                                if viewModel.upnpConfig.enabled {
                                    Text("策略模式：\(viewModel.upnpConfig.policyMode)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                SaveActionButton(
                                    title: "应用",
                                    savingTitle: "正在保存...",
                                    isSaving: viewModel.isSavingUPnP,
                                    isDisabled: isOperationLocked || draftEnabled == viewModel.upnpConfig.enabled
                                ) {
                                    await viewModel.saveUPnPConfig(enabled: draftEnabled)
                                }
                            }
                        }
                    }

                    if viewModel.upnpConfig.enabled {
                        SectionCardView(
                            title: "当前自动映射端口 (\(viewModel.upnpMappings.count))",
                            systemImage: "list.bullet.rectangle",
                            subtitle: "以下条目由局域网设备通过 UPnP 自动创建。"
                        ) {
                            if viewModel.upnpMappings.isEmpty {
                                Text("暂无活跃的 UPnP 端口映射条目。")
                                    .font(.callout)
                                    .foregroundStyle(.secondary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            } else {
                                VStack(spacing: 10) {
                                    ForEach(pagedMappings) { item in
                                        HStack(spacing: 12) {
                                            VStack(alignment: .leading, spacing: 4) {
                                                HStack(spacing: 8) {
                                                    Text(item.displayDescription)
                                                        .font(.body.weight(.medium))
                                                    StatusBadgeView(text: item.protocolName.uppercased(), tone: .accent)
                                                }
                                                HStack(spacing: 16) {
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
                                                Task {
                                                    await viewModel.deleteUPnPMapping(item)
                                                }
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
                .padding(24)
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
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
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
                        subtitle: "优化 IPTV 与局域网组播流分发，避免组播数据包向未订阅设备泛洪。"
                    ) {
                        VStack(alignment: .leading, spacing: 14) {
                            Toggle("启用 IGMP Snooping", isOn: $draftEnable)
                                .disabled(isOperationLocked || viewModel.isSavingIGMP)

                            Picker("IGMP 协议版本", selection: $draftVersion) {
                                Text("IGMP v1").tag(1)
                                Text("IGMP v2").tag(2)
                                Text("IGMP v3 (推荐)").tag(3)
                            }
                            .pickerStyle(.segmented)
                            .disabled(isOperationLocked || viewModel.isSavingIGMP)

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
                .padding(24)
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
