import SwiftUI

struct SwitchButtonView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: SystemAdminViewModel

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingSwitchButton && !viewModel.hasLoadedSwitchButton,
            errorMessage: viewModel.hasLoadedSwitchButton ? nil : viewModel.switchButtonErrorMessage,
            loadingMessage: "正在加载物理开关配置...",
            retryAction: {
                await viewModel.loadSwitchButton(
                    systemInfo: appViewModel.systemInfo,
                    systemMode: appViewModel.overview?.systemMode
                )
            }
        ) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    switchMappingCard
                }
                .padding(24)
            }
        }
        .navigationTitle("物理开关映射")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    Task {
                        await viewModel.loadSwitchButton(
                            systemInfo: appViewModel.systemInfo,
                            systemMode: appViewModel.overview?.systemMode
                        )
                    }
                } label: {
                    Label("刷新", systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.isLoadingSwitchButton)
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            await viewModel.loadSwitchButton(
                systemInfo: appViewModel.systemInfo,
                systemMode: appViewModel.overview?.systemMode
            )
        }
        .confirmationDialog(
            "开关状态同步确认",
            isPresented: Binding(
                get: { viewModel.pendingSyncConfirmation != nil },
                set: { if !$0 { viewModel.cancelSwitchButtonSync() } }
            ),
            titleVisibility: .visible
        ) {
            Button("立即同步当前拨动开关状态") {
                Task { await viewModel.confirmSwitchButtonSync(sync: true) }
            }
            Button("仅保存映射（不同步状态）") {
                Task { await viewModel.confirmSwitchButtonSync(sync: false) }
            }
            Button("取消", role: .cancel) {
                viewModel.cancelSwitchButtonSync()
            }
        } message: {
            Text("当前拨动开关物理位置与目标服务的运行状态不一致。是否立即将目标服务状态同步至物理开关当前位置？")
        }
    }

    private var reloadTrigger: SystemAdminReloadTrigger {
        SystemAdminReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo,
            hasUSBPowerPlugin: appViewModel.hasUSBPowerPlugin
        )
    }

    private var selectedFuncItem: SwitchButtonFuncItem? {
        viewModel.switchFuncs.first(where: { $0.funcName == viewModel.selectedSwitchFuncDraft })
    }

    private var switchMappingCard: some View {
        SectionCardView(
            title: "侧面物理拨动开关设置",
            systemImage: "switch.2",
            subtitle: "为机身物理拨动开关（\(appViewModel.systemInfo?.hardwareFeature?.switchButton ?? "gpio-465")）绑定快捷控制功能"
        ) {
            VStack(alignment: .leading, spacing: 14) {
                KeyValueRow(
                    label: "当前绑定功能",
                    value: viewModel.displayLabel(forSwitchFunc: viewModel.switchConfig.funcName)
                )
                if let activeSub = viewModel.switchConfig.subFunc, !activeSub.isEmpty {
                    KeyValueRow(
                        label: "当前子功能",
                        value: viewModel.displayLabel(
                            forSwitchSubFunc: activeSub,
                            parentFunc: viewModel.switchConfig.funcName
                        )
                    )
                }

                if let mode = viewModel.currentRouterMode ?? appViewModel.overview?.systemMode, mode != 0 {
                    StatusBadgeView(
                        text: "当前处于非路由模式（AP / 中继 / WDS），仅支持绑定 Wi-Fi 或 LED 开关",
                        tone: .warning,
                        systemImage: "info.circle"
                    )
                }

                Divider()

                Picker("目标功能", selection: $viewModel.selectedSwitchFuncDraft) {
                    Text(viewModel.displayLabel(forSwitchFunc: "none")).tag("none")
                    ForEach(viewModel.switchFuncs) { item in
                        Text(viewModel.displayLabel(forSwitchFunc: item.funcName)).tag(item.funcName)
                    }
                }
                .onChange(of: viewModel.selectedSwitchFuncDraft) { _, newFunc in
                    viewModel.selectedSwitchSubFuncDraft = viewModel.normalizedSubFunc(
                        for: newFunc,
                        candidate: viewModel.selectedSwitchSubFuncDraft
                    )
                }

                if let subFuncs = selectedFuncItem?.subFunc, !subFuncs.isEmpty {
                    Picker(
                        "子功能 / 隧道",
                        selection: Binding(
                            get: {
                                if let current = viewModel.selectedSwitchSubFuncDraft,
                                   subFuncs.contains(where: { $0.funcName == current }) {
                                    return current
                                }
                                return subFuncs.first?.funcName ?? ""
                            },
                            set: { viewModel.selectedSwitchSubFuncDraft = $0 }
                        )
                    ) {
                        ForEach(subFuncs) { sub in
                            Text(
                                viewModel.displayLabel(
                                    forSwitchSubFunc: sub.funcName,
                                    parentFunc: viewModel.selectedSwitchFuncDraft
                                )
                            )
                            .tag(sub.funcName)
                        }
                    }
                }

                if viewModel.selectedSwitchFuncDraft == "repeater" && viewModel.savedRepeaterAPs.isEmpty {
                    StatusBadgeView(
                        text: "提示：当前尚未保存任何中继 Wi-Fi 热点，启用中继开关前请先在“互联网 → 中继”中添加配置",
                        tone: .warning,
                        systemImage: "exclamationmark.triangle"
                    )
                }

                HStack {
                    Spacer()
                    SaveActionButton(
                        title: "应用",
                        isSaving: viewModel.isSavingSwitchButton
                    ) {
                        await viewModel.applySwitchButton(
                            funcName: viewModel.selectedSwitchFuncDraft,
                            subFunc: viewModel.selectedSwitchSubFuncDraft
                        )
                    }
                }
            }
        }
    }
}
