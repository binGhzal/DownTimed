import DownTimedDomain
import DownTimedTestSupport
import Foundation
import Testing

@testable import DownTimedApplication

@Test func cancelEmptyTrackingEndsAnActiveJustEnjoyingSessionWithoutOtherMutation() async throws {
  let context = cancelFixture(state: .active, lifecycleRevision: 3)
  let service = InMemoryTrackerService(fixture: context.fixture)
  let libraryBefore = try await service.libraryHome()
  let logbookBefore = try await service.logbook()
  let command = CancelEmptyTrackingCommand(
    id: cancelCommandID("000000000F01"),
    sessionID: context.session.sessionID,
    sessionLifecycleBaseRevision: 3,
    progressBasis: .emptyV1,
    occurredAt: context.referenceDate,
    source: .app
  )

  let receipt = try await service.cancelEmptyTracking(command)

  #expect(receipt.command == command)
  #expect(receipt.committedAt == context.referenceDate)
  #expect(receipt.session.sessionID == context.session.sessionID)
  #expect(receipt.session.itemID == context.item.itemID)
  #expect(receipt.session.state == .cancelled)
  #expect(receipt.session.lifecycleRevision == 4)
  #expect(receipt.session.progressBasis == .emptyV1)
  #expect(receipt.session.startDate == context.session.startDate)
  #expect(receipt.session.mode == .justEnjoying)
  #expect(try await service.enjoying().inProgress.isEmpty)
  #expect(try await service.enjoying().paused.isEmpty)
  #expect(try await service.libraryHome() == libraryBefore)
  #expect(try await service.logbook() == logbookBefore)
  let itemDetail = try #require(
    try await service.libraryItemDetail(id: context.item.itemID)
  )
  #expect(itemDetail.item == context.item)
  #expect(itemDetail.currentSession == nil)
  #expect(
    try await service.trackingSessionDetail(id: context.session.sessionID)
      == receipt.session
  )
}

@Test func cancelEmptyTrackingEndsAPausedJustEnjoyingSession() async throws {
  let context = cancelFixture(state: .paused, lifecycleRevision: 8)
  let service = InMemoryTrackerService(fixture: context.fixture)

  let receipt = try await service.cancelEmptyTracking(
    cancelCommand(
      idSuffix: "000000000F02",
      context: context
    ))

  #expect(receipt.session.state == .cancelled)
  #expect(receipt.session.lifecycleRevision == 9)
  #expect(try await service.enjoying().paused.isEmpty)
  #expect(
    try await service.trackingSessionDetail(id: context.session.sessionID)
      == receipt.session
  )
}

@Test func cancelEmptyTrackingReleasesTheClaimWithoutRewritingTheCancelledSession()
  async throws
{
  let context = cancelFixture(state: .active, lifecycleRevision: 0)
  let service = InMemoryTrackerService(fixture: context.fixture)
  let logbookBefore = try await service.logbook()
  let cancelled = try await service.cancelEmptyTracking(
    cancelCommand(
      idSuffix: "000000000F15",
      context: context
    ))

  let restarted = try await service.startTracking(
    StartTrackingCommand(
      id: cancelCommandID("000000000F16"),
      itemID: context.item.itemID,
      itemTrackingLifecycleBaseRevision: context.item.trackingLifecycleRevision,
      effectiveAt: context.referenceDate.addingTimeInterval(60)
    ))
  let currentDetail = try #require(
    try await service.libraryItemDetail(id: context.item.itemID)
  )
  let currentSession = try #require(currentDetail.currentSession)

  #expect(
    try await service.trackingSessionDetail(id: cancelled.session.sessionID)
      == cancelled.session
  )
  #expect(cancelled.session.state == .cancelled)
  #expect(restarted.sessionID != cancelled.session.sessionID)
  #expect(currentSession.sessionID == restarted.sessionID)
  #expect(currentSession.state == .active)
  #expect(currentDetail.item.trackingLifecycleRevision == 2)
  #expect(try await service.logbook() == logbookBefore)
}

@Test func cancelEmptyTrackingValidatesBasesBeforeStateAndEligibility() async throws {
  let progressBasis = ProgressProjectionBasis(
    revision: 7,
    digest: cancelAlternateProgressDigest
  )
  let context = cancelFixture(
    state: .completed,
    lifecycleRevision: 4,
    mode: .simpleCounter,
    progressBasis: progressBasis
  )
  let service = InMemoryTrackerService(fixture: context.fixture)

  await #expect(
    throws: TrackerCommandError.staleSessionLifecycleRevision(
      sessionID: context.session.sessionID,
      expected: 3,
      actual: 4
    )
  ) {
    try await service.cancelEmptyTracking(
      CancelEmptyTrackingCommand(
        id: cancelCommandID("000000000F03"),
        sessionID: context.session.sessionID,
        sessionLifecycleBaseRevision: 3,
        progressBasis: .emptyV1,
        occurredAt: context.referenceDate,
        source: .app
      ))
  }

  await #expect(
    throws: TrackerCommandError.staleProgressProjectionRevision(
      sessionID: context.session.sessionID,
      expected: 6,
      actual: 7
    )
  ) {
    try await service.cancelEmptyTracking(
      CancelEmptyTrackingCommand(
        id: cancelCommandID("000000000F04"),
        sessionID: context.session.sessionID,
        sessionLifecycleBaseRevision: 4,
        progressBasis: ProgressProjectionBasis(
          revision: 6,
          digest: .emptyV1
        ),
        occurredAt: context.referenceDate,
        source: .app
      ))
  }

  await #expect(
    throws: TrackerCommandError.progressProjectionConflict(
      sessionID: context.session.sessionID,
      expected: .emptyV1,
      actual: cancelAlternateProgressDigest
    )
  ) {
    try await service.cancelEmptyTracking(
      CancelEmptyTrackingCommand(
        id: cancelCommandID("000000000F05"),
        sessionID: context.session.sessionID,
        sessionLifecycleBaseRevision: 4,
        progressBasis: ProgressProjectionBasis(
          revision: 7,
          digest: .emptyV1
        ),
        occurredAt: context.referenceDate,
        source: .app
      ))
  }

  await #expect(
    throws: TrackerCommandError.invalidSessionTransition(
      sessionID: context.session.sessionID,
      actual: .completed,
      requested: .cancelled
    )
  ) {
    try await service.cancelEmptyTracking(
      cancelCommand(
        idSuffix: "000000000F06",
        context: context
      ))
  }
}

@Test func cancelEmptyTrackingRejectsUnsupportedModeAfterStateValidation() async throws {
  let context = cancelFixture(
    state: .active,
    lifecycleRevision: 0,
    mode: .simpleCounter
  )
  let service = InMemoryTrackerService(fixture: context.fixture)

  await #expect(
    throws: TrackerCommandError.unsupportedTrackingMode(
      sessionID: context.session.sessionID,
      actual: .simpleCounter
    )
  ) {
    try await service.cancelEmptyTracking(
      cancelCommand(
        idSuffix: "000000000F07",
        context: context
      ))
  }

  #expect(
    try await service.trackingSessionDetail(id: context.session.sessionID)
      == context.session
  )
}

@Test func cancelEmptyTrackingRejectsAJustEnjoyingSessionWithProgress() async throws {
  let context = cancelFixture(
    state: .active,
    lifecycleRevision: 2,
    progressBasis: ProgressProjectionBasis(
      revision: 1,
      digest: cancelAlternateProgressDigest
    )
  )
  let service = InMemoryTrackerService(fixture: context.fixture)

  await #expect(
    throws: TrackerCommandError.sessionNotEmpty(context.session.sessionID)
  ) {
    try await service.cancelEmptyTracking(
      cancelCommand(
        idSuffix: "000000000F08",
        context: context
      ))
  }

  #expect(
    try await service.trackingSessionDetail(id: context.session.sessionID)
      == context.session
  )
}

@Test func exactCancelEmptyTrackingRetryReplaysItsImmutableReceipt() async throws {
  let context = cancelFixture(state: .active, lifecycleRevision: 0)
  let service = InMemoryTrackerService(fixture: context.fixture)
  let command = cancelCommand(
    idSuffix: "000000000F09",
    context: context
  )
  let original = try await service.cancelEmptyTracking(command)
  _ = try await service.quickLog(
    QuickLogCommand(
      id: cancelCommandID("000000000F0A"),
      itemID: context.item.itemID,
      legacyOccurredAt: context.referenceDate.addingTimeInterval(30),
      source: .app
    ))

  let replayed = try await service.cancelEmptyTracking(command)

  #expect(replayed == original)
  #expect(replayed.session.state == .cancelled)
  #expect(replayed.session.lifecycleRevision == 1)
  #expect(
    try await service.trackingSessionDetail(id: context.session.sessionID)
      == original.session
  )
}

@Test func cancelEmptyTrackingCommandIdentityRejectsChangedPayload() async throws {
  let context = cancelFixture(state: .active, lifecycleRevision: 0)
  let service = InMemoryTrackerService(fixture: context.fixture)
  let command = cancelCommand(
    idSuffix: "000000000F0B",
    context: context
  )
  _ = try await service.cancelEmptyTracking(command)

  await #expect(throws: TrackerCommandError.idempotencyConflict(command.id)) {
    try await service.cancelEmptyTracking(
      CancelEmptyTrackingCommand(
        id: command.id,
        sessionID: command.sessionID,
        sessionLifecycleBaseRevision: command.sessionLifecycleBaseRevision,
        progressBasis: command.progressBasis,
        occurredAt: command.occurredAt.addingTimeInterval(1),
        source: command.source
      ))
  }
}

@Test func commandIdentityCannotCrossCancelEmptyTrackingAndOtherCommands() async throws {
  let context = cancelFixture(state: .active, lifecycleRevision: 0)
  let service = InMemoryTrackerService(fixture: context.fixture)
  let sharedID = cancelCommandID("000000000F0C")
  _ = try await service.cancelEmptyTracking(
    CancelEmptyTrackingCommand(
      id: sharedID,
      sessionID: context.session.sessionID,
      sessionLifecycleBaseRevision: 0,
      progressBasis: .emptyV1,
      occurredAt: context.referenceDate,
      source: .app
    ))

  await #expect(throws: TrackerCommandError.idempotencyConflict(sharedID)) {
    try await service.quickLog(
      QuickLogCommand(
        id: sharedID,
        itemID: context.item.itemID,
        legacyOccurredAt: context.referenceDate,
        source: .app
      ))
  }

  let reverseContext = cancelFixture(state: .active, lifecycleRevision: 0)
  let reverseService = InMemoryTrackerService(fixture: reverseContext.fixture)
  let reverseID = cancelCommandID("000000000F0D")
  _ = try await reverseService.quickLog(
    QuickLogCommand(
      id: reverseID,
      itemID: reverseContext.item.itemID,
      legacyOccurredAt: reverseContext.referenceDate,
      source: .app
    ))

  await #expect(throws: TrackerCommandError.idempotencyConflict(reverseID)) {
    try await reverseService.cancelEmptyTracking(
      CancelEmptyTrackingCommand(
        id: reverseID,
        sessionID: reverseContext.session.sessionID,
        sessionLifecycleBaseRevision: 0,
        progressBasis: .emptyV1,
        occurredAt: reverseContext.referenceDate,
        source: .app
      ))
  }
}

@Test func missingSessionCancelRetryReplaysTheOriginalFailure() async throws {
  let fixture = PreviewFixture.canonical
  let service = InMemoryTrackerService(fixture: fixture)
  let futureSessionID = TrackingSessionID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000F20")!)
  let command = CancelEmptyTrackingCommand(
    id: cancelCommandID("000000000F0E"),
    sessionID: futureSessionID,
    sessionLifecycleBaseRevision: 0,
    progressBasis: .emptyV1,
    occurredAt: fixture.referenceDate,
    source: .app
  )

  await #expect(throws: TrackerCommandError.sessionNotFound(futureSessionID)) {
    try await service.cancelEmptyTracking(command)
  }
  let captured = try await service.capture(
    CaptureItemCommand(
      id: cancelCommandID("000000000F21"),
      title: "Appears Later",
      kind: .book
    ))
  _ = try await service.startTracking(
    StartTrackingCommand(
      id: CommandID(rawValue: futureSessionID.rawValue),
      itemID: captured.itemID,
      itemTrackingLifecycleBaseRevision: 0,
      effectiveAt: fixture.referenceDate.addingTimeInterval(1)
    ))

  await #expect(throws: TrackerCommandError.sessionNotFound(futureSessionID)) {
    try await service.cancelEmptyTracking(command)
  }
}

@Test func cancelEmptyTrackingFailsClosedForDuplicateCurrentSessions() async throws {
  let context = cancelFixture(state: .active, lifecycleRevision: 0)
  let sibling = TrackingSessionSummary(
    id: TrackingSessionID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000F22")!),
    media: context.item,
    mode: .justEnjoying,
    state: .paused,
    startDate: context.referenceDate.addingTimeInterval(-1_800),
    lifecycleRevision: 3,
    progressBasis: .emptyV1
  )
  let fixture = TrackerFixture(
    referenceDate: context.referenceDate,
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
  let libraryBefore = try await service.libraryHome()
  let logbookBefore = try await service.logbook()

  await #expect(throws: InMemoryTrackerServiceError.corruptFixture) {
    try await service.cancelEmptyTracking(
      cancelCommand(
        idSuffix: "000000000F0F",
        context: context
      ))
  }

  #expect(
    try await service.trackingSessionDetail(id: context.session.sessionID)
      == context.session
  )
  #expect(try await service.trackingSessionDetail(id: sibling.sessionID) == sibling)
  #expect(try await service.libraryHome() == libraryBefore)
  #expect(try await service.logbook() == logbookBefore)
}

@Test func canonicalSessionOutsideEnjoyingProjectionCanBeCancelled() async throws {
  let context = cancelFixture(
    state: .active,
    lifecycleRevision: 5,
    includeInEnjoyingProjection: false
  )
  let service = InMemoryTrackerService(fixture: context.fixture)
  let enjoyingBefore = try await service.enjoying()

  let receipt = try await service.cancelEmptyTracking(
    cancelCommand(
      idSuffix: "000000000F12",
      context: context
    ))

  #expect(receipt.session.state == .cancelled)
  #expect(receipt.session.lifecycleRevision == 6)
  #expect(try await service.enjoying() == enjoyingBefore)
  #expect(
    try await service.trackingSessionDetail(id: context.session.sessionID)
      == receipt.session
  )
}

@Test func cancelEmptyTrackingAllowsTheLastSafeLifecycleIncrement() async throws {
  let context = cancelFixture(state: .active, lifecycleRevision: Int.max - 1)
  let service = InMemoryTrackerService(fixture: context.fixture)

  let receipt = try await service.cancelEmptyTracking(
    cancelCommand(
      idSuffix: "000000000F13",
      context: context
    ))

  #expect(receipt.session.lifecycleRevision == Int.max)
  #expect(receipt.session.state == .cancelled)
}

@Test func cancelEmptyTrackingFailsClosedWhenLifecycleRevisionCannotAdvance() async throws {
  let context = cancelFixture(state: .active, lifecycleRevision: Int.max)
  let service = InMemoryTrackerService(fixture: context.fixture)

  await #expect(throws: InMemoryTrackerServiceError.corruptFixture) {
    try await service.cancelEmptyTracking(
      cancelCommand(
        idSuffix: "000000000F14",
        context: context
      ))
  }

  #expect(
    try await service.trackingSessionDetail(id: context.session.sessionID)
      == context.session
  )
}

private struct CancelFixtureContext {
  let fixture: TrackerFixture
  let item: MediaSummary
  let session: TrackingSessionSummary
  let referenceDate: Date
}

private func cancelFixture(
  state: TrackingSessionState,
  lifecycleRevision: Int,
  mode: TrackingMode = .justEnjoying,
  progressBasis: ProgressProjectionBasis = .emptyV1,
  includeInEnjoyingProjection: Bool = true
) -> CancelFixtureContext {
  let referenceDate = Date(timeIntervalSince1970: 1_784_300_000)
  let item = MediaSummary(
    id: LibraryItemID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000F10")!),
    title: "Empty Session Subject",
    subtitle: "Just Enjoying",
    detail: "Started",
    kind: .movie,
    progressFraction: nil,
    assetName: "empty-session-subject",
    trackingLifecycleRevision: 1
  )
  let session = TrackingSessionSummary(
    id: TrackingSessionID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000F11")!),
    media: item,
    mode: mode,
    state: state,
    startDate: referenceDate.addingTimeInterval(-900),
    lifecycleRevision: lifecycleRevision,
    progressBasis: progressBasis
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
  return CancelFixtureContext(
    fixture: TrackerFixture(
      referenceDate: referenceDate,
      timeZoneIdentifier: "Asia/Dubai",
      libraryHome: LibraryHomeSnapshot(upNext: nil, lists: [], recentlyActive: [item]),
      enjoying: enjoying,
      logbook: LogbookSnapshot(sections: [], monthSummary: "", yearSummary: ""),
      canonicalLibraryItems: [item],
      canonicalTrackingSessions: [session]
    ),
    item: item,
    session: session,
    referenceDate: referenceDate
  )
}

private func cancelCommand(
  idSuffix: String,
  context: CancelFixtureContext
) -> CancelEmptyTrackingCommand {
  CancelEmptyTrackingCommand(
    id: cancelCommandID(idSuffix),
    sessionID: context.session.sessionID,
    sessionLifecycleBaseRevision: context.session.lifecycleRevision,
    progressBasis: context.session.progressBasis,
    occurredAt: context.referenceDate,
    source: .app
  )
}

private let cancelAlternateProgressDigest = ProgressProjectionDigest(
  rawValue: Data(repeating: 0x5A, count: 32)
)!

private func cancelCommandID(_ suffix: String) -> CommandID {
  CommandID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-\(suffix)")!)
}
