import DownTimedDomain
import Foundation
import Testing

@testable import DownTimedApplication

@Test func captureDraftDigestRequiresExactlyThirtyTwoBytes() {
  #expect(CaptureDraftDigest(rawValue: Data(repeating: 0, count: 31)) == nil)
  #expect(CaptureDraftDigest(rawValue: Data(repeating: 0, count: 33)) == nil)
  #expect(CaptureDraftDigest(rawValue: Data(repeating: 0, count: 32)) != nil)
}

@Test func captureDraftDigestUsesTheVersionOneCanonicalVector() throws {
  let draft = ManualCaptureDraft(
    title: try #require(ManualCaptureTitle(rawValue: "The Long Way")),
    kind: .book
  )
  let hexadecimal = CaptureDraftDigest(draft: draft).rawValue.map {
    String(format: "%02x", $0)
  }.joined()

  #expect(hexadecimal == "188e50a5d75c0441c83beb446e6d2be8fdba23cdef86ffba9dfd537f55c9e0d9")
}

@Test func preparationTokenRejectsNegativeOrDuplicateCandidateRevisions() throws {
  let itemID = LibraryItemID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000201")!
  )
  let otherItemID = LibraryItemID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000202")!
  )
  let digest = try #require(CaptureDraftDigest(rawValue: Data(repeating: 7, count: 32)))
  let reviewID = CaptureReviewID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000203")!
  )

  #expect(
    CapturePreparationToken(
      reviewID: reviewID,
      draftDigest: digest,
      candidateRevisions: [CaptureCandidateRevision(itemID: itemID, revision: -1)]
    ) == nil
  )
  #expect(
    CapturePreparationToken(
      reviewID: reviewID,
      draftDigest: digest,
      candidateRevisions: [
        CaptureCandidateRevision(itemID: itemID, revision: 1),
        CaptureCandidateRevision(itemID: itemID, revision: 2),
      ]
    ) == nil
  )

  let token = try #require(
    CapturePreparationToken(
      reviewID: reviewID,
      draftDigest: digest,
      candidateRevisions: [
        CaptureCandidateRevision(itemID: otherItemID, revision: 3),
        CaptureCandidateRevision(itemID: itemID, revision: 2),
      ]
    )
  )
  #expect(token.candidateRevisions.map(\.itemID) == [itemID, otherItemID])
}

@Test func createNewCaptureRequiresAnEmptyReviewedCandidateSet() throws {
  let components = try captureCommandComponents(candidateRevision: 1)

  #expect(throws: CaptureCommitValidationError.unresolvedDuplicateReview) {
    try CaptureCommitCommand(
      id: components.commandID,
      contentRecordID: components.contentRecordID,
      itemID: components.itemID,
      draft: components.draft,
      preparation: components.preparation,
      identityDecision: .createNew,
      placement: .pile(entryID: components.pileEntryID),
      postAction: .none,
      source: .app
    )
  }
}

@Test func captureRejectsAPreparationForADifferentDraft() throws {
  let components = try captureCommandComponents(candidateRevision: nil)
  let otherDraft = ManualCaptureDraft(
    title: try #require(ManualCaptureTitle(rawValue: "A Different Item")),
    kind: .movie
  )

  #expect(throws: CaptureCommitValidationError.draftReviewMismatch) {
    try CaptureCommitCommand(
      id: components.commandID,
      contentRecordID: components.contentRecordID,
      itemID: components.itemID,
      draft: otherDraft,
      preparation: components.preparation,
      identityDecision: .createNew,
      placement: .pile(entryID: components.pileEntryID),
      postAction: .none,
      source: .app
    )
  }
}

@Test func keepSeparateCaptureMustReferenceAReviewedCandidate() throws {
  let components = try captureCommandComponents(candidateRevision: 1)
  let unreviewedItemID = LibraryItemID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000299")!
  )
  let reason = try #require(CaptureDistinctInstanceReason(rawValue: "Separate edition"))

  #expect(throws: CaptureCommitValidationError.unreviewedDuplicateCandidate(unreviewedItemID)) {
    try CaptureCommitCommand(
      id: components.commandID,
      contentRecordID: components.contentRecordID,
      itemID: components.itemID,
      draft: components.draft,
      preparation: components.preparation,
      identityDecision: .keepSeparate(candidateItemID: unreviewedItemID, reason: reason),
      placement: .pile(entryID: components.pileEntryID),
      postAction: .none,
      source: .app
    )
  }
}

@Test func captureRequiresPlacementOrPostAction() throws {
  let components = try captureCommandComponents(candidateRevision: nil)

  #expect(throws: CaptureCommitValidationError.missingPlacementAndPostAction) {
    try CaptureCommitCommand(
      id: components.commandID,
      contentRecordID: components.contentRecordID,
      itemID: components.itemID,
      draft: components.draft,
      preparation: components.preparation,
      identityDecision: .createNew,
      placement: .none,
      postAction: .none,
      source: .app
    )
  }
}

@Test func captureRejectsReusedRawIdentityAcrossAtomicChildren() throws {
  let components = try captureCommandComponents(candidateRevision: nil)
  let reused = UUID(uuidString: "00000000-0000-0000-0000-000000000211")!

  #expect(throws: CaptureCommitValidationError.duplicateChildIdentity(reused)) {
    try CaptureCommitCommand(
      id: components.commandID,
      contentRecordID: ContentRecordID(rawValue: reused),
      itemID: LibraryItemID(rawValue: reused),
      draft: components.draft,
      preparation: components.preparation,
      identityDecision: .createNew,
      placement: .pile(entryID: components.pileEntryID),
      postAction: .none,
      source: .app
    )
  }
}

@Test func captureRejectsNonfinitePostActionInstants() throws {
  let components = try captureCommandComponents(candidateRevision: nil)
  let sessionID = TrackingSessionID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000221")!
  )
  let logEventID = LogEventID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000222")!
  )

  for postAction in [
    CapturePostAction.startJustEnjoying(
      sessionID: sessionID,
      effectiveAt: Date(timeIntervalSinceReferenceDate: .infinity)
    ),
    CapturePostAction.quickLog(
      logEventID: logEventID,
      occurrence: .instant(Date(timeIntervalSinceReferenceDate: .nan))
    ),
  ] {
    #expect(throws: CaptureCommitValidationError.nonFinitePostActionTimestamp) {
      try CaptureCommitCommand(
        id: components.commandID,
        contentRecordID: components.contentRecordID,
        itemID: components.itemID,
        draft: components.draft,
        preparation: components.preparation,
        identityDecision: .createNew,
        placement: .none,
        postAction: postAction,
        source: .app
      )
    }
  }
}

@Test func validCaptureFreezesTheReviewedDraftPlacementAndPostAction() throws {
  let components = try captureCommandComponents(candidateRevision: 4)
  let reason = try #require(CaptureDistinctInstanceReason(rawValue: "Different platform"))
  let occurrence = LogOccurrence.localDate(
    try #require(LocalDate(year: 2026, month: 7, day: 14)),
    selectedIn: try #require(TimeZoneID(rawValue: "Asia/Dubai"))
  )
  let logEventID = LogEventID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000231")!
  )

  let command = try CaptureCommitCommand(
    id: components.commandID,
    contentRecordID: components.contentRecordID,
    itemID: components.itemID,
    draft: components.draft,
    preparation: components.preparation,
    identityDecision: .keepSeparate(
      candidateItemID: try #require(components.preparation.candidateRevisions.first).itemID,
      reason: reason
    ),
    placement: .pile(entryID: components.pileEntryID),
    postAction: .quickLog(logEventID: logEventID, occurrence: occurrence),
    source: .app
  )

  #expect(command.draft == components.draft)
  #expect(command.preparation == components.preparation)
  #expect(command.placement == .pile(entryID: components.pileEntryID))
  #expect(command.postAction == .quickLog(logEventID: logEventID, occurrence: occurrence))
}

@Test func captureCommitCommandDurableEncodingRoundTripsThroughValidation() throws {
  let components = try captureCommandComponents(candidateRevision: nil)
  let command = try CaptureCommitCommand(
    id: components.commandID,
    contentRecordID: components.contentRecordID,
    itemID: components.itemID,
    draft: components.draft,
    preparation: components.preparation,
    identityDecision: .createNew,
    placement: .pile(entryID: components.pileEntryID),
    postAction: .none,
    source: .app
  )

  let encoded = try JSONEncoder().encode(command)
  let decoded = try JSONDecoder().decode(CaptureCommitCommand.self, from: encoded)

  #expect(decoded == command)
}

@Test func captureCommitCommandDecodingRejectsUnknownVersionsAndInvalidPayloads() throws {
  let components = try captureCommandComponents(candidateRevision: nil)
  let command = try CaptureCommitCommand(
    id: components.commandID,
    contentRecordID: components.contentRecordID,
    itemID: components.itemID,
    draft: components.draft,
    preparation: components.preparation,
    identityDecision: .createNew,
    placement: .pile(entryID: components.pileEntryID),
    postAction: .none,
    source: .app
  )
  let encoded = try JSONEncoder().encode(command)
  var object = try #require(
    JSONSerialization.jsonObject(with: encoded) as? [String: Any]
  )

  object["formatVersion"] = 2
  let futureVersion = try JSONSerialization.data(withJSONObject: object)
  #expect(throws: (any Error).self) {
    try JSONDecoder().decode(CaptureCommitCommand.self, from: futureVersion)
  }

  object["formatVersion"] = 1
  var draft = try #require(object["draft"] as? [String: Any])
  draft["title"] = "Different title"
  object["draft"] = draft
  let mismatchedDraft = try JSONSerialization.data(withJSONObject: object)
  #expect(throws: (any Error).self) {
    try JSONDecoder().decode(CaptureCommitCommand.self, from: mismatchedDraft)
  }
}

@Test func smartListsCannotAppearAsCaptureDestinations() throws {
  let listID = ListID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000241")!
  )

  #expect(
    CaptureListDestination(id: listID, title: "Derived", kind: .smart, revision: 0)
      == nil
  )
  let destination = try #require(
    CaptureListDestination(
      id: listID,
      title: "Reading",
      kind: .todo,
      revision: 2
    )
  )
  #expect(destination.id == listID)
  #expect(destination.kind == .todo)
  #expect(destination.revision == 2)
}

@Test func manualPreparationCannotDriftFromItsReviewedCandidateRevisions() throws {
  let components = try captureCommandComponents(candidateRevision: 5)
  let candidateRevision = try #require(components.preparation.candidateRevisions.first)
  let candidate = CaptureDuplicateCandidateSummary(
    contentRecordID: ContentRecordID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000244")!
    ),
    item: capturedMediaSummary(id: candidateRevision.itemID),
    revision: candidateRevision.revision
  )

  #expect(
    ManualCapturePreparation(
      draft: components.draft,
      token: components.preparation,
      candidates: []
    ) == nil
  )
  #expect(
    ManualCapturePreparation(
      draft: components.draft,
      token: components.preparation,
      candidates: [
        CaptureDuplicateCandidateSummary(
          contentRecordID: candidate.contentRecordID,
          item: candidate.item,
          revision: candidate.revision + 1
        )
      ]
    ) == nil
  )
  #expect(
    ManualCapturePreparation(
      draft: components.draft,
      token: components.preparation,
      candidates: [candidate]
    ) != nil
  )

  let differentDraft = ManualCaptureDraft(
    title: try #require(ManualCaptureTitle(rawValue: "A Different Draft")),
    kind: .book
  )
  #expect(
    ManualCapturePreparation(
      draft: differentDraft,
      token: components.preparation,
      candidates: [candidate]
    ) == nil
  )
}

@Test func captureReceiptMustMatchEveryDeterministicCommandChild() throws {
  let components = try captureCommandComponents(candidateRevision: nil)
  let occurrence = LogOccurrence.localDate(
    try #require(LocalDate(year: 2026, month: 7, day: 14)),
    selectedIn: try #require(TimeZoneID(rawValue: "Asia/Dubai"))
  )
  let eventID = LogEventID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000242")!
  )
  let command = try CaptureCommitCommand(
    id: components.commandID,
    contentRecordID: components.contentRecordID,
    itemID: components.itemID,
    draft: components.draft,
    preparation: components.preparation,
    identityDecision: .createNew,
    placement: .pile(entryID: components.pileEntryID),
    postAction: .quickLog(logEventID: eventID, occurrence: occurrence),
    source: .app
  )
  let item = capturedMediaSummary(id: components.itemID)
  let wrongEvent = LogbookEntry(
    id: LogEventID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000243")!
    ),
    itemID: components.itemID,
    title: item.title,
    eventDescription: "Logged",
    occurrence: occurrence,
    recordedAt: Date(timeIntervalSince1970: 1_783_990_800),
    kind: .book,
    assetName: item.assetName
  )

  #expect(throws: CaptureReceiptValidationError.childMismatch) {
    try CaptureCommitReceipt(
      command: command,
      item: item,
      placement: command.placement,
      session: nil,
      logEvent: wrongEvent,
      committedAt: Date(timeIntervalSince1970: 1_783_990_800)
    )
  }
}

@Test func validCaptureReceiptEchoesTheWholeFrozenCommand() throws {
  let components = try captureCommandComponents(candidateRevision: nil)
  let sessionID = TrackingSessionID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000251")!
  )
  let effectiveAt = Date(timeIntervalSince1970: 1_783_990_800)
  let command = try CaptureCommitCommand(
    id: components.commandID,
    contentRecordID: components.contentRecordID,
    itemID: components.itemID,
    draft: components.draft,
    preparation: components.preparation,
    identityDecision: .createNew,
    placement: .pile(entryID: components.pileEntryID),
    postAction: .startJustEnjoying(sessionID: sessionID, effectiveAt: effectiveAt),
    source: .app
  )
  let item = capturedMediaSummary(id: components.itemID)
  let session = TrackingSessionSummary(
    id: sessionID,
    media: item,
    mode: .justEnjoying,
    state: .active,
    startDate: effectiveAt,
    lifecycleRevision: 0
  )

  let receipt = try CaptureCommitReceipt(
    command: command,
    item: item,
    placement: command.placement,
    session: session,
    logEvent: nil,
    committedAt: effectiveAt
  )

  #expect(receipt.command == command)
  #expect(receipt.item == item)
  #expect(receipt.session == session)
  #expect(receipt.logEvent == nil)
}

private struct CaptureCommandComponents {
  let commandID: CommandID
  let contentRecordID: ContentRecordID
  let itemID: LibraryItemID
  let pileEntryID: PileEntryID
  let draft: ManualCaptureDraft
  let preparation: CapturePreparationToken
}

private func captureCommandComponents(
  candidateRevision: Int?
) throws -> CaptureCommandComponents {
  let candidateItemID = LibraryItemID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000204")!
  )
  let candidateRevisions =
    candidateRevision.map {
      [CaptureCandidateRevision(itemID: candidateItemID, revision: $0)]
    } ?? []
  let draft = ManualCaptureDraft(
    title: try #require(ManualCaptureTitle(rawValue: "The Long Way")),
    kind: .book
  )
  let digest = CaptureDraftDigest(draft: draft)
  let preparation = try #require(
    CapturePreparationToken(
      reviewID: CaptureReviewID(
        rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000205")!
      ),
      draftDigest: digest,
      candidateRevisions: candidateRevisions
    )
  )

  return CaptureCommandComponents(
    commandID: CommandID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000206")!
    ),
    contentRecordID: ContentRecordID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000207")!
    ),
    itemID: LibraryItemID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000208")!
    ),
    pileEntryID: PileEntryID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000209")!
    ),
    draft: draft,
    preparation: preparation
  )
}

private func capturedMediaSummary(id: LibraryItemID) -> MediaSummary {
  MediaSummary(
    id: id,
    title: "The Long Way",
    subtitle: "Added locally",
    detail: "Not started",
    kind: .book,
    progressFraction: nil,
    assetName: "captured-book"
  )
}
