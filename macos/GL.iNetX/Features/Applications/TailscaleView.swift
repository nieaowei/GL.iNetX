import AppKit
import SwiftUI

struct TailscaleView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: ApplicationsViewModel

    @State private var form = TailscaleFormState()
    @State private var exitNodeFilter: String = ""

    @State private var showConfirmationAlert: Bool = false
    @State private var confirmationTitle: String = ""
    @State private var confirmationMessage: String = ""
    @State private var pendingActionEnableMasq: Bool = false
    @State private var showLogoutConfirmation: Bool = false

    private var reloadTrigger: AppsReloadTrigger {
        AppsReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var displayedExitNodes: [TailscaleExitNodeItem] {
        form.displayedExitNodes(from: viewModel.tailscaleExitNodes, filter: exitNodeFilter)
    }

    private var selectedNodeIsMullvad: Bool {
        form.manualExitNode && viewModel.tailscaleExitNodes.contains {
            $0.ip == form.selectedExitNodeIP && $0.isMullvad
        }
    }

    private var hasUnsavedChanges: Bool {
        form.hasUnsavedChanges(comparedTo: viewModel.tailscaleConfig)
    }

    private var shouldWarnUnsavedChanges: Bool {
        viewModel.hasLoadedTailscale && !viewModel.isSavingTailscale && hasUnsavedChanges
    }

    private var exitNodeSelectionBinding: Binding<String> {
        Binding(
            get: { form.selectedExitNodeIP },
            set: { newValue in
                form.selectExitNode(newValue, exitNodes: viewModel.tailscaleExitNodes)
            }
        )
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingTailscale && !viewModel.hasLoadedTailscale,
            errorMessage: viewModel.hasLoadedTailscale ? nil : viewModel.tailscaleErrorMessage,
            loadingMessage: "正在加载 Tailscale 配置...",
            retryAction: {
                await viewModel.loadTailscale()
                syncFormFromConfig()
            }
        ) {
            PageScrollContainer(maxWidth: .standard, spacing: 18) {
                statusCard
                configCard
            }
        }
        .navigationTitle("Tailscale")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                ToolbarRefreshControls(isRefreshing: viewModel.isRefreshingTailscale) {
                    await viewModel.loadTailscale(isBackgroundRefresh: true)
                    syncFormFromConfig()
                }
            }
        }
        .onAppear {
            if viewModel.hasLoadedTailscale {
                syncFormFromConfig()
            }
            viewModel.activateTailscaleView()
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            viewModel.activateTailscaleView()
            await viewModel.loadTailscale()
            syncFormFromConfig()
        }
        .onChange(of: viewModel.tailscaleConfig) { _, _ in
            syncFormFromConfig()
        }
        .onChange(of: shouldWarnUnsavedChanges) { _, dirty in
            appViewModel.setUnsavedChanges(dirty, forPage: "Tailscale")
        }
        .onDisappear {
            appViewModel.setUnsavedChanges(false, forPage: "Tailscale")
            viewModel.deactivateTailscaleView()
        }
        .alert(confirmationTitle, isPresented: $showConfirmationAlert) {
            Button("取消", role: .cancel) {}
            if pendingActionEnableMasq {
                Button("开启 IP 伪装并应用") {
                    form.masq = true
                    Task { await submitSave() }
                }
            }
            Button("直接应用") {
                Task { await submitSave() }
            }
        } message: {
            Text(confirmationMessage)
        }
        .confirmationDialog("确认退出 Tailscale 登录？", isPresented: $showLogoutConfirmation, titleVisibility: .visible) {
            Button("退出登录", role: .destructive) {
                Task { await viewModel.logoutTailscale() }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("退出登录将注销当前设备在 Tailscale 网络中的认证状态，需要重新授权登录。")
        }
    }

    private var statusCard: some View {
        let connState = viewModel.tailscaleConfig.enabled
            ? viewModel.tailscaleStatus.connectionState
            : .stopped

        return SectionCardView(
            title: "Tailscale 运行状态",
            systemImage: "link.circle",
            subtitle: "基于 WireGuard 的零配置 Mesh VPN，支持子网路由与出口节点"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    StatusBadgeView(text: connState.label, tone: connState.tone)
                    Spacer()
                }

                if viewModel.tailscaleConfig.enabled {
                    if let loginName = viewModel.tailscaleStatus.loginName, !loginName.isEmpty {
                        HStack(spacing: 12) {
                            KeyValueRow(label: "登录账号", value: loginName)
                            Button(role: .destructive) {
                                showLogoutConfirmation = true
                            } label: {
                                HStack(spacing: 4) {
                                    if viewModel.isLoggingOutTailscale { ProgressView().controlSize(.small) }
                                    Text(viewModel.isLoggingOutTailscale ? "退出中..." : "退出登录")
                                }
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(viewModel.isLoggingOutTailscale)
                        }
                    }

                    if let address = viewModel.tailscaleStatus.addressV4, !address.isEmpty {
                        KeyValueRow(label: "Tailscale IP", value: address, monospaced: true)
                    }

                    if !viewModel.tailscaleStatus.dns.isEmpty {
                        KeyValueRow(
                            label: "下发 DNS",
                            value: viewModel.tailscaleStatus.dns.joined(separator: ", "),
                            monospaced: true
                        )
                    }

                    switch connState {
                    case .needAuth:
                        Divider()
                        VStack(alignment: .leading, spacing: 10) {
                            Text("设备尚未绑定 Tailscale 账号，请获取授权链接并在浏览器中完成登录。")
                                .font(.callout)
                                .foregroundStyle(.secondary)

                            FlowLayout(spacing: 10, lineSpacing: 8) {
                                Button {
                                    Task { await viewModel.fetchTailscaleAuthURL() }
                                } label: {
                                    HStack(spacing: 6) {
                                        if viewModel.isFetchingTailscaleAuthURL { ProgressView().controlSize(.small) }
                                        Label(
                                            viewModel.isFetchingTailscaleAuthURL ? "正在获取授权链接..." : "获取授权链接",
                                            systemImage: "key.fill"
                                        )
                                    }
                                }
                                .buttonStyle(.borderedProminent)
                                .disabled(viewModel.isFetchingTailscaleAuthURL)

                                if let authURL = viewModel.tailscaleAuthURL, let url = URL(string: authURL) {
                                    Link("在浏览器中打开", destination: url)
                                        .buttonStyle(.bordered)
                                    Button("复制链接") {
                                        NSPasteboard.general.clearContents()
                                        NSPasteboard.general.setString(authURL, forType: .string)
                                        appViewModel.toastManager.showSuccess("已复制授权链接")
                                    }
                                    .buttonStyle(.bordered)
                                }
                            }

                            if let authURL = viewModel.tailscaleAuthURL {
                                Text(authURL)
                                    .font(.caption.monospaced())
                                    .textSelection(.enabled)
                                    .foregroundStyle(.secondary)
                            }
                        }

                    case .needApproval:
                        Divider()
                        HStack {
                            Text("此设备已登录，但需要在 Tailscale 控制台中批准上线。")
                                .font(.callout)
                                .foregroundStyle(.orange)
                            Spacer()
                            if let adminURL = URL(string: "https://login.tailscale.com/admin/machines") {
                                Link("前往 Tailscale 控制台", destination: adminURL)
                                    .buttonStyle(.bordered)
                            }
                        }

                    case .connected:
                        if (viewModel.tailscaleConfig.lanEnabled || viewModel.tailscaleConfig.wanEnabled),
                           let adminURL = URL(string: "https://login.tailscale.com/admin/machines") {
                            Divider()
                            HStack {
                                Text("已广播子网路由，如尚未生效请在 Tailscale 控制台确认批准子网路由。")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Link("打开控制台", destination: adminURL)
                                    .font(.caption)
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
            title: "Tailscale 配置",
            systemImage: "slider.horizontal.3",
            showsContent: form.enabled,
            headerAccessory: {
                HStack(spacing: 8) {
                    if viewModel.isSavingTailscale {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Toggle(
                        "启用 Tailscale",
                        isOn: Binding(
                            get: { form.enabled },
                            set: { newValue in
                                form.enabled = newValue
                                if !newValue && viewModel.tailscaleConfig.enabled {
                                    Task {
                                        let ok = await viewModel.saveTailscaleConfig(TailscaleSetConfigParams(enabled: false))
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
                    .disabled(viewModel.isSavingTailscale)
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 14) {
                if form.enabled {
                    Text("出口节点 (Exit Node)")
                        .font(.subheadline.weight(.semibold))

                    Toggle("指定自定义出口节点", isOn: $form.manualExitNode)
                        .disabled(form.runExitNode)
                        .onChange(of: form.manualExitNode) { _, newValue in
                            if newValue && form.runExitNode {
                                form.runExitNode = false
                            }
                        }

                    if form.manualExitNode {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 8) {
                                TextField("搜索节点 IP / 地区", text: $exitNodeFilter)
                                    .textFieldStyle(.roundedBorder)
                                Button {
                                    Task { await viewModel.refreshTailscaleExitNodes(showSuccessToast: true) }
                                } label: {
                                    HStack(spacing: 4) {
                                        if viewModel.isRefreshingTailscaleNodes { ProgressView().controlSize(.small) }
                                        Label("刷新节点", systemImage: "arrow.clockwise")
                                    }
                                }
                                .buttonStyle(.bordered)
                                .disabled(viewModel.isRefreshingTailscaleNodes)
                            }

                            if displayedExitNodes.isEmpty {
                                Text(exitNodeFilter.isEmpty ? "暂无可用出口节点，请先刷新节点列表。" : "没有匹配“\(exitNodeFilter)”的出口节点。")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            } else {
                                Picker("选择出口节点", selection: exitNodeSelectionBinding) {
                                    Text("请选择出口节点").tag("")
                                    ForEach(displayedExitNodes) { node in
                                        Text(nodeLabel(node)).tag(node.ip)
                                    }
                                }
                                .pickerStyle(.menu)
                            }

                            if viewModel.tailscaleStatus.hasPrivateDNSWarning {
                                Text("警告：Tailscale 当前下发的 DNS (\(viewModel.tailscaleStatus.dns.joined(separator: ", "))) 均为私网地址，使用出口节点时可能影响域名解析。")
                                    .font(.caption)
                                    .foregroundStyle(.orange)
                            }
                        }
                    }

                    Toggle("将本路由器作为出口节点 (Run Exit Node)", isOn: $form.runExitNode)
                        .disabled(form.manualExitNode)
                        .onChange(of: form.runExitNode) { _, newValue in
                            if newValue && form.manualExitNode {
                                form.manualExitNode = false
                            }
                        }

                    Divider()

                    Text("子网路由与 NAT")
                        .font(.subheadline.weight(.semibold))

                    Toggle("允许访问广域网子网 (WAN Subnet Routes)", isOn: $form.wanEnabled)
                    Toggle("允许访问局域网子网 (LAN Subnet Routes)", isOn: $form.lanEnabled)
                    Toggle("启用 IP 伪装 (IP Masquerading)", isOn: $form.masq)

                    if let lanIP = viewModel.tailscaleConfig.lanIP, !lanIP.isEmpty {
                        KeyValueRow(label: "局域网网段", value: lanIP, monospaced: true)
                    }
                }

                HStack {
                    Spacer()
                    SaveActionButton(
                        title: "应用",
                        savingTitle: "正在应用...",
                        isSaving: viewModel.isSavingTailscale,
                        isDisabled: !hasUnsavedChanges
                    ) {
                        await handleSaveTapped()
                    }
                }
            }
        }
    }

    private func handleSaveTapped() async {
        if form.enabled && form.manualExitNode {
            let trimmedIP = form.selectedExitNodeIP.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedIP.isEmpty else {
                appViewModel.toastManager.showError("请选择一个有效的 Tailscale 出口节点。")
                return
            }
            if selectedNodeIsMullvad && !form.masq {
                confirmationTitle = "开启 IP 伪装建议"
                confirmationMessage = "使用 Mullvad 出口节点时建议同时开启 IP 伪装 (IP Masquerading)，否则内网客户端可能无法正常转发流量。"
                pendingActionEnableMasq = true
                showConfirmationAlert = true
                return
            }
            if !form.lanEnabled && !form.masq {
                confirmationTitle = "出口节点路由提示"
                confirmationMessage = "使用自定义出口节点时，通常需要开启“IP 伪装”或“允许访问局域网子网”。是否继续？"
                pendingActionEnableMasq = true
                showConfirmationAlert = true
                return
            }
        } else if form.enabled && !viewModel.tailscaleConfig.runExitNode && form.runExitNode {
            confirmationTitle = "确认作为出口节点"
            confirmationMessage = "开启“作为出口节点”后，Tailscale 网络中的其他设备将可通过本路由器访问互联网。确认启用吗？"
            pendingActionEnableMasq = false
            showConfirmationAlert = true
            return
        }

        await submitSave()
    }

    private func submitSave() async {
        let params: TailscaleSetConfigParams
        if form.enabled {
            params = TailscaleSetConfigParams(
                enabled: true,
                exitNodeIP: form.manualExitNode ? form.selectedExitNodeIP.trimmingCharacters(in: .whitespacesAndNewlines) : "",
                runExitNode: form.runExitNode,
                wanEnabled: form.wanEnabled,
                lanEnabled: form.lanEnabled,
                masq: form.masq
            )
        } else {
            params = TailscaleSetConfigParams(enabled: false)
        }
        await viewModel.saveTailscaleConfig(params)
    }

    private func nodeLabel(_ node: TailscaleExitNodeItem) -> String {
        var parts = [node.ip]
        if let location = node.location, !location.isEmpty {
            parts.append(location)
        }
        if let provider = node.provider, !provider.isEmpty {
            parts.append("[\(provider)]")
        }
        return parts.joined(separator: " · ")
    }

    private func syncFormFromConfig() {
        form.sync(from: viewModel.tailscaleConfig)
    }
}
