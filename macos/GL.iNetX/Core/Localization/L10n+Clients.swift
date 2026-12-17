import Foundation

extension L10n {
    enum Clients {
        static func accessControlListLimitReached<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.access_control_list_limit_reached", defaultValue: "Access control list limit reached (\(p0)).")
        }
        static var accessRestricted: String { String(localized: "clients.access_restricted", defaultValue: "Access Restricted") }
        static var activateBaseDpiService: String { String(localized: "clients.activate_base_dpi_service", defaultValue: "Activate Base DPI Service") }
        static var activatingUpTo60s: String { String(localized: "clients.activating_up_to_60s", defaultValue: "Activating (up to 60s)...") }
        static var addBinding: String { String(localized: "clients.add_binding", defaultValue: "Add Binding") }
        static var addStaticIpBinding: String { String(localized: "clients.add_static_ip_binding", defaultValue: "Add Static IP Binding") }
        static var addedAppContentFilterBlocklist: String { String(localized: "clients.added_app_content_filter_blocklist", defaultValue: "Added app to content filter blocklist") }
        static func addedDeviceTo<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.added_device_to", defaultValue: "Added device to \(p0)")
        }
        static func addedParentalControlGroup<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.added_parental_control_group", defaultValue: "Added Parental Control group \"\(p0)\"")
        }
        static func addedStaticIpBinding<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.added_static_ip_binding", defaultValue: "Added static IP binding (\(p0))")
        }
        static var allowedRange01073: String { String(localized: "clients.allowed_range_0_1_073", defaultValue: "Allowed range: 0–1,073,741,824 KB/s (1 MB/s = 1024 KB/s).") }
        static var allowlistBypass: String { String(localized: "clients.allowlist_bypass", defaultValue: "Allowlist Bypass") }
        static var applyVpnPolicy: String { String(localized: "clients.apply_vpn_policy", defaultValue: "Apply VPN Policy") }
        static var ascending: String { String(localized: "clients.ascending", defaultValue: "Ascending") }
        static var autoCleanOfflineDevices: String { String(localized: "clients.auto_clean_offline_devices", defaultValue: "Auto-Clean Offline Devices") }
        static var autoCleanupOfOfflineDevicesTurnedOn: String { String(localized: "clients.auto_cleanup_of_offline_devices_turned_on", defaultValue: "Auto-cleanup of offline devices turned on") }
        static var autoCleanupOfflineDevicesTurned: String { String(localized: "clients.auto_cleanup_offline_devices_turned", defaultValue: "Auto-cleanup of offline devices turned off") }
        static var autoRefreshEvery5s: String { String(localized: "clients.auto_refresh_every_5s", defaultValue: "Auto-refresh every 5s") }
        static var bindIp: String { String(localized: "clients.bind_ip", defaultValue: "Bind IP") }
        static var block: String { String(localized: "clients.block", defaultValue: "Block") }
        static var blockClient: String { String(localized: "clients.block_client", defaultValue: "Block client?") }
        static func blockFormatted<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.block_formatted", defaultValue: "Block \"\(p0)\"")
        }
        static var blocked: String { String(localized: "clients.blocked", defaultValue: "Blocked") }
        static var bound: String { String(localized: "clients.bound", defaultValue: "Bound") }
        static var camera: String { String(localized: "clients.camera", defaultValue: "Camera") }
        static var cannotBlockAccessCurrentManagement: String { String(localized: "clients.cannot_block_access_current_management", defaultValue: "Cannot block access for the current management device.") }
        static func cannotSetSpeedLimitDisable<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.cannot_set_speed_limit_disable", defaultValue: "Cannot set speed limit: \(p0). Disable the conflicting feature in its network settings first.")
        }
        static var clearAllOfflineDeviceRecords: String { String(localized: "clients.clear_all_offline_device_records", defaultValue: "Clear all offline device records?") }
        static var clearAllOfflineDevices: String { String(localized: "clients.clear_all_offline_devices", defaultValue: "Clear All Offline Devices") }
        static var clearOfflineDevices: String { String(localized: "clients.clear_offline_devices", defaultValue: "Clear Offline Devices") }
        static var clearedAllOfflineDevices: String { String(localized: "clients.cleared_all_offline_devices", defaultValue: "Cleared all offline devices") }
        static var clientOverviewGlobalControls: String { String(localized: "clients.client_overview_global_controls", defaultValue: "Client Overview & Global Controls") }
        static var clientTrafficStatisticsReset: String { String(localized: "clients.client_traffic_statistics_reset", defaultValue: "Client traffic statistics reset") }
        static func conflictingFeaturesEnabledPerDevice<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.conflicting_features_enabled_per_device", defaultValue: "Conflicting features are enabled: \(p0). Per-device QoS rate limits will be bypassed while hardware acceleration or SQM is active.")
        }
        static var connectionTime: String { String(localized: "clients.connection_time", defaultValue: "Connection Time") }
        static var controlMode: String { String(localized: "clients.control_mode", defaultValue: "Control Mode") }
        static func copiedIp<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.copied_ip", defaultValue: "Copied IP: \(p0)")
        }
        static func copiedMac<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.copied_mac", defaultValue: "Copied MAC: \(p0)")
        }
        static var createTunnelRuleTypeMac: String { String(localized: "clients.create_tunnel_rule_type_mac", defaultValue: "Create a tunnel rule of type \"By MAC Address\" or \"Exclude MAC Address\" in VPN Policy Routing.") }
        static var customVlan: String { String(localized: "clients.custom_vlan", defaultValue: "Custom VLAN") }
        static var daily: String { String(localized: "clients.daily", defaultValue: "Daily") }
        static var defaultDevice: String { String(localized: "clients.default_device", defaultValue: "Default Device") }
        static var deleteOfflineDeviceRecords: String { String(localized: "clients.delete_offline_device_records", defaultValue: "Delete offline device records?") }
        static var deleteOfflineRecord: String { String(localized: "clients.delete_offline_record", defaultValue: "Delete Offline Record") }
        static var descending: String { String(localized: "clients.descending", defaultValue: "Descending") }
        static var desktop: String { String(localized: "clients.desktop", defaultValue: "Desktop") }
        static var deviceAliasLeaveBlankDefault: String { String(localized: "clients.device_alias_leave_blank_default", defaultValue: "Device Alias (leave blank for default)") }
        static var deviceIcon: String { String(localized: "clients.device_icon", defaultValue: "Device Icon") }
        static var deviceInfoUpdated: String { String(localized: "clients.device_info_updated", defaultValue: "Device info updated") }
        static var deviceName: String { String(localized: "clients.device_name", defaultValue: "Device Name") }
        static var deviceNameOptional: String { String(localized: "clients.device_name_optional", defaultValue: "Device Name (Optional)") }
        static var deviceSpeedLimit: String { String(localized: "clients.device_speed_limit", defaultValue: "Device Speed Limit") }
        static var deviceSpeedLimitApplied: String { String(localized: "clients.device_speed_limit_applied", defaultValue: "Device speed limit applied") }
        static func deviceSpeedLimitFormatted<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.device_speed_limit_formatted", defaultValue: "Device Speed Limit — \(p0)")
        }
        static var deviceSpeedLimitRemoved: String { String(localized: "clients.device_speed_limit_removed", defaultValue: "Device speed limit removed") }
        static var deviceSpeedLimitRemovedV2: String { String(localized: "clients.device_speed_limit_removed_v2", defaultValue: "Device speed limit removed") }
        static var deviceVpnTunnelPolicyUpdated: String { String(localized: "clients.device_vpn_tunnel_policy_updated", defaultValue: "Device VPN tunnel policy updated") }
        static var disableNetworkAccelerationNetnatBefore: String { String(localized: "clients.disable_network_acceleration_netnat_before", defaultValue: "Disable Network Acceleration (NetNat) before enabling Parental Controls.") }
        static func download<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.download", defaultValue: "Download \(p0)")
        }
        static var downloadLimitKbS0: String { String(localized: "clients.download_limit_kb_s_0", defaultValue: "Download Limit (KB/s, 0 or blank for unlimited)") }
        static var downloadSpeed: String { String(localized: "clients.download_speed", defaultValue: "Download Speed") }
        static func dpiEngineEnabled<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.dpi_engine_enabled", defaultValue: "DPI engine enabled (\(p0))")
        }
        static var dpiQosPriority: String { String(localized: "clients.dpi_qos_priority", defaultValue: "DPI QoS Priority") }
        static func eachGroupMustSelectDevices<T0: CustomStringConvertible, T1: CustomStringConvertible, T2: CustomStringConvertible>(_ arg0: T0, _ arg1: T1, _ arg2: T2) -> String {
            let p0 = String(describing: arg0)
            let p1 = String(describing: arg1)
            let p2 = String(describing: arg2)
            return String(localized: "clients.each_group_must_select_devices", defaultValue: "Each group must select \(p0) to \(p1) devices (currently \(p2)).")
        }
        static var editDeviceInfo: String { String(localized: "clients.edit_device_info", defaultValue: "Edit Device Info") }
        static var editStaticBinding: String { String(localized: "clients.edit_static_binding", defaultValue: "Edit Static Binding") }
        static var editStaticIpBinding: String { String(localized: "clients.edit_static_ip_binding", defaultValue: "Edit Static IP Binding") }
        static var enableMasterContentFilteringSwitch: String { String(localized: "clients.enable_master_content_filtering_switch", defaultValue: "Please enable the master Content Filtering switch first.") }
        static func enterMacAddressesSeparatedNewlines<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
            let p0 = String(describing: arg0)
            let p1 = String(describing: arg1)
            return String(localized: "clients.enter_mac_addresses_separated_newlines", defaultValue: "Enter MAC addresses separated by newlines, commas, or spaces (max \(p0), parsed \(p1))")
        }
        static var ethernet: String { String(localized: "clients.ethernet", defaultValue: "Ethernet") }
        static func failedAddParentalControlGroup<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.failed_add_parental_control_group", defaultValue: "Failed to add parental control group: \(p0)")
        }
        static func failedLoadAppTrafficDetails<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.failed_load_app_traffic_details", defaultValue: "Failed to load app traffic details: \(p0)")
        }
        static func failedSaveAccessControlList<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.failed_save_access_control_list", defaultValue: "Failed to save access control list: \(p0)")
        }
        static func failedSaveContentFilteringSettings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.failed_save_content_filtering_settings", defaultValue: "Failed to save content filtering settings: \(p0)")
        }
        static func failedSaveTrafficStatisticsSettings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.failed_save_traffic_statistics_settings", defaultValue: "Failed to save traffic statistics settings: \(p0)")
        }
        static func failedToClearOfflineDevices<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.failed_to_clear_offline_devices", defaultValue: "Failed to clear offline devices: \(p0)")
        }
        static func failedToClearStatistics<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.failed_to_clear_statistics", defaultValue: "Failed to clear statistics: \(p0)")
        }
        static func failedToConfigureAutoCleanup<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.failed_to_configure_auto_cleanup", defaultValue: "Failed to configure auto-cleanup: \(p0)")
        }
        static func failedToRefreshContentFiltering<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.failed_to_refresh_content_filtering", defaultValue: "Failed to refresh content filtering: \(p0)")
        }
        static func failedToRefreshParentalControls<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.failed_to_refresh_parental_controls", defaultValue: "Failed to refresh Parental Controls: \(p0)")
        }
        static func failedToRemoveOfflineDevice<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.failed_to_remove_offline_device", defaultValue: "Failed to remove offline device: \(p0)")
        }
        static func failedToRemoveSpeedLimit<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.failed_to_remove_speed_limit", defaultValue: "Failed to remove speed limit: \(p0)")
        }
        static func failedToResetTrafficCounters<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.failed_to_reset_traffic_counters", defaultValue: "Failed to reset traffic counters: \(p0)")
        }
        static func failedToSetSpeedLimit<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.failed_to_set_speed_limit", defaultValue: "Failed to set speed limit: \(p0)")
        }
        static func failedToToggleGroupStatus<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.failed_to_toggle_group_status", defaultValue: "Failed to toggle group status: \(p0)")
        }
        static func failedToUpdateAccessControl<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.failed_to_update_access_control", defaultValue: "Failed to update access control: \(p0)")
        }
        static func failedToUpdateDeviceInfo<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.failed_to_update_device_info", defaultValue: "Failed to update device info: \(p0)")
        }
        static func failedToUpdateVpnPolicy<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.failed_to_update_vpn_policy", defaultValue: "Failed to update VPN policy: \(p0)")
        }
        static func failedUpdateAppBlockingStatus<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.failed_update_app_blocking_status", defaultValue: "Failed to update app blocking status: \(p0)")
        }
        static func failedUpdateParentalControlToggle<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.failed_update_parental_control_toggle", defaultValue: "Failed to update parental control toggle: \(p0)")
        }
        static func fileImportFailed<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.file_import_failed", defaultValue: "File import failed: \(p0)")
        }
        static var formatList: String { String(localized: "clients.format_list", defaultValue: "Format List") }
        static var gameConsole: String { String(localized: "clients.game_console", defaultValue: "Game Console") }
        static var gatewayRouter: String { String(localized: "clients.gateway_router", defaultValue: "Gateway / Router") }
        static var goToNetworkAcceleration: String { String(localized: "clients.go_to_network_acceleration", defaultValue: "Go to Network Acceleration") }
        static var groupRulesDisabled: String { String(localized: "clients.group_rules_disabled", defaultValue: "Group rules disabled") }
        static var groupRulesEnabled: String { String(localized: "clients.group_rules_enabled", defaultValue: "Group rules enabled") }
        static var guestVlan: String { String(localized: "clients.guest_vlan", defaultValue: "Guest VLAN") }
        static var hardwareAccelerationNetnatEnabled: String { String(localized: "clients.hardware_acceleration_netnat_enabled", defaultValue: "Hardware Acceleration (NetNat) Enabled") }
        static var iUnderstandActivatingDpiSyncs: String { String(localized: "clients.i_understand_activating_dpi_syncs", defaultValue: "I understand activating DPI syncs the cloud app signature database and agree to enable it") }
        static var importTxtCsv: String { String(localized: "clients.import_txt_csv", defaultValue: "Import TXT/CSV") }
        static func importedValidMacAddressesIgnored<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
            let p0 = String(describing: arg0)
            let p1 = String(describing: arg1)
            return String(localized: "clients.imported_valid_mac_addresses_ignored", defaultValue: "Imported \(p0) valid MAC addresses, ignored \(p1) invalid entries.")
        }
        static func invalidMacAddressesFound<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.invalid_mac_addresses_found", defaultValue: "Invalid MAC addresses found: \(p0)")
        }
        static var laptop: String { String(localized: "clients.laptop", defaultValue: "Laptop") }
        static func loadMoreOfflineDevicesRemaining<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.load_more_offline_devices_remaining", defaultValue: "Load More Offline Devices (\(p0) remaining)")
        }
        static func macAccessList<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
            let p0 = String(describing: arg0)
            let p1 = String(describing: arg1)
            return String(localized: "clients.mac_access_list", defaultValue: "MAC Access List: \(p0) (\(p1))")
        }
        static func matchModeEgress<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
            let p0 = String(describing: arg0)
            let p1 = String(describing: arg1)
            return String(localized: "clients.match_mode_egress", defaultValue: "Match Mode: \(p0) · Egress: \(p1)")
        }
        static var mloGuestWifi: String { String(localized: "clients.mlo_guest_wifi", defaultValue: "MLO Guest Wi-Fi") }
        static var n2g4GuestWifi: String { String(localized: "clients.n_2g4_guest_wifi", defaultValue: "2.4 GHz Guest Wi-Fi") }
        static var n5gGuestWifi: String { String(localized: "clients.n_5g_guest_wifi", defaultValue: "5 GHz Guest Wi-Fi") }
        static var n6gGuestWifi: String { String(localized: "clients.n_6g_guest_wifi", defaultValue: "6 GHz Guest Wi-Fi") }
        static var nasStorage: String { String(localized: "clients.nas_storage", defaultValue: "NAS Storage") }
        static var network: String { String(localized: "clients.network", defaultValue: "Network") }
        static var networkAccelerationNetnat: String { String(localized: "clients.network_acceleration_netnat", defaultValue: "Network Acceleration (NetNat)") }
        static var networkAccelerationNetnatConflict: String { String(localized: "clients.network_acceleration_netnat_conflict", defaultValue: "Network Acceleration (NetNat) Conflict") }
        static var noConnectedDevices: String { String(localized: "clients.no_connected_devices", defaultValue: "No connected devices") }
        static var noDeviceBasedVpnPolicies: String { String(localized: "clients.no_device_based_vpn_policies", defaultValue: "No device-based VPN policies") }
        static var noInternetDetected: String { String(localized: "clients.no_internet_detected", defaultValue: "No Internet Detected") }
        static var noMatchingAppsFound: String { String(localized: "clients.no_matching_apps_found", defaultValue: "No matching apps found") }
        static var noMatchingOfflineDevices: String { String(localized: "clients.no_matching_offline_devices", defaultValue: "No matching offline devices") }
        static var noMatchingOnlineDevices: String { String(localized: "clients.no_matching_online_devices", defaultValue: "No matching online devices") }
        static var noOfflineDeviceRecords: String { String(localized: "clients.no_offline_device_records", defaultValue: "No offline device records") }
        static func noteNetworkAccelerationNetnatCurrently<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.note_network_acceleration_netnat_currently", defaultValue: "Note: Network Acceleration (NetNat) is currently enabled. Hardware offloading bypasses part of DPI inspection; disable it in \"\(p0)\" for complete statistics or filtering.")
        }
        static func numberMacAddressesCannotExceed<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.number_mac_addresses_cannot_exceed", defaultValue: "Number of MAC addresses cannot exceed \(p0).")
        }
        static var offlineDeviceRemoved: String { String(localized: "clients.offline_device_removed", defaultValue: "Offline device removed") }
        static func offlineDevices<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.offline_devices", defaultValue: "Offline Devices (\(p0))")
        }
        static var offlineOnly: String { String(localized: "clients.offline_only", defaultValue: "Offline Only") }
        static func onceBlockedDeviceWillImmediately<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
            let p0 = String(describing: arg0)
            let p1 = String(describing: arg1)
            return String(localized: "clients.once_blocked_device_will_immediately", defaultValue: "Once blocked, device \(p0) (\(p1)) will immediately lose access to the router network.")
        }
        static func onlineDevices<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.online_devices", defaultValue: "Online Devices (\(p0))")
        }
        static func onlineOffline<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
            let p0 = String(describing: arg0)
            let p1 = String(describing: arg1)
            return String(localized: "clients.online_offline", defaultValue: "\(p0) online · \(p1) offline")
        }
        static var onlineOnly: String { String(localized: "clients.online_only", defaultValue: "Online Only") }
        static var originalHostname: String { String(localized: "clients.original_hostname", defaultValue: "Original Hostname") }
        static var parentalControlGroupDeleted: String { String(localized: "clients.parental_control_group_deleted", defaultValue: "Parental Control group deleted") }
        static var parentalControlsEnabled: String { String(localized: "clients.parental_controls_enabled", defaultValue: "Parental Controls enabled") }
        static var parentalControlsTurnedOff: String { String(localized: "clients.parental_controls_turned_off", defaultValue: "Parental Controls turned off") }
        static var perDeviceSpeedLimitNot: String { String(localized: "clients.per_device_speed_limit_not", defaultValue: "Per-device speed limit is not supported in the current network mode") }
        static var perDeviceSpeedLimitNotSupportedCurrent: String { String(localized: "clients.per_device_speed_limit_not_supported_current", defaultValue: "Per-device speed limit is not supported in the current network mode.") }
        static var perDeviceSpeedLimitUnavailable: String { String(localized: "clients.per_device_speed_limit_unavailable", defaultValue: "Per-Device Speed Limit Unavailable") }
        static var phone: String { String(localized: "clients.phone", defaultValue: "Phone") }
        static var previouslyConnectedClientHistory: String { String(localized: "clients.previously_connected_client_history", defaultValue: "Previously connected client history") }
        static var printer: String { String(localized: "clients.printer", defaultValue: "Printer") }
        static var quickPresets: String { String(localized: "clients.quick_presets", defaultValue: "Quick Presets:") }
        static var rateLimited: String { String(localized: "clients.rate_limited", defaultValue: "Rate Limited") }
        static var realTimeSpeedRefreshesEvery: String { String(localized: "clients.real_time_speed_refreshes_every", defaultValue: "Real-time speed refreshes every 5s") }
        static func reliesRouterSDpiSignature<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.relies_router_s_dpi_signature", defaultValue: "\"\(p0)\" relies on the router's DPI signature database to identify apps and content")
        }
        static var removeDeviceSpeedLimit: String { String(localized: "clients.remove_device_speed_limit", defaultValue: "Remove device speed limit?") }
        static var removeSpeedLimit: String { String(localized: "clients.remove_speed_limit", defaultValue: "Remove Speed Limit") }
        static var removeStaticIpBinding: String { String(localized: "clients.remove_static_ip_binding", defaultValue: "Remove Static IP Binding?") }
        static var removedAppFromContentFilter: String { String(localized: "clients.removed_app_from_content_filter", defaultValue: "Removed app from content filter") }
        static func removedDeviceFrom<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.removed_device_from", defaultValue: "Removed device from \(p0)")
        }
        static func removesFromHistory<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
            let p0 = String(describing: arg0)
            let p1 = String(describing: arg1)
            return String(localized: "clients.removes_from_history", defaultValue: "Removes \(p0) (\(p1)) from history.")
        }
        static func removesStaticIpBindingRule<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
            let p0 = String(describing: arg0)
            let p1 = String(describing: arg1)
            return String(localized: "clients.removes_static_ip_binding_rule", defaultValue: "Removes the static IP binding rule for \"\(p0)\" (\(p1)).")
        }
        static var requiresDpiBaseServiceEnabled: String { String(localized: "clients.requires_dpi_base_service_enabled", defaultValue: "Requires DPI base service enabled") }
        static var reservedIpv4Address: String { String(localized: "clients.reserved_ipv4_address", defaultValue: "Reserved IPv4 Address") }
        static var resetCumulativeTrafficStatisticsAll: String { String(localized: "clients.reset_cumulative_traffic_statistics_all", defaultValue: "Reset cumulative traffic statistics for all clients?") }
        static var resetTraffic: String { String(localized: "clients.reset_traffic", defaultValue: "Reset Traffic") }
        static func restoresUnlimitedUploadDownloadSpeeds<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.restores_unlimited_upload_download_speeds", defaultValue: "Restores unlimited upload and download speeds for \"\(p0)\".")
        }
        static var routerMustConnectedInternetHave: String { String(localized: "clients.router_must_connected_internet_have", defaultValue: "The router must be connected to the Internet and have NTP time synced before enabling the DPI base service.") }
        static var saveList: String { String(localized: "clients.save_list", defaultValue: "Save List") }
        static func savedConfiguration<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.saved_configuration", defaultValue: "Saved \(p0) configuration")
        }
        static var savedContentFilterConfiguration: String { String(localized: "clients.saved_content_filter_configuration", defaultValue: "Saved content filter configuration") }
        static var searchApps: String { String(localized: "clients.search_apps", defaultValue: "Search apps...") }
        static var searchDeviceNameAliasMac: String { String(localized: "clients.search_device_name_alias_mac", defaultValue: "Search device name, alias, MAC, or IP address...") }
        static var showBitrateBps: String { String(localized: "clients.show_bitrate_bps", defaultValue: "Show Bitrate (bps)") }
        static var smartHome: String { String(localized: "clients.smart_home", defaultValue: "Smart Home") }
        static var smartSpeaker: String { String(localized: "clients.smart_speaker", defaultValue: "Smart Speaker") }
        static var smartwatch: String { String(localized: "clients.smartwatch", defaultValue: "Smartwatch") }
        static var sortBy: String { String(localized: "clients.sort_by", defaultValue: "Sort By") }
        static var sortOrder: String { String(localized: "clients.sort_order", defaultValue: "Sort Order") }
        static var speedLimitDisabled: String { String(localized: "clients.speed_limit_disabled", defaultValue: "Speed limit disabled") }
        static func speedLimitDownUp<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
            let p0 = String(describing: arg0)
            let p1 = String(describing: arg1)
            return String(localized: "clients.speed_limit_down_up", defaultValue: "Speed Limit: Down \(p0) · Up \(p1)")
        }
        static func speedLimitOutAllowedRange<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.speed_limit_out_allowed_range", defaultValue: "Speed limit out of allowed range (0–\(p0) KB/s).")
        }
        static func speedLimitUnavailableDueConflicting<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.speed_limit_unavailable_due_conflicting", defaultValue: "Speed limit unavailable due to conflicting feature: \(p0).")
        }
        static func staticIp<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.static_ip", defaultValue: "Static IP: \(p0)")
        }
        static var staticIpBinding: String { String(localized: "clients.static_ip_binding", defaultValue: "Static IP Binding") }
        static var staticIpBindingRemoved: String { String(localized: "clients.static_ip_binding_removed", defaultValue: "Static IP binding removed") }
        static var staticIpBindingUpdated: String { String(localized: "clients.static_ip_binding_updated", defaultValue: "Static IP binding updated") }
        static var subnet: String { String(localized: "clients.subnet", defaultValue: "Subnet") }
        static var switchLabel: String { String(localized: "clients.switch", defaultValue: "Switch") }
        static var tablet: String { String(localized: "clients.tablet", defaultValue: "Tablet") }
        static var thisDevice: String { String(localized: "clients.this_device", defaultValue: "This Device") }
        static func total<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
            let p0 = String(describing: arg0)
            let p1 = String(describing: arg1)
            return String(localized: "clients.total", defaultValue: "Total ↓ \(p0) · ↑ \(p1)")
        }
        static func totalTraffic<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
            let p0 = String(describing: arg0)
            let p1 = String(describing: arg1)
            return String(localized: "clients.total_traffic", defaultValue: "Total Traffic ↓ \(p0) · ↑ \(p1)")
        }
        static var trafficStatisticsCleared: String { String(localized: "clients.traffic_statistics_cleared", defaultValue: "Traffic statistics cleared") }
        static var trafficStatisticsSettingsApplied: String { String(localized: "clients.traffic_statistics_settings_applied", defaultValue: "Traffic statistics settings applied") }
        static var trafficStatisticsTurnedOff: String { String(localized: "clients.traffic_statistics_turned_off", defaultValue: "Traffic statistics turned off") }
        static var tv: String { String(localized: "clients.tv", defaultValue: "TV") }
        static var unableReadSelectedFile: String { String(localized: "clients.unable_read_selected_file", defaultValue: "Unable to read the selected file.") }
        static func unknownConnection<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.unknown_connection", defaultValue: "Unknown connection (\(p0))")
        }
        static var unknownDevice: String { String(localized: "clients.unknown_device", defaultValue: "Unknown Device") }
        static var unlimited: String { String(localized: "clients.unlimited", defaultValue: "Unlimited") }
        static var up32CharactersCannotContain: String { String(localized: "clients.up_32_characters_cannot_contain", defaultValue: "Up to 32 characters; cannot contain commas (,) or double quotes (\").") }
        static func updatedGroup<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.updated_group", defaultValue: "Updated group \"\(p0)\"")
        }
        static func upload<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.upload", defaultValue: "Upload \(p0)")
        }
        static var uploadLimitKbS0: String { String(localized: "clients.upload_limit_kb_s_0", defaultValue: "Upload Limit (KB/s, 0 or blank for unlimited)") }
        static var uploadSpeed: String { String(localized: "clients.upload_speed", defaultValue: "Upload Speed") }
        static func usbShare<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.usb_share", defaultValue: "USB Share \(p0)")
        }
        static func vpnPolicyAssignment<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.vpn_policy_assignment", defaultValue: "VPN Policy Assignment — \(p0)")
        }
        static var wanOnline: String { String(localized: "clients.wan_online", defaultValue: "WAN Online") }
        static func whitelistModeDeviceSMac<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.whitelist_mode_device_s_mac", defaultValue: "In whitelist mode, your device's MAC (\(p0)) is automatically included when saving.")
        }
        static func wiredOnline<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.wired_online", defaultValue: "Wired Online \(p0)")
        }
        static func wirelessOnline<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.wireless_online", defaultValue: "Wireless Online \(p0)")
        }
        static func youCanCreateUpParental<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "clients.you_can_create_up_parental", defaultValue: "You can create up to \(p0) parental control groups.")
        }

        enum Access {
            static var allowByMac: String { String(localized: "clients.access.allow_by_mac", defaultValue: "Allow by MAC") }
            static var allowlistModeListedDevicesOnly: String { String(localized: "clients.access.allowlist_mode_listed_devices_only", defaultValue: "Allowlist Mode (listed devices only)") }
            static var blacklistModeBlockListedDevices: String { String(localized: "clients.access.blacklist_mode_block_listed_devices", defaultValue: "Blacklist Mode (Block listed devices)") }
            static func boundIpDoesNotMatch<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "clients.access.bound_ip_does_not_match", defaultValue: "Bound IP (\(p0)) does not match the current LAN subnet.")
            }
            static var checkAddTunnelSExclusion: String { String(localized: "clients.access.check_add_tunnel_s_exclusion", defaultValue: "Check to add to this tunnel's exclusion list (traffic bypasses this VPN)") }
            static var checkAddTunnelSMac: String { String(localized: "clients.access.check_add_tunnel_s_mac", defaultValue: "Check to add to this tunnel's MAC list (traffic routes via this VPN)") }
            static var defaultPolicy: String { String(localized: "clients.access.default_policy", defaultValue: "Default Policy") }
            static var deviceHasNoIpv4Address: String { String(localized: "clients.access.device_has_no_ipv4_address", defaultValue: "Device has no IPv4 address; one-click binding is unavailable.") }
            static var deviceLacksDpiLicense5: String { String(localized: "clients.access.device_lacks_dpi_license_5", defaultValue: "This device lacks a DPI license (-5).") }
            static var dpiActivationTimedOutCheck: String { String(localized: "clients.access.dpi_activation_timed_out_check", defaultValue: "DPI activation timed out. Check the router's internet connection (-10).") }
            static var dpiCloudReturnedEmptyData: String { String(localized: "clients.access.dpi_cloud_returned_empty_data", defaultValue: "DPI cloud returned empty data. Check your internet connection and try again (-3).") }
            static func dpiServiceActivationRequestFailed<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "clients.access.dpi_service_activation_request_failed", defaultValue: "DPI service activation request failed (error code \(p0)).")
            }
            static var excludeMac: String { String(localized: "clients.access.exclude_mac", defaultValue: "Exclude MAC") }
            static func failedEnableDpiBaseService<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "clients.access.failed_enable_dpi_base_service", defaultValue: "Failed to enable DPI base service (status code \(p0)).")
            }
            static var failedParseDpiConfigurationData: String { String(localized: "clients.access.failed_parse_dpi_configuration_data", defaultValue: "Failed to parse DPI configuration data (-4).") }
            static var failedRetrieveDeviceDpiIdentifier: String { String(localized: "clients.access.failed_retrieve_device_dpi_identifier", defaultValue: "Failed to retrieve device DPI identifier (-9).") }
            static var failedRetrieveDpiProfile8: String { String(localized: "clients.access.failed_retrieve_dpi_profile_8", defaultValue: "Failed to retrieve DPI profile (-8).") }
            static var matchByInterface: String { String(localized: "clients.access.match_by_interface", defaultValue: "Match by Interface") }
            static var policyCurrentlyHasOnlyDevice: String { String(localized: "clients.access.policy_currently_has_only_device", defaultValue: "This policy currently has only this device; the sole MAC cannot be removed") }
            static var policyTypeDoesNotMatch: String { String(localized: "clients.access.policy_type_does_not_match", defaultValue: "Policy type does not match by MAC") }
            static var staticIpCannotSetRouter: String { String(localized: "clients.access.static_ip_cannot_set_router", defaultValue: "Static IP cannot be set to the router gateway/interface address (-23).") }
            static func staticIpDiffersCurrentIp<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "clients.access.static_ip_differs_current_ip", defaultValue: "Static IP (\(p0)) differs from the current IP and will take effect on next connection.")
            }
            static var staticIpOutsideAssignableSubnet: String { String(localized: "clients.access.static_ip_outside_assignable_subnet", defaultValue: "Static IP is outside the assignable subnet range (-22).") }
            static var staticIpOutsideTargetSubnet: String { String(localized: "clients.access.static_ip_outside_target_subnet", defaultValue: "Static IP is outside the target subnet or invalid parameter (-1).") }
            static var unableDetermineTargetSubnetDevice: String { String(localized: "clients.access.unable_determine_target_subnet_device", defaultValue: "Unable to determine the target subnet for this device (-21).") }
            static var vpnConnected: String { String(localized: "clients.access.vpn_connected", defaultValue: "VPN Connected") }
            static var vpnConnectionFailed: String { String(localized: "clients.access.vpn_connection_failed", defaultValue: "VPN Connection Failed") }
            static var vpnConnectionWarning: String { String(localized: "clients.access.vpn_connection_warning", defaultValue: "VPN Connection Warning") }
            static var vpnInactive: String { String(localized: "clients.access.vpn_inactive", defaultValue: "VPN Inactive") }
        }

        enum Flow {
            static var adultContent: String { String(localized: "clients.flow.adult_content", defaultValue: "Adult Content") }
            static var allAppTrafficDetails: String { String(localized: "clients.flow.all_app_traffic_details", defaultValue: "All App Traffic Details") }
            static var allClients: String { String(localized: "clients.flow.all_clients", defaultValue: "All Clients") }
            static var automaticallyRefreshesAppTrafficStats: String { String(localized: "clients.flow.automatically_refreshes_app_traffic_stats", defaultValue: "Automatically refreshes app traffic stats every 15 seconds when enabled") }
            static var blockThisApp: String { String(localized: "clients.flow.block_this_app", defaultValue: "Block This App") }
            static var blockedInContentFilter: String { String(localized: "clients.flow.blocked_in_content_filter", defaultValue: "Blocked in content filter") }
            static var clearAllHistoricalFlowStatistics: String { String(localized: "clients.flow.clear_all_historical_flow_statistics", defaultValue: "Clear all historical flow statistics?") }
            static var clearData: String { String(localized: "clients.flow.clear_data", defaultValue: "Clear Data") }
            static var clearStatistics: String { String(localized: "clients.flow.clear_statistics", defaultValue: "Clear Statistics") }
            static var clickAppViewDeviceTraffic: String { String(localized: "clients.flow.click_app_view_device_traffic", defaultValue: "Click an app to view device traffic breakdown or quickly block it") }
            static var customDays: String { String(localized: "clients.flow.custom_days", defaultValue: "Custom Days") }
            static func day<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "clients.flow.day", defaultValue: "Day \(p0)")
            }
            static func devicesLastActive<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "clients.flow.devices_last_active", defaultValue: "Devices: \(p0) · Last Active: \(p1)")
            }
            static var downloadTraffic: String { String(localized: "clients.flow.download_traffic", defaultValue: "Download Traffic") }
            static var education: String { String(localized: "clients.flow.education", defaultValue: "Education") }
            static var enableAnyway: String { String(localized: "clients.flow.enable_anyway", defaultValue: "Enable Anyway") }
            static var enableAppTrafficStatistics: String { String(localized: "clients.flow.enable_app_traffic_statistics", defaultValue: "Enable App Traffic Statistics") }
            static var failedRetrieveDeviceTrafficBreakdown: String { String(localized: "clients.flow.failed_retrieve_device_traffic_breakdown", defaultValue: "Failed to retrieve device traffic breakdown for this app.") }
            static var filterClients: String { String(localized: "clients.flow.filter_clients", defaultValue: "Filter Clients") }
            static var gambling: String { String(localized: "clients.flow.gambling", defaultValue: "Gambling") }
            static var last1Hour: String { String(localized: "clients.flow.last_1_hour", defaultValue: "Last 1 Hour") }
            static var last7Days: String { String(localized: "clients.flow.last_7_days", defaultValue: "Last 7 Days") }
            static var loadingAppDetails: String { String(localized: "clients.flow.loading_app_details", defaultValue: "Loading app details...") }
            static var malwarePhishing: String { String(localized: "clients.flow.malware_phishing", defaultValue: "Malware & Phishing") }
            static func netnatAccelerationCurrentlyEnabledSo<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "clients.flow.netnat_acceleration_currently_enabled_so", defaultValue: "NetNat acceleration is currently enabled, so some forwarded traffic may bypass the DPI engine. Disable it in \"\(p0)\" for complete app traffic statistics.")
            }
            static var networkAccelerationNetnatCurrentlyEnabled: String { String(localized: "clients.flow.network_acceleration_netnat_currently_enabled", defaultValue: "Network Acceleration (NetNat) is currently enabled, so some hardware-accelerated traffic may not be captured by DPI app traffic statistics. Apply anyway?") }
            static var noAppDetails: String { String(localized: "clients.flow.no_app_details", defaultValue: "No app details") }
            static func noAppRecordsMatching<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "clients.flow.no_app_records_matching", defaultValue: "No app records matching \"\(p0)\".")
            }
            static var noAppTrafficRecords: String { String(localized: "clients.flow.no_app_traffic_records", defaultValue: "No app traffic records") }
            static var noPerDeviceBreakdownAvailable: String { String(localized: "clients.flow.no_per_device_breakdown_available", defaultValue: "No per-device breakdown available.") }
            static var noTopAppTrafficData: String { String(localized: "clients.flow.no_top_app_traffic_data", defaultValue: "No top app traffic data.") }
            static var noteEnableMasterSwitchContent: String { String(localized: "clients.flow.note_enable_master_switch_content", defaultValue: "Note: Enable the master switch on the Content Filtering page before quick-blocking individual apps.") }
            static var onlineMeetings: String { String(localized: "clients.flow.online_meetings", defaultValue: "Online Meetings") }
            static var otherAppsSummary: String { String(localized: "clients.flow.other_apps_summary", defaultValue: "Other Apps Summary") }
            static var quickContentFilterBlock: String { String(localized: "clients.flow.quick_content_filter_block", defaultValue: "Quick Content Filter Block") }
            static var showsHistoricalEmptyDataWhen: String { String(localized: "clients.flow.shows_historical_empty_data_when", defaultValue: "Shows historical or empty data when traffic statistics are disabled") }
            static var sortByTotalTraffic: String { String(localized: "clients.flow.sort_by_total_traffic", defaultValue: "Sort by Total Traffic") }
            static var statisticsPeriod: String { String(localized: "clients.flow.statistics_period", defaultValue: "Statistics Period") }
            static var top10AppsByTraffic: String { String(localized: "clients.flow.top_10_apps_by_traffic", defaultValue: "Top 10 Apps by Traffic") }
            static func total<T0: CustomStringConvertible, T1: CustomStringConvertible, T2: CustomStringConvertible>(_ arg0: T0, _ arg1: T1, _ arg2: T2) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                let p2 = String(describing: arg2)
                return String(localized: "clients.flow.total", defaultValue: "Total \(p0) (↓\(p1) / ↑\(p2))")
            }
            static var totalTraffic: String { String(localized: "clients.flow.total_traffic", defaultValue: "Total Traffic") }
            static func trafficByDevice<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "clients.flow.traffic_by_device", defaultValue: "Traffic by Device (\(p0))")
            }
            static var trafficStatisticsSettings: String { String(localized: "clients.flow.traffic_statistics_settings", defaultValue: "Traffic Statistics Settings") }
            static var unblockApp: String { String(localized: "clients.flow.unblock_app", defaultValue: "Unblock App") }
            static var uploadTraffic: String { String(localized: "clients.flow.upload_traffic", defaultValue: "Upload Traffic") }
        }

        enum Parental {
            static var addMac: String { String(localized: "clients.parental.add_mac", defaultValue: "Add MAC") }
            static var addMacAddressManuallyE: String { String(localized: "clients.parental.add_mac_address_manually_e", defaultValue: "Add MAC Address Manually (e.g. AA:BB:CC:DD:EE:FF)") }
            static var bedtimeOfflineSchedule: String { String(localized: "clients.parental.bedtime_offline_schedule", defaultValue: "Bedtime / Offline Schedule") }
            static var clickNewGroupTopRight: String { String(localized: "clients.parental.click_new_group_top_right", defaultValue: "Click \"New Group\" in the top-right corner to configure device internet rules.") }
            static var contentCategoriesAppBlocking: String { String(localized: "clients.parental.content_categories_app_blocking", defaultValue: "Content Categories & App Blocking") }
            static func controlGroups<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "clients.parental.control_groups", defaultValue: "Control Groups (\(p0)/\(p1))")
            }
            static var createGroup: String { String(localized: "clients.parental.create_group", defaultValue: "Create Group") }
            static var deleteParentalControlGroup: String { String(localized: "clients.parental.delete_parental_control_group", defaultValue: "Delete Parental Control group?") }
            static func deviceMac<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "clients.parental.device_mac", defaultValue: "Device MAC: \(p0)\(p1)")
            }
            static func devicesBlockedCategoriesBlockedApps<T0: CustomStringConvertible, T1: CustomStringConvertible, T2: CustomStringConvertible, T3: CustomStringConvertible>(_ arg0: T0, _ arg1: T1, _ arg2: T2, _ arg3: T3) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                let p2 = String(describing: arg2)
                let p3 = String(describing: arg3)
                return String(localized: "clients.parental.devices_blocked_categories_blocked_apps", defaultValue: "Devices: \(p0) · Blocked Categories: \(p1) · Blocked Apps: \(p2) · Blocklist Rules: \(p3)")
            }
            static var domainProtocolBlocklist: String { String(localized: "clients.parental.domain_protocol_blocklist", defaultValue: "Domain & Protocol Blocklist") }
            static func eachGroupSupports1Devices<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "clients.parental.each_group_supports_1_devices", defaultValue: "Each group supports 1–\(p0) devices")
            }
            static var editGroup: String { String(localized: "clients.parental.edit_group", defaultValue: "Edit Group") }
            static var editParentalControlGroup: String { String(localized: "clients.parental.edit_parental_control_group", defaultValue: "Edit Parental Control Group") }
            static var enableParentalControl: String { String(localized: "clients.parental.enable_parental_control", defaultValue: "Enable Parental Control") }
            static var enableScheduledDisconnect: String { String(localized: "clients.parental.enable_scheduled_disconnect", defaultValue: "Enable Scheduled Disconnect") }
            static var enableThisGroup: String { String(localized: "clients.parental.enable_this_group", defaultValue: "Enable This Group") }
            static var endHhMm: String { String(localized: "clients.parental.end_hh_mm", defaultValue: "End HH:mm") }
            static var etc: String { String(localized: "clients.parental.etc", defaultValue: ", etc.") }
            static var groupName164Bytes: String { String(localized: "clients.parental.group_name_1_64_bytes", defaultValue: "Group Name (1–64 bytes)") }
            static func managedDevicesSelected<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "clients.parental.managed_devices_selected", defaultValue: "Managed Devices (\(p0)/\(p1) selected)")
            }
            static func matchedItemsShowingFirst80<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "clients.parental.matched_items_showing_first_80", defaultValue: "Matched \(p0) items, showing first 80. Enter keywords to narrow results.")
            }
            static func networkAccelerationNetnatCurrentlyEnabled<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "clients.parental.network_acceleration_netnat_currently_enabled", defaultValue: "Network Acceleration (NetNat) is currently enabled, so Parental Control cannot be turned on. Disable NetNat in \"\(p0)\" first.")
            }
            static var newParentalControlGroup: String { String(localized: "clients.parental.new_parental_control_group", defaultValue: "New Parental Control Group") }
            static var nextDay: String { String(localized: "clients.parental.next_day", defaultValue: "Next Day") }
            static var noParentalControlGroupsCreated: String { String(localized: "clients.parental.no_parental_control_groups_created", defaultValue: "No parental control groups created yet") }
            static var onlyDomainsProtoPortKeyword: String { String(localized: "clients.parental.only_domains_proto_port_keyword", defaultValue: "Only domains or [proto;;port;keyword;;] are supported (IP/CIDR not allowed)") }
            static var parentalControlsMasterSwitch: String { String(localized: "clients.parental.parental_controls_master_switch", defaultValue: "Parental Controls Master Switch") }
            static var repeatMode: String { String(localized: "clients.parental.repeat_mode", defaultValue: "Repeat Mode") }
            static func select1128DevicesCurrently<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "clients.parental.select_1_128_devices_currently", defaultValue: "Please select 1 to 128 devices (currently \(p0)).")
            }
            static var sensitiveWebsiteCategories: String { String(localized: "clients.parental.sensitive_website_categories", defaultValue: "Sensitive Website Categories") }
            static func setInternetSchedulesAppBlocking<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "clients.parental.set_internet_schedules_app_blocking", defaultValue: "Set internet schedules, app blocking, and domain rules per device group (up to \(p0) groups)")
            }
            static func specificAppsSelected<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "clients.parental.specific_apps_selected", defaultValue: "Specific Apps (\(p0) selected)")
            }
            static var startHhMm: String { String(localized: "clients.parental.start_hh_mm", defaultValue: "Start HH:mm") }
            static var to: String { String(localized: "clients.parental.to", defaultValue: "to") }
            static var use24HourHhMm: String { String(localized: "clients.parental.use_24_hour_hh_mm", defaultValue: "Use 24-hour HH:mm format (e.g. 22:00 to 07:00; end time earlier than or equal to start time spans overnight).") }
        }

        enum Protection {
            static var allCategories: String { String(localized: "clients.protection.all_categories", defaultValue: "All Categories") }
            static func andMore<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "clients.protection.and_more", defaultValue: " and \(p0) more")
            }
            static func appBlocklistSelected<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "clients.protection.app_blocklist_selected", defaultValue: "App Blocklist (\(p0) selected)")
            }
            static var appCategories: String { String(localized: "clients.protection.app_categories", defaultValue: "App Categories") }
            static var automaticallyBlockSelectedHighRisk: String { String(localized: "clients.protection.automatically_block_selected_high_risk", defaultValue: "Automatically block selected high-risk website categories") }
            static var blockMaliciousSiteCategoriesSpecific: String { String(localized: "clients.protection.block_malicious_site_categories_specific", defaultValue: "Block by malicious site categories, specific apps, and custom domain/IP blocklists") }
            static func blockNetworkWideAdsTrackers<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "clients.protection.block_network_wide_ads_trackers", defaultValue: "To block network-wide ads and trackers at the DNS layer, enable AdGuard Home in \"\(p0)\".")
            }
            static func blockedInTotal<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "clients.protection.blocked_in_total", defaultValue: "\(p0) blocked in total")
            }
            static func blockedTimesToday<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "clients.protection.blocked_times_today", defaultValue: "Blocked \(p0) times today")
            }
            static var cleanUpUrlFormat: String { String(localized: "clients.protection.clean_up_url_format", defaultValue: "Clean Up URL Format") }
            static var clearSelectedApps: String { String(localized: "clients.protection.clear_selected_apps", defaultValue: "Clear Selected Apps") }
            static var contentFilteringOverview: String { String(localized: "clients.protection.content_filtering_overview", defaultValue: "Content Filtering Overview") }
            static var customDomainIpCidrBlocklist: String { String(localized: "clients.protection.custom_domain_ip_cidr_blocklist", defaultValue: "Custom Domain / IP / CIDR Blocklist") }
            static var dangerousContentFiltering: String { String(localized: "clients.protection.dangerous_content_filtering", defaultValue: "Dangerous Content Filtering") }
            static var dnsLevelAdTrackerBlocking: String { String(localized: "clients.protection.dns_level_ad_tracker_blocking", defaultValue: "DNS-level ad and tracker blocking") }
            static var enableContentFiltering: String { String(localized: "clients.protection.enable_content_filtering", defaultValue: "Enable Content Filtering") }
            static var examplesExampleCom192168: String { String(localized: "clients.protection.examples_example_com_192_168", defaultValue: "Examples: example.com, 192.168.100.5, 10.0.0.0/8, # comment") }
            static func matchedItemsShowingFirst120<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "clients.protection.matched_items_showing_first_120", defaultValue: "Matched \(p0) items (showing first 120). Enter a keyword or select a category to narrow results.")
            }
            static var networkAccelerationNetnatCurrentlyEnabled: String { String(localized: "clients.protection.network_acceleration_netnat_currently_enabled", defaultValue: "Network Acceleration (NetNat) is currently enabled, so some accelerated traffic may bypass content filtering. Save anyway?") }
            static var noMatchingApps: String { String(localized: "clients.protection.no_matching_apps", defaultValue: "No Matching Apps") }
            static func oneRulePerLineComments<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "clients.protection.one_rule_per_line_comments", defaultValue: "One rule per line; # comments supported; up to \(p0) lines")
            }
            static func parsedValidRules<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "clients.protection.parsed_valid_rules", defaultValue: "Parsed \(p0) valid rules")
            }
            static var saveAnyway: String { String(localized: "clients.protection.save_anyway", defaultValue: "Save Anyway") }
            static func searchAcrossAllAppCategories<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "clients.protection.search_across_all_app_categories", defaultValue: "Search across all \(p0) app categories")
            }
            static var searchAppName: String { String(localized: "clients.protection.search_app_name", defaultValue: "Search app name...") }
            static func selected<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "clients.protection.selected", defaultValue: "Selected: \(p0)\(p1)")
            }
            static func whenNetnatAccelerationEnabledSome<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "clients.protection.when_netnat_acceleration_enabled_some", defaultValue: "When NetNat acceleration is enabled, some traffic may bypass DPI content filtering rules. Disable it in \"\(p0)\" for full filtering coverage.")
            }
        }

        enum Validation {
            static func accessControlListSupportsUp<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "clients.validation.access_control_list_supports_up", defaultValue: "Access control list supports up to \(p0) MAC addresses (currently \(p1)).")
            }
            static func allowlistModeAutomaticallyIncludesCurrent<T0: CustomStringConvertible, T1: CustomStringConvertible, T2: CustomStringConvertible>(_ arg0: T0, _ arg1: T1, _ arg2: T2) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                let p2 = String(describing: arg2)
                return String(localized: "clients.validation.allowlist_mode_automatically_includes_current", defaultValue: "Allowlist mode automatically includes the current management device (\(p0)); up to \(p1) other devices are supported (currently \(p2)).")
            }
            static func allowlistModeMustIncludeCurrent<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "clients.validation.allowlist_mode_must_include_current", defaultValue: "Allowlist mode must include the current management device (\(p0)), otherwise admin access will be blocked.")
            }
            static func blocklistSupportsUpLinesCurrently<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "clients.validation.blocklist_supports_up_lines_currently", defaultValue: "Blocklist supports up to \(p0) lines (currently \(p1)).")
            }
            static func cannotAddCurrentManagementDevice<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "clients.validation.cannot_add_current_management_device", defaultValue: "Cannot add the current management device (\(p0)) to the blocklist, as this will disconnect your session.")
            }
            static func containsInvalidMacAddress<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "clients.validation.contains_invalid_mac_address", defaultValue: "Contains invalid MAC address: \(p0).")
            }
            static var deviceAliasCannotContainCommas: String { String(localized: "clients.validation.device_alias_cannot_contain_commas", defaultValue: "Device alias cannot contain commas (,) or double quotes (\").") }
            static func deviceAliasCannotExceedCharacters<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "clients.validation.device_alias_cannot_exceed_characters", defaultValue: "Device alias cannot exceed \(p0) characters (currently \(p1)).")
            }
            static func domainIpBlocklistSupportsUp<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "clients.validation.domain_ip_blocklist_supports_up", defaultValue: "Domain/IP blocklist supports up to \(p0) lines (currently \(p1)).")
            }
            static var groupNameCannotBeEmpty: String { String(localized: "clients.validation.group_name_cannot_be_empty", defaultValue: "Group name cannot be empty.") }
            static func groupNameCannotExceedBytes<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "clients.validation.group_name_cannot_exceed_bytes", defaultValue: "Group name cannot exceed \(p0) bytes (currently \(p1) bytes).")
            }
            static func invalidFormatLineEnterDomain<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "clients.validation.invalid_format_line_enter_domain", defaultValue: "Invalid format on line \(p0): \(p1). Enter a domain or [tcp;;443;keyword;;] format.")
            }
            static func invalidFormatLineOnlyDomains<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "clients.validation.invalid_format_line_only_domains", defaultValue: "Invalid format on line \(p0): \(p1). Only domains, IPv4/IPv6, or CIDR are supported.")
            }
            static func invalidTimeRangeUse24<T0: CustomStringConvertible, T1: CustomStringConvertible, T2: CustomStringConvertible>(_ arg0: T0, _ arg1: T1, _ arg2: T2) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                let p2 = String(describing: arg2)
                return String(localized: "clients.validation.invalid_time_range_use_24", defaultValue: "Invalid time range for \(p0) (\(p1) - \(p2)). Use 24-hour HH:mm format (00:00–23:59).")
            }
            static func lineContainsProtectedSpecialIp<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "clients.validation.line_contains_protected_special_ip", defaultValue: "Line \(p0) contains a protected special IP: \(p1).")
            }
            static func lineIpCidrNotAllowed<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "clients.validation.line_ip_cidr_not_allowed", defaultValue: "Line \(p0): IP or CIDR (\(p1)) is not allowed. Parental Control only supports domains or [proto;;port;keyword;;] rules.")
            }
            static var nameCannotContainCommasDouble: String { String(localized: "clients.validation.name_cannot_contain_commas_double", defaultValue: "Name cannot contain commas (,) or double quotes (\").") }
            static func nameCannotExceedCharacters<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "clients.validation.name_cannot_exceed_characters", defaultValue: "Name cannot exceed \(p0) characters.")
            }
            static func speedLimitMustBetween0<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "clients.validation.speed_limit_must_between_0", defaultValue: "Speed limit must be between 0 and \(p0) KB/s.")
            }
            static var speedLimitMustNonNegative: String { String(localized: "clients.validation.speed_limit_must_non_negative", defaultValue: "Speed limit must be a non-negative integer (KB/s).") }
        }
    }
}
