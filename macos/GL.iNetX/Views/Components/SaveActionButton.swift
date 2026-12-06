import SwiftUI

@MainActor
struct SaveActionButton: View {
    let title: String
    let savingTitle: String
    let isSaving: Bool
    let isDisabled: Bool
    let action: @MainActor () async -> Void

    init(
        title: LocalizedStringResource = "应用",
        savingTitle: LocalizedStringResource = "正在提交...",
        isSaving: Bool,
        isDisabled: Bool = false,
        action: @escaping @MainActor () async -> Void
    ) {
        self.title = String(localized: title)
        self.savingTitle = String(localized: savingTitle)
        self.isSaving = isSaving
        self.isDisabled = isDisabled
        self.action = action
    }

    @_disfavoredOverload
    init(
        title: String,
        savingTitle: String = "正在提交...",
        isSaving: Bool,
        isDisabled: Bool = false,
        action: @escaping @MainActor () async -> Void
    ) {
        self.title = localizedDisplayString(title)
        self.savingTitle = localizedDisplayString(savingTitle)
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
