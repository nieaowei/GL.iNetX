import Foundation
import WebKit
import XCTest
@testable import GL_iNetX

@MainActor
final class T4_ArchitectureComplianceTests: XCTestCase {
    @MainActor
    private final class MockLuCICookieStore: LuCICookieStoreProtocol {
        private(set) var setCookieCalls: [HTTPCookie] = []

        func setCookie(_ cookie: HTTPCookie) async {
            setCookieCalls.append(cookie)
        }
    }

    // MARK: - WF-18: Runtime Architecture & No-Keychain Compliance

    func test_WF_18_runtimeArchitectureAndNoKeychainCompliance() async throws {
        // 1. Keychain Isolation / No-Keychain Runtime Compliance
        XCTAssertTrue(KeychainStore.isRunningXCTest)
        let secItemBefore = KeychainStore.secItemCallCount
        XCTAssertEqual(secItemBefore, 0)

        let harness = MockRouterHarness()
        defer { harness.cleanup() }
        harness.luciStatus = 2

        let (client, _) = harness.makeClient()
        let credStore = MockCredentialsStore()
        let toast = ToastManager()
        let appVM = RouterAppViewModel(rpcClient: client, keychain: credStore, toastManager: toast)

        appVM.host = "192.168.8.1"
        appVM.useHTTPS = false
        appVM.username = harness.validUsername
        appVM.password = harness.validPassword
        appVM.saveCredentialsOnly()
        await appVM.connectAndSave(persistToKeychain: true)
        appVM.loadSavedCredentialsIntoForm()
        XCTAssertEqual(KeychainStore.secItemCallCount, 0)

        // 2. Consolidated 6-Group Sidebar & Static Destination Completeness (R1, F1.4)
        XCTAssertEqual(
            SidebarHubGroup.allCases,
            [.connectivity, .localNetwork, .securityControl, .vpnRemote, .extensions, .system]
        )
        XCTAssertEqual(SidebarDestination.routerStaticDestinations.count, 47)
        XCTAssertEqual(SidebarDestination.staticDestinations.count, 48)
        for group in SidebarHubGroup.allCases {
            XCTAssertFalse(
                SidebarHub.staticHubs(for: group).isEmpty,
                "Group \(group.rawValue) must contain static hubs"
            )
        }

        // 3. MT3600BE Capability Gating & CN Non-Censorship (Mismatches #8, #11, #12)
        let info = try XCTUnwrap(appVM.systemInfo)
        XCTAssertEqual(info.countryCode, "CN")
        XCTAssertEqual(info.nasModuleName, "nas-web")
        XCTAssertEqual(appVM.storageModuleName, "nas-web")
        XCTAssertTrue(info.supportsFan)
        XCTAssertTrue(info.supportsLED)
        XCTAssertFalse(info.supportsLCDSchedule)
        XCTAssertTrue(info.supportsMLO)
        XCTAssertFalse(info.supportsBark)
        XCTAssertFalse(info.supportsPassthrough)
        XCTAssertFalse(NetworkModeOption.availableModes(for: info).contains(.passthrough))

        // CN non-censorship: VPN, AdGuard, DDNS, Tor remain visible despite lang_hide: ["zh-cn"]
        let visible = appVM.visibleDestinationSet()
        XCTAssertTrue(visible.contains(.vpnDashboard))
        XCTAssertTrue(visible.contains(.wireGuardClient))
        XCTAssertTrue(visible.contains(.openVPNClient))
        XCTAssertTrue(visible.contains(.wireGuardServer))
        XCTAssertTrue(visible.contains(.openVPNServer))
        XCTAssertTrue(visible.contains(.tor))
        XCTAssertTrue(visible.contains(.adGuardHome))
        XCTAssertTrue(visible.contains(.dynamicDNS))
        XCTAssertTrue(visible.contains(.networkStorage))

        // SDK4 plugins discovered under Extensions; unsupported views excluded
        let allVisibleKeys = Set(appVM.allVisibleDestinations().map(\.webViewKey))
        XCTAssertTrue(allVisibleKeys.contains("momo"))
        XCTAssertTrue(allVisibleKeys.contains("avahi-daemon"))
        XCTAssertTrue(allVisibleKeys.contains("udp-discovery-relay"))
        for unsupported in SidebarDestination.excludedUnsupportedViews {
            XCTAssertFalse(allVisibleKeys.contains(unsupported))
        }

        // Dynamic capability gating toggles off restricted features
        harness.setSystemInfoJSON("""
        {
          "model": "mt3600be",
          "country_code": "CN",
          "hardware_feature": {"novlan": true, "fan": false, "noled": true, "switch_button": ""},
          "software_feature": {"vpn": false, "adguard": false, "tor": false, "nas": false, "ksmbd": true, "ipv6": false, "nomwan": true}
        }
        """)
        await appVM.refreshSystemStatus()
        let gatedVisible = appVM.visibleDestinationSet()
        XCTAssertFalse(gatedVisible.contains(.vpnDashboard))
        XCTAssertFalse(gatedVisible.contains(.wireGuardClient))
        XCTAssertFalse(gatedVisible.contains(.openVPNClient))
        XCTAssertFalse(gatedVisible.contains(.wireGuardServer))
        XCTAssertFalse(gatedVisible.contains(.openVPNServer))
        XCTAssertFalse(gatedVisible.contains(.tor))
        XCTAssertFalse(gatedVisible.contains(.adGuardHome))
        XCTAssertFalse(gatedVisible.contains(.networkStorage))
        XCTAssertFalse(gatedVisible.contains(.vlan))
        XCTAssertTrue(gatedVisible.contains(.staticIPReservation))
        XCTAssertFalse(gatedVisible.contains(.ipv6))
        XCTAssertFalse(gatedVisible.contains(.multiWAN))
        XCTAssertFalse(gatedVisible.contains(.switchButton))
        XCTAssertEqual(appVM.storageModuleName, "ksmbd")

        // 4. LuCI URL Building & Cookie Injection Contract (R3, F3.7)
        let baseLuCIURL = try XCTUnwrap(URL(string: "https://192.168.8.1:8443/cgi-bin/luci/"))
        let targetURL = LuCIURLBuilder.targetURL(baseURL: baseLuCIURL, subpath: "admin/services/upnp")
        XCTAssertEqual(targetURL.absoluteString, "https://192.168.8.1:8443/cgi-bin/luci/admin/services/upnp")

        let (_, cookies) = try await client.fetchLuCISessionCookies(httpPort: 8080, httpsPort: 8443, redirectHTTPS: true)
        XCTAssertTrue(cookies.contains { $0.name == "sysauth_https" })

        let mockCookieStore = MockLuCICookieStore()
        await LuCIURLBuilder.injectCookies(cookies, into: mockCookieStore)
        XCTAssertEqual(mockCookieStore.setCookieCalls.map(\.name), cookies.map(\.name))

        let token = UUID()
        let sig1 = LuCIURLBuilder.LoadRequestSignature(url: targetURL, cookies: cookies, reloadToken: token)
        let sig2 = LuCIURLBuilder.LoadRequestSignature(url: targetURL, cookies: cookies, reloadToken: token)
        XCTAssertEqual(sig1, sig2)

        let dataStore = WKWebsiteDataStore.nonPersistent()
        await LuCIURLBuilder.injectCookies(cookies, into: dataStore.httpCookieStore)
        let wkCookies = await dataStore.httpCookieStore.allCookies()
        XCTAssertTrue(wkCookies.contains { $0.name == "sysauth_https" && $0.value.hasPrefix("luci-sid-") })

        await appVM.clearSavedCredentials()
        XCTAssertEqual(KeychainStore.secItemCallCount, 0)
    }
}
