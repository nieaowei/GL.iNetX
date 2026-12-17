import Foundation

// MARK: - F2.8 DPI Base Service & App Catalog (`dpi.*`)

enum DPIServiceType: String, CaseIterable, Identifiable, Sendable {
    case flowStatistics = "flow-statistics"
    case contentProtection = "content-protection"
    case qos = "qos"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .flowStatistics: return L10n.Common.appTrafficStatistics
        case .contentProtection: return L10n.Common.contentFiltering
        case .qos: return "QoS"
        }
    }
}

struct DPIEnableBaseServiceParams: Encodable, Equatable, Sendable {
    let enable: Bool
    let service: String
}

struct DPIEnableBaseServiceResponse: Decodable, Equatable, Sendable {
    let status: ClientsFlexibleInt

    init(status: ClientsFlexibleInt = ClientsFlexibleInt(0)) {
        self.status = status
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        status = (try? c.decode(ClientsFlexibleInt.self, forKey: .status)) ?? ClientsFlexibleInt(0)
    }

    private enum CodingKeys: String, CodingKey {
        case status
    }
}

struct DPIStatsResponse: Decodable, Equatable, Sendable {
    let qos: FlexibleInt64
    let contentProtectionAll: FlexibleInt64
    let trafficDay: FlexibleInt64
    let contentProtectionDay: FlexibleInt64

    enum CodingKeys: String, CodingKey {
        case qos
        case contentProtectionAll = "content_protection_all"
        case trafficDay = "traffic_day"
        case contentProtectionDay = "content_protection_day"
    }

    init(
        qos: FlexibleInt64 = 0,
        contentProtectionAll: FlexibleInt64 = 0,
        trafficDay: FlexibleInt64 = 0,
        contentProtectionDay: FlexibleInt64 = 0
    ) {
        self.qos = qos
        self.contentProtectionAll = contentProtectionAll
        self.trafficDay = trafficDay
        self.contentProtectionDay = contentProtectionDay
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        qos = c.decodeLossyFlexibleInt64(forKey: .qos, default: 0)
        contentProtectionAll = c.decodeLossyFlexibleInt64(forKey: .contentProtectionAll, default: 0)
        trafficDay = c.decodeLossyFlexibleInt64(forKey: .trafficDay, default: 0)
        contentProtectionDay = c.decodeLossyFlexibleInt64(forKey: .contentProtectionDay, default: 0)
    }
}

struct DPIAppItem: Codable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { name }

    let name: String
    let label: String
    let icon: String?

    init(name: String, label: String? = nil, icon: String? = nil) {
        self.name = name
        self.label = label ?? name
        self.icon = icon
    }

    init(from decoder: Decoder) throws {
        if let single = try? decoder.singleValueContainer(),
           let str = try? single.decode(String.self) {
            self.name = str
            self.label = str
            self.icon = nil
            return
        }
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let decodedName = (try? c.decode(String.self, forKey: .name)) ?? ""
        self.name = decodedName
        let decodedLabel = try? c.decodeIfPresent(String.self, forKey: .label)
        self.label = (decodedLabel?.isEmpty == false ? decodedLabel : nil) ?? decodedName
        self.icon = try? c.decodeIfPresent(String.self, forKey: .icon)
    }

    private enum CodingKeys: String, CodingKey {
        case name, label, icon
    }
}

struct DPIAppCategory: Decodable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { categoryName }

    let categoryName: String
    let apps: [DPIAppItem]

    enum CodingKeys: String, CodingKey {
        case categoryName = "category_name"
        case apps
    }

    init(categoryName: String, apps: [DPIAppItem] = []) {
        self.categoryName = categoryName
        self.apps = apps
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        categoryName = (try? c.decode(String.self, forKey: .categoryName)) ?? ""
        apps = (try? c.decodeIfPresent([DPIAppItem].self, forKey: .apps)) ?? []
    }

    var isStandaloneCategory: Bool {
        apps.isEmpty
    }

    var displayTitle: String {
        Self.localizedTitle(for: categoryName)
    }

    static func localizedTitle(for key: String) -> String {
        switch key.lowercased() {
        case "adult", "sexual_content": return L10n.Clients.Flow.adultContent
        case "gambling": return L10n.Clients.Flow.gambling
        case "malware", "malicious_content": return L10n.Clients.Flow.malwarePhishing
        case "education": return L10n.Clients.Flow.education
        case "meeting": return L10n.Clients.Flow.onlineMeetings
        case "work": return L10n.Common.officeCollaboration
        case "webpage": return L10n.Common.webBrowsing
        case "game": return L10n.Common.gamingEntertainment
        case "social_entertainment": return L10n.Common.socialMedia
        case "shopping": return L10n.Common.onlineShopping
        case "advertisement": return L10n.Common.adTracking
        case "other": return L10n.Common.otherApps
        default: return key
        }
    }
}

// MARK: - F2.8 Flow Statistics (`flow_statistics.*`)

enum FlowTimeframe: String, CaseIterable, Identifiable, Codable, Sendable {
    case hour
    case day
    case week

    var id: String { rawValue }

    var title: String {
        switch self {
        case .hour: return L10n.Clients.Flow.last1Hour
        case .day: return L10n.Common.last24Hours
        case .week: return L10n.Clients.Flow.last7Days
        }
    }
}

struct FlowStatisticsRuleResponse: Decodable, Equatable, Sendable {
    let enable: Bool
    let type: String
    let time: String

    init(enable: Bool = false, type: String = "app", time: String = "day") {
        self.enable = enable
        self.type = type
        self.time = time
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enable = c.decodeFlexibleBoolValue(forKey: .enable, default: false)
        type = (try? c.decodeIfPresent(String.self, forKey: .type)) ?? "app"
        time = (try? c.decodeIfPresent(String.self, forKey: .time)) ?? "day"
    }

    private enum CodingKeys: String, CodingKey {
        case enable, type, time
    }

    var timeframe: FlowTimeframe {
        FlowTimeframe(rawValue: time.lowercased()) ?? .day
    }
}

struct FlowStatisticsSearchParams: Encodable, Equatable, Sendable {
    let searchClient: String?

    enum CodingKeys: String, CodingKey {
        case searchClient = "search_client"
    }
}

struct FlowStatisticsSetRuleParams: Encodable, Equatable, Sendable {
    let enable: Bool
    let time: String
    let type: String
}

struct FlowTopAppsParams: Encodable, Equatable, Sendable {
    let top: String
    let searchClient: String?

    enum CodingKeys: String, CodingKey {
        case top
        case searchClient = "search_client"
    }
}

struct FlowAppDetailParams: Encodable, Equatable, Sendable {
    let applicationID: ClientsFlexibleID
    let applicationName: String
    let searchClient: String?

    enum CodingKeys: String, CodingKey {
        case applicationID = "application_id"
        case applicationName = "application_name"
        case searchClient = "search_client"
    }
}

struct FlowTimeSeriesPoint: Decodable, Equatable, Hashable, Identifiable, Sendable {
    var id: Int64 { startTime.value }

    let startTime: FlexibleInt64
    let endTime: FlexibleInt64?
    let total: FlexibleInt64
    let download: FlexibleInt64?
    let upload: FlexibleInt64?

    enum CodingKeys: String, CodingKey {
        case startTime = "start_time"
        case endTime = "end_time"
        case total
        case download
        case upload
    }

    init(
        startTime: FlexibleInt64,
        endTime: FlexibleInt64? = nil,
        total: FlexibleInt64 = 0,
        download: FlexibleInt64? = nil,
        upload: FlexibleInt64? = nil
    ) {
        self.startTime = startTime
        self.endTime = endTime
        self.total = total
        self.download = download
        self.upload = upload
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        startTime = c.decodeLossyFlexibleInt64(forKey: .startTime, default: 0)
        endTime = c.decodeLossyOptionalFlexibleInt64(forKey: .endTime)
        total = c.decodeLossyFlexibleInt64(forKey: .total, default: 0)
        download = c.decodeLossyOptionalFlexibleInt64(forKey: .download)
        upload = c.decodeLossyOptionalFlexibleInt64(forKey: .upload)
    }
}

struct FlowClientTrafficItem: Decodable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { mac.isEmpty ? hostname : mac }

    let mac: String
    let hostname: String
    let download: FlexibleInt64
    let upload: FlexibleInt64
    let total: FlexibleInt64
    let lastActiveTime: Int64?

    enum CodingKeys: String, CodingKey {
        case mac
        case macAddress = "mac_address"
        case hostname
        case name
        case deviceName = "device_name"
        case download
        case totalDownload = "total_download"
        case upload
        case totalUpload = "total_upload"
        case total
        case lastActiveTime = "last_active_time"
    }

    init(
        mac: String = "",
        hostname: String = "",
        download: FlexibleInt64 = 0,
        upload: FlexibleInt64 = 0,
        total: FlexibleInt64? = nil,
        lastActiveTime: Int64? = nil
    ) {
        self.mac = mac
        self.hostname = hostname
        self.download = download
        self.upload = upload
        self.total = total ?? FlexibleInt64(download.value + upload.value)
        self.lastActiveTime = lastActiveTime
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let rawMac = (try? c.decodeIfPresent(String.self, forKey: .mac))
            ?? (try? c.decodeIfPresent(String.self, forKey: .macAddress))
            ?? ""
        let rawName = (try? c.decodeIfPresent(String.self, forKey: .hostname))
            ?? (try? c.decodeIfPresent(String.self, forKey: .name))
            ?? (try? c.decodeIfPresent(String.self, forKey: .deviceName))
            ?? ""
        let dl = c.decodeLossyOptionalFlexibleInt64(forKey: .download)
            ?? c.decodeLossyFlexibleInt64(forKey: .totalDownload, default: 0)
        let ul = c.decodeLossyOptionalFlexibleInt64(forKey: .upload)
            ?? c.decodeLossyFlexibleInt64(forKey: .totalUpload, default: 0)
        let tot = c.decodeLossyOptionalFlexibleInt64(forKey: .total)
            ?? FlexibleInt64(dl.value + ul.value)

        self.mac = ClientsValidation.normalizeMAC(rawMac) ?? rawMac.uppercased()
        self.hostname = rawName
        self.download = dl
        self.upload = ul
        self.total = tot
        self.lastActiveTime = c.decodeLossyOptionalFlexibleInt64(forKey: .lastActiveTime)?.value
    }

    func withMACKey(_ key: String) -> FlowClientTrafficItem {
        let resolvedMac = mac.isEmpty ? (ClientsValidation.normalizeMAC(key) ?? key.uppercased()) : mac
        return FlowClientTrafficItem(
            mac: resolvedMac,
            hostname: hostname,
            download: download,
            upload: upload,
            total: total,
            lastActiveTime: lastActiveTime
        )
    }

    fileprivate static func decodeClientsList<K: CodingKey>(
        from container: KeyedDecodingContainer<K>,
        keys: [K]
    ) -> [FlowClientTrafficItem] {
        for key in keys {
            guard container.contains(key) else { continue }
            if let array = try? container.decodeIfPresent([FlowClientTrafficItem].self, forKey: key), !array.isEmpty {
                return array
            }
            if let dict = try? container.decodeIfPresent([String: FlowClientTrafficItem].self, forKey: key), !dict.isEmpty {
                return dict.map { $0.value.withMACKey($0.key) }
                    .sorted { $0.total.value > $1.total.value }
            }
        }
        return []
    }
}

struct TopAppEntry: Decodable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { "\(applicationID.stringValue)-\(applicationName)" }

    let applicationID: ClientsFlexibleID
    let applicationName: String
    let label: String
    let total: FlexibleInt64
    let download: FlexibleInt64
    let upload: FlexibleInt64
    let timeSeries: [FlowTimeSeriesPoint]
    let clients: [FlowClientTrafficItem]

    enum CodingKeys: String, CodingKey {
        case applicationID = "application_id"
        case applicationName = "application_name"
        case label
        case total
        case download
        case upload
        case timeSeries = "time_series"
        case macAddresses = "mac_addresses"
        case clients
        case macList
        case devices
    }

    init(
        applicationID: ClientsFlexibleID,
        applicationName: String,
        label: String,
        total: FlexibleInt64 = 0,
        download: FlexibleInt64 = 0,
        upload: FlexibleInt64 = 0,
        timeSeries: [FlowTimeSeriesPoint] = [],
        clients: [FlowClientTrafficItem] = []
    ) {
        self.applicationID = applicationID
        self.applicationName = applicationName
        self.label = label
        self.total = total
        self.download = download
        self.upload = upload
        self.timeSeries = timeSeries
        self.clients = clients
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        applicationID = (try? c.decode(ClientsFlexibleID.self, forKey: .applicationID)) ?? ClientsFlexibleID("0")
        let appName = (try? c.decodeIfPresent(String.self, forKey: .applicationName)) ?? ""
        applicationName = appName
        let rawLabel = try? c.decodeIfPresent(String.self, forKey: .label)
        label = (rawLabel?.isEmpty == false ? rawLabel : nil) ?? appName
        let series = (try? c.decodeIfPresent([FlowTimeSeriesPoint].self, forKey: .timeSeries)) ?? []
        timeSeries = series
        let seriesSum = series.reduce(Int64(0)) { $0 + $1.total.value }
        total = c.decodeLossyOptionalFlexibleInt64(forKey: .total) ?? FlexibleInt64(seriesSum)
        download = c.decodeLossyFlexibleInt64(forKey: .download, default: 0)
        upload = c.decodeLossyFlexibleInt64(forKey: .upload, default: 0)
        clients = FlowClientTrafficItem.decodeClientsList(
            from: c,
            keys: [.macAddresses, .clients, .macList, .devices]
        )
    }
}

struct TopAppOthers: Decodable, Equatable, Sendable {
    let download: FlexibleInt64
    let upload: FlexibleInt64
    let total: FlexibleInt64
    let clients: [FlowClientTrafficItem]

    enum CodingKeys: String, CodingKey {
        case download, upload, total
        case macAddresses = "mac_addresses"
        case clients, macList, devices
    }

    init(
        download: FlexibleInt64 = 0,
        upload: FlexibleInt64 = 0,
        total: FlexibleInt64 = 0,
        clients: [FlowClientTrafficItem] = []
    ) {
        self.download = download
        self.upload = upload
        self.total = total
        self.clients = clients
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        download = c.decodeLossyFlexibleInt64(forKey: .download, default: 0)
        upload = c.decodeLossyFlexibleInt64(forKey: .upload, default: 0)
        total = c.decodeLossyOptionalFlexibleInt64(forKey: .total) ?? FlexibleInt64(download.value + upload.value)
        clients = FlowClientTrafficItem.decodeClientsList(
            from: c,
            keys: [.macAddresses, .clients, .macList, .devices]
        )
    }
}

struct TopAppFlowStatsResponse: Decodable, Equatable, Sendable {
    let maxBytes: FlexibleInt64
    let topApps: [TopAppEntry]
    let others: TopAppOthers?

    enum CodingKeys: String, CodingKey {
        case maxBytes = "max_bytes"
        case topApps = "top_apps"
        case others
    }

    init(
        maxBytes: FlexibleInt64 = 0,
        topApps: [TopAppEntry] = [],
        others: TopAppOthers? = nil
    ) {
        self.maxBytes = maxBytes
        self.topApps = topApps
        self.others = others
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        maxBytes = c.decodeLossyFlexibleInt64(forKey: .maxBytes, default: 0)
        topApps = (try? c.decodeIfPresent([TopAppEntry].self, forKey: .topApps)) ?? []
        others = try? c.decodeIfPresent(EmptyArrayOrObject<TopAppOthers>.self, forKey: .others)?.value
    }
}

struct FlowAppEntry: Decodable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { "\(applicationID.stringValue)-\(applicationName)" }

    let applicationID: ClientsFlexibleID
    let applicationName: String
    let label: String
    let icon: String?
    let download: FlexibleInt64
    let upload: FlexibleInt64
    let total: FlexibleInt64
    let lastClient: String?
    let totalClient: Int?

    enum CodingKeys: String, CodingKey {
        case applicationID = "application_id"
        case applicationName = "application_name"
        case label
        case icon
        case download
        case upload
        case total
        case lastClient = "last_client"
        case totalClient = "total_client"
    }

    init(
        applicationID: ClientsFlexibleID,
        applicationName: String,
        label: String,
        icon: String? = nil,
        download: FlexibleInt64 = 0,
        upload: FlexibleInt64 = 0,
        total: FlexibleInt64 = 0,
        lastClient: String? = nil,
        totalClient: Int? = nil
    ) {
        self.applicationID = applicationID
        self.applicationName = applicationName
        self.label = label
        self.icon = icon
        self.download = download
        self.upload = upload
        self.total = total
        self.lastClient = lastClient
        self.totalClient = totalClient
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        applicationID = (try? c.decode(ClientsFlexibleID.self, forKey: .applicationID)) ?? ClientsFlexibleID("0")
        let appName = (try? c.decodeIfPresent(String.self, forKey: .applicationName)) ?? ""
        applicationName = appName
        let rawLabel = try? c.decodeIfPresent(String.self, forKey: .label)
        label = (rawLabel?.isEmpty == false ? rawLabel : nil) ?? appName
        icon = try? c.decodeIfPresent(String.self, forKey: .icon)
        download = c.decodeLossyFlexibleInt64(forKey: .download, default: 0)
        upload = c.decodeLossyFlexibleInt64(forKey: .upload, default: 0)
        total = c.decodeLossyFlexibleInt64(forKey: .total, default: 0)
        lastClient = try? c.decodeIfPresent(String.self, forKey: .lastClient)
        totalClient = c.decodeLossyOptionalInt(forKey: .totalClient)
    }

    var isTotalRow: Bool {
        applicationID.stringValue == "-1" || applicationName == "all_traffic"
    }

    var isUnclassifiedOrTotal: Bool {
        applicationID.stringValue == "0" || applicationID.stringValue == "-1" || applicationName == "unclassified" || isTotalRow
    }

    var displayLastClient: String {
        if isTotalRow { return "/" }
        guard let lastClient, !lastClient.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return L10n.Clients.unknownDevice
        }
        return lastClient
    }

    var displayTotalClient: String {
        if isTotalRow { return "/" }
        guard let totalClient else { return "0" }
        return "\(totalClient)"
    }
}

struct FlowStatsResponse: Decodable, Equatable, Sendable {
    let applications: [FlowAppEntry]

    init(applications: [FlowAppEntry] = []) {
        self.applications = applications
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        applications = (try? c.decodeIfPresent([FlowAppEntry].self, forKey: .applications)) ?? []
    }

    private enum CodingKeys: String, CodingKey {
        case applications
    }
}

struct AppFlowDetailResponse: Decodable, Equatable, Sendable {
    let applicationID: ClientsFlexibleID
    let applicationName: String
    let label: String
    let desc: String?
    let logo: String?
    let url: String?
    let applicationBlock: Bool
    let maxBytes: FlexibleInt64
    let totalDownload: FlexibleInt64
    let totalUpload: FlexibleInt64
    let timeSeries: [FlowTimeSeriesPoint]
    let clients: [FlowClientTrafficItem]

    enum CodingKeys: String, CodingKey {
        case applicationID = "application_id"
        case applicationName = "application_name"
        case label
        case desc
        case logo
        case url
        case applicationBlock = "application_block"
        case maxBytes = "max_bytes"
        case totalDownload = "total_download"
        case totalUpload = "total_upload"
        case timeSeries = "time_series"
        case macAddresses = "mac_addresses"
        case clients
        case macList
        case devices
    }

    init(
        applicationID: ClientsFlexibleID,
        applicationName: String,
        label: String? = nil,
        desc: String? = nil,
        logo: String? = nil,
        url: String? = nil,
        applicationBlock: Bool = false,
        maxBytes: FlexibleInt64 = 0,
        totalDownload: FlexibleInt64 = 0,
        totalUpload: FlexibleInt64 = 0,
        timeSeries: [FlowTimeSeriesPoint] = [],
        clients: [FlowClientTrafficItem] = []
    ) {
        self.applicationID = applicationID
        self.applicationName = applicationName
        self.label = label ?? applicationName
        self.desc = desc
        self.logo = logo
        self.url = url
        self.applicationBlock = applicationBlock
        self.maxBytes = maxBytes
        self.totalDownload = totalDownload
        self.totalUpload = totalUpload
        self.timeSeries = timeSeries
        self.clients = clients
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        applicationID = (try? c.decode(ClientsFlexibleID.self, forKey: .applicationID)) ?? ClientsFlexibleID("0")
        let appName = (try? c.decodeIfPresent(String.self, forKey: .applicationName)) ?? ""
        applicationName = appName
        let rawLabel = try? c.decodeIfPresent(String.self, forKey: .label)
        label = (rawLabel?.isEmpty == false ? rawLabel : nil) ?? appName
        desc = try? c.decodeIfPresent(String.self, forKey: .desc)
        logo = try? c.decodeIfPresent(String.self, forKey: .logo)
        url = try? c.decodeIfPresent(String.self, forKey: .url)
        applicationBlock = c.decodeFlexibleBoolValue(forKey: .applicationBlock, default: false)
        maxBytes = c.decodeLossyFlexibleInt64(forKey: .maxBytes, default: 0)
        totalDownload = c.decodeLossyFlexibleInt64(forKey: .totalDownload, default: 0)
        totalUpload = c.decodeLossyFlexibleInt64(forKey: .totalUpload, default: 0)
        timeSeries = (try? c.decodeIfPresent([FlowTimeSeriesPoint].self, forKey: .timeSeries)) ?? []
        clients = FlowClientTrafficItem.decodeClientsList(
            from: c,
            keys: [.macAddresses, .clients, .macList, .devices]
        )
    }
}

struct ModAppContentProtectionParams: Encodable, Equatable, Sendable {
    let action: String
    let app: String
}

// MARK: - F2.8 Content Protection (`dpi.*content_protection`)

struct ContentProtectionConfigResponse: Decodable, Equatable, Sendable {
    let enable: Bool
    let categoryList: [String]
    let appList: [DPIAppItem]
    let domainList: [String]

    enum CodingKeys: String, CodingKey {
        case enable
        case categoryList = "category_list"
        case appList = "app_list"
        case domainList = "domain_list"
    }

    init(
        enable: Bool = false,
        categoryList: [String] = [],
        appList: [DPIAppItem] = [],
        domainList: [String] = []
    ) {
        self.enable = enable
        self.categoryList = categoryList
        self.appList = appList
        self.domainList = domainList
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enable = c.decodeFlexibleBoolValue(forKey: .enable, default: false)
        categoryList = (try? c.decodeIfPresent([String].self, forKey: .categoryList)) ?? []
        appList = (try? c.decodeIfPresent([DPIAppItem].self, forKey: .appList)) ?? []
        domainList = (try? c.decodeIfPresent([String].self, forKey: .domainList)) ?? []
    }
}

struct SetContentProtectionParams: Encodable, Equatable, Sendable {
    let enable: Bool
    let appList: [String]
    let categoryList: [String]
    let domainList: [String]

    enum CodingKeys: String, CodingKey {
        case enable
        case appList = "app_list"
        case categoryList = "category_list"
        case domainList = "domain_list"
    }
}

// MARK: - F2.8 Parental Control (`parental-control.*`)

enum ParentalScheduleMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case everyday
    case customize

    var id: String { rawValue }

    var title: String {
        switch self {
        case .everyday: return L10n.Clients.daily
        case .customize: return L10n.Clients.Flow.customDays
        }
    }
}

struct ParentalScheduleEntry: Codable, Equatable, Hashable, Identifiable, Sendable {
    var id: Int { week }

    var week: Int
    var enabled: Bool
    var begin: String
    var end: String

    init(week: Int, enabled: Bool = true, begin: String = "22:00", end: String = "07:00") {
        self.week = week
        self.enabled = enabled
        self.begin = begin
        self.end = end
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        week = c.decodeLossyInt(forKey: .week, default: 0)
        enabled = c.decodeFlexibleBoolValue(forKey: .enabled, default: false)
        begin = (try? c.decodeIfPresent(String.self, forKey: .begin)) ?? "22:00"
        end = (try? c.decodeIfPresent(String.self, forKey: .end)) ?? "07:00"
    }

    private enum CodingKeys: String, CodingKey {
        case week, enabled, begin, end
    }

    var isOvernight: Bool {
        begin >= end
    }

    var weekTitle: String {
        Self.weekdayLabel(for: week)
    }

    static let customWeekdayOrder: [Int] = [7, 1, 2, 3, 4, 5, 6]

    static func defaultEverydaySchedules() -> [ParentalScheduleEntry] {
        [ParentalScheduleEntry(week: 0, enabled: true, begin: "22:00", end: "07:00")]
    }

    static func defaultCustomSchedules() -> [ParentalScheduleEntry] {
        customWeekdayOrder.map { day in
            ParentalScheduleEntry(week: day, enabled: false, begin: "22:00", end: "07:00")
        }
    }

    static func weekdayLabel(for week: Int) -> String {
        switch week {
        case 0: return L10n.Clients.daily
        case 1: return L10n.Common.mon
        case 2: return L10n.Common.tue
        case 3: return L10n.Common.wed
        case 4: return L10n.Common.thu
        case 5: return L10n.Common.fri
        case 6: return L10n.Common.sat
        case 7: return L10n.Common.sun
        default: return L10n.Clients.Flow.day(week)
        }
    }
}

struct ParentalControlGroup: Codable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { groupID.stringValue }

    let groupID: ClientsFlexibleID
    let name: String
    let enabled: Bool
    let macs: [String]
    let apps: [String]
    let blacklist: [String]
    let category: [String]
    let schedulesEnabled: Bool
    let schedulesDays: String
    let schedules: [ParentalScheduleEntry]

    enum CodingKeys: String, CodingKey {
        case groupID = "id"
        case name
        case enabled
        case macs
        case apps
        case blacklist
        case category
        case schedulesEnabled = "schedules_enabled"
        case schedulesDays = "schedules_days"
        case schedules
    }

    init(
        groupID: ClientsFlexibleID,
        name: String,
        enabled: Bool = true,
        macs: [String] = [],
        apps: [String] = [],
        blacklist: [String] = [],
        category: [String] = [],
        schedulesEnabled: Bool = false,
        schedulesDays: String = "everyday",
        schedules: [ParentalScheduleEntry] = ParentalScheduleEntry.defaultEverydaySchedules()
    ) {
        self.groupID = groupID
        self.name = name
        self.enabled = enabled
        self.macs = macs
        self.apps = apps
        self.blacklist = blacklist
        self.category = category
        self.schedulesEnabled = schedulesEnabled
        self.schedulesDays = schedulesDays
        self.schedules = schedules
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        groupID = (try? c.decode(ClientsFlexibleID.self, forKey: .groupID)) ?? ClientsFlexibleID("0")
        name = (try? c.decodeIfPresent(String.self, forKey: .name)) ?? ""
        enabled = c.decodeFlexibleBoolValue(forKey: .enabled, default: false)
        macs = ((try? c.decodeIfPresent([String].self, forKey: .macs)) ?? [])
            .compactMap { ClientsValidation.normalizeMAC($0) ?? ($0.isEmpty ? nil : $0.uppercased()) }
        apps = (try? c.decodeIfPresent([String].self, forKey: .apps)) ?? []
        blacklist = (try? c.decodeIfPresent([String].self, forKey: .blacklist)) ?? []
        category = (try? c.decodeIfPresent([String].self, forKey: .category)) ?? []
        schedulesEnabled = c.decodeFlexibleBoolValue(forKey: .schedulesEnabled, default: false)
        schedulesDays = (try? c.decodeIfPresent(String.self, forKey: .schedulesDays)) ?? "everyday"
        schedules = (try? c.decodeIfPresent([ParentalScheduleEntry].self, forKey: .schedules)) ?? []
    }

    var scheduleMode: ParentalScheduleMode {
        ParentalScheduleMode(rawValue: schedulesDays.lowercased()) ?? .everyday
    }
}

struct ParentalControlConfigResponse: Decodable, Equatable, Sendable {
    let enable: Bool
    let groups: [ParentalControlGroup]
    let isInitialized: Bool

    enum CodingKeys: String, CodingKey {
        case enable
        case groups
        case isInitialized = "init"
    }

    init(enable: Bool = false, groups: [ParentalControlGroup] = [], isInitialized: Bool = true) {
        self.enable = enable
        self.groups = groups
        self.isInitialized = isInitialized
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enable = c.decodeFlexibleBoolValue(forKey: .enable, default: false)
        groups = (try? c.decodeIfPresent([ParentalControlGroup].self, forKey: .groups)) ?? []
        isInitialized = c.decodeFlexibleBoolValue(forKey: .isInitialized, default: true)
    }
}

struct ParentalControlSetConfigParams: Encodable, Equatable, Sendable {
    let enable: Bool
}

struct ParentalControlAddGroupParams: Encodable, Equatable, Sendable {
    let name: String
    let enabled: Bool
    let macs: [String]
    let apps: [String]
    let blacklist: [String]
    let category: [String]
    let schedulesEnabled: Bool
    let schedulesDays: String
    let schedules: [ParentalScheduleEntry]

    enum CodingKeys: String, CodingKey {
        case name
        case enabled
        case macs
        case apps
        case blacklist
        case category
        case schedulesEnabled = "schedules_enabled"
        case schedulesDays = "schedules_days"
        case schedules
    }
}

struct ParentalControlSetGroupParams: Encodable, Equatable, Sendable {
    let id: ClientsFlexibleID
    let name: String
    let enabled: Bool
    let macs: [String]
    let apps: [String]
    let blacklist: [String]
    let category: [String]
    let schedulesEnabled: Bool
    let schedulesDays: String
    let schedules: [ParentalScheduleEntry]

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case enabled
        case macs
        case apps
        case blacklist
        case category
        case schedulesEnabled = "schedules_enabled"
        case schedulesDays = "schedules_days"
        case schedules
    }
}

struct ParentalControlToggleGroupParams: Encodable, Equatable, Sendable {
    let id: ClientsFlexibleID
    let enabled: Bool
}

struct ParentalControlRemoveGroupParams: Encodable, Equatable, Sendable {
    let id: ClientsFlexibleID
}
