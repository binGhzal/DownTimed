import DownTimedApplication
import DownTimedDomain
import Foundation
import Testing

@testable import DownTimedFeature

@MainActor
@Test func pileStoreLoadsAValidatedFirstPage() async throws {
  let service = PileQueryProbe(entries: pileEntries(count: 5))
  let store = PileFeatureStore(service: service, pageLimit: try #require(PageLimit(rawValue: 2)))

  await store.load()

  #expect(store.phase == .ready)
  #expect(store.entries.map(\.media.title) == ["Item 0", "Item 1"])
  #expect(store.totalCount == 5)
  #expect(store.hasMore)
  #expect(store.issue == nil)
  #expect(await service.requests().count == 1)
}

@MainActor
@Test func pileStoreLoadsAnotherPageWithoutReplacingVisibleEntries() async throws {
  let service = PileQueryProbe(entries: pileEntries(count: 5))
  let store = PileFeatureStore(service: service, pageLimit: try #require(PageLimit(rawValue: 2)))
  await store.load()

  await store.loadNextPage()

  #expect(store.entries.map(\.media.title) == ["Item 0", "Item 1", "Item 2", "Item 3"])
  #expect(store.totalCount == 5)
  #expect(store.hasMore)
  #expect(store.issue == nil)
}

@MainActor
@Test func pileStoreRejectsAnOverlappingPageAndPreservesTheLoadedPage() async throws {
  let service = PileQueryProbe(
    entries: pileEntries(count: 4),
    corruptSecondPageWithDuplicate: true
  )
  let store = PileFeatureStore(service: service, pageLimit: try #require(PageLimit(rawValue: 2)))
  await store.load()

  await store.loadNextPage()

  #expect(store.entries.map(\.media.title) == ["Item 0", "Item 1"])
  #expect(store.issue == .loadMoreFailed)
  #expect(store.hasMore)
}

@MainActor
@Test func pileStoreRejectsAPageWhoseCumulativeEntriesExceedTotalCount() async throws {
  let service = PileQueryProbe(
    entries: pileEntries(count: 4),
    reportedTotalCount: 3
  )
  let store = PileFeatureStore(service: service, pageLimit: try #require(PageLimit(rawValue: 2)))
  await store.load()
  let originalCursor = store.nextCursor

  await store.loadNextPage()

  #expect(store.entries.map(\.media.title) == ["Item 0", "Item 1"])
  #expect(store.totalCount == 3)
  #expect(store.nextCursor == originalCursor)
  #expect(store.issue == .loadMoreFailed)
}

@MainActor
@Test func pileStoreRejectsCursorPresenceThatDisagreesWithLoadedTotal() async throws {
  let terminalTooSoon = PileFeatureStore(
    service: PileQueryProbe(
      entries: pileEntries(count: 2),
      reportedTotalCount: 3
    ),
    pageLimit: try #require(PageLimit(rawValue: 2))
  )
  await terminalTooSoon.load()
  #expect(terminalTooSoon.phase == .failed)
  #expect(terminalTooSoon.issue == .loadingFailed)

  let cursorAfterTotal = PileFeatureStore(
    service: PileQueryProbe(
      entries: pileEntries(count: 2),
      forceNextCursorCalls: [1]
    ),
    pageLimit: try #require(PageLimit(rawValue: 2))
  )
  await cursorAfterTotal.load()
  #expect(cursorAfterTotal.phase == .failed)
  #expect(cursorAfterTotal.issue == .loadingFailed)
}

@MainActor
@Test func pileStoreQueryChangeDiscardsTheOldCursorAndVisibleResults() async throws {
  let service = PileQueryProbe(entries: pileEntries(count: 5))
  let store = PileFeatureStore(service: service, pageLimit: try #require(PageLimit(rawValue: 2)))
  await store.load()
  let changed = PileQueryDescriptor(searchText: "Item 4")

  await store.apply(query: changed)

  #expect(store.query == changed)
  #expect(store.entries.map(\.media.title) == ["Item 4"])
  #expect(store.totalCount == 1)
  #expect(!store.hasMore)
  let requests = await service.requests()
  #expect(requests.count == 2)
  #expect(requests.last?.request.cursor == nil)
}

@MainActor
@Test func pileStoreFirstPageFailureIsRetryableWithoutDiagnosticLeakage() async throws {
  let service = PileQueryProbe(entries: pileEntries(count: 2), failCalls: [1])
  let store = PileFeatureStore(service: service, pageLimit: try #require(PageLimit(rawValue: 2)))

  await store.load()
  #expect(store.phase == .failed)
  #expect(store.issue == .loadingFailed)
  #expect(store.issue?.message.contains("PRIVATE-DIAGNOSTIC") == false)

  await store.load()
  #expect(store.phase == .ready)
  #expect(store.entries.count == 2)
  #expect(store.issue == nil)
}

private actor PileQueryProbe: PileQuerying {
  struct RecordedRequest: Sendable {
    let query: PileQueryDescriptor
    let request: PageRequest
  }

  enum ProbeError: Error {
    case privateDiagnostic(String)
  }

  private let entries: [PileEntryProjection]
  private let failCalls: Set<Int>
  private let corruptSecondPageWithDuplicate: Bool
  private let reportedTotalCount: Int?
  private let forceNextCursorCalls: Set<Int>
  private var recorded: [RecordedRequest] = []

  init(
    entries: [PileEntryProjection],
    failCalls: Set<Int> = [],
    corruptSecondPageWithDuplicate: Bool = false,
    reportedTotalCount: Int? = nil,
    forceNextCursorCalls: Set<Int> = []
  ) {
    self.entries = entries
    self.failCalls = failCalls
    self.corruptSecondPageWithDuplicate = corruptSecondPageWithDuplicate
    self.reportedTotalCount = reportedTotalCount
    self.forceNextCursorCalls = forceNextCursorCalls
  }

  func pilePage(
    matching query: PileQueryDescriptor,
    request: PageRequest
  ) async throws -> PilePageSnapshot {
    recorded.append(RecordedRequest(query: query, request: request))
    let call = recorded.count
    if failCalls.contains(call) {
      throw ProbeError.privateDiagnostic("PRIVATE-DIAGNOSTIC")
    }
    try request.validate(for: query.fingerprint)

    let filtered = entries.filter { entry in
      let matchesSearch =
        query.searchText.map {
          entry.media.title.localizedCaseInsensitiveContains($0)
        } ?? true
      let matchesKind = query.contentKinds.isEmpty || query.contentKinds.contains(entry.media.kind)
      return matchesSearch && matchesKind
    }
    let offset: Int
    if let cursor = request.cursor {
      offset = Int(String(decoding: cursor.opaqueValue, as: UTF8.self)) ?? 0
    } else {
      offset = 0
    }
    let end = min(offset + request.limit.rawValue, filtered.count)
    var pageEntries = Array(filtered[offset..<end])
    if corruptSecondPageWithDuplicate, offset > 0, let first = entries.first {
      pageEntries[0] = first
    }
    let nextCursor: PageCursor?
    if end < filtered.count || forceNextCursorCalls.contains(call) {
      nextCursor = PageCursor(
        queryFingerprint: query.fingerprint,
        opaqueValue: Data(String(end).utf8)
      )
    } else {
      nextCursor = nil
    }
    return try #require(
      PilePageSnapshot(
        pileRevision: 0,
        totalCount: reportedTotalCount ?? filtered.count,
        query: query,
        request: request,
        elements: pageEntries,
        nextCursor: nextCursor
      )
    )
  }

  func requests() -> [RecordedRequest] { recorded }
}

private func pileEntries(count: Int) -> [PileEntryProjection] {
  (0..<count).map { index in
    PileEntryProjection(
      id: PileEntryID(rawValue: pileUUID(1_000 + index)),
      media: MediaSummary(
        id: LibraryItemID(rawValue: pileUUID(2_000 + index)),
        title: "Item \(index)",
        subtitle: "Book",
        detail: "Not started",
        kind: .book,
        progressFraction: nil,
        assetName: "book"
      ),
      secondaryMetadata: "Book",
      placementRevision: 0
    )!
  }
}

private func pileUUID(_ value: Int) -> UUID {
  UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", value))!
}
