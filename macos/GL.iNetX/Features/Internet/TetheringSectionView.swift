import SwiftUI

struct TetheringSectionView: View {
    @Bindable var viewModel: InternetViewModel
    @State private var isAdvancedExpanded = false
    @State private var showDisconnectConfirmation = false

    private var statusBadge: (text: String, tone: StatusBadgeView.StatusTone) {
        switch viewModel.tetheringStatus?.status {
        case 1:
            return ("已连接", .positive)
        case 2:
            return ("正在连接", .warning)
        default:
            return ("未连接", .neutral)
        }
    }

    private var devices: [TetheringDevice] {
        viewModel.tetheringStatus?.devices ?? []
    }

    private var advancedValidationError: String? {
        let ttl = viewModel.tetheringTTL.trimmingCharacters(in: .whitespacesAndNewlines)
        if !ttl.isEmpty, (Int(ttl).map { !(1...255).contains($0) } ?? true) {
            return "TTL 必须为 1–255 之间的整数。"
        }
        let hl = viewModel.tetheringTTLIPv6.trimmingCharacters(in: .whitespacesAndNewlines)
        if !hl.isEmpty, (Int(hl).map { !(1...255).contains($0) } ?? true) {
            return "IPv6 HL 必须为 1–255 之间的整数。"
        }
        let mtu = viewModel.tetheringMTU.trimmingCharacters(in: .whitespacesAndNewlines)
        if !mtu.isEmpty, (Int(mtu).map { !(576...9200).contains($0) } ?? true) {
            return "MTU 必须为 576–9200 之间的整数。"
        }
        return nil
    }

    var body: some View {
        SectionCardView(
            title: "USB 网络共享",
            systemImage: "iphone.and.arrow.forward",
            subtitle: "通过 USB 连接智能手机分享移动网络",
            headerAccessory: {
                HStack(spacing: 8) {
                    StatusBadgeView(text: statusBadge.text, tone: statusBadge.tone)
                    if viewModel.tetheringStatus?.status == 1 || viewModel.tetheringStatus?.status == 2 {
                        Button("断开连接") {
                            showDisconnectConfirmation = true
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(viewModel.isSavingTethering)
                    }
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 14) {
                if devices.isEmpty {
                    EmptyInlineStateView(
                        title: "未检测到 USB 网络共享设备",
                        systemImage: "iphone.slash",
                        description: "请使用数据线连接手机并在手机上开启个人热点/USB 网络共享。"
                    )
                } else {
                    Picker("共享设备", selection: $viewModel.tetheringSelectedDevice) {
                        ForEach(devices) { dev in
                            Text("\(dev.device) (\(dev.deviceTypeLabel))").tag(dev.device)
                        }
                    }
                }

                if let status = viewModel.tetheringStatus, status.status == 1 {
                    VStack(alignment: .leading, spacing: 6) {
                        if let ip = status.ipv4?.ip, !ip.isEmpty {
                            KeyValueRow(label: "IPv4 地址", value: ip, monospaced: true)
                        }
                        if let gw = status.ipv4?.gateway, !gw.isEmpty {
                            KeyValueRow(label: "IPv4 网关", value: gw, monospaced: true)
                        }
                        if let dns = status.ipv4?.dns, !dns.isEmpty {
                            KeyValueRow(label: "IPv4 DNS", value: dns.joined(separator: ", "), monospaced: true)
                        }
                        if let ip6 = status.ipv6?.ip, !ip6.isEmpty {
                            KeyValueRow(label: "IPv6 地址", value: ip6, monospaced: true)
                        }
                    }
                    .padding(10)
                    .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 8))
                }

                DisclosureGroup("高级参数 (TTL / HL / MTU)", isExpanded: $isAdvancedExpanded) {
                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                        GridRow {
                            Text("TTL")
                                .foregroundStyle(.secondary)
                                .frame(width: 110, alignment: .leading)
                            TextField("留空默认，范围 1–255", text: $viewModel.tetheringTTL)
                                .textFieldStyle(.roundedBorder)
                                .monospacedDigit()
                        }
                        GridRow {
                            Text("IPv6 HL")
                                .foregroundStyle(.secondary)
                            TextField("留空默认，范围 1–255", text: $viewModel.tetheringTTLIPv6)
                                .textFieldStyle(.roundedBorder)
                                .monospacedDigit()
                        }
                        GridRow {
                            Text("MTU")
                                .foregroundStyle(.secondary)
                            TextField("留空默认，范围 576–9200", text: $viewModel.tetheringMTU)
                                .textFieldStyle(.roundedBorder)
                                .monospacedDigit()
                        }
                    }
                    .padding(.top, 8)

                    if let mtuVal = Int(viewModel.tetheringMTU.trimmingCharacters(in: .whitespacesAndNewlines)),
                       mtuVal < 1280 {
                        InlineBannerView(tone: .warning, title: "", message: "提示：MTU 小于 1280 可能会影响 IPv6 正常通信。")
                            .padding(.top, 6)
                    }
                }

                if let advancedValidationError {
                    InlineBannerView(tone: .critical, title: "", message: advancedValidationError)
                }

                HStack {
                    Spacer()
                    SaveActionButton(
                        title: "连接",
                        savingTitle: "连接中...",
                        isSaving: viewModel.isSavingTethering,
                        isDisabled: devices.isEmpty || viewModel.tetheringSelectedDevice.isEmpty || advancedValidationError != nil
                    ) {
                        await viewModel.connectTethering()
                    }
                }
            }
        }
        .confirmationDialog(
            "断开 USB 网络共享",
            isPresented: $showDisconnectConfirmation,
            titleVisibility: .visible
        ) {
            Button("断开连接", role: .destructive) {
                Task {
                    await viewModel.disconnectTethering()
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("确定要断开当前 USB 网络共享连接吗？")
        }
        .onAppear {
            if viewModel.tetheringSelectedDevice.isEmpty, let first = devices.first?.device {
                viewModel.tetheringSelectedDevice = first
            }
        }
    }
}
