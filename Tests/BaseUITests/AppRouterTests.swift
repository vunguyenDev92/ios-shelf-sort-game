import XCTest
@testable import BaseUI

@MainActor
final class AppRouterTests: XCTestCase {
    private enum Route: Hashable, Sendable {
        case detail(id: Int)
        case settings
    }

    func testPushPopAndPopToRoot() {
        let router = AppRouter<Route>()

        router.push(.detail(id: 1))
        router.push(.detail(id: 2))

        XCTAssertEqual(router.path.count, 2)
        XCTAssertEqual(router.pop(), .detail(id: 2))

        router.popToRoot()
        XCTAssertTrue(router.path.isEmpty)
    }

    func testSheetPresentationLifecycle() {
        let router = AppRouter<Route>()

        router.presentSheet(.detail(id: 3))
        XCTAssertEqual(router.sheet, .detail(id: 3))

        router.dismissSheet()
        XCTAssertNil(router.sheet)
    }

    func testFullScreenPresentationLifecycleIsIndependent() {
        let router = AppRouter<Route>()

        router.presentSheet(.settings)
        router.presentFullScreenCover(.detail(id: 4))
        XCTAssertEqual(router.sheet, .settings)
        XCTAssertEqual(router.fullScreenCover, .detail(id: 4))

        router.dismissFullScreenCover()
        XCTAssertEqual(router.sheet, .settings)
        XCTAssertNil(router.fullScreenCover)
    }
}
