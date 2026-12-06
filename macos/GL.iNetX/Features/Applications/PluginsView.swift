import SwiftUI

struct PluginsView: View {
    private static let repoStatsGridColumns = [
        GridItem(.adaptive(minimum: 180), spacing: 14, alignment: .topLeading)
    ]

    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: ApplicationsM3cViewModel

    @State private var searchInput: String = ""
    @State private var goToPageInput: String = "1"
    @State private var showInfoSheet: Bool = false
    @State private var uninstallCandidate: PluginsPackageItem?
    @State private var forceRemove: Bool = false
    @State private var showSourcesSheet: Bool = false
    @State private var luciLaunchTarget: PluginsLuCILaunchTarget?

    private let alphabetKeys: [String] = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ").map(String.init)

    private var reloadTrigger: AppsM3cReloadTrigger {
        AppsM3cReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var pluginFilterBinding: Binding<PluginsFilterStatus> {
        Binding(
            get: { viewModel.pluginFilterStatus },
            set: { newValue in
                guard viewModel.pluginFilterStatus != newValue else { return }
                viewModel.pluginFilterStatus = newValue
                Task {
                    await viewModel.loadPluginList(resetPage: true)
                    goToPageInput = "\(viewModel.pluginPage)"
                }
            }
        )
    }

    private var totalItemsCount: Int {
        if let searchCount = viewModel.pluginCountSearch {
            return searchCount
        }
        return viewModel.pluginFilterStatus.count(in: viewModel.repoStatus)
    }

    private var totalPages: Int {
        max(1, Int(ceil(Double(totalItemsCount) / Double(max(1, viewModel.pluginLimit)))))
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingPlugins && !viewModel.hasLoadedPlugins,
            errorMessage: viewModel.hasLoadedPlugins ? nil : viewModel.pluginsErrorMessage,
            loadingMessage: "正在加载软件包仓库状态...",
            retryAction: {
                await viewModel.loadPlugins()
            }
        ) {
            PageScrollContainer(maxWidth: .wide, spacing: 18) {
                repoStatusCard
                if !viewModel.installedLuCIApps.isEmpty {
                    installedLuCIAppsCard
                }
                packageBrowserCard
            }
        }
        .navigationTitle("软件包")
        .toolbar {
            if viewModel.hasLoadedPlugins {
                ToolbarItem(placement: .principal) {
                    ToolbarSegmentedPicker(
                        "状态筛选",
                        selection: pluginFilterBinding,
                        data: PluginsFilterStatus.allCases,
                        title: \.title
                    )
                    .disabled(viewModel.repoStatus.isUpdating)
                }
            }

            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    showSourcesSheet = true
                    Task { await viewModel.loadPluginSources() }
                } label: {
                    Label("管理软件源", systemImage: "externaldrive.badge.icloud")
                }
                .disabled(viewModel.repoStatus.isUpdating)

                Button {
                    Task { await viewModel.updateRepository() }
                } label: {
                    Label("刷新软件源", systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.repoStatus.isUpdating || viewModel.isUpdatingRepo)
            }
        }
        .onAppear {
            viewModel.activatePluginsView()
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            viewModel.activatePluginsView()
            await viewModel.loadPlugins()
            searchInput = viewModel.pluginSearchCondition
            goToPageInput = "\(viewModel.pluginPage)"
        }
        .onDisappear {
            viewModel.deactivatePluginsView()
        }
        .onChange(of: viewModel.pluginPage) { _, newPage in
            goToPageInput = "\(newPage)"
        }
        .onChange(of: viewModel.pluginSearchCondition) { _, newSearch in
            searchInput = newSearch
        }
        .sheet(isPresented: $showInfoSheet) {
            PluginsPackageInfoSheet(
                title: viewModel.selectedPackageInfoTitle,
                infoText: viewModel.selectedPackageInfoText,
                package: viewModel.selectedPackageForInfo,
                repoReady: !viewModel.repoStatus.isUpdating,
                isMutating: viewModel.isMutatingPackage,
                onInstall: { pkg in
                    showInfoSheet = false
                    Task { await viewModel.installPackage(name: pkg.name) }
                },
                onUninstall: { pkg in
                    showInfoSheet = false
                    uninstallCandidate = pkg
                    forceRemove = false
                },
                onOpenLuCI: { pkg in
                    showInfoSheet = false
                    luciLaunchTarget = PluginsLuCILaunchTarget(
                        title: pkg.name,
                        subpath: pkg.suggestedLuCISubpath
                    )
                },
                onClose: {
                    showInfoSheet = false
                }
            )
        }
        .sheet(item: $uninstallCandidate) { pkg in
            PluginsUninstallSheet(
                package: pkg,
                forceRemove: $forceRemove,
                isMutating: viewModel.isMutatingPackage,
                onConfirm: {
                    let targetName = pkg.name
                    let force = forceRemove
                    uninstallCandidate = nil
                    Task { await viewModel.removePackage(name: targetName, force: force) }
                },
                onCancel: {
                    uninstallCandidate = nil
                }
            )
        }
        .sheet(isPresented: $showSourcesSheet) {
            PluginsSourcesSheet(
                viewModel: viewModel,
                onClose: {
                    showSourcesSheet = false
                }
            )
        }
        .sheet(item: $luciLaunchTarget) { target in
            LuCIContainerView(
                appViewModel: appViewModel,
                title: "LuCI · \(target.title)",
                subpath: target.subpath,
                onClose: {
                    luciLaunchTarget = nil
                    Task { await viewModel.refreshInstalledLuCIApps() }
                }
            )
            .frame(minWidth: 960, minHeight: 680)
        }
    }

    private var repoStatusCard: some View {
        let repo = viewModel.repoStatus
        return SectionCardView(
            title: "软件仓库与存储空间",
            systemImage: "puzzlepiece.extension",
            subtitle: "管理路由器 OpenWrt opkg 软件包、自定义软件源与已安装的 LuCI 插件"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    StatusBadgeView(
                        text: repo.isUpdating ? "正在更新仓库索引..." : (repo.isFailed ? "仓库索引更新失败" : "仓库索引就绪"),
                        tone: repo.isUpdating ? .accent : (repo.isFailed ? .warning : .positive),
                        systemImage: repo.isUpdating ? "arrow.triangle.2.circlepath" : "checkmark.circle.fill"
                    )
                    Spacer()
                    Text("上次更新：\(repo.formattedLastUpdate)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if repo.isFailed {
                    Text("更新软件仓库列表失败，请检查路由器互联网连接后点击右上角“刷新软件源”重试。")
                        .font(.callout)
                        .foregroundStyle(.orange)
                }

                if let flash = viewModel.flashSpace?.system,
                   let free = flash.flashFree,
                   let total = flash.flashTotal,
                   total > 0 {
                    let percent = Double(free) / Double(total) * 100.0
                    let freeStr = OverviewFormatters.formatFileBytes(free)
                    let totalStr = OverviewFormatters.formatFileBytes(total)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("可用闪存空间")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text("\(String(format: "%.1f", percent))% 可用 (\(freeStr) / \(totalStr))")
                                .font(.caption.monospacedDigit())
                        }
                        ProgressView(value: Double(max(0, total - free)), total: Double(total))
                    }
                }

                Divider()

                LazyVGrid(
                    columns: Self.repoStatsGridColumns,
                    alignment: .leading,
                    spacing: 10
                ) {
                    KeyValueRow(label: "全部软件包", value: "\(repo.countAll)", monospaced: true)
                    KeyValueRow(label: "已安装", value: "\(repo.countInstalled)", monospaced: true)
                    KeyValueRow(label: "可更新", value: "\(repo.countUpdatable)", monospaced: true)
                    KeyValueRow(label: "用户保留", value: "\(repo.countReserve)", monospaced: true)
                }
            }
        }
    }

    private var installedLuCIAppsCard: some View {
        SectionCardView(
            title: "已安装的第三方 LuCI 插件 (luci-app-*)",
            systemImage: "safari",
            subtitle: viewModel.luciInstalledForPlugins
                ? "检测到以下 LuCI 插件，可在内置 LuCI WebView 容器中免密打开并自动注入会话 Cookie"
                : "检测到已安装的 luci-app-* 插件；点击打开时将检查并引导安装 LuCI 基础组件",
            headerAccessory: {
                Button("LuCI 首页") {
                    luciLaunchTarget = PluginsLuCILaunchTarget(
                        title: "LuCI",
                        subpath: nil
                    )
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        ) {
            let luciApps = viewModel.installedLuCIApps
            let lastLuCIID = luciApps.last?.id
            LazyVStack(alignment: .leading, spacing: 10) {
                ForEach(luciApps) { pkg in
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(pkg.name)
                                .font(.callout.weight(.medium))
                            Text("版本：\(pkg.version)")
                                .font(.caption)
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("在 LuCI 中打开") {
                            luciLaunchTarget = PluginsLuCILaunchTarget(
                                title: pkg.name,
                                subpath: pkg.suggestedLuCISubpath
                            )
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                    if pkg.id != lastLuCIID {
                        Divider()
                    }
                }
            }
        }
    }

    private var packageBrowserCard: some View {
        SectionCardView(
            title: "软件包列表",
            systemImage: "shippingbox",
            subtitle: "筛选、搜索并安装或卸载 opkg 软件包（点击包名可查看详细信息）"
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    TextField("搜索软件包名称...", text: $searchInput)
                        .textFieldStyle(.roundedBorder)
                        .disabled(viewModel.repoStatus.isUpdating)
                        .onSubmit {
                            applySearch()
                        }

                    Button("搜索") {
                        applySearch()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(viewModel.repoStatus.isUpdating)

                    if !searchInput.isEmpty || !viewModel.pluginSearchInitials.isEmpty {
                        Button("清空") {
                            searchInput = ""
                            viewModel.pluginSearchCondition = ""
                            viewModel.pluginSearchInitials = ""
                            Task {
                                await viewModel.loadPluginList(resetPage: true)
                                goToPageInput = "\(viewModel.pluginPage)"
                            }
                        }
                        .buttonStyle(.bordered)
                    }
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 4) {
                        ForEach(alphabetKeys, id: \.self) { letter in
                            let selected = viewModel.pluginSearchInitials == letter
                            Button(letter) {
                                searchInput = ""
                                viewModel.pluginSearchCondition = ""
                                viewModel.pluginSearchInitials = selected ? "" : letter
                                Task {
                                    await viewModel.loadPluginList(resetPage: true)
                                    goToPageInput = "\(viewModel.pluginPage)"
                                }
                            }
                            .buttonStyle(.bordered)
                            .tint(selected ? .accentColor : .secondary)
                            .controlSize(.small)
                            .disabled(viewModel.repoStatus.isUpdating)
                        }
                    }
                }

                Divider()

                if viewModel.isLoadingPackageList {
                    HStack(spacing: 10) {
                        ProgressView()
                            .controlSize(.small)
                        Text("正在加载软件包列表...")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 20)
                } else if viewModel.pluginPackages.isEmpty {
                    Text("没有符合条件的软件包")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 24)
                } else {
                    let packages = viewModel.pluginPackages
                    let lastPkgID = packages.last?.id
                    LazyVStack(alignment: .leading, spacing: 8) {
                        ForEach(packages) { pkg in
                            packageRow(pkg)
                            if pkg.id != lastPkgID {
                                Divider()
                            }
                        }
                    }

                    Divider()

                    HStack(spacing: 10) {
                        Text("第 \(viewModel.pluginPage) / \(totalPages) 页（共 \(totalItemsCount) 项）")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()

                        Spacer()

                        Button("上一页") {
                            guard viewModel.pluginPage > 1 else { return }
                            viewModel.pluginPage -= 1
                            goToPageInput = "\(viewModel.pluginPage)"
                            Task { await viewModel.loadPluginList() }
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.pluginPage <= 1 || viewModel.isLoadingPackageList)

                        Button("下一页") {
                            guard viewModel.pluginPage < totalPages else { return }
                            viewModel.pluginPage += 1
                            goToPageInput = "\(viewModel.pluginPage)"
                            Task { await viewModel.loadPluginList() }
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.pluginPage >= totalPages || viewModel.isLoadingPackageList)

                        TextField("页码", text: $goToPageInput)
                            .textFieldStyle(.roundedBorder)
                            .monospacedDigit()
                            .frame(width: 56)
                            .onSubmit {
                                jumpToPage()
                            }

                        Button("跳转") {
                            jumpToPage()
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.isLoadingPackageList)
                    }
                }
            }
        }
    }

    private func packageRow(_ pkg: PluginsPackageItem) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Button {
                        Task {
                            if await viewModel.fetchPackageInfo(for: pkg) {
                                showInfoSheet = true
                            }
                        }
                    } label: {
                        Text(pkg.name)
                            .font(.callout.weight(.medium))
                    }
                    .buttonStyle(.link)

                    if pkg.isSystemPackage {
                        StatusBadgeView(text: "系统内置", tone: .neutral)
                    }
                    if pkg.isLuCIApp && pkg.isInstalled {
                        StatusBadgeView(text: "LuCI 插件", tone: .accent)
                    }
                }

                HStack(spacing: 10) {
                    Text("版本：\(pkg.version.isEmpty ? "—" : pkg.version)")
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                    if let newVer = pkg.newVersion, !newVer.isEmpty {
                        StatusBadgeView(text: "新版本：\(newVer)", tone: .warning)
                    }
                    Text("大小：\(pkg.formattedSize)")
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            if pkg.isLuCIApp && pkg.isInstalled {
                Button("在 LuCI 中打开") {
                    luciLaunchTarget = PluginsLuCILaunchTarget(
                        title: pkg.name,
                        subpath: pkg.suggestedLuCISubpath
                    )
                }
                .buttonStyle(.bordered)
            }

            if !pkg.isInstalled || pkg.isUpdatable {
                Button(pkg.isUpdatable ? "更新" : "安装") {
                    Task { await viewModel.installPackage(name: pkg.name) }
                }
                .buttonStyle(.borderedProminent)
                .disabled(
                    viewModel.isMutatingPackage
                    || (pkg.isUserRetention && viewModel.repoStatus.status != 2)
                )
            }

            if !pkg.isNotInstalled && pkg.uninstallable && !pkg.isUserRetention {
                Button("卸载", role: .destructive) {
                    uninstallCandidate = pkg
                    forceRemove = false
                }
                .buttonStyle(.bordered)
                .disabled(viewModel.isMutatingPackage)
            }
        }
        .padding(.vertical, 4)
    }

    private func applySearch() {
        viewModel.pluginSearchInitials = ""
        viewModel.pluginSearchCondition = searchInput.trimmingCharacters(in: .whitespacesAndNewlines)
        Task {
            await viewModel.loadPluginList(resetPage: true)
            goToPageInput = "\(viewModel.pluginPage)"
        }
    }

    private func jumpToPage() {
        let target = max(1, min(totalPages, Int(goToPageInput.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 1))
        viewModel.pluginPage = target
        goToPageInput = "\(target)"
        Task { await viewModel.loadPluginList() }
    }
}

private struct PluginsLuCILaunchTarget: Identifiable, Sendable {
    var id: String { "\(title)|\(subpath ?? "")" }
    let title: String
    let subpath: String?
}

private struct PluginsPackageInfoSheet: View {
    let title: String
    let infoText: String
    let package: PluginsPackageItem?
    let repoReady: Bool
    let isMutating: Bool
    let onInstall: (PluginsPackageItem) -> Void
    let onUninstall: (PluginsPackageItem) -> Void
    let onOpenLuCI: (PluginsPackageItem) -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("软件包信息 · \(title)")
                    .font(.headline)
                Spacer()
                CopyIconButton(text: infoText, help: "复制软件包信息")
            }
            Divider()
            ScrollView {
                Text(infoText)
                    .font(.caption)
                    .monospaced()
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Divider()
            HStack(spacing: 10) {
                if let package {
                    if package.isLuCIApp && package.isInstalled {
                        Button("在 LuCI 中打开") {
                            onOpenLuCI(package)
                        }
                        .buttonStyle(.bordered)
                    }
                    if !package.isInstalled || package.isUpdatable {
                        Button(package.isUpdatable ? "更新" : "安装") {
                            onInstall(package)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(isMutating || (package.isUserRetention && !repoReady))
                    }
                    if !package.isNotInstalled && package.uninstallable && !package.isUserRetention {
                        Button("卸载", role: .destructive) {
                            onUninstall(package)
                        }
                        .buttonStyle(.bordered)
                        .disabled(isMutating)
                    }
                }
                Spacer()
                Button("关闭", action: onClose)
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(20)
        .frame(minWidth: 520, minHeight: 380)
    }
}

private struct PluginsUninstallSheet: View {
    let package: PluginsPackageItem
    @Binding var forceRemove: Bool
    let isMutating: Bool
    let onConfirm: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("确认卸载软件包", systemImage: "exclamationmark.triangle")
                .font(.headline)
            Text("确定要卸载 \(package.name) 吗？")
                .font(.callout)
            Toggle("同时移除不再需要的依赖包 (force)", isOn: $forceRemove)
            Spacer()
            HStack {
                Button("取消", action: onCancel)
                    .buttonStyle(.bordered)
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button("确认卸载", role: .destructive, action: onConfirm)
                    .buttonStyle(.borderedProminent)
                    .disabled(isMutating)
            }
        }
        .padding(20)
        .frame(minWidth: 400, minHeight: 200)
    }
}

private struct PluginsSourcesSheet: View {
    @Bindable var viewModel: ApplicationsM3cViewModel
    let onClose: () -> Void

    @State private var editableSources: [PluginsSourceItem] = []
    @State private var newName: String = ""
    @State private var newURL: String = ""
    @State private var validationError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("管理自定义软件源")
                .font(.headline)
            Text("软件源的压缩格式统一为 src/gz；系统内置源不允许修改或删除。")
                .font(.caption)
                .foregroundStyle(.secondary)
            Divider()

            HStack(spacing: 8) {
                TextField("名称 (如 custom_feed)", text: $newName)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 160)
                TextField("URL (https://...)", text: $newURL)
                    .textFieldStyle(.roundedBorder)
                Button("添加") {
                    if let err = AppsM3cValidation.validatePluginSource(
                        name: newName,
                        url: newURL,
                        existing: editableSources
                    ) {
                        validationError = err
                        return
                    }
                    validationError = nil
                    editableSources.insert(
                        PluginsSourceItem(
                            name: newName.trimmingCharacters(in: .whitespacesAndNewlines),
                            url: newURL.trimmingCharacters(in: .whitespacesAndNewlines),
                            system: false
                        ),
                        at: 0
                    )
                    newName = ""
                    newURL = ""
                }
                .buttonStyle(.bordered)
            }

            if let validationError {
                Text(validationError)
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            if viewModel.isLoadingSources {
                ProgressView("正在读取软件源...")
                    .frame(maxWidth: .infinity, minHeight: 160)
            } else {
                List {
                    ForEach(Array(editableSources.enumerated()), id: \.element.id) { index, src in
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(src.name)
                                        .font(.callout.weight(.medium))
                                    if src.system {
                                        StatusBadgeView(text: "系统", tone: .neutral)
                                    }
                                }
                                Text(src.url)
                                    .font(.caption)
                                    .monospaced()
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            Spacer()
                            if !src.system {
                                Button(role: .destructive) {
                                    editableSources.remove(at: index)
                                } label: {
                                    Image(systemName: "trash")
                                }
                                .buttonStyle(.borderless)
                                .accessibilityLabel("删除软件源")
                            }
                        }
                    }
                }
                .frame(minHeight: 200)
            }

            HStack {
                Button("取消", action: onClose)
                    .buttonStyle(.bordered)
                    .keyboardShortcut(.cancelAction)
                Spacer()
                SaveActionButton(
                    title: "应用",
                    savingTitle: "正在保存...",
                    isSaving: viewModel.isSavingSources
                ) {
                    if await viewModel.savePluginSources(editableSources) {
                        onClose()
                    }
                }
            }
        }
        .padding(20)
        .frame(minWidth: 600, minHeight: 440)
        .onAppear {
            editableSources = viewModel.pluginSources
        }
        .onChange(of: viewModel.pluginSources) { _, newValue in
            editableSources = newValue
        }
    }
}
