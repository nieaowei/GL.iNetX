import SwiftUI

struct TimezoneSettingsView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: SystemAdminViewModel

    @State private var searchQuery: String = ""

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingTimezone && !viewModel.hasLoadedTimezone,
            errorMessage: viewModel.hasLoadedTimezone ? nil : viewModel.timezoneErrorMessage,
            loadingMessage: "正在加载路由器时区设置...",
            retryAction: { await viewModel.loadTimezone() }
        ) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    currentStatusCard
                    timezoneSelectionCard
                }
                .padding(24)
            }
        }
        .navigationTitle("时区设置")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    Task { await viewModel.loadTimezone() }
                } label: {
                    Label("刷新", systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.isLoadingTimezone)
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

    private var filteredTimezones: [TimezoneListItem] {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else {
            return viewModel.timezoneList
        }
        return viewModel.timezoneList.filter { item in
            item.zonename.localizedCaseInsensitiveContains(query)
                || item.timezone.localizedCaseInsensitiveContains(query)
                || (item.links?.contains(where: { $0.localizedCaseInsensitiveContains(query) }) ?? false)
        }
    }

    private var pickerTimezones: [TimezoneListItem] {
        let filtered = filteredTimezones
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

    private var timezoneSelectionCard: some View {
        SectionCardView(
            title: "时区配置",
            systemImage: "globe",
            subtitle: "选择目标时区，或一键同步当前 Mac 的系统时间与时区"
        ) {
            VStack(alignment: .leading, spacing: 14) {
                TextField("筛选时区（如 Asia/Shanghai、America/New_York）", text: $searchQuery)
                    .textFieldStyle(.roundedBorder)

                if !pickerTimezones.isEmpty {
                    Picker("目标时区", selection: $viewModel.selectedZonenameDraft) {
                        ForEach(pickerTimezones) { item in
                            Text("\(item.zonename) (\(item.timezone))")
                                .tag(item.zonename)
                        }
                    }
                    .onChange(of: viewModel.selectedZonenameDraft) { _, newValue in
                        if let matched = viewModel.timezoneList.first(where: { $0.matches(zonename: newValue) }) {
                            viewModel.selectedTimezoneDraft = matched.timezone
                        }
                    }
                } else {
                    TextField("时区名称 (zonename)", text: $viewModel.selectedZonenameDraft)
                        .textFieldStyle(.roundedBorder)
                    TextField("POSIX 时区 (timezone)", text: $viewModel.selectedTimezoneDraft)
                        .textFieldStyle(.roundedBorder)
                }

                HStack {
                    Button {
                        let localZone = TimeZone.current.identifier
                        let matched = viewModel.timezoneList.first(where: { $0.matches(zonename: localZone) })
                        let targetZone = matched?.zonename ?? localZone
                        let targetPOSIX = matched?.timezone ?? viewModel.selectedTimezoneDraft
                        Task {
                            await viewModel.saveTimezone(
                                zonename: targetZone,
                                timezone: targetPOSIX.isEmpty ? "UTC" : targetPOSIX,
                                syncLocalTime: true
                            )
                        }
                    } label: {
                        Label("同步本机时间", systemImage: "laptopcomputer")
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isSavingTimezone)

                    Spacer()

                    SaveActionButton(
                        title: "应用时区",
                        isSaving: viewModel.isSavingTimezone,
                        isDisabled: viewModel.selectedZonenameDraft.isEmpty || viewModel.selectedTimezoneDraft.isEmpty
                    ) {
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
