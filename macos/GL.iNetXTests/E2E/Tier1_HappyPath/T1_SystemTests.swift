import Foundation
import WebKit
import XCTest
@testable import GL_iNetX

@MainActor
final class T1_SystemTests: XCTestCase {
    private func makeFastSystemAdminViewModel(
        client: RPCClient,
        toast: ToastManager,
        webSocketSubscriber: SystemAdminViewModel.WebSocketTopicSubscriber? = nil
    ) -> SystemAdminViewModel {
        SystemAdminViewModel(
            rpcClient: client,
            toastManager: toast,
            timing: SystemAdminViewModel.TimingConfiguration(
                onlineUpgradePollInterval: .milliseconds(5),
                pingRetryInterval: .milliseconds(5),
                maxPingAttempts: 3
            ),
            webSocketSubscriber: webSocketSubscriber
        )
    }

    private func makeFastLuCIViewModel(client: RPCClient, toast: ToastManager) -> LuCIPortalViewModel {
        LuCIPortalViewModel(
            rpcClient: client,
            toastManager: toast,
            timing: LuCIPortalViewModel.TimingConfiguration(
                pollInterval: .milliseconds(5),
                initialInstallPollDelay: .milliseconds(5)
            )
        )
    }

    // MARK: - Feature #35: Overview Controls (Fan, LED, USB Protocol) (T1-35-A..E)

    func test_T1_35_A_fanLoadStatusAndSaveTargetTemp() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastSystemAdminViewModel(client: client, toast: toast)
        defer { vm.onDisappear() }

        let info = try await client.getSystemInfo()
        await vm.loadOverviewControls(systemInfo: info)

        XCTAssertTrue(vm.hasLoadedOverviewControls)
        XCTAssertEqual(vm.fanConfig?.temperature, 75)
        XCTAssertEqual(vm.fanTemperatureDraft, 75)

        let saved = await vm.saveFanConfig(temperature: 70, minimumTemperature: 70)
        XCTAssertTrue(saved)
        XCTAssertEqual(vm.fanConfig?.temperature, 70)
        XCTAssertEqual(vm.fanTemperatureDraft, 70)
    }

    func test_T1_35_B_ledToggleOffAndOn() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastSystemAdminViewModel(client: client, toast: toast)
        defer { vm.onDisappear() }

        let info = try await client.getSystemInfo()
        await vm.loadOverviewControls(systemInfo: info)
        XCTAssertEqual(vm.ledConfig?.ledEnable, true)

        let ledOff = await vm.setLEDEnabled(false)
        XCTAssertTrue(ledOff)
        XCTAssertEqual(vm.ledConfig?.ledEnable, false)
        XCTAssertFalse(vm.ledEnableDraft)

        let ledOn = await vm.setLEDEnabled(true)
        XCTAssertTrue(ledOn)
        XCTAssertEqual(vm.ledConfig?.ledEnable, true)
        XCTAssertTrue(vm.ledEnableDraft)
    }

    func test_T1_35_C_usbInfoDirectArrayAndSwitchUSB2To3() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastSystemAdminViewModel(client: client, toast: toast)
        defer { vm.onDisappear() }

        let info = try await client.getSystemInfo()
        await vm.loadOverviewControls(systemInfo: info)

        XCTAssertEqual(vm.usbOptions.count, 2)
        XCTAssertEqual(vm.usbOptions.map(\.value), ["usb2.0", "usb3.0"])
        XCTAssertEqual(vm.usbConfig?.protocolType, "usb3.0")

        let usbSaved = await vm.saveUSBProtocol("usb2.0")
        XCTAssertTrue(usbSaved)
        XCTAssertEqual(vm.usbConfig?.protocolType, "usb2.0")
        XCTAssertEqual(vm.usbProtocolDraft, "usb2.0")
    }

    func test_T1_35_D_overviewCapabilityGatingHidesAbsentHardware() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()

        let info = try await client.getSystemInfo()

        XCTAssertTrue(info.supportsFan)
        XCTAssertTrue(info.supportsLED)
        XCTAssertTrue(info.supportsUSB)
        XCTAssertTrue(info.supportsUSB3)
        XCTAssertTrue(info.supportsPhysicalSwitch)
        XCTAssertFalse(info.supportsLCDSchedule)
        XCTAssertEqual(info.hardwareFeature?.screen, false)
        XCTAssertEqual(info.hardwareFeature?.microsd, "")
    }

    func test_T1_35_E_systemInfoBoardAndKernelMetadata() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()

        let info = try await client.getSystemInfo()

        XCTAssertEqual(info.model, "mt3600be")
        XCTAssertEqual(info.firmwareVersion, "4.11.0")
        XCTAssertEqual(info.boardInfo?.architecture, "ARMv8 Processor rev 4")
        XCTAssertEqual(info.boardInfo?.kernelVersion, "6.12.94")
        XCTAssertEqual(info.boardInfo?.hostname, "GL-MT3600BE")
    }

    // MARK: - Feature #36: Firmware Upgrade, Local Upload & DPI Lib (T1-36-A..E)

    func test_T1_36_A_upgradeCheckOnlineAndConfig() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastSystemAdminViewModel(client: client, toast: toast)
        defer { vm.onDisappear() }

        await vm.loadUpgradeState()
        XCTAssertTrue(vm.hasLoadedUpgrade)
        XCTAssertEqual(vm.upgradeConfig?.upgradeEnable, true)

        let onlineChecked = await vm.checkFirmwareOnline()
        XCTAssertTrue(onlineChecked)
        XCTAssertTrue(vm.hasCheckedOnline)
        XCTAssertEqual(vm.onlineCheckResult?.versionNew, "4.11.1")
        XCTAssertEqual(vm.onlineCheckResult?.hasNewVersion, true)
        XCTAssertEqual(vm.onlineCheckResult?.releaseNote, "Bug fixes")

        let autoCheckSaved = await vm.saveUpgradeAutoCheck(false)
        XCTAssertTrue(autoCheckSaved)
        XCTAssertEqual(vm.upgradeConfig?.upgradeEnable, false)
    }

    func test_T1_36_B_upgradeLocalUploadAndVerifyStatus0() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastSystemAdminViewModel(client: client, toast: toast)
        defer { vm.onDisappear() }

        let firmwareBytes = Data("GL-MT3600BE-MOCK-FIRMWARE-IMAGE".utf8)
        let ok = await vm.uploadAndCheckLocalFirmwareData(
            filename: "openwrt-mt3600be.img",
            data: firmwareBytes
        )

        XCTAssertTrue(ok)
        XCTAssertEqual(harness.uploadedFiles["/tmp/firmware.img"], firmwareBytes)
        XCTAssertEqual(vm.localCheckResult?.status, 0)
        XCTAssertEqual(vm.localCheckResult?.checkStatus, .pass)
        XCTAssertEqual(vm.localCheckResult?.sha256, "e3b0c44298fc1c149afbf4c8996fb924")
        XCTAssertTrue(vm.localUpgradeKeepConfig)
    }

    func test_T1_36_C_upgradeLocalFlashAndPingRecovery() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastSystemAdminViewModel(client: client, toast: toast)
        defer { vm.onDisappear() }

        let uploaded = await vm.uploadAndCheckLocalFirmwareData(
            filename: "openwrt-mt3600be.img",
            data: Data("firmware-binary".utf8)
        )
        XCTAssertTrue(uploaded)

        let started = await vm.startLocalUpgrade(keepConfig: true, keepPackage: false)
        XCTAssertTrue(started)
        try await Task.sleep(for: .milliseconds(50))

        XCTAssertTrue(harness.hasRPCCall(module: "upgrade", method: "upgrade_local"))
        let upgradeCall = try XCTUnwrap(harness.rpcCalls(for: "upgrade.upgrade_local").last)
        XCTAssertEqual(upgradeCall.paramsDictionary()["keep_config"] as? Bool, true)
        XCTAssertEqual(upgradeCall.paramsDictionary()["keep_package"] as? Bool, false)
        XCTAssertTrue(vm.rebootRecoverySucceeded)
        XCTAssertTrue(harness.recordedHTTPRequests.contains(where: { $0.path == "/ping.svg" }))
    }

    func test_T1_36_D_upgradeOnlineStatusAndCancel() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.injectRawJSON(for: "upgrade.upgrade_online", data: MT3600BEFixtures.data("{}"))
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastSystemAdminViewModel(client: client, toast: toast)
        defer { vm.onDisappear() }

        let started = await vm.startOnlineUpgrade(keepConfig: true, keepPackage: true)
        XCTAssertTrue(started)
        try await Task.sleep(for: .milliseconds(40))

        XCTAssertTrue(harness.hasRPCCall(module: "upgrade", method: "get_online_upgrade_status"))
        XCTAssertEqual(vm.onlineUpgradeStatus?.status, 4)
        XCTAssertEqual(vm.onlineUpgradeStatus?.percent, 100)

        let cancelled = await vm.cancelOnlineUpgrade()
        XCTAssertTrue(cancelled)
        XCTAssertTrue(harness.hasRPCCall(module: "upgrade", method: "upgrade_online_cancel"))
        XCTAssertFalse(vm.isOnlineUpgrading)
        XCTAssertNil(vm.onlineUpgradeStatus)
    }

    func test_T1_36_E_dpiSignatureCheckAndUpgrade() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastSystemAdminViewModel(client: client, toast: toast)
        defer { vm.onDisappear() }

        await vm.loadUpgradeState()
        XCTAssertEqual(vm.dpiConfig?.libVersion, "20260226_01")

        let dpiChecked = await vm.checkDPILibUpgrade()
        XCTAssertTrue(dpiChecked)
        XCTAssertEqual(vm.dpiCheckResult?.upgradeAvailable, true)
        XCTAssertEqual(vm.dpiCheckResult?.libNewVersion, "20260301_01")

        let dpiUpgraded = await vm.upgradeDPILib()
        XCTAssertTrue(dpiUpgraded)
        XCTAssertEqual(vm.dpiConfig?.libVersion, "20260301_01")
        let upgradeCall = try XCTUnwrap(harness.rpcCalls(for: "dpi.set_lib_upgrade").last)
        XCTAssertEqual(upgradeCall.timeoutInterval, 35)
    }

    // MARK: - Feature #37: Admin Password, Timezone, Scheduled Tasks (T1-37-A..E)

    func test_T1_37_A_adminChangePasswordValid10To63Chars() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastSystemAdminViewModel(client: client, toast: toast)
        defer { vm.onDisappear() }

        let ok = await vm.changeAdminPassword(
            username: "root",
            oldPassword: "goodpassword",
            newPassword: "NewSecurePass123",
            confirmPassword: "NewSecurePass123"
        )

        XCTAssertTrue(ok)
        XCTAssertEqual(harness.validPassword, "NewSecurePass123")

        let (reloginClient, _) = harness.makeClient()
        let newCreds = RouterCredentials(
            host: "192.168.8.1",
            useHTTPS: false,
            username: "root",
            password: "NewSecurePass123"
        )
        let newSID = try await reloginClient.login(credentials: newCreds)
        XCTAssertFalse(newSID.isEmpty)
    }

    func test_T1_37_B_timezoneListAndSetUTC() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastSystemAdminViewModel(client: client, toast: toast)
        defer { vm.onDisappear() }

        await vm.loadTimezone()
        XCTAssertTrue(vm.hasLoadedTimezone)
        XCTAssertEqual(vm.timezoneList.count, 2)
        XCTAssertEqual(vm.timezoneConfig?.zonename, "Asia/Shanghai")

        let saved = await vm.saveTimezone(
            zonename: "UTC",
            timezone: "UTC",
            syncLocalTime: true,
            localTimestamp: 1795668300
        )
        XCTAssertTrue(saved)
        XCTAssertEqual(vm.timezoneConfig?.zonename, "UTC")
        XCTAssertEqual(vm.timezoneConfig?.timezone, "UTC")
    }

    func test_T1_37_C_timerLEDZeroPaddedStrings() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastSystemAdminViewModel(client: client, toast: toast)
        defer { vm.onDisappear() }

        let info = try await client.getSystemInfo()
        await vm.loadTimedTasks(systemInfo: info)
        XCTAssertEqual(vm.ledTimerConfigDraft.turnonHour, "07")
        XCTAssertEqual(vm.ledTimerConfigDraft.turnonMin, "00")

        let saved = await vm.saveLEDTimer(
            LEDPowerTimerConfig(
                enable: true,
                turnonHour: "8",
                turnonMin: "0",
                turnoffHour: "23",
                turnoffMin: "30",
                week: [0, 1, 2, 3, 4, 5, 6]
            )
        )
        XCTAssertTrue(saved)
        XCTAssertTrue(vm.ledTimerConfigDraft.enable)
        XCTAssertEqual(vm.ledTimerConfigDraft.turnonHour, "08")
        XCTAssertEqual(vm.ledTimerConfigDraft.turnonMin, "00")
        XCTAssertEqual(vm.ledTimerConfigDraft.turnoffHour, "23")
        XCTAssertEqual(vm.ledTimerConfigDraft.turnoffMin, "30")

        let setCall = try XCTUnwrap(harness.rpcCalls(for: "timer.set_led").last)
        XCTAssertEqual(setCall.paramsDictionary()["turnon_hour"] as? String, "08")
        XCTAssertEqual(setCall.paramsDictionary()["turnon_min"] as? String, "00")
    }

    func test_T1_37_D_timerRebootSchedule() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastSystemAdminViewModel(client: client, toast: toast)
        defer { vm.onDisappear() }

        let info = try await client.getSystemInfo()
        await vm.loadTimedTasks(systemInfo: info)

        let saved = await vm.saveRebootTimer(
            RebootTimerConfig(enable: true, hour: "03", min: "00", week: [0, 3])
        )
        XCTAssertTrue(saved)
        XCTAssertTrue(vm.rebootTimerConfigDraft.enable)
        XCTAssertEqual(vm.rebootTimerConfigDraft.hour, "03")
        XCTAssertEqual(vm.rebootTimerConfigDraft.min, "00")
        XCTAssertEqual(vm.rebootTimerConfigDraft.week, [0, 3])
    }

    func test_T1_37_E_timerWiFiWithMLDAndNoLCDScreen() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastSystemAdminViewModel(client: client, toast: toast)
        defer { vm.onDisappear() }

        let info = try await client.getSystemInfo()
        XCTAssertFalse(info.supportsLCDSchedule)

        await vm.loadTimedTasks(systemInfo: info)
        XCTAssertEqual(vm.wifiFuncMLD, "turn_onoff")
        XCTAssertTrue(vm.wifiBandTimerDrafts.contains(where: { $0.band == "MLD" }))

        var updatedDrafts = vm.wifiBandTimerDrafts
        if let idx = updatedDrafts.firstIndex(where: { $0.band == "MLD" }) {
            updatedDrafts[idx].turnOnOff.enable = true
            updatedDrafts[idx].turnOnOff.turnonHour = "08"
            updatedDrafts[idx].turnOnOff.turnonMin = "00"
            updatedDrafts[idx].turnOnOff.turnoffHour = "23"
            updatedDrafts[idx].turnOnOff.turnoffMin = "00"
        }

        let saved = await vm.saveWiFiTimer(updatedDrafts)
        XCTAssertTrue(saved)
        let mld = try XCTUnwrap(vm.wifiBandTimerDrafts.first(where: { $0.band == "MLD" }))
        XCTAssertTrue(mld.turnOnOff.enable)
        XCTAssertEqual(mld.turnOnOff.turnonHour, "08")
        XCTAssertEqual(mld.turnOnOff.turnoffHour, "23")
        XCTAssertFalse(harness.hasRPCCall(module: "timer", method: "get_screen"))
        XCTAssertFalse(harness.hasRPCCall(module: "timer", method: "set_screen"))
    }

    // MARK: - Feature #38: Physical Toggle Switch (gpio-465) (T1-38-A..E)

    func test_T1_38_A_switchButtonLoadFuncsAndConfig() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastSystemAdminViewModel(client: client, toast: toast)
        defer { vm.onDisappear() }

        let info = try await client.getSystemInfo()
        await vm.loadSwitchButton(systemInfo: info, systemMode: 0)

        XCTAssertTrue(vm.hasLoadedSwitchButton)
        XCTAssertEqual(vm.switchConfig.funcName, "none")
        let funcNames = vm.switchFuncs.map(\.funcName)
        XCTAssertTrue(funcNames.contains("adguardhome"))
        XCTAssertTrue(funcNames.contains("led"))
        XCTAssertTrue(funcNames.contains("repeater"))
        XCTAssertTrue(funcNames.contains("tor"))
        XCTAssertTrue(funcNames.contains("wifi"))
    }

    func test_T1_38_B_switchButtonBindTorWithSyncCheck() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.setSwitchButtonSyncStatus(0)
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastSystemAdminViewModel(client: client, toast: toast)
        defer { vm.onDisappear() }

        let info = try await client.getSystemInfo()
        await vm.loadSwitchButton(systemInfo: info, systemMode: 0)

        let immediate = await vm.applySwitchButton(funcName: "tor", subFunc: nil)
        XCTAssertFalse(immediate)
        XCTAssertEqual(vm.pendingSyncConfirmation?.funcName, "tor")

        let confirmed = await vm.confirmSwitchButtonSync(sync: true)
        XCTAssertTrue(confirmed)
        XCTAssertEqual(vm.switchConfig.funcName, "tor")
        let setCall = try XCTUnwrap(harness.rpcCalls(for: "switch-button.set_config").last)
        XCTAssertEqual(setCall.paramsDictionary()["func"] as? String, "tor")
        XCTAssertEqual(setCall.paramsDictionary()["sync"] as? Bool, true)
    }

    func test_T1_38_C_switchButtonBindWiFiMainSubFunc() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.setSwitchButtonSyncStatus(1)
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastSystemAdminViewModel(client: client, toast: toast)
        defer { vm.onDisappear() }

        let info = try await client.getSystemInfo()
        await vm.loadSwitchButton(systemInfo: info, systemMode: 0)

        let ok = await vm.applySwitchButton(funcName: "wifi", subFunc: "main_wifi")
        XCTAssertTrue(ok)
        XCTAssertEqual(vm.switchConfig.funcName, "wifi")
        XCTAssertEqual(vm.switchConfig.subFunc, "main_wifi")
    }

    func test_T1_38_D_switchButtonBindAdGuardHome() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.setSwitchButtonSyncStatus(1)
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastSystemAdminViewModel(client: client, toast: toast)
        defer { vm.onDisappear() }

        let info = try await client.getSystemInfo()
        await vm.loadSwitchButton(systemInfo: info, systemMode: 0)

        let ok = await vm.applySwitchButton(funcName: "adguardhome", subFunc: nil)
        XCTAssertTrue(ok)
        XCTAssertNil(vm.pendingSyncConfirmation)
        XCTAssertEqual(vm.switchConfig.funcName, "adguardhome")
    }

    func test_T1_38_E_switchButtonResetToNone() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.setSwitchButtonSyncStatus(1)
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastSystemAdminViewModel(client: client, toast: toast)
        defer { vm.onDisappear() }

        let info = try await client.getSystemInfo()
        await vm.loadSwitchButton(systemInfo: info, systemMode: 0)
        let adguardApplied = await vm.applySwitchButton(funcName: "adguardhome", subFunc: nil)
        XCTAssertTrue(adguardApplied)
        XCTAssertEqual(vm.switchConfig.funcName, "adguardhome")

        let resetOK = await vm.applySwitchButton(funcName: "none", subFunc: nil)
        XCTAssertTrue(resetOK)
        XCTAssertEqual(vm.switchConfig.funcName, "none")
    }

    // MARK: - Feature #39: Logs, Security Scan, Reset/Reboot, LuCI Portal (T1-39-A..E)

    func test_T1_39_A_logsQueryAllTypesAndExportTar() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastSystemAdminViewModel(client: client, toast: toast)
        defer { vm.onDisappear() }

        await vm.loadLogsBootstrap()
        XCTAssertTrue(vm.hasLoadedLogs)
        XCTAssertTrue(vm.logModules.contains("vpn"))
        XCTAssertTrue(vm.systemLogContent.displayedText.contains("hostapd"))

        vm.selectedLogTab = .kernel
        let kernelOK = await vm.fetchActiveLogTab()
        XCTAssertTrue(kernelOK)
        XCTAssertTrue(vm.kernelLogContent.displayedText.contains("Booting Linux"))

        vm.selectedLogTab = .crash
        let crashOK = await vm.fetchActiveLogTab()
        XCTAssertTrue(crashOK)
        XCTAssertEqual(vm.crashLogContent.displayedText, "")

        vm.selectedLogTab = .cloud
        let cloudOK = await vm.fetchActiveLogTab()
        XCTAssertTrue(cloudOK)
        XCTAssertTrue(vm.cloudLogContent.displayedText.contains("gl-cloud"))

        vm.selectedLogTab = .nginx
        let nginxOK = await vm.fetchActiveLogTab()
        XCTAssertTrue(nginxOK)
        XCTAssertTrue(vm.nginxLogContent.displayedText.contains("upstream timed out"))

        let tarData = await vm.exportLogs(includeDebug: true)
        XCTAssertEqual(tarData, MT3600BEFixtures.logreadExportTarBytes)
        XCTAssertTrue(harness.hasRPCCall(module: "logread", method: "export_logs"))
        XCTAssertTrue(harness.recordedHTTPRequests.contains(where: { $0.path == "/download" }))
    }

    func test_T1_39_B_securityScanRunAndFixItem() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let wsSubscriber: SystemAdminViewModel.WebSocketTopicSubscriber = { _ in
            AsyncThrowingStream { continuation in
                continuation.yield(MT3600BEFixtures.data(MT3600BEFixtures.securityScanWSStatus))
                continuation.finish()
            }
        }
        let vm = makeFastSystemAdminViewModel(client: client, toast: toast, webSocketSubscriber: wsSubscriber)
        defer { vm.onDisappear() }

        vm.startSecurityScanSubscription()
        let scanOK = await vm.startSecurityScan()
        XCTAssertTrue(scanOK)
        try await Task.sleep(for: .milliseconds(40))

        XCTAssertEqual(vm.securityScanStatus?.score, 85)
        XCTAssertEqual(vm.securityScanStatus?.items.count, 2)
        let wanSSH = try XCTUnwrap(vm.securityScanStatus?.items.first(where: { $0.id == "wan_ssh" }))
        XCTAssertEqual(wanSSH.resolvedStatus, .suggestion)

        let fixed = await vm.fixSecurityItem(wanSSH)
        XCTAssertTrue(fixed)
        let fixCall = try XCTUnwrap(harness.rpcCalls(for: "security-scan.fix_item").last)
        XCTAssertEqual(fixCall.paramsDictionary()["id"] as? String, "wan_ssh")
    }

    func test_T1_39_C_systemRebootAndFactoryReset() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let mockCreds = MockCredentialsStore()
        let appVM = RouterAppViewModel(rpcClient: client, keychain: mockCreds, toastManager: toast)
        appVM.host = "192.168.8.1"
        appVM.useHTTPS = false
        appVM.username = "root"
        appVM.password = "goodpassword"
        await appVM.connectAndSave(persistToKeychain: false)

        let vm = makeFastSystemAdminViewModel(client: client, toast: toast)
        defer { vm.onDisappear() }

        let rebooted = await vm.rebootRouter(appViewModel: appVM)
        XCTAssertTrue(rebooted)
        XCTAssertEqual(appVM.connectionState, .disconnected)
        try await Task.sleep(for: .milliseconds(40))
        XCTAssertTrue(vm.rebootRecoverySucceeded)
        let rebootCall = try XCTUnwrap(harness.rpcCalls(for: "system.reboot").last)
        XCTAssertEqual(rebootCall.paramsDictionary()["delay"] as? Int, 1)

        await appVM.connectAndSave(persistToKeychain: false)
        let resetOK = await vm.resetFirmware(appViewModel: appVM)
        XCTAssertTrue(resetOK)
        XCTAssertEqual(appVM.connectionState, .disconnected)
        XCTAssertTrue(harness.hasRPCCall(module: "system", method: "reset_firmware"))
        try await Task.sleep(for: .milliseconds(40))
        XCTAssertTrue(vm.rebootRecoverySucceeded)
    }

    func test_T1_39_D_luciStatusInstallAndUninstall() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.luciStatus = 0
        let client = try await harness.makeAuthenticatedClient()
        let toast = ToastManager()
        let vm = makeFastLuCIViewModel(client: client, toast: toast)
        defer { vm.deactivate() }

        vm.activate()
        await vm.loadStatusAndPortal()
        XCTAssertEqual(vm.status, .notInstalled)

        let installedOK = await vm.installLuCI()
        XCTAssertTrue(installedOK)
        try await Task.sleep(for: .milliseconds(50))
        XCTAssertEqual(vm.status, .installed)
        XCTAssertTrue(harness.hasRPCCall(module: "luci", method: "install_luci"))

        let uninstalledOK = await vm.uninstallLuCI()
        XCTAssertTrue(uninstalledOK)
        try await Task.sleep(for: .milliseconds(50))
        XCTAssertEqual(vm.status, .notInstalled)
        XCTAssertTrue(harness.hasRPCCall(module: "luci", method: "uninstall_luci"))
    }

    func test_T1_39_E_luciPortalCookieInjectionIntoWKWebView() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.luciStatus = 2
        let client = try await harness.makeAuthenticatedClient(useHTTPS: true)
        let toast = ToastManager()
        let vm = makeFastLuCIViewModel(client: client, toast: toast)
        defer { vm.deactivate() }

        vm.activate()
        await vm.loadStatusAndPortal()

        XCTAssertEqual(vm.status, .installed)
        XCTAssertEqual(vm.targetURL?.absoluteString, "https://192.168.8.1:8443/cgi-bin/luci/")
        XCTAssertTrue(vm.cookies.contains(where: { $0.name == "sysauth_https" }))

        let dataStore = WKWebsiteDataStore.nonPersistent()
        await LuCIURLBuilder.injectCookies(vm.cookies, into: dataStore.httpCookieStore)
        let storedCookies = await dataStore.httpCookieStore.allCookies()
        XCTAssertTrue(storedCookies.contains(where: { $0.name == "sysauth_https" }))
    }
}
