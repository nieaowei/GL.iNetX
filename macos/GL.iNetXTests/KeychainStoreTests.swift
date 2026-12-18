import Foundation
import Security
import XCTest
@testable import GL_iNetX

final class KeychainStoreTests: XCTestCase {
    private var serviceName: String!
    private var backend: InMemoryKeychainBackend!
    private var store: KeychainStore!

    override func setUp() {
        super.setUp()
        serviceName = "com.glinetx.tests.credentials.\(UUID().uuidString)"
        backend = InMemoryKeychainBackend()
        store = KeychainStore(service: serviceName, account: "test_router", backend: backend)
    }

    override func tearDown() {
        M2MockURLProtocol.reset()
        try? store.delete()
        XCTAssertEqual(KeychainStore.secItemCallCount, 0, "SecItem* APIs must never be called during XCTest")
        super.tearDown()
    }

    func testSaveInsertsViaAddAfterUpdateNotFoundAndUpdatesInPlace() throws {
        XCTAssertNil(try store.load())
        XCTAssertEqual(backend.copyMatchingCount, 1)

        let initial = RouterCredentials(
            host: "192.168.8.1",
            useHTTPS: false,
            username: "root",
            password: "secret-password-1"
        )
        try store.save(initial)
        XCTAssertEqual(backend.updateCount, 1)
        XCTAssertEqual(backend.addCount, 1)
        XCTAssertEqual(try store.load(), initial)

        let updated = RouterCredentials(
            host: "192.168.8.2",
            useHTTPS: true,
            username: "admin",
            password: "secret-password-2"
        )
        try store.save(updated)
        XCTAssertEqual(backend.updateCount, 2)
        XCTAssertEqual(backend.addCount, 1, "Subsequent save must update in place without calling add again")
        XCTAssertEqual(try store.load(), updated)
    }

    func testDeleteAndIdempotentDeleteWhenMissing() throws {
        XCTAssertNoThrow(try store.delete())
        XCTAssertEqual(backend.deleteCount, 1)

        let creds = RouterCredentials(host: "192.168.8.1", useHTTPS: true, username: "root", password: "pw")
        try store.save(creds)
        XCTAssertEqual(try store.load(), creds)

        try store.delete()
        XCTAssertNil(try store.load())

        // Deleting again when already missing must remain idempotent.
        XCTAssertNoThrow(try store.delete())
        XCTAssertNil(try store.load())
    }

    func testMultiServiceAndMultiAccountIsolation() throws {
        let storeA1 = KeychainStore(service: "\(serviceName!).A", account: "acct1", backend: backend)
        let storeA2 = KeychainStore(service: "\(serviceName!).A", account: "acct2", backend: backend)
        let storeB1 = KeychainStore(service: "\(serviceName!).B", account: "acct1", backend: backend)

        let credsA1 = RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "pw1")
        let credsA2 = RouterCredentials(host: "192.168.8.2", useHTTPS: true, username: "admin", password: "pw2")
        let credsB1 = RouterCredentials(host: "10.0.0.1", useHTTPS: false, username: "user", password: "pw3")

        try storeA1.save(credsA1)
        try storeA2.save(credsA2)
        try storeB1.save(credsB1)

        XCTAssertEqual(try storeA1.load(), credsA1)
        XCTAssertEqual(try storeA2.load(), credsA2)
        XCTAssertEqual(try storeB1.load(), credsB1)

        try storeA1.delete()
        XCTAssertNil(try storeA1.load())
        XCTAssertEqual(try storeA2.load(), credsA2)
        XCTAssertEqual(try storeB1.load(), credsB1)
    }

    func testJSONRoundTripPreservesAllRouterCredentialsFields() throws {
        let samples = [
            RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "simple-password"),
            RouterCredentials(host: "https://[fd00::1]:8443", useHTTPS: true, username: "admin_user", password: "p@$$w0rd!#%&*()+/🔑"),
            RouterCredentials(host: "router.local", useHTTPS: true, username: "", password: "")
        ]

        for sample in samples {
            try store.save(sample)
            XCTAssertEqual(try store.load(), sample)
        }
    }

    func testLoadThrowsDecodingFailedOnCorruptDataAndUnexpectedItem() {
        let query = KeychainItemQuery(service: serviceName, account: "test_router")
        backend.seedRawData(Data("not-valid-json".utf8), for: query)

        XCTAssertThrowsError(try store.load()) { error in
            XCTAssertEqual(error as? KeychainError, .decodingFailed)
        }

        backend.nextCopyOutcome = .foundUnexpectedItem
        XCTAssertThrowsError(try store.load()) { error in
            XCTAssertEqual(error as? KeychainError, .decodingFailed)
        }
    }

    func testUnexpectedStatusErrorMappingAndErrorDescriptions() {
        let creds = RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "pw")

        // Non-errSecItemNotFound failure on update aborts before calling add.
        backend.nextUpdateStatus = errSecAuthFailed
        XCTAssertThrowsError(try store.save(creds)) { error in
            XCTAssertEqual(error as? KeychainError, .unexpectedStatus(errSecAuthFailed))
        }
        XCTAssertEqual(backend.addCount, 0)

        // errSecItemNotFound on update followed by non-duplicate failure on add maps add's status.
        backend.nextUpdateStatus = errSecItemNotFound
        backend.nextAddStatus = errSecIO
        XCTAssertThrowsError(try store.save(creds)) { error in
            XCTAssertEqual(error as? KeychainError, .unexpectedStatus(errSecIO))
        }

        // errSecDuplicateItem on add retries update and surfaces the retry update's status on failure.
        backend.nextUpdateStatus = errSecItemNotFound
        backend.nextAddStatus = errSecDuplicateItem
        XCTAssertThrowsError(try store.save(creds)) { error in
            XCTAssertEqual(error as? KeychainError, .unexpectedStatus(errSecItemNotFound))
        }

        backend.nextCopyOutcome = .error(errSecInteractionNotAllowed)
        XCTAssertThrowsError(try store.load()) { error in
            XCTAssertEqual(error as? KeychainError, .unexpectedStatus(errSecInteractionNotAllowed))
        }

        backend.nextDeleteStatus = errSecParam
        XCTAssertThrowsError(try store.delete()) { error in
            XCTAssertEqual(error as? KeychainError, .unexpectedStatus(errSecParam))
        }

        XCTAssertEqual(KeychainError.encodingFailed.errorDescription, L10n.Connection.Keychain.unableToSerializeRouterCredentials)
        XCTAssertEqual(KeychainError.decodingFailed.errorDescription, L10n.Connection.Keychain.unableParseRouterCredentialsSaved)
        let statusDescription = KeychainError.unexpectedStatus(errSecAuthFailed).errorDescription
        XCTAssertNotNil(statusDescription)
        XCTAssertTrue(statusDescription?.contains("\(errSecAuthFailed)") == true)
    }

    @MainActor
    func testXCTestIsolationAndZeroSecItemCallsAcrossDefaultInitializers() async throws {
        XCTAssertTrue(KeychainStore.isRunningXCTest)
        XCTAssertEqual(KeychainStore.secItemCallCount, 0)

        // Default KeychainStore() must auto-select InMemoryKeychainBackend under XCTest.
        let defaultStore = KeychainStore()
        let sample = RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "isolated-password")
        try defaultStore.save(sample)
        XCTAssertEqual(try defaultStore.load(), sample)
        try defaultStore.delete()
        XCTAssertNil(try defaultStore.load())

        // Default RouterAppViewModel() (intentional isolation test omitting keychain:) must never touch SecItem*.
        let bareAppVM = RouterAppViewModel()
        XCTAssertFalse(bareAppVM.hasSavedCredentials)
        bareAppVM.host = "192.168.8.1"
        bareAppVM.username = "root"
        bareAppVM.password = "isolated-password"
        bareAppVM.saveCredentialsOnly()
        XCTAssertTrue(bareAppVM.hasSavedCredentials)

        bareAppVM.password = ""
        bareAppVM.loadSavedCredentialsIntoForm()
        XCTAssertEqual(bareAppVM.password, "isolated-password")

        await bareAppVM.clearSavedCredentials()
        XCTAssertFalse(bareAppVM.hasSavedCredentials)

        // Default keychain parameter with mock RPCClient exercising connectAndSave(persistToKeychain: true).
        let session = makeMockRPCSession { call in
            switch call.routeKey {
            case "system.get_info":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["model": "mt3600be"])
            case "system.get_status":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["system": [:]])
            case "system.get_load":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["load": [0.1, 0.1, 0.1]])
            case "ui.get_menu_list":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["menus": []])
            default:
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            }
        }
        let connectedVM = RouterAppViewModel(rpcClient: RPCClient(session: session))
        connectedVM.host = "192.168.8.1"
        connectedVM.username = "root"
        connectedVM.password = "isolated-connect-password"

        await connectedVM.connectAndSave(persistToKeychain: true)
        XCTAssertTrue(connectedVM.connectionState.isConnected)
        XCTAssertTrue(connectedVM.hasSavedCredentials)

        connectedVM.password = ""
        connectedVM.loadSavedCredentialsIntoForm()
        XCTAssertEqual(connectedVM.password, "isolated-connect-password")

        await connectedVM.clearSavedCredentials()
        XCTAssertFalse(connectedVM.hasSavedCredentials)
        XCTAssertEqual(KeychainStore.secItemCallCount, 0)
    }
}
