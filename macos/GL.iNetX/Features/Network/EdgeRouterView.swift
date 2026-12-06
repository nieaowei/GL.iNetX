import SwiftUI

struct EdgeRouterSectionView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: NetworkF211ViewModel
    let currentNetworkMode: NetworkModeOption

    @State private var draftEnable: Bool = false
    @State private var draftIgnore: Bool = true
    @State private var draftIP: String = ""
    @State private var draftNetmask: String = "255.255.255.0"
    @State private var draftGateway: String = ""
    @State private var draftDNS1: String = ""
    @State private var draftDNS2: String = ""
    @State private var validationError: String?
    @State private var isProbingStatus: Bool = false

    private var isInRouterMode: Bool {
        currentNetworkMode == .router && viewModel.isRouterMode
    }

    private var nonRouterModeTitle: String {
        if let status = viewModel.systemStatus, !status.isRouterMode {
            return status.systemModeTitle
        }
        return currentNetworkMode.title
    }

    private var isOperationLocked: Bool {
        !isInRouterMode || viewModel.isTapS2sActive || viewModel.isSavingEdgeRouter
    }

    private var statusTone: StatusBadgeView.StatusTone {
        switch viewModel.edgeRouterStatus.detectedState {
        case .upstreamPointsToEdgeRouter:
            return .positive
        case .upstreamDHCPActive:
            return viewModel.edgeRouterStatus.valid ? .accent : .warning
        case .upstreamDHCPClosed, .cableDisconnected:
            return .warning
        case .loading:
            return .neutral
        }
    }

    var body: some View {
        Group {
            if !isInRouterMode {
                SectionCardView(
                    title: "旁路由 (Drop-in Gateway)",
                    systemImage: "rectangle.connected.to.line.below",
                    subtitle: "当前处于\(nonRouterModeTitle)，旁路由仅在路由模式下可用。",
                    showsContent: false,
                    headerAccessory: {
                        StatusBadgeView(text: "仅路由模式可用", tone: .neutral)
                    }
                ) {
                    EmptyView()
                }
            } else if viewModel.isLoadingEdgeRouter && !viewModel.hasLoadedEdgeRouter {
                SectionCardView(
                    title: "旁路由 (Drop-in Gateway)",
                    systemImage: "rectangle.connected.to.line.below",
                    subtitle: "路由模式扩展功能：在不替换现有主路由器的情况下，作为旁路网关接管内网流量、广告过滤或 VPN 转发。",
                    showsContent: false,
                    headerAccessory: {
                        ProgressView()
                            .controlSize(.small)
                    }
                ) {
                    EmptyView()
                }
            } else if !viewModel.hasLoadedEdgeRouter, let errorMessage = viewModel.edgeRouterErrorMessage {
                SectionCardView(
                    title: "旁路由 (Drop-in Gateway)",
                    systemImage: "rectangle.connected.to.line.below",
                    subtitle: "路由模式扩展功能：在不替换现有主路由器的情况下，作为旁路网关接管内网流量、广告过滤或 VPN 转发。"
                ) {
                    InlineBannerView(
                        tone: .critical,
                        title: "加载旁路由配置失败",
                        message: errorMessage,
                        actionTitle: "重试"
                    ) {
                        Task {
                            await viewModel.loadEdgeRouterData(
                                systemInfo: appViewModel.systemInfo,
                                isBackgroundRefresh: false
                            )
                            syncDraftFromConfig()
                        }
                    }
                }
            } else {
                if viewModel.isTapS2sActive {
                    NetworkNonRouterModeBanner(
                        systemStatus: viewModel.systemStatus,
                        featureName: "旁路由 (Drop-in Gateway)"
                    )
                }

                SectionCardView(
                    title: "旁路由 (Drop-in Gateway)",
                    systemImage: "rectangle.connected.to.line.below",
                    subtitle: "路由模式扩展功能：在不替换现有主路由器的情况下，作为旁路网关接管内网流量、广告过滤或 VPN 转发。",
                    showsContent: draftEnable,
                    headerAccessory: {
                        HStack(spacing: 8) {
                            if viewModel.isSavingEdgeRouter {
                                ProgressView()
                                    .controlSize(.small)
                            }
                            if viewModel.edgeRouterConfig.enable {
                                StatusBadgeView(text: "已启用", tone: .positive)
                            }
                            Toggle(
                                "启用旁路由模式",
                                isOn: Binding(
                                    get: { draftEnable },
                                    set: { newValue in
                                        draftEnable = newValue
                                        if newValue && draftIP.isEmpty {
                                            Task {
                                                await viewModel.refreshEdgeRouterStatusOnce()
                                            }
                                        } else if !newValue && viewModel.edgeRouterConfig.enable {
                                            validationError = nil
                                            Task {
                                                let ok = await viewModel.saveEdgeRouterConfig(.disabled())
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
                    VStack(alignment: .leading, spacing: 14) {
                        if draftEnable {
                            Picker("流量引导方式", selection: $draftIgnore) {
                                Text("修改客户端设备网关/DNS（推荐，不改动主路由）").tag(true)
                                Text("修改上级主路由器 DHCP 网关指向本设备").tag(false)
                            }
                            .pickerStyle(.radioGroup)
                            .disabled(isOperationLocked)

                            Divider()

                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Text("旁路由静态网络参数")
                                        .font(.callout.weight(.medium))
                                    Spacer()
                                    if let detectedIP = viewModel.edgeRouterStatus.ip, !detectedIP.isEmpty {
                                        Button("使用检测到的上级参数填充") {
                                            applyDetectedSuggestion()
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.small)
                                        .disabled(isOperationLocked)
                                    }
                                }

                                LabeledContent("静态 IP 地址") {
                                    TextField("例如 192.168.1.2", text: $draftIP)
                                        .textFieldStyle(.roundedBorder)
                                        .font(.system(.body, design: .monospaced))
                                        .frame(maxWidth: 300)
                                        .disabled(isOperationLocked)
                                }

                                LabeledContent("子网掩码 (<= /30)") {
                                    TextField("255.255.255.0", text: $draftNetmask)
                                        .textFieldStyle(.roundedBorder)
                                        .font(.system(.body, design: .monospaced))
                                        .frame(maxWidth: 300)
                                        .disabled(isOperationLocked)
                                }

                                LabeledContent("上级网关 IP") {
                                    TextField("例如 192.168.1.1", text: $draftGateway)
                                        .textFieldStyle(.roundedBorder)
                                        .font(.system(.body, design: .monospaced))
                                        .frame(maxWidth: 300)
                                        .disabled(isOperationLocked)
                                }

                                LabeledContent("主 DNS 服务器 (必填)") {
                                    TextField("例如 192.168.1.1", text: $draftDNS1)
                                        .textFieldStyle(.roundedBorder)
                                        .font(.system(.body, design: .monospaced))
                                        .frame(maxWidth: 300)
                                        .disabled(isOperationLocked)
                                }

                                LabeledContent("备用 DNS 服务器 (可选)") {
                                    TextField("例如 223.5.5.5", text: $draftDNS2)
                                        .textFieldStyle(.roundedBorder)
                                        .font(.system(.body, design: .monospaced))
                                        .frame(maxWidth: 300)
                                        .disabled(isOperationLocked)
                                }
                            }
                        }

                        if let validationError {
                            Text(validationError)
                                .font(.callout)
                                .foregroundStyle(.red)
                        }

                        HStack {
                            StatusBadgeView(
                                text: viewModel.edgeRouterConfig.enable ? "已启用旁路由" : "未启用",
                                tone: viewModel.edgeRouterConfig.enable ? .positive : .neutral
                            )
                            Spacer()
                            SaveActionButton(
                                title: "应用",
                                savingTitle: "正在保存...",
                                isSaving: viewModel.isSavingEdgeRouter,
                                isDisabled: isOperationLocked
                            ) {
                                await submit()
                            }
                        }
                    }
                }

                if viewModel.edgeRouterConfig.enable {
                    SectionCardView(
                        title: "上级网络探测状态",
                        systemImage: "waveform.path.ecg.rectangle",
                        subtitle: "每 10 秒轮询检测上级 DHCP 与网线连接状态。"
                    ) {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                StatusBadgeView(
                                    text: viewModel.edgeRouterStatus.detectedState.title,
                                    tone: statusTone
                                )
                                if viewModel.edgeRouterStatus.detected == 2 && !viewModel.edgeRouterStatus.valid {
                                    StatusBadgeView(text: "配置可能与上级网段不匹配", tone: .warning)
                                }
                                Spacer()
                                Button {
                                    Task {
                                        isProbingStatus = true
                                        defer { isProbingStatus = false }
                                        await viewModel.refreshEdgeRouterStatusOnce()
                                    }
                                } label: {
                                    HStack(spacing: 4) {
                                        if isProbingStatus { ProgressView().controlSize(.small) }
                                        Text(isProbingStatus ? "探测中..." : "立即探测")
                                    }
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .disabled(isProbingStatus)
                            }

                            if let ip = viewModel.edgeRouterStatus.ip, !ip.isEmpty {
                                Divider()
                                KeyValueRow(label: "探测分配 IP", value: ip, monospaced: true)
                                if let mask = viewModel.edgeRouterStatus.netmask, !mask.isEmpty {
                                    KeyValueRow(label: "子网掩码", value: mask, monospaced: true)
                                }
                                if let gw = viewModel.edgeRouterStatus.gateway, !gw.isEmpty {
                                    KeyValueRow(label: "上级网关", value: gw, monospaced: true)
                                }
                                if !viewModel.edgeRouterStatus.dns.isEmpty {
                                    KeyValueRow(
                                        label: "上级 DNS",
                                        value: viewModel.edgeRouterStatus.dns.joined(separator: ", "),
                                        monospaced: true
                                    )
                                }
                            }
                        }
                    }
                }
            }
        }
        .onAppear {
            syncDraftFromConfig()
        }
        .onChange(of: viewModel.edgeRouterConfig) { _, _ in
            syncDraftFromConfig()
        }
        .onChange(of: viewModel.hasLoadedEdgeRouter) { _, loaded in
            if loaded {
                syncDraftFromConfig()
            }
        }
        .onChange(of: isInRouterMode) { _, inRouter in
            if !inRouter {
                viewModel.stopEdgeRouterStatusPolling()
            }
        }
    }

    private func syncDraftFromConfig() {
        let cfg = viewModel.edgeRouterConfig
        draftEnable = cfg.enable
        draftIgnore = cfg.ignore
        draftIP = cfg.ip ?? viewModel.edgeRouterStatus.ip ?? ""
        draftNetmask = cfg.netmask ?? viewModel.edgeRouterStatus.netmask ?? "255.255.255.0"
        draftGateway = cfg.gateway ?? viewModel.edgeRouterStatus.gateway ?? ""
        draftDNS1 = cfg.dns.first ?? viewModel.edgeRouterStatus.dns.first ?? ""
        draftDNS2 = cfg.dns.count > 1 ? cfg.dns[1] : (viewModel.edgeRouterStatus.dns.count > 1 ? viewModel.edgeRouterStatus.dns[1] : "")
        validationError = nil
    }

    private func applyDetectedSuggestion() {
        let st = viewModel.edgeRouterStatus
        if let ip = st.ip, !ip.isEmpty { draftIP = ip }
        if let mask = st.netmask, !mask.isEmpty { draftNetmask = mask }
        if let gw = st.gateway, !gw.isEmpty { draftGateway = gw }
        if let d1 = st.dns.first, !d1.isEmpty { draftDNS1 = d1 }
        if st.dns.count > 1 { draftDNS2 = st.dns[1] }
    }

    private func submit() async {
        validationError = nil
        if !draftEnable {
            await viewModel.saveEdgeRouterConfig(.disabled())
            return
        }

        if let err = NetworkF211Validation.validateEdgeRouter(
            enable: true,
            ip: draftIP,
            netmask: draftNetmask,
            gateway: draftGateway,
            dns1: draftDNS1,
            dns2: draftDNS2
        ) {
            validationError = err
            return
        }

        let trimmedDNS1 = draftDNS1.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDNS2 = draftDNS2.trimmingCharacters(in: .whitespacesAndNewlines)
        let dnsList = trimmedDNS2.isEmpty ? [trimmedDNS1] : [trimmedDNS1, trimmedDNS2]

        let params = NetworkEdgeRouterSetConfigParams(
            enable: true,
            ip: draftIP.trimmingCharacters(in: .whitespacesAndNewlines),
            netmask: draftNetmask.trimmingCharacters(in: .whitespacesAndNewlines),
            gateway: draftGateway.trimmingCharacters(in: .whitespacesAndNewlines),
            ignore: draftIgnore,
            dns: dnsList
        )
        await viewModel.saveEdgeRouterConfig(params)
    }
}
