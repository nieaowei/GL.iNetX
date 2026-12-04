import Foundation
import XCTest
@testable import GL_iNetX

@MainActor
final class T1_AuthAndCoreTests: XCTestCase {
    // MARK: - Feature #1: Challenge-Response Login & Session (T1-01-A..E)

    func test_T1_01_A_challengeLoginSHA256Alg5() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (client, _) = harness.makeClient()

        let expectedHash = try UnixCrypt.loginHash(
            username: "root",
            password: "goodpassword",
            alg: harness.challengeAlg,
            salt: harness.challengeSalt,
            nonce: harness.challengeNonce,
            hashMethod: harness.challengeHashMethod
        )
        let cryptStr = try UnixCrypt.crypt(password: "goodpassword", alg: 5, salt: harness.challengeSalt)
        XCTAssertTrue(cryptStr.hasPrefix("$5$"))

        let creds = RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword")
        let sid = try await client.login(credentials: creds)

        XCTAssertFalse(sid.isEmpty)
        let currentSID = await client.currentSID
        XCTAssertEqual(currentSID, sid)
        XCTAssertEqual(harness.loginCount, 1)

        let loginCall = try XCTUnwrap(harness.recordedRPCCalls.first(where: { $0.topLevelMethod == "login" }))
        XCTAssertEqual(loginCall.paramsDictionary()["username"] as? String, "root")
        XCTAssertEqual(loginCall.paramsDictionary()["hash"] as? String, expectedHash)
    }

    func test_T1_01_B_loginAdminTokenCookieFallback() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.omitLoginSIDUseCookie = true
        let (client, _) = harness.makeClient()

        let creds = RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword")
        let sid = try await client.login(credentials: creds)

        XCTAssertFalse(sid.isEmpty)
        XCTAssertEqual(sid, harness.lastIssuedSID)
        let currentSID = await client.currentSID
        XCTAssertEqual(currentSID, sid)
        XCTAssertEqual(harness.loginCount, 1)

        let info = try await client.getSystemInfo()
        XCTAssertEqual(info.model, "mt3600be")
    }

    func test_T1_01_C_callVoidNullAndEmptyShapesDecoding() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()

        harness.injectRawJSON(for: "system.reboot", data: MT3600BEFixtures.data("null"))
        try await client.callVoid(module: "system", method: "reboot")

        harness.injectRawJSON(for: "system.set_usb_config", data: MT3600BEFixtures.data("{}"))
        try await client.callVoid(module: "system", method: "set_usb_config")

        harness.injectRawJSON(for: "led.set_config", data: MT3600BEFixtures.data("[]"))
        try await client.callVoid(module: "led", method: "set_config")

        let decodedEmptyObj = try JSONDecoder().decode(EmptyRPCResult.self, from: Data("{}".utf8))
        let decodedEmptyArr = try JSONDecoder().decode(EmptyRPCResult.self, from: Data("[]".utf8))
        XCTAssertEqual(decodedEmptyObj, EmptyRPCResult.nullResultValue)
        XCTAssertEqual(decodedEmptyArr, EmptyRPCResult.nullResultValue)

        // Verify live finding #14: raw top-level `alive` returns `result: null`
        let session = harness.makeSession()
        let currentSID = await client.currentSID
        let sid = try XCTUnwrap(currentSID)
        var req = URLRequest(url: try XCTUnwrap(URL(string: "http://192.168.8.1/rpc")))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: [
            "jsonrpc": "2.0",
            "id": 130,
            "method": "alive",
            "params": ["sid": sid]
        ])
        let (aliveData, aliveResp) = try await session.data(for: req)
        XCTAssertEqual((aliveResp as? HTTPURLResponse)?.statusCode, 200)
        let aliveObj = try XCTUnwrap(try JSONSerialization.jsonObject(with: aliveData) as? [String: Any])
        XCTAssertTrue(aliveObj["result"] is NSNull)
    }

    func test_T1_01_D_disconnectClearsSIDAndRequiresFreshLogin() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (client, _) = harness.makeClient()
        let store = MockCredentialsStore()
        let appVM = RouterAppViewModel(rpcClient: client, keychain: store, toastManager: ToastManager())

        appVM.host = "192.168.8.1"
        appVM.useHTTPS = false
        appVM.username = "root"
        appVM.password = "goodpassword"
        await appVM.connectAndSave(persistToKeychain: true)

        XCTAssertEqual(appVM.connectionState, .connected)
        XCTAssertNotNil(appVM.overview)
        XCTAssertEqual(harness.loginCount, 1)
        let firstSID = await client.currentSID
        XCTAssertNotNil(firstSID)

        await appVM.disconnect()
        XCTAssertEqual(appVM.connectionState, .disconnected)
        XCTAssertNil(appVM.overview)
        XCTAssertNil(appVM.systemInfo)
        let clearedSID = await client.currentSID
        XCTAssertNil(clearedSID)

        // Verify raw top-level `logout` returns `result: null` and invalidates SID
        let session = harness.makeSession()
        var logoutReq = URLRequest(url: try XCTUnwrap(URL(string: "http://192.168.8.1/rpc")))
        logoutReq.httpMethod = "POST"
        logoutReq.setValue("application/json", forHTTPHeaderField: "Content-Type")
        logoutReq.httpBody = try JSONSerialization.data(withJSONObject: [
            "jsonrpc": "2.0",
            "id": 131,
            "method": "logout",
            "params": ["sid": firstSID ?? ""]
        ])
        let (logoutData, _) = try await session.data(for: logoutReq)
        let logoutObj = try XCTUnwrap(try JSONSerialization.jsonObject(with: logoutData) as? [String: Any])
        XCTAssertTrue(logoutObj["result"] is NSNull)

        let info = try await client.getSystemInfo()
        XCTAssertEqual(info.model, "mt3600be")
        XCTAssertEqual(harness.loginCount, 2)
        let newSID = await client.currentSID
        XCTAssertNotNil(newSID)
        XCTAssertNotEqual(newSID, firstSID)
    }

    func test_T1_01_E_httpToHTTPS302PreservesPOSTLogin() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.simulateHTTPToHTTPSRedirect = true
        let (client, _) = harness.makeClient(useLANTrustDelegate: true)

        let creds = RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword")
        let sid = try await client.login(credentials: creds)

        XCTAssertFalse(sid.isEmpty)
        XCTAssertEqual(harness.loginCount, 1)

        let httpRPCs = harness.recordedHTTPRequests.filter { $0.path == "/rpc" }
        XCTAssertTrue(httpRPCs.contains { $0.scheme == "http" && $0.method == "POST" })
        XCTAssertTrue(httpRPCs.contains { $0.scheme == "https" && $0.method == "POST" })
        XCTAssertFalse(httpRPCs.contains { $0.method == "GET" })
    }

    // MARK: - Feature #2: Global Init & Menu Discovery (T1-02-A..E)

    func test_T1_02_A_preAuthCheckInitialized() async throws {
        struct UICheckTimeInfo: Decodable, Sendable {
            let apiExtra: Int
            let reboot: Int
            let `init`: Int
            let upgrade: Int

            enum CodingKeys: String, CodingKey {
                case apiExtra = "api_extra"
                case reboot
                case `init`
                case upgrade
            }
        }
        struct UICheckInitializedPayload: Decodable, Sendable {
            let firmwareCategory: String
            let model: String
            let initialized: Bool
            let timeInfo: UICheckTimeInfo

            enum CodingKeys: String, CodingKey {
                case firmwareCategory = "firmware_category"
                case model
                case initialized
                case timeInfo = "time_info"
            }
        }

        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (client, _) = harness.makeClient()
        await client.configure(credentials: RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: ""))

        let resp: UICheckInitializedPayload = try await client.call(module: "ui", method: "check_initialized")
        XCTAssertEqual(resp.firmwareCategory, "2c")
        XCTAssertEqual(resp.timeInfo.apiExtra, 15)
        XCTAssertEqual(resp.model, "mt3600be")
        XCTAssertTrue(resp.initialized)
        XCTAssertEqual(harness.loginCount, 0)
        XCTAssertEqual(harness.rpcCalls(for: "ui.check_initialized").first?.sid, "")
    }

    func test_T1_02_B_systemGetInfoCapabilityFlags() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()

        let info = try await client.getSystemInfo()
        XCTAssertEqual(info.model, "mt3600be")
        XCTAssertEqual(info.countryCode, "CN")
        XCTAssertEqual(info.firmwareCategory, "2c")
        XCTAssertEqual(info.switchableWanPorts, 2)
        XCTAssertEqual(info.hardwareFeature?.fan, true)
        XCTAssertEqual(info.hardwareFeature?.lcdSched, false)
        XCTAssertEqual(info.hardwareFeature?.switchButton, "gpio-465")
        XCTAssertEqual(info.softwareFeature?.ksmbd, false)
        XCTAssertEqual(info.softwareFeature?.nas, true)
        XCTAssertEqual(info.softwareFeature?.mlo, true)
        XCTAssertEqual(info.softwareFeature?.passthrough, false)
        XCTAssertEqual(info.softwareFeature?.bark, false)
        XCTAssertEqual(info.nasModuleName, "nas-web")
        XCTAssertTrue(info.supportsFan)
        XCTAssertFalse(info.supportsLCDSchedule)
        XCTAssertTrue(info.supportsMLO)
        XCTAssertFalse(info.supportsPassthrough)
        XCTAssertFalse(info.supportsBark)
    }

    func test_T1_02_C_cnNonCensorshipMenuVisibility() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (client, _) = harness.makeClient()
        let appVM = RouterAppViewModel(rpcClient: client, keychain: MockCredentialsStore(), toastManager: ToastManager())

        appVM.host = "192.168.8.1"
        appVM.username = "root"
        appVM.password = "goodpassword"
        await appVM.connectAndSave(persistToKeychain: false)

        XCTAssertEqual(appVM.systemInfo?.countryCode, "CN")
        let vpnDests = appVM.visibleDestinations(for: .vpn)
        XCTAssertTrue(vpnDests.contains(.vpnDashboard))
        XCTAssertTrue(vpnDests.contains(.vpnClient))
        XCTAssertTrue(vpnDests.contains(.wireGuardServer))
        XCTAssertTrue(vpnDests.contains(.openVPNServer))
        XCTAssertTrue(vpnDests.contains(.tor))

        let appDests = appVM.visibleDestinations(for: .applications)
        XCTAssertTrue(appDests.contains(.adGuardHome))
        XCTAssertTrue(appDests.contains(.dynamicDNS))
        XCTAssertEqual(appVM.storageModuleName, "nas-web")

        let allVisible = SidebarCategory.allCases.flatMap { appVM.visibleDestinations(for: $0) }
        let sdkViews = allVisible.compactMap { dest -> String? in
            if case .sdk4Plugin(let entry) = dest { return entry.view }
            return nil
        }
        XCTAssertFalse(sdkViews.contains("bark"))
        XCTAssertFalse(sdkViews.contains("goodpas"))
        XCTAssertFalse(NetworkModeOption.availableModes(for: appVM.systemInfo).contains(.passthrough))
    }

    func test_T1_02_D_sevenSidebarCategoriesAndSDK4Discovery() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (client, _) = harness.makeClient()
        let appVM = RouterAppViewModel(rpcClient: client, keychain: MockCredentialsStore(), toastManager: ToastManager())

        appVM.host = "192.168.8.1"
        appVM.username = "root"
        appVM.password = "goodpassword"
        await appVM.connectAndSave(persistToKeychain: false)

        XCTAssertEqual(SidebarCategory.allCases.count, 7)
        XCTAssertEqual(appVM.installedSDK4Plugins.map(\.view), ["momo", "avahi-daemon", "udp-discovery-relay"])

        let appDests = appVM.visibleDestinations(for: .applications)
        let sdk4Entries = appDests.compactMap { dest -> UIMenuEntry? in
            if case .sdk4Plugin(let entry) = dest { return entry }
            return nil
        }
        XCTAssertEqual(sdk4Entries.count, 3)
        XCTAssertEqual(sdk4Entries.first(where: { $0.view == "avahi-daemon" })?.displayTitle, "Avahi mDNS")
    }

    func test_T1_02_E_systemGetStatusAndLoadSnapshot() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let (client, _) = harness.makeClient()
        let appVM = RouterAppViewModel(rpcClient: client, keychain: MockCredentialsStore(), toastManager: ToastManager())

        appVM.host = "192.168.8.1"
        appVM.username = "root"
        appVM.password = "goodpassword"
        await appVM.connectAndSave(persistToKeychain: false)

        let overview = try XCTUnwrap(appVM.overview)
        XCTAssertEqual(overview.hostname, "GL-MT3600BE")
        XCTAssertEqual(overview.cpuTemperature, 68)
        XCTAssertEqual(overview.uptimeSeconds, 13129)
        XCTAssertEqual(overview.memoryTotalBytes, 506_126_336)
        XCTAssertEqual(overview.loadAverage, [0.05, 0.08, 0.08])
        XCTAssertNotNil(overview.memoryUsedBytes)
    }

    // MARK: - Feature #3: Real-time WebSocket & Status Polling (T1-03-A..E)

    func test_T1_03_A_pingEndpointReachable() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()

        let svgData = try await client.getRawHTTP(
            path: "/ping.svg",
            queryItems: [URLQueryItem(name: "_t", value: "1795668256000")]
        )
        let svgText = String(decoding: svgData, as: UTF8.self)
        XCTAssertTrue(svgText.contains("<svg"))

        let reachable = await client.pingRouter()
        XCTAssertTrue(reachable)
    }

    func test_T1_03_B_systemLoadLightweightRefresh() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()

        let initial = try await client.getSystemLoad()
        XCTAssertEqual(initial.loadAverage, [0.05, 0.08, 0.08])

        harness.setSystemLoad([0.12, 0.10, 0.08], memoryFree: 30_000_000)
        let refreshed = try await client.getSystemLoad()
        XCTAssertEqual(refreshed.loadAverage, [0.12, 0.10, 0.08])
        XCTAssertEqual(refreshed.memoryFree, 30_000_000)
    }

    func test_T1_03_C_wsSubscribeFrameEncoding() throws {
        let credsHTTP = RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "pw")
        let wsURL = try XCTUnwrap(credsHTTP.webSocketURL(path: "/ws", queryItems: [URLQueryItem(name: "sid", value: "sid123")]))
        XCTAssertEqual(wsURL.absoluteString, "ws://192.168.8.1/ws?sid=sid123")

        let credsHTTPS = RouterCredentials(host: "192.168.8.1", useHTTPS: true, username: "root", password: "pw")
        let wssURL = try XCTUnwrap(credsHTTPS.webSocketURL(path: "/ws", queryItems: [URLQueryItem(name: "sid", value: "sid123")]))
        XCTAssertEqual(wssURL.absoluteString, "wss://192.168.8.1/ws?sid=sid123")

        let commandJSON = Data(#"{"cmd":"subscribe","name":"cable.status"}"#.utf8)
        let cmdObj = try XCTUnwrap(try JSONSerialization.jsonObject(with: commandJSON) as? [String: Any])
        XCTAssertEqual(cmdObj["cmd"] as? String, "subscribe")
        XCTAssertEqual(cmdObj["name"] as? String, "cable.status")
        XCTAssertNil(RPCClient.extractWebSocketTopicPayload(from: commandJSON, expectedTopic: "cable.status"))

        let pushFrame = Data(#"{"name":"cable.status","data":{"status":1}}"#.utf8)
        let extracted = try XCTUnwrap(RPCClient.extractWebSocketTopicPayload(from: pushFrame, expectedTopic: "cable.status"))
        let extractedObj = try XCTUnwrap(try JSONSerialization.jsonObject(with: extracted) as? [String: Any])
        XCTAssertEqual(extractedObj["status"] as? Int, 1)
    }

    func test_T1_03_D_wsStatusFrameDecoding() throws {
        let rawFrame = Data(MT3600BEFixtures.networkQualityWSStatus.utf8)
        XCTAssertNil(RPCClient.extractWebSocketTopicPayload(from: rawFrame, expectedTopic: "other.topic"))

        let payloadData = try XCTUnwrap(
            RPCClient.extractWebSocketTopicPayload(from: rawFrame, expectedTopic: "network_quality.status")
        )
        let payload = try JSONDecoder().decode(NetworkQualityStatusPayload.self, from: payloadData)
        XCTAssertEqual(payload.responsiveness?.score, 92)
        XCTAssertEqual(payload.responsiveness?.internetLatency, 12)
        XCTAssertEqual(payload.reliability?.score, 99)
        XCTAssertEqual(payload.rate?.downloadCurrent, 20480)
    }

    func test_T1_03_E_perRequestTimeoutOverride() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        harness.clearRecordedCalls()

        let _: CableStatusResponse = try await client.call(module: "cable", method: "get_status", timeoutInterval: 60)
        let _: CableStatusResponse = try await client.call(module: "cable", method: "get_status", timeoutInterval: 180)
        let _: CableStatusResponse = try await client.call(module: "cable", method: "get_status")

        let calls = harness.rpcCalls(for: "cable.get_status")
        XCTAssertEqual(calls.count, 3)
        XCTAssertEqual(calls[0].timeoutInterval, 60.0)
        XCTAssertEqual(calls[1].timeoutInterval, 180.0)
        XCTAssertEqual(calls[2].timeoutInterval, 10.0)
    }

    // MARK: - Feature #4: File Upload, Download & Raw HTTP (T1-04-A..E)

    func test_T1_04_A_multipartUploadDataSuccess() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()

        let confData = Data("[Interface]\nPrivateKey = cGFzc3dvcmRwYXNzd29yZHBhc3N3b3JkcGFzc3dvcmQ=\n".utf8)
        try await client.uploadData(toRemotePath: "/tmp/wg_upload/a.conf", filename: "a.conf", data: confData)

        XCTAssertEqual(harness.uploadedFiles["/tmp/wg_upload/a.conf"], confData)
        XCTAssertTrue(harness.recordedHTTPRequests.contains { $0.method == "POST" && $0.path == "/upload" })
    }

    func test_T1_04_B_multipartUploadFileURLSuccess() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()

        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("t1_04_b_\(UUID().uuidString).img")
        let firmwareBytes = Data([0x7F, 0x45, 0x4C, 0x46, 0x10, 0x20, 0x30, 0x40])
        try firmwareBytes.write(to: tempURL)
        defer { try? FileManager.default.removeItem(at: tempURL) }

        try await client.upload(toRemotePath: "/tmp/firmware.img", fileURL: tempURL)
        XCTAssertEqual(harness.uploadedFiles["/tmp/firmware.img"], firmwareBytes)
    }

    func test_T1_04_C_formPostDownloadWithDelete() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()

        let seeded = Data("mock-tar-bytes-12345".utf8)
        harness.seedDownloadFile(path: "/tmp/logread.tar", data: seeded)

        let downloaded = try await client.download(remotePath: "/tmp/logread.tar", filename: "logread.tar", deleteAfter: true)
        XCTAssertEqual(downloaded, seeded)
        XCTAssertNil(harness.downloadFiles["/tmp/logread.tar"])
        XCTAssertTrue(harness.recordedHTTPRequests.contains { $0.method == "POST" && $0.path == "/download" })
    }

    func test_T1_04_D_getRawHTTPWithQueryItems() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()

        try await client.callVoid(module: "adguardhome", method: "set_config", params: ["enabled": true])
        let raw = try await client.getRawHTTP(
            path: "/control/stats_info",
            queryItems: [URLQueryItem(name: "_", value: "1795668256")]
        )
        let decoded = try JSONDecoder().decode(AdGuardHomeStatsInfo.self, from: raw)
        XCTAssertEqual(decoded.interval, 1)
        XCTAssertEqual(harness.recordedHTTPRequests.last?.path, "/control/stats_info")
        XCTAssertEqual(harness.recordedHTTPRequests.last?.query, "_=1795668256")
    }

    func test_T1_04_E_fetchLuCISessionCookiesHTTPS() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.luciStatus = 2
        let client = try await harness.makeAuthenticatedClient()

        let result = try await client.fetchLuCISessionCookies(httpPort: 8080, httpsPort: 8443, redirectHTTPS: true)
        XCTAssertEqual(result.targetURL.scheme, "https")
        XCTAssertEqual(result.targetURL.port, 8443)
        XCTAssertEqual(result.targetURL.absoluteString, "https://192.168.8.1:8443/cgi-bin/luci/")
        XCTAssertEqual(result.targetURL.path, "/cgi-bin/luci")
        XCTAssertTrue(result.cookies.contains { $0.name == "sysauth_https" && !$0.value.isEmpty })
    }
}
