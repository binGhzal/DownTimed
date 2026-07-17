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
