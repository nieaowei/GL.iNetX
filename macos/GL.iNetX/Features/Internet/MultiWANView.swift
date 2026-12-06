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
            emptyTitle: "暂无多线接口配置",
            emptySystemImage: "arrow.triangle.branch",
            retryAction: {
                await viewModel.loadMultiWAN(hiddenFeatures: hiddenFeatures)
            }
        ) {
            PageScrollContainer(maxWidth: .standard) {
                SectionCardView(
                        title: "多线负载策略",
                        systemImage: "arrow.triangle.branch",
                        subtitle: "配置多路互联网出口的故障转移优先级或负载均衡权重"
                    ) {
                        VStack(alignment: .leading, spacing: 14) {
                            Picker("工作模式", selection: $viewModel.multiWANMode) {
                                ForEach(MultiWANMode.allCases) { mode in
                                    Text(localizedDisplayString(mode.title)).tag(mode)
                                }
                            }
                            .pickerStyle(.segmented)

                            Text(viewModel.multiWANMode.description)
                                .font(.caption)
                                .foregroundStyle(.secondary)

                            Divider()

                            if viewModel.multiWANMode == .failover {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("优先级顺序（数字越小优先级越高）")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)

                                    ForEach(Array(viewModel.multiWANPriorityOrder.enumerated()), id: \.element) { index, iface in
                                        let cfg = configMap[iface]
                                        let health = cfg.map { viewModel.multiWANHealthTone(for: $0) }
                                        HStack(spacing: 12) {
                                            Text("#\(index + 1)")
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
                                                .help("上移优先级")
                                                .accessibilityLabel("上移优先级")

                                                Button {
                                                    viewModel.moveMultiWANInterface(interface: iface, delta: 1)
                                                } label: {
                                                    Image(systemName: "arrow.down")
                                                }
                                                .buttonStyle(.bordered)
                                                .disabled(index == viewModel.multiWANPriorityOrder.count - 1)
                                                .help("下移优先级")
                                                .accessibilityLabel("下移优先级")
                                            }
                                        }
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 8)
                                        .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 8))
                                    }
                                }
                            } else {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("负载比例（0 表示不参与负载均衡，建议至少配置 2 个非零接口）")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)

                                    ForEach(viewModel.multiWANPriorityOrder, id: \.self) { iface in
                                        HStack {
                                            Text(viewModel.multiWANDisplayName(for: iface))
                                                .font(.callout.weight(.medium))
                                            Spacer()
                                            Picker(
                                                "权重",
                                                selection: Binding(
                                                    get: { viewModel.multiWANWeights[iface] ?? 1 },
                                                    set: { viewModel.multiWANWeights[iface] = $0 }
                                                )
                                            ) {
                                                ForEach(0...10, id: \.self) { weight in
                                                    Text(weight == 0 ? "0 (禁用)" : "\(weight)").tag(weight)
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
                                SaveActionButton(title: "应用", isSaving: viewModel.multiWANIsSaving) {
                                    await viewModel.saveMultiWANConfig(hiddenFeatures: hiddenFeatures)
                                }
                            }
                        }
                    }

                    SectionCardView(
                        title: "接口状态跟踪",
                        systemImage: "waveform.path.ecg",
                        subtitle: "自定义各接口的连通性检测方式与切换灵敏度"
                    ) {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text("当前灵敏度：\(MultiWANSensitivityLevel(rawValue: viewModel.multiWANSensitivity.level)?.title ?? viewModel.multiWANSensitivity.level) (\(viewModel.multiWANSensitivity.val) 秒)")
                                    .font(.callout)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Button {
                                    showSensitivitySheet = true
                                } label: {
                                    Label("灵敏度选项", systemImage: "slider.horizontal.3")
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
                                            Text("仅物理连接状态（未启用网络跟踪检测）")
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        } else {
                                            let modeTitle = MultiWANTrackMode(rawValue: config.trackMode)?.title ?? "普通"
                                            let methodTitle = MultiWANTrackMethod(rawValue: config.trackMethod)?.title ?? "Ping"
                                            let protoTitle = MultiWANTrackProto(rawValue: config.trackProto)?.title ?? "同时"
                                            Text("检测模式：\(modeTitle) · \(methodTitle) · \(protoTitle)")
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

                                    Button("设置") {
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
        .navigationTitle("多线负载")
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
        .alert("负载均衡配置提示", isPresented: $viewModel.showWeightWarningConfirmation) {
            Button("取消", role: .cancel) {}
            Button("继续应用") {
                Task {
                    await viewModel.saveMultiWANConfig(
                        forceLowWeightCount: true,
                        hiddenFeatures: hiddenFeatures
                    )
                }
            }
        } message: {
            Text("至少需要配置两个负载比例不为零的接口才能发挥负载均衡效果。确定要继续应用当前配置吗？")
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
            Text("\(viewModel.multiWANDisplayName(for: interfaceName)) — 接口状态跟踪")
                .font(.headline)

            Form {
                Toggle("启用接口状态跟踪", isOn: $enableCheck)

                if enableCheck {
                    Picker("检测模式", selection: $trackMode) {
                        ForEach(MultiWANTrackMode.allCases) { mode in
                            Text(localizedDisplayString(mode.title)).tag(mode.rawValue)
                        }
                    }

                    Picker("检测协议", selection: $trackProto) {
                        ForEach(MultiWANTrackProto.allCases) { proto in
                            Text(localizedDisplayString(proto.title)).tag(proto.rawValue)
                        }
                    }

                    Picker("检测命令", selection: $trackMethod) {
                        ForEach(MultiWANTrackMethod.allCases) { method in
                            Text(localizedDisplayString(method.title)).tag(method.rawValue)
                        }
                    }

                    if trackMethod == MultiWANTrackMethod.http.rawValue {
                        Toggle("启用 SSL (HTTPS)", isOn: $enableSSL)
                    }

                    if trackProto == MultiWANTrackProto.ipv4.rawValue
                        || trackProto == MultiWANTrackProto.both.rawValue {
                        Section("追踪 IPv4 地址（前 2 项必填）") {
                            ForEach(0..<4, id: \.self) { idx in
                                TextField(idx < 2 ? "必填 IPv4 地址 \(idx + 1)" : "可选 IPv4 地址 \(idx + 1)", text: $ipv4Slots[idx])
                            }
                        }
                    }

                    if trackProto == MultiWANTrackProto.ipv6.rawValue
                        || trackProto == MultiWANTrackProto.both.rawValue {
                        Section("追踪 IPv6 地址（前 2 项必填）") {
                            ForEach(0..<4, id: \.self) { idx in
                                TextField(idx < 2 ? "必填 IPv6 地址 \(idx + 1)" : "可选 IPv6 地址 \(idx + 1)", text: $ipv6Slots[idx])
                            }
                        }
                    }
                }
            }
            .formStyle(.grouped)

            HStack {
                Spacer()
                Button("取消") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                SaveActionButton(title: "保存", isSaving: viewModel.multiWANIsSavingInterface) {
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
            Text("状态切换灵敏度选项")
                .font(.headline)

            Form {
                Picker("灵敏度等级", selection: $level) {
                    ForEach(MultiWANSensitivityLevel.allCases) { item in
                        Text(localizedDisplayString(item.title)).tag(item.rawValue)
                    }
                }
                .pickerStyle(.segmented)

                if level == MultiWANSensitivityLevel.custom.rawValue {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("检测周期")
                            Spacer()
                            Text("\(Int(val)) 秒")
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
                Button("取消") { isPresented = false }
                    .keyboardShortcut(.cancelAction)
                SaveActionButton(title: "应用", isSaving: viewModel.multiWANIsSavingSensitivity) {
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
