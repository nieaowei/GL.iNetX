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
            return "无效的路由器地址：\(raw)"
        case .notConfigured:
            return "尚未配置路由器连接信息。"
        case .httpError(let statusCode):
            switch statusCode {
            case 413:
                return "上传文件过大，超出路由器限制 (HTTP 413)。"
            case 507:
                return "路由器剩余内存不足，无法接收文件 (HTTP 507)。"
            default:
                return "路由器返回 HTTP 错误 (\(statusCode))。"
            }
        case .invalidResponse:
            return "路由器返回了无效的 JSON-RPC 2.0 响应。"
        case .decodingError(let detail):
            return "响应数据解析失败：\(detail)"
        case .accessDenied:
            return "认证失败或会话已过期（Access denied），请检查用户名和密码。"
        case .loginRateLimited(let wait):
            if let wait {
                return "登录失败次数过多，请在 \(wait) 秒后重试。"
            }
            return "登录失败次数过多，请稍后重试。"
        case .rpcError(let code, let message):
            return "RPC 错误 [\(code)]: \(message)"
        case .apiError(let code, let message):
            return "接口错误 [\(code)]: \(message)"
        case .unsupportedCryptAlgorithm(let alg):
            return "不支持的密码加密算法：$\(alg)$。"
        case .networkError(let detail):
            return "网络请求失败：\(detail)"
        }
    }
}

/// URLSessionDelegate that trusts self-signed certificates on local/LAN router hosts
/// and preserves POST method + body across HTTP -> HTTPS 302 redirects on LAN hosts.
final class LANTrustDelegate: NSObject, URLSessionDelegate, URLSessionTaskDelegate, Sendable {
    static func handleAuthenticationChallenge(
        _ challenge: URLAuthenticationChallenge,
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

        completionHandler(.useCredential, URLCredential(trust: serverTrust))
    }

    func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        Self.handleAuthenticationChallenge(challenge, completionHandler: completionHandler)
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        guard let originalRequest = task.originalRequest,
              originalRequest.httpMethod == "POST",
              let targetHost = request.url?.host,
              Self.isLocalOrLANHost(targetHost) || targetHost == originalRequest.url?.host
        else {
            completionHandler(request)
            return
        }

        var preserved = request
        preserved.httpMethod = "POST"
        preserved.httpBody = originalRequest.httpBody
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
/// `Set-Cookie` (`sysauth_*`) headers are captured directly while preserving LAN TLS trust.
private final class LuCIRedirectStoppingDelegate: NSObject, URLSessionTaskDelegate, Sendable {
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        LANTrustDelegate.handleAuthenticationChallenge(challenge, completionHandler: completionHandler)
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

/// Empty JSON object `{}` for parameterless RPC methods.
struct EmptyRPCParams: Encodable, Sendable {
    init() {}
}

/// Generic async/await JSON-RPC 2.0 client for GL.iNet 4.x `/rpc`.
actor RPCClient {
    private let session: URLSession
    private var credentials: RouterCredentials?
    private var sid: String?
    private var nextRequestID: Int = 1
    private var activeLoginTask: Task<String, Error>?
    private var activeLoginCredentials: RouterCredentials?
    private var loginGeneration: UInt64 = 0

    init(session: URLSession? = nil) {
        if let session {
            self.session = session
        } else {
            let config = URLSessionConfiguration.ephemeral
            config.timeoutIntervalForRequest = 10
            config.timeoutIntervalForResource = 300
            config.httpShouldSetCookies = false
            config.httpCookieAcceptPolicy = .never
            self.session = URLSession(configuration: config, delegate: LANTrustDelegate(), delegateQueue: nil)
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
            if activeLoginCredentials != credentials {
                loginGeneration &+= 1
                activeLoginTask?.cancel()
                activeLoginTask = nil
                activeLoginCredentials = nil
            }
        }
    }

    func disconnect() {
        loginGeneration &+= 1
        activeLoginTask?.cancel()
        activeLoginTask = nil
        activeLoginCredentials = nil
        sid = nil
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
        self.credentials = credentials
        self.sid = nil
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

    /// Uploads a local file to `remotePath` (e.g. `"/tmp/firmware.img"`) via `POST /upload`.
    func upload(
        toRemotePath remotePath: String,
        fileURL: URL,
        timeoutInterval: TimeInterval = 180
    ) async throws {
        let data: Data
        do {
            data = try Data(contentsOf: fileURL)
        } catch {
            throw RPCError.networkError("读取本地文件失败：\(error.localizedDescription)")
        }
        let filename = fileURL.lastPathComponent.isEmpty ? "file.bin" : fileURL.lastPathComponent
        try await uploadData(
            toRemotePath: remotePath,
            filename: filename,
            data: data,
            timeoutInterval: timeoutInterval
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
        guard let url = credentials.endpointURL(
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
            return (200...299).contains(httpResponse.statusCode)
        } catch {
            return false
        }
    }

    /// Subscribes to a router WebSocket push topic (`/ws?sid=<sid>`) using the sole `URLSession`.
    /// Sends `{"cmd":"subscribe","name":"<topic>"}`, yields incoming JSON payload `Data` for `topic`,
    /// and sends `{"cmd":"unsubscribe","name":"<topic>"}` + normal closure on stream termination.
    func subscribeWebSocketTopic(_ topic: String) async throws -> AsyncThrowingStream<Data, Error> {
        guard let credentials else {
            throw RPCError.notConfigured
        }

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
            task.cancel(with: .abnormalClosure, reason: nil)
            throw RPCError.networkError(error.localizedDescription)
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
                        if Task.isCancelled || box.isTerminated {
                            continuation.finish()
                        } else {
                            continuation.finish(throwing: RPCError.networkError(error.localizedDescription))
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

        func sendLuCILogin(to url: URL) async throws -> (HTTPURLResponse, URL) {
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.timeoutInterval = 15
            request.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
            request.httpBody = formBody

            let (_, urlResponse): (Data, URLResponse)
            do {
                (_, urlResponse) = try await session.data(for: request, delegate: LuCIRedirectStoppingDelegate())
            } catch {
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
            guard let scheme = redirectedURL.scheme?.lowercased(),
                  scheme == "http" || scheme == "https",
                  let redirectHost = redirectedURL.host,
                  LANTrustDelegate.isLocalOrLANHost(redirectHost)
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
            self.sid = nil
            _ = try await performCoalescedLogin(credentials: credentials)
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

        let token = try await ensureSession(credentials: credentials)
        guard let url = credentials.endpointURL(path: "/upload") else {
            throw RPCError.invalidURL(credentials.host)
        }

        let boundary = "Boundary-\(UUID().uuidString)"
        let safeFilename = filename
            .replacingOccurrences(of: "\r", with: "")
            .replacingOccurrences(of: "\n", with: "")
            .replacingOccurrences(of: "\"", with: "_")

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

        if httpResponse.statusCode == 401 || httpResponse.statusCode == 403 {
            if allowRetry {
                self.sid = nil
                _ = try await performCoalescedLogin(credentials: credentials)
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
                self.sid = nil
                _ = try await performCoalescedLogin(credentials: credentials)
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

        if httpResponse.statusCode == 401 || httpResponse.statusCode == 403 {
            if allowRetry {
                self.sid = nil
                _ = try await performCoalescedLogin(credentials: credentials)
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
        let firstNonWhitespaceByte = responseData.first {
            $0 != 0x20 && $0 != 0x09 && $0 != 0x0A && $0 != 0x0D
        }
        let looksLikeJSONEnvelope = responseData.count <= 16_384 && firstNonWhitespaceByte == UInt8(ascii: "{")
        if !responseData.isEmpty, contentType.contains("application/json") || looksLikeJSONEnvelope {
            do {
                try validateNonRPCPayloadForErrors(responseData)
            } catch RPCError.accessDenied where allowRetry {
                self.sid = nil
                _ = try await performCoalescedLogin(credentials: credentials)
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

        if httpResponse.statusCode == 401 || httpResponse.statusCode == 403 {
            if allowRetry {
                self.sid = nil
                _ = try await performCoalescedLogin(credentials: credentials)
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
            throw RPCError.networkError(error.localizedDescription)
        }
    }

    private func validateNonRPCPayloadForErrors(_ data: Data) throws {
        if let rpcErrEnv = try? JSONDecoder().decode(JSONRPCErrorOnlyEnvelope.self, from: data),
           let rpcErr = rpcErrEnv.error {
            throw mapRPCError(rpcErr)
        }
        if let wrapped = try? JSONDecoder().decode(APIErrorEnvelope.self, from: data),
           let errResult = wrapped.result {
            try throwIfAPIError(errResult)
        }
        if let direct = try? JSONDecoder().decode(APIErrorResult.self, from: data) {
            try throwIfAPIError(direct)
        }
    }

    private func throwIfAPIError(_ errResult: APIErrorResult) throws {
        let code = errResult.errCode ?? 0
        let msg = errResult.errMsg?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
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
            guard self.loginGeneration == myGeneration, !Task.isCancelled else {
                throw CancellationError()
            }
            self.sid = newSID
            self.activeLoginTask = nil
            self.activeLoginCredentials = nil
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
        let hash = try UnixCrypt.loginHash(
            username: credentials.username,
            password: credentials.password,
            alg: challenge.alg,
            salt: challenge.salt,
            nonce: challenge.nonce,
            hashMethod: challenge.hashMethod
        )

        let loginParams = LoginRequestParams(username: credentials.username, hash: hash)
        let (loginResult, response): (LoginResponse, HTTPURLResponse) = try await sendRPC(
            method: "login",
            params: loginParams,
            credentials: credentials
        )

        try Task.checkCancellation()
        if let token = loginResult.sid, !token.isEmpty {
            return token
        }

        if let cookieSID = Self.extractAdminToken(from: response) {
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
        guard let url = credentials.rpcURL else {
            throw RPCError.invalidURL(credentials.host)
        }

        let requestID = nextRequestID
        nextRequestID += 1

        let payload = JSONRPCRequest(id: requestID, method: method, params: params)
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = timeoutInterval ?? 10
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = try JSONEncoder().encode(payload)

        let (data, urlResponse) = try await performDataTask(for: request)

        guard let httpResponse = urlResponse as? HTTPURLResponse else {
            throw RPCError.invalidResponse
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            throw RPCError.httpError(statusCode: httpResponse.statusCode)
        }

        let envelope: JSONRPCResponseEnvelope<Result>
        do {
            envelope = try JSONDecoder().decode(JSONRPCResponseEnvelope<Result>.self, from: data)
        } catch {
            if let errorEnvelope = try? JSONDecoder().decode(JSONRPCErrorOnlyEnvelope.self, from: data),
               let rpcErr = errorEnvelope.error {
                throw mapRPCError(rpcErr)
            }
            if let apiError = try? JSONDecoder().decode(APIErrorEnvelope.self, from: data),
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

        if let apiError = try? JSONDecoder().decode(APIErrorEnvelope.self, from: data),
           let errResult = apiError.result {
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

    private static func extractAdminToken(from response: HTTPURLResponse) -> String? {
        let cookieURL = response.url ?? URL(string: "http://localhost")!
        let parsedCookies = extractHTTPCookies(from: response, for: cookieURL)
        if let match = parsedCookies.first(where: { $0.name == "Admin-Token" && !$0.value.isEmpty }) {
            return match.value
        }

        for (key, value) in response.allHeaderFields {
            guard String(describing: key).lowercased() == "set-cookie" else { continue }
            let raw = String(describing: value)
            for semiSegment in raw.split(separator: ";") {
                for commaSegment in semiSegment.split(separator: ",") {
                    let trimmed = commaSegment.trimmingCharacters(in: .whitespacesAndNewlines)
                    if trimmed.hasPrefix("Admin-Token=") {
                        let token = String(trimmed.dropFirst("Admin-Token=".count))
                            .trimmingCharacters(in: .whitespacesAndNewlines)
                        if !token.isEmpty {
                            return token
                        }
                    }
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
            } else {
                result = try container.decode(Result.self, forKey: .result)
            }
        } else {
            isResultNull = false
            result = nil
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
        task.send(.string(unsubscribePayload)) { [task] _ in
            task.cancel(with: .normalClosure, reason: nil)
        }
    }
}
