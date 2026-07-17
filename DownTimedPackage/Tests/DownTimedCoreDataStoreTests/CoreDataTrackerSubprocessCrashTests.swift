#if os(macOS)
  import CoreData
  import Darwin
  import DownTimedApplication
  import DownTimedDomain
  import Foundation
  import Testing

  @testable import DownTimedCoreDataStore

  @Test(arguments: TrackerMutationProcessExitCase.allCases)
  func savedTrackerMutationProcessExitReplaysImmutableReceiptWithoutDuplicateRows(
    mutation: TrackerMutationProcessExitCase
  ) async throws {
    let fixture = try TrackerProcessExitFixture()
    defer { fixture.remove() }
    let commands = TrackerProcessExitCommands(committedAt: fixture.committedAt)
    try await fixture.seed(for: mutation, commands: commands)

    await #expect(processExitsWith: .exitCode(97)) {
      [
        mutation,
        storeURL = fixture.storeURL as URL,
        committedAt = fixture.committedAt as Date,
      ] in
      let childCommands = TrackerProcessExitCommands(committedAt: committedAt)
      let store = try CoreDataTrackerStore.open(
        storeURL: storeURL,
        now: { committedAt },
        mutationDidSave: { commandID in
          if commandID == mutation.commandID(in: childCommands) {
            Darwin._exit(97)
          }
        }
      )
      _ = try await executeProcessExitMutation(mutation, commands: childCommands, store: store)
      Darwin._exit(98)
    }

    let commandID = mutation.commandID(in: commands)
    let envelopeBeforeRetry = try fixture.operationEnvelope(commandID: commandID)
    #expect(envelopeBeforeRetry.kind == mutation.operationKind.rawValue)
    #expect(envelopeBeforeRetry.recordedAt == fixture.committedAt)

    let replayedReceipt: TrackerProcessExitReceipt
    do {
      let reopened = try CoreDataTrackerStore.open(
        storeURL: fixture.storeURL,
        now: { Date(timeIntervalSinceReferenceDate: .nan) }
      )
      replayedReceipt = try await executeProcessExitMutation(
        mutation,
        commands: commands,
        store: reopened
      )
      try await reopened.close()
    }

    #expect(replayedReceipt == mutation.expectedReceipt(in: commands))
    #expect(try fixture.operationEnvelope(commandID: commandID) == envelopeBeforeRetry)
    #expect(try fixture.rowCounts() == mutation.expectedRowCounts)
  }

  @Test
  func savedTrackerFailureProcessExitReplaysOriginalEvidenceWithoutDuplicateRows() async throws {
    let fixture = try TrackerProcessExitFixture()
    defer { fixture.remove() }
    let commands = TrackerProcessExitCommands(committedAt: fixture.committedAt)
    try await fixture.seedCapture(commands: commands)

    await #expect(processExitsWith: .exitCode(99)) {
      [storeURL = fixture.storeURL as URL, committedAt = fixture.committedAt as Date] in
      let childCommands = TrackerProcessExitCommands(committedAt: committedAt)
      let store = try CoreDataTrackerStore.open(
        storeURL: storeURL,
        now: { committedAt },
        mutationDidSave: { commandID in
          if commandID == childCommands.staleStart.id {
            Darwin._exit(99)
          }
        }
      )
      _ = try await store.startTracking(childCommands.staleStart)
      Darwin._exit(100)
    }

    let envelopeBeforeRetry = try fixture.operationEnvelope(
      commandID: commands.staleStart.id
    )
    #expect(envelopeBeforeRetry.kind == CoreDataTrackerOperationKind.startTracking.rawValue)
    #expect(envelopeBeforeRetry.recordedAt == fixture.committedAt)

    do {
      let advancing = try CoreDataTrackerStore.open(
        storeURL: fixture.storeURL,
        now: { fixture.committedAt.addingTimeInterval(1) }
      )
      let advanced = try await advancing.startTracking(commands.advanceAfterFailure)
      #expect(advanced.itemTrackingLifecycleRevision == 1)
      try await advancing.close()
    }

    let expectedError = TrackerCommandError.staleItemTrackingLifecycleRevision(
      itemID: commands.seedItemID,
      expected: 9,
      actual: 0
    )
    let reopened = try CoreDataTrackerStore.open(
      storeURL: fixture.storeURL,
      now: { Date(timeIntervalSinceReferenceDate: .nan) }
    )
    await #expect(throws: expectedError) {
      try await reopened.startTracking(commands.staleStart)
    }
    try await reopened.close()

    #expect(
      try fixture.operationEnvelope(commandID: commands.staleStart.id)
        == envelopeBeforeRetry
    )
    #expect(
      try fixture.rowCounts()
        == TrackerProcessExitRowCounts(
          items: 1,
          sessions: 1,
          logEvents: 0,
          lifecycleEvents: 1,
          operations: 3
        )
    )
  }

  enum TrackerMutationProcessExitCase: String, CaseIterable, Codable, Sendable {
    case capture
    case start
    case quickLog
    case pause
    case resume
    case cancelEmpty

    fileprivate func commandID(in commands: TrackerProcessExitCommands) -> CommandID {
      switch self {
      case .capture: commands.capture.id
      case .start: commands.start.id
      case .quickLog: commands.quickLog.id
      case .pause: commands.pause.id
      case .resume: commands.resume.id
      case .cancelEmpty: commands.cancelEmpty.id
      }
    }

    var operationKind: CoreDataTrackerOperationKind {
      switch self {
      case .capture: .captureItem
      case .start: .startTracking
      case .quickLog: .quickLog
      case .pause: .pauseTracking
      case .resume: .resumeTracking
      case .cancelEmpty: .cancelEmptyTracking
      }
    }

    fileprivate func expectedReceipt(
      in commands: TrackerProcessExitCommands
    ) -> TrackerProcessExitReceipt {
      switch self {
      case .capture:
        .capture(
          CommandReceipt(
            commandID: commands.capture.id,
            itemID: LibraryItemID(rawValue: commands.capture.id.rawValue),
            committedAt: commands.committedAt
          )
        )
      case .start:
        .start(
          StartTrackingReceipt(
            command: commands.start,
            item: commands.seedItemSummary,
            sessionID: TrackingSessionID(rawValue: commands.start.id.rawValue),
            committedAt: commands.committedAt,
            itemTrackingLifecycleRevision: 1
          )
        )
      case .quickLog:
        .quickLog(
          QuickLogReceipt(
            command: commands.quickLog,
            itemID: commands.seedItemID,
            logEventID: LogEventID(rawValue: commands.quickLog.id.rawValue),
            committedAt: commands.committedAt
          )
        )
      case .pause:
        .pause(
          PauseTrackingReceipt(
            command: commands.pause,
            session: commands.seedSessionSummary(
              state: .paused,
              lifecycleRevision: 1
            ),
            committedAt: commands.committedAt
          )
        )
      case .resume:
        .resume(
          ResumeTrackingReceipt(
            command: commands.resume,
            session: commands.seedSessionSummary(
              state: .active,
              lifecycleRevision: 2
            ),
            committedAt: commands.committedAt
          )
        )
      case .cancelEmpty:
        .cancelEmpty(
          CancelEmptyTrackingReceipt(
            command: commands.cancelEmpty,
            session: commands.seedSessionSummary(
              state: .cancelled,
              lifecycleRevision: 1
            ),
            committedAt: commands.committedAt
          )
        )
      }
    }

    fileprivate var expectedRowCounts: TrackerProcessExitRowCounts {
      switch self {
      case .capture:
        TrackerProcessExitRowCounts(
          items: 1,
          sessions: 0,
          logEvents: 0,
          lifecycleEvents: 0,
          operations: 1
        )
      case .start:
        TrackerProcessExitRowCounts(
          items: 1,
          sessions: 1,
          logEvents: 0,
          lifecycleEvents: 1,
          operations: 2
        )
      case .quickLog:
        TrackerProcessExitRowCounts(
          items: 1,
          sessions: 0,
          logEvents: 1,
          lifecycleEvents: 0,
          operations: 2
        )
      case .pause, .cancelEmpty:
        TrackerProcessExitRowCounts(
          items: 1,
          sessions: 1,
          logEvents: 0,
          lifecycleEvents: 2,
          operations: 3
        )
      case .resume:
        TrackerProcessExitRowCounts(
          items: 1,
          sessions: 1,
          logEvents: 0,
          lifecycleEvents: 3,
          operations: 4
        )
      }
    }
  }

  private struct TrackerProcessExitCommands: Sendable {
    let committedAt: Date
    let seedCommittedAt: Date
    let seedCapture: CaptureItemCommand
    let seedStart: StartTrackingCommand
    let seedPause: PauseTrackingCommand
    let capture: CaptureItemCommand
    let start: StartTrackingCommand
    let quickLog: QuickLogCommand
    let pause: PauseTrackingCommand
    let resume: ResumeTrackingCommand
    let cancelEmpty: CancelEmptyTrackingCommand
    let staleStart: StartTrackingCommand
    let advanceAfterFailure: StartTrackingCommand

    init(committedAt: Date) {
      self.committedAt = committedAt
      seedCommittedAt = committedAt.addingTimeInterval(-600)
      seedCapture = CaptureItemCommand(
        id: processExitCommandID("00000000C001"),
        title: "Process Exit Seed",
        kind: .book
      )
      let seedItemID = LibraryItemID(rawValue: seedCapture.id.rawValue)
      seedStart = StartTrackingCommand(
        id: processExitCommandID("00000000C002"),
        itemID: seedItemID,
        itemTrackingLifecycleBaseRevision: 0,
        effectiveAt: committedAt.addingTimeInterval(-500)
      )
      let seedSessionID = TrackingSessionID(rawValue: seedStart.id.rawValue)
      seedPause = PauseTrackingCommand(
        id: processExitCommandID("00000000C003"),
        sessionID: seedSessionID,
        sessionLifecycleBaseRevision: 0,
        progressBasis: .emptyV1,
        occurredAt: committedAt.addingTimeInterval(-400),
        source: .app
      )
      capture = CaptureItemCommand(
        id: processExitCommandID("00000000D001"),
        title: "Saved Before Response",
        kind: .movie
      )
      start = StartTrackingCommand(
        id: processExitCommandID("00000000D002"),
        itemID: seedItemID,
        itemTrackingLifecycleBaseRevision: 0,
        effectiveAt: committedAt.addingTimeInterval(-300)
      )
      quickLog = QuickLogCommand(
        id: processExitCommandID("00000000D003"),
        itemID: seedItemID,
        legacyOccurredAt: committedAt.addingTimeInterval(-50),
        source: .app
      )
      pause = PauseTrackingCommand(
        id: processExitCommandID("00000000D004"),
        sessionID: seedSessionID,
        sessionLifecycleBaseRevision: 0,
        progressBasis: .emptyV1,
        occurredAt: committedAt.addingTimeInterval(-300),
        source: .app
      )
      resume = ResumeTrackingCommand(
        id: processExitCommandID("00000000D005"),
        sessionID: seedSessionID,
        sessionLifecycleBaseRevision: 1,
        progressBasis: .emptyV1,
        occurredAt: committedAt.addingTimeInterval(-200),
        source: .app
      )
      cancelEmpty = CancelEmptyTrackingCommand(
        id: processExitCommandID("00000000D006"),
        sessionID: seedSessionID,
        sessionLifecycleBaseRevision: 0,
        progressBasis: .emptyV1,
        occurredAt: committedAt.addingTimeInterval(-100),
        source: .app
      )
      staleStart = StartTrackingCommand(
        id: processExitCommandID("00000000D007"),
        itemID: seedItemID,
        itemTrackingLifecycleBaseRevision: 9,
        effectiveAt: committedAt
      )
      advanceAfterFailure = StartTrackingCommand(
        id: processExitCommandID("00000000D008"),
        itemID: seedItemID,
        itemTrackingLifecycleBaseRevision: 0,
        effectiveAt: committedAt
      )
    }

    var seedItemID: LibraryItemID {
      LibraryItemID(rawValue: seedCapture.id.rawValue)
    }

    var seedItemSummary: MediaSummary {
      MediaSummary(
        id: seedItemID,
        title: seedCapture.title,
        subtitle: "Added locally",
        detail: "Not started",
        kind: seedCapture.kind,
        progressFraction: nil,
        assetName: "captured-\(seedCapture.kind.rawValue)",
        trackingLifecycleRevision: 1
      )
    }

    func seedSessionSummary(
      state: TrackingSessionState,
      lifecycleRevision: Int
    ) -> TrackingSessionSummary {
      TrackingSessionSummary(
        id: TrackingSessionID(rawValue: seedStart.id.rawValue),
        media: seedItemSummary.hidingNumericProgress(),
        mode: .justEnjoying,
        state: state,
        startDate: seedStart.effectiveAt,
        lifecycleRevision: lifecycleRevision,
        progressBasis: .emptyV1
      )
    }
  }

  private enum TrackerProcessExitReceipt: Equatable, Sendable {
    case capture(CommandReceipt)
    case start(StartTrackingReceipt)
    case quickLog(QuickLogReceipt)
    case pause(PauseTrackingReceipt)
    case resume(ResumeTrackingReceipt)
    case cancelEmpty(CancelEmptyTrackingReceipt)
  }

  private func executeProcessExitMutation(
    _ mutation: TrackerMutationProcessExitCase,
    commands: TrackerProcessExitCommands,
    store: CoreDataTrackerStore
  ) async throws -> TrackerProcessExitReceipt {
    switch mutation {
    case .capture:
      .capture(try await store.capture(commands.capture))
    case .start:
      .start(try await store.startTracking(commands.start))
    case .quickLog:
      .quickLog(try await store.quickLog(commands.quickLog))
    case .pause:
      .pause(try await store.pauseTracking(commands.pause))
    case .resume:
      .resume(try await store.resumeTracking(commands.resume))
    case .cancelEmpty:
      .cancelEmpty(try await store.cancelEmptyTracking(commands.cancelEmpty))
    }
  }

  private final class TrackerProcessExitFixture: @unchecked Sendable {
    let directory: URL
    let storeURL: URL
    let committedAt = Date(timeIntervalSince1970: 1_784_600_000.125)

    init() throws {
      directory = URL(filePath: "/private/tmp", directoryHint: .isDirectory)
        .appending(
          path: "DownTimedTrackerProcessExitTests-\(UUID().uuidString)",
          directoryHint: .isDirectory
        )
      storeURL = directory.appending(path: "DownTimed.sqlite")
      try FileManager.default.createDirectory(
        at: directory,
        withIntermediateDirectories: false
      )
    }

    func seed(
      for mutation: TrackerMutationProcessExitCase,
      commands: TrackerProcessExitCommands
    ) async throws {
      guard mutation != .capture else { return }
      let store = try CoreDataTrackerStore.open(
        storeURL: storeURL,
        now: { commands.seedCommittedAt }
      )
      _ = try await store.capture(commands.seedCapture)
      switch mutation {
      case .capture, .start, .quickLog:
        break
      case .pause, .cancelEmpty:
        _ = try await store.startTracking(commands.seedStart)
      case .resume:
        _ = try await store.startTracking(commands.seedStart)
        _ = try await store.pauseTracking(commands.seedPause)
      }
      try await store.close()
    }

    func seedCapture(commands: TrackerProcessExitCommands) async throws {
      let store = try CoreDataTrackerStore.open(
        storeURL: storeURL,
        now: { commands.seedCommittedAt }
      )
      _ = try await store.capture(commands.seedCapture)
      try await store.close()
    }

    func operationEnvelope(
      commandID: CommandID
    ) throws -> TrackerProcessExitOperationEnvelope {
      let model = try CoreDataTrackerModelAudit.loadCheckedInModel()
      let stack = try CoreDataStoreStack.open(model: model, url: storeURL, readOnly: true)
      defer { try? stack.close() }
      return try stack.context.performAndWait {
        let request = NSFetchRequest<NSManagedObject>(entityName: "TrackerOperation")
        request.predicate = NSPredicate(
          format: "id == %@",
          commandID.rawValue as NSUUID
        )
        request.fetchLimit = 2
        let rows = try stack.context.fetch(request)
        guard rows.count == 1,
          let row = rows.first,
          let id = row.value(forKey: "id") as? UUID,
          let kind = row.value(forKey: "kind") as? String,
          let commandPayloadVersion = row.value(forKey: "commandPayloadVersion") as? NSNumber,
          let commandPayload = row.value(forKey: "commandPayload") as? Data,
          let outcomePayloadVersion = row.value(forKey: "outcomePayloadVersion") as? NSNumber,
          let outcomePayload = row.value(forKey: "outcomePayload") as? Data,
          let recordedAt = row.value(forKey: "recordedAt") as? Date
        else {
          throw TrackerProcessExitFixtureError.invalidOperationEnvelope
        }
        return TrackerProcessExitOperationEnvelope(
          id: id,
          kind: kind,
          commandPayloadVersion: commandPayloadVersion.int64Value,
          commandPayload: commandPayload,
          outcomePayloadVersion: outcomePayloadVersion.int64Value,
          outcomePayload: outcomePayload,
          recordedAt: recordedAt
        )
      }
    }

    func rowCounts() throws -> TrackerProcessExitRowCounts {
      let model = try CoreDataTrackerModelAudit.loadCheckedInModel()
      let stack = try CoreDataStoreStack.open(model: model, url: storeURL, readOnly: true)
      defer { try? stack.close() }
      return try stack.context.performAndWait {
        TrackerProcessExitRowCounts(
          items: try count(entityName: "LibraryItem", context: stack.context),
          sessions: try count(entityName: "TrackingSession", context: stack.context),
          logEvents: try count(entityName: "LogEvent", context: stack.context),
          lifecycleEvents: try count(
            entityName: "SessionLifecycleEvent",
            context: stack.context
          ),
          operations: try count(entityName: "TrackerOperation", context: stack.context)
        )
      }
    }

    func remove() {
      try? FileManager.default.removeItem(at: directory)
    }

    private func count(
      entityName: String,
      context: NSManagedObjectContext
    ) throws -> Int {
      try context.count(
        for: NSFetchRequest<NSFetchRequestResult>(entityName: entityName)
      )
    }
  }

  private enum TrackerProcessExitFixtureError: Error {
    case invalidOperationEnvelope
  }

  private struct TrackerProcessExitOperationEnvelope: Equatable, Sendable {
    let id: UUID
    let kind: String
    let commandPayloadVersion: Int64
    let commandPayload: Data
    let outcomePayloadVersion: Int64
    let outcomePayload: Data
    let recordedAt: Date
  }

  private struct TrackerProcessExitRowCounts: Equatable, Sendable {
    let items: Int
    let sessions: Int
    let logEvents: Int
    let lifecycleEvents: Int
    let operations: Int
  }

  private func processExitCommandID(_ suffix: String) -> CommandID {
    CommandID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-\(suffix)")!)
  }
#endif
