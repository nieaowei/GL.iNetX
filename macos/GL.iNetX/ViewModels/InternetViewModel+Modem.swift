import Foundation

extension InternetViewModel {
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
            toastManager.showSuccess(L10n.Internet.Modem.dialingUsbCellularModem)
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
            toastManager.showInfo(L10n.Internet.Modem.usbCellularModemDisconnected)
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
            toastManager.showSuccess(L10n.Internet.Modem.simDialParametersSaved)
            await loadModemDetails()
        } catch {
            toastManager.showError(error.localizedDescription)
        }
    }

    func unlockModemSimPin(_ pinCode: String) async -> Bool {
        guard let modem = activeUSBModem, let sim = activeUSBModemSlot else { return false }
        let trimmed = pinCode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            toastManager.showError(L10n.Internet.Modem.pleaseEnterTheSimPin)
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
            toastManager.showSuccess(L10n.Internet.Modem.simPinUnlocked)
            await refreshUSBModems()
            return true
        } catch RPCError.apiError(let code, let message) {
            if code == 20002022 {
                toastManager.showError(L10n.Internet.Modem.incorrectPinVerifyTryAgain)
            } else if code == 20002045 {
                toastManager.showError(L10n.Internet.Modem.modemInitializingTryAgainLater)
            } else {
                toastManager.showError(L10n.Internet.Modem.pinUnlockFailed(code, message))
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
            toastManager.showError(L10n.Internet.Modem.pleaseEnterAnAtCommand)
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
            modemATOutput = result.response ?? L10n.Internet.Modem.emptyResponse
        } catch RPCError.apiError(let code, let message) {
            if code == 20002005 {
                toastManager.showError(L10n.Internet.Modem.unsupportedOrUnknownAtCommand)
            } else {
                toastManager.showError(L10n.Internet.Modem.atCommandFailed(code, message))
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
                toastManager.showError(L10n.Internet.Modem.trafficLimitThresholdMustInteger)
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
            toastManager.showSuccess(isClearAction ? L10n.Internet.Modem.dataUsageStatisticsReset : L10n.Internet.Modem.trafficLimitSettingsUpdated)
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
            toastManager.showSuccess(L10n.Internet.Modem.simSlotSwitchingPolicyUpdated)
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
            toastManager.showSuccess(L10n.Internet.Modem.apnProfileSaved)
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
            toastManager.showSuccess(L10n.Internet.Modem.apnProfileDeleted)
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
            toastManager.showInfo(L10n.Internet.Modem.modemRebootingEstimatedWaitS(wait))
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

}
