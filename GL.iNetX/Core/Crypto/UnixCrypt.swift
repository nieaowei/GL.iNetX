import CryptoKit
import Foundation

/// Pure Swift + CryptoKit implementation of Unix crypt (`$1$` MD5-crypt, `$5$` SHA-256, `$6$` SHA-512)
/// and GL.iNet 4.x login hash generation (`SHA256(username:crypt:nonce)`).
enum UnixCrypt: Sendable {
    private static let cryptAlphabet: [Character] = Array("./0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz")

    /// Computes a Unix crypt string for the given algorithm (`1` = MD5, `5` = SHA-256, `6` = SHA-512).
    static func crypt(password: String, alg: Int, salt: String, rounds: Int? = nil) throws -> String {
        switch alg {
        case 1:
            return md5Crypt(password: password, salt: salt, rounds: rounds ?? 1000, includeRoundsPrefix: rounds != nil)
        case 5:
            return sha256Crypt(password: password, salt: salt, rounds: rounds ?? 5000, includeRoundsPrefix: rounds != nil)
        case 6:
            return sha512Crypt(password: password, salt: salt, rounds: rounds ?? 5000, includeRoundsPrefix: rounds != nil)
        default:
            throw RPCError.unsupportedCryptAlgorithm(alg)
        }
    }

    /// Computes the GL.iNet 4.x login hash: lowercase hex SHA-256 (or MD5 if `hashMethod == "md5"`) of `"\(username):\(cipher):\(nonce)"`.
    static func loginHash(
        username: String,
        password: String,
        alg: Int,
        salt: String,
        nonce: String,
        hashMethod: String? = nil
    ) throws -> String {
        let cipher = try crypt(password: password, alg: alg, salt: salt)
        let payload = "\(username):\(cipher):\(nonce)"
        let data = Data(payload.utf8)
        if hashMethod?.lowercased() == "md5" {
            let digest = Insecure.MD5.hash(data: data)
            return digest.map { String(format: "%02x", $0) }.joined()
        }
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    // MARK: - MD5-crypt ($1$)

    static func md5Crypt(
        password: String,
        salt: String,
        rounds: Int = 1000,
        includeRoundsPrefix: Bool = false
    ) -> String {
        let pwBytes = Array(password.utf8)
        let saltBytes = Array(salt.utf8.prefix(8))
        let effectiveSalt = String(decoding: saltBytes, as: UTF8.self)
        let clampedRounds = max(1000, min(999_999_999, rounds))

        var bHasher = Insecure.MD5()
        bHasher.update(data: pwBytes)
        bHasher.update(data: saltBytes)
        bHasher.update(data: pwBytes)
        let bDigest = Array(bHasher.finalize())

        var aHasher = Insecure.MD5()
        aHasher.update(data: pwBytes)
        aHasher.update(data: Array("$1$".utf8))
        aHasher.update(data: saltBytes)

        var remaining = pwBytes.count
        while remaining > 16 {
            aHasher.update(data: bDigest)
            remaining -= 16
        }
        if remaining > 0 {
            aHasher.update(data: bDigest[0..<remaining])
        }

        var lenBits = pwBytes.count
        while lenBits > 0 {
            if (lenBits & 1) != 0 {
                aHasher.update(data: [0])
            } else {
                aHasher.update(data: [pwBytes.first ?? 0])
            }
            lenBits >>= 1
        }

        var p = Array(aHasher.finalize())

        for i in 0..<clampedRounds {
            var rHasher = Insecure.MD5()
            if (i & 1) != 0 {
                rHasher.update(data: pwBytes)
            } else {
                rHasher.update(data: p)
            }
            if i % 3 != 0 {
                rHasher.update(data: saltBytes)
            }
            if i % 7 != 0 {
                rHasher.update(data: pwBytes)
            }
            if (i & 1) != 0 {
                rHasher.update(data: p)
            } else {
                rHasher.update(data: pwBytes)
            }
            p = Array(rHasher.finalize())
        }

        let encoded = encodeTriplet(p[0], p[6], p[12], count: 4)
            + encodeTriplet(p[1], p[7], p[13], count: 4)
            + encodeTriplet(p[2], p[8], p[14], count: 4)
            + encodeTriplet(p[3], p[9], p[15], count: 4)
            + encodeTriplet(p[4], p[10], p[5], count: 4)
            + encodeTriplet(0, 0, p[11], count: 2)

        let roundsPart = includeRoundsPrefix ? "rounds=\(clampedRounds)$" : ""
        return "$1$\(roundsPart)\(effectiveSalt)$\(encoded)"
    }

    // MARK: - SHA-256-crypt ($5$) & SHA-512-crypt ($6$)

    static func sha256Crypt(
        password: String,
        salt: String,
        rounds: Int = 5000,
        includeRoundsPrefix: Bool = false
    ) -> String {
        shaCrypt(
            password: password,
            salt: salt,
            rounds: rounds,
            includeRoundsPrefix: includeRoundsPrefix,
            algID: "5",
            digestSize: 32,
            hash: { Array(SHA256.hash(data: $0)) }
        ) { p in
            encodeTriplet(p[0], p[10], p[20], count: 4)
                + encodeTriplet(p[21], p[1], p[11], count: 4)
                + encodeTriplet(p[12], p[22], p[2], count: 4)
                + encodeTriplet(p[3], p[13], p[23], count: 4)
                + encodeTriplet(p[24], p[4], p[14], count: 4)
                + encodeTriplet(p[15], p[25], p[5], count: 4)
                + encodeTriplet(p[6], p[16], p[26], count: 4)
                + encodeTriplet(p[27], p[7], p[17], count: 4)
                + encodeTriplet(p[18], p[28], p[8], count: 4)
                + encodeTriplet(p[9], p[19], p[29], count: 4)
                + encodeTriplet(0, p[31], p[30], count: 3)
        }
    }

    static func sha512Crypt(
        password: String,
        salt: String,
        rounds: Int = 5000,
        includeRoundsPrefix: Bool = false
    ) -> String {
        shaCrypt(
            password: password,
            salt: salt,
            rounds: rounds,
            includeRoundsPrefix: includeRoundsPrefix,
            algID: "6",
            digestSize: 64,
            hash: { Array(SHA512.hash(data: $0)) }
        ) { p in
            encodeTriplet(p[0], p[21], p[42], count: 4)
                + encodeTriplet(p[22], p[43], p[1], count: 4)
                + encodeTriplet(p[44], p[2], p[23], count: 4)
                + encodeTriplet(p[3], p[24], p[45], count: 4)
                + encodeTriplet(p[25], p[46], p[4], count: 4)
                + encodeTriplet(p[47], p[5], p[26], count: 4)
                + encodeTriplet(p[6], p[27], p[48], count: 4)
                + encodeTriplet(p[28], p[49], p[7], count: 4)
                + encodeTriplet(p[50], p[8], p[29], count: 4)
                + encodeTriplet(p[9], p[30], p[51], count: 4)
                + encodeTriplet(p[31], p[52], p[10], count: 4)
                + encodeTriplet(p[53], p[11], p[32], count: 4)
                + encodeTriplet(p[12], p[33], p[54], count: 4)
                + encodeTriplet(p[34], p[55], p[13], count: 4)
                + encodeTriplet(p[56], p[14], p[35], count: 4)
                + encodeTriplet(p[15], p[36], p[57], count: 4)
                + encodeTriplet(p[37], p[58], p[16], count: 4)
                + encodeTriplet(p[59], p[17], p[38], count: 4)
                + encodeTriplet(p[18], p[39], p[60], count: 4)
                + encodeTriplet(p[40], p[61], p[19], count: 4)
                + encodeTriplet(p[62], p[20], p[41], count: 4)
                + encodeTriplet(0, 0, p[63], count: 2)
        }
    }

    private static func shaCrypt(
        password: String,
        salt: String,
        rounds: Int,
        includeRoundsPrefix: Bool,
        algID: String,
        digestSize: Int,
        hash: ([UInt8]) -> [UInt8],
        encodeDigest: ([UInt8]) -> String
    ) -> String {
        let pwBytes = Array(password.utf8)
        let saltBytes = Array(salt.utf8.prefix(16))
        let effectiveSalt = String(decoding: saltBytes, as: UTF8.self)
        let clampedRounds = max(1000, min(999_999_999, rounds))

        let bDigest = hash(pwBytes + saltBytes + pwBytes)

        var aInput: [UInt8] = []
        aInput.append(contentsOf: pwBytes)
        aInput.append(contentsOf: saltBytes)

        var remaining = pwBytes.count
        while remaining > digestSize {
            aInput.append(contentsOf: bDigest)
            remaining -= digestSize
        }
        if remaining > 0 {
            aInput.append(contentsOf: bDigest[0..<remaining])
        }

        var lenBits = pwBytes.count
        while lenBits > 0 {
            if (lenBits & 1) != 0 {
                aInput.append(contentsOf: bDigest)
            } else {
                aInput.append(contentsOf: pwBytes)
            }
            lenBits >>= 1
        }

        var p = hash(aInput)

        var dpInput: [UInt8] = []
        dpInput.reserveCapacity(pwBytes.count * pwBytes.count)
        for _ in 0..<pwBytes.count {
            dpInput.append(contentsOf: pwBytes)
        }
        let dp = hash(dpInput)
        let pSeq = repeatBytes(dp, length: pwBytes.count)

        var dsInput: [UInt8] = []
        let sCount = 16 + Int(p[0])
        dsInput.reserveCapacity(sCount * saltBytes.count)
        for _ in 0..<sCount {
            dsInput.append(contentsOf: saltBytes)
        }
        let ds = hash(dsInput)
        let sSeq = repeatBytes(ds, length: saltBytes.count)

        for i in 0..<clampedRounds {
            var cInput: [UInt8] = []
            if (i & 1) != 0 {
                cInput.append(contentsOf: pSeq)
            } else {
                cInput.append(contentsOf: p)
            }
            if i % 3 != 0 {
                cInput.append(contentsOf: sSeq)
            }
            if i % 7 != 0 {
                cInput.append(contentsOf: pSeq)
            }
            if (i & 1) != 0 {
                cInput.append(contentsOf: p)
            } else {
                cInput.append(contentsOf: pSeq)
            }
            p = hash(cInput)
        }

        let encoded = encodeDigest(p)
        let roundsPart = includeRoundsPrefix ? "rounds=\(clampedRounds)$" : ""
        return "$\(algID)$\(roundsPart)\(effectiveSalt)$\(encoded)"
    }

    private static func repeatBytes(_ source: [UInt8], length: Int) -> [UInt8] {
        guard length > 0, !source.isEmpty else { return [] }
        var result: [UInt8] = []
        result.reserveCapacity(length)
        while result.count < length {
            let needed = min(source.count, length - result.count)
            result.append(contentsOf: source[0..<needed])
        }
        return result
    }

    private static func encodeTriplet(_ b2: UInt8, _ b1: UInt8, _ b0: UInt8, count: Int) -> String {
        var w = (Int(b2) << 16) | (Int(b1) << 8) | Int(b0)
        var chars: [Character] = []
        chars.reserveCapacity(count)
        for _ in 0..<count {
            chars.append(cryptAlphabet[w & 0x3F])
            w >>= 6
        }
        return String(chars)
    }
}
