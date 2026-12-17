import AppKit
import SwiftUI

struct SystemOverviewView: View {
    @Bindable var viewModel: RouterAppViewModel
    let adminViewModel: SystemAdminViewModel
    let dashboardViewModel: SystemOverviewDashboardViewModel

    private let primaryDualColumns = [
        GridItem(.adaptive(minimum: 340), spacing: 10, alignment: .topLeading)
    ]

    private let resourceColumns = [
        GridItem(.adaptive(minimum: 215), spacing: 10, alignment: .topLeading)
    ]

    private let networkColumns = [
        GridItem(.adaptive(minimum: 235), spacing: 10, alignment: .topLeading)
    ]

    private let deviceInfoColumns = [
        GridItem(.adaptive(minimum: 195), spacing: 12, alignment: .topLeading)
    ]

    init(
        viewModel: RouterAppViewModel,
        adminViewModel: SystemAdminViewModel? = nil,
        dashboardViewModel: SystemOverviewDashboardViewModel? = nil
    ) {
        self._viewModel = Bindable(viewModel)
        self.adminViewModel = adminViewModel ?? viewModel.systemAdminViewModel
        self.dashboardViewModel = dashboardViewModel ?? viewModel.systemOverviewDashboardViewModel
    }

    var body: some View {
        Group {
            if let overview = viewModel.overview {
                let visibleDestinations = viewModel.visibleDestinationSet()
                let uplink = dashboardViewModel.uplinkSummary(overview: overview)

                PageScrollContainer(
                    maxWidth: .wide,
                    spacing: 10,
                    horizontalPadding: 16,
                    verticalPadding: 12
                ) {
                    // L1: Hero status bar
                    OverviewHeroStatusBar(
                        overview: overview,
                        uplinkOnline: uplink.isOnline,
                        lastUpdated: viewModel.lastUpdated,
                        toastManager: viewModel.toastManager,
                        onNavigate: navigate
                    )

                    // L2: Internet/WAN & Real-Time Throughput
                    LazyVGrid(columns: primaryDualColumns, alignment: .leading, spacing: 10) {
                        OverviewInternetWANCard(
                            summary: uplink,
                            ddnsDomain: overview.ddnsDomain,
                            onNavigate: navigate
                        )

                        OverviewThroughputCard(
                            rxBytesPerSec: dashboardViewModel.totalRxBytesPerSec,
                            txBytesPerSec: dashboardViewModel.totalTxBytesPerSec,
                            history: dashboardViewModel.telemetryHistory,
                            topClients: dashboardViewModel.topActiveClients,
                            netnatEnabled: overview.netnatEnabled,
                            canOpenFlowStats: visibleDestinations.contains(.flowStatistics),
                            onNavigate: navigate
                        )
                    }

                    // L3: System Resources (CPU / Memory / Flash + USB Storage)
                    LazyVGrid(columns: resourceColumns, alignment: .leading, spacing: 10) {
                        OverviewCPUCard(
                            overview: overview,
                            history: dashboardViewModel.telemetryHistory,
                            supportsFan: viewModel.systemInfo?.supportsFan ?? false,
                            fanStatus: adminViewModel.fanStatus,
                            canOpenHardwareSettings: visibleDestinations.contains(.switchButton),
                            onNavigate: navigate
                        )

                        OverviewMemoryCard(overview: overview)

                        OverviewStorageCard(
                            overview: overview,
                            disks: dashboardViewModel.nasDisks,
                            supportsUSB: (viewModel.systemInfo?.supportsUSB3 ?? false) && !viewModel.hasUSBPowerPlugin,
                            usbProtocol: adminViewModel.usbConfig?.protocolType,
                            canOpenHardwareSettings: visibleDestinations.contains(.switchButton),
                            canOpenNAS: visibleDestinations.contains(.networkStorage),
                            onNavigate: navigate
                        )
                    }

                    // L3.5: Physical Ethernet Ports Panel
                    if !dashboardViewModel.ethernetPorts.isEmpty {
                        OverviewEthernetPortsCard(
                            ports: dashboardViewModel.ethernetPorts,
                            onNavigate: navigate
                        )
                    }

                    // L4: Clients Distribution / Wi-Fi / VPN & Core Services
                    LazyVGrid(columns: networkColumns, alignment: .leading, spacing: 10) {
                        OverviewClientsCard(
                            onlineCount: dashboardViewModel.onlineClients.count,
                            offlineCount: dashboardViewModel.offlineClientCount,
                            buckets: dashboardViewModel.clientDistributionBuckets,
                            onNavigate: navigate
                        )

                        OverviewWifiCard(
                            bands: dashboardViewModel.wifiBandSummaries(systemInfo: viewModel.systemInfo),
                            toastManager: viewModel.toastManager,
                            onNavigate: navigate
                        )

                        OverviewServicesMatrixCard(
                            tiles: dashboardViewModel.serviceTiles(
                                overview: overview,
                                systemInfo: viewModel.systemInfo,
                                visibleDestinations: visibleDestinations
                            ),
                            onNavigate: navigate
                        )
                    }

                    // L5: Device Profile
                    deviceInfoCard(overview: overview, visibleDestinations: visibleDestinations)
                }
            } else {
                emptyStateView
            }
        }
        .navigationTitle(L10n.Common.systemOverview)
        .toolbar {
            if viewModel.connectionState.isConnected {
                ToolbarItemGroup(placement: .primaryAction) {
                    Toggle(isOn: $viewModel.isAutoRefreshEnabled) {
                        Label(L10n.Overview.autoRefresh, systemImage: "clock.arrow.circlepath")
                    }
                    .help(L10n.Overview.autoRefreshSystemStatusEvery)

                    ToolbarRefreshControls(isRefreshing: viewModel.isRefreshing || dashboardViewModel.isLoadingDashboard) {
                        await refreshAllFull()
                    }
                }
            }
        }
        .task(id: overviewControlsTrigger) {
            guard viewModel.connectionState.isConnected else {
                dashboardViewModel.reset()
                return
            }
            if dashboardViewModel.hasLoadedDashboard && adminViewModel.hasLoadedOverviewControls {
                async let liveTask: Void = dashboardViewModel.refreshLiveTelemetry(
                    overview: viewModel.overview,
                    systemInfo: viewModel.systemInfo,
                    storageModuleName: viewModel.storageModuleName
                )
                async let fanTask: Void = adminViewModel.refreshFanStatusIfSupported(systemInfo: viewModel.systemInfo)
                _ = await (liveTask, fanTask)
            } else {
                async let controlsTask: Void = adminViewModel.loadOverviewControls(
                    systemInfo: viewModel.systemInfo,
                    hasUSBPowerPlugin: viewModel.hasUSBPowerPlugin
                )
                async let dashboardTask: Void = dashboardViewModel.loadFullDashboard(
                    overview: viewModel.overview,
                    systemInfo: viewModel.systemInfo,
                    storageModuleName: viewModel.storageModuleName
                )
                _ = await (controlsTask, dashboardTask)
            }
        }
        .task(id: autoRefreshKey) {
            guard viewModel.connectionState.isConnected, viewModel.isAutoRefreshEnabled else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(5))
                if Task.isCancelled { break }
                guard Self.isAppWindowVisible else { continue }
                await viewModel.refreshOverview(includeStaticMetadata: false)
                async let liveTask: Void = dashboardViewModel.refreshLiveTelemetry(
                    overview: viewModel.overview,
                    systemInfo: viewModel.systemInfo,
                    storageModuleName: viewModel.storageModuleName
                )
                async let fanTask: Void = adminViewModel.refreshFanStatusIfSupported(systemInfo: viewModel.systemInfo)
                _ = await (liveTask, fanTask)
            }
        }
    }

    private static var isAppWindowVisible: Bool {
        guard let app = NSApp else { return true }
        if app.isHidden { return false }
        let windows = app.windows
        guard !windows.isEmpty else { return true }
        return windows.contains { window in
            window.isVisible && !window.isMiniaturized && window.occlusionState.contains(.visible)
        }
    }

    private func navigate(to destination: SidebarDestination) {
        viewModel.requestNavigation(to: destination)
    }

    private func refreshAllFull() async {
        await viewModel.refreshOverview()
        async let controlsTask: Void = adminViewModel.loadOverviewControls(
            systemInfo: viewModel.systemInfo,
            hasUSBPowerPlugin: viewModel.hasUSBPowerPlugin
        )
        async let dashboardTask: Void = dashboardViewModel.loadFullDashboard(
            overview: viewModel.overview,
            systemInfo: viewModel.systemInfo,
            storageModuleName: viewModel.storageModuleName
        )
        _ = await (controlsTask, dashboardTask)
    }

    private var autoRefreshKey: String {
        "\(viewModel.connectionState.isConnected)-\(viewModel.isAutoRefreshEnabled)"
    }

    private var overviewControlsTrigger: String {
        let info = viewModel.systemInfo
        return [
            "\(viewModel.connectionState.isConnected)",
            "\(info?.supportsFan ?? false)",
            "\(info?.supportsLED ?? false)",
            "\(info?.supportsUSB ?? false)",
            "\(info?.supportsNAS ?? false)",
            viewModel.storageModuleName,
            "\(viewModel.hasUSBPowerPlugin)"
        ].joined(separator: "|")
    }

    @ViewBuilder
    private var emptyStateView: some View {
        switch viewModel.connectionState {
        case .connecting:
            VStack(spacing: 12) {
                ProgressView()
                Text(L10n.Common.connectingToRouter(viewModel.host))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .error(let message):
            ContentUnavailableView {
                Label(L10n.Overview.failedToLoadSystemOverview, systemImage: "wifi.exclamationmark")
            } description: {
                Text(message)
            } actions: {
                Button(L10n.Common.goToConnectionSettings) {
                    viewModel.requestNavigation(to: .connectionSettings)
                }
                .buttonStyle(.borderedProminent)

                if viewModel.hasSavedCredentials {
                    Button(L10n.Common.retryConnection) {
                        Task {
                            await viewModel.connectAndSave(persistToKeychain: false)
                        }
                    }
                    .buttonStyle(.bordered)
                }
            }
        default:
            ContentUnavailableView {
                Label(L10n.Common.notConnectedToRouter, systemImage: "wifi.router")
            } description: {
                Text(L10n.Overview.enterGlInetRouterIp)
            } actions: {
                Button(L10n.Common.goToConnectionSettings) {
                    viewModel.requestNavigation(to: .connectionSettings)
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }

    private func deviceInfoCard(
        overview: SystemOverviewSnapshot,
        visibleDestinations: Set<SidebarDestination>
    ) -> some View {
        SectionCardView(title: L10n.Overview.deviceSystemProfile, systemImage: "info.circle", compact: true) {
            HStack(spacing: 6) {
                if visibleDestinations.contains(.switchButton) {
                    OverviewDestinationLinkButton(L10n.Common.hardwarePeripherals) {
                        navigate(to: .switchButton)
                    }
                }
                if visibleDestinations.contains(.logView) {
                    OverviewDestinationLinkButton(L10n.Common.systemLog) {
                        navigate(to: .logView)
                    }
                }
                if visibleDestinations.contains(.reset) {
                    OverviewDestinationLinkButton(L10n.Common.rebootReset) {
                        navigate(to: .reset)
                    }
                }
            }
        } content: {
            LazyVGrid(columns: deviceInfoColumns, alignment: .leading, spacing: 4) {
                KeyValueRow(label: L10n.Overview.routerModel, value: overview.modelName, compact: true)
                KeyValueRow(label: L10n.Overview.hostname, value: overview.hostname, compact: true)
                KeyValueRow(label: L10n.Common.firmwareVersion, value: overview.firmwareVersion, compact: true)
                if let date = overview.firmwareDate {
                    KeyValueRow(label: L10n.Common.buildDate, value: date, monospaced: true, compact: true)
                }
                if let arch = overview.architecture {
                    KeyValueRow(label: L10n.Overview.hardwareArchitecture, value: arch, compact: true)
                }
                if let openwrt = overview.openwrtVersion {
                    KeyValueRow(label: "OpenWrt", value: openwrt, compact: true)
                }
                if let kernel = overview.kernelVersion {
                    KeyValueRow(label: L10n.Overview.kernelVersion, value: kernel, compact: true)
                }
                if let lanIP = overview.lanIP, !lanIP.isEmpty {
                    KeyValueRow(label: L10n.Overview.lanAddress, value: lanIP, monospaced: true, copyable: true, compact: true)
                }
                if let guestIP = overview.guestIP, !guestIP.isEmpty {
                    KeyValueRow(label: L10n.Overview.guestSubnet, value: guestIP, monospaced: true, copyable: true, compact: true)
                }
                if let mac = overview.macAddress {
                    KeyValueRow(label: L10n.Common.macAddress, value: mac, monospaced: true, copyable: true, compact: true)
                }
                if let sn = overview.serialNumber {
                    KeyValueRow(label: L10n.Overview.serialNumber, value: sn, monospaced: true, copyable: true, compact: true)
                }
                if let ddns = overview.ddnsDomain, !ddns.isEmpty {
                    KeyValueRow(label: L10n.Common.ddnsDomain, value: ddns, monospaced: true, copyable: true, compact: true)
                }
            }
        }
    }
}
