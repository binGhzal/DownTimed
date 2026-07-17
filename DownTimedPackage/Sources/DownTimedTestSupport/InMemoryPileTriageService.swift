import DownTimedApplication
import DownTimedDomain
import Foundation

public struct InMemoryPileTriageUnrelatedState: Equatable, Sendable {
  public let progressRevision: Int
  public let logEventCount: Int
  public let metadataRevision: Int

  public init(progressRevision: Int, logEventCount: Int, metadataRevision: Int) {
    self.progressRevision = progressRevision
    self.logEventCount = logEventCount
    self.metadataRevision = metadataRevision
  }
}

public struct InMemoryPileTriageList: Equatable, Sendable {
  public let id: ListID
  public let kind: DowntimeListKind
  public let revision: Int
  public let entries: [CanonicalListEntryState]

  public init?(
    id: ListID,
    kind: DowntimeListKind,
    revision: Int,
    entries: [CanonicalListEntryState]
  ) {
    guard revision >= 0 else { return nil }
    guard entries.allSatisfy({ $0.listID == id }) else { return nil }
    guard Set(entries.map(\.id)).count == entries.count else { return nil }
    guard Set(entries.map(\.itemID)).count == entries.count else { return nil }
    guard kind.acceptsExplicitPlacement || entries.isEmpty else { return nil }
    self.id = id
    self.kind = kind
    self.revision = revision
    self.entries = entries
  }
}

public struct InMemoryPileTriageState: Equatable, Sendable {
  public let pileRevision: Int
  public let pileEntries: [CanonicalPileEntryState]
  public let lists: [InMemoryPileTriageList]
  public let unrelatedState: InMemoryPileTriageUnrelatedState

  public init?(
    pileRevision: Int,
    pileEntries: [CanonicalPileEntryState],
    lists: [InMemoryPileTriageList],
    unrelatedState: InMemoryPileTriageUnrelatedState
  ) {
    guard pileRevision >= 0 else { return nil }
    guard Set(pileEntries.map(\.id)).count == pileEntries.count else { return nil }
    guard Set(pileEntries.map(\.itemID)).count == pileEntries.count else { return nil }
    guard Set(lists.map(\.id)).count == lists.count else { return nil }
    let allListEntryIDs = lists.flatMap(\.entries).map(\.id)
    guard Set(allListEntryIDs).count == allListEntryIDs.count else { return nil }
    self.pileRevision = pileRevision
    self.pileEntries = pileEntries
    self.lists = lists
    self.unrelatedState = unrelatedState
  }

  public func list(id: ListID) -> InMemoryPileTriageList? {
    lists.first { $0.id == id }
  }

  /// Fixture-only convenience for declaring membership that existed before a
  /// command. It intentionally keeps the declared aggregate list revision.
  public func addingListEntry(
    _ entry: CanonicalListEntryState
  ) -> InMemoryPileTriageState? {
    guard let listIndex = lists.firstIndex(where: { $0.id == entry.listID }) else {
      return nil
    }
    var updatedLists = lists
    let list = updatedLists[listIndex]
    guard
      let updatedList = InMemoryPileTriageList(
        id: list.id,
        kind: list.kind,
        revision: list.revision,
        entries: list.entries + [entry]
      )
    else {
      return nil
    }
    updatedLists[listIndex] = updatedList
    return Self(
      pileRevision: pileRevision,
      pileEntries: pileEntries,
      lists: updatedLists,
      unrelatedState: unrelatedState
    )
  }
}

public enum InMemoryPileTriageServiceError: Error, Equatable, Sendable {
  case invalidUnrelatedMutation
  case missingProjection(PileEntryID)
  case projectionItemMismatch(PileEntryID)
  case missingListTitle(ListID)
  case identityReservationExhausted
  case corruptPlanningState
}

/// An atomic reference adapter for the store-neutral Pile triage contracts.
///
/// It deliberately models placement state only. `unrelatedState` is carried
/// through every command to prove triage and Undo do not rewrite progress,
/// history, or canonical metadata.
public actor InMemoryPileTriageService: PileServicing {
  private enum OperationRecord {
    case triage(
      command: PileTriageCommand,
      result: Result<PileTriageReceipt, PileTriageCommandError>
    )
    case undo(
      command: PileTriageUndoCommand,
      result: Result<PileTriageUndoReceipt, PileTriageCommandError>
    )
  }

  private let now: @Sendable () -> Date
  private let makeCommandID: @Sendable () -> CommandID
  private let makeListEntryID: @Sendable () -> ListEntryID
  private var state: InMemoryPileTriageState
  private let projectionCatalog: [PileEntryID: PileEntryProjection]
  private let listTitles: [ListID: String]
  private var operations: [CommandID: OperationRecord] = [:]

  public init(
    fixture: InMemoryPileTriageState,
    now: @escaping @Sendable () -> Date = Date.init
  ) {
    state = fixture
    self.now = now
    makeCommandID = CommandID.init
    makeListEntryID = ListEntryID.init
    projectionCatalog = [:]
    listTitles = [:]
  }

  /// Creates the cohesive query/planning/command reference adapter.
  ///
  /// The projection catalog may include future or temporarily removed Pile
  /// placements. This lets Undo restore the exact presentation metadata while
  /// canonical placement state remains the only membership source of truth.
  public init?(
    fixture: InMemoryPileTriageState,
    projections: [PileEntryProjection],
    listTitles: [ListID: String],
    now: @escaping @Sendable () -> Date = Date.init,
    makeCommandID: @escaping @Sendable () -> CommandID = CommandID.init,
    makeListEntryID: @escaping @Sendable () -> ListEntryID = ListEntryID.init
  ) {
    guard Set(projections.map(\.id)).count == projections.count else { return nil }
    guard Set(projections.map(\.media.itemID)).count == projections.count else {
      return nil
    }
    let catalog = Dictionary(uniqueKeysWithValues: projections.map { ($0.id, $0) })
    for entry in fixture.pileEntries {
      guard let projection = catalog[entry.id],
        projection.media.itemID == entry.itemID,
        projection.placementRevision == entry.revision
      else {
        return nil
      }
    }

    var normalizedTitles: [ListID: String] = [:]
    for list in fixture.lists {
      guard let title = listTitles[list.id]?.trimmingCharacters(in: .whitespacesAndNewlines),
        !title.isEmpty
      else {
        return nil
      }
      normalizedTitles[list.id] = title
    }

    state = fixture
    projectionCatalog = catalog
    self.listTitles = normalizedTitles
    self.now = now
    self.makeCommandID = makeCommandID
    self.makeListEntryID = makeListEntryID
  }

  public func snapshot() -> InMemoryPileTriageState {
    state
  }

  public func pilePage(
    matching query: PileQueryDescriptor,
    request: PageRequest
  ) async throws -> PilePageSnapshot {
    var projections: [PileEntryProjection] = []
    projections.reserveCapacity(state.pileEntries.count)
    for entry in state.pileEntries {
      guard let catalogEntry = projectionCatalog[entry.id] else {
        throw InMemoryPileTriageServiceError.missingProjection(entry.id)
      }
      guard catalogEntry.media.itemID == entry.itemID else {
        throw InMemoryPileTriageServiceError.projectionItemMismatch(entry.id)
      }
      guard
        let projection = PileEntryProjection(
          id: entry.id,
          media: catalogEntry.media,
          secondaryMetadata: catalogEntry.secondaryMetadata,
          placementRevision: entry.revision
        )
      else {
        throw InMemoryPileTriageServiceError.corruptPlanningState
      }
      projections.append(projection)
    }

    guard
      let queryService = InMemoryPileQueryService(
        entries: projections,
        pileRevision: state.pileRevision
      )
    else {
      throw InMemoryPileTriageServiceError.corruptPlanningState
    }
    return try await queryService.pilePage(matching: query, request: request)
  }

  public func pileTriageDestinations() async throws -> [PileTriageDestinationOption] {
    var destinations: [PileTriageDestinationOption] = []
    destinations.reserveCapacity(state.lists.count)
    for list in state.lists {
      guard let title = listTitles[list.id] else {
        throw InMemoryPileTriageServiceError.missingListTitle(list.id)
      }
      guard
        let destination = PileTriageDestinationOption(
          id: list.id,
          title: title,
          kind: list.kind,
          revision: list.revision
        )
      else {
        throw InMemoryPileTriageServiceError.corruptPlanningState
      }
      destinations.append(destination)
    }
    return destinations.sorted(by: Self.destinationIsOrderedBefore)
  }

  public func previewPileTriage(
    _ request: PileTriagePreviewRequest
  ) async throws -> PileTriagePreviewOutcome {
    let selectedEntriesByID = Dictionary(
      uniqueKeysWithValues: state.pileEntries.map { ($0.id, $0) }
    )
    let missing = request.pileEntryIDs.filter { selectedEntriesByID[$0] == nil }
    guard missing.isEmpty else {
      return .needsCorrection(
        .pileEntriesMissing(
          missing: missing,
          stillValid: request.pileEntryIDs.filter { selectedEntriesByID[$0] != nil }
        )
      )
    }

    var destinationList: InMemoryPileTriageList?
    if let requestedDestination = request.action.destination {
      guard
        let list = state.lists.first(where: { $0.id == requestedDestination.listID })
      else {
        return .needsCorrection(.destinationMissing(requestedDestination.listID))
      }
      guard list.kind.acceptsExplicitPlacement else {
        return .needsCorrection(.smartListDestination(list.id))
      }
      guard list.revision == requestedDestination.baseRevision else {
        return .needsCorrection(
          .staleDestination(
            listID: list.id,
            expected: requestedDestination.baseRevision,
            actual: list.revision
          )
        )
      }
      destinationList = list
    }

    var reservedDestinationEntryIDs = Set(state.lists.flatMap(\.entries).map(\.id))
    var targets: [PileTriageEntryTarget] = []
    var effects: [PileTriagePreviewEffect] = []
    targets.reserveCapacity(request.pileEntryIDs.count)
    effects.reserveCapacity(request.pileEntryIDs.count)

    for entryID in request.pileEntryIDs {
      guard let sourceEntry = selectedEntriesByID[entryID] else {
        throw InMemoryPileTriageServiceError.corruptPlanningState
      }

      let destinationEntryID: ListEntryID?
      let destinationPlacement: PileTriageDestinationPlacementResult
      if let destinationList {
        if let existing = destinationList.entries.first(where: {
          $0.itemID == sourceEntry.itemID
        }) {
          destinationEntryID = existing.id
          destinationPlacement = .existing(
            entryID: existing.id,
            listID: existing.listID,
            itemID: existing.itemID,
            revision: existing.revision
          )
        } else {
          let reserved = try reserveListEntryID(excluding: &reservedDestinationEntryIDs)
          destinationEntryID = reserved
          destinationPlacement = .created(
            entryID: reserved,
            listID: destinationList.id,
            itemID: sourceEntry.itemID,
            revision: 0
          )
        }
      } else {
        destinationEntryID = nil
        destinationPlacement = .none
      }

      guard
        let target = PileTriageEntryTarget(
          pileEntryID: sourceEntry.id,
          itemID: sourceEntry.itemID,
          pileEntryBaseRevision: sourceEntry.revision,
          destinationEntryID: destinationEntryID
        )
      else {
        throw InMemoryPileTriageServiceError.corruptPlanningState
      }
      targets.append(target)
      effects.append(
        PileTriagePreviewEffect(
          pileEntryID: sourceEntry.id,
          itemID: sourceEntry.itemID,
          pilePlacement: request.action.removesPilePlacement
            ? .removed(sourceEntry)
            : .kept(revision: sourceEntry.revision),
          destinationPlacement: destinationPlacement
        )
      )
    }

    let commandID = try reserveCommandID()
    do {
      let command = try PileTriageCommand(
        id: commandID,
        pileBaseRevision: state.pileRevision,
        entries: targets,
        action: request.action,
        source: request.source
      )
      let prepared = try PileTriagePreparedCommand(
        command: command,
        effects: effects
      )
      let preview = try PileTriagePreview(
        request: request,
        preparedCommand: prepared
      )
      return .ready(preview)
    } catch {
      throw InMemoryPileTriageServiceError.corruptPlanningState
    }
  }

  public func refreshPileTriagePreview(
    _ preview: PileTriagePreview
  ) async throws -> PileTriagePreviewOutcome {
    try await previewPileTriage(preview.request)
  }

  public func triagePile(
    _ command: PileTriageCommand
  ) async throws -> PileTriageReceipt {
    if let operation = operations[command.id] {
      guard case .triage(let originalCommand, let result) = operation,
        originalCommand == command
      else {
        throw PileTriageCommandError.idempotencyConflict(command.id)
      }
      return try result.get()
    }

    do {
      let receipt = try performTriage(command)
      operations[command.id] = .triage(command: command, result: .success(receipt))
      return receipt
    } catch let error {
      operations[command.id] = .triage(command: command, result: .failure(error))
      throw error
    }
  }

  public func undoPileTriage(
    _ command: PileTriageUndoCommand
  ) async throws -> PileTriageUndoReceipt {
    if let operation = operations[command.id] {
      guard case .undo(let originalCommand, let result) = operation,
        originalCommand == command
      else {
        throw PileTriageCommandError.idempotencyConflict(command.id)
      }
      return try result.get()
    }

    do {
      let receipt = try performUndo(command)
      operations[command.id] = .undo(command: command, result: .success(receipt))
      return receipt
    } catch let error {
      operations[command.id] = .undo(command: command, result: .failure(error))
      throw error
    }
  }

  public func simulateUnrelatedPileInsertion(
    _ entry: CanonicalPileEntryState
  ) throws {
    guard !state.pileEntries.contains(where: { $0.id == entry.id || $0.itemID == entry.itemID })
    else {
      throw InMemoryPileTriageServiceError.invalidUnrelatedMutation
    }
    let resultingRevision = try increment(state.pileRevision)
    guard
      let updated = InMemoryPileTriageState(
        pileRevision: resultingRevision,
        pileEntries: state.pileEntries + [entry],
        lists: state.lists,
        unrelatedState: state.unrelatedState
      )
    else {
      throw InMemoryPileTriageServiceError.invalidUnrelatedMutation
    }
    state = updated
  }

  public func simulateUnrelatedListInsertion(
    _ entry: CanonicalListEntryState
  ) throws {
    guard let listIndex = state.lists.firstIndex(where: { $0.id == entry.listID }) else {
      throw InMemoryPileTriageServiceError.invalidUnrelatedMutation
    }
    let list = state.lists[listIndex]
    let resultingRevision = try increment(list.revision)
    guard
      let updatedList = InMemoryPileTriageList(
        id: list.id,
        kind: list.kind,
        revision: resultingRevision,
        entries: list.entries + [entry]
      )
    else {
      throw InMemoryPileTriageServiceError.invalidUnrelatedMutation
    }
    var lists = state.lists
    lists[listIndex] = updatedList
    guard
      let updated = InMemoryPileTriageState(
        pileRevision: state.pileRevision,
        pileEntries: state.pileEntries,
        lists: lists,
        unrelatedState: state.unrelatedState
      )
    else {
      throw InMemoryPileTriageServiceError.invalidUnrelatedMutation
    }
    state = updated
  }

  public func simulateListEntryRevisionChange(
    _ entryID: ListEntryID,
    to revision: Int
  ) throws {
    guard revision >= 0,
      let listIndex = state.lists.firstIndex(where: { list in
        list.entries.contains(where: { $0.id == entryID })
      }),
      let entryIndex = state.lists[listIndex].entries.firstIndex(where: { $0.id == entryID })
    else {
      throw InMemoryPileTriageServiceError.invalidUnrelatedMutation
    }
    let list = state.lists[listIndex]
    let entry = list.entries[entryIndex]
    guard
      let changedEntry = CanonicalListEntryState(
        id: entry.id,
        listID: entry.listID,
        itemID: entry.itemID,
        completion: entry.completion,
        visibility: entry.visibility,
        manualRank: entry.manualRank,
        revision: revision
      )
    else {
      throw InMemoryPileTriageServiceError.invalidUnrelatedMutation
    }
    var entries = list.entries
    entries[entryIndex] = changedEntry
    let resultingListRevision = try increment(list.revision)
    guard
      let updatedList = InMemoryPileTriageList(
        id: list.id,
        kind: list.kind,
        revision: resultingListRevision,
        entries: entries
      )
    else {
      throw InMemoryPileTriageServiceError.invalidUnrelatedMutation
    }
    var lists = state.lists
    lists[listIndex] = updatedList
    guard
      let updated = InMemoryPileTriageState(
        pileRevision: state.pileRevision,
        pileEntries: state.pileEntries,
        lists: lists,
        unrelatedState: state.unrelatedState
      )
    else {
      throw InMemoryPileTriageServiceError.invalidUnrelatedMutation
    }
    state = updated
  }

  private func performTriage(
    _ command: PileTriageCommand
  ) throws(PileTriageCommandError) -> PileTriageReceipt {
    let committedAt = try currentDate()
    guard state.pileRevision == command.pileBaseRevision else {
      throw .stalePileRevision(
        expected: command.pileBaseRevision,
        actual: state.pileRevision
      )
    }

    var sourceEntries: [CanonicalPileEntryState] = []
    sourceEntries.reserveCapacity(command.entries.count)
    for target in command.entries {
      guard let entry = state.pileEntries.first(where: { $0.id == target.pileEntryID }) else {
        throw .pileEntryNotFound(target.pileEntryID)
      }
      guard entry.itemID == target.itemID else {
        throw .pileEntryItemMismatch(
          entryID: target.pileEntryID,
          expected: target.itemID,
          actual: entry.itemID
        )
      }
      guard entry.revision == target.pileEntryBaseRevision else {
        throw .stalePileEntryRevision(
          entryID: target.pileEntryID,
          expected: target.pileEntryBaseRevision,
          actual: entry.revision
        )
      }
      sourceEntries.append(entry)
    }

    var destinationListIndex: Int?
    if let destination = command.action.destination {
      guard let listIndex = state.lists.firstIndex(where: { $0.id == destination.listID }) else {
        throw .listNotFound(destination.listID)
      }
      let list = state.lists[listIndex]
      guard list.kind.acceptsExplicitPlacement else {
        throw .smartListDestination(list.id)
      }
      guard list.revision == destination.baseRevision else {
        throw .staleListRevision(
          listID: list.id,
          expected: destination.baseRevision,
          actual: list.revision
        )
      }
      let existingEntries = state.lists.flatMap(\.entries)
      for target in command.entries {
        guard let reservedEntryID = target.destinationEntryID,
          let collision = existingEntries.first(where: { $0.id == reservedEntryID })
        else {
          continue
        }
        guard collision.listID == list.id, collision.itemID == target.itemID else {
          throw .destinationEntryIdentityCollision(reservedEntryID)
        }
      }
      destinationListIndex = listIndex
    }

    var lists = state.lists
    var pileEntries = state.pileEntries
    var destinationList = destinationListIndex.map { lists[$0] }
    var entryReceipts: [PileTriageEntryReceipt] = []
    var createdDestinationCount = 0

    for (target, sourceEntry) in zip(command.entries, sourceEntries) {
      let destinationPlacement: PileTriageDestinationPlacementResult
      if let list = destinationList {
        if let existing = list.entries.first(where: { $0.itemID == sourceEntry.itemID }) {
          destinationPlacement = .existing(
            entryID: existing.id,
            listID: existing.listID,
            itemID: existing.itemID,
            revision: existing.revision
          )
        } else {
          guard let reservedEntryID = target.destinationEntryID else {
            throw .corruptState
          }
          let allEntries = lists.flatMap(\.entries)
          guard !allEntries.contains(where: { $0.id == reservedEntryID }) else {
            throw .destinationEntryIdentityCollision(reservedEntryID)
          }
          guard
            let rank = ListEntryRankToken(
              rawValue: "triage:\(reservedEntryID.rawValue.uuidString.lowercased())"
            ),
            let created = CanonicalListEntryState(
              id: reservedEntryID,
              listID: list.id,
              itemID: sourceEntry.itemID,
              completion: .active,
              visibility: .visible,
              manualRank: rank,
              revision: 0
            )
          else {
            throw .corruptState
          }
          destinationList = InMemoryPileTriageList(
            id: list.id,
            kind: list.kind,
            revision: list.revision,
            entries: list.entries + [created]
          )
          guard destinationList != nil else { throw .corruptState }
          createdDestinationCount += 1
          destinationPlacement = .created(
            entryID: created.id,
            listID: created.listID,
            itemID: created.itemID,
            revision: created.revision
          )
        }
      } else {
        destinationPlacement = .none
      }

      let pilePlacement: PileTriagePilePlacementResult
      if command.action.removesPilePlacement {
        pileEntries.removeAll { $0.id == sourceEntry.id }
        pilePlacement = .removed(sourceEntry)
      } else {
        pilePlacement = .kept(revision: sourceEntry.revision)
      }
      entryReceipts.append(
        PileTriageEntryReceipt(
          pileEntryID: sourceEntry.id,
          itemID: sourceEntry.itemID,
          pilePlacement: pilePlacement,
          destinationPlacement: destinationPlacement
        )
      )
    }

    var destinationListRevision: Int?
    if let listIndex = destinationListIndex, var list = destinationList {
      if createdDestinationCount > 0 {
        let revision = try increment(list.revision)
        guard
          let revised = InMemoryPileTriageList(
            id: list.id,
            kind: list.kind,
            revision: revision,
            entries: list.entries
          )
        else {
          throw .corruptState
        }
        list = revised
      }
      lists[listIndex] = list
      destinationListRevision = list.revision
    }

    let resultingPileRevision =
      command.action.removesPilePlacement
      ? try increment(state.pileRevision)
      : state.pileRevision
    guard
      let updatedState = InMemoryPileTriageState(
        pileRevision: resultingPileRevision,
        pileEntries: pileEntries,
        lists: lists,
        unrelatedState: state.unrelatedState
      )
    else {
      throw .corruptState
    }

    guard
      let receipt = try? PileTriageReceipt(
        command: command,
        entries: entryReceipts,
        resultingPileRevision: resultingPileRevision,
        destinationListRevision: destinationListRevision,
        committedAt: committedAt
      )
    else {
      throw .corruptState
    }
    state = updatedState
    return receipt
  }

  private func performUndo(
    _ command: PileTriageUndoCommand
  ) throws(PileTriageCommandError) -> PileTriageUndoReceipt {
    let committedAt = try currentDate()
    let originalCommandID = command.receipt.command.id
    guard case .triage(_, let result)? = operations[originalCommandID] else {
      throw .originalReceiptNotFound(originalCommandID)
    }
    guard case .success(let committedReceipt) = result else {
      throw .originalReceiptNotFound(originalCommandID)
    }
    guard committedReceipt == command.receipt else {
      throw .originalReceiptMismatch(originalCommandID)
    }

    let destinationListID = command.receipt.command.action.destination?.listID
    var conflicts: [PileTriageUndoConflict] = []
    for entryReceipt in command.receipt.entries {
      if case .removed(let removed) = entryReceipt.pilePlacement {
        if state.pileEntries.contains(where: { $0.id == removed.id }) {
          conflicts.append(.pileEntryAlreadyExists(removed.id))
        } else if let sameItem = state.pileEntries.first(where: { $0.itemID == removed.itemID }) {
          conflicts.append(.itemAlreadyInPile(itemID: removed.itemID, entryID: sameItem.id))
        }
      }

      guard
        case .created(
          let entryID,
          let effectListID,
          let effectItemID,
          let expectedRevision
        ) = entryReceipt.destinationPlacement,
        let destinationListID
      else {
        continue
      }
      guard effectListID == destinationListID, effectItemID == entryReceipt.itemID else {
        throw .corruptState
      }
      guard let list = state.lists.first(where: { $0.id == destinationListID }) else {
        conflicts.append(.destinationListMissing(destinationListID))
        continue
      }
      guard let destinationEntry = list.entries.first(where: { $0.id == entryID }) else {
        conflicts.append(.destinationEntryMissing(entryID))
        continue
      }
      if destinationEntry.itemID != entryReceipt.itemID {
        conflicts.append(
          .destinationEntryItemChanged(
            entryID: entryID,
            expectedItemID: entryReceipt.itemID,
            actualItemID: destinationEntry.itemID
          )
        )
      } else if destinationEntry.revision != expectedRevision {
        conflicts.append(
          .destinationEntryChanged(
            entryID: entryID,
            expectedRevision: expectedRevision,
            actualRevision: destinationEntry.revision
          )
        )
      }
    }
    guard conflicts.isEmpty else {
      throw .undoRequiresReview(
        PileTriageUndoRecovery(
          originalCommandID: originalCommandID,
          conflicts: conflicts
        )
      )
    }

    var pileEntries = state.pileEntries
    var restoredPileEntryIDs: [PileEntryID] = []
    var removedDestinationEntryIDs: [ListEntryID] = []
    for entryReceipt in command.receipt.entries {
      if case .removed(let removed) = entryReceipt.pilePlacement {
        let restoredRevision = try increment(removed.revision)
        guard
          let restored = CanonicalPileEntryState(
            id: removed.id,
            itemID: removed.itemID,
            manualRank: removed.manualRank,
            revision: restoredRevision
          )
        else {
          throw .corruptState
        }
        pileEntries.append(restored)
        restoredPileEntryIDs.append(restored.id)
      }
      if case .created(let entryID, _, _, _) = entryReceipt.destinationPlacement {
        removedDestinationEntryIDs.append(entryID)
      }
    }

    var lists = state.lists
    let pileBaseRevision = state.pileRevision
    let destinationListBaseRevision = destinationListID.flatMap { destinationListID in
      lists.first(where: { $0.id == destinationListID })?.revision
    }
    var destinationListRevision: Int?
    if !removedDestinationEntryIDs.isEmpty, let destinationListID {
      guard let listIndex = lists.firstIndex(where: { $0.id == destinationListID }) else {
        throw .corruptState
      }
      let list = lists[listIndex]
      let resultingRevision = try increment(list.revision)
      guard
        let updatedList = InMemoryPileTriageList(
          id: list.id,
          kind: list.kind,
          revision: resultingRevision,
          entries: list.entries.filter { !removedDestinationEntryIDs.contains($0.id) }
        )
      else {
        throw .corruptState
      }
      lists[listIndex] = updatedList
      destinationListRevision = resultingRevision
    } else if let destinationListID {
      destinationListRevision = lists.first(where: { $0.id == destinationListID })?.revision
    }

    let resultingPileRevision =
      restoredPileEntryIDs.isEmpty
      ? state.pileRevision
      : try increment(state.pileRevision)
    guard
      let updatedState = InMemoryPileTriageState(
        pileRevision: resultingPileRevision,
        pileEntries: pileEntries,
        lists: lists,
        unrelatedState: state.unrelatedState
      )
    else {
      throw .corruptState
    }

    let receipt: PileTriageUndoReceipt
    do {
      receipt = try PileTriageUndoReceipt(
        command: command,
        restoredPileEntryIDs: restoredPileEntryIDs,
        removedDestinationEntryIDs: removedDestinationEntryIDs,
        pileBaseRevision: pileBaseRevision,
        resultingPileRevision: resultingPileRevision,
        destinationListBaseRevision: destinationListBaseRevision,
        destinationListRevision: destinationListRevision,
        committedAt: committedAt
      )
    } catch {
      throw .corruptState
    }
    state = updatedState
    return receipt
  }

  private func currentDate() throws(PileTriageCommandError) -> Date {
    let date = now()
    guard date.timeIntervalSinceReferenceDate.isFinite else { throw .corruptState }
    return date
  }

  private func increment(_ revision: Int) throws(PileTriageCommandError) -> Int {
    let (result, overflowed) = revision.addingReportingOverflow(1)
    guard !overflowed else { throw .corruptState }
    return result
  }

  private func reserveCommandID() throws -> CommandID {
    for _ in 0..<64 {
      let candidate = makeCommandID()
      if operations[candidate] == nil { return candidate }
    }
    throw InMemoryPileTriageServiceError.identityReservationExhausted
  }

  private func reserveListEntryID(
    excluding reserved: inout Set<ListEntryID>
  ) throws -> ListEntryID {
    for _ in 0..<64 {
      let candidate = makeListEntryID()
      if reserved.insert(candidate).inserted { return candidate }
    }
    throw InMemoryPileTriageServiceError.identityReservationExhausted
  }

  private static func destinationIsOrderedBefore(
    _ left: PileTriageDestinationOption,
    _ right: PileTriageDestinationOption
  ) -> Bool {
    let locale = Locale(identifier: "en_US_POSIX")
    let leftTitle = left.title.folding(
      options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
      locale: locale
    )
    let rightTitle = right.title.folding(
      options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
      locale: locale
    )
    if leftTitle != rightTitle { return leftTitle < rightTitle }
    if left.kind.rawValue != right.kind.rawValue {
      return left.kind.rawValue < right.kind.rawValue
    }
    return left.id.rawValue.uuidString < right.id.rawValue.uuidString
  }
}
