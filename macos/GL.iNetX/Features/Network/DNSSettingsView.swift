import SwiftUI

struct DNSSettingsView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: NetworkF29ViewModel

    @State private var draftManualEnable: Bool = false
    @State private var draftOverrideVPN: Bool = true
    @State private var draftLocalDNS: Bool = false
    @State private var draftManualType: NetworkDNSManualType = .manual

    @State private var draftDNS1: String = ""
    @State private var draftDNS2: String = ""
    @State private var draftDNS3: String = ""
    @State private var draftDNS4: String = ""

    @State private var draftProvider: String = "controld"
    @State private var draftProto: String = "dot"
    @State private var draftControlDType: Int = 1
    @State private var draftControlDID: String = ""
    @State private var draftFreeControlDID: String = "p0"
    @State private var draftNextDNSID: String = ""
    private struct EditableSecureServerEntry: Identifiable, Equatable {
        let id: UUID
        var address: String

        init(id: UUID = UUID(), address: String) {
            self.id = id
            self.address = address
        }
    }

    @State private var draftSelectedServer: String = ""
    @State private var draftManualSecureServers: [EditableSecureServerEntry] = []
    @State private var newSecureServerInput: String = ""
    @State private var editingSecureServerID: UUID?

    private static let dnsCardsGridColumns = [
        GridItem(.adaptive(minimum: 340), spacing: 16, alignment: .topLeading)
    ]

    @State private var lastSyncedDNSConfig: NetworkDNSConfig?
    @State private var validationError: String?
    @State private var isShowingOptionsSheet = false
    @State private var isShowingHostsSheet = false

    private var reloadTrigger: NetworkReloadTrigger {
        NetworkReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var isOperationLocked: Bool {
        !viewModel.isRouterMode || viewModel.isTapS2sActive
    }

    private var isManualFormDisabled: Bool {
        isOperationLocked || viewModel.isAdGuardHomeRunning || viewModel.isTorRunning || viewModel.isAstroWarpRunning
    }

    private var activeProviderInfo: NetworkDNSProviderInfo? {
        viewModel.dnsProviders.first { $0.provider == draftProvider }
    }

    private var availableProviderIDs: [String] {
        if !viewModel.dnsProviders.isEmpty {
            return viewModel.dnsProviders.map(\.provider)
        }
        return ["controld", "quad9", "cleanbrowsing", "nextdns", "cloudflare", "adguard_dns", "google_dns", "opendns", "manual"]
    }

    private var availableProtocols: [String] {
        if let info = activeProviderInfo, !info.supProto.isEmpty {
            return info.supProto
        }
        if draftProvider == "manual" {
            return ["dot", "doh", "doq", "odoh", "dnscrypt"]
        }
        return ["dot", "doh"]
    }

    private var availableServers: [NetworkDNSServerItem] {
        activeProviderInfo?.serverList ?? []
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingDNS && !viewModel.hasLoadedDNS,
            errorMessage: viewModel.hasLoadedDNS ? nil : viewModel.dnsErrorMessage,
            retryAction: {
                await viewModel.loadDNSData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
            }
        ) {
            PageScrollContainer(maxWidth: .standard) {
                NetworkNonRouterModeBanner(
                    systemStatus: viewModel.systemStatus,
                    featureName: "DNS 设置"
                )

                precedenceStatusBanner
                manualDNSConfigCard

                LazyVGrid(
                    columns: Self.dnsCardsGridColumns,
                    alignment: .leading,
                    spacing: 16
                ) {
                    wanDNSCard
                    vpnDNSCard
                }
            }
        }
        .navigationTitle("DNS 设置")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if viewModel.isRefreshingDNS {
                    ProgressView()
                        .controlSize(.small)
                }
                Button {
                    isShowingOptionsSheet = true
                } label: {
                    Label("DNS 选项", systemImage: "gearshape")
                }
                .disabled(isOperationLocked)

                Button {
                    isShowingHostsSheet = true
                } label: {
                    Label("编辑 Hosts", systemImage: "doc.text")
                }
                .disabled(isOperationLocked)

                Button {
                    Task {
                        await viewModel.loadDNSData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
                    }
                } label: {
                    Label("刷新", systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.isLoadingDNS || viewModel.isRefreshingDNS)
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            syncDraftFromConfig()
            await viewModel.loadDNSData(
                systemInfo: appViewModel.systemInfo,
                isBackgroundRefresh: viewModel.hasLoadedDNS
            )
            syncDraftFromConfig()
            if !Task.isCancelled && appViewModel.connectionState.isConnected {
                viewModel.startDNSPolling()
            } else {
                viewModel.stopDNSPolling()
            }
        }
        .onChange(of: hasUnsavedDNSChanges) { _, dirty in
            appViewModel.setUnsavedChanges(dirty, forPage: "DNS 设置")
        }
        .onDisappear {
            appViewModel.setUnsavedChanges(false, forPage: "DNS 设置")
            viewModel.stopDNSPolling()
        }
        .onChange(of: viewModel.dnsConfig) { oldValue, newValue in
            if lastSyncedDNSConfig == nil || draftMatchesConfig(oldValue) {
                syncDraftFromConfig()
                lastSyncedDNSConfig = newValue
            }
        }
        .sheet(isPresented: $isShowingOptionsSheet) {
            NetworkDNSOptionsSheet(
                appViewModel: appViewModel,
                viewModel: viewModel
            )
        }
        .sheet(isPresented: $isShowingHostsSheet) {
            NetworkDNSHostsSheet(viewModel: viewModel)
        }
    }

    // MARK: - Precedence & Status Banner

    @ViewBuilder
    private var precedenceStatusBanner: some View {
        if viewModel.isAstroWarpRunning {
            NetworkWarningBanner(
                tone: .info,
                title: "AstroWarp 正在接管 DNS",
                message: "当前处于 AstroWarp 协同模式，所有 DNS 请求将通过 AstroWarp 隧道转发，手动 DNS 设置已锁定。"
            )
        } else if viewModel.isTorRunning && (appViewModel.systemInfo?.supportsVPN ?? true) {
            if appViewModel.visibleDestinationSet().contains(.tor) {
                NetworkWarningBanner(
                    tone: .info,
                    title: "Tor 正在接管 DNS",
                    message: "当前已启用 Tor 服务，所有 DNS 查询将通过 Tor 网络解析，手动 DNS 设置已锁定。",
                    actionTitle: "前往 Tor 匿名网络",
                    action: {
                        appViewModel.requestNavigation(to: .tor)
                    }
                )
            } else {
                NetworkWarningBanner(
                    tone: .info,
                    title: "Tor 正在接管 DNS",
                    message: "当前已启用 Tor 服务，所有 DNS 查询将通过 Tor 网络解析，手动 DNS 设置已锁定。"
                )
            }
        } else if viewModel.isAdGuardHomeRunning && (appViewModel.systemInfo?.supportsVPN ?? true) {
            let upstream = viewModel.adGuardConfig?.dns.joined(separator: ", ") ?? ""
            let message = upstream.isEmpty
                ? "所有客户端 DNS 请求均由 AdGuard Home 处理，手动 DNS 表单已禁用。"
                : "所有客户端 DNS 请求均由 AdGuard Home 处理（当前上游：\(upstream)），手动 DNS 表单已禁用。"
            if appViewModel.visibleDestinationSet().contains(.adGuardHome) {
                NetworkWarningBanner(
                    tone: .warning,
                    title: "AdGuard Home 正在接管 DNS",
                    message: message,
                    actionTitle: "前往 AdGuard Home",
                    action: {
                        appViewModel.requestNavigation(to: .adGuardHome)
                    }
                )
            } else {
                NetworkWarningBanner(
                    tone: .warning,
                    title: "AdGuard Home 正在接管 DNS",
                    message: message
                )
            }
        } else if viewModel.dnsConfig.manualEnable && !viewModel.dnsConfig.overrideVPN {
            NetworkWarningBanner(
                tone: .info,
                title: "VPN 与手动 DNS 分流生效中",
                message: "当前未开启“覆盖所有 VPN 客户端 DNS”：VPN 隧道流量使用 VPN 服务端下发的 DNS，非 VPN 流量使用下方手动 DNS。",
                actionTitle: "切换为覆盖 VPN",
                action: {
                    Task {
                        await viewModel.saveDNSOverrideVPN(true)
                    }
                }
            )
        } else if viewModel.dnsConfig.manualEnable {
            NetworkWarningBanner(
                tone: .positive,
                title: "手动 DNS 已启用（覆盖全局与 VPN）",
                message: viewModel.dnsConfig.resolvedManualType == .secure
                    ? "当前使用加密 DNS (\(NetworkDNSProviderInfo.labelMap[viewModel.dnsConfig.resolvedProvider] ?? viewModel.dnsConfig.resolvedProvider))。"
                    : "当前使用自定义静态 DNS 服务器。"
            )
        } else {
            NetworkWarningBanner(
                tone: .positive,
                title: "自动获取 DNS 模式",
                message: "路由器当前自动使用上级 WAN 接口（及活跃 VPN 隧道）分配的 DNS 服务器。"
            )
        }
    }

    // MARK: - Manual / Encrypted DNS Configuration Card

    private var manualDNSConfigCard: some View {
        SectionCardView(
            title: "DNS 解析模式与服务器配置",
            systemImage: "magnifyingglass.circle",
            subtitle: "支持自动获取、手动静态 DNS（最多 4 组，支持 IP#端口 与预设）及加密 DNS（DoT / DoH / DoQ / ODoH / DNSCrypt）。"
        ) {
            VStack(alignment: .leading, spacing: 14) {
                if let validationError {
                    NetworkWarningBanner(
                        tone: .critical,
                        title: "配置校验未通过",
                        message: validationError
                    )
                }

                Toggle("启用手动 DNS（关闭则恢复自动模式）", isOn: $draftManualEnable)
                    .disabled(isManualFormDisabled)

                if appViewModel.systemInfo?.supportsVPN ?? true {
                    Toggle("覆盖所有 VPN 客户端的 DNS 设置", isOn: $draftOverrideVPN)
                        .disabled(isManualFormDisabled)
                }

                Toggle("允许通过局域网本地 DNS 服务器解析", isOn: $draftLocalDNS)
                    .disabled(isManualFormDisabled)

                if draftManualEnable {
                    Divider()

                    Picker("DNS 模式", selection: $draftManualType) {
                        ForEach(NetworkDNSManualType.allCases) { mode in
                            Text(localizedDisplayString(mode.title)).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .disabled(isManualFormDisabled)

                    switch draftManualType {
                    case .manual:
                        staticDNSForm
                    case .secure:
                        encryptedDNSForm
                    }
                }

                Divider()

                HStack {
                    Spacer()
                    SaveActionButton(
                        title: "应用",
                        savingTitle: "正在应用...",
                        isSaving: viewModel.isSavingDNS,
                        isDisabled: isManualFormDisabled
                    ) {
                        await applyManualConfig()
                    }
                }
            }
        }
    }

    private var staticDNSForm: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("静态 DNS 服务器列表")
                    .font(.callout.weight(.semibold))
                Spacer()
                Menu("快速填充预设") {
                    Section("国内常用 DNS") {
                        ForEach(NetworkDNSPreset.cnPresets) { preset in
                            Button(preset.label) {
                                applyPreset(preset)
                            }
                        }
                    }
                    Section("全球常用 DNS") {
                        ForEach(NetworkDNSPreset.globalPresets) { preset in
                            Button(preset.label) {
                                applyPreset(preset)
                            }
                        }
                    }
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .disabled(isManualFormDisabled)
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("DNS 1（必填）")
                        .font(.caption.weight(.medium))
                    TextField("例如 223.5.5.5 或 8.8.8.8#53", text: $draftDNS1)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.body, design: .monospaced))
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("DNS 2（可选）")
                        .font(.caption.weight(.medium))
                    TextField("IPv4 / IPv6 / IP#端口", text: $draftDNS2)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.body, design: .monospaced))
                }
            }
            .disabled(isManualFormDisabled)

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("DNS 3（可选）")
                        .font(.caption.weight(.medium))
                    TextField("IPv6 或备用 IPv4", text: $draftDNS3)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.body, design: .monospaced))
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("DNS 4（可选）")
                        .font(.caption.weight(.medium))
                    TextField("IPv6 或备用 IPv4", text: $draftDNS4)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.body, design: .monospaced))
                }
            }
            .disabled(isManualFormDisabled)
        }
    }

    private var encryptedDNSForm: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("加密 DNS 服务商")
                        .font(.caption.weight(.medium))
                    Picker("服务商", selection: $draftProvider) {
                        ForEach(availableProviderIDs, id: \.self) { provider in
                            Text(NetworkDNSProviderInfo.labelMap[provider] ?? provider).tag(provider)
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .onChange(of: draftProvider) { _, newProvider in
                        handleProviderChanged(to: newProvider)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 4) {
                    Text("传输协议")
                        .font(.caption.weight(.medium))
                    Picker("协议", selection: $draftProto) {
                        ForEach(availableProtocols, id: \.self) { proto in
                            Text(NetworkDNSProtocol(rawValue: proto)?.title ?? proto.uppercased()).tag(proto)
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .onChange(of: draftProto) { _, _ in
                        validationError = nil
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .disabled(isManualFormDisabled)

            if draftProvider == "controld" {
                controldFields
            } else if draftProvider == "nextdns" {
                VStack(alignment: .leading, spacing: 4) {
                    Text("NextDNS 配置 ID（可选，6 位以上字母数字或含连字符）")
                        .font(.caption.weight(.medium))
                    TextField("例如 abc123 或 device-abc123", text: $draftNextDNSID)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.body, design: .monospaced))
                }
                .disabled(isManualFormDisabled)
            } else if draftProvider == "manual" {
                manualEncryptedServersEditor
            } else {
                standardEncryptedServerPicker
            }
        }
    }

    private var controldFields: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("Control D 账户类型", selection: $draftControlDType) {
                Text("免费预设节点").tag(1)
                Text("高级版 Resolver ID").tag(0)
            }
            .pickerStyle(.segmented)
            .disabled(isManualFormDisabled)

            if draftControlDType == 0 {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Resolver ID（2~32 位字母数字）")
                        .font(.caption.weight(.medium))
                    TextField("输入您的 Control D Resolver ID", text: $draftControlDID)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.body, design: .monospaced))
                }
                .disabled(isManualFormDisabled)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    if !availableServers.isEmpty {
                        Picker("免费节点预设", selection: $draftFreeControlDID) {
                            ForEach(availableServers) { item in
                                Text(item.displayTitle).tag(item.name)
                            }
                        }
                    }
                    Text("Free ID（默认 p0，2~100 位字母数字或连字符）")
                        .font(.caption.weight(.medium))
                    TextField("p0", text: $draftFreeControlDID)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.body, design: .monospaced))
                }
                .disabled(isManualFormDisabled)
            }
        }
    }

    private var standardEncryptedServerPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            if availableServers.isEmpty {
                Text("当前服务商未返回节点列表。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                Picker("选择服务器节点", selection: $draftSelectedServer) {
                    ForEach(availableServers) { item in
                        Text(item.displayTitle).tag(item.name)
                    }
                }
                .disabled(isManualFormDisabled)

                if let selected = availableServers.first(where: { $0.name == draftSelectedServer }) {
                    VStack(alignment: .leading, spacing: 4) {
                        if let url = selected.url(for: draftProto), !url.isEmpty {
                            KeyValueRow(label: "端点 URL", value: url, monospaced: true)
                        }
                        if !selected.address.isEmpty {
                            KeyValueRow(label: "IPv4 地址", value: selected.address.joined(separator: ", "), monospaced: true)
                        }
                        if !selected.address6.isEmpty {
                            KeyValueRow(label: "IPv6 地址", value: selected.address6.joined(separator: ", "), monospaced: true)
                        }
                    }
                    .padding(10)
                    .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
                }
            }
        }
    }

    private var manualEncryptedServersEditor: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("手动加密 DNS 服务器列表（1~5 个）")
                .font(.caption.weight(.medium))

            Text(NetworkDNSProtocol(rawValue: draftProto)?.urlHint ?? "sdns://...")
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack {
                TextField("输入服务器地址，如 tls://1.1.1.1 或 https://dns.google/dns-query", text: $newSecureServerInput)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(.body, design: .monospaced))
                Button(editingSecureServerID == nil ? "添加" : "更新") {
                    addOrUpdateManualSecureServer()
                }
                .buttonStyle(.borderedProminent)
                .disabled(isManualFormDisabled || (editingSecureServerID == nil && draftManualSecureServers.count >= 5))

                if editingSecureServerID != nil {
                    Button("取消") {
                        editingSecureServerID = nil
                        newSecureServerInput = ""
                    }
                    .buttonStyle(.bordered)
                }
            }
            .disabled(isManualFormDisabled)

            if draftManualSecureServers.isEmpty {
                Text("尚未添加服务器地址。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(draftManualSecureServers) { entry in
                    HStack {
                        Text(entry.address)
                            .font(.callout)
                            .monospaced()
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer()
                        Button("编辑") {
                            editingSecureServerID = entry.id
                            newSecureServerInput = entry.address
                        }
                        .buttonStyle(.bordered)
                        Button(role: .destructive) {
                            draftManualSecureServers.removeAll { $0.id == entry.id }
                            if editingSecureServerID == entry.id {
                                editingSecureServerID = nil
                                newSecureServerInput = ""
                            }
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.bordered)
                        .accessibilityLabel("删除服务器 \(entry.address)")
                    }
                    .padding(.vertical, 2)
                }
                .disabled(isManualFormDisabled)
            }
        }
    }

    // MARK: - WAN & VPN DNS Cards

    private var wanDNSCard: some View {
        SectionCardView(
            title: "WAN 接口 DNS",
            systemImage: "network",
            subtitle: "路由器从各上联接口获取到的 DNS 地址（每 10 秒自动刷新）。"
        ) {
            if viewModel.wanDNSList.isEmpty {
                Text("暂无 WAN DNS 记录")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(viewModel.wanDNSList) { item in
                        KeyValueRow(
                            label: item.displayInterfaceName,
                            value: item.dns.isEmpty ? "未分配" : item.dns.joined(separator: ", "),
                            monospaced: true
                        )
                    }
                }
            }
        }
    }

    private var vpnDNSCard: some View {
        SectionCardView(
            title: "VPN 隧道 DNS",
            systemImage: "lock.shield",
            subtitle: "当前活跃 VPN 隧道下发的 DNS 服务器。"
        ) {
            if viewModel.vpnDNSList.isEmpty {
                Text("当前无活跃 VPN 隧道 DNS")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(viewModel.vpnDNSList) { item in
                        let matchedTunnel = viewModel.systemStatus?.vpnclientStatus.first {
                            $0.tunnelID?.stringValue == item.tunnelID.stringValue
                        }
                        let label = matchedTunnel?.name ?? "隧道 #\(item.tunnelID.stringValue)"
                        KeyValueRow(
                            label: label,
                            value: item.dns.isEmpty ? "--" : item.dns.joined(separator: ", "),
                            monospaced: true
                        )
                    }
                }
            }
        }
    }

    // MARK: - Draft Helpers & Submission

    private var hasUnsavedDNSChanges: Bool {
        viewModel.hasLoadedDNS && !draftMatchesConfig(viewModel.dnsConfig)
    }

    private func draftMatchesConfig(_ cfg: NetworkDNSConfig) -> Bool {
        draftManualEnable == cfg.manualEnable
            && draftOverrideVPN == cfg.overrideVPN
            && draftLocalDNS == cfg.manualLocalDNS
            && draftManualType == cfg.resolvedManualType
            && draftDNS1 == (cfg.manualList.count > 0 ? cfg.manualList[0] : "")
            && draftDNS2 == (cfg.manualList.count > 1 ? cfg.manualList[1] : "")
            && draftDNS3 == (cfg.manualList.count > 2 ? cfg.manualList[2] : "")
            && draftDNS4 == (cfg.manualList.count > 3 ? cfg.manualList[3] : "")
            && draftProvider == cfg.resolvedProvider
            && draftProto == cfg.resolvedProtocol
            && draftControlDType == cfg.controldType
            && draftControlDID == cfg.controldID
            && draftNextDNSID == cfg.nextdnsID
            && draftManualSecureServers.map(\.address) == cfg.secureManualList
    }

    private func syncDraftFromConfig() {
        let cfg = viewModel.dnsConfig
        lastSyncedDNSConfig = cfg
        validationError = nil
        draftManualEnable = cfg.manualEnable
        draftOverrideVPN = cfg.overrideVPN
        draftLocalDNS = cfg.manualLocalDNS
        draftManualType = cfg.resolvedManualType

        draftDNS1 = cfg.manualList.count > 0 ? cfg.manualList[0] : ""
        draftDNS2 = cfg.manualList.count > 1 ? cfg.manualList[1] : ""
        draftDNS3 = cfg.manualList.count > 2 ? cfg.manualList[2] : ""
        draftDNS4 = cfg.manualList.count > 3 ? cfg.manualList[3] : ""

        let provider = cfg.resolvedProvider
        draftProvider = provider
        draftProto = cfg.resolvedProtocol
        draftControlDType = cfg.controldType
        draftControlDID = cfg.controldID
        draftNextDNSID = cfg.nextdnsID

        if provider == "controld" {
            draftFreeControlDID = cfg.serversList.first ?? "p0"
            draftSelectedServer = ""
        } else {
            draftFreeControlDID = "p0"
            let firstAvailable = viewModel.dnsProviders.first(where: { $0.provider == provider })?.serverList.first?.name ?? ""
            draftSelectedServer = cfg.serversList.first ?? firstAvailable
        }
        draftManualSecureServers = cfg.secureManualList.map { EditableSecureServerEntry(address: $0) }
        editingSecureServerID = nil
    }

    private func handleProviderChanged(to newProvider: String) {
        validationError = nil
        let supportedProtos = viewModel.dnsProviders.first(where: { $0.provider == newProvider })?.supProto ?? ["dot", "doh"]
        if !supportedProtos.contains(draftProto) {
            draftProto = supportedProtos.first ?? "dot"
        }
        if newProvider == "controld" {
            if draftFreeControlDID.isEmpty {
                draftFreeControlDID = "p0"
            }
        } else if newProvider != "nextdns" && newProvider != "manual" {
            let servers = viewModel.dnsProviders.first(where: { $0.provider == newProvider })?.serverList ?? []
            if !servers.contains(where: { $0.name == draftSelectedServer }) {
                draftSelectedServer = servers.first?.name ?? ""
            }
        }
    }

    private func applyPreset(_ preset: NetworkDNSPreset) {
        draftDNS1 = preset.dns1
        draftDNS2 = preset.dns2
        draftDNS3 = preset.dns3
        draftDNS4 = preset.dns4
        validationError = nil
    }

    private func addOrUpdateManualSecureServer() {
        let trimmed = newSecureServerInput.trimmingCharacters(in: .whitespacesAndNewlines)
        if let err = NetworkDNSValidation.validateEncryptedServerAddress(trimmed, protocolName: draftProto) {
            validationError = err
            return
        }
        let isDuplicate = draftManualSecureServers.contains { existing in
            if existing.id == editingSecureServerID { return false }
            return existing.address == trimmed
        }
        if isDuplicate {
            validationError = "该服务器地址已存在于列表中。"
            return
        }
        validationError = nil
        if let editID = editingSecureServerID,
           let editIdx = draftManualSecureServers.firstIndex(where: { $0.id == editID }) {
            draftManualSecureServers[editIdx].address = trimmed
            editingSecureServerID = nil
        } else {
            draftManualSecureServers.append(EditableSecureServerEntry(address: trimmed))
        }
        newSecureServerInput = ""
    }

    private func applyManualConfig() async {
        let params = NetworkDNSSetManualParams(
            manualEnable: draftManualEnable,
            overrideVPN: draftOverrideVPN,
            manualLocalDNS: draftLocalDNS,
            manualType: draftManualType,
            manualList: [draftDNS1, draftDNS2, draftDNS3, draftDNS4],
            provider: draftProvider,
            proto: draftProto,
            controldType: draftControlDType,
            controldID: draftControlDID,
            freeControlDID: draftFreeControlDID,
            nextdnsID: draftNextDNSID,
            dnsServer: draftSelectedServer,
            secureManualList: draftManualSecureServers.map(\.address)
        )
        if let error = NetworkDNSValidation.validateManualDNSParams(params) {
            validationError = error
            return
        }
        validationError = nil
        await viewModel.saveDNSManualConfig(params)
    }
}

// MARK: - DNS Options Sheet (`rebind_protection`, `force_dns`)

private struct NetworkDNSOptionsSheet: View {
    @Environment(\.dismiss) private var dismiss

    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: NetworkF29ViewModel

    @State private var rebindProtection: Bool = false
    @State private var forceDNS: Bool = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("DNS 高级选项")
                    .font(.title3.weight(.semibold))
                Spacer()
            }
            .padding()

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Toggle(isOn: $rebindProtection) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("DNS 重绑定保护 (Rebind Protection)")
                                .font(.callout.weight(.medium))
                            Text("拦截来自公网 DNS 的私有 IP 响应，防止局域网 DNS 重绑定攻击。")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Divider()

                    Toggle(isOn: $forceDNS) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("强制所有客户端使用路由器 DNS")
                                .font(.callout.weight(.medium))
                            Text("劫持局域网设备发往外部 53 端口的 DNS 请求并重定向至路由器。")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    if (appViewModel.systemInfo?.supportsBark ?? false) && forceDNS {
                        NetworkWarningBanner(
                            tone: .warning,
                            title: "Bark 家长控制兼容提示",
                            message: "强制 DNS 可能会覆盖 Bark 或部分设备自定义的 DNS 解析策略。"
                        )
                    }
                }
                .padding()
            }

            Divider()

            HStack {
                Spacer()
                Button("取消") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                SaveActionButton(
                    title: "保存",
                    savingTitle: "正在保存...",
                    isSaving: viewModel.isSavingDNS
                ) {
                    let ok = await viewModel.saveDNSOptions(
                        rebindProtection: rebindProtection,
                        forceDNS: forceDNS
                    )
                    if ok {
                        dismiss()
                    }
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(minWidth: 460, minHeight: 320)
        .onAppear {
            rebindProtection = viewModel.dnsConfig.rebindProtection
            forceDNS = viewModel.dnsConfig.forceDNS
        }
    }
}

// MARK: - DNS Hosts Editor Sheet (`dns.get_host` / `dns.set_host`)

private struct NetworkDNSHostsSheet: View {
    @Environment(\.dismiss) private var dismiss

    @Bindable var viewModel: NetworkF29ViewModel
    @State private var draftContent: String = ""
    @State private var invalidLines: [Int] = []

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("编辑本地 Hosts")
                    .font(.title3.weight(.semibold))
                Spacer()
                if viewModel.isLoadingHosts {
                    ProgressView().controlSize(.small)
                }
            }
            .padding()

            Divider()

            VStack(alignment: .leading, spacing: 12) {
                NetworkWarningBanner(
                    tone: .info,
                    title: "格式说明",
                    message: "每行一条记录，格式为“IP 地址 + 空格 + 域名”（例如：192.168.8.10 nas.local），支持 IPv4 与 IPv6。"
                )

                if !invalidLines.isEmpty {
                    let lineText = invalidLines.prefix(8).map(String.init).joined(separator: ", ")
                    NetworkWarningBanner(
                        tone: .critical,
                        title: "Hosts 语法错误",
                        message: "以下行号格式无效：第 \(lineText) 行。"
                    )
                }

                ZStack {
                    TextEditor(text: $draftContent)
                        .font(.system(.callout, design: .monospaced))
                        .padding(6)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(invalidLines.isEmpty ? Color.primary.opacity(0.15) : Color.red, lineWidth: 1)
                        )
                        .onChange(of: draftContent) { _, newValue in
                            invalidLines = NetworkDNSValidation.invalidHostLineNumbers(in: newValue)
                        }

                    if viewModel.isLoadingHosts && draftContent.isEmpty {
                        ProgressView("正在读取 Hosts...")
                    }
                }
            }
            .padding()

            Divider()

            HStack {
                Button("重新加载") {
                    Task {
                        await viewModel.loadDNSHosts()
                        draftContent = viewModel.hostsContent
                        invalidLines = NetworkDNSValidation.invalidHostLineNumbers(in: draftContent)
                    }
                }
                .disabled(viewModel.isLoadingHosts || viewModel.isSavingHosts)
                Spacer()
                Button("取消") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                SaveActionButton(
                    title: "保存",
                    savingTitle: "正在保存...",
                    isSaving: viewModel.isSavingHosts,
                    isDisabled: !invalidLines.isEmpty || viewModel.isLoadingHosts
                ) {
                    invalidLines = NetworkDNSValidation.invalidHostLineNumbers(in: draftContent)
                    guard invalidLines.isEmpty else { return }
                    let ok = await viewModel.saveDNSHosts(draftContent)
                    if ok {
                        dismiss()
                    }
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(minWidth: 560, minHeight: 460)
        .onAppear {
            draftContent = viewModel.hostsContent
            invalidLines = NetworkDNSValidation.invalidHostLineNumbers(in: draftContent)
        }
        .task {
            await viewModel.loadDNSHosts()
            draftContent = viewModel.hostsContent
            invalidLines = NetworkDNSValidation.invalidHostLineNumbers(in: draftContent)
        }
    }
}
