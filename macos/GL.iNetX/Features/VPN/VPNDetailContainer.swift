import SwiftUI

struct VPNDetailContainer: View {
    let destination: SidebarDestination
    let appViewModel: RouterAppViewModel

    var body: some View {
        switch destination {
        case .vpnDashboard:
            VPNDashboardView(appViewModel: appViewModel, viewModel: appViewModel.vpnViewModel)
        case .wireGuardClient:
            VPNClientView(appViewModel: appViewModel, viewModel: appViewModel.vpnViewModel, protocolType: .wireguard)
                .id("vpn-client-wireguard")
        case .openVPNClient:
            VPNClientView(appViewModel: appViewModel, viewModel: appViewModel.vpnViewModel, protocolType: .openvpn)
                .id("vpn-client-openvpn")
        case .wireGuardServer:
            WireGuardServerView(appViewModel: appViewModel, viewModel: appViewModel.vpnServerViewModel)
        case .openVPNServer:
            OpenVPNServerView(appViewModel: appViewModel, viewModel: appViewModel.vpnServerViewModel)
        case .tor:
            TorView(appViewModel: appViewModel, viewModel: appViewModel.vpnServerViewModel)
        default:
            ContentUnavailableView(L10n.VPN.unknownVpnPage, systemImage: "lock.shield")
        }
    }
}
