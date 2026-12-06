import Foundation

extension Error {
    /// Returns `true` when this error represents structured concurrency or URLSession task cancellation
    /// across all macOS locales (including zh-Hans `"已取消"`).
    var isCancellationError: Bool {
        if self is CancellationError {
            return true
        }
        if let urlError = self as? URLError, urlError.code == .cancelled {
            return true
        }
        let nsError = self as NSError
        if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled {
            return true
        }
        if nsError.domain == NSCocoaErrorDomain && nsError.code == NSUserCancelledError {
            return true
        }
        if let rpcError = self as? RPCError,
           case let .networkError(detail) = rpcError {
            let lower = detail.lowercased()
            if lower.contains("cancelled") || lower.contains("canceled") || detail.contains("已取消") {
                return true
            }
        }
        return Task.isCancelled
    }
}

/// Safe numeric conversions that never trap on NaN, Infinity, or 64-bit `Double(Int.max)` rounding overflow.
enum SafeNumericCast {
    /// Lower bound of `Int64` representable exactly in IEEE-754 `Double` (`-2^63`).
    private static let minInt64Double: Double = -9_223_372_036_854_775_808.0
    /// Strict upper bound (`2^63`), since `Double(Int64.max)` rounds up to `2^63` which traps on `Int64(double)`.
    private static let exclusiveMaxInt64Double: Double = 9_223_372_036_854_775_808.0

    static func int(from value: Double) -> Int? {
        guard value.isFinite else { return nil }
        let truncated = value.rounded(.towardZero)
        guard truncated >= minInt64Double && truncated < exclusiveMaxInt64Double else {
            return nil
        }
        return Int(truncated)
    }

    static func int64(from value: Double) -> Int64? {
        guard value.isFinite else { return nil }
        let truncated = value.rounded(.towardZero)
        guard truncated >= minInt64Double && truncated < exclusiveMaxInt64Double else {
            return nil
        }
        return Int64(truncated)
    }

    static func clampedNonNegativeInt(from value: Double) -> Int {
        guard value.isFinite, value > 0 else { return 0 }
        let floored = value.rounded(.down)
        if floored >= exclusiveMaxInt64Double {
            return Int.max
        }
        return Int(floored)
    }
}
