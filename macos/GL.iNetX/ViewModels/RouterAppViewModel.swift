import Foundation
import Observation

enum ConnectionState: Equatable, Sendable {
    case disconnected
    case connecting
    case connected
    case error(String)

    var label: String {
        switch self {
        case .disconnected:
            return L10n.Common.disconnected
        case .connecting:
            return L10n.Common.connectingEllipsis
        case .connected:
            return L10n.Common.connected
        case .error(let message):
            return message
        }
    }

    var isConnected: Bool {
        if case .connected = self {
            return true
        }
        return false
    }
}

@MainActor
@Observable
final class RouterAppViewModel {
    private(set) var selectedDestination: SidebarDestination = .overview {
        didSet {
            recordSelectedDestinationForHub(selectedDestination)
        }
    }
    var connectionState: ConnectionState = .disconnected

    // Form fields
    var host: String = "192.168.8.1"
    var useHTTPS: Bool = true
    var username: String = "root"
    var password: String = ""

    // Overview & capability state
    var overview: SystemOverviewSnapshot?
    var systemInfo: SystemInfoResponse? {
        didSet { invalidateNavigationCache() }
    }
    var installedSDK4Plugins: [UIMenuEntry] = [] {
        didSet { invalidateNavigationCache() }
    }
    var hasUSBPowerPlugin: Bool = false
    var lastUpdated: Date?
    var isRefreshing: Bool = false
    var isAutoRefreshEnabled: Bool = true
    var statusBannerMessage: String?
    var hasSavedCredentials: Bool = false
    var isAwaitingRebootRecovery: Bool = false
    var pendingCertificateMismatch: CertificateMismatchEvent?
    var pendingInsecureAutoConnect: Bool = false
    private(set) var unsavedChangesPageTitles: [String] = []
    var pendingNavigationDestination: SidebarDestination?

    var unsavedChangesPageTitle: String? {
        unsavedChangesPageTitles.last
    }

    var hasUnsavedChanges: Bool {
        !unsavedChangesPageTitles.isEmpty
    }

    var isUsingInsecureHTTPConnection: Bool {
        !useHTTPS && connectionState.isConnected
    }

    func setUnsavedChanges(_ hasUnsaved: Bool, forPage pageTitle: String) {
        if hasUnsaved {
            unsavedChangesPageTitles.removeAll { $0 == pageTitle }
            unsavedChangesPageTitles.append(pageTitle)
        } else {
            unsavedChangesPageTitles.removeAll { $0 == pageTitle }
        }
    }

    func clearUnsavedChanges() {
        unsavedChangesPageTitles.removeAll()
        pendingNavigationDestination = nil
    }

    func requestNavigation(to destination: SidebarDestination) {
        guard destination != selectedDestination else { return }
        if !unsavedChangesPageTitles.isEmpty {
            pendingNavigationDestination = destination
            return
        }
        selectedDestination = destination
    }

    /// Explicitly sets `selectedDestination` without triggering the unsaved-changes prompt.
    /// Intended for tests and internal reset flows only; views should always call `requestNavigation(to:)`.
    func forceNavigate(to destination: SidebarDestination) {
        pendingNavigationDestination = nil
        selectedDestination = destination
    }

    func confirmDiscardUnsavedChangesAndNavigate() {
        let next = pendingNavigationDestination
        pendingNavigationDestination = nil
        unsavedChangesPageTitles.removeAll()
        if let next {
            selectedDestination = next
        }
    }

    func cancelPendingNavigation() {
        pendingNavigationDestination = nil
    }

    static let maxConsecutiveRefreshFailuresBeforeDisconnect = 3

    let rpcClient: RPCClient
    let toastManager: ToastManager
    private let keychain: any CredentialsStoring
    @ObservationIgnored private var hasBootstrapped = false
    @ObservationIgnored private var refreshGeneration: Int = 0
    @ObservationIgnored private var isRefreshInFlight: Bool = false
    @ObservationIgnored private var consecutiveRefreshFailures: Int = 0

    // Cached navigation visibility snapshots (invalidated whenever systemInfo or installedSDK4Plugins changes)
    @ObservationIgnored private var cachedAllVisibleDestinations: [SidebarDestination]?
    @ObservationIgnored private var cachedVisibleDestinationSet: Set<SidebarDestination>?
    @ObservationIgnored private var cachedVisibleHubsByGroup: [SidebarHubGroup: [SidebarHub]] = [:]
    @ObservationIgnored private var lastSelectedDestinationByHub: [SidebarHub: SidebarDestination] = [:]

    // Session-scoped lazy feature ViewModels so DetailContainers never re-allocate throwaway VMs
    // on parent re-renders and preserve loaded state across sidebar navigation.
    @ObservationIgnored private var _internetViewModel: InternetViewModel?
    @ObservationIgnored private var _wirelessViewModel: WirelessViewModel?
    @ObservationIgnored private var _clientsViewModel: ClientsViewModel?
    @ObservationIgnored private var _vpnViewModel: VPNViewModel?
    @ObservationIgnored private var _vpnServerViewModel: VPNServerViewModel?
    @ObservationIgnored private var _networkF29ViewModel: NetworkF29ViewModel?
    @ObservationIgnored private var _networkF210ViewModel: NetworkF210ViewModel?
    @ObservationIgnored private var _networkF211ViewModel: NetworkF211ViewModel?
    @ObservationIgnored private var _applicationsViewModel: ApplicationsViewModel?
    @ObservationIgnored private var _applicationsM3cViewModel: ApplicationsM3cViewModel?
    @ObservationIgnored private var _systemAdminViewModel: SystemAdminViewModel?
    @ObservationIgnored private var _systemOverviewDashboardViewModel: SystemOverviewDashboardViewModel?
    @ObservationIgnored private var _luciPortalViewModel: LuCIPortalViewModel?

    var internetViewModel: InternetViewModel {
        if let existing = _internetViewModel { return existing }
        let vm = InternetViewModel(rpcClient: rpcClient, toastManager: toastManager)
        _internetViewModel = vm
        return vm
    }

    var wirelessViewModel: WirelessViewModel {
        if let existing = _wirelessViewModel { return existing }
        let vm = WirelessViewModel(rpcClient: rpcClient, toastManager: toastManager)
        _wirelessViewModel = vm
        return vm
    }

    var clientsViewModel: ClientsViewModel {
        if let existing = _clientsViewModel { return existing }
        let vm = ClientsViewModel(rpcClient: rpcClient, toastManager: toastManager)
        _clientsViewModel = vm
        return vm
    }

    var vpnViewModel: VPNViewModel {
        if let existing = _vpnViewModel { return existing }
        let vm = VPNViewModel(rpcClient: rpcClient, toastManager: toastManager)
        _vpnViewModel = vm
        return vm
    }

    var vpnServerViewModel: VPNServerViewModel {
        if let existing = _vpnServerViewModel { return existing }
        let vm = VPNServerViewModel(rpcClient: rpcClient, toastManager: toastManager)
        _vpnServerViewModel = vm
        return vm
    }

    var networkF29ViewModel: NetworkF29ViewModel {
        if let existing = _networkF29ViewModel { return existing }
        let vm = NetworkF29ViewModel(rpcClient: rpcClient, toastManager: toastManager)
        _networkF29ViewModel = vm
        return vm
    }

    var networkF210ViewModel: NetworkF210ViewModel {
        if let existing = _networkF210ViewModel { return existing }
        let vm = NetworkF210ViewModel(rpcClient: rpcClient, toastManager: toastManager)
        _networkF210ViewModel = vm
        return vm
    }

    var networkF211ViewModel: NetworkF211ViewModel {
        if let existing = _networkF211ViewModel { return existing }
        let vm = NetworkF211ViewModel(rpcClient: rpcClient, toastManager: toastManager)
        _networkF211ViewModel = vm
        return vm
    }

    var applicationsViewModel: ApplicationsViewModel {
        if let existing = _applicationsViewModel { return existing }
        let vm = ApplicationsViewModel(rpcClient: rpcClient, toastManager: toastManager)
        _applicationsViewModel = vm
        return vm
    }

    var applicationsM3cViewModel: ApplicationsM3cViewModel {
        if let existing = _applicationsM3cViewModel { return existing }
        let vm = ApplicationsM3cViewModel(rpcClient: rpcClient, toastManager: toastManager)
        _applicationsM3cViewModel = vm
        return vm
    }

    var systemAdminViewModel: SystemAdminViewModel {
        if let existing = _systemAdminViewModel { return existing }
        let vm = SystemAdminViewModel(rpcClient: rpcClient, toastManager: toastManager)
        _systemAdminViewModel = vm
        return vm
    }

    var systemOverviewDashboardViewModel: SystemOverviewDashboardViewModel {
        if let existing = _systemOverviewDashboardViewModel { return existing }
        let vm = SystemOverviewDashboardViewModel(rpcClient: rpcClient)
        _systemOverviewDashboardViewModel = vm
        return vm
    }

    var luciPortalViewModel: LuCIPortalViewModel {
        if let existing = _luciPortalViewModel { return existing }
        let vm = LuCIPortalViewModel(rpcClient: rpcClient, toastManager: toastManager)
        _luciPortalViewModel = vm
        return vm
    }

    private func resetFeatureViewModels(preservingSystemAdmin: Bool = false) {
        _internetViewModel?.stopAllPolling()
        _wirelessViewModel?.stopAllPolling()
        _clientsViewModel?.stopAllPolling()
        _vpnViewModel?.stopDashboardPolling()
        _vpnServerViewModel?.stopAllPolling()
        _networkF29ViewModel?.stopDNSPolling()
        _networkF211ViewModel?.stopAllPolling()
        _applicationsViewModel?.stopAllPolling()
        _applicationsM3cViewModel?.stopAllPolling()
        _systemOverviewDashboardViewModel?.reset()
        _luciPortalViewModel?.deactivate()
        if !preservingSystemAdmin {
            _systemAdminViewModel?.onDisappear()
            _systemAdminViewModel = nil
        }

        _internetViewModel = nil
        _wirelessViewModel = nil
        _clientsViewModel = nil
        _vpnViewModel = nil
        _vpnServerViewModel = nil
        _networkF29ViewModel = nil
        _networkF210ViewModel = nil
        _networkF211ViewModel = nil
        _applicationsViewModel = nil
        _applicationsM3cViewModel = nil
        _systemOverviewDashboardViewModel = nil
        _luciPortalViewModel = nil
        LuCISharedWebDataStore.reset()
        unsavedChangesPageTitles.removeAll()
        pendingNavigationDestination = nil
        lastSelectedDestinationByHub.removeAll()
    }

    private func recordSelectedDestinationForHub(_ destination: SidebarDestination) {
        if let hub = destination.sidebarHub {
            lastSelectedDestinationByHub[hub] = destination
        }
    }

    private func invalidateNavigationCache() {
        cachedAllVisibleDestinations = nil
        cachedVisibleDestinationSet = nil
        cachedVisibleHubsByGroup.removeAll(keepingCapacity: true)
    }

    var storageModuleName: String {
        systemInfo?.nasModuleName ?? "nas-web"
    }

    init(
        rpcClient: RPCClient = RPCClient(),
        keychain: any CredentialsStoring = KeychainStore(),
        toastManager: ToastManager = ToastManager()
    ) {
        self.rpcClient = rpcClient
        self.keychain = keychain
        self.toastManager = toastManager
        loadSavedCredentialsIntoForm()
    }

    func bootstrapIfNeeded() async {
        guard !hasBootstrapped else { return }
        hasBootstrapped = true

        if hasSavedCredentials, !password.isEmpty {
            if !useHTTPS {
                pendingInsecureAutoConnect = true
                selectedDestination = .connectionSettings
                return
            }
            await connectAndSave(persistToKeychain: false)
        } else {
            selectedDestination = .connectionSettings
        }
    }

    func upgradeSavedHTTPToHTTPSAndConnect() async {
        pendingInsecureAutoConnect = false
        useHTTPS = true
        await connectAndSave(persistToKeychain: true)
    }

    func confirmInsecureHTTPAutoConnect() async {
        pendingInsecureAutoConnect = false
        await connectAndSave(persistToKeychain: false)
    }

    func dismissInsecureHTTPAutoConnect() {
        pendingInsecureAutoConnect = false
    }

    func loadSavedCredentialsIntoForm() {
        do {
            if let saved = try keychain.load() {
                host = RouterCredentials.extractExplicitScheme(from: saved.host).host
                useHTTPS = saved.useHTTPS
                username = saved.username
                password = saved.password
                hasSavedCredentials = true
            } else {
                hasSavedCredentials = false
            }
        } catch {
            hasSavedCredentials = false
            statusBannerMessage = error.localizedDescription
        }
    }

    func saveCredentialsOnly() {
        let credentials = makeCredentials()
        guard credentials.rpcURL != nil else {
            let message = L10n.Connection.enterValidRouterIpDomain
            connectionState = .error(message)
            toastManager.showError(message)
            return
        }
        do {
            try keychain.save(credentials)
            hasSavedCredentials = true
            let message = L10n.Connection.credentialsSecurelySavedMacosKeychain
            statusBannerMessage = message
            toastManager.showSuccess(message)
        } catch {
            connectionState = .error(error.localizedDescription)
            toastManager.showError(error.localizedDescription)
        }
    }

    func connectAndSave(persistToKeychain: Bool = true) async {
        if case .connecting = connectionState {
            return
        }
        let credentials = makeCredentials()
        guard credentials.rpcURL != nil else {
            let message = L10n.Connection.enterValidRouterIpDomain
            connectionState = .error(message)
            toastManager.showError(message)
            return
        }
        guard !credentials.username.isEmpty, !credentials.password.isEmpty else {
            let message = L10n.Connection.enterUsernamePassword
            connectionState = .error(message)
            toastManager.showError(message)
            return
        }

        statusBannerMessage = nil
        isAwaitingRebootRecovery = false
        consecutiveRefreshFailures = 0
        connectionState = .connecting
        isRefreshInFlight = true
        resetFeatureViewModels()
        overview = nil
        systemInfo = nil
        installedSDK4Plugins = []
        hasUSBPowerPlugin = false
        lastUpdated = nil
        refreshGeneration &+= 1
        let generation = refreshGeneration
        defer {
            if generation == refreshGeneration {
                isRefreshInFlight = false
            }
        }

        do {
            _ = try await rpcClient.login(credentials: credentials)
            guard generation == refreshGeneration else { return }
            if persistToKeychain {
                try keychain.save(credentials)
                hasSavedCredentials = true
            }
            try await performSystemStatusRefresh(generation: generation)
            guard generation == refreshGeneration else { return }
            connectionState = .connected
            if selectedDestination == .connectionSettings {
                selectedDestination = .overview
            }
            toastManager.showSuccess(L10n.Common.connectedTo(credentials.host))
        } catch {
            guard generation == refreshGeneration else { return }
            if error.isCancellationError {
                return
            }
            connectionState = .error(error.localizedDescription)
            toastManager.showError(error.localizedDescription)
        }
    }

    func disconnect(
        preservingSystemAdmin: Bool = false,
        showToast: Bool = true
    ) async {
        refreshGeneration &+= 1
        isRefreshing = false
        isRefreshInFlight = false
        consecutiveRefreshFailures = 0
        isAwaitingRebootRecovery = preservingSystemAdmin
        resetFeatureViewModels(preservingSystemAdmin: preservingSystemAdmin)
        await rpcClient.disconnect()
        connectionState = .disconnected
        overview = nil
        systemInfo = nil
        installedSDK4Plugins = []
        hasUSBPowerPlugin = false
        lastUpdated = nil
        let message = L10n.Connection.disconnectedFromTheRouter
        statusBannerMessage = message
        if showToast {
            toastManager.showInfo(message)
        }
    }

    func disconnectAfterPasswordChange() async {
        await disconnect(preservingSystemAdmin: false, showToast: false)
        password = ""
        if hasSavedCredentials {
            do {
                try keychain.delete()
                hasSavedCredentials = false
            } catch {
                statusBannerMessage = error.localizedDescription
            }
        }
        selectedDestination = .connectionSettings
    }

    func clearSavedCredentials() async {
        await disconnect(preservingSystemAdmin: false, showToast: false)
        do {
            try keychain.delete()
            hasSavedCredentials = false
            password = ""
            let message = L10n.Connection.clearedSavedRouterCredentialsKeychain
            statusBannerMessage = message
            toastManager.showInfo(message)
        } catch {
            connectionState = .error(error.localizedDescription)
            toastManager.showError(error.localizedDescription)
        }
    }

    func refreshOverview(includeStaticMetadata: Bool = true) async {
        await refreshSystemStatus(includeStaticMetadata: includeStaticMetadata)
    }

    func refreshSystemStatus(includeStaticMetadata: Bool = true) async {
        guard !isRefreshing, !isRefreshInFlight else { return }
        if case .connecting = connectionState { return }
        isRefreshInFlight = true
        refreshGeneration &+= 1
        let generation = refreshGeneration
        defer {
            if generation == refreshGeneration {
                isRefreshInFlight = false
            }
        }

        do {
            try await performSystemStatusRefresh(
                generation: generation,
                includeStaticMetadata: includeStaticMetadata
            )
            guard generation == refreshGeneration else { return }
            if consecutiveRefreshFailures > 0 {
                consecutiveRefreshFailures = 0
                statusBannerMessage = nil
            }
            if !connectionState.isConnected {
                connectionState = .connected
            }
        } catch {
            guard generation == refreshGeneration else { return }
            if error.isCancellationError {
                return
            }
            let isAuthOrConfigFailure: Bool = {
                guard let rpcError = error as? RPCError else { return false }
                switch rpcError {
                case .accessDenied, .notConfigured:
                    return true
                default:
                    return false
                }
            }()
            if !connectionState.isConnected || isAuthOrConfigFailure {
                consecutiveRefreshFailures = 0
                connectionState = .error(error.localizedDescription)
            } else {
                consecutiveRefreshFailures += 1
                if consecutiveRefreshFailures >= Self.maxConsecutiveRefreshFailuresBeforeDisconnect {
                    consecutiveRefreshFailures = 0
                    connectionState = .error(error.localizedDescription)
                } else {
                    statusBannerMessage = error.localizedDescription
                    if includeStaticMetadata {
                        toastManager.showError(error.localizedDescription)
                    }
                }
            }
        }
    }

    private func performSystemStatusRefresh(
        generation: Int,
        includeStaticMetadata: Bool = true
    ) async throws {
        let shouldShowRefreshingIndicator = includeStaticMetadata || overview == nil
        if shouldShowRefreshingIndicator && !isRefreshing {
            isRefreshing = true
        }
        defer {
            if generation == refreshGeneration && isRefreshing {
                isRefreshing = false
            }
        }

        let needsStaticMetadata = includeStaticMetadata || systemInfo == nil

        if needsStaticMetadata {
            async let infoTask = rpcClient.getSystemInfo()
            async let statusTask: SystemStatusResponse? = try? await rpcClient.getSystemStatus()
            async let loadTask: SystemLoadResponse? = try? await rpcClient.getSystemLoad()
            async let menuTask: UIMenuListResponse? = try? await rpcClient.getMenuList()

            let info = try await infoTask
            let status = await statusTask
            let load = await loadTask
            let menuResponse = await menuTask

            guard generation == refreshGeneration else { return }

            if systemInfo != info {
                systemInfo = info
            }
            let nextOverview = SystemOverviewSnapshot(
                info: info,
                status: status ?? SystemStatusResponse(system: nil),
                load: load
            )
            if overview != nextOverview {
                overview = nextOverview
            }
            let menus = menuResponse?.menus ?? []
            let activeMode = Self.routerModeName(for: status?.system?.mode)
            let nextPlugins = Self.extractInstalledSDK4Plugins(
                from: menus,
                systemInfo: info,
                routerMode: activeMode
            )
            if installedSDK4Plugins != nextPlugins {
                installedSDK4Plugins = nextPlugins
            }
            let nextUSBPower = menus.contains { $0.view.trimmingCharacters(in: .whitespacesAndNewlines) == "usbpower" }
            if hasUSBPowerPlugin != nextUSBPower {
                hasUSBPowerPlugin = nextUSBPower
            }
            if selectedDestination != .connectionSettings,
               selectedDestination != .overview,
               !visibleDestinationSet().contains(selectedDestination) {
                selectedDestination = .overview
            }
            lastUpdated = Date()
        } else if let info = systemInfo {
            async let statusTask = rpcClient.getSystemStatus()
            async let loadTask: SystemLoadResponse? = try? await rpcClient.getSystemLoad()

            let status = try await statusTask
            let load = await loadTask

            guard generation == refreshGeneration else { return }

            let nextOverview = SystemOverviewSnapshot(
                info: info,
                status: status,
                load: load
            )
            if overview != nextOverview {
                overview = nextOverview
            }
            lastUpdated = Date()
        }
    }

    /// Returns all capability-visible destinations across all router hubs, dynamic SDK4 plugins,
    /// and app-level destinations (such as `.connectionSettings` so `⌘K` search always finds it).
    /// Note: Never applies WebUI `lang_hide: ["zh-cn"]` / `countryCode == "CN"` censorship to
    /// VPN, AdGuard Home, DDNS, or Tor.
    func allVisibleDestinations() -> [SidebarDestination] {
        let info = systemInfo
        let sdk4Plugins = installedSDK4Plugins
        if let cached = cachedAllVisibleDestinations {
            return cached
        }
        var all = SidebarDestination.routerStaticDestinations.filter { $0.isSupported(by: info) }
        all.append(contentsOf: sdk4Plugins.map { .sdk4Plugin($0) })
        all.append(contentsOf: SidebarDestination.appLevelDestinations)
        cachedAllVisibleDestinations = all
        return all
    }

    func visibleDestinationSet() -> Set<SidebarDestination> {
        _ = systemInfo
        _ = installedSDK4Plugins
        if let cached = cachedVisibleDestinationSet {
            return cached
        }
        let set = Set(allVisibleDestinations())
        cachedVisibleDestinationSet = set
        return set
    }

    /// Returns visible tab destinations for a consolidated sidebar hub while respecting
    /// hardware/software capability gating.
    func visibleTabs(for hub: SidebarHub) -> [SidebarDestination] {
        switch hub {
        case .sdk4Plugin(let entry):
            return installedSDK4Plugins.contains(entry) ? [.sdk4Plugin(entry)] : []
        default:
            let visibleSet = visibleDestinationSet()
            return hub.orderedDestinations.filter { visibleSet.contains($0) }
        }
    }

    /// Returns the remembered tab for a sidebar hub when still capability-visible,
    /// falling back to the hub's first visible tab.
    func preferredDestination(for hub: SidebarHub) -> SidebarDestination? {
        let tabs = visibleTabs(for: hub)
        guard !tabs.isEmpty else { return nil }
        if let remembered = lastSelectedDestinationByHub[hub], tabs.contains(remembered) {
            return remembered
        }
        return tabs.first
    }

    /// Capability-aware display title for a sidebar hub.
    func displayTitle(for hub: SidebarHub) -> String {
        hub.displayTitle(visibleTabs: visibleTabs(for: hub))
    }

    /// Returns visible consolidated hubs for a sidebar group, inserting dynamic SDK4 plugins
    /// right after `软件包`.
    func visibleHubs(for group: SidebarHubGroup) -> [SidebarHub] {
        _ = systemInfo
        let sdk4Plugins = installedSDK4Plugins
        if let cached = cachedVisibleHubsByGroup[group] {
            return cached
        }

        let visibleSet = visibleDestinationSet()
        var hubs: [SidebarHub] = []

        for hub in SidebarHub.staticHubs(for: group) {
            if hub.orderedDestinations.contains(where: { visibleSet.contains($0) }) {
                hubs.append(hub)
            }
            if hub == .plugins && group == .extensions {
                hubs.append(contentsOf: sdk4Plugins.map { .sdk4Plugin($0) })
            }
        }

        cachedVisibleHubsByGroup[group] = hubs
        return hubs
    }

    static func routerModeName(for mode: Int?) -> String {
        RouterMode.apiName(for: mode)
    }

    /// Extracts installed SDK4 plugins while enforcing `country`, `firmwareCategories`,
    /// `showMode`, `hiddenMode`, `hardware`, and `systemInfo.hiddenFeatures`.
    /// Note: Strictly ignores `langHide` so CN users retain VPN/AdGuard/DDNS/Tor/SDK4 plugins (e.g. `momo`).
    static func extractInstalledSDK4Plugins(
        from menus: [UIMenuEntry],
        systemInfo: SystemInfoResponse? = nil,
        routerMode: String = "router"
    ) -> [UIMenuEntry] {
        var seenViews: Set<String> = []
        let hiddenSet: Set<String> = Set(
            (systemInfo?.hiddenFeatures ?? []).map {
                $0.trimmingCharacters(in: .whitespacesAndNewlines)
            }
        )
        let normalizedMode = routerMode.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let normalizedCountry = systemInfo?.countryCode?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let normalizedFWCategory = systemInfo?.firmwareCategory?.trimmingCharacters(in: .whitespacesAndNewlines)

        return menus
            .filter { entry in
                let viewName = entry.view.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !viewName.isEmpty else { return false }
                let normalizedParent = entry.parent?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                if normalizedParent == "applications" {
                    if let level = entry.level {
                        guard level == 1 || level == 2 else { return false }
                    }
                } else if normalizedParent.isEmpty {
                    guard entry.level == 1 else { return false }
                } else {
                    return false
                }
                guard !SidebarDestination.knownBuiltInViews.contains(viewName) else { return false }
                guard !SidebarDestination.excludedUnsupportedViews.contains(viewName) else { return false }

                if hiddenSet.contains(viewName) {
                    return false
                }
                if let fwCat = normalizedFWCategory, !fwCat.isEmpty,
                   let allowedCategories = entry.firmwareCategories {
                    guard allowedCategories.contains(where: {
                        $0.trimmingCharacters(in: .whitespacesAndNewlines).caseInsensitiveCompare(fwCat) == .orderedSame
                    }) else {
                        return false
                    }
                }
                if let hw = systemInfo?.hardwareFeature,
                   let requiredHW = entry.hardware?.trimmingCharacters(in: .whitespacesAndNewlines),
                   !requiredHW.isEmpty {
                    guard hw.supportsHardwareKey(requiredHW) else { return false }
                }
                if let hiddenModes = entry.hiddenMode,
                   hiddenModes.contains(where: {
                       $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == normalizedMode
                   }) {
                    return false
                }
                if let showModes = entry.showMode,
                   !showModes.contains(where: {
                       $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == normalizedMode
                   }) {
                    return false
                }
                if let countryCode = normalizedCountry, !countryCode.isEmpty,
                   let rule = entry.country?.value,
                   let codes = rule.codes {
                    let normalizedCodes = Set(codes.map {
                        $0.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
                    })
                    let isExcluded = rule.exclude ?? false
                    if isExcluded {
                        if normalizedCodes.contains(countryCode) { return false }
                    } else {
                        if !normalizedCodes.contains(countryCode) { return false }
                    }
                }

                return seenViews.insert(viewName).inserted
            }
            .sorted { lhs, rhs in
                let lhsIndex = lhs.index ?? Int.max
                let rhsIndex = rhs.index ?? Int.max
                if lhsIndex != rhsIndex {
                    return lhsIndex < rhsIndex
                }
                return lhs.view < rhs.view
            }
    }

    func trustPendingCertificateAndReconnect() async {
        guard let event = pendingCertificateMismatch else { return }
        RouterCertificatePinStore.shared.trustFingerprint(
            event.actualFingerprint,
            forHost: event.host,
            port: event.port
        )
        pendingCertificateMismatch = nil
        NotificationCenter.default.post(name: .glRouterCertificateTrusted, object: event)

        let rpcPort = makeCredentials().rpcURL?.port ?? (useHTTPS ? 443 : 80)
        if !connectionState.isConnected || event.port == rpcPort {
            await connectAndSave(persistToKeychain: false)
        }
    }

    func dismissPendingCertificateMismatch() {
        pendingCertificateMismatch = nil
    }

    func normalizeHostSchemeIfNeeded() {
        let extracted = RouterCredentials.extractExplicitScheme(from: host)
        guard let explicitHTTPS = extracted.explicitHTTPS else { return }
        if host != extracted.host {
            host = extracted.host
        }
        if useHTTPS != explicitHTTPS {
            useHTTPS = explicitHTTPS
        }
    }

    private func makeCredentials() -> RouterCredentials {
        let strippedHost = RouterCredentials.extractExplicitScheme(from: host).host
        return RouterCredentials(
            host: strippedHost,
            useHTTPS: useHTTPS,
            username: username.trimmingCharacters(in: .whitespacesAndNewlines),
            password: password
        )
    }
}
