import DownTimedTestSupport
import Foundation
import Testing

@testable import DownTimedFeature

@Test func activeSessionRowOmitsTheRedundantVisualBadgeButKeepsAccessibleState() throws {
  let session = try #require(PreviewFixture.canonical.enjoying.inProgress.first)
  let presentation = TrackerSessionRowPresentation(
    session: session,
    locale: Locale(identifier: "en")
  )

  #expect(presentation.stateBadgeTitle == nil)
  #expect(presentation.accessibilityValue == "Active, 15 percent")
}

@Test func nonActiveSessionRowRetainsItsVisualBadgeAndAccessibleState() throws {
  let session = try #require(PreviewFixture.canonical.enjoying.paused.first)
  let presentation = TrackerSessionRowPresentation(
    session: session,
    locale: Locale(identifier: "en")
  )

  #expect(presentation.stateBadgeTitle == "PAUSED")
  #expect(presentation.accessibilityValue == "Paused, 40 percent")
}
