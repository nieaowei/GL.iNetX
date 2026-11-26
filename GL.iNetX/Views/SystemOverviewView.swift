import SwiftUI

struct SystemOverviewView: View {
    @Bindable var viewModel: RouterAppViewModel

    private let columns = [
        GridItem(.adaptive(minimum: 300, maximum: 480), spacing: 16)
    ]

    var body: some View {
        Group {
            if let overview = viewModel.overview {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        headerBar(overview: overview)

                        LazyVGrid(columns: columns, alignment: .leading, spacing: 16) {
                            deviceInfoCard(overview: overview)
                            uptimeCard(overview: overview)
                            cpuCard(overview: overview)
                            memoryCard(overview: overview)
                        }
                    }
                    .padding(24)
                }
            } else {
                emptyStateView
            }
        }
        .navigationTitle("系统概览")
        .toolbar {
            if viewModel.connectionState.isConnected {
                ToolbarItemGroup(placement: .primaryAction) {
                    Toggle(isOn: $viewModel.isAutoRefreshEnabled) {
                        Label("自动刷新", systemImage: "clock.arrow.circlepath")
                    }
                    .toggleStyle(.switch)

                    Button {
                        Task {
                            await viewModel.refreshOverview()
                        }
                    } label: {
                        Label("刷新", systemImage: "arrow.clockwise")
                    }
                    .disabled(viewModel.isRefreshing)
                }
            }
        }
        .task(id: autoRefreshKey) {
            guard viewModel.connectionState.isConnected, viewModel.isAutoRefreshEnabled else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(5))
                if Task.isCancelled { break }
                await viewModel.refreshOverview()
            }
        }
    }

    private var autoRefreshKey: String {
        "\(viewModel.connectionState.isConnected)-\(viewModel.isAutoRefreshEnabled)"
    }

    @ViewBuilder
    private var emptyStateView: some View {
        switch viewModel.connectionState {
        case .connecting:
            VStack(spacing: 12) {
                ProgressView()
                Text("正在连接路由器 \(viewModel.host)...")
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .error(let message):
            ContentUnavailableView {
                Label("无法获取系统概览", systemImage: "wifi.exclamationmark")
            } description: {
                Text(message)
            } actions: {
                Button("前往连接设置") {
                    viewModel.selectedTab = .settings
                }
                .buttonStyle(.borderedProminent)

                if viewModel.hasSavedCredentials {
                    Button("重试连接") {
                        Task {
                            await viewModel.connectAndSave(persistToKeychain: false)
                        }
                    }
                    .buttonStyle(.bordered)
                }
            }
        default:
            ContentUnavailableView {
                Label("尚未连接路由器", systemImage: "wifi.router")
            } description: {
                Text("请在“连接设置”中输入 GL-MT3600BE 路由器 IP 与管理员密码。")
            } actions: {
                Button("前往连接设置") {
                    viewModel.selectedTab = .settings
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }

    private func headerBar(overview: SystemOverviewSnapshot) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(overview.modelName)
                        .font(.title.weight(.bold))
                    Text("v\(overview.firmwareVersion)")
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.accentColor.opacity(0.14), in: Capsule())
                        .foregroundStyle(Color.accentColor)
                }
                if let lastUpdated = viewModel.lastUpdated {
                    Text("主机 \(overview.hostname) · 更新于 \(lastUpdated.formatted(date: .omitted, time: .standard))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if viewModel.isRefreshing {
                ProgressView()
                    .controlSize(.small)
            }
        }
    }

    private func deviceInfoCard(overview: SystemOverviewSnapshot) -> some View {
        OverviewCard(title: "设备信息", systemImage: "info.circle") {
            VStack(spacing: 8) {
                InfoRow(label: "路由器型号", value: overview.modelName)
                InfoRow(label: "主机名", value: overview.hostname)
                InfoRow(label: "固件版本", value: overview.firmwareVersion)
                if let arch = overview.architecture {
                    InfoRow(label: "硬件架构", value: arch)
                }
                if let openwrt = overview.openwrtVersion {
                    InfoRow(label: "OpenWrt", value: openwrt)
                }
                if let kernel = overview.kernelVersion {
                    InfoRow(label: "内核版本", value: kernel)
                }
                if let mac = overview.macAddress {
                    InfoRow(label: "MAC 地址", value: mac)
                }
                if let sn = overview.serialNumber {
                    InfoRow(label: "序列号", value: sn)
                }
            }
        }
    }

    private func uptimeCard(overview: SystemOverviewSnapshot) -> some View {
        OverviewCard(title: "运行时间", systemImage: "clock") {
            VStack(alignment: .leading, spacing: 12) {
                Text(overview.formattedUptime)
                    .font(.title2.weight(.semibold))
                    .monospacedDigit()

                Text("累计运行 \(overview.uptimeSeconds) 秒")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if let date = overview.firmwareDate {
                    Divider()
                    InfoRow(label: "固件编译日期", value: date)
                }
                if let ddns = overview.ddnsDomain, !ddns.isEmpty {
                    InfoRow(label: "设备 ID (DDNS)", value: ddns)
                }
            }
        }
    }

    private func cpuCard(overview: SystemOverviewSnapshot) -> some View {
        OverviewCard(title: "CPU 负载", systemImage: "cpu") {
            VStack(alignment: .leading, spacing: 12) {
                let load1 = overview.loadAverage.first
                let cores = max(1, overview.cpuCoreCount ?? 1)
                let normalizedLoad = load1.map { min(1.0, max(0.0, $0 / Double(cores))) } ?? 0

                HStack(alignment: .firstTextBaseline) {
                    Text(load1.map { String(format: "%.2f", $0) } ?? "--")
                        .font(.title2.weight(.semibold))
                        .monospacedDigit()
                    Text("1 分钟平均负载")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    if let coresCount = overview.cpuCoreCount {
                        Text("\(coresCount) 核")
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Color.secondary.opacity(0.12), in: Capsule())
                    }
                }

                ProgressView(value: normalizedLoad)
                    .tint(normalizedLoad > 0.85 ? .red : .accentColor)

                if !overview.loadAverage.isEmpty {
                    let loadsText = overview.loadAverage.prefix(3).map { String(format: "%.2f", $0) }.joined(separator: " / ")
                    InfoRow(label: "1m / 5m / 15m", value: loadsText)
                }

                if let temp = overview.cpuTemperature {
                    InfoRow(label: "CPU 温度", value: String(format: "%.1f °C", temp))
                }
            }
        }
    }

    private func memoryCard(overview: SystemOverviewSnapshot) -> some View {
        OverviewCard(title: "内存占用", systemImage: "memorychip") {
            VStack(alignment: .leading, spacing: 12) {
                if let used = overview.memoryUsedBytes,
                   let total = overview.memoryTotalBytes,
                   let ratio = overview.memoryUsedRatio
                {
                    HStack(alignment: .firstTextBaseline) {
                        Text(String(format: "%.1f%%", ratio * 100))
                            .font(.title2.weight(.semibold))
                            .monospacedDigit()
                        Spacer()
                        Text("\(formatBytes(used)) / \(formatBytes(total))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }

                    ProgressView(value: ratio)
                        .tint(ratio > 0.85 ? .orange : .accentColor)

                    if let free = overview.memoryFreeBytes {
                        InfoRow(label: "可用内存", value: formatBytes(free))
                    }
                    if let cache = overview.memoryBuffCacheBytes {
                        InfoRow(label: "缓存 (Buffers/Cache)", value: formatBytes(cache))
                    }
                } else {
                    Text("当前固件未返回内存统计信息。")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func formatBytes(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .memory)
    }
}

private struct OverviewCard<Content: View>: View {
    let title: String
    let systemImage: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: systemImage)
                .font(.headline)
            Divider()
            content()
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 170, alignment: .topLeading)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }
}

private struct InfoRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .font(.callout)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.callout.weight(.medium))
                .textSelection(.enabled)
                .multilineTextAlignment(.trailing)
        }
    }
}
