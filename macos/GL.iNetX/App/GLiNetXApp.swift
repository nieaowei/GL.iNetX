import AppKit
import Foundation
import SwiftUI

extension Notification.Name {
    static let glFocusSidebarSearch = Notification.Name("glFocusSidebarSearch")
}

enum UnsavedChangesPromptAction: Equatable, Sendable {
    case closeWindow
    case quitApplication

    var confirmButtonTitle: String {
        switch self {
        case .closeWindow:
            return L10n.App.discardClose
        case .quitApplication:
            return L10n.App.discardQuit
        }
    }

    var messageSuffix: String {
        switch self {
        case .closeWindow:
            return L10n.App.closingWindowWillDiscardThese
        case .quitApplication:
            return L10n.App.quittingAppWillDiscardThese
        }
    }
}

@MainActor
final class AppLifecycleDelegate: NSObject, NSApplicationDelegate {
    weak var viewModel: RouterAppViewModel?
    var confirmDiscardHandler: (@MainActor (_ pageTitle: String, _ action: UnsavedChangesPromptAction) -> Bool)?

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let viewModel, let pageTitle = viewModel.unsavedChangesPageTitle else {
            return .terminateNow
        }
        if promptDiscardUnsavedChanges(pageTitle: pageTitle, action: .quitApplication) {
            viewModel.clearUnsavedChanges()
            return .terminateNow
        }
        return .terminateCancel
    }

    func shouldAllowWindowClose() -> Bool {
        guard let viewModel, let pageTitle = viewModel.unsavedChangesPageTitle else {
            return true
        }
        if promptDiscardUnsavedChanges(pageTitle: pageTitle, action: .closeWindow) {
            viewModel.clearUnsavedChanges()
            return true
        }
        return false
    }

    func promptDiscardUnsavedChanges(
        pageTitle: String,
        action: UnsavedChangesPromptAction
    ) -> Bool {
        if let confirmDiscardHandler {
            return confirmDiscardHandler(pageTitle, action)
        }
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = L10n.App.discardUnsavedChanges
        let resolvedTitle = pageTitle
        alert.informativeText = L10n.App.hasUnsavedChanges(resolvedTitle, action.messageSuffix)
        alert.addButton(withTitle: action.confirmButtonTitle)
        alert.addButton(withTitle: L10n.App.continueEditing)
        if let discardButton = alert.buttons.first {
            discardButton.hasDestructiveAction = true
        }
        return alert.runModal() == .alertFirstButtonReturn
    }
}

/// Forwarding `NSWindowDelegate` wrapper that guards window close against unsaved changes
/// without interfering with SwiftUI's own window delegate callbacks.
@MainActor
final class WindowCloseGuardDelegate: NSObject, NSWindowDelegate {
    // AppKit invokes NSObject delegate forwarding hooks (`responds(to:)` / `forwardingTarget(for:)`)
    // synchronously on the main thread; guarded by `Thread.isMainThread` + `MainActor.assumeIsolated`.
    weak var originalDelegate: (any NSWindowDelegate)?
    private let shouldAllowClose: @MainActor () -> Bool

    init(
        originalDelegate: (any NSWindowDelegate)?,
        shouldAllowClose: @escaping @MainActor () -> Bool
    ) {
        self.originalDelegate = originalDelegate
        self.shouldAllowClose = shouldAllowClose
        super.init()
    }

    nonisolated override func responds(to aSelector: Selector!) -> Bool {
        if super.responds(to: aSelector) {
            return true
        }
        guard Thread.isMainThread else { return false }
        return MainActor.assumeIsolated {
            originalDelegate?.responds(to: aSelector) ?? false
        }
    }

    nonisolated override func forwardingTarget(for aSelector: Selector!) -> Any? {
        struct UncheckedTargetBox: @unchecked Sendable {
            let value: Any?
        }
        if Thread.isMainThread {
            let box = MainActor.assumeIsolated { () -> UncheckedTargetBox in
                guard let delegate = originalDelegate, delegate.responds(to: aSelector) else {
                    return UncheckedTargetBox(value: nil)
                }
                return UncheckedTargetBox(value: delegate)
            }
            if let target = box.value {
                return target
            }
        }
        return super.forwardingTarget(for: aSelector)
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard shouldAllowClose() else {
            return false
        }
        return originalDelegate?.windowShouldClose?(sender) ?? true
    }
}

private struct WindowCloseGuardView: NSViewRepresentable {
    let lifecycleDelegate: AppLifecycleDelegate
    let viewModel: RouterAppViewModel

    final class Coordinator {
        weak var attachedWindow: NSWindow?
        var guardDelegate: WindowCloseGuardDelegate?

        @MainActor
        func attach(to window: NSWindow?, lifecycleDelegate: AppLifecycleDelegate) {
            guard let window else { return }
            if attachedWindow === window, window.delegate === guardDelegate {
                return
            }
            detach()
            let existing = window.delegate
            let wrapper = WindowCloseGuardDelegate(
                originalDelegate: existing === guardDelegate ? nil : existing,
                shouldAllowClose: { [weak lifecycleDelegate] in
                    lifecycleDelegate?.shouldAllowWindowClose() ?? true
                }
            )
            window.delegate = wrapper
            attachedWindow = window
            guardDelegate = wrapper
        }

        @MainActor
        func detach() {
            if let window = attachedWindow,
               let guardDelegate,
               window.delegate === guardDelegate {
                window.delegate = guardDelegate.originalDelegate
            }
            attachedWindow = nil
            guardDelegate = nil
        }
    }

    final class TrackingView: NSView {
        var onWindowChange: (@MainActor (NSWindow?) -> Void)?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            let currentWindow = window
            Task { @MainActor [weak self] in
                self?.onWindowChange?(currentWindow)
            }
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> TrackingView {
        lifecycleDelegate.viewModel = viewModel
        let view = TrackingView()
        let coordinator = context.coordinator
        view.onWindowChange = { [weak lifecycleDelegate] window in
            guard let lifecycleDelegate else { return }
            coordinator.attach(to: window, lifecycleDelegate: lifecycleDelegate)
        }
        return view
    }

    func updateNSView(_ nsView: TrackingView, context: Context) {
        lifecycleDelegate.viewModel = viewModel
        context.coordinator.attach(to: nsView.window, lifecycleDelegate: lifecycleDelegate)
    }

    static func dismantleNSView(_ nsView: TrackingView, coordinator: Coordinator) {
        coordinator.detach()
    }
}

#if DEBUG
private struct XCTestNoOpCredentialsStore: CredentialsStoring {
    func save(_ credentials: RouterCredentials) throws {}
    func load() throws -> RouterCredentials? { nil }
    func delete() throws {}
}
#endif

@main
struct GLiNetXApp: App {
    @NSApplicationDelegateAdaptor(AppLifecycleDelegate.self) private var appDelegate
    @State private var viewModel: RouterAppViewModel
    @Environment(\.openWindow) private var openWindow

    init() {
        RPCClient.cleanupStaleUploadTempFiles()
#if DEBUG
        let store: any CredentialsStoring = KeychainStore.isRunningXCTest
            ? XCTestNoOpCredentialsStore()
            : KeychainStore()
#else
        let store: any CredentialsStoring = KeychainStore()
#endif
        _viewModel = State(initialValue: RouterAppViewModel(keychain: store))
    }

    var body: some Scene {
        Window(L10n.verbatim("GL.iNetX"), id: "main") {
            ContentView(viewModel: viewModel)
                .frame(minWidth: 840, minHeight: 560)
                .background(WindowCloseGuardView(lifecycleDelegate: appDelegate, viewModel: viewModel))
        }
        .defaultSize(width: 1120, height: 740)
        .commands {
            CommandGroup(replacing: .appSettings) {
                Button(L10n.App.connectionSettings) {
                    openWindow(id: "main")
                    viewModel.requestNavigation(to: .connectionSettings)
                }
                .keyboardShortcut(",", modifiers: .command)
            }

            CommandMenu(L10n.App.navigate) {
                Button(L10n.Common.systemOverview) {
                    openWindow(id: "main")
                    viewModel.requestNavigation(to: .overview)
                }
                .keyboardShortcut("1", modifiers: .command)

                Button(L10n.App.searchSidebarFeatures) {
                    openWindow(id: "main")
                    NotificationCenter.default.post(name: .glFocusSidebarSearch, object: nil)
                }
                .keyboardShortcut("k", modifiers: .command)

                Divider()

                Button(L10n.App.refreshSystemStatus) {
                    Task {
                        await viewModel.refreshSystemStatus()
                    }
                }
                .keyboardShortcut("r", modifiers: .command)
                .disabled(!viewModel.connectionState.isConnected || viewModel.isRefreshing)
            }
        }
    }
}
