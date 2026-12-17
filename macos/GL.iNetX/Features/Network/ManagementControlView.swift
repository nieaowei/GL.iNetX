import SwiftUI

struct ManagementControlView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: NetworkF210ViewModel

    // Local Access Draft
    @State private var draftRedirectHTTPS: Bool = false
    @State private var draftHTTPPortText: String = "80"
    @State private var draftHTTPSPortText: String = "443"
    @State private var draftLuCIRedirectHTTPS: Bool = false
    @State private var draftLuCIHTTPPortText: String = "8080"
    @State private var draftLuCIHTTPSPortText: String = "8443"
    @State private var draftSSHEnabled: Bool = true
    @State private var draftSSHPortText: String = "22"
    @State private var draftSessionTimeoutMinutesText: String = "5"
    @State private var localAccessValidationError: String?

    // WAN Access Draft
    @State private var draftWANHTTPS: Bool = false
    @State private var draftWANPING: Bool = false
    @State private var draftWANSSH: Bool = false
    @State private var draftWANWhitelistEnabled: Bool = false
    @State private var draftWANWhitelist: [NetworkWANAccessWhitelistEntry] = []
    @State private var whitelistEditorContext: NetworkWhitelistEditorContext?

    private var reloadTrigger: NetworkReloadTrigger {
        NetworkReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var isTapS2sLocked: Bool {
        viewModel.isTapS2sActive
    }

    private var hasUnsavedLocalAccessChanges: Bool {
        let cfg = viewModel.localAccessConfig
        if draftRedirectHTTPS != cfg.redirectHTTPS
            || draftHTTPPortText.trimmingCharacters(in: .whitespacesAndNewlines) != String(cfg.httpPort)
            || draftHTTPSPortText.trimmingCharacters(in: .whitespacesAndNewlines) != String(cfg.httpsPort)
            || draftSSHEnabled != cfg.sshEnabled
            || draftSSHPortText.trimmingCharacters(in: .whitespacesAndNewlines) != String(cfg.sshPort)
            || draftSessionTimeoutMinutesText.trimmingCharacters(in: .whitespacesAndNewlines) != String(cfg.sessionTimeoutMinutes) {
            return true
        }
        if viewModel.luciStatus.isLuCIInstalled {
            if draftLuCIRedirectHTTPS != cfg.luciRedirectHTTPS
                || draftLuCIHTTPPortText.trimmingCharacters(in: .whitespacesAndNewlines) != String(cfg.luciHTTPPort)
                || draftLuCIHTTPSPortText.trimmingCharacters(in: .whitespacesAndNewlines) != String(cfg.luciHTTPSPort) {
                return true
            }
        }
        return false
    }

    private var hasUnsavedWANAccessChanges: Bool {
        guard !viewModel.isAgentMode else { return false }
        let cfg = viewModel.wanAccessConfig
        return draftWANHTTPS != cfg.enableHTTPS
            || draftWANPING != cfg.enablePING
            || draftWANSSH != cfg.enableSSH
            || draftWANWhitelistEnabled != cfg.enableWhitelist
            || draftWANWhitelist != cfg.whitelist
    }

    private var shouldWarnUnsavedChanges: Bool {
        viewModel.hasLoadedManagement
            && !viewModel.isSavingLocalAccess
            && !viewModel.isSavingWANAccess
            && (hasUnsavedLocalAccessChanges || hasUnsavedWANAccessChanges)
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingManagement && !viewModel.hasLoadedManagement,
            errorMessage: viewModel.hasLoadedManagement ? nil : viewModel.managementErrorMessage,
            retryAction: {
                await viewModel.loadManagementControlData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
            }
        ) {
            PageScrollContainer(maxWidth: .standard) {
                if let status = viewModel.systemStatus, !status.isRouterMode {
                    NetworkWarningBanner(
                        tone: .info,
                        title: L10n.Network.currentlyIn(status.systemModeTitle),
                        message: viewModel.isAgentMode
                            ? L10n.Network.Mgmt.localAdminAccessControlAvailable
                            : L10n.Network.Mgmt.adminAccessControlLetsYou
                    )
                }

                localAccessCard

                if !viewModel.isAgentMode {
                    remoteAccessCard
                }
            }
        }
        .navigationTitle(L10n.Common.adminAccess)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if viewModel.isRefreshingManagement {
                    ProgressView()
                        .controlSize(.small)
                }
                Button {
                    Task {
                        await viewModel.loadManagementControlData(
                            systemInfo: appViewModel.systemInfo,
                            isBackgroundRefresh: viewModel.hasLoadedManagement
                        )
                        syncLocalAccessDraft()
                        syncWANAccessDraft()
                    }
                } label: {
                    Label(L10n.Common.refresh, systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.isLoadingManagement || viewModel.isRefreshingManagement)
            }
        }
        .onAppear {
            if viewModel.hasLoadedManagement {
                syncLocalAccessDraft()
                syncWANAccessDraft()
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            syncLocalAccessDraft()
            syncWANAccessDraft()
            await viewModel.loadManagementControlData(
                systemInfo: appViewModel.systemInfo,
                isBackgroundRefresh: viewModel.hasLoadedManagement
            )
            syncLocalAccessDraft()
            syncWANAccessDraft()
        }
        .onChange(of: viewModel.localAccessConfig) { _, _ in
            syncLocalAccessDraft()
        }
        .onChange(of: viewModel.wanAccessConfig) { _, _ in
            syncWANAccessDraft()
        }
        .onChange(of: shouldWarnUnsavedChanges) { _, dirty in
            appViewModel.setUnsavedChanges(dirty, forPage: L10n.Common.adminAccess)
        }
        .onDisappear {
            appViewModel.setUnsavedChanges(false, forPage: L10n.Common.adminAccess)
        }
        .sheet(item: $whitelistEditorContext) { context in
            NetworkWANWhitelistEditorSheet(context: context) { entry, editingIndex in
                if let editingIndex, draftWANWhitelist.indices.contains(editingIndex) {
                    draftWANWhitelist[editingIndex] = entry
                } else {
                    draftWANWhitelist.append(entry)
                }
            }
        }
    }

    // MARK: - Local Access Card

    private var localAccessCard: some View {
        SectionCardView(
            title: L10n.Network.Mgmt.localAccessAdminPorts,
            systemImage: "key.viewfinder",
            subtitle: L10n.Network.Mgmt.configureWebAdminLuciIf
        ) {
            VStack(alignment: .leading, spacing: 14) {
                Toggle(L10n.Network.Mgmt.forceAdminPanelHttpRedirect, isOn: $draftRedirectHTTPS)

                HStack(spacing: 16) {
                    portInputField(label: L10n.Network.adminHttpPort, text: $draftHTTPPortText)
                    portInputField(label: L10n.Network.adminHttpsPort, text: $draftHTTPSPortText)
                }

                if viewModel.luciStatus.isLuCIInstalled {
                    Divider()
                    Toggle(L10n.Network.Mgmt.forceLuciHttpRedirectHttps, isOn: $draftLuCIRedirectHTTPS)
                    HStack(spacing: 16) {
                        portInputField(label: L10n.Network.luciHttpPort, text: $draftLuCIHTTPPortText)
                        portInputField(label: L10n.Network.luciHttpsPort, text: $draftLuCIHTTPSPortText)
                    }
                } else {
                    Text(L10n.Network.Mgmt.noActiveLuciPackageDetected(viewModel.luciStatus.status))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Divider()

                Toggle(L10n.Network.Mgmt.enableLocalSsh, isOn: $draftSSHEnabled)

                FlowLayout(spacing: 16) {
                    portInputField(label: L10n.Network.Mgmt.sshPort, text: $draftSSHPortText)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(L10n.Network.Mgmt.sessionTimeout1180Min)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        HStack(spacing: 8) {
                            TextField(L10n.Common.minutes, text: $draftSessionTimeoutMinutesText)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(.body, design: .monospaced))
                                .monospacedDigit()
                                .frame(minWidth: 80, maxWidth: 110)
                            Text(L10n.Common.minutes)
                                .foregroundStyle(.secondary)
                            Menu(L10n.Network.preset) {
                                ForEach(NetworkF210Validation.sessionTimeoutPresetsMinutes, id: \.self) { mins in
                                    Button(L10n.Common.min(mins)) {
                                        draftSessionTimeoutMinutesText = String(mins)
                                    }
                                }
                            }
                        }
                    }
                }

                if let localAccessValidationError {
                    Text(localAccessValidationError)
                        .font(.callout)
                        .foregroundStyle(.red)
                }

                HStack {
                    Spacer()
                    SaveActionButton(
                        title: L10n.Network.Mgmt.applyLocalAccessSettings,
                        savingTitle: L10n.Common.applying,
                        isSaving: viewModel.isSavingLocalAccess
                    ) {
                        await submitLocalAccess()
                    }
                }
            }
        }
    }

    private func portInputField(label: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            TextField(L10n.verbatim("1~65535"), text: text)
                .textFieldStyle(.roundedBorder)
                .font(.system(.body, design: .monospaced))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Remote Access (WAN) Card

    private var remoteAccessCard: some View {
        SectionCardView(
            title: L10n.Network.Mgmt.remoteAccessWan,
            systemImage: "globe.badge.chevron.backward",
            subtitle: L10n.Network.Mgmt.controlPingHttpsSshAccess
        ) {
            VStack(alignment: .leading, spacing: 12) {
                Toggle(L10n.Network.Mgmt.allowPingFromWan, isOn: $draftWANPING)
                Toggle(L10n.Network.Mgmt.allowHttpsAdminAccessWan, isOn: $draftWANHTTPS)

                VStack(alignment: .leading, spacing: 4) {
                    Toggle(L10n.Network.Mgmt.allowSshAccessFromWan, isOn: $draftWANSSH)
                        .disabled(!viewModel.localAccessConfig.sshEnabled)
                    if !viewModel.localAccessConfig.sshEnabled {
                        Text(L10n.Network.Mgmt.localSshCurrentlyDisabledEnable)
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }

                Divider()

                Toggle(L10n.Network.Mgmt.enableRemoteAccessIpAllowlist, isOn: $draftWANWhitelistEnabled)

                if draftWANWhitelistEnabled {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(L10n.Network.Mgmt.allowedRemoteIps(draftWANWhitelist.count))
                                .font(.callout.weight(.medium))
                            Spacer()
                            Button {
                                whitelistEditorContext = .create
                            } label: {
                                Label(L10n.Network.Mgmt.addWhitelistIp, systemImage: "plus")
                            }
                            .buttonStyle(.bordered)
                        }

                        if draftWANWhitelist.isEmpty {
                            EmptyInlineStateView(
                                title: L10n.Network.Mgmt.allowlistIsEmpty,
                                systemImage: "checklist",
                                description: L10n.Network.Mgmt.clickTopRightButtonAdd
                            )
                        } else {
                            VStack(spacing: 6) {
                                ForEach(Array(draftWANWhitelist.enumerated()), id: \.offset) { index, entry in
                                    HStack(spacing: 10) {
                                        Text(entry.ipaddr)
                                            .font(.callout.monospaced())
                                        if !entry.name.isEmpty {
                                            Text(L10n.verbatim("(\(entry.name))"))
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        Button(L10n.Common.edit) {
                                            whitelistEditorContext = .edit(index: index, entry: entry)
                                        }
                                        .buttonStyle(.bordered)
                                        Button(role: .destructive) {
                                            draftWANWhitelist.remove(at: index)
                                        } label: {
                                            Image(systemName: "trash")
                                        }
                                        .buttonStyle(.bordered)
                                        .accessibilityLabel(L10n.Network.Mgmt.removeWhitelistEntry)
                                    }
                                    .padding(8)
                                    .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
                                }
                            }
                        }
                    }
                }

                HStack {
                    Spacer()
                    SaveActionButton(
                        title: L10n.Network.Mgmt.applyRemoteAccessSettings,
                        savingTitle: L10n.Common.saving,
                        isSaving: viewModel.isSavingWANAccess
                    ) {
                        let effectiveSSH = viewModel.localAccessConfig.sshEnabled ? draftWANSSH : false
                        let params = NetworkSetWANAccessParams(
                            enableHTTPS: draftWANHTTPS,
                            enablePING: draftWANPING,
                            enableSSH: effectiveSSH,
                            enableWhitelist: draftWANWhitelistEnabled,
                            whitelist: draftWANWhitelist
                        )
                        await viewModel.saveWANAccessConfig(params)
                    }
                }
            }
        }
    }

    // MARK: - Sync & Submit Helpers

    private func syncLocalAccessDraft() {
        let cfg = viewModel.localAccessConfig
        draftRedirectHTTPS = cfg.redirectHTTPS
        draftHTTPPortText = String(cfg.httpPort)
        draftHTTPSPortText = String(cfg.httpsPort)
        draftLuCIRedirectHTTPS = cfg.luciRedirectHTTPS
        draftLuCIHTTPPortText = String(cfg.luciHTTPPort)
        draftLuCIHTTPSPortText = String(cfg.luciHTTPSPort)
        draftSSHEnabled = cfg.sshEnabled
        draftSSHPortText = String(cfg.sshPort)
        draftSessionTimeoutMinutesText = String(cfg.sessionTimeoutMinutes)
        localAccessValidationError = nil
    }

    private func syncWANAccessDraft() {
        let cfg = viewModel.wanAccessConfig
        draftWANHTTPS = cfg.enableHTTPS
        draftWANPING = cfg.enablePING
        draftWANSSH = cfg.enableSSH
        draftWANWhitelistEnabled = cfg.enableWhitelist
        draftWANWhitelist = cfg.whitelist
    }

    private func submitLocalAccess() async {
        localAccessValidationError = nil
        guard let httpPort = Int(draftHTTPPortText.trimmingCharacters(in: .whitespacesAndNewlines)),
              let httpsPort = Int(draftHTTPSPortText.trimmingCharacters(in: .whitespacesAndNewlines)),
              let luciHTTPPort = Int(draftLuCIHTTPPortText.trimmingCharacters(in: .whitespacesAndNewlines)),
              let luciHTTPSPort = Int(draftLuCIHTTPSPortText.trimmingCharacters(in: .whitespacesAndNewlines)),
              let sshPort = Int(draftSSHPortText.trimmingCharacters(in: .whitespacesAndNewlines)),
              let timeoutMinutes = Int(draftSessionTimeoutMinutesText.trimmingCharacters(in: .whitespacesAndNewlines))
        else {
            localAccessValidationError = L10n.Network.Mgmt.allPortsTimeoutsMustValid
            return
        }

        if let error = NetworkF210Validation.validateLocalAccessPorts(
            httpPort: httpPort,
            httpsPort: httpsPort,
            luciHTTPPort: luciHTTPPort,
            luciHTTPSPort: luciHTTPSPort,
            sshPort: sshPort,
            sessionTimeoutMinutes: timeoutMinutes,
            isLuCIInstalled: viewModel.luciStatus.isLuCIInstalled
        ) {
            localAccessValidationError = error
            return
        }

        let params = NetworkLocalAccessSetConfigParams(
            redirectHTTPS: draftRedirectHTTPS,
            httpPort: httpPort,
            httpsPort: httpsPort,
            luciRedirectHTTPS: draftLuCIRedirectHTTPS,
            luciHTTPPort: luciHTTPPort,
            luciHTTPSPort: luciHTTPSPort,
            sshPort: sshPort,
            sessionTimeout: timeoutMinutes * 60,
            sshEnabled: draftSSHEnabled
        )
        await viewModel.saveLocalAccessConfig(params)
    }
}

// MARK: - Whitelist Editor Sheet

private enum NetworkWhitelistEditorContext: Identifiable {
    case create
    case edit(index: Int, entry: NetworkWANAccessWhitelistEntry)

    var id: String {
        switch self {
        case .create: return "create"
        case .edit(let index, _): return "edit-\(index)"
        }
    }
}

private struct NetworkWANWhitelistEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    let context: NetworkWhitelistEditorContext
    let onSave: (NetworkWANAccessWhitelistEntry, Int?) -> Void

    @State private var ipaddr: String
    @State private var name: String
    @State private var validationError: String?

    init(
        context: NetworkWhitelistEditorContext,
        onSave: @escaping (NetworkWANAccessWhitelistEntry, Int?) -> Void
    ) {
        self.context = context
        self.onSave = onSave
        switch context {
        case .create:
            _ipaddr = State(initialValue: "")
            _name = State(initialValue: "")
        case .edit(_, let entry):
            _ipaddr = State(initialValue: entry.ipaddr)
            _name = State(initialValue: entry.name)
        }
    }

    private var editingIndex: Int? {
        if case .edit(let index, _) = context { return index }
        return nil
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(editingIndex == nil ? L10n.Network.Mgmt.addWhitelistIp : L10n.Network.Mgmt.editAllowlistIp)
                    .font(.headline)
                Spacer()
            }
            .padding()

            Divider()

            Form {
                TextField(L10n.Common.ipAddress, text: $ipaddr, prompt: Text(L10n.Network.Mgmt.ipv4OrIpv6))
                    .font(.system(.body, design: .monospaced))

                TextField(L10n.Network.Mgmt.remark, text: $name, prompt: Text(L10n.Network.Mgmt.optionalUpTo64Characters))

                if let validationError {
                    InlineBannerView(tone: .critical, title: "", message: validationError)
                }
            }
            .formStyle(.grouped)

            Divider()

            HStack {
                Spacer()
                Button(L10n.Common.cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)

                Button(L10n.Common.ok) {
                    let trimmedIP = ipaddr.trimmingCharacters(in: .whitespacesAndNewlines)
                    let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    if let error = NetworkF210Validation.validateWANWhitelistEntry(ipaddr: trimmedIP, name: trimmedName) {
                        validationError = error
                        return
                    }
                    onSave(NetworkWANAccessWhitelistEntry(ipaddr: trimmedIP, name: trimmedName), editingIndex)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(minWidth: 440, idealWidth: 460, minHeight: 280, idealHeight: 300)
    }
}
