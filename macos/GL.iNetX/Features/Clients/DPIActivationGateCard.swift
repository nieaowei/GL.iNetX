import SwiftUI

struct DPIActivationGateCard: View {
    let service: DPIServiceType
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: ClientsViewModel

    @State private var agreedToTerms = false

    private var canSubmit: Bool {
        agreedToTerms && viewModel.canActivateDPI && !viewModel.isActivatingDPI
    }

    var body: some View {
        PageScrollContainer(maxWidth: .compact) {
            SectionCardView(
                title: L10n.Clients.requiresDpiBaseServiceEnabled,
                systemImage: "shield.lefthalf.filled",
                subtitle: L10n.Clients.reliesRouterSDpiSignature(service.title)
            ) {
                VStack(alignment: .leading, spacing: 14) {
                    FlowLayout(spacing: 10, lineSpacing: 8) {
                        StatusBadgeView(
                            text: viewModel.isNetworkOnlineForDPI ? L10n.Clients.wanOnline : L10n.Clients.noInternetDetected,
                            tone: viewModel.isNetworkOnlineForDPI ? .positive : .critical,
                            systemImage: viewModel.isNetworkOnlineForDPI ? "checkmark.circle" : "xmark.circle"
                        )
                        StatusBadgeView(
                            text: viewModel.isTimeSyncedForDPI ? L10n.Common.systemTimeSynced : L10n.Common.systemTimeNotSynced,
                            tone: viewModel.isTimeSyncedForDPI ? .positive : .warning,
                            systemImage: viewModel.isTimeSyncedForDPI ? "clock.badge.checkmark" : "clock.badge.exclamationmark"
                        )
                    }

                    if !viewModel.canActivateDPI {
                        InlineBannerView(
                            tone: .warning,
                            title: "",
                            message: L10n.Clients.routerMustConnectedInternetHave
                        )
                    }

                    if viewModel.systemStatus?.netnatEnabled == true {
                        InlineBannerView(
                            tone: .warning,
                            title: "",
                            message: L10n.Clients.noteNetworkAccelerationNetnatCurrently(SidebarDestination.natAcceleration.breadcrumbPath),
                            actionTitle: L10n.Clients.goToNetworkAcceleration
                        ) {
                            appViewModel.requestNavigation(to: .natAcceleration)
                        }
                    }

                    if let version = viewModel.systemStatus?.system?.dpiInfo?.libVersion, !version.isEmpty {
                        KeyValueRow(label: L10n.Common.currentSignatureVersion, value: version)
                    }

                    Toggle(
                        L10n.Clients.iUnderstandActivatingDpiSyncs,
                        isOn: $agreedToTerms
                    )
                    .fixedSize(horizontal: false, vertical: true)

                    HStack {
                        Spacer()
                        SaveActionButton(
                            title: L10n.Clients.activateBaseDpiService,
                            savingTitle: L10n.Clients.activatingUpTo60s,
                            isSaving: viewModel.isActivatingDPI,
                            isDisabled: !canSubmit
                        ) {
                            _ = await viewModel.enableDPIBaseService(
                                service: service,
                                systemInfo: appViewModel.systemInfo
                            )
                        }
                    }
                }
            }
        }
        .onAppear {
            agreedToTerms = false
        }
    }
}
