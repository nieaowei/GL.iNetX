import SwiftUI

struct InternetAccessView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: InternetViewModel

    private var hasAnyData: Bool {
        viewModel.cableStatus != nil || viewModel.repeaterStatus != nil || viewModel.tetheringStatus != nil
    }

    private var hasVisibleSection: Bool {
        !viewModel.visibleCableWANs(systemInfo: appViewModel.systemInfo).isEmpty
            || viewModel.isRepeaterSupported(systemInfo: appViewModel.systemInfo)
            || viewModel.isTetheringSupported(systemInfo: appViewModel.systemInfo)
            || (viewModel.isModemSectionSupported(systemInfo: appViewModel.systemInfo) && viewModel.shouldShowUSBModemSection)
    }

    private var reloadTrigger: InternetReloadTrigger {
        InternetReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoading && !hasAnyData,
            errorMessage: hasAnyData ? nil : viewModel.errorMessage,
            isEmpty: !hasVisibleSection,
            emptyTitle: L10n.Internet.noAvailableInternetAccessMethods,
            emptySystemImage: "globe",
            emptyDescription: L10n.Internet.noAvailableWanAccessModule,
            retryAction: {
                await viewModel.loadInternetAccess(systemInfo: appViewModel.systemInfo)
            }
        ) {
            PageScrollContainer(maxWidth: .standard) {
                if !viewModel.visibleCableWANs(systemInfo: appViewModel.systemInfo).isEmpty {
                    CableWANSectionView(appViewModel: appViewModel, viewModel: viewModel)
                }

                if viewModel.isRepeaterSupported(systemInfo: appViewModel.systemInfo) {
                    RepeaterSectionView(appViewModel: appViewModel, viewModel: viewModel)
                }

                if viewModel.isTetheringSupported(systemInfo: appViewModel.systemInfo) {
                    TetheringSectionView(viewModel: viewModel)
                }

                if viewModel.isModemSectionSupported(systemInfo: appViewModel.systemInfo)
                    && viewModel.shouldShowUSBModemSection {
                    ModemSectionView(appViewModel: appViewModel, viewModel: viewModel)
                }
            }
        }
        .navigationTitle(L10n.Common.internetAccess)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                ToolbarRefreshControls(isRefreshing: viewModel.isLoading) {
                    await viewModel.loadInternetAccess(systemInfo: appViewModel.systemInfo)
                }
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            await viewModel.loadInternetAccess(systemInfo: appViewModel.systemInfo)
        }
    }
}
