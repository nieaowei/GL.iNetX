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
            loadingMessage: "正在加载 Tor 配置...",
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
        .navigationTitle("Tor 匿名网络")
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
            subtitle: "启用后请注意 VPN 策略与 Tor 的互斥提示，修改后点击“应用”",
            showsContent: enable,
            headerAccessory: {
                HStack(spacing: 8) {
                    if viewModel.isSavingTor {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Toggle(
                        "启用 Tor 洋葱网络",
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

                        let countries = filteredCountries
                        if countries.isEmpty {
                            EmptyInlineStateView(
                                title: "未找到匹配的国家/地区",
                                systemImage: "magnifyingglass",
                                description: "没有符合“\(countrySearch)”的 Tor 出口节点。"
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
                        Text("手动模式下请至少选择一个出口国家/地区。")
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
            title: "Tor 引导日志",
            systemImage: "doc.text",
            headerAccessory: {
                CopyIconButton(text: log, help: "复制 Tor 日志", toastManager: viewModel.toastManager)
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
