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

    private let controlColumns = [
        GridItem(.adaptive(minimum: 220), spacing: 10, alignment: .topLeading)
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
                let visibleDestinations = Set(viewModel.allVisibleDestinations())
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
                            history: dashboardViewModel.telemetryHistory
                        )

                        OverviewMemoryCard(overview: overview)

                        OverviewStorageCard(
                            overview: overview,
                            disks: dashboardViewModel.nasDisks,
                            canOpenPlugins: visibleDestinations.contains(.plugins),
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

                    // L5: Hardware Controls & Device Profile
                    if let systemInfo = viewModel.systemInfo,
                       systemInfo.supportsFan || systemInfo.supportsLED || (systemInfo.supportsUSB3 && !viewModel.hasUSBPowerPlugin)
                    {
                        LazyVGrid(columns: controlColumns, alignment: .leading, spacing: 10) {
                            if systemInfo.supportsFan {
                                OverviewFanControlCard(
                                    adminViewModel: adminViewModel,
                                    minimumTemperature: systemInfo.softwareFeature?.minimumTemperature
                                )
                            }
                            if systemInfo.supportsLED {
                                OverviewLEDControlCard(adminViewModel: adminViewModel)
                            }
                            if systemInfo.supportsUSB3 && !viewModel.hasUSBPowerPlugin {
                                OverviewUSBProtocolCard(adminViewModel: adminViewModel)
                            }
                        }
                    }

                    deviceInfoCard(overview: overview, visibleDestinations: visibleDestinations)
                }
            } else {
                emptyStateView
            }
        }
        .navigationTitle("系统概览")
        .toolbar {
            if viewModel.connectionState.isConnected {
                ToolbarItemGroup(placement: .primaryAction) {
                    Toggle(isOn: $viewModel.isAutoRefreshEnabled) {
                        Label("自动刷新", systemImage: "clock.arrow.circlepath")
                    }
                    .help("每 5 秒自动刷新系统状态")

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
                async let liveTask: Void = dashboardViewModel.refreshLiveTelemetry(overview: viewModel.overview)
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
                async let liveTask: Void = dashboardViewModel.refreshLiveTelemetry(overview: viewModel.overview)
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
        viewModel.selectedDestination = destination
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

    private var overviewControlsTrigger: SystemAdminReloadTrigger {
        SystemAdminReloadTrigger(
            connectionState: viewModel.connectionState,
            systemInfo: viewModel.systemInfo,
            hasUSBPowerPlugin: viewModel.hasUSBPowerPlugin
        )
    }

    @ViewBuilder
    private var emptyStateView: some View {
        switch viewModel.connectionState {
        case .connecting:
            VStack(spacing: 12) {
                ProgressView()
                Text("正在连接路由器 \(viewModel.host)...")
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .error(let message):
            ContentUnavailableView {
                Label("无法获取系统概览", systemImage: "wifi.exclamationmark")
            } description: {
                Text(message)
            } actions: {
                Button("前往连接设置") {
                    viewModel.selectedDestination = .connectionSettings
                }
                .buttonStyle(.borderedProminent)

                if viewModel.hasSavedCredentials {
                    Button("重试连接") {
                        Task {
                            await viewModel.connectAndSave(persistToKeychain: false)
                        }
                    }
                    .buttonStyle(.bordered)
                }
            }
        default:
            ContentUnavailableView {
                Label("尚未连接路由器", systemImage: "wifi.router")
            } description: {
                Text("请在“连接设置”中输入 GL-MT3600BE 路由器 IP 与管理员密码。")
            } actions: {
                Button("前往连接设置") {
                    viewModel.selectedDestination = .connectionSettings
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }

    private func deviceInfoCard(
        overview: SystemOverviewSnapshot,
        visibleDestinations: Set<SidebarDestination>
    ) -> some View {
        SectionCardView(title: "设备与系统档案", systemImage: "info.circle", compact: true) {
            HStack(spacing: 6) {
                if visibleDestinations.contains(.logView) {
                    OverviewDestinationLinkButton("系统日志") {
                        navigate(to: .logView)
                    }
                }
                if visibleDestinations.contains(.reset) {
                    OverviewDestinationLinkButton("重启与重置") {
                        navigate(to: .reset)
                    }
                }
            }
        } content: {
            LazyVGrid(columns: deviceInfoColumns, alignment: .leading, spacing: 4) {
                KeyValueRow(label: "路由器型号", value: overview.modelName, compact: true)
                KeyValueRow(label: "主机名", value: overview.hostname, compact: true)
                KeyValueRow(label: "固件版本", value: overview.firmwareVersion, compact: true)
                if let date = overview.firmwareDate {
                    KeyValueRow(label: "编译日期", value: date, monospaced: true, compact: true)
                }
                if let arch = overview.architecture {
                    KeyValueRow(label: "硬件架构", value: arch, compact: true)
                }
                if let openwrt = overview.openwrtVersion {
                    KeyValueRow(label: "OpenWrt", value: openwrt, compact: true)
                }
                if let kernel = overview.kernelVersion {
                    KeyValueRow(label: "内核版本", value: kernel, compact: true)
                }
                if let lanIP = overview.lanIP, !lanIP.isEmpty {
                    KeyValueRow(label: "LAN 地址", value: lanIP, monospaced: true, copyable: true, compact: true)
                }
                if let guestIP = overview.guestIP, !guestIP.isEmpty {
                    KeyValueRow(label: "访客网段", value: guestIP, monospaced: true, copyable: true, compact: true)
                }
                if let mac = overview.macAddress {
                    KeyValueRow(label: "MAC 地址", value: mac, monospaced: true, copyable: true, compact: true)
                }
                if let sn = overview.serialNumber {
                    KeyValueRow(label: "序列号", value: sn, monospaced: true, copyable: true, compact: true)
                }
                if let ddns = overview.ddnsDomain, !ddns.isEmpty {
                    KeyValueRow(label: "DDNS 域名", value: ddns, monospaced: true, copyable: true, compact: true)
                }
            }
        }
    }
}

// MARK: - Isolated Overview Hardware Control Cards

private struct OverviewFanControlCard: View {
    @Bindable var adminViewModel: SystemAdminViewModel
    let minimumTemperature: Int?

    var body: some View {
        let minTemp = min(90, max(30, minimumTemperature ?? 70))
        let clampedTemp = min(90, max(minTemp, adminViewModel.fanTemperatureDraft))
        let warnTemp = adminViewModel.fanConfig?.warnTemperature
        let isBelowWarn = warnTemp.map { clampedTemp <= $0 } ?? false

        SectionCardView(title: "散热风扇", systemImage: "fanblades", compact: true) {
            HStack(spacing: 5) {
                Text("\(adminViewModel.fanStatus?.speed ?? 0) RPM")
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                StatusBadgeView(
                    text: adminViewModel.fanStatus?.status == true ? "运行中" : "已停转",
                    tone: adminViewModel.fanStatus?.status == true ? .positive : .neutral
                )
            }
        } content: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text("启动阈值")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text("\(clampedTemp) °C")
                        .font(.caption.weight(.medium))
                        .monospacedDigit()
                    Spacer()
                    SaveActionButton(
                        title: "应用",
                        isSaving: adminViewModel.isSavingFan,
                        isDisabled: adminViewModel.isLoadingOverviewControls
                    ) {
                        await adminViewModel.saveFanConfig(
                            temperature: adminViewModel.fanTemperatureDraft,
                            minimumTemperature: minTemp
                        )
                    }
                    .controlSize(.small)
                }

                Slider(
                    value: Binding(
                        get: { Double(min(90, max(minTemp, adminViewModel.fanTemperatureDraft))) },
                        set: { adminViewModel.fanTemperatureDraft = min(90, max(minTemp, Int($0.rounded()))) }
                    ),
                    in: Double(minTemp)...90.0,
                    step: 1
                )

                if isBelowWarn, let warnTemp {
                    InlineBannerView(
                        tone: .warning,
                        title: "",
                        message: "阈值 ≤ \(warnTemp) °C，风扇可能持续高速运转"
                    )
                }
            }
        }
    }
}

private struct OverviewLEDControlCard: View {
    let adminViewModel: SystemAdminViewModel

    var body: some View {
        SectionCardView(title: "LED 指示灯", systemImage: "lightbulb", compact: true) {
            Toggle(
                "开启设备 LED 指示灯",
                isOn: Binding(
                    get: { adminViewModel.ledEnableDraft },
                    set: { newValue in
                        Task {
                            await adminViewModel.setLEDEnabled(newValue)
                        }
                    }
                )
            )
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.small)
            .disabled(adminViewModel.isSavingLED)
        } content: {
            VStack(alignment: .leading, spacing: 6) {
                if let timer = adminViewModel.ledTimerConfig {
                    HStack {
                        Text("定时开关")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        StatusBadgeView(
                            text: timer.enable
                                ? "已启用 (\(timer.turnonHour):\(timer.turnonMin)–\(timer.turnoffHour):\(timer.turnoffMin))"
                                : "未启用",
                            tone: timer.enable ? .accent : .neutral,
                            systemImage: timer.enable ? "clock" : nil
                        )
                    }
                }

                Text("关闭后正面指示灯将熄灭，可在“定时任务”中设置自动开关时段。")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct OverviewUSBProtocolCard: View {
    @Bindable var adminViewModel: SystemAdminViewModel
    @State private var showUSBSwitchConfirmation = false

    private static let defaultOptions: [USBInfoOption] = [
        USBInfoOption(value: "usb2.0", label: "USB 2.0"),
        USBInfoOption(value: "usb3.0", label: "USB 3.0")
    ]

    var body: some View {
        let options: [USBInfoOption] = adminViewModel.usbOptions.isEmpty
            ? Self.defaultOptions
            : adminViewModel.usbOptions

        SectionCardView(title: "USB 接口模式", systemImage: "cable.connector", compact: true) {
            if let current = adminViewModel.usbConfig?.protocolType, !current.isEmpty {
                StatusBadgeView(text: current.uppercased(), tone: .neutral)
            }
        } content: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Picker("工作协议", selection: $adminViewModel.usbProtocolDraft) {
                        ForEach(options) { option in
                            Text(option.label).tag(option.value)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .controlSize(.small)

                    SaveActionButton(
                        title: "切换",
                        isSaving: adminViewModel.isSavingUSB,
                        isDisabled: adminViewModel.usbProtocolDraft.isEmpty
                            || adminViewModel.usbProtocolDraft == adminViewModel.usbConfig?.protocolType
                    ) {
                        showUSBSwitchConfirmation = true
                    }
                    .controlSize(.small)
                }

                Text("USB 3.0 速率更高；若干扰 2.4GHz Wi-Fi，可切回 USB 2.0。")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .confirmationDialog(
            "确认切换 USB 接口模式",
            isPresented: $showUSBSwitchConfirmation,
            titleVisibility: .visible
        ) {
            Button("确认切换", role: .destructive) {
                Task {
                    await adminViewModel.saveUSBProtocol(adminViewModel.usbProtocolDraft)
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("切换 USB 2.0 / USB 3.0 协议将短暂重置外接 USB 设备连接（USB 3.0 可能会对部分 2.4GHz Wi-Fi 信道产生轻微干扰）。确定继续吗？")
        }
    }
}
