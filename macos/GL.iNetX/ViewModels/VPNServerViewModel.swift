import Foundation
import Observation

@MainActor
@Observable
final class VPNServerViewModel {
    struct TimingConfiguration: Sendable {
        var serverPollInterval: Duration
        var torPollInterval: Duration

        static let production = TimingConfiguration(
            serverPollInterval: .seconds(10),
            torPollInterval: .seconds(5)
        )
    }

    let rpcClient: RPCClient
    let toastManager: ToastManager
    private let timing: TimingConfiguration

    // MARK: - F3.3A WireGuard Server (`wg-server.*`)

    var wgConfig: WGServerConfig = WGServerConfig()
    var wgStatus: WGServerStatusResponse = WGServerStatusResponse()
    var wgPeers: [WGServerPeerItem] = []
    var wgSetting: WGServerSetting = WGServerSetting()
    var wgRoutes: VPNServerRouteListResponse = VPNServerRouteListResponse()
    var wgGeneratedPeerConfig: WGServerGeneratedPeerConfig?
    var wgGeneratedPeerName: String = ""

    var isLoadingWGServer: Bool = false
    var isRefreshingWGServer: Bool = false
    var hasLoadedWGServer: Bool = false
    var wgServerErrorMessage: String?
    var isSavingWGServer: Bool = false
    var isTogglingWGServer: Bool = false

    // MARK: - F3.3B OpenVPN Server (`ovpn-server.*`)

    var ovpnConfig: OVPNServerConfig = OVPNServerConfig()
    var ovpnStatus: OVPNServerStatusResponse = OVPNServerStatusResponse()
    var ovpnUsers: [OVPNServerUserItem] = []
    var ovpnSetting: OVPNServerSetting = OVPNServerSetting()
    var ovpnRoutes: VPNServerRouteListResponse = VPNServerRouteListResponse()
    var exportedOVPNData: Data?

    var isLoadingOVPNServer: Bool = false
    var isRefreshingOVPNServer: Bool = false
    var hasLoadedOVPNServer: Bool = false
    var ovpnServerErrorMessage: String?
    var isSavingOVPNServer: Bool = false
    var isTogglingOVPNServer: Bool = false
    var isGeneratingCert: Bool = false
    var isExportingOVPN: Bool = false

    // MARK: - Shared Server Helpers

    var availableAddresses: VPNAvailableAddressListResponse = VPNAvailableAddressListResponse()
    var connectivityCheckResult: VPNServerConnectivityCheckResponse?
    var isCheckingConnectivity: Bool = false
    var serverLogText: String = ""
    var isLoadingServerLog: Bool = false

    // MARK: - F3.3C Tor (`tor.*`)

    var torConfig: TorConfig = TorConfig()
    var torStatus: TorStatusPayload?

    var isLoadingTor: Bool = false
    var isRefreshingTor: Bool = false
    var hasLoadedTor: Bool = false
    var torErrorMessage: String?
    var isSavingTor: Bool = false

    // MARK: - Generations & Polling

    @ObservationIgnored private var wgServerLoadGeneration: Int = 0
    @ObservationIgnored private var ovpnServerLoadGeneration: Int = 0
    @ObservationIgnored private var torLoadGeneration: Int = 0

    @ObservationIgnored private let wgServerPollBox = PollingTaskBox()
    @ObservationIgnored private let ovpnServerPollBox = PollingTaskBox()
    @ObservationIgnored private let torPollBox = PollingTaskBox()

    init(
        rpcClient: RPCClient,
        toastManager: ToastManager,
        timing: TimingConfiguration = .production
    ) {
        self.rpcClient = rpcClient
        self.toastManager = toastManager
        self.timing = timing
    }

    deinit {
        wgServerPollBox.cancel()
        ovpnServerPollBox.cancel()
        torPollBox.cancel()
    }

    func stopAllPolling() {
        stopWGServerPolling()
        stopOVPNServerPolling()
        stopTorPolling()
    }

    // MARK: - F3.3A WireGuard Server Actions

    func loadWGServerData(isBackgroundRefresh: Bool = false) async {
        wgServerLoadGeneration &+= 1
        let loadGen = wgServerLoadGeneration

        if isBackgroundRefresh {
            isRefreshingWGServer = true
        } else {
            if !hasLoadedWGServer {
                isLoadingWGServer = true
            }
            wgServerErrorMessage = nil
        }

        defer {
            if wgServerLoadGeneration == loadGen {
                isLoadingWGServer = false
                isRefreshingWGServer = false
            }
        }

        do {
            async let cfgTask: WGServerConfig = rpcClient.call(module: "wg-server", method: "get_config")
            async let statusTask: WGServerStatusResponse = rpcClient.call(module: "wg-server", method: "get_status")
            async let peersTask: WGServerPeerListResponse = rpcClient.call(module: "wg-server", method: "get_peer_list")
            async let settingTask: WGServerSetting = rpcClient.call(module: "wg-server", method: "get_setting")
            async let routeTask: VPNServerRouteListResponse = rpcClient.call(module: "wg-server", method: "get_route_list")

            let cfg = try await cfgTask
            let status = try? await statusTask
            let peers = try? await peersTask
            let setting = try? await settingTask
            let routes = try? await routeTask

            guard !Task.isCancelled, wgServerLoadGeneration == loadGen else { return }

            self.wgConfig = cfg
            if let status {
                self.wgStatus = status
            }
            if let peers {
                self.wgPeers = peers.peers.sorted { (!$0.deprecated && $1.deprecated) || ($0.deprecated == $1.deprecated && $0.peerID < $1.peerID) }
            }
            if let setting {
                self.wgSetting = setting
            }
            if let routes {
                self.wgRoutes = routes
            }

            if let addrs: VPNAvailableAddressListResponse = try? await rpcClient.call(
                module: "network",
                method: "get_available_address_list"
            ) {
                guard !Task.isCancelled, wgServerLoadGeneration == loadGen else { return }
                self.availableAddresses = addrs
            }

            self.hasLoadedWGServer = true
            self.wgServerErrorMessage = nil
        } catch {
            guard !VPNErrorHelper.isCancellationError(error), wgServerLoadGeneration == loadGen else { return }
            let message = VPNErrorHelper.mapMessage(error)
            self.wgServerErrorMessage = message
            if isBackgroundRefresh || hasLoadedWGServer {
                toastManager.showError("加载 WireGuard 服务器失败：\(message)")
            }
        }
    }

    func startWGServerPolling() {
        let interval = timing.serverPollInterval
        let generation = wgServerPollBox.nextGeneration()
        let task = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                guard !Task.isCancelled, let self, self.wgServerPollBox.isCurrent(generation) else { return }
                if let status: WGServerStatusResponse = try? await self.rpcClient.call(
                    module: "wg-server",
                    method: "get_status"
                ) {
                    guard !Task.isCancelled, self.wgServerPollBox.isCurrent(generation) else { return }
                    if self.wgStatus != status {
                        self.wgStatus = status
                    }
                }
            }
        }
        wgServerPollBox.setTask(task)
    }

    func stopWGServerPolling() {
        wgServerPollBox.cancel()
    }

    @discardableResult
    func generateWGServerKey() async -> Bool {
        isSavingWGServer = true
        defer { isSavingWGServer = false }

        do {
            try await rpcClient.callVoid(module: "wg-server", method: "generate_key")
            toastManager.showSuccess("已初始化 WireGuard 服务器密钥")
            await loadWGServerData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("初始化服务器密钥失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    func generateWGServerPublicKey(privateKey: String) async -> String? {
        let trimmed = privateKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard VPNValidation.isValidBase64Key(trimmed) else {
            toastManager.showError("请输入有效的 44 位 Base64 私钥。")
            return nil
        }
        do {
            let resp: WGServerGeneratePublicKeyResponse = try await rpcClient.call(
                module: "wg-server",
                method: "generate_publickey",
                params: WGServerGeneratePublicKeyParams(privateKey: trimmed)
            )
            return resp.publicKey
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("推导公钥失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return nil
        }
    }

    @discardableResult
    func saveWGServerConfig(
        addressV4: String,
        addressV6: String,
        port: Int,
        privateKey: String,
        obfuscationEnabled: Bool,
        amnezia: String,
        supportsObfuscation: Bool
    ) async -> Bool {
        let trimmedV4 = addressV4.trimmingCharacters(in: .whitespacesAndNewlines)
        guard VPNValidation.isValidIPv4CIDR(trimmedV4) else {
            toastManager.showError("IPv4 地址段格式无效（示例：10.0.0.1/24）。")
            return false
        }
        if let slash = trimmedV4.split(separator: "/").last, let prefix = Int(slash), prefix >= 31 {
            toastManager.showError("IPv4 子网掩码前缀必须小于 /31。")
            return false
        }
        let trimmedV6 = addressV6.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedV6.isEmpty {
            guard VPNValidation.isValidIPv6CIDR(trimmedV6),
                  trimmedV6.lowercased().hasPrefix("fd"),
                  trimmedV6.hasSuffix("/64")
            else {
                toastManager.showError("IPv6 地址段必须是 fd00–fdff 开头的 /64 网段（或留空）。")
                return false
            }
        }
        guard VPNValidation.isValidPort(port) else {
            toastManager.showError("端口必须介于 1...65535。")
            return false
        }
        let trimmedKey = privateKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard VPNValidation.isValidBase64Key(trimmedKey) else {
            toastManager.showError("服务器私钥格式无效（错误码 20001024）。")
            return false
        }
        if supportsObfuscation && obfuscationEnabled, let err = VPNValidation.validateAmnezia(amnezia) {
            toastManager.showError(err)
            return false
        }

        isSavingWGServer = true
        defer { isSavingWGServer = false }

        let params = WGServerSetConfigParams(
            addressV4: trimmedV4,
            addressV6: trimmedV6,
            port: port,
            privateKey: trimmedKey,
            obfuscation: (supportsObfuscation && obfuscationEnabled) ? 1 : 0,
            amnezia: (supportsObfuscation && obfuscationEnabled && !amnezia.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                ? amnezia.trimmingCharacters(in: .whitespacesAndNewlines)
                : nil
        )

        do {
            try await rpcClient.callVoid(module: "wg-server", method: "set_config", params: params)
            toastManager.showSuccess("WireGuard 服务器配置已保存")
            await loadWGServerData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError(VPNErrorHelper.mapMessage(error))
            }
            return false
        }
    }

    @discardableResult
    func startWGServer() async -> Bool {
        isTogglingWGServer = true
        defer { isTogglingWGServer = false }

        do {
            try await rpcClient.callVoid(module: "wg-server", method: "start")
            toastManager.showSuccess("WireGuard 服务器已启动")
            await loadWGServerData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("启动 WireGuard 服务器失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    @discardableResult
    func stopWGServer() async -> Bool {
        isTogglingWGServer = true
        defer { isTogglingWGServer = false }

        do {
            try await rpcClient.callVoid(module: "wg-server", method: "stop")
            toastManager.showSuccess("WireGuard 服务器已停止")
            await loadWGServerData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("停止 WireGuard 服务器失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    @discardableResult
    func addOrUpdateWGServerPeer(
        peerID: Int?,
        name: String,
        currentName: String? = nil,
        allowedIPs: String,
        dns: String,
        presharedKeyEnable: Bool,
        presharedKey: String,
        persistentKeepalive: Int?,
        mtu: Int?
    ) async -> Bool {
        let existingNames = wgPeers.map(\.name)
        if let err = VPNValidation.validateConfigName(name, existingNames: existingNames, currentName: currentName) {
            toastManager.showError(err)
            return false
        }
        if let ka = persistentKeepalive, !(1...65535).contains(ka) {
            toastManager.showError("PersistentKeepalive 必须介于 1...65535。")
            return false
        }
        if let err = VPNValidation.validateMTU(mtu, allowZero: false, min: 68, max: 65535) {
            toastManager.showError(err)
            return false
        }

        isSavingWGServer = true
        defer { isSavingWGServer = false }

        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedAllowed = allowedIPs.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDNS = dns.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPSK = presharedKey.trimmingCharacters(in: .whitespacesAndNewlines)

        do {
            if let peerID {
                let params = WGServerSetPeerParams(
                    peerID: peerID,
                    name: trimmedName,
                    allowedIPs: trimmedAllowed.isEmpty ? nil : trimmedAllowed,
                    dns: trimmedDNS.isEmpty ? nil : trimmedDNS,
                    presharedKeyEnable: presharedKeyEnable,
                    presharedKey: presharedKeyEnable && !trimmedPSK.isEmpty ? trimmedPSK : nil,
                    persistentKeepalive: persistentKeepalive,
                    mtu: mtu,
                    deprecated: nil
                )
                try await rpcClient.callVoid(module: "wg-server", method: "set_peer", params: params)
                toastManager.showSuccess("客户端节点“\(trimmedName)”已更新")
                await loadWGServerData(isBackgroundRefresh: true)
                _ = await generateWGServerPeerConfig(peerID: peerID, peerName: trimmedName)
            } else {
                let params = WGServerAddPeerParams(
                    name: trimmedName,
                    allowedIPs: trimmedAllowed.isEmpty ? nil : trimmedAllowed,
                    dns: trimmedDNS.isEmpty ? nil : trimmedDNS,
                    presharedKeyEnable: presharedKeyEnable,
                    presharedKey: presharedKeyEnable && !trimmedPSK.isEmpty ? trimmedPSK : nil,
                    persistentKeepalive: persistentKeepalive,
                    mtu: mtu
                )
                let addResp: WGServerAddPeerResponse = try await rpcClient.call(
                    module: "wg-server",
                    method: "add_peer",
                    params: params
                )
                toastManager.showSuccess("已添加客户端节点“\(trimmedName)”")
                await loadWGServerData(isBackgroundRefresh: true)
                if let newID = addResp.peerID {
                    _ = await generateWGServerPeerConfig(peerID: newID, peerName: trimmedName)
                }
            }
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("保存客户端节点失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    @discardableResult
    func removeWGServerPeer(peerID: Int?, removeAll: Bool = false) async -> Bool {
        isSavingWGServer = true
        defer { isSavingWGServer = false }

        do {
            try await rpcClient.callVoid(
                module: "wg-server",
                method: "remove_peer",
                params: WGServerRemovePeerParams(peerID: removeAll ? nil : peerID, all: removeAll ? true : nil)
            )
            toastManager.showSuccess(removeAll ? "已删除全部客户端节点" : "已删除客户端节点")
            await loadWGServerData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("删除客户端节点失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    @discardableResult
    func generateWGServerPeerConfig(peerID: Int, peerName: String) async -> WGServerGeneratedPeerConfig? {
        do {
            let generated: WGServerGeneratedPeerConfig = try await rpcClient.call(
                module: "wg-server",
                method: "generate_peer",
                params: WGServerPeerIDParams(peerID: peerID)
            )
            self.wgGeneratedPeerConfig = generated
            self.wgGeneratedPeerName = peerName
            return generated
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("生成客户端配置文件失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return nil
        }
    }

    @discardableResult
    func saveWGServerSetting(mtu: Int, localAccess: Bool, masq: Bool, clientToClient: Bool) async -> Bool {
        if let err = VPNValidation.validateMTU(mtu, allowZero: true, min: 68, max: 65535) {
            toastManager.showError(err)
            return false
        }

        isSavingWGServer = true
        defer { isSavingWGServer = false }

        do {
            try await rpcClient.callVoid(
                module: "wg-server",
                method: "set_setting",
                params: WGServerSetting(mtu: mtu, localAccess: localAccess, masq: masq, clientToClient: clientToClient),
                timeoutInterval: 30
            )
            toastManager.showSuccess("WireGuard 服务器高级选项已保存")
            await loadWGServerData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("保存服务器选项失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    @discardableResult
    func saveWGServerRoute(_ params: VPNServerSaveRouteParams) async -> Bool {
        guard validateRouteParams(params) else { return false }

        isSavingWGServer = true
        defer { isSavingWGServer = false }

        do {
            try await rpcClient.callVoid(
                module: "wg-server",
                method: params.ruleID == nil ? "add_route" : "set_route",
                params: params
            )
            toastManager.showSuccess("静态路由规则已保存")
            await loadWGServerData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("保存路由规则失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    @discardableResult
    func removeWGServerRoute(ruleID: Int, routeFlag: Int) async -> Bool {
        isSavingWGServer = true
        defer { isSavingWGServer = false }

        do {
            try await rpcClient.callVoid(
                module: "wg-server",
                method: "remove_route",
                params: VPNServerRemoveRouteParams(ruleID: ruleID, routeFlag: routeFlag)
            )
            toastManager.showSuccess("静态路由规则已删除")
            await loadWGServerData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("删除路由规则失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    // MARK: - F3.3B OpenVPN Server Actions

    func loadOVPNServerData(isBackgroundRefresh: Bool = false) async {
        ovpnServerLoadGeneration &+= 1
        let loadGen = ovpnServerLoadGeneration

        if isBackgroundRefresh {
            isRefreshingOVPNServer = true
        } else {
            if !hasLoadedOVPNServer {
                isLoadingOVPNServer = true
            }
            ovpnServerErrorMessage = nil
        }

        defer {
            if ovpnServerLoadGeneration == loadGen {
                isLoadingOVPNServer = false
                isRefreshingOVPNServer = false
            }
        }

        do {
            async let cfgTask: OVPNServerConfig = rpcClient.call(module: "ovpn-server", method: "get_config")
            async let statusTask: OVPNServerStatusResponse = rpcClient.call(module: "ovpn-server", method: "get_status")
            async let usersTask: OVPNServerUserListResponse = rpcClient.call(module: "ovpn-server", method: "get_user_list")
            async let settingTask: OVPNServerSetting = rpcClient.call(module: "ovpn-server", method: "get_setting")
            async let routeTask: VPNServerRouteListResponse = rpcClient.call(module: "ovpn-server", method: "get_route_list")

            let cfg = try await cfgTask
            let status = try? await statusTask
            let users = try? await usersTask
            let setting = try? await settingTask
            let routes = try? await routeTask

            guard !Task.isCancelled, ovpnServerLoadGeneration == loadGen else { return }

            self.ovpnConfig = cfg
            if let status {
                self.ovpnStatus = status
            }
            if let users {
                self.ovpnUsers = users.userList
            }
            if let setting {
                self.ovpnSetting = setting
            }
            if let routes {
                self.ovpnRoutes = routes
            }

            if let addrs: VPNAvailableAddressListResponse = try? await rpcClient.call(
                module: "network",
                method: "get_available_address_list"
            ) {
                guard !Task.isCancelled, ovpnServerLoadGeneration == loadGen else { return }
                self.availableAddresses = addrs
            }

            self.hasLoadedOVPNServer = true
            self.ovpnServerErrorMessage = nil
        } catch {
            guard !VPNErrorHelper.isCancellationError(error), ovpnServerLoadGeneration == loadGen else { return }
            let message = VPNErrorHelper.mapMessage(error)
            self.ovpnServerErrorMessage = message
            if isBackgroundRefresh || hasLoadedOVPNServer {
                toastManager.showError("加载 OpenVPN 服务器失败：\(message)")
            }
        }
    }

    func startOVPNServerPolling() {
        let interval = timing.serverPollInterval
        let generation = ovpnServerPollBox.nextGeneration()
        let task = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                guard !Task.isCancelled, let self, self.ovpnServerPollBox.isCurrent(generation) else { return }
                if let status: OVPNServerStatusResponse = try? await self.rpcClient.call(
                    module: "ovpn-server",
                    method: "get_status"
                ) {
                    guard !Task.isCancelled, self.ovpnServerPollBox.isCurrent(generation) else { return }
                    if self.ovpnStatus != status {
                        self.ovpnStatus = status
                    }
                }
            }
        }
        ovpnServerPollBox.setTask(task)
    }

    func stopOVPNServerPolling() {
        ovpnServerPollBox.cancel()
    }

    @discardableResult
    func generateOVPNServerCertificate(caPEM: String? = nil, dhPEM: String? = nil) async -> Bool {
        isGeneratingCert = true
        defer { isGeneratingCert = false }

        let trimmedCA = caPEM?.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDH = dhPEM?.trimmingCharacters(in: .whitespacesAndNewlines)

        do {
            try await rpcClient.callVoid(
                module: "ovpn-server",
                method: "generate_certificate",
                params: OVPNServerGenerateCertParams(
                    ca: trimmedCA?.isEmpty == false ? trimmedCA : nil,
                    dh: trimmedDH?.isEmpty == false ? trimmedDH : nil
                ),
                timeoutInterval: 180
            )
            toastManager.showSuccess("OpenVPN 服务器证书已生成")
            await loadOVPNServerData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("生成 OpenVPN 证书失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    @discardableResult
    func saveOVPNServerConfig(
        mode: String,
        proto: String,
        port: Int,
        subnetV4CIDR: String,
        subnetV6: String,
        tapAddress: String,
        tapMask: String,
        tapStart: String,
        tapEnd: String,
        clientAuth: Int,
        auth: String,
        cipher: String,
        lzo: Bool,
        hmac: Bool,
        ta: String,
        ca: String,
        cert: String,
        key: String,
        dh: String,
        clientToClient: Bool,
        verb: String
    ) async -> Bool {
        guard VPNValidation.isValidPort(port) else {
            toastManager.showError("端口必须介于 1...65535。")
            return false
        }

        var resolvedSubnetV4: String?
        var resolvedMask: String?
        var resolvedSubnetV6: String?
        var resolvedTapAddress: String?
        var resolvedTapMask: String?
        var resolvedStart: String?
        var resolvedEnd: String?

        if mode == "tap" {
            let trimmedTapAddr = tapAddress.trimmingCharacters(in: .whitespacesAndNewlines)
            let trimmedTapMask = tapMask.trimmingCharacters(in: .whitespacesAndNewlines)
            let trimmedStart = tapStart.trimmingCharacters(in: .whitespacesAndNewlines)
            let trimmedEnd = tapEnd.trimmingCharacters(in: .whitespacesAndNewlines)
            guard VPNValidation.isValidIPv4(trimmedTapAddr),
                  VPNValidation.netmaskToCIDRPrefix(trimmedTapMask) != nil,
                  VPNValidation.isValidIPv4(trimmedStart),
                  VPNValidation.isValidIPv4(trimmedEnd)
            else {
                toastManager.showError("TAP 模式下的地址、子网掩码和 DHCP 起始/结束 IP 格式无效。")
                return false
            }
            resolvedTapAddress = trimmedTapAddr
            resolvedTapMask = trimmedTapMask
            resolvedStart = trimmedStart
            resolvedEnd = trimmedEnd
        } else {
            let parts = subnetV4CIDR.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: "/")
            guard parts.count == 2,
                  VPNValidation.isValidIPv4(String(parts[0])),
                  let prefix = Int(parts[1]),
                  let maskStr = VPNValidation.cidrPrefixToNetmask(prefix)
            else {
                toastManager.showError("IPv4 子网 CIDR 格式无效（示例：10.8.0.0/24）。")
                return false
            }
            resolvedSubnetV4 = String(parts[0])
            resolvedMask = maskStr
            let v6 = subnetV6.trimmingCharacters(in: .whitespacesAndNewlines)
            if !v6.isEmpty {
                resolvedSubnetV6 = v6.contains("/") ? v6 : "\(v6)/64"
            } else {
                resolvedSubnetV6 = ""
            }
        }

        isSavingOVPNServer = true
        defer { isSavingOVPNServer = false }

        let params = OVPNServerSetConfigParams(
            mode: mode,
            proto: proto,
            port: port,
            subnetV4: resolvedSubnetV4,
            mask: resolvedMask,
            subnetV6: resolvedSubnetV6,
            tapAddress: resolvedTapAddress,
            tapMask: resolvedTapMask,
            start: resolvedStart,
            end: resolvedEnd,
            clientAuth: clientAuth,
            auth: auth,
            cipher: cipher,
            lzo: lzo,
            hmac: hmac,
            ta: ta.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : ta.trimmingCharacters(in: .whitespacesAndNewlines),
            ca: ca.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : ca.trimmingCharacters(in: .whitespacesAndNewlines),
            cert: cert.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : cert.trimmingCharacters(in: .whitespacesAndNewlines),
            key: key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : key.trimmingCharacters(in: .whitespacesAndNewlines),
            dh: dh.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : dh.trimmingCharacters(in: .whitespacesAndNewlines),
            clientToClient: clientToClient,
            verb: verb
        )

        do {
            try await rpcClient.callVoid(
                module: "ovpn-server",
                method: "set_config",
                params: params,
                timeoutInterval: 300
            )
            toastManager.showSuccess("OpenVPN 服务器配置已应用")
            await loadOVPNServerData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("保存 OpenVPN 服务器配置失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    func exportAndDownloadOVPNConfig(addresses: [String]) async -> Data? {
        let filtered = addresses.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        guard !filtered.isEmpty else {
            toastManager.showError("请至少选择或输入一个导出服务器地址。")
            return nil
        }

        isExportingOVPN = true
        defer { isExportingOVPN = false }

        do {
            try await rpcClient.callVoid(
                module: "ovpn-server",
                method: "export_config",
                params: OVPNServerExportConfigParams(address: filtered)
            )
            let data = try await rpcClient.download(
                remotePath: "/etc/openvpn/ovpn/client.ovpn",
                filename: "client.ovpn",
                deleteAfter: false
            )
            self.exportedOVPNData = data
            toastManager.showSuccess("OpenVPN 客户端配置已导出，可保存为 client.ovpn")
            return data
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("导出 .ovpn 配置失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return nil
        }
    }

    @discardableResult
    func addOVPNServerUser(username: String, password: String) async -> Bool {
        let user = username.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !user.isEmpty, !password.isEmpty else {
            toastManager.showError("用户名和密码不能为空。")
            return false
        }
        if ovpnUsers.contains(where: { $0.username == user }) {
            toastManager.showError("用户“\(user)”已存在。")
            return false
        }

        isSavingOVPNServer = true
        defer { isSavingOVPNServer = false }

        do {
            try await rpcClient.callVoid(
                module: "ovpn-server",
                method: "add_user",
                params: OVPNServerUserItem(username: user, password: password)
            )
            toastManager.showSuccess("已添加 OpenVPN 用户“\(user)”")
            await loadOVPNServerData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("添加用户失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    @discardableResult
    func removeOVPNServerUser(user: OVPNServerUserItem?, removeAll: Bool = false) async -> Bool {
        isSavingOVPNServer = true
        defer { isSavingOVPNServer = false }

        do {
            try await rpcClient.callVoid(
                module: "ovpn-server",
                method: "remove_user",
                params: OVPNServerRemoveUserParams(
                    username: removeAll ? nil : user?.username,
                    password: removeAll ? nil : user?.password,
                    all: removeAll ? true : nil
                )
            )
            toastManager.showSuccess(removeAll ? "已删除全部 OpenVPN 用户" : "已删除 OpenVPN 用户")
            await loadOVPNServerData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("删除用户失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    @discardableResult
    func startOVPNServer() async -> Bool {
        isTogglingOVPNServer = true
        defer { isTogglingOVPNServer = false }

        do {
            try await rpcClient.callVoid(module: "ovpn-server", method: "start")
            toastManager.showSuccess("OpenVPN 服务器已启动")
            await loadOVPNServerData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("启动 OpenVPN 服务器失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    @discardableResult
    func stopOVPNServer() async -> Bool {
        isTogglingOVPNServer = true
        defer { isTogglingOVPNServer = false }

        do {
            try await rpcClient.callVoid(module: "ovpn-server", method: "stop")
            toastManager.showSuccess("OpenVPN 服务器已停止")
            await loadOVPNServerData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("停止 OpenVPN 服务器失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    @discardableResult
    func saveOVPNServerSetting(mtu: Int, localAccess: Bool, masq: Bool) async -> Bool {
        if let err = VPNValidation.validateMTU(mtu, allowZero: true, min: 576, max: 65000) {
            toastManager.showError(err)
            return false
        }

        isSavingOVPNServer = true
        defer { isSavingOVPNServer = false }

        do {
            try await rpcClient.callVoid(
                module: "ovpn-server",
                method: "set_setting",
                params: OVPNServerSetting(mtu: mtu, localAccess: localAccess, masq: masq),
                timeoutInterval: 30
            )
            toastManager.showSuccess("OpenVPN 服务器高级选项已保存")
            await loadOVPNServerData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("保存服务器选项失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    @discardableResult
    func saveOVPNServerRoute(_ params: VPNServerSaveRouteParams) async -> Bool {
        guard validateRouteParams(params) else { return false }

        isSavingOVPNServer = true
        defer { isSavingOVPNServer = false }

        do {
            try await rpcClient.callVoid(
                module: "ovpn-server",
                method: params.ruleID == nil ? "add_route" : "set_route",
                params: params
            )
            toastManager.showSuccess("静态路由规则已保存")
            await loadOVPNServerData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("保存路由规则失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    @discardableResult
    func removeOVPNServerRoute(ruleID: Int, routeFlag: Int) async -> Bool {
        isSavingOVPNServer = true
        defer { isSavingOVPNServer = false }

        do {
            try await rpcClient.callVoid(
                module: "ovpn-server",
                method: "remove_route",
                params: VPNServerRemoveRouteParams(ruleID: ruleID, routeFlag: routeFlag)
            )
            toastManager.showSuccess("静态路由规则已删除")
            await loadOVPNServerData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("删除路由规则失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }

    // MARK: - Shared Server Helpers

    private func validateRouteParams(_ params: VPNServerSaveRouteParams) -> Bool {
        if params.metric < 0 {
            toastManager.showError("Metric 不能为负数。")
            return false
        }
        if let err = VPNValidation.validateMTU(params.mtu, allowZero: true, min: 68, max: 65535) {
            toastManager.showError(err)
            return false
        }
        if params.dest.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            toastManager.showError("目标网段不能为空。")
            return false
        }
        return true
    }

    func checkServerConnectivity(interfaceName: String) async {
        isCheckingConnectivity = true
        defer { isCheckingConnectivity = false }

        do {
            let res: VPNServerConnectivityCheckResponse = try await rpcClient.call(
                module: "srv_conn_check",
                method: "server_connectivity_check",
                params: VPNServerConnectivityCheckParams(interfaceName: interfaceName),
                timeoutInterval: 20
            )
            self.connectivityCheckResult = res
            toastManager.showInfo(res.summaryText)
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("连通性检测失败：\(VPNErrorHelper.mapMessage(error))")
            }
        }
    }

    func fetchServerLog(module: String, lines: Int = 20) async {
        isLoadingServerLog = true
        defer { isLoadingServerLog = false }

        do {
            let resp: VPNLogReadResponse = try await rpcClient.call(
                module: "logread",
                method: "get_system_log",
                params: VPNLogReadParams(module: module, lines: lines)
            )
            self.serverLogText = resp.log
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("读取服务器日志失败：\(VPNErrorHelper.mapMessage(error))")
            }
        }
    }

    // MARK: - F3.3C Tor (`tor.*`)

    func loadTorData(isBackgroundRefresh: Bool = false) async {
        torLoadGeneration &+= 1
        let loadGen = torLoadGeneration

        if isBackgroundRefresh {
            isRefreshingTor = true
        } else {
            if !hasLoadedTor {
                isLoadingTor = true
            }
            torErrorMessage = nil
        }

        defer {
            if torLoadGeneration == loadGen {
                isLoadingTor = false
                isRefreshingTor = false
            }
        }

        do {
            async let cfgTask: TorConfig = rpcClient.call(module: "tor", method: "get_config")
            async let statusTask: EmptyArrayOrObject<TorStatusPayload> = rpcClient.call(
                module: "tor",
                method: "get_status"
            )

            let cfg = try await cfgTask
            let statusWrapper = try? await statusTask
            guard !Task.isCancelled, torLoadGeneration == loadGen else { return }

            self.torConfig = cfg
            self.torStatus = statusWrapper?.value
            self.hasLoadedTor = true
            self.torErrorMessage = nil
        } catch {
            guard !VPNErrorHelper.isCancellationError(error), torLoadGeneration == loadGen else { return }
            let message = VPNErrorHelper.mapMessage(error)
            self.torErrorMessage = message
            if isBackgroundRefresh || hasLoadedTor {
                toastManager.showError("加载 Tor 配置失败：\(message)")
            }
        }
    }

    func startTorPolling() {
        let interval = timing.torPollInterval
        let generation = torPollBox.nextGeneration()
        let task = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                guard !Task.isCancelled, let self, self.torPollBox.isCurrent(generation) else { return }
                if let resp: EmptyArrayOrObject<TorStatusPayload> = try? await self.rpcClient.call(
                    module: "tor",
                    method: "get_status"
                ) {
                    guard !Task.isCancelled, self.torPollBox.isCurrent(generation) else { return }
                    if self.torStatus != resp.value {
                        self.torStatus = resp.value
                    }
                }
            }
        }
        torPollBox.setTask(task)
    }

    func stopTorPolling() {
        torPollBox.cancel()
    }

    @discardableResult
    func saveTorConfig(enable: Bool, manual: Bool, countries: [String]) async -> Bool {
        if enable && manual && countries.isEmpty {
            toastManager.showError("手动选择出口节点时，请至少选择一个国家/地区。")
            return false
        }

        isSavingTor = true
        defer { isSavingTor = false }

        do {
            let params = TorSetConfigParams(
                enable: enable,
                manual: manual,
                countries: manual ? countries : nil
            )
            try await rpcClient.callVoid(
                module: "tor",
                method: "set_config",
                params: params,
                timeoutInterval: 30
            )
            toastManager.showSuccess(enable ? "Tor 设置已应用" : "Tor 已关闭")
            await loadTorData(isBackgroundRefresh: true)
            return true
        } catch {
            if !VPNErrorHelper.isCancellationError(error) {
                toastManager.showError("保存 Tor 设置失败：\(VPNErrorHelper.mapMessage(error))")
            }
            return false
        }
    }
}
