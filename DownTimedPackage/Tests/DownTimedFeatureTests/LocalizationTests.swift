import Foundation
import Testing

@testable import DownTimedFeature

@Test func generatedCatalogSymbolsPreserveLocalizedFormattingContracts() {
  let english = Locale(identifier: "en")

  #expect(DownTimedLocalization.localized(.tabLibrary, locale: english) == "Library")
  #expect(DownTimedLocalization.localized(.libraryListCount(1), locale: english) == "1 list")
  #expect(DownTimedLocalization.localized(.libraryListCount(2), locale: english) == "2 lists")
  #expect(
    DownTimedLocalization.localized(
      .libraryPileSummary(7, "manual"),
      locale: english
    ) == "7 unfiled · manual order"
  )
  #expect(
    DownTimedLocalization.localized(
      .libraryResumeOpenAccessibilityValue(
        "Paused yesterday",
        "Chapter 5",
        "35 percent",
        "Book"
      ),
      locale: english
    ) == "Paused yesterday, Chapter 5, 35 percent, Book"
  )
}

@Test func generatedCatalogSymbolsPreserveExplicitLocalePluralSelection() {
  let resource = LocalizedStringResource.libraryListCount(0)

  #expect(
    DownTimedLocalization.localized(resource, locale: Locale(identifier: "en")) == "0 lists"
  )
  #expect(
    DownTimedLocalization.localized(resource, locale: Locale(identifier: "fr")) == "0 list"
  )
}

@Test func generatedCatalogSymbolsRemainSafeForPostFormatLongPseudolocalization() {
  let localized = DownTimedLocalization.localized(
    .libraryListCount(2),
    locale: Locale(identifier: "en")
  )

  let expanded = DownTimedLocalization.longPseudolocalized(localized)

  #expect(expanded == "2 lists 2 lists")
  #expect(!expanded.contains("%#@"))
  #expect(!expanded.contains("#@value@"))
  #expect(!expanded.contains("$lld"))
  #expect(!expanded.contains("$@"))
}

@Test func packageCatalogProvidesReviewedBaseEnglishCopy() {
  let localized = DownTimedLocalization.localized(.tabLibrary, locale: Locale(identifier: "en"))

  #expect(localized == "Library")
}

@Test func packageCatalogUsesEnglishPluralRules() {
  func expect(
    _ resource: (Int) -> LocalizedStringResource,
    singular: String,
    plural: String
  ) {
    let locale = Locale(identifier: "en")
    let one = DownTimedLocalization.localized(resource(1), locale: locale)
    let two = DownTimedLocalization.localized(resource(2), locale: locale)

    #expect(one == singular)
    #expect(two == plural)
  }

  expect({ .libraryListCount($0) }, singular: "1 list", plural: "2 lists")
  expect(
    { .libraryMetricDerivedMatches($0) },
    singular: "1 derived match",
    plural: "2 derived matches"
  )
  expect({ .libraryMetricItems($0) }, singular: "1 item", plural: "2 items")
  expect({ .libraryMetricRules($0) }, singular: "1 rule", plural: "2 rules")
  expect(
    { .libraryResumeActiveBadgeDaysAgo($0) },
    singular: "ACTIVE 1 DAY",
    plural: "ACTIVE 2 DAYS"
  )
  expect(
    { .libraryResumeActiveDaysAgo($0) },
    singular: "Active 1 day ago",
    plural: "Active 2 days ago"
  )
  expect(
    { .libraryResumePausedBadgeDaysAgo($0) },
    singular: "PAUSED 1 DAY",
    plural: "PAUSED 2 DAYS"
  )
  expect(
    { .libraryResumePausedDaysAgo($0) },
    singular: "Paused 1 day ago",
    plural: "Paused 2 days ago"
  )
  expect({ .librarySearchResultsCount($0) }, singular: "1 match", plural: "2 matches")
  expect(
    { .librarySourceListCollectionSubtitle($0) },
    singular: "Collection · 1 item",
    plural: "Collection · 2 items"
  )
  expect(
    { .librarySourceListSmartSubtitle($0) },
    singular: "Smart · 1 match",
    plural: "Smart · 2 matches"
  )
  expect(
    { .pileHeaderCount($0) },
    singular: "1 unfiled item",
    plural: "2 unfiled items"
  )
  expect(
    { .pileHeaderFilteredCount($0) },
    singular: "1 matching unfiled item",
    plural: "2 matching unfiled items"
  )
}

@Test func packageCatalogPreservesTypedAndPositionalInterpolation() {
  let locale = Locale(identifier: "en")

  #expect(
    DownTimedLocalization.localized(.libraryPileSummary(7, "manual"), locale: locale)
      == "7 unfiled · manual order"
  )
  #expect(
    DownTimedLocalization.localized(
      .libraryResumeOpenAccessibilityValue("Paused yesterday", "Chapter 5", "35 percent", "Book"),
      locale: locale) == "Paused yesterday, Chapter 5, 35 percent, Book"
  )
  #expect(
    DownTimedLocalization.localized(.librarySearchEmptyDescription("orbit"), locale: locale)
      == "No loaded Library items or lists match “orbit”."
  )
  #expect(
    DownTimedLocalization.localized(.trackerDestinationLoading("Logbook"), locale: locale)
      == "Loading Logbook"
  )
  #expect(
    DownTimedLocalization.localized(
      .trackerIssueFutureQuickLogDate("2026-07-19", "2026-07-18"), locale: locale)
      == "2026-07-19 is in the future. Choose 2026-07-18 or earlier."
  )
  #expect(
    DownTimedLocalization.localized(
      .trackerRecoveryPendingCapture("Northbound Static"), locale: locale)
      == "Add to Library — Northbound Static"
  )
  #expect(
    DownTimedLocalization.localized(
      .trackerRowItemAccessibilityLabel("Northbound Static", "TV Show", "Episode 4 next"),
      locale: locale) == "Northbound Static, TV Show, Episode 4 next"
  )
  #expect(
    DownTimedLocalization.localized(
      .trackerRowSessionAccessibilityValue("Active", "36 percent"),
      locale: locale) == "Active, 36 percent"
  )
}

@Test func packageCatalogProvidesEveryRemainingDynamicBaseEnglishString() {
  let locale = Locale(identifier: "en")

  #expect(
    DownTimedLocalization.localized(.libraryMetricEnjoyed(7), locale: locale) == "7 enjoyed"
  )
  #expect(
    DownTimedLocalization.localized(
      .libraryListAccessibilityLabel("Weekend Reads", "Todo"), locale: locale)
      == "Weekend Reads, Todo list"
  )
  #expect(
    DownTimedLocalization.localized(
      .pileItemAccessibilityLabel("Northbound Static", "Book"), locale: locale)
      == "Northbound Static, Book"
  )
  #expect(
    DownTimedLocalization.localized(
      .pileItemAccessibilityValue("Unfiled", "35 percent"), locale: locale) == "Unfiled, 35 percent"
  )
  #expect(
    DownTimedLocalization.localized(.librarySourceListTodoSubtitle(7), locale: locale)
      == "Todo · 7 active"
  )
  #expect(
    DownTimedLocalization.localized(.trackerDestinationUnavailable("Logbook"), locale: locale)
      == "Logbook Unavailable"
  )

  let pendingRecoveryCases: [(resource: (String) -> LocalizedStringResource, expected: String)] = [
    ({ .trackerRecoveryPendingStartJustEnjoying($0) }, "Start Just Enjoying — Northbound Static"),
    ({ .trackerRecoveryPendingQuickLog($0) }, "Log Now — Northbound Static"),
    ({ .trackerRecoveryPendingPauseSession($0) }, "Pause Session — Northbound Static"),
    ({ .trackerRecoveryPendingResumeSession($0) }, "Resume Session — Northbound Static"),
    ({ .trackerRecoveryPendingCancelSession($0) }, "Cancel Session — Northbound Static"),
  ]
  for recoveryCase in pendingRecoveryCases {
    #expect(
      DownTimedLocalization.localized(
        recoveryCase.resource("Northbound Static"),
        locale: locale
      ) == recoveryCase.expected
    )
  }
}

@Test func longPseudolocalizationExpandsAfterFormattingWithoutExposingFormatTokens() {
  let localized = "Paused 4 days ago"

  let expanded = DownTimedLocalization.longPseudolocalized(localized)

  #expect(expanded == "Paused 4 days ago Paused 4 days ago")
  #expect(!expanded.contains("%#@"))
  #expect(!expanded.contains("#@value@"))
  #expect(!expanded.contains("$lld"))
  #expect(!expanded.contains("$@"))
  #expect(DownTimedLocalization.longPseudolocalized("").isEmpty)
}
