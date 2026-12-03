import SwiftUI

struct ContentView: View {
    @Bindable var viewModel: RouterAppViewModel
    @State private var expandedCategories: Set<SidebarCategory> = Set(SidebarCategory.allCases)

    var body: some View {
        NavigationSplitView {
            List(selection: destinationSelectionBinding) {
                ForEach(SidebarCategory.allCases) { category in
                    let items = viewModel.visibleDestinations(for: category)
                    if !items.isEmpty {
                        Section(isExpanded: expansionBinding(for: category)) {
                            ForEach(items) { destination in
                                Label(destination.title, systemImage: destination.systemImage)
                                    .tag(destination)
                            }
                        } header: {
                            Label(category.title, systemImage: category.systemImage)
                        }
                    }
                }
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 200, ideal: 230, max: 280)
            .safeAreaInset(edge: .bottom) {
                sidebarStatusFooter
            }
        } detail: {
            detailView(for: viewModel.selectedDestination)
        }
        .toastOverlay(manager: viewModel.toastManager)
        .task {
            await viewModel.bootstrapIfNeeded()
        }
    }

    @ViewBuilder
    private func detailView(for destination: SidebarDestination) -> some View {
        switch destination.category {
        case .internet:
            InternetDetailContainer(destination: destination, appViewModel: viewModel)
        case .wireless:
            WirelessDetailContainer(destination: destination, appViewModel: viewModel)
        case .clients:
            ClientsDetailContainer(destination: destination, appViewModel: viewModel)
        case .vpn:
            VPNDetailContainer(destination: destination, appViewModel: viewModel)
        case .applications:
            ApplicationsDetailContainer(destination: destination, appViewModel: viewModel)
        case .network:
            NetworkDetailContainer(destination: destination, appViewModel: viewModel)
        case .system:
            SystemDetailContainer(destination: destination, appViewModel: viewModel)
        }
    }

    private var destinationSelectionBinding: Binding<SidebarDestination?> {
        Binding(
            get: { viewModel.selectedDestination },
            set: { newValue in
                if let newValue {
                    viewModel.selectedDestination = newValue
                }
            }
        )
    }

    private func expansionBinding(for category: SidebarCategory) -> Binding<Bool> {
        Binding(
            get: { expandedCategories.contains(category) },
            set: { isExpanded in
                if isExpanded {
                    expandedCategories.insert(category)
                } else {
                    expandedCategories.remove(category)
                }
            }
        )
    }

    private var sidebarStatusFooter: some View {
        VStack(alignment: .leading, spacing: 6) {
            Divider()
            HStack(spacing: 8) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 8, height: 8)
                VStack(alignment: .leading, spacing: 2) {
                    Text(viewModel.overview?.modelName ?? "GL.iNetX")
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                    Text(statusSubtitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .background(.ultraThinMaterial)
    }

    private var statusColor: Color {
        switch viewModel.connectionState {
        case .connected:
            return .green
        case .connecting:
            return .orange
        case .disconnected:
            return .secondary
        case .error:
            return .red
        }
    }

    private var statusSubtitle: String {
        switch viewModel.connectionState {
        case .connected:
            return viewModel.host
        case .connecting:
            return "正在连接 \(viewModel.host)..."
        case .disconnected:
            return "未连接"
        case .error:
            return "连接异常"
        }
    }
}
