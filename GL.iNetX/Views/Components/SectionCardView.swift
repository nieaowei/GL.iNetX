import SwiftUI

typealias SectionCard = SectionCardView

struct SectionCardView<Content: View>: View {
    let title: String
    let systemImage: String?
    let subtitle: String?
    let minHeight: CGFloat?
    @ViewBuilder let content: () -> Content

    init(
        title: String,
        systemImage: String? = nil,
        subtitle: String? = nil,
        minHeight: CGFloat? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.systemImage = systemImage
        self.subtitle = subtitle
        self.minHeight = minHeight
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                if let systemImage, !systemImage.isEmpty {
                    Label(title, systemImage: systemImage)
                        .font(.headline)
                } else {
                    Text(title)
                        .font(.headline)
                }

                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Divider()

            content()

            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .topLeading)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }
}

struct KeyValueRow: View {
    let label: String
    let value: String
    let monospaced: Bool

    init(label: String, value: String, monospaced: Bool = false) {
        self.label = label
        self.value = value
        self.monospaced = monospaced
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .font(.callout)
                .foregroundStyle(.secondary)
            Spacer()
            if monospaced {
                Text(value)
                    .font(.callout.weight(.medium))
                    .monospacedDigit()
                    .textSelection(.enabled)
                    .multilineTextAlignment(.trailing)
            } else {
                Text(value)
                    .font(.callout.weight(.medium))
                    .textSelection(.enabled)
                    .multilineTextAlignment(.trailing)
            }
        }
    }
}

struct StatusBadgeView: View {
    enum StatusTone: Sendable {
        case positive
        case warning
        case critical
        case neutral
        case accent

        var color: Color {
            switch self {
            case .positive:
                return .green
            case .warning:
                return .orange
            case .critical:
                return .red
            case .neutral:
                return .secondary
            case .accent:
                return .accentColor
            }
        }
    }

    let text: String
    let tone: StatusTone
    let systemImage: String?

    init(text: String, tone: StatusTone = .neutral, systemImage: String? = nil) {
        self.text = text
        self.tone = tone
        self.systemImage = systemImage
    }

    var body: some View {
        HStack(spacing: 4) {
            if let systemImage, !systemImage.isEmpty {
                Image(systemName: systemImage)
                    .font(.caption2.weight(.semibold))
            }
            Text(text)
                .font(.caption.weight(.medium))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(tone.color.opacity(0.14), in: Capsule())
        .foregroundStyle(tone.color)
    }
}
