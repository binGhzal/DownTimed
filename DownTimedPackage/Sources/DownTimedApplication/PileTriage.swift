import DownTimedDomain
import Foundation

public struct PileTriageListDestination: Codable, Equatable, Sendable {
  public let listID: ListID
  public let baseRevision: Int

  private enum CodingKeys: String, CodingKey {
    case listID
    case baseRevision
  }

  public init?(listID: ListID, baseRevision: Int) {
    guard baseRevision >= 0 else { return nil }
    self.listID = listID
    self.baseRevision = baseRevision
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    let listID = try container.decode(ListID.self, forKey: .listID)
    let baseRevision = try container.decode(Int.self, forKey: .baseRevision)
    guard let value = Self(listID: listID, baseRevision: baseRevision) else {
      throw DecodingError.dataCorruptedError(
        forKey: .baseRevision,
        in: container,
        debugDescription: "A Pile-triage list revision must be nonnegative."
      )
    }
    self = value
  }
}

public enum PileTriageAction: Codable, Equatable, Sendable {
  case addToList(PileTriageListDestination)
  case moveToList(PileTriageListDestination)
  case clearFromPile

  public var destination: PileTriageListDestination? {
    switch self {
    case .addToList(let destination), .moveToList(let destination):
      destination
    case .clearFromPile:
      nil
    }
  }

  public var removesPilePlacement: Bool {
    switch self {
    case .addToList:
      false
    case .moveToList, .clearFromPile:
      true
    }
  }
}

public struct PileTriageEntryTarget: Codable, Equatable, Sendable {
  public let pileEntryID: PileEntryID
  public let itemID: LibraryItemID
  public let pileEntryBaseRevision: Int
  public let destinationEntryID: ListEntryID?

  private enum CodingKeys: String, CodingKey {
    case pileEntryID
    case itemID
    case pileEntryBaseRevision
    case destinationEntryID
  }

  public init?(
    pileEntryID: PileEntryID,
    itemID: LibraryItemID,
    pileEntryBaseRevision: Int,
    destinationEntryID: ListEntryID?
  ) {
    guard pileEntryBaseRevision >= 0 else { return nil }
    self.pileEntryID = pileEntryID
    self.itemID = itemID
    self.pileEntryBaseRevision = pileEntryBaseRevision
    self.destinationEntryID = destinationEntryID
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    let pileEntryID = try container.decode(PileEntryID.self, forKey: .pileEntryID)
    let itemID = try container.decode(LibraryItemID.self, forKey: .itemID)
    let pileEntryBaseRevision = try container.decode(
      Int.self,
      forKey: .pileEntryBaseRevision
    )
    let destinationEntryID = try container.decodeIfPresent(
      ListEntryID.self,
      forKey: .destinationEntryID
    )
    guard
      let value = Self(
        pileEntryID: pileEntryID,
        itemID: itemID,
        pileEntryBaseRevision: pileEntryBaseRevision,
        destinationEntryID: destinationEntryID
      )
    else {
      throw DecodingError.dataCorruptedError(
        forKey: .pileEntryBaseRevision,
        in: container,
        debugDescription: "A Pile-entry base revision must be nonnegative."
      )
    }
    self = value
  }
}

public enum PileTriageCommandValidationError: Error, Equatable, Sendable {
  case negativePileRevision
  case emptyBatch
  case duplicatePileEntry(PileEntryID)
  case duplicateItem(LibraryItemID)
  case missingDestinationEntry(PileEntryID)
  case unexpectedDestinationEntry(PileEntryID)
  case duplicateDestinationEntry(ListEntryID)
}

public struct PileTriageCommand: Codable, Equatable, Sendable {
  public static let currentFormatVersion = 1

  public let id: CommandID
  public let pileBaseRevision: Int
  public let entries: [PileTriageEntryTarget]
  public let action: PileTriageAction
  public let source: TrackerCommandSource

  private enum CodingKeys: String, CodingKey {
    case formatVersion
    case id
    case pileBaseRevision
    case entries
    case action
    case source
  }

  public init(
    id: CommandID,
    pileBaseRevision: Int,
    entries: [PileTriageEntryTarget],
    action: PileTriageAction,
    source: TrackerCommandSource
  ) throws(PileTriageCommandValidationError) {
    guard pileBaseRevision >= 0 else { throw .negativePileRevision }
    guard !entries.isEmpty else { throw .emptyBatch }

    var pileEntryIDs = Set<PileEntryID>()
    var itemIDs = Set<LibraryItemID>()
    var destinationEntryIDs = Set<ListEntryID>()
    for entry in entries {
      guard pileEntryIDs.insert(entry.pileEntryID).inserted else {
        throw .duplicatePileEntry(entry.pileEntryID)
      }
      guard itemIDs.insert(entry.itemID).inserted else {
        throw .duplicateItem(entry.itemID)
      }
      if action.destination == nil {
        guard entry.destinationEntryID == nil else {
          throw .unexpectedDestinationEntry(entry.pileEntryID)
        }
      } else {
        guard let destinationEntryID = entry.destinationEntryID else {
          throw .missingDestinationEntry(entry.pileEntryID)
        }
        guard destinationEntryIDs.insert(destinationEntryID).inserted else {
          throw .duplicateDestinationEntry(destinationEntryID)
        }
      }
    }

    self.id = id
    self.pileBaseRevision = pileBaseRevision
    self.entries = entries.sorted {
      $0.pileEntryID.rawValue.uuidString < $1.pileEntryID.rawValue.uuidString
    }
    self.action = action
    self.source = source
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    let formatVersion = try container.decode(Int.self, forKey: .formatVersion)
    guard formatVersion == Self.currentFormatVersion else {
      throw DecodingError.dataCorruptedError(
        forKey: .formatVersion,
        in: container,
        debugDescription: "Unsupported Pile-triage command format."
      )
    }
    do {
      self = try Self(
        id: container.decode(CommandID.self, forKey: .id),
        pileBaseRevision: container.decode(Int.self, forKey: .pileBaseRevision),
        entries: container.decode([PileTriageEntryTarget].self, forKey: .entries),
        action: container.decode(PileTriageAction.self, forKey: .action),
        source: container.decode(TrackerCommandSource.self, forKey: .source)
      )
    } catch let error as DecodingError {
      throw error
    } catch {
      throw DecodingError.dataCorrupted(
        .init(
          codingPath: container.codingPath,
          debugDescription: "Pile-triage command invariants were not satisfied."
        )
      )
    }
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(Self.currentFormatVersion, forKey: .formatVersion)
    try container.encode(id, forKey: .id)
    try container.encode(pileBaseRevision, forKey: .pileBaseRevision)
    try container.encode(entries, forKey: .entries)
    try container.encode(action, forKey: .action)
    try container.encode(source, forKey: .source)
  }
}

public enum PileTriagePilePlacementResult: Codable, Equatable, Sendable {
  case kept(revision: Int)
  case removed(CanonicalPileEntryState)

  public var removedState: CanonicalPileEntryState? {
    guard case .removed(let state) = self else { return nil }
    return state
  }
}

public enum PileTriageDestinationPlacementResult: Codable, Equatable, Sendable {
  case none
  case existing(
    entryID: ListEntryID,
    listID: ListID,
    itemID: LibraryItemID,
    revision: Int
  )
  case created(
    entryID: ListEntryID,
    listID: ListID,
    itemID: LibraryItemID,
    revision: Int
  )
}

public struct PileTriageEntryReceipt: Codable, Equatable, Sendable {
  public let pileEntryID: PileEntryID
  public let itemID: LibraryItemID
  public let pilePlacement: PileTriagePilePlacementResult
  public let destinationPlacement: PileTriageDestinationPlacementResult

  public init(
    pileEntryID: PileEntryID,
    itemID: LibraryItemID,
    pilePlacement: PileTriagePilePlacementResult,
    destinationPlacement: PileTriageDestinationPlacementResult
  ) {
    self.pileEntryID = pileEntryID
    self.itemID = itemID
    self.pilePlacement = pilePlacement
    self.destinationPlacement = destinationPlacement
  }
}

public enum PileTriageReceiptValidationError: Error, Equatable, Sendable {
  case entryMismatch
  case actionMismatch
  case duplicateDestinationPlacement(ListEntryID)
  case existingCreatedDestinationCollision(ListEntryID)
  case resultingPileRevisionMismatch(expected: Int, actual: Int)
  case destinationListRevisionMismatch(expected: Int?, actual: Int?)
  case nonFiniteCommittedAt
  case revisionOverflow
}

public struct PileTriageReceipt: Codable, Equatable, Sendable {
  public static let currentFormatVersion = 1

  public let command: PileTriageCommand
  public let entries: [PileTriageEntryReceipt]
  public let resultingPileRevision: Int
  public let destinationListRevision: Int?
  public let committedAt: Date

  private enum CodingKeys: String, CodingKey {
    case formatVersion
    case command
    case entries
    case resultingPileRevision
    case destinationListRevision
    case committedAt
  }

  public init(
    command: PileTriageCommand,
    entries: [PileTriageEntryReceipt],
    resultingPileRevision: Int,
    destinationListRevision: Int?,
    committedAt: Date
  ) throws(PileTriageReceiptValidationError) {
    guard committedAt.timeIntervalSinceReferenceDate.isFinite else {
      throw .nonFiniteCommittedAt
    }
    guard entries.count == command.entries.count else { throw .entryMismatch }

    var createdDestinationCount = 0
    var destinationEntryIDs = Set<ListEntryID>()
    var existingDestinationEntryIDs = Set<ListEntryID>()
    var createdDestinationEntryIDs = Set<ListEntryID>()
    for (target, result) in zip(command.entries, entries) {
      guard result.pileEntryID == target.pileEntryID, result.itemID == target.itemID else {
        throw .entryMismatch
      }

      if command.action.removesPilePlacement {
        guard case .removed(let removed) = result.pilePlacement,
          removed.id == target.pileEntryID,
          removed.itemID == target.itemID,
          removed.revision == target.pileEntryBaseRevision
        else {
          throw .actionMismatch
        }
      } else {
        guard case .kept(let revision) = result.pilePlacement,
          revision == target.pileEntryBaseRevision
        else {
          throw .actionMismatch
        }
      }

      if command.action.destination == nil {
        guard result.destinationPlacement == .none else { throw .actionMismatch }
      } else {
        guard let destination = command.action.destination else {
          throw .actionMismatch
        }
        let entryID: ListEntryID
        let isCreated: Bool
        switch result.destinationPlacement {
        case .none:
          throw .actionMismatch
        case .existing(
          let existingEntryID,
          let listID,
          let itemID,
          let revision
        ):
          guard
            listID == destination.listID,
            itemID == target.itemID,
            revision >= 0
          else {
            throw .actionMismatch
          }
          entryID = existingEntryID
          isCreated = false
        case .created(
          let createdEntryID,
          let listID,
          let itemID,
          let revision
        ):
          guard
            createdEntryID == target.destinationEntryID,
            listID == destination.listID,
            itemID == target.itemID,
            revision >= 0
          else {
            throw .actionMismatch
          }
          entryID = createdEntryID
          isCreated = true
          createdDestinationCount += 1
        }

        if isCreated {
          guard !existingDestinationEntryIDs.contains(entryID) else {
            throw .existingCreatedDestinationCollision(entryID)
          }
          createdDestinationEntryIDs.insert(entryID)
        } else {
          guard !createdDestinationEntryIDs.contains(entryID) else {
            throw .existingCreatedDestinationCollision(entryID)
          }
          existingDestinationEntryIDs.insert(entryID)
        }
        guard destinationEntryIDs.insert(entryID).inserted else {
          throw .duplicateDestinationPlacement(entryID)
        }
      }
    }

    let expectedPileRevision: Int
    if command.action.removesPilePlacement {
      let (revision, overflowed) = command.pileBaseRevision.addingReportingOverflow(1)
      guard !overflowed else { throw .revisionOverflow }
      expectedPileRevision = revision
    } else {
      expectedPileRevision = command.pileBaseRevision
    }
    guard resultingPileRevision == expectedPileRevision else {
      throw .resultingPileRevisionMismatch(
        expected: expectedPileRevision,
        actual: resultingPileRevision
      )
    }

    let expectedDestinationListRevision: Int?
    if let destination = command.action.destination {
      if createdDestinationCount > 0 {
        let (revision, overflowed) = destination.baseRevision.addingReportingOverflow(1)
        guard !overflowed else { throw .revisionOverflow }
        expectedDestinationListRevision = revision
      } else {
        expectedDestinationListRevision = destination.baseRevision
      }
    } else {
      expectedDestinationListRevision = nil
    }
    guard destinationListRevision == expectedDestinationListRevision else {
      throw .destinationListRevisionMismatch(
        expected: expectedDestinationListRevision,
        actual: destinationListRevision
      )
    }

    self.command = command
    self.entries = entries
    self.resultingPileRevision = resultingPileRevision
    self.destinationListRevision = destinationListRevision
    self.committedAt = committedAt
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    let formatVersion = try container.decode(Int.self, forKey: .formatVersion)
    guard formatVersion == Self.currentFormatVersion else {
      throw DecodingError.dataCorruptedError(
        forKey: .formatVersion,
        in: container,
        debugDescription: "Unsupported Pile-triage receipt format."
      )
    }
    do {
      self = try Self(
        command: container.decode(PileTriageCommand.self, forKey: .command),
        entries: container.decode([PileTriageEntryReceipt].self, forKey: .entries),
        resultingPileRevision: container.decode(Int.self, forKey: .resultingPileRevision),
        destinationListRevision: container.decodeIfPresent(
          Int.self,
          forKey: .destinationListRevision
        ),
        committedAt: container.decode(Date.self, forKey: .committedAt)
      )
    } catch let error as DecodingError {
      throw error
    } catch {
      throw DecodingError.dataCorrupted(
        .init(
          codingPath: container.codingPath,
          debugDescription: "Pile-triage receipt invariants were not satisfied."
        )
      )
    }
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(Self.currentFormatVersion, forKey: .formatVersion)
    try container.encode(command, forKey: .command)
    try container.encode(entries, forKey: .entries)
    try container.encode(resultingPileRevision, forKey: .resultingPileRevision)
    try container.encodeIfPresent(destinationListRevision, forKey: .destinationListRevision)
    try container.encode(committedAt, forKey: .committedAt)
  }
}

public struct PileTriageUndoCommand: Codable, Equatable, Sendable {
  public let id: CommandID
  public let receipt: PileTriageReceipt
  public let source: TrackerCommandSource

  public init(
    id: CommandID,
    receipt: PileTriageReceipt,
    source: TrackerCommandSource
  ) {
    self.id = id
    self.receipt = receipt
    self.source = source
  }
}

public enum PileTriageUndoConflict: Codable, Equatable, Sendable {
  case pileEntryAlreadyExists(PileEntryID)
  case itemAlreadyInPile(itemID: LibraryItemID, entryID: PileEntryID)
  case destinationListMissing(ListID)
  case destinationEntryMissing(ListEntryID)
  case destinationEntryItemChanged(
    entryID: ListEntryID,
    expectedItemID: LibraryItemID,
    actualItemID: LibraryItemID
  )
  case destinationEntryChanged(
    entryID: ListEntryID,
    expectedRevision: Int,
    actualRevision: Int
  )
}

public struct PileTriageUndoRecovery: Codable, Equatable, Sendable {
  public let originalCommandID: CommandID
  public let conflicts: [PileTriageUndoConflict]

  public init(
    originalCommandID: CommandID,
    conflicts: [PileTriageUndoConflict]
  ) {
    self.originalCommandID = originalCommandID
    self.conflicts = conflicts
  }
}

public enum PileTriageUndoReceiptValidationError: Error, Equatable, Sendable {
  case duplicateRestoredPileEntry(PileEntryID)
  case duplicateRemovedDestinationEntry(ListEntryID)
  case restoredPileEntryMismatch
  case removedDestinationEntryMismatch
  case negativePileBaseRevision
  case resultingPileRevisionMismatch(expected: Int, actual: Int)
  case destinationListRevisionMismatch(expected: Int?, actual: Int?)
  case nonFiniteCommittedAt
  case revisionOverflow
}

public struct PileTriageUndoReceipt: Codable, Equatable, Sendable {
  public static let currentFormatVersion = 1

  public let command: PileTriageUndoCommand
  public let restoredPileEntryIDs: [PileEntryID]
  public let removedDestinationEntryIDs: [ListEntryID]
  public let pileBaseRevision: Int
  public let resultingPileRevision: Int
  public let destinationListBaseRevision: Int?
  public let destinationListRevision: Int?
  public let committedAt: Date

  private enum CodingKeys: String, CodingKey {
    case formatVersion
    case command
    case restoredPileEntryIDs
    case removedDestinationEntryIDs
    case pileBaseRevision
    case resultingPileRevision
    case destinationListBaseRevision
    case destinationListRevision
    case committedAt
  }

  public init(
    command: PileTriageUndoCommand,
    restoredPileEntryIDs: [PileEntryID],
    removedDestinationEntryIDs: [ListEntryID],
    pileBaseRevision: Int,
    resultingPileRevision: Int,
    destinationListBaseRevision: Int?,
    destinationListRevision: Int?,
    committedAt: Date
  ) throws(PileTriageUndoReceiptValidationError) {
    var uniqueRestoredPileEntryIDs = Set<PileEntryID>()
    for entryID in restoredPileEntryIDs {
      guard uniqueRestoredPileEntryIDs.insert(entryID).inserted else {
        throw .duplicateRestoredPileEntry(entryID)
      }
    }
    var uniqueRemovedDestinationEntryIDs = Set<ListEntryID>()
    for entryID in removedDestinationEntryIDs {
      guard uniqueRemovedDestinationEntryIDs.insert(entryID).inserted else {
        throw .duplicateRemovedDestinationEntry(entryID)
      }
    }

    let expectedRestoredPileEntryIDs = command.receipt.entries.compactMap {
      $0.pilePlacement.removedState?.id
    }
    guard restoredPileEntryIDs == expectedRestoredPileEntryIDs else {
      throw .restoredPileEntryMismatch
    }
    let expectedRemovedDestinationEntryIDs: [ListEntryID] = command.receipt.entries.compactMap {
      entryReceipt -> ListEntryID? in
      guard
        case .created(let entryID, _, _, _) = entryReceipt.destinationPlacement
      else {
        return nil
      }
      return entryID
    }
    guard removedDestinationEntryIDs == expectedRemovedDestinationEntryIDs else {
      throw .removedDestinationEntryMismatch
    }

    guard pileBaseRevision >= 0 else { throw .negativePileBaseRevision }
    let expectedResultingPileRevision: Int
    if restoredPileEntryIDs.isEmpty {
      expectedResultingPileRevision = pileBaseRevision
    } else {
      let (revision, overflowed) = pileBaseRevision.addingReportingOverflow(1)
      guard !overflowed else { throw .revisionOverflow }
      expectedResultingPileRevision = revision
    }
    guard resultingPileRevision == expectedResultingPileRevision else {
      throw .resultingPileRevisionMismatch(
        expected: expectedResultingPileRevision,
        actual: resultingPileRevision
      )
    }

    let expectedDestinationListRevision: Int?
    if command.receipt.command.action.destination == nil {
      guard destinationListBaseRevision == nil else {
        throw .destinationListRevisionMismatch(expected: nil, actual: destinationListRevision)
      }
      expectedDestinationListRevision = nil
    } else {
      guard let destinationListBaseRevision, destinationListBaseRevision >= 0 else {
        throw .destinationListRevisionMismatch(expected: nil, actual: destinationListRevision)
      }
      if removedDestinationEntryIDs.isEmpty {
        expectedDestinationListRevision = destinationListBaseRevision
      } else {
        let (revision, overflowed) = destinationListBaseRevision.addingReportingOverflow(1)
        guard !overflowed else { throw .revisionOverflow }
        expectedDestinationListRevision = revision
      }
    }
    guard destinationListRevision == expectedDestinationListRevision else {
      throw .destinationListRevisionMismatch(
        expected: expectedDestinationListRevision,
        actual: destinationListRevision
      )
    }
    guard committedAt.timeIntervalSinceReferenceDate.isFinite else {
      throw .nonFiniteCommittedAt
    }

    self.command = command
    self.restoredPileEntryIDs = restoredPileEntryIDs
    self.removedDestinationEntryIDs = removedDestinationEntryIDs
    self.pileBaseRevision = pileBaseRevision
    self.resultingPileRevision = resultingPileRevision
    self.destinationListBaseRevision = destinationListBaseRevision
    self.destinationListRevision = destinationListRevision
    self.committedAt = committedAt
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    let formatVersion = try container.decode(Int.self, forKey: .formatVersion)
    guard formatVersion == Self.currentFormatVersion else {
      throw DecodingError.dataCorruptedError(
        forKey: .formatVersion,
        in: container,
        debugDescription: "Unsupported Pile-triage Undo receipt format."
      )
    }
    do {
      self = try Self(
        command: container.decode(PileTriageUndoCommand.self, forKey: .command),
        restoredPileEntryIDs: container.decode(
          [PileEntryID].self,
          forKey: .restoredPileEntryIDs
        ),
        removedDestinationEntryIDs: container.decode(
          [ListEntryID].self,
          forKey: .removedDestinationEntryIDs
        ),
        pileBaseRevision: container.decode(Int.self, forKey: .pileBaseRevision),
        resultingPileRevision: container.decode(Int.self, forKey: .resultingPileRevision),
        destinationListBaseRevision: container.decodeIfPresent(
          Int.self,
          forKey: .destinationListBaseRevision
        ),
        destinationListRevision: container.decodeIfPresent(
          Int.self,
          forKey: .destinationListRevision
        ),
        committedAt: container.decode(Date.self, forKey: .committedAt)
      )
    } catch let error as DecodingError {
      throw error
    } catch {
      throw DecodingError.dataCorrupted(
        .init(
          codingPath: container.codingPath,
          debugDescription: "Pile-triage Undo receipt invariants were not satisfied."
        )
      )
    }
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(Self.currentFormatVersion, forKey: .formatVersion)
    try container.encode(command, forKey: .command)
    try container.encode(restoredPileEntryIDs, forKey: .restoredPileEntryIDs)
    try container.encode(removedDestinationEntryIDs, forKey: .removedDestinationEntryIDs)
    try container.encode(pileBaseRevision, forKey: .pileBaseRevision)
    try container.encode(resultingPileRevision, forKey: .resultingPileRevision)
    try container.encodeIfPresent(
      destinationListBaseRevision,
      forKey: .destinationListBaseRevision
    )
    try container.encodeIfPresent(destinationListRevision, forKey: .destinationListRevision)
    try container.encode(committedAt, forKey: .committedAt)
  }
}

public enum PileTriageCommandError: Error, Equatable, Sendable {
  case idempotencyConflict(CommandID)
  case stalePileRevision(expected: Int, actual: Int)
  case pileEntryNotFound(PileEntryID)
  case pileEntryItemMismatch(
    entryID: PileEntryID,
    expected: LibraryItemID,
    actual: LibraryItemID
  )
  case stalePileEntryRevision(entryID: PileEntryID, expected: Int, actual: Int)
  case listNotFound(ListID)
  case smartListDestination(ListID)
  case staleListRevision(listID: ListID, expected: Int, actual: Int)
  case destinationEntryIdentityCollision(ListEntryID)
  case originalReceiptNotFound(CommandID)
  case originalReceiptMismatch(CommandID)
  case undoRequiresReview(PileTriageUndoRecovery)
  case corruptState
}

public protocol PileTriageCommanding: Sendable {
  func triagePile(_ command: PileTriageCommand) async throws -> PileTriageReceipt
  func undoPileTriage(_ command: PileTriageUndoCommand) async throws -> PileTriageUndoReceipt
}
