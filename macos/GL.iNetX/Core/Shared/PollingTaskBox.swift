import Foundation

/// Thread-safe generational task holder that automatically cancels its active polling task on `deinit`.
final class PollingTaskBox: @unchecked Sendable {
    private let lock = NSLock()
    private var task: Task<Void, Never>?
    private var generation: Int = 0

    deinit {
        lock.lock()
        task?.cancel()
        task = nil
        lock.unlock()
    }

    @discardableResult
    func nextGeneration() -> Int {
        lock.lock()
        defer { lock.unlock() }
        task?.cancel()
        task = nil
        generation &+= 1
        return generation
    }

    func isCurrent(_ expected: Int) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return generation == expected
    }

    func setTask(_ newTask: Task<Void, Never>) {
        lock.lock()
        defer { lock.unlock() }
        task?.cancel()
        task = newTask
    }

    func cancel() {
        lock.lock()
        defer { lock.unlock() }
        generation &+= 1
        task?.cancel()
        task = nil
    }
}
