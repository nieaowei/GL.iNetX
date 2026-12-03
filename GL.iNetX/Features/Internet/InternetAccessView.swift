import SwiftUI

struct InternetAccessView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: InternetViewModel

    private var hasAnyData: Bool {
        viewModel.cableStatus != nil || viewModel.repeaterStatus != nil || viewModel.tetheringStatus != nil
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
            retryAction: {
                await viewModel.loadInternetAccess(systemInfo: appViewModel.systemInfo)
            }
        ) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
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
                .padding(24)
            }
        }
        .navigationTitle("互联网接入")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    Task {
                        await viewModel.loadInternetAccess(systemInfo: appViewModel.systemInfo)
                    }
                } label: {
                    Label("刷新", systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.isLoading)
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            await viewModel.loadInternetAccess(systemInfo: appViewModel.systemInfo)
        }
    }
}
