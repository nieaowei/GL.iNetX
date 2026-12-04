import Foundation
@testable import GL_iNetX

final class MockCredentialsStore: CredentialsStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var stored: RouterCredentials?
    private var _injectedError: (any Error)?

    var injectedError: (any Error)? {
        get {
            lock.lock()
            defer { lock.unlock() }
            return _injectedError
        }
        set {
            lock.lock()
            _injectedError = newValue
            lock.unlock()
        }
    }

    init(initial: RouterCredentials? = nil) {
        self.stored = initial
    }

    func save(_ credentials: RouterCredentials) throws {
        lock.lock()
        defer { lock.unlock() }
        if let err = _injectedError {
            throw err
        }
        stored = credentials
    }

    func load() throws -> RouterCredentials? {
        lock.lock()
        defer { lock.unlock() }
        if let err = _injectedError {
            throw err
        }
        return stored
    }

    func delete() throws {
        lock.lock()
        defer { lock.unlock() }
        if let err = _injectedError {
            throw err
        }
        stored = nil
    }
}
