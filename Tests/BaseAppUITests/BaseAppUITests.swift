import XCTest

final class BaseAppUITests: XCTestCase {
    func testApplicationLaunches() {
        let application = XCUIApplication()
        application.launchArguments = ["-ui-testing"]
        application.launch()

        XCTAssertEqual(application.state, .runningForeground)
    }
}
