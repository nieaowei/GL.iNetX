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
        case .all: return L10n.Common.all
        case .online: return L10n.Clients.onlineOnly
        case .offline: return L10n.Clients.offlineOnly
        case .limited: return L10n.Clients.rateLimited
        case .blocked: return L10n.Clients.accessRestricted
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
    @State private var blockingClientConfirmation: ClientInfo?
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
            emptyTitle: L10n.Clients.noConnectedDevices,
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
        .navigationTitle(L10n.Common.clientManagement)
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
        .confirmationDialog(L10n.Clients.clearAllOfflineDeviceRecords, isPresented: $isConfirmingClearOffline) {
            Button(L10n.Clients.clearOfflineDevices, role: .destructive) {
                Task {
                    await viewModel.clearAllOfflineClients(systemInfo: appViewModel.systemInfo)
                }
            }
            Button(L10n.Common.cancel, role: .cancel) {}
        }
        .confirmationDialog(L10n.Clients.resetCumulativeTrafficStatisticsAll, isPresented: $isConfirmingCleanTraffic) {
            Button(L10n.Clients.resetTraffic, role: .destructive) {
                Task {
                    await viewModel.cleanTraffic(systemInfo: appViewModel.systemInfo)
                }
            }
            Button(L10n.Common.cancel, role: .cancel) {}
        }
        .confirmationDialog(
            L10n.Clients.deleteOfflineDeviceRecords,
            isPresented: Binding(
                get: { removingOfflineClient != nil },
                set: { if !$0 { removingOfflineClient = nil } }
            ),
            titleVisibility: .visible,
            presenting: removingOfflineClient
        ) { client in
            Button(L10n.Common.deleteFormatted(client.displayName), role: .destructive) {
                let mac = client.normalizedMAC
                removingOfflineClient = nil
                Task {
                    await viewModel.removeOfflineClient(
                        mac: mac,
                        systemInfo: appViewModel.systemInfo
                    )
                }
            }
            Button(L10n.Common.cancel, role: .cancel) {
                removingOfflineClient = nil
            }
        } message: { client in
            Text(L10n.Clients.removesFromHistory(client.displayName, client.normalizedMAC))
        }
        .confirmationDialog(
            L10n.Clients.blockClient,
            isPresented: Binding(
                get: { blockingClientConfirmation != nil },
                set: { if !$0 { blockingClientConfirmation = nil } }
            ),
            titleVisibility: .visible,
            presenting: blockingClientConfirmation
        ) { client in
            Button(L10n.Clients.blockFormatted(client.displayName), role: .destructive) {
                blockingClientConfirmation = nil
                Task {
                    await viewModel.toggleClientAccess(
                        client: client,
                        enabled: true,
                        systemInfo: appViewModel.systemInfo
                    )
                }
            }
            Button(L10n.Common.cancel, role: .cancel) {
                blockingClientConfirmation = nil
            }
        } message: { client in
            Text(L10n.Clients.onceBlockedDeviceWillImmediately(client.displayName, client.normalizedMAC))
        }
    }

    // MARK: - Cards

    private var summaryControlCard: some View {
        SectionCardView(
            title: L10n.Clients.clientOverviewGlobalControls,
            systemImage: "person.2.wave.2",
            subtitle: L10n.Clients.onlineOffline(viewModel.onlineTotalCount, viewModel.offlineTotalCount),
            headerAccessory: {
                HStack(spacing: 8) {
                    if viewModel.systemStatus?.supportsAccessControlMode ?? true {
                        Button(L10n.Common.macAccessControlList) {
                            isShowingAccessControlSheet = true
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }

                    Button(L10n.Clients.resetTraffic) {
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
                        text: L10n.Clients.wirelessOnline(viewModel.clientsStatus.wirelessTotal),
                        tone: .accent,
                        systemImage: "wifi"
                    )
                    StatusBadgeView(
                        text: L10n.Clients.wiredOnline(viewModel.clientsStatus.cableTotal),
                        tone: .positive,
                        systemImage: "cable.connector"
                    )
                    if let usb = viewModel.clientsStatus.usbethTotal, usb > 0 {
                        StatusBadgeView(
                            text: L10n.Clients.usbShare(usb),
                            tone: .neutral,
                            systemImage: "cable.connector.horizontal"
                        )
                    }
                    StatusBadgeView(
                        text: L10n.Clients.macAccessList(viewModel.accessControlConfig.resolvedMode.shortTitle, viewModel.accessControlConfig.activeMACList.count),
                        tone: .neutral,
                        systemImage: "hand.raised"
                    )
                }

                Divider()

                FlowLayout(spacing: 16, lineSpacing: 10) {
                    Toggle(L10n.Clients.autoRefreshEvery5s, isOn: $viewModel.isAutoRefreshEnabled)
                        .toggleStyle(.switch)
                        .controlSize(.small)

                    Toggle(L10n.Clients.showBitrateBps, isOn: $viewModel.useBitSpeedUnit)
                        .toggleStyle(.switch)
                        .controlSize(.small)

                    Toggle(
                        L10n.Clients.autoCleanOfflineDevices,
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
            title: L10n.Clients.perDeviceSpeedLimitUnavailable,
            systemImage: "exclamationmark.triangle.fill"
        ) {
            HStack {
                Text(L10n.Clients.conflictingFeaturesEnabledPerDevice(viewModel.speedLimitDisableReasons().joined(separator: L10n.Common.listSeparator)))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Spacer()
                StatusBadgeView(text: L10n.Clients.speedLimitDisabled, tone: .warning)
            }
        }
    }

    private var filterAndSortCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            FlowLayout(spacing: 10, lineSpacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField(L10n.Clients.searchDeviceNameAliasMac, text: $viewModel.searchQuery)
                        .textFieldStyle(.plain)
                    if !viewModel.searchQuery.isEmpty {
                        Button {
                            viewModel.searchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help(L10n.Common.clearSearch)
                        .accessibilityLabel(L10n.Common.clearSearch)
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

                Picker(L10n.Clients.sortBy, selection: $viewModel.sortField) {
                    ForEach(ClientSortField.allCases) { field in
                        Text(field.title).tag(field)
                    }
                }
                .frame(minWidth: 160, maxWidth: 210)

                Picker(L10n.Clients.sortOrder, selection: $viewModel.sortOrder) {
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
                title: L10n.Clients.onlineDevices(online.count),
                systemImage: "wifi",
                subtitle: L10n.Clients.realTimeSpeedRefreshesEvery
            ) {
                if online.isEmpty {
                    EmptyInlineStateView(
                        title: L10n.Clients.noMatchingOnlineDevices,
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
                title: L10n.Clients.offlineDevices(filteredOffline.count),
                systemImage: "wifi.slash",
                subtitle: L10n.Clients.previouslyConnectedClientHistory,
                headerAccessory: {
                    if !allOffline.isEmpty {
                        Button(L10n.Clients.clearAllOfflineDevices, role: .destructive) {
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
                            title: allOffline.isEmpty ? L10n.Clients.noOfflineDeviceRecords : L10n.Clients.noMatchingOfflineDevices,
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
                                Button(L10n.Clients.loadMoreOfflineDevicesRemaining(filteredOffline.count - viewModel.offlinePageLimit)) {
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
        let bindWarningText: String? = switch bindWarning {
        case .differentSubnet, .differentActiveIP:
            bindWarning?.message
        case .noIPv4, nil:
            nil
        }
        let isBlocked = viewModel.isAccessBlocked(client: client)
        let vpnItem = viewModel.vpnUsingItem(for: client)
        let hasRandomMACWarning = client.isRandomMAC && (client.hasSpeedLimit || isBlocked || bindEntry != nil)
        let accessSwitchDisabled = viewModel.isAccessSwitchDisabled(client: client, isBlocked: isBlocked)
        let snapshot = ClientRowSnapshot(
            client: client,
            isOnline: isOnline,
            bindEntryIP: bindEntry?.ip,
            bindWarningText: bindWarningText,
            isBlocked: isBlocked,
            accessControlMode: viewModel.accessControlConfig.resolvedMode,
            vpnBadgeText: vpnItem?.usingState.badgeText,
            vpnBadgeTone: vpnItem?.usingState.badgeTone,
            hasRandomMACWarning: hasRandomMACWarning,
            useBitSpeedUnit: viewModel.useBitSpeedUnit,
            isSpeedLimitAvailable: viewModel.isSpeedLimitAvailable(),
            supportsStaticBindMode: viewModel.systemStatus?.supportsStaticBindMode ?? true,
            supportsAccessControlMode: viewModel.systemStatus?.supportsAccessControlMode ?? true,
            showsVPNButton: viewModel.supportsVPNFeature(systemInfo: appViewModel.systemInfo)
                && viewModel.hasActionableVPNTunnels(for: client),
            accessSwitchDisabled: accessSwitchDisabled,
            isSavingClientAction: viewModel.isSavingClientAction
        )

        return ClientRowView(
            snapshot: snapshot,
            onEditInfo: { editingInfoClient = client },
            onEditSpeedLimit: { speedLimitClient = client },
            onEditStaticBind: { staticBindClient = client },
            onEditVPNTunnels: { vpnTunnelsClient = client },
            onToggleAccess: { newVal in
                if snapshot.accessControlMode == .black && newVal {
                    blockingClientConfirmation = client
                } else {
                    Task {
                        await viewModel.toggleClientAccess(
                            client: client,
                            enabled: newVal,
                            systemInfo: appViewModel.systemInfo
                        )
                    }
                }
            },
            onDeleteOffline: { removingOfflineClient = client },
            onCopyIP: { ip in
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(ip, forType: .string)
                appViewModel.toastManager.showInfo(L10n.Clients.copiedIp(ip))
            },
            onCopyMAC: { mac in
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(mac, forType: .string)
                appViewModel.toastManager.showInfo(L10n.Clients.copiedMac(mac))
            }
        )
        .equatable()
    }
}

private struct ClientRowSnapshot: Equatable {
    let client: ClientInfo
    let isOnline: Bool
    let bindEntryIP: String?
    let bindWarningText: String?
    let isBlocked: Bool
    let accessControlMode: AccessControlMode
    let vpnBadgeText: String?
    let vpnBadgeTone: StatusBadgeView.StatusTone?
    let hasRandomMACWarning: Bool
    let useBitSpeedUnit: Bool
    let isSpeedLimitAvailable: Bool
    let supportsStaticBindMode: Bool
    let supportsAccessControlMode: Bool
    let showsVPNButton: Bool
    let accessSwitchDisabled: Bool
    let isSavingClientAction: Bool
}

private struct ClientRowView: View, Equatable {
    let snapshot: ClientRowSnapshot
    let onEditInfo: () -> Void
    let onEditSpeedLimit: () -> Void
    let onEditStaticBind: () -> Void
    let onEditVPNTunnels: () -> Void
    let onToggleAccess: (Bool) -> Void
    let onDeleteOffline: () -> Void
    let onCopyIP: (String) -> Void
    let onCopyMAC: (String) -> Void

    nonisolated static func == (lhs: ClientRowView, rhs: ClientRowView) -> Bool {
        lhs.snapshot == rhs.snapshot
    }

    var body: some View {
        let client = snapshot.client
        let isOnline = snapshot.isOnline

        ClientRowContainer {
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
                            StatusBadgeView(text: L10n.Clients.thisDevice, tone: .accent, systemImage: "laptopcomputer")
                        }

                        StatusBadgeView(
                            text: client.linkDescriptor.label,
                            tone: isOnline ? .positive : .neutral,
                            systemImage: client.linkDescriptor.systemImage
                        )

                        if let vpnText = snapshot.vpnBadgeText, let vpnTone = snapshot.vpnBadgeTone {
                            StatusBadgeView(text: vpnText, tone: vpnTone, systemImage: "lock.shield")
                        }

                        if snapshot.hasRandomMACWarning {
                            StatusBadgeView(text: L10n.Common.randomMac, tone: .warning, systemImage: "exclamationmark.triangle")
                        }

                        if snapshot.isBlocked {
                            StatusBadgeView(
                                text: snapshot.accessControlMode == .black ? L10n.Clients.blocked : L10n.Clients.allowlistBypass,
                                tone: snapshot.accessControlMode == .black ? .critical : .positive
                            )
                        }
                    }

                    FlowLayout(spacing: 14, lineSpacing: 4) {
                        Text(L10n.verbatim("MAC: \(client.normalizedMAC)"))
                            .monospaced()
                            .textSelection(.enabled)
                        if !client.briefIP.isEmpty {
                            Text(L10n.verbatim("IP: \(client.briefIP)"))
                                .monospaced()
                                .textSelection(.enabled)
                        }
                        if let bindEntryIP = snapshot.bindEntryIP {
                            Text(L10n.Clients.staticIp(bindEntryIP))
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
                                L10n.Clients.download(ClientsValidation.formatSpeed(client.effectiveRxBytesPerSec, useBits: snapshot.useBitSpeedUnit)),
                                systemImage: "arrow.down"
                            )
                            Label(
                                L10n.Clients.upload(ClientsValidation.formatSpeed(client.effectiveTxBytesPerSec, useBits: snapshot.useBitSpeedUnit)),
                                systemImage: "arrow.up"
                            )
                            Text(
                                L10n.Clients.total(ClientsValidation.formatBytes(client.totalRx.value), ClientsValidation.formatBytes(client.totalTx.value))
                            )
                            .foregroundStyle(.secondary)
                        }
                        .font(.caption)
                        .monospacedDigit()
                    } else {
                        Text(
                            L10n.Clients.totalTraffic(ClientsValidation.formatBytes(client.totalRx.value), ClientsValidation.formatBytes(client.totalTx.value))
                        )
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                    }

                    if client.hasSpeedLimit {
                        Text(
                            L10n.Clients.speedLimitDownUp(ClientsValidation.formatSpeedLimitKBps(client.limitRx.value), ClientsValidation.formatSpeedLimitKBps(client.limitTx.value))
                        )
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.orange)
                    }

                    if let bindWarningText = snapshot.bindWarningText {
                        Text(bindWarningText)
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }

                Spacer(minLength: 12)

                VStack(alignment: .trailing, spacing: 6) {
                    HStack(spacing: 6) {
                        Button(L10n.Common.edit, action: onEditInfo)
                            .buttonStyle(.bordered)
                            .controlSize(.small)

                        Button(L10n.Common.speedLimit, action: onEditSpeedLimit)
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(!snapshot.isSpeedLimitAvailable)

                        if snapshot.supportsStaticBindMode {
                            Button(snapshot.bindEntryIP == nil ? L10n.Clients.bindIp : L10n.Clients.bound, action: onEditStaticBind)
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                        }

                        if snapshot.showsVPNButton {
                            Button(L10n.verbatim("VPN"), action: onEditVPNTunnels)
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                        }
                    }

                    HStack(spacing: 8) {
                        if snapshot.supportsAccessControlMode {
                            Toggle(
                                snapshot.accessControlMode == .black ? L10n.Clients.block : L10n.Common.allow,
                                isOn: Binding(
                                    get: { snapshot.isBlocked },
                                    set: { onToggleAccess($0) }
                                )
                            )
                            .toggleStyle(.switch)
                            .controlSize(.small)
                            .disabled(snapshot.accessSwitchDisabled || snapshot.isSavingClientAction)
                        }

                        if !isOnline {
                            Button(L10n.Common.delete, role: .destructive, action: onDeleteOffline)
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .disabled(snapshot.isSavingClientAction)
                        }
                    }
                }
            }
        }
        .contextMenu {
            if !client.briefIP.isEmpty {
                Button(L10n.Common.copyIpAddress) {
                    onCopyIP(client.briefIP)
                }
            }
            Button(L10n.Common.copyMacAddress) {
                onCopyMAC(client.normalizedMAC)
            }
            Divider()
            Button(L10n.Clients.editDeviceInfo, action: onEditInfo)
            if snapshot.isSpeedLimitAvailable {
                Button(L10n.Clients.deviceSpeedLimit, action: onEditSpeedLimit)
            }
            if snapshot.supportsStaticBindMode {
                Button(snapshot.bindEntryIP == nil ? L10n.Clients.staticIpBinding : L10n.Clients.editStaticBinding, action: onEditStaticBind)
            }
            if !isOnline {
                Divider()
                Button(L10n.Clients.deleteOfflineRecord, role: .destructive, action: onDeleteOffline)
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
