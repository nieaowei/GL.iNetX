import Foundation

extension L10n {
    enum Common {
        static var abnormal: String { String(localized: "common.abnormal", defaultValue: "Abnormal") }
        static var accessControl: String { String(localized: "common.access_control", defaultValue: "Access Control") }
        static var aclAccessControl: String { String(localized: "common.acl_access_control", defaultValue: "ACL Access Control") }
        static var adTracking: String { String(localized: "common.ad_tracking", defaultValue: "Ad Tracking") }
        static var add: String { String(localized: "common.add", defaultValue: "Add") }
        static var addRule: String { String(localized: "common.add_rule", defaultValue: "Add Rule") }
        static var addUser: String { String(localized: "common.add_user", defaultValue: "Add User") }
        static var adminAccess: String { String(localized: "common.admin_access", defaultValue: "Admin Access") }
        static var adminPassword: String { String(localized: "common.admin_password", defaultValue: "Admin Password") }
        static var advanced: String { String(localized: "common.advanced", defaultValue: "Advanced") }
        static var advancedSettings: String { String(localized: "common.advanced_settings", defaultValue: "Advanced Settings") }
        static var advancedSettingsLuci: String { String(localized: "common.advanced_settings_luci", defaultValue: "Advanced Settings (LuCI)") }
        static var all: String { String(localized: "common.all", defaultValue: "All") }
        static var allow: String { String(localized: "common.allow", defaultValue: "Allow") }
        static var allowlist: String { String(localized: "common.allowlist", defaultValue: "Allowlist") }
        static var appTrafficStatistics: String { String(localized: "common.app_traffic_statistics", defaultValue: "App Traffic Statistics") }
        static var apply: String { String(localized: "common.apply", defaultValue: "Applications") }
        static var applying: String { String(localized: "common.applying", defaultValue: "Applying...") }
        static var auto: String { String(localized: "common.auto", defaultValue: "Auto") }
        static var autoV2: String { String(localized: "common.auto_v2", defaultValue: "Auto") }
        static var basicInfo: String { String(localized: "common.basic_info", defaultValue: "Basic Info") }
        static var basicSettings: String { String(localized: "common.basic_settings", defaultValue: "Basic Settings") }
        static var bind: String { String(localized: "common.bind", defaultValue: "Bind") }
        static var blacklist: String { String(localized: "common.blacklist", defaultValue: "Blacklist") }
        static var buildDate: String { String(localized: "common.build_date", defaultValue: "Build Date") }
        static var cancel: String { String(localized: "common.cancel", defaultValue: "Cancel") }
        static var cellular: String { String(localized: "common.cellular", defaultValue: "Cellular") }
        static var changePassword: String { String(localized: "common.change_password", defaultValue: "Change Password") }
        static var channel: String { String(localized: "common.channel", defaultValue: "Channel") }
        static var checking: String { String(localized: "common.checking", defaultValue: "Checking...") }
        static var checkingMessage: String { String(localized: "common.checking_message", defaultValue: "Checking...") }
        static var clear: String { String(localized: "common.clear", defaultValue: "Clear") }
        static var clearAll: String { String(localized: "common.clear_all", defaultValue: "Clear All") }
        static var clearCredentials: String { String(localized: "common.clear_credentials", defaultValue: "Clear Credentials") }
        static var clearSearch: String { String(localized: "common.clear_search", defaultValue: "Clear Search") }
        static var clientManagement: String { String(localized: "common.client_management", defaultValue: "Client Management") }
        static var clients: String { String(localized: "common.clients", defaultValue: "Clients") }
        static var close: String { String(localized: "common.close", defaultValue: "Close") }
        static var connect: String { String(localized: "common.connect", defaultValue: "Connect") }
        static func connectGlInetRouterConnection<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "common.connect_gl_inet_router_connection", defaultValue: "Connect to a GL.iNet router in Connection Settings to manage \"\(p0)\".")
        }
        static var connectNow: String { String(localized: "common.connect_now", defaultValue: "Connect Now") }
        static var connected: String { String(localized: "common.connected", defaultValue: "Connected") }
        static func connectedTo<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "common.connected_to", defaultValue: "Connected to \(p0)")
        }
        static var connecting: String { String(localized: "common.connecting", defaultValue: "Connecting") }
        static var connectingEllipsis: String { String(localized: "common.connecting_ellipsis", defaultValue: "Connecting...") }
        static func connectingToRouter<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "common.connecting_to_router", defaultValue: "Connecting to router \(p0)...")
        }
        static var connectingV2: String { String(localized: "common.connecting_v2", defaultValue: "Connecting") }
        static var connectionSettings: String { String(localized: "common.connection_settings", defaultValue: "Connection Settings") }
        static var contentFiltering: String { String(localized: "common.content_filtering", defaultValue: "Content Filtering") }
        static var continueAction: String { String(localized: "common.continue_action", defaultValue: "Continue") }
        static var continueApply: String { String(localized: "common.continue_apply", defaultValue: "Continue & Apply") }
        static var coolingFan: String { String(localized: "common.cooling_fan", defaultValue: "Cooling Fan") }
        static var copiedToClipboard: String { String(localized: "common.copied_to_clipboard", defaultValue: "Copied to clipboard") }
        static var copy: String { String(localized: "common.copy", defaultValue: "Copy") }
        static var copyCurrentLogs: String { String(localized: "common.copy_current_logs", defaultValue: "Copy Current Logs") }
        static func copyFormatted<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "common.copy_formatted", defaultValue: "Copy \(p0)")
        }
        static var copyIpAddress: String { String(localized: "common.copy_ip_address", defaultValue: "Copy IP Address") }
        static var copyMacAddress: String { String(localized: "common.copy_mac_address", defaultValue: "Copy MAC Address") }
        static var crashLogs: String { String(localized: "common.crash_logs", defaultValue: "Crash Logs") }
        static var create: String { String(localized: "common.create", defaultValue: "Create") }
        static var currentSignatureVersion: String { String(localized: "common.current_signature_version", defaultValue: "Current Signature Version") }
        static var ddnsDomain: String { String(localized: "common.ddns_domain", defaultValue: "DDNS Domain") }
        static var defaultGateway: String { String(localized: "common.default_gateway", defaultValue: "Default Gateway") }
        static var defaultOption: String { String(localized: "common.default_option", defaultValue: "Default") }
        static var delete: String { String(localized: "common.delete", defaultValue: "Delete") }
        static var deleteAll: String { String(localized: "common.delete_all", defaultValue: "Delete All") }
        static func deleteFormatted<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "common.delete_formatted", defaultValue: "Delete \"\(p0)\"")
        }
        static var deleteGroup: String { String(localized: "common.delete_group", defaultValue: "Delete Group") }
        static var direction: String { String(localized: "common.direction", defaultValue: "Direction") }
        static var disable: String { String(localized: "common.disable", defaultValue: "Disable") }
        static var disabled: String { String(localized: "common.disabled", defaultValue: "Disabled") }
        static var disabledV2: String { String(localized: "common.disabled_v2", defaultValue: "Disabled") }
        static var disconnect: String { String(localized: "common.disconnect", defaultValue: "Disconnect") }
        static var disconnected: String { String(localized: "common.disconnected", defaultValue: "Disconnected") }
        static var dismissNotification: String { String(localized: "common.dismiss_notification", defaultValue: "Dismiss Notification") }
        static var dnsServer: String { String(localized: "common.dns_server", defaultValue: "DNS Server") }
        static var dnsSettings: String { String(localized: "common.dns_settings", defaultValue: "DNS Settings") }
        static var domain: String { String(localized: "common.domain", defaultValue: "Domain") }
        static var done: String { String(localized: "common.done", defaultValue: "Done") }
        static var downlink: String { String(localized: "common.downlink", defaultValue: "Downlink") }
        static var dynamicDns: String { String(localized: "common.dynamic_dns", defaultValue: "Dynamic DNS") }
        static var eG1921681: String { String(localized: "common.e_g_192_168_1", defaultValue: "e.g. 192.168.1.1") }
        static var eG22355: String { String(localized: "common.e_g_223_5_5", defaultValue: "e.g. 223.5.5.5") }
        static var edit: String { String(localized: "common.edit", defaultValue: "Edit") }
        static var enable: String { String(localized: "common.enable", defaultValue: "Enable") }
        static var enabled: String { String(localized: "common.enabled", defaultValue: "Enabled") }
        static var encryptedDns: String { String(localized: "common.encrypted_dns", defaultValue: "Encrypted DNS") }
        static var enterValidIpv4Address: String { String(localized: "common.enter_valid_ipv4_address", defaultValue: "Please enter a valid IPv4 address.") }
        static var ethernetPorts: String { String(localized: "common.ethernet_ports", defaultValue: "Ethernet Ports") }
        static var ethernetWan: String { String(localized: "common.ethernet_wan", defaultValue: "Ethernet WAN") }
        static var ethernetWan2: String { String(localized: "common.ethernet_wan_2", defaultValue: "Ethernet WAN 2") }
        static var export: String { String(localized: "common.export", defaultValue: "Export") }
        static var factoryReset: String { String(localized: "common.factory_reset", defaultValue: "Factory Reset") }
        static func failedEnableDpiBaseService<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "common.failed_enable_dpi_base_service", defaultValue: "Failed to enable DPI base service: \(p0)")
        }
        static func failedToAddUser<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "common.failed_to_add_user", defaultValue: "Failed to add user: \(p0)")
        }
        static func failedToAdjustPriority<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "common.failed_to_adjust_priority", defaultValue: "Failed to adjust priority: \(p0)")
        }
        static func failedToDeleteGroup<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "common.failed_to_delete_group", defaultValue: "Failed to delete group: \(p0)")
        }
        static func failedToDeleteUser<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "common.failed_to_delete_user", defaultValue: "Failed to delete user: \(p0)")
        }
        static func failedToExportLogs<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "common.failed_to_export_logs", defaultValue: "Failed to export logs: \(p0)")
        }
        static func failedToLoad<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "common.failed_to_load", defaultValue: "Failed to load \"\(p0)\"")
        }
        static func failedToReadLocalFile<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "common.failed_to_read_local_file", defaultValue: "Failed to read local file: \(p0)")
        }
        static func failedToUpdateGroup<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "common.failed_to_update_group", defaultValue: "Failed to update group: \(p0)")
        }
        static var failover: String { String(localized: "common.failover", defaultValue: "Failover") }
        static var filterExistingDeviceNameMac: String { String(localized: "common.filter_existing_device_name_mac", defaultValue: "Filter existing device name or MAC...") }
        static var firmwareUpgrade: String { String(localized: "common.firmware_upgrade", defaultValue: "Firmware Upgrade") }
        static var firmwareVersion: String { String(localized: "common.firmware_version", defaultValue: "Firmware Version") }
        static var fri: String { String(localized: "common.fri", defaultValue: "Fri") }
        static var gamingEntertainment: String { String(localized: "common.gaming_entertainment", defaultValue: "Gaming & Entertainment") }
        static var goToAdguardHome: String { String(localized: "common.go_to_adguard_home", defaultValue: "Go to AdGuard Home") }
        static var goToConnectionSettings: String { String(localized: "common.go_to_connection_settings", defaultValue: "Go to Connection Settings") }
        static var guest: String { String(localized: "common.guest", defaultValue: "Guest") }
        static var guestNetwork: String { String(localized: "common.guest_network", defaultValue: "Guest Network") }
        static var hardwarePeripherals: String { String(localized: "common.hardware_peripherals", defaultValue: "Hardware & Peripherals") }
        static var hidePassword: String { String(localized: "common.hide_password", defaultValue: "Hide Password") }
        static var hostnameOptional: String { String(localized: "common.hostname_optional", defaultValue: "Hostname (Optional)") }
        static var igmpMulticast: String { String(localized: "common.igmp_multicast", defaultValue: "IGMP Multicast") }
        static var install: String { String(localized: "common.install", defaultValue: "Install") }
        static var installed: String { String(localized: "common.installed", defaultValue: "Installed") }
        static func interface<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "common.interface", defaultValue: "Interface: \(p0)")
        }
        static var internetAccess: String { String(localized: "common.internet_access", defaultValue: "Internet Access") }
        static var invalidHostname263Letters: String { String(localized: "common.invalid_hostname_2_63_letters", defaultValue: "Invalid hostname (2–63 letters, digits, or hyphens; cannot be all digits).") }
        static var invalidMacAddressFormat: String { String(localized: "common.invalid_mac_address_format", defaultValue: "Invalid MAC address format.") }
        static var invalidSubnetMaskFormat: String { String(localized: "common.invalid_subnet_mask_format", defaultValue: "Invalid subnet mask format.") }
        static var iotNetwork: String { String(localized: "common.iot_network", defaultValue: "IoT Network") }
        static var ipAddress: String { String(localized: "common.ip_address", defaultValue: "IP Address") }
        static var ipv4Address: String { String(localized: "common.ipv4_address", defaultValue: "IPv4 Address") }
        static var ipv4Only: String { String(localized: "common.ipv4_only", defaultValue: "IPv4 Only") }
        static var ipv6Address: String { String(localized: "common.ipv6_address", defaultValue: "IPv6 Address") }
        static var ipv6Only: String { String(localized: "common.ipv6_only", defaultValue: "IPv6 Only") }
        static var kernelLog: String { String(localized: "common.kernel_log", defaultValue: "Kernel Log") }
        static var last24Hours: String { String(localized: "common.last_24_hours", defaultValue: "Last 24 Hours") }
        static var listSeparator: String { String(localized: "common.list_separator", defaultValue: ", ") }
        static var liveChannelConnected: String { String(localized: "common.live_channel_connected", defaultValue: "Live Channel Connected") }
        static var liveChannelDisconnected: String { String(localized: "common.live_channel_disconnected", defaultValue: "Live Channel Disconnected") }
        static var loadBalancing: String { String(localized: "common.load_balancing", defaultValue: "Load Balancing") }
        static var loadFailed: String { String(localized: "common.load_failed", defaultValue: "Failed to Load") }
        static var loading: String { String(localized: "common.loading", defaultValue: "Loading...") }
        static var macAccessControlList: String { String(localized: "common.mac_access_control_list", defaultValue: "MAC Access Control List") }
        static var macAddress: String { String(localized: "common.mac_address", defaultValue: "MAC Address") }
        static var memoryUsage: String { String(localized: "common.memory_usage", defaultValue: "Memory Usage") }
        static func min<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "common.min", defaultValue: "\(p0) min")
        }
        static var minutes: String { String(localized: "common.minutes", defaultValue: "Minutes") }
        static var mon: String { String(localized: "common.mon", defaultValue: "Mon") }
        static var moveDown: String { String(localized: "common.move_down", defaultValue: "Move Down") }
        static var moveUp: String { String(localized: "common.move_up", defaultValue: "Move Up") }
        static var multiwan: String { String(localized: "common.multiwan", defaultValue: "Multi-WAN") }
        static var name: String { String(localized: "common.name", defaultValue: "Name") }
        static var natUpnp: String { String(localized: "common.nat_upnp", defaultValue: "NAT & UPnP") }
        static var networkAcceleration: String { String(localized: "common.network_acceleration", defaultValue: "Network Acceleration") }
        static var networkMode: String { String(localized: "common.network_mode", defaultValue: "Network Mode") }
        static var networkQuality: String { String(localized: "common.network_quality", defaultValue: "Network Quality") }
        static var networkStorage: String { String(localized: "common.network_storage", defaultValue: "Network Storage") }
        static var newGroup: String { String(localized: "common.new_group", defaultValue: "New Group") }
        static var next: String { String(localized: "common.next", defaultValue: "Next") }
        static var noData: String { String(localized: "common.no_data", defaultValue: "No Data") }
        static var noLogs: String { String(localized: "common.no_logs", defaultValue: "No logs") }
        static var noMatchingRulesFound: String { String(localized: "common.no_matching_rules_found", defaultValue: "No matching rules found") }
        static var none: String { String(localized: "common.none", defaultValue: "None") }
        static var notConnectedToRouter: String { String(localized: "common.not_connected_to_router", defaultValue: "Not connected to router") }
        static var notInstalled: String { String(localized: "common.not_installed", defaultValue: "Not Installed") }
        static var notRunning: String { String(localized: "common.not_running", defaultValue: "Not Running") }
        static var off: String { String(localized: "common.off", defaultValue: "Off") }
        static var officeCollaboration: String { String(localized: "common.office_collaboration", defaultValue: "Office & Collaboration") }
        static var offline: String { String(localized: "common.offline", defaultValue: "Offline") }
        static var ok: String { String(localized: "common.ok", defaultValue: "OK") }
        static var on: String { String(localized: "common.on", defaultValue: "On") }
        static var online: String { String(localized: "common.online", defaultValue: "Online") }
        static var onlineShopping: String { String(localized: "common.online_shopping", defaultValue: "Online Shopping") }
        static var openInBrowser: String { String(localized: "common.open_in_browser", defaultValue: "Open in Browser") }
        static var openvpnClient: String { String(localized: "common.openvpn_client", defaultValue: "OpenVPN Client") }
        static var openvpnServer: String { String(localized: "common.openvpn_server", defaultValue: "OpenVPN Server") }
        static var operatingMode: String { String(localized: "common.operating_mode", defaultValue: "Operating Mode") }
        static var otherApps: String { String(localized: "common.other_apps", defaultValue: "Other Apps") }
        static var packages: String { String(localized: "common.packages", defaultValue: "Packages") }
        static var parentalControl: String { String(localized: "common.parental_control", defaultValue: "Parental Control") }
        static var password: String { String(localized: "common.password", defaultValue: "Password") }
        static var policiesConnections: String { String(localized: "common.policies_connections", defaultValue: "Policies & Connections") }
        static var port: String { String(localized: "common.port", defaultValue: "Port") }
        static var portForwardingDmz: String { String(localized: "common.port_forwarding_dmz", defaultValue: "Port Forwarding & DMZ") }
        static var portForwardingRules: String { String(localized: "common.port_forwarding_rules", defaultValue: "Port Forwarding Rules") }
        static var previous: String { String(localized: "common.previous", defaultValue: "Previous") }
        static var primaryNode: String { String(localized: "common.primary_node", defaultValue: "Primary Node") }
        static var priority: String { String(localized: "common.priority", defaultValue: "Priority") }
        static var protocolLabel: String { String(localized: "common.protocol_label", defaultValue: "Protocol") }
        static var qosRunning: String { String(localized: "common.qos_running", defaultValue: "QoS Running") }
        static var randomMac: String { String(localized: "common.random_mac", defaultValue: "Random MAC") }
        static var reboot: String { String(localized: "common.reboot", defaultValue: "Reboot") }
        static var rebootReset: String { String(localized: "common.reboot_reset", defaultValue: "Reboot & Reset") }
        static var refresh: String { String(localized: "common.refresh", defaultValue: "Refresh") }
        static var remove: String { String(localized: "common.remove", defaultValue: "Remove") }
        static var rename: String { String(localized: "common.rename", defaultValue: "Rename") }
        static var repeater: String { String(localized: "common.repeater", defaultValue: "Repeater") }
        static var rescan: String { String(localized: "common.rescan", defaultValue: "Rescan") }
        static var reset: String { String(localized: "common.reset", defaultValue: "Reset") }
        static var resetToDefaults: String { String(localized: "common.reset_to_defaults", defaultValue: "Reset to Defaults") }
        static var restart: String { String(localized: "common.restart", defaultValue: "Reboot") }
        static var retry: String { String(localized: "common.retry", defaultValue: "Retry") }
        static var retryConnection: String { String(localized: "common.retry_connection", defaultValue: "Retry Connection") }
        static var routerAddress: String { String(localized: "common.router_address", defaultValue: "Router Address") }
        static var routerMode: String { String(localized: "common.router_mode", defaultValue: "Router Mode") }
        static var routerOpenPorts: String { String(localized: "common.router_open_ports", defaultValue: "Router Open Ports") }
        static var ruleName: String { String(localized: "common.rule_name", defaultValue: "Rule Name") }
        static var running: String { String(localized: "common.running", defaultValue: "Running") }
        static var samplingRealTimeThroughputGraph: String { String(localized: "common.sampling_real_time_throughput_graph", defaultValue: "Sampling real-time throughput graph...") }
        static var sat: String { String(localized: "common.sat", defaultValue: "Sat") }
        static var save: String { String(localized: "common.save", defaultValue: "Save") }
        static var saveChanges: String { String(localized: "common.save_changes", defaultValue: "Save Changes") }
        static var saveConfiguration: String { String(localized: "common.save_configuration", defaultValue: "Save Configuration") }
        static var saving: String { String(localized: "common.saving", defaultValue: "Saving...") }
        static var scheduledReboot: String { String(localized: "common.scheduled_reboot", defaultValue: "Scheduled Reboot") }
        static var scheduledTasks: String { String(localized: "common.scheduled_tasks", defaultValue: "Scheduled Tasks") }
        static var search: String { String(localized: "common.search", defaultValue: "Search") }
        static var securelyCopiedClipboardClears30s: String { String(localized: "common.securely_copied_clipboard_clears_30s", defaultValue: "Securely copied to clipboard (clears in 30s)") }
        static var securityScan: String { String(localized: "common.security_scan", defaultValue: "Security Scan") }
        static var select: String { String(localized: "common.select", defaultValue: "Select") }
        static var server: String { String(localized: "common.server", defaultValue: "Server") }
        static var settings: String { String(localized: "common.settings", defaultValue: "Settings") }
        static var showPassword: String { String(localized: "common.show_password", defaultValue: "Show Password") }
        static var socialMedia: String { String(localized: "common.social_media", defaultValue: "Social & Media") }
        static var speedLimit: String { String(localized: "common.speed_limit", defaultValue: "Speed Limit") }
        static var sqmQueueManagement: String { String(localized: "common.sqm_queue_management", defaultValue: "SQM Queue Management") }
        static var startService: String { String(localized: "common.start_service", defaultValue: "Start Service") }
        static var starting: String { String(localized: "common.starting", defaultValue: "Starting") }
        static var staticIp: String { String(localized: "common.static_ip", defaultValue: "Static IP") }
        static var staticIpReservations: String { String(localized: "common.static_ip_reservations", defaultValue: "Static IP Reservations") }
        static var status: String { String(localized: "common.status", defaultValue: "Status") }
        static var stop: String { String(localized: "common.stop", defaultValue: "Stop") }
        static var stopped: String { String(localized: "common.stopped", defaultValue: "Disabled") }
        static var stoppedV2: String { String(localized: "common.stopped_v2", defaultValue: "Stopped") }
        static var submitting: String { String(localized: "common.submitting", defaultValue: "Submitting...") }
        static var subnetMask: String { String(localized: "common.subnet_mask", defaultValue: "Subnet Mask") }
        static var subnetsVlan: String { String(localized: "common.subnets_vlan", defaultValue: "Subnets & VLAN") }
        static var sun: String { String(localized: "common.sun", defaultValue: "Sun") }
        static var supported: String { String(localized: "common.supported", defaultValue: "Supported") }
        static var switchAction: String { String(localized: "common.switch_action", defaultValue: "Switch") }
        static var switchLabel: String { String(localized: "common.switch", defaultValue: "Switch") }
        static var syncing: String { String(localized: "common.syncing", defaultValue: "Syncing...") }
        static var system: String { String(localized: "common.system", defaultValue: "System") }
        static var systemLog: String { String(localized: "common.system_log", defaultValue: "System Log") }
        static var systemOverview: String { String(localized: "common.system_overview", defaultValue: "System Overview") }
        static var systemTimeNotSynced: String { String(localized: "common.system_time_not_synced", defaultValue: "System time not synced") }
        static var systemTimeSynced: String { String(localized: "common.system_time_synced", defaultValue: "System time synced") }
        static var thu: String { String(localized: "common.thu", defaultValue: "Thu") }
        static var time: String { String(localized: "common.time", defaultValue: "Time") }
        static var timeZoneSettings: String { String(localized: "common.time_zone_settings", defaultValue: "Time Zone Settings") }
        static var timerSwitch: String { String(localized: "common.timer_switch", defaultValue: "Timer Switch") }
        static var torNetwork: String { String(localized: "common.tor_network", defaultValue: "Tor Network") }
        static var trafficStatistics: String { String(localized: "common.traffic_statistics", defaultValue: "Traffic Statistics") }
        static var transportProtocol: String { String(localized: "common.transport_protocol", defaultValue: "Transport Protocol") }
        static var tue: String { String(localized: "common.tue", defaultValue: "Tue") }
        static func tunnel<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "common.tunnel", defaultValue: "Tunnel #\(p0)")
        }
        static var unbind: String { String(localized: "common.unbind", defaultValue: "Unbind") }
        static var uninstall: String { String(localized: "common.uninstall", defaultValue: "Uninstall") }
        static var unknown: String { String(localized: "common.unknown", defaultValue: "Unknown") }
        static var upToDate: String { String(localized: "common.up_to_date", defaultValue: "Up to date") }
        static var update: String { String(localized: "common.update", defaultValue: "Update") }
        static var uplink: String { String(localized: "common.uplink", defaultValue: "Uplink") }
        static var usbDevices: String { String(localized: "common.usb_devices", defaultValue: "USB Devices") }
        static var usbTethering: String { String(localized: "common.usb_tethering", defaultValue: "USB Tethering") }
        static var username: String { String(localized: "common.username", defaultValue: "Username") }
        static var version: String { String(localized: "common.version", defaultValue: "Version") }
        static var vpnClient: String { String(localized: "common.vpn_client", defaultValue: "VPN Client") }
        static var webBrowsing: String { String(localized: "common.web_browsing", defaultValue: "Web Browsing") }
        static var wed: String { String(localized: "common.wed", defaultValue: "Wed") }
        static var wifiPassword: String { String(localized: "common.wifi_password", defaultValue: "Wi-Fi Password") }
        static var wifiSettings: String { String(localized: "common.wifi_settings", defaultValue: "Wi-Fi Settings") }
        static var wireguardClient: String { String(localized: "common.wireguard_client", defaultValue: "WireGuard Client") }
        static var wireguardServer: String { String(localized: "common.wireguard_server", defaultValue: "WireGuard Server") }
    }
}
