import Foundation

// MARK: - Canonical Shared Tolerant Codable Primitives

/// Decodes `Int`, exact integer `Decimal`/`Double` within `Int.min...Int.max`, or numeric `String`
/// without trapping on `2^63` (`9223372036854775808.0`).
struct FlexibleInt: Codable, Equatable, Hashable, Sendable, ExpressibleByIntegerLiteral {
    let value: Int

    init(_ value: Int) {
        self.value = value
    }

    init(integerLiteral value: Int) {
        self.value = value
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let intVal = try? container.decode(Int.self) {
            self.value = intVal
            return
        }
        if let decimalVal = try? container.decode(Decimal.self) {
            if let safe = Self.safeExactInt(from: decimalVal) {
                self.value = safe
                return
            }
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Numeric value out of range or non-integer for FlexibleInt"
            )
        }
        if let strVal = try? container.decode(String.self) {
            let trimmed = strVal.trimmingCharacters(in: .whitespacesAndNewlines)
            if let intVal = Int(trimmed) {
                self.value = intVal
                return
            }
            if let doubleVal = Double(trimmed),
               doubleVal.isFinite,
               !trimmed.lowercased().contains("x"),
               let decimalVal = Decimal(string: trimmed, locale: Locale(identifier: "en_US_POSIX")),
               let safe = Self.safeExactInt(from: decimalVal) {
                self.value = safe
                return
            }
        }
        throw DecodingError.dataCorruptedError(
            in: container,
            debugDescription: "Expected Int, exact integer number, or numeric String for FlexibleInt"
        )
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(value)
    }

    static func safeExactInt(from decimal: Decimal) -> Int? {
        guard !decimal.isNaN else { return nil }
        var rounded = Decimal()
        var original = decimal
        NSDecimalRound(&rounded, &original, 0, .plain)
        guard rounded == decimal else { return nil }
        guard decimal >= Decimal(Int.min), decimal <= Decimal(Int.max) else {
            return nil
        }
        return Int(exactly: NSDecimalNumber(decimal: decimal).int64Value)
    }
}

/// Decodes `Int64`, finite in-range `Double`, or numeric `String` (e.g. `"130604476"` in `clients.get_list`).
struct FlexibleInt64: Codable, Equatable, Hashable, Sendable, ExpressibleByIntegerLiteral {
    let value: Int64

    init(_ value: Int64) {
        self.value = value
    }

    init(integerLiteral value: Int64) {
        self.value = value
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let intVal = try? container.decode(Int64.self) {
            self.value = intVal
            return
        }
        if let doubleVal = try? container.decode(Double.self),
           let safeVal = SafeNumericCast.int64(from: doubleVal) {
            self.value = safeVal
            return
        }
        if let strVal = try? container.decode(String.self) {
            let trimmed = strVal.trimmingCharacters(in: .whitespacesAndNewlines)
            if let intVal = Int64(trimmed) {
                self.value = intVal
                return
            }
            if let doubleVal = Double(trimmed),
               let safeVal = SafeNumericCast.int64(from: doubleVal) {
                self.value = safeVal
                return
            }
        }
        throw DecodingError.dataCorruptedError(
            in: container,
            debugDescription: "Expected Int64, Double, or numeric String for FlexibleInt64"
        )
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(value)
    }
}

/// Decodes `Bool`, `0`/`1` `Int`, or `"true"`/`"false"`/`"1"`/`"0"`/`"yes"`/`"no"`/`"on"`/`"off"` `String`.
struct FlexibleBool: Codable, Equatable, Hashable, Sendable, ExpressibleByBooleanLiteral {
    let value: Bool

    init(_ value: Bool) {
        self.value = value
    }

    init(booleanLiteral value: Bool) {
        self.value = value
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let boolVal = try? container.decode(Bool.self) {
            self.value = boolVal
            return
        }
        if let intVal = try? container.decode(Int.self) {
            self.value = intVal != 0
            return
        }
        if let strVal = try? container.decode(String.self) {
            switch strVal.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
            case "true", "1", "yes", "on":
                self.value = true
                return
            case "false", "0", "no", "off", "":
                self.value = false
                return
            default:
                break
            }
        }
        throw DecodingError.dataCorruptedError(
            in: container,
            debugDescription: "Expected Bool, Int, or Bool-like String for FlexibleBool"
        )
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(value)
    }
}

/// Decodes `String`, `Int64`, finite `Double`, or `Bool` tolerantly into a `String`.
struct FlexibleString: Codable, Equatable, Hashable, Sendable, ExpressibleByStringLiteral {
    let value: String

    init(_ value: String) {
        self.value = value
    }

    init(stringLiteral value: String) {
        self.value = value
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let strVal = try? container.decode(String.self) {
            self.value = strVal
            return
        }
        if let intVal = try? container.decode(Int64.self) {
            self.value = String(intVal)
            return
        }
        if let doubleVal = try? container.decode(Double.self), doubleVal.isFinite {
            if doubleVal.rounded(.towardZero) == doubleVal,
               let int64Val = SafeNumericCast.int64(from: doubleVal) {
                self.value = String(int64Val)
            } else {
                self.value = String(doubleVal)
            }
            return
        }
        if let boolVal = try? container.decode(Bool.self) {
            self.value = boolVal ? "true" : "false"
            return
        }
        throw DecodingError.dataCorruptedError(
            in: container,
            debugDescription: "Expected String, number, or Bool for FlexibleString"
        )
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(value)
    }
}

/// Decodes `String`, `Int`, or `Int64` into a canonical string + optional integer value.
struct FlexibleID: Codable, Equatable, Hashable, Sendable {
    let stringValue: String
    let intValue: Int?

    init(_ stringValue: String) {
        let trimmed = stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        self.stringValue = trimmed
        self.intValue = Int(trimmed)
    }

    init(_ intValue: Int) {
        self.stringValue = String(intValue)
        self.intValue = intValue
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let intVal = try? container.decode(Int.self) {
            self.stringValue = String(intVal)
            self.intValue = intVal
            return
        }
        if let int64Val = try? container.decode(Int64.self) {
            self.stringValue = String(int64Val)
            self.intValue = Int(exactly: int64Val)
            return
        }
        if let strVal = try? container.decode(String.self) {
            let trimmed = strVal.trimmingCharacters(in: .whitespacesAndNewlines)
            self.stringValue = trimmed
            self.intValue = Int(trimmed)
            return
        }
        throw DecodingError.dataCorruptedError(
            in: container,
            debugDescription: "Expected String or Int for FlexibleID"
        )
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        if let intValue {
            try container.encode(intValue)
        } else {
            try container.encode(stringValue)
        }
    }
}

/// Tagged polymorphic identifier preserving whether the wire payload was integer or string.
enum FlexibleTaggedID: Codable, Equatable, Hashable, Sendable {
    case int(Int)
    case string(String)

    var intValue: Int? {
        switch self {
        case .int(let value):
            return value
        case .string(let value):
            return Int(value.trimmingCharacters(in: .whitespacesAndNewlines))
        }
    }

    var stringValue: String {
        switch self {
        case .int(let value):
            return String(value)
        case .string(let value):
            return value
        }
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let intVal = try? container.decode(Int.self) {
            self = .int(intVal)
            return
        }
        if let decimalVal = try? container.decode(Decimal.self) {
            if let exact = FlexibleInt.safeExactInt(from: decimalVal) {
                self = .int(exact)
                return
            }
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Numeric value out of range or non-integer for FlexibleTaggedID"
            )
        }
        if let strVal = try? container.decode(String.self) {
            self = .string(strVal)
            return
        }
        throw DecodingError.dataCorruptedError(
            in: container,
            debugDescription: "Expected Int or String for FlexibleTaggedID"
        )
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .int(let value):
            try container.encode(value)
        case .string(let value):
            try container.encode(value)
        }
    }
}

// MARK: - Domain Compatibility Aliases

typealias AppsFlexibleInt = FlexibleInt
typealias ClientsFlexibleInt = FlexibleInt
typealias NetworkFlexibleInt = FlexibleInt
typealias VPNFlexibleInt = FlexibleInt
typealias NetworkFlexibleString = FlexibleString
typealias ClientsFlexibleID = FlexibleID
typealias NetworkFlexibleID = FlexibleID
typealias AppsFlexibleID = FlexibleTaggedID
typealias VPNFlexibleID = FlexibleTaggedID

// MARK: - Unified KeyedDecodingContainer Tolerant Helpers

extension KeyedDecodingContainer {
    func decodeFlexibleBoolIfPresent(forKey key: Key) -> Bool? {
        guard contains(key) else { return nil }
        if (try? decodeNil(forKey: key)) == true { return nil }
        return (try? decode(FlexibleBool.self, forKey: key))?.value
    }

    func decodeFlexibleBool(forKey key: Key, default defaultValue: Bool = false) -> Bool {
        decodeFlexibleBoolIfPresent(forKey: key) ?? defaultValue
    }

    func decodeFlexibleBoolValue(forKey key: Key, default defaultValue: Bool = false) -> Bool {
        decodeFlexibleBoolIfPresent(forKey: key) ?? defaultValue
    }

    func decodeLossyIntIfPresent(forKey key: Key) -> Int? {
        guard contains(key) else { return nil }
        if (try? decodeNil(forKey: key)) == true { return nil }
        return (try? decode(FlexibleInt.self, forKey: key))?.value
    }

    func decodeLossyOptionalInt(forKey key: Key) -> Int? {
        decodeLossyIntIfPresent(forKey: key)
    }

    func decodeLossyInt(forKey key: Key, default defaultValue: Int = 0) -> Int {
        decodeLossyIntIfPresent(forKey: key) ?? defaultValue
    }

    func decodeLossyFlexibleInt64(forKey key: Key, default defaultValue: Int64 = 0) -> FlexibleInt64 {
        guard contains(key) else { return FlexibleInt64(defaultValue) }
        if (try? decodeNil(forKey: key)) == true { return FlexibleInt64(defaultValue) }
        return (try? decode(FlexibleInt64.self, forKey: key)) ?? FlexibleInt64(defaultValue)
    }

    func decodeLossyOptionalFlexibleInt64(forKey key: Key) -> FlexibleInt64? {
        guard contains(key) else { return nil }
        if (try? decodeNil(forKey: key)) == true { return nil }
        return try? decode(FlexibleInt64.self, forKey: key)
    }

    func decodeLossyStringIfPresent(forKey key: Key) -> String? {
        guard contains(key) else { return nil }
        if (try? decodeNil(forKey: key)) == true { return nil }
        return (try? decode(FlexibleString.self, forKey: key))?.value
    }

    func decodeLossyString(forKey key: Key, default defaultValue: String = "") -> String {
        decodeLossyStringIfPresent(forKey: key) ?? defaultValue
    }

    func decodeLossyDoubleIfPresent(forKey key: Key) -> Double? {
        if let doubleVal = try? decodeIfPresent(Double.self, forKey: key) {
            return doubleVal
        }
        if let intVal = try? decodeIfPresent(Int64.self, forKey: key) {
            return Double(intVal)
        }
        if let strVal = try? decodeIfPresent(String.self, forKey: key) {
            return Double(strVal.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        return nil
    }
}
