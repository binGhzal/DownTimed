import DownTimedApplication
import DownTimedDomain
import DownTimedTestSupport
import Foundation
import Testing

@testable import DownTimedFeature

@Test func pausedResumeCopyUsesCivilDaysInsteadOfElapsedTwentyFourHourBuckets() throws {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = try #require(TimeZone(identifier: "Asia/Dubai"))
  let now = try #require(
    calendar.date(
      from: DateComponents(year: 2026, month: 7, day: 13, hour: 0, minute: 5)
    )
  )
  let pausedAt = try #require(
    calendar.date(
      from: DateComponents(year: 2026, month: 7, day: 12, hour: 23, minute: 55)
    )
  )

  let presentation = LibraryHomeResumePresentation(
    state: .paused(since: pausedAt),
    now: now,
    calendar: calendar
  )

  #expect(presentation.headerText == "Paused yesterday")
  #expect(presentation.badgeText == "PAUSED 1 DAY")
  #expect(presentation.compactBadgeText == "PAUSED")
}

@Test func pausedResumeCopyMatchesTheApprovedFourDayState() throws {
  let fixture = PreviewFixture.canonical
  let gentle = try #require(fixture.libraryHome.pickUpGently)
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = try #require(TimeZone(identifier: fixture.timeZoneIdentifier))

  let presentation = LibraryHomeResumePresentation(
    state: gentle.state,
    now: fixture.referenceDate,
    calendar: calendar
  )

  #expect(presentation.headerText == "Paused 4 days ago")
  #expect(presentation.badgeText == "PAUSED 4 DAYS")
  #expect(presentation.compactBadgeText == "PAUSED")
}

@Test func activeResumeCopyDoesNotMislabelTheSessionAsPaused() throws {
  let fixture = PreviewFixture.canonical
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = try #require(TimeZone(identifier: fixture.timeZoneIdentifier))

  #expect(
    LibraryHomeResumePresentation(
      state: .active(lastActivityAt: fixture.referenceDate),
      now: fixture.referenceDate,
      calendar: calendar
    )
      == LibraryHomeResumePresentation(
        headerText: "Active today",
        badgeText: "ACTIVE TODAY",
        compactBadgeText: "ACTIVE"
      )
  )
}

@Test func librarySummaryCopyPluralizesStructuredMetrics() {
  #expect(
    LibraryHomeText.pileSummary(totalCount: 12, order: .manual)
      == "12 unfiled · manual order"
  )
  #expect(LibraryHomeText.groupCount(1) == "1 list")
  #expect(LibraryHomeText.groupCount(3) == "3 lists")
  #expect(
    LibraryHomeText.metrics(
      LibraryListCountSummary(
        primary: .init(value: 1, metric: .derivedMatches),
        secondary: .init(value: 3, metric: .rules)
      )
    ) == "1 derived match · 3 rules"
  )
  #expect(
    LibraryHomeText.metrics(
      LibraryListCountSummary(
        primary: .init(value: 8, metric: .active),
        secondary: .init(value: 1, metric: .completed)
      )
    ) == "8 active · 1 completed"
  )
}

@Test func librarySearchIndexesLoadedContentOnceAndKeepsTypedRoutes() throws {
  let library = PreviewFixture.canonical.libraryHome
  let index = LibraryHomeSearchIndex(library: library)
  let northbound = try #require(library.pickUpGently)
  let eveningGroup = try #require(library.listGroups.first)
  let smartList = try #require(eveningGroup.lists.last)

  #expect(
    index.results(matching: "north STATIC").map(\.route)
      == [.item(id: northbound.media.itemID)]
  )
  #expect(index.results(matching: "evenings smart").map(\.route) == [.list(id: smartList.id)])
  #expect(index.results(matching: "manual order").map(\.route) == [.pile])
  #expect(index.results(matching: "   ").isEmpty)
  #expect(
    index.entries.filter { $0.route == .item(id: northbound.media.itemID) }.count == 1
  )
}

@MainActor
@Test func librarySearchPresentationRebuildsOnlyForSnapshotOrLocaleChanges() {
  let library = PreviewFixture.canonical.libraryHome
  let changedLibrary = LibraryHomeSnapshot(
    upNext: nil,
    lists: [],
    recentlyActive: []
  )
  let english = Locale(identifier: "en_US")
  let turkish = Locale(identifier: "tr_TR")
  var buildCount = 0
  let cache = LibraryHomeSearchIndexCache { library, locale in
    buildCount += 1
    return LibraryHomeSearchIndex(library: library, locale: locale)
  }
  let presentation = LibraryHomePresentationModel(searchIndexCache: cache)

  for queryNumber in 0..<20 {
    presentation.searchQuery = "query \(queryNumber)"
    _ = presentation.searchResults(
      in: library,
      locale: english,
      matching: presentation.searchQuery
    )
  }
  presentation.searchQuery = "northbound"
  presentation.isSearchPresented = true

  #expect(buildCount == 1)
  #expect(
    !presentation.searchResults(
      in: library,
      locale: english,
      matching: presentation.searchQuery
    ).isEmpty
  )

  #expect(
    presentation.searchResults(
      in: changedLibrary,
      locale: english,
      matching: presentation.searchQuery
    ).isEmpty
  )
  #expect(buildCount == 2)

  _ = presentation.searchResults(
    in: changedLibrary,
    locale: turkish,
    matching: presentation.searchQuery
  )
  #expect(buildCount == 3)
  #expect(presentation.searchQuery == "northbound")
  #expect(presentation.isSearchPresented)
}

@Test func librarySearchIsCaseAndDiacriticInsensitive() throws {
  let item = MediaSummary(
    id: LibraryItemID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000401")!
    ),
    title: "Café Nocturne",
    subtitle: "Director's cut",
    detail: "Not started",
    kind: .movie,
    progressFraction: nil,
    assetName: "cafe-nocturne"
  )
  let library = LibraryHomeSnapshot(
    upNext: item,
    lists: [],
    recentlyActive: [item]
  )

  let results = LibraryHomeSearchIndex(library: library).results(matching: "CAFE")

  #expect(results.map(\.route) == [.item(id: item.itemID)])
}

@Test func librarySearchAndContentKindPresentationAcceptAnExplicitLocale() throws {
  let locale = Locale(identifier: "tr_TR")
  let item = MediaSummary(
    id: LibraryItemID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000402")!
    ),
    title: "Gece",
    subtitle: "Yönetmenin kurgusu",
    detail: "Başlamadı",
    kind: .movie,
    progressFraction: nil,
    assetName: "gece"
  )
  let library = LibraryHomeSnapshot(
    upNext: item,
    lists: [],
    recentlyActive: [item]
  )

  let index = LibraryHomeSearchIndex(library: library, locale: locale)

  #expect(ContentKind.movie.trackerTitle(locale: locale) == "Movie")
  #expect(index.locale == locale)
  #expect(index.results(matching: "movie").map(\.route) == [.item(id: item.itemID)])
}

@Test func librarySearchAppliesTurkishCasingBeforeDiacriticAndWidthFolding() {
  let locale = Locale(identifier: "tr_TR")
  let item = MediaSummary(
    id: LibraryItemID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000403")!
    ),
    title: "İstanbul",
    subtitle: "IĞDIR",
    detail: "ＭＥＤＩＡ",
    kind: .movie,
    progressFraction: nil,
    assetName: "istanbul"
  )
  let germanItem = MediaSummary(
    id: LibraryItemID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000404")!
    ),
    title: "Straße",
    subtitle: "Berlin",
    detail: "Not started",
    kind: .book,
    progressFraction: nil,
    assetName: "strasse"
  )
  let index = LibraryHomeSearchIndex(
    library: LibraryHomeSnapshot(
      upNext: item,
      lists: [],
      recentlyActive: [germanItem]
    ),
    locale: locale
  )

  #expect(index.results(matching: "istanbul").map(\.route) == [.item(id: item.itemID)])
  #expect(index.results(matching: "ığdır").map(\.route) == [.item(id: item.itemID)])
  #expect(index.results(matching: "media").map(\.route) == [.item(id: item.itemID)])
  #expect(
    index.results(matching: "strasse").map(\.route)
      == [.item(id: germanItem.itemID)]
  )
}

@Test func translatedPresentationLabelsUppercaseUsingTheRequestedLocale() {
  let english = Locale(identifier: "en_US")
  let turkish = Locale(identifier: "tr_TR")

  #expect(TrackingSessionState.active.trackerBadgeTitle(locale: english) == "ACTIVE")
  #expect(TrackingSessionState.active.trackerBadgeTitle(locale: turkish) == "ACTİVE")
  #expect(LibraryHomeText.uppercaseKind(.collection, locale: english) == "COLLECTION")
  #expect(LibraryHomeText.uppercaseKind(.collection, locale: turkish) == "COLLECTİON")
}

@Test func pileFilterAccessibilityUsesLocaleAwareListFormatting() {
  let selectedKinds: Set<ContentKind> = [.book, .game, .movie]

  #expect(
    PileFilterPresentation.accessibilityValue(
      selectedKinds: selectedKinds,
      locale: Locale(identifier: "en_US")
    ) == "Book, Game, Movie"
  )

  let arabicValue = PileFilterPresentation.accessibilityValue(
    selectedKinds: selectedKinds,
    locale: Locale(identifier: "ar")
  )
  #expect(arabicValue.contains("و"))
  #expect(arabicValue != "Book, Game, Movie")
  #expect(
    PileFilterPresentation.accessibilityValue(
      selectedKinds: [],
      locale: Locale(identifier: "en_US")
    ) == "All content types"
  )
}

@Test func enrichedLibraryContentPreventsTheReadyScreenFromFallingBackToEmpty() throws {
  let canonical = PreviewFixture.canonical.libraryHome
  let gentle = try #require(canonical.pickUpGently)
  let group = try #require(canonical.listGroups.first)

  #expect(LibraryHomeSnapshot(upNext: nil, lists: [], recentlyActive: []).isVisuallyEmpty)
  #expect(
    !LibraryHomeSnapshot(
      upNext: nil,
      lists: [],
      recentlyActive: [],
      pickUpGently: gentle
    ).isVisuallyEmpty
  )
  #expect(
    !LibraryHomeSnapshot(
      upNext: nil,
      lists: [],
      recentlyActive: [],
      pile: canonical.pile
    ).isVisuallyEmpty
  )
  #expect(
    !LibraryHomeSnapshot(
      upNext: nil,
      lists: [],
      recentlyActive: [],
      listGroups: [group]
    ).isVisuallyEmpty
  )
}
