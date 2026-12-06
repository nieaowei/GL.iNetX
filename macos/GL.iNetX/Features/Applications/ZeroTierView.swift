import SwiftUI

struct ZeroTierView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: ApplicationsViewModel

    @State private var enabled: Bool = false
    @State private var networkID: String = ""
    @State private var lanEnabled: Bool = false
    @State private var wanEnabled: Bool = false

    private var reloadTrigger: AppsReloadTrigger {
        AppsReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var networkIDValidationMessage: String? {
        AppsValidation.validateZeroTierNetworkID(networkID, enabled: enabled)
    }

    private var hasUnsavedChanges: Bool {
        let cfg = viewModel.zeroTierConfig
        let trimmedID = networkID.trimmingCharacters(in: .whitespacesAndNewlines)
        return enabled != cfg.enabled
            || trimmedID != cfg.id
            || lanEnabled != cfg.lanEnabled
            || wanEnabled != cfg.wanEnabled
    }

    private var shouldWarnUnsavedChanges: Bool {
        viewModel.hasLoadedZeroTier && !viewModel.isSavingZeroTier && hasUnsavedChanges
    }

    private var interfaceRouteRows: [(label: String, dest: String, via: String)] {
        guard let status = viewModel.zeroTierStatus,
              let ztIP = status.zerotierIP,
              !ztIP.isEmpty
        else {
            return []
        }
        var rows: [(String, String, String)] = []
        if viewModel.zeroTierConfig.lanEnabled, let lanIP = status.lanIP, !lanIP.isEmpty {
            rows.append(("LAN", lanIP, ztIP))
        }
        if viewModel.zeroTierConfig.wanEnabled {
            if let wanIP = status.wanIP, !wanIP.isEmpty {
                let wanLabel = (status.secondwanIP?.isEmpty == false) ? "WAN (有线 1)" : "WAN (有线)"
                rows.append((wanLabel, wanIP, ztIP))
            }
            if let secondWANIP = status.secondwanIP, !secondWANIP.isEmpty {
                rows.append(("WAN (有线 2)", secondWANIP, ztIP))
            }
            if let usbWANIP = status.usbwanIP, !usbWANIP.isEmpty {
                rows.append(("WAN (USB)", usbWANIP, ztIP))
            }
            if let wwanIP = status.wwanIP, !wwanIP.isEmpty {
                rows.append(("WAN (中继)", wwanIP, ztIP))
            }
        }
        return rows
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingZeroTier && !viewModel.hasLoadedZeroTier,
            errorMessage: viewModel.hasLoadedZeroTier ? nil : viewModel.zeroTierErrorMessage,
            loadingMessage: "正在加载 ZeroTier 配置...",
            retryAction: { await viewModel.loadZeroTier() }
        ) {
            PageScrollContainer(maxWidth: .standard, spacing: 18) {
                statusCard
                configCard
            }
        }
        .navigationTitle("ZeroTier")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                ToolbarRefreshControls(isRefreshing: viewModel.isRefreshingZeroTier) {
                    await viewModel.loadZeroTier(isBackgroundRefresh: true)
                    syncFormFromConfig()
                }
            }
        }
        .onAppear {
            if viewModel.hasLoadedZeroTier {
                syncFormFromConfig()
            }
            viewModel.activateZeroTierView()
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            viewModel.activateZeroTierView()
            await viewModel.loadZeroTier()
            syncFormFromConfig()
        }
        .onChange(of: viewModel.zeroTierConfig) { _, _ in
            syncFormFromConfig()
        }
        .onChange(of: shouldWarnUnsavedChanges) { _, dirty in
            appViewModel.setUnsavedChanges(dirty, forPage: "ZeroTier")
        }
        .onDisappear {
            appViewModel.setUnsavedChanges(false, forPage: "ZeroTier")
            viewModel.deactivateZeroTierView()
        }
    }

    private var statusCard: some View {
        let connState = ZeroTierConnectionState(
            statusCode: viewModel.zeroTierStatus?.status,
            enabled: viewModel.zeroTierConfig.enabled
        )

        return SectionCardView(
            title: "ZeroTier 状态",
            systemImage: "circle.grid.cross",
            subtitle: "构建软件定义虚拟局域网 (SD-WAN)，实现跨公网设备互联"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    StatusBadgeView(text: connState.label, tone: connState.tone)
                    Spacer()
                }

                if !viewModel.zeroTierConfig.enabled {
                    HStack {
                        Text("首次使用请在 ZeroTier Central 创建网络并获取 16 位 Network ID。")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                        Spacer()
                        if let portalURL = URL(string: "https://my.zerotier.com/") {
                            Link("打开 ZeroTier Central", destination: portalURL)
                                .font(.callout)
                        }
                    }
                } else {
                    switch connState {
                    case .unauthorized:
                        HStack {
                            Text("路由器已加入请求，请在 ZeroTier Central 中勾选授权本设备。")
                                .font(.callout)
                                .foregroundStyle(.orange)
                            Spacer()
                            if let url = URL(string: "https://my.zerotier.com/network/\(viewModel.zeroTierConfig.id)") {
                                Link("前往授权", destination: url)
                                    .buttonStyle(.bordered)
                            }
                        }

                    case .notFound:
                        Text("未找到对应的 ZeroTier 网络，请核对 Network ID 是否正确。")
                            .font(.callout)
                            .foregroundStyle(.red)

                    case .online:
                        if let ztIP = viewModel.zeroTierStatus?.zerotierIP, !ztIP.isEmpty {
                            KeyValueRow(label: "ZeroTier 虚拟 IP", value: ztIP, monospaced: true)
                        }
                        if !interfaceRouteRows.isEmpty {
                            Divider()
                            VStack(alignment: .leading, spacing: 6) {
                                Text("ZeroTier Managed Routes 参考映射")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                ForEach(Array(interfaceRouteRows.enumerated()), id: \.offset) { _, row in
                                    HStack(spacing: 8) {
                                        Text(localizedDisplayString(row.label))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .frame(width: 110, alignment: .leading)
                                        Text(row.dest)
                                            .font(.caption.monospaced())
                                            .textSelection(.enabled)
                                        Image(systemName: "arrow.right")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                        Text(row.via)
                                            .font(.caption.monospaced())
                                            .textSelection(.enabled)
                                        Spacer()
                                        CopyIconButton(
                                            text: "\(row.dest) via \(row.via)",
                                            help: "复制路由映射",
                                            toastManager: appViewModel.toastManager
                                        )
                                    }
                                }
                            }
                        }

                    default:
                        EmptyView()
                    }
                }
            }
        }
    }

    private var configCard: some View {
        SectionCardView(
            title: "ZeroTier 配置",
            systemImage: "network",
            showsContent: enabled,
            headerAccessory: {
                HStack(spacing: 8) {
                    if viewModel.isSavingZeroTier {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Toggle(
                        "启用 ZeroTier",
                        isOn: Binding(
                            get: { enabled },
                            set: { newValue in
                                enabled = newValue
                                if !newValue && viewModel.zeroTierConfig.enabled {
                                    Task {
                                        let ok = await viewModel.saveZeroTierConfig(
                                            enabled: false,
                                            networkID: networkID,
                                            lanEnabled: lanEnabled,
                                            wanEnabled: wanEnabled
                                        )
                                        if !ok {
                                            syncFormFromConfig()
                                        }
                                    }
                                }
                            }
                        )
                    )
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .disabled(viewModel.isSavingZeroTier)
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 14) {
                if enabled {
                    Toggle("允许远程访问广域网 (WAN)", isOn: $wanEnabled)
                    Toggle("允许远程访问局域网 (LAN)", isOn: $lanEnabled)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Network ID")
                            .font(.callout.weight(.medium))
                        HStack(spacing: 8) {
                            TextField("例如：8056c2e21c000001（16 位十六进制）", text: $networkID)
                                .textFieldStyle(.roundedBorder)
                                .font(.body.monospaced())
                            CopyIconButton(text: networkID, help: "复制 Network ID", toastManager: appViewModel.toastManager)
                        }
                        if let msg = networkIDValidationMessage {
                            Text(msg)
                                .font(.caption)
                                .foregroundStyle(.red)
                        }
                    }
                }

                HStack {
                    Spacer()
                    SaveActionButton(
                        title: "应用",
                        savingTitle: "正在应用...",
                        isSaving: viewModel.isSavingZeroTier,
                        isDisabled: !hasUnsavedChanges || networkIDValidationMessage != nil
                    ) {
                        await viewModel.saveZeroTierConfig(
                            enabled: enabled,
                            networkID: networkID,
                            lanEnabled: lanEnabled,
                            wanEnabled: wanEnabled
                        )
                    }
                }
            }
        }
    }

    private func syncFormFromConfig() {
        let cfg = viewModel.zeroTierConfig
        enabled = cfg.enabled
        networkID = cfg.id
        lanEnabled = cfg.lanEnabled
        wanEnabled = cfg.wanEnabled
    }
}
