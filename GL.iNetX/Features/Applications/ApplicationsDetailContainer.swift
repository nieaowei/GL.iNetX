import SwiftUI

struct ApplicationsDetailContainer: View {
    let destination: SidebarDestination
    let appViewModel: RouterAppViewModel

    var body: some View {
        switch destination {
        case .adGuardHome:
            AdGuardHomeView(appViewModel: appViewModel, viewModel: appViewModel.applicationsViewModel)
        case .tailscale:
            TailscaleView(appViewModel: appViewModel, viewModel: appViewModel.applicationsViewModel)
        case .zeroTier:
            ZeroTierView(appViewModel: appViewModel, viewModel: appViewModel.applicationsViewModel)
        case .networkStorage:
            NetworkStorageView(appViewModel: appViewModel, viewModel: appViewModel.applicationsViewModel)
        case .dynamicDNS:
            DDNSView(appViewModel: appViewModel, viewModel: appViewModel.applicationsM3cViewModel)
        case .goodCloud:
            GoodCloudView(appViewModel: appViewModel, viewModel: appViewModel.applicationsM3cViewModel)
        case .plugins:
            PluginsView(appViewModel: appViewModel, viewModel: appViewModel.applicationsM3cViewModel)
        case .sdk4Plugin(let entry):
            SDK4PluginView(entry: entry, appViewModel: appViewModel, viewModel: appViewModel.applicationsM3cViewModel)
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
