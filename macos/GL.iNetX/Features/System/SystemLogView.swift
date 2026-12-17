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
            return L10n.System.allModules
        }
        return viewModel.logSelectedModules
            .map { SystemAdminValidation.localizedLogModuleName($0) }
            .joined(separator: ", ")
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingLogs && !viewModel.hasLoadedLogs,
            errorMessage: viewModel.hasLoadedLogs ? nil : viewModel.logsErrorMessage,
            loadingMessage: L10n.System.Log.loadingRouterLogs,
            retryAction: {
                await viewModel.loadLogsBootstrap(isMeshNode: isMeshNode)
            }
        ) {
            VStack(alignment: .leading, spacing: 14) {
                if visibleTabs.count > 1 {
                    HStack {
                        ToolbarSegmentedPicker(
                            L10n.System.Log.logCategory,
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
        .navigationTitle(L10n.Common.systemLog)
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
                            Label(L10n.System.Log.clearCrashLogs, systemImage: "trash")
                        }
                    }
                    .disabled(viewModel.isClearingCrashLog || activeContent.displayedText.isEmpty)
                    .help(L10n.System.Log.clearCrashLogs)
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
                        Label(L10n.System.Log.exportLogsTar, systemImage: "square.and.arrow.up")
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
            L10n.System.Log.exportSystemLogs,
            isPresented: $showExportConfirm,
            titleVisibility: .visible
        ) {
            Button(L10n.System.Log.includeDebugInfoExport) {
                Task { await performExport(includeDebug: true) }
            }
            Button(L10n.System.Log.exportGeneralLogsOnly) {
                Task { await performExport(includeDebug: false) }
            }
            Button(L10n.Common.cancel, role: .cancel) {}
        } message: {
            Text(L10n.System.Log.includeDebugDiagnosticsLogreadTar)
        }
        .confirmationDialog(
            L10n.System.Log.clearCrashLogs,
            isPresented: $showClearCrashConfirm,
            titleVisibility: .visible
        ) {
            Button(L10n.System.Log.clear, role: .destructive) {
                Task { await viewModel.clearCrashLog() }
            }
            Button(L10n.Common.cancel, role: .cancel) {}
        } message: {
            Text(L10n.System.Log.clearCrashDumpLogsStored)
        }
        .fileExporter(
            isPresented: $showExporter,
            document: exportDoc,
            contentType: .data,
            defaultFilename: "logread.tar"
        ) { result in
            switch result {
            case .success:
                viewModel.toastManager.showSuccess(L10n.System.Log.logreadTarSavedLocally)
            case .failure(let error):
                viewModel.toastManager.showError(L10n.System.Log.failedToSaveLogreadTar(error.localizedDescription))
            }
        }
    }

    private var headerControlsCard: some View {
        SectionCardView(
            title: L10n.System.Log.logFilter,
            systemImage: "line.3.horizontal.decrease.circle",
            subtitle: L10n.System.Log.filterSystemLogsLevelModule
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
        Picker(L10n.System.Log.level, selection: $viewModel.logLevelFilter) {
            ForEach(SystemLogLevel.allCases) { level in
                Text(level.title).tag(level)
            }
        }
    }

    private var logModuleMenu: some View {
        Menu {
            Button {
                viewModel.toggleLogModuleSelection("all")
            } label: {
                Label(
                    L10n.System.allModules,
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
            Label(L10n.System.Log.module(selectedModulesSummary), systemImage: "line.3.horizontal.decrease.circle")
                .lineLimit(1)
                .truncationMode(.tail)
        }
    }

    private var logKeywordField: some View {
        TextField(
            L10n.System.Log.keywordFilterSupportsZaZ0,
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
        Button(L10n.System.Log.query) {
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
                Toggle(L10n.System.Log.wordWrap, isOn: $wrapLines)
                    .toggleStyle(.checkbox)
                    .controlSize(.small)
                CopyIconButton(
                    text: activeContent.displayedText,
                    help: L10n.Common.copyCurrentLogs,
                    toastManager: viewModel.toastManager
                )
            }
        } content: {
            VStack(alignment: .leading, spacing: 10) {
                if activeContent.isTruncated {
                    InlineBannerView(
                        tone: .info,
                        title: "",
                        message: L10n.System.Log.logLargeLinesTotalShowing(activeContent.totalLineCount, activeContent.displayedLineCount)
                    )
                }

                ZStack {
                    LogTextView(text: activeContent.displayedText, wrapLines: wrapLines)
                        .opacity(activeContent.displayedText.isEmpty ? 0 : 1)

                    if viewModel.isLoadingLogs && activeContent.displayedText.isEmpty {
                        ProgressView(L10n.System.Log.fetchingLogs)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else if activeContent.displayedText.isEmpty {
                        ContentUnavailableView(
                            L10n.System.Log.noLogEntries,
                            systemImage: "doc.text",
                            description: Text(L10n.System.Log.noLogEntriesMatchCurrent)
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
            return L10n.System.Log.showingLastLinesOriginalSize(activeContent.displayedLineCount, activeContent.totalLineCount, sizeString)
        }
        return L10n.System.Log.linesTotalSize(activeContent.totalLineCount, sizeString)
    }

    private func performExport(includeDebug: Bool) async {
        guard let data = await viewModel.exportLogs(includeDebug: includeDebug) else { return }
        exportDoc = LogArchiveDocument(data: data)
        showExporter = true
    }
}
