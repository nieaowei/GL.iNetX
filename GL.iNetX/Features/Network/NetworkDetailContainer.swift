import SwiftUI

struct NetworkDetailContainer: View {
    let destination: SidebarDestination
    @Bindable var appViewModel: RouterAppViewModel
    @State private var f29ViewModel: NetworkF29ViewModel
    @State private var f210ViewModel: NetworkF210ViewModel
    @State private var f211ViewModel: NetworkF211ViewModel

    init(destination: SidebarDestination, appViewModel: RouterAppViewModel) {
        self.destination = destination
        self._appViewModel = Bindable(appViewModel)
        self._f29ViewModel = State(
            initialValue: NetworkF29ViewModel(
                rpcClient: appViewModel.rpcClient,
                toastManager: appViewModel.toastManager
            )
        )
        self._f210ViewModel = State(
            initialValue: NetworkF210ViewModel(
                rpcClient: appViewModel.rpcClient,
                toastManager: appViewModel.toastManager
            )
        )
        self._f211ViewModel = State(
            initialValue: NetworkF211ViewModel(
                rpcClient: appViewModel.rpcClient,
                toastManager: appViewModel.toastManager
            )
        )
    }

    var body: some View {
        switch destination {
        case .vlan:
            VLANSettingsView(appViewModel: appViewModel, viewModel: f29ViewModel)
        case .dns:
            DNSSettingsView(appViewModel: appViewModel, viewModel: f29ViewModel)
        case .ethernetPorts:
            EthernetPortsView(appViewModel: appViewModel, viewModel: f210ViewModel)
        case .firewall:
            FirewallView(appViewModel: appViewModel, viewModel: f210ViewModel)
        case .acl:
            ACLView(appViewModel: appViewModel, viewModel: f210ViewModel)
        case .managementControl:
            ManagementControlView(appViewModel: appViewModel, viewModel: f210ViewModel)
        case .upnp:
            UPnPSettingsView(appViewModel: appViewModel, viewModel: f211ViewModel)
        case .ipv6:
            IPv6SettingsView(appViewModel: appViewModel, viewModel: f211ViewModel)
        case .igmp:
            IGMPSettingsView(appViewModel: appViewModel, viewModel: f211ViewModel)
        case .edgeRouter:
            EdgeRouterView(appViewModel: appViewModel, viewModel: f211ViewModel)
        case .natAcceleration:
            NATAccelerationView(appViewModel: appViewModel, viewModel: f211ViewModel)
        case .natAdvanced:
            NATAdvancedView(appViewModel: appViewModel, viewModel: f211ViewModel)
        case .qos:
            QoSSettingsView(appViewModel: appViewModel, viewModel: f211ViewModel)
        case .sqm:
            SQMSettingsView(appViewModel: appViewModel, viewModel: f211ViewModel)
        case .networkQuality:
            NetworkQualityView(appViewModel: appViewModel, viewModel: f211ViewModel)
        default:
            EmptyView()
        }
    }
}
