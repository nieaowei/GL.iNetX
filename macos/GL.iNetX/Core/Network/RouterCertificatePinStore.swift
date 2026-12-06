import CryptoKit
import Foundation
import Security

extension Notification.Name {
    static let glRouterCertificateMismatch = Notification.Name("glRouterCertificateMismatch")
    static let glRouterCertificateTrusted = Notification.Name("glRouterCertificateTrusted")
}

struct CertificateMismatchEvent: Equatable, Identifiable, Sendable {
    let id = UUID()
    let host: String
    let port: Int
    let expectedFingerprint: String
    let actualFingerprint: String

    init(host: String, port: Int = 443, expectedFingerprint: String, actualFingerprint: String) {
        self.host = host
        self.port = port > 0 ? port : 443
        self.expectedFingerprint = expectedFingerprint
        self.actualFingerprint = actualFingerprint
    }

    var endpointDisplay: String {
        port == 443 ? host : "\(host):\(port)"
    }

    var formattedExpected: String {
        Self.formatFingerprint(expectedFingerprint)
    }

    var formattedActual: String {
        Self.formatFingerprint(actualFingerprint)
    }

    static func formatFingerprint(_ hex: String) -> String {
        let upper = hex.uppercased()
        var pairs: [String] = []
        pairs.reserveCapacity(upper.count / 2)
        var idx = upper.startIndex
        while idx < upper.endIndex {
            let next = upper.index(idx, offsetBy: 2, limitedBy: upper.endIndex) ?? upper.endIndex
            pairs.append(String(upper[idx..<next]))
            idx = next
        }
        return pairs.joined(separator: ":")
    }
}

enum CertificatePinEvaluation: Equatable, Sendable {
    case trustedFirstUse(host: String, fingerprint: String)
    case matched(host: String, fingerprint: String)
    case mismatch(host: String, expected: String, actual: String)
}

/// Thread-safe Trust-On-First-Use (TOFU) SHA-256 leaf-certificate pin store keyed by normalized `(host, port)`.
/// Keying by port is essential for GL.iNet routers because nginx (`/rpc` on :443) and OpenWrt uhttpd
/// (LuCI on :8443) serve independent self-signed certificates on the same IP address.
final class RouterCertificatePinStore: @unchecked Sendable {
    static let shared = RouterCertificatePinStore()

    private let lock = NSLock()
    private let legacyDefaultsKey = "com.glinetx.tofu.cert_fingerprints"
    private let defaultsKey = "com.glinetx.tofu.cert_fingerprints.v2"
    private let persistToDefaults: Bool
    private var fingerprints: [String: String]

    init(persistToDefaults: Bool? = nil) {
        let shouldPersist: Bool
        if let persistToDefaults {
            shouldPersist = persistToDefaults
        } else {
#if DEBUG
            shouldPersist = !KeychainStore.isRunningXCTest
#else
            shouldPersist = true
#endif
        }
        self.persistToDefaults = shouldPersist
        if shouldPersist {
            // Clear legacy host-only pin table so RPC (:443) and LuCI (:8443) never collide.
            UserDefaults.standard.removeObject(forKey: legacyDefaultsKey)
            if let saved = UserDefaults.standard.dictionary(forKey: defaultsKey) as? [String: String] {
                self.fingerprints = saved
            } else {
                self.fingerprints = [:]
            }
        } else {
            self.fingerprints = [:]
        }
    }

    private static func normalizedPinKey(host: String, port: Int) -> (host: String, key: String) {
        let normalizedHost = LANTrustDelegate.normalizeHost(host) ?? host.lowercased()
        let effectivePort = port > 0 ? port : 443
        return (normalizedHost, "\(normalizedHost):\(effectivePort)")
    }

    static func sha256Fingerprint(of serverTrust: SecTrust) -> String? {
        guard let chain = SecTrustCopyCertificateChain(serverTrust) as? [SecCertificate],
              let leaf = chain.first else {
            return nil
        }
        let derData = SecCertificateCopyData(leaf) as Data
        let digest = SHA256.hash(data: derData)
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    func evaluate(host: String, port: Int = 443, fingerprint: String) -> CertificatePinEvaluation {
        let (normalizedHost, key) = Self.normalizedPinKey(host: host, port: port)
        let normalizedFP = fingerprint.lowercased()

        return lock.withLock {
            if let existing = fingerprints[key] {
                if existing == normalizedFP {
                    return .matched(host: normalizedHost, fingerprint: normalizedFP)
                }
                return .mismatch(host: normalizedHost, expected: existing, actual: normalizedFP)
            }
            fingerprints[key] = normalizedFP
            persistLocked()
            return .trustedFirstUse(host: normalizedHost, fingerprint: normalizedFP)
        }
    }

    func trustFingerprint(_ fingerprint: String, forHost host: String, port: Int = 443) {
        let (_, key) = Self.normalizedPinKey(host: host, port: port)
        let normalizedFP = fingerprint.lowercased()
        lock.withLock {
            fingerprints[key] = normalizedFP
            persistLocked()
        }
    }

    func fingerprint(forHost host: String, port: Int = 443) -> String? {
        let (_, key) = Self.normalizedPinKey(host: host, port: port)
        return lock.withLock { fingerprints[key] }
    }

    func clearFingerprint(forHost host: String, port: Int = 443) {
        let (_, key) = Self.normalizedPinKey(host: host, port: port)
        lock.withLock {
            fingerprints.removeValue(forKey: key)
            persistLocked()
        }
    }

    func clearAll() {
        lock.withLock {
            fingerprints.removeAll()
            persistLocked()
        }
    }

    private func persistLocked() {
        guard persistToDefaults else { return }
        UserDefaults.standard.set(fingerprints, forKey: defaultsKey)
    }
}
