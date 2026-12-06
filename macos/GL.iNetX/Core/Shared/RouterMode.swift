import Foundation

/// Canonical GL.iNet 4.x router operation mode mapping from `system.get_status` (`system.mode`).
/// Ground truth from native WebUI (`app.*.js`):
/// `0:"router", 1:"wds", 2:"relay", 3:"mesh", 4:"ap", 6:"passthrough", 7:"agent"`.
enum RouterMode: Int, Codable, Equatable, Hashable, Sendable, CaseIterable {
    case router = 0
    case wds = 1
    case relay = 2
    case mesh = 3
    case ap = 4
    case passthrough = 6
    case agent = 7

    var apiName: String {
        switch self {
        case .router: return "router"
        case .wds: return "wds"
        case .relay: return "relay"
        case .mesh: return "mesh"
        case .ap: return "ap"
        case .passthrough: return "passthrough"
        case .agent: return "agent"
        }
    }

    var displayTitle: String {
        switch self {
        case .router: return "路由模式"
        case .wds: return "WDS 桥接"
        case .relay: return "中继扩展 (Extender)"
        case .mesh: return "Mesh 主节点"
        case .ap: return "无线接入点 (AP)"
        case .passthrough: return "直通模式 (Passthrough)"
        case .agent: return "Mesh 子节点 (Agent)"
        }
    }

    static func apiName(for rawMode: Int?) -> String {
        guard let rawMode else { return RouterMode.router.apiName }
        return RouterMode(rawValue: rawMode)?.apiName ?? "unknown"
    }

    static func displayTitle(for rawMode: Int?) -> String {
        guard let rawMode else { return RouterMode.router.displayTitle }
        return RouterMode(rawValue: rawMode)?.displayTitle ?? "模式 \(rawMode)"
    }
}
