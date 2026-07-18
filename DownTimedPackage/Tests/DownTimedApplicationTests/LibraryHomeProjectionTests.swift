import DownTimedDomain
import DownTimedTestSupport
import Foundation
import Testing

@testable import DownTimedApplication

@Test func canonicalLibraryHomeCarriesTheApprovedBoundedHierarchy() async throws {
  let fixture = PreviewFixture.canonical
  let library = try await InMemoryTrackerService(fixture: fixture).libraryHome()

  let gentle = try #require(library.pickUpGently)
  #expect(
    gentle.id.rawValue.uuidString
      == "00000000-0000-0000-0000-000000000202"
  )
  #expect(gentle.media.itemID.rawValue.uuidString == "00000000-0000-0000-0000-000000000102")
  #expect(gentle.media.title == "Northbound Static")
  #expect(gentle.state == .paused(since: fixture.referenceDate.addingTimeInterval(-4 * 86_400)))
  #expect(gentle.nextCheckpointMetadata == "S1 · E4 · 46 min")
  #expect(gentle.progressContext == "Paused after Episode 3")

  #expect(library.pile.totalCount == 12)
  #expect(library.pile.order == .manual)
  #expect(
    library.pile.preview.map(\.id.rawValue.uuidString) == [
      "00000000-0000-0000-0000-000000000301",
      "00000000-0000-0000-0000-000000000302",
      "00000000-0000-0000-0000-000000000303",
    ])
  #expect(
    library.pile.preview.map(\.media.title) == [
      "Harbor of Paper Suns",
      "Mosslight Circuit",
      "Copper Sky",
    ])
  #expect(
    library.pile.preview.map(\.secondaryMetadata) == [
      "Book · Chapter 5",
      "Game · 4h played",
      "Album · 11 tracks",
    ])

  let group = try #require(library.listGroups.only)
  #expect(group.id.rawValue.uuidString == "00000000-0000-0000-0000-000000000310")
  #expect(group.title == "Evenings")
  #expect(group.totalListCount == 3)
  #expect(group.lists == library.lists)
  #expect(
    group.lists.map(\.id.rawValue.uuidString) == [
      "00000000-0000-0000-0000-000000000311",
      "00000000-0000-0000-0000-000000000312",
      "00000000-0000-0000-0000-000000000313",
    ])
  #expect(group.lists.map(\.kind) == [.todo, .collection, .smart])
  #expect(
    group.lists.map(\.counts) == [
      LibraryListCountSummary(
        primary: .init(value: 8, metric: .active),
        secondary: .init(value: 3, metric: .completed)
      ),
      LibraryListCountSummary(
        primary: .init(value: 21, metric: .items),
        secondary: .init(value: 6, metric: .enjoyed)
      ),
      LibraryListCountSummary(
        primary: .init(value: 14, metric: .derivedMatches),
        secondary: .init(value: 3, metric: .rules)
      ),
    ])
}

@Test func richLibraryProjectionSurvivesInMemoryMutations() async throws {
  let fixture = PreviewFixture.canonical
  let service = InMemoryTrackerService(fixture: fixture)
  let baseline = try await service.libraryHome()
  let capture = CaptureItemCommand(
    id: CommandID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000320")!),
    title: "A Quiet Orbit",
    kind: .movie
  )

  let receipt = try await service.capture(capture)
  let afterCapture = try await service.libraryHome()
  #expect(afterCapture.pickUpGently == baseline.pickUpGently)
  #expect(afterCapture.pile == baseline.pile)
  #expect(afterCapture.listGroups == baseline.listGroups)

  _ = try await service.startTracking(
    StartTrackingCommand(
      id: CommandID(
        rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000321")!),
      itemID: receipt.itemID,
      itemTrackingLifecycleBaseRevision: 0,
      effectiveAt: fixture.referenceDate
    ))
  let afterStart = try await service.libraryHome()
  #expect(afterStart.pickUpGently == baseline.pickUpGently)
  #expect(afterStart.pile == baseline.pile)
  #expect(afterStart.listGroups == baseline.listGroups)
}

@Test func legacyLibraryProjectionInitializerHasNeutralEnrichmentDefaults() {
  let snapshot = LibraryHomeSnapshot(upNext: nil, lists: [], recentlyActive: [])

  #expect(snapshot.pickUpGently == nil)
  #expect(snapshot.pile == .empty)
  #expect(snapshot.listGroups.isEmpty)
}

@Test func boundedLibraryCollectionsRejectImpossiblePreviewCounts() {
  let item = MediaSummary(
    id: LibraryItemID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000330")!),
    title: "Bounded Preview",
    subtitle: "",
    detail: "",
    kind: .movie,
    progressFraction: nil,
    assetName: "bounded-preview"
  )
  let pileItem = PileItemSummary(
    id: PileEntryID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000331")!),
    media: item,
    secondaryMetadata: "Movie"
  )
  let list = ListSummary(
    id: ListID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000332")!),
    title: "One List",
    kind: .collection,
    counts: LibraryListCountSummary(
      primary: LibraryListMetricCount(value: 1, metric: .items)
    ),
    systemImage: "square.stack"
  )

  #expect(PileSummary(totalCount: -1, order: .manual, preview: []) == nil)
  #expect(PileSummary(totalCount: 0, order: .manual, preview: [pileItem]) == nil)
  #expect(
    LibraryListGroupSummary(
      id: ListGroupID(
        rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000333")!),
      title: "Impossible Group",
      totalListCount: 0,
      lists: [list]
    ) == nil
  )
}

@Test func inMemoryServiceIndexesAnItemThatOnlyAppearsInThePilePreview() async throws {
  let item = MediaSummary(
    id: LibraryItemID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000340")!),
    title: "Only in the Pile",
    subtitle: "Manual item",
    detail: "Not started",
    kind: .movie,
    progressFraction: nil,
    assetName: "pile-only"
  )
  let pile = try #require(
    PileSummary(
      totalCount: 1,
      order: .manual,
      preview: [
        PileItemSummary(
          id: PileEntryID(
            rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000341")!),
          media: item,
          secondaryMetadata: "Manual item"
        )
      ]
    )
  )
  let fixture = TrackerFixture(
    referenceDate: Date(timeIntervalSince1970: 1_784_105_000),
    timeZoneIdentifier: "Asia/Dubai",
    libraryHome: LibraryHomeSnapshot(
      upNext: nil,
      lists: [],
      recentlyActive: [],
      pile: pile
    ),
    enjoying: EnjoyingSnapshot(continueItem: nil, inProgress: [], paused: []),
    logbook: LogbookSnapshot(sections: [], monthSummary: "", yearSummary: "")
  )

  #expect(
    try await InMemoryTrackerService(fixture: fixture)
      .libraryItemDetail(id: item.itemID)?.item == item
  )
}

extension Collection {
  fileprivate var only: Element? {
    count == 1 ? first : nil
  }
}
