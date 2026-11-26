import Foundation
import Observation

enum SidebarItem: String, CaseIterable, Identifiable, Sendable {
    case overview
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview:
            return "系统概览"
        case .settings:
            return "连接设置"
        }
    }

    var systemImage: String {
        switch self {
        case .overview:
            return "cpu"
        case .settings:
            return "network"
        }
    }
}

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
    var selectedTab: SidebarItem? = .overview
    var connectionState: ConnectionState = .disconnected

    // Form fields
    var host: String = "192.168.8.1"
    var useHTTPS: Bool = false
    var username: String = "root"
    var password: String = ""

    // Overview state
    var overview: SystemOverviewSnapshot?
    var lastUpdated: Date?
    var isRefreshing: Bool = false
    var isAutoRefreshEnabled: Bool = true
    var statusBannerMessage: String?
    var hasSavedCredentials: Bool = false

    private let rpcClient: RPCClient
    private let keychain: any CredentialsStoring
    private var hasBootstrapped = false

    init(
        rpcClient: RPCClient = RPCClient(),
        keychain: any CredentialsStoring = KeychainStore()
    ) {
        self.rpcClient = rpcClient
        self.keychain = keychain
        loadSavedCredentialsIntoForm()
    }

    func bootstrapIfNeeded() async {
        guard !hasBootstrapped else { return }
        hasBootstrapped = true

        if hasSavedCredentials, !password.isEmpty {
            await connectAndSave(persistToKeychain: false)
        } else {
            selectedTab = .settings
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
            connectionState = .error("请输入有效的路由器 IP 或域名。")
            return
        }
        do {
            try keychain.save(credentials)
            hasSavedCredentials = true
            statusBannerMessage = "凭据已安全保存至 macOS Keychain。"
        } catch {
            connectionState = .error(error.localizedDescription)
        }
    }

    func connectAndSave(persistToKeychain: Bool = true) async {
        let credentials = makeCredentials()
        guard credentials.rpcURL != nil else {
            connectionState = .error("请输入有效的路由器 IP 或域名。")
            return
        }
        guard !credentials.username.isEmpty, !credentials.password.isEmpty else {
            connectionState = .error("请输入用户名和密码。")
            return
        }

        statusBannerMessage = nil
        connectionState = .connecting

        do {
            _ = try await rpcClient.login(credentials: credentials)
            if persistToKeychain {
                try keychain.save(credentials)
                hasSavedCredentials = true
            }
            connectionState = .connected
            await refreshOverview()
            if selectedTab == .settings {
                selectedTab = .overview
            }
        } catch {
            connectionState = .error(error.localizedDescription)
        }
    }

    func disconnect() async {
        await rpcClient.disconnect()
        connectionState = .disconnected
        overview = nil
        lastUpdated = nil
        statusBannerMessage = "已断开与路由器的连接。"
    }

    func clearSavedCredentials() async {
        await disconnect()
        do {
            try keychain.delete()
            hasSavedCredentials = false
            password = ""
            statusBannerMessage = "已清除 Keychain 中保存的路由器凭据。"
        } catch {
            connectionState = .error(error.localizedDescription)
        }
    }

    func refreshOverview() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        do {
            async let infoTask = rpcClient.getSystemInfo()
            async let statusTask = rpcClient.getSystemStatus()
            async let loadTask: SystemLoadResponse? = try? await rpcClient.getSystemLoad()

            let info = try await infoTask
            let status = try await statusTask
            let load = await loadTask

            overview = SystemOverviewSnapshot(info: info, status: status, load: load)
            lastUpdated = Date()
            if !connectionState.isConnected {
                connectionState = .connected
            }
        } catch {
            connectionState = .error(error.localizedDescription)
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
