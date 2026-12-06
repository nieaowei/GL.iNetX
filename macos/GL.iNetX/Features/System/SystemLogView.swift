import SwiftUI
import UniformTypeIdentifiers

private struct LogArchiveDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.data] }
    var data: Data

    init(data: Data = Data()) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct SystemLogView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: SystemAdminViewModel

    @State private var showExportConfirm = false
    @State private var showExporter = false
    @State private var exportDoc = LogArchiveDocument()
    @State private var showClearCrashConfirm = false
    @State private var wrapLines = false

    private var isMeshNode: Bool {
        appViewModel.overview?.systemMode == 7
    }

    private var visibleTabs: [SystemLogTab] {
        SystemLogTab.visibleTabs(isMeshNode: isMeshNode)
    }

    private var reloadTrigger: SystemAdminReloadTrigger {
        SystemAdminReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo,
            hasUSBPowerPlugin: appViewModel.hasUSBPowerPlugin
        )
    }

    private var activeContent: BoundedLogContent {
        viewModel.activeLogContent
    }

    private var selectedModulesSummary: String {
        if viewModel.logSelectedModules.isEmpty || viewModel.logSelectedModules == ["all"] {
            return "全部模块"
        }
        return viewModel.logSelectedModules
            .map { SystemAdminValidation.localizedLogModuleName($0) }
            .joined(separator: ", ")
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingLogs && !viewModel.hasLoadedLogs,
            errorMessage: viewModel.hasLoadedLogs ? nil : viewModel.logsErrorMessage,
            loadingMessage: "正在加载路由器日志...",
            retryAction: {
                await viewModel.loadLogsBootstrap(isMeshNode: isMeshNode)
            }
        ) {
            VStack(alignment: .leading, spacing: 14) {
                if visibleTabs.count > 1 {
                    HStack {
                        ToolbarSegmentedPicker(
                            "日志类别",
                            selection: $viewModel.selectedLogTab,
                            data: visibleTabs,
                            title: \.shortTitle
                        )
                        .id(visibleTabs.map(\.id))
                        Spacer()
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                if viewModel.selectedLogTab == .system {
                    headerControlsCard
                        .fixedSize(horizontal: false, vertical: true)
                }
                logViewerCard
                    .frame(maxHeight: .infinity)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
            .frame(maxWidth: PageMaxWidth.wide.rawValue, maxHeight: .infinity, alignment: .topLeading)
            // Decouple the page's minimum size from its content: when the split
            // view probes with a very narrow width, wrapped text would otherwise
            // report a huge min height and push the whole window layout off-screen.
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .top)
            .clipped()
        }
        .navigationTitle("系统日志")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if viewModel.selectedLogTab == .crash {
                    Button(role: .destructive) {
                        showClearCrashConfirm = true
                    } label: {
                        if viewModel.isClearingCrashLog {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Label("清除崩溃日志", systemImage: "trash")
                        }
                    }
                    .disabled(viewModel.isClearingCrashLog || activeContent.displayedText.isEmpty)
                    .help("清除崩溃日志")
                }

                ToolbarRefreshControls(isRefreshing: viewModel.isLoadingLogs) {
                    await viewModel.fetchActiveLogTab(
                        showSuccessToast: true,
                        isMeshNode: isMeshNode
                    )
                }

                Button {
                    showExportConfirm = true
                } label: {
                    if viewModel.isExportingLogs {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Label("导出日志 (.tar)", systemImage: "square.and.arrow.up")
                    }
                }
                .disabled(viewModel.isExportingLogs)
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            await viewModel.loadLogsBootstrap(isMeshNode: isMeshNode)
        }
        .task(id: viewModel.selectedLogTab) {
            guard viewModel.hasLoadedLogs else { return }
            if case .connecting = appViewModel.connectionState { return }
            await viewModel.fetchActiveLogTab(isMeshNode: isMeshNode)
        }
        .confirmationDialog(
            "导出系统日志",
            isPresented: $showExportConfirm,
            titleVisibility: .visible
        ) {
            Button("包含调试信息并导出") {
                Task { await performExport(includeDebug: true) }
            }
            Button("仅导出常规日志") {
                Task { await performExport(includeDebug: false) }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("是否将调试诊断信息一并打包进 logread.tar？")
        }
        .confirmationDialog(
            "清除崩溃日志",
            isPresented: $showClearCrashConfirm,
            titleVisibility: .visible
        ) {
            Button("确认清除", role: .destructive) {
                Task { await viewModel.clearCrashLog() }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("确定要清除路由器中保存的崩溃转储日志吗？此操作不可恢复。")
        }
        .fileExporter(
            isPresented: $showExporter,
            document: exportDoc,
            contentType: .data,
            defaultFilename: "logread.tar"
        ) { result in
            switch result {
            case .success:
                viewModel.toastManager.showSuccess("logread.tar 已保存到本地")
            case .failure(let error):
                viewModel.toastManager.showError("保存 logread.tar 失败：\(error.localizedDescription)")
            }
        }
    }

    private var headerControlsCard: some View {
        SectionCardView(
            title: "日志筛选",
            systemImage: "line.3.horizontal.decrease.circle",
            subtitle: "按级别、模块与关键词过滤系统日志"
        ) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    logLevelPicker
                        .frame(width: 165)
                    logModuleMenu
                        .frame(maxWidth: 220, alignment: .leading)
                    logKeywordField
                        .frame(minWidth: 160, maxWidth: .infinity)
                    logQueryButton
                }

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 10) {
                        logLevelPicker
                            .frame(width: 165)
                        logModuleMenu
                        Spacer(minLength: 0)
                    }
                    HStack(spacing: 10) {
                        logKeywordField
                            .frame(maxWidth: .infinity)
                        logQueryButton
                    }
                }
            }
        }
    }

    private var logLevelPicker: some View {
        Picker("级别", selection: $viewModel.logLevelFilter) {
            ForEach(SystemLogLevel.allCases) { level in
                Text(localizedDisplayString(level.title)).tag(level)
            }
        }
    }

    private var logModuleMenu: some View {
        Menu {
            Button {
                viewModel.toggleLogModuleSelection("all")
            } label: {
                Label(
                    "全部模块",
                    systemImage: viewModel.logSelectedModules == ["all"] ? "checkmark" : ""
                )
            }
            if !viewModel.logModules.isEmpty {
                Divider()
                ForEach(viewModel.logModules, id: \.self) { module in
                    let selected = viewModel.logSelectedModules.contains(module)
                    Button {
                        viewModel.toggleLogModuleSelection(module)
                    } label: {
                        Label(
                            SystemAdminValidation.localizedLogModuleName(module),
                            systemImage: selected ? "checkmark" : ""
                        )
                    }
                }
            }
        } label: {
            Label("模块：\(selectedModulesSummary)", systemImage: "line.3.horizontal.decrease.circle")
                .lineLimit(1)
                .truncationMode(.tail)
        }
    }

    private var logKeywordField: some View {
        TextField(
            "关键词过滤（支持 A-Za-z0-9 .-_:#/）",
            text: Binding(
                get: { viewModel.logKeywordFilter },
                set: { viewModel.updateLogKeywordInput($0) }
            )
        )
        .textFieldStyle(.roundedBorder)
        .onSubmit {
            Task {
                await viewModel.fetchActiveLogTab(
                    showSuccessToast: true,
                    isMeshNode: isMeshNode
                )
            }
        }
    }

    private var logQueryButton: some View {
        Button("查询") {
            Task {
                await viewModel.fetchActiveLogTab(
                    showSuccessToast: true,
                    isMeshNode: isMeshNode
                )
            }
        }
        .buttonStyle(.borderedProminent)
        .disabled(viewModel.isLoadingLogs)
    }

    private var logViewerCard: some View {
        SectionCardView(
            title: viewModel.selectedLogTab.title,
            systemImage: "terminal",
            subtitle: logStatsSubtitle
        ) {
            HStack(spacing: 10) {
                Toggle("自动换行", isOn: $wrapLines)
                    .toggleStyle(.checkbox)
                    .controlSize(.small)
                CopyIconButton(
                    text: activeContent.displayedText,
                    help: "复制当前日志",
                    toastManager: viewModel.toastManager
                )
            }
        } content: {
            VStack(alignment: .leading, spacing: 10) {
                if activeContent.isTruncated {
                    InlineBannerView(
                        tone: .info,
                        title: "",
                        message: "日志体积较大（共 \(activeContent.totalLineCount) 行），界面仅截取显示最后 \(activeContent.displayedLineCount) 行以保持流畅。如需完整日志请使用右上角导出。"
                    )
                }

                ZStack {
                    LogTextView(text: activeContent.displayedText, wrapLines: wrapLines)
                        .opacity(activeContent.displayedText.isEmpty ? 0 : 1)

                    if viewModel.isLoadingLogs && activeContent.displayedText.isEmpty {
                        ProgressView("正在拉取日志...")
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else if activeContent.displayedText.isEmpty {
                        ContentUnavailableView(
                            "暂无日志内容",
                            systemImage: "doc.text",
                            description: Text("当前筛选条件下没有可显示的日志记录。")
                        )
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 220, maxHeight: .infinity)
                .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.primary.opacity(0.12), lineWidth: 1)
                )
                .clipped()
            }
        }
    }

    private var logStatsSubtitle: String {
        let sizeString = OverviewFormatters.formatFileBytes(Int64(activeContent.totalByteCount))
        if activeContent.isTruncated {
            return "显示末尾 \(activeContent.displayedLineCount) / 共 \(activeContent.totalLineCount) 行 · 原始大小 \(sizeString)"
        }
        return "共 \(activeContent.totalLineCount) 行 · 大小 \(sizeString)"
    }

    private func performExport(includeDebug: Bool) async {
        guard let data = await viewModel.exportLogs(includeDebug: includeDebug) else { return }
        exportDoc = LogArchiveDocument(data: data)
        showExporter = true
    }
}
