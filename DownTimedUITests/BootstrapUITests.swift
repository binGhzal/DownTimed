import XCTest

final class BootstrapUITests: XCTestCase {
  override func setUpWithError() throws {
    continueAfterFailure = false
  }

  @MainActor
  func testRequiredOnboardingRecordsPrivateICloudPreferenceAndOpensLibrary() throws {
    let app = try launch(scenario: .requiredOnboarding)

    try assertOnboardingStep(
      heading: "Welcome to DownTimed",
      in: app
    )
    XCTAssertTrue(
      staticText(
        "Everything works from your local library first. No DownTimed account, household space, public profile, or social feed is required.",
        in: app
      ).exists,
      app.debugDescription
    )
    XCTAssertTrue(app.staticTexts["No sign-in is required."].exists, app.debugDescription)

    let continueButton = element("dt.onboarding.continue", in: app)
    XCTAssertTrue(continueButton.exists, app.debugDescription)
    XCTAssertTrue(continueButton.isHittable, app.debugDescription)
    continueButton.tap()

    try assertOnboardingStep(
      heading: "Private iCloud preference",
      in: app
    )
    XCTAssertTrue(app.staticTexts["Private iCloud"].exists, app.debugDescription)
    XCTAssertTrue(
      staticText(
        "This choice records your preference. It does not enable sync. This build keeps your library on this device only.",
        in: app
      ).exists,
      app.debugDescription
    )
    XCTAssertTrue(app.staticTexts["Preference only"].exists, app.debugDescription)
    XCTAssertTrue(
      app.staticTexts["No data is uploaded or synchronized by this build."].exists,
      app.debugDescription
    )
    XCTAssertTrue(
      app.staticTexts["Current behavior · This device only"].exists,
      app.debugDescription
    )
    XCTAssertFalse(
      app.staticTexts["Available · Ready to use privately"].exists,
      app.debugDescription
    )
    XCTAssertTrue(element("dt.onboarding.device-only", in: app).exists, app.debugDescription)

    let keepSyncOn = element("dt.onboarding.keep-sync", in: app)
    XCTAssertTrue(keepSyncOn.exists, app.debugDescription)
    XCTAssertEqual(keepSyncOn.label, "Remember Private iCloud Preference")
    XCTAssertTrue(keepSyncOn.isHittable, app.debugDescription)
    keepSyncOn.tap()

    assertReadyThreeRootLibrary(in: app)
  }

  @MainActor
  func testLargestTextOnboardingResetsScrollAndKeepsChoicesReadable() throws {
    let app = try launch(
      scenario: .requiredOnboarding,
      contentSizeCategory: "UICTContentSizeCategoryAccessibilityXXXL"
    )
    try assertOnboardingStep(heading: "Welcome to DownTimed", in: app)

    let continueButton = element("dt.onboarding.continue", in: app)
    scrollToHittable(continueButton, in: app)
    continueButton.tap()

    let cloudHeading = app.staticTexts["Private iCloud preference"]
    XCTAssertTrue(cloudHeading.waitForExistence(timeout: 5), app.debugDescription)
    XCTAssertTrue(
      cloudHeading.isHittable,
      "The next onboarding step must open at its heading, not retain the prior bottom offset.\n"
        + app.debugDescription
    )
    try auditBootstrapState(in: app)

    let deviceOnly = element("dt.onboarding.device-only", in: app)
    let keepPrivateCloud = element("dt.onboarding.keep-sync", in: app)
    scrollToHittable(deviceOnly, in: app)
    let minimumChoiceWidth = min(app.windows.firstMatch.frame.width - 48, 840) - 2
    XCTAssertGreaterThanOrEqual(deviceOnly.frame.width, minimumChoiceWidth)
    scrollToHittable(keepPrivateCloud, in: app)
    XCTAssertGreaterThanOrEqual(keepPrivateCloud.frame.width, minimumChoiceWidth)
  }

  @MainActor
  func testReceiptRepairReplaysDisclosureBeforeOpeningLibrary() throws {
    let app = try launch(scenario: .receiptRepair)

    try assertOnboardingStep(
      heading: "Review Your Privacy Choice",
      in: app
    )
    XCTAssertTrue(
      element("dt.onboarding.repair-notice", in: app).exists,
      app.debugDescription
    )
    XCTAssertTrue(
      app.staticTexts["Your Library Stays Closed"].exists,
      app.debugDescription
    )
    XCTAssertTrue(
      staticText(
        "DownTimed replaces only the receipt shown by this repair flow. If those saved bytes changed, repair stops. Your library stays untouched until the new receipt is verified.",
        in: app
      ).exists,
      app.debugDescription
    )

    let continueButton = element("dt.onboarding.continue", in: app)
    scrollToHittable(continueButton, in: app)
    continueButton.tap()

    try assertOnboardingStep(
      heading: "Private iCloud preference",
      in: app
    )
    let keepPrivateCloud = element("dt.onboarding.keep-sync", in: app)
    scrollToHittable(keepPrivateCloud, in: app)
    keepPrivateCloud.tap()

    assertReadyThreeRootLibrary(in: app)
  }

  @MainActor
  func testLegacyReviewCanCancelKeepClosedReviewAgainAndConfirmDeletion() throws {
    let app = try launch(scenario: .legacyReview)

    try assertBootstrapState(
      heading: "Prerelease Library Found",
      in: app
    )
    XCTAssertTrue(
      app.staticTexts["Reviewed library file, DownTimedLocal.store"].exists,
      app.debugDescription
    )

    let deleteButton = element("dt.store.legacy.delete", in: app)
    XCTAssertTrue(deleteButton.exists, app.debugDescription)
    XCTAssertTrue(deleteButton.isHittable, app.debugDescription)
    deleteButton.tap()

    XCTAssertTrue(
      app.staticTexts["Delete the reviewed prerelease library?"]
        .waitForExistence(timeout: 2),
      app.debugDescription
    )
    let deletionConfirmation = app.sheets["Delete the reviewed prerelease library?"]
    XCTAssertTrue(deletionConfirmation.exists, app.debugDescription)
    let cancelDeletion = deletionConfirmation.buttons["Keep Library Closed"]
    XCTAssertTrue(cancelDeletion.exists, app.debugDescription)
    XCTAssertTrue(cancelDeletion.isHittable, app.debugDescription)
    cancelDeletion.tap()

    try assertBootstrapState(
      heading: "Prerelease Library Found",
      in: app
    )
    let keepClosed = element("dt.store.legacy.keep-closed", in: app)
    XCTAssertTrue(keepClosed.exists, app.debugDescription)
    XCTAssertTrue(keepClosed.isHittable, app.debugDescription)
    keepClosed.tap()

    try assertBootstrapState(
      heading: "Library Kept Closed",
      in: app
    )
    XCTAssertTrue(
      app.staticTexts["Unchanged library file, DownTimedLocal.store"].exists,
      app.debugDescription
    )
    XCTAssertTrue(
      app.staticTexts[
        "The reviewed prerelease library remains unchanged. DownTimed will not open or replace it."
      ].exists,
      app.debugDescription
    )

    let reviewAgain = element("dt.store.legacy.review-again", in: app)
    XCTAssertTrue(reviewAgain.exists, app.debugDescription)
    XCTAssertTrue(reviewAgain.isHittable, app.debugDescription)
    reviewAgain.tap()

    try assertBootstrapState(
      heading: "Prerelease Library Found",
      in: app
    )
    XCTAssertTrue(
      app.staticTexts["Reviewed library file, DownTimedLocal.store"].exists,
      app.debugDescription
    )

    deleteButton.tap()
    XCTAssertTrue(
      app.staticTexts["Delete the reviewed prerelease library?"]
        .waitForExistence(timeout: 2),
      app.debugDescription
    )
    let confirmedDeletion = app.sheets["Delete the reviewed prerelease library?"]
      .buttons["Delete Reviewed Test Library"]
    XCTAssertTrue(confirmedDeletion.exists, app.debugDescription)
    XCTAssertTrue(confirmedDeletion.isHittable, app.debugDescription)
    confirmedDeletion.tap()

    assertReadyThreeRootLibrary(in: app)
  }

  @MainActor
  func testProtectedDataRetryOpensReadyLibrary() throws {
    let app = try launch(scenario: .protectedData)

    try assertBootstrapState(
      heading: "DownTimed is Locked",
      in: app
    )
    XCTAssertTrue(
      app.staticTexts[
        "Unlock this device to open your private library. Nothing has been erased, corrupted, or signed out."
      ].exists,
      app.debugDescription
    )

    let retry = element("dt.store.protected.retry", in: app)
    XCTAssertTrue(retry.exists, app.debugDescription)
    XCTAssertTrue(retry.isHittable, app.debugDescription)
    retry.tap()

    assertReadyThreeRootLibrary(in: app)
  }

  @MainActor
  func testVerifiedMigrationRecoveryCanCancelDiscardThenAdopt() throws {
    let app = try launch(scenario: .verifiedMigrationRecovery)

    try assertBootstrapState(
      heading: "Library Update Needs Attention",
      in: app
    )
    XCTAssertTrue(
      app.staticTexts["A complete update was verified but not yet made active."].exists,
      app.debugDescription
    )

    let discard = element("dt.store.migration.discard", in: app)
    XCTAssertTrue(discard.exists, app.debugDescription)
    XCTAssertTrue(discard.isHittable, app.debugDescription)
    discard.tap()

    XCTAssertTrue(
      app.staticTexts["Discard the interrupted update?"]
        .waitForExistence(timeout: 2),
      app.debugDescription
    )
    let discardConfirmation = app.sheets["Discard the interrupted update?"]
    XCTAssertTrue(discardConfirmation.exists, app.debugDescription)
    let cancelDiscard = discardConfirmation.buttons["Keep Library Closed"]
    XCTAssertTrue(cancelDiscard.exists, app.debugDescription)
    XCTAssertTrue(cancelDiscard.isHittable, app.debugDescription)
    cancelDiscard.tap()

    try assertBootstrapState(
      heading: "Library Update Needs Attention",
      in: app
    )
    let adopt = element("dt.store.migration.adopt", in: app)
    XCTAssertTrue(adopt.exists, app.debugDescription)
    XCTAssertTrue(adopt.isHittable, app.debugDescription)
    adopt.tap()

    assertReadyThreeRootLibrary(in: app)
  }

  @MainActor
  func testVerifiedMigrationRecoveryCanConfirmDiscardThenMigrate() throws {
    let app = try launch(scenario: .verifiedMigrationRecovery)

    try assertBootstrapState(
      heading: "Library Update Needs Attention",
      in: app
    )
    let discard = element("dt.store.migration.discard", in: app)
    XCTAssertTrue(discard.exists, app.debugDescription)
    XCTAssertTrue(discard.isHittable, app.debugDescription)
    discard.tap()

    XCTAssertTrue(
      app.staticTexts["Discard the interrupted update?"]
        .waitForExistence(timeout: 2),
      app.debugDescription
    )
    let confirmedDiscard = app.sheets["Discard the interrupted update?"]
      .buttons["Discard Interrupted Update"]
    XCTAssertTrue(confirmedDiscard.exists, app.debugDescription)
    XCTAssertTrue(confirmedDiscard.isHittable, app.debugDescription)
    confirmedDiscard.tap()

    try assertBootstrapState(
      heading: "Library Update Required",
      in: app
    )
    let migrate = element("dt.store.migration.start", in: app)
    XCTAssertTrue(migrate.exists, app.debugDescription)
    XCTAssertTrue(migrate.isHittable, app.debugDescription)
    migrate.tap()

    assertReadyThreeRootLibrary(in: app)
  }

  @MainActor
  func testGenerationRecoveryCanConfirmActivation() throws {
    let app = try launch(scenario: .generationRecovery)

    try assertBootstrapState(
      heading: "Verified Recovery Available",
      in: app
    )
    let activate = element("dt.store.generation.activate", in: app)
    XCTAssertTrue(activate.exists, app.debugDescription)
    XCTAssertTrue(activate.isHittable, app.debugDescription)
    activate.tap()

    XCTAssertTrue(
      app.staticTexts["Activate the verified recovery copy?"]
        .waitForExistence(timeout: 2),
      app.debugDescription
    )
    let confirmedActivation = app.sheets["Activate the verified recovery copy?"]
      .buttons["Activate Recovery Copy"]
    XCTAssertTrue(confirmedActivation.exists, app.debugDescription)
    XCTAssertTrue(confirmedActivation.isHittable, app.debugDescription)
    confirmedActivation.tap()

    assertReadyThreeRootLibrary(in: app)
  }

  @MainActor
  func testTypedLocalStoreFailureRedactsDetailsAndRetryOpensLibrary() throws {
    let app = try launch(scenario: .retryableLocalStoreFailure)

    try assertBootstrapState(
      heading: "Library Couldn’t Open",
      in: app
    )
    XCTAssertTrue(
      app.staticTexts["Your local library couldn’t be opened. Your data was not reset."].exists,
      app.debugDescription
    )

    let retry = element("dt.store.retry", in: app)
    XCTAssertTrue(retry.exists, app.debugDescription)
    XCTAssertTrue(retry.isHittable, app.debugDescription)
    retry.tap()

    assertReadyThreeRootLibrary(in: app)
  }

  @MainActor
  private func launch(
    scenario: BootstrapScenario,
    contentSizeCategory: String = "UICTContentSizeCategoryL"
  ) throws -> XCUIApplication {
    if #available(iOS 27.0, *) {
      let voiceOver = XCUIDevice.shared.voiceOverService
      if voiceOver.isEnabled {
        try voiceOver.disable()
      }
    }

    let app = XCUIApplication()
    addTeardownBlock {
      app.terminate()
    }
    app.launchArguments.append(scenario.launchArgument)
    app.launchArguments += [
      "-UIPreferredContentSizeCategoryName",
      contentSizeCategory,
      "-AppleTextDirection",
      "NO",
      "-NSForceRightToLeftWritingDirection",
      "NO",
    ]
    app.launch()
    return app
  }

  @MainActor
  private func scrollToHittable(
    _ element: XCUIElement,
    in app: XCUIApplication,
    file: StaticString = #filePath,
    line: UInt = #line
  ) {
    for _ in 0..<8 where !element.isHittable {
      app.swipeUp()
    }
    XCTAssertTrue(element.isHittable, app.debugDescription, file: file, line: line)
  }

  @MainActor
  private func assertOnboardingStep(
    heading: String,
    in app: XCUIApplication,
    file: StaticString = #filePath,
    line: UInt = #line
  ) throws {
    XCTAssertTrue(
      app.staticTexts[heading].waitForExistence(timeout: 5),
      app.debugDescription,
      file: file,
      line: line
    )
    XCTAssertFalse(
      element("dt.bootstrap.heading", in: app).exists,
      "Onboarding uses its exact step heading instead of the recovery-state heading identifier.",
      file: file,
      line: line
    )
    try auditBootstrapState(in: app)
  }

  @MainActor
  private func assertBootstrapState(
    heading: String,
    in app: XCUIApplication,
    file: StaticString = #filePath,
    line: UInt = #line
  ) throws {
    let headingElement = element("dt.bootstrap.heading", in: app)
    XCTAssertTrue(
      headingElement.waitForExistence(timeout: 5),
      app.debugDescription,
      file: file,
      line: line
    )
    XCTAssertEqual(headingElement.label, heading, file: file, line: line)
    XCTAssertTrue(
      app.staticTexts[heading].exists,
      app.debugDescription,
      file: file,
      line: line
    )
    try auditBootstrapState(in: app)
  }

  @MainActor
  private func auditBootstrapState(in app: XCUIApplication) throws {
    try app.performAccessibilityAudit(
      for: [
        .contrast,
        .dynamicType,
        .elementDetection,
        .hitRegion,
        .sufficientElementDescription,
        .textClipped,
        .trait,
      ]
    )
  }

  @MainActor
  private func assertReadyThreeRootLibrary(
    in app: XCUIApplication,
    file: StaticString = #filePath,
    line: UInt = #line
  ) {
    XCTAssertTrue(
      element("dt.screen.library", in: app).waitForExistence(timeout: 10),
      app.debugDescription,
      file: file,
      line: line
    )

    let rootButtons = app.buttons.matching(
      NSPredicate(format: "identifier BEGINSWITH %@", "dt.tab.")
    )
    let deadline = Date().addingTimeInterval(5)
    while rootButtons.count != BootstrapRoot.allCases.count, Date() < deadline {
      RunLoop.current.run(until: Date().addingTimeInterval(0.05))
    }

    let identifiers = Set(
      (0..<rootButtons.count).map {
        rootButtons.element(boundBy: $0).identifier
      }
    )
    XCTAssertEqual(
      identifiers,
      Set(BootstrapRoot.allCases.map(\.identifier)),
      "Ready navigation must contain exactly Library, Enjoying, and Logbook.\n\(app.debugDescription)",
      file: file,
      line: line
    )
  }

  @MainActor
  private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
    app.descendants(matching: .any).matching(identifier: identifier).firstMatch
  }

  @MainActor
  private func staticText(_ label: String, in app: XCUIApplication) -> XCUIElement {
    app.staticTexts.matching(NSPredicate(format: "label == %@", label)).firstMatch
  }
}

private enum BootstrapScenario {
  case requiredOnboarding
  case receiptRepair
  case legacyReview
  case protectedData
  case verifiedMigrationRecovery
  case generationRecovery
  case retryableLocalStoreFailure

  var launchArgument: String {
    switch self {
    case .requiredOnboarding:
      "-DownTimedUITestBootstrapOnboardingRequired"
    case .receiptRepair:
      "-DownTimedUITestBootstrapReceiptRepair"
    case .legacyReview:
      "-DownTimedUITestBootstrapLegacyReview"
    case .protectedData:
      "-DownTimedUITestBootstrapProtectedDataUnavailable"
    case .verifiedMigrationRecovery:
      "-DownTimedUITestBootstrapVerifiedMigrationRecovery"
    case .generationRecovery:
      "-DownTimedUITestBootstrapGenerationRecovery"
    case .retryableLocalStoreFailure:
      "-DownTimedUITestBootstrapRetryableLocalStoreFailure"
    }
  }
}

private enum BootstrapRoot: String, CaseIterable {
  case library
  case enjoying
  case logbook

  var identifier: String {
    "dt.tab.\(rawValue)"
  }
}
