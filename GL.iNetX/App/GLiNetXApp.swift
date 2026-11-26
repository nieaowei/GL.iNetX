import SwiftUI

@main
struct GLiNetXApp: App {
    @State private var viewModel = RouterAppViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView(viewModel: viewModel)
                .frame(minWidth: 760, minHeight: 500)
        }
        .defaultSize(width: 960, height: 640)
    }
}
