import Foundation

enum RPCError: LocalizedError, Equatable, Sendable {
    case invalidURL(String)
    case notConfigured
    case httpError(statusCode: Int)
    case invalidResponse
    case decodingError(String)
    case accessDenied
    case loginRateLimited(waitSeconds: Int?)
    case rpcError(code: Int, message: String)
    case apiError(code: Int, message: String)
    case unsupportedCryptAlgorithm(Int)
    case networkError(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL(let raw):
            return L10n.Connection.RPC.invalidRouterAddress(raw)
        case .notConfigured:
            return L10n.Connection.RPC.routerConnectionDetailsNotConfigured
        case .httpError(let statusCode):
            switch statusCode {
            case 413:
                return L10n.Connection.RPC.uploadedFileTooLargeExceeds
            case 507:
                return L10n.Connection.RPC.insufficientRouterMemoryReceiveFile
            default:
                return L10n.Connection.RPC.routerReturnedHttpError(String(statusCode))
            }
        case .invalidResponse:
            return L10n.Connection.RPC.routerReturnedInvalidJsonRpc
        case .decodingError(let detail):
            return L10n.Connection.RPC.failedToParseResponseData(detail)
        case .accessDenied:
            return L10n.Connection.RPC.authenticationFailedSessionExpiredAccess
        case .loginRateLimited(let wait):
            if let wait {
                return L10n.Connection.RPC.tooManyFailedLoginAttemptsTryAgainSeconds(wait)
            }
            return L10n.Connection.RPC.tooManyFailedLoginAttempts
        case .rpcError(let code, let message):
            return L10n.Connection.RPC.rpcError(String(code), message)
        case .apiError(let code, let message):
            return L10n.Connection.RPC.apiError(String(code), message)
        case .unsupportedCryptAlgorithm(let alg):
            return L10n.Connection.RPC.unsupportedPasswordEncryptionAlgorithm(String(alg))
        case .networkError(let detail):
            return L10n.Connection.RPC.networkRequestFailed(detail)
        }
    }
}

/// URLSessionDelegate that trusts self-signed certificates on the configured local/LAN router host
/// and preserves POST method + body across same-host HTTP -> HTTPS redirects while blocking
/// cross-host redirects and HTTPS -> HTTP downgrades.
final class LANTrustDelegate: NSObject, URLSessionDelegate, URLSessionTaskDelegate, @unchecked Sendable {
    private let lock = NSLock()
    private var _allowedHost: String?

    init(allowedHost: String? = nil) {
        self._allowedHost = Self.normalizeHost(allowedHost)
        super.init()
    }

    var allowedHost: String? {
        get { lock.withLock { _allowedHost } }
        set { lock.withLock { _allowedHost = Self.normalizeHost(newValue) } }
    }

    static func normalizeHost(_ host: String?) -> String? {
        guard let host else { return nil }
        let trimmed = host.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return nil }
        if trimmed.hasPrefix("[") && trimmed.hasSuffix("]") && trimmed.count > 2 {
            return String(trimmed.dropFirst().dropLast())
        }
        return trimmed
    }

    static func handleAuthenticationChallenge(
        _ challenge: URLAuthenticationChallenge,
        allowedHost: String? = nil,
        pinStore: RouterCertificatePinStore = .shared,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        let space = challenge.protectionSpace
        guard space.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              let serverTrust = space.serverTrust,
              isLocalOrLANHost(space.host)
        else {
            completionHandler(.performDefaultHandling, nil)
            return
        }

        if let expectedHost = normalizeHost(allowedHost),
           normalizeHost(space.host) != expectedHost {
            completionHandler(.performDefaultHandling, nil)
            return
        }

        // Enforce Trust-On-First-Use (TOFU) leaf certificate fingerprint pinning per (host, port).
        let effectivePort = space.port > 0 ? space.port : 443
        if let fingerprint = RouterCertificatePinStore.sha256Fingerprint(of: serverTrust) {
            switch pinStore.evaluate(host: space.host, port: effectivePort, fingerprint: fingerprint) {
            case .trustedFirstUse, .matched:
                completionHandler(.useCredential, URLCredential(trust: serverTrust))
            case .mismatch(let host, let expected, let actual):
                let event = CertificateMismatchEvent(
                    host: host,
                    port: effectivePort,
                    expectedFingerprint: expected,
                    actualFingerprint: actual
                )
                DispatchQueue.main.async {
                    NotificationCenter.default.post(name: .glRouterCertificateMismatch, object: event)
                }
                completionHandler(.cancelAuthenticationChallenge, nil)
            }
            return
        }

        // Fail closed if the leaf certificate fingerprint cannot be extracted for TOFU pinning.
        completionHandler(.performDefaultHandling, nil)
    }

    func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        Self.handleAuthenticationChallenge(
            challenge,
            allowedHost: allowedHost,
            completionHandler: completionHandler
        )
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        guard let originalRequest = task.originalRequest,
              let originalURL = originalRequest.url,
              let targetURL = request.url,
              let originalHost = Self.normalizeHost(originalURL.host),
              let targetHost = Self.normalizeHost(targetURL.host),
              let targetScheme = targetURL.scheme?.lowercased(),
              targetScheme == "http" || targetScheme == "https"
        else {
            completionHandler(nil)
            return
        }

        // Never follow cross-host redirects (prevents credential, Cookie, and POST body exfiltration).
        guard targetHost == originalHost else {
            completionHandler(nil)
            return
        }

        // Never downgrade HTTPS -> HTTP on redirect.
        let originalScheme = originalURL.scheme?.lowercased()
        if originalScheme == "https" && targetScheme != "https" {
            completionHandler(nil)
            return
        }

        guard originalRequest.httpMethod == "POST" else {
            completionHandler(request)
            return
        }

        var preserved = request
        preserved.httpMethod = "POST"
        if let httpBody = originalRequest.httpBody {
            preserved.httpBody = httpBody
        }
        if let contentType = originalRequest.value(forHTTPHeaderField: "Content-Type") {
            preserved.setValue(contentType, forHTTPHeaderField: "Content-Type")
        }
        if let accept = originalRequest.value(forHTTPHeaderField: "Accept") {
            preserved.setValue(accept, forHTTPHeaderField: "Accept")
        }
        completionHandler(preserved)
    }

    static func isLocalOrLANHost(_ host: String) -> Bool {
        let trimmedWhitespace = host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedWhitespace.isEmpty, !trimmedWhitespace.utf8.contains(0) else {
            return false
        }

        let hasOuterBrackets = trimmedWhitespace.hasPrefix("[") && trimmedWhitespace.hasSuffix("]")
        let unbracketed: String
        if hasOuterBrackets {
            guard trimmedWhitespace.count > 2 else { return false }
            unbracketed = String(trimmedWhitespace.dropFirst().dropLast())
        } else {
            guard !trimmedWhitespace.contains("[") && !trimmedWhitespace.contains("]") else {
                return false
            }
            unbracketed = trimmedWhitespace
        }

        let lower = unbracketed.lowercased()

        // Bracketed hosts must strictly be valid IPv6 literals.
        if !hasOuterBrackets {
            if lower == "localhost" {
                return true
            }
            if ((lower.hasSuffix(".local") && lower.count > 6) || (lower.hasSuffix(".lan") && lower.count > 4)),
               !lower.hasPrefix("."),
               !lower.contains(".."),
               !lower.contains(":") {
                return true
            }
        }

        // IPv6 loopback / unique-local / link-local (stripping optional %zone or %25zone)
        if unbracketed.contains(":") {
            let ipPart: String
            if let percentIndex = unbracketed.firstIndex(of: "%") {
                ipPart = String(unbracketed[..<percentIndex])
                let rawZone = String(unbracketed[unbracketed.index(after: percentIndex)...])
                let zoneID = rawZone.hasPrefix("25") ? String(rawZone.dropFirst(2)) : rawZone
                guard !zoneID.isEmpty,
                      zoneID.allSatisfy({ ch in
                          ch.isASCII && (ch.isLetter || ch.isNumber || ch == "-" || ch == "_" || ch == ".")
                      })
                else {
                    return false
                }
            } else {
                ipPart = unbracketed
            }

            var addr6 = in6_addr()
            guard !ipPart.isEmpty, inet_pton(AF_INET6, ipPart, &addr6) == 1 else {
                return false
            }

            return withUnsafeBytes(of: addr6) { bytes in
                guard bytes.count == 16 else { return false }
                let isLoopback = bytes.prefix(15).allSatisfy { $0 == 0 } && bytes[15] == 1
                let isULA = (bytes[0] & 0xfe) == 0xfc
                let isLinkLocal = bytes[0] == 0xfe && (bytes[1] & 0xc0) == 0x80
                return isLoopback || isULA || isLinkLocal
            }
        }

        guard !hasOuterBrackets else {
            return false
        }

        // IPv4 private / link-local / loopback / CGNAT ranges (strictly 4 ASCII decimal octets)
        let rawParts = lower.split(separator: ".", omittingEmptySubsequences: false)
        guard rawParts.count == 4,
              rawParts.allSatisfy({ segment in
                  !segment.isEmpty
                      && (segment.count == 1 || !segment.hasPrefix("0"))
                      && segment.allSatisfy { $0 >= "0" && $0 <= "9" }
              })
        else {
            return false
        }
        let parts = rawParts.compactMap { UInt8($0) }
        guard parts.count == 4 else { return false }

        switch (parts[0], parts[1]) {
        case (10, _):
            return true
        case (127, _):
            return true
        case (169, 254):
            return true
        case (172, 16...31):
            return true
        case (192, 168):
            return true
        case (100, 64...127): // CGNAT / Tailscale
            return true
        default:
            return false
        }
    }
}

/// Stateless per-task delegate for LuCI login POST requests: stops 302 redirects so
/// `Set-Cookie` (`sysauth_*`) headers are captured directly while preserving host-scoped LAN TLS trust.
private final class LuCIRedirectStoppingDelegate: NSObject, URLSessionTaskDelegate, Sendable {
    private let allowedHost: String?

    init(allowedHost: String?) {
        self.allowedHost = allowedHost
        super.init()
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        LANTrustDelegate.handleAuthenticationChallenge(
            challenge,
            allowedHost: allowedHost,
            completionHandler: completionHandler
        )
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }
}

/// Stateless per-task delegate for streaming file uploads (`session.upload(for:fromFile:)`):
/// stops HTTP redirects so `RPCClient` can validate the target URL and re-issue the file upload
/// from disk (preventing URLSession from dropping the file body to 0 bytes on 301/302/303),
/// while letting the session-level delegate handle TLS authentication challenges.
private final class UploadRedirectStoppingDelegate: NSObject, URLSessionTaskDelegate, Sendable {
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }
}

/// Empty JSON object `{}` for parameterless RPC methods.
struct EmptyRPCParams: Encodable, Sendable {
    init() {}
}

/// Generic async/await JSON-RPC 2.0 client for GL.iNet 4.x `/rpc`.
actor RPCClient {
    private let session: URLSession
    private let ownsSession: Bool
    private let trustDelegate: LANTrustDelegate?
    private let jsonEncoder = JSONEncoder()
    private let jsonDecoder = JSONDecoder()
    private var credentials: RouterCredentials?
    private var sid: String?
    private var nextRequestID: Int = 1
    private var activeLoginTask: Task<String, Error>?
    private var activeLoginCredentials: RouterCredentials?
    private var loginGeneration: UInt64 = 0
    private var sessionEpoch: UInt64 = 0
    private var upgradedToHTTPS: Bool = false
    private var upgradedHTTPSPort: Int?

    init(session: URLSession? = nil) {
        if let session {
            self.session = session
            self.ownsSession = false
            self.trustDelegate = session.delegate as? LANTrustDelegate
        } else {
            let config = URLSessionConfiguration.ephemeral
            config.timeoutIntervalForRequest = 10
            config.timeoutIntervalForResource = 300
            config.httpShouldSetCookies = false
            config.httpCookieAcceptPolicy = .never
            let delegate = LANTrustDelegate()
            self.trustDelegate = delegate
            self.session = URLSession(configuration: config, delegate: delegate, delegateQueue: nil)
            self.ownsSession = true
        }
    }

    deinit {
        if ownsSession {
            session.invalidateAndCancel()
        }
    }

    var currentSID: String? {
        sid
    }

    var currentCredentials: RouterCredentials? {
        credentials
    }

    func configure(credentials: RouterCredentials) {
        if self.credentials != credentials {
            self.credentials = credentials
            self.sid = nil
            self.sessionEpoch &+= 1
            self.upgradedToHTTPS = false
            self.upgradedHTTPSPort = nil
            trustDelegate?.allowedHost = credentials.baseURL?.host
            if activeLoginCredentials != credentials {
                loginGeneration &+= 1
                activeLoginTask?.cancel()
                activeLoginTask = nil
                activeLoginCredentials = nil
            }
        }
    }

    func disconnect() {
        sessionEpoch &+= 1
        loginGeneration &+= 1
        activeLoginTask?.cancel()
        activeLoginTask = nil
        activeLoginCredentials = nil
        sid = nil
        upgradedToHTTPS = false
        upgradedHTTPSPort = nil
        trustDelegate?.allowedHost = nil
    }

    /// Executes the GL.iNet 4.x `challenge` -> `login` flow and caches the resulting `sid`.
    @discardableResult
    func login(credentials: RouterCredentials) async throws -> String {
        if activeLoginTask != nil && activeLoginCredentials != credentials {
            loginGeneration &+= 1
            activeLoginTask?.cancel()
            activeLoginTask = nil
            activeLoginCredentials = nil
        }
        if self.credentials != credentials {
            sessionEpoch &+= 1
            upgradedToHTTPS = false
            upgradedHTTPSPort = nil
        }
        self.credentials = credentials
        self.sid = nil
        trustDelegate?.allowedHost = credentials.baseURL?.host
        return try await performCoalescedLogin(credentials: credentials)
    }

    /// Calls a GL.iNet JSON-RPC `call` method with automatic `sid` injection and transparent
    /// silent re-login if the router reports an expired session (`Access denied` / `-32000`).
    func call<Params: Encodable & Sendable, Result: Decodable & Sendable>(
        module: String,
        method: String,
        params: Params,
        timeoutInterval: TimeInterval? = nil
    ) async throws -> Result {
        try await callInternal(
            module: module,
            method: method,
            params: params,
            timeoutInterval: timeoutInterval,
            allowNullResult: false,
            allowRetry: true
        )
    }

    func call<Result: Decodable & Sendable>(
        module: String,
        method: String,
        timeoutInterval: TimeInterval? = nil
    ) async throws -> Result {
        try await callInternal(
            module: module,
            method: method,
            params: EmptyRPCParams(),
            timeoutInterval: timeoutInterval,
            allowNullResult: false,
            allowRetry: true
        )
    }

    /// Calls a mutating JSON-RPC `call` method tolerating `{}`, `[]`, or `null` results while
    /// still checking `APIErrorEnvelope` (`err_code` / `err_msg`) and supporting `-32000` retry.
    func callVoid<Params: Encodable & Sendable>(
        module: String,
        method: String,
        params: Params,
        timeoutInterval: TimeInterval? = nil
    ) async throws {
        let _: EmptyRPCResult = try await callInternal(
            module: module,
            method: method,
            params: params,
            timeoutInterval: timeoutInterval,
            allowNullResult: true,
            allowRetry: true
        )
    }

    func callVoid(
        module: String,
        method: String,
        timeoutInterval: TimeInterval? = nil
    ) async throws {
        let _: EmptyRPCResult = try await callInternal(
            module: module,
            method: method,
            params: EmptyRPCParams(),
            timeoutInterval: timeoutInterval,
            allowNullResult: true,
            allowRetry: true
        )
    }

    // MARK: - Typed System Convenience APIs

    func getSystemInfo() async throws -> SystemInfoResponse {
        try await call(module: "system", method: "get_info")
    }

    func getSystemStatus() async throws -> SystemStatusResponse {
        try await call(module: "system", method: "get_status")
    }

    func getSystemLoad() async throws -> SystemLoadResponse {
        try await call(module: "system", method: "get_load")
    }

    func getMenuList() async throws -> UIMenuListResponse {
        try await call(module: "ui", method: "get_menu_list")
    }

    // MARK: - File Upload / Download, Raw HTTP & LuCI Cookie Auth

    /// Uploads a local file to `remotePath` (e.g. `"/tmp/firmware.img"`) via `POST /upload`
    /// using off-actor chunked streaming into a temporary multipart file to avoid blocking the actor
    /// or spiking RAM on large firmware images.
    func upload(
        toRemotePath remotePath: String,
        fileURL: URL,
        timeoutInterval: TimeInterval = 180
    ) async throws {
        try await uploadFileInternal(
            toRemotePath: remotePath,
            fileURL: fileURL,
            timeoutInterval: timeoutInterval,
            allowRetry: true
        )
    }

    /// Uploads raw `Data` as a multipart file to `remotePath` via `POST /upload`.
    func uploadData(
        toRemotePath remotePath: String,
        filename: String,
        data: Data,
        timeoutInterval: TimeInterval = 60
    ) async throws {
        try await uploadDataInternal(
            toRemotePath: remotePath,
            filename: filename,
            data: data,
            timeoutInterval: timeoutInterval,
            allowRetry: true
        )
    }

    /// Downloads a file from the router via `POST /download`.
    func download(
        remotePath: String,
        filename: String,
        deleteAfter: Bool = false,
        timeoutInterval: TimeInterval = 60
    ) async throws -> Data {
        try await downloadInternal(
            remotePath: remotePath,
            filename: filename,
            deleteAfter: deleteAfter,
            timeoutInterval: timeoutInterval,
            allowRetry: true
        )
    }

    /// Performs an authenticated HTTP GET request against a router HTTP endpoint (e.g. `/control/stats`).
    func getRawHTTP(
        path: String,
        queryItems: [URLQueryItem] = [],
        timeoutInterval: TimeInterval = 15
    ) async throws -> Data {
        try await getRawHTTPInternal(
            path: path,
            queryItems: queryItems,
            timeoutInterval: timeoutInterval,
            allowRetry: true
        )
    }

    /// Unauthenticated reachability probe against `/ping.svg?_t=<ms>` using the sole `session`,
    /// safe to call mid-reboot or right after password change without triggering `challenge`/`login`.
    func pingRouter(timeoutInterval: TimeInterval = 5) async -> Bool {
        guard let credentials else {
            return false
        }
        let timestampMs = Int(Date().timeIntervalSince1970 * 1000)
        guard let url = try? resolvedEndpointURL(
            credentials: credentials,
            path: "/ping.svg",
            queryItems: [URLQueryItem(name: "_t", value: "\(timestampMs)")]
        ) else {
            return false
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = timeoutInterval

        do {
            let (_, urlResponse) = try await session.data(for: request)
            guard let httpResponse = urlResponse as? HTTPURLResponse else {
                return false
            }
            recordObservedHTTPSUpgradeIfNeeded(credentials: credentials, requestedURL: url, response: httpResponse)
            return (200...299).contains(httpResponse.statusCode)
        } catch {
            return false
        }
    }

    /// Subscribes to a router WebSocket push topic (`/ws?sid=<sid>`) using the sole `URLSession`.
    /// Sends `{"cmd":"subscribe","name":"<topic>"}`, yields incoming JSON payload `Data` for `topic`,
    /// retries once on initial HTTP 401/403 auth failure, and sends `{"cmd":"unsubscribe","name":"<topic>"}`
    /// + normal closure on stream termination.
    func subscribeWebSocketTopic(_ topic: String) async throws -> AsyncThrowingStream<Data, Error> {
        try await subscribeWebSocketTopicInternal(topic, allowRetry: true)
    }

    private func subscribeWebSocketTopicInternal(
        _ topic: String,
        allowRetry: Bool
    ) async throws -> AsyncThrowingStream<Data, Error> {
        guard let credentials else {
            throw RPCError.notConfigured
        }
        let capturedEpoch = sessionEpoch

        let token = try await ensureSession(credentials: credentials)
        guard let wsURL = credentials.webSocketURL(
            path: "/ws",
            queryItems: [URLQueryItem(name: "sid", value: token)]
        ) else {
            throw RPCError.invalidURL(credentials.host)
        }

        let subscribePayload = try Self.encodeWebSocketCommand(cmd: "subscribe", name: topic)
        let unsubscribePayload = try Self.encodeWebSocketCommand(cmd: "unsubscribe", name: topic)

        let task = session.webSocketTask(with: wsURL)
        task.resume()

        do {
            try await task.send(.string(subscribePayload))
        } catch {
            let statusCode = (task.response as? HTTPURLResponse)?.statusCode
            task.cancel(with: .abnormalClosure, reason: nil)
            if error is CancellationError || (error as? URLError)?.code == .cancelled || Task.isCancelled {
                throw CancellationError()
            }
            if allowRetry && (statusCode == 401 || statusCode == 403) {
                _ = try await refreshSessionIfNeeded(
                    failedToken: token,
                    credentials: credentials,
                    epoch: capturedEpoch
                )
                return try await subscribeWebSocketTopicInternal(topic, allowRetry: false)
            }
            throw RPCError.networkError(Self.sanitizeSensitiveTokens(in: error.localizedDescription))
        }

        let box = WebSocketSubscriptionBox(task: task, unsubscribePayload: unsubscribePayload)

        return AsyncThrowingStream { continuation in
            let receiveTask = Task {
                defer {
                    box.terminate()
                }

                while !Task.isCancelled {
                    do {
                        let message = try await task.receive()
                        let rawData: Data
                        switch message {
                        case .string(let text):
                            rawData = Data(text.utf8)
                        case .data(let data):
                            rawData = data
                        @unknown default:
                            continue
                        }

                        if let payload = Self.extractWebSocketTopicPayload(from: rawData, expectedTopic: topic) {
                            continuation.yield(payload)
                        }
                    } catch {
                        if Task.isCancelled || box.isTerminated || error is CancellationError || (error as? URLError)?.code == .cancelled {
                            continuation.finish()
                        } else {
                            continuation.finish(
                                throwing: RPCError.networkError(Self.sanitizeSensitiveTokens(in: error.localizedDescription))
                            )
                        }
                        return
                    }
                }
                continuation.finish()
            }

            box.setReceiveTask(receiveTask)
            continuation.onTermination = { @Sendable _ in
                box.terminate()
            }
        }
    }

    /// Authenticates against LuCI (`/cgi-bin/luci/`) using `self.session` and a per-task
    /// redirect-stopping delegate so `sysauth_*` session cookies are captured cleanly.
    func fetchLuCISessionCookies(
        httpPort: Int,
        httpsPort: Int,
        redirectHTTPS: Bool
    ) async throws -> (targetURL: URL, cookies: [HTTPCookie]) {
        guard let credentials else {
            throw RPCError.notConfigured
        }

        let hostUsesHTTPS = credentials.baseURL?.scheme?.lowercased() == "https"
        let initialHTTPS = credentials.useHTTPS || redirectHTTPS || hostUsesHTTPS
        let selectedPort: Int? = initialHTTPS
            ? (httpsPort > 0 ? httpsPort : nil)
            : (httpPort > 0 ? httpPort : nil)

        guard let targetURL = credentials.luciBaseURL(useHTTPS: initialHTTPS, port: selectedPort) else {
            throw RPCError.invalidURL(credentials.host)
        }

        let formBody = Self.encodeFormParameters([
            ("luci_username", credentials.username),
            ("luci_password", credentials.password)
        ])

        let allowedHost = targetURL.host
        func sendLuCILogin(to url: URL) async throws -> (HTTPURLResponse, URL) {
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.timeoutInterval = 15
            request.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
            request.httpBody = formBody

            let (_, urlResponse): (Data, URLResponse)
            do {
                (_, urlResponse) = try await session.data(
                    for: request,
                    delegate: LuCIRedirectStoppingDelegate(allowedHost: allowedHost)
                )
            } catch {
                if error is CancellationError || (error as? URLError)?.code == .cancelled || Task.isCancelled {
                    throw CancellationError()
                }
                throw RPCError.networkError(error.localizedDescription)
            }
            guard let httpResponse = urlResponse as? HTTPURLResponse else {
                throw RPCError.invalidResponse
            }
            return (httpResponse, httpResponse.url ?? url)
        }

        var (httpResponse, resolvedURL) = try await sendLuCILogin(to: targetURL)
        var cookies = Self.extractHTTPCookies(from: httpResponse, for: resolvedURL)

        if (300...399).contains(httpResponse.statusCode),
           !Self.containsSysauthCookie(cookies),
           let location = Self.headerValue("Location", in: httpResponse),
           let redirectedURL = URL(string: location, relativeTo: resolvedURL)?.absoluteURL {
            let resolvedScheme = resolvedURL.scheme?.lowercased()
            let redirectScheme = redirectedURL.scheme?.lowercased()
            guard let redirectScheme,
                  redirectScheme == "http" || redirectScheme == "https",
                  !(resolvedScheme == "https" && redirectScheme != "https"),
                  let resolvedHost = LANTrustDelegate.normalizeHost(resolvedURL.host),
                  let redirectHost = LANTrustDelegate.normalizeHost(redirectedURL.host),
                  redirectHost == resolvedHost
            else {
                throw RPCError.invalidURL(redirectedURL.absoluteString)
            }
            (httpResponse, resolvedURL) = try await sendLuCILogin(to: redirectedURL)
            cookies = Self.extractHTTPCookies(from: httpResponse, for: resolvedURL)
        }

        if httpResponse.statusCode == 401 || httpResponse.statusCode == 403 {
            throw RPCError.accessDenied
        }
        guard httpResponse.statusCode < 400 else {
            throw RPCError.httpError(statusCode: httpResponse.statusCode)
        }
        guard Self.containsSysauthCookie(cookies) else {
            throw RPCError.accessDenied
        }

        return (targetURL: resolvedURL, cookies: cookies)
    }

    // MARK: - Internal Implementation

    private static let preAuthMethods: Set<String> = [
        "ui.check_initialized",
        "ui.get_lang",
        "ui.get_wifi_config_init",
        "system.get_timezone_list"
    ]

    private func callInternal<Params: Encodable & Sendable, Result: Decodable & Sendable>(
        module: String,
        method: String,
        params: Params,
        timeoutInterval: TimeInterval?,
        allowNullResult: Bool,
        allowRetry: Bool
    ) async throws -> Result {
        guard let credentials else {
            throw RPCError.notConfigured
        }
        let capturedEpoch = sessionEpoch

        let isPreAuth = Self.preAuthMethods.contains("\(module).\(method)")
        let token: String
        if isPreAuth {
            token = self.sid ?? ""
        } else {
            token = try await ensureSession(credentials: credentials)
        }
        let rpcParams = RPCCallParams(sid: token, module: module, method: method, params: params)

        do {
            let (result, _): (Result, HTTPURLResponse) = try await sendRPC(
                method: "call",
                params: rpcParams,
                credentials: credentials,
                timeoutInterval: timeoutInterval,
                allowNullResult: allowNullResult
            )
            return result
        } catch RPCError.accessDenied where allowRetry && !isPreAuth {
            _ = try await refreshSessionIfNeeded(
                failedToken: token,
                credentials: credentials,
                epoch: capturedEpoch
            )
            return try await callInternal(
                module: module,
                method: method,
                params: params,
                timeoutInterval: timeoutInterval,
                allowNullResult: allowNullResult,
                allowRetry: false
            )
        }
    }

    private func uploadFileInternal(
        toRemotePath remotePath: String,
        fileURL: URL,
        timeoutInterval: TimeInterval,
        allowRetry: Bool
    ) async throws {
        guard let credentials else {
            throw RPCError.notConfigured
        }
        let capturedEpoch = sessionEpoch

        let token = try await ensureSession(credentials: credentials)
        let url = try resolvedEndpointURL(credentials: credentials, path: "/upload")

        let boundary = "Boundary-\(UUID().uuidString)"
        let filename = fileURL.lastPathComponent.isEmpty ? "file.bin" : fileURL.lastPathComponent
        let tempMultipartURL = try await Self.createMultipartTempFile(
            from: fileURL,
            boundary: boundary,
            sid: token,
            remotePath: remotePath,
            filename: filename
        )
        defer {
            try? FileManager.default.removeItem(at: tempMultipartURL)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = timeoutInterval
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json, text/plain, */*", forHTTPHeaderField: "Accept")

        let (responseData, urlResponse) = try await performUploadTask(for: request, fromFile: tempMultipartURL)
        guard let httpResponse = urlResponse as? HTTPURLResponse else {
            throw RPCError.invalidResponse
        }
        recordObservedHTTPSUpgradeIfNeeded(credentials: credentials, requestedURL: url, response: httpResponse)

        if httpResponse.statusCode == 401 || httpResponse.statusCode == 403 {
            if allowRetry {
                _ = try await refreshSessionIfNeeded(
                    failedToken: token,
                    credentials: credentials,
                    epoch: capturedEpoch
                )
                try await uploadFileInternal(
                    toRemotePath: remotePath,
                    fileURL: fileURL,
                    timeoutInterval: timeoutInterval,
                    allowRetry: false
                )
                return
            }
            throw RPCError.accessDenied
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            throw RPCError.httpError(statusCode: httpResponse.statusCode)
        }

        if !responseData.isEmpty {
            do {
                try validateNonRPCPayloadForErrors(responseData)
            } catch RPCError.accessDenied where allowRetry {
                _ = try await refreshSessionIfNeeded(
                    failedToken: token,
                    credentials: credentials,
                    epoch: capturedEpoch
                )
                try await uploadFileInternal(
                    toRemotePath: remotePath,
                    fileURL: fileURL,
                    timeoutInterval: timeoutInterval,
                    allowRetry: false
                )
            }
        }
    }

    private func uploadDataInternal(
        toRemotePath remotePath: String,
        filename: String,
        data: Data,
        timeoutInterval: TimeInterval,
        allowRetry: Bool
    ) async throws {
        guard let credentials else {
            throw RPCError.notConfigured
        }
        let capturedEpoch = sessionEpoch

        let token = try await ensureSession(credentials: credentials)
        let url = try resolvedEndpointURL(credentials: credentials, path: "/upload")

        let boundary = "Boundary-\(UUID().uuidString)"
        let safeFilename = Self.sanitizeMultipartFilename(filename)

        var body = Data()
        func appendFormField(name: String, value: String) {
            body.append(Data("--\(boundary)\r\n".utf8))
            body.append(Data("Content-Disposition: form-data; name=\"\(name)\"\r\n\r\n".utf8))
            body.append(Data("\(value)\r\n".utf8))
        }

        appendFormField(name: "sid", value: token)
        appendFormField(name: "size", value: "\(data.count)")
        appendFormField(name: "path", value: remotePath)

        body.append(Data("--\(boundary)\r\n".utf8))
        body.append(Data("Content-Disposition: form-data; name=\"file\"; filename=\"\(safeFilename)\"\r\n".utf8))
        body.append(Data("Content-Type: application/octet-stream\r\n\r\n".utf8))
        body.append(data)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = timeoutInterval
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json, text/plain, */*", forHTTPHeaderField: "Accept")
        request.httpBody = body

        let (responseData, urlResponse) = try await performDataTask(for: request)
        guard let httpResponse = urlResponse as? HTTPURLResponse else {
            throw RPCError.invalidResponse
        }
        recordObservedHTTPSUpgradeIfNeeded(credentials: credentials, requestedURL: url, response: httpResponse)

        if httpResponse.statusCode == 401 || httpResponse.statusCode == 403 {
            if allowRetry {
                _ = try await refreshSessionIfNeeded(
                    failedToken: token,
                    credentials: credentials,
                    epoch: capturedEpoch
                )
                try await uploadDataInternal(
                    toRemotePath: remotePath,
                    filename: filename,
                    data: data,
                    timeoutInterval: timeoutInterval,
                    allowRetry: false
                )
                return
            }
            throw RPCError.accessDenied
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            throw RPCError.httpError(statusCode: httpResponse.statusCode)
        }

        if !responseData.isEmpty {
            do {
                try validateNonRPCPayloadForErrors(responseData)
            } catch RPCError.accessDenied where allowRetry {
                _ = try await refreshSessionIfNeeded(
                    failedToken: token,
                    credentials: credentials,
                    epoch: capturedEpoch
                )
                try await uploadDataInternal(
                    toRemotePath: remotePath,
                    filename: filename,
                    data: data,
                    timeoutInterval: timeoutInterval,
                    allowRetry: false
                )
            }
        }
    }

    private func downloadInternal(
        remotePath: String,
        filename: String,
        deleteAfter: Bool,
        timeoutInterval: TimeInterval,
        allowRetry: Bool
    ) async throws -> Data {
        guard let credentials else {
            throw RPCError.notConfigured
        }
        let capturedEpoch = sessionEpoch

        let token = try await ensureSession(credentials: credentials)
        guard let url = credentials.endpointURL(path: "/download") else {
            throw RPCError.invalidURL(credentials.host)
        }

        var fields: [(String, String)] = [
            ("sid", token),
            ("path", remotePath),
            ("filename", filename)
        ]
        if deleteAfter {
            fields.append(("delete", "1"))
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = timeoutInterval
        request.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
        request.httpBody = Self.encodeFormParameters(fields)

        let (responseData, urlResponse) = try await performDataTask(for: request)
        guard let httpResponse = urlResponse as? HTTPURLResponse else {
            throw RPCError.invalidResponse
        }
        recordObservedHTTPSUpgradeIfNeeded(credentials: credentials, requestedURL: url, response: httpResponse)

        if httpResponse.statusCode == 401 || httpResponse.statusCode == 403 {
            if allowRetry {
                _ = try await refreshSessionIfNeeded(
                    failedToken: token,
                    credentials: credentials,
                    epoch: capturedEpoch
                )
                return try await downloadInternal(
                    remotePath: remotePath,
                    filename: filename,
                    deleteAfter: deleteAfter,
                    timeoutInterval: timeoutInterval,
                    allowRetry: false
                )
            }
            throw RPCError.accessDenied
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            throw RPCError.httpError(statusCode: httpResponse.statusCode)
        }

        let contentType = Self.headerValue("Content-Type", in: httpResponse)?.lowercased() ?? ""
        let contentDisposition = Self.headerValue("Content-Disposition", in: httpResponse)?.lowercased() ?? ""
        let isAttachment = contentDisposition.contains("attachment")
        let firstNonWhitespaceByte = responseData.first {
            $0 != 0x20 && $0 != 0x09 && $0 != 0x0A && $0 != 0x0D
        }
        let looksLikeJSONEnvelope = !isAttachment && responseData.count <= 16_384 && firstNonWhitespaceByte == UInt8(ascii: "{")
        if !responseData.isEmpty, (!isAttachment && contentType.contains("application/json")) || looksLikeJSONEnvelope {
            do {
                try validateNonRPCPayloadForErrors(responseData)
            } catch RPCError.accessDenied where allowRetry {
                _ = try await refreshSessionIfNeeded(
                    failedToken: token,
                    credentials: credentials,
                    epoch: capturedEpoch
                )
                return try await downloadInternal(
                    remotePath: remotePath,
                    filename: filename,
                    deleteAfter: deleteAfter,
                    timeoutInterval: timeoutInterval,
                    allowRetry: false
                )
            }
        }

        return responseData
    }

    private func getRawHTTPInternal(
        path: String,
        queryItems: [URLQueryItem],
        timeoutInterval: TimeInterval,
        allowRetry: Bool
    ) async throws -> Data {
        guard let credentials else {
            throw RPCError.notConfigured
        }
        let capturedEpoch = sessionEpoch

        let token = try await ensureSession(credentials: credentials)
        guard let url = credentials.endpointURL(path: path, queryItems: queryItems) else {
            throw RPCError.invalidURL(credentials.host)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = timeoutInterval
        request.setValue("Admin-Token=\(token)", forHTTPHeaderField: "Cookie")

        let (data, urlResponse) = try await performDataTask(for: request)
        guard let httpResponse = urlResponse as? HTTPURLResponse else {
            throw RPCError.invalidResponse
        }
        recordObservedHTTPSUpgradeIfNeeded(credentials: credentials, requestedURL: url, response: httpResponse)

        if httpResponse.statusCode == 401 || httpResponse.statusCode == 403 {
            if allowRetry {
                _ = try await refreshSessionIfNeeded(
                    failedToken: token,
                    credentials: credentials,
                    epoch: capturedEpoch
                )
                return try await getRawHTTPInternal(
                    path: path,
                    queryItems: queryItems,
                    timeoutInterval: timeoutInterval,
                    allowRetry: false
                )
            }
            throw RPCError.accessDenied
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            throw RPCError.httpError(statusCode: httpResponse.statusCode)
        }
        return data
    }

    private func performDataTask(for request: URLRequest) async throws -> (Data, URLResponse) {
        do {
            return try await session.data(for: request)
        } catch {
            if error is CancellationError || (error as? URLError)?.code == .cancelled || Task.isCancelled {
                throw CancellationError()
            }
            throw RPCError.networkError(Self.sanitizeSensitiveTokens(in: error.localizedDescription))
        }
    }

    private func resolvedEndpointURL(
        credentials: RouterCredentials,
        path: String,
        queryItems: [URLQueryItem] = []
    ) throws -> URL {
        guard var url = credentials.endpointURL(path: path, queryItems: queryItems) else {
            throw RPCError.invalidURL(credentials.host)
        }
        if upgradedToHTTPS,
           url.scheme?.lowercased() == "http",
           var components = URLComponents(url: url, resolvingAgainstBaseURL: false) {
            components.scheme = "https"
            components.port = upgradedHTTPSPort
            if let upgradedURL = components.url {
                url = upgradedURL
            }
        }
        return url
    }

    private func recordObservedHTTPSUpgradeIfNeeded(
        credentials: RouterCredentials,
        requestedURL: URL,
        response: HTTPURLResponse
    ) {
        guard !credentials.useHTTPS,
              let finalURL = response.url,
              finalURL.scheme?.lowercased() == "https",
              let requestedHost = LANTrustDelegate.normalizeHost(requestedURL.host),
              let finalHost = LANTrustDelegate.normalizeHost(finalURL.host),
              requestedHost == finalHost
        else {
            return
        }
        upgradedToHTTPS = true
        upgradedHTTPSPort = finalURL.port
    }

    private static let redirectStatusCodes: Set<Int> = [301, 302, 303, 307, 308]

    static func isSafeSameHostRedirect(from originalURL: URL, to targetURL: URL) -> Bool {
        guard let originalHost = LANTrustDelegate.normalizeHost(originalURL.host),
              let targetHost = LANTrustDelegate.normalizeHost(targetURL.host),
              let targetScheme = targetURL.scheme?.lowercased(),
              targetScheme == "http" || targetScheme == "https",
              targetHost == originalHost
        else {
            return false
        }
        let originalScheme = originalURL.scheme?.lowercased()
        if originalScheme == "https" && targetScheme != "https" {
            return false
        }
        return true
    }

    private func performUploadTask(for request: URLRequest, fromFile fileURL: URL) async throws -> (Data, URLResponse) {
        let redirectStopper = UploadRedirectStoppingDelegate()
        var currentRequest = request
        let maxRedirects = 5

        for redirectCount in 0...maxRedirects {
            let (data, urlResponse): (Data, URLResponse)
            do {
                (data, urlResponse) = try await session.upload(
                    for: currentRequest,
                    fromFile: fileURL,
                    delegate: redirectStopper
                )
            } catch {
                if error is CancellationError || (error as? URLError)?.code == .cancelled || Task.isCancelled {
                    throw CancellationError()
                }
                throw RPCError.networkError(Self.sanitizeSensitiveTokens(in: error.localizedDescription))
            }

            guard let httpResponse = urlResponse as? HTTPURLResponse,
                  Self.redirectStatusCodes.contains(httpResponse.statusCode),
                  let location = Self.headerValue("Location", in: httpResponse),
                  let currentURL = currentRequest.url,
                  let redirectedURL = URL(string: location, relativeTo: currentURL)?.absoluteURL
            else {
                return (data, urlResponse)
            }

            guard redirectCount < maxRedirects,
                  Self.isSafeSameHostRedirect(from: currentURL, to: redirectedURL)
            else {
                return (data, urlResponse)
            }

            currentRequest.url = redirectedURL
        }

        throw RPCError.invalidResponse
    }

    private func refreshSessionIfNeeded(
        failedToken: String,
        credentials: RouterCredentials,
        epoch: UInt64
    ) async throws -> String {
        guard self.sessionEpoch == epoch, self.credentials == credentials else {
            throw CancellationError()
        }
        if self.sid == failedToken {
            self.sid = nil
        }
        if let current = self.sid, !current.isEmpty {
            return current
        }
        return try await performCoalescedLogin(credentials: credentials)
    }

    private func validateNonRPCPayloadForErrors(_ data: Data) throws {
        if let rpcErrEnv = try? jsonDecoder.decode(JSONRPCErrorOnlyEnvelope.self, from: data),
           let rpcErr = rpcErrEnv.error {
            throw mapRPCError(rpcErr)
        }
        if let wrapped = try? jsonDecoder.decode(APIErrorEnvelope.self, from: data),
           let errResult = wrapped.result {
            try throwIfAPIError(errResult)
        }
        if let direct = try? jsonDecoder.decode(APIErrorResult.self, from: data) {
            try throwIfAPIError(direct)
        }
    }

    private func throwIfAPIError(_ errResult: APIErrorResult) throws {
        let code = errResult.errCode ?? 0
        let msg = errResult.errMsg?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if code == 0 && (msg.isEmpty || msg.lowercased() == "ok" || msg.lowercased() == "success") {
            return
        }
        if code != 0 || !msg.isEmpty {
            if code == -32000 || msg.lowercased().contains("access denied") {
                throw RPCError.accessDenied
            }
            throw RPCError.apiError(code: code, message: msg.isEmpty ? "Unknown API error" : msg)
        }
    }

    private func ensureSession(credentials: RouterCredentials) async throws -> String {
        if let sid, !sid.isEmpty {
            return sid
        }
        return try await performCoalescedLogin(credentials: credentials)
    }

    private func performCoalescedLogin(credentials: RouterCredentials) async throws -> String {
        if let existingTask = activeLoginTask {
            if activeLoginCredentials == credentials {
                let joinedGeneration = loginGeneration
                let value = try await existingTask.value
                guard self.loginGeneration == joinedGeneration, !Task.isCancelled else {
                    throw CancellationError()
                }
                return value
            } else {
                loginGeneration &+= 1
                existingTask.cancel()
                activeLoginTask = nil
                activeLoginCredentials = nil
            }
        }

        loginGeneration &+= 1
        let myGeneration = loginGeneration
        let task = Task<String, Error> {
            try await self.executeChallengeAndLogin(credentials: credentials)
        }
        activeLoginTask = task
        activeLoginCredentials = credentials

        do {
            let newSID = try await task.value
            guard self.loginGeneration == myGeneration else {
                throw CancellationError()
            }
            // Commit the newly acquired SID before checking caller cancellation so coalesced
            // waiters and subsequent requests do not lose a valid session token.
            self.sid = newSID
            self.activeLoginTask = nil
            self.activeLoginCredentials = nil
            try Task.checkCancellation()
            return newSID
        } catch {
            if self.loginGeneration == myGeneration {
                self.activeLoginTask = nil
                self.activeLoginCredentials = nil
            }
            throw error
        }
    }

    private func executeChallengeAndLogin(credentials: RouterCredentials) async throws -> String {
        try Task.checkCancellation()
        let challengeParams = ChallengeRequestParams(username: credentials.username)
        let (challenge, _): (ChallengeResponse, HTTPURLResponse) = try await sendRPC(
            method: "challenge",
            params: challengeParams,
            credentials: credentials
        )

        try Task.checkCancellation()
        if let method = challenge.hashMethod?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
           !method.isEmpty,
           method != "sha256" {
            throw RPCError.rpcError(
                code: -32602,
                message: L10n.Connection.RPC.routerReturnedUnsupportedInsecureLogin(method)
            )
        }
        // Offload CPU-intensive Unix crypt() off the RPCClient actor executor so concurrent callers aren't blocked.
        let username = credentials.username
        let password = credentials.password
        let alg = challenge.alg
        let salt = challenge.salt
        let nonce = challenge.nonce
        let hashMethod = challenge.hashMethod
        let hash = try await Task.detached(priority: .userInitiated) {
            try Task.checkCancellation()
            return try UnixCrypt.loginHash(
                username: username,
                password: password,
                alg: alg,
                salt: salt,
                nonce: nonce,
                hashMethod: hashMethod
            )
        }.value
        try Task.checkCancellation()

        let loginParams = LoginRequestParams(username: credentials.username, hash: hash)
        let (loginResult, response): (LoginResponse, HTTPURLResponse) = try await sendRPC(
            method: "login",
            params: loginParams,
            credentials: credentials
        )

        try Task.checkCancellation()
        if let token = loginResult.sid.flatMap(Self.validatedSessionToken) {
            return token
        }

        if let cookieSID = Self.extractAdminToken(from: response).flatMap(Self.validatedSessionToken) {
            return cookieSID
        }

        throw RPCError.accessDenied
    }

    private func sendRPC<Params: Encodable, Result: Decodable>(
        method: String,
        params: Params,
        credentials: RouterCredentials,
        timeoutInterval: TimeInterval? = nil,
        allowNullResult: Bool = false
    ) async throws -> (Result, HTTPURLResponse) {
        let url = try resolvedEndpointURL(credentials: credentials, path: "/rpc")

        let requestID = nextRequestID
        nextRequestID += 1

        let payload = JSONRPCRequest(id: requestID, method: method, params: params)
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = timeoutInterval ?? 10
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = try jsonEncoder.encode(payload)

        let (data, urlResponse) = try await performDataTask(for: request)

        guard let httpResponse = urlResponse as? HTTPURLResponse else {
            throw RPCError.invalidResponse
        }
        recordObservedHTTPSUpgradeIfNeeded(credentials: credentials, requestedURL: url, response: httpResponse)

        if httpResponse.statusCode == 401 || httpResponse.statusCode == 403 {
            throw RPCError.accessDenied
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            throw RPCError.httpError(statusCode: httpResponse.statusCode)
        }

        let envelope: JSONRPCResponseEnvelope<Result>
        do {
            envelope = try jsonDecoder.decode(JSONRPCResponseEnvelope<Result>.self, from: data)
        } catch {
            if let errorEnvelope = try? jsonDecoder.decode(JSONRPCErrorOnlyEnvelope.self, from: data),
               let rpcErr = errorEnvelope.error {
                throw mapRPCError(rpcErr)
            }
            if let apiError = try? jsonDecoder.decode(APIErrorEnvelope.self, from: data),
               let errResult = apiError.result {
                try throwIfAPIError(errResult)
            }
            throw RPCError.decodingError(error.localizedDescription)
        }

        guard envelope.jsonrpc == "2.0" else {
            throw RPCError.invalidResponse
        }

        if let rpcErr = envelope.error {
            throw mapRPCError(rpcErr)
        }

        if let errResult = envelope.apiErrorResult {
            try throwIfAPIError(errResult)
        }

        if let result = envelope.result {
            return (result, httpResponse)
        }

        if envelope.isResultNull {
            if let nullType = Result.self as? any NullResultRepresentable.Type,
               let nullValue = nullType.nullResultValue as? Result {
                return (nullValue, httpResponse)
            }
            if allowNullResult, let emptyResult = EmptyRPCResult() as? Result {
                return (emptyResult, httpResponse)
            }
        }

        throw RPCError.invalidResponse
    }

    private func mapRPCError(_ err: JSONRPCErrorObject) -> RPCError {
        let msgLower = err.message.lowercased()
        if msgLower.contains("login fail number over limit") {
            return .loginRateLimited(waitSeconds: err.data?.wait)
        }
        if msgLower.contains("access denied") || err.code == -32000 {
            return .accessDenied
        }
        return .rpcError(code: err.code, message: err.message)
    }

    private static func encodeWebSocketCommand(cmd: String, name: String) throws -> String {
        let data = try JSONEncoder().encode(WebSocketTopicCommand(cmd: cmd, name: name))
        return String(decoding: data, as: UTF8.self)
    }

    static func extractWebSocketTopicPayload(from rawData: Data, expectedTopic: String) -> Data? {
        guard !rawData.isEmpty,
              let json = (try? JSONSerialization.jsonObject(with: rawData, options: [])) as? [String: Any],
              let topicName = json["name"] as? String,
              topicName == expectedTopic,
              let innerData = json["data"],
              !(innerData is NSNull),
              JSONSerialization.isValidJSONObject(innerData),
              let payloadData = try? JSONSerialization.data(withJSONObject: innerData, options: []) else {
            return nil
        }
        return payloadData
    }

    private static func encodeFormParameters(_ pairs: [(String, String)]) -> Data {
        let encoded = pairs.map { key, value in
            "\(formURLEncode(key))=\(formURLEncode(value))"
        }.joined(separator: "&")
        return Data(encoded.utf8)
    }

    private static func formURLEncode(_ string: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return string.addingPercentEncoding(withAllowedCharacters: allowed) ?? string
    }

    private static func headerValue(_ name: String, in response: HTTPURLResponse) -> String? {
        let target = name.lowercased()
        for (key, value) in response.allHeaderFields {
            if String(describing: key).lowercased() == target {
                return String(describing: value)
            }
        }
        return nil
    }

    private static func extractHTTPCookies(from response: HTTPURLResponse, for url: URL) -> [HTTPCookie] {
        var headers: [String: String] = [:]
        for (key, value) in response.allHeaderFields {
            headers[String(describing: key)] = String(describing: value)
        }
        return HTTPCookie.cookies(withResponseHeaderFields: headers, for: url)
    }

    private static func containsSysauthCookie(_ cookies: [HTTPCookie]) -> Bool {
        cookies.contains { $0.name.lowercased().hasPrefix("sysauth") }
    }

    private static func sanitizeMultipartFilename(_ filename: String) -> String {
        filename
            .replacingOccurrences(of: "\r", with: "")
            .replacingOccurrences(of: "\n", with: "")
            .replacingOccurrences(of: "\"", with: "_")
    }

    private static func validatedSessionToken(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              !trimmed.contains(where: { $0 == "\r" || $0 == "\n" || $0 == ";" || $0.isWhitespace })
        else {
            return nil
        }
        return trimmed
    }

    private static func sanitizeSensitiveTokens(in message: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: "([?&]sid=)[^&\\s]+", options: [.caseInsensitive]) else {
            return message
        }
        let range = NSRange(message.startIndex..., in: message)
        return regex.stringByReplacingMatches(in: message, options: [], range: range, withTemplate: "$1[REDACTED]")
    }

    /// Removes leftover `glinetx-upload-*.tmp` files older than `olderThan` seconds
    /// left behind by an abrupt process crash without racing active uploads.
    nonisolated static func cleanupStaleUploadTempFiles(
        in directory: URL = FileManager.default.temporaryDirectory,
        olderThan: TimeInterval = 3600,
        now: Date = Date()
    ) {
        let fm = FileManager.default
        guard let entries = try? fm.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsSubdirectoryDescendants]
        ) else {
            return
        }
        for url in entries where url.lastPathComponent.hasPrefix("glinetx-upload-") && url.pathExtension == "tmp" {
            if olderThan > 0,
               let values = try? url.resourceValues(forKeys: [.contentModificationDateKey]),
               let modifiedAt = values.contentModificationDate,
               now.timeIntervalSince(modifiedAt) < olderThan {
                continue
            }
            try? fm.removeItem(at: url)
        }
    }

    nonisolated static func createMultipartTempFile(
        from fileURL: URL,
        boundary: String,
        sid: String,
        remotePath: String,
        filename: String,
        directory: URL = FileManager.default.temporaryDirectory
    ) async throws -> URL {
        try await Task.detached(priority: .userInitiated) {
            let fileAttributes: [FileAttributeKey: Any]
            do {
                fileAttributes = try FileManager.default.attributesOfItem(atPath: fileURL.path)
            } catch {
                throw RPCError.networkError(L10n.Common.failedToReadLocalFile(error.localizedDescription))
            }
            let fileSize = (fileAttributes[.size] as? NSNumber)?.int64Value ?? 0
            let safeFilename = Self.sanitizeMultipartFilename(filename)

            let tempURL = directory
                .appendingPathComponent("glinetx-upload-\(UUID().uuidString).tmp")
            let created = FileManager.default.createFile(
                atPath: tempURL.path,
                contents: nil,
                attributes: [.posixPermissions: 0o600]
            )
            guard created else {
                throw RPCError.networkError(L10n.Connection.RPC.failedCreateTemporaryUploadFile)
            }

            do {
                let output = try FileHandle(forWritingTo: tempURL)
                defer { try? output.close() }

                func writeField(name: String, value: String) throws {
                    try output.write(contentsOf: Data("--\(boundary)\r\n".utf8))
                    try output.write(contentsOf: Data("Content-Disposition: form-data; name=\"\(name)\"\r\n\r\n".utf8))
                    try output.write(contentsOf: Data("\(value)\r\n".utf8))
                }

                try writeField(name: "sid", value: sid)
                try writeField(name: "size", value: "\(fileSize)")
                try writeField(name: "path", value: remotePath)

                try output.write(contentsOf: Data("--\(boundary)\r\n".utf8))
                try output.write(contentsOf: Data("Content-Disposition: form-data; name=\"file\"; filename=\"\(safeFilename)\"\r\n".utf8))
                try output.write(contentsOf: Data("Content-Type: application/octet-stream\r\n\r\n".utf8))

                let input = try FileHandle(forReadingFrom: fileURL)
                defer { try? input.close() }
                let chunkSize = 256 * 1024
                while let chunk = try input.read(upToCount: chunkSize), !chunk.isEmpty {
                    try Task.checkCancellation()
                    try output.write(contentsOf: chunk)
                }

                try output.write(contentsOf: Data("\r\n--\(boundary)--\r\n".utf8))
                return tempURL
            } catch let cancellation as CancellationError {
                try? FileManager.default.removeItem(at: tempURL)
                throw cancellation
            } catch {
                try? FileManager.default.removeItem(at: tempURL)
                throw RPCError.networkError(L10n.Common.failedToReadLocalFile(error.localizedDescription))
            }
        }.value
    }

    private static let fallbackCookieURL: URL = {
        var components = URLComponents()
        components.scheme = "http"
        components.host = "localhost"
        return components.url ?? URL(fileURLWithPath: "/")
    }()

    private static func extractAdminToken(from response: HTTPURLResponse) -> String? {
        let cookieURL = response.url ?? fallbackCookieURL
        let parsedCookies = extractHTTPCookies(from: response, for: cookieURL)
        if let match = parsedCookies.first(where: { $0.name == "Admin-Token" && !$0.value.isEmpty }) {
            return match.value
        }

        guard let regex = try? NSRegularExpression(pattern: "(?:^|[;,\\s])Admin-Token=([^;,\\r\\n]+)") else {
            return nil
        }
        for (key, value) in response.allHeaderFields {
            guard String(describing: key).lowercased() == "set-cookie" else { continue }
            let raw = String(describing: value)
            let range = NSRange(raw.startIndex..., in: raw)
            if let match = regex.firstMatch(in: raw, options: [], range: range),
               let valueRange = Range(match.range(at: 1), in: raw) {
                let token = String(raw[valueRange]).trimmingCharacters(in: .whitespacesAndNewlines)
                if !token.isEmpty {
                    return token
                }
            }
        }
        return nil
    }
}

// MARK: - JSON-RPC Wire Types

private struct JSONRPCRequest<Params: Encodable>: Encodable {
    let jsonrpc = "2.0"
    let id: Int
    let method: String
    let params: Params
}

private struct ChallengeRequestParams: Encodable {
    let username: String
}

private struct LoginRequestParams: Encodable {
    let username: String
    let hash: String
}

private struct RPCCallParams<Params: Encodable>: Encodable {
    let sid: String
    let module: String
    let method: String
    let params: Params

    func encode(to encoder: Encoder) throws {
        var container = encoder.unkeyedContainer()
        try container.encode(sid)
        try container.encode(module)
        try container.encode(method)
        try container.encode(params)
    }
}

private struct JSONRPCErrorData: Decodable {
    let wait: Int?
}

private struct JSONRPCErrorObject: Decodable {
    let code: Int
    let message: String
    let data: JSONRPCErrorData?
}

private struct JSONRPCErrorOnlyEnvelope: Decodable {
    let jsonrpc: String?
    let error: JSONRPCErrorObject?
}

private struct JSONRPCResponseEnvelope<Result: Decodable>: Decodable {
    let jsonrpc: String
    let result: Result?
    let apiErrorResult: APIErrorResult?
    let isResultNull: Bool
    let error: JSONRPCErrorObject?

    enum CodingKeys: String, CodingKey {
        case jsonrpc
        case result
        case error
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        jsonrpc = try container.decode(String.self, forKey: .jsonrpc)
        error = try container.decodeIfPresent(JSONRPCErrorObject.self, forKey: .error)
        if container.contains(.result) {
            let isNull = (try? container.decodeNil(forKey: .result)) ?? false
            isResultNull = isNull
            if isNull {
                result = nil
                apiErrorResult = nil
            } else {
                apiErrorResult = try? container.decode(APIErrorResult.self, forKey: .result)
                result = try container.decode(Result.self, forKey: .result)
            }
        } else {
            isResultNull = false
            result = nil
            apiErrorResult = nil
        }
    }
}

private struct APIErrorResult: Decodable {
    let errCode: Int?
    let errMsg: String?

    enum CodingKeys: String, CodingKey {
        case errCode = "err_code"
        case errMsg = "err_msg"
    }
}

private struct APIErrorEnvelope: Decodable {
    let result: APIErrorResult?
}

private struct WebSocketTopicCommand: Encodable {
    let cmd: String
    let name: String
}

private final class WebSocketSubscriptionBox: @unchecked Sendable {
    private let lock = NSLock()
    private let task: URLSessionWebSocketTask
    private let unsubscribePayload: String
    private var receiveTask: Task<Void, Never>?
    private var terminated = false

    init(task: URLSessionWebSocketTask, unsubscribePayload: String) {
        self.task = task
        self.unsubscribePayload = unsubscribePayload
    }

    var isTerminated: Bool {
        lock.lock()
        defer { lock.unlock() }
        return terminated
    }

    func setReceiveTask(_ task: Task<Void, Never>) {
        lock.lock()
        if terminated {
            lock.unlock()
            task.cancel()
            return
        }
        receiveTask = task
        lock.unlock()
    }

    func terminate() {
        lock.lock()
        if terminated {
            lock.unlock()
            return
        }
        terminated = true
        let pendingReceive = receiveTask
        receiveTask = nil
        lock.unlock()

        pendingReceive?.cancel()
        let fallbackCancel = Task.detached(priority: .utility) { [task] in
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            task.cancel(with: .normalClosure, reason: nil)
        }
        task.send(.string(unsubscribePayload)) { [task] _ in
            fallbackCancel.cancel()
            task.cancel(with: .normalClosure, reason: nil)
        }
    }
}
