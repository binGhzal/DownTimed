import XCTest

final class ShippingCompositionUITests: XCTestCase {
  override func setUpWithError() throws {
    continueAfterFailure = false
  }

  @MainActor
  func testProductionCompositionPersistsTrackerJourneyAcrossRelaunch() {
    let app = launchIntoReadyLibrary()
    let title = "Shipping Proof \(UUID().uuidString.prefix(8))"

    assertExactlyThreeRoots(in: app)

    let addItemButtons = app.buttons.matching(
      NSPredicate(format: "label == %@", "Add Item")
    )
    let addItemDeadline = Date().addingTimeInterval(10)
    while addItemButtons.count != 1, Date() < addItemDeadline {
      RunLoop.current.run(until: Date().addingTimeInterval(0.05))
    }
    XCTAssertEqual(addItemButtons.count, 1, app.debugDescription)
    let addItem = addItemButtons.firstMatch
    XCTAssertTrue(addItem.isHittable, app.debugDescription)
    addItem.tap()

    let titleField = element("dt.capture.title", in: app)
    XCTAssertTrue(titleField.waitForExistence(timeout: 5), app.debugDescription)
    titleField.tap()
    titleField.typeText(title)

    let categoryPicker = element("dt.capture.kind", in: app)
    XCTAssertTrue(categoryPicker.exists, app.debugDescription)
    categoryPicker.tap()
    let bookChoice = app.buttons["Book"].firstMatch
    XCTAssertTrue(bookChoice.waitForExistence(timeout: 2), app.debugDescription)
    bookChoice.tap()

    titleField.tap()
    titleField.typeText("\n")
    XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 2), app.debugDescription)

    let save = element("dt.capture.save", in: app)
    XCTAssertTrue(save.isEnabled, app.debugDescription)
    save.tap()

    XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 5), app.debugDescription)
    let start = app.buttons["Start Just Enjoying"]
    XCTAssertTrue(start.waitForExistence(timeout: 2), app.debugDescription)
    start.tap()
    let openSession = app.descendants(matching: .any).matching(
      NSPredicate(format: "identifier BEGINSWITH %@", "dt.action.open-session.")
    ).firstMatch
    XCTAssertTrue(openSession.waitForExistence(timeout: 5), app.debugDescription)

    let logNow = app.buttons["Log Now"]
    XCTAssertTrue(logNow.waitForExistence(timeout: 5), app.debugDescription)
    XCTAssertTrue(logNow.isEnabled, app.debugDescription)
    XCTAssertTrue(logNow.isHittable, app.debugDescription)
    logNow.tap()

    openRoot(.enjoying, in: app)
    assertTextExistsAfterScrolling(title, in: app)
    openRoot(.logbook, in: app)
    assertTextExistsAfterScrolling(title, in: app)
    XCTAssertTrue(app.staticTexts["Quick Log"].exists, app.debugDescription)

    app.terminate()

    let relaunched = XCUIApplication()
    relaunched.launch()
    XCTAssertTrue(
      element("dt.screen.library", in: relaunched).waitForExistence(timeout: 15),
      relaunched.debugDescription
    )
    assertExactlyThreeRoots(in: relaunched)
    assertTextExistsAfterScrolling(title, in: relaunched)

    openRoot(.enjoying, in: relaunched)
    assertTextExistsAfterScrolling(title, in: relaunched)
    openRoot(.logbook, in: relaunched)
    assertTextExistsAfterScrolling(title, in: relaunched)
    XCTAssertTrue(relaunched.staticTexts["Quick Log"].exists, relaunched.debugDescription)
  }

  @MainActor
  private func assertTextExistsAfterScrolling(
    _ text: String,
    in app: XCUIApplication,
    file: StaticString = #filePath,
    line: UInt = #line
  ) {
    let target = app.staticTexts[text].firstMatch
    for _ in 0..<100 {
      if target.exists { break }
      app.swipeUp(velocity: .fast)
    }
    XCTAssertTrue(
      target.waitForExistence(timeout: 2),
      app.debugDescription,
      file: file,
      line: line
    )
  }

  @MainActor
  private func launchIntoReadyLibrary() -> XCUIApplication {
    let app = XCUIApplication()
    app.launch()

    switch waitForInitialState(in: app) {
    case .onboarding:
      let continueButton = element("dt.onboarding.continue", in: app)
      XCTAssertTrue(continueButton.isHittable, app.debugDescription)
      continueButton.tap()

      let deviceOnly = element("dt.onboarding.device-only", in: app)
      XCTAssertTrue(deviceOnly.waitForExistence(timeout: 5), app.debugDescription)
      XCTAssertTrue(deviceOnly.isHittable, app.debugDescription)
      deviceOnly.tap()

      XCTAssertTrue(
        element("dt.screen.library", in: app).waitForExistence(timeout: 15),
        app.debugDescription
      )
    case .ready:
      break
    case nil:
      XCTFail(
        "Shipping composition reached neither fresh onboarding nor a ready Library.\n"
          + app.debugDescription
      )
    }

    return app
  }

  @MainActor
  private func waitForInitialState(in app: XCUIApplication) -> InitialState? {
    let library = element("dt.screen.library", in: app)
    let onboarding = app.staticTexts["Welcome to DownTimed"]
    let deadline = Date().addingTimeInterval(15)

    while Date() < deadline {
      if library.exists { return .ready }
      if onboarding.exists { return .onboarding }
      RunLoop.current.run(until: Date().addingTimeInterval(0.05))
    }
    return nil
  }

  @MainActor
  private func assertExactlyThreeRoots(
    in app: XCUIApplication,
    file: StaticString = #filePath,
    line: UInt = #line
  ) {
    let destinations = RootDestination.allCases
    let expectedIdentifiers = Set(destinations.map(\.identifier))
    var roots = destinations.map { rootButton($0, in: app) }
    var rootControlCount = 0
    let deadline = Date().addingTimeInterval(5)
    while Date() < deadline {
      roots = destinations.map { rootButton($0, in: app) }
      let identifiedRoots = app.buttons.matching(
        NSPredicate(format: "identifier BEGINSWITH %@", "dt.tab.")
      )
      let identifiedIdentifiers = Set(
        (0..<identifiedRoots.count).map {
          identifiedRoots.element(boundBy: $0).identifier
        }
      )
      rootControlCount =
        identifiedIdentifiers == expectedIdentifiers
        ? expectedIdentifiers.count
        : app.tabBars.buttons.count
      if roots.allSatisfy({ $0.exists })
        && rootControlCount == destinations.count
      {
        break
      }
      RunLoop.current.run(until: Date().addingTimeInterval(0.05))
    }
    XCTAssertEqual(
      rootControlCount,
      destinations.count,
      app.debugDescription,
      file: file,
      line: line
    )

    var framesByIdentifier: [String: Set<String>] = [:]
    for (destination, root) in zip(destinations, roots) {
      XCTAssertTrue(root.exists, app.debugDescription, file: file, line: line)
      framesByIdentifier[destination.identifier, default: []].insert(
        NSCoder.string(for: root.frame)
      )
    }
    for identifier in destinations.map(\.identifier) {
      XCTAssertEqual(
        framesByIdentifier[identifier]?.count,
        1,
        "Root destination \(identifier) must occupy one visible frame.",
        file: file,
        line: line
      )
    }
    XCTAssertEqual(
      Set(framesByIdentifier.values.flatMap { $0 }).count,
      RootDestination.allCases.count,
      "Release-one root destinations must occupy three distinct visible frames.",
      file: file,
      line: line
    )
  }

  @MainActor
  private func openRoot(
    _ destination: RootDestination,
    in app: XCUIApplication,
    file: StaticString = #filePath,
    line: UInt = #line
  ) {
    let button = rootButton(destination, in: app)
    XCTAssertTrue(button.waitForExistence(timeout: 5), app.debugDescription, file: file, line: line)
    XCTAssertTrue(button.isHittable, app.debugDescription, file: file, line: line)
    button.tap()
    XCTAssertTrue(
      element("dt.screen.\(destination.rawValue)", in: app).waitForExistence(timeout: 5),
      app.debugDescription,
      file: file,
      line: line
    )
  }

  @MainActor
  private func rootButton(
    _ destination: RootDestination,
    in app: XCUIApplication
  ) -> XCUIElement {
    let identified = app.buttons.matching(identifier: destination.identifier).firstMatch
    return identified.exists ? identified : app.buttons[destination.title].firstMatch
  }

  @MainActor
  private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
    app.descendants(matching: .any).matching(identifier: identifier).firstMatch
  }
}

private enum InitialState {
  case onboarding
  case ready
}

private enum RootDestination: String, CaseIterable {
  case library
  case enjoying
  case logbook

  var identifier: String {
    "dt.tab.\(rawValue)"
  }

  var title: String {
    switch self {
    case .library: "Library"
    case .enjoying: "Enjoying"
    case .logbook: "Logbook"
    }
  }
}
