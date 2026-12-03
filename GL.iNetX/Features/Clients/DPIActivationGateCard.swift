import SwiftUI

struct DPIActivationGateCard: View {
    let service: DPIServiceType
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: ClientsViewModel

    @State private var agreedToTerms = false

    private var canSubmit: Bool {
        agreedToTerms && viewModel.canActivateDPI && !viewModel.isActivatingDPI
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                SectionCardView(
                    title: "需要启用 DPI 深度包检测基础服务",
                    systemImage: "shield.lefthalf.filled",
                    subtitle: "「\(service.title)」依赖路由器 DPI 特征库识别应用与内容"
                ) {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 10) {
                            StatusBadgeView(
                                text: viewModel.isNetworkOnlineForDPI ? "广域网已联网" : "未检测到联网",
                                tone: viewModel.isNetworkOnlineForDPI ? .positive : .critical,
                                systemImage: viewModel.isNetworkOnlineForDPI ? "checkmark.circle" : "xmark.circle"
                            )
                            StatusBadgeView(
                                text: viewModel.isTimeSyncedForDPI ? "系统时间已同步" : "系统时间未同步",
                                tone: viewModel.isTimeSyncedForDPI ? .positive : .warning,
                                systemImage: viewModel.isTimeSyncedForDPI ? "clock.badge.checkmark" : "clock.badge.exclamationmark"
                            )
                        }

                        if !viewModel.canActivateDPI {
                            Text("启用 DPI 基础服务前，路由器必须处于已联网状态且完成 NTP 时间同步。")
                                .font(.callout)
                                .foregroundStyle(.orange)
                        }

                        if viewModel.systemStatus?.netnatEnabled == true {
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(.orange)
                                Text("注意：路由器当前开启了网络加速 (NetNat)。硬件加速会绕过部分 DPI 流量检测；如需完整统计或过滤效果，建议在「网络 -> 网络加速」中关闭。")
                                    .font(.callout)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(10)
                            .background(Color.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
                        }

                        if let version = viewModel.systemStatus?.system?.dpiInfo?.libVersion, !version.isEmpty {
                            KeyValueRow(label: "当前特征库版本", value: version)
                        }

                        Toggle(
                            "我已知晓 DPI 服务激活会同步云端应用特征库，并同意启用该功能",
                            isOn: $agreedToTerms
                        )

                        HStack {
                            Spacer()
                            SaveActionButton(
                                title: "激活 DPI 基础服务",
                                savingTitle: "正在激活 (最长 60 秒)...",
                                isSaving: viewModel.isActivatingDPI,
                                isDisabled: !canSubmit
                            ) {
                                _ = await viewModel.enableDPIBaseService(
                                    service: service,
                                    systemInfo: appViewModel.systemInfo
                                )
                            }
                        }
                    }
                }
            }
            .padding(24)
        }
        .onAppear {
            agreedToTerms = false
        }
    }
}
