import SwiftUI

struct ResetAndRebootView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: SystemAdminViewModel

    @State private var showRebootConfirm = false
    @State private var showResetFirstConfirm = false
    @State private var showResetSecondConfirm = false

    var body: some View {
        PageScrollContainer(maxWidth: .compact, spacing: 18) {
            if viewModel.isWaitingForRebootRecovery
                || viewModel.rebootRecoverySucceeded
                || viewModel.rebootRecoveryTimeoutMessage != nil {
                recoveryStatusCard
            }

            rebootCard
            factoryResetCard
        }
        .navigationTitle("重启与恢复出厂")
        .onChange(of: appViewModel.connectionState.isConnected) { _, isConnected in
            if isConnected && !viewModel.isWaitingForRebootRecovery {
                viewModel.stopPingPolling()
            }
        }
        .onDisappear {
            appViewModel.isAwaitingRebootRecovery = false
            viewModel.stopPingPolling()
        }
        .confirmationDialog(
            "确认重启路由器？",
            isPresented: $showRebootConfirm,
            titleVisibility: .visible
        ) {
            Button("立即重启", role: .destructive) {
                Task { await viewModel.rebootRouter(appViewModel: appViewModel) }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("重启过程中所有网络连接与 Wi-Fi 将暂时中断约 1–2 分钟，当前配置将会保留。")
        }
        .confirmationDialog(
            "警告：恢复出厂设置",
            isPresented: $showResetFirstConfirm,
            titleVisibility: .visible
        ) {
            Button("继续", role: .destructive) {
                showResetSecondConfirm = true
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("恢复出厂设置将清除所有自定义配置、Wi-Fi 密码、VPN 配置文件及已安装的第三方插件。")
        }
        .confirmationDialog(
            "最终确认：立即恢复出厂设置？",
            isPresented: $showResetSecondConfirm,
            titleVisibility: .visible
        ) {
            Button("确认恢复出厂设置", role: .destructive) {
                Task { await viewModel.resetFirmware(appViewModel: appViewModel) }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("此操作不可撤销！设备恢复期间请勿断开电源，整个过程约需 3 分钟。")
        }
    }

    private var rebootCard: some View {
        SectionCardView(
            title: "重启路由器",
            systemImage: "arrow.clockwise.circle",
            subtitle: "重新启动路由器操作系统，保留所有已保存的网络与系统设置"
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    StatusBadgeView(
                        text: appViewModel.connectionState.label,
                        tone: appViewModel.connectionState.isConnected ? .positive : .neutral
                    )
                    Spacer()
                }

                Text("当路由器运行变慢、切换底层网络模式或需要释放内存时，可执行系统重启。")
                    .font(.callout)
                    .foregroundStyle(.secondary)

                HStack {
                    Spacer()
                    Button(role: .destructive) {
                        showRebootConfirm = true
                    } label: {
                        if viewModel.isRebootingRouter {
                            HStack(spacing: 6) {
                                ProgressView().controlSize(.small)
                                Text("正在发送重启指令...")
                            }
                        } else {
                            Label("重启路由器", systemImage: "power")
                        }
                    }
                    .buttonStyle(.bordered)
                    .tint(.orange)
                    .disabled(viewModel.isRebootingRouter || viewModel.isResettingFirmware)
                }
            }
        }
    }

    private var factoryResetCard: some View {
        SectionCardView(
            title: "恢复出厂设置",
            systemImage: "exclamationmark.triangle",
            subtitle: "将固件配置完全还原至出厂默认状态"
        ) {
            VStack(alignment: .leading, spacing: 14) {
                InlineBannerView(
                    tone: .critical,
                    title: "高危操作",
                    message: "将抹除全部用户配置、密码、VPN 凭证与插件数据"
                )

                Text("恢复出厂设置完成后，路由器管理密码、Wi-Fi SSID 及局域网网段将重置为机身标签默认值，您需要使用默认配置重新初始化并连接。")
                    .font(.callout)
                    .foregroundStyle(.secondary)

                HStack {
                    Spacer()
                    Button(role: .destructive) {
                        showResetFirstConfirm = true
                    } label: {
                        if viewModel.isResettingFirmware {
                            HStack(spacing: 6) {
                                ProgressView().controlSize(.small)
                                Text("正在恢复出厂设置...")
                            }
                        } else {
                            Label("恢复出厂设置", systemImage: "trash.circle")
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                    .disabled(viewModel.isRebootingRouter || viewModel.isResettingFirmware)
                }
            }
        }
    }

    private var recoveryStatusCard: some View {
        let cardTitle: String = {
            if viewModel.rebootRecoverySucceeded {
                return "路由器已恢复响应"
            }
            if viewModel.rebootRecoveryTimeoutMessage != nil {
                return "等待路由器恢复超时"
            }
            return "正在等待路由器重启恢复"
        }()

        let cardIcon: String = {
            if viewModel.rebootRecoverySucceeded {
                return "checkmark.circle.fill"
            }
            if viewModel.rebootRecoveryTimeoutMessage != nil {
                return "exclamationmark.triangle.fill"
            }
            return "antenna.radiowaves.left.and.right"
        }()

        return SectionCardView(
            title: cardTitle,
            systemImage: cardIcon,
            subtitle: "正在自动探测路由器在线状态"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                if viewModel.rebootRecoverySucceeded {
                    Text("路由器已重新上线，请前往「连接设置」重新认证登录。")
                        .font(.callout)
                        .foregroundStyle(.green)

                    Button("前往连接设置") {
                        appViewModel.requestNavigation(to: .connectionSettings)
                    }
                    .buttonStyle(.borderedProminent)
                } else if let timeoutMsg = viewModel.rebootRecoveryTimeoutMessage {
                    Text(timeoutMsg)
                        .font(.callout)
                        .foregroundStyle(.orange)

                    Button("前往连接设置") {
                        appViewModel.requestNavigation(to: .connectionSettings)
                    }
                    .buttonStyle(.bordered)
                } else {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text(viewModel.resetRebootActionLabel ?? "正在等待设备重新启动并恢复网络连接...")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}
