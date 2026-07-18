import DownTimedApplication
import DownTimedDomain
import Foundation
import SwiftData
import Testing

@testable import DownTimedStore

@Suite(.serialized)
struct SwiftDataTrackerStoreTests {
  @Test func opensAnEmptyLocalStoreWithAutosaveDisabled() async throws {
    let configuration = SwiftDataTrackerStoreConfiguration(
      storage: .inMemory,
      timeZone: TimeZone(secondsFromGMT: 0)!,
      now: { Date(timeIntervalSince1970: 1_784_092_800) }
    )

    let store = try await SwiftDataTrackerStore.open(configuration: configuration)

    #expect(try await store.libraryHome().recentlyActive.isEmpty)
    #expect(await store.persistenceDiagnostics().autosaveEnabled == false)
  }

  @Test func rootSnapshotReturnsOneModelActorGeneration() async throws {
    let now = Date(timeIntervalSince1970: 1_784_092_825)
    let store = try await SwiftDataTrackerStore.open(
      configuration: SwiftDataTrackerStoreConfiguration(
        storage: .inMemory,
        timeZone: TimeZone(secondsFromGMT: 0)!,
        now: { now }
      )
    )
    let capture = try await store.capture(
      CaptureItemCommand(
        id: commandID("000000000AE1"),
        title: "One Model Actor Turn",
        kind: .book
      )
    )
    _ = try await store.startTracking(
      StartTrackingCommand(
        id: commandID("000000000AE2"),
        itemID: capture.itemID,
        itemTrackingLifecycleBaseRevision: 0,
        effectiveAt: now
      )
    )
    _ = try await store.quickLog(
      QuickLogCommand(
        id: commandID("000000000AE3"),
        itemID: capture.itemID,
        legacyOccurredAt: now,
        source: .app
      )
    )

    let root = try await store.rootSnapshot()

    #expect(root.library == (try await store.libraryHome()))
    #expect(root.enjoying == (try await store.enjoying()))
    #expect(root.logbook == (try await store.logbook()))
    #expect(root.library.recentlyActive.first?.trackingLifecycleRevision == 1)
    #expect(root.enjoying.inProgress.first?.itemID == capture.itemID)
    #expect(root.logbook.sections.flatMap(\.entries).first?.itemID == capture.itemID)
  }

  @Test func nonFiniteClockRejectsDateDependentOperationsWithoutMutation() async throws {
    for interval in [Double.infinity, -Double.infinity, Double.nan] {
      let store = try await SwiftDataTrackerStore.open(
        configuration: SwiftDataTrackerStoreConfiguration(
          storage: .inMemory,
          timeZone: TimeZone(secondsFromGMT: 0)!,
          now: { Date(timeIntervalSinceReferenceDate: interval) }
        )
      )

      await #expect(throws: SwiftDataTrackerStoreError.invalidConfiguration) {
        try await store.capture(
          CaptureItemCommand(
            id: CommandID(),
            title: "Never Persisted",
            kind: .book
          )
        )
      }
      await #expect(throws: SwiftDataTrackerStoreError.invalidConfiguration) {
        try await store.logbook()
      }
      #expect(try await store.persistenceRowCounts() == .zero)
    }
  }

  @Test func allCommandOwnedTimestampsRejectNonFiniteValuesBeforeMutation() async throws {
    let now = Date(timeIntervalSince1970: 1_784_092_850)
    let store = try await SwiftDataTrackerStore.open(
      configuration: SwiftDataTrackerStoreConfiguration(
        storage: .inMemory,
        timeZone: TimeZone(secondsFromGMT: 0)!,
        now: { now }
      )
    )
    let itemID = try await store.capture(
      CaptureItemCommand(
        id: commandID("000000000AF1"),
        title: "Finite Command Boundary",
        kind: .book
      )
    ).itemID
    let invalidStart = StartTrackingCommand(
      id: commandID("000000000AF2"),
      itemID: itemID,
      itemTrackingLifecycleBaseRevision: 0,
      effectiveAt: Date(timeIntervalSinceReferenceDate: .infinity)
    )
    await #expect(throws: TrackerCommandError.nonFiniteTimestamp(invalidStart.id)) {
      try await store.startTracking(invalidStart)
    }

    let startReceipt = try await store.startTracking(
      StartTrackingCommand(
        id: commandID("000000000AF3"),
        itemID: itemID,
        itemTrackingLifecycleBaseRevision: 0,
        effectiveAt: now
      )
    )
    let active = try #require(
      try await store.trackingSessionDetail(id: startReceipt.sessionID)
    )
    let invalidPause = PauseTrackingCommand(
      id: commandID("000000000AF4"),
      sessionID: active.sessionID,
      sessionLifecycleBaseRevision: active.lifecycleRevision,
      progressBasis: active.progressBasis,
      occurredAt: Date(timeIntervalSinceReferenceDate: -.infinity),
      source: .app
    )
    await #expect(throws: TrackerCommandError.nonFiniteTimestamp(invalidPause.id)) {
      try await store.pauseTracking(invalidPause)
    }

    let paused = try await store.pauseTracking(
      PauseTrackingCommand(
        id: commandID("000000000AF5"),
        sessionID: active.sessionID,
        sessionLifecycleBaseRevision: active.lifecycleRevision,
        progressBasis: active.progressBasis,
        occurredAt: now,
        source: .app
      )
    ).session
    let invalidResume = ResumeTrackingCommand(
      id: commandID("000000000AF6"),
      sessionID: paused.sessionID,
      sessionLifecycleBaseRevision: paused.lifecycleRevision,
      progressBasis: paused.progressBasis,
      occurredAt: Date(timeIntervalSinceReferenceDate: .nan),
      source: .app
    )
    await #expect(throws: TrackerCommandError.nonFiniteTimestamp(invalidResume.id)) {
      try await store.resumeTracking(invalidResume)
    }
    let invalidCancel = CancelEmptyTrackingCommand(
      id: commandID("000000000AF7"),
      sessionID: paused.sessionID,
      sessionLifecycleBaseRevision: paused.lifecycleRevision,
      progressBasis: paused.progressBasis,
      occurredAt: Date(timeIntervalSinceReferenceDate: .infinity),
      source: .app
    )
    await #expect(throws: TrackerCommandError.nonFiniteTimestamp(invalidCancel.id)) {
      try await store.cancelEmptyTracking(invalidCancel)
    }

    #expect(try await store.trackingSessionDetail(id: paused.sessionID)?.state == .paused)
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

  @Test func generatedConfigurationsExplicitlyDisableManagedCloudSync() throws {
    let schema = Schema(versionedSchema: TrackerSchemaV3.self)
    let inMemory = SwiftDataTrackerStoreConfiguration(
      storage: .inMemory,
      timeZone: TimeZone(secondsFromGMT: 0)!
    ).makeModelConfiguration(schema: schema)
    let expectedInMemory = ModelConfiguration(
      "DownTimedLocal",
      schema: schema,
      isStoredInMemoryOnly: true,
      allowsSave: true,
      groupContainer: .none,
      cloudKitDatabase: .none
    )

    let fileURL = URL(fileURLWithPath: "/private/tmp/DownTimed-configuration-test.store")
    let onDisk = SwiftDataTrackerStoreConfiguration(
      storage: .file(fileURL),
      timeZone: TimeZone(secondsFromGMT: 0)!
    ).makeModelConfiguration(schema: schema)
    let expectedOnDisk = ModelConfiguration(
      "DownTimedLocal",
      schema: schema,
      url: fileURL,
      allowsSave: true,
      cloudKitDatabase: .none
    )

    #expect(inMemory == expectedInMemory)
    #expect(onDisk == expectedOnDisk)
    #expect(inMemory.groupAppContainerIdentifier == nil)
    #expect(inMemory.cloudKitContainerIdentifier == nil)
    #expect(onDisk.groupAppContainerIdentifier == nil)
    #expect(onDisk.cloudKitContainerIdentifier == nil)
  }

  @Test func capturePersistsAcrossReopenAndExactRetryReplaysReceipt() async throws {
    let location = try TemporaryStoreLocation()
    defer { location.remove() }
    let firstCommit = Date(timeIntervalSince1970: 1_784_092_800.125)
    let retryTime = firstCommit.addingTimeInterval(900)
    let command = CaptureItemCommand(
      id: commandID("000000000B01"),
      title: "Signal Through Glass",
      kind: .book
    )

    let originalReceipt: CommandReceipt
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: firstCommit)
      )
      originalReceipt = try await store.capture(command)
    }

    let reopened = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: retryTime)
    )
    let replayedReceipt = try await reopened.capture(command)
    let library = try await reopened.libraryHome()

    #expect(replayedReceipt == originalReceipt)
    #expect(originalReceipt.commandID == command.id)
    #expect(originalReceipt.itemID.rawValue == command.id.rawValue)
    #expect(originalReceipt.committedAt == firstCommit)
    #expect(library.recentlyActive.count == 1)
    #expect(library.recentlyActive.first?.itemID == originalReceipt.itemID)
    #expect(library.recentlyActive.first?.title == command.title)
    #expect(library.recentlyActive.first?.kind == command.kind)
  }

  @Test func changedCapturePayloadAndCrossTypeReuseConflictAfterReopen() async throws {
    let location = try TemporaryStoreLocation()
    defer { location.remove() }
    let commandID = commandID("000000000B02")
    let original = CaptureItemCommand(id: commandID, title: "First Shape", kind: .movie)
    let receipt: CommandReceipt
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: Date(timeIntervalSince1970: 1_784_092_900))
      )
      receipt = try await store.capture(original)
    }

    let reopened = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: Date(timeIntervalSince1970: 1_784_093_000))
    )
    await #expect(throws: TrackerCommandError.idempotencyConflict(commandID)) {
      try await reopened.capture(
        CaptureItemCommand(id: commandID, title: "Second Shape", kind: .game)
      )
    }
    await #expect(throws: TrackerCommandError.idempotencyConflict(commandID)) {
      try await reopened.startTracking(
        StartTrackingCommand(
          id: commandID,
          itemID: receipt.itemID,
          itemTrackingLifecycleBaseRevision: 0,
          effectiveAt: Date(timeIntervalSince1970: 1_784_093_100)
        )
      )
    }
    #expect(try await reopened.libraryHome().recentlyActive.count == 1)
  }

  @Test func itemDetailFindsItemOutsideBoundedHomeProjectionAcrossReopen() async throws {
    let location = try TemporaryStoreLocation()
    defer { location.remove() }
    let firstCommit = Date(timeIntervalSince1970: 1_784_092_910)
    let secondCommit = firstCommit.addingTimeInterval(1)
    let firstCommand = CaptureItemCommand(
      id: commandID("000000000D01"),
      title: "Outside Home Window",
      kind: .book
    )
    let firstReceipt: CommandReceipt

    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: firstCommit, projectionLimit: 1)
      )
      firstReceipt = try await store.capture(firstCommand)
    }

    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: secondCommit, projectionLimit: 1)
      )
      let secondReceipt = try await store.capture(
        CaptureItemCommand(
          id: commandID("000000000D02"),
          title: "Inside Home Window",
          kind: .movie
        )
      )
      #expect(try await store.libraryHome().recentlyActive.map(\.itemID) == [secondReceipt.itemID])
      #expect(
        try await store.libraryItemDetail(id: firstReceipt.itemID)
          == LibraryItemDetailSnapshot(
            item: MediaSummary(
              id: firstReceipt.itemID,
              title: firstCommand.title,
              subtitle: "Added locally",
              detail: "Not started",
              kind: firstCommand.kind,
              progressFraction: nil,
              assetName: "captured-book",
              trackingLifecycleRevision: 0
            ),
            currentSession: nil
          )
      )
    }

    let reopened = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(
        now: secondCommit.addingTimeInterval(1),
        projectionLimit: 1
      )
    )
    #expect(
      try await reopened.libraryItemDetail(id: firstReceipt.itemID)?.item.title
        == firstCommand.title
    )
    #expect(try await reopened.libraryItemDetail(id: LibraryItemID()) == nil)
    #expect(
      try await reopened.persistenceRowCounts()
        == TrackerStoreRowCounts(libraryItems: 2, sessions: 0, logEvents: 0, operations: 2)
    )
  }

  @Test func stableDetailsResolveOutsideBoundedProjectionsAcrossReopen() async throws {
    let location = try TemporaryStoreLocation()
    defer { location.remove() }
    let firstTime = Date(timeIntervalSince1970: 1_784_092_920)
    let secondTime = firstTime.addingTimeInterval(10)
    let firstItemID: LibraryItemID
    let firstSessionID: TrackingSessionID
    let firstLogEventID: LogEventID

    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: firstTime, projectionLimit: 1)
      )
      let capture = try await store.capture(
        CaptureItemCommand(
          id: commandID("000000000E01"),
          title: "Outside Every Window",
          kind: .television
        )
      )
      firstItemID = capture.itemID
      let start = try await store.startTracking(
        StartTrackingCommand(
          id: commandID("000000000E02"),
          itemID: capture.itemID,
          itemTrackingLifecycleBaseRevision: 0,
          effectiveAt: firstTime
        )
      )
      firstSessionID = start.sessionID
      let quickLog = try await store.quickLog(
        QuickLogCommand(
          id: commandID("000000000E03"),
          itemID: capture.itemID,
          legacyOccurredAt: firstTime,
          source: .app
        )
      )
      firstLogEventID = quickLog.logEventID
    }

    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: secondTime, projectionLimit: 1)
      )
      let capture = try await store.capture(
        CaptureItemCommand(
          id: commandID("000000000E04"),
          title: "Inside Every Window",
          kind: .movie
        )
      )
      let start = try await store.startTracking(
        StartTrackingCommand(
          id: commandID("000000000E05"),
          itemID: capture.itemID,
          itemTrackingLifecycleBaseRevision: 0,
          effectiveAt: secondTime
        )
      )
      let quickLog = try await store.quickLog(
        QuickLogCommand(
          id: commandID("000000000E06"),
          itemID: capture.itemID,
          legacyOccurredAt: secondTime,
          source: .app
        )
      )

      #expect(try await store.libraryHome().recentlyActive.map(\.itemID) == [capture.itemID])
      #expect(try await store.enjoying().inProgress.map(\.sessionID) == [start.sessionID])
      #expect(
        try await store.logbook().sections.flatMap(\.entries).map(\.id)
          == [quickLog.logEventID]
      )

      let itemDetail = try #require(try await store.libraryItemDetail(id: firstItemID))
      #expect(itemDetail.item.itemID == firstItemID)
      #expect(itemDetail.item.title == "Outside Every Window")
      #expect(itemDetail.currentSession?.sessionID == firstSessionID)
      #expect(itemDetail.currentSession?.state == .active)

      let sessionDetail = try #require(
        try await store.trackingSessionDetail(id: firstSessionID)
      )
      #expect(sessionDetail.itemID == firstItemID)
      #expect(sessionDetail.state == .active)

      let logEventDetail = try #require(
        try await store.logEventDetail(id: firstLogEventID)
      )
      #expect(logEventDetail.itemID == firstItemID)
      #expect(logEventDetail.eventDescription == "Quick Log")
    }

    let reopened = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(
        now: secondTime.addingTimeInterval(1),
        projectionLimit: 1
      )
    )
    #expect(
      try await reopened.libraryItemDetail(id: firstItemID)?.currentSession?.sessionID
        == firstSessionID
    )
    #expect(try await reopened.trackingSessionDetail(id: firstSessionID)?.itemID == firstItemID)
    #expect(try await reopened.logEventDetail(id: firstLogEventID)?.itemID == firstItemID)
    #expect(try await reopened.libraryItemDetail(id: LibraryItemID()) == nil)
    #expect(try await reopened.trackingSessionDetail(id: TrackingSessionID()) == nil)
    #expect(try await reopened.logEventDetail(id: LogEventID()) == nil)
    #expect(
      try await reopened.persistenceRowCounts()
        == TrackerStoreRowCounts(
          libraryItems: 2,
          sessions: 2,
          logEvents: 2,
          operations: 6,
          lifecycleEvents: 2
        )
    )
  }

  @Test func enjoyingLimitAppliesAfterFilteringTerminalSessions() async throws {
    let location = try TemporaryStoreLocation()
    defer { location.remove() }
    let activeTime = Date(timeIntervalSince1970: 1_784_092_950)
    let terminalTime = activeTime.addingTimeInterval(100)
    let activeSessionID: TrackingSessionID

    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: activeTime, projectionLimit: 1)
      )
      let item = try await store.capture(
        CaptureItemCommand(
          id: commandID("000000000E11"),
          title: "Still Enjoying",
          kind: .book
        ))
      activeSessionID = try await store.startTracking(
        StartTrackingCommand(
          id: commandID("000000000E12"),
          itemID: item.itemID,
          itemTrackingLifecycleBaseRevision: 0,
          effectiveAt: activeTime
        )
      ).sessionID
    }

    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: terminalTime, projectionLimit: 1)
      )
      let item = try await store.capture(
        CaptureItemCommand(
          id: commandID("000000000E13"),
          title: "Newer but Cancelled",
          kind: .movie
        ))
      let start = try await store.startTracking(
        StartTrackingCommand(
          id: commandID("000000000E14"),
          itemID: item.itemID,
          itemTrackingLifecycleBaseRevision: 0,
          effectiveAt: terminalTime
        ))
      _ = try await store.cancelEmptyTracking(
        CancelEmptyTrackingCommand(
          id: commandID("000000000E15"),
          sessionID: start.sessionID,
          sessionLifecycleBaseRevision: 0,
          progressBasis: .emptyV1,
          occurredAt: terminalTime.addingTimeInterval(1),
          source: .app
        ))
    }

    let reopened = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(
        now: terminalTime.addingTimeInterval(2),
        projectionLimit: 1
      )
    )

    #expect(try await reopened.enjoying().inProgress.map(\.sessionID) == [activeSessionID])
    #expect(try await reopened.enjoying().paused.isEmpty)
  }

  @Test func startPersistsRevisionSessionAndExactReceiptAcrossReopen() async throws {
    let location = try TemporaryStoreLocation()
    defer { location.remove() }
    let captureTime = Date(timeIntervalSince1970: 1_784_093_200.125)
    let startCommitTime = captureTime.addingTimeInterval(30)
    let effectiveAt = captureTime.addingTimeInterval(12.75)
    let captureCommand = CaptureItemCommand(
      id: commandID("000000000B11"),
      title: "The Long Current",
      kind: .audiobook
    )
    let captureReceipt: CommandReceipt
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: captureTime)
      )
      captureReceipt = try await store.capture(captureCommand)
    }
    let startCommand = StartTrackingCommand(
      id: commandID("000000000B12"),
      itemID: captureReceipt.itemID,
      itemTrackingLifecycleBaseRevision: 0,
      effectiveAt: effectiveAt
    )

    let originalReceipt: StartTrackingReceipt
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: startCommitTime)
      )
      originalReceipt = try await store.startTracking(startCommand)
    }

    let reopened = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: startCommitTime.addingTimeInterval(600))
    )
    let replayedReceipt = try await reopened.startTracking(startCommand)
    let item = try #require(try await reopened.libraryHome().recentlyActive.first)
    let session = try #require(try await reopened.enjoying().inProgress.first)

    #expect(replayedReceipt == originalReceipt)
    #expect(originalReceipt.command == startCommand)
    #expect(originalReceipt.item == item)
    #expect(originalReceipt.sessionID.rawValue == startCommand.id.rawValue)
    #expect(originalReceipt.committedAt == startCommitTime)
    #expect(originalReceipt.itemTrackingLifecycleRevision == 1)
    #expect(item.trackingLifecycleRevision == 1)
    #expect(session.sessionID == originalReceipt.sessionID)
    #expect(session.itemID == captureReceipt.itemID)
    #expect(session.mode == .justEnjoying)
    #expect(session.state == .active)
    #expect(session.startDate == effectiveAt)
    #expect(session.media.subtitle == "Just Enjoying")
    #expect(session.media.detail == "Started")
    #expect(session.media.progressFraction == nil)
  }

  @Test func missingItemStartFailureRemainsReservedAfterItemAppearsAndReopen() async throws {
    let location = try TemporaryStoreLocation()
    defer { location.remove() }
    let futureCaptureID = commandID("000000000B21")
    let futureItemID = LibraryItemID(rawValue: futureCaptureID.rawValue)
    let failedCommand = StartTrackingCommand(
      id: commandID("000000000B22"),
      itemID: futureItemID,
      itemTrackingLifecycleBaseRevision: 0,
      effectiveAt: Date(timeIntervalSince1970: 1_784_093_300.25)
    )

    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: Date(timeIntervalSince1970: 1_784_093_310))
      )
      await #expect(throws: TrackerCommandError.itemNotFound(futureItemID)) {
        try await store.startTracking(failedCommand)
      }
      _ = try await store.capture(
        CaptureItemCommand(id: futureCaptureID, title: "Arrived Later", kind: .album)
      )
    }

    let reopened = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: Date(timeIntervalSince1970: 1_784_093_900))
    )
    await #expect(throws: TrackerCommandError.itemNotFound(futureItemID)) {
      try await reopened.startTracking(failedCommand)
    }
    #expect(try await reopened.enjoying().inProgress.isEmpty)
  }

  @Test func staleStartFailureReplaysItsOriginalRevisionAfterStateChanges() async throws {
    let location = try TemporaryStoreLocation()
    defer { location.remove() }
    let now = Date(timeIntervalSince1970: 1_784_094_000)
    let staleCommandID = commandID("000000000B32")
    let staleCommand: StartTrackingCommand
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: now)
      )
      let captureReceipt = try await store.capture(
        CaptureItemCommand(
          id: commandID("000000000B31"),
          title: "A Revision Later",
          kind: .podcast
        )
      )
      staleCommand = StartTrackingCommand(
        id: staleCommandID,
        itemID: captureReceipt.itemID,
        itemTrackingLifecycleBaseRevision: 7,
        effectiveAt: now
      )
      await #expect(
        throws: TrackerCommandError.staleItemTrackingLifecycleRevision(
          itemID: captureReceipt.itemID,
          expected: 7,
          actual: 0
        )
      ) {
        try await store.startTracking(staleCommand)
      }
      _ = try await store.startTracking(
        StartTrackingCommand(
          id: commandID("000000000B33"),
          itemID: captureReceipt.itemID,
          itemTrackingLifecycleBaseRevision: 0,
          effectiveAt: now.addingTimeInterval(1)
        )
      )
    }

    let reopened = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: now.addingTimeInterval(500))
    )
    await #expect(
      throws: TrackerCommandError.staleItemTrackingLifecycleRevision(
        itemID: staleCommand.itemID,
        expected: 7,
        actual: 0
      )
    ) {
      try await reopened.startTracking(staleCommand)
    }
  }

  @Test func staleStartFailureCannotClaimEqualExpectedAndActualRevisions() async throws {
    let location = try TemporaryStoreLocation()
    defer { location.remove() }
    let now = Date(timeIntervalSince1970: 1_784_094_050)
    let staleCommandID = commandID("000000000B35")

    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: now)
      )
      let captureReceipt = try await store.capture(
        CaptureItemCommand(
          id: commandID("000000000B34"),
          title: "Impossible Stale Revision",
          kind: .book
        )
      )
      await #expect(
        throws: TrackerCommandError.staleItemTrackingLifecycleRevision(
          itemID: captureReceipt.itemID,
          expected: 7,
          actual: 0
        )
      ) {
        try await store.startTracking(
          StartTrackingCommand(
            id: staleCommandID,
            itemID: captureReceipt.itemID,
            itemTrackingLifecycleBaseRevision: 7,
            effectiveAt: now
          )
        )
      }
    }

    do {
      let context = try location.directModelContext()
      let item = try #require(try context.fetch(FetchDescriptor<StoredLibraryItem>()).first)
      let operation = try #require(
        try context.fetch(FetchDescriptor<StoredOperation>()).first {
          $0.id == staleCommandID.rawValue
        }
      )
      item.trackingLifecycleRevision = 7
      operation.failureActualRevision = 7
      try context.save()
    }

    await #expect(throws: SwiftDataTrackerStoreError.corruptStore) {
      _ = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: now.addingTimeInterval(1))
      )
    }
  }

  @Test func activeSessionStartFailureReplaysTheOriginalSessionAfterReopen() async throws {
    let location = try TemporaryStoreLocation()
    defer { location.remove() }
    let now = Date(timeIntervalSince1970: 1_784_094_100)
    let failedCommand: StartTrackingCommand
    let activeSessionID: TrackingSessionID
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: now)
      )
      let captureReceipt = try await store.capture(
        CaptureItemCommand(
          id: commandID("000000000B41"),
          title: "Already Underway",
          kind: .game
        )
      )
      let activeReceipt = try await store.startTracking(
        StartTrackingCommand(
          id: commandID("000000000B42"),
          itemID: captureReceipt.itemID,
          itemTrackingLifecycleBaseRevision: 0,
          effectiveAt: now
        )
      )
      activeSessionID = activeReceipt.sessionID
      failedCommand = StartTrackingCommand(
        id: commandID("000000000B43"),
        itemID: captureReceipt.itemID,
        itemTrackingLifecycleBaseRevision: 1,
        effectiveAt: now.addingTimeInterval(1)
      )
      await #expect(throws: TrackerCommandError.activeSessionExists(activeSessionID)) {
        try await store.startTracking(failedCommand)
      }
    }

    let reopened = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: now.addingTimeInterval(500))
    )
    await #expect(throws: TrackerCommandError.activeSessionExists(activeSessionID)) {
      try await reopened.startTracking(failedCommand)
    }
    #expect(try await reopened.enjoying().inProgress.count == 1)
  }

  @Test func quickLogPersistsOneEventWithoutChangingLibraryOrSessionState() async throws {
    let location = try TemporaryStoreLocation()
    defer { location.remove() }
    let baseTime = Date(timeIntervalSince1970: 1_784_094_200)
    let quickLogTime = baseTime.addingTimeInterval(60.375)
    let quickLogCommandID = commandID("000000000B53")
    let command: QuickLogCommand
    let originalReceipt: QuickLogReceipt
    let libraryBefore: LibraryHomeSnapshot
    let enjoyingBefore: EnjoyingSnapshot

    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: baseTime)
      )
      let captureReceipt = try await store.capture(
        CaptureItemCommand(
          id: commandID("000000000B51"),
          title: "An Immutable Evening",
          kind: .television
        )
      )
      _ = try await store.startTracking(
        StartTrackingCommand(
          id: commandID("000000000B52"),
          itemID: captureReceipt.itemID,
          itemTrackingLifecycleBaseRevision: 0,
          effectiveAt: baseTime
        )
      )
      libraryBefore = try await store.libraryHome()
      enjoyingBefore = try await store.enjoying()
      command = QuickLogCommand(
        id: quickLogCommandID,
        itemID: captureReceipt.itemID,
        legacyOccurredAt: quickLogTime,
        source: .app
      )
      originalReceipt = try await store.quickLog(command)
    }

    let reopened = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: quickLogTime.addingTimeInterval(120))
    )
    let replayedReceipt = try await reopened.quickLog(command)
    let logbook = try await reopened.logbook()
    let entries = logbook.sections.flatMap(\.entries)
    let entry = try #require(entries.first)

    #expect(replayedReceipt == originalReceipt)
    #expect(originalReceipt.command == command)
    #expect(originalReceipt.logEventID.rawValue == quickLogCommandID.rawValue)
    #expect(entries.count == 1)
    #expect(entry.id == originalReceipt.logEventID)
    #expect(entry.itemID == command.itemID)
    #expect(entry.title == "An Immutable Evening")
    #expect(entry.eventDescription == "Quick Log")
    #expect(entry.occurrence == .instant(quickLogTime))
    #expect(entry.recordedAt == baseTime)
    #expect(entry.kind == .television)
    #expect(try await reopened.libraryHome() == libraryBefore)
    #expect(try await reopened.enjoying() == enjoyingBefore)

    await #expect(throws: TrackerCommandError.idempotencyConflict(quickLogCommandID)) {
      try await reopened.quickLog(
        QuickLogCommand(
          id: quickLogCommandID,
          itemID: command.itemID,
          legacyOccurredAt: quickLogTime.addingTimeInterval(1),
          source: .app
        )
      )
    }
    #expect(try await reopened.logbook().sections.flatMap(\.entries).count == 1)
  }

  @Test func missingItemQuickLogFailureRemainsReservedAfterItemAppearsAndReopen() async throws {
    let location = try TemporaryStoreLocation()
    defer { location.remove() }
    let now = Date(timeIntervalSince1970: 1_784_094_400)
    let futureCaptureID = commandID("000000000B61")
    let futureItemID = LibraryItemID(rawValue: futureCaptureID.rawValue)
    let failedCommand = QuickLogCommand(
      id: commandID("000000000B62"),
      itemID: futureItemID,
      legacyOccurredAt: now,
      source: .app
    )

    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: now)
      )
      await #expect(throws: TrackerCommandError.itemNotFound(futureItemID)) {
        try await store.quickLog(failedCommand)
      }
      _ = try await store.capture(
        CaptureItemCommand(id: futureCaptureID, title: "Appeared Later", kind: .movie)
      )
    }

    let reopened = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: now.addingTimeInterval(500))
    )
    await #expect(throws: TrackerCommandError.itemNotFound(futureItemID)) {
      try await reopened.quickLog(failedCommand)
    }
    #expect(try await reopened.logbook().sections.isEmpty)
  }

  @Test func quickLogGroupsByTheInjectedLocalDayAcrossTheUTCBoundary() async throws {
    let location = try TemporaryStoreLocation()
    defer { location.remove() }
    let timeZone = try #require(TimeZone(identifier: "Asia/Dubai"))
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = timeZone
    let occurredAt = try #require(
      calendar.date(
        from: DateComponents(year: 2026, month: 7, day: 14, hour: 0, minute: 30)
      )
    )
    let referenceDate = try #require(
      calendar.date(
        from: DateComponents(year: 2026, month: 7, day: 14, hour: 12)
      )
    )

    let store = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: referenceDate, timeZone: timeZone)
    )
    let captureReceipt = try await store.capture(
      CaptureItemCommand(
        id: commandID("000000000B71"),
        title: "After Local Midnight",
        kind: .book
      )
    )
    _ = try await store.quickLog(
      QuickLogCommand(
        id: commandID("000000000B72"),
        itemID: captureReceipt.itemID,
        legacyOccurredAt: occurredAt,
        source: .app
      )
    )

    let logbook = try await store.logbook()
    let section = try #require(logbook.sections.first)
    #expect(section.id == "2026-07-14")
    #expect(section.title == "Today")
    #expect(logbook.monthSummary == "1 entry in July")
    #expect(logbook.yearSummary == "1 entry in 2026")
  }

  @Test func beforeAndInsideCaptureFaultsLeaveNoPersistentRowsAfterReopen() async throws {
    for (index, faultPoint) in [
      TrackerStoreFaultPoint.beforeTransaction,
      TrackerStoreFaultPoint.insideTransaction,
    ].enumerated() {
      let location = try TemporaryStoreLocation()
      defer { location.remove() }
      let now = Date(timeIntervalSince1970: 1_784_094_600 + Double(index))
      let command = CaptureItemCommand(
        id: commandID(index == 0 ? "000000000B81" : "000000000B82"),
        title: "Rolled Back",
        kind: .book
      )
      do {
        let store = try await SwiftDataTrackerStore.open(
          configuration: location.faultingConfiguration(
            now: now,
            point: faultPoint,
            commandID: command.id
          )
        )
        await #expect(throws: SwiftDataTrackerStoreError.writeFailed) {
          try await store.capture(command)
        }
      }

      let reopened = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: now.addingTimeInterval(1))
      )
      #expect(try await reopened.persistenceRowCounts() == .zero)
      #expect(try await reopened.libraryHome().recentlyActive.isEmpty)
    }
  }

  @Test func insideTransactionFaultRollsBackStartAndQuickLogGraphs() async throws {
    let location = try TemporaryStoreLocation()
    defer { location.remove() }
    let now = Date(timeIntervalSince1970: 1_784_094_700)
    let captureCommand = CaptureItemCommand(
      id: commandID("000000000B91"),
      title: "Only the Capture Survives",
      kind: .album
    )
    let captureReceipt: CommandReceipt
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: now)
      )
      captureReceipt = try await store.capture(captureCommand)
    }
    let startCommand = StartTrackingCommand(
      id: commandID("000000000B92"),
      itemID: captureReceipt.itemID,
      itemTrackingLifecycleBaseRevision: 0,
      effectiveAt: now
    )
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.faultingConfiguration(
          now: now.addingTimeInterval(1),
          point: .insideTransaction,
          commandID: startCommand.id
        )
      )
      await #expect(throws: SwiftDataTrackerStoreError.writeFailed) {
        try await store.startTracking(startCommand)
      }
    }
    var reopened = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: now.addingTimeInterval(2))
    )
    #expect(try await reopened.libraryHome().recentlyActive.first?.trackingLifecycleRevision == 0)
    #expect(try await reopened.enjoying().inProgress.isEmpty)
    #expect(
      try await reopened.persistenceRowCounts()
        == TrackerStoreRowCounts(libraryItems: 1, sessions: 0, logEvents: 0, operations: 1)
    )

    let quickLogCommand = QuickLogCommand(
      id: commandID("000000000B93"),
      itemID: captureReceipt.itemID,
      legacyOccurredAt: now,
      source: .app
    )
    reopened = try await SwiftDataTrackerStore.open(
      configuration: location.faultingConfiguration(
        now: now.addingTimeInterval(3),
        point: .insideTransaction,
        commandID: quickLogCommand.id
      )
    )
    await #expect(throws: SwiftDataTrackerStoreError.writeFailed) {
      try await reopened.quickLog(quickLogCommand)
    }
    reopened = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: now.addingTimeInterval(4))
    )
    #expect(try await reopened.logbook().sections.isEmpty)
    #expect(
      try await reopened.persistenceRowCounts()
        == TrackerStoreRowCounts(libraryItems: 1, sessions: 0, logEvents: 0, operations: 1)
    )
  }

  @Test func lostResponsesAfterCommitReplayOneResultForEveryCommandType() async throws {
    let location = try TemporaryStoreLocation()
    defer { location.remove() }
    let now = Date(timeIntervalSince1970: 1_784_094_800)
    let captureCommand = CaptureItemCommand(
      id: commandID("000000000BA1"),
      title: "Response Unknown",
      kind: .movie
    )
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.faultingConfiguration(
          now: now,
          point: .afterTransaction,
          commandID: captureCommand.id
        )
      )
      await #expect(throws: SwiftDataTrackerStoreError.writeFailed) {
        try await store.capture(captureCommand)
      }
    }
    let captureReceipt: CommandReceipt
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: now.addingTimeInterval(100))
      )
      captureReceipt = try await store.capture(captureCommand)
      #expect(captureReceipt.committedAt == now)
    }

    let startCommand = StartTrackingCommand(
      id: commandID("000000000BA2"),
      itemID: captureReceipt.itemID,
      itemTrackingLifecycleBaseRevision: 0,
      effectiveAt: now.addingTimeInterval(1)
    )
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.faultingConfiguration(
          now: now.addingTimeInterval(2),
          point: .afterTransaction,
          commandID: startCommand.id
        )
      )
      await #expect(throws: SwiftDataTrackerStoreError.writeFailed) {
        try await store.startTracking(startCommand)
      }
    }
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: now.addingTimeInterval(200))
      )
      let receipt = try await store.startTracking(startCommand)
      #expect(receipt.committedAt == now.addingTimeInterval(2))
      #expect(try await store.enjoying().inProgress.count == 1)
    }

    let quickLogCommand = QuickLogCommand(
      id: commandID("000000000BA3"),
      itemID: captureReceipt.itemID,
      legacyOccurredAt: now.addingTimeInterval(3),
      source: .app
    )
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.faultingConfiguration(
          now: now.addingTimeInterval(4),
          point: .afterTransaction,
          commandID: quickLogCommand.id
        )
      )
      await #expect(throws: SwiftDataTrackerStoreError.writeFailed) {
        try await store.quickLog(quickLogCommand)
      }
    }
    let reopened = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: now.addingTimeInterval(300))
    )
    let quickReceipt = try await reopened.quickLog(quickLogCommand)
    #expect(quickReceipt.committedAt == now.addingTimeInterval(4))
    #expect(try await reopened.logbook().sections.flatMap(\.entries).count == 1)
    #expect(
      try await reopened.persistenceRowCounts()
        == TrackerStoreRowCounts(
          libraryItems: 1,
          sessions: 1,
          logEvents: 1,
          operations: 3,
          lifecycleEvents: 1
        )
    )
  }

  @Test func concurrentBaseRevisionStartsProduceOneSuccessAndOneDurableStaleFailure() async throws {
    let location = try TemporaryStoreLocation()
    defer { location.remove() }
    let now = Date(timeIntervalSince1970: 1_784_095_000)
    let store = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: now)
    )
    let captureReceipt = try await store.capture(
      CaptureItemCommand(
        id: commandID("000000000BB1"),
        title: "A Single Active Claim",
        kind: .game
      )
    )
    let firstCommand = StartTrackingCommand(
      id: commandID("000000000BB2"),
      itemID: captureReceipt.itemID,
      itemTrackingLifecycleBaseRevision: 0,
      effectiveAt: now
    )
    let secondCommand = StartTrackingCommand(
      id: commandID("000000000BB3"),
      itemID: captureReceipt.itemID,
      itemTrackingLifecycleBaseRevision: 0,
      effectiveAt: now.addingTimeInterval(1)
    )

    async let firstAttempt = startAttempt(store: store, command: firstCommand)
    async let secondAttempt = startAttempt(store: store, command: secondCommand)
    let outcomes = await [firstAttempt, secondAttempt]

    #expect(outcomes.count { if case .success = $0 { true } else { false } } == 1)
    #expect(
      outcomes.count {
        $0
          == .failure(
            .staleItemTrackingLifecycleRevision(
              itemID: captureReceipt.itemID,
              expected: 0,
              actual: 1
            )
          )
      } == 1
    )
    #expect(try await store.enjoying().inProgress.count == 1)
    #expect(try await store.libraryHome().recentlyActive.first?.trackingLifecycleRevision == 1)
    #expect(
      try await store.persistenceRowCounts()
        == TrackerStoreRowCounts(
          libraryItems: 1,
          sessions: 1,
          logEvents: 0,
          operations: 3,
          lifecycleEvents: 1
        )
    )

    let reopened = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: now.addingTimeInterval(500))
    )
    let firstReplay = await startAttempt(store: reopened, command: firstCommand)
    let secondReplay = await startAttempt(store: reopened, command: secondCommand)
    #expect(firstReplay == outcomes[0])
    #expect(secondReplay == outcomes[1])
  }

  @Test func boundedProjectionsUseStableTimestampAndUUIDTieBreaking() async throws {
    let location = try TemporaryStoreLocation()
    defer { location.remove() }
    let now = Date(timeIntervalSince1970: 1_784_095_100)
    let store = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: now, projectionLimit: 2)
    )
    let captureIDs = [
      commandID("000000000BC1"),
      commandID("000000000BC2"),
      commandID("000000000BC3"),
    ]
    var itemIDs: [LibraryItemID] = []
    for (index, id) in captureIDs.enumerated() {
      let receipt = try await store.capture(
        CaptureItemCommand(id: id, title: "Bounded \(index + 1)", kind: .book)
      )
      itemIDs.append(receipt.itemID)
    }
    let logIDs = [
      commandID("000000000BD1"),
      commandID("000000000BD2"),
      commandID("000000000BD3"),
    ]
    for (index, id) in logIDs.enumerated() {
      _ = try await store.quickLog(
        QuickLogCommand(
          id: id,
          itemID: itemIDs[index],
          legacyOccurredAt: now,
          source: .app
        )
      )
    }

    let library = try await store.libraryHome()
    let logbook = try await store.logbook()
    #expect(library.recentlyActive.map(\.itemID) == [itemIDs[1], itemIDs[2]])
    #expect(
      logbook.sections.flatMap(\.entries).map(\.id)
        == [LogEventID(rawValue: logIDs[2].rawValue), LogEventID(rawValue: logIDs[1].rawValue)]
    )
    #expect(logbook.monthSummary == "3 entries in July")
    #expect(logbook.yearSummary == "3 entries in 2026")

    let reopened = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(
        now: now.addingTimeInterval(1),
        projectionLimit: 2
      )
    )
    #expect(try await reopened.libraryHome() == library)
    #expect(
      try await reopened.logbook().sections.flatMap(\.entries).map(\.id)
        == logbook.sections.flatMap(\.entries).map(\.id))
  }

  @Test func recentlyActiveLimitUsesTheLatestItemActivity() async throws {
    let location = try TemporaryStoreLocation()
    defer { location.remove() }
    let baseTime = Date(timeIntervalSince1970: 1_784_095_150)
    let captureIDs = [
      commandID("000000000BF1"),
      commandID("000000000BF2"),
      commandID("000000000BF3"),
    ]
    var itemIDs: [LibraryItemID] = []

    for (index, commandID) in captureIDs.enumerated() {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(
          now: baseTime.addingTimeInterval(TimeInterval(index)),
          projectionLimit: 2
        )
      )
      let receipt = try await store.capture(
        CaptureItemCommand(
          id: commandID,
          title: "Activity \(index + 1)",
          kind: .book
        )
      )
      itemIDs.append(receipt.itemID)
    }

    let store = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(
        now: baseTime.addingTimeInterval(10),
        projectionLimit: 2
      )
    )
    _ = try await store.startTracking(
      StartTrackingCommand(
        id: commandID("000000000BF4"),
        itemID: itemIDs[0],
        itemTrackingLifecycleBaseRevision: 0,
        effectiveAt: baseTime.addingTimeInterval(10)
      )
    )

    #expect(
      try await store.libraryHome().recentlyActive.map(\.itemID)
        == [itemIDs[2], itemIDs[0]]
    )
  }

  @Test func maximumStoredRevisionCannotAdvanceAndDoesNotResetTheStore() async throws {
    let location = try TemporaryStoreLocation()
    defer { location.remove() }
    let now = Date(timeIntervalSince1970: 1_784_095_175)
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: now)
      )
      _ = try await store.capture(
        CaptureItemCommand(
          id: commandID("000000000C01"),
          title: "Overflow Sentinel",
          kind: .book
        )
      )
    }

    do {
      let context = try location.directModelContext()
      let item = try #require(try context.fetch(FetchDescriptor<StoredLibraryItem>()).first)
      item.trackingLifecycleRevision = .max
      try context.save()
    }

    let store = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: now.addingTimeInterval(1))
    )
    await #expect(throws: SwiftDataTrackerStoreError.corruptStore) {
      _ = try await store.startTracking(
        StartTrackingCommand(
          id: commandID("000000000C02"),
          itemID: LibraryItemID(rawValue: commandID("000000000C01").rawValue),
          itemTrackingLifecycleBaseRevision: .max,
          effectiveAt: now.addingTimeInterval(1)
        )
      )
    }

    let inspectionContext = try location.directModelContext()
    let item = try #require(
      try inspectionContext.fetch(FetchDescriptor<StoredLibraryItem>()).first)
    #expect(item.trackingLifecycleRevision == .max)
  }

  @Test func startAllowsTheLastSafeRevisionToReachMaximum() async throws {
    let location = try TemporaryStoreLocation()
    defer { location.remove() }
    let now = Date(timeIntervalSince1970: 1_784_095_180)
    let captureID = commandID("000000000C11")
    let itemID: LibraryItemID
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: now)
      )
      itemID = try await store.capture(
        CaptureItemCommand(id: captureID, title: "Finite Revision", kind: .book)
      ).itemID
    }

    do {
      let context = try location.directModelContext()
      let item = try #require(try context.fetch(FetchDescriptor<StoredLibraryItem>()).first)
      item.trackingLifecycleRevision = Int.max - 1
      try context.save()
    }

    let store = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: now.addingTimeInterval(1))
    )
    let receipt = try await store.startTracking(
      StartTrackingCommand(
        id: commandID("000000000C12"),
        itemID: itemID,
        itemTrackingLifecycleBaseRevision: Int.max - 1,
        effectiveAt: now.addingTimeInterval(1)
      )
    )
    #expect(receipt.itemTrackingLifecycleRevision == .max)
    #expect(receipt.item.trackingLifecycleRevision == .max)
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
  }

  @Test func restartAfterCancelDoesNotRegressActivityTimeWhenTheClockMovesBackward()
    async throws
  {
    let location = try TemporaryStoreLocation()
    defer { location.remove() }
    let capturedAt = Date(timeIntervalSince1970: 1_784_095_181)
    let firstStartCommittedAt = capturedAt.addingTimeInterval(100)
    let cancelCommittedAt = capturedAt.addingTimeInterval(110)
    let restartCommittedAt = capturedAt.addingTimeInterval(50)
    let itemID: LibraryItemID
    let firstSessionID: TrackingSessionID

    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: capturedAt)
      )
      itemID = try await store.capture(
        CaptureItemCommand(
          id: commandID("000000000C13"),
          title: "Monotonic Activity",
          kind: .book
        )
      ).itemID
    }
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: firstStartCommittedAt)
      )
      firstSessionID = try await store.startTracking(
        StartTrackingCommand(
          id: commandID("000000000C14"),
          itemID: itemID,
          itemTrackingLifecycleBaseRevision: 0,
          effectiveAt: firstStartCommittedAt
        )
      ).sessionID
    }
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: cancelCommittedAt)
      )
      let session = try #require(
        try await store.trackingSessionDetail(id: firstSessionID)
      )
      _ = try await store.cancelEmptyTracking(
        CancelEmptyTrackingCommand(
          id: commandID("000000000C15"),
          sessionID: session.sessionID,
          sessionLifecycleBaseRevision: session.lifecycleRevision,
          progressBasis: session.progressBasis,
          occurredAt: cancelCommittedAt,
          source: .app
        )
      )
    }
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: restartCommittedAt)
      )
      let item = try #require(try await store.libraryItemDetail(id: itemID)?.item)
      _ = try await store.startTracking(
        StartTrackingCommand(
          id: commandID("000000000C16"),
          itemID: itemID,
          itemTrackingLifecycleBaseRevision: item.trackingLifecycleRevision,
          effectiveAt: restartCommittedAt
        )
      )
    }

    let context = try location.directModelContext()
    let item = try #require(try context.fetch(FetchDescriptor<StoredLibraryItem>()).first)
    #expect(item.updatedAt == firstStartCommittedAt)
  }

  @Test func corruptStoredRawValueFailsClosedWithoutResettingTheStore() async throws {
    let location = try TemporaryStoreLocation()
    defer { location.remove() }
    let now = Date(timeIntervalSince1970: 1_784_095_200)
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: now)
      )
      _ = try await store.capture(
        CaptureItemCommand(
          id: commandID("000000000BE1"),
          title: "Must Not Disappear",
          kind: .book
        )
      )
    }

    do {
      let context = try location.directModelContext()
      let item = try #require(try context.fetch(FetchDescriptor<StoredLibraryItem>()).first)
      item.kindRawValue = "not-a-content-kind"
      try context.save()
    }

    await #expect(throws: SwiftDataTrackerStoreError.corruptStore) {
      _ = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: now.addingTimeInterval(1))
      )
    }

    let inspectionContext = try location.directModelContext()
    let storedItems = try inspectionContext.fetch(FetchDescriptor<StoredLibraryItem>())
    #expect(storedItems.count == 1)
    #expect(storedItems.first?.title == "Must Not Disappear")
    #expect(storedItems.first?.kindRawValue == "not-a-content-kind")
  }

  @Test func unledgeredMetadataMutationFailsClosedWithoutReset() async throws {
    let location = try TemporaryStoreLocation()
    defer { location.remove() }
    let capturedAt = Date(timeIntervalSince1970: 1_784_095_300)
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: capturedAt)
      )
      _ = try await store.capture(
        CaptureItemCommand(
          id: commandID("000000000C21"),
          title: "Original Metadata",
          kind: .book
        )
      )
    }

    do {
      let context = try location.directModelContext()
      let item = try #require(try context.fetch(FetchDescriptor<StoredLibraryItem>()).first)
      item.title = "Edited Metadata"
      item.kindRawValue = ContentKind.movie.rawValue
      item.updatedAt = capturedAt.addingTimeInterval(1)
      try context.save()
    }

    await #expect(throws: SwiftDataTrackerStoreError.corruptStore) {
      _ = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: capturedAt.addingTimeInterval(2))
      )
    }

    let context = try location.directModelContext()
    let item = try #require(try context.fetch(FetchDescriptor<StoredLibraryItem>()).first)
    #expect(item.title == "Edited Metadata")
    #expect(item.kindRawValue == ContentKind.movie.rawValue)
  }

  @Test func startReceiptIntegrityUsesImmutableFactsAfterLifecycleAdvances() async throws {
    let location = try TemporaryStoreLocation()
    defer { location.remove() }
    let capturedAt = Date(timeIntervalSince1970: 1_784_095_400)
    let startedAt = capturedAt.addingTimeInterval(1)
    let startCommandID = commandID("000000000C32")
    let startCommand: StartTrackingCommand
    let originalReceipt: StartTrackingReceipt
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: capturedAt)
      )
      let captureReceipt = try await store.capture(
        CaptureItemCommand(
          id: commandID("000000000C31"),
          title: "Original Session Facts",
          kind: .book
        )
      )
      startCommand = StartTrackingCommand(
        id: startCommandID,
        itemID: captureReceipt.itemID,
        itemTrackingLifecycleBaseRevision: 0,
        effectiveAt: startedAt
      )
      originalReceipt = try await store.startTracking(startCommand)
    }

    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: startedAt.addingTimeInterval(1))
      )
      _ = try await store.pauseTracking(
        PauseTrackingCommand(
          id: commandID("000000000C33"),
          sessionID: originalReceipt.sessionID,
          sessionLifecycleBaseRevision: 0,
          progressBasis: .emptyV1,
          occurredAt: startedAt.addingTimeInterval(1),
          source: .app
        )
      )
    }

    let reopened = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: startedAt.addingTimeInterval(2))
    )
    let item = try #require(try await reopened.libraryHome().recentlyActive.first)
    #expect(item.title == "Original Session Facts")
    #expect(item.kind == .book)
    #expect(item.trackingLifecycleRevision == 1)
    #expect(try await reopened.enjoying().inProgress.isEmpty)
    #expect(try await reopened.enjoying().paused.count == 1)
    #expect(try await reopened.startTracking(startCommand) == originalReceipt)
  }

  @Test func activeSessionFailureReceiptSurvivesReferencedSessionPause() async throws {
    let location = try TemporaryStoreLocation()
    defer { location.remove() }
    let capturedAt = Date(timeIntervalSince1970: 1_784_095_500)
    let activeSessionID: TrackingSessionID
    let failedCommand: StartTrackingCommand
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: capturedAt)
      )
      let captureReceipt = try await store.capture(
        CaptureItemCommand(
          id: commandID("000000000C41"),
          title: "Completed Conflict Evidence",
          kind: .movie
        )
      )
      activeSessionID = try await store.startTracking(
        StartTrackingCommand(
          id: commandID("000000000C42"),
          itemID: captureReceipt.itemID,
          itemTrackingLifecycleBaseRevision: 0,
          effectiveAt: capturedAt
        )
      ).sessionID
      failedCommand = StartTrackingCommand(
        id: commandID("000000000C43"),
        itemID: captureReceipt.itemID,
        itemTrackingLifecycleBaseRevision: 1,
        effectiveAt: capturedAt.addingTimeInterval(1)
      )
      await #expect(throws: TrackerCommandError.activeSessionExists(activeSessionID)) {
        try await store.startTracking(failedCommand)
      }
    }

    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: capturedAt.addingTimeInterval(2))
      )
      _ = try await store.pauseTracking(
        PauseTrackingCommand(
          id: commandID("000000000C44"),
          sessionID: activeSessionID,
          sessionLifecycleBaseRevision: 0,
          progressBasis: .emptyV1,
          occurredAt: capturedAt.addingTimeInterval(2),
          source: .app
        )
      )
    }

    let reopened = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: capturedAt.addingTimeInterval(3))
    )
    await #expect(throws: TrackerCommandError.activeSessionExists(activeSessionID)) {
      try await reopened.startTracking(failedCommand)
    }
    #expect(try await reopened.enjoying().inProgress.isEmpty)
    #expect(try await reopened.enjoying().paused.count == 1)
  }

  @Test func unversionedSessionStateMutationFailsClosedWithoutReset() async throws {
    let location = try TemporaryStoreLocation()
    defer { location.remove() }
    let capturedAt = Date(timeIntervalSince1970: 1_784_095_600)
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: capturedAt)
      )
      let captureReceipt = try await store.capture(
        CaptureItemCommand(
          id: commandID("000000000C51"),
          title: "Unversioned Transition",
          kind: .television
        )
      )
      _ = try await store.startTracking(
        StartTrackingCommand(
          id: commandID("000000000C52"),
          itemID: captureReceipt.itemID,
          itemTrackingLifecycleBaseRevision: 0,
          effectiveAt: capturedAt
        )
      )
    }

    do {
      let context = try location.directModelContext()
      let session = try #require(
        try context.fetch(FetchDescriptor<StoredTrackingSession>()).first)
      session.stateRawValue = TrackingSessionState.completed.rawValue
      try context.save()
    }

    await #expect(throws: SwiftDataTrackerStoreError.corruptStore) {
      _ = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: capturedAt.addingTimeInterval(1))
      )
    }

    let context = try location.directModelContext()
    let session = try #require(
      try context.fetch(FetchDescriptor<StoredTrackingSession>()).first)
    #expect(session.stateRawValue == TrackingSessionState.completed.rawValue)
    #expect(session.lifecycleRevision == 0)
  }

  @Test func tamperedStartReceiptRevisionFailsClosedWithoutReset() async throws {
    let location = try TemporaryStoreLocation()
    defer { location.remove() }
    let capturedAt = Date(timeIntervalSince1970: 1_784_095_700)
    let startCommandID = commandID("000000000C62")
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: capturedAt)
      )
      let captureReceipt = try await store.capture(
        CaptureItemCommand(
          id: commandID("000000000C61"),
          title: "Receipt Revision",
          kind: .book
        )
      )
      _ = try await store.startTracking(
        StartTrackingCommand(
          id: startCommandID,
          itemID: captureReceipt.itemID,
          itemTrackingLifecycleBaseRevision: 0,
          effectiveAt: capturedAt
        )
      )
    }

    do {
      let context = try location.directModelContext()
      let operations = try context.fetch(FetchDescriptor<StoredOperation>())
      let operation = try #require(
        operations.first { $0.id == startCommandID.rawValue })
      operation.receiptItemTrackingRevision = 0
      try context.save()
    }

    await #expect(throws: SwiftDataTrackerStoreError.corruptStore) {
      _ = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: capturedAt.addingTimeInterval(1))
      )
    }

    let context = try location.directModelContext()
    let operations = try context.fetch(FetchDescriptor<StoredOperation>())
    let operation = try #require(
      operations.first { $0.id == startCommandID.rawValue })
    #expect(operation.receiptItemTrackingRevision == 0)
  }

  @Test func tamperedStartReceiptSnapshotFailsClosedWithoutReset() async throws {
    let location = try TemporaryStoreLocation()
    defer { location.remove() }
    let capturedAt = Date(timeIntervalSince1970: 1_784_095_800)
    let startCommandID = commandID("000000000C72")
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: capturedAt)
      )
      let captureReceipt = try await store.capture(
        CaptureItemCommand(
          id: commandID("000000000C71"),
          title: "Receipt Snapshot",
          kind: .movie
        )
      )
      _ = try await store.startTracking(
        StartTrackingCommand(
          id: startCommandID,
          itemID: captureReceipt.itemID,
          itemTrackingLifecycleBaseRevision: 0,
          effectiveAt: capturedAt
        )
      )
    }

    do {
      let context = try location.directModelContext()
      let operations = try context.fetch(FetchDescriptor<StoredOperation>())
      let operation = try #require(
        operations.first { $0.id == startCommandID.rawValue })
      operation.receiptItemTitle = "Altered Receipt"
      try context.save()
    }

    await #expect(throws: SwiftDataTrackerStoreError.corruptStore) {
      _ = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: capturedAt.addingTimeInterval(1))
      )
    }

    let context = try location.directModelContext()
    let operations = try context.fetch(FetchDescriptor<StoredOperation>())
    let operation = try #require(
      operations.first { $0.id == startCommandID.rawValue })
    #expect(operation.receiptItemTitle == "Altered Receipt")
  }

  @Test func legacyEnvelopeWithV2OnlyCommandFactsFailsClosedWithoutReset() async throws {
    let location = try TemporaryStoreLocation()
    defer { location.remove() }
    let capturedAt = Date(timeIntervalSince1970: 1_784_095_900)
    let captureCommandID = commandID("000000000C81")
    let injectedSessionID = commandID("000000000C82").rawValue
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: capturedAt)
      )
      _ = try await store.capture(
        CaptureItemCommand(
          id: captureCommandID,
          title: "Versioned Envelope",
          kind: .book
        )
      )
    }

    do {
      let context = try location.directModelContext()
      let operations = try context.fetch(FetchDescriptor<StoredOperation>())
      let operation = try #require(
        operations.first { $0.id == captureCommandID.rawValue })
      operation.commandSessionID = injectedSessionID
      try context.save()
    }

    await #expect(throws: SwiftDataTrackerStoreError.corruptStore) {
      _ = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: capturedAt.addingTimeInterval(1))
      )
    }

    let context = try location.directModelContext()
    let operations = try context.fetch(FetchDescriptor<StoredOperation>())
    let operation = try #require(
      operations.first { $0.id == captureCommandID.rawValue })
    #expect(operation.commandSessionID == injectedSessionID)
  }

}

private final class TemporaryStoreLocation {
  let directory: URL
  let storeURL: URL

  init() throws {
    directory = URL(filePath: "/private/tmp", directoryHint: .isDirectory)
      .appending(
        path: "DownTimedStoreTests-\(UUID().uuidString)",
        directoryHint: .isDirectory
      )
    storeURL = directory.appending(path: "DownTimed.store")
    try FileManager.default.createDirectory(
      at: directory,
      withIntermediateDirectories: true
    )
  }

  func configuration(
    now: Date,
    timeZone: TimeZone = TimeZone(secondsFromGMT: 0)!,
    projectionLimit: Int = 500
  ) -> SwiftDataTrackerStoreConfiguration {
    SwiftDataTrackerStoreConfiguration(
      storage: .file(storeURL),
      timeZone: timeZone,
      projectionLimit: projectionLimit,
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
        throw InjectedStoreFault()
      }
    )
  }

  func directModelContext() throws -> ModelContext {
    let schema = Schema(versionedSchema: TrackerSchemaV3.self)
    let modelConfiguration = configuration(now: .distantPast)
      .makeModelConfiguration(schema: schema)
    let container = try ModelContainer(
      for: schema,
      migrationPlan: TrackerMigrationPlan.self,
      configurations: [modelConfiguration]
    )
    let context = ModelContext(container)
    context.autosaveEnabled = false
    return context
  }

  func remove() {
    try? FileManager.default.removeItem(at: directory)
  }
}

private struct InjectedStoreFault: Error {}

private enum StartAttempt: Equatable, Sendable {
  case success(StartTrackingReceipt)
  case failure(TrackerCommandError)
  case infrastructureFailure
}

private func startAttempt(
  store: SwiftDataTrackerStore,
  command: StartTrackingCommand
) async -> StartAttempt {
  do {
    return .success(try await store.startTracking(command))
  } catch let error as TrackerCommandError {
    return .failure(error)
  } catch {
    return .infrastructureFailure
  }
}

private func commandID(_ suffix: String) -> CommandID {
  CommandID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-\(suffix)")!)
}
