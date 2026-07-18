import DownTimedDomain
import DownTimedTestSupport
import Foundation
import Testing

@testable import DownTimedApplication

@Test func canonicalSessionAppearsConsistentlyAcrossTabs() async throws {
  let service = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let library = try await service.libraryHome()
  let enjoying = try await service.enjoying()

  #expect(library.upNext?.itemID == enjoying.continueItem?.itemID)
  #expect(library.upNext?.progressFraction == 0.36)
  #expect(enjoying.continueItem?.media.progressFraction == 0.36)
  #expect(enjoying.continueItem?.mode == .simpleCounter)
}

@Test func inMemoryRootSnapshotReturnsOneActorIsolatedGeneration() async throws {
  let fixture = PreviewFixture.canonical
  let service = InMemoryTrackerService(fixture: fixture)

  #expect(
    try await service.rootSnapshot()
      == TrackerRootSnapshot(
        library: fixture.libraryHome,
        enjoying: fixture.enjoying,
        logbook: fixture.logbook
      )
  )
}

@Test func canonicalFixtureIsCompleteAndDeterministic() async throws {
  let fixture = PreviewFixture.canonical
  #expect(fixture == PreviewFixture.canonical)

  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: "Asia/Dubai")!
  let expectedReferenceDate = Date(timeIntervalSince1970: 1_783_964_460)
  #expect(fixture.referenceDate.timeIntervalSince1970 == 1_783_964_460)

  let service = InMemoryTrackerService(fixture: fixture)
  let library = try await service.libraryHome()
  let enjoying = try await service.enjoying()
  let logbook = try await service.logbook()

  #expect(library.upNext?.id.rawValue.uuidString == "00000000-0000-0000-0000-000000000101")
  #expect(library.upNext?.title == "Harbor of Paper Suns")
  #expect(library.upNext?.subtitle == "Chapter 5 of 14")
  #expect(
    library.lists.map(\.title) == [
      "This Month",
      "Comfort Rewatches",
      "Under 2 Hours",
    ])
  #expect(library.lists.map(\.count) == [8, 21, 14])
  #expect(
    enjoying.inProgress.map(\.media.title) == [
      "Mosslight Circuit",
      "Copper Sky",
    ])
  #expect(enjoying.paused.map(\.media.title) == ["Northbound Static"])
  #expect(enjoying.paused.first?.media.subtitle == "Season 1, Episode 3")
  #expect(
    ([enjoying.continueItem].compactMap { $0 } + enjoying.paused + enjoying.inProgress)
      .map(\.sessionID.rawValue.uuidString) == [
        "00000000-0000-0000-0000-000000000201",
        "00000000-0000-0000-0000-000000000202",
        "00000000-0000-0000-0000-000000000203",
        "00000000-0000-0000-0000-000000000204",
      ])
  #expect(
    ([enjoying.continueItem].compactMap { $0 } + enjoying.paused + enjoying.inProgress)
      .allSatisfy { $0.mode == .simpleCounter && $0.lifecycleRevision == 0 })

  try #require(logbook.sections.count == 3)
  #expect(logbook.sections.map(\.title) == ["Today", "Yesterday", "July 10"])
  #expect(logbook.sections.map { $0.entries.count } == [4, 3, 2])
  let currentNorthboundEvent = try #require(
    logbook.sections[0].entries.first { $0.title == "Northbound Static" })
  #expect(currentNorthboundEvent.eventDescription == "Watched episode 3")
  let previousNorthboundEvent = try #require(
    logbook.sections[1].entries.first { $0.title == "Northbound Static" })
  #expect(previousNorthboundEvent.eventDescription == "Watched episode 2")
  #expect(
    logbook.sections.flatMap(\.entries).map(\.id.rawValue.uuidString) == [
      "00000000-0000-0000-0000-000000000110",
      "00000000-0000-0000-0000-000000000111",
      "00000000-0000-0000-0000-000000000112",
      "00000000-0000-0000-0000-000000000113",
      "00000000-0000-0000-0000-000000000114",
      "00000000-0000-0000-0000-000000000115",
      "00000000-0000-0000-0000-000000000116",
      "00000000-0000-0000-0000-000000000117",
      "00000000-0000-0000-0000-000000000118",
    ])
  #expect(
    logbook.sections[0].entries.allSatisfy {
      calendar.isDate(legacyInstant(from: $0), inSameDayAs: expectedReferenceDate)
    })
  let yesterday = calendar.date(byAdding: .day, value: -1, to: expectedReferenceDate)!
  #expect(
    logbook.sections[1].entries.allSatisfy {
      calendar.isDate(legacyInstant(from: $0), inSameDayAs: yesterday)
    })
  let july10 = calendar.date(byAdding: .day, value: -3, to: expectedReferenceDate)!
  #expect(
    logbook.sections[2].entries.allSatisfy {
      calendar.isDate(legacyInstant(from: $0), inSameDayAs: july10)
    })
}

@Test func inMemoryDetailLookupUsesCanonicalIdentityOutsideTheLibraryHome() async throws {
  let itemID = LibraryItemID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000D11")!)
  let item = MediaSummary(
    id: itemID,
    title: "Session Only Item",
    subtitle: "Just Enjoying",
    detail: "Started",
    kind: .podcast,
    progressFraction: nil,
    assetName: "session-only",
    trackingLifecycleRevision: 2
  )
  let fixture = TrackerFixture(
    referenceDate: Date(timeIntervalSince1970: 1_784_100_000),
    timeZoneIdentifier: "Asia/Dubai",
    libraryHome: LibraryHomeSnapshot(upNext: nil, lists: [], recentlyActive: []),
    enjoying: EnjoyingSnapshot(
      continueItem: nil,
      inProgress: [
        TrackingSessionSummary(
          id: TrackingSessionID(
            rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000D12")!),
          media: item,
          mode: .justEnjoying,
          state: .active,
          startDate: Date(timeIntervalSince1970: 1_784_099_000),
          lifecycleRevision: 0
        )
      ],
      paused: []
    ),
    logbook: LogbookSnapshot(
      sections: [],
      monthSummary: "0 entries in July",
      yearSummary: "0 entries in 2026"
    )
  )
  let service = InMemoryTrackerService(fixture: fixture)

  #expect(try await service.libraryHome().recentlyActive.isEmpty)
  #expect(try await service.libraryItemDetail(id: itemID)?.item == item)
  #expect(try await service.libraryItemDetail(id: LibraryItemID()) == nil)
}

@Test func inMemoryDetailLookupPrefersCanonicalLibraryPresentation() async throws {
  let itemID = LibraryItemID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000D13")!)
  let canonicalItem = MediaSummary(
    id: itemID,
    title: "Canonical Item",
    subtitle: "Library presentation",
    detail: "Not started",
    kind: .movie,
    progressFraction: nil,
    assetName: "canonical-item",
    trackingLifecycleRevision: 3
  )
  let sessionItem = MediaSummary(
    id: itemID,
    title: "Stale Session Item",
    subtitle: "Session presentation",
    detail: "Started",
    kind: .movie,
    progressFraction: nil,
    assetName: "stale-session-item",
    trackingLifecycleRevision: 2
  )
  let fixture = TrackerFixture(
    referenceDate: Date(timeIntervalSince1970: 1_784_100_000),
    timeZoneIdentifier: "Asia/Dubai",
    libraryHome: LibraryHomeSnapshot(
      upNext: canonicalItem,
      lists: [],
      recentlyActive: []
    ),
    enjoying: EnjoyingSnapshot(
      continueItem: TrackingSessionSummary(
        id: TrackingSessionID(
          rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000D14")!),
        media: sessionItem,
        mode: .justEnjoying,
        state: .active,
        startDate: Date(timeIntervalSince1970: 1_784_099_000),
        lifecycleRevision: 0
      ),
      inProgress: [],
      paused: []
    ),
    logbook: LogbookSnapshot(
      sections: [],
      monthSummary: "0 entries in July",
      yearSummary: "0 entries in 2026"
    )
  )
  let service = InMemoryTrackerService(fixture: fixture)

  #expect(try await service.libraryItemDetail(id: itemID)?.item == canonicalItem)
}

@Test func inMemoryDirectDetailsResolveCanonicalEntitiesOutsideEveryProjection() async throws {
  let item = MediaSummary(
    id: LibraryItemID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000D31")!),
    title: "Canonical Inventory",
    subtitle: "Stored locally",
    detail: "Not projected",
    kind: .movie,
    progressFraction: nil,
    assetName: "canonical-inventory"
  )
  let activeSession = TrackingSessionSummary(
    id: TrackingSessionID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000D32")!),
    media: item,
    mode: .justEnjoying,
    state: .active,
    startDate: Date(timeIntervalSince1970: 1_784_101_000),
    lifecycleRevision: 0
  )
  let completedSession = TrackingSessionSummary(
    id: TrackingSessionID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000D33")!),
    media: item,
    mode: .justEnjoying,
    state: .completed,
    startDate: Date(timeIntervalSince1970: 1_784_100_000),
    lifecycleRevision: 1
  )
  let event = LogbookEntry(
    id: LogEventID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000D34")!),
    itemID: item.itemID,
    title: item.title,
    eventDescription: "Quick Log",
    legacyOccurredAt: Date(timeIntervalSince1970: 1_784_102_000),
    recordedAt: Date(timeIntervalSince1970: 1_784_102_000),
    kind: item.kind,
    assetName: item.assetName
  )
  let fixture = TrackerFixture(
    referenceDate: Date(timeIntervalSince1970: 1_784_103_000),
    timeZoneIdentifier: "Asia/Dubai",
    libraryHome: LibraryHomeSnapshot(upNext: nil, lists: [], recentlyActive: []),
    enjoying: EnjoyingSnapshot(continueItem: nil, inProgress: [], paused: []),
    logbook: LogbookSnapshot(sections: [], monthSummary: "", yearSummary: ""),
    canonicalLibraryItems: [item],
    canonicalTrackingSessions: [activeSession, completedSession],
    canonicalLogEvents: [event]
  )
  let service = InMemoryTrackerService(fixture: fixture)

  #expect(try await service.libraryHome().recentlyActive.isEmpty)
  #expect(try await service.enjoying().inProgress.isEmpty)
  #expect(try await service.logbook().sections.isEmpty)
  #expect(
    try await service.libraryItemDetail(id: item.itemID)
      == LibraryItemDetailSnapshot(item: item, currentSession: activeSession)
  )
  #expect(
    try await service.trackingSessionDetail(id: completedSession.sessionID)
      == completedSession
  )
  #expect(try await service.logEventDetail(id: event.id) == event)
}

@Test func inMemoryLogDetailRetainsItsImmutableSnapshotAfterTheLiveItemIsGone() async throws {
  let event = LogbookEntry(
    id: LogEventID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000D35")!),
    itemID: LibraryItemID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000D36")!),
    title: "Remembered After Purge",
    eventDescription: "Watched",
    legacyOccurredAt: Date(timeIntervalSince1970: 1_784_102_000),
    recordedAt: Date(timeIntervalSince1970: 1_784_102_000),
    kind: .movie,
    assetName: "remembered-after-purge"
  )
  let fixture = TrackerFixture(
    referenceDate: Date(timeIntervalSince1970: 1_784_103_000),
    timeZoneIdentifier: "Asia/Dubai",
    libraryHome: LibraryHomeSnapshot(upNext: nil, lists: [], recentlyActive: []),
    enjoying: EnjoyingSnapshot(continueItem: nil, inProgress: [], paused: []),
    logbook: LogbookSnapshot(sections: [], monthSummary: "", yearSummary: ""),
    canonicalLogEvents: [event]
  )
  let service = InMemoryTrackerService(fixture: fixture)

  #expect(try await service.libraryItemDetail(id: event.itemID) == nil)
  #expect(try await service.logEventDetail(id: event.id) == event)
}

@Test func inMemoryItemDetailFailsClosedForDuplicateCurrentSessions() async throws {
  let item = MediaSummary(
    id: LibraryItemID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000D41")!),
    title: "Corrupt Fixture",
    subtitle: "",
    detail: "",
    kind: .book,
    progressFraction: nil,
    assetName: "corrupt-fixture"
  )
  func session(_ suffix: String) -> TrackingSessionSummary {
    TrackingSessionSummary(
      id: TrackingSessionID(
        rawValue: UUID(uuidString: "00000000-0000-0000-0000-\(suffix)")!),
      media: item,
      mode: .justEnjoying,
      state: .active,
      startDate: Date(timeIntervalSince1970: 1_784_104_000),
      lifecycleRevision: 0
    )
  }
  let fixture = TrackerFixture(
    referenceDate: Date(timeIntervalSince1970: 1_784_105_000),
    timeZoneIdentifier: "Asia/Dubai",
    libraryHome: LibraryHomeSnapshot(upNext: nil, lists: [], recentlyActive: []),
    enjoying: EnjoyingSnapshot(continueItem: nil, inProgress: [], paused: []),
    logbook: LogbookSnapshot(sections: [], monthSummary: "", yearSummary: ""),
    canonicalLibraryItems: [item],
    canonicalTrackingSessions: [session("000000000D42"), session("000000000D43")]
  )
  let service = InMemoryTrackerService(fixture: fixture)

  await #expect(throws: InMemoryTrackerServiceError.corruptFixture) {
    try await service.libraryItemDetail(id: item.itemID)
  }
}

private func legacyInstant(from entry: LogbookEntry) -> Date {
  guard case .instant(let instant) = entry.occurrence else {
    preconditionFailure("Expected an explicit legacy fixture event")
  }
  return instant
}
