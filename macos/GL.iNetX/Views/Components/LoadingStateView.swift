import SwiftUI

@MainActor
struct LoadingStateView<Content: View>: View {
    let isLoading: Bool
    let errorMessage: String?
    let isEmpty: Bool
    let loadingMessage: String
    let emptyTitle: String
    let emptySystemImage: String
    let emptyDescription: String?
    let retryAction: (@MainActor () async -> Void)?
    @ViewBuilder let content: () -> Content

    init(
        isLoading: Bool,
        errorMessage: String?,
        isEmpty: Bool = false,
        loadingMessage: LocalizedStringResource = "正在加载...",
        emptyTitle: LocalizedStringResource = "暂无数据",
        emptySystemImage: String = "tray",
        emptyDescription: LocalizedStringResource? = nil,
        retryAction: (@MainActor () async -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.isLoading = isLoading
        self.errorMessage = errorMessage
        self.isEmpty = isEmpty
        self.loadingMessage = String(localized: loadingMessage)
        self.emptyTitle = String(localized: emptyTitle)
        self.emptySystemImage = emptySystemImage
        self.emptyDescription = emptyDescription.map { String(localized: $0) }
        self.retryAction = retryAction
        self.content = content
    }

    @_disfavoredOverload
    init(
        isLoading: Bool,
        errorMessage: String?,
        isEmpty: Bool = false,
        loadingMessage: String = "正在加载...",
        emptyTitle: String = "暂无数据",
        emptySystemImage: String = "tray",
        emptyDescription: String? = nil,
        retryAction: (@MainActor () async -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.isLoading = isLoading
        self.errorMessage = errorMessage
        self.isEmpty = isEmpty
        self.loadingMessage = localizedDisplayString(loadingMessage)
        self.emptyTitle = localizedDisplayString(emptyTitle)
        self.emptySystemImage = emptySystemImage
        self.emptyDescription = emptyDescription.map(localizedDisplayString)
        self.retryAction = retryAction
        self.content = content
    }

    var body: some View {
        Group {
            if isLoading {
                VStack(spacing: 12) {
                    ProgressView()
                    Text(loadingMessage)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let errorMessage, !errorMessage.isEmpty {
                ContentUnavailableView {
                    Label("加载失败", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(errorMessage)
                } actions: {
                    if let retryAction {
                        Button("重试") {
                            Task {
                                await retryAction()
                            }
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if isEmpty {
                ContentUnavailableView {
                    Label(emptyTitle, systemImage: emptySystemImage)
                } description: {
                    if let emptyDescription, !emptyDescription.isEmpty {
                        Text(emptyDescription)
                    }
                } actions: {
                    if let retryAction {
                        Button("刷新") {
                            Task {
                                await retryAction()
                            }
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                content()
            }
        }
        .animation(.easeInOut(duration: 0.15), value: isLoading)
    }
}

struct DisconnectedGateView: View {
    @Bindable var appViewModel: RouterAppViewModel
    let destinationTitle: String

    var body: some View {
        Group {
            switch appViewModel.connectionState {
            case .connecting:
                VStack(spacing: 12) {
                    ProgressView()
                    Text("正在连接路由器 \(appViewModel.host)...")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .error(let message):
                ContentUnavailableView {
                    Label("无法加载“\(destinationTitle)”", systemImage: "wifi.exclamationmark")
                } description: {
                    Text(message)
                } actions: {
                    Button("前往连接设置") {
                        appViewModel.requestNavigation(to: .connectionSettings)
                    }
                    .buttonStyle(.borderedProminent)

                    if appViewModel.hasSavedCredentials {
                        Button("重试连接") {
                            Task {
                                await appViewModel.connectAndSave(persistToKeychain: false)
                            }
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            default:
                ContentUnavailableView {
                    Label("尚未连接路由器", systemImage: "wifi.router")
                } description: {
                    Text("请先在“连接设置”中连接 GL.iNet 路由器，以管理“\(destinationTitle)”。")
                } actions: {
                    Button("前往连接设置") {
                        appViewModel.requestNavigation(to: .connectionSettings)
                    }
                    .buttonStyle(.borderedProminent)

                    if appViewModel.hasSavedCredentials {
                        Button("立即连接") {
                            Task {
                                await appViewModel.connectAndSave(persistToKeychain: false)
                            }
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .navigationTitle(destinationTitle)
    }
}
