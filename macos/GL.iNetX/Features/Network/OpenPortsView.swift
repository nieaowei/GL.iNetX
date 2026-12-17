import SwiftUI

struct OpenPortsView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: NetworkF210ViewModel

    @State private var searchQuery: String = ""
    @State private var editorContext: NetworkOpenPortEditorContext?
    @State private var deletingRule: NetworkFirewallOpenPortRule?
    @State private var isConfirmingDeleteAll: Bool = false

    private var reloadTrigger: NetworkReloadTrigger {
        NetworkReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var isTapS2sLocked: Bool {
        viewModel.isTapS2sActive
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingOpenPorts && !viewModel.hasLoadedOpenPorts,
            errorMessage: viewModel.hasLoadedOpenPorts ? nil : viewModel.openPortsErrorMessage,
            retryAction: {
                await viewModel.loadOpenPortsData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
            }
        ) {
            PageScrollContainer(maxWidth: .wide) {
                if let status = viewModel.systemStatus {
                    if status.isTapS2sActive {
                        NetworkWarningBanner(
                            tone: .warning,
                            title: L10n.Network.tapS2sVpnBridgeMode,
                            message: L10n.Network.OpenPorts.activeTapS2sTunnelExists
                        )
                    } else if !status.isRouterMode {
                        NetworkWarningBanner(
                            tone: .info,
                            title: L10n.Network.currentlyIn(status.systemModeTitle),
                            message: L10n.Network.OpenPorts.routerOpenPortsRemainManageable
                        )
                    }
                }

                openPortsCard
            }
        }
        .navigationTitle(L10n.Common.routerOpenPorts)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if viewModel.isRefreshingOpenPorts {
                    ProgressView()
                        .controlSize(.small)
                }
                Button {
                    editorContext = .create
                } label: {
                    Label(L10n.Network.OpenPorts.addOpenPort, systemImage: "plus")
                }
                .disabled(isTapS2sLocked || viewModel.isSavingOpenPort)

                Button {
                    Task {
                        await viewModel.loadOpenPortsData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
                    }
                } label: {
                    Label(L10n.Common.refresh, systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.isLoadingOpenPorts || viewModel.isRefreshingOpenPorts)
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            await viewModel.loadOpenPortsData(
                systemInfo: appViewModel.systemInfo,
                isBackgroundRefresh: viewModel.hasLoadedOpenPorts
            )
        }
        .sheet(item: $editorContext) { context in
            NetworkOpenPortEditorSheet(
                context: context,
                isLocked: isTapS2sLocked,
                viewModel: viewModel
            )
        }
        .alert(L10n.Network.OpenPorts.deleteOpenPortRule, isPresented: Binding(
            get: { deletingRule != nil },
            set: { if !$0 { deletingRule = nil } }
        )) {
            Button(L10n.Common.cancel, role: .cancel) { deletingRule = nil }
            Button(L10n.Common.delete, role: .destructive) {
                if let rule = deletingRule {
                    deletingRule = nil
                    Task {
                        await viewModel.removeOpenPortRule(id: rule.id, removeAll: false)
                    }
                }
            }
        } message: {
            Text(L10n.Network.OpenPorts.deleteOpenPortRulePort(deletingRule?.displayName ?? "", deletingRule?.destPort ?? ""))
        }
        .alert(L10n.Network.OpenPorts.clearOpenPortRules, isPresented: $isConfirmingDeleteAll) {
            Button(L10n.Common.cancel, role: .cancel) {}
            Button(L10n.Network.clearAll, role: .destructive) {
                Task {
                    await viewModel.removeOpenPortRule(id: nil, removeAll: true)
                }
            }
        } message: {
            Text(L10n.Network.OpenPorts.deleteAllRemovableOpenPort)
        }
    }

    // MARK: - Open Ports Card

    private var openPortsCard: some View {
        let trimmedQuery = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filteredRules: [NetworkFirewallOpenPortRule] = if trimmedQuery.isEmpty {
            viewModel.openPortRules
        } else {
            viewModel.openPortRules.filter { rule in
                rule.displayName.lowercased().contains(trimmedQuery)
                    || rule.destPort.lowercased().contains(trimmedQuery)
                    || rule.proto.lowercased().contains(trimmedQuery)
                    || rule.src.lowercased().contains(trimmedQuery)
            }
        }

        return SectionCardView(
            title: L10n.Common.routerOpenPorts,
            systemImage: "network.badge.shield.half.filled",
            subtitle: L10n.Network.OpenPorts.manageInboundServicePortsOpened
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    if !viewModel.openPortRules.isEmpty {
                        HStack(spacing: 6) {
                            Image(systemName: "magnifyingglass")
                                .foregroundStyle(.secondary)
                            TextField(L10n.Network.OpenPorts.searchRuleNamePortProtocol, text: $searchQuery)
                                .textFieldStyle(.plain)
                            if !searchQuery.isEmpty {
                                Button {
                                    searchQuery = ""
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(L10n.Common.clearSearch)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                    }

                    Text(L10n.Network.OpenPorts.openPortRules(viewModel.openPortRules.count))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                    Spacer()

                    if !viewModel.openPortRules.isEmpty {
                        Button(role: .destructive) {
                            isConfirmingDeleteAll = true
                        } label: {
                            Label(L10n.Common.deleteAll, systemImage: "trash")
                        }
                        .buttonStyle(.bordered)
                        .disabled(isTapS2sLocked || viewModel.isSavingOpenPort)
                    }

                    Button {
                        editorContext = .create
                    } label: {
                        Label(L10n.Network.OpenPorts.addOpenPort, systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isTapS2sLocked || viewModel.isSavingOpenPort)
                }

                Divider()

                if viewModel.openPortRules.isEmpty {
                    EmptyInlineStateView(
                        title: L10n.Network.OpenPorts.noOpenRouterPortRules,
                        systemImage: "network.badge.shield.half.filled",
                        description: L10n.Network.OpenPorts.clickAddOpenPortTop
                    )
                } else if filteredRules.isEmpty {
                    EmptyInlineStateView(
                        title: L10n.Network.OpenPorts.noMatchingOpenPortRules,
                        systemImage: "magnifyingglass",
                        description: L10n.Network.tryAdjustingYourSearchKeywords
                    )
                } else {
                    LazyVStack(spacing: 8) {
                        ForEach(filteredRules) { rule in
                            openPortRow(rule)
                        }
                    }
                }
            }
        }
    }

    private func openPortRow(_ rule: NetworkFirewallOpenPortRule) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                FlowLayout(spacing: 6) {
                    Text(rule.displayName)
                        .font(.headline)
                    if rule.isSystemRule {
                        StatusBadgeView(text: L10n.Network.systemRules, tone: .warning)
                    }
                    StatusBadgeView(text: protocolLabel(rule.proto), tone: .accent)
                    StatusBadgeView(
                        text: rule.enabled ? L10n.Common.enabled : L10n.Common.disabled,
                        tone: rule.enabled ? .positive : .neutral
                    )
                }

                Text(L10n.Network.OpenPorts.zonePortAction(NetworkF210Validation.zoneDisplayTitle(rule.src), rule.destPort, rule.target))
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Toggle(L10n.verbatim(""), isOn: Binding(
                get: { rule.enabled },
                set: { newEnabled in
                    let params = NetworkFirewallSetOpenPortParams(
                        id: rule.id,
                        name: rule.name ?? "",
                        src: rule.src,
                        proto: rule.proto,
                        destPort: rule.destPort,
                        target: rule.target,
                        enabled: newEnabled
                    )
                    Task {
                        await viewModel.setOpenPortRule(params)
                    }
                }
            ))
            .labelsHidden()
            .disabled(isTapS2sLocked || viewModel.isSavingOpenPort)

            Button(L10n.Common.edit) {
                editorContext = .edit(rule)
            }
            .buttonStyle(.bordered)
            .disabled(isTapS2sLocked || viewModel.isSavingOpenPort)

            Button(role: .destructive) {
                deletingRule = rule
            } label: {
                Image(systemName: "trash")
            }
            .buttonStyle(.bordered)
            .accessibilityLabel(L10n.Network.OpenPorts.deleteOpenPortRule)
            .disabled(isTapS2sLocked || viewModel.isSavingOpenPort)
        }
        .padding(10)
        .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
    }

    private func protocolLabel(_ proto: String) -> String {
        switch proto.lowercased() {
        case "tcp udp": return "TCP + UDP"
        case "tcp": return "TCP"
        case "udp": return "UDP"
        default: return proto.uppercased()
        }
    }
}

// MARK: - Open Port Editor Sheet

private enum NetworkOpenPortEditorContext: Identifiable {
    case create
    case edit(NetworkFirewallOpenPortRule)

    var id: String {
        switch self {
        case .create: return "create"
        case .edit(let rule): return "edit-\(rule.id.stringValue)"
        }
    }
}

private struct NetworkOpenPortEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    let context: NetworkOpenPortEditorContext
    let isLocked: Bool
    @Bindable var viewModel: NetworkF210ViewModel

    @State private var name: String
    @State private var proto: String
    @State private var destPort: String
    @State private var enabled: Bool
    @State private var validationError: String?

    init(
        context: NetworkOpenPortEditorContext,
        isLocked: Bool,
        viewModel: NetworkF210ViewModel
    ) {
        self.context = context
        self.isLocked = isLocked
        self.viewModel = viewModel

        switch context {
        case .create:
            _name = State(initialValue: "")
            _proto = State(initialValue: "tcp udp")
            _destPort = State(initialValue: "")
            _enabled = State(initialValue: true)
        case .edit(let rule):
            _name = State(initialValue: rule.name ?? "")
            _proto = State(initialValue: rule.proto.isEmpty ? "tcp udp" : rule.proto)
            _destPort = State(initialValue: rule.destPort)
            _enabled = State(initialValue: rule.enabled)
        }
    }

    private var isEditing: Bool {
        if case .edit = context { return true }
        return false
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(isEditing ? L10n.Network.OpenPorts.editOpenPortRule : L10n.Network.OpenPorts.addOpenPortRule)
                    .font(.headline)
                Spacer()
            }
            .padding()

            Divider()

            Form {
                TextField(L10n.Common.ruleName, text: $name, prompt: Text(L10n.Network.OpenPorts.requiredCannotDmzMax32))
                    .disabled(isLocked)

                Picker(L10n.Common.protocolLabel, selection: $proto) {
                    Text(L10n.verbatim("TCP + UDP")).tag("tcp udp")
                    Text(L10n.verbatim("TCP")).tag("tcp")
                    Text(L10n.verbatim("UDP")).tag("udp")
                }
                .disabled(isLocked)

                TextField(L10n.Network.OpenPorts.openPort, text: $destPort, prompt: Text(L10n.verbatim("1 ~ 65535")))
                    .font(.system(.body, design: .monospaced))
                    .monospacedDigit()
                    .disabled(isLocked)

                Toggle(L10n.Network.enableThisRule, isOn: $enabled)
                    .disabled(isLocked)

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

                SaveActionButton(
                    title: isEditing ? L10n.Common.saveChanges : L10n.Network.OpenPorts.addPort,
                    savingTitle: L10n.Common.submitting,
                    isSaving: viewModel.isSavingOpenPort,
                    isDisabled: isLocked
                ) {
                    await submit()
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(minWidth: 460, idealWidth: 480, minHeight: 340, idealHeight: 360)
    }

    private func submit() async {
        validationError = nil
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPort = destPort.trimmingCharacters(in: .whitespacesAndNewlines)

        if let error = NetworkF210Validation.validateOpenPortDraft(name: trimmedName, destPort: trimmedPort) {
            validationError = error
            return
        }

        let success: Bool
        switch context {
        case .create:
            let params = NetworkFirewallAddOpenPortParams(
                name: trimmedName,
                src: "wan",
                proto: proto,
                destPort: trimmedPort,
                target: "ACCEPT",
                enabled: enabled
            )
            success = await viewModel.addOpenPortRule(params)
        case .edit(let rule):
            let params = NetworkFirewallSetOpenPortParams(
                id: rule.id,
                name: trimmedName,
                src: rule.src.isEmpty ? "wan" : rule.src,
                proto: proto,
                destPort: trimmedPort,
                target: rule.target.isEmpty ? "ACCEPT" : rule.target,
                enabled: enabled
            )
            success = await viewModel.setOpenPortRule(params)
        }

        if success {
            dismiss()
        }
    }
}
