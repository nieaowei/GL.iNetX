import Foundation
import Observation
import SwiftUI

struct ToastMessage: Identifiable, Equatable, Sendable {
    enum Style: Equatable, Sendable {
        case success
        case error
        case info

        var systemImage: String {
            switch self {
            case .success:
                return "checkmark.circle.fill"
            case .error:
                return "exclamationmark.triangle.fill"
            case .info:
                return "info.circle.fill"
            }
        }

        var tint: Color {
            switch self {
            case .success:
                return .green
            case .error:
                return .red
            case .info:
                return .accentColor
            }
        }
    }

    let id: UUID
    let style: Style
    let message: String

    init(id: UUID = UUID(), style: Style, message: String) {
        self.id = id
        self.style = style
        self.message = message
    }
}

@MainActor
@Observable
final class ToastManager {
    private(set) var currentToast: ToastMessage?
    private var dismissTask: Task<Void, Never>?

    init() {}

    func showSuccess(_ message: LocalizedStringResource, duration: Duration = .seconds(3)) {
        show(String(localized: message), style: .success, duration: duration)
    }

    @_disfavoredOverload
    func showSuccess(_ message: String, duration: Duration = .seconds(3)) {
        show(localizedDisplayString(message), style: .success, duration: duration)
    }

    func showError(_ message: LocalizedStringResource, duration: Duration = .seconds(4)) {
        show(String(localized: message), style: .error, duration: duration)
    }

    @_disfavoredOverload
    func showError(_ message: String, duration: Duration = .seconds(4)) {
        show(localizedDisplayString(message), style: .error, duration: duration)
    }

    func showInfo(_ message: LocalizedStringResource, duration: Duration = .seconds(3)) {
        show(String(localized: message), style: .info, duration: duration)
    }

    @_disfavoredOverload
    func showInfo(_ message: String, duration: Duration = .seconds(3)) {
        show(localizedDisplayString(message), style: .info, duration: duration)
    }

    func dismiss() {
        dismissTask?.cancel()
        dismissTask = nil
        currentToast = nil
    }

    private func show(_ message: String, style: ToastMessage.Style, duration: Duration) {
        dismissTask?.cancel()
        let toast = ToastMessage(style: style, message: message)
        currentToast = toast

        dismissTask = Task { [weak self] in
            try? await Task.sleep(for: duration)
            guard !Task.isCancelled,
                  let self,
                  self.currentToast?.id == toast.id
            else {
                return
            }
            self.currentToast = nil
            self.dismissTask = nil
        }
    }
}
