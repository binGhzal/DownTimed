import DownTimedApplication
import DownTimedDomain
import Foundation
import SwiftData
import Testing

@testable import DownTimedStore

@Suite(.serialized)
struct PauseResumePersistenceTests {
  @Test func v1MigrationBackfillsOneTruthfulStartEventAndEmptyProgressBasis() async throws {
    let location = try PauseResumeStoreLocation()
    defer { location.remove() }
    let capturedAt = Date(timeIntervalSince1970: 1_784_199_000)
    let startedAt = capturedAt.addingTimeInterval(12)
    let startCommittedAt = capturedAt.addingTimeInterval(20)
    let captureID = pauseResumeCommandID("000000000EF1")
    let startID = pauseResumeCommandID("000000000EF2")
    try location.writeLegacyV1StartGraph(
      captureID: captureID,
      startID: startID,
      capturedAt: capturedAt,
      startedAt: startedAt,
      startCommittedAt: startCommittedAt
    )

    let store = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: startCommittedAt.addingTimeInterval(1))
    )
    let session = try #require(
      try await store.trackingSessionDetail(
        id: TrackingSessionID(rawValue: startID.rawValue)
      )
    )
    #expect(session.lifecycleRevision == 0)
    #expect(session.state == .active)
    #expect(session.progressBasis == .emptyV1)
    #expect(
      try await store.persistenceRowCounts()
        == TrackerStoreRowCounts(
          libraryItems: 1,
          sessions: 1,
          logEvents: 0,
          operations: 2,
          lifecycleEvents: 1
        )
    )

    var context = try location.currentModelContext()
    var events = try context.fetch(FetchDescriptor<StoredSessionLifecycleEvent>())
    #expect(events.count == 1)
    var event = try #require(events.first)
    #expect(event.id == startID.rawValue)
    #expect(event.sessionID == startID.rawValue)
    #expect(event.itemID == captureID.rawValue)
    #expect(event.kindRawValue == StoredSessionLifecycleKind.start.rawValue)
    #expect(event.fromStateRawValue == nil)
    #expect(event.toStateRawValue == TrackingSessionState.active.rawValue)
    #expect(event.baseLifecycleRevision == nil)
    #expect(event.resultingLifecycleRevision == 0)
    #expect(event.progressProjectionRevision == ProgressProjectionBasis.emptyV1.revision)
    #expect(event.progressProjectionDigest == ProgressProjectionBasis.emptyV1.digest.rawValue)
    #expect(event.occurredAt == startedAt)
    #expect(event.recordedAt == startCommittedAt)
    #expect(event.sourceRawValue == TrackerCommandSource.app.rawValue)

    _ = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: startCommittedAt.addingTimeInterval(2))
    )
    context = try location.currentModelContext()
    events = try context.fetch(FetchDescriptor<StoredSessionLifecycleEvent>())
    #expect(events.count == 1)
    event = try #require(events.first)
    #expect(event.id == startID.rawValue)
  }

  @Test(
    arguments: [
      LegacyV1StartCorruption.missingStartOperation,
      .unrelatedOperationKind,
      .mismatchedStartFacts,
      .unledgeredSessionAdvance,
      .unledgeredItemAdvance,
    ]
  )
  func v1MigrationRejectsSessionsWithoutAValidSuccessfulStartPair(
    corruption: LegacyV1StartCorruption
  ) async throws {
    let location = try PauseResumeStoreLocation()
    defer { location.remove() }
    let capturedAt = Date(timeIntervalSince1970: 1_784_199_100)
    let captureID = pauseResumeCommandID("000000000EE1")
    let startID = pauseResumeCommandID("000000000EE2")
    try location.writeLegacyV1StartGraph(
      captureID: captureID,
      startID: startID,
      capturedAt: capturedAt,
      startedAt: capturedAt.addingTimeInterval(1),
      startCommittedAt: capturedAt.addingTimeInterval(2)
    )
    try location.corruptLegacyV1StartOperation(
      id: startID,
      corruption: corruption
    )

    var unexpectedlyOpened = false
    do {
      _ = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: capturedAt.addingTimeInterval(3))
      )
      unexpectedlyOpened = true
    } catch {
      // The exact infrastructure wrapper is intentionally not part of the migration contract.
    }
    #expect(unexpectedlyOpened == false)
    let context = try location.legacyV2ModelContext()
    #expect(try context.fetch(FetchDescriptor<StoredSessionLifecycleEvent>()).isEmpty)
  }

  @Test func pausePersistsTransitionAndExactReceiptAcrossReopen() async throws {
    let location = try PauseResumeStoreLocation()
    defer { location.remove() }
    let capturedAt = Date(timeIntervalSince1970: 1_784_200_000)
    let startedAt = capturedAt.addingTimeInterval(10)
    let pausedAt = startedAt.addingTimeInterval(20)
    let committedAt = pausedAt.addingTimeInterval(1)
    let sessionID: TrackingSessionID

    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: capturedAt)
      )
      let capture = try await store.capture(
        CaptureItemCommand(
          id: pauseResumeCommandID("000000000F01"),
          title: "A Deliberate Pause",
          kind: .book
        )
      )
      sessionID = try await store.startTracking(
        StartTrackingCommand(
          id: pauseResumeCommandID("000000000F02"),
          itemID: capture.itemID,
          itemTrackingLifecycleBaseRevision: 0,
          effectiveAt: startedAt
        )
      ).sessionID
    }

    let command = PauseTrackingCommand(
      id: pauseResumeCommandID("000000000F03"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 0,
      progressBasis: .emptyV1,
      occurredAt: pausedAt,
      source: .app
    )
    let originalReceipt: PauseTrackingReceipt
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: committedAt)
      )
      originalReceipt = try await store.pauseTracking(command)

      #expect(originalReceipt.command == command)
      #expect(originalReceipt.committedAt == committedAt)
      #expect(originalReceipt.session.sessionID == sessionID)
      #expect(originalReceipt.session.state == .paused)
      #expect(originalReceipt.session.lifecycleRevision == 1)
      #expect(originalReceipt.session.progressBasis == .emptyV1)
      #expect(originalReceipt.session.startDate == startedAt)
      #expect(originalReceipt.session.media.trackingLifecycleRevision == 1)
      #expect(try await store.enjoying().inProgress.isEmpty)
      #expect(try await store.enjoying().paused == [originalReceipt.session])
    }

    let reopened = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: committedAt.addingTimeInterval(600))
    )
    #expect(try await reopened.pauseTracking(command) == originalReceipt)
    #expect(try await reopened.trackingSessionDetail(id: sessionID) == originalReceipt.session)

    let context = try location.currentModelContext()
    let events = try context.fetch(
      FetchDescriptor<StoredSessionLifecycleEvent>(
        sortBy: [SortDescriptor(\StoredSessionLifecycleEvent.resultingLifecycleRevision)]
      )
    )
    #expect(events.count == 2)
    let startEvent = try #require(events.first)
    #expect(startEvent.id == sessionID.rawValue)
    #expect(startEvent.sessionID == sessionID.rawValue)
    #expect(startEvent.kindRawValue == StoredSessionLifecycleKind.start.rawValue)
    #expect(startEvent.fromStateRawValue == nil)
    #expect(startEvent.toStateRawValue == TrackingSessionState.active.rawValue)
    #expect(startEvent.baseLifecycleRevision == nil)
    #expect(startEvent.resultingLifecycleRevision == 0)
    #expect(startEvent.progressProjectionRevision == ProgressProjectionBasis.emptyV1.revision)
    #expect(startEvent.progressProjectionDigest == ProgressProjectionBasis.emptyV1.digest.rawValue)
    #expect(startEvent.occurredAt == startedAt)
    #expect(startEvent.recordedAt == capturedAt)
    #expect(startEvent.sourceRawValue == TrackerCommandSource.app.rawValue)

    let pauseEvent = try #require(events.last)
    #expect(pauseEvent.id == command.id.rawValue)
    #expect(pauseEvent.sessionID == sessionID.rawValue)
    #expect(pauseEvent.kindRawValue == StoredSessionLifecycleKind.pause.rawValue)
    #expect(pauseEvent.fromStateRawValue == TrackingSessionState.active.rawValue)
    #expect(pauseEvent.toStateRawValue == TrackingSessionState.paused.rawValue)
    #expect(pauseEvent.baseLifecycleRevision == 0)
    #expect(pauseEvent.resultingLifecycleRevision == 1)
    #expect(pauseEvent.progressProjectionRevision == command.progressBasis.revision)
    #expect(pauseEvent.progressProjectionDigest == command.progressBasis.digest.rawValue)
    #expect(pauseEvent.occurredAt == pausedAt)
    #expect(pauseEvent.recordedAt == committedAt)
    #expect(pauseEvent.sourceRawValue == command.source.rawValue)
  }

  @Test func resumePersistsTransitionAndSeparateOperationKindAcrossReopen() async throws {
    let location = try PauseResumeStoreLocation()
    defer { location.remove() }
    let capturedAt = Date(timeIntervalSince1970: 1_784_201_000)
    let sessionID: TrackingSessionID
    let pauseCommand: PauseTrackingCommand

    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: capturedAt)
      )
      let capture = try await store.capture(
        CaptureItemCommand(
          id: pauseResumeCommandID("000000000F11"),
          title: "Return to the Current",
          kind: .movie
        )
      )
      sessionID = try await store.startTracking(
        StartTrackingCommand(
          id: pauseResumeCommandID("000000000F12"),
          itemID: capture.itemID,
          itemTrackingLifecycleBaseRevision: 0,
          effectiveAt: capturedAt.addingTimeInterval(1)
        )
      ).sessionID
      pauseCommand = PauseTrackingCommand(
        id: pauseResumeCommandID("000000000F13"),
        sessionID: sessionID,
        sessionLifecycleBaseRevision: 0,
        progressBasis: .emptyV1,
        occurredAt: capturedAt.addingTimeInterval(2),
        source: .app
      )
      _ = try await store.pauseTracking(pauseCommand)
    }

    let resumedAt = capturedAt.addingTimeInterval(3)
    let committedAt = capturedAt.addingTimeInterval(4)
    let command = ResumeTrackingCommand(
      id: pauseResumeCommandID("000000000F14"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 1,
      progressBasis: .emptyV1,
      occurredAt: resumedAt,
      source: .app
    )
    let originalReceipt: ResumeTrackingReceipt
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: committedAt)
      )
      originalReceipt = try await store.resumeTracking(command)
      #expect(originalReceipt.command == command)
      #expect(originalReceipt.committedAt == committedAt)
      #expect(originalReceipt.session.sessionID == sessionID)
      #expect(originalReceipt.session.state == .active)
      #expect(originalReceipt.session.lifecycleRevision == 2)
      #expect(originalReceipt.session.progressBasis == .emptyV1)
      #expect(originalReceipt.session.media.trackingLifecycleRevision == 1)
      #expect(try await store.enjoying().inProgress == [originalReceipt.session])
      #expect(try await store.enjoying().paused.isEmpty)
    }

    let reopened = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: committedAt.addingTimeInterval(900))
    )
    #expect(try await reopened.resumeTracking(command) == originalReceipt)

    let context = try location.currentModelContext()
    let operations = try context.fetch(FetchDescriptor<StoredOperation>())
    #expect(
      operations.first { $0.id == pauseCommand.id.rawValue }?.commandKindRawValue
        == StoredCommandKind.pauseTracking.rawValue
    )
    #expect(
      operations.first { $0.id == command.id.rawValue }?.commandKindRawValue
        == StoredCommandKind.resumeTracking.rawValue
    )
    let events = try context.fetch(FetchDescriptor<StoredSessionLifecycleEvent>())
    #expect(events.count == 3)
    let resumeEvent = try #require(events.first { $0.id == command.id.rawValue })
    #expect(resumeEvent.kindRawValue == StoredSessionLifecycleKind.resume.rawValue)
    #expect(resumeEvent.fromStateRawValue == TrackingSessionState.paused.rawValue)
    #expect(resumeEvent.toStateRawValue == TrackingSessionState.active.rawValue)
    #expect(resumeEvent.baseLifecycleRevision == 1)
    #expect(resumeEvent.resultingLifecycleRevision == 2)
    #expect(resumeEvent.occurredAt == resumedAt)
    #expect(resumeEvent.recordedAt == committedAt)
  }

  @Test func transitionValidationIsOrderedAndFailuresReplayOriginalFacts() async throws {
    let location = try PauseResumeStoreLocation()
    defer { location.remove() }
    let now = Date(timeIntervalSince1970: 1_784_202_000)
    let store = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: now)
    )
    let itemID = try await store.capture(
      CaptureItemCommand(
        id: pauseResumeCommandID("000000000F21"),
        title: "Validation Before Mutation",
        kind: .television
      )
    ).itemID
    let sessionID = try await store.startTracking(
      StartTrackingCommand(
        id: pauseResumeCommandID("000000000F22"),
        itemID: itemID,
        itemTrackingLifecycleBaseRevision: 0,
        effectiveAt: now
      )
    ).sessionID
    let otherDigest = ProgressProjectionDigest(
      rawValue: Data(repeating: 0xA7, count: 32)
    )!

    let missingSessionID = TrackingSessionID(
      rawValue: pauseResumeCommandID("000000000F23").rawValue
    )
    let missingCommand = PauseTrackingCommand(
      id: pauseResumeCommandID("000000000F24"),
      sessionID: missingSessionID,
      sessionLifecycleBaseRevision: 99,
      progressBasis: ProgressProjectionBasis(revision: 99, digest: otherDigest),
      occurredAt: now,
      source: .app
    )
    await #expect(throws: TrackerCommandError.sessionNotFound(missingSessionID)) {
      try await store.pauseTracking(missingCommand)
    }

    let staleLifecycleCommand = ResumeTrackingCommand(
      id: pauseResumeCommandID("000000000F25"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 7,
      progressBasis: ProgressProjectionBasis(revision: 8, digest: otherDigest),
      occurredAt: now,
      source: .app
    )
    await #expect(
      throws: TrackerCommandError.staleSessionLifecycleRevision(
        sessionID: sessionID,
        expected: 7,
        actual: 0
      )
    ) {
      try await store.resumeTracking(staleLifecycleCommand)
    }

    let staleProgressCommand = ResumeTrackingCommand(
      id: pauseResumeCommandID("000000000F26"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 0,
      progressBasis: ProgressProjectionBasis(revision: 8, digest: otherDigest),
      occurredAt: now,
      source: .app
    )
    await #expect(
      throws: TrackerCommandError.staleProgressProjectionRevision(
        sessionID: sessionID,
        expected: 8,
        actual: 0
      )
    ) {
      try await store.resumeTracking(staleProgressCommand)
    }

    let digestConflictCommand = ResumeTrackingCommand(
      id: pauseResumeCommandID("000000000F27"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 0,
      progressBasis: ProgressProjectionBasis(revision: 0, digest: otherDigest),
      occurredAt: now,
      source: .app
    )
    await #expect(
      throws: TrackerCommandError.progressProjectionConflict(
        sessionID: sessionID,
        expected: otherDigest,
        actual: .emptyV1
      )
    ) {
      try await store.resumeTracking(digestConflictCommand)
    }

    let invalidTransitionCommand = ResumeTrackingCommand(
      id: pauseResumeCommandID("000000000F28"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 0,
      progressBasis: .emptyV1,
      occurredAt: now,
      source: .app
    )
    await #expect(
      throws: TrackerCommandError.invalidSessionTransition(
        sessionID: sessionID,
        actual: .active,
        requested: .active
      )
    ) {
      try await store.resumeTracking(invalidTransitionCommand)
    }

    _ = try await store.pauseTracking(
      PauseTrackingCommand(
        id: pauseResumeCommandID("000000000F29"),
        sessionID: sessionID,
        sessionLifecycleBaseRevision: 0,
        progressBasis: .emptyV1,
        occurredAt: now.addingTimeInterval(1),
        source: .app
      )
    )

    let reopened = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: now.addingTimeInterval(900))
    )
    await #expect(throws: TrackerCommandError.sessionNotFound(missingSessionID)) {
      try await reopened.pauseTracking(missingCommand)
    }
    await #expect(
      throws: TrackerCommandError.staleSessionLifecycleRevision(
        sessionID: sessionID,
        expected: 7,
        actual: 0
      )
    ) {
      try await reopened.resumeTracking(staleLifecycleCommand)
    }
    await #expect(
      throws: TrackerCommandError.staleProgressProjectionRevision(
        sessionID: sessionID,
        expected: 8,
        actual: 0
      )
    ) {
      try await reopened.resumeTracking(staleProgressCommand)
    }
    await #expect(
      throws: TrackerCommandError.progressProjectionConflict(
        sessionID: sessionID,
        expected: otherDigest,
        actual: .emptyV1
      )
    ) {
      try await reopened.resumeTracking(digestConflictCommand)
    }
    await #expect(
      throws: TrackerCommandError.invalidSessionTransition(
        sessionID: sessionID,
        actual: .active,
        requested: .active
      )
    ) {
      try await reopened.resumeTracking(invalidTransitionCommand)
    }

    let context = try location.currentModelContext()
    let operations = try context.fetch(FetchDescriptor<StoredOperation>())
    let failureIDs = Set([
      missingCommand.id.rawValue,
      staleLifecycleCommand.id.rawValue,
      staleProgressCommand.id.rawValue,
      digestConflictCommand.id.rawValue,
      invalidTransitionCommand.id.rawValue,
    ])
    #expect(
      operations.filter { failureIDs.contains($0.id) }.allSatisfy {
        $0.outcomeKindRawValue == StoredOutcomeKind.failure.rawValue
      }
    )
    let eventIDs = Set(
      try context.fetch(FetchDescriptor<StoredSessionLifecycleEvent>()).map(\.id)
    )
    #expect(failureIDs.isDisjoint(with: eventIDs))
  }

  @Test func changedTransitionPayloadAndCrossKindCommandReuseConflict() async throws {
    let location = try PauseResumeStoreLocation()
    defer { location.remove() }
    let now = Date(timeIntervalSince1970: 1_784_203_000)
    let store = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: now)
    )
    let itemID = try await store.capture(
      CaptureItemCommand(
        id: pauseResumeCommandID("000000000F31"),
        title: "One Meaning Per Command",
        kind: .game
      )
    ).itemID
    let startCommand = StartTrackingCommand(
      id: pauseResumeCommandID("000000000F32"),
      itemID: itemID,
      itemTrackingLifecycleBaseRevision: 0,
      effectiveAt: now
    )
    let sessionID = try await store.startTracking(startCommand).sessionID
    let command = PauseTrackingCommand(
      id: pauseResumeCommandID("000000000F33"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 0,
      progressBasis: .emptyV1,
      occurredAt: now.addingTimeInterval(1),
      source: .app
    )
    let receipt = try await store.pauseTracking(command)

    await #expect(throws: TrackerCommandError.idempotencyConflict(command.id)) {
      try await store.pauseTracking(
        PauseTrackingCommand(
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
      try await store.resumeTracking(
        ResumeTrackingCommand(
          id: command.id,
          sessionID: sessionID,
          sessionLifecycleBaseRevision: 0,
          progressBasis: .emptyV1,
          occurredAt: command.occurredAt,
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
      try await store.pauseTracking(
        PauseTrackingCommand(
          id: startCommand.id,
          sessionID: sessionID,
          sessionLifecycleBaseRevision: 1,
          progressBasis: .emptyV1,
          occurredAt: now,
          source: .app
        )
      )
    }

    let reopened = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: now.addingTimeInterval(100))
    )
    #expect(try await reopened.pauseTracking(command) == receipt)
    #expect(try await reopened.trackingSessionDetail(id: sessionID)?.lifecycleRevision == 1)
  }

  @Test func transitionTransactionsRollbackBeforeCommitAndReplayAfterLostResponse() async throws {
    let location = try PauseResumeStoreLocation()
    defer { location.remove() }
    let now = Date(timeIntervalSince1970: 1_784_204_000)
    let sessionID: TrackingSessionID
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: now)
      )
      let itemID = try await store.capture(
        CaptureItemCommand(
          id: pauseResumeCommandID("000000000F41"),
          title: "Atomic Intermission",
          kind: .audiobook
        )
      ).itemID
      sessionID = try await store.startTracking(
        StartTrackingCommand(
          id: pauseResumeCommandID("000000000F42"),
          itemID: itemID,
          itemTrackingLifecycleBaseRevision: 0,
          effectiveAt: now
        )
      ).sessionID
    }

    let rolledBackCommand = PauseTrackingCommand(
      id: pauseResumeCommandID("000000000F43"),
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
          commandID: rolledBackCommand.id
        )
      )
      await #expect(throws: SwiftDataTrackerStoreError.writeFailed) {
        try await store.pauseTracking(rolledBackCommand)
      }
    }
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: now.addingTimeInterval(3))
      )
      #expect(try await store.trackingSessionDetail(id: sessionID)?.state == .active)
      #expect(try await store.trackingSessionDetail(id: sessionID)?.lifecycleRevision == 0)
    }

    let pauseCommand = PauseTrackingCommand(
      id: pauseResumeCommandID("000000000F44"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 0,
      progressBasis: .emptyV1,
      occurredAt: now.addingTimeInterval(3),
      source: .app
    )
    let pauseCommittedAt = now.addingTimeInterval(4)
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.faultingConfiguration(
          now: pauseCommittedAt,
          point: .afterTransaction,
          commandID: pauseCommand.id
        )
      )
      await #expect(throws: SwiftDataTrackerStoreError.writeFailed) {
        try await store.pauseTracking(pauseCommand)
      }
    }
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: now.addingTimeInterval(5))
      )
      let receipt = try await store.pauseTracking(pauseCommand)
      #expect(receipt.committedAt == pauseCommittedAt)
      #expect(receipt.session.state == .paused)
      #expect(receipt.session.lifecycleRevision == 1)
    }

    let resumeCommand = ResumeTrackingCommand(
      id: pauseResumeCommandID("000000000F45"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 1,
      progressBasis: .emptyV1,
      occurredAt: now.addingTimeInterval(5),
      source: .app
    )
    let resumeCommittedAt = now.addingTimeInterval(6)
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.faultingConfiguration(
          now: resumeCommittedAt,
          point: .afterTransaction,
          commandID: resumeCommand.id
        )
      )
      await #expect(throws: SwiftDataTrackerStoreError.writeFailed) {
        try await store.resumeTracking(resumeCommand)
      }
    }
    let reopened = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: now.addingTimeInterval(7))
    )
    let resumeReceipt = try await reopened.resumeTracking(resumeCommand)
    #expect(resumeReceipt.committedAt == resumeCommittedAt)
    #expect(resumeReceipt.session.state == .active)
    #expect(resumeReceipt.session.lifecycleRevision == 2)

    let context = try location.currentModelContext()
    let operationIDs = Set(try context.fetch(FetchDescriptor<StoredOperation>()).map(\.id))
    let eventIDs = Set(
      try context.fetch(FetchDescriptor<StoredSessionLifecycleEvent>()).map(\.id)
    )
    #expect(operationIDs.contains(rolledBackCommand.id.rawValue) == false)
    #expect(eventIDs.contains(rolledBackCommand.id.rawValue) == false)
    #expect(operationIDs.contains(pauseCommand.id.rawValue))
    #expect(eventIDs.contains(pauseCommand.id.rawValue))
    #expect(operationIDs.contains(resumeCommand.id.rawValue))
    #expect(eventIDs.contains(resumeCommand.id.rawValue))
  }

  @Test func sessionLifecycleRevisionIncrementAllowsMaximumAndRejectsOverflow() {
    #expect(TrackerStoreModelActor.nextSessionLifecycleRevision(after: -1) == nil)
    #expect(TrackerStoreModelActor.nextSessionLifecycleRevision(after: 41) == 42)
    #expect(
      TrackerStoreModelActor.nextSessionLifecycleRevision(after: Int.max - 1)
        == Int.max
    )
    #expect(TrackerStoreModelActor.nextSessionLifecycleRevision(after: Int.max) == nil)
  }

  @Test func tamperedPauseReceiptSnapshotFailsClosedWithoutReset() async throws {
    let location = try PauseResumeStoreLocation()
    defer { location.remove() }
    let capturedAt = Date(timeIntervalSince1970: 1_784_205_500)
    let pauseCommandID = pauseResumeCommandID("000000000F91")
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: capturedAt)
      )
      let capture = try await store.capture(
        CaptureItemCommand(
          id: pauseResumeCommandID("000000000F8F"),
          title: "Immutable Transition Receipt",
          kind: .book
        )
      )
      let session = try await store.startTracking(
        StartTrackingCommand(
          id: pauseResumeCommandID("000000000F90"),
          itemID: capture.itemID,
          itemTrackingLifecycleBaseRevision: 0,
          effectiveAt: capturedAt
        )
      )
      _ = try await store.pauseTracking(
        PauseTrackingCommand(
          id: pauseCommandID,
          sessionID: session.sessionID,
          sessionLifecycleBaseRevision: 0,
          progressBasis: .emptyV1,
          occurredAt: capturedAt.addingTimeInterval(1),
          source: .app
        )
      )
    }

    do {
      let context = try location.currentModelContext()
      let operations = try context.fetch(FetchDescriptor<StoredOperation>())
      let operation = try #require(
        operations.first { $0.id == pauseCommandID.rawValue }
      )
      operation.receiptItemTitle = "Rewritten Receipt"
      try context.save()
    }

    await #expect(throws: SwiftDataTrackerStoreError.corruptStore) {
      _ = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: capturedAt.addingTimeInterval(2))
      )
    }

    let context = try location.currentModelContext()
    let operations = try context.fetch(FetchDescriptor<StoredOperation>())
    let operation = try #require(
      operations.first { $0.id == pauseCommandID.rawValue }
    )
    #expect(operation.receiptItemTitle == "Rewritten Receipt")
  }

  @Test(
    arguments: [
      TransitionReceiptCanonicalCorruption.sessionStartDate,
      .loweredItemTrackingRevision,
    ]
  )
  func transitionReceiptMustMatchCanonicalStartFacts(
    corruption: TransitionReceiptCanonicalCorruption
  ) async throws {
    let location = try PauseResumeStoreLocation()
    defer { location.remove() }
    let capturedAt = Date(timeIntervalSince1970: 1_784_205_600)
    let startedAt = capturedAt.addingTimeInterval(1)
    let pauseCommandID = pauseResumeCommandID("000000000FA3")
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: capturedAt)
      )
      let capture = try await store.capture(
        CaptureItemCommand(
          id: pauseResumeCommandID("000000000FA1"),
          title: "Canonical Start Facts",
          kind: .book
        )
      )
      let session = try await store.startTracking(
        StartTrackingCommand(
          id: pauseResumeCommandID("000000000FA2"),
          itemID: capture.itemID,
          itemTrackingLifecycleBaseRevision: 0,
          effectiveAt: startedAt
        )
      )
      _ = try await store.pauseTracking(
        PauseTrackingCommand(
          id: pauseCommandID,
          sessionID: session.sessionID,
          sessionLifecycleBaseRevision: 0,
          progressBasis: .emptyV1,
          occurredAt: startedAt.addingTimeInterval(1),
          source: .app
        )
      )
    }

    do {
      let context = try location.currentModelContext()
      let operation = try #require(
        try context.fetch(FetchDescriptor<StoredOperation>()).first {
          $0.id == pauseCommandID.rawValue
        }
      )
      switch corruption {
      case .sessionStartDate:
        operation.receiptSessionStartDate = startedAt.addingTimeInterval(99)
      case .loweredItemTrackingRevision:
        operation.receiptItemTrackingRevision = 0
      }
      try context.save()
    }

    await #expect(throws: SwiftDataTrackerStoreError.corruptStore) {
      _ = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: capturedAt.addingTimeInterval(3))
      )
    }

    let context = try location.currentModelContext()
    let operation = try #require(
      try context.fetch(FetchDescriptor<StoredOperation>()).first {
        $0.id == pauseCommandID.rawValue
      }
    )
    switch corruption {
    case .sessionStartDate:
      #expect(operation.receiptSessionStartDate == startedAt.addingTimeInterval(99))
    case .loweredItemTrackingRevision:
      #expect(operation.receiptItemTrackingRevision == 0)
    }
  }

  @Test(arguments: [LifecycleProgressTransition.pause, .resume])
  func lifecycleTransitionCannotManufactureProgressBasis(
    transition: LifecycleProgressTransition
  ) async throws {
    let location = try PauseResumeStoreLocation()
    defer { location.remove() }
    let capturedAt = Date(timeIntervalSince1970: 1_784_205_700)
    let pauseCommandID = pauseResumeCommandID("000000000FB3")
    let resumeCommandID = pauseResumeCommandID("000000000FB4")
    let corruptedCommandID = transition == .pause ? pauseCommandID : resumeCommandID
    let manufacturedDigest = try #require(
      ProgressProjectionDigest(rawValue: Data(repeating: 0xD3, count: 32))
    )
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: capturedAt)
      )
      let capture = try await store.capture(
        CaptureItemCommand(
          id: pauseResumeCommandID("000000000FB1"),
          title: "No Synthetic Progress",
          kind: .movie
        )
      )
      let session = try await store.startTracking(
        StartTrackingCommand(
          id: pauseResumeCommandID("000000000FB2"),
          itemID: capture.itemID,
          itemTrackingLifecycleBaseRevision: 0,
          effectiveAt: capturedAt
        )
      )
      let pauseReceipt = try await store.pauseTracking(
        PauseTrackingCommand(
          id: pauseCommandID,
          sessionID: session.sessionID,
          sessionLifecycleBaseRevision: 0,
          progressBasis: .emptyV1,
          occurredAt: capturedAt.addingTimeInterval(1),
          source: .app
        )
      )
      if transition == .resume {
        _ = try await store.resumeTracking(
          ResumeTrackingCommand(
            id: resumeCommandID,
            sessionID: session.sessionID,
            sessionLifecycleBaseRevision: pauseReceipt.session.lifecycleRevision,
            progressBasis: pauseReceipt.session.progressBasis,
            occurredAt: capturedAt.addingTimeInterval(2),
            source: .app
          )
        )
      }
    }

    do {
      let context = try location.currentModelContext()
      let session = try #require(
        try context.fetch(FetchDescriptor<StoredTrackingSession>()).first
      )
      let event = try #require(
        try context.fetch(FetchDescriptor<StoredSessionLifecycleEvent>()).first {
          $0.id == corruptedCommandID.rawValue
        }
      )
      let operation = try #require(
        try context.fetch(FetchDescriptor<StoredOperation>()).first {
          $0.id == corruptedCommandID.rawValue
        }
      )
      session.progressProjectionRevision = 1
      session.progressProjectionDigest = manufacturedDigest.rawValue
      event.progressProjectionRevision = 1
      event.progressProjectionDigest = manufacturedDigest.rawValue
      operation.commandProgressRevision = 1
      operation.commandProgressDigest = manufacturedDigest.rawValue
      operation.receiptSessionProgressRevision = 1
      operation.receiptSessionProgressDigest = manufacturedDigest.rawValue
      try context.save()
    }

    await #expect(throws: SwiftDataTrackerStoreError.corruptStore) {
      _ = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: capturedAt.addingTimeInterval(2))
      )
    }

    let context = try location.currentModelContext()
    let session = try #require(
      try context.fetch(FetchDescriptor<StoredTrackingSession>()).first
    )
    #expect(session.progressProjectionRevision == 1)
    #expect(session.progressProjectionDigest == manufacturedDigest.rawValue)
  }

  @Test(
    arguments: [
      LifecycleEventCorruption.missingStart,
      .wrongItem,
      .orphanPause,
      .tamperedStart,
      .finalProjectionMismatch,
    ]
  )
  func lifecycleEventCorruptionFailsClosedWithoutReset(
    corruption: LifecycleEventCorruption
  ) async throws {
    let location = try PauseResumeStoreLocation()
    defer { location.remove() }
    let now = Date(timeIntervalSince1970: 1_784_206_000)
    let sessionID: TrackingSessionID
    let otherItemID: LibraryItemID
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: now)
      )
      let itemID = try await store.capture(
        CaptureItemCommand(
          id: pauseResumeCommandID("000000000F61"),
          title: "Ledger Evidence",
          kind: .album
        )
      ).itemID
      sessionID = try await store.startTracking(
        StartTrackingCommand(
          id: pauseResumeCommandID("000000000F62"),
          itemID: itemID,
          itemTrackingLifecycleBaseRevision: 0,
          effectiveAt: now
        )
      ).sessionID
      otherItemID = try await store.capture(
        CaptureItemCommand(
          id: pauseResumeCommandID("000000000F64"),
          title: "Different Ledger Owner",
          kind: .book
        )
      ).itemID
    }

    let corruptEventID = pauseResumeCommandID("000000000F63").rawValue
    do {
      let context = try location.currentModelContext()
      let session = try #require(
        try context.fetch(FetchDescriptor<StoredTrackingSession>()).first
      )
      switch corruption {
      case .missingStart:
        let startEvent = try #require(
          try context.fetch(FetchDescriptor<StoredSessionLifecycleEvent>()).first
        )
        context.delete(startEvent)
      case .wrongItem:
        let startEvent = try #require(
          try context.fetch(FetchDescriptor<StoredSessionLifecycleEvent>()).first
        )
        startEvent.itemID = otherItemID.rawValue
      case .orphanPause:
        context.insert(
          StoredSessionLifecycleEvent(
            id: corruptEventID,
            sessionID: session.id,
            itemID: session.itemID,
            kindRawValue: StoredSessionLifecycleKind.pause.rawValue,
            fromStateRawValue: TrackingSessionState.active.rawValue,
            toStateRawValue: TrackingSessionState.paused.rawValue,
            baseLifecycleRevision: 0,
            resultingLifecycleRevision: 1,
            progressProjectionRevision: ProgressProjectionBasis.emptyV1.revision,
            progressProjectionDigest: ProgressProjectionBasis.emptyV1.digest.rawValue,
            occurredAt: now.addingTimeInterval(1),
            recordedAt: now.addingTimeInterval(1),
            sourceRawValue: TrackerCommandSource.app.rawValue
          )
        )
      case .tamperedStart:
        let startEvent = try #require(
          try context.fetch(FetchDescriptor<StoredSessionLifecycleEvent>()).first
        )
        startEvent.occurredAt = startEvent.occurredAt.addingTimeInterval(1)
      case .finalProjectionMismatch:
        session.stateRawValue = TrackingSessionState.paused.rawValue
        session.lifecycleRevision = 1
      }
      try context.save()
    }

    await #expect(throws: SwiftDataTrackerStoreError.corruptStore) {
      _ = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: now.addingTimeInterval(2))
      )
    }

    let context = try location.currentModelContext()
    let events = try context.fetch(FetchDescriptor<StoredSessionLifecycleEvent>())
    switch corruption {
    case .missingStart:
      #expect(events.contains { $0.id == sessionID.rawValue } == false)
    case .wrongItem:
      #expect(events.first { $0.id == sessionID.rawValue }?.itemID == otherItemID.rawValue)
    case .orphanPause:
      #expect(events.contains { $0.id == corruptEventID })
    case .tamperedStart:
      #expect(
        events.first { $0.id == sessionID.rawValue }?.occurredAt
          == now.addingTimeInterval(1)
      )
    case .finalProjectionMismatch:
      let session = try #require(
        try context.fetch(FetchDescriptor<StoredTrackingSession>()).first {
          $0.id == sessionID.rawValue
        }
      )
      #expect(session.stateRawValue == TrackingSessionState.paused.rawValue)
      #expect(session.lifecycleRevision == 1)
    }
  }
}

private final class PauseResumeStoreLocation {
  let directory: URL
  let storeURL: URL

  init() throws {
    directory = URL(filePath: "/private/tmp", directoryHint: .isDirectory)
      .appending(
        path: "DownTimedPauseResumeStoreTests-\(UUID().uuidString)",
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
        throw PauseResumeInjectedStoreFault()
      }
    )
  }

  func currentModelContext() throws -> ModelContext {
    let schema = Schema(versionedSchema: TrackerSchemaV3.self)
    let configuration = ModelConfiguration(
      "DownTimedLocal",
      schema: schema,
      url: storeURL,
      allowsSave: true,
      cloudKitDatabase: .none
    )
    let container = try ModelContainer(
      for: schema,
      migrationPlan: TrackerMigrationPlan.self,
      configurations: [configuration]
    )
    let context = ModelContext(container)
    context.autosaveEnabled = false
    return context
  }

  func legacyV2ModelContext() throws -> ModelContext {
    let schema = Schema(versionedSchema: TrackerSchemaV2.self)
    let configuration = ModelConfiguration(
      "DownTimedLocal",
      schema: schema,
      url: storeURL,
      allowsSave: true,
      cloudKitDatabase: .none
    )
    let container = try ModelContainer(
      for: schema,
      migrationPlan: TrackerMigrationPlan.self,
      configurations: [configuration]
    )
    let context = ModelContext(container)
    context.autosaveEnabled = false
    return context
  }

  func writeLegacyV1StartGraph(
    captureID: CommandID,
    startID: CommandID,
    capturedAt: Date,
    startedAt: Date,
    startCommittedAt: Date
  ) throws {
    let schema = Schema(versionedSchema: TrackerSchemaV1.self)
    let configuration = ModelConfiguration(
      "DownTimedLocal",
      schema: schema,
      url: storeURL,
      allowsSave: true,
      cloudKitDatabase: .none
    )
    let container = try ModelContainer(
      for: schema,
      configurations: [configuration]
    )
    let context = ModelContext(container)
    context.autosaveEnabled = false
    context.insert(
      TrackerSchemaV1.LibraryItem(
        id: captureID.rawValue,
        title: "Legacy Current",
        kindRawValue: ContentKind.book.rawValue,
        trackingLifecycleRevision: 1,
        createdAt: capturedAt,
        updatedAt: startCommittedAt
      )
    )
    context.insert(
      TrackerSchemaV1.Operation(
        id: captureID.rawValue,
        commandKindRawValue: StoredCommandKind.capture.rawValue,
        commandTitle: "Legacy Current",
        commandContentKindRawValue: ContentKind.book.rawValue,
        outcomeKindRawValue: StoredOutcomeKind.success.rawValue,
        receiptItemID: captureID.rawValue,
        receiptCommittedAt: capturedAt
      )
    )
    context.insert(
      TrackerSchemaV1.TrackingSession(
        id: startID.rawValue,
        itemID: captureID.rawValue,
        modeRawValue: TrackingMode.justEnjoying.rawValue,
        stateRawValue: TrackingSessionState.active.rawValue,
        startDate: startedAt,
        lifecycleRevision: 0,
        createdAt: startCommittedAt
      )
    )
    context.insert(
      TrackerSchemaV1.Operation(
        id: startID.rawValue,
        commandKindRawValue: StoredCommandKind.startTracking.rawValue,
        commandItemID: captureID.rawValue,
        commandBaseRevision: 0,
        commandEffectiveAt: startedAt,
        commandModeRawValue: TrackingMode.justEnjoying.rawValue,
        outcomeKindRawValue: StoredOutcomeKind.success.rawValue,
        receiptItemID: captureID.rawValue,
        receiptSessionID: startID.rawValue,
        receiptCommittedAt: startCommittedAt,
        receiptItemTitle: "Legacy Current",
        receiptItemSubtitle: "Added locally",
        receiptItemDetail: "Not started",
        receiptItemKindRawValue: ContentKind.book.rawValue,
        receiptItemAssetName: "captured-book",
        receiptItemTrackingRevision: 1
      )
    )
    try context.save()
  }

  func corruptLegacyV1StartOperation(
    id: CommandID,
    corruption: LegacyV1StartCorruption
  ) throws {
    let schema = Schema(versionedSchema: TrackerSchemaV1.self)
    let configuration = ModelConfiguration(
      "DownTimedLocal",
      schema: schema,
      url: storeURL,
      allowsSave: true,
      cloudKitDatabase: .none
    )
    let container = try ModelContainer(
      for: schema,
      configurations: [configuration]
    )
    let context = ModelContext(container)
    context.autosaveEnabled = false
    let operations = try context.fetch(FetchDescriptor<TrackerSchemaV1.Operation>())
    let operation = try #require(operations.first { $0.id == id.rawValue })
    switch corruption {
    case .missingStartOperation:
      context.delete(operation)
    case .unrelatedOperationKind:
      operation.commandKindRawValue = StoredCommandKind.quickLog.rawValue
    case .mismatchedStartFacts:
      operation.commandEffectiveAt = operation.commandEffectiveAt?.addingTimeInterval(1)
    case .unledgeredSessionAdvance:
      let session = try #require(
        try context.fetch(FetchDescriptor<TrackerSchemaV1.TrackingSession>()).first
      )
      session.stateRawValue = TrackingSessionState.paused.rawValue
      session.lifecycleRevision = 1
    case .unledgeredItemAdvance:
      let item = try #require(
        try context.fetch(FetchDescriptor<TrackerSchemaV1.LibraryItem>()).first
      )
      item.trackingLifecycleRevision += 1
      item.updatedAt = item.updatedAt.addingTimeInterval(1)
    }
    try context.save()
  }

  func remove() {
    try? FileManager.default.removeItem(at: directory)
  }
}

private func pauseResumeCommandID(_ suffix: String) -> CommandID {
  CommandID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-\(suffix)")!)
}

enum LegacyV1StartCorruption: CaseIterable, Sendable {
  case missingStartOperation
  case unrelatedOperationKind
  case mismatchedStartFacts
  case unledgeredSessionAdvance
  case unledgeredItemAdvance
}

enum LifecycleEventCorruption: CaseIterable, Sendable {
  case missingStart
  case wrongItem
  case orphanPause
  case tamperedStart
  case finalProjectionMismatch
}

enum TransitionReceiptCanonicalCorruption: CaseIterable, Sendable {
  case sessionStartDate
  case loweredItemTrackingRevision
}

enum LifecycleProgressTransition: CaseIterable, Sendable {
  case pause
  case resume
}

private struct PauseResumeInjectedStoreFault: Error {}
