import SwiftUI

struct EasyMeshOnboardingSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var viewModel: WirelessViewModel

    @State private var selectedMACs: Set<String> = []

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(L10n.Wireless.EasyMesh.addEasymeshSubNode)
                    .font(.title3.weight(.semibold))
                Spacer()
                StatusBadgeView(
                    text: scanStatusText,
                    tone: scanStatusTone
                )
            }

            Text(L10n.Wireless.EasyMesh.makeSureGlInetMesh)
                .font(.callout)
                .foregroundStyle(.secondary)

            if let errorMessage = viewModel.onboardingErrorMessage, !errorMessage.isEmpty {
                Text(errorMessage)
                    .font(.callout)
                    .foregroundStyle(.red)
            }

            Group {
                if viewModel.isScanningOnboarding && viewModel.onboardingScannedNodes.isEmpty {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text(L10n.Wireless.EasyMesh.scanningNearbyEasymeshNodes)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 140)
                } else if viewModel.onboardingScannedNodes.isEmpty {
                    ContentUnavailableView {
                        Label(L10n.Wireless.EasyMesh.noNodesFoundToAdd, systemImage: "antenna.radiowaves.left.and.right.slash")
                    } description: {
                        Text(L10n.Wireless.EasyMesh.checkSubNodeSPower)
                    }
                    .frame(maxWidth: .infinity, minHeight: 140)
                } else {
                    List(viewModel.onboardingScannedNodes) { node in
                        HStack {
                            Toggle(
                                isOn: Binding(
                                    get: { selectedMACs.contains(node.mac) },
                                    set: { checked in
                                        if checked {
                                            selectedMACs.insert(node.mac)
                                        } else {
                                            selectedMACs.remove(node.mac)
                                        }
                                    }
                                )
                            ) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(node.displayName)
                                        .font(.body.weight(.medium))
                                    HStack(spacing: 12) {
                                        Text(L10n.verbatim("MAC: \(node.mac)"))
                                            .monospaced()
                                        if let model = node.model, !model.isEmpty {
                                            Text(L10n.Wireless.EasyMesh.model(model))
                                        }
                                        if let signal = node.signal {
                                            Text(L10n.Wireless.EasyMesh.signalDbm(signal))
                                                .monospacedDigit()
                                        }
                                    }
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                }
                            }
                            .toggleStyle(.checkbox)
                        }
                    }
                    .frame(minHeight: 160, maxHeight: 240)
                }
            }

            HStack {
                Button(L10n.Common.rescan) {
                    selectedMACs.removeAll()
                    viewModel.startOnboardingScan()
                }
                .buttonStyle(.bordered)
                .disabled(viewModel.isScanningOnboarding || viewModel.isAddingNodes)

                Spacer()

                Button(L10n.Common.close) {
                    viewModel.cancelOnboardingScan()
                    dismiss()
                }
                .buttonStyle(.bordered)
                .keyboardShortcut(.cancelAction)

                SaveActionButton(
                    title: L10n.Wireless.EasyMesh.addSelectedPeers(selectedMACs.count),
                    savingTitle: L10n.Wireless.EasyMesh.adding,
                    isSaving: viewModel.isAddingNodes,
                    isDisabled: selectedMACs.isEmpty
                ) {
                    let ok = await viewModel.addNodes(macs: Array(selectedMACs))
                    if ok {
                        viewModel.cancelOnboardingScan()
                        dismiss()
                    }
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(minWidth: 520, minHeight: 380)
        .onAppear {
            viewModel.startOnboardingScan()
        }
        .onDisappear {
            viewModel.cancelOnboardingScan()
        }
    }

    private var scanStatusText: String {
        switch viewModel.onboardingScanStatus.lowercased() {
        case "scanning": return L10n.Wireless.EasyMesh.scanning
        case "succ": return L10n.Wireless.EasyMesh.scanComplete
        case "failed": return L10n.Wireless.EasyMesh.scanFailed
        case "timeout": return L10n.Wireless.EasyMesh.scanTimedOut
        case "disabled": return L10n.Wireless.EasyMesh.meshDisabled
        default: return L10n.Wireless.ready
        }
    }

    private var scanStatusTone: StatusBadgeView.StatusTone {
        switch viewModel.onboardingScanStatus.lowercased() {
        case "scanning": return .accent
        case "succ": return .positive
        case "failed", "timeout": return .critical
        default: return .neutral
        }
    }
}
