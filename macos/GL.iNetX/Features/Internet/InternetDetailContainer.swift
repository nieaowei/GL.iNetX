import SwiftUI

struct InternetReloadTrigger: Equatable, Sendable {
    let connectionState: ConnectionState
    let systemInfo: SystemInfoResponse?
}

struct InternetDetailContainer: View {
    let destination: SidebarDestination
    let appViewModel: RouterAppViewModel

    var body: some View {
        switch destination {
        case .internetAccess:
            InternetAccessView(appViewModel: appViewModel, viewModel: appViewModel.internetViewModel)
        case .multiWAN:
            MultiWANView(appViewModel: appViewModel, viewModel: appViewModel.internetViewModel)
        case .networkMode:
            NetworkModeView(
                appViewModel: appViewModel,
                viewModel: appViewModel.internetViewModel,
                edgeRouterViewModel: appViewModel.networkF211ViewModel
            )
        default:
            InternetAccessView(appViewModel: appViewModel, viewModel: appViewModel.internetViewModel)
        }
    }
}
