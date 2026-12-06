import SwiftUI

struct SwitchButtonView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: SystemAdminViewModel

    private var supportsPhysicalSwitch: Bool {
        appViewModel.systemInfo?.supportsPhysicalSwitch ?? true
    }

    private var supportsFan: Bool {
        appViewModel.systemInfo?.supportsFan ?? false
    }

    private var supportsLED: Bool {
        appViewModel.systemInfo?.supportsLED ?? false
    }

    private var supportsUSB: Bool {
        (appViewModel.systemInfo?.supportsUSB3 ?? false) && !appViewModel.hasUSBPowerPlugin
    }

    private var supportsOverviewHardwareControls: Bool {
        supportsFan || supportsLED || supportsUSB
    }

    private var isInitialLoading: Bool {
        if supportsPhysicalSwitch {
            return viewModel.isLoadingSwitchButton && !viewModel.hasLoadedSwitchButton
        }
        if supportsOverviewHardwareControls {
            return viewModel.isLoadingOverviewControls && !viewModel.hasLoadedOverviewControls
        }
        return false
    }

    private var initialErrorMessage: String? {
        if supportsPhysicalSwitch && !supportsOverviewHardwareControls {
            return viewModel.hasLoadedSwitchButton ? nil : viewModel.switchButtonErrorMessage
        }
        return nil
    }

    private var isRefreshingAny: Bool {
        viewModel.isLoadingSwitchButton || viewModel.isLoadingOverviewControls
    }

    var body: some View {
        LoadingStateView(
            isLoading: isInitialLoading,
            errorMessage: initialErrorMessage,
            loadingMessage: "正在加载硬件与外设配置...",
            retryAction: {
                await reloadHardwareSettings()
            }
        ) {
            PageScrollContainer(maxWidth: .standard, spacing: 18) {
                if supportsPhysicalSwitch {
                    if let error = viewModel.switchButtonErrorMessage, !viewModel.hasLoadedSwitchButton {
                        InlineBannerView(tone: .critical, title: "物理拨动开关加载失败", message: error)
                    } else {
                        switchMappingCard
                    }
                }

                if supportsFan {
                    OverviewFanControlCard(
                        adminViewModel: viewModel,
                        minimumTemperature: appViewModel.systemInfo?.softwareFeature?.minimumTemperature
                    )
                }

                if supportsLED {
                    OverviewLEDControlCard(
                        adminViewModel: viewModel,
                        onOpenTimedTask: {
                            appViewModel.requestNavigation(to: .timedTask)
                        }
                    )
                }

                if supportsUSB {
                    OverviewUSBProtocolCard(adminViewModel: viewModel)
                }

                if !supportsPhysicalSwitch && !supportsOverviewHardwareControls {
                    EmptyInlineStateView(
                        title: "当前设备无额外硬件控制项",
                        systemImage: "switch.2",
                        description: "未检测到可配置的物理拨动开关、散热风扇、LED 指示灯或 USB 协议切换。"
                    )
                }
            }
        }
        .navigationTitle("硬件与外设")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                ToolbarRefreshControls(isRefreshing: isRefreshingAny) {
                    await reloadHardwareSettings()
                }
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            await reloadHardwareSettings()
        }
        .confirmationDialog(
            "开关状态同步确认",
            isPresented: Binding(
                get: { viewModel.pendingSyncConfirmation != nil },
                set: { if !$0 { viewModel.cancelSwitchButtonSync() } }
            ),
            titleVisibility: .visible
        ) {
            Button("立即同步当前拨动开关状态") {
                Task { await viewModel.confirmSwitchButtonSync(sync: true) }
            }
            Button("仅保存映射（不同步状态）") {
                Task { await viewModel.confirmSwitchButtonSync(sync: false) }
            }
            Button("取消", role: .cancel) {
                viewModel.cancelSwitchButtonSync()
            }
        } message: {
            Text("当前拨动开关物理位置与目标服务的运行状态不一致。是否立即将目标服务状态同步至物理开关当前位置？")
        }
    }

    private func reloadHardwareSettings() async {
        let shouldLoadSwitch = supportsPhysicalSwitch
        let shouldLoadControls = supportsOverviewHardwareControls
        let info = appViewModel.systemInfo
        let mode = appViewModel.overview?.systemMode
        let hasUSBPlugin = appViewModel.hasUSBPowerPlugin

        if shouldLoadSwitch && shouldLoadControls {
            async let switchTask: Void = viewModel.loadSwitchButton(systemInfo: info, systemMode: mode)
            async let controlsTask: Void = viewModel.loadOverviewControls(systemInfo: info, hasUSBPowerPlugin: hasUSBPlugin)
            _ = await (switchTask, controlsTask)
        } else if shouldLoadSwitch {
            await viewModel.loadSwitchButton(systemInfo: info, systemMode: mode)
        } else if shouldLoadControls {
            await viewModel.loadOverviewControls(systemInfo: info, hasUSBPowerPlugin: hasUSBPlugin)
        }
    }

    private var reloadTrigger: SystemAdminReloadTrigger {
        SystemAdminReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo,
            hasUSBPowerPlugin: appViewModel.hasUSBPowerPlugin
        )
    }

    private var selectedFuncItem: SwitchButtonFuncItem? {
        viewModel.switchFuncs.first(where: { $0.funcName == viewModel.selectedSwitchFuncDraft })
    }

    private var switchMappingCard: some View {
        SectionCardView(
            title: "侧面物理拨动开关设置",
            systemImage: "switch.2",
            subtitle: "为机身物理拨动开关（\(appViewModel.systemInfo?.hardwareFeature?.switchButton ?? "gpio-465")）绑定快捷控制功能"
        ) {
            VStack(alignment: .leading, spacing: 14) {
                KeyValueRow(
                    label: "当前绑定功能",
                    value: viewModel.displayLabel(forSwitchFunc: viewModel.switchConfig.funcName)
                )
                if let activeSub = viewModel.switchConfig.subFunc, !activeSub.isEmpty {
                    KeyValueRow(
                        label: "当前子功能",
                        value: viewModel.displayLabel(
                            forSwitchSubFunc: activeSub,
                            parentFunc: viewModel.switchConfig.funcName
                        )
                    )
                }

                if let mode = viewModel.currentRouterMode ?? appViewModel.overview?.systemMode, mode != 0 {
                    InlineBannerView(
                        tone: .warning,
                        title: "",
                        message: "当前处于非路由模式（AP / 中继 / WDS），仅支持绑定 Wi-Fi 或 LED 开关"
                    )
                }

                Divider()

                LabeledContent("目标功能") {
                    Picker("目标功能", selection: $viewModel.selectedSwitchFuncDraft) {
                        Text(viewModel.displayLabel(forSwitchFunc: "none")).tag("none")
                        ForEach(viewModel.switchFuncs) { item in
                            Text(viewModel.displayLabel(forSwitchFunc: item.funcName)).tag(item.funcName)
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .onChange(of: viewModel.selectedSwitchFuncDraft) { _, newFunc in
                    viewModel.selectedSwitchSubFuncDraft = viewModel.normalizedSubFunc(
                        for: newFunc,
                        candidate: viewModel.selectedSwitchSubFuncDraft
                    )
                }

                if let subFuncs = selectedFuncItem?.subFunc, !subFuncs.isEmpty {
                    LabeledContent("子功能 / 隧道") {
                        Picker(
                            "子功能 / 隧道",
                            selection: Binding(
                                get: {
                                    if let current = viewModel.selectedSwitchSubFuncDraft,
                                       subFuncs.contains(where: { $0.funcName == current }) {
                                        return current
                                    }
                                    return subFuncs.first?.funcName ?? ""
                                },
                                set: { viewModel.selectedSwitchSubFuncDraft = $0 }
                            )
                        ) {
                            ForEach(subFuncs) { sub in
                                Text(
                                    viewModel.displayLabel(
                                        forSwitchSubFunc: sub.funcName,
                                        parentFunc: viewModel.selectedSwitchFuncDraft
                                    )
                                )
                                .tag(sub.funcName)
                            }
                        }
                        .labelsHidden()
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                }

                if viewModel.selectedSwitchFuncDraft == "repeater" && viewModel.savedRepeaterAPs.isEmpty {
                    InlineBannerView(
                        tone: .warning,
                        title: "",
                        message: "提示：当前尚未保存任何中继 Wi-Fi 热点，启用中继开关前请先在“互联网 → 中继”中添加配置"
                    )
                }

                let hasChanges = viewModel.selectedSwitchFuncDraft != viewModel.switchConfig.funcName
                    || (viewModel.selectedSwitchSubFuncDraft ?? "") != (viewModel.switchConfig.subFunc ?? "")

                HStack {
                    Spacer()
                    SaveActionButton(
                        title: "应用",
                        isSaving: viewModel.isSavingSwitchButton,
                        isDisabled: !hasChanges
                    ) {
                        await viewModel.applySwitchButton(
                            funcName: viewModel.selectedSwitchFuncDraft,
                            subFunc: viewModel.selectedSwitchSubFuncDraft
                        )
                    }
                }
            }
        }
    }
}

// MARK: - Hardware & Peripheral Control Cards

struct OverviewFanControlCard: View {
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

struct OverviewLEDControlCard: View {
    let adminViewModel: SystemAdminViewModel
    var onOpenTimedTask: (() -> Void)? = nil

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

                HStack {
                    Text("关闭后正面指示灯将熄灭，可在“定时任务”中设置自动开关时段。")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    if let onOpenTimedTask {
                        Spacer(minLength: 8)
                        Button("前往定时任务") {
                            onOpenTimedTask()
                        }
                        .buttonStyle(.link)
                        .font(.caption)
                    }
                }
            }
        }
    }
}

struct OverviewUSBProtocolCard: View {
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
                let lowered = current.lowercased()
                let label: String = switch lowered {
                case "usb3.0": "USB 3.0"
                case "usb2.0": "USB 2.0"
                default: current.uppercased()
                }
                StatusBadgeView(
                    text: label,
                    tone: lowered.hasPrefix("usb3") ? .blue : .neutral,
                    systemImage: "cable.connector"
                )
            }
        } content: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Picker("工作协议", selection: $adminViewModel.usbProtocolDraft) {
                        ForEach(options) { option in
                            Text(localizedDisplayString(option.label)).tag(option.value)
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
