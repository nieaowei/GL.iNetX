import Foundation

extension ApplicationsM3cViewModel {
    // MARK: - F3.6D-2 Avahi Daemon (`avahi-daemon.*`, 65s timeout)

    func activateAvahiView() {
        isAvahiViewActive = true
    }

    func deactivateAvahiView() {
        isAvahiViewActive = false
        avahiLoadGeneration &+= 1
        avahiPollBox.cancel()
    }

    func loadAvahi(isBackgroundRefresh: Bool = false) async {
        guard isAvahiViewActive != false else { return }
        avahiLoadGeneration &+= 1
        let generation = avahiLoadGeneration

        if !hasLoadedAvahi && !isBackgroundRefresh {
            isLoadingAvahi = true
        }
        avahiErrorMessage = nil

        defer {
            if generation == avahiLoadGeneration {
                isLoadingAvahi = false
            }
        }

        do {
            async let configTask: AvahiConfigResponse = rpcClient.call(
                module: "avahi-daemon",
                method: "get_config",
                timeoutInterval: 65
            )
            async let statusTask: AvahiStatusResponse = rpcClient.call(
                module: "avahi-daemon",
                method: "get_status",
                timeoutInterval: 65
            )
            let (config, status) = try await (configTask, statusTask)
            guard generation == avahiLoadGeneration, !Task.isCancelled, isAvahiViewActive != false else { return }

            avahiConfig = config
            avahiStatus = status
            hasLoadedAvahi = true
            startAvahiPolling()
        } catch {
            guard generation == avahiLoadGeneration, !error.isCancellationError else { return }
            if !hasLoadedAvahi {
                avahiErrorMessage = error.localizedDescription
            } else {
                toastManager.showError(L10n.Apps.SDK4.failedToLoadAvahiConfiguration(error.localizedDescription))
            }
        }
    }

    func refreshAvahiStatus() async {
        guard isAvahiViewActive != false else { return }
        if let status: AvahiStatusResponse = try? await rpcClient.call(
            module: "avahi-daemon",
            method: "get_status",
            timeoutInterval: 65
        ) {
            if avahiStatus != status {
                avahiStatus = status
            }
        }
    }

    @discardableResult
    func saveAvahiConfig(settings: [String: [String: String]], apply: Bool) async -> Bool {
        guard !isBusyAvahi else { return false }
        let generation = avahiLoadGeneration
        isBusyAvahi = true
        defer { isBusyAvahi = false }

        do {
            let resp: AvahiSetConfigResponse = try await rpcClient.call(
                module: "avahi-daemon",
                method: "set_config",
                params: AvahiSetConfigParams(
                    settings: settings,
                    revision: avahiConfig.revision,
                    apply: apply
                ),
                timeoutInterval: 65
            )
            avahiConfig = AvahiConfigResponse(
                schema: avahiConfig.schema,
                settings: settings,
                revision: resp.revision ?? avahiConfig.revision,
                interfaces: avahiConfig.interfaces
            )
            if let warning = resp.warning, !warning.isEmpty {
                toastManager.showInfo(L10n.Apps.SDK4.configurationSaved(warning))
            } else if apply {
                toastManager.showSuccess(resp.stopped == true ? L10n.Apps.SDK4.configurationSavedTakesEffectNext : L10n.Apps.settingsSavedAndApplied)
            } else {
                toastManager.showSuccess(L10n.Apps.SDK4.avahiSettingsSaved)
            }
            if isAvahiViewActive != false, generation == avahiLoadGeneration, !Task.isCancelled {
                await refreshAvahiStatus()
            }
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Apps.SDK4.failedToSaveAvahiSettings(error.localizedDescription))
            }
            return false
        }
    }

    @discardableResult
    func performAvahiServiceAction(_ action: String) async -> Bool {
        guard !isBusyAvahi else { return false }
        let generation = avahiLoadGeneration
        isBusyAvahi = true
        defer { isBusyAvahi = false }

        do {
            try await rpcClient.callVoid(
                module: "avahi-daemon",
                method: "service",
                params: SDK4ServiceActionParams(action: action),
                timeoutInterval: 65
            )
            toastManager.showSuccess(L10n.Apps.SDK4.avahiServiceActionCompleted(action))
            if isAvahiViewActive != false, generation == avahiLoadGeneration, !Task.isCancelled {
                await refreshAvahiStatus()
            }
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Apps.SDK4.avahiServiceActionFailed(error.localizedDescription))
            }
            return false
        }
    }

    @discardableResult
    func toggleAvahiUmdns() async -> Bool {
        guard let umdns = avahiStatus.umdns, umdns.installed, !isBusyAvahi else {
            return false
        }
        let generation = avahiLoadGeneration
        let enable = !umdns.running && !umdns.enabled
        isBusyAvahi = true
        defer { isBusyAvahi = false }

        do {
            let resp: AvahiUmdnsActionResponse = try await rpcClient.call(
                module: "avahi-daemon",
                method: enable ? "enable_umdns" : "disable_umdns",
                timeoutInterval: 65
            )
            if resp.missing == true {
                toastManager.showInfo(L10n.Apps.SDK4.umdnsNotInstalledSystem)
            } else {
                toastManager.showSuccess(enable ? L10n.Apps.SDK4.umdnsServiceEnabled : L10n.Apps.SDK4.umdnsServiceDisabledAvoidConflicts)
            }
            if isAvahiViewActive != false, generation == avahiLoadGeneration, !Task.isCancelled {
                await refreshAvahiStatus()
            }
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Apps.SDK4.failedToToggleUmdns(error.localizedDescription))
            }
            return false
        }
    }

    func loadAvahiLogs() async {
        guard !isLoadingAvahiLogs else { return }
        isLoadingAvahiLogs = true
        defer { isLoadingAvahiLogs = false }

        do {
            let resp: MomoTextResponse = try await rpcClient.call(
                module: "avahi-daemon",
                method: "get_logs",
                timeoutInterval: 65
            )
            avahiLogText = resp.text
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Apps.SDK4.failedToReadAvahiLogs(error.localizedDescription))
            }
        }
    }

    func startAvahiPolling() {
        guard isAvahiViewActive != false else {
            avahiPollBox.cancel()
            return
        }
        let token = avahiPollBox.nextGeneration()
        let interval = timing.sdk4PollInterval
        let task = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                guard !Task.isCancelled,
                      let self,
                      self.avahiPollBox.isCurrent(token),
                      self.isAvahiViewActive != false else { break }
                if !self.isBusyAvahi {
                    await self.refreshAvahiStatus()
                }
            }
        }
        avahiPollBox.setTask(task)
    }

    // MARK: - F3.6D-3 UDP Discovery Relay (`udp-discovery-relay.*`, 30s timeout)

    func activateUDPRelayView() {
        isUDPRelayViewActive = true
    }

    func deactivateUDPRelayView() {
        isUDPRelayViewActive = false
        udpRelayLoadGeneration &+= 1
        udpRelayPollBox.cancel()
    }

    func loadUDPRelay(isBackgroundRefresh: Bool = false) async {
        guard isUDPRelayViewActive != false else { return }
        udpRelayLoadGeneration &+= 1
        let generation = udpRelayLoadGeneration

        if !hasLoadedUDPRelay && !isBackgroundRefresh {
            isLoadingUDPRelay = true
        }
        udpRelayErrorMessage = nil

        defer {
            if generation == udpRelayLoadGeneration {
                isLoadingUDPRelay = false
            }
        }

        do {
            async let configTask: UDPRelayConfigResponse = rpcClient.call(
                module: "udp-discovery-relay",
                method: "get_config",
                timeoutInterval: 30
            )
            async let statusTask: UDPRelayStatusResponse = rpcClient.call(
                module: "udp-discovery-relay",
                method: "get_status",
                timeoutInterval: 30
            )
            let (config, status) = try await (configTask, statusTask)
            guard generation == udpRelayLoadGeneration, isUDPRelayViewActive != false, !Task.isCancelled else { return }

            udpRelayConfig = config
            udpRelayStatus = status
            hasLoadedUDPRelay = true
            startUDPRelayPolling()
        } catch {
            guard generation == udpRelayLoadGeneration, !error.isCancellationError else { return }
            if !hasLoadedUDPRelay {
                udpRelayErrorMessage = error.localizedDescription
            } else {
                toastManager.showError(L10n.Apps.SDK4.failedLoadUdpDiscoveryRelay(error.localizedDescription))
            }
        }
    }

    func refreshUDPRelayStatus() async {
        guard isUDPRelayViewActive != false else { return }
        if let status: UDPRelayStatusResponse = try? await rpcClient.call(
            module: "udp-discovery-relay",
            method: "get_status",
            timeoutInterval: 30
        ) {
            if udpRelayStatus != status {
                udpRelayStatus = status
            }
        }
    }

    @discardableResult
    func saveUDPRelayConfig(settings: UDPRelaySettings, apply: Bool) async -> Bool {
        guard !isBusyUDPRelay else { return false }
        let generation = udpRelayLoadGeneration
        isBusyUDPRelay = true
        defer { isBusyUDPRelay = false }

        do {
            let resp: UDPRelaySetConfigResponse = try await rpcClient.call(
                module: "udp-discovery-relay",
                method: "set_config",
                params: UDPRelaySetConfigParams(
                    settings: settings,
                    revision: udpRelayConfig.revision,
                    apply: apply
                ),
                timeoutInterval: 30
            )
            udpRelayConfig = UDPRelayConfigResponse(
                interfaces: udpRelayConfig.interfaces,
                revision: resp.revision ?? udpRelayConfig.revision,
                settings: settings
            )
            if let warning = resp.warning, !warning.isEmpty {
                toastManager.showInfo(L10n.Apps.SDK4.configurationSaved(warning))
            } else {
                toastManager.showSuccess(apply && resp.applied == true ? L10n.Apps.SDK4.settingsSavedAndReloaded : L10n.Apps.SDK4.udpRelaySettingsSaved)
            }
            if isUDPRelayViewActive != false, generation == udpRelayLoadGeneration, !Task.isCancelled {
                await refreshUDPRelayStatus()
            }
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Apps.SDK4.failedSaveUdpRelaySettings(error.localizedDescription))
            }
            return false
        }
    }

    @discardableResult
    func resetUDPRelayConfig() async -> Bool {
        guard !isBusyUDPRelay else { return false }
        let generation = udpRelayLoadGeneration
        isBusyUDPRelay = true
        defer { isBusyUDPRelay = false }

        do {
            try await rpcClient.callVoid(
                module: "udp-discovery-relay",
                method: "reset",
                params: UDPRelayResetParams(revision: udpRelayConfig.revision),
                timeoutInterval: 30
            )
            toastManager.showSuccess(L10n.Apps.SDK4.restoredLocalsendDefaultSettings)
            if isUDPRelayViewActive != false, generation == udpRelayLoadGeneration, !Task.isCancelled {
                await loadUDPRelay(isBackgroundRefresh: true)
            }
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Apps.SDK4.failedToRestoreDefaultSettings(error.localizedDescription))
            }
            return false
        }
    }

    @discardableResult
    func performUDPRelayServiceAction(_ action: String) async -> Bool {
        guard !isBusyUDPRelay else { return false }
        let generation = udpRelayLoadGeneration
        isBusyUDPRelay = true
        defer { isBusyUDPRelay = false }

        do {
            try await rpcClient.callVoid(
                module: "udp-discovery-relay",
                method: "service",
                params: SDK4ServiceActionParams(action: action),
                timeoutInterval: 30
            )
            toastManager.showSuccess(L10n.Apps.SDK4.udpRelayServiceActionCompleted(action))
            if isUDPRelayViewActive != false, generation == udpRelayLoadGeneration, !Task.isCancelled {
                await refreshUDPRelayStatus()
            }
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Apps.SDK4.udpRelayActionFailed(error.localizedDescription))
            }
            return false
        }
    }

    func loadUDPRelayLogs() async {
        guard !isLoadingUDPRelayLogs else { return }
        isLoadingUDPRelayLogs = true
        defer { isLoadingUDPRelayLogs = false }

        do {
            let resp: MomoTextResponse = try await rpcClient.call(
                module: "udp-discovery-relay",
                method: "get_logs",
                timeoutInterval: 30
            )
            udpRelayLogText = resp.text
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Apps.SDK4.failedReadUdpRelayLogs(error.localizedDescription))
            }
        }
    }

    func startUDPRelayPolling() {
        guard isUDPRelayViewActive != false else {
            udpRelayPollBox.cancel()
            return
        }
        let token = udpRelayPollBox.nextGeneration()
        let interval = timing.sdk4PollInterval
        let task = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                guard !Task.isCancelled,
                      let self,
                      self.udpRelayPollBox.isCurrent(token),
                      self.isUDPRelayViewActive != false else { break }
                if !self.isBusyUDPRelay {
                    await self.refreshUDPRelayStatus()
                }
            }
        }
        udpRelayPollBox.setTask(task)
    }

    // MARK: - F3.6D-4 Generic Unknown SDK4 Plugin Fallback

    func loadGenericSDK4Plugin(module: String) async {
        genericLoadGeneration &+= 1
        let generation = genericLoadGeneration
        genericPluginModule = module
        isLoadingGenericPlugin = true
        genericPluginErrorMessage = nil
        hasLoadedGenericPlugin = false
        genericPluginStatus = nil
        genericPluginConfig = nil
        genericPluginLogs = nil

        defer {
            if generation == genericLoadGeneration {
                isLoadingGenericPlugin = false
            }
        }

        async let statusTask: M3cJSONValue? = try? rpcClient.call(module: module, method: "get_status", timeoutInterval: 30)
        async let configTask: M3cJSONValue? = try? rpcClient.call(module: module, method: "get_config", timeoutInterval: 30)
        async let logsTask: MomoTextResponse? = try? rpcClient.call(module: module, method: "get_logs", timeoutInterval: 30)

        let (statusVal, configVal, logsVal) = await (statusTask, configTask, logsTask)
        guard generation == genericLoadGeneration, !Task.isCancelled else { return }

        genericPluginStatus = statusVal
        genericPluginConfig = configVal
        genericPluginLogs = logsVal?.text

        if statusVal == nil && configVal == nil {
            genericPluginErrorMessage = L10n.Apps.SDK4.pluginModuleDidNotRespond(module)
        } else {
            hasLoadedGenericPlugin = true
        }
    }

    @discardableResult
    func performGenericSDK4ServiceAction(module: String, action: String) async -> Bool {
        guard !isMutatingGenericPlugin else { return false }
        isMutatingGenericPlugin = true
        defer { isMutatingGenericPlugin = false }

        do {
            try await rpcClient.callVoid(
                module: module,
                method: "service",
                params: SDK4ServiceActionParams(action: action),
                timeoutInterval: 30
            )
            await loadGenericSDK4Plugin(module: module)
            toastManager.showSuccess(L10n.Apps.SDK4.sentTheCommand(module, action))
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Apps.SDK4.failedPerformPluginServiceOperation(error.localizedDescription))
            }
            return false
        }
    }
}
