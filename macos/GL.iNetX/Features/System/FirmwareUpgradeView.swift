import SwiftUI
import UniformTypeIdentifiers

struct FirmwareUpgradeView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: SystemAdminViewModel

    @State private var showFirmwareFileImporter = false
    @State private var showLocalInstallConfirmation = false
    @State private var showOnlineUpgradeConfirmation = false

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingUpgrade && !viewModel.hasLoadedUpgrade,
            errorMessage: viewModel.hasLoadedUpgrade ? nil : viewModel.upgradeErrorMessage,
            loadingMessage: "正在加载固件升级信息...",
            retryAction: { await viewModel.loadUpgradeState() }
        ) {
            PageScrollContainer(maxWidth: .standard, spacing: 18) {
                autoUpgradeCard
                onlineUpgradeCard
                localUpgradeCard
                dpiLibraryCard
            }
        }
        .navigationTitle("固件升级")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                ToolbarRefreshControls(isRefreshing: viewModel.isLoadingUpgrade) {
                    await viewModel.loadUpgradeState()
                }
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            await viewModel.loadUpgradeState()
        }
        .onDisappear {
            viewModel.stopUpgradePolling()
            if !appViewModel.isAwaitingRebootRecovery {
                viewModel.stopPingPolling()
            }
        }
        .fileImporter(
            isPresented: $showFirmwareFileImporter,
            allowedContentTypes: [.data, .item],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                Task {
                    await viewModel.uploadAndCheckLocalFirmware(fileURL: url)
                }
            case .failure(let error):
                viewModel.toastManager.showError("选择固件文件失败：\(error.localizedDescription)")
            }
        }
        .confirmationDialog(
            "确认刷入本地固件",
            isPresented: $showLocalInstallConfirmation,
            titleVisibility: .visible
        ) {
            Button("开始升级并重启", role: .destructive) {
                Task {
                    await viewModel.startLocalUpgrade(
                        keepConfig: viewModel.localUpgradeKeepConfig,
                        keepPackage: viewModel.localUpgradeKeepPackage
                    )
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("固件刷入过程请勿断电，路由器将在安装完成后自动重启。")
        }
        .confirmationDialog(
            "确认执行在线固件升级",
            isPresented: $showOnlineUpgradeConfirmation,
            titleVisibility: .visible
        ) {
            Button("下载并升级", role: .destructive) {
                Task {
                    await viewModel.startOnlineUpgrade(
                        keepConfig: viewModel.onlineUpgradeKeepConfig,
                        keepPackage: viewModel.onlineUpgradeKeepPackage
                    )
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("在线升级将下载新版本固件并在校验后自动刷入重启，请确保路由器供电稳定。")
        }
    }

    private var reloadTrigger: SystemAdminReloadTrigger {
        SystemAdminReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo,
            hasUSBPowerPlugin: appViewModel.hasUSBPowerPlugin
        )
    }

    private var autoUpgradeCard: some View {
        let hasFirmwareInfo = appViewModel.systemInfo?.firmwareVersion != nil
            || !(appViewModel.systemInfo?.firmwareType?.isEmpty ?? true)
            || !(appViewModel.systemInfo?.firmwareDate?.isEmpty ?? true)

        return SectionCardView(
            title: "自动更新检测",
            systemImage: "arrow.triangle.2.circlepath",
            subtitle: "定期检查 GL.iNet 官方服务器的新版本固件",
            showsContent: hasFirmwareInfo,
            headerAccessory: {
                HStack(spacing: 8) {
                    if viewModel.isSavingUpgradeConfig {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Toggle(
                        "启用自动检查固件更新",
                        isOn: Binding(
                            get: { viewModel.upgradeAutoCheckDraft },
                            set: { newValue in
                                Task {
                                    await viewModel.saveUpgradeAutoCheck(newValue)
                                }
                            }
                        )
                    )
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .disabled(viewModel.isSavingUpgradeConfig)
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 12) {
                if let current = appViewModel.systemInfo?.firmwareVersion {
                    KeyValueRow(label: "当前固件版本", value: current, monospaced: true)
                }
                if let type = appViewModel.systemInfo?.firmwareType, !type.isEmpty {
                    KeyValueRow(label: "固件类型", value: type)
                }
                if let date = appViewModel.systemInfo?.firmwareDate, !date.isEmpty {
                    KeyValueRow(label: "编译日期", value: date, monospaced: true)
                }
            }
        }
    }

    private var onlineUpgradeCard: some View {
        SectionCardView(
            title: "在线固件升级",
            systemImage: "icloud.and.arrow.down",
            subtitle: "从 GL.iNet 官方固件源检查并下载最新固件"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    Button {
                        Task { await viewModel.checkFirmwareOnline() }
                    } label: {
                        HStack(spacing: 6) {
                            if viewModel.isCheckingOnlineFirmware {
                                ProgressView().controlSize(.small)
                            }
                            Text(viewModel.isCheckingOnlineFirmware ? "检查中..." : "检查新版本")
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(viewModel.isCheckingOnlineFirmware || viewModel.isOnlineUpgrading)

                    if viewModel.hasCheckedOnline && viewModel.onlineCheckResult?.hasNewVersion != true {
                        StatusBadgeView(text: "已是最新版本", tone: .positive, systemImage: "checkmark.circle")
                    }
                }

                if let online = viewModel.onlineCheckResult, online.hasNewVersion {
                    Divider()
                    KeyValueRow(label: "发现新版本", value: online.versionNew ?? "--", monospaced: true)
                    if let type = online.newFirmwareType, !type.isEmpty {
                        KeyValueRow(label: "发布类型", value: type)
                    }
                    if let note = online.preferredReleaseNote {
                        Text(note)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                    }

                    Toggle("保留现有系统配置", isOn: $viewModel.onlineUpgradeKeepConfig)
                        .toggleStyle(.switch)
                    Toggle("保留已安装的 opkg 软件包", isOn: $viewModel.onlineUpgradeKeepPackage)
                        .toggleStyle(.switch)

                    HStack {
                        Spacer()

                        if viewModel.isOnlineUpgrading {
                            Button("取消下载", role: .destructive) {
                                Task { await viewModel.cancelOnlineUpgrade() }
                            }
                            .buttonStyle(.bordered)
                        }

                        Button("开始在线升级") {
                            showOnlineUpgradeConfirmation = true
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(viewModel.isOnlineUpgrading)
                    }
                }

                if let status = viewModel.onlineUpgradeStatus {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(status.statusDescription)
                            .font(.callout)
                        if let percent = status.percent {
                            ProgressView(value: Double(max(0, min(100, percent))) / 100.0)
                        } else if viewModel.isOnlineUpgrading {
                            ProgressView()
                        }
                    }
                }

                if viewModel.onlineUpgradeNeedsReboot {
                    InlineBannerView(
                        tone: .warning,
                        title: "",
                        message: "路由器可用内存不足，请先重启设备后再试"
                    )
                }
            }
        }
    }

    private var localUpgradeCard: some View {
        SectionCardView(
            title: "本地固件升级",
            systemImage: "doc.badge.arrow.up",
            subtitle: "选择本地 .img / .bin / .tar 固件镜像上传并校验"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    Button {
                        showFirmwareFileImporter = true
                    } label: {
                        Label("选择固件文件...", systemImage: "folder")
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isUploadingLocalFirmware || viewModel.isCheckingLocalFirmware || viewModel.isStartingLocalUpgrade)

                    if let filename = viewModel.localSelectedFilename {
                        Text(filename)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }

                if viewModel.isUploadingLocalFirmware {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text("正在上传固件至路由器...")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                } else if viewModel.isCheckingLocalFirmware {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text("正在校验固件完整性与平台兼容性...")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                }

                if let check = viewModel.localCheckResult {
                    let status = check.checkStatus
                    Divider()

                    InlineBannerView(
                        tone: status == .pass ? .positive : (status.isWarning ? .warning : .critical),
                        title: "",
                        message: status.message
                    )

                    if let version = check.version, !version.isEmpty {
                        KeyValueRow(label: "固件版本", value: version, monospaced: true)
                    }
                    if let firmwareType = check.firmwareType, !firmwareType.isEmpty {
                        KeyValueRow(label: "固件类型", value: firmwareType)
                    }
                    if let sha256 = check.sha256, !sha256.isEmpty {
                        KeyValueRow(label: "SHA-256", value: sha256, monospaced: true, copyable: true)
                    }
                    if let note = check.preferredReleaseNote {
                        Text(note)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                    }

                    if status.allowsInstall {
                        Toggle("保留现有系统配置", isOn: $viewModel.localUpgradeKeepConfig)
                            .toggleStyle(.switch)
                        Toggle("保留已安装的软件包", isOn: $viewModel.localUpgradeKeepPackage)
                            .toggleStyle(.switch)

                        HStack {
                            Spacer()
                            Button {
                                showLocalInstallConfirmation = true
                            } label: {
                                if viewModel.isStartingLocalUpgrade {
                                    HStack(spacing: 6) {
                                        ProgressView()
                                            .controlSize(.small)
                                        Text("正在启动升级...")
                                    }
                                } else {
                                    Text("安装本地固件")
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(viewModel.isStartingLocalUpgrade)
                        }
                    }
                }

                if viewModel.isWaitingForRebootRecovery {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text("固件刷入中，正在探测路由器恢复上线...")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                } else if viewModel.rebootRecoverySucceeded {
                    InlineBannerView(
                        tone: .positive,
                        title: "",
                        message: "路由器已重启并恢复在线"
                    )
                } else if let timeoutMsg = viewModel.rebootRecoveryTimeoutMessage {
                    InlineBannerView(
                        tone: .warning,
                        title: "",
                        message: timeoutMsg
                    )
                }
            }
        }
    }

    private var dpiLibraryCard: some View {
        SectionCardView(
            title: "DPI 特征库更新",
            systemImage: "shield.lefthalf.filled",
            subtitle: "流量识别、内容防护与 QoS 依赖的深度包检测特征库"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                if let dpi = viewModel.dpiConfig {
                    KeyValueRow(label: "当前特征库版本", value: dpi.libVersion.isEmpty ? "--" : dpi.libVersion, monospaced: true)
                    KeyValueRow(label: "OTA 客户端版本", value: dpi.otaVersion.isEmpty ? "--" : dpi.otaVersion, monospaced: true)
                } else {
                    Text("尚未获取到 DPI 特征库版本信息。")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                if let check = viewModel.dpiCheckResult {
                    if check.upgradeAvailable {
                        StatusBadgeView(
                            text: "可更新至 \(check.libNewVersion)",
                            tone: .accent,
                            systemImage: "arrow.down.circle"
                        )
                    } else {
                        StatusBadgeView(
                            text: "特征库已是最新版本",
                            tone: .positive,
                            systemImage: "checkmark.circle"
                        )
                    }
                }

                HStack(spacing: 12) {
                    Spacer()

                    Button {
                        Task { await viewModel.checkDPILibUpgrade() }
                    } label: {
                        HStack(spacing: 6) {
                            if viewModel.isCheckingDPI {
                                ProgressView().controlSize(.small)
                            }
                            Text(viewModel.isCheckingDPI ? "检查中..." : "检查特征库更新")
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isCheckingDPI || viewModel.isUpgradingDPI)

                    if viewModel.dpiCheckResult?.upgradeAvailable == true {
                        Button {
                            Task { await viewModel.upgradeDPILib() }
                        } label: {
                            HStack(spacing: 6) {
                                if viewModel.isUpgradingDPI {
                                    ProgressView().controlSize(.small)
                                }
                                Text(viewModel.isUpgradingDPI ? "更新中..." : "立即更新特征库")
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(viewModel.isUpgradingDPI)
                    }
                }
            }
        }
    }
}
