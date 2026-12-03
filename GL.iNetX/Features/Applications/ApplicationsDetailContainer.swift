import SwiftUI

struct ApplicationsDetailContainer: View {
    let destination: SidebarDestination
    @Bindable var appViewModel: RouterAppViewModel
    @State private var appsViewModel: ApplicationsViewModel
    @State private var appsM3cViewModel: ApplicationsM3cViewModel

    init(destination: SidebarDestination, appViewModel: RouterAppViewModel) {
        self.destination = destination
        self._appViewModel = Bindable(appViewModel)
        self._appsViewModel = State(
            initialValue: ApplicationsViewModel(
                rpcClient: appViewModel.rpcClient,
                toastManager: appViewModel.toastManager
            )
        )
        self._appsM3cViewModel = State(
            initialValue: ApplicationsM3cViewModel(
                rpcClient: appViewModel.rpcClient,
                toastManager: appViewModel.toastManager
            )
        )
    }

    var body: some View {
        switch destination {
        case .adGuardHome:
            AdGuardHomeView(appViewModel: appViewModel, viewModel: appsViewModel)
        case .tailscale:
            TailscaleView(appViewModel: appViewModel, viewModel: appsViewModel)
        case .zeroTier:
            ZeroTierView(appViewModel: appViewModel, viewModel: appsViewModel)
        case .networkStorage:
            NetworkStorageView(appViewModel: appViewModel, viewModel: appsViewModel)
        case .dynamicDNS:
            DDNSView(appViewModel: appViewModel, viewModel: appsM3cViewModel)
        case .goodCloud:
            GoodCloudView(appViewModel: appViewModel, viewModel: appsM3cViewModel)
        case .plugins:
            PluginsView(appViewModel: appViewModel, viewModel: appsM3cViewModel)
        case .sdk4Plugin(let entry):
            SDK4PluginView(entry: entry, appViewModel: appViewModel, viewModel: appsM3cViewModel)
        default:
            ContentUnavailableView(
                destination.title,
                systemImage: destination.systemImage,
                description: Text("该功能模块属于“\(destination.category.title)”分类。")
            )
            .navigationTitle(destination.title)
        }
    }
}
