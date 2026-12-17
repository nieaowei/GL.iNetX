import SwiftUI

struct MultiWANView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: InternetViewModel

    @State private var showSensitivitySheet = false

    private var hiddenFeatures: [String] {
        appViewModel.systemInfo?.hiddenFeatures ?? []
    }

    private var reloadTrigger: InternetReloadTrigger {
        InternetReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    var body: some View {
        let configMap = Dictionary(
            uniqueKeysWithValues: (viewModel.multiWANConfig?.interfaces ?? []).map { ($0.interface, $0) }
        )
        let visible = viewModel.multiWANPriorityOrder.compactMap { configMap[$0] }

        LoadingStateView(
            isLoading: viewModel.multiWANIsLoading && viewModel.multiWANConfig == nil,
            errorMessage: viewModel.multiWANErrorMessage,
            isEmpty: visible.isEmpty && viewModel.multiWANPriorityOrder.isEmpty,
            emptyTitle: L10n.Internet.MultiWAN.noMultiWanInterfaceConfigs,
            emptySystemImage: "arrow.triangle.branch",
            retryAction: {
                await viewModel.loadMultiWAN(hiddenFeatures: hiddenFeatures)
            }
        ) {
            PageScrollContainer(maxWidth: .standard) {
                SectionCardView(
                        title: L10n.Internet.MultiWAN.multiwanLoadBalancing,
                        systemImage: "arrow.triangle.branch",
                        subtitle: L10n.Internet.MultiWAN.configureFailoverPriorityLoadBalancing
                    ) {
                        VStack(alignment: .leading, spacing: 14) {
                            Picker(L10n.Common.operatingMode, selection: $viewModel.multiWANMode) {
                                ForEach(MultiWANMode.allCases) { mode in
                                    Text(mode.title).tag(mode)
                                }
                            }
                            .pickerStyle(.segmented)

                            Text(viewModel.multiWANMode.description)
                                .font(.caption)
                                .foregroundStyle(.secondary)

                            Divider()

                            if viewModel.multiWANMode == .failover {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text(L10n.Internet.MultiWAN.priorityOrderLowerNumberHigher)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)

                                    ForEach(Array(viewModel.multiWANPriorityOrder.enumerated()), id: \.element) { index, iface in
                                        let cfg = configMap[iface]
                                        let health = cfg.map { viewModel.multiWANHealthTone(for: $0) }
                                        HStack(spacing: 12) {
                                            Text(L10n.verbatim("#\(index + 1)"))
                                                .font(.callout.weight(.semibold))
                                                .monospacedDigit()
                                                .frame(width: 30, alignment: .leading)

                                            Text(viewModel.multiWANDisplayName(for: iface))
                                                .font(.callout.weight(.medium))

                                            if let health {
                                                StatusBadgeView(text: health.label, tone: health.tone)
                                            }

                                            Spacer()

                                            HStack(spacing: 4) {
                                                Button {
                                                    viewModel.moveMultiWANInterface(interface: iface, delta: -1)
                                                } label: {
                                                    Image(systemName: "arrow.up")
                                                }
                                                .buttonStyle(.bordered)
                                                .disabled(index == 0)
                                                .help(L10n.Internet.MultiWAN.movePriorityUp)
                                                .accessibilityLabel(L10n.Internet.MultiWAN.movePriorityUp)

                                                Button {
                                                    viewModel.moveMultiWANInterface(interface: iface, delta: 1)
                                                } label: {
                                                    Image(systemName: "arrow.down")
                                                }
                                                .buttonStyle(.bordered)
                                                .disabled(index == viewModel.multiWANPriorityOrder.count - 1)
                                                .help(L10n.Internet.MultiWAN.movePriorityDown)
                                                .accessibilityLabel(L10n.Internet.MultiWAN.movePriorityDown)
                                            }
                                        }
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 8)
                                        .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 8))
                                    }
                                }
                            } else {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text(L10n.Internet.MultiWAN.loadWeight0ExcludesLoad)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)

                                    ForEach(viewModel.multiWANPriorityOrder, id: \.self) { iface in
                                        HStack {
                                            Text(viewModel.multiWANDisplayName(for: iface))
                                                .font(.callout.weight(.medium))
                                            Spacer()
                                            Picker(
                                                L10n.Internet.MultiWAN.weight,
                                                selection: Binding(
                                                    get: { viewModel.multiWANWeights[iface] ?? 1 },
                                                    set: { viewModel.multiWANWeights[iface] = $0 }
                                                )
                                            ) {
                                                ForEach(0...10, id: \.self) { weight in
                                                    Text(weight == 0 ? L10n.Internet.MultiWAN.n0Disabled : "\(weight)").tag(weight)
                                                }
                                            }
                                            .labelsHidden()
                                            .frame(width: 120)
                                        }
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 8))
                                    }
                                }
                            }

                            HStack {
                                Spacer()
                                SaveActionButton(title: L10n.Common.apply, isSaving: viewModel.multiWANIsSaving) {
                                    await viewModel.saveMultiWANConfig(hiddenFeatures: hiddenFeatures)
                                }
                            }
                        }
                    }

                    SectionCardView(
                        title: L10n.Internet.MultiWAN.interfaceStatusTracking,
                        systemImage: "waveform.path.ecg",
                        subtitle: L10n.Internet.MultiWAN.customizeConnectivityChecksFailover
                    ) {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text(L10n.Internet.MultiWAN.currentSensitivityS(MultiWANSensitivityLevel(rawValue: viewModel.multiWANSensitivity.level)?.title ?? viewModel.multiWANSensitivity.level, viewModel.multiWANSensitivity.val))
                                    .font(.callout)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Button {
                                    showSensitivitySheet = true
                                } label: {
                                    Label(L10n.Internet.MultiWAN.sensitivityOptions, systemImage: "slider.horizontal.3")
                                }
                                .buttonStyle(.bordered)
                            }

                            Divider()

                            ForEach(visible) { config in
                                let health = viewModel.multiWANHealthTone(for: config)
                                HStack(alignment: .center, spacing: 12) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack(spacing: 8) {
                                            Text(viewModel.multiWANDisplayName(for: config.interface))
                                                .font(.callout.weight(.medium))
                                            StatusBadgeView(text: health.label, tone: health.tone)
                                        }

                                        if !config.enableCheck {
                                            Text(L10n.Internet.MultiWAN.physicalLinkOnlyInterfaceTracking)
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        } else {
                                            let modeTitle = MultiWANTrackMode(rawValue: config.trackMode)?.title ?? L10n.Internet.normal
                                            let methodTitle = MultiWANTrackMethod(rawValue: config.trackMethod)?.title ?? "Ping"
                                            let protoTitle = MultiWANTrackProto(rawValue: config.trackProto)?.title ?? L10n.Internet.MultiWAN.both
                                            Text(L10n.Internet.MultiWAN.checkModeFormatted(modeTitle, methodTitle, protoTitle))
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }

                                        if let partialWarning = health.partialWarning {
                                            Text(partialWarning)
                                                .font(.caption)
                                                .foregroundStyle(.orange)
                                        }
                                    }

                                    Spacer()

                                    Button(L10n.Common.settings) {
                                        viewModel.editingTrackConfig = config
                                    }
                                    .buttonStyle(.bordered)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 8))
                            }
                        }
                    }
            }
        }
        .navigationTitle(L10n.Common.multiwan)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                ToolbarRefreshControls(isRefreshing: viewModel.multiWANIsLoading) {
                    await viewModel.loadMultiWAN(hiddenFeatures: hiddenFeatures)
                }
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            await viewModel.loadMultiWAN(hiddenFeatures: hiddenFeatures)
        }
        .alert(L10n.Internet.MultiWAN.loadBalancingTip, isPresented: $viewModel.showWeightWarningConfirmation) {
            Button(L10n.Common.cancel, role: .cancel) {}
            Button(L10n.Common.continueApply) {
                Task {
                    await viewModel.saveMultiWANConfig(
                        forceLowWeightCount: true,
                        hiddenFeatures: hiddenFeatures
                    )
                }
            }
        } message: {
            Text(L10n.Internet.MultiWAN.leastTwoInterfacesNonZero)
        }
        .sheet(item: $viewModel.editingTrackConfig) { config in
            MultiWANTrackingSheet(
                viewModel: viewModel,
                initialConfig: config,
                hiddenFeatures: hiddenFeatures
            )
        }
        .sheet(isPresented: $showSensitivitySheet) {
            MultiWANSensitivitySheet(
                viewModel: viewModel,
                initialSensitivity: viewModel.multiWANSensitivity,
                isPresented: $showSensitivitySheet
            )
        }
    }
}

private struct MultiWANTrackingSheet: View {
    @Bindable var viewModel: InternetViewModel
    let hiddenFeatures: [String]
    @Environment(\.dismiss) private var dismiss

    @State private var interfaceName: String
    @State private var enableCheck: Bool
    @State private var trackMode: Int
    @State private var trackProto: Int
    @State private var trackMethod: Int
    @State private var enableSSL: Bool
    @State private var ipv4Slots: [String]
    @State private var ipv6Slots: [String]

    init(viewModel: InternetViewModel, initialConfig: MultiWANInterfaceConfig, hiddenFeatures: [String]) {
        self.viewModel = viewModel
        self.hiddenFeatures = hiddenFeatures
        _interfaceName = State(initialValue: initialConfig.interface)
        _enableCheck = State(initialValue: initialConfig.enableCheck)
        _trackMode = State(initialValue: initialConfig.trackMode)
        _trackProto = State(initialValue: initialConfig.trackProto)
        _trackMethod = State(initialValue: initialConfig.trackMethod)
        _enableSSL = State(initialValue: initialConfig.enableSSL)

        var v4 = initialConfig.trackIPv4
        while v4.count < 4 { v4.append("") }
        _ipv4Slots = State(initialValue: Array(v4.prefix(4)))

        var v6 = initialConfig.trackIPv6
        while v6.count < 4 { v6.append("") }
        _ipv6Slots = State(initialValue: Array(v6.prefix(4)))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L10n.Internet.MultiWAN.interfaceStatusTrackingFormatted(viewModel.multiWANDisplayName(for: interfaceName)))
                .font(.headline)

            Form {
                Toggle(L10n.Internet.MultiWAN.enableInterfaceTracking, isOn: $enableCheck)

                if enableCheck {
                    Picker(L10n.Internet.MultiWAN.checkMode, selection: $trackMode) {
                        ForEach(MultiWANTrackMode.allCases) { mode in
                            Text(mode.title).tag(mode.rawValue)
                        }
                    }

                    Picker(L10n.Internet.MultiWAN.checkProtocol, selection: $trackProto) {
                        ForEach(MultiWANTrackProto.allCases) { proto in
                            Text(proto.title).tag(proto.rawValue)
                        }
                    }

                    Picker(L10n.Internet.MultiWAN.checkCommand, selection: $trackMethod) {
                        ForEach(MultiWANTrackMethod.allCases) { method in
                            Text(method.title).tag(method.rawValue)
                        }
                    }

                    if trackMethod == MultiWANTrackMethod.http.rawValue {
                        Toggle(L10n.Internet.MultiWAN.enableSslHttps, isOn: $enableSSL)
                    }

                    if trackProto == MultiWANTrackProto.ipv4.rawValue
                        || trackProto == MultiWANTrackProto.both.rawValue {
                        Section(L10n.Internet.MultiWAN.trackIpv4AddressesFirst2) {
                            ForEach(0..<4, id: \.self) { idx in
                                TextField(idx < 2 ? L10n.Internet.MultiWAN.requiredIpv4Address(idx + 1) : L10n.Internet.MultiWAN.optionalIpv4Address(idx + 1), text: $ipv4Slots[idx])
                            }
                        }
                    }

                    if trackProto == MultiWANTrackProto.ipv6.rawValue
                        || trackProto == MultiWANTrackProto.both.rawValue {
                        Section(L10n.Internet.MultiWAN.trackIpv6AddressesFirst2) {
                            ForEach(0..<4, id: \.self) { idx in
                                TextField(idx < 2 ? L10n.Internet.MultiWAN.requiredIpv6Address(idx + 1) : L10n.Internet.MultiWAN.optionalIpv6Address(idx + 1), text: $ipv6Slots[idx])
                            }
                        }
                    }
                }
            }
            .formStyle(.grouped)

            HStack {
                Spacer()
                Button(L10n.Common.cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                SaveActionButton(title: L10n.Common.save, isSaving: viewModel.multiWANIsSavingInterface) {
                    let draft = MultiWANInterfaceConfig(
                        interface: interfaceName,
                        enableCheck: enableCheck,
                        trackProto: trackProto,
                        trackMethod: trackMethod,
                        trackMode: trackMode,
                        trackIPv4: ipv4Slots,
                        trackIPv6: ipv6Slots,
                        enableSSL: enableSSL
                    )
                    if await viewModel.saveMultiWANInterfaceTracking(draft, hiddenFeatures: hiddenFeatures) {
                        dismiss()
                    }
                }
            }
        }
        .padding(20)
        .frame(minWidth: 500, minHeight: 500)
    }
}

private struct MultiWANSensitivitySheet: View {
    @Bindable var viewModel: InternetViewModel
    @Binding var isPresented: Bool

    @State private var level: String
    @State private var val: Double

    init(viewModel: InternetViewModel, initialSensitivity: MultiWANSensitivity, isPresented: Binding<Bool>) {
        self.viewModel = viewModel
        self._isPresented = isPresented
        _level = State(initialValue: initialSensitivity.level)
        _val = State(initialValue: Double(max(1, min(90, initialSensitivity.val))))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L10n.Internet.MultiWAN.failoverSensitivityOptions)
                .font(.headline)

            Form {
                Picker(L10n.Internet.MultiWAN.sensitivityLevel, selection: $level) {
                    ForEach(MultiWANSensitivityLevel.allCases) { item in
                        Text(item.title).tag(item.rawValue)
                    }
                }
                .pickerStyle(.segmented)

                if level == MultiWANSensitivityLevel.custom.rawValue {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(L10n.Internet.MultiWAN.checkInterval)
                            Spacer()
                            Text(L10n.Internet.MultiWAN.sec(Int(val)))
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                        Slider(value: $val, in: 1...90, step: 1)
                    }
                }
            }
            .formStyle(.grouped)

            HStack {
                Spacer()
                Button(L10n.Common.cancel) { isPresented = false }
                    .keyboardShortcut(.cancelAction)
                SaveActionButton(title: L10n.Common.apply, isSaving: viewModel.multiWANIsSavingSensitivity) {
                    let payload = MultiWANSensitivity(level: level, val: Int(val))
                    if await viewModel.saveMultiWANSensitivity(payload) {
                        isPresented = false
                    }
                }
            }
        }
        .padding(20)
        .frame(minWidth: 440, minHeight: 260)
    }
}
