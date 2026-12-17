import Foundation

extension L10n {
    enum Nav {
        static var accessPointAp: String { String(localized: "nav.access_point_ap", defaultValue: "Access Point (AP)") }
        static var accessWireless: String { String(localized: "nav.access_wireless", defaultValue: "Access & Wireless") }
        static var adBlocking: String { String(localized: "nav.ad_blocking", defaultValue: "Ad Blocking") }
        static var adFiltering: String { String(localized: "nav.ad_filtering", defaultValue: "Ad Filtering") }
        static var adRemoval: String { String(localized: "nav.ad_removal", defaultValue: "Ad Removal") }
        static var adminPortal: String { String(localized: "nav.admin_portal", defaultValue: "Admin Portal") }
        static var anonymous: String { String(localized: "nav.anonymous", defaultValue: "Anonymous") }
        static var appTraffic: String { String(localized: "nav.app_traffic", defaultValue: "App Traffic") }
        static var automaticPortMapping: String { String(localized: "nav.automatic_port_mapping", defaultValue: "Automatic Port Mapping") }
        static var bandwidth: String { String(localized: "nav.bandwidth", defaultValue: "Bandwidth") }
        static var block: String { String(localized: "nav.block", defaultValue: "Block") }
        static var bridge: String { String(localized: "nav.bridge", defaultValue: "Bridge") }
        static var bufferbloat: String { String(localized: "nav.bufferbloat", defaultValue: "Bufferbloat") }
        static var cellular: String { String(localized: "nav.cellular", defaultValue: "Cellular") }
        static var clientsStatistics: String { String(localized: "nav.clients_statistics", defaultValue: "Clients & Statistics") }
        static var clock: String { String(localized: "nav.clock", defaultValue: "Clock") }
        static var cloudManagement: String { String(localized: "nav.cloud_management", defaultValue: "Cloud Management") }
        static var cronJobs: String { String(localized: "nav.cron_jobs", defaultValue: "Cron Jobs") }
        static var customDomain: String { String(localized: "nav.custom_domain", defaultValue: "Custom Domain") }
        static var dashboard: String { String(localized: "nav.dashboard", defaultValue: "Dashboard") }
        static var devices: String { String(localized: "nav.devices", defaultValue: "Devices") }
        static var diagnosticsLogs: String { String(localized: "nav.diagnostics_logs", defaultValue: "Diagnostics & Logs") }
        static var dialUp: String { String(localized: "nav.dial_up", defaultValue: "Dial-up") }
        static var dnsAdBlocking: String { String(localized: "nav.dns_ad_blocking", defaultValue: "DNS & Ad Blocking") }
        static var dropinGateway: String { String(localized: "nav.dropin_gateway", defaultValue: "Drop-in Gateway") }
        static var dualWan: String { String(localized: "nav.dual_wan", defaultValue: "Dual WAN") }
        static var ethernetPorts: String { String(localized: "nav.ethernet_ports", defaultValue: "Ethernet Ports") }
        static var extender: String { String(localized: "nav.extender", defaultValue: "Extender") }
        static var extenderV2: String { String(localized: "nav.extender_v2", defaultValue: "Extender") }
        static var extensions: String { String(localized: "nav.extensions", defaultValue: "Extensions") }
        static var fileSharing: String { String(localized: "nav.file_sharing", defaultValue: "File Sharing") }
        static var firewall: String { String(localized: "nav.firewall", defaultValue: "Firewall") }
        static var firewallControl: String { String(localized: "nav.firewall_control", defaultValue: "Firewall & Control") }
        static var firewallPorts: String { String(localized: "nav.firewall_ports", defaultValue: "Firewall & Ports") }
        static var firmwareMaintenance: String { String(localized: "nav.firmware_maintenance", defaultValue: "Firmware & Maintenance") }
        static var fixedIp: String { String(localized: "nav.fixed_ip", defaultValue: "Fixed IP") }
        static var flashFirmware: String { String(localized: "nav.flash_firmware", defaultValue: "Flash Firmware") }
        static var flowOffload: String { String(localized: "nav.flow_offload", defaultValue: "Flow Offload") }
        static var hardwareAcceleration: String { String(localized: "nav.hardware_acceleration", defaultValue: "Hardware Acceleration") }
        static var healthCheck: String { String(localized: "nav.health_check", defaultValue: "Health Check") }
        static var internet: String { String(localized: "nav.internet", defaultValue: "Internet") }
        static var internetAccessControl: String { String(localized: "nav.internet_access_control", defaultValue: "Internet Access Control") }
        static var kids: String { String(localized: "nav.kids", defaultValue: "Kids") }
        static var lan: String { String(localized: "nav.lan", defaultValue: "LAN") }
        static var lanMulticast: String { String(localized: "nav.lan_multicast", defaultValue: "LAN & Multicast") }
        static var lanSubnets: String { String(localized: "nav.lan_subnets", defaultValue: "LAN & Subnets") }
        static var latency: String { String(localized: "nav.latency", defaultValue: "Latency") }
        static var localNetworkTraffic: String { String(localized: "nav.local_network_traffic", defaultValue: "Local Network & Traffic") }
        static var loginCredentials: String { String(localized: "nav.login_credentials", defaultValue: "Login Credentials") }
        static var loginPassword: String { String(localized: "nav.login_password", defaultValue: "Login Password") }
        static var memory: String { String(localized: "nav.memory", defaultValue: "Memory") }
        static var meshMainNode: String { String(localized: "nav.mesh_main_node", defaultValue: "Mesh Main Node") }
        static var meshNetworking: String { String(localized: "nav.mesh_networking", defaultValue: "Mesh Networking") }
        static var meshRemoteAccess: String { String(localized: "nav.mesh_remote_access", defaultValue: "Mesh & Remote Access") }
        static var meshSubNodeAgent: String { String(localized: "nav.mesh_sub_node_agent", defaultValue: "Mesh Sub-node (Agent)") }
        static var meshVpn: String { String(localized: "nav.mesh_vpn", defaultValue: "Mesh VPN") }
        static func mode<T0: CustomStringConvertible>(_ arg0: T0) -> String {
            let p0 = String(describing: arg0)
            return String(localized: "nav.mode", defaultValue: "Mode \(p0)")
        }
        static var multicast: String { String(localized: "nav.multicast", defaultValue: "Multicast") }
        static var natTraversal: String { String(localized: "nav.nat_traversal", defaultValue: "NAT Traversal") }
        static var natTraversalV2: String { String(localized: "nav.nat_traversal_v2", defaultValue: "NAT Traversal") }
        static var onionRouting: String { String(localized: "nav.onion_routing", defaultValue: "Onion Routing") }
        static var onlineDevices: String { String(localized: "nav.online_devices", defaultValue: "Online Devices") }
        static var openPorts: String { String(localized: "nav.open_ports", defaultValue: "Open Ports") }
        static var packageFeeds: String { String(localized: "nav.package_feeds", defaultValue: "Package Feeds") }
        static var passthrough: String { String(localized: "nav.passthrough", defaultValue: "Passthrough") }
        static var pauseInternet: String { String(localized: "nav.pause_internet", defaultValue: "Pause Internet") }
        static var plugins: String { String(localized: "nav.plugins", defaultValue: "Plugins") }
        static var policyRouting: String { String(localized: "nav.policy_routing", defaultValue: "Policy Routing") }
        static var portForward: String { String(localized: "nav.port_forward", defaultValue: "Port Forward") }
        static var portMapping: String { String(localized: "nav.port_mapping", defaultValue: "Port Mapping") }
        static var publicIp: String { String(localized: "nav.public_ip", defaultValue: "Public IP") }
        static var remoteAccess: String { String(localized: "nav.remote_access", defaultValue: "Remote Access") }
        static var remoteManagement: String { String(localized: "nav.remote_management", defaultValue: "Remote Management") }
        static var repeater: String { String(localized: "nav.repeater", defaultValue: "Repeater") }
        static var risks: String { String(localized: "nav.risks", defaultValue: "Risks") }
        static var rules: String { String(localized: "nav.rules", defaultValue: "Rules") }
        static var securityAccess: String { String(localized: "nav.security_access", defaultValue: "Security & Access") }
        static var securityCheck: String { String(localized: "nav.security_check", defaultValue: "Security Check") }
        static var securityProtection: String { String(localized: "nav.security_protection", defaultValue: "Security Protection") }
        static var speedTest: String { String(localized: "nav.speed_test", defaultValue: "Speed Test") }
        static var splitTunneling: String { String(localized: "nav.split_tunneling", defaultValue: "Split Tunneling") }
        static var staticAssignment: String { String(localized: "nav.static_assignment", defaultValue: "Static Assignment") }
        static var staticBinding: String { String(localized: "nav.static_binding", defaultValue: "Static Binding") }
        static var statistics: String { String(localized: "nav.statistics", defaultValue: "Statistics") }
        static var subNode: String { String(localized: "nav.sub_node", defaultValue: "Sub-Node") }
        static var systemOperations: String { String(localized: "nav.system_operations", defaultValue: "System & Operations") }
        static var tethering: String { String(localized: "nav.tethering", defaultValue: "Tethering") }
        static var timeLimit: String { String(localized: "nav.time_limit", defaultValue: "Time Limit") }
        static var timeSchedules: String { String(localized: "nav.time_schedules", defaultValue: "Time & Schedules") }
        static var toggleSwitch: String { String(localized: "nav.toggle_switch", defaultValue: "Toggle Switch") }
        static var traffic: String { String(localized: "nav.traffic", defaultValue: "Traffic") }
        static var trafficAcceleration: String { String(localized: "nav.traffic_acceleration", defaultValue: "Traffic & Acceleration") }
        static var trafficControl: String { String(localized: "nav.traffic_control", defaultValue: "Traffic Control") }
        static var vpnDashboard: String { String(localized: "nav.vpn_dashboard", defaultValue: "VPN Dashboard") }
        static var vpnRemoteAccess: String { String(localized: "nav.vpn_remote_access", defaultValue: "VPN & Remote Access") }
        static var vpnServer: String { String(localized: "nav.vpn_server", defaultValue: "VPN Server") }
        static var vulnerability: String { String(localized: "nav.vulnerability", defaultValue: "Vulnerability") }
        static var wdsBridge: String { String(localized: "nav.wds_bridge", defaultValue: "WDS Bridge") }
        static var webFiltering: String { String(localized: "nav.web_filtering", defaultValue: "Web Filtering") }
        static var wifi: String { String(localized: "nav.wifi", defaultValue: "Wi-Fi") }
    }
}
