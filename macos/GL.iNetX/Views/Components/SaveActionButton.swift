import SwiftUI

@MainActor
struct SaveActionButton: View {
    let title: String
    let savingTitle: String
    let isSaving: Bool
    let isDisabled: Bool
    let action: @MainActor () async -> Void

    init(
        title: String = L10n.Common.apply,
        savingTitle: String = L10n.Common.submitting,
        isSaving: Bool,
        isDisabled: Bool = false,
        action: @escaping @MainActor () async -> Void
    ) {
        self.title = title
        self.savingTitle = savingTitle
        self.isSaving = isSaving
        self.isDisabled = isDisabled
        self.action = action
    }

    var body: some View {
        Button {
            Task {
                await action()
            }
        } label: {
            HStack(spacing: 6) {
                if isSaving {
                    ProgressView()
                        .controlSize(.small)
                }
                Text(isSaving ? savingTitle : title)
            }
        }
        .buttonStyle(.borderedProminent)
        .disabled(isSaving || isDisabled)
    }
}
