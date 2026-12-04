import SwiftUI

struct VPNDetailContainer: View {
    let destination: SidebarDestination
    @Bindable var appViewModel: RouterAppViewModel
    @State private var vpnViewModel: VPNViewModel
    @State private var serverViewModel: VPNServerViewModel

    init(destination: SidebarDestination, appViewModel: RouterAppViewModel) {
        self.destination = destination
        self._appViewModel = Bindable(appViewModel)
        self._vpnViewModel = State(
            initialValue: VPNViewModel(
                rpcClient: appViewModel.rpcClient,
                toastManager: appViewModel.toastManager
            )
        )
        self._serverViewModel = State(
            initialValue: VPNServerViewModel(
                rpcClient: appViewModel.rpcClient,
                toastManager: appViewModel.toastManager
            )
        )
    }

    var body: some View {
        switch destination {
        case .vpnDashboard:
            VPNDashboardView(appViewModel: appViewModel, viewModel: vpnViewModel)
        case .vpnClient:
            VPNClientView(appViewModel: appViewModel, viewModel: vpnViewModel)
        case .wireGuardServer:
            WireGuardServerView(appViewModel: appViewModel, viewModel: serverViewModel)
        case .openVPNServer:
            OpenVPNServerView(appViewModel: appViewModel, viewModel: serverViewModel)
        case .tor:
            TorView(appViewModel: appViewModel, viewModel: serverViewModel)
        default:
            ContentUnavailableView("未知 VPN 页面", systemImage: "lock.shield")
        }
    }
}
