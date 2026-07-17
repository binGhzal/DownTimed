import CoreImage
import UIKit
import XCTest

final class DownTimedUITests: XCTestCase {
  override func setUpWithError() throws {
    continueAfterFailure = false
  }

  @MainActor
  func testEmptyLibraryHasOneEnabledAddItemActionThatOpensCapture() throws {
    let app = XCUIApplication()
    app.launchArguments.append("-DownTimedUseInMemoryStore")
    app.launch()

    let addItemButtons = app.buttons.matching(
      NSPredicate(format: "label == %@", "Add Item")
    )
    XCTAssertEqual(addItemButtons.count, 1, app.debugDescription)

    let addItemButton = addItemButtons.firstMatch
    XCTAssertTrue(addItemButton.exists, app.debugDescription)
    XCTAssertTrue(addItemButton.isHittable, app.debugDescription)
    XCTAssertTrue(addItemButton.isEnabled, app.debugDescription)
    try app.performAccessibilityAudit(
      for: [
        .contrast,
        .elementDetection,
        .hitRegion,
        .sufficientElementDescription,
        .textClipped,
        .trait,
      ]
    )

    addItemButton.tap()

    XCTAssertTrue(
      element("dt.capture.title", in: app).waitForExistence(timeout: 2),
      app.debugDescription
    )
  }

  @MainActor
  func testEmptyLibraryRemainsUsableAtAccessibilityXXXL() {
    let app = XCUIApplication()
    app.launchArguments.append(contentsOf: [
      "-DownTimedUseInMemoryStore",
      "-UIPreferredContentSizeCategoryName",
      "UICTContentSizeCategoryAccessibilityXXXL",
    ])
    app.launch()

    XCTAssertTrue(
      element("dt.screen.library", in: app).waitForExistence(timeout: 5),
      app.debugDescription
    )
    let addItemButton = app.buttons["Add Item"].firstMatch
    XCTAssertTrue(addItemButton.exists, app.debugDescription)
    XCTAssertTrue(addItemButton.isHittable, app.debugDescription)

    captureScreenshot(named: "library-empty-accessibility-xxxl", in: app)
    addItemButton.tap()
    XCTAssertTrue(
      element("dt.capture.title", in: app).waitForExistence(timeout: 2),
      app.debugDescription
    )
  }

  @MainActor
  func testManualCaptureCanBecomeEnjoyingAndAQuickLog() throws {
    defer { XCUIDevice.shared.orientation = .portrait }
    XCUIDevice.shared.orientation = .portrait
    let app = XCUIApplication()
    app.launchArguments.append("-DownTimedUseInMemoryStore")
    app.launch()

    let title = "A Quiet Orbit"
    // ContentUnavailableView exposes the action through its user-facing label
    // rather than preserving a descendant accessibility identifier on iOS 27.
    let addItemButtons = app.buttons.matching(
      NSPredicate(format: "label == %@", "Add Item")
    )
    XCTAssertEqual(addItemButtons.count, 1, app.debugDescription)
    let addButton = addItemButtons.firstMatch
    XCTAssertTrue(addButton.exists, app.debugDescription)
    captureScreenshot(named: "00-library-empty", in: app)
    assertContainsBrandLime(
      in: addButton,
      screenshot: app.screenshot(),
      screenFrame: app.frame
    )
    try auditContrast(in: app)

    addButton.tap()

    let titleField = element("dt.capture.title", in: app)
    XCTAssertTrue(titleField.waitForExistence(timeout: 2), app.debugDescription)
    let saveButton = element("dt.capture.save", in: app)
    XCTAssertTrue(saveButton.exists)
    saveButton.tap()
    XCTAssertTrue(titleField.exists, "An incomplete capture must stay in the editor.")

    titleField.tap()
    titleField.typeText(title)

    let categoryPicker = element("dt.capture.kind", in: app)
    XCTAssertTrue(categoryPicker.exists)
    categoryPicker.tap()
    let bookChoice = app.buttons["Book"].firstMatch
    XCTAssertTrue(bookChoice.waitForExistence(timeout: 2), app.debugDescription)
    bookChoice.tap()
    titleField.tap()
    titleField.typeText("\n")
    XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 2))
    captureScreenshot(named: "01-capture-editor", in: app)
    try auditContrast(in: app)
    try auditSemantics(in: app, allowedSystemSearchPrompt: nil)

    XCTAssertTrue(saveButton.isEnabled)
    saveButton.tap()

    XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 5), app.debugDescription)
    captureScreenshot(named: "02-item-detail", in: app)
    try auditContrast(in: app)
    let startButton = app.buttons["Start Just Enjoying"]
    XCTAssertTrue(startButton.waitForExistence(timeout: 2))
    startButton.tap()
    XCTAssertTrue(
      element(identifierPrefix: "dt.action.open-session.", in: app)
        .waitForExistence(timeout: 5),
      app.debugDescription
    )
    XCTAssertFalse(
      app.staticTexts["Not started"].exists,
      "An item with an active session must not still present itself as not started."
    )
    captureScreenshot(named: "03-started-item", in: app)
    try auditContrast(in: app)

    let logNowButton = app.buttons["Log Now"]
    XCTAssertTrue(logNowButton.exists)
    logNowButton.tap()

    openRoot(.enjoying, in: app)
    XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 5), app.debugDescription)
    captureScreenshot(named: "04-enjoying", in: app)
    try auditContrast(in: app)

    openRoot(.logbook, in: app)
    XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 5), app.debugDescription)
    XCTAssertTrue(app.staticTexts["Quick Log"].exists)
    let rootActions = ["Library", "Enjoying", "Logbook"].map {
      app.tabBars.buttons[$0]
    }
    let tabDeadline = Date().addingTimeInterval(2)
    while !rootActions.allSatisfy(\.isHittable), Date() < tabDeadline {
      RunLoop.current.run(until: Date().addingTimeInterval(0.05))
    }
    XCTAssertEqual(app.tabBars.buttons.count, 3, app.debugDescription)
    for rootAction in rootActions {
      XCTAssertTrue(rootAction.exists, app.debugDescription)
      XCTAssertTrue(rootAction.isHittable, app.debugDescription)
    }
    captureScreenshot(named: "05-logbook", in: app)
    try auditContrast(in: app)
  }

  @MainActor
  func testLaunchShowsTheThreeDestinationNativeShell() throws {
    let app = XCUIApplication()
    app.launchArguments.append("-DownTimedUseInMemoryStore")
    app.launch()

    XCTAssertTrue(element("dt.root", in: app).waitForExistence(timeout: 10))
    validateAdaptiveTabJourney(in: app)
  }

  @MainActor
  func testCanonicalPileSupportsAdaptiveNavigationSearchFilterAndSort() throws {
    defer { XCUIDevice.shared.orientation = .portrait }
    XCUIDevice.shared.orientation = .portrait

    let app = XCUIApplication()
    app.launchArguments.append("-DownTimedUseCanonicalPileFixture")
    app.launch()

    XCTAssertTrue(
      element("dt.screen.library", in: app).waitForExistence(timeout: 10),
      app.debugDescription
    )

    let sidebarPile = app.cells.containing(
      .any,
      identifier: "dt.library.source.pile"
    ).firstMatch
    let compactPile = element("dt.library.open-pile", in: app)
    let sourceDeadline = Date().addingTimeInterval(5)
    while !sidebarPile.exists, !compactPile.exists, Date() < sourceDeadline {
      RunLoop.current.run(until: Date().addingTimeInterval(0.05))
    }
    XCTAssertTrue(sidebarPile.exists || compactPile.exists, app.debugDescription)

    if sidebarPile.exists {
      XCTAssertTrue(sidebarPile.isHittable, app.debugDescription)
      XCTAssertTrue(
        sidebarPile.descendants(matching: .staticText)
          .matching(NSPredicate(format: "label == %@", "12"))
          .firstMatch.exists,
        "The iPad source row must expose the same canonical total as the Pile query."
      )
      sidebarPile.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    } else {
      XCTAssertTrue(compactPile.isHittable, app.debugDescription)
      XCTAssertTrue(
        String(describing: compactPile.value).contains("12"),
        "The compact Pile source must expose the canonical total."
      )
      compactPile.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    }

    XCTAssertTrue(
      element("dt.pile.screen", in: app).waitForExistence(timeout: 5),
      app.debugDescription
    )
    XCTAssertTrue(
      app.staticTexts["12 unfiled items"].waitForExistence(timeout: 5),
      app.debugDescription
    )

    let northbound = app.buttons.matching(
      NSPredicate(format: "label CONTAINS %@", "Northbound Static")
    ).firstMatch
    XCTAssertTrue(northbound.waitForExistence(timeout: 3), app.debugDescription)
    XCTAssertFalse((northbound.value as? String)?.isEmpty ?? true)
    captureScreenshot(named: "pile-canonical-adaptive", in: app)

    let filter = element("dt.pile.filter", in: app)
    XCTAssertTrue(filter.exists, app.debugDescription)
    XCTAssertTrue(filter.isHittable, app.debugDescription)
    XCTAssertEqual(filter.value as? String, "All content types")
    filter.tap()

    let bookFilter = app.buttons["Book"].firstMatch
    XCTAssertTrue(bookFilter.waitForExistence(timeout: 2), app.debugDescription)
    bookFilter.tap()
    XCTAssertTrue(
      app.staticTexts["3 matching unfiled items"].waitForExistence(timeout: 5),
      app.debugDescription
    )
    XCTAssertEqual(filter.value as? String, "Book")

    let searchFields = app.searchFields.matching(
      NSPredicate(format: "label == %@", "Search Pile")
    )
    XCTAssertEqual(
      searchFields.count,
      1,
      "The Pile must expose one visible native search field.\n\(app.debugDescription)"
    )
    XCTAssertEqual(
      app.buttons.matching(
        NSPredicate(format: "label BEGINSWITH %@", "Search")
      ).count,
      0,
      "Central Pile search must not collapse into a toolbar button."
    )
    let searchField = searchFields.firstMatch
    XCTAssertTrue(searchField.exists, app.debugDescription)
    XCTAssertTrue(searchField.isHittable, app.debugDescription)
    searchField.tap()
    searchField.typeText("Harbor")

    XCTAssertTrue(
      app.staticTexts["1 matching unfiled item"].waitForExistence(timeout: 5),
      app.debugDescription
    )
    XCTAssertTrue(
      app.buttons.matching(
        NSPredicate(format: "label CONTAINS %@", "Harbor of Paper Suns")
      ).firstMatch.exists,
      app.debugDescription
    )
    XCTAssertFalse(northbound.exists)

    let dismissSearchButtons = app.buttons.matching(
      NSPredicate(format: "label ==[c] %@ OR label ==[c] %@", "Close", "Cancel")
    )
    XCTAssertEqual(
      dismissSearchButtons.count,
      1,
      "Active native search must expose one unambiguous dismissal action.\n\(app.debugDescription)"
    )
    dismissSearchButtons.firstMatch.tap()
    XCTAssertTrue(searchField.exists, app.debugDescription)
    XCTAssertEqual(searchField.value as? String, "Search Pile")
    XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 2), app.debugDescription)
    XCTAssertTrue(
      app.staticTexts["3 matching unfiled items"].waitForExistence(timeout: 5),
      app.debugDescription
    )
    XCTAssertEqual(
      app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Search")).count,
      0,
      "Dismissing central Pile search must keep the native field without adding a button."
    )

    searchField.tap()
    searchField.typeText("Orchard")
    XCTAssertTrue(
      app.buttons.matching(
        NSPredicate(format: "label CONTAINS %@", "Orchard at Midnight")
      ).firstMatch.waitForExistence(timeout: 5),
      app.debugDescription
    )
    dismissSearchButtons.firstMatch.tap()
    XCTAssertTrue(searchField.exists, app.debugDescription)
    XCTAssertEqual(searchField.value as? String, "Search Pile")
    XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 2), app.debugDescription)
    XCTAssertTrue(
      app.staticTexts["3 matching unfiled items"].waitForExistence(timeout: 5),
      app.debugDescription
    )

    let sort = element("dt.pile.sort", in: app)
    XCTAssertTrue(sort.exists, app.debugDescription)
    XCTAssertTrue(sort.isHittable, app.debugDescription)
    XCTAssertEqual(sort.value as? String, "Manual Order")
    sort.tap()

    let descendingSort = app.buttons["Title, Z to A"].firstMatch
    XCTAssertTrue(descendingSort.waitForExistence(timeout: 2), app.debugDescription)
    descendingSort.tap()
    XCTAssertEqual(sort.value as? String, "Title, Z to A")

    try auditSemantics(in: app, allowedSystemSearchPrompt: "Search Pile")
    captureScreenshot(named: "pile-filtered-searched-sorted", in: app)
  }

  @MainActor
  func testCanonicalLibraryNativeSearchWorksAtAccessibilityXXXL() throws {
    let app = XCUIApplication()
    app.launchArguments.append(contentsOf: [
      "-DownTimedUseCanonicalPileFixture",
      "-UIPreferredContentSizeCategoryName",
      "UICTContentSizeCategoryAccessibilityXXXL",
    ])
    app.launch()

    XCTAssertTrue(
      element("dt.screen.library", in: app).waitForExistence(timeout: 10),
      app.debugDescription
    )

    let searchFields = app.searchFields.matching(
      NSPredicate(format: "label == %@", "Search Library")
    )
    XCTAssertEqual(
      searchFields.count,
      1,
      "Library must expose one visible native search field.\n\(app.debugDescription)"
    )
    XCTAssertEqual(
      app.buttons.matching(
        NSPredicate(format: "label BEGINSWITH %@", "Search")
      ).count,
      0,
      "Central Library search must not collapse into a toolbar button."
    )
    let searchField = searchFields.firstMatch
    XCTAssertTrue(searchField.exists, app.debugDescription)
    XCTAssertTrue(searchField.isHittable, app.debugDescription)
    captureScreenshot(named: "library-native-search-accessibility-xxxl", in: app)
    try auditSemantics(in: app, allowedSystemSearchPrompt: "Search Library")

    let gentleCard = app.buttons["Continue Northbound Static"]
    XCTAssertTrue(gentleCard.exists, app.debugDescription)
    let partialScrollStart = app.coordinate(
      withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75)
    )
    let partialScrollEnd = app.coordinate(
      withNormalizedOffset: CGVector(dx: 0.5, dy: 0.43)
    )
    partialScrollStart.press(forDuration: 0.05, thenDragTo: partialScrollEnd)
    captureScreenshot(named: "library-gentle-card-upper-accessibility-xxxl", in: app)

    app.swipeUp()
    captureScreenshot(named: "library-gentle-card-lower-accessibility-xxxl", in: app)

    let pilePreviewButtons = app.buttons.matching(
      NSPredicate(format: "identifier BEGINSWITH %@", "dt.library.pile-item.")
    )
    XCTAssertGreaterThanOrEqual(pilePreviewButtons.count, 3, app.debugDescription)
    for index in 0..<3 {
      XCTAssertGreaterThan(
        pilePreviewButtons.element(boundBy: index).frame.width,
        app.frame.width * 0.65,
        "Accessibility text sizes need full-width Pile preview rows, not narrow poster captions."
      )
    }

    app.swipeDown()
    app.swipeDown()

    searchField.tap()
    searchField.typeText("Northbound")
    XCTAssertTrue(
      app.buttons.matching(
        NSPredicate(format: "label CONTAINS %@", "Northbound Static")
      ).firstMatch.waitForExistence(timeout: 5),
      app.debugDescription
    )

    let dismissSearchButtons = app.buttons.matching(
      NSPredicate(format: "label ==[c] %@ OR label ==[c] %@", "Close", "Cancel")
    )
    XCTAssertEqual(
      dismissSearchButtons.count,
      1,
      "Active native search must expose one unambiguous dismissal action.\n\(app.debugDescription)"
    )
    dismissSearchButtons.firstMatch.tap()

    XCTAssertTrue(searchField.exists, app.debugDescription)
    XCTAssertEqual(searchField.value as? String, "Search Library")
    XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 2), app.debugDescription)
    XCTAssertTrue(
      app.staticTexts["Pick up gently"].waitForExistence(timeout: 5),
      app.debugDescription
    )
    XCTAssertFalse(app.staticTexts["Results"].exists, app.debugDescription)
    XCTAssertEqual(
      app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Search")).count,
      0,
      "Dismissing central search must keep the native field instead of adding a button."
    )

    searchField.tap()
    searchField.typeText("Harbor")
    XCTAssertTrue(
      app.buttons.matching(
        NSPredicate(format: "label CONTAINS %@", "Harbor of Paper Suns")
      ).firstMatch.waitForExistence(timeout: 5),
      app.debugDescription
    )
    dismissSearchButtons.firstMatch.tap()
    XCTAssertTrue(searchField.exists, app.debugDescription)
    XCTAssertEqual(searchField.value as? String, "Search Library")
    XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 2), app.debugDescription)
    XCTAssertTrue(
      app.staticTexts["Pick up gently"].waitForExistence(timeout: 5),
      app.debugDescription
    )
    XCTAssertFalse(app.staticTexts["Results"].exists, app.debugDescription)
  }

  @MainActor
  private func validateAdaptiveTabJourney(in app: XCUIApplication) {
    XCTAssertTrue(element("dt.tab.library", in: app).waitForExistence(timeout: 5))
    XCTAssertTrue(element("dt.screen.library", in: app).exists)
    for destination in RootDestination.allCases {
      let button = adaptiveTabButton(destination, in: app)
      XCTAssertTrue(button.exists, app.debugDescription)
      XCTAssertTrue(button.isHittable, app.debugDescription)
    }

    adaptiveTabButton(.enjoying, in: app).tap()

    XCTAssertTrue(element("dt.tab.enjoying", in: app).waitForExistence(timeout: 2))
    XCTAssertTrue(element("dt.screen.enjoying", in: app).waitForExistence(timeout: 2))

    adaptiveTabButton(.logbook, in: app).tap()

    XCTAssertTrue(element("dt.tab.logbook", in: app).waitForExistence(timeout: 2))
    XCTAssertTrue(element("dt.screen.logbook", in: app).waitForExistence(timeout: 2))
    XCTAssertFalse(element("dt.ipad.collection", in: app).exists)
  }

  @MainActor
  private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
    app.descendants(matching: .any).matching(identifier: identifier).firstMatch
  }

  @MainActor
  private func element(
    identifierPrefix: String,
    in app: XCUIApplication
  ) -> XCUIElement {
    app.descendants(matching: .any)
      .matching(NSPredicate(format: "identifier BEGINSWITH %@", identifierPrefix))
      .firstMatch
  }

  @MainActor
  private func captureScreenshot(named name: String, in app: XCUIApplication) {
    let attachment = XCTAttachment(screenshot: app.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }

  @MainActor
  private func assertContainsBrandLime(
    in element: XCUIElement,
    screenshot: XCUIScreenshot,
    screenFrame: CGRect,
    file: StaticString = #filePath,
    line: UInt = #line
  ) {
    let image = screenshot.image
    guard let cgImage = image.cgImage else {
      XCTFail("The simulator screenshot did not contain a CGImage.", file: file, line: line)
      return
    }

    let context = CIContext(options: [.workingColorSpace: NSNull()])
    let source = CIImage(cgImage: cgImage)
    let scaleX = CGFloat(cgImage.width) / screenFrame.width
    let scaleY = CGFloat(cgImage.height) / screenFrame.height
    let sampleFrame = element.frame.insetBy(dx: 4, dy: 4)
    var matchingSamples = 0

    for xStep in 1...9 {
      for yStep in 1...3 {
        let x = sampleFrame.minX + sampleFrame.width * CGFloat(xStep) / 10
        let y = sampleFrame.minY + sampleFrame.height * CGFloat(yStep) / 4
        var rgba = [UInt8](repeating: 0, count: 4)
        context.render(
          source,
          toBitmap: &rgba,
          rowBytes: 4,
          bounds: CGRect(
            x: floor(x * scaleX),
            y: floor(CGFloat(cgImage.height) - y * scaleY),
            width: 1,
            height: 1
          ),
          format: .RGBA8,
          colorSpace: CGColorSpaceCreateDeviceRGB()
        )
        if abs(Int(rgba[0]) - 198) <= 18,
          abs(Int(rgba[1]) - 255) <= 18,
          abs(Int(rgba[2]) - 36) <= 18
        {
          matchingSamples += 1
        }
      }
    }

    XCTAssertGreaterThan(
      matchingSamples,
      0,
      "The primary empty-library action did not render the approved #C6FF24 lime.",
      file: file,
      line: line
    )
  }

  @MainActor
  private func auditContrast(in app: XCUIApplication) throws {
    try app.performAccessibilityAudit(for: .contrast) { issue in
      let element = issue.element
      print(
        "DownTimed contrast issue: label=\(element?.label ?? "nil") "
          + "identifier=\(element?.identifier ?? "nil") "
          + "frame=\(String(describing: element?.frame)) "
          + "details=\(issue.detailedDescription)"
      )
      return false
    }
  }

  @MainActor
  private func auditSemantics(
    in app: XCUIApplication,
    allowedSystemSearchPrompt: String?
  ) throws {
    try app.performAccessibilityAudit(
      for: [
        .elementDetection,
        .hitRegion,
        .sufficientElementDescription,
        .textClipped,
        .trait,
      ]
    ) { issue in
      guard let allowedSystemSearchPrompt else { return false }

      let handledSystemSearchFalsePositive =
        issue.auditType == .textClipped
        && issue.element?.elementType == .searchField
        && issue.element?.label == allowedSystemSearchPrompt
        && issue.detailedDescription
          == "Text of this UISearchBarTextField may be clipped at larger Dynamic Type sizes."

      if handledSystemSearchFalsePositive {
        print(
          "Handled verified native search audit false positive: "
            + "prompt=\(allowedSystemSearchPrompt) "
            + "details=\(issue.detailedDescription)"
        )
      }

      return handledSystemSearchFalsePositive
    }
  }

  @MainActor
  private func openRoot(_ tab: RootDestination, in app: XCUIApplication) {
    let destination = adaptiveTabButton(tab, in: app)
    XCTAssertTrue(destination.waitForExistence(timeout: 5), app.debugDescription)
    destination.tap()
    XCTAssertTrue(
      element("dt.screen.\(tab.rawValue)", in: app).waitForExistence(timeout: 2)
    )
  }

  @MainActor
  private func adaptiveTabButton(
    _ destination: RootDestination,
    in app: XCUIApplication
  ) -> XCUIElement {
    let identifiedButton = app.buttons.matching(
      identifier: "dt.tab.\(destination.rawValue)"
    ).firstMatch
    if identifiedButton.exists {
      return identifiedButton
    }
    return app.tabBars.buttons[destination.title]
  }
}

private enum RootDestination: String, CaseIterable {
  case library
  case enjoying
  case logbook

  var title: String {
    switch self {
    case .library: "Library"
    case .enjoying: "Enjoying"
    case .logbook: "Logbook"
    }
  }
}
