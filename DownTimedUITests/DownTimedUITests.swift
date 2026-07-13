import XCTest

final class DownTimedUITests: XCTestCase {
  override func setUpWithError() throws {
    continueAfterFailure = false
  }

  @MainActor
  func testLaunchShowsTheThreeDestinationNativeShell() throws {
    let app = XCUIApplication()
    app.launch()

    XCTAssertTrue(element("dt.root", in: app).waitForExistence(timeout: 10))
    XCTAssertTrue(
      element("dt.tab.library", in: app).exists,
      app.debugDescription
    )
    XCTAssertTrue(element("dt.screen.library", in: app).exists)
    XCTAssertTrue(app.tabBars.buttons["Library"].exists)
    XCTAssertTrue(app.tabBars.buttons["Enjoying"].exists)
    XCTAssertTrue(app.tabBars.buttons["Logbook"].exists)

    app.tabBars.buttons["Enjoying"].tap()

    XCTAssertTrue(element("dt.tab.enjoying", in: app).waitForExistence(timeout: 2))
    XCTAssertTrue(element("dt.screen.enjoying", in: app).waitForExistence(timeout: 2))

    app.tabBars.buttons["Logbook"].tap()

    XCTAssertTrue(element("dt.tab.logbook", in: app).waitForExistence(timeout: 2))
    XCTAssertTrue(element("dt.screen.logbook", in: app).waitForExistence(timeout: 2))
  }

  @MainActor
  private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
    app.descendants(matching: .any).matching(identifier: identifier).firstMatch
  }
}
