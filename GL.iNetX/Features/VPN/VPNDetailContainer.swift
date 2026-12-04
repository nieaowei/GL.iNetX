import SwiftUI

struct VPNDetailContainer: View {
    let destination: SidebarDestination
    let appViewModel: RouterAppViewModel

    var body: some View {
        switch destination {
        case .vpnDashboard:
            VPNDashboardView(appViewModel: appViewModel, viewModel: appViewModel.vpnViewModel)
        case .vpnClient:
            VPNClientView(appViewModel: appViewModel, viewModel: appViewModel.vpnViewModel)
        case .wireGuardServer:
            WireGuardServerView(appViewModel: appViewModel, viewModel: appViewModel.vpnServerViewModel)
        case .openVPNServer:
            OpenVPNServerView(appViewModel: appViewModel, viewModel: appViewModel.vpnServerViewModel)
        case .tor:
            TorView(appViewModel: appViewModel, viewModel: appViewModel.vpnServerViewModel)
        default:
            ContentUnavailableView("未知 VPN 页面", systemImage: "lock.shield")
        }
    }
}
