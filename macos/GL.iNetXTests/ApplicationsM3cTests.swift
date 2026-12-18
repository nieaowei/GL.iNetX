import Foundation
import WebKit
import XCTest
@testable import GL_iNetX

@MainActor
final class ApplicationsM3cTests: XCTestCase {
    override func tearDown() {
        M2MockURLProtocol.reset()
        M3cMockHTTPProtocol.reset()
        super.tearDown()
    }

    // MARK: - 1. DDNS (`ddns.*`, CN visibility, polling cancellation)

    func testDDNSVisibleWhenCountryCodeIsCNAndDecodesLivePayloads() throws {
        let appVM = RouterAppViewModel(
            rpcClient: RPCClient(session: makeMockRPCSession { _ in
                try M2MockURLProtocol.jsonResult(id: 1, result: [:])
            }),
            keychain: MockCredentialsStore(),
            toastManager: ToastManager()
        )
        let infoJSON = """
        {
          "model": "mt3600be",
          "country_code": "CN",
          "ddns": "xk4cc6a",
          "software_feature": { "adguard": true, "nas": true, "ksmbd": false, "vpn": true }
        }
        """
        appVM.systemInfo = try JSONDecoder().decode(SystemInfoResponse.self, from: Data(infoJSON.utf8))
        let destinations = appVM.visibleDestinationSet()
        XCTAssertTrue(destinations.contains(.dynamicDNS))

        let cfg = try JSONDecoder().decode(
            DDNSConfigResponse.self,
            from: Data(#"{"device_id":"xk4cc6a","enable_ddns":false}"#.utf8)
        )
        XCTAssertEqual(cfg.fullDomain, "xk4cc6a.glddns.com")
        XCTAssertFalse(cfg.enableDDNS)

        let statusJSON = """
        {
          "ips": [
            {"ip": ["192.168.1.2"], "interface": "wan"},
            {"ip": ["fda6:fffc:ba01::ac4"], "interface": "wan6"},
            {"ip": [], "interface": "secondwan6"}
          ],
          "status": 2
        }
        """
        let status = try JSONDecoder().decode(DDNSStatusResponse.self, from: Data(statusJSON.utf8))
        XCTAssertEqual(status.status, 2)
        XCTAssertEqual(status.ips.count, 3)
        XCTAssertEqual(status.ips[0].displayInterfaceName, L10n.Apps.ethernetWan)
        XCTAssertEqual(status.ips[1].displayInterfaceName, "\(L10n.Apps.ethernetWan) (IPv6)")
    }

    func testDDNSUsesDDNSModuleAndCancelsApplyRefreshOnDeactivate() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "ddns.get_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                    "device_id": "xk4cc6a",
                    "enable_ddns": false
                ])
            case "firewall.get_wan_access":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                    "enable_https": true,
                    "enable_ssh": true,
                    "enable_ping": true,
                    "enable_whitelist": false
                ])
            case "ddns.set_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            case "ddns.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                    "ddns": "1.2.3.4",
                    "status": 0,
                    "ips": [["interface": "wan", "ip": ["1.2.3.4"]]]
                ])
            default:
                return try M2MockURLProtocol.rpcError(id: call.id, code: -32601, message: "Method not found")
            }
        }

        let vm = ApplicationsM3cViewModel(
            rpcClient: client,
            toastManager: ToastManager(),
            timing: .init(
                ddnsApplyDelay: .milliseconds(120),
                goodCloudLogPollInterval: .milliseconds(50),
                pluginsRepoPollInterval: .milliseconds(50),
                sdk4PollInterval: .milliseconds(50)
            )
        )
        vm.activateDDNSView()
        await vm.loadDDNS()

        XCTAssertTrue(vm.hasLoadedDDNS)
        XCTAssertEqual(vm.ddnsConfig.deviceID, "xk4cc6a")
        XCTAssertEqual(vm.ddnsWANAccess?.enableHTTPS, true)
        XCTAssertTrue(recorder.calls(for: "dynamicdns.get_config").isEmpty)
        XCTAssertEqual(recorder.calls(for: "ddns.get_config").count, 1)

        await vm.runDDNSTest()
        XCTAssertEqual(vm.ddnsStatus?.status, 0)
        XCTAssertEqual(vm.ddnsStatus?.ddns, "1.2.3.4")

        // Save DDNS, then immediately deactivate before ddnsApplyDelay fires — delayed refresh must NOT run.
        let saved = await vm.saveDDNS(enableDDNS: true)
        XCTAssertTrue(saved)
        vm.deactivateDDNSView()
        try await Task.sleep(for: .milliseconds(200))

        XCTAssertEqual(recorder.calls(for: "ddns.set_config").count, 1)
        let setParams = try recorder.calls(for: "ddns.set_config")[0].paramsJSONObject()
        XCTAssertEqual(setParams["enable_ddns"] as? Bool, true)
        XCTAssertEqual(recorder.calls(for: "ddns.get_config").count, 1)
    }

    // MARK: - 2. GoodCloud (`cloud.*`, `logread.get_system_log`)

    func testGoodCloudConfigBindURLErrorAndLogPollingCancellation() async throws {
        let recorder = M2RPCCallRecorder()
        let bindShouldFail = M3cLockedValue<Bool>(true)
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "cloud.get_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                    "aw_url": "https://my.astrowarp.net",
                    "cloud_enable": true,
                    "aw_api_url": "https://goodpas-api.gl-inet.com",
                    "cloud_url": "https://cloud.gl-inet.cn",
                    "token_invalid": false,
                    "rtty_web": true,
                    "bindtype": "",
                    "token_status": 1,
                    "rtty_ssh": true
                ])
            case "cloud.set_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            case "cloud.get_bind_url":
                if bindShouldFail.get() {
                    return try M2MockURLProtocol.apiError(id: call.id, errCode: -1, errMsg: "get bind url failed")
                }
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                    "url": "https://cloud.gl-inet.cn/bind?token=abc",
                    "rebind": false
                ])
            case "cloud.unbind":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            case "logread.get_system_log":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                    "log": "Mon Dec  1 12:00:00 2026 daemon.info gl-cloud: connected\n"
                ])
            default:
                return try M2MockURLProtocol.rpcError(id: call.id, code: -32601, message: "Method not found")
            }
        }

        let vm = ApplicationsM3cViewModel(
            rpcClient: client,
            toastManager: ToastManager(),
            timing: .init(
                ddnsApplyDelay: .milliseconds(30),
                goodCloudLogPollInterval: .milliseconds(40),
                pluginsRepoPollInterval: .milliseconds(40),
                sdk4PollInterval: .milliseconds(40)
            )
        )
        vm.activateGoodCloudView()
        await vm.loadGoodCloud()

        XCTAssertTrue(vm.hasLoadedGoodCloud)
        XCTAssertTrue(recorder.calls(for: "cloud.get_status").isEmpty)
        XCTAssertEqual(vm.goodCloudLogs.count, 1)
        XCTAssertEqual(vm.goodCloudLogs.first?.message, "daemon.info gl-cloud: connected")

        // Verify CN vs Global default URLs when saving with nil custom URL
        _ = await vm.saveGoodCloud(enabled: true, serverURL: nil, countryCode: "CN")
        let cnParams = try recorder.calls(for: "cloud.set_config").last!.paramsJSONObject()
        XCTAssertEqual(cnParams["url"] as? String, "https://cloud.gl-inet.cn")

        _ = await vm.saveGoodCloud(enabled: true, serverURL: nil, countryCode: "US")
        let usParams = try recorder.calls(for: "cloud.set_config").last!.paramsJSONObject()
        XCTAssertEqual(usParams["url"] as? String, "https://www.goodcloud.xyz")

        // Graceful -1 handling on get_bind_url
        let failedBind = await vm.fetchGoodCloudBindURL()
        XCTAssertNil(failedBind)
        XCTAssertNotNil(vm.goodCloudBindError)

        bindShouldFail.set(false)
        let okBind = await vm.fetchGoodCloudBindURL()
        XCTAssertEqual(okBind?.resolvedServiceURL, "https://cloud.gl-inet.cn/bind?token=abc&type=0")

        // Unbind uses 30s timeout
        let unbound = await vm.unbindGoodCloud()
        XCTAssertTrue(unbound)
        XCTAssertEqual(recorder.calls(for: "cloud.unbind").last?.timeoutInterval, 30)

        // Deactivate and confirm log polling stops completely
        vm.deactivateGoodCloudView()
        let logCallsAtStop = recorder.calls(for: "logread.get_system_log").count
        try await Task.sleep(for: .milliseconds(150))
        XCTAssertEqual(recorder.calls(for: "logread.get_system_log").count, logCallsAtStop)
    }

    // MARK: - 3. Plugins (`plugins.*` status: 4, 180s timeouts, system filtering, 20002501, luci-app-*)

    func testPluginsUsesIntegerStatus4And180sTimeoutsAndDetectsLuCIApps() async throws {
        let recorder = M2RPCCallRecorder()
        let installOutOfSpace = M3cLockedValue<Bool>(true)
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "plugins.get_repository_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                    "status": 2,
                    "count_all": 100,
                    "count_installed": 10,
                    "count_not_installed": 88,
                    "count_reserve": 0,
                    "count_updatable": 2,
                    "time_last_update": 1_795_773_318,
                    "time_current": 1_795_773_400
                ])
            case "system.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                    "system": [
                        "flash_free": 294_137_856,
                        "flash_total": 536_870_912
                    ]
                ])
            case "luci.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["status": 2])
            case "plugins.get_list":
                let params = try call.paramsJSONObject()
                let statusInt = params["status"] as? Int
                if statusInt == 1 {
                    return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                        "packages": [
                            [
                                "name": "luci-app-upnp",
                                "version": "2.0",
                                "status": 1,
                                "uninstallable": true,
                                "size": 24_576
                            ]
                        ]
                    ])
                }
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                    "packages": [
                        [
                            "name": "luci-app-upnp",
                            "version": "2.0",
                            "status": 1,
                            "uninstallable": true,
                            "size": 24_576
                        ],
                        [
                            "name": "base-files",
                            "version": "1.0",
                            "status": 1,
                            "uninstallable": false,
                            "size": 50_000
                        ]
                    ]
                ])
            case "plugins.update_repository":
                return try M2MockURLProtocol.apiError(id: call.id, errCode: -2, errMsg: "no internet")
            case "plugins.install_package":
                if installOutOfSpace.get() {
                    return try M2MockURLProtocol.apiError(id: call.id, errCode: 20002501, errMsg: "no space")
                }
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["info": "Installed OK"])
            case "plugins.remove_package":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["info": "Removed OK"])
            case "plugins.get_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                    "source": [
                        ["name": "custom_1", "url": "https://example.com/pkg.adb", "system": false],
                        ["name": "dist_1", "url": "https://fw.gl-inet.cn/base.adb", "system": true]
                    ]
                ])
            case "plugins.set_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            default:
                return try M2MockURLProtocol.rpcError(id: call.id, code: -32601, message: "Method not found")
            }
        }

        let toast = ToastManager()
        let vm = ApplicationsM3cViewModel(rpcClient: client, toastManager: toast)
        vm.activatePluginsView()
        await vm.loadPlugins()

        XCTAssertTrue(vm.hasLoadedPlugins)
        XCTAssertTrue(vm.luciInstalledForPlugins)
        XCTAssertEqual(vm.installedLuCIApps.first?.name, "luci-app-upnp")
        XCTAssertEqual(vm.installedLuCIApps.first?.suggestedLuCISubpath, "admin/services/upnp")

        // Verify integer `status: 4` (never "")
        let firstListCall = try XCTUnwrap(recorder.calls(for: "plugins.get_list").first)
        let listParams = try firstListCall.paramsJSONObject()
        XCTAssertEqual(listParams["status"] as? Int, 4)
        XCTAssertNil(listParams["status"] as? String)

        // Verify 180s timeouts & -2 / 20002501 error mapping
        await vm.updateRepository()
        XCTAssertEqual(recorder.calls(for: "plugins.update_repository").last?.timeoutInterval, 180)
        XCTAssertTrue(toast.currentToast?.message.contains("-2") == true)

        let failedInstall = await vm.installPackage(name: "luci-app-passwall")
        XCTAssertNil(failedInstall)
        XCTAssertEqual(recorder.calls(for: "plugins.install_package").last?.timeoutInterval, 180)
        XCTAssertTrue(toast.currentToast?.message.contains("20002501") == true)

        installOutOfSpace.set(false)
        let okInstall = await vm.installPackage(name: "luci-app-passwall")
        XCTAssertEqual(okInstall?.info, "Installed OK")

        let okRemove = await vm.removePackage(name: "luci-app-passwall", force: true)
        XCTAssertEqual(okRemove?.info, "Removed OK")
        XCTAssertEqual(recorder.calls(for: "plugins.remove_package").last?.timeoutInterval, 180)

        // Verify `system == true` sources are stripped in `plugins.set_config`
        await vm.loadPluginSources()
        XCTAssertEqual(vm.pluginSources.count, 2)
        let savedSources = await vm.savePluginSources(vm.pluginSources)
        XCTAssertTrue(savedSources)
        let setConfigCall = try XCTUnwrap(recorder.calls(for: "plugins.set_config").last)
        XCTAssertEqual(setConfigCall.timeoutInterval, 180)
        let sentSources = try setConfigCall.paramsJSONObject()["source"] as? [[String: Any]]
        XCTAssertEqual(sentSources?.count, 1)
        XCTAssertEqual(sentSources?.first?["name"] as? String, "custom_1")

        vm.deactivatePluginsView()
    }

    // MARK: - 4. SDK4 Plugins (`momo`, `avahi-daemon`, `udp-discovery-relay`, fallback)

    func testMomoPrepareDownloadAndProxiesAndPollingCancellation() async throws {
        let recorder = M2RPCCallRecorder()
        let downloadBodyCaptured = M3cLockedValue<String>("")

        let session = makeCustomHTTPSession { request in
            if request.url?.path == "/rpc" {
                let call = try M2MockURLProtocol.parseRPCCall(from: request)
                recorder.append(call)
                switch call.routeKey {
                case "challenge":
                    return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                        "alg": 1, "salt": "12345678", "hash-method": "sha256", "nonce": "n1"
                    ])
                case "login":
                    return try M2MockURLProtocol.jsonResult(id: call.id, result: ["sid": "sid-momo"])
                case "momo.get_config":
                    return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                        "schema": ["sections": [], "rules": [:]],
                        "settings": ["config": ["enabled": "1", "profile": "subscription:sub1"]],
                        "rules": ["lan_access_control": [], "router_access_control": []],
                        "profiles": [["value": "subscription:sub1", "label": "MainSub"]],
                        "subscriptions": [],
                        "version": ["core": "1.14.4", "app": "2026.10.14-r1", "ui": "2026.10.14"]
                    ])
                case "momo.get_status":
                    return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                        "enabled": true, "running": true, "clash_api": true, "ui_version": "2026.10.14"
                    ])
                case "momo.get_hints":
                    return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                        "mac": [["value": "AA:BB:CC:DD:EE:FF", "label": "MacBook"]]
                    ])
                case "momo.get_proxies":
                    return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                        "enabled": true,
                        "groups": ["Proxy"],
                        "proxies": [
                            "Proxy": ["type": "Selector", "name": "Proxy", "all": ["HK", "JP"], "now": "HK"],
                            "HK": ["type": "Hysteria2", "name": "HK", "delay": 45],
                            "JP": ["type": "Hysteria2", "name": "JP", "delay": 90]
                        ],
                        "mode": "Rule",
                        "modes": ["Rule", "Global", "Direct"]
                    ])
                case "momo.get_dashboard":
                    return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                        "host": "127.0.0.1", "port": 9095, "secret": "passwd"
                    ])
                case "momo.prepare_download":
                    return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                        "path": "/tmp/momo-export.json"
                    ])
                default:
                    return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
                }
            }

            if request.url?.path == "/download" {
                let body = String(decoding: M2MockURLProtocol.readBody(from: request), as: UTF8.self)
                downloadBodyCaptured.set(body)
                let resp = HTTPURLResponse(
                    url: request.url!,
                    statusCode: 200,
                    httpVersion: nil,
                    headerFields: ["Content-Type": "application/octet-stream"]
                )!
                return (resp, Data("{\"ok\":true}".utf8))
            }

            throw URLError(.badURL)
        }

        let client = RPCClient(session: session)
        _ = try await client.login(credentials: RouterCredentials(host: "192.168.8.1", password: "pw"))

        let vm = ApplicationsM3cViewModel(
            rpcClient: client,
            toastManager: ToastManager(),
            timing: .init(
                ddnsApplyDelay: .milliseconds(30),
                goodCloudLogPollInterval: .milliseconds(30),
                pluginsRepoPollInterval: .milliseconds(30),
                sdk4PollInterval: .milliseconds(40)
            )
        )
        vm.activateMomoView()
        await vm.loadMomo()

        XCTAssertTrue(vm.hasLoadedMomo)
        XCTAssertEqual(vm.momoProxies.groups, ["Proxy"])
        XCTAssertEqual(vm.momoHints.hints["mac"]?.first?.value, "AA:BB:CC:DD:EE:FF")

        let dashURL = await vm.fetchMomoDashboardURL(routerHost: "https://192.168.8.1")
        XCTAssertEqual(dashURL?.host, "192.168.8.1")
        XCTAssertEqual(dashURL?.port, 9095)

        let downloaded = try await vm.prepareAndDownloadMomoFile(filename: "sub.json", text: "{}")
        XCTAssertEqual(String(decoding: downloaded, as: UTF8.self), "{\"ok\":true}")
        XCTAssertTrue(downloadBodyCaptured.get().contains("path=%2Ftmp%2Fmomo-export.json"))
        XCTAssertTrue(downloadBodyCaptured.get().contains("delete=1"))

        vm.deactivateMomoView()
        let countAtStop = recorder.calls(for: "momo.get_status").count
        try await Task.sleep(for: .milliseconds(120))
        XCTAssertEqual(recorder.calls(for: "momo.get_status").count, countAtStop)
    }

    func testAvahiDaemon65sTimeoutAndUmdnsToggle() async throws {
        let recorder = M2RPCCallRecorder()
        let umdnsEnabled = M3cLockedValue<Bool>(true)
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "avahi-daemon.get_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                    "interfaces": ["br-lan", "eth0"],
                    "revision": "rev-1",
                    "settings": ["server": ["allow-interfaces": "br-lan"]],
                    "schema": [
                        [
                            "tab": "general",
                            "key": "server",
                            "label": ["基本设置", "General"],
                            "fields": [
                                ["key": "allow-interfaces", "kind": "interfaces", "label": ["允许接口", "Allowed"]]
                            ]
                        ]
                    ]
                ])
            case "avahi-daemon.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                    "installed": true,
                    "running": true,
                    "enabled": true,
                    "version": "0.9_rc4-r1",
                    "ui_version": "0.9_rc5",
                    "umdns": ["installed": true, "running": umdnsEnabled.get(), "enabled": umdnsEnabled.get()]
                ])
            case "avahi-daemon.disable_umdns":
                umdnsEnabled.set(false)
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["missing": false])
            case "avahi-daemon.set_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["revision": "rev-2", "stopped": false])
            default:
                return try M2MockURLProtocol.rpcError(id: call.id, code: -32601, message: "Method not found")
            }
        }

        let vm = ApplicationsM3cViewModel(rpcClient: client, toastManager: ToastManager())
        vm.activateAvahiView()
        await vm.loadAvahi()

        XCTAssertTrue(vm.hasLoadedAvahi)
        XCTAssertEqual(recorder.calls(for: "avahi-daemon.get_config").last?.timeoutInterval, 65)
        XCTAssertEqual(vm.avahiStatus.umdns?.running, true)

        let toggled = await vm.toggleAvahiUmdns()
        XCTAssertTrue(toggled)
        XCTAssertEqual(recorder.calls(for: "avahi-daemon.disable_umdns").last?.timeoutInterval, 65)
        XCTAssertEqual(vm.avahiStatus.umdns?.running, false)

        let saved = await vm.saveAvahiConfig(settings: ["server": ["allow-interfaces": "br-lan, eth0"]], apply: true)
        XCTAssertTrue(saved)
        XCTAssertEqual(recorder.calls(for: "avahi-daemon.set_config").last?.timeoutInterval, 65)
        XCTAssertEqual(vm.avahiConfig.revision, "rev-2")

        vm.deactivateAvahiView()
    }

    func testUDPDiscoveryRelayMetricsResetAndRuleValidation() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "udp-discovery-relay.get_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                    "interfaces": ["lan", "wan", "guest"],
                    "revision": "udp-rev-1",
                    "settings": [
                        "enabled": true,
                        "log_level": "info",
                        "loop_protection": true,
                        "max_packet_size": 1400,
                        "rules": [
                            [
                                "id": "localsend",
                                "name": "LocalSend",
                                "enabled": true,
                                "protocol": "udp",
                                "direction": "bidirectional",
                                "port": 53317,
                                "multicast": "224.0.0.167",
                                "network": ["wan", "lan"],
                                "input": [],
                                "output": [],
                                "log_level": "info"
                            ]
                        ]
                    ]
                ])
            case "udp-discovery-relay.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                    "enabled": true,
                    "running": true,
                    "version": "0.1.0",
                    "metrics_available": true,
                    "metrics": [
                        "pid": 12391,
                        "uptime_seconds": 3665,
                        "rss_bytes": 335_872,
                        "active_rules": 1,
                        "received": 100,
                        "forwarded": 98,
                        "dropped": 1,
                        "loop_filtered": 1,
                        "interfaces": ["lan: br-lan 192.168.8.1"],
                        "recent_errors": []
                    ]
                ])
            case "udp-discovery-relay.reset":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            default:
                return try M2MockURLProtocol.rpcError(id: call.id, code: -32601, message: "Method not found")
            }
        }

        let vm = ApplicationsM3cViewModel(rpcClient: client, toastManager: ToastManager())
        vm.activateUDPRelayView()
        await vm.loadUDPRelay()

        XCTAssertTrue(vm.hasLoadedUDPRelay)
        XCTAssertEqual(recorder.calls(for: "udp-discovery-relay.get_config").last?.timeoutInterval, 30)
        XCTAssertEqual(vm.udpRelayStatus.metrics?.forwarded, 98)
        XCTAssertEqual(vm.udpRelayStatus.metrics?.formattedUptime, "1h 1m")

        // Rule validation edge cases
        let badMDNS = UDPRelayRule(name: "Bad", port: 5353, multicast: "224.0.0.251", network: ["lan", "wan"])
        XCTAssertNotNil(AppsM3cValidation.validateUDPRelayRule(badMDNS, existingRules: [], editingIndex: nil))

        let badOneway = UDPRelayRule(name: "Overlap", direction: "oneway", port: 9999, multicast: "239.1.2.3", input: ["lan"], output: ["lan"])
        XCTAssertNotNil(AppsM3cValidation.validateUDPRelayRule(badOneway, existingRules: [], editingIndex: nil))

        let validRule = UDPRelayRule(name: "Custom", direction: "bidirectional", port: 9999, multicast: "239.1.2.3", network: ["lan", "guest"])
        XCTAssertNil(AppsM3cValidation.validateUDPRelayRule(validRule, existingRules: vm.udpRelayConfig.settings.rules, editingIndex: nil))

        let resetOK = await vm.resetUDPRelayConfig()
        XCTAssertTrue(resetOK)
        XCTAssertEqual(recorder.calls(for: "udp-discovery-relay.reset").last?.timeoutInterval, 30)

        vm.deactivateUDPRelayView()
    }

    func testGenericSDK4PluginFallbackProbe() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "custom-plugin.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["running": true])
            case "custom-plugin.get_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["port": 8088])
            case "custom-plugin.get_logs":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["text": "custom log ok"])
            case "custom-plugin.service":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            default:
                return try M2MockURLProtocol.rpcError(id: call.id, code: -32601, message: "Method not found")
            }
        }

        let vm = ApplicationsM3cViewModel(rpcClient: client, toastManager: ToastManager())
        await vm.loadGenericSDK4Plugin(module: "custom-plugin")
        XCTAssertTrue(vm.hasLoadedGenericPlugin)
        XCTAssertEqual(vm.genericPluginLogs, "custom log ok")

        let actionOK = await vm.performGenericSDK4ServiceAction(module: "custom-plugin", action: "restart")
        XCTAssertTrue(actionOK)
        XCTAssertEqual(recorder.calls(for: "custom-plugin.service").count, 1)
    }

    // MARK: - 5. LuCIWebView & LuCIPortalViewModel State Machine + Cookie Injection + LANTrustDelegate

    func testLuCIPortalRefusesCookieFetchWhenNotInstalledAndAuthenticatesOnlyWhenStatus2() async throws {
        let currentLuCIStatus = M3cLockedValue<Int>(0)
        let luciCookieFetchCount = M3cLockedValue<Int>(0)
        let localAccessFetchCount = M3cLockedValue<Int>(0)

        let session = makeCustomHTTPSession { request in
            if request.url?.path == "/rpc" {
                let call = try M2MockURLProtocol.parseRPCCall(from: request)
                switch call.routeKey {
                case "challenge":
                    return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                        "alg": 1, "salt": "12345678", "hash-method": "sha256", "nonce": "n1"
                    ])
                case "login":
                    return try M2MockURLProtocol.jsonResult(id: call.id, result: ["sid": "sid-luci"])
                case "luci.get_status":
                    return try M2MockURLProtocol.jsonResult(id: call.id, result: ["status": currentLuCIStatus.get()])
                case "luci.install_luci":
                    if currentLuCIStatus.get() == 4 {
                        return try M2MockURLProtocol.apiError(id: call.id, errCode: 20002501, errMsg: "out of space")
                    }
                    currentLuCIStatus.set(1)
                    return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
                case "local-access.get_config":
                    localAccessFetchCount.set(localAccessFetchCount.get() + 1)
                    return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                        "luci_http_port": 8080,
                        "luci_https_port": 8443,
                        "luci_redirect_https": true
                    ])
                default:
                    return try M2MockURLProtocol.rpcError(id: call.id, code: -32601, message: "Method not found")
                }
            }

            if request.url?.path.hasPrefix("/cgi-bin/luci") == true {
                luciCookieFetchCount.set(luciCookieFetchCount.get() + 1)
                let resp = HTTPURLResponse(
                    url: request.url!,
                    statusCode: 302,
                    httpVersion: nil,
                    headerFields: [
                        "Location": "/cgi-bin/luci/admin",
                        "Set-Cookie": "sysauth_https=luci-token-123; path=/cgi-bin/luci/; HttpOnly; Secure"
                    ]
                )!
                return (resp, Data())
            }

            throw URLError(.badURL)
        }

        let client = RPCClient(session: session)
        _ = try await client.login(credentials: RouterCredentials(host: "192.168.8.1", useHTTPS: true, password: "pw"))

        let toast = ToastManager()
        let portalVM = LuCIPortalViewModel(
            rpcClient: client,
            toastManager: toast,
            initialSubpath: "admin/services/upnp",
            timing: .init(pollInterval: .milliseconds(30), initialInstallPollDelay: .milliseconds(20))
        )
        portalVM.activate()

        // Status 0, 1, 3, 4 MUST NEVER call `local-access.get_config` or `fetchLuCISessionCookies`
        for nonInstalled in [0, 1, 3, 4] {
            currentLuCIStatus.set(nonInstalled)
            await portalVM.loadStatusAndPortal()
            portalVM.stopPolling()
            XCTAssertEqual(portalVM.status.rawValue, nonInstalled)
            XCTAssertNil(portalVM.targetURL)
            XCTAssertTrue(portalVM.cookies.isEmpty)
            XCTAssertEqual(localAccessFetchCount.get(), 0)
            XCTAssertEqual(luciCookieFetchCount.get(), 0)
        }

        // Status 4 install error 20002501
        let failInstall = await portalVM.installLuCI()
        XCTAssertFalse(failInstall)
        XCTAssertTrue(toast.currentToast?.message.contains("20002501") == true)

        // Status 2 -> fetches ports + cookies + builds subpath URL
        currentLuCIStatus.set(2)
        await portalVM.loadStatusAndPortal()
        XCTAssertEqual(portalVM.status, .installed)
        XCTAssertEqual(localAccessFetchCount.get(), 1)
        XCTAssertEqual(luciCookieFetchCount.get(), 1)
        XCTAssertEqual(portalVM.cookies.first?.name, "sysauth_https")
        XCTAssertEqual(portalVM.targetURL?.absoluteString, "https://192.168.8.1:8443/cgi-bin/luci/admin/services/upnp")

        portalVM.deactivate()
    }

    func testLuCIURLBuilderCookieInjectionAndSignatureDedupAndLANTrustHost() async throws {
        let base = URL(string: "https://192.168.8.1:8443/cgi-bin/luci/")!
        XCTAssertEqual(LuCIURLBuilder.targetURL(baseURL: base, subpath: nil), base)
        XCTAssertEqual(
            LuCIURLBuilder.targetURL(baseURL: base, subpath: "/cgi-bin/luci/admin/services/upnp").absoluteString,
            "https://192.168.8.1:8443/cgi-bin/luci/admin/services/upnp"
        )

        let cookie1 = try XCTUnwrap(HTTPCookie(properties: [
            .domain: "192.168.8.1",
            .path: "/cgi-bin/luci/",
            .name: "sysauth_https",
            .value: "deadbeef",
            .secure: "TRUE"
        ]))
        let cookie2 = try XCTUnwrap(HTTPCookie(properties: [
            .domain: "192.168.8.1",
            .path: "/",
            .name: "Admin-Token",
            .value: "sid-xyz"
        ]))

        let mockStore = M3cMockCookieStore()
        await LuCIURLBuilder.injectCookies([cookie1, cookie2], into: mockStore)
        XCTAssertEqual(mockStore.storedCookies.map(\.name), ["sysauth_https", "Admin-Token"])
        XCTAssertEqual(mockStore.storedCookies.first?.value, "deadbeef")

        let token = UUID()
        let sig1 = LuCIURLBuilder.LoadRequestSignature(url: base, cookies: [cookie1, cookie2], reloadToken: token)
        let sig2 = LuCIURLBuilder.LoadRequestSignature(url: base, cookies: [cookie2, cookie1], reloadToken: token)
        XCTAssertEqual(sig1, sig2)

        XCTAssertTrue(LANTrustDelegate.isLocalOrLANHost("192.168.8.1"))
        XCTAssertTrue(LANTrustDelegate.isLocalOrLANHost("10.0.0.1"))
        XCTAssertTrue(LANTrustDelegate.isLocalOrLANHost("router.local"))
        XCTAssertFalse(LANTrustDelegate.isLocalOrLANHost("example.com"))
        XCTAssertFalse(LANTrustDelegate.isLocalOrLANHost("192.168.8.1.evil.com"))
        XCTAssertFalse(LANTrustDelegate.isLocalOrLANHost("127.0.0.1.nip.io"))
        XCTAssertFalse(LANTrustDelegate.isLocalOrLANHost("fc.evil.com:443"))
    }

    // MARK: - 6. Remediation Regression Tests (Live level=2 SDK4, IPv6 Momo URL, LuCI Subpath, Deactivation & Sanitization)

    func testExtractInstalledSDK4PluginsAcceptsLiveLevel2ApplicationsAndExcludesUnsupported() throws {
        // Exact live MT3600BE ui.get_menu_list shapes (`level: 2, parent: "applications"` for SDK4 plugins).
        let livePayloadJSON = """
        {
          "menus": [
            {"view": "applications", "level": 2, "index": 55},
            {"view": "vpn", "level": 2, "index": 40},
            {"view": "network", "level": 2, "index": 48},
            {"view": "cellular-detail", "level": 0, "index": 1},
            {"view": "sms", "level": 0, "index": 2},
            {"view": "hidden-app-subroute", "parent": "applications", "level": 0, "index": 99},
            {"view": "adguardhome", "parent": "applications", "level": 2, "index": 56},
            {"view": "bark", "parent": "applications", "level": 2, "index": 57},
            {"view": "goodpas", "parent": "applications", "level": 2, "index": 58},
            {"view": "udp-discovery-relay", "show_mode": ["router"], "title": "UDP Discovery Relay", "parent_icon": "application", "parent": "applications", "level": 2, "parent_index": 55, "index": 105},
            {"view": "momo", "show_mode": ["router"], "title": "Momo", "parent_icon": "application", "parent": "applications", "level": 2, "parent_index": 55, "index": 103},
            {"view": "avahi-daemon", "show_mode": ["router"], "title": "Avahi", "parent_icon": "application", "parent": "applications", "level": 2, "parent_index": 55, "index": 104},
            {"view": "non-app-child", "parent": "network", "level": 2, "index": 106}
          ]
        }
        """
        let menuResp = try JSONDecoder().decode(UIMenuListResponse.self, from: Data(livePayloadJSON.utf8))
        let plugins = RouterAppViewModel.extractInstalledSDK4Plugins(from: menuResp.menus)
        XCTAssertEqual(plugins.map(\.view), ["momo", "avahi-daemon", "udp-discovery-relay"])
    }

    func testMomoDashboardBuildURLHandlesIPv6AndIPv4Hosts() {
        let dashboard = MomoDashboardResponse(host: "127.0.0.1", port: 9095, secret: "sec")

        let httpsBracketed = dashboard.buildDashboardURL(routerHost: "https://[fd00::1]:443")
        XCTAssertNotNil(httpsBracketed)
        XCTAssertEqual(httpsBracketed?.scheme, "http")
        XCTAssertEqual(httpsBracketed?.host, "fd00::1")
        XCTAssertEqual(httpsBracketed?.port, 9095)
        XCTAssertEqual(httpsBracketed?.path, "/ui")
        XCTAssertTrue(httpsBracketed?.absoluteString.hasPrefix("http://[fd00::1]:9095/ui/") == true)

        let bareIPv6 = dashboard.buildDashboardURL(routerHost: "fd00::1")
        XCTAssertNotNil(bareIPv6)
        XCTAssertEqual(bareIPv6?.host, "fd00::1")
        XCTAssertEqual(bareIPv6?.port, 9095)
        XCTAssertTrue(bareIPv6?.absoluteString.hasPrefix("http://[fd00::1]:9095/ui/") == true)

        let bracketedWithPort = dashboard.buildDashboardURL(routerHost: "[fd00::1]:8443")
        XCTAssertEqual(bracketedWithPort?.host, "fd00::1")
        XCTAssertEqual(bracketedWithPort?.port, 9095)

        let ipv4WithPort = dashboard.buildDashboardURL(routerHost: "https://192.168.8.1:8443/rpc")
        XCTAssertEqual(ipv4WithPort?.host, "192.168.8.1")
        XCTAssertEqual(ipv4WithPort?.port, 9095)

        XCTAssertNil(dashboard.buildDashboardURL(routerHost: ""))
    }

    func testMomoDashboardBuildURLRejectsMalformedColonHostAndPreservesZoneIDs() {
        let dashboard = MomoDashboardResponse(host: "127.0.0.1", port: 9095, secret: "sec")

        XCTAssertNil(dashboard.buildDashboardURL(routerHost: ":::"))
        XCTAssertNil(dashboard.buildDashboardURL(routerHost: "[:::]"))
        XCTAssertNil(dashboard.buildDashboardURL(routerHost: "http://[:::]"))
        XCTAssertNil(dashboard.buildDashboardURL(routerHost: "fe80::1%"))
        XCTAssertNil(dashboard.buildDashboardURL(routerHost: "fe80::1%25"))

        let loopback = dashboard.buildDashboardURL(routerHost: "[::1]:8443")
        XCTAssertEqual(loopback?.host, "::1")
        XCTAssertEqual(loopback?.port, 9095)
        XCTAssertTrue(loopback?.absoluteString.hasPrefix("http://[::1]:9095/ui/") == true)

        let bareZone = dashboard.buildDashboardURL(routerHost: "fe80::1%en0")
        XCTAssertNotNil(bareZone)
        XCTAssertEqual(bareZone?.port, 9095)
        XCTAssertTrue(bareZone?.absoluteString.hasPrefix("http://[fe80::1%25en0]:9095/ui/") == true)

        let encodedZone = dashboard.buildDashboardURL(routerHost: "https://[fe80::1%25en0]:443")
        XCTAssertNotNil(encodedZone)
        XCTAssertEqual(encodedZone?.port, 9095)
        XCTAssertTrue(encodedZone?.absoluteString.hasPrefix("http://[fe80::1%25en0]:9095/ui/") == true)
    }

    func testLuCIPortalViewModelUpdateSubpathUpdatesTargetURLWhenInstalled() async throws {
        let localAccessFetchCount = M3cLockedValue<Int>(0)
        let luciCookieFetchCount = M3cLockedValue<Int>(0)

        let session = makeCustomHTTPSession { request in
            if request.url?.path == "/rpc" {
                let call = try M2MockURLProtocol.parseRPCCall(from: request)
                switch call.routeKey {
                case "challenge":
                    return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                        "alg": 1, "salt": "12345678", "hash-method": "sha256", "nonce": "n1"
                    ])
                case "login":
                    return try M2MockURLProtocol.jsonResult(id: call.id, result: ["sid": "sid-luci-subpath"])
                case "luci.get_status":
                    return try M2MockURLProtocol.jsonResult(id: call.id, result: ["status": 2])
                case "local-access.get_config":
                    localAccessFetchCount.set(localAccessFetchCount.get() + 1)
                    return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                        "luci_http_port": 8080,
                        "luci_https_port": 8443,
                        "luci_redirect_https": true
                    ])
                default:
                    return try M2MockURLProtocol.rpcError(id: call.id, code: -32601, message: "Method not found")
                }
            }

            if request.url?.path.hasPrefix("/cgi-bin/luci") == true {
                luciCookieFetchCount.set(luciCookieFetchCount.get() + 1)
                let resp = HTTPURLResponse(
                    url: request.url!,
                    statusCode: 302,
                    httpVersion: nil,
                    headerFields: [
                        "Location": "/cgi-bin/luci/admin",
                        "Set-Cookie": "sysauth_https=luci-token-subpath; path=/cgi-bin/luci/; HttpOnly; Secure"
                    ]
                )!
                return (resp, Data())
            }

            throw URLError(.badURL)
        }

        let client = RPCClient(session: session)
        _ = try await client.login(credentials: RouterCredentials(host: "192.168.8.1", useHTTPS: true, password: "pw"))

        let portalVM = LuCIPortalViewModel(
            rpcClient: client,
            toastManager: ToastManager(),
            initialSubpath: "admin/services/upnp"
        )
        portalVM.activate()
        await portalVM.loadStatusAndPortal()

        XCTAssertEqual(portalVM.status, .installed)
        XCTAssertEqual(portalVM.targetURL?.absoluteString, "https://192.168.8.1:8443/cgi-bin/luci/admin/services/upnp")
        XCTAssertEqual(localAccessFetchCount.get(), 1)
        XCTAssertEqual(luciCookieFetchCount.get(), 1)

        // Reuse portalViewModel with a new subpath while already installed: targetURL updates immediately without re-auth.
        portalVM.updateSubpath("admin/network/network")
        XCTAssertEqual(portalVM.targetURL?.absoluteString, "https://192.168.8.1:8443/cgi-bin/luci/admin/network/network")
        XCTAssertEqual(localAccessFetchCount.get(), 1)
        XCTAssertEqual(luciCookieFetchCount.get(), 1)

        portalVM.updateSubpath(nil)
        XCTAssertEqual(portalVM.targetURL?.absoluteString, "https://192.168.8.1:8443/cgi-bin/luci/")

        portalVM.deactivate()
    }

    func testDeactivateMidUpdateRepositoryAndSaveGoodCloudSuppressesPostMutationReloads() async throws {
        let recorder = M2RPCCallRecorder()
        let enteredUpdateRepo = DispatchSemaphore(value: 0)
        let releaseUpdateRepo = DispatchSemaphore(value: 0)
        let enteredCloudSet = DispatchSemaphore(value: 0)
        let releaseCloudSet = DispatchSemaphore(value: 0)

        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "plugins.update_repository":
                enteredUpdateRepo.signal()
                releaseUpdateRepo.wait()
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            case "cloud.set_config":
                enteredCloudSet.signal()
                releaseCloudSet.wait()
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            }
        }

        let vm = ApplicationsM3cViewModel(rpcClient: client, toastManager: ToastManager())

        // 1. Deactivate PluginsView mid-`plugins.update_repository` -> 0 post-mutation one-shot reloads.
        vm.activatePluginsView()
        let updateRepoTask = Task { await vm.updateRepository() }
        await withCheckedContinuation { cont in
            DispatchQueue.global().async {
                enteredUpdateRepo.wait()
                cont.resume()
            }
        }
        vm.deactivatePluginsView()
        releaseUpdateRepo.signal()
        await updateRepoTask.value

        XCTAssertEqual(recorder.calls(for: "plugins.update_repository").count, 1)
        XCTAssertTrue(recorder.calls(for: "plugins.get_repository_status").isEmpty)
        XCTAssertTrue(recorder.calls(for: "plugins.get_list").isEmpty)
        XCTAssertTrue(recorder.calls(for: "luci.get_status").isEmpty)

        // 2. Deactivate GoodCloudView mid-`cloud.set_config` -> 0 post-mutation one-shot reloads.
        vm.activateGoodCloudView()
        let saveCloudTask = Task { _ = await vm.saveGoodCloud(enabled: true, serverURL: nil, countryCode: "CN") }
        await withCheckedContinuation { cont in
            DispatchQueue.global().async {
                enteredCloudSet.wait()
                cont.resume()
            }
        }
        vm.deactivateGoodCloudView()
        releaseCloudSet.signal()
        await saveCloudTask.value

        XCTAssertEqual(recorder.calls(for: "cloud.set_config").count, 1)
        XCTAssertTrue(recorder.calls(for: "cloud.get_config").isEmpty)
        XCTAssertTrue(recorder.calls(for: "logread.get_system_log").isEmpty)
    }

    func testRefreshAfterPackageMutationResetsFilterWithSingleGetListFetch() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "plugins.install_package":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["info": "Installed"])
            case "plugins.get_repository_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["status": 2, "count_all": 10, "count_installed": 5])
            case "system.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["system": ["flash_free": 1000, "flash_total": 2000]])
            case "plugins.get_list":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["packages": []])
            case "luci.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["status": 0])
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            }
        }

        let vm = ApplicationsM3cViewModel(rpcClient: client, toastManager: ToastManager())
        vm.activatePluginsView()
        vm.pluginFilterStatus = .installed

        let resp = await vm.installPackage(name: "luci-app-upnp")
        XCTAssertEqual(resp?.info, "Installed")
        XCTAssertEqual(vm.pluginFilterStatus, .all)
        XCTAssertEqual(vm.pluginSearchCondition, "luci-app-upnp")

        let allListCalls = try recorder.calls(for: "plugins.get_list").filter { call in
            let params = try call.paramsJSONObject()
            return (params["status"] as? Int) == PluginsFilterStatus.all.rawValue
        }
        XCTAssertEqual(allListCalls.count, 1)

        vm.deactivatePluginsView()
    }

    func testPrepareAndDownloadMomoFileSanitizesTraversalFilename() async throws {
        let recorder = M2RPCCallRecorder()
        let downloadBodies = M3cLockedValue<[String]>([])

        let session = makeCustomHTTPSession { request in
            if request.url?.path == "/rpc" {
                let call = try M2MockURLProtocol.parseRPCCall(from: request)
                recorder.append(call)
                switch call.routeKey {
                case "challenge":
                    return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                        "alg": 1, "salt": "12345678", "hash-method": "sha256", "nonce": "n1"
                    ])
                case "login":
                    return try M2MockURLProtocol.jsonResult(id: call.id, result: ["sid": "sid-momo-sanitize"])
                case "momo.prepare_download":
                    return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                        "path": "/tmp/momo-export.yaml"
                    ])
                default:
                    return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
                }
            }

            if request.url?.path == "/download" {
                let body = String(decoding: M2MockURLProtocol.readBody(from: request), as: UTF8.self)
                var current = downloadBodies.get()
                current.append(body)
                downloadBodies.set(current)
                let resp = HTTPURLResponse(
                    url: request.url!,
                    statusCode: 200,
                    httpVersion: nil,
                    headerFields: ["Content-Type": "application/octet-stream"]
                )!
                return (resp, Data("ok".utf8))
            }

            throw URLError(.badURL)
        }

        let client = RPCClient(session: session)
        _ = try await client.login(credentials: RouterCredentials(host: "192.168.8.1", password: "pw"))
        let vm = ApplicationsM3cViewModel(rpcClient: client, toastManager: ToastManager())

        _ = try await vm.prepareAndDownloadMomoFile(filename: "../../etc/passwd", text: "x")
        let firstPrepareParams = try XCTUnwrap(recorder.calls(for: "momo.prepare_download").last).paramsJSONObject()
        XCTAssertEqual(firstPrepareParams["name"] as? String, "passwd")
        let firstDownloadBody = try XCTUnwrap(downloadBodies.get().last)
        let firstDownloadFields = firstDownloadBody.split(separator: "&").map(String.init)
        XCTAssertTrue(firstDownloadFields.contains("filename=passwd"))
        XCTAssertFalse(firstDownloadBody.contains(".."))

        _ = try await vm.prepareAndDownloadMomoFile(filename: "..\\..\\Windows\\..\\..", text: "y")
        let secondPrepareParams = try XCTUnwrap(recorder.calls(for: "momo.prepare_download").last).paramsJSONObject()
        XCTAssertEqual(secondPrepareParams["name"] as? String, "momo_export.yaml")
        let secondDownloadBody = try XCTUnwrap(downloadBodies.get().last)
        let secondDownloadFields = secondDownloadBody.split(separator: "&").map(String.init)
        XCTAssertTrue(secondDownloadFields.contains("filename=momo_export.yaml"))
    }

    // MARK: - Helpers

    private func makeCustomHTTPSession(
        handler: @escaping @Sendable (URLRequest) throws -> (HTTPURLResponse, Data)
    ) -> URLSession {
        M3cMockHTTPProtocol.setHandler(handler)
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [M3cMockHTTPProtocol.self]
        config.httpShouldSetCookies = false
        config.httpCookieAcceptPolicy = .never
        return URLSession(configuration: config)
    }
}

private final class M3cMockHTTPProtocol: URLProtocol, @unchecked Sendable {
    private static let lock = NSLock()
    private nonisolated(unsafe) static var handler: (@Sendable (URLRequest) throws -> (HTTPURLResponse, Data))?

    static func setHandler(_ newHandler: (@Sendable (URLRequest) throws -> (HTTPURLResponse, Data))?) {
        lock.lock()
        handler = newHandler
        lock.unlock()
    }

    static func reset() {
        setHandler(nil)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        Self.lock.lock()
        let activeHandler = Self.handler
        Self.lock.unlock()

        guard let activeHandler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }

        do {
            let (response, data) = try activeHandler(request)
            if (300...399).contains(response.statusCode),
               let location = response.value(forHTTPHeaderField: "Location"),
               let redirectURL = URL(string: location, relativeTo: request.url)?.absoluteURL {
                var redirected = URLRequest(url: redirectURL)
                redirected.httpMethod = "GET"
                client?.urlProtocol(self, wasRedirectedTo: redirected, redirectResponse: response)
            }
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

@MainActor
private final class M3cMockCookieStore: LuCICookieStoreProtocol {
    var storedCookies: [HTTPCookie] = []

    func setCookie(_ cookie: HTTPCookie) async {
        await Task.yield()
        storedCookies.append(cookie)
    }
}

private final class M3cLockedValue<T>: @unchecked Sendable {
    private let lock = NSLock()
    private var value: T

    init(_ initial: T) {
        self.value = initial
    }

    func get() -> T {
        lock.lock()
        defer { lock.unlock() }
        return value
    }

    func set(_ newValue: T) {
        lock.lock()
        defer { lock.unlock() }
        value = newValue
    }
}
