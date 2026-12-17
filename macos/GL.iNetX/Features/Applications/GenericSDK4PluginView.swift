import SwiftUI

// MARK: - 4. Generic Unknown SDK4 Plugin Fallback

private struct GenericSDK4PluginReloadTrigger: Equatable, Sendable {
    let view: String
    let connectionState: ConnectionState
    let systemInfo: SystemInfoResponse?
}

struct GenericSDK4PluginView: View {
    let entry: UIMenuEntry
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: ApplicationsM3cViewModel
    @State private var pendingServiceAction: String?

    private var reloadTrigger: GenericSDK4PluginReloadTrigger {
        GenericSDK4PluginReloadTrigger(
            view: entry.view,
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingGenericPlugin && !viewModel.hasLoadedGenericPlugin,
            errorMessage: viewModel.hasLoadedGenericPlugin ? nil : viewModel.genericPluginErrorMessage,
            loadingMessage: L10n.Apps.SDK4.probingSdk4Plugin(entry.displayTitle),
            retryAction: {
                await viewModel.loadGenericSDK4Plugin(module: entry.view)
            }
        ) {
            PageScrollContainer(maxWidth: .wide, spacing: 18) {
                SectionCardView(
                    title: entry.displayTitle,
                    systemImage: "puzzlepiece",
                    subtitle: L10n.Apps.SDK4.extensionPluginModule(entry.view)
                ) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 10) {
                            Button(L10n.Common.startService) {
                                Task { await viewModel.performGenericSDK4ServiceAction(module: entry.view, action: "start") }
                            }
                            .buttonStyle(.bordered)
                            Button(L10n.Apps.stopService) {
                                pendingServiceAction = "stop"
                            }
                            .buttonStyle(.bordered)
                            Button(L10n.Apps.restartService) {
                                pendingServiceAction = "restart"
                            }
                            .buttonStyle(.bordered)
                            if viewModel.isMutatingGenericPlugin {
                                ProgressView().controlSize(.small)
                            }
                            Spacer()
                        }
                        .disabled(viewModel.isMutatingGenericPlugin)

                        if let statusVal = viewModel.genericPluginStatus {
                            let statusJSON = statusVal.prettyJSONString
                            Divider()
                            HStack {
                                Text(L10n.Apps.SDK4.status)
                                    .font(.subheadline.weight(.medium))
                                Spacer()
                                CopyIconButton(text: statusJSON, help: L10n.Apps.SDK4.copyRuntimeStatus, toastManager: appViewModel.toastManager)
                            }
                            LogTextView(text: statusJSON, wrapLines: true, scrollToBottomOnChange: false)
                                .frame(minHeight: 140, maxHeight: 220)
                                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
                        }

                        if let configVal = viewModel.genericPluginConfig {
                            let configJSON = configVal.prettyJSONString
                            Divider()
                            HStack {
                                Text(L10n.Apps.SDK4.configurationInfo)
                                    .font(.subheadline.weight(.medium))
                                Spacer()
                                CopyIconButton(text: configJSON, help: L10n.Apps.SDK4.copyConfigInfo, toastManager: appViewModel.toastManager)
                            }
                            LogTextView(text: configJSON, wrapLines: true, scrollToBottomOnChange: false)
                                .frame(minHeight: 140, maxHeight: 220)
                                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
                        }

                        if let logs = viewModel.genericPluginLogs, !logs.isEmpty {
                            Divider()
                            HStack {
                                Text(L10n.Apps.SDK4.runtimeLog)
                                    .font(.subheadline.weight(.medium))
                                Spacer()
                                CopyIconButton(text: logs, help: L10n.Apps.SDK4.copyRuntimeLogs, toastManager: appViewModel.toastManager)
                            }
                            LogTextView(text: logs, wrapLines: false, scrollToBottomOnChange: true)
                                .frame(minHeight: 160, maxHeight: 260)
                                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
                        }
                    }
                }
            }
        }
        .navigationTitle(entry.displayTitle)
        .confirmationDialog(
            pendingServiceAction == "stop" ? L10n.Apps.SDK4.stopService(entry.displayTitle) : L10n.Apps.SDK4.restartService(entry.displayTitle),
            isPresented: Binding(
                get: { pendingServiceAction != nil },
                set: { if !$0 { pendingServiceAction = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button(pendingServiceAction == "stop" ? L10n.Apps.stopService : L10n.Apps.restartService, role: .destructive) {
                if let action = pendingServiceAction {
                    pendingServiceAction = nil
                    Task { await viewModel.performGenericSDK4ServiceAction(module: entry.view, action: action) }
                }
            }
            Button(L10n.Common.cancel, role: .cancel) { pendingServiceAction = nil }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                ToolbarRefreshControls(isRefreshing: viewModel.isLoadingGenericPlugin) {
                    await viewModel.loadGenericSDK4Plugin(module: entry.view)
                }
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            await viewModel.loadGenericSDK4Plugin(module: entry.view)
        }
    }
}

