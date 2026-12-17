import SwiftUI

struct ParentalControlView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: ClientsViewModel

    @State private var isAddingGroup = false
    @State private var editingGroup: ParentalControlGroup?
    @State private var deletingGroup: ParentalControlGroup?

    private var reloadTrigger: ClientsReloadTrigger {
        ClientsReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var canAddMoreGroups: Bool {
        viewModel.parentalControlConfig.groups.count < ClientsValidation.maxParentalGroups
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingParentalControl && !viewModel.hasLoadedParentalControl,
            errorMessage: viewModel.hasLoadedParentalControl ? nil : viewModel.parentalControlErrorMessage,
            retryAction: {
                await viewModel.loadParentalControl(systemInfo: appViewModel.systemInfo)
            }
        ) {
            PageScrollContainer(maxWidth: .standard) {
                masterControlCard
                groupsSectionCard
            }
        }
        .navigationTitle(L10n.Common.parentalControl)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                ToolbarRefreshControls(isRefreshing: viewModel.isLoadingParentalControl) {
                    await viewModel.loadParentalControl(systemInfo: appViewModel.systemInfo)
                }
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            await viewModel.loadParentalControl(systemInfo: appViewModel.systemInfo)
        }
        .sheet(isPresented: $isAddingGroup) {
            ParentalGroupEditorSheet(
                existingGroup: nil,
                appViewModel: appViewModel,
                viewModel: viewModel
            )
        }
        .sheet(item: $editingGroup) { group in
            ParentalGroupEditorSheet(
                existingGroup: group,
                appViewModel: appViewModel,
                viewModel: viewModel
            )
        }
        .confirmationDialog(
            L10n.Clients.Parental.deleteParentalControlGroup,
            isPresented: Binding(
                get: { deletingGroup != nil },
                set: { if !$0 { deletingGroup = nil } }
            ),
            presenting: deletingGroup
        ) { group in
            Button(L10n.Common.deleteFormatted(group.name), role: .destructive) {
                Task {
                    await viewModel.removeParentalControlGroup(
                        id: group.groupID,
                        systemInfo: appViewModel.systemInfo
                    )
                    deletingGroup = nil
                }
            }
            Button(L10n.Common.cancel, role: .cancel) {
                deletingGroup = nil
            }
        }
    }

    private var masterControlCard: some View {
        let netnatEnabled = viewModel.systemStatus?.netnatEnabled == true
        return SectionCardView(
            title: L10n.Clients.Parental.parentalControlsMasterSwitch,
            systemImage: "figure.2.and.child.holdinghands",
            subtitle: L10n.Clients.Parental.setInternetSchedulesAppBlocking(ClientsValidation.maxParentalGroups),
            showsContent: netnatEnabled,
            headerAccessory: {
                Toggle(
                    L10n.Clients.Parental.enableParentalControl,
                    isOn: Binding(
                        get: { viewModel.parentalControlConfig.enable },
                        set: { newVal in
                            Task {
                                _ = await viewModel.setParentalControlEnabled(
                                    newVal,
                                    systemInfo: appViewModel.systemInfo
                                )
                            }
                        }
                    )
                )
                .labelsHidden()
                .toggleStyle(.switch)
                .disabled(viewModel.isSavingParentalControl || (netnatEnabled && !viewModel.parentalControlConfig.enable))
            }
        ) {
            InlineBannerView(
                tone: .warning,
                title: "",
                message: L10n.Clients.Parental.networkAccelerationNetnatCurrentlyEnabled(SidebarDestination.natAcceleration.breadcrumbPath),
                actionTitle: L10n.Clients.goToNetworkAcceleration
            ) {
                appViewModel.requestNavigation(to: .natAcceleration)
            }
        }
    }

    private var groupsSectionCard: some View {
        SectionCardView(
            title: L10n.Clients.Parental.controlGroups(viewModel.parentalControlConfig.groups.count, ClientsValidation.maxParentalGroups),
            systemImage: "person.3",
            subtitle: L10n.Clients.Parental.eachGroupSupports1Devices(ClientsValidation.maxParentalGroupMACs),
            headerAccessory: {
                Button {
                    isAddingGroup = true
                } label: {
                    Label(L10n.Common.newGroup, systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .disabled(!canAddMoreGroups || viewModel.isSavingParentalControl)
            }
        ) {
            if viewModel.parentalControlConfig.groups.isEmpty {
                EmptyInlineStateView(
                    title: L10n.Clients.Parental.noParentalControlGroupsCreated,
                    systemImage: "person.3",
                    description: L10n.Clients.Parental.clickNewGroupTopRight
                )
            } else {
                let groups = viewModel.parentalControlConfig.groups
                let lastGroupID = groups.last?.id
                VStack(spacing: 10) {
                    ForEach(groups) { group in
                        ParentalControlGroupRow(
                            group: group,
                            isSaving: viewModel.isSavingParentalControl,
                            onToggleEnabled: { newValue in
                                Task {
                                    await viewModel.toggleParentalControlGroupEnabled(
                                        id: group.groupID,
                                        enabled: newValue,
                                        systemInfo: appViewModel.systemInfo
                                    )
                                }
                            },
                            onEdit: { editingGroup = group },
                            onDelete: { deletingGroup = group }
                        )

                        if group.id != lastGroupID {
                            Divider()
                        }
                    }
                }
            }
        }
    }
}

private struct ParentalControlGroupRow: View {
    let group: ParentalControlGroup
    let isSaving: Bool
    let onToggleEnabled: (Bool) -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void
    @State private var isHovered = false

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                FlowLayout(spacing: 8, lineSpacing: 4) {
                    Text(group.name)
                        .font(.headline)
                    StatusBadgeView(
                        text: group.enabled ? L10n.Common.enabled : L10n.Common.stopped,
                        tone: group.enabled ? .positive : .neutral
                    )
                    if group.schedulesEnabled {
                        StatusBadgeView(
                            text: group.scheduleMode.title,
                            tone: .accent,
                            systemImage: "moon.stars"
                        )
                    }
                }

                Text(
                    L10n.Clients.Parental.devicesBlockedCategoriesBlockedApps(group.macs.count, group.category.count, group.apps.count, group.blacklist.count)
                )
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(.secondary)

                if !group.macs.isEmpty {
                    Text(L10n.Clients.Parental.deviceMac(group.macs.prefix(4).joined(separator: ", "), group.macs.count > 4 ? L10n.Clients.Parental.etc : ""))
                        .font(.caption)
                        .monospaced()
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            HStack(spacing: 8) {
                Toggle(
                    L10n.Common.enable,
                    isOn: Binding(
                        get: { group.enabled },
                        set: { onToggleEnabled($0) }
                    )
                )
                .labelsHidden()
                .toggleStyle(.switch)
                .disabled(isSaving)

                Button(L10n.Common.edit, action: onEdit)
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                Button(L10n.Common.delete, role: .destructive, action: onDelete)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(isSaving)
            }
        }
        .padding(8)
        .background(
            isHovered ? Color.primary.opacity(0.035) : Color.clear,
            in: RoundedRectangle(cornerRadius: 8)
        )
        .onHover { hovering in
            if isHovered != hovering {
                isHovered = hovering
            }
        }
        .contextMenu {
            Button(L10n.Clients.Parental.editGroup, action: onEdit)
            Button(L10n.Common.deleteGroup, role: .destructive, action: onDelete)
        }
    }
}

struct ParentalGroupEditorSheet: View {
    let existingGroup: ParentalControlGroup?
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: ClientsViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var draft: ClientsViewModel.ParentalGroupDraft
    @State private var manualMACInput: String = ""
    @State private var deviceSearchQuery: String = ""
    @State private var appSearchQuery: String = ""

    init(
        existingGroup: ParentalControlGroup?,
        appViewModel: RouterAppViewModel,
        viewModel: ClientsViewModel
    ) {
        self.existingGroup = existingGroup
        self._appViewModel = Bindable(appViewModel)
        self._viewModel = Bindable(viewModel)
        if let existingGroup {
            self._draft = State(initialValue: ClientsViewModel.ParentalGroupDraft(from: existingGroup))
        } else {
            self._draft = State(initialValue: ClientsViewModel.ParentalGroupDraft())
        }
    }

    private var nameError: String? {
        ClientsValidation.validateParentalGroupName(draft.name)
    }

    private var macCountError: String? {
        let count = draft.selectedMACs.count
        if count < ClientsValidation.minParentalGroupMACs || count > ClientsValidation.maxParentalGroupMACs {
            return L10n.Clients.Parental.select1128DevicesCurrently(count)
        }
        return nil
    }

    private var blacklistError: String? {
        ClientsValidation.validateParentalBlacklist(draft.blacklistText).error
    }

    private var scheduleError: String? {
        ClientsValidation.validateParentalSchedules(
            schedulesEnabled: draft.schedulesEnabled,
            schedules: draft.resolvedSchedules()
        )
    }

    private var standaloneCategories: [DPIAppCategory] {
        let items = viewModel.parentalAppCategories.filter(\.isStandaloneCategory)
        if items.isEmpty {
            return ["gambling", "malicious_content", "sexual_content"].map { DPIAppCategory(categoryName: $0) }
        }
        return items
    }

    private var populatedCategories: [DPIAppCategory] {
        viewModel.parentalAppCategories.filter { !$0.isStandaloneCategory }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(existingGroup == nil ? L10n.Clients.Parental.newParentalControlGroup : L10n.Clients.Parental.editParentalControlGroup)
                .font(.title3.bold())

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    basicInfoSection
                    devicesSection
                    categoriesAndAppsSection
                    blacklistSection
                    scheduleSection
                }
                .padding(4)
            }
            .frame(minHeight: 420)

            HStack {
                Spacer()
                Button(L10n.Common.cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                SaveActionButton(
                    title: existingGroup == nil ? L10n.Clients.Parental.createGroup : L10n.Common.saveChanges,
                    isSaving: viewModel.isSavingParentalControl,
                    isDisabled: nameError != nil || macCountError != nil || blacklistError != nil || scheduleError != nil
                ) {
                    let ok: Bool
                    if let existingGroup {
                        ok = await viewModel.updateParentalControlGroup(
                            id: existingGroup.groupID,
                            draft: draft,
                            systemInfo: appViewModel.systemInfo
                        )
                    } else {
                        ok = await viewModel.addParentalControlGroup(
                            draft,
                            systemInfo: appViewModel.systemInfo
                        )
                    }
                    if ok { dismiss() }
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(minWidth: 620, minHeight: 540)
    }

    private var basicInfoSection: some View {
        SectionCardView(title: L10n.Common.basicInfo, systemImage: "tag") {
            VStack(alignment: .leading, spacing: 8) {
                TextField(L10n.Clients.Parental.groupName164Bytes, text: $draft.name)
                    .textFieldStyle(.roundedBorder)
                if let nameError {
                    Text(nameError)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
                Toggle(L10n.Clients.Parental.enableThisGroup, isOn: $draft.enabled)
            }
        }
    }

    private var devicesSection: some View {
        SectionCardView(
            title: L10n.Clients.Parental.managedDevicesSelected(draft.selectedMACs.count, ClientsValidation.maxParentalGroupMACs),
            systemImage: "laptopcomputer.and.iphone"
        ) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    TextField(L10n.Clients.Parental.addMacAddressManuallyE, text: $manualMACInput)
                        .textFieldStyle(.roundedBorder)
                        .monospaced()
                    Button(L10n.Clients.Parental.addMac) {
                        if let normalized = ClientsValidation.normalizeMAC(manualMACInput) {
                            draft.selectedMACs.insert(normalized)
                            manualMACInput = ""
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(ClientsValidation.normalizeMAC(manualMACInput) == nil)
                }

                if !viewModel.visibleClients.isEmpty {
                    TextField(L10n.Common.filterExistingDeviceNameMac, text: $deviceSearchQuery)
                        .textFieldStyle(.roundedBorder)

                    let dq = deviceSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
                    let matchingClients = dq.isEmpty
                        ? viewModel.visibleClients
                        : viewModel.visibleClients.filter {
                            $0.displayName.localizedCaseInsensitiveContains(dq)
                                || $0.normalizedMAC.localizedCaseInsensitiveContains(dq)
                        }

                    ForEach(matchingClients) { client in
                        Toggle(
                            isOn: Binding(
                                get: { draft.selectedMACs.contains(client.normalizedMAC) },
                                set: { isOn in
                                    if isOn {
                                        draft.selectedMACs.insert(client.normalizedMAC)
                                    } else {
                                        draft.selectedMACs.remove(client.normalizedMAC)
                                    }
                                }
                            )
                        ) {
                            HStack {
                                Text(client.displayName)
                                Spacer()
                                Text(client.normalizedMAC)
                                    .font(.caption)
                                    .monospaced()
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                let extraMACs = draft.selectedMACs.filter { mac in
                    !viewModel.visibleClients.contains(where: { $0.normalizedMAC == mac })
                }.sorted()
                ForEach(extraMACs, id: \.self) { mac in
                    HStack {
                        Text(mac).monospaced().font(.caption)
                        Spacer()
                        Button(L10n.Common.remove) {
                            draft.selectedMACs.remove(mac)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                    }
                }

                if let macCountError {
                    Text(macCountError)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
    }

    private var categoriesAndAppsSection: some View {
        SectionCardView(
            title: L10n.Clients.Parental.contentCategoriesAppBlocking,
            systemImage: "square.grid.2x2"
        ) {
            VStack(alignment: .leading, spacing: 10) {
                Text(L10n.Clients.Parental.sensitiveWebsiteCategories)
                    .font(.subheadline.weight(.medium))
                ForEach(standaloneCategories) { cat in
                    Toggle(
                        cat.displayTitle,
                        isOn: Binding(
                            get: { draft.selectedCategories.contains(cat.categoryName) },
                            set: { isOn in
                                if isOn {
                                    draft.selectedCategories.insert(cat.categoryName)
                                } else {
                                    draft.selectedCategories.remove(cat.categoryName)
                                }
                            }
                        )
                    )
                }

                if !populatedCategories.isEmpty {
                    Divider()
                    HStack {
                        Text(L10n.Clients.Parental.specificAppsSelected(draft.selectedApps.count))
                            .font(.subheadline.weight(.medium))
                        Spacer()
                        TextField(L10n.Clients.searchApps, text: $appSearchQuery)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 180)
                    }

                    let query = appSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                    let matchingApps = populatedCategories.flatMap { cat in
                        cat.apps.filter {
                            query.isEmpty || $0.label.lowercased().contains(query) || $0.name.lowercased().contains(query)
                        }.map { (cat.displayTitle, $0) }
                    }

                    if matchingApps.isEmpty {
                        EmptyInlineStateView(title: L10n.Clients.noMatchingAppsFound, systemImage: "magnifyingglass")
                    } else {
                        LazyVStack(alignment: .leading, spacing: 4) {
                            ForEach(Array(matchingApps.prefix(80)), id: \.1.name) { pair in
                                Toggle(
                                    isOn: Binding(
                                        get: { draft.selectedApps.contains(pair.1.name) },
                                        set: { isOn in
                                            if isOn {
                                                draft.selectedApps.insert(pair.1.name)
                                            } else {
                                                draft.selectedApps.remove(pair.1.name)
                                            }
                                        }
                                    )
                                ) {
                                    HStack {
                                        Text(pair.1.label)
                                        Spacer()
                                        Text(pair.0)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                        if matchingApps.count > 80 {
                            Text(L10n.Clients.Parental.matchedItemsShowingFirst80(matchingApps.count))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    private var blacklistSection: some View {
        SectionCardView(
            title: L10n.Clients.Parental.domainProtocolBlocklist,
            systemImage: "list.bullet.rectangle",
            subtitle: L10n.Clients.Parental.onlyDomainsProtoPortKeyword
        ) {
            VStack(alignment: .leading, spacing: 8) {
                TextEditor(text: $draft.blacklistText)
                    .font(.system(.body, design: .monospaced))
                    .frame(height: 110)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.primary.opacity(0.15), lineWidth: 1)
                    )
                if let blacklistError {
                    Text(blacklistError)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
    }

    private var scheduleSection: some View {
        SectionCardView(
            title: L10n.Clients.Parental.bedtimeOfflineSchedule,
            systemImage: "clock.badge.xmark",
            showsContent: draft.schedulesEnabled,
            headerAccessory: {
                Toggle(L10n.Clients.Parental.enableScheduledDisconnect, isOn: $draft.schedulesEnabled)
                    .labelsHidden()
                    .toggleStyle(.switch)
            }
        ) {
            VStack(alignment: .leading, spacing: 10) {
                if draft.schedulesEnabled {
                    Picker(L10n.Clients.Parental.repeatMode, selection: $draft.scheduleMode) {
                        ForEach(ParentalScheduleMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)

                    if draft.scheduleMode == .everyday {
                        scheduleRow(
                            title: L10n.Clients.daily,
                            entry: $draft.everydaySchedule,
                            showToggle: false
                        )
                    } else {
                        ForEach($draft.customSchedules) { $entry in
                            scheduleRow(
                                title: entry.weekTitle,
                                entry: $entry,
                                showToggle: true
                            )
                        }
                    }

                    if let scheduleError {
                        Text(scheduleError)
                            .font(.caption)
                            .foregroundStyle(.red)
                    } else {
                        Text(L10n.Clients.Parental.use24HourHhMm)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private func scheduleRow(
        title: String,
        entry: Binding<ParentalScheduleEntry>,
        showToggle: Bool
    ) -> some View {
        HStack(spacing: 10) {
            if showToggle {
                Toggle(title, isOn: entry.enabled)
                    .frame(width: 80, alignment: .leading)
            } else {
                Text(title)
                    .frame(width: 80, alignment: .leading)
            }

            TextField(L10n.Clients.Parental.startHhMm, text: entry.begin)
                .textFieldStyle(.roundedBorder)
                .monospacedDigit()
                .frame(width: 85)
                .disabled(showToggle && !entry.wrappedValue.enabled)

            Text(L10n.Clients.Parental.to)
                .foregroundStyle(.secondary)

            TextField(L10n.Clients.Parental.endHhMm, text: entry.end)
                .textFieldStyle(.roundedBorder)
                .monospacedDigit()
                .frame(width: 85)
                .disabled(showToggle && !entry.wrappedValue.enabled)

            if entry.wrappedValue.isOvernight {
                StatusBadgeView(text: L10n.Clients.Parental.nextDay, tone: .accent)
            }
            Spacer()
        }
    }
}
