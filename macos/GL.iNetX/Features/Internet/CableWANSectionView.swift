import SwiftUI

struct CableWANSectionView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: InternetViewModel
    @State private var isAdvancedExpanded = false

    private var visibleWANs: [CableWANType] {
        viewModel.visibleCableWANs(systemInfo: appViewModel.systemInfo)
    }

    private var activeNestedStatus: CableNestedWANStatus? {
        viewModel.cableStatus?.nestedStatus(for: viewModel.selectedCableWAN)
    }

    private var hasNestedStatusDetails: Bool {
        guard let status = activeNestedStatus else { return false }
        let hasProto = !(status.protocolType ?? "").isEmpty
        let hasV4 = !(status.ipv4?.ip ?? "").isEmpty
            || !(status.ipv4?.gateway ?? "").isEmpty
            || !(status.ipv4?.dns ?? []).isEmpty
        let hasV6 = !(status.ipv6?.compactMap(\.ip).filter { !$0.isEmpty } ?? []).isEmpty
            || !(status.ipv6?.first?.gateway ?? "").isEmpty
            || !(status.ipv6?.first?.dns ?? []).isEmpty
        let hasLog = status.protocolType?.lowercased() == "pppoe" && !(status.log ?? "").isEmpty
        return hasProto || hasV4 || hasV6 || hasLog
    }

    private var advancedValidationError: String? {
        let vlan = viewModel.cableVlanID.trimmingCharacters(in: .whitespacesAndNewlines)
        if !vlan.isEmpty {
            guard let val = Int(vlan), (1...4094).contains(val) else {
                return "VLAN ID 必须为 1–4094 之间的整数。"
            }
        }
        let ttl = viewModel.cableTTL.trimmingCharacters(in: .whitespacesAndNewlines)
        if !ttl.isEmpty {
            guard let val = Int(ttl), (1...255).contains(val) else {
                return "TTL 必须为 1–255 之间的整数。"
            }
        }
        let hl = viewModel.cableTTLIPv6.trimmingCharacters(in: .whitespacesAndNewlines)
        if !hl.isEmpty {
            guard let val = Int(hl), (1...255).contains(val) else {
                return "IPv6 HL 必须为 1–255 之间的整数。"
            }
        }
        let mtu = viewModel.cableMTU.trimmingCharacters(in: .whitespacesAndNewlines)
        if !mtu.isEmpty {
            guard let val = Int(mtu), (576...9200).contains(val) else {
                return "MTU 必须为 576–9200 之间的整数。"
            }
        }
        return nil
    }

    private var statusBadge: (text: String, tone: StatusBadgeView.StatusTone) {
        switch activeNestedStatus?.status {
        case 1:
            return ("已连接", .positive)
        case 2:
            return ("正在连接", .warning)
        case 3:
            return ("未接入", .neutral)
        default:
            return ("未连接", .neutral)
        }
    }

    var body: some View {
        SectionCardView(
            title: "以太网接入",
            systemImage: "cable.connector",
            subtitle: "配置有线 WAN、WAN 2 与 USB 以太网拨号参数",
            headerAccessory: {
                FlowLayout(alignment: .trailing, spacing: 6, lineSpacing: 6) {
                    StatusBadgeView(text: statusBadge.text, tone: statusBadge.tone)

                    if let check = viewModel.cableCheckStates[viewModel.selectedCableWAN] {
                        StatusBadgeView(
                            text: check.cableInserted == true || check.cableEnabled ? "网线已插入" : "网线未插入",
                            tone: (check.cableInserted == true || check.cableEnabled) ? .positive : .neutral
                        )
                    }
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 14) {
                if visibleWANs.count > 1 || viewModel.selectedCableWAN == .wan {
                    HStack(spacing: 12) {
                        if visibleWANs.count > 1 {
                            Picker(
                                "WAN 接口",
                                selection: Binding(
                                    get: { viewModel.selectedCableWAN },
                                    set: { viewModel.selectCableWAN($0) }
                                )
                            ) {
                                ForEach(visibleWANs) { wan in
                                    Text(localizedDisplayString(wan.title)).tag(wan)
                                }
                            }
                            .pickerStyle(.segmented)
                        } else {
                            Spacer()
                        }

                        if viewModel.selectedCableWAN == .wan {
                            Button {
                                Task {
                                    await viewModel.detectWANProtocol()
                                }
                            } label: {
                                if viewModel.isDetectingProto {
                                    HStack(spacing: 6) {
                                        ProgressView().controlSize(.small)
                                        Text("检测中...")
                                    }
                                } else {
                                    Label("自动检测协议", systemImage: "wand.and.stars")
                                }
                            }
                            .buttonStyle(.bordered)
                            .disabled(viewModel.isDetectingProto)
                        }
                    }
                }

                if let status = activeNestedStatus, hasNestedStatusDetails {
                    VStack(alignment: .leading, spacing: 6) {
                        if let proto = status.protocolType, !proto.isEmpty {
                            KeyValueRow(label: "当前协议", value: proto.uppercased())
                        }
                        if let ipv4 = status.ipv4 {
                            if let ip = ipv4.ip, !ip.isEmpty {
                                KeyValueRow(label: "IPv4 地址", value: ip, monospaced: true)
                            }
                            if let gw = ipv4.gateway, !gw.isEmpty {
                                KeyValueRow(label: "IPv4 网关", value: gw, monospaced: true)
                            }
                            if let dns = ipv4.dns, !dns.isEmpty {
                                KeyValueRow(label: "IPv4 DNS", value: dns.joined(separator: ", "), monospaced: true)
                            }
                        }
                        if let ipv6List = status.ipv6, !ipv6List.isEmpty {
                            let ips = ipv6List.compactMap(\.ip).filter { !$0.isEmpty }
                            if !ips.isEmpty {
                                KeyValueRow(label: "IPv6 地址", value: ips.joined(separator: "\n"), monospaced: true)
                            }
                            if let gw6 = ipv6List.first?.gateway, !gw6.isEmpty {
                                KeyValueRow(label: "IPv6 网关", value: gw6, monospaced: true)
                            }
                            if let dns6 = ipv6List.first?.dns, !dns6.isEmpty {
                                KeyValueRow(label: "IPv6 DNS", value: dns6.joined(separator: ", "), monospaced: true)
                            }
                        }
                        if status.protocolType?.lowercased() == "pppoe", let log = status.log, !log.isEmpty {
                            Text("PPPoE 日志：\(log)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .textSelection(.enabled)
                        }
                    }
                    .padding(10)
                    .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 8))
                }

                Divider()

                Picker("连接协议", selection: $viewModel.cableProtocol) {
                    ForEach(CableProtocol.allCases) { proto in
                        Text(localizedDisplayString(proto.title)).tag(proto)
                    }
                }
                .pickerStyle(.segmented)

                if viewModel.cableProtocol == .pppoe {
                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                        GridRow {
                            Text("宽带账号")
                                .foregroundStyle(.secondary)
                                .frame(width: 110, alignment: .leading)
                            TextField("输入 PPPoE 用户名", text: $viewModel.pppoeUsername)
                                .textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text("宽带密码")
                                .foregroundStyle(.secondary)
                            RevealableSecureField("输入 PPPoE 密码", text: $viewModel.pppoePassword, prompt: "输入 PPPoE 密码")
                        }
                    }
                } else if viewModel.cableProtocol == .staticIP {
                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                        GridRow {
                            Text("IPv4 地址")
                                .foregroundStyle(.secondary)
                                .frame(width: 110, alignment: .leading)
                            TextField("例如 192.168.1.100", text: $viewModel.staticIPv4)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(.body, design: .monospaced))
                        }
                        GridRow {
                            Text("子网掩码")
                                .foregroundStyle(.secondary)
                            TextField("例如 255.255.255.0", text: $viewModel.staticNetmask)
                                .textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text("默认网关")
                                .foregroundStyle(.secondary)
                            TextField("例如 192.168.1.1", text: $viewModel.staticGateway)
                                .textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text("首选 DNS")
                                .foregroundStyle(.secondary)
                            TextField("例如 223.5.5.5", text: $viewModel.staticDNS1)
                                .textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text("备用 DNS")
                                .foregroundStyle(.secondary)
                            TextField("可选", text: $viewModel.staticDNS2)
                                .textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text("IPv6 地址")
                                .foregroundStyle(.secondary)
                            TextField("可选，如 240e::10/64", text: $viewModel.staticIPv6)
                                .textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text("IPv6 网关")
                                .foregroundStyle(.secondary)
                            TextField("可选", text: $viewModel.staticIPv6Gateway)
                                .textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text("IPv6 DNS 1")
                                .foregroundStyle(.secondary)
                            TextField("可选", text: $viewModel.staticIPv6DNS1)
                                .textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text("IPv6 DNS 2")
                                .foregroundStyle(.secondary)
                            TextField("可选", text: $viewModel.staticIPv6DNS2)
                                .textFieldStyle(.roundedBorder)
                        }
                    }
                }

                DisclosureGroup("高级参数 (VLAN ID / TTL / MTU)", isExpanded: $isAdvancedExpanded) {
                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                        GridRow {
                            Text("VLAN ID")
                                .foregroundStyle(.secondary)
                                .frame(width: 110, alignment: .leading)
                            TextField("留空关闭，范围 1–4094", text: $viewModel.cableVlanID)
                                .textFieldStyle(.roundedBorder)
                                .monospacedDigit()
                        }
                        GridRow {
                            Text("TTL")
                                .foregroundStyle(.secondary)
                            TextField("留空默认，范围 1–255", text: $viewModel.cableTTL)
                                .textFieldStyle(.roundedBorder)
                                .monospacedDigit()
                        }
                        GridRow {
                            Text("IPv6 HL")
                                .foregroundStyle(.secondary)
                            TextField("留空默认，范围 1–255", text: $viewModel.cableTTLIPv6)
                                .textFieldStyle(.roundedBorder)
                                .monospacedDigit()
                        }
                        GridRow {
                            Text("MTU")
                                .foregroundStyle(.secondary)
                            TextField("留空默认，范围 576–9200", text: $viewModel.cableMTU)
                                .textFieldStyle(.roundedBorder)
                                .monospacedDigit()
                        }
                    }
                    .padding(.top, 8)

                    if let mtuVal = Int(viewModel.cableMTU.trimmingCharacters(in: .whitespacesAndNewlines)),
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
                        title: "应用",
                        isSaving: viewModel.isSavingCable,
                        isDisabled: advancedValidationError != nil
                    ) {
                        await viewModel.saveCableConfig()
                    }
                }
            }
        }
        .onAppear {
            if !visibleWANs.contains(viewModel.selectedCableWAN), let first = visibleWANs.first {
                viewModel.selectCableWAN(first)
            }
        }
    }
}
