import SwiftUI

struct WirelessReloadTrigger: Equatable, Sendable {
    let connectionState: ConnectionState
    let systemInfo: SystemInfoResponse?
}

struct WirelessDetailContainer: View {
    let destination: SidebarDestination
    let appViewModel: RouterAppViewModel

    var body: some View {
        switch destination {
        case .wireless:
            WirelessSettingsView(appViewModel: appViewModel, viewModel: appViewModel.wirelessViewModel)
        case .easyMesh:
            EasyMeshView(appViewModel: appViewModel, viewModel: appViewModel.wirelessViewModel)
        default:
            WirelessSettingsView(appViewModel: appViewModel, viewModel: appViewModel.wirelessViewModel)
        }
    }
}
