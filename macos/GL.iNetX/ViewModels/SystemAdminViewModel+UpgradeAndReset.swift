import Foundation

extension SystemAdminViewModel {
    // MARK: - F4.2 Firmware Upgrade & DPI Library Upgrade

    func loadUpgradeState() async {
        upgradeGeneration &+= 1
        let generation = upgradeGeneration

        if !hasLoadedUpgrade {
            isLoadingUpgrade = true
        }
        upgradeErrorMessage = nil
        if !isWaitingForRebootRecovery {
            rebootRecoverySucceeded = false
            rebootRecoveryTimeoutMessage = nil
        }

        defer {
            if generation == upgradeGeneration {
                isLoadingUpgrade = false
            }
        }

        do {
            async let cfgTask: UpgradeConfigResponse = rpcClient.call(module: "upgrade", method: "get_config")
            async let dpiTask: DPIConfigResponse? = try? await rpcClient.call(module: "dpi", method: "get_dpi_config")

            let cfg = try await cfgTask
            let dpi = await dpiTask
            guard generation == upgradeGeneration, !Task.isCancelled else { return }

            upgradeConfig = cfg
            upgradeAutoCheckDraft = cfg.upgradeEnable
            if let dpi {
                dpiConfig = dpi
            }
            hasLoadedUpgrade = true
        } catch {
            guard generation == upgradeGeneration else { return }
            if !error.isCancellationError {
                if !hasLoadedUpgrade {
                    upgradeErrorMessage = error.localizedDescription
                }
                toastManager.showError(L10n.System.Upgrade.failedLoadFirmwareUpgradeSettings(error.localizedDescription))
            }
        }
    }

    @discardableResult
    func saveUpgradeAutoCheck(_ enabled: Bool) async -> Bool {
        guard !isSavingUpgradeConfig else { return false }
        isSavingUpgradeConfig = true
        let previous = upgradeAutoCheckDraft
        upgradeAutoCheckDraft = enabled
        defer { isSavingUpgradeConfig = false }

        do {
            try await rpcClient.callVoid(
                module: "upgrade",
                method: "set_config",
                params: UpgradeSetConfigParams(upgradeEnable: enabled)
            )
            upgradeConfig = UpgradeConfigResponse(upgradeEnable: enabled, prompt: upgradeConfig?.prompt)
            toastManager.showSuccess(enabled ? L10n.System.Upgrade.automaticFirmwareUpdateCheckTurnedOn : L10n.System.Upgrade.automaticFirmwareUpdateCheckTurned)
            return true
        } catch {
            upgradeAutoCheckDraft = previous
            if !error.isCancellationError {
                toastManager.showError(L10n.System.Upgrade.failedSaveAutoUpdateSettings(error.localizedDescription))
            }
            return false
        }
    }

    @discardableResult
    func checkFirmwareOnline() async -> Bool {
        guard !isCheckingOnlineFirmware else { return false }
        isCheckingOnlineFirmware = true
        defer { isCheckingOnlineFirmware = false }

        do {
            let result: OnlineFirmwareCheckResponse = try await rpcClient.call(
                module: "upgrade",
                method: "check_firmware_online",
                timeoutInterval: 30
            )
            onlineCheckResult = result
            hasCheckedOnline = true
            if result.hasNewVersion, let version = result.versionNew {
                toastManager.showInfo(L10n.System.Upgrade.newFirmwareAvailable(version))
            } else {
                toastManager.showSuccess(L10n.System.Upgrade.currentFirmwareUpDate)
            }
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.System.Upgrade.failedToCheckOnlineFirmware(error.localizedDescription))
            }
            return false
        }
    }

    @discardableResult
    func startOnlineUpgrade(keepConfig: Bool, keepPackage: Bool) async -> Bool {
        guard !isOnlineUpgrading else { return false }
        isOnlineUpgrading = true
        onlineUpgradeNeedsReboot = false

        do {
            let startResp: OnlineUpgradeStartResponse = try await rpcClient.call(
                module: "upgrade",
                method: "upgrade_online",
                params: OnlineUpgradeParams(keepConfig: keepConfig, keepPackage: keepPackage),
                timeoutInterval: 30
            )
            if startResp.needRebootFlag == true {
                onlineUpgradeNeedsReboot = true
                isOnlineUpgrading = false
                toastManager.showInfo(L10n.System.Upgrade.insufficientAvailableMemoryDeviceReboot)
                return false
            }

            onlineUpgradeStatus = OnlineUpgradeStatusResponse(status: 1, percent: 0)
            startOnlineUpgradePolling()
            return true
        } catch {
            isOnlineUpgrading = false
            if !error.isCancellationError {
                toastManager.showError(L10n.System.Upgrade.failedToStartOnlineUpgrade(error.localizedDescription))
            }
            return false
        }
    }

    private func startOnlineUpgradePolling() {
        let token = onlineUpgradePollBox.nextGeneration()
        let interval = timing.onlineUpgradePollInterval
        let task = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                guard !Task.isCancelled,
                      let self,
                      self.onlineUpgradePollBox.isCurrent(token),
                      self.isOnlineUpgrading else { break }

                do {
                    let status: OnlineUpgradeStatusResponse = try await self.rpcClient.call(
                        module: "upgrade",
                        method: "get_online_upgrade_status",
                        timeoutInterval: 180
                    )
                    guard self.onlineUpgradePollBox.isCurrent(token) else { break }
                    if self.onlineUpgradeStatus != status {
                        self.onlineUpgradeStatus = status
                    }

                    if status.isReadyToInstall {
                        self.isOnlineUpgrading = false
                        self.onlineUpgradePollBox.cancel()
                        self.toastManager.showSuccess(L10n.System.Upgrade.onlineFirmwareDownloadVerificationComplete)
                        break
                    } else if status.isTerminalEndedOrFailed {
                        self.isOnlineUpgrading = false
                        self.onlineUpgradePollBox.cancel()
                        self.toastManager.showError(status.statusDescription)
                        break
                    }
                } catch {
                    if !error.isCancellationError {
                        self.isOnlineUpgrading = false
                        self.onlineUpgradePollBox.cancel()
                        self.toastManager.showError(L10n.System.Upgrade.failedCheckOnlineUpgradeProgress(error.localizedDescription))
                    }
                    break
                }
            }
        }
        onlineUpgradePollBox.setTask(task)
    }

    @discardableResult
    func cancelOnlineUpgrade() async -> Bool {
        onlineUpgradePollBox.cancel()
        do {
            try await rpcClient.callVoid(module: "upgrade", method: "upgrade_online_cancel")
            isOnlineUpgrading = false
            onlineUpgradeStatus = nil
            toastManager.showInfo(L10n.System.Upgrade.onlineUpgradeCancelled)
            return true
        } catch {
            isOnlineUpgrading = false
            if !error.isCancellationError {
                toastManager.showError(L10n.System.Upgrade.failedToCancelOnlineUpgrade(error.localizedDescription))
            }
            return false
        }
    }

    @discardableResult
    func uploadAndCheckLocalFirmware(fileURL: URL) async -> Bool {
        guard !isUploadingLocalFirmware && !isCheckingLocalFirmware else { return false }

        let accessing = fileURL.startAccessingSecurityScopedResource()
        defer {
            if accessing {
                fileURL.stopAccessingSecurityScopedResource()
            }
        }

        let fileSize: Int64
        do {
            let attributes = try FileManager.default.attributesOfItem(atPath: fileURL.path)
            fileSize = (attributes[.size] as? NSNumber)?.int64Value ?? 0
        } catch {
            toastManager.showError(L10n.System.Upgrade.failedReadLocalFirmwareFile(error.localizedDescription))
            return false
        }

        guard fileSize > 0 else {
            toastManager.showError(L10n.System.Upgrade.firmwareFileEmptySelectAnother)
            return false
        }

        let filename = fileURL.lastPathComponent.isEmpty ? "firmware.img" : fileURL.lastPathComponent
        localSelectedFilename = filename
        localCheckResult = nil
        isUploadingLocalFirmware = true

        do {
            try await rpcClient.upload(
                toRemotePath: "/tmp/firmware.img",
                fileURL: fileURL,
                timeoutInterval: 180
            )
        } catch {
            isUploadingLocalFirmware = false
            if !error.isCancellationError {
                toastManager.showError(Self.mapFirmwareUploadError(error))
            }
            return false
        }

        isUploadingLocalFirmware = false
        return await checkUploadedLocalFirmware(filename: filename)
    }

    @discardableResult
    func uploadAndCheckLocalFirmwareData(filename: String, data: Data) async -> Bool {
        guard !isUploadingLocalFirmware && !isCheckingLocalFirmware else { return false }
        guard !data.isEmpty else {
            toastManager.showError(L10n.System.Upgrade.firmwareFileEmptySelectAnother)
            return false
        }

        localSelectedFilename = filename
        localCheckResult = nil
        isUploadingLocalFirmware = true

        do {
            try await rpcClient.uploadData(
                toRemotePath: "/tmp/firmware.img",
                filename: filename,
                data: data,
                timeoutInterval: 180
            )
        } catch {
            isUploadingLocalFirmware = false
            if !error.isCancellationError {
                toastManager.showError(Self.mapFirmwareUploadError(error))
            }
            return false
        }

        isUploadingLocalFirmware = false
        return await checkUploadedLocalFirmware(filename: filename)
    }

    private func checkUploadedLocalFirmware(filename: String) async -> Bool {
        isCheckingLocalFirmware = true
        defer { isCheckingLocalFirmware = false }

        do {
            let result: LocalFirmwareCheckResponse = try await rpcClient.call(
                module: "upgrade",
                method: "check_firmware_local",
                timeoutInterval: 180
            )
            localCheckResult = result
            // Matches native WebUI (`gl-sdk4-ui-upgradeview`): both `keep_config` and `keep_package`
            // default to `status == 0` (`defaultKeepConfig`), while letting macOS users toggle them independently.
            localUpgradeKeepConfig = result.checkStatus.defaultKeepConfig
            localUpgradeKeepPackage = result.checkStatus.defaultKeepConfig

            if result.checkStatus == .pass {
                toastManager.showSuccess(L10n.System.Upgrade.firmwareVerified(result.version ?? filename))
            } else if result.checkStatus.isWarning {
                toastManager.showInfo(result.checkStatus.message)
            } else {
                toastManager.showError(result.checkStatus.message)
            }
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.System.Upgrade.firmwareVerificationFailed(error.localizedDescription))
            }
            return false
        }
    }

    @discardableResult
    func startLocalUpgrade(keepConfig: Bool, keepPackage: Bool) async -> Bool {
        guard !isStartingLocalUpgrade else { return false }
        guard let checkResult = localCheckResult, checkResult.checkStatus.allowsInstall else {
            toastManager.showError(L10n.System.Upgrade.firmwareVerificationFailedInstallationNot)
            return false
        }

        isStartingLocalUpgrade = true
        rebootRecoverySucceeded = false
        rebootRecoveryTimeoutMessage = nil
        defer { isStartingLocalUpgrade = false }

        do {
            try await rpcClient.callVoid(
                module: "upgrade",
                method: "upgrade_local",
                params: LocalUpgradeParams(keepConfig: keepConfig, keepPackage: keepPackage),
                timeoutInterval: 30
            )
            toastManager.showSuccess(L10n.System.Upgrade.flashingLocalFirmwareRouterWill)
            startRebootRecoveryPolling()
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.System.Upgrade.failedToStartLocalUpgrade(error.localizedDescription))
            }
            return false
        }
    }

    func startRebootRecoveryPolling() {
        let token = pingPollBox.nextGeneration()
        isWaitingForRebootRecovery = true
        rebootRecoverySucceeded = false
        rebootRecoveryTimeoutMessage = nil
        let initialDelay = timing.rebootInitialDelay
        let interval = timing.pingRetryInterval
        let maxAttempts = max(1, timing.maxPingAttempts)

        let task = Task { [weak self] in
            if initialDelay > .zero {
                try? await Task.sleep(for: initialDelay)
            }
            for _ in 0..<maxAttempts {
                try? await Task.sleep(for: interval)
                guard !Task.isCancelled,
                      let self,
                      self.pingPollBox.isCurrent(token) else { return }

                let reachable = await self.rpcClient.pingRouter(timeoutInterval: 5)
                guard self.pingPollBox.isCurrent(token), !Task.isCancelled else { return }
                if reachable {
                    self.isWaitingForRebootRecovery = false
                    self.rebootRecoverySucceeded = true
                    self.rebootRecoveryTimeoutMessage = nil
                    self.toastManager.showSuccess(L10n.System.Upgrade.routerRespondingAgainSignAgain)
                    return
                }
            }
            if let self, self.pingPollBox.isCurrent(token) {
                self.isWaitingForRebootRecovery = false
                self.rebootRecoveryTimeoutMessage = L10n.System.Upgrade.timedOutWaitingRouterRespondProbedTimes(maxAttempts)
                self.toastManager.showInfo(L10n.System.Upgrade.timedOutWaitingRouterRespond)
            }
        }
        pingPollBox.setTask(task)
    }

    @discardableResult
    func checkDPILibUpgrade() async -> Bool {
        guard !isCheckingDPI else { return false }
        isCheckingDPI = true
        defer { isCheckingDPI = false }

        do {
            let checkResp: DPILibCheckResponse = try await rpcClient.call(
                module: "dpi",
                method: "check_lib_upgrade",
                timeoutInterval: 30
            )
            dpiCheckResult = checkResp
            if checkResp.upgradeAvailable {
                toastManager.showInfo(L10n.System.Upgrade.newDpiSignatureDatabaseAvailable(checkResp.libNewVersion))
            } else {
                toastManager.showSuccess(L10n.System.Upgrade.dpiSignatureDatabaseUpDate)
            }
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.System.Upgrade.failedCheckDpiSignatureDatabase(error.localizedDescription))
            }
            return false
        }
    }

    @discardableResult
    func upgradeDPILib() async -> Bool {
        guard !isUpgradingDPI else { return false }
        isUpgradingDPI = true
        defer { isUpgradingDPI = false }

        do {
            let resp: DPILibUpgradeResponse = try await rpcClient.call(
                module: "dpi",
                method: "set_lib_upgrade",
                timeoutInterval: 35
            )
            if resp.isSuccess {
                async let cfgTask: DPIConfigResponse? = try? await rpcClient.call(module: "dpi", method: "get_dpi_config")
                async let checkTask: DPILibCheckResponse? = try? await rpcClient.call(module: "dpi", method: "check_lib_upgrade")
                let (cfg, check) = await (cfgTask, checkTask)
                if let cfg { dpiConfig = cfg }
                if let check { dpiCheckResult = check }
                toastManager.showSuccess(L10n.System.Upgrade.dpiSignatureDatabaseUpdated)
                return true
            } else if resp.isAlreadyLatest {
                toastManager.showInfo(L10n.System.Upgrade.dpiSignatureDatabaseAlreadyUp)
                return true
            } else {
                toastManager.showError(L10n.System.Upgrade.dpiSignatureUpdateFailedCode(resp.status))
                return false
            }
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.System.Upgrade.failedUpdateDpiSignatureDatabase(error.localizedDescription))
            }
            return false
        }
    }

    // MARK: - F4.5 Reset & Reboot (`system.reboot` / `system.reset_firmware`)

    @discardableResult
    func rebootRouter(appViewModel: RouterAppViewModel? = nil) async -> Bool {
        guard !isRebootingRouter && !isResettingFirmware else { return false }
        isRebootingRouter = true
        rebootRecoverySucceeded = false
        rebootRecoveryTimeoutMessage = nil
        resetRebootActionLabel = L10n.System.Upgrade.rebootingRouter
        defer { isRebootingRouter = false }

        do {
            try await rpcClient.callVoid(
                module: "system",
                method: "reboot",
                params: SystemRebootParams(delay: 1),
                timeoutInterval: 15
            )
            if let appViewModel {
                await appViewModel.disconnect(preservingSystemAdmin: true, showToast: false)
            } else {
                await rpcClient.disconnect()
            }
            toastManager.showInfo(L10n.System.Upgrade.routerRebootingWaitingResponse)
            startRebootRecoveryPolling()
            return true
        } catch {
            resetRebootActionLabel = nil
            if !error.isCancellationError {
                toastManager.showError(L10n.System.Upgrade.failedToRebootRouter(error.localizedDescription))
            }
            return false
        }
    }

    @discardableResult
    func resetFirmware(appViewModel: RouterAppViewModel? = nil) async -> Bool {
        guard !isRebootingRouter && !isResettingFirmware else { return false }
        isResettingFirmware = true
        rebootRecoverySucceeded = false
        rebootRecoveryTimeoutMessage = nil
        resetRebootActionLabel = L10n.System.resettingToFactoryDefaults
        defer { isResettingFirmware = false }

        do {
            try await rpcClient.callVoid(
                module: "system",
                method: "reset_firmware",
                timeoutInterval: 15
            )
            if let appViewModel {
                await appViewModel.disconnect(preservingSystemAdmin: true, showToast: false)
            } else {
                await rpcClient.disconnect()
            }
            toastManager.showInfo(L10n.System.Upgrade.resettingRouterFactoryDefaultsRebooting)
            startRebootRecoveryPolling()
            return true
        } catch {
            resetRebootActionLabel = nil
            if !error.isCancellationError {
                toastManager.showError(L10n.System.Upgrade.failedResetFactoryDefaults(error.localizedDescription))
            }
            return false
        }
    }

}
