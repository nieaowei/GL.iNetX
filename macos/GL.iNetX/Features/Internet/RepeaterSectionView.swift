import SwiftUI

struct RepeaterSectionView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: InternetViewModel

    @State private var showScanSheet = false
    @State private var showConnectSheet = false
    @State private var pendingOpenConnectSheet = false
    @State private var isOptionsExpanded = false
    @State private var showDisconnectConfirmation = false
    @State private var forgettingSavedAP: RepeaterSavedAP?

    private var statusBadge: (text: String, tone: StatusBadgeView.StatusTone) {
        switch viewModel.repeaterStatus?.state {
        case -1:
            return (L10n.Internet.Repeater.initializing, .neutral)
        case 1:
            return (L10n.Common.connectingV2, .warning)
        case 2:
            return (L10n.Common.connected, .positive)
        case 3:
            return (L10n.Internet.Repeater.connectionFailedRetrying, .critical)
        case 4:
            return (L10n.Internet.Repeater.resumingScan, .warning)
        default:
            return (L10n.Common.disconnected, .neutral)
        }
    }

    private var failDescription: String? {
        guard let fail = viewModel.repeaterStatus?.failType, !fail.isEmpty else { return nil }
        switch fail {
        case "key":
            return L10n.Internet.Repeater.authenticationFailedCheckWifiPassword
        case "not-found":
            return L10n.Internet.Repeater.targetWifiNetworkNotFound
        case "mac-conflict":
            return L10n.Internet.Repeater.macAddressConflictDetectedTry
        default:
            return L10n.Internet.Repeater.repeaterConnectionError(fail)
        }
    }

    var body: some View {
        SectionCardView(
            title: L10n.Internet.Repeater.wifiRepeater,
            systemImage: "wifi",
            subtitle: L10n.Internet.Repeater.connectUpstreamWifiNetworkInternet,
            headerAccessory: {
                FlowLayout(alignment: .trailing, spacing: 6, lineSpacing: 6) {
                    StatusBadgeView(text: statusBadge.text, tone: statusBadge.tone)

                    if viewModel.repeaterStatus?.dfs == true {
                        StatusBadgeView(text: L10n.Internet.Repeater.dfsChannel, tone: .warning)
                    }
                    if viewModel.repeaterStatus?.portal == true {
                        StatusBadgeView(text: L10n.Internet.Repeater.portalAuthRequired, tone: .accent)
                    }
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    Spacer()

                    if viewModel.repeaterStatus?.state == 2 || viewModel.repeaterStatus?.state == 1 {
                        Button(L10n.Common.disconnect) {
                            showDisconnectConfirmation = true
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.isRunningRepeaterAction)
                    }

                    Button {
                        showScanSheet = true
                        Task {
                            await viewModel.scanRepeater(
                                refresh: true,
                                dfsSupport: appViewModel.systemInfo?.softwareFeature?.dfsSupport
                            )
                        }
                    } label: {
                        Label(L10n.Internet.Repeater.scanNearbyWifi, systemImage: "dot.radiowaves.left.and.right")
                    }
                    .buttonStyle(.borderedProminent)
                }

                if let failDescription {
                    InlineBannerView(tone: .warning, title: "", message: failDescription)
                }

                if let status = viewModel.repeaterStatus,
                   let ssid = status.ssid ?? status.config?.ssid, !ssid.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        KeyValueRow(label: L10n.Internet.Repeater.networkNameSsid, value: ssid)
                        if let bssid = status.bssid, !bssid.isEmpty {
                            KeyValueRow(label: "BSSID", value: bssid, monospaced: true)
                        }
                        if let band = status.band, !band.isEmpty {
                            let chText = status.channel.map { L10n.Internet.Repeater.ch($0) } ?? ""
                            KeyValueRow(label: L10n.Internet.Repeater.band, value: "\(band.uppercased())\(chText)")
                        }
                        if let signal = status.signal {
                            KeyValueRow(label: L10n.Internet.Repeater.signalStrength, value: "\(signal) dBm", monospaced: true)
                        }
                        if let ip = status.ipv4?.ip, !ip.isEmpty {
                            KeyValueRow(label: L10n.Common.ipv4Address, value: ip, monospaced: true)
                        }
                        if let gw = status.ipv4?.gateway, !gw.isEmpty {
                            KeyValueRow(label: L10n.Internet.ipv4Gateway, value: gw, monospaced: true)
                        }
                        if let dns = status.ipv4?.dns, !dns.isEmpty {
                            KeyValueRow(label: "IPv4 DNS", value: dns.joined(separator: ", "), monospaced: true)
                        }
                        let ipv6Ips = status.ipv6Entries.compactMap(\.ip).filter { !$0.isEmpty }
                        if !ipv6Ips.isEmpty {
                            KeyValueRow(label: L10n.Common.ipv6Address, value: ipv6Ips.joined(separator: "\n"), monospaced: true)
                        }
                    }
                    .padding(10)
                    .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 8))
                }

                if viewModel.repeaterStatus?.portal == true {
                    HStack {
                        Text(L10n.Internet.Repeater.upstreamNetworkHasCaptivePortal)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        if viewModel.repeaterStatus?.bareMode == true {
                            Button(L10n.Internet.Repeater.exitBareMode) {
                                Task { await viewModel.exitBareMode() }
                            }
                            .buttonStyle(.bordered)
                            .disabled(viewModel.isRunningRepeaterAction)
                        } else {
                            Button(L10n.Internet.Repeater.enterBareMode) {
                                Task { await viewModel.enterBareMode() }
                            }
                            .buttonStyle(.bordered)
                            .disabled(viewModel.isRunningRepeaterAction)
                        }
                    }
                }

                DisclosureGroup(L10n.Internet.Repeater.repeaterOptionsDfsNotice, isExpanded: $isOptionsExpanded) {
                    VStack(alignment: .leading, spacing: 10) {
                        Toggle(L10n.Internet.Repeater.autoScanReconnectSavedNetworks, isOn: $viewModel.repeaterAutoSwitch)

                        HStack {
                            Text(L10n.Internet.Repeater.lockBand)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Picker(L10n.verbatim(""), selection: $viewModel.repeaterLockBand) {
                                Text(L10n.Internet.Repeater.autoUnlocked).tag("")
                                Text(L10n.Internet.Repeater.n2g4Only).tag("2g")
                                Text(L10n.Internet.Repeater.n5gOnly).tag("5g")
                            }
                            .labelsHidden()
                            .frame(width: 180)
                        }

                        if let prompt = viewModel.repeaterChannelPrompt {
                            Toggle(
                                L10n.Internet.Repeater.enableDfsChannelOccupancyAlert,
                                isOn: Binding(
                                    get: { prompt.chanPromptEn ?? true },
                                    set: { newValue in
                                        Task {
                                            await viewModel.setChannelPrompt(
                                                chanPromptEn: newValue,
                                                popupPromptEn: prompt.popupPromptEn
                                            )
                                        }
                                    }
                                )
                            )
                            .disabled(viewModel.isRunningRepeaterAction || viewModel.isSavingRepeaterConfig)
                        }

                        HStack {
                            Spacer()
                            SaveActionButton(
                                title: L10n.Internet.Repeater.saveOptions,
                                isSaving: viewModel.isSavingRepeaterConfig
                            ) {
                                await viewModel.saveRepeaterConfig()
                            }
                        }
                    }
                    .padding(.top, 8)
                }

                if !viewModel.repeaterSavedAPs.isEmpty {
                    Divider()
                    VStack(alignment: .leading, spacing: 8) {
                        Text(L10n.Internet.Repeater.savedNetworks)
                            .font(.subheadline.weight(.semibold))
                        ForEach(viewModel.repeaterSavedAPs) { saved in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(saved.ssid)
                                        .font(.callout.weight(.medium))
                                    if let band = saved.band, !band.isEmpty {
                                        Text(band.uppercased())
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                Spacer()
                                Button(L10n.Common.connect) {
                                    Task { await viewModel.connectSavedAP(saved) }
                                }
                                .buttonStyle(.bordered)
                                .disabled(viewModel.isConnectingRepeater)

                                Button(L10n.Internet.Repeater.forget, role: .destructive) {
                                    forgettingSavedAP = saved
                                }
                                .buttonStyle(.bordered)
                                .disabled(viewModel.isRunningRepeaterAction)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
            }
        }
        .confirmationDialog(
            L10n.Internet.Repeater.disconnectCurrentRepeater,
            isPresented: $showDisconnectConfirmation,
            titleVisibility: .visible
        ) {
            Button(L10n.Common.disconnect, role: .destructive) {
                Task {
                    await viewModel.disconnectRepeater()
                }
            }
            Button(L10n.Common.cancel, role: .cancel) {}
        } message: {
            Text(L10n.Internet.Repeater.disconnectingWillInterruptInternetAccess)
        }
        .confirmationDialog(
            L10n.Internet.Repeater.forgetSavedNetwork,
            isPresented: Binding(
                get: { forgettingSavedAP != nil },
                set: { if !$0 { forgettingSavedAP = nil } }
            ),
            titleVisibility: .visible,
            presenting: forgettingSavedAP
        ) { ap in
            Button(L10n.Internet.Repeater.forgetNetwork, role: .destructive) {
                let targetSSID = ap.ssid
                forgettingSavedAP = nil
                Task {
                    await viewModel.removeSavedAP(ssid: targetSSID)
                }
            }
            Button(L10n.Common.cancel, role: .cancel) {
                forgettingSavedAP = nil
            }
        } message: { ap in
            Text(L10n.Internet.Repeater.deleteSavedWifiItsPassword(ap.ssid))
        }
        .sheet(isPresented: $showScanSheet, onDismiss: {
            if pendingOpenConnectSheet {
                pendingOpenConnectSheet = false
                showConnectSheet = true
            }
        }) {
            RepeaterScanSheet(
                appViewModel: appViewModel,
                viewModel: viewModel,
                onSelectAP: { ap in
                    viewModel.prepareConnectSheet(for: ap)
                    pendingOpenConnectSheet = true
                    showScanSheet = false
                }
            )
        }
        .sheet(isPresented: $showConnectSheet) {
            RepeaterConnectSheet(
                appViewModel: appViewModel,
                viewModel: viewModel,
                isPresented: $showConnectSheet
            )
        }
    }
}

private struct RepeaterScanSheet: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: InternetViewModel
    let onSelectAP: (RepeaterScanAP) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var searchQuery = ""

    private var supportsEAP: Bool {
        appViewModel.systemInfo?.softwareFeature?.repeaterEap ?? true
    }

    private var filteredAPs: [RepeaterScanAP] {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return viewModel.repeaterScanAPs }
        return viewModel.repeaterScanAPs.filter {
            $0.ssid.localizedCaseInsensitiveContains(q)
                || $0.bssid.localizedCaseInsensitiveContains(q)
                || $0.band.localizedCaseInsensitiveContains(q)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(L10n.Internet.Repeater.selectUpstreamWifiNetwork)
                    .font(.headline)
                Spacer()
                if viewModel.isScanningRepeater {
                    ProgressView().controlSize(.small)
                }
                Button {
                    Task {
                        await viewModel.scanRepeater(
                            refresh: true,
                            dfsSupport: appViewModel.systemInfo?.softwareFeature?.dfsSupport
                        )
                    }
                } label: {
                    Label(L10n.Common.rescan, systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.isScanningRepeater)
                Button(L10n.Common.close) { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }

            Divider()

            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField(L10n.Internet.searchSsidBssidOrBand, text: $searchQuery)
                    .textFieldStyle(.roundedBorder)
                if !searchQuery.isEmpty {
                    Button {
                        searchQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L10n.Common.clearSearch)
                }
            }

            if !supportsEAP {
                InlineBannerView(tone: .warning, title: "", message: L10n.Internet.Repeater.currentFirmwareDoesNotSupport)
            }

            LoadingStateView(
                isLoading: viewModel.isScanningRepeater && viewModel.repeaterScanAPs.isEmpty,
                errorMessage: viewModel.repeaterScanAPs.isEmpty ? viewModel.repeaterScanError : nil,
                isEmpty: viewModel.repeaterScanAPs.isEmpty,
                loadingMessage: L10n.Internet.Repeater.scanningNearbyWifiNetworks,
                emptyTitle: L10n.Internet.Repeater.noWifiNetworksFound,
                emptySystemImage: "wifi.slash",
                retryAction: {
                    await viewModel.scanRepeater(
                        refresh: true,
                        dfsSupport: appViewModel.systemInfo?.softwareFeature?.dfsSupport
                    )
                }
            ) {
                let aps = filteredAPs
                if aps.isEmpty {
                    EmptyInlineStateView(
                        title: L10n.Internet.noMatchingWifiFound,
                        systemImage: "magnifyingglass",
                        description: L10n.Internet.noScanResultsMatching(searchQuery)
                    )
                    .frame(maxHeight: .infinity)
                } else {
                    List(aps) { ap in
                        let isUnsupportedEAP = ap.securityMode == .enterpriseEAP && !supportsEAP
                        HStack(spacing: 12) {
                            Image(systemName: ap.securityMode == .open ? "wifi" : "lock.fill")
                                .foregroundStyle(Color.accentColor)
                            VStack(alignment: .leading, spacing: 4) {
                                FlowLayout(spacing: 6, lineSpacing: 4) {
                                    Text(ap.ssid.isEmpty ? L10n.Internet.hiddenNetwork : ap.ssid)
                                        .font(.callout.weight(.medium))
                                    if ap.saved == true {
                                        StatusBadgeView(text: L10n.Internet.Repeater.saved, tone: .positive)
                                    }
                                    if ap.dfs == true {
                                        StatusBadgeView(text: "DFS", tone: .warning)
                                    }
                                    if ap.mloSupport == true {
                                        StatusBadgeView(text: "MLO", tone: .accent)
                                    }
                                    if isUnsupportedEAP {
                                        StatusBadgeView(text: L10n.Internet.Repeater.eapUnsupported, tone: .warning)
                                    }
                                }
                                HStack(spacing: 4) {
                                    Text(L10n.Internet.Repeater.channel(ap.band.uppercased(), ap.channel, ap.securityMode.title))
                                    Text(ap.bssid)
                                        .monospaced()
                                }
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(L10n.verbatim("\(ap.signal) dBm"))
                                .font(.caption)
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                            Button(L10n.Common.select) {
                                onSelectAP(ap)
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(isUnsupportedEAP)
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
        }
        .padding(20)
        .frame(minWidth: 580, minHeight: 460)
    }
}

private struct RepeaterConnectSheet: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: InternetViewModel
    @Binding var isPresented: Bool

    private var securityMode: RepeaterSecurityMode {
        viewModel.selectedRepeaterAP?.securityMode ?? .psk
    }

    private var supportsEAP: Bool {
        appViewModel.systemInfo?.softwareFeature?.repeaterEap ?? true
    }

    private var isFormInvalid: Bool {
        if viewModel.connectSSID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return true
        }
        if securityMode == .enterpriseEAP && !supportsEAP {
            return true
        }
        return false
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L10n.Internet.Repeater.connectToWifiRepeater)
                .font(.headline)

            Form {
                TextField(L10n.verbatim("SSID"), text: $viewModel.connectSSID)

                if securityMode == .enterpriseEAP {
                    if supportsEAP {
                        TextField(L10n.Internet.Repeater.n8021xIdentity, text: $viewModel.connectIdentity)
                        LabeledContent(L10n.Common.password) {
                            RevealableSecureField(L10n.Common.password, text: $viewModel.connectKey, roundedBorder: false)
                                .labelsHidden()
                        }
                    } else {
                        Text(L10n.Internet.Repeater.currentFirmwareDoesNotSupport8021x)
                            .font(.callout)
                            .foregroundStyle(.red)
                    }
                } else if securityMode != .open {
                    LabeledContent(L10n.Common.wifiPassword) {
                        RevealableSecureField(L10n.Common.wifiPassword, text: $viewModel.connectKey, roundedBorder: false)
                            .labelsHidden()
                    }
                }

                Toggle(L10n.Internet.Repeater.rememberThisNetwork, isOn: $viewModel.connectRemember)
                Toggle(L10n.Internet.Repeater.lockBssid(viewModel.connectBSSID), isOn: $viewModel.connectLockBSSID)
                    .disabled(viewModel.connectBSSID.isEmpty)
                Toggle(L10n.Internet.Repeater.useDisguiseMode, isOn: $viewModel.connectDisguise)
                Toggle(L10n.Internet.Repeater.autoHandleCaptivePortal, isOn: $viewModel.connectAutoPortal)

                Picker(L10n.Common.protocolLabel, selection: $viewModel.connectProtocol) {
                    Text(L10n.verbatim("DHCP")).tag(CableProtocol.dhcp)
                    Text(L10n.Common.staticIp).tag(CableProtocol.staticIP)
                }
                .pickerStyle(.segmented)

                if viewModel.connectProtocol == .staticIP {
                    TextField(L10n.Common.ipAddress, text: $viewModel.connectStaticIP)
                    TextField(L10n.Common.subnetMask, text: $viewModel.connectStaticNetmask)
                    TextField(L10n.Common.defaultGateway, text: $viewModel.connectStaticGateway)
                    TextField(L10n.verbatim("DNS 1"), text: $viewModel.connectStaticDNS1)
                    TextField(L10n.verbatim("DNS 2"), text: $viewModel.connectStaticDNS2)
                }

                if !viewModel.connectDisguise {
                    Picker(L10n.Internet.Repeater.macAddressMode, selection: $viewModel.connectMacMode) {
                        Text(L10n.Internet.Repeater.factoryDefault).tag("default")
                        Text(L10n.Internet.Repeater.cloneMac).tag("clone")
                        Text(L10n.Common.randomMac).tag("random")
                    }
                    if viewModel.connectMacMode == "clone" {
                        TextField(L10n.Common.macAddress, text: $viewModel.connectManualMac)
                    } else if viewModel.connectMacMode == "random" {
                        LabeledContent(L10n.Internet.Repeater.randomMacAddress) {
                            HStack(spacing: 8) {
                                Text(viewModel.connectRandomMac)
                                    .font(.callout.monospaced())
                                    .textSelection(.enabled)
                                Button(L10n.Internet.Repeater.generateRandom) {
                                    viewModel.regenerateConnectRandomMac()
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                        Picker(L10n.Internet.Repeater.rotationFrequency, selection: $viewModel.connectRandomUpdate) {
                            Text(L10n.Internet.Repeater.thisTimeOnly).tag("none")
                            Text(L10n.Internet.Repeater.everyReboot).tag("reboot")
                            Text(L10n.Internet.Repeater.rotateDaily).tag("time")
                        }
                        if viewModel.connectRandomUpdate == "time" {
                            Stepper(L10n.Internet.Repeater.rotationIntervalDays(viewModel.connectRandomPeriodDays), value: $viewModel.connectRandomPeriodDays, in: 1...30)
                        }
                    }
                }

                TextField(L10n.Internet.Repeater.ttlOptional1255, text: $viewModel.connectTTL)
                TextField(L10n.Internet.Repeater.ipv6HlOptional1255, text: $viewModel.connectTTLIPv6)
                TextField(L10n.Internet.Repeater.mtuOptional5769200, text: $viewModel.connectMTU)
            }
            .formStyle(.grouped)

            HStack {
                Spacer()
                Button(L10n.Common.cancel) { isPresented = false }
                    .keyboardShortcut(.cancelAction)
                SaveActionButton(
                    title: L10n.Common.connect,
                    savingTitle: L10n.Internet.connecting,
                    isSaving: viewModel.isConnectingRepeater,
                    isDisabled: isFormInvalid
                ) {
                    if await viewModel.connectRepeaterFromForm(supportsEAP: supportsEAP) {
                        isPresented = false
                    }
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(minWidth: 500, minHeight: 520)
        .onAppear {
            if viewModel.connectSSID.isEmpty, let ap = viewModel.selectedRepeaterAP {
                viewModel.prepareConnectSheet(for: ap)
            }
        }
    }
}
