import SwiftUI
import UniformTypeIdentifiers

// MARK: - Edit Client Info Sheet (`clients.set_info`)

struct ClientEditInfoSheet: View {
    let client: ClientInfo
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: ClientsViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var aliasText: String
    @State private var selectedClass: ClientDeviceClass

    init(client: ClientInfo, appViewModel: RouterAppViewModel, viewModel: ClientsViewModel) {
        self.client = client
        self._appViewModel = Bindable(appViewModel)
        self._viewModel = Bindable(viewModel)
        self._aliasText = State(initialValue: client.alias ?? "")
        self._selectedClass = State(initialValue: client.resolvedDeviceClass)
    }

    private var aliasError: String? {
        ClientsValidation.validateAlias(aliasText)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("编辑设备信息")
                .font(.title3.bold())

            Form {
                LabeledContent("MAC 地址") {
                    Text(client.normalizedMAC)
                        .monospaced()
                }
                LabeledContent("原始主机名") {
                    Text(client.name.isEmpty ? "未知" : client.name)
                }

                TextField("设备别名（留空恢复默认）", text: $aliasText)
                if let aliasError {
                    Text(aliasError)
                        .font(.caption)
                        .foregroundStyle(.red)
                } else {
                    Text("最多 32 个字符，不能包含英文逗号 (,) 或双引号 (\")。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Picker("设备图标类型", selection: $selectedClass) {
                    Text("默认设备").tag(ClientDeviceClass.unknown)
                    ForEach(ClientDeviceClass.selectableCases) { item in
                        Label(item.title, systemImage: item.systemImage)
                            .tag(item)
                    }
                }
            }
            .formStyle(.grouped)

            HStack {
                Spacer()
                Button("取消") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                SaveActionButton(
                    title: "保存",
                    isSaving: viewModel.isSavingClientAction,
                    isDisabled: aliasError != nil
                ) {
                    let ok = await viewModel.updateClientInfo(
                        mac: client.normalizedMAC,
                        alias: aliasText,
                        deviceClass: selectedClass,
                        systemInfo: appViewModel.systemInfo
                    )
                    if ok { dismiss() }
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(minWidth: 440, minHeight: 340)
        .onAppear {
            aliasText = client.alias ?? ""
            selectedClass = client.resolvedDeviceClass
        }
    }
}

// MARK: - Speed Limit Sheet (`qos.*speed_limit_rule`)

struct ClientSpeedLimitSheet: View {
    let client: ClientInfo
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: ClientsViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var downloadInput: String
    @State private var uploadInput: String
    @State private var isConfirmingRemoveLimit = false

    init(client: ClientInfo, appViewModel: RouterAppViewModel, viewModel: ClientsViewModel) {
        self.client = client
        self._appViewModel = Bindable(appViewModel)
        self._viewModel = Bindable(viewModel)
        self._downloadInput = State(initialValue: client.limitRx.value > 0 ? String(client.limitRx.value) : "")
        self._uploadInput = State(initialValue: client.limitTx.value > 0 ? String(client.limitTx.value) : "")
    }

    private var downloadValidation: (value: Int64?, error: String?) {
        ClientsValidation.validateSpeedLimitInput(downloadInput)
    }

    private var uploadValidation: (value: Int64?, error: String?) {
        ClientsValidation.validateSpeedLimitInput(uploadInput)
    }

    private var validationError: String? {
        downloadValidation.error ?? uploadValidation.error
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("设备限速 — \(client.displayName)")
                .font(.title3.bold())

            if !viewModel.isSpeedLimitAvailable() {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Text("当前无法设置限速：\(viewModel.speedLimitDisableReasons().joined(separator: "、"))。请先在对应网络设置中关闭冲突功能。")
                        .font(.callout)
                }
                .padding(10)
                .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
            }

            Form {
                LabeledContent("MAC 地址") {
                    Text(client.normalizedMAC).monospaced()
                }

                TextField("下载限速 (KB/s，0 或留空为不限速)", text: $downloadInput)
                    .monospacedDigit()
                TextField("上传限速 (KB/s，0 或留空为不限速)", text: $uploadInput)
                    .monospacedDigit()

                if let validationError {
                    Text(validationError)
                        .font(.caption)
                        .foregroundStyle(.red)
                } else {
                    Text("允许范围：0 ~ 1,073,741,824 KB/s（1 MB/s = 1024 KB/s）。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                FlowLayout(spacing: 8, lineSpacing: 6) {
                    Text("快捷预设：")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    presetButton("不限速", dl: 0, ul: 0)
                    presetButton("1 MB/s", dl: 1024, ul: 512)
                    presetButton("5 MB/s", dl: 5120, ul: 2048)
                    presetButton("10 MB/s", dl: 10240, ul: 5120)
                }
            }
            .formStyle(.grouped)

            HStack {
                if client.hasSpeedLimit {
                    Button("移除限速", role: .destructive) {
                        isConfirmingRemoveLimit = true
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isSavingClientAction || !viewModel.isSpeedLimitAvailable())
                }

                Spacer()
                Button("取消") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                SaveActionButton(
                    title: "应用",
                    isSaving: viewModel.isSavingClientAction,
                    isDisabled: validationError != nil || !viewModel.isSpeedLimitAvailable()
                ) {
                    guard let dl = downloadValidation.value,
                          let ul = uploadValidation.value
                    else { return }
                    let ok = await viewModel.setSpeedLimit(
                        mac: client.normalizedMAC,
                        downloadKBps: dl,
                        uploadKBps: ul,
                        systemInfo: appViewModel.systemInfo
                    )
                    if ok { dismiss() }
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(minWidth: 480, minHeight: 380)
        .confirmationDialog("确认移除设备限速？", isPresented: $isConfirmingRemoveLimit, titleVisibility: .visible) {
            Button("移除限速", role: .destructive) {
                Task {
                    let ok = await viewModel.removeSpeedLimit(
                        mac: client.normalizedMAC,
                        systemInfo: appViewModel.systemInfo
                    )
                    if ok { dismiss() }
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将恢复「\(client.displayName)」的上下行速率为不限速。")
        }
    }

    private func presetButton(_ title: String, dl: Int64, ul: Int64) -> some View {
        Button(title) {
            downloadInput = dl == 0 ? "" : String(dl)
            uploadInput = ul == 0 ? "" : String(ul)
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
    }
}

// MARK: - Static IP Bind Sheet (`vlan_subnet.*` / `lan.*`)

struct ClientStaticBindSheet: View {
    let client: ClientInfo
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: ClientsViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var ipAddress: String
    @State private var bindName: String
    @State private var hostname: String
    @State private var selectedDisplayName: String
    @State private var isConfirmingUnbind = false

    private var existingEntry: StaticBindEntry? {
        viewModel.staticBindEntry(for: client)
    }

    init(client: ClientInfo, appViewModel: RouterAppViewModel, viewModel: ClientsViewModel) {
        self.client = client
        self._appViewModel = Bindable(appViewModel)
        self._viewModel = Bindable(viewModel)
        let existing = viewModel.staticBindEntry(for: client)
        self._ipAddress = State(initialValue: existing?.ip ?? client.ip)
        self._bindName = State(initialValue: existing?.name ?? client.alias ?? client.name)
        self._hostname = State(initialValue: existing?.hostname ?? client.name)
        self._selectedDisplayName = State(initialValue: existing?.displayName ?? viewModel.vlanSubnets.first?.displayName ?? "main")
    }

    private var validationError: String? {
        let trimmedIP = ipAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        if !ClientsValidation.isValidIPv4(trimmedIP) {
            return "请输入有效的 IPv4 地址。"
        }
        if let nameErr = ClientsValidation.validateStaticBindName(bindName.trimmingCharacters(in: .whitespacesAndNewlines)) {
            return nameErr
        }
        if let hostErr = ClientsValidation.validateHostname(hostname) {
            return hostErr
        }
        return nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(existingEntry == nil ? "添加静态 IP 绑定" : "编辑静态 IP 绑定")
                .font(.title3.bold())

            Form {
                LabeledContent("MAC 地址") {
                    Text(client.normalizedMAC).monospaced()
                }

                if !viewModel.vlanSubnets.isEmpty {
                    Picker("所属子网", selection: $selectedDisplayName) {
                        ForEach(viewModel.vlanSubnets) { subnet in
                            let key = subnet.displayName ?? subnet.name ?? "main"
                            Text("\(key) (\(subnet.ip ?? ""))").tag(key)
                        }
                    }
                    .disabled(existingEntry != nil)
                }

                TextField("保留 IPv4 地址", text: $ipAddress)
                    .font(.system(.body, design: .monospaced))
                TextField("设备名称（可选）", text: $bindName)
                TextField("主机名（可选）", text: $hostname)

                if let validationError {
                    Text(validationError)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
            .formStyle(.grouped)

            HStack {
                if existingEntry != nil {
                    Button("解除绑定", role: .destructive) {
                        isConfirmingUnbind = true
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isSavingClientAction)
                }

                Spacer()
                Button("取消") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                SaveActionButton(
                    title: existingEntry == nil ? "添加绑定" : "保存修改",
                    isSaving: viewModel.isSavingClientAction,
                    isDisabled: validationError != nil
                ) {
                    let ok: Bool
                    if existingEntry != nil {
                        ok = await viewModel.updateStaticBind(
                            mac: client.normalizedMAC,
                            ip: ipAddress,
                            hostname: hostname,
                            name: bindName,
                            displayName: selectedDisplayName,
                            systemInfo: appViewModel.systemInfo
                        )
                    } else {
                        ok = await viewModel.addStaticBind(
                            name: bindName,
                            mac: client.normalizedMAC,
                            ip: ipAddress,
                            hostname: hostname,
                            oneClick: false,
                            displayName: selectedDisplayName,
                            systemInfo: appViewModel.systemInfo
                        )
                    }
                    if ok { dismiss() }
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(minWidth: 460, minHeight: 380)
        .confirmationDialog("确认解除静态 IP 绑定？", isPresented: $isConfirmingUnbind, titleVisibility: .visible) {
            Button("解除绑定", role: .destructive) {
                Task {
                    let ok = await viewModel.removeStaticBind(
                        mac: client.normalizedMAC,
                        mode: 0,
                        displayName: existingEntry?.displayName,
                        systemInfo: appViewModel.systemInfo
                    )
                    if ok { dismiss() }
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将移除「\(client.displayName)」(\(client.normalizedMAC)) 的静态 IP 分配规则。")
        }
    }
}

// MARK: - Per-MAC VPN Tunnel Sheet (`vpn-client.set_single_mac`)

struct ClientVPNTunnelsSheet: View {
    let client: ClientInfo
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: ClientsViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var selectedTunnelIDs: Set<ClientsFlexibleID>

    init(client: ClientInfo, appViewModel: RouterAppViewModel, viewModel: ClientsViewModel) {
        self.client = client
        self._appViewModel = Bindable(appViewModel)
        self._viewModel = Bindable(viewModel)
        self._selectedTunnelIDs = State(
            initialValue: viewModel.initialVPNTunnelSelection(for: client.normalizedMAC)
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("VPN 策略分配 — \(client.displayName)")
                .font(.title3.bold())

            Text("MAC：\(client.normalizedMAC)")
                .font(.callout)
                .monospaced()
                .foregroundStyle(.secondary)

            if viewModel.vpnTunnelConfig.tunnels.isEmpty {
                ContentUnavailableView(
                    "暂无按设备匹配的 VPN 策略",
                    systemImage: "lock.shield",
                    description: Text("请在 VPN 策略路由中创建类型为「按 MAC 地址」或「排除 MAC 地址」的隧道规则。")
                )
                .frame(height: 180)
            } else {
                List {
                    ForEach(viewModel.vpnTunnelConfig.tunnels) { tunnel in
                        let immutable = tunnel.immutableReason(for: client.normalizedMAC)
                        HStack {
                            Toggle(
                                isOn: Binding(
                                    get: {
                                        if immutable != nil {
                                            return tunnel.isIncludedInMACList(for: client.normalizedMAC)
                                        }
                                        return selectedTunnelIDs.contains(tunnel.tunnelID)
                                    },
                                    set: { isOn in
                                        if isOn {
                                            selectedTunnelIDs.insert(tunnel.tunnelID)
                                        } else {
                                            selectedTunnelIDs.remove(tunnel.tunnelID)
                                        }
                                    }
                                )
                            ) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(tunnel.name.isEmpty ? "隧道 #\(tunnel.tunnelID.stringValue)" : tunnel.name)
                                        .font(.body.weight(.medium))
                                    Text("匹配模式：\(tunnel.fromModeLabel) · 出口：\(tunnel.via?.via ?? "--")")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    if let hint = tunnel.singleMacActionHint {
                                        Text(hint)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                            .disabled(immutable != nil)

                            Spacer()
                            if let immutable {
                                StatusBadgeView(text: immutable.description, tone: .neutral)
                            }
                        }
                    }
                }
                .frame(minHeight: 200, maxHeight: 300)
            }

            HStack {
                Spacer()
                Button("取消") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                SaveActionButton(
                    title: "应用 VPN 策略",
                    isSaving: viewModel.isSavingClientAction,
                    isDisabled: !viewModel.hasActionableVPNTunnels(for: client)
                ) {
                    let orderedIDs = viewModel.orderedVPNTunnelIDs(selectedIDs: selectedTunnelIDs)
                    let ok = await viewModel.setClientVPNTunnels(
                        mac: client.normalizedMAC,
                        tunnelIDs: orderedIDs,
                        systemInfo: appViewModel.systemInfo
                    )
                    if ok { dismiss() }
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(minWidth: 520, minHeight: 380)
    }
}

// MARK: - Black / White List Manager Sheet (`black_white_list.set_config`)

struct AccessControlSheet: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: ClientsViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var selectedMode: AccessControlMode
    @State private var blackListText: String
    @State private var whiteListText: String
    @State private var isShowingImporter = false
    @State private var importNotice: String?

    init(appViewModel: RouterAppViewModel, viewModel: ClientsViewModel) {
        self._appViewModel = Bindable(appViewModel)
        self._viewModel = Bindable(viewModel)
        self._selectedMode = State(initialValue: viewModel.accessControlConfig.resolvedMode)
        self._blackListText = State(initialValue: viewModel.accessControlConfig.blackMac.joined(separator: "\n"))
        self._whiteListText = State(initialValue: viewModel.accessControlConfig.whiteMac.joined(separator: "\n"))
    }

    private var activeTextBinding: Binding<String> {
        selectedMode == .black ? $blackListText : $whiteListText
    }

    private func validationError(
        for parsed: (valid: [String], invalid: [String], exceedsLimit: Bool),
        selfMAC: String?
    ) -> String? {
        if !parsed.invalid.isEmpty {
            return "发现无效 MAC 地址：\(parsed.invalid.prefix(3).joined(separator: ", "))"
        }
        if parsed.exceedsLimit {
            return "MAC 地址数量不能超过 \(ClientsValidation.maxAccessControlMACCount) 个。"
        }
        return ClientsValidation.prepareAccessControlMACsForSave(
            mode: selectedMode,
            macs: parsed.valid,
            selfMAC: selfMAC
        ).error
    }

    var body: some View {
        let selfMAC = viewModel.selfClientMAC
        let parsed = ClientsValidation.parseBulkMACs(selectedMode == .black ? blackListText : whiteListText)
        let currentValidationError = validationError(for: parsed, selfMAC: selfMAC)

        VStack(alignment: .leading, spacing: 14) {
            Text("MAC 接入黑白名单")
                .font(.title3.bold())

            Picker("控制模式", selection: $selectedMode) {
                ForEach(AccessControlMode.allCases) { mode in
                    Text(localizedDisplayString(mode.title)).tag(mode)
                }
            }
            .pickerStyle(.segmented)

            HStack {
                Text("每行或以逗号/空格分隔输入 MAC 地址（最多 \(ClientsValidation.maxAccessControlMACCount) 个，当前已解析 \(parsed.valid.count) 个）")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("导入 TXT/CSV") {
                    isShowingImporter = true
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            if selectedMode == .white, let selfMAC {
                HStack(spacing: 6) {
                    Image(systemName: "info.circle.fill")
                        .foregroundStyle(Color.accentColor)
                    Text("白名单模式下，保存时将自动确保包含本机 MAC (\(selfMAC))。")
                        .font(.caption)
                }
            }

            TextEditor(text: activeTextBinding)
                .font(.system(.body, design: .monospaced))
                .frame(minHeight: 180, maxHeight: 320)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.primary.opacity(0.15), lineWidth: 1)
                )

            if let importNotice {
                Text(importNotice)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if let currentValidationError {
                Text(currentValidationError)
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            HStack {
                Button("格式化列表") {
                    activeTextBinding.wrappedValue = parsed.valid.joined(separator: "\n")
                }
                .buttonStyle(.bordered)

                Spacer()
                Button("取消") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                SaveActionButton(
                    title: "保存列表",
                    isSaving: viewModel.isSavingClientAction,
                    isDisabled: currentValidationError != nil
                ) {
                    let ok = await viewModel.saveAccessControlConfig(
                        mode: selectedMode,
                        macs: parsed.valid,
                        systemInfo: appViewModel.systemInfo
                    )
                    if ok { dismiss() }
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(minWidth: 560, minHeight: 440)
        .fileImporter(
            isPresented: $isShowingImporter,
            allowedContentTypes: [.plainText, .commaSeparatedText],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                let didAccess = url.startAccessingSecurityScopedResource()
                defer {
                    if didAccess { url.stopAccessingSecurityScopedResource() }
                }
                if let content = try? String(contentsOf: url, encoding: .utf8) {
                    let parsed = ClientsValidation.parseBulkMACs(content)
                    activeTextBinding.wrappedValue = parsed.valid.joined(separator: "\n")
                    importNotice = "已导入 \(parsed.valid.count) 个有效 MAC，忽略 \(parsed.invalid.count) 个无效项。"
                } else {
                    importNotice = "无法读取所选文件内容。"
                }
            case .failure(let error):
                importNotice = "文件导入失败：\(error.localizedDescription)"
            }
        }
    }
}
