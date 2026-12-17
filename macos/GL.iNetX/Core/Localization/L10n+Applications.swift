import Foundation

extension L10n {
    enum Apps {
        static func addedUser<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "apps.added_user", defaultValue: "Added user \(p0)")
        }
        static var adguardHomeConfigurationApplied: String { String(localized: "apps.adguard_home_configuration_applied", defaultValue: "AdGuard Home configuration applied") }
        static var adguardHomeDisabled: String { String(localized: "apps.adguard_home_disabled", defaultValue: "AdGuard Home disabled") }
        static var all: String { String(localized: "apps.all", defaultValue: "All") }
        static var allSharedFoldersRemoved: String { String(localized: "apps.all_shared_folders_removed", defaultValue: "All shared folders removed") }
        static var availableUpdates: String { String(localized: "apps.available_updates", defaultValue: "Available Updates") }
        static var awaitingAdminApproval: String { String(localized: "apps.awaiting_admin_approval", defaultValue: "Awaiting Admin Approval") }
        static var awaitingBinding: String { String(localized: "apps.awaiting_binding", defaultValue: "Awaiting Binding") }
        static var awaitingNetworkAuthorization: String { String(localized: "apps.awaiting_network_authorization", defaultValue: "Awaiting Network Authorization") }
        static var basic: String { String(localized: "apps.basic", defaultValue: "Basic") }
        static var boundOnline: String { String(localized: "apps.bound_online", defaultValue: "Bound & Online") }
        static func cannotUseRouterAdministratorUsername<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "apps.cannot_use_router_administrator_username", defaultValue: "Cannot use the router administrator username \"\(p0)\".")
        }
        static var cellular: String { String(localized: "apps.cellular", defaultValue: "Cellular") }
        static var configurationSynced: String { String(localized: "apps.configuration_synced", defaultValue: "Configuration synced") }
        static var connectedToNetwork: String { String(localized: "apps.connected_to_network", defaultValue: "Connected to Network") }
        static var connectionError: String { String(localized: "apps.connection_error", defaultValue: "Connection Error") }
        static var copyLink: String { String(localized: "apps.copy_link", defaultValue: "Copy Link") }
        static var copyLogs: String { String(localized: "apps.copy_logs", defaultValue: "Copy Logs") }
        static var ddnsDomainResolvedDeviceS: String { String(localized: "apps.ddns_domain_resolved_device_s", defaultValue: "DDNS domain resolved to this device's public IP.") }
        static func ddnsResolutionTestFailed<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "apps.ddns_resolution_test_failed", defaultValue: "DDNS resolution test failed: \(p0)")
        }
        static var deletedAllUsers: String { String(localized: "apps.deleted_all_users", defaultValue: "Deleted all users") }
        static func deletedUser<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "apps.deleted_user", defaultValue: "Deleted user \(p0)")
        }
        static var discardChanges: String { String(localized: "apps.discard_changes", defaultValue: "Discard Changes") }
        static var disconnectedInitializing: String { String(localized: "apps.disconnected_initializing", defaultValue: "Disconnected / Initializing") }
        static var dnsRecordDdnsDomainWas: String { String(localized: "apps.dns_record_ddns_domain_was", defaultValue: "DNS record for this DDNS domain was not found on the DNS server. Propagation typically takes up to 10 minutes; verify your internet connection and try again.") }
        static var dynamicDnsEnabledSyncingRecords: String { String(localized: "apps.dynamic_dns_enabled_syncing_records", defaultValue: "Dynamic DNS enabled, syncing records...") }
        static var dynamicDnsTurnedOff: String { String(localized: "apps.dynamic_dns_turned_off", defaultValue: "Dynamic DNS turned off") }
        static func enabledRuleAlreadyUsesSame<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
            let p0 = String(describing: arg0)
            let p1 = String(describing: arg1)
            return String(localized: "apps.enabled_rule_already_uses_same", defaultValue: "An enabled rule already uses the same address \(p0) and port \(p1).")
        }
        static var enterValidIpv4MulticastAddress: String { String(localized: "apps.enter_valid_ipv4_multicast_address", defaultValue: "Please enter a valid IPv4 multicast address (224.0.0.0–239.255.255.255) or broadcast address 255.255.255.255 (mDNS 224.0.0.251 is not supported).") }
        static var enterValidRepositoryUrlE: String { String(localized: "apps.enter_valid_repository_url_e", defaultValue: "Please enter a valid repository URL (e.g., https://..., up to 1024 characters).") }
        static var errorsWarningsOnly: String { String(localized: "apps.errors_warnings_only", defaultValue: "Errors / Warnings Only") }
        static var ethernetWan: String { String(localized: "apps.ethernet_wan", defaultValue: "Ethernet WAN") }
        static var ethernetWan2: String { String(localized: "apps.ethernet_wan_2", defaultValue: "Ethernet WAN 2") }
        static var exitNodeListRefreshed: String { String(localized: "apps.exit_node_list_refreshed", defaultValue: "Exit node list refreshed") }
        static func failedFetchTailscaleAuthorizationLink<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "apps.failed_fetch_tailscale_authorization_link", defaultValue: "Failed to fetch Tailscale authorization link: \(p0)")
        }
        static func failedLoadAdguardHomeConfiguration<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "apps.failed_load_adguard_home_configuration", defaultValue: "Failed to load AdGuard Home configuration: \(p0)")
        }
        static func failedLoadNetworkStorageStatus<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "apps.failed_load_network_storage_status", defaultValue: "Failed to load Network Storage status: \(p0)")
        }
        static func failedLogOutTailscale<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "apps.failed_log_out_tailscale", defaultValue: "Failed to log out of Tailscale: \(p0)")
        }
        static var failedObtainValidTailscaleAuthorization: String { String(localized: "apps.failed_obtain_valid_tailscale_authorization", defaultValue: "Failed to obtain a valid Tailscale authorization URL.") }
        static func failedSaveAdguardHomeSettings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "apps.failed_save_adguard_home_settings", defaultValue: "Failed to save AdGuard Home settings: \(p0)")
        }
        static func failedStartNetworkStorageService<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "apps.failed_start_network_storage_service", defaultValue: "Failed to start Network Storage service: \(p0)")
        }
        static func failedToAddShare<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "apps.failed_to_add_share", defaultValue: "Failed to add share: \(p0)")
        }
        static func failedToChangeUserPassword<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "apps.failed_to_change_user_password", defaultValue: "Failed to change user password: \(p0)")
        }
        static func failedToEjectSafely<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "apps.failed_to_eject_safely", defaultValue: "Failed to eject safely: \(p0)")
        }
        static func failedToFetchDdnsSettings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "apps.failed_to_fetch_ddns_settings", defaultValue: "Failed to fetch DDNS settings: \(p0)")
        }
        static func failedToLoadTailscaleConfiguration<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "apps.failed_to_load_tailscale_configuration", defaultValue: "Failed to load Tailscale configuration: \(p0)")
        }
        static func failedToLoadZerotierConfiguration<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "apps.failed_to_load_zerotier_configuration", defaultValue: "Failed to load ZeroTier configuration: \(p0)")
        }
        static func failedToReadDirectory<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "apps.failed_to_read_directory", defaultValue: "Failed to read directory: \(p0)")
        }
        static func failedToRefreshExitNodes<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "apps.failed_to_refresh_exit_nodes", defaultValue: "Failed to refresh exit nodes: \(p0)")
        }
        static func failedToRemoveShare<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "apps.failed_to_remove_share", defaultValue: "Failed to remove share: \(p0)")
        }
        static func failedToSaveDdnsSettings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "apps.failed_to_save_ddns_settings", defaultValue: "Failed to save DDNS settings: \(p0)")
        }
        static func failedToSaveProtocolSettings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "apps.failed_to_save_protocol_settings", defaultValue: "Failed to save protocol settings: \(p0)")
        }
        static func failedToSaveTailscaleSettings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "apps.failed_to_save_tailscale_settings", defaultValue: "Failed to save Tailscale settings: \(p0)")
        }
        static func failedToSaveZerotierSettings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "apps.failed_to_save_zerotier_settings", defaultValue: "Failed to save ZeroTier settings: \(p0)")
        }
        static func failedToUpdateShare<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "apps.failed_to_update_share", defaultValue: "Failed to update share: \(p0)")
        }
        static var feedNameContainsUnsupportedCharacters: String { String(localized: "apps.feed_name_contains_unsupported_characters", defaultValue: "Feed name contains unsupported characters (no spaces or non-ASCII characters).") }
        static var feedNameMustBetween1: String { String(localized: "apps.feed_name_must_between_1", defaultValue: "Feed name must be between 1 and 100 characters.") }
        static var filenameCannotContainSlashesColons: String { String(localized: "apps.filename_cannot_contain_slashes_colons", defaultValue: "Filename cannot contain slashes, colons, or control characters.") }
        static var filenameCannotStartContain: String { String(localized: "apps.filename_cannot_start_contain", defaultValue: "Filename cannot start with '.' or contain '..'.") }
        static var globalGoodcloudWwwGoodcloudXyz: String { String(localized: "apps.global_goodcloud_www_goodcloud_xyz", defaultValue: "Global / GoodCloud (www.goodcloud.xyz)") }
        static var insufficientStorageMemoryDeviceInstall: String { String(localized: "apps.insufficient_storage_memory_device_install", defaultValue: "Insufficient storage/memory on the device to install packages (20002501).") }
        static var invalidOrExpiredToken: String { String(localized: "apps.invalid_or_expired_token", defaultValue: "Invalid or expired token") }
        static var ipResolvedDdnsDomainDiffers: String { String(localized: "apps.ip_resolved_ddns_domain_differs", defaultValue: "The IP resolved from the DDNS domain differs from this device's WAN IP. If behind an upstream NAT/modem, configure port forwarding on the upstream router; if a VPN client is enabled, ensure GL.iNet services bypass the VPN.") }
        static var loginAuthorizationRequired: String { String(localized: "apps.login_authorization_required", defaultValue: "Login Authorization Required") }
        static var logs: String { String(localized: "apps.logs", defaultValue: "Logs") }
        static var mainlandChinaCloudGlInet: String { String(localized: "apps.mainland_china_cloud_gl_inet", defaultValue: "Mainland China (cloud.gl-inet.cn)") }
        static var maximumNumberSharedFoldersReached: String { String(localized: "apps.maximum_number_shared_folders_reached", defaultValue: "Maximum number of shared folders reached (up to 10) [-2].") }
        static var moduleSwitch: String { String(localized: "apps.module_switch", defaultValue: "Module Switch") }
        static func mustValidIntegerBetween1<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "apps.must_valid_integer_between_1", defaultValue: "\(p0) must be a valid integer between 1 and 65535.")
        }
        static var networkNotFound: String { String(localized: "apps.network_not_found", defaultValue: "Network not found") }
        static var networkStorageServiceStarted: String { String(localized: "apps.network_storage_service_started", defaultValue: "Network storage service started") }
        static var neverRefreshed: String { String(localized: "apps.never_refreshed", defaultValue: "Never refreshed") }
        static var noDnsRecordsResolvedYet: String { String(localized: "apps.no_dns_records_resolved_yet", defaultValue: "No DNS records resolved yet") }
        static var noInternetConnectionCannotUpdate: String { String(localized: "apps.no_internet_connection_cannot_update", defaultValue: "No internet connection; cannot update software repository (-2).") }
        static var noLogEntries: String { String(localized: "apps.no_log_entries", defaultValue: "No log entries") }
        static var noViewAvailableFeatureModule: String { String(localized: "apps.no_view_available_feature_module", defaultValue: "No view is available for this feature module yet.") }
        static var notStarted: String { String(localized: "apps.not_started", defaultValue: "Not Started") }
        static var passwordMayOnlyContainNumbers: String { String(localized: "apps.password_may_only_contain_numbers", defaultValue: "Password may only contain numbers, uppercase or lowercase letters, and special characters !@#$%^&*()_+.") }
        static var passwordMust1064Characters: String { String(localized: "apps.password_must_10_64_characters", defaultValue: "Password must be 10–64 characters long.") }
        static var passwordMustContainLeastTwo: String { String(localized: "apps.password_must_contain_least_two", defaultValue: "Password must contain at least two of the following: numbers, lowercase letters, uppercase letters, and special symbols.") }
        static var path: String { String(localized: "apps.path", defaultValue: "Path") }
        static var pleaseEnterAProfileFilename: String { String(localized: "apps.please_enter_a_profile_filename", defaultValue: "Please enter a profile filename.") }
        static var pleaseEnterAShareName: String { String(localized: "apps.please_enter_a_share_name", defaultValue: "Please enter a share name.") }
        static var portAlreadyUseChooseAnother: String { String(localized: "apps.port_already_use_choose_another", defaultValue: "Port is already in use; choose another port [-1].") }
        static func portMustValidIntegerBetween<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "apps.port_must_valid_integer_between", defaultValue: "\(p0) port must be a valid integer between 1 and 65535.")
        }
        static func portReservedDnsDhcpSsdp<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "apps.port_reserved_dns_dhcp_ssdp", defaultValue: "Port \(p0) is reserved for DNS/DHCP/SSDP/mDNS and cannot be used for relay.")
        }
        static var repeaterWwan: String { String(localized: "apps.repeater_wwan", defaultValue: "Repeater WWAN") }
        static func repositoryNameAlreadyExists<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "apps.repository_name_already_exists", defaultValue: "Repository name \"\(p0)\" already exists.")
        }
        static var resolved: String { String(localized: "apps.resolved", defaultValue: "Resolved") }
        static var resolvedIpDoesNotMatch: String { String(localized: "apps.resolved_ip_does_not_match", defaultValue: "Resolved IP does not match device WAN IP") }
        static var restartService: String { String(localized: "apps.restart_service", defaultValue: "Restart Service") }
        static var ruleNameMustBetween1: String { String(localized: "apps.rule_name_must_between_1", defaultValue: "Rule name must be between 1 and 80 characters.") }
        static func safelyEjectedDisk<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "apps.safely_ejected_disk", defaultValue: "Safely ejected disk \(p0)")
        }
        static var saveApply: String { String(localized: "apps.save_apply", defaultValue: "Save & Apply") }
        static var savedFileServiceProtocolSettings: String { String(localized: "apps.saved_file_service_protocol_settings", defaultValue: "Saved file service protocol settings") }
        static var searchLogKeywords: String { String(localized: "apps.search_log_keywords", defaultValue: "Search log keywords...") }
        static var select216DistinctLogical: String { String(localized: "apps.select_2_16_distinct_logical", defaultValue: "Select 2 to 16 distinct logical networks for a bidirectional rule.") }
        static var selectFolderPathShare: String { String(localized: "apps.select_folder_path_share", defaultValue: "Please select a folder path to share.") }
        static var selectLeastOneSourceNetwork: String { String(localized: "apps.select_least_one_source_network", defaultValue: "Select at least one source network for a unidirectional rule.") }
        static var selectOutputNetworkDifferentInput: String { String(localized: "apps.select_output_network_different_input", defaultValue: "Please select an output network different from the input network.") }
        static var selectValidTailscaleExitNode: String { String(localized: "apps.select_valid_tailscale_exit_node", defaultValue: "Please select a valid Tailscale exit node IP.") }
        static var settingsSavedAndApplied: String { String(localized: "apps.settings_saved_and_applied", defaultValue: "Settings saved and applied") }
        static func shareAlreadyExistsDirectory<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "apps.share_already_exists_directory", defaultValue: "A \(p0) share already exists for this directory.")
        }
        static var shareNameCannotContainCharacters: String { String(localized: "apps.share_name_cannot_contain_characters", defaultValue: "Share name cannot contain \\ / : * ? \" ' < > | ] characters.") }
        static var shareNameCannotExceed80: String { String(localized: "apps.share_name_cannot_exceed_80", defaultValue: "Share name cannot exceed 80 bytes.") }
        static var shareNameCannotStartWith: String { String(localized: "apps.share_name_cannot_start_with", defaultValue: "Share name cannot start with . \\ / : * ? \" ' < > |.") }
        static func shareNamedAlreadyExistsUnder<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "apps.share_named_already_exists_under", defaultValue: "A share named \"\(p0)\" already exists under this protocol.")
        }
        static var sharedFolderAdded: String { String(localized: "apps.shared_folder_added", defaultValue: "Shared folder added") }
        static var sharedFolderRemoved: String { String(localized: "apps.shared_folder_removed", defaultValue: "Shared folder removed") }
        static var sharingSettingsUpdated: String { String(localized: "apps.sharing_settings_updated", defaultValue: "Sharing settings updated") }
        static var signedOutOfTailscale: String { String(localized: "apps.signed_out_of_tailscale", defaultValue: "Signed out of Tailscale") }
        static var start: String { String(localized: "apps.start", defaultValue: "Start") }
        static var startOnBoot: String { String(localized: "apps.start_on_boot", defaultValue: "Start on Boot") }
        static func status<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "apps.status", defaultValue: "Status (\(p0))")
        }
        static var stopService: String { String(localized: "apps.stop_service", defaultValue: "Stop Service") }
        static var tailscaleConfigurationApplied: String { String(localized: "apps.tailscale_configuration_applied", defaultValue: "Tailscale configuration applied") }
        static var tailscaleDisabled: String { String(localized: "apps.tailscale_disabled", defaultValue: "Tailscale disabled") }
        static var udpPortMustBetween1: String { String(localized: "apps.udp_port_must_between_1", defaultValue: "UDP port must be between 1 and 65535.") }
        static var unsavedChanges: String { String(localized: "apps.unsaved_changes", defaultValue: "Unsaved Changes") }
        static func updatedPasswordForUser<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "apps.updated_password_for_user", defaultValue: "Updated password for user \(p0)")
        }
        static var usbNetwork: String { String(localized: "apps.usb_network", defaultValue: "USB Network") }
        static var userReserved: String { String(localized: "apps.user_reserved", defaultValue: "User Reserved") }
        static func usernameAlreadyExists<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "apps.username_already_exists", defaultValue: "Username \"\(p0)\" already exists.")
        }
        static var usernameCanOnlyContainLetters: String { String(localized: "apps.username_can_only_contain_letters", defaultValue: "Username can only contain letters and numbers.") }
        static var usernameMust464Characters: String { String(localized: "apps.username_must_4_64_characters", defaultValue: "Username must be 4–64 characters long.") }
        static var verifyingToken: String { String(localized: "apps.verifying_token", defaultValue: "Verifying token") }
        static func version<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "apps.version", defaultValue: "Version: \(p0)")
        }
        static func webdavPortBlockedBrowsersDefault<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "apps.webdav_port_blocked_browsers_default", defaultValue: "WebDAV port \(p0) is blocked by browsers by default. Please choose another port.")
        }
        static var whenZerotierEnabledNetworkId: String { String(localized: "apps.when_zerotier_enabled_network_id", defaultValue: "When ZeroTier is enabled, Network ID must be 16 hexadecimal characters (0–9, a–f).") }
        static var zerotierConfigurationApplied: String { String(localized: "apps.zerotier_configuration_applied", defaultValue: "ZeroTier configuration applied") }
        static var zerotierDisabled: String { String(localized: "apps.zerotier_disabled", defaultValue: "ZeroTier disabled") }

        enum AdGuard {
            static var activeClients: String { String(localized: "apps.adguard.active_clients", defaultValue: "Active Clients") }
            static var adguardHomeHandlesClientDns: String { String(localized: "apps.adguard.adguard_home_handles_client_dns", defaultValue: "AdGuard Home Handles Client DNS Requests") }
            static var adguardHomeHandlesRequestsVpn: String { String(localized: "apps.adguard.adguard_home_handles_requests_vpn", defaultValue: "AdGuard Home Handles Requests from VPN Clients") }
            static var adguardHomeSettings: String { String(localized: "apps.adguard.adguard_home_settings", defaultValue: "AdGuard Home Settings") }
            static var adguardHomeStartingStatsNot: String { String(localized: "apps.adguard.adguard_home_starting_stats_not", defaultValue: "AdGuard Home is starting or stats are not ready yet. Retrying automatically...") }
            static func avgProcessingTimeMs<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "apps.adguard.avg_processing_time_ms", defaultValue: "\(p0) · Avg. processing time \(p1) ms")
            }
            static var blocked: String { String(localized: "apps.adguard.blocked", defaultValue: "Blocked") }
            static var blockedByFilter: String { String(localized: "apps.adguard.blocked_by_filter", defaultValue: "Blocked by Filter") }
            static var byDay: String { String(localized: "apps.adguard.by_day", defaultValue: "By Day") }
            static var byHour: String { String(localized: "apps.adguard.by_hour", defaultValue: "By Hour") }
            static var dnsQueryStatistics: String { String(localized: "apps.adguard.dns_query_statistics", defaultValue: "DNS Query Statistics") }
            static var enableAdguardHome: String { String(localized: "apps.adguard.enable_adguard_home", defaultValue: "Enable AdGuard Home") }
            static func lastDays<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.adguard.last_days", defaultValue: "Last \(p0) Days")
            }
            static var loadingAdguardHomeSettings: String { String(localized: "apps.adguard.loading_adguard_home_settings", defaultValue: "Loading AdGuard Home settings...") }
            static var malwarePhishingBlocking: String { String(localized: "apps.adguard.malware_phishing_blocking", defaultValue: "Malware/Phishing Blocking") }
            static var networkWideAdTrackerBlocking: String { String(localized: "apps.adguard.network_wide_ad_tracker_blocking", defaultValue: "Network-wide ad and tracker blocking DNS server; filters malicious domains via upstream rules when enabled") }
            static var noStatisticsAvailable: String { String(localized: "apps.adguard.no_statistics_available", defaultValue: "No statistics available") }
            static var openAdguardDashboard: String { String(localized: "apps.adguard.open_adguard_dashboard", defaultValue: "Open AdGuard Dashboard") }
            static var parentalControlsSafesearch: String { String(localized: "apps.adguard.parental_controls_safesearch", defaultValue: "Parental Controls / SafeSearch") }
            static var refreshStatisticsNow: String { String(localized: "apps.adguard.refresh_statistics_now", defaultValue: "Refresh Statistics Now") }
            static var refreshing: String { String(localized: "apps.adguard.refreshing", defaultValue: "Refreshing...") }
            static func requestTrend<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.adguard.request_trend", defaultValue: "Request Trend (\(p0))")
            }
            static var requests: String { String(localized: "apps.adguard.requests", defaultValue: "Requests") }
            static var statisticsEndpointNotReadyYet: String { String(localized: "apps.adguard.statistics_endpoint_not_ready_yet", defaultValue: "Statistics endpoint not ready yet (HTTP 502); configuration status is normal") }
            static var statisticsOverview: String { String(localized: "apps.adguard.statistics_overview", defaultValue: "Statistics Overview") }
            static var topBlockedDomains: String { String(localized: "apps.adguard.top_blocked_domains", defaultValue: "Top Blocked Domains") }
            static var topRequestedDomains: String { String(localized: "apps.adguard.top_requested_domains", defaultValue: "Top Requested Domains") }
            static func totalBlocked<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "apps.adguard.total_blocked", defaultValue: "Total: \(p0) · Blocked: \(p1)")
            }
            static var totalDnsQueries: String { String(localized: "apps.adguard.total_dns_queries", defaultValue: "Total DNS Queries") }
            static var totalQueries: String { String(localized: "apps.adguard.total_queries", defaultValue: "Total Queries") }
            static var upstreamDns: String { String(localized: "apps.adguard.upstream_dns", defaultValue: "Upstream DNS") }
            static var whenHandleClientDnsRequests: String { String(localized: "apps.adguard.when_handle_client_dns_requests", defaultValue: "When \"Handle Client DNS Requests\" is enabled, the router forwards LAN DNS queries to AdGuard Home for resolution and filtering.") }
        }

        enum Avahi {
            static var avahiMdnsDnsSdService: String { String(localized: "apps.avahi.avahi_mdns_dns_sd_service", defaultValue: "Avahi mDNS / DNS-SD Service") }
            static var avahiSystemLog: String { String(localized: "apps.avahi.avahi_system_log", defaultValue: "Avahi System Log") }
            static func defaultLabel<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.avahi.default", defaultValue: "Default: \(p0)")
            }
            static var disableUmdns: String { String(localized: "apps.avahi.disable_umdns", defaultValue: "Disable umdns") }
            static var enableUmdns: String { String(localized: "apps.avahi.enable_umdns", defaultValue: "Enable umdns") }
            static var goToBasicSettings: String { String(localized: "apps.avahi.go_to_basic_settings", defaultValue: "Go to Basic Settings") }
            static var loadingAvahiDaemonSettings: String { String(localized: "apps.avahi.loading_avahi_daemon_settings", defaultValue: "Loading Avahi Daemon settings...") }
            static var manageMdnsDnsSdDevice: String { String(localized: "apps.avahi.manage_mdns_dns_sd_device", defaultValue: "Manage mDNS / DNS-SD device discovery and service advertising on the LAN; disabling umdns is recommended to avoid conflicts") }
            static var mdnsReflectionEnabledWithoutRestricting: String { String(localized: "apps.avahi.mdns_reflection_enabled_without_restricting", defaultValue: "mDNS reflection is enabled without restricting allowed interfaces, which may expose services to the WAN. Restrict allowed interfaces in Basic Settings.") }
            static var mdnsReflector: String { String(localized: "apps.avahi.mdns_reflector", defaultValue: "mDNS Reflector") }
            static var noNo: String { String(localized: "apps.avahi.no_no", defaultValue: "No (no)") }
            static var reflector: String { String(localized: "apps.avahi.reflector", defaultValue: "Reflector") }
            static var release: String { String(localized: "apps.avahi.release", defaultValue: "Release") }
            static var restartAvahiService: String { String(localized: "apps.avahi.restart_avahi_service", defaultValue: "Restart Avahi service?") }
            static var securityWarning: String { String(localized: "apps.avahi.security_warning", defaultValue: "Security Warning") }
            static var selectDefaultLeaveBlankUse: String { String(localized: "apps.avahi.select_default_leave_blank_use", defaultValue: "Select \"Default\" or leave blank to use Avahi's system default") }
            static var servicePublishing: String { String(localized: "apps.avahi.service_publishing", defaultValue: "Service Publishing") }
            static var showLast200SystemLog: String { String(localized: "apps.avahi.show_last_200_system_log", defaultValue: "Show the last 200 system log entries containing avahi") }
            static var stopAvahiService: String { String(localized: "apps.avahi.stop_avahi_service", defaultValue: "Stop Avahi service?") }
            static var stoppingRestartingAvahiWillBriefly: String { String(localized: "apps.avahi.stopping_restarting_avahi_will_briefly", defaultValue: "Stopping or restarting Avahi will briefly interrupt LAN mDNS / DNS-SD service discovery.") }
            static var systemDefault: String { String(localized: "apps.avahi.system_default", defaultValue: "System Default") }
            static var umdnsDisabled: String { String(localized: "apps.avahi.umdns_disabled", defaultValue: "umdns disabled") }
            static var umdnsRunningRecommendedToDisable: String { String(localized: "apps.avahi.umdns_running_recommended_to_disable", defaultValue: "umdns running (recommended to disable)") }
            static var yesYes: String { String(localized: "apps.avahi.yes_yes", defaultValue: "Yes (yes)") }
        }

        enum DDNS {
            static var adminPanelYouCanToggle: String { String(localized: "apps.ddns.admin_panel_you_can_toggle", defaultValue: "In Admin Panel, you can toggle HTTPS/SSH remote access to protect public network exposure.") }
            static var checkingPleaseWait: String { String(localized: "apps.ddns.checking_please_wait", defaultValue: "Checking, please wait...") }
            static var ddnsEnabledYouCanRemotely: String { String(localized: "apps.ddns.ddns_enabled_you_can_remotely", defaultValue: "With DDNS enabled, you can remotely access this router via a fixed domain; DNS propagation typically takes up to 10 minutes") }
            static var ddnsResolutionTest: String { String(localized: "apps.ddns.ddns_resolution_test", defaultValue: "DDNS Resolution Test") }
            static var dynamicDnsGlInetDdns: String { String(localized: "apps.ddns.dynamic_dns_gl_inet_ddns", defaultValue: "Dynamic DNS (GL.iNet DDNS)") }
            static var enableDdns: String { String(localized: "apps.ddns.enable_ddns", defaultValue: "Enable DDNS") }
            static var firewallWanAccessStatusUnavailable: String { String(localized: "apps.ddns.firewall_wan_access_status_unavailable", defaultValue: "Firewall WAN access status unavailable.") }
            static var goToAdminPanel: String { String(localized: "apps.ddns.go_to_admin_panel", defaultValue: "Go to Admin Panel") }
            static var goToSecurityAdmin: String { String(localized: "apps.ddns.go_to_security_admin", defaultValue: "Go to Security & Admin") }
            static var httpsRemoteAccess: String { String(localized: "apps.ddns.https_remote_access", defaultValue: "HTTPS Remote Access") }
            static var httpsRemoteManagement: String { String(localized: "apps.ddns.https_remote_management", defaultValue: "HTTPS Remote Management") }
            static var iHaveReadAgreeGl: String { String(localized: "apps.ddns.i_have_read_agree_gl", defaultValue: "I have read and agree to the GL.iNet Dynamic DNS Terms of Service and Privacy Policy") }
            static var interfaceWanIp: String { String(localized: "apps.ddns.interface_wan_ip", defaultValue: "Interface WAN IP") }
            static var ipv4Resolution: String { String(localized: "apps.ddns.ipv4_resolution", defaultValue: "IPv4 Resolution") }
            static var ipv6Resolution: String { String(localized: "apps.ddns.ipv6_resolution", defaultValue: "IPv6 Resolution") }
            static var lastResolutionCheck: String { String(localized: "apps.ddns.last_resolution_check", defaultValue: "Last Resolution Check") }
            static var loadingDdnsSettings: String { String(localized: "apps.ddns.loading_ddns_settings", defaultValue: "Loading DDNS settings...") }
            static var noDnsResolutionTestResults: String { String(localized: "apps.ddns.no_dns_resolution_test_results", defaultValue: "No DNS resolution test results.") }
            static var openInBrowser: String { String(localized: "apps.ddns.open_in_browser", defaultValue: "Open in Browser") }
            static var pendingConfirmation: String { String(localized: "apps.ddns.pending_confirmation", defaultValue: "Pending Confirmation") }
            static var pingResponse: String { String(localized: "apps.ddns.ping_response", defaultValue: "Ping Response") }
            static var privacyPolicy: String { String(localized: "apps.ddns.privacy_policy", defaultValue: "Privacy Policy") }
            static var remoteAccessControlStatus: String { String(localized: "apps.ddns.remote_access_control_status", defaultValue: "Remote Access Control Status") }
            static var remoteAccessSecurityTips: String { String(localized: "apps.ddns.remote_access_security_tips", defaultValue: "Remote Access & Security Tips") }
            static var remoteAccessViaDdnsAlso: String { String(localized: "apps.ddns.remote_access_via_ddns_also", defaultValue: "Remote access via DDNS also requires allowing WAN access in the firewall") }
            static var resolveIpv4: String { String(localized: "apps.ddns.resolve_ipv4", defaultValue: "Resolve IPv4") }
            static var resolveIpv6: String { String(localized: "apps.ddns.resolve_ipv6", defaultValue: "Resolve IPv6") }
            static var retest: String { String(localized: "apps.ddns.retest", defaultValue: "Retest") }
            static var sshRemoteAccess: String { String(localized: "apps.ddns.ssh_remote_access", defaultValue: "SSH Remote Access") }
            static var sshRemoteManagement: String { String(localized: "apps.ddns.ssh_remote_management", defaultValue: "SSH Remote Management") }
            static var termsOfService: String { String(localized: "apps.ddns.terms_of_service", defaultValue: "Terms of Service") }
            static var viewRemoteAccessSecuritySettings: String { String(localized: "apps.ddns.view_remote_access_security_settings", defaultValue: "View Remote Access Security Settings") }
        }

        enum GoodCloud {
            static var accountBindingQuickLinks: String { String(localized: "apps.goodcloud.account_binding_quick_links", defaultValue: "Account Binding & Quick Links") }
            static var autoRefreshesRecentCloudConnection: String { String(localized: "apps.goodcloud.auto_refreshes_recent_cloud_connection", defaultValue: "Auto-refreshes recent cloud connection and authentication logs every 10 seconds") }
            static var bindingAccessLink: String { String(localized: "apps.goodcloud.binding_access_link", defaultValue: "Binding / Access Link") }
            static var bindingMethod: String { String(localized: "apps.goodcloud.binding_method", defaultValue: "Binding Method") }
            static var boundAccount: String { String(localized: "apps.goodcloud.bound_account", defaultValue: "Bound Account") }
            static var boundAt: String { String(localized: "apps.goodcloud.bound_at", defaultValue: "Bound At") }
            static var currentAccount: String { String(localized: "apps.goodcloud.current_account", defaultValue: "Current Account") }
            static var currentCloudAddress: String { String(localized: "apps.goodcloud.current_cloud_address", defaultValue: "Current Cloud Address") }
            static func custom<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.goodcloud.custom", defaultValue: "Custom (\(p0))")
            }
            static var dataServer: String { String(localized: "apps.goodcloud.data_server", defaultValue: "Data Server") }
            static var deviceBoundGoodcloudAccount: String { String(localized: "apps.goodcloud.device_bound_goodcloud_account", defaultValue: "This device is bound to a GoodCloud account") }
            static var deviceIdDdns: String { String(localized: "apps.goodcloud.device_id_ddns", defaultValue: "Device ID (DDNS)") }
            static var deviceIdentity: String { String(localized: "apps.goodcloud.device_identity", defaultValue: "Device Identity") }
            static var deviceMac: String { String(localized: "apps.goodcloud.device_mac", defaultValue: "Device MAC") }
            static var deviceNotBoundAnyCloud: String { String(localized: "apps.goodcloud.device_not_bound_any_cloud", defaultValue: "This device is not bound to any cloud account (or the security key has expired).") }
            static func deviceWillUnboundCurrentGoodcloud<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.goodcloud.device_will_unbound_current_goodcloud", defaultValue: "This device will be unbound from the current GoodCloud region for account \(p0) (other bound regions must be unbound separately).")
            }
            static var enableGoodcloud: String { String(localized: "apps.goodcloud.enable_goodcloud", defaultValue: "Enable GoodCloud") }
            static var enabledBound: String { String(localized: "apps.goodcloud.enabled_bound", defaultValue: "Enabled · Bound") }
            static var enabledUnbound: String { String(localized: "apps.goodcloud.enabled_unbound", defaultValue: "Enabled · Unbound") }
            static var fetching: String { String(localized: "apps.goodcloud.fetching", defaultValue: "Fetching...") }
            static var getBindingCloudLink: String { String(localized: "apps.goodcloud.get_binding_cloud_link", defaultValue: "Get Binding / Cloud Link") }
            static var getOneTimeBindingLink: String { String(localized: "apps.goodcloud.get_one_time_binding_link", defaultValue: "Get a one-time binding link and sign in to GoodCloud in your browser to bind this device") }
            static var goToBind: String { String(localized: "apps.goodcloud.go_to_bind", defaultValue: "Go to Bind") }
            static var goodcloudLinkCopied: String { String(localized: "apps.goodcloud.goodcloud_link_copied", defaultValue: "GoodCloud link copied") }
            static var goodcloudLogGlCloud: String { String(localized: "apps.goodcloud.goodcloud_log_gl_cloud", defaultValue: "GoodCloud Log (gl-cloud)") }
            static var goodcloudSettings: String { String(localized: "apps.goodcloud.goodcloud_settings", defaultValue: "GoodCloud Settings") }
            static var loadingGoodcloudStatus: String { String(localized: "apps.goodcloud.loading_goodcloud_status", defaultValue: "Loading GoodCloud status...") }
            static var manageDeviceGroupsMonitorReal: String { String(localized: "apps.goodcloud.manage_device_groups_monitor_real", defaultValue: "Manage device groups, monitor real-time status, push batch configs, and run remote diagnostics via GoodCloud") }
            static var noGlCloudRuntimeLogs: String { String(localized: "apps.goodcloud.no_gl_cloud_runtime_logs", defaultValue: "No gl-cloud runtime logs") }
            static var openGoodcloudConsole: String { String(localized: "apps.goodcloud.open_goodcloud_console", defaultValue: "Open GoodCloud Console") }
            static var refreshLogs: String { String(localized: "apps.goodcloud.refresh_logs", defaultValue: "Refresh Logs") }
            static var remoteSshRtty: String { String(localized: "apps.goodcloud.remote_ssh_rtty", defaultValue: "Remote SSH (RTTY)") }
            static var remoteWebAccessRtty: String { String(localized: "apps.goodcloud.remote_web_access_rtty", defaultValue: "Remote Web Access (RTTY)") }
            static var securityEmail: String { String(localized: "apps.goodcloud.security_email", defaultValue: "Security Email") }
            static var serialNumberSN: String { String(localized: "apps.goodcloud.serial_number_s_n", defaultValue: "Serial Number (S/N)") }
            static var tokenExpiredReBindingRequired: String { String(localized: "apps.goodcloud.token_expired_re_binding_required", defaultValue: "Token expired; re-binding required") }
            static var unbindGoodcloudDevice: String { String(localized: "apps.goodcloud.unbind_goodcloud_device", defaultValue: "Unbind GoodCloud device?") }
            static var unbinding: String { String(localized: "apps.goodcloud.unbinding", defaultValue: "Unbinding...") }
            static var useFollowingDeviceIdentifiersWhen: String { String(localized: "apps.goodcloud.use_following_device_identifiers_when", defaultValue: "Use the following device identifiers when manually adding this device in GoodCloud") }
        }

        enum Momo {
            static var addSubscription: String { String(localized: "apps.momo.add_subscription", defaultValue: "Add Subscription") }
            static var appLogs: String { String(localized: "apps.momo.app_logs", defaultValue: "App Logs") }
            static var changesTakeEffectImmediatelySync: String { String(localized: "apps.momo.changes_take_effect_immediately_sync", defaultValue: "Changes take effect immediately and sync in real time with the Clash dashboard") }
            static var clearLogs: String { String(localized: "apps.momo.clear_logs", defaultValue: "Clear Logs") }
            static var clearMomoLogs: String { String(localized: "apps.momo.clear_momo_logs", defaultValue: "Clear Momo logs?") }
            static var clickAddSubscriptionAboveImport: String { String(localized: "apps.momo.click_add_subscription_above_import", defaultValue: "Click \"Add Subscription\" above to import peer configurations.") }
            static var commaSeparated: String { String(localized: "apps.momo.comma_separated", defaultValue: "Comma-separated") }
            static var commaSeparatedValues: String { String(localized: "apps.momo.comma_separated_values", defaultValue: "Comma-separated values") }
            static var configFile: String { String(localized: "apps.momo.config_file", defaultValue: "Config File") }
            static var configFileEditor: String { String(localized: "apps.momo.config_file_editor", defaultValue: "Config File Editor") }
            static var configFileSaved: String { String(localized: "apps.momo.config_file_saved", defaultValue: "Config file saved") }
            static var configure: String { String(localized: "apps.momo.configure", defaultValue: "Configure") }
            static var copySubscriptionUrl: String { String(localized: "apps.momo.copy_subscription_url", defaultValue: "Copy Subscription URL") }
            static func current<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.current", defaultValue: "Current: \(p0)")
            }
            static var dashboardSecretSecurelyCopiedClears: String { String(localized: "apps.momo.dashboard_secret_securely_copied_clears", defaultValue: "Dashboard secret securely copied (clears in 30s); opening dashboard") }
            static var debugReport: String { String(localized: "apps.momo.debug_report", defaultValue: "Debug Report") }
            static var deleteFile: String { String(localized: "apps.momo.delete_file", defaultValue: "Delete File") }
            static var deleteLocalConfigurationFile: String { String(localized: "apps.momo.delete_local_configuration_file", defaultValue: "Delete local configuration file?") }
            static func deleteRule<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.delete_rule", defaultValue: "Delete Rule #\(p0)")
            }
            static var deleteSubscription: String { String(localized: "apps.momo.delete_subscription", defaultValue: "Delete Subscription") }
            static var deleteThisSubscription: String { String(localized: "apps.momo.delete_this_subscription", defaultValue: "Delete this subscription?") }
            static func deletedLocalProfile<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.deleted_local_profile", defaultValue: "Deleted local profile \(p0)")
            }
            static var doNotOverride: String { String(localized: "apps.momo.do_not_override", defaultValue: "Do Not Override") }
            static var doNotOverrideDefault: String { String(localized: "apps.momo.do_not_override_default", defaultValue: "Do Not Override / Default") }
            static var downloadFile: String { String(localized: "apps.momo.download_file", defaultValue: "Download File") }
            static var downloadFullLog: String { String(localized: "apps.momo.download_full_log", defaultValue: "Download Full Log") }
            static var eGPrimaryNodeSubscription: String { String(localized: "apps.momo.e_g_primary_node_subscription", defaultValue: "e.g. Primary Node Subscription") }
            static var editSubscription: String { String(localized: "apps.momo.edit_subscription", defaultValue: "Edit Subscription") }
            static var enableMomo: String { String(localized: "apps.momo.enable_momo", defaultValue: "Enable Momo") }
            static var enabledNotRunning: String { String(localized: "apps.momo.enabled_not_running", defaultValue: "Enabled, not running") }
            static var enterValidSubscriptionNameHttp: String { String(localized: "apps.momo.enter_valid_subscription_name_http", defaultValue: "Please enter a valid subscription name and HTTP/HTTPS URL.") }
            static func executedMomoAction<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.executed_momo_action", defaultValue: "Executed Momo \(p0) action")
            }
            static func expires<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.expires", defaultValue: "Expires: \(p0)")
            }
            static func failedFetchMomoDashboardUrl<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.failed_fetch_momo_dashboard_url", defaultValue: "Failed to fetch Momo dashboard URL: \(p0)")
            }
            static func failedToClearLogs<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.failed_to_clear_logs", defaultValue: "Failed to clear logs: \(p0)")
            }
            static func failedToDeleteProfile<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.failed_to_delete_profile", defaultValue: "Failed to delete profile: \(p0)")
            }
            static func failedToDeleteSubscription<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.failed_to_delete_subscription", defaultValue: "Failed to delete subscription: \(p0)")
            }
            static func failedToDownloadConfigFile<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.failed_to_download_config_file", defaultValue: "Failed to download config file: \(p0)")
            }
            static func failedToGenerateDebugReport<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.failed_to_generate_debug_report", defaultValue: "Failed to generate debug report: \(p0)")
            }
            static func failedToLoadMomoConfiguration<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.failed_to_load_momo_configuration", defaultValue: "Failed to load Momo configuration: \(p0)")
            }
            static func failedToLoadProxyList<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.failed_to_load_proxy_list", defaultValue: "Failed to load proxy list: \(p0)")
            }
            static func failedToPerformMomoOperation<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.failed_to_perform_momo_operation", defaultValue: "Failed to perform Momo operation: \(p0)")
            }
            static func failedToReadConfigFile<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.failed_to_read_config_file", defaultValue: "Failed to read config file: \(p0)")
            }
            static func failedToReadMomoLogs<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.failed_to_read_momo_logs", defaultValue: "Failed to read Momo logs: \(p0)")
            }
            static func failedToRename<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.failed_to_rename", defaultValue: "Failed to rename: \(p0)")
            }
            static func failedToReorderSubscriptions<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.failed_to_reorder_subscriptions", defaultValue: "Failed to reorder subscriptions: \(p0)")
            }
            static func failedToSaveConfigurationFile<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.failed_to_save_configuration_file", defaultValue: "Failed to save configuration file: \(p0)")
            }
            static func failedToSaveFile<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.failed_to_save_file", defaultValue: "Failed to save file: \(p0)")
            }
            static func failedToSaveMomoSettings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.failed_to_save_momo_settings", defaultValue: "Failed to save Momo settings: \(p0)")
            }
            static func failedToSaveSubscription<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.failed_to_save_subscription", defaultValue: "Failed to save subscription: \(p0)")
            }
            static func failedToSwitchOperatingMode<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.failed_to_switch_operating_mode", defaultValue: "Failed to switch operating mode: \(p0)")
            }
            static func failedToSwitchProxy<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.failed_to_switch_proxy", defaultValue: "Failed to switch proxy: \(p0)")
            }
            static func failedToToggleMomoService<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.failed_to_toggle_momo_service", defaultValue: "Failed to toggle Momo service: \(p0)")
            }
            static func failedToUpdateControlPanel<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.failed_to_update_control_panel", defaultValue: "Failed to update control panel: \(p0)")
            }
            static func failedToUpdateSubscription<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.failed_to_update_subscription", defaultValue: "Failed to update subscription: \(p0)")
            }
            static var filenameJson: String { String(localized: "apps.momo.filename_json", defaultValue: "Filename (.json)") }
            static var filterKeywords: String { String(localized: "apps.momo.filter_keywords", defaultValue: "Filter keywords...") }
            static var importJson: String { String(localized: "apps.momo.import_json", defaultValue: "Import JSON") }
            static var inUse: String { String(localized: "apps.momo.in_use", defaultValue: "In Use") }
            static func lastUpdated<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.last_updated", defaultValue: "Last Updated: \(p0)")
            }
            static func latencyTestCompletedProxyGroup<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.latency_test_completed_proxy_group", defaultValue: "Latency test completed for proxy group \(p0)")
            }
            static var load: String { String(localized: "apps.momo.load", defaultValue: "Load") }
            static var loadingMomoSettings: String { String(localized: "apps.momo.loading_momo_settings", defaultValue: "Loading Momo settings...") }
            static var local: String { String(localized: "apps.momo.local", defaultValue: "Local") }
            static var localPriority: String { String(localized: "apps.momo.local_priority", defaultValue: "Local Priority") }
            static var logType: String { String(localized: "apps.momo.log_type", defaultValue: "Log Type") }
            static var logsCleared: String { String(localized: "apps.momo.logs_cleared", defaultValue: "Logs cleared") }
            static var manageRemoteProxyNodeSubscriptions: String { String(localized: "apps.momo.manage_remote_proxy_node_subscriptions", defaultValue: "Manage remote proxy node subscriptions with updates, priority settings, and sorting") }
            static var momoDashboardUpdated: String { String(localized: "apps.momo.momo_dashboard_updated", defaultValue: "Momo dashboard updated") }
            static var momoEnabled: String { String(localized: "apps.momo.momo_enabled", defaultValue: "Momo enabled") }
            static var momoLog: String { String(localized: "apps.momo.momo_log", defaultValue: "Momo Log") }
            static var momoSingBoxServiceStatus: String { String(localized: "apps.momo.momo_sing_box_service_status", defaultValue: "Momo (sing-box) Service Status") }
            static var momoTurnedOff: String { String(localized: "apps.momo.momo_turned_off", defaultValue: "Momo turned off") }
            static func moveRuleDown<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.move_rule_down", defaultValue: "Move Rule #\(p0) Down")
            }
            static func moveRuleUp<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.move_rule_up", defaultValue: "Move Rule #\(p0) Up")
            }
            static var moveSubscriptionDown: String { String(localized: "apps.momo.move_subscription_down", defaultValue: "Move Subscription Down") }
            static var moveSubscriptionUp: String { String(localized: "apps.momo.move_subscription_up", defaultValue: "Move Subscription Up") }
            static var newFile: String { String(localized: "apps.momo.new_file", defaultValue: "New File") }
            static var newFilenameEGProfile: String { String(localized: "apps.momo.new_filename_e_g_profile", defaultValue: "New Filename (e.g. profile.json)") }
            static var noAccessControlRulesAdded: String { String(localized: "apps.momo.no_access_control_rules_added", defaultValue: "No access control rules added") }
            static var noMatchingProxyGroups: String { String(localized: "apps.momo.no_matching_proxy_groups", defaultValue: "No matching proxy groups") }
            static var noRuntimeConfigurationAvailable: String { String(localized: "apps.momo.no_runtime_configuration_available", defaultValue: "No runtime configuration available") }
            static var noSubscriptionsYet: String { String(localized: "apps.momo.no_subscriptions_yet", defaultValue: "No subscriptions yet") }
            static var nodes: String { String(localized: "apps.momo.nodes", defaultValue: "Nodes") }
            static var notTested: String { String(localized: "apps.momo.not_tested", defaultValue: "Not Tested") }
            static var openControlPanel: String { String(localized: "apps.momo.open_control_panel", defaultValue: "Open Control Panel") }
            static var operatingMode: String { String(localized: "apps.momo.operating_mode", defaultValue: "Operating Mode") }
            static func operatingModeSwitchedTo<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.operating_mode_switched_to", defaultValue: "Operating mode switched to \(p0)")
            }
            static var override: String { String(localized: "apps.momo.override", defaultValue: "Override") }
            static var overrideSettings: String { String(localized: "apps.momo.override_settings", defaultValue: "Override Settings") }
            static var preferLocalChangesPreventRemote: String { String(localized: "apps.momo.prefer_local_changes_prevent_remote", defaultValue: "Prefer local changes (prevent remote subscription from overwriting on reboot)") }
            static var profilePriority: String { String(localized: "apps.momo.profile_priority", defaultValue: "Profile Priority") }
            static var proxy: String { String(localized: "apps.momo.proxy", defaultValue: "Proxy") }
            static var proxyNodesPolicySwitching: String { String(localized: "apps.momo.proxy_nodes_policy_switching", defaultValue: "Proxy Nodes & Policy Switching") }
            static var proxySettings: String { String(localized: "apps.momo.proxy_settings", defaultValue: "Proxy Settings") }
            static var proxySwitch: String { String(localized: "apps.momo.proxy_switch", defaultValue: "Proxy Switch") }
            static var proxyTrafficWillBrieflyInterrupted: String { String(localized: "apps.momo.proxy_traffic_will_briefly_interrupted", defaultValue: "Proxy traffic will be briefly interrupted during the restart.") }
            static var refreshProxies: String { String(localized: "apps.momo.refresh_proxies", defaultValue: "Refresh Proxies") }
            static var reloadConfig: String { String(localized: "apps.momo.reload_config", defaultValue: "Reload Config") }
            static var remote: String { String(localized: "apps.momo.remote", defaultValue: "Remote") }
            static var remoteFirst: String { String(localized: "apps.momo.remote_first", defaultValue: "Remote First") }
            static var renameLocalProfile: String { String(localized: "apps.momo.rename_local_profile", defaultValue: "Rename Local Profile") }
            static func renamedTo<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.renamed_to", defaultValue: "Renamed to \(p0)")
            }
            static var restartMomoService: String { String(localized: "apps.momo.restart_momo_service", defaultValue: "Restart Momo service?") }
            static var rulesMatchedTopBottomClick: String { String(localized: "apps.momo.rules_matched_top_bottom_click", defaultValue: "Rules are matched from top to bottom. Click \"Save & Apply\" after editing.") }
            static var saveEnable: String { String(localized: "apps.momo.save_enable", defaultValue: "Save & Enable") }
            static var saveFile: String { String(localized: "apps.momo.save_file", defaultValue: "Save File") }
            static var saveOnly: String { String(localized: "apps.momo.save_only", defaultValue: "Save Only") }
            static var savedAndAppliedMomoConfiguration: String { String(localized: "apps.momo.saved_and_applied_momo_configuration", defaultValue: "Saved and applied Momo configuration") }
            static var savedMomoConfiguration: String { String(localized: "apps.momo.saved_momo_configuration", defaultValue: "Saved Momo configuration") }
            static func savedSubscription<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.saved_subscription", defaultValue: "Saved subscription \(p0)")
            }
            static func savedTo<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.saved_to", defaultValue: "Saved to \(p0)")
            }
            static var saving: String { String(localized: "apps.momo.saving", defaultValue: "Saving...") }
            static var searchProxyGroupsOrNodes: String { String(localized: "apps.momo.search_proxy_groups_or_nodes", defaultValue: "Search proxy groups or nodes...") }
            static var selectAProfile: String { String(localized: "apps.momo.select_a_profile", defaultValue: "Select a Profile") }
            static var selectProfile: String { String(localized: "apps.momo.select_profile", defaultValue: "Select Profile") }
            static var startupConfigReadOnlyAuto: String { String(localized: "apps.momo.startup_config_read_only_auto", defaultValue: "Startup Config (Read-Only / Auto-Generated)") }
            static var subscriptionDeleted: String { String(localized: "apps.momo.subscription_deleted", defaultValue: "Subscription deleted") }
            static var subscriptionManagement: String { String(localized: "apps.momo.subscription_management", defaultValue: "Subscription Management") }
            static var subscriptionName: String { String(localized: "apps.momo.subscription_name", defaultValue: "Subscription Name") }
            static var subscriptionUrl: String { String(localized: "apps.momo.subscription_url", defaultValue: "Subscription URL") }
            static var subscriptions: String { String(localized: "apps.momo.subscriptions", defaultValue: "Subscriptions") }
            static var subscriptionsUpdated: String { String(localized: "apps.momo.subscriptions_updated", defaultValue: "Subscriptions updated") }
            static func switchedProxy<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "apps.momo.switched_proxy", defaultValue: "Switched proxy \(p0) -> \(p1)")
            }
            static var testGroupSpeed: String { String(localized: "apps.momo.test_group_speed", defaultValue: "Test Group Speed") }
            static var testingSpeed: String { String(localized: "apps.momo.testing_speed", defaultValue: "Testing Speed...") }
            static var timeout: String { String(localized: "apps.momo.timeout", defaultValue: "Timeout") }
            static var toggleTopRightTakesEffect: String { String(localized: "apps.momo.toggle_top_right_takes_effect", defaultValue: "The toggle in the top right takes effect immediately; click \"Save & Apply\" after changing other settings.") }
            static func total<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.total", defaultValue: "Total: \(p0)")
            }
            static var trafficInfoUrlOptional: String { String(localized: "apps.momo.traffic_info_url_optional", defaultValue: "Traffic Info URL (Optional)") }
            static var unsavedChanges: String { String(localized: "apps.momo.unsaved_changes", defaultValue: "Unsaved Changes") }
            static var updatePanel: String { String(localized: "apps.momo.update_panel", defaultValue: "Update Panel") }
            static func used<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.momo.used", defaultValue: "Used: \(p0)")
            }
            static var viewAppKernelLogsClear: String { String(localized: "apps.momo.view_app_kernel_logs_clear", defaultValue: "View app/kernel logs, clear logs, or generate a debug report") }
            static var viewImportDownloadSaveLocal: String { String(localized: "apps.momo.view_import_download_save_local", defaultValue: "View, import, download, and save local files, subscription configs, and startup configs") }
        }

        enum Plugins {
            static var allPackages: String { String(localized: "apps.plugins.all_packages", defaultValue: "All Packages") }
            static var alsoRemoveUnneededDependencyPackages: String { String(localized: "apps.plugins.also_remove_unneeded_dependency_packages", defaultValue: "Also remove unneeded dependency packages (force)") }
            static func available<T0: CustomStringConvertible, T1: CustomStringConvertible, T2: CustomStringConvertible>(_ arg0: T0, _ arg1: T1, _ arg2: T2) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                let p2 = String(describing: arg2)
                return String(localized: "apps.plugins.available", defaultValue: "\(p0)% available (\(p1) / \(p2))")
            }
            static var availableFlash: String { String(localized: "apps.plugins.available_flash", defaultValue: "Available Flash") }
            static var builtIn: String { String(localized: "apps.plugins.built_in", defaultValue: "Built-in") }
            static var copyPackageInfo: String { String(localized: "apps.plugins.copy_package_info", defaultValue: "Copy Package Info") }
            static var deleteFeed: String { String(localized: "apps.plugins.delete_feed", defaultValue: "Delete Feed") }
            static var detectedFollowingLuciPluginsWhich: String { String(localized: "apps.plugins.detected_following_luci_plugins_which", defaultValue: "Detected the following LuCI plugins, which can open passwordlessly in the built-in LuCI WebView with automatic session cookie injection") }
            static var failedGetBindingLinkEnsure: String { String(localized: "apps.plugins.failed_get_binding_link_ensure", defaultValue: "Failed to get binding link: Ensure GoodCloud is enabled and the router has internet access (-1).") }
            static func failedLoadPackageRepositoryStatus<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.plugins.failed_load_package_repository_status", defaultValue: "Failed to load package repository status: \(p0)")
            }
            static var failedObtainValidBindingLink: String { String(localized: "apps.plugins.failed_obtain_valid_binding_link", defaultValue: "Failed to obtain a valid binding link. Ensure cloud services are enabled and the device has internet access.") }
            static func failedToFetchPackageInfo<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.plugins.failed_to_fetch_package_info", defaultValue: "Failed to fetch package info: \(p0)")
            }
            static func failedToGetBindingLink<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.plugins.failed_to_get_binding_link", defaultValue: "Failed to get binding link: \(p0)")
            }
            static var failedToInstallPackage: String { String(localized: "apps.plugins.failed_to_install_package", defaultValue: "Failed to install package") }
            static func failedToLoadPackageList<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.plugins.failed_to_load_package_list", defaultValue: "Failed to load package list: \(p0)")
            }
            static func failedToLoadSoftwareFeeds<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.plugins.failed_to_load_software_feeds", defaultValue: "Failed to load software feeds: \(p0)")
            }
            static func failedToRefreshGoodcloudStatus<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.plugins.failed_to_refresh_goodcloud_status", defaultValue: "Failed to refresh GoodCloud status: \(p0)")
            }
            static func failedToSaveSoftwareRepository<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.plugins.failed_to_save_software_repository", defaultValue: "Failed to save software repository: \(p0)")
            }
            static func failedToUnbind<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.plugins.failed_to_unbind", defaultValue: "Failed to unbind: \(p0)")
            }
            static var failedToUninstallPackage: String { String(localized: "apps.plugins.failed_to_uninstall_package", defaultValue: "Failed to uninstall package") }
            static func failedToUpdateGoodcloudSettings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.plugins.failed_to_update_goodcloud_settings", defaultValue: "Failed to update GoodCloud settings: \(p0)")
            }
            static var failedToUpdateRepositoryIndex: String { String(localized: "apps.plugins.failed_to_update_repository_index", defaultValue: "Failed to update repository index") }
            static var failedToUpdateSoftwareRepository: String { String(localized: "apps.plugins.failed_to_update_software_repository", defaultValue: "Failed to update software repository") }
            static var failedUpdatePackageRepositoryList: String { String(localized: "apps.plugins.failed_update_package_repository_list", defaultValue: "Failed to update package repository list. Check the router's internet connection and click Refresh Feeds in the top right.") }
            static var feedCompressionFormatMustSrc: String { String(localized: "apps.plugins.feed_compression_format_must_src", defaultValue: "Feed compression format must be src/gz; built-in system feeds cannot be modified or deleted.") }
            static var filterSearchInstallUninstallOpkg: String { String(localized: "apps.plugins.filter_search_install_uninstall_opkg", defaultValue: "Filter, search, and install or uninstall opkg packages (click a package name for details)") }
            static var go: String { String(localized: "apps.plugins.go", defaultValue: "Go") }
            static var goodcloudServiceDisabled: String { String(localized: "apps.plugins.goodcloud_service_disabled", defaultValue: "GoodCloud service disabled") }
            static var goodcloudServiceEnabled: String { String(localized: "apps.plugins.goodcloud_service_enabled", defaultValue: "GoodCloud service enabled") }
            static func installationFailed<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.plugins.installation_failed", defaultValue: "Installation failed: \(p0)")
            }
            static var installedLuciAppPluginsDetected: String { String(localized: "apps.plugins.installed_luci_app_plugins_detected", defaultValue: "Installed luci-app-* plugins detected; clicking Open will check for and guide installation of base LuCI components") }
            static var installedThirdPartyLuciPlugins: String { String(localized: "apps.plugins.installed_third_party_luci_plugins", defaultValue: "Installed third-party LuCI plugins (luci-app-*)") }
            static func lastUpdated<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.plugins.last_updated", defaultValue: "Last Updated: \(p0)")
            }
            static var loadingPackageList: String { String(localized: "apps.plugins.loading_package_list", defaultValue: "Loading package list...") }
            static var loadingPackageRepositoryStatus: String { String(localized: "apps.plugins.loading_package_repository_status", defaultValue: "Loading package repository status...") }
            static var luciHome: String { String(localized: "apps.plugins.luci_home", defaultValue: "LuCI Home") }
            static var luciPlugins: String { String(localized: "apps.plugins.luci_plugins", defaultValue: "LuCI Plugins") }
            static var manageCustomFeeds: String { String(localized: "apps.plugins.manage_custom_feeds", defaultValue: "Manage Custom Feeds") }
            static var manageFeeds: String { String(localized: "apps.plugins.manage_feeds", defaultValue: "Manage Feeds") }
            static var manageOpenwrtOpkgPackagesCustom: String { String(localized: "apps.plugins.manage_openwrt_opkg_packages_custom", defaultValue: "Manage OpenWrt opkg packages, custom feeds, and installed LuCI plugins") }
            static var nameEGCustomFeed: String { String(localized: "apps.plugins.name_e_g_custom_feed", defaultValue: "Name (e.g., custom_feed)") }
            static func newVersion<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.plugins.new_version", defaultValue: "New version: \(p0)")
            }
            static var noDetailsAvailable: String { String(localized: "apps.plugins.no_details_available", defaultValue: "No details available") }
            static var noMatchingPackages: String { String(localized: "apps.plugins.no_matching_packages", defaultValue: "No matching packages") }
            static var openInLuci: String { String(localized: "apps.plugins.open_in_luci", defaultValue: "Open in LuCI") }
            static func packageInfo<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.plugins.package_info", defaultValue: "Package Info · \(p0)")
            }
            static func packageInstalledSuccessfully<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.plugins.package_installed_successfully", defaultValue: "Package \(p0) installed successfully")
            }
            static var packageList: String { String(localized: "apps.plugins.package_list", defaultValue: "Package List") }
            static var packageRepositoryUpdateTriggered: String { String(localized: "apps.plugins.package_repository_update_triggered", defaultValue: "Package repository update triggered") }
            static var page: String { String(localized: "apps.plugins.page", defaultValue: "Page") }
            static func pageOfItems<T0: CustomStringConvertible, T1: CustomStringConvertible, T2: CustomStringConvertible>(_ arg0: T0, _ arg1: T1, _ arg2: T2) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                let p2 = String(describing: arg2)
                return String(localized: "apps.plugins.page_of_items", defaultValue: "Page \(p0) of \(p1) (\(p2) items)")
            }
            static var readingSoftwareFeeds: String { String(localized: "apps.plugins.reading_software_feeds", defaultValue: "Reading software feeds...") }
            static var refreshFeeds: String { String(localized: "apps.plugins.refresh_feeds", defaultValue: "Refresh Feeds") }
            static var repositoriesStorage: String { String(localized: "apps.plugins.repositories_storage", defaultValue: "Repositories & Storage") }
            static var repositoryIndexReady: String { String(localized: "apps.plugins.repository_index_ready", defaultValue: "Repository index ready") }
            static var savedCustomPackageRepositories: String { String(localized: "apps.plugins.saved_custom_package_repositories", defaultValue: "Saved custom package repositories") }
            static var searchPackageName: String { String(localized: "apps.plugins.search_package_name", defaultValue: "Search package name...") }
            static func size<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.plugins.size", defaultValue: "Size: \(p0)")
            }
            static var statusFilter: String { String(localized: "apps.plugins.status_filter", defaultValue: "Status Filter") }
            static var unbindFailedNetworkUnreachable1: String { String(localized: "apps.plugins.unbind_failed_network_unreachable_1", defaultValue: "Unbind failed: Network unreachable (-1).") }
            static var unboundDeviceFromGoodcloud: String { String(localized: "apps.plugins.unbound_device_from_goodcloud", defaultValue: "Unbound device from GoodCloud") }
            static var uninstall: String { String(localized: "apps.plugins.uninstall", defaultValue: "Uninstall") }
            static func uninstallFailed<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.plugins.uninstall_failed", defaultValue: "Uninstall failed: \(p0)")
            }
            static func uninstallFormatted<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.plugins.uninstall_formatted", defaultValue: "Uninstall \(p0)?")
            }
            static var uninstallPackage: String { String(localized: "apps.plugins.uninstall_package", defaultValue: "Uninstall Package?") }
            static func uninstalledPackage<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.plugins.uninstalled_package", defaultValue: "Uninstalled package \(p0)")
            }
            static var updateAvailable: String { String(localized: "apps.plugins.update_available", defaultValue: "Update Available") }
            static var updatingRepositoryIndex: String { String(localized: "apps.plugins.updating_repository_index", defaultValue: "Updating repository index...") }
        }

        enum SDK4 {
            static func avahiServiceActionCompleted<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.sdk4.avahi_service_action_completed", defaultValue: "Avahi service action (\(p0)) completed")
            }
            static func avahiServiceActionFailed<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.sdk4.avahi_service_action_failed", defaultValue: "Avahi service action failed: \(p0)")
            }
            static var avahiSettingsSaved: String { String(localized: "apps.sdk4.avahi_settings_saved", defaultValue: "Avahi settings saved") }
            static var configurationInfo: String { String(localized: "apps.sdk4.configuration_info", defaultValue: "Configuration Info") }
            static func configurationSaved<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.sdk4.configuration_saved", defaultValue: "Configuration saved (\(p0))")
            }
            static var configurationSavedTakesEffectNext: String { String(localized: "apps.sdk4.configuration_saved_takes_effect_next", defaultValue: "Configuration saved; takes effect on next service start") }
            static var copyConfigInfo: String { String(localized: "apps.sdk4.copy_config_info", defaultValue: "Copy Config Info") }
            static var copyRuntimeLogs: String { String(localized: "apps.sdk4.copy_runtime_logs", defaultValue: "Copy Runtime Logs") }
            static var copyRuntimeStatus: String { String(localized: "apps.sdk4.copy_runtime_status", defaultValue: "Copy Runtime Status") }
            static func extensionPluginModule<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.sdk4.extension_plugin_module", defaultValue: "Extension plugin module: \(p0)")
            }
            static func failedLoadUdpDiscoveryRelay<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.sdk4.failed_load_udp_discovery_relay", defaultValue: "Failed to load UDP Discovery Relay: \(p0)")
            }
            static func failedPerformPluginServiceOperation<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.sdk4.failed_perform_plugin_service_operation", defaultValue: "Failed to perform plugin service operation: \(p0)")
            }
            static func failedReadUdpRelayLogs<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.sdk4.failed_read_udp_relay_logs", defaultValue: "Failed to read UDP relay logs: \(p0)")
            }
            static func failedSaveUdpRelaySettings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.sdk4.failed_save_udp_relay_settings", defaultValue: "Failed to save UDP relay settings: \(p0)")
            }
            static func failedToLoadAvahiConfiguration<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.sdk4.failed_to_load_avahi_configuration", defaultValue: "Failed to load Avahi configuration: \(p0)")
            }
            static func failedToReadAvahiLogs<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.sdk4.failed_to_read_avahi_logs", defaultValue: "Failed to read Avahi logs: \(p0)")
            }
            static func failedToRestoreDefaultSettings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.sdk4.failed_to_restore_default_settings", defaultValue: "Failed to restore default settings: \(p0)")
            }
            static func failedToSaveAvahiSettings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.sdk4.failed_to_save_avahi_settings", defaultValue: "Failed to save Avahi settings: \(p0)")
            }
            static func failedToToggleUmdns<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.sdk4.failed_to_toggle_umdns", defaultValue: "Failed to toggle umdns: \(p0)")
            }
            static func pluginModuleDidNotRespond<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.sdk4.plugin_module_did_not_respond", defaultValue: "Plugin module \"\(p0)\" did not respond to get_status or get_config.")
            }
            static func probingSdk4Plugin<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.sdk4.probing_sdk4_plugin", defaultValue: "Probing SDK4 plugin \(p0)...")
            }
            static func restartService<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.sdk4.restart_service", defaultValue: "Restart \(p0) service?")
            }
            static var restoredLocalsendDefaultSettings: String { String(localized: "apps.sdk4.restored_localsend_default_settings", defaultValue: "Restored LocalSend default settings") }
            static var runtimeLog: String { String(localized: "apps.sdk4.runtime_log", defaultValue: "Runtime Log") }
            static func sentTheCommand<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "apps.sdk4.sent_the_command", defaultValue: "Sent \(p0) the \(p1) command")
            }
            static var settingsSavedAndReloaded: String { String(localized: "apps.sdk4.settings_saved_and_reloaded", defaultValue: "Settings saved and reloaded") }
            static var status: String { String(localized: "apps.sdk4.status", defaultValue: "Status") }
            static func stopService<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.sdk4.stop_service", defaultValue: "Stop \(p0) service?")
            }
            static func udpRelayActionFailed<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.sdk4.udp_relay_action_failed", defaultValue: "UDP relay action failed: \(p0)")
            }
            static func udpRelayServiceActionCompleted<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.sdk4.udp_relay_service_action_completed", defaultValue: "UDP relay service action (\(p0)) completed")
            }
            static var udpRelaySettingsSaved: String { String(localized: "apps.sdk4.udp_relay_settings_saved", defaultValue: "UDP relay settings saved") }
            static var umdnsNotInstalledSystem: String { String(localized: "apps.sdk4.umdns_not_installed_system", defaultValue: "umdns is not installed on the system") }
            static var umdnsServiceDisabledAvoidConflicts: String { String(localized: "apps.sdk4.umdns_service_disabled_avoid_conflicts", defaultValue: "umdns service disabled (to avoid conflicts with Avahi)") }
            static var umdnsServiceEnabled: String { String(localized: "apps.sdk4.umdns_service_enabled", defaultValue: "umdns service enabled") }
        }

        enum Tailscale {
            static var accountLogin: String { String(localized: "apps.tailscale.account_login", defaultValue: "Account Login") }
            static var allowAccessLanSubnetRoutes: String { String(localized: "apps.tailscale.allow_access_lan_subnet_routes", defaultValue: "Allow Access to LAN Subnet Routes") }
            static var allowAccessWanSubnetRoutes: String { String(localized: "apps.tailscale.allow_access_wan_subnet_routes", defaultValue: "Allow Access to WAN Subnet Routes") }
            static var applyDirectly: String { String(localized: "apps.tailscale.apply_directly", defaultValue: "Apply Directly") }
            static var assignedDns: String { String(localized: "apps.tailscale.assigned_dns", defaultValue: "Assigned DNS") }
            static var authorizationLinkCopied: String { String(localized: "apps.tailscale.authorization_link_copied", defaultValue: "Authorization link copied") }
            static var confirmAsExitNode: String { String(localized: "apps.tailscale.confirm_as_exit_node", defaultValue: "Confirm as Exit Node") }
            static var deviceNotLinkedTailscaleAccount: String { String(localized: "apps.tailscale.device_not_linked_tailscale_account", defaultValue: "This device is not linked to a Tailscale account yet. Get an authorization link and complete sign-in in your browser.") }
            static var deviceSignedButRequiresApproval: String { String(localized: "apps.tailscale.device_signed_but_requires_approval", defaultValue: "This device is signed in, but requires approval in the Tailscale admin console.") }
            static var enableIpMasquerading: String { String(localized: "apps.tailscale.enable_ip_masquerading", defaultValue: "Enable IP Masquerading") }
            static var enableIpMasqueradingApply: String { String(localized: "apps.tailscale.enable_ip_masquerading_apply", defaultValue: "Enable IP Masquerading & Apply") }
            static var enableIpMasqueradingWhenUsing: String { String(localized: "apps.tailscale.enable_ip_masquerading_when_using", defaultValue: "Enable IP Masquerading when using a Mullvad exit node, otherwise LAN clients may fail to forward traffic.") }
            static var enableTailscale: String { String(localized: "apps.tailscale.enable_tailscale", defaultValue: "Enable Tailscale") }
            static var enablingRunExitNodeAllows: String { String(localized: "apps.tailscale.enabling_run_exit_node_allows", defaultValue: "Enabling \"Run as Exit Node\" allows other devices on your Tailscale network to access the internet through this router. Enable anyway?") }
            static var exitNode: String { String(localized: "apps.tailscale.exit_node", defaultValue: "Exit Node") }
            static var exitNodeRoutingTip: String { String(localized: "apps.tailscale.exit_node_routing_tip", defaultValue: "Exit Node Routing Tip") }
            static var fetchingAuthorizationLink: String { String(localized: "apps.tailscale.fetching_authorization_link", defaultValue: "Fetching authorization link...") }
            static var getAuthorizationLink: String { String(localized: "apps.tailscale.get_authorization_link", defaultValue: "Get Authorization Link") }
            static var goToTailscaleConsole: String { String(localized: "apps.tailscale.go_to_tailscale_console", defaultValue: "Go to Tailscale Console") }
            static var ipMasqueradingRecommendation: String { String(localized: "apps.tailscale.ip_masquerading_recommendation", defaultValue: "IP Masquerading Recommendation") }
            static var lanSubnet: String { String(localized: "apps.tailscale.lan_subnet", defaultValue: "LAN Subnet") }
            static var loadingTailscaleSettings: String { String(localized: "apps.tailscale.loading_tailscale_settings", defaultValue: "Loading Tailscale settings...") }
            static var noExitNodesAvailableRefresh: String { String(localized: "apps.tailscale.no_exit_nodes_available_refresh", defaultValue: "No exit nodes available. Refresh the node list first.") }
            static func noExitNodesMatching<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.tailscale.no_exit_nodes_matching", defaultValue: "No exit nodes matching \"\(p0)\".")
            }
            static var openConsole: String { String(localized: "apps.tailscale.open_console", defaultValue: "Open Console") }
            static var refreshNodes: String { String(localized: "apps.tailscale.refresh_nodes", defaultValue: "Refresh Nodes") }
            static var runRouterExitNode: String { String(localized: "apps.tailscale.run_router_exit_node", defaultValue: "Run This Router as Exit Node") }
            static var searchNodeIpRegion: String { String(localized: "apps.tailscale.search_node_ip_region", defaultValue: "Search node IP / region") }
            static var selectAnExitNode: String { String(localized: "apps.tailscale.select_an_exit_node", defaultValue: "Select an Exit Node") }
            static var selectExitNode: String { String(localized: "apps.tailscale.select_exit_node", defaultValue: "Select Exit Node") }
            static var selectValidTailscaleExitNode: String { String(localized: "apps.tailscale.select_valid_tailscale_exit_node", defaultValue: "Please select a valid Tailscale exit node.") }
            static var signOut: String { String(localized: "apps.tailscale.sign_out", defaultValue: "Sign Out") }
            static var signOutOfTailscale: String { String(localized: "apps.tailscale.sign_out_of_tailscale", defaultValue: "Sign out of Tailscale?") }
            static var signingOut: String { String(localized: "apps.tailscale.signing_out", defaultValue: "Signing out...") }
            static var signingOutWillRevokeDevice: String { String(localized: "apps.tailscale.signing_out_will_revoke_device", defaultValue: "Signing out will revoke this device's authentication in the Tailscale network and require re-authorization.") }
            static var specifyCustomExitNode: String { String(localized: "apps.tailscale.specify_custom_exit_node", defaultValue: "Specify Custom Exit Node") }
            static var subnetRoutesAdvertisedIfNot: String { String(localized: "apps.tailscale.subnet_routes_advertised_if_not", defaultValue: "Subnet routes advertised. If not yet active, approve them in the Tailscale admin console.") }
            static var subnetRoutingNat: String { String(localized: "apps.tailscale.subnet_routing_nat", defaultValue: "Subnet Routing & NAT") }
            static var tailscaleConfiguration: String { String(localized: "apps.tailscale.tailscale_configuration", defaultValue: "Tailscale Configuration") }
            static var tailscaleStatus: String { String(localized: "apps.tailscale.tailscale_status", defaultValue: "Tailscale Status") }
            static var usingCustomExitNodeTypically: String { String(localized: "apps.tailscale.using_custom_exit_node_typically", defaultValue: "Using a custom exit node typically requires enabling \"IP Masquerading\" or \"Allow LAN Subnet Access\". Continue?") }
            static func warningTailscaleCurrentlyPushingOnly<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.tailscale.warning_tailscale_currently_pushing_only", defaultValue: "Warning: Tailscale is currently pushing only private DNS addresses (\(p0)), which may affect DNS resolution when using an exit node.")
            }
            static var zeroConfigWireguardBasedMesh: String { String(localized: "apps.tailscale.zero_config_wireguard_based_mesh", defaultValue: "Zero-config WireGuard-based mesh VPN supporting subnet routing and exit nodes") }
        }

        enum UDPRelay {
            static var activeInterfaces: String { String(localized: "apps.udp_relay.active_interfaces", defaultValue: "Active Interfaces") }
            static var activeRules: String { String(localized: "apps.udp_relay.active_rules", defaultValue: "Active Rules") }
            static var addCustomUdp: String { String(localized: "apps.udp_relay.add_custom_udp", defaultValue: "Add Custom UDP") }
            static var addLocalsend: String { String(localized: "apps.udp_relay.add_localsend", defaultValue: "Add LocalSend") }
            static func bidirectional<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.udp_relay.bidirectional", defaultValue: "Bidirectional: \(p0)")
            }
            static var bidirectionalBidirectional: String { String(localized: "apps.udp_relay.bidirectional_bidirectional", defaultValue: "Bidirectional (bidirectional)") }
            static var clickButtonAboveAddLocalsend: String { String(localized: "apps.udp_relay.click_button_above_add_localsend", defaultValue: "Click the button above to add a LocalSend or custom UDP relay rule.") }
            static var crossSubnetUdpBroadcastMulticast: String { String(localized: "apps.udp_relay.cross_subnet_udp_broadcast_multicast", defaultValue: "Cross-subnet UDP broadcast/multicast forwarding will be briefly interrupted while stopping or restarting.") }
            static var direction: String { String(localized: "apps.udp_relay.direction", defaultValue: "Direction") }
            static var doneEditing: String { String(localized: "apps.udp_relay.done_editing", defaultValue: "Done Editing") }
            static var droppedPackets: String { String(localized: "apps.udp_relay.dropped_packets", defaultValue: "Dropped Packets") }
            static var editRelayRule: String { String(localized: "apps.udp_relay.edit_relay_rule", defaultValue: "Edit Relay Rule") }
            static var enableRepeaterProfile: String { String(localized: "apps.udp_relay.enable_repeater_profile", defaultValue: "Enable Repeater Profile") }
            static var errorsOnly: String { String(localized: "apps.udp_relay.errors_only", defaultValue: "Errors Only") }
            static var forwardedPackets: String { String(localized: "apps.udp_relay.forwarded_packets", defaultValue: "Forwarded Packets") }
            static var globalRelaySettings: String { String(localized: "apps.udp_relay.global_relay_settings", defaultValue: "Global Relay Settings") }
            static var inputNetwork: String { String(localized: "apps.udp_relay.input_network", defaultValue: "Input Network") }
            static var liveStatisticsUdpDiscoveryRelay: String { String(localized: "apps.udp_relay.live_statistics_udp_discovery_relay", defaultValue: "Live statistics from the udp-discovery-relay daemon") }
            static var loadingUdpDiscoveryRelay: String { String(localized: "apps.udp_relay.loading_udp_discovery_relay", defaultValue: "Loading UDP Discovery Relay...") }
            static var logLevel: String { String(localized: "apps.udp_relay.log_level", defaultValue: "Log Level") }
            static var loopFiltering: String { String(localized: "apps.udp_relay.loop_filtering", defaultValue: "Loop Filtering") }
            static var loopProtection: String { String(localized: "apps.udp_relay.loop_protection", defaultValue: "Loop Protection") }
            static var maxUdpPayloadBytes: String { String(localized: "apps.udp_relay.max_udp_payload_bytes", defaultValue: "Max UDP Payload (bytes)") }
            static var multicastBroadcastIp: String { String(localized: "apps.udp_relay.multicast_broadcast_ip", defaultValue: "Multicast / Broadcast IP") }
            static var newRelayRule: String { String(localized: "apps.udp_relay.new_relay_rule", defaultValue: "New Relay Rule") }
            static var noRelayRules: String { String(localized: "apps.udp_relay.no_relay_rules", defaultValue: "No relay rules") }
            static func noRulesMatching<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.udp_relay.no_rules_matching", defaultValue: "No rules matching \"\(p0)\".")
            }
            static func oneWay<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "apps.udp_relay.one_way", defaultValue: "One-way: \(p0) → \(p1)")
            }
            static var oneWayOneway: String { String(localized: "apps.udp_relay.one_way_oneway", defaultValue: "One-way (oneway)") }
            static var outputNetwork: String { String(localized: "apps.udp_relay.output_network", defaultValue: "Output Network") }
            static var overview: String { String(localized: "apps.udp_relay.overview", defaultValue: "Overview") }
            static var packetsReceived: String { String(localized: "apps.udp_relay.packets_received", defaultValue: "Packets Received") }
            static var participatingNetworksAtLeast2: String { String(localized: "apps.udp_relay.participating_networks_at_least_2", defaultValue: "Participating Networks (at least 2)") }
            static var realTimeForwardingMetrics: String { String(localized: "apps.udp_relay.real_time_forwarding_metrics", defaultValue: "Real-Time Forwarding Metrics") }
            static var recentError: String { String(localized: "apps.udp_relay.recent_error", defaultValue: "Recent Error") }
            static func relayRules32<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.udp_relay.relay_rules_32", defaultValue: "Relay Rules (\(p0) / 32)")
            }
            static var relayUdpDiscoveryPacketsAcross: String { String(localized: "apps.udp_relay.relay_udp_discovery_packets_across", defaultValue: "Relay UDP discovery packets across connected IPv4 subnets while preserving source addresses (e.g., for cross-subnet LocalSend)") }
            static var resetLocalsendToDefaults: String { String(localized: "apps.udp_relay.reset_localsend_to_defaults", defaultValue: "Reset LocalSend to Defaults") }
            static var restartUdpDiscoveryRelay: String { String(localized: "apps.udp_relay.restart_udp_discovery_relay", defaultValue: "Restart UDP Discovery Relay?") }
            static var restoreLocalsendDefaultConfiguration: String { String(localized: "apps.udp_relay.restore_localsend_default_configuration", defaultValue: "Restore LocalSend default configuration?") }
            static func rules<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "apps.udp_relay.rules", defaultValue: "Rules (\(p0))")
            }
            static var searchRuleNamePortNetwork: String { String(localized: "apps.udp_relay.search_rule_name_port_network", defaultValue: "Search rule name, port, or network...") }
            static var selectLeast2DistinctLogical: String { String(localized: "apps.udp_relay.select_least_2_distinct_logical", defaultValue: "Select at least 2 distinct logical networks for bidirectional rules, or separate input and output networks for unidirectional rules") }
            static var stopUdpDiscoveryRelay: String { String(localized: "apps.udp_relay.stop_udp_discovery_relay", defaultValue: "Stop UDP Discovery Relay?") }
            static var udpDiscoveryRelayLog: String { String(localized: "apps.udp_relay.udp_discovery_relay_log", defaultValue: "UDP Discovery Relay Log") }
            static var udpDiscoveryRelayService: String { String(localized: "apps.udp_relay.udp_discovery_relay_service", defaultValue: "UDP Discovery Relay Service") }
            static var udpPort: String { String(localized: "apps.udp_relay.udp_port", defaultValue: "UDP Port") }
            static var uptime: String { String(localized: "apps.udp_relay.uptime", defaultValue: "Uptime") }
            static var waitingForDaemonStatistics: String { String(localized: "apps.udp_relay.waiting_for_daemon_statistics", defaultValue: "Waiting for daemon statistics...") }
            static var willReplaceCurrentRelayRules: String { String(localized: "apps.udp_relay.will_replace_current_relay_rules", defaultValue: "This will replace the current relay rules with the LocalSend defaults.") }
        }

        enum ZeroTier {
            static var allowRemoteAccessToLan: String { String(localized: "apps.zerotier.allow_remote_access_to_lan", defaultValue: "Allow Remote Access to LAN") }
            static var allowRemoteAccessToWan: String { String(localized: "apps.zerotier.allow_remote_access_to_wan", defaultValue: "Allow Remote Access to WAN") }
            static var buildSoftwareDefinedVirtualLan: String { String(localized: "apps.zerotier.build_software_defined_virtual_lan", defaultValue: "Build a software-defined virtual LAN (SD-WAN) to connect devices across the internet") }
            static var copyNetworkId: String { String(localized: "apps.zerotier.copy_network_id", defaultValue: "Copy Network ID") }
            static var copyRouteMapping: String { String(localized: "apps.zerotier.copy_route_mapping", defaultValue: "Copy Route Mapping") }
            static var eG8056c2e21c00000116Digit: String { String(localized: "apps.zerotier.e_g_8056c2e21c000001_16_digit", defaultValue: "e.g. 8056c2e21c000001 (16-digit hex)") }
            static var enableZerotier: String { String(localized: "apps.zerotier.enable_zerotier", defaultValue: "Enable ZeroTier") }
            static var getStartedCreateNetworkZerotier: String { String(localized: "apps.zerotier.get_started_create_network_zerotier", defaultValue: "To get started, create a network in ZeroTier Central and obtain your 16-character Network ID.") }
            static var goToAuthorization: String { String(localized: "apps.zerotier.go_to_authorization", defaultValue: "Go to Authorization") }
            static var joinRequestSentAuthorizeDevice: String { String(localized: "apps.zerotier.join_request_sent_authorize_device", defaultValue: "Join request sent. Authorize this device in ZeroTier Central.") }
            static var loadingZerotierSettings: String { String(localized: "apps.zerotier.loading_zerotier_settings", defaultValue: "Loading ZeroTier settings...") }
            static var openZerotierCentral: String { String(localized: "apps.zerotier.open_zerotier_central", defaultValue: "Open ZeroTier Central") }
            static var wanEthernet: String { String(localized: "apps.zerotier.wan_ethernet", defaultValue: "WAN (Ethernet)") }
            static var wanEthernet1: String { String(localized: "apps.zerotier.wan_ethernet_1", defaultValue: "WAN (Ethernet 1)") }
            static var wanEthernet2: String { String(localized: "apps.zerotier.wan_ethernet_2", defaultValue: "WAN (Ethernet 2)") }
            static var wanRepeater: String { String(localized: "apps.zerotier.wan_repeater", defaultValue: "WAN (Repeater)") }
            static var zerotierManagedRoutesReference: String { String(localized: "apps.zerotier.zerotier_managed_routes_reference", defaultValue: "ZeroTier Managed Routes Reference") }
            static var zerotierNetworkNotFoundVerify: String { String(localized: "apps.zerotier.zerotier_network_not_found_verify", defaultValue: "ZeroTier network not found. Verify the Network ID.") }
            static var zerotierSettings: String { String(localized: "apps.zerotier.zerotier_settings", defaultValue: "ZeroTier Settings") }
            static var zerotierStatus: String { String(localized: "apps.zerotier.zerotier_status", defaultValue: "ZeroTier Status") }
            static var zerotierVirtualIp: String { String(localized: "apps.zerotier.zerotier_virtual_ip", defaultValue: "ZeroTier Virtual IP") }
        }
    }
}
