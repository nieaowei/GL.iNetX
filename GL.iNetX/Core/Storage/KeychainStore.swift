import Foundation
import Security

enum KeychainError: LocalizedError, Equatable, Sendable {
    case encodingFailed
    case decodingFailed
    case unexpectedStatus(OSStatus)

    var errorDescription: String? {
        switch self {
        case .encodingFailed:
            return "无法序列化路由器凭据。"
        case .decodingFailed:
            return "无法解析 Keychain 中保存的路由器凭据。"
        case .unexpectedStatus(let status):
            if let message = SecCopyErrorMessageString(status, nil) as String? {
                return "Keychain 错误 (\(status)): \(message)"
            }
            return "Keychain 错误 (\(status))。"
        }
    }
}

protocol CredentialsStoring: Sendable {
    func save(_ credentials: RouterCredentials) throws
    func load() throws -> RouterCredentials?
    func delete() throws
}

/// Persists router connection settings and password in macOS Keychain using Security.framework.
final class KeychainStore: CredentialsStoring, Sendable {
    private let service: String
    private let account: String

    init(
        service: String = "com.glinetx.router.credentials",
        account: String = "default_router"
    ) {
        self.service = service
        self.account = account
    }

    func save(_ credentials: RouterCredentials) throws {
        guard let data = try? JSONEncoder().encode(credentials) else {
            throw KeychainError.encodingFailed
        }

        let query = baseQuery()
        let attributes: [String: Any] = [
            kSecValueData as String: data
        ]

        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecSuccess {
            return
        }
        if updateStatus != errSecItemNotFound {
            throw KeychainError.unexpectedStatus(updateStatus)
        }

        var addQuery = query
        addQuery[kSecValueData as String] = data
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock

        let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
        guard addStatus == errSecSuccess else {
            throw KeychainError.unexpectedStatus(addStatus)
        }
    }

    func load() throws -> RouterCredentials? {
        var query = baseQuery()
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound {
            return nil
        }
        guard status == errSecSuccess else {
            throw KeychainError.unexpectedStatus(status)
        }
        guard let data = item as? Data,
              let credentials = try? JSONDecoder().decode(RouterCredentials.self, from: data)
        else {
            throw KeychainError.decodingFailed
        }
        return credentials
    }

    func delete() throws {
        let status = SecItemDelete(baseQuery() as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError.unexpectedStatus(status)
        }
    }

    private func baseQuery() -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
    }
}
