import Foundation

extension ApplicationsM3cViewModel {
    // MARK: - F3.6B GoodCloud (`cloud.*`, `logread.get_system_log`)

    func activateGoodCloudView() {
        isGoodCloudViewActive = true
    }

    func deactivateGoodCloudView() {
        isGoodCloudViewActive = false
        goodCloudLoadGeneration &+= 1
        goodCloudPollBox.cancel()
    }

    func loadGoodCloud(isBackgroundRefresh: Bool = false) async {
        guard isGoodCloudViewActive != false else { return }
        goodCloudLoadGeneration &+= 1
        let generation = goodCloudLoadGeneration

        if !hasLoadedGoodCloud && !isBackgroundRefresh {
            isLoadingGoodCloud = true
        } else {
            isRefreshingGoodCloud = true
        }
        goodCloudErrorMessage = nil

        defer {
            if generation == goodCloudLoadGeneration {
                isLoadingGoodCloud = false
                isRefreshingGoodCloud = false
            }
        }

        do {
            let config: GoodCloudConfigResponse = try await rpcClient.call(
                module: "cloud",
                method: "get_config"
            )
            guard generation == goodCloudLoadGeneration, isGoodCloudViewActive != false, !Task.isCancelled else { return }
            goodCloudConfig = config
            hasLoadedGoodCloud = true

            await refreshGoodCloudLogs()
            guard generation == goodCloudLoadGeneration, isGoodCloudViewActive != false, !Task.isCancelled else { return }
            startGoodCloudLogPolling()
        } catch {
            guard generation == goodCloudLoadGeneration, !error.isCancellationError else { return }
            if !hasLoadedGoodCloud {
                goodCloudErrorMessage = error.localizedDescription
            } else {
                toastManager.showError(L10n.Apps.Plugins.failedToRefreshGoodcloudStatus(error.localizedDescription))
            }
        }
    }

    @discardableResult
    func saveGoodCloud(enabled: Bool, serverURL: String?, countryCode: String?) async -> Bool {
        guard !isSavingGoodCloud else { return false }
        isSavingGoodCloud = true
        defer { isSavingGoodCloud = false }
        let generation = goodCloudLoadGeneration

        let resolvedURL: String? = enabled
            ? {
                let trimmed = (serverURL ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                return trimmed.isEmpty
                    ? GoodCloudConfigResponse.defaultServerURL(forCountryCode: countryCode)
                    : trimmed
            }()
            : nil

        do {
            try await rpcClient.callVoid(
                module: "cloud",
                method: "set_config",
                params: GoodCloudSetConfigParams(cloudEnable: enabled, url: resolvedURL)
            )
            goodCloudBindError = nil
            toastManager.showSuccess(enabled ? L10n.Apps.Plugins.goodcloudServiceEnabled : L10n.Apps.Plugins.goodcloudServiceDisabled)
            if isGoodCloudViewActive != false, generation == goodCloudLoadGeneration, !Task.isCancelled {
                await loadGoodCloud(isBackgroundRefresh: true)
            }
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Apps.Plugins.failedToUpdateGoodcloudSettings(error.localizedDescription))
            }
            return false
        }
    }

    @discardableResult
    func fetchGoodCloudBindURL() async -> GoodCloudBindURLResponse? {
        guard !isFetchingGoodCloudBindURL else { return goodCloudBindURL }
        isFetchingGoodCloudBindURL = true
        goodCloudBindError = nil
        defer { isFetchingGoodCloudBindURL = false }

        do {
            let resp: GoodCloudBindURLResponse = try await rpcClient.call(
                module: "cloud",
                method: "get_bind_url"
            )
            goodCloudBindURL = resp
            if resp.resolvedServiceURL == nil {
                goodCloudBindError = L10n.Apps.Plugins.failedObtainValidBindingLink
            }
            return resp
        } catch {
            if !error.isCancellationError {
                let code = AppsM3cErrorMapper.errorCode(from: error)
                let msg = code == -1
                    ? L10n.Apps.Plugins.failedGetBindingLinkEnsure
                    : L10n.Apps.Plugins.failedToGetBindingLink(error.localizedDescription)
                goodCloudBindError = msg
                toastManager.showError(msg)
            }
            return nil
        }
    }

    @discardableResult
    func unbindGoodCloud() async -> Bool {
        guard !isUnbindingGoodCloud else { return false }
        isUnbindingGoodCloud = true
        defer { isUnbindingGoodCloud = false }
        let generation = goodCloudLoadGeneration

        do {
            try await rpcClient.callVoid(
                module: "cloud",
                method: "unbind",
                timeoutInterval: 30
            )
            goodCloudBindURL = nil
            toastManager.showSuccess(L10n.Apps.Plugins.unboundDeviceFromGoodcloud)
            if isGoodCloudViewActive != false, generation == goodCloudLoadGeneration, !Task.isCancelled {
                await loadGoodCloud(isBackgroundRefresh: true)
            }
            return true
        } catch {
            if !error.isCancellationError {
                let code = AppsM3cErrorMapper.errorCode(from: error)
                let msg = code == -1
                    ? L10n.Apps.Plugins.unbindFailedNetworkUnreachable1
                    : L10n.Apps.Plugins.failedToUnbind(error.localizedDescription)
                toastManager.showError(msg)
            }
            return false
        }
    }

    func refreshGoodCloudLogs(isBackgroundPoll: Bool = false) async {
        guard !isLoadingGoodCloudLogs else { return }
        if !isBackgroundPoll {
            isLoadingGoodCloudLogs = true
        }
        defer {
            if isLoadingGoodCloudLogs {
                isLoadingGoodCloudLogs = false
            }
        }

        do {
            let resp: GoodCloudSystemLogResponse = try await rpcClient.call(
                module: "logread",
                method: "get_system_log",
                params: GoodCloudGetLogParams(module: "gl-cloud")
            )
            let parsed = resp.parsedEntries
            if goodCloudLogs != parsed {
                goodCloudLogs = parsed
            }
        } catch {
            // Preserve prior log entries on transient polling errors instead of flashing empty.
        }
    }

    func startGoodCloudLogPolling() {
        guard isGoodCloudViewActive != false else {
            goodCloudPollBox.cancel()
            return
        }
        let token = goodCloudPollBox.nextGeneration()
        let interval = timing.goodCloudLogPollInterval
        let task = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                guard !Task.isCancelled,
                      let self,
                      self.goodCloudPollBox.isCurrent(token),
                      self.isGoodCloudViewActive != false else { break }
                await self.refreshGoodCloudLogs(isBackgroundPoll: true)
            }
        }
        goodCloudPollBox.setTask(task)
    }

    // MARK: - F3.6C opkg Plugins (`plugins.*`)

    func activatePluginsView() {
        isPluginsViewActive = true
    }

    func deactivatePluginsView() {
        isPluginsViewActive = false
        pluginsLoadGeneration &+= 1
        pluginsRepoPollBox.cancel()
    }

    func loadPlugins(isBackgroundRefresh: Bool = false) async {
        guard isPluginsViewActive != false else { return }
        pluginsLoadGeneration &+= 1
        let generation = pluginsLoadGeneration

        if !hasLoadedPlugins && !isBackgroundRefresh {
            isLoadingPlugins = true
        } else {
            isRefreshingPlugins = true
        }
        pluginsErrorMessage = nil

        defer {
            if generation == pluginsLoadGeneration {
                isLoadingPlugins = false
                isRefreshingPlugins = false
            }
        }

        do {
            async let repoTask: PluginsRepoStatusResponse = rpcClient.call(
                module: "plugins",
                method: "get_repository_status"
            )
            async let flashTask: PluginsFlashSpaceStatus? = try? rpcClient.call(
                module: "system",
                method: "get_status"
            )
            async let luciTask: LuCIStatusResponse? = try? rpcClient.call(
                module: "luci",
                method: "get_status"
            )

            let (repo, flash, luciResp) = try await (repoTask, flashTask, luciTask)
            guard generation == pluginsLoadGeneration, isPluginsViewActive != false, !Task.isCancelled else { return }

            repoStatus = repo
            if let flash { flashSpace = flash }
            if let luciResp { luciInstalledForPlugins = luciResp.installStatus == .installed }
            hasLoadedPlugins = true

            if repo.isUpdating {
                startPluginsRepoPolling()
            } else {
                pluginsRepoPollBox.cancel()
                await loadPluginList(resetPage: false)
                guard generation == pluginsLoadGeneration, isPluginsViewActive != false, !Task.isCancelled else { return }
                await refreshInstalledLuCIApps()
            }
        } catch {
            guard generation == pluginsLoadGeneration, !error.isCancellationError else { return }
            if !hasLoadedPlugins {
                pluginsErrorMessage = error.localizedDescription
            } else {
                toastManager.showError(L10n.Apps.Plugins.failedLoadPackageRepositoryStatus(error.localizedDescription))
            }
        }
    }

    func updateRepository() async {
        guard !isUpdatingRepo else { return }
        let generation = pluginsLoadGeneration
        isUpdatingRepo = true
        repoStatus = PluginsRepoStatusResponse(
            status: 1,
            countAll: repoStatus.countAll,
            countInstalled: repoStatus.countInstalled,
            countNotInstalled: repoStatus.countNotInstalled,
            countReserve: repoStatus.countReserve,
            countUpdatable: repoStatus.countUpdatable,
            timeLastUpdate: repoStatus.timeLastUpdate,
            timeCurrent: repoStatus.timeCurrent
        )
        defer { isUpdatingRepo = false }

        do {
            try await rpcClient.callVoid(
                module: "plugins",
                method: "update_repository",
                timeoutInterval: 180
            )
            toastManager.showSuccess(L10n.Apps.Plugins.packageRepositoryUpdateTriggered)
            guard isPluginsViewActive != false, generation == pluginsLoadGeneration, !Task.isCancelled else { return }
            await pollRepositoryAfterUpdate(expectedGeneration: generation)
        } catch {
            if !error.isCancellationError {
                toastManager.showError(AppsM3cErrorMapper.mapPluginError(error, defaultPrefix: L10n.Apps.Plugins.failedToUpdateSoftwareRepository))
            }
            guard isPluginsViewActive != false, generation == pluginsLoadGeneration, !Task.isCancelled else { return }
            await pollRepositoryAfterUpdate(expectedGeneration: generation)
        }
    }

    func loadPluginList(resetPage: Bool = false) async {
        guard isPluginsViewActive != false else { return }
        pluginListGeneration &+= 1
        let listGen = pluginListGeneration
        if resetPage {
            pluginPage = 1
        }
        isLoadingPackageList = true
        defer {
            if listGen == pluginListGeneration {
                isLoadingPackageList = false
            }
        }

        let trimmedSearch = pluginSearchCondition.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedInitial = pluginSearchInitials.trimmingCharacters(in: .whitespacesAndNewlines)

        let params = PluginsGetListParams(
            status: pluginFilterStatus.rawValue, // Always integer (`4` for All, never `""`)
            limit: pluginLimit,
            page: pluginPage,
            searchCondition: trimmedSearch.isEmpty ? nil : trimmedSearch,
            searchInitials: trimmedInitial.isEmpty ? nil : trimmedInitial
        )

        do {
            let resp: PluginsPackageListResponse = try await rpcClient.call(
                module: "plugins",
                method: "get_list",
                params: params
            )
            guard listGen == pluginListGeneration, isPluginsViewActive != false, !Task.isCancelled else { return }
            pluginPackages = resp.packages
            pluginCountSearch = resp.countSearch
        } catch {
            guard listGen == pluginListGeneration else { return }
            if !error.isCancellationError {
                toastManager.showError(L10n.Apps.Plugins.failedToLoadPackageList(error.localizedDescription))
            }
        }
    }

    func refreshInstalledLuCIApps() async {
        guard isPluginsViewActive != false else { return }
        let generation = pluginsLoadGeneration
        let params = PluginsGetListParams(
            status: PluginsFilterStatus.installed.rawValue,
            limit: 200,
            page: 1,
            searchCondition: "luci-app-",
            searchInitials: nil
        )
        if let resp: PluginsPackageListResponse = try? await rpcClient.call(
            module: "plugins",
            method: "get_list",
            params: params
        ) {
            guard isPluginsViewActive != false, generation == pluginsLoadGeneration, !Task.isCancelled else { return }
            installedLuCIApps = resp.packages.filter(\.isLuCIApp)
        }
        guard isPluginsViewActive != false, generation == pluginsLoadGeneration, !Task.isCancelled else { return }
        if let luciResp: LuCIStatusResponse = try? await rpcClient.call(module: "luci", method: "get_status") {
            guard isPluginsViewActive != false, generation == pluginsLoadGeneration, !Task.isCancelled else { return }
            luciInstalledForPlugins = luciResp.installStatus == .installed
        }
    }

    @discardableResult
    func fetchPackageInfo(for package: PluginsPackageItem) async -> Bool {
        guard !isLoadingPackageInfo else { return false }
        isLoadingPackageInfo = true
        selectedPackageForInfo = package
        selectedPackageInfoTitle = package.name
        defer { isLoadingPackageInfo = false }

        do {
            let resp: PluginsPackageInfoResponse = try await rpcClient.call(
                module: "plugins",
                method: "get_package_info",
                params: PluginsPackageNameParams(name: package.name)
            )
            selectedPackageInfoText = resp.info.isEmpty ? L10n.Apps.Plugins.noDetailsAvailable : resp.info
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Apps.Plugins.failedToFetchPackageInfo(error.localizedDescription))
            }
            return false
        }
    }

    @discardableResult
    func installPackage(name: String) async -> PluginsActionResponse? {
        guard !isMutatingPackage else { return nil }
        let generation = pluginsLoadGeneration
        isMutatingPackage = true
        defer { isMutatingPackage = false }

        do {
            let resp: PluginsActionResponse = try await rpcClient.call(
                module: "plugins",
                method: "install_package",
                params: PluginsInstallParams(name: [name]),
                timeoutInterval: 180
            )
            if let errMsg = resp.errMsg, !errMsg.isEmpty {
                toastManager.showError(L10n.Apps.Plugins.installationFailed(errMsg))
            } else {
                toastManager.showSuccess(L10n.Apps.Plugins.packageInstalledSuccessfully(name))
            }
            if isPluginsViewActive != false, generation == pluginsLoadGeneration, !Task.isCancelled {
                await refreshAfterPackageMutation(packageName: name, expectedGeneration: generation)
            }
            return resp
        } catch {
            if !error.isCancellationError {
                toastManager.showError(AppsM3cErrorMapper.mapPluginError(error, defaultPrefix: L10n.Apps.Plugins.failedToInstallPackage))
            }
            return nil
        }
    }

    @discardableResult
    func removePackage(name: String, force: Bool) async -> PluginsActionResponse? {
        guard !isMutatingPackage else { return nil }
        let generation = pluginsLoadGeneration
        isMutatingPackage = true
        defer { isMutatingPackage = false }

        do {
            let resp: PluginsActionResponse = try await rpcClient.call(
                module: "plugins",
                method: "remove_package",
                params: PluginsRemoveParams(name: name, force: force),
                timeoutInterval: 180
            )
            if let errMsg = resp.errMsg, !errMsg.isEmpty {
                toastManager.showError(L10n.Apps.Plugins.uninstallFailed(errMsg))
            } else {
                toastManager.showSuccess(L10n.Apps.Plugins.uninstalledPackage(name))
            }
            if isPluginsViewActive != false, generation == pluginsLoadGeneration, !Task.isCancelled {
                await refreshAfterPackageMutation(packageName: name, expectedGeneration: generation)
            }
            return resp
        } catch {
            if !error.isCancellationError {
                toastManager.showError(AppsM3cErrorMapper.mapPluginError(error, defaultPrefix: L10n.Apps.Plugins.failedToUninstallPackage))
            }
            return nil
        }
    }

    func loadPluginSources() async {
        guard !isLoadingSources else { return }
        isLoadingSources = true
        defer { isLoadingSources = false }

        do {
            let resp: PluginsConfigResponse = try await rpcClient.call(
                module: "plugins",
                method: "get_config"
            )
            pluginSources = resp.source
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Apps.Plugins.failedToLoadSoftwareFeeds(error.localizedDescription))
            }
        }
    }

    @discardableResult
    func savePluginSources(_ sources: [PluginsSourceItem]) async -> Bool {
        guard !isSavingSources else { return false }
        isSavingSources = true
        defer { isSavingSources = false }

        do {
            try await rpcClient.callVoid(
                module: "plugins",
                method: "set_config",
                params: PluginsSetConfigParams(sources: sources),
                timeoutInterval: 180
            )
            pluginSources = sources
            toastManager.showSuccess(L10n.Apps.Plugins.savedCustomPackageRepositories)
            return true
        } catch {
            if !error.isCancellationError {
                toastManager.showError(L10n.Apps.Plugins.failedToSaveSoftwareRepository(error.localizedDescription))
            }
            return false
        }
    }

    private func refreshAfterPackageMutation(packageName: String, expectedGeneration: Int) async {
        guard isPluginsViewActive != false, expectedGeneration == pluginsLoadGeneration, !Task.isCancelled else { return }
        if let repo: PluginsRepoStatusResponse = try? await rpcClient.call(
            module: "plugins",
            method: "get_repository_status"
        ) {
            guard isPluginsViewActive != false, expectedGeneration == pluginsLoadGeneration, !Task.isCancelled else { return }
            repoStatus = repo
        }
        guard isPluginsViewActive != false, expectedGeneration == pluginsLoadGeneration, !Task.isCancelled else { return }
        if let flash: PluginsFlashSpaceStatus = try? await rpcClient.call(
            module: "system",
            method: "get_status"
        ) {
            guard isPluginsViewActive != false, expectedGeneration == pluginsLoadGeneration, !Task.isCancelled else { return }
            flashSpace = flash
        }
        guard isPluginsViewActive != false, expectedGeneration == pluginsLoadGeneration, !Task.isCancelled else { return }
        pluginFilterStatus = .all
        pluginSearchCondition = packageName
        pluginSearchInitials = ""
        await loadPluginList(resetPage: true)
        guard isPluginsViewActive != false, expectedGeneration == pluginsLoadGeneration, !Task.isCancelled else { return }
        await refreshInstalledLuCIApps()
    }

    private func pollRepositoryAfterUpdate(expectedGeneration: Int) async {
        guard isPluginsViewActive != false, expectedGeneration == pluginsLoadGeneration, !Task.isCancelled else { return }
        if let repo: PluginsRepoStatusResponse = try? await rpcClient.call(
            module: "plugins",
            method: "get_repository_status"
        ) {
            guard isPluginsViewActive != false, expectedGeneration == pluginsLoadGeneration, !Task.isCancelled else { return }
            repoStatus = repo
            if repo.isUpdating {
                startPluginsRepoPolling()
            } else {
                pluginsRepoPollBox.cancel()
                await loadPluginList(resetPage: true)
                guard isPluginsViewActive != false, expectedGeneration == pluginsLoadGeneration, !Task.isCancelled else { return }
                await refreshInstalledLuCIApps()
            }
        }
    }

    func startPluginsRepoPolling() {
        guard isPluginsViewActive != false else {
            pluginsRepoPollBox.cancel()
            return
        }
        let token = pluginsRepoPollBox.nextGeneration()
        let interval = timing.pluginsRepoPollInterval
        let task = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                guard !Task.isCancelled,
                      let self,
                      self.pluginsRepoPollBox.isCurrent(token),
                      self.isPluginsViewActive != false else { break }
                if let repo: PluginsRepoStatusResponse = try? await self.rpcClient.call(
                    module: "plugins",
                    method: "get_repository_status"
                ) {
                    guard self.pluginsRepoPollBox.isCurrent(token),
                          self.isPluginsViewActive != false else { break }
                    if self.repoStatus != repo {
                        self.repoStatus = repo
                    }
                    if !repo.isUpdating {
                        await self.loadPluginList(resetPage: true)
                        guard !Task.isCancelled,
                              self.pluginsRepoPollBox.isCurrent(token),
                              self.isPluginsViewActive != false else { break }
                        await self.refreshInstalledLuCIApps()
                        break
                    }
                }
            }
        }
        pluginsRepoPollBox.setTask(task)
    }

}
