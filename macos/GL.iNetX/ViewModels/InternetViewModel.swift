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
    @ObservationIgnored var internetLoadGeneration: Int = 0
    @ObservationIgnored var modemDetailLoadGeneration: Int = 0
    @ObservationIgnored var multiWANLoadGeneration: Int = 0
    @ObservationIgnored var netmodeLoadGeneration: Int = 0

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

    func checkCableInsertedSafe(for wanType: CableWANType) async -> CheckWANCableResponse? {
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

    // MARK: - Helpers

    func parseOptionalInt(_ raw: String, range: ClosedRange<Int>, label: String) -> (value: Int?, error: String?) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return (nil, nil) }
        guard let value = Int(trimmed), range.contains(value) else {
            return (nil, L10n.Internet.mustIntegerBetween(label, range.lowerBound, range.upperBound))
        }
        return (value, nil)
    }
}
