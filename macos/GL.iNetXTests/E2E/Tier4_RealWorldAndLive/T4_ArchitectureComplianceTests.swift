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

        // 2. 7-Category Sidebar & Static Destination Completeness (R1, F1.4)
        XCTAssertEqual(
            SidebarCategory.allCases,
            [.internet, .wireless, .clients, .vpn, .applications, .network, .system]
        )
        XCTAssertEqual(SidebarDestination.staticDestinations.count, 47)
        for category in SidebarCategory.allCases {
            XCTAssertFalse(
                SidebarDestination.staticDestinations(for: category).isEmpty,
                "Category \(category.rawValue) must contain static destinations"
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
        let vpnDestinations = appVM.visibleDestinations(for: .vpn)
        XCTAssertTrue(vpnDestinations.contains(.vpnDashboard))
        XCTAssertTrue(vpnDestinations.contains(.vpnClient))
        XCTAssertTrue(vpnDestinations.contains(.wireGuardServer))
        XCTAssertTrue(vpnDestinations.contains(.openVPNServer))
        XCTAssertTrue(vpnDestinations.contains(.tor))

        let appsDestinations = appVM.visibleDestinations(for: .applications)
        XCTAssertTrue(appsDestinations.contains(.adGuardHome))
        XCTAssertTrue(appsDestinations.contains(.dynamicDNS))
        XCTAssertTrue(appsDestinations.contains(.networkStorage))

        // SDK4 plugins discovered under Applications; unsupported views excluded
        let allVisibleKeys = Set(
            SidebarCategory.allCases
                .flatMap { appVM.visibleDestinations(for: $0) }
                .map(\.webViewKey)
        )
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
        XCTAssertTrue(appVM.visibleDestinations(for: .vpn).isEmpty)
        XCTAssertFalse(appVM.visibleDestinations(for: .applications).contains(.adGuardHome))
        XCTAssertFalse(appVM.visibleDestinations(for: .applications).contains(.networkStorage))
        XCTAssertFalse(appVM.visibleDestinations(for: .network).contains(.vlan))
        XCTAssertFalse(appVM.visibleDestinations(for: .network).contains(.ipv6))
        XCTAssertFalse(appVM.visibleDestinations(for: .internet).contains(.multiWAN))
        XCTAssertFalse(appVM.visibleDestinations(for: .system).contains(.switchButton))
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
