import AppKit
import SwiftUI

/// High-performance, read-only log viewer backed by NSTextView.
/// SwiftUI `Text` cannot render very large strings correctly (it overflows its
/// clip bounds and becomes sluggish), so large logs must use TextKit.
struct LogTextView: NSViewRepresentable {
    let text: String
    var wrapLines: Bool = false
    var scrollToBottomOnChange: Bool = true

    final class Coordinator {
        var lastText: String = ""
        var lastWrap: Bool?
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    /// Always size to whatever SwiftUI proposes so the (potentially huge)
    /// document height never leaks into the layout as a min/ideal height.
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSScrollView, context: Context) -> CGSize? {
        func resolve(_ value: CGFloat?, fallback: CGFloat) -> CGFloat {
            guard let value, value.isFinite else { return fallback }
            return max(0, value)
        }
        return CGSize(
            width: resolve(proposal.width, fallback: 400),
            height: resolve(proposal.height, fallback: 240)
        )
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSTextView.scrollableTextView()
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true

        guard let textView = scrollView.documentView as? NSTextView else { return scrollView }
        textView.isEditable = false
        textView.isSelectable = true
        textView.isRichText = false
        textView.drawsBackground = false
        textView.usesFindBar = true
        textView.isIncrementalSearchingEnabled = true
        textView.textContainerInset = NSSize(width: 6, height: 8)
        textView.font = Self.font
        textView.textColor = .labelColor
        textView.layoutManager?.allowsNonContiguousLayout = true
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? NSTextView,
              let container = textView.textContainer else { return }
        let coordinator = context.coordinator

        if coordinator.lastWrap != wrapLines {
            coordinator.lastWrap = wrapLines
            scrollView.hasHorizontalScroller = !wrapLines
            if wrapLines {
                textView.isHorizontallyResizable = false
                textView.autoresizingMask = [.width]
                container.widthTracksTextView = true
                container.containerSize = NSSize(
                    width: scrollView.contentSize.width,
                    height: CGFloat.greatestFiniteMagnitude
                )
                textView.setFrameSize(NSSize(
                    width: scrollView.contentSize.width,
                    height: textView.frame.height
                ))
            } else {
                textView.isHorizontallyResizable = true
                textView.autoresizingMask = []
                container.widthTracksTextView = false
                container.containerSize = NSSize(
                    width: CGFloat.greatestFiniteMagnitude,
                    height: CGFloat.greatestFiniteMagnitude
                )
            }
            textView.maxSize = NSSize(
                width: CGFloat.greatestFiniteMagnitude,
                height: CGFloat.greatestFiniteMagnitude
            )
            textView.sizeToFit()
        }

        if coordinator.lastText != text {
            coordinator.lastText = text
            let attributed = NSAttributedString(
                string: text,
                attributes: [
                    .font: Self.font,
                    .foregroundColor: NSColor.labelColor
                ]
            )
            textView.textStorage?.setAttributedString(attributed)
            textView.sizeToFit()
            if scrollToBottomOnChange {
                // Scroll to the last line while staying at the leading edge.
                textView.layoutManager?.ensureLayout(for: container)
                let clipView = scrollView.contentView
                let maxY = max(0, textView.frame.height - clipView.bounds.height)
                clipView.scroll(to: NSPoint(x: 0, y: maxY))
                scrollView.reflectScrolledClipView(clipView)
            }
        }
    }

    private static var font: NSFont {
        NSFont.monospacedSystemFont(
            ofSize: NSFont.preferredFont(forTextStyle: .caption1).pointSize,
            weight: .regular
        )
    }
}
