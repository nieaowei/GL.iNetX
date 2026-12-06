import CryptoKit
import Foundation
import Security

extension Notification.Name {
    static let glRouterCertificateMismatch = Notification.Name("glRouterCertificateMismatch")
}

struct CertificateMismatchEvent: Equatable, Identifiable, Sendable {
    let id = UUID()
    let host: String
    let expectedFingerprint: String
    let actualFingerprint: String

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

/// Thread-safe Trust-On-First-Use (TOFU) SHA-256 leaf-certificate pin store keyed by normalized router host.
final class RouterCertificatePinStore: @unchecked Sendable {
    static let shared = RouterCertificatePinStore()

    private let lock = NSLock()
    private let defaultsKey = "com.glinetx.tofu.cert_fingerprints"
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
        if shouldPersist,
           let saved = UserDefaults.standard.dictionary(forKey: defaultsKey) as? [String: String] {
            self.fingerprints = saved
        } else {
            self.fingerprints = [:]
        }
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

    func evaluate(host: String, fingerprint: String) -> CertificatePinEvaluation {
        let normalizedHost = LANTrustDelegate.normalizeHost(host) ?? host.lowercased()
        let normalizedFP = fingerprint.lowercased()

        return lock.withLock {
            if let existing = fingerprints[normalizedHost] {
                if existing == normalizedFP {
                    return .matched(host: normalizedHost, fingerprint: normalizedFP)
                }
                return .mismatch(host: normalizedHost, expected: existing, actual: normalizedFP)
            }
            fingerprints[normalizedHost] = normalizedFP
            persistLocked()
            return .trustedFirstUse(host: normalizedHost, fingerprint: normalizedFP)
        }
    }

    func trustFingerprint(_ fingerprint: String, forHost host: String) {
        let normalizedHost = LANTrustDelegate.normalizeHost(host) ?? host.lowercased()
        let normalizedFP = fingerprint.lowercased()
        lock.withLock {
            fingerprints[normalizedHost] = normalizedFP
            persistLocked()
        }
    }

    func fingerprint(forHost host: String) -> String? {
        let normalizedHost = LANTrustDelegate.normalizeHost(host) ?? host.lowercased()
        return lock.withLock { fingerprints[normalizedHost] }
    }

    func clearFingerprint(forHost host: String) {
        let normalizedHost = LANTrustDelegate.normalizeHost(host) ?? host.lowercased()
        lock.withLock {
            fingerprints.removeValue(forKey: normalizedHost)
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
