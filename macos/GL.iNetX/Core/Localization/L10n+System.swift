import Foundation

extension L10n {
    enum System {
        static var allModules: String { String(localized: "system.all_modules", defaultValue: "All Modules") }
        static func dHM<T0: CustomStringConvertible, T1: CustomStringConvertible, T2: CustomStringConvertible>(_ arg0: T0, _ arg1: T1, _ arg2: T2) -> String {
            let p0 = String(describing: arg0)
            let p1 = String(describing: arg1)
            let p2 = String(describing: arg2)
            return String(localized: "system.d_h_m", defaultValue: "\(p0)d \(p1)h \(p2)m")
        }
        static func hM<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
            let p0 = String(describing: arg0)
            let p1 = String(describing: arg1)
            return String(localized: "system.h_m", defaultValue: "\(p0)h \(p1)m")
        }
        static var resettingToFactoryDefaults: String { String(localized: "system.resetting_to_factory_defaults", defaultValue: "Resetting to factory defaults...") }
        static var scanning: String { String(localized: "system.scanning", defaultValue: "Scanning...") }
        static var udpDiscoveryRelay: String { String(localized: "system.udp_discovery_relay", defaultValue: "UDP Discovery Relay") }

        enum Admin {
            static var aclWanInboundRules: String { String(localized: "system.admin.acl_wan_inbound_rules", defaultValue: "ACL WAN Inbound Rules") }
            static var adminAccount: String { String(localized: "system.admin.admin_account", defaultValue: "Admin Account") }
            static var adminPasswordStrength: String { String(localized: "system.admin.admin_password_strength", defaultValue: "Admin Password Strength") }
            static var adminPasswordWeakStillSet: String { String(localized: "system.admin.admin_password_weak_still_set", defaultValue: "Admin password is weak or still set to the default. Changing it to a strong password is recommended.") }
            static var allLevels: String { String(localized: "system.admin.all_levels", defaultValue: "All Levels") }
            static var allowingSshAccessWanMay: String { String(localized: "system.admin.allowing_ssh_access_wan_may", defaultValue: "Allowing SSH access from WAN may expose the router to brute-force attacks.") }
            static var allowingWanPingResponsesIncreases: String { String(localized: "system.admin.allowing_wan_ping_responses_increases", defaultValue: "Allowing WAN Ping responses increases the chance of your router being discovered by public scans.") }
            static var appSecurity: String { String(localized: "system.admin.app_security", defaultValue: "App Security") }
            static var changeAdminPassword: String { String(localized: "system.admin.change_admin_password", defaultValue: "Change Admin Password") }
            static var closeOpenPorts: String { String(localized: "system.admin.close_open_ports", defaultValue: "Close Open Ports") }
            static var cloud: String { String(localized: "system.admin.cloud", defaultValue: "Cloud") }
            static var cloudLogs: String { String(localized: "system.admin.cloud_logs", defaultValue: "Cloud Logs") }
            static var confirmNewPassword: String { String(localized: "system.admin.confirm_new_password", defaultValue: "Confirm New Password") }
            static var crashed: String { String(localized: "system.admin.crashed", defaultValue: "Crashed") }
            static var currentAdminPasswordIncorrectCheck: String { String(localized: "system.admin.current_admin_password_incorrect_check", defaultValue: "Current admin password is incorrect. Please check and try again.") }
            static func currentLatest<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "system.admin.current_latest", defaultValue: "(Current: \(p0), Latest: \(p1))")
            }
            static var currentPassword: String { String(localized: "system.admin.current_password", defaultValue: "Current Password") }
            static var currentSessionWillEndAfter: String { String(localized: "system.admin.current_session_will_end_after", defaultValue: "Your current session will end after changing the password. Please sign in again with your new password.") }
            static var disableDdns: String { String(localized: "system.admin.disable_ddns", defaultValue: "Disable DDNS") }
            static var disableDmz: String { String(localized: "system.admin.disable_dmz", defaultValue: "Disable DMZ") }
            static var disableRemoteHttps: String { String(localized: "system.admin.disable_remote_https", defaultValue: "Disable Remote HTTPS") }
            static var disableSambaWanAccess: String { String(localized: "system.admin.disable_samba_wan_access", defaultValue: "Disable Samba WAN Access") }
            static var disableTailscale: String { String(localized: "system.admin.disable_tailscale", defaultValue: "Disable Tailscale") }
            static var disableUpnp: String { String(localized: "system.admin.disable_upnp", defaultValue: "Disable UPnP") }
            static var disableWanPing: String { String(localized: "system.admin.disable_wan_ping", defaultValue: "Disable WAN Ping") }
            static var disableWanSsh: String { String(localized: "system.admin.disable_wan_ssh", defaultValue: "Disable WAN SSH") }
            static var disableWebdavWanAccess: String { String(localized: "system.admin.disable_webdav_wan_access", defaultValue: "Disable WebDAV WAN Access") }
            static var disableZerotier: String { String(localized: "system.admin.disable_zerotier", defaultValue: "Disable ZeroTier") }
            static var dmzHostExposure: String { String(localized: "system.admin.dmz_host_exposure", defaultValue: "DMZ Host Exposure") }
            static var downloadingFirmware: String { String(localized: "system.admin.downloading_firmware", defaultValue: "Downloading firmware...") }
            static func downloadingFirmwareFormatted<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.admin.downloading_firmware_formatted", defaultValue: "Downloading firmware (\(p0)%)...")
            }
            static var dpiContentProtection: String { String(localized: "system.admin.dpi_content_protection", defaultValue: "DPI Content Protection") }
            static var dpiMaliciousWebsiteContentProtection: String { String(localized: "system.admin.dpi_malicious_website_content_protection", defaultValue: "DPI malicious website and content protection is not enabled. Enabling it is recommended for safer browsing.") }
            static var dynamicDnsDdns: String { String(localized: "system.admin.dynamic_dns_ddns", defaultValue: "Dynamic DNS (DDNS)") }
            static var enablingDdnsBindsDeviceHostname: String { String(localized: "system.admin.enabling_ddns_binds_device_hostname", defaultValue: "Enabling DDNS binds your device hostname to your public IP. Turning it off is recommended if remote access is not needed.") }
            static var enablingDmzExposesSpecifiedLan: String { String(localized: "system.admin.enabling_dmz_exposes_specified_lan", defaultValue: "Enabling DMZ exposes the specified LAN host directly to the public internet, posing a significant security risk.") }
            static var enablingUpnpAllowsLanApps: String { String(localized: "system.admin.enabling_upnp_allows_lan_apps", defaultValue: "Enabling UPnP allows LAN apps to automatically open public ports. Turning it off when not needed is recommended.") }
            static var enterCurrentAdminPassword: String { String(localized: "system.admin.enter_current_admin_password", defaultValue: "Enter current admin password") }
            static var enterNewPassword1063: String { String(localized: "system.admin.enter_new_password_10_63", defaultValue: "Enter a new password (10–63 characters)") }
            static var error: String { String(localized: "system.admin.error", defaultValue: "Error") }
            static func failedToChangeAdministratorPassword<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.admin.failed_to_change_administrator_password", defaultValue: "Failed to change administrator password: \(p0)")
            }
            static func failedToSaveFanSettings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.admin.failed_to_save_fan_settings", defaultValue: "Failed to save fan settings: \(p0)")
            }
            static func failedToSwitchUsbMode<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.admin.failed_to_switch_usb_mode", defaultValue: "Failed to switch USB mode: \(p0)")
            }
            static func failedToToggleLedState<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.admin.failed_to_toggle_led_state", defaultValue: "Failed to toggle LED state: \(p0)")
            }
            static func failedToUploadFirmware<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.admin.failed_to_upload_firmware", defaultValue: "Failed to upload firmware: \(p0)")
            }
            static func fanTemperatureThresholdUpdatedC<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.admin.fan_temperature_threshold_updated_c", defaultValue: "Fan temperature threshold updated to \(p0)°C")
            }
            static var firmwareDiffersSignificantlyCurrentVersion: String { String(localized: "system.admin.firmware_differs_significantly_current_version", defaultValue: "This firmware differs significantly from the current version; keeping existing settings is not recommended.") }
            static var firmwareDownloadVerificationComplete: String { String(localized: "system.admin.firmware_download_verification_complete", defaultValue: "Firmware download and verification complete. Preparing to install...") }
            static var firmwareFileSizeExceedsDevice: String { String(localized: "system.admin.firmware_file_size_exceeds_device", defaultValue: "Firmware file size exceeds the device limit and cannot be installed.") }
            static var firmwareFileTooLargeHttp: String { String(localized: "system.admin.firmware_file_too_large_http", defaultValue: "Firmware file is too large (HTTP 413) and exceeds the router's limit.") }
            static var firmwareIsUpToDate: String { String(localized: "system.admin.firmware_is_up_to_date", defaultValue: "Firmware is up to date") }
            static var firmwareNotSupportedRouter: String { String(localized: "system.admin.firmware_not_supported_router", defaultValue: "This firmware is not supported by your router.") }
            static var firmwareSysupgradePreCheckFailed: String { String(localized: "system.admin.firmware_sysupgrade_pre_check_failed", defaultValue: "Firmware sysupgrade pre-check failed; installation blocked.") }
            static var firmwareUpdateAvailable: String { String(localized: "system.admin.firmware_update_available", defaultValue: "Firmware Update Available") }
            static var firmwareVerifiedReadyInstall: String { String(localized: "system.admin.firmware_verified_ready_install", defaultValue: "Firmware verified and ready to install.") }
            static var firmwareVersionCheck: String { String(localized: "system.admin.firmware_version_check", defaultValue: "Firmware Version Check") }
            static var firmwareVersionTooOldDowngrades: String { String(localized: "system.admin.firmware_version_too_old_downgrades", defaultValue: "Firmware version is too old; downgrades are not allowed.") }
            static var fix: String { String(localized: "system.admin.fix", defaultValue: "Fix") }
            static var fixing: String { String(localized: "system.admin.fixing", defaultValue: "Fixing...") }
            static var globalVpnKillSwitch: String { String(localized: "system.admin.global_vpn_kill_switch", defaultValue: "Global VPN Kill Switch") }
            static var goToEdit: String { String(localized: "system.admin.go_to_edit", defaultValue: "Go to Edit") }
            static var goToSettings: String { String(localized: "system.admin.go_to_settings", defaultValue: "Go to Settings") }
            static var goToUpgrade: String { String(localized: "system.admin.go_to_upgrade", defaultValue: "Go to Upgrade") }
            static func guestWifi<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.admin.guest_wifi", defaultValue: "\(p0) Guest Wi-Fi")
            }
            static var hardwarePlatformCheckFailedFirmware: String { String(localized: "system.admin.hardware_platform_check_failed_firmware", defaultValue: "Hardware platform check failed: firmware does not match this router model.") }
            static var highRisk: String { String(localized: "system.admin.high_risk", defaultValue: "High Risk") }
            static var info: String { String(localized: "system.admin.info", defaultValue: "Info") }
            static var insufficientRouterMemoryHttp507: String { String(localized: "system.admin.insufficient_router_memory_http_507", defaultValue: "Insufficient router memory (HTTP 507). Reboot before uploading firmware.") }
            static var insufficientRouterMemoryRebootBefore: String { String(localized: "system.admin.insufficient_router_memory_reboot_before", defaultValue: "Insufficient router memory. Please reboot before uploading firmware.") }
            static var kernel: String { String(localized: "system.admin.kernel", defaultValue: "Kernel") }
            static var mainWifiSecurity: String { String(localized: "system.admin.main_wifi_security", defaultValue: "Main Wi-Fi Security") }
            static var mloGuestWifiMld: String { String(localized: "system.admin.mlo_guest_wifi_mld", defaultValue: "MLO Guest Wi-Fi (MLD)") }
            static var must1063Characters: String { String(localized: "system.admin.must_10_63_characters", defaultValue: "Must be 10 to 63 characters") }
            static var mustIncludeLeast2Uppercase: String { String(localized: "system.admin.must_include_least_2_uppercase", defaultValue: "Must include at least 2 of: uppercase, lowercase, digits, and special characters") }
            static var n2g4GuestWifi: String { String(localized: "system.admin.n_2g4_guest_wifi", defaultValue: "2.4G Guest Wi-Fi") }
            static var n2g4MainWifi: String { String(localized: "system.admin.n_2g4_main_wifi", defaultValue: "2.4G Main Wi-Fi") }
            static var n5gGuestWifi: String { String(localized: "system.admin.n_5g_guest_wifi", defaultValue: "5G Guest Wi-Fi") }
            static var n5gMainWifi: String { String(localized: "system.admin.n_5g_main_wifi", defaultValue: "5G Main Wi-Fi") }
            static var newPassword: String { String(localized: "system.admin.new_password", defaultValue: "New Password") }
            static var newPasswordCannotSameCurrent: String { String(localized: "system.admin.new_password_cannot_same_current", defaultValue: "New password cannot be the same as the current password") }
            static var newPasswordCannotSameCurrentPassword: String { String(localized: "system.admin.new_password_cannot_same_current_password", defaultValue: "New password cannot be the same as the current password.") }
            static var newPasswordContainsUnsupportedCharacters: String { String(localized: "system.admin.new_password_contains_unsupported_characters", defaultValue: "New password contains unsupported characters (only uppercase/lowercase letters, digits, and standard ASCII symbols are allowed).") }
            static var newPasswordMust1063: String { String(localized: "system.admin.new_password_must_10_63", defaultValue: "New password must be 10 to 63 characters long.") }
            static var newPasswordMustContainLeast: String { String(localized: "system.admin.new_password_must_contain_least", defaultValue: "New password must contain at least two of: uppercase letters, lowercase letters, digits, and special characters.") }
            static var newPasswordsDoNotMatch: String { String(localized: "system.admin.new_passwords_do_not_match", defaultValue: "New passwords do not match") }
            static var newPasswordsDoNotMatchMessage: String { String(localized: "system.admin.new_passwords_do_not_match_message", defaultValue: "New passwords do not match.") }
            static var newPasswordsMatch: String { String(localized: "system.admin.new_passwords_match", defaultValue: "New passwords match") }
            static var newRouterFirmwareAvailableUpgrading: String { String(localized: "system.admin.new_router_firmware_available_upgrading", defaultValue: "New router firmware available. Upgrading promptly is recommended for the latest security patches.") }
            static var nginxErrorLog: String { String(localized: "system.admin.nginx_error_log", defaultValue: "Nginx Error Log") }
            static var noValidFirmwareFileDetected: String { String(localized: "system.admin.no_valid_firmware_file_detected", defaultValue: "No valid firmware file detected. Please upload again.") }
            static var nonOfficialGlInetFirmware: String { String(localized: "system.admin.non_official_gl_inet_firmware", defaultValue: "Non-official GL.iNet firmware detected. Unchecking \"Keep Settings\" is recommended.") }
            static func onlineUpgradeEndedFailedStatus<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.admin.online_upgrade_ended_failed_status", defaultValue: "Online upgrade ended or failed (status code \(p0))")
            }
            static var onlyUppercaseLowercaseLettersDigits: String { String(localized: "system.admin.only_uppercase_lowercase_letters_digits", defaultValue: "Only uppercase/lowercase letters, digits, spaces, or common ASCII symbols") }
            static var pendingCheck: String { String(localized: "system.admin.pending_check", defaultValue: "Pending Check") }
            static var permissiveInboundAclRulesDetected: String { String(localized: "system.admin.permissive_inbound_acl_rules_detected", defaultValue: "Permissive inbound ACL rules detected; reviewing your access control policies is recommended.") }
            static var pleaseEnterYourCurrentAdminPassword: String { String(localized: "system.admin.please_enter_your_current_admin_password", defaultValue: "Please enter your current admin password.") }
            static var portForwardingRulesExposePublic: String { String(localized: "system.admin.port_forwarding_rules_expose_public", defaultValue: "Port forwarding rules expose public ports to LAN devices. Verify that all forwarded services are necessary and trusted.") }
            static var primaryWifiHasNoPassword: String { String(localized: "system.admin.primary_wifi_has_no_password", defaultValue: "Primary Wi-Fi has no password or uses weak encryption. Enabling WPA2/WPA3 in Wireless Settings is recommended.") }
            static var reEnterNewPassword: String { String(localized: "system.admin.re_enter_new_password", defaultValue: "Re-enter new password") }
            static var recommendations: String { String(localized: "system.admin.recommendations", defaultValue: "Recommendations") }
            static var recommendedOptimization: String { String(localized: "system.admin.recommended_optimization", defaultValue: "Recommended Optimization") }
            static var regularlyCheckingInstallingLatestOfficial: String { String(localized: "system.admin.regularly_checking_installing_latest_official", defaultValue: "Regularly checking for and installing the latest official firmware is recommended.") }
            static var respondToPingOnWan: String { String(localized: "system.admin.respond_to_ping_on_wan", defaultValue: "Respond to Ping on WAN") }
            static var routerCurrentlyExposesCustomListening: String { String(localized: "system.admin.router_currently_exposes_custom_listening", defaultValue: "The router currently exposes custom listening ports to the external network. Close unnecessary open ports.") }
            static var routerLedIndicatorsTurnedOff: String { String(localized: "system.admin.router_led_indicators_turned_off", defaultValue: "Router LED indicators turned off") }
            static var routerLedIndicatorsTurnedOn: String { String(localized: "system.admin.router_led_indicators_turned_on", defaultValue: "Router LED indicators turned on") }
            static var sambaFileSharingAccessibleWan: String { String(localized: "system.admin.samba_file_sharing_accessible_wan", defaultValue: "Samba file sharing is accessible from WAN, posing a high data exposure risk.") }
            static var sambaPublicShareAccess: String { String(localized: "system.admin.samba_public_share_access", defaultValue: "Samba Public Share Access") }
            static var scheduledTxPower: String { String(localized: "system.admin.scheduled_tx_power", defaultValue: "Scheduled TX Power") }
            static var security: String { String(localized: "system.admin.security", defaultValue: "Security") }
            static var securityRisk: String { String(localized: "system.admin.security_risk", defaultValue: "Security Risk") }
            static var selectValidUsbPortMode: String { String(localized: "system.admin.select_valid_usb_port_mode", defaultValue: "Please select a valid USB port mode.") }
            static func statusCode<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.admin.status_code", defaultValue: "Status code: \(p0)")
            }
            static var systemSecurity: String { String(localized: "system.admin.system_security", defaultValue: "System Security") }
            static var tailscaleRemoteAccess: String { String(localized: "system.admin.tailscale_remote_access", defaultValue: "Tailscale Remote Access") }
            static var tailscaleRunningEnsureOnlyTrusted: String { String(localized: "system.admin.tailscale_running_ensure_only_trusted", defaultValue: "Tailscale is running. Ensure only trusted devices are authorized.") }
            static func targetFanTemperatureMustBetween<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.admin.target_fan_temperature_must_between", defaultValue: "Target fan temperature must be between \(p0)°C and 90°C.")
            }
            static var unknownErrorDuringFirmwareVerification: String { String(localized: "system.admin.unknown_error_during_firmware_verification", defaultValue: "Unknown error during firmware verification; installation blocked.") }
            static var unrecognizedFirmwareVersionProceedCaution: String { String(localized: "system.admin.unrecognized_firmware_version_proceed_caution", defaultValue: "Unrecognized firmware version. Proceed with caution and uncheck \"Keep Settings\".") }
            static var upgradeNow: String { String(localized: "system.admin.upgrade_now", defaultValue: "Upgrade Now") }
            static var uploadedFirmwareOlderVersionUnchecking: String { String(localized: "system.admin.uploaded_firmware_older_version_unchecking", defaultValue: "The uploaded firmware is an older version. Unchecking \"Keep Settings\" before installing is recommended.") }
            static var upnpAutoPortMapping: String { String(localized: "system.admin.upnp_auto_port_mapping", defaultValue: "UPnP Auto Port Mapping") }
            static func usbPortModeSwitchedTo<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.admin.usb_port_mode_switched_to", defaultValue: "USB port mode switched to \(p0)")
            }
            static var wanHttpsAccessRouterAdmin: String { String(localized: "system.admin.wan_https_access_router_admin", defaultValue: "WAN HTTPS access to the router admin panel is open. Turning it off is recommended when remote management is not needed.") }
            static var wanHttpsRemoteManagement: String { String(localized: "system.admin.wan_https_remote_management", defaultValue: "WAN HTTPS Remote Management") }
            static var wanSshRemoteAccess: String { String(localized: "system.admin.wan_ssh_remote_access", defaultValue: "WAN SSH Remote Access") }
            static var webdavFileSharingAccessibleWan: String { String(localized: "system.admin.webdav_file_sharing_accessible_wan", defaultValue: "WebDAV file sharing is accessible from WAN; restricting access to LAN is recommended.") }
            static var webdavPublicAccess: String { String(localized: "system.admin.webdav_public_access", defaultValue: "WebDAV Public Access") }
            static var wireless: String { String(localized: "system.admin.wireless", defaultValue: "Wireless") }
            static var wirelessSecurity: String { String(localized: "system.admin.wireless_security", defaultValue: "Wireless Security") }
            static var withoutVpnKillSwitchEnabled: String { String(localized: "system.admin.without_vpn_kill_switch_enabled", defaultValue: "Without the VPN Kill Switch enabled, an unexpected VPN disconnect may leak your real traffic.") }
            static var zerotierRemoteAccess: String { String(localized: "system.admin.zerotier_remote_access", defaultValue: "ZeroTier Remote Access") }
            static var zerotierVirtualLanServiceRunning: String { String(localized: "system.admin.zerotier_virtual_lan_service_running", defaultValue: "ZeroTier virtual LAN service is running. Verify network member access permissions.") }
        }

        enum Hardware {
            static func assignQuickToggleActionPhysical<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.hardware.assign_quick_toggle_action_physical", defaultValue: "Assign a quick toggle action to the physical switch (\(p0))")
            }
            static var confirmSwitchStateSync: String { String(localized: "system.hardware.confirm_switch_state_sync", defaultValue: "Confirm Switch State Sync") }
            static var currentAssignedAction: String { String(localized: "system.hardware.current_assigned_action", defaultValue: "Current Assigned Action") }
            static var currentSubFeature: String { String(localized: "system.hardware.current_sub_feature", defaultValue: "Current Sub-feature") }
            static var enableDeviceLedIndicators: String { String(localized: "system.hardware.enable_device_led_indicators", defaultValue: "Enable Device LED Indicators") }
            static func enabled<T0: CustomStringConvertible, T1: CustomStringConvertible, T2: CustomStringConvertible, T3: CustomStringConvertible>(_ arg0: T0, _ arg1: T1, _ arg2: T2, _ arg3: T3) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                let p2 = String(describing: arg2)
                let p3 = String(describing: arg3)
                return String(localized: "system.hardware.enabled", defaultValue: "Enabled (\(p0):\(p1)–\(p2):\(p3))")
            }
            static var failedToLoadToggleSwitch: String { String(localized: "system.hardware.failed_to_load_toggle_switch", defaultValue: "Failed to load toggle switch") }
            static var goToScheduledTasks: String { String(localized: "system.hardware.go_to_scheduled_tasks", defaultValue: "Go to Scheduled Tasks") }
            static var ledIndicator: String { String(localized: "system.hardware.led_indicator", defaultValue: "LED Indicator") }
            static var loadingHardwareAndPeripheralSettings: String { String(localized: "system.hardware.loading_hardware_and_peripheral_settings", defaultValue: "Loading hardware and peripheral settings...") }
            static var noAdditionalHardwareControlsDevice: String { String(localized: "system.hardware.no_additional_hardware_controls_device", defaultValue: "No additional hardware controls on this device") }
            static var noConfigurablePhysicalToggleSwitch: String { String(localized: "system.hardware.no_configurable_physical_toggle_switch", defaultValue: "No configurable physical toggle switch, cooling fan, LED indicator, or USB protocol switch detected.") }
            static var nonRouterModeApRepeater: String { String(localized: "system.hardware.non_router_mode_ap_repeater", defaultValue: "In non-router mode (AP / Repeater / WDS), only the Wi-Fi or LED toggle can be assigned") }
            static var noteNoRepeaterWifiNetworks: String { String(localized: "system.hardware.note_no_repeater_wifi_networks", defaultValue: "Note: No repeater Wi-Fi networks are saved yet. Add one in \"Internet → Repeater\" before enabling the repeater switch.") }
            static var operatingProtocol: String { String(localized: "system.hardware.operating_protocol", defaultValue: "Operating Protocol") }
            static var physicalToggleSwitchPositionDoes: String { String(localized: "system.hardware.physical_toggle_switch_position_does", defaultValue: "The physical toggle switch position does not match the target service state. Sync the service state to the switch position now?") }
            static var physicalToggleSwitchSettings: String { String(localized: "system.hardware.physical_toggle_switch_settings", defaultValue: "Physical Toggle Switch Settings") }
            static var saveMappingOnlyNoStatus: String { String(localized: "system.hardware.save_mapping_only_no_status", defaultValue: "Save Mapping Only (No Status Sync)") }
            static var startThreshold: String { String(localized: "system.hardware.start_threshold", defaultValue: "Start Threshold") }
            static var stopped: String { String(localized: "system.hardware.stopped", defaultValue: "Stopped") }
            static var subFeatureTunnel: String { String(localized: "system.hardware.sub_feature_tunnel", defaultValue: "Sub-feature / Tunnel") }
            static var switchUsbPortMode: String { String(localized: "system.hardware.switch_usb_port_mode", defaultValue: "Switch USB Port Mode?") }
            static var switchingBetweenUsb20: String { String(localized: "system.hardware.switching_between_usb_2_0", defaultValue: "Switching between USB 2.0 and USB 3.0 will briefly reset connected USB devices (USB 3.0 may cause slight interference on some 2.4 GHz Wi-Fi channels). Continue?") }
            static var syncToggleSwitchStateNow: String { String(localized: "system.hardware.sync_toggle_switch_state_now", defaultValue: "Sync Toggle Switch State Now") }
            static var targetFunction: String { String(localized: "system.hardware.target_function", defaultValue: "Target Function") }
            static func thresholdCFanMayRun<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.hardware.threshold_c_fan_may_run", defaultValue: "Threshold ≤ \(p0) °C; the fan may run at high speed continuously")
            }
            static var usb30OffersHigher: String { String(localized: "system.hardware.usb_3_0_offers_higher", defaultValue: "USB 3.0 offers higher speeds; switch back to USB 2.0 if it interferes with 2.4 GHz Wi-Fi.") }
            static var usbPortMode: String { String(localized: "system.hardware.usb_port_mode", defaultValue: "USB Port Mode") }
            static var whenTurnedOffFrontLed: String { String(localized: "system.hardware.when_turned_off_front_led", defaultValue: "When turned off, the front LED will turn off. You can schedule automatic on/off hours in Scheduled Tasks.") }
        }

        enum Log {
            static var clear: String { String(localized: "system.log.clear", defaultValue: "Clear") }
            static var clearCrashDumpLogsStored: String { String(localized: "system.log.clear_crash_dump_logs_stored", defaultValue: "Clear crash dump logs stored on the router? This action cannot be undone.") }
            static var clearCrashLogs: String { String(localized: "system.log.clear_crash_logs", defaultValue: "Clear Crash Logs") }
            static var crashLogsCleared: String { String(localized: "system.log.crash_logs_cleared", defaultValue: "Crash logs cleared") }
            static var exportGeneralLogsOnly: String { String(localized: "system.log.export_general_logs_only", defaultValue: "Export General Logs Only") }
            static var exportLogsTar: String { String(localized: "system.log.export_logs_tar", defaultValue: "Export Logs (.tar)") }
            static var exportSystemLogs: String { String(localized: "system.log.export_system_logs", defaultValue: "Export System Logs") }
            static func failedToClearCrashLogs<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.log.failed_to_clear_crash_logs", defaultValue: "Failed to clear crash logs: \(p0)")
            }
            static func failedToFetchLogs<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.log.failed_to_fetch_logs", defaultValue: "Failed to fetch logs: \(p0)")
            }
            static func failedToFixSecurityIssue<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.log.failed_to_fix_security_issue", defaultValue: "Failed to fix security issue: \(p0)")
            }
            static func failedToLoadSystemLogs<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.log.failed_to_load_system_logs", defaultValue: "Failed to load system logs: \(p0)")
            }
            static func failedToSaveLogreadTar<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.log.failed_to_save_logread_tar", defaultValue: "Failed to save logread.tar: \(p0)")
            }
            static func failedToStartSecurityScan<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.log.failed_to_start_security_scan", defaultValue: "Failed to start security scan: \(p0)")
            }
            static var fetchingLogs: String { String(localized: "system.log.fetching_logs", defaultValue: "Fetching logs...") }
            static var filterSystemLogsLevelModule: String { String(localized: "system.log.filter_system_logs_level_module", defaultValue: "Filter system logs by level, module, and keyword") }
            static var includeDebugDiagnosticsLogreadTar: String { String(localized: "system.log.include_debug_diagnostics_logread_tar", defaultValue: "Include debug diagnostics in logread.tar?") }
            static var includeDebugInfoExport: String { String(localized: "system.log.include_debug_info_export", defaultValue: "Include Debug Info & Export") }
            static var keywordFilterSupportsZaZ0: String { String(localized: "system.log.keyword_filter_supports_za_z0", defaultValue: "Keyword filter (supports A-Za-z0-9 .-_:#/)") }
            static var level: String { String(localized: "system.log.level", defaultValue: "Level") }
            static func linesTotalSize<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "system.log.lines_total_size", defaultValue: "\(p0) lines total · Size \(p1)")
            }
            static var loadingRouterLogs: String { String(localized: "system.log.loading_router_logs", defaultValue: "Loading router logs...") }
            static var logArchiveGeneratedChooseSave: String { String(localized: "system.log.log_archive_generated_choose_save", defaultValue: "Log archive generated. Choose a save location.") }
            static var logCategory: String { String(localized: "system.log.log_category", defaultValue: "Log Category") }
            static var logFilter: String { String(localized: "system.log.log_filter", defaultValue: "Log Filter") }
            static func logLargeLinesTotalShowing<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "system.log.log_large_lines_total_showing", defaultValue: "Log is large (\(p0) lines total); showing only the last \(p1) lines for smoothness. Use Export in the top-right corner for the full log.")
            }
            static var logreadTarSavedLocally: String { String(localized: "system.log.logread_tar_saved_locally", defaultValue: "logread.tar saved locally") }
            static var logsRefreshed: String { String(localized: "system.log.logs_refreshed", defaultValue: "Logs refreshed") }
            static func module<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.log.module", defaultValue: "Module: \(p0)")
            }
            static var noLogEntries: String { String(localized: "system.log.no_log_entries", defaultValue: "No log entries") }
            static var noLogEntriesMatchCurrent: String { String(localized: "system.log.no_log_entries_match_current", defaultValue: "No log entries match the current filter.") }
            static var query: String { String(localized: "system.log.query", defaultValue: "Query") }
            static func showingLastLinesOriginalSize<T0: CustomStringConvertible, T1: CustomStringConvertible, T2: CustomStringConvertible>(_ arg0: T0, _ arg1: T1, _ arg2: T2) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                let p2 = String(describing: arg2)
                return String(localized: "system.log.showing_last_lines_original_size", defaultValue: "Showing last \(p0) of \(p1) lines · Original size \(p2)")
            }
            static func submittedFix<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.log.submitted_fix", defaultValue: "Submitted fix: \(p0)")
            }
            static var wordWrap: String { String(localized: "system.log.word_wrap", defaultValue: "Word Wrap") }
        }

        enum Reset {
            static var actionCannotUndoneDoNot: String { String(localized: "system.reset.action_cannot_undone_do_not", defaultValue: "This action cannot be undone! Do not power off the device during recovery, which takes about 3 minutes.") }
            static var afterFactoryResetAdminPassword: String { String(localized: "system.reset.after_factory_reset_admin_password", defaultValue: "After factory reset, the admin password, Wi-Fi SSID, and LAN subnet will revert to the defaults on the device label. You will need to set up and reconnect using those defaults.") }
            static var allNetworkWifiConnectionsWill: String { String(localized: "system.reset.all_network_wifi_connections_will", defaultValue: "All network and Wi-Fi connections will be interrupted for about 1–2 minutes during reboot. Your current settings will be preserved.") }
            static var autoDetectingRouterOnlineStatus: String { String(localized: "system.reset.auto_detecting_router_online_status", defaultValue: "Auto-detecting router online status") }
            static var erasesAllUserSettingsPasswords: String { String(localized: "system.reset.erases_all_user_settings_passwords", defaultValue: "Erases all user settings, passwords, VPN credentials, and plugin data") }
            static var factoryReset: String { String(localized: "system.reset.factory_reset", defaultValue: "Factory Reset") }
            static var factoryResetWillEraseAll: String { String(localized: "system.reset.factory_reset_will_erase_all", defaultValue: "Factory reset will erase all custom settings, Wi-Fi passwords, VPN profiles, and installed third-party plugins.") }
            static var finalConfirmationFactoryResetNow: String { String(localized: "system.reset.final_confirmation_factory_reset_now", defaultValue: "Final Confirmation: Factory Reset Now?") }
            static var highRiskAction: String { String(localized: "system.reset.high_risk_action", defaultValue: "High-Risk Action") }
            static var rebootNow: String { String(localized: "system.reset.reboot_now", defaultValue: "Reboot Now") }
            static var rebootRouter: String { String(localized: "system.reset.reboot_router", defaultValue: "Reboot Router") }
            static var rebootRouterIfPerformanceSlows: String { String(localized: "system.reset.reboot_router_if_performance_slows", defaultValue: "Reboot the router if performance slows down, after switching network modes, or to free up memory.") }
            static var rebootRouterQuestion: String { String(localized: "system.reset.reboot_router_question", defaultValue: "Reboot router?") }
            static var restartRouterOsWhileKeeping: String { String(localized: "system.reset.restart_router_os_while_keeping", defaultValue: "Restart the router OS while keeping all saved network and system settings") }
            static var restoreAllFirmwareSettingsFactory: String { String(localized: "system.reset.restore_all_firmware_settings_factory", defaultValue: "Restore all firmware settings to factory defaults") }
            static var routerBackOnlineGoConnection: String { String(localized: "system.reset.router_back_online_go_connection", defaultValue: "Router is back online. Go to Connection Settings to sign in again.") }
            static var routerIsRespondingAgain: String { String(localized: "system.reset.router_is_responding_again", defaultValue: "Router is responding again") }
            static var routerRecoveryTimedOut: String { String(localized: "system.reset.router_recovery_timed_out", defaultValue: "Router Recovery Timed Out") }
            static var sendingRebootCommand: String { String(localized: "system.reset.sending_reboot_command", defaultValue: "Sending reboot command...") }
            static var waitingDeviceRebootRestoreNetwork: String { String(localized: "system.reset.waiting_device_reboot_restore_network", defaultValue: "Waiting for the device to reboot and restore network connectivity...") }
            static var waitingForRouterToReboot: String { String(localized: "system.reset.waiting_for_router_to_reboot", defaultValue: "Waiting for router to reboot") }
            static var warningFactoryReset: String { String(localized: "system.reset.warning_factory_reset", defaultValue: "Warning: Factory Reset") }
        }

        enum Security {
            static var allItems: String { String(localized: "system.security.all_items", defaultValue: "All Items") }
            static func applyAutomaticSecurityFixFor<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "system.security.apply_automatic_security_fix_for", defaultValue: "Apply automatic security fix for \"\(p0)\"?\n\(p1)")
            }
            static var applySecurityFix: String { String(localized: "system.security.apply_security_fix", defaultValue: "Apply Security Fix?") }
            static func channelError<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.security.channel_error", defaultValue: "Channel error: \(p0)")
            }
            static func checkItemsInTotal<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.security.check_items_in_total", defaultValue: "\(p0) check items in total")
            }
            static var checkingSystemNetworkSecuritySettings: String { String(localized: "system.security.checking_system_network_security_settings", defaultValue: "Checking system and network security settings, please wait...") }
            static var filter: String { String(localized: "system.security.filter", defaultValue: "Filter") }
            static func highRisk<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.security.high_risk", defaultValue: "High Risk: \(p0)")
            }
            static func lastScanned<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.security.last_scanned", defaultValue: "Last Scanned: \(p0)")
            }
            static var noItemsProcessUnderCurrent: String { String(localized: "system.security.no_items_process_under_current", defaultValue: "No items to process under the current filter.") }
            static var noMatchingSecurityItems: String { String(localized: "system.security.no_matching_security_items", defaultValue: "No matching security items") }
            static var noSecurityScanRunYet: String { String(localized: "system.security.no_security_scan_run_yet", defaultValue: "No security scan run yet. Click \"Start Scan\" to perform a full router security check.") }
            static var notScanned: String { String(localized: "system.security.not_scanned", defaultValue: "Not Scanned") }
            static var notYetScanned: String { String(localized: "system.security.not_yet_scanned", defaultValue: "Not Yet Scanned") }
            static var receiveRealTimeSecurityScan: String { String(localized: "system.security.receive_real_time_security_scan", defaultValue: "Receive real-time security scan progress and remediation results") }
            static var risksRecommendations: String { String(localized: "system.security.risks_recommendations", defaultValue: "Risks & Recommendations") }
            static var routerSecurityHealthOverview: String { String(localized: "system.security.router_security_health_overview", defaultValue: "Router Security Health Overview") }
            static var runningSecurityScanWaitingRouter: String { String(localized: "system.security.running_security_scan_waiting_router", defaultValue: "Running security scan, waiting for router results...") }
            static var safe: String { String(localized: "system.security.safe", defaultValue: "Safe") }
            static func safeItems<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.security.safe_items", defaultValue: "Safe Items: \(p0)")
            }
            static var scanning: String { String(localized: "system.security.scanning", defaultValue: "Scanning...") }
            static var scanningSecurityItems: String { String(localized: "system.security.scanning_security_items", defaultValue: "Scanning security items...") }
            static var securityCheckItems: String { String(localized: "system.security.security_check_items", defaultValue: "Security Check Items") }
            static var securityScanDoesNotRun: String { String(localized: "system.security.security_scan_does_not_run", defaultValue: "Security Scan does not run automatically. Click the button below or \"Start Scan\" at the top right to begin.") }
            static var securityScore: String { String(localized: "system.security.security_score", defaultValue: "Security Score") }
            static var startScan: String { String(localized: "system.security.start_scan", defaultValue: "Start Scan") }
            static func suggestedOptimizations<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.security.suggested_optimizations", defaultValue: "Suggested Optimizations: \(p0)")
            }
        }

        enum Time {
            static var adguardHomeSwitch: String { String(localized: "system.time.adguard_home_switch", defaultValue: "AdGuard Home Switch") }
            static var adminPasswordChangedSuccessfullyLog: String { String(localized: "system.time.admin_password_changed_successfully_log", defaultValue: "Admin password changed successfully. Log in again with your new password.") }
            static var applyTimeZone: String { String(localized: "system.time.apply_time_zone", defaultValue: "Apply Time Zone") }
            static var autoTimeZoneDetection: String { String(localized: "system.time.auto_time_zone_detection", defaultValue: "Auto Time Zone Detection") }
            static var automaticallyRebootRouterScheduleMaintain: String { String(localized: "system.time.automatically_reboot_router_schedule_maintain", defaultValue: "Automatically reboot the router on schedule to maintain optimal performance") }
            static var automaticallyTurnDeviceLedsOff: String { String(localized: "system.time.automatically_turn_device_leds_off", defaultValue: "Automatically turn device LEDs on or off by day and time") }
            static var chooseTargetTimeZoneSync: String { String(localized: "system.time.choose_target_time_zone_sync", defaultValue: "Choose a target time zone, or sync time and time zone from this Mac") }
            static var currentRouterTimeTimeZone: String { String(localized: "system.time.current_router_time_time_zone", defaultValue: "Current Router Time & Time Zone") }
            static var currentTimeZoneName: String { String(localized: "system.time.current_time_zone_name", defaultValue: "Current Time Zone Name") }
            static var deviceReturnedNoConfigurableWifi: String { String(localized: "system.time.device_returned_no_configurable_wifi", defaultValue: "The device returned no configurable Wi-Fi schedule rules.") }
            static var eGAsiaShanghai: String { String(localized: "system.time.e_g_asia_shanghai", defaultValue: "e.g. Asia/Shanghai") }
            static var eGCst8: String { String(localized: "system.time.e_g_cst_8", defaultValue: "e.g. CST-8") }
            static var enableGuestWifiSchedule: String { String(localized: "system.time.enable_guest_wifi_schedule", defaultValue: "Enable Guest Wi-Fi Schedule") }
            static var enableLedSchedule: String { String(localized: "system.time.enable_led_schedule", defaultValue: "Enable LED Schedule") }
            static var enableScheduledReboot: String { String(localized: "system.time.enable_scheduled_reboot", defaultValue: "Enable Scheduled Reboot") }
            static func failedCheckSwitchSyncStatus<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.time.failed_check_switch_sync_status", defaultValue: "Failed to check switch sync status: \(p0)")
            }
            static func failedLoadTimeZoneSettings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.time.failed_load_time_zone_settings", defaultValue: "Failed to load time zone settings: \(p0)")
            }
            static func failedLoadToggleSwitchSettings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.time.failed_load_toggle_switch_settings", defaultValue: "Failed to load toggle switch settings: \(p0)")
            }
            static func failedSavePhysicalSwitchSettings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.time.failed_save_physical_switch_settings", defaultValue: "Failed to save physical switch settings: \(p0)")
            }
            static func failedToCheckSwitchStatus<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.time.failed_to_check_switch_status", defaultValue: "Failed to check switch status: \(p0)")
            }
            static func failedToLoadScheduledTasks<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.time.failed_to_load_scheduled_tasks", defaultValue: "Failed to load scheduled tasks: \(p0)")
            }
            static func failedToSaveLedSchedule<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.time.failed_to_save_led_schedule", defaultValue: "Failed to save LED schedule: \(p0)")
            }
            static func failedToSaveScheduledReboot<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.time.failed_to_save_scheduled_reboot", defaultValue: "Failed to save scheduled reboot: \(p0)")
            }
            static func failedToSaveTimezoneSettings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.time.failed_to_save_timezone_settings", defaultValue: "Failed to save timezone settings: \(p0)")
            }
            static func failedToSaveWifiSchedule<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.time.failed_to_save_wifi_schedule", defaultValue: "Failed to save Wi-Fi schedule: \(p0)")
            }
            static var filterTimeZonesEG: String { String(localized: "system.time.filter_time_zones_e_g", defaultValue: "Filter time zones (e.g., Asia/Shanghai, America/New_York)") }
            static var guestWifiSchedule: String { String(localized: "system.time.guest_wifi_schedule", defaultValue: "Guest Wi-Fi Schedule") }
            static var guestWifiStartEndTimes: String { String(localized: "system.time.guest_wifi_start_end_times", defaultValue: "Guest Wi-Fi start and end times cannot be the same") }
            static var ledIndicatorSwitch: String { String(localized: "system.time.led_indicator_switch", defaultValue: "LED Indicator Switch") }
            static var ledSchedule: String { String(localized: "system.time.led_schedule", defaultValue: "LED Schedule") }
            static var ledScheduleSaved: String { String(localized: "system.time.led_schedule_saved", defaultValue: "LED schedule saved") }
            static var loadingRouterTimeZoneSettings: String { String(localized: "system.time.loading_router_time_zone_settings", defaultValue: "Loading router time zone settings...") }
            static var loadingScheduledTasks: String { String(localized: "system.time.loading_scheduled_tasks", defaultValue: "Loading scheduled tasks...") }
            static var mainWifi2g45g: String { String(localized: "system.time.main_wifi_2g4_5g", defaultValue: "Main Wi-Fi (2.4G / 5G)") }
            static var manageScheduledOffScheduledTx: String { String(localized: "system.time.manage_scheduled_off_scheduled_tx", defaultValue: "Manage scheduled on/off or scheduled TX power for 2.4G / 5G / MLO (MLD) bands") }
            static var mldBandOnlySupportsScheduled: String { String(localized: "system.time.mld_band_only_supports_scheduled", defaultValue: "The MLD band only supports scheduled mode.") }
            static var mode: String { String(localized: "system.time.mode", defaultValue: "Mode") }
            static var noActionDisablePhysicalSwitch: String { String(localized: "system.time.no_action_disable_physical_switch", defaultValue: "No Action (Disable Physical Switch)") }
            static var noMatchingTimeZoneFound: String { String(localized: "system.time.no_matching_time_zone_found", defaultValue: "No matching time zone found") }
            static var off: String { String(localized: "system.time.off", defaultValue: "Off") }
            static var onOffTimes: String { String(localized: "system.time.on_off_times", defaultValue: "On & Off Times") }
            static var posixRule: String { String(localized: "system.time.posix_rule", defaultValue: "POSIX Rule") }
            static var posixTimezone: String { String(localized: "system.time.posix_timezone", defaultValue: "POSIX Timezone") }
            static var powerControl: String { String(localized: "system.time.power_control", defaultValue: "Power Control") }
            static var powerReductionRecoverySchedule: String { String(localized: "system.time.power_reduction_recovery_schedule", defaultValue: "Power Reduction & Recovery Schedule") }
            static var powerRestoreTime: String { String(localized: "system.time.power_restore_time", defaultValue: "Power Restore Time") }
            static var powerSwitchTime: String { String(localized: "system.time.power_switch_time", defaultValue: "Power Switch Time") }
            static var rebootTime: String { String(localized: "system.time.reboot_time", defaultValue: "Reboot Time") }
            static var repeatInterval: String { String(localized: "system.time.repeat_interval", defaultValue: "Repeat Interval") }
            static var repeaterSwitch: String { String(localized: "system.time.repeater_switch", defaultValue: "Repeater Switch") }
            static var restorePower: String { String(localized: "system.time.restore_power", defaultValue: "Restore Power") }
            static var routerCurrentTime: String { String(localized: "system.time.router_current_time", defaultValue: "Router Current Time") }
            static var routerTimeZoneInfoNot: String { String(localized: "system.time.router_time_zone_info_not", defaultValue: "Router time zone info not yet available.") }
            static func sCannotBeTheSame<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "system.time.s_cannot_be_the_same", defaultValue: "\(p0)'s \(p1) cannot be the same.")
            }
            static var saveLedSchedule: String { String(localized: "system.time.save_led_schedule", defaultValue: "Save LED Schedule") }
            static var saveScheduledReboot: String { String(localized: "system.time.save_scheduled_reboot", defaultValue: "Save Scheduled Reboot") }
            static var saveWifiSchedule: String { String(localized: "system.time.save_wifi_schedule", defaultValue: "Save Wi-Fi Schedule") }
            static var scheduledRebootSaved: String { String(localized: "system.time.scheduled_reboot_saved", defaultValue: "Scheduled reboot saved") }
            static var selectAtLeastOneDay: String { String(localized: "system.time.select_at_least_one_day", defaultValue: "Select at least one day") }
            static var selectValidTimeZone: String { String(localized: "system.time.select_valid_time_zone", defaultValue: "Please select a valid time zone.") }
            static var startEndTimesCannotSame: String { String(localized: "system.time.start_end_times_cannot_same", defaultValue: "Start and end times cannot be the same") }
            static var startTime: String { String(localized: "system.time.start_time", defaultValue: "Start Time") }
            static var syncWithThisMac: String { String(localized: "system.time.sync_with_this_mac", defaultValue: "Sync with This Mac") }
            static var syncedLocalTimeTimeZone: String { String(localized: "system.time.synced_local_time_time_zone", defaultValue: "Synced local time and time zone settings") }
            static var targetPower: String { String(localized: "system.time.target_power", defaultValue: "Target Power") }
            static var targetTimeZone: String { String(localized: "system.time.target_time_zone", defaultValue: "Target Time Zone") }
            static var timeOffTimeCannotSame: String { String(localized: "system.time.time_off_time_cannot_same", defaultValue: "On time and off time cannot be the same") }
            static var timeZoneNameZonename: String { String(localized: "system.time.time_zone_name_zonename", defaultValue: "Time Zone Name (zonename)") }
            static var timeZoneSettings: String { String(localized: "system.time.time_zone_settings", defaultValue: "Time Zone Settings") }
            static var timeZoneSettingsSaved: String { String(localized: "system.time.time_zone_settings_saved", defaultValue: "Time zone settings saved") }
            static var toggleSwitchFunctionUpdated: String { String(localized: "system.time.toggle_switch_function_updated", defaultValue: "Toggle switch function updated") }
            static var torServiceSwitch: String { String(localized: "system.time.tor_service_switch", defaultValue: "Tor Service Switch") }
            static var tryAnotherCityRegionName: String { String(localized: "system.time.try_another_city_region_name", defaultValue: "Try another city or region name.") }
            static func tunnel<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.time.tunnel", defaultValue: "Tunnel \(p0)")
            }
            static var turnOffTime: String { String(localized: "system.time.turn_off_time", defaultValue: "Turn-Off Time") }
            static var utcOffset: String { String(localized: "system.time.utc_offset", defaultValue: "UTC Offset") }
            static var vpnClientSwitch: String { String(localized: "system.time.vpn_client_switch", defaultValue: "VPN Client Switch") }
            static var whenLedSchedulingEnabledStart: String { String(localized: "system.time.when_led_scheduling_enabled_start", defaultValue: "When LED scheduling is enabled, the start and end times cannot be the same.") }
            static var wifiSchedule: String { String(localized: "system.time.wifi_schedule", defaultValue: "Wi-Fi Schedule") }
            static var wifiScheduleSaved: String { String(localized: "system.time.wifi_schedule_saved", defaultValue: "Wi-Fi schedule saved") }
            static var wifiSwitch: String { String(localized: "system.time.wifi_switch", defaultValue: "Wi-Fi Switch") }
        }

        enum Upgrade {
            static var autoCheckFirmwareUpdates: String { String(localized: "system.upgrade.auto_check_firmware_updates", defaultValue: "Auto-Check Firmware Updates") }
            static var autoUpdateCheck: String { String(localized: "system.upgrade.auto_update_check", defaultValue: "Auto Update Check") }
            static var automaticFirmwareUpdateCheckTurned: String { String(localized: "system.upgrade.automatic_firmware_update_check_turned", defaultValue: "Automatic firmware update check turned off") }
            static var automaticFirmwareUpdateCheckTurnedOn: String { String(localized: "system.upgrade.automatic_firmware_update_check_turned_on", defaultValue: "Automatic firmware update check turned on") }
            static var cancelDownload: String { String(localized: "system.upgrade.cancel_download", defaultValue: "Cancel Download") }
            static var checkDownloadLatestFirmwareGl: String { String(localized: "system.upgrade.check_download_latest_firmware_gl", defaultValue: "Check for and download the latest firmware from GL.iNet official servers") }
            static var checkForUpdates: String { String(localized: "system.upgrade.check_for_updates", defaultValue: "Check for Updates") }
            static var checkSignatureUpdates: String { String(localized: "system.upgrade.check_signature_updates", defaultValue: "Check Signature Updates") }
            static var chooseFirmwareFile: String { String(localized: "system.upgrade.choose_firmware_file", defaultValue: "Choose Firmware File...") }
            static var currentFirmwareUpDate: String { String(localized: "system.upgrade.current_firmware_up_date", defaultValue: "Current firmware is up to date") }
            static var currentFirmwareVersion: String { String(localized: "system.upgrade.current_firmware_version", defaultValue: "Current Firmware Version") }
            static var deepPacketInspectionSignatureDatabase: String { String(localized: "system.upgrade.deep_packet_inspection_signature_database", defaultValue: "Deep packet inspection signature database used for traffic identification, content protection, and QoS") }
            static var doNotPowerOffWhile: String { String(localized: "system.upgrade.do_not_power_off_while", defaultValue: "Do not power off while flashing firmware. The router will reboot automatically after installation.") }
            static var downloadUpgrade: String { String(localized: "system.upgrade.download_upgrade", defaultValue: "Download & Upgrade") }
            static var dpiSignatureDatabaseAlreadyUp: String { String(localized: "system.upgrade.dpi_signature_database_already_up", defaultValue: "DPI signature database is already up to date") }
            static var dpiSignatureDatabaseUpDate: String { String(localized: "system.upgrade.dpi_signature_database_up_date", defaultValue: "DPI signature database is up to date") }
            static var dpiSignatureDatabaseUpdated: String { String(localized: "system.upgrade.dpi_signature_database_updated", defaultValue: "DPI signature database updated") }
            static var dpiSignatureDatabaseVersionNot: String { String(localized: "system.upgrade.dpi_signature_database_version_not", defaultValue: "DPI signature database version not yet available.") }
            static var dpiSignatureUpdate: String { String(localized: "system.upgrade.dpi_signature_update", defaultValue: "DPI Signature Update") }
            static func dpiSignatureUpdateFailedCode<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.upgrade.dpi_signature_update_failed_code", defaultValue: "DPI signature update failed (code \(p0))")
            }
            static func failedCheckDpiSignatureDatabase<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.upgrade.failed_check_dpi_signature_database", defaultValue: "Failed to check DPI signature database updates: \(p0)")
            }
            static func failedCheckOnlineUpgradeProgress<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.upgrade.failed_check_online_upgrade_progress", defaultValue: "Failed to check online upgrade progress: \(p0)")
            }
            static func failedLoadFirmwareUpgradeSettings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.upgrade.failed_load_firmware_upgrade_settings", defaultValue: "Failed to load firmware upgrade settings: \(p0)")
            }
            static func failedReadLocalFirmwareFile<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.upgrade.failed_read_local_firmware_file", defaultValue: "Failed to read local firmware file: \(p0)")
            }
            static func failedResetFactoryDefaults<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.upgrade.failed_reset_factory_defaults", defaultValue: "Failed to reset to factory defaults: \(p0)")
            }
            static func failedSaveAutoUpdateSettings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.upgrade.failed_save_auto_update_settings", defaultValue: "Failed to save auto-update settings: \(p0)")
            }
            static func failedToCancelOnlineUpgrade<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.upgrade.failed_to_cancel_online_upgrade", defaultValue: "Failed to cancel online upgrade: \(p0)")
            }
            static func failedToCheckOnlineFirmware<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.upgrade.failed_to_check_online_firmware", defaultValue: "Failed to check online firmware: \(p0)")
            }
            static func failedToRebootRouter<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.upgrade.failed_to_reboot_router", defaultValue: "Failed to reboot router: \(p0)")
            }
            static func failedToSelectFirmwareFile<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.upgrade.failed_to_select_firmware_file", defaultValue: "Failed to select firmware file: \(p0)")
            }
            static func failedToStartLocalUpgrade<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.upgrade.failed_to_start_local_upgrade", defaultValue: "Failed to start local upgrade: \(p0)")
            }
            static func failedToStartOnlineUpgrade<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.upgrade.failed_to_start_online_upgrade", defaultValue: "Failed to start online upgrade: \(p0)")
            }
            static func failedUpdateDpiSignatureDatabase<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.upgrade.failed_update_dpi_signature_database", defaultValue: "Failed to update DPI signature database: \(p0)")
            }
            static var firmwareFileEmptySelectAnother: String { String(localized: "system.upgrade.firmware_file_empty_select_another", defaultValue: "Firmware file is empty. Please select another file.") }
            static var firmwareType: String { String(localized: "system.upgrade.firmware_type", defaultValue: "Firmware Type") }
            static func firmwareVerificationFailed<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.upgrade.firmware_verification_failed", defaultValue: "Firmware verification failed: \(p0)")
            }
            static var firmwareVerificationFailedInstallationNot: String { String(localized: "system.upgrade.firmware_verification_failed_installation_not", defaultValue: "Firmware verification failed; installation is not allowed.") }
            static func firmwareVerified<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.upgrade.firmware_verified", defaultValue: "Firmware verified: \(p0)")
            }
            static var flashLocalFirmware: String { String(localized: "system.upgrade.flash_local_firmware", defaultValue: "Flash Local Firmware?") }
            static var flashingFirmwareWaitingRouterCome: String { String(localized: "system.upgrade.flashing_firmware_waiting_router_come", defaultValue: "Flashing firmware, waiting for router to come back online...") }
            static var flashingLocalFirmwareRouterWill: String { String(localized: "system.upgrade.flashing_local_firmware_router_will", defaultValue: "Flashing local firmware; the router will reboot shortly...") }
            static var installLocalFirmware: String { String(localized: "system.upgrade.install_local_firmware", defaultValue: "Install Local Firmware") }
            static var insufficientAvailableMemoryDeviceReboot: String { String(localized: "system.upgrade.insufficient_available_memory_device_reboot", defaultValue: "Insufficient available memory on the device. Reboot the router before performing an online upgrade.") }
            static var insufficientRouterMemoryRebootDevice: String { String(localized: "system.upgrade.insufficient_router_memory_reboot_device", defaultValue: "Insufficient router memory. Please reboot the device and try again.") }
            static var keepCurrentSettings: String { String(localized: "system.upgrade.keep_current_settings", defaultValue: "Keep Current Settings") }
            static var keepInstalledOpkgPackages: String { String(localized: "system.upgrade.keep_installed_opkg_packages", defaultValue: "Keep Installed opkg Packages") }
            static var keepInstalledPackages: String { String(localized: "system.upgrade.keep_installed_packages", defaultValue: "Keep Installed Packages") }
            static var loadingFirmwareUpgradeInfo: String { String(localized: "system.upgrade.loading_firmware_upgrade_info", defaultValue: "Loading firmware upgrade info...") }
            static var localFirmwareUpgrade: String { String(localized: "system.upgrade.local_firmware_upgrade", defaultValue: "Local Firmware Upgrade") }
            static func newDpiSignatureDatabaseAvailable<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.upgrade.new_dpi_signature_database_available", defaultValue: "New DPI signature database available: \(p0)")
            }
            static func newFirmwareAvailable<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.upgrade.new_firmware_available", defaultValue: "New firmware available: \(p0)")
            }
            static var newVersionAvailable: String { String(localized: "system.upgrade.new_version_available", defaultValue: "New Version Available") }
            static var onlineFirmwareDownloadVerificationComplete: String { String(localized: "system.upgrade.online_firmware_download_verification_complete", defaultValue: "Online firmware download and verification complete. The router will now install and reboot.") }
            static var onlineFirmwareUpgrade: String { String(localized: "system.upgrade.online_firmware_upgrade", defaultValue: "Online Firmware Upgrade") }
            static var onlineUpgradeCancelled: String { String(localized: "system.upgrade.online_upgrade_cancelled", defaultValue: "Online upgrade cancelled.") }
            static var onlineUpgradeWillDownloadVerify: String { String(localized: "system.upgrade.online_upgrade_will_download_verify", defaultValue: "Online upgrade will download, verify, flash the new firmware, and reboot automatically. Ensure stable power.") }
            static var otaClientVersion: String { String(localized: "system.upgrade.ota_client_version", defaultValue: "OTA Client Version") }
            static var performOnlineFirmwareUpgrade: String { String(localized: "system.upgrade.perform_online_firmware_upgrade", defaultValue: "Perform Online Firmware Upgrade?") }
            static var periodicallyCheckGlInetServers: String { String(localized: "system.upgrade.periodically_check_gl_inet_servers", defaultValue: "Periodically check GL.iNet servers for firmware updates") }
            static var rebootingRouter: String { String(localized: "system.upgrade.rebooting_router", defaultValue: "Rebooting router...") }
            static var releaseType: String { String(localized: "system.upgrade.release_type", defaultValue: "Release Type") }
            static var resettingRouterFactoryDefaultsRebooting: String { String(localized: "system.upgrade.resetting_router_factory_defaults_rebooting", defaultValue: "Resetting router to factory defaults and rebooting. Waiting for response...") }
            static var routerRebootedBackOnline: String { String(localized: "system.upgrade.router_rebooted_back_online", defaultValue: "Router rebooted and is back online") }
            static var routerRebootingWaitingResponse: String { String(localized: "system.upgrade.router_rebooting_waiting_response", defaultValue: "Router is rebooting. Waiting for response...") }
            static var routerRespondingAgainSignAgain: String { String(localized: "system.upgrade.router_responding_again_sign_again", defaultValue: "Router is responding again. Please sign in again to view the latest status.") }
            static var selectLocalImgBinTar: String { String(localized: "system.upgrade.select_local_img_bin_tar", defaultValue: "Select a local .img / .bin / .tar firmware image to upload and verify") }
            static var signatureDatabaseUpDate: String { String(localized: "system.upgrade.signature_database_up_date", defaultValue: "Signature database is up to date") }
            static var startOnlineUpgrade: String { String(localized: "system.upgrade.start_online_upgrade", defaultValue: "Start Online Upgrade") }
            static var startUpgradeReboot: String { String(localized: "system.upgrade.start_upgrade_reboot", defaultValue: "Start Upgrade & Reboot") }
            static var startingUpgrade: String { String(localized: "system.upgrade.starting_upgrade", defaultValue: "Starting upgrade...") }
            static var timedOutWaitingRouterRespond: String { String(localized: "system.upgrade.timed_out_waiting_router_respond", defaultValue: "Timed out waiting for the router to respond. Verify the device is online and reconnect manually.") }
            static func timedOutWaitingRouterRespondProbedTimes<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.upgrade.timed_out_waiting_router_respond_probed_times", defaultValue: "Timed out waiting for the router to respond (probed \(p0) times). Please check power or network and reconnect manually.")
            }
            static var updateSignaturesNow: String { String(localized: "system.upgrade.update_signatures_now", defaultValue: "Update Signatures Now") }
            static func updateTo<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "system.upgrade.update_to", defaultValue: "Update to \(p0)")
            }
            static var updating: String { String(localized: "system.upgrade.updating", defaultValue: "Updating...") }
            static var uploadingFirmwareToRouter: String { String(localized: "system.upgrade.uploading_firmware_to_router", defaultValue: "Uploading firmware to router...") }
            static var verifyingFirmwareIntegrityPlatform: String { String(localized: "system.upgrade.verifying_firmware_integrity_platform", defaultValue: "Verifying firmware integrity and platform compatibility...") }
        }
    }
}
