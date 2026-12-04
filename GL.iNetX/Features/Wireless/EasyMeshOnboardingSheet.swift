import SwiftUI

struct EasyMeshOnboardingSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var viewModel: WirelessViewModel

    @State private var selectedMACs: Set<String> = []

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("添加 EasyMesh 子节点")
                    .font(.title3.weight(.semibold))
                Spacer()
                StatusBadgeView(
                    text: scanStatusText,
                    tone: scanStatusTone
                )
            }

            Text("请确保待添加的 GL.iNet Mesh 子节点已通电并处于可配对状态。")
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
                        Text("正在扫描附近 EasyMesh 节点...")
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 140)
                } else if viewModel.onboardingScannedNodes.isEmpty {
                    ContentUnavailableView {
                        Label("暂未发现可添加节点", systemImage: "antenna.radiowaves.left.and.right.slash")
                    } description: {
                        Text("请检查子节点电源及距离，然后点击重新扫描。")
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
                                        Text("MAC: \(node.mac)")
                                            .monospaced()
                                        if let model = node.model, !model.isEmpty {
                                            Text("型号: \(model)")
                                        }
                                        if let signal = node.signal {
                                            Text("信号: \(signal) dBm")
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
                Button("重新扫描") {
                    selectedMACs.removeAll()
                    viewModel.startOnboardingScan()
                }
                .buttonStyle(.bordered)
                .disabled(viewModel.isScanningOnboarding || viewModel.isAddingNodes)

                Spacer()

                Button("关闭") {
                    viewModel.cancelOnboardingScan()
                    dismiss()
                }
                .buttonStyle(.bordered)
                .keyboardShortcut(.cancelAction)

                SaveActionButton(
                    title: "添加选中节点 (\(selectedMACs.count))",
                    savingTitle: "正在添加...",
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
        case "scanning": return "扫描中"
        case "succ": return "扫描完成"
        case "failed": return "扫描失败"
        case "timeout": return "扫描超时"
        case "disabled": return "Mesh 未启用"
        default: return "就绪"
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
