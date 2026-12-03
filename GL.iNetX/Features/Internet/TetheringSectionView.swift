import SwiftUI

struct TetheringSectionView: View {
    @Bindable var viewModel: InternetViewModel
    @State private var isAdvancedExpanded = false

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

    var body: some View {
        SectionCardView(
            title: "USB 网络共享",
            systemImage: "iphone.and.arrow.forward",
            subtitle: "通过 USB 连接智能手机分享移动网络"
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    StatusBadgeView(text: statusBadge.text, tone: statusBadge.tone)
                    Spacer()
                    if viewModel.tetheringStatus?.status == 1 || viewModel.tetheringStatus?.status == 2 {
                        Button("断开连接") {
                            Task {
                                await viewModel.disconnectTethering()
                            }
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.isSavingTethering)
                    }
                }

                if devices.isEmpty {
                    Text("未检测到开启 USB 网络共享的移动设备。请使用数据线连接手机并在手机上开启热点共享。")
                        .font(.callout)
                        .foregroundStyle(.secondary)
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
                                .frame(width: 90, alignment: .leading)
                            TextField("留空默认，范围 1–255", text: $viewModel.tetheringTTL)
                                .textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text("IPv6 HL")
                                .foregroundStyle(.secondary)
                            TextField("留空默认，范围 1–255", text: $viewModel.tetheringTTLIPv6)
                                .textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text("MTU")
                                .foregroundStyle(.secondary)
                            TextField("留空默认，范围 576–9200", text: $viewModel.tetheringMTU)
                                .textFieldStyle(.roundedBorder)
                        }
                    }
                    .padding(.top, 8)
                }

                HStack {
                    Spacer()
                    SaveActionButton(
                        title: "连接",
                        savingTitle: "连接中...",
                        isSaving: viewModel.isSavingTethering,
                        isDisabled: devices.isEmpty || viewModel.tetheringSelectedDevice.isEmpty
                    ) {
                        await viewModel.connectTethering()
                    }
                }
            }
        }
        .onAppear {
            if viewModel.tetheringSelectedDevice.isEmpty, let first = devices.first?.device {
                viewModel.tetheringSelectedDevice = first
            }
        }
    }
}
