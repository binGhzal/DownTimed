import DownTimedApplication
import DownTimedDomain
import DownTimedTestSupport
import Foundation
import Testing

@Test func queryPreviewCommitReloadUndoReloadIsReadYourWrites() async throws {
  let service = try #require(makePileService())
  let pageLimit = try #require(PageLimit(rawValue: 20))
  let initial = try await service.pilePage(
    matching: PileQueryDescriptor(sort: .manual),
    request: PageRequest(limit: pageLimit)
  )
  #expect(initial.page.elements.map(\.id) == [pileEntryID(1), pileEntryID(2)])

  let destination = try await eligibleDestination(listID(1), from: service)
  let request = try PileTriagePreviewRequest(
    pileEntryIDs: [pileEntryID(1)],
    action: .moveToList(destination),
    source: .app
  )
  let preview = try readyPreview(await service.previewPileTriage(request))
  #expect(preview.effects.count == 1)
  #expect(preview.effects[0].pilePlacement.removedState?.id == pileEntryID(1))
  guard
    case .created(_, let destinationListID, let destinationItemID, 0) =
      preview.effects[0].destinationPlacement
  else {
    Issue.record("Move preview must name its exact created destination placement.")
    return
  }
  #expect(destinationListID == listID(1))
  #expect(destinationItemID == itemID(1))

  let receipt = try await service.commitPileTriage(preview.preparedCommand)
  let afterCommit = try await service.pilePage(
    matching: PileQueryDescriptor(sort: .manual),
    request: PageRequest(limit: pageLimit)
  )
  #expect(afterCommit.pileRevision == 9)
  #expect(afterCommit.page.elements.map(\.id) == [pileEntryID(2)])

  _ = try await service.undoPileTriage(
    PileTriageUndoCommand(id: commandID(900), receipt: receipt, source: .app)
  )
  let afterUndo = try await service.pilePage(
    matching: PileQueryDescriptor(sort: .manual),
    request: PageRequest(limit: pageLimit)
  )
  #expect(Set(afterUndo.page.elements.map(\.id)) == [pileEntryID(1), pileEntryID(2)])
  let restored = try #require(afterUndo.page.elements.first { $0.id == pileEntryID(1) })
  #expect(restored.media.title == "First Light")
  #expect(restored.secondaryMetadata == "Book · 320 pages")
  #expect(restored.placementRevision == 3)
}

@Test func addPreviewKeepsPileAndSeparatesCreatedFromExistingMemberships() async throws {
  let existing = canonicalListEntry(id: 40, item: 1, list: 1, revision: 6)
  let service = try #require(makePileService(existingListEntries: [existing]))
  let destination = try await eligibleDestination(listID(1), from: service)
  let request = try PileTriagePreviewRequest(
    pileEntryIDs: [pileEntryID(2), pileEntryID(1)],
    action: .addToList(destination),
    source: .app
  )
  let preview = try readyPreview(await service.previewPileTriage(request))

  #expect(preview.effects.map(\.pileEntryID) == [pileEntryID(1), pileEntryID(2)])
  #expect(
    preview.effects.allSatisfy { effect in
      if case .kept = effect.pilePlacement { return true }
      return false
    })
  guard
    case .existing(let existingID, let existingListID, let existingItemID, 6) =
      preview.effects[0].destinationPlacement,
    case .created(let createdID, let createdListID, let createdItemID, 0) =
      preview.effects[1].destinationPlacement
  else {
    Issue.record("Add preview must distinguish existing and newly created memberships.")
    return
  }
  #expect(existingID == listEntryID(40))
  #expect(existingListID == listID(1))
  #expect(existingItemID == itemID(1))
  #expect(createdID != existingID)
  #expect(createdListID == listID(1))
  #expect(createdItemID == itemID(2))

  _ = try await service.commitPileTriage(preview.preparedCommand)
  let snapshot = await service.snapshot()
  #expect(snapshot.pileEntries.map(\.id) == [pileEntryID(1), pileEntryID(2)])
  #expect(snapshot.list(id: listID(1))?.entries.count == 2)
}

@Test func commitRejectsAReceiptWhoseEffectsDifferFromThePreview() async throws {
  let planningService = try #require(makePileService())
  let destination = try await eligibleDestination(listID(1), from: planningService)
  let request = try PileTriagePreviewRequest(
    pileEntryIDs: [pileEntryID(1)],
    action: .addToList(destination),
    source: .app
  )
  let preview = try readyPreview(
    await planningService.previewPileTriage(request)
  )
  guard case .created = preview.effects[0].destinationPlacement else {
    Issue.record("The fixture must preview a newly created destination placement.")
    return
  }

  let mismatchingAdapter = MismatchingPileTriageCommandService()
  await #expect(throws: PileTriageCommitValidationError.effectsMismatch) {
    try await mismatchingAdapter.commitPileTriage(preview.preparedCommand)
  }
}

@Test func movePreviewNamesExactPileRemovalAndDestinationEffects() async throws {
  let service = try #require(makePileService())
  let destination = try await eligibleDestination(listID(1), from: service)
  let request = try PileTriagePreviewRequest(
    pileEntryIDs: [pileEntryID(2)],
    action: .moveToList(destination),
    source: .app
  )
  let preview = try readyPreview(await service.previewPileTriage(request))
  let effect = try #require(preview.effects.first)

  #expect(
    effect.pilePlacement.removedState
      == canonicalPileEntry(
        id: 2,
        item: 2,
        rank: "rank:second",
        revision: 5
      )
  )
  guard
    case .created(let entryID, let destinationListID, let destinationItemID, 0) =
      effect.destinationPlacement
  else {
    Issue.record("Move preview must name one exact destination creation.")
    return
  }
  #expect(entryID == preview.preparedCommand.command.entries[0].destinationEntryID)
  #expect(destinationListID == listID(1))
  #expect(destinationItemID == itemID(2))
}

@Test func removePreviewHasNoDestinationOrUnrelatedEffects() async throws {
  let service = try #require(makePileService())
  let before = await service.snapshot()
  let request = try PileTriagePreviewRequest(
    pileEntryIDs: [pileEntryID(1)],
    action: .clearFromPile,
    source: .app
  )
  let preview = try readyPreview(await service.previewPileTriage(request))

  #expect(preview.effects[0].pilePlacement.removedState?.id == pileEntryID(1))
  #expect(preview.effects[0].destinationPlacement == .none)
  _ = try await service.commitPileTriage(preview.preparedCommand)
  let after = await service.snapshot()
  #expect(after.lists == before.lists)
  #expect(after.unrelatedState == before.unrelatedState)
}

@Test func smartMissingAndStaleDestinationsReturnTypedCorrectionWithoutMutation() async throws {
  let service = try #require(makePileService())
  let before = await service.snapshot()

  let smartRequest = try PileTriagePreviewRequest(
    pileEntryIDs: [pileEntryID(1)],
    action: .addToList(
      try #require(PileTriageListDestination(listID: listID(2), baseRevision: 3))
    ),
    source: .app
  )
  #expect(
    try await service.previewPileTriage(smartRequest)
      == .needsCorrection(.smartListDestination(listID(2)))
  )

  let missingRequest = try PileTriagePreviewRequest(
    pileEntryIDs: [pileEntryID(1)],
    action: .moveToList(
      try #require(PileTriageListDestination(listID: listID(99), baseRevision: 0))
    ),
    source: .app
  )
  #expect(
    try await service.previewPileTriage(missingRequest)
      == .needsCorrection(.destinationMissing(listID(99)))
  )

  let staleRequest = try PileTriagePreviewRequest(
    pileEntryIDs: [pileEntryID(1)],
    action: .addToList(
      try #require(PileTriageListDestination(listID: listID(1), baseRevision: 3))
    ),
    source: .app
  )
  #expect(
    try await service.previewPileTriage(staleRequest)
      == .needsCorrection(
        .staleDestination(listID: listID(1), expected: 3, actual: 4)
      )
  )
  #expect(await service.snapshot() == before)
}

@Test func mixedValidAndInvalidSelectionProducesNoPreparedCommand() async throws {
  let service = try #require(makePileService())
  let before = await service.snapshot()
  let request = try PileTriagePreviewRequest(
    pileEntryIDs: [pileEntryID(1), pileEntryID(99)],
    action: .clearFromPile,
    source: .app
  )

  #expect(
    try await service.previewPileTriage(request)
      == .needsCorrection(
        .pileEntriesMissing(
          missing: [pileEntryID(99)],
          stillValid: [pileEntryID(1)]
        )
      )
  )
  #expect(await service.snapshot() == before)
}

@Test func stateChangeAfterPreviewMakesCommitStaleAndWritesNothing() async throws {
  let service = try #require(makePileService(includeFutureProjection: true))
  let request = try PileTriagePreviewRequest(
    pileEntryIDs: [pileEntryID(1)],
    action: .clearFromPile,
    source: .app
  )
  let preview = try readyPreview(await service.previewPileTriage(request))
  try await service.simulateUnrelatedPileInsertion(canonicalPileEntry(id: 3, item: 3))
  let beforeRejectedCommit = await service.snapshot()

  await #expect(
    throws: PileTriageCommandError.stalePileRevision(expected: 8, actual: 9)
  ) {
    try await service.commitPileTriage(preview.preparedCommand)
  }
  #expect(await service.snapshot() == beforeRejectedCommit)
}

@Test func destinationChangeAfterPreviewMakesCommitStaleAndWritesNothing() async throws {
  let service = try #require(makePileService())
  let destination = try await eligibleDestination(listID(1), from: service)
  let request = try PileTriagePreviewRequest(
    pileEntryIDs: [pileEntryID(1)],
    action: .addToList(destination),
    source: .app
  )
  let preview = try readyPreview(await service.previewPileTriage(request))
  try await service.simulateUnrelatedListInsertion(
    canonicalListEntry(id: 88, item: 88, list: 1, revision: 0)
  )
  let beforeRejectedCommit = await service.snapshot()

  await #expect(
    throws: PileTriageCommandError.staleListRevision(
      listID: listID(1),
      expected: 4,
      actual: 5
    )
  ) {
    try await service.commitPileTriage(preview.preparedCommand)
  }
  #expect(await service.snapshot() == beforeRejectedCommit)
}

@Test func refreshedPreviewUpdatesRevisionFenceWithoutChangingExplicitSelection() async throws {
  let service = try #require(makePileService(includeFutureProjection: true))
  let destination = try await eligibleDestination(listID(1), from: service)
  let request = try PileTriagePreviewRequest(
    pileEntryIDs: [pileEntryID(2), pileEntryID(1)],
    action: .moveToList(destination),
    source: .app
  )
  let original = try readyPreview(await service.previewPileTriage(request))
  try await service.simulateUnrelatedPileInsertion(canonicalPileEntry(id: 3, item: 3))

  let refreshed = try readyPreview(await service.refreshPileTriagePreview(original))
  #expect(refreshed.request.pileEntryIDs == original.request.pileEntryIDs)
  #expect(refreshed.effects.map(\.pileEntryID) == [pileEntryID(1), pileEntryID(2)])
  #expect(original.preparedCommand.command.pileBaseRevision == 8)
  #expect(refreshed.preparedCommand.command.pileBaseRevision == 9)
}

@Test func refreshedPreviewPreservesStillValidExplicitSelection() async throws {
  let service = try #require(makePileService())
  let originalRequest = try PileTriagePreviewRequest(
    pileEntryIDs: [pileEntryID(1), pileEntryID(2)],
    action: .clearFromPile,
    source: .app
  )
  let original = try readyPreview(await service.previewPileTriage(originalRequest))

  let interveningRequest = try PileTriagePreviewRequest(
    pileEntryIDs: [pileEntryID(2)],
    action: .clearFromPile,
    source: .app
  )
  let intervening = try readyPreview(
    await service.previewPileTriage(interveningRequest)
  )
  _ = try await service.commitPileTriage(intervening.preparedCommand)

  #expect(
    try await service.refreshPileTriagePreview(original)
      == .needsCorrection(
        .pileEntriesMissing(
          missing: [pileEntryID(2)],
          stillValid: [pileEntryID(1)]
        )
      )
  )
}

@Test func destinationDiscoveryIsDeterministicAndExposesSmartListsAsIneligible() async throws {
  let service = try #require(makePileService(includeAdditionalLists: true))
  let first = try await service.pileTriageDestinations()
  let second = try await service.pileTriageDestinations()

  #expect(first == second)
  #expect(first.map(\.title) == ["Alpha Picks", "Alpha Smart", "Later"])
  #expect(first.map(\.kind) == [.todo, .smart, .collection])
  #expect(first[0].eligibility == .eligible)
  #expect(first[1].eligibility == .smartListReadOnly)
  #expect(first[2].eligibility == .eligible)
}

@Test func previewAndCommitNeverInterpretOpaqueRankTokens() async throws {
  let service = try #require(makePileService(rankOne: "zzz", rankTwo: "aaa"))
  let limit = try #require(PageLimit(rawValue: 20))
  let before = try await service.pilePage(
    matching: PileQueryDescriptor(sort: .manual),
    request: PageRequest(limit: limit)
  )
  #expect(before.page.elements.map(\.id) == [pileEntryID(1), pileEntryID(2)])

  let destination = try await eligibleDestination(listID(1), from: service)
  let request = try PileTriagePreviewRequest(
    pileEntryIDs: [pileEntryID(1)],
    action: .addToList(destination),
    source: .app
  )
  let preview = try readyPreview(await service.previewPileTriage(request))
  _ = try await service.commitPileTriage(preview.preparedCommand)
  let after = try await service.pilePage(
    matching: PileQueryDescriptor(sort: .manual),
    request: PageRequest(limit: limit)
  )

  #expect(after.page.elements.map(\.id) == [pileEntryID(1), pileEntryID(2)])
  #expect((await service.snapshot()).pileEntries.map(\.manualRank.rawValue) == ["zzz", "aaa"])
}

private enum PilePlanningTestError: Error {
  case expectedReadyPreview
  case destinationNotFound
  case unsupportedFakeCommand
}

private struct MismatchingPileTriageCommandService: PileTriageCommanding {
  func triagePile(_ command: PileTriageCommand) async throws -> PileTriageReceipt {
    guard case .addToList(let destination) = command.action else {
      throw PilePlanningTestError.unsupportedFakeCommand
    }
    let entries = try command.entries.map { target in
      guard let destinationEntryID = target.destinationEntryID else {
        throw PilePlanningTestError.unsupportedFakeCommand
      }
      return PileTriageEntryReceipt(
        pileEntryID: target.pileEntryID,
        itemID: target.itemID,
        pilePlacement: .kept(revision: target.pileEntryBaseRevision),
        destinationPlacement: .existing(
          entryID: destinationEntryID,
          listID: destination.listID,
          itemID: target.itemID,
          revision: 0
        )
      )
    }
    return try PileTriageReceipt(
      command: command,
      entries: entries,
      resultingPileRevision: command.pileBaseRevision,
      destinationListRevision: destination.baseRevision,
      committedAt: Date(timeIntervalSinceReferenceDate: 800_000_000)
    )
  }

  func undoPileTriage(
    _: PileTriageUndoCommand
  ) async throws -> PileTriageUndoReceipt {
    throw PilePlanningTestError.unsupportedFakeCommand
  }
}

private func readyPreview(
  _ outcome: PileTriagePreviewOutcome
) throws -> PileTriagePreview {
  guard case .ready(let preview) = outcome else {
    throw PilePlanningTestError.expectedReadyPreview
  }
  return preview
}

private func eligibleDestination(
  _ id: ListID,
  from service: InMemoryPileTriageService
) async throws -> PileTriageListDestination {
  let option = try await service.pileTriageDestinations().first { $0.id == id }
  guard let destination = option?.destination else {
    throw PilePlanningTestError.destinationNotFound
  }
  return destination
}

private func makePileService(
  existingListEntries: [CanonicalListEntryState] = [],
  includeFutureProjection: Bool = false,
  includeAdditionalLists: Bool = false,
  rankOne: String = "rank:first",
  rankTwo: String = "rank:second"
) -> InMemoryPileTriageService? {
  var lists = [
    InMemoryPileTriageList(
      id: listID(1),
      kind: .collection,
      revision: 4,
      entries: existingListEntries
    )!,
    InMemoryPileTriageList(
      id: listID(2),
      kind: .smart,
      revision: 3,
      entries: []
    )!,
  ]
  var titles: [ListID: String] = [
    listID(1): "Later",
    listID(2): "Alpha Smart",
  ]
  if includeAdditionalLists {
    lists.append(
      InMemoryPileTriageList(
        id: listID(3),
        kind: .todo,
        revision: 1,
        entries: []
      )!
    )
    titles[listID(3)] = "Alpha Picks"
  }

  let fixture = InMemoryPileTriageState(
    pileRevision: 8,
    pileEntries: [
      canonicalPileEntry(id: 1, item: 1, rank: rankOne, revision: 2),
      canonicalPileEntry(id: 2, item: 2, rank: rankTwo, revision: 5),
    ],
    lists: lists,
    unrelatedState: .init(progressRevision: 12, logEventCount: 7, metadataRevision: 22)
  )!
  var projections = [
    pileProjection(
      id: 1,
      item: 1,
      title: "First Light",
      metadata: "Book · 320 pages",
      placementRevision: 2
    ),
    pileProjection(
      id: 2,
      item: 2,
      title: "Second Wind",
      metadata: "Movie · 108 min",
      placementRevision: 5
    ),
  ]
  if includeFutureProjection {
    projections.append(
      pileProjection(
        id: 3,
        item: 3,
        title: "Third Place",
        metadata: "Game · Switch",
        placementRevision: 0
      )
    )
  }
  return InMemoryPileTriageService(
    fixture: fixture,
    projections: projections,
    listTitles: titles,
    now: { Date(timeIntervalSinceReferenceDate: 800_000_000) }
  )
}

private func pileProjection(
  id: Int,
  item: Int,
  title: String,
  metadata: String,
  placementRevision: Int
) -> PileEntryProjection {
  PileEntryProjection(
    id: pileEntryID(id),
    media: MediaSummary(
      id: itemID(item),
      title: title,
      subtitle: "Fixture subtitle",
      detail: "Fixture detail",
      kind: .book,
      progressFraction: 0.25,
      assetName: "fixture"
    ),
    secondaryMetadata: metadata,
    placementRevision: placementRevision
  )!
}

private func canonicalPileEntry(
  id: Int,
  item: Int,
  rank: String? = nil,
  revision: Int = 0
) -> CanonicalPileEntryState {
  CanonicalPileEntryState(
    id: pileEntryID(id),
    itemID: itemID(item),
    manualRank: PileEntryRankToken(rawValue: rank ?? "rank:\(id)")!,
    revision: revision
  )!
}

private func canonicalListEntry(
  id: Int,
  item: Int,
  list: Int,
  revision: Int
) -> CanonicalListEntryState {
  CanonicalListEntryState(
    id: listEntryID(id),
    listID: listID(list),
    itemID: itemID(item),
    completion: .active,
    visibility: .visible,
    manualRank: ListEntryRankToken(rawValue: "rank:\(id)")!,
    revision: revision
  )!
}

private func pileEntryID(_ value: Int) -> PileEntryID {
  PileEntryID(rawValue: deterministicUUID(value + 10_000))
}

private func itemID(_ value: Int) -> LibraryItemID {
  LibraryItemID(rawValue: deterministicUUID(value + 20_000))
}

private func listID(_ value: Int) -> ListID {
  ListID(rawValue: deterministicUUID(value + 30_000))
}

private func listEntryID(_ value: Int) -> ListEntryID {
  ListEntryID(rawValue: deterministicUUID(value + 40_000))
}

private func commandID(_ value: Int) -> CommandID {
  CommandID(rawValue: deterministicUUID(value + 50_000))
}

private func deterministicUUID(_ value: Int) -> UUID {
  UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", value))!
}
