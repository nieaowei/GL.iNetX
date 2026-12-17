import AppKit
import SwiftUI

struct TailscaleView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: ApplicationsViewModel

    @State private var form = TailscaleFormState()
    @State private var exitNodeFilter: String = ""

    @State private var showConfirmationAlert: Bool = false
    @State private var confirmationTitle: String = ""
    @State private var confirmationMessage: String = ""
    @State private var pendingActionEnableMasq: Bool = false
    @State private var showLogoutConfirmation: Bool = false

    private var reloadTrigger: AppsReloadTrigger {
        AppsReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var displayedExitNodes: [TailscaleExitNodeItem] {
        form.displayedExitNodes(from: viewModel.tailscaleExitNodes, filter: exitNodeFilter)
    }

    private var selectedNodeIsMullvad: Bool {
        form.manualExitNode && viewModel.tailscaleExitNodes.contains {
            $0.ip == form.selectedExitNodeIP && $0.isMullvad
        }
    }

    private var hasUnsavedChanges: Bool {
        form.hasUnsavedChanges(comparedTo: viewModel.tailscaleConfig)
    }

    private var shouldWarnUnsavedChanges: Bool {
        viewModel.hasLoadedTailscale && !viewModel.isSavingTailscale && hasUnsavedChanges
    }

    private var exitNodeSelectionBinding: Binding<String> {
        Binding(
            get: { form.selectedExitNodeIP },
            set: { newValue in
                form.selectExitNode(newValue, exitNodes: viewModel.tailscaleExitNodes)
            }
        )
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingTailscale && !viewModel.hasLoadedTailscale,
            errorMessage: viewModel.hasLoadedTailscale ? nil : viewModel.tailscaleErrorMessage,
            loadingMessage: L10n.Apps.Tailscale.loadingTailscaleSettings,
            retryAction: {
                await viewModel.loadTailscale()
                syncFormFromConfig()
            }
        ) {
            PageScrollContainer(maxWidth: .standard, spacing: 18) {
                statusCard
                configCard
            }
        }
        .navigationTitle(L10n.verbatim("Tailscale"))
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                ToolbarRefreshControls(isRefreshing: viewModel.isRefreshingTailscale) {
                    await viewModel.loadTailscale(isBackgroundRefresh: true)
                    syncFormFromConfig()
                }
            }
        }
        .onAppear {
            if viewModel.hasLoadedTailscale {
                syncFormFromConfig()
            }
            viewModel.activateTailscaleView()
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            viewModel.activateTailscaleView()
            await viewModel.loadTailscale()
            syncFormFromConfig()
        }
        .onChange(of: viewModel.tailscaleConfig) { _, _ in
            syncFormFromConfig()
        }
        .onChange(of: shouldWarnUnsavedChanges) { _, dirty in
            appViewModel.setUnsavedChanges(dirty, forPage: "Tailscale")
        }
        .onDisappear {
            appViewModel.setUnsavedChanges(false, forPage: "Tailscale")
            viewModel.deactivateTailscaleView()
        }
        .alert(confirmationTitle, isPresented: $showConfirmationAlert) {
            Button(L10n.Common.cancel, role: .cancel) {}
            if pendingActionEnableMasq {
                Button(L10n.Apps.Tailscale.enableIpMasqueradingApply) {
                    form.masq = true
                    Task { await submitSave() }
                }
            }
            Button(L10n.Apps.Tailscale.applyDirectly) {
                Task { await submitSave() }
            }
        } message: {
            Text(confirmationMessage)
        }
        .confirmationDialog(L10n.Apps.Tailscale.signOutOfTailscale, isPresented: $showLogoutConfirmation, titleVisibility: .visible) {
            Button(L10n.Apps.Tailscale.signOut, role: .destructive) {
                Task { await viewModel.logoutTailscale() }
            }
            Button(L10n.Common.cancel, role: .cancel) {}
        } message: {
            Text(L10n.Apps.Tailscale.signingOutWillRevokeDevice)
        }
    }

    private var statusCard: some View {
        let connState = viewModel.tailscaleConfig.enabled
            ? viewModel.tailscaleStatus.connectionState
            : .stopped

        return SectionCardView(
            title: L10n.Apps.Tailscale.tailscaleStatus,
            systemImage: "link.circle",
            subtitle: L10n.Apps.Tailscale.zeroConfigWireguardBasedMesh
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    StatusBadgeView(text: connState.label, tone: connState.tone)
                    Spacer()
                }

                if viewModel.tailscaleConfig.enabled {
                    if let loginName = viewModel.tailscaleStatus.loginName, !loginName.isEmpty {
                        HStack(spacing: 12) {
                            KeyValueRow(label: L10n.Apps.Tailscale.accountLogin, value: loginName)
                            Button(role: .destructive) {
                                showLogoutConfirmation = true
                            } label: {
                                HStack(spacing: 4) {
                                    if viewModel.isLoggingOutTailscale { ProgressView().controlSize(.small) }
                                    Text(viewModel.isLoggingOutTailscale ? L10n.Apps.Tailscale.signingOut : L10n.Apps.Tailscale.signOut)
                                }
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(viewModel.isLoggingOutTailscale)
                        }
                    }

                    if let address = viewModel.tailscaleStatus.addressV4, !address.isEmpty {
                        KeyValueRow(label: "Tailscale IP", value: address, monospaced: true)
                    }

                    if !viewModel.tailscaleStatus.dns.isEmpty {
                        KeyValueRow(
                            label: L10n.Apps.Tailscale.assignedDns,
                            value: viewModel.tailscaleStatus.dns.joined(separator: ", "),
                            monospaced: true
                        )
                    }

                    switch connState {
                    case .needAuth:
                        Divider()
                        VStack(alignment: .leading, spacing: 10) {
                            Text(L10n.Apps.Tailscale.deviceNotLinkedTailscaleAccount)
                                .font(.callout)
                                .foregroundStyle(.secondary)

                            FlowLayout(spacing: 10, lineSpacing: 8) {
                                Button {
                                    Task { await viewModel.fetchTailscaleAuthURL() }
                                } label: {
                                    HStack(spacing: 6) {
                                        if viewModel.isFetchingTailscaleAuthURL { ProgressView().controlSize(.small) }
                                        Label(
                                            viewModel.isFetchingTailscaleAuthURL ? L10n.Apps.Tailscale.fetchingAuthorizationLink : L10n.Apps.Tailscale.getAuthorizationLink,
                                            systemImage: "key.fill"
                                        )
                                    }
                                }
                                .buttonStyle(.borderedProminent)
                                .disabled(viewModel.isFetchingTailscaleAuthURL)

                                if let authURL = viewModel.tailscaleAuthURL, let url = URL(string: authURL) {
                                    Link(L10n.Common.openInBrowser, destination: url)
                                        .buttonStyle(.bordered)
                                    Button(L10n.Apps.copyLink) {
                                        NSPasteboard.general.clearContents()
                                        NSPasteboard.general.setString(authURL, forType: .string)
                                        appViewModel.toastManager.showSuccess(L10n.Apps.Tailscale.authorizationLinkCopied)
                                    }
                                    .buttonStyle(.bordered)
                                }
                            }

                            if let authURL = viewModel.tailscaleAuthURL {
                                Text(authURL)
                                    .font(.caption.monospaced())
                                    .textSelection(.enabled)
                                    .foregroundStyle(.secondary)
                            }
                        }

                    case .needApproval:
                        Divider()
                        HStack {
                            Text(L10n.Apps.Tailscale.deviceSignedButRequiresApproval)
                                .font(.callout)
                                .foregroundStyle(.orange)
                            Spacer()
                            if let adminURL = URL(string: "https://login.tailscale.com/admin/machines") {
                                Link(L10n.Apps.Tailscale.goToTailscaleConsole, destination: adminURL)
                                    .buttonStyle(.bordered)
                            }
                        }

                    case .connected:
                        if (viewModel.tailscaleConfig.lanEnabled || viewModel.tailscaleConfig.wanEnabled),
                           let adminURL = URL(string: "https://login.tailscale.com/admin/machines") {
                            Divider()
                            HStack {
                                Text(L10n.Apps.Tailscale.subnetRoutesAdvertisedIfNot)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Link(L10n.Apps.Tailscale.openConsole, destination: adminURL)
                                    .font(.caption)
                            }
                        }

                    default:
                        EmptyView()
                    }
                }
            }
        }
    }

    private var configCard: some View {
        SectionCardView(
            title: L10n.Apps.Tailscale.tailscaleConfiguration,
            systemImage: "slider.horizontal.3",
            showsContent: form.enabled,
            headerAccessory: {
                HStack(spacing: 8) {
                    if viewModel.isSavingTailscale {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Toggle(
                        L10n.Apps.Tailscale.enableTailscale,
                        isOn: Binding(
                            get: { form.enabled },
                            set: { newValue in
                                form.enabled = newValue
                                if !newValue && viewModel.tailscaleConfig.enabled {
                                    Task {
                                        let ok = await viewModel.saveTailscaleConfig(TailscaleSetConfigParams(enabled: false))
                                        if !ok {
                                            syncFormFromConfig()
                                        }
                                    }
                                }
                            }
                        )
                    )
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .disabled(viewModel.isSavingTailscale)
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 14) {
                if form.enabled {
                    Text(L10n.Apps.Tailscale.exitNode)
                        .font(.subheadline.weight(.semibold))

                    Toggle(L10n.Apps.Tailscale.specifyCustomExitNode, isOn: $form.manualExitNode)
                        .disabled(form.runExitNode)
                        .onChange(of: form.manualExitNode) { _, newValue in
                            if newValue && form.runExitNode {
                                form.runExitNode = false
                            }
                        }

                    if form.manualExitNode {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 8) {
                                TextField(L10n.Apps.Tailscale.searchNodeIpRegion, text: $exitNodeFilter)
                                    .textFieldStyle(.roundedBorder)
                                Button {
                                    Task { await viewModel.refreshTailscaleExitNodes(showSuccessToast: true) }
                                } label: {
                                    HStack(spacing: 4) {
                                        if viewModel.isRefreshingTailscaleNodes { ProgressView().controlSize(.small) }
                                        Label(L10n.Apps.Tailscale.refreshNodes, systemImage: "arrow.clockwise")
                                    }
                                }
                                .buttonStyle(.bordered)
                                .disabled(viewModel.isRefreshingTailscaleNodes)
                            }

                            if displayedExitNodes.isEmpty {
                                Text(exitNodeFilter.isEmpty ? L10n.Apps.Tailscale.noExitNodesAvailableRefresh : L10n.Apps.Tailscale.noExitNodesMatching(exitNodeFilter))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            } else {
                                Picker(L10n.Apps.Tailscale.selectExitNode, selection: exitNodeSelectionBinding) {
                                    Text(L10n.Apps.Tailscale.selectAnExitNode).tag("")
                                    ForEach(displayedExitNodes) { node in
                                        Text(nodeLabel(node)).tag(node.ip)
                                    }
                                }
                                .pickerStyle(.menu)
                            }

                            if viewModel.tailscaleStatus.hasPrivateDNSWarning {
                                Text(L10n.Apps.Tailscale.warningTailscaleCurrentlyPushingOnly(viewModel.tailscaleStatus.dns.joined(separator: ", ")))
                                    .font(.caption)
                                    .foregroundStyle(.orange)
                            }
                        }
                    }

                    Toggle(L10n.Apps.Tailscale.runRouterExitNode, isOn: $form.runExitNode)
                        .disabled(form.manualExitNode)
                        .onChange(of: form.runExitNode) { _, newValue in
                            if newValue && form.manualExitNode {
                                form.manualExitNode = false
                            }
                        }

                    Divider()

                    Text(L10n.Apps.Tailscale.subnetRoutingNat)
                        .font(.subheadline.weight(.semibold))

                    Toggle(L10n.Apps.Tailscale.allowAccessWanSubnetRoutes, isOn: $form.wanEnabled)
                    Toggle(L10n.Apps.Tailscale.allowAccessLanSubnetRoutes, isOn: $form.lanEnabled)
                    Toggle(L10n.Apps.Tailscale.enableIpMasquerading, isOn: $form.masq)

                    if let lanIP = viewModel.tailscaleConfig.lanIP, !lanIP.isEmpty {
                        KeyValueRow(label: L10n.Apps.Tailscale.lanSubnet, value: lanIP, monospaced: true)
                    }
                }

                HStack {
                    Spacer()
                    SaveActionButton(
                        title: L10n.Common.apply,
                        savingTitle: L10n.Common.applying,
                        isSaving: viewModel.isSavingTailscale,
                        isDisabled: !hasUnsavedChanges
                    ) {
                        await handleSaveTapped()
                    }
                }
            }
        }
    }

    private func handleSaveTapped() async {
        if form.enabled && form.manualExitNode {
            let trimmedIP = form.selectedExitNodeIP.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedIP.isEmpty else {
                appViewModel.toastManager.showError(L10n.Apps.Tailscale.selectValidTailscaleExitNode)
                return
            }
            if selectedNodeIsMullvad && !form.masq {
                confirmationTitle = L10n.Apps.Tailscale.ipMasqueradingRecommendation
                confirmationMessage = L10n.Apps.Tailscale.enableIpMasqueradingWhenUsing
                pendingActionEnableMasq = true
                showConfirmationAlert = true
                return
            }
            if !form.lanEnabled && !form.masq {
                confirmationTitle = L10n.Apps.Tailscale.exitNodeRoutingTip
                confirmationMessage = L10n.Apps.Tailscale.usingCustomExitNodeTypically
                pendingActionEnableMasq = true
                showConfirmationAlert = true
                return
            }
        } else if form.enabled && !viewModel.tailscaleConfig.runExitNode && form.runExitNode {
            confirmationTitle = L10n.Apps.Tailscale.confirmAsExitNode
            confirmationMessage = L10n.Apps.Tailscale.enablingRunExitNodeAllows
            pendingActionEnableMasq = false
            showConfirmationAlert = true
            return
        }

        await submitSave()
    }

    private func submitSave() async {
        let params: TailscaleSetConfigParams
        if form.enabled {
            params = TailscaleSetConfigParams(
                enabled: true,
                exitNodeIP: form.manualExitNode ? form.selectedExitNodeIP.trimmingCharacters(in: .whitespacesAndNewlines) : "",
                runExitNode: form.runExitNode,
                wanEnabled: form.wanEnabled,
                lanEnabled: form.lanEnabled,
                masq: form.masq
            )
        } else {
            params = TailscaleSetConfigParams(enabled: false)
        }
        await viewModel.saveTailscaleConfig(params)
    }

    private func nodeLabel(_ node: TailscaleExitNodeItem) -> String {
        var parts = [node.ip]
        if let location = node.location, !location.isEmpty {
            parts.append(location)
        }
        if let provider = node.provider, !provider.isEmpty {
            parts.append("[\(provider)]")
        }
        return parts.joined(separator: " · ")
    }

    private func syncFormFromConfig() {
        form.sync(from: viewModel.tailscaleConfig)
    }
}
