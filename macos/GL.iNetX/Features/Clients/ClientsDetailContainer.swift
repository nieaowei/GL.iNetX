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
    let appViewModel: RouterAppViewModel

    var body: some View {
        switch destination {
        case .clients:
            ClientsListView(appViewModel: appViewModel, viewModel: appViewModel.clientsViewModel)
        case .flowStatistics:
            FlowStatisticsView(appViewModel: appViewModel, viewModel: appViewModel.clientsViewModel)
        case .parentalControl:
            ParentalControlView(appViewModel: appViewModel, viewModel: appViewModel.clientsViewModel)
        case .contentProtection:
            ContentProtectionView(appViewModel: appViewModel, viewModel: appViewModel.clientsViewModel)
        default:
            ClientsListView(appViewModel: appViewModel, viewModel: appViewModel.clientsViewModel)
        }
    }
}
