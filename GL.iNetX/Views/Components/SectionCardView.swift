import AppKit
import SwiftUI

typealias SectionCard<Content: View> = SectionCardView<EmptyView, Content>

enum PageMaxWidth: CGFloat, Sendable {
    case compact = 760
    case standard = 960
    case wide = 1120
}

struct PageScrollContainer<Content: View>: View {
    let maxWidth: PageMaxWidth
    let spacing: CGFloat
    @ViewBuilder let content: () -> Content

    init(
        maxWidth: PageMaxWidth = .standard,
        spacing: CGFloat = 16,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.maxWidth = maxWidth
        self.spacing = spacing
        self.content = content
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: spacing) {
                content()
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
            .frame(maxWidth: maxWidth.rawValue, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .scrollIndicators(.automatic)
    }
}

struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    var lineSpacing: CGFloat = 8

    func sizeThatFits(
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var lineHeight: CGFloat = 0
        var totalWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX > 0 && currentX + size.width > maxWidth {
                totalWidth = max(totalWidth, currentX - spacing)
                currentX = 0
                currentY += lineHeight + lineSpacing
                lineHeight = 0
            }
            currentX += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }

        totalWidth = max(totalWidth, max(0, currentX - spacing))
        let totalHeight = currentY + lineHeight
        let resolvedWidth = proposal.width ?? totalWidth
        return CGSize(width: resolvedWidth, height: totalHeight)
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) {
        let maxWidth = bounds.width
        var currentX: CGFloat = bounds.minX
        var currentY: CGFloat = bounds.minY
        var lineHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX > bounds.minX && currentX - bounds.minX + size.width > maxWidth {
                currentX = bounds.minX
                currentY += lineHeight + lineSpacing
                lineHeight = 0
            }
            subview.place(
                at: CGPoint(x: currentX, y: currentY),
                anchor: .topLeading,
                proposal: ProposedViewSize(size)
            )
            currentX += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
    }
}

struct SectionCardView<HeaderAccessory: View, Content: View>: View {
    let title: String
    let systemImage: String?
    let subtitle: String?
    let minHeight: CGFloat?
    @ViewBuilder let headerAccessory: () -> HeaderAccessory
    @ViewBuilder let content: () -> Content

    init(
        title: String,
        systemImage: String? = nil,
        subtitle: String? = nil,
        minHeight: CGFloat? = nil,
        @ViewBuilder headerAccessory: @escaping () -> HeaderAccessory,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.systemImage = systemImage
        self.subtitle = subtitle
        self.minHeight = minHeight
        self.headerAccessory = headerAccessory
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    if let systemImage, !systemImage.isEmpty {
                        Label {
                            Text(title)
                                .font(.headline)
                        } icon: {
                            Image(systemName: systemImage)
                                .foregroundStyle(.tint)
                        }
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

                Spacer(minLength: 8)

                headerAccessory()
            }

            Divider()

            content()

            if minHeight != nil {
                Spacer(minLength: 0)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .topLeading)
        .background(
            Color(nsColor: .controlBackgroundColor),
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.primary.opacity(0.07), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.03), radius: 2, y: 1)
    }
}

extension SectionCardView where HeaderAccessory == EmptyView {
    init(
        title: String,
        systemImage: String? = nil,
        subtitle: String? = nil,
        minHeight: CGFloat? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.init(
            title: title,
            systemImage: systemImage,
            subtitle: subtitle,
            minHeight: minHeight,
            headerAccessory: { EmptyView() },
            content: content
        )
    }
}

struct KeyValueRow: View {
    let label: String
    let value: String
    let monospaced: Bool
    let copyable: Bool

    @State private var isHovered = false
    @State private var didCopy = false

    init(label: String, value: String, monospaced: Bool = false, copyable: Bool = false) {
        self.label = label
        self.value = value
        self.monospaced = monospaced
        self.copyable = copyable
    }

    private var allowsCopy: Bool {
        (monospaced || copyable) && !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(label)
                .font(.callout)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 16)
            HStack(spacing: 6) {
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

                if allowsCopy {
                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(value, forType: .string)
                        didCopy = true
                        Task {
                            try? await Task.sleep(for: .seconds(1.5))
                            didCopy = false
                        }
                    } label: {
                        Image(systemName: didCopy ? "checkmark" : "doc.on.doc")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(didCopy ? Color.green : Color.secondary)
                            .frame(width: 16, height: 16)
                    }
                    .buttonStyle(.plain)
                    .help("复制 \(label)")
                    .opacity(isHovered || didCopy ? 1 : 0)
                }
            }
        }
        .onHover { hovering in
            isHovered = hovering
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
