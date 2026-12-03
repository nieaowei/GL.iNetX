import SwiftUI

struct ClientsReloadTrigger: Equatable, Sendable {
    let connectionState: ConnectionState
    let systemInfo: SystemInfoResponse?
}

struct ClientsPollingTrigger: Equatable, Sendable {
    let connectionState: ConnectionState
    let systemInfo: SystemInfoResponse?
    let isAutoRefreshEnabled: Bool
}

struct ClientsDetailContainer: View {
    let destination: SidebarDestination
    @Bindable var appViewModel: RouterAppViewModel
    @State private var clientsViewModel: ClientsViewModel

    init(destination: SidebarDestination, appViewModel: RouterAppViewModel) {
        self.destination = destination
        self._appViewModel = Bindable(appViewModel)
        self._clientsViewModel = State(
            initialValue: ClientsViewModel(
                rpcClient: appViewModel.rpcClient,
                toastManager: appViewModel.toastManager
            )
        )
    }

    var body: some View {
        switch destination {
        case .clients:
            ClientsListView(appViewModel: appViewModel, viewModel: clientsViewModel)
        case .flowStatistics:
            FlowStatisticsView(appViewModel: appViewModel, viewModel: clientsViewModel)
        case .parentalControl:
            ParentalControlView(appViewModel: appViewModel, viewModel: clientsViewModel)
        case .contentProtection:
            ContentProtectionView(appViewModel: appViewModel, viewModel: clientsViewModel)
        default:
            ClientsListView(appViewModel: appViewModel, viewModel: clientsViewModel)
        }
    }
}
