import Foundation

/// Centralized, type-safe semantic localization namespace backed by `Localizable.xcstrings` (`sourceLanguage = "en"`).
///
/// Key convention: `<domain>.<subdomain>.<slug>` (lowercase dot-separated `snake_case`),
/// designed for clean cross-platform sharing between the macOS SwiftUI and future Windows WinUI 3 clients.
enum L10n {
    /// Marks an intentionally non-localized technical literal (IP example, protocol name, unit, symbol)
    /// so Swift's string extractor does not emit it into `Localizable.xcstrings`.
    @inline(__always)
    static func verbatim(_ value: String) -> String {
        value
    }
}
