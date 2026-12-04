import SwiftUI

struct WirelessIfaceEditSheet: View {
    @Environment(\.dismiss) private var dismiss

    let band: WifiBandConfig
    let iface: WifiIfaceConfig
    @Bindable var viewModel: WirelessViewModel

    @State private var enabled: Bool
    @State private var ssid: String
    @State private var encryption: String
    @State private var key: String
    @State private var hidden: Bool
    @State private var randomBssid: Bool

    init(band: WifiBandConfig, iface: WifiIfaceConfig, viewModel: WirelessViewModel) {
        self.band = band
        self.iface = iface
        self._viewModel = Bindable(viewModel)
        self._enabled = State(initialValue: iface.`init` ? iface.enabled : true)
        self._ssid = State(initialValue: iface.ssid)
        let encs = band.effectiveEncryptions(for: iface)
        let initialEnc = encs.contains(iface.encryption) ? iface.encryption : (encs.first ?? "psk2")
        self._encryption = State(initialValue: initialEnc)
        self._key = State(initialValue: iface.key)
        self._hidden = State(initialValue: iface.hidden)
        self._randomBssid = State(initialValue: iface.randomBssid)
    }

    private var encryptionOptions: [String] {
        band.effectiveEncryptions(for: iface)
    }

    private var validationError: String? {
        if let ssidErr = WifiValidation.validateSSID(ssid) {
            return ssidErr
        }
        if let keyErr = WifiValidation.validateKey(key, encryption: encryption) {
            return keyErr
        }
        return nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("\(band.displayBandTitle) · \(iface.role.title) (\(iface.name))")
                .font(.title3.weight(.semibold))

            ScrollView {
                Form {
                    Toggle("启用此 Wi-Fi 接口", isOn: $enabled)

                    TextField("Wi-Fi 名称 (SSID)", text: $ssid)

                    Picker("加密方式", selection: $encryption) {
                        ForEach(encryptionOptions, id: \.self) { enc in
                            Text(WifiValidation.encryptionTitle(enc)).tag(enc)
                        }
                    }

                    if encryption.lowercased() != "none" {
                        LabeledContent("Wi-Fi 密码") {
                            RevealableSecureField("Wi-Fi 密码", text: $key, roundedBorder: false)
                        }
                    }

                    Toggle("隐藏 SSID 广播", isOn: $hidden)
                    Toggle("随机 BSSID", isOn: $randomBssid)
                }
                .formStyle(.grouped)
                .scrollDisabled(true)
            }

            if let validationError {
                InlineBannerView(tone: .critical, title: "", message: validationError)
            }

            HStack {
                Spacer()
                Button("取消") {
                    dismiss()
                }
                .buttonStyle(.bordered)
                .keyboardShortcut(.cancelAction)

                SaveActionButton(
                    title: "保存",
                    isSaving: viewModel.isSavingWireless,
                    isDisabled: validationError != nil
                ) {
                    let ok = await viewModel.saveIfaceConfig(
                        iface: iface,
                        enabled: enabled,
                        ssid: ssid,
                        encryption: encryption,
                        key: key,
                        hidden: hidden,
                        randomBssid: randomBssid
                    )
                    if ok {
                        dismiss()
                    }
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(minWidth: 460, minHeight: 360)
        .onAppear {
            enabled = iface.`init` ? iface.enabled : true
            ssid = iface.ssid
            let encs = band.effectiveEncryptions(for: iface)
            encryption = encs.contains(iface.encryption) ? iface.encryption : (encs.first ?? "psk2")
            key = iface.key
            hidden = iface.hidden
            randomBssid = iface.randomBssid
        }
    }
}
