import SwiftUI

struct NetworkDetailContainer: View {
    let destination: SidebarDestination
    let appViewModel: RouterAppViewModel

    var body: some View {
        switch destination {
        case .vlan:
            VLANSettingsView(appViewModel: appViewModel, viewModel: appViewModel.networkF29ViewModel, mode: .subnets)
                .id("lan-subnets")
        case .staticIPReservation:
            VLANSettingsView(appViewModel: appViewModel, viewModel: appViewModel.networkF29ViewModel, mode: .staticBinds)
                .id("lan-static-binds")
        case .dns:
            DNSSettingsView(appViewModel: appViewModel, viewModel: appViewModel.networkF29ViewModel)
        case .ethernetPorts:
            EthernetPortsView(appViewModel: appViewModel, viewModel: appViewModel.networkF210ViewModel)
        case .firewall:
            FirewallView(appViewModel: appViewModel, viewModel: appViewModel.networkF210ViewModel)
        case .openPorts:
            OpenPortsView(appViewModel: appViewModel, viewModel: appViewModel.networkF210ViewModel)
        case .acl:
            ACLView(appViewModel: appViewModel, viewModel: appViewModel.networkF210ViewModel)
        case .managementControl:
            ManagementControlView(appViewModel: appViewModel, viewModel: appViewModel.networkF210ViewModel)
        case .natAndUPnP:
            NATAndUPnPView(appViewModel: appViewModel, viewModel: appViewModel.networkF211ViewModel)
        case .ipv6:
            IPv6SettingsView(appViewModel: appViewModel, viewModel: appViewModel.networkF211ViewModel)
        case .igmp:
            IGMPSettingsView(appViewModel: appViewModel, viewModel: appViewModel.networkF211ViewModel)
        case .natAcceleration:
            NATAccelerationView(appViewModel: appViewModel, viewModel: appViewModel.networkF211ViewModel)
        case .qos:
            QoSSettingsView(appViewModel: appViewModel, viewModel: appViewModel.networkF211ViewModel)
        case .sqm:
            SQMSettingsView(appViewModel: appViewModel, viewModel: appViewModel.networkF211ViewModel)
        case .networkQuality:
            NetworkQualityView(appViewModel: appViewModel, viewModel: appViewModel.networkF211ViewModel)
        default:
            EmptyView()
        }
    }
}
