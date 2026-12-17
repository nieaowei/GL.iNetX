import AppKit
import SwiftUI

/// Copies sensitive secrets (passwords, private keys, VPN configs) to the pasteboard
/// with `ConcealedType` + `TransientType` markers and clears them automatically after `clearAfter`.
@MainActor
enum SensitivePasteboard {
    private static let concealedType = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")
    private static let transientType = NSPasteboard.PasteboardType("org.nspasteboard.TransientType")

    static func copy(_ text: String, clearAfter: Duration = .seconds(30)) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        let item = NSPasteboardItem()
        item.setString(text, forType: .string)
        item.setData(Data(), forType: concealedType)
        item.setData(Data(), forType: transientType)
        pasteboard.writeObjects([item])

        let expectedChangeCount = pasteboard.changeCount
        Task { @MainActor in
            try? await Task.sleep(for: clearAfter)
            if NSPasteboard.general.changeCount == expectedChangeCount {
                NSPasteboard.general.clearContents()
            }
        }
    }
}

typealias SectionCard<Content: View> = SectionCardView<EmptyView, Content>

enum PageMaxWidth: CGFloat, Sendable {
    case compact = 760
    case standard = 960
    case wide = 1120
}

struct PageScrollContainer<Content: View>: View {
    let maxWidth: PageMaxWidth
    let spacing: CGFloat
    let horizontalPadding: CGFloat
    let verticalPadding: CGFloat
    @ViewBuilder let content: () -> Content

    init(
        maxWidth: PageMaxWidth = .standard,
        spacing: CGFloat = 16,
        horizontalPadding: CGFloat = 24,
        verticalPadding: CGFloat = 20,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.maxWidth = maxWidth
        self.spacing = spacing
        self.horizontalPadding = horizontalPadding
        self.verticalPadding = verticalPadding
        self.content = content
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: spacing) {
                content()
            }
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, verticalPadding)
            .frame(maxWidth: maxWidth.rawValue, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .scrollIndicators(.automatic)
    }
}

struct FlowLayout: Layout {
    var alignment: HorizontalAlignment = .leading
    var spacing: CGFloat = 8
    var lineSpacing: CGFloat = 8

    fileprivate struct RowItem {
        let index: Int
        let size: CGSize
    }

    fileprivate struct Row {
        var items: [RowItem] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    struct Cache {
        fileprivate var subviewCount: Int = -1
        fileprivate var maxWidth: CGFloat?
        fileprivate var rows: [Row] = []
        fileprivate var size: CGSize = .zero
    }

    func makeCache(subviews: Subviews) -> Cache {
        Cache()
    }

    func updateCache(_ cache: inout Cache, subviews: Subviews) {
        cache.subviewCount = -1
        cache.maxWidth = nil
    }

    private func resolvedMaxWidth(_ width: CGFloat?) -> CGFloat {
        guard let width, width.isFinite else { return .infinity }
        return max(0, width)
    }

    private func computeRows(maxWidth: CGFloat, subviews: Subviews) -> ([Row], CGSize) {
        var rows: [Row] = []
        var currentRow = Row()
        let itemProposal = ProposedViewSize(width: maxWidth.isFinite ? maxWidth : nil, height: nil)
        let wrapTolerance: CGFloat = 0.01

        for (index, subview) in subviews.enumerated() {
            let measured = subview.sizeThatFits(itemProposal)
            let itemSize = CGSize(
                width: maxWidth.isFinite ? min(measured.width, maxWidth) : measured.width,
                height: measured.height
            )
            let neededWidth = currentRow.items.isEmpty
                ? itemSize.width
                : currentRow.width + spacing + itemSize.width

            if !currentRow.items.isEmpty && neededWidth > maxWidth + wrapTolerance {
                rows.append(currentRow)
                currentRow = Row(
                    items: [RowItem(index: index, size: itemSize)],
                    width: itemSize.width,
                    height: itemSize.height
                )
            } else {
                currentRow.items.append(RowItem(index: index, size: itemSize))
                currentRow.width = neededWidth
                currentRow.height = max(currentRow.height, itemSize.height)
            }
        }

        if !currentRow.items.isEmpty {
            rows.append(currentRow)
        }
        let maxRowWidth = rows.map(\.width).max() ?? 0
        let totalHeight = rows.reduce(CGFloat(0)) { $0 + $1.height }
            + CGFloat(max(0, rows.count - 1)) * lineSpacing
        let totalSize = CGSize(
            width: maxWidth.isFinite ? min(maxRowWidth, maxWidth) : maxRowWidth,
            height: totalHeight
        )
        return (rows, totalSize)
    }

    private func ensureCache(maxWidth: CGFloat, subviews: Subviews, cache: inout Cache) {
        let (rows, size) = computeRows(maxWidth: maxWidth, subviews: subviews)
        cache.subviewCount = subviews.count
        cache.maxWidth = maxWidth
        cache.rows = rows
        cache.size = size
    }

    func sizeThatFits(
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout Cache
    ) -> CGSize {
        let maxWidth = resolvedMaxWidth(proposal.width)
        ensureCache(maxWidth: maxWidth, subviews: subviews, cache: &cache)
        return cache.size
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout Cache
    ) {
        let maxWidth = resolvedMaxWidth(bounds.width)
        ensureCache(maxWidth: maxWidth, subviews: subviews, cache: &cache)
        var currentY = bounds.minY

        for row in cache.rows {
            var currentX: CGFloat
            switch alignment {
            case .trailing:
                currentX = bounds.maxX - row.width
            case .center:
                currentX = bounds.minX + (bounds.width - row.width) / 2
            default:
                currentX = bounds.minX
            }
            for item in row.items {
                let centeredY = currentY + (row.height - item.size.height) / 2
                subviews[item.index].place(
                    at: CGPoint(x: currentX, y: centeredY),
                    anchor: .topLeading,
                    proposal: ProposedViewSize(item.size)
                )
                currentX += item.size.width + spacing
            }
            currentY += row.height + lineSpacing
        }
    }
}

struct SectionCardView<HeaderAccessory: View, Content: View>: View {
    let title: String
    let systemImage: String?
    let subtitle: String?
    let minHeight: CGFloat?
    let compact: Bool
    let showsContent: Bool
    @ViewBuilder let headerAccessory: () -> HeaderAccessory
    @ViewBuilder let content: () -> Content

    init(
        title: String,
        systemImage: String? = nil,
        subtitle: String? = nil,
        minHeight: CGFloat? = nil,
        compact: Bool = false,
        showsContent: Bool = true,
        @ViewBuilder headerAccessory: @escaping () -> HeaderAccessory,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.systemImage = systemImage
        self.subtitle = subtitle
        self.minHeight = minHeight
        self.compact = compact
        self.showsContent = showsContent
        self.headerAccessory = headerAccessory
        self.content = content
    }

    var body: some View {
        let cornerRadius: CGFloat = compact ? 10 : 12
        VStack(alignment: .leading, spacing: compact ? 8 : 12) {
            HStack(alignment: .center, spacing: compact ? 8 : 12) {
                VStack(alignment: .leading, spacing: compact ? 2 : 4) {
                    if let systemImage, !systemImage.isEmpty {
                        Label {
                            Text(title)
                                .font(compact ? .subheadline.weight(.semibold) : .headline)
                        } icon: {
                            Image(systemName: systemImage)
                                .font(compact ? .subheadline : .body)
                                .foregroundStyle(.tint)
                        }
                    } else {
                        Text(title)
                            .font(compact ? .subheadline.weight(.semibold) : .headline)
                    }

                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(compact ? .caption2 : .caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(compact ? 1 : nil)
                    }
                }

                Spacer(minLength: 8)

                headerAccessory()
            }

            if showsContent {
                Divider()

                content()
            }

            if minHeight != nil || compact {
                Spacer(minLength: 0)
            }
        }
        .padding(compact ? 11 : 16)
        .frame(
            maxWidth: .infinity,
            minHeight: minHeight,
            maxHeight: compact ? .infinity : nil,
            alignment: .topLeading
        )
        .background {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
                .shadow(color: .black.opacity(0.03), radius: 2, y: 1)
        }
        .overlay {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(Color.primary.opacity(0.07), lineWidth: 1)
        }
    }
}

extension SectionCardView where HeaderAccessory == EmptyView {
    init(
        title: String,
        systemImage: String? = nil,
        subtitle: String? = nil,
        minHeight: CGFloat? = nil,
        compact: Bool = false,
        showsContent: Bool = true,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.init(
            title: title,
            systemImage: systemImage,
            subtitle: subtitle,
            minHeight: minHeight,
            compact: compact,
            showsContent: showsContent,
            headerAccessory: { EmptyView() },
            content: content
        )
    }
}

struct KeyValueRow: View {
    let label: String
    let value: String
    let monospaced: Bool
    let copyable: Bool?
    let compact: Bool

    @State private var isHovered = false
    @State private var didCopy = false
    @State private var copyResetTask: Task<Void, Never>?

    init(
        label: String,
        value: String,
        monospaced: Bool = false,
        copyable: Bool? = nil,
        compact: Bool = false
    ) {
        self.label = label
        self.value = value
        self.monospaced = monospaced
        self.copyable = copyable
        self.compact = compact
    }

    private var allowsCopy: Bool {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != "--" else { return false }
        return copyable ?? monospaced
    }

    var body: some View {
        let labelFont: Font = compact ? .caption : .callout
        let valueFont: Font = compact ? .caption.weight(.medium) : .callout.weight(.medium)

        HStack(alignment: .firstTextBaseline, spacing: compact ? 6 : 8) {
            Text(label)
                .font(labelFont)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: compact ? 8 : 16)
            HStack(spacing: compact ? 4 : 6) {
                if allowsCopy {
                    Color.clear
                        .frame(width: 16, height: 1)
                        .overlay {
                            if isHovered || didCopy {
                                Button {
                                    NSPasteboard.general.clearContents()
                                    NSPasteboard.general.setString(value, forType: .string)
                                    didCopy = true
                                    copyResetTask?.cancel()
                                    copyResetTask = Task { @MainActor in
                                        try? await Task.sleep(for: .seconds(1.5))
                                        guard !Task.isCancelled else { return }
                                        didCopy = false
                                    }
                                } label: {
                                    Image(systemName: didCopy ? "checkmark" : "doc.on.doc")
                                        .font(.caption2.weight(.medium))
                                        .foregroundStyle(didCopy ? Color.green : Color.secondary)
                                        .frame(width: 16, height: 16)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .help(L10n.Common.copyFormatted(label))
                                .accessibilityLabel(L10n.Common.copyFormatted(label))
                                .transition(.opacity)
                            }
                        }
                        .onDisappear {
                            copyResetTask?.cancel()
                            copyResetTask = nil
                        }
                }

                if monospaced {
                    Text(value)
                        .font(valueFont)
                        .monospacedDigit()
                        .textSelection(.enabled)
                        .multilineTextAlignment(.trailing)
                        .lineLimit(compact ? 1 : nil)
                } else {
                    Text(value)
                        .font(valueFont)
                        .textSelection(.enabled)
                        .multilineTextAlignment(.trailing)
                        .lineLimit(compact ? 1 : nil)
                }
            }
        }
        .contentShape(Rectangle())
        .modifier(OptionalKeyValueHoverModifier(enabled: allowsCopy, isHovered: $isHovered))
    }
}

private struct OptionalKeyValueHoverModifier: ViewModifier {
    let enabled: Bool
    @Binding var isHovered: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if enabled {
            content.onHover { hovering in
                if isHovered != hovering {
                    withAnimation(.easeInOut(duration: 0.12)) {
                        isHovered = hovering
                    }
                }
            }
        } else {
            content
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
        case blue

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
            case .blue:
                return .blue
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

struct InlineBannerView: View {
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
                .font(title.isEmpty ? .body : .title3)
                .foregroundStyle(tone.color)
                .padding(.top, title.isEmpty ? 1 : 2)

            VStack(alignment: .leading, spacing: 4) {
                if !title.isEmpty {
                    Text(title)
                        .font(.headline)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !message.isEmpty {
                    Text(message)
                        .font(.callout)
                        .foregroundStyle(title.isEmpty ? .primary : .secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 8)

            if let actionTitle, let action {
                Button(actionTitle) {
                    action()
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(title.isEmpty ? 10 : 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tone.color.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(tone.color.opacity(0.32), lineWidth: 1)
        )
    }
}

@MainActor
struct ToolbarRefreshControls: View {
    let isRefreshing: Bool
    let isDisabled: Bool
    let helpText: String
    let action: @MainActor () async -> Void

    init(
        isRefreshing: Bool,
        isDisabled: Bool = false,
        helpText: String = L10n.Common.refresh,
        action: @escaping @MainActor () async -> Void
    ) {
        self.isRefreshing = isRefreshing
        self.isDisabled = isDisabled
        self.helpText = helpText
        self.action = action
    }

    var body: some View {
        Button {
            Task {
                await action()
            }
        } label: {
            ZStack {
                Image(systemName: "arrow.clockwise")
                    .opacity(isRefreshing ? 0 : 1)
                if isRefreshing {
                    ProgressView()
                        .controlSize(.small)
                }
            }
            .frame(width: 16, height: 16)
        }
        .accessibilityLabel(L10n.Common.refresh)
        .disabled(isRefreshing || isDisabled)
        .help(helpText)
    }
}

struct RevealableSecureField: View {
    let title: String
    let prompt: String?
    @Binding var text: String
    let roundedBorder: Bool
    let onSubmit: (() -> Void)?

    @State private var isRevealed = false

    init(
        _ title: String = L10n.Common.password,
        text: Binding<String>,
        prompt: String? = nil,
        roundedBorder: Bool = true,
        onSubmit: (() -> Void)? = nil
    ) {
        self.title = title
        self._text = text
        self.prompt = prompt
        self.roundedBorder = roundedBorder
        self.onSubmit = onSubmit
    }

    var body: some View {
        HStack(spacing: 8) {
            Group {
                if isRevealed {
                    if let prompt {
                        TextField(title, text: $text, prompt: Text(prompt))
                    } else {
                        TextField(title, text: $text)
                    }
                } else {
                    if let prompt {
                        SecureField(title, text: $text, prompt: Text(prompt))
                    } else {
                        SecureField(title, text: $text)
                    }
                }
            }
            .modifier(OptionalRoundedBorderModifier(enabled: roundedBorder))
            .onSubmit {
                onSubmit?()
            }

            Button {
                isRevealed.toggle()
            } label: {
                Image(systemName: isRevealed ? "eye.slash" : "eye")
                    .foregroundStyle(.secondary)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(isRevealed ? L10n.Common.hidePassword : L10n.Common.showPassword)
            .accessibilityLabel(isRevealed ? L10n.Common.hidePassword : L10n.Common.showPassword)
        }
    }
}

private struct OptionalRoundedBorderModifier: ViewModifier {
    let enabled: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if enabled {
            content.textFieldStyle(.roundedBorder)
        } else {
            content
        }
    }
}

@MainActor
struct CopyIconButton: View {
    let text: String
    let help: String
    let toastMessage: String?
    let toastManager: ToastManager?
    let isSensitive: Bool

    @State private var didCopy = false
    @State private var copyResetTask: Task<Void, Never>?

    init(
        text: String,
        help: String = L10n.Common.copy,
        toastMessage: String? = nil,
        toastManager: ToastManager? = nil,
        isSensitive: Bool = false
    ) {
        self.text = text
        self.help = help
        self.toastMessage = toastMessage
        self.toastManager = toastManager
        self.isSensitive = isSensitive
    }

    var body: some View {
        Button {
            if isSensitive {
                SensitivePasteboard.copy(text)
            } else {
                let pasteboard = NSPasteboard.general
                pasteboard.clearContents()
                let item = NSPasteboardItem()
                item.setString(text, forType: .string)
                pasteboard.writeObjects([item])
            }
            if let toastManager {
                toastManager.showInfo(
                    toastMessage ?? (isSensitive
                        ? L10n.Common.securelyCopiedClipboardClears30s
                        : L10n.Common.copiedToClipboard)
                )
            }
            didCopy = true
            copyResetTask?.cancel()
            copyResetTask = Task { @MainActor in
                try? await Task.sleep(for: .seconds(1.5))
                guard !Task.isCancelled else { return }
                didCopy = false
            }
        } label: {
            Image(systemName: didCopy ? "checkmark" : "doc.on.doc")
                .font(.caption.weight(.medium))
                .foregroundStyle(didCopy ? Color.green : Color.secondary)
                .frame(width: 20, height: 20)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!text.contains(where: { !$0.isWhitespace && !$0.isNewline }))
        .help(help)
        .accessibilityLabel(help)
        .onDisappear {
            copyResetTask?.cancel()
            copyResetTask = nil
        }
    }
}

struct EmptyInlineStateView: View {
    let title: String
    let systemImage: String
    let description: String?

    init(title: String, systemImage: String = "tray", description: String? = nil) {
        self.title = title
        self.systemImage = systemImage
        self.description = description
    }

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: systemImage)
                .font(.title3)
                .foregroundStyle(.secondary)
            Text(title)
                .font(.callout.weight(.medium))
                .foregroundStyle(.secondary)
            if let description, !description.isEmpty {
                Text(description)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        .padding(.horizontal, 12)
    }
}
