import SwiftUI

// MARK: - L3.5 Physical Ethernet Ports Panel

struct OverviewEthernetPortsCard: View {
    let ports: [NetworkEthernetPortMerged]
    let onNavigate: (SidebarDestination) -> Void

    private let portColumns = [
        GridItem(.adaptive(minimum: 118, maximum: 190), spacing: 8, alignment: .topLeading)
    ]

    var body: some View {
        SectionCardView(title: "物理网口面板", systemImage: "cable.connector", compact: true) {
            HStack(spacing: 6) {
                let activeCount = ports.filter(\.isLinkUp).count
                StatusBadgeView(
                    text: "\(activeCount) / \(ports.count) 已连接",
                    tone: activeCount > 0 ? .positive : .neutral
                )
                OverviewDestinationLinkButton("物理网口") {
                    onNavigate(.ethernetPorts)
                }
            }
        } content: {
            LazyVGrid(columns: portColumns, alignment: .leading, spacing: 8) {
                ForEach(ports) { port in
                    portTile(port)
                }
            }
        }
    }

    private func portTile(_ port: NetworkEthernetPortMerged) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                Circle()
                    .fill(port.isLinkUp ? Color.green : Color.secondary.opacity(0.35))
                    .frame(width: 6, height: 6)

                Text(port.displaySilk)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)

                Spacer(minLength: 2)

                Text(port.isWANMode ? "WAN" : "LAN")
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(
                        (port.isWANMode ? Color.accentColor : Color.secondary).opacity(0.14),
                        in: Capsule()
                    )
                    .foregroundStyle(port.isWANMode ? Color.accentColor : Color.secondary)
            }

            HStack(spacing: 5) {
                Image(systemName: port.isLinkUp ? "cable.connector" : "cable.connector.slash")
                    .font(.caption2)
                    .foregroundStyle(port.isLinkUp ? (port.isWANMode ? Color.accentColor : Color.green) : Color.secondary)

                Text(port.isLinkUp ? formattedPortSpeed(port) : port.linkStatusText)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(port.isLinkUp ? .primary : .secondary)
                    .monospacedDigit()
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Color.primary.opacity(port.isLinkUp ? 0.04 : 0.02),
            in: RoundedRectangle(cornerRadius: 7, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(
                    port.isLinkUp ? Color.green.opacity(0.28) : Color.primary.opacity(0.06),
                    lineWidth: 1
                )
        )
    }

    private func formattedPortSpeed(_ port: NetworkEthernetPortMerged) -> String {
        guard let spd = port.speed, spd > 0 else {
            return port.negotiatedRateText
        }
        if spd >= 1_000 {
            let gbps = Double(spd) / 1_000.0
            let formatted = gbps.truncatingRemainder(dividingBy: 1) == 0
                ? String(format: "%.0f Gbps", gbps)
                : String(format: "%.1f Gbps", gbps)
            return formatted
        }
        return "\(spd) Mbps"
    }
}

// MARK: - L4 Online Clients Distribution Card

struct OverviewClientsCard: View {
    let onlineCount: Int
    let offlineCount: Int
    let buckets: [OverviewClientBucket]
    let onNavigate: (SidebarDestination) -> Void

    private let bucketColumns = [
        GridItem(.flexible(), spacing: 8, alignment: .topLeading),
        GridItem(.flexible(), spacing: 8, alignment: .topLeading)
    ]

    var body: some View {
        SectionCardView(title: "客户端概览", systemImage: "laptopcomputer.and.iphone", compact: true) {
            OverviewDestinationLinkButton {
                onNavigate(.clients)
            }
        } content: {
            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(onlineCount)")
                        .font(.title3.weight(.bold))
                        .monospacedDigit()
                    Text("台在线")
                        .font(.caption2)
                        .foregroundStyle(.secondary)

                    Spacer()

                    if offlineCount > 0 {
                        Text("离线 \(offlineCount) 台")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                }

                if onlineCount > 0 && !buckets.isEmpty {
                    let total = Double(max(1, onlineCount))
                    SegmentedRatioBar(
                        segments: buckets.map { bucket in
                            SegmentedRatioBar.Segment(
                                id: bucket.id,
                                ratio: Double(bucket.count) / total,
                                color: color(for: bucket.tone)
                            )
                        }
                    )

                    LazyVGrid(columns: bucketColumns, alignment: .leading, spacing: 4) {
                        ForEach(buckets) { bucket in
                            HStack(spacing: 5) {
                                Circle()
                                    .fill(color(for: bucket.tone))
                                    .frame(width: 6, height: 6)
                                Text(localizedDisplayString(bucket.label))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                Spacer(minLength: 2)
                                Text("\(bucket.count)")
                                    .font(.caption2.weight(.semibold))
                                    .monospacedDigit()
                            }
                        }
                    }
                } else {
                    EmptyInlineStateView(
                        title: "暂无在线客户端",
                        systemImage: "laptopcomputer.and.iphone"
                    )
                }
            }
        }
    }

    private func color(for tone: OverviewClientBucket.Tone) -> Color {
        switch tone {
        case .wired: return .blue
        case .wifi5G: return .teal
        case .wifi2G: return .indigo
        case .mlo: return .purple
        case .guestOrIoT: return .orange
        }
    }
}

// MARK: - L4 Wi-Fi Status Card

struct OverviewWifiCard: View {
    let bands: [OverviewWifiBandSummary]
    let toastManager: ToastManager
    let onNavigate: (SidebarDestination) -> Void

    var body: some View {
        SectionCardView(title: "无线网络 (Wi-Fi)", systemImage: "wifi", compact: true) {
            OverviewDestinationLinkButton {
                onNavigate(.wireless)
            }
        } content: {
            if bands.isEmpty {
                EmptyInlineStateView(
                    title: "暂无无线配置",
                    systemImage: "wifi.slash"
                )
            } else {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(bands) { band in
                        HStack(spacing: 6) {
                            Circle()
                                .fill(band.enabled ? Color.green : Color.secondary.opacity(0.35))
                                .frame(width: 6, height: 6)

                            VStack(alignment: .leading, spacing: 1) {
                                HStack(spacing: 4) {
                                    Text(localizedDisplayString(band.title))
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(band.enabled ? .primary : .secondary)

                                    Text(band.ssid)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)

                                    if band.enabled && !band.ssid.isEmpty {
                                        CopyIconButton(
                                            text: band.ssid,
                                            help: "复制 SSID",
                                            toastManager: toastManager
                                        )
                                    }
                                }

                                HStack(spacing: 4) {
                                    Text(band.channelText)
                                    if let htmode = band.htmodeText {
                                        Text("· \(htmode)")
                                    }
                                    if !band.enabled {
                                        Text("· \(band.stateText)")
                                    }
                                }
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                                .lineLimit(1)
                            }

                            Spacer(minLength: 4)

                            if band.enabled {
                                Text("\(band.clientCount) 台")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
                            } else {
                                Text("关")
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                            }
                        }
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(
                            Color.primary.opacity(band.enabled ? 0.03 : 0.015),
                            in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                        )
                    }
                }
            }
        }
    }
}

// MARK: - L4 VPN & Core Services Matrix Card

struct OverviewServicesMatrixCard: View {
    let tiles: [OverviewServiceTile]
    let onNavigate: (SidebarDestination) -> Void

    private let tileColumns = [
        GridItem(.adaptive(minimum: 112), spacing: 6, alignment: .topLeading)
    ]

    var body: some View {
        SectionCardView(title: "VPN 与核心服务", systemImage: "square.grid.2x2", compact: true) {
            let activeCount = tiles.filter(\.isActive).count
            StatusBadgeView(
                text: "\(activeCount) 项运行中",
                tone: activeCount > 0 ? .positive : .neutral
            )
        } content: {
            if tiles.isEmpty {
                EmptyInlineStateView(
                    title: "暂无可用服务状态",
                    systemImage: "square.grid.2x2"
                )
            } else {
                LazyVGrid(columns: tileColumns, alignment: .leading, spacing: 6) {
                    ForEach(tiles) { tile in
                        Button {
                            onNavigate(tile.destination)
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: tile.systemImage)
                                    .font(.caption2)
                                    .foregroundStyle(tileColor(for: tile))
                                    .frame(width: 12)

                                VStack(alignment: .leading, spacing: 1) {
                                    Text(localizedDisplayString(tile.title))
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    Text(tile.statusText)
                                        .font(.caption2)
                                        .foregroundStyle(tile.isActive ? tileColor(for: tile) : .secondary)
                                        .lineLimit(1)
                                }

                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 7)
                            .padding(.vertical, 5)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                tile.isActive ? tileColor(for: tile).opacity(0.09) : Color.primary.opacity(0.03),
                                in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .stroke(
                                        tile.isActive ? tileColor(for: tile).opacity(0.25) : Color.primary.opacity(0.06),
                                        lineWidth: 1
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func tileColor(for tile: OverviewServiceTile) -> Color {
        if tile.isActive { return .green }
        if tile.isWarning { return .orange }
        return .secondary
    }
}
