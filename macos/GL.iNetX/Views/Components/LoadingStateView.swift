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
        loadingMessage: String = L10n.Common.loading,
        emptyTitle: String = L10n.Common.noData,
        emptySystemImage: String = "tray",
        emptyDescription: String? = nil,
        retryAction: (@MainActor () async -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.isLoading = isLoading
        self.errorMessage = errorMessage
        self.isEmpty = isEmpty
        self.loadingMessage = loadingMessage
        self.emptyTitle = emptyTitle
        self.emptySystemImage = emptySystemImage
        self.emptyDescription = emptyDescription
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
                    Label(L10n.Common.loadFailed, systemImage: "exclamationmark.triangle")
                } description: {
                    Text(errorMessage)
                } actions: {
                    if let retryAction {
                        Button(L10n.Common.retry) {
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
                        Button(L10n.Common.refresh) {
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
                    Text(L10n.Common.connectingToRouter(appViewModel.host))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .error(let message):
                ContentUnavailableView {
                    Label(L10n.Common.failedToLoad(destinationTitle), systemImage: "wifi.exclamationmark")
                } description: {
                    Text(message)
                } actions: {
                    Button(L10n.Common.goToConnectionSettings) {
                        appViewModel.requestNavigation(to: .connectionSettings)
                    }
                    .buttonStyle(.borderedProminent)

                    if appViewModel.hasSavedCredentials {
                        Button(L10n.Common.retryConnection) {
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
                    Label(L10n.Common.notConnectedToRouter, systemImage: "wifi.router")
                } description: {
                    Text(L10n.Common.connectGlInetRouterConnection(destinationTitle))
                } actions: {
                    Button(L10n.Common.goToConnectionSettings) {
                        appViewModel.requestNavigation(to: .connectionSettings)
                    }
                    .buttonStyle(.borderedProminent)

                    if appViewModel.hasSavedCredentials {
                        Button(L10n.Common.connectNow) {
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
