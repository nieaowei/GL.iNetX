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
            loadingMessage: "正在探测 SDK4 插件 \(entry.displayTitle)...",
            retryAction: {
                await viewModel.loadGenericSDK4Plugin(module: entry.view)
            }
        ) {
            PageScrollContainer(maxWidth: .wide, spacing: 18) {
                SectionCardView(
                    title: entry.displayTitle,
                    systemImage: "puzzlepiece",
                    subtitle: "扩展插件模块：\(entry.view)"
                ) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 10) {
                            Button("启动服务") {
                                Task { await viewModel.performGenericSDK4ServiceAction(module: entry.view, action: "start") }
                            }
                            .buttonStyle(.bordered)
                            Button("停止服务") {
                                pendingServiceAction = "stop"
                            }
                            .buttonStyle(.bordered)
                            Button("重启服务") {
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
                                Text("运行状态")
                                    .font(.subheadline.weight(.medium))
                                Spacer()
                                CopyIconButton(text: statusJSON, help: "复制运行状态", toastManager: appViewModel.toastManager)
                            }
                            LogTextView(text: statusJSON, wrapLines: true, scrollToBottomOnChange: false)
                                .frame(minHeight: 140, maxHeight: 220)
                                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
                        }

                        if let configVal = viewModel.genericPluginConfig {
                            let configJSON = configVal.prettyJSONString
                            Divider()
                            HStack {
                                Text("配置信息")
                                    .font(.subheadline.weight(.medium))
                                Spacer()
                                CopyIconButton(text: configJSON, help: "复制配置信息", toastManager: appViewModel.toastManager)
                            }
                            LogTextView(text: configJSON, wrapLines: true, scrollToBottomOnChange: false)
                                .frame(minHeight: 140, maxHeight: 220)
                                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
                        }

                        if let logs = viewModel.genericPluginLogs, !logs.isEmpty {
                            Divider()
                            HStack {
                                Text("运行日志")
                                    .font(.subheadline.weight(.medium))
                                Spacer()
                                CopyIconButton(text: logs, help: "复制运行日志", toastManager: appViewModel.toastManager)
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
            pendingServiceAction == "stop" ? "确认停止 \(entry.displayTitle) 服务？" : "确认重启 \(entry.displayTitle) 服务？",
            isPresented: Binding(
                get: { pendingServiceAction != nil },
                set: { if !$0 { pendingServiceAction = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button(pendingServiceAction == "stop" ? "停止服务" : "重启服务", role: .destructive) {
                if let action = pendingServiceAction {
                    pendingServiceAction = nil
                    Task { await viewModel.performGenericSDK4ServiceAction(module: entry.view, action: action) }
                }
            }
            Button("取消", role: .cancel) { pendingServiceAction = nil }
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

