import Foundation

extension L10n {
    enum VPN {
        static func addedPolicyTunnel<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.added_policy_tunnel", defaultValue: "Added policy tunnel \"\(p0)\"")
        }
        static var advancedTunnelOptionsSaved: String { String(localized: "vpn.advanced_tunnel_options_saved", defaultValue: "Advanced tunnel options saved") }
        static var allClients: String { String(localized: "vpn.all_clients", defaultValue: "All Clients") }
        static var allDestinationAddresses: String { String(localized: "vpn.all_destination_addresses", defaultValue: "All Destination Addresses") }
        static var allowClientToClientAccess: String { String(localized: "vpn.allow_client_to_client_access", defaultValue: "Allow Client-to-Client Access") }
        static var allowLocalNetworkAccess: String { String(localized: "vpn.allow_local_network_access", defaultValue: "Allow Local Network Access") }
        static var allowOtherTrafficBypassVpn: String { String(localized: "vpn.allow_other_traffic_bypass_vpn", defaultValue: "Allow other traffic to bypass VPN") }
        static var byInterfaceVlan: String { String(localized: "vpn.by_interface_vlan", defaultValue: "By Interface / VLAN") }
        static var bypassVpnDirect: String { String(localized: "vpn.bypass_vpn_direct", defaultValue: "Bypass VPN (Direct)") }
        static var connectivityCheck: String { String(localized: "vpn.connectivity_check", defaultValue: "Connectivity Check") }
        static func deletedPolicyTunnel<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.deleted_policy_tunnel", defaultValue: "Deleted policy tunnel \"\(p0)\"")
        }
        static func domainCheckCompleteSucceededFailed<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
            let p0 = String(describing: arg0)
            let p1 = String(describing: arg1)
            return String(localized: "vpn.domain_check_complete_succeeded_failed", defaultValue: "Domain check complete: \(p0) succeeded, \(p1) failed")
        }
        static var enablePresharedkey: String { String(localized: "vpn.enable_presharedkey", defaultValue: "Enable PresharedKey") }
        static var endpointCannotBeEmpty: String { String(localized: "vpn.endpoint_cannot_be_empty", defaultValue: "Endpoint cannot be empty.") }
        static var enterValidRuleSubscriptionUrl: String { String(localized: "vpn.enter_valid_rule_subscription_url", defaultValue: "Please enter a valid rule subscription URL.") }
        static func errorCode<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
            let p0 = String(describing: arg0)
            let p1 = String(describing: arg1)
            return String(localized: "vpn.error_code", defaultValue: "\(p0) (error code \(p1))")
        }
        static var excludeSpecifiedDevicesMac: String { String(localized: "vpn.exclude_specified_devices_mac", defaultValue: "Exclude Specified Devices (MAC)") }
        static var excludeSpecifiedDomainsIps: String { String(localized: "vpn.exclude_specified_domains_ips", defaultValue: "Exclude Specified Domains / IPs") }
        static var failedExtractArchiveErrorCode: String { String(localized: "vpn.failed_extract_archive_error_code", defaultValue: "Failed to extract archive (error code 20001201).") }
        static func failedExtractConfigurationFileError<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.failed_extract_configuration_file_error", defaultValue: "Failed to extract configuration file (error code \(p0)).")
        }
        static func failedExtractOpenvpnConfigurationError<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.failed_extract_openvpn_configuration_error", defaultValue: "Failed to extract OpenVPN configuration (error code \(p0)).")
        }
        static func failedFetchOpenvpnProfileList<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.failed_fetch_openvpn_profile_list", defaultValue: "Failed to fetch OpenVPN profile list: \(p0)")
        }
        static func failedFetchWireguardProfileList<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.failed_fetch_wireguard_profile_list", defaultValue: "Failed to fetch WireGuard profile list: \(p0)")
        }
        static func failedLoadVpnPoliciesConnections<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.failed_load_vpn_policies_connections", defaultValue: "Failed to load VPN Policies & Connections: \(p0)")
        }
        static func failedLogProvider<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.failed_log_provider", defaultValue: "Failed to log in to provider: \(p0)")
        }
        static func failedSaveDefaultTrafficPolicy<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.failed_save_default_traffic_policy", defaultValue: "Failed to save default traffic policy: \(p0)")
        }
        static func failedToAddPolicyTunnel<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.failed_to_add_policy_tunnel", defaultValue: "Failed to add policy tunnel: \(p0)")
        }
        static func failedToClearCredentials<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.failed_to_clear_credentials", defaultValue: "Failed to clear credentials: \(p0)")
        }
        static func failedToConfirmImport<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.failed_to_confirm_import", defaultValue: "Failed to confirm import: \(p0)")
        }
        static func failedToConfirmOpenvpnImport<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.failed_to_confirm_openvpn_import", defaultValue: "Failed to confirm OpenVPN import: \(p0)")
        }
        static func failedToCreateGroup<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.failed_to_create_group", defaultValue: "Failed to create group: \(p0)")
        }
        static func failedToDeleteConfiguration<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.failed_to_delete_configuration", defaultValue: "Failed to delete configuration: \(p0)")
        }
        static func failedToDeletePolicyTunnel<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.failed_to_delete_policy_tunnel", defaultValue: "Failed to delete policy tunnel: \(p0)")
        }
        static func failedToFetchProviderConfig<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.failed_to_fetch_provider_config", defaultValue: "Failed to fetch provider config: \(p0)")
        }
        static func failedToGenerateKeys<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.failed_to_generate_keys", defaultValue: "Failed to generate keys: \(p0)")
        }
        static func failedToLoadOpenvpnClient<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.failed_to_load_openvpn_client", defaultValue: "Failed to load OpenVPN client: \(p0)")
        }
        static func failedToLoadWireguardClient<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.failed_to_load_wireguard_client", defaultValue: "Failed to load WireGuard client: \(p0)")
        }
        static func failedToReadLogs<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.failed_to_read_logs", defaultValue: "Failed to read logs: \(p0)")
        }
        static func failedToRenameConfig<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.failed_to_rename_config", defaultValue: "Failed to rename config: \(p0)")
        }
        static func failedToRenameGroup<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.failed_to_rename_group", defaultValue: "Failed to rename group: \(p0)")
        }
        static func failedToSaveTunnelOptions<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.failed_to_save_tunnel_options", defaultValue: "Failed to save tunnel options: \(p0)")
        }
        static func failedToSaveWireguardPeer<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.failed_to_save_wireguard_peer", defaultValue: "Failed to save WireGuard peer: \(p0)")
        }
        static func failedToSignOut<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.failed_to_sign_out", defaultValue: "Failed to sign out: \(p0)")
        }
        static func failedToStartVpnConnection<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.failed_to_start_vpn_connection", defaultValue: "Failed to start VPN connection: \(p0)")
        }
        static func failedToStopTunnel<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.failed_to_stop_tunnel", defaultValue: "Failed to stop tunnel: \(p0)")
        }
        static func failedToUpdatePolicyTunnel<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.failed_to_update_policy_tunnel", defaultValue: "Failed to update policy tunnel: \(p0)")
        }
        static func failedToUploadOpenvpnConfig<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.failed_to_upload_openvpn_config", defaultValue: "Failed to upload OpenVPN config: \(p0)")
        }
        static func failedToUploadWireguardConfig<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.failed_to_upload_wireguard_config", defaultValue: "Failed to upload WireGuard config: \(p0)")
        }
        static var globalKillSwitchEnabledBlock: String { String(localized: "vpn.global_kill_switch_enabled_block", defaultValue: "Global kill switch enabled (Block Non-VPN)") }
        static var groupConfigurationCleared: String { String(localized: "vpn.group_configuration_cleared", defaultValue: "Group configuration cleared") }
        static var groupCredentialsCleared: String { String(localized: "vpn.group_credentials_cleared", defaultValue: "Group credentials cleared") }
        static func groupNameAlreadyExists<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.group_name_already_exists", defaultValue: "Group name \"\(p0)\" already exists.")
        }
        static var groupNameCannotContainOr: String { String(localized: "vpn.group_name_cannot_contain_or", defaultValue: "Group name cannot contain \"~\" or \"..\".") }
        static var groupNameCannotEmptyWhitespace: String { String(localized: "vpn.group_name_cannot_empty_whitespace", defaultValue: "Group name cannot be empty or whitespace only.") }
        static var groupNameCannotExceed64: String { String(localized: "vpn.group_name_cannot_exceed_64", defaultValue: "Group name cannot exceed 64 bytes.") }
        static var groupNameCannotStartDot: String { String(localized: "vpn.group_name_cannot_start_dot", defaultValue: "Group name cannot start with a dot (.).") }
        static var groupNameUpdated: String { String(localized: "vpn.group_name_updated", defaultValue: "Group name updated") }
        static var invalidAddressIpv4FormatE: String { String(localized: "vpn.invalid_address_ipv4_format_e", defaultValue: "Invalid Address (IPv4) format (e.g., 10.0.0.2/32).") }
        static var invalidAddressIpv6FormatE: String { String(localized: "vpn.invalid_address_ipv6_format_e", defaultValue: "Invalid Address (IPv6) format (e.g., fd00::2/128).") }
        static func invalidAllowedipsFormat<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.invalid_allowedips_format", defaultValue: "Invalid AllowedIPs format: \(p0)")
        }
        static func invalidAmneziawgParameterFormat<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.invalid_amneziawg_parameter_format", defaultValue: "Invalid AmneziaWG parameter format: \(p0)")
        }
        static func invalidDnsAddressFormat<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.invalid_dns_address_format", defaultValue: "Invalid DNS address format: \(p0)")
        }
        static var invalidKeyFormatErrorCode: String { String(localized: "vpn.invalid_key_format_error_code", defaultValue: "Invalid key format (error code 20001206).") }
        static var invalidPrivateKeyFormatContent: String { String(localized: "vpn.invalid_private_key_format_content", defaultValue: "Invalid private key format or content (error 20001024).") }
        static func invalidRangeForAllowed<T0: CustomStringConvertible, T1: CustomStringConvertible, T2: CustomStringConvertible>(_ arg0: T0, _ arg1: T1, _ arg2: T2) -> String {
            let p0 = String(describing: arg0)
            let p1 = String(describing: arg1)
            let p2 = String(describing: arg2)
            return String(localized: "vpn.invalid_range_for_allowed", defaultValue: "Invalid range for \(p0) (allowed: \(p1)–\(p2)).")
        }
        static func invalidSignatureFormatExamplesB<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.invalid_signature_format_examples_b", defaultValue: "Invalid signature format for \(p0) (examples: <b 0x1234>, <r 16>, <t>).")
        }
        static func invalidValueForAllowed<T0: CustomStringConvertible, T1: CustomStringConvertible, T2: CustomStringConvertible>(_ arg0: T0, _ arg1: T1, _ arg2: T2) -> String {
            let p0 = String(describing: arg0)
            let p1 = String(describing: arg1)
            let p2 = String(describing: arg2)
            return String(localized: "vpn.invalid_value_for_allowed", defaultValue: "Invalid value for \(p0) (allowed: \(p1)–\(p2)).")
        }
        static var ipMasquerading: String { String(localized: "vpn.ip_masquerading", defaultValue: "IP Masquerading") }
        static var jminCannotGreaterThanJmax: String { String(localized: "vpn.jmin_cannot_greater_than_jmax", defaultValue: "Jmin cannot be greater than Jmax.") }
        static var listenPort: String { String(localized: "vpn.listen_port", defaultValue: "Listen Port") }
        static var listenportMustBetween165535: String { String(localized: "vpn.listenport_must_between_1_65535", defaultValue: "ListenPort must be between 1 and 65535.") }
        static func maximumPolicyTunnelLimitReached<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.maximum_policy_tunnel_limit_reached", defaultValue: "Maximum policy tunnel limit reached (\(p0)).")
        }
        static func mtuMust0AutoBetween<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
            let p0 = String(describing: arg0)
            let p1 = String(describing: arg1)
            return String(localized: "vpn.mtu_must_0_auto_between", defaultValue: "MTU must be 0 (auto) or between \(p0) and \(p1).")
        }
        static func mtuMustBeBetweenAnd<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
            let p0 = String(describing: arg0)
            let p1 = String(describing: arg1)
            return String(localized: "vpn.mtu_must_be_between_and", defaultValue: "MTU must be between \(p0) and \(p1).")
        }
        static var mtuOptional6865535: String { String(localized: "vpn.mtu_optional_68_65535", defaultValue: "MTU (Optional, 68–65535)") }
        static func mustBeAValidInteger<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.must_be_a_valid_integer", defaultValue: "\(p0) must be a valid integer.")
        }
        static var n44CharacterBase64PrivateKey: String { String(localized: "vpn.n_44_character_base64_private_key", defaultValue: "44-character Base64 private key") }
        static func onlineDomainCheckFailed<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.online_domain_check_failed", defaultValue: "Online domain check failed: \(p0)")
        }
        static var openvpnGroupCreated: String { String(localized: "vpn.openvpn_group_created", defaultValue: "OpenVPN group created") }
        static var openvpnGroupDeleted: String { String(localized: "vpn.openvpn_group_deleted", defaultValue: "OpenVPN group deleted") }
        static var openvpnGroupSettingsUpdated: String { String(localized: "vpn.openvpn_group_settings_updated", defaultValue: "OpenVPN group settings updated") }
        static var openvpnProfileDeleted: String { String(localized: "vpn.openvpn_profile_deleted", defaultValue: "OpenVPN profile deleted") }
        static var openvpnProfileImported: String { String(localized: "vpn.openvpn_profile_imported", defaultValue: "OpenVPN profile imported") }
        static var persistentkeepaliveMustBetween165535: String { String(localized: "vpn.persistentkeepalive_must_between_1_65535", defaultValue: "PersistentKeepalive must be between 1 and 65535.") }
        static var persistentkeepaliveSecOptional: String { String(localized: "vpn.persistentkeepalive_sec_optional", defaultValue: "PersistentKeepalive (sec, optional)") }
        static var policyTunnelSettingsApplied: String { String(localized: "vpn.policy_tunnel_settings_applied", defaultValue: "Policy tunnel settings applied") }
        static var portConnectivityCheck: String { String(localized: "vpn.port_connectivity_check", defaultValue: "Port Connectivity Check") }
        static var presharedkeyMustValid44Character: String { String(localized: "vpn.presharedkey_must_valid_44_character", defaultValue: "PresharedKey must be a valid 44-character Base64 key.") }
        static var privatekeyMustValid44Character: String { String(localized: "vpn.privatekey_must_valid_44_character", defaultValue: "PrivateKey must be a valid 44-character Base64 WireGuard key.") }
        static func profileNameAlreadyExists<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.profile_name_already_exists", defaultValue: "Profile name \"\(p0)\" already exists.")
        }
        static var profileNameCannotContainOr: String { String(localized: "vpn.profile_name_cannot_contain_or", defaultValue: "Profile name cannot contain \"~\" or \"..\".") }
        static var profileNameCannotEmptyWhitespace: String { String(localized: "vpn.profile_name_cannot_empty_whitespace", defaultValue: "Profile name cannot be empty or whitespace only.") }
        static var profileNameCannotExceed64: String { String(localized: "vpn.profile_name_cannot_exceed_64", defaultValue: "Profile name cannot exceed 64 bytes.") }
        static var profileNameCannotStartPeriod: String { String(localized: "vpn.profile_name_cannot_start_period", defaultValue: "Profile name cannot start with a period (.).") }
        static var profileNameUpdated: String { String(localized: "vpn.profile_name_updated", defaultValue: "Profile name updated") }
        static var providerAccountLinked: String { String(localized: "vpn.provider_account_linked", defaultValue: "Provider Account Linked") }
        static var providerConfigurationSynced: String { String(localized: "vpn.provider_configuration_synced", defaultValue: "Provider configuration synced") }
        static var publickeyMustValid44Character: String { String(localized: "vpn.publickey_must_valid_44_character", defaultValue: "PublicKey must be a valid 44-character Base64 WireGuard key.") }
        static var receivedRx: String { String(localized: "vpn.received_rx", defaultValue: "Received (RX)") }
        static var sentTx: String { String(localized: "vpn.sent_tx", defaultValue: "Sent (TX)") }
        static var serverOptions: String { String(localized: "vpn.server_options", defaultValue: "Server Options") }
        static var signedOutOfProviderAccount: String { String(localized: "vpn.signed_out_of_provider_account", defaultValue: "Signed out of provider account") }
        static var specifiedDevicesMac: String { String(localized: "vpn.specified_devices_mac", defaultValue: "Specified Devices (MAC)") }
        static var specifiedDomainsIpsOnly: String { String(localized: "vpn.specified_domains_ips_only", defaultValue: "Specified Domains / IPs Only") }
        static var startServer: String { String(localized: "vpn.start_server", defaultValue: "Start Server") }
        static var starting: String { String(localized: "vpn.starting", defaultValue: "Starting...") }
        static var staticRoutes: String { String(localized: "vpn.static_routes", defaultValue: "Static Routes") }
        static var statusTrafficStatistics: String { String(localized: "vpn.status_traffic_statistics", defaultValue: "Status & Traffic Statistics") }
        static var stopServer: String { String(localized: "vpn.stop_server", defaultValue: "Stop Server") }
        static func tapS2sOperationFailed<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.tap_s2s_operation_failed", defaultValue: "TAP-S2S operation failed: \(p0)")
        }
        static var tapS2sTurnedOff: String { String(localized: "vpn.tap_s2s_turned_off", defaultValue: "TAP-S2S turned off") }
        static var tapS2sTurnedOn: String { String(localized: "vpn.tap_s2s_turned_on", defaultValue: "TAP-S2S turned on") }
        static func tunnelIp<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.tunnel_ip", defaultValue: "Tunnel IP: \(p0)")
        }
        static var tunnelLacksUciConfigId: String { String(localized: "vpn.tunnel_lacks_uci_config_id", defaultValue: "This tunnel lacks a UCI config ID and cannot be reordered.") }
        static func tunnelNameAlreadyExistsChoose<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.tunnel_name_already_exists_choose", defaultValue: "Tunnel name \"\(p0)\" already exists. Please choose another name.")
        }
        static var tunnelNameCannotContainOr: String { String(localized: "vpn.tunnel_name_cannot_contain_or", defaultValue: "Tunnel name cannot contain ~ or \"..\".") }
        static var tunnelNameCannotEmptyContain: String { String(localized: "vpn.tunnel_name_cannot_empty_contain", defaultValue: "Tunnel name cannot be empty or contain only whitespace.") }
        static var tunnelNameCannotExceed64: String { String(localized: "vpn.tunnel_name_cannot_exceed_64", defaultValue: "Tunnel name cannot exceed 64 bytes.") }
        static var tunnelNameCannotStartDot: String { String(localized: "vpn.tunnel_name_cannot_start_dot", defaultValue: "Tunnel name cannot start with a dot (.).") }
        static var tunnelPriorityUpdated: String { String(localized: "vpn.tunnel_priority_updated", defaultValue: "Tunnel priority updated") }
        static var unknownVpnPage: String { String(localized: "vpn.unknown_vpn_page", defaultValue: "Unknown VPN Page") }
        static func unsupportedAmneziawgParameterKey<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "vpn.unsupported_amneziawg_parameter_key", defaultValue: "Unsupported AmneziaWG parameter key: \(p0)")
        }
        static var uploadedConfigFileExceedsSize: String { String(localized: "vpn.uploaded_config_file_exceeds_size", defaultValue: "Uploaded config file exceeds the size limit (error 20001219).") }
        static var uploadedConfigFileTooLarge: String { String(localized: "vpn.uploaded_config_file_too_large", defaultValue: "Uploaded config file is too large and exceeds router limit (error 20001219).") }
        static var viewLogs: String { String(localized: "vpn.view_logs", defaultValue: "View Logs") }
        static var vpnConnectionInitiated: String { String(localized: "vpn.vpn_connection_initiated", defaultValue: "VPN connection initiated") }
        static var vpnTunnelDisconnected: String { String(localized: "vpn.vpn_tunnel_disconnected", defaultValue: "VPN tunnel disconnected") }
        static var wireguardGroupCreated: String { String(localized: "vpn.wireguard_group_created", defaultValue: "WireGuard group created") }
        static var wireguardGroupDeleted: String { String(localized: "vpn.wireguard_group_deleted", defaultValue: "WireGuard group deleted") }
        static var wireguardNodeAdded: String { String(localized: "vpn.wireguard_node_added", defaultValue: "WireGuard node added") }
        static var wireguardNodeDeleted: String { String(localized: "vpn.wireguard_node_deleted", defaultValue: "WireGuard node deleted") }
        static var wireguardPeerUpdated: String { String(localized: "vpn.wireguard_peer_updated", defaultValue: "WireGuard peer updated") }
        static var wireguardProfileImported: String { String(localized: "vpn.wireguard_profile_imported", defaultValue: "WireGuard profile imported") }

        enum Client {
            static var accountAuthUsernamePassword: String { String(localized: "vpn.client.account_auth_username_password", defaultValue: "Account Auth (Username / Password)") }
            static var accountBound: String { String(localized: "vpn.client.account_bound", defaultValue: "Account Bound") }
            static var accountToken: String { String(localized: "vpn.client.account_token", defaultValue: "Account / Token") }
            static var addNodeManually: String { String(localized: "vpn.client.add_node_manually", defaultValue: "Add Node Manually") }
            static var addWireguardPeer: String { String(localized: "vpn.client.add_wireguard_peer", defaultValue: "Add WireGuard Peer") }
            static var addressIpv6CidrOptional: String { String(localized: "vpn.client.address_ipv6_cidr_optional", defaultValue: "Address (IPv6 CIDR, optional)") }
            static var amneziawgObfuscationParametersOptional: String { String(localized: "vpn.client.amneziawg_obfuscation_parameters_optional", defaultValue: "AmneziaWG Obfuscation Parameters (Optional)") }
            static var authenticationCredentialsRequiredEnterThem: String { String(localized: "vpn.client.authentication_credentials_required_enter_them", defaultValue: "Authentication credentials required. Enter them to confirm import.") }
            static var binding: String { String(localized: "vpn.client.binding", defaultValue: "Binding...") }
            static var clearAllOpenvpnProfilesGroup: String { String(localized: "vpn.client.clear_all_openvpn_profiles_group", defaultValue: "Clear all OpenVPN profiles in this group?") }
            static var clearAllPeersGroup: String { String(localized: "vpn.client.clear_all_peers_group", defaultValue: "Clear all peers in this group?") }
            static var clearAuthenticationCredentials: String { String(localized: "vpn.client.clear_authentication_credentials", defaultValue: "Clear authentication credentials?") }
            static func configFiles<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.client.config_files", defaultValue: "Config Files — \(p0)")
            }
            static var conflictingProfileNamesDetectedImporting: String { String(localized: "vpn.client.conflicting_profile_names_detected_importing", defaultValue: "Conflicting profile names detected. Importing will overwrite or skip conflicting items.") }
            static var copyEndpoint: String { String(localized: "vpn.client.copy_endpoint", defaultValue: "Copy Endpoint") }
            static var copyServerAddress: String { String(localized: "vpn.client.copy_server_address", defaultValue: "Copy Server Address") }
            static var deleteOpenvpnGroup: String { String(localized: "vpn.client.delete_openvpn_group", defaultValue: "Delete OpenVPN group?") }
            static var deleteOpenvpnProfile: String { String(localized: "vpn.client.delete_openvpn_profile", defaultValue: "Delete OpenVPN profile?") }
            static var deletePeer: String { String(localized: "vpn.client.delete_peer", defaultValue: "Delete peer?") }
            static var deleteWireguardGroup: String { String(localized: "vpn.client.delete_wireguard_group", defaultValue: "Delete WireGuard group?") }
            static var dnsOptionalCommaSeparated: String { String(localized: "vpn.client.dns_optional_comma_separated", defaultValue: "DNS (Optional, comma-separated)") }
            static var editCredentials: String { String(localized: "vpn.client.edit_credentials", defaultValue: "Edit Credentials") }
            static var editWireguardPeer: String { String(localized: "vpn.client.edit_wireguard_peer", defaultValue: "Edit WireGuard Peer") }
            static func failed<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.client.failed", defaultValue: "Failed: \(p0)")
            }
            static func failedToSelectFile<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.client.failed_to_select_file", defaultValue: "Failed to select file: \(p0)")
            }
            static var fetchConfigurationUsingThirdParty: String { String(localized: "vpn.client.fetch_configuration_using_third_party", defaultValue: "Fetch configuration using third-party wg-client API") }
            static func fileVerificationPassedFailed<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "vpn.client.file_verification_passed_failed", defaultValue: "File verification: \(p0) passed, \(p1) failed")
            }
            static var generateKeyPair: String { String(localized: "vpn.client.generate_key_pair", defaultValue: "Generate Key Pair") }
            static var generating: String { String(localized: "vpn.client.generating", defaultValue: "Generating...") }
            static var importLabel: String { String(localized: "vpn.client.import", defaultValue: "Import") }
            static var importing: String { String(localized: "vpn.client.importing", defaultValue: "Importing...") }
            static var interfaceConfiguration: String { String(localized: "vpn.client.interface_configuration", defaultValue: "[Interface] Configuration") }
            static var listenportOptional165535: String { String(localized: "vpn.client.listenport_optional_1_65535", defaultValue: "ListenPort (Optional, 1–65535)") }
            static var loadingOpenvpnClientSettings: String { String(localized: "vpn.client.loading_openvpn_client_settings", defaultValue: "Loading OpenVPN client settings...") }
            static var loadingWireguardClientSettings: String { String(localized: "vpn.client.loading_wireguard_client_settings", defaultValue: "Loading WireGuard client settings...") }
            static var localPublicKey: String { String(localized: "vpn.client.local_public_key", defaultValue: "Local Public Key") }
            static var n44CharacterBase64PresharedKey: String { String(localized: "vpn.client.n_44_character_base64_preshared_key", defaultValue: "44-character Base64 preshared key") }
            static var newCustomGroup: String { String(localized: "vpn.client.new_custom_group", defaultValue: "New Custom Group") }
            static var newOpenvpnGroup: String { String(localized: "vpn.client.new_openvpn_group", defaultValue: "New OpenVPN Group") }
            static var newWireguardGroup: String { String(localized: "vpn.client.new_wireguard_group", defaultValue: "New WireGuard Group") }
            static var noMatchingConfigFilesFound: String { String(localized: "vpn.client.no_matching_config_files_found", defaultValue: "No matching config files found") }
            static var noMatchingNodesFound: String { String(localized: "vpn.client.no_matching_nodes_found", defaultValue: "No matching nodes found") }
            static var noNodeConfigsGroup: String { String(localized: "vpn.client.no_node_configs_group", defaultValue: "No node configs in this group") }
            static var noOpenvpnConfigFilesGroup: String { String(localized: "vpn.client.no_openvpn_config_files_group", defaultValue: "No OpenVPN config files in this group") }
            static var noOpenvpnGroups: String { String(localized: "vpn.client.no_openvpn_groups", defaultValue: "No OpenVPN groups.") }
            static var noWireguardGroupsCreateGroup: String { String(localized: "vpn.client.no_wireguard_groups_create_group", defaultValue: "No WireGuard groups. Create a group first.") }
            static func nodeList<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.client.node_list", defaultValue: "Node List — \(p0)")
            }
            static var openvpnCredentials: String { String(localized: "vpn.client.openvpn_credentials", defaultValue: "OpenVPN Credentials") }
            static var openvpnProfileGroups: String { String(localized: "vpn.client.openvpn_profile_groups", defaultValue: "OpenVPN Profile Groups") }
            static func operatingMode<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.client.operating_mode", defaultValue: "Operating Mode: \(p0)")
            }
            static var parseFillFromIniAbove: String { String(localized: "vpn.client.parse_fill_from_ini_above", defaultValue: "Parse & Fill from INI Above") }
            static var passwordIfRequired: String { String(localized: "vpn.client.password_if_required", defaultValue: "Password (if required)") }
            static var peerConfiguration: String { String(localized: "vpn.client.peer_configuration", defaultValue: "[Peer] Configuration") }
            static var peerName: String { String(localized: "vpn.client.peer_name", defaultValue: "Peer Name") }
            static var peerNameQuickIniParser: String { String(localized: "vpn.client.peer_name_quick_ini_parser", defaultValue: "Peer Name & Quick INI Parser") }
            static var permanentlyDeletesGroupAllNode: String { String(localized: "vpn.client.permanently_deletes_group_all_node", defaultValue: "Permanently deletes this group and all node configs inside it.") }
            static var privateKeyPassphraseAskpass: String { String(localized: "vpn.client.private_key_passphrase_askpass", defaultValue: "Private Key Passphrase (Askpass)") }
            static var privatekey44CharBase64: String { String(localized: "vpn.client.privatekey_44_char_base64", defaultValue: "PrivateKey (44-char Base64)") }
            static func providerAccount<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.client.provider_account", defaultValue: "\(p0) Provider Account")
            }
            static var publickeyPeerPublicKey44: String { String(localized: "vpn.client.publickey_peer_public_key_44", defaultValue: "PublicKey (Peer public key, 44-char Base64)") }
            static func remainingAvailableServerNodeConfig<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.client.remaining_available_server_node_config", defaultValue: "Remaining available server node/config capacity: \(p0)")
            }
            static var renameGroup: String { String(localized: "vpn.client.rename_group", defaultValue: "Rename Group") }
            static var renameOpenvpnConfig: String { String(localized: "vpn.client.rename_openvpn_config", defaultValue: "Rename OpenVPN Config") }
            static var searchNodeNameEndpointAddress: String { String(localized: "vpn.client.search_node_name_endpoint_address", defaultValue: "Search node name, endpoint, or address...") }
            static var searchProfileNameServerAddress: String { String(localized: "vpn.client.search_profile_name_server_address", defaultValue: "Search profile name or server address...") }
            static var signOut: String { String(localized: "vpn.client.sign_out", defaultValue: "Sign Out") }
            static var signOutOfProviderAccount: String { String(localized: "vpn.client.sign_out_of_provider_account", defaultValue: "Sign out of provider account?") }
            static var supportsImportingConfZipTar: String { String(localized: "vpn.client.supports_importing_conf_zip_tar", defaultValue: "Supports importing .conf / .zip / .tar / .gz / .txt files or entering INI config manually") }
            static var supportsImportingOvpnConfArchives: String { String(localized: "vpn.client.supports_importing_ovpn_conf_archives", defaultValue: "Supports importing .ovpn / .conf / archives, with automatic handling for private key passphrases (needinfo) and account auth (needauth)") }
            static var syncNodeSettings: String { String(localized: "vpn.client.sync_node_settings", defaultValue: "Sync Node Settings") }
            static var syncNodesUsingWgClient: String { String(localized: "vpn.client.sync_nodes_using_wg_client", defaultValue: "Sync nodes using wg_client provider API") }
            static var uploadConfigFile: String { String(localized: "vpn.client.upload_config_file", defaultValue: "Upload Config File") }
            static var uploadOvpnArchive: String { String(localized: "vpn.client.upload_ovpn_archive", defaultValue: "Upload .ovpn / Archive") }
            static var uploadingAndVerifying: String { String(localized: "vpn.client.uploading_and_verifying", defaultValue: "Uploading and verifying...") }
            static var wireguardProfileGroups: String { String(localized: "vpn.client.wireguard_profile_groups", defaultValue: "WireGuard Profile Groups") }
        }

        enum Dashboard {
            static var addMacManuallyAaBb: String { String(localized: "vpn.dashboard.add_mac_manually_aa_bb", defaultValue: "Add MAC Manually (AA:BB:CC:DD:EE:FF)") }
            static var addPolicyTunnel: String { String(localized: "vpn.dashboard.add_policy_tunnel", defaultValue: "Add Policy Tunnel") }
            static var adjustPolicyPriority: String { String(localized: "vpn.dashboard.adjust_policy_priority", defaultValue: "Adjust Policy Priority") }
            static var advancedOptions: String { String(localized: "vpn.dashboard.advanced_options", defaultValue: "Advanced Options") }
            static var advancedTunnelOptions: String { String(localized: "vpn.dashboard.advanced_tunnel_options", defaultValue: "Advanced Tunnel Options") }
            static func advancedTunnelOptionsFormatted<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.dashboard.advanced_tunnel_options_formatted", defaultValue: "Advanced Tunnel Options — \(p0)")
            }
            static func afterDeletingPolicyTunnelMatching<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.dashboard.after_deleting_policy_tunnel_matching", defaultValue: "After deleting policy tunnel \"\(p0)\", matching traffic will fall back to the default routing policy.")
            }
            static var allTargets: String { String(localized: "vpn.dashboard.all_targets", defaultValue: "All Targets") }
            static var allTrafficNotMatchingPolicy: String { String(localized: "vpn.dashboard.all_traffic_not_matching_policy", defaultValue: "All traffic not matching the policy tunnels above will be dropped to prevent plaintext leaks.") }
            static var allowAccessRouterLocalNetwork: String { String(localized: "vpn.dashboard.allow_access_router_local_network", defaultValue: "Allow Access to Router Local Network") }
            static var allowNonVpnTraffic: String { String(localized: "vpn.dashboard.allow_non_vpn_traffic", defaultValue: "Allow Non-VPN Traffic") }
            static var allowNonVpnTrafficDirect: String { String(localized: "vpn.dashboard.allow_non_vpn_traffic_direct", defaultValue: "Allow Non-VPN Traffic (Direct)") }
            static var availableOpenvpnGroups: String { String(localized: "vpn.dashboard.available_openvpn_groups", defaultValue: "Available OpenVPN Groups") }
            static var availableSourceInterfaces: String { String(localized: "vpn.dashboard.available_source_interfaces", defaultValue: "Available Source Interfaces") }
            static var availableWireguardGroups: String { String(localized: "vpn.dashboard.available_wireguard_groups", defaultValue: "Available WireGuard Groups") }
            static var blockAllNonVpnTraffic: String { String(localized: "vpn.dashboard.block_all_non_vpn_traffic", defaultValue: "Block All Non-VPN Traffic (Global Kill Switch)") }
            static var blockNonVpnTraffic: String { String(localized: "vpn.dashboard.block_non_vpn_traffic", defaultValue: "Block Non-VPN Traffic") }
            static func checkResultValidFailed<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "vpn.dashboard.check_result_valid_failed", defaultValue: "Check Result: \(p0) valid, \(p1) failed")
            }
            static var checkValidity: String { String(localized: "vpn.dashboard.check_validity", defaultValue: "Check Validity") }
            static var configureOpenvpn: String { String(localized: "vpn.dashboard.configure_openvpn", defaultValue: "Configure OpenVPN") }
            static var configureWireguard: String { String(localized: "vpn.dashboard.configure_wireguard", defaultValue: "Configure WireGuard") }
            static var createPolicyTunnel: String { String(localized: "vpn.dashboard.create_policy_tunnel", defaultValue: "Create Policy Tunnel") }
            static var deletePolicyTunnel: String { String(localized: "vpn.dashboard.delete_policy_tunnel", defaultValue: "Delete policy tunnel?") }
            static var destinationFilter: String { String(localized: "vpn.dashboard.destination_filter", defaultValue: "Destination Filter") }
            static var devicesTargetsNotMatchingPolicy: String { String(localized: "vpn.dashboard.devices_targets_not_matching_policy", defaultValue: "Devices or targets not matching the policy tunnels above will route directly through the WAN.") }
            static var disconnect: String { String(localized: "vpn.dashboard.disconnect", defaultValue: "Disconnect") }
            static var dragRowsUseRightArrow: String { String(localized: "vpn.dashboard.drag_rows_use_right_arrow", defaultValue: "Drag rows or use the right arrow buttons to adjust tunnel priority (top has highest priority).") }
            static var editPolicyTunnel: String { String(localized: "vpn.dashboard.edit_policy_tunnel", defaultValue: "Edit Policy Tunnel") }
            static var editRule: String { String(localized: "vpn.dashboard.edit_rule", defaultValue: "Edit Rule") }
            static var enableKillSwitch: String { String(localized: "vpn.dashboard.enable_kill_switch", defaultValue: "Enable Kill Switch?") }
            static var enterDomainsIpsCidrsSeparated: String { String(localized: "vpn.dashboard.enter_domains_ips_cidrs_separated", defaultValue: "Enter domains, IPs, or CIDRs separated by newlines or commas (e.g., google.com, 192.168.10.0/24).") }
            static var excludeSubscriptionDomains: String { String(localized: "vpn.dashboard.exclude_subscription_domains", defaultValue: "Exclude Subscription Domains") }
            static func excludedDevices<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.dashboard.excluded_devices", defaultValue: "\(p0) excluded devices")
            }
            static func excludedDomainsIps<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.dashboard.excluded_domains_ips", defaultValue: "Excluded domains/IPs (\(p0))")
            }
            static var filterLogKeywords: String { String(localized: "vpn.dashboard.filter_log_keywords", defaultValue: "Filter log keywords...") }
            static var globalVpnActive: String { String(localized: "vpn.dashboard.global_vpn_active", defaultValue: "Global VPN Active") }
            static var globalVpnStatus: String { String(localized: "vpn.dashboard.global_vpn_status", defaultValue: "Global VPN Status") }
            static var goToClients: String { String(localized: "vpn.dashboard.go_to_clients", defaultValue: "Go to Clients") }
            static func groups<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.dashboard.groups", defaultValue: "\(p0) groups")
            }
            static var interfaceNoneSelected: String { String(localized: "vpn.dashboard.interface_none_selected", defaultValue: "Interface (None Selected)") }
            static var killSwitchBlockNonVpn: String { String(localized: "vpn.dashboard.kill_switch_block_non_vpn", defaultValue: "Kill Switch (Block Non-VPN Traffic)") }
            static var loadingVpnPoliciesConnections: String { String(localized: "vpn.dashboard.loading_vpn_policies_connections", defaultValue: "Loading VPN Policies & Connections...") }
            static var logModule: String { String(localized: "vpn.dashboard.log_module", defaultValue: "Log Module") }
            static var manualEntry: String { String(localized: "vpn.dashboard.manual_entry", defaultValue: "Manual Entry") }
            static var matchMode: String { String(localized: "vpn.dashboard.match_mode", defaultValue: "Match Mode") }
            static var moveTunnelPriorityDown: String { String(localized: "vpn.dashboard.move_tunnel_priority_down", defaultValue: "Move Tunnel Priority Down") }
            static var moveTunnelPriorityUp: String { String(localized: "vpn.dashboard.move_tunnel_priority_up", defaultValue: "Move Tunnel Priority Up") }
            static var mtuBlank0AutoRange: String { String(localized: "vpn.dashboard.mtu_blank_0_auto_range", defaultValue: "MTU (Blank or 0 for auto, range 68–65535)") }
            static var mtuMust0Auto68: String { String(localized: "vpn.dashboard.mtu_must_0_auto_68", defaultValue: "MTU must be 0 (Auto) or 68–65535.") }
            static var mtuMustBeAnInteger: String { String(localized: "vpn.dashboard.mtu_must_be_an_integer", defaultValue: "MTU must be an integer.") }
            static func multiTunnelPolicyRoutingOverview<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.dashboard.multi_tunnel_policy_routing_overview", defaultValue: "Multi-tunnel policy routing overview (up to \(p0) concurrent tunnels)")
            }
            static var n1EgressLinkVia: String { String(localized: "vpn.dashboard.n_1_egress_link_via", defaultValue: "1. Egress Link (Via)") }
            static var n2SourceDeviceFrom: String { String(localized: "vpn.dashboard.n_2_source_device_from", defaultValue: "2. Source Device (From)") }
            static var n3DestinationDomainIpTo: String { String(localized: "vpn.dashboard.n_3_destination_domain_ip_to", defaultValue: "3. Destination Domain / IP (To)") }
            static var noActivePolicyTunnels: String { String(localized: "vpn.dashboard.no_active_policy_tunnels", defaultValue: "No active policy tunnels") }
            static var noInterfacesAvailable: String { String(localized: "vpn.dashboard.no_interfaces_available", defaultValue: "No interfaces available.") }
            static var noMatchingLogLinesFound: String { String(localized: "vpn.dashboard.no_matching_log_lines_found", defaultValue: "No matching log lines found") }
            static func noProfilesAvailableAddProfile<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.dashboard.no_profiles_available_add_profile", defaultValue: "No \(p0) profiles available. Add a profile on the VPN Client page first.")
            }
            static var noServerProfilesSelectedGroup: String { String(localized: "vpn.dashboard.no_server_profiles_selected_group", defaultValue: "No server profiles in the selected group.") }
            static var noVpnPolicyTunnelsConfigured: String { String(localized: "vpn.dashboard.no_vpn_policy_tunnels_configured", defaultValue: "No VPN policy tunnels configured.") }
            static var onlineRuleUrl: String { String(localized: "vpn.dashboard.online_rule_url", defaultValue: "Online Rule URL") }
            static var onlyTrafficSelectedDevicesWill: String { String(localized: "vpn.dashboard.only_traffic_selected_devices_will", defaultValue: "Only traffic from selected devices will use this VPN policy.") }
            static var otherUnmatchedTrafficDefaultFallback: String { String(localized: "vpn.dashboard.other_unmatched_traffic_default_fallback", defaultValue: "Other Unmatched Traffic (Default Fallback Policy)") }
            static var policyTunnelList: String { String(localized: "vpn.dashboard.policy_tunnel_list", defaultValue: "Policy Tunnel List") }
            static var profileGroup: String { String(localized: "vpn.dashboard.profile_group", defaultValue: "Profile Group") }
            static var readingLogs: String { String(localized: "vpn.dashboard.reading_logs", defaultValue: "Reading logs...") }
            static func remove<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.dashboard.remove", defaultValue: "Remove \(p0)")
            }
            static func rule<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "vpn.dashboard.rule", defaultValue: "Rule: \(p0)  →  \(p1)")
            }
            static var ruleUrlHttps: String { String(localized: "vpn.dashboard.rule_url_https", defaultValue: "Rule URL (https://...)") }
            static var selectedDevicesWillBypassVpn: String { String(localized: "vpn.dashboard.selected_devices_will_bypass_vpn", defaultValue: "Selected devices will bypass this VPN policy (submitted as mac_list).") }
            static func selectedMacsClickToRemove<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.dashboard.selected_macs_click_to_remove", defaultValue: "Selected MACs (\(p0)), click × to remove")
            }
            static var servicePolicy: String { String(localized: "vpn.dashboard.service_policy", defaultValue: "Service Policy") }
            static var source: String { String(localized: "vpn.dashboard.source", defaultValue: "Source") }
            static func specifiedDevices<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.dashboard.specified_devices", defaultValue: "\(p0) specified devices")
            }
            static func specifiedDomainsIps<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.dashboard.specified_domains_ips", defaultValue: "Specified domains/IPs (\(p0))")
            }
            static var specifiedSubscriptionDomains: String { String(localized: "vpn.dashboard.specified_subscription_domains", defaultValue: "Specified Subscription Domains") }
            static func stop<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.dashboard.stop", defaultValue: "Stop \"\(p0)\"")
            }
            static var stopVpnTunnel: String { String(localized: "vpn.dashboard.stop_vpn_tunnel", defaultValue: "Stop VPN tunnel?") }
            static func stoppingPolicyTunnelWillImmediately<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.dashboard.stopping_policy_tunnel_will_immediately", defaultValue: "Stopping policy tunnel \"\(p0)\" will immediately interrupt client traffic routed through it.")
            }
            static func text<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.dashboard.text", defaultValue: "\(p0)")
            }
            static var trafficMatchesTunnelsTopBottom: String { String(localized: "vpn.dashboard.traffic_matches_tunnels_top_bottom", defaultValue: "Traffic matches tunnels from top to bottom; use \"Priority\" on the right to reorder.") }
            static var tunnelNameAutoGeneratedIf: String { String(localized: "vpn.dashboard.tunnel_name_auto_generated_if", defaultValue: "Tunnel Name (auto-generated if blank)") }
            static var tunnelNotBoundWireguardOpenvpn: String { String(localized: "vpn.dashboard.tunnel_not_bound_wireguard_openvpn", defaultValue: "This tunnel is not bound to a WireGuard or OpenVPN configuration yet. Edit the tunnel or import a configuration in VPN Client first.") }
            static func tunnels<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "vpn.dashboard.tunnels", defaultValue: "Tunnels \(p0)/\(p1)")
            }
            static var viewVpnClientLogs: String { String(localized: "vpn.dashboard.view_vpn_client_logs", defaultValue: "View VPN Client Logs") }
            static var vpnClientLogs: String { String(localized: "vpn.dashboard.vpn_client_logs", defaultValue: "VPN Client Logs") }
            static var vpnType: String { String(localized: "vpn.dashboard.vpn_type", defaultValue: "VPN Type") }
            static var whenEnabledAllTrafficNot: String { String(localized: "vpn.dashboard.when_enabled_all_traffic_not", defaultValue: "When enabled, all traffic not matching any VPN policy tunnel above will be dropped, and direct devices will lose internet access.") }
        }

        enum OVPNServer {
            static var additionalAddressOptionalDomainPublic: String { String(localized: "vpn.ovpn_server.additional_address_optional_domain_public", defaultValue: "Additional Address (Optional, domain or public IP)") }
            static var advancedOpenvpnServerOptions: String { String(localized: "vpn.ovpn_server.advanced_openvpn_server_options", defaultValue: "Advanced OpenVPN Server Options") }
            static var authDigestAlgorithm: String { String(localized: "vpn.ovpn_server.auth_digest_algorithm", defaultValue: "Auth Digest Algorithm") }
            static var authMode: String { String(localized: "vpn.ovpn_server.auth_mode", defaultValue: "Auth Mode") }
            static var caImported: String { String(localized: "vpn.ovpn_server.ca_imported", defaultValue: "CA imported") }
            static var caRootCertificateCa: String { String(localized: "vpn.ovpn_server.ca_root_certificate_ca", defaultValue: "CA Root Certificate (ca)") }
            static var certificateOnly: String { String(localized: "vpn.ovpn_server.certificate_only", defaultValue: "Certificate Only") }
            static var certificateUsernamePassword: String { String(localized: "vpn.ovpn_server.certificate_username_password", defaultValue: "Certificate + Username & Password") }
            static var certificatesKeysOptionalPemOverride: String { String(localized: "vpn.ovpn_server.certificates_keys_optional_pem_override", defaultValue: "Certificates & Keys (Optional PEM override)") }
            static var cipher: String { String(localized: "vpn.ovpn_server.cipher", defaultValue: "Cipher") }
            static var clientAuthMode: String { String(localized: "vpn.ovpn_server.client_auth_mode", defaultValue: "Client Auth Mode") }
            static var clientOvpnSaved: String { String(localized: "vpn.ovpn_server.client_ovpn_saved", defaultValue: "client.ovpn saved") }
            static var deleteOpenvpnUser: String { String(localized: "vpn.ovpn_server.delete_openvpn_user", defaultValue: "Delete OpenVPN user?") }
            static var dhImported: String { String(localized: "vpn.ovpn_server.dh_imported", defaultValue: "DH imported") }
            static var dhParametersDh: String { String(localized: "vpn.ovpn_server.dh_parameters_dh", defaultValue: "DH Parameters (dh)") }
            static var dhcpEndIp: String { String(localized: "vpn.ovpn_server.dhcp_end_ip", defaultValue: "DHCP End IP") }
            static var dhcpStartIp: String { String(localized: "vpn.ovpn_server.dhcp_start_ip", defaultValue: "DHCP Start IP") }
            static var enableHmacTlsAuth: String { String(localized: "vpn.ovpn_server.enable_hmac_tls_auth", defaultValue: "Enable HMAC TLS-Auth") }
            static var enableLzoCompression: String { String(localized: "vpn.ovpn_server.enable_lzo_compression", defaultValue: "Enable LZO Compression") }
            static var exportOpenvpnClientConfig: String { String(localized: "vpn.ovpn_server.export_openvpn_client_config", defaultValue: "Export OpenVPN Client Config") }
            static var exportOvpn: String { String(localized: "vpn.ovpn_server.export_ovpn", defaultValue: "Export .ovpn") }
            static var exporting: String { String(localized: "vpn.ovpn_server.exporting", defaultValue: "Exporting...") }
            static func failedToParsePemText<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.ovpn_server.failed_to_parse_pem_text", defaultValue: "Failed to parse PEM text: \(p0)")
            }
            static func failedToReadCertificateFile<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.ovpn_server.failed_to_read_certificate_file", defaultValue: "Failed to read certificate file: \(p0)")
            }
            static func failedToSaveClientOvpn<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.ovpn_server.failed_to_save_client_ovpn", defaultValue: "Failed to save client.ovpn: \(p0)")
            }
            static var firstTimeUseRequiresGenerating: String { String(localized: "vpn.ovpn_server.first_time_use_requires_generating", defaultValue: "First-time use requires generating a CA root certificate and DH parameters (takes ~30–120 seconds)") }
            static var generateDownload: String { String(localized: "vpn.ovpn_server.generate_download", defaultValue: "Generate & Download") }
            static var generateServerCertificate: String { String(localized: "vpn.ovpn_server.generate_server_certificate", defaultValue: "Generate Server Certificate") }
            static var generatingCertificate: String { String(localized: "vpn.ovpn_server.generating_certificate", defaultValue: "Generating certificate...") }
            static var importCaPemOptional: String { String(localized: "vpn.ovpn_server.import_ca_pem_optional", defaultValue: "Import CA PEM (Optional)") }
            static var importDhPemOptional: String { String(localized: "vpn.ovpn_server.import_dh_pem_optional", defaultValue: "Import DH PEM (Optional)") }
            static func importLabel<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.ovpn_server.import", defaultValue: "Import \(p0)")
            }
            static var initializeOpenvpnCertificates: String { String(localized: "vpn.ovpn_server.initialize_openvpn_certificates", defaultValue: "Initialize OpenVPN Certificates") }
            static var ipv4SubnetCidr: String { String(localized: "vpn.ovpn_server.ipv4_subnet_cidr", defaultValue: "IPv4 Subnet (CIDR)") }
            static var ipv6SubnetOptional: String { String(localized: "vpn.ovpn_server.ipv6_subnet_optional", defaultValue: "IPv6 Subnet (Optional)") }
            static func loaded<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.ovpn_server.loaded", defaultValue: "Loaded \(p0)")
            }
            static var loadingOpenvpnServer: String { String(localized: "vpn.ovpn_server.loading_openvpn_server", defaultValue: "Loading OpenVPN server...") }
            static var logLevelVerb: String { String(localized: "vpn.ovpn_server.log_level_verb", defaultValue: "Log Level (Verb)") }
            static var mtu0BlankAutoRange: String { String(localized: "vpn.ovpn_server.mtu_0_blank_auto_range", defaultValue: "MTU (0 or blank for auto, range 576–65000)") }
            static var noAvailableAddressDetectedAutomatically: String { String(localized: "vpn.ovpn_server.no_available_address_detected_automatically", defaultValue: "No available address detected automatically. Enter one manually.") }
            static var noOpenvpnUsers: String { String(localized: "vpn.ovpn_server.no_openvpn_users", defaultValue: "No OpenVPN users") }
            static var openvpnAuthenticatedUsers: String { String(localized: "vpn.ovpn_server.openvpn_authenticated_users", defaultValue: "OpenVPN Authenticated Users") }
            static var openvpnServerConfiguration: String { String(localized: "vpn.ovpn_server.openvpn_server_configuration", defaultValue: "OpenVPN Server Configuration") }
            static var openvpnServerLog: String { String(localized: "vpn.ovpn_server.openvpn_server_log", defaultValue: "OpenVPN Server Log") }
            static var openvpnServerStaticRoutes: String { String(localized: "vpn.ovpn_server.openvpn_server_static_routes", defaultValue: "OpenVPN Server Static Routes") }
            static var optionallyImportCustomCaRoot: String { String(localized: "vpn.ovpn_server.optionally_import_custom_ca_root", defaultValue: "Optionally import custom CA root certificate or DH parameter text; leave blank to auto-generate on the router.") }
            static func port<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "vpn.ovpn_server.port", defaultValue: "Port: \(p0) (\(p1))")
            }
            static var selectServerAddressClientConnections: String { String(localized: "vpn.ovpn_server.select_server_address_client_connections", defaultValue: "Select server address for client connections") }
            static var serverCertificateCert: String { String(localized: "vpn.ovpn_server.server_certificate_cert", defaultValue: "Server Certificate (cert)") }
            static var serverPrivateKeyKey: String { String(localized: "vpn.ovpn_server.server_private_key_key", defaultValue: "Server Private Key (key)") }
            static var stopOpenvpnServer: String { String(localized: "vpn.ovpn_server.stop_openvpn_server", defaultValue: "Stop OpenVPN server?") }
            static var stoppingWillDisconnectAllConnected: String { String(localized: "vpn.ovpn_server.stopping_will_disconnect_all_connected", defaultValue: "Stopping will disconnect all connected OpenVPN clients.") }
            static var supportsTunTapTapS2s: String { String(localized: "vpn.ovpn_server.supports_tun_tap_tap_s2s", defaultValue: "Supports TUN / TAP / TAP-S2S modes and custom certificates/keys") }
            static var tapBridgeMode: String { String(localized: "vpn.ovpn_server.tap_bridge_mode", defaultValue: "TAP (Bridge Mode)") }
            static var tapInterfaceAddress: String { String(localized: "vpn.ovpn_server.tap_interface_address", defaultValue: "TAP Interface Address") }
            static var tapS2sSiteToSite: String { String(localized: "vpn.ovpn_server.tap_s2s_site_to_site", defaultValue: "TAP-S2S (Site-to-Site)") }
            static var tlsAuthKeyTa: String { String(localized: "vpn.ovpn_server.tls_auth_key_ta", defaultValue: "TLS Auth Key (ta)") }
            static var tunRoutedMode: String { String(localized: "vpn.ovpn_server.tun_routed_mode", defaultValue: "TUN (Routed Mode)") }
            static var usernamePasswordOnly: String { String(localized: "vpn.ovpn_server.username_password_only", defaultValue: "Username & Password Only") }
            static var usersOnlyRequiredWhenClient: String { String(localized: "vpn.ovpn_server.users_only_required_when_client", defaultValue: "Users are only required when client authentication includes Username & Password") }
        }

        enum Server {
            static func addedClientNode<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.server.added_client_node", defaultValue: "Added client node \"\(p0)\"")
            }
            static func addedOpenvpnUser<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.server.added_openvpn_user", defaultValue: "Added OpenVPN user \"\(p0)\"")
            }
            static func addressConflict<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.server.address_conflict", defaultValue: "Address conflict: \(p0)")
            }
            static func addressConflictsWithInterface<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "vpn.server.address_conflicts_with_interface", defaultValue: "Address \(p0) conflicts with interface \(p1)")
            }
            static var clientNodeDeleted: String { String(localized: "vpn.server.client_node_deleted", defaultValue: "Client node deleted") }
            static func clientPeerUpdated<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.server.client_peer_updated", defaultValue: "Client peer \"\(p0)\" updated")
            }
            static var connectivityCheckComplete: String { String(localized: "vpn.server.connectivity_check_complete", defaultValue: "Connectivity check complete") }
            static func connectivityCheckCompleteStatus<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.server.connectivity_check_complete_status", defaultValue: "Connectivity check complete (status \(p0))")
            }
            static func connectivityCheckFailed<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.server.connectivity_check_failed", defaultValue: "Connectivity check failed: \(p0)")
            }
            static var deletedAllClientNodes: String { String(localized: "vpn.server.deleted_all_client_nodes", defaultValue: "Deleted all client nodes") }
            static var deletedAllOpenvpnUsers: String { String(localized: "vpn.server.deleted_all_openvpn_users", defaultValue: "Deleted all OpenVPN users") }
            static var destinationSubnetCannotBeEmpty: String { String(localized: "vpn.server.destination_subnet_cannot_be_empty", defaultValue: "Destination subnet cannot be empty.") }
            static var enterValid44CharacterBase64: String { String(localized: "vpn.server.enter_valid_44_character_base64", defaultValue: "Please enter a valid 44-character Base64 private key.") }
            static func failedGenerateClientConfigFile<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.server.failed_generate_client_config_file", defaultValue: "Failed to generate client config file: \(p0)")
            }
            static func failedSaveOpenvpnServerSettings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.server.failed_save_openvpn_server_settings", defaultValue: "Failed to save OpenVPN Server settings: \(p0)")
            }
            static func failedToDeleteClientPeer<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.server.failed_to_delete_client_peer", defaultValue: "Failed to delete client peer: \(p0)")
            }
            static func failedToDeleteRoutingRule<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.server.failed_to_delete_routing_rule", defaultValue: "Failed to delete routing rule: \(p0)")
            }
            static func failedToDerivePublicKey<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.server.failed_to_derive_public_key", defaultValue: "Failed to derive public key: \(p0)")
            }
            static func failedToExportOvpnConfiguration<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.server.failed_to_export_ovpn_configuration", defaultValue: "Failed to export .ovpn configuration: \(p0)")
            }
            static func failedToGenerateOpenvpnCertificate<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.server.failed_to_generate_openvpn_certificate", defaultValue: "Failed to generate OpenVPN certificate: \(p0)")
            }
            static func failedToInitializeServerKey<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.server.failed_to_initialize_server_key", defaultValue: "Failed to initialize server key: \(p0)")
            }
            static func failedToLoadOpenvpnServer<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.server.failed_to_load_openvpn_server", defaultValue: "Failed to load OpenVPN server: \(p0)")
            }
            static func failedToLoadTorConfiguration<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.server.failed_to_load_tor_configuration", defaultValue: "Failed to load Tor configuration: \(p0)")
            }
            static func failedToLoadWireguardServer<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.server.failed_to_load_wireguard_server", defaultValue: "Failed to load WireGuard server: \(p0)")
            }
            static func failedToReadServerLogs<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.server.failed_to_read_server_logs", defaultValue: "Failed to read server logs: \(p0)")
            }
            static func failedToSaveClientNode<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.server.failed_to_save_client_node", defaultValue: "Failed to save client node: \(p0)")
            }
            static func failedToSaveRoutingRule<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.server.failed_to_save_routing_rule", defaultValue: "Failed to save routing rule: \(p0)")
            }
            static func failedToSaveServerOptions<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.server.failed_to_save_server_options", defaultValue: "Failed to save server options: \(p0)")
            }
            static func failedToSaveTorSettings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.server.failed_to_save_tor_settings", defaultValue: "Failed to save Tor settings: \(p0)")
            }
            static func failedToStartOpenvpnServer<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.server.failed_to_start_openvpn_server", defaultValue: "Failed to start OpenVPN server: \(p0)")
            }
            static func failedToStartWireguardServer<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.server.failed_to_start_wireguard_server", defaultValue: "Failed to start WireGuard server: \(p0)")
            }
            static func failedToStopOpenvpnServer<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.server.failed_to_stop_openvpn_server", defaultValue: "Failed to stop OpenVPN Server: \(p0)")
            }
            static func failedToStopWireguardServer<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.server.failed_to_stop_wireguard_server", defaultValue: "Failed to stop WireGuard Server: \(p0)")
            }
            static var invalidAddressSubnetMaskDhcp: String { String(localized: "vpn.server.invalid_address_subnet_mask_dhcp", defaultValue: "Invalid address, subnet mask, or DHCP start/end IP format for TAP mode.") }
            static var invalidIpv4CidrFormatE: String { String(localized: "vpn.server.invalid_ipv4_cidr_format_e", defaultValue: "Invalid IPv4 CIDR format (e.g., 10.0.0.1/24).") }
            static var invalidIpv4SubnetCidrFormat: String { String(localized: "vpn.server.invalid_ipv4_subnet_cidr_format", defaultValue: "Invalid IPv4 subnet CIDR format (e.g., 10.8.0.0/24).") }
            static var invalidServerPrivateKeyFormat: String { String(localized: "vpn.server.invalid_server_private_key_format", defaultValue: "Invalid server private key format (error code 20001024).") }
            static var ipv4SubnetPrefixLengthMust: String { String(localized: "vpn.server.ipv4_subnet_prefix_length_must", defaultValue: "IPv4 subnet prefix length must be less than /31.") }
            static var ipv6PrefixMust64Block: String { String(localized: "vpn.server.ipv6_prefix_must_64_block", defaultValue: "IPv6 prefix must be a /64 block starting with fd00–fdff (or left blank).") }
            static var metricCannotBeNegative: String { String(localized: "vpn.server.metric_cannot_be_negative", defaultValue: "Metric cannot be negative.") }
            static var openvpnClientConfigExportedSave: String { String(localized: "vpn.server.openvpn_client_config_exported_save", defaultValue: "OpenVPN client config exported; save as client.ovpn") }
            static var openvpnServerAdvancedOptionsSaved: String { String(localized: "vpn.server.openvpn_server_advanced_options_saved", defaultValue: "OpenVPN server advanced options saved") }
            static var openvpnServerCertificatesGenerated: String { String(localized: "vpn.server.openvpn_server_certificates_generated", defaultValue: "OpenVPN server certificates generated") }
            static var openvpnServerConfigurationApplied: String { String(localized: "vpn.server.openvpn_server_configuration_applied", defaultValue: "OpenVPN server configuration applied") }
            static var openvpnServerStarted: String { String(localized: "vpn.server.openvpn_server_started", defaultValue: "OpenVPN server started") }
            static var openvpnServerStopped: String { String(localized: "vpn.server.openvpn_server_stopped", defaultValue: "OpenVPN server stopped") }
            static var openvpnUserDeleted: String { String(localized: "vpn.server.openvpn_user_deleted", defaultValue: "OpenVPN user deleted") }
            static var portMustBetween165535: String { String(localized: "vpn.server.port_must_between_1_65535", defaultValue: "Port must be between 1 and 65535.") }
            static var portReachableFromInternet: String { String(localized: "vpn.server.port_reachable_from_internet", defaultValue: "Port reachable from internet") }
            static var portUnreachableInternetMayBehind: String { String(localized: "vpn.server.port_unreachable_internet_may_behind", defaultValue: "Port unreachable from internet (may be behind double NAT or unmapped)") }
            static func portUnreachableStatus<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.server.port_unreachable_status", defaultValue: "Port unreachable (status \(p0))")
            }
            static var selectEnterLeastOneExport: String { String(localized: "vpn.server.select_enter_least_one_export", defaultValue: "Please select or enter at least one export server address.") }
            static var selectLeastOneCountryRegion: String { String(localized: "vpn.server.select_least_one_country_region", defaultValue: "Select at least one country/region when choosing exit nodes manually.") }
            static var serverPortReachableFromWan: String { String(localized: "vpn.server.server_port_reachable_from_wan", defaultValue: "Server port reachable from WAN") }
            static var serverPortUnreachableFromWan: String { String(localized: "vpn.server.server_port_unreachable_from_wan", defaultValue: "Server port unreachable from WAN") }
            static var staticRouteRuleDeleted: String { String(localized: "vpn.server.static_route_rule_deleted", defaultValue: "Static route rule deleted") }
            static var staticRouteRuleSaved: String { String(localized: "vpn.server.static_route_rule_saved", defaultValue: "Static route rule saved") }
            static var torDisabled: String { String(localized: "vpn.server.tor_disabled", defaultValue: "Tor Disabled") }
            static var torSettingsApplied: String { String(localized: "vpn.server.tor_settings_applied", defaultValue: "Tor settings applied") }
            static func userAlreadyExists<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.server.user_already_exists", defaultValue: "User \"\(p0)\" already exists.")
            }
            static var usernamePasswordCannotEmpty: String { String(localized: "vpn.server.username_password_cannot_empty", defaultValue: "Username and password cannot be empty.") }
            static var wireguardServerAdvancedOptionsSaved: String { String(localized: "vpn.server.wireguard_server_advanced_options_saved", defaultValue: "WireGuard Server advanced options saved") }
            static var wireguardServerKeysInitialized: String { String(localized: "vpn.server.wireguard_server_keys_initialized", defaultValue: "WireGuard server keys initialized") }
            static var wireguardServerSettingsSaved: String { String(localized: "vpn.server.wireguard_server_settings_saved", defaultValue: "WireGuard Server settings saved") }
            static var wireguardServerStarted: String { String(localized: "vpn.server.wireguard_server_started", defaultValue: "WireGuard Server started") }
            static var wireguardServerStopped: String { String(localized: "vpn.server.wireguard_server_stopped", defaultValue: "WireGuard Server stopped") }
        }

        enum Tor {
            static var anonymizeRouteAllClientTraffic: String { String(localized: "vpn.tor.anonymize_route_all_client_traffic", defaultValue: "Anonymize and route all client traffic through the Tor network") }
            static var autoSelect: String { String(localized: "vpn.tor.auto_select", defaultValue: "Auto Select") }
            static var autoSelectExitNode: String { String(localized: "vpn.tor.auto_select_exit_node", defaultValue: "Auto-Select Exit Node") }
            static func clearSelected<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.tor.clear_selected", defaultValue: "Clear Selected (\(p0))")
            }
            static var copyTorLogs: String { String(localized: "vpn.tor.copy_tor_logs", defaultValue: "Copy Tor Logs") }
            static var enableTor: String { String(localized: "vpn.tor.enable_tor", defaultValue: "Enable Tor") }
            static var establishingConnection: String { String(localized: "vpn.tor.establishing_connection", defaultValue: "Establishing connection...") }
            static func exitCountries<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.tor.exit_countries", defaultValue: "Exit Countries (\(p0))")
            }
            static var exitNodeMode: String { String(localized: "vpn.tor.exit_node_mode", defaultValue: "Exit Node Mode") }
            static var loadingTorSettings: String { String(localized: "vpn.tor.loading_tor_settings", defaultValue: "Loading Tor settings...") }
            static var noMatchingCountryRegionFound: String { String(localized: "vpn.tor.no_matching_country_region_found", defaultValue: "No matching country/region found") }
            static func noTorExitNodesMatching<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.tor.no_tor_exit_nodes_matching", defaultValue: "No Tor exit nodes matching \"\(p0)\".")
            }
            static var noteMutualExclusionNoticeBetween: String { String(localized: "vpn.tor.note_mutual_exclusion_notice_between", defaultValue: "Note the mutual exclusion notice between VPN policies and Tor when enabled; click \"Apply\" after making changes.") }
            static var searchCountryNameIsoCode: String { String(localized: "vpn.tor.search_country_name_iso_code", defaultValue: "Search country name or ISO code (e.g. US, JP, DE)") }
            static var selectCountryRegionManually: String { String(localized: "vpn.tor.select_country_region_manually", defaultValue: "Select Country/Region Manually") }
            static var selectLeastOneExitCountry: String { String(localized: "vpn.tor.select_least_one_exit_country", defaultValue: "Select at least one exit country/region in Manual mode.") }
            static func selectedExitCountry<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.tor.selected_exit_country", defaultValue: "Selected Exit Country: \(p0)")
            }
            static var torBootstrapLog: String { String(localized: "vpn.tor.tor_bootstrap_log", defaultValue: "Tor Bootstrap Log") }
            static var torConfiguration: String { String(localized: "vpn.tor.tor_configuration", defaultValue: "Tor Configuration") }
            static var torServiceStatus: String { String(localized: "vpn.tor.tor_service_status", defaultValue: "Tor Service Status") }
        }

        enum WGServer {
            static var addClient: String { String(localized: "vpn.wg_server.add_client", defaultValue: "Add Client") }
            static var addClientPeer: String { String(localized: "vpn.wg_server.add_client_peer", defaultValue: "Add Client Peer") }
            static var addClientPeerGenerateConf: String { String(localized: "vpn.wg_server.add_client_peer_generate_conf", defaultValue: "Add a client peer and generate a .conf config file") }
            static var addRouteRule: String { String(localized: "vpn.wg_server.add_route_rule", defaultValue: "Add Route Rule") }
            static var advancedWireguardServerOptions: String { String(localized: "vpn.wg_server.advanced_wireguard_server_options", defaultValue: "Advanced WireGuard Server Options") }
            static var allowedipsOptionalAutoAssignedRouter: String { String(localized: "vpn.wg_server.allowedips_optional_auto_assigned_router", defaultValue: "AllowedIPs (Optional, auto-assigned by router if blank)") }
            static var amneziawgParametersJcJminJmax: String { String(localized: "vpn.wg_server.amneziawg_parameters_jc_jmin_jmax", defaultValue: "AmneziaWG Parameters (Jc, Jmin, Jmax, S1..S4, H1..H4, I1..I5)") }
            static var clearsAllClientPeersUnder: String { String(localized: "vpn.wg_server.clears_all_client_peers_under", defaultValue: "Clears all client peers under this server. Previously exported configs will become invalid.") }
            static var clickApplySaveChangesPort: String { String(localized: "vpn.wg_server.click_apply_save_changes_port", defaultValue: "Click \"Apply\" to save changes to port, subnet, or key") }
            static func clientConfig<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.wg_server.client_config", defaultValue: "Client Config — \(p0)")
            }
            static var clientManagementPeers: String { String(localized: "vpn.wg_server.client_management_peers", defaultValue: "Client Management (Peers)") }
            static var clientName: String { String(localized: "vpn.wg_server.client_name", defaultValue: "Client Name") }
            static var clientProfileSaved: String { String(localized: "vpn.wg_server.client_profile_saved", defaultValue: "Client profile saved") }
            static var configurationSecurelyCopiedClipboardClears: String { String(localized: "vpn.wg_server.configuration_securely_copied_clipboard_clears", defaultValue: "Configuration securely copied to clipboard (clears in 30s)") }
            static var copyConfig: String { String(localized: "vpn.wg_server.copy_config", defaultValue: "Copy Config") }
            static var copyServerPrivateKey: String { String(localized: "vpn.wg_server.copy_server_private_key", defaultValue: "Copy Server Private Key") }
            static var copyServerPublicKey: String { String(localized: "vpn.wg_server.copy_server_public_key", defaultValue: "Copy Server Public Key") }
            static func defaultLabel<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.wg_server.default", defaultValue: "Default (\(p0))")
            }
            static var deleteAllClientPeers: String { String(localized: "vpn.wg_server.delete_all_client_peers", defaultValue: "Delete all client peers?") }
            static var deleteClientPeer: String { String(localized: "vpn.wg_server.delete_client_peer", defaultValue: "Delete client peer?") }
            static var deleteStaticRoute: String { String(localized: "vpn.wg_server.delete_static_route", defaultValue: "Delete static route?") }
            static var deprecated: String { String(localized: "vpn.wg_server.deprecated", defaultValue: "Deprecated") }
            static var derivePublicKey: String { String(localized: "vpn.wg_server.derive_public_key", defaultValue: "Derive Public Key") }
            static var destinationSubnetEG192: String { String(localized: "vpn.wg_server.destination_subnet_e_g_192", defaultValue: "Destination Subnet (e.g., 192.168.50.0/24)") }
            static var destinationSubnetEGFd00: String { String(localized: "vpn.wg_server.destination_subnet_e_g_fd00", defaultValue: "Destination Subnet (e.g., fd00::/64)") }
            static var dnsOptionalEG10: String { String(localized: "vpn.wg_server.dns_optional_e_g_10", defaultValue: "DNS (Optional, e.g. 10.0.0.1)") }
            static var editClientPeer: String { String(localized: "vpn.wg_server.edit_client_peer", defaultValue: "Edit Client Peer") }
            static var enableAmneziawgObfuscation: String { String(localized: "vpn.wg_server.enable_amneziawg_obfuscation", defaultValue: "Enable AmneziaWG Obfuscation") }
            static var exportConfig: String { String(localized: "vpn.wg_server.export_config", defaultValue: "Export Config") }
            static func failedToExportConf<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.wg_server.failed_to_export_conf", defaultValue: "Failed to export .conf: \(p0)")
            }
            static var firstTimeUseRequiresGenerating: String { String(localized: "vpn.wg_server.first_time_use_requires_generating", defaultValue: "First-time use requires generating a server key pair") }
            static func gatewayMetricMtu<T0: CustomStringConvertible, T1: CustomStringConvertible, T2: CustomStringConvertible>(_ arg0: T0, _ arg1: T1, _ arg2: T2) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                let p2 = String(describing: arg2)
                return String(localized: "vpn.wg_server.gateway_metric_mtu", defaultValue: "Gateway: \(p0) · Metric: \(p1) · MTU: \(p2)")
            }
            static var gatewayOptional: String { String(localized: "vpn.wg_server.gateway_optional", defaultValue: "Gateway (Optional)") }
            static var generatingKeys: String { String(localized: "vpn.wg_server.generating_keys", defaultValue: "Generating keys...") }
            static var initializeServer: String { String(localized: "vpn.wg_server.initialize_server", defaultValue: "Initialize Server") }
            static var initializeWireguardServer: String { String(localized: "vpn.wg_server.initialize_wireguard_server", defaultValue: "Initialize WireGuard Server") }
            static var ipv4Range: String { String(localized: "vpn.wg_server.ipv4_range", defaultValue: "IPv4 Range") }
            static var ipv6RangeOptional: String { String(localized: "vpn.wg_server.ipv6_range_optional", defaultValue: "IPv6 Range (Optional)") }
            static func listeningPort<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "vpn.wg_server.listening_port", defaultValue: "Listening Port: \(p0)")
            }
            static var loadingWireguardServer: String { String(localized: "vpn.wg_server.loading_wireguard_server", defaultValue: "Loading WireGuard server...") }
            static var mtu0BlankAutoRange: String { String(localized: "vpn.wg_server.mtu_0_blank_auto_range", defaultValue: "MTU (0 or blank for auto, range 68–65535)") }
            static var noClientNodesAddedYet: String { String(localized: "vpn.wg_server.no_client_nodes_added_yet", defaultValue: "No client nodes added yet") }
            static var noMatchingClientNodesFound: String { String(localized: "vpn.wg_server.no_matching_client_nodes_found", defaultValue: "No matching client nodes found") }
            static var noStaticRouteRules: String { String(localized: "vpn.wg_server.no_static_route_rules", defaultValue: "No static route rules") }
            static var onlineClientPeers: String { String(localized: "vpn.wg_server.online_client_peers", defaultValue: "Online Client Peers") }
            static var presharedkeyAutoGeneratedIfBlank: String { String(localized: "vpn.wg_server.presharedkey_auto_generated_if_blank", defaultValue: "PresharedKey (Auto-generated if blank)") }
            static var protocolFamily: String { String(localized: "vpn.wg_server.protocol_family", defaultValue: "Protocol Family") }
            static var saveAsConfFile: String { String(localized: "vpn.wg_server.save_as_conf_file", defaultValue: "Save as .conf File") }
            static var searchClientNameOrIp: String { String(localized: "vpn.wg_server.search_client_name_or_ip", defaultValue: "Search client name or IP...") }
            static var serverExitAddress: String { String(localized: "vpn.wg_server.server_exit_address", defaultValue: "Server Exit Address") }
            static var serverKeysHaveNotBeen: String { String(localized: "vpn.wg_server.server_keys_have_not_been", defaultValue: "Server keys have not been initialized. Click below to generate server keys before enabling and adding client peers.") }
            static var serverPrivateKey: String { String(localized: "vpn.wg_server.server_private_key", defaultValue: "Server Private Key") }
            static var serverPublicKey: String { String(localized: "vpn.wg_server.server_public_key", defaultValue: "Server Public Key") }
            static var serverSettings: String { String(localized: "vpn.wg_server.server_settings", defaultValue: "Server Settings") }
            static var stopWireguardServer: String { String(localized: "vpn.wg_server.stop_wireguard_server", defaultValue: "Stop WireGuard server?") }
            static var stoppingWillDisconnectAllConnected: String { String(localized: "vpn.wg_server.stopping_will_disconnect_all_connected", defaultValue: "Stopping will disconnect all connected WireGuard clients.") }
            static var wireguardServerLogs: String { String(localized: "vpn.wg_server.wireguard_server_logs", defaultValue: "WireGuard Server Logs") }
            static var wireguardServerStaticRoutes: String { String(localized: "vpn.wg_server.wireguard_server_static_routes", defaultValue: "WireGuard Server Static Routes") }
        }
    }
}
