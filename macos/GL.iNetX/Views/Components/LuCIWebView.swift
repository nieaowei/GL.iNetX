import AppKit
import Observation
import SwiftUI
import WebKit

// MARK: - LuCI Status & Local Access Models

enum LuCIInstallStatus: Int, Codable, Equatable, Hashable, Sendable {
    case notInstalled = 0
    case installing = 1
    case installed = 2
    case uninstalling = 3
    case downloadFailed = 4

    init(rawStatus: Int) {
        self = LuCIInstallStatus(rawValue: rawStatus) ?? .notInstalled
    }

    var label: String {
        switch self {
        case .notInstalled: return "未安装"
        case .installing: return "安装中..."
        case .installed: return "已安装"
        case .uninstalling: return "卸载中..."
        case .downloadFailed: return "下载/安装失败"
        }
    }

    var isBusyTransition: Bool {
        self == .installing || self == .uninstalling
    }
}

struct LuCIStatusResponse: Decodable, Equatable, Sendable {
    let status: Int

    enum CodingKeys: String, CodingKey {
        case status
    }

    init(status: Int = 0) {
        self.status = status
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let intVal = try? container.decode(Int.self, forKey: .status) {
            status = intVal
        } else if let strVal = try? container.decode(String.self, forKey: .status),
                  let parsed = Int(strVal.trimmingCharacters(in: .whitespacesAndNewlines)) {
            status = parsed
        } else {
            status = 0
        }
    }

    var installStatus: LuCIInstallStatus {
        LuCIInstallStatus(rawStatus: status)
    }
}

struct LuCILocalAccessConfig: Decodable, Equatable, Sendable {
    let luciHTTPPort: Int
    let luciHTTPSPort: Int
    let luciRedirectHTTPS: Bool

    enum CodingKeys: String, CodingKey {
        case luciHTTPPort = "luci_http_port"
        case luciHTTPSPort = "luci_https_port"
        case luciRedirectHTTPS = "luci_redirect_https"
    }

    init(
        luciHTTPPort: Int = 8080,
        luciHTTPSPort: Int = 8443,
        luciRedirectHTTPS: Bool = false
    ) {
        self.luciHTTPPort = luciHTTPPort
        self.luciHTTPSPort = luciHTTPSPort
        self.luciRedirectHTTPS = luciRedirectHTTPS
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        luciHTTPPort = Self.decodeInt(container, forKey: .luciHTTPPort, defaultValue: 8080)
        luciHTTPSPort = Self.decodeInt(container, forKey: .luciHTTPSPort, defaultValue: 8443)
        luciRedirectHTTPS = (try? container.decodeIfPresent(FlexibleBool.self, forKey: .luciRedirectHTTPS)?.value) ?? false
    }

    private static func decodeInt(
        _ container: KeyedDecodingContainer<CodingKeys>,
        forKey key: CodingKeys,
        defaultValue: Int
    ) -> Int {
        if let intVal = try? container.decodeIfPresent(Int.self, forKey: key) {
            return intVal
        }
        if let strVal = try? container.decodeIfPresent(String.self, forKey: key),
           let parsed = Int(strVal.trimmingCharacters(in: .whitespacesAndNewlines)) {
            return parsed
        }
        return defaultValue
    }
}

// MARK: - LuCI URL & Cookie Helpers

enum LuCIURLBuilder: Sendable {
    /// Builds a target LuCI URL from the authenticated base URL (`/cgi-bin/luci/`) and an optional subpath.
    /// Examples:
    /// - `subpath: nil` -> `https://192.168.8.1:8443/cgi-bin/luci/`
    /// - `subpath: "admin/services/upnp"` -> `https://192.168.8.1:8443/cgi-bin/luci/admin/services/upnp`
    /// - `subpath: "/cgi-bin/luci/admin/network/network"` -> `https://192.168.8.1:8443/cgi-bin/luci/admin/network/network`
    static func targetURL(baseURL: URL, subpath: String?) -> URL {
        guard let subpath else { return baseURL }
        var cleaned = subpath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return baseURL }

        if cleaned.hasPrefix("/cgi-bin/luci/") {
            cleaned = String(cleaned.dropFirst("/cgi-bin/luci/".count))
        } else if cleaned.hasPrefix("cgi-bin/luci/") {
            cleaned = String(cleaned.dropFirst("cgi-bin/luci/".count))
        } else if cleaned == "/cgi-bin/luci" || cleaned == "cgi-bin/luci" {
            cleaned = ""
        }
        while cleaned.hasPrefix("/") {
            cleaned.removeFirst()
        }

        guard !cleaned.isEmpty else { return baseURL }
        guard var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else {
            return baseURL
        }
        var basePath = components.path
        if basePath.isEmpty {
            basePath = "/cgi-bin/luci/"
        } else if !basePath.hasSuffix("/") {
            basePath.append("/")
        }
        components.path = basePath + cleaned
        return components.url ?? baseURL
    }

    /// Produces a deterministic signature for an array of `HTTPCookie`s to prevent redundant WKWebView reloads.
    static func cookieSignature(for cookies: [HTTPCookie]) -> String {
        cookies
            .map { cookie in
                [
                    cookie.name,
                    cookie.value,
                    cookie.domain,
                    cookie.path,
                    cookie.isSecure ? "1" : "0"
                ].joined(separator: "|")
            }
            .sorted()
            .joined(separator: ";")
    }

    /// Deduplication key used by `LuCIWebView` to avoid infinite reload loops across SwiftUI re-renders.
    struct LoadRequestSignature: Equatable, Sendable {
        let urlString: String
        let cookieSignature: String
        let reloadToken: UUID

        init(url: URL, cookies: [HTTPCookie], reloadToken: UUID) {
            self.urlString = url.absoluteString
            self.cookieSignature = LuCIURLBuilder.cookieSignature(for: cookies)
            self.reloadToken = reloadToken
        }
    }

    /// Awaits injection of all cookies into `WKHTTPCookieStore` before loading the target request.
    @MainActor
    static func injectCookies(_ cookies: [HTTPCookie], into store: any LuCICookieStoreProtocol) async {
        for cookie in cookies {
            await store.setCookie(cookie)
        }
    }
}

@MainActor
protocol LuCICookieStoreProtocol: AnyObject {
    func setCookie(_ cookie: HTTPCookie) async
}

extension WKHTTPCookieStore: LuCICookieStoreProtocol {}

// MARK: - WebView Navigation Controller

@MainActor
@Observable
final class LuCIWebViewController {
    fileprivate weak var webView: WKWebView?
    var canGoBack: Bool = false
    var canGoForward: Bool = false
    var pageTitle: String?

    func goBack() {
        webView?.goBack()
    }

    func goForward() {
        webView?.goForward()
    }

    func reloadPage() {
        webView?.reload()
    }

    fileprivate func syncState(from webView: WKWebView) {
        if canGoBack != webView.canGoBack {
            canGoBack = webView.canGoBack
        }
        if canGoForward != webView.canGoForward {
            canGoForward = webView.canGoForward
        }
        if let title = webView.title, !title.isEmpty, pageTitle != title {
            pageTitle = title
        }
    }
}

@MainActor
enum LuCISharedWebDataStore {
    private static var currentStore: WKWebsiteDataStore = .nonPersistent()
    private(set) static var storeGeneration: Int = 0

    static var shared: WKWebsiteDataStore {
        currentStore
    }

    static func reset() {
        currentStore = .nonPersistent()
        storeGeneration &+= 1
    }
}

enum LuCINavigationPolicy: Sendable {
    static func isAllowedWebScheme(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased() else { return false }
        return scheme == "http" || scheme == "https"
    }

    static func matchesRouterHost(_ url: URL, routerHost: String?) -> Bool {
        guard let targetHost = LANTrustDelegate.normalizeHost(url.host) else {
            return false
        }
        if let expectedHost = LANTrustDelegate.normalizeHost(routerHost) {
            return targetHost == expectedHost
        }
        return LANTrustDelegate.isLocalOrLANHost(targetHost)
    }
}

// MARK: - WKWebView NSViewRepresentable

struct LuCIWebView: NSViewRepresentable {
    let url: URL
    let cookies: [HTTPCookie]
    let reloadToken: UUID
    let controller: LuCIWebViewController?
    let onLoadingChanged: (@MainActor (Bool) -> Void)?
    let onTitleChanged: (@MainActor (String?) -> Void)?
    let onNavigationError: (@MainActor (String?) -> Void)?

    private static let defaultReloadToken = UUID(uuidString: "00000000-0000-0000-0000-000000000000") ?? UUID()

    init(
        url: URL,
        cookies: [HTTPCookie],
        reloadToken: UUID = LuCIWebView.defaultReloadToken,
        controller: LuCIWebViewController? = nil,
        onLoadingChanged: (@MainActor (Bool) -> Void)? = nil,
        onTitleChanged: (@MainActor (String?) -> Void)? = nil,
        onNavigationError: (@MainActor (String?) -> Void)? = nil
    ) {
        self.url = url
        self.cookies = cookies
        self.reloadToken = reloadToken
        self.controller = controller
        self.onLoadingChanged = onLoadingChanged
        self.onTitleChanged = onTitleChanged
        self.onNavigationError = onNavigationError
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(
            routerHost: url.host,
            controller: controller,
            onLoadingChanged: onLoadingChanged,
            onTitleChanged: onTitleChanged,
            onNavigationError: onNavigationError
        )
    }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = LuCISharedWebDataStore.shared
        config.preferences.javaScriptCanOpenWindowsAutomatically = false

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        controller?.webView = webView

        context.coordinator.loadIfNeeded(
            webView: webView,
            url: url,
            cookies: cookies,
            reloadToken: reloadToken
        )
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        context.coordinator.routerHost = url.host
        context.coordinator.controller = controller
        controller?.webView = webView
        context.coordinator.onLoadingChanged = onLoadingChanged
        context.coordinator.onTitleChanged = onTitleChanged
        context.coordinator.onNavigationError = onNavigationError

        context.coordinator.loadIfNeeded(
            webView: webView,
            url: url,
            cookies: cookies,
            reloadToken: reloadToken
        )
    }

    static func dismantleNSView(_ webView: WKWebView, coordinator: Coordinator) {
        coordinator.cancelPendingLoad()
        coordinator.controller = nil
        coordinator.onLoadingChanged = nil
        coordinator.onTitleChanged = nil
        coordinator.onNavigationError = nil
        webView.stopLoading()
        webView.navigationDelegate = nil
        webView.uiDelegate = nil
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        var routerHost: String?
        var controller: LuCIWebViewController?
        var onLoadingChanged: (@MainActor (Bool) -> Void)?
        var onTitleChanged: (@MainActor (String?) -> Void)?
        var onNavigationError: (@MainActor (String?) -> Void)?

        private var lastSignature: LuCIURLBuilder.LoadRequestSignature?
        private var lastFastURL: URL?
        private var lastFastReloadToken: UUID?
        private var lastFastCookies: [HTTPCookie] = []
        private var pendingLoadTask: Task<Void, Never>?

        init(
            routerHost: String?,
            controller: LuCIWebViewController?,
            onLoadingChanged: (@MainActor (Bool) -> Void)?,
            onTitleChanged: (@MainActor (String?) -> Void)?,
            onNavigationError: (@MainActor (String?) -> Void)?
        ) {
            self.routerHost = routerHost
            self.controller = controller
            self.onLoadingChanged = onLoadingChanged
            self.onTitleChanged = onTitleChanged
            self.onNavigationError = onNavigationError
        }

        func cancelPendingLoad() {
            pendingLoadTask?.cancel()
            pendingLoadTask = nil
        }

        func loadIfNeeded(
            webView: WKWebView,
            url: URL,
            cookies: [HTTPCookie],
            reloadToken: UUID
        ) {
            if lastFastURL == url,
               lastFastReloadToken == reloadToken,
               lastFastCookies.count == cookies.count,
               zip(lastFastCookies, cookies).allSatisfy({ $0 === $1 }) {
                return
            }

            let signature = LuCIURLBuilder.LoadRequestSignature(
                url: url,
                cookies: cookies,
                reloadToken: reloadToken
            )
            lastFastURL = url
            lastFastReloadToken = reloadToken
            lastFastCookies = cookies
            guard signature != lastSignature else { return }
            lastSignature = signature

            pendingLoadTask?.cancel()
            let cookiesToInject = cookies
            pendingLoadTask = Task { @MainActor [weak self, weak webView] in
                guard let self, let webView, !Task.isCancelled else { return }
                self.onNavigationError?(nil)
                self.onLoadingChanged?(true)

                let cookieStore = webView.configuration.websiteDataStore.httpCookieStore
                await LuCIURLBuilder.injectCookies(cookiesToInject, into: cookieStore)
                guard !Task.isCancelled else { return }

                var request = URLRequest(url: url)
                request.cachePolicy = .useProtocolCachePolicy
                webView.load(request)
            }
        }

        // MARK: WKNavigationDelegate

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            onNavigationError?(nil)
            onLoadingChanged?(true)
            controller?.syncState(from: webView)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            onLoadingChanged?(false)
            onTitleChanged?(webView.title)
            controller?.syncState(from: webView)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            handleNavigationFailure(error, webView: webView)
        }

        func webView(
            _ webView: WKWebView,
            didFailProvisionalNavigation navigation: WKNavigation!,
            withError error: Error
        ) {
            handleNavigationFailure(error, webView: webView)
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void
        ) {
            guard let targetURL = navigationAction.request.url else {
                decisionHandler(.cancel)
                return
            }
            if targetURL.absoluteString == "about:blank" {
                decisionHandler(.allow)
                return
            }
            guard LuCINavigationPolicy.isAllowedWebScheme(targetURL) else {
                decisionHandler(.cancel)
                return
            }
            let isMainFrame = navigationAction.targetFrame?.isMainFrame ?? true
            if isMainFrame {
                if LuCINavigationPolicy.matchesRouterHost(targetURL, routerHost: routerHost) {
                    decisionHandler(.allow)
                } else {
                    if navigationAction.navigationType == .linkActivated {
                        NSWorkspace.shared.open(targetURL)
                    }
                    decisionHandler(.cancel)
                }
                return
            }
            decisionHandler(LuCINavigationPolicy.matchesRouterHost(targetURL, routerHost: routerHost) ? .allow : .cancel)
        }

        func webView(
            _ webView: WKWebView,
            didReceive challenge: URLAuthenticationChallenge,
            completionHandler: @escaping @MainActor (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
        ) {
            LANTrustDelegate.handleAuthenticationChallenge(
                challenge,
                allowedHost: routerHost
            ) { disposition, credential in
                Task { @MainActor in
                    completionHandler(disposition, credential)
                }
            }
        }

        // MARK: WKUIDelegate

        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            guard navigationAction.navigationType == .linkActivated,
                  let targetURL = navigationAction.request.url,
                  LuCINavigationPolicy.isAllowedWebScheme(targetURL)
            else {
                return nil
            }
            if LuCINavigationPolicy.matchesRouterHost(targetURL, routerHost: routerHost) {
                webView.load(URLRequest(url: targetURL))
            } else {
                NSWorkspace.shared.open(targetURL)
            }
            return nil
        }

        func webView(
            _ webView: WKWebView,
            runJavaScriptAlertPanelWithMessage message: String,
            initiatedByFrame frame: WKFrameInfo,
            completionHandler: @escaping @MainActor () -> Void
        ) {
            let alert = NSAlert()
            alert.alertStyle = .informational
            alert.messageText = "LuCI 提示"
            alert.informativeText = message
            alert.addButton(withTitle: "确定")
            if let window = webView.window {
                alert.beginSheetModal(for: window) { _ in
                    Task { @MainActor in completionHandler() }
                }
            } else {
                alert.runModal()
                completionHandler()
            }
        }

        func webView(
            _ webView: WKWebView,
            runJavaScriptConfirmPanelWithMessage message: String,
            initiatedByFrame frame: WKFrameInfo,
            completionHandler: @escaping @MainActor (Bool) -> Void
        ) {
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = "LuCI 确认"
            alert.informativeText = message
            alert.addButton(withTitle: "确定")
            alert.addButton(withTitle: "取消")
            if let window = webView.window {
                alert.beginSheetModal(for: window) { response in
                    Task { @MainActor in completionHandler(response == .alertFirstButtonReturn) }
                }
            } else {
                let response = alert.runModal()
                completionHandler(response == .alertFirstButtonReturn)
            }
        }

        func webView(
            _ webView: WKWebView,
            runJavaScriptTextInputPanelWithPrompt prompt: String,
            defaultText: String?,
            initiatedByFrame frame: WKFrameInfo,
            completionHandler: @escaping @MainActor (String?) -> Void
        ) {
            let alert = NSAlert()
            alert.alertStyle = .informational
            alert.messageText = "LuCI 输入"
            alert.informativeText = prompt
            let inputField = NSTextField(frame: NSRect(x: 0, y: 0, width: 280, height: 24))
            inputField.stringValue = defaultText ?? ""
            alert.accessoryView = inputField
            alert.addButton(withTitle: "确定")
            alert.addButton(withTitle: "取消")
            if let window = webView.window {
                alert.beginSheetModal(for: window) { response in
                    Task { @MainActor in
                        completionHandler(response == .alertFirstButtonReturn ? inputField.stringValue : nil)
                    }
                }
            } else {
                let response = alert.runModal()
                completionHandler(response == .alertFirstButtonReturn ? inputField.stringValue : nil)
            }
        }

        private func handleNavigationFailure(_ error: Error, webView: WKWebView) {
            let nsError = error as NSError
            if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled {
                if !webView.isLoading {
                    onLoadingChanged?(false)
                }
                return
            }
            onLoadingChanged?(false)
            onNavigationError?(error.localizedDescription)
            controller?.syncState(from: webView)
        }
    }
}

// MARK: - LuCI Portal ViewModel (Status Gate + Port Config + Session Cookie Extraction)

@MainActor
@Observable
final class LuCIPortalViewModel {
    struct TimingConfiguration: Sendable {
        var pollInterval: Duration
        var initialInstallPollDelay: Duration

        static let production = TimingConfiguration(
            pollInterval: .seconds(1),
            initialInstallPollDelay: .seconds(4)
        )
    }

    let rpcClient: RPCClient
    let toastManager: ToastManager
    private(set) var currentSubpath: String?
    var initialSubpath: String? { currentSubpath }
    private let timing: TimingConfiguration

    var status: LuCIInstallStatus = .notInstalled
    var hasLoadedStatus: Bool = false
    var isLoadingStatus: Bool = false
    var statusErrorMessage: String?

    var localAccessConfig: LuCILocalAccessConfig?
    var targetURL: URL?
    var cookies: [HTTPCookie] = []
    var isAuthenticating: Bool = false
    var authErrorMessage: String?

    var isMutatingInstall: Bool = false
    var showUninstallDone: Bool = false
    var reloadToken: UUID = UUID()

    var isWebViewLoading: Bool = false
    var webViewNavigationError: String?
    var webViewTitle: String?

    @ObservationIgnored private var loadGeneration: Int = 0
    @ObservationIgnored private var isViewActive: Bool? = nil
    @ObservationIgnored private var authenticatedBaseURL: URL?
    @ObservationIgnored private let pollBox = PollingTaskBox()

    init(
        rpcClient: RPCClient,
        toastManager: ToastManager,
        initialSubpath: String? = nil,
        timing: TimingConfiguration = .production
    ) {
        self.rpcClient = rpcClient
        self.toastManager = toastManager
        self.currentSubpath = initialSubpath
        self.timing = timing
    }

    func updateSubpath(_ newSubpath: String?) {
        let normalizedNew = Self.normalizeSubpath(newSubpath)
        let normalizedOld = Self.normalizeSubpath(currentSubpath)
        guard normalizedNew != normalizedOld else { return }

        currentSubpath = newSubpath
        if status == .installed,
           let baseURL = authenticatedBaseURL ?? Self.extractLuCIBaseURL(from: targetURL) {
            let updatedURL = LuCIURLBuilder.targetURL(baseURL: baseURL, subpath: newSubpath)
            if updatedURL != targetURL {
                targetURL = updatedURL
                webViewNavigationError = nil
            }
        }
    }

    func activate() {
        isViewActive = true
    }

    func deactivate() {
        isViewActive = false
        loadGeneration &+= 1
        pollBox.cancel()
    }

    func loadStatusAndPortal(forceReauth: Bool = false) async {
        loadGeneration &+= 1
        let generation = loadGeneration

        if !hasLoadedStatus {
            isLoadingStatus = true
        }
        statusErrorMessage = nil

        defer {
            if generation == loadGeneration {
                isLoadingStatus = false
            }
        }

        do {
            let statusResp: LuCIStatusResponse = try await rpcClient.call(
                module: "luci",
                method: "get_status"
            )
            guard generation == loadGeneration, !Task.isCancelled else { return }

            let resolvedStatus = statusResp.installStatus
            let previousStatus = status
            if status != resolvedStatus {
                status = resolvedStatus
            }
            if !hasLoadedStatus {
                hasLoadedStatus = true
            }

            if previousStatus == .uninstalling && resolvedStatus == .notInstalled {
                if !showUninstallDone {
                    showUninstallDone = true
                }
            }

            if resolvedStatus == .installed {
                if showUninstallDone {
                    showUninstallDone = false
                }
                pollBox.cancel()
                if forceReauth || targetURL == nil || cookies.isEmpty {
                    if forceReauth {
                        LuCISharedWebDataStore.reset()
                    }
                    await authenticateLuCISession(generation: generation)
                }
            } else {
                // CRITICAL: NEVER fetch cookies or local-access ports when LuCI is not installed (status != 2).
                if authenticatedBaseURL != nil { authenticatedBaseURL = nil }
                if targetURL != nil { targetURL = nil }
                if !cookies.isEmpty {
                    cookies = []
                    LuCISharedWebDataStore.reset()
                }
                if authErrorMessage != nil { authErrorMessage = nil }
                if resolvedStatus.isBusyTransition {
                    startPolling()
                } else {
                    pollBox.cancel()
                }
            }
        } catch {
            guard generation == loadGeneration else { return }
            if !hasLoadedStatus {
                statusErrorMessage = error.localizedDescription
            }
        }
    }

    func authenticateLuCISession(generation: Int? = nil) async {
        guard status == .installed else { return }
        let activeGen = generation ?? loadGeneration

        isAuthenticating = true
        authErrorMessage = nil
        defer {
            if activeGen == loadGeneration {
                isAuthenticating = false
            }
        }

        do {
            let portConfig: LuCILocalAccessConfig = try await rpcClient.call(
                module: "local-access",
                method: "get_config"
            )
            guard activeGen == loadGeneration, !Task.isCancelled else { return }
            localAccessConfig = portConfig

            let authResult = try await rpcClient.fetchLuCISessionCookies(
                httpPort: portConfig.luciHTTPPort,
                httpsPort: portConfig.luciHTTPSPort,
                redirectHTTPS: portConfig.luciRedirectHTTPS
            )
            guard activeGen == loadGeneration, !Task.isCancelled else { return }

            authenticatedBaseURL = authResult.targetURL
            targetURL = LuCIURLBuilder.targetURL(
                baseURL: authResult.targetURL,
                subpath: currentSubpath
            )
            cookies = authResult.cookies
            reloadToken = UUID()
        } catch {
            guard activeGen == loadGeneration else { return }
            authErrorMessage = error.localizedDescription
        }
    }

    @discardableResult
    func installLuCI() async -> Bool {
        guard !isMutatingInstall else { return false }
        isMutatingInstall = true
        showUninstallDone = false
        defer { isMutatingInstall = false }

        do {
            try await rpcClient.callVoid(module: "luci", method: "install_luci")
            status = .installing
            toastManager.showInfo("已开始安装 LuCI，请稍候...")
            startPolling(initialDelay: timing.initialInstallPollDelay)
            return true
        } catch {
            if let code = Self.errorCode(from: error), code == 20002501 {
                toastManager.showError("路由器可用空间不足，无法安装 LuCI (20002501)。")
            } else {
                toastManager.showError("安装 LuCI 失败：\(error.localizedDescription)")
            }
            return false
        }
    }

    @discardableResult
    func uninstallLuCI() async -> Bool {
        guard !isMutatingInstall else { return false }
        isMutatingInstall = true
        defer { isMutatingInstall = false }

        do {
            try await rpcClient.callVoid(module: "luci", method: "uninstall_luci")
            authenticatedBaseURL = nil
            targetURL = nil
            cookies = []
            authErrorMessage = nil
            LuCISharedWebDataStore.reset()
            status = .uninstalling
            toastManager.showInfo("正在卸载 LuCI 及其依赖...")
            startPolling()
            return true
        } catch {
            toastManager.showError("卸载 LuCI 失败：\(error.localizedDescription)")
            return false
        }
    }

    func dismissUninstallDone() {
        showUninstallDone = false
    }

    func startPolling(initialDelay: Duration? = nil) {
        guard isViewActive != false else {
            pollBox.cancel()
            return
        }
        let token = pollBox.nextGeneration()
        let interval = timing.pollInterval
        let task = Task { [weak self] in
            if let initialDelay {
                try? await Task.sleep(for: initialDelay)
            }
            while !Task.isCancelled {
                guard let self,
                      self.pollBox.isCurrent(token),
                      self.isViewActive != false else { break }
                await self.loadStatusAndPortal()
                guard !Task.isCancelled,
                      self.pollBox.isCurrent(token),
                      self.isViewActive != false,
                      self.status.isBusyTransition else { break }
                try? await Task.sleep(for: interval)
            }
        }
        pollBox.setTask(task)
    }

    func stopPolling() {
        pollBox.cancel()
    }

    private static func errorCode(from error: Error) -> Int? {
        switch error {
        case let RPCError.apiError(code, _): return code
        case let RPCError.rpcError(code, _): return code
        default: return nil
        }
    }

    private static func normalizeSubpath(_ subpath: String?) -> String {
        guard let subpath else { return "" }
        var cleaned = subpath.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("/cgi-bin/luci/") {
            cleaned = String(cleaned.dropFirst("/cgi-bin/luci/".count))
        } else if cleaned.hasPrefix("cgi-bin/luci/") {
            cleaned = String(cleaned.dropFirst("cgi-bin/luci/".count))
        } else if cleaned == "/cgi-bin/luci" || cleaned == "cgi-bin/luci" {
            cleaned = ""
        }
        while cleaned.hasPrefix("/") {
            cleaned.removeFirst()
        }
        return cleaned
    }

    private static func extractLuCIBaseURL(from url: URL?) -> URL? {
        guard let url, var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return nil
        }
        components.path = "/cgi-bin/luci/"
        components.query = nil
        components.fragment = nil
        return components.url
    }
}

// MARK: - Reusable LuCI Container View (Applications & M4 System -> Advanced)

struct LuCIContainerView: View {
    @Bindable var appViewModel: RouterAppViewModel
    let title: String
    let subpath: String?
    let onClose: (() -> Void)?

    @State private var webController = LuCIWebViewController()
    @State private var showUninstallConfirm = false
    @State private var ownedModalPortalViewModel: LuCIPortalViewModel?

    private var portalViewModel: LuCIPortalViewModel {
        ownedModalPortalViewModel ?? appViewModel.luciPortalViewModel
    }

    init(
        appViewModel: RouterAppViewModel,
        title: String = "LuCI 高级管理界面",
        subpath: String? = nil,
        onClose: (() -> Void)? = nil
    ) {
        self._appViewModel = Bindable(appViewModel)
        self.title = title
        self.subpath = subpath
        self.onClose = onClose
        if onClose != nil {
            self._ownedModalPortalViewModel = State(
                initialValue: LuCIPortalViewModel(
                    rpcClient: appViewModel.rpcClient,
                    toastManager: appViewModel.toastManager,
                    initialSubpath: subpath
                )
            )
        }
    }

    private var reloadTrigger: AppsM3cLuCIReloadTrigger {
        AppsM3cLuCIReloadTrigger(
            connectionState: appViewModel.connectionState,
            subpath: subpath
        )
    }

    var body: some View {
        LoadingStateView(
            isLoading: portalViewModel.isLoadingStatus && !portalViewModel.hasLoadedStatus,
            errorMessage: portalViewModel.hasLoadedStatus ? nil : portalViewModel.statusErrorMessage,
            loadingMessage: "正在检查 LuCI 安装状态...",
            retryAction: {
                await portalViewModel.loadStatusAndPortal(forceReauth: true)
            }
        ) {
            Group {
                if portalViewModel.status == .installed {
                    installedContent
                } else {
                    statusManagementContent
                }
            }
        }
        .navigationTitle(title)
        .navigationSubtitle(onClose == nil && portalViewModel.status == .installed ? (portalViewModel.targetURL?.absoluteString ?? "") : "")
        .toolbar {
            if onClose == nil && portalViewModel.status == .installed {
                ToolbarItemGroup(placement: .navigation) {
                    Button {
                        webController.goBack()
                    } label: {
                        Label("后退", systemImage: "chevron.left")
                    }
                    .disabled(!webController.canGoBack)
                    .help("后退")

                    Button {
                        webController.goForward()
                    } label: {
                        Label("前进", systemImage: "chevron.right")
                    }
                    .disabled(!webController.canGoForward)
                    .help("前进")

                    Button {
                        webController.reloadPage()
                    } label: {
                        Label("刷新", systemImage: "arrow.clockwise")
                    }
                    .help("刷新页面")

                    if portalViewModel.isWebViewLoading || portalViewModel.isAuthenticating {
                        ProgressView()
                            .controlSize(.small)
                    }
                }

                ToolbarItemGroup(placement: .primaryAction) {
                    Button {
                        Task { await portalViewModel.loadStatusAndPortal(forceReauth: true) }
                    } label: {
                        Label("重新注入 Cookie", systemImage: "key.radiowaves.forward")
                    }
                    .help("重新登录并注入会话 Cookie")

                    if let url = portalViewModel.targetURL {
                        Button {
                            NSWorkspace.shared.open(url)
                        } label: {
                            Label("在浏览器中打开", systemImage: "safari")
                        }
                        .help("在外部浏览器中打开 LuCI")
                    }

                    Button(role: .destructive) {
                        showUninstallConfirm = true
                    } label: {
                        Label("卸载 LuCI", systemImage: "trash")
                    }
                    .help("卸载 LuCI 及其依赖组件")
                }
            }
        }
        .onAppear {
            portalViewModel.activate()
        }
        .onChange(of: subpath) { _, newSubpath in
            portalViewModel.updateSubpath(newSubpath)
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            portalViewModel.activate()
            portalViewModel.updateSubpath(subpath)
            await portalViewModel.loadStatusAndPortal()
        }
        .onDisappear {
            portalViewModel.deactivate()
        }
        .onReceive(NotificationCenter.default.publisher(for: .glRouterCertificateTrusted)) { _ in
            Task {
                await portalViewModel.loadStatusAndPortal(forceReauth: true)
            }
        }
        .confirmationDialog(
            "确认卸载 LuCI？",
            isPresented: $showUninstallConfirm,
            titleVisibility: .visible
        ) {
            Button("卸载 LuCI", role: .destructive) {
                Task { await portalViewModel.uninstallLuCI() }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("此操作将移除 LuCI 及其所有相关依赖项，卸载后可随时重新安装。")
        }
    }

    @ViewBuilder
    private var installedContent: some View {
        VStack(spacing: 0) {
            if onClose != nil {
                portalToolbar
                Divider()
            }

            if portalViewModel.isAuthenticating && portalViewModel.targetURL == nil {
                VStack(spacing: 12) {
                    ProgressView()
                    Text("正在登录 LuCI 并注入会话 Cookie...")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let authErr = portalViewModel.authErrorMessage, portalViewModel.targetURL == nil {
                ContentUnavailableView {
                    Label("LuCI 会话登录失败", systemImage: "exclamationmark.lock")
                } description: {
                    Text(authErr)
                } actions: {
                    Button("重新获取会话") {
                        Task { await portalViewModel.loadStatusAndPortal(forceReauth: true) }
                    }
                    .buttonStyle(.borderedProminent)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let url = portalViewModel.targetURL {
                if let navErr = portalViewModel.webViewNavigationError {
                    HStack(spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                        Text("页面加载异常：\(navErr)")
                            .font(.callout)
                        Spacer()
                        Button("重试") {
                            Task { await portalViewModel.loadStatusAndPortal(forceReauth: true) }
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color.orange.opacity(0.1))
                    Divider()
                }

                LuCIWebView(
                    url: url,
                    cookies: portalViewModel.cookies,
                    reloadToken: portalViewModel.reloadToken,
                    controller: webController,
                    onLoadingChanged: { isLoading in
                        if portalViewModel.isWebViewLoading != isLoading {
                            portalViewModel.isWebViewLoading = isLoading
                        }
                    },
                    onTitleChanged: { newTitle in
                        if portalViewModel.webViewTitle != newTitle {
                            portalViewModel.webViewTitle = newTitle
                        }
                    },
                    onNavigationError: { err in
                        if portalViewModel.webViewNavigationError != err {
                            portalViewModel.webViewNavigationError = err
                        }
                    }
                )
                .id(LuCISharedWebDataStore.storeGeneration)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private var portalToolbar: some View {
        HStack(spacing: 10) {
            Button {
                webController.goBack()
            } label: {
                Image(systemName: "chevron.left")
            }
            .disabled(!webController.canGoBack)
            .help("后退")
            .accessibilityLabel("后退")

            Button {
                webController.goForward()
            } label: {
                Image(systemName: "chevron.right")
            }
            .disabled(!webController.canGoForward)
            .help("前进")
            .accessibilityLabel("前进")

            Button {
                webController.reloadPage()
            } label: {
                Image(systemName: "arrow.clockwise")
            }
            .help("刷新页面")
            .accessibilityLabel("刷新页面")

            if portalViewModel.isWebViewLoading || portalViewModel.isAuthenticating {
                ProgressView()
                    .controlSize(.small)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text(portalViewModel.webViewTitle ?? title)
                    .font(.callout.weight(.medium))
                    .lineLimit(1)
                if let url = portalViewModel.targetURL {
                    Text(url.absoluteString)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .textSelection(.enabled)
                }
            }

            Spacer()

            Button("重新注入 Cookie") {
                Task { await portalViewModel.loadStatusAndPortal(forceReauth: true) }
            }
            .buttonStyle(.bordered)

            if let url = portalViewModel.targetURL {
                Link(destination: url) {
                    Label("在浏览器中打开", systemImage: "safari")
                }
                .buttonStyle(.bordered)
            }

            Button("卸载 LuCI", role: .destructive) {
                showUninstallConfirm = true
            }
            .buttonStyle(.bordered)

            if let onClose {
                Button("关闭") {
                    onClose()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var statusManagementContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                SectionCardView(
                    title: "OpenWrt LuCI 高级界面",
                    systemImage: "globe",
                    subtitle: "使用 OpenWrt 官方维护的 LuCI 界面管理高级设置与第三方 luci-app-* 插件"
                ) {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            StatusBadgeView(
                                text: portalViewModel.status.label,
                                tone: statusTone(for: portalViewModel.status)
                            )
                            Spacer()
                            if let onClose {
                                Button("关闭") {
                                    onClose()
                                }
                                .buttonStyle(.bordered)
                            }
                        }

                        Divider()

                        switch portalViewModel.status {
                        case .installing:
                            HStack(spacing: 12) {
                                ProgressView()
                                Text("正在下载并安装 LuCI，请保持路由器网络连接...")
                                    .font(.callout)
                            }
                        case .uninstalling:
                            HStack(spacing: 12) {
                                ProgressView()
                                Text("正在卸载 LuCI 及其依赖组件...")
                                    .font(.callout)
                            }
                        case .downloadFailed:
                            Text("LuCI 下载或安装失败，请检查路由器网络连接与可用存储空间后重试。")
                                .font(.callout)
                                .foregroundStyle(.red)
                            Button("重新安装 LuCI") {
                                Task { await portalViewModel.installLuCI() }
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(portalViewModel.isMutatingInstall)
                        case .notInstalled:
                            if portalViewModel.showUninstallDone {
                                Text("LuCI 已卸载完成，您可以随时重新安装。")
                                    .font(.callout)
                                    .foregroundStyle(.green)
                            } else {
                                Text("当前路由器尚未安装 LuCI。安装后可自动注入管理员会话 Cookie 并在原生窗口内访问第三方 LuCI 插件页面。")
                                    .font(.callout)
                                    .foregroundStyle(.secondary)
                            }
                            Button("立即安装 LuCI") {
                                Task { await portalViewModel.installLuCI() }
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(portalViewModel.isMutatingInstall)
                        case .installed:
                            EmptyView()
                        }
                    }
                }
            }
            .padding(24)
        }
    }

    private func statusTone(for status: LuCIInstallStatus) -> StatusBadgeView.StatusTone {
        switch status {
        case .installed: return .positive
        case .installing, .uninstalling: return .accent
        case .downloadFailed: return .critical
        case .notInstalled: return .neutral
        }
    }
}

private struct AppsM3cLuCIReloadTrigger: Equatable, Sendable {
    let connectionState: ConnectionState
    let subpath: String?
}
