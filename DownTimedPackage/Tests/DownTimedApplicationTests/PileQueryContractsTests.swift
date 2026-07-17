import CryptoKit
import DownTimedDomain
import Foundation
import Testing

@testable import DownTimedApplication

@Test func pageLimitEnforcesTheLocalProjectionBoundaries() throws {
  #expect(PageLimit(rawValue: 0) == nil)
  #expect(PageLimit(rawValue: -1) == nil)
  #expect(PageLimit(rawValue: PageLimit.maximum + 1) == nil)

  #expect(try #require(PageLimit(rawValue: 1)).rawValue == 1)
  #expect(
    try #require(PageLimit(rawValue: PageLimit.maximum)).rawValue == PageLimit.maximum
  )
}

@Test func pageCursorRejectsMalformedOrUnboundedOpaqueValues() throws {
  let fingerprint = try #require(
    PageQueryFingerprint(rawValue: Data(repeating: 1, count: SHA256.byteCount))
  )

  #expect(PageCursor(queryFingerprint: fingerprint, opaqueValue: Data()) == nil)
  #expect(
    PageCursor(
      queryFingerprint: fingerprint,
      opaqueValue: Data(repeating: 2, count: PageCursor.maximumOpaqueValueByteCount + 1)
    ) == nil
  )

  let cursor = try #require(
    PageCursor(
      queryFingerprint: fingerprint,
      opaqueValue: Data(repeating: 2, count: PageCursor.maximumOpaqueValueByteCount)
    )
  )
  #expect(cursor.queryFingerprint == fingerprint)
  #expect(cursor.opaqueValue.count == PageCursor.maximumOpaqueValueByteCount)
}

@Test func pageIsBoundedByItsEchoedLimitAndCannotContinueFromAnEmptyResult() throws {
  let limit = try #require(PageLimit(rawValue: 2))
  let fingerprint = try #require(
    PageQueryFingerprint(rawValue: Data(repeating: 3, count: SHA256.byteCount))
  )
  let cursor = try #require(
    PageCursor(queryFingerprint: fingerprint, opaqueValue: Data([1]))
  )

  #expect(Page(elements: [1, 2, 3], limit: limit, nextCursor: nil) == nil)
  #expect(Page<Int>(elements: [], limit: limit, nextCursor: cursor) == nil)

  let terminal = try #require(Page(elements: [1], limit: limit, nextCursor: nil))
  #expect(terminal.elements == [1])
  #expect(terminal.limit == limit)
  #expect(terminal.nextCursor == nil)

  let continuing = try #require(
    Page(elements: [1, 2], limit: limit, nextCursor: cursor)
  )
  #expect(continuing.nextCursor == cursor)
}

@Test func pileQueryNormalizesSearchAndContentKindFiltersBeforeFingerprinting() {
  let first = PileQueryDescriptor(
    searchText: "  Northbound\n  Harbor  ",
    contentKinds: [.movie, .book, .movie],
    sort: .titleAscending
  )
  let equivalent = PileQueryDescriptor(
    searchText: "Northbound Harbor",
    contentKinds: [.book, .movie],
    sort: .titleAscending
  )

  #expect(first.searchText == "Northbound Harbor")
  #expect(first.contentKinds == [.book, .movie])
  #expect(first == equivalent)
  #expect(first.fingerprint == equivalent.fingerprint)
}

@Test func pileQueryFingerprintChangesForEveryResultShapingDimension() {
  let baseline = PileQueryDescriptor()
  let changedSearch = PileQueryDescriptor(searchText: "Harbor")
  let changedFilter = PileQueryDescriptor(contentKinds: [.movie])
  let changedSort = PileQueryDescriptor(sort: .titleAscending)

  #expect(baseline.fingerprint != changedSearch.fingerprint)
  #expect(baseline.fingerprint != changedFilter.fingerprint)
  #expect(baseline.fingerprint != changedSort.fingerprint)
  #expect(changedSearch.fingerprint != changedFilter.fingerprint)
  #expect(changedFilter.fingerprint != changedSort.fingerprint)
}

@Test func pileQueryFingerprintHasAStableVersionOneCanonicalVector() {
  let descriptor = PileQueryDescriptor(
    searchText: "Northbound Harbor",
    contentKinds: [.movie, .book, .movie],
    sort: .progressDescending
  )
  let hexadecimal = descriptor.fingerprint.rawValue.map {
    String(format: "%02x", $0)
  }.joined()

  #expect(hexadecimal == "b59208d5cb41fc16c8b54f43aeddb572266a1fff3b32679b35cc31bad5e1a674")
}

@Test func pageRequestReportsAQueryBoundCursorAsStaleInsteadOfReusingIt() throws {
  let originalQuery = PileQueryDescriptor(searchText: "Harbor")
  let changedQuery = PileQueryDescriptor(searchText: "Mosslight")
  let cursor = try #require(
    PageCursor(
      queryFingerprint: originalQuery.fingerprint,
      opaqueValue: Data("entry-boundary".utf8)
    )
  )
  let request = PageRequest(
    limit: try #require(PageLimit(rawValue: 40)),
    cursor: cursor
  )

  try request.validate(for: originalQuery.fingerprint)
  #expect(
    throws: PageCursorValidationError.staleCursor(
      expectedQueryFingerprint: changedQuery.fingerprint,
      cursorQueryFingerprint: originalQuery.fingerprint
    )
  ) {
    try request.validate(for: changedQuery.fingerprint)
  }
}

@Test func pileEntryProjectionRequiresANonnegativePlacementRevision() throws {
  let media = mediaSummary(id: 501)
  let entryID = stablePileEntryID(601)

  #expect(
    PileEntryProjection(
      id: entryID,
      media: media,
      secondaryMetadata: "Movie · 2026",
      placementRevision: -1
    ) == nil
  )

  let projection = try #require(
    PileEntryProjection(
      id: entryID,
      media: media,
      secondaryMetadata: "Movie · 2026",
      placementRevision: 0
    )
  )
  #expect(projection.id == entryID)
  #expect(projection.media == media)
  #expect(projection.placementRevision == 0)
}

@Test func pilePageSnapshotEchoesTheQueryAndRejectsStaleOrInvalidPages() throws {
  let query = PileQueryDescriptor(contentKinds: [.movie], sort: .titleAscending)
  let otherQuery = PileQueryDescriptor(contentKinds: [.book], sort: .titleAscending)
  let limit = try #require(PageLimit(rawValue: 2))
  let request = PageRequest(limit: limit)
  let projection = try #require(
    PileEntryProjection(
      id: stablePileEntryID(701),
      media: mediaSummary(id: 702),
      secondaryMetadata: "Movie · 2026",
      placementRevision: 4
    )
  )
  let nextCursor = try #require(
    PageCursor(queryFingerprint: query.fingerprint, opaqueValue: Data([9]))
  )
  let staleNextCursor = try #require(
    PageCursor(queryFingerprint: otherQuery.fingerprint, opaqueValue: Data([9]))
  )

  #expect(
    PilePageSnapshot(
      pileRevision: -1,
      totalCount: 1,
      query: query,
      request: request,
      elements: [projection],
      nextCursor: nil
    ) == nil
  )
  #expect(
    PilePageSnapshot(
      pileRevision: 0,
      totalCount: 0,
      query: query,
      request: request,
      elements: [projection],
      nextCursor: nil
    ) == nil
  )
  #expect(
    PilePageSnapshot(
      pileRevision: 0,
      totalCount: 1,
      query: query,
      request: request,
      elements: [projection],
      nextCursor: staleNextCursor
    ) == nil
  )

  let snapshot = try #require(
    PilePageSnapshot(
      pileRevision: 8,
      totalCount: 12,
      query: query,
      request: request,
      elements: [projection],
      nextCursor: nextCursor
    )
  )
  #expect(snapshot.pileRevision == 8)
  #expect(snapshot.totalCount == 12)
  #expect(snapshot.query == query)
  #expect(snapshot.queryFingerprint == query.fingerprint)
  #expect(snapshot.page.elements == [projection])
  #expect(snapshot.page.limit == limit)
  #expect(snapshot.page.nextCursor == nextCursor)
}

@Test func pilePageSnapshotRejectsAStaleOrNonadvancingRequestCursor() throws {
  let query = PileQueryDescriptor()
  let otherQuery = PileQueryDescriptor(sort: .titleDescending)
  let currentCursor = try #require(
    PageCursor(queryFingerprint: query.fingerprint, opaqueValue: Data([1]))
  )
  let staleCursor = try #require(
    PageCursor(queryFingerprint: otherQuery.fingerprint, opaqueValue: Data([1]))
  )
  let limit = try #require(PageLimit(rawValue: 1))
  let projection = try #require(
    PileEntryProjection(
      id: stablePileEntryID(801),
      media: mediaSummary(id: 802),
      secondaryMetadata: "Book · 2026",
      placementRevision: 0
    )
  )

  #expect(
    PilePageSnapshot(
      pileRevision: 0,
      totalCount: 1,
      query: query,
      request: PageRequest(limit: limit, cursor: staleCursor),
      elements: [projection],
      nextCursor: nil
    ) == nil
  )
  #expect(
    PilePageSnapshot(
      pileRevision: 0,
      totalCount: 2,
      query: query,
      request: PageRequest(limit: limit, cursor: currentCursor),
      elements: [projection],
      nextCursor: currentCursor
    ) == nil
  )
}

private func mediaSummary(id: Int) -> MediaSummary {
  MediaSummary(
    id: LibraryItemID(rawValue: deterministicUUID(id)),
    title: "Northbound",
    subtitle: "Movie",
    detail: "2026",
    kind: .movie,
    progressFraction: nil,
    assetName: "film"
  )
}

private func stablePileEntryID(_ id: Int) -> PileEntryID {
  PileEntryID(rawValue: deterministicUUID(id))
}

private func deterministicUUID(_ value: Int) -> UUID {
  UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", value))!
}
