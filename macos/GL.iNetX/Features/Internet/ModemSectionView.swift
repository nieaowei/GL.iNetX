import SwiftUI

struct ModemSectionView: View {
    private static let hourLabels: [String] = (0..<24).map { String(format: "%02d", $0) }
    private static let minuteLabels: [String] = (0..<60).map { String(format: "%02d", $0) }

    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: InternetViewModel

    @State private var pinInput = ""
    @State private var atCommandInput = "AT+CSQ"
    @State private var newProfileName = ""
    @State private var newProfileAPN = ""
    @State private var showTrafficSettings = false
    @State private var showFailoverSettings = false
    @State private var showTools = false
    @State private var showDisconnectConfirmation = false
    @State private var showClearTrafficConfirmation = false
    @State private var deletingProfile: ModemProfile?
    @State private var showRebootModemConfirmation = false

    private var modem: ModemDeviceInfo? { viewModel.activeUSBModem }
    private var sim: ModemSimCardInfo? { viewModel.activeUSBModemSlot }

    private var isModemConnected: Bool {
        guard let modem else { return false }
        return (sim?.dialStatus ?? modem.status) == 1
    }

    private var isTrafficHidden: Bool {
        appViewModel.systemInfo?.hiddenFeatures?.contains("modem_traffic") == true
    }

    var body: some View {
        SectionCardView(
            title: L10n.Internet.Modem.usbCellularModem,
            systemImage: "antenna.radiowaves.left.and.right",
            subtitle: L10n.Internet.Modem.manageConnectedUsbCellularModems,
            headerAccessory: {
                if modem != nil {
                    HStack(spacing: 8) {
                        StatusBadgeView(
                            text: isModemConnected ? L10n.Common.connected : L10n.Common.disconnected,
                            tone: isModemConnected ? .positive : .neutral
                        )
                        if let carrier = sim?.carrier, !carrier.isEmpty {
                            StatusBadgeView(text: carrier, tone: .accent)
                        }
                    }
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 14) {
                if let modem {
                    if viewModel.attachedUSBModems.count > 1 {
                        Picker(
                            L10n.Internet.Modem.usbModem,
                            selection: Binding(
                                get: { viewModel.selectedModemBus },
                                set: { bus in
                                    Task { await viewModel.selectModem(bus: bus) }
                                }
                            )
                        ) {
                            ForEach(viewModel.attachedUSBModems) { item in
                                let title = "\(item.vendor ?? "") \(item.name ?? item.bus)".trimmingCharacters(in: .whitespaces)
                                Text(L10n.verbatim("\(title) (\(item.bus))")).tag(item.bus)
                            }
                        }
                    }

                    if viewModel.activeUSBModemPhysicalSims.count > 1 {
                        Picker(
                            L10n.Internet.Modem.simSlot,
                            selection: Binding(
                                get: { viewModel.selectedModemSlot },
                                set: { slot in
                                    Task { await viewModel.selectModemSlot(slot) }
                                }
                            )
                        ) {
                            ForEach(viewModel.activeUSBModemPhysicalSims) { card in
                                Text(L10n.Internet.Modem.simSlotFormatted(card.slot + 1)).tag(card.slot)
                            }
                        }
                        .pickerStyle(.segmented)
                    }

                    HStack {
                        Spacer()
                        if viewModel.isRunningModemAction {
                            ProgressView().controlSize(.small)
                        }
                        if isModemConnected {
                            Button(L10n.Internet.Modem.disconnect) {
                                showDisconnectConfirmation = true
                            }
                            .buttonStyle(.bordered)
                            .disabled(viewModel.isRunningModemAction)
                        } else {
                            Button(L10n.Common.connect) {
                                Task { await viewModel.connectModem() }
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(viewModel.isRunningModemAction)
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        KeyValueRow(label: L10n.Internet.Modem.usbBus, value: modem.bus, monospaced: true)
                        if let name = modem.name, !name.isEmpty {
                            KeyValueRow(label: L10n.Internet.Modem.deviceModel, value: "\(modem.vendor ?? "") \(name)".trimmingCharacters(in: .whitespaces))
                        }
                        if let iccid = sim?.iccid, !iccid.isEmpty {
                            KeyValueRow(label: "SIM ICCID", value: iccid, monospaced: true)
                        }
                        if let total = sim?.trafficTotal?.value {
                            KeyValueRow(label: L10n.Internet.Modem.dataUsed, value: VPNValidation.formatBytes(total), monospaced: true)
                        }
                    }
                    .padding(10)
                    .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 8))

                    if sim?.status == 2 {
                        HStack(spacing: 8) {
                            RevealableSecureField(L10n.Internet.Modem.enterSimPinToUnlock, text: $pinInput, prompt: L10n.Internet.Modem.enterSimPinToUnlock)
                            Button(L10n.Internet.Modem.unlockPin) {
                                Task {
                                    if await viewModel.unlockModemSimPin(pinInput) {
                                        pinInput = ""
                                    }
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(
                                viewModel.isRunningModemAction
                                    || pinInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            )
                        }
                    }

                    Divider()

                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                        GridRow {
                            Text(L10n.verbatim("APN"))
                                .foregroundStyle(.secondary)
                                .frame(width: 110, alignment: .leading)
                            TextField(L10n.Internet.Modem.carrierApn, text: $viewModel.modemFormAPN)
                                .textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text(L10n.Internet.Modem.dialNumber)
                                .foregroundStyle(.secondary)
                            TextField(L10n.verbatim("*99#"), text: $viewModel.modemFormDialNumber)
                                .textFieldStyle(.roundedBorder)
                                .monospaced()
                        }
                        GridRow {
                            Text(L10n.Internet.Modem.dialProtocol)
                                .foregroundStyle(.secondary)
                            Picker(L10n.verbatim(""), selection: $viewModel.modemFormProtocol) {
                                Text(L10n.verbatim("QCM")).tag("qcm")
                                Text(L10n.verbatim("QMI")).tag("qmi")
                                Text(L10n.verbatim("MBIM")).tag("mbim")
                                Text(L10n.verbatim("ECM")).tag("ecm")
                                Text(L10n.verbatim("NCM")).tag("ncm")
                            }
                            .labelsHidden()
                        }
                        GridRow {
                            Text(L10n.Internet.Modem.authentication)
                                .foregroundStyle(.secondary)
                            Picker(L10n.verbatim(""), selection: $viewModel.modemFormAuth) {
                                Text(L10n.Common.none).tag("none")
                                Text(L10n.verbatim("PAP")).tag("pap")
                                Text(L10n.verbatim("CHAP")).tag("chap")
                                Text(L10n.verbatim("PAP/CHAP")).tag("both")
                            }
                            .labelsHidden()
                        }
                        if viewModel.modemFormAuth != "none" {
                            GridRow {
                                Text(L10n.Common.username)
                                    .foregroundStyle(.secondary)
                                TextField(L10n.Internet.optional, text: $viewModel.modemFormUsername)
                                    .textFieldStyle(.roundedBorder)
                            }
                            GridRow {
                                Text(L10n.Common.password)
                                    .foregroundStyle(.secondary)
                                RevealableSecureField(L10n.Internet.optional, text: $viewModel.modemFormPassword, prompt: L10n.Internet.optional)
                            }
                        }
                        GridRow {
                            Text(L10n.Internet.Modem.ipType)
                                .foregroundStyle(.secondary)
                            Picker(L10n.verbatim(""), selection: $viewModel.modemFormIPType) {
                                Text(L10n.verbatim("IPv4 & IPv6")).tag(0)
                                Text(L10n.Common.ipv4Only).tag(1)
                                Text(L10n.Common.ipv6Only).tag(2)
                            }
                            .labelsHidden()
                        }
                        GridRow {
                            Text(L10n.verbatim("TTL"))
                                .foregroundStyle(.secondary)
                            TextField(L10n.Internet.leaveBlankDefault1255, text: $viewModel.modemFormTTL)
                                .textFieldStyle(.roundedBorder)
                                .monospacedDigit()
                        }
                        GridRow {
                            Text(L10n.verbatim("IPv6 HL"))
                                .foregroundStyle(.secondary)
                            TextField(L10n.Internet.leaveBlankDefault1255, text: $viewModel.modemFormHL)
                                .textFieldStyle(.roundedBorder)
                                .monospacedDigit()
                        }
                        GridRow {
                            Text(L10n.verbatim("MTU"))
                                .foregroundStyle(.secondary)
                            TextField(L10n.Internet.leaveBlankDefault5769200, text: $viewModel.modemFormMTU)
                                .textFieldStyle(.roundedBorder)
                                .monospacedDigit()
                        }
                    }

                    Toggle(L10n.Internet.Modem.allowDataRoaming, isOn: $viewModel.modemFormRoaming)

                    HStack {
                        Spacer()
                        SaveActionButton(title: L10n.Internet.Modem.saveSimSettings, isSaving: viewModel.isRunningModemAction) {
                            await viewModel.saveModemSimConfig()
                        }
                    }

                    if !isTrafficHidden {
                        DisclosureGroup(L10n.Internet.Modem.flowStatisticsQuotaSettings, isExpanded: $showTrafficSettings) {
                            VStack(alignment: .leading, spacing: 12) {
                                HStack {
                                    KeyValueRow(
                                        label: L10n.Internet.Modem.dataUsed,
                                        value: VPNValidation.formatBytes(viewModel.modemTrafficUsedBytes),
                                        monospaced: true
                                    )
                                    Button(L10n.Internet.Modem.resetUsedTraffic, role: .destructive) {
                                        showClearTrafficConfirmation = true
                                    }
                                    .buttonStyle(.bordered)
                                    .disabled(viewModel.isRunningModemAction)
                                }

                                Toggle(L10n.Internet.Modem.saveTrafficStatsToFlash, isOn: $viewModel.modemTrafficSaveToFlash)
                                Toggle(L10n.Internet.Modem.enableMonthlyPeriodicDataLimit, isOn: $viewModel.modemTrafficLimitEnabled)

                                if viewModel.modemTrafficLimitEnabled {
                                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                                        GridRow {
                                            Text(L10n.Internet.Modem.quotaThreshold)
                                                .foregroundStyle(.secondary)
                                                .frame(width: 110, alignment: .leading)
                                            HStack(spacing: 8) {
                                                TextField(L10n.verbatim("1–99999"), text: $viewModel.modemTrafficThreshold)
                                                    .textFieldStyle(.roundedBorder)
                                                    .monospacedDigit()
                                                Picker(L10n.Internet.Modem.unit, selection: $viewModel.modemTrafficUnit) {
                                                    Text(L10n.verbatim("KB")).tag("KB")
                                                    Text(L10n.verbatim("MB")).tag("MB")
                                                    Text(L10n.verbatim("GB")).tag("GB")
                                                }
                                                .labelsHidden()
                                                .frame(width: 80)
                                            }
                                        }
                                        GridRow {
                                            Text(L10n.Internet.Modem.resetCycle)
                                                .foregroundStyle(.secondary)
                                            Picker(L10n.Internet.Modem.resetCycle, selection: $viewModel.modemTrafficResetPeriod) {
                                                Text(L10n.Internet.Modem.daily).tag("day")
                                                Text(L10n.Internet.Modem.weekly).tag("week")
                                                Text(L10n.Internet.Modem.monthly).tag("month")
                                                Text(L10n.Internet.Modem.quarterly).tag("season")
                                                Text(L10n.Internet.Modem.yearly).tag("year")
                                            }
                                            .labelsHidden()
                                        }
                                        if viewModel.modemTrafficResetPeriod == "season"
                                            || viewModel.modemTrafficResetPeriod == "year" {
                                            GridRow {
                                                Text(L10n.Internet.Modem.resetMonth)
                                                    .foregroundStyle(.secondary)
                                                TextField(L10n.verbatim("1–12"), text: $viewModel.modemTrafficResetMonth)
                                                    .textFieldStyle(.roundedBorder)
                                            }
                                        }
                                        if viewModel.modemTrafficResetPeriod != "day" {
                                            GridRow {
                                                Text(viewModel.modemTrafficResetPeriod == "week" ? L10n.Internet.Modem.resetWeekday : L10n.Internet.Modem.resetDay)
                                                    .foregroundStyle(.secondary)
                                                TextField(
                                                    viewModel.modemTrafficResetPeriod == "week" ? L10n.verbatim("1–7") : L10n.verbatim("1–31"),
                                                    text: $viewModel.modemTrafficResetDay
                                                )
                                                .textFieldStyle(.roundedBorder)
                                            }
                                        }
                                        GridRow {
                                            Text(L10n.Internet.Modem.resetHour)
                                                .foregroundStyle(.secondary)
                                            TextField(L10n.verbatim("0–23"), text: $viewModel.modemTrafficResetHour)
                                                .textFieldStyle(.roundedBorder)
                                        }
                                    }
                                }

                                HStack {
                                    Spacer()
                                    SaveActionButton(title: L10n.Internet.Modem.saveTrafficSettings, isSaving: viewModel.isRunningModemAction) {
                                        await viewModel.saveModemTrafficConfigFromForm()
                                    }
                                }
                            }
                            .padding(.top, 8)
                        }
                    }

                    if viewModel.activeUSBModemPhysicalSims.count > 1 || viewModel.modemSlotFailoverConfig != nil {
                        DisclosureGroup(L10n.Internet.Modem.dualSimFailoverPolicy, isExpanded: $showFailoverSettings) {
                            VStack(alignment: .leading, spacing: 12) {
                                Toggle(L10n.Internet.Modem.enableSimSlotFailover, isOn: $viewModel.modemFailoverEnabled)

                                if viewModel.modemFailoverEnabled {
                                    if !viewModel.modemFailoverSlotPriority.isEmpty {
                                        VStack(alignment: .leading, spacing: 6) {
                                            Text(L10n.Internet.Modem.slotPriorityHigherItemsHave)
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                            ForEach(Array(viewModel.modemFailoverSlotPriority.enumerated()), id: \.element) { index, slot in
                                                HStack {
                                                    Text(L10n.Internet.Modem.simSlotV2(index + 1, slot + 1))
                                                        .font(.callout)
                                                    Spacer()
                                                    Button {
                                                        viewModel.moveModemFailoverSlot(slot: slot, delta: -1)
                                                    } label: {
                                                        Image(systemName: "arrow.up")
                                                    }
                                                    .buttonStyle(.bordered)
                                                    .accessibilityLabel(L10n.Internet.Modem.moveSimSlotPriorityUp)
                                                    .disabled(index == 0)

                                                    Button {
                                                        viewModel.moveModemFailoverSlot(slot: slot, delta: 1)
                                                    } label: {
                                                        Image(systemName: "arrow.down")
                                                    }
                                                    .buttonStyle(.bordered)
                                                    .accessibilityLabel(L10n.Internet.Modem.moveSimSlotPriorityDown)
                                                    .disabled(index == viewModel.modemFailoverSlotPriority.count - 1)
                                                }
                                                .padding(.horizontal, 10)
                                                .padding(.vertical, 6)
                                                .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 6))
                                            }
                                        }
                                    }

                                    Toggle(L10n.Internet.Modem.scheduledPreferredSlotRecovery, isOn: $viewModel.modemFailoverTimingEnabled)

                                    if viewModel.modemFailoverTimingEnabled {
                                        HStack(spacing: 10) {
                                            Text(L10n.Internet.Modem.restoreTime)
                                                .foregroundStyle(.secondary)
                                            Picker(L10n.Internet.Modem.hours, selection: $viewModel.modemFailoverHour) {
                                                ForEach(Self.hourLabels, id: \.self) { label in
                                                    Text(L10n.Internet.Modem.hr(label)).tag(label)
                                                }
                                            }
                                            .labelsHidden()
                                            .frame(width: 90)

                                            Picker(L10n.Common.minutes, selection: $viewModel.modemFailoverMinute) {
                                                ForEach(Self.minuteLabels, id: \.self) { label in
                                                    Text(L10n.Internet.Modem.min(label)).tag(label)
                                                }
                                            }
                                            .labelsHidden()
                                            .frame(width: 90)
                                        }
                                    }
                                }

                                HStack {
                                    Spacer()
                                    SaveActionButton(title: L10n.Internet.Modem.saveSimSwitchingPolicy, isSaving: viewModel.isRunningModemAction) {
                                        await viewModel.saveModemSlotFailoverConfigFromForm()
                                    }
                                }
                            }
                            .padding(.top, 8)
                        }
                    }

                    DisclosureGroup(L10n.Internet.Modem.advancedToolsApnCommandsDiagnostics, isExpanded: $showTools) {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(spacing: 8) {
                                TextField(L10n.Internet.Modem.profileName, text: $newProfileName)
                                    .textFieldStyle(.roundedBorder)
                                TextField(L10n.verbatim("APN"), text: $newProfileAPN)
                                    .textFieldStyle(.roundedBorder)
                                Button(L10n.Common.saveConfiguration) {
                                    Task {
                                        await viewModel.saveModemProfile(
                                            ModemSetProfileParams(
                                                action: 1,
                                                id: nil,
                                                name: newProfileName,
                                                apn: newProfileAPN,
                                                auth: viewModel.modemFormAuth,
                                                username: nil,
                                                password: nil,
                                                dialNumber: viewModel.modemFormDialNumber,
                                                ipType: viewModel.modemFormIPType
                                            )
                                        )
                                        newProfileName = ""
                                        newProfileAPN = ""
                                    }
                                }
                                .buttonStyle(.bordered)
                                .disabled(
                                    viewModel.isRunningModemAction
                                        || newProfileName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                        || newProfileAPN.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                )
                            }

                            if !viewModel.modemProfiles.isEmpty {
                                ForEach(viewModel.modemProfiles) { profile in
                                    HStack {
                                        Text(L10n.verbatim("\(profile.name) (\(profile.apn ?? ""))"))
                                            .font(.callout)
                                        Spacer()
                                        if profile.profileID?.value != nil {
                                            Button(L10n.Common.delete, role: .destructive) {
                                                deletingProfile = profile
                                            }
                                            .buttonStyle(.bordered)
                                            .controlSize(.small)
                                            .disabled(viewModel.isRunningModemAction)
                                        }
                                    }
                                }
                            }

                            Divider()

                            HStack(spacing: 8) {
                                TextField(L10n.Internet.Modem.atCommand, text: $atCommandInput)
                                    .textFieldStyle(.roundedBorder)
                                    .monospaced()
                                Button(L10n.Internet.Modem.sendAt) {
                                    Task { await viewModel.sendModemATCommand(atCommandInput) }
                                }
                                .buttonStyle(.bordered)
                                .disabled(
                                    viewModel.isRunningModemAction
                                        || atCommandInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                )
                            }

                            if !viewModel.modemATOutput.isEmpty {
                                Text(viewModel.modemATOutput)
                                    .font(.caption.monospaced())
                                    .textSelection(.enabled)
                                    .padding(8)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
                            }

                            HStack {
                                Button(L10n.Internet.Modem.getDebugInfo) {
                                    Task { await viewModel.loadModemDebugInfo() }
                                }
                                .buttonStyle(.bordered)
                                .disabled(viewModel.isRunningModemAction)

                                Spacer()

                                Button(L10n.Internet.Modem.restartModem, role: .destructive) {
                                    showRebootModemConfirmation = true
                                }
                                .buttonStyle(.bordered)
                                .disabled(viewModel.isRunningModemAction)
                            }

                            if !viewModel.modemDebugLines.isEmpty {
                                let debugText = viewModel.modemDebugLines.joined(separator: "\n")
                                VStack(alignment: .trailing, spacing: 6) {
                                    HStack {
                                        Text(L10n.Internet.Modem.debugOutput)
                                            .font(.caption.weight(.medium))
                                            .foregroundStyle(.secondary)
                                        Spacer()
                                        CopyIconButton(text: debugText, help: L10n.Internet.Modem.copyDebugInfo, toastManager: appViewModel.toastManager)
                                    }
                                    ScrollView {
                                        Text(debugText)
                                            .font(.caption.monospaced())
                                            .textSelection(.enabled)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                    }
                                    .frame(maxHeight: 220)
                                }
                                .padding(10)
                                .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 8))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8)
                                        .stroke(Color.primary.opacity(0.08), lineWidth: 1)
                                )
                            }
                        }
                        .padding(.top, 8)
                    }
                } else {
                    EmptyInlineStateView(
                        title: L10n.Internet.Modem.noUsbModemDetected,
                        systemImage: "antenna.radiowaves.left.and.right.slash",
                        description: L10n.Internet.Modem.insertSupportedUsbMobileBroadband
                    )
                }
            }
        }
        .confirmationDialog(L10n.Internet.Modem.disconnectCellular, isPresented: $showDisconnectConfirmation, titleVisibility: .visible) {
            Button(L10n.Common.disconnect, role: .destructive) {
                Task { await viewModel.disconnectModem() }
            }
            Button(L10n.Common.cancel, role: .cancel) {}
        } message: {
            Text(L10n.Internet.Modem.disconnectCurrentUsbModemConnection)
        }
        .confirmationDialog(L10n.Internet.Modem.resetUsedTraffic, isPresented: $showClearTrafficConfirmation, titleVisibility: .visible) {
            Button(L10n.Internet.Modem.reset, role: .destructive) {
                Task { await viewModel.saveModemTrafficConfigFromForm(clearUsed: true) }
            }
            Button(L10n.Common.cancel, role: .cancel) {}
        } message: {
            Text(L10n.Internet.Modem.resetsUsedDataCounterCurrent)
        }
        .confirmationDialog(
            L10n.Internet.Modem.deleteApnProfile,
            isPresented: Binding(get: { deletingProfile != nil }, set: { if !$0 { deletingProfile = nil } }),
            titleVisibility: .visible,
            presenting: deletingProfile
        ) { profile in
            Button(L10n.Internet.Modem.deleteConfiguration, role: .destructive) {
                if let pid = profile.profileID?.value {
                    Task { await viewModel.removeModemProfile(id: pid) }
                }
                deletingProfile = nil
            }
            Button(L10n.Common.cancel, role: .cancel) { deletingProfile = nil }
        } message: { profile in
            Text(L10n.Internet.Modem.deleteApnProfileFormatted(profile.name))
        }
        .confirmationDialog(L10n.Internet.Modem.restartUsbModem, isPresented: $showRebootModemConfirmation, titleVisibility: .visible) {
            Button(L10n.Common.reboot, role: .destructive) {
                Task { await viewModel.rebootModem(hardwareReset: false) }
            }
            Button(L10n.Common.cancel, role: .cancel) {}
        } message: {
            Text(L10n.Internet.Modem.restartingModemWillTemporarilyDisconnect)
        }
        .onAppear {
            if viewModel.selectedModemBus.isEmpty, let first = viewModel.attachedUSBModems.first?.bus {
                viewModel.selectedModemBus = first
            }
        }
    }
}
