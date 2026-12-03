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

    private var domainValidation: (entries: [String], error: String?) {
        ClientsValidation.validateContentProtectionDomains(draftDomainText)
    }

    var body: some View {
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
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if viewModel.systemStatus?.netnatEnabled == true {
                            netNatWarningCard
                        }

                        statsAndMasterCard
                        standaloneCategoriesCard
                        appsFilterCard
                        domainListCard
                    }
                    .padding(24)
                }
            }
        }
        .navigationTitle("内容过滤")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    Task {
                        await viewModel.loadContentProtection(systemInfo: appViewModel.systemInfo)
                    }
                } label: {
                    Label("刷新", systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.isLoadingContentProtection)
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
            systemImage: "exclamationmark.triangle.fill"
        ) {
            Text("开启 NetNat 加速时，部分流量可能绕过 DPI 内容过滤规则；建议在「网络 -> 网络加速」中关闭以获得完整过滤效果。")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }

    private var statsAndMasterCard: some View {
        SectionCardView(
            title: "内容过滤总览",
            systemImage: "hand.raised.shield",
            subtitle: "按危险网站分类、特定应用及自定义域名/IP 黑名单进行拦截"
        ) {
            VStack(alignment: .leading, spacing: 12) {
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
                }

                Divider()

                HStack {
                    Toggle("启用内容过滤", isOn: $draftEnable)
                        .toggleStyle(.switch)

                    Spacer()

                    SaveActionButton(
                        title: "应用",
                        isSaving: viewModel.isSavingContentProtection,
                        isDisabled: domainValidation.error != nil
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
        SectionCardView(
            title: "应用拦截列表 (已选 \(draftApps.count) 个)",
            systemImage: "app.badge.checkmark",
            subtitle: "支持全部 \(populatedCategories.count) 个应用分类检索"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    TextField("搜索应用名称...", text: $appSearchQuery)
                        .textFieldStyle(.roundedBorder)

                    Picker("应用分类", selection: $selectedCategoryFilter) {
                        Text("全部分类").tag("")
                        ForEach(populatedCategories) { cat in
                            Text("\(cat.displayTitle) (\(cat.apps.count))").tag(cat.categoryName)
                        }
                    }
                    .frame(width: 220)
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

                if filteredApps.isEmpty {
                    Text("没有匹配的应用。")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 6) {
                            ForEach(Array(filteredApps.prefix(200).enumerated()), id: \.offset) { _, item in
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
                    }
                    .frame(height: 240)

                    if filteredApps.count > 200 {
                        Text("当前匹配 \(filteredApps.count) 项，已显示前 200 项；请输入关键字缩小范围。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private var domainListCard: some View {
        SectionCardView(
            title: "自定义域名 / IP / CIDR 黑名单",
            systemImage: "globe.badge.chevron.backward",
            subtitle: "每行一条规则，支持 # 注释，最多 \(ClientsValidation.maxDomainLines) 行"
        ) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("已解析有效规则：\(domainValidation.entries.count) 条")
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

                if let error = domainValidation.error {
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
