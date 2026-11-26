import Foundation

// MARK: - Auth Models

struct ChallengeResponse: Decodable, Sendable {
    let alg: Int
    let salt: String
    let nonce: String
    let hashMethod: String?

    enum CodingKeys: String, CodingKey {
        case alg
        case salt
        case nonce
        case hashMethod = "hash-method"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let intAlg = try? container.decode(Int.self, forKey: .alg) {
            alg = intAlg
        } else {
            let strAlg = try container.decode(String.self, forKey: .alg)
            guard let parsed = Int(strAlg) else {
                throw DecodingError.dataCorruptedError(
                    forKey: .alg,
                    in: container,
                    debugDescription: "Invalid crypt algorithm: \(strAlg)"
                )
            }
            alg = parsed
        }
        salt = try container.decode(String.self, forKey: .salt)
        nonce = try container.decode(String.self, forKey: .nonce)
        hashMethod = try container.decodeIfPresent(String.self, forKey: .hashMethod)
    }
}

struct LoginResponse: Decodable, Sendable {
    let sid: String?
}

// MARK: - System RPC Models

struct SystemInfoResponse: Decodable, Equatable, Sendable {
    let model: String?
    let firmwareVersion: String?
    let firmwareType: String?
    let firmwareDate: String?
    let mac: String?
    let sn: String?
    let ddns: String?
    let cpuNum: Int?
    let boardInfo: BoardInfo?

    enum CodingKeys: String, CodingKey {
        case model
        case firmwareVersion = "firmware_version"
        case firmwareType = "firmware_type"
        case firmwareDate = "firmware_date"
        case mac
        case sn
        case ddns
        case cpuNum = "cpu_num"
        case boardInfo = "board_info"
    }
}

struct BoardInfo: Decodable, Equatable, Sendable {
    let hostname: String?
    let model: String?
    let architecture: String?
    let openwrtVersion: String?
    let kernelVersion: String?

    enum CodingKeys: String, CodingKey {
        case hostname
        case model
        case architecture
        case openwrtVersion = "openwrt_version"
        case kernelVersion = "kernel_version"
    }
}

struct SystemStatusResponse: Decodable, Equatable, Sendable {
    let system: SystemStatusDetail?
}

struct SystemStatusDetail: Decodable, Equatable, Sendable {
    let uptime: Double?
    let timestamp: Int?
    let tzoffset: String?
    let mode: Int?
    let cpu: CPUStatus?
    let loadAverage: [Double]?
    let memoryTotal: Int64?
    let memoryFree: Int64?
    let memoryBuffCache: Int64?

    enum CodingKeys: String, CodingKey {
        case uptime
        case timestamp
        case tzoffset
        case mode
        case cpu
        case loadAverage = "load_average"
        case memoryTotal = "memory_total"
        case memoryFree = "memory_free"
        case memoryBuffCache = "memory_buff_cache"
    }
}

struct CPUStatus: Decodable, Equatable, Sendable {
    let temperature: Double?
}

struct SystemLoadResponse: Decodable, Equatable, Sendable {
    let loadAverage: [Double]?
    let memoryTotal: Int64?
    let memoryFree: Int64?
    let memoryBuffCache: Int64?

    enum CodingKeys: String, CodingKey {
        case loadAverage = "load_average"
        case memoryTotal = "memory_total"
        case memoryFree = "memory_free"
        case memoryBuffCache = "memory_buff_cache"
    }
}

// MARK: - Aggregated Overview Snapshot

struct SystemOverviewSnapshot: Equatable, Sendable {
    let modelName: String
    let hostname: String
    let firmwareVersion: String
    let firmwareType: String?
    let firmwareDate: String?
    let architecture: String?
    let openwrtVersion: String?
    let kernelVersion: String?
    let macAddress: String?
    let serialNumber: String?
    let ddnsDomain: String?
    let cpuCoreCount: Int?
    let cpuTemperature: Double?
    let uptimeSeconds: Int
    let loadAverage: [Double]
    let memoryTotalBytes: Int64?
    let memoryFreeBytes: Int64?
    let memoryBuffCacheBytes: Int64?

    init(
        info: SystemInfoResponse,
        status: SystemStatusResponse,
        load: SystemLoadResponse?
    ) {
        let rawModel = info.boardInfo?.model ?? info.model ?? "GL.iNet"
        self.modelName = rawModel.uppercased() == rawModel ? rawModel : rawModel
        self.hostname = info.boardInfo?.hostname ?? "GL.iNet"
        self.firmwareVersion = info.firmwareVersion ?? "--"
        self.firmwareType = info.firmwareType
        self.firmwareDate = info.firmwareDate
        self.architecture = info.boardInfo?.architecture
        self.openwrtVersion = info.boardInfo?.openwrtVersion
        self.kernelVersion = info.boardInfo?.kernelVersion
        self.macAddress = info.mac
        self.serialNumber = info.sn
        self.ddnsDomain = info.ddns
        self.cpuCoreCount = info.cpuNum
        self.cpuTemperature = status.system?.cpu?.temperature
        self.uptimeSeconds = max(0, Int((status.system?.uptime ?? 0).rounded(.down)))
        self.loadAverage = load?.loadAverage ?? status.system?.loadAverage ?? []
        self.memoryTotalBytes = load?.memoryTotal ?? status.system?.memoryTotal
        self.memoryFreeBytes = load?.memoryFree ?? status.system?.memoryFree
        self.memoryBuffCacheBytes = load?.memoryBuffCache ?? status.system?.memoryBuffCache
    }

    var formattedUptime: String {
        let days = uptimeSeconds / 86_400
        let hours = (uptimeSeconds % 86_400) / 3_600
        let minutes = (uptimeSeconds % 3_600) / 60
        if days > 0 {
            return "\(days) 天 \(hours) 小时 \(minutes) 分钟"
        }
        if hours > 0 {
            return "\(hours) 小时 \(minutes) 分钟"
        }
        return "\(minutes) 分钟"
    }

    var memoryUsedBytes: Int64? {
        guard let total = memoryTotalBytes, let free = memoryFreeBytes else { return nil }
        return max(0, total - free)
    }

    var memoryUsedRatio: Double? {
        guard let total = memoryTotalBytes, total > 0, let used = memoryUsedBytes else { return nil }
        return min(1.0, max(0.0, Double(used) / Double(total)))
    }

    var memoryCacheRatio: Double? {
        guard let total = memoryTotalBytes, total > 0, let cache = memoryBuffCacheBytes else { return nil }
        return min(1.0, max(0.0, Double(cache) / Double(total)))
    }
}
