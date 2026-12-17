import Foundation

extension L10n {
    enum Network {
        static func activeTapS2sTunnelExists<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "network.active_tap_s2s_tunnel_exists", defaultValue: "An active TAP-S2S tunnel exists; changes to \(p0) are locked by the router (error code 20016008).")
        }
        static var addShare: String { String(localized: "network.add_share", defaultValue: "Add Share") }
        static var addSharedFolder: String { String(localized: "network.add_shared_folder", defaultValue: "Add Shared Folder") }
        static var addStorageUser: String { String(localized: "network.add_storage_user", defaultValue: "Add Storage User") }
        static var adjustPriority: String { String(localized: "network.adjust_priority", defaultValue: "Adjust Priority") }
        static var adminHttpPort: String { String(localized: "network.admin_http_port", defaultValue: "Admin HTTP Port") }
        static var adminHttpsPort: String { String(localized: "network.admin_https_port", defaultValue: "Admin HTTPS Port") }
        static func allowAccessFromWan<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "network.allow_access_from_wan", defaultValue: "Allow \(p0) Access from WAN")
        }
        static var allowAnonymousAccess: String { String(localized: "network.allow_anonymous_access", defaultValue: "Allow Anonymous Access") }
        static var allowPublicAnonymousAccess: String { String(localized: "network.allow_public_anonymous_access", defaultValue: "Allow Public Anonymous Access") }
        static var appPriority: String { String(localized: "network.app_priority", defaultValue: "App Priority") }
        static var authorizedUsersSelectLeastOne: String { String(localized: "network.authorized_users_select_least_one", defaultValue: "Authorized Users (select at least one)") }
        static func availableTotal<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
            let p0 = String(describing: arg0)
            let p1 = String(describing: arg1)
            return String(localized: "network.available_total", defaultValue: "Available \(p0) / Total \(p1)")
        }
        static func backendPartitionSConnected<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
            let p0 = String(describing: arg0)
            let p1 = String(describing: arg1)
            return String(localized: "network.backend_partition_s_connected", defaultValue: "Backend: \(p0) · \(p1) partition(s) connected")
        }
        static var cancelReordering: String { String(localized: "network.cancel_reordering", defaultValue: "Cancel Reordering") }
        static var changeClientGatewayDnsRecommended: String { String(localized: "network.change_client_gateway_dns_recommended", defaultValue: "Change Client Gateway/DNS (Recommended; keeps main router unchanged)") }
        static var changeStorageUserPassword: String { String(localized: "network.change_storage_user_password", defaultValue: "Change Storage User Password") }
        static var clearAll: String { String(localized: "network.clear_all", defaultValue: "Clear All") }
        static var clickStartServiceBelowInitialize: String { String(localized: "network.click_start_service_below_initialize", defaultValue: "Click \"Start Service\" below to initialize the network storage daemon, then configure Samba / WebDAV / DLNA, shared folders, and access accounts.") }
        static var configurationMayConflictUpstreamSubnet: String { String(localized: "network.configuration_may_conflict_upstream_subnet", defaultValue: "Configuration may conflict with upstream subnet") }
        static var confirm: String { String(localized: "network.confirm", defaultValue: "Confirm") }
        static var connectionAddress: String { String(localized: "network.connection_address", defaultValue: "Connection Address") }
        static var copyPassword: String { String(localized: "network.copy_password", defaultValue: "Copy Password") }
        static var copyUsername: String { String(localized: "network.copy_username", defaultValue: "Copy Username") }
        static func currentlyDropinGatewayOnlyAvailable<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "network.currently_dropin_gateway_only_available", defaultValue: "Currently in \(p0). Drop-in Gateway is only available in Router mode.")
        }
        static func currentlyIn<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "network.currently_in", defaultValue: "Currently in \(p0)")
        }
        static var deleteAllStorageUsersPrivate: String { String(localized: "network.delete_all_storage_users_private", defaultValue: "Delete all storage users? Private shared folders will become inaccessible.") }
        static var deleteAllUsers: String { String(localized: "network.delete_all_users", defaultValue: "Delete All Users?") }
        static func deleteStorageUserTheirShare<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "network.delete_storage_user_their_share", defaultValue: "Delete storage user \"\(p0)\"? Their share permissions will also be removed.")
        }
        static var deleteUser: String { String(localized: "network.delete_user", defaultValue: "Delete User?") }
        static var directoryUnavailable: String { String(localized: "network.directory_unavailable", defaultValue: "Directory Unavailable") }
        static var dns2Optional: String { String(localized: "network.dns_2_optional", defaultValue: "DNS 2 (Optional)") }
        static var doNotAutoUpdate: String { String(localized: "network.do_not_auto_update", defaultValue: "Do Not Auto-Update") }
        static var dropinGateway: String { String(localized: "network.dropin_gateway", defaultValue: "Drop-in Gateway") }
        static var dropinGatewayEnabled: String { String(localized: "network.dropin_gateway_enabled", defaultValue: "Drop-in Gateway enabled") }
        static var dropinGatewayStaticNetworkSettings: String { String(localized: "network.dropin_gateway_static_network_settings", defaultValue: "Drop-in Gateway Static Network Settings") }
        static var eG1921681: String { String(localized: "network.e_g_192_168_1", defaultValue: "e.g. 192.168.1.2") }
        static var eGMediashare: String { String(localized: "network.e_g_mediashare", defaultValue: "e.g. MediaShare") }
        static var eGMediauser: String { String(localized: "network.e_g_mediauser", defaultValue: "e.g. mediauser") }
        static var editSharedFolder: String { String(localized: "network.edit_shared_folder", defaultValue: "Edit Shared Folder") }
        static var ejectDiskSafely: String { String(localized: "network.eject_disk_safely", defaultValue: "Eject Disk Safely?") }
        static func enable<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "network.enable", defaultValue: "Enable \(p0)")
        }
        static var enableConfigureSambaWebdavDlna: String { String(localized: "network.enable_configure_samba_webdav_dlna", defaultValue: "Enable and configure Samba, WebDAV, DLNA, and other sharing protocols") }
        static var enableDropinGatewayMode: String { String(localized: "network.enable_dropin_gateway_mode", defaultValue: "Enable Drop-in Gateway Mode") }
        static var enableThisRule: String { String(localized: "network.enable_this_rule", defaultValue: "Enable This Rule") }
        static var enterPasswordMeetsSecurityRequirements: String { String(localized: "network.enter_password_meets_security_requirements", defaultValue: "Please enter a password that meets the security requirements") }
        static var externalStorage: String { String(localized: "network.external_storage", defaultValue: "External Storage") }
        static var failedLoadDropinGatewaySettings: String { String(localized: "network.failed_load_dropin_gateway_settings", defaultValue: "Failed to load Drop-in Gateway settings") }
        static var fileServiceProtocol: String { String(localized: "network.file_service_protocol", defaultValue: "File Service Protocol") }
        static var fileServices: String { String(localized: "network.file_services", defaultValue: "File Services") }
        static var fillWithDetectedUpstreamSettings: String { String(localized: "network.fill_with_detected_upstream_settings", defaultValue: "Fill with Detected Upstream Settings") }
        static var folderAlreadySharedAcrossAll: String { String(localized: "network.folder_already_shared_across_all", defaultValue: "This folder is already shared across all supported protocols.") }
        static var folderPath: String { String(localized: "network.folder_path", defaultValue: "Folder Path") }
        static func loadingNetworkStorage<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "network.loading_network_storage", defaultValue: "Loading network storage (\(p0))...")
        }
        static var luciHttpPort: String { String(localized: "network.luci_http_port", defaultValue: "LuCI HTTP Port") }
        static var luciHttpsPort: String { String(localized: "network.luci_https_port", defaultValue: "LuCI HTTPS Port") }
        static var managementSection: String { String(localized: "network.management_section", defaultValue: "Management Section") }
        static var maximumNumberSharedFoldersReached: String { String(localized: "network.maximum_number_shared_folders_reached", defaultValue: "Maximum number of shared folders reached (10).") }
        static var mediaShareDirectory: String { String(localized: "network.media_share_directory", defaultValue: "Media Share Directory") }
        static func mount<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "network.mount", defaultValue: "Mount: \(p0)")
        }
        static var mustIncludeLeast2Digits: String { String(localized: "network.must_include_least_2_digits", defaultValue: "Must include at least 2 of: digits, lowercase, uppercase, and special characters") }
        static var n1064Characters: String { String(localized: "network.n_10_64_characters", defaultValue: "10–64 characters") }
        static var natAcceleration: String { String(localized: "network.nat_acceleration", defaultValue: "NAT Acceleration") }
        static var networkStorageServiceNotRunning: String { String(localized: "network.network_storage_service_not_running", defaultValue: "Network storage service is not running") }
        static var noBrowsableDirectoriesFoundVerify: String { String(localized: "network.no_browsable_directories_found_verify", defaultValue: "No browsable directories found (verify the disk is mounted)") }
        static var noFileSharingProtocolsAvailable: String { String(localized: "network.no_file_sharing_protocols_available", defaultValue: "No file sharing protocols available.") }
        static var noMountedUsbStorageSd: String { String(localized: "network.no_mounted_usb_storage_sd", defaultValue: "No mounted USB storage or SD card detected.") }
        static var noNetworkStorageUsersCreated: String { String(localized: "network.no_network_storage_users_created", defaultValue: "No network storage users created yet") }
        static var noPermission: String { String(localized: "network.no_permission", defaultValue: "No Permission") }
        static var noSharedFoldersYetClick: String { String(localized: "network.no_shared_folders_yet_click", defaultValue: "No shared folders yet. Click \"Add Share\" to select a directory on a storage device.") }
        static var noStorageUsersAddUser: String { String(localized: "network.no_storage_users_add_user", defaultValue: "No storage users. Add a user in User Management or enable anonymous public access.") }
        static var noteFat32DoesNotSupport: String { String(localized: "network.note_fat32_does_not_support", defaultValue: "Note: FAT32 does not support individual files larger than 4 GB.") }
        static var notePlaintextHttpVulnerableEavesdropping: String { String(localized: "network.note_plaintext_http_vulnerable_eavesdropping", defaultValue: "Note: Plaintext HTTP is vulnerable to eavesdropping. Use HTTPS on public or untrusted networks.") }
        static func on<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "network.on", defaultValue: "On · \(p0)")
        }
        static func onlyFullyAvailableRouterMode<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "network.only_fully_available_router_mode", defaultValue: "\(p0) is only fully available in Router mode. In AP / Extender / WDS / Mesh Node modes, some settings cannot be edited or will not take effect.")
        }
        static var onlyLettersDigitsAnd: String { String(localized: "network.only_letters_digits_and", defaultValue: "Only letters, digits, and !@#$%^&*()_+") }
        static func path<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "network.path", defaultValue: "Path: \(p0)")
        }
        static func permissions<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "network.permissions", defaultValue: "Permissions: \(p0)")
        }
        static var permissionsPrivateNoUsersAuthorized: String { String(localized: "network.permissions_private_no_users_authorized", defaultValue: "Permissions: Private (No Users Authorized)") }
        static var permissionsPublicReadOnly: String { String(localized: "network.permissions_public_read_only", defaultValue: "Permissions: Public (Read-Only)") }
        static var permissionsPublicReadWrite: String { String(localized: "network.permissions_public_read_write", defaultValue: "Permissions: Public (Read/Write)") }
        static var pointUpstreamRouterSDhcp: String { String(localized: "network.point_upstream_router_s_dhcp", defaultValue: "Point Upstream Router's DHCP Gateway to This Device") }
        static var pollsUpstreamDhcpEthernetLink: String { String(localized: "network.polls_upstream_dhcp_ethernet_link", defaultValue: "Polls upstream DHCP and Ethernet link status every 10 seconds.") }
        static func port<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "network.port", defaultValue: "\(p0) Port")
        }
        static var preset: String { String(localized: "network.preset", defaultValue: "Preset") }
        static var primaryDnsServerRequired: String { String(localized: "network.primary_dns_server_required", defaultValue: "Primary DNS Server (Required)") }
        static var probeAssignedIp: String { String(localized: "network.probe_assigned_ip", defaultValue: "Probe Assigned IP") }
        static var probeNow: String { String(localized: "network.probe_now", defaultValue: "Probe Now") }
        static var probing: String { String(localized: "network.probing", defaultValue: "Probing...") }
        static var protocolDisabled: String { String(localized: "network.protocol_disabled", defaultValue: "Protocol Disabled") }
        static var publicAccess: String { String(localized: "network.public_access", defaultValue: "Public Access") }
        static var readOnly: String { String(localized: "network.read_only", defaultValue: "Read-Only") }
        static var readOnlyV2: String { String(localized: "network.read_only_v2", defaultValue: "Read-Only") }
        static var readWrite: String { String(localized: "network.read_write", defaultValue: "Read/Write") }
        static var readWriteV2: String { String(localized: "network.read_write_v2", defaultValue: "Read/Write") }
        static var readingStorageDirectory: String { String(localized: "network.reading_storage_directory", defaultValue: "Reading storage directory...") }
        static var reloadFolder: String { String(localized: "network.reload_folder", defaultValue: "Reload Folder") }
        static var removeAll: String { String(localized: "network.remove_all", defaultValue: "Remove All") }
        static var removeAllNetworkSharesDisk: String { String(localized: "network.remove_all_network_shares_disk", defaultValue: "Remove all network shares? Disk data will not be deleted.") }
        static var removeAllShares: String { String(localized: "network.remove_all_shares", defaultValue: "Remove All Shares?") }
        static func removeShareFilesDiskWill<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
            let p0 = String(describing: arg0)
            let p1 = String(describing: arg1)
            return String(localized: "network.remove_share_files_disk_will", defaultValue: "Remove \(p0) share \"\(p1)\"? Files on disk will not be deleted.")
        }
        static var removeSharedFolder: String { String(localized: "network.remove_shared_folder", defaultValue: "Remove Shared Folder?") }
        static var routerModeExtensionActDrop: String { String(localized: "network.router_mode_extension_act_drop", defaultValue: "Router mode extension: act as a drop-in gateway to handle LAN traffic, ad blocking, or VPN forwarding without replacing your main router.") }
        static var routerModeOnly: String { String(localized: "network.router_mode_only", defaultValue: "Router Mode Only") }
        static var safelyEject: String { String(localized: "network.safely_eject", defaultValue: "Safely Eject") }
        static func safelyEjectWaitUntilEjection<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
            let p0 = String(describing: arg0)
            let p1 = String(describing: arg1)
            return String(localized: "network.safely_eject_wait_until_ejection", defaultValue: "Safely eject \(p0) (\(p1))? Wait until ejection completes before unplugging.")
        }
        static var savePassword: String { String(localized: "network.save_password", defaultValue: "Save Password") }
        static var saveSettings: String { String(localized: "network.save_settings", defaultValue: "Save Settings") }
        static var scheduledPeriodicUpdate: String { String(localized: "network.scheduled_periodic_update", defaultValue: "Scheduled Periodic Update") }
        static var sdCard: String { String(localized: "network.sd_card", defaultValue: "SD Card") }
        static var secondaryDnsServerOptional: String { String(localized: "network.secondary_dns_server_optional", defaultValue: "Secondary DNS Server (Optional)") }
        static var selectFolder: String { String(localized: "network.select_folder", defaultValue: "Select Folder") }
        static func selectFolderFormatted<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "network.select_folder_formatted", defaultValue: "Select Folder \(p0)")
        }
        static var selectFolderPath: String { String(localized: "network.select_folder_path", defaultValue: "Select Folder Path") }
        static var selectMediaShareFolder: String { String(localized: "network.select_media_share_folder", defaultValue: "Select Media Share Folder") }
        static func serviceCurrentlyStoppedProtocolShare<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "network.service_currently_stopped_protocol_share", defaultValue: "The \(p0) service is currently stopped; protocol, share, and user endpoints are unavailable")
        }
        static func shareAccessAddress<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "network.share_access_address", defaultValue: "Share Access Address (\(p0))")
        }
        static var shareNameSamba: String { String(localized: "network.share_name_samba", defaultValue: "Share Name (Samba)") }
        static var sharedFolders: String { String(localized: "network.shared_folders", defaultValue: "Shared Folders") }
        static func sharedFolders10SambaWebdav<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "network.shared_folders_10_samba_webdav", defaultValue: "Shared folders \(p0)/10 · Samba & WebDAV supported")
        }
        static var sharingProtocol: String { String(localized: "network.sharing_protocol", defaultValue: "Sharing Protocol") }
        static var starting: String { String(localized: "network.starting", defaultValue: "Starting...") }
        static var staticIpAddress: String { String(localized: "network.static_ip_address", defaultValue: "Static IP Address") }
        static var subnetMask30: String { String(localized: "network.subnet_mask_30", defaultValue: "Subnet Mask (<= /30)") }
        static var systemRules: String { String(localized: "network.system_rules", defaultValue: "System Rules") }
        static var tapS2sVpnBridgeMode: String { String(localized: "network.tap_s2s_vpn_bridge_mode", defaultValue: "TAP-S2S VPN bridge mode enabled") }
        static var trafficRoutingMode: String { String(localized: "network.traffic_routing_mode", defaultValue: "Traffic Routing Mode") }
        static func transportProtocol<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "network.transport_protocol", defaultValue: "\(p0) Transport Protocol")
        }
        static var tryAdjustingYourSearchKeywords: String { String(localized: "network.try_adjusting_your_search_keywords", defaultValue: "Try adjusting your search keywords.") }
        static var unspecified: String { String(localized: "network.unspecified", defaultValue: "Unspecified") }
        static var untitledRule: String { String(localized: "network.untitled_rule", defaultValue: "Untitled Rule") }
        static var updateOnEveryReboot: String { String(localized: "network.update_on_every_reboot", defaultValue: "Update on Every Reboot") }
        static var upstreamDns: String { String(localized: "network.upstream_dns", defaultValue: "Upstream DNS") }
        static var upstreamGateway: String { String(localized: "network.upstream_gateway", defaultValue: "Upstream Gateway") }
        static var upstreamGatewayIp: String { String(localized: "network.upstream_gateway_ip", defaultValue: "Upstream Gateway IP") }
        static var upstreamNetworkProbeStatus: String { String(localized: "network.upstream_network_probe_status", defaultValue: "Upstream Network Probe Status") }
        static var usedAuthenticationPrivateSambaWebdav: String { String(localized: "network.used_authentication_private_samba_webdav", defaultValue: "Used for authentication on private Samba / WebDAV shared folders") }
        static var userAccessManagement: String { String(localized: "network.user_access_management", defaultValue: "User Access Management") }
        static var userManagement: String { String(localized: "network.user_management", defaultValue: "User Management") }
        static var username464AlphanumericCharacters: String { String(localized: "network.username_4_64_alphanumeric_characters", defaultValue: "Username (4–64 alphanumeric characters)") }

        enum ACL {
            static func aclRules<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.acl.acl_rules", defaultValue: "ACL Rules (\(p0))")
            }
            static var action: String { String(localized: "network.acl.action", defaultValue: "Action") }
            static var addAclRule: String { String(localized: "network.acl.add_acl_rule", defaultValue: "Add ACL Rule") }
            static var addAddress: String { String(localized: "network.acl.add_address", defaultValue: "Add Address") }
            static var anyPort: String { String(localized: "network.acl.any_port", defaultValue: "Any Port") }
            static var clearAllAclRules: String { String(localized: "network.acl.clear_all_acl_rules", defaultValue: "Clear All ACL Rules") }
            static var clickAddRuleTopRight: String { String(localized: "network.acl.click_add_rule_top_right", defaultValue: "Click \"Add Rule\" in the top-right corner to create an access control policy.") }
            static var commonPorts: String { String(localized: "network.acl.common_ports", defaultValue: "Common Ports") }
            static var deleteAclRule: String { String(localized: "network.acl.delete_acl_rule", defaultValue: "Delete ACL Rule") }
            static func deleteAclRuleFormatted<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.acl.delete_acl_rule_formatted", defaultValue: "Delete ACL rule \"\(p0)\"?")
            }
            static func deleteAllAclRules<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.acl.delete_all_acl_rules", defaultValue: "Delete all \(p0) ACL rules?")
            }
            static var deleteRule: String { String(localized: "network.acl.delete_rule", defaultValue: "Delete Rule") }
            static var deny: String { String(localized: "network.acl.deny", defaultValue: "Deny") }
            static var destinationIpCidrLeaveBlank: String { String(localized: "network.acl.destination_ip_cidr_leave_blank", defaultValue: "Destination IP / CIDR (leave blank for Any)") }
            static var destinationPortBlankAnyE: String { String(localized: "network.acl.destination_port_blank_any_e", defaultValue: "Destination Port (blank = Any, e.g., 443 or 8000-8010)") }
            static var destinationTraffic: String { String(localized: "network.acl.destination_traffic", defaultValue: "Destination Traffic") }
            static var destinationZone: String { String(localized: "network.acl.destination_zone", defaultValue: "Destination Zone") }
            static var editAclRule: String { String(localized: "network.acl.edit_acl_rule", defaultValue: "Edit ACL Rule") }
            static var ipOrCidrBlankAny: String { String(localized: "network.acl.ip_or_cidr_blank_any", defaultValue: "IP or CIDR (Blank = Any)") }
            static var ipProtocolFamily: String { String(localized: "network.acl.ip_protocol_family", defaultValue: "IP Protocol Family") }
            static var matchIpv4Ipv6PortTraffic: String { String(localized: "network.acl.match_ipv4_ipv6_port_traffic", defaultValue: "Match IPv4/IPv6 and port traffic across zones (LAN / WAN / Guest / IoT / VPN) in order and apply ACCEPT or DROP policies.") }
            static var moveRuleDown: String { String(localized: "network.acl.move_rule_down", defaultValue: "Move Rule Down") }
            static var moveRuleUp: String { String(localized: "network.acl.move_rule_up", defaultValue: "Move Rule Up") }
            static var n132CharactersMustUnique: String { String(localized: "network.acl.n_1_32_characters_must_unique", defaultValue: "1–32 characters, must be unique") }
            static var noAclRules: String { String(localized: "network.acl.no_acl_rules", defaultValue: "No ACL rules") }
            static var noMatchingAclRulesFound: String { String(localized: "network.acl.no_matching_acl_rules_found", defaultValue: "No matching ACL rules found") }
            static var removeEntry: String { String(localized: "network.acl.remove_entry", defaultValue: "Remove Entry") }
            static var searchRuleNameZoneIp: String { String(localized: "network.acl.search_rule_name_zone_ip", defaultValue: "Search rule name, zone, or IP...") }
            static var sourceIpCidrLeaveBlank: String { String(localized: "network.acl.source_ip_cidr_leave_blank", defaultValue: "Source IP / CIDR (leave blank for Any)") }
            static var sourcePortBlankAnyE: String { String(localized: "network.acl.source_port_blank_any_e", defaultValue: "Source Port (blank = Any, e.g., 80 or 8000-8010)") }
            static var sourceTraffic: String { String(localized: "network.acl.source_traffic", defaultValue: "Source Traffic") }
            static var sourceZone: String { String(localized: "network.acl.source_zone", defaultValue: "Source Zone") }
        }

        enum DNS {
            static var adguardHomeIsManagingDns: String { String(localized: "network.dns.adguard_home_is_managing_dns", defaultValue: "AdGuard Home is managing DNS") }
            static var advancedDnsOptions: String { String(localized: "network.dns.advanced_dns_options", defaultValue: "Advanced DNS Options") }
            static func allClientDnsQueriesHandled<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.dns.all_client_dns_queries_handled", defaultValue: "All client DNS queries are handled by AdGuard Home (current upstream: \(p0)); manual DNS settings are disabled.")
            }
            static var allClientDnsRequestsHandled: String { String(localized: "network.dns.all_client_dns_requests_handled", defaultValue: "All client DNS requests are handled by AdGuard Home; the manual DNS form is disabled.") }
            static var allowResolutionViaLanLocal: String { String(localized: "network.dns.allow_resolution_via_lan_local", defaultValue: "Allow resolution via LAN local DNS server") }
            static var astrowarpCollaborativeModeActiveAll: String { String(localized: "network.dns.astrowarp_collaborative_mode_active_all", defaultValue: "AstroWarp collaborative mode is active. All DNS requests are forwarded through the AstroWarp tunnel, and manual DNS settings are locked.") }
            static var astrowarpIsManagingDns: String { String(localized: "network.dns.astrowarp_is_managing_dns", defaultValue: "AstroWarp is managing DNS") }
            static var autoDnsMode: String { String(localized: "network.dns.auto_dns_mode", defaultValue: "Auto DNS Mode") }
            static var barkParentalControlsCompatibility: String { String(localized: "network.dns.bark_parental_controls_compatibility", defaultValue: "Bark Parental Controls Compatibility") }
            static var blockPrivateIpResponsesPublic: String { String(localized: "network.dns.block_private_ip_responses_public", defaultValue: "Block private IP responses from public DNS servers to prevent LAN DNS rebinding attacks.") }
            static var configurationValidationFailed: String { String(localized: "network.dns.configuration_validation_failed", defaultValue: "Configuration validation failed") }
            static var controlDAccountType: String { String(localized: "network.dns.control_d_account_type", defaultValue: "Control D Account Type") }
            static var currentlyUsingCustomStaticDns: String { String(localized: "network.dns.currently_using_custom_static_dns", defaultValue: "Currently using custom static DNS servers.") }
            static func currentlyUsingEncryptedDns<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.dns.currently_using_encrypted_dns", defaultValue: "Currently using Encrypted DNS (\(p0)).")
            }
            static var customEncryptedDnsServers1: String { String(localized: "network.dns.custom_encrypted_dns_servers_1", defaultValue: "Custom Encrypted DNS Servers (1–5)") }
            static func deleteServer<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.dns.delete_server", defaultValue: "Delete Server \(p0)")
            }
            static var dns1Required: String { String(localized: "network.dns.dns_1_required", defaultValue: "DNS 1 (Required)") }
            static var dns3Optional: String { String(localized: "network.dns.dns_3_optional", defaultValue: "DNS 3 (Optional)") }
            static var dns4Optional: String { String(localized: "network.dns.dns_4_optional", defaultValue: "DNS 4 (Optional)") }
            static var dnsAddressesObtainedRouterUpstream: String { String(localized: "network.dns.dns_addresses_obtained_router_upstream", defaultValue: "DNS addresses obtained by the router from upstream interfaces (auto-refreshes every 10s).") }
            static var dnsMode: String { String(localized: "network.dns.dns_mode", defaultValue: "DNS Mode") }
            static var dnsModeServerConfiguration: String { String(localized: "network.dns.dns_mode_server_configuration", defaultValue: "DNS Mode & Server Configuration") }
            static var dnsOptions: String { String(localized: "network.dns.dns_options", defaultValue: "DNS Options") }
            static var dnsRebindProtection: String { String(localized: "network.dns.dns_rebind_protection", defaultValue: "DNS Rebind Protection") }
            static var dnsServersPushedActiveVpn: String { String(localized: "network.dns.dns_servers_pushed_active_vpn", defaultValue: "DNS servers pushed by the active VPN tunnel.") }
            static var eG22355: String { String(localized: "network.dns.e_g_223_5_5", defaultValue: "e.g. 223.5.5.5 or 8.8.8.8#53") }
            static var eGAbc123DeviceAbc123: String { String(localized: "network.dns.e_g_abc123_device_abc123", defaultValue: "e.g. abc123 or device-abc123") }
            static var editHosts: String { String(localized: "network.dns.edit_hosts", defaultValue: "Edit Hosts") }
            static var editLocalHosts: String { String(localized: "network.dns.edit_local_hosts", defaultValue: "Edit Local Hosts") }
            static var enableManualDnsTurnOff: String { String(localized: "network.dns.enable_manual_dns_turn_off", defaultValue: "Enable Manual DNS (turn off for automatic)") }
            static var encryptedDnsProvider: String { String(localized: "network.dns.encrypted_dns_provider", defaultValue: "Encrypted DNS Provider") }
            static var endpointUrl: String { String(localized: "network.dns.endpoint_url", defaultValue: "Endpoint URL") }
            static var enterControlDResolverId: String { String(localized: "network.dns.enter_control_d_resolver_id", defaultValue: "Enter your Control D Resolver ID") }
            static var enterServerUrlEG: String { String(localized: "network.dns.enter_server_url_e_g", defaultValue: "Enter server URL, e.g., tls://1.1.1.1 or https://dns.google/dns-query") }
            static var forceAllClientsUseRouter: String { String(localized: "network.dns.force_all_clients_use_router", defaultValue: "Force All Clients to Use Router DNS") }
            static var forceDnsMayOverrideBark: String { String(localized: "network.dns.force_dns_may_override_bark", defaultValue: "Force DNS may override Bark or custom DNS resolution policies on some devices.") }
            static var formatGuide: String { String(localized: "network.dns.format_guide", defaultValue: "Format Guide") }
            static var freeIdDefaultP02: String { String(localized: "network.dns.free_id_default_p0_2", defaultValue: "Free ID (Default p0, 2–100 alphanumeric or hyphens)") }
            static var freeNodePresets: String { String(localized: "network.dns.free_node_presets", defaultValue: "Free Node Presets") }
            static var freePresetNodes: String { String(localized: "network.dns.free_preset_nodes", defaultValue: "Free Preset Nodes") }
            static var goToTorNetwork: String { String(localized: "network.dns.go_to_tor_network", defaultValue: "Go to Tor Network") }
            static var hostsSyntaxError: String { String(localized: "network.dns.hosts_syntax_error", defaultValue: "Hosts Syntax Error") }
            static var interceptDnsRequestsLanDevices: String { String(localized: "network.dns.intercept_dns_requests_lan_devices", defaultValue: "Intercept DNS requests from LAN devices to external port 53 and redirect them to the router.") }
            static func invalidFormatOnLineS<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.dns.invalid_format_on_line_s", defaultValue: "Invalid format on line(s): \(p0).")
            }
            static var ipv4Ipv6IpPort: String { String(localized: "network.dns.ipv4_ipv6_ip_port", defaultValue: "IPv4 / IPv6 / IP#Port") }
            static var ipv6OrFallbackIpv4: String { String(localized: "network.dns.ipv6_or_fallback_ipv4", defaultValue: "IPv6 or Fallback IPv4") }
            static var manualDnsEnabledOverridesGlobal: String { String(localized: "network.dns.manual_dns_enabled_overrides_global", defaultValue: "Manual DNS Enabled (Overrides Global & VPN)") }
            static var nextdnsProfileIdOptional6: String { String(localized: "network.dns.nextdns_profile_id_optional_6", defaultValue: "NextDNS Profile ID (Optional, 6+ alphanumeric or hyphens)") }
            static var noActiveVpnTunnelDns: String { String(localized: "network.dns.no_active_vpn_tunnel_dns", defaultValue: "No active VPN tunnel DNS") }
            static var noServerAddressAddedYet: String { String(localized: "network.dns.no_server_address_added_yet", defaultValue: "No server address added yet.") }
            static var noWanDnsRecords: String { String(localized: "network.dns.no_wan_dns_records", defaultValue: "No WAN DNS records") }
            static var oneEntryPerLineIp: String { String(localized: "network.dns.one_entry_per_line_ip", defaultValue: "One entry per line in \"IP Address + Space + Hostname\" format (e.g., 192.168.8.10 nas.local). Supports IPv4 and IPv6.") }
            static var overrideDnsAllVpnClients: String { String(localized: "network.dns.override_dns_all_vpn_clients", defaultValue: "\"Override DNS for All VPN Clients\" is disabled: VPN tunnel traffic uses DNS pushed by the VPN server, and non-VPN traffic uses the manual DNS below.") }
            static var overrideDnsSettingsAllVpn: String { String(localized: "network.dns.override_dns_settings_all_vpn", defaultValue: "Override DNS Settings for All VPN Clients") }
            static var popularDomesticDns: String { String(localized: "network.dns.popular_domestic_dns", defaultValue: "Popular Domestic DNS") }
            static var popularGlobalDns: String { String(localized: "network.dns.popular_global_dns", defaultValue: "Popular Global DNS") }
            static var premiumResolverId: String { String(localized: "network.dns.premium_resolver_id", defaultValue: "Premium Resolver ID") }
            static var provider: String { String(localized: "network.dns.provider", defaultValue: "Provider") }
            static var providerReturnedNoServerList: String { String(localized: "network.dns.provider_returned_no_server_list", defaultValue: "The provider returned no server list.") }
            static var quickFillPreset: String { String(localized: "network.dns.quick_fill_preset", defaultValue: "Quick Fill Preset") }
            static var readingHosts: String { String(localized: "network.dns.reading_hosts", defaultValue: "Reading Hosts...") }
            static var reload: String { String(localized: "network.dns.reload", defaultValue: "Reload") }
            static var resolverId232Alphanumeric: String { String(localized: "network.dns.resolver_id_2_32_alphanumeric", defaultValue: "Resolver ID (2–32 alphanumeric characters)") }
            static var routerAutomaticallyUsesDnsServers: String { String(localized: "network.dns.router_automatically_uses_dns_servers", defaultValue: "The router automatically uses DNS servers assigned by upstream WAN interfaces (and active VPN tunnels).") }
            static var selectServerNode: String { String(localized: "network.dns.select_server_node", defaultValue: "Select Server Node") }
            static var serverAddressAlreadyList: String { String(localized: "network.dns.server_address_already_list", defaultValue: "This server address is already in the list.") }
            static var staticDnsServers: String { String(localized: "network.dns.static_dns_servers", defaultValue: "Static DNS Servers") }
            static var supportsAutomaticDnsManualStatic: String { String(localized: "network.dns.supports_automatic_dns_manual_static", defaultValue: "Supports automatic DNS, manual static DNS (up to 4 entries with IP#port and presets), and encrypted DNS (DoT / DoH / DoQ / ODoH / DNSCrypt).") }
            static var switchToOverrideVpn: String { String(localized: "network.dns.switch_to_override_vpn", defaultValue: "Switch to Override VPN") }
            static var torEnabledAllDnsQueries: String { String(localized: "network.dns.tor_enabled_all_dns_queries", defaultValue: "Tor is enabled. All DNS queries are resolved over the Tor network, and manual DNS settings are locked.") }
            static var torIsManagingDns: String { String(localized: "network.dns.tor_is_managing_dns", defaultValue: "Tor is managing DNS") }
            static var unassigned: String { String(localized: "network.dns.unassigned", defaultValue: "Unassigned") }
            static var vpnManualDnsSplitTunneling: String { String(localized: "network.dns.vpn_manual_dns_split_tunneling", defaultValue: "VPN & manual DNS split-tunneling active") }
            static var vpnTunnelDns: String { String(localized: "network.dns.vpn_tunnel_dns", defaultValue: "VPN Tunnel DNS") }
            static var wanInterfaceDns: String { String(localized: "network.dns.wan_interface_dns", defaultValue: "WAN Interface DNS") }
        }

        enum Ethernet {
            static var allowTrunkVlan: String { String(localized: "network.ethernet.allow_trunk_vlan", defaultValue: "Allow Trunk VLAN") }
            static var allowedTrunkVlanTags: String { String(localized: "network.ethernet.allowed_trunk_vlan_tags", defaultValue: "Allowed Trunk VLAN Tags") }
            static var autoRotateRandomMac: String { String(localized: "network.ethernet.auto_rotate_random_mac", defaultValue: "Auto-Rotate Random MAC") }
            static var cloneMacAddressAaBb: String { String(localized: "network.ethernet.clone_mac_address_aa_bb", defaultValue: "Clone MAC Address (AA:BB:CC:DD:EE:FF)") }
            static var configurePort: String { String(localized: "network.ethernet.configure_port", defaultValue: "Configure Port") }
            static func configurePortFormatted<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "network.ethernet.configure_port_formatted", defaultValue: "Configure Port: \(p0) (\(p1))")
            }
            static var connectedPorts: String { String(localized: "network.ethernet.connected_ports", defaultValue: "Connected Ports") }
            static var currentMac: String { String(localized: "network.ethernet.current_mac", defaultValue: "Current MAC") }
            static var currentWanPort: String { String(localized: "network.ethernet.current_wan_port", defaultValue: "Current WAN Port") }
            static var days: String { String(localized: "network.ethernet.days", defaultValue: "Days") }
            static func daysFormatted<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.ethernet.days_formatted", defaultValue: "\(p0) days")
            }
            static var factoryMac: String { String(localized: "network.ethernet.factory_mac", defaultValue: "Factory MAC") }
            static var inserted: String { String(localized: "network.ethernet.inserted", defaultValue: "Inserted") }
            static var lanMode: String { String(localized: "network.ethernet.lan_mode", defaultValue: "LAN Mode") }
            static var lanPortVlanSettings: String { String(localized: "network.ethernet.lan_port_vlan_settings", defaultValue: "LAN Port VLAN Settings") }
            static var linkSpeed: String { String(localized: "network.ethernet.link_speed", defaultValue: "Link Speed") }
            static var macMode: String { String(localized: "network.ethernet.mac_mode", defaultValue: "MAC Mode") }
            static var manageWanLanRoleSwitching: String { String(localized: "network.ethernet.manage_wan_lan_role_switching", defaultValue: "Manage WAN/LAN role switching for physical Ethernet ports, WAN MAC cloning/randomization, and 802.1Q VLAN Trunk configuration on LAN ports.") }
            static var n0DropUntaggedPackets: String { String(localized: "network.ethernet.n_0_drop_untagged_packets", defaultValue: "0 (Drop untagged packets)") }
            static var n0DropUntaggedPacketsV2: String { String(localized: "network.ethernet.n_0_drop_untagged_packets_v2", defaultValue: "0 — Drop untagged packets") }
            static var n2WanPortsAlreadyActive: String { String(localized: "network.ethernet.n_2_wan_ports_already_active", defaultValue: "2 WAN ports are already active (router limit reached). Cannot switch another port to WAN.") }
            static var nativeNetworkPvid: String { String(localized: "network.ethernet.native_network_pvid", defaultValue: "Native Network (PVID)") }
            static var nativeVlanPvid: String { String(localized: "network.ethernet.native_vlan_pvid", defaultValue: "Native VLAN (PVID)") }
            static var noEthernetPortDataDetected: String { String(localized: "network.ethernet.no_ethernet_port_data_detected", defaultValue: "No ethernet port data detected. Click Refresh in the top right.") }
            static var noPortInformation: String { String(localized: "network.ethernet.no_port_information", defaultValue: "No port information") }
            static var notConfigured: String { String(localized: "network.ethernet.not_configured", defaultValue: "Not Configured") }
            static var notInserted: String { String(localized: "network.ethernet.not_inserted", defaultValue: "Not Inserted") }
            static var noteUnplugEthernetCableBefore: String { String(localized: "network.ethernet.note_unplug_ethernet_cable_before", defaultValue: "Note: Unplug the Ethernet cable before switching this port from WAN to LAN, or the router will reject the change (-3 / 20015016).") }
            static var physicalPorts: String { String(localized: "network.ethernet.physical_ports", defaultValue: "Physical Ports") }
            static var physicalPortsOverview: String { String(localized: "network.ethernet.physical_ports_overview", defaultValue: "Physical Ports Overview") }
            static func portGroup<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.ethernet.port_group", defaultValue: "Port Group: \(p0)")
            }
            static var portMode: String { String(localized: "network.ethernet.port_mode", defaultValue: "Port Mode") }
            static var portStatusConfiguration: String { String(localized: "network.ethernet.port_status_configuration", defaultValue: "Port Status & Configuration") }
            static var quickFillFromOnlineClients: String { String(localized: "network.ethernet.quick_fill_from_online_clients", defaultValue: "Quick-Fill from Online Clients") }
            static var randomUnicastMac: String { String(localized: "network.ethernet.random_unicast_mac", defaultValue: "Random Unicast MAC") }
            static var randomizationPolicy: String { String(localized: "network.ethernet.randomization_policy", defaultValue: "Randomization Policy") }
            static var regenerate: String { String(localized: "network.ethernet.regenerate", defaultValue: "Regenerate") }
            static var sfpModule: String { String(localized: "network.ethernet.sfp_module", defaultValue: "SFP Module") }
            static var supportsWanLanSwitching: String { String(localized: "network.ethernet.supports_wan_lan_switching", defaultValue: "Supports WAN/LAN Switching") }
            static var updateInterval1180Days: String { String(localized: "network.ethernet.update_interval_1_180_days", defaultValue: "Update Interval (1–180 days)") }
            static var updatePolicy: String { String(localized: "network.ethernet.update_policy", defaultValue: "Update Policy") }
            static func updatesEveryDays<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.ethernet.updates_every_days", defaultValue: "Updates every \(p0) days")
            }
            static var vlanMode: String { String(localized: "network.ethernet.vlan_mode", defaultValue: "VLAN Mode") }
            static var wanMacAddressSettings: String { String(localized: "network.ethernet.wan_mac_address_settings", defaultValue: "WAN MAC Address Settings") }
            static var wanMode: String { String(localized: "network.ethernet.wan_mode", defaultValue: "WAN Mode") }
            static var whenPvid1PrimaryNetwork: String { String(localized: "network.ethernet.when_pvid_1_primary_network", defaultValue: "When PVID > 1, primary network VLAN 1 cannot also be a Trunk tag.") }
        }

        enum Firewall {
            static var addPortForwarding: String { String(localized: "network.firewall.add_port_forwarding", defaultValue: "Add Port Forwarding") }
            static var addPortForwardingRule: String { String(localized: "network.firewall.add_port_forwarding_rule", defaultValue: "Add Port Forwarding Rule") }
            static var applyDmzSettings: String { String(localized: "network.firewall.apply_dmz_settings", defaultValue: "Apply DMZ Settings") }
            static var clearAllPortForwardingRules: String { String(localized: "network.firewall.clear_all_port_forwarding_rules", defaultValue: "Clear All Port Forwarding Rules") }
            static var clickAddPortForwardTop: String { String(localized: "network.firewall.click_add_port_forward_top", defaultValue: "Click \"Add Port Forward\" in the top-right toolbar to create a rule.") }
            static var currentBehaviorMatchDmzForwarding: String { String(localized: "network.firewall.current_behavior_match_dmz_forwarding", defaultValue: "Current behavior: Match DMZ forwarding first, then the port forwarding rules below.") }
            static var currentBehaviorMatchPortForwarding: String { String(localized: "network.firewall.current_behavior_match_port_forwarding", defaultValue: "Current behavior: Match port forwarding rules first, then forward unmatched traffic to the DMZ host.") }
            static func deleteAllPortForwardingRules<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.firewall.delete_all_port_forwarding_rules", defaultValue: "Delete all \(p0) port forwarding rules? This action cannot be undone.")
            }
            static var deleteForwardingRule: String { String(localized: "network.firewall.delete_forwarding_rule", defaultValue: "Delete Forwarding Rule") }
            static var deletePortForwardingRule: String { String(localized: "network.firewall.delete_port_forwarding_rule", defaultValue: "Delete Port Forwarding Rule") }
            static func deletePortForwardingRuleFormatted<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.firewall.delete_port_forwarding_rule_formatted", defaultValue: "Delete port forwarding rule \"\(p0)\"?")
            }
            static var dmzHost: String { String(localized: "network.firewall.dmz_host", defaultValue: "DMZ Host") }
            static var dmzHostIpv4AddressE: String { String(localized: "network.firewall.dmz_host_ipv4_address_e", defaultValue: "DMZ Host IPv4 Address (e.g. 192.168.8.50)") }
            static var dmzRulesTakePrecedenceOver: String { String(localized: "network.firewall.dmz_rules_take_precedence_over", defaultValue: "DMZ rules take precedence over port forwarding rules") }
            static var eG1921688: String { String(localized: "network.firewall.e_g_192_168_8", defaultValue: "e.g. 192.168.8.50") }
            static var eG8080008010: String { String(localized: "network.firewall.e_g_80_8000_8010", defaultValue: "e.g., 80 or 8000-8010 (range ≤ 99)") }
            static var editPortForwardingRule: String { String(localized: "network.firewall.edit_port_forwarding_rule", defaultValue: "Edit Port Forwarding Rule") }
            static var enableDmz: String { String(localized: "network.firewall.enable_dmz", defaultValue: "Enable DMZ") }
            static var exposeSpecifiedLanHostPublic: String { String(localized: "network.firewall.expose_specified_lan_host_public", defaultValue: "Expose a specified LAN host to the public internet (inbound traffic not matching port forwarding rules is forwarded directly to this host).") }
            static var externalInbound: String { String(localized: "network.firewall.external_inbound", defaultValue: "External Inbound") }
            static var externalPort: String { String(localized: "network.firewall.external_port", defaultValue: "External Port") }
            static var externalZone: String { String(localized: "network.firewall.external_zone", defaultValue: "External Zone") }
            static var forwardPortTrafficExternalZones: String { String(localized: "network.firewall.forward_port_traffic_external_zones", defaultValue: "Forward port traffic from external zones such as WAN or VPN to a specified LAN host and port (single port range span up to 99).") }
            static var internalDestination: String { String(localized: "network.firewall.internal_destination", defaultValue: "Internal Destination") }
            static var internalHostIpv4: String { String(localized: "network.firewall.internal_host_ipv4", defaultValue: "Internal Host IPv4") }
            static var internalPort: String { String(localized: "network.firewall.internal_port", defaultValue: "Internal Port") }
            static var internalZone: String { String(localized: "network.firewall.internal_zone", defaultValue: "Internal Zone") }
            static var leaveBlankMatchExternalPort: String { String(localized: "network.firewall.leave_blank_match_external_port", defaultValue: "Leave blank to match external port") }
            static var moveForwardingRuleDown: String { String(localized: "network.firewall.move_forwarding_rule_down", defaultValue: "Move Forwarding Rule Down") }
            static var moveForwardingRuleUp: String { String(localized: "network.firewall.move_forwarding_rule_up", defaultValue: "Move Forwarding Rule Up") }
            static var noPortForwardingRules: String { String(localized: "network.firewall.no_port_forwarding_rules", defaultValue: "No port forwarding rules") }
            static var optionalCannotDmzUp32: String { String(localized: "network.firewall.optional_cannot_dmz_up_32", defaultValue: "Optional, cannot be DMZ, up to 32 characters") }
            static func rulesTotal<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.firewall.rules_total", defaultValue: "\(p0) rules total")
            }
            static var searchRuleNamePortInternal: String { String(localized: "network.firewall.search_rule_name_port_internal", defaultValue: "Search rule name, port, or internal IP...") }
            static var selectDeviceIp: String { String(localized: "network.firewall.select_device_ip", defaultValue: "Select Device IP") }
            static var selectIp: String { String(localized: "network.firewall.select_ip", defaultValue: "Select IP") }
        }

        enum IPv6 {
            static var applyingNewIpv6SettingsStatus: String { String(localized: "network.ipv6.applying_new_ipv6_settings_status", defaultValue: "Applying new IPv6 settings. Status will auto-refresh in about 10 seconds...") }
            static var automaticAuto: String { String(localized: "network.ipv6.automatic_auto", defaultValue: "Automatic (Auto)") }
            static var basicIpv6Configuration: String { String(localized: "network.ipv6.basic_ipv6_configuration", defaultValue: "Basic IPv6 Configuration") }
            static var configureLanIpv6AddressAssignment: String { String(localized: "network.ipv6.configure_lan_ipv6_address_assignment", defaultValue: "Configure LAN IPv6 address assignment and IPv6 DNS resolution policies.") }
            static var disableIpv6: String { String(localized: "network.ipv6.disable_ipv6", defaultValue: "Disable IPv6?") }
            static var disableIpv6Question: String { String(localized: "network.ipv6.disable_ipv6_question", defaultValue: "Disable IPv6?") }
            static var disablingIpv6StopsLanDevices: String { String(localized: "network.ipv6.disabling_ipv6_stops_lan_devices", defaultValue: "Disabling IPv6 stops LAN devices from using IPv6 for DNS resolution and internet access; any configured static IPv6 DNS will no longer take effect.") }
            static var eG240032001: String { String(localized: "network.ipv6.e_g_2400_3200_1", defaultValue: "e.g. 2400:3200::1") }
            static var eG24003200Baba: String { String(localized: "network.ipv6.e_g_2400_3200_baba", defaultValue: "e.g. 2400:3200:baba::1") }
            static var eGFd050e258607: String { String(localized: "network.ipv6.e_g_fd05_0e25_8607", defaultValue: "e.g. fd05:0e25:8607::1/64") }
            static var enableIpv6: String { String(localized: "network.ipv6.enable_ipv6", defaultValue: "Enable IPv6") }
            static func enablingSwitchingIpv6ModeMay<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.ipv6.enabling_switching_ipv6_mode_may", defaultValue: "Enabling or switching IPv6 mode may affect: \(p0). In Passthrough mode, the router forces upstream automatic DNS.")
            }
            static var featureCompatibility: String { String(localized: "network.ipv6.feature_compatibility", defaultValue: "Feature Compatibility") }
            static var goodcloudRemoteControl: String { String(localized: "network.ipv6.goodcloud_remote_control", defaultValue: "GoodCloud Remote Control") }
            static var ipv6DnsAcquisition: String { String(localized: "network.ipv6.ipv6_dns_acquisition", defaultValue: "IPv6 DNS Acquisition") }
            static var ipv6Network: String { String(localized: "network.ipv6.ipv6_network", defaultValue: "IPv6 Network") }
            static var lanIpv6Mode: String { String(localized: "network.ipv6.lan_ipv6_mode", defaultValue: "LAN IPv6 Mode") }
            static var manual: String { String(localized: "network.ipv6.manual", defaultValue: "Manual") }
            static var portForwarding: String { String(localized: "network.ipv6.port_forwarding", defaultValue: "Port Forwarding") }
            static var primaryIpv6DnsRequired: String { String(localized: "network.ipv6.primary_ipv6_dns_required", defaultValue: "Primary IPv6 DNS (Required)") }
            static var reloading10s: String { String(localized: "network.ipv6.reloading_10s", defaultValue: "Reloading (10s)...") }
            static var reloadingIpv6Stack: String { String(localized: "network.ipv6.reloading_ipv6_stack", defaultValue: "Reloading IPv6 stack") }
            static var secondaryIpv6DnsOptional: String { String(localized: "network.ipv6.secondary_ipv6_dns_optional", defaultValue: "Secondary IPv6 DNS (Optional)") }
            static var staticLanIpv6AddressPrefix: String { String(localized: "network.ipv6.static_lan_ipv6_address_prefix", defaultValue: "Static LAN IPv6 Address / Prefix (/48–/64)") }
        }

        enum Mgmt {
            static var addWhitelistIp: String { String(localized: "network.mgmt.add_whitelist_ip", defaultValue: "Add Whitelist IP") }
            static var adminAccessControlLetsYou: String { String(localized: "network.mgmt.admin_access_control_lets_you", defaultValue: "Admin access control lets you manage local access ports and remote access permissions in the current network mode.") }
            static var allPortsTimeoutsMustValid: String { String(localized: "network.mgmt.all_ports_timeouts_must_valid", defaultValue: "All ports and timeouts must be valid integers.") }
            static var allowHttpsAdminAccessWan: String { String(localized: "network.mgmt.allow_https_admin_access_wan", defaultValue: "Allow HTTPS Admin Access from WAN") }
            static var allowPingFromWan: String { String(localized: "network.mgmt.allow_ping_from_wan", defaultValue: "Allow Ping from WAN") }
            static var allowSshAccessFromWan: String { String(localized: "network.mgmt.allow_ssh_access_from_wan", defaultValue: "Allow SSH Access from WAN") }
            static func allowedRemoteIps<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mgmt.allowed_remote_ips", defaultValue: "Allowed Remote IPs (\(p0))")
            }
            static var allowlistIsEmpty: String { String(localized: "network.mgmt.allowlist_is_empty", defaultValue: "Allowlist is empty") }
            static var applyLocalAccessSettings: String { String(localized: "network.mgmt.apply_local_access_settings", defaultValue: "Apply Local Access Settings") }
            static var applyRemoteAccessSettings: String { String(localized: "network.mgmt.apply_remote_access_settings", defaultValue: "Apply Remote Access Settings") }
            static var clickTopRightButtonAdd: String { String(localized: "network.mgmt.click_top_right_button_add", defaultValue: "Click the top-right button to add allowed IPv4/IPv6 addresses.") }
            static var configureWebAdminLuciIf: String { String(localized: "network.mgmt.configure_web_admin_luci_if", defaultValue: "Configure Web Admin, LuCI (if installed), and SSH ports, HTTPS redirect, and session timeout (all 5 ports must be unique).") }
            static var controlPingHttpsSshAccess: String { String(localized: "network.mgmt.control_ping_https_ssh_access", defaultValue: "Control PING, HTTPS, and SSH access to the router from WAN, as well as the source IP allowlist.") }
            static var editAllowlistIp: String { String(localized: "network.mgmt.edit_allowlist_ip", defaultValue: "Edit Allowlist IP") }
            static var enableLocalSsh: String { String(localized: "network.mgmt.enable_local_ssh", defaultValue: "Enable Local SSH") }
            static var enableRemoteAccessIpAllowlist: String { String(localized: "network.mgmt.enable_remote_access_ip_allowlist", defaultValue: "Enable Remote Access IP Allowlist") }
            static var forceAdminPanelHttpRedirect: String { String(localized: "network.mgmt.force_admin_panel_http_redirect", defaultValue: "Force Admin Panel HTTP Redirect to HTTPS") }
            static var forceLuciHttpRedirectHttps: String { String(localized: "network.mgmt.force_luci_http_redirect_https", defaultValue: "Force LuCI HTTP Redirect to HTTPS") }
            static var ipv4OrIpv6: String { String(localized: "network.mgmt.ipv4_or_ipv6", defaultValue: "IPv4 or IPv6") }
            static var localAccessAdminPorts: String { String(localized: "network.mgmt.local_access_admin_ports", defaultValue: "Local Access & Admin Ports") }
            static var localAdminAccessControlAvailable: String { String(localized: "network.mgmt.local_admin_access_control_available", defaultValue: "Local admin access control is available in Mesh node mode; remote access (WAN) is hidden automatically.") }
            static var localSshCurrentlyDisabledEnable: String { String(localized: "network.mgmt.local_ssh_currently_disabled_enable", defaultValue: "Local SSH is currently disabled. Enable and apply SSH under Local Access & Management Ports above before enabling WAN SSH.") }
            static func noActiveLuciPackageDetected<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mgmt.no_active_luci_package_detected", defaultValue: "No active LuCI package detected (status: \(p0)); LuCI port settings hidden.")
            }
            static var optionalUpTo64Characters: String { String(localized: "network.mgmt.optional_up_to_64_characters", defaultValue: "Optional, up to 64 characters") }
            static var remark: String { String(localized: "network.mgmt.remark", defaultValue: "Remark") }
            static var remoteAccessWan: String { String(localized: "network.mgmt.remote_access_wan", defaultValue: "Remote Access (WAN)") }
            static var removeWhitelistEntry: String { String(localized: "network.mgmt.remove_whitelist_entry", defaultValue: "Remove Whitelist Entry") }
            static var sessionTimeout1180Min: String { String(localized: "network.mgmt.session_timeout_1_180_min", defaultValue: "Session Timeout (1–180 min)") }
            static var sshPort: String { String(localized: "network.mgmt.ssh_port", defaultValue: "SSH Port") }
        }

        enum Mode {
            static var aclRuleDeleted: String { String(localized: "network.mode.acl_rule_deleted", defaultValue: "ACL rule deleted") }
            static func aclRuleNameAlreadyExists<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.acl_rule_name_already_exists", defaultValue: "ACL rule name \"\(p0)\" already exists. Please use a unique name.")
            }
            static func aclRuleNameMustBetween<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.acl_rule_name_must_between", defaultValue: "ACL rule name must be between 1 and 32 bytes (currently \(p0) bytes).")
            }
            static var aclRulePriorityUpdated: String { String(localized: "network.mode.acl_rule_priority_updated", defaultValue: "ACL rule priority updated") }
            static var aclRulesUpdated: String { String(localized: "network.mode.acl_rules_updated", defaultValue: "ACL rules updated") }
            static func activeThresholdMustIntegerBetween<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.active_threshold_must_integer_between", defaultValue: "Active Threshold must be an integer between 1 and \(p0) (250 × minimum upload/download bandwidth).")
            }
            static var addLeastOneManualEncrypted: String { String(localized: "network.mode.add_least_one_manual_encrypted", defaultValue: "Please add at least one manual encrypted DNS server.") }
            static func addedAclRule<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.added_acl_rule", defaultValue: "Added ACL rule \(p0)")
            }
            static func addedCustomSubnet<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.added_custom_subnet", defaultValue: "Added custom subnet \(p0)")
            }
            static func addedRouterOpenPort<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.added_router_open_port", defaultValue: "Added router open port \(p0)")
            }
            static func addedStaticIpAssignment<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.added_static_ip_assignment", defaultValue: "Added static IP assignment (\(p0))")
            }
            static var adminHttpPortAlreadyUse: String { String(localized: "network.mode.admin_http_port_already_use", defaultValue: "Admin HTTP port is already in use; choose another port (-1).") }
            static var adminHttpsPortAlreadyUse: String { String(localized: "network.mode.admin_https_port_already_use", defaultValue: "Admin HTTPS port is already in use; choose another port (-2).") }
            static var advancedRules: String { String(localized: "network.mode.advanced_rules", defaultValue: "Advanced Rules") }
            static var alibabaPublicDns: String { String(localized: "network.mode.alibaba_public_dns", defaultValue: "Alibaba Public DNS") }
            static var allProtocolsAny: String { String(localized: "network.mode.all_protocols_any", defaultValue: "All Protocols (Any)") }
            static var allowAccept: String { String(localized: "network.mode.allow_accept", defaultValue: "Allow (ACCEPT)") }
            static var allowlistNoteCannotExceed64: String { String(localized: "network.mode.allowlist_note_cannot_exceed_64", defaultValue: "Allowlist note cannot exceed 64 characters.") }
            static var appPriorityApplication: String { String(localized: "network.mode.app_priority_application", defaultValue: "App Priority (Application)") }
            static var assignIpv6AddressesLanDevices: String { String(localized: "network.mode.assign_ipv6_addresses_lan_devices", defaultValue: "Assign IPv6 addresses to LAN devices directly via upstream router Prefix Delegation (PD).") }
            static var assignPrivateIpv6PrefixLan: String { String(localized: "network.mode.assign_private_ipv6_prefix_lan", defaultValue: "Assign a private IPv6 prefix to LAN devices and forward traffic to WAN via NAT6.") }
            static var baiduPublicDns: String { String(localized: "network.mode.baidu_public_dns", defaultValue: "Baidu Public DNS") }
            static var bandwidthSpeedTestFailedCheck: String { String(localized: "network.mode.bandwidth_speed_test_failed_check", defaultValue: "Bandwidth speed test failed. Check your network connection or enter bandwidth manually.") }
            static var bandwidthSpeedTestTimedOut: String { String(localized: "network.mode.bandwidth_speed_test_timed_out", defaultValue: "Bandwidth speed test timed out. Try again later or enter bandwidth manually.") }
            static var blockInternetAccess: String { String(localized: "network.mode.block_internet_access", defaultValue: "Block Internet Access") }
            static var blockWanSubnetAccess: String { String(localized: "network.mode.block_wan_subnet_access", defaultValue: "Block WAN Subnet Access") }
            static func browserRestrictedPortChooseAnother<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "network.mode.browser_restricted_port_choose_another", defaultValue: "\(p0) (\(p1)) is a browser-restricted port. Please choose another port.")
            }
            static var bufferbloatNetworkQualityTestStarted: String { String(localized: "network.mode.bufferbloat_network_quality_test_started", defaultValue: "Bufferbloat network quality test started") }
            static var bufferbloatSpeedTestStopped: String { String(localized: "network.mode.bufferbloat_speed_test_stopped", defaultValue: "Bufferbloat speed test stopped") }
            static func builtInSystemRulePriority<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.built_in_system_rule_priority", defaultValue: "Built-in system rule (priority \(p0))")
            }
            static var builtSubnetsMainGuestIot: String { String(localized: "network.mode.built_subnets_main_guest_iot", defaultValue: "Built-in subnets (Main/Guest/IoT) cannot be deleted (-17).") }
            static var cakeRecommended: String { String(localized: "network.mode.cake_recommended", defaultValue: "CAKE (Recommended)") }
            static var cellularModem: String { String(localized: "network.mode.cellular_modem", defaultValue: "Cellular (Modem)") }
            static var classicLightweightFairQueuingAlgorithm: String { String(localized: "network.mode.classic_lightweight_fair_queuing_algorithm", defaultValue: "Classic lightweight fair queuing algorithm, ideal for fixed-bandwidth links and lower CPU overhead.") }
            static var clearedAllAclRules: String { String(localized: "network.mode.cleared_all_acl_rules", defaultValue: "Cleared all ACL rules") }
            static var clearedAllPortForwardingRules: String { String(localized: "network.mode.cleared_all_port_forwarding_rules", defaultValue: "Cleared all port forwarding rules") }
            static var clearedAllStaticIpAssignments: String { String(localized: "network.mode.cleared_all_static_ip_assignments", defaultValue: "Cleared all static IP assignments") }
            static var clientSpeedLimit: String { String(localized: "network.mode.client_speed_limit", defaultValue: "Client Speed Limit") }
            static var cloneClientMac: String { String(localized: "network.mode.clone_client_mac", defaultValue: "Clone Client MAC") }
            static var completed: String { String(localized: "network.mode.completed", defaultValue: "Completed") }
            static func concurrentProbesMustBetween1<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.concurrent_probes_must_between_1", defaultValue: "Concurrent probes must be between 1 and 9 and cannot exceed the number of reflectors (\(p0)).")
            }
            static func conflictingFeatureActiveDisableBefore<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.conflicting_feature_active_disable_before", defaultValue: "Conflicting feature (\(p0)) is active. Disable it before enabling network acceleration.")
            }
            static var controlDFreeIdMay: String { String(localized: "network.mode.control_d_free_id_may", defaultValue: "Control D Free ID may only contain letters, numbers, and hyphens (-).") }
            static var controlDFreeIdMust: String { String(localized: "network.mode.control_d_free_id_must", defaultValue: "Control D Free ID must be between 2 and 100 characters.") }
            static var controlDResolverIdMay: String { String(localized: "network.mode.control_d_resolver_id_may", defaultValue: "Control D Resolver ID may only contain letters and numbers.") }
            static var controlDResolverIdMust: String { String(localized: "network.mode.control_d_resolver_id_must", defaultValue: "Control D Resolver ID must be between 2 and 32 characters.") }
            static var critical: String { String(localized: "network.mode.critical", defaultValue: "Critical") }
            static var customOpenPortsCleared: String { String(localized: "network.mode.custom_open_ports_cleared", defaultValue: "Custom open ports cleared") }
            static var customPriority: String { String(localized: "network.mode.custom_priority", defaultValue: "Custom Priority") }
            static var defaultSubnetCannotDeleted1006: String { String(localized: "network.mode.default_subnet_cannot_deleted_1006", defaultValue: "Default subnet cannot be deleted (1006).") }
            static var degraded: String { String(localized: "network.mode.degraded", defaultValue: "Degraded") }
            static func deletedSubnet<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.deleted_subnet", defaultValue: "Deleted subnet \(p0)")
            }
            static func deletedUpnpMapping<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "network.mode.deleted_upnp_mapping", defaultValue: "Deleted UPnP mapping (\(p0) \(p1))")
            }
            static func destinationAddressDoesNotMatch<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "network.mode.destination_address_does_not_match", defaultValue: "Destination address \"\(p0)\" does not match the selected address family (\(p1)) or is invalid.")
            }
            static var destinationIpAddressesCannotExceed: String { String(localized: "network.mode.destination_ip_addresses_cannot_exceed", defaultValue: "Destination IP addresses cannot exceed 129 entries.") }
            static var detectingUpstreamNetworkEnvironment: String { String(localized: "network.mode.detecting_upstream_network_environment", defaultValue: "Detecting upstream network environment...") }
            static var deviceDoesNotSupportOperation: String { String(localized: "network.mode.device_does_not_support_operation", defaultValue: "This device does not support this operation or the port is restricted (-4).") }
            static var devicePriority: String { String(localized: "network.mode.device_priority", defaultValue: "Device Priority") }
            static var dhcpDefaultGatewayOption3: String { String(localized: "network.mode.dhcp_default_gateway_option_3", defaultValue: "DHCP default gateway (Option 3) must be a valid private IPv4 address.") }
            static var dhcpDns1MustValid: String { String(localized: "network.mode.dhcp_dns_1_must_valid", defaultValue: "DHCP DNS 1 must be a valid IPv4 address.") }
            static var dhcpDns2MustValid: String { String(localized: "network.mode.dhcp_dns_2_must_valid", defaultValue: "DHCP DNS 2 must be a valid IPv4 address.") }
            static func dhcpLeaseTimeMustBetween<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "network.mode.dhcp_lease_time_must_between", defaultValue: "DHCP lease time must be between \(p0) and \(p1) minutes.")
            }
            static var dhcpStartEndAddressesMust: String { String(localized: "network.mode.dhcp_start_end_addresses_must", defaultValue: "DHCP start/end addresses must be within the current subnet.") }
            static var dhcpStartIpMustLess: String { String(localized: "network.mode.dhcp_start_ip_must_less", defaultValue: "DHCP start IP must be less than end IP.") }
            static var disableParentalControlsQosDpi: String { String(localized: "network.mode.disable_parental_controls_qos_dpi", defaultValue: "Disable Parental Controls, QoS, or DPI features before changing Network Acceleration settings (-1).") }
            static var displayNameConflictSubnetDoes: String { String(localized: "network.mode.display_name_conflict_subnet_does", defaultValue: "Display name conflict or subnet does not exist (1008).") }
            static func dmzHostIpCannotSame<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.dmz_host_ip_cannot_same", defaultValue: "DMZ host IP cannot be the same as the router LAN IP (\(p0)).")
            }
            static var dmzSettingsSaved: String { String(localized: "network.mode.dmz_settings_saved", defaultValue: "DMZ settings saved") }
            static var dns1RequiredMustValid: String { String(localized: "network.mode.dns_1_required_must_valid", defaultValue: "DNS 1 is required and must be a valid IPv4 address.") }
            static var dns1RequiredMustValidIpv4Ipv6Ip: String { String(localized: "network.mode.dns_1_required_must_valid_ipv4_ipv6_ip", defaultValue: "DNS 1 is required and must be a valid IPv4/IPv6 or IP#port address.") }
            static var dns2MustValidIpv4: String { String(localized: "network.mode.dns_2_must_valid_ipv4", defaultValue: "DNS 2 must be a valid IPv4 address.") }
            static var dnsOptionsSaved: String { String(localized: "network.mode.dns_options_saved", defaultValue: "DNS options saved") }
            static var dnsParameterValidationFailedCheck: String { String(localized: "network.mode.dns_parameter_validation_failed_check", defaultValue: "DNS parameter validation failed. Please check the input format (-5).") }
            static var dnsProtocolValidationFailedSelected: String { String(localized: "network.mode.dns_protocol_validation_failed_selected", defaultValue: "DNS protocol validation failed: selected protocol does not match server (-4).") }
            static var dnsSettingsApplied: String { String(localized: "network.mode.dns_settings_applied", defaultValue: "DNS settings applied") }
            static var dnspodPublicDns: String { String(localized: "network.mode.dnspod_public_dns", defaultValue: "DNSPod Public DNS+") }
            static var dohServerAddressMustStart: String { String(localized: "network.mode.doh_server_address_must_start", defaultValue: "DoH server address must start with https:// or use sdns:// format.") }
            static var doqServerAddressMustStart: String { String(localized: "network.mode.doq_server_address_must_start", defaultValue: "DoQ server address must start with quic:// or use sdns:// format.") }
            static var dotServerAddressMustStart: String { String(localized: "network.mode.dot_server_address_must_start", defaultValue: "DoT server address must start with tls:// or use sdns:// format.") }
            static var downlinkLatencyThresholdMustPositive: String { String(localized: "network.mode.downlink_latency_threshold_must_positive", defaultValue: "Downlink latency threshold must be a positive integer (ms).") }
            static var downloadBandwidthMustBetween1: String { String(localized: "network.mode.download_bandwidth_must_between_1", defaultValue: "Download bandwidth must be between 1 and 10000 Mbps.") }
            static var dpiBaseServiceActivated: String { String(localized: "network.mode.dpi_base_service_activated", defaultValue: "DPI base service activated") }
            static func dpiBaseServiceActivationRequest<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.dpi_base_service_activation_request", defaultValue: "DPI base service activation request failed (\(p0)).")
            }
            static var dpiBaseServiceEnabled: String { String(localized: "network.mode.dpi_base_service_enabled", defaultValue: "DPI base service enabled") }
            static var dropDrop: String { String(localized: "network.mode.drop_drop", defaultValue: "Drop (DROP)") }
            static var dropinGatewayModeTurnedOff: String { String(localized: "network.mode.dropin_gateway_mode_turned_off", defaultValue: "Drop-in Gateway mode turned off") }
            static var dropinGatewaySettingsSaved: String { String(localized: "network.mode.dropin_gateway_settings_saved", defaultValue: "Drop-in Gateway settings saved") }
            static func duplicateLprServerAddress<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.duplicate_lpr_server_address", defaultValue: "Duplicate LPR server address: \"\(p0)\".")
            }
            static var enterAclRuleName: String { String(localized: "network.mode.enter_acl_rule_name", defaultValue: "Please enter an ACL rule name.") }
            static var enterCustomSubnetName: String { String(localized: "network.mode.enter_custom_subnet_name", defaultValue: "Please enter a custom subnet name.") }
            static var enterEncryptedDnsServerAddress: String { String(localized: "network.mode.enter_encrypted_dns_server_address", defaultValue: "Please enter an encrypted DNS server address.") }
            static var enterValidBypassRouterStatic: String { String(localized: "network.mode.enter_valid_bypass_router_static", defaultValue: "Please enter a valid bypass-router static IPv4 address.") }
            static var enterValidDhcpStartEnd: String { String(localized: "network.mode.enter_valid_dhcp_start_end", defaultValue: "Please enter valid DHCP start and end IPv4 addresses.") }
            static var enterValidDmzHostIpv4: String { String(localized: "network.mode.enter_valid_dmz_host_ipv4", defaultValue: "Please enter a valid DMZ host IPv4 address.") }
            static var enterValidInternalHostIpv4: String { String(localized: "network.mode.enter_valid_internal_host_ipv4", defaultValue: "Please enter a valid internal host IPv4 address.") }
            static var enterValidIpv4Ipv6Address: String { String(localized: "network.mode.enter_valid_ipv4_ipv6_address", defaultValue: "Please enter a valid IPv4 or IPv6 address.") }
            static var enterValidMacAddressE: String { String(localized: "network.mode.enter_valid_mac_address_e", defaultValue: "Please enter a valid MAC address (e.g., AA:BB:CC:DD:EE:FF).") }
            static var enterValidPrivateIpv4Address: String { String(localized: "network.mode.enter_valid_private_ipv4_address", defaultValue: "Please enter a valid private IPv4 address (10.x / 172.16-31.x / 192.168.x, host 1–254).") }
            static var enterValidUpstreamGatewayIpv4: String { String(localized: "network.mode.enter_valid_upstream_gateway_ipv4", defaultValue: "Please enter a valid upstream gateway IPv4 address.") }
            static var ethernetWan6Ipv6: String { String(localized: "network.mode.ethernet_wan6_ipv6", defaultValue: "Ethernet WAN6 (IPv6)") }
            static var externalInternalPortRangesMust: String { String(localized: "network.mode.external_internal_port_ranges_must", defaultValue: "External and internal port ranges must have the same span.") }
            static var externalPortRangeSpanCannot: String { String(localized: "network.mode.external_port_range_span_cannot", defaultValue: "External port range span cannot exceed 99 (max 100 ports).") }
            static var factoryDefaultMac: String { String(localized: "network.mode.factory_default_mac", defaultValue: "Factory Default MAC") }
            static var failedActivateDpiServiceFailed: String { String(localized: "network.mode.failed_activate_dpi_service_failed", defaultValue: "Failed to activate DPI service: failed to parse response JSON (-4).") }
            static var failedActivateDpiServiceHttp: String { String(localized: "network.mode.failed_activate_dpi_service_http", defaultValue: "Failed to activate DPI service: HTTP returned no valid data (-3).") }
            static var failedActivateDpiServiceMissing: String { String(localized: "network.mode.failed_activate_dpi_service_missing", defaultValue: "Failed to activate DPI service: missing profile (-8).") }
            static var failedActivateDpiServiceMissingValid: String { String(localized: "network.mode.failed_activate_dpi_service_missing_valid", defaultValue: "Failed to activate DPI service: missing valid license (-5).") }
            static var failedActivateDpiServiceNetwork: String { String(localized: "network.mode.failed_activate_dpi_service_network", defaultValue: "Failed to activate DPI service: network request timed out (-10).") }
            static var failedActivateDpiServiceResponse: String { String(localized: "network.mode.failed_activate_dpi_service_response", defaultValue: "Failed to activate DPI service: response missing service info field (-9).") }
            static func failedActivateDpiServiceStatus<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_activate_dpi_service_status", defaultValue: "Failed to activate DPI service (status code \(p0)).")
            }
            static func failedAddPortForwardingRule<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_add_port_forwarding_rule", defaultValue: "Failed to add port forwarding rule: \(p0)")
            }
            static func failedDeletePortForwardingRule<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_delete_port_forwarding_rule", defaultValue: "Failed to delete port forwarding rule: \(p0)")
            }
            static func failedLoadAdminAccessSettings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_load_admin_access_settings", defaultValue: "Failed to load Admin Access settings: \(p0)")
            }
            static func failedLoadDropinGatewaySettings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_load_dropin_gateway_settings", defaultValue: "Failed to load Drop-in Gateway settings: \(p0)")
            }
            static func failedLoadNatSipAlg<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_load_nat_sip_alg", defaultValue: "Failed to load NAT / SIP ALG configuration: \(p0)")
            }
            static func failedLoadNetworkAccelerationSettings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_load_network_acceleration_settings", defaultValue: "Failed to load Network Acceleration settings: \(p0)")
            }
            static func failedLoadNetworkQualityMonitoring<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_load_network_quality_monitoring", defaultValue: "Failed to load network quality monitoring settings: \(p0)")
            }
            static func failedLoadRouterOpenPorts<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_load_router_open_ports", defaultValue: "Failed to load router open ports: \(p0)")
            }
            static func failedLoadStaticIpLeases<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_load_static_ip_leases", defaultValue: "Failed to load static IP leases: \(p0)")
            }
            static func failedSaveBypassRouterSettings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_save_bypass_router_settings", defaultValue: "Failed to save bypass router settings: \(p0)")
            }
            static func failedSaveNetworkQualityMonitor<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_save_network_quality_monitor", defaultValue: "Failed to save network quality monitor settings: \(p0)")
            }
            static func failedSaveRemoteAccessSettings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_save_remote_access_settings", defaultValue: "Failed to save remote access settings: \(p0)")
            }
            static func failedToAddAclRule<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_to_add_acl_rule", defaultValue: "Failed to add ACL rule: \(p0)")
            }
            static func failedToAddOpenPort<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_to_add_open_port", defaultValue: "Failed to add open port: \(p0)")
            }
            static func failedToAdjustAclPriority<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_to_adjust_acl_priority", defaultValue: "Failed to adjust ACL priority: \(p0)")
            }
            static func failedToDeleteAclRule<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_to_delete_acl_rule", defaultValue: "Failed to delete ACL rule: \(p0)")
            }
            static func failedToDeleteOpenPort<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_to_delete_open_port", defaultValue: "Failed to delete open port: \(p0)")
            }
            static func failedToDeleteUpnpMapping<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_to_delete_upnp_mapping", defaultValue: "Failed to delete UPnP mapping: \(p0)")
            }
            static func failedToFetchRecommendedIp<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_to_fetch_recommended_ip", defaultValue: "Failed to fetch recommended IP: \(p0)")
            }
            static func failedToLoadAclRules<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_to_load_acl_rules", defaultValue: "Failed to load ACL rules: \(p0)")
            }
            static func failedToLoadDnsConfiguration<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_to_load_dns_configuration", defaultValue: "Failed to load DNS configuration: \(p0)")
            }
            static func failedToLoadEthernetPorts<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_to_load_ethernet_ports", defaultValue: "Failed to load ethernet ports: \(p0)")
            }
            static func failedToLoadFirewallSettings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_to_load_firewall_settings", defaultValue: "Failed to load firewall settings: \(p0)")
            }
            static func failedToLoadHosts<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_to_load_hosts", defaultValue: "Failed to load Hosts: \(p0)")
            }
            static func failedToLoadIgmpConfiguration<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_to_load_igmp_configuration", defaultValue: "Failed to load IGMP configuration: \(p0)")
            }
            static func failedToLoadIpv6Configuration<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_to_load_ipv6_configuration", defaultValue: "Failed to load IPv6 configuration: \(p0)")
            }
            static func failedToLoadQosConfiguration<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_to_load_qos_configuration", defaultValue: "Failed to load QoS configuration: \(p0)")
            }
            static func failedToLoadSqmConfiguration<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_to_load_sqm_configuration", defaultValue: "Failed to load SQM configuration: \(p0)")
            }
            static func failedToLoadUpnpConfiguration<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_to_load_upnp_configuration", defaultValue: "Failed to load UPnP configuration: \(p0)")
            }
            static func failedToRefreshVlanConfiguration<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_to_refresh_vlan_configuration", defaultValue: "Failed to refresh VLAN configuration: \(p0)")
            }
            static func failedToResetSqmSettings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_to_reset_sqm_settings", defaultValue: "Failed to reset SQM settings: \(p0)")
            }
            static func failedToSaveDmzSettings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_to_save_dmz_settings", defaultValue: "Failed to save DMZ settings: \(p0)")
            }
            static func failedToSaveHosts<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_to_save_hosts", defaultValue: "Failed to save Hosts: \(p0)")
            }
            static func failedToSaveIgmpSettings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_to_save_igmp_settings", defaultValue: "Failed to save IGMP settings: \(p0)")
            }
            static func failedToSaveIpv6Settings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_to_save_ipv6_settings", defaultValue: "Failed to save IPv6 settings: \(p0)")
            }
            static func failedToSaveNatSettings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_to_save_nat_settings", defaultValue: "Failed to save NAT settings: \(p0)")
            }
            static func failedToSaveQosSettings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_to_save_qos_settings", defaultValue: "Failed to save QoS settings: \(p0)")
            }
            static func failedToSaveSqmSettings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_to_save_sqm_settings", defaultValue: "Failed to save SQM settings: \(p0)")
            }
            static func failedToSaveUpnpSettings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_to_save_upnp_settings", defaultValue: "Failed to save UPnP settings: \(p0)")
            }
            static func failedToStartSpeedTest<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_to_start_speed_test", defaultValue: "Failed to start speed test: \(p0)")
            }
            static func failedToUpdateAclRule<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_to_update_acl_rule", defaultValue: "Failed to update ACL rule: \(p0)")
            }
            static func failedToUpdateOpenPort<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_to_update_open_port", defaultValue: "Failed to update open port: \(p0)")
            }
            static func failedToUpdatePortForwarding<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.failed_to_update_port_forwarding", defaultValue: "Failed to update port forwarding: \(p0)")
            }
            static var failing: String { String(localized: "network.mode.failing", defaultValue: "Failing") }
            static var fluctuating: String { String(localized: "network.mode.fluctuating", defaultValue: "Fluctuating") }
            static var gamingPriority: String { String(localized: "network.mode.gaming_priority", defaultValue: "Gaming Priority") }
            static var guestNetwork: String { String(localized: "network.mode.guest_network", defaultValue: "Guest Network") }
            static var hardwareNat: String { String(localized: "network.mode.hardware_nat", defaultValue: "Hardware NAT") }
            static var healthy: String { String(localized: "network.mode.healthy", defaultValue: "Healthy") }
            static var highPriority: String { String(localized: "network.mode.high_priority", defaultValue: "High Priority") }
            static var highRiskWebsites: String { String(localized: "network.mode.high_risk_websites", defaultValue: "High-Risk Websites") }
            static func hostnameAlreadyUsedAnotherEntry<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.hostname_already_used_another_entry", defaultValue: "Hostname \"\(p0)\" is already used by another entry.")
            }
            static var hostsFileSaved: String { String(localized: "network.mode.hosts_file_saved", defaultValue: "Hosts file saved") }
            static var httpsDnsServerPathSdns: String { String(localized: "network.mode.https_dns_server_path_sdns", defaultValue: "https://<DNS server>/<path> or sdns://...") }
            static var idle: String { String(localized: "network.mode.idle", defaultValue: "Idle") }
            static var igmpSnoopingSettingsApplied: String { String(localized: "network.mode.igmp_snooping_settings_applied", defaultValue: "IGMP Snooping settings applied") }
            static var incompleteSdnsAddress: String { String(localized: "network.mode.incomplete_sdns_address", defaultValue: "Incomplete sdns:// address.") }
            static var internalPortCannotRangeWhen: String { String(localized: "network.mode.internal_port_cannot_range_when", defaultValue: "Internal port cannot be a range when the external port is a single port.") }
            static var internalPortRangeSpanCannot: String { String(localized: "network.mode.internal_port_range_span_cannot", defaultValue: "Internal port range span cannot exceed 99 (maximum 100 ports).") }
            static func invalidAclAction<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.invalid_acl_action", defaultValue: "Invalid ACL action (\(p0)).")
            }
            static func invalidAclAddressFamily<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.invalid_acl_address_family", defaultValue: "Invalid ACL address family (\(p0)).")
            }
            static func invalidAclProtocol<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.invalid_acl_protocol", defaultValue: "Invalid ACL protocol (\(p0)).")
            }
            static var invalidConnectivityProbeDomainMust: String { String(localized: "network.mode.invalid_connectivity_probe_domain_must", defaultValue: "Invalid connectivity probe domain (must be 4–253 characters, e.g., baidu.com).") }
            static var invalidDestinationPortFormatLeave: String { String(localized: "network.mode.invalid_destination_port_format_leave", defaultValue: "Invalid destination port format. Leave blank for any port, or enter a port/range between 1 and 65535.") }
            static func invalidDhcpPoolLeaseTime<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.invalid_dhcp_pool_lease_time", defaultValue: "Invalid DHCP pool, lease time, or gateway/netmask parameters (\(p0)).")
            }
            static func invalidDnsAddressFormat<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.invalid_dns_address_format", defaultValue: "Invalid DNS address format: \"\(p0)\".")
            }
            static var invalidDnsProbeDomainMust: String { String(localized: "network.mode.invalid_dns_probe_domain_must", defaultValue: "Invalid DNS probe domain (must be 4–253 characters, e.g., baidu.com).") }
            static var invalidExternalPortFormatEnter: String { String(localized: "network.mode.invalid_external_port_format_enter", defaultValue: "Invalid external port format. Enter a port (1–65535) or a start-end range (e.g., 80 or 8000-8010).") }
            static func invalidFormatHostsLineExpected<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.invalid_format_hosts_line_expected", defaultValue: "Invalid format on Hosts line \(p0) (expected: IP_address hostname).")
            }
            static var invalidInternalPortFormatEnter: String { String(localized: "network.mode.invalid_internal_port_format_enter", defaultValue: "Invalid internal port format. Enter a port or port range between 1 and 65535.") }
            static var invalidMacAddressMode20015017: String { String(localized: "network.mode.invalid_mac_address_mode_20015017", defaultValue: "Invalid MAC address mode (20015017).") }
            static var invalidMulticastAllZeroMac: String { String(localized: "network.mode.invalid_multicast_all_zero_mac", defaultValue: "Invalid, multicast, or all-zero MAC address. Enter a valid unicast MAC (e.g., AA:BB:CC:DD:EE:FF).") }
            static var invalidNextdnsIdMustStart: String { String(localized: "network.mode.invalid_nextdns_id_must_start", defaultValue: "Invalid NextDNS ID (must start and end with a letter or digit, longer than 5 characters).") }
            static var invalidParameterFailedDeleteStatic: String { String(localized: "network.mode.invalid_parameter_failed_delete_static", defaultValue: "Invalid parameter; failed to delete static IP reservation (-1).") }
            static var invalidParameterOperationFailed1: String { String(localized: "network.mode.invalid_parameter_operation_failed_1", defaultValue: "Invalid parameter; operation failed (-1).") }
            static func invalidProbeTargetIpFormat<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.invalid_probe_target_ip_format", defaultValue: "Invalid probe target IP format: \"\(p0)\".")
            }
            static var invalidProtocolOnlyTcpUdp: String { String(localized: "network.mode.invalid_protocol_only_tcp_udp", defaultValue: "Invalid protocol. Only TCP, UDP, or TCP+UDP are supported.") }
            static var invalidSourceAddressSelectAny: String { String(localized: "network.mode.invalid_source_address_select_any", defaultValue: "Invalid source address. Select Any (0.0.0.0/0), a subnet CIDR, or a valid device IPv4 address.") }
            static var invalidSourcePortFormatLeave: String { String(localized: "network.mode.invalid_source_port_format_leave", defaultValue: "Invalid source port format. Leave blank for any port, or enter a port/range between 1 and 65535.") }
            static var invalidSubnetMaskPrefixLength: String { String(localized: "network.mode.invalid_subnet_mask_prefix_length", defaultValue: "Invalid subnet mask or prefix length greater than /30 (host addresses required).") }
            static func ipAddressAlreadyUsedAnother<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.ip_address_already_used_another", defaultValue: "IP address \(p0) is already used by another static reservation.")
            }
            static var ipv6SettingsApplied: String { String(localized: "network.mode.ipv6_settings_applied", defaultValue: "IPv6 settings applied") }
            static var localAdminAccessSettingsApplied: String { String(localized: "network.mode.local_admin_access_settings_applied", defaultValue: "Local admin access settings applied (if you changed the admin port or HTTPS policy, verify your connection port)") }
            static var lowPriority: String { String(localized: "network.mode.low_priority", defaultValue: "Low Priority") }
            static func lprServerAddressNotValid<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.lpr_server_address_not_valid", defaultValue: "LPR server address \"\(p0)\" is not a valid IPv4 address.")
            }
            static var luciHttpPortAlreadyUse: String { String(localized: "network.mode.luci_http_port_already_use", defaultValue: "LuCI HTTP port is already in use. Choose another port (-3).") }
            static var luciHttpsPortAlreadyUse: String { String(localized: "network.mode.luci_https_port_already_use", defaultValue: "LuCI HTTPS port is already in use. Choose another port (-3).") }
            static var luciPortMustBetween1: String { String(localized: "network.mode.luci_port_must_between_1", defaultValue: "LuCI port must be between 1 and 65535.") }
            static var mainNetwork: String { String(localized: "network.mode.main_network", defaultValue: "Main Network") }
            static func mainNetworkIpChangedRouter<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.main_network_ip_changed_router", defaultValue: "Main network IP changed to \(p0). Router network is restarting; verify the management address.")
            }
            static var manual: String { String(localized: "network.mode.manual", defaultValue: "Manual") }
            static var manualDnsStatic: String { String(localized: "network.mode.manual_dns_static", defaultValue: "Manual DNS (Static)") }
            static var manualIpv6Dns1Required: String { String(localized: "network.mode.manual_ipv6_dns_1_required", defaultValue: "Manual IPv6 DNS 1 is required and must be a valid IPv6 address.") }
            static var manualIpv6Dns2Must: String { String(localized: "network.mode.manual_ipv6_dns_2_must", defaultValue: "Manual IPv6 DNS 2 must be a valid IPv6 address.") }
            static var manuallyAssign10AppCategories: String { String(localized: "network.mode.manually_assign_10_app_categories", defaultValue: "Manually assign 10 app categories to High/Medium/Low priority") }
            static var manuallySpecifyLanIpv6Prefix: String { String(localized: "network.mode.manually_specify_lan_ipv6_prefix", defaultValue: "Manually specify the LAN IPv6 prefix and gateway address (prefix range /48 to /64).") }
            static func maximumNumberCustomSubnetsReached<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.maximum_number_custom_subnets_reached", defaultValue: "Maximum number of custom subnets reached (\(p0)).")
            }
            static var maximumWanPortLimitReached: String { String(localized: "network.mode.maximum_wan_port_limit_reached", defaultValue: "Maximum WAN port limit reached (up to 2) (20015014).") }
            static func mbpsFullDuplex<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.mbps_full_duplex", defaultValue: "\(p0) Mbps Full Duplex")
            }
            static func mbpsHalfDuplex<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.mbps_half_duplex", defaultValue: "\(p0) Mbps Half Duplex")
            }
            static var mediumPriority: String { String(localized: "network.mode.medium_priority", defaultValue: "Medium Priority") }
            static func minD<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "network.mode.min_d", defaultValue: "\(p0) min (\(p1) d)")
            }
            static func minH<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "network.mode.min_h", defaultValue: "\(p0) min (\(p1) h)")
            }
            static var multipleVlans: String { String(localized: "network.mode.multiple_vlans", defaultValue: "Multiple VLANs") }
            static func mustBetween165535<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.must_between_1_65535", defaultValue: "\(p0) must be between 1 and 65535.")
            }
            static var n114DnsAdultFilter: String { String(localized: "network.mode.n_114_dns_adult_filter", defaultValue: "114 DNS (Adult Filter)") }
            static var n5PortsAdminHttpHttps: String { String(localized: "network.mode.n_5_ports_admin_http_https", defaultValue: "The 5 ports for Admin HTTP/HTTPS, LuCI HTTP/HTTPS, and SSH must all be distinct.") }
            static var n8255000: String { String(localized: "network.mode.n_8_255_0_0_0", defaultValue: "/8 (255.0.0.0) subnet mask is only valid for the 10.0.0.x range.") }
            static var natSipAlgSettingsApplied: String { String(localized: "network.mode.nat_sip_alg_settings_applied", defaultValue: "NAT & SIP ALG settings applied") }
            static var native: String { String(localized: "network.mode.native", defaultValue: "Native") }
            static var networkAccelerationSettingsApplied: String { String(localized: "network.mode.network_acceleration_settings_applied", defaultValue: "Network acceleration settings applied") }
            static var networkQualityMonitorSettingsApplied: String { String(localized: "network.mode.network_quality_monitor_settings_applied", defaultValue: "Network quality monitor settings applied") }
            static var nextdnsIdMustLongerThan: String { String(localized: "network.mode.nextdns_id_must_longer_than", defaultValue: "NextDNS ID must be longer than 5 characters.") }
            static var nextdnsIdSuffixAfterHyphen: String { String(localized: "network.mode.nextdns_id_suffix_after_hyphen", defaultValue: "NextDNS ID suffix after hyphen must be longer than 5 characters.") }
            static var noSfpModuleInserted: String { String(localized: "network.mode.no_sfp_module_inserted", defaultValue: "No SFP Module Inserted") }
            static var numberProbeTargetIpsReflectors: String { String(localized: "network.mode.number_probe_target_ips_reflectors", defaultValue: "Number of probe target IPs (Reflectors) must be between 1 and 9.") }
            static var onlineEducation: String { String(localized: "network.mode.online_education", defaultValue: "Online Education") }
            static var openPortMustSinglePort: String { String(localized: "network.mode.open_port_must_single_port", defaultValue: "Open port must be a single port number between 1 and 65535.") }
            static var openPortRuleDeleted: String { String(localized: "network.mode.open_port_rule_deleted", defaultValue: "Open port rule deleted") }
            static var openPortRulesUpdated: String { String(localized: "network.mode.open_port_rules_updated", defaultValue: "Open port rules updated") }
            static var passthrough: String { String(localized: "network.mode.passthrough", defaultValue: "Passthrough") }
            static var passthroughWanIpv6NeighborDiscovery: String { String(localized: "network.mode.passthrough_wan_ipv6_neighbor_discovery", defaultValue: "Passthrough WAN IPv6 Neighbor Discovery/DHCPv6 to LAN (forces automatic DNS).") }
            static var pingIntervalMustGreaterThan: String { String(localized: "network.mode.ping_interval_must_greater_than", defaultValue: "Ping Interval must be greater than 0.") }
            static var pleaseEnterARuleName: String { String(localized: "network.mode.please_enter_a_rule_name", defaultValue: "Please enter a rule name.") }
            static var pleaseSelectASourceZone: String { String(localized: "network.mode.please_select_a_source_zone", defaultValue: "Please select a source zone.") }
            static var portCannotSwitchedWanMode: String { String(localized: "network.mode.port_cannot_switched_wan_mode", defaultValue: "This port cannot be switched to WAN mode (20015015).") }
            static var portDoesNotSupportSelected: String { String(localized: "network.mode.port_does_not_support_selected", defaultValue: "This port does not support the selected operating mode (20015004).") }
            static var portForwardingPriorityUpdated: String { String(localized: "network.mode.port_forwarding_priority_updated", defaultValue: "Port forwarding priority updated") }
            static var portForwardingRuleAdded: String { String(localized: "network.mode.port_forwarding_rule_added", defaultValue: "Port forwarding rule added") }
            static var portForwardingRuleDeleted: String { String(localized: "network.mode.port_forwarding_rule_deleted", defaultValue: "Port forwarding rule deleted") }
            static var portForwardingRulesUpdated: String { String(localized: "network.mode.port_forwarding_rules_updated", defaultValue: "Port forwarding rules updated") }
            static var portSettingsApplied: String { String(localized: "network.mode.port_settings_applied", defaultValue: "Port settings applied") }
            static var prioritizeHdStreamingMediaPlayback: String { String(localized: "network.mode.prioritize_hd_streaming_media_playback", defaultValue: "Prioritize HD streaming and media playback") }
            static var prioritizeLowLatencyPacketsOnline: String { String(localized: "network.mode.prioritize_low_latency_packets_online", defaultValue: "Prioritize low-latency packets for online gaming") }
            static var prioritizeOnlineMeetingsRemoteWork: String { String(localized: "network.mode.prioritize_online_meetings_remote_work", defaultValue: "Prioritize online meetings and remote work traffic") }
            static var prioritizeWebBrowsingResponsiveness: String { String(localized: "network.mode.prioritize_web_browsing_responsiveness", defaultValue: "Prioritize web browsing responsiveness") }
            static var protocolOnlySupportsSdnsAddresses: String { String(localized: "network.mode.protocol_only_supports_sdns_addresses", defaultValue: "This protocol only supports sdns:// addresses.") }
            static var qosPriority: String { String(localized: "network.mode.qos_priority", defaultValue: "QoS Priority") }
            static var qosSettingsSaved: String { String(localized: "network.mode.qos_settings_saved", defaultValue: "QoS settings saved") }
            static var quicDnsServerPortSdns: String { String(localized: "network.mode.quic_dns_server_port_sdns", defaultValue: "quic://<DNS server>:<port> or sdns://...") }
            static var randomMacAutoUpdateInterval: String { String(localized: "network.mode.random_mac_auto_update_interval", defaultValue: "Random MAC auto-update interval must be between 1 and 180 days.") }
            static var remarkCannotContainCommasDouble: String { String(localized: "network.mode.remark_cannot_contain_commas_double", defaultValue: "Remark cannot contain commas (,) or double quotes (\").") }
            static var remarkCannotExceed32Characters: String { String(localized: "network.mode.remark_cannot_exceed_32_characters", defaultValue: "Remark cannot exceed 32 characters.") }
            static var remoteAccessWanSettingsSaved: String { String(localized: "network.mode.remote_access_wan_settings_saved", defaultValue: "Remote Access (WAN) settings saved") }
            static var repeaterWwan: String { String(localized: "network.mode.repeater_wwan", defaultValue: "Repeater (WWAN)") }
            static var reservedIpAddressConflictsCurrent: String { String(localized: "network.mode.reserved_ip_address_conflicts_current", defaultValue: "Reserved IP address conflicts with the current subnet interface IP (-23).") }
            static var reservedIpAddressOutsideCurrent: String { String(localized: "network.mode.reserved_ip_address_outside_current", defaultValue: "Reserved IP address is outside the current subnet (-1).") }
            static func reservedIpCannotSameMain<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.reserved_ip_cannot_same_main", defaultValue: "Reserved IP cannot be the same as the main router interface IP (\(p0)).")
            }
            static func reservedIpMustWithinMain<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "network.mode.reserved_ip_must_within_main", defaultValue: "Reserved IP must be within the main network subnet (\(p0)/\(p1)).")
            }
            static var responsive: String { String(localized: "network.mode.responsive", defaultValue: "Responsive") }
            static var rockSolid: String { String(localized: "network.mode.rock_solid", defaultValue: "Rock Solid") }
            static func ruleNameAlreadyExists<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.rule_name_already_exists", defaultValue: "Rule name \"\(p0)\" already exists.")
            }
            static var ruleNameCannotContainSpecial: String { String(localized: "network.mode.rule_name_cannot_contain_special", defaultValue: "Rule name cannot contain special characters % < > = ' ; # * / ~ $.") }
            static var ruleNameCannotExceed32: String { String(localized: "network.mode.rule_name_cannot_exceed_32", defaultValue: "Rule name cannot exceed 32 characters.") }
            static func ruleNameCannotExceed64<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.rule_name_cannot_exceed_64", defaultValue: "Rule name cannot exceed 64 bytes (currently \(p0) bytes).")
            }
            static var ruleNameCannotReservedName: String { String(localized: "network.mode.rule_name_cannot_reserved_name", defaultValue: "Rule name cannot be the reserved name \"DMZ\".") }
            static var secondaryWanWan2: String { String(localized: "network.mode.secondary_wan_wan2", defaultValue: "Secondary WAN (WAN2)") }
            static var secondwanPortAlreadyExistsCannot: String { String(localized: "network.mode.secondwan_port_already_exists_cannot", defaultValue: "A secondwan port already exists and cannot be configured again (20015018).") }
            static var selectEncryptedDnsServer: String { String(localized: "network.mode.select_encrypted_dns_server", defaultValue: "Please select an encrypted DNS server.") }
            static var selectExternalInternalZones: String { String(localized: "network.mode.select_external_internal_zones", defaultValue: "Please select external and internal zones.") }
            static var selectLeastOneAllowedTrunk: String { String(localized: "network.mode.select_least_one_allowed_trunk", defaultValue: "Select at least one allowed Trunk VLAN tag in Multiple VLANs mode.") }
            static var selectSourceDestinationZones: String { String(localized: "network.mode.select_source_destination_zones", defaultValue: "Please select source and destination zones.") }
            static var sessionTimeoutMustBetween1: String { String(localized: "network.mode.session_timeout_must_between_1", defaultValue: "Session timeout must be between 1 and 180 minutes.") }
            static var sessionTimeoutMustMultiple60: String { String(localized: "network.mode.session_timeout_must_multiple_60", defaultValue: "Session timeout must be a multiple of 60 seconds, between 1 and 180 minutes (60–10800s).") }
            static var settingPvid0DropUntagged: String { String(localized: "network.mode.setting_pvid_0_drop_untagged", defaultValue: "Setting PVID to 0 (drop untagged packets) is only allowed in Multiple VLANs mode.") }
            static var softwareNat: String { String(localized: "network.mode.software_nat", defaultValue: "Software NAT") }
            static func sourceAddressDoesNotMatch<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "network.mode.source_address_does_not_match", defaultValue: "Source address \"\(p0)\" does not match the selected address family (\(p1)) or is invalid.")
            }
            static var sourceIpAddressesCannotExceed: String { String(localized: "network.mode.source_ip_addresses_cannot_exceed", defaultValue: "Source IP addresses cannot exceed 129 entries.") }
            static var specifiedSubnetNotFound20: String { String(localized: "network.mode.specified_subnet_not_found_20", defaultValue: "Specified subnet not found (-20).") }
            static var speedTestCompletedButDetected: String { String(localized: "network.mode.speed_test_completed_but_detected", defaultValue: "Speed test completed, but detected bandwidth is below 1 Mbps. Enter upload and download speeds manually.") }
            static func speedTestCompletedUploadMbps<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "network.mode.speed_test_completed_upload_mbps", defaultValue: "Speed test completed: Upload \(p0) Mbps, Download \(p1) Mbps")
            }
            static func speedTestControlFailed<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.speed_test_control_failed", defaultValue: "Speed test control failed: \(p0)")
            }
            static var sqmAdvancedProbeSettingsReset: String { String(localized: "network.mode.sqm_advanced_probe_settings_reset", defaultValue: "SQM advanced probe settings reset to defaults") }
            static var sqmDownloadBandwidthMustBetween: String { String(localized: "network.mode.sqm_download_bandwidth_must_between", defaultValue: "SQM download bandwidth must be between 1 and 10000 Mbps.") }
            static var sqmSettingsSaved: String { String(localized: "network.mode.sqm_settings_saved", defaultValue: "SQM settings saved") }
            static var sqmUploadBandwidthMustBetween: String { String(localized: "network.mode.sqm_upload_bandwidth_must_between", defaultValue: "SQM upload bandwidth must be between 1 and 10000 Mbps.") }
            static var sshPortAlreadyUseChoose: String { String(localized: "network.mode.ssh_port_already_use_choose", defaultValue: "SSH port is already in use. Choose another port (-3).") }
            static var sshPortMustBetween1: String { String(localized: "network.mode.ssh_port_must_between_1", defaultValue: "SSH port must be between 1 and 65535.") }
            static var sshRequiresStrongPasswordChange: String { String(localized: "network.mode.ssh_requires_strong_password_change", defaultValue: "SSH requires a strong password. Please change your weak password in System Settings first (-4).") }
            static var stable: String { String(localized: "network.mode.stable", defaultValue: "Stable") }
            static var standard: String { String(localized: "network.mode.standard", defaultValue: "Standard") }
            static var staticIpAssignmentRemoved: String { String(localized: "network.mode.static_ip_assignment_removed", defaultValue: "Static IP assignment removed") }
            static var staticIpv6: String { String(localized: "network.mode.static_ipv6", defaultValue: "Static IPv6") }
            static var staticLanIpv6MustValid: String { String(localized: "network.mode.static_lan_ipv6_must_valid", defaultValue: "Static LAN IPv6 must be a valid IPv6 CIDR format (e.g., fd05:0e25:8607::1/64).") }
            static var staticLanIpv6PrefixLength: String { String(localized: "network.mode.static_lan_ipv6_prefix_length", defaultValue: "Static LAN IPv6 prefix length must be between /48 and /64.") }
            static func staticReservationAlreadyExistsMac<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.static_reservation_already_exists_mac", defaultValue: "A static reservation already exists for MAC address \(p0).")
            }
            static var streamingVideoPriority: String { String(localized: "network.mode.streaming_video_priority", defaultValue: "Streaming Video Priority") }
            static func subnetAddressConflict<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.subnet_address_conflict", defaultValue: "Subnet address conflict (\(p0)).")
            }
            static var subnetAddressConflictsGuestNetwork: String { String(localized: "network.mode.subnet_address_conflicts_guest_network", defaultValue: "Subnet address conflicts with the Guest network (-9).") }
            static var subnetAddressConflictsIotNetwork: String { String(localized: "network.mode.subnet_address_conflicts_iot_network", defaultValue: "Subnet address conflicts with the IoT network (-11).") }
            static var subnetAddressConflictsMainNetwork: String { String(localized: "network.mode.subnet_address_conflicts_main_network", defaultValue: "Subnet address conflicts with the Main network (-8).") }
            static var subnetAddressConflictsWanSubnet: String { String(localized: "network.mode.subnet_address_conflicts_wan_subnet", defaultValue: "Subnet address conflicts with the WAN subnet (-7).") }
            static var subnetBoundEthernetPortCannot: String { String(localized: "network.mode.subnet_bound_ethernet_port_cannot", defaultValue: "This subnet is bound to an Ethernet port and cannot be deleted. Reassign the port binding first (1005).") }
            static func subnetConflictsWithExistingSubnet<T0: CustomStringConvertible, T1: CustomStringConvertible, T2: CustomStringConvertible>(_ arg0: T0, _ arg1: T1, _ arg2: T2) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                let p2 = String(describing: arg2)
                return String(localized: "network.mode.subnet_conflicts_with_existing_subnet", defaultValue: "Subnet conflicts with existing subnet \"\(p0)\" (\(p1)/\(p2)).")
            }
            static var subnetDisplayNameAlreadyExists: String { String(localized: "network.mode.subnet_display_name_already_exists", defaultValue: "Subnet display name already exists (-19).") }
            static var subnetMask1721631: String { String(localized: "network.mode.subnet_mask_172_16_31", defaultValue: "Subnet mask for 172.16-31.x.x cannot be less than /12.") }
            static var subnetMask192168X: String { String(localized: "network.mode.subnet_mask_192_168_x", defaultValue: "Subnet mask for 192.168.x.x cannot be less than /16.") }
            static func subnetMaskPrefixLengthMust<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.subnet_mask_prefix_length_must", defaultValue: "Subnet mask prefix length must be between /8 and /30 (currently /\(p0)).")
            }
            static func subnetNameAlreadyExists<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.subnet_name_already_exists", defaultValue: "Subnet name \"\(p0)\" already exists.")
            }
            static var subnetNameCannotExceed32: String { String(localized: "network.mode.subnet_name_cannot_exceed_32", defaultValue: "Subnet name cannot exceed 32 characters.") }
            static var subnetSettingsApplied: String { String(localized: "network.mode.subnet_settings_applied", defaultValue: "Subnet settings applied") }
            static func subnetSettingsUpdated<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.subnet_settings_updated", defaultValue: "Subnet \(p0) settings updated")
            }
            static var subnetStillHasPortDevice: String { String(localized: "network.mode.subnet_still_has_port_device", defaultValue: "This subnet still has port or device bindings. Reassign them before deleting (-16).") }
            static var supportsFlowIsolationAckFiltering: String { String(localized: "network.mode.supports_flow_isolation_ack_filtering", defaultValue: "Supports flow isolation, ACK filtering, and dynamic rate adaptation (Autorate); ideal for most home broadband connections.") }
            static var tapS2sModeEnabledAction: String { String(localized: "network.mode.tap_s2s_mode_enabled_action", defaultValue: "TAP-S2S mode is enabled; this action is unavailable (20016008).") }
            static var tapS2sModeEnabledPort: String { String(localized: "network.mode.tap_s2s_mode_enabled_port", defaultValue: "TAP-S2S mode is enabled; port settings cannot be modified (20014007).") }
            static var testFailed: String { String(localized: "network.mode.test_failed", defaultValue: "Test Failed") }
            static var testing: String { String(localized: "network.mode.testing", defaultValue: "Testing") }
            static var tlsDnsServerPortSdns: String { String(localized: "network.mode.tls_dns_server_port_sdns", defaultValue: "tls://<DNS server>:<port> or sdns://...") }
            static func trunkVlanTagListCannot<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.trunk_vlan_tag_list_cannot", defaultValue: "Trunk VLAN tag list cannot include the current PVID (\(p0)).")
            }
            static var unknownApp: String { String(localized: "network.mode.unknown_app", defaultValue: "Unknown App") }
            static var unlimited: String { String(localized: "network.mode.unlimited", defaultValue: "Unlimited") }
            static var unplugEthernetCableBeforeSwitching: String { String(localized: "network.mode.unplug_ethernet_cable_before_switching", defaultValue: "Please unplug the Ethernet cable before switching from WAN to LAN mode (-3).") }
            static var unplugEthernetCablePortBefore: String { String(localized: "network.mode.unplug_ethernet_cable_port_before", defaultValue: "Unplug the Ethernet cable from this port before switching to LAN mode (20015016).") }
            static var unstable: String { String(localized: "network.mode.unstable", defaultValue: "Unstable") }
            static var unsupportedPortInvalidPortName: String { String(localized: "network.mode.unsupported_port_invalid_port_name", defaultValue: "Unsupported port or invalid port name (20015003).") }
            static func up10AdvancedQosRules<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.up_10_advanced_qos_rules", defaultValue: "Up to 10 advanced QoS rules are supported (currently \(p0)).")
            }
            static func up10HighPriorityDevices<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.up_10_high_priority_devices", defaultValue: "Up to 10 high-priority devices are supported (currently \(p0)).")
            }
            static var up2WanPortsCan: String { String(localized: "network.mode.up_2_wan_ports_can", defaultValue: "Up to 2 WAN ports can be configured at the same time.") }
            static var up5LprServerAddresses: String { String(localized: "network.mode.up_5_lpr_server_addresses", defaultValue: "Up to 5 LPR server addresses are supported.") }
            static var up5ManualEncryptedDns: String { String(localized: "network.mode.up_5_manual_encrypted_dns", defaultValue: "Up to 5 manual encrypted DNS servers are supported.") }
            static func updatedStaticIpAssignment<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.updated_static_ip_assignment", defaultValue: "Updated static IP assignment (\(p0))")
            }
            static var uplinkLatencyThresholdMustPositive: String { String(localized: "network.mode.uplink_latency_threshold_must_positive", defaultValue: "Uplink latency threshold must be a positive integer (ms).") }
            static var uploadBandwidthMustBetween1: String { String(localized: "network.mode.upload_bandwidth_must_between_1", defaultValue: "Upload bandwidth must be between 1 and 10000 Mbps.") }
            static var upnpTurnedOff: String { String(localized: "network.mode.upnp_turned_off", defaultValue: "UPnP turned off") }
            static var upnpTurnedOn: String { String(localized: "network.mode.upnp_turned_on", defaultValue: "UPnP turned on") }
            static var upstreamDhcpGatewayPointsBypass: String { String(localized: "network.mode.upstream_dhcp_gateway_points_bypass", defaultValue: "Upstream DHCP gateway points to this bypass router") }
            static var upstreamRouterDhcpIsDisabled: String { String(localized: "network.mode.upstream_router_dhcp_is_disabled", defaultValue: "Upstream router DHCP is disabled") }
            static var upstreamRouterDhcpServerDetected: String { String(localized: "network.mode.upstream_router_dhcp_server_detected", defaultValue: "Upstream router DHCP server detected") }
            static var variable: String { String(localized: "network.mode.variable", defaultValue: "Variable") }
            static var videoConferencing: String { String(localized: "network.mode.video_conferencing", defaultValue: "Video Conferencing") }
            static var videoConferencingPriority: String { String(localized: "network.mode.video_conferencing_priority", defaultValue: "Video Conferencing Priority") }
            static func vlanIdAlreadyUseAnother<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.vlan_id_already_use_another", defaultValue: "VLAN ID \(p0) is already in use by another subnet.")
            }
            static func vlanIdAlreadyUseAnotherSubnet<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.vlan_id_already_use_another_subnet", defaultValue: "VLAN ID is already in use by another subnet (\(p0)).")
            }
            static var vlanIdMustBetween9: String { String(localized: "network.mode.vlan_id_must_between_9", defaultValue: "VLAN ID must be between 9 and 4000.") }
            static func vlanIdOutValidRange<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.vlan_id_out_valid_range", defaultValue: "VLAN ID out of valid range (9–4000) (\(p0)).")
            }
            static func vlanParameterValidationFailedCheck<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.mode.vlan_parameter_validation_failed_check", defaultValue: "VLAN parameter validation failed. Check the VLAN mode, PVID, and allowed VLAN tags (\(p0)).")
            }
            static var vpnDnsOverridePolicyUpdated: String { String(localized: "network.mode.vpn_dns_override_policy_updated", defaultValue: "VPN DNS override policy updated") }
            static var waitingToMeasure: String { String(localized: "network.mode.waiting_to_measure", defaultValue: "Waiting to Measure") }
            static var wanCableDisconnected: String { String(localized: "network.mode.wan_cable_disconnected", defaultValue: "WAN Cable Disconnected") }
            static var wanVlanConfigurationConflictsDual: String { String(localized: "network.mode.wan_vlan_configuration_conflicts_dual", defaultValue: "WAN VLAN configuration conflicts with Dual WAN mode (20015013).") }
            static var webBrowsingPriority: String { String(localized: "network.mode.web_browsing_priority", defaultValue: "Web Browsing Priority") }
        }

        enum NAT {
            static var accelerationMode: String { String(localized: "network.nat.acceleration_mode", defaultValue: "Acceleration Mode") }
            static var accelerationModeV2: String { String(localized: "network.nat.acceleration_mode_v2", defaultValue: "Acceleration Mode") }
            static var activeTapS2sTunnelPresent: String { String(localized: "network.nat.active_tap_s2s_tunnel_present", defaultValue: "An active TAP-S2S tunnel is present; UPnP port mapping changes are locked by the router (error 20016008).") }
            static var afterChangingIgmpSettingsRouter: String { String(localized: "network.nat.after_changing_igmp_settings_router", defaultValue: "After changing IGMP settings, the router takes about 15 seconds to apply changes. Controls will be temporarily locked.") }
            static var applyingNatSipAlgSettings: String { String(localized: "network.nat.applying_nat_sip_alg_settings", defaultValue: "Applying NAT / SIP ALG settings") }
            static var astrowarpRunningNetworkAcceleration: String { String(localized: "network.nat.astrowarp_running_network_acceleration", defaultValue: "AstroWarp is running; network acceleration is unavailable") }
            static var automaticallyRespondsIgdPortMapping: String { String(localized: "network.nat.automatically_responds_igd_port_mapping", defaultValue: "Automatically responds to IGD port mapping requests from LAN devices (refreshes mapping list every 5 seconds).") }
            static var configurePortAddressTranslationNat: String { String(localized: "network.nat.configure_port_address_translation_nat", defaultValue: "Configure port address translation (NAT) type and VoIP/SIP ALG passthrough.") }
            static var conflictDetectedBetweenMptunNat: String { String(localized: "network.nat.conflict_detected_between_mptun_nat", defaultValue: "Conflict detected between mptun and NAT hardware acceleration. Stop the AstroWarp service before enabling network acceleration.") }
            static var conflictingFeatureDetectedAsEnabled: String { String(localized: "network.nat.conflicting_feature_detected_as_enabled", defaultValue: "Conflicting feature detected as enabled") }
            static func currentAutoMappedPorts<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.nat.current_auto_mapped_ports", defaultValue: "Current Auto-Mapped Ports (\(p0))")
            }
            static func currentlyEnabledNetworkAccelerationConflicts<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.nat.currently_enabled_network_acceleration_conflicts", defaultValue: "Currently enabled: \(p0). Network Acceleration conflicts with DPI / QoS / SQM / Client Speed Limits. Please disable them first.")
            }
            static func deleteExternalPort<T0: CustomStringConvertible, T1: CustomStringConvertible, T2: CustomStringConvertible>(_ arg0: T0, _ arg1: T1, _ arg2: T2) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                let p2 = String(describing: arg2)
                return String(localized: "network.nat.delete_external_port", defaultValue: "Delete \"\(p0)\" (External Port \(p1) → \(p2))?")
            }
            static var deleteThisUpnpMapping: String { String(localized: "network.nat.delete_this_upnp_mapping", defaultValue: "Delete This UPnP Mapping") }
            static var deleteUpnpMapping: String { String(localized: "network.nat.delete_upnp_mapping", defaultValue: "Delete UPnP Mapping") }
            static var dpiEngineReady: String { String(localized: "network.nat.dpi_engine_ready", defaultValue: "DPI Engine Ready") }
            static var enableFullConeNat: String { String(localized: "network.nat.enable_full_cone_nat", defaultValue: "Enable Full Cone NAT") }
            static var enableIgmpSnooping: String { String(localized: "network.nat.enable_igmp_snooping", defaultValue: "Enable IGMP Snooping") }
            static var enableNetworkAcceleration: String { String(localized: "network.nat.enable_network_acceleration", defaultValue: "Enable Network Acceleration") }
            static var enableSipAlg: String { String(localized: "network.nat.enable_sip_alg", defaultValue: "Enable SIP ALG") }
            static var enableUpnp: String { String(localized: "network.nat.enable_upnp", defaultValue: "Enable UPnP") }
            static func enabledV<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.nat.enabled_v", defaultValue: "Enabled (v\(p0))")
            }
            static var entriesWillAppearHereWhen: String { String(localized: "network.nat.entries_will_appear_here_when", defaultValue: "Entries will appear here when UPnP-capable LAN devices request port mappings.") }
            static func externalPort<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.nat.external_port", defaultValue: "External Port: \(p0)")
            }
            static var failedLoadNatTraversalConfiguration: String { String(localized: "network.nat.failed_load_nat_traversal_configuration", defaultValue: "Failed to load NAT Traversal configuration") }
            static var failedToLoadUpnpConfiguration: String { String(localized: "network.nat.failed_to_load_upnp_configuration", defaultValue: "Failed to load UPnP configuration") }
            static var fullConeNatEnabled: String { String(localized: "network.nat.full_cone_nat_enabled", defaultValue: "Full Cone NAT Enabled") }
            static var fullConeNatSipAlg: String { String(localized: "network.nat.full_cone_nat_sip_alg", defaultValue: "Full Cone NAT & SIP ALG") }
            static var helpsLegacySipVoipEndpoints: String { String(localized: "network.nat.helps_legacy_sip_voip_endpoints", defaultValue: "Helps legacy SIP/VoIP endpoints traverse NAT. Disable if experiencing one-way audio or drops with WebRTC/STUN or cloud PBX.") }
            static var igmpSnoopingMulticastProxy: String { String(localized: "network.nat.igmp_snooping_multicast_proxy", defaultValue: "IGMP Snooping / Multicast Proxy") }
            static var igmpV3Recommended: String { String(localized: "network.nat.igmp_v3_recommended", defaultValue: "IGMP v3 (Recommended)") }
            static var igmpVersion: String { String(localized: "network.nat.igmp_version", defaultValue: "IGMP Version") }
            static var improvesPeerPeerConnectivityP2p: String { String(localized: "network.nat.improves_peer_peer_connectivity_p2p", defaultValue: "Improves peer-to-peer connectivity for P2P downloads and online gaming consoles (NAT Type A / Open).") }
            static func internalDestination<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.nat.internal_destination", defaultValue: "Internal Destination: \(p0)")
            }
            static func lease<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.nat.lease", defaultValue: "Lease: \(p0)")
            }
            static var natOffload: String { String(localized: "network.nat.nat_offload", defaultValue: "NAT Offload") }
            static var noActiveUpnpPortMappings: String { String(localized: "network.nat.no_active_upnp_port_mappings", defaultValue: "No active UPnP port mappings") }
            static var noMatchingUpnpMappingsFound: String { String(localized: "network.nat.no_matching_upnp_mappings_found", defaultValue: "No matching UPnP mappings found") }
            static var offloadsNatForwardingViaHardware: String { String(localized: "network.nat.offloads_nat_forwarding_via_hardware", defaultValue: "Offloads NAT forwarding via hardware or software paths to boost gigabit+ throughput and reduce CPU load.") }
            static var optimizeIptvLanMulticastDistribution: String { String(localized: "network.nat.optimize_iptv_lan_multicast_distribution", defaultValue: "Optimize IPTV and LAN multicast distribution to prevent flooding unsubscribed devices.") }
            static func pageOf<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "network.nat.page_of", defaultValue: "Page \(p0) of \(p1)")
            }
            static func policyMode<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.nat.policy_mode", defaultValue: "Policy Mode: \(p0)")
            }
            static var reloadWifiInterfaceApplyWifi: String { String(localized: "network.nat.reload_wifi_interface_apply_wifi", defaultValue: "Reload Wi-Fi Interface on Apply (Wi-Fi Reload)") }
            static var restartingIgmpProxyNetworkInterfaces: String { String(localized: "network.nat.restarting_igmp_proxy_network_interfaces", defaultValue: "Restarting IGMP proxy and network interfaces") }
            static var routerNeeds15SecondsRebuild: String { String(localized: "network.nat.router_needs_15_seconds_rebuild", defaultValue: "The router needs ~15 seconds to rebuild multicast forwarding state. The view will refresh automatically.") }
            static var routerNeeds2SecondsReload: String { String(localized: "network.nat.router_needs_2_seconds_reload", defaultValue: "The router needs ~2 seconds to reload the firewall connection tracking module.") }
            static var searchDescriptionProtocolExternalPort: String { String(localized: "network.nat.search_description_protocol_external_port", defaultValue: "Search description, protocol, external port, or internal target...") }
            static var securityRiskNotice: String { String(localized: "network.nat.security_risk_notice", defaultValue: "Security Risk Notice") }
            static var sipAlgDisabled: String { String(localized: "network.nat.sip_alg_disabled", defaultValue: "SIP ALG Disabled") }
            static var sipAlgEnabled: String { String(localized: "network.nat.sip_alg_enabled", defaultValue: "SIP ALG Enabled") }
            static var symmetricNatDefault: String { String(localized: "network.nat.symmetric_nat_default", defaultValue: "Symmetric NAT (Default)") }
            static var takingEffect: String { String(localized: "network.nat.taking_effect", defaultValue: "Taking effect...") }
            static var theseEntriesWereAutomaticallyCreated: String { String(localized: "network.nat.these_entries_were_automatically_created", defaultValue: "These entries were automatically created by LAN devices via UPnP.") }
            static var upnpIgdLetsLanApps: String { String(localized: "network.nat.upnp_igd_lets_lan_apps", defaultValue: "UPnP (IGD) lets LAN apps and game consoles automatically request port mappings. Enabling it may expose internal services; use only on trusted networks.") }
            static var upnpSettings: String { String(localized: "network.nat.upnp_settings", defaultValue: "UPnP Settings") }
            static var waitingToTakeEffect15s: String { String(localized: "network.nat.waiting_to_take_effect_15s", defaultValue: "Waiting to take effect (15s)...") }
        }

        enum OpenPorts {
            static var activeTapS2sTunnelExists: String { String(localized: "network.open_ports.active_tap_s2s_tunnel_exists", defaultValue: "An active TAP-S2S tunnel exists; changes to open router ports are locked by the router (error code 20016008).") }
            static var addOpenPort: String { String(localized: "network.open_ports.add_open_port", defaultValue: "Add Open Port") }
            static var addOpenPortRule: String { String(localized: "network.open_ports.add_open_port_rule", defaultValue: "Add Open Port Rule") }
            static var addPort: String { String(localized: "network.open_ports.add_port", defaultValue: "Add Port") }
            static var clearOpenPortRules: String { String(localized: "network.open_ports.clear_open_port_rules", defaultValue: "Clear Open Port Rules") }
            static var clickAddOpenPortTop: String { String(localized: "network.open_ports.click_add_open_port_top", defaultValue: "Click \"Add Open Port\" in the top-right corner to create a rule.") }
            static var deleteAllRemovableOpenPort: String { String(localized: "network.open_ports.delete_all_removable_open_port", defaultValue: "Delete all removable open port rules?") }
            static var deleteOpenPortRule: String { String(localized: "network.open_ports.delete_open_port_rule", defaultValue: "Delete Open Port Rule") }
            static func deleteOpenPortRulePort<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "network.open_ports.delete_open_port_rule_port", defaultValue: "Delete open port rule \"\(p0)\" (Port \(p1))?")
            }
            static var editOpenPortRule: String { String(localized: "network.open_ports.edit_open_port_rule", defaultValue: "Edit Open Port Rule") }
            static var manageInboundServicePortsOpened: String { String(localized: "network.open_ports.manage_inbound_service_ports_opened", defaultValue: "Manage inbound service ports opened on the router's WAN firewall (built-in rules are maintained automatically by router features).") }
            static var noMatchingOpenPortRules: String { String(localized: "network.open_ports.no_matching_open_port_rules", defaultValue: "No matching open port rules found") }
            static var noOpenRouterPortRules: String { String(localized: "network.open_ports.no_open_router_port_rules", defaultValue: "No open router port rules") }
            static var openPort: String { String(localized: "network.open_ports.open_port", defaultValue: "Open Port") }
            static func openPortRules<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.open_ports.open_port_rules", defaultValue: "\(p0) open port rules")
            }
            static var requiredCannotDmzMax32: String { String(localized: "network.open_ports.required_cannot_dmz_max_32", defaultValue: "Required, cannot be DMZ, max 32 characters") }
            static var routerOpenPortsRemainManageable: String { String(localized: "network.open_ports.router_open_ports_remain_manageable", defaultValue: "Router open ports remain manageable in the current network mode.") }
            static var searchRuleNamePortProtocol: String { String(localized: "network.open_ports.search_rule_name_port_protocol", defaultValue: "Search rule name, port, or protocol...") }
            static func zonePortAction<T0: CustomStringConvertible, T1: CustomStringConvertible, T2: CustomStringConvertible>(_ arg0: T0, _ arg1: T1, _ arg2: T2) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                let p2 = String(describing: arg2)
                return String(localized: "network.open_ports.zone_port_action", defaultValue: "Zone: \(p0) · Port: \(p1) · Action: \(p2)")
            }
        }

        enum QoS {
            static var activateDpiService: String { String(localized: "network.qos.activate_dpi_service", defaultValue: "Activate DPI Service") }
            static var activatingDpiServiceRequiresInternet: String { String(localized: "network.qos.activating_dpi_service_requires_internet", defaultValue: "Activating the DPI service requires an Internet connection and NTP time sync on the router.") }
            static var activatingUpTo60s: String { String(localized: "network.qos.activating_up_to_60s", defaultValue: "Activating (up to 60s)...") }
            static var addAdvancedQosRule: String { String(localized: "network.qos.add_advanced_qos_rule", defaultValue: "Add Advanced QoS Rule") }
            static var addFromClients: String { String(localized: "network.qos.add_from_clients", defaultValue: "Add from Clients") }
            static func advancedQosRules10<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.qos.advanced_qos_rules_10", defaultValue: "Advanced QoS Rules (\(p0) / 10)")
            }
            static func afterAdjustingSqmParametersGo<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.qos.after_adjusting_sqm_parameters_go", defaultValue: "After adjusting SQM parameters, go to \"\(p0)\" to run a Bufferbloat speed test.")
            }
            static var anyAddress000: String { String(localized: "network.qos.any_address_0_0_0", defaultValue: "Any Address (0.0.0.0/0)") }
            static var appPriorityPresets: String { String(localized: "network.qos.app_priority_presets", defaultValue: "App Priority Presets") }
            static var autoFillViaSpeedTest: String { String(localized: "network.qos.auto_fill_via_speed_test", defaultValue: "Auto-Fill via Speed Test") }
            static var autorateProbeParameters: String { String(localized: "network.qos.autorate_probe_parameters", defaultValue: "Autorate Probe Parameters") }
            static var clickAddRuleCreateCustom: String { String(localized: "network.qos.click_add_rule_create_custom", defaultValue: "Click \"Add Rule\" to create a custom traffic control rule.") }
            static var clientSpeedLimit: String { String(localized: "network.qos.client_speed_limit", defaultValue: "Client Speed Limit") }
            static var concurrentProbes19: String { String(localized: "network.qos.concurrent_probes_1_9", defaultValue: "Concurrent Probes (1–9)") }
            static func currentlyEnabledEnablingQosMay<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.qos.currently_enabled_enabling_qos_may", defaultValue: "\(p0) is currently enabled. Enabling QoS may disable it or conflict with client speed limits.")
            }
            static func currentlyEnabledEnablingSqmMay<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.qos.currently_enabled_enabling_sqm_may", defaultValue: "\(p0) is currently enabled. Enabling SQM may disable it or conflict with client speed limits.")
            }
            static var customAppCategoryPriorities: String { String(localized: "network.qos.custom_app_category_priorities", defaultValue: "Custom App Category Priorities") }
            static var customCategoryPriorities: String { String(localized: "network.qos.custom_category_priorities", defaultValue: "Custom Category Priorities") }
            static func deleteRule<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.qos.delete_rule", defaultValue: "Delete Rule \(p0)")
            }
            static var destinationPort: String { String(localized: "network.qos.destination_port", defaultValue: "Destination Port") }
            static var downlinkLatencyThresholdMs: String { String(localized: "network.qos.downlink_latency_threshold_ms", defaultValue: "Downlink Latency Threshold (ms)") }
            static var downloadBandwidth110000Mbps: String { String(localized: "network.qos.download_bandwidth_1_10000_mbps", defaultValue: "Download Bandwidth (1–10000 Mbps)") }
            static var dpiEngineStatistics: String { String(localized: "network.qos.dpi_engine_statistics", defaultValue: "DPI Engine Statistics") }
            static var dpiQosIsEnabled: String { String(localized: "network.qos.dpi_qos_is_enabled", defaultValue: "DPI QoS is enabled") }
            static func dpiQosSqmMutuallyExclusive<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.qos.dpi_qos_sqm_mutually_exclusive", defaultValue: "DPI QoS and SQM are mutually exclusive. Disable SQM in \"\(p0)\" before enabling QoS.")
            }
            static var eG100: String { String(localized: "network.qos.e_g_100", defaultValue: "e.g. 100") }
            static var eG500: String { String(localized: "network.qos.e_g_500", defaultValue: "e.g. 500") }
            static var editAdvancedQosRule: String { String(localized: "network.qos.edit_advanced_qos_rule", defaultValue: "Edit Advanced QoS Rule") }
            static func editRule<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.qos.edit_rule", defaultValue: "Edit Rule \(p0)")
            }
            static var enableCakeAutorate: String { String(localized: "network.qos.enable_cake_autorate", defaultValue: "Enable CAKE Autorate") }
            static var enableQos: String { String(localized: "network.qos.enable_qos", defaultValue: "Enable QoS") }
            static var enableQosQuestion: String { String(localized: "network.qos.enable_qos_question", defaultValue: "Enable QoS?") }
            static var enableSqm: String { String(localized: "network.qos.enable_sqm", defaultValue: "Enable SQM") }
            static var enableSqmQuestion: String { String(localized: "network.qos.enable_sqm_question", defaultValue: "Enable SQM?") }
            static func enablingQosWillAffectReview<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.qos.enabling_qos_will_affect_review", defaultValue: "Enabling QoS will affect: \(p0). Please review before applying.")
            }
            static func enablingSqmWillAffect<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.qos.enabling_sqm_will_affect", defaultValue: "Enabling SQM will affect: \(p0).")
            }
            static var enterMacManuallyAaBb: String { String(localized: "network.qos.enter_mac_manually_aa_bb", defaultValue: "Enter MAC Manually (AA:BB:CC:DD:EE:FF)") }
            static var goToNetworkQuality: String { String(localized: "network.qos.go_to_network_quality", defaultValue: "Go to Network Quality") }
            static var goToQos: String { String(localized: "network.qos.go_to_qos", defaultValue: "Go to QoS") }
            static var goToSqm: String { String(localized: "network.qos.go_to_sqm", defaultValue: "Go to SQM") }
            static func highPriorityDevices10<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.qos.high_priority_devices_10", defaultValue: "High-Priority Devices (\(p0) / 10)")
            }
            static var idleDetectionThresholdKbps: String { String(localized: "network.qos.idle_detection_threshold_kbps", defaultValue: "Idle Detection Threshold (Kbps)") }
            static var internetOffline: String { String(localized: "network.qos.internet_offline", defaultValue: "Internet Offline") }
            static var internetOnline: String { String(localized: "network.qos.internet_online", defaultValue: "Internet Online") }
            static var invalidMacAddressFormatUse: String { String(localized: "network.qos.invalid_mac_address_format_use", defaultValue: "Invalid MAC address format. Use AA:BB:CC:DD:EE:FF.") }
            static var leaveBlankAnyEG: String { String(localized: "network.qos.leave_blank_any_e_g", defaultValue: "Leave blank for any, or e.g. 443 / 8000-8010") }
            static var linkBandwidthReferenceMbps: String { String(localized: "network.qos.link_bandwidth_reference_mbps", defaultValue: "Link Bandwidth Reference (Mbps)") }
            static var n00000: String { String(localized: "network.qos.n_0_0_0_0_0", defaultValue: "0.0.0.0/0, Subnet CIDR, or Device IP") }
            static var n164Bytes: String { String(localized: "network.qos.n_1_64_bytes", defaultValue: "1–64 bytes") }
            static var noAdvancedQosRules: String { String(localized: "network.qos.no_advanced_qos_rules", defaultValue: "No advanced QoS rules") }
            static var noHighPriorityDevicesAdded: String { String(localized: "network.qos.no_high_priority_devices_added", defaultValue: "No high-priority devices added yet") }
            static var probeIntervalS: String { String(localized: "network.qos.probe_interval_s", defaultValue: "Probe Interval (s)") }
            static var probeTargetIpsReflectorsComma: String { String(localized: "network.qos.probe_target_ips_reflectors_comma", defaultValue: "Probe Target IPs (Reflectors, comma-separated, 1–9)") }
            static var qosAcceleratedPacketsFlows: String { String(localized: "network.qos.qos_accelerated_packets_flows", defaultValue: "QoS Accelerated Packets / Flows") }
            static var qosAppDetectionPrioritizationRequire: String { String(localized: "network.qos.qos_app_detection_prioritization_require", defaultValue: "QoS app detection and prioritization require the router's built-in DPI service (currently inactive).") }
            static var qosDisabled: String { String(localized: "network.qos.qos_disabled", defaultValue: "QoS Disabled") }
            static var qosSchedulingMode: String { String(localized: "network.qos.qos_scheduling_mode", defaultValue: "QoS Scheduling Mode") }
            static var qosSmartPriority: String { String(localized: "network.qos.qos_smart_priority", defaultValue: "QoS Smart Priority") }
            static var qosTrafficControl: String { String(localized: "network.qos.qos_traffic_control", defaultValue: "QoS Traffic Control") }
            static var queueDisciplineQdisc: String { String(localized: "network.qos.queue_discipline_qdisc", defaultValue: "Queue Discipline (Qdisc)") }
            static var quickSelectSourceAddress: String { String(localized: "network.qos.quick_select_source_address", defaultValue: "Quick Select Source Address") }
            static var reducesBufferbloatJitterUnderHeavy: String { String(localized: "network.qos.reduces_bufferbloat_jitter_under_heavy", defaultValue: "Reduces Bufferbloat and jitter under heavy load using CAKE / FQ_CoDel queue scheduling.") }
            static var relatedMutuallyExclusiveSettings: String { String(localized: "network.qos.related_mutually_exclusive_settings", defaultValue: "Related / Mutually Exclusive Settings") }
            static var removePriorityDevice: String { String(localized: "network.qos.remove_priority_device", defaultValue: "Remove Priority Device") }
            static var requiresActivatingDpiInspectionEngine: String { String(localized: "network.qos.requires_activating_dpi_inspection_engine", defaultValue: "Requires activating the DPI inspection engine") }
            static var resetAutorateProbeTargetsThresholds: String { String(localized: "network.qos.reset_autorate_probe_targets_thresholds", defaultValue: "Reset Autorate probe targets and thresholds to factory defaults?") }
            static var resetDefaultParameters: String { String(localized: "network.qos.reset_default_parameters", defaultValue: "Reset Default Parameters") }
            static var resetSqmToDefaults: String { String(localized: "network.qos.reset_sqm_to_defaults", defaultValue: "Reset SQM to Defaults") }
            static var restoring: String { String(localized: "network.qos.restoring", defaultValue: "Restoring...") }
            static var saveRule: String { String(localized: "network.qos.save_rule", defaultValue: "Save Rule") }
            static var selectClientListAboveEnter: String { String(localized: "network.qos.select_client_list_above_enter", defaultValue: "Select from the client list above or enter a MAC address manually.") }
            static var setWanUploadDownloadBandwidth: String { String(localized: "network.qos.set_wan_upload_download_bandwidth", defaultValue: "Set WAN upload/download bandwidth limits and assign priorities by device, app, or 5-tuple rules.") }
            static var sourceAddress: String { String(localized: "network.qos.source_address", defaultValue: "Source Address") }
            static func sourceDestPort<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "network.qos.source_dest_port", defaultValue: "Source: \(p0)  ·  Dest Port: \(p1)")
            }
            static var sqmDisabled: String { String(localized: "network.qos.sqm_disabled", defaultValue: "SQM Disabled") }
            static func sqmDpiQosMutuallyExclusive<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.qos.sqm_dpi_qos_mutually_exclusive", defaultValue: "SQM and DPI QoS are mutually exclusive. Disable QoS in \"\(p0)\" before enabling SQM.")
            }
            static var sqmQueueManagementIsEnabled: String { String(localized: "network.qos.sqm_queue_management_is_enabled", defaultValue: "SQM queue management is enabled") }
            static func sqmRunning<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.qos.sqm_running", defaultValue: "SQM Running · \(p0)")
            }
            static var sqmSmartQueueManagement: String { String(localized: "network.qos.sqm_smart_queue_management", defaultValue: "SQM Smart Queue Management") }
            static var targetDownUpBandwidthMbps: String { String(localized: "network.qos.target_down_up_bandwidth_mbps", defaultValue: "Target Down/Up Bandwidth (Mbps)") }
            static func testing<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.qos.testing", defaultValue: "Testing \(p0)%")
            }
            static var uplinkLatencyThresholdMs: String { String(localized: "network.qos.uplink_latency_threshold_ms", defaultValue: "Uplink Latency Threshold (ms)") }
            static var uploadBandwidth110000Mbps: String { String(localized: "network.qos.upload_bandwidth_1_10000_mbps", defaultValue: "Upload Bandwidth (1–10000 Mbps)") }
            static var verifyBufferbloatOptimization: String { String(localized: "network.qos.verify_bufferbloat_optimization", defaultValue: "Verify bufferbloat optimization") }
        }

        enum Quality {
            static var bufferbloatGrade: String { String(localized: "network.quality.bufferbloat_grade", defaultValue: "Bufferbloat Grade") }
            static var bufferbloatSpeedtest: String { String(localized: "network.quality.bufferbloat_speedtest", defaultValue: "Bufferbloat Speedtest") }
            static var clickApplyAboveStartContinuous: String { String(localized: "network.quality.click_apply_above_start_continuous", defaultValue: "Click \"Apply\" above to start continuous monitoring and stream live quality scores, latency, packet loss history, and throughput charts.") }
            static var clickApplyRightStartContinuous: String { String(localized: "network.quality.click_apply_right_start_continuous", defaultValue: "Click \"Apply\" on the right to start continuous monitoring") }
            static var clickBelowResubscribeRouterS: String { String(localized: "network.quality.click_below_resubscribe_router_s", defaultValue: "Click below to resubscribe to the router's real-time quality stream.") }
            static var clickSwitchRateUnitB: String { String(localized: "network.quality.click_switch_rate_unit_b", defaultValue: "Click to switch rate unit (B/s / bps)") }
            static var configureWanConnectivityProbeTargets: String { String(localized: "network.quality.configure_wan_connectivity_probe_targets", defaultValue: "Configure WAN connectivity probe targets and DNS resolution probe domains.") }
            static var connectionStabilityPacketLossTimeline: String { String(localized: "network.quality.connection_stability_packet_loss_timeline", defaultValue: "Connection stability and packet loss timeline over the last 30 minutes") }
            static var connectionStatus: String { String(localized: "network.quality.connection_status", defaultValue: "Connection Status") }
            static var continuousNetworkQualityMonitoringSettings: String { String(localized: "network.quality.continuous_network_quality_monitoring_settings", defaultValue: "Continuous Network Quality Monitoring Settings") }
            static var displaysOverallScoreResponseLatency: String { String(localized: "network.quality.displays_overall_score_response_latency", defaultValue: "Displays overall score, response latency, reliability history, and real-time throughput chart.") }
            static func dnsProbe<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.quality.dns_probe", defaultValue: "DNS Probe: \(p0)")
            }
            static var dnsProbeDomain: String { String(localized: "network.quality.dns_probe_domain", defaultValue: "DNS Probe Domain") }
            static var dnsResolutionLatency: String { String(localized: "network.quality.dns_resolution_latency", defaultValue: "DNS Resolution Latency") }
            static var downloadSpeed: String { String(localized: "network.quality.download_speed", defaultValue: "Download Speed") }
            static var eGBaiduComCloudflare: String { String(localized: "network.quality.e_g_baidu_com_cloudflare", defaultValue: "e.g. baidu.com or cloudflare.com") }
            static var eGBaiduComGoogle: String { String(localized: "network.quality.e_g_baidu_com_google", defaultValue: "e.g. baidu.com or google.com") }
            static var enableApplyContinuousNetworkQuality: String { String(localized: "network.quality.enable_apply_continuous_network_quality", defaultValue: "Enable and apply \"Continuous Network Quality Monitoring\" above to stream live quality scores, latency, packet loss history, and throughput charts.") }
            static var enableContinuousNetworkMonitoring: String { String(localized: "network.quality.enable_continuous_network_monitoring", defaultValue: "Enable Continuous Network Monitoring") }
            static var enableSaveContinuousNetworkQuality: String { String(localized: "network.quality.enable_save_continuous_network_quality", defaultValue: "Enable and save \"Continuous Network Quality Monitoring\" above before running a bufferbloat speedtest.") }
            static var fluctuating: String { String(localized: "network.quality.fluctuating", defaultValue: "Fluctuating") }
            static var gatewayInternetDnsLookupLatency: String { String(localized: "network.quality.gateway_internet_dns_lookup_latency", defaultValue: "Gateway, internet, and DNS lookup latency breakdown") }
            static func historyIntervals<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "network.quality.history_intervals", defaultValue: "\(p0) history (\(p1) intervals)")
            }
            static var internetLatency: String { String(localized: "network.quality.internet_latency", defaultValue: "Internet Latency") }
            static func internetTarget<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.quality.internet_target", defaultValue: "Internet Target: \(p0)")
            }
            static var jitter: String { String(localized: "network.quality.jitter", defaultValue: "Jitter") }
            static var live: String { String(localized: "network.quality.live", defaultValue: "Live") }
            static func mAgo<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.quality.m_ago", defaultValue: "\(p0)m ago")
            }
            static var measuresLoadedDownloadUploadBandwidth: String { String(localized: "network.quality.measures_loaded_download_upload_bandwidth", defaultValue: "Measures loaded download/upload bandwidth, ping, and bufferbloat grade (~60s timeout per test).") }
            static var monitoringActive: String { String(localized: "network.quality.monitoring_active", defaultValue: "Monitoring Active") }
            static var monitoringOff: String { String(localized: "network.quality.monitoring_off", defaultValue: "Monitoring Off") }
            static var n30MinAgo: String { String(localized: "network.quality.n_30_min_ago", defaultValue: "30 min ago") }
            static var netnatHardwareAccelerationEnabledOffloaded: String { String(localized: "network.quality.netnat_hardware_acceleration_enabled_offloaded", defaultValue: "NetNAT hardware acceleration is enabled; offloaded traffic may be excluded from real-time rates.") }
            static var networkQualityMonitor: String { String(localized: "network.quality.network_quality_monitor", defaultValue: "Network Quality Monitor") }
            static var networkQualityScore: String { String(localized: "network.quality.network_quality_score", defaultValue: "Network Quality Score") }
            static var noData: String { String(localized: "network.quality.no_data", defaultValue: "No Data") }
            static var noRealTimeQualityMetrics: String { String(localized: "network.quality.no_real_time_quality_metrics", defaultValue: "No real-time quality metrics received yet") }
            static var noSampleData: String { String(localized: "network.quality.no_sample_data", defaultValue: "No sample data") }
            static var noSpeedtestCurveDataYet: String { String(localized: "network.quality.no_speedtest_curve_data_yet", defaultValue: "No speedtest curve data yet") }
            static var normal: String { String(localized: "network.quality.normal", defaultValue: "Normal") }
            static var now: String { String(localized: "network.quality.now", defaultValue: "Now") }
            static var nowV2: String { String(localized: "network.quality.now_v2", defaultValue: "Now") }
            static func overallScore<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.quality.overall_score", defaultValue: "Overall score \(p0)")
            }
            static var packetLoss: String { String(localized: "network.quality.packet_loss", defaultValue: "Packet Loss") }
            static var pingTarget: String { String(localized: "network.quality.ping_target", defaultValue: "Ping Target") }
            static var presetDomains: String { String(localized: "network.quality.preset_domains", defaultValue: "Preset Domains") }
            static var presetTargets: String { String(localized: "network.quality.preset_targets", defaultValue: "Preset Targets") }
            static var rate: String { String(localized: "network.quality.rate", defaultValue: "Rate") }
            static var realTimeMonitorStreamDisconnected: String { String(localized: "network.quality.real_time_monitor_stream_disconnected", defaultValue: "Real-Time Monitor Stream Disconnected") }
            static var realTimeQualityMetrics: String { String(localized: "network.quality.real_time_quality_metrics", defaultValue: "Real-Time Quality Metrics") }
            static var realTimeRate: String { String(localized: "network.quality.real_time_rate", defaultValue: "Real-Time Rate") }
            static func realTimeStreamError<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.quality.real_time_stream_error", defaultValue: "Real-time stream error: \(p0)")
            }
            static var realTimeTotalRate: String { String(localized: "network.quality.real_time_total_rate", defaultValue: "Real-Time Total Rate") }
            static var realTimeUploadDownloadThroughput: String { String(localized: "network.quality.real_time_upload_download_throughput", defaultValue: "Real-time upload and download throughput over the last 30s") }
            static var receivingRealTimeQualityMetrics: String { String(localized: "network.quality.receiving_real_time_quality_metrics", defaultValue: "Receiving real-time quality metrics...") }
            static var reconnect: String { String(localized: "network.quality.reconnect", defaultValue: "Reconnect") }
            static var reliability: String { String(localized: "network.quality.reliability", defaultValue: "Reliability") }
            static var responsiveness: String { String(localized: "network.quality.responsiveness", defaultValue: "Responsiveness") }
            static var routerPushesLatencyPacketLoss: String { String(localized: "network.quality.router_pushes_latency_packet_loss", defaultValue: "The router pushes latency, packet loss, and real-time throughput every second. Please wait.") }
            static var sample: String { String(localized: "network.quality.sample", defaultValue: "Sample") }
            static var slightJitter: String { String(localized: "network.quality.slight_jitter", defaultValue: "Slight Jitter") }
            static var speedtestPing: String { String(localized: "network.quality.speedtest_ping", defaultValue: "Speedtest Ping") }
            static var startNetworkSpeedTest: String { String(localized: "network.quality.start_network_speed_test", defaultValue: "Start Network Speed Test") }
            static var startingSpeedTest: String { String(localized: "network.quality.starting_speed_test", defaultValue: "Starting speed test...") }
            static var stopSpeedTest: String { String(localized: "network.quality.stop_speed_test", defaultValue: "Stop Speed Test") }
            static var stopping: String { String(localized: "network.quality.stopping", defaultValue: "Stopping...") }
            static var totalThroughput: String { String(localized: "network.quality.total_throughput", defaultValue: "Total Throughput") }
            static var typicalLatency: String { String(localized: "network.quality.typical_latency", defaultValue: "Typical Latency") }
            static var uploadSpeed: String { String(localized: "network.quality.upload_speed", defaultValue: "Upload Speed") }
            static var wanGatewayLatency: String { String(localized: "network.quality.wan_gateway_latency", defaultValue: "WAN Gateway Latency") }
            static var worstLatency: String { String(localized: "network.quality.worst_latency", defaultValue: "Worst Latency") }
        }

        enum VLAN {
            static var addCustomSubnet: String { String(localized: "network.vlan.add_custom_subnet", defaultValue: "Add Custom Subnet") }
            static var addStaticIpReservation: String { String(localized: "network.vlan.add_static_ip_reservation", defaultValue: "Add Static IP Reservation") }
            static var addStaticReservation: String { String(localized: "network.vlan.add_static_reservation", defaultValue: "Add Static Reservation") }
            static var addSubnet: String { String(localized: "network.vlan.add_subnet", defaultValue: "Add Subnet") }
            static var advancedDhcpOptions: String { String(localized: "network.vlan.advanced_dhcp_options", defaultValue: "Advanced DHCP Options") }
            static func assignStaticLocalIpv4Address<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.vlan.assign_static_local_ipv4_address", defaultValue: "Assign a static local IPv4 address to a client by MAC address (on main network \(p0)).")
            }
            static var associatedInterface: String { String(localized: "network.vlan.associated_interface", defaultValue: "Associated Interface") }
            static var basicNetworkSettings: String { String(localized: "network.vlan.basic_network_settings", defaultValue: "Basic Network Settings") }
            static var bindPhysicalPort: String { String(localized: "network.vlan.bind_physical_port", defaultValue: "Bind Physical Port") }
            static var clearAllStaticIpReservations: String { String(localized: "network.vlan.clear_all_static_ip_reservations", defaultValue: "Clear All Static IP Reservations") }
            static func clearAllStaticIpReservationsMainNetwork<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.vlan.clear_all_static_ip_reservations_main_network", defaultValue: "Clear all \(p0) static IP reservations on the main network?")
            }
            static var clickAddStaticLeaseReserve: String { String(localized: "network.vlan.click_add_static_lease_reserve", defaultValue: "Click \"Add Static Lease\" to reserve a fixed LAN IP for a frequently used device.") }
            static var clientIsolation: String { String(localized: "network.vlan.client_isolation", defaultValue: "Client Isolation") }
            static var commonPresets: String { String(localized: "network.vlan.common_presets", defaultValue: "Common Presets") }
            static var configuredSubnets: String { String(localized: "network.vlan.configured_subnets", defaultValue: "Configured Subnets") }
            static var currentWanSubnet: String { String(localized: "network.vlan.current_wan_subnet", defaultValue: "Current WAN Subnet") }
            static var defaultGatewayOption3Optional: String { String(localized: "network.vlan.default_gateway_option_3_optional", defaultValue: "Default Gateway (Option 3, Optional)") }
            static var deleteCustomSubnet: String { String(localized: "network.vlan.delete_custom_subnet", defaultValue: "Delete Custom Subnet") }
            static func deleteCustomSubnetMakeSure<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.vlan.delete_custom_subnet_make_sure", defaultValue: "Delete custom subnet \"\(p0)\"? Make sure all ports and devices are unbound from it.")
            }
            static var deleteLprServer: String { String(localized: "network.vlan.delete_lpr_server", defaultValue: "Delete LPR Server") }
            static var deleteStaticBinding: String { String(localized: "network.vlan.delete_static_binding", defaultValue: "Delete Static Binding") }
            static var deleteStaticIpReservation: String { String(localized: "network.vlan.delete_static_ip_reservation", defaultValue: "Delete Static IP Reservation") }
            static var dhcpAddressPool: String { String(localized: "network.vlan.dhcp_address_pool", defaultValue: "DHCP Address Pool") }
            static var dhcpServer: String { String(localized: "network.vlan.dhcp_server", defaultValue: "DHCP Server") }
            static var dns1Optional: String { String(localized: "network.vlan.dns_1_optional", defaultValue: "DNS 1 (Optional)") }
            static var eG1192929: String { String(localized: "network.vlan.e_g_119_29_29", defaultValue: "e.g. 119.29.29.29") }
            static var eG1921688: String { String(localized: "network.vlan.e_g_192_168_8", defaultValue: "e.g. 192.168.8.120") }
            static var eGOfficeVlan201: String { String(localized: "network.vlan.e_g_office_vlan20_1", defaultValue: "e.g. office or vlan20 (1–32 characters)") }
            static func edit<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.vlan.edit", defaultValue: "Edit \(p0)")
            }
            static var editStaticIpReservation: String { String(localized: "network.vlan.edit_static_ip_reservation", defaultValue: "Edit Static IP Reservation") }
            static var enableClientIsolationApVlan: String { String(localized: "network.vlan.enable_client_isolation_ap_vlan", defaultValue: "Enable Client Isolation (AP/VLAN)") }
            static var enableDhcpServer: String { String(localized: "network.vlan.enable_dhcp_server", defaultValue: "Enable DHCP Server") }
            static var enableThisSubnet: String { String(localized: "network.vlan.enable_this_subnet", defaultValue: "Enable This Subnet") }
            static var endIpAddress: String { String(localized: "network.vlan.end_ip_address", defaultValue: "End IP Address") }
            static var failedRetrieveSubnetListClick: String { String(localized: "network.vlan.failed_retrieve_subnet_list_click", defaultValue: "Failed to retrieve subnet list. Click Refresh in the top right to retry.") }
            static var gatewayIp: String { String(localized: "network.vlan.gateway_ip", defaultValue: "Gateway IP") }
            static var getRecommendedIp: String { String(localized: "network.vlan.get_recommended_ip", defaultValue: "Get Recommended IP") }
            static func interface<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.vlan.interface", defaultValue: "Interface: \(p0)")
            }
            static var leaseTime: String { String(localized: "network.vlan.lease_time", defaultValue: "Lease Time") }
            static var leaseTimeMin: String { String(localized: "network.vlan.lease_time_min", defaultValue: "Lease Time (min)") }
            static var leaveBlankUseRouterAddress: String { String(localized: "network.vlan.leave_blank_use_router_address", defaultValue: "Leave blank to use router address") }
            static var lprIpv4Address: String { String(localized: "network.vlan.lpr_ipv4_address", defaultValue: "LPR IPv4 Address") }
            static var lprPrintServersUp5: String { String(localized: "network.vlan.lpr_print_servers_up_5", defaultValue: "LPR Print Servers (Up to 5, optional)") }
            static var mainNetworkAddress: String { String(localized: "network.vlan.main_network_address", defaultValue: "Main Network Address") }
            static var manageDhcpPoolsIsolationPolicies: String { String(localized: "network.vlan.manage_dhcp_pools_isolation_policies", defaultValue: "Manage DHCP pools, isolation policies, and port bindings for fixed subnets (Main, Guest, IoT) and custom 802.1Q VLAN subnets.") }
            static var manageLanIpDhcpService: String { String(localized: "network.vlan.manage_lan_ip_dhcp_service", defaultValue: "Manage LAN IP, DHCP service, and address reservations for main and extended subnets.") }
            static var n1MainNetworkFixedVlan: String { String(localized: "network.vlan.n_1_main_network_fixed_vlan", defaultValue: "1 (Main network is fixed to VLAN 1)") }
            static var n263LettersDigitsHyphens: String { String(localized: "network.vlan.n_2_63_letters_digits_hyphens", defaultValue: "2–63 letters, digits, or hyphens") }
            static var n720Range271582788: String { String(localized: "network.vlan.n_720_range_2_71582788", defaultValue: "720 (Range: 2–71582788)") }
            static var noAssociatedInterfaces: String { String(localized: "network.vlan.no_associated_interfaces", defaultValue: "No associated interfaces") }
            static var noMatchingStaticReservationEntries: String { String(localized: "network.vlan.no_matching_static_reservation_entries", defaultValue: "No matching static reservation entries found") }
            static var noStaticIpReservationRules: String { String(localized: "network.vlan.no_static_ip_reservation_rules", defaultValue: "No static IP reservation rules on the primary network") }
            static var noSubnetConfigs: String { String(localized: "network.vlan.no_subnet_configs", defaultValue: "No subnet configs") }
            static func noteDevicesSubnetWillNot<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "network.vlan.note_devices_subnet_will_not", defaultValue: "Note: Devices on this subnet will not be able to reach the upstream WAN subnet (\(p0)).")
            }
            static var parameterValidationFailed: String { String(localized: "network.vlan.parameter_validation_failed", defaultValue: "Parameter validation failed") }
            static var presetDuration: String { String(localized: "network.vlan.preset_duration", defaultValue: "Preset Duration") }
            static var quickFillFromDiscoveredClients: String { String(localized: "network.vlan.quick_fill_from_discovered_clients", defaultValue: "Quick-Fill from Discovered Clients:") }
            static var remarkOptional: String { String(localized: "network.vlan.remark_optional", defaultValue: "Remark (Optional)") }
            static func removeStaticIpReservationFor<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
                let p0 = String(describing: arg0)
                let p1 = String(describing: arg1)
                return String(localized: "network.vlan.remove_static_ip_reservation_for", defaultValue: "Remove static IP reservation for \(p0) (\(p1))?")
            }
            static var reservedIpAddress: String { String(localized: "network.vlan.reserved_ip_address", defaultValue: "Reserved IP Address") }
            static var routerIp: String { String(localized: "network.vlan.router_ip", defaultValue: "Router IP") }
            static var searchIpMacHostnameNote: String { String(localized: "network.vlan.search_ip_mac_hostname_note", defaultValue: "Search IP, MAC, hostname, or note...") }
            static var selectClient: String { String(localized: "network.vlan.select_client", defaultValue: "Select Client") }
            static var startIpAddress: String { String(localized: "network.vlan.start_ip_address", defaultValue: "Start IP Address") }
            static var staticIpAddressReservationMain: String { String(localized: "network.vlan.static_ip_address_reservation_main", defaultValue: "Static IP Address Reservation (Main)") }
            static var subnetList: String { String(localized: "network.vlan.subnet_list", defaultValue: "Subnet List") }
            static var subnetName: String { String(localized: "network.vlan.subnet_name", defaultValue: "Subnet Name") }
            static var subnetVlanTopology: String { String(localized: "network.vlan.subnet_vlan_topology", defaultValue: "Subnet & VLAN Topology") }
            static var upTo32Characters: String { String(localized: "network.vlan.up_to_32_characters", defaultValue: "Up to 32 characters") }
            static var wanAccessPolicy: String { String(localized: "network.vlan.wan_access_policy", defaultValue: "WAN Access Policy") }
            static var wanAccessRestrictionPolicy: String { String(localized: "network.vlan.wan_access_restriction_policy", defaultValue: "WAN Access Restriction Policy") }
        }
    }
}
