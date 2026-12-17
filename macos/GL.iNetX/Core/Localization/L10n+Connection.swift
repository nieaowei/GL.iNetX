import Foundation

extension L10n {
    enum Connection {
        static var clearKeychainCredentials: String { String(localized: "connection.clear_keychain_credentials", defaultValue: "Clear Keychain Credentials") }
        static var clearSavedCredentials: String { String(localized: "connection.clear_saved_credentials", defaultValue: "Clear Saved Credentials") }
        static var clearSavedKeychainCredentials: String { String(localized: "connection.clear_saved_keychain_credentials", defaultValue: "Clear Saved Keychain Credentials") }
        static var clearedSavedRouterCredentialsKeychain: String { String(localized: "connection.cleared_saved_router_credentials_keychain", defaultValue: "Cleared saved router credentials from Keychain.") }
        static var connectSave: String { String(localized: "connection.connect_save", defaultValue: "Connect & Save") }
        static var credentialsSecurelySavedMacosKeychain: String { String(localized: "connection.credentials_securely_saved_macos_keychain", defaultValue: "Credentials securely saved to macOS Keychain.") }
        static var currentlyUsingPlaintextHttpConnection: String { String(localized: "connection.currently_using_plaintext_http_connection", defaultValue: "Currently using plaintext HTTP connection") }
        static var disconnectFromRouter: String { String(localized: "connection.disconnect_from_router", defaultValue: "Disconnect from Router") }
        static var disconnectedFromTheRouter: String { String(localized: "connection.disconnected_from_the_router", defaultValue: "Disconnected from the router.") }
        static var enterRouterAdminPassword: String { String(localized: "connection.enter_router_admin_password", defaultValue: "Enter router admin password") }
        static var enterUsernamePassword: String { String(localized: "connection.enter_username_password", defaultValue: "Please enter your username and password.") }
        static var enterValidRouterIpDomain: String { String(localized: "connection.enter_valid_router_ip_domain", defaultValue: "Please enter a valid router IP or domain name.") }
        static var httpModeSessionTokensLuci: String { String(localized: "connection.http_mode_session_tokens_luci", defaultValue: "In HTTP mode, session tokens, LuCI passwords, and configuration data are sent in plaintext over the LAN. Keeping HTTPS enabled is recommended.") }
        static var loginCredentialsEncryptedMacosKeychain: String { String(localized: "connection.login_credentials_encrypted_macos_keychain", defaultValue: "Login Credentials (encrypted in macOS Keychain)") }
        static var reconnectSave: String { String(localized: "connection.reconnect_save", defaultValue: "Reconnect & Save") }
        static var removesSavedRouterAddressUsername: String { String(localized: "connection.removes_saved_router_address_username", defaultValue: "Removes the saved router address, username, and password from macOS Keychain.") }
        static var routerConnectionSettings: String { String(localized: "connection.router_connection_settings", defaultValue: "Router Connection Settings") }
        static var routerIpOrHostname: String { String(localized: "connection.router_ip_or_hostname", defaultValue: "Router IP or Hostname") }
        static var saveToKeychainOnly: String { String(localized: "connection.save_to_keychain_only", defaultValue: "Save to Keychain Only") }
        static var supportsGlInet4X: String { String(localized: "connection.supports_gl_inet_4_x", defaultValue: "Supports GL.iNet 4.x firmware JSON-RPC 2.0 (challenge -> login). Passwords are signed locally with Unix crypt ($1$/$5$/$6$) + SHA-256 before sending.") }
        static var useHttpsAutoTrustLan: String { String(localized: "connection.use_https_auto_trust_lan", defaultValue: "Use HTTPS (Auto-trust LAN self-signed certificate)") }

        enum Keychain {
            static func keychainError<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "connection.keychain.keychain_error", defaultValue: "Keychain error (\(p0)).")
            }
            static func keychainErrorFormatted<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "connection.keychain.keychain_error_formatted", defaultValue: "Keychain error (\(p0)): \(p1)")
            }
            static var unableParseRouterCredentialsSaved: String { String(localized: "connection.keychain.unable_parse_router_credentials_saved", defaultValue: "Unable to parse router credentials saved in Keychain.") }
            static var unableToSerializeRouterCredentials: String { String(localized: "connection.keychain.unable_to_serialize_router_credentials", defaultValue: "Unable to serialize router credentials.") }
        }

        enum LuCI {
            static var back: String { String(localized: "connection.luci.back", defaultValue: "Back") }
            static var checkingLuciInstallationStatus: String { String(localized: "connection.luci.checking_luci_installation_status", defaultValue: "Checking LuCI installation status...") }
            static var downloadInstallationFailed: String { String(localized: "connection.luci.download_installation_failed", defaultValue: "Download/Installation failed") }
            static var downloadingInstallingLuciKeepRouter: String { String(localized: "connection.luci.downloading_installing_luci_keep_router", defaultValue: "Downloading and installing LuCI. Keep the router connected to the Internet...") }
            static var failedDownloadInstallLuciCheck: String { String(localized: "connection.luci.failed_download_install_luci_check", defaultValue: "Failed to download or install LuCI. Check your router's internet connection and available storage, then try again.") }
            static func failedToInstallLuci<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "connection.luci.failed_to_install_luci", defaultValue: "Failed to install LuCI: \(p0)")
            }
            static func failedToUninstallLuci<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "connection.luci.failed_to_uninstall_luci", defaultValue: "Failed to uninstall LuCI: \(p0)")
            }
            static var forward: String { String(localized: "connection.luci.forward", defaultValue: "Forward") }
            static var installLuciNow: String { String(localized: "connection.luci.install_luci_now", defaultValue: "Install LuCI Now") }
            static var installing: String { String(localized: "connection.luci.installing", defaultValue: "Installing...") }
            static var installingLuciPleaseWait: String { String(localized: "connection.luci.installing_luci_please_wait", defaultValue: "Installing LuCI, please wait...") }
            static var insufficientRouterStorageSpaceInstall: String { String(localized: "connection.luci.insufficient_router_storage_space_install", defaultValue: "Insufficient router storage space to install LuCI (20002501).") }
            static var luciAdvancedSettings: String { String(localized: "connection.luci.luci_advanced_settings", defaultValue: "LuCI Advanced Settings") }
            static var luciConfirmation: String { String(localized: "connection.luci.luci_confirmation", defaultValue: "LuCI Confirmation") }
            static var luciHasBeenUninstalledYou: String { String(localized: "connection.luci.luci_has_been_uninstalled_you", defaultValue: "LuCI has been uninstalled. You can reinstall it anytime.") }
            static var luciInput: String { String(localized: "connection.luci.luci_input", defaultValue: "LuCI Input") }
            static var luciNotInstalledRouterOnce: String { String(localized: "connection.luci.luci_not_installed_router_once", defaultValue: "LuCI is not installed on this router. Once installed, admin session cookies are injected automatically to open third-party LuCI plugins natively.") }
            static var luciNotice: String { String(localized: "connection.luci.luci_notice", defaultValue: "LuCI Notice") }
            static var luciSessionLoginFailed: String { String(localized: "connection.luci.luci_session_login_failed", defaultValue: "LuCI session login failed") }
            static var openLuciInExternalBrowser: String { String(localized: "connection.luci.open_luci_in_external_browser", defaultValue: "Open LuCI in External Browser") }
            static var openwrtLuciAdvancedUi: String { String(localized: "connection.luci.openwrt_luci_advanced_ui", defaultValue: "OpenWrt LuCI Advanced UI") }
            static func pageLoadError<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "connection.luci.page_load_error", defaultValue: "Page load error: \(p0)")
            }
            static var reInjectCookie: String { String(localized: "connection.luci.re_inject_cookie", defaultValue: "Re-inject Cookie") }
            static var refreshSession: String { String(localized: "connection.luci.refresh_session", defaultValue: "Refresh Session") }
            static var reinstallLuci: String { String(localized: "connection.luci.reinstall_luci", defaultValue: "Reinstall LuCI") }
            static var reloadPage: String { String(localized: "connection.luci.reload_page", defaultValue: "Reload Page") }
            static var signAgainInjectSessionCookie: String { String(localized: "connection.luci.sign_again_inject_session_cookie", defaultValue: "Sign In Again & Inject Session Cookie") }
            static var signingLuciInjectingSessionCookie: String { String(localized: "connection.luci.signing_luci_injecting_session_cookie", defaultValue: "Signing in to LuCI and injecting session cookie...") }
            static var uninstallLuci: String { String(localized: "connection.luci.uninstall_luci", defaultValue: "Uninstall LuCI") }
            static var uninstallLuciAndItsDependencies: String { String(localized: "connection.luci.uninstall_luci_and_its_dependencies", defaultValue: "Uninstall LuCI and its dependencies") }
            static var uninstallLuciQuestion: String { String(localized: "connection.luci.uninstall_luci_question", defaultValue: "Uninstall LuCI?") }
            static var uninstalling: String { String(localized: "connection.luci.uninstalling", defaultValue: "Uninstalling...") }
            static var uninstallingLuciAndItsDependencies: String { String(localized: "connection.luci.uninstalling_luci_and_its_dependencies", defaultValue: "Uninstalling LuCI and its dependencies...") }
            static var uninstallingLuciAndItsDependenciesMessage: String { String(localized: "connection.luci.uninstalling_luci_and_its_dependencies_message", defaultValue: "Uninstalling LuCI and its dependencies...") }
            static var useOfficialOpenwrtLuciInterface: String { String(localized: "connection.luci.use_official_openwrt_luci_interface", defaultValue: "Use the official OpenWrt LuCI interface to manage advanced settings and third-party luci-app-* plugins") }
            static var willRemoveLuciAllRelated: String { String(localized: "connection.luci.will_remove_luci_all_related", defaultValue: "This will remove LuCI and all related dependencies. You can reinstall it anytime.") }
        }

        enum RPC {
            static func apiError<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "connection.rpc.api_error", defaultValue: "API error [\(p0)]: \(p1)")
            }
            static var authenticationFailedSessionExpiredAccess: String { String(localized: "connection.rpc.authentication_failed_session_expired_access", defaultValue: "Authentication failed or session expired (Access denied). Please check your username and password.") }
            static var failedCreateTemporaryUploadFile: String { String(localized: "connection.rpc.failed_create_temporary_upload_file", defaultValue: "Failed to create temporary upload file.") }
            static func failedToParseResponseData<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "connection.rpc.failed_to_parse_response_data", defaultValue: "Failed to parse response data: \(p0)")
            }
            static var insufficientRouterMemoryReceiveFile: String { String(localized: "connection.rpc.insufficient_router_memory_receive_file", defaultValue: "Insufficient router memory to receive the file (HTTP 507).") }
            static func invalidRouterAddress<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "connection.rpc.invalid_router_address", defaultValue: "Invalid router address: \(p0)")
            }
            static func networkRequestFailed<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "connection.rpc.network_request_failed", defaultValue: "Network request failed: \(p0)")
            }
            static var routerConnectionDetailsNotConfigured: String { String(localized: "connection.rpc.router_connection_details_not_configured", defaultValue: "Router connection details are not configured yet.") }
            static func routerReturnedHttpError<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "connection.rpc.router_returned_http_error", defaultValue: "Router returned HTTP error (\(p0)).")
            }
            static var routerReturnedInvalidJsonRpc: String { String(localized: "connection.rpc.router_returned_invalid_json_rpc", defaultValue: "Router returned an invalid JSON-RPC 2.0 response.") }
            static func routerReturnedUnsupportedInsecureLogin<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "connection.rpc.router_returned_unsupported_insecure_login", defaultValue: "The router returned an unsupported or insecure login digest algorithm (\(p0)). Downgrade login was rejected.")
            }
            static func rpcError<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "connection.rpc.rpc_error", defaultValue: "RPC error [\(p0)]: \(p1)")
            }
            static var tooManyFailedLoginAttempts: String { String(localized: "connection.rpc.too_many_failed_login_attempts", defaultValue: "Too many failed login attempts. Please try again later.") }
            static func tooManyFailedLoginAttemptsTryAgainSeconds<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "connection.rpc.too_many_failed_login_attempts_try_again_seconds", defaultValue: "Too many failed login attempts. Try again in \(p0) seconds.")
            }
            static func unsupportedPasswordEncryptionAlgorithm<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "connection.rpc.unsupported_password_encryption_algorithm", defaultValue: "Unsupported password encryption algorithm: $\(p0)$.")
            }
            static var uploadedFileTooLargeExceeds: String { String(localized: "connection.rpc.uploaded_file_too_large_exceeds", defaultValue: "Uploaded file is too large and exceeds router limit (HTTP 413).") }
        }
    }
}
