import SwiftUI

private enum ClientQuickFilter: String, CaseIterable, Identifiable {
    case all
    case online
    case offline
    case limited
    case blocked

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "全部"
        case .online: return "仅在线"
        case .offline: return "仅离线"
        case .limited: return "已限速"
        case .blocked: return "访问受控"
        }
    }
}

struct ClientsListView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: ClientsViewModel

    @State private var editingInfoClient: ClientInfo?
    @State private var speedLimitClient: ClientInfo?
    @State private var staticBindClient: ClientInfo?
    @State private var vpnTunnelsClient: ClientInfo?
    @State private var removingOfflineClient: ClientInfo?
    @State private var quickFilter: ClientQuickFilter = .all
    @State private var isShowingAccessControlSheet = false
    @State private var isConfirmingClearOffline = false
    @State private var isConfirmingCleanTraffic = false

    private func matchesQuickFilter(_ client: ClientInfo, isOnline: Bool) -> Bool {
        switch quickFilter {
        case .all:
            return true
        case .online:
            return isOnline
        case .offline:
            return !isOnline
        case .limited:
            return client.hasSpeedLimit
        case .blocked:
            return viewModel.isAccessBlocked(client: client)
        }
    }

    private var hasActiveSheet: Bool {
        editingInfoClient != nil
            || speedLimitClient != nil
            || staticBindClient != nil
            || vpnTunnelsClient != nil
            || isShowingAccessControlSheet
    }

    private var pollingTrigger: ClientsPollingTrigger {
        ClientsPollingTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo,
            isAutoRefreshEnabled: viewModel.isAutoRefreshEnabled && !hasActiveSheet
        )
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingClients && !viewModel.hasLoadedClients,
            errorMessage: viewModel.hasLoadedClients ? nil : viewModel.clientsErrorMessage,
            emptyTitle: "暂无连接设备",
            emptySystemImage: "desktopcomputer.trianglebadge.exclamationmark",
            retryAction: {
                await viewModel.loadClients(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
            }
        ) {
            PageScrollContainer(maxWidth: .wide, spacing: 16) {
                summaryControlCard

                if !viewModel.isSpeedLimitAvailable() {
                    speedLimitConflictBanner
                }

                filterAndSortCard

                onlineClientsSection

                offlineClientsSection
            }
        }
        .navigationTitle("客户端管理")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                ToolbarRefreshControls(
                    isRefreshing: viewModel.isRefreshingClients || viewModel.isLoadingClients
                ) {
                    await viewModel.loadClients(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
                }
            }
        }
        .task(id: pollingTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            if appViewModel.connectionState.isConnected {
                viewModel.startClientsPolling(systemInfo: appViewModel.systemInfo)
            } else {
                viewModel.stopClientsPolling()
                if !viewModel.hasLoadedClients {
                    await viewModel.loadClients(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
                }
            }
        }
        .onDisappear {
            viewModel.stopClientsPolling()
        }
        .sheet(item: $editingInfoClient) { client in
            ClientEditInfoSheet(client: client, appViewModel: appViewModel, viewModel: viewModel)
        }
        .sheet(item: $speedLimitClient) { client in
            ClientSpeedLimitSheet(client: client, appViewModel: appViewModel, viewModel: viewModel)
        }
        .sheet(item: $staticBindClient) { client in
            ClientStaticBindSheet(client: client, appViewModel: appViewModel, viewModel: viewModel)
        }
        .sheet(item: $vpnTunnelsClient) { client in
            ClientVPNTunnelsSheet(client: client, appViewModel: appViewModel, viewModel: viewModel)
        }
        .sheet(isPresented: $isShowingAccessControlSheet) {
            AccessControlSheet(appViewModel: appViewModel, viewModel: viewModel)
        }
        .confirmationDialog("确认清空所有离线设备记录？", isPresented: $isConfirmingClearOffline) {
            Button("清空离线设备", role: .destructive) {
                Task {
                    await viewModel.clearAllOfflineClients(systemInfo: appViewModel.systemInfo)
                }
            }
            Button("取消", role: .cancel) {}
        }
        .confirmationDialog("确认清零全部客户端累计流量统计？", isPresented: $isConfirmingCleanTraffic) {
            Button("清零流量", role: .destructive) {
                Task {
                    await viewModel.cleanTraffic(systemInfo: appViewModel.systemInfo)
                }
            }
            Button("取消", role: .cancel) {}
        }
        .confirmationDialog(
            "确认删除离线设备记录？",
            isPresented: Binding(
                get: { removingOfflineClient != nil },
                set: { if !$0 { removingOfflineClient = nil } }
            ),
            titleVisibility: .visible,
            presenting: removingOfflineClient
        ) { client in
            Button("删除「\(client.displayName)」", role: .destructive) {
                let mac = client.normalizedMAC
                removingOfflineClient = nil
                Task {
                    await viewModel.removeOfflineClient(
                        mac: mac,
                        systemInfo: appViewModel.systemInfo
                    )
                }
            }
            Button("取消", role: .cancel) {
                removingOfflineClient = nil
            }
        } message: { client in
            Text("将从历史记录中移除 \(client.displayName) (\(client.normalizedMAC))。")
        }
    }

    // MARK: - Cards

    private var summaryControlCard: some View {
        SectionCardView(
            title: "客户端概览与全局控制",
            systemImage: "person.2.wave.2",
            subtitle: "在线 \(viewModel.onlineTotalCount) 台 · 离线 \(viewModel.offlineTotalCount) 台",
            headerAccessory: {
                HStack(spacing: 8) {
                    if viewModel.systemStatus?.supportsAccessControlMode ?? true {
                        Button("黑白名单管理") {
                            isShowingAccessControlSheet = true
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }

                    Button("清零流量") {
                        isConfirmingCleanTraffic = true
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(viewModel.isSavingClientAction)
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 12) {
                FlowLayout(spacing: 8, lineSpacing: 8) {
                    StatusBadgeView(
                        text: "无线在线 \(viewModel.clientsStatus.wirelessTotal)",
                        tone: .accent,
                        systemImage: "wifi"
                    )
                    StatusBadgeView(
                        text: "有线在线 \(viewModel.clientsStatus.cableTotal)",
                        tone: .positive,
                        systemImage: "cable.connector"
                    )
                    if let usb = viewModel.clientsStatus.usbethTotal, usb > 0 {
                        StatusBadgeView(
                            text: "USB 共享 \(usb)",
                            tone: .neutral,
                            systemImage: "cable.connector.horizontal"
                        )
                    }
                    StatusBadgeView(
                        text: "访问控制：\(viewModel.accessControlConfig.resolvedMode.shortTitle) (\(viewModel.accessControlConfig.activeMACList.count))",
                        tone: .neutral,
                        systemImage: "hand.raised"
                    )
                }

                Divider()

                FlowLayout(spacing: 16, lineSpacing: 10) {
                    Toggle("5 秒自动刷新", isOn: $viewModel.isAutoRefreshEnabled)
                        .toggleStyle(.switch)
                        .controlSize(.small)

                    Toggle("按比特率显示 (bps)", isOn: $viewModel.useBitSpeedUnit)
                        .toggleStyle(.switch)
                        .controlSize(.small)

                    Toggle(
                        "自动清理离线设备",
                        isOn: Binding(
                            get: { viewModel.clientsStatus.autoRemoveOffline },
                            set: { newValue in
                                Task {
                                    await viewModel.setAutoRemoveOffline(newValue, systemInfo: appViewModel.systemInfo)
                                }
                            }
                        )
                    )
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .disabled(viewModel.isSavingClientAction)
                }
            }
        }
    }

    private var speedLimitConflictBanner: some View {
        SectionCardView(
            title: "单设备限速当前不可用",
            systemImage: "exclamationmark.triangle.fill"
        ) {
            HStack {
                Text("以下互斥功能处于启用状态：\(viewModel.speedLimitDisableReasons().joined(separator: "、"))。硬件加速或队列管理启用时，单设备 QoS 限速规则将被旁路。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Spacer()
                StatusBadgeView(text: "限速已禁用", tone: .warning)
            }
        }
    }

    private var filterAndSortCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            FlowLayout(spacing: 10, lineSpacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField("搜索设备名称、别名、MAC 或 IP 地址...", text: $viewModel.searchQuery)
                        .textFieldStyle(.plain)
                    if !viewModel.searchQuery.isEmpty {
                        Button {
                            viewModel.searchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help("清除搜索")
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color.primary.opacity(0.12), lineWidth: 1)
                )
                .frame(minWidth: 240, maxWidth: 420)

                Picker("排序字段", selection: $viewModel.sortField) {
                    ForEach(ClientSortField.allCases) { field in
                        Text(field.title).tag(field)
                    }
                }
                .frame(minWidth: 160, maxWidth: 210)

                Picker("排序方向", selection: $viewModel.sortOrder) {
                    ForEach(ClientSortOrder.allCases) { order in
                        Text(order.title).tag(order)
                    }
                }
                .pickerStyle(.segmented)
                .fixedSize()
            }

            FlowLayout(spacing: 6, lineSpacing: 6) {
                ForEach(ClientQuickFilter.allCases) { filter in
                    let isSelected = quickFilter == filter
                    Button {
                        quickFilter = filter
                    } label: {
                        Text(filter.title)
                            .font(.caption.weight(isSelected ? .semibold : .regular))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(
                                isSelected ? Color.accentColor.opacity(0.16) : Color.primary.opacity(0.05),
                                in: Capsule()
                            )
                            .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder
    private var onlineClientsSection: some View {
        if quickFilter != .offline {
            let online = viewModel.onlineClients.filter { matchesQuickFilter($0, isOnline: true) }
            let lastOnlineID = online.last?.id

            SectionCardView(
                title: "在线设备 (\(online.count))",
                systemImage: "wifi",
                subtitle: "实时网速每 5 秒刷新"
            ) {
                if online.isEmpty {
                    EmptyInlineStateView(
                        title: "没有符合条件的在线设备",
                        systemImage: "wifi.slash"
                    )
                } else {
                    LazyVStack(spacing: 10) {
                        ForEach(online) { client in
                            clientRow(client, isOnline: true)
                            if client.id != lastOnlineID {
                                Divider()
                            }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var offlineClientsSection: some View {
        if quickFilter != .online {
            let allOffline = viewModel.offlineClients
            let filteredOffline = allOffline.filter { matchesQuickFilter($0, isOnline: false) }
            let visibleOffline = Array(filteredOffline.prefix(viewModel.offlinePageLimit))
            let lastVisibleOfflineID = visibleOffline.last?.id

            SectionCardView(
                title: "离线设备 (\(filteredOffline.count))",
                systemImage: "wifi.slash",
                subtitle: "已连接过的历史客户端记录",
                headerAccessory: {
                    if !allOffline.isEmpty {
                        Button("清空所有离线设备", role: .destructive) {
                            isConfirmingClearOffline = true
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(viewModel.isSavingClientAction)
                    }
                }
            ) {
                VStack(alignment: .leading, spacing: 12) {
                    if filteredOffline.isEmpty {
                        EmptyInlineStateView(
                            title: allOffline.isEmpty ? "暂无离线设备记录" : "没有符合条件的离线设备",
                            systemImage: "tray"
                        )
                    } else {
                        LazyVStack(spacing: 10) {
                            ForEach(visibleOffline) { client in
                                clientRow(client, isOnline: false)
                                if client.id != lastVisibleOfflineID {
                                    Divider()
                                }
                            }
                        }

                        if filteredOffline.count > viewModel.offlinePageLimit {
                            HStack {
                                Spacer()
                                Button("加载更多离线设备 (还有 \(filteredOffline.count - viewModel.offlinePageLimit) 台)") {
                                    viewModel.offlinePageLimit += 50
                                }
                                .buttonStyle(.bordered)
                                Spacer()
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Client Row

    private func clientRow(_ client: ClientInfo, isOnline: Bool) -> some View {
        let bindEntry = viewModel.staticBindEntry(for: client)
        let bindWarning = viewModel.staticBindWarning(for: client, bindEntry: bindEntry)
        let isBlocked = viewModel.isAccessBlocked(client: client)
        let vpnItem = viewModel.vpnUsingItem(for: client)
        let hasRandomMACWarning = client.isRandomMAC && (client.hasSpeedLimit || isBlocked || bindEntry != nil)
        let accessSwitchDisabled = viewModel.isAccessSwitchDisabled(client: client, isBlocked: isBlocked)

        return ClientRowContainer {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: client.resolvedDeviceClass.systemImage)
                    .font(.title2)
                    .foregroundStyle(isOnline ? Color.accentColor : .secondary)
                    .frame(width: 32, height: 32)
                    .padding(.top, 2)

                VStack(alignment: .leading, spacing: 6) {
                    FlowLayout(spacing: 6, lineSpacing: 6) {
                        Text(client.displayName)
                            .font(.headline)

                        if client.remote {
                            StatusBadgeView(text: "本机", tone: .accent, systemImage: "laptopcomputer")
                        }

                        StatusBadgeView(
                            text: client.linkDescriptor.label,
                            tone: isOnline ? .positive : .neutral,
                            systemImage: client.linkDescriptor.systemImage
                        )

                        if let vpnItem, let vpnText = vpnItem.usingState.badgeText {
                            StatusBadgeView(text: vpnText, tone: vpnItem.usingState.badgeTone, systemImage: "lock.shield")
                        }

                        if hasRandomMACWarning {
                            StatusBadgeView(text: "随机 MAC", tone: .warning, systemImage: "exclamationmark.triangle")
                        }

                        if isBlocked {
                            StatusBadgeView(
                                text: viewModel.accessControlConfig.resolvedMode == .black ? "已拉黑" : "白名单放行",
                                tone: viewModel.accessControlConfig.resolvedMode == .black ? .critical : .positive
                            )
                        }
                    }

                    FlowLayout(spacing: 14, lineSpacing: 4) {
                        Text("MAC: \(client.normalizedMAC)")
                            .monospaced()
                            .textSelection(.enabled)
                        if !client.briefIP.isEmpty {
                            Text("IP: \(client.briefIP)")
                                .monospaced()
                                .textSelection(.enabled)
                        }
                        if let bindEntry {
                            Text("静态 IP: \(bindEntry.ip)")
                                .monospaced()
                                .textSelection(.enabled)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)

                    if isOnline {
                        FlowLayout(spacing: 14, lineSpacing: 4) {
                            Label(
                                "下载 \(ClientsValidation.formatSpeed(client.effectiveRxBytesPerSec, useBits: viewModel.useBitSpeedUnit))",
                                systemImage: "arrow.down"
                            )
                            Label(
                                "上传 \(ClientsValidation.formatSpeed(client.effectiveTxBytesPerSec, useBits: viewModel.useBitSpeedUnit))",
                                systemImage: "arrow.up"
                            )
                            Text(
                                "累计 ↓ \(ClientsValidation.formatBytes(client.totalRx.value)) · ↑ \(ClientsValidation.formatBytes(client.totalTx.value))"
                            )
                            .foregroundStyle(.secondary)
                        }
                        .font(.caption)
                        .monospacedDigit()
                    } else {
                        Text(
                            "累计流量 ↓ \(ClientsValidation.formatBytes(client.totalRx.value)) · ↑ \(ClientsValidation.formatBytes(client.totalTx.value))"
                        )
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                    }

                    if client.hasSpeedLimit {
                        Text(
                            "限速：下载 \(ClientsValidation.formatSpeedLimitKBps(client.limitRx.value)) · 上传 \(ClientsValidation.formatSpeedLimitKBps(client.limitTx.value))"
                        )
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.orange)
                    }

                    if let bindWarning {
                        switch bindWarning {
                        case .differentSubnet, .differentActiveIP:
                            Text(bindWarning.message)
                                .font(.caption)
                                .foregroundStyle(.orange)
                        case .noIPv4:
                            EmptyView()
                        }
                    }
                }

                Spacer(minLength: 12)

                VStack(alignment: .trailing, spacing: 6) {
                    HStack(spacing: 6) {
                        Button("编辑") {
                            editingInfoClient = client
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Button("限速") {
                            speedLimitClient = client
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(!viewModel.isSpeedLimitAvailable())

                        if viewModel.systemStatus?.supportsStaticBindMode ?? true {
                            Button(bindEntry == nil ? "绑定 IP" : "已绑定") {
                                staticBindClient = client
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }

                        if viewModel.supportsVPNFeature(systemInfo: appViewModel.systemInfo)
                            && viewModel.hasActionableVPNTunnels(for: client) {
                            Button("VPN") {
                                vpnTunnelsClient = client
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                    }

                    HStack(spacing: 8) {
                        if viewModel.systemStatus?.supportsAccessControlMode ?? true {
                            Toggle(
                                viewModel.accessControlConfig.resolvedMode == .black ? "拉黑" : "允许",
                                isOn: Binding(
                                    get: { isBlocked },
                                    set: { newVal in
                                        Task {
                                            await viewModel.toggleClientAccess(
                                                client: client,
                                                enabled: newVal,
                                                systemInfo: appViewModel.systemInfo
                                            )
                                        }
                                    }
                                )
                            )
                            .toggleStyle(.switch)
                            .controlSize(.small)
                            .disabled(accessSwitchDisabled || viewModel.isSavingClientAction)
                        }

                        if !isOnline {
                            Button("删除", role: .destructive) {
                                removingOfflineClient = client
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(viewModel.isSavingClientAction)
                        }
                    }
                }
            }
        }
        .contextMenu {
            if !client.briefIP.isEmpty {
                Button("复制 IP 地址") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(client.briefIP, forType: .string)
                    appViewModel.toastManager.showInfo("已复制 IP：\(client.briefIP)")
                }
            }
            Button("复制 MAC 地址") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(client.normalizedMAC, forType: .string)
                appViewModel.toastManager.showInfo("已复制 MAC：\(client.normalizedMAC)")
            }
            Divider()
            Button("编辑设备信息") {
                editingInfoClient = client
            }
            if viewModel.isSpeedLimitAvailable() {
                Button("设备限速") {
                    speedLimitClient = client
                }
            }
            if viewModel.systemStatus?.supportsStaticBindMode ?? true {
                Button(bindEntry == nil ? "静态 IP 绑定" : "编辑静态绑定") {
                    staticBindClient = client
                }
            }
            if !isOnline {
                Divider()
                Button("删除离线记录", role: .destructive) {
                    removingOfflineClient = client
                }
            }
        }
    }
}

private struct ClientRowContainer<Content: View>: View {
    @ViewBuilder let content: () -> Content
    @State private var isHovered = false

    var body: some View {
        content()
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(
                isHovered ? Color.primary.opacity(0.035) : Color.clear,
                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
            )
            .onHover { hovering in
                isHovered = hovering
            }
    }
}
