import SwiftUI

struct SystemDetailContainer: View {
    let destination: SidebarDestination
    let appViewModel: RouterAppViewModel

    var body: some View {
        switch destination {
        case .overview:
            SystemOverviewView(
                viewModel: appViewModel,
                adminViewModel: appViewModel.systemAdminViewModel,
                dashboardViewModel: appViewModel.systemOverviewDashboardViewModel
            )
        case .upgrade:
            FirmwareUpgradeView(appViewModel: appViewModel, viewModel: appViewModel.systemAdminViewModel)
        case .adminPassword:
            AdminPasswordView(appViewModel: appViewModel, viewModel: appViewModel.systemAdminViewModel)
        case .timezone:
            TimezoneSettingsView(appViewModel: appViewModel, viewModel: appViewModel.systemAdminViewModel)
        case .timedTask:
            TimedTaskView(appViewModel: appViewModel, viewModel: appViewModel.systemAdminViewModel)
        case .switchButton:
            SwitchButtonView(appViewModel: appViewModel, viewModel: appViewModel.systemAdminViewModel)
        case .connectionSettings:
            ConnectionSettingsView(viewModel: appViewModel)
        case .logView:
            SystemLogView(appViewModel: appViewModel, viewModel: appViewModel.systemAdminViewModel)
        case .securityScan:
            SecurityScanView(appViewModel: appViewModel, viewModel: appViewModel.systemAdminViewModel)
        case .reset:
            ResetAndRebootView(appViewModel: appViewModel, viewModel: appViewModel.systemAdminViewModel)
        case .advancedLuCI:
            LuCIContainerView(appViewModel: appViewModel, title: L10n.Common.advancedSettingsLuci, subpath: nil)
        default:
            SystemOverviewView(
                viewModel: appViewModel,
                adminViewModel: appViewModel.systemAdminViewModel,
                dashboardViewModel: appViewModel.systemOverviewDashboardViewModel
            )
        }
    }
}
