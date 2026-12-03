import SwiftUI

struct TorView: View {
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
            loadingMessage: "正在加载 Tor 配置...",
            retryAction: { await viewModel.loadTorData() }
        ) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    statusCard
                    configCard
                    if let log = viewModel.torStatus?.log, !log.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        logCard(log)
                    }
                }
                .padding(24)
            }
        }
        .navigationTitle("Tor")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    Task { await viewModel.loadTorData(isBackgroundRefresh: true) }
                } label: {
                    Label("刷新", systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.isRefreshingTor)
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            await viewModel.loadTorData()
            syncFormFromConfig()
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
            statusText = "已连接"
            statusTone = .positive
        case 2:
            statusText = "正在引导连接..."
            statusTone = .warning
        default:
            statusText = "未运行"
            statusTone = .neutral
        }

        return SectionCardView(
            title: "Tor 服务状态",
            systemImage: "eye.slash",
            subtitle: "通过 Tor 洋葱路由匿名转发路由器所有客户端流量"
        ) {
            HStack(spacing: 12) {
                StatusBadgeView(text: statusText, tone: statusTone)
                Spacer()
                Text(viewModel.torConfig.manual ? "指定出口国家 (\(viewModel.torConfig.countries.count))" : "自动选择出口节点")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var configCard: some View {
        SectionCardView(
            title: "Tor 配置",
            systemImage: "globe",
            subtitle: "启用后请注意 VPN 策略与 Tor 的互斥提示，修改后点击“应用”"
        ) {
            VStack(alignment: .leading, spacing: 14) {
                Toggle("启用 Tor 洋葱网络", isOn: $enable)

                Picker("出口节点模式", selection: $manual) {
                    Text("自动选择").tag(false)
                    Text("手动指定国家/地区").tag(true)
                }
                .pickerStyle(.segmented)

                if manual {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            TextField("搜索国家名称或 ISO 代码（如 US, JP, DE）", text: $countrySearch)
                                .textFieldStyle(.roundedBorder)
                            if !selectedCountries.isEmpty {
                                Button("清空已选 (\(selectedCountries.count))") {
                                    selectedCountries.removeAll()
                                }
                                .buttonStyle(.bordered)
                            }
                        }

                        if !selectedCountries.isEmpty {
                            Text("已选出口国家：\(selectedCountries.sorted().joined(separator: ", "))")
                                .font(.caption.monospaced())
                                .foregroundStyle(.secondary)
                        }

                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 6) {
                                ForEach(filteredCountries) { country in
                                    Toggle("\(country.localizedName) (\(country.code))", isOn: Binding(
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
                            .padding(8)
                        }
                        .frame(height: 220)
                        .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
                    }
                }

                HStack {
                    Spacer()
                    SaveActionButton(isSaving: viewModel.isSavingTor) {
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
            title: "Tor 引导日志",
            systemImage: "doc.text"
        ) {
            ScrollView {
                Text(log)
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 200)
        }
    }

    private func syncFormFromConfig() {
        enable = viewModel.torConfig.enable
        manual = viewModel.torConfig.manual
        selectedCountries = Set(viewModel.torConfig.countries)
    }
}
