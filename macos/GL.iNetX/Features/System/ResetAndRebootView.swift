import SwiftUI

struct ResetAndRebootView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: SystemAdminViewModel

    @State private var showRebootConfirm = false
    @State private var showResetFirstConfirm = false
    @State private var showResetSecondConfirm = false

    var body: some View {
        PageScrollContainer(maxWidth: .compact, spacing: 18) {
            if viewModel.isWaitingForRebootRecovery
                || viewModel.rebootRecoverySucceeded
                || viewModel.rebootRecoveryTimeoutMessage != nil {
                recoveryStatusCard
            }

            rebootCard
            factoryResetCard
        }
        .navigationTitle(L10n.Common.rebootReset)
        .onChange(of: appViewModel.connectionState.isConnected) { _, isConnected in
            if isConnected && !viewModel.isWaitingForRebootRecovery {
                viewModel.stopPingPolling()
            }
        }
        .onDisappear {
            appViewModel.isAwaitingRebootRecovery = false
            viewModel.stopPingPolling()
        }
        .confirmationDialog(
            L10n.System.Reset.rebootRouterQuestion,
            isPresented: $showRebootConfirm,
            titleVisibility: .visible
        ) {
            Button(L10n.System.Reset.rebootNow, role: .destructive) {
                Task { await viewModel.rebootRouter(appViewModel: appViewModel) }
            }
            Button(L10n.Common.cancel, role: .cancel) {}
        } message: {
            Text(L10n.System.Reset.allNetworkWifiConnectionsWill)
        }
        .confirmationDialog(
            L10n.System.Reset.warningFactoryReset,
            isPresented: $showResetFirstConfirm,
            titleVisibility: .visible
        ) {
            Button(L10n.Common.continueAction, role: .destructive) {
                showResetSecondConfirm = true
            }
            Button(L10n.Common.cancel, role: .cancel) {}
        } message: {
            Text(L10n.System.Reset.factoryResetWillEraseAll)
        }
        .confirmationDialog(
            L10n.System.Reset.finalConfirmationFactoryResetNow,
            isPresented: $showResetSecondConfirm,
            titleVisibility: .visible
        ) {
            Button(L10n.System.Reset.factoryReset, role: .destructive) {
                Task { await viewModel.resetFirmware(appViewModel: appViewModel) }
            }
            Button(L10n.Common.cancel, role: .cancel) {}
        } message: {
            Text(L10n.System.Reset.actionCannotUndoneDoNot)
        }
    }

    private var rebootCard: some View {
        SectionCardView(
            title: L10n.System.Reset.rebootRouter,
            systemImage: "arrow.clockwise.circle",
            subtitle: L10n.System.Reset.restartRouterOsWhileKeeping
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    StatusBadgeView(
                        text: appViewModel.connectionState.label,
                        tone: appViewModel.connectionState.isConnected ? .positive : .neutral
                    )
                    Spacer()
                }

                Text(L10n.System.Reset.rebootRouterIfPerformanceSlows)
                    .font(.callout)
                    .foregroundStyle(.secondary)

                HStack {
                    Spacer()
                    Button(role: .destructive) {
                        showRebootConfirm = true
                    } label: {
                        if viewModel.isRebootingRouter {
                            HStack(spacing: 6) {
                                ProgressView().controlSize(.small)
                                Text(L10n.System.Reset.sendingRebootCommand)
                            }
                        } else {
                            Label(L10n.System.Reset.rebootRouter, systemImage: "power")
                        }
                    }
                    .buttonStyle(.bordered)
                    .tint(.orange)
                    .disabled(viewModel.isRebootingRouter || viewModel.isResettingFirmware)
                }
            }
        }
    }

    private var factoryResetCard: some View {
        SectionCardView(
            title: L10n.Common.factoryReset,
            systemImage: "exclamationmark.triangle",
            subtitle: L10n.System.Reset.restoreAllFirmwareSettingsFactory
        ) {
            VStack(alignment: .leading, spacing: 14) {
                InlineBannerView(
                    tone: .critical,
                    title: L10n.System.Reset.highRiskAction,
                    message: L10n.System.Reset.erasesAllUserSettingsPasswords
                )

                Text(L10n.System.Reset.afterFactoryResetAdminPassword)
                    .font(.callout)
                    .foregroundStyle(.secondary)

                HStack {
                    Spacer()
                    Button(role: .destructive) {
                        showResetFirstConfirm = true
                    } label: {
                        if viewModel.isResettingFirmware {
                            HStack(spacing: 6) {
                                ProgressView().controlSize(.small)
                                Text(L10n.System.resettingToFactoryDefaults)
                            }
                        } else {
                            Label(L10n.Common.factoryReset, systemImage: "trash.circle")
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                    .disabled(viewModel.isRebootingRouter || viewModel.isResettingFirmware)
                }
            }
        }
    }

    private var recoveryStatusCard: some View {
        let cardTitle: String = {
            if viewModel.rebootRecoverySucceeded {
                return L10n.System.Reset.routerIsRespondingAgain
            }
            if viewModel.rebootRecoveryTimeoutMessage != nil {
                return L10n.System.Reset.routerRecoveryTimedOut
            }
            return L10n.System.Reset.waitingForRouterToReboot
        }()

        let cardIcon: String = {
            if viewModel.rebootRecoverySucceeded {
                return "checkmark.circle.fill"
            }
            if viewModel.rebootRecoveryTimeoutMessage != nil {
                return "exclamationmark.triangle.fill"
            }
            return "antenna.radiowaves.left.and.right"
        }()

        return SectionCardView(
            title: cardTitle,
            systemImage: cardIcon,
            subtitle: L10n.System.Reset.autoDetectingRouterOnlineStatus
        ) {
            VStack(alignment: .leading, spacing: 12) {
                if viewModel.rebootRecoverySucceeded {
                    Text(L10n.System.Reset.routerBackOnlineGoConnection)
                        .font(.callout)
                        .foregroundStyle(.green)

                    Button(L10n.Common.goToConnectionSettings) {
                        appViewModel.requestNavigation(to: .connectionSettings)
                    }
                    .buttonStyle(.borderedProminent)
                } else if let timeoutMsg = viewModel.rebootRecoveryTimeoutMessage {
                    Text(timeoutMsg)
                        .font(.callout)
                        .foregroundStyle(.orange)

                    Button(L10n.Common.goToConnectionSettings) {
                        appViewModel.requestNavigation(to: .connectionSettings)
                    }
                    .buttonStyle(.bordered)
                } else {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text(viewModel.resetRebootActionLabel ?? L10n.System.Reset.waitingDeviceRebootRestoreNetwork)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}
