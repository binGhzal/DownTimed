import CoreData
import DownTimedApplication
import DownTimedDomain
import Foundation
import Testing

@testable import DownTimedCoreDataStore

struct CoreDataTrackerServiceContractTests {
  @Test func publicProjectionReadPreservesTaskCancellation() async throws {
    let location = try CoreDataServiceStoreLocation()
    defer { location.remove() }
    let store = try CoreDataTrackerStore.open(storeURL: location.storeURL)

    let cancelledRead = Task.detached {
      withUnsafeCurrentTask { task in
        task?.cancel()
      }
      return try await store.libraryHome()
    }

    await #expect(throws: CancellationError.self) {
      try await cancelledRead.value
    }
    try await store.close()
  }

  @Test func publicRootProjectionReadPreservesTaskCancellation() async throws {
    let location = try CoreDataServiceStoreLocation()
    defer { location.remove() }
    let store = try CoreDataTrackerStore.open(storeURL: location.storeURL)

    let cancelledRead = Task.detached {
      withUnsafeCurrentTask { task in
        task?.cancel()
      }
      return try await store.rootSnapshot()
    }

    await #expect(throws: CancellationError.self) {
      try await cancelledRead.value
    }
    try await store.close()
  }

  @Test func publicServiceCompletesTheReleaseOneTrackerWorkflow() async throws {
    let location = try CoreDataServiceStoreLocation()
    defer { location.remove() }
    let committedAt = Date(timeIntervalSince1970: 1_784_500_000.125)
    let timeZone = try #require(TimeZone(identifier: "Asia/Dubai"))
    let store = try CoreDataTrackerStore.open(
      storeURL: location.storeURL,
      now: { committedAt },
      timeZone: timeZone
    )
    let service: any TrackerServicing = store

    let capture = CaptureItemCommand(
      id: serviceCommandID("00000000A001"),
      title: "A Complete Evening",
      kind: .movie
    )
    let captureReceipt = try await service.capture(capture)
    let capturedItem = try #require(
      try await service.libraryItemDetail(id: captureReceipt.itemID)
    )
    #expect(capturedItem.item.title == capture.title)
    #expect(capturedItem.currentSession == nil)

    let start = StartTrackingCommand(
      id: serviceCommandID("00000000A002"),
      itemID: captureReceipt.itemID,
      itemTrackingLifecycleBaseRevision: 0,
      effectiveAt: committedAt.addingTimeInterval(-3_600)
    )
    let started = try await service.startTracking(start)
    #expect(started.itemTrackingLifecycleRevision == 1)

    let pause = PauseTrackingCommand(
      id: serviceCommandID("00000000A003"),
      sessionID: started.sessionID,
      sessionLifecycleBaseRevision: 0,
      progressBasis: .emptyV1,
      occurredAt: committedAt.addingTimeInterval(-1_800),
      source: .app
    )
    let paused = try await service.pauseTracking(pause)
    #expect(paused.session.state == .paused)
    #expect(paused.session.lifecycleRevision == 1)

    let resume = ResumeTrackingCommand(
      id: serviceCommandID("00000000A004"),
      sessionID: started.sessionID,
      sessionLifecycleBaseRevision: 1,
      progressBasis: .emptyV1,
      occurredAt: committedAt.addingTimeInterval(-900),
      source: .app
    )
    let resumed = try await service.resumeTracking(resume)
    #expect(resumed.session.state == .active)
    #expect(resumed.session.lifecycleRevision == 2)

    let localDate = try #require(LocalDate(year: 2026, month: 7, day: 16))
    let selectedTimeZone = try #require(TimeZoneID(rawValue: "Asia/Dubai"))
    let quickLog = QuickLogCommand(
      id: serviceCommandID("00000000A005"),
      itemID: captureReceipt.itemID,
      occurredOn: localDate,
      selectedIn: selectedTimeZone,
      source: .app
    )
    let logged = try await service.quickLog(quickLog)
    let entry = try #require(try await service.logEventDetail(id: logged.logEventID))
    #expect(entry.occurrence == .localDate(localDate, selectedIn: selectedTimeZone))

    let cancel = CancelEmptyTrackingCommand(
      id: serviceCommandID("00000000A006"),
      sessionID: started.sessionID,
      sessionLifecycleBaseRevision: 2,
      progressBasis: .emptyV1,
      occurredAt: committedAt,
      source: .app
    )
    let cancelled = try await service.cancelEmptyTracking(cancel)
    #expect(cancelled.session.state == .cancelled)
    #expect(cancelled.session.lifecycleRevision == 3)
    let root = try await service.rootSnapshot()
    #expect(root.enjoying.inProgress.isEmpty)
    #expect(root.enjoying.paused.isEmpty)
    #expect(root.logbook.sections.flatMap(\.entries) == [entry])
    #expect(
      root.library.recentlyActive.first { $0.itemID == captureReceipt.itemID }?
        .trackingLifecycleRevision == 1
    )
    #expect(try location.rowCount(entityName: "TrackerOperation") == 6)
    #expect(try location.rowCount(entityName: "SessionLifecycleEvent") == 4)

    try await store.close()
  }

  @Test func exactSuccessReceiptsReplayAcrossReopenWithoutConsultingTheClock() async throws {
    let location = try CoreDataServiceStoreLocation()
    defer { location.remove() }
    let committedAt = Date(timeIntervalSince1970: 1_784_500_100.25)
    let timeZone = try #require(TimeZone(secondsFromGMT: 0))
    let capture = CaptureItemCommand(
      id: serviceCommandID("00000000A011"),
      title: "Replayable",
      kind: .book
    )
    let start = StartTrackingCommand(
      id: serviceCommandID("00000000A012"),
      itemID: LibraryItemID(rawValue: capture.id.rawValue),
      itemTrackingLifecycleBaseRevision: 0,
      effectiveAt: committedAt.addingTimeInterval(-100)
    )
    let quickLog = QuickLogCommand(
      id: serviceCommandID("00000000A013"),
      itemID: start.itemID,
      legacyOccurredAt: committedAt.addingTimeInterval(-50),
      source: .app
    )
    let pause = PauseTrackingCommand(
      id: serviceCommandID("00000000A014"),
      sessionID: TrackingSessionID(rawValue: start.id.rawValue),
      sessionLifecycleBaseRevision: 0,
      progressBasis: .emptyV1,
      occurredAt: committedAt.addingTimeInterval(-40),
      source: .app
    )
    let resume = ResumeTrackingCommand(
      id: serviceCommandID("00000000A015"),
      sessionID: pause.sessionID,
      sessionLifecycleBaseRevision: 1,
      progressBasis: .emptyV1,
      occurredAt: committedAt.addingTimeInterval(-30),
      source: .app
    )
    let cancel = CancelEmptyTrackingCommand(
      id: serviceCommandID("00000000A016"),
      sessionID: pause.sessionID,
      sessionLifecycleBaseRevision: 2,
      progressBasis: .emptyV1,
      occurredAt: committedAt.addingTimeInterval(-20),
      source: .app
    )

    let originalCapture: CommandReceipt
    let originalStart: StartTrackingReceipt
    let originalQuickLog: QuickLogReceipt
    let originalPause: PauseTrackingReceipt
    let originalResume: ResumeTrackingReceipt
    let originalCancel: CancelEmptyTrackingReceipt
    do {
      let store = try CoreDataTrackerStore.open(
        storeURL: location.storeURL,
        now: { committedAt },
        timeZone: timeZone
      )
      originalCapture = try await store.capture(capture)
      originalStart = try await store.startTracking(start)
      originalQuickLog = try await store.quickLog(quickLog)
      originalPause = try await store.pauseTracking(pause)
      originalResume = try await store.resumeTracking(resume)
      originalCancel = try await store.cancelEmptyTracking(cancel)
      try await store.close()
    }

    let reopened = try CoreDataTrackerStore.open(
      storeURL: location.storeURL,
      now: { Date(timeIntervalSinceReferenceDate: .nan) },
      timeZone: timeZone
    )
    #expect(try await reopened.capture(capture) == originalCapture)
    #expect(try await reopened.startTracking(start) == originalStart)
    #expect(try await reopened.quickLog(quickLog) == originalQuickLog)
    #expect(try await reopened.pauseTracking(pause) == originalPause)
    #expect(try await reopened.resumeTracking(resume) == originalResume)
    #expect(try await reopened.cancelEmptyTracking(cancel) == originalCancel)
    try await reopened.close()
  }

  @Test func semanticFailureIsDurableAndReplaysItsOriginalRevisionEvidence() async throws {
    let location = try CoreDataServiceStoreLocation()
    defer { location.remove() }
    let committedAt = Date(timeIntervalSince1970: 1_784_500_200)
    let capture = CaptureItemCommand(
      id: serviceCommandID("00000000A021"),
      title: "Revision Bound",
      kind: .game
    )
    let itemID = LibraryItemID(rawValue: capture.id.rawValue)
    let stale = StartTrackingCommand(
      id: serviceCommandID("00000000A022"),
      itemID: itemID,
      itemTrackingLifecycleBaseRevision: 9,
      effectiveAt: committedAt
    )

    do {
      let store = try CoreDataTrackerStore.open(
        storeURL: location.storeURL,
        now: { committedAt }
      )
      _ = try await store.capture(capture)
      await #expect(
        throws: TrackerCommandError.staleItemTrackingLifecycleRevision(
          itemID: itemID,
          expected: 9,
          actual: 0
        )
      ) {
        try await store.startTracking(stale)
      }
      _ = try await store.startTracking(
        StartTrackingCommand(
          id: serviceCommandID("00000000A023"),
          itemID: itemID,
          itemTrackingLifecycleBaseRevision: 0,
          effectiveAt: committedAt
        )
      )
      try await store.close()
    }

    let reopened = try CoreDataTrackerStore.open(
      storeURL: location.storeURL,
      now: { committedAt.addingTimeInterval(10_000) }
    )
    await #expect(
      throws: TrackerCommandError.staleItemTrackingLifecycleRevision(
        itemID: itemID,
        expected: 9,
        actual: 0
      )
    ) {
      try await reopened.startTracking(stale)
    }
    #expect(try location.rowCount(entityName: "TrackerOperation") == 3)
    try await reopened.close()
  }

  @Test func localDateValidationUsesTheSelectionTimeZoneAndPersistsExactCivilDate() async throws {
    let location = try CoreDataServiceStoreLocation()
    defer { location.remove() }
    let committedAt = Date(timeIntervalSince1970: 1_772_971_200)  // 2026-03-08T12:00:00Z
    let losAngeles = try #require(TimeZoneID(rawValue: "America/Los_Angeles"))
    let selected = try #require(LocalDate(year: 2026, month: 3, day: 8))
    let future = try #require(LocalDate(year: 2026, month: 3, day: 9))
    let capture = CaptureItemCommand(
      id: serviceCommandID("00000000A031"),
      title: "Civil Time",
      kind: .podcast
    )
    let store = try CoreDataTrackerStore.open(
      storeURL: location.storeURL,
      now: { committedAt },
      timeZone: try #require(TimeZone(identifier: "Asia/Dubai"))
    )
    let itemID = try await store.capture(capture).itemID
    let allowed = QuickLogCommand(
      id: serviceCommandID("00000000A032"),
      itemID: itemID,
      occurredOn: selected,
      selectedIn: losAngeles,
      source: .app
    )
    let allowedReceipt = try await store.quickLog(allowed)
    let entry = try #require(try await store.logEventDetail(id: allowedReceipt.logEventID))
    #expect(entry.occurrence == .localDate(selected, selectedIn: losAngeles))

    let rejected = QuickLogCommand(
      id: serviceCommandID("00000000A033"),
      itemID: itemID,
      occurredOn: future,
      selectedIn: losAngeles,
      source: .app
    )
    await #expect(
      throws: TrackerCommandError.futureQuickLogDate(
        selected: future,
        latestAllowed: selected
      )
    ) {
      try await store.quickLog(rejected)
    }
    try await store.close()

    let later = try CoreDataTrackerStore.open(
      storeURL: location.storeURL,
      now: { committedAt.addingTimeInterval(172_800) },
      timeZone: try #require(TimeZone(identifier: "Asia/Dubai"))
    )
    await #expect(
      throws: TrackerCommandError.futureQuickLogDate(
        selected: future,
        latestAllowed: selected
      )
    ) {
      try await later.quickLog(rejected)
    }
    #expect(
      try await later.logEventDetail(id: allowedReceipt.logEventID)?.occurrence == entry.occurrence)
    try await later.close()
  }

  @Test func sessionRevisionAndProgressFailuresReplayAfterTheSessionAdvances() async throws {
    let location = try CoreDataServiceStoreLocation()
    defer { location.remove() }
    let committedAt = Date(timeIntervalSince1970: 1_784_500_250)
    let capture = CaptureItemCommand(
      id: serviceCommandID("00000000A071"),
      title: "Revision Evidence",
      kind: .book
    )
    let start = StartTrackingCommand(
      id: serviceCommandID("00000000A072"),
      itemID: LibraryItemID(rawValue: capture.id.rawValue),
      itemTrackingLifecycleBaseRevision: 0,
      effectiveAt: committedAt
    )
    let sessionID = TrackingSessionID(rawValue: start.id.rawValue)
    let staleLifecycle = PauseTrackingCommand(
      id: serviceCommandID("00000000A073"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 8,
      progressBasis: .emptyV1,
      occurredAt: committedAt,
      source: .app
    )
    let staleProgress = PauseTrackingCommand(
      id: serviceCommandID("00000000A074"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 0,
      progressBasis: ProgressProjectionBasis(revision: 7, digest: .emptyV1),
      occurredAt: committedAt,
      source: .app
    )
    let conflictingDigest = try #require(
      ProgressProjectionDigest(rawValue: Data(repeating: 0xA5, count: 32))
    )
    let progressConflict = PauseTrackingCommand(
      id: serviceCommandID("00000000A075"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 0,
      progressBasis: ProgressProjectionBasis(revision: 0, digest: conflictingDigest),
      occurredAt: committedAt,
      source: .app
    )
    let successful = PauseTrackingCommand(
      id: serviceCommandID("00000000A076"),
      sessionID: sessionID,
      sessionLifecycleBaseRevision: 0,
      progressBasis: .emptyV1,
      occurredAt: committedAt,
      source: .app
    )

    do {
      let store = try CoreDataTrackerStore.open(storeURL: location.storeURL, now: { committedAt })
      _ = try await store.capture(capture)
      _ = try await store.startTracking(start)
      await #expect(
        throws: TrackerCommandError.staleSessionLifecycleRevision(
          sessionID: sessionID,
          expected: 8,
          actual: 0
        )
      ) {
        try await store.pauseTracking(staleLifecycle)
      }
      await #expect(
        throws: TrackerCommandError.staleProgressProjectionRevision(
          sessionID: sessionID,
          expected: 7,
          actual: 0
        )
      ) {
        try await store.pauseTracking(staleProgress)
      }
      await #expect(
        throws: TrackerCommandError.progressProjectionConflict(
          sessionID: sessionID,
          expected: conflictingDigest,
          actual: .emptyV1
        )
      ) {
        try await store.pauseTracking(progressConflict)
      }
      _ = try await store.pauseTracking(successful)
      try await store.close()
    }

    let reopened = try CoreDataTrackerStore.open(
      storeURL: location.storeURL,
      now: { committedAt.addingTimeInterval(5_000) }
    )
    await #expect(
      throws: TrackerCommandError.staleSessionLifecycleRevision(
        sessionID: sessionID,
        expected: 8,
        actual: 0
      )
    ) {
      try await reopened.pauseTracking(staleLifecycle)
    }
    await #expect(
      throws: TrackerCommandError.staleProgressProjectionRevision(
        sessionID: sessionID,
        expected: 7,
        actual: 0
      )
    ) {
      try await reopened.pauseTracking(staleProgress)
    }
    await #expect(
      throws: TrackerCommandError.progressProjectionConflict(
        sessionID: sessionID,
        expected: conflictingDigest,
        actual: .emptyV1
      )
    ) {
      try await reopened.pauseTracking(progressConflict)
    }
    #expect(try location.rowCount(entityName: "TrackerOperation") == 6)
    #expect(try location.rowCount(entityName: "SessionLifecycleEvent") == 2)
    try await reopened.close()
  }

  @Test func concurrentStartsAcrossActorsCommitOneSessionAndOneDurableStaleFailure() async throws {
    let location = try CoreDataServiceStoreLocation()
    defer { location.remove() }
    let committedAt = Date(timeIntervalSince1970: 1_784_500_300)
    let capture = CaptureItemCommand(
      id: serviceCommandID("00000000A041"),
      title: "One Session",
      kind: .television
    )
    let seed = try CoreDataTrackerStore.open(storeURL: location.storeURL, now: { committedAt })
    let itemID = try await seed.capture(capture).itemID
    try await seed.close()

    let first = try CoreDataTrackerStore.open(storeURL: location.storeURL, now: { committedAt })
    let second = try CoreDataTrackerStore.open(storeURL: location.storeURL, now: { committedAt })
    let firstCommand = StartTrackingCommand(
      id: serviceCommandID("00000000A042"),
      itemID: itemID,
      itemTrackingLifecycleBaseRevision: 0,
      effectiveAt: committedAt
    )
    let secondCommand = StartTrackingCommand(
      id: serviceCommandID("00000000A043"),
      itemID: itemID,
      itemTrackingLifecycleBaseRevision: 0,
      effectiveAt: committedAt
    )

    async let firstAttempt = startAttempt(first, firstCommand)
    async let secondAttempt = startAttempt(second, secondCommand)
    let attempts = await [firstAttempt, secondAttempt]
    let successes = attempts.compactMap { try? $0.get() }
    let failures = attempts.compactMap { result -> TrackerCommandError? in
      guard case .failure(let error) = result else { return nil }
      return error as? TrackerCommandError
    }

    #expect(successes.count == 1)
    #expect(
      failures == [
        .staleItemTrackingLifecycleRevision(itemID: itemID, expected: 0, actual: 1)
      ]
    )
    #expect(try location.rowCount(entityName: "TrackingSession") == 1)
    #expect(try location.rowCount(entityName: "SessionLifecycleEvent") == 1)
    #expect(try location.rowCount(entityName: "TrackerOperation") == 3)
    try await first.close()
    try await second.close()
  }

  @Test func splitStartReadRefreshesItemRevisionBeforeChoosingFailure() async throws {
    let location = try CoreDataServiceStoreLocation()
    defer { location.remove() }
    let committedAt = Date(timeIntervalSince1970: 1_784_500_325)
    let capture = CaptureItemCommand(
      id: serviceCommandID("00000000A051"),
      title: "Retained Revision",
      kind: .television
    )
    let seed = try CoreDataTrackerStore.open(storeURL: location.storeURL, now: { committedAt })
    let itemID = try await seed.capture(capture).itemID
    try await seed.close()

    let model = try CoreDataTrackerModelAudit.loadCheckedInModel(version: .v2)
    let winnerStack = try CoreDataStoreStack.open(
      model: model,
      url: location.storeURL,
      readOnly: false
    )
    let loserStack = try CoreDataStoreStack.open(
      model: model,
      url: location.storeURL,
      readOnly: false
    )
    let winnerCommand = StartTrackingCommand(
      id: serviceCommandID("00000000A052"),
      itemID: itemID,
      itemTrackingLifecycleBaseRevision: 0,
      effectiveAt: committedAt
    )
    let loserCommand = StartTrackingCommand(
      id: serviceCommandID("00000000A053"),
      itemID: itemID,
      itemTrackingLifecycleBaseRevision: 0,
      effectiveAt: committedAt
    )
    let itemRevisionRead = DispatchSemaphore(value: 0)
    let resumeLoser = DispatchSemaphore(value: 0)

    async let loserOutcome = loserStack.context.perform {
      try CoreDataTrackerWriteRepository.startTracking(
        loserCommand,
        committedAt: committedAt,
        context: loserStack.context,
        itemRevisionDidRead: {
          itemRevisionRead.signal()
          resumeLoser.wait()
        }
      )
    }
    await withCheckedContinuation { continuation in
      DispatchQueue.global().async {
        itemRevisionRead.wait()
        continuation.resume()
      }
    }
    let winnerOutcome = try winnerStack.context.performAndWait {
      let outcome = try CoreDataTrackerWriteRepository.startTracking(
        winnerCommand,
        committedAt: committedAt,
        context: winnerStack.context
      )
      try winnerStack.context.save()
      return outcome
    }
    resumeLoser.signal()
    let resolvedLoserOutcome = try await loserOutcome

    guard case .success = winnerOutcome else {
      Issue.record("Expected the unblocked command to create the session.")
      return
    }
    #expect(
      resolvedLoserOutcome
        == .failure(
          .staleItemTrackingLifecycleRevision(itemID: itemID, expected: 0, actual: 1)
        )
    )
    #expect(try location.rowCount(entityName: "TrackingSession") == 1)
    #expect(try location.rowCount(entityName: "SessionLifecycleEvent") == 1)
    try winnerStack.close()
    try loserStack.close()
  }

  @Test func optimisticRetryResamplesCommitTimeAndExactReplaySkipsTheClock() async throws {
    let location = try CoreDataServiceStoreLocation()
    defer { location.remove() }
    let seedDate = Date(timeIntervalSince1970: 1_784_500_350)
    let capture = CaptureItemCommand(
      id: serviceCommandID("00000000A081"),
      title: "Retry Time",
      kind: .television
    )
    let seed = try CoreDataTrackerStore.open(storeURL: location.storeURL, now: { seedDate })
    let itemID = try await seed.capture(capture).itemID
    try await seed.close()

    let firstAttemptDate = seedDate.addingTimeInterval(100)
    let secondAttemptDate = seedDate.addingTimeInterval(200)
    let firstClock = AdvancingServiceClock(first: firstAttemptDate, step: 10)
    let secondClock = AdvancingServiceClock(first: secondAttemptDate, step: 10)
    let firstAttemptBarrier = ServiceSaveAttemptBarrier(parties: 2)
    let firstCommand = StartTrackingCommand(
      id: serviceCommandID("00000000A082"),
      itemID: itemID,
      itemTrackingLifecycleBaseRevision: 0,
      effectiveAt: seedDate
    )
    let secondCommand = StartTrackingCommand(
      id: serviceCommandID("00000000A083"),
      itemID: itemID,
      itemTrackingLifecycleBaseRevision: 0,
      effectiveAt: seedDate
    )
    let first = try CoreDataTrackerStore.open(
      storeURL: location.storeURL,
      now: { firstClock.read() },
      optimisticAttemptWillSave: { _, attempt in
        if attempt == 0 { firstAttemptBarrier.arriveAndWait() }
      }
    )
    let second = try CoreDataTrackerStore.open(
      storeURL: location.storeURL,
      now: { secondClock.read() },
      optimisticAttemptWillSave: { _, attempt in
        if attempt == 0 { firstAttemptBarrier.arriveAndWait() }
      }
    )

    async let firstAttempt = startAttempt(first, firstCommand)
    async let secondAttempt = startAttempt(second, secondCommand)
    let attempts = await [firstAttempt, secondAttempt]
    let commands = [firstCommand, secondCommand]
    let clocks = [firstClock, secondClock]
    let losingIndex = try #require(
      attempts.indices.first { index in
        guard case .failure(let error) = attempts[index] else { return false }
        return error as? TrackerCommandError
          == .staleItemTrackingLifecycleRevision(itemID: itemID, expected: 0, actual: 1)
      }
    )
    let winningIndex = losingIndex == 0 ? 1 : 0

    #expect(try attempts[winningIndex].get().itemTrackingLifecycleRevision == 1)
    #expect(clocks[losingIndex].readCount == 2)
    #expect(clocks[winningIndex].readCount == 1)
    #expect(
      try location.operationRecordedAt(id: commands[losingIndex].id.rawValue)
        == clocks[losingIndex].date(forRead: 1)
    )
    #expect(
      try location.operationRecordedAt(id: commands[losingIndex].id.rawValue)
        != clocks[losingIndex].date(forRead: 0)
    )
    try await first.close()
    try await second.close()

    let replayClock = AdvancingServiceClock(
      first: Date(timeIntervalSinceReferenceDate: .nan),
      step: 1
    )
    let reopened = try CoreDataTrackerStore.open(
      storeURL: location.storeURL,
      now: { replayClock.read() }
    )
    await #expect(
      throws: TrackerCommandError.staleItemTrackingLifecycleRevision(
        itemID: itemID,
        expected: 0,
        actual: 1
      )
    ) {
      try await reopened.startTracking(commands[losingIndex])
    }
    #expect(replayClock.readCount == 0)
    try await reopened.close()
  }

  @Test func quickLogSuccessReplaysAfterItsLibraryItemIsLegitimatelyPurged() async throws {
    let location = try CoreDataServiceStoreLocation()
    defer { location.remove() }
    let committedAt = Date(timeIntervalSince1970: 1_784_500_360)
    let capture = CaptureItemCommand(
      id: serviceCommandID("00000000A091"),
      title: "Retained History",
      kind: .movie
    )
    let quickLog = QuickLogCommand(
      id: serviceCommandID("00000000A092"),
      itemID: LibraryItemID(rawValue: capture.id.rawValue),
      legacyOccurredAt: committedAt.addingTimeInterval(-60),
      source: .app
    )
    let originalReceipt: QuickLogReceipt
    do {
      let store = try CoreDataTrackerStore.open(
        storeURL: location.storeURL,
        now: { committedAt }
      )
      _ = try await store.capture(capture)
      originalReceipt = try await store.quickLog(quickLog)
      try await store.close()
    }

    try location.deleteLibraryItem(id: capture.id.rawValue)
    #expect(try location.rowCount(entityName: "LibraryItem") == 0)
    #expect(try location.rowCount(entityName: "LogEvent") == 1)
    #expect(try location.rowCount(entityName: "TrackerOperation") == 2)

    let replayClock = AdvancingServiceClock(
      first: Date(timeIntervalSinceReferenceDate: .nan),
      step: 1
    )
    let reopened = try CoreDataTrackerStore.open(
      storeURL: location.storeURL,
      now: { replayClock.read() }
    )
    #expect(try await reopened.quickLog(quickLog) == originalReceipt)
    #expect(replayClock.readCount == 0)
    try await reopened.close()
  }

  @Test func captureEnvelopeDistinguishesKnownKindConflictFromUnknownKindCorruption()
    async throws
  {
    let location = try CoreDataServiceStoreLocation()
    defer { location.remove() }
    let committedAt = Date(timeIntervalSince1970: 1_784_500_370)
    let capture = CaptureItemCommand(
      id: serviceCommandID("00000000A0A1"),
      title: "Capture Kind Sentinel",
      kind: .book
    )
    do {
      let store = try CoreDataTrackerStore.open(
        storeURL: location.storeURL,
        now: { committedAt }
      )
      _ = try await store.capture(capture)
      try await store.close()
    }

    try location.replaceOperationKind(
      id: capture.id.rawValue,
      with: CoreDataTrackerOperationKind.quickLog.rawValue
    )
    do {
      let reopened = try CoreDataTrackerStore.open(
        storeURL: location.storeURL,
        now: { committedAt }
      )
      await #expect(throws: TrackerCommandError.idempotencyConflict(capture.id)) {
        try await reopened.capture(capture)
      }
      try await reopened.close()
    }

    try location.replaceOperationKind(id: capture.id.rawValue, with: "unknownOperationKind")
    let corrupt = try CoreDataTrackerStore.open(
      storeURL: location.storeURL,
      now: { committedAt }
    )
    await #expect(throws: CoreDataTrackerStoreError.corruptStore) {
      try await corrupt.capture(capture)
    }
    try await corrupt.close()
  }

  @Test func genericEnvelopeDistinguishesKnownKindConflictFromUnknownKindCorruption()
    async throws
  {
    let location = try CoreDataServiceStoreLocation()
    defer { location.remove() }
    let committedAt = Date(timeIntervalSince1970: 1_784_500_380)
    let capture = CaptureItemCommand(
      id: serviceCommandID("00000000A0B1"),
      title: "Generic Kind Sentinel",
      kind: .album
    )
    let quickLog = QuickLogCommand(
      id: serviceCommandID("00000000A0B2"),
      itemID: LibraryItemID(rawValue: capture.id.rawValue),
      legacyOccurredAt: committedAt,
      source: .app
    )
    do {
      let store = try CoreDataTrackerStore.open(
        storeURL: location.storeURL,
        now: { committedAt }
      )
      _ = try await store.capture(capture)
      _ = try await store.quickLog(quickLog)
      try await store.close()
    }

    try location.replaceOperationKind(
      id: quickLog.id.rawValue,
      with: CoreDataTrackerOperationKind.startTracking.rawValue
    )
    do {
      let reopened = try CoreDataTrackerStore.open(
        storeURL: location.storeURL,
        now: { committedAt }
      )
      await #expect(throws: TrackerCommandError.idempotencyConflict(quickLog.id)) {
        try await reopened.quickLog(quickLog)
      }
      try await reopened.close()
    }

    try location.replaceOperationKind(id: quickLog.id.rawValue, with: "unknownOperationKind")
    let corrupt = try CoreDataTrackerStore.open(
      storeURL: location.storeURL,
      now: { committedAt }
    )
    await #expect(throws: CoreDataTrackerStoreError.corruptStore) {
      try await corrupt.quickLog(quickLog)
    }
    try await corrupt.close()
  }

  @Test func corruptProgressStateFailsClosedWithoutRecordingTheRejectedCommand() async throws {
    let location = try CoreDataServiceStoreLocation()
    defer { location.remove() }
    let committedAt = Date(timeIntervalSince1970: 1_784_500_400)
    let capture = CaptureItemCommand(
      id: serviceCommandID("00000000A051"),
      title: "Corruption Sentinel",
      kind: .audiobook
    )
    let start = StartTrackingCommand(
      id: serviceCommandID("00000000A052"),
      itemID: LibraryItemID(rawValue: capture.id.rawValue),
      itemTrackingLifecycleBaseRevision: 0,
      effectiveAt: committedAt
    )
    do {
      let store = try CoreDataTrackerStore.open(storeURL: location.storeURL, now: { committedAt })
      _ = try await store.capture(capture)
      _ = try await store.startTracking(start)
      try await store.close()
    }
    try location.replaceSessionDigest(
      id: start.id.rawValue,
      with: Data([0x00, 0x01])
    )

    let reopened = try CoreDataTrackerStore.open(storeURL: location.storeURL, now: { committedAt })
    let pause = PauseTrackingCommand(
      id: serviceCommandID("00000000A053"),
      sessionID: TrackingSessionID(rawValue: start.id.rawValue),
      sessionLifecycleBaseRevision: 0,
      progressBasis: .emptyV1,
      occurredAt: committedAt,
      source: .app
    )
    await #expect(throws: CoreDataTrackerStoreError.corruptStore) {
      try await reopened.pauseTracking(pause)
    }
    #expect(try location.rowCount(entityName: "TrackerOperation") == 2)
    #expect(try location.rowCount(entityName: "SessionLifecycleEvent") == 1)
    try await reopened.close()
  }

  @Test func nonFiniteCommandTimestampsNeverCreateOperations() async throws {
    let location = try CoreDataServiceStoreLocation()
    defer { location.remove() }
    let committedAt = Date(timeIntervalSince1970: 1_784_500_500)
    let capture = CaptureItemCommand(
      id: serviceCommandID("00000000A061"),
      title: "Finite Only",
      kind: .album
    )
    let store = try CoreDataTrackerStore.open(storeURL: location.storeURL, now: { committedAt })
    let itemID = try await store.capture(capture).itemID
    let invalid = StartTrackingCommand(
      id: serviceCommandID("00000000A062"),
      itemID: itemID,
      itemTrackingLifecycleBaseRevision: 0,
      effectiveAt: Date(timeIntervalSinceReferenceDate: .infinity)
    )
    await #expect(throws: TrackerCommandError.nonFiniteTimestamp(invalid.id)) {
      try await store.startTracking(invalid)
    }
    #expect(try location.rowCount(entityName: "TrackerOperation") == 1)
    #expect(try location.rowCount(entityName: "TrackingSession") == 0)
    try await store.close()
  }
}

private func startAttempt(
  _ store: CoreDataTrackerStore,
  _ command: StartTrackingCommand
) async -> Result<StartTrackingReceipt, any Error> {
  do {
    return .success(try await store.startTracking(command))
  } catch {
    return .failure(error)
  }
}

private final class CoreDataServiceStoreLocation: @unchecked Sendable {
  let directory: URL
  let storeURL: URL

  init() throws {
    directory = URL(filePath: "/private/tmp", directoryHint: .isDirectory)
      .appending(
        path: "DownTimedCoreDataServiceTests-\(UUID().uuidString)",
        directoryHint: .isDirectory
      )
    storeURL = directory.appending(path: "DownTimed.sqlite")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
  }

  func rowCount(entityName: String) throws -> Int {
    let model = try CoreDataTrackerModelAudit.loadCheckedInModel()
    let stack = try CoreDataStoreStack.open(model: model, url: storeURL, readOnly: true)
    defer { try? stack.close() }
    return try stack.context.performAndWait {
      try stack.context.count(
        for: NSFetchRequest<NSFetchRequestResult>(entityName: entityName)
      )
    }
  }

  func replaceSessionDigest(id: UUID, with digest: Data) throws {
    let model = try CoreDataTrackerModelAudit.loadCheckedInModel()
    let stack = try CoreDataStoreStack.open(model: model, url: storeURL, readOnly: false)
    defer { try? stack.close() }
    try stack.context.performAndWait {
      let request = NSFetchRequest<NSManagedObject>(entityName: "TrackingSession")
      request.predicate = NSPredicate(format: "id == %@", id as NSUUID)
      request.fetchLimit = 2
      let rows = try stack.context.fetch(request)
      guard rows.count == 1, let row = rows.first else {
        throw CoreDataTrackerStoreError.corruptStore
      }
      row.setValue(digest, forKey: "progressProjectionDigest")
      try stack.context.save()
    }
  }

  func operationRecordedAt(id: UUID) throws -> Date {
    let model = try CoreDataTrackerModelAudit.loadCheckedInModel()
    let stack = try CoreDataStoreStack.open(model: model, url: storeURL, readOnly: true)
    defer { try? stack.close() }
    return try stack.context.performAndWait {
      let row = try uniqueRow(entityName: "TrackerOperation", id: id, context: stack.context)
      guard let recordedAt = row.value(forKey: "recordedAt") as? Date,
        recordedAt.timeIntervalSinceReferenceDate.isFinite
      else {
        throw CoreDataTrackerStoreError.corruptStore
      }
      return recordedAt
    }
  }

  func replaceOperationKind(id: UUID, with kind: String) throws {
    let model = try CoreDataTrackerModelAudit.loadCheckedInModel()
    let stack = try CoreDataStoreStack.open(model: model, url: storeURL, readOnly: false)
    defer { try? stack.close() }
    try stack.context.performAndWait {
      let row = try uniqueRow(entityName: "TrackerOperation", id: id, context: stack.context)
      row.setValue(kind, forKey: "kind")
      try stack.context.save()
    }
  }

  func deleteLibraryItem(id: UUID) throws {
    let model = try CoreDataTrackerModelAudit.loadCheckedInModel()
    let stack = try CoreDataStoreStack.open(model: model, url: storeURL, readOnly: false)
    defer { try? stack.close() }
    try stack.context.performAndWait {
      let row = try uniqueRow(entityName: "LibraryItem", id: id, context: stack.context)
      stack.context.delete(row)
      try stack.context.save()
    }
  }

  private func uniqueRow(
    entityName: String,
    id: UUID,
    context: NSManagedObjectContext
  ) throws -> NSManagedObject {
    let request = NSFetchRequest<NSManagedObject>(entityName: entityName)
    request.predicate = NSPredicate(format: "id == %@", id as NSUUID)
    request.fetchLimit = 2
    let rows = try context.fetch(request)
    guard rows.count == 1, let row = rows.first else {
      throw CoreDataTrackerStoreError.corruptStore
    }
    return row
  }

  func remove() {
    try? FileManager.default.removeItem(at: directory)
  }
}

private func serviceCommandID(_ suffix: String) -> CommandID {
  CommandID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-\(suffix)")!)
}

private final class AdvancingServiceClock: @unchecked Sendable {
  private let lock = NSLock()
  private let first: Date
  private let step: TimeInterval
  private var reads = 0

  init(first: Date, step: TimeInterval) {
    self.first = first
    self.step = step
  }

  var readCount: Int {
    lock.lock()
    defer { lock.unlock() }
    return reads
  }

  func date(forRead index: Int) -> Date {
    first.addingTimeInterval(Double(index) * step)
  }

  func read() -> Date {
    lock.lock()
    let index = reads
    reads += 1
    lock.unlock()
    return date(forRead: index)
  }
}

private final class ServiceSaveAttemptBarrier: @unchecked Sendable {
  private let condition = NSCondition()
  private let parties: Int
  private var arrivals = 0

  init(parties: Int) {
    self.parties = parties
  }

  func arriveAndWait() {
    condition.lock()
    arrivals += 1
    if arrivals == parties {
      condition.broadcast()
    } else {
      while arrivals < parties {
        condition.wait()
      }
    }
    condition.unlock()
  }
}
