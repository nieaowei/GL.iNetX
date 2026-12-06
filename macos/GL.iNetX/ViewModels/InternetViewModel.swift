import Foundation
import Observation

@MainActor
@Observable
final class InternetViewModel {
    let rpcClient: RPCClient
    let toastManager: ToastManager

    // MARK: - General Internet Access State

    var isLoading = false
    var errorMessage: String?
    var networkMode: Int = 0 // 0=router, 1=wds, 2=relay, 3=mesh, 4=ap, 6=passthrough, 7=agent
    @ObservationIgnored private var internetLoadGeneration: Int = 0
    @ObservationIgnored private var modemDetailLoadGeneration: Int = 0
    @ObservationIgnored private var multiWANLoadGeneration: Int = 0
    @ObservationIgnored private var netmodeLoadGeneration: Int = 0

    func stopAllPolling() {
        internetLoadGeneration &+= 1
        modemDetailLoadGeneration &+= 1
        multiWANLoadGeneration &+= 1
        netmodeLoadGeneration &+= 1
    }

    // MARK: - F2.1 Cable WAN State

    var isSavingCable = false
    var isDetectingProto = false
    var cableStatus: CableStatusResponse?
    var cablePorts: [CablePortConfigItem] = []
    var cableConfigs: [CableWANType: CableConfigResponse] = [:]
    var selectedCableWAN: CableWANType = .wan
    var cableCheckStates: [CableWANType: CheckWANCableResponse] = [:]
    var protoDetectResult: CableProtoDetectResponse?

    // Editable Cable Form State
    var cableProtocol: CableProtocol = .dhcp
    var pppoeUsername = ""
    var pppoePassword = ""
    var staticIPv4 = ""
    var staticNetmask = ""
    var staticGateway = ""
    var staticDNS1 = ""
    var staticDNS2 = ""
    var staticIPv6 = ""
    var staticIPv6Gateway = ""
    var staticIPv6DNS1 = ""
    var staticIPv6DNS2 = ""
    var cableVlanID = ""
    var cableTTL = ""
    var cableTTLIPv6 = ""
    var cableMTU = ""

    // MARK: - F2.2 Repeater State

    var isSavingRepeaterConfig = false
    var isScanningRepeater = false
    var repeaterScanError: String?
    var isConnectingRepeater = false
    var isRunningRepeaterAction = false
    var repeaterConfig: RepeaterConfigResponse?
    var repeaterStatus: RepeaterStatusResponse?
    var repeaterScanAPs: [RepeaterScanAP] = []
    var repeaterSavedAPs: [RepeaterSavedAP] = []
    var repeaterChannelPrompt: RepeaterChannelPrompt?
    var repeaterAutoSwitch = true
    var repeaterLockBand = ""

    // Repeater Connect Sheet State
    var selectedRepeaterAP: RepeaterScanAP?
    var connectSSID = ""
    var connectKey = ""
    var connectIdentity = ""
    var connectRemember = true
    var connectLockBSSID = false
    var connectBSSID = ""
    var connectProtocol: CableProtocol = .dhcp
    var connectMacMode = "default"
    var connectManualMac = ""
    var connectRandomMac = ""
    var connectRandomUpdate = "none"
    var connectRandomPeriodDays = 1
    var connectDisguise = false
    var connectAutoPortal = false
    var connectTTL = ""
    var connectTTLIPv6 = ""
    var connectMTU = ""
    var connectStaticIP = ""
    var connectStaticNetmask = ""
    var connectStaticGateway = ""
    var connectStaticDNS1 = ""
    var connectStaticDNS2 = ""

    // MARK: - F2.3 Tethering & Conditional USB Modem State

    var isSavingTethering = false
    var tetheringStatus: TetheringStatusResponse?
    var tetheringConfig: TetheringConfig?
    var tetheringSelectedDevice = ""
    var tetheringTTL = ""
    var tetheringTTLIPv6 = ""
    var tetheringMTU = ""

    var isRunningModemAction = false
    var attachedUSBModems: [ModemDeviceInfo] = []
    var selectedModemBus: String = ""
    var selectedModemSlot: Int = 0
    var modemSimConfig: ModemSimConfig?
    var modemProfiles: [ModemProfile] = []
    var modemTrafficConfig: ModemTrafficConfigResponse?
    var modemSlotFailoverConfig: ModemSlotFailoverConfig?
    var modemATOutput = ""
    var modemDebugLines: [String] = []
    var modemPINCounterRemaining: Int?

    // Editable SIM Config Form
    var modemFormAPN = ""
    var modemFormProtocol = "qcm"
    var modemFormAuth = "none"
    var modemFormUsername = ""
    var modemFormPassword = ""
    var modemFormDialNumber = "*99#"
    var modemFormIPType = 0
    var modemFormTTL = ""
    var modemFormHL = ""
    var modemFormMTU = ""
    var modemFormRoaming = false
    var modemFormRRCSeg = false

    // Editable Traffic & Slot Failover Form
    var modemTrafficUsedBytes: Int64 = 0
    var modemTrafficSaveToFlash = false
    var modemTrafficLimitEnabled = false
    var modemTrafficThreshold = ""
    var modemTrafficUnit = "GB"
    var modemTrafficResetPeriod = "month"
    var modemTrafficResetHour = "0"
    var modemTrafficResetDay = "1"
    var modemTrafficResetMonth = "1"

    var modemFailoverEnabled = false
    var modemFailoverSlotPriority: [Int] = []
    var modemFailoverTimingEnabled = false
    var modemFailoverHour = "00"
    var modemFailoverMinute = "00"

    // MARK: - F2.4 Multi-WAN State

    var multiWANIsLoading = false
    var multiWANErrorMessage: String?
    var multiWANIsSaving = false
    var multiWANIsSavingInterface = false
    var multiWANIsSavingSensitivity = false
    var multiWANConfig: MultiWANConfigResponse?
    var multiWANStatusByInterface: [String: MultiWANInterfaceStatus] = [:]
    var multiWANMode: MultiWANMode = .failover
    var multiWANPriorityOrder: [String] = []
    var multiWANHiddenInterfaces: [String] = []
    var multiWANWeights: [String: Int] = [:]
    var multiWANSensitivity = MultiWANSensitivity(level: "medium", val: 3)
    var showWeightWarningConfirmation = false
    var editingTrackConfig: MultiWANInterfaceConfig?

    // MARK: - F2.4 Network Mode State

    var netmodeIsLoading = false
    var netmodeErrorMessage: String?
    var netmodeIsSaving = false
    var currentNetworkMode: NetworkModeOption = .router
    var selectedNetworkMode: NetworkModeOption = .router
    var netmodeMask: String?
    var netmodeMAC: String?
    var lastRouterLANIP: String?
    var postBridgeAccessGuidance: String?
    var bridgeScanAPs: [RepeaterScanAP] = []
    var bridgeIsScanning = false
    var bridgeScanError: String?

    init(rpcClient: RPCClient, toastManager: ToastManager) {
        self.rpcClient = rpcClient
        self.toastManager = toastManager
    }

    // MARK: - Capability Gating Helpers

    func visibleCableWANs(systemInfo: SystemInfoResponse?) -> [CableWANType] {
        let hidden = Set(systemInfo?.hiddenFeatures ?? [])
        let hasWAN: Bool
        if let info = systemInfo {
            hasWAN = !(info.hardwareFeature?.wan?.isEmpty ?? true)
        } else {
            hasWAN = true
        }
        guard hasWAN else { return [] }

        var result: [CableWANType] = []

        if [0, 4, 6].contains(networkMode)
            && !hidden.contains("cable")
            && !(networkMode == 6 && hidden.contains("cable_ippt")) {
            result.append(.wan)
        }

        let secondWANInWANMode = cablePorts.first(where: { $0.name == "secondwan" })?.mode == "wan"
            || cableStatus?.secondwan?.mode == 0
        if networkMode == 0
            && (systemInfo?.supportsSecondWAN ?? false)
            && secondWANInWANMode {
            result.append(.secondwan)
        }

        if networkMode == 0 && cableStatus?.usbwan?.isSupported == true {
            result.append(.usbwan)
        }

        return result
    }

    func isRepeaterSupported(systemInfo: SystemInfoResponse?) -> Bool {
        let hasRadio: Bool
        if let info = systemInfo {
            hasRadio = !(info.hardwareFeature?.radio?.isEmpty ?? true)
        } else {
            hasRadio = true
        }
        return hasRadio
            && [0, 1, 2].contains(networkMode)
            && !(systemInfo?.hiddenFeatures?.contains("repeater") ?? false)
    }

    func isTetheringSupported(systemInfo: SystemInfoResponse?) -> Bool {
        let hasUSB = systemInfo?.supportsUSB ?? false
        return networkMode == 0
            && hasUSB
            && !(systemInfo?.hiddenFeatures?.contains("tethering") ?? false)
    }

    func isModemSectionSupported(systemInfo: SystemInfoResponse?) -> Bool {
        guard let info = systemInfo else { return false }
        let isSimo = info.hardwareFeature?.simo ?? false
        return !isSimo
            && [0, 6].contains(networkMode)
            && (info.supportsUSB || info.supportsBuiltInModem)
            && !(info.hiddenFeatures?.contains("modem") ?? false)
    }

    var shouldShowUSBModemSection: Bool {
        !attachedUSBModems.isEmpty
    }

    var activeUSBModem: ModemDeviceInfo? {
        attachedUSBModems.first(where: { $0.bus == selectedModemBus }) ?? attachedUSBModems.first
    }

    var activeUSBModemPhysicalSims: [ModemSimCardInfo] {
        (activeUSBModem?.simcard ?? []).filter { ($0.type ?? 0) != 1 }
    }

    var activeUSBModemSlot: ModemSimCardInfo? {
        guard let modem = activeUSBModem else { return nil }
        let physicalSims = (modem.simcard ?? []).filter { ($0.type ?? 0) != 1 }
        if let selected = physicalSims.first(where: { $0.slot == selectedModemSlot }) {
            return selected
        }
        if let current = modem.currentSimSlot,
           let matched = physicalSims.first(where: { $0.slot == current }) {
            return matched
        }
        return physicalSims.first
    }

    // MARK: - F2.1–F2.3 Aggregate Loader

    func loadInternetAccess(systemInfo: SystemInfoResponse?) async {
        internetLoadGeneration &+= 1
        let generation = internetLoadGeneration
        isLoading = true
        errorMessage = nil
        defer {
            if internetLoadGeneration == generation {
                isLoading = false
            }
        }

        async let statusSnapshotTask: InternetSystemStatusSnapshot? = try? await rpcClient.call(
            module: "system",
            method: "get_status"
        )
        async let cableStatusResultTask: Result<CableStatusResponse, Error> = {
            do {
                return .success(try await self.rpcClient.call(module: "cable", method: "get_status"))
            } catch {
                return .failure(error)
            }
        }()
        async let portsTask: CablePortsConfigResponse? = try? await rpcClient.call(
            module: "cable",
            method: "get_ports_config"
        )
        async let repeaterCfgTask: RepeaterConfigResponse? = try? await rpcClient.call(
            module: "repeater",
            method: "get_config"
        )
        async let repeaterStTask: RepeaterStatusResponse? = try? await rpcClient.call(
            module: "repeater",
            method: "get_status"
        )
        async let savedAPsTask: RepeaterSavedAPListResponse? = try? await rpcClient.call(
            module: "repeater",
            method: "get_saved_ap_list"
        )
        async let channelPromptTask: RepeaterChannelPrompt? = try? await rpcClient.call(
            module: "repeater",
            method: "get_channel_prompt"
        )
        async let tetheringStTask: TetheringStatusResponse? = try? await rpcClient.call(
            module: "tethering",
            method: "get_status"
        )
        async let tetheringCfgTask: EmptyArrayOrObject<TetheringConfig>? = try? await rpcClient.call(
            module: "tethering",
            method: "get_config"
        )
        let statusSnapshot = await statusSnapshotTask
        guard !Task.isCancelled else { return }
        if let mode = statusSnapshot?.system?.mode {
            networkMode = mode
        }

        let shouldCheckModem = isModemSectionSupported(systemInfo: systemInfo)
        async let modemsTask: ModemModemsInfoResult? = {
            guard shouldCheckModem else { return nil }
            return try? await self.rpcClient.call(module: "modem", method: "get_modems_info")
        }()

        let cableStatusResult = await cableStatusResultTask
        let portsResp = await portsTask
        let repCfg = await repeaterCfgTask
        let repSt = await repeaterStTask
        let savedAPs = await savedAPsTask
        let chanPrompt = await channelPromptTask
        let tethSt = await tetheringStTask
        let tethCfg = await tetheringCfgTask
        let modemsResp = await modemsTask
        guard !Task.isCancelled else { return }

        switch cableStatusResult {
        case .success(let value):
            cableStatus = value
        case .failure(let error):
            guard !error.isCancellationError else { return }
            cableStatus = nil
            if repSt == nil && tethSt == nil {
                errorMessage = error.localizedDescription
                return
            }
        }

        if let ports = portsResp?.ports {
            cablePorts = ports
        }

        repeaterConfig = repCfg
        repeaterStatus = repSt
        repeaterSavedAPs = savedAPs?.res ?? []
        repeaterChannelPrompt = chanPrompt
        syncRepeaterConfigForm()

        tetheringStatus = tethSt
        tetheringConfig = tethCfg?.value
        syncTetheringForm()

        let filteredUSBModems = (modemsResp?.modems ?? []).filter { modem in
            modem.type == nil || modem.type == 1
        }
        attachedUSBModems = filteredUSBModems
        if let firstModem = filteredUSBModems.first {
            if !filteredUSBModems.contains(where: { $0.bus == selectedModemBus }) {
                selectedModemBus = firstModem.bus
                let physical = (firstModem.simcard ?? []).filter { ($0.type ?? 0) != 1 }
                if let current = firstModem.currentSimSlot, physical.contains(where: { $0.slot == current }) {
                    selectedModemSlot = current
                } else {
                    selectedModemSlot = physical.first?.slot ?? 0
                }
            }
            await loadModemDetails()
        } else {
            modemSimConfig = nil
            modemProfiles = []
            modemTrafficConfig = nil
            modemSlotFailoverConfig = nil
            syncModemTrafficForm()
            syncModemFailoverForm()
        }

        let visibleWANs = visibleCableWANs(systemInfo: systemInfo)
        if !visibleWANs.contains(selectedCableWAN), let first = visibleWANs.first {
            selectedCableWAN = first
        }

        var loadedConfigs: [CableWANType: CableConfigResponse] = [:]
        var loadedChecks: [CableWANType: CheckWANCableResponse] = [:]

        for wanType in visibleWANs {
            // Never call cable.get_config(usbwan: true) unless usbwan.isSupported == true
            if wanType == .usbwan && cableStatus?.usbwan?.isSupported != true {
                continue
            }
            if let cfg: CableConfigResponse = try? await rpcClient.call(
                module: "cable",
                method: "get_config",
                params: CableGetConfigParams(secondwan: wanType.isSecondWAN, usbwan: wanType.isUSBWAN)
            ) {
                loadedConfigs[wanType] = cfg
            }
            if let check = await checkCableInsertedSafe(for: wanType) {
                loadedChecks[wanType] = check
            }
        }

        cableConfigs = loadedConfigs
        cableCheckStates = loadedChecks
        syncCableForm(for: selectedCableWAN)
    }

    private func checkCableInsertedSafe(for wanType: CableWANType) async -> CheckWANCableResponse? {
        let params = CheckWANCableRequest(
            secondwan: wanType == .secondwan ? true : nil,
            usbwan: wanType == .usbwan ? true : nil
        )
        do {
            return try await rpcClient.call(
                module: "network",
                method: "check_wan_cable",
                params: params,
                timeoutInterval: 20
            )
        } catch RPCError.apiError(let code, _) where code == -4 {
            return CheckWANCableResponse(cableEnabled: false, cableInserted: false, maccloneEnabled: false)
        } catch {
            return nil
        }
    }

    // MARK: - F2.1 Cable Form & Actions

    func selectCableWAN(_ wanType: CableWANType) {
        selectedCableWAN = wanType
        syncCableForm(for: wanType)
    }

    func syncCableForm(for wanType: CableWANType) {
        let cfg = cableConfigs[wanType]
        let proto = cfg?.protocolType.lowercased() ?? "dhcp"
        cableProtocol = CableProtocol(rawValue: proto) ?? .dhcp

        pppoeUsername = cfg?.username ?? ""
        pppoePassword = cfg?.password ?? ""

        staticIPv4 = cfg?.ipv4?.ip ?? ""
        staticNetmask = cfg?.ipv4?.netmask ?? ""
        staticGateway = cfg?.ipv4?.gateway ?? ""
        let dns = cfg?.ipv4?.dns ?? []
        staticDNS1 = dns.first ?? ""
        staticDNS2 = dns.count > 1 ? dns[1] : ""

        staticIPv6 = cfg?.ipv6?.ip ?? ""
        staticIPv6Gateway = cfg?.ipv6?.gateway ?? ""
        let dns6 = cfg?.ipv6?.dns ?? []
        staticIPv6DNS1 = dns6.first ?? ""
        staticIPv6DNS2 = dns6.count > 1 ? dns6[1] : ""

        cableVlanID = cfg?.vlanid.map { String($0.value) } ?? ""
        cableTTL = cfg?.ttl.map { String($0.value) } ?? ""
        cableTTLIPv6 = cfg?.ttlIPv6.map { String($0.value) } ?? ""
        cableMTU = cfg?.mtu.map { String($0.value) } ?? ""
    }

    func detectWANProtocol() async {
        isDetectingProto = true
        defer { isDetectingProto = false }

        do {
            let result: CableProtoDetectResponse = try await rpcClient.call(
                module: "cable",
                method: "wan_proto_detect"
            )
            protoDetectResult = result
            if let suggested = result.suggestProto?.lowercased(),
               let parsed = CableProtocol(rawValue: suggested) {
                cableProtocol = parsed
                toastManager.showInfo("检测到推荐协议：\(parsed.title)")
            } else {
                toastManager.showInfo("未检测到可用的自动协议建议")
            }
        } catch {
            toastManager.showError(error.localizedDescription)
        }
    }

    func saveCableConfig() async {
        let trimmedVlan = cableVlanID.trimmingCharacters(in: .whitespacesAndNewlines)
        var parsedVlan: Int?
        if !trimmedVlan.isEmpty {
            guard let v = Int(trimmedVlan), (1...4094).contains(v) else {
                toastManager.showError("VLAN ID 必须在 1 到 4094 之间。")
                return
            }
            parsedVlan = v
        }

        let parsedTTL = parseOptionalInt(cableTTL, range: 1...255, label: "TTL")
        if let err = parsedTTL.error {
            toastManager.showError(err)
            return
        }
        let parsedTTL6 = parseOptionalInt(cableTTLIPv6, range: 1...255, label: "IPv6 HL")
        if let err = parsedTTL6.error {
            toastManager.showError(err)
            return
        }
        let parsedMTU = parseOptionalInt(cableMTU, range: 576...9200, label: "MTU")
        if let err = parsedMTU.error {
            toastManager.showError(err)
            return
        }

        let ttlVal = parsedTTL.value
        let ttl6Val = parsedTTL6.value
        let mtuVal = parsedMTU.value

        var username: String?
        var password: String?
        var ipv4: CableIPv4Config?
        var ipv6: CableIPv6Config?

        switch cableProtocol {
        case .dhcp:
            break
        case .pppoe:
            let user = pppoeUsername.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !user.isEmpty else {
                toastManager.showError("请输入 PPPoE 用户名。")
                return
            }
            username = user
            password = pppoePassword
        case .staticIP:
            let ip = staticIPv4.trimmingCharacters(in: .whitespacesAndNewlines)
            let mask = staticNetmask.trimmingCharacters(in: .whitespacesAndNewlines)
            let gw = staticGateway.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !ip.isEmpty, !mask.isEmpty, !gw.isEmpty else {
                toastManager.showError("静态 IP 模式下请填写 IP 地址、子网掩码和默认网关。")
                return
            }
            guard NetworkValidation.isValidIPv4(ip) else {
                toastManager.showError("静态 IPv4 地址格式无效。")
                return
            }
            guard NetworkValidation.isValidIPv4(mask) else {
                toastManager.showError("子网掩码格式无效。")
                return
            }
            guard NetworkValidation.isValidIPv4(gw) else {
                toastManager.showError("默认网关 IPv4 地址格式无效。")
                return
            }
            let dns = [staticDNS1, staticDNS2]
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            for entry in dns where !NetworkValidation.isValidIPv4(entry) {
                toastManager.showError("DNS 服务器 IPv4 地址无效：\(entry)")
                return
            }
            ipv4 = CableIPv4Config(ip: ip, netmask: mask, gateway: gw, dns: dns)

            let ip6 = staticIPv6.trimmingCharacters(in: .whitespacesAndNewlines)
            let gw6 = staticIPv6Gateway.trimmingCharacters(in: .whitespacesAndNewlines)
            let dns6 = [staticIPv6DNS1, staticIPv6DNS2]
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            if !ip6.isEmpty && !NetworkValidation.isValidIPv6(ip6) && !VPNValidation.isValidIPv6CIDR(ip6) {
                toastManager.showError("静态 IPv6 地址格式无效。")
                return
            }
            if !gw6.isEmpty && !NetworkValidation.isValidIPv6(gw6) {
                toastManager.showError("IPv6 默认网关格式无效。")
                return
            }
            for entry in dns6 where !NetworkValidation.isValidIPv6(entry) {
                toastManager.showError("IPv6 DNS 地址无效：\(entry)")
                return
            }
            if !ip6.isEmpty || !gw6.isEmpty || !dns6.isEmpty {
                ipv6 = CableIPv6Config(ip: ip6, gateway: gw6, dns: dns6)
            }
        }

        guard !isSavingCable else { return }
        isSavingCable = true
        defer { isSavingCable = false }

        let targetWAN = selectedCableWAN
        let params = CableSetConfigParams(
            protocolType: cableProtocol.rawValue,
            secondwan: targetWAN.isSecondWAN,
            usbwan: targetWAN.isUSBWAN,
            username: username,
            password: password,
            ipv4: ipv4,
            ipv6: ipv6,
            vlanid: parsedVlan,
            ttl: ttlVal,
            ttlIPv6: ttl6Val,
            mtu: mtuVal
        )

        do {
            try await rpcClient.callVoid(module: "cable", method: "set_config", params: params)
            if let refreshedStatus: CableStatusResponse = try? await rpcClient.call(module: "cable", method: "get_status") {
                cableStatus = refreshedStatus
            }
            if let refreshedConfig: CableConfigResponse = try? await rpcClient.call(
                module: "cable",
                method: "get_config",
                params: CableGetConfigParams(secondwan: targetWAN.isSecondWAN, usbwan: targetWAN.isUSBWAN)
            ) {
                cableConfigs[targetWAN] = refreshedConfig
                if selectedCableWAN == targetWAN {
                    syncCableForm(for: targetWAN)
                }
            }
            toastManager.showSuccess("\(targetWAN.title)配置已应用")
        } catch RPCError.apiError(let code, let message) {
            toastManager.showError(Self.localizedCableErrorMessage(code: code, message: message))
        } catch {
            if !error.isCancellationError {
                toastManager.showError(error.localizedDescription)
            }
        }
    }

    static func localizedCableErrorMessage(code: Int, message: String) -> String {
        switch code {
        case -1:
            return "VLAN ID 冲突，请更换其他 VLAN ID。"
        case -6:
            return "VLAN 网段与 LAN 子网冲突，请调整配置。"
        default:
            return "以太网 WAN 配置失败 [\(code)]: \(message)"
        }
    }

    // MARK: - F2.2 Repeater Form & Actions

    func syncRepeaterConfigForm() {
        repeaterAutoSwitch = repeaterConfig?.auto ?? true
        repeaterLockBand = repeaterConfig?.lockBand ?? ""
    }

    func saveRepeaterConfig() async {
        isSavingRepeaterConfig = true
        defer { isSavingRepeaterConfig = false }

        let trimmedBand = repeaterLockBand.trimmingCharacters(in: .whitespacesAndNewlines)
        let params = RepeaterSetConfigParams(
            auto: repeaterAutoSwitch,
            lockBand: trimmedBand.isEmpty ? nil : trimmedBand
        )

        do {
            try await rpcClient.callVoid(module: "repeater", method: "set_config", params: params)
            if let cfg: RepeaterConfigResponse = try? await rpcClient.call(module: "repeater", method: "get_config") {
                repeaterConfig = cfg
                syncRepeaterConfigForm()
            }
            toastManager.showSuccess("中继选项已保存")
        } catch {
            toastManager.showError(error.localizedDescription)
        }
    }

    func scanRepeater(refresh: Bool, dfsSupport: Bool? = nil) async {
        isScanningRepeater = true
        repeaterScanError = nil
        defer { isScanningRepeater = false }

        let isAllBand = repeaterLockBand.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let params = RepeaterScanParams(
            allBand: isAllBand ? true : nil,
            refresh: refresh ? true : nil,
            dfs: dfsSupport
        )

        do {
            let response: RepeaterScanResponse = try await rpcClient.call(
                module: "repeater",
                method: "scan",
                params: params,
                timeoutInterval: 300
            )
            guard !Task.isCancelled else { return }
            repeaterScanAPs = response.res.sorted { $0.signal > $1.signal }
            repeaterScanError = nil
        } catch RPCError.apiError(let code, let message) {
            let msg: String
            switch code {
            case -1:
                msg = "DFS 信道检测失败，请重试。"
            case -2:
                msg = "信道探测失败，请检查无线状态。"
            default:
                msg = "扫描周围 Wi-Fi 失败 [\(code)]: \(message)"
            }
            repeaterScanError = msg
            toastManager.showError(msg)
        } catch {
            guard !error.isCancellationError else { return }
            repeaterScanError = error.localizedDescription
            toastManager.showError(error.localizedDescription)
        }
    }

    static func generateRandomLocallyAdministeredMAC() -> String {
        let hex = Array("0123456789ABCDEF")
        let localUnicastNibbles = Array("26AE")
        var octets: [String] = []
        octets.reserveCapacity(6)
        for index in 0..<6 {
            let high = hex.randomElement() ?? "0"
            let low = index == 0 ? (localUnicastNibbles.randomElement() ?? "2") : (hex.randomElement() ?? "0")
            octets.append(String([high, low]))
        }
        return octets.joined(separator: ":")
    }

    func regenerateConnectRandomMac() {
        connectRandomMac = Self.generateRandomLocallyAdministeredMAC()
    }

    func prepareConnectSheet(for ap: RepeaterScanAP) {
        selectedRepeaterAP = ap
        connectSSID = ap.ssid
        connectBSSID = ap.bssid
        connectKey = ""
        connectIdentity = ""
        connectRemember = true
        connectLockBSSID = false
        connectProtocol = .dhcp
        connectMacMode = "default"
        connectManualMac = ""
        connectRandomMac = Self.generateRandomLocallyAdministeredMAC()
        connectRandomUpdate = "none"
        connectRandomPeriodDays = 1
        connectDisguise = false
        connectAutoPortal = false
        connectTTL = ""
        connectTTLIPv6 = ""
        connectMTU = ""
        connectStaticIP = ""
        connectStaticNetmask = ""
        connectStaticGateway = ""
        connectStaticDNS1 = ""
        connectStaticDNS2 = ""
    }

    func connectRepeater(_ params: RepeaterConnectParams) async -> Bool {
        isConnectingRepeater = true
        defer { isConnectingRepeater = false }

        do {
            try await rpcClient.callVoid(
                module: "repeater",
                method: "connect",
                params: params,
                timeoutInterval: 30
            )
            async let stTask: RepeaterStatusResponse? = try? await rpcClient.call(module: "repeater", method: "get_status")
            async let savedTask: RepeaterSavedAPListResponse? = try? await rpcClient.call(module: "repeater", method: "get_saved_ap_list")
            repeaterStatus = await stTask
            repeaterSavedAPs = (await savedTask)?.res ?? repeaterSavedAPs
            toastManager.showSuccess("已连接至 \(params.ssid)")
            return true
        } catch {
            toastManager.showError(error.localizedDescription)
            return false
        }
    }

    func connectRepeaterFromForm(supportsEAP: Bool = true) async -> Bool {
        let ssid = connectSSID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !ssid.isEmpty else {
            toastManager.showError("请选择或输入 Wi-Fi 名称 (SSID)。")
            return false
        }

        let mode = selectedRepeaterAP?.securityMode ?? (connectIdentity.isEmpty ? (connectKey.isEmpty ? .open : .psk) : .enterpriseEAP)
        if mode == .enterpriseEAP && !supportsEAP {
            toastManager.showError("当前路由器固件不支持 802.1X 企业认证 (EAP) Wi-Fi 中继。")
            return false
        }
        if mode == .psk && connectKey.isEmpty {
            toastManager.showError("请输入 Wi-Fi 密码。")
            return false
        }
        if mode == .enterpriseEAP && (connectIdentity.isEmpty || connectKey.isEmpty) {
            toastManager.showError("802.1X 企业认证需要填写身份与密码。")
            return false
        }

        let ttl = parseOptionalInt(connectTTL, range: 1...255, label: "TTL")
        if let err = ttl.error { toastManager.showError(err); return false }
        let ttl6 = parseOptionalInt(connectTTLIPv6, range: 1...255, label: "IPv6 HL")
        if let err = ttl6.error { toastManager.showError(err); return false }
        let mtu = parseOptionalInt(connectMTU, range: 576...9200, label: "MTU")
        if let err = mtu.error { toastManager.showError(err); return false }

        var macConfig: RepeaterMacConfig?
        if !connectDisguise {
            switch connectMacMode {
            case "clone":
                let mac = connectManualMac.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !mac.isEmpty else {
                    toastManager.showError("请输入要克隆的 MAC 地址。")
                    return false
                }
                macConfig = RepeaterMacConfig(mode: "clone", macaddr: mac)
            case "random":
                let trimmedRandom = connectRandomMac.trimmingCharacters(in: .whitespacesAndNewlines)
                let resolvedRandom = trimmedRandom.isEmpty ? Self.generateRandomLocallyAdministeredMAC() : trimmedRandom
                let isAutoUpdate = connectRandomUpdate != "none"
                let period = connectRandomUpdate == "time" ? max(1, connectRandomPeriodDays) * 24 : nil
                macConfig = RepeaterMacConfig(
                    mode: "random",
                    macaddr: resolvedRandom,
                    update: isAutoUpdate ? connectRandomUpdate : "none",
                    period: period
                )
            default:
                macConfig = RepeaterMacConfig(mode: "default")
            }
        }

        var staticIP: String?
        var staticMask: String?
        var staticGW: String?
        var staticDNS: [String]?
        if connectProtocol == .staticIP {
            let ip = connectStaticIP.trimmingCharacters(in: .whitespacesAndNewlines)
            let mask = connectStaticNetmask.trimmingCharacters(in: .whitespacesAndNewlines)
            let gw = connectStaticGateway.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !ip.isEmpty, !mask.isEmpty, !gw.isEmpty else {
                toastManager.showError("静态 IP 模式下请填写 IP、掩码与网关。")
                return false
            }
            staticIP = ip
            staticMask = mask
            staticGW = gw
            let dnsList = [connectStaticDNS1, connectStaticDNS2]
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            staticDNS = dnsList.isEmpty ? nil : dnsList
        }

        let params = RepeaterConnectParams(
            ssid: ssid,
            remember: connectRemember,
            protocolType: connectProtocol == .staticIP ? "static" : "dhcp",
            disguise: connectDisguise,
            autoPortal: connectAutoPortal,
            key: connectKey.isEmpty ? nil : connectKey,
            identity: connectIdentity.isEmpty ? nil : connectIdentity,
            bssid: connectLockBSSID && !connectBSSID.isEmpty ? connectBSSID : nil,
            band: selectedRepeaterAP?.band,
            channel: selectedRepeaterAP?.channel,
            device: selectedRepeaterAP?.device,
            macaddr: macConfig,
            ip: staticIP,
            netmask: staticMask,
            gateway: staticGW,
            dns: staticDNS,
            ttl: ttl.value,
            ttlIPv6: ttl6.value,
            mtu: mtu.value
        )
        return await connectRepeater(params)
    }

    func connectSavedAP(_ saved: RepeaterSavedAP) async {
        let params = RepeaterConnectParams(
            ssid: saved.ssid,
            remember: true,
            protocolType: saved.protocolType ?? "dhcp",
            disguise: saved.disguise ?? false,
            autoPortal: saved.autoPortal ?? false,
            key: saved.key,
            identity: saved.identity,
            bssid: saved.bssid,
            band: saved.band,
            channel: saved.channel,
            device: nil,
            macaddr: saved.macaddr,
            ip: saved.ip,
            netmask: saved.netmask,
            gateway: saved.gateway,
            dns: saved.dns,
            ttl: saved.ttl?.value,
            ttlIPv6: saved.ttlIPv6?.value,
            mtu: saved.mtu?.value
        )
        _ = await connectRepeater(params)
    }

    func disconnectRepeater() async {
        isRunningRepeaterAction = true
        defer { isRunningRepeaterAction = false }

        do {
            try await rpcClient.callVoid(module: "repeater", method: "disconnect")
            repeaterStatus = try? await rpcClient.call(module: "repeater", method: "get_status")
            toastManager.showInfo("已断开中继连接")
        } catch {
            toastManager.showError(error.localizedDescription)
        }
    }

    func removeSavedAP(ssid: String) async {
        isRunningRepeaterAction = true
        defer { isRunningRepeaterAction = false }

        do {
            try await rpcClient.callVoid(
                module: "repeater",
                method: "remove_saved_ap",
                params: RepeaterRemoveSavedAPParams(ssid: ssid)
            )
            repeaterSavedAPs.removeAll { $0.ssid == ssid }
            toastManager.showSuccess("已移除保存的网络 \(ssid)")
        } catch {
            toastManager.showError(error.localizedDescription)
        }
    }

    func setChannelPrompt(chanPromptEn: Bool?, popupPromptEn: Bool?) async {
        do {
            let params = RepeaterChannelPrompt(chanPromptEn: chanPromptEn, popupPromptEn: popupPromptEn)
            try await rpcClient.callVoid(module: "repeater", method: "set_channel_prompt", params: params)
            repeaterChannelPrompt = params
            toastManager.showSuccess("DFS 信道提示设置已更新")
        } catch {
            toastManager.showError(error.localizedDescription)
        }
    }

    func enterBareMode() async {
        isRunningRepeaterAction = true
        defer { isRunningRepeaterAction = false }

        do {
            try await rpcClient.callVoid(module: "repeater", method: "enter_bare_mode")
            repeaterStatus = try? await rpcClient.call(module: "repeater", method: "get_status")
            toastManager.showInfo("已进入无干扰认证模式 (Bare Mode)")
        } catch {
            toastManager.showError(error.localizedDescription)
        }
    }

    func exitBareMode() async {
        isRunningRepeaterAction = true
        defer { isRunningRepeaterAction = false }

        do {
            try await rpcClient.callVoid(module: "repeater", method: "exit_bare_mode")
            repeaterStatus = try? await rpcClient.call(module: "repeater", method: "get_status")
            toastManager.showInfo("已退出无干扰认证模式")
        } catch {
            toastManager.showError(error.localizedDescription)
        }
    }

    // MARK: - F2.3 Tethering Form & Actions

    func syncTetheringForm() {
        let activeDev = tetheringStatus?.devices.first(where: { $0.use })?.device
            ?? tetheringConfig?.device
            ?? tetheringStatus?.devices.first?.device
            ?? ""
        tetheringSelectedDevice = activeDev
        tetheringTTL = tetheringConfig?.ttl.map { String($0.value) } ?? ""
        tetheringTTLIPv6 = tetheringConfig?.ttlIPv6.map { String($0.value) } ?? ""
        tetheringMTU = tetheringConfig?.mtu.map { String($0.value) } ?? ""
    }

    func connectTethering() async {
        let device = tetheringSelectedDevice.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !device.isEmpty else {
            toastManager.showError("请先插入并选择支持 USB 网络共享的手机设备。")
            return
        }

        let ttl = parseOptionalInt(tetheringTTL, range: 1...255, label: "TTL")
        if let err = ttl.error { toastManager.showError(err); return }
        let ttl6 = parseOptionalInt(tetheringTTLIPv6, range: 1...255, label: "IPv6 HL")
        if let err = ttl6.error { toastManager.showError(err); return }
        let mtu = parseOptionalInt(tetheringMTU, range: 576...9200, label: "MTU")
        if let err = mtu.error { toastManager.showError(err); return }

        isSavingTethering = true
        defer { isSavingTethering = false }

        let params = TetheringConnectParams(
            device: device,
            ttl: ttl.value,
            ttlIPv6: ttl6.value,
            mtu: mtu.value
        )
        do {
            try await rpcClient.callVoid(module: "tethering", method: "set_connect", params: params)
            tetheringStatus = try? await rpcClient.call(module: "tethering", method: "get_status")
            let cfg: EmptyArrayOrObject<TetheringConfig>? = try? await rpcClient.call(module: "tethering", method: "get_config")
            tetheringConfig = cfg?.value
            toastManager.showSuccess("USB 网络共享已连接")
        } catch {
            toastManager.showError(error.localizedDescription)
        }
    }

    func disconnectTethering() async {
        isSavingTethering = true
        defer { isSavingTethering = false }

        do {
            try await rpcClient.callVoid(module: "tethering", method: "disconnect")
            tetheringStatus = try? await rpcClient.call(module: "tethering", method: "get_status")
            toastManager.showInfo("USB 网络共享已断开")
        } catch {
            toastManager.showError(error.localizedDescription)
        }
    }

    // MARK: - F2.3 Conditional USB Modem Actions

    func selectModem(bus: String) async {
        guard bus != selectedModemBus,
              let modem = attachedUSBModems.first(where: { $0.bus == bus }) else { return }
        selectedModemBus = bus
        let physical = (modem.simcard ?? []).filter { ($0.type ?? 0) != 1 }
        if let current = modem.currentSimSlot, physical.contains(where: { $0.slot == current }) {
            selectedModemSlot = current
        } else {
            selectedModemSlot = physical.first?.slot ?? 0
        }
        await loadModemDetails()
    }

    func selectModemSlot(_ slot: Int) async {
        guard slot != selectedModemSlot else { return }
        selectedModemSlot = slot
        await loadModemDetails()
    }

    func loadModemDetails() async {
        guard let modem = activeUSBModem else { return }
        modemDetailLoadGeneration &+= 1
        let generation = modemDetailLoadGeneration
        let bus = modem.bus
        let slot = activeUSBModemSlot?.slot ?? selectedModemSlot
        let simType = activeUSBModemSlot?.type ?? 0
        let iccid = activeUSBModemSlot?.iccid ?? ""

        async let profileTask: ModemProfileListResponse? = try? await rpcClient.call(
            module: "modem",
            method: "get_profile_list",
            params: ModemProfileListParams(
                activeSlots: iccid.isEmpty ? [] : [ModemActiveSlotParam(bus: bus, slot: slot, iccid: iccid)]
            )
        )
        async let simCfgTask: ModemSimConfig? = {
            guard !iccid.isEmpty else { return nil }
            return try? await self.rpcClient.call(
                module: "modem",
                method: "get_sim_config",
                params: ModemSimConfigRequest(bus: bus, slot: slot, iccid: iccid)
            )
        }()
        async let trafficTask: ModemTrafficConfigResponse? = try? await rpcClient.call(
            module: "modem",
            method: "get_traffic_config",
            params: ModemTrafficConfigRequest(bus: bus, slot: slot, type: simType)
        )
        async let failoverTask: ModemSlotFailoverConfig? = try? await rpcClient.call(
            module: "modem",
            method: "get_slot_failover_config",
            params: ModemSlotFailoverRequest(bus: bus)
        )

        let profileResp = await profileTask
        let simCfg = await simCfgTask
        let trafficResp = await trafficTask
        let failoverResp = await failoverTask
        guard !Task.isCancelled, modemDetailLoadGeneration == generation else { return }
        modemProfiles = profileResp?.customProfiles ?? []
        modemSimConfig = simCfg ?? profileResp?.activeSlots.first
        modemTrafficConfig = trafficResp
        modemSlotFailoverConfig = failoverResp
        syncModemSimForm()
        syncModemTrafficForm()
        syncModemFailoverForm()
    }

    func syncModemTrafficForm() {
        let limit = modemTrafficConfig?.limit
        modemTrafficUsedBytes = modemTrafficConfig?.traffic?.trafficTotal?.value
            ?? activeUSBModemSlot?.trafficTotal?.value
            ?? 0
        modemTrafficSaveToFlash = limit?.saveToFlash ?? false
        modemTrafficLimitEnabled = limit?.enable ?? false

        let rawUnit = (limit?.unit ?? "GB").uppercased()
        let unit = ["KB", "MB", "GB"].contains(rawUnit) ? rawUnit : "GB"
        modemTrafficUnit = unit

        if let bytes = limit?.threshold?.value, bytes > 0 {
            let divisor: Int64
            switch unit {
            case "KB": divisor = 1024
            case "MB": divisor = 1024 * 1024
            default: divisor = 1024 * 1024 * 1024
            }
            modemTrafficThreshold = String(max(1, bytes / divisor))
        } else {
            modemTrafficThreshold = ""
        }

        let rawPeriod = limit?.resetPeriod ?? "month"
        modemTrafficResetPeriod = ["day", "week", "month", "season", "year"].contains(rawPeriod) ? rawPeriod : "month"
        modemTrafficResetHour = limit?.hour?.stringValue ?? "0"
        modemTrafficResetDay = limit?.day?.stringValue ?? "1"
        modemTrafficResetMonth = limit?.month?.stringValue ?? "1"
    }

    func syncModemFailoverForm() {
        modemFailoverEnabled = modemSlotFailoverConfig?.enableSwitch ?? false
        let fallbackSlots = activeUSBModemPhysicalSims.map(\.slot)
        let priority = modemSlotFailoverConfig?.slotPriority ?? []
        modemFailoverSlotPriority = priority.isEmpty ? fallbackSlots : priority
        modemFailoverTimingEnabled = modemSlotFailoverConfig?.enableTiming ?? false
        modemFailoverHour = modemSlotFailoverConfig?.hour ?? "00"
        modemFailoverMinute = modemSlotFailoverConfig?.min ?? "00"
    }

    func moveModemFailoverSlot(slot: Int, delta: Int) {
        guard let index = modemFailoverSlotPriority.firstIndex(of: slot) else { return }
        let target = index + delta
        guard target >= 0 && target < modemFailoverSlotPriority.count else { return }
        modemFailoverSlotPriority.swapAt(index, target)
    }

    func syncModemSimForm() {
        modemFormAPN = modemSimConfig?.apn ?? activeUSBModemSlot?.apn ?? ""
        modemFormProtocol = modemSimConfig?.protocolType ?? "qcm"
        modemFormAuth = modemSimConfig?.auth ?? "none"
        modemFormUsername = modemSimConfig?.username ?? ""
        modemFormPassword = modemSimConfig?.password ?? ""
        modemFormDialNumber = modemSimConfig?.dialNumber ?? "*99#"
        modemFormIPType = modemSimConfig?.ipType ?? 0
        modemFormTTL = modemSimConfig?.ttl.map { String($0.value) } ?? ""
        modemFormHL = modemSimConfig?.hl.map { String($0.value) } ?? ""
        modemFormMTU = modemSimConfig?.mtu.map { String($0.value) } ?? ""
        modemFormRoaming = modemSimConfig?.roaming ?? false
        modemFormRRCSeg = modemSimConfig?.rrcSeg ?? false
    }

    func connectModem() async {
        guard let modem = activeUSBModem else { return }
        let slot = activeUSBModemSlot?.slot ?? selectedModemSlot
        guard !isRunningModemAction else { return }
        isRunningModemAction = true
        defer { isRunningModemAction = false }

        do {
            try await rpcClient.callVoid(
                module: "modem",
                method: "set_connect",
                params: ModemSlotParams(bus: modem.bus, slot: slot)
            )
            toastManager.showSuccess("正在拨号连接 USB 蜂窝调制解调器")
            await refreshUSBModems()
        } catch {
            toastManager.showError(error.localizedDescription)
        }
    }

    func disconnectModem() async {
        guard let modem = activeUSBModem else { return }
        let slot = activeUSBModemSlot?.slot ?? selectedModemSlot
        guard !isRunningModemAction else { return }
        isRunningModemAction = true
        defer { isRunningModemAction = false }

        do {
            try await rpcClient.callVoid(
                module: "modem",
                method: "disconnect",
                params: ModemSlotParams(bus: modem.bus, slot: slot)
            )
            toastManager.showInfo("已断开 USB 蜂窝调制解调器")
            await refreshUSBModems()
        } catch {
            toastManager.showError(error.localizedDescription)
        }
    }

    func saveModemSimConfig() async {
        guard let modem = activeUSBModem, let sim = activeUSBModemSlot else { return }
        let ttl = parseOptionalInt(modemFormTTL, range: 1...255, label: "TTL")
        if let err = ttl.error { toastManager.showError(err); return }
        let hl = parseOptionalInt(modemFormHL, range: 1...255, label: "HL")
        if let err = hl.error { toastManager.showError(err); return }
        let mtu = parseOptionalInt(modemFormMTU, range: 576...9200, label: "MTU")
        if let err = mtu.error { toastManager.showError(err); return }

        guard !isRunningModemAction else { return }
        isRunningModemAction = true
        defer { isRunningModemAction = false }

        let params = ModemSetSimConfigParams(
            bus: modem.bus,
            slot: sim.slot,
            iccid: sim.iccid ?? "",
            apn: modemFormAPN.trimmingCharacters(in: .whitespacesAndNewlines),
            ttl: ttl.value,
            hl: hl.value,
            mtu: mtu.value,
            ipType: modemFormIPType,
            roaming: modemFormRoaming,
            rrcSeg: modemFormRRCSeg,
            protocolType: modemFormProtocol,
            device: modemSimConfig?.device,
            service: modemSimConfig?.service,
            auth: modemFormAuth,
            username: modemFormUsername.isEmpty ? nil : modemFormUsername,
            password: modemFormPassword.isEmpty ? nil : modemFormPassword,
            dialNumber: modemFormDialNumber.isEmpty ? nil : modemFormDialNumber
        )

        do {
            try await rpcClient.callVoid(module: "modem", method: "set_sim_config", params: params)
            toastManager.showSuccess("SIM 拨号参数已保存")
            await loadModemDetails()
        } catch {
            toastManager.showError(error.localizedDescription)
        }
    }

    func unlockModemSimPin(_ pinCode: String) async -> Bool {
        guard let modem = activeUSBModem, let sim = activeUSBModemSlot else { return false }
        let trimmed = pinCode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            toastManager.showError("请输入 SIM PIN 码。")
            return false
        }

        guard !isRunningModemAction else { return false }
        isRunningModemAction = true
        defer { isRunningModemAction = false }

        do {
            try await rpcClient.callVoid(
                module: "modem",
                method: "set_sim_pin_code",
                params: ModemPinCodeParams(bus: modem.bus, iccid: sim.iccid ?? "", pinCode: trimmed),
                timeoutInterval: 30
            )
            modemPINCounterRemaining = nil
            toastManager.showSuccess("SIM PIN 解锁成功")
            await refreshUSBModems()
            return true
        } catch RPCError.apiError(let code, let message) {
            if code == 20002022 {
                toastManager.showError("PIN 码错误，请核对后重试。")
            } else if code == 20002045 {
                toastManager.showError("调制解调器正在初始化，请稍后再试。")
            } else {
                toastManager.showError("PIN 解锁失败 [\(code)]: \(message)")
            }
            return false
        } catch {
            toastManager.showError(error.localizedDescription)
            return false
        }
    }

    func sendModemATCommand(_ command: String) async {
        guard let modem = activeUSBModem else { return }
        let trimmed = command.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            toastManager.showError("请输入 AT 指令。")
            return
        }

        guard !isRunningModemAction else { return }
        isRunningModemAction = true
        defer { isRunningModemAction = false }

        do {
            let result: ModemATCommandResponse = try await rpcClient.call(
                module: "modem",
                method: "send_at_command",
                params: ModemATCommandParams(bus: modem.bus, command: trimmed, slot: activeUSBModemSlot?.slot ?? selectedModemSlot),
                timeoutInterval: 300
            )
            modemATOutput = result.response ?? "(空响应)"
        } catch RPCError.apiError(let code, let message) {
            if code == 20002005 {
                toastManager.showError("不支持或未知的 AT 指令。")
            } else {
                toastManager.showError("AT 指令执行失败 [\(code)]: \(message)")
            }
        } catch {
            toastManager.showError(error.localizedDescription)
        }
    }

    func saveModemTrafficConfigFromForm(clearUsed: Bool = false) async {
        guard let modem = activeUSBModem else { return }
        let slot = activeUSBModemSlot?.slot ?? selectedModemSlot
        let simType = activeUSBModemSlot?.type ?? 0

        var thresholdBytes: Int64?
        if !clearUsed && modemTrafficLimitEnabled {
            let trimmed = modemTrafficThreshold.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let val = Int64(trimmed), (1...99_999).contains(val) else {
                toastManager.showError("流量限额阈值必须是 1 到 99999 之间的整数。")
                return
            }
            let multiplier: Int64
            switch modemTrafficUnit {
            case "KB": multiplier = 1024
            case "MB": multiplier = 1024 * 1024
            default: multiplier = 1024 * 1024 * 1024
            }
            thresholdBytes = val * multiplier
        } else if let existing = modemTrafficConfig?.limit?.threshold?.value {
            thresholdBytes = existing
        }

        let targetBytes: Int64 = clearUsed ? 0 : modemTrafficUsedBytes
        let limit = ModemTrafficLimit(
            enable: modemTrafficLimitEnabled,
            threshold: thresholdBytes.map { FlexibleInt64($0) },
            unit: modemTrafficUnit,
            resetPeriod: modemTrafficResetPeriod,
            hour: FlexibleStringOrInt(modemTrafficResetHour),
            day: FlexibleStringOrInt(modemTrafficResetDay),
            month: (modemTrafficResetPeriod == "season" || modemTrafficResetPeriod == "year")
                ? FlexibleStringOrInt(modemTrafficResetMonth)
                : nil,
            slot: slot,
            type: simType,
            saveToFlash: modemTrafficSaveToFlash
        )
        let params = ModemSetTrafficConfigParams(
            bus: modem.bus,
            slot: slot,
            type: simType,
            traffic: ModemTrafficStats(slot: slot, type: simType, trafficTotal: FlexibleInt64(targetBytes)),
            limit: limit
        )
        await saveModemTrafficConfig(params, isClearAction: clearUsed)
    }

    func saveModemTrafficConfig(_ params: ModemSetTrafficConfigParams, isClearAction: Bool = false) async {
        guard !isRunningModemAction else { return }
        isRunningModemAction = true
        defer { isRunningModemAction = false }

        do {
            try await rpcClient.callVoid(module: "modem", method: "set_traffic_config", params: params)
            modemTrafficConfig = ModemTrafficConfigResponse(traffic: params.traffic, limit: params.limit)
            syncModemTrafficForm()
            toastManager.showSuccess(isClearAction ? "已清零已用流量统计" : "流量限额设置已更新")
        } catch {
            toastManager.showError(error.localizedDescription)
        }
    }

    func saveModemSlotFailoverConfigFromForm() async {
        guard let modem = activeUSBModem else { return }
        let payload = ModemSlotFailoverConfig(
            bus: modem.bus,
            enableSwitch: modemFailoverEnabled,
            slotPriority: modemFailoverSlotPriority,
            enableTiming: modemFailoverTimingEnabled,
            hour: modemFailoverHour,
            min: modemFailoverMinute
        )
        await saveModemSlotFailoverConfig(payload)
    }

    func saveModemSlotFailoverConfig(_ config: ModemSlotFailoverConfig) async {
        guard !isRunningModemAction else { return }
        isRunningModemAction = true
        defer { isRunningModemAction = false }

        do {
            try await rpcClient.callVoid(module: "modem", method: "set_slot_failover_config", params: config)
            modemSlotFailoverConfig = config
            syncModemFailoverForm()
            toastManager.showSuccess("卡槽切换策略已更新")
        } catch {
            toastManager.showError(error.localizedDescription)
        }
    }

    func saveModemProfile(_ params: ModemSetProfileParams) async {
        guard !isRunningModemAction else { return }
        isRunningModemAction = true
        defer { isRunningModemAction = false }

        do {
            try await rpcClient.callVoid(module: "modem", method: "set_profile", params: params)
            toastManager.showSuccess("APN 配置文件已保存")
            await loadModemDetails()
        } catch {
            toastManager.showError(error.localizedDescription)
        }
    }

    func removeModemProfile(id: Int) async {
        guard !isRunningModemAction else { return }
        isRunningModemAction = true
        defer { isRunningModemAction = false }

        do {
            try await rpcClient.callVoid(
                module: "modem",
                method: "remove_profile",
                params: ModemRemoveProfileParams(id: id)
            )
            toastManager.showSuccess("APN 配置文件已删除")
            await loadModemDetails()
        } catch {
            toastManager.showError(error.localizedDescription)
        }
    }

    func rebootModem(hardwareReset: Bool = false) async {
        guard let modem = activeUSBModem else { return }
        guard !isRunningModemAction else { return }
        isRunningModemAction = true
        defer { isRunningModemAction = false }

        do {
            let result: ModemRebootResponse = try await rpcClient.call(
                module: "modem",
                method: "reboot_modem",
                params: ModemRebootParams(bus: modem.bus, hwReboot: hardwareReset),
                timeoutInterval: 30
            )
            let wait = result.waitTime ?? 30
            toastManager.showInfo("调制解调器正在重启，预计等待 \(wait) 秒")
        } catch {
            toastManager.showError(error.localizedDescription)
        }
    }

    func loadModemDebugInfo() async {
        guard let modem = activeUSBModem else { return }
        do {
            let debugResp: ModemDebugResponse = try await rpcClient.call(
                module: "modem",
                method: "get_debug_msg",
                params: ModemDebugRequest(bus: modem.bus)
            )
            modemDebugLines = debugResp.rawLines
        } catch {
            toastManager.showError(error.localizedDescription)
        }
    }

    private func refreshUSBModems() async {
        let modemsResp: ModemModemsInfoResult? = try? await rpcClient.call(
            module: "modem",
            method: "get_modems_info"
        )
        attachedUSBModems = (modemsResp?.modems ?? []).filter { $0.type == nil || $0.type == 1 }
        await loadModemDetails()
    }

    // MARK: - F2.4 Multi-WAN (`kmwan.*`)

    func loadMultiWAN(hiddenFeatures: [String] = []) async {
        multiWANIsLoading = true
        multiWANErrorMessage = nil
        defer { multiWANIsLoading = false }

        do {
            async let configTask: MultiWANConfigResponse = rpcClient.call(
                module: "kmwan",
                method: "get_config"
            )
            async let statusTask: MultiWANStatusResponse = rpcClient.call(
                module: "kmwan",
                method: "get_status"
            )
            async let sensitivityTask: MultiWANSensitivityEnvelope = rpcClient.call(
                module: "kmwan",
                method: "get_sensitivity"
            )

            let config = try await configTask
            let status = try await statusTask
            let sensitivity = try await sensitivityTask

            let hiddenSet = Set(hiddenFeatures)
            let visible = config.interfaces.filter { !hiddenSet.contains($0.interface) }
            let hidden = config.interfaces.filter { hiddenSet.contains($0.interface) }

            multiWANConfig = config
            multiWANMode = MultiWANMode(rawValue: config.mode) ?? .failover
            multiWANPriorityOrder = visible.sorted { $0.metric < $1.metric }.map(\.interface)
            multiWANHiddenInterfaces = hidden.map(\.interface)
            multiWANWeights = Dictionary(visible.map { ($0.interface, $0.weight) }, uniquingKeysWith: { _, latest in latest })
            multiWANStatusByInterface = Dictionary(status.interfaces.map { ($0.interface, $0) }, uniquingKeysWith: { _, latest in latest })
            multiWANSensitivity = sensitivity.sensitivity
        } catch {
            if !error.isCancellationError {
                multiWANErrorMessage = error.localizedDescription
            }
        }
    }

    func moveMultiWANPriority(from source: IndexSet, to destination: Int) {
        var updated = multiWANPriorityOrder
        let items = source.sorted().map { updated[$0] }
        for index in source.sorted(by: >) {
            updated.remove(at: index)
        }
        let adjustedDest = destination - source.filter { $0 < destination }.count
        updated.insert(contentsOf: items, at: max(0, min(adjustedDest, updated.count)))
        multiWANPriorityOrder = updated
    }

    func moveMultiWANInterface(interface: String, delta: Int) {
        guard let currentIndex = multiWANPriorityOrder.firstIndex(of: interface) else { return }
        let targetIndex = currentIndex + delta
        guard targetIndex >= 0 && targetIndex < multiWANPriorityOrder.count else { return }
        multiWANPriorityOrder.swapAt(currentIndex, targetIndex)
    }

    func saveMultiWANConfig(forceLowWeightCount: Bool = false, hiddenFeatures: [String] = []) async {
        if multiWANMode == .loadBalance && !forceLowWeightCount {
            let activeWeightCount = multiWANPriorityOrder.filter { (multiWANWeights[$0] ?? 0) > 0 }.count
            if activeWeightCount < 2 {
                showWeightWarningConfirmation = true
                return
            }
        }

        multiWANIsSaving = true
        defer { multiWANIsSaving = false }

        let updates: [MultiWANInterfaceConfigUpdate]
        switch multiWANMode {
        case .failover:
            let ordered = multiWANPriorityOrder + multiWANHiddenInterfaces
            updates = ordered.enumerated().map { index, iface in
                MultiWANInterfaceConfigUpdate(interface: iface, metric: index + 1)
            }
        case .loadBalance:
            updates = multiWANPriorityOrder.map { iface in
                MultiWANInterfaceConfigUpdate(interface: iface, weight: multiWANWeights[iface] ?? 1)
            }
        }

        let request = MultiWANSetConfigRequest(mode: multiWANMode.rawValue, interfaces: updates)

        do {
            try await rpcClient.callVoid(module: "kmwan", method: "set_config", params: request)
            toastManager.showSuccess("多线负载策略已应用")
            await loadMultiWAN(hiddenFeatures: hiddenFeatures)
        } catch {
            toastManager.showError(error.localizedDescription)
        }
    }

    func saveMultiWANInterfaceTracking(_ draft: MultiWANInterfaceConfig, hiddenFeatures: [String] = []) async -> Bool {
        let ipv4Filtered = draft.trackIPv4
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let ipv6Filtered = draft.trackIPv6
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        if draft.enableCheck {
            if (draft.trackProto == MultiWANTrackProto.ipv4.rawValue
                || draft.trackProto == MultiWANTrackProto.both.rawValue),
               ipv4Filtered.count < 2 {
                toastManager.showError("启用 IPv4 检测时至少需要填写 2 个有效的追踪 IPv4 地址。")
                return false
            }
            if (draft.trackProto == MultiWANTrackProto.ipv6.rawValue
                || draft.trackProto == MultiWANTrackProto.both.rawValue),
               ipv6Filtered.count < 2 {
                toastManager.showError("启用 IPv6 检测时至少需要填写 2 个有效的追踪 IPv6 地址。")
                return false
            }
        }

        multiWANIsSavingInterface = true
        defer { multiWANIsSavingInterface = false }

        let request: MultiWANSetInterfaceRequest
        if !draft.enableCheck {
            request = MultiWANSetInterfaceRequest(
                interface: draft.interface,
                enableCheck: false,
                trackProto: nil,
                trackMethod: nil,
                trackMode: nil,
                trackIPv4: nil,
                trackIPv6: nil,
                enableSSL: nil
            )
        } else {
            let includeIPv4 = draft.trackProto != MultiWANTrackProto.ipv6.rawValue
            let includeIPv6 = draft.trackProto != MultiWANTrackProto.ipv4.rawValue
            let includeSSL = draft.trackMethod == MultiWANTrackMethod.http.rawValue
            request = MultiWANSetInterfaceRequest(
                interface: draft.interface,
                enableCheck: true,
                trackProto: draft.trackProto,
                trackMethod: draft.trackMethod,
                trackMode: draft.trackMode,
                trackIPv4: includeIPv4 ? ipv4Filtered : nil,
                trackIPv6: includeIPv6 ? ipv6Filtered : nil,
                enableSSL: includeSSL ? draft.enableSSL : nil
            )
        }

        do {
            try await rpcClient.callVoid(module: "kmwan", method: "set_interface", params: request)
            toastManager.showSuccess("\(multiWANDisplayName(for: draft.interface)) 状态跟踪设置已保存")
            await loadMultiWAN(hiddenFeatures: hiddenFeatures)
            return true
        } catch {
            toastManager.showError(error.localizedDescription)
            return false
        }
    }

    func saveMultiWANSensitivity(_ sensitivity: MultiWANSensitivity) async -> Bool {
        multiWANIsSavingSensitivity = true
        defer { multiWANIsSavingSensitivity = false }

        var sanitized = sensitivity
        if sanitized.level == MultiWANSensitivityLevel.custom.rawValue {
            sanitized.val = min(90, max(1, sanitized.val))
        }

        do {
            try await rpcClient.callVoid(
                module: "kmwan",
                method: "set_sensitivity",
                params: MultiWANSensitivityEnvelope(sensitivity: sanitized)
            )
            multiWANSensitivity = sanitized
            toastManager.showSuccess("灵敏度设置已更新")
            return true
        } catch {
            toastManager.showError(error.localizedDescription)
            return false
        }
    }

    func multiWANDisplayName(for iface: String) -> String {
        let hasSecondWAN = multiWANConfig?.interfaces.contains(where: { $0.interface == "secondwan" }) ?? false
        switch iface {
        case "wan":
            return hasSecondWAN ? "以太网 WAN 1" : "以太网 WAN"
        case "secondwan":
            return "以太网 WAN 2"
        case "usbwan":
            return "USB 以太网"
        case "wwan":
            return "无线中继"
        case "tethering":
            return "USB 网络共享"
        default:
            if iface.hasPrefix("modem") {
                return "蜂窝网络"
            }
            return iface
        }
    }

    func multiWANHealthTone(
        for config: MultiWANInterfaceConfig
    ) -> (label: String, tone: StatusBadgeView.StatusTone, partialWarning: String?) {
        guard let st = multiWANStatusByInterface[config.interface] else {
            return ("未知", .neutral, nil)
        }
        let v4 = st.statusV4
        let v6 = st.statusV6

        if !config.enableCheck {
            if v4 == 0 || v6 == 0 {
                return ("在线", .positive, nil)
            }
            return ("离线", .neutral, nil)
        }

        switch config.trackProto {
        case MultiWANTrackProto.ipv4.rawValue:
            switch v4 {
            case 0: return ("在线", .positive, nil)
            case 2: return ("异常", .warning, nil)
            default: return ("离线", .neutral, nil)
            }
        case MultiWANTrackProto.ipv6.rawValue:
            switch v6 {
            case 0: return ("在线", .positive, nil)
            case 2: return ("异常", .warning, nil)
            default: return ("离线", .neutral, nil)
            }
        default:
            if v4 == 0 || v6 == 0 {
                let partial: String?
                if v4 == 0 && v6 != 0 {
                    partial = "仅 IPv4 在线，IPv6 离线"
                } else if v6 == 0 && v4 != 0 {
                    partial = "仅 IPv6 在线，IPv4 离线"
                } else {
                    partial = nil
                }
                return ("在线", .positive, partial)
            }
            if v4 == 2 || v6 == 2 {
                return ("异常", .warning, nil)
            }
            return ("离线", .neutral, nil)
        }
    }

    // MARK: - F2.4 Network Mode (`netmode.*`)

    func loadNetworkMode() async {
        netmodeLoadGeneration &+= 1
        let generation = netmodeLoadGeneration
        netmodeIsLoading = true
        netmodeErrorMessage = nil
        defer {
            if netmodeLoadGeneration == generation {
                netmodeIsLoading = false
            }
        }

        do {
            let response: NetmodeGetResponse = try await rpcClient.call(
                module: "netmode",
                method: "get_mode"
            )
            guard !Task.isCancelled, netmodeLoadGeneration == generation else { return }
            let resolved = NetworkModeOption(rawValue: response.mode) ?? .router
            currentNetworkMode = resolved
            selectedNetworkMode = resolved
            networkMode = Self.systemModeInt(for: resolved)
            netmodeMask = response.mask
            netmodeMAC = response.mac
        } catch {
            guard !error.isCancellationError, netmodeLoadGeneration == generation else { return }
            netmodeErrorMessage = error.localizedDescription
        }
    }

    private static func systemModeInt(for option: NetworkModeOption) -> Int {
        switch option {
        case .router: return RouterMode.router.rawValue
        case .wds: return RouterMode.wds.rawValue
        case .relay: return RouterMode.relay.rawValue
        case .ap: return RouterMode.ap.rawValue
        case .passthrough: return RouterMode.passthrough.rawValue
        }
    }

    func validatePreconditionsForMode(_ target: NetworkModeOption, supportsSecondWAN: Bool) async -> String? {
        if target == .router {
            return nil
        }

        do {
            let portsResp: CablePortsConfigResponse = try await rpcClient.call(
                module: "cable",
                method: "get_ports_config"
            )
            let portsByName = Dictionary(portsResp.ports.map { ($0.name, $0) }, uniquingKeysWith: { _, latest in latest })

            let wanCheck: CheckWANCableResponse = try await rpcClient.call(
                module: "network",
                method: "check_wan_cable",
                params: CheckWANCableRequest(),
                timeoutInterval: 20
            )

            let secondwanCheck: CheckWANCableResponse?
            if supportsSecondWAN {
                secondwanCheck = try await rpcClient.call(
                    module: "network",
                    method: "check_wan_cable",
                    params: CheckWANCableRequest(secondwan: true),
                    timeoutInterval: 20
                )
            } else {
                secondwanCheck = nil
            }

            let usbwanCheck: CheckWANCableResponse
            do {
                usbwanCheck = try await rpcClient.call(
                    module: "network",
                    method: "check_wan_cable",
                    params: CheckWANCableRequest(usbwan: true),
                    timeoutInterval: 20
                )
            } catch RPCError.apiError(let code, _) where code == -4 {
                usbwanCheck = CheckWANCableResponse(cableEnabled: false, maccloneEnabled: false)
            }

            if wanCheck.maccloneEnabled {
                return "您正在使用克隆 MAC 地址，切换模式前请先在网口/WAN 设置中恢复出厂 MAC 地址。"
            }

            if target == .ap {
                let wanPort = portsByName["wan"]
                let wanSilk = wanPort?.silk ?? "WAN"
                guard wanPort?.mode == "wan" && wanCheck.cableEnabled else {
                    return "要设置成 AP 模式，请将 \(wanSilk) 配置为 WAN 口并插入网线。"
                }
                if secondwanCheck?.cableEnabled == true {
                    let silk = portsByName["secondwan"]?.silk ?? "WAN2"
                    return "请从 \(silk) 处拔掉以太网网线。"
                }
                if usbwanCheck.cableEnabled {
                    return "请从 USB WAN 处拔掉以太网适配器网线。"
                }
                return nil
            }

            if target == .relay || target == .wds {
                if wanCheck.cableEnabled || secondwanCheck?.cableEnabled == true || usbwanCheck.cableEnabled {
                    return "切换到无线扩展/WDS 模式前，请先拔掉插入 WAN/LAN/USB 网口的以太网网线。"
                }
                return nil
            }

            return nil
        } catch {
            return "预检网口状态失败：\(error.localizedDescription)"
        }
    }

    func scanWiFiForBridgeMode(refresh: Bool = false) async {
        bridgeIsScanning = true
        bridgeScanError = nil
        defer { bridgeIsScanning = false }

        do {
            let response: RepeaterScanResponse = try await rpcClient.call(
                module: "repeater",
                method: "scan",
                params: RepeaterScanParams(allBand: true, refresh: refresh ? true : nil, dfs: true),
                timeoutInterval: 300
            )
            bridgeScanAPs = response.res.sorted { $0.signal > $1.signal }
        } catch {
            bridgeScanError = error.localizedDescription
            toastManager.showError(error.localizedDescription)
        }
    }

    func applyNetworkMode(
        _ target: NetworkModeOption,
        ap: RepeaterScanAP? = nil,
        key: String? = nil,
        identity: String? = nil,
        supportsSecondWAN: Bool = true,
        supportsEAP: Bool = true
    ) async -> Bool {
        let trimmedKey = key?.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedIdentity = identity?.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasIdentity = !(trimmedIdentity?.isEmpty ?? true)

        if target == .relay || target == .wds {
            guard let ap else {
                toastManager.showError("请选择要连接的上级 Wi-Fi 网络。")
                return false
            }
            switch ap.securityMode {
            case .open:
                break
            case .psk:
                guard let trimmedKey, !trimmedKey.isEmpty else {
                    toastManager.showError("请输入 Wi-Fi 密码。")
                    return false
                }
            case .enterpriseEAP:
                guard supportsEAP else {
                    toastManager.showError("当前路由器固件不支持 802.1X 企业认证 (EAP) 桥接。")
                    return false
                }
                guard hasIdentity, let trimmedKey, !trimmedKey.isEmpty else {
                    toastManager.showError("802.1X 企业认证需要填写身份与密码。")
                    return false
                }
            }
        }

        if let validationError = await validatePreconditionsForMode(target, supportsSecondWAN: supportsSecondWAN) {
            toastManager.showError(validationError)
            return false
        }

        let request: NetmodeSetRequest
        switch target {
        case .router, .ap, .passthrough:
            request = NetmodeSetRequest(mode: target.rawValue)
        case .relay, .wds:
            guard let ap else {
                toastManager.showError("请选择要连接的上级 Wi-Fi 网络。")
                return false
            }
            request = NetmodeSetRequest(
                mode: target.rawValue,
                ssid: ap.ssid,
                key: (trimmedKey?.isEmpty == false) ? trimmedKey : nil,
                identity: hasIdentity ? trimmedIdentity : nil
            )
        }

        netmodeIsSaving = true
        defer { netmodeIsSaving = false }

        do {
            let response: NetmodeSetResponse = try await rpcClient.call(
                module: "netmode",
                method: "set_mode",
                params: request,
                timeoutInterval: 60
            )
            currentNetworkMode = target
            selectedNetworkMode = target
            networkMode = Self.systemModeInt(for: target)
            if target == .router {
                lastRouterLANIP = response.lanip
                if let lanip = response.lanip, !lanip.isEmpty {
                    toastManager.showSuccess("已切换至路由模式，管理地址：\(lanip)")
                } else {
                    toastManager.showSuccess("已切换至路由模式")
                }
            } else {
                postBridgeAccessGuidance = target == .relay
                    ? "路由器已切换为无线扩展模式 (Relay)。若当前设备丢失连接，请连接上级 Wi-Fi 并通过上级路由器分配的新 IP 访问管理界面。"
                    : "路由器已切换为 \(target.title)。请通过上级路由器分配的新 IP 地址重新访问路由器管理界面。"
                toastManager.showSuccess("已切换至 \(target.title)")
            }
            return true
        } catch RPCError.apiError(let code, let message) {
            toastManager.showError(
                Self.localizedNetmodeErrorMessage(code: code, message: message, hasIdentity: hasIdentity)
            )
            return false
        } catch {
            toastManager.showError(error.localizedDescription)
            return false
        }
    }

    static func localizedNetmodeErrorMessage(code: Int, message: String, hasIdentity: Bool) -> String {
        switch code {
        case 1:
            return "连接上级 Wi-Fi 失败。"
        case 2:
            return "获取 IP 地址失败。"
        case 3:
            return "LAN 子网与上级 Wi-Fi 子网冲突，请先修改路由器 LAN 网段。"
        case 4:
            return hasIdentity
                ? "企业级 Wi-Fi 认证失败，请检查用户名和密码。"
                : "Wi-Fi 密码错误，请检查后重试。"
        default:
            return "切换失败 [\(code)]: \(message)"
        }
    }

    // MARK: - Helpers

    private func parseOptionalInt(_ raw: String, range: ClosedRange<Int>, label: String) -> (value: Int?, error: String?) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return (nil, nil) }
        guard let value = Int(trimmed), range.contains(value) else {
            return (nil, "\(label) 必须是 \(range.lowerBound) 到 \(range.upperBound) 之间的整数。")
        }
        return (value, nil)
    }
}
