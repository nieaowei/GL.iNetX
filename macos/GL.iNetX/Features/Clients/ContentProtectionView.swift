import SwiftUI

struct ContentProtectionView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: ClientsViewModel

    @State private var draftEnable = false
    @State private var draftCategories: Set<String> = []
    @State private var draftApps: Set<String> = []
    @State private var draftDomainText: String = ""
    @State private var appSearchQuery: String = ""
    @State private var selectedCategoryFilter: String = ""
    @State private var isShowingNetNatAlert = false

    private var reloadTrigger: ClientsReloadTrigger {
        ClientsReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var standaloneCategories: [DPIAppCategory] {
        viewModel.contentProtectionCategories.filter(\.isStandaloneCategory)
    }

    private var populatedCategories: [DPIAppCategory] {
        viewModel.contentProtectionCategories.filter { !$0.isStandaloneCategory }
    }

    private var filteredApps: [(category: String, app: DPIAppItem)] {
        let query = appSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let categoriesToShow = populatedCategories.filter {
            selectedCategoryFilter.isEmpty || $0.categoryName == selectedCategoryFilter
        }
        var result: [(String, DPIAppItem)] = []
        for cat in categoriesToShow {
            for app in cat.apps {
                if query.isEmpty
                    || app.label.lowercased().contains(query)
                    || app.name.lowercased().contains(query) {
                    result.append((cat.displayTitle, app))
                }
            }
        }
        return result
    }

    private var bodyDomainValidation: (entries: [String], error: String?) {
        ClientsValidation.validateContentProtectionDomains(draftDomainText)
    }

    var body: some View {
        let domainCheck = draftEnable ? bodyDomainValidation : (entries: [], error: nil)

        LoadingStateView(
            isLoading: viewModel.isLoadingContentProtection && !viewModel.hasLoadedContentProtection,
            errorMessage: viewModel.hasLoadedContentProtection ? nil : viewModel.contentProtectionErrorMessage,
            retryAction: {
                await viewModel.loadContentProtection(systemInfo: appViewModel.systemInfo)
            }
        ) {
            if !viewModel.isDPIActivated {
                DPIActivationGateCard(
                    service: .contentProtection,
                    appViewModel: appViewModel,
                    viewModel: viewModel
                )
            } else {
                PageScrollContainer(maxWidth: .standard) {
                    if viewModel.systemStatus?.netnatEnabled == true {
                        netNatWarningCard
                    }

                    statsAndMasterCard(hasDomainError: domainCheck.error != nil)
                    if draftEnable {
                        standaloneCategoriesCard
                        appsFilterCard
                        domainListCard(validation: domainCheck)

                        HStack {
                            Spacer()
                            SaveActionButton(
                                title: L10n.Common.apply,
                                isSaving: viewModel.isSavingContentProtection,
                                isDisabled: domainCheck.error != nil
                            ) {
                                if draftEnable && viewModel.systemStatus?.netnatEnabled == true && !viewModel.contentProtectionConfig.enable {
                                    isShowingNetNatAlert = true
                                } else {
                                    await submitSave()
                                }
                            }
                        }
                    }

                    if appViewModel.visibleDestinationSet().contains(.adGuardHome) {
                        InlineBannerView(
                            tone: .info,
                            title: L10n.Clients.Protection.dnsLevelAdTrackerBlocking,
                            message: L10n.Clients.Protection.blockNetworkWideAdsTrackers(SidebarDestination.adGuardHome.breadcrumbPath),
                            actionTitle: L10n.Common.goToAdguardHome
                        ) {
                            appViewModel.requestNavigation(to: .adGuardHome)
                        }
                    }
                }
            }
        }
        .navigationTitle(L10n.Common.contentFiltering)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                ToolbarRefreshControls(isRefreshing: viewModel.isLoadingContentProtection) {
                    await viewModel.loadContentProtection(systemInfo: appViewModel.systemInfo)
                }
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            await viewModel.loadContentProtection(systemInfo: appViewModel.systemInfo)
            syncDraftFromConfig()
        }
        .onChange(of: viewModel.contentProtectionConfig) { _, _ in
            syncDraftFromConfig()
        }
        .alert(L10n.Clients.networkAccelerationNetnatConflict, isPresented: $isShowingNetNatAlert) {
            Button(L10n.Clients.Protection.saveAnyway) {
                Task {
                    await submitSave()
                }
            }
            Button(L10n.Common.cancel, role: .cancel) {}
        } message: {
            Text(L10n.Clients.Protection.networkAccelerationNetnatCurrentlyEnabled)
        }
    }

    private func syncDraftFromConfig() {
        let cfg = viewModel.contentProtectionConfig
        draftEnable = cfg.enable
        draftCategories = Set(cfg.categoryList)
        draftApps = Set(cfg.appList.map(\.name))
        draftDomainText = cfg.domainList.joined(separator: "\n")
    }

    private func submitSave() async {
        _ = await viewModel.saveContentProtection(
            enable: draftEnable,
            categories: draftCategories,
            apps: draftApps,
            domainText: draftDomainText,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var netNatWarningCard: some View {
        SectionCardView(
            title: L10n.Clients.hardwareAccelerationNetnatEnabled,
            systemImage: "exclamationmark.triangle.fill",
            headerAccessory: {
                Button(L10n.Clients.goToNetworkAcceleration) {
                    appViewModel.requestNavigation(to: .natAcceleration)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        ) {
            Text(L10n.Clients.Protection.whenNetnatAccelerationEnabledSome(SidebarDestination.natAcceleration.breadcrumbPath))
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }

    private func statsAndMasterCard(hasDomainError: Bool) -> some View {
        SectionCardView(
            title: L10n.Clients.Protection.contentFilteringOverview,
            systemImage: "hand.raised.shield",
            subtitle: L10n.Clients.Protection.blockMaliciousSiteCategoriesSpecific,
            showsContent: draftEnable,
            headerAccessory: {
                HStack(spacing: 8) {
                    if viewModel.isSavingContentProtection {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Toggle(
                        L10n.Clients.Protection.enableContentFiltering,
                        isOn: Binding(
                            get: { draftEnable },
                            set: { newValue in
                                draftEnable = newValue
                                if !newValue && viewModel.contentProtectionConfig.enable {
                                    Task {
                                        let ok = await viewModel.saveContentProtection(
                                            enable: false,
                                            categories: draftCategories,
                                            apps: draftApps,
                                            domainText: draftDomainText,
                                            systemInfo: appViewModel.systemInfo
                                        )
                                        if !ok {
                                            syncDraftFromConfig()
                                        }
                                    }
                                }
                            }
                        )
                    )
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .disabled(viewModel.isSavingContentProtection)
                }
            }
        ) {
            HStack(spacing: 12) {
                StatusBadgeView(
                    text: L10n.Clients.Protection.blockedTimesToday(viewModel.dpiStats.contentProtectionDay.value),
                    tone: .accent,
                    systemImage: "shield.checkered"
                )
                StatusBadgeView(
                    text: L10n.Clients.Protection.blockedInTotal(viewModel.dpiStats.contentProtectionAll.value),
                    tone: .neutral
                )
                Spacer()
                SaveActionButton(
                    title: L10n.Common.apply,
                    isSaving: viewModel.isSavingContentProtection,
                    isDisabled: hasDomainError
                ) {
                    if draftEnable && viewModel.systemStatus?.netnatEnabled == true && !viewModel.contentProtectionConfig.enable {
                        isShowingNetNatAlert = true
                    } else {
                        await submitSave()
                    }
                }
            }
        }
    }

    private var standaloneCategoriesCard: some View {
        SectionCardView(
            title: L10n.Clients.Protection.dangerousContentFiltering,
            systemImage: "exclamationmark.shield",
            subtitle: L10n.Clients.Protection.automaticallyBlockSelectedHighRisk
        ) {
            let categoriesToShow: [DPIAppCategory] = standaloneCategories.isEmpty
                ? ["adult", "gambling", "malware"].map { DPIAppCategory(categoryName: $0) }
                : standaloneCategories

            VStack(alignment: .leading, spacing: 8) {
                ForEach(categoriesToShow) { category in
                    Toggle(
                        category.displayTitle,
                        isOn: Binding(
                            get: { draftCategories.contains(category.categoryName) },
                            set: { isOn in
                                if isOn {
                                    draftCategories.insert(category.categoryName)
                                } else {
                                    draftCategories.remove(category.categoryName)
                                }
                            }
                        )
                    )
                }
            }
        }
    }

    private var appsFilterCard: some View {
        let populated = populatedCategories
        let apps = filteredApps

        return SectionCardView(
            title: L10n.Clients.Protection.appBlocklistSelected(draftApps.count),
            systemImage: "app.badge.checkmark",
            subtitle: L10n.Clients.Protection.searchAcrossAllAppCategories(populated.count)
        ) {
            VStack(alignment: .leading, spacing: 12) {
                FlowLayout(spacing: 12, lineSpacing: 8) {
                    TextField(L10n.Clients.Protection.searchAppName, text: $appSearchQuery)
                        .textFieldStyle(.roundedBorder)
                        .frame(minWidth: 200, maxWidth: 360)

                    Picker(L10n.Clients.Protection.appCategories, selection: $selectedCategoryFilter) {
                        Text(L10n.Clients.Protection.allCategories).tag("")
                        ForEach(populated) { cat in
                            Text(L10n.verbatim("\(cat.displayTitle) (\(cat.apps.count))")).tag(cat.categoryName)
                        }
                    }
                    .labelsHidden()
                    .frame(minWidth: 160, maxWidth: 240)
                }

                if !draftApps.isEmpty {
                    HStack {
                        Text(L10n.Clients.Protection.selected(draftApps.sorted().prefix(6).joined(separator: L10n.Common.listSeparator), draftApps.count > 6 ? L10n.Clients.Protection.andMore(draftApps.count) : ""))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button(L10n.Clients.Protection.clearSelectedApps) {
                            draftApps.removeAll()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }

                if apps.isEmpty {
                    EmptyInlineStateView(title: L10n.Clients.Protection.noMatchingApps, systemImage: "magnifyingglass")
                } else {
                    LazyVStack(alignment: .leading, spacing: 6) {
                        ForEach(apps.prefix(120), id: \.app.name) { item in
                            Toggle(
                                isOn: Binding(
                                    get: { draftApps.contains(item.app.name) },
                                    set: { isOn in
                                        if isOn {
                                            draftApps.insert(item.app.name)
                                        } else {
                                            draftApps.remove(item.app.name)
                                        }
                                    }
                                )
                            ) {
                                HStack {
                                    Text(item.app.label)
                                    Spacer()
                                    Text(item.category)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .padding(4)

                    if apps.count > 120 {
                        Text(L10n.Clients.Protection.matchedItemsShowingFirst120(apps.count))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private func domainListCard(validation: (entries: [String], error: String?)) -> some View {
        SectionCardView(
            title: L10n.Clients.Protection.customDomainIpCidrBlocklist,
            systemImage: "globe.badge.chevron.backward",
            subtitle: L10n.Clients.Protection.oneRulePerLineComments(ClientsValidation.maxDomainLines)
        ) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(L10n.Clients.Protection.parsedValidRules(validation.entries.count))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button(L10n.Clients.Protection.cleanUpUrlFormat) {
                        draftDomainText = ClientsValidation.cleanDomainLines(draftDomainText)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                TextEditor(text: $draftDomainText)
                    .font(.system(.body, design: .monospaced))
                    .frame(height: 180)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.primary.opacity(0.15), lineWidth: 1)
                    )

                if let error = validation.error {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                } else {
                    Text(L10n.Clients.Protection.examplesExampleCom192168)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}
