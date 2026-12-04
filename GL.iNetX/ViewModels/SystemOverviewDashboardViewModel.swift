import Foundation
import Observation

struct OverviewTelemetrySample: Identifiable, Equatable, Sendable {
    var id: Date { timestamp }
    let timestamp: Date
    let rxBytesPerSec: Int64
    let txBytesPerSec: Int64
    let cpuLoad1m: Double
    let memoryUsedRatio: Double
}

struct OverviewClientBucket: Identifiable, Equatable, Sendable {
    enum Tone: Equatable, Sendable {
        case wired
        case wifi5G
        case wifi2G
        case mlo
        case guestOrIoT

        var label: String {
            switch self {
            case .wired: return "有线"
            case .wifi5G: return "5 GHz"
            case .wifi2G: return "2.4 GHz"
            case .mlo: return "MLO"
            case .guestOrIoT: return "访客 / IoT"
            }
        }
    }

    let tone: Tone
    let count: Int

    var id: String { tone.label }
    var label: String { tone.label }
}

struct OverviewUplinkSummary: Equatable, Sendable {
    let isOnline: Bool
    let uplinkName: String
    let statusText: String
    let protocolText: String?
    let ipv4Address: String?
    let ipv6Address: String?
    let gateway: String?
    let dnsServers: [String]
}

struct OverviewWifiBandSummary: Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    let enabled: Bool
    let ssid: String
    let channelText: String
    let htmodeText: String?
    let encryptionText: String?
    let stateText: String
    let clientCount: Int
}

struct OverviewServiceTile: Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    let statusText: String
    let isActive: Bool
    let isWarning: Bool
    let systemImage: String
    let destination: SidebarDestination
}

@MainActor
@Observable
final class SystemOverviewDashboardViewModel {
    static let maxTelemetryHistoryCount = 36

    let rpcClient: RPCClient

    var cableStatus: CableStatusResponse?
    var repeaterStatus: RepeaterStatusResponse?
    var tetheringStatus: TetheringStatusResponse?
    var ethernetPorts: [NetworkEthernetPortMerged] = []
    var clients: [ClientInfo] = []
    var clientsStatus: ClientsStatusResponse?
    var wifiConfig: WifiGetConfigResponse?
    var wifiStatus: WifiStatusResponse?
    var wifiMLOConfig: WifiMLOConfigResponse?
    var nasDisks: [NASDiskItem] = []
    var telemetryHistory: [OverviewTelemetrySample] = []

    var hasLoadedDashboard: Bool = false
    var isLoadingDashboard: Bool = false

    private var portConfigs: [NetworkEthernetPortConfigItem] = []
    private var loadGeneration: Int = 0

    init(rpcClient: RPCClient) {
        self.rpcClient = rpcClient
    }

    // MARK: - Loading & Telemetry Refresh

    func loadFullDashboard(
        overview: SystemOverviewSnapshot?,
        systemInfo: SystemInfoResponse?,
        storageModuleName: String
    ) async {
        loadGeneration &+= 1
        let generation = loadGeneration
        isLoadingDashboard = true
        defer {
            if generation == loadGeneration {
                isLoadingDashboard = false
            }
        }

        let shouldFetchMLO = systemInfo?.supportsMLO == true
        let shouldFetchStorage = (systemInfo?.supportsNAS ?? true) || (systemInfo?.supportsUSB ?? false)
        let activeInterfaces = Set((overview?.networkInterfaces ?? []).filter(\.up).compactMap { $0.interface?.lowercased() })

        async let cableTask: CableStatusResponse? = try? rpcClient.call(module: "cable", method: "get_status")
        async let portsConfigTask: NetworkEthernetPortsConfigResponse? = try? rpcClient.call(module: "cable", method: "get_ports_config")
        async let portsStatusTask: NetworkEthernetPortsStatusResponse? = try? rpcClient.call(module: "cable", method: "get_ports_status")
        async let clientsListTask: ClientsListResponse? = try? rpcClient.call(module: "clients", method: "get_list")
        async let clientsStatusTask: ClientsStatusResponse? = try? rpcClient.call(module: "clients", method: "get_status")
        async let wifiCfgTask: WifiGetConfigResponse? = try? rpcClient.call(module: "wifi", method: "get_config")
        async let wifiStTask: WifiStatusResponse? = try? rpcClient.call(module: "wifi", method: "get_status")
        async let mloTask: WifiMLOConfigResponse? = shouldFetchMLO
            ? (try? rpcClient.call(module: "wifi", method: "get_mlo_config"))
            : nil
        async let disksTask: NASDiskListResponse? = shouldFetchStorage
            ? (try? rpcClient.call(module: storageModuleName, method: "get_disk_list"))
            : nil

        let (
            cableResp,
            portsCfgResp,
            portsStResp,
            clientsResp,
            cStatusResp,
            wCfgResp,
            wStResp,
            mloResp,
            disksResp
        ) = await (
            cableTask,
            portsConfigTask,
            portsStatusTask,
            clientsListTask,
            clientsStatusTask,
            wifiCfgTask,
            wifiStTask,
            mloTask,
            disksTask
        )

        guard generation == loadGeneration, !Task.isCancelled else { return }

        if let cableResp {
            cableStatus = cableResp
        }
        if let portsCfgResp {
            portConfigs = portsCfgResp.ports
        }
        if let portsStResp {
            ethernetPorts = NetworkEthernetPortMerged.merge(
                configs: portConfigs,
                statuses: portsStResp.ports
            )
        } else if !portConfigs.isEmpty && ethernetPorts.isEmpty {
            ethernetPorts = NetworkEthernetPortMerged.merge(configs: portConfigs, statuses: [])
        }
        if let clientsResp {
            clients = clientsResp.clients
        }
        if let cStatusResp {
            clientsStatus = cStatusResp
        }
        if let wCfgResp {
            wifiConfig = wCfgResp
        }
        if let wStResp {
            wifiStatus = wStResp
        }
        if let mloResp {
            wifiMLOConfig = mloResp
        } else if !shouldFetchMLO {
            wifiMLOConfig = nil
        }
        if let disksResp {
            nasDisks = disksResp.disk
        }

        // Fetch repeater / tethering status only when active or cable WAN is not primary
        let needsRepeater = activeInterfaces.contains("wwan")
            || activeInterfaces.contains("repeater")
            || (cableResp?.status != 1 && cableResp?.secondwan?.status != 1)
        let needsTethering = activeInterfaces.contains("tethering")
            || activeInterfaces.contains("usbwan")
            || activeInterfaces.contains("rndis")

        async let repeaterTask: RepeaterStatusResponse? = needsRepeater
            ? (try? rpcClient.call(module: "repeater", method: "get_status"))
            : nil
        async let tetheringTask: TetheringStatusResponse? = needsTethering
            ? (try? rpcClient.call(module: "tethering", method: "get_status"))
            : nil

        let (repResp, tethResp) = await (repeaterTask, tetheringTask)
        guard generation == loadGeneration, !Task.isCancelled else { return }

        if let repResp {
            repeaterStatus = repResp
        } else if !needsRepeater {
            repeaterStatus = nil
        }
        if let tethResp {
            tetheringStatus = tethResp
        } else if !needsTethering {
            tetheringStatus = nil
        }

        recordTelemetrySample(overview: overview)
        hasLoadedDashboard = true
    }

    func refreshLiveTelemetry(overview: SystemOverviewSnapshot?) async {
        let generation = loadGeneration

        async let clientsTask: ClientsListResponse? = try? rpcClient.call(module: "clients", method: "get_list")
        async let portsStatusTask: NetworkEthernetPortsStatusResponse? = try? rpcClient.call(module: "cable", method: "get_ports_status")
        async let portsConfigTask: NetworkEthernetPortsConfigResponse? = portConfigs.isEmpty
            ? (try? rpcClient.call(module: "cable", method: "get_ports_config"))
            : nil

        let (clientsResp, portsStResp, portsCfgResp) = await (clientsTask, portsStatusTask, portsConfigTask)
        guard generation == loadGeneration, !Task.isCancelled else { return }

        if let clientsResp {
            clients = clientsResp.clients
        }
        if let portsCfgResp {
            portConfigs = portsCfgResp.ports
        }
        if let portsStResp, !portConfigs.isEmpty {
            ethernetPorts = NetworkEthernetPortMerged.merge(configs: portConfigs, statuses: portsStResp.ports)
        }

        recordTelemetrySample(overview: overview)
    }

    func reset() {
        loadGeneration &+= 1
        cableStatus = nil
        repeaterStatus = nil
        tetheringStatus = nil
        portConfigs = []
        ethernetPorts = []
        clients = []
        clientsStatus = nil
        wifiConfig = nil
        wifiStatus = nil
        wifiMLOConfig = nil
        nasDisks = []
        telemetryHistory = []
        hasLoadedDashboard = false
        isLoadingDashboard = false
    }

    private func recordTelemetrySample(overview: SystemOverviewSnapshot?) {
        let sample = OverviewTelemetrySample(
            timestamp: Date(),
            rxBytesPerSec: totalRxBytesPerSec,
            txBytesPerSec: totalTxBytesPerSec,
            cpuLoad1m: overview?.loadAverage.first ?? 0,
            memoryUsedRatio: overview?.memoryUsedRatio ?? 0
        )
        telemetryHistory.append(sample)
        if telemetryHistory.count > Self.maxTelemetryHistoryCount {
            telemetryHistory.removeFirst(telemetryHistory.count - Self.maxTelemetryHistoryCount)
        }
    }

    // MARK: - Derived Client & Throughput Metrics

    var visibleClients: [ClientInfo] {
        clients.filter { !$0.isExcludedType }
    }

    var onlineClients: [ClientInfo] {
        visibleClients.filter(\.online)
    }

    var offlineClientCount: Int {
        visibleClients.filter { !$0.online }.count
    }

    var totalRxBytesPerSec: Int64 {
        onlineClients.reduce(0) { $0 + $1.effectiveRxBytesPerSec }
    }

    var totalTxBytesPerSec: Int64 {
        onlineClients.reduce(0) { $0 + $1.effectiveTxBytesPerSec }
    }

    var topActiveClients: [ClientInfo] {
        let sorted = onlineClients.sorted { lhs, rhs in
            let lRate = lhs.effectiveRxBytesPerSec + lhs.effectiveTxBytesPerSec
            let rRate = rhs.effectiveRxBytesPerSec + rhs.effectiveTxBytesPerSec
            if lRate != rRate {
                return lRate > rRate
            }
            let lTotal = lhs.totalRx.value + lhs.totalTx.value
            let rTotal = rhs.totalRx.value + rhs.totalTx.value
            if lTotal != rTotal {
                return lTotal > rTotal
            }
            return lhs.onlineTime > rhs.onlineTime
        }
        return Array(sorted.prefix(3))
    }

    var clientDistributionBuckets: [OverviewClientBucket] {
        var wired = 0
        var wifi5G = 0
        var wifi2G = 0
        var mlo = 0
        var guestOrIoT = 0

        for client in onlineClients {
            switch client.type {
            case 2:
                wired += 1
            case 1:
                if client.isMld { mlo += 1 } else { wifi5G += 1 }
            case 0:
                if client.isMld { mlo += 1 } else { wifi2G += 1 }
            case 9, 11:
                mlo += 1
            case 3, 4, 10, 12, 15, 16, 17, 18, 19:
                guestOrIoT += 1
            default:
                if client.linkDescriptor.isGuestOrIoT {
                    guestOrIoT += 1
                } else {
                    wired += 1
                }
            }
        }

        let ordered: [(OverviewClientBucket.Tone, Int)] = [
            (.wired, wired),
            (.wifi5G, wifi5G),
            (.wifi2G, wifi2G),
            (.mlo, mlo),
            (.guestOrIoT, guestOrIoT)
        ]
        return ordered.compactMap { tone, count in
            count > 0 ? OverviewClientBucket(tone: tone, count: count) : nil
        }
    }

    // MARK: - Derived Uplink Summary

    func uplinkSummary(overview: SystemOverviewSnapshot) -> OverviewUplinkSummary {
        // 1. Primary Ethernet WAN
        if let cable = cableStatus, cable.status == 1 || !(cable.ipv4?.ip ?? "").isEmpty {
            let isUp = cable.status == 1
            return OverviewUplinkSummary(
                isOnline: isUp || overview.isNetworkOnline,
                uplinkName: "以太网 WAN",
                statusText: isUp ? "已连接" : "正在连接",
                protocolText: protocolDisplayName(cable.protocolType),
                ipv4Address: nonEmpty(cable.ipv4?.ip),
                ipv6Address: nonEmpty(cable.ipv6?.first?.ip),
                gateway: nonEmpty(cable.ipv4?.gateway),
                dnsServers: (cable.ipv4?.dns ?? []).filter { !$0.isEmpty }
            )
        }

        // 2. Second WAN
        if let second = cableStatus?.secondwan, second.status == 1 || !(second.ipv4?.ip ?? "").isEmpty {
            let isUp = second.status == 1
            return OverviewUplinkSummary(
                isOnline: isUp || overview.isNetworkOnline,
                uplinkName: "以太网 WAN 2",
                statusText: isUp ? "已连接" : "正在连接",
                protocolText: protocolDisplayName(second.protocolType),
                ipv4Address: nonEmpty(second.ipv4?.ip),
                ipv6Address: nonEmpty(second.ipv6?.first?.ip),
                gateway: nonEmpty(second.ipv4?.gateway),
                dnsServers: (second.ipv4?.dns ?? []).filter { !$0.isEmpty }
            )
        }

        // 3. Wireless Repeater
        if let rep = repeaterStatus, rep.state == 1 || !(rep.ipv4?.ip ?? "").isEmpty {
            let isUp = rep.state == 1
            let title = rep.ssid.flatMap(nonEmpty).map { "无线中继 · \($0)" } ?? "无线中继"
            return OverviewUplinkSummary(
                isOnline: isUp || overview.isNetworkOnline,
                uplinkName: title,
                statusText: isUp ? "已连接" : "未就绪",
                protocolText: rep.band.map { $0.uppercased() },
                ipv4Address: nonEmpty(rep.ipv4?.ip),
                ipv6Address: nonEmpty(rep.ipv6Entries.first?.ip),
                gateway: nonEmpty(rep.ipv4?.gateway),
                dnsServers: (rep.ipv4?.dns ?? []).filter { !$0.isEmpty }
            )
        }

        // 4. USB Tethering
        if let teth = tetheringStatus, teth.status == 1 || !(teth.ipv4?.ip ?? "").isEmpty {
            let isUp = teth.status == 1
            return OverviewUplinkSummary(
                isOnline: isUp || overview.isNetworkOnline,
                uplinkName: "USB 网络共享",
                statusText: isUp ? "已连接" : "未就绪",
                protocolText: "Tethering",
                ipv4Address: nonEmpty(teth.ipv4?.ip),
                ipv6Address: nonEmpty(teth.ipv6?.ip),
                gateway: nonEmpty(teth.ipv4?.gateway),
                dnsServers: (teth.ipv4?.dns ?? []).filter { !$0.isEmpty }
            )
        }

        // 5. Fallback to system.get_status network interfaces
        let activeIfaces = overview.networkInterfaces.filter { $0.up || $0.online }
        if let active = activeIfaces.first {
            return OverviewUplinkSummary(
                isOnline: overview.isNetworkOnline,
                uplinkName: active.interface?.uppercased() ?? "上行接口",
                statusText: active.online ? "已连接" : "仅链路连通",
                protocolText: protocolDisplayName(cableStatus?.protocolType),
                ipv4Address: nil,
                ipv6Address: nil,
                gateway: nil,
                dnsServers: []
            )
        }

        return OverviewUplinkSummary(
            isOnline: false,
            uplinkName: "无活跃上行",
            statusText: "未连接互联网",
            protocolText: protocolDisplayName(cableStatus?.protocolType),
            ipv4Address: nil,
            ipv6Address: nil,
            gateway: nil,
            dnsServers: []
        )
    }

    // MARK: - Derived Wi-Fi Summaries

    func wifiBandSummaries(systemInfo: SystemInfoResponse?) -> [OverviewWifiBandSummary] {
        var summaries: [OverviewWifiBandSummary] = []

        let bands = (wifiConfig?.res ?? [])
            .filter(\.isSupportedMT3600BEBand)
            .sorted { $0.bandSortRank < $1.bandSortRank }
        let statusItems = wifiStatus?.filteredItems() ?? []
        let statusByBand = Dictionary(
            statusItems.compactMap { item -> (String, WifiStatusItem)? in
                guard let band = item.normalizedBand else { return nil }
                return (band, item)
            },
            uniquingKeysWith: { first, _ in first }
        )

        for band in bands {
            guard let main = band.mainIface else { continue }
            let st = statusByBand[band.normalizedBand]
            let effectiveChannel = st?.channel ?? (band.channel == 0 ? nil : band.channel)
            let channelText = effectiveChannel.map { "信道 \($0)" } ?? "自动信道"
            let htmodeText = WifiValidation.htmodeTitle(band.htmode)
            let count = onlineClients.filter { client in
                if band.normalizedBand == "2g" {
                    return client.type == 0 && !client.isMld
                } else if band.normalizedBand == "5g" {
                    return client.type == 1 && !client.isMld
                }
                return false
            }.count

            summaries.append(
                OverviewWifiBandSummary(
                    id: "band-\(band.normalizedBand)",
                    title: band.displayBandTitle,
                    enabled: main.enabled,
                    ssid: main.ssid.isEmpty ? "未命名" : main.ssid,
                    channelText: channelText,
                    htmodeText: htmodeText,
                    encryptionText: WifiValidation.encryptionTitle(main.encryption),
                    stateText: main.enabled ? (st?.stateTitle ?? "已开启") : "已关闭",
                    clientCount: count
                )
            )
        }

        if systemInfo?.supportsMLO == true, let mlo = wifiMLOConfig?.res?.primaryIface {
            let mloCount = onlineClients.filter { $0.isMld || $0.type == 9 }.count
            let bandsText = mlo.mloBand.isEmpty ? "2.4G+5G" : mlo.mloBand.map { $0.uppercased() }.joined(separator: "+")
            summaries.append(
                OverviewWifiBandSummary(
                    id: "mlo-\(mlo.name)",
                    title: "MLO",
                    enabled: mlo.mloEnable,
                    ssid: mlo.ssid.isEmpty ? "MLO 网络" : mlo.ssid,
                    channelText: bandsText,
                    htmodeText: nil,
                    encryptionText: WifiValidation.encryptionTitle(mlo.encryption),
                    stateText: mlo.mloEnable ? "已开启" : "已关闭",
                    clientCount: mloCount
                )
            )
        }

        // Guest Wi-Fi summary if any band has an enabled guest network
        let guestIfaces = bands.compactMap(\.guestIface)
        if let activeGuest = guestIfaces.first(where: \.enabled) ?? guestIfaces.first {
            let guestCount = onlineClients.filter { [3, 4, 10, 12].contains($0.type) }.count
            summaries.append(
                OverviewWifiBandSummary(
                    id: "guest",
                    title: "访客",
                    enabled: guestIfaces.contains(where: \.enabled),
                    ssid: activeGuest.ssid.isEmpty ? "访客网络" : activeGuest.ssid,
                    channelText: "隔离网络",
                    htmodeText: nil,
                    encryptionText: WifiValidation.encryptionTitle(activeGuest.encryption),
                    stateText: guestIfaces.contains(where: \.enabled) ? "已开启" : "已关闭",
                    clientCount: guestCount
                )
            )
        }

        return summaries
    }

    // MARK: - Derived Service Matrix

    func serviceTiles(
        overview: SystemOverviewSnapshot,
        systemInfo: SystemInfoResponse?,
        visibleDestinations: Set<SidebarDestination>
    ) -> [OverviewServiceTile] {
        var tiles: [OverviewServiceTile] = []

        if visibleDestinations.contains(.vpnClient) {
            let activeVPNs = overview.vpnClientStatuses.filter { ($0.status ?? 0) == 1 || $0.enabled }
            let connectedVPN = overview.vpnClientStatuses.first { ($0.status ?? 0) == 1 }
            let statusText: String
            let isActive: Bool
            if let connectedVPN {
                statusText = connectedVPN.name ?? "已连接"
                isActive = true
            } else if !activeVPNs.isEmpty {
                statusText = "连接中"
                isActive = false
            } else {
                statusText = "未连接"
                isActive = false
            }
            tiles.append(OverviewServiceTile(
                id: "vpn-client",
                title: "VPN 客户端",
                statusText: statusText,
                isActive: isActive,
                isWarning: !isActive && !activeVPNs.isEmpty,
                systemImage: "network.badge.shield.half.filled",
                destination: .vpnClient
            ))
        }

        if visibleDestinations.contains(.wireGuardServer) {
            let running = overview.serviceStatus(named: "wg_server") == 1 || overview.serviceStatus(named: "wireguard_server") == 1
            tiles.append(OverviewServiceTile(
                id: "wg-server",
                title: "WG 服务器",
                statusText: running ? "运行中" : "已停用",
                isActive: running,
                isWarning: false,
                systemImage: "lock.laptopcomputer",
                destination: .wireGuardServer
            ))
        }

        if visibleDestinations.contains(.adGuardHome) {
            let running = overview.serviceStatus(named: "adguard") == 1
            tiles.append(OverviewServiceTile(
                id: "adguard",
                title: "AdGuard Home",
                statusText: running ? "运行中" : "已停用",
                isActive: running,
                isWarning: false,
                systemImage: "checkmark.shield",
                destination: .adGuardHome
            ))
        }

        if visibleDestinations.contains(.tor) {
            let running = overview.serviceStatus(named: "tor") == 1
            tiles.append(OverviewServiceTile(
                id: "tor",
                title: "Tor 匿名网络",
                statusText: running ? "运行中" : "已停用",
                isActive: running,
                isWarning: false,
                systemImage: "eye.slash",
                destination: .tor
            ))
        }

        if visibleDestinations.contains(.natAcceleration) && (systemInfo?.hardwareFeature?.hwnat ?? true) {
            tiles.append(OverviewServiceTile(
                id: "netnat",
                title: "网络加速",
                statusText: overview.netnatEnabled ? "已开启" : "已关闭",
                isActive: overview.netnatEnabled,
                isWarning: false,
                systemImage: "bolt.horizontal",
                destination: .natAcceleration
            ))
        }

        if visibleDestinations.contains(.ipv6) {
            tiles.append(OverviewServiceTile(
                id: "ipv6",
                title: "IPv6",
                statusText: overview.ipv6Enabled ? "已启用" : "已关闭",
                isActive: overview.ipv6Enabled,
                isWarning: false,
                systemImage: "6.circle",
                destination: .ipv6
            ))
        }

        if visibleDestinations.contains(.sqm) || visibleDestinations.contains(.qos) {
            let text: String
            let active: Bool
            if overview.sqmEnabled {
                text = "SQM 运行中"
                active = true
            } else if overview.qosEnabled {
                text = "QoS 运行中"
                active = true
            } else {
                text = "未启用"
                active = false
            }
            tiles.append(OverviewServiceTile(
                id: "qos-sqm",
                title: "流控 / SQM",
                statusText: text,
                isActive: active,
                isWarning: false,
                systemImage: "waveform.path.ecg",
                destination: overview.qosEnabled && !overview.sqmEnabled ? .qos : .sqm
            ))
        }

        if visibleDestinations.contains(.contentProtection) || visibleDestinations.contains(.parentalControl) {
            let parentalRunning = overview.serviceStatus(named: "parental_control") == 1
            let active = overview.contentProtectionEnabled || parentalRunning
            let text = active ? "防护中" : (overview.dpiActivated ? "待开启" : "未激活")
            tiles.append(OverviewServiceTile(
                id: "protection",
                title: "家长与内容防护",
                statusText: text,
                isActive: active,
                isWarning: false,
                systemImage: "hand.raised.fill",
                destination: visibleDestinations.contains(.parentalControl) ? .parentalControl : .contentProtection
            ))
        }

        return tiles
    }

    // MARK: - Helpers

    private func nonEmpty(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }

    private func protocolDisplayName(_ raw: String?) -> String? {
        guard let raw = nonEmpty(raw) else { return nil }
        switch raw.lowercased() {
        case "dhcp": return "DHCP"
        case "pppoe": return "PPPoE"
        case "static": return "静态 IP"
        default: return raw.uppercased()
        }
    }
}
