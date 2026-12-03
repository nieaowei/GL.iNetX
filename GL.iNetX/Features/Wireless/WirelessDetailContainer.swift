import SwiftUI

struct WirelessReloadTrigger: Equatable, Sendable {
    let connectionState: ConnectionState
    let systemInfo: SystemInfoResponse?
}

struct WirelessDetailContainer: View {
    let destination: SidebarDestination
    @Bindable var appViewModel: RouterAppViewModel
    @State private var wirelessViewModel: WirelessViewModel

    init(destination: SidebarDestination, appViewModel: RouterAppViewModel) {
        self.destination = destination
        self._appViewModel = Bindable(appViewModel)
        self._wirelessViewModel = State(
            initialValue: WirelessViewModel(
                rpcClient: appViewModel.rpcClient,
                toastManager: appViewModel.toastManager
            )
        )
    }

    var body: some View {
        switch destination {
        case .wireless:
            WirelessSettingsView(appViewModel: appViewModel, viewModel: wirelessViewModel)
        case .easyMesh:
            EasyMeshView(appViewModel: appViewModel, viewModel: wirelessViewModel)
        default:
            WirelessSettingsView(appViewModel: appViewModel, viewModel: wirelessViewModel)
        }
    }
}
