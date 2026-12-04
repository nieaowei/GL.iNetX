import XCTest
@testable import GL_iNetX

@MainActor
final class ToastManagerTests: XCTestCase {
    func testShowStylesAndManualDismiss() {
        let manager = ToastManager()
        XCTAssertNil(manager.currentToast)

        manager.showSuccess("已保存", duration: .seconds(10))
        XCTAssertEqual(manager.currentToast?.style, .success)
        XCTAssertEqual(manager.currentToast?.message, "已保存")

        manager.showError("请求失败", duration: .seconds(10))
        XCTAssertEqual(manager.currentToast?.style, .error)
        XCTAssertEqual(manager.currentToast?.message, "请求失败")

        manager.showInfo("已断开连接", duration: .seconds(10))
        XCTAssertEqual(manager.currentToast?.style, .info)
        XCTAssertEqual(manager.currentToast?.message, "已断开连接")

        manager.dismiss()
        XCTAssertNil(manager.currentToast)
    }

    func testAutoDismissAfterShortDuration() async throws {
        let manager = ToastManager()
        manager.showSuccess("临时提示", duration: .milliseconds(50))
        XCTAssertNotNil(manager.currentToast)

        try await Task.sleep(for: .milliseconds(150))
        XCTAssertNil(manager.currentToast)
    }

    func testRapidReplacementCancelsPreviousDismissTimer() async throws {
        let manager = ToastManager()
        manager.showInfo("第一条", duration: .milliseconds(50))
        try await Task.sleep(for: .milliseconds(10))
        manager.showSuccess("第二条", duration: .milliseconds(180))

        // Past first toast's 50ms window, second toast must still be visible.
        try await Task.sleep(for: .milliseconds(80))
        XCTAssertEqual(manager.currentToast?.message, "第二条")
        XCTAssertEqual(manager.currentToast?.style, .success)

        // Past second toast's 180ms window, it should auto-dismiss.
        try await Task.sleep(for: .milliseconds(160))
        XCTAssertNil(manager.currentToast)
    }
}
