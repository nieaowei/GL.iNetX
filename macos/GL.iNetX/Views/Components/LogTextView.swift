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
        var lastContainerWidth: CGFloat = 0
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
        let currentFont = Self.currentMonospacedFont()
        textView.font = currentFont
        textView.textColor = .labelColor
        textView.typingAttributes = [
            .font: currentFont,
            .foregroundColor: NSColor.labelColor
        ]
        textView.layoutManager?.allowsNonContiguousLayout = true
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? NSTextView,
              let container = textView.textContainer else { return }
        let coordinator = context.coordinator
        let contentWidth = scrollView.contentSize.width

        if coordinator.lastWrap != wrapLines || (wrapLines && contentWidth > 0 && abs(coordinator.lastContainerWidth - contentWidth) > 1) {
            coordinator.lastWrap = wrapLines
            scrollView.hasHorizontalScroller = !wrapLines
            if wrapLines {
                coordinator.lastContainerWidth = contentWidth
                textView.isHorizontallyResizable = false
                textView.autoresizingMask = [.width]
                container.widthTracksTextView = true
                if contentWidth > 0 {
                    container.containerSize = NSSize(
                        width: contentWidth,
                        height: CGFloat.greatestFiniteMagnitude
                    )
                }
            } else {
                coordinator.lastContainerWidth = 0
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
        }

        if coordinator.lastText != text {
            coordinator.lastText = text
            textView.string = text
            textView.font = Self.currentMonospacedFont()
            textView.textColor = .labelColor
            if scrollToBottomOnChange {
                let endLocation = (text as NSString).length
                textView.scrollRangeToVisible(NSRange(location: endLocation, length: 0))
            }
        }
    }

    static func dismantleNSView(_ scrollView: NSScrollView, coordinator: Coordinator) {
        coordinator.lastText = ""
        if let textView = scrollView.documentView as? NSTextView {
            textView.string = ""
        }
    }

    private static func currentMonospacedFont() -> NSFont {
        NSFont.monospacedSystemFont(
            ofSize: NSFont.preferredFont(forTextStyle: .caption1).pointSize,
            weight: .regular
        )
    }
}
