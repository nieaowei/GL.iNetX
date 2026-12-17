import SwiftUI

struct ConnectionSettingsView: View {
    @Bindable var viewModel: RouterAppViewModel
    @State private var showClearCredentialsConfirmation = false

    var body: some View {
        PageScrollContainer(maxWidth: .compact, spacing: 20) {
            headerSection

            Form {
                Section(L10n.Common.routerAddress) {
                    TextField(L10n.Connection.routerIpOrHostname, text: $viewModel.host, prompt: Text(L10n.verbatim("192.168.8.1")))
                        .onChange(of: viewModel.host) { _, _ in
                            viewModel.normalizeHostSchemeIfNeeded()
                        }

                    Toggle(L10n.Connection.useHttpsAutoTrustLan, isOn: $viewModel.useHTTPS)
                }

                Section(L10n.Connection.loginCredentialsEncryptedMacosKeychain) {
                    TextField(L10n.Common.username, text: $viewModel.username, prompt: Text(L10n.verbatim("root")))

                    LabeledContent(L10n.Common.adminPassword) {
                        RevealableSecureField(
                            L10n.Common.adminPassword,
                            text: $viewModel.password,
                            prompt: L10n.Connection.enterRouterAdminPassword,
                            roundedBorder: false
                        ) {
                            guard !isConnecting else { return }
                            Task {
                                await viewModel.connectAndSave()
                            }
                        }
                        .labelsHidden()
                    }
                }
            }
            .formStyle(.grouped)
            .scrollDisabled(true)
            .fixedSize(horizontal: false, vertical: true)

            if !viewModel.useHTTPS {
                InlineBannerView(
                    tone: .warning,
                    title: L10n.Connection.currentlyUsingPlaintextHttpConnection,
                    message: L10n.Connection.httpModeSessionTokensLuci
                )
            }

            statusFeedbackView

            HStack(spacing: 12) {
                Button {
                    Task {
                        await viewModel.connectAndSave()
                    }
                } label: {
                    HStack(spacing: 6) {
                        if case .connecting = viewModel.connectionState {
                            ProgressView()
                                .controlSize(.small)
                        }
                        Text(viewModel.connectionState.isConnected ? L10n.Connection.reconnectSave : L10n.Connection.connectSave)
                    }
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(isConnecting)

                Spacer()
            }
            .padding(.horizontal, 4)
        }
        .navigationTitle(L10n.Common.connectionSettings)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    viewModel.saveCredentialsOnly()
                } label: {
                    Label(L10n.Connection.saveToKeychainOnly, systemImage: "key.horizontal")
                }
                .disabled(isConnecting)
                .help(L10n.Connection.saveToKeychainOnly)

                if viewModel.connectionState.isConnected {
                    Button {
                        Task {
                            await viewModel.disconnect()
                        }
                    } label: {
                        Label(L10n.Common.disconnect, systemImage: "wifi.slash")
                    }
                    .help(L10n.Connection.disconnectFromRouter)
                }

                if viewModel.hasSavedCredentials {
                    Button(role: .destructive) {
                        showClearCredentialsConfirmation = true
                    } label: {
                        Label(L10n.Connection.clearKeychainCredentials, systemImage: "trash")
                    }
                    .disabled(isConnecting)
                    .help(L10n.Connection.clearSavedKeychainCredentials)
                }
            }
        }
        .confirmationDialog(
            L10n.Connection.clearSavedCredentials,
            isPresented: $showClearCredentialsConfirmation,
            titleVisibility: .visible
        ) {
            Button(L10n.Common.clearCredentials, role: .destructive) {
                Task {
                    await viewModel.clearSavedCredentials()
                }
            }
            Button(L10n.Common.cancel, role: .cancel) {}
        } message: {
            Text(L10n.Connection.removesSavedRouterAddressUsername)
        }
    }

    private var isConnecting: Bool {
        if case .connecting = viewModel.connectionState {
            return true
        }
        return false
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L10n.Connection.routerConnectionSettings)
                .font(.title2.weight(.semibold))
            Text(L10n.Connection.supportsGlInet4X)
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var statusFeedbackView: some View {
        switch viewModel.connectionState {
        case .error(let message):
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .font(.callout)
                .foregroundStyle(.red)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
        case .connected:
            Label(L10n.Common.connectedTo(viewModel.host), systemImage: "checkmark.circle.fill")
                .font(.callout)
                .foregroundStyle(.green)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.green.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
        default:
            if let message = viewModel.statusBannerMessage {
                Label(message, systemImage: "info.circle.fill")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
            }
        }
    }
}
