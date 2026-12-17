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
            loadingMessage: L10n.System.Hardware.loadingHardwareAndPeripheralSettings,
            retryAction: {
                await reloadHardwareSettings()
            }
        ) {
            PageScrollContainer(maxWidth: .standard, spacing: 18) {
                if supportsPhysicalSwitch {
                    if let error = viewModel.switchButtonErrorMessage, !viewModel.hasLoadedSwitchButton {
                        InlineBannerView(tone: .critical, title: L10n.System.Hardware.failedToLoadToggleSwitch, message: error)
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
                        title: L10n.System.Hardware.noAdditionalHardwareControlsDevice,
                        systemImage: "switch.2",
                        description: L10n.System.Hardware.noConfigurablePhysicalToggleSwitch
                    )
                }
            }
        }
        .navigationTitle(L10n.Common.hardwarePeripherals)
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
            L10n.System.Hardware.confirmSwitchStateSync,
            isPresented: Binding(
                get: { viewModel.pendingSyncConfirmation != nil },
                set: { if !$0 { viewModel.cancelSwitchButtonSync() } }
            ),
            titleVisibility: .visible
        ) {
            Button(L10n.System.Hardware.syncToggleSwitchStateNow) {
                Task { await viewModel.confirmSwitchButtonSync(sync: true) }
            }
            Button(L10n.System.Hardware.saveMappingOnlyNoStatus) {
                Task { await viewModel.confirmSwitchButtonSync(sync: false) }
            }
            Button(L10n.Common.cancel, role: .cancel) {
                viewModel.cancelSwitchButtonSync()
            }
        } message: {
            Text(L10n.System.Hardware.physicalToggleSwitchPositionDoes)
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
            title: L10n.System.Hardware.physicalToggleSwitchSettings,
            systemImage: "switch.2",
            subtitle: L10n.System.Hardware.assignQuickToggleActionPhysical(appViewModel.systemInfo?.hardwareFeature?.switchButton ?? "gpio-465")
        ) {
            VStack(alignment: .leading, spacing: 14) {
                KeyValueRow(
                    label: L10n.System.Hardware.currentAssignedAction,
                    value: viewModel.displayLabel(forSwitchFunc: viewModel.switchConfig.funcName)
                )
                if let activeSub = viewModel.switchConfig.subFunc, !activeSub.isEmpty {
                    KeyValueRow(
                        label: L10n.System.Hardware.currentSubFeature,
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
                        message: L10n.System.Hardware.nonRouterModeApRepeater
                    )
                }

                Divider()

                LabeledContent(L10n.System.Hardware.targetFunction) {
                    Picker(L10n.System.Hardware.targetFunction, selection: $viewModel.selectedSwitchFuncDraft) {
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
                    LabeledContent(L10n.System.Hardware.subFeatureTunnel) {
                        Picker(
                            L10n.System.Hardware.subFeatureTunnel,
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
                        message: L10n.System.Hardware.noteNoRepeaterWifiNetworks
                    )
                }

                let hasChanges = viewModel.selectedSwitchFuncDraft != viewModel.switchConfig.funcName
                    || (viewModel.selectedSwitchSubFuncDraft ?? "") != (viewModel.switchConfig.subFunc ?? "")

                HStack {
                    Spacer()
                    SaveActionButton(
                        title: L10n.Common.apply,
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

        SectionCardView(title: L10n.Common.coolingFan, systemImage: "fanblades", compact: true) {
            HStack(spacing: 5) {
                Text(L10n.verbatim("\(adminViewModel.fanStatus?.speed ?? 0) RPM"))
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                StatusBadgeView(
                    text: adminViewModel.fanStatus?.status == true ? L10n.Common.running : L10n.System.Hardware.stopped,
                    tone: adminViewModel.fanStatus?.status == true ? .positive : .neutral
                )
            }
        } content: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text(L10n.System.Hardware.startThreshold)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(L10n.verbatim("\(clampedTemp) °C"))
                        .font(.caption.weight(.medium))
                        .monospacedDigit()
                    Spacer()
                    SaveActionButton(
                        title: L10n.Common.apply,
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
                        message: L10n.System.Hardware.thresholdCFanMayRun(warnTemp)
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
        SectionCardView(title: L10n.System.Hardware.ledIndicator, systemImage: "lightbulb", compact: true) {
            Toggle(
                L10n.System.Hardware.enableDeviceLedIndicators,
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
                        Text(L10n.Common.timerSwitch)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        StatusBadgeView(
                            text: timer.enable
                                ? L10n.System.Hardware.enabled(timer.turnonHour, timer.turnonMin, timer.turnoffHour, timer.turnoffMin)
                                : L10n.Common.disabledV2,
                            tone: timer.enable ? .accent : .neutral,
                            systemImage: timer.enable ? "clock" : nil
                        )
                    }
                }

                HStack {
                    Text(L10n.System.Hardware.whenTurnedOffFrontLed)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    if let onOpenTimedTask {
                        Spacer(minLength: 8)
                        Button(L10n.System.Hardware.goToScheduledTasks) {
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

        SectionCardView(title: L10n.System.Hardware.usbPortMode, systemImage: "cable.connector", compact: true) {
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
                    Picker(L10n.System.Hardware.operatingProtocol, selection: $adminViewModel.usbProtocolDraft) {
                        ForEach(options) { option in
                            Text(option.label).tag(option.value)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .controlSize(.small)

                    SaveActionButton(
                        title: L10n.Common.switchAction,
                        isSaving: adminViewModel.isSavingUSB,
                        isDisabled: adminViewModel.usbProtocolDraft.isEmpty
                            || adminViewModel.usbProtocolDraft == adminViewModel.usbConfig?.protocolType
                    ) {
                        showUSBSwitchConfirmation = true
                    }
                    .controlSize(.small)
                }

                Text(L10n.System.Hardware.usb30OffersHigher)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .confirmationDialog(
            L10n.System.Hardware.switchUsbPortMode,
            isPresented: $showUSBSwitchConfirmation,
            titleVisibility: .visible
        ) {
            Button(L10n.Common.switchLabel, role: .destructive) {
                Task {
                    await adminViewModel.saveUSBProtocol(adminViewModel.usbProtocolDraft)
                }
            }
            Button(L10n.Common.cancel, role: .cancel) {}
        } message: {
            Text(L10n.System.Hardware.switchingBetweenUsb20)
        }
    }
}
