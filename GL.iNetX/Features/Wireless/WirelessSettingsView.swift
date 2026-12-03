import SwiftUI

struct WirelessSettingsView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: WirelessViewModel

    private var hasAnyData: Bool {
        !viewModel.bands.isEmpty
    }

    private var reloadTrigger: WirelessReloadTrigger {
        WirelessReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var shouldShowMLO: Bool {
        appViewModel.systemInfo?.supportsMLO ?? (viewModel.mloResult != nil)
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingWireless && !hasAnyData,
            errorMessage: hasAnyData ? nil : viewModel.wirelessErrorMessage,
            isEmpty: !viewModel.isLoadingWireless && viewModel.wirelessErrorMessage == nil && !hasAnyData,
            emptyTitle: "暂无无线频段",
            emptySystemImage: "wifi.slash",
            emptyDescription: "未能获取 2.4 GHz 或 5 GHz 无线接口配置。",
            retryAction: {
                await viewModel.loadWireless(systemInfo: appViewModel.systemInfo)
            }
        ) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if viewModel.isWifiSleep {
                        lpmSleepBanner
                    }

                    environmentCard

                    if shouldShowMLO && viewModel.mloResult != nil {
                        WirelessMLOSectionView(viewModel: viewModel)
                    }

                    ForEach(viewModel.bands) { band in
                        WirelessBandSectionView(band: band, viewModel: viewModel)
                    }
                }
                .padding(24)
            }
        }
        .navigationTitle("无线设置")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    Task {
                        await viewModel.loadWireless(systemInfo: appViewModel.systemInfo)
                    }
                } label: {
                    Label("刷新", systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.isLoadingWireless)
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            await viewModel.loadWireless(systemInfo: appViewModel.systemInfo)
        }
    }

    private var lpmSleepBanner: some View {
        SectionCardView(
            title: "低功耗休眠模式已激活",
            systemImage: "moon.zzz.fill",
            subtitle: "路由器当前处于无线低功耗休眠状态，部分射频接口可能暂不可用。"
        ) {
            StatusBadgeView(text: "Wi-Fi 休眠中", tone: .warning, systemImage: "moon.fill")
        }
    }

    private var environmentCard: some View {
        SectionCardView(
            title: "使用环境与射频地区",
            systemImage: "antenna.radiowaves.left.and.right",
            subtitle: "配置室内/室外射频法规模式及查看无线国家码"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                if let country = viewModel.wirelessCountry, !country.isEmpty {
                    KeyValueRow(label: "无线国家/地区", value: country)
                }
                KeyValueRow(label: "DFS 动态频率选择", value: viewModel.dfsSupport ? "支持" : "不支持")

                HStack {
                    Text("使用环境")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Picker(
                        "使用环境",
                        selection: Binding(
                            get: { viewModel.useEnvironment },
                            set: { newValue in
                                Task {
                                    await viewModel.saveEnvironmentConfig(newValue)
                                }
                            }
                        )
                    ) {
                        Text("室外 (Outdoor)").tag(0)
                        Text("室内 (Indoor)").tag(1)
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 240)
                    .disabled(viewModel.isSavingWireless)
                }
            }
        }
    }
}
