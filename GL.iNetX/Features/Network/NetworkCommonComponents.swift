import SwiftUI

struct NetworkReloadTrigger: Equatable, Sendable {
    let connectionState: ConnectionState
    let systemInfo: SystemInfoResponse?
}

typealias NetworkWarningBanner = InlineBannerView

struct NetworkNonRouterModeBanner: View {
    let systemStatus: NetworkSystemStatusResponse?
    let featureName: String
    let checkTapS2s: Bool

    init(
        systemStatus: NetworkSystemStatusResponse?,
        featureName: String,
        checkTapS2s: Bool = true
    ) {
        self.systemStatus = systemStatus
        self.featureName = featureName
        self.checkTapS2s = checkTapS2s
    }

    var body: some View {
        if let systemStatus {
            if !systemStatus.isRouterMode {
                NetworkWarningBanner(
                    tone: .warning,
                    title: "当前处于\(systemStatus.systemModeTitle)",
                    message: "\(featureName) 仅在路由器模式 (Router) 下完整可用。在 AP / 中继 / WDS / Mesh 节点模式下，部分配置不可编辑或不会生效。"
                )
            } else if checkTapS2s && systemStatus.isTapS2sActive {
                NetworkWarningBanner(
                    tone: .warning,
                    title: "已启用 TAP-S2S VPN 桥接模式",
                    message: "当前存在活跃的 TAP-S2S 隧道，\(featureName) 的相关修改已被路由器锁定 (错误码 20016008)。"
                )
            }
        }
    }
}
