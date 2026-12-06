import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct SDK4PluginView: View {
    let entry: UIMenuEntry
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: ApplicationsM3cViewModel

    var body: some View {
        switch entry.view {
        case "momo":
            MomoPluginView(entry: entry, appViewModel: appViewModel, viewModel: viewModel)
        case "avahi-daemon":
            AvahiDaemonPluginView(entry: entry, appViewModel: appViewModel, viewModel: viewModel)
        case "udp-discovery-relay":
            UDPDiscoveryRelayPluginView(entry: entry, appViewModel: appViewModel, viewModel: viewModel)
        default:
            GenericSDK4PluginView(entry: entry, appViewModel: appViewModel, viewModel: viewModel)
                .id(entry.view)
        }
    }
}


enum SDK4PluginHelpers {
    /// Strips any `secret` query item from a Momo dashboard URL so secrets are not leaked
    /// into browser history or HTTP query logs, returning both the sanitized URL and extracted secret.
    static func extractSecretFromDashboardURL(_ url: URL) -> (sanitizedURL: URL, secret: String?) {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let items = components.queryItems, !items.isEmpty else {
            return (url, nil)
        }
        var extractedSecret: String?
        let filtered = items.filter { item in
            if item.name.lowercased() == "secret" {
                if let val = item.value, !val.isEmpty {
                    extractedSecret = val
                }
                return false
            }
            return true
        }
        guard extractedSecret != nil else { return (url, nil) }
        components.queryItems = filtered.isEmpty ? nil : filtered
        return (components.url ?? url, extractedSecret)
    }

    /// Filters large log text off the main thread by keyword and optional error/warning filter.
    nonisolated static func filterLogText(
        _ text: String,
        query: String,
        errorsOnly: Bool,
        errorKeywords: [String] = ["error", "warn", "fail", "fatal", "panic"]
    ) -> String {
        guard !text.isEmpty else { return "" }
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if !errorsOnly && trimmed.isEmpty { return text }
        return text
            .components(separatedBy: .newlines)
            .filter { line in
                if errorsOnly && !errorKeywords.contains(where: { line.localizedCaseInsensitiveContains($0) }) {
                    return false
                }
                if !trimmed.isEmpty && !line.localizedCaseInsensitiveContains(trimmed) {
                    return false
                }
                return true
            }
            .joined(separator: "\n")
    }

    @MainActor
    static func copySensitiveSecret(_ secret: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        let item = NSPasteboardItem()
        item.setString(secret, forType: .string)
        item.setData(Data(), forType: NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType"))
        item.setData(Data(), forType: NSPasteboard.PasteboardType("org.nspasteboard.TransientType"))
        pasteboard.writeObjects([item])
        let expectedChangeCount = pasteboard.changeCount
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(30))
            if NSPasteboard.general.changeCount == expectedChangeCount {
                NSPasteboard.general.clearContents()
            }
        }
    }
}
