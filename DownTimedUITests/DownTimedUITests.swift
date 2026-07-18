import CoreImage
import UIKit
import XCTest

final class DownTimedUITests: XCTestCase {
  override func setUpWithError() throws {
    continueAfterFailure = false
  }

  @MainActor
  private func application(
    contentSizeCategory: String = "UICTContentSizeCategoryL",
    usesRightToLeftLayout: Bool = false
  ) -> XCUIApplication {
    let app = XCUIApplication()
    addTeardownBlock {
      app.terminate()
    }
    let rightToLeftValue = usesRightToLeftLayout ? "YES" : "NO"
    app.launchArguments += [
      "-UIPreferredContentSizeCategoryName",
      contentSizeCategory,
      "-AppleTextDirection",
      rightToLeftValue,
      "-NSForceRightToLeftWritingDirection",
      rightToLeftValue,
    ]
    return app
  }

  @MainActor
  func testEmptyLibraryHasOneEnabledAddItemActionThatOpensCapture() throws {
    let app = application()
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
    try auditContrast(in: app)
    try auditSemantics(in: app, allowedSystemSearchPrompt: nil)

    addItemButton.tap()

    XCTAssertTrue(
      element("dt.capture.title", in: app).waitForExistence(timeout: 2),
      app.debugDescription
    )
    let cancelButton = element("dt.capture.cancel", in: app)
    let saveButton = element("dt.capture.save", in: app)
    XCTAssertTrue(cancelButton.exists, app.debugDescription)
    XCTAssertTrue(cancelButton.isHittable, app.debugDescription)
    XCTAssertTrue(saveButton.exists, app.debugDescription)
    XCTAssertGreaterThan(cancelButton.frame.width, 100, app.debugDescription)
    XCTAssertGreaterThan(saveButton.frame.width, 100, app.debugDescription)
    XCTAssertFalse(cancelButton.frame.intersects(saveButton.frame), app.debugDescription)
    captureScreenshot(named: "capture-empty-accessibility-xxxl", in: app)
  }

  @MainActor
  func testEmptyLibraryRemainsUsableAtAccessibilityXXXL() {
    let app = application(
      contentSizeCategory: "UICTContentSizeCategoryAccessibilityXXXL"
    )
    app.launchArguments.append("-DownTimedUseInMemoryStore")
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
    let app = application()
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
    XCTAssertEqual(
      titleField.label,
      "Title",
      "The title field must keep its input purpose after entered text replaces its prompt."
    )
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
    let rootActions = RootDestination.allCases.map {
      adaptiveTabButton($0, in: app)
    }
    let tabDeadline = Date().addingTimeInterval(2)
    while !rootActions.allSatisfy(\.isHittable), Date() < tabDeadline {
      RunLoop.current.run(until: Date().addingTimeInterval(0.05))
    }
    let identifiedRootButtons = app.buttons.matching(
      NSPredicate(format: "identifier BEGINSWITH %@", "dt.tab.")
    )
    let rootIdentifiers = Set(
      (0..<identifiedRootButtons.count).map {
        identifiedRootButtons.element(boundBy: $0).identifier
      }
    )
    XCTAssertEqual(
      rootIdentifiers,
      Set(RootDestination.allCases.map { "dt.tab.\($0.rawValue)" }),
      app.debugDescription
    )
    for rootAction in rootActions {
      XCTAssertTrue(rootAction.exists, app.debugDescription)
      XCTAssertTrue(rootAction.isHittable, app.debugDescription)
    }
    captureScreenshot(named: "05-logbook", in: app)
    try auditContrast(in: app)
  }

  @MainActor
  func testLaunchShowsTheThreeDestinationNativeShell() throws {
    let app = application()
    app.launchArguments.append("-DownTimedUseInMemoryStore")
    app.launch()

    XCTAssertTrue(element("dt.root", in: app).waitForExistence(timeout: 10))
    validateAdaptiveTabJourney(in: app)
  }

  @MainActor
  func testLongPseudolocalizedLibraryRemainsUsableAtAccessibilityXXXL() throws {
    let app = application(
      contentSizeCategory: "UICTContentSizeCategoryAccessibilityXXXL"
    )
    app.launchArguments.append(contentsOf: [
      "-DownTimedUseCanonicalPileFixture",
      "-DownTimedUseLongPseudolocalization",
    ])
    app.launch()

    XCTAssertTrue(
      element("dt.screen.library", in: app).waitForExistence(timeout: 10),
      app.debugDescription
    )

    let sidebarLibrary = app.cells.matching(identifier: "dt.tab.library").firstMatch
    if sidebarLibrary.exists {
      let toggleSidebar = app.buttons["Toggle sidebar"]
      XCTAssertTrue(toggleSidebar.exists, app.debugDescription)
      toggleSidebar.tap()
      XCTAssertTrue(sidebarLibrary.waitForNonExistence(timeout: 2), app.debugDescription)
    }

    let rootActions = RootDestination.allCases.map {
      adaptiveTabButton($0, in: app)
    }
    XCTAssertEqual(rootActions.first?.label, "Library Library")
    for rootAction in rootActions {
      XCTAssertTrue(rootAction.exists, app.debugDescription)
      XCTAssertTrue(rootAction.isHittable, app.debugDescription)
    }
    XCTAssertFalse(
      app.buttons["Next Page"].exists,
      "All three primary destinations must remain directly visible.\n\(app.debugDescription)"
    )
    assertNoUnresolvedLocalizationFormatTokens(in: app)
    try auditSemantics(
      in: app,
      allowedSystemSearchPrompt: "Search Library Search Library"
    )
    captureScreenshot(named: "library-long-pseudo-accessibility-xxxl", in: app)

    let openPile = element("dt.library.open-pile", in: app)
    for _ in 0..<8 where !openPile.exists {
      app.swipeUp()
    }
    XCTAssertTrue(openPile.waitForExistence(timeout: 3), app.debugDescription)
    scrollFullyAboveTabBar(openPile, in: app)
    openPile.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()

    XCTAssertTrue(
      element("dt.pile.screen", in: app).waitForExistence(timeout: 5),
      app.debugDescription
    )
    assertNoUnresolvedLocalizationFormatTokens(in: app)
    try auditSemantics(
      in: app,
      allowedSystemSearchPrompt: "Search Pile Search Pile"
    )
    captureScreenshot(named: "pile-long-pseudo-accessibility-xxxl", in: app)
  }

  @MainActor
  func testCanonicalLibraryMirrorsSemanticOrderInRTL() {
    defer { XCUIDevice.shared.orientation = .portrait }
    XCUIDevice.shared.orientation = .portrait

    let app = application(usesRightToLeftLayout: true)
    app.launchArguments.append("-DownTimedUseCanonicalPileFixture")
    app.launch()

    XCTAssertTrue(
      element("dt.screen.library", in: app).waitForExistence(timeout: 10),
      app.debugDescription
    )

    let addItem = element("dt.action.add-item.toolbar", in: app)
    XCTAssertTrue(addItem.waitForExistence(timeout: 5), app.debugDescription)
    XCTAssertTrue(addItem.isHittable, app.debugDescription)
    XCTAssertLessThan(addItem.frame.midX, app.frame.midX)

    let library = adaptiveTabButton(.library, in: app)
    let enjoying = adaptiveTabButton(.enjoying, in: app)
    let logbook = adaptiveTabButton(.logbook, in: app)
    for rootAction in [library, enjoying, logbook] {
      XCTAssertTrue(rootAction.exists, app.debugDescription)
      XCTAssertTrue(rootAction.isHittable, app.debugDescription)
    }
    XCTAssertGreaterThan(library.frame.midX, enjoying.frame.midX)
    XCTAssertGreaterThan(enjoying.frame.midX, logbook.frame.midX)

    let northbound = element(
      "dt.library.pile-item.00000000-0000-0000-0000-000000000102",
      in: app
    )
    let harbor = element(
      "dt.library.pile-item.00000000-0000-0000-0000-000000000101",
      in: app
    )
    let mosslight = element(
      "dt.library.pile-item.00000000-0000-0000-0000-000000000103",
      in: app
    )
    for pileItem in [northbound, harbor, mosslight] {
      XCTAssertTrue(pileItem.waitForExistence(timeout: 5), app.debugDescription)
    }
    XCTAssertGreaterThan(northbound.frame.midX, harbor.frame.midX)
    XCTAssertGreaterThan(harbor.frame.midX, mosslight.frame.midX)

    captureScreenshot(named: "library-rtl", in: app)

    let openPile = element("dt.library.open-pile", in: app)
    XCTAssertTrue(openPile.waitForExistence(timeout: 5), app.debugDescription)
    openPile.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    XCTAssertTrue(
      element("dt.pile.screen", in: app).waitForExistence(timeout: 5),
      app.debugDescription
    )
  }

  @MainActor
  func testCanonicalLibraryHomeActionsDispatchAcrossAdaptiveNavigation() {
    let app = application()
    app.launchArguments.append("-DownTimedUseCanonicalPileFixture")
    app.launch()

    XCTAssertTrue(
      element("dt.screen.library", in: app).waitForExistence(timeout: 10),
      app.debugDescription
    )
    let addItem = element("dt.action.add-item.toolbar", in: app)
    XCTAssertTrue(addItem.waitForExistence(timeout: 5), app.debugDescription)
    XCTAssertGreaterThan(addItem.frame.midX, app.frame.midX)

    let library = adaptiveTabButton(.library, in: app)
    let enjoying = adaptiveTabButton(.enjoying, in: app)
    let logbook = adaptiveTabButton(.logbook, in: app)
    XCTAssertLessThan(library.frame.midX, enjoying.frame.midX)
    XCTAssertLessThan(enjoying.frame.midX, logbook.frame.midX)
    let usesSplitNavigation = element("dt.library.split-root", in: app).exists

    let openPile = element("dt.library.open-pile", in: app)
    XCTAssertTrue(openPile.waitForExistence(timeout: 5), app.debugDescription)
    XCTAssertTrue(openPile.isHittable, app.debugDescription)
    openPile.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()

    XCTAssertTrue(
      element("dt.pile.screen", in: app).waitForExistence(timeout: 5),
      app.debugDescription
    )

    if usesSplitNavigation {
      let sidebarHome = app.cells.containing(
        .any,
        identifier: "dt.library.source.home"
      ).firstMatch
      XCTAssertTrue(sidebarHome.waitForExistence(timeout: 5), app.debugDescription)
      XCTAssertTrue(sidebarHome.isHittable, app.debugDescription)
      sidebarHome.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    } else {
      let libraryBackButton = app.navigationBars["Pile"].buttons["Library"]
      XCTAssertTrue(libraryBackButton.waitForExistence(timeout: 5), app.debugDescription)
      XCTAssertTrue(libraryBackButton.isHittable, app.debugDescription)
      libraryBackButton.tap()
    }

    let gentleCard = app.buttons["Continue Northbound Static"]
    XCTAssertTrue(gentleCard.waitForExistence(timeout: 5), app.debugDescription)
    XCTAssertTrue(gentleCard.isHittable, app.debugDescription)
    gentleCard.tap()

    XCTAssertTrue(
      element(identifierPrefix: "dt.detail.session.", in: app)
        .waitForExistence(timeout: 5),
      app.debugDescription
    )
  }

  @MainActor
  func testLibrarySidebarSelectionsMeetContrastInCurrentAppearance() throws {
    let app = application()
    app.launchArguments.append("-DownTimedUseCanonicalPileFixture")
    app.launch()

    XCTAssertTrue(
      element("dt.screen.library", in: app).waitForExistence(timeout: 10),
      app.debugDescription
    )
    guard element("dt.library.split-root", in: app).exists else { return }

    let pile = app.cells.containing(
      .any,
      identifier: "dt.library.source.pile"
    ).firstMatch
    XCTAssertTrue(pile.waitForExistence(timeout: 5), app.debugDescription)
    XCTAssertTrue(pile.isHittable, app.debugDescription)
    pile.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    XCTAssertTrue(
      element("dt.pile.screen", in: app).waitForExistence(timeout: 5),
      app.debugDescription
    )
    assertSelectedSourceRowContrast(pile)

    let listIdentifier =
      "dt.library.source.list.00000000-0000-0000-0000-000000000311"
    let list = app.cells.containing(.any, identifier: listIdentifier).firstMatch
    XCTAssertTrue(list.waitForExistence(timeout: 5), app.debugDescription)
    XCTAssertTrue(list.isHittable, app.debugDescription)
    list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    XCTAssertTrue(element(listIdentifier, in: app).exists, app.debugDescription)
    assertSelectedSourceRowContrast(list)

    let home = app.cells.containing(
      .any,
      identifier: "dt.library.source.home"
    ).firstMatch
    XCTAssertTrue(home.waitForExistence(timeout: 5), app.debugDescription)
    XCTAssertTrue(home.isHittable, app.debugDescription)
    home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    XCTAssertTrue(
      element("dt.screen.library", in: app).waitForExistence(timeout: 5),
      app.debugDescription
    )
    assertSelectedSourceRowContrast(home)
  }

  @MainActor
  func testCanonicalPileSupportsAdaptiveNavigationSearchFilterAndSort() throws {
    defer { XCUIDevice.shared.orientation = .portrait }
    XCUIDevice.shared.orientation = .portrait

    let app = application()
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
    let compactPile = app.buttons.matching(
      identifier: "dt.library.open-pile"
    ).firstMatch

    if element("dt.library.split-root", in: app).exists {
      XCTAssertTrue(
        sidebarPile.wait(for: \.isHittable, toEqual: true, timeout: 5),
        app.debugDescription
      )
      XCTAssertEqual(
        element("dt.library.source.pile", in: app).value as? String,
        "12 unfiled items",
        "The iPad source row must expose the same canonical total as the Pile query."
      )
      sidebarPile.tap()
    } else {
      XCTAssertTrue(
        compactPile.wait(for: \.isHittable, toEqual: true, timeout: 5),
        app.debugDescription
      )
      XCTAssertTrue(
        String(describing: compactPile.value).contains("12"),
        "The compact Pile source must expose the canonical total."
      )
      compactPile.tap()
    }

    XCTAssertTrue(
      element("dt.pile.screen", in: app).waitForExistence(timeout: 5),
      app.debugDescription
    )
    XCTAssertTrue(
      app.staticTexts["12 unfiled items"].waitForExistence(timeout: 5),
      app.debugDescription
    )

    let reviewFilingBehavior = element("dt.pile.review-filing-behavior", in: app)
    for _ in 0..<12 where !reviewFilingBehavior.isHittable {
      app.swipeUp()
    }
    XCTAssertTrue(
      reviewFilingBehavior.wait(for: \.isHittable, toEqual: true, timeout: 3),
      app.debugDescription
    )
    XCTAssertGreaterThanOrEqual(
      reviewFilingBehavior.frame.height,
      44,
      "The Review action needs a full 44-point touch target."
    )

    let northbound = app.buttons.matching(
      NSPredicate(format: "label CONTAINS %@", "Northbound Static")
    ).firstMatch
    for _ in 0..<12 where !northbound.isHittable {
      app.swipeDown()
    }
    XCTAssertTrue(
      northbound.wait(for: \.isHittable, toEqual: true, timeout: 3),
      app.debugDescription
    )
    XCTAssertFalse((northbound.value as? String)?.isEmpty ?? true)
    captureScreenshot(named: "pile-canonical-adaptive", in: app)

    let filter = element("dt.pile.filter", in: app)
    for _ in 0..<12 where !filter.isHittable {
      app.swipeDown()
    }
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
    for _ in 0..<6 where searchFields.count == 0 {
      app.swipeDown()
    }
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

    dismissActiveNativeSearch(
      searchField,
      prompt: "Search Pile",
      in: app
    )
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
    dismissActiveNativeSearch(
      searchField,
      prompt: "Search Pile",
      in: app
    )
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

    scrollFullyAboveTabBar(reviewFilingBehavior, in: app)
    try auditSemantics(in: app, allowedSystemSearchPrompt: "Search Pile")
    captureScreenshot(named: "pile-filtered-searched-sorted", in: app)
  }

  @MainActor
  func testCanonicalLibraryNativeSearchWorksAtAccessibilityXXXL() throws {
    let app = application(
      contentSizeCategory: "UICTContentSizeCategoryAccessibilityXXXL"
    )
    app.launchArguments.append("-DownTimedUseCanonicalPileFixture")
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

    dismissActiveNativeSearch(
      searchField,
      prompt: "Search Library",
      in: app
    )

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
    dismissActiveNativeSearch(
      searchField,
      prompt: "Search Library",
      in: app
    )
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
  private func dismissActiveNativeSearch(
    _ searchField: XCUIElement,
    prompt: String,
    in app: XCUIApplication,
    file: StaticString = #filePath,
    line: UInt = #line
  ) {
    let dismissButtons = app.buttons.matching(
      NSPredicate(format: "label ==[c] %@ OR label ==[c] %@", "Cancel", "Close")
    )

    if dismissButtons.firstMatch.exists {
      XCTAssertEqual(
        dismissButtons.count,
        1,
        "Compact native search must expose one dismiss action.\n\(app.debugDescription)",
        file: file,
        line: line
      )
      dismissButtons.firstMatch.tap()
    } else {
      let clearText = app.buttons["Clear text"].firstMatch
      XCTAssertTrue(
        clearText.waitForExistence(timeout: 2),
        "Regular-width native search must expose Clear text.\n\(app.debugDescription)",
        file: file,
        line: line
      )
      clearText.tap()
      if !app.keyboards.firstMatch.waitForNonExistence(timeout: 1) {
        searchField.typeText("\n")
      }
    }

    XCTAssertTrue(searchField.exists, app.debugDescription, file: file, line: line)
    XCTAssertEqual(
      searchField.value as? String,
      prompt,
      file: file,
      line: line
    )
    XCTAssertTrue(
      app.keyboards.firstMatch.waitForNonExistence(timeout: 2),
      app.debugDescription,
      file: file,
      line: line
    )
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
  private func assertNoUnresolvedLocalizationFormatTokens(
    in app: XCUIApplication,
    file: StaticString = #filePath,
    line: UInt = #line
  ) {
    let hierarchy = app.debugDescription
    for token in ["%#@", "#@value@", "$lld", "$ld", "$@"] {
      XCTAssertFalse(
        hierarchy.contains(token),
        "Visible localization exposed unresolved token \(token).\n\(hierarchy)",
        file: file,
        line: line
      )
    }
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
  private func assertSelectedSourceRowContrast(
    _ element: XCUIElement,
    file: StaticString = #filePath,
    line: UInt = #line
  ) {
    let image = element.screenshot().image
    guard let cgImage = image.cgImage else {
      XCTFail("The selected source screenshot did not contain a CGImage.", file: file, line: line)
      return
    }

    let width = cgImage.width
    let height = cgImage.height
    let rowBytes = width * 4
    var rgba = [UInt8](repeating: 0, count: rowBytes * height)
    CIContext(options: [.workingColorSpace: NSNull()]).render(
      CIImage(cgImage: cgImage),
      toBitmap: &rgba,
      rowBytes: rowBytes,
      bounds: CGRect(x: 0, y: 0, width: width, height: height),
      format: .RGBA8,
      colorSpace: CGColorSpaceCreateDeviceRGB()
    )

    let xInset = max(width / 20, 1)
    let yInset = max(height / 5, 1)
    var limeSamples = 0
    var passingForegroundSamples = 0
    let lime = (red: UInt8(198), green: UInt8(255), blue: UInt8(36))
    let limeLuminance = relativeLuminance(
      red: lime.red,
      green: lime.green,
      blue: lime.blue
    )

    for y in yInset..<(height - yInset) {
      for x in xInset..<(width - xInset) {
        let offset = y * rowBytes + x * 4
        let red = rgba[offset]
        let green = rgba[offset + 1]
        let blue = rgba[offset + 2]
        if abs(Int(red) - Int(lime.red)) <= 18,
          abs(Int(green) - Int(lime.green)) <= 18,
          abs(Int(blue) - Int(lime.blue)) <= 18
        {
          limeSamples += 1
          continue
        }

        let foregroundLuminance = relativeLuminance(red: red, green: green, blue: blue)
        let ratio = (limeLuminance + 0.05) / (foregroundLuminance + 0.05)
        if max(red, green, blue) <= 96, ratio >= 4.5 {
          passingForegroundSamples += 1
        }
      }
    }

    XCTAssertGreaterThan(
      limeSamples,
      100,
      "The selected source row did not render the approved #C6FF24 background.",
      file: file,
      line: line
    )
    XCTAssertGreaterThan(
      passingForegroundSamples,
      20,
      "The selected source row lacked visible foreground pixels meeting 4.5:1 contrast.",
      file: file,
      line: line
    )
  }

  private func relativeLuminance(red: UInt8, green: UInt8, blue: UInt8) -> Double {
    func linear(_ component: UInt8) -> Double {
      let value = Double(component) / 255
      return value <= 0.04045
        ? value / 12.92
        : pow((value + 0.055) / 1.055, 2.4)
    }

    return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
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
      let element = issue.element
      print(
        "DownTimed semantics issue: type=\(String(describing: issue.auditType)) "
          + "label=\(element?.label ?? "nil") "
          + "identifier=\(element?.identifier ?? "nil") "
          + "elementType=\(String(describing: element?.elementType)) "
          + "frame=\(String(describing: element?.frame)) "
          + "details=\(issue.detailedDescription)"
      )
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
  private func scrollFullyAboveTabBar(
    _ element: XCUIElement,
    in app: XCUIApplication,
    file: StaticString = #filePath,
    line: UInt = #line
  ) {
    let tabBar = app.tabBars.firstMatch
    for _ in 0..<8 {
      let isAboveTabBar = !tabBar.exists || element.frame.maxY < tabBar.frame.minY
      if element.isHittable && isAboveTabBar { return }
      app.swipeUp()
    }
    XCTFail(
      "Expected \(element) to be fully visible above the tab bar.\n\(app.debugDescription)",
      file: file,
      line: line
    )
  }

  @MainActor
  private func adaptiveTabButton(
    _ destination: RootDestination,
    in app: XCUIApplication
  ) -> XCUIElement {
    let identifier = "dt.tab.\(destination.rawValue)"
    let identifiedButton = app.buttons.matching(identifier: identifier).firstMatch
    if identifiedButton.exists {
      return identifiedButton
    }
    let identifiedCell = app.cells.matching(identifier: identifier).firstMatch
    if identifiedCell.exists {
      return identifiedCell
    }
    return app.tabBars.buttons.matching(
      NSPredicate(format: "label BEGINSWITH[c] %@", destination.title)
    ).firstMatch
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
