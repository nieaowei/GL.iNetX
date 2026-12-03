import SwiftUI

struct SystemDetailContainer: View {
    let destination: SidebarDestination
    @Bindable var appViewModel: RouterAppViewModel
    @State private var adminViewModel: SystemAdminViewModel

    init(destination: SidebarDestination, appViewModel: RouterAppViewModel) {
        self.destination = destination
        self._appViewModel = Bindable(appViewModel)
        self._adminViewModel = State(
            initialValue: SystemAdminViewModel(
                rpcClient: appViewModel.rpcClient,
                toastManager: appViewModel.toastManager
            )
        )
    }

    var body: some View {
        switch destination {
        case .overview:
            SystemOverviewView(viewModel: appViewModel, adminViewModel: adminViewModel)
        case .upgrade:
            FirmwareUpgradeView(appViewModel: appViewModel, viewModel: adminViewModel)
        case .adminPassword:
            AdminPasswordView(appViewModel: appViewModel, viewModel: adminViewModel)
        case .timezone:
            TimezoneSettingsView(appViewModel: appViewModel, viewModel: adminViewModel)
        case .timedTask:
            TimedTaskView(appViewModel: appViewModel, viewModel: adminViewModel)
        case .switchButton:
            SwitchButtonView(appViewModel: appViewModel, viewModel: adminViewModel)
        case .connectionSettings:
            ConnectionSettingsView(viewModel: appViewModel)
        case .logView:
            SystemLogView(appViewModel: appViewModel, viewModel: adminViewModel)
        case .securityScan:
            SecurityScanView(appViewModel: appViewModel, viewModel: adminViewModel)
        case .reset:
            ResetAndRebootView(appViewModel: appViewModel, viewModel: adminViewModel)
        case .advancedLuCI:
            LuCIContainerView(appViewModel: appViewModel, title: "高级设置 (LuCI)", subpath: nil)
        default:
            SystemOverviewView(viewModel: appViewModel, adminViewModel: adminViewModel)
        }
    }
}
