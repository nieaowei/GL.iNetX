import Foundation

extension SystemAdminViewModel {
    // MARK: - F4.3 Admin Password

    @discardableResult
    func changeAdminPassword(
        username: String = "root",
        oldPassword: String,
        newPassword: String,
        confirmPassword: String,
        appViewModel: RouterAppViewModel? = nil
    ) async -> Bool {
        guard !isSavingPassword else { return false }
        passwordGeneration &+= 1
        let generation = passwordGeneration

        if let validationError = SystemAdminValidation.validatePasswordChange(
            oldPassword: oldPassword,
            newPassword: newPassword,
            confirmPassword: confirmPassword
        ) {
            passwordErrorMessage = validationError
            toastManager.showError(validationError)
            return false
        }

        passwordErrorMessage = nil
        isSavingPassword = true
        defer {
            if generation == passwordGeneration {
                isSavingPassword = false
            }
        }

        do {
            let trimmedUser = username.trimmingCharacters(in: .whitespacesAndNewlines)
            let effectiveUser = trimmedUser.isEmpty ? "root" : trimmedUser
            try await rpcClient.callVoid(
                module: "system",
                method: "set_password",
                params: SystemSetPasswordParams(
                    username: effectiveUser,
                    oldPassword: oldPassword,
                    newPassword: newPassword
                )
            )
            guard generation == passwordGeneration, !Task.isCancelled else { return false }

            // Poll /ping.svg briefly without triggering challenge/login using stale credentials.
            for attempt in 0..<3 {
                if await rpcClient.pingRouter(timeoutInterval: 5) {
                    break
                }
                if attempt < 2 {
                    try? await Task.sleep(for: timing.pingRetryInterval)
                }
            }

            if let appViewModel {
                await appViewModel.disconnectAfterPasswordChange()
            } else {
                await rpcClient.disconnect()
            }
            toastManager.showSuccess("管理员密码修改成功，请使用新密码重新登录。")
            return true
        } catch {
            guard generation == passwordGeneration else { return false }
            let message = Self.mapPasswordChangeError(error)
            passwordErrorMessage = message
            if !Self.isCancellationError(error) {
                toastManager.showError(message)
            }
            return false
        }
    }

    // MARK: - F4.3 Timezone

    func loadTimezone() async {
        timezoneGeneration &+= 1
        let generation = timezoneGeneration

        if !hasLoadedTimezone {
            isLoadingTimezone = true
        }
        timezoneErrorMessage = nil

        defer {
            if generation == timezoneGeneration {
                isLoadingTimezone = false
            }
        }

        do {
            async let configTask: TimezoneConfigResponse = rpcClient.call(module: "system", method: "get_timezone_config")
            async let listTask: TimezoneListResponse? = try? await rpcClient.call(module: "system", method: "get_timezone_list")

            let cfg = try await configTask
            let list = await listTask
            guard generation == timezoneGeneration, !Task.isCancelled else { return }

            timezoneConfig = cfg
            if let list {
                timezoneList = list.timezoneList
            }
            if let matched = timezoneList.first(where: { $0.matches(zonename: cfg.zonename) }) {
                selectedZonenameDraft = matched.zonename
                selectedTimezoneDraft = matched.timezone
            } else {
                selectedZonenameDraft = cfg.zonename
                selectedTimezoneDraft = cfg.timezone
            }
            hasLoadedTimezone = true
        } catch {
            guard generation == timezoneGeneration else { return }
            if !Self.isCancellationError(error) {
                if !hasLoadedTimezone {
                    timezoneErrorMessage = error.localizedDescription
                }
                toastManager.showError("加载时区配置失败：\(error.localizedDescription)")
            }
        }
    }

    @discardableResult
    func saveTimezone(
        zonename: String,
        timezone: String,
        syncLocalTime: Bool = false,
        localTimestamp: Int64? = nil
    ) async -> Bool {
        guard !isSavingTimezone else { return false }
        let trimmedZone = zonename.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedTZ = timezone.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedZone.isEmpty, !trimmedTZ.isEmpty else {
            toastManager.showError("请选择有效的时区。")
            return false
        }

        isSavingTimezone = true
        defer { isSavingTimezone = false }

        let localTimePayload: Int64? = syncLocalTime
            ? (localTimestamp ?? Int64(Date().timeIntervalSince1970))
            : nil

        do {
            try await rpcClient.callVoid(
                module: "system",
                method: "set_timezone_config",
                params: TimezoneSetConfigParams(
                    zonename: trimmedZone,
                    timezone: trimmedTZ,
                    localtime: localTimePayload
                )
            )
            if let updated: TimezoneConfigResponse = try? await rpcClient.call(module: "system", method: "get_timezone_config") {
                timezoneConfig = updated
                if let matched = timezoneList.first(where: { $0.matches(zonename: updated.zonename) }) {
                    selectedZonenameDraft = matched.zonename
                    selectedTimezoneDraft = matched.timezone
                } else {
                    selectedZonenameDraft = updated.zonename
                    selectedTimezoneDraft = updated.timezone
                }
            }
            toastManager.showSuccess(syncLocalTime ? "已同步本机时间与时区设置" : "时区设置已保存")
            return true
        } catch {
            if !Self.isCancellationError(error) {
                toastManager.showError("保存时区设置失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    // MARK: - F4.3 Scheduled Tasks (`timer.*`)

    func loadTimedTasks(systemInfo: SystemInfoResponse?) async {
        timedTaskGeneration &+= 1
        let generation = timedTaskGeneration

        if !hasLoadedTimedTasks {
            isLoadingTimedTasks = true
        }
        timedTasksErrorMessage = nil

        defer {
            if generation == timedTaskGeneration {
                isLoadingTimedTasks = false
            }
        }

        let supportsLED = systemInfo?.supportsLED ?? true
        // Explicitly never call timer.get_screen / timer.set_screen when supportsLCDSchedule == false.

        do {
            async let rebootTask: RebootTimerConfig = rpcClient.call(module: "timer", method: "get_reboot")
            async let wifiTask: WiFiTimerResponse = rpcClient.call(module: "timer", method: "get_wifi")
            async let ledTask: LEDPowerTimerConfig? = supportsLED
                ? (try? await rpcClient.call(module: "timer", method: "get_led"))
                : nil

            let (rebootCfg, wifiResp, ledCfg) = try await (rebootTask, wifiTask, ledTask)
            guard generation == timedTaskGeneration, !Task.isCancelled else { return }

            rebootTimerConfig = rebootCfg
            rebootTimerConfigDraft = rebootCfg
            wifiBandTimerDrafts = wifiResp.bandDrafts()
            wifiFunc2G = wifiResp.wifiFunc2G
            wifiFunc5G = wifiResp.wifiFunc5G
            wifiFuncMLD = wifiResp.wifiFuncMLD
            if let ledCfg {
                ledTimerConfig = ledCfg
                ledTimerConfigDraft = ledCfg
            }
            hasLoadedTimedTasks = true
        } catch {
            guard generation == timedTaskGeneration else { return }
            if !Self.isCancellationError(error) {
                if !hasLoadedTimedTasks {
                    timedTasksErrorMessage = error.localizedDescription
                }
                toastManager.showError("加载定时任务配置失败：\(error.localizedDescription)")
            }
        }
    }

    @discardableResult
    func saveLEDTimer(_ config: LEDPowerTimerConfig) async -> Bool {
        guard !isSavingLEDTimer else { return false }
        if config.enable && !config.hasDistinctOnOffTimes {
            toastManager.showError("开启 LED 定时任务时，开启时间与关闭时间不能相同。")
            return false
        }

        isSavingLEDTimer = true
        defer { isSavingLEDTimer = false }

        do {
            try await rpcClient.callVoid(
                module: "timer",
                method: "set_led",
                params: config
            )
            if let updated: LEDPowerTimerConfig = try? await rpcClient.call(module: "timer", method: "get_led") {
                ledTimerConfigDraft = updated
                ledTimerConfig = updated
            } else {
                ledTimerConfigDraft = config
                ledTimerConfig = config
            }
            toastManager.showSuccess("LED 定时任务已保存")
            return true
        } catch {
            if !Self.isCancellationError(error) {
                toastManager.showError("保存 LED 定时任务失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func saveRebootTimer(_ config: RebootTimerConfig) async -> Bool {
        guard !isSavingRebootTimer else { return false }
        isSavingRebootTimer = true
        defer { isSavingRebootTimer = false }

        do {
            try await rpcClient.callVoid(
                module: "timer",
                method: "set_reboot",
                params: config
            )
            if let updated: RebootTimerConfig = try? await rpcClient.call(module: "timer", method: "get_reboot") {
                rebootTimerConfigDraft = updated
                rebootTimerConfig = updated
            } else {
                rebootTimerConfigDraft = config
                rebootTimerConfig = config
            }
            toastManager.showSuccess("定时重启任务已保存")
            return true
        } catch {
            if !Self.isCancellationError(error) {
                toastManager.showError("保存定时重启失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func saveWiFiTimer(_ drafts: [WiFiBandTimerDraft]) async -> Bool {
        guard !isSavingWiFiTimer else { return false }
        let normalizedDrafts = drafts
            .filter { !$0.isUnsupportedBand }
            .map { draft in
                var copy = draft
                if copy.isMLD {
                    copy.activeFunc = WiFiTimerFunc.turnOnOff.rawValue
                }
                return copy
            }

        for draft in normalizedDrafts where !draft.hasDistinctTimesWhenEnabled {
            let errLabel = draft.isPowerSwitchActive
                ? "降功率时间与恢复时间"
                : "开启时间与关闭时间"
            toastManager.showError("\(draft.bandDisplayName) 的\(errLabel)不能相同。")
            return false
        }

        let payload = WiFiTimerSetParams(bandDrafts: normalizedDrafts)

        isSavingWiFiTimer = true
        defer { isSavingWiFiTimer = false }

        do {
            try await rpcClient.callVoid(
                module: "timer",
                method: "set_wifi",
                params: payload
            )
            if let updated: WiFiTimerResponse = try? await rpcClient.call(module: "timer", method: "get_wifi") {
                wifiBandTimerDrafts = updated.bandDrafts()
                wifiFunc2G = updated.wifiFunc2G
                wifiFunc5G = updated.wifiFunc5G
                wifiFuncMLD = updated.wifiFuncMLD
            } else {
                wifiBandTimerDrafts = normalizedDrafts
            }
            toastManager.showSuccess("Wi-Fi 定时任务已保存")
            return true
        } catch {
            if !Self.isCancellationError(error) {
                toastManager.showError("保存 Wi-Fi 定时任务失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    // MARK: - F4.4 Physical Toggle Switch (`switch-button.*`)

    func loadSwitchButton(
        systemInfo: SystemInfoResponse? = nil,
        systemMode: Int? = nil
    ) async {
        switchButtonGeneration &+= 1
        let generation = switchButtonGeneration

        if !hasLoadedSwitchButton {
            isLoadingSwitchButton = true
        }
        switchButtonErrorMessage = nil

        defer {
            if generation == switchButtonGeneration {
                isLoadingSwitchButton = false
            }
        }

        do {
            async let funcsTask: SwitchButtonFuncsResponse = rpcClient.call(module: "switch-button", method: "get_funcs")
            async let configTask: SwitchButtonConfigResponse = rpcClient.call(module: "switch-button", method: "get_config")
            async let vpnTask: VPNTunnelListResponse? = (systemInfo?.supportsVPN != false)
                ? (try? await rpcClient.call(module: "vpn-client", method: "get_tunnel"))
                : nil
            async let repeaterTask: RepeaterSavedAPListResponse? = try? await rpcClient.call(
                module: "repeater",
                method: "get_saved_ap_list"
            )

            let (funcsResp, cfgResp, vpnResp, repeaterResp) = try await (
                funcsTask,
                configTask,
                vpnTask,
                repeaterTask
            )
            guard generation == switchButtonGeneration, !Task.isCancelled else { return }

            currentRouterMode = systemMode
            switchFuncs = Self.filterSwitchFuncs(funcsResp.funcs, routerMode: systemMode)
            switchConfig = cfgResp
            selectedSwitchFuncDraft = cfgResp.funcName
            selectedSwitchSubFuncDraft = cfgResp.subFunc
            vpnTunnels = (vpnResp?.tunnels ?? []) + (vpnResp?.defaultTunnels ?? [])
            savedRepeaterAPs = repeaterResp?.res ?? []
            hasLoadedSwitchButton = true
        } catch {
            guard generation == switchButtonGeneration else { return }
            if !Self.isCancellationError(error) {
                if !hasLoadedSwitchButton {
                    switchButtonErrorMessage = error.localizedDescription
                }
                toastManager.showError("加载物理开关配置失败：\(error.localizedDescription)")
            }
        }
    }

    @discardableResult
    func applySwitchButton(funcName: String, subFunc: String?) async -> Bool {
        guard !isSavingSwitchButton else { return false }
        let effectiveSubFunc = normalizedSubFunc(for: funcName, candidate: subFunc)

        if funcName == "none" {
            return await performSetSwitchConfig(funcName: "none", subFunc: nil, sync: false)
        }

        isSavingSwitchButton = true
        do {
            let syncResp: SwitchButtonSyncCheckResponse = try await rpcClient.call(
                module: "switch-button",
                method: "check_sync_status",
                params: SwitchButtonSyncCheckParams(funcName: funcName, subFunc: effectiveSubFunc)
            )
            isSavingSwitchButton = false

            if let errMsg = syncResp.errMsg?.trimmingCharacters(in: .whitespacesAndNewlines), !errMsg.isEmpty {
                toastManager.showError("检查开关同步状态失败：\(errMsg)")
                return false
            }

            if syncResp.needsUserConfirmationToSync {
                pendingSyncConfirmation = SwitchButtonPendingSyncConfirmation(
                    funcName: funcName,
                    subFunc: effectiveSubFunc
                )
                return false
            }

            return await performSetSwitchConfig(funcName: funcName, subFunc: effectiveSubFunc, sync: false)
        } catch {
            isSavingSwitchButton = false
            if !Self.isCancellationError(error) {
                toastManager.showError("检查开关状态失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func confirmSwitchButtonSync(sync: Bool) async -> Bool {
        guard let pending = pendingSyncConfirmation else { return false }
        pendingSyncConfirmation = nil
        return await performSetSwitchConfig(
            funcName: pending.funcName,
            subFunc: pending.subFunc,
            sync: sync
        )
    }

    func cancelSwitchButtonSync() {
        pendingSyncConfirmation = nil
    }

    private func performSetSwitchConfig(funcName: String, subFunc: String?, sync: Bool) async -> Bool {
        guard !isSavingSwitchButton else { return false }
        isSavingSwitchButton = true
        defer { isSavingSwitchButton = false }

        do {
            try await rpcClient.callVoid(
                module: "switch-button",
                method: "set_config",
                params: SwitchButtonSetConfigParams(
                    funcName: funcName,
                    subFunc: subFunc,
                    sync: sync
                )
            )
            if let refreshed: SwitchButtonConfigResponse = try? await rpcClient.call(module: "switch-button", method: "get_config") {
                switchConfig = refreshed
                selectedSwitchFuncDraft = refreshed.funcName
                selectedSwitchSubFuncDraft = refreshed.subFunc
            } else {
                switchConfig = SwitchButtonConfigResponse(funcName: funcName, subFunc: subFunc)
                selectedSwitchFuncDraft = funcName
                selectedSwitchSubFuncDraft = subFunc
            }
            toastManager.showSuccess("物理开关功能已更新")
            return true
        } catch {
            if !Self.isCancellationError(error) {
                toastManager.showError("保存物理开关设置失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    func normalizedSubFunc(for funcName: String, candidate: String?) -> String? {
        guard let item = switchFuncs.first(where: { $0.funcName == funcName }),
              let subs = item.subFunc,
              !subs.isEmpty else {
            return nil
        }
        if let candidate, subs.contains(where: { $0.funcName == candidate }) {
            return candidate
        }
        return subs.first?.funcName
    }

    func displayLabel(forSwitchFunc funcName: String) -> String {
        switch funcName {
        case "none": return "无操作（禁用物理开关）"
        case "wifi": return "Wi-Fi 开关"
        case "led": return "LED 指示灯开关"
        case "adguardhome": return "AdGuard Home 开关"
        case "tor": return "Tor 服务开关"
        case "repeater": return "中继 (Repeater) 开关"
        case "vpn", "vpn_client", "wireguard", "openvpn": return "VPN 客户端开关"
        default: return funcName
        }
    }

    func displayLabel(forSwitchSubFunc subFunc: String, parentFunc: String) -> String {
        if subFunc == "main_wifi" {
            return "主 Wi-Fi（2.4G / 5G）"
        }
        if parentFunc.contains("vpn") {
            if let tunnel = vpnTunnels.first(where: { $0.tunnelID.stringValue == subFunc || $0.cfgID == subFunc }) {
                return tunnel.name.isEmpty ? "隧道 \(subFunc)" : "\(tunnel.name) (\(subFunc))"
            }
        }
        return subFunc
    }

    static func filterSwitchFuncs(
        _ funcs: [SwitchButtonFuncItem],
        routerMode: Int?
    ) -> [SwitchButtonFuncItem] {
        guard let routerMode, routerMode != 0 else {
            return funcs
        }
        // In non-router mode (AP / Relay / WDS), WebUI restricts switch-button to wifi (main_wifi) and led.
        return funcs.compactMap { item in
            guard item.funcName == "wifi" || item.funcName == "led" else {
                return nil
            }
            if item.funcName == "wifi", let subs = item.subFunc {
                let filteredSubs = subs.filter { $0.funcName == "main_wifi" }
                return SwitchButtonFuncItem(funcName: item.funcName, subFunc: filteredSubs)
            }
            return item
        }
    }

}
