import Foundation

extension SystemAdminViewModel {
    // MARK: - F4.5 System Logs (`logread.*`)

    var activeLogContent: BoundedLogContent {
        switch selectedLogTab {
        case .system: return systemLogContent
        case .kernel: return kernelLogContent
        case .crash: return crashLogContent
        case .cloud: return cloudLogContent
        case .nginx: return nginxLogContent
        }
    }

    func updateLogKeywordInput(_ candidate: String) {
        if SystemAdminValidation.isValidLogKeyword(candidate) {
            logKeywordFilter = candidate
        }
    }

    func toggleLogModuleSelection(_ module: String) {
        if module == "all" {
            logSelectedModules = ["all"]
            return
        }
        var filtered = logSelectedModules.filter { $0 != "all" }
        if let idx = filtered.firstIndex(of: module) {
            filtered.remove(at: idx)
        } else {
            filtered.append(module)
        }
        logSelectedModules = filtered.isEmpty ? ["all"] : filtered
    }

    func loadLogsBootstrap(isMeshNode: Bool = false) async {
        logsGeneration &+= 1
        let generation = logsGeneration

        if isMeshNode && selectedLogTab == .cloud {
            selectedLogTab = .system
        }

        if !hasLoadedLogs {
            isLoadingLogs = true
        }
        logsErrorMessage = nil

        defer {
            if generation == logsGeneration {
                isLoadingLogs = false
            }
        }

        async let modulesTask: LogModuleListResponse? = try? await rpcClient.call(
            module: "logread",
            method: "get_module_name"
        )

        do {
            try await fetchLogForTab(selectedLogTab, generation: generation)
            let modulesResp = await modulesTask
            guard generation == logsGeneration, !Task.isCancelled else { return }
            if let modulesResp {
                logModules = modulesResp.modules
            }
            hasLoadedLogs = true
        } catch {
            guard generation == logsGeneration else { return }
            if !error.isCancellationError {
                if !hasLoadedLogs {
                    logsErrorMessage = error.localizedDescription
                }
                toastManager.showError(L10n.System.Log.failedToLoadSystemLogs(error.localizedDescription))
            }
        }
    }

    @discardableResult
    func fetchActiveLogTab(showSuccessToast: Bool = false, isMeshNode: Bool = false) async -> Bool {
        logsGeneration &+= 1
        let generation = logsGeneration

        if isMeshNode && selectedLogTab == .cloud {
            selectedLogTab = .system
        }

        isLoadingLogs = true
        logsErrorMessage = nil
        defer {
            if generation == logsGeneration {
                isLoadingLogs = false
            }
        }

        do {
            try await fetchLogForTab(selectedLogTab, generation: generation)
            guard generation == logsGeneration, !Task.isCancelled else { return false }
            hasLoadedLogs = true
            if showSuccessToast {
                toastManager.showSuccess(L10n.System.Log.logsRefreshed)
            }
            return true
        } catch {
            guard generation == logsGeneration else { return false }
            if !error.isCancellationError {
                if !hasLoadedLogs {
                    logsErrorMessage = error.localizedDescription
                }
                toastManager.showError(L10n.System.Log.failedToFetchLogs(error.localizedDescription))
            }
            return false
        }
    }

    private func fetchLogForTab(_ tab: SystemLogTab, generation: Int) async throws {
        switch tab {
        case .system:
            let effectiveModules = logSelectedModules.isEmpty ? ["all"] : logSelectedModules
            let effectiveKeyword = SystemAdminValidation.isValidLogKeyword(logKeywordFilter)
                ? logKeywordFilter
                : ""
            let resp: LogTextResponse = try await rpcClient.call(
                module: "logread",
                method: "get_system_log",
                params: LogSystemQueryParams(
                    level: logLevelFilter.rawValue,
                    module: effectiveModules,
                    keyword: effectiveKeyword
                ),
                timeoutInterval: 30
            )
            guard generation == logsGeneration, !Task.isCancelled else { return }
            let formatted = await Task.detached(priority: .userInitiated) {
                SystemAdminValidation.formatBoundedLog(resp.log)
            }.value
            guard generation == logsGeneration, !Task.isCancelled else { return }
            if systemLogContent != formatted {
                systemLogContent = formatted
            }

        case .kernel:
            let resp: LogTextResponse = try await rpcClient.call(
                module: "logread",
                method: "get_kernel_log",
                timeoutInterval: 30
            )
            guard generation == logsGeneration, !Task.isCancelled else { return }
            let formatted = await Task.detached(priority: .userInitiated) {
                SystemAdminValidation.formatBoundedLog(resp.log)
            }.value
            guard generation == logsGeneration, !Task.isCancelled else { return }
            if kernelLogContent != formatted {
                kernelLogContent = formatted
            }

        case .crash:
            let resp: LogTextResponse = try await rpcClient.call(
                module: "logread",
                method: "get_crash_log",
                timeoutInterval: 30
            )
            guard generation == logsGeneration, !Task.isCancelled else { return }
            let formatted = await Task.detached(priority: .userInitiated) {
                SystemAdminValidation.formatBoundedLog(resp.log)
            }.value
            guard generation == logsGeneration, !Task.isCancelled else { return }
            if crashLogContent != formatted {
                crashLogContent = formatted
            }

        case .cloud:
            let resp: LogTextResponse = try await rpcClient.call(
                module: "logread",
                method: "get_system_log",
                params: LogCloudQueryParams(module: "gl-cloud"),
                timeoutInterval: 30
            )
            guard generation == logsGeneration, !Task.isCancelled else { return }
            let formatted = await Task.detached(priority: .userInitiated) {
                SystemAdminValidation.formatBoundedLog(resp.log)
            }.value
            guard generation == logsGeneration, !Task.isCancelled else { return }
            if cloudLogContent != formatted {
                cloudLogContent = formatted
            }

        case .nginx:
            let resp: LogTextResponse = try await rpcClient.call(
                module: "logread",
                method: "get_nginx_log",
                params: LogNginxQueryParams(type: "error"),
                timeoutInterval: 30
            )
            guard generation == logsGeneration, !Task.isCancelled else { return }
            let formatted = await Task.detached(priority: .userInitiated) {
                SystemAdminValidation.formatBoundedLog(resp.log)
            }.value
            guard generation == logsGeneration, !Task.isCancelled else { return }
            if nginxLogContent != formatted {
                nginxLogContent = formatted
            }
        }
    }

    @discardableResult
    func clearCrashLog() async -> Bool {
        guard !isClearingCrashLog else { return false }
        isClearingCrashLog = true
        defer { isClearingCrashLog = false }

        do {
            try await rpcClient.callVoid(module: "logread", method: "remove_crash_log")
            crashLogContent = .empty
            toastManager.showSuccess(L10n.System.Log.crashLogsCleared)
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.System.Log.failedToClearCrashLogs(error.localizedDescription))
            }
            return false
        }
    }

    func exportLogs(includeDebug: Bool) async -> Data? {
        guard !isExportingLogs else { return nil }
        isExportingLogs = true
        defer { isExportingLogs = false }

        do {
            try await rpcClient.callVoid(
                module: "logread",
                method: "export_logs",
                params: LogExportParams(debugLogsEn: includeDebug),
                timeoutInterval: 180
            )
            let data = try await rpcClient.download(
                remotePath: "/tmp/logread.tar",
                filename: "logread.tar",
                deleteAfter: true,
                timeoutInterval: 180
            )
            toastManager.showSuccess(L10n.System.Log.logArchiveGeneratedChooseSave)
            return data
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Common.failedToExportLogs(error.localizedDescription))
            }
            return nil
        }
    }

    // MARK: - F4.5 Security Scan (`security-scan.*` & WebSocket `/ws?sid=`)

    var activeFixingSecurityItemID: String? {
        securityScanStatus?.activeFixingItemID ?? pendingFixingItemID
    }

    var isSecurityScanning: Bool {
        securityScanStatus?.isEffectivelyScanning ?? false
    }

    func visibleSecurityScanItems(systemInfo: SystemInfoResponse?) -> [SecurityScanItem] {
        let items = securityScanStatus?.items ?? []
        let supportsVPN = systemInfo?.softwareFeature?.vpn != false
        return items.filter { item in
            if item.id == "vpn_killswitch" {
                return supportsVPN
            }
            // Note: Never apply CN censorship to ddns/vpn/tailscale/zerotier per PROJECT.md
            return true
        }
    }

    func startSecurityScanSubscription() {
        let token = securityScanTaskBox.nextGeneration()
        isWebSocketSubscribed = true
        securityScanErrorMessage = nil

        let subscriber = self.webSocketSubscriber
        let task = Task { [weak self] in
            do {
                let stream = try await subscriber("security-scan.status")
                for try await payloadData in stream {
                    guard !Task.isCancelled,
                          let self,
                          self.securityScanTaskBox.isCurrent(token) else { break }

                    do {
                        let decoded = try await Task.detached(priority: .userInitiated) {
                            try SecurityScanStatusPayload.decodeFromWebSocketData(payloadData)
                        }.value
                        guard !Task.isCancelled, self.securityScanTaskBox.isCurrent(token) else { break }
                        if self.securityScanStatus != decoded {
                            self.securityScanStatus = decoded
                        }
                        if self.securityScanErrorMessage != nil {
                            self.securityScanErrorMessage = nil
                        }
                        if let pendingID = self.pendingFixingItemID,
                           let updatedItem = decoded.items.first(where: { $0.id == pendingID }),
                           updatedItem.resolvedStatus != .fixing {
                            self.pendingFixingItemID = nil
                        }
                    } catch {
                        // Keep stream alive if a single malformed frame arrives.
                        continue
                    }
                }
                if let self, self.securityScanTaskBox.isCurrent(token) {
                    self.isWebSocketSubscribed = false
                }
            } catch {
                if let self, self.securityScanTaskBox.isCurrent(token) {
                    self.isWebSocketSubscribed = false
                    if !error.isCancellationError {
                        self.securityScanErrorMessage = error.localizedDescription
                    }
                }
            }
        }
        securityScanTaskBox.setTask(task)
    }

    @discardableResult
    func startSecurityScan() async -> Bool {
        guard !isRequestingSecurityScan, !isSecurityScanning, activeFixingSecurityItemID == nil else {
            return false
        }
        isRequestingSecurityScan = true
        securityScanErrorMessage = nil
        defer { isRequestingSecurityScan = false }

        do {
            try await rpcClient.callVoid(
                module: "security-scan",
                method: "scan",
                timeoutInterval: 30
            )
            return true
        } catch {
            if !error.isCancellationError {
                securityScanErrorMessage = error.localizedDescription
                toastManager.showError(L10n.System.Log.failedToStartSecurityScan(error.localizedDescription))
            }
            return false
        }
    }

    @discardableResult
    func fixSecurityItem(_ item: SecurityScanItem) async -> Bool {
        guard activeFixingSecurityItemID == nil else { return false }
        pendingFixingItemID = item.id

        do {
            try await rpcClient.callVoid(
                module: "security-scan",
                method: "fix_item",
                params: SecurityScanFixItemParams(id: item.id, param: item.param ?? [:]),
                timeoutInterval: 30
            )
            toastManager.showSuccess(L10n.System.Log.submittedFix(item.displayTitle))
            // If WebSocket is not actively subscribed to clear pendingFixingItemID on status push,
            // release immediately; otherwise allow WS push (or a 10s fallback) to clear it.
            if !isWebSocketSubscribed {
                pendingFixingItemID = nil
            } else {
                let itemID = item.id
                Task { [weak self] in
                    try? await Task.sleep(for: .seconds(10))
                    if self?.pendingFixingItemID == itemID {
                        self?.pendingFixingItemID = nil
                    }
                }
            }
            return true
        } catch {
            pendingFixingItemID = nil
            if !error.isCancellationError {
                toastManager.showError(L10n.System.Log.failedToFixSecurityIssue(error.localizedDescription))
            }
            return false
        }
    }

}
