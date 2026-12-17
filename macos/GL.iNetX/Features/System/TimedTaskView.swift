import SwiftUI

struct TimedTaskView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: SystemAdminViewModel

    private let weekdayLabels: [(Int, String)] = [
        (0, L10n.Common.sun),
        (1, L10n.Common.mon),
        (2, L10n.Common.tue),
        (3, L10n.Common.wed),
        (4, L10n.Common.thu),
        (5, L10n.Common.fri),
        (6, L10n.Common.sat)
    ]

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingTimedTasks && !viewModel.hasLoadedTimedTasks,
            errorMessage: viewModel.hasLoadedTimedTasks ? nil : viewModel.timedTasksErrorMessage,
            loadingMessage: L10n.System.Time.loadingScheduledTasks,
            retryAction: { await viewModel.loadTimedTasks(systemInfo: appViewModel.systemInfo) }
        ) {
            PageScrollContainer(maxWidth: .standard, spacing: 18) {
                if appViewModel.systemInfo?.supportsLED != false {
                    ledTimerCard
                }
                rebootTimerCard
                wifiTimerCard
            }
        }
        .navigationTitle(L10n.Common.scheduledTasks)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                ToolbarRefreshControls(isRefreshing: viewModel.isLoadingTimedTasks) {
                    await viewModel.loadTimedTasks(systemInfo: appViewModel.systemInfo)
                }
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            await viewModel.loadTimedTasks(systemInfo: appViewModel.systemInfo)
        }
    }

    private var reloadTrigger: SystemAdminReloadTrigger {
        SystemAdminReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo,
            hasUSBPowerPlugin: appViewModel.hasUSBPowerPlugin
        )
    }

    // MARK: - LED Schedule Card

    private var ledTimerCard: some View {
        SectionCardView(
            title: L10n.System.Time.ledSchedule,
            systemImage: "lightbulb.led",
            subtitle: L10n.System.Time.automaticallyTurnDeviceLedsOff,
            showsContent: viewModel.ledTimerConfigDraft.enable,
            headerAccessory: {
                HStack(spacing: 8) {
                    if viewModel.isSavingLEDTimer {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Toggle(
                        L10n.System.Time.enableLedSchedule,
                        isOn: Binding(
                            get: { viewModel.ledTimerConfigDraft.enable },
                            set: { newValue in
                                viewModel.ledTimerConfigDraft.enable = newValue
                                if !newValue && viewModel.ledTimerConfig?.enable == true {
                                    let draft = viewModel.ledTimerConfigDraft
                                    Task {
                                        let ok = await viewModel.saveLEDTimer(draft)
                                        if !ok, let saved = viewModel.ledTimerConfig {
                                            viewModel.ledTimerConfigDraft = saved
                                        }
                                    }
                                }
                            }
                        )
                    )
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .disabled(viewModel.isSavingLEDTimer)
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 12) {
                FlowLayout(spacing: 16) {
                    DatePicker(
                        L10n.System.Time.startTime,
                        selection: Binding(
                            get: {
                                SystemAdminValidation.dateFromHourMinute(
                                    hour: viewModel.ledTimerConfigDraft.turnonHour,
                                    min: viewModel.ledTimerConfigDraft.turnonMin
                                )
                            },
                            set: { newDate in
                                let parts = SystemAdminValidation.hourMinuteStrings(from: newDate)
                                viewModel.ledTimerConfigDraft.turnonHour = parts.hour
                                viewModel.ledTimerConfigDraft.turnonMin = parts.min
                            }
                        ),
                        displayedComponents: .hourAndMinute
                    )

                    DatePicker(
                        L10n.System.Time.turnOffTime,
                        selection: Binding(
                            get: {
                                SystemAdminValidation.dateFromHourMinute(
                                    hour: viewModel.ledTimerConfigDraft.turnoffHour,
                                    min: viewModel.ledTimerConfigDraft.turnoffMin
                                )
                            },
                            set: { newDate in
                                let parts = SystemAdminValidation.hourMinuteStrings(from: newDate)
                                viewModel.ledTimerConfigDraft.turnoffHour = parts.hour
                                viewModel.ledTimerConfigDraft.turnoffMin = parts.min
                            }
                        ),
                        displayedComponents: .hourAndMinute
                    )
                }

                weekdayPicker(selection: $viewModel.ledTimerConfigDraft.week)

                if !viewModel.ledTimerConfigDraft.hasDistinctOnOffTimes {
                    InlineBannerView(tone: .critical, title: "", message: L10n.System.Time.timeOffTimeCannotSame)
                }

                HStack {
                    Spacer()
                    SaveActionButton(
                        title: L10n.System.Time.saveLedSchedule,
                        isSaving: viewModel.isSavingLEDTimer,
                        isDisabled: !viewModel.ledTimerConfigDraft.hasDistinctOnOffTimes
                            || viewModel.ledTimerConfigDraft.week.isEmpty
                    ) {
                        await viewModel.saveLEDTimer(viewModel.ledTimerConfigDraft)
                    }
                }
            }
        }
    }

    // MARK: - Reboot Schedule Card

    private var rebootTimerCard: some View {
        SectionCardView(
            title: L10n.Common.scheduledReboot,
            systemImage: "arrow.clockwise.circle",
            subtitle: L10n.System.Time.automaticallyRebootRouterScheduleMaintain,
            showsContent: viewModel.rebootTimerConfigDraft.enable,
            headerAccessory: {
                HStack(spacing: 8) {
                    if viewModel.isSavingRebootTimer {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Toggle(
                        L10n.System.Time.enableScheduledReboot,
                        isOn: Binding(
                            get: { viewModel.rebootTimerConfigDraft.enable },
                            set: { newValue in
                                viewModel.rebootTimerConfigDraft.enable = newValue
                                if !newValue && viewModel.rebootTimerConfig?.enable == true {
                                    let draft = viewModel.rebootTimerConfigDraft
                                    Task {
                                        let ok = await viewModel.saveRebootTimer(draft)
                                        if !ok, let saved = viewModel.rebootTimerConfig {
                                            viewModel.rebootTimerConfigDraft = saved
                                        }
                                    }
                                }
                            }
                        )
                    )
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .disabled(viewModel.isSavingRebootTimer)
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 12) {
                DatePicker(
                    L10n.System.Time.rebootTime,
                    selection: Binding(
                        get: {
                            SystemAdminValidation.dateFromHourMinute(
                                hour: viewModel.rebootTimerConfigDraft.hour,
                                min: viewModel.rebootTimerConfigDraft.min
                            )
                        },
                        set: { newDate in
                            let parts = SystemAdminValidation.hourMinuteStrings(from: newDate)
                            viewModel.rebootTimerConfigDraft.hour = parts.hour
                            viewModel.rebootTimerConfigDraft.min = parts.min
                        }
                    ),
                    displayedComponents: .hourAndMinute
                )

                weekdayPicker(selection: $viewModel.rebootTimerConfigDraft.week)

                HStack {
                    Spacer()
                    SaveActionButton(
                        title: L10n.System.Time.saveScheduledReboot,
                        isSaving: viewModel.isSavingRebootTimer,
                        isDisabled: viewModel.rebootTimerConfigDraft.week.isEmpty
                    ) {
                        await viewModel.saveRebootTimer(viewModel.rebootTimerConfigDraft)
                    }
                }
            }
        }
    }

    // MARK: - Wi-Fi Schedule Card (2.4G / 5G / MLD)

    private var wifiTimerCard: some View {
        SectionCardView(
            title: L10n.System.Time.wifiSchedule,
            systemImage: "wifi",
            subtitle: L10n.System.Time.manageScheduledOffScheduledTx
        ) {
            VStack(alignment: .leading, spacing: 14) {
                if viewModel.wifiBandTimerDrafts.isEmpty {
                    Text(L10n.System.Time.deviceReturnedNoConfigurableWifi)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach($viewModel.wifiBandTimerDrafts) { $bandDraft in
                        wifiBandTimerCard(band: $bandDraft)
                    }

                    HStack {
                        Spacer()
                        SaveActionButton(
                            title: L10n.System.Time.saveWifiSchedule,
                            isSaving: viewModel.isSavingWiFiTimer,
                            isDisabled: hasInvalidWiFiTimer
                        ) {
                            await viewModel.saveWiFiTimer(viewModel.wifiBandTimerDrafts)
                        }
                    }
                }
            }
        }
    }

    private var hasInvalidWiFiTimer: Bool {
        viewModel.wifiBandTimerDrafts.contains { band in
            if band.isPowerSwitchActive {
                if band.powerSwitch.enable
                    && (!band.powerSwitch.hasDistinctTimesWhenEnabled || band.powerSwitch.week.isEmpty) {
                    return true
                }
            } else {
                if band.turnOnOff.enable
                    && (!band.turnOnOff.hasDistinctTimesWhenEnabled || band.turnOnOff.week.isEmpty) {
                    return true
                }
                if let guest = band.guestTurnOnOff, guest.enable,
                   !guest.hasDistinctTimesWhenEnabled || guest.week.isEmpty {
                    return true
                }
            }
            return false
        }
    }

    @ViewBuilder
    private func wifiBandTimerCard(band: Binding<WiFiBandTimerDraft>) -> some View {
        let value = band.wrappedValue
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(value.bandDisplayName)
                    .font(.subheadline.weight(.semibold))
                StatusBadgeView(
                    text: value.isPowerSwitchActive ? L10n.System.Time.powerControl : L10n.Common.timerSwitch,
                    tone: .neutral
                )
                Spacer()
                if value.isPowerSwitchActive {
                    Toggle(L10n.Common.enable, isOn: band.powerSwitch.enable)
                        .labelsHidden()
                        .toggleStyle(.switch)
                } else {
                    Toggle(L10n.Common.enable, isOn: band.turnOnOff.enable)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }
            }

            if value.supportsPowerSwitch {
                Picker(L10n.System.Time.mode, selection: band.activeFunc) {
                    ForEach(WiFiTimerFunc.allCases, id: \.rawValue) { mode in
                        Text(mode.label).tag(mode.rawValue)
                    }
                }
                .pickerStyle(.segmented)
            } else if value.isMLD {
                Text(L10n.System.Time.mldBandOnlySupportsScheduled)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if value.isPowerSwitchActive {
                if value.powerSwitch.enable {
                    FlowLayout(spacing: 16) {
                        DatePicker(
                            L10n.System.Time.powerSwitchTime,
                            selection: Binding(
                                get: {
                                    SystemAdminValidation.dateFromHourMinute(
                                        hour: value.powerSwitch.switchHour,
                                        min: value.powerSwitch.switchMin
                                    )
                                },
                                set: { newDate in
                                    let parts = SystemAdminValidation.hourMinuteStrings(from: newDate)
                                    band.wrappedValue.powerSwitch.switchHour = parts.hour
                                    band.wrappedValue.powerSwitch.switchMin = parts.min
                                }
                            ),
                            displayedComponents: .hourAndMinute
                        )

                        Picker(L10n.System.Time.targetPower, selection: band.powerSwitch.switchPower) {
                            ForEach(WiFiPowerLevel.allCases, id: \.rawValue) { level in
                                Text(level.rawValue).tag(level.rawValue)
                            }
                        }
                        .frame(maxWidth: 160)
                    }

                    FlowLayout(spacing: 16) {
                        DatePicker(
                            L10n.System.Time.powerRestoreTime,
                            selection: Binding(
                                get: {
                                    SystemAdminValidation.dateFromHourMinute(
                                        hour: value.powerSwitch.restoreHour,
                                        min: value.powerSwitch.restoreMin
                                    )
                                },
                                set: { newDate in
                                    let parts = SystemAdminValidation.hourMinuteStrings(from: newDate)
                                    band.wrappedValue.powerSwitch.restoreHour = parts.hour
                                    band.wrappedValue.powerSwitch.restoreMin = parts.min
                                }
                            ),
                            displayedComponents: .hourAndMinute
                        )

                        Picker(L10n.System.Time.restorePower, selection: band.powerSwitch.restorePower) {
                            ForEach(WiFiPowerLevel.allCases, id: \.rawValue) { level in
                                Text(level.rawValue).tag(level.rawValue)
                            }
                        }
                        .frame(maxWidth: 160)
                    }

                    weekdayPicker(selection: band.powerSwitch.week)

                    if !value.powerSwitch.hasDistinctTimesWhenEnabled {
                        InlineBannerView(tone: .critical, title: "", message: L10n.System.Time.startEndTimesCannotSame)
                    }
                }
            } else {
                if value.turnOnOff.enable {
                    FlowLayout(spacing: 16) {
                        DatePicker(
                            L10n.System.Time.startTime,
                            selection: Binding(
                                get: {
                                    SystemAdminValidation.dateFromHourMinute(
                                        hour: value.turnOnOff.turnonHour,
                                        min: value.turnOnOff.turnonMin
                                    )
                                },
                                set: { newDate in
                                    let parts = SystemAdminValidation.hourMinuteStrings(from: newDate)
                                    band.wrappedValue.turnOnOff.turnonHour = parts.hour
                                    band.wrappedValue.turnOnOff.turnonMin = parts.min
                                }
                            ),
                            displayedComponents: .hourAndMinute
                        )

                        DatePicker(
                            L10n.System.Time.turnOffTime,
                            selection: Binding(
                                get: {
                                    SystemAdminValidation.dateFromHourMinute(
                                        hour: value.turnOnOff.turnoffHour,
                                        min: value.turnOnOff.turnoffMin
                                    )
                                },
                                set: { newDate in
                                    let parts = SystemAdminValidation.hourMinuteStrings(from: newDate)
                                    band.wrappedValue.turnOnOff.turnoffHour = parts.hour
                                    band.wrappedValue.turnOnOff.turnoffMin = parts.min
                                }
                            ),
                            displayedComponents: .hourAndMinute
                        )
                    }

                    weekdayPicker(selection: band.turnOnOff.week)

                    if !value.turnOnOff.hasDistinctTimesWhenEnabled {
                        InlineBannerView(tone: .critical, title: "", message: L10n.System.Time.startEndTimesCannotSame)
                    }
                }

                if let guestPreset = value.guestTurnOnOff {
                    Divider()
                    HStack {
                        Text(L10n.System.Time.guestWifiSchedule)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Toggle(
                            L10n.System.Time.enableGuestWifiSchedule,
                            isOn: Binding(
                                get: { band.wrappedValue.guestTurnOnOff?.enable ?? false },
                                set: { band.wrappedValue.guestTurnOnOff?.enable = $0 }
                            )
                        )
                        .labelsHidden()
                        .toggleStyle(.switch)
                    }

                    if guestPreset.enable {
                        FlowLayout(spacing: 16) {
                            DatePicker(
                                L10n.System.Time.startTime,
                                selection: Binding(
                                    get: {
                                        SystemAdminValidation.dateFromHourMinute(
                                            hour: guestPreset.turnonHour,
                                            min: guestPreset.turnonMin
                                        )
                                    },
                                    set: { newDate in
                                        let parts = SystemAdminValidation.hourMinuteStrings(from: newDate)
                                        band.wrappedValue.guestTurnOnOff?.turnonHour = parts.hour
                                        band.wrappedValue.guestTurnOnOff?.turnonMin = parts.min
                                    }
                                ),
                                displayedComponents: .hourAndMinute
                            )

                            DatePicker(
                                L10n.System.Time.turnOffTime,
                                selection: Binding(
                                    get: {
                                        SystemAdminValidation.dateFromHourMinute(
                                            hour: guestPreset.turnoffHour,
                                            min: guestPreset.turnoffMin
                                        )
                                    },
                                    set: { newDate in
                                        let parts = SystemAdminValidation.hourMinuteStrings(from: newDate)
                                        band.wrappedValue.guestTurnOnOff?.turnoffHour = parts.hour
                                        band.wrappedValue.guestTurnOnOff?.turnoffMin = parts.min
                                    }
                                ),
                                displayedComponents: .hourAndMinute
                            )
                        }

                        weekdayPicker(
                            selection: Binding(
                                get: { band.wrappedValue.guestTurnOnOff?.week ?? [0, 1, 2, 3, 4, 5, 6] },
                                set: { band.wrappedValue.guestTurnOnOff?.week = $0 }
                            )
                        )

                        if !guestPreset.hasDistinctTimesWhenEnabled {
                            InlineBannerView(tone: .critical, title: "", message: L10n.System.Time.guestWifiStartEndTimes)
                        }
                    }
                }
            }
        }
        .padding(12)
        .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
    }

    private func weekdayPicker(selection: Binding<[Int]>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            FlowLayout(spacing: 6) {
                Text(L10n.System.Time.repeatInterval)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.top, 4)
                ForEach(weekdayLabels, id: \.0) { day, title in
                    let isSelected = selection.wrappedValue.contains(day)
                    Button(title) {
                        var current = Set(selection.wrappedValue)
                        if isSelected {
                            current.remove(day)
                        } else {
                            current.insert(day)
                        }
                        selection.wrappedValue = current.sorted()
                    }
                    .buttonStyle(.bordered)
                    .tint(isSelected ? .accentColor : .secondary)
                    .controlSize(.small)
                }
            }
            if selection.wrappedValue.isEmpty {
                Text(L10n.System.Time.selectAtLeastOneDay)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
    }
}
