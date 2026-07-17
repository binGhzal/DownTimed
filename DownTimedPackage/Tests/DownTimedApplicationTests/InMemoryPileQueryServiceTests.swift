import DownTimedApplication
import DownTimedDomain
import DownTimedTestSupport
import Foundation
import Testing

@Test func pileQueryPaginatesWithoutGapsOrDuplicates() async throws {
  let entries = (1...13).map {
    pileEntry(id: $0, title: "Entry \($0)", progress: Double($0) / 20)
  }
  let service = try #require(
    InMemoryPileQueryService(entries: entries, pileRevision: 9)
  )
  let query = PileQueryDescriptor(sort: .manual)
  let limit = try #require(PageLimit(rawValue: 4))
  var cursor: PageCursor?
  var received: [PileEntryID] = []

  repeat {
    let snapshot = try await service.pilePage(
      matching: query,
      request: PageRequest(limit: limit, cursor: cursor)
    )

    #expect(snapshot.pileRevision == 9)
    #expect(snapshot.totalCount == entries.count)
    #expect(snapshot.page.elements.count <= limit.rawValue)
    received.append(contentsOf: snapshot.page.elements.map(\.id))
    cursor = snapshot.page.nextCursor
  } while cursor != nil

  #expect(received == entries.map(\.id))
  #expect(Set(received).count == entries.count)
}

@Test func pileQueryRejectsACursorFromAnotherQueryFingerprint() async throws {
  let service = try #require(
    InMemoryPileQueryService(
      entries: [
        pileEntry(id: 1, title: "Alpha"),
        pileEntry(id: 2, title: "Bravo"),
      ],
      pileRevision: 3
    )
  )
  let originalQuery = PileQueryDescriptor(sort: .manual)
  let changedQuery = PileQueryDescriptor(searchText: "Bravo", sort: .manual)
  let limit = try #require(PageLimit(rawValue: 1))
  let first = try await service.pilePage(
    matching: originalQuery,
    request: PageRequest(limit: limit)
  )
  let cursor = try #require(first.page.nextCursor)

  await #expect(
    throws: PageCursorValidationError.staleCursor(
      expectedQueryFingerprint: changedQuery.fingerprint,
      cursorQueryFingerprint: originalQuery.fingerprint
    )
  ) {
    try await service.pilePage(
      matching: changedQuery,
      request: PageRequest(limit: limit, cursor: cursor)
    )
  }
}

@Test func pileQuerySearchesAllDeclaredMetadataAndFiltersContentKinds() async throws {
  let service = try #require(
    InMemoryPileQueryService(
      entries: [
        pileEntry(
          id: 1,
          title: "Café Orbit",
          subtitle: "Feature",
          secondaryMetadata: "Résumé pick",
          kind: .movie
        ),
        pileEntry(
          id: 2,
          title: "Cafe Orbit Two",
          subtitle: "Novel",
          secondaryMetadata: "Resume pick",
          kind: .book
        ),
        pileEntry(
          id: 3,
          title: "Other",
          subtitle: "Documentáry",
          secondaryMetadata: "Archive",
          kind: .movie
        ),
      ],
      pileRevision: 0
    )
  )
  let limit = try #require(PageLimit(rawValue: 20))

  let crossField = try await service.pilePage(
    matching: PileQueryDescriptor(
      searchText: "CAFE resume",
      contentKinds: [.movie],
      sort: .titleAscending
    ),
    request: PageRequest(limit: limit)
  )
  #expect(crossField.totalCount == 1)
  #expect(crossField.page.elements.map(\.id) == [stablePileEntryID(1)])

  let subtitle = try await service.pilePage(
    matching: PileQueryDescriptor(searchText: "DOCUMENTARY"),
    request: PageRequest(limit: limit)
  )
  #expect(subtitle.page.elements.map(\.id) == [stablePileEntryID(3)])
}

@Test func everyPileSortUsesDeterministicIdentityTiesAndNilProgressLast() async throws {
  let entries = [
    pileEntry(id: 5, title: "Bravo", progress: nil),
    pileEntry(id: 3, title: "Alpha", progress: 0.5),
    pileEntry(id: 1, title: "Bravo", progress: 0.5),
    pileEntry(id: 4, title: "Charlie", progress: 0.2),
    pileEntry(id: 2, title: "Alpha", progress: nil),
  ]
  let service = try #require(
    InMemoryPileQueryService(entries: entries, pileRevision: 1)
  )
  let limit = try #require(PageLimit(rawValue: 20))
  let expectations: [(PileSort, [Int])] = [
    (.manual, [5, 3, 1, 4, 2]),
    (.titleAscending, [2, 3, 1, 5, 4]),
    (.titleDescending, [4, 1, 5, 2, 3]),
    (.progressAscending, [4, 1, 3, 2, 5]),
    (.progressDescending, [1, 3, 4, 2, 5]),
  ]

  for (sort, expectedIDs) in expectations {
    let snapshot = try await service.pilePage(
      matching: PileQueryDescriptor(sort: sort),
      request: PageRequest(limit: limit)
    )
    #expect(snapshot.page.elements.map(\.id) == expectedIDs.map(stablePileEntryID))
  }
}

@Test func pileQueryKeepsATenThousandEntryResultPageBounded() async throws {
  let entries = (1...10_000).map {
    pileEntry(id: $0, title: "Entry \($0)", progress: Double($0 % 100) / 100)
  }
  let service = try #require(
    InMemoryPileQueryService(entries: entries, pileRevision: 12)
  )
  let limit = try #require(PageLimit(rawValue: PageLimit.maximum))
  let query = PileQueryDescriptor(sort: .manual)

  let first = try await service.pilePage(
    matching: query,
    request: PageRequest(limit: limit)
  )
  #expect(first.totalCount == 10_000)
  #expect(first.page.elements.count == PageLimit.maximum)
  let firstCursor = try #require(first.page.nextCursor)

  let second = try await service.pilePage(
    matching: query,
    request: PageRequest(limit: limit, cursor: firstCursor)
  )
  #expect(second.page.elements.count == PageLimit.maximum)
  #expect(Set(first.page.elements.map(\.id)).isDisjoint(with: second.page.elements.map(\.id)))
}

private func pileEntry(
  id: Int,
  title: String,
  subtitle: String = "Subtitle",
  secondaryMetadata: String = "Secondary metadata",
  kind: ContentKind = .movie,
  progress: Double? = nil
) -> PileEntryProjection {
  guard
    let projection = PileEntryProjection(
      id: stablePileEntryID(id),
      media: MediaSummary(
        id: LibraryItemID(rawValue: deterministicPileUUID(id + 20_000)),
        title: title,
        subtitle: subtitle,
        detail: "Detail",
        kind: kind,
        progressFraction: progress,
        assetName: "fixture"
      ),
      secondaryMetadata: secondaryMetadata,
      placementRevision: 0
    )
  else {
    preconditionFailure("The Pile query fixture must be valid.")
  }
  return projection
}

private func stablePileEntryID(_ id: Int) -> PileEntryID {
  PileEntryID(rawValue: deterministicPileUUID(id))
}

private func deterministicPileUUID(_ value: Int) -> UUID {
  guard
    let uuid = UUID(
      uuidString: String(format: "00000000-0000-0000-0000-%012d", value)
    )
  else {
    preconditionFailure("The deterministic Pile fixture UUID must be valid.")
  }
  return uuid
}
