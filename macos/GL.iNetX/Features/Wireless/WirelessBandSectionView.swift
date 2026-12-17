import SwiftUI

struct WirelessBandSectionView: View {
    let band: WifiBandConfig
    @Bindable var viewModel: WirelessViewModel

    @State private var editingIface: WifiIfaceConfig?
    @State private var deletingIface: WifiIfaceConfig?
    @State private var showDFSConfirmation = false

    private var statusItem: WifiStatusItem? {
        viewModel.statusItem(for: band)
    }

    private var statusTone: StatusBadgeView.StatusTone {
        switch statusItem?.state.lowercased() {
        case "ready":
            return .positive
        case "starting", "cac":
            return .warning
        case "conflict":
            return .critical
        default:
            return .neutral
        }
    }

    private var currentDraft: WirelessViewModel.BandRadioDraft {
        viewModel.draft(for: band)
    }

    private var txPowerOptions: [String] {
        var options = WifiValidation.txPowerOptions
        if !currentDraft.txpower.isEmpty && !options.contains(currentDraft.txpower) {
            options.append(currentDraft.txpower)
        }
        return options
    }

    private var hwmodeOptions: [String] {
        var options = band.hwmodes
        if !currentDraft.hwmode.isEmpty && !options.isEmpty && !options.contains(currentDraft.hwmode) {
            options.append(currentDraft.hwmode)
        }
        return options
    }

    private var htmodeOptions: [String] {
        var options = band.htmodeOptions(for: currentDraft.hwmode)
        if !currentDraft.htmode.isEmpty && !options.isEmpty && !options.contains(currentDraft.htmode) {
            options.append(currentDraft.htmode)
        }
        return options
    }

    private var channelOptions: [WifiChannelOption] {
        var options = band.channelOptions(for: currentDraft.htmode, dfsSupport: viewModel.dfsSupport)
        if !options.contains(where: { $0.channel == currentDraft.channel }) {
            options.append(WifiChannelOption(channel: currentDraft.channel, dfs: false, label: "\(currentDraft.channel)"))
        }
        return options
    }

    var body: some View {
        SectionCardView(
            title: L10n.Wireless.wifi(band.displayBandTitle),
            systemImage: "wifi",
            subtitle: L10n.Wireless.radioDevice(band.device),
            headerAccessory: {
                FlowLayout(alignment: .trailing, spacing: 6, lineSpacing: 6) {
                    if let statusItem {
                        StatusBadgeView(text: statusItem.stateTitle, tone: statusTone)
                        if let activeChannel = statusItem.channel {
                            StatusBadgeView(text: L10n.Wireless.currentChannel(activeChannel), tone: .accent)
                        }
                    } else {
                        StatusBadgeView(text: L10n.Wireless.unknownStatus, tone: .neutral)
                    }
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(L10n.Wireless.virtualNetworkInterfaces)
                        .font(.subheadline.weight(.semibold))
                    ForEach(band.ifaces) { iface in
                        ifaceRow(iface)
                    }
                }

                Divider()

                VStack(alignment: .leading, spacing: 12) {
                    Text(L10n.Wireless.rfHardwareSpecs)
                        .font(.subheadline.weight(.semibold))

                    Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 10) {
                        GridRow {
                            Text(L10n.Wireless.txPower)
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .frame(width: 140, alignment: .leading)
                            Picker(
                                L10n.Wireless.txPower,
                                selection: Binding(
                                    get: { currentDraft.txpower },
                                    set: { val in
                                        viewModel.updateDraft(for: band) { $0.txpower = val }
                                    }
                                )
                            ) {
                                ForEach(txPowerOptions, id: \.self) { power in
                                    Text(WifiValidation.txPowerTitle(power)).tag(power)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                        }

                        if !hwmodeOptions.isEmpty {
                            GridRow {
                                Text(L10n.Wireless.wifiMode)
                                    .font(.callout)
                                    .foregroundStyle(.secondary)
                                Picker(
                                    L10n.Wireless.wifiMode,
                                    selection: Binding(
                                        get: { currentDraft.hwmode },
                                        set: { val in
                                            viewModel.updateDraft(for: band) { $0.hwmode = val }
                                        }
                                    )
                                ) {
                                    ForEach(hwmodeOptions, id: \.self) { mode in
                                        Text(mode).tag(mode)
                                    }
                                }
                                .labelsHidden()
                                .pickerStyle(.menu)
                            }
                        }

                        if !htmodeOptions.isEmpty {
                            GridRow {
                                Text(L10n.Wireless.bandwidth)
                                    .font(.callout)
                                    .foregroundStyle(.secondary)
                                Picker(
                                    L10n.Wireless.bandwidth,
                                    selection: Binding(
                                        get: { currentDraft.htmode },
                                        set: { val in
                                            viewModel.updateDraft(for: band) { $0.htmode = val }
                                        }
                                    )
                                ) {
                                    ForEach(htmodeOptions, id: \.self) { width in
                                        Text(WifiValidation.htmodeTitle(width)).tag(width)
                                    }
                                }
                                .labelsHidden()
                                .pickerStyle(.menu)
                            }
                        }

                        GridRow {
                            Text(L10n.Common.channel)
                                .font(.callout)
                                .foregroundStyle(.secondary)
                            Picker(
                                L10n.Common.channel,
                                selection: Binding(
                                    get: { currentDraft.channel },
                                    set: { val in
                                        viewModel.updateDraft(for: band) { $0.channel = val }
                                    }
                                )
                            ) {
                                ForEach(channelOptions) { option in
                                    Text(option.label).tag(option.channel)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                        }
                    }

                    HStack {
                        Spacer()
                        SaveActionButton(
                            title: L10n.Wireless.applyRadioSettings,
                            isSaving: viewModel.isSavingWireless,
                            isDisabled: band.mainIface == nil
                        ) {
                            if viewModel.needsDFSConfirmation(band: band, draft: currentDraft) {
                                showDFSConfirmation = true
                            } else {
                                _ = await viewModel.saveBandRadioSettings(band: band)
                            }
                        }
                    }
                }
            }
        }
        .sheet(item: $editingIface) { iface in
            WirelessIfaceEditSheet(
                band: band,
                iface: iface,
                viewModel: viewModel
            )
        }
        .alert(L10n.Wireless.enableDfsChannel160Mhz, isPresented: $showDFSConfirmation) {
            Button(L10n.Common.cancel, role: .cancel) {}
            Button(L10n.Wireless.apply) {
                Task {
                    _ = await viewModel.saveBandRadioSettings(band: band)
                }
            }
        } message: {
            Text(L10n.Wireless.usingDfsChannels160Mhz)
        }
        .alert(
            L10n.Wireless.resetQuestion(deletingIface?.role.title ?? ""),
            isPresented: Binding(
                get: { deletingIface != nil },
                set: { if !$0 { deletingIface = nil } }
            )
        ) {
            Button(L10n.Common.cancel, role: .cancel) { deletingIface = nil }
            Button(L10n.Wireless.reset, role: .destructive) {
                if let target = deletingIface {
                    deletingIface = nil
                    Task {
                        _ = await viewModel.deleteGuestOrIoTIface(iface: target)
                    }
                }
            }
        } message: {
            Text(L10n.Wireless.resettingWillDisableRestoreVirtual)
        }
        .onAppear {
            showDFSConfirmation = false
        }
    }

    private func ifaceRow(_ iface: WifiIfaceConfig) -> some View {
        WirelessIfaceRowView(
            iface: iface,
            isSaving: viewModel.isSavingWireless,
            onToggleEnabled: { newValue in
                Task {
                    _ = await viewModel.toggleIfaceEnabled(iface: iface, enabled: newValue)
                }
            },
            onEdit: { editingIface = iface },
            onDelete: { deletingIface = iface }
        )
    }
}

private struct WirelessIfaceRowView: View {
    let iface: WifiIfaceConfig
    let isSaving: Bool
    let onToggleEnabled: (Bool) -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void

    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                FlowLayout(spacing: 6, lineSpacing: 4) {
                    Text(iface.ssid.isEmpty ? iface.name : iface.ssid)
                        .font(.body.weight(.medium))
                    StatusBadgeView(
                        text: iface.role.title,
                        tone: iface.role == .main ? .accent : .neutral
                    )
                    if !iface.`init` && iface.role != .main {
                        StatusBadgeView(text: L10n.Wireless.notCreated, tone: .neutral)
                    }
                    if iface.hidden {
                        StatusBadgeView(text: L10n.Wireless.hidden, tone: .warning)
                    }
                }
                FlowLayout(spacing: 12, lineSpacing: 4) {
                    Text(L10n.Common.interface(iface.name))
                    Text(L10n.Wireless.encryptionFormatted(WifiValidation.encryptionTitle(iface.encryption)))
                    if let bssid = iface.bssid, !bssid.isEmpty {
                        HStack(spacing: 4) {
                            Text(L10n.verbatim("BSSID：\(bssid)"))
                                .monospaced()
                                .textSelection(.enabled)
                            CopyIconButton(text: bssid, help: L10n.Wireless.copyBssid)
                        }
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Spacer()

            if iface.`init` || iface.role == .main {
                Toggle(
                    L10n.Common.enable,
                    isOn: Binding(
                        get: { iface.enabled },
                        set: { onToggleEnabled($0) }
                    )
                )
                .labelsHidden()
                .toggleStyle(.switch)
                .disabled(isSaving)
            }

            Button(iface.`init` || iface.role == .main ? L10n.Common.edit : L10n.Common.create, action: onEdit)
                .buttonStyle(.bordered)
                .disabled(isSaving)

            if iface.`init` && (iface.guest || iface.iot) {
                Button(L10n.Common.reset, role: .destructive, action: onDelete)
                    .buttonStyle(.bordered)
                    .disabled(isSaving)
            }
        }
        .padding(10)
        .background(
            isHovered ? Color.primary.opacity(0.06) : Color.primary.opacity(0.03),
            in: RoundedRectangle(cornerRadius: 8)
        )
        .onHover { hovering in
            if isHovered != hovering {
                isHovered = hovering
            }
        }
    }
}
