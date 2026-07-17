import DownTimedApplication
import DownTimedDomain
import DownTimedTestSupport
import Foundation
import Testing

@testable import DownTimedFeature

@MainActor
@Test func pilePresentationCacheRetainsOneModelAcrossAdaptiveCompositionSwaps() async throws {
  let entries = pilePresentationEntries()
  let service = try #require(
    InMemoryPileQueryService(entries: entries, pileRevision: 7)
  )
  let cache = PilePresentationCache()

  // Compact navigation asks for the Pile presentation first.
  let compactModel = cache.model(for: service)
  await compactModel.store.load()
  compactModel.searchText = "North"
  compactModel.selectedKinds = Set([ContentKind.book, ContentKind.television])
  compactModel.sort = PileSort.progressDescending
  compactModel.scrollAnchor = entries[1].id

  // Swapping to the split composition rebuilds the route view. The cache must
  // hand that new view the same reference model instead of a fresh @State tree.
  let splitModel = cache.model(for: service)

  #expect(splitModel === compactModel)
  #expect(splitModel.store === compactModel.store)
  #expect(splitModel.store.phase == PileFeaturePhase.ready)
  #expect(splitModel.store.entries.map { $0.id } == entries.map { $0.id })
  #expect(splitModel.searchText == "North")
  #expect(
    splitModel.selectedKinds
      == Set([ContentKind.book, ContentKind.television])
  )
  #expect(splitModel.sort == PileSort.progressDescending)
  #expect(splitModel.scrollAnchor == entries[1].id)

  // A second width/orientation change back to compact must remain lossless.
  #expect(cache.model(for: service) === compactModel)
}

@MainActor
@Test func pilePresentationCacheIsSceneScopedAndStartsFromNeutralUIState() throws {
  let entries = pilePresentationEntries()
  let service = try #require(
    InMemoryPileQueryService(entries: entries, pileRevision: 7)
  )
  let firstCache = PilePresentationCache()
  let secondCache = PilePresentationCache()
  let firstModel = firstCache.model(for: service)

  firstModel.searchText = "Private scene state"
  firstModel.selectedKinds = Set([ContentKind.game])
  firstModel.sort = PileSort.titleDescending
  firstModel.scrollAnchor = entries.last?.id

  let secondModel = secondCache.model(for: service)

  #expect(secondModel !== firstModel)
  #expect(secondModel.store !== firstModel.store)
  #expect(secondModel.searchText.isEmpty)
  #expect(secondModel.selectedKinds.isEmpty)
  #expect(secondModel.sort == PileSort.manual)
  #expect(secondModel.scrollAnchor == nil)
  #expect(secondModel.store.phase == PileFeaturePhase.idle)
}

private func pilePresentationEntries() -> [PileEntryProjection] {
  [
    pilePresentationEntry(
      offset: 1,
      title: "Harbor of Paper Suns",
      kind: .book,
      progress: 0.36
    ),
    pilePresentationEntry(
      offset: 2,
      title: "Northbound Static",
      kind: .television,
      progress: 0.40
    ),
    pilePresentationEntry(
      offset: 3,
      title: "Mosslight Circuit",
      kind: .game,
      progress: 0.15
    ),
  ]
}

private func pilePresentationEntry(
  offset: Int,
  title: String,
  kind: ContentKind,
  progress: Double
) -> PileEntryProjection {
  PileEntryProjection(
    id: PileEntryID(rawValue: pilePresentationUUID(1_000 + offset)),
    media: MediaSummary(
      id: LibraryItemID(rawValue: pilePresentationUUID(2_000 + offset)),
      title: title,
      subtitle: kind.trackerTitle,
      detail: progress.formatted(.percent.precision(.fractionLength(0))),
      kind: kind,
      progressFraction: progress,
      assetName: "pile-presentation-test"
    ),
    secondaryMetadata: kind.trackerTitle,
    placementRevision: 0
  )!
}

private func pilePresentationUUID(_ value: Int) -> UUID {
  UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", value))!
}
