import Foundation
import Observation

struct OverviewTelemetrySample: Identifiable, Equatable, Sendable {
    let id: UUID
    let timestamp: Date
    let rxBytesPerSec: Int64
    let txBytesPerSec: Int64
    let cpuLoad1m: Double
    let memoryUsedRatio: Double

    init(
        id: UUID = UUID(),
        timestamp: Date,
        rxBytesPerSec: Int64,
        txBytesPerSec: Int64,
        cpuLoad1m: Double,
        memoryUsedRatio: Double
    ) {
        self.id = id
        self.timestamp = timestamp
        self.rxBytesPerSec = rxBytesPerSec
        self.txBytesPerSec = txBytesPerSec
        self.cpuLoad1m = cpuLoad1m
        self.memoryUsedRatio = memoryUsedRatio
    }

    static func == (lhs: OverviewTelemetrySample, rhs: OverviewTelemetrySample) -> Bool {
        lhs.timestamp == rhs.timestamp
            && lhs.rxBytesPerSec == rhs.rxBytesPerSec
            && lhs.txBytesPerSec == rhs.txBytesPerSec
            && lhs.cpuLoad1m == rhs.cpuLoad1m
            && lhs.memoryUsedRatio == rhs.memoryUsedRatio
    }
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
            case .wired: return String(localized: "有线")
            case .wifi5G: return "5 GHz"
            case .wifi2G: return "2.4 GHz"
            case .mlo: return "MLO"
            case .guestOrIoT: return String(localized: "访客 / IoT")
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
    var clients: [ClientInfo] = [] {
        didSet { cachedClientMetrics = Self.computeClientMetrics(from: clients) }
    }
    var clientsStatus: ClientsStatusResponse?
    var wifiConfig: WifiGetConfigResponse?
    var wifiStatus: WifiStatusResponse?
    var wifiMLOConfig: WifiMLOConfigResponse?
    var nasDisks: [NASDiskItem] = []
    var telemetryHistory: [OverviewTelemetrySample] = []

    var hasLoadedDashboard: Bool = false
    var isLoadingDashboard: Bool = false

    @ObservationIgnored private var portConfigs: [NetworkEthernetPortConfigItem] = []
    @ObservationIgnored private var loadGeneration: Int = 0
    @ObservationIgnored private var lastShouldFetchStorage: Bool = false
    @ObservationIgnored private var lastStorageModuleName: String = "nas-web"
    @ObservationIgnored private var cachedClientMetrics = ClientMetricsSnapshot.empty

    private struct ClientMetricsSnapshot {
        let visibleClients: [ClientInfo]
        let onlineClients: [ClientInfo]
        let offlineClientCount: Int
        let totalRxBytesPerSec: Int64
        let totalTxBytesPerSec: Int64
        let topActiveClients: [ClientInfo]
        let distributionBuckets: [OverviewClientBucket]
        let wifi2GCount: Int
        let wifi5GCount: Int
        let mloCount: Int
        let guestCount: Int

        static let empty = ClientMetricsSnapshot(
            visibleClients: [],
            onlineClients: [],
            offlineClientCount: 0,
            totalRxBytesPerSec: 0,
            totalTxBytesPerSec: 0,
            topActiveClients: [],
            distributionBuckets: [],
            wifi2GCount: 0,
            wifi5GCount: 0,
            mloCount: 0,
            guestCount: 0
        )
    }

    private static func computeClientMetrics(from clients: [ClientInfo]) -> ClientMetricsSnapshot {
        var visible: [ClientInfo] = []
        visible.reserveCapacity(clients.count)
        var online: [ClientInfo] = []
        var offlineCount = 0
        var totalRx: Int64 = 0
        var totalTx: Int64 = 0
        var wired = 0
        var wifi5G = 0
        var wifi2G = 0
        var mlo = 0
        var guestOrIoT = 0
        var mloBadgeCount = 0
        var guestBadgeCount = 0

        for client in clients where !client.isExcludedType {
            visible.append(client)
            if client.online {
                online.append(client)
                totalRx += client.effectiveRxBytesPerSec
                totalTx += client.effectiveTxBytesPerSec

                if client.type == 3 || client.type == 4 || client.type == 10 || client.type == 12 {
                    guestBadgeCount += 1
                }

                switch client.type {
                case 2:
                    wired += 1
                case 1:
                    if client.isMld {
                        mlo += 1
                        mloBadgeCount += 1
                    } else {
                        wifi5G += 1
                    }
                case 0:
                    if client.isMld {
                        mlo += 1
                        mloBadgeCount += 1
                    } else {
                        wifi2G += 1
                    }
                case 9, 11:
                    mlo += 1
                    mloBadgeCount += 1
                case 3, 4, 10, 12, 15, 16, 17, 18, 19:
                    guestOrIoT += 1
                default:
                    if client.linkDescriptor.isGuestOrIoT {
                        guestOrIoT += 1
                    } else {
                        wired += 1
                    }
                }
            } else {
                offlineCount += 1
            }
        }

        let topClients: [ClientInfo]
        if online.count <= 3 {
            topClients = online.sorted(by: isHigherActivityClient)
        } else {
            // Track top 3 in O(N) instead of sorting the full client list.
            var top: [ClientInfo] = []
            top.reserveCapacity(4)
            for client in online {
                var inserted = false
                for idx in top.indices {
                    if isHigherActivityClient(client, top[idx]) {
                        top.insert(client, at: idx)
                        inserted = true
                        break
                    }
                }
                if !inserted && top.count < 3 {
                    top.append(client)
                }
                if top.count > 3 {
                    top.removeLast()
                }
            }
            topClients = top
        }

        let ordered: [(OverviewClientBucket.Tone, Int)] = [
            (.wired, wired),
            (.wifi5G, wifi5G),
            (.wifi2G, wifi2G),
            (.mlo, mlo),
            (.guestOrIoT, guestOrIoT)
        ]
        let buckets = ordered.compactMap { tone, count in
            count > 0 ? OverviewClientBucket(tone: tone, count: count) : nil
        }

        return ClientMetricsSnapshot(
            visibleClients: visible,
            onlineClients: online,
            offlineClientCount: offlineCount,
            totalRxBytesPerSec: totalRx,
            totalTxBytesPerSec: totalTx,
            topActiveClients: topClients,
            distributionBuckets: buckets,
            wifi2GCount: wifi2G,
            wifi5GCount: wifi5G,
            mloCount: mloBadgeCount,
            guestCount: guestBadgeCount
        )
    }

    private static func isHigherActivityClient(_ lhs: ClientInfo, _ rhs: ClientInfo) -> Bool {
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
        lastShouldFetchStorage = shouldFetchStorage
        lastStorageModuleName = storageModuleName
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

        if let cableResp, cableStatus != cableResp {
            cableStatus = cableResp
        }
        if let portsCfgResp {
            portConfigs = portsCfgResp.ports
        }
        if let portsStResp {
            let merged = NetworkEthernetPortMerged.merge(
                configs: portConfigs,
                statuses: portsStResp.ports
            )
            if ethernetPorts != merged {
                ethernetPorts = merged
            }
        } else if !portConfigs.isEmpty && ethernetPorts.isEmpty {
            ethernetPorts = NetworkEthernetPortMerged.merge(configs: portConfigs, statuses: [])
        }
        if let clientsResp, clients != clientsResp.clients {
            clients = clientsResp.clients
        }
        if let cStatusResp, clientsStatus != cStatusResp {
            clientsStatus = cStatusResp
        }
        if let wCfgResp, wifiConfig != wCfgResp {
            wifiConfig = wCfgResp
        }
        if let wStResp, wifiStatus != wStResp {
            wifiStatus = wStResp
        }
        if let mloResp {
            if wifiMLOConfig != mloResp {
                wifiMLOConfig = mloResp
            }
        } else if !shouldFetchMLO && wifiMLOConfig != nil {
            wifiMLOConfig = nil
        }
        if let disksResp, nasDisks != disksResp.disk {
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
            if repeaterStatus != repResp {
                repeaterStatus = repResp
            }
        } else if !needsRepeater && repeaterStatus != nil {
            repeaterStatus = nil
        }
        if let tethResp {
            if tetheringStatus != tethResp {
                tetheringStatus = tethResp
            }
        } else if !needsTethering && tetheringStatus != nil {
            tetheringStatus = nil
        }

        recordTelemetrySample(overview: overview)
        if !hasLoadedDashboard {
            hasLoadedDashboard = true
        }
    }

    @ObservationIgnored private var isRefreshingLiveTelemetry: Bool = false

    func refreshLiveTelemetry(
        overview: SystemOverviewSnapshot?,
        systemInfo: SystemInfoResponse? = nil,
        storageModuleName: String? = nil
    ) async {
        guard !isLoadingDashboard, !isRefreshingLiveTelemetry else { return }
        isRefreshingLiveTelemetry = true
        defer { isRefreshingLiveTelemetry = false }
        let generation = loadGeneration
        let shouldFetchStorage = systemInfo.map { $0.supportsNAS || $0.supportsUSB } ?? lastShouldFetchStorage
        let resolvedStorageModule = storageModuleName ?? lastStorageModuleName

        async let clientsTask: ClientsListResponse? = try? rpcClient.call(module: "clients", method: "get_list")
        async let portsStatusTask: NetworkEthernetPortsStatusResponse? = try? rpcClient.call(module: "cable", method: "get_ports_status")
        async let portsConfigTask: NetworkEthernetPortsConfigResponse? = portConfigs.isEmpty
            ? (try? rpcClient.call(module: "cable", method: "get_ports_config"))
            : nil
        async let disksTask: NASDiskListResponse? = shouldFetchStorage
            ? (try? rpcClient.call(module: resolvedStorageModule, method: "get_disk_list"))
            : nil

        let (clientsResp, portsStResp, portsCfgResp, disksResp) = await (
            clientsTask,
            portsStatusTask,
            portsConfigTask,
            disksTask
        )
        guard generation == loadGeneration, !Task.isCancelled else { return }

        if let clientsResp, clients != clientsResp.clients {
            clients = clientsResp.clients
        }
        if let portsCfgResp {
            portConfigs = portsCfgResp.ports
        }
        if let portsStResp, !portConfigs.isEmpty {
            let merged = NetworkEthernetPortMerged.merge(configs: portConfigs, statuses: portsStResp.ports)
            if ethernetPorts != merged {
                ethernetPorts = merged
            }
        }
        if let disksResp, nasDisks != disksResp.disk {
            nasDisks = disksResp.disk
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
        lastShouldFetchStorage = false
        lastStorageModuleName = "nas-web"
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
        _ = clients
        return cachedClientMetrics.visibleClients
    }

    var onlineClients: [ClientInfo] {
        _ = clients
        return cachedClientMetrics.onlineClients
    }

    var offlineClientCount: Int {
        _ = clients
        return cachedClientMetrics.offlineClientCount
    }

    var totalRxBytesPerSec: Int64 {
        _ = clients
        return cachedClientMetrics.totalRxBytesPerSec
    }

    var totalTxBytesPerSec: Int64 {
        _ = clients
        return cachedClientMetrics.totalTxBytesPerSec
    }

    var topActiveClients: [ClientInfo] {
        _ = clients
        return cachedClientMetrics.topActiveClients
    }

    var clientDistributionBuckets: [OverviewClientBucket] {
        _ = clients
        return cachedClientMetrics.distributionBuckets
    }

    // MARK: - Derived Uplink Summary

    func uplinkSummary(overview: SystemOverviewSnapshot) -> OverviewUplinkSummary {
        // 1. Primary Ethernet WAN
        if let cable = cableStatus, cable.status == 1 || !(cable.ipv4?.ip ?? "").isEmpty {
            let isUp = cable.status == 1
            return OverviewUplinkSummary(
                isOnline: isUp || overview.isNetworkOnline,
                uplinkName: String(localized: "以太网 WAN"),
                statusText: isUp ? String(localized: "已连接") : String(localized: "正在连接"),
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
                uplinkName: String(localized: "以太网 WAN 2"),
                statusText: isUp ? String(localized: "已连接") : String(localized: "正在连接"),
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
            let title = rep.ssid.flatMap(nonEmpty).map { String(localized: "无线中继 · \($0)") } ?? String(localized: "无线中继")
            return OverviewUplinkSummary(
                isOnline: isUp || overview.isNetworkOnline,
                uplinkName: title,
                statusText: isUp ? String(localized: "已连接") : String(localized: "未就绪"),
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
                uplinkName: String(localized: "USB 网络共享"),
                statusText: isUp ? String(localized: "已连接") : String(localized: "未就绪"),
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
                uplinkName: active.interface?.uppercased() ?? String(localized: "上行接口"),
                statusText: active.online ? String(localized: "已连接") : String(localized: "仅链路连通"),
                protocolText: protocolDisplayName(cableStatus?.protocolType),
                ipv4Address: nil,
                ipv6Address: nil,
                gateway: nil,
                dnsServers: []
            )
        }

        return OverviewUplinkSummary(
            isOnline: false,
            uplinkName: String(localized: "无活跃上行"),
            statusText: String(localized: "未连接互联网"),
            protocolText: protocolDisplayName(cableStatus?.protocolType),
            ipv4Address: nil,
            ipv6Address: nil,
            gateway: nil,
            dnsServers: []
        )
    }

    // MARK: - Derived Wi-Fi Summaries

    func wifiBandSummaries(systemInfo: SystemInfoResponse?) -> [OverviewWifiBandSummary] {
        _ = clients
        let metrics = cachedClientMetrics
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
            let channelText = effectiveChannel.map { String(localized: "信道 \($0)") } ?? String(localized: "自动信道")
            let htmodeText = WifiValidation.htmodeTitle(band.htmode)
            let count: Int
            if band.normalizedBand == "2g" {
                count = metrics.wifi2GCount
            } else if band.normalizedBand == "5g" {
                count = metrics.wifi5GCount
            } else {
                count = 0
            }

            summaries.append(
                OverviewWifiBandSummary(
                    id: "band-\(band.normalizedBand)",
                    title: band.displayBandTitle,
                    enabled: main.enabled,
                    ssid: main.ssid.isEmpty ? String(localized: "未命名") : main.ssid,
                    channelText: channelText,
                    htmodeText: htmodeText,
                    encryptionText: WifiValidation.encryptionTitle(main.encryption),
                    stateText: main.enabled ? (st?.stateTitle ?? String(localized: "已开启")) : String(localized: "已关闭"),
                    clientCount: count
                )
            )
        }

        if systemInfo?.supportsMLO == true, let mlo = wifiMLOConfig?.res?.primaryIface {
            let mloCount = metrics.mloCount
            let bandsText = mlo.mloBand.isEmpty ? "2.4G+5G" : mlo.mloBand.map { $0.uppercased() }.joined(separator: "+")
            summaries.append(
                OverviewWifiBandSummary(
                    id: "mlo-\(mlo.name)",
                    title: "MLO",
                    enabled: mlo.mloEnable,
                    ssid: mlo.ssid.isEmpty ? String(localized: "MLO 网络") : mlo.ssid,
                    channelText: bandsText,
                    htmodeText: nil,
                    encryptionText: WifiValidation.encryptionTitle(mlo.encryption),
                    stateText: mlo.mloEnable ? String(localized: "已开启") : String(localized: "已关闭"),
                    clientCount: mloCount
                )
            )
        }

        // Guest Wi-Fi summary if any band has an enabled guest network
        let guestIfaces = bands.compactMap(\.guestIface)
        if let activeGuest = guestIfaces.first(where: \.enabled) ?? guestIfaces.first {
            let guestCount = metrics.guestCount
            let anyGuestEnabled = guestIfaces.contains(where: \.enabled)
            summaries.append(
                OverviewWifiBandSummary(
                    id: "guest",
                    title: String(localized: "访客"),
                    enabled: anyGuestEnabled,
                    ssid: activeGuest.ssid.isEmpty ? String(localized: "访客网络") : activeGuest.ssid,
                    channelText: String(localized: "隔离网络"),
                    htmodeText: nil,
                    encryptionText: WifiValidation.encryptionTitle(activeGuest.encryption),
                    stateText: anyGuestEnabled ? String(localized: "已开启") : String(localized: "已关闭"),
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

        if visibleDestinations.contains(.vpnDashboard) {
            let activeVPNs = overview.vpnClientStatuses.filter { ($0.status ?? 0) == 1 || $0.enabled }
            let connectedVPN = overview.vpnClientStatuses.first { ($0.status ?? 0) == 1 }
            let statusText: String
            let isActive: Bool
            if let connectedVPN {
                statusText = connectedVPN.name ?? String(localized: "已连接")
                isActive = true
            } else if !activeVPNs.isEmpty {
                statusText = String(localized: "连接中")
                isActive = false
            } else {
                statusText = String(localized: "未连接")
                isActive = false
            }
            tiles.append(OverviewServiceTile(
                id: "vpn-client",
                title: String(localized: "VPN 客户端"),
                statusText: statusText,
                isActive: isActive,
                isWarning: !isActive && !activeVPNs.isEmpty,
                systemImage: "network.badge.shield.half.filled",
                destination: .vpnDashboard
            ))
        }

        if visibleDestinations.contains(.wireGuardServer) {
            let running = overview.serviceStatus(named: "wg_server") == 1 || overview.serviceStatus(named: "wireguard_server") == 1
            tiles.append(OverviewServiceTile(
                id: "wg-server",
                title: String(localized: "WG 服务器"),
                statusText: running ? String(localized: "运行中") : String(localized: "已停用"),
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
                statusText: running ? String(localized: "运行中") : String(localized: "已停用"),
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
                title: String(localized: "Tor 匿名网络"),
                statusText: running ? String(localized: "运行中") : String(localized: "已停用"),
                isActive: running,
                isWarning: false,
                systemImage: "eye.slash",
                destination: .tor
            ))
        }

        if visibleDestinations.contains(.natAcceleration) && (systemInfo?.hardwareFeature?.hwnat ?? true) {
            tiles.append(OverviewServiceTile(
                id: "netnat",
                title: String(localized: "网络加速"),
                statusText: overview.netnatEnabled ? String(localized: "已开启") : String(localized: "已关闭"),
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
                statusText: overview.ipv6Enabled ? String(localized: "已启用") : String(localized: "已关闭"),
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
                text = String(localized: "SQM 运行中")
                active = true
            } else if overview.qosEnabled {
                text = String(localized: "QoS 运行中")
                active = true
            } else {
                text = String(localized: "未启用")
                active = false
            }
            tiles.append(OverviewServiceTile(
                id: "qos-sqm",
                title: String(localized: "流控 / SQM"),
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
            let text = active ? String(localized: "防护中") : (overview.dpiActivated ? String(localized: "待开启") : String(localized: "未激活"))
            tiles.append(OverviewServiceTile(
                id: "protection",
                title: String(localized: "家长与内容防护"),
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
        case "static": return String(localized: "静态 IP")
        default: return raw.uppercased()
        }
    }
}
