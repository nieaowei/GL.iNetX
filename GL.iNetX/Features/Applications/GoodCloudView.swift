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
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    serviceConfigCard
                    bindingAndActionCard
                    identityCard
                    logsCard
                }
                .padding(24)
            }
        }
        .navigationTitle("GoodCloud")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    Task {
                        await viewModel.loadGoodCloud(isBackgroundRefresh: true)
                        syncFormFromConfig()
                    }
                } label: {
                    Label("刷新", systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.isRefreshingGoodCloud)
            }
        }
        .onAppear {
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
        .onDisappear {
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
            subtitle: "通过 GoodCloud 云平台实现设备分组管理、实时状态监控、批量配置与远程诊断"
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

                Toggle("启用 GoodCloud 云服务", isOn: $cloudEnable)

                if cloudEnable {
                    Picker("数据服务器", selection: $selectedServerURL) {
                        ForEach(GoodCloudConfigResponse.serverPresets, id: \.url) { preset in
                            Text(preset.label).tag(preset.url)
                        }
                        if !GoodCloudConfigResponse.serverPresets.contains(where: { $0.url == selectedServerURL }) {
                            Text("自定义 (\(selectedServerURL))").tag(selectedServerURL)
                        }
                    }
                    .pickerStyle(.menu)

                    HStack(spacing: 16) {
                        KeyValueRow(label: "远程 Web 访问 (RTTY)", value: cfg.rttyWeb ? "支持" : "关闭")
                        KeyValueRow(label: "远程 SSH (RTTY)", value: cfg.rttySSH ? "支持" : "关闭")
                    }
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

                HStack(spacing: 12) {
                    Button {
                        Task { await viewModel.fetchGoodCloudBindURL() }
                    } label: {
                        if viewModel.isFetchingGoodCloudBindURL {
                            ProgressView()
                                .controlSize(.small)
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

                    Spacer()

                    if cfg.isBound || cfg.tokenInvalid {
                        Button("解除绑定", role: .destructive) {
                            showUnbindConfirm = true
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
        SectionCardView(
            title: "GoodCloud 运行日志 (gl-cloud)",
            systemImage: "doc.text.magnifyingglass",
            subtitle: "每 10 秒自动刷新最近的云端连接与认证日志"
        ) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Spacer()
                    Button {
                        Task { await viewModel.refreshGoodCloudLogs() }
                    } label: {
                        Label("刷新日志", systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isLoadingGoodCloudLogs)
                }

                if viewModel.goodCloudLogs.isEmpty {
                    Text("暂无 gl-cloud 运行日志")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 12)
                } else {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(viewModel.goodCloudLogs.prefix(20)) { entry in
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
                            Divider()
                        }
                    }
                }
            }
        }
    }

    private func syncFormFromConfig() {
        cloudEnable = viewModel.goodCloudConfig.cloudEnable
        let currentURL = viewModel.goodCloudConfig.cloudURL.trimmingCharacters(in: .whitespacesAndNewlines)
        selectedServerURL = currentURL.isEmpty ? countryDefaultURL : currentURL
    }
}
