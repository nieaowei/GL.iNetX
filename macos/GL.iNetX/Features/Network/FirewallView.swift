import SwiftUI

struct FirewallView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: NetworkF210ViewModel

    @State private var draftDMZEnabled: Bool = false
    @State private var draftDMZIP: String = ""
    @State private var draftDMZPriority: Bool = true
    @State private var dmzValidationError: String?

    @State private var editorContext: NetworkPortForwardEditorContext?
    @State private var deletingRule: NetworkFirewallPortForwardItem?
    @State private var isConfirmingDeleteAll: Bool = false

    @State private var isReordering: Bool = false
    @State private var draftOrderList: [NetworkFirewallPortForwardItem] = []
    @State private var searchQuery: String = ""

    private var reloadTrigger: NetworkReloadTrigger {
        NetworkReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var isOperationLocked: Bool {
        !viewModel.isRouterMode || viewModel.isTapS2sActive
    }

    private var mergedIPOptions: [(ip: String, label: String)] {
        var seen: Set<String> = []
        var result: [(ip: String, label: String)] = []
        for entry in viewModel.arpEntries where !entry.ip.isEmpty {
            if seen.insert(entry.ip).inserted {
                result.append((entry.ip, entry.displayLabel))
            }
        }
        for client in viewModel.availableClients where !client.ip.isEmpty {
            if seen.insert(client.ip).inserted {
                result.append((client.ip, "\(client.ip) · \(client.displayName) (\(client.normalizedMAC))"))
            }
        }
        return result
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingFirewall && !viewModel.hasLoadedFirewall,
            errorMessage: viewModel.hasLoadedFirewall ? nil : viewModel.firewallErrorMessage,
            retryAction: {
                await viewModel.loadFirewallData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
            }
        ) {
            PageScrollContainer(maxWidth: .wide) {
                NetworkNonRouterModeBanner(
                    systemStatus: viewModel.systemStatus,
                    featureName: L10n.Common.portForwardingDmz
                )

                dmzCard
                portForwardSection
            }
        }
        .navigationTitle(L10n.Common.portForwardingDmz)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if viewModel.isRefreshingFirewall {
                    ProgressView()
                        .controlSize(.small)
                }
                Button {
                    editorContext = .create
                } label: {
                    Label(L10n.Network.Firewall.addPortForwarding, systemImage: "plus")
                }
                .disabled(isOperationLocked || isReordering || viewModel.isSavingPortForward)

                Button {
                    Task {
                        await viewModel.loadFirewallData(systemInfo: appViewModel.systemInfo, isBackgroundRefresh: false)
                    }
                } label: {
                    Label(L10n.Common.refresh, systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.isLoadingFirewall || viewModel.isRefreshingFirewall)
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            syncDMZDraft()
            await viewModel.loadFirewallData(
                systemInfo: appViewModel.systemInfo,
                isBackgroundRefresh: viewModel.hasLoadedFirewall
            )
            syncDMZDraft()
        }
        .onChange(of: viewModel.dmzConfig) { _, _ in
            syncDMZDraft()
        }
        .onChange(of: viewModel.portForwardList) { _, newList in
            if !isReordering {
                draftOrderList = newList
            }
        }
        .sheet(item: $editorContext) { context in
            NetworkPortForwardEditorSheet(
                context: context,
                zones: viewModel.firewallZones,
                ipOptions: mergedIPOptions,
                isLocked: isOperationLocked,
                viewModel: viewModel
            )
        }
        .alert(L10n.Network.Firewall.deletePortForwardingRule, isPresented: Binding(
            get: { deletingRule != nil },
            set: { if !$0 { deletingRule = nil } }
        )) {
            Button(L10n.Common.cancel, role: .cancel) { deletingRule = nil }
            Button(L10n.Common.delete, role: .destructive) {
                if let rule = deletingRule {
                    deletingRule = nil
                    Task {
                        await viewModel.removePortForward(id: rule.id, removeAll: false)
                    }
                }
            }
        } message: {
            Text(L10n.Network.Firewall.deletePortForwardingRuleFormatted(deletingRule?.displayName ?? ""))
        }
        .alert(L10n.Network.Firewall.clearAllPortForwardingRules, isPresented: $isConfirmingDeleteAll) {
            Button(L10n.Common.cancel, role: .cancel) {}
            Button(L10n.Network.clearAll, role: .destructive) {
                Task {
                    await viewModel.removePortForward(id: nil, removeAll: true)
                }
            }
        } message: {
            Text(L10n.Network.Firewall.deleteAllPortForwardingRules(viewModel.portForwardList.count))
        }
    }

    // MARK: - DMZ Card

    private var dmzCard: some View {
        SectionCardView(
            title: L10n.Network.Firewall.dmzHost,
            systemImage: "shield.lefthalf.filled",
            subtitle: L10n.Network.Firewall.exposeSpecifiedLanHostPublic,
            showsContent: draftDMZEnabled,
            headerAccessory: {
                HStack(spacing: 8) {
                    if viewModel.isSavingDMZ {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Toggle(
                        L10n.Network.Firewall.enableDmz,
                        isOn: Binding(
                            get: { draftDMZEnabled },
                            set: { newValue in
                                draftDMZEnabled = newValue
                                if !newValue {
                                    dmzValidationError = nil
                                    if viewModel.dmzConfig.enabled {
                                        Task {
                                            let ok = await viewModel.saveDMZ(
                                                enabled: false,
                                                destIP: draftDMZIP,
                                                priority: draftDMZPriority
                                            )
                                            if !ok {
                                                syncDMZDraft()
                                            }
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
            VStack(alignment: .leading, spacing: 12) {
                if draftDMZEnabled {
                    HStack(spacing: 10) {
                        TextField(L10n.Network.Firewall.dmzHostIpv4AddressE, text: $draftDMZIP)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(.body, design: .monospaced))
                            .disabled(isOperationLocked)

                        if !mergedIPOptions.isEmpty {
                            Menu(L10n.Network.Firewall.selectDeviceIp) {
                                ForEach(mergedIPOptions, id: \.ip) { option in
                                    Button(option.label) {
                                        draftDMZIP = option.ip
                                    }
                                }
                            }
                            .disabled(isOperationLocked)
                        }
                    }

                    Toggle(L10n.Network.Firewall.dmzRulesTakePrecedenceOver, isOn: $draftDMZPriority)
                        .disabled(isOperationLocked)
                    Text(draftDMZPriority
                         ? L10n.Network.Firewall.currentBehaviorMatchDmzForwarding
                         : L10n.Network.Firewall.currentBehaviorMatchPortForwarding)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if let dmzValidationError {
                    InlineBannerView(tone: .critical, title: "", message: dmzValidationError)
                }

                HStack {
                    Spacer()
                    SaveActionButton(
                        title: L10n.Network.Firewall.applyDmzSettings,
                        savingTitle: L10n.Common.saving,
                        isSaving: viewModel.isSavingDMZ,
                        isDisabled: isOperationLocked
                    ) {
                        dmzValidationError = NetworkF210Validation.validateDMZ(
                            enabled: draftDMZEnabled,
                            destIP: draftDMZIP,
                            lanIP: viewModel.lanIP
                        )
                        guard dmzValidationError == nil else { return }
                        await viewModel.saveDMZ(
                            enabled: draftDMZEnabled,
                            destIP: draftDMZIP,
                            priority: draftDMZPriority
                        )
                    }
                }
            }
        }
    }

    // MARK: - Port Forwarding Section

    private var portForwardSection: some View {
        let trimmedQuery = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let baseRules = isReordering ? draftOrderList : viewModel.portForwardList
        let displayedRules: [NetworkFirewallPortForwardItem] = if isReordering || trimmedQuery.isEmpty {
            baseRules
        } else {
            baseRules.filter { rule in
                rule.displayName.lowercased().contains(trimmedQuery)
                    || rule.destIP.lowercased().contains(trimmedQuery)
                    || rule.srcDport.lowercased().contains(trimmedQuery)
                    || rule.destPort.lowercased().contains(trimmedQuery)
                    || rule.proto.lowercased().contains(trimmedQuery)
            }
        }

        return SectionCardView(
            title: L10n.Common.portForwardingRules,
            systemImage: "arrow.triangle.branch",
            subtitle: L10n.Network.Firewall.forwardPortTrafficExternalZones
        ) {
            HStack(spacing: 8) {
                if isReordering {
                    Button(L10n.Network.cancelReordering) {
                        isReordering = false
                        draftOrderList = viewModel.portForwardList
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(viewModel.isSavingPortForward)

                    SaveActionButton(
                        title: L10n.Network.appPriority,
                        savingTitle: L10n.Common.saving,
                        isSaving: viewModel.isSavingPortForward
                    ) {
                        let ids = draftOrderList.map(\.id)
                        if await viewModel.orderPortForwards(idList: ids) {
                            isReordering = false
                        }
                    }
                } else {
                    if viewModel.portForwardList.count > 1 {
                        Button {
                            searchQuery = ""
                            draftOrderList = viewModel.portForwardList
                            isReordering = true
                        } label: {
                            Label(L10n.Network.adjustPriority, systemImage: "arrow.up.arrow.down")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(isOperationLocked || viewModel.isSavingPortForward)
                    }

                    if !viewModel.portForwardList.isEmpty {
                        Button(role: .destructive) {
                            isConfirmingDeleteAll = true
                        } label: {
                            Label(L10n.Common.clear, systemImage: "trash")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(isOperationLocked || viewModel.isSavingPortForward)
                    }
                }
            }
        } content: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    if !isReordering && !viewModel.portForwardList.isEmpty {
                        HStack(spacing: 6) {
                            Image(systemName: "magnifyingglass")
                                .foregroundStyle(.secondary)
                            TextField(L10n.Network.Firewall.searchRuleNamePortInternal, text: $searchQuery)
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

                    Text(L10n.Network.Firewall.rulesTotal(viewModel.portForwardList.count))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()

                    Spacer()
                }

                Divider()

                if viewModel.portForwardList.isEmpty {
                    EmptyInlineStateView(
                        title: L10n.Network.Firewall.noPortForwardingRules,
                        systemImage: "arrow.triangle.branch",
                        description: L10n.Network.Firewall.clickAddPortForwardTop
                    )
                } else if displayedRules.isEmpty {
                    EmptyInlineStateView(
                        title: L10n.Common.noMatchingRulesFound,
                        systemImage: "magnifyingglass",
                        description: L10n.Network.tryAdjustingYourSearchKeywords
                    )
                } else {
                    LazyVStack(spacing: 8) {
                        ForEach(Array(displayedRules.enumerated()), id: \.element.id) { index, rule in
                            portForwardRow(rule: rule, index: index, total: displayedRules.count)
                        }
                    }
                }
            }
        }
    }

    private func portForwardRow(rule: NetworkFirewallPortForwardItem, index: Int, total: Int) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Text(L10n.verbatim("#\(index + 1)"))
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 28, alignment: .leading)

            VStack(alignment: .leading, spacing: 4) {
                FlowLayout(spacing: 6) {
                    Text(rule.displayName)
                        .font(.headline)
                    StatusBadgeView(text: protocolLabel(rule.proto), tone: .accent)
                    StatusBadgeView(
                        text: rule.enabled ? L10n.Common.enabled : L10n.Common.disabled,
                        tone: rule.enabled ? .positive : .neutral
                    )
                }

                Text(L10n.verbatim("\(NetworkF210Validation.zoneDisplayTitle(rule.src)) : \(rule.srcDport)  →  \(NetworkF210Validation.zoneDisplayTitle(rule.dest)) \(rule.destIP):\(rule.destPort)"))
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if isReordering {
                Button {
                    guard index > 0 else { return }
                    draftOrderList.swapAt(index, index - 1)
                } label: {
                    Image(systemName: "arrow.up")
                }
                .buttonStyle(.bordered)
                .accessibilityLabel(L10n.Network.Firewall.moveForwardingRuleUp)
                .disabled(index == 0 || viewModel.isSavingPortForward)

                Button {
                    guard index + 1 < total else { return }
                    draftOrderList.swapAt(index, index + 1)
                } label: {
                    Image(systemName: "arrow.down")
                }
                .buttonStyle(.bordered)
                .accessibilityLabel(L10n.Network.Firewall.moveForwardingRuleDown)
                .disabled(index + 1 >= total || viewModel.isSavingPortForward)
            } else {
                Toggle(L10n.verbatim(""), isOn: Binding(
                    get: { rule.enabled },
                    set: { newEnabled in
                        let params = NetworkFirewallSetPortForwardParams(
                            id: rule.id,
                            name: rule.name ?? "",
                            proto: rule.proto,
                            dest: rule.dest,
                            destIP: rule.destIP,
                            destPort: rule.destPort,
                            src: rule.src,
                            srcDport: rule.srcDport,
                            enabled: newEnabled
                        )
                        Task {
                            await viewModel.setPortForward(params)
                        }
                    }
                ))
                .labelsHidden()
                .disabled(isOperationLocked || viewModel.isSavingPortForward)

                Button(L10n.Common.edit) {
                    editorContext = .edit(rule)
                }
                .buttonStyle(.bordered)
                .disabled(isOperationLocked || viewModel.isSavingPortForward)

                Button(role: .destructive) {
                    deletingRule = rule
                } label: {
                    Image(systemName: "trash")
                }
                .buttonStyle(.bordered)
                .accessibilityLabel(L10n.Network.Firewall.deleteForwardingRule)
                .disabled(isOperationLocked || viewModel.isSavingPortForward)
            }
        }
        .padding(10)
        .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
    }

    private func syncDMZDraft() {
        draftDMZEnabled = viewModel.dmzConfig.enabled
        draftDMZIP = viewModel.dmzConfig.destIP ?? ""
        draftDMZPriority = viewModel.dmzConfig.priority ?? true
        dmzValidationError = nil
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

// MARK: - Port Forward Editor Sheet

private enum NetworkPortForwardEditorContext: Identifiable {
    case create
    case edit(NetworkFirewallPortForwardItem)

    var id: String {
        switch self {
        case .create: return "create"
        case .edit(let item): return "edit-\(item.id.stringValue)"
        }
    }
}

private struct NetworkPortForwardEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    let context: NetworkPortForwardEditorContext
    let zones: NetworkFirewallZoneListResponse
    let ipOptions: [(ip: String, label: String)]
    let isLocked: Bool
    @Bindable var viewModel: NetworkF210ViewModel

    @State private var name: String
    @State private var proto: String
    @State private var srcZone: String
    @State private var srcDport: String
    @State private var destZone: String
    @State private var destIP: String
    @State private var destPort: String
    @State private var enabled: Bool
    @State private var validationError: String?

    init(
        context: NetworkPortForwardEditorContext,
        zones: NetworkFirewallZoneListResponse,
        ipOptions: [(ip: String, label: String)],
        isLocked: Bool,
        viewModel: NetworkF210ViewModel
    ) {
        self.context = context
        self.zones = zones
        self.ipOptions = ipOptions
        self.isLocked = isLocked
        self.viewModel = viewModel

        let defaultExternal = zones.externals.contains("wan") ? "wan" : (zones.externals.first ?? "wan")
        let defaultInternal = zones.internals.contains("lan") ? "lan" : (zones.internals.first ?? "lan")

        switch context {
        case .create:
            _name = State(initialValue: "")
            _proto = State(initialValue: "tcp udp")
            _srcZone = State(initialValue: defaultExternal)
            _srcDport = State(initialValue: "")
            _destZone = State(initialValue: defaultInternal)
            _destIP = State(initialValue: "")
            _destPort = State(initialValue: "")
            _enabled = State(initialValue: true)
        case .edit(let item):
            _name = State(initialValue: item.name ?? "")
            _proto = State(initialValue: item.proto.isEmpty ? "tcp udp" : item.proto)
            _srcZone = State(initialValue: item.src.isEmpty ? defaultExternal : item.src)
            _srcDport = State(initialValue: item.srcDport)
            _destZone = State(initialValue: item.dest.isEmpty ? defaultInternal : item.dest)
            _destIP = State(initialValue: item.destIP)
            _destPort = State(initialValue: item.destPort)
            _enabled = State(initialValue: item.enabled)
        }
    }

    private var externalOptions: [String] {
        var list = zones.externals.isEmpty ? ["wan", "lan", "guest"] : zones.externals
        if !list.contains(srcZone) && !srcZone.isEmpty {
            list.append(srcZone)
        }
        return list
    }

    private var internalOptions: [String] {
        var list = zones.internals.isEmpty ? ["lan", "wan", "guest"] : zones.internals
        if !list.contains(destZone) && !destZone.isEmpty {
            list.append(destZone)
        }
        return list
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(isEditing ? L10n.Network.Firewall.editPortForwardingRule : L10n.Network.Firewall.addPortForwardingRule)
                    .font(.headline)
                Spacer()
            }
            .padding()

            Divider()

            Form {
                Section(L10n.Common.basicInfo) {
                    TextField(L10n.Common.ruleName, text: $name, prompt: Text(L10n.Network.Firewall.optionalCannotDmzUp32))
                        .disabled(isLocked)

                    Picker(L10n.Common.protocolLabel, selection: $proto) {
                        Text(L10n.verbatim("TCP + UDP")).tag("tcp udp")
                        Text(L10n.verbatim("TCP")).tag("tcp")
                        Text(L10n.verbatim("UDP")).tag("udp")
                    }
                    .disabled(isLocked)

                    Toggle(L10n.Network.enableThisRule, isOn: $enabled)
                        .disabled(isLocked)
                }

                Section(L10n.Network.Firewall.externalInbound) {
                    Picker(L10n.Network.Firewall.externalZone, selection: $srcZone) {
                        ForEach(externalOptions, id: \.self) { zone in
                            Text(NetworkF210Validation.zoneDisplayTitle(zone)).tag(zone)
                        }
                    }
                    .disabled(isLocked)

                    TextField(L10n.Network.Firewall.externalPort, text: $srcDport, prompt: Text(L10n.Network.Firewall.eG8080008010))
                        .font(.system(.body, design: .monospaced))
                        .disabled(isLocked)
                }

                Section(L10n.Network.Firewall.internalDestination) {
                    Picker(L10n.Network.Firewall.internalZone, selection: $destZone) {
                        ForEach(internalOptions, id: \.self) { zone in
                            Text(NetworkF210Validation.zoneDisplayTitle(zone)).tag(zone)
                        }
                    }
                    .disabled(isLocked)

                    LabeledContent(L10n.Network.Firewall.internalHostIpv4) {
                        HStack(spacing: 8) {
                            TextField(L10n.verbatim(""), text: $destIP, prompt: Text(L10n.Network.Firewall.eG1921688))
                                .labelsHidden()
                                .font(.system(.body, design: .monospaced))
                                .disabled(isLocked)

                            if !ipOptions.isEmpty {
                                Menu(L10n.Network.Firewall.selectIp) {
                                    ForEach(ipOptions, id: \.ip) { option in
                                        Button(option.label) {
                                            destIP = option.ip
                                        }
                                    }
                                }
                                .disabled(isLocked)
                            }
                        }
                    }

                    TextField(L10n.Network.Firewall.internalPort, text: $destPort, prompt: Text(L10n.Network.Firewall.leaveBlankMatchExternalPort))
                        .font(.system(.body, design: .monospaced))
                        .disabled(isLocked)
                }

                if let validationError {
                    Section {
                        InlineBannerView(tone: .critical, title: "", message: validationError)
                    }
                }
            }
            .formStyle(.grouped)

            Divider()

            HStack {
                Spacer()
                Button(L10n.Common.cancel) {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                SaveActionButton(
                    title: isEditing ? L10n.Common.saveChanges : L10n.Common.addRule,
                    savingTitle: L10n.Common.submitting,
                    isSaving: viewModel.isSavingPortForward,
                    isDisabled: isLocked
                ) {
                    await submit()
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(minWidth: 540, idealWidth: 560, minHeight: 500, idealHeight: 540)
    }

    private var isEditing: Bool {
        if case .edit = context { return true }
        return false
    }

    private func submit() async {
        validationError = nil
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedSrcPort = srcDport.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDestIP = destIP.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedDestPort = destPort.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? trimmedSrcPort
            : destPort.trimmingCharacters(in: .whitespacesAndNewlines)

        if let error = NetworkF210Validation.validatePortForwardDraft(
            name: trimmedName,
            srcZone: srcZone,
            srcDport: trimmedSrcPort,
            destZone: destZone,
            destIP: trimmedDestIP,
            destPort: resolvedDestPort
        ) {
            validationError = error
            return
        }

        let success: Bool
        switch context {
        case .create:
            let params = NetworkFirewallAddPortForwardParams(
                name: trimmedName,
                proto: proto,
                dest: destZone,
                destIP: trimmedDestIP,
                destPort: resolvedDestPort,
                src: srcZone,
                srcDport: trimmedSrcPort,
                enabled: enabled
            )
            success = await viewModel.addPortForward(params)
        case .edit(let existing):
            let params = NetworkFirewallSetPortForwardParams(
                id: existing.id,
                name: trimmedName,
                proto: proto,
                dest: destZone,
                destIP: trimmedDestIP,
                destPort: resolvedDestPort,
                src: srcZone,
                srcDport: trimmedSrcPort,
                enabled: enabled
            )
            success = await viewModel.setPortForward(params)
        }

        if success {
            dismiss()
        }
    }
}
