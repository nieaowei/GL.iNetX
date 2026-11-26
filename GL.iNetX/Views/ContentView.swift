import SwiftUI

struct ContentView: View {
    @Bindable var viewModel: RouterAppViewModel

    var body: some View {
        NavigationSplitView {
            List(SidebarItem.allCases, selection: $viewModel.selectedTab) { item in
                Label(item.title, systemImage: item.systemImage)
                    .tag(item)
            }
            .navigationSplitViewColumnWidth(min: 190, ideal: 210, max: 250)
            .safeAreaInset(edge: .bottom) {
                sidebarStatusFooter
            }
        } detail: {
            switch viewModel.selectedTab ?? .overview {
            case .overview:
                SystemOverviewView(viewModel: viewModel)
            case .settings:
                ConnectionSettingsView(viewModel: viewModel)
            }
        }
        .task {
            await viewModel.bootstrapIfNeeded()
        }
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
