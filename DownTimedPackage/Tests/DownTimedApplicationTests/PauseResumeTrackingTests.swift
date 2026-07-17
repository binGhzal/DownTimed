import DownTimedDomain
import DownTimedTestSupport
import Foundation
import Testing

@testable import DownTimedApplication

@Test func pauseMovesActiveSessionToPausedAtNextLifecycleRevision() async throws {
  let context = lifecycleFixture(state: .active, lifecycleRevision: 0)
  let service = InMemoryTrackerService(fixture: context.fixture)
  let libraryBefore = try await service.libraryHome()
  let logbookBefore = try await service.logbook()
  let command = PauseTrackingCommand(
    id: commandID("000000000E01"),
    sessionID: context.session.sessionID,
    sessionLifecycleBaseRevision: 0,
    progressBasis: .emptyV1,
    occurredAt: context.referenceDate,
    source: .app
  )

  let receipt = try await service.pauseTracking(command)

  #expect(receipt.command == command)
  #expect(receipt.committedAt == context.referenceDate)
  #expect(receipt.session.sessionID == context.session.sessionID)
  #expect(receipt.session.itemID == context.item.itemID)
  #expect(receipt.session.state == .paused)
  #expect(receipt.session.lifecycleRevision == 1)
  #expect(receipt.session.progressBasis == .emptyV1)
  #expect(receipt.session.media.trackingLifecycleRevision == 1)
  #expect(try await service.enjoying().inProgress.isEmpty)
  #expect(try await service.enjoying().paused == [receipt.session])
  #expect(try await service.libraryHome() == libraryBefore)
  #expect(try await service.logbook() == logbookBefore)
}

@Test func resumeMovesPausedSessionToActiveAtNextLifecycleRevision() async throws {
  let context = lifecycleFixture(state: .paused, lifecycleRevision: 4)
  let service = InMemoryTrackerService(fixture: context.fixture)
  let command = ResumeTrackingCommand(
    id: commandID("000000000E02"),
    sessionID: context.session.sessionID,
    sessionLifecycleBaseRevision: 4,
    progressBasis: .emptyV1,
    occurredAt: context.referenceDate,
    source: .app
  )

  let receipt = try await service.resumeTracking(command)

  #expect(receipt.session.state == .active)
  #expect(receipt.session.lifecycleRevision == 5)
  #expect(receipt.session.startDate == context.session.startDate)
  #expect(receipt.session.mode == context.session.mode)
  #expect(receipt.session.progressBasis == context.session.progressBasis)
  #expect(try await service.enjoying().paused.isEmpty)
  #expect(try await service.enjoying().inProgress == [receipt.session])
}

@Test func exactPauseRetryReplaysImmutableReceiptAfterLaterResume() async throws {
  let context = lifecycleFixture(state: .active, lifecycleRevision: 0)
  let service = InMemoryTrackerService(fixture: context.fixture)
  let pause = PauseTrackingCommand(
    id: commandID("000000000E03"),
    sessionID: context.session.sessionID,
    sessionLifecycleBaseRevision: 0,
    progressBasis: .emptyV1,
    occurredAt: context.referenceDate,
    source: .app
  )
  let originalPauseReceipt = try await service.pauseTracking(pause)
  _ = try await service.resumeTracking(
    ResumeTrackingCommand(
      id: commandID("000000000E04"),
      sessionID: context.session.sessionID,
      sessionLifecycleBaseRevision: 1,
      progressBasis: .emptyV1,
      occurredAt: context.referenceDate.addingTimeInterval(1),
      source: .app
    ))

  let replayedPauseReceipt = try await service.pauseTracking(pause)
  let current = try #require(
    try await service.trackingSessionDetail(id: context.session.sessionID)
  )

  #expect(replayedPauseReceipt == originalPauseReceipt)
  #expect(replayedPauseReceipt.session.state == .paused)
  #expect(replayedPauseReceipt.session.lifecycleRevision == 1)
  #expect(current.state == .active)
  #expect(current.lifecycleRevision == 2)
}

@Test func lifecycleValidationChecksSessionThenProgressThenTransition() async throws {
  let context = lifecycleFixture(state: .paused, lifecycleRevision: 2)
  let service = InMemoryTrackerService(fixture: context.fixture)

  await #expect(
    throws: TrackerCommandError.staleSessionLifecycleRevision(
      sessionID: context.session.sessionID,
      expected: 1,
      actual: 2
    )
  ) {
    try await service.pauseTracking(
      PauseTrackingCommand(
        id: commandID("000000000E05"),
        sessionID: context.session.sessionID,
        sessionLifecycleBaseRevision: 1,
        progressBasis: ProgressProjectionBasis(
          revision: 7,
          digest: alternateProgressDigest
        ),
        occurredAt: context.referenceDate,
        source: .app
      ))
  }

  await #expect(
    throws: TrackerCommandError.staleProgressProjectionRevision(
      sessionID: context.session.sessionID,
      expected: 7,
      actual: 0
    )
  ) {
    try await service.pauseTracking(
      PauseTrackingCommand(
        id: commandID("000000000E06"),
        sessionID: context.session.sessionID,
        sessionLifecycleBaseRevision: 2,
        progressBasis: ProgressProjectionBasis(
          revision: 7,
          digest: alternateProgressDigest
        ),
        occurredAt: context.referenceDate,
        source: .app
      ))
  }

  await #expect(
    throws: TrackerCommandError.progressProjectionConflict(
      sessionID: context.session.sessionID,
      expected: alternateProgressDigest,
      actual: .emptyV1
    )
  ) {
    try await service.pauseTracking(
      PauseTrackingCommand(
        id: commandID("000000000E07"),
        sessionID: context.session.sessionID,
        sessionLifecycleBaseRevision: 2,
        progressBasis: ProgressProjectionBasis(
          revision: 0,
          digest: alternateProgressDigest
        ),
        occurredAt: context.referenceDate,
        source: .app
      ))
  }

  await #expect(
    throws: TrackerCommandError.invalidSessionTransition(
      sessionID: context.session.sessionID,
      actual: .paused,
      requested: .paused
    )
  ) {
    try await service.pauseTracking(
      PauseTrackingCommand(
        id: commandID("000000000E08"),
        sessionID: context.session.sessionID,
        sessionLifecycleBaseRevision: 2,
        progressBasis: .emptyV1,
        occurredAt: context.referenceDate,
        source: .app
      ))
  }
}

@Test func failedPauseRetryReplaysOriginalMissingSessionOutcome() async throws {
  let base = PreviewFixture.canonical
  let futureSessionID = TrackingSessionID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000E09")!)
  let service = InMemoryTrackerService(fixture: base)
  let failedCommand = PauseTrackingCommand(
    id: commandID("000000000E0A"),
    sessionID: futureSessionID,
    sessionLifecycleBaseRevision: 0,
    progressBasis: .emptyV1,
    occurredAt: base.referenceDate,
    source: .app
  )

  await #expect(throws: TrackerCommandError.sessionNotFound(futureSessionID)) {
    try await service.pauseTracking(failedCommand)
  }
  let captured = try await service.capture(
    CaptureItemCommand(
      id: commandID("000000000E0B"),
      title: "Future Session",
      kind: .book
    ))
  _ = try await service.startTracking(
    StartTrackingCommand(
      id: CommandID(rawValue: futureSessionID.rawValue),
      itemID: captured.itemID,
      itemTrackingLifecycleBaseRevision: 0,
      effectiveAt: base.referenceDate.addingTimeInterval(1)
    ))

  await #expect(throws: TrackerCommandError.sessionNotFound(futureSessionID)) {
    try await service.pauseTracking(failedCommand)
  }
}

@Test func commandIdentityCannotCrossPauseAndResume() async throws {
  let context = lifecycleFixture(state: .active, lifecycleRevision: 0)
  let service = InMemoryTrackerService(fixture: context.fixture)
  let sharedID = commandID("000000000E0C")
  _ = try await service.pauseTracking(
    PauseTrackingCommand(
      id: sharedID,
      sessionID: context.session.sessionID,
      sessionLifecycleBaseRevision: 0,
      progressBasis: .emptyV1,
      occurredAt: context.referenceDate,
      source: .app
    ))

  await #expect(throws: TrackerCommandError.idempotencyConflict(sharedID)) {
    try await service.resumeTracking(
      ResumeTrackingCommand(
        id: sharedID,
        sessionID: context.session.sessionID,
        sessionLifecycleBaseRevision: 1,
        progressBasis: .emptyV1,
        occurredAt: context.referenceDate.addingTimeInterval(1),
        source: .app
      ))
  }
}

@Test func commandIdentityCannotReplayPauseWithChangedPayload() async throws {
  let context = lifecycleFixture(state: .active, lifecycleRevision: 0)
  let service = InMemoryTrackerService(fixture: context.fixture)
  let sharedID = commandID("000000000E0F")
  let original = PauseTrackingCommand(
    id: sharedID,
    sessionID: context.session.sessionID,
    sessionLifecycleBaseRevision: 0,
    progressBasis: .emptyV1,
    occurredAt: context.referenceDate,
    source: .app
  )
  _ = try await service.pauseTracking(original)

  await #expect(throws: TrackerCommandError.idempotencyConflict(sharedID)) {
    try await service.pauseTracking(
      PauseTrackingCommand(
        id: sharedID,
        sessionID: context.session.sessionID,
        sessionLifecycleBaseRevision: 0,
        progressBasis: .emptyV1,
        occurredAt: context.referenceDate.addingTimeInterval(1),
        source: .app
      ))
  }
}

@Test func lifecycleMutationRejectsTwoCurrentSessionsForOneItemWithoutMutation() async throws {
  let context = lifecycleFixture(state: .active, lifecycleRevision: 0)
  let sibling = TrackingSessionSummary(
    id: TrackingSessionID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000E12")!),
    media: context.item,
    mode: .justEnjoying,
    state: .paused,
    startDate: context.referenceDate.addingTimeInterval(-300),
    lifecycleRevision: 2,
    progressBasis: .emptyV1
  )
  let fixture = TrackerFixture(
    referenceDate: context.fixture.referenceDate,
    timeZoneIdentifier: context.fixture.timeZoneIdentifier,
    libraryHome: context.fixture.libraryHome,
    enjoying: EnjoyingSnapshot(
      continueItem: nil,
      inProgress: [context.session],
      paused: [sibling]
    ),
    logbook: context.fixture.logbook,
    canonicalLibraryItems: [context.item],
    canonicalTrackingSessions: [context.session, sibling]
  )
  let service = InMemoryTrackerService(fixture: fixture)

  await #expect(throws: InMemoryTrackerServiceError.corruptFixture) {
    try await service.pauseTracking(
      PauseTrackingCommand(
        id: commandID("000000000E13"),
        sessionID: context.session.sessionID,
        sessionLifecycleBaseRevision: context.session.lifecycleRevision,
        progressBasis: context.session.progressBasis,
        occurredAt: context.referenceDate,
        source: .app
      ))
  }
  await #expect(throws: InMemoryTrackerServiceError.corruptFixture) {
    try await service.resumeTracking(
      ResumeTrackingCommand(
        id: commandID("000000000E14"),
        sessionID: sibling.sessionID,
        sessionLifecycleBaseRevision: sibling.lifecycleRevision,
        progressBasis: sibling.progressBasis,
        occurredAt: context.referenceDate,
        source: .app
      ))
  }

  #expect(
    try await service.trackingSessionDetail(id: context.session.sessionID) == context.session
  )
  #expect(try await service.trackingSessionDetail(id: sibling.sessionID) == sibling)
}

@Test func canonicalSessionOutsideEnjoyingProjectionCanPauseAndResume() async throws {
  let context = lifecycleFixture(
    state: .active,
    lifecycleRevision: 0,
    includeInEnjoyingProjection: false
  )
  let service = InMemoryTrackerService(fixture: context.fixture)

  let paused = try await service.pauseTracking(
    PauseTrackingCommand(
      id: commandID("000000000E0D"),
      sessionID: context.session.sessionID,
      sessionLifecycleBaseRevision: 0,
      progressBasis: .emptyV1,
      occurredAt: context.referenceDate,
      source: .app
    ))
  let resumed = try await service.resumeTracking(
    ResumeTrackingCommand(
      id: commandID("000000000E0E"),
      sessionID: context.session.sessionID,
      sessionLifecycleBaseRevision: paused.session.lifecycleRevision,
      progressBasis: paused.session.progressBasis,
      occurredAt: context.referenceDate.addingTimeInterval(1),
      source: .app
    ))

  #expect(paused.session.state == .paused)
  #expect(resumed.session.state == .active)
  #expect(resumed.session.lifecycleRevision == 2)
  #expect(
    try await service.trackingSessionDetail(id: context.session.sessionID) == resumed.session
  )
}

private struct LifecycleFixtureContext {
  let fixture: TrackerFixture
  let item: MediaSummary
  let session: TrackingSessionSummary
  let referenceDate: Date
}

private func lifecycleFixture(
  state: TrackingSessionState,
  lifecycleRevision: Int,
  includeInEnjoyingProjection: Bool = true
) -> LifecycleFixtureContext {
  let referenceDate = Date(timeIntervalSince1970: 1_784_200_000)
  let item = MediaSummary(
    id: LibraryItemID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000E10")!),
    title: "Lifecycle Subject",
    subtitle: "Just Enjoying",
    detail: "Started",
    kind: .movie,
    progressFraction: nil,
    assetName: "lifecycle-subject",
    trackingLifecycleRevision: 1
  )
  let session = TrackingSessionSummary(
    id: TrackingSessionID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000E11")!),
    media: item,
    mode: .justEnjoying,
    state: state,
    startDate: referenceDate.addingTimeInterval(-600),
    lifecycleRevision: lifecycleRevision,
    progressBasis: .emptyV1
  )
  let enjoying: EnjoyingSnapshot
  if includeInEnjoyingProjection {
    enjoying = EnjoyingSnapshot(
      continueItem: nil,
      inProgress: state == .active ? [session] : [],
      paused: state == .paused ? [session] : []
    )
  } else {
    enjoying = EnjoyingSnapshot(continueItem: nil, inProgress: [], paused: [])
  }
  let fixture = TrackerFixture(
    referenceDate: referenceDate,
    timeZoneIdentifier: "Asia/Dubai",
    libraryHome: LibraryHomeSnapshot(upNext: nil, lists: [], recentlyActive: [item]),
    enjoying: enjoying,
    logbook: LogbookSnapshot(sections: [], monthSummary: "", yearSummary: ""),
    canonicalLibraryItems: [item],
    canonicalTrackingSessions: [session]
  )
  return LifecycleFixtureContext(
    fixture: fixture,
    item: item,
    session: session,
    referenceDate: referenceDate
  )
}

private let alternateProgressDigest = ProgressProjectionDigest(
  rawValue: Data(repeating: 0xA5, count: 32)
)!

private func commandID(_ suffix: String) -> CommandID {
  CommandID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-\(suffix)")!)
}
