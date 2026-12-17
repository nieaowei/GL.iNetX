import Foundation

// MARK: - Formatting & Validation Helpers

enum ClientsValidation {
    static let maxAccessControlMACCount = 1000
    static let maxAliasLength = 32
    static let maxSpeedLimitKBps: Int64 = 1_073_741_824
    static let maxDomainLines = 10_000
    static let maxParentalGroups = 10
    static let minParentalGroupMACs = 1
    static let maxParentalGroupMACs = 128
    static let maxParentalGroupNameUTF8Bytes = 64

    // MARK: Formatting

    static func formatBytes(_ bytes: Int64) -> String {
        let clamped = max(0, bytes)
        let units = ["B", "KB", "MB", "GB", "TB"]
        var value = Double(clamped)
        var unitIndex = 0
        while value >= 1024, unitIndex < units.count - 1 {
            value /= 1024
            unitIndex += 1
        }
        if unitIndex == 0 {
            return "\(clamped) B"
        }
        return String(format: "%.2f %@", value, units[unitIndex])
    }

    static func formatSpeed(_ bytesPerSecond: Int64, useBits: Bool = false) -> String {
        let clamped = max(0, bytesPerSecond)
        if useBits {
            let units = ["bps", "Kbps", "Mbps", "Gbps"]
            var value = Double(clamped) * 8.0
            var unitIndex = 0
            while value >= 1000, unitIndex < units.count - 1 {
                value /= 1000
                unitIndex += 1
            }
            if unitIndex == 0 {
                return "\(Int64(value)) bps"
            }
            return String(format: "%.2f %@", value, units[unitIndex])
        } else {
            let units = ["B/s", "KB/s", "MB/s", "GB/s"]
            var value = Double(clamped)
            var unitIndex = 0
            while value >= 1024, unitIndex < units.count - 1 {
                value /= 1024
                unitIndex += 1
            }
            if unitIndex == 0 {
                return "\(clamped) B/s"
            }
            return String(format: "%.2f %@", value, units[unitIndex])
        }
    }

    static func formatSpeedLimitKBps(_ kbps: Int64) -> String {
        guard kbps > 0 else { return L10n.Clients.unlimited }
        if kbps >= 1024 {
            let mbps = Double(kbps) / 1024.0
            if kbps % 1024 == 0 {
                return "\(kbps / 1024) MB/s"
            }
            return String(format: "%.1f MB/s", mbps)
        }
        return "\(kbps) KB/s"
    }

    // MARK: MAC Validation & Normalization

    static func normalizeMAC(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let utf8 = Array(trimmed.utf8)
        guard utf8.count == 17 else { return nil }
        var normalized = [UInt8](repeating: 0, count: 17)
        for index in 0..<17 {
            let byte = utf8[index]
            if index % 3 == 2 {
                guard byte == 0x3A || byte == 0x2D else { return nil } // ':' or '-'
                normalized[index] = 0x3A // ':'
            } else {
                if byte >= 0x30 && byte <= 0x39 { // '0'...'9'
                    normalized[index] = byte
                } else if byte >= 0x41 && byte <= 0x46 { // 'A'...'F'
                    normalized[index] = byte
                } else if byte >= 0x61 && byte <= 0x66 { // 'a'...'f'
                    normalized[index] = byte - 32
                } else {
                    return nil
                }
            }
        }
        return String(decoding: normalized, as: UTF8.self)
    }

    static func isValidMAC(_ raw: String) -> Bool {
        normalizeMAC(raw) != nil
    }

    static func isRandomMAC(_ mac: String) -> Bool {
        let normalized = mac.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard normalized.count >= 2 else { return false }
        let secondChar = normalized[normalized.index(after: normalized.startIndex)]
        return secondChar == "2" || secondChar == "6" || secondChar == "A" || secondChar == "E"
    }

    static func parseBulkMACs(
        _ text: String,
        maxCount: Int = maxAccessControlMACCount
    ) -> (valid: [String], invalid: [String], exceedsLimit: Bool) {
        let cleanedScalars = text.unicodeScalars.filter { scalar in
            scalar == "\n" || scalar == "\r" || scalar == "\t" || scalar == " " || (scalar.value >= 0x20 && scalar.value <= 0x7E)
        }
        let cleanedText = String(String.UnicodeScalarView(cleanedScalars))
        let tokens = cleanedText
            .components(separatedBy: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ",;")))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        var valid: [String] = []
        var seen: Set<String> = []
        var invalid: [String] = []

        for token in tokens {
            if let normalized = normalizeMAC(token) {
                if seen.insert(normalized).inserted {
                    valid.append(normalized)
                }
            } else {
                invalid.append(token)
            }
        }

        return (valid: valid, invalid: invalid, exceedsLimit: valid.count > maxCount)
    }

    static func validateAccessControlList(
        mode: AccessControlMode,
        macs: [String],
        selfMAC: String?
    ) -> String? {
        if macs.count > maxAccessControlMACCount {
            return L10n.Clients.Validation.accessControlListSupportsUp(maxAccessControlMACCount, macs.count)
        }
        for mac in macs where !isValidMAC(mac) {
            return L10n.Clients.Validation.containsInvalidMacAddress(mac)
        }
        let normalizedSet = Set(macs.compactMap { normalizeMAC($0) })
        if let selfMAC, let normalizedSelf = normalizeMAC(selfMAC) {
            switch mode {
            case .black:
                if normalizedSet.contains(normalizedSelf) {
                    return L10n.Clients.Validation.cannotAddCurrentManagementDevice(normalizedSelf)
                }
            case .white:
                if !normalizedSet.contains(normalizedSelf) {
                    return L10n.Clients.Validation.allowlistModeMustIncludeCurrent(normalizedSelf)
                }
            }
        }
        return nil
    }

    static func prepareAccessControlMACsForSave(
        mode: AccessControlMode,
        macs: [String],
        selfMAC: String?
    ) -> (macs: [String], error: String?) {
        var unique: [String] = []
        var seen: Set<String> = []
        for rawMAC in macs {
            guard let normalized = normalizeMAC(rawMAC) else {
                return ([], L10n.Clients.Validation.containsInvalidMacAddress(rawMAC))
            }
            if seen.insert(normalized).inserted {
                unique.append(normalized)
            }
        }

        if mode == .white,
           let selfMAC,
           let normalizedSelf = normalizeMAC(selfMAC),
           !seen.contains(normalizedSelf) {
            if unique.count >= maxAccessControlMACCount {
                return (
                    [],
                    L10n.Clients.Validation.allowlistModeAutomaticallyIncludesCurrent(normalizedSelf, maxAccessControlMACCount - 1, unique.count)
                )
            }
            unique.insert(normalizedSelf, at: 0)
        }

        if let validationError = validateAccessControlList(mode: mode, macs: unique, selfMAC: selfMAC) {
            return ([], validationError)
        }
        return (unique, nil)
    }

    // MARK: Alias & Static Bind Validation

    static func validateAlias(_ alias: String) -> String? {
        if alias.count > maxAliasLength {
            return L10n.Clients.Validation.deviceAliasCannotExceedCharacters(maxAliasLength, alias.count)
        }
        if alias.contains(",") || alias.contains("\"") {
            return L10n.Clients.Validation.deviceAliasCannotContainCommas
        }
        return nil
    }

    static func validateStaticBindName(_ name: String) -> String? {
        if name.count > maxAliasLength {
            return L10n.Clients.Validation.nameCannotExceedCharacters(maxAliasLength)
        }
        if name.contains(",") || name.contains("\"") {
            return L10n.Clients.Validation.nameCannotContainCommasDouble
        }
        return nil
    }

    static func validateHostname(_ hostname: String) -> String? {
        let trimmed = hostname.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let pattern = #"^(?!^\d+$)(?=.{2,63}$)[a-zA-Z0-9]([a-zA-Z0-9-]*[a-zA-Z0-9])?$"#
        if trimmed.range(of: pattern, options: .regularExpression) == nil {
            return L10n.Common.invalidHostname263Letters
        }
        return nil
    }

    static func validateSpeedLimitInput(_ input: String) -> (value: Int64?, error: String?) {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return (0, nil)
        }
        guard trimmed.allSatisfy(\.isNumber), let parsed = Int64(trimmed) else {
            return (nil, L10n.Clients.Validation.speedLimitMustNonNegative)
        }
        if parsed < 0 || parsed > maxSpeedLimitKBps {
            return (nil, L10n.Clients.Validation.speedLimitMustBetween0(maxSpeedLimitKBps))
        }
        return (parsed, nil)
    }

    // MARK: IP / CIDR / Domain / Parental Blacklist Validators

    static func isValidIPv4(_ raw: String) -> Bool {
        let parts = raw.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 4 else { return false }
        for part in parts {
            guard !part.isEmpty, part.count <= 3, part.allSatisfy(\.isNumber) else { return false }
            if part.count > 1 && part.first == "0" { return false }
            guard let octet = Int(part), (0...255).contains(octet) else { return false }
        }
        return true
    }

    static func ipv4UInt32(_ raw: String) -> UInt32? {
        guard isValidIPv4(raw) else { return nil }
        let octets = raw.split(separator: ".").compactMap { UInt32($0) }
        guard octets.count == 4 else { return nil }
        return (octets[0] << 24) | (octets[1] << 16) | (octets[2] << 8) | octets[3]
    }

    static func isIPv4(_ ip: String, inSubnetIP subnetIP: String, netmask: String) -> Bool {
        guard let ipVal = ipv4UInt32(ip),
              let subVal = ipv4UInt32(subnetIP),
              let maskVal = ipv4UInt32(netmask)
        else {
            return false
        }
        return (ipVal & maskVal) == (subVal & maskVal)
    }

    static func isValidIPv4CIDR(_ raw: String) -> Bool {
        let parts = raw.split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 2,
              isValidIPv4(String(parts[0])),
              let prefix = Int(parts[1]),
              (0...32).contains(prefix)
        else {
            return false
        }
        return true
    }

    static func isValidIPv6(_ raw: String) -> Bool {
        var addr = in6_addr()
        return raw.withCString { inet_pton(AF_INET6, $0, &addr) == 1 }
    }

    static func isValidIPv6CIDR(_ raw: String) -> Bool {
        let parts = raw.split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 2,
              isValidIPv6(String(parts[0])),
              let prefix = Int(parts[1]),
              (0...128).contains(prefix)
        else {
            return false
        }
        return true
    }

    static func isValidDomain(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 253 else { return false }
        let pattern = #"^([a-zA-Z0-9][-a-zA-Z0-9]{0,62}(\.[a-zA-Z0-9][-a-zA-Z0-9]{0,62})+\.?)$"#
        return trimmed.range(of: pattern, options: .regularExpression) != nil
    }

    static func isValidParentalProtocolRule(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let pattern = #"^\[([a-zA-Z]+);;(\d+);([^;]*);;\]$"#
        return trimmed.range(of: pattern, options: .regularExpression) != nil
    }

    private static func splitNormalizedLines(_ text: String) -> [String] {
        var normalized = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        while normalized.hasSuffix("\n") {
            normalized.removeLast()
        }
        if normalized.isEmpty {
            return []
        }
        return normalized.components(separatedBy: "\n")
    }

    static func cleanDomainLines(_ text: String) -> String {
        let lines = splitNormalizedLines(text)
        let cleaned: [String] = lines.map { rawLine in
            let trimmed = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty || trimmed.hasPrefix("#") {
                return trimmed
            }
            let commentSplit = trimmed.components(separatedBy: " #")
            let body = commentSplit[0].trimmingCharacters(in: .whitespacesAndNewlines)
            let commentSuffix = commentSplit.count > 1 ? " #" + commentSplit.dropFirst().joined(separator: " #") : ""

            if isValidIPv4CIDR(body) || isValidIPv6CIDR(body) {
                return body + commentSuffix
            }

            var candidate = body
            if let schemeRange = candidate.range(of: "://") {
                candidate = String(candidate[schemeRange.upperBound...])
                    .trimmingCharacters(in: .whitespacesAndNewlines)
            }

            if isValidIPv4CIDR(candidate) || isValidIPv6CIDR(candidate) {
                return candidate + commentSuffix
            }

            if let queryOrFragIndex = candidate.firstIndex(where: { $0 == "?" || $0 == "#" }) {
                candidate = String(candidate[..<queryOrFragIndex])
            }

            if isValidIPv4CIDR(candidate) || isValidIPv6CIDR(candidate) {
                return candidate + commentSuffix
            }

            if let slashIndex = candidate.firstIndex(of: "/") {
                let prefixCandidate = String(candidate[..<slashIndex]).trimmingCharacters(in: .whitespacesAndNewlines)
                let afterSlash = String(candidate[candidate.index(after: slashIndex)...])
                let maskDigits = afterSlash.prefix(while: \.isNumber)
                if !maskDigits.isEmpty {
                    let potentialCIDR = "\(prefixCandidate)/\(maskDigits)"
                    if isValidIPv4CIDR(potentialCIDR) || isValidIPv6CIDR(potentialCIDR) {
                        return potentialCIDR + commentSuffix
                    }
                }
                candidate = prefixCandidate
            }

            if candidate.hasPrefix("["),
               let closeBracket = candidate.firstIndex(of: "]") {
                let inner = String(candidate[candidate.index(after: candidate.startIndex)..<closeBracket])
                if isValidIPv6(inner) {
                    candidate = inner
                }
            } else if !candidate.contains("[") && candidate.filter({ $0 == ":" }).count == 1,
                      let colonIndex = candidate.lastIndex(of: ":") {
                candidate = String(candidate[..<colonIndex])
            }
            return candidate + commentSuffix
        }
        return cleaned.joined(separator: "\n")
    }

    static func validateContentProtectionDomains(_ text: String) -> (entries: [String], error: String?) {
        let lines = splitNormalizedLines(text)
        if lines.count > maxDomainLines {
            return ([], L10n.Clients.Validation.domainIpBlocklistSupportsUp(maxDomainLines, lines.count))
        }

        let forbiddenIPs: Set<String> = ["0.0.0.0", "255.255.255.255", "127.0.0.1"]
        var entries: [String] = []

        for (index, rawLine) in lines.enumerated() {
            let trimmed = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { continue }
            if trimmed.hasPrefix("#") {
                entries.append(trimmed)
                continue
            }

            let candidate = trimmed.components(separatedBy: " #")[0].trimmingCharacters(in: .whitespacesAndNewlines)
            if candidate.isEmpty { continue }

            let valid: Bool
            if isValidIPv4(candidate) {
                if forbiddenIPs.contains(candidate) {
                    return ([], L10n.Clients.Validation.lineContainsProtectedSpecialIp(index + 1, candidate))
                }
                valid = true
            } else if isValidIPv4CIDR(candidate) || isValidIPv6(candidate) || isValidIPv6CIDR(candidate) || isValidDomain(candidate) {
                valid = true
            } else {
                valid = false
            }

            guard valid else {
                return ([], L10n.Clients.Validation.invalidFormatLineOnlyDomains(index + 1, candidate))
            }
            entries.append(trimmed)
        }

        return (entries, nil)
    }

    static func validateParentalBlacklist(_ text: String) -> (entries: [String], error: String?) {
        let lines = splitNormalizedLines(text)
        if lines.count > maxDomainLines {
            return ([], L10n.Clients.Validation.blocklistSupportsUpLinesCurrently(maxDomainLines, lines.count))
        }

        var entries: [String] = []
        for (index, rawLine) in lines.enumerated() {
            let trimmed = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { continue }
            if trimmed.hasPrefix("#") {
                entries.append(trimmed)
                continue
            }

            let candidate = trimmed.components(separatedBy: " #")[0].trimmingCharacters(in: .whitespacesAndNewlines)
            if candidate.isEmpty { continue }

            if isValidIPv4(candidate) || isValidIPv4CIDR(candidate) || isValidIPv6(candidate) || isValidIPv6CIDR(candidate) {
                return ([], L10n.Clients.Validation.lineIpCidrNotAllowed(index + 1, candidate))
            }

            guard isValidDomain(candidate) || isValidParentalProtocolRule(candidate) else {
                return ([], L10n.Clients.Validation.invalidFormatLineEnterDomain(index + 1, candidate))
            }
            entries.append(trimmed)
        }

        return (entries, nil)
    }

    static func isValidScheduleTime(_ raw: String) -> Bool {
        let pattern = #"^([01]\d|2[0-3]):[0-5]\d$"#
        return raw.range(of: pattern, options: .regularExpression) != nil
    }

    static func validateParentalSchedules(
        schedulesEnabled: Bool,
        schedules: [ParentalScheduleEntry]
    ) -> String? {
        guard schedulesEnabled else { return nil }
        for entry in schedules {
            if !isValidScheduleTime(entry.begin) || !isValidScheduleTime(entry.end) {
                return L10n.Clients.Validation.invalidTimeRangeUse24(entry.weekTitle, entry.begin, entry.end)
            }
        }
        return nil
    }

    static func validateParentalGroupName(_ name: String) -> String? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return L10n.Clients.Validation.groupNameCannotBeEmpty
        }
        if trimmed.utf8.count > maxParentalGroupNameUTF8Bytes {
            return L10n.Clients.Validation.groupNameCannotExceedBytes(maxParentalGroupNameUTF8Bytes, trimmed.utf8.count)
        }
        return nil
    }
}

