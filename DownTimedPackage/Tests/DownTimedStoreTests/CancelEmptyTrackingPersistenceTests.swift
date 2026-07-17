import DownTimedApplication
import DownTimedDomain
import Foundation
import SwiftData
import Testing

@testable import DownTimedStore

@Suite(.serialized)
struct CancelEmptyTrackingPersistenceTests {
  @Test func activeEmptyJustEnjoyingSessionCancelsAndReplaysAcrossReopen() async throws {
    let location = try CancelEmptyStoreLocation()
    defer { location.remove() }
    let capturedAt = Date(timeIntervalSince1970: 1_784_300_000)
    let startedAt = capturedAt.addingTimeInterval(1)
    let cancelledAt = capturedAt.addingTimeInterval(2)
    let committedAt = capturedAt.addingTimeInterval(3)
    let sessionID: TrackingSessionID

    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: capturedAt)
      )
      let itemID = try await store.capture(
        CaptureItemCommand(
          id: cancelCommandID("000000001001"),
          title: "An Empty Session",
          kind: .book
        )
      ).itemID
      sessionID = try await store.startTracking(
        StartTrackingCommand(
          id: cancelCommandID("000000001002"),
          itemID: itemID,
          itemTrackingLifecycleBaseRevision: 0,
          effectiveAt: startedAt
        )
      ).sessionID
    }

    let command = CancelEmptyTrackingCommand(
      id: cancelCommandID("000000001003"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 0,
      progressBasis: .emptyV1,
      occurredAt: cancelledAt,
      source: .app
    )
    let originalReceipt: CancelEmptyTrackingReceipt
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: committedAt)
      )
      originalReceipt = try await store.cancelEmptyTracking(command)
      #expect(originalReceipt.command == command)
      #expect(originalReceipt.committedAt == committedAt)
      #expect(originalReceipt.session.sessionID == sessionID)
      #expect(originalReceipt.session.state == .cancelled)
      #expect(originalReceipt.session.lifecycleRevision == 1)
      #expect(originalReceipt.session.progressBasis == .emptyV1)
      #expect(try await store.enjoying().inProgress.isEmpty)
      #expect(try await store.enjoying().paused.isEmpty)
      #expect(
        try await store.persistenceRowCounts()
          == TrackerStoreRowCounts(
            libraryItems: 1,
            sessions: 1,
            logEvents: 0,
            operations: 3,
            lifecycleEvents: 2
          )
      )
    }

    let reopened = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: committedAt.addingTimeInterval(60))
    )
    #expect(try await reopened.cancelEmptyTracking(command) == originalReceipt)
    #expect(try await reopened.trackingSessionDetail(id: sessionID) == originalReceipt.session)
  }

  @Test func pausedEmptyJustEnjoyingSessionCancelsWithExactLifecycleEvidence() async throws {
    let location = try CancelEmptyStoreLocation()
    defer { location.remove() }
    let now = Date(timeIntervalSince1970: 1_784_301_000)
    let store = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: now)
    )
    let itemID = try await store.capture(
      CaptureItemCommand(
        id: cancelCommandID("000000001011"),
        title: "Pause Then Cancel",
        kind: .audiobook
      )
    ).itemID
    let sessionID = try await store.startTracking(
      StartTrackingCommand(
        id: cancelCommandID("000000001012"),
        itemID: itemID,
        itemTrackingLifecycleBaseRevision: 0,
        effectiveAt: now.addingTimeInterval(1)
      )
    ).sessionID
    _ = try await store.pauseTracking(
      PauseTrackingCommand(
        id: cancelCommandID("000000001013"),
        sessionID: sessionID,
        sessionLifecycleBaseRevision: 0,
        progressBasis: .emptyV1,
        occurredAt: now.addingTimeInterval(2),
        source: .app
      )
    )
    let command = CancelEmptyTrackingCommand(
      id: cancelCommandID("000000001014"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 1,
      progressBasis: .emptyV1,
      occurredAt: now.addingTimeInterval(3),
      source: .app
    )

    let receipt = try await store.cancelEmptyTracking(command)
    #expect(receipt.session.state == .cancelled)
    #expect(receipt.session.lifecycleRevision == 2)
    #expect(receipt.session.progressBasis == .emptyV1)
    #expect(try await store.enjoying().inProgress.isEmpty)
    #expect(try await store.enjoying().paused.isEmpty)
    #expect(try await store.logbook().sections.isEmpty)
    #expect(
      try await store.persistenceRowCounts()
        == TrackerStoreRowCounts(
          libraryItems: 1,
          sessions: 1,
          logEvents: 0,
          operations: 4,
          lifecycleEvents: 3
        )
    )

    let context = try location.currentModelContext()
    let operation = try #require(
      try context.fetch(FetchDescriptor<StoredOperation>()).first {
        $0.id == command.id.rawValue
      }
    )
    #expect(operation.commandKindRawValue == StoredCommandKind.cancelEmptyTracking.rawValue)
    #expect(operation.outcomeKindRawValue == StoredOutcomeKind.success.rawValue)
    #expect(operation.receiptLogEventID == nil)
    let event = try #require(
      try context.fetch(FetchDescriptor<StoredSessionLifecycleEvent>()).first {
        $0.id == command.id.rawValue
      }
    )
    #expect(event.kindRawValue == StoredSessionLifecycleKind.cancel.rawValue)
    #expect(event.fromStateRawValue == TrackingSessionState.paused.rawValue)
    #expect(event.toStateRawValue == TrackingSessionState.cancelled.rawValue)
    #expect(event.baseLifecycleRevision == 1)
    #expect(event.resultingLifecycleRevision == 2)
    #expect(event.progressProjectionRevision == ProgressProjectionBasis.emptyV1.revision)
    #expect(event.progressProjectionDigest == ProgressProjectionBasis.emptyV1.digest.rawValue)
    #expect(event.occurredAt == command.occurredAt)
    #expect(event.recordedAt == now)
    #expect(event.sourceRawValue == TrackerCommandSource.app.rawValue)
  }

  @Test func cancelledHistoryRemainsReplayableAfterAReplacementSessionStarts() async throws {
    let location = try CancelEmptyStoreLocation()
    defer { location.remove() }
    let now = Date(timeIntervalSince1970: 1_784_302_000)
    let itemID: LibraryItemID
    let cancelledSessionID: TrackingSessionID
    let cancelCommand: CancelEmptyTrackingCommand
    let cancelReceipt: CancelEmptyTrackingReceipt

    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: now)
      )
      itemID = try await store.capture(
        CaptureItemCommand(
          id: cancelCommandID("000000001021"),
          title: "A Clean Restart",
          kind: .television
        )
      ).itemID
      cancelledSessionID = try await store.startTracking(
        StartTrackingCommand(
          id: cancelCommandID("000000001022"),
          itemID: itemID,
          itemTrackingLifecycleBaseRevision: 0,
          effectiveAt: now.addingTimeInterval(1)
        )
      ).sessionID
      cancelCommand = CancelEmptyTrackingCommand(
        id: cancelCommandID("000000001023"),
        sessionID: cancelledSessionID,
        sessionLifecycleBaseRevision: 0,
        progressBasis: .emptyV1,
        occurredAt: now.addingTimeInterval(2),
        source: .app
      )
      cancelReceipt = try await store.cancelEmptyTracking(cancelCommand)
    }

    let replacementSessionID: TrackingSessionID
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: now.addingTimeInterval(3))
      )
      let replacement = try await store.startTracking(
        StartTrackingCommand(
          id: cancelCommandID("000000001024"),
          itemID: itemID,
          itemTrackingLifecycleBaseRevision: 1,
          effectiveAt: now.addingTimeInterval(3)
        )
      )
      replacementSessionID = replacement.sessionID
      #expect(replacement.itemTrackingLifecycleRevision == 2)
    }

    let reopened = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: now.addingTimeInterval(4))
    )
    #expect(try await reopened.cancelEmptyTracking(cancelCommand) == cancelReceipt)
    #expect(
      try await reopened.trackingSessionDetail(id: cancelledSessionID)
        == cancelReceipt.session
    )
    let enjoying = try await reopened.enjoying()
    #expect(enjoying.inProgress.map(\.sessionID) == [replacementSessionID])
    #expect(enjoying.paused.isEmpty)
    #expect(
      try await reopened.libraryItemDetail(id: itemID)?.currentSession?.sessionID
        == replacementSessionID
    )
    #expect(
      try await reopened.libraryItemDetail(id: itemID)?.item.trackingLifecycleRevision
        == 2
    )
  }

  @Test func validationIsOrderedAndDurableFailuresReplayTheirOriginalFacts() async throws {
    let location = try CancelEmptyStoreLocation()
    defer { location.remove() }
    let now = Date(timeIntervalSince1970: 1_784_303_000)
    let store = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: now)
    )
    let itemID = try await store.capture(
      CaptureItemCommand(
        id: cancelCommandID("000000001031"),
        title: "Cancel Validation",
        kind: .game
      )
    ).itemID
    let sessionID = try await store.startTracking(
      StartTrackingCommand(
        id: cancelCommandID("000000001032"),
        itemID: itemID,
        itemTrackingLifecycleBaseRevision: 0,
        effectiveAt: now
      )
    ).sessionID
    let otherDigest = try #require(
      ProgressProjectionDigest(rawValue: Data(repeating: 0x71, count: 32))
    )
    let missingSessionID = TrackingSessionID(
      rawValue: cancelCommandID("000000001033").rawValue
    )
    let missing = CancelEmptyTrackingCommand(
      id: cancelCommandID("000000001034"),
      sessionID: missingSessionID,
      sessionLifecycleBaseRevision: 99,
      progressBasis: ProgressProjectionBasis(revision: 99, digest: otherDigest),
      occurredAt: now,
      source: .app
    )
    let staleLifecycle = CancelEmptyTrackingCommand(
      id: cancelCommandID("000000001035"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 7,
      progressBasis: ProgressProjectionBasis(revision: 8, digest: otherDigest),
      occurredAt: now,
      source: .app
    )
    let staleProgress = CancelEmptyTrackingCommand(
      id: cancelCommandID("000000001036"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 0,
      progressBasis: ProgressProjectionBasis(revision: 8, digest: otherDigest),
      occurredAt: now,
      source: .app
    )
    let digestConflict = CancelEmptyTrackingCommand(
      id: cancelCommandID("000000001037"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 0,
      progressBasis: ProgressProjectionBasis(revision: 0, digest: otherDigest),
      occurredAt: now,
      source: .app
    )

    await #expect(throws: TrackerCommandError.sessionNotFound(missingSessionID)) {
      try await store.cancelEmptyTracking(missing)
    }
    await #expect(
      throws: TrackerCommandError.staleSessionLifecycleRevision(
        sessionID: sessionID,
        expected: 7,
        actual: 0
      )
    ) {
      try await store.cancelEmptyTracking(staleLifecycle)
    }
    await #expect(
      throws: TrackerCommandError.staleProgressProjectionRevision(
        sessionID: sessionID,
        expected: 8,
        actual: 0
      )
    ) {
      try await store.cancelEmptyTracking(staleProgress)
    }
    await #expect(
      throws: TrackerCommandError.progressProjectionConflict(
        sessionID: sessionID,
        expected: otherDigest,
        actual: .emptyV1
      )
    ) {
      try await store.cancelEmptyTracking(digestConflict)
    }

    let successful = CancelEmptyTrackingCommand(
      id: cancelCommandID("000000001038"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 0,
      progressBasis: .emptyV1,
      occurredAt: now.addingTimeInterval(1),
      source: .app
    )
    _ = try await store.cancelEmptyTracking(successful)
    let invalidState = CancelEmptyTrackingCommand(
      id: cancelCommandID("000000001039"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 1,
      progressBasis: .emptyV1,
      occurredAt: now.addingTimeInterval(2),
      source: .app
    )
    await #expect(
      throws: TrackerCommandError.invalidSessionTransition(
        sessionID: sessionID,
        actual: .cancelled,
        requested: .cancelled
      )
    ) {
      try await store.cancelEmptyTracking(invalidState)
    }

    let reopened = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: now.addingTimeInterval(60))
    )
    await #expect(throws: TrackerCommandError.sessionNotFound(missingSessionID)) {
      try await reopened.cancelEmptyTracking(missing)
    }
    await #expect(
      throws: TrackerCommandError.staleSessionLifecycleRevision(
        sessionID: sessionID,
        expected: 7,
        actual: 0
      )
    ) {
      try await reopened.cancelEmptyTracking(staleLifecycle)
    }
    await #expect(
      throws: TrackerCommandError.staleProgressProjectionRevision(
        sessionID: sessionID,
        expected: 8,
        actual: 0
      )
    ) {
      try await reopened.cancelEmptyTracking(staleProgress)
    }
    await #expect(
      throws: TrackerCommandError.progressProjectionConflict(
        sessionID: sessionID,
        expected: otherDigest,
        actual: .emptyV1
      )
    ) {
      try await reopened.cancelEmptyTracking(digestConflict)
    }
    await #expect(
      throws: TrackerCommandError.invalidSessionTransition(
        sessionID: sessionID,
        actual: .cancelled,
        requested: .cancelled
      )
    ) {
      try await reopened.cancelEmptyTracking(invalidState)
    }

    let context = try location.currentModelContext()
    let failureIDs = Set([
      missing.id.rawValue,
      staleLifecycle.id.rawValue,
      staleProgress.id.rawValue,
      digestConflict.id.rawValue,
      invalidState.id.rawValue,
    ])
    let operations = try context.fetch(FetchDescriptor<StoredOperation>())
    let failureOperations = operations.filter { failureIDs.contains($0.id) }
    let allFailuresAreCancelOperations = failureOperations.allSatisfy { operation in
      operation.commandKindRawValue == StoredCommandKind.cancelEmptyTracking.rawValue
        && operation.outcomeKindRawValue == StoredOutcomeKind.failure.rawValue
    }
    #expect(allFailuresAreCancelOperations)
    let lifecycleEvents = try context.fetch(
      FetchDescriptor<StoredSessionLifecycleEvent>()
    )
    let lifecycleEventIDs = Set(lifecycleEvents.map { $0.id })
    #expect(failureIDs.isDisjoint(with: lifecycleEventIDs))
  }

  @Test func directReplayRejectsANonemptyCancelSuccessEnvelope() throws {
    let basis = cancelNonemptyBasis(revision: 1, byte: 0x81)
    let command = CancelEmptyTrackingCommand(
      id: cancelCommandID("000000001041"),
      sessionID: TrackingSessionID(rawValue: cancelCommandID("000000001042").rawValue),
      sessionLifecycleBaseRevision: 0,
      progressBasis: basis,
      occurredAt: Date(timeIntervalSince1970: 1_784_304_000),
      source: .app
    )
    let summary = TrackingSessionSummary(
      id: command.sessionID,
      media: MediaSummary(
        id: LibraryItemID(rawValue: cancelCommandID("000000001043").rawValue),
        title: "Forged Nonempty Cancellation",
        subtitle: "Just Enjoying",
        detail: "Started",
        kind: .book,
        progressFraction: nil,
        assetName: "captured-book",
        trackingLifecycleRevision: 1
      ),
      mode: .justEnjoying,
      state: .cancelled,
      startDate: command.occurredAt.addingTimeInterval(-1),
      lifecycleRevision: 1,
      progressBasis: basis
    )
    let operation = StoredOperation.cancelEmptySuccess(
      command: command,
      receipt: CancelEmptyTrackingReceipt(
        command: command,
        session: summary,
        committedAt: command.occurredAt
      )
    )

    #expect(throws: SwiftDataTrackerStoreError.corruptStore) {
      try operation.replayCancelEmpty(command)
    }
  }

  @Test func semanticFalseCancelFailuresFailClosedDuringDirectReplay() throws {
    let now = Date(timeIntervalSince1970: 1_784_305_000)
    let sessionID = TrackingSessionID(rawValue: cancelCommandID("000000001051").rawValue)

    let staleLifecycleCommand = CancelEmptyTrackingCommand(
      id: cancelCommandID("000000001052"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 2,
      progressBasis: .emptyV1,
      occurredAt: now,
      source: .app
    )
    let falseStaleLifecycle = try StoredOperation.cancelEmptyFailure(
      command: staleLifecycleCommand,
      error: .staleSessionLifecycleRevision(
        sessionID: sessionID,
        expected: 2,
        actual: 1
      ),
      recordedAt: now
    )
    falseStaleLifecycle.failureActualRevision = 2
    #expect(throws: SwiftDataTrackerStoreError.corruptStore) {
      try falseStaleLifecycle.replayCancelEmpty(staleLifecycleCommand)
    }

    let staleProgressCommand = CancelEmptyTrackingCommand(
      id: cancelCommandID("000000001053"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 0,
      progressBasis: ProgressProjectionBasis(revision: 2, digest: .emptyV1),
      occurredAt: now,
      source: .app
    )
    let falseStaleProgress = try StoredOperation.cancelEmptyFailure(
      command: staleProgressCommand,
      error: .staleProgressProjectionRevision(
        sessionID: sessionID,
        expected: 2,
        actual: 1
      ),
      recordedAt: now
    )
    falseStaleProgress.failureActualRevision = 2
    #expect(throws: SwiftDataTrackerStoreError.corruptStore) {
      try falseStaleProgress.replayCancelEmpty(staleProgressCommand)
    }

    let expectedDigest = cancelNonemptyBasis(revision: 0, byte: 0x82).digest
    let actualDigest = cancelNonemptyBasis(revision: 0, byte: 0x83).digest
    let conflictCommand = CancelEmptyTrackingCommand(
      id: cancelCommandID("000000001054"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 0,
      progressBasis: ProgressProjectionBasis(revision: 0, digest: expectedDigest),
      occurredAt: now,
      source: .app
    )
    let falseConflict = try StoredOperation.cancelEmptyFailure(
      command: conflictCommand,
      error: .progressProjectionConflict(
        sessionID: sessionID,
        expected: expectedDigest,
        actual: actualDigest
      ),
      recordedAt: now
    )
    falseConflict.failureActualProgressDigest = expectedDigest.rawValue
    #expect(throws: SwiftDataTrackerStoreError.corruptStore) {
      try falseConflict.replayCancelEmpty(conflictCommand)
    }

    let invalidStateCommand = CancelEmptyTrackingCommand(
      id: cancelCommandID("000000001055"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 0,
      progressBasis: .emptyV1,
      occurredAt: now,
      source: .app
    )
    let falseInvalidState = try StoredOperation.cancelEmptyFailure(
      command: invalidStateCommand,
      error: .invalidSessionTransition(
        sessionID: sessionID,
        actual: .completed,
        requested: .cancelled
      ),
      recordedAt: now
    )
    falseInvalidState.failureActualStateRawValue = TrackingSessionState.active.rawValue
    #expect(throws: SwiftDataTrackerStoreError.corruptStore) {
      try falseInvalidState.replayCancelEmpty(invalidStateCommand)
    }

    let unsupportedModeCommand = CancelEmptyTrackingCommand(
      id: cancelCommandID("000000001056"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 0,
      progressBasis: .emptyV1,
      occurredAt: now,
      source: .app
    )
    let falseUnsupportedMode = try StoredOperation.cancelEmptyFailure(
      command: unsupportedModeCommand,
      error: .unsupportedTrackingMode(sessionID: sessionID, actual: .simpleCounter),
      recordedAt: now
    )
    falseUnsupportedMode.failureActualStateRawValue = TrackingMode.justEnjoying.rawValue
    #expect(throws: SwiftDataTrackerStoreError.corruptStore) {
      try falseUnsupportedMode.replayCancelEmpty(unsupportedModeCommand)
    }

    let nonemptyCommand = CancelEmptyTrackingCommand(
      id: cancelCommandID("000000001057"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 0,
      progressBasis: cancelNonemptyBasis(revision: 1, byte: 0x84),
      occurredAt: now,
      source: .app
    )
    let falseSessionNotEmpty = try StoredOperation.cancelEmptyFailure(
      command: nonemptyCommand,
      error: .sessionNotEmpty(sessionID),
      recordedAt: now
    )
    falseSessionNotEmpty.commandProgressRevision = ProgressProjectionBasis.emptyV1.revision
    falseSessionNotEmpty.commandProgressDigest = ProgressProjectionBasis.emptyV1.digest.rawValue
    let emptyCommand = CancelEmptyTrackingCommand(
      id: nonemptyCommand.id,
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 0,
      progressBasis: .emptyV1,
      occurredAt: now,
      source: .app
    )
    #expect(throws: SwiftDataTrackerStoreError.corruptStore) {
      try falseSessionNotEmpty.replayCancelEmpty(emptyCommand)
    }
  }

  @Test func changedPayloadAndCrossKindCommandReuseConflictWithoutExtraMutation() async throws {
    let location = try CancelEmptyStoreLocation()
    defer { location.remove() }
    let now = Date(timeIntervalSince1970: 1_784_306_000)
    let store = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: now)
    )
    let itemID = try await store.capture(
      CaptureItemCommand(
        id: cancelCommandID("000000001061"),
        title: "One Cancel Meaning",
        kind: .album
      )
    ).itemID
    let startCommand = StartTrackingCommand(
      id: cancelCommandID("000000001062"),
      itemID: itemID,
      itemTrackingLifecycleBaseRevision: 0,
      effectiveAt: now
    )
    let sessionID = try await store.startTracking(startCommand).sessionID
    let command = CancelEmptyTrackingCommand(
      id: cancelCommandID("000000001063"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 0,
      progressBasis: .emptyV1,
      occurredAt: now.addingTimeInterval(1),
      source: .app
    )
    let receipt = try await store.cancelEmptyTracking(command)

    await #expect(throws: TrackerCommandError.idempotencyConflict(command.id)) {
      try await store.cancelEmptyTracking(
        CancelEmptyTrackingCommand(
          id: command.id,
          sessionID: sessionID,
          sessionLifecycleBaseRevision: 0,
          progressBasis: .emptyV1,
          occurredAt: command.occurredAt.addingTimeInterval(1),
          source: .app
        )
      )
    }
    await #expect(throws: TrackerCommandError.idempotencyConflict(command.id)) {
      try await store.pauseTracking(
        PauseTrackingCommand(
          id: command.id,
          sessionID: sessionID,
          sessionLifecycleBaseRevision: 1,
          progressBasis: .emptyV1,
          occurredAt: now,
          source: .app
        )
      )
    }
    await #expect(throws: TrackerCommandError.idempotencyConflict(command.id)) {
      try await store.quickLog(
        QuickLogCommand(
          id: command.id,
          itemID: itemID,
          legacyOccurredAt: now,
          source: .app
        )
      )
    }
    await #expect(throws: TrackerCommandError.idempotencyConflict(startCommand.id)) {
      try await store.cancelEmptyTracking(
        CancelEmptyTrackingCommand(
          id: startCommand.id,
          sessionID: sessionID,
          sessionLifecycleBaseRevision: 1,
          progressBasis: .emptyV1,
          occurredAt: now,
          source: .app
        )
      )
    }
    #expect(try await store.cancelEmptyTracking(command) == receipt)
    #expect(
      try await store.persistenceRowCounts()
        == TrackerStoreRowCounts(
          libraryItems: 1,
          sessions: 1,
          logEvents: 0,
          operations: 3,
          lifecycleEvents: 2
        )
    )
  }

  @Test func concurrencyAndStateValidationPrecedeCancelEligibilityFailures() async throws {
    let location = try CancelEmptyStoreLocation()
    defer { location.remove() }
    let now = Date(timeIntervalSince1970: 1_784_307_000)
    let sessionID: TrackingSessionID
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: now)
      )
      let itemID = try await store.capture(
        CaptureItemCommand(
          id: cancelCommandID("000000001071"),
          title: "Eligibility Ordering",
          kind: .podcast
        )
      ).itemID
      sessionID = try await store.startTracking(
        StartTrackingCommand(
          id: cancelCommandID("000000001072"),
          itemID: itemID,
          itemTrackingLifecycleBaseRevision: 0,
          effectiveAt: now
        )
      ).sessionID
    }

    let actualBasis = cancelNonemptyBasis(revision: 4, byte: 0x91)
    let conflictingBasis = cancelNonemptyBasis(revision: 4, byte: 0x92)
    try location.updateSession(id: sessionID) { session in
      session.stateRawValue = TrackingSessionState.cancelled.rawValue
      session.modeRawValue = TrackingMode.simpleCounter.rawValue
      session.progressProjectionRevision = actualBasis.revision
      session.progressProjectionDigest = actualBasis.digest.rawValue
    }

    let staleLifecycle = CancelEmptyTrackingCommand(
      id: cancelCommandID("000000001073"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 8,
      progressBasis: conflictingBasis,
      occurredAt: now,
      source: .app
    )
    let staleProgress = CancelEmptyTrackingCommand(
      id: cancelCommandID("000000001074"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 0,
      progressBasis: ProgressProjectionBasis(
        revision: 8,
        digest: conflictingBasis.digest
      ),
      occurredAt: now,
      source: .app
    )
    let digestConflict = CancelEmptyTrackingCommand(
      id: cancelCommandID("000000001075"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 0,
      progressBasis: conflictingBasis,
      occurredAt: now,
      source: .app
    )
    let invalidState = CancelEmptyTrackingCommand(
      id: cancelCommandID("000000001076"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 0,
      progressBasis: actualBasis,
      occurredAt: now,
      source: .app
    )

    do {
      let actor = TrackerStoreModelActor(
        modelContainer: try location.currentModelContainer()
      )
      await #expect(
        throws: TrackerCommandError.staleSessionLifecycleRevision(
          sessionID: sessionID,
          expected: 8,
          actual: 0
        )
      ) {
        try await actor.cancelEmptyTracking(
          staleLifecycle,
          committedAt: now,
          faultInjector: { _, _ in }
        )
      }
      await #expect(
        throws: TrackerCommandError.staleProgressProjectionRevision(
          sessionID: sessionID,
          expected: 8,
          actual: 4
        )
      ) {
        try await actor.cancelEmptyTracking(
          staleProgress,
          committedAt: now,
          faultInjector: { _, _ in }
        )
      }
      await #expect(
        throws: TrackerCommandError.progressProjectionConflict(
          sessionID: sessionID,
          expected: conflictingBasis.digest,
          actual: actualBasis.digest
        )
      ) {
        try await actor.cancelEmptyTracking(
          digestConflict,
          committedAt: now,
          faultInjector: { _, _ in }
        )
      }
      await #expect(
        throws: TrackerCommandError.invalidSessionTransition(
          sessionID: sessionID,
          actual: .cancelled,
          requested: .cancelled
        )
      ) {
        try await actor.cancelEmptyTracking(
          invalidState,
          committedAt: now,
          faultInjector: { _, _ in }
        )
      }
    }

    try location.updateSession(id: sessionID) { session in
      session.stateRawValue = TrackingSessionState.active.rawValue
    }
    let unsupportedMode = CancelEmptyTrackingCommand(
      id: cancelCommandID("000000001077"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 0,
      progressBasis: actualBasis,
      occurredAt: now,
      source: .app
    )
    do {
      let actor = TrackerStoreModelActor(
        modelContainer: try location.currentModelContainer()
      )
      await #expect(
        throws: TrackerCommandError.unsupportedTrackingMode(
          sessionID: sessionID,
          actual: .simpleCounter
        )
      ) {
        try await actor.cancelEmptyTracking(
          unsupportedMode,
          committedAt: now,
          faultInjector: { _, _ in }
        )
      }
    }

    try location.updateSession(id: sessionID) { session in
      session.modeRawValue = TrackingMode.justEnjoying.rawValue
    }
    let sessionNotEmpty = CancelEmptyTrackingCommand(
      id: cancelCommandID("000000001078"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 0,
      progressBasis: actualBasis,
      occurredAt: now,
      source: .app
    )
    do {
      let actor = TrackerStoreModelActor(
        modelContainer: try location.currentModelContainer()
      )
      await #expect(throws: TrackerCommandError.sessionNotEmpty(sessionID)) {
        try await actor.cancelEmptyTracking(
          sessionNotEmpty,
          committedAt: now,
          faultInjector: { _, _ in }
        )
      }
    }

    let replayActor = TrackerStoreModelActor(
      modelContainer: try location.currentModelContainer()
    )
    await #expect(
      throws: TrackerCommandError.staleSessionLifecycleRevision(
        sessionID: sessionID,
        expected: 8,
        actual: 0
      )
    ) {
      try await replayActor.cancelEmptyTracking(
        staleLifecycle,
        committedAt: now.addingTimeInterval(99),
        faultInjector: { _, _ in }
      )
    }
    await #expect(
      throws: TrackerCommandError.unsupportedTrackingMode(
        sessionID: sessionID,
        actual: .simpleCounter
      )
    ) {
      try await replayActor.cancelEmptyTracking(
        unsupportedMode,
        committedAt: now.addingTimeInterval(99),
        faultInjector: { _, _ in }
      )
    }
    await #expect(throws: TrackerCommandError.sessionNotEmpty(sessionID)) {
      try await replayActor.cancelEmptyTracking(
        sessionNotEmpty,
        committedAt: now.addingTimeInterval(99),
        faultInjector: { _, _ in }
      )
    }

    let context = try location.currentModelContext()
    let failureIDs = Set([
      staleLifecycle.id.rawValue,
      staleProgress.id.rawValue,
      digestConflict.id.rawValue,
      invalidState.id.rawValue,
      unsupportedMode.id.rawValue,
      sessionNotEmpty.id.rawValue,
    ])
    let failureOperations = try context.fetch(FetchDescriptor<StoredOperation>())
      .filter { failureIDs.contains($0.id) }
    #expect(failureOperations.count == failureIDs.count)
    #expect(
      failureOperations.allSatisfy {
        $0.outcomeKindRawValue == StoredOutcomeKind.failure.rawValue
      }
    )
    let eventIDs = Set(
      try context.fetch(FetchDescriptor<StoredSessionLifecycleEvent>()).map { $0.id }
    )
    #expect(failureIDs.isDisjoint(with: eventIDs))
  }

  @Test func cancellationRollsBackInsideTransactionAndReplaysAfterLostResponse() async throws {
    let location = try CancelEmptyStoreLocation()
    defer { location.remove() }
    let now = Date(timeIntervalSince1970: 1_784_308_000)
    let sessionID: TrackingSessionID
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: now)
      )
      let itemID = try await store.capture(
        CaptureItemCommand(
          id: cancelCommandID("000000001081"),
          title: "Atomic Cancellation",
          kind: .movie
        )
      ).itemID
      sessionID = try await store.startTracking(
        StartTrackingCommand(
          id: cancelCommandID("000000001082"),
          itemID: itemID,
          itemTrackingLifecycleBaseRevision: 0,
          effectiveAt: now
        )
      ).sessionID
    }

    let rolledBack = CancelEmptyTrackingCommand(
      id: cancelCommandID("000000001083"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 0,
      progressBasis: .emptyV1,
      occurredAt: now.addingTimeInterval(1),
      source: .app
    )
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.faultingConfiguration(
          now: now.addingTimeInterval(2),
          point: .insideTransaction,
          commandID: rolledBack.id
        )
      )
      await #expect(throws: SwiftDataTrackerStoreError.writeFailed) {
        try await store.cancelEmptyTracking(rolledBack)
      }
    }
    do {
      let reopened = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: now.addingTimeInterval(3))
      )
      #expect(try await reopened.trackingSessionDetail(id: sessionID)?.state == .active)
      #expect(
        try await reopened.persistenceRowCounts()
          == TrackerStoreRowCounts(
            libraryItems: 1,
            sessions: 1,
            logEvents: 0,
            operations: 2,
            lifecycleEvents: 1
          )
      )
    }

    let lostResponse = CancelEmptyTrackingCommand(
      id: cancelCommandID("000000001084"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 0,
      progressBasis: .emptyV1,
      occurredAt: now.addingTimeInterval(4),
      source: .app
    )
    let committedAt = now.addingTimeInterval(5)
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.faultingConfiguration(
          now: committedAt,
          point: .afterTransaction,
          commandID: lostResponse.id
        )
      )
      await #expect(throws: SwiftDataTrackerStoreError.writeFailed) {
        try await store.cancelEmptyTracking(lostResponse)
      }
    }
    let reopened = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: now.addingTimeInterval(6))
    )
    let receipt = try await reopened.cancelEmptyTracking(lostResponse)
    #expect(receipt.committedAt == committedAt)
    #expect(receipt.session.state == .cancelled)
    #expect(receipt.session.lifecycleRevision == 1)
    let context = try location.currentModelContext()
    let operationIDs = Set(
      try context.fetch(FetchDescriptor<StoredOperation>()).map { $0.id }
    )
    let eventIDs = Set(
      try context.fetch(FetchDescriptor<StoredSessionLifecycleEvent>()).map { $0.id }
    )
    #expect(operationIDs.contains(rolledBack.id.rawValue) == false)
    #expect(eventIDs.contains(rolledBack.id.rawValue) == false)
    #expect(operationIDs.contains(lostResponse.id.rawValue))
    #expect(eventIDs.contains(lostResponse.id.rawValue))
  }

  @Test func lifecycleEventIDCollisionFailsClosedAndRollsBackCancellation() async throws {
    let location = try CancelEmptyStoreLocation()
    defer { location.remove() }
    let now = Date(timeIntervalSince1970: 1_784_309_000)
    let itemID: LibraryItemID
    let sessionID: TrackingSessionID
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: now)
      )
      itemID = try await store.capture(
        CaptureItemCommand(
          id: cancelCommandID("000000001091"),
          title: "Colliding Evidence",
          kind: .book
        )
      ).itemID
      sessionID = try await store.startTracking(
        StartTrackingCommand(
          id: cancelCommandID("000000001092"),
          itemID: itemID,
          itemTrackingLifecycleBaseRevision: 0,
          effectiveAt: now
        )
      ).sessionID
    }
    let command = CancelEmptyTrackingCommand(
      id: cancelCommandID("000000001093"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 0,
      progressBasis: .emptyV1,
      occurredAt: now.addingTimeInterval(1),
      source: .app
    )
    do {
      let context = try location.currentModelContext()
      context.insert(
        StoredSessionLifecycleEvent(
          id: command.id.rawValue,
          sessionID: sessionID.rawValue,
          itemID: itemID.rawValue,
          kindRawValue: StoredSessionLifecycleKind.cancel.rawValue,
          fromStateRawValue: TrackingSessionState.active.rawValue,
          toStateRawValue: TrackingSessionState.cancelled.rawValue,
          baseLifecycleRevision: 0,
          resultingLifecycleRevision: 1,
          progressProjectionRevision: ProgressProjectionBasis.emptyV1.revision,
          progressProjectionDigest: ProgressProjectionBasis.emptyV1.digest.rawValue,
          occurredAt: command.occurredAt,
          recordedAt: now,
          sourceRawValue: TrackerCommandSource.app.rawValue
        )
      )
      try context.save()
    }

    let actor = TrackerStoreModelActor(
      modelContainer: try location.currentModelContainer()
    )
    await #expect(throws: SwiftDataTrackerStoreError.corruptStore) {
      try await actor.cancelEmptyTracking(
        command,
        committedAt: now,
        faultInjector: { _, _ in }
      )
    }

    let context = try location.currentModelContext()
    let session = try #require(
      try context.fetch(FetchDescriptor<StoredTrackingSession>()).first {
        $0.id == sessionID.rawValue
      }
    )
    #expect(session.stateRawValue == TrackingSessionState.active.rawValue)
    #expect(session.lifecycleRevision == 0)
    #expect(
      try context.fetch(FetchDescriptor<StoredOperation>()).contains {
        $0.id == command.id.rawValue
      } == false
    )
    #expect(
      try context.fetch(FetchDescriptor<StoredSessionLifecycleEvent>()).contains {
        $0.id == command.id.rawValue
      }
    )
  }

  @Test func duplicateCurrentSessionFailsClosedBeforeCancellationMutation() async throws {
    let location = try CancelEmptyStoreLocation()
    defer { location.remove() }
    let now = Date(timeIntervalSince1970: 1_784_310_000)
    let itemID: LibraryItemID
    let sessionID: TrackingSessionID
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: now)
      )
      itemID = try await store.capture(
        CaptureItemCommand(
          id: cancelCommandID("000000001101"),
          title: "One Current Session",
          kind: .television
        )
      ).itemID
      sessionID = try await store.startTracking(
        StartTrackingCommand(
          id: cancelCommandID("000000001102"),
          itemID: itemID,
          itemTrackingLifecycleBaseRevision: 0,
          effectiveAt: now
        )
      ).sessionID
    }
    do {
      let context = try location.currentModelContext()
      context.insert(
        StoredTrackingSession(
          id: cancelCommandID("000000001103").rawValue,
          itemID: itemID.rawValue,
          modeRawValue: TrackingMode.justEnjoying.rawValue,
          stateRawValue: TrackingSessionState.paused.rawValue,
          startDate: now,
          lifecycleRevision: 0,
          progressProjectionRevision: ProgressProjectionBasis.emptyV1.revision,
          progressProjectionDigest: ProgressProjectionBasis.emptyV1.digest.rawValue,
          createdAt: now
        )
      )
      try context.save()
    }
    let command = CancelEmptyTrackingCommand(
      id: cancelCommandID("000000001104"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 0,
      progressBasis: .emptyV1,
      occurredAt: now,
      source: .app
    )
    let actor = TrackerStoreModelActor(
      modelContainer: try location.currentModelContainer()
    )
    await #expect(throws: SwiftDataTrackerStoreError.corruptStore) {
      try await actor.cancelEmptyTracking(
        command,
        committedAt: now,
        faultInjector: { _, _ in }
      )
    }

    let context = try location.currentModelContext()
    let target = try #require(
      try context.fetch(FetchDescriptor<StoredTrackingSession>()).first {
        $0.id == sessionID.rawValue
      }
    )
    #expect(target.stateRawValue == TrackingSessionState.active.rawValue)
    #expect(target.lifecycleRevision == 0)
    #expect(
      try context.fetch(FetchDescriptor<StoredOperation>()).contains {
        $0.id == command.id.rawValue
      } == false
    )
    #expect(
      try context.fetch(FetchDescriptor<StoredSessionLifecycleEvent>()).contains {
        $0.id == command.id.rawValue
      } == false
    )
  }

  @Test(arguments: CancelIntegrityCorruption.allCases)
  func tamperedCancellationFailsClosedWithoutReset(
    corruption: CancelIntegrityCorruption
  ) async throws {
    let location = try CancelEmptyStoreLocation()
    defer { location.remove() }
    let now = Date(timeIntervalSince1970: 1_784_311_000)
    let commandID = cancelCommandID("000000001113")
    let sessionID: TrackingSessionID
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: now)
      )
      let itemID = try await store.capture(
        CaptureItemCommand(
          id: cancelCommandID("000000001111"),
          title: "Immutable Cancel Evidence",
          kind: .album
        )
      ).itemID
      sessionID = try await store.startTracking(
        StartTrackingCommand(
          id: cancelCommandID("000000001112"),
          itemID: itemID,
          itemTrackingLifecycleBaseRevision: 0,
          effectiveAt: now
        )
      ).sessionID
      _ = try await store.cancelEmptyTracking(
        CancelEmptyTrackingCommand(
          id: commandID,
          sessionID: sessionID,
          sessionLifecycleBaseRevision: 0,
          progressBasis: .emptyV1,
          occurredAt: now.addingTimeInterval(1),
          source: .app
        )
      )
    }

    do {
      let context = try location.currentModelContext()
      switch corruption {
      case .receiptSnapshot:
        let operation = try #require(
          try context.fetch(FetchDescriptor<StoredOperation>()).first {
            $0.id == commandID.rawValue
          }
        )
        operation.receiptItemTitle = "Rewritten Cancellation"
      case .lifecycleSource:
        let event = try #require(
          try context.fetch(FetchDescriptor<StoredSessionLifecycleEvent>()).first {
            $0.id == commandID.rawValue
          }
        )
        event.fromStateRawValue = TrackingSessionState.paused.rawValue
      case .canonicalState:
        let session = try #require(
          try context.fetch(FetchDescriptor<StoredTrackingSession>()).first {
            $0.id == sessionID.rawValue
          }
        )
        session.stateRawValue = TrackingSessionState.active.rawValue
      }
      try context.save()
    }

    await #expect(throws: SwiftDataTrackerStoreError.corruptStore) {
      _ = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: now.addingTimeInterval(2))
      )
    }

    let context = try location.currentModelContext()
    switch corruption {
    case .receiptSnapshot:
      #expect(
        try context.fetch(FetchDescriptor<StoredOperation>()).first {
          $0.id == commandID.rawValue
        }?.receiptItemTitle == "Rewritten Cancellation"
      )
    case .lifecycleSource:
      #expect(
        try context.fetch(FetchDescriptor<StoredSessionLifecycleEvent>()).first {
          $0.id == commandID.rawValue
        }?.fromStateRawValue == TrackingSessionState.paused.rawValue
      )
    case .canonicalState:
      #expect(
        try context.fetch(FetchDescriptor<StoredTrackingSession>()).first {
          $0.id == sessionID.rawValue
        }?.stateRawValue == TrackingSessionState.active.rawValue
      )
    }
  }

  @Test func cancellationIsTerminalInTheLifecycleLedger() async throws {
    let location = try CancelEmptyStoreLocation()
    defer { location.remove() }
    let now = Date(timeIntervalSince1970: 1_784_312_000)
    let cancelReceipt: CancelEmptyTrackingReceipt
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: now)
      )
      let itemID = try await store.capture(
        CaptureItemCommand(
          id: cancelCommandID("000000001121"),
          title: "Terminal Cancellation",
          kind: .movie
        )
      ).itemID
      let sessionID = try await store.startTracking(
        StartTrackingCommand(
          id: cancelCommandID("000000001122"),
          itemID: itemID,
          itemTrackingLifecycleBaseRevision: 0,
          effectiveAt: now
        )
      ).sessionID
      let command = CancelEmptyTrackingCommand(
        id: cancelCommandID("000000001123"),
        sessionID: sessionID,
        sessionLifecycleBaseRevision: 0,
        progressBasis: .emptyV1,
        occurredAt: now.addingTimeInterval(1),
        source: .app
      )
      cancelReceipt = try await store.cancelEmptyTracking(command)
    }

    let forgedPause = PauseTrackingCommand(
      id: cancelCommandID("000000001124"),
      sessionID: cancelReceipt.session.sessionID,
      sessionLifecycleBaseRevision: 1,
      progressBasis: .emptyV1,
      occurredAt: now.addingTimeInterval(2),
      source: .app
    )
    do {
      let context = try location.currentModelContext()
      let forgedSummary = cancelReceipt.session.transitioning(
        to: .paused,
        lifecycleRevision: 2
      )
      context.insert(
        StoredOperation.pauseSuccess(
          command: forgedPause,
          receipt: PauseTrackingReceipt(
            command: forgedPause,
            session: forgedSummary,
            committedAt: now.addingTimeInterval(2)
          )
        )
      )
      context.insert(
        StoredSessionLifecycleEvent(
          id: forgedPause.id.rawValue,
          sessionID: forgedPause.sessionID.rawValue,
          itemID: forgedSummary.itemID.rawValue,
          kindRawValue: StoredSessionLifecycleKind.pause.rawValue,
          fromStateRawValue: TrackingSessionState.active.rawValue,
          toStateRawValue: TrackingSessionState.paused.rawValue,
          baseLifecycleRevision: 1,
          resultingLifecycleRevision: 2,
          progressProjectionRevision: ProgressProjectionBasis.emptyV1.revision,
          progressProjectionDigest: ProgressProjectionBasis.emptyV1.digest.rawValue,
          occurredAt: forgedPause.occurredAt,
          recordedAt: now.addingTimeInterval(2),
          sourceRawValue: TrackerCommandSource.app.rawValue
        )
      )
      try context.save()
    }

    await #expect(throws: SwiftDataTrackerStoreError.corruptStore) {
      _ = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: now.addingTimeInterval(3))
      )
    }
    let context = try location.currentModelContext()
    #expect(
      try context.fetch(FetchDescriptor<StoredOperation>()).contains {
        $0.id == forgedPause.id.rawValue
      }
    )
    #expect(
      try context.fetch(FetchDescriptor<StoredSessionLifecycleEvent>()).contains {
        $0.id == forgedPause.id.rawValue
      }
    )
  }
}

private final class CancelEmptyStoreLocation {
  let directory: URL
  let storeURL: URL

  init() throws {
    directory = URL(filePath: "/private/tmp", directoryHint: .isDirectory)
      .appending(
        path: "DownTimedCancelEmptyStoreTests-\(UUID().uuidString)",
        directoryHint: .isDirectory
      )
    storeURL = directory.appending(path: "DownTimed.store")
    try FileManager.default.createDirectory(
      at: directory,
      withIntermediateDirectories: true
    )
  }

  func configuration(now: Date) -> SwiftDataTrackerStoreConfiguration {
    SwiftDataTrackerStoreConfiguration(
      storage: .file(storeURL),
      timeZone: TimeZone(secondsFromGMT: 0)!,
      now: { now }
    )
  }

  func faultingConfiguration(
    now: Date,
    point: TrackerStoreFaultPoint,
    commandID: CommandID
  ) -> SwiftDataTrackerStoreConfiguration {
    SwiftDataTrackerStoreConfiguration(
      storage: .file(storeURL),
      timeZone: TimeZone(secondsFromGMT: 0)!,
      now: { now },
      faultInjector: { observedPoint, observedCommandID in
        guard observedPoint == point,
          observedCommandID == commandID.rawValue
        else {
          return
        }
        throw CancelEmptyInjectedStoreFault()
      }
    )
  }

  func currentModelContainer() throws -> ModelContainer {
    let schema = Schema(versionedSchema: TrackerSchemaV3.self)
    let configuration = ModelConfiguration(
      "DownTimedLocal",
      schema: schema,
      url: storeURL,
      allowsSave: true,
      cloudKitDatabase: .none
    )
    return try ModelContainer(
      for: schema,
      migrationPlan: TrackerMigrationPlan.self,
      configurations: [configuration]
    )
  }

  func currentModelContext() throws -> ModelContext {
    let context = ModelContext(try currentModelContainer())
    context.autosaveEnabled = false
    return context
  }

  func updateSession(
    id: TrackingSessionID,
    update: (StoredTrackingSession) -> Void
  ) throws {
    let context = try currentModelContext()
    let session = try #require(
      try context.fetch(FetchDescriptor<StoredTrackingSession>()).first {
        $0.id == id.rawValue
      }
    )
    update(session)
    try context.save()
  }

  func remove() {
    try? FileManager.default.removeItem(at: directory)
  }
}

private func cancelCommandID(_ suffix: String) -> CommandID {
  CommandID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-\(suffix)")!)
}

private func cancelNonemptyBasis(revision: Int, byte: UInt8) -> ProgressProjectionBasis {
  ProgressProjectionBasis(
    revision: revision,
    digest: ProgressProjectionDigest(rawValue: Data(repeating: byte, count: 32))!
  )
}

private struct CancelEmptyInjectedStoreFault: Error {}

enum CancelIntegrityCorruption: CaseIterable, Sendable {
  case receiptSnapshot
  case lifecycleSource
  case canonicalState
}
