import Foundation

extension L10n {
    enum Wireless {
        static func addedMeshNodes<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "wireless.added_mesh_nodes", defaultValue: "Added \(p0) Mesh nodes")
        }
        static var agentNode: String { String(localized: "wireless.agent_node", defaultValue: "Agent Node") }
        static var aggregatedBandsSelectLeast2: String { String(localized: "wireless.aggregated_bands_select_least_2", defaultValue: "Aggregated Bands (Select at least 2)") }
        static var apply: String { String(localized: "wireless.apply", defaultValue: "Apply") }
        static var applyMloSettings: String { String(localized: "wireless.apply_mlo_settings", defaultValue: "Apply MLO Settings") }
        static var applyRadioSettings: String { String(localized: "wireless.apply_radio_settings", defaultValue: "Apply Radio Settings") }
        static var bandwidth: String { String(localized: "wireless.bandwidth", defaultValue: "Bandwidth") }
        static var broadcastSettings: String { String(localized: "wireless.broadcast_settings", defaultValue: "Broadcast Settings") }
        static var channelConflict: String { String(localized: "wireless.channel_conflict", defaultValue: "Channel Conflict") }
        static var combinesMultipleRadioBandsHigher: String { String(localized: "wireless.combines_multiple_radio_bands_higher", defaultValue: "Combines multiple radio bands for higher throughput and lower latency (mld0)") }
        static var configureIndoorOutdoorRegulatoryMode: String { String(localized: "wireless.configure_indoor_outdoor_regulatory_mode", defaultValue: "Configure indoor/outdoor regulatory mode and view the wireless country code") }
        static var copyBssid: String { String(localized: "wireless.copy_bssid", defaultValue: "Copy BSSID") }
        static func currentChannel<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "wireless.current_channel", defaultValue: "Current channel \(p0)")
        }
        static var currentEasymeshOperationStillProgress: String { String(localized: "wireless.current_easymesh_operation_still_progress", defaultValue: "Current EasyMesh operation is still in progress. Please try again later.") }
        static var dfsRadarCheckInProgress: String { String(localized: "wireless.dfs_radar_check_in_progress", defaultValue: "DFS Radar Check in Progress") }
        static var downloadComplete: String { String(localized: "wireless.download_complete", defaultValue: "Download complete") }
        static var downloadFailed: String { String(localized: "wireless.download_failed", defaultValue: "Download failed") }
        static func downloading<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "wireless.downloading", defaultValue: "Downloading (\(p0)%)")
        }
        static var dynamicFrequencySelectionDfs: String { String(localized: "wireless.dynamic_frequency_selection_dfs", defaultValue: "Dynamic Frequency Selection (DFS)") }
        static var easymeshDisabledTopologyOptimizationCannot: String { String(localized: "wireless.easymesh_disabled_topology_optimization_cannot", defaultValue: "EasyMesh is disabled; topology optimization cannot run.") }
        static func easymeshEnabled<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "wireless.easymesh_enabled", defaultValue: "EasyMesh enabled (\(p0))")
        }
        static var easymeshTopologyOptimizationTriggered: String { String(localized: "wireless.easymesh_topology_optimization_triggered", defaultValue: "EasyMesh topology optimization triggered") }
        static var easymeshTurnedOff: String { String(localized: "wireless.easymesh_turned_off", defaultValue: "EasyMesh turned off") }
        static func easymeshTurnedOffManagementIp<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "wireless.easymesh_turned_off_management_ip", defaultValue: "EasyMesh turned off, management IP: \(p0)")
        }
        static var enableDfsChannel160Mhz: String { String(localized: "wireless.enable_dfs_channel_160_mhz", defaultValue: "Enable DFS Channel or 160 MHz Bandwidth?") }
        static var enableMlo: String { String(localized: "wireless.enable_mlo", defaultValue: "Enable MLO") }
        static var enableThisWifiInterface: String { String(localized: "wireless.enable_this_wifi_interface", defaultValue: "Enable This Wi-Fi Interface") }
        static func enabled<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "wireless.enabled", defaultValue: "Enabled \(p0)")
        }
        static var encryption: String { String(localized: "wireless.encryption", defaultValue: "Encryption") }
        static func encryptionFormatted<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "wireless.encryption_formatted", defaultValue: "Encryption: \(p0)")
        }
        static var enterMloSsid: String { String(localized: "wireless.enter_mlo_ssid", defaultValue: "Enter MLO SSID") }
        static var environment: String { String(localized: "wireless.environment", defaultValue: "Environment") }
        static var environmentRfRegion: String { String(localized: "wireless.environment_rf_region", defaultValue: "Environment & RF Region") }
        static var failedRetrieve2g45gWifi: String { String(localized: "wireless.failed_retrieve_2g4_5g_wifi", defaultValue: "Failed to retrieve 2.4 GHz or 5 GHz Wi-Fi interface settings.") }
        static var firmwareVerificationFailed: String { String(localized: "wireless.firmware_verification_failed", defaultValue: "Firmware Verification Failed") }
        static var firmwareVerificationSucceeded: String { String(localized: "wireless.firmware_verification_succeeded", defaultValue: "Firmware Verification Succeeded") }
        static var flashingUpgrade: String { String(localized: "wireless.flashing_upgrade", defaultValue: "Flashing Upgrade") }
        static var hidden: String { String(localized: "wireless.hidden", defaultValue: "Hidden") }
        static var hideSsid: String { String(localized: "wireless.hide_ssid", defaultValue: "Hide SSID") }
        static var high: String { String(localized: "wireless.high", defaultValue: "High") }
        static var indoor: String { String(localized: "wireless.indoor", defaultValue: "Indoor") }
        static var initialized: String { String(localized: "wireless.initialized", defaultValue: "Initialized") }
        static var low: String { String(localized: "wireless.low", defaultValue: "Low") }
        static var lowPowerSleepModeActive: String { String(localized: "wireless.low_power_sleep_mode_active", defaultValue: "Low-power sleep mode active") }
        static var mainNetwork: String { String(localized: "wireless.main_network", defaultValue: "Main Network") }
        static var mainNetworkInterfaceCannotDeleted: String { String(localized: "wireless.main_network_interface_cannot_deleted", defaultValue: "The main network interface cannot be deleted.") }
        static var mainRouterController: String { String(localized: "wireless.main_router_controller", defaultValue: "Main Router (Controller)") }
        static var max: String { String(localized: "wireless.max", defaultValue: "Max") }
        static var medium: String { String(localized: "wireless.medium", defaultValue: "Medium") }
        static var mloDisabled: String { String(localized: "wireless.mlo_disabled", defaultValue: "MLO Disabled") }
        static var mloEnabled: String { String(localized: "wireless.mlo_enabled", defaultValue: "MLO Enabled") }
        static var n64CharacterKeyMustContain: String { String(localized: "wireless.n_64_character_key_must_contain", defaultValue: "64-character key must contain only hexadecimal characters (0-9, A-F, a-f).") }
        static var n863CharacterPassword: String { String(localized: "wireless.n_8_63_character_password", defaultValue: "8–63 character password") }
        static var noAvailableMeshSubNodes: String { String(localized: "wireless.no_available_mesh_sub_nodes", defaultValue: "No available Mesh sub-nodes found.") }
        static var noWifiBands: String { String(localized: "wireless.no_wifi_bands", defaultValue: "No Wi-Fi bands") }
        static var nodeFirmwareUpgradeStarted: String { String(localized: "wireless.node_firmware_upgrade_started", defaultValue: "Node firmware upgrade started") }
        static var nodeLedTurnedOff: String { String(localized: "wireless.node_led_turned_off", defaultValue: "Node LED turned off") }
        static var nodeLedTurnedOn: String { String(localized: "wireless.node_led_turned_on", defaultValue: "Node LED turned on") }
        static func nodeNameMust132<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "wireless.node_name_must_1_32", defaultValue: "Node name must be 1 to 32 bytes (currently \(p0) bytes).")
        }
        static var nodeNameUpdated: String { String(localized: "wireless.node_name_updated", defaultValue: "Node name updated") }
        static var notCreated: String { String(localized: "wireless.not_created", defaultValue: "Not Created") }
        static var openNoEncryption: String { String(localized: "wireless.open_no_encryption", defaultValue: "Open (No Encryption)") }
        static var outdoor: String { String(localized: "wireless.outdoor", defaultValue: "Outdoor") }
        static var preparingUpgrade: String { String(localized: "wireless.preparing_upgrade", defaultValue: "Preparing Upgrade") }
        static func primaryNetworkInterfaceNotFound<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "wireless.primary_network_interface_not_found", defaultValue: "Primary network interface for \(p0) not found.")
        }
        static func radioDevice<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "wireless.radio_device", defaultValue: "Radio Device: \(p0)")
        }
        static var randomBssid: String { String(localized: "wireless.random_bssid", defaultValue: "Random BSSID") }
        static var ready: String { String(localized: "wireless.ready", defaultValue: "Ready") }
        static var rebootCommandSentToNode: String { String(localized: "wireless.reboot_command_sent_to_node", defaultValue: "Reboot command sent to node") }
        static var reset: String { String(localized: "wireless.reset", defaultValue: "Reset") }
        static func resetFormatted<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "wireless.reset_formatted", defaultValue: "Reset \(p0)")
        }
        static var resetMlo: String { String(localized: "wireless.reset_mlo", defaultValue: "Reset MLO") }
        static func resetQuestion<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "wireless.reset_question", defaultValue: "Reset \(p0)?")
        }
        static var resetWifi7Mlo: String { String(localized: "wireless.reset_wifi_7_mlo", defaultValue: "Reset Wi-Fi 7 MLO?") }
        static var resetWifi7MloConfiguration: String { String(localized: "wireless.reset_wifi_7_mlo_configuration", defaultValue: "Reset Wi-Fi 7 MLO configuration") }
        static var resettingWillDisableClearMlo: String { String(localized: "wireless.resetting_will_disable_clear_mlo", defaultValue: "Resetting will disable and clear the MLO (mld0) interface configuration.") }
        static var resettingWillDisableRestoreVirtual: String { String(localized: "wireless.resetting_will_disable_restore_virtual", defaultValue: "Resetting will disable and restore this virtual interface to its default state.") }
        static var rfHardwareSpecs: String { String(localized: "wireless.rf_hardware_specs", defaultValue: "RF Hardware Specs") }
        static var routerWifiLowPowerSleep: String { String(localized: "wireless.router_wifi_low_power_sleep", defaultValue: "The router is in Wi-Fi low-power sleep mode; some radio interfaces may be temporarily unavailable.") }
        static func savedConfiguration<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "wireless.saved_configuration", defaultValue: "Saved \(p0) configuration")
        }
        static func savedRadioSettings<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "wireless.saved_radio_settings", defaultValue: "Saved \(p0) radio settings")
        }
        static var savedWifi7MloSettings: String { String(localized: "wireless.saved_wifi_7_mlo_settings", defaultValue: "Saved Wi-Fi 7 MLO settings") }
        static var scanningNearbyNodesTimedOut: String { String(localized: "wireless.scanning_nearby_nodes_timed_out", defaultValue: "Scanning for nearby nodes timed out. Please try again.") }
        static var selectLeast2BandsEnable: String { String(localized: "wireless.select_least_2_bands_enable", defaultValue: "Select at least 2 bands to enable MLO.") }
        static var selectLeast2BandsEnableWifi7Mlo: String { String(localized: "wireless.select_least_2_bands_enable_wifi_7_mlo", defaultValue: "Select at least 2 bands to enable Wi-Fi 7 MLO.") }
        static var selectLeastOneNodeAdd: String { String(localized: "wireless.select_least_one_node_add", defaultValue: "Please select at least one node to add.") }
        static var selectedNodeRemoved: String { String(localized: "wireless.selected_node_removed", defaultValue: "Selected node removed") }
        static func status<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "wireless.status", defaultValue: "Status \(p0)")
        }
        static var switchedToIndoorMode: String { String(localized: "wireless.switched_to_indoor_mode", defaultValue: "Switched to Indoor mode") }
        static var switchedToOutdoorMode: String { String(localized: "wireless.switched_to_outdoor_mode", defaultValue: "Switched to Outdoor mode") }
        static var transmitPowerUpdated: String { String(localized: "wireless.transmit_power_updated", defaultValue: "Transmit power updated") }
        static func turnedOff<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "wireless.turned_off", defaultValue: "Turned off \(p0)")
        }
        static var txPower: String { String(localized: "wireless.tx_power", defaultValue: "TX Power") }
        static var unknownStatus: String { String(localized: "wireless.unknown_status", defaultValue: "Unknown Status") }
        static var unsupported: String { String(localized: "wireless.unsupported", defaultValue: "Unsupported") }
        static var useRandomBssid: String { String(localized: "wireless.use_random_bssid", defaultValue: "Use Random BSSID") }
        static var usingDfsChannels160Mhz: String { String(localized: "wireless.using_dfs_channels_160_mhz", defaultValue: "Using DFS channels or 160 MHz bandwidth requires radar detection (CAC), which may briefly interrupt 5 GHz Wi-Fi.") }
        static var virtualNetworkInterfaces: String { String(localized: "wireless.virtual_network_interfaces", defaultValue: "Virtual Network Interfaces") }
        static func wifi<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "wireless.wifi", defaultValue: "\(p0) Wi-Fi")
        }
        static var wifi7MloEnabled: String { String(localized: "wireless.wifi_7_mlo_enabled", defaultValue: "Wi-Fi 7 MLO enabled") }
        static var wifi7MloTurnedOff: String { String(localized: "wireless.wifi_7_mlo_turned_off", defaultValue: "Wi-Fi 7 MLO turned off") }
        static var wifi7MultiLinkOperation: String { String(localized: "wireless.wifi_7_multi_link_operation", defaultValue: "Wi-Fi 7 Multi-Link Operation (MLO)") }
        static var wifiCountryRegion: String { String(localized: "wireless.wifi_country_region", defaultValue: "Wi-Fi Country/Region") }
        static var wifiMode: String { String(localized: "wireless.wifi_mode", defaultValue: "Wi-Fi Mode") }
        static var wifiNameSsid: String { String(localized: "wireless.wifi_name_ssid", defaultValue: "Wi-Fi Name (SSID)") }
        static var wifiNameSsidCannotEmpty: String { String(localized: "wireless.wifi_name_ssid_cannot_empty", defaultValue: "Wi-Fi name (SSID) cannot be empty.") }
        static func wifiNameSsidCannotExceed<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "wireless.wifi_name_ssid_cannot_exceed", defaultValue: "Wi-Fi name (SSID) cannot exceed 32 bytes (currently \(p0) bytes).")
        }
        static var wifiPasswordCanOnlyContain: String { String(localized: "wireless.wifi_password_can_only_contain", defaultValue: "Wi-Fi password can only contain printable ASCII characters (no Chinese or control characters).") }
        static var wifiPasswordMust863: String { String(localized: "wireless.wifi_password_must_8_63", defaultValue: "Wi-Fi password must be 8 to 63 characters or a 64-character hex key.") }
        static var wpa3SaePasswordMust8: String { String(localized: "wireless.wpa3_sae_password_must_8", defaultValue: "WPA3-SAE password must be 8 to 63 characters.") }

        enum EasyMesh {
            static var addEasymeshSubNode: String { String(localized: "wireless.easymesh.add_easymesh_sub_node", defaultValue: "Add EasyMesh Sub-node") }
            static func addSelectedPeers<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "wireless.easymesh.add_selected_peers", defaultValue: "Add Selected Peers (\(p0))")
            }
            static var adding: String { String(localized: "wireless.easymesh.adding", defaultValue: "Adding...") }
            static var adminIpAfterReset: String { String(localized: "wireless.easymesh.admin_ip_after_reset", defaultValue: "Admin IP After Reset") }
            static func agentL<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "wireless.easymesh.agent_l", defaultValue: "Agent L\(p0)")
            }
            static var applyRoleSettings: String { String(localized: "wireless.easymesh.apply_role_settings", defaultValue: "Apply Role Settings") }
            static var backhaulConnectionStatus: String { String(localized: "wireless.easymesh.backhaul_connection_status", defaultValue: "Backhaul Connection Status") }
            static var backhaulLinkType: String { String(localized: "wireless.easymesh.backhaul_link_type", defaultValue: "Backhaul Link Type") }
            static var backhaulSignalStrength: String { String(localized: "wireless.easymesh.backhaul_signal_strength", defaultValue: "Backhaul Signal Strength") }
            static var checkNodeFirmware: String { String(localized: "wireless.easymesh.check_node_firmware", defaultValue: "Check Node Firmware") }
            static var checkSubNodeSPower: String { String(localized: "wireless.easymesh.check_sub_node_s_power", defaultValue: "Check the sub-node's power and distance, then click Rescan.") }
            static func clients<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "wireless.easymesh.clients", defaultValue: "Clients: \(p0)")
            }
            static var configureRouterMainRouterController: String { String(localized: "wireless.easymesh.configure_router_main_router_controller", defaultValue: "Configure the router as a main router (Controller) or Mesh node (Agent)") }
            static var currentMeshNetworkLanAddress: String { String(localized: "wireless.easymesh.current_mesh_network_lan_address", defaultValue: "Current Mesh network LAN address, prefix, gateway, and DNS settings") }
            static var deviceRole: String { String(localized: "wireless.easymesh.device_role", defaultValue: "Device Role") }
            static var disableResetMesh: String { String(localized: "wireless.easymesh.disable_reset_mesh", defaultValue: "Disable / Reset Mesh") }
            static var disablingResettingEasymeshWillDissolve: String { String(localized: "wireless.easymesh.disabling_resetting_easymesh_will_dissolve", defaultValue: "Disabling or resetting EasyMesh will dissolve the current Mesh network. If this device is a sub-node, it may revert to a standalone router and change its management IP.") }
            static var easymeshConfiguration: String { String(localized: "wireless.easymesh.easymesh_configuration", defaultValue: "EasyMesh Configuration") }
            static var easymeshIsCurrentlyDisabled: String { String(localized: "wireless.easymesh.easymesh_is_currently_disabled", defaultValue: "EasyMesh is currently disabled") }
            static var enableEasymesh: String { String(localized: "wireless.easymesh.enable_easymesh", defaultValue: "Enable EasyMesh") }
            static var enterNewMeshNodeName: String { String(localized: "wireless.easymesh.enter_new_mesh_node_name", defaultValue: "Enter a new Mesh node name (1–32 characters).") }
            static func firmware<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "wireless.easymesh.firmware", defaultValue: "Firmware: \(p0)")
            }
            static var gateway: String { String(localized: "wireless.easymesh.gateway", defaultValue: "Gateway") }
            static var initializing: String { String(localized: "wireless.easymesh.initializing", defaultValue: "Initializing") }
            static var lanInformation: String { String(localized: "wireless.easymesh.lan_information", defaultValue: "LAN Information") }
            static var mainRouterMac: String { String(localized: "wireless.easymesh.main_router_mac", defaultValue: "Main Router MAC") }
            static var makeSureGlInetMesh: String { String(localized: "wireless.easymesh.make_sure_gl_inet_mesh", defaultValue: "Make sure the GL.iNet Mesh sub-node is powered on and ready for pairing.") }
            static var meshDisabled: String { String(localized: "wireless.easymesh.mesh_disabled", defaultValue: "Mesh Disabled") }
            static var meshServiceReady: String { String(localized: "wireless.easymesh.mesh_service_ready", defaultValue: "Mesh Service Ready") }
            static var meshTopologyNodes: String { String(localized: "wireless.easymesh.mesh_topology_nodes", defaultValue: "Mesh Topology & Nodes") }
            static func model<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "wireless.easymesh.model", defaultValue: "Model: \(p0)")
            }
            static var networkingStatus: String { String(localized: "wireless.easymesh.networking_status", defaultValue: "Networking Status") }
            static func newFirmwareAvailable<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "wireless.easymesh.new_firmware_available", defaultValue: "New firmware available: \(p0)")
            }
            static var noMeshTopologyNodesAvailable: String { String(localized: "wireless.easymesh.no_mesh_topology_nodes_available", defaultValue: "No Mesh topology nodes available.") }
            static var noNodesFoundToAdd: String { String(localized: "wireless.easymesh.no_nodes_found_to_add", defaultValue: "No nodes found to add") }
            static var nodeItsConnectedClientsWill: String { String(localized: "wireless.easymesh.node_its_connected_clients_will", defaultValue: "This node and its connected clients will briefly lose connectivity during the reboot.") }
            static var nodeName132Characters: String { String(localized: "wireless.easymesh.node_name_1_32_characters", defaultValue: "Node Name (1–32 characters)") }
            static var nodeWillRemovedCurrentEasymesh: String { String(localized: "wireless.easymesh.node_will_removed_current_easymesh", defaultValue: "This node will be removed from the current EasyMesh network and reset to an unpaired state.") }
            static var optimizeTopology: String { String(localized: "wireless.easymesh.optimize_topology", defaultValue: "Optimize Topology") }
            static func pairing<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "wireless.easymesh.pairing", defaultValue: "Pairing: \(p0)")
            }
            static var pairingCode: String { String(localized: "wireless.easymesh.pairing_code", defaultValue: "Pairing Code") }
            static var realTimeInitializationBackhaulLink: String { String(localized: "wireless.easymesh.real_time_initialization_backhaul_link", defaultValue: "Real-time initialization, backhaul link, pairing, and topology optimization status") }
            static var rebootNode: String { String(localized: "wireless.easymesh.reboot_node", defaultValue: "Reboot Node") }
            static func rebootNodeFormatted<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "wireless.easymesh.reboot_node_formatted", defaultValue: "Reboot node \(p0)?")
            }
            static var remove: String { String(localized: "wireless.easymesh.remove", defaultValue: "Remove") }
            static var removeNode: String { String(localized: "wireless.easymesh.remove_node", defaultValue: "Remove Node") }
            static func removeNodeFormatted<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "wireless.easymesh.remove_node_formatted", defaultValue: "Remove node \(p0)?")
            }
            static var renameNode: String { String(localized: "wireless.easymesh.rename_node", defaultValue: "Rename Node") }
            static var routerHasNotJoinedCreated: String { String(localized: "wireless.easymesh.router_has_not_joined_created", defaultValue: "Router has not joined or created an EasyMesh network") }
            static func sRemaining<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "wireless.easymesh.s_remaining", defaultValue: "(\(p0)s remaining)")
            }
            static var scanComplete: String { String(localized: "wireless.easymesh.scan_complete", defaultValue: "Scan Complete") }
            static var scanFailed: String { String(localized: "wireless.easymesh.scan_failed", defaultValue: "Scan Failed") }
            static var scanTimedOut: String { String(localized: "wireless.easymesh.scan_timed_out", defaultValue: "Scan Timed Out") }
            static var scanToAddNode: String { String(localized: "wireless.easymesh.scan_to_add_node", defaultValue: "Scan to Add Node") }
            static var scanning: String { String(localized: "wireless.easymesh.scanning", defaultValue: "Scanning") }
            static var scanningNearbyEasymeshNodes: String { String(localized: "wireless.easymesh.scanning_nearby_easymesh_nodes", defaultValue: "Scanning nearby EasyMesh nodes...") }
            static var selectDeviceRoleAboveClick: String { String(localized: "wireless.easymesh.select_device_role_above_click", defaultValue: "Select a device role above and click \"Enable EasyMesh\" to create a Mesh network as the main router or join an existing one as a sub-node.") }
            static func signalDbm<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "wireless.easymesh.signal_dbm", defaultValue: "Signal: \(p0) dBm")
            }
            static var subNodesWillDownloadFirmware: String { String(localized: "wireless.easymesh.sub_nodes_will_download_firmware", defaultValue: "Sub-nodes will download the firmware and reboot automatically during the upgrade. This may take several minutes; do not power off.") }
            static var subnetPrefix: String { String(localized: "wireless.easymesh.subnet_prefix", defaultValue: "Subnet Prefix") }
            static func topologyOptimization<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "wireless.easymesh.topology_optimization", defaultValue: "Topology optimization: \(p0)")
            }
            static var turnOff: String { String(localized: "wireless.easymesh.turn_off", defaultValue: "Turn Off") }
            static var turnOffEasymesh: String { String(localized: "wireless.easymesh.turn_off_easymesh", defaultValue: "Turn off EasyMesh?") }
            static var upgrade: String { String(localized: "wireless.easymesh.upgrade", defaultValue: "Upgrade") }
            static var upgradeFirmware: String { String(localized: "wireless.easymesh.upgrade_firmware", defaultValue: "Upgrade Firmware") }
            static func upgradeFirmwareForNode<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "wireless.easymesh.upgrade_firmware_for_node", defaultValue: "Upgrade firmware for node \(p0)?")
            }
            static func upgradeStatus<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "wireless.easymesh.upgrade_status", defaultValue: "Upgrade status: \(p0)")
            }
            static func upstreamNode<T0: CustomStringConvertible>(_ arg0: T0) -> String {
                let p0 = String(describing: arg0)
                return String(localized: "wireless.easymesh.upstream_node", defaultValue: "Upstream Node: \(p0)")
            }
            static var viewMainSubNodeHierarchy: String { String(localized: "wireless.easymesh.view_main_sub_node_hierarchy", defaultValue: "View main/sub-node hierarchy, client counts, LED control, and firmware upgrades") }
        }
    }
}
