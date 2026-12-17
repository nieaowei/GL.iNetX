import SwiftUI

struct TimezoneSettingsView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: SystemAdminViewModel

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingTimezone && !viewModel.hasLoadedTimezone,
            errorMessage: viewModel.hasLoadedTimezone ? nil : viewModel.timezoneErrorMessage,
            loadingMessage: L10n.System.Time.loadingRouterTimeZoneSettings,
            retryAction: { await viewModel.loadTimezone() }
        ) {
            PageScrollContainer(maxWidth: .compact, spacing: 18) {
                currentStatusCard
                TimezoneSelectionCardView(viewModel: viewModel)
            }
        }
        .navigationTitle(L10n.Common.timeZoneSettings)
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
            title: L10n.System.Time.currentRouterTimeTimeZone,
            systemImage: "clock.badge.checkmark"
        ) {
            VStack(alignment: .leading, spacing: 10) {
                if let cfg = viewModel.timezoneConfig {
                    KeyValueRow(label: L10n.System.Time.currentTimeZoneName, value: cfg.zonename, monospaced: true)
                    KeyValueRow(label: L10n.System.Time.posixRule, value: cfg.timezone, monospaced: true)
                    if let offset = cfg.tzoffset, !offset.isEmpty {
                        KeyValueRow(label: L10n.System.Time.utcOffset, value: offset, monospaced: true)
                    }
                    if let timestamp = cfg.timestamp {
                        let formatted = Date(timeIntervalSince1970: TimeInterval(timestamp))
                            .formatted(date: .abbreviated, time: .standard)
                        KeyValueRow(label: L10n.System.Time.routerCurrentTime, value: formatted, monospaced: true)
                    }
                    if let autoTZ = cfg.autotimezoneEnabled {
                        KeyValueRow(label: L10n.System.Time.autoTimeZoneDetection, value: autoTZ ? L10n.Common.on : L10n.System.Time.off)
                    }
                } else {
                    Text(L10n.System.Time.routerTimeZoneInfoNot)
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
            title: L10n.System.Time.timeZoneSettings,
            systemImage: "globe",
            subtitle: L10n.System.Time.chooseTargetTimeZoneSync
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField(L10n.System.Time.filterTimeZonesEG, text: $searchQuery)
                        .textFieldStyle(.plain)
                    if !searchQuery.isEmpty {
                        Button {
                            searchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(L10n.Common.clearSearch)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))

                if viewModel.timezoneList.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(L10n.System.Time.timeZoneNameZonename)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        TextField(L10n.System.Time.eGAsiaShanghai, text: $viewModel.selectedZonenameDraft)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(.body, design: .monospaced))
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text(L10n.System.Time.posixTimezone)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        TextField(L10n.System.Time.eGCst8, text: $viewModel.selectedTimezoneDraft)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(.body, design: .monospaced))
                    }
                } else if items.isEmpty {
                    EmptyInlineStateView(
                        title: L10n.System.Time.noMatchingTimeZoneFound,
                        systemImage: "magnifyingglass",
                        description: L10n.System.Time.tryAnotherCityRegionName
                    )
                } else {
                    Picker(L10n.System.Time.targetTimeZone, selection: $viewModel.selectedZonenameDraft) {
                        ForEach(items) { item in
                            Text(L10n.verbatim("\(item.zonename) (\(item.timezone))"))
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
                                Text(L10n.Common.syncing)
                            }
                        } else {
                            Label(L10n.System.Time.syncWithThisMac, systemImage: "laptopcomputer")
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isSavingTimezone)

                    Spacer()

                    SaveActionButton(
                        title: L10n.System.Time.applyTimeZone,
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
