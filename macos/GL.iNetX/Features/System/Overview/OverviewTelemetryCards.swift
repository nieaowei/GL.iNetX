import Charts
import SwiftUI

// MARK: - Formatting & Shared Primitives

enum OverviewFormatters {
    @MainActor
    private static let memoryByteFormatter: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .memory
        return formatter
    }()

    @MainActor
    private static let fileByteFormatter: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter
    }()

    @MainActor
    static func formatMemoryBytes(_ bytes: Int64) -> String {
        memoryByteFormatter.string(fromByteCount: max(0, bytes))
    }

    @MainActor
    static func formatFileBytes(_ bytes: Int64) -> String {
        fileByteFormatter.string(fromByteCount: max(0, bytes))
    }

    static func formatSpeed(bytesPerSec: Int64) -> String {
        let value = Double(max(0, bytesPerSec))
        if value < 1_024 {
            return "\(Int(value)) B/s"
        }
        let kb = value / 1_024.0
        if kb < 1_024 {
            return String(format: kb >= 100 ? "%.0f KB/s" : "%.1f KB/s", kb)
        }
        let mb = kb / 1_024.0
        if mb < 1_024 {
            return String(format: mb >= 100 ? "%.0f MB/s" : "%.1f MB/s", mb)
        }
        let gb = mb / 1_024.0
        return String(format: "%.2f GB/s", gb)
    }

    static func formatDiskMegabytes(_ mb: Double) -> String {
        let clamped = max(0, mb)
        if clamped >= 1_024 {
            return String(format: "%.1f GB", clamped / 1_024.0)
        }
        return String(format: "%.0f MB", clamped)
    }
}

struct OverviewDestinationLinkButton: View {
    let title: String
    let action: () -> Void

    init(_ title: String = L10n.Overview.details, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 2) {
                Text(title)
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.semibold))
            }
            .font(.caption2.weight(.medium))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.primary.opacity(0.05), in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

struct SegmentedRatioBar: View {
    struct Segment: Identifiable, Equatable {
        let id: String
        let ratio: Double
        let color: Color
    }

    let segments: [Segment]
    let height: CGFloat

    init(segments: [Segment], height: CGFloat = 6) {
        self.segments = segments
        self.height = height
    }

    var body: some View {
        let clamped = normalizedSegments
        Canvas { context, size in
            let rect = CGRect(origin: .zero, size: size)
            let capsulePath = Path(roundedRect: rect, cornerRadius: size.height / 2)
            context.clip(to: capsulePath)
            context.fill(capsulePath, with: .color(Color.primary.opacity(0.09)))

            var currentX: CGFloat = 0
            let gap: CGFloat = 1
            for (index, seg) in clamped.enumerated() where seg.ratio > 0 {
                let segWidth = max(2, size.width * seg.ratio)
                let segRect = CGRect(x: currentX, y: 0, width: segWidth, height: size.height)
                context.fill(Path(segRect), with: .color(seg.color))
                currentX += segWidth + (index + 1 < clamped.count ? gap : 0)
            }
        }
        .frame(height: height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilitySummary)
    }

    private var accessibilitySummary: String {
        let parts = normalizedSegments
            .filter { $0.ratio > 0 }
            .map { "\($0.id) \(Int(($0.ratio * 100).rounded()))%" }
        return parts.isEmpty ? "0%" : parts.joined(separator: "，")
    }

    private var normalizedSegments: [Segment] {
        var remaining = 1.0
        return segments.compactMap { seg in
            let r = min(remaining, max(0, seg.ratio))
            remaining = max(0, remaining - r)
            return r > 0 ? Segment(id: seg.id, ratio: r, color: seg.color) : nil
        }
    }
}

// MARK: - L1 Hero Status Bar

struct OverviewHeroStatusBar: View {
    let overview: SystemOverviewSnapshot
    let uplinkOnline: Bool
    let lastUpdated: Date?
    let toastManager: ToastManager
    let onNavigate: (SidebarDestination) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .center, spacing: 8) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(uplinkOnline ? Color.green : Color.orange)
                        .frame(width: 8, height: 8)
                        .overlay(
                            Circle()
                                .stroke((uplinkOnline ? Color.green : Color.orange).opacity(0.35), lineWidth: 2.5)
                        )

                    Text(overview.modelName)
                        .font(.title3.weight(.bold))
                }

                Button {
                    onNavigate(.upgrade)
                } label: {
                    StatusBadgeView(text: "v\(overview.firmwareVersion)", tone: .accent)
                }
                .buttonStyle(.plain)
                .help(L10n.Overview.checkFirmwareUpgrade)

                Button {
                    onNavigate(.networkMode)
                } label: {
                    StatusBadgeView(text: overview.systemModeTitle, tone: .neutral)
                }
                .buttonStyle(.plain)
                .help(L10n.Overview.viewNetworkMode)

                if overview.timeSyncStatus == false {
                    Button {
                        onNavigate(.timezone)
                    } label: {
                        StatusBadgeView(text: L10n.Overview.clockNotSynced, tone: .warning, systemImage: "clock.badge.exclamationmark")
                    }
                    .buttonStyle(.plain)
                }

                Spacer(minLength: 8)

                if let lastUpdated {
                    Text(L10n.Overview.updatedAt(lastUpdated.formatted(date: .omitted, time: .standard)))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }

            FlowLayout(spacing: 12, lineSpacing: 4) {
                Label(L10n.Overview.uptime(overview.formattedUptime), systemImage: "clock")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()

                if let lanIP = overview.lanIP, !lanIP.isEmpty {
                    HStack(spacing: 3) {
                        Label(L10n.verbatim("LAN \(lanIP)"), systemImage: "network")
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                        CopyIconButton(text: lanIP, help: L10n.Overview.copyLanIp, toastManager: toastManager)
                    }
                }

                Label(overview.hostname, systemImage: "server.rack")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Color(nsColor: .controlBackgroundColor),
            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Color.primary.opacity(0.07), lineWidth: 1)
        )
    }
}

// MARK: - L2 Internet & WAN Card

struct OverviewInternetWANCard: View {
    let summary: OverviewUplinkSummary
    let ddnsDomain: String?
    let onNavigate: (SidebarDestination) -> Void

    private var subtitleText: String {
        if let proto = summary.protocolText, !proto.isEmpty {
            return "\(summary.uplinkName) · \(proto)"
        }
        return summary.uplinkName
    }

    var body: some View {
        SectionCardView(
            title: L10n.Overview.internetWanUplink,
            systemImage: "globe",
            subtitle: subtitleText,
            compact: true
        ) {
            HStack(spacing: 6) {
                StatusBadgeView(
                    text: summary.statusText,
                    tone: summary.isOnline ? .positive : .warning
                )
                OverviewDestinationLinkButton {
                    onNavigate(.internetAccess)
                }
            }
        } content: {
            VStack(alignment: .leading, spacing: 4) {
                KeyValueRow(
                    label: L10n.Common.ipv4Address,
                    value: summary.ipv4Address ?? "--",
                    monospaced: true,
                    copyable: summary.ipv4Address != nil,
                    compact: true
                )
                if let ipv6 = summary.ipv6Address {
                    KeyValueRow(
                        label: L10n.Common.ipv6Address,
                        value: ipv6,
                        monospaced: true,
                        copyable: true,
                        compact: true
                    )
                }
                KeyValueRow(
                    label: L10n.Common.defaultGateway,
                    value: summary.gateway ?? "--",
                    monospaced: true,
                    copyable: summary.gateway != nil,
                    compact: true
                )
                KeyValueRow(
                    label: L10n.Common.dnsServer,
                    value: summary.dnsServers.isEmpty ? "--" : summary.dnsServers.prefix(2).joined(separator: ", "),
                    monospaced: true,
                    copyable: !summary.dnsServers.isEmpty,
                    compact: true
                )
                if let ddnsDomain, !ddnsDomain.isEmpty {
                    KeyValueRow(
                        label: L10n.Common.ddnsDomain,
                        value: ddnsDomain,
                        monospaced: true,
                        copyable: true,
                        compact: true
                    )
                }
            }
        }
    }
}

// MARK: - L2 Real-Time Throughput & Top Clients Card

struct OverviewThroughputCard: View {
    let rxBytesPerSec: Int64
    let txBytesPerSec: Int64
    let history: [OverviewTelemetrySample]
    let topClients: [ClientInfo]
    let netnatEnabled: Bool
    let canOpenFlowStats: Bool
    let onNavigate: (SidebarDestination) -> Void

    var body: some View {
        SectionCardView(
            title: L10n.Overview.realTimeThroughputActiveDevices,
            systemImage: "arrow.up.arrow.down.circle",
            compact: true
        ) {
            OverviewDestinationLinkButton(canOpenFlowStats ? L10n.Common.trafficStatistics : L10n.Common.clients) {
                onNavigate(canOpenFlowStats ? .flowStatistics : .clients)
            }
        } content: {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 16) {
                    HStack(spacing: 5) {
                        Label(L10n.Common.downlink, systemImage: "arrow.down")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text(OverviewFormatters.formatSpeed(bytesPerSec: rxBytesPerSec))
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(.blue)
                            .monospacedDigit()
                    }

                    HStack(spacing: 5) {
                        Label(L10n.Common.uplink, systemImage: "arrow.up")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text(OverviewFormatters.formatSpeed(bytesPerSec: txBytesPerSec))
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(.green)
                            .monospacedDigit()
                    }

                    Spacer()
                }

                OverviewThroughputChartView(history: history)
                    .equatable()

                if !topClients.isEmpty {
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(topClients) { client in
                            HStack(spacing: 6) {
                                Image(systemName: client.resolvedDeviceClass.systemImage)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .frame(width: 12)

                                Text(client.displayName)
                                    .font(.caption.weight(.medium))
                                    .lineLimit(1)

                                Spacer(minLength: 6)

                                Text(L10n.verbatim("↓ \(OverviewFormatters.formatSpeed(bytesPerSec: client.effectiveRxBytesPerSec))"))
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.secondary)
                                Text(L10n.verbatim("↑ \(OverviewFormatters.formatSpeed(bytesPerSec: client.effectiveTxBytesPerSec))"))
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.tertiary)
                            }
                        }
                    }
                }

                if netnatEnabled {
                    HStack(spacing: 4) {
                        Image(systemName: "bolt.horizontal")
                            .font(.caption2)
                        Text(L10n.Overview.netnatHardwareAccelerationEnabledSome)
                            .font(.caption2)
                            .lineLimit(1)
                    }
                    .foregroundStyle(.secondary)
                }
            }
        }
    }

    // Chart extracted as an Equatable subview below so unrelated card updates skip re-diffing chart marks.
}

private struct OverviewThroughputChartView: View, Equatable {
    let history: [OverviewTelemetrySample]

    var body: some View {
        if history.count >= 2 {
            let maxPeak = history.reduce(Int64(1_024)) { partial, sample in
                max(partial, sample.rxBytesPerSec, sample.txBytesPerSec)
            }
            let yMax = Double(maxPeak) * 1.18

            Chart {
                ForEach(history) { sample in
                    AreaMark(
                        x: .value(L10n.Common.time, sample.timestamp),
                        y: .value(L10n.Common.downlink, Double(sample.rxBytesPerSec)),
                        series: .value(L10n.Common.direction, L10n.Common.downlink)
                    )
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.blue.opacity(0.24), .blue.opacity(0.02)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .interpolationMethod(.catmullRom)

                    LineMark(
                        x: .value(L10n.Common.time, sample.timestamp),
                        y: .value(L10n.Common.downlink, Double(sample.rxBytesPerSec)),
                        series: .value(L10n.Common.direction, L10n.Common.downlink)
                    )
                    .foregroundStyle(.blue)
                    .lineStyle(StrokeStyle(lineWidth: 1.6))
                    .interpolationMethod(.catmullRom)

                    LineMark(
                        x: .value(L10n.Common.time, sample.timestamp),
                        y: .value(L10n.Common.uplink, Double(sample.txBytesPerSec)),
                        series: .value(L10n.Common.direction, L10n.Common.uplink)
                    )
                    .foregroundStyle(.green)
                    .lineStyle(StrokeStyle(lineWidth: 1.4))
                    .interpolationMethod(.catmullRom)
                }
            }
            .chartYScale(domain: 0...yMax)
            .chartXAxis(.hidden)
            .chartYAxis {
                AxisMarks(position: .trailing, values: .automatic(desiredCount: 2)) { value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [2, 3]))
                        .foregroundStyle(Color.primary.opacity(0.08))
                    if let raw = value.as(Double.self) {
                        AxisValueLabel {
                            Text(OverviewFormatters.formatSpeed(bytesPerSec: Int64(raw)))
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                    }
                }
            }
            .frame(height: 50)
            .animation(nil, value: history)
        } else {
            HStack(spacing: 6) {
                ProgressView()
                    .controlSize(.mini)
                Text(L10n.Common.samplingRealTimeThroughputGraph)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            .frame(maxWidth: .infinity, minHeight: 40, alignment: .center)
            .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
    }
}

// MARK: - L3 Resource Cards (CPU / Memory / Storage)

struct OverviewCPUCard: View {
    let overview: SystemOverviewSnapshot
    let history: [OverviewTelemetrySample]
    let supportsFan: Bool
    let fanStatus: FanStatusResponse?
    let canOpenHardwareSettings: Bool
    let onNavigate: (SidebarDestination) -> Void

    var body: some View {
        let load1 = overview.loadAverage.first
        let cores = max(1, overview.cpuCoreCount ?? 1)
        let normalizedLoad = load1.map { min(1.0, max(0.0, $0 / Double(cores))) } ?? 0

        SectionCardView(title: L10n.Overview.cpuLoadTemperature, systemImage: "cpu", compact: true) {
            HStack(spacing: 6) {
                if supportsFan {
                    let fanRunning = fanStatus?.status == true
                    let badge = StatusBadgeView(
                        text: "\(fanStatus?.speed ?? 0) RPM",
                        tone: fanRunning ? .positive : .neutral,
                        systemImage: "fanblades"
                    )
                    .monospacedDigit()
                    if canOpenHardwareSettings {
                        Button {
                            onNavigate(.switchButton)
                        } label: {
                            badge
                        }
                        .buttonStyle(.plain)
                        .help(fanRunning ? L10n.Overview.coolingFanRunningClickOpen : L10n.Overview.coolingFanStoppedClickOpen)
                    } else {
                        badge
                    }
                }
                if let coresCount = overview.cpuCoreCount {
                    StatusBadgeView(text: L10n.Overview.cores(coresCount), tone: .neutral)
                }
            }
        } content: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(load1.map { String(format: "%.2f", $0) } ?? "--")
                        .font(.headline.weight(.semibold))
                        .monospacedDigit()
                    Text(L10n.verbatim("1m"))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Spacer()
                    if let temp = overview.cpuTemperature {
                        Text(String(format: "%.1f °C", temp))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(temperatureColor(temp))
                            .monospacedDigit()
                    }
                }

                ProgressView(value: normalizedLoad)
                    .tint(normalizedLoad > 0.85 ? .red : .accentColor)

                if !overview.loadAverage.isEmpty {
                    let loadsText = overview.loadAverage.prefix(3).map { String(format: "%.2f", $0) }.joined(separator: " / ")
                    Text(L10n.verbatim("1m/5m/15m: \(loadsText)"))
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                }

                if history.count >= 2 {
                    OverviewCPUChartView(history: history, cores: cores)
                        .equatable()
                }
            }
        }
    }

    private func temperatureColor(_ temp: Double) -> Color {
        if temp >= 78 { return .red }
        if temp >= 65 { return .orange }
        return .secondary
    }
}

private struct OverviewCPUChartView: View, Equatable {
    let history: [OverviewTelemetrySample]
    let cores: Int

    var body: some View {
        let peak = history.reduce(Double(cores)) { max($0, $1.cpuLoad1m) }
        Chart(history) { sample in
            AreaMark(
                x: .value(L10n.Common.time, sample.timestamp),
                y: .value(L10n.Overview.load, sample.cpuLoad1m)
            )
            .foregroundStyle(
                LinearGradient(
                    colors: [Color.accentColor.opacity(0.20), Color.accentColor.opacity(0.01)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .interpolationMethod(.catmullRom)

            LineMark(
                x: .value(L10n.Common.time, sample.timestamp),
                y: .value(L10n.Overview.load, sample.cpuLoad1m)
            )
            .foregroundStyle(Color.accentColor)
            .lineStyle(StrokeStyle(lineWidth: 1.4))
            .interpolationMethod(.catmullRom)
        }
        .chartYScale(domain: 0...max(1.0, peak * 1.15))
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .frame(height: 24)
        .animation(nil, value: history)
    }
}

struct OverviewMemoryCard: View {
    let overview: SystemOverviewSnapshot

    var body: some View {
        SectionCardView(title: L10n.Common.memoryUsage, systemImage: "memorychip", compact: true) {
            if let used = overview.memoryUsedBytes,
               let total = overview.memoryTotalBytes
            {
                Text(L10n.verbatim("\(OverviewFormatters.formatMemoryBytes(used)) / \(OverviewFormatters.formatMemoryBytes(total))"))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        } content: {
            VStack(alignment: .leading, spacing: 6) {
                if let ratio = overview.memoryUsedRatio {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(String(format: "%.1f%%", ratio * 100))
                            .font(.headline.weight(.semibold))
                            .monospacedDigit()
                        Text(L10n.Overview.inUse)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Spacer()
                    }

                    SegmentedRatioBar(segments: [
                        SegmentedRatioBar.Segment(
                            id: "active",
                            ratio: overview.memoryActiveRatio ?? ratio,
                            color: ratio > 0.85 ? .orange : .accentColor
                        ),
                        SegmentedRatioBar.Segment(
                            id: "cache",
                            ratio: overview.memoryCacheRatio ?? 0,
                            color: .blue.opacity(0.45)
                        )
                    ])

                    FlowLayout(spacing: 8, lineSpacing: 3) {
                        if let active = overview.memoryActiveBytes {
                            legendDot(color: ratio > 0.85 ? .orange : .accentColor, text: L10n.Overview.active(OverviewFormatters.formatMemoryBytes(active)))
                        }
                        if let cache = overview.memoryBuffCacheBytes {
                            legendDot(color: .blue.opacity(0.45), text: L10n.Overview.cache(OverviewFormatters.formatMemoryBytes(cache)))
                        }
                        if let free = overview.memoryFreeBytes {
                            legendDot(color: .primary.opacity(0.18), text: L10n.Overview.available(OverviewFormatters.formatMemoryBytes(free)))
                        }
                    }
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                } else {
                    Text(L10n.Overview.currentFirmwareDidNotReturn)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func legendDot(color: Color, text: String) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)
            Text(text)
        }
    }
}

struct OverviewStorageCard: View {
    let overview: SystemOverviewSnapshot
    let disks: [NASDiskItem]
    let supportsUSB: Bool
    let usbProtocol: String?
    let canOpenHardwareSettings: Bool
    let canOpenNAS: Bool
    let onNavigate: (SidebarDestination) -> Void

    private var isUSB3Protocol: Bool {
        usbProtocol?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased().hasPrefix("usb3") == true
    }

    private var formattedUSBProtocol: String? {
        guard let raw = usbProtocol?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty
        else { return nil }
        switch raw.lowercased() {
        case "usb3.0": return "USB 3.0"
        case "usb2.0": return "USB 2.0"
        default: return raw.uppercased()
        }
    }

    var body: some View {
        SectionCardView(title: L10n.Overview.flashExternalStorage, systemImage: "internaldrive", compact: true) {
            if supportsUSB, let usbLabel = formattedUSBProtocol {
                let badge = StatusBadgeView(
                    text: usbLabel,
                    tone: isUSB3Protocol ? .blue : .neutral,
                    systemImage: "cable.connector"
                )
                .monospacedDigit()
                if canOpenHardwareSettings {
                    Button {
                        onNavigate(.switchButton)
                    } label: {
                        badge
                    }
                    .buttonStyle(.plain)
                    .help(L10n.Overview.usbProtocolModeClickOpen)
                } else {
                    badge
                }
            }
        } content: {
            VStack(alignment: .leading, spacing: 6) {
                if let usedRatio = overview.flashUsedRatio {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(String(format: "%.1f%%", usedRatio * 100))
                            .font(.headline.weight(.semibold))
                            .monospacedDigit()
                        Text(L10n.Overview.flashUsed)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Spacer()
                    }

                    SegmentedRatioBar(segments: [
                        SegmentedRatioBar.Segment(
                            id: "sys",
                            ratio: overview.flashSystemRatio ?? usedRatio,
                            color: .indigo
                        ),
                        SegmentedRatioBar.Segment(
                            id: "app",
                            ratio: overview.flashAppRatio ?? 0,
                            color: .teal
                        )
                    ])

                    FlowLayout(spacing: 8, lineSpacing: 3) {
                        if let sys = overview.flashSystemBytes {
                            legendDot(color: .indigo, text: L10n.Overview.system(OverviewFormatters.formatFileBytes(sys)))
                        }
                        if let app = overview.flashAppBytes {
                            legendDot(color: .teal, text: L10n.Overview.apps(OverviewFormatters.formatFileBytes(app)))
                        }
                        if let free = overview.flashFreeBytes {
                            legendDot(color: .primary.opacity(0.18), text: L10n.Overview.available(OverviewFormatters.formatFileBytes(free)))
                        }
                    }
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                } else {
                    Text(L10n.Overview.noFlashStorageDataAvailable)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                let partitions = disks.flatMap(\.part)
                if !partitions.isEmpty {
                    Divider()
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(L10n.Overview.externalStorage(partitions.count))
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(.secondary)
                            Spacer()
                            if canOpenNAS {
                                Button(L10n.Overview.manage) {
                                    onNavigate(.networkStorage)
                                }
                                .buttonStyle(.plain)
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(Color.accentColor)
                            }
                        }

                        ForEach(partitions.prefix(2)) { part in
                            let total = max(0, part.totalLenMB)
                            let used = max(0, total - max(0, part.freeSizeMB))
                            let ratio = total > 0 ? min(1.0, used / total) : 0
                            VStack(alignment: .leading, spacing: 2) {
                                HStack {
                                    Text(part.label.isEmpty ? part.devName : part.label)
                                        .font(.caption2.weight(.medium))
                                        .lineLimit(1)
                                    Spacer()
                                    Text(L10n.Overview.used(OverviewFormatters.formatDiskMegabytes(used), OverviewFormatters.formatDiskMegabytes(total)))
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                                ProgressView(value: ratio)
                                    .tint(ratio > 0.9 ? .orange : .teal)
                            }
                        }
                    }
                }
            }
        }
    }

    private func legendDot(color: Color, text: String) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)
            Text(text)
        }
    }
}
