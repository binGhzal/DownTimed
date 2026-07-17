import DownTimedApplication
import DownTimedDomain
import DownTimedTestSupport
import Testing

@Test func canonicalPileUITestFixtureKeepsTrackerAndQueryCountsInLockstep() async throws {
  let fixture = CanonicalPileUITestFixture.canonical
  let tracker = InMemoryTrackerService(fixture: fixture.tracker)
  let query = try #require(
    InMemoryPileQueryService(
      entries: fixture.entries,
      pileRevision: fixture.pileRevision
    )
  )
  let library = try await tracker.libraryHome()
  let page = try await query.pilePage(
    matching: PileQueryDescriptor(),
    request: PageRequest(limit: try #require(PageLimit(rawValue: 40)))
  )

  #expect(library.pile.totalCount == 12)
  #expect(page.totalCount == library.pile.totalCount)
  #expect(page.page.elements.count == library.pile.totalCount)
  #expect(library.pile.preview.map(\.id) == fixture.entries.prefix(4).map(\.id))
}

@Test func canonicalPileUITestFixtureUsesAppOwnedArtworkAndQueryableVariety() async throws {
  let fixture = CanonicalPileUITestFixture.canonical
  let expectedAssetNames: Set<String> = [
    "copper-sky",
    "harbor-of-paper-suns",
    "mosslight-circuit",
    "northbound-static",
  ]

  #expect(Set(fixture.entries.map(\.media.assetName)) == expectedAssetNames)
  #expect(Set(fixture.entries.map(\.media.kind)) == [.album, .book, .game, .television])
  #expect(Set(fixture.entries.map(\.id)).count == fixture.entries.count)
  #expect(Set(fixture.entries.map(\.media.itemID)).count == fixture.entries.count)

  let tracker = InMemoryTrackerService(fixture: fixture.tracker)
  for entry in fixture.entries {
    #expect(try await tracker.libraryItemDetail(id: entry.media.itemID)?.item == entry.media)
  }
}
