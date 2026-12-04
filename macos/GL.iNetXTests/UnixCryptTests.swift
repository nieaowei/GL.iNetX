import XCTest
@testable import GL_iNetX

final class UnixCryptTests: XCTestCase {
    func testMD5CryptReferenceVectors() throws {
        XCTAssertEqual(
            try UnixCrypt.crypt(password: "goodpassword", alg: 1, salt: "12345678"),
            "$1$12345678$woJMgfydCqR3eJgafee8A0"
        )
        XCTAssertEqual(
            try UnixCrypt.crypt(password: "", alg: 1, salt: "saltsalt"),
            "$1$saltsalt$5Jhcit4zN9UlGiA0txPkO0"
        )
        // Salt longer than 8 bytes is truncated to 8 bytes
        XCTAssertEqual(
            try UnixCrypt.crypt(password: "a", alg: 1, salt: "abcdefghijkl"),
            "$1$abcdefgh$jUYc1Xi7pkozuzWQ0Dft71"
        )
        // Password longer than 16 bytes
        XCTAssertEqual(
            try UnixCrypt.crypt(password: "averylongpasswordexceeding16bytes!", alg: 1, salt: "glinet4x"),
            "$1$glinet4x$0fa6BocQhcdKC7/8RUHLB0"
        )
    }

    func testLoginHashMatchesSHA256OfUsernameCryptNonce() throws {
        let hash = try UnixCrypt.loginHash(
            username: "root",
            password: "goodpassword",
            alg: 1,
            salt: "12345678",
            nonce: "nonce123"
        )
        XCTAssertEqual(
            hash,
            "879c69853c701aa0a70a9ceccc75f56ef48567a92462b5d565ca7b37ecb1f040"
        )
    }

    func testSHA256AndSHA512CryptFormat() throws {
        let sha256 = try UnixCrypt.crypt(password: "goodpassword", alg: 5, salt: "saltstring")
        XCTAssertTrue(sha256.hasPrefix("$5$saltstring$"))
        XCTAssertEqual(sha256.count, "$5$saltstring$".count + 43)

        let sha512 = try UnixCrypt.crypt(password: "goodpassword", alg: 6, salt: "saltstring")
        XCTAssertTrue(sha512.hasPrefix("$6$saltstring$"))
        XCTAssertEqual(sha512.count, "$6$saltstring$".count + 86)
    }

    func testUnsupportedAlgorithmThrows() {
        XCTAssertThrowsError(try UnixCrypt.crypt(password: "pw", alg: 99, salt: "salt")) { error in
            XCTAssertEqual(error as? RPCError, .unsupportedCryptAlgorithm(99))
        }
    }
}
