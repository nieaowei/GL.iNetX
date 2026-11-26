import Foundation

/// Connection credentials persisted in macOS Keychain.
struct RouterCredentials: Codable, Equatable, Sendable {
    var host: String
    var useHTTPS: Bool
    var username: String
    var password: String

    init(
        host: String = "192.168.8.1",
        useHTTPS: Bool = false,
        username: String = "root",
        password: String = ""
    ) {
        self.host = host
        self.useHTTPS = useHTTPS
        self.username = username
        self.password = password
    }

    /// Normalizes user-supplied host/URL into `<scheme>://<host>[:port]/rpc`.
    var rpcURL: URL? {
        let trimmed = host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let candidate: String
        if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") {
            candidate = trimmed
        } else {
            let scheme = useHTTPS ? "https" : "http"
            candidate = "\(scheme)://\(trimmed)"
        }

        guard var components = URLComponents(string: candidate),
              let parsedHost = components.host,
              !parsedHost.isEmpty
        else {
            return nil
        }

        if components.path.isEmpty || components.path == "/" {
            components.path = "/rpc"
        } else if !components.path.hasSuffix("/rpc") {
            components.path = components.path.hasSuffix("/")
                ? "\(components.path)rpc"
                : "\(components.path)/rpc"
        }
        components.query = nil
        components.fragment = nil
        return components.url
    }
}
