import AppKit
import SwiftUI

struct ToastBannerView: View {
    let toast: ToastMessage
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: toast.style.systemImage)
                .font(.body.weight(.semibold))
                .foregroundStyle(toast.style.tint)

            Text(toast.message)
                .font(.callout)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 8)

            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.Common.dismissNotification)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: 420)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(toast.style.tint.opacity(0.35), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.12), radius: 8, y: 4)
    }
}

private struct ToastOverlayHostView: View {
    let manager: ToastManager

    var body: some View {
        ZStack(alignment: .topTrailing) {
            if let toast = manager.currentToast {
                ToastBannerView(toast: toast) {
                    manager.dismiss()
                }
                .padding(.top, 12)
                .padding(.trailing, 16)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.spring(duration: 0.25), value: manager.currentToast)
        .onChange(of: manager.currentToast) { _, newToast in
            guard let message = newToast?.message, !message.isEmpty else { return }
            NSAccessibility.post(
                element: NSApp as Any,
                notification: .announcementRequested,
                userInfo: [
                    .announcement: message,
                    .priority: NSAccessibilityPriorityLevel.high.rawValue
                ]
            )
        }
    }
}

struct ToastOverlayModifier: ViewModifier {
    let manager: ToastManager

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .topTrailing) {
                ToastOverlayHostView(manager: manager)
            }
    }
}

extension View {
    func toastOverlay(manager: ToastManager) -> some View {
        modifier(ToastOverlayModifier(manager: manager))
    }
}
