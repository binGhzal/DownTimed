import CryptoKit
import DownTimedDomain
import Foundation

@frozen
public struct CaptureDraftDigest: RawRepresentable, Codable, Hashable, Sendable {
  public let rawValue: Data

  private enum CodingKeys: String, CodingKey {
    case rawValue
  }

  public init?(rawValue: Data) {
    guard rawValue.count == 32 else { return nil }
    self.rawValue = rawValue
  }

  public init(draft: ManualCaptureDraft) {
    var canonical = Data([1])
    Self.appendLengthPrefixed(Data(draft.kind.rawValue.utf8), to: &canonical)
    Self.appendLengthPrefixed(Data(draft.title.rawValue.utf8), to: &canonical)
    rawValue = Data(SHA256.hash(data: canonical))
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    let rawValue = try container.decode(Data.self, forKey: .rawValue)
    guard let value = Self(rawValue: rawValue) else {
      throw DecodingError.dataCorruptedError(
        forKey: .rawValue,
        in: container,
        debugDescription: "A capture draft digest must contain exactly 32 bytes."
      )
    }
    self = value
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(rawValue, forKey: .rawValue)
  }

  private static func appendLengthPrefixed(_ value: Data, to data: inout Data) {
    let length = UInt64(value.count)
    for shift in stride(from: 56, through: 0, by: -8) {
      data.append(UInt8(truncatingIfNeeded: length >> UInt64(shift)))
    }
    data.append(value)
  }
}

public struct ManualCaptureDraft: Codable, Hashable, Sendable {
  public let title: ManualCaptureTitle
  public let kind: ContentKind

  public init(title: ManualCaptureTitle, kind: ContentKind) {
    self.title = title
    self.kind = kind
  }
}

public struct CaptureCandidateRevision: Codable, Hashable, Sendable {
  public let itemID: LibraryItemID
  public let revision: Int

  public init(itemID: LibraryItemID, revision: Int) {
    self.itemID = itemID
    self.revision = revision
  }
}

/// A durable reference to a previously prepared duplicate review.
///
/// This value freezes the review inputs for replay, but it is not an
/// authorization capability. A persistence adapter must load the matching
/// preparation by `reviewID` and atomically revalidate the digest and current
/// candidate revisions before committing.
public struct CapturePreparationToken: Codable, Hashable, Sendable {
  public let reviewID: CaptureReviewID
  public let draftDigest: CaptureDraftDigest
  public let candidateRevisions: [CaptureCandidateRevision]

  private enum CodingKeys: String, CodingKey {
    case reviewID
    case draftDigest
    case candidateRevisions
  }

  public init?(
    reviewID: CaptureReviewID,
    draftDigest: CaptureDraftDigest,
    candidateRevisions: [CaptureCandidateRevision]
  ) {
    guard candidateRevisions.allSatisfy({ $0.revision >= 0 }) else { return nil }
    guard Set(candidateRevisions.map(\.itemID)).count == candidateRevisions.count else {
      return nil
    }

    self.reviewID = reviewID
    self.draftDigest = draftDigest
    self.candidateRevisions = candidateRevisions.sorted {
      $0.itemID.rawValue.uuidString < $1.itemID.rawValue.uuidString
    }
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    let reviewID = try container.decode(CaptureReviewID.self, forKey: .reviewID)
    let draftDigest = try container.decode(CaptureDraftDigest.self, forKey: .draftDigest)
    let candidateRevisions = try container.decode(
      [CaptureCandidateRevision].self,
      forKey: .candidateRevisions
    )
    guard
      let value = Self(
        reviewID: reviewID,
        draftDigest: draftDigest,
        candidateRevisions: candidateRevisions
      )
    else {
      throw DecodingError.dataCorruptedError(
        forKey: .candidateRevisions,
        in: container,
        debugDescription: "Capture candidate revisions must be nonnegative and unique."
      )
    }
    self = value
  }
}

public enum CaptureCommitIdentityDecision: Codable, Hashable, Sendable {
  case createNew
  case keepSeparate(
    candidateItemID: LibraryItemID,
    reason: CaptureDistinctInstanceReason
  )
}

public enum CaptureCommitValidationError: Error, Equatable, Sendable {
  case draftReviewMismatch
  case unresolvedDuplicateReview
  case unreviewedDuplicateCandidate(LibraryItemID)
  case missingPlacementAndPostAction
  case duplicateChildIdentity(UUID)
  case nonFinitePostActionTimestamp
}

public struct CaptureCommitCommand: Codable, Equatable, Sendable {
  public static let currentFormatVersion = 1

  public let id: CommandID
  public let contentRecordID: ContentRecordID
  public let itemID: LibraryItemID
  public let draft: ManualCaptureDraft
  public let preparation: CapturePreparationToken
  public let identityDecision: CaptureCommitIdentityDecision
  public let placement: CapturePlacement
  public let postAction: CapturePostAction
  public let source: TrackerCommandSource

  private enum CodingKeys: String, CodingKey {
    case formatVersion
    case id
    case contentRecordID
    case itemID
    case draft
    case preparation
    case identityDecision
    case placement
    case postAction
    case source
  }

  public init(
    id: CommandID,
    contentRecordID: ContentRecordID,
    itemID: LibraryItemID,
    draft: ManualCaptureDraft,
    preparation: CapturePreparationToken,
    identityDecision: CaptureCommitIdentityDecision,
    placement: CapturePlacement,
    postAction: CapturePostAction,
    source: TrackerCommandSource
  ) throws(CaptureCommitValidationError) {
    guard preparation.draftDigest == CaptureDraftDigest(draft: draft) else {
      throw .draftReviewMismatch
    }

    switch identityDecision {
    case .createNew:
      guard preparation.candidateRevisions.isEmpty else {
        throw .unresolvedDuplicateReview
      }
    case .keepSeparate(let candidateItemID, _):
      guard preparation.candidateRevisions.contains(where: { $0.itemID == candidateItemID }) else {
        throw .unreviewedDuplicateCandidate(candidateItemID)
      }
    }

    guard placement != .none || postAction != .none else {
      throw .missingPlacementAndPostAction
    }

    switch postAction {
    case .none:
      break
    case .startJustEnjoying(_, let effectiveAt):
      guard effectiveAt.timeIntervalSinceReferenceDate.isFinite else {
        throw .nonFinitePostActionTimestamp
      }
    case .quickLog(_, .instant(let instant)):
      guard instant.timeIntervalSinceReferenceDate.isFinite else {
        throw .nonFinitePostActionTimestamp
      }
    case .quickLog(_, .localDate):
      break
    }

    var identities = [
      id.rawValue,
      contentRecordID.rawValue,
      itemID.rawValue,
      preparation.reviewID.rawValue,
    ]
    identities.append(contentsOf: preparation.candidateRevisions.map(\.itemID.rawValue))
    if let pileEntryID = placement.pileEntryID {
      identities.append(pileEntryID.rawValue)
    }
    if let listEntryID = placement.listEntryID {
      identities.append(listEntryID.rawValue)
    }
    if let sessionID = postAction.sessionID {
      identities.append(sessionID.rawValue)
    }
    if let logEventID = postAction.logEventID {
      identities.append(logEventID.rawValue)
    }

    var seen = Set<UUID>()
    for identity in identities where !seen.insert(identity).inserted {
      throw .duplicateChildIdentity(identity)
    }

    self.id = id
    self.contentRecordID = contentRecordID
    self.itemID = itemID
    self.draft = draft
    self.preparation = preparation
    self.identityDecision = identityDecision
    self.placement = placement
    self.postAction = postAction
    self.source = source
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    let formatVersion = try container.decode(Int.self, forKey: .formatVersion)
    guard formatVersion == Self.currentFormatVersion else {
      throw DecodingError.dataCorruptedError(
        forKey: .formatVersion,
        in: container,
        debugDescription: "Unsupported capture-command format."
      )
    }

    do {
      self = try Self(
        id: container.decode(CommandID.self, forKey: .id),
        contentRecordID: container.decode(ContentRecordID.self, forKey: .contentRecordID),
        itemID: container.decode(LibraryItemID.self, forKey: .itemID),
        draft: container.decode(ManualCaptureDraft.self, forKey: .draft),
        preparation: container.decode(CapturePreparationToken.self, forKey: .preparation),
        identityDecision: container.decode(
          CaptureCommitIdentityDecision.self,
          forKey: .identityDecision
        ),
        placement: container.decode(CapturePlacement.self, forKey: .placement),
        postAction: container.decode(CapturePostAction.self, forKey: .postAction),
        source: container.decode(TrackerCommandSource.self, forKey: .source)
      )
    } catch let error as DecodingError {
      throw error
    } catch {
      throw DecodingError.dataCorrupted(
        .init(
          codingPath: container.codingPath,
          debugDescription: "Capture-command invariants were not satisfied."
        )
      )
    }
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(Self.currentFormatVersion, forKey: .formatVersion)
    try container.encode(id, forKey: .id)
    try container.encode(contentRecordID, forKey: .contentRecordID)
    try container.encode(itemID, forKey: .itemID)
    try container.encode(draft, forKey: .draft)
    try container.encode(preparation, forKey: .preparation)
    try container.encode(identityDecision, forKey: .identityDecision)
    try container.encode(placement, forKey: .placement)
    try container.encode(postAction, forKey: .postAction)
    try container.encode(source, forKey: .source)
  }
}

public struct CaptureListDestination: Identifiable, Equatable, Sendable {
  public let id: ListID
  public let title: String
  public let kind: DowntimeListKind
  public let revision: Int

  public init?(
    id: ListID,
    title: String,
    kind: DowntimeListKind,
    revision: Int
  ) {
    let normalizedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !normalizedTitle.isEmpty, kind.acceptsExplicitPlacement, revision >= 0 else {
      return nil
    }
    self.id = id
    self.title = normalizedTitle
    self.kind = kind
    self.revision = revision
  }
}

public struct CaptureDestinationSnapshot: Equatable, Sendable {
  public let pileAvailable: Bool
  public let lists: [CaptureListDestination]

  public init(
    pileAvailable: Bool,
    lists: [CaptureListDestination]
  ) {
    self.pileAvailable = pileAvailable
    self.lists = lists
  }
}

public struct CaptureDuplicateCandidateSummary: Equatable, Sendable {
  public let contentRecordID: ContentRecordID
  public let item: MediaSummary
  public let revision: Int

  public init(
    contentRecordID: ContentRecordID,
    item: MediaSummary,
    revision: Int
  ) {
    self.contentRecordID = contentRecordID
    self.item = item
    self.revision = revision
  }
}

public struct ManualCapturePreparation: Equatable, Sendable {
  public let draft: ManualCaptureDraft
  public let token: CapturePreparationToken
  public let candidates: [CaptureDuplicateCandidateSummary]

  public init?(
    draft: ManualCaptureDraft,
    token: CapturePreparationToken,
    candidates: [CaptureDuplicateCandidateSummary]
  ) {
    guard CaptureDraftDigest(draft: draft) == token.draftDigest else { return nil }
    let candidateRevisions = candidates.map {
      CaptureCandidateRevision(itemID: $0.item.itemID, revision: $0.revision)
    }.sorted {
      $0.itemID.rawValue.uuidString < $1.itemID.rawValue.uuidString
    }
    guard candidateRevisions == token.candidateRevisions else { return nil }
    self.draft = draft
    self.token = token
    self.candidates = candidates
  }
}

public enum CaptureReceiptValidationError: Error, Equatable, Sendable {
  case childMismatch
  case nonFiniteCommittedAt
}

public enum CaptureWorkflowError: Error, Equatable, Sendable {
  case preparationNotFound(CaptureReviewID)
  case preparationMismatch(CaptureReviewID)
  case stalePreparation(CaptureReviewID)
  case staleDestination(ListID)
}

public struct CaptureCommitReceipt: Equatable, Sendable {
  public let command: CaptureCommitCommand
  public let item: MediaSummary
  public let placement: CapturePlacement
  public let session: TrackingSessionSummary?
  public let logEvent: LogbookEntry?
  public let committedAt: Date

  public init(
    command: CaptureCommitCommand,
    item: MediaSummary,
    placement: CapturePlacement,
    session: TrackingSessionSummary?,
    logEvent: LogbookEntry?,
    committedAt: Date
  ) throws(CaptureReceiptValidationError) {
    guard committedAt.timeIntervalSinceReferenceDate.isFinite else {
      throw .nonFiniteCommittedAt
    }
    guard item.itemID == command.itemID,
      item.title == command.draft.title.rawValue,
      item.kind == command.draft.kind,
      placement == command.placement
    else {
      throw .childMismatch
    }

    switch command.postAction {
    case .none:
      guard session == nil, logEvent == nil else { throw .childMismatch }
    case .startJustEnjoying(let sessionID, let effectiveAt):
      guard let session,
        session.sessionID == sessionID,
        session.itemID == command.itemID,
        session.mode == .justEnjoying,
        session.state == .active,
        session.startDate == effectiveAt,
        logEvent == nil
      else {
        throw .childMismatch
      }
    case .quickLog(let logEventID, let occurrence):
      guard session == nil,
        let logEvent,
        logEvent.id == logEventID,
        logEvent.itemID == command.itemID,
        logEvent.occurrence == occurrence
      else {
        throw .childMismatch
      }
    }

    self.command = command
    self.item = item
    self.placement = placement
    self.session = session
    self.logEvent = logEvent
    self.committedAt = committedAt
  }
}

public protocol CaptureWorkflowServicing: Sendable {
  func prepareManualCapture(
    _ draft: ManualCaptureDraft
  ) async throws -> ManualCapturePreparation

  func captureDestinations() async throws -> CaptureDestinationSnapshot

  /// Commits only after reloading the durable preparation and checking its
  /// exact draft digest and candidate revisions in the same transaction.
  func commitCapture(
    _ command: CaptureCommitCommand
  ) async throws -> CaptureCommitReceipt
}
