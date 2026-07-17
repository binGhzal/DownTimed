import DownTimedDomain
import Foundation

public enum PileTriageDestinationEligibility: Equatable, Sendable {
  case eligible
  case smartListReadOnly
}

/// One deterministic destination-discovery result.
///
/// Smart Lists remain visible so the caller can explain why they cannot own an
/// explicit placement instead of silently dropping them from discovery.
public struct PileTriageDestinationOption: Identifiable, Equatable, Sendable {
  public let id: ListID
  public let title: String
  public let kind: DowntimeListKind
  public let revision: Int
  public let eligibility: PileTriageDestinationEligibility

  public var destination: PileTriageListDestination? {
    guard eligibility == .eligible else { return nil }
    return PileTriageListDestination(listID: id, baseRevision: revision)
  }

  public init?(
    id: ListID,
    title: String,
    kind: DowntimeListKind,
    revision: Int
  ) {
    let normalizedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !normalizedTitle.isEmpty, revision >= 0 else { return nil }
    self.id = id
    self.title = normalizedTitle
    self.kind = kind
    self.revision = revision
    eligibility = kind.acceptsExplicitPlacement ? .eligible : .smartListReadOnly
  }
}

public enum PileTriagePreviewRequestValidationError: Error, Equatable, Sendable {
  case emptySelection
  case duplicatePileEntry(PileEntryID)
}

/// An explicit Pile selection and placement-only action.
///
/// This type deliberately contains exact entry identities, not query/filter
/// scope. A future Select All contract cannot be inferred from this request.
public struct PileTriagePreviewRequest: Equatable, Sendable {
  public let pileEntryIDs: [PileEntryID]
  public let action: PileTriageAction
  public let source: TrackerCommandSource

  public init(
    pileEntryIDs: [PileEntryID],
    action: PileTriageAction,
    source: TrackerCommandSource
  ) throws(PileTriagePreviewRequestValidationError) {
    guard !pileEntryIDs.isEmpty else { throw .emptySelection }
    var unique = Set<PileEntryID>()
    for entryID in pileEntryIDs {
      guard unique.insert(entryID).inserted else {
        throw .duplicatePileEntry(entryID)
      }
    }
    // Canonical command/effect order is independent of visual/query selection
    // order. The exact selected identities remain unchanged.
    self.pileEntryIDs = pileEntryIDs.sorted(by: Self.stableIdentityIsBefore)
    self.action = action
    self.source = source
  }

  private static func stableIdentityIsBefore(
    _ left: PileEntryID,
    _ right: PileEntryID
  ) -> Bool {
    left.rawValue.uuidString < right.rawValue.uuidString
  }
}

public struct PileTriagePreviewEffect: Equatable, Sendable {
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

public enum PileTriagePreparedCommandValidationError: Error, Equatable, Sendable {
  case effectCountMismatch
  case effectIdentityMismatch(PileEntryID)
  case pileEffectMismatch(PileEntryID)
  case destinationEffectMismatch(PileEntryID)
  case duplicateDestinationEffect(ListEntryID)
}

/// A revision-fenced command paired with the exact effects shown in preview.
public struct PileTriagePreparedCommand: Equatable, Sendable {
  public let command: PileTriageCommand
  public let effects: [PileTriagePreviewEffect]

  public init(
    command: PileTriageCommand,
    effects: [PileTriagePreviewEffect]
  ) throws(PileTriagePreparedCommandValidationError) {
    guard effects.count == command.entries.count else {
      throw .effectCountMismatch
    }

    var destinationEntryIDs = Set<ListEntryID>()
    for (target, effect) in zip(command.entries, effects) {
      guard
        target.pileEntryID == effect.pileEntryID,
        target.itemID == effect.itemID
      else {
        throw .effectIdentityMismatch(target.pileEntryID)
      }

      if command.action.removesPilePlacement {
        guard case .removed(let removed) = effect.pilePlacement,
          removed.id == target.pileEntryID,
          removed.itemID == target.itemID,
          removed.revision == target.pileEntryBaseRevision
        else {
          throw .pileEffectMismatch(target.pileEntryID)
        }
      } else {
        guard case .kept(let revision) = effect.pilePlacement,
          revision == target.pileEntryBaseRevision
        else {
          throw .pileEffectMismatch(target.pileEntryID)
        }
      }

      guard let destination = command.action.destination else {
        guard effect.destinationPlacement == .none else {
          throw .destinationEffectMismatch(target.pileEntryID)
        }
        continue
      }

      let effectEntryID: ListEntryID
      switch effect.destinationPlacement {
      case .none:
        throw .destinationEffectMismatch(target.pileEntryID)
      case .existing(let entryID, let listID, let itemID, let revision),
        .created(let entryID, let listID, let itemID, let revision):
        guard
          entryID == target.destinationEntryID,
          listID == destination.listID,
          itemID == target.itemID,
          revision >= 0
        else {
          throw .destinationEffectMismatch(target.pileEntryID)
        }
        effectEntryID = entryID
      }
      guard destinationEntryIDs.insert(effectEntryID).inserted else {
        throw .duplicateDestinationEffect(effectEntryID)
      }
    }

    self.command = command
    self.effects = effects
  }
}

public enum PileTriagePreviewValidationError: Error, Equatable, Sendable {
  case requestCommandMismatch
}

public struct PileTriagePreview: Equatable, Sendable {
  public let request: PileTriagePreviewRequest
  public let preparedCommand: PileTriagePreparedCommand

  public var effects: [PileTriagePreviewEffect] { preparedCommand.effects }

  public init(
    request: PileTriagePreviewRequest,
    preparedCommand: PileTriagePreparedCommand
  ) throws(PileTriagePreviewValidationError) {
    let command = preparedCommand.command
    guard
      command.entries.map(\.pileEntryID) == request.pileEntryIDs,
      command.action == request.action,
      command.source == request.source
    else {
      throw .requestCommandMismatch
    }
    self.request = request
    self.preparedCommand = preparedCommand
  }
}

public enum PileTriagePreviewCorrection: Equatable, Sendable {
  case pileEntriesMissing(missing: [PileEntryID], stillValid: [PileEntryID])
  case destinationMissing(ListID)
  case smartListDestination(ListID)
  case staleDestination(listID: ListID, expected: Int, actual: Int)
}

public enum PileTriagePreviewOutcome: Equatable, Sendable {
  case ready(PileTriagePreview)
  case needsCorrection(PileTriagePreviewCorrection)
}

public protocol PileTriagePlanning: Sendable {
  func pileTriageDestinations() async throws -> [PileTriageDestinationOption]

  func previewPileTriage(
    _ request: PileTriagePreviewRequest
  ) async throws -> PileTriagePreviewOutcome

  func refreshPileTriagePreview(
    _ preview: PileTriagePreview
  ) async throws -> PileTriagePreviewOutcome
}

public enum PileTriageCommitValidationError: Error, Equatable, Sendable {
  case commandMismatch
  case effectsMismatch
}

extension PileTriageCommanding {
  public func commitPileTriage(
    _ preparedCommand: PileTriagePreparedCommand
  ) async throws -> PileTriageReceipt {
    let receipt = try await triagePile(preparedCommand.command)
    guard receipt.command == preparedCommand.command else {
      throw PileTriageCommitValidationError.commandMismatch
    }
    let committedEffects = receipt.entries.map { entry in
      PileTriagePreviewEffect(
        pileEntryID: entry.pileEntryID,
        itemID: entry.itemID,
        pilePlacement: entry.pilePlacement,
        destinationPlacement: entry.destinationPlacement
      )
    }
    guard committedEffects == preparedCommand.effects else {
      throw PileTriageCommitValidationError.effectsMismatch
    }
    return receipt
  }
}

/// The cohesive store-neutral boundary used by a Pile feature.
public protocol PileServicing: PileQuerying, PileTriagePlanning, PileTriageCommanding {}
