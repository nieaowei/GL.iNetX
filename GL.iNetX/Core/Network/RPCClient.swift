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
            return "路由器返回 HTTP 错误 (\(statusCode))。"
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
    func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        let space = challenge.protectionSpace
        guard space.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              let serverTrust = space.serverTrust,
              Self.isLocalOrLANHost(space.host)
        else {
            completionHandler(.performDefaultHandling, nil)
            return
        }

        completionHandler(.useCredential, URLCredential(trust: serverTrust))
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
        let lower = host.lowercased()
        if lower == "localhost" || lower == "127.0.0.1" || lower == "::1" || lower.hasSuffix(".local") {
            return true
        }

        // IPv6 link-local / unique-local
        if lower.hasPrefix("fe80:") || lower.hasPrefix("fc") || lower.hasPrefix("fd") {
            return true
        }

        // IPv4 private / link-local / loopback ranges
        let parts = lower.split(separator: ".").compactMap { UInt8($0) }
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

    init(session: URLSession? = nil) {
        if let session {
            self.session = session
        } else {
            let config = URLSessionConfiguration.ephemeral
            config.timeoutIntervalForRequest = 10
            config.timeoutIntervalForResource = 15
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
        }
    }

    func disconnect() {
        activeLoginTask?.cancel()
        activeLoginTask = nil
        sid = nil
    }

    /// Executes the GL.iNet 4.x `challenge` -> `login` flow and caches the resulting `sid`.
    @discardableResult
    func login(credentials: RouterCredentials) async throws -> String {
        self.credentials = credentials
        self.sid = nil
        return try await performCoalescedLogin(credentials: credentials)
    }

    /// Calls a GL.iNet JSON-RPC `call` method with automatic `sid` injection and transparent
    /// silent re-login if the router reports an expired session (`Access denied` / `-32000`).
    func call<Params: Encodable & Sendable, Result: Decodable & Sendable>(
        module: String,
        method: String,
        params: Params
    ) async throws -> Result {
        try await callInternal(module: module, method: method, params: params, allowRetry: true)
    }

    func call<Result: Decodable & Sendable>(
        module: String,
        method: String
    ) async throws -> Result {
        try await callInternal(module: module, method: method, params: EmptyRPCParams(), allowRetry: true)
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

    // MARK: - Internal Implementation

    private func callInternal<Params: Encodable & Sendable, Result: Decodable & Sendable>(
        module: String,
        method: String,
        params: Params,
        allowRetry: Bool
    ) async throws -> Result {
        guard let credentials else {
            throw RPCError.notConfigured
        }

        let token = try await ensureSession(credentials: credentials)
        let rpcParams = RPCCallParams(sid: token, module: module, method: method, params: params)

        do {
            let (result, _): (Result, HTTPURLResponse) = try await sendRPC(
                method: "call",
                params: rpcParams,
                credentials: credentials
            )
            return result
        } catch RPCError.accessDenied where allowRetry {
            self.sid = nil
            _ = try await performCoalescedLogin(credentials: credentials)
            return try await callInternal(module: module, method: method, params: params, allowRetry: false)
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
            return try await existingTask.value
        }

        let task = Task<String, Error> {
            try await self.executeChallengeAndLogin(credentials: credentials)
        }
        activeLoginTask = task

        do {
            let newSID = try await task.value
            self.sid = newSID
            self.activeLoginTask = nil
            return newSID
        } catch {
            self.activeLoginTask = nil
            throw error
        }
    }

    private func executeChallengeAndLogin(credentials: RouterCredentials) async throws -> String {
        let challengeParams = ChallengeRequestParams(username: credentials.username)
        let (challenge, _): (ChallengeResponse, HTTPURLResponse) = try await sendRPC(
            method: "challenge",
            params: challengeParams,
            credentials: credentials
        )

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
        credentials: RouterCredentials
    ) async throws -> (Result, HTTPURLResponse) {
        guard let url = credentials.rpcURL else {
            throw RPCError.invalidURL(credentials.host)
        }

        let requestID = nextRequestID
        nextRequestID += 1

        let payload = JSONRPCRequest(id: requestID, method: method, params: params)
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = try JSONEncoder().encode(payload)

        let data: Data
        let urlResponse: URLResponse
        do {
            (data, urlResponse) = try await session.data(for: request)
        } catch {
            throw RPCError.networkError(error.localizedDescription)
        }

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
            throw RPCError.decodingError(error.localizedDescription)
        }

        guard envelope.jsonrpc == "2.0" else {
            throw RPCError.invalidResponse
        }

        if let rpcErr = envelope.error {
            throw mapRPCError(rpcErr)
        }

        if let apiError = try? JSONDecoder().decode(APIErrorEnvelope.self, from: data),
           let code = apiError.result?.errCode,
           code != 0 {
            throw RPCError.apiError(code: code, message: apiError.result?.errMsg ?? "Unknown API error")
        }

        guard let result = envelope.result else {
            throw RPCError.invalidResponse
        }

        return (result, httpResponse)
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

    private static func extractAdminToken(from response: HTTPURLResponse) -> String? {
        for (key, value) in response.allHeaderFields {
            guard String(describing: key).lowercased() == "set-cookie" else { continue }
            let raw = String(describing: value)
            for segment in raw.split(separator: ";") {
                let trimmed = segment.trimmingCharacters(in: .whitespaces)
                if trimmed.hasPrefix("Admin-Token=") {
                    let token = String(trimmed.dropFirst("Admin-Token=".count))
                        .trimmingCharacters(in: .whitespaces)
                    if !token.isEmpty {
                        return token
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
    let error: JSONRPCErrorObject?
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
