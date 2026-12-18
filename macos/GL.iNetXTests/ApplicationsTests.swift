import Foundation
import XCTest
@testable import GL_iNetX

@MainActor
final class ApplicationsTests: XCTestCase {
    override func tearDown() {
        M2MockURLProtocol.reset()
        AppsMockHTTPProtocol.setHandler(nil)
        super.tearDown()
    }

    // MARK: - 1. Live Stopped / Empty Edge Cases & Safe Decoding

    func testDecodeLiveTailscaleStatusWithoutStatusKeyAndExitNodesEmptyArray() throws {
        let statusJSON = #"{"dns":["192.168.1.1","10.0.0.1"]}"#
        let status = try JSONDecoder().decode(TailscaleStatus.self, from: Data(statusJSON.utf8))
        XCTAssertNil(status.status)
        XCTAssertEqual(status.connectionState, .stopped)
        XCTAssertEqual(status.dns, ["192.168.1.1", "10.0.0.1"])
        XCTAssertTrue(status.hasPrivateDNSWarning)

        let emptyNodes = try JSONDecoder().decode(
            EmptyArrayOrObject<TailscaleExitNodeListResponse>.self,
            from: Data("[]".utf8)
        )
        XCTAssertNil(emptyNodes.value)

        let validNodesJSON = #"{"exit_node_list":[{"ip":"100.64.0.5","location":"Tokyo","provider":"mullvad"}]}"#
        let validNodes = try JSONDecoder().decode(
            EmptyArrayOrObject<TailscaleExitNodeListResponse>.self,
            from: Data(validNodesJSON.utf8)
        )
        XCTAssertEqual(validNodes.value?.exitNodeList.count, 1)
        XCTAssertTrue(validNodes.value?.exitNodeList.first?.isMullvad == true)
    }

    func testDecodeZeroTierStoppedEmptyArrayAndRunningObject() throws {
        let stopped = try JSONDecoder().decode(
            EmptyArrayOrObject<ZeroTierStatus>.self,
            from: Data("[]".utf8)
        )
        XCTAssertNil(stopped.value)

        let runningJSON = """
        {
          "status": 0,
          "zerotier_ip": "10.147.20.15/24",
          "lan_ip": "192.168.8.0/24",
          "wan_ip": "192.168.1.100/24"
        }
        """
        let running = try JSONDecoder().decode(
            EmptyArrayOrObject<ZeroTierStatus>.self,
            from: Data(runningJSON.utf8)
        )
        XCTAssertEqual(running.value?.status, 0)
        XCTAssertEqual(running.value?.zerotierIP, "10.147.20.15/24")
        XCTAssertEqual(ZeroTierConnectionState(statusCode: running.value?.status, enabled: true), .online)
    }

    func testDecodeNASStatusEnableZeroAndOne() throws {
        let stopped = try JSONDecoder().decode(NASStatusResponse.self, from: Data(#"{"enable":0}"#.utf8))
        XCTAssertFalse(stopped.enable)

        let started = try JSONDecoder().decode(NASStatusResponse.self, from: Data(#"{"enable":1}"#.utf8))
        XCTAssertTrue(started.enable)

        let boolStarted = try JSONDecoder().decode(NASStatusResponse.self, from: Data(#"{"enable":true}"#.utf8))
        XCTAssertTrue(boolStarted.enable)
    }

    func testAppsFlexibleIntAndIDRejectOverflowSafely() {
        let hugeDoubleJSON = Data("9223372036854775808.0".utf8)
        XCTAssertThrowsError(try JSONDecoder().decode(AppsFlexibleInt.self, from: hugeDoubleJSON))
        XCTAssertThrowsError(try JSONDecoder().decode(AppsFlexibleID.self, from: hugeDoubleJSON))

        let validInt = try? JSONDecoder().decode(AppsFlexibleInt.self, from: Data(#""42""#.utf8))
        XCTAssertEqual(validInt?.value, 42)
    }

    // MARK: - 2. AdGuard Home (`err_code: 1` suppression, HTTP 502, `/control/stats*`, CN visibility)

    func testAdGuardHomeVisibleWhenCountryCodeIsCN() {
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
          "software_feature": { "adguard": true, "nas": true, "ksmbd": false }
        }
        """
        appVM.systemInfo = try? JSONDecoder().decode(SystemInfoResponse.self, from: Data(infoJSON.utf8))
        let destinations = appVM.visibleDestinationSet()
        XCTAssertTrue(destinations.contains(.adGuardHome))
        XCTAssertEqual(appVM.storageModuleName, "nas-web")
    }

    func testAdGuardHomeSaveSuppressesErrCode1AndSurfacesOtherErrors() async throws {
        let client = try await makeMockRPCClient { call in
            if call.routeKey == "adguardhome.get_config" {
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                    "enabled": false,
                    "dns_enabled": false,
                    "override_vpn": false,
                    "dns": ["1.1.1.1"]
                ])
            }
            if call.routeKey == "adguardhome.set_config" {
                let obj = try call.paramsJSONObject()
                if (obj["dns_enabled"] as? Bool) == true {
                    return try M2MockURLProtocol.apiError(id: call.id, errCode: 1, errMsg: "dns disabled")
                }
                return try M2MockURLProtocol.apiError(id: call.id, errCode: -10, errMsg: "conflict")
            }
            return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
        }

        let toast = ToastManager()
        let vm = ApplicationsViewModel(rpcClient: client, toastManager: toast, timing: .zeroForTest)
        await vm.loadAdGuardHome()
        XCTAssertTrue(vm.hasLoadedAdGuard)

        let suppressed = await vm.saveAdGuardHomeConfig(enabled: true, dnsEnabled: true, overrideVPN: false)
        XCTAssertFalse(suppressed)
        XCTAssertNil(toast.currentToast, "err_code == 1 must be suppressed cleanly without error toast")

        let otherErr = await vm.saveAdGuardHomeConfig(enabled: true, dnsEnabled: false, overrideVPN: true)
        XCTAssertFalse(otherErr)
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    func testAdGuardHomeStatsCustomURLProtocolAnd502Tolerance() async throws {
        let statsRequests = LockedBox<[String]>([])
        let return502 = LockedBox<Bool>(false)

        let session = makeCustomAppsSession { request in
            let url = try XCTUnwrap(request.url)
            if url.path == "/rpc" {
                let call = try M2MockURLProtocol.parseRPCCall(from: request)
                switch call.topLevelMethod {
                case "challenge":
                    return try M2MockURLProtocol.jsonResult(
                        id: call.id,
                        result: ["alg": 1, "salt": "12345678", "hash-method": "sha256", "nonce": "nonce"],
                        url: url
                    )
                case "login":
                    return try M2MockURLProtocol.jsonResult(
                        id: call.id,
                        result: ["sid": "sid-adg-test"],
                        url: url
                    )
                default:
                    if call.routeKey == "adguardhome.get_config" {
                        return try M2MockURLProtocol.jsonResult(
                            id: call.id,
                            result: [
                                "enabled": true,
                                "dns_enabled": true,
                                "override_vpn": true,
                                "dns": ["9.9.9.9"]
                            ],
                            url: url
                        )
                    }
                    return try M2MockURLProtocol.jsonResult(id: call.id, result: [:], url: url)
                }
            }

            statsRequests.mutate { $0.append(url.path) }
            XCTAssertEqual(request.value(forHTTPHeaderField: "Cookie"), "Admin-Token=sid-adg-test")

            if return502.value {
                let resp = HTTPURLResponse(url: url, statusCode: 502, httpVersion: nil, headerFields: nil)!
                return (resp, Data("Bad Gateway".utf8))
            }

            if url.path == "/control/stats_info" {
                let resp = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
                return (resp, Data(#"{"interval":7}"#.utf8))
            }

            if url.path == "/control/stats" {
                let payload = """
                {
                  "time_units": "hours",
                  "num_dns_queries": 1200,
                  "num_blocked_filtering": 240,
                  "num_replaced_safebrowsing": 3,
                  "num_replaced_safesearch": 2,
                  "num_replaced_parental": 5,
                  "avg_processing_time": 0.0145,
                  "top_queried_domains": [{"apple.com": 100}, {"icloud.com": 300}],
                  "top_clients": [{"192.168.8.101": 800}],
                  "top_blocked_domains": [{"ads.example.com": 120}],
                  "dns_queries": [100, 200, 300],
                  "blocked_filtering": [20, 40, 60],
                  "replaced_safebrowsing": [0, 1, 2],
                  "replaced_parental": [1, 2, 2]
                }
                """
                let resp = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
                return (resp, Data(payload.utf8))
            }

            let notFound = HTTPURLResponse(url: url, statusCode: 404, httpVersion: nil, headerFields: nil)!
            return (notFound, Data())
        }

        let client = RPCClient(session: session)
        _ = try await client.login(credentials: RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "pw"))
        let vm = ApplicationsViewModel(rpcClient: client, toastManager: ToastManager(), timing: .zeroForTest)

        await vm.loadAdGuardHome()
        XCTAssertTrue(vm.hasLoadedAdGuard)
        XCTAssertNil(vm.adGuardErrorMessage)
        XCTAssertFalse(vm.adGuardStatsUnavailable)
        XCTAssertEqual(vm.adGuardStatsIntervalDays, 7)
        XCTAssertEqual(vm.adGuardStats.numDNSQueries, 1200)
        XCTAssertEqual(vm.adGuardStats.numBlockedFiltering, 240)
        XCTAssertEqual(vm.adGuardStats.avgProcessingTimeMs, 14.5, accuracy: 0.001)
        XCTAssertEqual(vm.adGuardStats.topQueriedDomains.first?.name, "icloud.com")
        XCTAssertEqual(vm.adGuardStats.topQueriedDomains.first?.count, 300)
        XCTAssertEqual(vm.adGuardAdminURL?.absoluteString, "http://192.168.8.1:3000")
        XCTAssertTrue(statsRequests.value.contains("/control/stats_info"))
        XCTAssertTrue(statsRequests.value.contains("/control/stats"))

        // Now simulate 502 while AdGuard is enabled: statsUnavailable becomes true, config remains intact!
        return502.mutate { $0 = true }
        await vm.refreshAdGuardHomeStats()
        XCTAssertTrue(vm.adGuardStatsUnavailable)
        XCTAssertNil(vm.adGuardErrorMessage)
        XCTAssertTrue(vm.adGuardConfig.enabled)
    }

    // MARK: - 3. Tailscale & ZeroTier Flows + Validators

    func testTailscaleLoadAuthURLAndLogout() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "tailscale.get_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                    "enabled": true,
                    "wan_enabled": false,
                    "lan_enabled": true,
                    "run_exit_node": false,
                    "masq": false,
                    "lan_ip": "192.168.8.0/24"
                ])
            case "tailscale.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                    "status": 1,
                    "dns": ["100.100.100.100"]
                ])
            case "tailscale.get_exit_node_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: "[]")
            case "tailscale.get_auth_url":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                    "auth_url": "https://login.tailscale.com/a/abc123"
                ])
            case "tailscale.logout":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            }
        }

        let vm = ApplicationsViewModel(rpcClient: client, toastManager: ToastManager(), timing: .zeroForTest)
        await vm.loadTailscale()

        XCTAssertTrue(vm.hasLoadedTailscale)
        XCTAssertTrue(vm.tailscaleConfig.enabled)
        XCTAssertEqual(vm.tailscaleStatus.connectionState, .needAuth)
        XCTAssertTrue(vm.tailscaleExitNodes.isEmpty)

        let url = await vm.fetchTailscaleAuthURL()
        XCTAssertEqual(url, "https://login.tailscale.com/a/abc123")
        XCTAssertEqual(recorder.calls(for: "tailscale.get_auth_url").first?.timeoutInterval, 30)

        let loggedOut = await vm.logoutTailscale()
        XCTAssertTrue(loggedOut)
        XCTAssertEqual(recorder.calls(for: "tailscale.logout").count, 1)
    }

    func testZeroTier16HexValidationAndSave() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "zerotier.get_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                    "enabled": false,
                    "id": "",
                    "lan_enabled": false,
                    "wan_enabled": false
                ])
            case "zerotier.get_status":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: "[]")
            case "zerotier.set_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            }
        }

        let toast = ToastManager()
        let vm = ApplicationsViewModel(rpcClient: client, toastManager: toast, timing: .zeroForTest)
        await vm.loadZeroTier()
        XCTAssertNil(vm.zeroTierStatus)

        // Reject invalid lengths & non-hex characters when enabled == true
        for badID in ["", "1234", "8056c2e21c00000g", "8056c2e21c0000012"] {
            toast.dismiss()
            let saved = await vm.saveZeroTierConfig(enabled: true, networkID: badID, lanEnabled: true, wanEnabled: false)
            XCTAssertFalse(saved)
            XCTAssertEqual(toast.currentToast?.style, .error)
        }
        XCTAssertEqual(recorder.calls(for: "zerotier.set_config").count, 0)

        // Valid 16-hex ID succeeds
        let saved = await vm.saveZeroTierConfig(enabled: true, networkID: "8056c2e21c000001", lanEnabled: true, wanEnabled: false)
        XCTAssertTrue(saved)
        XCTAssertEqual(recorder.calls(for: "zerotier.set_config").count, 1)
        XCTAssertEqual(recorder.calls(for: "zerotier.set_config").first?.timeoutInterval, 30)
    }

    // MARK: - 4. Network Storage (`nas-web` vs `ksmbd`, Stopped Gracefulness, Validators, CRUD)

    func testNASStoppedStateGracefulHandlingAndStartFlow() async throws {
        let recorder = M2RPCCallRecorder()
        let running = LockedBox<Bool>(false)

        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "nas-web.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["enable": running.value ? 1 : 0])
            case "nas-web.get_disk_list":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                    "disk_number": 1,
                    "disk": [[
                        "sd_card": 0,
                        "part": [[
                            "uid": "u1",
                            "dev_name": "/dev/sda1",
                            "disk_name": "sda1",
                            "label": "USBDrive",
                            "fs_type": "ext4",
                            "free_size": 10240,
                            "total_len": 20480
                        ]]
                    ]]
                ])
            case "nas-web.start":
                running.mutate { $0 = true }
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            case "nas-web.get_proto_config":
                guard running.value else {
                    return try M2MockURLProtocol.rpcError(id: call.id, code: 1, message: "Unknown")
                }
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                    "res": [
                        ["name": "samba", "share_type": 1, "enable": 1, "wan_access": 0],
                        ["name": "webdav", "share_type": 1, "enable": 1, "port": 8081, "ssl_enable": 0, "wan_access": 0],
                        ["name": "dlna", "share_type": 2, "enable": 0, "media_dir": "/USBDrive"]
                    ]
                ])
            case "nas-web.get_user_list":
                guard running.value else {
                    return try M2MockURLProtocol.rpcError(id: call.id, code: 1, message: "Unknown")
                }
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["list": []])
            case "nas-web.get_share_list":
                guard running.value else {
                    return try M2MockURLProtocol.rpcError(id: call.id, code: 1, message: "Unknown")
                }
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["share": []])
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            }
        }

        let vm = ApplicationsViewModel(rpcClient: client, toastManager: ToastManager(), timing: .zeroForTest)
        await vm.loadNAS(module: "nas-web")

        XCTAssertTrue(vm.hasLoadedNAS)
        XCTAssertNil(vm.nasErrorMessage)
        XCTAssertFalse(vm.nasServiceRunning)
        XCTAssertEqual(vm.nasDiskCount, 1)
        XCTAssertEqual(recorder.calls(for: "nas-web.get_proto_config").count, 0)

        // Now start NAS
        let started = await vm.startNAS(module: "nas-web")
        XCTAssertTrue(started)
        XCTAssertTrue(vm.nasServiceRunning)
        XCTAssertEqual(vm.nasProtos.count, 3)
        XCTAssertEqual(recorder.calls(for: "nas-web.start").count, 1)
    }

    func testNASStoppedRPCErrorCode1MidLoadIsCaughtCleanly() async throws {
        let client = try await makeMockRPCClient { call in
            switch call.routeKey {
            case "ksmbd.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["enable": 1])
            case "ksmbd.get_disk_list":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["disk_number": 0, "disk": []])
            case "ksmbd.get_proto_config", "ksmbd.get_user_list", "ksmbd.get_share_list":
                return try M2MockURLProtocol.rpcError(id: call.id, code: 1, message: "Unknown")
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            }
        }

        let vm = ApplicationsViewModel(rpcClient: client, toastManager: ToastManager(), timing: .zeroForTest)
        await vm.loadNAS(module: "ksmbd")

        XCTAssertTrue(vm.hasLoadedNAS)
        XCTAssertNil(vm.nasErrorMessage)
        XCTAssertFalse(vm.nasServiceRunning)
    }

    func testNASValidatorsAndDynamicModuleCRUDFlows() async throws {
        // 1. Validate User & Password rules
        XCTAssertNotNil(AppsValidation.validateNASUsername("abc", adminUsername: "root", existingUsers: [], isEditing: false))
        XCTAssertNotNil(AppsValidation.validateNASUsername("ROOT", adminUsername: "root", existingUsers: [], isEditing: false))
        XCTAssertNotNil(AppsValidation.validateNASUsername("user_1", adminUsername: "root", existingUsers: [], isEditing: false))
        XCTAssertNil(AppsValidation.validateNASUsername("mediaUser1", adminUsername: "root", existingUsers: [], isEditing: false))

        XCTAssertNotNil(AppsValidation.validateNASPassword("short1A"))
        XCTAssertNotNil(AppsValidation.validateNASPassword("onlylowercasechars"))
        XCTAssertNotNil(AppsValidation.validateNASPassword("InvalidChar~1234"))
        XCTAssertNil(AppsValidation.validateNASPassword("StrongPass123!"))

        // 2. Validate Share Name rules
        let existing = [
            NASShareFlatItem(
                shareID: .int(1),
                file: "/USB/Movies",
                fileOk: true,
                proto: "samba",
                shareName: "Movies",
                isPublic: true,
                isPublicReadonly: true,
                enable: true,
                users: []
            )
        ]
        XCTAssertNotNil(AppsValidation.validateNASShareName("", proto: "samba", existingShares: existing))
        XCTAssertNil(AppsValidation.validateNASShareName("", proto: "webdav", existingShares: existing))
        XCTAssertNotNil(AppsValidation.validateNASShareName(".hidden", proto: "samba", existingShares: existing))
        XCTAssertNotNil(AppsValidation.validateNASShareName("bad]name", proto: "samba", existingShares: existing))
        XCTAssertNotNil(AppsValidation.validateNASShareName(String(repeating: "a", count: 81), proto: "samba", existingShares: existing))
        XCTAssertNotNil(AppsValidation.validateNASShareName("Movies", proto: "samba", existingShares: existing))
        XCTAssertNil(AppsValidation.validateNASShareName("Movies", proto: "samba", currentShareID: .int(1), existingShares: existing))

        // 3. Test strict port validation, dynamic module ("ksmbd"), user/share/eject CRUD
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "ksmbd.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["enable": 1])
            case "ksmbd.get_disk_list":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["disk_number": 0, "disk": []])
            case "ksmbd.get_proto_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                    "res": [
                        ["name": "samba", "share_type": 1, "enable": 1],
                        ["name": "webdav", "share_type": 1, "enable": 1, "port": 8081, "ssl_enable": 0]
                    ]
                ])
            case "ksmbd.get_user_list":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["list": []])
            case "ksmbd.get_share_list":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["share": []])
            case "ksmbd.get_file_list":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                    "files": [["n": "/USB", "have_dir": true]]
                ])
            case "ksmbd.set_proto_config":
                return try M2MockURLProtocol.apiError(id: call.id, errCode: -1, errMsg: "port occupied")
            case "ksmbd.add_share":
                return try M2MockURLProtocol.apiError(id: call.id, errCode: -2, errMsg: "limit exceeded")
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            }
        }

        let toast = ToastManager()
        let vm = ApplicationsViewModel(rpcClient: client, toastManager: toast, timing: .zeroForTest)
        await vm.loadNAS(module: "ksmbd")

        // Reject invalid WebDAV port before hitting RPC
        let badPortSaved = await vm.saveNASProtoConfig(
            module: "ksmbd",
            protos: vm.nasProtos,
            portInputs: ["webdav": "abc"]
        )
        XCTAssertFalse(badPortSaved)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertEqual(recorder.calls(for: "ksmbd.set_proto_config").count, 0)

        let outOfRangePortSaved = await vm.saveNASProtoConfig(
            module: "ksmbd",
            protos: vm.nasProtos,
            portInputs: ["webdav": "70000"]
        )
        XCTAssertFalse(outOfRangePortSaved)
        XCTAssertEqual(recorder.calls(for: "ksmbd.set_proto_config").count, 0)

        // Valid port hits RPC and handles -1 port conflict
        let conflictSaved = await vm.saveNASProtoConfig(
            module: "ksmbd",
            protos: vm.nasProtos,
            portInputs: ["webdav": "8443"]
        )
        XCTAssertFalse(conflictSaved)
        XCTAssertEqual(recorder.calls(for: "ksmbd.set_proto_config").count, 1)
        XCTAssertTrue(toast.currentToast?.message.contains("-1") == true)

        // Directory browser + user + share limit (-2) + eject
        let dirs = await vm.loadNASDirectory(module: "ksmbd", path: "")
        XCTAssertEqual(dirs.first?.n, "/USB")
        XCTAssertTrue(dirs.first?.haveDir == true)

        let addedUser = await vm.addNASUser(module: "ksmbd", name: "mediaUser1", password: "StrongPass123!")
        XCTAssertTrue(addedUser)
        XCTAssertEqual(recorder.calls(for: "ksmbd.add_user").count, 1)

        let addedShare = await vm.addNASShare(
            module: "ksmbd",
            params: NASAddShareParams(
                file: "/USB",
                proto: "samba",
                shareName: "Media",
                publicAccess: 1,
                publicReadonly: 1,
                users: nil
            )
        )
        XCTAssertFalse(addedShare)
        XCTAssertTrue(toast.currentToast?.message.contains("-2") == true)

        let ejected = await vm.ejectNASDisk(module: "ksmbd", devName: "/dev/sda1")
        XCTAssertTrue(ejected)
        XCTAssertEqual(recorder.calls(for: "ksmbd.eject_disk").first?.timeoutInterval, 20)
        XCTAssertTrue(vm.nasDirectoryCache.isEmpty, "ejectNASDisk must invalidate cached directories")
    }

    // MARK: - 5. M3b Remediation Regression Tests

    func testAppsFlexibleIntAndIDRejectFractionalAndOverflowValues() {
        let invalidInputs = [
            "12.5",
            #""12.5""#,
            "-9223372036854775809.0",
            #""-9223372036854775809.0""#,
            "9223372036854775808.0",
            #""9223372036854775808.0""#,
            #""12abc""#,
            #""0x10""#,
            "true",
            "null"
        ]
        for json in invalidInputs {
            XCTAssertThrowsError(
                try JSONDecoder().decode(AppsFlexibleInt.self, from: Data(json.utf8)),
                "AppsFlexibleInt should reject \(json)"
            )
        }

        for json in ["12.5", "-9223372036854775809.0", "9223372036854775808.0", "true", "null"] {
            XCTAssertThrowsError(
                try JSONDecoder().decode(AppsFlexibleID.self, from: Data(json.utf8)),
                "AppsFlexibleID should reject \(json)"
            )
        }

        XCTAssertEqual(try JSONDecoder().decode(AppsFlexibleInt.self, from: Data("12.0".utf8)).value, 12)
        XCTAssertEqual(try JSONDecoder().decode(AppsFlexibleInt.self, from: Data(#""12.0""#.utf8)).value, 12)
        XCTAssertEqual(try JSONDecoder().decode(AppsFlexibleInt.self, from: Data("-9223372036854775808.0".utf8)).value, Int.min)
        XCTAssertEqual(try JSONDecoder().decode(AppsFlexibleInt.self, from: Data("9223372036854775807.0".utf8)).value, Int.max)
        XCTAssertEqual(try JSONDecoder().decode(AppsFlexibleID.self, from: Data("12.0".utf8)), .int(12))
        XCTAssertEqual(try JSONDecoder().decode(AppsFlexibleID.self, from: Data(#""share_1""#.utf8)), .string("share_1"))
    }

    func testNASDiskItemEmptyPartitionsProduceDistinctIDs() throws {
        let json = #"{"disk_number":2,"disk":[{"sd_card":0,"part":[]},{"sd_card":1,"part":[]}]}"#
        let decoded = try JSONDecoder().decode(NASDiskListResponse.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.disk.count, 2)
        XCTAssertFalse(decoded.disk[0].id.isEmpty)
        XCTAssertFalse(decoded.disk[1].id.isEmpty)
        XCTAssertNotEqual(decoded.disk[0].id, decoded.disk[1].id)
        XCTAssertNotEqual(decoded.disk[0], decoded.disk[1])
    }

    func testCrossProtocolShareNameValidationAndAvailableProtocolsAndDirectoryCache() async throws {
        // Non-samba protocols must allow shareName values that would fail Samba rules.
        XCTAssertNil(AppsValidation.validateNASShareName(".hidden", proto: "webdav", existingShares: []))
        XCTAssertNil(AppsValidation.validateNASShareName("bad]name", proto: "WebDAV", existingShares: []))
        XCTAssertNotNil(AppsValidation.validateNASShareName(".hidden", proto: "samba", existingShares: []))

        // availableProtocols must return empty (no duplicate fallback) when all protocols are already shared.
        let supported = [
            NASProtoConfigItem(name: "samba", shareType: 1, enable: true),
            NASProtoConfigItem(name: "webdav", shareType: 1, enable: true, port: 8081)
        ]
        let existing = [
            NASShareItem(
                shareID: .int(1),
                n: "/USB/Media",
                protos: [
                    NASShareProtoItem(name: "samba", shareName: "Media"),
                    NASShareProtoItem(name: "webdav")
                ]
            )
        ]
        let remaining = NASShareSelectionLogic.availableProtocols(
            supported: supported,
            existingShares: existing,
            selectedPath: "/USB/Media",
            isEditing: false
        )
        XCTAssertTrue(remaining.isEmpty)

        // Verify loadNAS extracts bare hostname for nasRouterHost and invalidates nasDirectoryCache.
        let creds = RouterCredentials(host: "https://192.168.8.1:443", useHTTPS: true, username: "root", password: "pw")
        let client = try await makeMockRPCClient(credentials: creds) { call in
            switch call.routeKey {
            case "nas-web.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["enable": 1])
            case "nas-web.get_disk_list":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["disk_number": 0, "disk": []])
            case "nas-web.get_proto_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                    "res": [
                        ["name": "samba", "share_type": 1, "enable": 1],
                        ["name": "webdav", "share_type": 1, "enable": 1, "port": 8081, "ssl_enable": 0]
                    ]
                ])
            case "nas-web.get_user_list":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["list": []])
            case "nas-web.get_share_list":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["share": []])
            case "nas-web.get_file_list":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["files": [["n": "/USB", "have_dir": true]]])
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            }
        }

        let vm = ApplicationsViewModel(rpcClient: client, toastManager: ToastManager(), timing: .zeroForTest)
        _ = await vm.loadNASDirectory(module: "nas-web", path: "/USB")
        XCTAssertFalse(vm.nasDirectoryCache.isEmpty)

        await vm.loadNAS(module: "nas-web")
        XCTAssertEqual(vm.nasRouterHost, "192.168.8.1")
        XCTAssertTrue(vm.nasDirectoryCache.isEmpty)

        let sambaShare = NASShareFlatItem(
            shareID: .int(1),
            file: "/USB/Movies",
            fileOk: true,
            proto: "samba",
            shareName: "Movies",
            isPublic: true,
            isPublicReadonly: true,
            enable: true,
            users: []
        )
        let sambaLinks = NASShareSelectionLogic.shareLinks(for: sambaShare, host: vm.nasRouterHost, webDAVProto: nil)
        XCTAssertEqual(sambaLinks.first?.url, "smb://192.168.8.1/Movies")

        let webdavShare = NASShareFlatItem(
            shareID: .int(2),
            file: "/USB/Docs",
            fileOk: true,
            proto: "webdav",
            shareName: "",
            isPublic: true,
            isPublicReadonly: true,
            enable: true,
            users: []
        )
        let webdavProto = NASProtoConfigItem(name: "webdav", shareType: 1, enable: true, port: 8081, sslEnable: false)
        let webdavLinks = NASShareSelectionLogic.shareLinks(for: webdavShare, host: vm.nasRouterHost, webDAVProto: webdavProto)
        XCTAssertEqual(webdavLinks.first?.url, "http://192.168.8.1:8081/USB/Docs")
    }

    func testWebDAVBrowserBlockedPortsEnforcedInSaveNASProtoConfig() async throws {
        XCTAssertNotNil(AppsValidation.validateWebDAVPort(22, enabled: true))
        XCTAssertNil(AppsValidation.validateWebDAVPort(22, enabled: false))
        XCTAssertNil(AppsValidation.validateWebDAVPort(8081, enabled: true))

        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            if call.routeKey == "nas-web.get_proto_config" {
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                    "res": [["name": "webdav", "share_type": 1, "enable": 1, "port": 8081, "ssl_enable": 0]]
                ])
            }
            return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
        }

        let toast = ToastManager()
        let vm = ApplicationsViewModel(rpcClient: client, toastManager: toast, timing: .zeroForTest)
        let enabledWebDAV = [NASProtoConfigItem(name: "webdav", shareType: 1, enable: true, port: 8081, sslEnable: false)]

        let blockedSaved = await vm.saveNASProtoConfig(
            module: "nas-web",
            protos: enabledWebDAV,
            portInputs: ["webdav": "22"]
        )
        XCTAssertFalse(blockedSaved)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertEqual(recorder.calls(for: "nas-web.set_proto_config").count, 0)

        let disabledWebDAV = [NASProtoConfigItem(name: "webdav", shareType: 1, enable: false, port: 22, sslEnable: false)]
        let disabledSaved = await vm.saveNASProtoConfig(
            module: "nas-web",
            protos: disabledWebDAV,
            portInputs: ["webdav": "22"]
        )
        XCTAssertTrue(disabledSaved)
        XCTAssertEqual(recorder.calls(for: "nas-web.set_proto_config").count, 1)
    }

    func testAdGuardErrCode1IncrementsSyncTokenEvenWhenConfigUnchanged() async throws {
        let client = try await makeMockRPCClient { call in
            switch call.routeKey {
            case "adguardhome.get_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [
                    "enabled": false,
                    "dns_enabled": false,
                    "override_vpn": false,
                    "dns": ["1.1.1.1"]
                ])
            case "adguardhome.set_config":
                return try M2MockURLProtocol.apiError(id: call.id, errCode: 1, errMsg: "err")
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            }
        }

        let toast = ToastManager()
        let vm = ApplicationsViewModel(rpcClient: client, toastManager: toast, timing: .zeroForTest)
        await vm.loadAdGuardHome()
        let tokenBefore = vm.adGuardConfigSyncToken
        let configBefore = vm.adGuardConfig

        let saved = await vm.saveAdGuardHomeConfig(enabled: true, dnsEnabled: true, overrideVPN: false)
        XCTAssertFalse(saved)
        XCTAssertNil(toast.currentToast)
        XCTAssertEqual(vm.adGuardConfig, configBefore)
        XCTAssertGreaterThan(vm.adGuardConfigSyncToken, tokenBefore)
    }

    func testTailscaleFormStatePreservesLoadedConfigAndFilteredSelection() {
        let nodes = [
            TailscaleExitNodeItem(ip: "100.64.0.10", location: "Tokyo", provider: nil),
            TailscaleExitNodeItem(ip: "100.64.0.20", location: "London", provider: "mullvad")
        ]
        let savedConfig = TailscaleConfig(
            enabled: true,
            wanEnabled: false,
            lanEnabled: false,
            runExitNode: false,
            masq: false,
            lanIP: "192.168.8.0/24",
            exitNodeIP: "100.64.0.10"
        )

        var form = TailscaleFormState()
        form.sync(from: savedConfig)

        XCTAssertTrue(form.manualExitNode)
        XCTAssertEqual(form.selectedExitNodeIP, "100.64.0.10")
        XCTAssertFalse(form.wanEnabled)
        XCTAssertFalse(form.lanEnabled)
        XCTAssertFalse(form.masq)
        XCTAssertFalse(form.hasUnsavedChanges(comparedTo: savedConfig))

        // Filtering out Tokyo must still keep selectedExitNodeIP present in displayedExitNodes.
        let displayed = form.displayedExitNodes(from: nodes, filter: "London")
        XCTAssertTrue(displayed.contains(where: { $0.ip == "100.64.0.10" }))
        XCTAssertTrue(displayed.contains(where: { $0.ip == "100.64.0.20" }))

        // Explicit user selection applies convenience defaults.
        form.selectExitNode("100.64.0.20", exitNodes: nodes)
        XCTAssertTrue(form.wanEnabled)
        XCTAssertTrue(form.masq)
        XCTAssertTrue(form.hasUnsavedChanges(comparedTo: savedConfig))
    }

    func testPollingCancellationMidRefreshAndApplyDelayDoesNotLeakPolls() async throws {
        let statsCount = LockedBox<Int>(0)
        let tsStatusCount = LockedBox<Int>(0)
        let ztStatusCount = LockedBox<Int>(0)
        let nasDiskCount = LockedBox<Int>(0)
        let gateSemaphore = LockedBox<DispatchSemaphore?>(nil)
        let reachedSemaphore = LockedBox<DispatchSemaphore?>(nil)

        let session = makeCustomAppsSession { request in
            let url = try XCTUnwrap(request.url)
            if url.path == "/rpc" {
                let call = try M2MockURLProtocol.parseRPCCall(from: request)
                switch call.topLevelMethod {
                case "challenge":
                    return try M2MockURLProtocol.jsonResult(
                        id: call.id,
                        result: ["alg": 1, "salt": "12345678", "hash-method": "sha256", "nonce": "nonce"],
                        url: url
                    )
                case "login":
                    return try M2MockURLProtocol.jsonResult(id: call.id, result: ["sid": "sid-poll-test"], url: url)
                default:
                    switch call.routeKey {
                    case "adguardhome.get_config":
                        return try M2MockURLProtocol.jsonResult(
                            id: call.id,
                            result: ["enabled": true, "dns_enabled": true, "override_vpn": false, "dns": []],
                            url: url
                        )
                    case "tailscale.get_config":
                        return try M2MockURLProtocol.jsonResult(
                            id: call.id,
                            result: ["enabled": true, "wan_enabled": false, "lan_enabled": true, "run_exit_node": false, "masq": false],
                            url: url
                        )
                    case "tailscale.get_status":
                        tsStatusCount.mutate { $0 += 1 }
                        if let reached = reachedSemaphore.value, let gate = gateSemaphore.value {
                            reached.signal()
                            _ = gate.wait(timeout: .now() + 2)
                        }
                        return try M2MockURLProtocol.jsonResult(id: call.id, result: ["status": 3, "dns": []], url: url)
                    case "tailscale.get_exit_node_list":
                        return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: "[]", url: url)
                    case "zerotier.get_config":
                        return try M2MockURLProtocol.jsonResult(
                            id: call.id,
                            result: ["enabled": true, "id": "8056c2e21c000001", "lan_enabled": true, "wan_enabled": false],
                            url: url
                        )
                    case "zerotier.get_status":
                        ztStatusCount.mutate { $0 += 1 }
                        if let reached = reachedSemaphore.value, let gate = gateSemaphore.value {
                            reached.signal()
                            _ = gate.wait(timeout: .now() + 2)
                        }
                        return try M2MockURLProtocol.jsonResult(id: call.id, result: ["status": 0, "zerotier_ip": "10.0.0.1/24"], url: url)
                    case "nas-web.get_status":
                        return try M2MockURLProtocol.jsonResult(id: call.id, result: ["enable": 1], url: url)
                    case "nas-web.get_disk_list":
                        nasDiskCount.mutate { $0 += 1 }
                        return try M2MockURLProtocol.jsonResult(id: call.id, result: ["disk_number": 0, "disk": []], url: url)
                    case "nas-web.get_proto_config":
                        if let reached = reachedSemaphore.value, let gate = gateSemaphore.value {
                            reached.signal()
                            _ = gate.wait(timeout: .now() + 2)
                        }
                        return try M2MockURLProtocol.jsonResult(id: call.id, result: ["res": []], url: url)
                    case "nas-web.get_user_list":
                        return try M2MockURLProtocol.jsonResult(id: call.id, result: ["list": []], url: url)
                    case "nas-web.get_share_list":
                        return try M2MockURLProtocol.jsonResult(id: call.id, result: ["share": []], url: url)
                    default:
                        return try M2MockURLProtocol.jsonResult(id: call.id, result: [:], url: url)
                    }
                }
            }

            if url.path == "/control/stats_info" {
                statsCount.mutate { $0 += 1 }
                if let reached = reachedSemaphore.value,
                   let gate = gateSemaphore.value {
                    reached.signal()
                    _ = gate.wait(timeout: .now() + 2)
                }
                let resp = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
                return (resp, Data(#"{"interval":1}"#.utf8))
            }
            let resp = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (resp, Data(#"{"time_units":"hours","num_dns_queries":0,"num_blocked_filtering":0,"num_replaced_safebrowsing":0,"num_replaced_safesearch":0,"num_replaced_parental":0,"avg_processing_time":0}"#.utf8))
        }

        let client = RPCClient(session: session)
        _ = try await client.login(credentials: RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "pw"))
        let fastTiming = ApplicationsViewModel.TimingConfiguration(
            adGuardPollInterval: .milliseconds(25),
            tailscalePollInterval: .milliseconds(25),
            zeroTierPollInterval: .milliseconds(25),
            nasDiskPollInterval: .milliseconds(25),
            adGuardApplyDelay: .milliseconds(60),
            tailscaleApplyDelay: .milliseconds(60),
            zeroTierApplyDelay: .milliseconds(60),
            nasStartDelay: .milliseconds(60)
        )
        let vm = ApplicationsViewModel(rpcClient: client, toastManager: ToastManager(), timing: fastTiming)

        // 1. AdGuard mid-refresh cancellation + stopAdGuardPolling()
        let adgReached = DispatchSemaphore(value: 0)
        let adgGate = DispatchSemaphore(value: 0)
        reachedSemaphore.mutate { $0 = adgReached }
        gateSemaphore.mutate { $0 = adgGate }
        let adgLoadTask = Task { await vm.loadAdGuardHome() }
        await waitSemaphore(adgReached)
        adgLoadTask.cancel()
        vm.stopAdGuardPolling()
        adgGate.signal()
        await adgLoadTask.value
        reachedSemaphore.mutate { $0 = nil }
        gateSemaphore.mutate { $0 = nil }
        let statsAfterStop = statsCount.value
        try await Task.sleep(for: .milliseconds(90))
        XCTAssertEqual(statsCount.value, statsAfterStop, "AdGuard polling leaked after cancellation")

        // 2. Tailscale mid-refresh cancellation + stopTailscalePolling()
        let tsReached = DispatchSemaphore(value: 0)
        let tsGate = DispatchSemaphore(value: 0)
        reachedSemaphore.mutate { $0 = tsReached }
        gateSemaphore.mutate { $0 = tsGate }
        let tsLoadTask = Task { await vm.loadTailscale() }
        await waitSemaphore(tsReached)
        tsLoadTask.cancel()
        vm.stopTailscalePolling()
        tsGate.signal()
        await tsLoadTask.value
        reachedSemaphore.mutate { $0 = nil }
        gateSemaphore.mutate { $0 = nil }
        let tsAfterStop = tsStatusCount.value
        try await Task.sleep(for: .milliseconds(90))
        XCTAssertEqual(tsStatusCount.value, tsAfterStop, "Tailscale polling leaked after cancellation")

        // 3. ZeroTier mid-refresh cancellation + stopZeroTierPolling()
        let ztReached = DispatchSemaphore(value: 0)
        let ztGate = DispatchSemaphore(value: 0)
        reachedSemaphore.mutate { $0 = ztReached }
        gateSemaphore.mutate { $0 = ztGate }
        let ztLoadTask = Task { await vm.loadZeroTier() }
        await waitSemaphore(ztReached)
        ztLoadTask.cancel()
        vm.stopZeroTierPolling()
        ztGate.signal()
        await ztLoadTask.value
        reachedSemaphore.mutate { $0 = nil }
        gateSemaphore.mutate { $0 = nil }
        let ztAfterStop = ztStatusCount.value
        try await Task.sleep(for: .milliseconds(90))
        XCTAssertEqual(ztStatusCount.value, ztAfterStop, "ZeroTier polling leaked after cancellation")

        // 4. NAS mid-load cancellation + stopNASDiskPolling()
        let nasReached = DispatchSemaphore(value: 0)
        let nasGate = DispatchSemaphore(value: 0)
        reachedSemaphore.mutate { $0 = nasReached }
        gateSemaphore.mutate { $0 = nasGate }
        let nasLoadTask = Task { await vm.loadNAS(module: "nas-web") }
        await waitSemaphore(nasReached)
        nasLoadTask.cancel()
        vm.stopNASDiskPolling()
        nasGate.signal()
        await nasLoadTask.value
        reachedSemaphore.mutate { $0 = nil }
        gateSemaphore.mutate { $0 = nil }
        let nasAfterStop = nasDiskCount.value
        try await Task.sleep(for: .milliseconds(90))
        XCTAssertEqual(nasDiskCount.value, nasAfterStop, "NAS disk polling leaked after cancellation")

        // 5. Delayed post-save applyDelay must NOT restart polling after stop*Polling()
        let saveAdgTask = Task {
            await vm.saveAdGuardHomeConfig(enabled: true, dnsEnabled: true, overrideVPN: false)
        }
        try await Task.sleep(for: .milliseconds(20))
        vm.stopAdGuardPolling()
        _ = await saveAdgTask.value
        let statsAfterDelayedSave = statsCount.value
        try await Task.sleep(for: .milliseconds(90))
        XCTAssertEqual(statsCount.value, statsAfterDelayedSave, "Delayed post-save refresh leaked AdGuard polling after stop")

        let saveTSTask = Task {
            await vm.saveTailscaleConfig(TailscaleSetConfigParams(enabled: true))
        }
        try await Task.sleep(for: .milliseconds(20))
        vm.stopTailscalePolling()
        _ = await saveTSTask.value
        let tsAfterDelayedSave = tsStatusCount.value
        try await Task.sleep(for: .milliseconds(90))
        XCTAssertEqual(tsStatusCount.value, tsAfterDelayedSave, "Delayed post-save refresh leaked Tailscale polling after stop")

        let saveZTTask = Task {
            await vm.saveZeroTierConfig(enabled: true, networkID: "8056c2e21c000001", lanEnabled: true, wanEnabled: false)
        }
        try await Task.sleep(for: .milliseconds(20))
        vm.stopZeroTierPolling()
        _ = await saveZTTask.value
        let ztAfterDelayedSave = ztStatusCount.value
        try await Task.sleep(for: .milliseconds(90))
        XCTAssertEqual(ztStatusCount.value, ztAfterDelayedSave, "Delayed post-save refresh leaked ZeroTier polling after stop")
    }

    private func waitSemaphore(_ semaphore: DispatchSemaphore) async {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                _ = semaphore.wait(timeout: .now() + 2)
                continuation.resume()
            }
        }
    }

    // MARK: - Custom URLProtocol Session Helper

    private func makeCustomAppsSession(
        handler: @escaping @Sendable (URLRequest) throws -> (HTTPURLResponse, Data)
    ) -> URLSession {
        AppsMockHTTPProtocol.setHandler(handler)
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [AppsMockHTTPProtocol.self]
        config.httpShouldSetCookies = false
        config.httpCookieAcceptPolicy = .never
        return URLSession(configuration: config)
    }
}

private extension ApplicationsViewModel.TimingConfiguration {
    static let zeroForTest = ApplicationsViewModel.TimingConfiguration(
        adGuardPollInterval: .seconds(60),
        tailscalePollInterval: .seconds(60),
        zeroTierPollInterval: .seconds(60),
        nasDiskPollInterval: .seconds(60),
        adGuardApplyDelay: .zero,
        tailscaleApplyDelay: .zero,
        zeroTierApplyDelay: .zero,
        nasStartDelay: .zero
    )
}

private final class LockedBox<T: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: T

    init(_ initial: T) {
        self.storage = initial
    }

    var value: T {
        lock.lock()
        defer { lock.unlock() }
        return storage
    }

    func mutate(_ transform: (inout T) -> Void) {
        lock.lock()
        transform(&storage)
        lock.unlock()
    }
}

private final class AppsMockHTTPProtocol: URLProtocol, @unchecked Sendable {
    private static let lock = NSLock()
    private nonisolated(unsafe) static var handler: (@Sendable (URLRequest) throws -> (HTTPURLResponse, Data))?
    private let stateLock = NSLock()
    private var cancelled = false

    static func setHandler(_ newHandler: (@Sendable (URLRequest) throws -> (HTTPURLResponse, Data))?) {
        lock.lock()
        handler = newHandler
        lock.unlock()
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        Self.lock.lock()
        let current = Self.handler
        Self.lock.unlock()

        guard let current else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        let req = request
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            self.stateLock.lock()
            let cancelledBeforeStart = self.cancelled
            self.stateLock.unlock()
            guard !cancelledBeforeStart else { return }
            do {
                let (response, data) = try current(req)
                self.stateLock.lock()
                let isCancelled = self.cancelled
                self.stateLock.unlock()
                guard !isCancelled else { return }
                self.client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
                self.client?.urlProtocol(self, didLoad: data)
                self.client?.urlProtocolDidFinishLoading(self)
            } catch {
                self.stateLock.lock()
                let isCancelled = self.cancelled
                self.stateLock.unlock()
                guard !isCancelled else { return }
                self.client?.urlProtocol(self, didFailWithError: error)
            }
        }
    }

    override func stopLoading() {
        stateLock.lock()
        cancelled = true
        stateLock.unlock()
    }
}
