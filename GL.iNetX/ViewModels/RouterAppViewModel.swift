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
            return "未连接"
        case .connecting:
            return "正在连接..."
        case .connected:
            return "已连接"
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
    var selectedDestination: SidebarDestination = .overview
    var connectionState: ConnectionState = .disconnected

    // Form fields
    var host: String = "192.168.8.1"
    var useHTTPS: Bool = false
    var username: String = "root"
    var password: String = ""

    // Overview & capability state
    var overview: SystemOverviewSnapshot?
    var systemInfo: SystemInfoResponse?
    var installedSDK4Plugins: [UIMenuEntry] = []
    var hasUSBPowerPlugin: Bool = false
    var lastUpdated: Date?
    var isRefreshing: Bool = false
    var isAutoRefreshEnabled: Bool = true
    var statusBannerMessage: String?
    var hasSavedCredentials: Bool = false

    let rpcClient: RPCClient
    let toastManager: ToastManager
    private let keychain: any CredentialsStoring
    private var hasBootstrapped = false
    private var refreshGeneration: Int = 0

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
            await connectAndSave(persistToKeychain: false)
        } else {
            selectedDestination = .connectionSettings
        }
    }

    func loadSavedCredentialsIntoForm() {
        do {
            if let saved = try keychain.load() {
                host = saved.host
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
            let message = "请输入有效的路由器 IP 或域名。"
            connectionState = .error(message)
            toastManager.showError(message)
            return
        }
        do {
            try keychain.save(credentials)
            hasSavedCredentials = true
            let message = "凭据已安全保存至 macOS Keychain。"
            statusBannerMessage = message
            toastManager.showSuccess(message)
        } catch {
            connectionState = .error(error.localizedDescription)
            toastManager.showError(error.localizedDescription)
        }
    }

    func connectAndSave(persistToKeychain: Bool = true) async {
        let credentials = makeCredentials()
        guard credentials.rpcURL != nil else {
            let message = "请输入有效的路由器 IP 或域名。"
            connectionState = .error(message)
            toastManager.showError(message)
            return
        }
        guard !credentials.username.isEmpty, !credentials.password.isEmpty else {
            let message = "请输入用户名和密码。"
            connectionState = .error(message)
            toastManager.showError(message)
            return
        }

        statusBannerMessage = nil
        connectionState = .connecting
        overview = nil
        systemInfo = nil
        installedSDK4Plugins = []
        hasUSBPowerPlugin = false
        lastUpdated = nil
        refreshGeneration &+= 1
        let generation = refreshGeneration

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
            toastManager.showSuccess("已连接至 \(credentials.host)")
        } catch {
            guard generation == refreshGeneration else { return }
            connectionState = .error(error.localizedDescription)
            toastManager.showError(error.localizedDescription)
        }
    }

    func disconnect() async {
        refreshGeneration &+= 1
        isRefreshing = false
        await rpcClient.disconnect()
        connectionState = .disconnected
        overview = nil
        systemInfo = nil
        installedSDK4Plugins = []
        hasUSBPowerPlugin = false
        lastUpdated = nil
        let message = "已断开与路由器的连接。"
        statusBannerMessage = message
        toastManager.showInfo(message)
    }

    func clearSavedCredentials() async {
        await disconnect()
        do {
            try keychain.delete()
            hasSavedCredentials = false
            password = ""
            let message = "已清除 Keychain 中保存的路由器凭据。"
            statusBannerMessage = message
            toastManager.showInfo(message)
        } catch {
            connectionState = .error(error.localizedDescription)
            toastManager.showError(error.localizedDescription)
        }
    }

    func refreshOverview() async {
        await refreshSystemStatus()
    }

    func refreshSystemStatus() async {
        guard !isRefreshing else { return }
        refreshGeneration &+= 1
        let generation = refreshGeneration

        do {
            try await performSystemStatusRefresh(generation: generation)
            guard generation == refreshGeneration else { return }
            if !connectionState.isConnected {
                connectionState = .connected
            }
        } catch {
            guard generation == refreshGeneration else { return }
            connectionState = .error(error.localizedDescription)
        }
    }

    private func performSystemStatusRefresh(generation: Int) async throws {
        isRefreshing = true
        defer {
            if generation == refreshGeneration {
                isRefreshing = false
            }
        }

        async let infoTask = rpcClient.getSystemInfo()
        async let statusTask: SystemStatusResponse? = try? await rpcClient.getSystemStatus()
        async let loadTask: SystemLoadResponse? = try? await rpcClient.getSystemLoad()
        async let menuTask: UIMenuListResponse? = try? await rpcClient.getMenuList()

        let info = try await infoTask
        let status = await statusTask
        let load = await loadTask
        let menuResponse = await menuTask

        guard generation == refreshGeneration else { return }

        systemInfo = info
        overview = SystemOverviewSnapshot(
            info: info,
            status: status ?? SystemStatusResponse(system: nil),
            load: load
        )
        let menus = menuResponse?.menus ?? []
        let activeMode = Self.routerModeName(for: status?.system?.mode)
        installedSDK4Plugins = Self.extractInstalledSDK4Plugins(
            from: menus,
            systemInfo: info,
            routerMode: activeMode
        )
        hasUSBPowerPlugin = menus.contains { $0.view.trimmingCharacters(in: .whitespacesAndNewlines) == "usbpower" }
        lastUpdated = Date()
    }

    /// Returns visible destinations for a sidebar category based on hardware/software capabilities.
    /// Note: Never applies WebUI `lang_hide: ["zh-cn"]` / `countryCode == "CN"` censorship to
    /// VPN, AdGuard Home, DDNS, or Tor.
    func visibleDestinations(for category: SidebarCategory) -> [SidebarDestination] {
        var destinations = SidebarDestination.staticDestinations(for: category).filter { destination in
            guard let info = systemInfo else { return true }
            let hw = info.hardwareFeature
            let sw = info.softwareFeature

            switch destination {
            case .networkStorage:
                return sw?.nas != false
            case .switchButton:
                guard let hw else { return true }
                return !(hw.switchButton ?? "").isEmpty
            case .vlan:
                return hw?.novlan != true
            case .vpnDashboard, .vpnClient, .wireGuardServer, .openVPNServer:
                return sw?.vpn != false
            case .adGuardHome:
                return sw?.adguard != false
            case .tor:
                return sw?.tor != false
            case .ipv6:
                return sw?.ipv6 != false
            case .multiWAN:
                return sw?.nomwan != true
            default:
                return true
            }
        }

        if category == .applications {
            destinations.append(contentsOf: installedSDK4Plugins.map { .sdk4Plugin($0) })
        }

        return destinations
    }

    /// Returns all capability-visible destinations across all categories.
    func allVisibleDestinations() -> [SidebarDestination] {
        SidebarCategory.allCases.flatMap { visibleDestinations(for: $0) }
    }

    /// Returns visible tab destinations for a consolidated sidebar hub while respecting
    /// hardware/software capability gating.
    func visibleTabs(for hub: SidebarHub) -> [SidebarDestination] {
        switch hub {
        case .sdk4Plugin(let entry):
            return installedSDK4Plugins.contains(entry) ? [.sdk4Plugin(entry)] : []
        default:
            let visibleSet = Set(allVisibleDestinations())
            return hub.orderedDestinations.filter { visibleSet.contains($0) }
        }
    }

    /// Returns visible consolidated hubs for a sidebar group, inserting dynamic SDK4 plugins
    /// right after `软件包`.
    func visibleHubs(for group: SidebarHubGroup) -> [SidebarHub] {
        let visibleSet = Set(allVisibleDestinations())
        var hubs: [SidebarHub] = []

        for hub in SidebarHub.staticHubs(for: group) {
            if hub.orderedDestinations.contains(where: { visibleSet.contains($0) }) {
                hubs.append(hub)
            }
            if hub == .plugins && group == .extensionsSystem {
                hubs.append(contentsOf: installedSDK4Plugins.map { .sdk4Plugin($0) })
            }
        }

        return hubs
    }

    static func routerModeName(for mode: Int?) -> String {
        switch mode {
        case 0, nil: return "router"
        case 1: return "wds"
        case 2: return "relay"
        case 3: return "mesh"
        case 4: return "ap"
        case 6: return "passthrough"
        case 7: return "agent"
        default: return "unknown"
        }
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

    private func makeCredentials() -> RouterCredentials {
        RouterCredentials(
            host: host.trimmingCharacters(in: .whitespacesAndNewlines),
            useHTTPS: useHTTPS,
            username: username.trimmingCharacters(in: .whitespacesAndNewlines),
            password: password
        )
    }
}
