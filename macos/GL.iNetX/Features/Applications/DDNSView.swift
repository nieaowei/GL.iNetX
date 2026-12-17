import AppKit
import SwiftUI

struct DDNSView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: ApplicationsM3cViewModel

    @State private var enableDDNS: Bool = false
    @State private var agreedTerms: Bool = false
    @State private var showTestSheet: Bool = false
    @State private var showRemoteAccessSheet: Bool = false

    private var reloadTrigger: AppsM3cReloadTrigger {
        AppsM3cReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var effectiveDeviceID: String {
        let fromInfo = appViewModel.systemInfo?.ddns?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !fromInfo.isEmpty {
            return fromInfo
        }
        return viewModel.ddnsConfig.deviceID.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var fullDomain: String {
        effectiveDeviceID.isEmpty ? "" : "\(effectiveDeviceID).glddns.com"
    }

    private var requiresTermsAgreement: Bool {
        // Mirrors WebUI `is2c` check (`firmwareCategory == "2c"` or fallback when enabling DDNS)
        (appViewModel.systemInfo?.firmwareCategory ?? "2c").lowercased() == "2c"
    }

    private var hasUnsavedChanges: Bool {
        enableDDNS != viewModel.ddnsConfig.enableDDNS
    }

    private var shouldWarnUnsavedChanges: Bool {
        viewModel.hasLoadedDDNS && !viewModel.isSavingDDNS && hasUnsavedChanges
    }

    private var applyDisabled: Bool {
        if !hasUnsavedChanges { return true }
        if requiresTermsAgreement && enableDDNS && !agreedTerms { return true }
        return false
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingDDNS && !viewModel.hasLoadedDDNS,
            errorMessage: viewModel.hasLoadedDDNS ? nil : viewModel.ddnsErrorMessage,
            loadingMessage: L10n.Apps.DDNS.loadingDdnsSettings,
            retryAction: {
                await viewModel.loadDDNS()
                syncFormFromConfig()
            }
        ) {
            PageScrollContainer(maxWidth: .standard, spacing: 18) {
                configCard
                if viewModel.ddnsConfig.enableDDNS {
                    statusOverviewCard
                }
                remoteAccessTipCard
            }
        }
        .navigationTitle(L10n.Common.dynamicDns)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                ToolbarRefreshControls(isRefreshing: viewModel.isRefreshingDDNS) {
                    await viewModel.loadDDNS(isBackgroundRefresh: true)
                    syncFormFromConfig()
                }
            }
        }
        .onAppear {
            if viewModel.hasLoadedDDNS {
                syncFormFromConfig()
            }
            viewModel.activateDDNSView()
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            viewModel.activateDDNSView()
            await viewModel.loadDDNS()
            syncFormFromConfig()
        }
        .onChange(of: viewModel.ddnsConfig) { _, _ in
            syncFormFromConfig()
        }
        .onChange(of: shouldWarnUnsavedChanges) { _, dirty in
            appViewModel.setUnsavedChanges(dirty, forPage: L10n.Common.dynamicDns)
        }
        .onDisappear {
            appViewModel.setUnsavedChanges(false, forPage: L10n.Common.dynamicDns)
            viewModel.deactivateDDNSView()
        }
        .sheet(isPresented: $showTestSheet) {
            DDNSTestSheetView(viewModel: viewModel, fullDomain: fullDomain) {
                showTestSheet = false
            }
        }
        .sheet(isPresented: $showRemoteAccessSheet) {
            DDNSRemoteAccessSheetView(
                wanAccess: viewModel.ddnsWANAccess,
                onNavigateToManagementControl: {
                    showRemoteAccessSheet = false
                    appViewModel.requestNavigation(to: .managementControl)
                },
                onClose: {
                    showRemoteAccessSheet = false
                }
            )
        }
    }

    private var configCard: some View {
        let needsTermsApply = requiresTermsAgreement && enableDDNS && !viewModel.ddnsConfig.enableDDNS
        return SectionCardView(
            title: L10n.Apps.DDNS.dynamicDnsGlInetDdns,
            systemImage: "globe.badge.chevron.backward",
            subtitle: L10n.Apps.DDNS.ddnsEnabledYouCanRemotely,
            showsContent: enableDDNS,
            headerAccessory: {
                HStack(spacing: 8) {
                    if viewModel.isSavingDDNS {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Toggle(
                        L10n.Apps.DDNS.enableDdns,
                        isOn: Binding(
                            get: { enableDDNS },
                            set: { newValue in
                                enableDDNS = newValue
                                if !newValue {
                                    if viewModel.ddnsConfig.enableDDNS {
                                        Task {
                                            let saved = await viewModel.saveDDNS(enableDDNS: false)
                                            if !saved {
                                                syncFormFromConfig()
                                            }
                                        }
                                    }
                                } else if !requiresTermsAgreement && !viewModel.ddnsConfig.enableDDNS {
                                    Task {
                                        let saved = await viewModel.saveDDNS(enableDDNS: true)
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
                    .disabled(viewModel.isSavingDDNS)
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    StatusBadgeView(
                        text: viewModel.ddnsConfig.enableDDNS ? L10n.Common.enabled : L10n.Apps.DDNS.pendingConfirmation,
                        tone: viewModel.ddnsConfig.enableDDNS ? .positive : .warning,
                        systemImage: viewModel.ddnsConfig.enableDDNS ? "checkmark.circle.fill" : "clock"
                    )
                    Spacer()
                    if viewModel.ddnsConfig.enableDDNS {
                        Button {
                            showTestSheet = true
                            Task { await viewModel.runDDNSTest() }
                        } label: {
                            Label(L10n.Apps.DDNS.ddnsResolutionTest, systemImage: "network.badge.shield.half.filled")
                        }
                        .buttonStyle(.bordered)
                    }
                }

                if !fullDomain.isEmpty || needsTermsApply {
                    Divider()
                }

                if !fullDomain.isEmpty {
                    HStack(alignment: .center, spacing: 8) {
                        KeyValueRow(label: L10n.Common.ddnsDomain, value: fullDomain, monospaced: true, copyable: true)
                        if let domainURL = URL(string: "https://\(fullDomain)") {
                            Link(destination: domainURL) {
                                Image(systemName: "arrow.up.right.square")
                            }
                            .help(L10n.Apps.DDNS.openInBrowser)
                        }
                    }
                }

                if needsTermsApply {
                    VStack(alignment: .leading, spacing: 6) {
                        Toggle(isOn: $agreedTerms) {
                            Text(L10n.Apps.DDNS.iHaveReadAgreeGl)
                                .font(.callout)
                        }
                        HStack(spacing: 14) {
                            if let termsURL = URL(string: "https://www.gl-inet.com/terms-of-service/") {
                                Link(L10n.Apps.DDNS.termsOfService, destination: termsURL)
                                    .font(.caption)
                            }
                            if let privacyURL = URL(string: "https://www.gl-inet.com/privacy-policy/") {
                                Link(L10n.Apps.DDNS.privacyPolicy, destination: privacyURL)
                                    .font(.caption)
                            }
                        }
                    }
                    .padding(10)
                    .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
                }

                HStack {
                    Button(L10n.Apps.DDNS.viewRemoteAccessSecuritySettings) {
                        Task { await viewModel.refreshDDNSWANAccess() }
                        showRemoteAccessSheet = true
                    }
                    .buttonStyle(.bordered)
                    Spacer()
                    if needsTermsApply {
                        SaveActionButton(
                            title: L10n.Common.apply,
                            savingTitle: L10n.Common.applying,
                            isSaving: viewModel.isSavingDDNS,
                            isDisabled: applyDisabled
                        ) {
                            let saved = await viewModel.saveDDNS(enableDDNS: enableDDNS)
                            if !saved {
                                syncFormFromConfig()
                            }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var statusOverviewCard: some View {
        if let status = viewModel.ddnsStatus {
            SectionCardView(
                title: L10n.Apps.DDNS.lastResolutionCheck,
                systemImage: "checklist",
                subtitle: status.statusDescription
            ) {
                VStack(alignment: .leading, spacing: 10) {
                    StatusBadgeView(
                        text: status.statusTitle,
                        tone: status.status == 0 ? .positive : (status.status == 2 ? .warning : .critical)
                    )

                    if let ipv4 = status.ddns, !ipv4.isEmpty {
                        KeyValueRow(label: L10n.Apps.DDNS.resolveIpv4, value: ipv4, monospaced: true)
                    }
                    if let ipv6 = status.ddnsv6, !ipv6.isEmpty {
                        KeyValueRow(label: L10n.Apps.DDNS.resolveIpv6, value: ipv6, monospaced: true)
                    }

                    let activeInterfaces = status.ips.filter { !$0.ip.isEmpty }
                    if !activeInterfaces.isEmpty {
                        Divider()
                        Text(L10n.Apps.DDNS.interfaceWanIp)
                            .font(.subheadline.weight(.medium))
                        ForEach(activeInterfaces) { iface in
                            KeyValueRow(
                                label: iface.displayInterfaceName,
                                value: iface.ip.joined(separator: ", "),
                                monospaced: true
                            )
                        }
                    }
                }
            }
        }
    }

    private var remoteAccessTipCard: some View {
        SectionCardView(
            title: L10n.Apps.DDNS.remoteAccessSecurityTips,
            systemImage: "lock.shield",
            subtitle: L10n.Apps.DDNS.remoteAccessViaDdnsAlso
        ) {
            VStack(alignment: .leading, spacing: 10) {
                if let wan = viewModel.ddnsWANAccess {
                    KeyValueRow(
                        label: L10n.Apps.DDNS.httpsRemoteManagement,
                        value: wan.enableHTTPS ? L10n.Common.enabled : L10n.Common.disabled
                    )
                    KeyValueRow(
                        label: L10n.Apps.DDNS.sshRemoteManagement,
                        value: wan.enableSSH ? L10n.Common.enabled : L10n.Common.disabled
                    )
                    KeyValueRow(
                        label: L10n.Apps.DDNS.pingResponse,
                        value: wan.enablePING ? L10n.Common.enabled : L10n.Common.disabled
                    )
                } else {
                    Text(L10n.Apps.DDNS.firewallWanAccessStatusUnavailable)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                HStack {
                    Spacer()
                    Button(L10n.Apps.DDNS.goToSecurityAdmin) {
                        appViewModel.requestNavigation(to: .managementControl)
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
    }

    private func syncFormFromConfig() {
        enableDDNS = viewModel.ddnsConfig.enableDDNS
        agreedTerms = viewModel.ddnsConfig.enableDDNS
    }
}

private struct DDNSTestSheetView: View {
    @Bindable var viewModel: ApplicationsM3cViewModel
    let fullDomain: String
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Label(L10n.Apps.DDNS.ddnsResolutionTest, systemImage: "network.badge.shield.half.filled")
                    .font(.headline)
                Spacer()
                if !fullDomain.isEmpty {
                    Text(fullDomain)
                        .font(.caption)
                        .monospaced()
                        .foregroundStyle(.secondary)
                }
            }

            Divider()

            if viewModel.isTestingDDNS {
                VStack(spacing: 12) {
                    ProgressView()
                    Text(L10n.Apps.DDNS.checkingPleaseWait)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 160)
            } else if let result = viewModel.ddnsStatus {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 8) {
                            StatusBadgeView(
                                text: result.statusTitle,
                                tone: result.status == 0 ? .positive : (result.status == 2 ? .warning : .critical)
                            )
                        }
                        Text(result.statusDescription)
                            .font(.callout)
                            .foregroundStyle(.secondary)

                        if result.status != 1 {
                            Divider()
                            if let ipv4 = result.ddns, !ipv4.isEmpty {
                                KeyValueRow(label: L10n.Apps.DDNS.ipv4Resolution, value: ipv4, monospaced: true)
                            }
                            if let ipv6 = result.ddnsv6, !ipv6.isEmpty {
                                KeyValueRow(label: L10n.Apps.DDNS.ipv6Resolution, value: ipv6, monospaced: true)
                            }
                            let nonEmptyIPs = result.ips.filter { !$0.ip.isEmpty }
                            if !nonEmptyIPs.isEmpty {
                                Divider()
                                Text(L10n.Apps.DDNS.interfaceWanIp)
                                    .font(.subheadline.weight(.medium))
                                ForEach(nonEmptyIPs) { entry in
                                    KeyValueRow(
                                        label: entry.displayInterfaceName,
                                        value: entry.ip.joined(separator: ", "),
                                        monospaced: true
                                    )
                                }
                            }
                        }
                    }
                }
            } else {
                Text(L10n.Apps.DDNS.noDnsResolutionTestResults)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 120)
            }

            Divider()

            HStack {
                Button(L10n.Apps.DDNS.retest) {
                    Task { await viewModel.runDDNSTest() }
                }
                .buttonStyle(.bordered)
                .disabled(viewModel.isTestingDDNS)
                Spacer()
                Button(L10n.Common.close, action: onClose)
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(20)
        .frame(minWidth: 480, minHeight: 380)
    }
}

private struct DDNSRemoteAccessSheetView: View {
    let wanAccess: DDNSWANAccessStatus?
    let onNavigateToManagementControl: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(L10n.Apps.DDNS.remoteAccessControlStatus, systemImage: "lock.shield")
                .font(.headline)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(L10n.Apps.DDNS.adminPanelYouCanToggle)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Divider()

                    KeyValueRow(
                        label: L10n.Apps.DDNS.httpsRemoteAccess,
                        value: (wanAccess?.enableHTTPS ?? false) ? L10n.Common.enabled : L10n.Common.disabled
                    )
                    KeyValueRow(
                        label: L10n.Apps.DDNS.sshRemoteAccess,
                        value: (wanAccess?.enableSSH ?? false) ? L10n.Common.enabled : L10n.Common.disabled
                    )
                }
            }

            HStack {
                Button(L10n.Common.close, action: onClose)
                    .buttonStyle(.bordered)
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button(L10n.Apps.DDNS.goToAdminPanel, action: onNavigateToManagementControl)
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(minWidth: 420, minHeight: 240)
    }
}
