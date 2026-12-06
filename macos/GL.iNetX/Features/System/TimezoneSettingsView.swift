import SwiftUI

struct TimezoneSettingsView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: SystemAdminViewModel

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingTimezone && !viewModel.hasLoadedTimezone,
            errorMessage: viewModel.hasLoadedTimezone ? nil : viewModel.timezoneErrorMessage,
            loadingMessage: "正在加载路由器时区设置...",
            retryAction: { await viewModel.loadTimezone() }
        ) {
            PageScrollContainer(maxWidth: .compact, spacing: 18) {
                currentStatusCard
                TimezoneSelectionCardView(viewModel: viewModel)
            }
        }
        .navigationTitle("时区设置")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                ToolbarRefreshControls(isRefreshing: viewModel.isLoadingTimezone) {
                    await viewModel.loadTimezone()
                }
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            await viewModel.loadTimezone()
        }
    }

    private var reloadTrigger: SystemAdminReloadTrigger {
        SystemAdminReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo,
            hasUSBPowerPlugin: appViewModel.hasUSBPowerPlugin
        )
    }

    private var currentStatusCard: some View {
        SectionCardView(
            title: "当前路由器时间与时区",
            systemImage: "clock.badge.checkmark"
        ) {
            VStack(alignment: .leading, spacing: 10) {
                if let cfg = viewModel.timezoneConfig {
                    KeyValueRow(label: "当前时区名称", value: cfg.zonename, monospaced: true)
                    KeyValueRow(label: "POSIX 规则", value: cfg.timezone, monospaced: true)
                    if let offset = cfg.tzoffset, !offset.isEmpty {
                        KeyValueRow(label: "UTC 偏移", value: offset, monospaced: true)
                    }
                    if let timestamp = cfg.timestamp {
                        let formatted = Date(timeIntervalSince1970: TimeInterval(timestamp))
                            .formatted(date: .abbreviated, time: .standard)
                        KeyValueRow(label: "路由器当前时间", value: formatted, monospaced: true)
                    }
                    if let autoTZ = cfg.autotimezoneEnabled {
                        KeyValueRow(label: "自动时区检测", value: autoTZ ? "已开启" : "未开启")
                    }
                } else {
                    Text("尚未获取路由器时区信息。")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

private struct TimezoneSelectionCardView: View {
    @Bindable var viewModel: SystemAdminViewModel
    @State private var searchQuery: String = ""
    @State private var activeSaveAction: String? = nil

    private func computePickerTimezones() -> [TimezoneListItem] {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let filtered: [TimezoneListItem]
        if query.isEmpty {
            filtered = viewModel.timezoneList
        } else {
            filtered = viewModel.timezoneList.filter { item in
                item.zonename.localizedCaseInsensitiveContains(query)
                    || item.timezone.localizedCaseInsensitiveContains(query)
                    || (item.links?.contains(where: { $0.localizedCaseInsensitiveContains(query) }) ?? false)
            }
        }
        guard !filtered.isEmpty else { return [] }
        let currentZone = viewModel.selectedZonenameDraft
        guard !currentZone.isEmpty else { return filtered }
        if filtered.contains(where: { $0.zonename == currentZone }) {
            return filtered
        }
        if let currentItem = viewModel.timezoneList.first(where: { $0.matches(zonename: currentZone) }) {
            if filtered.contains(where: { $0.zonename == currentItem.zonename }) {
                return filtered
            }
            return [currentItem] + filtered
        }
        let fallbackTZ = viewModel.selectedTimezoneDraft.isEmpty ? "UTC" : viewModel.selectedTimezoneDraft
        return [TimezoneListItem(timezone: fallbackTZ, zonename: currentZone)] + filtered
    }

    var body: some View {
        let items = viewModel.timezoneList.isEmpty ? [] : computePickerTimezones()

        SectionCardView(
            title: "时区配置",
            systemImage: "globe",
            subtitle: "选择目标时区，或一键同步当前 Mac 的系统时间与时区"
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField("筛选时区（如 Asia/Shanghai、America/New_York）", text: $searchQuery)
                        .textFieldStyle(.plain)
                    if !searchQuery.isEmpty {
                        Button {
                            searchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("清除搜索")
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))

                if viewModel.timezoneList.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("时区名称 (zonename)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        TextField("例如 Asia/Shanghai", text: $viewModel.selectedZonenameDraft)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(.body, design: .monospaced))
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("POSIX 时区 (timezone)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        TextField("例如 CST-8", text: $viewModel.selectedTimezoneDraft)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(.body, design: .monospaced))
                    }
                } else if items.isEmpty {
                    EmptyInlineStateView(
                        title: "未找到匹配的时区",
                        systemImage: "magnifyingglass",
                        description: "请尝试其他城市或区域名称。"
                    )
                } else {
                    Picker("目标时区", selection: $viewModel.selectedZonenameDraft) {
                        ForEach(items) { item in
                            Text("\(item.zonename) (\(item.timezone))")
                                .tag(item.zonename)
                        }
                    }
                    .onChange(of: viewModel.selectedZonenameDraft) { _, newValue in
                        if let matched = viewModel.timezoneList.first(where: { $0.matches(zonename: newValue) }) {
                            viewModel.selectedTimezoneDraft = matched.timezone
                        }
                    }
                }

                HStack {
                    Button {
                        let localZone = TimeZone.current.identifier
                        let matched = viewModel.timezoneList.first(where: { $0.matches(zonename: localZone) })
                        let targetZone = matched?.zonename ?? localZone
                        let targetPOSIX = matched?.timezone ?? viewModel.selectedTimezoneDraft
                        activeSaveAction = "sync"
                        Task {
                            defer { activeSaveAction = nil }
                            await viewModel.saveTimezone(
                                zonename: targetZone,
                                timezone: targetPOSIX.isEmpty ? "UTC" : targetPOSIX,
                                syncLocalTime: true
                            )
                        }
                    } label: {
                        if viewModel.isSavingTimezone && activeSaveAction == "sync" {
                            HStack(spacing: 6) {
                                ProgressView()
                                    .controlSize(.small)
                                Text("正在同步...")
                            }
                        } else {
                            Label("同步本机时间", systemImage: "laptopcomputer")
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isSavingTimezone)

                    Spacer()

                    SaveActionButton(
                        title: "应用时区",
                        isSaving: viewModel.isSavingTimezone && activeSaveAction == "apply",
                        isDisabled: viewModel.isSavingTimezone
                            || viewModel.selectedZonenameDraft.isEmpty
                            || viewModel.selectedTimezoneDraft.isEmpty
                    ) {
                        activeSaveAction = "apply"
                        defer { activeSaveAction = nil }
                        await viewModel.saveTimezone(
                            zonename: viewModel.selectedZonenameDraft,
                            timezone: viewModel.selectedTimezoneDraft,
                            syncLocalTime: false
                        )
                    }
                }
            }
        }
    }
}
