import AppKit
import SwiftUI

/// Native macOS toolbar segmented control using `.fit` segment distribution so each tab
/// sizes proportionally to its own label instead of stretching every tab to the widest label.
struct ToolbarSegmentedPicker<SelectionValue: Hashable>: NSViewRepresentable {
    struct SegmentItem: Equatable {
        let value: SelectionValue
        let title: String
    }

    let accessibilityLabel: String
    let items: [SegmentItem]
    @Binding var selection: SelectionValue

    init(
        _ accessibilityLabel: LocalizedStringResource,
        selection: Binding<SelectionValue>,
        items: [SegmentItem]
    ) {
        self.accessibilityLabel = String(localized: accessibilityLabel)
        self._selection = selection
        self.items = items
    }

    init<Data: RandomAccessCollection>(
        _ accessibilityLabel: LocalizedStringResource,
        selection: Binding<SelectionValue>,
        data: Data,
        title: (Data.Element) -> String
    ) where Data.Element == SelectionValue {
        self.accessibilityLabel = String(localized: accessibilityLabel)
        self._selection = selection
        self.items = data.map { SegmentItem(value: $0, title: localizedDisplayString(title($0))) }
    }

    init<Data: RandomAccessCollection>(
        _ accessibilityLabel: LocalizedStringResource,
        selection: Binding<SelectionValue>,
        data: Data,
        value: (Data.Element) -> SelectionValue,
        title: (Data.Element) -> String
    ) {
        self.accessibilityLabel = String(localized: accessibilityLabel)
        self._selection = selection
        self.items = data.map { SegmentItem(value: value($0), title: localizedDisplayString(title($0))) }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(items: items, selection: $selection)
    }

    func makeNSView(context: Context) -> NSSegmentedControl {
        let control = NSSegmentedControl()
        control.trackingMode = .selectOne
        control.segmentStyle = .automatic
        control.segmentDistribution = .fit
        control.controlSize = .regular
        control.target = context.coordinator
        control.action = #selector(Coordinator.selectionChanged(_:))
        control.setContentHuggingPriority(.required, for: .horizontal)
        control.setContentHuggingPriority(.required, for: .vertical)
        control.setContentCompressionResistancePriority(.required, for: .horizontal)
        control.setContentCompressionResistancePriority(.required, for: .vertical)
        Self.configure(control, items: items, selection: selection, isEnabled: context.environment.isEnabled, accessibilityLabel: accessibilityLabel)
        return control
    }

    func updateNSView(_ nsView: NSSegmentedControl, context: Context) {
        context.coordinator.items = items
        context.coordinator.selection = $selection
        Self.configure(nsView, items: items, selection: selection, isEnabled: context.environment.isEnabled, accessibilityLabel: accessibilityLabel)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSSegmentedControl, context: Context) -> CGSize? {
        nsView.fittingSize
    }

    static func configure(
        _ control: NSSegmentedControl,
        items: [SegmentItem],
        selection: SelectionValue,
        isEnabled: Bool,
        accessibilityLabel: String
    ) {
        let needsSegmentRebuild =
            control.segmentCount != items.count
            || items.enumerated().contains { index, item in
                control.label(forSegment: index) != item.title
            }

        if needsSegmentRebuild {
            control.segmentCount = items.count
            for (index, item) in items.enumerated() {
                control.setLabel(item.title, forSegment: index)
                control.setWidth(0, forSegment: index)
            }
            control.invalidateIntrinsicContentSize()
            control.needsLayout = true
        }

        let targetIndex = items.firstIndex { $0.value == selection } ?? -1
        if control.selectedSegment != targetIndex {
            control.selectedSegment = targetIndex
        }

        if control.isEnabled != isEnabled {
            control.isEnabled = isEnabled
        }

        if control.accessibilityLabel() != accessibilityLabel {
            control.setAccessibilityLabel(accessibilityLabel)
        }
    }

    @MainActor
    final class Coordinator: NSObject {
        var items: [SegmentItem]
        var selection: Binding<SelectionValue>

        init(items: [SegmentItem], selection: Binding<SelectionValue>) {
            self.items = items
            self.selection = selection
        }

        @objc func selectionChanged(_ sender: NSSegmentedControl) {
            let index = sender.selectedSegment
            guard items.indices.contains(index) else { return }
            let newValue = items[index].value
            if selection.wrappedValue != newValue {
                selection.wrappedValue = newValue
            }
        }
    }
}
