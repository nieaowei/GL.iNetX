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
        PageScrollContainer(maxWidth: .compact) {
            SectionCardView(
                title: "需要启用 DPI 深度包检测基础服务",
                systemImage: "shield.lefthalf.filled",
                subtitle: "「\(service.title)」依赖路由器 DPI 特征库识别应用与内容"
            ) {
                VStack(alignment: .leading, spacing: 14) {
                    FlowLayout(spacing: 10, lineSpacing: 8) {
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
                        InlineBannerView(
                            tone: .warning,
                            title: "",
                            message: "启用 DPI 基础服务前，路由器必须处于已联网状态且完成 NTP 时间同步。"
                        )
                    }

                    if viewModel.systemStatus?.netnatEnabled == true {
                        InlineBannerView(
                            tone: .warning,
                            title: "",
                            message: "注意：路由器当前开启了网络加速 (NetNat)。硬件加速会绕过部分 DPI 流量检测；如需完整统计或过滤效果，建议在「\(SidebarDestination.natAcceleration.breadcrumbPath)」中关闭。",
                            actionTitle: "前往网络加速"
                        ) {
                            appViewModel.requestNavigation(to: .natAcceleration)
                        }
                    }

                    if let version = viewModel.systemStatus?.system?.dpiInfo?.libVersion, !version.isEmpty {
                        KeyValueRow(label: "当前特征库版本", value: version)
                    }

                    Toggle(
                        "我已知晓 DPI 服务激活会同步云端应用特征库，并同意启用该功能",
                        isOn: $agreedToTerms
                    )
                    .fixedSize(horizontal: false, vertical: true)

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
        .onAppear {
            agreedToTerms = false
        }
    }
}
