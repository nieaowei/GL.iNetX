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
        case .router: return L10n.Common.routerMode
        case .wds: return L10n.Nav.wdsBridge
        case .relay: return L10n.Nav.extenderV2
        case .mesh: return L10n.Nav.meshMainNode
        case .ap: return L10n.Nav.accessPointAp
        case .passthrough: return L10n.Nav.passthrough
        case .agent: return L10n.Nav.meshSubNodeAgent
        }
    }

    static func apiName(for rawMode: Int?) -> String {
        guard let rawMode else { return RouterMode.router.apiName }
        return RouterMode(rawValue: rawMode)?.apiName ?? "unknown"
    }

    static func displayTitle(for rawMode: Int?) -> String {
        guard let rawMode else { return RouterMode.router.displayTitle }
        return RouterMode(rawValue: rawMode)?.displayTitle ?? L10n.Nav.mode(rawMode)
    }
}
