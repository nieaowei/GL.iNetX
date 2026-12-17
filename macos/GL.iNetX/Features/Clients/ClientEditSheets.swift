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
            Text(L10n.Clients.editDeviceInfo)
                .font(.title3.bold())

            Form {
                LabeledContent(L10n.Common.macAddress) {
                    Text(client.normalizedMAC)
                        .monospaced()
                }
                LabeledContent(L10n.Clients.originalHostname) {
                    Text(client.name.isEmpty ? L10n.Common.unknown : client.name)
                }

                TextField(L10n.Clients.deviceAliasLeaveBlankDefault, text: $aliasText)
                if let aliasError {
                    Text(aliasError)
                        .font(.caption)
                        .foregroundStyle(.red)
                } else {
                    Text(L10n.Clients.up32CharactersCannotContain)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Picker(L10n.Clients.deviceIcon, selection: $selectedClass) {
                    Text(L10n.Clients.defaultDevice).tag(ClientDeviceClass.unknown)
                    ForEach(ClientDeviceClass.selectableCases) { item in
                        Label(item.title, systemImage: item.systemImage)
                            .tag(item)
                    }
                }
            }
            .formStyle(.grouped)

            HStack {
                Spacer()
                Button(L10n.Common.cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                SaveActionButton(
                    title: L10n.Common.save,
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
            Text(L10n.Clients.deviceSpeedLimitFormatted(client.displayName))
                .font(.title3.bold())

            if !viewModel.isSpeedLimitAvailable() {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Text(L10n.Clients.cannotSetSpeedLimitDisable(viewModel.speedLimitDisableReasons().joined(separator: L10n.Common.listSeparator)))
                        .font(.callout)
                }
                .padding(10)
                .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
            }

            Form {
                LabeledContent(L10n.Common.macAddress) {
                    Text(client.normalizedMAC).monospaced()
                }

                TextField(L10n.Clients.downloadLimitKbS0, text: $downloadInput)
                    .monospacedDigit()
                TextField(L10n.Clients.uploadLimitKbS0, text: $uploadInput)
                    .monospacedDigit()

                if let validationError {
                    Text(validationError)
                        .font(.caption)
                        .foregroundStyle(.red)
                } else {
                    Text(L10n.Clients.allowedRange01073)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                FlowLayout(spacing: 8, lineSpacing: 6) {
                    Text(L10n.Clients.quickPresets)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    presetButton(L10n.Clients.unlimited, dl: 0, ul: 0)
                    presetButton("1 MB/s", dl: 1024, ul: 512)
                    presetButton("5 MB/s", dl: 5120, ul: 2048)
                    presetButton("10 MB/s", dl: 10240, ul: 5120)
                }
            }
            .formStyle(.grouped)

            HStack {
                if client.hasSpeedLimit {
                    Button(L10n.Clients.removeSpeedLimit, role: .destructive) {
                        isConfirmingRemoveLimit = true
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isSavingClientAction || !viewModel.isSpeedLimitAvailable())
                }

                Spacer()
                Button(L10n.Common.cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                SaveActionButton(
                    title: L10n.Common.apply,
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
        .confirmationDialog(L10n.Clients.removeDeviceSpeedLimit, isPresented: $isConfirmingRemoveLimit, titleVisibility: .visible) {
            Button(L10n.Clients.removeSpeedLimit, role: .destructive) {
                Task {
                    let ok = await viewModel.removeSpeedLimit(
                        mac: client.normalizedMAC,
                        systemInfo: appViewModel.systemInfo
                    )
                    if ok { dismiss() }
                }
            }
            Button(L10n.Common.cancel, role: .cancel) {}
        } message: {
            Text(L10n.Clients.restoresUnlimitedUploadDownloadSpeeds(client.displayName))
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
            return L10n.Common.enterValidIpv4Address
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
            Text(existingEntry == nil ? L10n.Clients.addStaticIpBinding : L10n.Clients.editStaticIpBinding)
                .font(.title3.bold())

            Form {
                LabeledContent(L10n.Common.macAddress) {
                    Text(client.normalizedMAC).monospaced()
                }

                if !viewModel.vlanSubnets.isEmpty {
                    Picker(L10n.Clients.subnet, selection: $selectedDisplayName) {
                        ForEach(viewModel.vlanSubnets) { subnet in
                            let key = subnet.displayName ?? subnet.name ?? "main"
                            Text(L10n.verbatim("\(key) (\(subnet.ip ?? ""))")).tag(key)
                        }
                    }
                    .disabled(existingEntry != nil)
                }

                TextField(L10n.Clients.reservedIpv4Address, text: $ipAddress)
                    .font(.system(.body, design: .monospaced))
                TextField(L10n.Clients.deviceNameOptional, text: $bindName)
                TextField(L10n.Common.hostnameOptional, text: $hostname)

                if let validationError {
                    Text(validationError)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
            .formStyle(.grouped)

            HStack {
                if existingEntry != nil {
                    Button(L10n.Common.unbind, role: .destructive) {
                        isConfirmingUnbind = true
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isSavingClientAction)
                }

                Spacer()
                Button(L10n.Common.cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                SaveActionButton(
                    title: existingEntry == nil ? L10n.Clients.addBinding : L10n.Common.saveChanges,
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
        .confirmationDialog(L10n.Clients.removeStaticIpBinding, isPresented: $isConfirmingUnbind, titleVisibility: .visible) {
            Button(L10n.Common.unbind, role: .destructive) {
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
            Button(L10n.Common.cancel, role: .cancel) {}
        } message: {
            Text(L10n.Clients.removesStaticIpBindingRule(client.displayName, client.normalizedMAC))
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
            Text(L10n.Clients.vpnPolicyAssignment(client.displayName))
                .font(.title3.bold())

            Text(L10n.verbatim("MAC：\(client.normalizedMAC)"))
                .font(.callout)
                .monospaced()
                .foregroundStyle(.secondary)

            if viewModel.vpnTunnelConfig.tunnels.isEmpty {
                ContentUnavailableView(
                    L10n.Clients.noDeviceBasedVpnPolicies,
                    systemImage: "lock.shield",
                    description: Text(L10n.Clients.createTunnelRuleTypeMac)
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
                                    Text(tunnel.name.isEmpty ? L10n.Common.tunnel(tunnel.tunnelID.stringValue) : tunnel.name)
                                        .font(.body.weight(.medium))
                                    Text(L10n.Clients.matchModeEgress(tunnel.fromModeLabel, tunnel.via?.via ?? "--"))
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
                Button(L10n.Common.cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                SaveActionButton(
                    title: L10n.Clients.applyVpnPolicy,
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
            return L10n.Clients.invalidMacAddressesFound(parsed.invalid.prefix(3).joined(separator: ", "))
        }
        if parsed.exceedsLimit {
            return L10n.Clients.numberMacAddressesCannotExceed(ClientsValidation.maxAccessControlMACCount)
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
            Text(L10n.Common.macAccessControlList)
                .font(.title3.bold())

            Picker(L10n.Clients.controlMode, selection: $selectedMode) {
                ForEach(AccessControlMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)

            HStack {
                Text(L10n.Clients.enterMacAddressesSeparatedNewlines(ClientsValidation.maxAccessControlMACCount, parsed.valid.count))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button(L10n.Clients.importTxtCsv) {
                    isShowingImporter = true
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            if selectedMode == .white, let selfMAC {
                HStack(spacing: 6) {
                    Image(systemName: "info.circle.fill")
                        .foregroundStyle(Color.accentColor)
                    Text(L10n.Clients.whitelistModeDeviceSMac(selfMAC))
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
                Button(L10n.Clients.formatList) {
                    activeTextBinding.wrappedValue = parsed.valid.joined(separator: "\n")
                }
                .buttonStyle(.bordered)

                Spacer()
                Button(L10n.Common.cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                SaveActionButton(
                    title: L10n.Clients.saveList,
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
                    importNotice = L10n.Clients.importedValidMacAddressesIgnored(parsed.valid.count, parsed.invalid.count)
                } else {
                    importNotice = L10n.Clients.unableReadSelectedFile
                }
            case .failure(let error):
                importNotice = L10n.Clients.fileImportFailed(error.localizedDescription)
            }
        }
    }
}
