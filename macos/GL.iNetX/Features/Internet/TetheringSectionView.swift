import SwiftUI

struct TetheringSectionView: View {
    @Bindable var viewModel: InternetViewModel
    @State private var isAdvancedExpanded = false
    @State private var showDisconnectConfirmation = false

    private var statusBadge: (text: String, tone: StatusBadgeView.StatusTone) {
        switch viewModel.tetheringStatus?.status {
        case 1:
            return (L10n.Common.connected, .positive)
        case 2:
            return (L10n.Common.connectingV2, .warning)
        default:
            return (L10n.Common.disconnected, .neutral)
        }
    }

    private var devices: [TetheringDevice] {
        viewModel.tetheringStatus?.devices ?? []
    }

    private var advancedValidationError: String? {
        let ttl = viewModel.tetheringTTL.trimmingCharacters(in: .whitespacesAndNewlines)
        if !ttl.isEmpty, (Int(ttl).map { !(1...255).contains($0) } ?? true) {
            return L10n.Internet.ttlMustIntegerBetween1
        }
        let hl = viewModel.tetheringTTLIPv6.trimmingCharacters(in: .whitespacesAndNewlines)
        if !hl.isEmpty, (Int(hl).map { !(1...255).contains($0) } ?? true) {
            return L10n.Internet.ipv6HopLimitMustInteger
        }
        let mtu = viewModel.tetheringMTU.trimmingCharacters(in: .whitespacesAndNewlines)
        if !mtu.isEmpty, (Int(mtu).map { !(576...9200).contains($0) } ?? true) {
            return L10n.Internet.mtuMustIntegerBetween576
        }
        return nil
    }

    var body: some View {
        SectionCardView(
            title: L10n.Common.usbTethering,
            systemImage: "iphone.and.arrow.forward",
            subtitle: L10n.Internet.Tethering.shareMobileDataSmartphoneConnected,
            headerAccessory: {
                HStack(spacing: 8) {
                    StatusBadgeView(text: statusBadge.text, tone: statusBadge.tone)
                    if viewModel.tetheringStatus?.status == 1 || viewModel.tetheringStatus?.status == 2 {
                        Button(L10n.Common.disconnect) {
                            showDisconnectConfirmation = true
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(viewModel.isSavingTethering)
                    }
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 14) {
                if devices.isEmpty {
                    EmptyInlineStateView(
                        title: L10n.Internet.Tethering.noUsbTetheringDeviceDetected,
                        systemImage: "iphone.slash",
                        description: L10n.Internet.Tethering.connectPhoneViaUsbCable
                    )
                } else {
                    Picker(L10n.Internet.Tethering.sharedDevices, selection: $viewModel.tetheringSelectedDevice) {
                        ForEach(devices) { dev in
                            Text(L10n.verbatim("\(dev.device) (\(dev.deviceTypeLabel))")).tag(dev.device)
                        }
                    }
                }

                if let status = viewModel.tetheringStatus, status.status == 1 {
                    VStack(alignment: .leading, spacing: 6) {
                        if let ip = status.ipv4?.ip, !ip.isEmpty {
                            KeyValueRow(label: L10n.Common.ipv4Address, value: ip, monospaced: true)
                        }
                        if let gw = status.ipv4?.gateway, !gw.isEmpty {
                            KeyValueRow(label: L10n.Internet.ipv4Gateway, value: gw, monospaced: true)
                        }
                        if let dns = status.ipv4?.dns, !dns.isEmpty {
                            KeyValueRow(label: "IPv4 DNS", value: dns.joined(separator: ", "), monospaced: true)
                        }
                        if let ip6 = status.ipv6?.ip, !ip6.isEmpty {
                            KeyValueRow(label: L10n.Common.ipv6Address, value: ip6, monospaced: true)
                        }
                    }
                    .padding(10)
                    .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 8))
                }

                DisclosureGroup(L10n.Internet.Tethering.advancedSettingsTtlHlMtu, isExpanded: $isAdvancedExpanded) {
                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                        GridRow {
                            Text(L10n.verbatim("TTL"))
                                .foregroundStyle(.secondary)
                                .frame(width: 110, alignment: .leading)
                            TextField(L10n.Internet.leaveBlankDefault1255, text: $viewModel.tetheringTTL)
                                .textFieldStyle(.roundedBorder)
                                .monospacedDigit()
                        }
                        GridRow {
                            Text(L10n.verbatim("IPv6 HL"))
                                .foregroundStyle(.secondary)
                            TextField(L10n.Internet.leaveBlankDefault1255, text: $viewModel.tetheringTTLIPv6)
                                .textFieldStyle(.roundedBorder)
                                .monospacedDigit()
                        }
                        GridRow {
                            Text(L10n.verbatim("MTU"))
                                .foregroundStyle(.secondary)
                            TextField(L10n.Internet.leaveBlankDefault5769200, text: $viewModel.tetheringMTU)
                                .textFieldStyle(.roundedBorder)
                                .monospacedDigit()
                        }
                    }
                    .padding(.top, 8)

                    if let mtuVal = Int(viewModel.tetheringMTU.trimmingCharacters(in: .whitespacesAndNewlines)),
                       mtuVal < 1280 {
                        InlineBannerView(tone: .warning, title: "", message: L10n.Internet.noteMtuBelow1280May)
                            .padding(.top, 6)
                    }
                }

                if let advancedValidationError {
                    InlineBannerView(tone: .critical, title: "", message: advancedValidationError)
                }

                HStack {
                    Spacer()
                    SaveActionButton(
                        title: L10n.Common.connect,
                        savingTitle: L10n.Internet.connecting,
                        isSaving: viewModel.isSavingTethering,
                        isDisabled: devices.isEmpty || viewModel.tetheringSelectedDevice.isEmpty || advancedValidationError != nil
                    ) {
                        await viewModel.connectTethering()
                    }
                }
            }
        }
        .confirmationDialog(
            L10n.Internet.Tethering.disconnectUsbTethering,
            isPresented: $showDisconnectConfirmation,
            titleVisibility: .visible
        ) {
            Button(L10n.Common.disconnect, role: .destructive) {
                Task {
                    await viewModel.disconnectTethering()
                }
            }
            Button(L10n.Common.cancel, role: .cancel) {}
        } message: {
            Text(L10n.Internet.Tethering.disconnectCurrentUsbTetheringConnection)
        }
        .onAppear {
            if viewModel.tetheringSelectedDevice.isEmpty, let first = devices.first?.device {
                viewModel.tetheringSelectedDevice = first
            }
        }
    }
}
