import SwiftUI

struct ParentalControlView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: ClientsViewModel

    @State private var isAddingGroup = false
    @State private var editingGroup: ParentalControlGroup?
    @State private var deletingGroup: ParentalControlGroup?
    @State private var hoveredGroupID: String?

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
        .navigationTitle("家长控制")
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
            "确认删除家长控制分组？",
            isPresented: Binding(
                get: { deletingGroup != nil },
                set: { if !$0 { deletingGroup = nil } }
            ),
            presenting: deletingGroup
        ) { group in
            Button("删除「\(group.name)」", role: .destructive) {
                Task {
                    await viewModel.removeParentalControlGroup(
                        id: group.groupID,
                        systemInfo: appViewModel.systemInfo
                    )
                    deletingGroup = nil
                }
            }
            Button("取消", role: .cancel) {
                deletingGroup = nil
            }
        }
    }

    private var masterControlCard: some View {
        let netnatEnabled = viewModel.systemStatus?.netnatEnabled == true
        return SectionCardView(
            title: "家长控制总开关",
            systemImage: "figure.2.and.child.holdinghands",
            subtitle: "按设备分组设置上网时段、应用拦截与域名规则（最多 \(ClientsValidation.maxParentalGroups) 个分组）",
            showsContent: netnatEnabled,
            headerAccessory: {
                Toggle(
                    "启用家长控制",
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
                message: "路由器当前启用了网络加速 (NetNat)，无法开启家长控制。请先前往「网络 -> 网络加速」关闭 NetNat。"
            )
        }
    }

    private var groupsSectionCard: some View {
        SectionCardView(
            title: "控制分组列表 (\(viewModel.parentalControlConfig.groups.count)/\(ClientsValidation.maxParentalGroups))",
            systemImage: "person.3",
            subtitle: "每个分组支持 1 ~ \(ClientsValidation.maxParentalGroupMACs) 台设备",
            headerAccessory: {
                Button {
                    isAddingGroup = true
                } label: {
                    Label("新建分组", systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .disabled(!canAddMoreGroups || viewModel.isSavingParentalControl)
            }
        ) {
            if viewModel.parentalControlConfig.groups.isEmpty {
                EmptyInlineStateView(
                    title: "暂未创建任何家长控制分组",
                    systemImage: "person.3",
                    description: "点击右上角「新建分组」开始配置设备上网规则。"
                )
            } else {
                VStack(spacing: 10) {
                    ForEach(viewModel.parentalControlConfig.groups) { group in
                        let isHovered = hoveredGroupID == group.id
                        HStack(alignment: .top, spacing: 12) {
                            VStack(alignment: .leading, spacing: 6) {
                                FlowLayout(spacing: 8, lineSpacing: 4) {
                                    Text(group.name)
                                        .font(.headline)
                                    StatusBadgeView(
                                        text: group.enabled ? "已启用" : "已停用",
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
                                    "设备数：\(group.macs.count) · 拦截分类：\(group.category.count) · 拦截应用：\(group.apps.count) · 黑名单规则：\(group.blacklist.count)"
                                )
                                .font(.caption)
                                .monospacedDigit()
                                .foregroundStyle(.secondary)

                                if !group.macs.isEmpty {
                                    Text("设备 MAC：\(group.macs.prefix(4).joined(separator: ", "))\(group.macs.count > 4 ? " 等" : "")")
                                        .font(.caption)
                                        .monospaced()
                                        .foregroundStyle(.secondary)
                                }
                            }

                            Spacer()

                            HStack(spacing: 8) {
                                Toggle(
                                    "启用",
                                    isOn: Binding(
                                        get: { group.enabled },
                                        set: { newValue in
                                            Task {
                                                await viewModel.toggleParentalControlGroupEnabled(
                                                    id: group.groupID,
                                                    enabled: newValue,
                                                    systemInfo: appViewModel.systemInfo
                                                )
                                            }
                                        }
                                    )
                                )
                                .labelsHidden()
                                .toggleStyle(.switch)
                                .disabled(viewModel.isSavingParentalControl)

                                Button("编辑") {
                                    editingGroup = group
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)

                                Button("删除", role: .destructive) {
                                    deletingGroup = group
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .disabled(viewModel.isSavingParentalControl)
                            }
                        }
                        .padding(8)
                        .background(
                            isHovered ? Color.primary.opacity(0.035) : Color.clear,
                            in: RoundedRectangle(cornerRadius: 8)
                        )
                        .onHover { hovering in
                            hoveredGroupID = hovering ? group.id : (hoveredGroupID == group.id ? nil : hoveredGroupID)
                        }
                        .contextMenu {
                            Button("编辑分组") { editingGroup = group }
                            Button("删除分组", role: .destructive) { deletingGroup = group }
                        }

                        if group.id != viewModel.parentalControlConfig.groups.last?.id {
                            Divider()
                        }
                    }
                }
            }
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
            return "请选择 1 ~ 128 台设备（当前 \(count) 台）。"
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
            Text(existingGroup == nil ? "新建家长控制分组" : "编辑家长控制分组")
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
                Button("取消") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                SaveActionButton(
                    title: existingGroup == nil ? "创建分组" : "保存修改",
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
        SectionCardView(title: "基本信息", systemImage: "tag") {
            VStack(alignment: .leading, spacing: 8) {
                TextField("分组名称（1~64 字节）", text: $draft.name)
                    .textFieldStyle(.roundedBorder)
                if let nameError {
                    Text(nameError)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
                Toggle("启用此分组", isOn: $draft.enabled)
            }
        }
    }

    private var devicesSection: some View {
        SectionCardView(
            title: "受控设备 (已选 \(draft.selectedMACs.count)/\(ClientsValidation.maxParentalGroupMACs))",
            systemImage: "laptopcomputer.and.iphone"
        ) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    TextField("手动添加 MAC 地址 (如 AA:BB:CC:DD:EE:FF)", text: $manualMACInput)
                        .textFieldStyle(.roundedBorder)
                        .monospaced()
                    Button("添加 MAC") {
                        if let normalized = ClientsValidation.normalizeMAC(manualMACInput) {
                            draft.selectedMACs.insert(normalized)
                            manualMACInput = ""
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(ClientsValidation.normalizeMAC(manualMACInput) == nil)
                }

                if !viewModel.visibleClients.isEmpty {
                    TextField("筛选已有设备名称或 MAC...", text: $deviceSearchQuery)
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
                        Button("移除") {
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
            title: "内容分类与特定应用拦截",
            systemImage: "square.grid.2x2"
        ) {
            VStack(alignment: .leading, spacing: 10) {
                Text("敏感网站分类")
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
                        Text("特定应用 (已选 \(draft.selectedApps.count))")
                            .font(.subheadline.weight(.medium))
                        Spacer()
                        TextField("搜索应用...", text: $appSearchQuery)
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
                        EmptyInlineStateView(title: "未找到匹配的应用", systemImage: "magnifyingglass")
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
                            Text("共匹配 \(matchingApps.count) 项，当前展示前 80 项；请输入关键字缩小范围。")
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
            title: "域名与协议黑名单",
            systemImage: "list.bullet.rectangle",
            subtitle: "仅支持域名或 [proto;;port;keyword;;]（禁止填写 IP/CIDR）"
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
            title: "休息/断网时段限制",
            systemImage: "clock.badge.xmark",
            showsContent: draft.schedulesEnabled,
            headerAccessory: {
                Toggle("启用定时断网", isOn: $draft.schedulesEnabled)
                    .labelsHidden()
                    .toggleStyle(.switch)
            }
        ) {
            VStack(alignment: .leading, spacing: 10) {
                if draft.schedulesEnabled {
                    Picker("重复模式", selection: $draft.scheduleMode) {
                        ForEach(ParentalScheduleMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)

                    if draft.scheduleMode == .everyday {
                        scheduleRow(
                            title: "每天",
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
                        Text("使用 24 小时制 HH:mm（例如 22:00 至 07:00，结束时间早于或等于开始时间表示次日）。")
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

            TextField("开始 HH:mm", text: entry.begin)
                .textFieldStyle(.roundedBorder)
                .monospacedDigit()
                .frame(width: 85)
                .disabled(showToggle && !entry.wrappedValue.enabled)

            Text("至")
                .foregroundStyle(.secondary)

            TextField("结束 HH:mm", text: entry.end)
                .textFieldStyle(.roundedBorder)
                .monospacedDigit()
                .frame(width: 85)
                .disabled(showToggle && !entry.wrappedValue.enabled)

            if entry.wrappedValue.isOvernight {
                StatusBadgeView(text: "次日", tone: .accent)
            }
            Spacer()
        }
    }
}
