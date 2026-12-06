import AppKit
import SwiftUI

struct GoodCloudView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: ApplicationsM3cViewModel

    @State private var cloudEnable: Bool = false
    @State private var selectedServerURL: String = "https://cloud.gl-inet.cn"
    @State private var showUnbindConfirm: Bool = false

    private var reloadTrigger: AppsM3cReloadTrigger {
        AppsM3cReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var countryDefaultURL: String {
        GoodCloudConfigResponse.defaultServerURL(forCountryCode: appViewModel.systemInfo?.countryCode)
    }

    private var hasUnsavedChanges: Bool {
        let cfg = viewModel.goodCloudConfig
        if cloudEnable != cfg.cloudEnable {
            return true
        }
        guard cloudEnable else { return false }
        let currentURL = cfg.cloudURL.isEmpty ? countryDefaultURL : cfg.cloudURL
        return selectedServerURL != currentURL
    }

    private var shouldWarnUnsavedChanges: Bool {
        viewModel.hasLoadedGoodCloud && !viewModel.isSavingGoodCloud && hasUnsavedChanges
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingGoodCloud && !viewModel.hasLoadedGoodCloud,
            errorMessage: viewModel.hasLoadedGoodCloud ? nil : viewModel.goodCloudErrorMessage,
            loadingMessage: "正在加载 GoodCloud 云服务状态...",
            retryAction: {
                await viewModel.loadGoodCloud()
                syncFormFromConfig()
            }
        ) {
            PageScrollContainer(maxWidth: .standard, spacing: 18) {
                serviceConfigCard
                bindingAndActionCard
                identityCard
                logsCard
            }
        }
        .navigationTitle("GoodCloud")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                ToolbarRefreshControls(isRefreshing: viewModel.isRefreshingGoodCloud) {
                    await viewModel.loadGoodCloud(isBackgroundRefresh: true)
                    syncFormFromConfig()
                }
            }
        }
        .onAppear {
            if viewModel.hasLoadedGoodCloud {
                syncFormFromConfig()
            }
            viewModel.activateGoodCloudView()
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            viewModel.activateGoodCloudView()
            await viewModel.loadGoodCloud()
            syncFormFromConfig()
        }
        .onChange(of: viewModel.goodCloudConfig) { _, _ in
            syncFormFromConfig()
        }
        .onChange(of: shouldWarnUnsavedChanges) { _, dirty in
            appViewModel.setUnsavedChanges(dirty, forPage: "GoodCloud")
        }
        .onDisappear {
            appViewModel.setUnsavedChanges(false, forPage: "GoodCloud")
            viewModel.deactivateGoodCloudView()
        }
        .confirmationDialog(
            "确认解除 GoodCloud 设备绑定？",
            isPresented: $showUnbindConfirm,
            titleVisibility: .visible
        ) {
            Button("解除绑定", role: .destructive) {
                Task { await viewModel.unbindGoodCloud() }
            }
            Button("取消", role: .cancel) {}
        } message: {
            let user = viewModel.goodCloudConfig.username ?? "当前账号"
            Text("该设备将从账号 \(user) 的当前 GoodCloud 区域解绑（如同时绑定了其他区域，需分别解绑）。")
        }
    }

    private var serviceConfigCard: some View {
        let cfg = viewModel.goodCloudConfig
        return SectionCardView(
            title: "GoodCloud 云服务设置",
            systemImage: "cloud",
            subtitle: "通过 GoodCloud 云平台实现设备分组管理、实时状态监控、批量配置与远程诊断",
            showsContent: cloudEnable,
            headerAccessory: {
                HStack(spacing: 8) {
                    if viewModel.isSavingGoodCloud {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Toggle(
                        "启用 GoodCloud 云服务",
                        isOn: Binding(
                            get: { cloudEnable },
                            set: { newValue in
                                cloudEnable = newValue
                                if !newValue && viewModel.goodCloudConfig.cloudEnable {
                                    Task {
                                        let saved = await viewModel.saveGoodCloud(
                                            enabled: false,
                                            serverURL: selectedServerURL,
                                            countryCode: appViewModel.systemInfo?.countryCode
                                        )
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
                    .disabled(viewModel.isSavingGoodCloud)
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    StatusBadgeView(
                        text: cfg.cloudEnable ? (cfg.isBound ? "已启用 · 已绑定" : "已启用 · 未绑定") : "未启用",
                        tone: cfg.isBound ? .positive : (cfg.cloudEnable ? .accent : .neutral),
                        systemImage: cfg.isBound ? "checkmark.icloud.fill" : "cloud"
                    )
                    if cfg.tokenInvalid {
                        StatusBadgeView(text: "Token 失效，需重新绑定", tone: .warning)
                    } else if cfg.cloudEnable {
                        StatusBadgeView(text: cfg.tokenStatusDescription, tone: .neutral)
                    }
                    Spacer()
                }

                Divider()

                Picker("数据服务器", selection: $selectedServerURL) {
                    ForEach(GoodCloudConfigResponse.serverPresets, id: \.url) { preset in
                        Text(localizedDisplayString(preset.label)).tag(preset.url)
                    }
                    if !GoodCloudConfigResponse.serverPresets.contains(where: { $0.url == selectedServerURL }) {
                        Text("自定义 (\(selectedServerURL))").tag(selectedServerURL)
                    }
                }
                .pickerStyle(.menu)

                VStack(alignment: .leading, spacing: 6) {
                    KeyValueRow(label: "远程 Web 访问 (RTTY)", value: cfg.rttyWeb ? "支持" : "关闭")
                    KeyValueRow(label: "远程 SSH (RTTY)", value: cfg.rttySSH ? "支持" : "关闭")
                }

                HStack {
                    Spacer()
                    SaveActionButton(
                        title: "应用",
                        savingTitle: "正在应用...",
                        isSaving: viewModel.isSavingGoodCloud,
                        isDisabled: !hasUnsavedChanges
                    ) {
                        let saved = await viewModel.saveGoodCloud(
                            enabled: cloudEnable,
                            serverURL: selectedServerURL,
                            countryCode: appViewModel.systemInfo?.countryCode
                        )
                        if !saved {
                            syncFormFromConfig()
                        }
                    }
                }
            }
        }
    }

    private var bindingAndActionCard: some View {
        let cfg = viewModel.goodCloudConfig
        return SectionCardView(
            title: "账号绑定与快捷入口",
            systemImage: "link.icloud",
            subtitle: cfg.isBound ? "当前设备已绑定至 GoodCloud 账号" : "获取一次性绑定链接，在浏览器登录 GoodCloud 账号完成设备绑定"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                if cfg.isBound {
                    if let username = cfg.username, !username.isEmpty {
                        KeyValueRow(label: "绑定账号", value: username)
                    }
                    if let email = cfg.email, !email.isEmpty {
                        KeyValueRow(label: "安全邮箱", value: email)
                    }
                    if !cfg.bindtype.isEmpty {
                        KeyValueRow(label: "绑定方式", value: cfg.bindtype)
                    }
                    if let bindTime = cfg.formattedBindTime {
                        KeyValueRow(label: "绑定时间", value: bindTime, monospaced: true)
                    }
                } else {
                    Text("设备尚未绑定到任何云端账号（或安全密钥已失效）。")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                if let bindErr = viewModel.goodCloudBindError, !bindErr.isEmpty {
                    Text(bindErr)
                        .font(.callout)
                        .foregroundStyle(.red)
                }

                if let bindURL = viewModel.goodCloudBindURL?.resolvedServiceURL {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("绑定 / 访问链接")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                        HStack(spacing: 8) {
                            Text(bindURL)
                                .font(.caption)
                                .monospaced()
                                .textSelection(.enabled)
                                .lineLimit(2)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Button("复制链接") {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(bindURL, forType: .string)
                                appViewModel.toastManager.showSuccess("已复制 GoodCloud 链接")
                            }
                            .buttonStyle(.bordered)

                            if let parsedURL = URL(string: bindURL) {
                                Link("前往绑定", destination: parsedURL)
                                    .buttonStyle(.borderedProminent)
                            }
                        }
                    }
                    .padding(10)
                    .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
                }

                FlowLayout(spacing: 12, lineSpacing: 8) {
                    Button {
                        Task { await viewModel.fetchGoodCloudBindURL() }
                    } label: {
                        if viewModel.isFetchingGoodCloudBindURL {
                            HStack(spacing: 6) {
                                ProgressView().controlSize(.small)
                                Text("获取中...")
                            }
                        } else {
                            Label("获取绑定 / 云平台链接", systemImage: "link.badge.plus")
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(viewModel.isFetchingGoodCloudBindURL || !cfg.cloudEnable)

                    if let cloudHome = URL(string: cfg.cloudURL.isEmpty ? countryDefaultURL : cfg.cloudURL) {
                        Link(destination: cloudHome) {
                            Label("打开 GoodCloud 控制台", systemImage: "arrow.up.right.square")
                        }
                        .buttonStyle(.bordered)
                    }

                    if cfg.isBound || cfg.tokenInvalid {
                        Button(role: .destructive) {
                            showUnbindConfirm = true
                        } label: {
                            HStack(spacing: 6) {
                                if viewModel.isUnbindingGoodCloud { ProgressView().controlSize(.small) }
                                Text(viewModel.isUnbindingGoodCloud ? "解绑中..." : "解除绑定")
                            }
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.isUnbindingGoodCloud)
                    }
                }
            }
        }
    }

    private var identityCard: some View {
        let info = appViewModel.systemInfo
        let deviceID = (info?.ddns?.isEmpty == false ? info?.ddns : nil)
            ?? (viewModel.ddnsConfig.deviceID.isEmpty ? nil : viewModel.ddnsConfig.deviceID)
            ?? "--"
        return SectionCardView(
            title: "设备身份标识",
            systemImage: "cpu",
            subtitle: "在 GoodCloud 平台手动添加设备时可使用以下设备标识信息"
        ) {
            VStack(alignment: .leading, spacing: 8) {
                KeyValueRow(label: "设备 ID (DDNS)", value: deviceID, monospaced: true)
                KeyValueRow(label: "设备 MAC", value: info?.mac ?? "--", monospaced: true)
                KeyValueRow(label: "设备序列号 (S/N)", value: info?.sn ?? "--", monospaced: true)
                if !viewModel.goodCloudConfig.cloudURL.isEmpty {
                    KeyValueRow(label: "当前云端地址", value: viewModel.goodCloudConfig.cloudURL, monospaced: true)
                }
            }
        }
    }

    private var logsCard: some View {
        let logText = viewModel.goodCloudLogs.prefix(20).map { entry in
            entry.timestamp.isEmpty ? entry.message : "\(entry.timestamp)  \(entry.message)"
        }.joined(separator: "\n")

        return SectionCardView(
            title: "GoodCloud 运行日志 (gl-cloud)",
            systemImage: "doc.text.magnifyingglass",
            subtitle: "每 10 秒自动刷新最近的云端连接与认证日志",
            headerAccessory: {
                HStack(spacing: 8) {
                    if !viewModel.goodCloudLogs.isEmpty {
                        CopyIconButton(text: logText, help: "复制日志", toastManager: appViewModel.toastManager)
                    }
                    if viewModel.isLoadingGoodCloudLogs {
                        ProgressView().controlSize(.small)
                    }
                    Button {
                        Task { await viewModel.refreshGoodCloudLogs() }
                    } label: {
                        Label("刷新日志", systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(viewModel.isLoadingGoodCloudLogs)
                }
            }
        ) {
            if viewModel.goodCloudLogs.isEmpty {
                EmptyInlineStateView(title: "暂无 gl-cloud 运行日志", systemImage: "doc.text")
            } else {
                let entries = Array(viewModel.goodCloudLogs.prefix(20))
                ScrollView {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(entries) { entry in
                            HStack(alignment: .top, spacing: 8) {
                                if !entry.timestamp.isEmpty {
                                    Text(entry.timestamp)
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                        .frame(width: 140, alignment: .leading)
                                }
                                Text(entry.message)
                                    .font(.caption)
                                    .monospaced()
                                    .textSelection(.enabled)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            if entry.id != entries.last?.id {
                                Divider()
                            }
                        }
                    }
                    .padding(10)
                }
                .frame(maxHeight: 260)
                .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.primary.opacity(0.08), lineWidth: 1)
                )
            }
        }
    }

    private func syncFormFromConfig() {
        cloudEnable = viewModel.goodCloudConfig.cloudEnable
        let currentURL = viewModel.goodCloudConfig.cloudURL.trimmingCharacters(in: .whitespacesAndNewlines)
        selectedServerURL = currentURL.isEmpty ? countryDefaultURL : currentURL
    }
}
