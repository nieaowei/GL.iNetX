import Foundation

extension ApplicationsM3cViewModel {
    // MARK: - F3.6D-1 Momo (`momo.*`)

    func activateMomoView() {
        isMomoViewActive = true
    }

    func deactivateMomoView() {
        isMomoViewActive = false
        momoLoadGeneration &+= 1
        momoProxyTestGeneration &+= 1
        momoPollBox.cancel()
    }

    func loadMomo(isBackgroundRefresh: Bool = false) async {
        guard isMomoViewActive != false else { return }
        momoLoadGeneration &+= 1
        let generation = momoLoadGeneration

        if !hasLoadedMomo && !isBackgroundRefresh {
            isLoadingMomo = true
        }
        momoErrorMessage = nil

        defer {
            if generation == momoLoadGeneration {
                isLoadingMomo = false
            }
        }

        do {
            async let configTask: MomoConfigResponse = rpcClient.call(module: "momo", method: "get_config", timeoutInterval: 30)
            async let statusTask: MomoStatusResponse = rpcClient.call(module: "momo", method: "get_status", timeoutInterval: 30)
            async let hintsTask: MomoHintsResponse? = try? rpcClient.call(module: "momo", method: "get_hints", timeoutInterval: 30)
            let (config, status, hints) = try await (configTask, statusTask, hintsTask)
            guard generation == momoLoadGeneration, isMomoViewActive != false, !Task.isCancelled else { return }

            momoConfig = config
            momoStatus = status
            if let hints { momoHints = hints }
            hasLoadedMomo = true

            if status.clashAPI {
                await loadMomoProxies()
            }
            guard generation == momoLoadGeneration, isMomoViewActive != false, !Task.isCancelled else { return }
            startMomoPolling()
        } catch {
            guard generation == momoLoadGeneration, !error.isCancellationError else { return }
            if !hasLoadedMomo {
                momoErrorMessage = error.localizedDescription
            } else {
                toastManager.showError(L10n.Apps.Momo.failedToLoadMomoConfiguration(error.localizedDescription))
            }
        }
    }

    func refreshMomoStatus() async {
        guard isMomoViewActive != false else { return }
        if let status: MomoStatusResponse = try? await rpcClient.call(module: "momo", method: "get_status", timeoutInterval: 30) {
            if momoStatus != status {
                momoStatus = status
            }
            if !status.clashAPI {
                momoProxyTestGeneration &+= 1
            }
        }
    }

    @discardableResult
    func setMomoEnabled(_ enabled: Bool) async -> Bool {
        guard !isBusyMomo else { return false }
        let generation = momoLoadGeneration
        isBusyMomo = true
        defer { isBusyMomo = false }

        do {
            try await rpcClient.callVoid(
                module: "momo",
                method: "set_config",
                params: MomoSetConfigParams(
                    settings: ["config": ["enabled": .string(enabled ? "1" : "0")]],
                    apply: true,
                    rules: nil
                ),
                timeoutInterval: 130
            )
            toastManager.showSuccess(enabled ? L10n.Apps.Momo.momoEnabled : L10n.Apps.Momo.momoTurnedOff)
            if isMomoViewActive != false, generation == momoLoadGeneration, !Task.isCancelled {
                await loadMomo(isBackgroundRefresh: true)
            }
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Apps.Momo.failedToToggleMomoService(error.localizedDescription))
            }
            return false
        }
    }

    @discardableResult
    func saveMomoConfig(
        settings: [String: [String: M3cJSONValue]],
        rules: [String: [[String: M3cJSONValue]]]?,
        apply: Bool
    ) async -> Bool {
        guard !isBusyMomo else { return false }
        let generation = momoLoadGeneration
        isBusyMomo = true
        defer { isBusyMomo = false }

        do {
            try await rpcClient.callVoid(
                module: "momo",
                method: "set_config",
                params: MomoSetConfigParams(settings: settings, apply: apply, rules: rules),
                timeoutInterval: apply ? 130 : 30
            )
            toastManager.showSuccess(apply ? L10n.Apps.Momo.savedAndAppliedMomoConfiguration : L10n.Apps.Momo.savedMomoConfiguration)
            if isMomoViewActive != false, generation == momoLoadGeneration, !Task.isCancelled {
                await loadMomo(isBackgroundRefresh: true)
            }
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Apps.Momo.failedToSaveMomoSettings(error.localizedDescription))
            }
            return false
        }
    }

    @discardableResult
    func performMomoServiceAction(_ action: String) async -> Bool {
        guard !isBusyMomo else { return false }
        let generation = momoLoadGeneration
        isBusyMomo = true
        defer { isBusyMomo = false }

        do {
            try await rpcClient.callVoid(
                module: "momo",
                method: "service",
                params: SDK4ServiceActionParams(action: action),
                timeoutInterval: 130
            )
            toastManager.showSuccess(L10n.Apps.Momo.executedMomoAction(action))
            if isMomoViewActive != false, generation == momoLoadGeneration, !Task.isCancelled {
                await refreshMomoStatus()
            }
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Apps.Momo.failedToPerformMomoOperation(error.localizedDescription))
            }
            return false
        }
    }

    @discardableResult
    func fetchMomoDashboardURL(routerHost: String) async -> URL? {
        guard !isBusyMomo else { return nil }
        isBusyMomo = true
        defer { isBusyMomo = false }

        do {
            let resp: MomoDashboardResponse = try await rpcClient.call(
                module: "momo",
                method: "get_dashboard",
                timeoutInterval: 30
            )
            let url = resp.buildDashboardURL(routerHost: routerHost)
            momoDashboardURL = url
            return url
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Apps.Momo.failedFetchMomoDashboardUrl(error.localizedDescription))
            }
            return nil
        }
    }

    @discardableResult
    func updateMomoDashboard() async -> Bool {
        guard !isBusyMomo else { return false }
        isBusyMomo = true
        defer { isBusyMomo = false }

        do {
            try await rpcClient.callVoid(
                module: "momo",
                method: "update_dashboard",
                timeoutInterval: 130
            )
            toastManager.showSuccess(L10n.Apps.Momo.momoDashboardUpdated)
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Apps.Momo.failedToUpdateControlPanel(error.localizedDescription))
            }
            return false
        }
    }

    func loadMomoProxies() async {
        guard !isLoadingMomoProxies else { return }
        isLoadingMomoProxies = true
        defer { isLoadingMomoProxies = false }

        do {
            let resp: MomoProxiesResponse = try await rpcClient.call(
                module: "momo",
                method: "get_proxies",
                timeoutInterval: 30
            )
            momoProxies = resp
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Apps.Momo.failedToLoadProxyList(error.localizedDescription))
            }
        }
    }

    @discardableResult
    func selectMomoProxy(group: String, name: String) async -> Bool {
        guard !isBusyMomo else { return false }
        isBusyMomo = true
        defer { isBusyMomo = false }

        do {
            try await rpcClient.callVoid(
                module: "momo",
                method: "select_proxy",
                params: MomoSelectProxyParams(group: group, name: name),
                timeoutInterval: 30
            )
            await loadMomoProxies()
            toastManager.showSuccess(L10n.Apps.Momo.switchedProxy(group, name))
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Apps.Momo.failedToSwitchProxy(error.localizedDescription))
            }
            return false
        }
    }

    @discardableResult
    func setMomoClashMode(_ mode: String) async -> Bool {
        guard !isBusyMomo else { return false }
        isBusyMomo = true
        defer { isBusyMomo = false }

        do {
            try await rpcClient.callVoid(
                module: "momo",
                method: "set_clash_mode",
                params: MomoSetClashModeParams(mode: mode),
                timeoutInterval: 30
            )
            await loadMomoProxies()
            toastManager.showSuccess(L10n.Apps.Momo.operatingModeSwitchedTo(mode))
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Apps.Momo.failedToSwitchOperatingMode(error.localizedDescription))
            }
            return false
        }
    }

    func testMomoProxy(name: String) async {
        momoProxyTesting.insert(name)
        defer { momoProxyTesting.remove(name) }

        do {
            let resp: MomoTestProxyResponse = try await rpcClient.call(
                module: "momo",
                method: "test_proxy",
                params: MomoTestProxyParams(name: name),
                timeoutInterval: 15
            )
            momoProxyDelays[name] = resp.delay
        } catch {
            if !error.isCancellationError {
                momoProxyDelays[name] = 0
            }
        }
    }

    func testMomoProxyGroup(groupName: String, nodes: [String]) async {
        momoProxyTestGeneration &+= 1
        let gen = momoProxyTestGeneration
        momoTestingGroup = groupName
        defer {
            if momoProxyTestGeneration == gen {
                momoTestingGroup = nil
            }
        }

        let uniqueNodes = Array(NSOrderedSet(array: nodes).compactMap { $0 as? String })
        for node in uniqueNodes {
            guard !Task.isCancelled, momoProxyTestGeneration == gen, isMomoViewActive != false else { break }
            await testMomoProxy(name: node)
        }
        if momoProxyTestGeneration == gen, isMomoViewActive != false {
            toastManager.showSuccess(L10n.Apps.Momo.latencyTestCompletedProxyGroup(groupName))
        }
    }

    @discardableResult
    func saveMomoSubscription(_ item: MomoSubscriptionItem) async -> Bool {
        guard !isBusyMomo else { return false }
        let trimmedName = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedURL = item.url.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty,
              let parsedURL = URL(string: trimmedURL),
              let scheme = parsedURL.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              let host = parsedURL.host,
              !host.isEmpty
        else {
            toastManager.showError(L10n.Apps.Momo.enterValidSubscriptionNameHttp)
            return false
        }

        let generation = momoLoadGeneration
        isBusyMomo = true
        defer { isBusyMomo = false }

        do {
            try await rpcClient.callVoid(
                module: "momo",
                method: "save_subscription",
                params: MomoSaveSubscriptionParams(
                    id: item.id,
                    name: trimmedName,
                    url: trimmedURL,
                    infoURL: item.infoURL ?? "",
                    userAgent: item.userAgent ?? "sing-box",
                    prefer: item.prefer ?? "remote"
                ),
                timeoutInterval: 30
            )
            toastManager.showSuccess(L10n.Apps.Momo.savedSubscription(trimmedName))
            if isMomoViewActive != false, generation == momoLoadGeneration, !Task.isCancelled {
                await loadMomo(isBackgroundRefresh: true)
            }
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Apps.Momo.failedToSaveSubscription(error.localizedDescription))
            }
            return false
        }
    }

    @discardableResult
    func updateMomoSubscription(id: String) async -> Bool {
        guard !isBusyMomo else { return false }
        let generation = momoLoadGeneration
        isBusyMomo = true
        defer { isBusyMomo = false }

        do {
            try await rpcClient.callVoid(
                module: "momo",
                method: "update_subscription",
                params: MomoSubscriptionIDParams(id: id),
                timeoutInterval: 610
            )
            toastManager.showSuccess(L10n.Apps.Momo.subscriptionsUpdated)
            if isMomoViewActive != false, generation == momoLoadGeneration, !Task.isCancelled {
                await loadMomo(isBackgroundRefresh: true)
            }
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Apps.Momo.failedToUpdateSubscription(error.localizedDescription))
            }
            return false
        }
    }

    @discardableResult
    func deleteMomoSubscription(id: String) async -> Bool {
        guard !isBusyMomo else { return false }
        let generation = momoLoadGeneration
        isBusyMomo = true
        defer { isBusyMomo = false }

        do {
            try await rpcClient.callVoid(
                module: "momo",
                method: "delete_subscription",
                params: MomoSubscriptionIDParams(id: id),
                timeoutInterval: 30
            )
            toastManager.showSuccess(L10n.Apps.Momo.subscriptionDeleted)
            if isMomoViewActive != false, generation == momoLoadGeneration, !Task.isCancelled {
                await loadMomo(isBackgroundRefresh: true)
            }
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Apps.Momo.failedToDeleteSubscription(error.localizedDescription))
            }
            return false
        }
    }

    @discardableResult
    func reorderMomoSubscriptions(ids: [String]) async -> Bool {
        guard !isBusyMomo else { return false }
        let generation = momoLoadGeneration
        isBusyMomo = true
        defer { isBusyMomo = false }

        do {
            try await rpcClient.callVoid(
                module: "momo",
                method: "reorder_subscriptions",
                params: MomoReorderSubscriptionsParams(ids: ids),
                timeoutInterval: 30
            )
            if isMomoViewActive != false, generation == momoLoadGeneration, !Task.isCancelled {
                await loadMomo(isBackgroundRefresh: true)
            }
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Apps.Momo.failedToReorderSubscriptions(error.localizedDescription))
            }
            return false
        }
    }

    func loadMomoProfile(source: String) async {
        guard !source.isEmpty, !isBusyMomo else { return }
        isBusyMomo = true
        defer { isBusyMomo = false }

        do {
            let resp: MomoTextResponse = try await rpcClient.call(
                module: "momo",
                method: "get_profile",
                params: MomoGetProfileParams(source: source),
                timeoutInterval: 30
            )
            momoProfileSource = source
            momoProfileText = resp.text
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Apps.Momo.failedToReadConfigFile(error.localizedDescription))
            }
        }
    }

    @discardableResult
    func saveMomoProfile(source: String, text: String, preferLocal: Bool, activateAfterSave: Bool) async -> Bool {
        guard !isBusyMomo else { return false }
        if source.hasPrefix("file:") {
            let filename = String(source.dropFirst("file:".count))
            if let err = AppsM3cValidation.validateMomoProfileFilename(filename) {
                toastManager.showError(err)
                return false
            }
        }
        let generation = momoLoadGeneration
        isBusyMomo = true
        defer { isBusyMomo = false }

        do {
            try await rpcClient.callVoid(
                module: "momo",
                method: "save_profile",
                params: MomoSaveProfileParams(source: source, text: text, preferLocal: preferLocal),
                timeoutInterval: 30
            )
            momoProfileSource = source
            momoProfileText = text

            if activateAfterSave {
                if source == "runtime" {
                    try await rpcClient.callVoid(
                        module: "momo",
                        method: "service",
                        params: SDK4ServiceActionParams(action: "reload"),
                        timeoutInterval: 130
                    )
                } else {
                    try await rpcClient.callVoid(
                        module: "momo",
                        method: "set_config",
                        params: MomoSetConfigParams(
                            settings: ["config": ["profile": .string(source)]],
                            apply: true,
                            rules: nil
                        ),
                        timeoutInterval: 130
                    )
                }
            }

            toastManager.showSuccess(activateAfterSave ? L10n.Apps.settingsSavedAndApplied : L10n.Apps.Momo.configFileSaved)
            if isMomoViewActive != false, generation == momoLoadGeneration, !Task.isCancelled {
                await loadMomo(isBackgroundRefresh: true)
            }
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Apps.Momo.failedToSaveConfigurationFile(error.localizedDescription))
            }
            return false
        }
    }

    @discardableResult
    func renameMomoProfile(oldName: String, newName: String) async -> String? {
        if let err = AppsM3cValidation.validateMomoProfileFilename(newName) {
            toastManager.showError(err)
            return nil
        }
        guard !isBusyMomo else { return nil }
        let generation = momoLoadGeneration
        isBusyMomo = true
        defer { isBusyMomo = false }

        do {
            let resp: MomoRenameProfileResponse = try await rpcClient.call(
                module: "momo",
                method: "rename_profile",
                params: MomoRenameProfileParams(name: oldName, newName: newName),
                timeoutInterval: 30
            )
            momoProfileSource = resp.source
            toastManager.showSuccess(L10n.Apps.Momo.renamedTo(newName))
            if isMomoViewActive != false, generation == momoLoadGeneration, !Task.isCancelled {
                await loadMomo(isBackgroundRefresh: true)
            }
            return resp.source
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Apps.Momo.failedToRename(error.localizedDescription))
            }
            return nil
        }
    }

    @discardableResult
    func deleteMomoProfile(name: String) async -> Bool {
        guard !isBusyMomo else { return false }
        let generation = momoLoadGeneration
        isBusyMomo = true
        defer { isBusyMomo = false }

        do {
            try await rpcClient.callVoid(
                module: "momo",
                method: "delete_profile",
                params: MomoDeleteProfileParams(name: name),
                timeoutInterval: 30
            )
            if momoProfileSource == "file:\(name)" {
                momoProfileSource = ""
                momoProfileText = ""
            }
            toastManager.showSuccess(L10n.Apps.Momo.deletedLocalProfile(name))
            if isMomoViewActive != false, generation == momoLoadGeneration, !Task.isCancelled {
                await loadMomo(isBackgroundRefresh: true)
            }
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Apps.Momo.failedToDeleteProfile(error.localizedDescription))
            }
            return false
        }
    }

    func prepareAndDownloadMomoFile(filename: String, text: String) async throws -> Data {
        let safeFilename = AppsM3cValidation.sanitizeDownloadFilename(filename)
        let prepared: MomoPrepareDownloadResponse = try await rpcClient.call(
            module: "momo",
            method: "prepare_download",
            params: MomoPrepareDownloadParams(name: safeFilename, text: text),
            timeoutInterval: 30
        )
        return try await rpcClient.download(
            remotePath: prepared.path,
            filename: safeFilename,
            deleteAfter: true,
            timeoutInterval: 60
        )
    }

    func generateMomoDebugReport() async throws -> Data {
        let debugResp: MomoTextResponse = try await rpcClient.call(
            module: "momo",
            method: "debug",
            timeoutInterval: 130
        )
        return try await prepareAndDownloadMomoFile(
            filename: "momo-debug.log",
            text: debugResp.text
        )
    }

    func loadMomoLog(kind: String) async {
        guard !isLoadingMomoLog else { return }
        isLoadingMomoLog = true
        defer { isLoadingMomoLog = false }

        do {
            let resp: MomoTextResponse = try await rpcClient.call(
                module: "momo",
                method: "get_log",
                params: MomoLogKindParams(kind: kind),
                timeoutInterval: 30
            )
            momoLogText = resp.text
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Apps.Momo.failedToReadMomoLogs(error.localizedDescription))
            }
        }
    }

    func clearMomoLog(kind: String) async {
        guard !isBusyMomo else { return }
        isBusyMomo = true
        defer { isBusyMomo = false }

        do {
            try await rpcClient.callVoid(
                module: "momo",
                method: "clear_log",
                params: MomoLogKindParams(kind: kind),
                timeoutInterval: 30
            )
            momoLogText = ""
            toastManager.showSuccess(L10n.Apps.Momo.logsCleared)
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Apps.Momo.failedToClearLogs(error.localizedDescription))
            }
        }
    }

    func startMomoPolling() {
        guard isMomoViewActive != false else {
            momoPollBox.cancel()
            return
        }
        let token = momoPollBox.nextGeneration()
        let interval = timing.sdk4PollInterval
        let task = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                guard !Task.isCancelled,
                      let self,
                      self.momoPollBox.isCurrent(token),
                      self.isMomoViewActive != false else { break }
                if !self.isBusyMomo {
                    await self.refreshMomoStatus()
                }
            }
        }
        momoPollBox.setTask(task)
    }

}
