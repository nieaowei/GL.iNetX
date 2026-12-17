import AppKit
import SwiftUI

struct GoodCloudView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: ApplicationsM3cViewModel

    @State private var cloudEnable: Bool = false
    @State private var selectedServerURL: String = "https://cloud.gl-inet.cn"
    @State private var showUnbindConfirm: Bool = false

    private var reloadTrigger: AppsM3cReloadTrigger {
        AppsM3cReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var countryDefaultURL: String {
        GoodCloudConfigResponse.defaultServerURL(forCountryCode: appViewModel.systemInfo?.countryCode)
    }

    private var hasUnsavedChanges: Bool {
        let cfg = viewModel.goodCloudConfig
        if cloudEnable != cfg.cloudEnable {
            return true
        }
        guard cloudEnable else { return false }
        let currentURL = cfg.cloudURL.isEmpty ? countryDefaultURL : cfg.cloudURL
        return selectedServerURL != currentURL
    }

    private var shouldWarnUnsavedChanges: Bool {
        viewModel.hasLoadedGoodCloud && !viewModel.isSavingGoodCloud && hasUnsavedChanges
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingGoodCloud && !viewModel.hasLoadedGoodCloud,
            errorMessage: viewModel.hasLoadedGoodCloud ? nil : viewModel.goodCloudErrorMessage,
            loadingMessage: L10n.Apps.GoodCloud.loadingGoodcloudStatus,
            retryAction: {
                await viewModel.loadGoodCloud()
                syncFormFromConfig()
            }
        ) {
            PageScrollContainer(maxWidth: .standard, spacing: 18) {
                serviceConfigCard
                bindingAndActionCard
                identityCard
                logsCard
            }
        }
        .navigationTitle(L10n.verbatim("GoodCloud"))
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                ToolbarRefreshControls(isRefreshing: viewModel.isRefreshingGoodCloud) {
                    await viewModel.loadGoodCloud(isBackgroundRefresh: true)
                    syncFormFromConfig()
                }
            }
        }
        .onAppear {
            if viewModel.hasLoadedGoodCloud {
                syncFormFromConfig()
            }
            viewModel.activateGoodCloudView()
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            viewModel.activateGoodCloudView()
            await viewModel.loadGoodCloud()
            syncFormFromConfig()
        }
        .onChange(of: viewModel.goodCloudConfig) { _, _ in
            syncFormFromConfig()
        }
        .onChange(of: shouldWarnUnsavedChanges) { _, dirty in
            appViewModel.setUnsavedChanges(dirty, forPage: "GoodCloud")
        }
        .onDisappear {
            appViewModel.setUnsavedChanges(false, forPage: "GoodCloud")
            viewModel.deactivateGoodCloudView()
        }
        .confirmationDialog(
            L10n.Apps.GoodCloud.unbindGoodcloudDevice,
            isPresented: $showUnbindConfirm,
            titleVisibility: .visible
        ) {
            Button(L10n.Common.unbind, role: .destructive) {
                Task { await viewModel.unbindGoodCloud() }
            }
            Button(L10n.Common.cancel, role: .cancel) {}
        } message: {
            let user = viewModel.goodCloudConfig.username ?? L10n.Apps.GoodCloud.currentAccount
            Text(L10n.Apps.GoodCloud.deviceWillUnboundCurrentGoodcloud(user))
        }
    }

    private var serviceConfigCard: some View {
        let cfg = viewModel.goodCloudConfig
        return SectionCardView(
            title: L10n.Apps.GoodCloud.goodcloudSettings,
            systemImage: "cloud",
            subtitle: L10n.Apps.GoodCloud.manageDeviceGroupsMonitorReal,
            showsContent: cloudEnable,
            headerAccessory: {
                HStack(spacing: 8) {
                    if viewModel.isSavingGoodCloud {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Toggle(
                        L10n.Apps.GoodCloud.enableGoodcloud,
                        isOn: Binding(
                            get: { cloudEnable },
                            set: { newValue in
                                cloudEnable = newValue
                                if !newValue && viewModel.goodCloudConfig.cloudEnable {
                                    Task {
                                        let saved = await viewModel.saveGoodCloud(
                                            enabled: false,
                                            serverURL: selectedServerURL,
                                            countryCode: appViewModel.systemInfo?.countryCode
                                        )
                                        if !saved {
                                            syncFormFromConfig()
                                        }
                                    }
                                }
                            }
                        )
                    )
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .disabled(viewModel.isSavingGoodCloud)
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    StatusBadgeView(
                        text: cfg.cloudEnable ? (cfg.isBound ? L10n.Apps.GoodCloud.enabledBound : L10n.Apps.GoodCloud.enabledUnbound) : L10n.Common.disabledV2,
                        tone: cfg.isBound ? .positive : (cfg.cloudEnable ? .accent : .neutral),
                        systemImage: cfg.isBound ? "checkmark.icloud.fill" : "cloud"
                    )
                    if cfg.tokenInvalid {
                        StatusBadgeView(text: L10n.Apps.GoodCloud.tokenExpiredReBindingRequired, tone: .warning)
                    } else if cfg.cloudEnable {
                        StatusBadgeView(text: cfg.tokenStatusDescription, tone: .neutral)
                    }
                    Spacer()
                }

                Divider()

                Picker(L10n.Apps.GoodCloud.dataServer, selection: $selectedServerURL) {
                    ForEach(GoodCloudConfigResponse.serverPresets, id: \.url) { preset in
                        Text(preset.label).tag(preset.url)
                    }
                    if !GoodCloudConfigResponse.serverPresets.contains(where: { $0.url == selectedServerURL }) {
                        Text(L10n.Apps.GoodCloud.custom(selectedServerURL)).tag(selectedServerURL)
                    }
                }
                .pickerStyle(.menu)

                VStack(alignment: .leading, spacing: 6) {
                    KeyValueRow(label: L10n.Apps.GoodCloud.remoteWebAccessRtty, value: cfg.rttyWeb ? L10n.Common.supported : L10n.Common.close)
                    KeyValueRow(label: L10n.Apps.GoodCloud.remoteSshRtty, value: cfg.rttySSH ? L10n.Common.supported : L10n.Common.close)
                }

                HStack {
                    Spacer()
                    SaveActionButton(
                        title: L10n.Common.apply,
                        savingTitle: L10n.Common.applying,
                        isSaving: viewModel.isSavingGoodCloud,
                        isDisabled: !hasUnsavedChanges
                    ) {
                        let saved = await viewModel.saveGoodCloud(
                            enabled: cloudEnable,
                            serverURL: selectedServerURL,
                            countryCode: appViewModel.systemInfo?.countryCode
                        )
                        if !saved {
                            syncFormFromConfig()
                        }
                    }
                }
            }
        }
    }

    private var bindingAndActionCard: some View {
        let cfg = viewModel.goodCloudConfig
        return SectionCardView(
            title: L10n.Apps.GoodCloud.accountBindingQuickLinks,
            systemImage: "link.icloud",
            subtitle: cfg.isBound ? L10n.Apps.GoodCloud.deviceBoundGoodcloudAccount : L10n.Apps.GoodCloud.getOneTimeBindingLink
        ) {
            VStack(alignment: .leading, spacing: 12) {
                if cfg.isBound {
                    if let username = cfg.username, !username.isEmpty {
                        KeyValueRow(label: L10n.Apps.GoodCloud.boundAccount, value: username)
                    }
                    if let email = cfg.email, !email.isEmpty {
                        KeyValueRow(label: L10n.Apps.GoodCloud.securityEmail, value: email)
                    }
                    if !cfg.bindtype.isEmpty {
                        KeyValueRow(label: L10n.Apps.GoodCloud.bindingMethod, value: cfg.bindtype)
                    }
                    if let bindTime = cfg.formattedBindTime {
                        KeyValueRow(label: L10n.Apps.GoodCloud.boundAt, value: bindTime, monospaced: true)
                    }
                } else {
                    Text(L10n.Apps.GoodCloud.deviceNotBoundAnyCloud)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                if let bindErr = viewModel.goodCloudBindError, !bindErr.isEmpty {
                    Text(bindErr)
                        .font(.callout)
                        .foregroundStyle(.red)
                }

                if let bindURL = viewModel.goodCloudBindURL?.resolvedServiceURL {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(L10n.Apps.GoodCloud.bindingAccessLink)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                        HStack(spacing: 8) {
                            Text(bindURL)
                                .font(.caption)
                                .monospaced()
                                .textSelection(.enabled)
                                .lineLimit(2)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Button(L10n.Apps.copyLink) {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(bindURL, forType: .string)
                                appViewModel.toastManager.showSuccess(L10n.Apps.GoodCloud.goodcloudLinkCopied)
                            }
                            .buttonStyle(.bordered)

                            if let parsedURL = URL(string: bindURL) {
                                Link(L10n.Apps.GoodCloud.goToBind, destination: parsedURL)
                                    .buttonStyle(.borderedProminent)
                            }
                        }
                    }
                    .padding(10)
                    .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
                }

                FlowLayout(spacing: 12, lineSpacing: 8) {
                    Button {
                        Task { await viewModel.fetchGoodCloudBindURL() }
                    } label: {
                        if viewModel.isFetchingGoodCloudBindURL {
                            HStack(spacing: 6) {
                                ProgressView().controlSize(.small)
                                Text(L10n.Apps.GoodCloud.fetching)
                            }
                        } else {
                            Label(L10n.Apps.GoodCloud.getBindingCloudLink, systemImage: "link.badge.plus")
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(viewModel.isFetchingGoodCloudBindURL || !cfg.cloudEnable)

                    if let cloudHome = URL(string: cfg.cloudURL.isEmpty ? countryDefaultURL : cfg.cloudURL) {
                        Link(destination: cloudHome) {
                            Label(L10n.Apps.GoodCloud.openGoodcloudConsole, systemImage: "arrow.up.right.square")
                        }
                        .buttonStyle(.bordered)
                    }

                    if cfg.isBound || cfg.tokenInvalid {
                        Button(role: .destructive) {
                            showUnbindConfirm = true
                        } label: {
                            HStack(spacing: 6) {
                                if viewModel.isUnbindingGoodCloud { ProgressView().controlSize(.small) }
                                Text(viewModel.isUnbindingGoodCloud ? L10n.Apps.GoodCloud.unbinding : L10n.Common.unbind)
                            }
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.isUnbindingGoodCloud)
                    }
                }
            }
        }
    }

    private var identityCard: some View {
        let info = appViewModel.systemInfo
        let deviceID = (info?.ddns?.isEmpty == false ? info?.ddns : nil)
            ?? (viewModel.ddnsConfig.deviceID.isEmpty ? nil : viewModel.ddnsConfig.deviceID)
            ?? "--"
        return SectionCardView(
            title: L10n.Apps.GoodCloud.deviceIdentity,
            systemImage: "cpu",
            subtitle: L10n.Apps.GoodCloud.useFollowingDeviceIdentifiersWhen
        ) {
            VStack(alignment: .leading, spacing: 8) {
                KeyValueRow(label: L10n.Apps.GoodCloud.deviceIdDdns, value: deviceID, monospaced: true)
                KeyValueRow(label: L10n.Apps.GoodCloud.deviceMac, value: info?.mac ?? "--", monospaced: true)
                KeyValueRow(label: L10n.Apps.GoodCloud.serialNumberSN, value: info?.sn ?? "--", monospaced: true)
                if !viewModel.goodCloudConfig.cloudURL.isEmpty {
                    KeyValueRow(label: L10n.Apps.GoodCloud.currentCloudAddress, value: viewModel.goodCloudConfig.cloudURL, monospaced: true)
                }
            }
        }
    }

    private var logsCard: some View {
        let logText = viewModel.goodCloudLogs.prefix(20).map { entry in
            entry.timestamp.isEmpty ? entry.message : "\(entry.timestamp)  \(entry.message)"
        }.joined(separator: "\n")

        return SectionCardView(
            title: L10n.Apps.GoodCloud.goodcloudLogGlCloud,
            systemImage: "doc.text.magnifyingglass",
            subtitle: L10n.Apps.GoodCloud.autoRefreshesRecentCloudConnection,
            headerAccessory: {
                HStack(spacing: 8) {
                    if !viewModel.goodCloudLogs.isEmpty {
                        CopyIconButton(text: logText, help: L10n.Apps.copyLogs, toastManager: appViewModel.toastManager)
                    }
                    if viewModel.isLoadingGoodCloudLogs {
                        ProgressView().controlSize(.small)
                    }
                    Button {
                        Task { await viewModel.refreshGoodCloudLogs() }
                    } label: {
                        Label(L10n.Apps.GoodCloud.refreshLogs, systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(viewModel.isLoadingGoodCloudLogs)
                }
            }
        ) {
            if viewModel.goodCloudLogs.isEmpty {
                EmptyInlineStateView(title: L10n.Apps.GoodCloud.noGlCloudRuntimeLogs, systemImage: "doc.text")
            } else {
                let entries = Array(viewModel.goodCloudLogs.prefix(20))
                ScrollView {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(entries) { entry in
                            HStack(alignment: .top, spacing: 8) {
                                if !entry.timestamp.isEmpty {
                                    Text(entry.timestamp)
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                        .frame(width: 140, alignment: .leading)
                                }
                                Text(entry.message)
                                    .font(.caption)
                                    .monospaced()
                                    .textSelection(.enabled)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            if entry.id != entries.last?.id {
                                Divider()
                            }
                        }
                    }
                    .padding(10)
                }
                .frame(maxHeight: 260)
                .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.primary.opacity(0.08), lineWidth: 1)
                )
            }
        }
    }

    private func syncFormFromConfig() {
        cloudEnable = viewModel.goodCloudConfig.cloudEnable
        let currentURL = viewModel.goodCloudConfig.cloudURL.trimmingCharacters(in: .whitespacesAndNewlines)
        selectedServerURL = currentURL.isEmpty ? countryDefaultURL : currentURL
    }
}
