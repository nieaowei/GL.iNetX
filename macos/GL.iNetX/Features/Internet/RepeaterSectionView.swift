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
            return ("初始化中", .neutral)
        case 1:
            return ("正在连接", .warning)
        case 2:
            return ("已连接", .positive)
        case 3:
            return ("连接失败/重试中", .critical)
        case 4:
            return ("正在恢复扫描", .warning)
        default:
            return ("未连接", .neutral)
        }
    }

    private var failDescription: String? {
        guard let fail = viewModel.repeaterStatus?.failType, !fail.isEmpty else { return nil }
        switch fail {
        case "key":
            return "认证失败：请检查 Wi-Fi 密码或企业身份凭据。"
        case "not-found":
            return "未扫描到目标 Wi-Fi 网络。"
        case "mac-conflict":
            return "检测到 MAC 地址冲突，请尝试修改中继 MAC 模式。"
        default:
            return "中继连接异常：\(fail)"
        }
    }

    var body: some View {
        SectionCardView(
            title: "无线中继 (Wi-Fi Repeater)",
            systemImage: "wifi",
            subtitle: "连接上级 Wi-Fi 无线网络作为互联网出口",
            headerAccessory: {
                FlowLayout(alignment: .trailing, spacing: 6, lineSpacing: 6) {
                    StatusBadgeView(text: statusBadge.text, tone: statusBadge.tone)

                    if viewModel.repeaterStatus?.dfs == true {
                        StatusBadgeView(text: "DFS 信道", tone: .warning)
                    }
                    if viewModel.repeaterStatus?.portal == true {
                        StatusBadgeView(text: "需 Portal 认证", tone: .accent)
                    }
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    Spacer()

                    if viewModel.repeaterStatus?.state == 2 || viewModel.repeaterStatus?.state == 1 {
                        Button("断开连接") {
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
                        Label("扫描周围 Wi-Fi", systemImage: "dot.radiowaves.left.and.right")
                    }
                    .buttonStyle(.borderedProminent)
                }

                if let failDescription {
                    InlineBannerView(tone: .warning, title: "", message: failDescription)
                }

                if let status = viewModel.repeaterStatus,
                   let ssid = status.ssid ?? status.config?.ssid, !ssid.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        KeyValueRow(label: "网络名称 (SSID)", value: ssid)
                        if let bssid = status.bssid, !bssid.isEmpty {
                            KeyValueRow(label: "BSSID", value: bssid, monospaced: true)
                        }
                        if let band = status.band, !band.isEmpty {
                            let chText = status.channel.map { " · 信道 \($0)" } ?? ""
                            KeyValueRow(label: "频段", value: "\(band.uppercased())\(chText)")
                        }
                        if let signal = status.signal {
                            KeyValueRow(label: "信号强度", value: "\(signal) dBm", monospaced: true)
                        }
                        if let ip = status.ipv4?.ip, !ip.isEmpty {
                            KeyValueRow(label: "IPv4 地址", value: ip, monospaced: true)
                        }
                        if let gw = status.ipv4?.gateway, !gw.isEmpty {
                            KeyValueRow(label: "IPv4 网关", value: gw, monospaced: true)
                        }
                        if let dns = status.ipv4?.dns, !dns.isEmpty {
                            KeyValueRow(label: "IPv4 DNS", value: dns.joined(separator: ", "), monospaced: true)
                        }
                        let ipv6Ips = status.ipv6Entries.compactMap(\.ip).filter { !$0.isEmpty }
                        if !ipv6Ips.isEmpty {
                            KeyValueRow(label: "IPv6 地址", value: ipv6Ips.joined(separator: "\n"), monospaced: true)
                        }
                    }
                    .padding(10)
                    .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 8))
                }

                if viewModel.repeaterStatus?.portal == true {
                    HStack {
                        Text("上级网络存在强制门户 (Captive Portal)，可切换无干扰认证模式完成网页认证。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        if viewModel.repeaterStatus?.bareMode == true {
                            Button("退出无干扰模式") {
                                Task { await viewModel.exitBareMode() }
                            }
                            .buttonStyle(.bordered)
                            .disabled(viewModel.isRunningRepeaterAction)
                        } else {
                            Button("进入无干扰模式") {
                                Task { await viewModel.enterBareMode() }
                            }
                            .buttonStyle(.bordered)
                            .disabled(viewModel.isRunningRepeaterAction)
                        }
                    }
                }

                DisclosureGroup("中继选项与 DFS 提示", isExpanded: $isOptionsExpanded) {
                    VStack(alignment: .leading, spacing: 10) {
                        Toggle("自动扫描并重新连接已保存的网络", isOn: $viewModel.repeaterAutoSwitch)

                        HStack {
                            Text("锁定频段")
                                .foregroundStyle(.secondary)
                            Spacer()
                            Picker("", selection: $viewModel.repeaterLockBand) {
                                Text("自动 (不锁定)").tag("")
                                Text("仅 2.4 GHz").tag("2g")
                                Text("仅 5 GHz").tag("5g")
                            }
                            .labelsHidden()
                            .frame(width: 180)
                        }

                        if let prompt = viewModel.repeaterChannelPrompt {
                            Toggle(
                                "启用 DFS 信道占用提示",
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
                                title: "保存选项",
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
                        Text("已保存的网络")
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
                                Button("连接") {
                                    Task { await viewModel.connectSavedAP(saved) }
                                }
                                .buttonStyle(.bordered)
                                .disabled(viewModel.isConnectingRepeater)

                                Button("忘记", role: .destructive) {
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
            "断开当前无线中继",
            isPresented: $showDisconnectConfirmation,
            titleVisibility: .visible
        ) {
            Button("断开连接", role: .destructive) {
                Task {
                    await viewModel.disconnectRepeater()
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("断开后通过无线中继的上网连接将中断。")
        }
        .confirmationDialog(
            "忘记已保存的网络",
            isPresented: Binding(
                get: { forgettingSavedAP != nil },
                set: { if !$0 { forgettingSavedAP = nil } }
            ),
            titleVisibility: .visible,
            presenting: forgettingSavedAP
        ) { ap in
            Button("忘记网络", role: .destructive) {
                let targetSSID = ap.ssid
                forgettingSavedAP = nil
                Task {
                    await viewModel.removeSavedAP(ssid: targetSSID)
                }
            }
            Button("取消", role: .cancel) {
                forgettingSavedAP = nil
            }
        } message: { ap in
            Text("确定要删除已保存的 Wi-Fi “\(ap.ssid)” 及其密码吗？")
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
                Text("选择上游 Wi-Fi 网络")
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
                    Label("重新扫描", systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.isScanningRepeater)
                Button("关闭") { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }

            Divider()

            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("搜索 SSID、BSSID 或频段...", text: $searchQuery)
                    .textFieldStyle(.roundedBorder)
                if !searchQuery.isEmpty {
                    Button {
                        searchQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("清除搜索")
                }
            }

            if !supportsEAP {
                InlineBannerView(tone: .warning, title: "", message: "当前固件不支持 802.1X 企业认证 (EAP) Wi-Fi 中继。")
            }

            LoadingStateView(
                isLoading: viewModel.isScanningRepeater && viewModel.repeaterScanAPs.isEmpty,
                errorMessage: viewModel.repeaterScanAPs.isEmpty ? viewModel.repeaterScanError : nil,
                isEmpty: viewModel.repeaterScanAPs.isEmpty,
                loadingMessage: "正在扫描周围 Wi-Fi 信号...",
                emptyTitle: "未发现可用 Wi-Fi",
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
                        title: "未找到匹配的 Wi-Fi",
                        systemImage: "magnifyingglass",
                        description: "没有符合“\(searchQuery)”的扫描结果。"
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
                                    Text(ap.ssid.isEmpty ? "(隐藏网络)" : ap.ssid)
                                        .font(.callout.weight(.medium))
                                    if ap.saved == true {
                                        StatusBadgeView(text: "已保存", tone: .positive)
                                    }
                                    if ap.dfs == true {
                                        StatusBadgeView(text: "DFS", tone: .warning)
                                    }
                                    if ap.mloSupport == true {
                                        StatusBadgeView(text: "MLO", tone: .accent)
                                    }
                                    if isUnsupportedEAP {
                                        StatusBadgeView(text: "不支持 EAP", tone: .warning)
                                    }
                                }
                                HStack(spacing: 4) {
                                    Text("\(ap.band.uppercased()) · 信道 \(ap.channel) · \(ap.securityMode.title) ·")
                                    Text(ap.bssid)
                                        .monospaced()
                                }
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("\(ap.signal) dBm")
                                .font(.caption)
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                            Button("选择") {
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
            Text("连接 Wi-Fi 中继")
                .font(.headline)

            Form {
                TextField("SSID", text: $viewModel.connectSSID)

                if securityMode == .enterpriseEAP {
                    if supportsEAP {
                        TextField("802.1X 身份 (Identity)", text: $viewModel.connectIdentity)
                        LabeledContent("密码") {
                            RevealableSecureField("密码", text: $viewModel.connectKey, roundedBorder: false)
                                .labelsHidden()
                        }
                    } else {
                        Text("当前路由器固件不支持 802.1X 企业认证 (EAP) Wi-Fi 中继，无法连接此网络。")
                            .font(.callout)
                            .foregroundStyle(.red)
                    }
                } else if securityMode != .open {
                    LabeledContent("Wi-Fi 密码") {
                        RevealableSecureField("Wi-Fi 密码", text: $viewModel.connectKey, roundedBorder: false)
                            .labelsHidden()
                    }
                }

                Toggle("记住此网络", isOn: $viewModel.connectRemember)
                Toggle("锁定 BSSID (\(viewModel.connectBSSID))", isOn: $viewModel.connectLockBSSID)
                    .disabled(viewModel.connectBSSID.isEmpty)
                Toggle("使用伪装模式 (Disguise)", isOn: $viewModel.connectDisguise)
                Toggle("自动处理 Portal 门户", isOn: $viewModel.connectAutoPortal)

                Picker("协议", selection: $viewModel.connectProtocol) {
                    Text("DHCP").tag(CableProtocol.dhcp)
                    Text("静态 IP").tag(CableProtocol.staticIP)
                }
                .pickerStyle(.segmented)

                if viewModel.connectProtocol == .staticIP {
                    TextField("IP 地址", text: $viewModel.connectStaticIP)
                    TextField("子网掩码", text: $viewModel.connectStaticNetmask)
                    TextField("默认网关", text: $viewModel.connectStaticGateway)
                    TextField("DNS 1", text: $viewModel.connectStaticDNS1)
                    TextField("DNS 2", text: $viewModel.connectStaticDNS2)
                }

                if !viewModel.connectDisguise {
                    Picker("MAC 地址模式", selection: $viewModel.connectMacMode) {
                        Text("出厂默认").tag("default")
                        Text("克隆 MAC").tag("clone")
                        Text("随机 MAC").tag("random")
                    }
                    if viewModel.connectMacMode == "clone" {
                        TextField("MAC 地址", text: $viewModel.connectManualMac)
                    } else if viewModel.connectMacMode == "random" {
                        LabeledContent("随机 MAC 地址") {
                            HStack(spacing: 8) {
                                Text(viewModel.connectRandomMac)
                                    .font(.callout.monospaced())
                                    .textSelection(.enabled)
                                Button("随机生成") {
                                    viewModel.regenerateConnectRandomMac()
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                        Picker("轮换频率", selection: $viewModel.connectRandomUpdate) {
                            Text("仅本次").tag("none")
                            Text("每次重启").tag("reboot")
                            Text("按天轮换").tag("time")
                        }
                        if viewModel.connectRandomUpdate == "time" {
                            Stepper("轮换天数: \(viewModel.connectRandomPeriodDays) 天", value: $viewModel.connectRandomPeriodDays, in: 1...30)
                        }
                    }
                }

                TextField("TTL (可选 1–255)", text: $viewModel.connectTTL)
                TextField("IPv6 HL (可选 1–255)", text: $viewModel.connectTTLIPv6)
                TextField("MTU (可选 576–9200)", text: $viewModel.connectMTU)
            }
            .formStyle(.grouped)

            HStack {
                Spacer()
                Button("取消") { isPresented = false }
                    .keyboardShortcut(.cancelAction)
                SaveActionButton(
                    title: "连接",
                    savingTitle: "连接中...",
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
