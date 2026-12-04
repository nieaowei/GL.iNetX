import SwiftUI

struct WirelessMLOSectionView: View {
    @Bindable var viewModel: WirelessViewModel
    @State private var showDeleteConfirm = false

    private var mloResult: WifiMLOResult? {
        viewModel.mloResult
    }

    private var availableBands: [String] {
        let supported = mloResult?.supportedMT3600BEBands ?? ["2g", "5g"]
        return supported.isEmpty ? ["2g", "5g"] : supported
    }

    private var encryptionOptions: [String] {
        guard let mloResult, let iface = mloResult.primaryIface else {
            return WifiValidation.defaultEncryptions
        }
        return mloResult.effectiveEncryptions(for: iface)
    }

    private var validationError: String? {
        if viewModel.mloDraft.isInitialized && !viewModel.mloDraft.mloEnable {
            return nil
        }
        if viewModel.mloDraft.mloEnable && viewModel.mloDraft.selectedBands.count < 2 {
            return "启用 MLO 至少需要选择 2 个频段。"
        }
        if let ssidErr = WifiValidation.validateSSID(viewModel.mloDraft.ssid) {
            return ssidErr
        }
        if let keyErr = WifiValidation.validateKey(viewModel.mloDraft.key, encryption: viewModel.mloDraft.encryption) {
            return keyErr
        }
        return nil
    }

    var body: some View {
        SectionCardView(
            title: "Wi-Fi 7 多链路操作 (MLO)",
            systemImage: "wifi.router",
            subtitle: "合并多个射频频段提供更高吞吐量与更低时延 (mld0)",
            showsContent: viewModel.mloDraft.mloEnable,
            headerAccessory: {
                HStack(spacing: 10) {
                    StatusBadgeView(
                        text: viewModel.mloDraft.mloEnable ? "MLO 已启用" : "MLO 未启用",
                        tone: viewModel.mloDraft.mloEnable ? .positive : .neutral
                    )
                    if viewModel.mloDraft.isInitialized {
                        StatusBadgeView(text: "已初始化", tone: .accent)
                    }
                    if viewModel.isSavingWireless {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Toggle(
                        "启用 MLO",
                        isOn: Binding(
                            get: { viewModel.mloDraft.mloEnable },
                            set: { newValue in
                                viewModel.mloDraft.mloEnable = newValue
                                if !newValue && viewModel.mloResult?.primaryIface?.mloEnable == true {
                                    Task {
                                        let ok = await viewModel.toggleMLOEnabled(false)
                                        if !ok {
                                            viewModel.mloDraft.mloEnable = viewModel.mloResult?.primaryIface?.mloEnable ?? true
                                        }
                                    }
                                }
                            }
                        )
                    )
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .disabled(viewModel.isSavingWireless)
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 14) {

                VStack(alignment: .leading, spacing: 8) {
                    Text("聚合频段（至少选择 2 个）")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    HStack(spacing: 12) {
                        ForEach(availableBands, id: \.self) { band in
                            let isSelected = viewModel.mloDraft.selectedBands.contains(band)
                            Toggle(
                                band == "2g" ? "2.4 GHz" : "5 GHz",
                                isOn: Binding(
                                    get: { isSelected },
                                    set: { checked in
                                        if checked {
                                            viewModel.mloDraft.selectedBands.insert(band)
                                        } else {
                                            viewModel.mloDraft.selectedBands.remove(band)
                                        }
                                    }
                                )
                            )
                            .toggleStyle(.checkbox)
                        }
                    }
                }

                Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 10) {
                    GridRow {
                        Text("Wi-Fi 名称 (SSID)")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .frame(width: 140, alignment: .leading)
                        TextField("输入 MLO SSID", text: $viewModel.mloDraft.ssid)
                            .textFieldStyle(.roundedBorder)
                    }

                    GridRow {
                        Text("加密方式")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                        Picker("加密方式", selection: $viewModel.mloDraft.encryption) {
                            ForEach(encryptionOptions, id: \.self) { enc in
                                Text(WifiValidation.encryptionTitle(enc)).tag(enc)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                    }

                    if viewModel.mloDraft.encryption.lowercased() != "none" {
                        GridRow {
                            Text("Wi-Fi 密码")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                            RevealableSecureField(
                                "8–63 位密码",
                                text: $viewModel.mloDraft.key,
                                prompt: "8–63 位密码"
                            )
                        }
                    }

                    GridRow {
                        Text("广播设置")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                        VStack(alignment: .leading, spacing: 8) {
                            Toggle("隐藏 SSID 广播", isOn: $viewModel.mloDraft.hidden)
                                .toggleStyle(.switch)
                            Toggle("使用随机 BSSID", isOn: $viewModel.mloDraft.randomBssid)
                                .toggleStyle(.switch)
                        }
                    }
                }

                if let validationError {
                    InlineBannerView(tone: .critical, title: "", message: validationError)
                }

                HStack {
                    if viewModel.mloDraft.isInitialized {
                        Button("重置 MLO", role: .destructive) {
                            showDeleteConfirm = true
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.isSavingWireless)
                    }

                    Spacer()

                    SaveActionButton(
                        title: "应用 MLO 设置",
                        isSaving: viewModel.isSavingWireless,
                        isDisabled: validationError != nil
                    ) {
                        _ = await viewModel.saveMLOConfig()
                    }
                }
            }
        }
        .alert("确认重置 Wi-Fi 7 MLO？", isPresented: $showDeleteConfirm) {
            Button("取消", role: .cancel) {}
            Button("确认重置", role: .destructive) {
                Task {
                    await viewModel.deleteMLOConfig()
                }
            }
        } message: {
            Text("重置后将关闭并清除 MLO (mld0) 接口配置。")
        }
        .onAppear {
            if viewModel.mloDraft.selectedBands.isEmpty && !availableBands.isEmpty {
                viewModel.mloDraft.selectedBands = Set(availableBands)
            }
        }
    }
}
