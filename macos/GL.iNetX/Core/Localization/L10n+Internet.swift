import Foundation

extension L10n {
    enum Internet {
        static var apModeWiredBridge: String { String(localized: "internet.ap_mode_wired_bridge", defaultValue: "AP Mode (Wired Bridge)") }
        static var bothIpv4Ipv6: String { String(localized: "internet.both_ipv4_ipv6", defaultValue: "Both (IPv4 & IPv6)") }
        static var changingNetworkModeWillReset: String { String(localized: "internet.changing_network_mode_will_reset", defaultValue: "Changing the network mode will reset some network settings and require reconnecting your devices. In non-router modes, the admin panel won't be reachable at this address.") }
        static func channel<T0: CustomStringConvertible, T1: CustomStringConvertible, T2: CustomStringConvertible>(_ arg0: T0, _ arg1: T1, _ arg2: T2) -> String {
            let p0 = String(describing: arg0)
            let p1 = String(describing: arg1)
            let p2 = String(describing: arg2)
            return String(localized: "internet.channel", defaultValue: "\(p0) · Channel \(p1) · \(p2)")
        }
        static var checkingPrerequisites: String { String(localized: "internet.checking_prerequisites", defaultValue: "Checking prerequisites...") }
        static var connectUpstreamNetworkViaEthernet: String { String(localized: "internet.connect_upstream_network_via_ethernet", defaultValue: "Connect to an upstream network via Ethernet and extend Wi-Fi (NAT and DHCP disabled).") }
        static var connecting: String { String(localized: "internet.connecting", defaultValue: "Connecting...") }
        static var createOwnPrivateNetworkRouter: String { String(localized: "internet.create_own_private_network_router", defaultValue: "Create your own private network. This router will act as the NAT, firewall, and DHCP server.") }
        static var currentFirmwareDoesNotSupport: String { String(localized: "internet.current_firmware_does_not_support", defaultValue: "Current firmware does not support 802.1X Enterprise (EAP) bridging.") }
        static func currentRouterAdminAddress<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "internet.current_router_admin_address", defaultValue: "Current Router Admin Address: \(p0)")
        }
        static var custom: String { String(localized: "internet.custom", defaultValue: "Custom") }
        static var extendCoverageExistingWifiNetwork: String { String(localized: "internet.extend_coverage_existing_wifi_network", defaultValue: "Extend coverage of an existing Wi-Fi network wirelessly.") }
        static var extenderModeRelay: String { String(localized: "internet.extender_mode_relay", defaultValue: "Extender Mode (Relay)") }
        static var hiddenNetwork: String { String(localized: "internet.hidden_network", defaultValue: "(Hidden Network)") }
        static var high: String { String(localized: "internet.high", defaultValue: "High") }
        static var ipv4Gateway: String { String(localized: "internet.ipv4_gateway", defaultValue: "IPv4 Gateway") }
        static var ipv6HopLimitMustInteger: String { String(localized: "internet.ipv6_hop_limit_must_integer", defaultValue: "IPv6 Hop Limit must be an integer between 1 and 255.") }
        static var leaveBlankDefault1255: String { String(localized: "internet.leave_blank_default_1_255", defaultValue: "Leave blank for default (1–255)") }
        static var leaveBlankDefault5769200: String { String(localized: "internet.leave_blank_default_576_9200", defaultValue: "Leave blank for default (576–9200)") }
        static var low: String { String(localized: "internet.low", defaultValue: "Low") }
        static var lowData: String { String(localized: "internet.low_data", defaultValue: "Low Data") }
        static var medium: String { String(localized: "internet.medium", defaultValue: "Medium") }
        static var mtuMustIntegerBetween576: String { String(localized: "internet.mtu_must_integer_between_576", defaultValue: "MTU must be an integer between 576 and 9200.") }
        static func mustIntegerBetween<T0: CustomStringConvertible, T1: CustomStringConvertible, T2: CustomStringConvertible>(_ arg0: T0, _ arg1: T1, _ arg2: T2) -> String {
            let p0 = String(describing: arg0)
            let p1 = String(describing: arg1)
            let p2 = String(describing: arg2)
            return String(localized: "internet.must_integer_between", defaultValue: "\(p0) must be an integer between \(p1) and \(p2).")
        }
        static var n8021xEnterprise: String { String(localized: "internet.n_802_1x_enterprise", defaultValue: "802.1X Enterprise") }
        static var n8021xEnterpriseRequiresIdentity: String { String(localized: "internet.n_802_1x_enterprise_requires_identity", defaultValue: "802.1X Enterprise requires an identity and password.") }
        static var n8021xIdentityUsername: String { String(localized: "internet.n_802_1x_identity_username", defaultValue: "802.1X Identity (Username)") }
        static var networkModeSwitched: String { String(localized: "internet.network_mode_switched", defaultValue: "Network Mode Switched") }
        static var nextSelectUpstreamWifi: String { String(localized: "internet.next_select_upstream_wifi", defaultValue: "Next: Select Upstream Wi-Fi") }
        static var noAvailableInternetAccessMethods: String { String(localized: "internet.no_available_internet_access_methods", defaultValue: "No available internet access methods") }
        static var noAvailableWanAccessModule: String { String(localized: "internet.no_available_wan_access_module", defaultValue: "No available WAN access module is enabled under the current router mode or hardware configuration.") }
        static var noAvailableWifiFound: String { String(localized: "internet.no_available_wifi_found", defaultValue: "No available Wi-Fi found") }
        static var noMatchingWifiFound: String { String(localized: "internet.no_matching_wifi_found", defaultValue: "No matching Wi-Fi found") }
        static func noScanResultsMatching<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "internet.no_scan_results_matching", defaultValue: "No scan results matching \"\(p0)\".")
        }
        static var normal: String { String(localized: "internet.normal", defaultValue: "Normal") }
        static var noteMtuBelow1280May: String { String(localized: "internet.note_mtu_below_1280_may", defaultValue: "Note: An MTU below 1280 may affect IPv6 connectivity.") }
        static var ok: String { String(localized: "internet.ok", defaultValue: "OK") }
        static var openNetwork: String { String(localized: "internet.open_network", defaultValue: "Open Network") }
        static var optional: String { String(localized: "internet.optional", defaultValue: "Optional") }
        static var passthroughIspIpAddressLan: String { String(localized: "internet.passthrough_isp_ip_address_lan", defaultValue: "Passthrough the ISP IP address to the LAN port.") }
        static var pleaseEnterTheWifiPassword: String { String(localized: "internet.please_enter_the_wifi_password", defaultValue: "Please enter the Wi-Fi password.") }
        static var routerModeManagementAddressUpdated: String { String(localized: "internet.router_mode_management_address_updated", defaultValue: "Router mode management address updated") }
        static var scanningUpstreamWifiNetworks: String { String(localized: "internet.scanning_upstream_wifi_networks", defaultValue: "Scanning upstream Wi-Fi networks...") }
        static var searchSsidBssidOrBand: String { String(localized: "internet.search_ssid_bssid_or_band", defaultValue: "Search SSID, BSSID, or band...") }
        static var selectRouterSOperatingRole: String { String(localized: "internet.select_router_s_operating_role", defaultValue: "Select the router's operating role in your network topology") }
        static func selectUpstreamWifi<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "internet.select_upstream_wifi", defaultValue: "\(p0) — Select Upstream Wi-Fi")
        }
        static var similarExtenderModeSelectWds: String { String(localized: "internet.similar_extender_mode_select_wds", defaultValue: "Similar to Extender mode; select WDS if your main router supports it.") }
        static var strict: String { String(localized: "internet.strict", defaultValue: "Strict") }
        static var switchConnect: String { String(localized: "internet.switch_connect", defaultValue: "Switch & Connect") }
        static var switchNetworkMode: String { String(localized: "internet.switch_network_mode", defaultValue: "Switch Network Mode?") }
        static func switchRouterNetworkConnectivityWill<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "internet.switch_router_network_connectivity_will", defaultValue: "Switch router to \"\(p0)\"? Network connectivity will be briefly interrupted.")
        }
        static var switching: String { String(localized: "internet.switching", defaultValue: "Switching...") }
        static func targetNetwork<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
            let p0 = String(describing: arg0)
            let p1 = String(describing: arg1)
            return String(localized: "internet.target_network", defaultValue: "Target Network: \(p0) (\(p1))")
        }
        static var ttlMustIntegerBetween1: String { String(localized: "internet.ttl_must_integer_between_1", defaultValue: "TTL must be an integer between 1 and 255.") }
        static var updateConnectionAddress: String { String(localized: "internet.update_connection_address", defaultValue: "Update Connection Address") }
        static func updatedConnectionAddressTo<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "internet.updated_connection_address_to", defaultValue: "Updated connection address to \(p0)")
        }
        static var usbEthernetWan: String { String(localized: "internet.usb_ethernet_wan", defaultValue: "USB Ethernet WAN") }
        static var usesMultipleInterfacesSimultaneously: String { String(localized: "internet.uses_multiple_interfaces_simultaneously", defaultValue: "Uses multiple interfaces simultaneously, distributing new connections by load ratio to increase total bandwidth.") }
        static var wdsMode: String { String(localized: "internet.wds_mode", defaultValue: "WDS Mode") }
        static var whenActiveInterfaceFailsRouter: String { String(localized: "internet.when_active_interface_fails_router", defaultValue: "When the active interface fails, the router automatically fails over to the highest-priority available interface.") }

        enum Cable {
            static var advancedSettingsVlanIdTtl: String { String(localized: "internet.cable.advanced_settings_vlan_id_ttl", defaultValue: "Advanced Settings (VLAN ID / TTL / MTU)") }
            static var autoDetectProtocol: String { String(localized: "internet.cable.auto_detect_protocol", defaultValue: "Auto-Detect Protocol") }
            static var cableConnected: String { String(localized: "internet.cable.cable_connected", defaultValue: "Cable Connected") }
            static var cableUnplugged: String { String(localized: "internet.cable.cable_unplugged", defaultValue: "Cable Unplugged") }
            static var channelScanFailedCheckWireless: String { String(localized: "internet.cable.channel_scan_failed_check_wireless", defaultValue: "Channel scan failed. Check wireless status.") }
            static func configurationApplied<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "internet.cable.configuration_applied", defaultValue: "\(p0) configuration applied")
            }
            static var configureWiredWanWan2: String { String(localized: "internet.cable.configure_wired_wan_wan_2", defaultValue: "Configure wired WAN, WAN 2, and USB Ethernet dial-up settings") }
            static var connectSelectPhoneSupportsUsb: String { String(localized: "internet.cable.connect_select_phone_supports_usb", defaultValue: "Please connect and select a phone that supports USB tethering first.") }
            static var connectionProtocol: String { String(localized: "internet.cable.connection_protocol", defaultValue: "Connection Protocol") }
            static var currentProtocol: String { String(localized: "internet.cable.current_protocol", defaultValue: "Current Protocol") }
            static var currentRouterFirmwareDoesNot: String { String(localized: "internet.cable.current_router_firmware_does_not", defaultValue: "Current router firmware does not support 802.1X Enterprise (EAP) Wi-Fi repeater.") }
            static var dfsChannelCheckFailedTry: String { String(localized: "internet.cable.dfs_channel_check_failed_try", defaultValue: "DFS channel check failed. Please try again.") }
            static var dfsChannelNotificationSettingsUpdated: String { String(localized: "internet.cable.dfs_channel_notification_settings_updated", defaultValue: "DFS channel notification settings updated") }
            static var disconnected: String { String(localized: "internet.cable.disconnected", defaultValue: "Disconnected") }
            static var eG1921681: String { String(localized: "internet.cable.e_g_192_168_1", defaultValue: "e.g. 192.168.1.100") }
            static var eG255255255: String { String(localized: "internet.cable.e_g_255_255_255", defaultValue: "e.g. 255.255.255.0") }
            static var enterMacAddressClone: String { String(localized: "internet.cable.enter_mac_address_clone", defaultValue: "Please enter the MAC address to clone.") }
            static var enterPppoePassword: String { String(localized: "internet.cable.enter_pppoe_password", defaultValue: "Enter PPPoE password") }
            static var enterPppoeUsername: String { String(localized: "internet.cable.enter_pppoe_username", defaultValue: "Enter PPPoE username") }
            static var enteredBareMode: String { String(localized: "internet.cable.entered_bare_mode", defaultValue: "Entered Bare Mode") }
            static var ethernetAccess: String { String(localized: "internet.cable.ethernet_access", defaultValue: "Ethernet Access") }
            static func ethernetWanConfigurationFailed<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "internet.cable.ethernet_wan_configuration_failed", defaultValue: "Ethernet WAN configuration failed [\(p0)]: \(p1)")
            }
            static var exitedBareMode: String { String(localized: "internet.cable.exited_bare_mode", defaultValue: "Exited Bare Mode") }
            static func failedToScanNearbyWifi<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "internet.cable.failed_to_scan_nearby_wifi", defaultValue: "Failed to scan nearby Wi-Fi [\(p0)]: \(p1)")
            }
            static var invalidDefaultGatewayIpv4Address: String { String(localized: "internet.cable.invalid_default_gateway_ipv4_address", defaultValue: "Invalid default gateway IPv4 address format.") }
            static func invalidDnsServerIpv4Address<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "internet.cable.invalid_dns_server_ipv4_address", defaultValue: "Invalid DNS server IPv4 address: \(p0)")
            }
            static var invalidIpv6DefaultGatewayFormat: String { String(localized: "internet.cable.invalid_ipv6_default_gateway_format", defaultValue: "Invalid IPv6 default gateway format.") }
            static func invalidIpv6DnsAddress<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "internet.cable.invalid_ipv6_dns_address", defaultValue: "Invalid IPv6 DNS address: \(p0)")
            }
            static var invalidStaticIpv4AddressFormat: String { String(localized: "internet.cable.invalid_static_ipv4_address_format", defaultValue: "Invalid static IPv4 address format.") }
            static var invalidStaticIpv6AddressFormat: String { String(localized: "internet.cable.invalid_static_ipv6_address_format", defaultValue: "Invalid static IPv6 address format.") }
            static var ipv6Gateway: String { String(localized: "internet.cable.ipv6_gateway", defaultValue: "IPv6 Gateway") }
            static var leaveBlankDisable14094: String { String(localized: "internet.cable.leave_blank_disable_1_4094", defaultValue: "Leave blank to disable (1–4094)") }
            static var noAvailableAutoProtocolSuggestions: String { String(localized: "internet.cable.no_available_auto_protocol_suggestions", defaultValue: "No available auto-protocol suggestions detected") }
            static var optionalEG240e10: String { String(localized: "internet.cable.optional_e_g_240e_10", defaultValue: "Optional, e.g., 240e::10/64") }
            static var pleaseEnterAPppoeUsername: String { String(localized: "internet.cable.please_enter_a_pppoe_username", defaultValue: "Please enter a PPPoE username.") }
            static func pppoeLog<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "internet.cable.pppoe_log", defaultValue: "PPPoE Log: \(p0)")
            }
            static var pppoePassword: String { String(localized: "internet.cable.pppoe_password", defaultValue: "PPPoE Password") }
            static var pppoeUsername: String { String(localized: "internet.cable.pppoe_username", defaultValue: "PPPoE Username") }
            static var primaryDns: String { String(localized: "internet.cable.primary_dns", defaultValue: "Primary DNS") }
            static func recommendedProtocolDetected<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "internet.cable.recommended_protocol_detected", defaultValue: "Recommended protocol detected: \(p0)")
            }
            static func removedSavedNetwork<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "internet.cable.removed_saved_network", defaultValue: "Removed saved network \(p0)")
            }
            static var repeaterDisconnected: String { String(localized: "internet.cable.repeater_disconnected", defaultValue: "Repeater disconnected") }
            static var repeaterOptionsSaved: String { String(localized: "internet.cable.repeater_options_saved", defaultValue: "Repeater options saved") }
            static var secondaryDns: String { String(localized: "internet.cable.secondary_dns", defaultValue: "Secondary DNS") }
            static var selectEnterWifiNameSsid: String { String(localized: "internet.cable.select_enter_wifi_name_ssid", defaultValue: "Please select or enter a Wi-Fi name (SSID).") }
            static var staticIpModeEnterIp: String { String(localized: "internet.cable.static_ip_mode_enter_ip", defaultValue: "In Static IP mode, please enter IP, mask, and gateway.") }
            static var staticIpModeEnterIpAddressSubnetMask: String { String(localized: "internet.cable.static_ip_mode_enter_ip_address_subnet_mask", defaultValue: "In Static IP mode, please enter the IP address, subnet mask, and default gateway.") }
            static var usbTetheringConnected: String { String(localized: "internet.cable.usb_tethering_connected", defaultValue: "USB Tethering Connected") }
            static var usbTetheringDisconnected: String { String(localized: "internet.cable.usb_tethering_disconnected", defaultValue: "USB Tethering Disconnected") }
            static var vlanIdConflictChooseDifferent: String { String(localized: "internet.cable.vlan_id_conflict_choose_different", defaultValue: "VLAN ID conflict. Choose a different VLAN ID.") }
            static var vlanIdMustBetween1: String { String(localized: "internet.cable.vlan_id_must_between_1", defaultValue: "VLAN ID must be between 1 and 4094.") }
            static var vlanIdMustIntegerBetween: String { String(localized: "internet.cable.vlan_id_must_integer_between", defaultValue: "VLAN ID must be an integer between 1 and 4094.") }
            static var vlanSubnetConflictsLanSubnet: String { String(localized: "internet.cable.vlan_subnet_conflicts_lan_subnet", defaultValue: "VLAN subnet conflicts with the LAN subnet. Adjust the configuration.") }
            static var wanInterface: String { String(localized: "internet.cable.wan_interface", defaultValue: "WAN Interface") }
        }

        enum Modem {
            static var advancedToolsApnCommandsDiagnostics: String { String(localized: "internet.modem.advanced_tools_apn_commands_diagnostics", defaultValue: "Advanced Tools (APN / AT Commands / Diagnostics / Reboot)") }
            static var allowDataRoaming: String { String(localized: "internet.modem.allow_data_roaming", defaultValue: "Allow Data Roaming") }
            static var apnProfileDeleted: String { String(localized: "internet.modem.apn_profile_deleted", defaultValue: "APN profile deleted") }
            static var apnProfileSaved: String { String(localized: "internet.modem.apn_profile_saved", defaultValue: "APN profile saved") }
            static var atCommand: String { String(localized: "internet.modem.at_command", defaultValue: "AT Command") }
            static func atCommandFailed<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "internet.modem.at_command_failed", defaultValue: "AT command failed [\(p0)]: \(p1)")
            }
            static var authentication: String { String(localized: "internet.modem.authentication", defaultValue: "Authentication") }
            static var carrierApn: String { String(localized: "internet.modem.carrier_apn", defaultValue: "Carrier APN") }
            static var copyDebugInfo: String { String(localized: "internet.modem.copy_debug_info", defaultValue: "Copy Debug Info") }
            static var daily: String { String(localized: "internet.modem.daily", defaultValue: "Daily") }
            static var dataUsageStatisticsReset: String { String(localized: "internet.modem.data_usage_statistics_reset", defaultValue: "Data usage statistics reset") }
            static var dataUsed: String { String(localized: "internet.modem.data_used", defaultValue: "Data Used") }
            static var debugOutput: String { String(localized: "internet.modem.debug_output", defaultValue: "Debug Output") }
            static var deleteApnProfile: String { String(localized: "internet.modem.delete_apn_profile", defaultValue: "Delete APN Profile") }
            static func deleteApnProfileFormatted<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "internet.modem.delete_apn_profile_formatted", defaultValue: "Delete APN profile \"\(p0)\"?")
            }
            static var deleteConfiguration: String { String(localized: "internet.modem.delete_configuration", defaultValue: "Delete Configuration") }
            static var deviceModel: String { String(localized: "internet.modem.device_model", defaultValue: "Device Model") }
            static var dialNumber: String { String(localized: "internet.modem.dial_number", defaultValue: "Dial Number") }
            static var dialProtocol: String { String(localized: "internet.modem.dial_protocol", defaultValue: "Dial Protocol") }
            static var dialingUsbCellularModem: String { String(localized: "internet.modem.dialing_usb_cellular_modem", defaultValue: "Dialing USB cellular modem") }
            static var disconnect: String { String(localized: "internet.modem.disconnect", defaultValue: "Disconnect") }
            static var disconnectCellular: String { String(localized: "internet.modem.disconnect_cellular", defaultValue: "Disconnect Cellular") }
            static var disconnectCurrentUsbModemConnection: String { String(localized: "internet.modem.disconnect_current_usb_modem_connection", defaultValue: "Disconnect the current USB modem connection?") }
            static var dualSimFailoverPolicy: String { String(localized: "internet.modem.dual_sim_failover_policy", defaultValue: "Dual-SIM Failover Policy") }
            static var emptyResponse: String { String(localized: "internet.modem.empty_response", defaultValue: "(Empty response)") }
            static var enableMonthlyPeriodicDataLimit: String { String(localized: "internet.modem.enable_monthly_periodic_data_limit", defaultValue: "Enable Monthly/Periodic Data Limit") }
            static var enableSimSlotFailover: String { String(localized: "internet.modem.enable_sim_slot_failover", defaultValue: "Enable SIM Slot Failover") }
            static var enterSimPinToUnlock: String { String(localized: "internet.modem.enter_sim_pin_to_unlock", defaultValue: "Enter SIM PIN to unlock") }
            static var flowStatisticsQuotaSettings: String { String(localized: "internet.modem.flow_statistics_quota_settings", defaultValue: "Flow Statistics & Quota Settings") }
            static var getDebugInfo: String { String(localized: "internet.modem.get_debug_info", defaultValue: "Get Debug Info") }
            static var hours: String { String(localized: "internet.modem.hours", defaultValue: "Hours") }
            static func hr<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "internet.modem.hr", defaultValue: "\(p0) hr")
            }
            static var incorrectPinVerifyTryAgain: String { String(localized: "internet.modem.incorrect_pin_verify_try_again", defaultValue: "Incorrect PIN. Verify and try again.") }
            static var insertSupportedUsbMobileBroadband: String { String(localized: "internet.modem.insert_supported_usb_mobile_broadband", defaultValue: "Insert a supported USB mobile broadband dongle or cellular modem, then refresh.") }
            static var ipType: String { String(localized: "internet.modem.ip_type", defaultValue: "IP Type") }
            static var manageConnectedUsbCellularModems: String { String(localized: "internet.modem.manage_connected_usb_cellular_modems", defaultValue: "Manage connected USB cellular modems and SIM dialing") }
            static func min<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "internet.modem.min", defaultValue: "\(p0) min")
            }
            static var modemInitializingTryAgainLater: String { String(localized: "internet.modem.modem_initializing_try_again_later", defaultValue: "Modem is initializing. Please try again later.") }
            static func modemRebootingEstimatedWaitS<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "internet.modem.modem_rebooting_estimated_wait_s", defaultValue: "Modem is rebooting; estimated wait: \(p0) s")
            }
            static var monthly: String { String(localized: "internet.modem.monthly", defaultValue: "Monthly") }
            static var moveSimSlotPriorityDown: String { String(localized: "internet.modem.move_sim_slot_priority_down", defaultValue: "Move SIM Slot Priority Down") }
            static var moveSimSlotPriorityUp: String { String(localized: "internet.modem.move_sim_slot_priority_up", defaultValue: "Move SIM Slot Priority Up") }
            static var noUsbModemDetected: String { String(localized: "internet.modem.no_usb_modem_detected", defaultValue: "No USB modem detected") }
            static func pinUnlockFailed<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "internet.modem.pin_unlock_failed", defaultValue: "PIN unlock failed [\(p0)]: \(p1)")
            }
            static var pleaseEnterAnAtCommand: String { String(localized: "internet.modem.please_enter_an_at_command", defaultValue: "Please enter an AT command.") }
            static var pleaseEnterTheSimPin: String { String(localized: "internet.modem.please_enter_the_sim_pin", defaultValue: "Please enter the SIM PIN.") }
            static var profileName: String { String(localized: "internet.modem.profile_name", defaultValue: "Profile Name") }
            static var quarterly: String { String(localized: "internet.modem.quarterly", defaultValue: "Quarterly") }
            static var quotaThreshold: String { String(localized: "internet.modem.quota_threshold", defaultValue: "Quota Threshold") }
            static var reset: String { String(localized: "internet.modem.reset", defaultValue: "Reset") }
            static var resetCycle: String { String(localized: "internet.modem.reset_cycle", defaultValue: "Reset Cycle") }
            static var resetDay: String { String(localized: "internet.modem.reset_day", defaultValue: "Reset Day") }
            static var resetHour: String { String(localized: "internet.modem.reset_hour", defaultValue: "Reset Hour") }
            static var resetMonth: String { String(localized: "internet.modem.reset_month", defaultValue: "Reset Month") }
            static var resetUsedTraffic: String { String(localized: "internet.modem.reset_used_traffic", defaultValue: "Reset Used Traffic") }
            static var resetWeekday: String { String(localized: "internet.modem.reset_weekday", defaultValue: "Reset Weekday") }
            static var resetsUsedDataCounterCurrent: String { String(localized: "internet.modem.resets_used_data_counter_current", defaultValue: "Resets the used data counter for the current SIM card. This cannot be undone.") }
            static var restartModem: String { String(localized: "internet.modem.restart_modem", defaultValue: "Restart Modem") }
            static var restartUsbModem: String { String(localized: "internet.modem.restart_usb_modem", defaultValue: "Restart USB Modem") }
            static var restartingModemWillTemporarilyDisconnect: String { String(localized: "internet.modem.restarting_modem_will_temporarily_disconnect", defaultValue: "Restarting the modem will temporarily disconnect cellular data for about 15–30 seconds.") }
            static var restoreTime: String { String(localized: "internet.modem.restore_time", defaultValue: "Restore Time") }
            static var saveSimSettings: String { String(localized: "internet.modem.save_sim_settings", defaultValue: "Save SIM Settings") }
            static var saveSimSwitchingPolicy: String { String(localized: "internet.modem.save_sim_switching_policy", defaultValue: "Save SIM Switching Policy") }
            static var saveTrafficSettings: String { String(localized: "internet.modem.save_traffic_settings", defaultValue: "Save Traffic Settings") }
            static var saveTrafficStatsToFlash: String { String(localized: "internet.modem.save_traffic_stats_to_flash", defaultValue: "Save Traffic Stats to Flash") }
            static var scheduledPreferredSlotRecovery: String { String(localized: "internet.modem.scheduled_preferred_slot_recovery", defaultValue: "Scheduled Preferred Slot Recovery") }
            static var sendAt: String { String(localized: "internet.modem.send_at", defaultValue: "Send AT") }
            static var simDialParametersSaved: String { String(localized: "internet.modem.sim_dial_parameters_saved", defaultValue: "SIM dial parameters saved") }
            static var simPinUnlocked: String { String(localized: "internet.modem.sim_pin_unlocked", defaultValue: "SIM PIN unlocked") }
            static var simSlot: String { String(localized: "internet.modem.sim_slot", defaultValue: "SIM Slot") }
            static func simSlotFormatted<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "internet.modem.sim_slot_formatted", defaultValue: "SIM Slot \(p0)")
            }
            static var simSlotSwitchingPolicyUpdated: String { String(localized: "internet.modem.sim_slot_switching_policy_updated", defaultValue: "SIM slot switching policy updated") }
            static func simSlotV2<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "internet.modem.sim_slot_v2", defaultValue: "#\(p0) · SIM Slot \(p1)")
            }
            static var slotPriorityHigherItemsHave: String { String(localized: "internet.modem.slot_priority_higher_items_have", defaultValue: "Slot Priority (higher items have higher priority)") }
            static var trafficLimitSettingsUpdated: String { String(localized: "internet.modem.traffic_limit_settings_updated", defaultValue: "Traffic limit settings updated") }
            static var trafficLimitThresholdMustInteger: String { String(localized: "internet.modem.traffic_limit_threshold_must_integer", defaultValue: "Traffic limit threshold must be an integer between 1 and 99999.") }
            static var unit: String { String(localized: "internet.modem.unit", defaultValue: "Unit") }
            static var unlockPin: String { String(localized: "internet.modem.unlock_pin", defaultValue: "Unlock PIN") }
            static var unsupportedOrUnknownAtCommand: String { String(localized: "internet.modem.unsupported_or_unknown_at_command", defaultValue: "Unsupported or unknown AT command.") }
            static var usbBus: String { String(localized: "internet.modem.usb_bus", defaultValue: "USB Bus") }
            static var usbCellularModem: String { String(localized: "internet.modem.usb_cellular_modem", defaultValue: "USB Cellular Modem") }
            static var usbCellularModemDisconnected: String { String(localized: "internet.modem.usb_cellular_modem_disconnected", defaultValue: "USB cellular modem disconnected") }
            static var usbModem: String { String(localized: "internet.modem.usb_modem", defaultValue: "USB Modem") }
            static var weekly: String { String(localized: "internet.modem.weekly", defaultValue: "Weekly") }
            static var yearly: String { String(localized: "internet.modem.yearly", defaultValue: "Yearly") }
        }

        enum MultiWAN {
            static var both: String { String(localized: "internet.multiwan.both", defaultValue: "Both") }
            static var checkCommand: String { String(localized: "internet.multiwan.check_command", defaultValue: "Check Command") }
            static var checkInterval: String { String(localized: "internet.multiwan.check_interval", defaultValue: "Check Interval") }
            static var checkMode: String { String(localized: "internet.multiwan.check_mode", defaultValue: "Check Mode") }
            static func checkModeFormatted<T0: CustomStringConvertible, T1: CustomStringConvertible, T2: CustomStringConvertible>(_ arg0: T0, _ arg1: T1, _ arg2: T2) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                let p2 = String(describing: arg2)
                return String(localized: "internet.multiwan.check_mode_formatted", defaultValue: "Check Mode: \(p0) · \(p1) · \(p2)")
            }
            static var checkProtocol: String { String(localized: "internet.multiwan.check_protocol", defaultValue: "Check Protocol") }
            static var configureFailoverPriorityLoadBalancing: String { String(localized: "internet.multiwan.configure_failover_priority_load_balancing", defaultValue: "Configure failover priority or load-balancing weights across multiple WAN links") }
            static func currentSensitivityS<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "internet.multiwan.current_sensitivity_s", defaultValue: "Current Sensitivity: \(p0) (\(p1) s)")
            }
            static var customizeConnectivityChecksFailover: String { String(localized: "internet.multiwan.customize_connectivity_checks_failover", defaultValue: "Customize connectivity checks and failover sensitivity per interface") }
            static var enableInterfaceTracking: String { String(localized: "internet.multiwan.enable_interface_tracking", defaultValue: "Enable Interface Tracking") }
            static var enableSslHttps: String { String(localized: "internet.multiwan.enable_ssl_https", defaultValue: "Enable SSL (HTTPS)") }
            static var enterLeast2ValidIpv4: String { String(localized: "internet.multiwan.enter_least_2_valid_ipv4", defaultValue: "Enter at least 2 valid IPv4 tracking addresses when IPv4 check is enabled.") }
            static var enterLeast2ValidIpv6: String { String(localized: "internet.multiwan.enter_least_2_valid_ipv6", defaultValue: "Enter at least 2 valid IPv6 tracking addresses when IPv6 check is enabled.") }
            static var enterpriseWifiAuthenticationFailedCheck: String { String(localized: "internet.multiwan.enterprise_wifi_authentication_failed_check", defaultValue: "Enterprise Wi-Fi authentication failed. Check your username and password.") }
            static var ethernetWan1: String { String(localized: "internet.multiwan.ethernet_wan_1", defaultValue: "Ethernet WAN 1") }
            static var failedConnectUpstreamWifi: String { String(localized: "internet.multiwan.failed_connect_upstream_wifi", defaultValue: "Failed to connect to upstream Wi-Fi.") }
            static func failedToCheckPortStatus<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "internet.multiwan.failed_to_check_port_status", defaultValue: "Failed to check port status: \(p0)")
            }
            static var failedToObtainIpAddress: String { String(localized: "internet.multiwan.failed_to_obtain_ip_address", defaultValue: "Failed to obtain IP address.") }
            static var failoverSensitivityOptions: String { String(localized: "internet.multiwan.failover_sensitivity_options", defaultValue: "Failover Sensitivity Options") }
            static var incorrectWifiPasswordCheckTry: String { String(localized: "internet.multiwan.incorrect_wifi_password_check_try", defaultValue: "Incorrect Wi-Fi password. Please check and try again.") }
            static var interfaceStatusTracking: String { String(localized: "internet.multiwan.interface_status_tracking", defaultValue: "Interface Status Tracking") }
            static func interfaceStatusTrackingFormatted<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "internet.multiwan.interface_status_tracking_formatted", defaultValue: "\(p0) — Interface Status Tracking")
            }
            static var ipv4OnlineOnlyIpv6Offline: String { String(localized: "internet.multiwan.ipv4_online_only_ipv6_offline", defaultValue: "IPv4 online only; IPv6 offline") }
            static var ipv6OnlineOnlyIpv4Offline: String { String(localized: "internet.multiwan.ipv6_online_only_ipv4_offline", defaultValue: "IPv6 online only; IPv4 offline") }
            static var lanSubnetConflictsUpstreamWifi: String { String(localized: "internet.multiwan.lan_subnet_conflicts_upstream_wifi", defaultValue: "LAN subnet conflicts with the upstream Wi-Fi subnet. Change the router's LAN subnet first.") }
            static var leastTwoInterfacesNonZero: String { String(localized: "internet.multiwan.least_two_interfaces_non_zero", defaultValue: "At least two interfaces with non-zero load weights are required for load balancing to take effect. Apply the current configuration anyway?") }
            static var loadBalancingTip: String { String(localized: "internet.multiwan.load_balancing_tip", defaultValue: "Load Balancing Tip") }
            static var loadWeight0ExcludesLoad: String { String(localized: "internet.multiwan.load_weight_0_excludes_load", defaultValue: "Load Weight (0 excludes from load balancing; at least 2 non-zero interfaces recommended)") }
            static var movePriorityDown: String { String(localized: "internet.multiwan.move_priority_down", defaultValue: "Move Priority Down") }
            static var movePriorityUp: String { String(localized: "internet.multiwan.move_priority_up", defaultValue: "Move Priority Up") }
            static var multiwanLoadBalancing: String { String(localized: "internet.multiwan.multiwan_load_balancing", defaultValue: "Multi-WAN Load Balancing") }
            static var multiwanLoadBalancingPolicyApplied: String { String(localized: "internet.multiwan.multiwan_load_balancing_policy_applied", defaultValue: "Multi-WAN load balancing policy applied") }
            static var n0Disabled: String { String(localized: "internet.multiwan.n_0_disabled", defaultValue: "0 (Disabled)") }
            static var noMultiWanInterfaceConfigs: String { String(localized: "internet.multiwan.no_multi_wan_interface_configs", defaultValue: "No multi-WAN interface configs") }
            static func optionalIpv4Address<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "internet.multiwan.optional_ipv4_address", defaultValue: "Optional IPv4 Address \(p0)")
            }
            static func optionalIpv6Address<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "internet.multiwan.optional_ipv6_address", defaultValue: "Optional IPv6 Address \(p0)")
            }
            static var physicalLinkOnlyInterfaceTracking: String { String(localized: "internet.multiwan.physical_link_only_interface_tracking", defaultValue: "Physical link only (interface tracking disabled)") }
            static var priorityOrderLowerNumberHigher: String { String(localized: "internet.multiwan.priority_order_lower_number_higher", defaultValue: "Priority Order (Lower number = higher priority)") }
            static func requiredIpv4Address<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "internet.multiwan.required_ipv4_address", defaultValue: "Required IPv4 Address \(p0)")
            }
            static func requiredIpv6Address<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "internet.multiwan.required_ipv6_address", defaultValue: "Required IPv6 Address \(p0)")
            }
            static func routerSwitchedReconnectUsingNew<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "internet.multiwan.router_switched_reconnect_using_new", defaultValue: "Router switched to \(p0). Please reconnect using the new IP address assigned by the upstream router.")
            }
            static var routerSwitchedWirelessExtenderRelay: String { String(localized: "internet.multiwan.router_switched_wireless_extender_relay", defaultValue: "Router switched to Wireless Extender (Relay) mode. If disconnected, join the upstream Wi-Fi and access the admin panel using the new IP assigned by the upstream router.") }
            static func sec<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "internet.multiwan.sec", defaultValue: "\(p0) sec")
            }
            static var selectUpstreamWifiNetworkJoin: String { String(localized: "internet.multiwan.select_upstream_wifi_network_join", defaultValue: "Please select an upstream Wi-Fi network to join.") }
            static var sensitivityLevel: String { String(localized: "internet.multiwan.sensitivity_level", defaultValue: "Sensitivity Level") }
            static var sensitivityOptions: String { String(localized: "internet.multiwan.sensitivity_options", defaultValue: "Sensitivity Options") }
            static var sensitivitySettingsUpdated: String { String(localized: "internet.multiwan.sensitivity_settings_updated", defaultValue: "Sensitivity settings updated") }
            static func stateTrackingSettingsSaved<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "internet.multiwan.state_tracking_settings_saved", defaultValue: "\(p0) state tracking settings saved")
            }
            static func switchApModeConfigureWan<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "internet.multiwan.switch_ap_mode_configure_wan", defaultValue: "To switch to AP mode, configure \(p0) as a WAN port and connect an Ethernet cable.")
            }
            static func switchFailed<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "internet.multiwan.switch_failed", defaultValue: "Switch failed [\(p0)]: \(p1)")
            }
            static func switchedRouterModeManagementAddress<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "internet.multiwan.switched_router_mode_management_address", defaultValue: "Switched to Router mode, management address: \(p0)")
            }
            static func switchedTo<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "internet.multiwan.switched_to", defaultValue: "Switched to \(p0)")
            }
            static var switchedToRouterMode: String { String(localized: "internet.multiwan.switched_to_router_mode", defaultValue: "Switched to Router mode") }
            static var trackIpv4AddressesFirst2: String { String(localized: "internet.multiwan.track_ipv4_addresses_first_2", defaultValue: "Track IPv4 Addresses (First 2 required)") }
            static var trackIpv6AddressesFirst2: String { String(localized: "internet.multiwan.track_ipv6_addresses_first_2", defaultValue: "Track IPv6 Addresses (First 2 required)") }
            static var unplugAnyEthernetCablesWan: String { String(localized: "internet.multiwan.unplug_any_ethernet_cables_wan", defaultValue: "Unplug any Ethernet cables from the WAN/LAN/USB ports before switching to Repeater/WDS mode.") }
            static var unplugEthernetAdapterCableUsb: String { String(localized: "internet.multiwan.unplug_ethernet_adapter_cable_usb", defaultValue: "Please unplug the Ethernet adapter cable from the USB WAN port.") }
            static func unplugEthernetCable<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "internet.multiwan.unplug_ethernet_cable", defaultValue: "Please unplug the Ethernet cable from \(p0).")
            }
            static var usbEthernet: String { String(localized: "internet.multiwan.usb_ethernet", defaultValue: "USB Ethernet") }
            static var weight: String { String(localized: "internet.multiwan.weight", defaultValue: "Weight") }
            static var youUsingClonedMacAddress: String { String(localized: "internet.multiwan.you_using_cloned_mac_address", defaultValue: "You are using a cloned MAC address. Restore the factory MAC address in Port/WAN settings before switching modes.") }
        }

        enum Repeater {
            static var authenticationFailedCheckWifiPassword: String { String(localized: "internet.repeater.authentication_failed_check_wifi_password", defaultValue: "Authentication failed: Please check your Wi-Fi password or enterprise credentials.") }
            static var autoHandleCaptivePortal: String { String(localized: "internet.repeater.auto_handle_captive_portal", defaultValue: "Auto-Handle Captive Portal") }
            static var autoScanReconnectSavedNetworks: String { String(localized: "internet.repeater.auto_scan_reconnect_saved_networks", defaultValue: "Auto-scan and reconnect to saved networks") }
            static var autoUnlocked: String { String(localized: "internet.repeater.auto_unlocked", defaultValue: "Auto (Unlocked)") }
            static var band: String { String(localized: "internet.repeater.band", defaultValue: "Band") }
            static func ch<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "internet.repeater.ch", defaultValue: " · Ch \(p0)")
            }
            static func channel<T0: CustomStringConvertible, T1: CustomStringConvertible, T2: CustomStringConvertible>(_ arg0: T0, _ arg1: T1, _ arg2: T2) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                let p2 = String(describing: arg2)
                return String(localized: "internet.repeater.channel", defaultValue: "\(p0) · Channel \(p1) · \(p2) ·")
            }
            static var cloneMac: String { String(localized: "internet.repeater.clone_mac", defaultValue: "Clone MAC") }
            static var connectToWifiRepeater: String { String(localized: "internet.repeater.connect_to_wifi_repeater", defaultValue: "Connect to Wi-Fi Repeater") }
            static var connectUpstreamWifiNetworkInternet: String { String(localized: "internet.repeater.connect_upstream_wifi_network_internet", defaultValue: "Connect to an upstream Wi-Fi network for internet access") }
            static var connectionFailedRetrying: String { String(localized: "internet.repeater.connection_failed_retrying", defaultValue: "Connection failed / Retrying") }
            static var currentFirmwareDoesNotSupport: String { String(localized: "internet.repeater.current_firmware_does_not_support", defaultValue: "Current firmware does not support 802.1X Enterprise (EAP) Wi-Fi repeater.") }
            static var currentFirmwareDoesNotSupport8021x: String { String(localized: "internet.repeater.current_firmware_does_not_support_802_1x", defaultValue: "Current firmware does not support 802.1X Enterprise (EAP) Wi-Fi Repeater. Cannot connect to this network.") }
            static func deleteSavedWifiItsPassword<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "internet.repeater.delete_saved_wifi_its_password", defaultValue: "Delete saved Wi-Fi \"\(p0)\" and its password?")
            }
            static var dfsChannel: String { String(localized: "internet.repeater.dfs_channel", defaultValue: "DFS Channel") }
            static var disconnectCurrentRepeater: String { String(localized: "internet.repeater.disconnect_current_repeater", defaultValue: "Disconnect Current Repeater") }
            static var disconnectingWillInterruptInternetAccess: String { String(localized: "internet.repeater.disconnecting_will_interrupt_internet_access", defaultValue: "Disconnecting will interrupt internet access via Wi-Fi Repeater.") }
            static var eapUnsupported: String { String(localized: "internet.repeater.eap_unsupported", defaultValue: "EAP Unsupported") }
            static var enableDfsChannelOccupancyAlert: String { String(localized: "internet.repeater.enable_dfs_channel_occupancy_alert", defaultValue: "Enable DFS Channel Occupancy Alert") }
            static var enterBareMode: String { String(localized: "internet.repeater.enter_bare_mode", defaultValue: "Enter Bare Mode") }
            static var everyReboot: String { String(localized: "internet.repeater.every_reboot", defaultValue: "Every Reboot") }
            static var exitBareMode: String { String(localized: "internet.repeater.exit_bare_mode", defaultValue: "Exit Bare Mode") }
            static var factoryDefault: String { String(localized: "internet.repeater.factory_default", defaultValue: "Factory Default") }
            static var forget: String { String(localized: "internet.repeater.forget", defaultValue: "Forget") }
            static var forgetNetwork: String { String(localized: "internet.repeater.forget_network", defaultValue: "Forget Network") }
            static var forgetSavedNetwork: String { String(localized: "internet.repeater.forget_saved_network", defaultValue: "Forget Saved Network") }
            static var generateRandom: String { String(localized: "internet.repeater.generate_random", defaultValue: "Generate Random") }
            static var initializing: String { String(localized: "internet.repeater.initializing", defaultValue: "Initializing") }
            static var ipv6HlOptional1255: String { String(localized: "internet.repeater.ipv6_hl_optional_1_255", defaultValue: "IPv6 HL (Optional, 1–255)") }
            static var lockBand: String { String(localized: "internet.repeater.lock_band", defaultValue: "Lock Band") }
            static func lockBssid<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "internet.repeater.lock_bssid", defaultValue: "Lock BSSID (\(p0))")
            }
            static var macAddressConflictDetectedTry: String { String(localized: "internet.repeater.mac_address_conflict_detected_try", defaultValue: "MAC address conflict detected. Try changing the repeater MAC mode.") }
            static var macAddressMode: String { String(localized: "internet.repeater.mac_address_mode", defaultValue: "MAC Address Mode") }
            static var mtuOptional5769200: String { String(localized: "internet.repeater.mtu_optional_576_9200", defaultValue: "MTU (Optional, 576–9200)") }
            static var n2g4Only: String { String(localized: "internet.repeater.n_2g4_only", defaultValue: "2.4 GHz Only") }
            static var n5gOnly: String { String(localized: "internet.repeater.n_5g_only", defaultValue: "5 GHz Only") }
            static var n8021xIdentity: String { String(localized: "internet.repeater.n_802_1x_identity", defaultValue: "802.1X Identity") }
            static var networkNameSsid: String { String(localized: "internet.repeater.network_name_ssid", defaultValue: "Network Name (SSID)") }
            static var noWifiNetworksFound: String { String(localized: "internet.repeater.no_wifi_networks_found", defaultValue: "No Wi-Fi Networks Found") }
            static var portalAuthRequired: String { String(localized: "internet.repeater.portal_auth_required", defaultValue: "Portal Auth Required") }
            static var randomMacAddress: String { String(localized: "internet.repeater.random_mac_address", defaultValue: "Random MAC Address") }
            static var rememberThisNetwork: String { String(localized: "internet.repeater.remember_this_network", defaultValue: "Remember This Network") }
            static func repeaterConnectionError<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "internet.repeater.repeater_connection_error", defaultValue: "Repeater connection error: \(p0)")
            }
            static var repeaterOptionsDfsNotice: String { String(localized: "internet.repeater.repeater_options_dfs_notice", defaultValue: "Repeater Options & DFS Notice") }
            static var resumingScan: String { String(localized: "internet.repeater.resuming_scan", defaultValue: "Resuming scan") }
            static var rotateDaily: String { String(localized: "internet.repeater.rotate_daily", defaultValue: "Rotate Daily") }
            static var rotationFrequency: String { String(localized: "internet.repeater.rotation_frequency", defaultValue: "Rotation Frequency") }
            static func rotationIntervalDays<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "internet.repeater.rotation_interval_days", defaultValue: "Rotation Interval: \(p0) days")
            }
            static var saveOptions: String { String(localized: "internet.repeater.save_options", defaultValue: "Save Options") }
            static var saved: String { String(localized: "internet.repeater.saved", defaultValue: "Saved") }
            static var savedNetworks: String { String(localized: "internet.repeater.saved_networks", defaultValue: "Saved Networks") }
            static var scanNearbyWifi: String { String(localized: "internet.repeater.scan_nearby_wifi", defaultValue: "Scan Nearby Wi-Fi") }
            static var scanningNearbyWifiNetworks: String { String(localized: "internet.repeater.scanning_nearby_wifi_networks", defaultValue: "Scanning nearby Wi-Fi networks...") }
            static var selectUpstreamWifiNetwork: String { String(localized: "internet.repeater.select_upstream_wifi_network", defaultValue: "Select Upstream Wi-Fi Network") }
            static var signalStrength: String { String(localized: "internet.repeater.signal_strength", defaultValue: "Signal Strength") }
            static var targetWifiNetworkNotFound: String { String(localized: "internet.repeater.target_wifi_network_not_found", defaultValue: "Target Wi-Fi network not found.") }
            static var thisTimeOnly: String { String(localized: "internet.repeater.this_time_only", defaultValue: "This Time Only") }
            static var ttlOptional1255: String { String(localized: "internet.repeater.ttl_optional_1_255", defaultValue: "TTL (Optional, 1–255)") }
            static var upstreamNetworkHasCaptivePortal: String { String(localized: "internet.repeater.upstream_network_has_captive_portal", defaultValue: "The upstream network has a Captive Portal. Switch to Non-Interference Auth Mode to complete web login.") }
            static var useDisguiseMode: String { String(localized: "internet.repeater.use_disguise_mode", defaultValue: "Use Disguise Mode") }
            static var wifiRepeater: String { String(localized: "internet.repeater.wifi_repeater", defaultValue: "Wi-Fi Repeater") }
        }

        enum Tethering {
            static var advancedSettingsTtlHlMtu: String { String(localized: "internet.tethering.advanced_settings_ttl_hl_mtu", defaultValue: "Advanced Settings (TTL / HL / MTU)") }
            static var connectPhoneViaUsbCable: String { String(localized: "internet.tethering.connect_phone_via_usb_cable", defaultValue: "Connect your phone via USB cable and enable Personal Hotspot / USB Tethering.") }
            static var disconnectCurrentUsbTetheringConnection: String { String(localized: "internet.tethering.disconnect_current_usb_tethering_connection", defaultValue: "Disconnect the current USB tethering connection?") }
            static var disconnectUsbTethering: String { String(localized: "internet.tethering.disconnect_usb_tethering", defaultValue: "Disconnect USB Tethering") }
            static var noUsbTetheringDeviceDetected: String { String(localized: "internet.tethering.no_usb_tethering_device_detected", defaultValue: "No USB tethering device detected") }
            static var shareMobileDataSmartphoneConnected: String { String(localized: "internet.tethering.share_mobile_data_smartphone_connected", defaultValue: "Share mobile data from a smartphone connected via USB") }
            static var sharedDevices: String { String(localized: "internet.tethering.shared_devices", defaultValue: "Shared Devices") }
        }
    }
}
