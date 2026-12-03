import SwiftUI

struct SystemOverviewView: View {
    @Bindable var viewModel: RouterAppViewModel
    @State private var adminViewModel: SystemAdminViewModel
    @State private var showUSBSwitchConfirmation = false

    private let columns = [
        GridItem(.adaptive(minimum: 300, maximum: 480), spacing: 16)
    ]

    init(viewModel: RouterAppViewModel, adminViewModel: SystemAdminViewModel? = nil) {
        self._viewModel = Bindable(viewModel)
        self._adminViewModel = State(
            initialValue: adminViewModel ?? SystemAdminViewModel(
                rpcClient: viewModel.rpcClient,
                toastManager: viewModel.toastManager
            )
        )
    }

    var body: some View {
        Group {
            if let overview = viewModel.overview {
                PageScrollContainer(maxWidth: .wide, spacing: 20) {
                    headerBar(overview: overview)
                    quickActionsBar

                    LazyVGrid(columns: columns, alignment: .leading, spacing: 16) {
                        deviceInfoCard(overview: overview)
                        uptimeCard(overview: overview)
                        cpuCard(overview: overview)
                        memoryCard(overview: overview)

                        if let systemInfo = viewModel.systemInfo {
                            if systemInfo.supportsFan {
                                fanControlCard(systemInfo: systemInfo)
                            }
                            if systemInfo.supportsLED {
                                ledControlCard
                            }
                            if systemInfo.supportsUSB3 && !viewModel.hasUSBPowerPlugin {
                                usbProtocolCard
                            }
                        }
                    }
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

                    Button {
                        Task {
                            await viewModel.refreshOverview()
                            await adminViewModel.loadOverviewControls(
                                systemInfo: viewModel.systemInfo,
                                hasUSBPowerPlugin: viewModel.hasUSBPowerPlugin
                            )
                        }
                    } label: {
                        Label("刷新", systemImage: "arrow.clockwise")
                    }
                    .disabled(viewModel.isRefreshing)
                }
            }
        }
        .task(id: overviewControlsTrigger) {
            guard viewModel.connectionState.isConnected else { return }
            await adminViewModel.loadOverviewControls(
                systemInfo: viewModel.systemInfo,
                hasUSBPowerPlugin: viewModel.hasUSBPowerPlugin
            )
        }
        .task(id: autoRefreshKey) {
            guard viewModel.connectionState.isConnected, viewModel.isAutoRefreshEnabled else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(5))
                if Task.isCancelled { break }
                await viewModel.refreshOverview()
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

    private func headerBar(overview: SystemOverviewSnapshot) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(overview.modelName)
                        .font(.title.weight(.bold))
                    StatusBadgeView(text: "v\(overview.firmwareVersion)", tone: .accent)
                }
                if let lastUpdated = viewModel.lastUpdated {
                    Text("主机 \(overview.hostname) · 更新于 \(lastUpdated.formatted(date: .omitted, time: .standard))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if viewModel.isRefreshing {
                ProgressView()
                    .controlSize(.small)
            }
        }
    }

    @ViewBuilder
    private var quickActionsBar: some View {
        let visibleSet = Set(SidebarCategory.allCases.flatMap { viewModel.visibleDestinations(for: $0) })
        let candidates: [SidebarDestination] = [.internetAccess, .wireless, .clients, .vpnDashboard, .firewall, .logView]
            .filter { visibleSet.contains($0) }

        if !candidates.isEmpty {
            FlowLayout(spacing: 8, lineSpacing: 8) {
                ForEach(candidates) { destination in
                    Button {
                        viewModel.selectedDestination = destination
                    } label: {
                        Label(destination.title, systemImage: destination.systemImage)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
        }
    }

    private func deviceInfoCard(overview: SystemOverviewSnapshot) -> some View {
        SectionCardView(title: "设备信息", systemImage: "info.circle", minHeight: 170) {
            VStack(spacing: 8) {
                KeyValueRow(label: "路由器型号", value: overview.modelName)
                KeyValueRow(label: "主机名", value: overview.hostname)
                KeyValueRow(label: "固件版本", value: overview.firmwareVersion)
                if let arch = overview.architecture {
                    KeyValueRow(label: "硬件架构", value: arch)
                }
                if let openwrt = overview.openwrtVersion {
                    KeyValueRow(label: "OpenWrt", value: openwrt)
                }
                if let kernel = overview.kernelVersion {
                    KeyValueRow(label: "内核版本", value: kernel)
                }
                if let mac = overview.macAddress {
                    KeyValueRow(label: "MAC 地址", value: mac, monospaced: true)
                }
                if let sn = overview.serialNumber {
                    KeyValueRow(label: "序列号", value: sn, monospaced: true)
                }
            }
        }
    }

    private func uptimeCard(overview: SystemOverviewSnapshot) -> some View {
        SectionCardView(title: "运行时间", systemImage: "clock", minHeight: 170) {
            VStack(alignment: .leading, spacing: 12) {
                Text(overview.formattedUptime)
                    .font(.title2.weight(.semibold))
                    .monospacedDigit()

                Text("累计运行 \(overview.uptimeSeconds) 秒")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if let date = overview.firmwareDate {
                    Divider()
                    KeyValueRow(label: "固件编译日期", value: date)
                }
                if let ddns = overview.ddnsDomain, !ddns.isEmpty {
                    KeyValueRow(label: "设备 ID (DDNS)", value: ddns, monospaced: true)
                }
            }
        }
    }

    private func cpuCard(overview: SystemOverviewSnapshot) -> some View {
        SectionCardView(title: "CPU 负载", systemImage: "cpu", minHeight: 170) {
            VStack(alignment: .leading, spacing: 12) {
                let load1 = overview.loadAverage.first
                let cores = max(1, overview.cpuCoreCount ?? 1)
                let normalizedLoad = load1.map { min(1.0, max(0.0, $0 / Double(cores))) } ?? 0

                HStack(alignment: .firstTextBaseline) {
                    Text(load1.map { String(format: "%.2f", $0) } ?? "--")
                        .font(.title2.weight(.semibold))
                        .monospacedDigit()
                    Text("1 分钟平均负载")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    if let coresCount = overview.cpuCoreCount {
                        StatusBadgeView(text: "\(coresCount) 核", tone: .neutral)
                    }
                }

                ProgressView(value: normalizedLoad)
                    .tint(normalizedLoad > 0.85 ? .red : .accentColor)

                if !overview.loadAverage.isEmpty {
                    let loadsText = overview.loadAverage.prefix(3).map { String(format: "%.2f", $0) }.joined(separator: " / ")
                    KeyValueRow(label: "1m / 5m / 15m", value: loadsText, monospaced: true)
                }

                if let temp = overview.cpuTemperature {
                    KeyValueRow(label: "CPU 温度", value: String(format: "%.1f °C", temp), monospaced: true)
                }
            }
        }
    }

    private func memoryCard(overview: SystemOverviewSnapshot) -> some View {
        SectionCardView(title: "内存占用", systemImage: "memorychip", minHeight: 170) {
            VStack(alignment: .leading, spacing: 12) {
                if let used = overview.memoryUsedBytes,
                   let total = overview.memoryTotalBytes,
                   let ratio = overview.memoryUsedRatio
                {
                    HStack(alignment: .firstTextBaseline) {
                        Text(String(format: "%.1f%%", ratio * 100))
                            .font(.title2.weight(.semibold))
                            .monospacedDigit()
                        Spacer()
                        Text("\(formatBytes(used)) / \(formatBytes(total))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }

                    ProgressView(value: ratio)
                        .tint(ratio > 0.85 ? .orange : .accentColor)

                    if let free = overview.memoryFreeBytes {
                        KeyValueRow(label: "可用内存", value: formatBytes(free), monospaced: true)
                    }
                    if let cache = overview.memoryBuffCacheBytes {
                        KeyValueRow(label: "缓存 (Buffers/Cache)", value: formatBytes(cache), monospaced: true)
                    }
                } else {
                    Text("当前固件未返回内存统计信息。")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func fanControlCard(systemInfo: SystemInfoResponse) -> some View {
        let minTemp = min(90, max(30, systemInfo.softwareFeature?.minimumTemperature ?? 70))
        let clampedTemp = min(90, max(minTemp, adminViewModel.fanTemperatureDraft))
        let warnTemp = adminViewModel.fanConfig?.warnTemperature
        let isBelowWarn = warnTemp.map { clampedTemp <= $0 } ?? false

        return SectionCardView(title: "散热风扇控制", systemImage: "fanblades", minHeight: 170) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("\(adminViewModel.fanStatus?.speed ?? 0) RPM")
                        .font(.title2.weight(.semibold))
                        .monospacedDigit()
                    Spacer()
                    StatusBadgeView(
                        text: adminViewModel.fanStatus?.status == true ? "运行中" : "已停转",
                        tone: adminViewModel.fanStatus?.status == true ? .positive : .neutral
                    )
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("启动温度阈值")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(clampedTemp) °C")
                            .font(.callout.weight(.medium))
                            .monospacedDigit()
                    }

                    Slider(
                        value: Binding(
                            get: { Double(min(90, max(minTemp, adminViewModel.fanTemperatureDraft))) },
                            set: { adminViewModel.fanTemperatureDraft = min(90, max(minTemp, Int($0.rounded()))) }
                        ),
                        in: Double(minTemp)...90.0,
                        step: 1
                    )
                    HStack {
                        Text("\(minTemp) °C")
                        Spacer()
                        Text("90 °C")
                    }
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                }

                if isBelowWarn, let warnTemp {
                    StatusBadgeView(
                        text: "阈值 ≤ \(warnTemp) °C，风扇可能持续高速运转",
                        tone: .warning,
                        systemImage: "exclamationmark.triangle"
                    )
                }

                HStack {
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
                }
            }
        }
    }

    private var ledControlCard: some View {
        SectionCardView(title: "LED 指示灯", systemImage: "lightbulb", minHeight: 170) {
            VStack(alignment: .leading, spacing: 12) {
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
                .toggleStyle(.switch)
                .disabled(adminViewModel.isSavingLED)

                if let timer = adminViewModel.ledTimerConfig {
                    HStack {
                        Text("定时开关状态")
                            .font(.callout)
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

                Text("关闭后路由器正面指示灯将熄灭（可在“系统 → 定时任务”中配置自动开关时段）。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var usbProtocolCard: some View {
        let options: [USBInfoOption] = adminViewModel.usbOptions.isEmpty
            ? [
                USBInfoOption(value: "usb2.0", label: "USB 2.0"),
                USBInfoOption(value: "usb3.0", label: "USB 3.0")
            ]
            : adminViewModel.usbOptions

        return SectionCardView(title: "USB 接口模式", systemImage: "cable.connector", minHeight: 170) {
            VStack(alignment: .leading, spacing: 12) {
                if let current = adminViewModel.usbConfig?.protocolType, !current.isEmpty {
                    KeyValueRow(label: "当前生效模式", value: current.uppercased(), monospaced: true)
                }

                Picker("工作协议", selection: $adminViewModel.usbProtocolDraft) {
                    ForEach(options) { option in
                        Text(option.label).tag(option.value)
                    }
                }
                .pickerStyle(.segmented)

                Text("USB 3.0 传输速率更高；若遇到 2.4GHz Wi-Fi 无线干扰，可切换至 USB 2.0。")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                HStack {
                    Spacer()
                    SaveActionButton(
                        title: "切换模式",
                        isSaving: adminViewModel.isSavingUSB,
                        isDisabled: adminViewModel.usbProtocolDraft.isEmpty
                            || adminViewModel.usbProtocolDraft == adminViewModel.usbConfig?.protocolType
                    ) {
                        showUSBSwitchConfirmation = true
                    }
                }
            }
        }
    }

    private func formatBytes(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .memory)
    }
}
