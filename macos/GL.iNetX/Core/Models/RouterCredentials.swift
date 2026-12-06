import Foundation

/// Connection credentials persisted in macOS Keychain.
struct RouterCredentials: Codable, Equatable, Sendable, CustomStringConvertible, CustomDebugStringConvertible {
    var host: String
    var useHTTPS: Bool
    var username: String
    var password: String

    var description: String {
        "RouterCredentials(host: \(host), useHTTPS: \(useHTTPS), username: \(username), password: [REDACTED])"
    }

    var debugDescription: String {
        description
    }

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

    /// Normalizes user-supplied host/URL into `<scheme>://<host>[:port]` (with any `/rpc` or trailing `/` stripped).
    var baseURL: URL? {
        normalizedBaseComponents?.url
    }

    /// Normalizes user-supplied host/URL into `<scheme>://<host>[:port]/rpc`.
    var rpcURL: URL? {
        endpointURL(path: "/rpc")
    }

    /// Builds an endpoint URL under the router base URL (e.g. `/upload`, `/download`, `/control/stats`).
    func endpointURL(path: String, queryItems: [URLQueryItem] = []) -> URL? {
        guard var components = normalizedBaseComponents else { return nil }
        let normalizedPath = path.hasPrefix("/") ? path : "/\(path)"
        components.path = "\(components.path)\(normalizedPath)"
        if !queryItems.isEmpty {
            components.queryItems = queryItems
        }
        return components.url
    }

    /// Builds a WebSocket URL (`ws://` or `wss://`) under the router base URL (e.g. `/ws?sid=...`).
    func webSocketURL(path: String = "/ws", queryItems: [URLQueryItem] = []) -> URL? {
        guard var components = normalizedBaseComponents else { return nil }
        let currentScheme = (components.scheme ?? (useHTTPS ? "https" : "http")).lowercased()
        switch currentScheme {
        case "https", "wss":
            components.scheme = "wss"
        default:
            components.scheme = "ws"
        }
        let normalizedPath = path.hasPrefix("/") ? path : "/\(path)"
        components.path = "\(components.path)\(normalizedPath)"
        if !queryItems.isEmpty {
            components.queryItems = queryItems
        }
        return components.url
    }

    /// Builds the LuCI base URL (`/cgi-bin/luci/`) using the specified HTTPS flag and optional port.
    func luciBaseURL(useHTTPS: Bool, port: Int? = nil) -> URL? {
        luciBaseURL(scheme: useHTTPS ? "https" : "http", port: port)
    }

    /// Builds the LuCI base URL (`/cgi-bin/luci/`) using the specified scheme and optional port.
    func luciBaseURL(scheme: String, port: Int? = nil) -> URL? {
        let normalizedScheme = scheme.lowercased()
        guard normalizedScheme == "http" || normalizedScheme == "https" else {
            return nil
        }
        guard var components = normalizedBaseComponents else { return nil }
        components.scheme = normalizedScheme
        components.port = (port ?? 0) > 0 ? port : nil
        components.path = "/cgi-bin/luci/"
        return components.url
    }

    private var normalizedBaseComponents: URLComponents? {
        let trimmed = host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let lowerTrimmed = trimmed.lowercased()
        let candidate: String
        if lowerTrimmed.hasPrefix("http://") || lowerTrimmed.hasPrefix("https://") {
            candidate = trimmed
        } else {
            let scheme = useHTTPS ? "https" : "http"
            let hostSegment: String
            let pathSegment: String
            if let slashIndex = trimmed.firstIndex(of: "/") {
                hostSegment = String(trimmed[..<slashIndex])
                pathSegment = String(trimmed[slashIndex...])
            } else {
                hostSegment = trimmed
                pathSegment = ""
            }

            let normalizedHost: String
            // Wrap bare IPv6 literals (e.g. "fd00::1", "::1", or "fe80::1%en0") in brackets
            // and percent-encode any unescaped zone separator per RFC 6874.
            if hostSegment.filter({ $0 == ":" }).count >= 2 && !hostSegment.hasPrefix("[") {
                let encodedIPv6: String
                if let percentIndex = hostSegment.firstIndex(of: "%") {
                    let afterPercent = hostSegment[hostSegment.index(after: percentIndex)...]
                    if afterPercent.hasPrefix("25") {
                        encodedIPv6 = hostSegment
                    } else {
                        encodedIPv6 = "\(hostSegment[..<percentIndex])%25\(afterPercent)"
                    }
                } else {
                    encodedIPv6 = hostSegment
                }
                normalizedHost = "[\(encodedIPv6)]"
            } else {
                normalizedHost = hostSegment
            }
            candidate = "\(scheme)://\(normalizedHost)\(pathSegment)"
        }

        guard var components = URLComponents(string: candidate),
              let parsedHost = components.host,
              !parsedHost.isEmpty,
              components.user == nil,
              components.password == nil
        else {
            return nil
        }

        components.query = nil
        components.fragment = nil

        var normalizedPath = components.path
        while normalizedPath.hasSuffix("/") {
            normalizedPath.removeLast()
        }
        if normalizedPath.hasSuffix("/rpc") {
            normalizedPath.removeLast(4)
            while normalizedPath.hasSuffix("/") {
                normalizedPath.removeLast()
            }
        }
        components.path = normalizedPath
        return components
    }
}
