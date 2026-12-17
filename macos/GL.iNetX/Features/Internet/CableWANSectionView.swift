import SwiftUI

struct CableWANSectionView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: InternetViewModel
    @State private var isAdvancedExpanded = false

    private var visibleWANs: [CableWANType] {
        viewModel.visibleCableWANs(systemInfo: appViewModel.systemInfo)
    }

    private var activeNestedStatus: CableNestedWANStatus? {
        viewModel.cableStatus?.nestedStatus(for: viewModel.selectedCableWAN)
    }

    private var hasNestedStatusDetails: Bool {
        guard let status = activeNestedStatus else { return false }
        let hasProto = !(status.protocolType ?? "").isEmpty
        let hasV4 = !(status.ipv4?.ip ?? "").isEmpty
            || !(status.ipv4?.gateway ?? "").isEmpty
            || !(status.ipv4?.dns ?? []).isEmpty
        let hasV6 = !(status.ipv6?.compactMap(\.ip).filter { !$0.isEmpty } ?? []).isEmpty
            || !(status.ipv6?.first?.gateway ?? "").isEmpty
            || !(status.ipv6?.first?.dns ?? []).isEmpty
        let hasLog = status.protocolType?.lowercased() == "pppoe" && !(status.log ?? "").isEmpty
        return hasProto || hasV4 || hasV6 || hasLog
    }

    private var advancedValidationError: String? {
        let vlan = viewModel.cableVlanID.trimmingCharacters(in: .whitespacesAndNewlines)
        if !vlan.isEmpty {
            guard let val = Int(vlan), (1...4094).contains(val) else {
                return L10n.Internet.Cable.vlanIdMustIntegerBetween
            }
        }
        let ttl = viewModel.cableTTL.trimmingCharacters(in: .whitespacesAndNewlines)
        if !ttl.isEmpty {
            guard let val = Int(ttl), (1...255).contains(val) else {
                return L10n.Internet.ttlMustIntegerBetween1
            }
        }
        let hl = viewModel.cableTTLIPv6.trimmingCharacters(in: .whitespacesAndNewlines)
        if !hl.isEmpty {
            guard let val = Int(hl), (1...255).contains(val) else {
                return L10n.Internet.ipv6HopLimitMustInteger
            }
        }
        let mtu = viewModel.cableMTU.trimmingCharacters(in: .whitespacesAndNewlines)
        if !mtu.isEmpty {
            guard let val = Int(mtu), (576...9200).contains(val) else {
                return L10n.Internet.mtuMustIntegerBetween576
            }
        }
        return nil
    }

    private var statusBadge: (text: String, tone: StatusBadgeView.StatusTone) {
        switch activeNestedStatus?.status {
        case 1:
            return (L10n.Common.connected, .positive)
        case 2:
            return (L10n.Common.connectingV2, .warning)
        case 3:
            return (L10n.Internet.Cable.disconnected, .neutral)
        default:
            return (L10n.Common.disconnected, .neutral)
        }
    }

    var body: some View {
        SectionCardView(
            title: L10n.Internet.Cable.ethernetAccess,
            systemImage: "cable.connector",
            subtitle: L10n.Internet.Cable.configureWiredWanWan2,
            headerAccessory: {
                FlowLayout(alignment: .trailing, spacing: 6, lineSpacing: 6) {
                    StatusBadgeView(text: statusBadge.text, tone: statusBadge.tone)

                    if let check = viewModel.cableCheckStates[viewModel.selectedCableWAN] {
                        StatusBadgeView(
                            text: check.cableInserted == true || check.cableEnabled ? L10n.Internet.Cable.cableConnected : L10n.Internet.Cable.cableUnplugged,
                            tone: (check.cableInserted == true || check.cableEnabled) ? .positive : .neutral
                        )
                    }
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 14) {
                if visibleWANs.count > 1 || viewModel.selectedCableWAN == .wan {
                    HStack(spacing: 12) {
                        if visibleWANs.count > 1 {
                            Picker(
                                L10n.Internet.Cable.wanInterface,
                                selection: Binding(
                                    get: { viewModel.selectedCableWAN },
                                    set: { viewModel.selectCableWAN($0) }
                                )
                            ) {
                                ForEach(visibleWANs) { wan in
                                    Text(wan.title).tag(wan)
                                }
                            }
                            .pickerStyle(.segmented)
                        } else {
                            Spacer()
                        }

                        if viewModel.selectedCableWAN == .wan {
                            Button {
                                Task {
                                    await viewModel.detectWANProtocol()
                                }
                            } label: {
                                if viewModel.isDetectingProto {
                                    HStack(spacing: 6) {
                                        ProgressView().controlSize(.small)
                                        Text(L10n.Common.checkingMessage)
                                    }
                                } else {
                                    Label(L10n.Internet.Cable.autoDetectProtocol, systemImage: "wand.and.stars")
                                }
                            }
                            .buttonStyle(.bordered)
                            .disabled(viewModel.isDetectingProto)
                        }
                    }
                }

                if let status = activeNestedStatus, hasNestedStatusDetails {
                    VStack(alignment: .leading, spacing: 6) {
                        if let proto = status.protocolType, !proto.isEmpty {
                            KeyValueRow(label: L10n.Internet.Cable.currentProtocol, value: proto.uppercased())
                        }
                        if let ipv4 = status.ipv4 {
                            if let ip = ipv4.ip, !ip.isEmpty {
                                KeyValueRow(label: L10n.Common.ipv4Address, value: ip, monospaced: true)
                            }
                            if let gw = ipv4.gateway, !gw.isEmpty {
                                KeyValueRow(label: L10n.Internet.ipv4Gateway, value: gw, monospaced: true)
                            }
                            if let dns = ipv4.dns, !dns.isEmpty {
                                KeyValueRow(label: "IPv4 DNS", value: dns.joined(separator: ", "), monospaced: true)
                            }
                        }
                        if let ipv6List = status.ipv6, !ipv6List.isEmpty {
                            let ips = ipv6List.compactMap(\.ip).filter { !$0.isEmpty }
                            if !ips.isEmpty {
                                KeyValueRow(label: L10n.Common.ipv6Address, value: ips.joined(separator: "\n"), monospaced: true)
                            }
                            if let gw6 = ipv6List.first?.gateway, !gw6.isEmpty {
                                KeyValueRow(label: L10n.Internet.Cable.ipv6Gateway, value: gw6, monospaced: true)
                            }
                            if let dns6 = ipv6List.first?.dns, !dns6.isEmpty {
                                KeyValueRow(label: "IPv6 DNS", value: dns6.joined(separator: ", "), monospaced: true)
                            }
                        }
                        if status.protocolType?.lowercased() == "pppoe", let log = status.log, !log.isEmpty {
                            Text(L10n.Internet.Cable.pppoeLog(log))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .textSelection(.enabled)
                        }
                    }
                    .padding(10)
                    .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 8))
                }

                Divider()

                Picker(L10n.Internet.Cable.connectionProtocol, selection: $viewModel.cableProtocol) {
                    ForEach(CableProtocol.allCases) { proto in
                        Text(proto.title).tag(proto)
                    }
                }
                .pickerStyle(.segmented)

                if viewModel.cableProtocol == .pppoe {
                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                        GridRow {
                            Text(L10n.Internet.Cable.pppoeUsername)
                                .foregroundStyle(.secondary)
                                .frame(width: 110, alignment: .leading)
                            TextField(L10n.Internet.Cable.enterPppoeUsername, text: $viewModel.pppoeUsername)
                                .textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text(L10n.Internet.Cable.pppoePassword)
                                .foregroundStyle(.secondary)
                            RevealableSecureField(L10n.Internet.Cable.enterPppoePassword, text: $viewModel.pppoePassword, prompt: L10n.Internet.Cable.enterPppoePassword)
                        }
                    }
                } else if viewModel.cableProtocol == .staticIP {
                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                        GridRow {
                            Text(L10n.Common.ipv4Address)
                                .foregroundStyle(.secondary)
                                .frame(width: 110, alignment: .leading)
                            TextField(L10n.Internet.Cable.eG1921681, text: $viewModel.staticIPv4)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(.body, design: .monospaced))
                        }
                        GridRow {
                            Text(L10n.Common.subnetMask)
                                .foregroundStyle(.secondary)
                            TextField(L10n.Internet.Cable.eG255255255, text: $viewModel.staticNetmask)
                                .textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text(L10n.Common.defaultGateway)
                                .foregroundStyle(.secondary)
                            TextField(L10n.Common.eG1921681, text: $viewModel.staticGateway)
                                .textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text(L10n.Internet.Cable.primaryDns)
                                .foregroundStyle(.secondary)
                            TextField(L10n.Common.eG22355, text: $viewModel.staticDNS1)
                                .textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text(L10n.Internet.Cable.secondaryDns)
                                .foregroundStyle(.secondary)
                            TextField(L10n.Internet.optional, text: $viewModel.staticDNS2)
                                .textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text(L10n.Common.ipv6Address)
                                .foregroundStyle(.secondary)
                            TextField(L10n.Internet.Cable.optionalEG240e10, text: $viewModel.staticIPv6)
                                .textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text(L10n.Internet.Cable.ipv6Gateway)
                                .foregroundStyle(.secondary)
                            TextField(L10n.Internet.optional, text: $viewModel.staticIPv6Gateway)
                                .textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text(L10n.verbatim("IPv6 DNS 1"))
                                .foregroundStyle(.secondary)
                            TextField(L10n.Internet.optional, text: $viewModel.staticIPv6DNS1)
                                .textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text(L10n.verbatim("IPv6 DNS 2"))
                                .foregroundStyle(.secondary)
                            TextField(L10n.Internet.optional, text: $viewModel.staticIPv6DNS2)
                                .textFieldStyle(.roundedBorder)
                        }
                    }
                }

                DisclosureGroup(L10n.Internet.Cable.advancedSettingsVlanIdTtl, isExpanded: $isAdvancedExpanded) {
                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                        GridRow {
                            Text(L10n.verbatim("VLAN ID"))
                                .foregroundStyle(.secondary)
                                .frame(width: 110, alignment: .leading)
                            TextField(L10n.Internet.Cable.leaveBlankDisable14094, text: $viewModel.cableVlanID)
                                .textFieldStyle(.roundedBorder)
                                .monospacedDigit()
                        }
                        GridRow {
                            Text(L10n.verbatim("TTL"))
                                .foregroundStyle(.secondary)
                            TextField(L10n.Internet.leaveBlankDefault1255, text: $viewModel.cableTTL)
                                .textFieldStyle(.roundedBorder)
                                .monospacedDigit()
                        }
                        GridRow {
                            Text(L10n.verbatim("IPv6 HL"))
                                .foregroundStyle(.secondary)
                            TextField(L10n.Internet.leaveBlankDefault1255, text: $viewModel.cableTTLIPv6)
                                .textFieldStyle(.roundedBorder)
                                .monospacedDigit()
                        }
                        GridRow {
                            Text(L10n.verbatim("MTU"))
                                .foregroundStyle(.secondary)
                            TextField(L10n.Internet.leaveBlankDefault5769200, text: $viewModel.cableMTU)
                                .textFieldStyle(.roundedBorder)
                                .monospacedDigit()
                        }
                    }
                    .padding(.top, 8)

                    if let mtuVal = Int(viewModel.cableMTU.trimmingCharacters(in: .whitespacesAndNewlines)),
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
                        title: L10n.Common.apply,
                        isSaving: viewModel.isSavingCable,
                        isDisabled: advancedValidationError != nil
                    ) {
                        await viewModel.saveCableConfig()
                    }
                }
            }
        }
        .onAppear {
            if !visibleWANs.contains(viewModel.selectedCableWAN), let first = visibleWANs.first {
                viewModel.selectCableWAN(first)
            }
        }
    }
}
