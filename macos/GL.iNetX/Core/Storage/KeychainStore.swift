import Foundation
import Security

enum KeychainError: LocalizedError, Equatable, Sendable {
    case encodingFailed
    case decodingFailed
    case unexpectedStatus(OSStatus)

    var errorDescription: String? {
        switch self {
        case .encodingFailed:
            return L10n.Connection.Keychain.unableToSerializeRouterCredentials
        case .decodingFailed:
            return L10n.Connection.Keychain.unableParseRouterCredentialsSaved
        case .unexpectedStatus(let status):
            let statusText = String(status)
            if let message = SecCopyErrorMessageString(status, nil) as String? {
                return L10n.Connection.Keychain.keychainErrorFormatted(statusText, message)
            }
            return L10n.Connection.Keychain.keychainError(statusText)
        }
    }
}

protocol CredentialsStoring: Sendable {
    func save(_ credentials: RouterCredentials) throws
    func load() throws -> RouterCredentials?
    func delete() throws
}

struct KeychainItemQuery: Sendable, Equatable, Hashable {
    let service: String
    let account: String
}

enum KeychainLookupOutcome: Sendable, Equatable {
    case foundData(Data)
    case foundUnexpectedItem
    case notFound
    case error(OSStatus)
}

protocol KeychainBackend: Sendable {
    func update(query: KeychainItemQuery, data: Data) -> OSStatus
    func add(query: KeychainItemQuery, data: Data) -> OSStatus
    func copyMatching(query: KeychainItemQuery) -> KeychainLookupOutcome
    func delete(query: KeychainItemQuery) -> OSStatus
}

#if DEBUG
final class InMemoryKeychainBackend: KeychainBackend, @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [KeychainItemQuery: Data] = [:]

    private var _nextUpdateStatus: OSStatus?
    private var _nextAddStatus: OSStatus?
    private var _nextCopyOutcome: KeychainLookupOutcome?
    private var _nextDeleteStatus: OSStatus?

    private var _updateCount = 0
    private var _addCount = 0
    private var _copyMatchingCount = 0
    private var _deleteCount = 0

    var nextUpdateStatus: OSStatus? {
        get { lock.withLock { _nextUpdateStatus } }
        set { lock.withLock { _nextUpdateStatus = newValue } }
    }

    var nextAddStatus: OSStatus? {
        get { lock.withLock { _nextAddStatus } }
        set { lock.withLock { _nextAddStatus = newValue } }
    }

    var nextCopyOutcome: KeychainLookupOutcome? {
        get { lock.withLock { _nextCopyOutcome } }
        set { lock.withLock { _nextCopyOutcome = newValue } }
    }

    var nextDeleteStatus: OSStatus? {
        get { lock.withLock { _nextDeleteStatus } }
        set { lock.withLock { _nextDeleteStatus = newValue } }
    }

    var updateCount: Int { lock.withLock { _updateCount } }
    var addCount: Int { lock.withLock { _addCount } }
    var copyMatchingCount: Int { lock.withLock { _copyMatchingCount } }
    var deleteCount: Int { lock.withLock { _deleteCount } }

    func seedRawData(_ data: Data, for query: KeychainItemQuery) {
        lock.withLock {
            storage[query] = data
        }
    }

    func update(query: KeychainItemQuery, data: Data) -> OSStatus {
        lock.withLock {
            _updateCount += 1
            if let injected = _nextUpdateStatus {
                _nextUpdateStatus = nil
                return injected
            }
            guard storage[query] != nil else {
                return errSecItemNotFound
            }
            storage[query] = data
            return errSecSuccess
        }
    }

    func add(query: KeychainItemQuery, data: Data) -> OSStatus {
        lock.withLock {
            _addCount += 1
            if let injected = _nextAddStatus {
                _nextAddStatus = nil
                return injected
            }
            guard storage[query] == nil else {
                return errSecDuplicateItem
            }
            storage[query] = data
            return errSecSuccess
        }
    }

    func copyMatching(query: KeychainItemQuery) -> KeychainLookupOutcome {
        lock.withLock {
            _copyMatchingCount += 1
            if let injected = _nextCopyOutcome {
                _nextCopyOutcome = nil
                return injected
            }
            if let data = storage[query] {
                return .foundData(data)
            }
            return .notFound
        }
    }

    func delete(query: KeychainItemQuery) -> OSStatus {
        lock.withLock {
            _deleteCount += 1
            if let injected = _nextDeleteStatus {
                _nextDeleteStatus = nil
                return injected
            }
            return storage.removeValue(forKey: query) != nil ? errSecSuccess : errSecItemNotFound
        }
    }
}

private final class SecItemCallCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var _count = 0

    var count: Int {
        lock.withLock { _count }
    }

    func increment() {
        lock.withLock {
            _count += 1
        }
    }
}
#endif

private final class SecurityKeychainBackend: KeychainBackend, Sendable {
    func update(query: KeychainItemQuery, data: Data) -> OSStatus {
#if DEBUG
        KeychainStore.recordSecItemCall()
        precondition(!KeychainStore.isRunningXCTest, "SecItem* APIs must never execute during XCTest")
#endif
        // Note: macOS file-based login keychain ignores `kSecAttrAccessible`, and
        // `kSecUseDataProtectionKeychain` requires a team-signed provisioning profile
        // (unavailable in ad-hoc signed releases). `kSecAttrSynchronizable = false`
        // keeps credentials local to this device's encrypted login keychain.
        let attributes: [String: Any] = [
            kSecValueData as String: data
        ]
        return SecItemUpdate(baseQuery(for: query) as CFDictionary, attributes as CFDictionary)
    }

    func add(query: KeychainItemQuery, data: Data) -> OSStatus {
#if DEBUG
        KeychainStore.recordSecItemCall()
        precondition(!KeychainStore.isRunningXCTest, "SecItem* APIs must never execute during XCTest")
#endif
        var addQuery = baseQuery(for: query)
        addQuery[kSecValueData as String] = data
        return SecItemAdd(addQuery as CFDictionary, nil)
    }

    func copyMatching(query: KeychainItemQuery) -> KeychainLookupOutcome {
#if DEBUG
        KeychainStore.recordSecItemCall()
        precondition(!KeychainStore.isRunningXCTest, "SecItem* APIs must never execute during XCTest")
#endif
        var lookupQuery = baseQuery(for: query)
        lookupQuery[kSecReturnData as String] = true
        lookupQuery[kSecMatchLimit as String] = kSecMatchLimitOne

        var item: CFTypeRef?
        let status = SecItemCopyMatching(lookupQuery as CFDictionary, &item)
        if status == errSecItemNotFound {
            return .notFound
        }
        guard status == errSecSuccess else {
            return .error(status)
        }
        guard let data = item as? Data else {
            return .foundUnexpectedItem
        }
        return .foundData(data)
    }

    func delete(query: KeychainItemQuery) -> OSStatus {
#if DEBUG
        KeychainStore.recordSecItemCall()
        precondition(!KeychainStore.isRunningXCTest, "SecItem* APIs must never execute during XCTest")
#endif
        return SecItemDelete(baseQuery(for: query) as CFDictionary)
    }

    private func baseQuery(for query: KeychainItemQuery) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: query.service,
            kSecAttrAccount as String: query.account,
            kSecAttrSynchronizable as String: kCFBooleanFalse as Any
        ]
    }
}

/// Persists router connection settings and password in macOS Keychain using Security.framework.
final class KeychainStore: CredentialsStoring, Sendable {
#if DEBUG
    static var isRunningXCTest: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
            || NSClassFromString("XCTestCase") != nil
    }

    private static let secItemCallCounter = SecItemCallCounter()

    static var secItemCallCount: Int {
        secItemCallCounter.count
    }

    fileprivate static func recordSecItemCall() {
        secItemCallCounter.increment()
    }
#endif

    private let service: String
    private let account: String
    private let backend: any KeychainBackend

    init(
        service: String = "com.glinetx.router.credentials",
        account: String = "default_router",
        backend: (any KeychainBackend)? = nil
    ) {
        self.service = service
        self.account = account
        if let backend {
            self.backend = backend
        } else {
#if DEBUG
            self.backend = Self.isRunningXCTest
                ? InMemoryKeychainBackend()
                : SecurityKeychainBackend()
#else
            self.backend = SecurityKeychainBackend()
#endif
        }
    }

    func save(_ credentials: RouterCredentials) throws {
        guard let data = try? JSONEncoder().encode(credentials) else {
            throw KeychainError.encodingFailed
        }

        let query = KeychainItemQuery(service: service, account: account)
        let updateStatus = backend.update(query: query, data: data)
        if updateStatus == errSecSuccess {
            return
        }
        if updateStatus != errSecItemNotFound {
            throw KeychainError.unexpectedStatus(updateStatus)
        }

        let addStatus = backend.add(query: query, data: data)
        if addStatus == errSecSuccess {
            return
        }
        // Recover from concurrent first-time insert race (TOCTOU) by retrying update once.
        if addStatus == errSecDuplicateItem {
            let retryStatus = backend.update(query: query, data: data)
            if retryStatus == errSecSuccess {
                return
            }
            throw KeychainError.unexpectedStatus(retryStatus)
        }
        throw KeychainError.unexpectedStatus(addStatus)
    }

    func load() throws -> RouterCredentials? {
        let query = KeychainItemQuery(service: service, account: account)
        switch backend.copyMatching(query: query) {
        case .notFound:
            return nil
        case .foundUnexpectedItem:
            throw KeychainError.decodingFailed
        case .error(let status):
            throw KeychainError.unexpectedStatus(status)
        case .foundData(let data):
            guard let credentials = try? JSONDecoder().decode(RouterCredentials.self, from: data) else {
                throw KeychainError.decodingFailed
            }
            return credentials
        }
    }

    func delete() throws {
        let query = KeychainItemQuery(service: service, account: account)
        let status = backend.delete(query: query)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError.unexpectedStatus(status)
        }
    }
}
