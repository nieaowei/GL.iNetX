import SwiftUI

struct ContentView: View {
    @Bindable var viewModel: RouterAppViewModel
    @State private var expandedGroups: Set<SidebarHubGroup> = SidebarHubGroup.defaultExpanded
    @State private var sidebarSearchQuery: String = ""
    @FocusState private var isSidebarSearchFocused: Bool

    private var trimmedSearchQuery: String {
        sidebarSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isSearching: Bool {
        !trimmedSearchQuery.isEmpty
    }

    private var filteredSearchDestinations: [SidebarDestination] {
        guard isSearching else { return [] }
        return viewModel.allVisibleDestinations().filter { matchesSearch($0) }
    }

    private var areAllGroupsExpanded: Bool {
        expandedGroups.count == SidebarHubGroup.allCases.count
    }

    private var activeHubTabs: [SidebarDestination] {
        guard let hub = viewModel.selectedDestination.sidebarHub else {
            return []
        }
        return viewModel.visibleTabs(for: hub)
    }

    private var shouldShowHubTabBar: Bool {
        let isUnlocked = viewModel.selectedDestination == .connectionSettings
            || viewModel.selectedDestination == .overview
            || viewModel.connectionState.isConnected
        return isUnlocked && activeHubTabs.count > 1
    }

    var body: some View {
        NavigationSplitView {
            sidebarContent
                .listStyle(.sidebar)
                .navigationSplitViewColumnWidth(min: 215, ideal: 245, max: 300)
                .safeAreaInset(edge: .top, spacing: 8) {
                    sidebarSearchBar
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    SidebarStatusFooterView(viewModel: viewModel)
                }
        } detail: {
            detailView(for: viewModel.selectedDestination)
                .safeAreaInset(edge: .top, spacing: 0) {
                    if viewModel.isUsingInsecureHTTPConnection && viewModel.selectedDestination != .connectionSettings {
                        insecureHTTPPersistentBanner
                    }
                }
                .toolbar {
                    if shouldShowHubTabBar {
                        ToolbarItem(placement: .principal) {
                            ToolbarSegmentedPicker(
                                "页面切换",
                                selection: destinationTabBinding(for: activeHubTabs),
                                data: activeHubTabs,
                                title: \.shortTabTitle
                            )
                            .id(activeHubTabs.map(\.id))
                        }
                    }
                }
        }
        .toastOverlay(manager: viewModel.toastManager)
        .onReceive(NotificationCenter.default.publisher(for: .glFocusSidebarSearch)) { _ in
            isSidebarSearchFocused = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .glRouterCertificateMismatch)) { notification in
            if let event = notification.object as? CertificateMismatchEvent {
                viewModel.pendingCertificateMismatch = event
            }
        }
        .alert(
            "路由器 HTTPS 证书已变更",
            isPresented: Binding(
                get: { viewModel.pendingCertificateMismatch != nil },
                set: { if !$0 { viewModel.dismissPendingCertificateMismatch() } }
            ),
            presenting: viewModel.pendingCertificateMismatch
        ) { _ in
            Button("信任新证书并重连", role: .destructive) {
                Task { await viewModel.trustPendingCertificateAndReconnect() }
            }
            Button("取消", role: .cancel) {
                viewModel.dismissPendingCertificateMismatch()
            }
        } message: { event in
            Text("检测到主机 \(event.endpointDisplay) 的 TLS 证书指纹与先前信任记录不一致（可能是固件重置或中间人攻击）。\n\n原指纹：\(event.formattedExpected)\n新指纹：\(event.formattedActual)")
        }
        .alert(
            "放弃未保存的更改？",
            isPresented: Binding(
                get: { viewModel.pendingNavigationDestination != nil },
                set: { if !$0 { viewModel.cancelPendingNavigation() } }
            )
        ) {
            Button("放弃并切换", role: .destructive) {
                viewModel.confirmDiscardUnsavedChangesAndNavigate()
            }
            Button("继续编辑", role: .cancel) {
                viewModel.cancelPendingNavigation()
            }
        } message: {
            Text("当前“\(localizedDisplayString(viewModel.unsavedChangesPageTitle ?? "此页面"))”存在尚未保存的修改，切换页面将丢失这些草稿。")
        }
        .alert(
            "已保存的连接使用明文 HTTP",
            isPresented: $viewModel.pendingInsecureAutoConnect
        ) {
            Button("升级为 HTTPS 并连接") {
                Task { await viewModel.upgradeSavedHTTPToHTTPSAndConnect() }
            }
            Button("仍使用 HTTP 连接", role: .destructive) {
                Task { await viewModel.confirmInsecureHTTPAutoConnect() }
            }
            Button("暂不连接", role: .cancel) {
                viewModel.dismissInsecureHTTPAutoConnect()
            }
        } message: {
            Text("检测到已保存的路由器凭据（\(viewModel.host)）未启用 HTTPS。继续以 HTTP 连接会在局域网内明文传输会话令牌与配置数据，建议升级为 HTTPS 后再连接。")
        }
        .onChange(of: viewModel.selectedDestination) { _, newDestination in
            if let group = newDestination.sidebarHub?.group {
                expandedGroups.insert(group)
            }
        }
        .task {
            await viewModel.bootstrapIfNeeded()
        }
    }

    @ViewBuilder
    private var sidebarContent: some View {
        if isSearching {
            List(selection: destinationSelectionBinding) {
                if filteredSearchDestinations.isEmpty {
                    VStack(spacing: 6) {
                        Image(systemName: "magnifyingglass")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                        Text("未找到匹配“\(trimmedSearchQuery)”的功能")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                } else {
                    ForEach(filteredSearchDestinations) { destination in
                        HStack(spacing: 6) {
                            Label(destination.title, systemImage: destination.systemImage)
                            Spacer(minLength: 4)
                            if let hub = destination.sidebarHub, hub.orderedDestinations.count > 1 {
                                Text(viewModel.displayTitle(for: hub))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                        .tag(destination)
                    }
                }
            }
        } else {
            List(selection: hubSelectionBinding) {
                ForEach(SidebarHub.pinnedHubs) { hub in
                    if !viewModel.visibleTabs(for: hub).isEmpty {
                        Label(viewModel.displayTitle(for: hub), systemImage: hub.systemImage)
                            .tag(hub)
                    }
                }

                ForEach(SidebarHubGroup.allCases) { group in
                    let hubs = viewModel.visibleHubs(for: group)
                    if !hubs.isEmpty {
                        Section(isExpanded: expansionBinding(for: group)) {
                            ForEach(hubs) { hub in
                                Label(viewModel.displayTitle(for: hub), systemImage: hub.systemImage)
                                    .tag(hub)
                            }
                        } header: {
                            Text(group.title)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func detailView(for destination: SidebarDestination) -> some View {
        let keepVisibleForRecovery = viewModel.isAwaitingRebootRecovery
            && (destination == .reset || destination == .upgrade)
        if destination != .connectionSettings
            && destination != .overview
            && !viewModel.connectionState.isConnected
            && !keepVisibleForRecovery {
            DisconnectedGateView(appViewModel: viewModel, destinationTitle: destination.title)
        } else {
            switch destination {
            case .internetAccess, .multiWAN, .networkMode:
                InternetDetailContainer(destination: destination, appViewModel: viewModel)
            case .wireless, .easyMesh:
                WirelessDetailContainer(destination: destination, appViewModel: viewModel)
            case .clients, .flowStatistics, .parentalControl, .contentProtection:
                ClientsDetailContainer(destination: destination, appViewModel: viewModel)
            case .vpnDashboard, .wireGuardClient, .openVPNClient, .wireGuardServer, .openVPNServer, .tor:
                VPNDetailContainer(destination: destination, appViewModel: viewModel)
            case .adGuardHome, .tailscale, .zeroTier, .networkStorage, .dynamicDNS, .goodCloud, .plugins, .sdk4Plugin:
                ApplicationsDetailContainer(destination: destination, appViewModel: viewModel)
            case .ethernetPorts, .vlan, .staticIPReservation, .igmp, .ipv6, .dns,
                 .natAcceleration, .qos, .sqm, .acl, .firewall, .openPorts, .natAndUPnP,
                 .managementControl, .networkQuality:
                NetworkDetailContainer(destination: destination, appViewModel: viewModel)
            case .overview, .adminPassword, .securityScan, .switchButton, .timezone, .timedTask,
                 .upgrade, .reset, .logView, .advancedLuCI, .connectionSettings:
                SystemDetailContainer(destination: destination, appViewModel: viewModel)
            }
        }
    }

    private func matchesSearch(_ destination: SidebarDestination) -> Bool {
        guard isSearching else { return true }
        let hubMatches: Bool
        if let hub = destination.sidebarHub {
            hubMatches = viewModel.displayTitle(for: hub).localizedCaseInsensitiveContains(trimmedSearchQuery)
                || hub.title.localizedCaseInsensitiveContains(trimmedSearchQuery)
                || (hub.group?.title.localizedCaseInsensitiveContains(trimmedSearchQuery) ?? false)
        } else {
            hubMatches = false
        }
        return destination.title.localizedCaseInsensitiveContains(trimmedSearchQuery)
            || destination.shortTabTitle.localizedCaseInsensitiveContains(trimmedSearchQuery)
            || destination.webViewKey.localizedCaseInsensitiveContains(trimmedSearchQuery)
            || hubMatches
            || destination.searchKeywords.contains { $0.localizedCaseInsensitiveContains(trimmedSearchQuery) }
    }

    private var insecureHTTPPersistentBanner: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .font(.callout)

                Text("当前使用明文 HTTP 连接，会话令牌与配置数据未加密传输。")
                    .font(.caption)
                    .foregroundStyle(.primary)
                    .lineLimit(2)

                Spacer(minLength: 8)

                Button("升级为 HTTPS") {
                    Task { await viewModel.upgradeSavedHTTPToHTTPSAndConnect() }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

                Button("连接设置") {
                    viewModel.requestNavigation(to: .connectionSettings)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Color.orange.opacity(0.12))

            Divider()
        }
    }

    private var sidebarSearchBar: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    TextField("搜索功能 (⌘K)", text: $sidebarSearchQuery)
                        .textFieldStyle(.plain)
                        .font(.callout)
                        .focused($isSidebarSearchFocused)
                        .onExitCommand {
                            sidebarSearchQuery = ""
                            isSidebarSearchFocused = false
                        }

                    if isSearching {
                        Button {
                            sidebarSearchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("清除搜索")
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                if !isSearching {
                    Button {
                        if areAllGroupsExpanded {
                            expandedGroups = SidebarHubGroup.compactExpanded
                        } else {
                            expandedGroups = Set(SidebarHubGroup.allCases)
                        }
                    } label: {
                        Image(systemName: areAllGroupsExpanded ? "rectangle.compress.vertical" : "rectangle.expand.vertical")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(width: 24, height: 24)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(areAllGroupsExpanded ? "折叠次要分组" : "展开全部导航分组")
                    .accessibilityLabel(areAllGroupsExpanded ? "折叠次要分组" : "展开全部导航分组")
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)

            Divider()
        }
        .background(.ultraThinMaterial)
    }

    private var hubSelectionBinding: Binding<SidebarHub?> {
        Binding(
            get: { viewModel.selectedDestination.sidebarHub },
            set: { newHub in
                guard let newHub else { return }
                let tabs = viewModel.visibleTabs(for: newHub)
                if tabs.contains(viewModel.selectedDestination) {
                    return
                }
                if let preferredTab = viewModel.preferredDestination(for: newHub) {
                    viewModel.requestNavigation(to: preferredTab)
                }
            }
        )
    }

    private func destinationTabBinding(for tabs: [SidebarDestination]) -> Binding<SidebarDestination> {
        Binding(
            get: {
                tabs.contains(viewModel.selectedDestination)
                    ? viewModel.selectedDestination
                    : (tabs.first ?? viewModel.selectedDestination)
            },
            set: { newValue in
                viewModel.requestNavigation(to: newValue)
            }
        )
    }

    private var destinationSelectionBinding: Binding<SidebarDestination?> {
        Binding(
            get: { viewModel.selectedDestination },
            set: { newValue in
                if let newValue {
                    viewModel.requestNavigation(to: newValue)
                }
            }
        )
    }

    private func expansionBinding(for group: SidebarHubGroup) -> Binding<Bool> {
        Binding(
            get: { expandedGroups.contains(group) },
            set: { isExpanded in
                if isExpanded {
                    expandedGroups.insert(group)
                } else {
                    expandedGroups.remove(group)
                }
            }
        )
    }
}

private struct SidebarStatusFooterView: View {
    let viewModel: RouterAppViewModel
    @State private var isFooterHovered: Bool = false

    private var isSelected: Bool {
        viewModel.selectedDestination == .connectionSettings
    }

    private var canQuickReconnect: Bool {
        switch viewModel.connectionState {
        case .error:
            return viewModel.hasSavedCredentials
        case .disconnected:
            return viewModel.hasSavedCredentials
        default:
            return false
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Divider()
            HStack(spacing: 8) {
                Button {
                    viewModel.requestNavigation(to: .connectionSettings)
                } label: {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(statusColor)
                            .frame(width: 8, height: 8)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(viewModel.overview?.modelName ?? "GL.iNetX")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                            Text(statusSubtitle)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }

                        Spacer(minLength: 4)

                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
                    .background(
                        isSelected
                            ? Color.accentColor.opacity(0.16)
                            : (isFooterHovered ? Color.primary.opacity(0.06) : Color.clear),
                        in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .stroke(isSelected ? Color.accentColor.opacity(0.45) : Color.clear, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                .help("打开连接设置 (⌘,)")
                .onHover { hovering in
                    if isFooterHovered != hovering {
                        isFooterHovered = hovering
                    }
                }

                if canQuickReconnect {
                    Button {
                        Task {
                            await viewModel.connectAndSave(persistToKeychain: false)
                        }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                            .frame(width: 24, height: 24)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("重新连接路由器")
                    .accessibilityLabel("重新连接路由器")
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
        .background(.ultraThinMaterial)
    }

    private var statusColor: Color {
        switch viewModel.connectionState {
        case .connected:
            return viewModel.useHTTPS ? .green : .orange
        case .connecting:
            return .orange
        case .disconnected:
            return .secondary
        case .error:
            return .red
        }
    }

    private var statusSubtitle: String {
        switch viewModel.connectionState {
        case .connected:
            if !viewModel.useHTTPS {
                return String(localized: "HTTP（未加密）· \(viewModel.host)")
            }
            return viewModel.host
        case .connecting:
            return String(localized: "正在连接 \(viewModel.host)...")
        case .disconnected:
            return String(localized: "未连接 · 点击配置")
        case .error:
            return String(localized: "连接异常 · 点击查看")
        }
    }
}
