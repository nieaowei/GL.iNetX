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
                headerControlsCard
                logViewerCard
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
            .frame(maxWidth: PageMaxWidth.wide.rawValue, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .navigationTitle("系统日志")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    Task {
                        await viewModel.fetchActiveLogTab(
                            showSuccessToast: true,
                            isMeshNode: isMeshNode
                        )
                    }
                } label: {
                    Label("刷新", systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.isLoadingLogs)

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
        .onChange(of: viewModel.selectedLogTab) { _, _ in
            Task {
                await viewModel.fetchActiveLogTab(isMeshNode: isMeshNode)
            }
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
            title: "日志类别与筛选",
            systemImage: "doc.text.magnifyingglass",
            subtitle: "实时查看系统、内核、崩溃、云端与 Nginx 日志"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                Picker("日志类别", selection: $viewModel.selectedLogTab) {
                    ForEach(visibleTabs) { tab in
                        Text(tab.title).tag(tab)
                    }
                }
                .pickerStyle(.segmented)

                if viewModel.selectedLogTab == .system {
                    HStack(spacing: 12) {
                        Picker("级别", selection: $viewModel.logLevelFilter) {
                            ForEach(SystemLogLevel.allCases) { level in
                                Text(level.title).tag(level)
                            }
                        }
                        .frame(width: 170)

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
                        }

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
                } else if viewModel.selectedLogTab == .crash {
                    HStack {
                        Text("展示设备最近记录的系统崩溃信息。")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("清除崩溃日志", role: .destructive) {
                            showClearCrashConfirm = true
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.isClearingCrashLog || activeContent.displayedText.isEmpty)
                    }
                }
            }
        }
    }

    private var logViewerCard: some View {
        SectionCardView(
            title: viewModel.selectedLogTab.title,
            systemImage: "terminal",
            subtitle: logStatsSubtitle
        ) {
            VStack(alignment: .leading, spacing: 10) {
                if activeContent.isTruncated {
                    HStack(spacing: 8) {
                        Image(systemName: "info.circle.fill")
                            .foregroundStyle(.blue)
                        Text("日志体积较大（共 \(activeContent.totalLineCount) 行），界面仅截取显示最后 \(activeContent.displayedLineCount) 行以保持流畅。如需完整日志请使用右上角导出。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.blue.opacity(0.08), in: RoundedRectangle(cornerRadius: 6))
                }

                if viewModel.isLoadingLogs && activeContent.displayedText.isEmpty {
                    ProgressView("正在拉取日志...")
                        .frame(maxWidth: .infinity, minHeight: 280)
                } else if activeContent.displayedText.isEmpty {
                    ContentUnavailableView(
                        "暂无日志内容",
                        systemImage: "doc.text",
                        description: Text("当前筛选条件下没有可显示的日志记录。")
                    )
                    .frame(maxWidth: .infinity, minHeight: 280)
                } else {
                    ScrollView([.vertical, .horizontal]) {
                        Text(activeContent.displayedText)
                            .font(.system(.caption, design: .monospaced))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(10)
                    }
                    .frame(minHeight: 360, maxHeight: .infinity)
                    .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.primary.opacity(0.12), lineWidth: 1)
                    )
                }
            }
        }
    }

    private var logStatsSubtitle: String {
        let sizeString = ByteCountFormatter.string(
            fromByteCount: Int64(activeContent.totalByteCount),
            countStyle: .file
        )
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
