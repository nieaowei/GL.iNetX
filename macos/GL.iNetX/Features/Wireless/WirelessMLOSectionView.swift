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
            return L10n.Wireless.selectLeast2BandsEnable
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
            title: L10n.Wireless.wifi7MultiLinkOperation,
            systemImage: "wifi.router",
            subtitle: L10n.Wireless.combinesMultipleRadioBandsHigher,
            showsContent: viewModel.mloDraft.mloEnable,
            headerAccessory: {
                HStack(spacing: 10) {
                    StatusBadgeView(
                        text: viewModel.mloDraft.mloEnable ? L10n.Wireless.mloEnabled : L10n.Wireless.mloDisabled,
                        tone: viewModel.mloDraft.mloEnable ? .positive : .neutral
                    )
                    if viewModel.mloDraft.isInitialized {
                        StatusBadgeView(text: L10n.Wireless.initialized, tone: .accent)
                    }
                    if viewModel.isSavingWireless {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Toggle(
                        L10n.Wireless.enableMlo,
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
                    Text(L10n.Wireless.aggregatedBandsSelectLeast2)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    HStack(spacing: 12) {
                        ForEach(availableBands, id: \.self) { band in
                            let isSelected = viewModel.mloDraft.selectedBands.contains(band)
                            Toggle(
                                band == "2g" ? L10n.verbatim("2.4 GHz") : L10n.verbatim("5 GHz"),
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
                        Text(L10n.Wireless.wifiNameSsid)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .frame(width: 140, alignment: .leading)
                        TextField(L10n.Wireless.enterMloSsid, text: $viewModel.mloDraft.ssid)
                            .textFieldStyle(.roundedBorder)
                    }

                    GridRow {
                        Text(L10n.Wireless.encryption)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                        Picker(L10n.Wireless.encryption, selection: $viewModel.mloDraft.encryption) {
                            ForEach(encryptionOptions, id: \.self) { enc in
                                Text(WifiValidation.encryptionTitle(enc)).tag(enc)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                    }

                    if viewModel.mloDraft.encryption.lowercased() != "none" {
                        GridRow {
                            Text(L10n.Common.wifiPassword)
                                .font(.callout)
                                .foregroundStyle(.secondary)
                            RevealableSecureField(
                                L10n.Wireless.n863CharacterPassword,
                                text: $viewModel.mloDraft.key,
                                prompt: L10n.Wireless.n863CharacterPassword
                            )
                        }
                    }

                    GridRow {
                        Text(L10n.Wireless.broadcastSettings)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                        VStack(alignment: .leading, spacing: 8) {
                            Toggle(L10n.Wireless.hideSsid, isOn: $viewModel.mloDraft.hidden)
                                .toggleStyle(.switch)
                            Toggle(L10n.Wireless.useRandomBssid, isOn: $viewModel.mloDraft.randomBssid)
                                .toggleStyle(.switch)
                        }
                    }
                }

                if let validationError {
                    InlineBannerView(tone: .critical, title: "", message: validationError)
                }

                HStack {
                    if viewModel.mloDraft.isInitialized {
                        Button(L10n.Wireless.resetMlo, role: .destructive) {
                            showDeleteConfirm = true
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.isSavingWireless)
                    }

                    Spacer()

                    SaveActionButton(
                        title: L10n.Wireless.applyMloSettings,
                        isSaving: viewModel.isSavingWireless,
                        isDisabled: validationError != nil
                    ) {
                        _ = await viewModel.saveMLOConfig()
                    }
                }
            }
        }
        .alert(L10n.Wireless.resetWifi7Mlo, isPresented: $showDeleteConfirm) {
            Button(L10n.Common.cancel, role: .cancel) {}
            Button(L10n.Wireless.reset, role: .destructive) {
                Task {
                    await viewModel.deleteMLOConfig()
                }
            }
        } message: {
            Text(L10n.Wireless.resettingWillDisableClearMlo)
        }
        .onAppear {
            if viewModel.mloDraft.selectedBands.isEmpty && !availableBands.isEmpty {
                viewModel.mloDraft.selectedBands = Set(availableBands)
            }
        }
    }
}
