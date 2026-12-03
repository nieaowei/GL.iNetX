import SwiftUI

struct ModemSectionView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: InternetViewModel

    @State private var pinInput = ""
    @State private var atCommandInput = "AT+CSQ"
    @State private var newProfileName = ""
    @State private var newProfileAPN = ""
    @State private var showTrafficSettings = false
    @State private var showFailoverSettings = false
    @State private var showTools = false

    private var modem: ModemDeviceInfo? { viewModel.activeUSBModem }
    private var sim: ModemSimCardInfo? { viewModel.activeUSBModemSlot }

    private var isTrafficHidden: Bool {
        appViewModel.systemInfo?.hiddenFeatures?.contains("modem_traffic") == true
    }

    var body: some View {
        SectionCardView(
            title: "USB 蜂窝调制解调器",
            systemImage: "antenna.radiowaves.left.and.right",
            subtitle: "管理已插入的 USB 移动宽带模块与 SIM 卡拨号"
        ) {
            VStack(alignment: .leading, spacing: 14) {
                if let modem {
                    if viewModel.attachedUSBModems.count > 1 {
                        Picker(
                            "USB 调制解调器",
                            selection: Binding(
                                get: { viewModel.selectedModemBus },
                                set: { bus in
                                    Task { await viewModel.selectModem(bus: bus) }
                                }
                            )
                        ) {
                            ForEach(viewModel.attachedUSBModems) { item in
                                let title = "\(item.vendor ?? "") \(item.name ?? item.bus)".trimmingCharacters(in: .whitespaces)
                                Text("\(title) (\(item.bus))").tag(item.bus)
                            }
                        }
                    }

                    if viewModel.activeUSBModemPhysicalSims.count > 1 {
                        Picker(
                            "SIM 卡槽",
                            selection: Binding(
                                get: { viewModel.selectedModemSlot },
                                set: { slot in
                                    Task { await viewModel.selectModemSlot(slot) }
                                }
                            )
                        ) {
                            ForEach(viewModel.activeUSBModemPhysicalSims) { card in
                                Text("SIM 卡槽 \(card.slot + 1)").tag(card.slot)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                    HStack {
                        StatusBadgeView(
                            text: (sim?.dialStatus ?? modem.status) == 1 ? "已连接" : "未连接",
                            tone: (sim?.dialStatus ?? modem.status) == 1 ? .positive : .neutral
                        )
                        if let carrier = sim?.carrier, !carrier.isEmpty {
                            Text(carrier)
                                .font(.callout.weight(.medium))
                        }
                        Spacer()
                        Button("连接") {
                            Task { await viewModel.connectModem() }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(viewModel.isRunningModemAction)

                        Button("断开") {
                            Task { await viewModel.disconnectModem() }
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.isRunningModemAction)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        KeyValueRow(label: "USB 总线", value: modem.bus, monospaced: true)
                        if let name = modem.name, !name.isEmpty {
                            KeyValueRow(label: "设备型号", value: "\(modem.vendor ?? "") \(name)".trimmingCharacters(in: .whitespaces))
                        }
                        if let iccid = sim?.iccid, !iccid.isEmpty {
                            KeyValueRow(label: "SIM ICCID", value: iccid, monospaced: true)
                        }
                        if let total = sim?.trafficTotal?.value {
                            KeyValueRow(label: "已用流量", value: ByteCountFormatter.string(fromByteCount: total, countStyle: .binary), monospaced: true)
                        }
                    }
                    .padding(10)
                    .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 8))

                    if sim?.status == 2 {
                        HStack(spacing: 8) {
                            SecureField("输入 SIM PIN 码解锁", text: $pinInput)
                                .textFieldStyle(.roundedBorder)
                            Button("解锁 PIN") {
                                Task {
                                    if await viewModel.unlockModemSimPin(pinInput) {
                                        pinInput = ""
                                    }
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(viewModel.isRunningModemAction)
                        }
                    }

                    Divider()

                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                        GridRow {
                            Text("APN")
                                .foregroundStyle(.secondary)
                                .frame(width: 90, alignment: .leading)
                            TextField("运营商 APN", text: $viewModel.modemFormAPN)
                                .textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text("拨号号码")
                                .foregroundStyle(.secondary)
                            TextField("*99#", text: $viewModel.modemFormDialNumber)
                                .textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text("拨号协议")
                                .foregroundStyle(.secondary)
                            Picker("", selection: $viewModel.modemFormProtocol) {
                                Text("QCM").tag("qcm")
                                Text("QMI").tag("qmi")
                                Text("MBIM").tag("mbim")
                                Text("ECM").tag("ecm")
                                Text("NCM").tag("ncm")
                            }
                            .labelsHidden()
                        }
                        GridRow {
                            Text("认证方式")
                                .foregroundStyle(.secondary)
                            Picker("", selection: $viewModel.modemFormAuth) {
                                Text("None").tag("none")
                                Text("PAP").tag("pap")
                                Text("CHAP").tag("chap")
                                Text("PAP/CHAP").tag("both")
                            }
                            .labelsHidden()
                        }
                        if viewModel.modemFormAuth != "none" {
                            GridRow {
                                Text("用户名")
                                    .foregroundStyle(.secondary)
                                TextField("可选", text: $viewModel.modemFormUsername)
                                    .textFieldStyle(.roundedBorder)
                            }
                            GridRow {
                                Text("密码")
                                    .foregroundStyle(.secondary)
                                SecureField("可选", text: $viewModel.modemFormPassword)
                                    .textFieldStyle(.roundedBorder)
                            }
                        }
                        GridRow {
                            Text("IP 类型")
                                .foregroundStyle(.secondary)
                            Picker("", selection: $viewModel.modemFormIPType) {
                                Text("IPv4 & IPv6").tag(0)
                                Text("仅 IPv4").tag(1)
                                Text("仅 IPv6").tag(2)
                            }
                            .labelsHidden()
                        }
                        GridRow {
                            Text("TTL / HL / MTU")
                                .foregroundStyle(.secondary)
                            HStack(spacing: 8) {
                                TextField("TTL", text: $viewModel.modemFormTTL)
                                    .textFieldStyle(.roundedBorder)
                                TextField("HL", text: $viewModel.modemFormHL)
                                    .textFieldStyle(.roundedBorder)
                                TextField("MTU", text: $viewModel.modemFormMTU)
                                    .textFieldStyle(.roundedBorder)
                            }
                        }
                    }

                    Toggle("允许数据漫游", isOn: $viewModel.modemFormRoaming)

                    HStack {
                        Spacer()
                        SaveActionButton(title: "保存 SIM 设置", isSaving: viewModel.isRunningModemAction) {
                            await viewModel.saveModemSimConfig()
                        }
                    }

                    if !isTrafficHidden {
                        DisclosureGroup("流量统计与限额设置", isExpanded: $showTrafficSettings) {
                            VStack(alignment: .leading, spacing: 12) {
                                HStack {
                                    KeyValueRow(
                                        label: "已用流量",
                                        value: ByteCountFormatter.string(
                                            fromByteCount: viewModel.modemTrafficUsedBytes,
                                            countStyle: .binary
                                        ),
                                        monospaced: true
                                    )
                                    Button("清零已用流量") {
                                        Task { await viewModel.saveModemTrafficConfigFromForm(clearUsed: true) }
                                    }
                                    .buttonStyle(.bordered)
                                    .disabled(viewModel.isRunningModemAction)
                                }

                                Toggle("保存流量统计到闪存", isOn: $viewModel.modemTrafficSaveToFlash)
                                Toggle("启用月度/周期流量限额", isOn: $viewModel.modemTrafficLimitEnabled)

                                if viewModel.modemTrafficLimitEnabled {
                                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                                        GridRow {
                                            Text("限额阈值")
                                                .foregroundStyle(.secondary)
                                                .frame(width: 90, alignment: .leading)
                                            HStack(spacing: 8) {
                                                TextField("1–99999", text: $viewModel.modemTrafficThreshold)
                                                    .textFieldStyle(.roundedBorder)
                                                Picker("单位", selection: $viewModel.modemTrafficUnit) {
                                                    Text("KB").tag("KB")
                                                    Text("MB").tag("MB")
                                                    Text("GB").tag("GB")
                                                }
                                                .labelsHidden()
                                                .frame(width: 80)
                                            }
                                        }
                                        GridRow {
                                            Text("重置周期")
                                                .foregroundStyle(.secondary)
                                            Picker("重置周期", selection: $viewModel.modemTrafficResetPeriod) {
                                                Text("每日").tag("day")
                                                Text("每周").tag("week")
                                                Text("每月").tag("month")
                                                Text("每季度").tag("season")
                                                Text("每年").tag("year")
                                            }
                                            .labelsHidden()
                                        }
                                        if viewModel.modemTrafficResetPeriod == "season"
                                            || viewModel.modemTrafficResetPeriod == "year" {
                                            GridRow {
                                                Text("重置月份")
                                                    .foregroundStyle(.secondary)
                                                TextField("1–12", text: $viewModel.modemTrafficResetMonth)
                                                    .textFieldStyle(.roundedBorder)
                                            }
                                        }
                                        if viewModel.modemTrafficResetPeriod != "day" {
                                            GridRow {
                                                Text(viewModel.modemTrafficResetPeriod == "week" ? "重置星期" : "重置日期")
                                                    .foregroundStyle(.secondary)
                                                TextField(
                                                    viewModel.modemTrafficResetPeriod == "week" ? "1–7" : "1–31",
                                                    text: $viewModel.modemTrafficResetDay
                                                )
                                                .textFieldStyle(.roundedBorder)
                                            }
                                        }
                                        GridRow {
                                            Text("重置小时")
                                                .foregroundStyle(.secondary)
                                            TextField("0–23", text: $viewModel.modemTrafficResetHour)
                                                .textFieldStyle(.roundedBorder)
                                        }
                                    }
                                }

                                HStack {
                                    Spacer()
                                    SaveActionButton(title: "保存流量设置", isSaving: viewModel.isRunningModemAction) {
                                        await viewModel.saveModemTrafficConfigFromForm()
                                    }
                                }
                            }
                            .padding(.top, 8)
                        }
                    }

                    if viewModel.activeUSBModemPhysicalSims.count > 1 || viewModel.modemSlotFailoverConfig != nil {
                        DisclosureGroup("双卡自动切换策略", isExpanded: $showFailoverSettings) {
                            VStack(alignment: .leading, spacing: 12) {
                                Toggle("启用 SIM 卡槽故障切换", isOn: $viewModel.modemFailoverEnabled)

                                if viewModel.modemFailoverEnabled {
                                    if !viewModel.modemFailoverSlotPriority.isEmpty {
                                        VStack(alignment: .leading, spacing: 6) {
                                            Text("卡槽优先级（越靠前优先级越高）")
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                            ForEach(Array(viewModel.modemFailoverSlotPriority.enumerated()), id: \.element) { index, slot in
                                                HStack {
                                                    Text("#\(index + 1) · SIM 卡槽 \(slot + 1)")
                                                        .font(.callout)
                                                    Spacer()
                                                    Button {
                                                        viewModel.moveModemFailoverSlot(slot: slot, delta: -1)
                                                    } label: {
                                                        Image(systemName: "arrow.up")
                                                    }
                                                    .buttonStyle(.bordered)
                                                    .disabled(index == 0)

                                                    Button {
                                                        viewModel.moveModemFailoverSlot(slot: slot, delta: 1)
                                                    } label: {
                                                        Image(systemName: "arrow.down")
                                                    }
                                                    .buttonStyle(.bordered)
                                                    .disabled(index == viewModel.modemFailoverSlotPriority.count - 1)
                                                }
                                                .padding(.horizontal, 10)
                                                .padding(.vertical, 6)
                                                .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 6))
                                            }
                                        }
                                    }

                                    Toggle("定时恢复首选卡槽", isOn: $viewModel.modemFailoverTimingEnabled)

                                    if viewModel.modemFailoverTimingEnabled {
                                        HStack(spacing: 10) {
                                            Text("恢复时间")
                                                .foregroundStyle(.secondary)
                                            Picker("小时", selection: $viewModel.modemFailoverHour) {
                                                ForEach(0..<24, id: \.self) { hour in
                                                    let label = String(format: "%02d", hour)
                                                    Text("\(label) 时").tag(label)
                                                }
                                            }
                                            .labelsHidden()
                                            .frame(width: 90)

                                            Picker("分钟", selection: $viewModel.modemFailoverMinute) {
                                                ForEach(0..<60, id: \.self) { minute in
                                                    let label = String(format: "%02d", minute)
                                                    Text("\(label) 分").tag(label)
                                                }
                                            }
                                            .labelsHidden()
                                            .frame(width: 90)
                                        }
                                    }
                                }

                                HStack {
                                    Spacer()
                                    SaveActionButton(title: "保存切卡策略", isSaving: viewModel.isRunningModemAction) {
                                        await viewModel.saveModemSlotFailoverConfigFromForm()
                                    }
                                }
                            }
                            .padding(.top, 8)
                        }
                    }

                    DisclosureGroup("高级工具 (APN 配置 / AT 指令 / 诊断 / 重启)", isExpanded: $showTools) {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(spacing: 8) {
                                TextField("配置名", text: $newProfileName)
                                    .textFieldStyle(.roundedBorder)
                                TextField("APN", text: $newProfileAPN)
                                    .textFieldStyle(.roundedBorder)
                                Button("保存配置") {
                                    Task {
                                        await viewModel.saveModemProfile(
                                            ModemSetProfileParams(
                                                action: 1,
                                                id: nil,
                                                name: newProfileName,
                                                apn: newProfileAPN,
                                                auth: viewModel.modemFormAuth,
                                                username: nil,
                                                password: nil,
                                                dialNumber: viewModel.modemFormDialNumber,
                                                ipType: viewModel.modemFormIPType
                                            )
                                        )
                                    }
                                }
                                .buttonStyle(.bordered)
                                .disabled(newProfileName.isEmpty || newProfileAPN.isEmpty)
                            }

                            if !viewModel.modemProfiles.isEmpty {
                                ForEach(viewModel.modemProfiles) { profile in
                                    HStack {
                                        Text("\(profile.name) (\(profile.apn ?? ""))")
                                            .font(.callout)
                                        Spacer()
                                        if let pid = profile.profileID?.value {
                                            Button("删除", role: .destructive) {
                                                Task { await viewModel.removeModemProfile(id: pid) }
                                            }
                                            .buttonStyle(.bordered)
                                        }
                                    }
                                }
                            }

                            Divider()

                            HStack(spacing: 8) {
                                TextField("AT 指令", text: $atCommandInput)
                                    .textFieldStyle(.roundedBorder)
                                Button("发送 AT") {
                                    Task { await viewModel.sendModemATCommand(atCommandInput) }
                                }
                                .buttonStyle(.bordered)
                                .disabled(viewModel.isRunningModemAction)
                            }

                            if !viewModel.modemATOutput.isEmpty {
                                Text(viewModel.modemATOutput)
                                    .font(.caption.monospaced())
                                    .textSelection(.enabled)
                                    .padding(8)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
                            }

                            HStack {
                                Button("获取调试信息") {
                                    Task { await viewModel.loadModemDebugInfo() }
                                }
                                .buttonStyle(.bordered)

                                Spacer()

                                Button("重启调制解调器", role: .destructive) {
                                    Task { await viewModel.rebootModem(hardwareReset: false) }
                                }
                                .buttonStyle(.bordered)
                                .disabled(viewModel.isRunningModemAction)
                            }

                            if !viewModel.modemDebugLines.isEmpty {
                                Text(viewModel.modemDebugLines.joined(separator: "\n"))
                                    .font(.caption.monospaced())
                                    .textSelection(.enabled)
                            }
                        }
                        .padding(.top, 8)
                    }
                }
            }
        }
        .onAppear {
            if viewModel.selectedModemBus.isEmpty, let first = viewModel.attachedUSBModems.first?.bus {
                viewModel.selectedModemBus = first
            }
        }
    }
}
