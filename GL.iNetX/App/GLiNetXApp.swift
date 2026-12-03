import Foundation
import SwiftUI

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
                .frame(minWidth: 760, minHeight: 500)
        }
        .defaultSize(width: 960, height: 640)
    }
}
