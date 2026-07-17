import DownTimedApplication
import DownTimedDomain
import DownTimedTestSupport
import Foundation
import Testing

@Test func addToListCreatesMembershipAndKeepsThePilePlacement() async throws {
  let fixture = try #require(pileTriageFixture())
  let service = InMemoryPileTriageService(fixture: fixture, now: fixedNow)
  let destination = try #require(PileTriageListDestination(listID: listID(1), baseRevision: 4))
  let command = try PileTriageCommand(
    id: commandID(1),
    pileBaseRevision: 8,
    entries: [entryTarget(1, destinationEntry: 101)],
    action: .addToList(destination),
    source: .app
  )

  let receipt = try await service.triagePile(command)
  let state = await service.snapshot()

  #expect(state.pileRevision == 8)
  #expect(state.pileEntries.map(\.id) == [pileEntryID(1), pileEntryID(2)])
  #expect(state.list(id: listID(1))?.entries.map(\.itemID).contains(itemID(1)) == true)
  #expect(receipt.command == command)
  #expect(receipt.resultingPileRevision == 8)
  #expect(receipt.destinationListRevision == 5)
  #expect(receipt.entries.map(\.pileEntryID) == [pileEntryID(1)])
  #expect(receipt.entries.map(\.itemID) == [itemID(1)])
  #expect(receipt.entries.first?.pilePlacement == .kept(revision: 2))
  #expect(
    receipt.entries.first?.destinationPlacement
      == .created(
        entryID: listEntryID(101),
        listID: listID(1),
        itemID: itemID(1),
        revision: 0
      )
  )
}

@Test func moveToListRemovesOnlyPileAndPreservesOtherItemState() async throws {
  let fixture = try #require(pileTriageFixture())
  let service = InMemoryPileTriageService(fixture: fixture, now: fixedNow)
  let unrelatedBefore = fixture.unrelatedState
  let command = try PileTriageCommand(
    id: commandID(2),
    pileBaseRevision: 8,
    entries: [entryTarget(1, destinationEntry: 102)],
    action: .moveToList(
      try #require(PileTriageListDestination(listID: listID(1), baseRevision: 4))
    ),
    source: .app
  )

  let receipt = try await service.triagePile(command)
  let state = await service.snapshot()

  #expect(state.pileEntries.map(\.id) == [pileEntryID(2)])
  #expect(state.list(id: listID(1))?.entries.map(\.itemID).contains(itemID(1)) == true)
  #expect(state.unrelatedState == unrelatedBefore)
  #expect(receipt.resultingPileRevision == 9)
  #expect(receipt.entries.first?.pilePlacement.removedState?.id == pileEntryID(1))
  #expect(receipt.entries.first?.pilePlacement.removedState?.manualRank.rawValue == "pile:1")
}

@Test func clearFromPileRemovesNoListMembershipOrUnrelatedState() async throws {
  let fixture = try #require(pileTriageFixture())
  let service = InMemoryPileTriageService(fixture: fixture, now: fixedNow)
  let listsBefore = fixture.lists
  let command = try PileTriageCommand(
    id: commandID(3),
    pileBaseRevision: 8,
    entries: [entryTarget(2)],
    action: .clearFromPile,
    source: .app
  )

  let receipt = try await service.triagePile(command)
  let state = await service.snapshot()

  #expect(state.pileEntries.map(\.id) == [pileEntryID(1)])
  #expect(state.lists == listsBefore)
  #expect(state.unrelatedState == fixture.unrelatedState)
  #expect(receipt.destinationListRevision == nil)
  #expect(
    receipt.entries.first?.destinationPlacement
      == PileTriageDestinationPlacementResult.none
  )
}

@Test func smartListDestinationIsRejectedWithoutMutation() async throws {
  let fixture = try #require(pileTriageFixture())
  let service = InMemoryPileTriageService(fixture: fixture, now: fixedNow)
  let command = try PileTriageCommand(
    id: commandID(4),
    pileBaseRevision: 8,
    entries: [entryTarget(1, destinationEntry: 104)],
    action: .addToList(
      try #require(PileTriageListDestination(listID: listID(2), baseRevision: 3))
    ),
    source: .app
  )

  await #expect(
    throws: PileTriageCommandError.smartListDestination(listID(2))
  ) {
    try await service.triagePile(command)
  }
  #expect(await service.snapshot() == fixture)
}

@Test func triageValidatesExactAggregateEntryItemAndListRevisions() async throws {
  let fixture = try #require(pileTriageFixture())
  let cases: [(PileTriageCommand, PileTriageCommandError)] = try [
    (
      PileTriageCommand(
        id: commandID(10),
        pileBaseRevision: 7,
        entries: [entryTarget(1, destinationEntry: 110)],
        action: .addToList(
          #require(PileTriageListDestination(listID: listID(1), baseRevision: 4))
        ),
        source: .app
      ),
      .stalePileRevision(expected: 7, actual: 8)
    ),
    (
      PileTriageCommand(
        id: commandID(11),
        pileBaseRevision: 8,
        entries: [entryTarget(99, item: 99, destinationEntry: 111)],
        action: .addToList(
          #require(PileTriageListDestination(listID: listID(1), baseRevision: 4))
        ),
        source: .app
      ),
      .pileEntryNotFound(pileEntryID(99))
    ),
    (
      PileTriageCommand(
        id: commandID(12),
        pileBaseRevision: 8,
        entries: [entryTarget(1, item: 2, destinationEntry: 112)],
        action: .addToList(
          #require(PileTriageListDestination(listID: listID(1), baseRevision: 4))
        ),
        source: .app
      ),
      .pileEntryItemMismatch(
        entryID: pileEntryID(1),
        expected: itemID(2),
        actual: itemID(1)
      )
    ),
    (
      PileTriageCommand(
        id: commandID(13),
        pileBaseRevision: 8,
        entries: [entryTarget(1, revision: 1, destinationEntry: 113)],
        action: .addToList(
          #require(PileTriageListDestination(listID: listID(1), baseRevision: 4))
        ),
        source: .app
      ),
      .stalePileEntryRevision(entryID: pileEntryID(1), expected: 1, actual: 2)
    ),
    (
      PileTriageCommand(
        id: commandID(14),
        pileBaseRevision: 8,
        entries: [entryTarget(1, destinationEntry: 114)],
        action: .addToList(
          #require(PileTriageListDestination(listID: listID(1), baseRevision: 3))
        ),
        source: .app
      ),
      .staleListRevision(listID: listID(1), expected: 3, actual: 4)
    ),
  ]

  for (command, expectedError) in cases {
    let service = InMemoryPileTriageService(fixture: fixture, now: fixedNow)
    await #expect(throws: expectedError) {
      try await service.triagePile(command)
    }
    #expect(await service.snapshot() == fixture)
  }
}

@Test func aBatchWithOneInvalidEntryWritesNothing() async throws {
  let fixture = try #require(pileTriageFixture())
  let service = InMemoryPileTriageService(fixture: fixture, now: fixedNow)
  let command = try PileTriageCommand(
    id: commandID(20),
    pileBaseRevision: 8,
    entries: [
      entryTarget(1, destinationEntry: 120),
      entryTarget(2, revision: 999, destinationEntry: 121),
    ],
    action: .moveToList(
      try #require(PileTriageListDestination(listID: listID(1), baseRevision: 4))
    ),
    source: .app
  )

  await #expect(
    throws: PileTriageCommandError.stalePileEntryRevision(
      entryID: pileEntryID(2),
      expected: 999,
      actual: 5
    )
  ) {
    try await service.triagePile(command)
  }
  #expect(await service.snapshot() == fixture)
}

@Test func triageCommandIsIdempotentAndRejectsAChangedPayload() async throws {
  let fixture = try #require(pileTriageFixture())
  let service = InMemoryPileTriageService(fixture: fixture, now: fixedNow)
  let destination = try #require(PileTriageListDestination(listID: listID(1), baseRevision: 4))
  let original = try PileTriageCommand(
    id: commandID(30),
    pileBaseRevision: 8,
    entries: [entryTarget(1, destinationEntry: 130)],
    action: .addToList(destination),
    source: .app
  )
  let conflictingRetry = try PileTriageCommand(
    id: commandID(30),
    pileBaseRevision: 8,
    entries: [entryTarget(1, destinationEntry: 130)],
    action: .moveToList(destination),
    source: .app
  )

  let first = try await service.triagePile(original)
  let retry = try await service.triagePile(original)
  #expect(retry == first)

  await #expect(throws: PileTriageCommandError.idempotencyConflict(commandID(30))) {
    try await service.triagePile(conflictingRetry)
  }
  #expect(await service.snapshot().pileEntries.count == 2)
}

@Test func undoRestoresOnlyOwnedPlacementsAndPreservesLaterUnrelatedChanges() async throws {
  let fixture = try #require(pileTriageFixture())
  let service = InMemoryPileTriageService(fixture: fixture, now: fixedNow)
  let triage = try PileTriageCommand(
    id: commandID(40),
    pileBaseRevision: 8,
    entries: [entryTarget(1, destinationEntry: 140)],
    action: .moveToList(
      try #require(PileTriageListDestination(listID: listID(1), baseRevision: 4))
    ),
    source: .app
  )
  let triageReceipt = try await service.triagePile(triage)

  let laterPileRank = try #require(PileEntryRankToken(rawValue: "pile:9"))
  let laterPile = try #require(
    CanonicalPileEntryState(
      id: pileEntryID(9),
      itemID: itemID(9),
      manualRank: laterPileRank,
      revision: 0
    )
  )
  let laterListEntry = canonicalListEntry(id: 149, item: 9, list: 1, revision: 0)
  try await service.simulateUnrelatedPileInsertion(laterPile)
  try await service.simulateUnrelatedListInsertion(laterListEntry)

  let undo = PileTriageUndoCommand(
    id: commandID(41),
    receipt: triageReceipt,
    source: .app
  )
  let undoReceipt = try await service.undoPileTriage(undo)
  let state = await service.snapshot()

  #expect(Set(state.pileEntries.map(\.id)) == [pileEntryID(1), pileEntryID(2), pileEntryID(9)])
  #expect(state.pileEntries.first { $0.id == pileEntryID(1) }?.revision == 3)
  #expect(state.list(id: listID(1))?.entries.map(\.id) == [listEntryID(1), listEntryID(149)])
  #expect(state.unrelatedState == fixture.unrelatedState)
  #expect(undoReceipt.restoredPileEntryIDs == [pileEntryID(1)])
  #expect(undoReceipt.removedDestinationEntryIDs == [listEntryID(140)])
  #expect(undoReceipt.resultingPileRevision == 11)
  #expect(undoReceipt.destinationListRevision == 7)
}

@Test func undoNeverInterpretsOpaqueRanksOrReordersUnrelatedPileEntries() async throws {
  let base = try #require(pileTriageFixture())
  let fixture = try #require(
    InMemoryPileTriageState(
      pileRevision: base.pileRevision,
      pileEntries: [
        canonicalPileEntry(id: 1, item: 1, rank: "rank-middle", revision: 2),
        canonicalPileEntry(id: 2, item: 2, rank: "rank-z", revision: 5),
        canonicalPileEntry(id: 3, item: 3, rank: "rank-a", revision: 7),
      ],
      lists: base.lists,
      unrelatedState: base.unrelatedState
    )
  )
  let service = InMemoryPileTriageService(fixture: fixture, now: fixedNow)
  let remove = try PileTriageCommand(
    id: commandID(42),
    pileBaseRevision: fixture.pileRevision,
    entries: [entryTarget(1)],
    action: .clearFromPile,
    source: .app
  )
  let removeReceipt = try await service.triagePile(remove)

  try await service.simulateUnrelatedPileInsertion(
    canonicalPileEntry(id: 9, item: 9, rank: "rank-b", revision: 0)
  )
  _ = try await service.undoPileTriage(
    PileTriageUndoCommand(id: commandID(43), receipt: removeReceipt, source: .app)
  )

  let state = await service.snapshot()
  #expect(
    state.pileEntries.map(\.id) == [
      pileEntryID(2),
      pileEntryID(3),
      pileEntryID(9),
      pileEntryID(1),
    ]
  )
}

@Test func undoNeverRemovesAPreexistingDestinationMembership() async throws {
  var fixture = try #require(pileTriageFixture())
  fixture = try #require(
    fixture.addingListEntry(canonicalListEntry(id: 77, item: 1, list: 1, revision: 6))
  )
  let service = InMemoryPileTriageService(fixture: fixture, now: fixedNow)
  let command = try PileTriageCommand(
    id: commandID(50),
    pileBaseRevision: 8,
    entries: [entryTarget(1, destinationEntry: 150)],
    action: .moveToList(
      try #require(PileTriageListDestination(listID: listID(1), baseRevision: 4))
    ),
    source: .app
  )

  let triageReceipt = try await service.triagePile(command)
  #expect(
    triageReceipt.entries.first?.destinationPlacement
      == .existing(
        entryID: listEntryID(77),
        listID: listID(1),
        itemID: itemID(1),
        revision: 6
      )
  )
  let undoReceipt = try await service.undoPileTriage(
    PileTriageUndoCommand(id: commandID(51), receipt: triageReceipt, source: .app)
  )
  let state = await service.snapshot()

  #expect(state.list(id: listID(1))?.entries.map(\.id).contains(listEntryID(77)) == true)
  #expect(undoReceipt.removedDestinationEntryIDs.isEmpty)
  #expect(state.pileEntries.map(\.id).contains(pileEntryID(1)))
}

@Test func staleUndoReturnsExactReviewRecoveryAndWritesNothing() async throws {
  let fixture = try #require(pileTriageFixture())
  let service = InMemoryPileTriageService(fixture: fixture, now: fixedNow)
  let command = try PileTriageCommand(
    id: commandID(60),
    pileBaseRevision: 8,
    entries: [entryTarget(1, destinationEntry: 160)],
    action: .moveToList(
      try #require(PileTriageListDestination(listID: listID(1), baseRevision: 4))
    ),
    source: .app
  )
  let receipt = try await service.triagePile(command)
  try await service.simulateListEntryRevisionChange(listEntryID(160), to: 1)
  let stateBeforeUndo = await service.snapshot()
  let expectedRecovery = PileTriageUndoRecovery(
    originalCommandID: command.id,
    conflicts: [
      .destinationEntryChanged(entryID: listEntryID(160), expectedRevision: 0, actualRevision: 1)
    ]
  )

  await #expect(
    throws: PileTriageCommandError.undoRequiresReview(expectedRecovery)
  ) {
    try await service.undoPileTriage(
      PileTriageUndoCommand(id: commandID(61), receipt: receipt, source: .app)
    )
  }
  #expect(await service.snapshot() == stateBeforeUndo)
}

@Test func triageCommandRejectsEmptyDuplicateOrMismatchedChildTargets() throws {
  let destination = try #require(
    PileTriageListDestination(listID: listID(1), baseRevision: 4)
  )

  #expect(throws: PileTriageCommandValidationError.emptyBatch) {
    try PileTriageCommand(
      id: commandID(70),
      pileBaseRevision: 8,
      entries: [],
      action: .clearFromPile,
      source: .app
    )
  }
  #expect(throws: PileTriageCommandValidationError.duplicatePileEntry(pileEntryID(1))) {
    try PileTriageCommand(
      id: commandID(71),
      pileBaseRevision: 8,
      entries: [
        entryTarget(1, destinationEntry: 171),
        entryTarget(1, item: 2, destinationEntry: 172),
      ],
      action: .addToList(destination),
      source: .app
    )
  }
  #expect(throws: PileTriageCommandValidationError.duplicateItem(itemID(1))) {
    try PileTriageCommand(
      id: commandID(72),
      pileBaseRevision: 8,
      entries: [
        entryTarget(1, destinationEntry: 173),
        entryTarget(2, item: 1, destinationEntry: 174),
      ],
      action: .moveToList(destination),
      source: .app
    )
  }
  #expect(
    throws: PileTriageCommandValidationError.missingDestinationEntry(pileEntryID(1))
  ) {
    try PileTriageCommand(
      id: commandID(73),
      pileBaseRevision: 8,
      entries: [entryTarget(1)],
      action: .addToList(destination),
      source: .app
    )
  }
  #expect(
    throws: PileTriageCommandValidationError.unexpectedDestinationEntry(pileEntryID(1))
  ) {
    try PileTriageCommand(
      id: commandID(74),
      pileBaseRevision: 8,
      entries: [entryTarget(1, destinationEntry: 175)],
      action: .clearFromPile,
      source: .app
    )
  }
  #expect(
    throws: PileTriageCommandValidationError.duplicateDestinationEntry(listEntryID(176))
  ) {
    try PileTriageCommand(
      id: commandID(75),
      pileBaseRevision: 8,
      entries: [
        entryTarget(1, destinationEntry: 176),
        entryTarget(2, destinationEntry: 176),
      ],
      action: .addToList(destination),
      source: .app
    )
  }
}

@Test func receiptOrderIsCanonicalEvenWhenSelectionOrderIsNot() async throws {
  let fixture = try #require(pileTriageFixture())
  let service = InMemoryPileTriageService(fixture: fixture, now: fixedNow)
  let command = try PileTriageCommand(
    id: commandID(76),
    pileBaseRevision: 8,
    entries: [
      entryTarget(2, destinationEntry: 178),
      entryTarget(1, destinationEntry: 177),
    ],
    action: .addToList(
      try #require(PileTriageListDestination(listID: listID(1), baseRevision: 4))
    ),
    source: .app
  )

  let receipt = try await service.triagePile(command)

  #expect(command.entries.map(\.pileEntryID) == [pileEntryID(1), pileEntryID(2)])
  #expect(receipt.entries.map(\.pileEntryID) == [pileEntryID(1), pileEntryID(2)])
  #expect(
    receipt.entries.map(\.destinationPlacement) == [
      .created(
        entryID: listEntryID(177),
        listID: listID(1),
        itemID: itemID(1),
        revision: 0
      ),
      .created(
        entryID: listEntryID(178),
        listID: listID(1),
        itemID: itemID(2),
        revision: 0
      ),
    ]
  )
}

@Test func triageCommandEncodingRoundTripsAndRejectsInvalidDurableRevisions() throws {
  let command = try PileTriageCommand(
    id: commandID(77),
    pileBaseRevision: 8,
    entries: [entryTarget(1, destinationEntry: 179)],
    action: .moveToList(
      try #require(PileTriageListDestination(listID: listID(1), baseRevision: 4))
    ),
    source: .app
  )
  let encodedCommand = try JSONEncoder().encode(command)
  #expect(try JSONDecoder().decode(PileTriageCommand.self, from: encodedCommand) == command)

  var commandObject = try #require(
    JSONSerialization.jsonObject(with: encodedCommand) as? [String: Any]
  )
  commandObject["formatVersion"] = 99
  let futureCommand = try JSONSerialization.data(withJSONObject: commandObject)
  #expect(throws: DecodingError.self) {
    try JSONDecoder().decode(PileTriageCommand.self, from: futureCommand)
  }

  let target = entryTarget(1, destinationEntry: 179)
  let encodedTarget = try JSONEncoder().encode(target)
  var targetObject = try #require(
    JSONSerialization.jsonObject(with: encodedTarget) as? [String: Any]
  )
  targetObject["pileEntryBaseRevision"] = -1
  let invalidTarget = try JSONSerialization.data(withJSONObject: targetObject)
  #expect(throws: DecodingError.self) {
    try JSONDecoder().decode(PileTriageEntryTarget.self, from: invalidTarget)
  }

  let destination = try #require(
    PileTriageListDestination(listID: listID(1), baseRevision: 4)
  )
  let encodedDestination = try JSONEncoder().encode(destination)
  var destinationObject = try #require(
    JSONSerialization.jsonObject(with: encodedDestination) as? [String: Any]
  )
  destinationObject["baseRevision"] = -1
  let invalidDestination = try JSONSerialization.data(withJSONObject: destinationObject)
  #expect(throws: DecodingError.self) {
    try JSONDecoder().decode(PileTriageListDestination.self, from: invalidDestination)
  }
}

@Test func missingListAndCollidingDestinationChildFailBeforeMutation() async throws {
  let fixture = try #require(pileTriageFixture())
  let missingListService = InMemoryPileTriageService(fixture: fixture, now: fixedNow)
  let missingListCommand = try PileTriageCommand(
    id: commandID(80),
    pileBaseRevision: 8,
    entries: [entryTarget(1, destinationEntry: 180)],
    action: .addToList(
      try #require(PileTriageListDestination(listID: listID(99), baseRevision: 0))
    ),
    source: .app
  )
  await #expect(throws: PileTriageCommandError.listNotFound(listID(99))) {
    try await missingListService.triagePile(missingListCommand)
  }
  #expect(await missingListService.snapshot() == fixture)

  let collisionService = InMemoryPileTriageService(fixture: fixture, now: fixedNow)
  let collisionCommand = try PileTriageCommand(
    id: commandID(81),
    pileBaseRevision: 8,
    entries: [entryTarget(1, destinationEntry: 1)],
    action: .moveToList(
      try #require(PileTriageListDestination(listID: listID(1), baseRevision: 4))
    ),
    source: .app
  )
  await #expect(
    throws: PileTriageCommandError.destinationEntryIdentityCollision(listEntryID(1))
  ) {
    try await collisionService.triagePile(collisionCommand)
  }
  #expect(await collisionService.snapshot() == fixture)
}

@Test func exactReceiptEncodingRejectsTamperedActionRevisions() async throws {
  let fixture = try #require(pileTriageFixture())
  let service = InMemoryPileTriageService(fixture: fixture, now: fixedNow)
  let command = try PileTriageCommand(
    id: commandID(79),
    pileBaseRevision: 8,
    entries: [entryTarget(1, destinationEntry: 179)],
    action: .moveToList(
      try #require(PileTriageListDestination(listID: listID(1), baseRevision: 4))
    ),
    source: .app
  )
  let receipt = try await service.triagePile(command)
  let encoded = try JSONEncoder().encode(receipt)

  #expect(try JSONDecoder().decode(PileTriageReceipt.self, from: encoded) == receipt)

  var object = try #require(
    JSONSerialization.jsonObject(with: encoded) as? [String: Any]
  )
  object["resultingPileRevision"] = 8
  let wrongPileRevision = try JSONSerialization.data(withJSONObject: object)
  #expect(throws: DecodingError.self) {
    try JSONDecoder().decode(PileTriageReceipt.self, from: wrongPileRevision)
  }

  object["resultingPileRevision"] = receipt.resultingPileRevision
  object["destinationListRevision"] = 4
  let wrongListRevision = try JSONSerialization.data(withJSONObject: object)
  #expect(throws: DecodingError.self) {
    try JSONDecoder().decode(PileTriageReceipt.self, from: wrongListRevision)
  }

  #expect(receipt.destinationListRevision != nil)
  object["destinationListRevision"] = receipt.destinationListRevision ?? -1
  object["formatVersion"] = 99
  let futureReceipt = try JSONSerialization.data(withJSONObject: object)
  #expect(throws: DecodingError.self) {
    try JSONDecoder().decode(PileTriageReceipt.self, from: futureReceipt)
  }
}

@Test func destinationEffectsBindIdentityAndRejectGlobalKindCollisions() throws {
  let destination = try #require(
    PileTriageListDestination(listID: listID(1), baseRevision: 4)
  )
  let command = try PileTriageCommand(
    id: commandID(801),
    pileBaseRevision: 8,
    entries: [
      entryTarget(1, destinationEntry: 801),
      entryTarget(2, destinationEntry: 802),
    ],
    action: .addToList(destination),
    source: .app
  )

  #expect(throws: PileTriageReceiptValidationError.actionMismatch) {
    try PileTriageReceipt(
      command: command,
      entries: [
        PileTriageEntryReceipt(
          pileEntryID: pileEntryID(1),
          itemID: itemID(1),
          pilePlacement: .kept(revision: 2),
          destinationPlacement: .existing(
            entryID: listEntryID(901),
            listID: listID(99),
            itemID: itemID(1),
            revision: 0
          )
        ),
        PileTriageEntryReceipt(
          pileEntryID: pileEntryID(2),
          itemID: itemID(2),
          pilePlacement: .kept(revision: 5),
          destinationPlacement: .created(
            entryID: listEntryID(802),
            listID: listID(1),
            itemID: itemID(2),
            revision: 0
          )
        ),
      ],
      resultingPileRevision: 8,
      destinationListRevision: 5,
      committedAt: fixedNow()
    )
  }

  #expect(
    throws: PileTriageReceiptValidationError.existingCreatedDestinationCollision(
      listEntryID(802)
    )
  ) {
    try PileTriageReceipt(
      command: command,
      entries: [
        PileTriageEntryReceipt(
          pileEntryID: pileEntryID(1),
          itemID: itemID(1),
          pilePlacement: .kept(revision: 2),
          destinationPlacement: .existing(
            entryID: listEntryID(802),
            listID: listID(1),
            itemID: itemID(1),
            revision: 0
          )
        ),
        PileTriageEntryReceipt(
          pileEntryID: pileEntryID(2),
          itemID: itemID(2),
          pilePlacement: .kept(revision: 5),
          destinationPlacement: .created(
            entryID: listEntryID(802),
            listID: listID(1),
            itemID: itemID(2),
            revision: 0
          )
        ),
      ],
      resultingPileRevision: 8,
      destinationListRevision: 5,
      committedAt: fixedNow()
    )
  }

  #expect(
    throws: PileTriageReceiptValidationError.duplicateDestinationPlacement(
      listEntryID(903)
    )
  ) {
    try PileTriageReceipt(
      command: command,
      entries: [
        PileTriageEntryReceipt(
          pileEntryID: pileEntryID(1),
          itemID: itemID(1),
          pilePlacement: .kept(revision: 2),
          destinationPlacement: .existing(
            entryID: listEntryID(903),
            listID: listID(1),
            itemID: itemID(1),
            revision: 0
          )
        ),
        PileTriageEntryReceipt(
          pileEntryID: pileEntryID(2),
          itemID: itemID(2),
          pilePlacement: .kept(revision: 5),
          destinationPlacement: .existing(
            entryID: listEntryID(903),
            listID: listID(1),
            itemID: itemID(2),
            revision: 0
          )
        ),
      ],
      resultingPileRevision: 8,
      destinationListRevision: 4,
      committedAt: fixedNow()
    )
  }
}

@Test func undoReceiptHasExactVersionedAndRevisionBoundInvariants() async throws {
  let fixture = try #require(pileTriageFixture())
  let service = InMemoryPileTriageService(fixture: fixture, now: fixedNow)
  let triage = try PileTriageCommand(
    id: commandID(803),
    pileBaseRevision: 8,
    entries: [entryTarget(1, destinationEntry: 803)],
    action: .moveToList(
      try #require(PileTriageListDestination(listID: listID(1), baseRevision: 4))
    ),
    source: .app
  )
  let triageReceipt = try await service.triagePile(triage)
  let undoCommand = PileTriageUndoCommand(
    id: commandID(804),
    receipt: triageReceipt,
    source: .app
  )
  let receipt = try await service.undoPileTriage(undoCommand)

  #expect(receipt.pileBaseRevision == 9)
  #expect(receipt.resultingPileRevision == 10)
  #expect(receipt.destinationListBaseRevision == 5)
  #expect(receipt.destinationListRevision == 6)
  let encoded = try JSONEncoder().encode(receipt)
  #expect(try JSONDecoder().decode(PileTriageUndoReceipt.self, from: encoded) == receipt)

  #expect(throws: PileTriageUndoReceiptValidationError.restoredPileEntryMismatch) {
    try PileTriageUndoReceipt(
      command: undoCommand,
      restoredPileEntryIDs: [],
      removedDestinationEntryIDs: receipt.removedDestinationEntryIDs,
      pileBaseRevision: receipt.pileBaseRevision,
      resultingPileRevision: receipt.pileBaseRevision,
      destinationListBaseRevision: receipt.destinationListBaseRevision,
      destinationListRevision: receipt.destinationListRevision,
      committedAt: fixedNow()
    )
  }
  #expect(throws: PileTriageUndoReceiptValidationError.removedDestinationEntryMismatch) {
    try PileTriageUndoReceipt(
      command: undoCommand,
      restoredPileEntryIDs: receipt.restoredPileEntryIDs,
      removedDestinationEntryIDs: [],
      pileBaseRevision: receipt.pileBaseRevision,
      resultingPileRevision: receipt.resultingPileRevision,
      destinationListBaseRevision: receipt.destinationListBaseRevision,
      destinationListRevision: receipt.destinationListBaseRevision,
      committedAt: fixedNow()
    )
  }
  #expect(
    throws: PileTriageUndoReceiptValidationError.duplicateRestoredPileEntry(pileEntryID(1))
  ) {
    try PileTriageUndoReceipt(
      command: undoCommand,
      restoredPileEntryIDs: [pileEntryID(1), pileEntryID(1)],
      removedDestinationEntryIDs: receipt.removedDestinationEntryIDs,
      pileBaseRevision: receipt.pileBaseRevision,
      resultingPileRevision: receipt.resultingPileRevision,
      destinationListBaseRevision: receipt.destinationListBaseRevision,
      destinationListRevision: receipt.destinationListRevision,
      committedAt: fixedNow()
    )
  }
  #expect(
    throws: PileTriageUndoReceiptValidationError.duplicateRemovedDestinationEntry(
      listEntryID(803)
    )
  ) {
    try PileTriageUndoReceipt(
      command: undoCommand,
      restoredPileEntryIDs: receipt.restoredPileEntryIDs,
      removedDestinationEntryIDs: [listEntryID(803), listEntryID(803)],
      pileBaseRevision: receipt.pileBaseRevision,
      resultingPileRevision: receipt.resultingPileRevision,
      destinationListBaseRevision: receipt.destinationListBaseRevision,
      destinationListRevision: receipt.destinationListRevision,
      committedAt: fixedNow()
    )
  }
  #expect(
    throws: PileTriageUndoReceiptValidationError.resultingPileRevisionMismatch(
      expected: 10,
      actual: 9
    )
  ) {
    try PileTriageUndoReceipt(
      command: undoCommand,
      restoredPileEntryIDs: receipt.restoredPileEntryIDs,
      removedDestinationEntryIDs: receipt.removedDestinationEntryIDs,
      pileBaseRevision: receipt.pileBaseRevision,
      resultingPileRevision: receipt.pileBaseRevision,
      destinationListBaseRevision: receipt.destinationListBaseRevision,
      destinationListRevision: receipt.destinationListRevision,
      committedAt: fixedNow()
    )
  }
  #expect(throws: PileTriageUndoReceiptValidationError.nonFiniteCommittedAt) {
    try PileTriageUndoReceipt(
      command: undoCommand,
      restoredPileEntryIDs: receipt.restoredPileEntryIDs,
      removedDestinationEntryIDs: receipt.removedDestinationEntryIDs,
      pileBaseRevision: receipt.pileBaseRevision,
      resultingPileRevision: receipt.resultingPileRevision,
      destinationListBaseRevision: receipt.destinationListBaseRevision,
      destinationListRevision: receipt.destinationListRevision,
      committedAt: Date(timeIntervalSinceReferenceDate: .infinity)
    )
  }

  var object = try #require(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
  object["formatVersion"] = 99
  let futureReceipt = try JSONSerialization.data(withJSONObject: object)
  #expect(throws: DecodingError.self) {
    try JSONDecoder().decode(PileTriageUndoReceipt.self, from: futureReceipt)
  }

  object["formatVersion"] = PileTriageUndoReceipt.currentFormatVersion
  object["restoredPileEntryIDs"] = []
  let missingRestoration = try JSONSerialization.data(withJSONObject: object)
  #expect(throws: DecodingError.self) {
    try JSONDecoder().decode(PileTriageUndoReceipt.self, from: missingRestoration)
  }
}

@Test func aFailedCommandReplaysTheSameFailureAndReservesItsID() async throws {
  let fixture = try #require(pileTriageFixture())
  let service = InMemoryPileTriageService(fixture: fixture, now: fixedNow)
  let failed = try PileTriageCommand(
    id: commandID(82),
    pileBaseRevision: 7,
    entries: [entryTarget(1)],
    action: .clearFromPile,
    source: .app
  )
  let expectedFailure = PileTriageCommandError.stalePileRevision(expected: 7, actual: 8)

  await #expect(throws: expectedFailure) {
    try await service.triagePile(failed)
  }
  try await service.simulateUnrelatedPileInsertion(
    canonicalPileEntry(id: 9, item: 9, rank: "pile:9", revision: 0)
  )
  await #expect(throws: expectedFailure) {
    try await service.triagePile(failed)
  }

  let changedPayload = try PileTriageCommand(
    id: failed.id,
    pileBaseRevision: 9,
    entries: [entryTarget(1, destinationEntry: 182)],
    action: .addToList(
      try #require(PileTriageListDestination(listID: listID(1), baseRevision: 4))
    ),
    source: .app
  )
  await #expect(throws: PileTriageCommandError.idempotencyConflict(failed.id)) {
    try await service.triagePile(changedPayload)
  }
}

@Test func addAndClearHaveExactPlacementOwnedUndo() async throws {
  let fixture = try #require(pileTriageFixture())
  let addService = InMemoryPileTriageService(fixture: fixture, now: fixedNow)
  let add = try PileTriageCommand(
    id: commandID(83),
    pileBaseRevision: 8,
    entries: [entryTarget(1, destinationEntry: 183)],
    action: .addToList(
      try #require(PileTriageListDestination(listID: listID(1), baseRevision: 4))
    ),
    source: .app
  )
  let addReceipt = try await addService.triagePile(add)
  let addUndo = try await addService.undoPileTriage(
    PileTriageUndoCommand(id: commandID(84), receipt: addReceipt, source: .app)
  )
  let addState = await addService.snapshot()
  #expect(addState.pileEntries == fixture.pileEntries)
  #expect(addState.list(id: listID(1))?.entries.map(\.id) == [listEntryID(1)])
  #expect(addUndo.restoredPileEntryIDs.isEmpty)
  #expect(addUndo.removedDestinationEntryIDs == [listEntryID(183)])
  #expect(addUndo.resultingPileRevision == 8)
  #expect(addUndo.destinationListRevision == 6)

  let clearService = InMemoryPileTriageService(fixture: fixture, now: fixedNow)
  let clear = try PileTriageCommand(
    id: commandID(85),
    pileBaseRevision: 8,
    entries: [entryTarget(1)],
    action: .clearFromPile,
    source: .app
  )
  let clearReceipt = try await clearService.triagePile(clear)
  let clearUndo = try await clearService.undoPileTriage(
    PileTriageUndoCommand(id: commandID(86), receipt: clearReceipt, source: .app)
  )
  let clearState = await clearService.snapshot()
  #expect(clearState.pileEntries.map(\.id) == [pileEntryID(2), pileEntryID(1)])
  #expect(clearState.pileEntries.first { $0.id == pileEntryID(1) }?.revision == 3)
  #expect(clearState.lists == fixture.lists)
  #expect(clearUndo.restoredPileEntryIDs == [pileEntryID(1)])
  #expect(clearUndo.removedDestinationEntryIDs.isEmpty)
  #expect(clearUndo.resultingPileRevision == 10)
}

@Test func undoIsIdempotentAndRejectsAChangedPayload() async throws {
  let fixture = try #require(pileTriageFixture())
  let service = InMemoryPileTriageService(fixture: fixture, now: fixedNow)
  let triage = try PileTriageCommand(
    id: commandID(87),
    pileBaseRevision: 8,
    entries: [entryTarget(1)],
    action: .clearFromPile,
    source: .app
  )
  let triageReceipt = try await service.triagePile(triage)
  let undo = PileTriageUndoCommand(
    id: commandID(88),
    receipt: triageReceipt,
    source: .app
  )

  let first = try await service.undoPileTriage(undo)
  #expect(try await service.undoPileTriage(undo) == first)

  let changedReceipt = try PileTriageReceipt(
    command: triageReceipt.command,
    entries: triageReceipt.entries,
    resultingPileRevision: triageReceipt.resultingPileRevision,
    destinationListRevision: triageReceipt.destinationListRevision,
    committedAt: triageReceipt.committedAt.addingTimeInterval(1)
  )
  let conflictingUndo = PileTriageUndoCommand(
    id: undo.id,
    receipt: changedReceipt,
    source: .app
  )
  await #expect(throws: PileTriageCommandError.idempotencyConflict(undo.id)) {
    try await service.undoPileTriage(conflictingUndo)
  }
}

@Test func everyRevisionOverflowFailsClosedWithoutPartialMutation() async throws {
  let pileOverflowFixture = try #require(pileTriageFixture(pileRevision: .max))
  let pileOverflowService = InMemoryPileTriageService(
    fixture: pileOverflowFixture,
    now: fixedNow
  )
  let clear = try PileTriageCommand(
    id: commandID(90),
    pileBaseRevision: .max,
    entries: [entryTarget(1)],
    action: .clearFromPile,
    source: .app
  )
  await #expect(throws: PileTriageCommandError.corruptState) {
    try await pileOverflowService.triagePile(clear)
  }
  #expect(await pileOverflowService.snapshot() == pileOverflowFixture)

  let listOverflowFixture = try #require(pileTriageFixture(listRevision: .max))
  let listOverflowService = InMemoryPileTriageService(
    fixture: listOverflowFixture,
    now: fixedNow
  )
  let add = try PileTriageCommand(
    id: commandID(91),
    pileBaseRevision: 8,
    entries: [entryTarget(1, destinationEntry: 191)],
    action: .addToList(
      try #require(PileTriageListDestination(listID: listID(1), baseRevision: .max))
    ),
    source: .app
  )
  await #expect(throws: PileTriageCommandError.corruptState) {
    try await listOverflowService.triagePile(add)
  }
  #expect(await listOverflowService.snapshot() == listOverflowFixture)

  let restoreOverflowFixture = try #require(pileTriageFixture(firstEntryRevision: .max))
  let restoreOverflowService = InMemoryPileTriageService(
    fixture: restoreOverflowFixture,
    now: fixedNow
  )
  let removeForUndo = try PileTriageCommand(
    id: commandID(92),
    pileBaseRevision: 8,
    entries: [entryTarget(1, revision: .max)],
    action: .clearFromPile,
    source: .app
  )
  let removeReceipt = try await restoreOverflowService.triagePile(removeForUndo)
  let beforeUndo = await restoreOverflowService.snapshot()
  await #expect(throws: PileTriageCommandError.corruptState) {
    try await restoreOverflowService.undoPileTriage(
      PileTriageUndoCommand(id: commandID(93), receipt: removeReceipt, source: .app)
    )
  }
  #expect(await restoreOverflowService.snapshot() == beforeUndo)
}

private let fixedNow: @Sendable () -> Date = {
  Date(timeIntervalSinceReferenceDate: 800_000_000)
}

private func pileTriageFixture(
  pileRevision: Int = 8,
  listRevision: Int = 4,
  firstEntryRevision: Int = 2
) -> InMemoryPileTriageState? {
  InMemoryPileTriageState(
    pileRevision: pileRevision,
    pileEntries: [
      canonicalPileEntry(
        id: 1,
        item: 1,
        rank: "pile:1",
        revision: firstEntryRevision
      ),
      canonicalPileEntry(id: 2, item: 2, rank: "pile:2", revision: 5),
    ],
    lists: [
      InMemoryPileTriageList(
        id: listID(1),
        kind: .collection,
        revision: listRevision,
        entries: [canonicalListEntry(id: 1, item: 3, list: 1, revision: 2)]
      )!,
      InMemoryPileTriageList(
        id: listID(2),
        kind: .smart,
        revision: 3,
        entries: []
      )!,
    ],
    unrelatedState: .init(progressRevision: 12, logEventCount: 7, metadataRevision: 22)
  )
}

private func canonicalPileEntry(
  id: Int,
  item: Int,
  rank: String,
  revision: Int
) -> CanonicalPileEntryState {
  guard
    let rank = PileEntryRankToken(rawValue: rank),
    let state = CanonicalPileEntryState(
      id: pileEntryID(id),
      itemID: itemID(item),
      manualRank: rank,
      revision: revision
    )
  else {
    preconditionFailure("Pile fixture state must be valid.")
  }
  return state
}

private func canonicalListEntry(
  id: Int,
  item: Int,
  list: Int,
  revision: Int
) -> CanonicalListEntryState {
  guard
    let rank = ListEntryRankToken(rawValue: "list:\(id)"),
    let state = CanonicalListEntryState(
      id: listEntryID(id),
      listID: listID(list),
      itemID: itemID(item),
      completion: .active,
      visibility: .visible,
      manualRank: rank,
      revision: revision
    )
  else {
    preconditionFailure("List fixture state must be valid.")
  }
  return state
}

private func entryTarget(
  _ id: Int,
  item: Int? = nil,
  revision: Int? = nil,
  destinationEntry: Int? = nil
) -> PileTriageEntryTarget {
  guard
    let target = PileTriageEntryTarget(
      pileEntryID: pileEntryID(id),
      itemID: itemID(item ?? id),
      pileEntryBaseRevision: revision ?? (id == 1 ? 2 : 5),
      destinationEntryID: destinationEntry.map(listEntryID)
    )
  else {
    preconditionFailure("Pile target fixture must be valid.")
  }
  return target
}

private func commandID(_ value: Int) -> CommandID {
  CommandID(rawValue: deterministicTriageUUID(value + 1_000))
}

private func pileEntryID(_ value: Int) -> PileEntryID {
  PileEntryID(rawValue: deterministicTriageUUID(value + 2_000))
}

private func listEntryID(_ value: Int) -> ListEntryID {
  ListEntryID(rawValue: deterministicTriageUUID(value + 3_000))
}

private func itemID(_ value: Int) -> LibraryItemID {
  LibraryItemID(rawValue: deterministicTriageUUID(value + 4_000))
}

private func listID(_ value: Int) -> ListID {
  ListID(rawValue: deterministicTriageUUID(value + 5_000))
}

private func deterministicTriageUUID(_ value: Int) -> UUID {
  guard
    let uuid = UUID(
      uuidString: String(format: "00000000-0000-0000-0002-%012d", value)
    )
  else {
    preconditionFailure("The deterministic Pile triage UUID must be valid.")
  }
  return uuid
}
