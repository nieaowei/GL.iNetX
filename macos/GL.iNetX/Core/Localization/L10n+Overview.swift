import Foundation

extension L10n {
    enum Overview {
        static func active<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "overview.active", defaultValue: "Active \(p0)")
        }
        static func apps<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "overview.apps", defaultValue: "Apps \(p0)")
        }
        static var autoChannel: String { String(localized: "overview.auto_channel", defaultValue: "Auto Channel") }
        static var autoRefresh: String { String(localized: "overview.auto_refresh", defaultValue: "Auto Refresh") }
        static var autoRefreshSystemStatusEvery: String { String(localized: "overview.auto_refresh_system_status_every", defaultValue: "Auto-refresh system status every 5s") }
        static func available<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "overview.available", defaultValue: "Available \(p0)")
        }
        static func cache<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "overview.cache", defaultValue: "Cache \(p0)")
        }
        static func channel<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "overview.channel", defaultValue: "Channel \(p0)")
        }
        static var checkFirmwareUpgrade: String { String(localized: "overview.check_firmware_upgrade", defaultValue: "Check Firmware Upgrade") }
        static var clientOverview: String { String(localized: "overview.client_overview", defaultValue: "Client Overview") }
        static var clockNotSynced: String { String(localized: "overview.clock_not_synced", defaultValue: "Clock Not Synced") }
        static func connected<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
            let p0 = String(describing: arg0)
            let p1 = String(describing: arg1)
            return String(localized: "overview.connected", defaultValue: "\(p0) / \(p1) connected")
        }
        static var coolingFanRunningClickOpen: String { String(localized: "overview.cooling_fan_running_click_open", defaultValue: "Cooling fan running (click to open Hardware & Peripherals)") }
        static var coolingFanStoppedClickOpen: String { String(localized: "overview.cooling_fan_stopped_click_open", defaultValue: "Cooling fan stopped (click to open Hardware & Peripherals)") }
        static var copyLanIp: String { String(localized: "overview.copy_lan_ip", defaultValue: "Copy LAN IP") }
        static var copySsid: String { String(localized: "overview.copy_ssid", defaultValue: "Copy SSID") }
        static func cores<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "overview.cores", defaultValue: "\(p0) cores")
        }
        static var cpuLoadTemperature: String { String(localized: "overview.cpu_load_temperature", defaultValue: "CPU Load & Temperature") }
        static var currentFirmwareDidNotReturn: String { String(localized: "overview.current_firmware_did_not_return", defaultValue: "Current firmware did not return memory statistics.") }
        static var details: String { String(localized: "overview.details", defaultValue: "Details") }
        static var deviceSystemProfile: String { String(localized: "overview.device_system_profile", defaultValue: "Device & System Profile") }
        static func devices<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "overview.devices", defaultValue: "\(p0) devices")
        }
        static var enterGlInetRouterIp: String { String(localized: "overview.enter_gl_inet_router_ip", defaultValue: "Enter your GL.iNet router IP and administrator password in Connection Settings.") }
        static func externalStorage<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "overview.external_storage", defaultValue: "External Storage (\(p0))")
        }
        static var failedToLoadSystemOverview: String { String(localized: "overview.failed_to_load_system_overview", defaultValue: "Failed to load system overview") }
        static var flashExternalStorage: String { String(localized: "overview.flash_external_storage", defaultValue: "Flash & External Storage") }
        static var flashUsed: String { String(localized: "overview.flash_used", defaultValue: "Flash Used") }
        static var guestIot: String { String(localized: "overview.guest_iot", defaultValue: "Guest / IoT") }
        static var guestSubnet: String { String(localized: "overview.guest_subnet", defaultValue: "Guest Subnet") }
        static var hardwareArchitecture: String { String(localized: "overview.hardware_architecture", defaultValue: "Hardware Architecture") }
        static var hostname: String { String(localized: "overview.hostname", defaultValue: "Hostname") }
        static var inUse: String { String(localized: "overview.in_use", defaultValue: "In Use") }
        static var inactive: String { String(localized: "overview.inactive", defaultValue: "Inactive") }
        static var internetWanUplink: String { String(localized: "overview.internet_wan_uplink", defaultValue: "Internet & WAN Uplink") }
        static var isolatedNetwork: String { String(localized: "overview.isolated_network", defaultValue: "Isolated Network") }
        static var kernelVersion: String { String(localized: "overview.kernel_version", defaultValue: "Kernel Version") }
        static var lanAddress: String { String(localized: "overview.lan_address", defaultValue: "LAN Address") }
        static var linkUpOnly: String { String(localized: "overview.link_up_only", defaultValue: "Link Up Only") }
        static var load: String { String(localized: "overview.load", defaultValue: "Load") }
        static var manage: String { String(localized: "overview.manage", defaultValue: "Manage") }
        static var mloNetwork: String { String(localized: "overview.mlo_network", defaultValue: "MLO Network") }
        static var netnatHardwareAccelerationEnabledSome: String { String(localized: "overview.netnat_hardware_acceleration_enabled_some", defaultValue: "NetNAT hardware acceleration is enabled. Some offloaded traffic is excluded from real-time speed stats.") }
        static var noActiveUplink: String { String(localized: "overview.no_active_uplink", defaultValue: "No Active Uplink") }
        static var noFlashStorageDataAvailable: String { String(localized: "overview.no_flash_storage_data_available", defaultValue: "No flash storage data available.") }
        static var noInternetConnection: String { String(localized: "overview.no_internet_connection", defaultValue: "No Internet Connection") }
        static var noOnlineClients: String { String(localized: "overview.no_online_clients", defaultValue: "No online clients") }
        static var noServiceStatusAvailable: String { String(localized: "overview.no_service_status_available", defaultValue: "No service status available") }
        static var noWifiConfigurations: String { String(localized: "overview.no_wifi_configurations", defaultValue: "No Wi-Fi configurations") }
        static var notReady: String { String(localized: "overview.not_ready", defaultValue: "Not Ready") }
        static var off: String { String(localized: "overview.off", defaultValue: "Off") }
        static func offline<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "overview.offline", defaultValue: "\(p0) Offline")
        }
        static var online: String { String(localized: "overview.online", defaultValue: "online") }
        static var parentalContentProtection: String { String(localized: "overview.parental_content_protection", defaultValue: "Parental & Content Protection") }
        static var pendingEnable: String { String(localized: "overview.pending_enable", defaultValue: "Pending Enable") }
        static var physicalPortsPanel: String { String(localized: "overview.physical_ports_panel", defaultValue: "Physical Ports Panel") }
        static var protected: String { String(localized: "overview.protected", defaultValue: "Protected") }
        static var realTimeThroughputActiveDevices: String { String(localized: "overview.real_time_throughput_active_devices", defaultValue: "Real-Time Throughput & Active Devices") }
        static func repeater<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "overview.repeater", defaultValue: "Repeater · \(p0)")
        }
        static var routerModel: String { String(localized: "overview.router_model", defaultValue: "Router Model") }
        static func running<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "overview.running", defaultValue: "\(p0) running")
        }
        static var serialNumber: String { String(localized: "overview.serial_number", defaultValue: "Serial Number") }
        static var sqmRunning: String { String(localized: "overview.sqm_running", defaultValue: "SQM Running") }
        static func system<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "overview.system", defaultValue: "System \(p0)")
        }
        static var trafficControlSqm: String { String(localized: "overview.traffic_control_sqm", defaultValue: "Traffic Control / SQM") }
        static var untitled: String { String(localized: "overview.untitled", defaultValue: "Untitled") }
        static func updatedAt<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "overview.updated_at", defaultValue: "Updated at \(p0)")
        }
        static var uplinkInterface: String { String(localized: "overview.uplink_interface", defaultValue: "Uplink Interface") }
        static func uptime<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "overview.uptime", defaultValue: "Uptime: \(p0)")
        }
        static var usbProtocolModeClickOpen: String { String(localized: "overview.usb_protocol_mode_click_open", defaultValue: "USB Protocol Mode (Click to open Hardware & Peripherals)") }
        static func used<T0: CustomStringConvertible, T1: CustomStringConvertible>(_ arg0: T0, _ arg1: T1) -> String {
            let p0 = String(describing: arg0)
            let p1 = String(describing: arg1)
            return String(localized: "overview.used", defaultValue: "Used \(p0) / \(p1)")
        }
        static var viewNetworkMode: String { String(localized: "overview.view_network_mode", defaultValue: "View Network Mode") }
        static var vpnCoreServices: String { String(localized: "overview.vpn_core_services", defaultValue: "VPN & Core Services") }
        static var wgServer: String { String(localized: "overview.wg_server", defaultValue: "WG Server") }
        static var wifi: String { String(localized: "overview.wifi", defaultValue: "Wi-Fi") }
        static var wired: String { String(localized: "overview.wired", defaultValue: "Wired") }
    }
}
