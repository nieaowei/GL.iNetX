import Foundation
import XCTest
@testable import GL_iNetX

@MainActor
final class T2_SystemTests: XCTestCase {
    private static let fastSystemTiming = SystemAdminViewModel.TimingConfiguration(
        onlineUpgradePollInterval: .milliseconds(5),
        pingRetryInterval: .milliseconds(5),
        maxPingAttempts: 2
    )

    private static let fastLuCITiming = LuCIPortalViewModel.TimingConfiguration(
        pollInterval: .milliseconds(5),
        initialInstallPollDelay: .zero
    )

    // MARK: - Feature #35: Overview Controls (Fan, LED, USB Protocol)

    func test_T2_35_A_fanTempBelowHardwareMinimum70() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = SystemAdminViewModel(rpcClient: client, toastManager: toast, timing: Self.fastSystemTiming)
        defer { vm.onDisappear() }

        let belowMin = await vm.saveFanConfig(temperature: 69, minimumTemperature: 70)
        XCTAssertFalse(belowMin)

        let aboveMax = await vm.saveFanConfig(temperature: 91, minimumTemperature: 70)
        XCTAssertFalse(aboveMax)

        XCTAssertFalse(harness.hasRPCCall(module: "fan", method: "set_config"))
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    func test_T2_35_B_fanWarnTempBelowTargetTempInformational() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = SystemAdminViewModel(rpcClient: client, toastManager: toast, timing: Self.fastSystemTiming)
        defer { vm.onDisappear() }

        let systemInfo = try JSONDecoder().decode(SystemInfoResponse.self, from: MT3600BEFixtures.data(MT3600BEFixtures.systemGetInfo))
        await vm.loadOverviewControls(systemInfo: systemInfo)
        XCTAssertEqual(vm.fanConfig?.warnTemperature, 75)

        // warn_temperature is informational only in SystemOverviewView; 70°C >= minimum 70°C saves cleanly
        XCTAssertTrue(SystemAdminValidation.validateFanTemperature(70, minimum: 70, maximum: 90))
        let saved = await vm.saveFanConfig(temperature: 70, minimumTemperature: 70)
        XCTAssertTrue(saved)
        XCTAssertEqual(vm.fanConfig?.temperature, 70)
    }

    func test_T2_35_C_ledHiddenWhenNoledTrue() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = SystemAdminViewModel(rpcClient: client, toastManager: toast, timing: Self.fastSystemTiming)
        defer { vm.onDisappear() }

        let noLEDJSON = MT3600BEFixtures.systemGetInfo.replacingOccurrences(of: #""noled": false"#, with: #""noled": true"#)
        let systemInfo = try JSONDecoder().decode(SystemInfoResponse.self, from: MT3600BEFixtures.data(noLEDJSON))
        XCTAssertFalse(systemInfo.supportsLED)

        await vm.loadOverviewControls(systemInfo: systemInfo)
        XCTAssertNil(vm.ledConfig)
        XCTAssertNil(vm.ledTimerConfig)
        XCTAssertFalse(harness.hasRPCCall(module: "led", method: "get_config"))
        XCTAssertFalse(harness.hasRPCCall(module: "timer", method: "get_led"))
    }

    func test_T2_35_D_usbInfoEmptyOrSetConfigError() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = SystemAdminViewModel(rpcClient: client, toastManager: toast, timing: Self.fastSystemTiming)
        defer { vm.onDisappear() }

        let systemInfo = try JSONDecoder().decode(SystemInfoResponse.self, from: MT3600BEFixtures.data(MT3600BEFixtures.systemGetInfo))
        harness.injectRawJSON(for: "system.get_usb_info", data: Data("[]".utf8))
        await vm.loadOverviewControls(systemInfo: systemInfo)
        XCTAssertTrue(vm.usbOptions.isEmpty)

        harness.injectAPIError(for: "system.set_usb_config", errCode: -1, errMsg: "USB config failed")
        let saved = await vm.saveUSBProtocol("usb2.0")
        XCTAssertFalse(saved)
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    func test_T2_35_E_fanHiddenWhenHardwareFanFalse() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = SystemAdminViewModel(rpcClient: client, toastManager: toast, timing: Self.fastSystemTiming)
        defer { vm.onDisappear() }

        let noFanJSON = MT3600BEFixtures.systemGetInfo.replacingOccurrences(of: #""fan": true"#, with: #""fan": false"#)
        let systemInfo = try JSONDecoder().decode(SystemInfoResponse.self, from: MT3600BEFixtures.data(noFanJSON))
        XCTAssertFalse(systemInfo.supportsFan)

        await vm.loadOverviewControls(systemInfo: systemInfo)
        XCTAssertNil(vm.fanStatus)
        XCTAssertNil(vm.fanConfig)
        XCTAssertFalse(harness.hasRPCCall(module: "fan", method: "get_status"))
        XCTAssertFalse(harness.hasRPCCall(module: "fan", method: "get_config"))
    }

    // MARK: - Feature #36: Firmware Upgrade, Local Upload & DPI Library

    func test_T2_36_A_upgradeOnlineUpToDateEmptyObject() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = SystemAdminViewModel(rpcClient: client, toastManager: toast, timing: Self.fastSystemTiming)
        defer { vm.onDisappear() }

        harness.injectRawJSON(for: "upgrade.check_firmware_online", data: MT3600BEFixtures.data(MT3600BEFixtures.upgradeOnlineUpToDate))
        let ok = await vm.checkFirmwareOnline()

        XCTAssertTrue(ok)
        XCTAssertTrue(vm.hasCheckedOnline)
        XCTAssertEqual(vm.onlineCheckResult?.hasNewVersion, false)
        XCTAssertEqual(toast.currentToast?.style, .success)
    }

    func test_T2_36_B_upgradeLocalFatalStatus4And9() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = SystemAdminViewModel(rpcClient: client, toastManager: toast, timing: Self.fastSystemTiming)
        defer { vm.onDisappear() }

        let firmwareBytes = Data("mock-firmware-image".utf8)

        harness.setLocalFirmwareCheckStatus(4)
        let checked4 = await vm.uploadAndCheckLocalFirmwareData(filename: "fw4.img", data: firmwareBytes)
        XCTAssertTrue(checked4)
        XCTAssertEqual(vm.localCheckResult?.checkStatus, .firmwareLarge)
        XCTAssertFalse(vm.localCheckResult?.checkStatus.allowsInstall ?? true)
        XCTAssertEqual(toast.currentToast?.style, .error)

        let flashBlocked4 = await vm.startLocalUpgrade(keepConfig: false, keepPackage: false)
        XCTAssertFalse(flashBlocked4)
        XCTAssertFalse(harness.hasRPCCall(module: "upgrade", method: "upgrade_local"))

        toast.dismiss()
        harness.setLocalFirmwareCheckStatus(8)
        let checked8 = await vm.uploadAndCheckLocalFirmwareData(filename: "fw8.img", data: firmwareBytes)
        XCTAssertTrue(checked8)
        XCTAssertEqual(vm.localCheckResult?.checkStatus, .platformUnpass)
        XCTAssertFalse(vm.localCheckResult?.checkStatus.allowsInstall ?? true)

        let flashBlocked8 = await vm.startLocalUpgrade(keepConfig: false, keepPackage: false)
        XCTAssertFalse(flashBlocked8)
        XCTAssertFalse(harness.hasRPCCall(module: "upgrade", method: "upgrade_local"))

        toast.dismiss()
        harness.setLocalFirmwareCheckStatus(9)
        let checked9 = await vm.uploadAndCheckLocalFirmwareData(filename: "fw9.img", data: firmwareBytes)
        XCTAssertTrue(checked9)
        XCTAssertEqual(vm.localCheckResult?.checkStatus, .notGL)
        XCTAssertTrue(vm.localCheckResult?.checkStatus.isWarning ?? false)
        XCTAssertFalse(vm.localUpgradeKeepConfig)
        XCTAssertEqual(toast.currentToast?.style, .info)
    }

    func test_T2_36_C_upgradeLocalWarningStatus1And2() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = SystemAdminViewModel(rpcClient: client, toastManager: toast, timing: Self.fastSystemTiming)
        defer { vm.onDisappear() }

        let firmwareBytes = Data("mock-firmware-image".utf8)

        harness.setLocalFirmwareCheckStatus(1)
        _ = await vm.uploadAndCheckLocalFirmwareData(filename: "older.img", data: firmwareBytes)
        XCTAssertEqual(vm.localCheckResult?.checkStatus, .oldVersion)
        XCTAssertTrue(vm.localCheckResult?.checkStatus.isWarning ?? false)
        XCTAssertTrue(vm.localCheckResult?.checkStatus.allowsInstall ?? false)
        XCTAssertFalse(vm.localUpgradeKeepConfig)
        XCTAssertEqual(toast.currentToast?.style, .info)

        toast.dismiss()
        harness.setLocalFirmwareCheckStatus(2)
        _ = await vm.uploadAndCheckLocalFirmwareData(filename: "nokeep.img", data: firmwareBytes)
        XCTAssertEqual(vm.localCheckResult?.checkStatus, .advisedNotKeepSetting)
        XCTAssertTrue(vm.localCheckResult?.checkStatus.isWarning ?? false)
        XCTAssertTrue(vm.localCheckResult?.checkStatus.allowsInstall ?? false)
        XCTAssertFalse(vm.localUpgradeKeepConfig)
        XCTAssertEqual(toast.currentToast?.style, .info)
    }

    func test_T2_36_D_upgradeUpload413And507() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = SystemAdminViewModel(rpcClient: client, toastManager: toast, timing: Self.fastSystemTiming)
        defer { vm.onDisappear() }

        let firmwareBytes = Data("mock-firmware-image".utf8)

        harness.injectedUploadHTTPStatus = 413
        let ok413 = await vm.uploadAndCheckLocalFirmwareData(filename: "huge.img", data: firmwareBytes)
        XCTAssertFalse(ok413)
        XCTAssertFalse(harness.hasRPCCall(module: "upgrade", method: "check_firmware_local"))
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(toast.currentToast?.message.contains("413") ?? false)

        toast.dismiss()
        harness.injectedUploadHTTPStatus = 507
        let ok507 = await vm.uploadAndCheckLocalFirmwareData(filename: "oom.img", data: firmwareBytes)
        XCTAssertFalse(ok507)
        XCTAssertFalse(harness.hasRPCCall(module: "upgrade", method: "check_firmware_local"))
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(toast.currentToast?.message.contains("507") ?? false)
    }

    func test_T2_36_E_dpiLibAlreadyLatestErrMinus8() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = SystemAdminViewModel(rpcClient: client, toastManager: toast, timing: Self.fastSystemTiming)
        defer { vm.onDisappear() }

        harness.injectRawJSON(for: "dpi.set_lib_upgrade", data: MT3600BEFixtures.data(MT3600BEFixtures.dpiLibUpgradeAlreadyLatest))
        let ok = await vm.upgradeDPILib()

        XCTAssertTrue(ok)
        XCTAssertEqual(toast.currentToast?.style, .info)
    }

    // MARK: - Feature #37: Admin Password, Timezone, Scheduled Tasks

    func test_T2_37_A_passwordLengthBelow10OrAbove63() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = SystemAdminViewModel(rpcClient: client, toastManager: toast, timing: Self.fastSystemTiming)
        defer { vm.onDisappear() }

        let tooShort = await vm.changeAdminPassword(
            oldPassword: "goodpassword",
            newPassword: "Short123!",
            confirmPassword: "Short123!"
        )
        XCTAssertFalse(tooShort)
        XCTAssertNotNil(vm.passwordErrorMessage)

        let tooLong = await vm.changeAdminPassword(
            oldPassword: "goodpassword",
            newPassword: String(repeating: "A1", count: 32), // 64 chars
            confirmPassword: String(repeating: "A1", count: 32)
        )
        XCTAssertFalse(tooLong)
        XCTAssertFalse(harness.hasRPCCall(module: "system", method: "set_password"))
    }

    func test_T2_37_B_passwordWrongOldPasswordErrMinus1() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = SystemAdminViewModel(rpcClient: client, toastManager: toast, timing: Self.fastSystemTiming)
        defer { vm.onDisappear() }

        harness.injectAPIError(for: "system.set_password", errCode: -1, errMsg: "Incorrect old password")
        let ok = await vm.changeAdminPassword(
            oldPassword: "wrongpassword",
            newPassword: "NewSecurePass123",
            confirmPassword: "NewSecurePass123"
        )

        XCTAssertFalse(ok)
        XCTAssertNotNil(vm.passwordErrorMessage)
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    func test_T2_37_C_passwordMismatchConfirmation() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = SystemAdminViewModel(rpcClient: client, toastManager: toast, timing: Self.fastSystemTiming)
        defer { vm.onDisappear() }

        let ok = await vm.changeAdminPassword(
            oldPassword: "goodpassword",
            newPassword: "NewSecurePass123",
            confirmPassword: "DifferentPass123"
        )

        XCTAssertFalse(ok)
        XCTAssertNotNil(vm.passwordErrorMessage)
        XCTAssertFalse(harness.hasRPCCall(module: "system", method: "set_password"))
    }

    func test_T2_37_D_timezoneInvalidEmptyZonename() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = SystemAdminViewModel(rpcClient: client, toastManager: toast, timing: Self.fastSystemTiming)
        defer { vm.onDisappear() }

        let ok = await vm.saveTimezone(zonename: "   ", timezone: "UTC")
        XCTAssertFalse(ok)
        XCTAssertFalse(harness.hasRPCCall(module: "system", method: "set_timezone_config"))
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    func test_T2_37_E_timerScreenNeverCalledWhenLCDSchedFalse() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = SystemAdminViewModel(rpcClient: client, toastManager: toast, timing: Self.fastSystemTiming)
        defer { vm.onDisappear() }

        let systemInfo = try JSONDecoder().decode(SystemInfoResponse.self, from: MT3600BEFixtures.data(MT3600BEFixtures.systemGetInfo))
        XCTAssertFalse(systemInfo.supportsLCDSchedule)

        await vm.loadTimedTasks(systemInfo: systemInfo)
        XCTAssertTrue(vm.hasLoadedTimedTasks)
        XCTAssertTrue(vm.wifiBandTimerDrafts.contains(where: { $0.isMLD }))
        XCTAssertFalse(harness.hasRPCCall(module: "timer", method: "get_screen"))
        XCTAssertFalse(harness.hasRPCCall(module: "timer", method: "set_screen"))

        // Equal on/off time rejected on LED timer when enabled
        let equalLEDTimer = LEDPowerTimerConfig(
            enable: true,
            turnonHour: "07",
            turnonMin: "00",
            turnoffHour: "07",
            turnoffMin: "00",
            week: [0, 1, 2]
        )
        let savedEqual = await vm.saveLEDTimer(equalLEDTimer)
        XCTAssertFalse(savedEqual)
        XCTAssertFalse(harness.hasRPCCall(module: "timer", method: "set_led"))
    }

    // MARK: - Feature #38: Physical Toggle Switch (`gpio-465`)

    func test_T2_38_A_switchButtonSyncStatus0PromptsConfirm() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = SystemAdminViewModel(rpcClient: client, toastManager: toast, timing: Self.fastSystemTiming)
        defer { vm.onDisappear() }

        harness.setSwitchButtonSyncStatus(0)
        await vm.loadSwitchButton()

        let appliedImmediate = await vm.applySwitchButton(funcName: "tor", subFunc: nil)
        XCTAssertFalse(appliedImmediate)
        XCTAssertEqual(vm.pendingSyncConfirmation, SwitchButtonPendingSyncConfirmation(funcName: "tor", subFunc: nil))
        XCTAssertFalse(harness.hasRPCCall(module: "switch-button", method: "set_config"))

        let confirmed = await vm.confirmSwitchButtonSync(sync: true)
        XCTAssertTrue(confirmed)
        XCTAssertNil(vm.pendingSyncConfirmation)
        XCTAssertTrue(harness.hasRPCCall(module: "switch-button", method: "set_config"))
        XCTAssertEqual(vm.switchConfig.funcName, "tor")
    }

    func test_T2_38_B_switchButtonHiddenWhenNoGPIO() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let credsStore = MockCredentialsStore()
        let appVM = RouterAppViewModel(rpcClient: client, keychain: credsStore)

        let noPeripheralsJSON = MT3600BEFixtures.systemGetInfo
            .replacingOccurrences(of: #""switch_button": "gpio-465""#, with: #""switch_button": """#)
            .replacingOccurrences(of: #""fan": true"#, with: #""fan": false"#)
            .replacingOccurrences(of: #""noled": false"#, with: #""noled": true"#)
            .replacingOccurrences(of: #""usb3": "2-1""#, with: #""usb3": """#)
        let systemInfo = try JSONDecoder().decode(SystemInfoResponse.self, from: MT3600BEFixtures.data(noPeripheralsJSON))
        XCTAssertFalse(systemInfo.supportsPhysicalSwitch)
        XCTAssertFalse(systemInfo.supportsFan)
        XCTAssertFalse(systemInfo.supportsLED)

        appVM.systemInfo = systemInfo
        let systemDestinations = appVM.visibleDestinations(for: .system)
        XCTAssertFalse(systemDestinations.contains(.switchButton))
    }

    func test_T2_38_C_switchButtonEmptyFuncsList() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = SystemAdminViewModel(rpcClient: client, toastManager: toast, timing: Self.fastSystemTiming)
        defer { vm.onDisappear() }

        harness.injectRawJSON(for: "switch-button.get_funcs", data: Data(#"{"funcs":[]}"#.utf8))
        await vm.loadSwitchButton()

        XCTAssertTrue(vm.hasLoadedSwitchButton)
        XCTAssertTrue(vm.switchFuncs.isEmpty)
        XCTAssertEqual(vm.selectedSwitchFuncDraft, "none")
        XCTAssertNil(vm.switchButtonErrorMessage)
    }

    func test_T2_38_D_switchButtonSetConfigRPCError() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = SystemAdminViewModel(rpcClient: client, toastManager: toast, timing: Self.fastSystemTiming)
        defer { vm.onDisappear() }

        harness.setSwitchButtonSyncStatus(1)
        await vm.loadSwitchButton()
        harness.injectAPIError(for: "switch-button.set_config", errCode: -1, errMsg: "Failed to bind switch")

        let ok = await vm.applySwitchButton(funcName: "led", subFunc: nil)
        XCTAssertFalse(ok)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertEqual(vm.switchConfig.funcName, "none")
    }

    func test_T2_38_E_switchButtonMissingSubFuncForWiFi() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = SystemAdminViewModel(rpcClient: client, toastManager: toast, timing: Self.fastSystemTiming)
        defer { vm.onDisappear() }

        harness.setSwitchButtonSyncStatus(1)
        await vm.loadSwitchButton()

        XCTAssertEqual(vm.normalizedSubFunc(for: "wifi", candidate: nil), "main_wifi")
        let ok = await vm.applySwitchButton(funcName: "wifi", subFunc: nil)
        XCTAssertTrue(ok)

        let setCall = try XCTUnwrap(harness.rpcCalls(for: "switch-button.set_config").last)
        XCTAssertEqual(setCall.paramsDictionary()["func"] as? String, "wifi")
        XCTAssertEqual(setCall.paramsDictionary()["sub_func"] as? String, "main_wifi")
    }

    // MARK: - Feature #39: Logs, Security Scan, Reset/Reboot & LuCI

    func test_T2_39_A_logsEmptyCrashAndExportDownloadFail() async throws {
        let sessionID = UUID().uuidString
        defer { HarnessMockURLProtocol.removeHandler(forSessionID: sessionID) }

        HarnessMockURLProtocol.setHandler({ request in
            guard let url = request.url else { return .failure(URLError(.badURL)) }
            if url.path == "/download" {
                return .response(statusCode: 404, headers: ["Content-Type": "text/plain"], body: Data("Not Found".utf8))
            }
            if url.path == "/rpc" {
                let body = HarnessMockURLProtocol.readBody(from: request)
                let json = (try? JSONSerialization.jsonObject(with: body) as? [String: Any]) ?? [:]
                let id = (json["id"] as? Int) ?? 1
                let topMethod = (json["method"] as? String) ?? ""
                if topMethod == "challenge" {
                    return .response(statusCode: 200, headers: ["Content-Type": "application/json"], body: MT3600BEFixtures.rpcEnvelope(id: id, resultJSON: MT3600BEFixtures.challengeAlg5))
                }
                if topMethod == "login" {
                    return .response(statusCode: 200, headers: ["Content-Type": "application/json"], body: MT3600BEFixtures.rpcEnvelope(id: id, resultJSON: MT3600BEFixtures.loginSuccess))
                }
                let params = (json["params"] as? [Any]) ?? []
                let method = params.count > 2 ? (params[2] as? String ?? "") : ""
                if method == "get_crash_log" {
                    return .response(statusCode: 200, headers: ["Content-Type": "application/json"], body: MT3600BEFixtures.rpcEnvelope(id: id, resultJSON: MT3600BEFixtures.logreadCrashLogEmpty))
                }
                return .response(statusCode: 200, headers: ["Content-Type": "application/json"], body: MT3600BEFixtures.rpcEnvelope(id: id, resultJSON: "{}"))
            }
            return .response(statusCode: 404, headers: ["Content-Type": "text/plain"], body: Data())
        }, forSessionID: sessionID)

        let session = HarnessMockURLProtocol.makeSession(sessionID: sessionID, delegate: LANTrustDelegate())
        let client = RPCClient(session: session)
        _ = try await client.login(credentials: RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword"))

        let toast = ToastManager()
        let vm = SystemAdminViewModel(rpcClient: client, toastManager: toast, timing: Self.fastSystemTiming)
        defer { vm.onDisappear() }

        vm.selectedLogTab = .crash
        let fetched = await vm.fetchActiveLogTab()
        XCTAssertTrue(fetched)
        XCTAssertEqual(vm.crashLogContent, .empty)
        XCTAssertEqual(vm.crashLogContent.totalLineCount, 0)

        // Keyword filter rejects unsafe characters
        vm.updateLogKeywordInput("safe_keyword")
        XCTAssertEqual(vm.logKeywordFilter, "safe_keyword")
        vm.updateLogKeywordInput("bad;rm -rf")
        XCTAssertEqual(vm.logKeywordFilter, "safe_keyword")

        // /download HTTP 404 returns nil and shows error toast
        let exported = await vm.exportLogs(includeDebug: false)
        XCTAssertNil(exported)
        XCTAssertFalse(vm.isExportingLogs)
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    func test_T2_39_B_securityScanFixItemError() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = SystemAdminViewModel(rpcClient: client, toastManager: toast, timing: Self.fastSystemTiming)
        defer { vm.onDisappear() }

        harness.injectAPIError(for: "security-scan.fix_item", errCode: -1, errMsg: "Failed to fix wan_ssh")
        let item = SecurityScanItem(id: "wan_ssh", status: "4")
        let fixed = await vm.fixSecurityItem(item)

        XCTAssertFalse(fixed)
        XCTAssertNil(vm.pendingFixingItemID)
        XCTAssertEqual(toast.currentToast?.style, .error)
    }

    func test_T2_39_C_luciInstallInsufficientFlash20002501() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let luciVM = LuCIPortalViewModel(rpcClient: client, toastManager: toast, timing: Self.fastLuCITiming)
        defer { luciVM.deactivate() }
        luciVM.activate()

        await luciVM.loadStatusAndPortal()
        XCTAssertEqual(luciVM.status, .notInstalled)

        harness.injectAPIError(for: "luci.install_luci", errCode: 20002501, errMsg: "Insufficient flash storage")
        let installed = await luciVM.installLuCI()

        XCTAssertFalse(installed)
        XCTAssertEqual(luciVM.status, .notInstalled)
        XCTAssertEqual(toast.currentToast?.style, .error)
        XCTAssertTrue(toast.currentToast?.message.contains("20002501") ?? false)
    }

    func test_T2_39_D_luciStatus4DownloadFailed() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let luciVM = LuCIPortalViewModel(rpcClient: client, toastManager: toast, timing: Self.fastLuCITiming)
        defer { luciVM.deactivate() }
        luciVM.activate()

        harness.luciStatus = 4
        await luciVM.loadStatusAndPortal()

        XCTAssertTrue(luciVM.hasLoadedStatus)
        XCTAssertEqual(luciVM.status, .downloadFailed)
        XCTAssertNil(luciVM.targetURL)
        XCTAssertTrue(luciVM.cookies.isEmpty)
        XCTAssertFalse(harness.hasRPCCall(module: "local-access", method: "get_config"))
        XCTAssertTrue(harness.recordedHTTPRequests.filter { $0.path.contains("/cgi-bin/luci") }.isEmpty)
    }

    func test_T2_39_E_rebootAndResetRequireExplicitConfirmation() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let credsStore = MockCredentialsStore(
            initial: RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword")
        )
        let appVM = RouterAppViewModel(rpcClient: client, keychain: credsStore)
        appVM.loadSavedCredentialsIntoForm()
        let vm = SystemAdminViewModel(rpcClient: client, toastManager: appVM.toastManager, timing: Self.fastSystemTiming)
        defer { vm.onDisappear() }

        // Normal bootstrap/overview refresh never invokes reboot or reset_firmware
        await appVM.connectAndSave(persistToKeychain: false)
        XCTAssertFalse(harness.hasRPCCall(module: "system", method: "reboot"))
        XCTAssertFalse(harness.hasRPCCall(module: "system", method: "reset_firmware"))

        // Reset failure surfaces error toast and clears action state
        harness.injectAPIError(for: "system.reset_firmware", errCode: -1, errMsg: "Reset failed")
        let resetOK = await vm.resetFirmware(appViewModel: appVM)
        XCTAssertFalse(resetOK)
        XCTAssertFalse(vm.isResettingFirmware)
        XCTAssertNil(vm.resetRebootActionLabel)
        XCTAssertEqual(appVM.toastManager.currentToast?.style, .error)

        // Explicit reboot disconnects appVM cleanly
        let rebootOK = await vm.rebootRouter(appViewModel: appVM)
        vm.stopPingPolling()
        XCTAssertTrue(rebootOK)
        XCTAssertEqual(appVM.connectionState, .disconnected)
        XCTAssertTrue(harness.hasRPCCall(module: "system", method: "reboot"))
    }
}
