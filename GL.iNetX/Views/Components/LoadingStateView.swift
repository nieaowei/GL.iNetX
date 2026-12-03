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
        self.loadingMessage = loadingMessage
        self.emptyTitle = emptyTitle
        self.emptySystemImage = emptySystemImage
        self.emptyDescription = emptyDescription
        self.retryAction = retryAction
        self.content = content
    }

    var body: some View {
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
}
