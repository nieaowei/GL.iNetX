import SwiftUI

struct TorView: View {
    private static let countryGridColumns = [
        GridItem(.adaptive(minimum: 180), spacing: 10, alignment: .topLeading)
    ]

    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: VPNServerViewModel

    @State private var enable = false
    @State private var manual = false
    @State private var selectedCountries: Set<String> = []
    @State private var countrySearch = ""

    private var reloadTrigger: VPNReloadTrigger {
        VPNReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var filteredCountries: [TorCountryOption] {
        let query = countrySearch.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let all = TorCountryOption.allCountries
        if query.isEmpty {
            return all
        }
        return all.filter {
            $0.code.lowercased().contains(query) || $0.localizedName.lowercased().contains(query)
        }
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingTor && !viewModel.hasLoadedTor,
            errorMessage: viewModel.hasLoadedTor ? nil : viewModel.torErrorMessage,
            loadingMessage: L10n.VPN.Tor.loadingTorSettings,
            retryAction: { await viewModel.loadTorData() }
        ) {
            PageScrollContainer(maxWidth: .standard, spacing: 18) {
                statusCard
                configCard
                if let log = viewModel.torStatus?.log, !log.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    logCard(log)
                }
            }
        }
        .navigationTitle(L10n.Common.torNetwork)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                ToolbarRefreshControls(isRefreshing: viewModel.isRefreshingTor) {
                    await viewModel.loadTorData(isBackgroundRefresh: true)
                }
            }
        }
        .task(id: reloadTrigger) {
            guard appViewModel.connectionState.isConnected else {
                viewModel.stopTorPolling()
                return
            }
            await viewModel.loadTorData(isBackgroundRefresh: viewModel.hasLoadedTor)
            syncFormFromConfig()
            guard !Task.isCancelled else { return }
            viewModel.startTorPolling()
        }
        .onChange(of: viewModel.torConfig) { _, _ in
            syncFormFromConfig()
        }
        .onDisappear {
            viewModel.stopTorPolling()
        }
    }

    private var statusCard: some View {
        let statusVal = viewModel.torStatus?.status ?? 0
        let statusText: String
        let statusTone: StatusBadgeView.StatusTone
        switch statusVal {
        case 1:
            statusText = L10n.Common.connected
            statusTone = .positive
        case 2:
            statusText = L10n.VPN.Tor.establishingConnection
            statusTone = .warning
        default:
            statusText = L10n.Common.notRunning
            statusTone = .neutral
        }

        return SectionCardView(
            title: L10n.VPN.Tor.torServiceStatus,
            systemImage: "eye.slash",
            subtitle: L10n.VPN.Tor.anonymizeRouteAllClientTraffic
        ) {
            HStack(spacing: 12) {
                StatusBadgeView(text: statusText, tone: statusTone)
                Spacer()
                Text(viewModel.torConfig.manual ? L10n.VPN.Tor.exitCountries(viewModel.torConfig.countries.count) : L10n.VPN.Tor.autoSelectExitNode)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var configCard: some View {
        SectionCardView(
            title: L10n.VPN.Tor.torConfiguration,
            systemImage: "globe",
            subtitle: L10n.VPN.Tor.noteMutualExclusionNoticeBetween,
            showsContent: enable,
            headerAccessory: {
                HStack(spacing: 8) {
                    if viewModel.isSavingTor {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Toggle(
                        L10n.VPN.Tor.enableTor,
                        isOn: Binding(
                            get: { enable },
                            set: { newValue in
                                enable = newValue
                                if !newValue && viewModel.torConfig.enable {
                                    Task {
                                        let ok = await viewModel.saveTorConfig(
                                            enable: false,
                                            manual: manual,
                                            countries: selectedCountries.sorted()
                                        )
                                        if !ok {
                                            syncFormFromConfig()
                                        }
                                    }
                                }
                            }
                        )
                    )
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .disabled(viewModel.isSavingTor)
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 14) {
                Picker(L10n.VPN.Tor.exitNodeMode, selection: $manual) {
                    Text(L10n.VPN.Tor.autoSelect).tag(false)
                    Text(L10n.VPN.Tor.selectCountryRegionManually).tag(true)
                }
                .pickerStyle(.segmented)

                if manual {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            TextField(L10n.VPN.Tor.searchCountryNameIsoCode, text: $countrySearch)
                                .textFieldStyle(.roundedBorder)
                            if !selectedCountries.isEmpty {
                                Button(L10n.VPN.Tor.clearSelected(selectedCountries.count)) {
                                    selectedCountries.removeAll()
                                }
                                .buttonStyle(.bordered)
                            }
                        }

                        if !selectedCountries.isEmpty {
                            Text(L10n.VPN.Tor.selectedExitCountry(selectedCountries.sorted().joined(separator: ", ")))
                                .font(.caption.monospaced())
                                .foregroundStyle(.secondary)
                        }

                        let countries = filteredCountries
                        if countries.isEmpty {
                            EmptyInlineStateView(
                                title: L10n.VPN.Tor.noMatchingCountryRegionFound,
                                systemImage: "magnifyingglass",
                                description: L10n.VPN.Tor.noTorExitNodesMatching(countrySearch)
                            )
                            .frame(height: 220)
                            .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(Color.primary.opacity(0.1), lineWidth: 1)
                            )
                        } else {
                            ScrollView {
                                LazyVGrid(
                                    columns: Self.countryGridColumns,
                                    alignment: .leading,
                                    spacing: 6
                                ) {
                                    ForEach(countries) { country in
                                        Toggle(L10n.verbatim("\(country.localizedName) (\(country.code))"), isOn: Binding(
                                            get: { selectedCountries.contains(country.code) },
                                            set: { isOn in
                                                if isOn {
                                                    selectedCountries.insert(country.code)
                                                } else {
                                                    selectedCountries.remove(country.code)
                                                }
                                            }
                                        ))
                                    }
                                }
                                .padding(10)
                            }
                            .frame(height: 220)
                            .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(Color.primary.opacity(0.1), lineWidth: 1)
                            )
                        }
                    }
                }

                HStack {
                    if manual && selectedCountries.isEmpty {
                        Text(L10n.VPN.Tor.selectLeastOneExitCountry)
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                    Spacer()
                    SaveActionButton(
                        isSaving: viewModel.isSavingTor,
                        isDisabled: manual && selectedCountries.isEmpty
                    ) {
                        _ = await viewModel.saveTorConfig(
                            enable: enable,
                            manual: manual,
                            countries: selectedCountries.sorted()
                        )
                    }
                }
            }
        }
    }

    private func logCard(_ log: String) -> some View {
        SectionCardView(
            title: L10n.VPN.Tor.torBootstrapLog,
            systemImage: "doc.text",
            headerAccessory: {
                CopyIconButton(text: log, help: L10n.VPN.Tor.copyTorLogs, toastManager: viewModel.toastManager)
            }
        ) {
            ScrollView {
                Text(log)
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
            }
            .frame(maxHeight: 200)
            .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.primary.opacity(0.1), lineWidth: 1)
            )
        }
    }

    private func syncFormFromConfig() {
        enable = viewModel.torConfig.enable
        manual = viewModel.torConfig.manual
        selectedCountries = Set(viewModel.torConfig.countries)
    }
}
