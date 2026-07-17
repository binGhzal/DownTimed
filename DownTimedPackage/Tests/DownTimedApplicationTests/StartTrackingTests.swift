import DownTimedDomain
import DownTimedTestSupport
import Foundation
import Testing

@testable import DownTimedApplication

@Test func captureThenCheckedStartProjectsOneStableItemIntoLibraryAndEnjoying() async throws {
  let service = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let capture = CaptureItemCommand(
    id: commandID("000000000911"),
    title: "A Quiet Orbit",
    kind: .movie
  )
  let captureReceipt = try await service.capture(capture)
  let capturedItem = try #require(
    try await service.libraryHome().recentlyActive.first {
      $0.itemID == captureReceipt.itemID
    })
  #expect(capturedItem.trackingLifecycleRevision == 0)

  let effectiveAt = Date(timeIntervalSince1970: 1_783_958_400)
  let command = StartTrackingCommand(
    id: commandID("000000000912"),
    itemID: captureReceipt.itemID,
    itemTrackingLifecycleBaseRevision: capturedItem.trackingLifecycleRevision,
    effectiveAt: effectiveAt
  )

  let receipt = try await service.startTracking(command)
  let libraryItem = try #require(
    try await service.libraryHome().recentlyActive.first {
      $0.itemID == captureReceipt.itemID
    })
  let session = try #require(
    try await service.enjoying().inProgress.first {
      $0.itemID == captureReceipt.itemID
    })

  #expect(receipt.command == command)
  #expect(receipt.item == libraryItem)
  #expect(receipt.sessionID.rawValue == command.id.rawValue)
  #expect(receipt.committedAt == PreviewFixture.canonical.referenceDate)
  #expect(receipt.itemTrackingLifecycleRevision == 1)
  #expect(libraryItem.itemID == session.media.itemID)
  #expect(libraryItem.trackingLifecycleRevision == 1)
  #expect(session.sessionID == receipt.sessionID)
  #expect(session.mode == .justEnjoying)
  #expect(session.state == .active)
  #expect(session.startDate == effectiveAt)
  #expect(session.lifecycleRevision == 0)
  #expect(session.media.progressFraction == nil)
}

@Test func exactStartRetryReplaysReceiptWithoutMutation() async throws {
  let service = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let captureReceipt = try await service.capture(
    CaptureItemCommand(
      id: commandID("000000000921"),
      title: "Tideglass",
      kind: .book
    ))
  let command = StartTrackingCommand(
    id: commandID("000000000922"),
    itemID: captureReceipt.itemID,
    itemTrackingLifecycleBaseRevision: 0,
    effectiveAt: Date(timeIntervalSince1970: 1_783_958_460)
  )

  let first = try await service.startTracking(command)
  let libraryAfterFirst = try await service.libraryHome()
  let enjoyingAfterFirst = try await service.enjoying()
  let second = try await service.startTracking(command)

  #expect(second == first)
  #expect(try await service.libraryHome() == libraryAfterFirst)
  #expect(try await service.enjoying() == enjoyingAfterFirst)
  #expect(
    enjoyingAfterFirst.inProgress.filter { $0.itemID == captureReceipt.itemID }.count == 1)
  #expect(
    libraryAfterFirst.recentlyActive.first {
      $0.itemID == captureReceipt.itemID
    }?.trackingLifecycleRevision == 1)
}

@Test func distinctStartWhileActiveReportsTheSessionWithoutMutation() async throws {
  let service = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let captureReceipt = try await service.capture(
    CaptureItemCommand(
      id: commandID("000000000931"),
      title: "Lichen Radio",
      kind: .podcast
    ))
  let firstReceipt = try await service.startTracking(
    StartTrackingCommand(
      id: commandID("000000000932"),
      itemID: captureReceipt.itemID,
      itemTrackingLifecycleBaseRevision: 0,
      effectiveAt: Date(timeIntervalSince1970: 1_783_958_520)
    ))
  let libraryBeforeConflict = try await service.libraryHome()
  let enjoyingBeforeConflict = try await service.enjoying()
  let distinctCommand = StartTrackingCommand(
    id: commandID("000000000933"),
    itemID: captureReceipt.itemID,
    itemTrackingLifecycleBaseRevision: 1,
    effectiveAt: Date(timeIntervalSince1970: 1_783_958_580)
  )

  await #expect(throws: TrackerCommandError.activeSessionExists(firstReceipt.sessionID)) {
    try await service.startTracking(distinctCommand)
  }
  #expect(try await service.libraryHome() == libraryBeforeConflict)
  #expect(try await service.enjoying() == enjoyingBeforeConflict)
}

@Test func distinctStartRejectsCanonicalActiveSessionOutsideEnjoyingProjection() async throws {
  let itemID = LibraryItemID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000934")!)
  let item = MediaSummary(
    id: itemID,
    title: "Hidden Current Session",
    subtitle: "Just Enjoying",
    detail: "Started",
    kind: .movie,
    progressFraction: nil,
    assetName: "hidden-current-session",
    trackingLifecycleRevision: 1
  )
  let existingSession = TrackingSessionSummary(
    id: TrackingSessionID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000935")!),
    media: item,
    mode: .justEnjoying,
    state: .active,
    startDate: Date(timeIntervalSince1970: 1_783_958_525),
    lifecycleRevision: 0
  )
  let fixture = TrackerFixture(
    referenceDate: Date(timeIntervalSince1970: 1_783_958_530),
    timeZoneIdentifier: "Asia/Dubai",
    libraryHome: LibraryHomeSnapshot(upNext: nil, lists: [], recentlyActive: []),
    enjoying: EnjoyingSnapshot(continueItem: nil, inProgress: [], paused: []),
    logbook: LogbookSnapshot(sections: [], monthSummary: "", yearSummary: ""),
    canonicalLibraryItems: [item],
    canonicalTrackingSessions: [existingSession]
  )
  let service = InMemoryTrackerService(fixture: fixture)
  let command = StartTrackingCommand(
    id: commandID("000000000936"),
    itemID: itemID,
    itemTrackingLifecycleBaseRevision: 1,
    effectiveAt: Date(timeIntervalSince1970: 1_783_958_535)
  )

  await #expect(throws: TrackerCommandError.activeSessionExists(existingSession.sessionID)) {
    try await service.startTracking(command)
  }
  #expect(try await service.enjoying().inProgress.isEmpty)
  #expect(try await service.trackingSessionDetail(id: existingSession.sessionID) == existingSession)
}

@Test func staleItemBaseLeavesLibraryAndEnjoyingUnchanged() async throws {
  let service = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let captureReceipt = try await service.capture(
    CaptureItemCommand(
      id: commandID("000000000941"),
      title: "Borrowed Weather",
      kind: .album
    ))
  let libraryBeforeStart = try await service.libraryHome()
  let enjoyingBeforeStart = try await service.enjoying()
  let command = StartTrackingCommand(
    id: commandID("000000000942"),
    itemID: captureReceipt.itemID,
    itemTrackingLifecycleBaseRevision: 7,
    effectiveAt: Date(timeIntervalSince1970: 1_783_958_640)
  )

  await #expect(
    throws: TrackerCommandError.staleItemTrackingLifecycleRevision(
      itemID: captureReceipt.itemID,
      expected: 7,
      actual: 0
    )
  ) {
    try await service.startTracking(command)
  }
  #expect(try await service.libraryHome() == libraryBeforeStart)
  #expect(try await service.enjoying() == enjoyingBeforeStart)
}

@Test func missingItemStartLeavesLibraryAndEnjoyingUnchanged() async throws {
  let service = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let missingItemID = LibraryItemID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000951")!)
  let libraryBeforeStart = try await service.libraryHome()
  let enjoyingBeforeStart = try await service.enjoying()
  let command = StartTrackingCommand(
    id: commandID("000000000952"),
    itemID: missingItemID,
    itemTrackingLifecycleBaseRevision: 0,
    effectiveAt: Date(timeIntervalSince1970: 1_783_958_700)
  )

  await #expect(throws: TrackerCommandError.itemNotFound(missingItemID)) {
    try await service.startTracking(command)
  }
  #expect(try await service.libraryHome() == libraryBeforeStart)
  #expect(try await service.enjoying() == enjoyingBeforeStart)
}

@Test func oneCommandIDCannotBeReusedBetweenCaptureAndStart() async throws {
  let service = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let sharedCommandID = commandID("000000000961")
  let captureReceipt = try await service.capture(
    CaptureItemCommand(
      id: sharedCommandID,
      title: "Red Meridian",
      kind: .game
    ))
  let libraryBeforeStart = try await service.libraryHome()
  let enjoyingBeforeStart = try await service.enjoying()
  let command = StartTrackingCommand(
    id: sharedCommandID,
    itemID: captureReceipt.itemID,
    itemTrackingLifecycleBaseRevision: 0,
    effectiveAt: Date(timeIntervalSince1970: 1_783_958_760)
  )

  await #expect(throws: TrackerCommandError.idempotencyConflict(sharedCommandID)) {
    try await service.startTracking(command)
  }
  #expect(try await service.libraryHome() == libraryBeforeStart)
  #expect(try await service.enjoying() == enjoyingBeforeStart)
}

@Test func failedStartReservesItsCommandIdentityAndOriginalOutcome() async throws {
  let service = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let failedCommandID = commandID("000000000971")
  let futureItemCommandID = commandID("000000000972")
  let futureItemID = LibraryItemID(rawValue: futureItemCommandID.rawValue)
  let failedCommand = StartTrackingCommand(
    id: failedCommandID,
    itemID: futureItemID,
    itemTrackingLifecycleBaseRevision: 0,
    effectiveAt: Date(timeIntervalSince1970: 1_783_958_820)
  )

  await #expect(throws: TrackerCommandError.itemNotFound(futureItemID)) {
    try await service.startTracking(failedCommand)
  }
  let captureReceipt = try await service.capture(
    CaptureItemCommand(
      id: futureItemCommandID,
      title: "After the Failed Start",
      kind: .book
    ))
  #expect(captureReceipt.itemID == futureItemID)

  await #expect(throws: TrackerCommandError.itemNotFound(futureItemID)) {
    try await service.startTracking(failedCommand)
  }
  await #expect(throws: TrackerCommandError.idempotencyConflict(failedCommandID)) {
    try await service.startTracking(
      StartTrackingCommand(
        id: failedCommandID,
        itemID: futureItemID,
        itemTrackingLifecycleBaseRevision: 0,
        effectiveAt: Date(timeIntervalSince1970: 1_783_958_880)
      ))
  }
  await #expect(throws: TrackerCommandError.idempotencyConflict(failedCommandID)) {
    try await service.capture(
      CaptureItemCommand(
        id: failedCommandID,
        title: "Reused Across Command Types",
        kind: .movie
      ))
  }
  #expect(
    try await service.enjoying().inProgress.contains {
      $0.itemID == futureItemID
    } == false)
}

@Test func justEnjoyingRemovesExistingNumericProgressPresentation() async throws {
  let base = PreviewFixture.canonical
  let itemID = LibraryItemID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000981")!)
  let item = MediaSummary(
    id: itemID,
    title: "Measured Before Starting",
    subtitle: "6 of 11 tracks",
    detail: "55 percent",
    kind: .album,
    progressFraction: 6.0 / 11.0,
    assetName: "measured-before-starting"
  )
  let fixture = TrackerFixture(
    referenceDate: base.referenceDate,
    timeZoneIdentifier: base.timeZoneIdentifier,
    libraryHome: LibraryHomeSnapshot(
      upNext: base.libraryHome.upNext,
      lists: base.libraryHome.lists,
      recentlyActive: base.libraryHome.recentlyActive + [item]
    ),
    enjoying: base.enjoying,
    logbook: base.logbook
  )
  let service = InMemoryTrackerService(fixture: fixture)

  _ = try await service.startTracking(
    StartTrackingCommand(
      id: commandID("000000000982"),
      itemID: itemID,
      itemTrackingLifecycleBaseRevision: 0,
      effectiveAt: base.referenceDate
    ))
  let session = try #require(
    try await service.enjoying().inProgress.first { $0.itemID == itemID })

  #expect(session.media.progressFraction == nil)
  #expect(session.media.subtitle == "Just Enjoying")
  #expect(session.media.detail == "Started")
}

@Test func startTrackingAllowsTheLastSafeItemRevisionIncrement() async throws {
  let context = startRevisionBoundaryFixture(revision: Int.max - 1)
  let service = InMemoryTrackerService(fixture: context.fixture)

  let receipt = try await service.startTracking(
    StartTrackingCommand(
      id: commandID("000000000991"),
      itemID: context.item.itemID,
      itemTrackingLifecycleBaseRevision: Int.max - 1,
      effectiveAt: context.fixture.referenceDate
    ))

  #expect(receipt.itemTrackingLifecycleRevision == Int.max)
  #expect(receipt.item.trackingLifecycleRevision == Int.max)
}

@Test func startTrackingFailsClosedWhenItemRevisionCannotAdvance() async throws {
  let context = startRevisionBoundaryFixture(revision: Int.max)
  let service = InMemoryTrackerService(fixture: context.fixture)

  await #expect(throws: InMemoryTrackerServiceError.corruptFixture) {
    try await service.startTracking(
      StartTrackingCommand(
        id: commandID("000000000992"),
        itemID: context.item.itemID,
        itemTrackingLifecycleBaseRevision: Int.max,
        effectiveAt: context.fixture.referenceDate
      ))
  }

  #expect(try await service.libraryItemDetail(id: context.item.itemID)?.item == context.item)
  #expect(try await service.enjoying().inProgress.isEmpty)
}

private func startRevisionBoundaryFixture(
  revision: Int
) -> (fixture: TrackerFixture, item: MediaSummary) {
  let referenceDate = Date(timeIntervalSince1970: 1_783_959_000)
  let item = MediaSummary(
    id: LibraryItemID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000990")!),
    title: "Revision Boundary",
    subtitle: "Added locally",
    detail: "Not started",
    kind: .book,
    progressFraction: nil,
    assetName: "revision-boundary",
    trackingLifecycleRevision: revision
  )
  return (
    TrackerFixture(
      referenceDate: referenceDate,
      timeZoneIdentifier: "Asia/Dubai",
      libraryHome: LibraryHomeSnapshot(
        upNext: nil,
        lists: [],
        recentlyActive: [item]
      ),
      enjoying: EnjoyingSnapshot(continueItem: nil, inProgress: [], paused: []),
      logbook: LogbookSnapshot(sections: [], monthSummary: "", yearSummary: ""),
      canonicalLibraryItems: [item]
    ),
    item
  )
}

private func commandID(_ suffix: String) -> CommandID {
  CommandID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-\(suffix)")!)
}
