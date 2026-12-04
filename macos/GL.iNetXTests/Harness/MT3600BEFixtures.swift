import Foundation

/// Authoritative GL-MT3600BE JSON fixtures derived from `spec_fixtures.md`,
/// exact Swift `CodingKeys` in `GL.iNetX/Core/Models/*.swift`,
/// all 13 live-router mismatches, and all 5 live-probe findings.
enum MT3600BEFixtures: Sendable {
    // MARK: - Helpers

    static func data(_ json: String) -> Data {
        Data(json.utf8)
    }

    static func jsonObject(_ json: String) -> [String: Any] {
        (try? JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any]) ?? [:]
    }

    static func jsonArray(_ json: String) -> [Any] {
        (try? JSONSerialization.jsonObject(with: Data(json.utf8)) as? [Any]) ?? []
    }

    static func rpcEnvelope(id: Int = 1, resultJSON: String) -> Data {
        Data(#"{"jsonrpc":"2.0","id":\#(id),"result":\#(resultJSON)}"#.utf8)
    }

    static func rpcErrorEnvelope(
        id: Int = 1,
        code: Int,
        message: String,
        wait: Int? = nil
    ) -> Data {
        var errObj: [String: Any] = ["code": code, "message": message]
        if let wait {
            errObj["data"] = ["wait": wait]
        }
        let payload: [String: Any] = ["jsonrpc": "2.0", "id": id, "error": errObj]
        return (try? JSONSerialization.data(withJSONObject: payload)) ?? Data()
    }

    // MARK: - Auth, Core & Navigation (Features #1-#4, Mismatches #11-#13, Live #14)

    static let challengeAlg5 = #"{"alg":5,"salt":"D5KGCQ3G3WYN.knW","nonce":"8ogjdewp2DUnixpw24UR8pRvBfF11Ahr","hash-method":"sha256"}"#

    static let loginSuccess = #"{"username":"root","sid":"0123456789abcdef0123456789abcdef"}"#

    /// Live Finding #14: Top-level `alive` and `logout` return `"result": null` on GL-MT3600BE.
    static let aliveNull = #"{"jsonrpc":"2.0","id":130,"result":null}"#
    static let logoutNull = #"{"jsonrpc":"2.0","id":131,"result":null}"#

    static let uiCheckInitialized = """
    {
      "firmware_category": "2c",
      "support_screen_init": false,
      "partner": "",
      "hostname": "GL-MT3600BE",
      "mesh": {"enable": false},
      "initialized": true,
      "vpn_wizard_done": false,
      "environment_support": false,
      "inited_internet": true,
      "model": "mt3600be",
      "mac": "94:83:C4:F4:CC:6A",
      "security_rule": 1,
      "time_info": {"api_extra": 15, "reboot": 60, "init": 3, "upgrade": 120},
      "firmware_version": "4.11.0"
    }
    """

    /// Mismatch #12: Authoritative `system.get_info` capability flags for MT3600BE (`country_code: "CN"`, `ksmbd: false`, `lcd_sched: false`).
    static let systemGetInfo = """
    {
      "model": "mt3600be",
      "firmware_version": "4.11.0",
      "firmware_type": "beta2",
      "firmware_date": "2026-11-13 18:17:08",
      "mac": "94:83:C4:F4:CC:6A",
      "sn": "003b0b3ec279a8b9",
      "ddns": "xk4cc6a",
      "cpu_num": 4,
      "country_code": "CN",
      "firmware_category": "2c",
      "hidden_features": [],
      "switchable_wan_ports": 2,
      "board_info": {
        "hostname": "GL-MT3600BE",
        "model": "GL.iNet GL-MT3600BE",
        "architecture": "ARMv8 Processor rev 4",
        "openwrt_version": "OpenWrt 25.12-SNAPSHOT r32295+925-c25265953b",
        "kernel_version": "6.12.94"
      },
      "hardware_feature": {
        "wan": "eth0",
        "lan": "eth1",
        "radio": "mt798711 mt798712",
        "wifi_type": "be",
        "usb": "1-1,2-1",
        "usb3": "2-1",
        "usb_power": "9V3A",
        "microsd": "",
        "build_in_modem": "",
        "simo": false,
        "fan": true,
        "noled": false,
        "novlan": false,
        "nowds": false,
        "hwnat": true,
        "screen": false,
        "lcd_sched": false,
        "mcu": false,
        "bluetooth": false,
        "gps": false,
        "rs485": false,
        "nand": false,
        "mesh_button": false,
        "modem_reset": false,
        "switch_button": "gpio-465",
        "reset_button": "gpio-466",
        "cellular_upgrade": false
      },
      "software_feature": {
        "vpn": true,
        "obfuscation": true,
        "adguard": true,
        "tor": true,
        "mlo": true,
        "ipv6": true,
        "vlan": true,
        "nas": true,
        "ksmbd": false,
        "secondwan": true,
        "dfs_support": true,
        "repeater_eap": true,
        "sms_forward": true,
        "bark": false,
        "ids_ips": false,
        "passthrough": false,
        "astrowarp_lite": false,
        "nomwan": false,
        "cellular_upgrade": false,
        "minimum_temperature": 70,
        "cellular_ref": "1.1"
      }
    }
    """

    /// Mismatch #11: Includes `lang_hide: ["zh-cn"]` on VPN/AdGuard/DDNS/Tor, plus unsupported `bark`/`goodpas`, plus installed SDK4 plugins.
    static let uiGetMenuList = """
    {
      "menus": [
        {"view": "cloud", "level": 2, "index": 39},
        {"view": "vpn", "level": 2, "index": 40},
        {"view": "network", "level": 2, "index": 48},
        {"view": "flowcontrol", "level": 2, "index": 49},
        {"view": "security", "level": 2, "index": 50},
        {"view": "applications", "level": 2, "index": 55},
        {"view": "system", "level": 2, "index": 70},
        {"view": "cellular-detail", "level": 0, "index": 1},
        {"view": "sms", "level": 0, "index": 2},
        {"view": "esim", "level": 0, "index": 3},
        {"view": "home", "level": 1, "index": 0},
        {"view": "internet", "level": 1, "index": 1},
        {"view": "multiwan", "parent": "network", "level": 1, "index": 2},
        {"view": "netmode", "parent": "network", "level": 1, "index": 3},
        {"view": "wireless", "level": 1, "index": 4},
        {"view": "mesh", "level": 1, "index": 5},
        {"view": "clients", "level": 1, "index": 6},
        {"view": "flow-statistics", "parent": "flowcontrol", "level": 1, "index": 7},
        {"view": "parental-control", "parent": "flowcontrol", "level": 1, "index": 8},
        {"view": "content-protection", "parent": "flowcontrol", "level": 1, "index": 9},
        {"view": "vpndashboard", "parent": "vpn", "level": 1, "index": 10, "lang_hide": ["zh-cn"]},
        {"view": "vpn-client", "parent": "vpn", "level": 1, "index": 11, "lang_hide": ["zh-cn"]},
        {"view": "ovpnserver", "parent": "vpn", "level": 1, "index": 12, "lang_hide": ["zh-cn"]},
        {"view": "wgserver", "parent": "vpn", "level": 1, "index": 13, "lang_hide": ["zh-cn"]},
        {"view": "torview", "parent": "vpn", "level": 1, "index": 14, "lang_hide": ["zh-cn"]},
        {"view": "adguardhome", "parent": "applications", "level": 1, "index": 15, "lang_hide": ["zh-cn"]},
        {"view": "tailscale", "parent": "applications", "level": 1, "index": 16},
        {"view": "zerotier", "parent": "applications", "level": 1, "index": 17},
        {"view": "nasview", "parent": "applications", "level": 1, "index": 18},
        {"view": "dynamicdns", "parent": "applications", "level": 1, "index": 19, "lang_hide": ["zh-cn"]},
        {"view": "account", "parent": "cloud", "level": 1, "index": 20},
        {"view": "plugins", "parent": "applications", "level": 1, "index": 21},
        {"view": "bark", "parent": "applications", "level": 1, "index": 22},
        {"view": "goodpas", "parent": "cloud", "level": 1, "index": 23},
        {"view": "momo", "parent": "applications", "level": 1, "index": 103, "title": "Momo"},
        {"view": "avahi-daemon", "parent": "applications", "level": 1, "index": 104, "title": {"zh-cn": "Avahi mDNS", "en": "Avahi mDNS"}},
        {"view": "udp-discovery-relay", "parent": "applications", "level": 1, "index": 105, "title": "UDP 发现中继"},
        {"view": "lan", "parent": "network", "level": 1, "index": 24},
        {"view": "dns", "parent": "network", "level": 1, "index": 25},
        {"view": "ports", "parent": "network", "level": 1, "index": 26},
        {"view": "firewallview", "parent": "security", "level": 1, "index": 27},
        {"view": "acl-view", "parent": "security", "level": 1, "index": 28},
        {"view": "upnp", "parent": "network", "level": 1, "index": 29},
        {"view": "ipv6", "parent": "network", "level": 1, "index": 30},
        {"view": "igmp", "parent": "network", "level": 1, "index": 31},
        {"view": "edgerouter", "parent": "network", "level": 1, "index": 32},
        {"view": "netnat", "parent": "network", "level": 1, "index": 33},
        {"view": "netadvanced", "parent": "network", "level": 1, "index": 34},
        {"view": "qos", "parent": "flowcontrol", "level": 1, "index": 35},
        {"view": "sqm", "parent": "flowcontrol", "level": 1, "index": 36},
        {"view": "network-quality", "parent": "network", "level": 1, "index": 37},
        {"view": "management-control", "parent": "security", "level": 1, "index": 38},
        {"view": "overview", "parent": "system", "level": 1, "index": 40},
        {"view": "upgrade", "parent": "system", "level": 1, "index": 41},
        {"view": "admin-password", "parent": "system", "level": 1, "index": 42},
        {"view": "timezone", "parent": "system", "level": 1, "index": 43},
        {"view": "timedtask", "parent": "system", "level": 1, "index": 44},
        {"view": "btnsettings", "parent": "system", "level": 1, "index": 45},
        {"view": "logview", "parent": "system", "level": 1, "index": 46},
        {"view": "secure-scan", "parent": "system", "level": 1, "index": 47},
        {"view": "reset", "parent": "system", "level": 1, "index": 48},
        {"view": "advanced", "parent": "system", "level": 1, "index": 49}
      ]
    }
    """

    static let systemGetStatus = """
    {
      "network": [
        {"interface": "wan", "online": true, "up": true},
        {"interface": "secondwan", "online": false, "up": false}
      ],
      "wifi": [
        {"name": "ra0", "band": "2G", "up": true},
        {"name": "rai0", "band": "5G", "up": true},
        {"name": "mld0", "band": "MLD", "config_name": "wlanmld5g", "up": true}
      ],
      "service": [
        {"name": "luci", "status": 0},
        {"name": "adguardhome", "status": 0}
      ],
      "vpnclient_status": [],
      "system": {
        "mode": 0,
        "lan_ip": "192.168.8.1",
        "guest_ip": "192.168.9.1",
        "lan_netmask": "255.255.255.0",
        "netnat_enabled": true,
        "prio_enabled": false,
        "qos_enabled": false,
        "sqm_enabled": false,
        "flow_statistics_enabled": false,
        "content_protection_enabled": false,
        "ipv6_enabled": true,
        "network_quality_enabled": false,
        "time_sync_status": true,
        "uptime": 13129.29,
        "timestamp": 1795668256,
        "tzoffset": "+0800",
        "cpu": {"temperature": 68},
        "load_average": [0.05, 0.08, 0.08],
        "memory_total": 506126336,
        "memory_free": 24784896,
        "memory_buff_cache": 96542720,
        "dpi_info": {"status": 0, "lib_version": "20260226_01", "lib_update_time": "2026-02-26 12:00:00"}
      }
    }
    """

    static let systemGetLoad = """
    {
      "load_average": [0.05, 0.08, 0.08],
      "memory_total": 506126336,
      "memory_free": 24764416,
      "memory_buff_cache": 96481280
    }
    """

    static let pingSVG = #"<svg xmlns="http://www.w3.org/2000/svg" width="1" height="1"></svg>"#

    // MARK: - Category 1: Internet (Features #5-#10, Mismatch #1)

    static let cableConfigDHCP = #"{"protocol":"dhcp"}"#
    static let cableConfigPPPoE = #"{"protocol":"pppoe","username":"pppoe_user","password":"pppoe_pass","vlanid":10,"mtu":1492,"ttl":64,"ttl_ipv6":64}"#
    static let cableConfigStatic = #"{"protocol":"static","ipv4":{"ip":"192.168.1.50","netmask":"255.255.255.0","gateway":"192.168.1.1","dns":["1.1.1.1","8.8.8.8"]},"mtu":1500,"ttl":64}"#

    static let cableStatus = """
    {
      "status": 1,
      "mode": 0,
      "protocol": "dhcp",
      "ipv4": {"ip": "192.168.1.2/24", "gateway": "192.168.1.1", "dns": ["192.168.1.1"]},
      "ipv6": [{"ip": "240e:3b0:100::2/64", "gateway": "fe80::1", "dns": ["fda6::1"]}],
      "secondwan": {"status": 3, "mode": 1},
      "usbwan": {"err_code": -4, "err_msg": "Unsupported features!"}
    }
    """

    static let cableProtoDetect = #"{"suggest_proto":"dhcp","internet":true}"#
    static let cableInitStatus = #"{"wan":true,"proto":"dhcp","internet":true,"lan":false}"#
    static let checkWANCable = #"{"cable_enabled":true,"cable_inserted":true,"macclone_enabled":false}"#

    static let repeaterConfig = #"{"auto":true,"dfs_support":true,"smart_reconnect":true,"macaddr":"92:83:c4:f4:cc:6d","lock_band":""}"#
    static let repeaterStatusDisconnected = #"{"state":0,"running":false}"#
    static let repeaterStatusConnected = #"{"state":2,"running":true,"ssid":"UpstreamWiFi","bssid":"AA:BB:CC:11:22:33","channel":36,"band":"5g","signal":-52,"ipv4":{"ip":"192.168.10.20","gateway":"192.168.10.1","dns":["192.168.10.1"]}}"#
    static let repeaterScan = """
    {
      "res": [
        {"ssid": "UpstreamWiFi", "bssid": "AA:BB:CC:11:22:33", "channel": 36, "band": "5g", "signal": -52, "dfs": false, "saved": false, "mlo_support": false, "device": "MT7993_1_2", "encryption": "psk2"},
        {"ssid": "OfficeEAP", "bssid": "AA:BB:CC:11:22:44", "channel": 149, "band": "5g", "signal": -65, "dfs": false, "saved": false, "mlo_support": false, "device": "MT7993_1_2", "encryption": "wpa2"},
        {"ssid": "CafeOpen", "bssid": "AA:BB:CC:11:22:55", "channel": 6, "band": "2g", "signal": -70, "dfs": false, "saved": false, "mlo_support": false, "device": "MT7993_1_1", "encryption": "none"}
      ]
    }
    """
    static let repeaterSavedAPList = #"{"res":[]}"#
    static let repeaterChannelPrompt = #"{"chan_prompt_en":true,"popup_prompt_en":true}"#

    /// Mismatch #1: `tethering.get_config` returns `[]` when unconfigured.
    static let tetheringConfigUnconfigured = #"[]"#
    static let tetheringConfigPopulated = #"{"device":"usb0","ttl":64,"ttl_ipv6":64,"mtu":1500}"#
    static let tetheringStatusDisconnected = #"{"status":0,"devices":[]}"#
    static let tetheringStatusConnected = """
    {
      "status": 1,
      "devices": [{"device": "usb0", "use": true, "type": 1}],
      "ipv4": {"ip": "172.20.10.2", "gateway": "172.20.10.1", "dns": ["172.20.10.1"]},
      "ipv6": [{"ip": "fe80::1234", "gateway": "fe80::1", "dns": ["fe80::1"]}]
    }
    """

    static let modemModemsInfoEmpty = #"[]"#
    static let modemModemsInfoAttached = """
    [
      {
        "bus": "1-1",
        "type": 1,
        "vendor": "Quectel",
        "name": "RM520N-GL",
        "version": "RM520NGLAAR01A08M4G",
        "status": 1,
        "current_sim_slot": 1,
        "dial_enable": true,
        "simcard": [
          {
            "slot": 1,
            "type": 0,
            "status": 1,
            "iccid": "89860012345678901234",
            "carrier": "China Mobile",
            "phone_number": "13800138000",
            "apn": "cmnet",
            "dial_status": 1,
            "technology": 5,
            "pin_counter": 3
          }
        ]
      }
    ]
    """
    static let modemProfileListEmpty = #"{"active_slots":[],"custom_profiles":[]}"#
    static let modemProfileListActive = #"{"active_slots":[{"protocol":"qmi","apn":"cmnet","ttl":64,"hl":64,"mtu":1500,"ip_type":1,"auth":"none","roaming":false,"device":"wwan0","service":"5g"}],"custom_profiles":[{"id":1,"name":"CMNET","apn":"cmnet","protocol":"qmi","ip_type":1,"roaming":false,"ttl":64,"mtu":1500}]}"#
    static let modemSimConfig = #"{"protocol":"qmi","apn":"cmnet","ttl":64,"hl":64,"mtu":1500,"ip_type":1,"auth":"none","username":"","password":"","dial_number":"*99#","roaming":false,"rrc_seg":false,"device":"wwan0","service":"5g"}"#
    static let modemTrafficConfig = #"{"stats":{"traffic_total":1048576,"start_time":1795600000},"limit":{"enabled":false,"threshold":10240,"unit":"MB"}}"#
    static let modemSlotFailoverConfig = #"{"enabled":false,"main_slot":1,"backup_slot":2}"#
    static let modemATCommandResponse = #"{"response":"+CSQ: 24,99\r\nOK"}"#

    static let kmwanConfig = """
    {
      "mode": 0,
      "interfaces": [
        {"interface": "wan", "metric": 10, "weight": 1, "enable_check": true, "track_proto": 2, "track_mode": 1, "track_method": 0, "track_ipv4": ["223.5.5.5", "119.29.29.29"], "track_ipv6": ["2400:3200::1"], "enable_ssl": false},
        {"interface": "secondwan", "metric": 15, "weight": 1, "enable_check": true, "track_proto": 2, "track_mode": 1, "track_method": 0, "track_ipv4": ["223.5.5.5", "119.29.29.29"], "track_ipv6": ["2400:3200::1"], "enable_ssl": false},
        {"interface": "wwan", "metric": 20, "weight": 1, "enable_check": true, "track_proto": 2, "track_mode": 1, "track_method": 0, "track_ipv4": ["223.5.5.5", "119.29.29.29"], "track_ipv6": ["2400:3200::1"], "enable_ssl": false}
      ]
    }
    """
    static let kmwanStatus = #"{"interfaces":[{"interface":"wan","status_v4":0,"status_v6":0},{"interface":"secondwan","status_v4":2,"status_v6":2},{"interface":"wwan","status_v4":1,"status_v6":1}]}"#
    static let kmwanSensitivity = #"{"sensitivity":{"level":"medium","val":3}}"#

    static let netmodeRouter = #"{"mode":"router"}"#
    static let netmodeSetAPResponse = #"{"lanip":"192.168.1.2"}"#

    // MARK: - Category 2: Wireless (Features #11-#13, Mismatches #4-#5)

    /// Mismatch #4: `"bandmode": []` instead of object `{...}`.
    static let wifiConfigBandmodeEmpty = """
    {
      "res": [
        {
          "band": "2G",
          "device": "MT7993_1_1",
          "txpower": "Max",
          "hwmode": "11b/g/n/ax/be",
          "hwmodes": ["11ax/be", "11b/g/n/ax/be"],
          "htmode": "auto",
          "htmodes": {"auto": true, "11ax/be": 40},
          "channel": 0,
          "channels": [{"channel": 0, "dfs": false, "psc": false}, {"channel": 1, "dfs": false, "psc": false}, {"channel": 6, "dfs": false, "psc": false}, {"channel": 11, "dfs": false, "psc": false}],
          "encryptions": ["none", "psk2", "psk-mixed", "sae", "sae-mixed"],
          "ifaces": [
            {"name": "ra0", "init": true, "enabled": true, "guest": false, "iot": false, "ssid": "GL-MT3600BE-c6a", "encryption": "sae-mixed", "key": "testpass1234", "hidden": false, "random_bssid": true, "bssid": "7E:26:82:41:3C:09"},
            {"name": "guest2g", "init": true, "enabled": false, "guest": true, "iot": false, "ssid": "GL-MT3600BE-Guest", "encryption": "psk2", "key": "guestpass123", "hidden": false, "random_bssid": true, "bssid": "7E:26:82:41:3C:0A"},
            {"name": "iot2g", "init": true, "enabled": false, "guest": false, "iot": true, "ssid": "GL-MT3600BE-IoT", "encryption": "psk2", "key": "iotpass1234", "hidden": false, "random_bssid": true, "bssid": "7E:26:82:41:3C:0B"}
          ]
        },
        {
          "band": "5G",
          "device": "MT7993_1_2",
          "txpower": "Max",
          "hwmode": "11a/n/ac/ax/be",
          "hwmodes": ["11ax/be", "11a/n/ac/ax/be"],
          "htmode": "160",
          "htmodes": {"auto": true, "11ax/be": 160},
          "channel": 44,
          "channels": [{"channel": 0, "dfs": false, "psc": false}, {"channel": 36, "dfs": false, "psc": false}, {"channel": 44, "dfs": false, "psc": false}, {"channel": 52, "dfs": true, "psc": false}, {"channel": 149, "dfs": false, "psc": false}],
          "encryptions": ["none", "psk2", "psk-mixed", "sae", "sae-mixed"],
          "ifaces": [
            {"name": "rai0", "init": true, "enabled": true, "guest": false, "iot": false, "ssid": "GL-MT3600BE-c6a-5G", "encryption": "sae-mixed", "key": "testpass1234", "hidden": false, "random_bssid": true, "bssid": "7E:26:82:41:3C:19"},
            {"name": "guest5g", "init": true, "enabled": false, "guest": true, "iot": false, "ssid": "GL-MT3600BE-Guest-5G", "encryption": "psk2", "key": "guestpass123", "hidden": false, "random_bssid": true, "bssid": "7E:26:82:41:3C:1A"},
            {"name": "iot5g", "init": true, "enabled": false, "guest": false, "iot": true, "ssid": "GL-MT3600BE-IoT-5G", "encryption": "psk2", "key": "iotpass1234", "hidden": false, "random_bssid": true, "bssid": "7E:26:82:41:3C:1B"}
          ]
        }
      ],
      "wireless_country": "CN",
      "dfs_support": true,
      "bandmode": []
    }
    """

    static let wifiConfigBandmodeObject = """
    {
      "res": [],
      "wireless_country": "CN",
      "dfs_support": true,
      "bandmode": {"useband": "5g", "usemode": "auto"}
    }
    """

    /// Mismatch #5: `wifi.get_status` includes bogus `s1g` (`halow0`) entry on MT3600BE.
    static let wifiStatusWithHalowS1G = """
    {
      "res": [
        {"state": "ready", "band": "5g", "name": "MT7993_1_2", "channel": 44},
        {"state": "ready", "band": "2g", "name": "MT7993_1_1", "channel": 8},
        {"state": "ready", "band": "s1g", "name": "halow0"}
      ]
    }
    """

    static let wifiStatusWith6GAndS1G = """
    {
      "res": [
        {"state": "ready", "band": "5g", "name": "MT7993_1_2", "channel": 44},
        {"state": "ready", "band": "2g", "name": "MT7993_1_1", "channel": 8},
        {"state": "ready", "band": "6g", "name": "MT7993_1_3", "channel": 37},
        {"state": "ready", "band": "s1g", "name": "halow0"}
      ]
    }
    """

    static let wifiMLOConfig = """
    {
      "res": {
        "mlo_bandsupport": ["2g", "5g"],
        "random_bssid": true,
        "encryptions": ["none", "psk2", "psk-mixed", "sae", "sae-mixed"],
        "ifaces": [
          {
            "name": "mld0",
            "init": true,
            "mlo_enable": true,
            "mlo_band": ["2g", "5g"],
            "ssid": "Nekilc-MLO",
            "encryption": "sae-mixed",
            "key": "testpass1234",
            "hidden": false,
            "random_bssid": true,
            "guest": false
          }
        ]
      }
    }
    """

    static let wifiMLOConfigEmpty = #"{"res":{"mlo_bandsupport":[],"ifaces":[]}}"#
    static let wifiEnvironmentConfig = #"{"use_environment":0}"#
    static let lpmStatus = #"{"wifi_sleep":0}"#

    static let meshConfigDisabled = #"{"enabled":false,"mode":"controller"}"#
    static let meshConfigEnabled = #"{"enabled":true,"mode":"controller"}"#
    static let meshConnectionStatusDisabledErr = #"{"err_code":20026001,"err_msg":"common error"}"#
    static let meshConnectionStatusEnabled = #"{"initialized":true,"pairing_status":"idle","aw":true,"cntr_mac":"94:83:C4:F4:CC:6A","aw_enabled":true}"#
    static let meshTopologyDisabledErr = #"{"err_code":20026012,"err_msg":"failed to get mesh topology"}"#
    static let meshTopologyEnabled = """
    {
      "mac": "94:83:C4:F4:CC:6A",
      "node_name": "MainRouter",
      "model": "mt3600be",
      "ip": "192.168.8.1",
      "online": true,
      "level": 0,
      "properties": {"led": {"enabled": true}},
      "clients": [{"mac": "C2:29:68:50:6D:14"}],
      "son_nodes": [
        {
          "mac": "94:83:C4:AA:BB:CC",
          "node_name": "Bedroom",
          "model": "mt3600be",
          "ip": "192.168.8.120",
          "online": true,
          "connection": "wifi",
          "signal": -48,
          "level": 1,
          "properties": {"led": {"enabled": true}},
          "clients": [],
          "son_nodes": []
        }
      ]
    }
    """
    static let meshLANStatus = #"{"ip":"192.168.8.1","mask":24,"dns":["192.168.8.1"],"gateway":"192.168.8.1"}"#
    static let meshOnboardScanSuccess = #"{"status":"succ","nodes":[{"mac":"94:83:C4:AA:BB:CC","signal":-45,"name":"Agent-CC","model":"mt3600be"}]}"#
    static let meshOnboardScanEmpty = #"{"status":"succ","nodes":[]}"#
    static let meshFirmwareVersions = #"{"versions":[{"mac":"94:83:C4:F4:CC:6A","current_version":"4.11.0","new_version":"4.11.0"}]}"#

    // MARK: - Category 3: Clients (Features #14-#16, Mismatches #6-#7, #10, Live #15)

    /// Mismatch #6: `total_tx`/`total_rx` as JSON Strings, `iface: "mld"`, plus offline cable client with empty `ip: ""`.
    static let clientsListMLOStringTraffic = """
    {
      "clients": [
        {
          "limit_tx": 0,
          "ip": "192.168.8.104",
          "online_time": 1795009800,
          "limit_rx": 0,
          "total_tx_init": 125379712,
          "total_tx": "130789795",
          "type": 9,
          "class": "phone",
          "last_update_rate": 1795655012,
          "mac": "C2:29:68:50:6D:14",
          "ipv6": ["fe80::1"],
          "remote": false,
          "iface": "mld",
          "tx": 934,
          "online": true,
          "name": "iPhone",
          "alias": "",
          "blocked": false,
          "total_rx_init": 123064235,
          "rx": 5320,
          "total_rx": "143653574"
        },
        {
          "limit_tx": 0,
          "ip": "",
          "total_rx": "2321962",
          "limit_rx": 0,
          "total_tx_init": 4391506,
          "total_tx": "4391506",
          "mac": "A0:CE:C8:ED:35:69",
          "ipv6": [],
          "last_update_rate": 1795655012,
          "remote": false,
          "iface": "cable",
          "tx": 0,
          "online": false,
          "name": "NekilcMBP",
          "alias": "",
          "blocked": false,
          "total_rx_init": 2321962,
          "type": 2,
          "class": "laptop",
          "online_time": 1795008639,
          "rx": 0
        }
      ]
    }
    """

    static let clientsListNumericTraffic = """
    {
      "clients": [
        {
          "limit_tx": 0,
          "ip": "192.168.8.104",
          "online_time": 1795009800,
          "limit_rx": 0,
          "total_tx": 130789795,
          "type": 9,
          "mac": "C2:29:68:50:6D:14",
          "ipv6": [],
          "remote": false,
          "iface": "mld",
          "tx": 934,
          "online": true,
          "name": "iPhone",
          "blocked": false,
          "rx": 5320,
          "total_rx": 143653574
        }
      ]
    }
    """

    static let clientsListEmpty = #"{"clients":[]}"#
    static let clientsStatus = #"{"cable_total":0,"wireless_total":1,"usbeth_total":0,"auto_remove_offline":false}"#

    /// Mismatch #7: Omits `black_mac` and `white_mac` when empty.
    static let blackWhiteListOmittedArrays = #"{"mode":"black"}"#
    static let blackWhiteListPopulated = #"{"mode":"black","black_mac":["AA:BB:CC:DD:EE:FF"],"white_mac":[]}"#

    /// Mismatch #10: Direct array.
    static let vpnUsingStatusDirectArray = #"[{"mac":"C2:29:68:50:6D:14","status":0}]"#
    static let vpnUsingStatusEmptyArray = #"[]"#

    static let flowStatsRuleDisabled = #"{"enable":false,"type":"app","time":"day"}"#
    static let flowStatsRuleEnabled = #"{"enable":true,"type":"app","time":"day"}"#

    /// Live Finding #15: Returns `[]` when disabled, object when enabled.
    static let flowStatsTopAppsEmpty = #"[]"#
    static let flowStatsTopAppsPopulated = """
    {
      "max_bytes": 1048576,
      "top_apps": [
        {
          "application_id": 1,
          "application_name": "youtube",
          "label": "YouTube",
          "total": 500000,
          "download": 450000,
          "upload": 50000,
          "time_series": [{"start_time": 1795664656, "end_time": 1795668256, "total": 500000, "download": 450000, "upload": 50000}],
          "mac_addresses": ["C2:29:68:50:6D:14"]
        }
      ],
      "others": {"download": 1000, "upload": 500, "total": 1500}
    }
    """
    static let flowStatsListPopulated = """
    {
      "applications": [
        {
          "application_id": 1,
          "application_name": "youtube",
          "label": "YouTube",
          "icon": "youtube",
          "download": 450000,
          "upload": 50000,
          "total": 500000,
          "last_client": "iPhone",
          "total_client": 1
        }
      ]
    }
    """
    static let flowStatsAppDetail = """
    {
      "application_id": 1,
      "application_name": "youtube",
      "label": "YouTube",
      "desc": "Video streaming",
      "application_block": false,
      "max_bytes": 1048576,
      "total_download": 450000,
      "total_upload": 50000,
      "time_series": [{"start_time": 1795664656, "end_time": 1795668256, "total": 500000, "download": 450000, "upload": 50000}],
      "mac_addresses": ["C2:29:68:50:6D:14"],
      "clients": [{"mac": "C2:29:68:50:6D:14", "name": "iPhone", "download": 450000, "upload": 50000, "total": 500000}]
    }
    """

    static let dpiStats = #"{"qos":0,"content_protection_all":0,"traffic_day":0,"content_protection_day":0}"#
    /// Mismatch #10: Direct array.
    static let dpiAppsDirectArray = #"[{"category_name":"Video","apps":[{"name":"youtube","label":"YouTube","icon":"youtube"},{"name":"tiktok","label":"TikTok","icon":"tiktok"}]}]"#
    static let dpiContentProtection = #"{"enable":false,"category_list":["gambling","adult","malware"],"app_list":[],"domain_list":[]}"#
    static let dpiEnableServiceSuccess = #"{"status":0}"#
    static let dpiEnableServiceErrorMinus3 = #"{"status":-3}"#

    static let parentalControlConfigEmpty = #"{"enable":false,"groups":[],"init":true}"#
    static let parentalControlConfigPopulated = """
    {
      "enable": true,
      "init": true,
      "groups": [
        {
          "id": "1",
          "name": "Kids",
          "enabled": true,
          "macs": ["C2:29:68:50:6D:14"],
          "apps": ["tiktok"],
          "blacklist": ["example.com"],
          "category": ["adult"],
          "schedules_enabled": true,
          "schedules_days": "everyday",
          "schedules": [{"week": 0, "enabled": true, "begin": "22:00", "end": "07:00"}]
        }
      ]
    }
    """
    /// Mismatch #10: Direct array.
    static let parentalControlAppListDirectArray = dpiAppsDirectArray

    // MARK: - Category 4: VPN (Features #17-#21, Mismatch #2)

    static let vpnDashboardTunnels = """
    {
      "max_tunnels": 5,
      "global_enabled": false,
      "tunnels": [],
      "default_tunnels": [
        {
          "id": "cfg02548a",
          "tunnel_id": 100,
          "name": "last sort default policy",
          "enabled": true,
          "killswitch": false,
          "from": {"type": "default"},
          "to": {"manual": true, "type": "default", "domain_list": "", "domain_list_len": 0},
          "via": {"via": "novpn"}
        }
      ]
    }
    """

    static let vpnDashboardAllConfigs = #"{"configs":{"wireguard":[],"openvpn":[]}}"#
    static let vpnDashboardConnectionMethods = #"{"connection_vlan_infos":{},"connection_methods":["lan","wan","guest","iot"]}"#
    static let vpnDashboardCheckDomain = #"{"success":10,"failed":0,"invalid_lines":[]}"#

    static let wgClientGroups = #"{"groups":[{"group_id":10009,"group_name":"FromApp","group_type":3,"peer_count":0,"auth_type":1,"procedure":0,"show":false,"username":"","password":""}]}"#
    static let wgClientConfigListEmpty = #"{"auth_type":1,"public_key":"","peers":[]}"#
    static let wgClientGenKey = #"{"private_key":"cGFzc3dvcmRwYXNzd29yZHBhc3N3b3JkcGFzc3dvcmQ=","public_key":"cHVibGlja2V5cHVibGlja2V5cHVibGlja2V5cHVibGk="}"#
    static let wgClientMaxClient = #"{"max_client":10}"#
    static let wgClientCheckConfigPassed = #"{"passed":["wg0.conf"],"unpassed":[],"conflict":false,"unzip_err_code":0}"#
    static let wgClientRecommendConfig = #"{"servers":[]}"#

    static let ovpnClientGroups = #"{"groups":[{"group_id":42443,"group_name":"FromApp","group_type":3,"client_count":0,"auth_type":1,"work_mode":"modern","askpass_exist":false}]}"#
    static let ovpnClientConfigListEmpty = #"{"clients":[]}"#
    static let ovpnClientCheckConfigPassed = #"{"passed":["client.ovpn"],"unpassed":[],"needinfo":[],"needauth":[],"rootcert":false,"conflict":false,"unzip_err_code":0}"#
    static let ovpnClientCheckConfigNeedAuth = #"{"passed":[],"unpassed":[],"needinfo":["ca"],"needauth":["user","pass"],"rootcert":true,"conflict":false,"unzip_err_code":0}"#

    static let wgServerConfig = #"{"initialization":false,"port":51820,"address_v4":"10.1.0.1/24","address_v6":"fd00:c0f0:d4cb:8487::1/64","obfuscation":0,"private_key":"","public_key":"","local_access":false}"#
    static let wgServerStatusStopped = #"{"peers":[],"server":{"rx_bytes":0,"tx_bytes":0,"tunnel_ip":"","status":0,"log":"","initialization":false},"conflict_list":[]}"#
    static let wgServerStatusRunning = #"{"peers":[],"server":{"rx_bytes":1024,"tx_bytes":2048,"tunnel_ip":"10.1.0.1/24","status":1,"log":"interface: wgserver","initialization":true},"conflict_list":[]}"#
    static let wgServerPeerListEmpty = #"{"peers":[]}"#
    static let wgServerGeneratedPeerConfig = #"{"address":"10.1.0.2/32","allowed_ips":"0.0.0.0/0,::/0","dns":"10.1.0.1","end_point":"203.0.113.10","listen_port":51820,"persistent_keepalive":25,"private_key":"cGFzc3dvcmRwYXNzd29yZHBhc3N3b3JkcGFzc3dvcmQ=","public_key":"cHVibGlja2V5cHVibGlja2V5cHVibGlja2V5cHVibGk=","mtu":1420,"presharedkey":""}"#
    static let wgServerSetting = #"{"mtu":1420,"client_to_client":false,"masq":true,"local_access":false}"#
    static let wgServerRouteListEmpty = #"{"ipv4_route_rules":[],"ipv6_route_rules":[]}"#
    static let vpnAvailableAddressList = #"{"domain":"xk4cc6a.glddns.com","pub_ip":["203.0.113.10"],"wan_ip":[{"interface":"wan","ip":"192.168.1.2"}]}"#
    static let srvConnCheckReachable = #"{"reachable":true,"result":"ok","status":0,"port_open":true}"#

    static let ovpnServerConfig = #"{"initialization":false,"mode":"tun","proto":"udp","port":1194,"cipher":"AES-256-GCM","auth":"SHA256","subnetv4":"10.8.0.0","mask":"255.255.255.0","subnetv6":"fd00:d028:d2f6:9ed3::0/64","tap_address":"10.8.0.1","tap_mask":"255.255.255.0","start":"10.8.0.2","end":"10.8.0.100","client_auth":1,"access_scope":1,"lzo":false,"hmac":false,"client_to_client":false,"local_access":false,"verb":"3","dh":"-----BEGIN DH PARAMETERS-----\nMIIBCAKCAQEAtest\n-----END DH PARAMETERS-----"}"#
    static let ovpnServerStatusStopped = #"{"rx_bytes":0,"tx_bytes":0,"tunnel_ip":"","status":0,"log":"","initialization":false,"conflict_list":[]}"#
    static let ovpnServerUserListEmpty = #"{"user_list":[]}"#
    static let ovpnServerSetting = #"{"mtu":1500,"local_access":false,"masq":true}"#
    static let ovpnServerClientOVPNData = Data("client\ndev tun\nproto udp\nremote 203.0.113.10 1194\n".utf8)

    static let torConfig = #"{"enable":false,"countries":[],"manual":false}"#
    /// Mismatch #2: `tor.get_status` returns `[]` when stopped.
    static let torStatusStopped = #"[]"#
    static let torStatusState1 = #"{"status":1,"log":"Bootstrapped 100%"}"#
    static let torStatusState2 = #"{"status":2,"log":"Bootstrapped 75%"}"#

    // MARK: - Category 5: Applications (Features #22-#27, Mismatches #2, #3, #8, #9, Live #16, #17)

    static let adguardConfigDisabled = #"{"enabled":false,"dns":["8.8.8.8","9.9.9.9"],"dns_enabled":false,"override_vpn":true}"#
    static let adguardConfigEnabled = #"{"enabled":true,"dns":["8.8.8.8","9.9.9.9"],"dns_enabled":true,"override_vpn":true}"#
    static let adguardStatsInfo = #"{"interval":1}"#
    static let adguardStats = #"{"time_units":"hours","num_dns_queries":1240,"num_blocked_filtering":185,"num_replaced_safebrowsing":0,"num_replaced_safesearch":0,"num_replaced_parental":0,"avg_processing_time":0.012,"top_queried_domains":[{"apple.com":42}],"top_clients":[{"192.168.8.104":610}],"top_blocked_domains":[{"doubleclick.net":33}],"dns_queries":[10,20],"blocked_filtering":[2,5],"replaced_safebrowsing":[0,0],"replaced_parental":[0,0]}"#
    /// Live Finding #17: `/control/stats*` returns HTTP 502 Bad Gateway when AdGuard Home is disabled.
    static let adguardStatsHTTP502Body = "<html><head><title>502 Bad Gateway</title></head><body>502 Bad Gateway</body></html>"

    static let tailscaleConfigDisabled = #"{"enabled":false,"wan_enabled":false,"lan_enabled":false,"run_exit_node":false,"masq":false,"lan_ip":"192.168.8.0/24"}"#
    /// Mismatch #3: `tailscale.get_status` omits `status` key when disabled.
    static let tailscaleStatusDisabled = #"{"dns":["192.168.1.1"]}"#
    static let tailscaleStatusNeedsAuth = #"{"status":1,"dns":["192.168.1.1"]}"#
    static let tailscaleStatusConnected = #"{"status":3,"login_name":"user@example.com","address_v4":"100.64.0.12","dns":["100.100.100.100"]}"#
    static let tailscaleStatusLoggedOut = #"{"status":4,"dns":[]}"#
    static let tailscaleAuthURL = #"{"auth_url":"https://login.tailscale.com/a/xxxxxx"}"#
    static let tailscaleExitNodes = #"{"exit_node_list":[{"ip":"100.64.0.2","location":"US","provider":"mullvad"}]}"#

    static let zerotierConfigDisabled = #"{"enabled":false,"wan_enabled":false,"lan_enabled":false}"#
    static let zerotierConfigPopulated = #"{"enabled":true,"id":"8056c2e21c000001","lan_enabled":true,"wan_enabled":false}"#
    /// Mismatch #2: `zerotier.get_status` returns `[]` when stopped.
    static let zerotierStatusStopped = #"[]"#
    static let zerotierStatusConnected = #"{"status":0,"zerotier_ip":"10.147.20.5","lan_ip":"192.168.8.1","wan_ip":"192.168.1.2"}"#

    /// Mismatch #8: `nas-web` stopped error `code: 1` + exact `NASDiskPartition` & `NASShareItem` `CodingKeys`.
    static let nasWebStatusStopped = #"{"enable":0}"#
    static let nasWebStatusRunning = #"{"enable":1}"#
    static let nasWebStoppedError = #"{"jsonrpc":"2.0","id":100,"error":{"code":1,"message":"Unknown"}}"#
    static let nasWebDiskListEmpty = #"{"disk":[],"disk_number":0}"#
    static let nasWebDiskListMounted = """
    {
      "disk": [
        {
          "sd_card": false,
          "part": [
            {
              "uid": "uid-sda1",
              "dev_name": "sda",
              "disk_name": "sda1",
              "label": "USB_DATA",
              "fs_type": "ext4",
              "free_size": 32000,
              "total_len": 64000,
              "mount_path": "/mnt/sda1",
              "dir": "/mnt/sda1"
            }
          ]
        }
      ],
      "disk_number": 1
    }
    """
    static let nasWebProtoConfig = """
    {
      "res": [
        {"name": "samba", "share_type": 1, "enable": 1, "port": 445, "wan_access": 0, "ssl_enable": 0, "anonymous": 1},
        {"name": "webdav", "share_type": 1, "enable": 0, "port": 8081, "wan_access": 0, "ssl_enable": 0, "anonymous": 0},
        {"name": "dlna", "share_type": 0, "enable": 0, "media_dir": "/mnt/sda1"}
      ]
    }
    """
    static let nasWebUserList = #"{"list":[{"name":"nasuser","password":"***"}]}"#
    static let nasWebFileListRoot = #"{"files":[{"n":"sda1","have_dir":true}]}"#
    static let nasWebFileListSDA1 = #"{"files":[{"n":"Public","have_dir":true},{"n":"Media","have_dir":false}]}"#
    static let nasWebShareList = """
    {
      "share": [
        {
          "share_id": "1",
          "n": "/mnt/sda1/Public",
          "file_ok": 1,
          "protos": [
            {"name": "samba", "share_name": "Public", "public": 1, "public_readonly": 0, "enable": 1, "users": []}
          ]
        }
      ]
    }
    """

    /// Mismatch #9: `ddns.*` vs `dynamicdns.*` (`-32601`).
    static let ddnsConfig = #"{"device_id":"xk4cc6a","enable_ddns":false}"#
    static let ddnsStatusDisabled = #"{"status":2,"ips":[{"interface":"wan","ip":["192.168.1.2"]}]}"#
    static let ddnsStatusActive = #"{"ddns":"xk4cc6a.glddns.com","ddnsv6":"xk4cc6a.glddns.com","status":0,"ips":[{"interface":"wan","ip":["192.168.1.2"]}]}"#

    static let cloudConfig = #"{"cloud_enable":false,"cloud_url":"https://www.goodcloud.xyz","aw_url":"","aw_api_url":"","token_invalid":false,"token_status":0,"bindtype":"none","rtty_web":false,"rtty_ssh":false}"#
    static let cloudBindURL = #"{"url":"https://www.goodcloud.xyz/#/bind?sn=003b0b3ec279a8b9","rebind":false}"#
    static let cloudSystemLog = #"{"log":"2026-12-02T00:00:00Z gl-cloud[101]: connected"}"#

    static let pluginsRepoStatus = #"{"status":2,"count_all":1,"count_installed":0,"count_not_installed":1,"count_reserve":0,"count_updatable":0,"time_last_update":0,"time_current":1795668267}"#
    static let pluginsConfig = #"{"source":[{"name":"dist_1","url":"https://fw.gl-inet.cn/releases/v25.12/packages-4.11/aarch64_cortex-a53/packages.adb","system":true}]}"#
    /// Live Finding #16: `plugins.get_list` requires `status: 0|1|2|3|4`; `""` returns `-32602`.
    static let pluginsListStatus4 = #"{"packages":[{"name":"luci-app-upnp","version":"1.0","new_version":"1.0","size":"42 KB","status":0,"uninstallable":true}],"count_search":1}"#
    static let pluginsPackageInfo = #"{"info":"LuCI support for UPnP"}"#
    static let pluginsActionSuccess = #"{"info":"ok","err_code":0,"err_msg":""}"#

    static let momoStatus = #"{"enabled":true,"running":true,"clash_api":true,"ui_version":"2026.10.14~b480145-r1"}"#
    static let momoConfig = """
    {
      "schema": {"sections": [], "rules": {}},
      "settings": {"general": {"enabled": true, "mode": "rule"}},
      "rules": {},
      "profiles": [{"value": "file:default.yaml", "label": "default.yaml"}],
      "subscriptions": [],
      "version": {"core": "1.11.0", "app": "1.0.0", "ui": "2026.10.14"}
    }
    """
    static let momoHints = #"{"interfaces":["wan","lan"]}"#
    static let momoDashboard = #"{"host":"192.168.8.1","port":9090,"secret":""}"#
    static let momoProxies = #"{"enabled":true,"groups":["Proxy"],"proxies":{"Proxy":{"type":"Selector","name":"Proxy","all":["DIRECT"],"now":"DIRECT"}},"mode":"rule","modes":["rule","global","direct"]}"#
    static let momoTestProxy = #"{"delay":38}"#
    static let momoTextOK = #"{"text":"momo log line 1\nmomo log line 2"}"#

    static let avahiStatus = #"{"installed":true,"running":true,"enabled":true,"version":"0.9_rc4-r1","ui_version":"0.9_rc5~8277335-r1","umdns":{"enabled":false,"running":true,"installed":true}}"#
    static let avahiConfig = #"{"schema":[],"settings":{"server":{"enable-dbus":"yes"}},"revision":"rev1","interfaces":["br-lan"]}"#

    static let udpRelayStatus = #"{"enabled":true,"running":true,"version":"0.1.0","metrics_available":true,"metrics":{"pid":1234,"uptime_seconds":13085,"rss_bytes":1048576,"active_rules":1,"received":10,"forwarded":10,"dropped":0,"loop_filtered":0,"interfaces":["br-lan"],"recent_errors":[]}}"#
    static let udpRelayConfig = #"{"interfaces":["wan","lan"],"revision":"rev1","settings":{"enabled":true,"log_level":"info","loop_protection":true,"max_packet_size":1400,"rules":[{"id":"localsend","name":"LocalSend","enabled":true,"protocol":"udp","direction":"bidirectional","port":53317,"multicast":"224.0.0.167","network":["wan","lan"],"input":[],"output":[],"log_level":"info"}]}}"#

    // MARK: - Category 6: Network (Features #28-#34, Mismatch #10)

    static let vlanSubnets = """
    {
      "subnets": [
        {"display_name": "main", "name": "main", "network": "192.168.8.0", "ip": "192.168.8.1", "netmask": "255.255.255.0", "gateway": "", "vlan_id": 1, "enabled": true, "wan_access_mode": 0, "dhcp_enable": true, "dhcp_start_ip": "192.168.8.100", "dhcp_end_ip": "192.168.8.249", "leasetime": "12h", "isolate": false, "dns": [], "lpr": []},
        {"display_name": "guest", "name": "guest", "network": "192.168.9.0", "ip": "192.168.9.1", "netmask": "255.255.255.0", "gateway": "", "vlan_id": 9, "enabled": false, "wan_access_mode": 0, "dhcp_enable": true, "dhcp_start_ip": "192.168.9.100", "dhcp_end_ip": "192.168.9.249", "leasetime": "12h", "isolate": true, "dns": [], "lpr": []},
        {"display_name": "iot", "name": "iot", "network": "192.168.10.0", "ip": "192.168.10.1", "netmask": "255.255.255.0", "gateway": "", "vlan_id": 10, "enabled": false, "wan_access_mode": 0, "dhcp_enable": true, "dhcp_start_ip": "192.168.10.100", "dhcp_end_ip": "192.168.10.249", "leasetime": "12h", "isolate": false, "dns": [], "lpr": []}
      ],
      "bindable_ports": [{"name": "secondwan", "silk": "LAN"}],
      "vlan_port_bindings": [{"vlan_id": 1, "bind_ports": ["secondwan"]}]
    }
    """
    static let recommendedIP = #"{"ip":"192.168.11.1"}"#
    static let vlanWANInfo = #"{"wan_info":[{"interface":"wan","info":{"broadcast":"192.168.1.255","network":"192.168.1.0","netmask":"255.255.255.0","prefix":24,"ipaddr":"192.168.1.2"}}]}"#
    static let vlanStaticBindListEmpty = #"{"static_bind_list":[]}"#

    /// Mismatch #10: `dns.get_info` returns a direct top-level array.
    static let dnsInfoDirectArray = """
    [
      {"provider": "controld", "sup_proto": ["dot", "doh", "doq"], "server_list": [{"name": "p0", "description": "Uncensored", "address": "76.76.2.0", "url_doh": "https://freedns.controld.com/p0"}]},
      {"provider": "cloudflare", "sup_proto": ["dot", "doh"], "server_list": [{"name": "Standard", "description": "Cloudflare", "address": "1.1.1.1", "url_doh": "https://cloudflare-dns.com/dns-query"}]},
      {"provider": "nextdns", "sup_proto": ["dot", "doh"], "server_list": []},
      {"provider": "manual", "sup_proto": ["dot", "doh", "doq"], "server_list": []}
    ]
    """
    static let dnsConfigAuto = #"{"mode":"auto","manual_enable":false,"override_vpn":true,"manual_local_dns":false,"manual_type":"manual","manual_list":[],"proxy_list":[],"servers_list":[],"secure_manual_list":[],"provider":"","proto":"","proto_manual":"","controld_type":1,"controld_id":"","nextdns_id":"","rebind_protection":false,"force_dns":false}"#
    static let dnsWANConfig = #"{"wan_dns":[{"interface":"wan","dns":["192.168.1.1"]},{"interface":"wan6","dns":["fda6::1"]}]}"#
    static let dnsVPNDNS = #"{"vpn_dns":[]}"#
    static let dnsHosts = #"{"content":"127.0.0.1 localhost\n"}"#

    static let portsConfig = """
    {
      "ports": [
        {"name": "wan", "silk": "WAN", "mode": "wan", "default_mode": "wan", "support_wan": "1", "port_orientation": "up", "port_group": "2", "macaddr": {"mode": "default", "macaddr": "94:83:c4:f4:cc:6a", "defmacaddr": "94:83:c4:f4:cc:6a"}},
        {"name": "secondwan", "silk": "LAN", "mode": "lan", "default_mode": "lan", "support_wan": "1", "port_orientation": "up", "port_group": "3", "macaddr": {"mode": "default", "macaddr": "94:83:c4:f4:cc:6b", "defmacaddr": "94:83:c4:f4:cc:6b"}}
      ]
    }
    """
    static let portsStatus = #"{"ports":[{"name":"wan","mode":"wan","speed":1000,"duplex":"full"},{"name":"secondwan","mode":"lan","speed":1000,"duplex":"full","pvid":1,"vlan_mode":"Standard"}]}"#

    static let firewallDMZDisabled = #"{"enabled":false}"#
    static let firewallPortForwardListEmpty = #"{"res":[]}"#
    static let firewallZoneList = #"{"internals":["lan","wan","guest"],"externals":["lan","wan","guest"]}"#
    static let firewallACLZoneList = #"{"internals":["lan","wan","guest","iot"],"externals":["lan","wan","guest","iot"]}"#
    /// Mismatch #10: `firewall.get_acl_rule_list` returns a direct top-level array.
    static let firewallACLRuleListDirectArray = #"[{"id":"cfg2292bd","name":"all","family":"ipv4 ipv6","proto":"","src":"wan","src_ip":["192.168.1.0/24"],"src_port":"","dest":"lan","dest_ip":["192.168.8.0/24"],"dest_port":"","target":"ACCEPT","enabled":true}]"#
    static let firewallRuleList = #"{"res":[{"id":"cfg2992bd","dest_port":"5353","enabled":true,"target":"ACCEPT","src":"wan","proto":"udp","gl_prio":"2"}]}"#
    static let firewallWANAccess = #"{"enable_https":true,"enable_ping":true,"enable_ssh":true,"enable_whitelist":false,"whitelist":[]}"#
    static let localAccessConfig = #"{"http_port":80,"https_port":443,"redirect_https":true,"luci_http_port":8080,"luci_https_port":8443,"luci_redirect_https":false,"ssh_port":22,"ssh_enabled":true,"session_timeout":300}"#
    static let arpList = #"{"entries":[{"mac":"06:35:19:2F:4E:68","device":"br-lan","ip":"192.168.8.215","name":"Desktop"}]}"#
    static let ipv6NeighList = #"{"entries":[{"mac":"06:35:19:2F:4E:68","device":"br-lan","ip":"240e:3b0::215"}]}"#

    static let upnpConfig = #"{"enabled":false,"rules":[],"policy_mode":"all"}"#
    static let upnpMappingList = #"{"mappings":[{"description":"WebRTC","protocol":"UDP","external_port":54321,"internal_ip":"192.168.8.104","internal_port":54321,"lease":3600}]}"#
    static let ipv6Config = #"{"enable":true,"lan_dns_mode":true,"lan_mode":"native","lan_ip":"","lan_dns1":"","lan_dns2":""}"#
    static let igmpConfig = #"{"enable":false,"version":3}"#
    static let edgeRouterConfig = #"{"enable":false,"ignore":true}"#
    static let edgeRouterStatus = #"{"detected":2,"valid":false,"ip":"192.168.1.2","netmask":"255.255.255.0","gateway":"192.168.1.1","dns":["192.168.1.1"]}"#
    static let netnatConfig = #"{"enable":true,"actype":1,"wifi_reload":false,"list":[1],"conflict_features":[],"dpi_enabled":false,"qos_enabled":false}"#
    static let advanceConfig = #"{"nat_enable":0,"sip_enable":0}"#
    static let qosConfig = #"{"enable":false,"active_mode":"device","upload":"","download":"","macs":[],"advanced_rules":[],"app_priority":{"mode":"1","high":[],"middle":["meeting","education","work","webpage","game","social_entertainment","shopping","other"],"low":[]}}"#
    static let speedtestStatusFinished = #"{"state":"finished","progress":100,"upload":{"average":45.2},"download":{"average":320.5}}"#
    static let sqmConfig = #"{"enable":false,"qdisc":"cake","autorate":false,"reflectors":"223.5.5.5,119.29.29.29","upload":"","download":"","ping_interval":0.3,"no_pingers":4,"active_thr":2000,"dl_delay_thr":30,"ul_delay_thr":30}"#
    static let networkQualityConfig = #"{"enabled":false,"ethernet_ping_address":"baidu.com","dns_probe_domain":"baidu.com","preset_targets":[{"name":"Baidu","value":"baidu.com"},{"name":"Cloudflare","value":"1.1.1.1"}]}"#
    static let networkQualityWSStatus = #"{"name":"network_quality.status","data":{"responsiveness":{"score":92,"wan_gateway_latency":1,"internet_latency":12,"dns_lookup_latency":5,"typical_latency":12,"worst_latency":18,"jitter_latency":2},"reliability":{"score":99,"status_label":"good","packet_loss_percent":0.0},"rate":{"upload_current":1024,"download_current":20480}}}"#

    // MARK: - Category 7: System (Features #35-#39, Mismatch #10, Live #18)

    static let fanStatus = #"{"speed":0,"status":false}"#
    static let fanConfig = #"{"temperature":75,"warn_temperature":75}"#
    static let ledConfig = #"{"led_enable":true}"#
    /// Mismatch #10: Direct array.
    static let usbInfoDirectArray = #"[{"value":"usb2.0","label":"USB 2.0"},{"value":"usb3.0","label":"USB 3.0"}]"#
    static let usbConfig = #"{"protocol":"usb3.0"}"#

    static let upgradeConfig = #"{"upgrade_enable":true,"prompt":true}"#
    static let upgradeOnlineAvailable = #"{"version_new":"4.11.1","new_firmware_type":"release","release_note":"Bug fixes"}"#
    static let upgradeOnlineUpToDate = #"{}"#
    static let upgradeOnlineStatusReady = #"{"status":4,"percent":100}"#
    static let upgradeLocalPass = #"{"status":0,"version":"4.11.0","firmware_type":"beta2","sha256":"e3b0c44298fc1c149afbf4c8996fb924","release_note":"Release notes"}"#
    static let upgradeLocalWarn1 = #"{"status":1,"version":"4.10.0","firmware_type":"release","sha256":"abc1"}"#
    static let upgradeLocalWarn2 = #"{"status":2,"version":"4.12.0","firmware_type":"beta1","sha256":"abc2"}"#
    static let upgradeLocalFatal4 = #"{"status":4,"version":"4.12.0","sha256":"abc4"}"#
    static let upgradeLocalFatal9 = #"{"status":9,"version":"custom","sha256":"abc9"}"#
    static let dpiConfig = #"{"lib_version":"20260226_01","ota_version":"1.1.0","lib_update_auto":false,"ota_update_auto":false}"#
    static let dpiLibCheckAvailable = #"{"upgrade_available":true,"lib_new_version":"20260301_01"}"#
    static let dpiLibUpgradeSuccess = #"{"status":0}"#
    static let dpiLibUpgradeAlreadyLatest = #"{"status":-8}"#

    static let timezoneConfig = #"{"zonename":"Asia/Shanghai","timezone":"CST-8","tzoffset":"+0800","autotimezone_enabled":true,"localtime":1795697056,"timestamp":1795668256}"#
    static let timezoneList = #"{"timezone_list":[{"zonename":"Asia/Shanghai","timezone":"CST-8"},{"zonename":"UTC","timezone":"UTC"}]}"#

    static let timerLED = #"{"enable":false,"turnon_hour":"07","turnon_min":"00","turnoff_hour":"22","turnoff_min":"00","week":[0,1,2,3,4,5,6]}"#
    static let timerReboot = #"{"enable":false,"hour":"03","min":"00","week":[0,1,2,3,4,5,6]}"#
    /// Live Finding #18: `timer.get_wifi` returns `"MLD"` entries alongside `"5G"` and `"2G"`.
    static let timerWiFiWithMLD = """
    {
      "wifi": [
        {"band": "5G", "func": "turn_onoff", "guest": 0, "enable": false, "week": [0,1,2,3,4,5,6], "turnon_hour": "07", "turnon_min": "00", "turnoff_hour": "22", "turnoff_min": "00"},
        {"band": "2G", "func": "turn_onoff", "guest": 0, "enable": false, "week": [0,1,2,3,4,5,6], "turnon_hour": "07", "turnon_min": "00", "turnoff_hour": "22", "turnoff_min": "00"},
        {"band": "MLD", "func": "turn_onoff", "guest": 0, "enable": false, "week": [0,1,2,3,4,5,6], "turnon_hour": "07", "turnon_min": "00", "turnoff_hour": "22", "turnoff_min": "00"},
        {"band": "5G", "func": "power_switch", "guest": 0, "enable": false, "week": [0,1,2,3,4,5,6], "switch_hour": "22", "switch_min": "00", "switch_power": "Low", "restore_hour": "07", "restore_min": "00", "restore_power": "Max"}
      ],
      "wifi_func_2g": "turn_onoff",
      "wifi_func_5g": "turn_onoff",
      "wifi_func_mld": "turn_onoff"
    }
    """

    static let switchButtonFuncs = #"{"funcs":[{"func":"adguardhome"},{"func":"led"},{"func":"repeater"},{"func":"tor"},{"func":"wifi","sub_func":[{"func":"main_wifi"}]}]}"#
    static let switchButtonConfigNone = #"{"func":"none"}"#
    static let switchButtonSyncNeeded = #"{"sync_status":0}"#
    static let switchButtonSyncNotNeeded = #"{"sync_status":1}"#

    static let logreadModuleList = #"{"modules":["ipv6","tethering","modem","repeater","ddns","wifi","vpn"]}"#
    static let logreadSystemLog = #"{"log":"Thu Dec  2 08:00:00 2026 daemon.info hostapd: ra0: STA connected"}"#
    static let logreadKernelLog = #"{"log":"[    0.000000] Booting Linux on physical CPU 0x0000000000"}"#
    static let logreadCrashLogEmpty = #"{"log":""}"#
    static let logreadNginxLog = #"{"log":"2026/12/02 08:00:00 [error] 123#0: *1 upstream timed out"}"#
    static let logreadExportTarBytes = Data("ustar-mock-logread-tar-archive".utf8)

    /// Note: Uses `"wan_ssh"` matching `SecurityScanCatalog`.
    static let securityScanWSStatus = """
    {
      "name": "security-scan.status",
      "data": {
        "score": 85,
        "level": "suggestion",
        "high_risk_count": 0,
        "medium_risk_count": 1,
        "safe_count": 18,
        "scanning": false,
        "last_scan_time": "1795668256",
        "items": [
          {"id": "wan_ssh", "status": "4", "is_jump": false},
          {"id": "dmz", "status": "3", "is_jump": false}
        ]
      }
    }
    """

    static let luciStatusNotInstalled = #"{"status":0}"#
    static let luciStatusInstalling = #"{"status":1}"#
    static let luciStatusInstalled = #"{"status":2}"#
    static let luciStatusUninstalling = #"{"status":3}"#
    static let luciStatusDownloadFailed = #"{"status":4}"#
}
