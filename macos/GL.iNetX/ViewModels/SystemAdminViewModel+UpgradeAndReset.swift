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
            if !Self.isCancellationError(error) {
                if !hasLoadedUpgrade {
                    upgradeErrorMessage = error.localizedDescription
                }
                toastManager.showError("加载固件升级配置失败：\(error.localizedDescription)")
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
            toastManager.showSuccess(enabled ? "已开启自动检测固件更新" : "已关闭自动检测固件更新")
            return true
        } catch {
            upgradeAutoCheckDraft = previous
            if !Self.isCancellationError(error) {
                toastManager.showError("保存自动更新设置失败：\(error.localizedDescription)")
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
                toastManager.showInfo("发现新版本固件：\(version)")
            } else {
                toastManager.showSuccess("当前固件已是最新版本")
            }
            return true
        } catch {
            if !Self.isCancellationError(error) {
                toastManager.showError("检查在线固件失败：\(error.localizedDescription)")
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
                toastManager.showInfo("设备当前可用内存不足，请先重启路由器后再执行在线升级。")
                return false
            }

            onlineUpgradeStatus = OnlineUpgradeStatusResponse(status: 1, percent: 0)
            startOnlineUpgradePolling()
            return true
        } catch {
            isOnlineUpgrading = false
            if !Self.isCancellationError(error) {
                toastManager.showError("启动在线升级失败：\(error.localizedDescription)")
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
                        self.toastManager.showSuccess("在线固件下载校验完成，设备即将开始安装与重启。")
                        break
                    } else if status.isTerminalEndedOrFailed {
                        self.isOnlineUpgrading = false
                        self.onlineUpgradePollBox.cancel()
                        self.toastManager.showError(status.statusDescription)
                        break
                    }
                } catch {
                    if !Self.isCancellationError(error) {
                        self.isOnlineUpgrading = false
                        self.onlineUpgradePollBox.cancel()
                        self.toastManager.showError("查询在线升级进度失败：\(error.localizedDescription)")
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
            toastManager.showInfo("已取消在线升级。")
            return true
        } catch {
            isOnlineUpgrading = false
            if !Self.isCancellationError(error) {
                toastManager.showError("取消在线升级失败：\(error.localizedDescription)")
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
            toastManager.showError(String(localized: "读取本地固件文件失败：\(error.localizedDescription)"))
            return false
        }

        guard fileSize > 0 else {
            toastManager.showError(String(localized: "固件文件为空，请重新选择。"))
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
            if !Self.isCancellationError(error) {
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
            toastManager.showError(String(localized: "固件文件为空，请重新选择。"))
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
            if !Self.isCancellationError(error) {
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
            localUpgradeKeepConfig = result.checkStatus.defaultKeepConfig
            localUpgradeKeepPackage = result.checkStatus.defaultKeepConfig

            if result.checkStatus == .pass {
                toastManager.showSuccess(String(localized: "固件校验通过：\(result.version ?? filename)"))
            } else if result.checkStatus.isWarning {
                toastManager.showInfo(result.checkStatus.message)
            } else {
                toastManager.showError(result.checkStatus.message)
            }
            return true
        } catch {
            if !Self.isCancellationError(error) {
                toastManager.showError(String(localized: "固件校验失败：\(error.localizedDescription)"))
            }
            return false
        }
    }

    @discardableResult
    func startLocalUpgrade(keepConfig: Bool, keepPackage: Bool) async -> Bool {
        guard !isStartingLocalUpgrade else { return false }
        guard let checkResult = localCheckResult, checkResult.checkStatus.allowsInstall else {
            toastManager.showError("当前固件未通过校验，禁止安装。")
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
            toastManager.showSuccess("已开始刷入本地固件，路由器即将重启...")
            startRebootRecoveryPolling()
            return true
        } catch {
            if !Self.isCancellationError(error) {
                toastManager.showError("启动本地升级失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    func startRebootRecoveryPolling(appViewModel: RouterAppViewModel? = nil) {
        let token = pingPollBox.nextGeneration()
        isWaitingForRebootRecovery = true
        rebootRecoverySucceeded = false
        rebootRecoveryTimeoutMessage = nil
        let initialDelay = timing.rebootInitialDelay
        let interval = timing.pingRetryInterval
        let maxAttempts = max(1, timing.maxPingAttempts)

        let task = Task { [weak self, weak appViewModel] in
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
                    self.toastManager.showSuccess("路由器已恢复响应，请重新登录查看最新状态。")
                    return
                }
            }
            if let self, self.pingPollBox.isCurrent(token) {
                self.isWaitingForRebootRecovery = false
                self.rebootRecoveryTimeoutMessage = "等待路由器恢复响应超时（已持续探测 \(maxAttempts) 次），请检查设备电源或网络后手动重新连接。"
                self.toastManager.showInfo("等待路由器恢复响应超时，请确认设备已上线后手动重新连接。")
            }
            _ = appViewModel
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
                toastManager.showInfo("发现新版本 DPI 特征库：\(checkResp.libNewVersion)")
            } else {
                toastManager.showSuccess("DPI 特征库已是最新版本")
            }
            return true
        } catch {
            if !Self.isCancellationError(error) {
                toastManager.showError("检查 DPI 特征库更新失败：\(error.localizedDescription)")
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
                toastManager.showSuccess("DPI 特征库更新成功")
                return true
            } else if resp.isAlreadyLatest {
                toastManager.showInfo("DPI 特征库已是最新版本，无需更新")
                return true
            } else {
                toastManager.showError("DPI 特征库更新失败（状态码 \(resp.status)）")
                return false
            }
        } catch {
            if !Self.isCancellationError(error) {
                toastManager.showError("更新 DPI 特征库失败：\(error.localizedDescription)")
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
        resetRebootActionLabel = "正在重启路由器..."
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
            toastManager.showInfo("路由器正在重启，正在等待设备恢复响应...")
            startRebootRecoveryPolling(appViewModel: appViewModel)
            return true
        } catch {
            resetRebootActionLabel = nil
            if !Self.isCancellationError(error) {
                toastManager.showError("重启路由器失败：\(error.localizedDescription)")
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
        resetRebootActionLabel = "正在恢复出厂设置..."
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
            toastManager.showInfo("路由器正在恢复出厂设置并重启，正在等待设备恢复响应...")
            startRebootRecoveryPolling(appViewModel: appViewModel)
            return true
        } catch {
            resetRebootActionLabel = nil
            if !Self.isCancellationError(error) {
                toastManager.showError("恢复出厂设置失败：\(error.localizedDescription)")
            }
            return false
        }
    }

}
