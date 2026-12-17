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
            emptyTitle: L10n.Wireless.noWifiBands,
            emptySystemImage: "wifi.slash",
            emptyDescription: L10n.Wireless.failedRetrieve2g45gWifi,
            retryAction: {
                await viewModel.loadWireless(systemInfo: appViewModel.systemInfo)
            }
        ) {
            PageScrollContainer(maxWidth: .standard) {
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
        }
        .navigationTitle(L10n.Common.wifiSettings)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                ToolbarRefreshControls(isRefreshing: viewModel.isLoadingWireless) {
                    await viewModel.loadWireless(systemInfo: appViewModel.systemInfo)
                }
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            await viewModel.loadWireless(systemInfo: appViewModel.systemInfo)
        }
    }

    private var lpmSleepBanner: some View {
        InlineBannerView(
            tone: .warning,
            title: L10n.Wireless.lowPowerSleepModeActive,
            message: L10n.Wireless.routerWifiLowPowerSleep,
            systemImage: "moon.zzz.fill"
        )
    }

    private var environmentCard: some View {
        SectionCardView(
            title: L10n.Wireless.environmentRfRegion,
            systemImage: "antenna.radiowaves.left.and.right",
            subtitle: L10n.Wireless.configureIndoorOutdoorRegulatoryMode
        ) {
            VStack(alignment: .leading, spacing: 12) {
                if let country = viewModel.wirelessCountry, !country.isEmpty {
                    KeyValueRow(label: L10n.Wireless.wifiCountryRegion, value: country)
                }
                KeyValueRow(label: L10n.Wireless.dynamicFrequencySelectionDfs, value: viewModel.dfsSupport ? L10n.Common.supported : L10n.Wireless.unsupported)

                HStack {
                    Text(L10n.Wireless.environment)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Picker(
                        L10n.Wireless.environment,
                        selection: Binding(
                            get: { viewModel.useEnvironment },
                            set: { newValue in
                                Task {
                                    await viewModel.saveEnvironmentConfig(newValue)
                                }
                            }
                        )
                    ) {
                        Text(L10n.Wireless.outdoor).tag(0)
                        Text(L10n.Wireless.indoor).tag(1)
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
