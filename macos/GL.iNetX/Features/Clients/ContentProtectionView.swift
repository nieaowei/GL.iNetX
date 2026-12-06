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
                                title: "应用",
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
                            title: "DNS 层广告与追踪器过滤",
                            message: "如需在 DNS 解析层拦截全网广告与追踪器，可前往「\(SidebarDestination.adGuardHome.breadcrumbPath)」启用 AdGuard Home。",
                            actionTitle: "前往 AdGuard Home"
                        ) {
                            appViewModel.requestNavigation(to: .adGuardHome)
                        }
                    }
                }
            }
        }
        .navigationTitle("内容过滤")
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
        .alert("网络加速 (NetNat) 冲突提示", isPresented: $isShowingNetNatAlert) {
            Button("仍然保存") {
                Task {
                    await submitSave()
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("路由器当前开启了网络加速 (NetNat)，部分加速转发流量可能会绕过内容过滤检测。是否继续保存？")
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
            title: "硬件加速 (NetNat) 已启用",
            systemImage: "exclamationmark.triangle.fill",
            headerAccessory: {
                Button("前往网络加速") {
                    appViewModel.requestNavigation(to: .natAcceleration)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        ) {
            Text("开启 NetNat 加速时，部分流量可能绕过 DPI 内容过滤规则；建议在「\(SidebarDestination.natAcceleration.breadcrumbPath)」中关闭以获得完整过滤效果。")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }

    private func statsAndMasterCard(hasDomainError: Bool) -> some View {
        SectionCardView(
            title: "内容过滤总览",
            systemImage: "hand.raised.shield",
            subtitle: "按危险网站分类、特定应用及自定义域名/IP 黑名单进行拦截",
            showsContent: draftEnable,
            headerAccessory: {
                HStack(spacing: 8) {
                    if viewModel.isSavingContentProtection {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Toggle(
                        "启用内容过滤",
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
                    text: "今日已拦截 \(viewModel.dpiStats.contentProtectionDay.value) 次",
                    tone: .accent,
                    systemImage: "shield.checkered"
                )
                StatusBadgeView(
                    text: "累计已拦截 \(viewModel.dpiStats.contentProtectionAll.value) 次",
                    tone: .neutral
                )
                Spacer()
                SaveActionButton(
                    title: "应用",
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
            title: "危险内容分类拦截",
            systemImage: "exclamationmark.shield",
            subtitle: "自动拦截所选高风险网站分类"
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
            title: "应用拦截列表 (已选 \(draftApps.count) 个)",
            systemImage: "app.badge.checkmark",
            subtitle: "支持全部 \(populated.count) 个应用分类检索"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                FlowLayout(spacing: 12, lineSpacing: 8) {
                    TextField("搜索应用名称...", text: $appSearchQuery)
                        .textFieldStyle(.roundedBorder)
                        .frame(minWidth: 200, maxWidth: 360)

                    Picker("应用分类", selection: $selectedCategoryFilter) {
                        Text("全部分类").tag("")
                        ForEach(populated) { cat in
                            Text("\(cat.displayTitle) (\(cat.apps.count))").tag(cat.categoryName)
                        }
                    }
                    .labelsHidden()
                    .frame(minWidth: 160, maxWidth: 240)
                }

                if !draftApps.isEmpty {
                    HStack {
                        Text("已勾选：\(draftApps.sorted().prefix(6).joined(separator: "、"))\(draftApps.count > 6 ? " 等 \(draftApps.count) 项" : "")")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("清空已选应用") {
                            draftApps.removeAll()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }

                if apps.isEmpty {
                    EmptyInlineStateView(title: "没有匹配的应用", systemImage: "magnifyingglass")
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
                        Text("当前匹配 \(apps.count) 项，已显示前 120 项；请输入关键字或选择分类缩小范围。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private func domainListCard(validation: (entries: [String], error: String?)) -> some View {
        SectionCardView(
            title: "自定义域名 / IP / CIDR 黑名单",
            systemImage: "globe.badge.chevron.backward",
            subtitle: "每行一条规则，支持 # 注释，最多 \(ClientsValidation.maxDomainLines) 行"
        ) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("已解析有效规则：\(validation.entries.count) 条")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("一键清理 URL 格式") {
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
                    Text("示例：example.com、192.168.100.5、10.0.0.0/8、# 注释内容")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}
