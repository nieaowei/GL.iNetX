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
        XCTAssertEqual(uplink.uplinkName, L10n.Common.ethernetWan)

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

    func testRefreshLiveTelemetryDetectsHotPluggedUSBDisk() async throws {
        let harness = MockRouterHarness()
        defer { harness.cleanup() }

        // Start with no USB disk attached
        harness.setNASDisksMounted(false)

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
        XCTAssertTrue(dashboardVM.nasDisks.isEmpty)

        // Simulate USB drive hot-plug
        harness.setNASDisksMounted(true)
        await dashboardVM.refreshLiveTelemetry(
            overview: overview,
            systemInfo: info,
            storageModuleName: info.nasModuleName
        )
        XCTAssertFalse(dashboardVM.nasDisks.flatMap(\.part).isEmpty)

        // Simulate USB drive hot-unplug
        harness.setNASDisksMounted(false)
        await dashboardVM.refreshLiveTelemetry(
            overview: overview,
            systemInfo: info,
            storageModuleName: info.nasModuleName
        )
        XCTAssertTrue(dashboardVM.nasDisks.isEmpty)

        // Also verify verbatim live MT3600BE exFAT disk payload decoding
        let livePayload = Data("""
        {
          "disk": [
            {
              "part": [
                {
                  "uid": "B206-4170",
                  "free_size": 29406,
                  "disk_name": "disk1_part1",
                  "fs_type": "EXFAT",
                  "total_len": 29499,
                  "label": "新加卷",
                  "dev_name": "sda1"
                }
              ],
              "sd_card": 0,
              "part_num": 1
            }
          ],
          "disk_number": 1
        }
        """.utf8)
        let decoded = try JSONDecoder().decode(NASDiskListResponse.self, from: livePayload)
        XCTAssertEqual(decoded.diskNumber, 1)
        XCTAssertEqual(decoded.disk.first?.sdCard, false)
        XCTAssertEqual(decoded.disk.first?.part.first?.label, "新加卷")
        XCTAssertEqual(decoded.disk.first?.part.first?.devName, "sda1")
        XCTAssertEqual(decoded.disk.first?.part.first?.freeSizeMB, 29406)
        XCTAssertEqual(decoded.disk.first?.part.first?.totalLenMB, 29499)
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
