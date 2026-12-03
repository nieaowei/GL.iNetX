import SwiftUI

struct InternetReloadTrigger: Equatable, Sendable {
    let connectionState: ConnectionState
    let systemInfo: SystemInfoResponse?
}

struct InternetDetailContainer: View {
    let destination: SidebarDestination
    @Bindable var appViewModel: RouterAppViewModel
    @State private var internetViewModel: InternetViewModel

    init(destination: SidebarDestination, appViewModel: RouterAppViewModel) {
        self.destination = destination
        self._appViewModel = Bindable(appViewModel)
        self._internetViewModel = State(
            initialValue: InternetViewModel(
                rpcClient: appViewModel.rpcClient,
                toastManager: appViewModel.toastManager
            )
        )
    }

    var body: some View {
        switch destination {
        case .internetAccess:
            InternetAccessView(appViewModel: appViewModel, viewModel: internetViewModel)
        case .multiWAN:
            MultiWANView(appViewModel: appViewModel, viewModel: internetViewModel)
        case .networkMode:
            NetworkModeView(appViewModel: appViewModel, viewModel: internetViewModel)
        default:
            InternetAccessView(appViewModel: appViewModel, viewModel: internetViewModel)
        }
    }
}
