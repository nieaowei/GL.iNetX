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
                    title: L10n.Network.currentlyIn(systemStatus.systemModeTitle),
                    message: L10n.Network.onlyFullyAvailableRouterMode(featureName)
                )
            } else if checkTapS2s && systemStatus.isTapS2sActive {
                NetworkWarningBanner(
                    tone: .warning,
                    title: L10n.Network.tapS2sVpnBridgeMode,
                    message: L10n.Network.activeTapS2sTunnelExists(featureName)
                )
            }
        }
    }
}
