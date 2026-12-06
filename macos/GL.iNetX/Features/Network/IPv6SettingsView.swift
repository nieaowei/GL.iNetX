import SwiftUI

struct IPv6SettingsView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: NetworkF211ViewModel

    @State private var draftEnable: Bool = false
    @State private var draftLANMode: NetworkIPv6LANMode = .native
    @State private var draftAutoDNS: Bool = true
    @State private var draftLANIP: String = NetworkIPv6Config.defaultStaticLANIP
    @State private var draftDNS1: String = ""
    @State private var draftDNS2: String = ""
    @State private var validationError: String?
    @State private var showDisableConfirmation: Bool = false

    private var reloadTrigger: NetworkReloadTrigger {
        NetworkReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var isOperationLocked: Bool {
        !viewModel.isRouterMode || viewModel.isSavingIPv6 || viewModel.isReloadingIPv6
    }

    private var conflictFeatureText: String {
        var list = ["端口转发 (Port Forwarding)", "GoodCloud 远程控制"]
        if viewModel.systemStatus?.isAstroWarpRunning == true
            || viewModel.systemStatus?.serviceStatus(named: "mptun") == 1 {
            list.append("AstroWarp")
        }
        if viewModel.systemStatus?.vpnclientStatus.contains(where: { $0.type?.lowercased().contains("ovpn") == true }) == true {
            list.append("OpenVPN DCO")
        }
        return list.joined(separator: "、")
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingIPv6 && !viewModel.hasLoadedIPv6,
            errorMessage: viewModel.hasLoadedIPv6 ? nil : viewModel.ipv6ErrorMessage,
            retryAction: {
                await viewModel.loadIPv6Data(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
            }
        ) {
            PageScrollContainer(maxWidth: .standard) {
                NetworkNonRouterModeBanner(
                    systemStatus: viewModel.systemStatus,
                    featureName: "IPv6 网络",
                    checkTapS2s: false
                )

                    if viewModel.isReloadingIPv6 {
                        NetworkWarningBanner(
                            tone: .info,
                            title: "正在重新加载 IPv6 协议栈",
                            message: "路由器正在应用新的 IPv6 配置并等待约 10 秒后自动刷新最新状态，请稍候。"
                        )
                    }

                    NetworkWarningBanner(
                        tone: .warning,
                        title: "功能兼容性说明",
                        message: "开启或切换 IPv6 模式可能会影响以下功能的行为：\(conflictFeatureText)。若使用中继透传 (Passthrough) 模式，路由器将强制使用上游自动 DNS。"
                    )

                    SectionCardView(
                        title: "IPv6 基础配置",
                        systemImage: "6.circle",
                        subtitle: "配置局域网 IPv6 地址分配方式与 IPv6 DNS 解析策略。",
                        showsContent: draftEnable,
                        headerAccessory: {
                            HStack(spacing: 8) {
                                if viewModel.isSavingIPv6 || viewModel.isReloadingIPv6 {
                                    ProgressView()
                                        .controlSize(.small)
                                }
                                Toggle(
                                    "启用 IPv6",
                                    isOn: Binding(
                                        get: { draftEnable },
                                        set: { newValue in
                                            if !newValue {
                                                if viewModel.ipv6Config.enable {
                                                    showDisableConfirmation = true
                                                } else {
                                                    draftEnable = false
                                                }
                                            } else {
                                                draftEnable = true
                                            }
                                        }
                                    )
                                )
                                .labelsHidden()
                                .toggleStyle(.switch)
                                .disabled(isOperationLocked)
                            }
                        }
                    ) {
                        VStack(alignment: .leading, spacing: 14) {
                            if draftEnable {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("LAN IPv6 模式")
                                        .font(.callout.weight(.medium))
                                    Picker("LAN IPv6 模式", selection: $draftLANMode) {
                                        ForEach(NetworkIPv6LANMode.allCases) { mode in
                                            Text(localizedDisplayString(mode.title)).tag(mode)
                                        }
                                    }
                                    .labelsHidden()
                                    .pickerStyle(.segmented)
                                    .disabled(isOperationLocked)
                                    .onChange(of: draftLANMode) { _, newMode in
                                        if newMode == .relay {
                                            draftAutoDNS = true
                                        }
                                        if newMode == .staticMode && draftLANIP.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                            draftLANIP = NetworkIPv6Config.defaultStaticLANIP
                                        }
                                    }

                                    Text(localizedDisplayString(draftLANMode.description))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }

                                if draftLANMode == .staticMode {
                                    VStack(alignment: .leading, spacing: 6) {
                                        Text("静态 LAN IPv6 地址 / 前缀 (/48 ~ /64)")
                                            .font(.callout.weight(.medium))
                                        TextField("例如 fd05:0e25:8607::1/64", text: $draftLANIP)
                                            .textFieldStyle(.roundedBorder)
                                            .font(.system(.body, design: .monospaced))
                                            .disabled(isOperationLocked)
                                    }
                                }

                                if draftLANMode != .relay {
                                    Divider()

                                    VStack(alignment: .leading, spacing: 10) {
                                        Picker("IPv6 DNS 获取方式", selection: $draftAutoDNS) {
                                            Text("自动获取 (Auto)").tag(true)
                                            Text("手动指定 (Manual)").tag(false)
                                        }
                                        .pickerStyle(.segmented)
                                        .disabled(isOperationLocked)

                                        if !draftAutoDNS {
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text("主 IPv6 DNS (必填)")
                                                    .font(.caption.weight(.medium))
                                                TextField("例如 2400:3200::1", text: $draftDNS1)
                                                    .textFieldStyle(.roundedBorder)
                                                    .font(.system(.body, design: .monospaced))
                                                    .disabled(isOperationLocked)
                                            }

                                            VStack(alignment: .leading, spacing: 4) {
                                                Text("备用 IPv6 DNS (可选)")
                                                    .font(.caption.weight(.medium))
                                                TextField("例如 2400:3200:baba::1", text: $draftDNS2)
                                                    .textFieldStyle(.roundedBorder)
                                                    .font(.system(.body, design: .monospaced))
                                                    .disabled(isOperationLocked)
                                            }
                                        }
                                    }
                                }
                            }

                            if let validationError {
                                InlineBannerView(tone: .critical, title: "", message: validationError)
                            }

                            HStack {
                                StatusBadgeView(
                                    text: viewModel.ipv6Config.enable
                                        ? "已开启 · \(viewModel.ipv6Config.resolvedLANMode.title)"
                                        : "已关闭",
                                    tone: viewModel.ipv6Config.enable ? .positive : .neutral
                                )
                                Spacer()
                                SaveActionButton(
                                    title: "应用",
                                    savingTitle: viewModel.isReloadingIPv6 ? "正在重载 (10s)..." : "正在保存...",
                                    isSaving: viewModel.isSavingIPv6 || viewModel.isReloadingIPv6,
                                    isDisabled: isOperationLocked
                                ) {
                                    await handleSaveTap()
                                }
                            }
                        }
                    }
            }
        }
        .navigationTitle("IPv6")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if viewModel.isRefreshingIPv6 {
                    ProgressView()
                        .controlSize(.small)
                }
                Button {
                    Task {
                        await viewModel.loadIPv6Data(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
                    }
                } label: {
                    Label("刷新", systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.isLoadingIPv6 || viewModel.isRefreshingIPv6 || viewModel.isReloadingIPv6)
            }
        }
        .confirmationDialog(
            "确认关闭 IPv6？",
            isPresented: $showDisableConfirmation,
            titleVisibility: .visible
        ) {
            Button("确认关闭 IPv6", role: .destructive) {
                draftEnable = false
                Task {
                    let ok = await submitConfig()
                    if !ok {
                        syncDraftFromConfig()
                    }
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("关闭 IPv6 后，局域网设备将停止通过 IPv6 进行 DNS 解析与外网通信；若已配置静态 IPv6 DNS，也将不再生效。")
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            await viewModel.loadIPv6Data(
                systemInfo: appViewModel.systemInfo,
                isBackgroundRefresh: viewModel.hasLoadedIPv6
            )
            syncDraftFromConfig()
        }
        .onChange(of: viewModel.ipv6Config) { _, _ in
            syncDraftFromConfig()
        }
    }

    private func syncDraftFromConfig() {
        let cfg = viewModel.ipv6Config
        draftEnable = cfg.enable
        draftLANMode = cfg.resolvedLANMode
        draftAutoDNS = cfg.resolvedLANMode == .relay ? true : cfg.lanDNSMode
        draftLANIP = cfg.effectiveLANIP
        draftDNS1 = cfg.lanDNS1 ?? ""
        draftDNS2 = cfg.lanDNS2 ?? ""
        validationError = nil
    }

    private func handleSaveTap() async {
        validationError = nil
        if viewModel.ipv6Config.enable && !draftEnable {
            showDisableConfirmation = true
            return
        }
        await submitConfig()
    }

    @discardableResult
    private func submitConfig() async -> Bool {
        let effectiveAutoDNS = draftLANMode == .relay ? true : draftAutoDNS
        if let err = NetworkF211Validation.validateIPv6(
            enable: draftEnable,
            lanMode: draftLANMode,
            lanDNSMode: effectiveAutoDNS,
            lanIP: draftLANIP,
            lanDNS1: draftDNS1,
            lanDNS2: draftDNS2
        ) {
            validationError = err
            return false
        }

        let params = NetworkIPv6SetParams(
            enable: draftEnable,
            lanMode: draftLANMode,
            lanDNSMode: effectiveAutoDNS,
            lanIP: draftLANMode == .staticMode ? draftLANIP.trimmingCharacters(in: .whitespacesAndNewlines) : nil,
            lanDNS1: (!effectiveAutoDNS && draftLANMode != .relay) ? draftDNS1.trimmingCharacters(in: .whitespacesAndNewlines) : nil,
            lanDNS2: (!effectiveAutoDNS && draftLANMode != .relay) ? draftDNS2.trimmingCharacters(in: .whitespacesAndNewlines) : nil
        )
        return await viewModel.saveIPv6Config(params)
    }
}
