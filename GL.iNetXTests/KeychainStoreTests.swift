import XCTest
@testable import GL_iNetX

final class KeychainStoreTests: XCTestCase {
    private var serviceName: String!
    private var store: KeychainStore!

    override func setUp() {
        super.setUp()
        serviceName = "com.glinetx.tests.credentials.\(UUID().uuidString)"
        store = KeychainStore(service: serviceName, account: "test_router")
    }

    override func tearDown() {
        try? store.delete()
        super.tearDown()
    }

    func testSaveLoadUpdateAndDeleteCredentials() throws {
        XCTAssertNil(try store.load())

        let initial = RouterCredentials(
            host: "192.168.8.1",
            useHTTPS: false,
            username: "root",
            password: "secret-password-1"
        )
        try store.save(initial)
        XCTAssertEqual(try store.load(), initial)

        let updated = RouterCredentials(
            host: "192.168.8.2",
            useHTTPS: true,
            username: "admin",
            password: "secret-password-2"
        )
        try store.save(updated)
        XCTAssertEqual(try store.load(), updated)

        try store.delete()
        XCTAssertNil(try store.load())
    }
}
