import XCTest

@MainActor
final class ShelfSortUITests: XCTestCase {
    func testApplicationLaunches() {
        let application = XCUIApplication()
        application.launchArguments = ["-ui-testing"]
        application.launch()

        XCTAssertEqual(application.state, .runningForeground)
        XCTAssertTrue(application.otherElements["shelfSort.game"].waitForExistence(timeout: 10))
        XCTAssertTrue(application.descendants(matching: .any)["shelfSort.board"].waitForExistence(timeout: 10))
        XCTAssertTrue(application.staticTexts["Shelf Sort"].exists)
    }
}
