import Foundation
import SwiftUI

extension Notification.Name {
    static let glFocusSidebarSearch = Notification.Name("glFocusSidebarSearch")
}

private struct XCTestNoOpCredentialsStore: CredentialsStoring {
    func save(_ credentials: RouterCredentials) throws {}
    func load() throws -> RouterCredentials? { nil }
    func delete() throws {}
}

@main
struct GLiNetXApp: App {
    @State private var viewModel: RouterAppViewModel

    init() {
        let store: any CredentialsStoring = KeychainStore.isRunningXCTest
            ? XCTestNoOpCredentialsStore()
            : KeychainStore()
        _viewModel = State(initialValue: RouterAppViewModel(keychain: store))
    }

    var body: some Scene {
        WindowGroup {
            ContentView(viewModel: viewModel)
                .frame(minWidth: 840, minHeight: 560)
        }
        .defaultSize(width: 1120, height: 740)
        .commands {
            CommandGroup(replacing: .appSettings) {
                Button("连接设置...") {
                    viewModel.selectedDestination = .connectionSettings
                }
                .keyboardShortcut(",", modifiers: .command)
            }

            CommandMenu("导航") {
                Button("系统概览") {
                    viewModel.selectedDestination = .overview
                }
                .keyboardShortcut("1", modifiers: .command)

                Button("搜索侧边栏功能") {
                    NotificationCenter.default.post(name: .glFocusSidebarSearch, object: nil)
                }
                .keyboardShortcut("k", modifiers: .command)

                Divider()

                Button("刷新系统状态") {
                    Task {
                        await viewModel.refreshSystemStatus()
                    }
                }
                .keyboardShortcut("r", modifiers: .command)
                .disabled(!viewModel.connectionState.isConnected || viewModel.isRefreshing)
            }
        }
    }
}
