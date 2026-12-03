import SwiftUI

struct NetworkReloadTrigger: Equatable, Sendable {
    let connectionState: ConnectionState
    let systemInfo: SystemInfoResponse?
}

struct NetworkWarningBanner: View {
    enum Tone: Sendable {
        case info
        case warning
        case critical
        case positive

        var color: Color {
            switch self {
            case .info: return .accentColor
            case .warning: return .orange
            case .critical: return .red
            case .positive: return .green
            }
        }

        var defaultSystemImage: String {
            switch self {
            case .info: return "info.circle.fill"
            case .warning: return "exclamationmark.triangle.fill"
            case .critical: return "xmark.octagon.fill"
            case .positive: return "checkmark.circle.fill"
            }
        }
    }

    let tone: Tone
    let title: String
    let message: String
    let systemImage: String?
    let actionTitle: String?
    let action: (@MainActor () -> Void)?

    init(
        tone: Tone = .warning,
        title: String,
        message: String,
        systemImage: String? = nil,
        actionTitle: String? = nil,
        action: (@MainActor () -> Void)? = nil
    ) {
        self.tone = tone
        self.title = title
        self.message = message
        self.systemImage = systemImage
        self.actionTitle = actionTitle
        self.action = action
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: systemImage ?? tone.defaultSystemImage)
                .font(.title3)
                .foregroundStyle(tone.color)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                Text(message)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)

            if let actionTitle, let action {
                Button(actionTitle) {
                    action()
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tone.color.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(tone.color.opacity(0.32), lineWidth: 1)
        )
    }
}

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
