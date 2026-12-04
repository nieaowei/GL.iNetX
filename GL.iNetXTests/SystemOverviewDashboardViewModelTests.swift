import Foundation
import XCTest
@testable import GL_iNetX

@MainActor
final class SystemOverviewDashboardViewModelTests: XCTestCase {
    func testLoadFullDashboardAggregatesAllCardsAndTelemetry() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }

        let (client, _) = harness.makeClient()
        try await client.login(
            credentials: RouterCredentials(
                host: "192.168.8.1",
                useHTTPS: false,
                username: harness.validUsername,
                password: harness.validPassword
            )
        )

        let overview = try await makeSnapshot(client: client)
        let info = try await client.getSystemInfo()
        let dashboardVM = SystemOverviewDashboardViewModel(rpcClient: client)

        await dashboardVM.loadFullDashboard(
            overview: overview,
            systemInfo: info,
            storageModuleName: info.nasModuleName
        )

        XCTAssertTrue(dashboardVM.hasLoadedDashboard)
        XCTAssertFalse(dashboardVM.isLoadingDashboard)
        XCTAssertFalse(dashboardVM.ethernetPorts.isEmpty)
        XCTAssertFalse(dashboardVM.onlineClients.isEmpty)
        XCTAssertEqual(dashboardVM.telemetryHistory.count, 1)

        let expectedRx = dashboardVM.onlineClients.reduce(Int64(0)) { $0 + $1.effectiveRxBytesPerSec }
        let expectedTx = dashboardVM.onlineClients.reduce(Int64(0)) { $0 + $1.effectiveTxBytesPerSec }
        XCTAssertEqual(dashboardVM.totalRxBytesPerSec, expectedRx)
        XCTAssertEqual(dashboardVM.totalTxBytesPerSec, expectedTx)
        XCTAssertLessThanOrEqual(dashboardVM.topActiveClients.count, 3)

        let uplink = dashboardVM.uplinkSummary(overview: overview)
        XCTAssertTrue(uplink.isOnline)
        XCTAssertEqual(uplink.uplinkName, "以太网 WAN")

        let wifiBands = dashboardVM.wifiBandSummaries(systemInfo: info)
        XCTAssertFalse(wifiBands.isEmpty)

        let tiles = dashboardVM.serviceTiles(
            overview: overview,
            systemInfo: info,
            visibleDestinations: Set(SidebarDestination.staticDestinations)
        )
        XCTAssertFalse(tiles.isEmpty)
    }

    func testRefreshLiveTelemetryCapsHistoryBufferAtMaxAndResetClearsState() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }

        let (client, _) = harness.makeClient()
        try await client.login(
            credentials: RouterCredentials(
                host: "192.168.8.1",
                useHTTPS: false,
                username: harness.validUsername,
                password: harness.validPassword
            )
        )

        let overview = try await makeSnapshot(client: client)
        let info = try await client.getSystemInfo()
        let dashboardVM = SystemOverviewDashboardViewModel(rpcClient: client)

        await dashboardVM.loadFullDashboard(
            overview: overview,
            systemInfo: info,
            storageModuleName: info.nasModuleName
        )

        for _ in 0..<(SystemOverviewDashboardViewModel.maxTelemetryHistoryCount + 5) {
            await dashboardVM.refreshLiveTelemetry(overview: overview)
        }

        XCTAssertEqual(
            dashboardVM.telemetryHistory.count,
            SystemOverviewDashboardViewModel.maxTelemetryHistoryCount
        )

        dashboardVM.reset()
        XCTAssertFalse(dashboardVM.hasLoadedDashboard)
        XCTAssertTrue(dashboardVM.telemetryHistory.isEmpty)
        XCTAssertTrue(dashboardVM.clients.isEmpty)
        XCTAssertTrue(dashboardVM.ethernetPorts.isEmpty)
    }

    func testPartialRPCFailureDegradesGracefullyWithoutBlockingOtherCards() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }

        harness.injectRPCError(for: "wifi.get_config", code: -32601, message: "Method not found")
        harness.injectRPCError(for: "nas-web.get_disk_list", code: -32601, message: "Method not found")

        let (client, _) = harness.makeClient()
        try await client.login(
            credentials: RouterCredentials(
                host: "192.168.8.1",
                useHTTPS: false,
                username: harness.validUsername,
                password: harness.validPassword
            )
        )

        let overview = try await makeSnapshot(client: client)
        let info = try await client.getSystemInfo()
        let dashboardVM = SystemOverviewDashboardViewModel(rpcClient: client)

        await dashboardVM.loadFullDashboard(
            overview: overview,
            systemInfo: info,
            storageModuleName: info.nasModuleName
        )

        XCTAssertTrue(dashboardVM.hasLoadedDashboard)
        XCTAssertNil(dashboardVM.wifiConfig)
        XCTAssertTrue(dashboardVM.nasDisks.isEmpty)
        XCTAssertFalse(dashboardVM.ethernetPorts.isEmpty)
        XCTAssertFalse(dashboardVM.onlineClients.isEmpty)
    }

    private func makeSnapshot(client: RPCClient) async throws -> SystemOverviewSnapshot {
        async let infoTask = client.getSystemInfo()
        async let statusTask = client.getSystemStatus()
        async let loadTask = client.getSystemLoad()
        return SystemOverviewSnapshot(
            info: try await infoTask,
            status: try await statusTask,
            load: try await loadTask
        )
    }
}
