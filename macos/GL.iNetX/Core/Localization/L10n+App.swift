import Foundation

extension L10n {
    enum App {
        static var closingWindowWillDiscardThese: String { String(localized: "app.closing_window_will_discard_these", defaultValue: "Closing the window will discard these drafts.") }
        static var collapseSecondaryGroups: String { String(localized: "app.collapse_secondary_groups", defaultValue: "Collapse Secondary Groups") }
        static var connectOverHttpAnyway: String { String(localized: "app.connect_over_http_anyway", defaultValue: "Connect over HTTP Anyway") }
        static var connectedOverPlaintextHttpSession: String { String(localized: "app.connected_over_plaintext_http_session", defaultValue: "Connected over plaintext HTTP. Session tokens and configuration data are sent unencrypted.") }
        static func connectingTo<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "app.connecting_to", defaultValue: "Connecting to \(p0)...")
        }
        static var connectionErrorClickForDetails: String { String(localized: "app.connection_error_click_for_details", defaultValue: "Connection Error · Click for details") }
        static var connectionSettings: String { String(localized: "app.connection_settings", defaultValue: "Connection Settings...") }
        static var continueEditing: String { String(localized: "app.continue_editing", defaultValue: "Continue Editing") }
        static var discardClose: String { String(localized: "app.discard_close", defaultValue: "Discard & Close") }
        static var discardQuit: String { String(localized: "app.discard_quit", defaultValue: "Discard & Quit") }
        static var discardSwitch: String { String(localized: "app.discard_switch", defaultValue: "Discard & Switch") }
        static var discardUnsavedChanges: String { String(localized: "app.discard_unsaved_changes", defaultValue: "Discard unsaved changes?") }
        static var disconnectedClickToConfigure: String { String(localized: "app.disconnected_click_to_configure", defaultValue: "Disconnected · Click to Configure") }
        static var expandAllNavigationGroups: String { String(localized: "app.expand_all_navigation_groups", defaultValue: "Expand All Navigation Groups") }
        static func hasUnsavedChanges<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
            let p0 = String(describing: arg0)
            let p1 = String(describing: arg1)
            return String(localized: "app.has_unsaved_changes", defaultValue: "“\(p0)” has unsaved changes. \(p1)")
        }
        static func hasUnsavedChangesSwitchingPages<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "app.has_unsaved_changes_switching_pages", defaultValue: "\"\(p0)\" has unsaved changes. Switching pages will discard them.")
        }
        static func httpUnencrypted<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "app.http_unencrypted", defaultValue: "HTTP (Unencrypted) · \(p0)")
        }
        static var navigate: String { String(localized: "app.navigate", defaultValue: "Navigate") }
        static func noFeaturesMatching<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "app.no_features_matching", defaultValue: "No features matching \"\(p0)\"")
        }
        static var notNow: String { String(localized: "app.not_now", defaultValue: "Not Now") }
        static var openConnectionSettings: String { String(localized: "app.open_connection_settings", defaultValue: "Open Connection Settings (⌘,)") }
        static var pageSwitch: String { String(localized: "app.page_switch", defaultValue: "Page Switch") }
        static var quittingAppWillDiscardThese: String { String(localized: "app.quitting_app_will_discard_these", defaultValue: "Quitting the app will discard these drafts.") }
        static var reconnectToRouter: String { String(localized: "app.reconnect_to_router", defaultValue: "Reconnect to Router") }
        static var refreshSystemStatus: String { String(localized: "app.refresh_system_status", defaultValue: "Refresh System Status") }
        static var routerHttpsCertificateChanged: String { String(localized: "app.router_https_certificate_changed", defaultValue: "Router HTTPS Certificate Changed") }
        static var savedConnectionUsesPlaintextHttp: String { String(localized: "app.saved_connection_uses_plaintext_http", defaultValue: "Saved Connection Uses Plaintext HTTP") }
        static func savedCredentialsDoNotHave<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "app.saved_credentials_do_not_have", defaultValue: "Saved credentials for (\(p0)) do not have HTTPS enabled. Continuing over HTTP sends session tokens and configuration data in plaintext on your local network. Upgrading to HTTPS is recommended.")
        }
        static var searchFeaturesK: String { String(localized: "app.search_features_k", defaultValue: "Search Features (⌘K)") }
        static var searchSidebarFeatures: String { String(localized: "app.search_sidebar_features", defaultValue: "Search sidebar features") }
        static var thisPage: String { String(localized: "app.this_page", defaultValue: "This Page") }
        static func tlsCertificateFingerprintHostDoes<T0: CustomStringConvertible, T1: CustomStringConvertible, T2: CustomStringConvertible>(_ arg0: T0, _ arg1: T1, _ arg2: T2) -> String {
            let p0 = String(describing: arg0)
            let p1 = String(describing: arg1)
            let p2 = String(describing: arg2)
            return String(localized: "app.tls_certificate_fingerprint_host_does", defaultValue: "The TLS certificate fingerprint for host \(p0) does not match the previously trusted record (possibly due to a firmware reset or a man-in-the-middle attack).\n\nPrevious Fingerprint: \(p1)\nNew Fingerprint: \(p2)")
        }
        static var trustNewCertificateReconnect: String { String(localized: "app.trust_new_certificate_reconnect", defaultValue: "Trust New Certificate & Reconnect") }
        static var upgradeToHttps: String { String(localized: "app.upgrade_to_https", defaultValue: "Upgrade to HTTPS") }
        static var upgradeToHttpsConnect: String { String(localized: "app.upgrade_to_https_connect", defaultValue: "Upgrade to HTTPS & Connect") }
    }
}
