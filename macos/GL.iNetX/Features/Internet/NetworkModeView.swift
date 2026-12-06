import SwiftUI

struct NetworkModeView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: InternetViewModel
    @Bindable var edgeRouterViewModel: NetworkF211ViewModel

    @State private var showApplyConfirmation = false
    @State private var showBridgeWiFiSheet = false
    @State private var hasLoadedOnce = false
    @State private var isValidatingPreconditions = false

    private var availableModes: [NetworkModeOption] {
        NetworkModeOption.availableModes(for: appViewModel.systemInfo)
    }

    private var supportsSecondWAN: Bool {
        appViewModel.systemInfo?.supportsSecondWAN ?? false
    }

    private var isRefreshingAny: Bool {
        viewModel.netmodeIsLoading
            || edgeRouterViewModel.isLoadingEdgeRouter
            || edgeRouterViewModel.isRefreshingEdgeRouter
    }

    private var reloadTrigger: InternetReloadTrigger {
        InternetReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.netmodeIsLoading && !hasLoadedOnce,
            errorMessage: hasLoadedOnce ? nil : viewModel.netmodeErrorMessage,
            retryAction: {
                await reloadAll(isBackgroundEdgeRefresh: false)
            }
        ) {
            PageScrollContainer(maxWidth: .standard) {
                if let lanip = viewModel.lastRouterLANIP, !lanip.isEmpty {
                    SectionCardView(
                        title: "路由模式管理地址已更新",
                        systemImage: "network"
                    ) {
                        HStack {
                            Text("当前路由器管理地址：\(lanip)")
                                .font(.callout)
                                .textSelection(.enabled)
                            Spacer()
                            Button("更新连接地址") {
                                appViewModel.host = lanip
                                appViewModel.toastManager.showInfo("已更新连接地址为 \(lanip)")
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    }
                }

                InlineBannerView(
                    tone: .warning,
                    title: "",
                    message: "更改网络模式会重置部分网络设置，并需要重新连接设备。切换到非路由模式后将无法通过当前地址直接访问管理界面。"
                )

                SectionCardView(
                    title: "网络模式",
                    systemImage: "point.3.connected.trianglepath.dotted",
                    subtitle: "选择路由器在当前网络拓扑中的工作角色",
                    headerAccessory: {
                        StatusBadgeView(text: viewModel.currentNetworkMode.title, tone: .accent)
                    }
                ) {
                    VStack(alignment: .leading, spacing: 14) {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(availableModes) { mode in
                                NetworkModeOptionRow(
                                    mode: mode,
                                    isSelected: viewModel.selectedNetworkMode == mode
                                ) {
                                    viewModel.selectedNetworkMode = mode
                                }
                            }
                        }

                        HStack {
                            Spacer()
                            if viewModel.selectedNetworkMode.requiresWiFiSelection {
                                Button {
                                    Task {
                                        isValidatingPreconditions = true
                                        defer { isValidatingPreconditions = false }
                                        if let error = await viewModel.validatePreconditionsForMode(
                                            viewModel.selectedNetworkMode,
                                            supportsSecondWAN: supportsSecondWAN
                                        ) {
                                            appViewModel.toastManager.showError(error)
                                        } else {
                                            showBridgeWiFiSheet = true
                                            await viewModel.scanWiFiForBridgeMode(refresh: true)
                                        }
                                    }
                                } label: {
                                    HStack(spacing: 6) {
                                        if isValidatingPreconditions {
                                            ProgressView().controlSize(.small)
                                        }
                                        Text(isValidatingPreconditions ? "校验前置条件..." : "下一步：选择上级 Wi-Fi")
                                    }
                                }
                                .buttonStyle(.borderedProminent)
                                .disabled(viewModel.netmodeIsSaving || isValidatingPreconditions)
                            } else {
                                SaveActionButton(
                                    title: "应用",
                                    savingTitle: "正在切换...",
                                    isSaving: viewModel.netmodeIsSaving,
                                    isDisabled: viewModel.selectedNetworkMode == viewModel.currentNetworkMode
                                ) {
                                    showApplyConfirmation = true
                                }
                            }
                        }
                    }
                }

                EdgeRouterSectionView(
                    appViewModel: appViewModel,
                    viewModel: edgeRouterViewModel,
                    currentNetworkMode: viewModel.currentNetworkMode
                )
            }
        }
        .navigationTitle("工作模式")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                ToolbarRefreshControls(isRefreshing: isRefreshingAny) {
                    await reloadAll(isBackgroundEdgeRefresh: false)
                }
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            await reloadAll(isBackgroundEdgeRefresh: edgeRouterViewModel.hasLoadedEdgeRouter)
        }
        .onDisappear {
            edgeRouterViewModel.stopEdgeRouterStatusPolling()
        }
        .alert("确认切换网络模式", isPresented: $showApplyConfirmation) {
            Button("取消", role: .cancel) {}
            Button("确认切换") {
                let targetMode = viewModel.selectedNetworkMode
                Task {
                    let success = await viewModel.applyNetworkMode(
                        targetMode,
                        supportsSecondWAN: supportsSecondWAN
                    )
                    if success {
                        await handleModeSwitched(to: targetMode)
                    }
                }
            }
        } message: {
            Text("确定要将路由器切换至「\(viewModel.selectedNetworkMode.title)」吗？切换期间网络连接将短暂中断。")
        }
        .alert(
            "网络模式已切换",
            isPresented: Binding(
                get: { viewModel.postBridgeAccessGuidance != nil },
                set: { if !$0 { viewModel.postBridgeAccessGuidance = nil } }
            )
        ) {
            Button("知道了") {
                viewModel.postBridgeAccessGuidance = nil
            }
        } message: {
            Text(viewModel.postBridgeAccessGuidance ?? "")
        }
        .sheet(isPresented: $showBridgeWiFiSheet) {
            BridgeWiFiPickerSheet(
                appViewModel: appViewModel,
                viewModel: viewModel,
                targetMode: viewModel.selectedNetworkMode,
                supportsSecondWAN: supportsSecondWAN,
                isPresented: $showBridgeWiFiSheet,
                onModeSwitched: { switchedMode in
                    await handleModeSwitched(to: switchedMode)
                }
            )
        }
    }

    private func reloadAll(isBackgroundEdgeRefresh: Bool) async {
        async let modeTask: Void = viewModel.loadNetworkMode()
        async let edgeTask: Void = edgeRouterViewModel.loadEdgeRouterData(
            systemInfo: appViewModel.systemInfo,
            isBackgroundRefresh: isBackgroundEdgeRefresh
        )
        _ = await (modeTask, edgeTask)
        hasLoadedOnce = true
    }

    private func handleModeSwitched(to targetMode: NetworkModeOption) async {
        await appViewModel.refreshSystemStatus()
        if targetMode == .router {
            await edgeRouterViewModel.loadEdgeRouterData(
                systemInfo: appViewModel.systemInfo,
                isBackgroundRefresh: false
            )
        } else {
            edgeRouterViewModel.stopEdgeRouterStatusPolling()
        }
    }
}

private struct BridgeWiFiPickerSheet: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: InternetViewModel
    let targetMode: NetworkModeOption
    let supportsSecondWAN: Bool
    @Binding var isPresented: Bool
    let onModeSwitched: @MainActor (NetworkModeOption) async -> Void

    @State private var selectedAP: RepeaterScanAP?
    @State private var keyInput = ""
    @State private var identityInput = ""
    @State private var searchQuery = ""

    private var filteredAPs: [RepeaterScanAP] {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return viewModel.bridgeScanAPs }
        return viewModel.bridgeScanAPs.filter {
            $0.ssid.localizedCaseInsensitiveContains(q)
                || $0.bssid.localizedCaseInsensitiveContains(q)
                || $0.band.localizedCaseInsensitiveContains(q)
        }
    }

    private var supportsEAP: Bool {
        appViewModel.systemInfo?.softwareFeature?.repeaterEap ?? true
    }

    private var isSubmitDisabled: Bool {
        guard let ap = selectedAP else { return true }
        switch ap.securityMode {
        case .open:
            return false
        case .psk:
            return keyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .enterpriseEAP:
            if !supportsEAP { return true }
            return identityInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                || keyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("\(targetMode.title) — 选择上级 Wi-Fi")
                    .font(.headline)
                Spacer()
                if viewModel.bridgeIsScanning {
                    ProgressView().controlSize(.small)
                }
                Button {
                    Task { await viewModel.scanWiFiForBridgeMode(refresh: true) }
                } label: {
                    Label("重新扫描", systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.bridgeIsScanning)
            }

            Divider()

            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("搜索 SSID、BSSID 或频段...", text: $searchQuery)
                    .textFieldStyle(.roundedBorder)
                if !searchQuery.isEmpty {
                    Button {
                        searchQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("清除搜索")
                }
            }

            LoadingStateView(
                isLoading: viewModel.bridgeIsScanning && viewModel.bridgeScanAPs.isEmpty,
                errorMessage: viewModel.bridgeScanError,
                isEmpty: viewModel.bridgeScanAPs.isEmpty,
                loadingMessage: "正在扫描上级 Wi-Fi 网络...",
                emptyTitle: "未找到可用 Wi-Fi",
                emptySystemImage: "wifi.slash",
                retryAction: {
                    await viewModel.scanWiFiForBridgeMode(refresh: true)
                }
            ) {
                let aps = filteredAPs
                if aps.isEmpty {
                    EmptyInlineStateView(
                        title: "未找到匹配的 Wi-Fi",
                        systemImage: "magnifyingglass",
                        description: "没有符合“\(searchQuery)”的扫描结果。"
                    )
                    .frame(maxHeight: .infinity)
                } else {
                    List(aps) { ap in
                        Button {
                            selectedAP = ap
                            keyInput = ""
                            identityInput = ""
                        } label: {
                            HStack {
                                Image(systemName: ap.securityMode == .open ? "wifi" : "lock.fill")
                                    .foregroundStyle(selectedAP?.id == ap.id ? Color.accentColor : Color.secondary)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(ap.ssid.isEmpty ? "(隐藏网络)" : ap.ssid)
                                        .font(.callout.weight(.medium))
                                    Text("\(ap.band.uppercased()) · 信道 \(ap.channel) · \(ap.securityMode.title)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text("\(ap.signal) dBm")
                                    .font(.caption)
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                            .padding(6)
                            .background(
                                selectedAP?.id == ap.id ? Color.accentColor.opacity(0.12) : Color.clear,
                                in: RoundedRectangle(cornerRadius: 6)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if let ap = selectedAP {
                Divider()
                VStack(alignment: .leading, spacing: 8) {
                    Text("目标网络：\(ap.ssid) (\(ap.securityMode.title))")
                        .font(.callout.weight(.medium))
                    if ap.securityMode == .enterpriseEAP {
                        if supportsEAP {
                            TextField("802.1X 用户名 (Identity)", text: $identityInput)
                                .textFieldStyle(.roundedBorder)
                            RevealableSecureField("密码", text: $keyInput, prompt: "密码")
                        } else {
                            Text("当前路由器固件不支持 802.1X 企业认证 (EAP) 桥接。")
                                .font(.callout)
                                .foregroundStyle(.red)
                        }
                    } else if ap.securityMode == .psk {
                        RevealableSecureField("Wi-Fi 密码", text: $keyInput, prompt: "Wi-Fi 密码")
                    }
                }
            }

            HStack {
                Spacer()
                Button("取消") { isPresented = false }
                    .keyboardShortcut(.cancelAction)
                SaveActionButton(
                    title: "切换并连接",
                    savingTitle: "正在切换...",
                    isSaving: viewModel.netmodeIsSaving,
                    isDisabled: isSubmitDisabled
                ) {
                    guard let ap = selectedAP else { return }
                    let success = await viewModel.applyNetworkMode(
                        targetMode,
                        ap: ap,
                        key: keyInput,
                        identity: identityInput,
                        supportsSecondWAN: supportsSecondWAN,
                        supportsEAP: supportsEAP
                    )
                    if success {
                        isPresented = false
                        await onModeSwitched(targetMode)
                    }
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(minWidth: 560, minHeight: 500)
    }
}

private struct NetworkModeOptionRow: View {
    let mode: NetworkModeOption
    let isSelected: Bool
    let onSelect: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: onSelect) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                    .padding(.top, 2)
                VStack(alignment: .leading, spacing: 3) {
                    Text(localizedDisplayString(mode.title))
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text(localizedDisplayString(mode.description))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                }
                Spacer()
            }
            .padding(10)
            .background(
                isSelected
                    ? Color.accentColor.opacity(0.09)
                    : (isHovered ? Color.primary.opacity(0.06) : Color.primary.opacity(0.03)),
                in: RoundedRectangle(cornerRadius: 8)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(
                        isSelected ? Color.accentColor.opacity(0.35) : Color.clear,
                        lineWidth: 1
                    )
            )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            if isHovered != hovering {
                isHovered = hovering
            }
        }
    }
}
