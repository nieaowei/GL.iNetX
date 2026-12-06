import SwiftUI

struct QoSSettingsView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: NetworkF211ViewModel

    @State private var draftEnable: Bool = false
    @State private var draftUpload: String = ""
    @State private var draftDownload: String = ""
    @State private var draftActiveMode: NetworkQoSActiveMode = .device
    @State private var draftDeviceMACs: [String] = []
    @State private var draftManualMAC: String = ""
    private struct EditableQoSAdvancedRule: Identifiable, Equatable {
        let id: UUID
        var rule: NetworkQoSAdvancedRule

        init(id: UUID = UUID(), rule: NetworkQoSAdvancedRule) {
            self.id = id
            self.rule = rule
        }
    }

    @State private var draftAppPriority: NetworkQoSAppPriority = NetworkQoSAppPriority()
    @State private var draftAdvancedRules: [EditableQoSAdvancedRule] = []

    @State private var validationError: String?
    @State private var showConflictAlert: Bool = false
    @State private var showCustomPrioritySheet: Bool = false
    @State private var ruleEditorContext: QoSRuleEditorContext?

    private struct QoSRuleEditorContext: Identifiable {
        let id = UUID()
        let editingRuleID: UUID?
        let rule: NetworkQoSAdvancedRule
    }

    private var reloadTrigger: NetworkReloadTrigger {
        NetworkReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var isOperationLocked: Bool {
        !viewModel.isRouterMode || viewModel.isTapS2sActive || viewModel.isSQMActive || viewModel.isSavingQoS
    }

    private var hasUnsavedQoSChanges: Bool {
        guard viewModel.hasLoadedQoS else { return false }
        let cfg = viewModel.qosConfig
        return draftEnable != cfg.enable
            || draftUpload != cfg.upload
            || draftDownload != cfg.download
            || draftActiveMode != cfg.resolvedActiveMode
            || draftAdvancedRules.map(\.rule) != cfg.advancedRules
    }

    private var canActivateDPI: Bool {
        viewModel.isNetworkOnline && viewModel.isTimeSynced && !viewModel.isActivatingDPI
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingQoS && !viewModel.hasLoadedQoS,
            errorMessage: viewModel.hasLoadedQoS ? nil : viewModel.qosErrorMessage,
            retryAction: {
                await viewModel.loadQoSData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
            }
        ) {
            PageScrollContainer(maxWidth: .standard) {
                NetworkNonRouterModeBanner(
                    systemStatus: viewModel.systemStatus,
                    featureName: "QoS 智能流控"
                )

                if viewModel.isSQMActive {
                    NetworkWarningBanner(
                        tone: .warning,
                        title: "当前已开启 SQM 队列管理",
                        message: "DPI QoS 与 SQM 互斥。启用 QoS 前请先前往「\(SidebarDestination.sqm.breadcrumbPath)」关闭 SQM 功能。",
                        actionTitle: "前往 SQM",
                        action: {
                            appViewModel.requestNavigation(to: .sqm)
                        }
                    )
                }

                if !viewModel.isDPIActivated {
                    dpiActivationCard
                } else {
                    if viewModel.isNetNATActive || viewModel.isSpeedLimitActive {
                        NetworkWarningBanner(
                            tone: .warning,
                            title: "存在关联/互斥设置",
                            message: "启用 QoS 将影响：\(qosWarningFeaturesText)。提交启用前请注意。"
                        )
                    }
                    qosConfigurationCard
                    if let stats = viewModel.dpiStats {
                        dpiStatsSummaryCard(stats)
                    }
                }
            }
        }
        .navigationTitle("QoS")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if viewModel.isRefreshingQoS {
                    ProgressView()
                        .controlSize(.small)
                }
                Button {
                    Task {
                        await viewModel.loadQoSData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
                    }
                } label: {
                    Label("刷新", systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.isLoadingQoS || viewModel.isRefreshingQoS)
            }
        }
        .alert("确认启用 QoS？", isPresented: $showConflictAlert) {
            Button("继续应用", role: .destructive) {
                Task { await submitQoS() }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("当前路由器已开启 \(qosWarningFeaturesText)。开启 QoS 后可能使其失效或与客户端限速策略冲突。")
        }
        .sheet(isPresented: $showCustomPrioritySheet) {
            QoSCustomPrioritySheet(appPriority: $draftAppPriority)
        }
        .sheet(item: $ruleEditorContext) { context in
            let currentEditingIndex = context.editingRuleID.flatMap { targetID in
                draftAdvancedRules.firstIndex(where: { $0.id == targetID })
            }
            QoSAdvancedRuleEditorSheet(
                editingIndex: currentEditingIndex,
                initialRule: context.rule,
                existingRules: draftAdvancedRules.map(\.rule),
                subnets: viewModel.availableSubnets,
                clients: viewModel.availableClients
            ) { savedRule in
                if let targetID = context.editingRuleID,
                   let idx = draftAdvancedRules.firstIndex(where: { $0.id == targetID }) {
                    draftAdvancedRules[idx].rule = savedRule
                } else {
                    draftAdvancedRules.append(EditableQoSAdvancedRule(rule: savedRule))
                }
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            await viewModel.loadQoSData(
                systemInfo: appViewModel.systemInfo,
                isBackgroundRefresh: viewModel.hasLoadedQoS
            )
            syncDraftFromConfig()
        }
        .onChange(of: viewModel.qosConfig) { oldValue, _ in
            if draftEnable == oldValue.enable
                && draftActiveMode == oldValue.resolvedActiveMode
                && draftAdvancedRules.map(\.rule) == oldValue.advancedRules {
                syncDraftFromConfig()
            }
        }
        .onChange(of: hasUnsavedQoSChanges) { _, dirty in
            appViewModel.setUnsavedChanges(dirty, forPage: "QoS")
        }
        .onDisappear {
            appViewModel.setUnsavedChanges(false, forPage: "QoS")
            viewModel.stopSpeedtestPolling()
        }
    }

    private var qosWarningFeaturesText: String {
        var items: [String] = []
        if viewModel.isNetNATActive { items.append("网络加速 (NAT Acceleration)") }
        if viewModel.isSpeedLimitActive { items.append("客户端限速 (Speed Limit)") }
        return items.joined(separator: "、")
    }

    private var dpiActivationCard: some View {
        SectionCardView(
            title: "需要激活 DPI 深度包识别引擎",
            systemImage: "sparkles.rectangle.stack",
            subtitle: "QoS 应用识别与优先级调度依赖路由器内置 DPI 基础服务（当前状态：未激活）。"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    StatusBadgeView(
                        text: viewModel.isNetworkOnline ? "互联网在线" : "互联网离线",
                        tone: viewModel.isNetworkOnline ? .positive : .critical
                    )
                    StatusBadgeView(
                        text: viewModel.isTimeSynced ? "系统时间已同步" : "系统时间未同步",
                        tone: viewModel.isTimeSynced ? .positive : .warning
                    )
                }

                if !viewModel.isNetworkOnline || !viewModel.isTimeSynced {
                    Text("激活 DPI 服务需要路由器联网且完成 NTP 时间同步。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                HStack {
                    Spacer()
                    SaveActionButton(
                        title: "激活 DPI 服务",
                        savingTitle: "正在激活 (最长 60s)...",
                        isSaving: viewModel.isActivatingDPI,
                        isDisabled: !canActivateDPI
                    ) {
                        await viewModel.activateDPIForQoS()
                    }
                }
            }
        }
    }

    private var qosConfigurationCard: some View {
        SectionCardView(
            title: "QoS 智能优先级配置",
            systemImage: "speedometer",
            subtitle: "设置外网上下行带宽上限，并按设备、应用或五元组规则分配优先级。",
            showsContent: draftEnable,
            headerAccessory: {
                HStack(spacing: 8) {
                    if viewModel.isSavingQoS {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Toggle(
                        "启用 QoS",
                        isOn: Binding(
                            get: { draftEnable },
                            set: { newValue in
                                draftEnable = newValue
                                if !newValue && viewModel.qosConfig.enable {
                                    validationError = nil
                                    Task {
                                        let ok = await submitQoS()
                                        if !ok {
                                            syncDraftFromConfig()
                                        }
                                    }
                                }
                            }
                        )
                    )
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .disabled(isOperationLocked)
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("链路带宽参考 (Mbps)")
                            .font(.callout.weight(.medium))
                        Spacer()
                        Button {
                            Task {
                                if let result = await viewModel.runSpeedtest() {
                                    if result.uploadMbps >= 1 { draftUpload = String(result.uploadMbps) }
                                    if result.downloadMbps >= 1 { draftDownload = String(result.downloadMbps) }
                                }
                            }
                        } label: {
                            if viewModel.isRunningSpeedtest {
                                HStack(spacing: 6) {
                                    ProgressView()
                                        .controlSize(.small)
                                    Text("测速中 \(viewModel.speedtestProgress)%")
                                        .monospacedDigit()
                                }
                            } else {
                                Label("一键测速填充", systemImage: "gauge.with.dots.needle.67percent")
                            }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(isOperationLocked || viewModel.isRunningSpeedtest)
                    }

                    FlowLayout(spacing: 16) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("上传带宽 (1 ~ 10000 Mbps)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            TextField("例如 100", text: $draftUpload)
                                .textFieldStyle(.roundedBorder)
                                .monospacedDigit()
                                .frame(minWidth: 160, maxWidth: 220)
                                .disabled(isOperationLocked)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text("下载带宽 (1 ~ 10000 Mbps)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            TextField("例如 500", text: $draftDownload)
                                .textFieldStyle(.roundedBorder)
                                .monospacedDigit()
                                .frame(minWidth: 160, maxWidth: 220)
                                .disabled(isOperationLocked)
                        }
                    }
                }

                Divider()

                Picker("QoS 调度模式", selection: $draftActiveMode) {
                    ForEach(NetworkQoSActiveMode.allCases) { mode in
                        Text(localizedDisplayString(mode.title)).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .disabled(isOperationLocked)

                switch draftActiveMode {
                case .device:
                    devicePrioritySection
                case .app:
                    appPrioritySection
                case .advanced:
                    advancedRulesSection
                }

                if let validationError {
                    Text(validationError)
                        .font(.callout)
                        .foregroundStyle(.red)
                }

                HStack {
                    StatusBadgeView(
                        text: viewModel.qosConfig.enable ? "QoS 运行中" : "QoS 未启用",
                        tone: viewModel.qosConfig.enable ? .positive : .neutral
                    )
                    Spacer()
                    SaveActionButton(
                        title: "应用",
                        savingTitle: "正在保存...",
                        isSaving: viewModel.isSavingQoS,
                        isDisabled: isOperationLocked
                    ) {
                        await handleSaveTap()
                    }
                }
            }
        }
    }

    private var devicePrioritySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("高优先级设备 (\(draftDeviceMACs.count) / 10)")
                    .font(.callout.weight(.medium))
                Spacer()
                if !viewModel.availableClients.isEmpty {
                    Menu("从客户端添加") {
                        ForEach(viewModel.availableClients) { client in
                            let mac = client.normalizedMAC
                            Button("\(client.displayName) (\(mac))") {
                                addDeviceMAC(mac)
                            }
                            .disabled(draftDeviceMACs.contains(mac) || draftDeviceMACs.count >= 10)
                        }
                    }
                }
            }

            HStack(spacing: 8) {
                TextField("手动输入 MAC (AA:BB:CC:DD:EE:FF)", text: $draftManualMAC)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(.body, design: .monospaced))
                    .frame(minWidth: 220, maxWidth: 320)
                    .disabled(isOperationLocked || draftDeviceMACs.count >= 10)
                Button("添加") {
                    if let normalized = NetworkValidation.normalizeMAC(draftManualMAC) {
                        addDeviceMAC(normalized)
                        draftManualMAC = ""
                        validationError = nil
                    } else {
                        validationError = "MAC 地址格式无效，请使用 AA:BB:CC:DD:EE:FF 格式。"
                    }
                }
                .buttonStyle(.bordered)
                .disabled(isOperationLocked || draftDeviceMACs.count >= 10)
            }

            if draftDeviceMACs.isEmpty {
                EmptyInlineStateView(
                    title: "尚未添加高优先级设备",
                    systemImage: "desktopcomputer",
                    description: "可从上方客户端列表选择或手动输入 MAC 地址。"
                )
            } else {
                ForEach(draftDeviceMACs, id: \.self) { mac in
                    let clientName = viewModel.availableClients.first { $0.normalizedMAC == mac }?.displayName
                    HStack {
                        Text(clientName.map { "\($0) · \(mac)" } ?? mac)
                            .font(.system(.callout, design: .monospaced))
                        Spacer()
                        Button(role: .destructive) {
                            draftDeviceMACs.removeAll { $0 == mac }
                        } label: {
                            Image(systemName: "minus.circle")
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("移除优先设备")
                        .disabled(isOperationLocked)
                    }
                    .padding(.vertical, 4)
                    .padding(.horizontal, 10)
                    .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6))
                }
            }
        }
    }

    private var appPrioritySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("应用优先级场景")
                .font(.callout.weight(.medium))

            ForEach(NetworkQoSAppPresetMode.allCases) { preset in
                HStack {
                    Button {
                        draftAppPriority.mode = preset.rawValue
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: draftAppPriority.mode == preset.rawValue ? "largecircle.fill.circle" : "circle")
                                .foregroundStyle(draftAppPriority.mode == preset.rawValue ? Color.accentColor : .secondary)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(localizedDisplayString(preset.title))
                                    .font(.body.weight(.medium))
                                    .foregroundStyle(.primary)
                                Text(preset.subtitle)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .disabled(isOperationLocked)

                    Spacer()

                    if preset == .custom {
                        Button("自定义分类优先级") {
                            draftAppPriority.mode = NetworkQoSAppPresetMode.custom.rawValue
                            showCustomPrioritySheet = true
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(isOperationLocked)
                    }
                }
                .padding(8)
                .background(Color.secondary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
            }
        }
    }

    private var advancedRulesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("高级流控规则 (\(draftAdvancedRules.count) / 10)")
                    .font(.callout.weight(.medium))
                Spacer()
                Button {
                    ruleEditorContext = QoSRuleEditorContext(
                        editingRuleID: nil,
                        rule: NetworkQoSAdvancedRule(ruleName: "", proto: "tcp udp", srcIP: "0.0.0.0/0", destPort: "")
                    )
                } label: {
                    Label("添加规则", systemImage: "plus")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(isOperationLocked || draftAdvancedRules.count >= 10)
            }

            if draftAdvancedRules.isEmpty {
                EmptyInlineStateView(
                    title: "暂无高级流控规则",
                    systemImage: "slider.horizontal.3",
                    description: "点击“添加规则”创建自定义流控条件。"
                )
            } else {
                ForEach(draftAdvancedRules) { entry in
                    let rule = entry.rule
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 8) {
                                Text(rule.ruleName)
                                    .font(.body.weight(.medium))
                                StatusBadgeView(text: rule.proto.uppercased(), tone: .accent)
                            }
                            Text("源地址：\(rule.displaySourceIP)  ·  目标端口：\(rule.displayDestPort)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .monospaced()
                        }
                        Spacer()
                        Button {
                            ruleEditorContext = QoSRuleEditorContext(editingRuleID: entry.id, rule: entry.rule)
                        } label: {
                            Image(systemName: "pencil")
                        }
                        .buttonStyle(.bordered)
                        .disabled(isOperationLocked)
                        .accessibilityLabel("编辑规则 \(rule.ruleName)")

                        Button(role: .destructive) {
                            draftAdvancedRules.removeAll { $0.id == entry.id }
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.bordered)
                        .disabled(isOperationLocked)
                        .accessibilityLabel("删除规则 \(rule.ruleName)")
                    }
                    .padding(8)
                    .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
                }
            }
        }
    }

    private func dpiStatsSummaryCard(_ stats: DPIStatsResponse) -> some View {
        SectionCardView(
            title: "DPI 引擎统计",
            systemImage: "chart.bar.xaxis"
        ) {
            KeyValueRow(label: "QoS 已加速数据包/流数", value: "\(stats.qos.value)", monospaced: true)
        }
    }

    private func addDeviceMAC(_ mac: String) {
        guard draftDeviceMACs.count < 10, !draftDeviceMACs.contains(mac) else { return }
        draftDeviceMACs.append(mac)
    }

    private func syncDraftFromConfig() {
        let cfg = viewModel.qosConfig
        draftEnable = cfg.enable
        draftUpload = cfg.upload
        draftDownload = cfg.download
        draftActiveMode = cfg.resolvedActiveMode
        draftDeviceMACs = cfg.macs.compactMap { NetworkValidation.normalizeMAC($0) ?? $0.uppercased() }
        draftAppPriority = cfg.appPriority
        draftAdvancedRules = cfg.advancedRules.map { EditableQoSAdvancedRule(rule: $0) }
        validationError = nil
    }

    private func handleSaveTap() async {
        validationError = nil
        if let err = NetworkF211Validation.validateQoSSave(
            enable: draftEnable,
            uploadRaw: draftUpload,
            downloadRaw: draftDownload,
            macs: draftDeviceMACs,
            advancedRules: draftAdvancedRules.map(\.rule)
        ) {
            validationError = err
            return
        }
        if draftEnable && (viewModel.isNetNATActive || viewModel.isSpeedLimitActive) {
            showConflictAlert = true
            return
        }
        await submitQoS()
    }

    @discardableResult
    private func submitQoS() async -> Bool {
        let params = NetworkSetQoSParams(
            enable: draftEnable,
            upload: NetworkBandwidthSettingValue(fromString: draftUpload),
            download: NetworkBandwidthSettingValue(fromString: draftDownload),
            activeMode: draftActiveMode.rawValue,
            macs: draftDeviceMACs,
            appPriority: draftAppPriority,
            advancedRules: draftAdvancedRules.map(\.rule)
        )
        return await viewModel.saveQoSConfig(params)
    }
}

private struct QoSCustomPrioritySheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var appPriority: NetworkQoSAppPriority
    @State private var draftPriority: NetworkQoSAppPriority

    init(appPriority: Binding<NetworkQoSAppPriority>) {
        _appPriority = appPriority
        _draftPriority = State(initialValue: appPriority.wrappedValue)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("自定义应用分类优先级")
                    .font(.headline)
                Spacer()
            }
            .padding()

            Divider()

            List {
                ForEach(NetworkQoSAppCategory.allCases) { category in
                    HStack {
                        Text(localizedDisplayString(category.title))
                        Spacer()
                        Picker("", selection: Binding(
                            get: { draftPriority.bucket(for: category) },
                            set: { draftPriority.setBucket($0, for: category) }
                        )) {
                            ForEach(NetworkQoSPriorityBucket.allCases) { bucket in
                                Text(localizedDisplayString(bucket.title)).tag(bucket)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 140)
                    }
                }
            }

            Divider()

            HStack {
                Spacer()
                Button("取消") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button("完成") {
                    appPriority = draftPriority
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(minWidth: 460, idealWidth: 480, minHeight: 420, idealHeight: 480)
    }
}

private struct QoSAdvancedRuleEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    let editingIndex: Int?
    let existingRules: [NetworkQoSAdvancedRule]
    let subnets: [NetworkVLANSubnet]
    let clients: [ClientInfo]
    let onSave: (NetworkQoSAdvancedRule) -> Void

    @State private var ruleName: String
    @State private var proto: String
    @State private var srcIP: String
    @State private var destPort: String
    @State private var validationError: String?

    init(
        editingIndex: Int?,
        initialRule: NetworkQoSAdvancedRule,
        existingRules: [NetworkQoSAdvancedRule],
        subnets: [NetworkVLANSubnet],
        clients: [ClientInfo],
        onSave: @escaping (NetworkQoSAdvancedRule) -> Void
    ) {
        self.editingIndex = editingIndex
        self.existingRules = existingRules
        self.subnets = subnets
        self.clients = clients
        self.onSave = onSave
        _ruleName = State(initialValue: initialRule.ruleName)
        _proto = State(initialValue: initialRule.proto.isEmpty ? "tcp udp" : initialRule.proto)
        _srcIP = State(initialValue: initialRule.srcIP.isEmpty ? "0.0.0.0/0" : initialRule.srcIP)
        _destPort = State(initialValue: initialRule.destPort)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(editingIndex == nil ? "添加 QoS 高级规则" : "编辑 QoS 高级规则")
                    .font(.headline)
                Spacer()
            }
            .padding()

            Divider()

            Form {
                TextField("规则名称", text: $ruleName, prompt: Text("1 ~ 64 字节"))

                Picker("协议", selection: $proto) {
                    Text("TCP + UDP").tag("tcp udp")
                    Text("TCP").tag("tcp")
                    Text("UDP").tag("udp")
                }

                LabeledContent("源地址") {
                    VStack(alignment: .trailing, spacing: 6) {
                        TextField("", text: $srcIP, prompt: Text("0.0.0.0/0、子网 CIDR 或设备 IP"))
                            .labelsHidden()
                            .font(.system(.body, design: .monospaced))

                        Menu("快速选择源地址") {
                            Button("任意地址 (0.0.0.0/0)") { srcIP = "0.0.0.0/0" }
                            if !subnets.isEmpty {
                                Divider()
                                ForEach(subnets) { subnet in
                                    if let cidrPrefix = NetworkValidation.cidrPrefix(fromNetmask: subnet.netmask) {
                                        Button("\(subnet.localizedTitle) (\(subnet.ip)/\(cidrPrefix))") {
                                            srcIP = "\(subnet.ip)/\(cidrPrefix)"
                                        }
                                    }
                                }
                            }
                            if !clients.isEmpty {
                                Divider()
                                ForEach(clients) { client in
                                    if !client.ip.isEmpty {
                                        Button("\(client.displayName) (\(client.ip))") {
                                            srcIP = client.ip
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                TextField("目标端口", text: $destPort, prompt: Text("留空表示任意，或如 443 / 8000-8010"))
                    .font(.system(.body, design: .monospaced))

                if let validationError {
                    InlineBannerView(tone: .critical, title: "", message: validationError)
                }
            }
            .formStyle(.grouped)

            Divider()

            HStack {
                Spacer()
                Button("取消") { dismiss() }
                    .keyboardShortcut(.cancelAction)

                Button("保存规则") {
                    if let err = NetworkF211Validation.validateQoSAdvancedRuleDraft(
                        ruleName: ruleName,
                        proto: proto,
                        srcIP: srcIP,
                        destPort: destPort,
                        existingRules: existingRules,
                        editingIndex: editingIndex
                    ) {
                        validationError = err
                        return
                    }
                    onSave(NetworkQoSAdvancedRule(
                        ruleName: ruleName.trimmingCharacters(in: .whitespacesAndNewlines),
                        proto: proto,
                        srcIP: srcIP.trimmingCharacters(in: .whitespacesAndNewlines),
                        destPort: destPort.trimmingCharacters(in: .whitespacesAndNewlines)
                    ))
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(minWidth: 480, idealWidth: 500, minHeight: 380, idealHeight: 420)
    }
}

// MARK: - SQM View

struct SQMSettingsView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: NetworkF211ViewModel

    @State private var draftEnable: Bool = false
    @State private var draftQdisc: NetworkSQMQdisc = .cake
    @State private var draftAutorate: Bool = false
    @State private var draftUpload: String = ""
    @State private var draftDownload: String = ""
    @State private var draftReflectors: String = ""
    @State private var draftPingInterval: String = "0.3"
    @State private var draftNoPingers: String = "4"
    @State private var draftActiveThr: String = "2000"
    @State private var draftDLDelayThr: String = "30"
    @State private var draftULDelayThr: String = "30"

    @State private var validationError: String?
    @State private var showConflictAlert: Bool = false
    @State private var showResetSQMConfirm: Bool = false

    private var reloadTrigger: NetworkReloadTrigger {
        NetworkReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var isOperationLocked: Bool {
        !viewModel.isRouterMode || viewModel.isTapS2sActive || viewModel.isQoSActive || viewModel.isSavingSQM || viewModel.isResettingSQM
    }

    private var conflictFeaturesText: String {
        var items: [String] = []
        if viewModel.isNetNATActive { items.append("网络加速 (NAT Acceleration)") }
        if viewModel.isSpeedLimitActive { items.append("客户端限速 (Speed Limit)") }
        return items.joined(separator: "、")
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingSQM && !viewModel.hasLoadedSQM,
            errorMessage: viewModel.hasLoadedSQM ? nil : viewModel.sqmErrorMessage,
            retryAction: {
                await viewModel.loadSQMData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
            }
        ) {
            PageScrollContainer(maxWidth: .standard) {
                NetworkNonRouterModeBanner(
                    systemStatus: viewModel.systemStatus,
                    featureName: "SQM 智能队列管理"
                )

                    if viewModel.isQoSActive {
                        NetworkWarningBanner(
                            tone: .warning,
                            title: "当前已开启 DPI QoS",
                            message: "SQM 与 DPI QoS 互斥。启用 SQM 前请先前往「\(SidebarDestination.qos.breadcrumbPath)」关闭 QoS。",
                            actionTitle: "前往 QoS",
                            action: {
                                appViewModel.requestNavigation(to: .qos)
                            }
                        )
                    } else if viewModel.isNetNATActive || viewModel.isSpeedLimitActive {
                        NetworkWarningBanner(
                            tone: .warning,
                            title: "存在关联/互斥设置",
                            message: "启用 SQM 将影响：\(conflictFeaturesText)。"
                        )
                    }

                    SectionCardView(
                        title: "SQM (Smart Queue Management)",
                        systemImage: "waveform.path.ecg",
                        subtitle: "通过 CAKE / FQ_CoDel 队列调度降低高负载下的缓冲膨胀 (Bufferbloat) 与网络抖动。",
                        showsContent: draftEnable,
                        headerAccessory: {
                            HStack(spacing: 8) {
                                if viewModel.isSavingSQM {
                                    ProgressView()
                                        .controlSize(.small)
                                }
                                Toggle(
                                    "启用 SQM",
                                    isOn: Binding(
                                        get: { draftEnable },
                                        set: { newValue in
                                            draftEnable = newValue
                                            if !newValue && viewModel.sqmConfig.enable {
                                                validationError = nil
                                                Task {
                                                    let ok = await submitSQM()
                                                    if !ok {
                                                        syncDraftFromConfig()
                                                    }
                                                }
                                            }
                                        }
                                    )
                                )
                                .labelsHidden()
                                .toggleStyle(.switch)
                                .disabled(isOperationLocked)
                            }
                        }
                    ) {
                        VStack(alignment: .leading, spacing: 16) {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Text("目标上下行带宽 (Mbps)")
                                        .font(.callout.weight(.medium))
                                    Spacer()
                                    Button {
                                        Task {
                                            if let result = await viewModel.runSpeedtest() {
                                                if result.uploadMbps >= 1 { draftUpload = String(result.uploadMbps) }
                                                if result.downloadMbps >= 1 { draftDownload = String(result.downloadMbps) }
                                            }
                                        }
                                    } label: {
                                        if viewModel.isRunningSpeedtest {
                                            HStack(spacing: 6) {
                                                ProgressView()
                                                    .controlSize(.small)
                                                Text("测速中 \(viewModel.speedtestProgress)%")
                                                    .monospacedDigit()
                                            }
                                        } else {
                                            Label("一键测速填充", systemImage: "gauge.with.dots.needle.67percent")
                                        }
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                    .disabled(isOperationLocked || viewModel.isRunningSpeedtest)
                                }

                                FlowLayout(spacing: 16) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("上传带宽 (1 ~ 10000 Mbps)")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                        TextField("例如 100", text: $draftUpload)
                                            .textFieldStyle(.roundedBorder)
                                            .monospacedDigit()
                                            .frame(minWidth: 160, maxWidth: 220)
                                            .disabled(isOperationLocked)
                                    }
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("下载带宽 (1 ~ 10000 Mbps)")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                        TextField("例如 500", text: $draftDownload)
                                            .textFieldStyle(.roundedBorder)
                                            .monospacedDigit()
                                            .frame(minWidth: 160, maxWidth: 220)
                                            .disabled(isOperationLocked)
                                    }
                                }
                            }

                            Divider()

                            VStack(alignment: .leading, spacing: 8) {
                                Picker("队列调度算法 (Qdisc)", selection: $draftQdisc) {
                                    ForEach(NetworkSQMQdisc.allCases) { qdisc in
                                        Text(localizedDisplayString(qdisc.title)).tag(qdisc)
                                    }
                                }
                                .pickerStyle(.segmented)
                                .disabled(isOperationLocked)

                                Text(localizedDisplayString(draftQdisc.description))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }

                            if draftQdisc == .cake {
                                Divider()

                                Toggle("启用 CAKE 自适应带宽 (Autorate)", isOn: $draftAutorate)
                                    .disabled(isOperationLocked)

                                if draftAutorate {
                                    VStack(alignment: .leading, spacing: 10) {
                                        HStack {
                                            Text("Autorate 探测参数")
                                                .font(.callout.weight(.medium))
                                            Spacer()
                                            Button {
                                                showResetSQMConfirm = true
                                            } label: {
                                                if viewModel.isResettingSQM {
                                                    HStack(spacing: 6) {
                                                        ProgressView()
                                                            .controlSize(.small)
                                                        Text("正在恢复...")
                                                    }
                                                } else {
                                                    Text("恢复默认参数")
                                                }
                                            }
                                            .buttonStyle(.bordered)
                                            .controlSize(.small)
                                            .disabled(isOperationLocked)
                                        }

                                        VStack(alignment: .leading, spacing: 4) {
                                            Text("探测目标 IP 列表 (Reflectors，逗号分隔，1~9 个)")
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                            TextField("223.5.5.5,223.6.6.6,119.29.29.29,180.76.76.76", text: $draftReflectors)
                                                .textFieldStyle(.roundedBorder)
                                                .font(.system(.body, design: .monospaced))
                                                .disabled(isOperationLocked)
                                        }

                                        FlowLayout(spacing: 16) {
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text("探测间隔 (s)")
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                                TextField("0.3", text: $draftPingInterval)
                                                    .textFieldStyle(.roundedBorder)
                                                    .monospacedDigit()
                                                    .frame(minWidth: 120, maxWidth: 160)
                                                    .disabled(isOperationLocked)
                                            }
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text("并发探测数 (1~9)")
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                                TextField("4", text: $draftNoPingers)
                                                    .textFieldStyle(.roundedBorder)
                                                    .monospacedDigit()
                                                    .frame(minWidth: 120, maxWidth: 160)
                                                    .disabled(isOperationLocked)
                                            }
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text("空闲检测阈值 (Kbps)")
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                                TextField("2000", text: $draftActiveThr)
                                                    .textFieldStyle(.roundedBorder)
                                                    .monospacedDigit()
                                                    .frame(minWidth: 130, maxWidth: 170)
                                                    .disabled(isOperationLocked)
                                            }
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text("下行延迟阈值 (ms)")
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                                TextField("30", text: $draftDLDelayThr)
                                                    .textFieldStyle(.roundedBorder)
                                                    .monospacedDigit()
                                                    .frame(minWidth: 130, maxWidth: 170)
                                                    .disabled(isOperationLocked)
                                            }
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text("上行延迟阈值 (ms)")
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                                TextField("30", text: $draftULDelayThr)
                                                    .textFieldStyle(.roundedBorder)
                                                    .monospacedDigit()
                                                    .frame(minWidth: 130, maxWidth: 170)
                                                    .disabled(isOperationLocked)
                                            }
                                        }
                                    }
                                    .padding(12)
                                    .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
                                }
                            }

                            if let validationError {
                                Text(validationError)
                                    .font(.callout)
                                    .foregroundStyle(.red)
                            }

                            HStack {
                                StatusBadgeView(
                                    text: viewModel.sqmConfig.enable
                                        ? "SQM 运行中 · \(viewModel.sqmConfig.resolvedQdisc.rawValue)"
                                        : "SQM 未启用",
                                    tone: viewModel.sqmConfig.enable ? .positive : .neutral
                                )
                                Spacer()
                                SaveActionButton(
                                    title: "应用",
                                    savingTitle: "正在保存...",
                                    isSaving: viewModel.isSavingSQM,
                                    isDisabled: isOperationLocked
                                ) {
                                    await handleSaveTap()
                                }
                            }
                        }
                    }

                    InlineBannerView(
                        tone: .info,
                        title: "验证缓冲膨胀优化效果",
                        message: "调整 SQM 参数后，可前往「\(SidebarDestination.networkQuality.breadcrumbPath)」运行缓冲膨胀测速 (Bufferbloat Speedtest)。",
                        actionTitle: "前往网络质量"
                    ) {
                        appViewModel.requestNavigation(to: .networkQuality)
                    }
            }
        }
        .navigationTitle("SQM")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if viewModel.isRefreshingSQM {
                    ProgressView()
                        .controlSize(.small)
                }
                Button {
                    Task {
                        await viewModel.loadSQMData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
                    }
                } label: {
                    Label("刷新", systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.isLoadingSQM || viewModel.isRefreshingSQM)
            }
        }
        .alert("确认启用 SQM？", isPresented: $showConflictAlert) {
            Button("继续应用", role: .destructive) {
                Task { await submitSQM() }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("当前路由器已开启 \(conflictFeaturesText)。开启 SQM 后可能使其失效或与客户端限速冲突。")
        }
        .confirmationDialog("恢复 SQM 默认参数", isPresented: $showResetSQMConfirm, titleVisibility: .visible) {
            Button("恢复默认", role: .destructive) {
                Task { await viewModel.resetSQMConfig() }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("确定要将 Autorate 探测目标与阈值恢复为出厂默认值吗？")
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            await viewModel.loadSQMData(
                systemInfo: appViewModel.systemInfo,
                isBackgroundRefresh: viewModel.hasLoadedSQM
            )
            syncDraftFromConfig()
        }
        .onChange(of: viewModel.sqmConfig) { oldValue, _ in
            if draftEnable == oldValue.enable
                && draftQdisc == oldValue.resolvedQdisc
                && draftAutorate == oldValue.autorate
                && draftUpload == oldValue.upload
                && draftDownload == oldValue.download {
                syncDraftFromConfig()
            }
        }
        .onChange(of: hasUnsavedSQMChanges) { _, dirty in
            appViewModel.setUnsavedChanges(dirty, forPage: "SQM")
        }
        .onDisappear {
            appViewModel.setUnsavedChanges(false, forPage: "SQM")
            viewModel.stopSpeedtestPolling()
        }
    }

    private var hasUnsavedSQMChanges: Bool {
        guard viewModel.hasLoadedSQM else { return false }
        let cfg = viewModel.sqmConfig
        return draftEnable != cfg.enable
            || draftQdisc != cfg.resolvedQdisc
            || draftAutorate != cfg.autorate
            || draftUpload != cfg.upload
            || draftDownload != cfg.download
    }

    private func syncDraftFromConfig() {
        let cfg = viewModel.sqmConfig
        draftEnable = cfg.enable
        draftQdisc = cfg.resolvedQdisc
        draftAutorate = cfg.autorate
        draftUpload = cfg.upload
        draftDownload = cfg.download
        draftReflectors = cfg.reflectors
        draftPingInterval = String(cfg.pingInterval)
        draftNoPingers = String(cfg.noPingers)
        draftActiveThr = String(cfg.activeThr)
        draftDLDelayThr = String(cfg.dlDelayThr)
        draftULDelayThr = String(cfg.ulDelayThr)
        validationError = nil
    }

    private func handleSaveTap() async {
        validationError = nil
        if let err = NetworkF211Validation.validateSQMSave(
            enable: draftEnable,
            uploadRaw: draftUpload,
            downloadRaw: draftDownload,
            qdisc: draftQdisc,
            autorate: draftAutorate,
            reflectors: draftReflectors,
            pingIntervalRaw: draftPingInterval,
            noPingersRaw: draftNoPingers,
            activeThrRaw: draftActiveThr,
            dlDelayThrRaw: draftDLDelayThr,
            ulDelayThrRaw: draftULDelayThr
        ) {
            validationError = err
            return
        }
        if draftEnable && (viewModel.isNetNATActive || viewModel.isSpeedLimitActive) {
            showConflictAlert = true
            return
        }
        await submitSQM()
    }

    @discardableResult
    private func submitSQM() async -> Bool {
        let params = NetworkSQMSetConfigParams(
            enable: draftEnable,
            qdisc: draftQdisc.rawValue,
            autorate: draftQdisc == .cake ? draftAutorate : false,
            reflectors: draftReflectors.trimmingCharacters(in: .whitespacesAndNewlines),
            upload: NetworkBandwidthSettingValue(fromString: draftUpload),
            download: NetworkBandwidthSettingValue(fromString: draftDownload),
            pingInterval: Double(draftPingInterval.trimmingCharacters(in: .whitespacesAndNewlines)) ?? viewModel.sqmConfig.pingInterval,
            noPingers: Int(draftNoPingers.trimmingCharacters(in: .whitespacesAndNewlines)) ?? viewModel.sqmConfig.noPingers,
            activeThr: Int(draftActiveThr.trimmingCharacters(in: .whitespacesAndNewlines)) ?? viewModel.sqmConfig.activeThr,
            dlDelayThr: Int(draftDLDelayThr.trimmingCharacters(in: .whitespacesAndNewlines)) ?? viewModel.sqmConfig.dlDelayThr,
            ulDelayThr: Int(draftULDelayThr.trimmingCharacters(in: .whitespacesAndNewlines)) ?? viewModel.sqmConfig.ulDelayThr
        )
        return await viewModel.saveSQMConfig(params)
    }
}
