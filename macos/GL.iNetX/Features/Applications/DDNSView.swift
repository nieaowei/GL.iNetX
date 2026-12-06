import AppKit
import SwiftUI

struct DDNSView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: ApplicationsM3cViewModel

    @State private var enableDDNS: Bool = false
    @State private var agreedTerms: Bool = false
    @State private var showTestSheet: Bool = false
    @State private var showRemoteAccessSheet: Bool = false

    private var reloadTrigger: AppsM3cReloadTrigger {
        AppsM3cReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var effectiveDeviceID: String {
        let fromInfo = appViewModel.systemInfo?.ddns?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !fromInfo.isEmpty {
            return fromInfo
        }
        return viewModel.ddnsConfig.deviceID.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var fullDomain: String {
        effectiveDeviceID.isEmpty ? "" : "\(effectiveDeviceID).glddns.com"
    }

    private var requiresTermsAgreement: Bool {
        // Mirrors WebUI `is2c` check (`firmwareCategory == "2c"` or fallback when enabling DDNS)
        (appViewModel.systemInfo?.firmwareCategory ?? "2c").lowercased() == "2c"
    }

    private var hasUnsavedChanges: Bool {
        enableDDNS != viewModel.ddnsConfig.enableDDNS
    }

    private var shouldWarnUnsavedChanges: Bool {
        viewModel.hasLoadedDDNS && !viewModel.isSavingDDNS && hasUnsavedChanges
    }

    private var applyDisabled: Bool {
        if !hasUnsavedChanges { return true }
        if requiresTermsAgreement && enableDDNS && !agreedTerms { return true }
        return false
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingDDNS && !viewModel.hasLoadedDDNS,
            errorMessage: viewModel.hasLoadedDDNS ? nil : viewModel.ddnsErrorMessage,
            loadingMessage: "正在加载动态 DNS 配置...",
            retryAction: {
                await viewModel.loadDDNS()
                syncFormFromConfig()
            }
        ) {
            PageScrollContainer(maxWidth: .standard, spacing: 18) {
                configCard
                if viewModel.ddnsConfig.enableDDNS {
                    statusOverviewCard
                }
                remoteAccessTipCard
            }
        }
        .navigationTitle("动态 DNS")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                ToolbarRefreshControls(isRefreshing: viewModel.isRefreshingDDNS) {
                    await viewModel.loadDDNS(isBackgroundRefresh: true)
                    syncFormFromConfig()
                }
            }
        }
        .onAppear {
            if viewModel.hasLoadedDDNS {
                syncFormFromConfig()
            }
            viewModel.activateDDNSView()
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            viewModel.activateDDNSView()
            await viewModel.loadDDNS()
            syncFormFromConfig()
        }
        .onChange(of: viewModel.ddnsConfig) { _, _ in
            syncFormFromConfig()
        }
        .onChange(of: shouldWarnUnsavedChanges) { _, dirty in
            appViewModel.setUnsavedChanges(dirty, forPage: "动态 DNS")
        }
        .onDisappear {
            appViewModel.setUnsavedChanges(false, forPage: "动态 DNS")
            viewModel.deactivateDDNSView()
        }
        .sheet(isPresented: $showTestSheet) {
            DDNSTestSheetView(viewModel: viewModel, fullDomain: fullDomain) {
                showTestSheet = false
            }
        }
        .sheet(isPresented: $showRemoteAccessSheet) {
            DDNSRemoteAccessSheetView(
                wanAccess: viewModel.ddnsWANAccess,
                onNavigateToManagementControl: {
                    showRemoteAccessSheet = false
                    appViewModel.requestNavigation(to: .managementControl)
                },
                onClose: {
                    showRemoteAccessSheet = false
                }
            )
        }
    }

    private var configCard: some View {
        let needsTermsApply = requiresTermsAgreement && enableDDNS && !viewModel.ddnsConfig.enableDDNS
        return SectionCardView(
            title: "动态 DNS (GL.iNet DDNS)",
            systemImage: "globe.badge.chevron.backward",
            subtitle: "启用动态 DNS 后，可通过固定域名远程访问此路由器；DNS 记录同步通常最多延迟 10 分钟",
            showsContent: enableDDNS,
            headerAccessory: {
                HStack(spacing: 8) {
                    if viewModel.isSavingDDNS {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Toggle(
                        "启用 DDNS",
                        isOn: Binding(
                            get: { enableDDNS },
                            set: { newValue in
                                enableDDNS = newValue
                                if !newValue {
                                    if viewModel.ddnsConfig.enableDDNS {
                                        Task {
                                            let saved = await viewModel.saveDDNS(enableDDNS: false)
                                            if !saved {
                                                syncFormFromConfig()
                                            }
                                        }
                                    }
                                } else if !requiresTermsAgreement && !viewModel.ddnsConfig.enableDDNS {
                                    Task {
                                        let saved = await viewModel.saveDDNS(enableDDNS: true)
                                        if !saved {
                                            syncFormFromConfig()
                                        }
                                    }
                                }
                            }
                        )
                    )
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .disabled(viewModel.isSavingDDNS)
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    StatusBadgeView(
                        text: viewModel.ddnsConfig.enableDDNS ? "已启用" : "待确认启用",
                        tone: viewModel.ddnsConfig.enableDDNS ? .positive : .warning,
                        systemImage: viewModel.ddnsConfig.enableDDNS ? "checkmark.circle.fill" : "clock"
                    )
                    Spacer()
                    if viewModel.ddnsConfig.enableDDNS {
                        Button {
                            showTestSheet = true
                            Task { await viewModel.runDDNSTest() }
                        } label: {
                            Label("DDNS 解析测试", systemImage: "network.badge.shield.half.filled")
                        }
                        .buttonStyle(.bordered)
                    }
                }

                if !fullDomain.isEmpty || needsTermsApply {
                    Divider()
                }

                if !fullDomain.isEmpty {
                    HStack(alignment: .center, spacing: 8) {
                        KeyValueRow(label: "DDNS 域名", value: fullDomain, monospaced: true, copyable: true)
                        if let domainURL = URL(string: "https://\(fullDomain)") {
                            Link(destination: domainURL) {
                                Image(systemName: "arrow.up.right.square")
                            }
                            .help("在浏览器打开")
                        }
                    }
                }

                if needsTermsApply {
                    VStack(alignment: .leading, spacing: 6) {
                        Toggle(isOn: $agreedTerms) {
                            Text("我已阅读并同意 GL.iNet 动态 DNS 服务条款与隐私政策")
                                .font(.callout)
                        }
                        HStack(spacing: 14) {
                            if let termsURL = URL(string: "https://www.gl-inet.com/terms-of-service/") {
                                Link("服务条款", destination: termsURL)
                                    .font(.caption)
                            }
                            if let privacyURL = URL(string: "https://www.gl-inet.com/privacy-policy/") {
                                Link("隐私政策", destination: privacyURL)
                                    .font(.caption)
                            }
                        }
                    }
                    .padding(10)
                    .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
                }

                HStack {
                    Button("查看远程访问安全设置") {
                        Task { await viewModel.refreshDDNSWANAccess() }
                        showRemoteAccessSheet = true
                    }
                    .buttonStyle(.bordered)
                    Spacer()
                    if needsTermsApply {
                        SaveActionButton(
                            title: "应用",
                            savingTitle: "正在应用...",
                            isSaving: viewModel.isSavingDDNS,
                            isDisabled: applyDisabled
                        ) {
                            let saved = await viewModel.saveDDNS(enableDDNS: enableDDNS)
                            if !saved {
                                syncFormFromConfig()
                            }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var statusOverviewCard: some View {
        if let status = viewModel.ddnsStatus {
            SectionCardView(
                title: "最近一次解析检测",
                systemImage: "checklist",
                subtitle: status.statusDescription
            ) {
                VStack(alignment: .leading, spacing: 10) {
                    StatusBadgeView(
                        text: status.statusTitle,
                        tone: status.status == 0 ? .positive : (status.status == 2 ? .warning : .critical)
                    )

                    if let ipv4 = status.ddns, !ipv4.isEmpty {
                        KeyValueRow(label: "域名解析 IPv4", value: ipv4, monospaced: true)
                    }
                    if let ipv6 = status.ddnsv6, !ipv6.isEmpty {
                        KeyValueRow(label: "域名解析 IPv6", value: ipv6, monospaced: true)
                    }

                    let activeInterfaces = status.ips.filter { !$0.ip.isEmpty }
                    if !activeInterfaces.isEmpty {
                        Divider()
                        Text("接口 WAN IP")
                            .font(.subheadline.weight(.medium))
                        ForEach(activeInterfaces) { iface in
                            KeyValueRow(
                                label: iface.displayInterfaceName,
                                value: iface.ip.joined(separator: ", "),
                                monospaced: true
                            )
                        }
                    }
                }
            }
        }
    }

    private var remoteAccessTipCard: some View {
        SectionCardView(
            title: "远程访问与安全提示",
            systemImage: "lock.shield",
            subtitle: "通过 DDNS 远程访问路由器需要同时开放防火墙 WAN 访问权限"
        ) {
            VStack(alignment: .leading, spacing: 10) {
                if let wan = viewModel.ddnsWANAccess {
                    KeyValueRow(
                        label: "HTTPS 远程管理",
                        value: wan.enableHTTPS ? "已启用" : "已禁用"
                    )
                    KeyValueRow(
                        label: "SSH 远程管理",
                        value: wan.enableSSH ? "已启用" : "已禁用"
                    )
                    KeyValueRow(
                        label: "PING 响应",
                        value: wan.enablePING ? "已启用" : "已禁用"
                    )
                } else {
                    Text("暂未读取到防火墙 WAN 访问状态。")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                HStack {
                    Spacer()
                    Button("前往安全与管理控制") {
                        appViewModel.requestNavigation(to: .managementControl)
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
    }

    private func syncFormFromConfig() {
        enableDDNS = viewModel.ddnsConfig.enableDDNS
        agreedTerms = viewModel.ddnsConfig.enableDDNS
    }
}

private struct DDNSTestSheetView: View {
    @Bindable var viewModel: ApplicationsM3cViewModel
    let fullDomain: String
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Label("DDNS 解析测试", systemImage: "network.badge.shield.half.filled")
                    .font(.headline)
                Spacer()
                if !fullDomain.isEmpty {
                    Text(fullDomain)
                        .font(.caption)
                        .monospaced()
                        .foregroundStyle(.secondary)
                }
            }

            Divider()

            if viewModel.isTestingDDNS {
                VStack(spacing: 12) {
                    ProgressView()
                    Text("正在检测中，请稍候...")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 160)
            } else if let result = viewModel.ddnsStatus {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 8) {
                            StatusBadgeView(
                                text: result.statusTitle,
                                tone: result.status == 0 ? .positive : (result.status == 2 ? .warning : .critical)
                            )
                        }
                        Text(result.statusDescription)
                            .font(.callout)
                            .foregroundStyle(.secondary)

                        if result.status != 1 {
                            Divider()
                            if let ipv4 = result.ddns, !ipv4.isEmpty {
                                KeyValueRow(label: "IPv4 解析结果", value: ipv4, monospaced: true)
                            }
                            if let ipv6 = result.ddnsv6, !ipv6.isEmpty {
                                KeyValueRow(label: "IPv6 解析结果", value: ipv6, monospaced: true)
                            }
                            let nonEmptyIPs = result.ips.filter { !$0.ip.isEmpty }
                            if !nonEmptyIPs.isEmpty {
                                Divider()
                                Text("接口 WAN IP")
                                    .font(.subheadline.weight(.medium))
                                ForEach(nonEmptyIPs) { entry in
                                    KeyValueRow(
                                        label: entry.displayInterfaceName,
                                        value: entry.ip.joined(separator: ", "),
                                        monospaced: true
                                    )
                                }
                            }
                        }
                    }
                }
            } else {
                Text("暂无解析检测结果。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 120)
            }

            Divider()

            HStack {
                Button("重新测试") {
                    Task { await viewModel.runDDNSTest() }
                }
                .buttonStyle(.bordered)
                .disabled(viewModel.isTestingDDNS)
                Spacer()
                Button("关闭", action: onClose)
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(20)
        .frame(minWidth: 480, minHeight: 380)
    }
}

private struct DDNSRemoteAccessSheetView: View {
    let wanAccess: DDNSWANAccessStatus?
    let onNavigateToManagementControl: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("远程访问控制状态", systemImage: "lock.shield")
                .font(.headline)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("在“管理控制”页面中，您可以修改 HTTPS / SSH 远程访问开关，以保护公网暴露安全。")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Divider()

                    KeyValueRow(
                        label: "HTTPS 远程访问",
                        value: (wanAccess?.enableHTTPS ?? false) ? "已启用" : "已禁用"
                    )
                    KeyValueRow(
                        label: "SSH 远程访问",
                        value: (wanAccess?.enableSSH ?? false) ? "已启用" : "已禁用"
                    )
                }
            }

            HStack {
                Button("关闭", action: onClose)
                    .buttonStyle(.bordered)
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button("前往管理控制", action: onNavigateToManagementControl)
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(minWidth: 420, minHeight: 240)
    }
}
