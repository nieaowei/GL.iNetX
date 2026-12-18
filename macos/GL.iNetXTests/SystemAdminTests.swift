import Foundation
import XCTest
@testable import GL_iNetX

@MainActor
final class SystemAdminTests: XCTestCase {
    override func tearDown() {
        M2MockURLProtocol.reset()
        M4aMockHTTPProtocol.reset()
        super.tearDown()
    }

    // MARK: - RouterCredentials WebSocket URL & RPCClient.pingRouter

    func testRouterCredentialsWebSocketURLMapping() {
        let httpCreds = RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "pw")
        XCTAssertEqual(
            httpCreds.webSocketURL(queryItems: [URLQueryItem(name: "sid", value: "abc")])?.absoluteString,
            "ws://192.168.8.1/ws?sid=abc"
        )

        let httpsCreds = RouterCredentials(host: "https://192.168.8.1:8443/rpc", useHTTPS: true, username: "root", password: "pw")
        XCTAssertEqual(
            httpsCreds.webSocketURL(queryItems: [URLQueryItem(name: "sid", value: "xyz")])?.absoluteString,
            "wss://192.168.8.1:8443/ws?sid=xyz"
        )

        let ipv6Creds = RouterCredentials(host: "fd00::1", useHTTPS: true, username: "root", password: "pw")
        XCTAssertEqual(
            ipv6Creds.webSocketURL()?.absoluteString,
            "wss://[fd00::1]/ws"
        )
    }

    func testRPCClientPingRouterReturnsTrueOn200AndDoesNotTriggerLogin() async {
        let pingCount = M4aLockedValue(0)
        let rpcCount = M4aLockedValue(0)

        let session = makeHTTPMockSession { request in
            let url = try XCTUnwrap(request.url)
            if url.path == "/ping.svg" {
                pingCount.withLock { $0 += 1 }
                XCTAssertEqual(request.httpMethod, "GET")
                XCTAssertTrue(url.query?.contains("_t=") == true)
                let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
                return (response, Data("<svg/>".utf8))
            }
            rpcCount.withLock { $0 += 1 }
            let response = HTTPURLResponse(url: url, statusCode: 500, httpVersion: nil, headerFields: nil)!
            return (response, Data())
        }

        let client = RPCClient(session: session)
        await client.configure(credentials: RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "pw"))

        let ok = await client.pingRouter(timeoutInterval: 2)
        XCTAssertTrue(ok)
        XCTAssertEqual(pingCount.get(), 1)
        XCTAssertEqual(rpcCount.get(), 0)
    }

    func testRPCClientPingRouterReturnsFalseOn500OrNetworkFailure() async {
        let session500 = makeHTTPMockSession { request in
            let url = try XCTUnwrap(request.url)
            let response = HTTPURLResponse(url: url, statusCode: 503, httpVersion: nil, headerFields: nil)!
            return (response, Data())
        }
        let client500 = RPCClient(session: session500)
        await client500.configure(credentials: RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "pw"))
        let ok500 = await client500.pingRouter(timeoutInterval: 1)
        XCTAssertFalse(ok500)

        let sessionErr = makeHTTPMockSession { _ in
            throw URLError(.timedOut)
        }
        let clientErr = RPCClient(session: sessionErr)
        await clientErr.configure(credentials: RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "pw"))
        let okErr = await clientErr.pingRouter(timeoutInterval: 1)
        XCTAssertFalse(okErr)
    }

    // MARK: - Codable Decoding Tests (F4.1 - F4.4)

    func testF41CodableDecodingIncludingDirectArrayUSBInfo() throws {
        let fanStatus = try JSONDecoder().decode(FanStatusResponse.self, from: Data(#"{"speed":1850,"status":true}"#.utf8))
        XCTAssertEqual(fanStatus.speed, 1850)
        XCTAssertTrue(fanStatus.status)

        let fanCfg = try JSONDecoder().decode(FanConfigResponse.self, from: Data(#"{"temperature":75,"warn_temperature":75}"#.utf8))
        XCTAssertEqual(fanCfg.temperature, 75)
        XCTAssertEqual(fanCfg.warnTemperature, 75)

        let ledCfg = try JSONDecoder().decode(LEDConfigResponse.self, from: Data(#"{"led_enable":1}"#.utf8))
        XCTAssertTrue(ledCfg.ledEnable)

        let usbArrayJSON = Data(#"[{"value":"usb2.0","label":"USB 2.0"},{"value":"usb3.0","label":"USB 3.0"}]"#.utf8)
        let usbOptions = try JSONDecoder().decode([USBInfoOption].self, from: usbArrayJSON)
        XCTAssertEqual(usbOptions.count, 2)
        XCTAssertEqual(usbOptions[0].value, "usb2.0")
        XCTAssertEqual(usbOptions[1].label, "USB 3.0")

        let usbCfg = try JSONDecoder().decode(USBConfigResponse.self, from: Data(#"{"protocol":"usb3.0"}"#.utf8))
        XCTAssertEqual(usbCfg.protocolType, "usb3.0")
    }

    func testLocalFirmwareCheckStatusCodesZeroThroughEleven() throws {
        for code in 0...11 {
            let json = #"{"status":\#(code),"version":"4.11.0","sha256":"abc"}"#
            let decoded = try JSONDecoder().decode(LocalFirmwareCheckResponse.self, from: Data(json.utf8))
            let status = decoded.checkStatus
            XCTAssertEqual(status.rawValue, code)

            switch code {
            case 0:
                XCTAssertTrue(status.allowsInstall)
                XCTAssertFalse(status.isWarning)
                XCTAssertFalse(status.isFatalBlock)
                XCTAssertTrue(status.defaultKeepConfig)
            case 1, 2, 3, 9:
                XCTAssertTrue(status.allowsInstall)
                XCTAssertTrue(status.isWarning)
                XCTAssertFalse(status.isFatalBlock)
                XCTAssertFalse(status.defaultKeepConfig)
            default: // 4, 5, 6, 7, 8, 10, 11
                XCTAssertFalse(status.allowsInstall)
                XCTAssertFalse(status.isWarning)
                XCTAssertTrue(status.isFatalBlock)
                XCTAssertFalse(status.defaultKeepConfig)
            }
        }
    }

    func testWiFiTimerDecodingPreservesMLDFiltersUnsupportedAndZeroPads() throws {
        // Exact live MT3600BE 5-item payload + unsupported 6G/s1g entries
        let json = """
        {
          "wifi": [
            {"band":"5G","turnoff_min":"0","enable":false,"func":"turn_onoff","turnoff_hour":"22","guest":0,"week":[0,1,2,3,4,5,6],"turnon_min":5,"turnon_hour":7},
            {"band":"2G","turnoff_min":"00","enable":false,"func":"turn_onoff","turnoff_hour":"22","guest":0,"week":[0,1,2,3,4,5,6],"turnon_min":"00","turnon_hour":"07"},
            {"band":"MLD","turnoff_min":"15","enable":true,"func":"turn_onoff","turnoff_hour":"21","guest":0,"week":[0,6],"turnon_min":"30","turnon_hour":"08"},
            {"band":"5G","switch_hour":22,"restore_min":"00","enable":false,"func":"power_switch","guest":0,"week":[0,1,2,3,4,5,6],"restore_power":"Max","restore_hour":"7","switch_power":"Low","switch_min":"0"},
            {"band":"2G","switch_hour":"22","restore_min":"00","enable":false,"func":"power_switch","guest":0,"week":[0,1,2,3,4,5,6],"restore_power":"Max","restore_hour":"07","switch_power":"Low","switch_min":"00"},
            {"band":"6G","func":"turn_onoff","guest":0,"enable":false,"week":[0,1,2,3,4,5,6],"turnon_hour":"07","turnon_min":"00","turnoff_hour":"22","turnoff_min":"00"},
            {"band":"s1g","func":"turn_onoff","guest":0,"enable":false,"week":[0,1,2,3,4,5,6],"turnon_hour":"07","turnon_min":"00","turnoff_hour":"22","turnoff_min":"00"}
          ],
          "wifi_func_2g": "turn_onoff",
          "wifi_func_5g": "turn_onoff",
          "wifi_func_mld": "turn_onoff"
        }
        """

        let decoded = try JSONDecoder().decode(WiFiTimerResponse.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.wifi.count, 5)

        var drafts = decoded.bandDrafts()
        XCTAssertEqual(drafts.count, 3)
        XCTAssertEqual(drafts.map(\.id), ["2G", "5G", "MLD"])
        XCTAssertEqual(drafts.map(\.band), ["2G", "5G", "MLD"])
        XCTAssertEqual(Set(drafts.map(\.id)).count, 3)

        // 5G turn_onoff + power_switch presets both populated and zero-padded
        XCTAssertEqual(drafts[1].activeFunc, WiFiTimerFunc.turnOnOff.rawValue)
        XCTAssertEqual(drafts[1].turnOnOff.turnonHour, "07")
        XCTAssertEqual(drafts[1].turnOnOff.turnonMin, "05")
        XCTAssertEqual(drafts[1].turnOnOff.turnoffMin, "00")
        XCTAssertEqual(drafts[1].powerSwitch.switchHour, "22")
        XCTAssertEqual(drafts[1].powerSwitch.switchMin, "00")
        XCTAssertEqual(drafts[1].powerSwitch.switchPower, "Low")
        XCTAssertEqual(drafts[1].powerSwitch.restoreHour, "07")
        XCTAssertEqual(drafts[1].powerSwitch.restorePower, "Max")

        // Toggling 5G activeFunc keeps immutable id and preserves both presets
        drafts[1].activeFunc = WiFiTimerFunc.powerSwitch.rawValue
        XCTAssertEqual(drafts[1].id, "5G")
        XCTAssertEqual(drafts[1].turnOnOff.turnonHour, "07")
        XCTAssertEqual(drafts[1].powerSwitch.switchPower, "Low")

        // MLD cannot switch to power_switch
        XCTAssertTrue(drafts[2].isMLD)
        XCTAssertFalse(drafts[2].supportsPowerSwitch)
        drafts[2].activeFunc = WiFiTimerFunc.powerSwitch.rawValue
        XCTAssertEqual(drafts[2].activeFunc, WiFiTimerFunc.turnOnOff.rawValue)

        // Encoding emits 3 non-duplicate active items with clean mode-specific fields
        let setParams = WiFiTimerSetParams(bandDrafts: drafts)
        XCTAssertEqual(setParams.wifi.count, 3)
        XCTAssertEqual(setParams.wifi.map(\.band), ["2G", "5G", "MLD"])
        XCTAssertEqual(setParams.wifi.map(\.funcMode), ["turn_onoff", "power_switch", "turn_onoff"])

        let setData = try JSONEncoder().encode(setParams)
        let setObj = try XCTUnwrap(try JSONSerialization.jsonObject(with: setData) as? [String: Any])
        let wifiArray = try XCTUnwrap(setObj["wifi"] as? [[String: Any]])
        XCTAssertEqual(wifiArray.count, 3)
        XCTAssertNil(wifiArray[0]["switch_hour"])
        XCTAssertEqual(wifiArray[1]["band"] as? String, "5G")
        XCTAssertEqual(wifiArray[1]["func"] as? String, "power_switch")
        XCTAssertEqual(wifiArray[1]["switch_power"] as? String, "Low")
        XCTAssertEqual(wifiArray[1]["restore_power"] as? String, "Max")
        XCTAssertNil(wifiArray[1]["turnon_hour"])
        XCTAssertNil(wifiArray[1]["turnoff_hour"])

        // Absent power_switch preset gets valid non-nil defaults ("07"/"00"/"22"/"00" & "Low"/"Max")
        // and guest turn_onoff item is preserved cleanly when returned
        let guestJSON = """
        {
          "wifi": [
            {"band":"2G","func":"turn_onoff","guest":0,"enable":false,"week":[0,1,2,3,4,5,6],"turnon_hour":"07","turnon_min":"00","turnoff_hour":"22","turnoff_min":"00"},
            {"band":"2G","func":"turn_onoff","guest":1,"enable":true,"week":[1,2,3],"turnon_hour":"09","turnon_min":"00","turnoff_hour":"18","turnoff_min":"00"}
          ],
          "wifi_func_2g": "turn_onoff"
        }
        """
        let guestResp = try JSONDecoder().decode(WiFiTimerResponse.self, from: Data(guestJSON.utf8))
        let guestDraft = try XCTUnwrap(guestResp.bandDrafts().first)
        XCTAssertEqual(guestDraft.powerSwitch.switchHour, "22")
        XCTAssertEqual(guestDraft.powerSwitch.switchMin, "00")
        XCTAssertEqual(guestDraft.powerSwitch.switchPower, "Low")
        XCTAssertEqual(guestDraft.powerSwitch.restoreHour, "07")
        XCTAssertEqual(guestDraft.powerSwitch.restoreMin, "00")
        XCTAssertEqual(guestDraft.powerSwitch.restorePower, "Max")
        XCTAssertEqual(guestDraft.guestTurnOnOff?.enable, true)
        XCTAssertEqual(guestDraft.activeWiFiTimerItems().map(\.guest), [0, 1])

        let encodedData = try JSONEncoder().encode(LEDPowerTimerConfig(enable: true, turnonHour: "7", turnonMin: "5", turnoffHour: "22", turnoffMin: "0", week: [6, 0]))
        let encodedObj = try JSONSerialization.jsonObject(with: encodedData) as? [String: Any]
        XCTAssertEqual(encodedObj?["turnon_hour"] as? String, "07")
        XCTAssertEqual(encodedObj?["turnon_min"] as? String, "05")
        XCTAssertEqual(encodedObj?["turnoff_min"] as? String, "00")
        XCTAssertEqual(encodedObj?["week"] as? [Int], [0, 6])
    }

    func testSwitchButtonModelsDecoding() throws {
        let funcsJSON = #"{"funcs":[{"func":"adguardhome"},{"func":"led"},{"func":"repeater"},{"func":"tor"},{"func":"wifi","sub_func":[{"func":"main_wifi"}]}]}"#
        let funcsResp = try JSONDecoder().decode(SwitchButtonFuncsResponse.self, from: Data(funcsJSON.utf8))
        XCTAssertEqual(funcsResp.funcs.count, 5)
        XCTAssertEqual(funcsResp.funcs.last?.subFunc?.first?.funcName, "main_wifi")

        let cfgResp = try JSONDecoder().decode(SwitchButtonConfigResponse.self, from: Data(#"{"func":"wifi","sub_func":"main_wifi"}"#.utf8))
        XCTAssertEqual(cfgResp.funcName, "wifi")
        XCTAssertEqual(cfgResp.subFunc, "main_wifi")

        let syncResp = try JSONDecoder().decode(SwitchButtonSyncCheckResponse.self, from: Data(#"{"sync_status":0}"#.utf8))
        XCTAssertTrue(syncResp.needsUserConfirmationToSync)
    }

    // MARK: - Validation Boundary Tests

    func testPasswordValidationBoundariesAndRegexRules() {
        // 9 chars -> invalid
        XCTAssertNotNil(SystemAdminValidation.validatePasswordChange(oldPassword: "oldpass1234", newPassword: "Abcdefg12", confirmPassword: "Abcdefg12"))
        // 10 chars with 2 classes -> valid
        XCTAssertNil(SystemAdminValidation.validatePasswordChange(oldPassword: "oldpass1234", newPassword: "abcdefgh12", confirmPassword: "abcdefgh12"))
        // 63 chars -> valid
        let valid63 = String(repeating: "a", count: 62) + "1"
        XCTAssertEqual(valid63.count, 63)
        XCTAssertNil(SystemAdminValidation.validatePasswordChange(oldPassword: "oldpass1234", newPassword: valid63, confirmPassword: valid63))
        // 64 chars -> invalid
        let invalid64 = valid63 + "2"
        XCTAssertEqual(invalid64.count, 64)
        XCTAssertNotNil(SystemAdminValidation.validatePasswordChange(oldPassword: "oldpass1234", newPassword: invalid64, confirmPassword: invalid64))

        // Single character class only -> invalid
        XCTAssertNotNil(SystemAdminValidation.validatePasswordChange(oldPassword: "oldpass1234", newPassword: "abcdefghij", confirmPassword: "abcdefghij"))
        XCTAssertNotNil(SystemAdminValidation.validatePasswordChange(oldPassword: "oldpass1234", newPassword: "1234567890", confirmPassword: "1234567890"))

        // Disallowed character (e.g. non-ASCII) -> invalid
        XCTAssertNotNil(SystemAdminValidation.validatePasswordChange(oldPassword: "oldpass1234", newPassword: "Abcd12345中", confirmPassword: "Abcd12345中"))

        // Same as old password -> invalid
        XCTAssertNotNil(SystemAdminValidation.validatePasswordChange(oldPassword: "Abcd123456", newPassword: "Abcd123456", confirmPassword: "Abcd123456"))

        // Mismatch confirm -> invalid
        XCTAssertNotNil(SystemAdminValidation.validatePasswordChange(oldPassword: "oldpass1234", newPassword: "Abcd123456", confirmPassword: "Abcd123457"))

        // JS passwordSecurityReg parity (`|` omitted from all branches; `_` only in [A-Z] branch)
        XCTAssertNotNil(SystemAdminValidation.validatePasswordChange(oldPassword: "oldpass1234", newPassword: "abcdefghi|", confirmPassword: "abcdefghi|"))
        XCTAssertNotNil(SystemAdminValidation.validatePasswordChange(oldPassword: "oldpass1234", newPassword: "abcdefghi_", confirmPassword: "abcdefghi_"))
        XCTAssertNotNil(SystemAdminValidation.validatePasswordChange(oldPassword: "oldpass1234", newPassword: "123456789|", confirmPassword: "123456789|"))
        XCTAssertNotNil(SystemAdminValidation.validatePasswordChange(oldPassword: "oldpass1234", newPassword: "123456789_", confirmPassword: "123456789_"))
        XCTAssertNil(SystemAdminValidation.validatePasswordChange(oldPassword: "oldpass1234", newPassword: "Abcdefghi_", confirmPassword: "Abcdefghi_"))
        XCTAssertNil(SystemAdminValidation.validatePasswordChange(oldPassword: "oldpass1234", newPassword: "Abcdefghi|", confirmPassword: "Abcdefghi|"))
        XCTAssertNil(SystemAdminValidation.validatePasswordChange(oldPassword: "oldpass1234", newPassword: "abcdefghi!", confirmPassword: "abcdefghi!"))
    }

    func testFanTemperatureBoundaryValidation() {
        XCTAssertFalse(SystemAdminValidation.validateFanTemperature(69, minimum: 70, maximum: 90))
        XCTAssertTrue(SystemAdminValidation.validateFanTemperature(70, minimum: 70, maximum: 90))
        XCTAssertTrue(SystemAdminValidation.validateFanTemperature(90, minimum: 70, maximum: 90))
        XCTAssertFalse(SystemAdminValidation.validateFanTemperature(91, minimum: 70, maximum: 90))
    }

    // MARK: - ViewModel Workflow Tests (F4.1 - F4.4)

    func testF41OverviewControlsLoadAndSaveWorkflow() async throws {
        let recorder = M2RPCCallRecorder()
        let fanTemp = M4aLockedValue(75)
        let ledEnabled = M4aLockedValue(true)
        let usbProto = M4aLockedValue("usb3.0")

        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "fan.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["speed": 2100, "status": true], url: call.url)
            case "fan.get_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["temperature": fanTemp.get(), "warn_temperature": 75], url: call.url)
            case "fan.set_config":
                let params = try call.paramsJSONObject()
                fanTemp.set(params["temperature"] as? Int ?? 75)
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:], url: call.url)
            case "led.get_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["led_enable": ledEnabled.get()], url: call.url)
            case "led.set_config":
                let params = try call.paramsJSONObject()
                ledEnabled.set(params["led_enable"] as? Bool ?? true)
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:], url: call.url)
            case "timer.get_led":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["enable": false, "turnon_hour": "07", "turnon_min": "00", "turnoff_hour": "22", "turnoff_min": "00", "week": [0,1,2,3,4,5,6]], url: call.url)
            case "system.get_usb_info":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"[{"value":"usb2.0","label":"USB 2.0"},{"value":"usb3.0","label":"USB 3.0"}]"#, url: call.url)
            case "system.get_usb_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["protocol": usbProto.get()], url: call.url)
            case "system.set_usb_config":
                let params = try call.paramsJSONObject()
                usbProto.set(params["protocol"] as? String ?? "usb3.0")
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:], url: call.url)
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:], url: call.url)
            }
        }

        let vm = SystemAdminViewModel(rpcClient: client, toastManager: ToastManager())
        let info = SystemInfoResponse(
            hardwareFeature: HardwareFeature(usb: "1-1,2-1", usb3: "2-1", fan: true, noled: false),
            softwareFeature: SoftwareFeature(minimumTemperature: 70)
        )

        await vm.loadOverviewControls(systemInfo: info, hasUSBPowerPlugin: false)
        XCTAssertTrue(vm.hasLoadedOverviewControls)
        XCTAssertEqual(vm.fanStatus?.speed, 2100)
        XCTAssertEqual(vm.fanConfig?.temperature, 75)
        XCTAssertEqual(vm.usbOptions.count, 2)
        XCTAssertEqual(vm.usbConfig?.protocolType, "usb3.0")

        let fanSaved = await vm.saveFanConfig(temperature: 80, minimumTemperature: 70)
        XCTAssertTrue(fanSaved)
        XCTAssertEqual(vm.fanConfig?.temperature, 80)

        let fanRejected = await vm.saveFanConfig(temperature: 65, minimumTemperature: 70)
        XCTAssertFalse(fanRejected)

        let ledSaved = await vm.setLEDEnabled(false)
        XCTAssertTrue(ledSaved)
        XCTAssertEqual(vm.ledConfig?.ledEnable, false)

        let usbSaved = await vm.saveUSBProtocol("usb2.0")
        XCTAssertTrue(usbSaved)
        XCTAssertEqual(vm.usbConfig?.protocolType, "usb2.0")

        // USB 2.0-only device (supportsUSB == true, supportsUSB3 == false) must not load USB protocol options
        let usbInfoCallsBefore = recorder.calls(for: "system.get_usb_info").count
        let usb2OnlyInfo = SystemInfoResponse(
            hardwareFeature: HardwareFeature(usb: "1-1", usb3: nil, fan: false, noled: true),
            softwareFeature: nil
        )
        await vm.loadOverviewControls(systemInfo: usb2OnlyInfo, hasUSBPowerPlugin: false)
        XCTAssertEqual(recorder.calls(for: "system.get_usb_info").count, usbInfoCallsBefore)
        XCTAssertTrue(vm.usbOptions.isEmpty)
    }

    func testF42LocalFirmwareUploadCheckStatusAndPingRecovery() async throws {
        let uploadedPathVerified = M4aLockedValue(false)
        let localStatusToReturn = M4aLockedValue(0)
        let pingCalled = M4aLockedValue(false)
        let upgradeLocalCalled = M4aLockedValue(false)

        let session = makeHTTPMockSession { request in
            let url = try XCTUnwrap(request.url)
            if url.path == "/upload" {
                let body = M2MockURLProtocol.readBody(from: request)
                let bodyStr = String(decoding: body, as: UTF8.self)
                XCTAssertTrue(bodyStr.contains("/tmp/firmware.img"))
                uploadedPathVerified.set(true)
                let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
                return (response, Data(#"{}"#.utf8))
            }
            if url.path == "/ping.svg" {
                pingCalled.set(true)
                let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
                return (response, Data("<svg/>".utf8))
            }
            let call = try M2MockURLProtocol.parseRPCCall(from: request)
            switch call.topLevelMethod {
            case "challenge":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["alg": 1, "salt": "12345678", "hash-method": "sha256", "nonce": "n1"], url: call.url)
            case "login":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["sid": "sid-fw"], url: call.url)
            default:
                switch call.routeKey {
                case "upgrade.check_firmware_local":
                    XCTAssertEqual(call.timeoutInterval, 180)
                    return try M2MockURLProtocol.jsonResult(
                        id: call.id,
                        result: ["status": localStatusToReturn.get(), "version": "4.11.1", "firmware_type": "release", "sha256": "deadbeef"],
                        url: call.url
                    )
                case "upgrade.upgrade_local":
                    upgradeLocalCalled.set(true)
                    return try M2MockURLProtocol.jsonResult(id: call.id, result: [:], url: call.url)
                default:
                    return try M2MockURLProtocol.jsonResult(id: call.id, result: [:], url: call.url)
                }
            }
        }

        let client = RPCClient(session: session)
        _ = try await client.login(credentials: RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword"))

        let vm = SystemAdminViewModel(
            rpcClient: client,
            toastManager: ToastManager(),
            timing: .init(onlineUpgradePollInterval: .milliseconds(10), pingRetryInterval: .milliseconds(10), maxPingAttempts: 3)
        )

        // Status 0 -> pass, keepConfig defaults to true, allows install
        localStatusToReturn.set(0)
        let ok0 = await vm.uploadAndCheckLocalFirmwareData(filename: "openwrt-mt3600be.img", data: Data([0x01, 0x02, 0x03]))
        XCTAssertTrue(ok0)
        XCTAssertTrue(uploadedPathVerified.get())
        XCTAssertEqual(vm.localCheckResult?.checkStatus, .pass)
        XCTAssertTrue(vm.localUpgradeKeepConfig)

        let started = await vm.startLocalUpgrade(keepConfig: true, keepPackage: false)
        XCTAssertTrue(started)
        XCTAssertTrue(upgradeLocalCalled.get())

        try? await Task.sleep(for: .milliseconds(80))
        XCTAssertTrue(pingCalled.get())
        XCTAssertTrue(vm.rebootRecoverySucceeded)

        // Status 4 -> fatal block, startLocalUpgrade must reject
        localStatusToReturn.set(4)
        upgradeLocalCalled.set(false)
        let ok4 = await vm.uploadAndCheckLocalFirmwareData(filename: "too-large.img", data: Data([0xAA, 0xBB]))
        XCTAssertTrue(ok4)
        XCTAssertEqual(vm.localCheckResult?.checkStatus, .firmwareLarge)
        XCTAssertFalse(vm.localUpgradeKeepConfig)
        let blocked = await vm.startLocalUpgrade(keepConfig: false, keepPackage: false)
        XCTAssertFalse(blocked)
        XCTAssertFalse(upgradeLocalCalled.get())
    }

    func testF42LocalFirmwareUploadHandles413And507() async throws {
        let uploadStatus = M4aLockedValue(413)

        let session = makeHTTPMockSession { request in
            let url = try XCTUnwrap(request.url)
            if url.path == "/upload" {
                let response = HTTPURLResponse(url: url, statusCode: uploadStatus.get(), httpVersion: nil, headerFields: nil)!
                return (response, Data())
            }
            let call = try M2MockURLProtocol.parseRPCCall(from: request)
            switch call.topLevelMethod {
            case "challenge":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["alg": 1, "salt": "12345678", "hash-method": "sha256", "nonce": "n1"], url: call.url)
            case "login":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["sid": "sid-413"], url: call.url)
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:], url: call.url)
            }
        }

        let client = RPCClient(session: session)
        _ = try await client.login(credentials: RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword"))
        let toast = ToastManager()
        let vm = SystemAdminViewModel(rpcClient: client, toastManager: toast)

        let res413 = await vm.uploadAndCheckLocalFirmwareData(filename: "fw.img", data: Data([0x01]))
        XCTAssertFalse(res413)
        XCTAssertTrue(toast.currentToast?.message.contains("413") == true)

        uploadStatus.set(507)
        let res507 = await vm.uploadAndCheckLocalFirmwareData(filename: "fw.img", data: Data([0x01]))
        XCTAssertFalse(res507)
        XCTAssertTrue(toast.currentToast?.message.contains("507") == true)
    }

    func testF43SetPasswordHandlesErrorMinusOneAndSuccessDisconnects() async throws {
        let returnErrorMinusOne = M4aLockedValue(true)
        let pingCalled = M4aLockedValue(false)

        let session = makeHTTPMockSession { request in
            let url = try XCTUnwrap(request.url)
            if url.path == "/ping.svg" {
                pingCalled.set(true)
                let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
                return (response, Data("<svg/>".utf8))
            }
            let call = try M2MockURLProtocol.parseRPCCall(from: request)
            switch call.topLevelMethod {
            case "challenge":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["alg": 1, "salt": "12345678", "hash-method": "sha256", "nonce": "n1"], url: call.url)
            case "login":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["sid": "sid-pw"], url: call.url)
            default:
                if call.routeKey == "system.set_password" {
                    if returnErrorMinusOne.get() {
                        return try M2MockURLProtocol.rpcError(id: call.id, code: -1, message: "Wrong password", url: call.url)
                    }
                    return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: "null", url: call.url)
                }
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:], url: call.url)
            }
        }

        let client = RPCClient(session: session)
        let appVM = RouterAppViewModel(rpcClient: client, keychain: InMemoryCredentialsStore(), toastManager: ToastManager())
        appVM.host = "192.168.8.1"
        appVM.username = "root"
        appVM.password = "oldpassword1"
        await appVM.connectAndSave(persistToKeychain: false)
        XCTAssertTrue(appVM.connectionState.isConnected)

        let vm = SystemAdminViewModel(
            rpcClient: client,
            toastManager: appVM.toastManager,
            timing: .init(onlineUpgradePollInterval: .milliseconds(10), pingRetryInterval: .milliseconds(10), maxPingAttempts: 3)
        )

        // -1 wrong old password
        let failed = await vm.changeAdminPassword(
            username: "root",
            oldPassword: "wrongpassword1",
            newPassword: "NewPassword123",
            confirmPassword: "NewPassword123",
            appViewModel: appVM
        )
        XCTAssertFalse(failed)
        XCTAssertEqual(vm.passwordErrorMessage, L10n.System.Admin.currentAdminPasswordIncorrectCheck)
        XCTAssertTrue(appVM.connectionState.isConnected)

        // Success -> null result tolerated + /ping.svg + disconnect + clear stale password
        returnErrorMinusOne.set(false)
        let succeeded = await vm.changeAdminPassword(
            username: "root",
            oldPassword: "oldpassword1",
            newPassword: "NewPassword123",
            confirmPassword: "NewPassword123",
            appViewModel: appVM
        )
        XCTAssertTrue(succeeded)
        XCTAssertTrue(pingCalled.get())
        XCTAssertEqual(appVM.connectionState, .disconnected)
        XCTAssertEqual(appVM.password, "")
    }

    func testF43TimedTasksNeverCallsGetScreenAndValidatesTimes() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "timer.get_led":
                return try M2MockURLProtocol.jsonResult(
                    id: call.id,
                    result: ["enable": false, "turnon_hour": "07", "turnon_min": "00", "turnoff_hour": "22", "turnoff_min": "00", "week": [0,1,2,3,4,5,6]],
                    url: call.url
                )
            case "timer.get_reboot":
                return try M2MockURLProtocol.jsonResult(
                    id: call.id,
                    result: ["enable": false, "hour": "03", "min": "00", "week": [0,1,2,3,4,5,6]],
                    url: call.url
                )
            case "timer.get_wifi":
                return try M2MockURLProtocol.jsonResult(
                    id: call.id,
                    result: [
                        "wifi": [
                            ["band": "5G", "turnoff_min": "00", "enable": false, "func": "turn_onoff", "turnoff_hour": "22", "guest": 0, "week": [0,1,2,3,4,5,6], "turnon_min": "00", "turnon_hour": "07"],
                            ["band": "2G", "turnoff_min": "00", "enable": false, "func": "turn_onoff", "turnoff_hour": "22", "guest": 0, "week": [0,1,2,3,4,5,6], "turnon_min": "00", "turnon_hour": "07"],
                            ["band": "MLD", "turnoff_min": "00", "enable": false, "func": "turn_onoff", "turnoff_hour": "22", "guest": 0, "week": [0,1,2,3,4,5,6], "turnon_min": "00", "turnon_hour": "07"],
                            ["band": "5G", "switch_hour": "22", "restore_min": "00", "enable": false, "func": "power_switch", "guest": 0, "week": [0,1,2,3,4,5,6], "restore_power": "Max", "restore_hour": "07", "switch_power": "Low", "switch_min": "00"],
                            ["band": "2G", "switch_hour": "22", "restore_min": "00", "enable": false, "func": "power_switch", "guest": 0, "week": [0,1,2,3,4,5,6], "restore_power": "Max", "restore_hour": "07", "switch_power": "Low", "switch_min": "00"]
                        ],
                        "wifi_func_2g": "turn_onoff",
                        "wifi_func_5g": "turn_onoff",
                        "wifi_func_mld": "turn_onoff"
                    ],
                    url: call.url
                )
            case "timer.set_wifi":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:], url: call.url)
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:], url: call.url)
            }
        }

        let vm = SystemAdminViewModel(rpcClient: client, toastManager: ToastManager())
        let info = SystemInfoResponse(hardwareFeature: HardwareFeature(noled: false, screen: false, lcdSched: false))

        await vm.loadTimedTasks(systemInfo: info)
        XCTAssertTrue(vm.hasLoadedTimedTasks)
        XCTAssertTrue(recorder.calls(for: "timer.get_screen").isEmpty)
        XCTAssertEqual(vm.wifiBandTimerDrafts.map(\.id), ["2G", "5G", "MLD"])
        XCTAssertEqual(vm.wifiBandTimerDrafts.map(\.activeFunc), ["turn_onoff", "turn_onoff", "turn_onoff"])

        // Switch 5G from turn_onoff to power_switch: immutable id, preserved preset fields
        vm.wifiBandTimerDrafts[1].activeFunc = WiFiTimerFunc.powerSwitch.rawValue
        XCTAssertEqual(vm.wifiBandTimerDrafts[1].id, "5G")
        XCTAssertEqual(vm.wifiBandTimerDrafts[1].powerSwitch.switchHour, "22")
        XCTAssertEqual(vm.wifiBandTimerDrafts[1].powerSwitch.switchPower, "Low")
        XCTAssertEqual(vm.wifiBandTimerDrafts[1].powerSwitch.restoreHour, "07")
        XCTAssertEqual(vm.wifiBandTimerDrafts[1].powerSwitch.restorePower, "Max")

        // Equal power_switch times when enabled must fail validation without calling set_wifi
        vm.wifiBandTimerDrafts[1].powerSwitch.enable = true
        vm.wifiBandTimerDrafts[1].powerSwitch.restoreHour = "22"
        vm.wifiBandTimerDrafts[1].powerSwitch.restoreMin = "00"
        let wifiRejected = await vm.saveWiFiTimer(vm.wifiBandTimerDrafts)
        XCTAssertFalse(wifiRejected)
        XCTAssertTrue(recorder.calls(for: "timer.set_wifi").isEmpty)

        // Restore valid distinct power_switch times and save
        vm.wifiBandTimerDrafts[1].powerSwitch.restoreHour = "07"
        vm.wifiBandTimerDrafts[1].powerSwitch.restoreMin = "00"
        let wifiAccepted = await vm.saveWiFiTimer(vm.wifiBandTimerDrafts)
        XCTAssertTrue(wifiAccepted)
        let setWiFiCall = try XCTUnwrap(recorder.calls(for: "timer.set_wifi").last)
        let setWiFiParams = try setWiFiCall.paramsJSONObject()
        let sentItems = try XCTUnwrap(setWiFiParams["wifi"] as? [[String: Any]])
        XCTAssertEqual(sentItems.count, 3)
        XCTAssertEqual(sentItems.compactMap { $0["band"] as? String }, ["2G", "5G", "MLD"])
        XCTAssertEqual(sentItems.compactMap { $0["func"] as? String }, ["turn_onoff", "power_switch", "turn_onoff"])
        XCTAssertNil(sentItems[1]["turnon_hour"])
        XCTAssertEqual(sentItems[1]["switch_power"] as? String, "Low")
        XCTAssertEqual(sentItems[1]["restore_power"] as? String, "Max")

        // Reject equal turnon == turnoff when enabled
        let invalidLED = LEDPowerTimerConfig(enable: true, turnonHour: "08", turnonMin: "00", turnoffHour: "08", turnoffMin: "00", week: [1,2])
        let ledRejected = await vm.saveLEDTimer(invalidLED)
        XCTAssertFalse(ledRejected)
        XCTAssertTrue(recorder.calls(for: "timer.set_led").isEmpty)

        // Valid LED timer save
        let validLED = LEDPowerTimerConfig(enable: true, turnonHour: "08", turnonMin: "00", turnoffHour: "22", turnoffMin: "00", week: [1,2])
        let ledAccepted = await vm.saveLEDTimer(validLED)
        XCTAssertTrue(ledAccepted)
        XCTAssertEqual(recorder.calls(for: "timer.set_led").count, 1)
    }

    func testF44SwitchButtonSyncConfirmationAndNoneSkip() async throws {
        let recorder = M2RPCCallRecorder()
        let syncStatusValue = M4aLockedValue(0)
        let currentFunc = M4aLockedValue("none")

        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "switch-button.get_funcs":
                return try M2MockURLProtocol.jsonResult(
                    id: call.id,
                    result: ["funcs": [["func": "adguardhome"], ["func": "led"], ["func": "tor"], ["func": "wifi", "sub_func": [["func": "main_wifi"], ["func": "guest_wifi"]]]]],
                    url: call.url
                )
            case "switch-button.get_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["func": currentFunc.get()], url: call.url)
            case "switch-button.check_sync_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["sync_status": syncStatusValue.get()], url: call.url)
            case "switch-button.set_config":
                let obj = try call.paramsJSONObject()
                currentFunc.set(obj["func"] as? String ?? "none")
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:], url: call.url)
            case "vpn-client.get_tunnel":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["tunnels": []], url: call.url)
            case "repeater.get_saved_ap_list":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["res": []], url: call.url)
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:], url: call.url)
            }
        }

        let vm = SystemAdminViewModel(rpcClient: client, toastManager: ToastManager())
        await vm.loadSwitchButton(systemInfo: SystemInfoResponse(), systemMode: 0)
        XCTAssertEqual(vm.switchFuncs.count, 4)
        XCTAssertEqual(vm.switchFuncs.first(where: { $0.funcName == "wifi" })?.subFunc?.map(\.funcName), ["main_wifi", "guest_wifi"])

        // sync_status == 0 prompts confirmation first
        syncStatusValue.set(0)
        let immediate = await vm.applySwitchButton(funcName: "tor", subFunc: nil)
        XCTAssertFalse(immediate)
        XCTAssertEqual(vm.pendingSyncConfirmation?.funcName, "tor")
        XCTAssertTrue(recorder.calls(for: "switch-button.set_config").isEmpty)

        // User confirms sync = true
        let confirmed = await vm.confirmSwitchButtonSync(sync: true)
        XCTAssertTrue(confirmed)
        XCTAssertNil(vm.pendingSyncConfirmation)
        let setCall = try XCTUnwrap(recorder.calls(for: "switch-button.set_config").last)
        let setParams = try setCall.paramsJSONObject()
        XCTAssertEqual(setParams["func"] as? String, "tor")
        XCTAssertEqual(setParams["sync"] as? Bool, true)

        // func == "none" skips check_sync_status
        let checkCountBeforeNone = recorder.calls(for: "switch-button.check_sync_status").count
        let noneOk = await vm.applySwitchButton(funcName: "none", subFunc: nil)
        XCTAssertTrue(noneOk)
        XCTAssertEqual(recorder.calls(for: "switch-button.check_sync_status").count, checkCountBeforeNone)

        // Non-router mode restricts to wifi (with sub_func filtered to main_wifi only) and led
        await vm.loadSwitchButton(systemInfo: SystemInfoResponse(), systemMode: 1)
        XCTAssertEqual(Set(vm.switchFuncs.map(\.funcName)), Set(["led", "wifi"]))
        XCTAssertEqual(vm.switchFuncs.first(where: { $0.funcName == "wifi" })?.subFunc?.map(\.funcName), ["main_wifi"])
    }

    func testF42OnlineUpgradePollingAndDPILibUpgrade() async throws {
        let recorder = M2RPCCallRecorder()
        let statusPollCount = M4aLockedValue(0)
        let dpiStatusToReturn = M4aLockedValue(0)

        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "upgrade.get_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["upgrade_enable": true, "prompt": false], url: call.url)
            case "upgrade.check_firmware_online":
                return try M2MockURLProtocol.jsonResult(
                    id: call.id,
                    result: ["version_new": "4.11.2", "new_firmware_type": "release", "release_note_cn": "修复稳定性问题"],
                    url: call.url
                )
            case "upgrade.upgrade_online":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["need_reboot_flag": false], url: call.url)
            case "upgrade.get_online_upgrade_status":
                let count = statusPollCount.withLock { val -> Int in
                    val += 1
                    return val
                }
                if count == 1 {
                    return try M2MockURLProtocol.jsonResult(id: call.id, result: ["status": 1, "percent": 50], url: call.url)
                }
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["status": 4, "percent": 100], url: call.url)
            case "dpi.get_dpi_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["lib_version": "20260226_01", "ota_version": "1.1.0"], url: call.url)
            case "dpi.check_lib_upgrade":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["upgrade_available": true, "lib_new_version": "20260301_01"], url: call.url)
            case "dpi.set_lib_upgrade":
                XCTAssertEqual(call.timeoutInterval, 35)
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["status": dpiStatusToReturn.get()], url: call.url)
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:], url: call.url)
            }
        }

        let vm = SystemAdminViewModel(
            rpcClient: client,
            toastManager: ToastManager(),
            timing: .init(onlineUpgradePollInterval: .milliseconds(10), pingRetryInterval: .milliseconds(10), maxPingAttempts: 2)
        )

        await vm.loadUpgradeState()
        XCTAssertTrue(vm.hasLoadedUpgrade)
        XCTAssertEqual(vm.dpiConfig?.libVersion, "20260226_01")

        let checked = await vm.checkFirmwareOnline()
        XCTAssertTrue(checked)
        XCTAssertEqual(vm.onlineCheckResult?.versionNew, "4.11.2")

        let started = await vm.startOnlineUpgrade(keepConfig: true, keepPackage: true)
        XCTAssertTrue(started)
        try? await Task.sleep(for: .milliseconds(80))
        XCTAssertFalse(vm.isOnlineUpgrading)
        XCTAssertEqual(vm.onlineUpgradeStatus?.status, 4)

        let dpiChecked = await vm.checkDPILibUpgrade()
        XCTAssertTrue(dpiChecked)
        XCTAssertEqual(vm.dpiCheckResult?.libNewVersion, "20260301_01")

        dpiStatusToReturn.set(0)
        let dpiUpgraded = await vm.upgradeDPILib()
        XCTAssertTrue(dpiUpgraded)

        dpiStatusToReturn.set(-8)
        let dpiLatest = await vm.upgradeDPILib()
        XCTAssertTrue(dpiLatest)
    }

    func testF42LocalFirmwareUploadFromFileURL() async throws {
        let uploadedFilename = M4aLockedValue("")
        let session = makeHTTPMockSession { request in
            let url = try XCTUnwrap(request.url)
            if url.path == "/upload" {
                let bodyStr = String(decoding: M2MockURLProtocol.readBody(from: request), as: UTF8.self)
                if bodyStr.contains("mt3600be-test.img") {
                    uploadedFilename.set("mt3600be-test.img")
                }
                return (HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!, Data(#"{}"#.utf8))
            }
            let call = try M2MockURLProtocol.parseRPCCall(from: request)
            switch call.topLevelMethod {
            case "challenge":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["alg": 1, "salt": "12345678", "hash-method": "sha256", "nonce": "n1"], url: call.url)
            case "login":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["sid": "sid-url"], url: call.url)
            default:
                if call.routeKey == "upgrade.check_firmware_local" {
                    return try M2MockURLProtocol.jsonResult(id: call.id, result: ["status": 1, "version": "4.10.0"], url: call.url)
                }
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:], url: call.url)
            }
        }

        let client = RPCClient(session: session)
        _ = try await client.login(credentials: RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword"))
        let vm = SystemAdminViewModel(rpcClient: client, toastManager: ToastManager())

        let tempFileURL = FileManager.default.temporaryDirectory.appendingPathComponent("mt3600be-test.img")
        try Data("firmware-bytes".utf8).write(to: tempFileURL)
        defer { try? FileManager.default.removeItem(at: tempFileURL) }

        let ok = await vm.uploadAndCheckLocalFirmware(fileURL: tempFileURL)
        XCTAssertTrue(ok)
        XCTAssertEqual(uploadedFilename.get(), "mt3600be-test.img")
        XCTAssertEqual(vm.localCheckResult?.checkStatus, .oldVersion)
        XCTAssertFalse(vm.localUpgradeKeepConfig)
    }

    func testF43TimezoneLoadLinksMatchAndSyncLocalTime() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "system.get_timezone_config":
                return try M2MockURLProtocol.jsonResult(
                    id: call.id,
                    result: ["zonename": "Asia/Chongqing", "timezone": "CST-8", "tzoffset": "+0800", "autotimezone_enabled": true, "timestamp": 1796178411],
                    url: call.url
                )
            case "system.get_timezone_list":
                return try M2MockURLProtocol.jsonResult(
                    id: call.id,
                    result: [
                        "timezone_list": [
                            ["timezone": "UTC", "zonename": "UTC"],
                            ["timezone": "CST-8", "zonename": "Asia/Shanghai", "links": ["Asia/Chongqing", "Asia/Harbin"]]
                        ]
                    ],
                    url: call.url
                )
            case "system.set_timezone_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:], url: call.url)
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:], url: call.url)
            }
        }

        let vm = SystemAdminViewModel(rpcClient: client, toastManager: ToastManager())
        await vm.loadTimezone()
        XCTAssertTrue(vm.hasLoadedTimezone)
        // Matched via links array ("Asia/Chongqing" -> "Asia/Shanghai")
        XCTAssertEqual(vm.selectedZonenameDraft, "Asia/Shanghai")
        XCTAssertEqual(vm.selectedTimezoneDraft, "CST-8")

        let saved = await vm.saveTimezone(zonename: "Asia/Shanghai", timezone: "CST-8", syncLocalTime: true, localTimestamp: 1796200000)
        XCTAssertTrue(saved)
        // Post-save get_timezone_config returns linked "Asia/Chongqing"; selectedZonenameDraft must still resolve via links to "Asia/Shanghai"
        XCTAssertEqual(vm.selectedZonenameDraft, "Asia/Shanghai")
        XCTAssertEqual(vm.selectedTimezoneDraft, "CST-8")
        let setCall = try XCTUnwrap(recorder.calls(for: "system.set_timezone_config").last)
        let params = try setCall.paramsJSONObject()
        XCTAssertEqual(params["zonename"] as? String, "Asia/Shanghai")
        XCTAssertEqual(params["timezone"] as? String, "CST-8")
        XCTAssertEqual(params["localtime"] as? Int64, 1796200000)
    }

    // MARK: - F4.5 Logs, Security Scan + WebSocket, Reset/Reboot & Navigation Tests

    func testF45WebSocketTopicExtractionAndSecurityScanCatalog() throws {
        let wrongTopicData = Data(#"{"name":"mesh.status","data":{"score":50}}"#.utf8)
        XCTAssertNil(RPCClient.extractWebSocketTopicPayload(from: wrongTopicData, expectedTopic: "security-scan.status"))

        let matchingEnvelope = Data(#"""
        {
          "name": "security-scan.status",
          "data": {
            "score": 72,
            "level": "suggestion",
            "high_risk_count": 1,
            "medium_risk_count": 1,
            "safe_count": 17,
            "scanning": false,
            "last_scan_time": 1796200000,
            "items": [
              {"id": "wan_ssh", "status": "5", "param": {"enable_ssh": false}},
              {"id": "upnp", "status": "warning"},
              {"id": "wifi_main", "status": "safe"}
            ]
          }
        }
        """#.utf8)

        let extracted = try XCTUnwrap(
            RPCClient.extractWebSocketTopicPayload(from: matchingEnvelope, expectedTopic: "security-scan.status")
        )
        let decodedFromExtracted = try SecurityScanStatusPayload.decodeFromWebSocketData(extracted)
        let decodedFromEnvelope = try SecurityScanStatusPayload.decodeFromWebSocketData(matchingEnvelope)

        XCTAssertEqual(decodedFromExtracted.score, 72)
        XCTAssertEqual(decodedFromExtracted.resolvedLevel, .suggestion)
        XCTAssertEqual(decodedFromExtracted.highRiskCount, 1)
        XCTAssertEqual(decodedFromExtracted.mediumRiskCount, 1)
        XCTAssertEqual(decodedFromExtracted.safeCount, 17)
        XCTAssertEqual(decodedFromExtracted.lastScanTime, "1796200000")
        XCTAssertEqual(decodedFromExtracted.items.count, 3)
        XCTAssertEqual(decodedFromExtracted.items[0].resolvedStatus, .danger)
        XCTAssertEqual(decodedFromExtracted.items[1].resolvedStatus, .suggestion)
        XCTAssertEqual(decodedFromExtracted.items[2].resolvedStatus, .safe)
        XCTAssertEqual(decodedFromEnvelope.score, 72)
        XCTAssertEqual(decodedFromEnvelope.items.first?.param?["enable_ssh"], .bool(false))

        let expected19IDs = [
            "wifi_main", "dmz", "wan_ssh", "wan_https", "wan_ping",
            "port_forward", "acl_wan", "wan_open_ports", "upnp",
            "samba_wan", "webdav_wan", "dpi", "ddns", "vpn_killswitch",
            "firmware_upgrade", "latest_version", "admin_password", "tailscale", "zerotier"
        ]
        XCTAssertEqual(SecurityScanCatalog.allItems.count, 19)
        for id in expected19IDs {
            let meta = try XCTUnwrap(SecurityScanCatalog.metadata(for: id), "Missing catalog metadata for \(id)")
            XCTAssertNotNil(meta.jumpDestination)
        }
        XCTAssertEqual(SecurityScanCatalog.metadata(for: "wan_open_ports")?.jumpDestination, .openPorts)
        XCTAssertEqual(SecurityScanCatalog.metadata(for: "upnp")?.jumpDestination, .natAndUPnP)
    }

    func testF45SecurityScanWebSocketStreamScanAndFixItem() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            try M2MockURLProtocol.jsonResult(id: call.id, result: [:], url: call.url)
        }

        let subscribedTopic = M4aLockedValue<String?>(nil)
        let streamContinuation = M4aLockedValue<AsyncThrowingStream<Data, Error>.Continuation?>(nil)
        let cancelledFlag = M4aLockedValue<Bool>(false)

        let vm = SystemAdminViewModel(
            rpcClient: client,
            toastManager: ToastManager(),
            timing: .init(
                onlineUpgradePollInterval: .milliseconds(5),
                pingRetryInterval: .milliseconds(5),
                maxPingAttempts: 3
            ),
            webSocketSubscriber: { topic in
                subscribedTopic.set(topic)
                return AsyncThrowingStream { continuation in
                    streamContinuation.set(continuation)
                    continuation.onTermination = { @Sendable _ in
                        cancelledFlag.set(true)
                    }
                }
            }
        )

        vm.startSecurityScanSubscription()
        for _ in 0..<40 where streamContinuation.get() == nil {
            try await Task.sleep(for: .milliseconds(5))
        }
        XCTAssertEqual(subscribedTopic.get(), "security-scan.status")
        XCTAssertTrue(vm.isWebSocketSubscribed)

        let started = await vm.startSecurityScan()
        XCTAssertTrue(started)
        XCTAssertEqual(recorder.calls(for: "security-scan.scan").count, 1)

        let scanningFrame = Data(#"""
        {"name":"security-scan.status","data":{"score":100,"level":"safe","high_risk_count":0,"medium_risk_count":0,"safe_count":0,"scanning":true,"items":[{"id":"wan_ssh","status":"1"}]}}
        """#.utf8)
        streamContinuation.get()?.yield(scanningFrame)
        for _ in 0..<40 where vm.securityScanStatus == nil {
            try await Task.sleep(for: .milliseconds(5))
        }
        XCTAssertTrue(vm.isSecurityScanning)

        let resultFrame = Data(#"""
        {"name":"security-scan.status","data":{"score":80,"level":"danger","high_risk_count":1,"medium_risk_count":0,"safe_count":1,"scanning":false,"last_scan_time":"1796200100","items":[{"id":"wan_ssh","status":"5","param":{"zone":"wan"}},{"id":"wifi_main","status":"3"}]}}
        """#.utf8)
        streamContinuation.get()?.yield(resultFrame)
        for _ in 0..<40 where vm.isSecurityScanning {
            try await Task.sleep(for: .milliseconds(5))
        }
        XCTAssertEqual(vm.securityScanStatus?.score, 80)
        XCTAssertEqual(vm.securityScanStatus?.resolvedLevel, .danger)
        XCTAssertEqual(vm.securityScanStatus?.items.first?.id, "wan_ssh")

        let issueItem = try XCTUnwrap(vm.securityScanStatus?.items.first)
        let fixed = await vm.fixSecurityItem(issueItem)
        XCTAssertTrue(fixed)
        let fixCall = try XCTUnwrap(recorder.calls(for: "security-scan.fix_item").last)
        let fixParams = try fixCall.paramsJSONObject()
        XCTAssertEqual(fixParams["id"] as? String, "wan_ssh")
        XCTAssertEqual((fixParams["param"] as? [String: Any])?["zone"] as? String, "wan")

        vm.stopSecurityScanSubscription()
        for _ in 0..<40 where !cancelledFlag.get() {
            try await Task.sleep(for: .milliseconds(5))
        }
        XCTAssertFalse(vm.isWebSocketSubscribed)
        XCTAssertTrue(cancelledFlag.get())
    }

    func testF45LogreadANSIStrippingTailBoundingAndNeverCallsGetConfig() async throws {
        XCTAssertTrue(SystemAdminValidation.isValidLogKeyword("wlan0:up-1_2#tag/path"))
        XCTAssertFalse(SystemAdminValidation.isValidLogKeyword("bad;rm -rf"))
        XCTAssertFalse(SystemAdminValidation.isValidLogKeyword("test$(whoami)"))

        let ansiRaw = "\u{1B}[31mERROR:\u{1B}[0m link down\n\u{1B}[32mOK\u{1B}[0m"
        XCTAssertEqual(SystemAdminValidation.stripANSISGR(ansiRaw), "ERROR: link down\nOK")

        let hugeLines = (1...1200).map { "2026-12-02T03:00:00Z line-\($0) \u{1B}[33mwarn\u{1B}[0m" }.joined(separator: "\n")
        let bounded = SystemAdminValidation.formatBoundedLog(hugeLines, maxLines: 800)
        XCTAssertTrue(bounded.isTruncated)
        XCTAssertEqual(bounded.totalLineCount, 1200)
        XCTAssertEqual(bounded.displayedLineCount, 800)
        XCTAssertFalse(bounded.displayedText.contains("\u{1B}["))
        XCTAssertFalse(bounded.displayedText.contains("line-400\n"))
        XCTAssertTrue(bounded.displayedText.contains("line-401"))
        XCTAssertTrue(bounded.displayedText.contains("line-1200"))

        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "logread.get_module_name":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["modules": ["wifi", "vpn", "ddns"]], url: call.url)
            case "logread.get_system_log":
                let params = try call.paramsJSONObject()
                if (params["module"] as? String) == "gl-cloud" {
                    return try M2MockURLProtocol.jsonResult(id: call.id, result: ["log": "cloud connected"], url: call.url)
                }
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["log": "\u{1B}[31msys err\u{1B}[0m"], url: call.url)
            case "logread.get_kernel_log":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["log": "[0.00] Linux 6.12.94"], url: call.url)
            case "logread.get_crash_log":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["log": "panic dump"], url: call.url)
            case "logread.remove_crash_log":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:], url: call.url)
            case "logread.get_nginx_log":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["log": "nginx error log"], url: call.url)
            case "logread.get_config":
                return try M2MockURLProtocol.rpcError(id: call.id, code: -32601, message: "Method not found", url: call.url)
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:], url: call.url)
            }
        }

        let vm = SystemAdminViewModel(rpcClient: client, toastManager: ToastManager())
        vm.logLevelFilter = .error
        vm.toggleLogModuleSelection("wifi")
        vm.updateLogKeywordInput("wlan0")
        vm.updateLogKeywordInput("wlan0;bad")
        XCTAssertEqual(vm.logKeywordFilter, "wlan0")

        await vm.loadLogsBootstrap(isMeshNode: false)
        XCTAssertEqual(vm.logModules, ["wifi", "vpn", "ddns"])
        XCTAssertEqual(vm.systemLogContent.displayedText, "sys err")
        let sysCall = try XCTUnwrap(recorder.calls(for: "logread.get_system_log").first)
        let sysParams = try sysCall.paramsJSONObject()
        XCTAssertEqual(sysParams["level"] as? String, "error")
        XCTAssertEqual(sysParams["module"] as? [String], ["wifi"])
        XCTAssertEqual(sysParams["keyword"] as? String, "wlan0")

        vm.selectedLogTab = .kernel
        _ = await vm.fetchActiveLogTab()
        XCTAssertEqual(vm.kernelLogContent.displayedText, "[0.00] Linux 6.12.94")

        vm.selectedLogTab = .crash
        _ = await vm.fetchActiveLogTab()
        XCTAssertEqual(vm.crashLogContent.displayedText, "panic dump")
        let cleared = await vm.clearCrashLog()
        XCTAssertTrue(cleared)
        XCTAssertEqual(vm.crashLogContent.displayedText, "")

        vm.selectedLogTab = .cloud
        _ = await vm.fetchActiveLogTab()
        XCTAssertEqual(vm.cloudLogContent.displayedText, "cloud connected")

        vm.selectedLogTab = .nginx
        _ = await vm.fetchActiveLogTab()
        XCTAssertEqual(vm.nginxLogContent.displayedText, "nginx error log")
        let nginxCall = try XCTUnwrap(recorder.calls(for: "logread.get_nginx_log").last)
        let nginxParams = try nginxCall.paramsJSONObject()
        XCTAssertEqual(nginxParams["type"] as? String, "error")

        // CRITICAL MT3600BE quirk: never call logread.get_config (-32601)
        XCTAssertTrue(recorder.calls(for: "logread.get_config").isEmpty)
        XCTAssertEqual(SystemLogTab.visibleTabs(isMeshNode: true), [.system, .kernel, .crash, .nginx])
    }

    func testF45LogExportAndDownloadTarArchive() async throws {
        let recordedExportDebug = M4aLockedValue<Bool?>(nil)
        let recordedDownloadForm = M4aLockedValue<String>("")
        let expectedTarData = Data("MOCK-TAR-ARCHIVE-BYTES".utf8)

        let session = makeHTTPMockSession { request in
            let url = try XCTUnwrap(request.url)
            let path = url.path

            if path == "/rpc" {
                let body = M2MockURLProtocol.readBody(from: request)
                let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
                let id = json?["id"] as? Int ?? 1
                let method = json?["method"] as? String ?? ""

                switch method {
                case "challenge":
                    return try M2MockURLProtocol.jsonResult(id: id, result: ["alg": 5, "salt": "testsalt", "nonce": "testnonce", "hash-method": "sha256"], url: url)
                case "login":
                    return try M2MockURLProtocol.jsonResult(id: id, result: ["sid": "sid-log-export"], url: url)
                case "call":
                    let params = json?["params"] as? [Any]
                    let mod = params?[1] as? String
                    let rpcMethod = params?[2] as? String
                    if mod == "logread", rpcMethod == "export_logs",
                       let obj = params?[3] as? [String: Any] {
                        recordedExportDebug.set(obj["debug_logs_en"] as? Bool)
                    }
                    return try M2MockURLProtocol.jsonResult(id: id, result: [:], url: url)
                default:
                    return try M2MockURLProtocol.jsonResult(id: id, result: [:], url: url)
                }
            }

            if path == "/download" {
                let bodyData = M2MockURLProtocol.readBody(from: request)
                recordedDownloadForm.set(String(decoding: bodyData, as: UTF8.self))
                let resp = HTTPURLResponse(
                    url: url,
                    statusCode: 200,
                    httpVersion: "HTTP/1.1",
                    headerFields: ["Content-Type": "application/x-tar"]
                )!
                return (resp, expectedTarData)
            }

            throw URLError(.badURL)
        }

        let client = RPCClient(session: session)
        _ = try await client.login(credentials: RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword"))
        let vm = SystemAdminViewModel(rpcClient: client, toastManager: ToastManager())

        let downloaded = await vm.exportLogs(includeDebug: true)
        XCTAssertEqual(downloaded, expectedTarData)
        XCTAssertEqual(recordedExportDebug.get(), true)
        let form = recordedDownloadForm.get()
        XCTAssertTrue(form.contains("path=%2Ftmp%2Flogread.tar") || form.contains("path=/tmp/logread.tar"))
        XCTAssertTrue(form.contains("filename=logread.tar"))
        XCTAssertTrue(form.contains("delete=1"))
    }

    func testF45RebootAndResetFirmwareWithPingRecoveryAndDisconnect() async throws {
        let pingCount = M4aLockedValue<Int>(0)
        let recordedMethods = M4aLockedValue<[String]>([])
        let recordedRebootDelay = M4aLockedValue<Int?>(nil)

        let session = makeHTTPMockSession { request in
            let url = try XCTUnwrap(request.url)
            if url.path == "/ping.svg" {
                let count = pingCount.withLock { val in
                    val += 1
                    return val
                }
                let code = count >= 2 ? 200 : 503
                let resp = HTTPURLResponse(url: url, statusCode: code, httpVersion: "HTTP/1.1", headerFields: nil)!
                return (resp, Data())
            }

            if url.path == "/rpc" {
                let body = M2MockURLProtocol.readBody(from: request)
                let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
                let id = json?["id"] as? Int ?? 1
                let method = json?["method"] as? String ?? ""

                switch method {
                case "challenge":
                    return try M2MockURLProtocol.jsonResult(id: id, result: ["alg": 5, "salt": "testsalt", "nonce": "testnonce", "hash-method": "sha256"], url: url)
                case "login":
                    return try M2MockURLProtocol.jsonResult(id: id, result: ["sid": "sid-reset-test"], url: url)
                case "call":
                    let params = json?["params"] as? [Any]
                    let mod = params?[1] as? String ?? ""
                    let rpcMethod = params?[2] as? String ?? ""
                    recordedMethods.withLock { $0.append("\(mod).\(rpcMethod)") }
                    if mod == "system", rpcMethod == "reboot", let obj = params?[3] as? [String: Any] {
                        recordedRebootDelay.set(obj["delay"] as? Int)
                    }
                    return try M2MockURLProtocol.jsonResult(id: id, result: [:], url: url)
                default:
                    return try M2MockURLProtocol.jsonResult(id: id, result: [:], url: url)
                }
            }

            throw URLError(.badURL)
        }

        let client = RPCClient(session: session)
        let appVM = RouterAppViewModel(rpcClient: client, keychain: InMemoryCredentialsStore(), toastManager: ToastManager())
        appVM.host = "192.168.8.1"
        appVM.username = "root"
        appVM.password = "goodpassword"
        await appVM.connectAndSave(persistToKeychain: false)
        XCTAssertTrue(appVM.connectionState.isConnected)

        let vm = SystemAdminViewModel(
            rpcClient: client,
            toastManager: ToastManager(),
            timing: .init(
                onlineUpgradePollInterval: .milliseconds(5),
                pingRetryInterval: .milliseconds(10),
                maxPingAttempts: 6
            )
        )

        let rebooted = await vm.rebootRouter(appViewModel: appVM)
        XCTAssertTrue(rebooted)
        XCTAssertEqual(recordedRebootDelay.get(), 1)
        XCTAssertTrue(recordedMethods.get().contains("system.reboot"))
        XCTAssertEqual(appVM.connectionState, .disconnected)

        for _ in 0..<50 where !vm.rebootRecoverySucceeded {
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertTrue(vm.rebootRecoverySucceeded)
        XCTAssertGreaterThanOrEqual(pingCount.get(), 2)

        pingCount.set(0)
        let resetOK = await vm.resetFirmware(appViewModel: appVM)
        XCTAssertTrue(resetOK)
        XCTAssertTrue(recordedMethods.get().contains("system.reset_firmware"))
        for _ in 0..<50 where !vm.rebootRecoverySucceeded {
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertTrue(vm.rebootRecoverySucceeded)
    }

    func testF45AllStaticDestinationsAndWebSocketURLBuilder() {
        XCTAssertEqual(SidebarHubGroup.allCases.count, 6)
        XCTAssertEqual(SidebarDestination.routerStaticDestinations.count, 47)
        XCTAssertEqual(SidebarDestination.staticDestinations.count, 48)

        for group in SidebarHubGroup.allCases {
            let hubs = SidebarHub.staticHubs(for: group)
            XCTAssertFalse(hubs.isEmpty, "Group \(group.rawValue) has no hubs")
        }

        let systemDestinations = SidebarHub.staticHubs(for: .system).flatMap(\.orderedDestinations)
        XCTAssertEqual(systemDestinations.count, 11)
        XCTAssertTrue(systemDestinations.contains(.logView))
        XCTAssertTrue(systemDestinations.contains(.networkQuality))
        XCTAssertTrue(systemDestinations.contains(.securityScan))
        XCTAssertTrue(systemDestinations.contains(.reset))
        XCTAssertTrue(systemDestinations.contains(.advancedLuCI))
        XCTAssertFalse(systemDestinations.contains(.connectionSettings))
        XCTAssertTrue(SidebarDestination.appLevelDestinations.contains(.connectionSettings))

        let httpCreds = RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "pw")
        XCTAssertEqual(
            httpCreds.webSocketURL(path: "/ws", queryItems: [URLQueryItem(name: "sid", value: "abc")])?.absoluteString,
            "ws://192.168.8.1/ws?sid=abc"
        )

        let httpsCreds = RouterCredentials(host: "192.168.8.1", useHTTPS: true, username: "root", password: "pw")
        XCTAssertEqual(
            httpsCreds.webSocketURL(path: "/ws", queryItems: [URLQueryItem(name: "sid", value: "xyz")])?.absoluteString,
            "wss://192.168.8.1/ws?sid=xyz"
        )
    }

    // MARK: - M4b Iteration 2 Remediation Regression Tests

    func testF45RemediationChallenge1RejectsNonTopicAndNullDataFramesPreservingScanStatus() async throws {
        let nonTopicFrames: [Data] = [
            Data(#"{"cmd":"pong"}"#.utf8),
            Data(#"{"type":"ping"}"#.utf8),
            Data(#"{"status":"ok"}"#.utf8),
            Data(#"{}"#.utf8),
            Data(#"{"name":"security-scan.status","data":null}"#.utf8),
            Data(#"{"name":"security-scan.status","data":"pong"}"#.utf8),
            Data(#"{"name":"security-scan.status"}"#.utf8),
            Data(#"{"name":"mesh.status","data":{"score":10}}"#.utf8),
            Data("pong".utf8)
        ]

        for frame in nonTopicFrames {
            XCTAssertNil(
                RPCClient.extractWebSocketTopicPayload(from: frame, expectedTopic: "security-scan.status"),
                "Expected nil for frame: \(String(decoding: frame, as: UTF8.self))"
            )
            XCTAssertThrowsError(
                try SecurityScanStatusPayload.decodeFromWebSocketData(frame),
                "Expected DecodingError for frame: \(String(decoding: frame, as: UTF8.self))"
            )
        }

        let emptyInnerEnvelope = Data(#"{"name":"security-scan.status","data":{}}"#.utf8)
        XCTAssertThrowsError(try SecurityScanStatusPayload.decodeFromWebSocketData(emptyInnerEnvelope))

        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            try M2MockURLProtocol.jsonResult(id: call.id, result: [:], url: call.url)
        }
        let streamContinuation = M4aLockedValue<AsyncThrowingStream<Data, Error>.Continuation?>(nil)
        let vm = SystemAdminViewModel(
            rpcClient: client,
            toastManager: ToastManager(),
            webSocketSubscriber: { _ in
                AsyncThrowingStream { continuation in
                    streamContinuation.set(continuation)
                }
            }
        )

        vm.startSecurityScanSubscription()
        for _ in 0..<40 where streamContinuation.get() == nil {
            try await Task.sleep(for: .milliseconds(5))
        }

        let validFrame = Data(#"""
        {"name":"security-scan.status","data":{"score":65,"level":"danger","high_risk_count":1,"medium_risk_count":0,"safe_count":18,"scanning":false,"items":[{"id":"wan_ssh","status":"5","param":{"ssh":true}}]}}
        """#.utf8)
        streamContinuation.get()?.yield(validFrame)
        for _ in 0..<40 where vm.securityScanStatus == nil {
            try await Task.sleep(for: .milliseconds(5))
        }
        XCTAssertEqual(vm.securityScanStatus?.score, 65)
        XCTAssertEqual(vm.securityScanStatus?.items.count, 1)

        for frame in nonTopicFrames {
            streamContinuation.get()?.yield(frame)
        }
        try await Task.sleep(for: .milliseconds(30))

        XCTAssertEqual(vm.securityScanStatus?.score, 65)
        XCTAssertEqual(vm.securityScanStatus?.items.count, 1)
        XCTAssertEqual(vm.securityScanStatus?.items.first?.id, "wan_ssh")
        vm.stopSecurityScanSubscription()
    }

    func testF45RemediationChallenge2SecurityScanIsJumpActionAndTailscaleZerotierParity() throws {
        let explicitFalseJSON = Data(#"""
        {
          "score": 70,
          "items": [
            {"id": "firmware_upgrade", "status": "4", "is_jump": false},
            {"id": "wifi_main", "status": "5", "is_jump": "false"},
            {"id": "admin_password", "status": "5", "is_jump": 0},
            {"id": "tailscale", "status": "4", "is_jump": false},
            {"id": "zerotier", "status": "4"}
          ]
        }
        """#.utf8)
        let payload = try JSONDecoder().decode(SecurityScanStatusPayload.self, from: explicitFalseJSON)
        XCTAssertEqual(payload.items.count, 5)
        for item in payload.items {
            XCTAssertFalse(item.isJumpAction, "Expected isJumpAction == false for \(item.id)")
        }

        let tailscaleOmittedOrFalse = try XCTUnwrap(payload.items.first(where: { $0.id == "tailscale" }))
        let zerotierOmitted = try XCTUnwrap(payload.items.first(where: { $0.id == "zerotier" }))
        XCTAssertEqual(tailscaleOmittedOrFalse.metadata?.confirmable, true)
        XCTAssertEqual(zerotierOmitted.metadata?.confirmable, true)
        XCTAssertNotEqual(tailscaleOmittedOrFalse.actionButtonTitle, L10n.System.Admin.goToSettings)
        XCTAssertNotEqual(zerotierOmitted.actionButtonTitle, L10n.System.Admin.goToSettings)
        XCTAssertEqual(tailscaleOmittedOrFalse.actionButtonTitle, L10n.System.Admin.disableTailscale)
        XCTAssertEqual(zerotierOmitted.actionButtonTitle, L10n.System.Admin.disableZerotier)

        let explicitTrueJSON = Data(#"""
        {
          "score": 85,
          "items": [
            {"id": "tailscale", "status": "4", "is_jump": true},
            {"id": "zerotier", "status": "4", "is_jump": 1},
            {"id": "firmware_upgrade", "status": "4", "is_jump": "1"}
          ]
        }
        """#.utf8)
        let jumpPayload = try JSONDecoder().decode(SecurityScanStatusPayload.self, from: explicitTrueJSON)
        for item in jumpPayload.items {
            XCTAssertTrue(item.isJumpAction, "Expected isJumpAction == true for \(item.id)")
            XCTAssertEqual(item.actionButtonTitle, L10n.System.Admin.goToSettings)
        }
    }

    func testF45RemediationChallenge3FormatBoundedLogTrailingNewlineAndByteCap() {
        let exact800WithTrailingNewline = (1...800).map { "line-\($0)" }.joined(separator: "\n") + "\n"
        let exactBounded = SystemAdminValidation.formatBoundedLog(exact800WithTrailingNewline, maxLines: 800)
        XCTAssertEqual(exactBounded.totalLineCount, 800)
        XCTAssertEqual(exactBounded.displayedLineCount, 800)
        XCTAssertFalse(exactBounded.isTruncated)
        XCTAssertTrue(exactBounded.displayedText.hasPrefix("line-1\n"))
        XCTAssertTrue(exactBounded.displayedText.hasSuffix("line-800"))

        let lines801WithTrailingNewline = (1...801).map { "line-\($0)" }.joined(separator: "\n") + "\n"
        let truncated801 = SystemAdminValidation.formatBoundedLog(lines801WithTrailingNewline, maxLines: 800)
        XCTAssertEqual(truncated801.totalLineCount, 801)
        XCTAssertEqual(truncated801.displayedLineCount, 800)
        XCTAssertTrue(truncated801.isTruncated)
        XCTAssertTrue(truncated801.displayedText.hasPrefix("line-2\n"))
        XCTAssertTrue(truncated801.displayedText.hasSuffix("line-801"))

        let multiByteSingleLine = String(repeating: "中", count: 200_000) // 600,000 UTF-8 bytes (>512 KB)
        let byteBounded = SystemAdminValidation.formatBoundedLog(multiByteSingleLine)
        XCTAssertEqual(byteBounded.totalLineCount, 1)
        XCTAssertEqual(byteBounded.displayedLineCount, 1)
        XCTAssertEqual(byteBounded.totalByteCount, 600_000)
        XCTAssertTrue(byteBounded.isTruncated)
        XCTAssertLessThanOrEqual(byteBounded.displayedText.utf8.count, BoundedLogContent.defaultMaxBytes)
        XCTAssertFalse(byteBounded.displayedText.contains("\u{FFFD}"))
    }

    func testF45RemediationChallenge4PingPollingResetAndTimeoutExhaustion() async throws {
        XCTAssertEqual(SystemAdminViewModel.TimingConfiguration.production.maxPingAttempts, 90)

        let pingReturnsOK = M4aLockedValue<Bool>(true)
        let pingCount = M4aLockedValue<Int>(0)
        let session = makeHTTPMockSession { request in
            let url = try XCTUnwrap(request.url)
            if url.path == "/ping.svg" {
                pingCount.withLock { $0 += 1 }
                let code = pingReturnsOK.get() ? 200 : 503
                let resp = HTTPURLResponse(url: url, statusCode: code, httpVersion: "HTTP/1.1", headerFields: nil)!
                return (resp, Data())
            }
            if url.path == "/rpc" {
                let body = M2MockURLProtocol.readBody(from: request)
                let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
                let id = json?["id"] as? Int ?? 1
                let method = json?["method"] as? String ?? ""
                switch method {
                case "challenge":
                    return try M2MockURLProtocol.jsonResult(id: id, result: ["alg": 5, "salt": "testsalt", "nonce": "testnonce", "hash-method": "sha256"], url: url)
                case "login":
                    return try M2MockURLProtocol.jsonResult(id: id, result: ["sid": "sid-timeout-test"], url: url)
                default:
                    return try M2MockURLProtocol.jsonResult(id: id, result: [:], url: url)
                }
            }
            throw URLError(.badURL)
        }

        let client = RPCClient(session: session)
        _ = try await client.login(credentials: RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword"))

        let vm = SystemAdminViewModel(
            rpcClient: client,
            toastManager: ToastManager(),
            timing: .init(
                onlineUpgradePollInterval: .milliseconds(5),
                pingRetryInterval: .milliseconds(5),
                maxPingAttempts: 3
            )
        )

        let rebooted = await vm.rebootRouter()
        XCTAssertTrue(rebooted)
        for _ in 0..<40 where !vm.rebootRecoverySucceeded {
            try await Task.sleep(for: .milliseconds(5))
        }
        XCTAssertTrue(vm.rebootRecoverySucceeded)
        XCTAssertNil(vm.rebootRecoveryTimeoutMessage)

        vm.stopPingPolling()
        XCTAssertFalse(vm.isWaitingForRebootRecovery)
        XCTAssertFalse(vm.rebootRecoverySucceeded)
        XCTAssertNil(vm.rebootRecoveryTimeoutMessage)
        XCTAssertNil(vm.resetRebootActionLabel)

        pingReturnsOK.set(false)
        pingCount.set(0)
        _ = try await client.login(credentials: RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword"))
        let resetOK = await vm.resetFirmware()
        XCTAssertTrue(resetOK)
        for _ in 0..<60 where vm.isWaitingForRebootRecovery {
            try await Task.sleep(for: .milliseconds(5))
        }
        XCTAssertFalse(vm.isWaitingForRebootRecovery)
        XCTAssertFalse(vm.rebootRecoverySucceeded)
        XCTAssertEqual(pingCount.get(), 3)
        XCTAssertNotNil(vm.rebootRecoveryTimeoutMessage)

        vm.stopPingPolling()
        XCTAssertNil(vm.rebootRecoveryTimeoutMessage)
    }

    // MARK: - Helpers

    private func makeHTTPMockSession(
        handler: @escaping @Sendable (URLRequest) throws -> (HTTPURLResponse, Data)
    ) -> URLSession {
        M4aMockHTTPProtocol.setHandler(handler)
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [M4aMockHTTPProtocol.self]
        config.httpShouldSetCookies = false
        config.httpCookieAcceptPolicy = .never
        return URLSession(configuration: config)
    }
}

private final class M4aMockHTTPProtocol: URLProtocol, @unchecked Sendable {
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
        let active = Self.handler
        Self.lock.unlock()

        guard let active else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }

        do {
            let (response, data) = try active(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

private final class M4aLockedValue<T>: @unchecked Sendable {
    private let lock = NSLock()
    private var value: T

    init(_ value: T) {
        self.value = value
    }

    func get() -> T {
        lock.lock()
        defer { lock.unlock() }
        return value
    }

    func set(_ newValue: T) {
        lock.lock()
        value = newValue
        lock.unlock()
    }

    func withLock<R>(_ body: (inout T) -> R) -> R {
        lock.lock()
        defer { lock.unlock() }
        return body(&value)
    }
}

private final class InMemoryCredentialsStore: CredentialsStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var stored: RouterCredentials?

    func load() throws -> RouterCredentials? {
        lock.lock()
        defer { lock.unlock() }
        return stored
    }

    func save(_ credentials: RouterCredentials) throws {
        lock.lock()
        stored = credentials
        lock.unlock()
    }

    func delete() throws {
        lock.lock()
        stored = nil
        lock.unlock()
    }
}
