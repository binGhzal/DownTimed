import CoreData
import DownTimedApplication
import DownTimedDomain
import Foundation

enum CoreDataTrackerWriteRepository {
  private static let payloadVersion: Int64 = 1

  private struct CaptureOutcomeWireV1: Codable, Equatable, Sendable {
    let commandID: UUID
    let itemID: UUID
    let committedAt: Date

    init(_ payload: CoreDataCaptureSuccessPayload) {
      commandID = payload.commandID.rawValue
      itemID = payload.itemID.rawValue
      committedAt = payload.committedAt
    }

    var payload: CoreDataCaptureSuccessPayload {
      CoreDataCaptureSuccessPayload(
        commandID: CommandID(rawValue: commandID),
        itemID: LibraryItemID(rawValue: itemID),
        committedAt: committedAt
      )
    }
  }

  static func operation(
    id: UUID,
    context: NSManagedObjectContext
  ) throws -> NSManagedObject? {
    try fetchOne(entityName: "TrackerOperation", id: id, context: context)
  }

  static func insertOperation<CommandPayload, Success>(
    id: UUID,
    kind: CoreDataTrackerOperationKind,
    commandPayload: CommandPayload,
    outcome: CoreDataStoredOutcome<Success>,
    recordedAt: Date,
    context: NSManagedObjectContext
  ) throws
  where
    CommandPayload: Codable & Equatable & Sendable,
    Success: Codable & Equatable & Sendable
  {
    guard recordedAt.timeIntervalSinceReferenceDate.isFinite else {
      throw CoreDataTrackerStoreError.invalidConfiguration
    }
    let operation = NSEntityDescription.insertNewObject(
      forEntityName: "TrackerOperation",
      into: context
    )
    operation.setValue(id, forKey: "id")
    operation.setValue(kind.rawValue, forKey: "kind")
    operation.setValue(payloadVersion, forKey: "commandPayloadVersion")
    operation.setValue(try encode(commandPayload), forKey: "commandPayload")
    operation.setValue(payloadVersion, forKey: "outcomePayloadVersion")
    if kind == .captureItem {
      guard
        let captureOutcome = outcome
          as? CoreDataStoredOutcome<CoreDataCaptureSuccessPayload>,
        case .success(let success) = captureOutcome
      else {
        throw CoreDataTrackerStoreError.corruptStore
      }
      operation.setValue(
        try encode(CaptureOutcomeWireV1(success)),
        forKey: "outcomePayload"
      )
    } else {
      operation.setValue(try encode(outcome), forKey: "outcomePayload")
    }
    operation.setValue(recordedAt, forKey: "recordedAt")
  }

  static func capture(
    _ command: CaptureItemCommand,
    committedAt: Date,
    context: NSManagedObjectContext
  ) throws -> CoreDataStoredOutcome<CoreDataCaptureSuccessPayload> {
    let itemID = LibraryItemID(rawValue: command.id.rawValue)
    guard try libraryItem(id: itemID.rawValue, context: context) == nil else {
      throw CoreDataTrackerStoreError.corruptStore
    }
    let item = NSEntityDescription.insertNewObject(
      forEntityName: "LibraryItem",
      into: context
    )
    item.setValue(itemID.rawValue, forKey: "id")
    item.setValue(command.title, forKey: "title")
    item.setValue("Added locally", forKey: "subtitle")
    item.setValue("Not started", forKey: "detail")
    item.setValue(command.kind.rawValue, forKey: "kindRawValue")
    item.setValue(nil, forKey: "progressFraction")
    item.setValue("captured-\(command.kind.rawValue)", forKey: "assetName")
    item.setValue(Int64(0), forKey: "trackingLifecycleRevision")
    item.setValue(LibraryVisibility.active.rawValue, forKey: "libraryVisibilityRawValue")
    item.setValue(committedAt, forKey: "createdAt")
    item.setValue(committedAt, forKey: "updatedAt")
    return .success(
      CoreDataCaptureSuccessPayload(
        commandID: command.id,
        itemID: itemID,
        committedAt: committedAt
      )
    )
  }

  static func startTracking(
    _ command: StartTrackingCommand,
    committedAt: Date,
    context: NSManagedObjectContext,
    itemRevisionDidRead: @Sendable () -> Void = {}
  ) throws -> CoreDataStoredOutcome<CoreDataStartSuccessPayload> {
    guard let item = try libraryItem(id: command.itemID.rawValue, context: context) else {
      return try failure(.itemNotFound(command.itemID))
    }
    var summary = try librarySummary(item)
    itemRevisionDidRead()
    let existingSession = try activeOrPausedSession(itemID: command.itemID, context: context)
    if existingSession != nil {
      context.refresh(item, mergeChanges: false)
      summary = try librarySummary(item)
    }
    guard summary.trackingLifecycleRevision == command.itemTrackingLifecycleBaseRevision else {
      return try failure(
        .staleItemTrackingLifecycleRevision(
          itemID: command.itemID,
          expected: command.itemTrackingLifecycleBaseRevision,
          actual: summary.trackingLifecycleRevision
        )
      )
    }
    if let existing = existingSession {
      return try failure(.activeSessionExists(existing.id))
    }
    let (resultingRevision, overflow) = summary.trackingLifecycleRevision.addingReportingOverflow(1)
    guard !overflow,
      resultingRevision >= 0,
      let storedRevision = Int64(exactly: resultingRevision)
    else {
      throw CoreDataTrackerStoreError.corruptStore
    }
    let sessionID = TrackingSessionID(rawValue: command.id.rawValue)
    guard try trackingSession(id: sessionID.rawValue, context: context) == nil,
      try lifecycleEvent(id: command.id.rawValue, context: context) == nil
    else {
      throw CoreDataTrackerStoreError.corruptStore
    }

    item.setValue(storedRevision, forKey: "trackingLifecycleRevision")
    let previousUpdatedAt = try finiteDate(item.value(forKey: "updatedAt"))
    item.setValue(max(previousUpdatedAt, committedAt), forKey: "updatedAt")

    let session = NSEntityDescription.insertNewObject(
      forEntityName: "TrackingSession",
      into: context
    )
    session.setValue(sessionID.rawValue, forKey: "id")
    session.setValue(command.itemID.rawValue, forKey: "itemID")
    session.setValue(command.mode.rawValue, forKey: "modeRawValue")
    session.setValue(TrackingSessionState.active.rawValue, forKey: "stateRawValue")
    session.setValue(command.effectiveAt, forKey: "startDate")
    session.setValue(Int64(0), forKey: "lifecycleRevision")
    session.setValue(
      Int64(ProgressProjectionBasis.emptyV1.revision), forKey: "progressProjectionRevision")
    session.setValue(
      ProgressProjectionBasis.emptyV1.digest.rawValue,
      forKey: "progressProjectionDigest"
    )
    session.setValue(committedAt, forKey: "createdAt")
    session.setValue(committedAt, forKey: "updatedAt")
    insertLifecycleEvent(
      id: command.id.rawValue,
      sessionID: sessionID,
      itemID: command.itemID,
      kind: "start",
      from: nil,
      to: .active,
      baseRevision: nil,
      resultingRevision: 0,
      progressBasis: .emptyV1,
      occurredAt: command.effectiveAt,
      recordedAt: committedAt,
      source: .app,
      context: context
    )

    let resultingItem = summary.settingTrackingLifecycleRevision(resultingRevision)
    return .success(
      CoreDataStartSuccessPayload(
        item: CoreDataMediaSummaryPayload(resultingItem),
        sessionID: sessionID,
        committedAt: committedAt,
        itemTrackingLifecycleRevision: resultingRevision
      )
    )
  }

  static func quickLog(
    _ command: QuickLogCommand,
    committedAt: Date,
    context: NSManagedObjectContext
  ) throws -> CoreDataStoredOutcome<CoreDataQuickLogSuccessPayload> {
    if case .localDate(let selected, selectedIn: let selectedTimeZone) = command.occurrence {
      guard let latestAllowed = LocalDate(instant: committedAt, in: selectedTimeZone) else {
        throw CoreDataTrackerStoreError.corruptStore
      }
      guard selected <= latestAllowed else {
        return try failure(
          .futureQuickLogDate(selected: selected, latestAllowed: latestAllowed)
        )
      }
    }
    guard let item = try libraryItem(id: command.itemID.rawValue, context: context) else {
      return try failure(.itemNotFound(command.itemID))
    }
    let summary = try librarySummary(item)
    let logEventID = LogEventID(rawValue: command.id.rawValue)
    guard try logEvent(id: logEventID.rawValue, context: context) == nil else {
      throw CoreDataTrackerStoreError.corruptStore
    }
    let event = NSEntityDescription.insertNewObject(
      forEntityName: "LogEvent",
      into: context
    )
    event.setValue(logEventID.rawValue, forKey: "id")
    event.setValue(command.itemID.rawValue, forKey: "itemID")
    event.setValue(summary.title, forKey: "title")
    event.setValue("Quick Log", forKey: "eventDescription")
    event.setValue(summary.kind.rawValue, forKey: "kindRawValue")
    event.setValue(summary.assetName, forKey: "assetName")
    event.setValue(command.source.rawValue, forKey: "sourceRawValue")
    event.setValue(committedAt, forKey: "recordedAt")
    setOccurrence(command.occurrence, on: event)
    return .success(
      CoreDataQuickLogSuccessPayload(
        itemID: command.itemID,
        logEventID: logEventID,
        committedAt: committedAt
      )
    )
  }

  static func pauseTracking(
    _ command: PauseTrackingCommand,
    committedAt: Date,
    context: NSManagedObjectContext
  ) throws -> CoreDataStoredOutcome<CoreDataTransitionSuccessPayload> {
    try transition(
      sessionID: command.sessionID,
      baseRevision: command.sessionLifecycleBaseRevision,
      progressBasis: command.progressBasis,
      occurredAt: command.occurredAt,
      source: command.source,
      commandID: command.id,
      requiredStates: [.active],
      requestedState: .paused,
      lifecycleKind: "pause",
      requiresEmptyJustEnjoyingSession: false,
      committedAt: committedAt,
      context: context
    )
  }

  static func resumeTracking(
    _ command: ResumeTrackingCommand,
    committedAt: Date,
    context: NSManagedObjectContext
  ) throws -> CoreDataStoredOutcome<CoreDataTransitionSuccessPayload> {
    try transition(
      sessionID: command.sessionID,
      baseRevision: command.sessionLifecycleBaseRevision,
      progressBasis: command.progressBasis,
      occurredAt: command.occurredAt,
      source: command.source,
      commandID: command.id,
      requiredStates: [.paused],
      requestedState: .active,
      lifecycleKind: "resume",
      requiresEmptyJustEnjoyingSession: false,
      committedAt: committedAt,
      context: context
    )
  }

  static func cancelEmptyTracking(
    _ command: CancelEmptyTrackingCommand,
    committedAt: Date,
    context: NSManagedObjectContext
  ) throws -> CoreDataStoredOutcome<CoreDataTransitionSuccessPayload> {
    try transition(
      sessionID: command.sessionID,
      baseRevision: command.sessionLifecycleBaseRevision,
      progressBasis: command.progressBasis,
      occurredAt: command.occurredAt,
      source: command.source,
      commandID: command.id,
      requiredStates: [.active, .paused],
      requestedState: .cancelled,
      lifecycleKind: "cancel",
      requiresEmptyJustEnjoyingSession: true,
      committedAt: committedAt,
      context: context
    )
  }

  static func replayCapture(
    _ command: CaptureItemCommand,
    operation: NSManagedObject,
    context: NSManagedObjectContext
  ) throws -> CoreDataStoredOutcome<CoreDataCaptureSuccessPayload> {
    let (outcome, recordedAt) =
      try decodeCaptureEnvelope(
        operation: operation,
        commandID: command.id,
        expectedCommand: CoreDataCaptureCommandPayload(command)
      )
    guard case .success(let success) = outcome,
      success.commandID == command.id,
      success.itemID.rawValue == command.id.rawValue,
      success.committedAt == recordedAt,
      success.committedAt.timeIntervalSinceReferenceDate.isFinite,
      let item = try libraryItem(id: success.itemID.rawValue, context: context)
    else {
      throw CoreDataTrackerStoreError.corruptStore
    }
    let summary = try librarySummary(item)
    guard summary.itemID == success.itemID else {
      throw CoreDataTrackerStoreError.corruptStore
    }
    return outcome
  }

  static func replayStart(
    _ command: StartTrackingCommand,
    operation: NSManagedObject,
    context: NSManagedObjectContext
  ) throws -> CoreDataStoredOutcome<CoreDataStartSuccessPayload> {
    let (outcome, recordedAt): (CoreDataStoredOutcome<CoreDataStartSuccessPayload>, Date) =
      try decodeEnvelope(
        operation: operation,
        expectedKind: .startTracking,
        commandID: command.id,
        expectedCommand: CoreDataStartCommandPayload(command)
      )
    switch outcome {
    case .failure(let failure):
      guard validStartFailure(failure, command: command) else {
        throw CoreDataTrackerStoreError.corruptStore
      }
      if case .activeSessionExists(let sessionID) = failure {
        guard
          let session = try trackingSession(id: sessionID.rawValue, context: context),
          try trackingSessionSummary(session, context: context).itemID == command.itemID
        else {
          throw CoreDataTrackerStoreError.corruptStore
        }
      }
    case .success(let success):
      guard success.committedAt == recordedAt,
        success.committedAt.timeIntervalSinceReferenceDate.isFinite,
        success.sessionID.rawValue == command.id.rawValue,
        success.item.id == command.itemID,
        success.itemTrackingLifecycleRevision == success.item.trackingLifecycleRevision,
        success.itemTrackingLifecycleRevision >= 0,
        success.item.progressFraction?.isFinite != false,
        let item = try libraryItem(id: command.itemID.rawValue, context: context),
        let session = try trackingSession(id: success.sessionID.rawValue, context: context),
        let event = try lifecycleEvent(id: command.id.rawValue, context: context)
      else {
        throw CoreDataTrackerStoreError.corruptStore
      }
      let currentItem = try librarySummary(item)
      let currentSession = try trackingSessionSummary(session, context: context)
      guard currentItem.id == success.item.id,
        currentItem.trackingLifecycleRevision >= success.itemTrackingLifecycleRevision,
        currentSession.id == success.sessionID,
        currentSession.itemID == command.itemID,
        currentSession.mode == command.mode,
        currentSession.startDate == command.effectiveAt,
        currentSession.lifecycleRevision >= 0,
        try validLifecycleEvent(
          event,
          id: command.id.rawValue,
          sessionID: success.sessionID,
          itemID: command.itemID,
          kind: "start",
          from: nil,
          to: .active,
          baseRevision: nil,
          resultingRevision: 0,
          progressBasis: .emptyV1,
          occurredAt: command.effectiveAt,
          recordedAt: success.committedAt,
          source: .app
        )
      else {
        throw CoreDataTrackerStoreError.corruptStore
      }
    }
    return outcome
  }

  static func replayQuickLog(
    _ command: QuickLogCommand,
    operation: NSManagedObject,
    context: NSManagedObjectContext
  ) throws -> CoreDataStoredOutcome<CoreDataQuickLogSuccessPayload> {
    let (outcome, recordedAt): (CoreDataStoredOutcome<CoreDataQuickLogSuccessPayload>, Date) =
      try decodeEnvelope(
        operation: operation,
        expectedKind: .quickLog,
        commandID: command.id,
        expectedCommand: CoreDataQuickLogCommandPayload(command)
      )
    switch outcome {
    case .failure(let failure):
      guard validQuickLogFailure(failure, command: command, recordedAt: recordedAt) else {
        throw CoreDataTrackerStoreError.corruptStore
      }
    case .success(let success):
      guard success.itemID == command.itemID,
        success.logEventID.rawValue == command.id.rawValue,
        success.committedAt == recordedAt,
        success.committedAt.timeIntervalSinceReferenceDate.isFinite,
        let event = try logEvent(id: success.logEventID.rawValue, context: context)
      else {
        throw CoreDataTrackerStoreError.corruptStore
      }
      let entry = try logbookEntry(event)
      guard entry.id == success.logEventID,
        entry.itemID == command.itemID,
        entry.occurrence == command.occurrence,
        entry.recordedAt == success.committedAt,
        event.value(forKey: "sourceRawValue") as? String == command.source.rawValue
      else {
        throw CoreDataTrackerStoreError.corruptStore
      }
    }
    return outcome
  }

  static func replayPause(
    _ command: PauseTrackingCommand,
    operation: NSManagedObject,
    context: NSManagedObjectContext
  ) throws -> CoreDataStoredOutcome<CoreDataTransitionSuccessPayload> {
    try replayTransition(
      operation: operation,
      expectedKind: .pauseTracking,
      commandID: command.id,
      expectedCommand: CoreDataTransitionCommandPayload(command),
      sessionID: command.sessionID,
      requestedState: .paused,
      lifecycleKind: "pause",
      context: context
    )
  }

  static func replayResume(
    _ command: ResumeTrackingCommand,
    operation: NSManagedObject,
    context: NSManagedObjectContext
  ) throws -> CoreDataStoredOutcome<CoreDataTransitionSuccessPayload> {
    try replayTransition(
      operation: operation,
      expectedKind: .resumeTracking,
      commandID: command.id,
      expectedCommand: CoreDataTransitionCommandPayload(command),
      sessionID: command.sessionID,
      requestedState: .active,
      lifecycleKind: "resume",
      context: context
    )
  }

  static func replayCancelEmpty(
    _ command: CancelEmptyTrackingCommand,
    operation: NSManagedObject,
    context: NSManagedObjectContext
  ) throws -> CoreDataStoredOutcome<CoreDataTransitionSuccessPayload> {
    try replayTransition(
      operation: operation,
      expectedKind: .cancelEmptyTracking,
      commandID: command.id,
      expectedCommand: CoreDataTransitionCommandPayload(command),
      sessionID: command.sessionID,
      requestedState: .cancelled,
      lifecycleKind: "cancel",
      context: context
    )
  }

  private static func transition(
    sessionID: TrackingSessionID,
    baseRevision: Int,
    progressBasis: ProgressProjectionBasis,
    occurredAt: Date,
    source: TrackerCommandSource,
    commandID: CommandID,
    requiredStates: Set<TrackingSessionState>,
    requestedState: TrackingSessionState,
    lifecycleKind: String,
    requiresEmptyJustEnjoyingSession: Bool,
    committedAt: Date,
    context: NSManagedObjectContext
  ) throws -> CoreDataStoredOutcome<CoreDataTransitionSuccessPayload> {
    guard let session = try trackingSession(id: sessionID.rawValue, context: context) else {
      return try failure(.sessionNotFound(sessionID))
    }
    let summary = try trackingSessionSummary(session, context: context)
    guard summary.lifecycleRevision == baseRevision else {
      return try failure(
        .staleSessionLifecycleRevision(
          sessionID: sessionID,
          expected: baseRevision,
          actual: summary.lifecycleRevision
        )
      )
    }
    guard summary.progressBasis.revision == progressBasis.revision else {
      return try failure(
        .staleProgressProjectionRevision(
          sessionID: sessionID,
          expected: progressBasis.revision,
          actual: summary.progressBasis.revision
        )
      )
    }
    guard summary.progressBasis.digest == progressBasis.digest else {
      return try failure(
        .progressProjectionConflict(
          sessionID: sessionID,
          expected: progressBasis.digest,
          actual: summary.progressBasis.digest
        )
      )
    }
    guard requiredStates.contains(summary.state) else {
      return try failure(
        .invalidSessionTransition(
          sessionID: sessionID,
          actual: summary.state,
          requested: requestedState
        )
      )
    }
    guard let current = try activeOrPausedSession(itemID: summary.itemID, context: context),
      current.id == summary.id
    else {
      throw CoreDataTrackerStoreError.corruptStore
    }
    if requiresEmptyJustEnjoyingSession {
      guard summary.mode == .justEnjoying else {
        return try failure(.unsupportedTrackingMode(sessionID: sessionID, actual: summary.mode))
      }
      guard summary.progressBasis == .emptyV1 else {
        return try failure(.sessionNotEmpty(sessionID))
      }
    }
    let (resultingRevision, overflow) = summary.lifecycleRevision.addingReportingOverflow(1)
    guard !overflow,
      resultingRevision >= 0,
      let storedRevision = Int64(exactly: resultingRevision),
      try lifecycleEvent(id: commandID.rawValue, context: context) == nil
    else {
      throw CoreDataTrackerStoreError.corruptStore
    }
    session.setValue(requestedState.rawValue, forKey: "stateRawValue")
    session.setValue(storedRevision, forKey: "lifecycleRevision")
    let previousUpdatedAt = try finiteDate(session.value(forKey: "updatedAt"))
    session.setValue(max(previousUpdatedAt, committedAt), forKey: "updatedAt")
    insertLifecycleEvent(
      id: commandID.rawValue,
      sessionID: sessionID,
      itemID: summary.itemID,
      kind: lifecycleKind,
      from: summary.state,
      to: requestedState,
      baseRevision: baseRevision,
      resultingRevision: resultingRevision,
      progressBasis: progressBasis,
      occurredAt: occurredAt,
      recordedAt: committedAt,
      source: source,
      context: context
    )
    return .success(
      CoreDataTransitionSuccessPayload(
        session: CoreDataTrackingSessionPayload(
          summary.transitioning(to: requestedState, lifecycleRevision: resultingRevision)
        ),
        committedAt: committedAt
      )
    )
  }

  private static func replayTransition(
    operation: NSManagedObject,
    expectedKind: CoreDataTrackerOperationKind,
    commandID: CommandID,
    expectedCommand: CoreDataTransitionCommandPayload,
    sessionID: TrackingSessionID,
    requestedState: TrackingSessionState,
    lifecycleKind: String,
    context: NSManagedObjectContext
  ) throws -> CoreDataStoredOutcome<CoreDataTransitionSuccessPayload> {
    let (outcome, recordedAt): (CoreDataStoredOutcome<CoreDataTransitionSuccessPayload>, Date) =
      try decodeEnvelope(
        operation: operation,
        expectedKind: expectedKind,
        commandID: commandID,
        expectedCommand: expectedCommand
      )
    switch outcome {
    case .failure(let failure):
      guard
        validTransitionFailure(
          failure,
          command: expectedCommand,
          requestedState: requestedState
        )
      else {
        throw CoreDataTrackerStoreError.corruptStore
      }
    case .success(let success):
      let receiptSession = success.session.summary
      let (expectedRevision, overflow) =
        expectedCommand.sessionLifecycleBaseRevision.addingReportingOverflow(1)
      let allowedFromStates: Set<String>
      switch expectedKind {
      case .pauseTracking:
        allowedFromStates = [TrackingSessionState.active.rawValue]
      case .resumeTracking:
        allowedFromStates = [TrackingSessionState.paused.rawValue]
      case .cancelEmptyTracking:
        allowedFromStates = [
          TrackingSessionState.active.rawValue,
          TrackingSessionState.paused.rawValue,
        ]
      case .captureItem, .startTracking, .quickLog:
        throw CoreDataTrackerStoreError.corruptStore
      }
      guard
        let storedFromRawValue = eventString(
          try lifecycleEvent(id: commandID.rawValue, context: context),
          key: "fromStateRawValue"
        ),
        let storedFrom = TrackingSessionState(rawValue: storedFromRawValue)
      else {
        throw CoreDataTrackerStoreError.corruptStore
      }
      guard success.committedAt == recordedAt,
        success.committedAt.timeIntervalSinceReferenceDate.isFinite,
        receiptSession.id == sessionID,
        receiptSession.state == requestedState,
        !overflow,
        receiptSession.lifecycleRevision == expectedRevision,
        receiptSession.progressBasis == expectedCommand.progressBasis,
        let session = try trackingSession(id: sessionID.rawValue, context: context),
        let event = try lifecycleEvent(id: commandID.rawValue, context: context)
      else {
        throw CoreDataTrackerStoreError.corruptStore
      }
      let current = try trackingSessionSummary(session, context: context)
      guard current.itemID == receiptSession.itemID,
        current.mode == receiptSession.mode,
        current.startDate == receiptSession.startDate,
        current.progressBasis == receiptSession.progressBasis,
        current.lifecycleRevision >= receiptSession.lifecycleRevision,
        allowedFromStates.contains(storedFromRawValue),
        try validLifecycleEvent(
          event,
          id: commandID.rawValue,
          sessionID: sessionID,
          itemID: receiptSession.itemID,
          kind: lifecycleKind,
          from: storedFrom,
          to: requestedState,
          baseRevision: expectedCommand.sessionLifecycleBaseRevision,
          resultingRevision: receiptSession.lifecycleRevision,
          progressBasis: receiptSession.progressBasis,
          occurredAt: expectedCommand.occurredAt,
          recordedAt: success.committedAt,
          source: expectedCommand.source
        )
      else {
        throw CoreDataTrackerStoreError.corruptStore
      }
    }
    return outcome
  }

  private static func decodeEnvelope<CommandPayload, Success>(
    operation: NSManagedObject,
    expectedKind: CoreDataTrackerOperationKind,
    commandID: CommandID,
    expectedCommand: CommandPayload
  ) throws -> (CoreDataStoredOutcome<Success>, Date)
  where
    CommandPayload: Codable & Equatable & Sendable,
    Success: Codable & Equatable & Sendable
  {
    guard uuid(operation.value(forKey: "id")) == commandID.rawValue else {
      throw CoreDataTrackerStoreError.corruptStore
    }
    guard try persistedOperationKind(operation) == expectedKind else {
      throw TrackerCommandError.idempotencyConflict(commandID)
    }
    guard integer64(operation.value(forKey: "commandPayloadVersion")) == payloadVersion,
      integer64(operation.value(forKey: "outcomePayloadVersion")) == payloadVersion,
      let commandData = operation.value(forKey: "commandPayload") as? Data,
      let outcomeData = operation.value(forKey: "outcomePayload") as? Data
    else {
      throw CoreDataTrackerStoreError.corruptStore
    }
    let persistedCommand: CommandPayload
    let outcome: CoreDataStoredOutcome<Success>
    do {
      persistedCommand = try decode(CommandPayload.self, from: commandData)
      outcome = try decode(CoreDataStoredOutcome<Success>.self, from: outcomeData)
    } catch {
      throw CoreDataTrackerStoreError.corruptStore
    }
    guard persistedCommand == expectedCommand else {
      throw TrackerCommandError.idempotencyConflict(commandID)
    }
    return (outcome, try finiteDate(operation.value(forKey: "recordedAt")))
  }

  private static func decodeCaptureEnvelope(
    operation: NSManagedObject,
    commandID: CommandID,
    expectedCommand: CoreDataCaptureCommandPayload
  ) throws -> (CoreDataStoredOutcome<CoreDataCaptureSuccessPayload>, Date) {
    guard uuid(operation.value(forKey: "id")) == commandID.rawValue else {
      throw CoreDataTrackerStoreError.corruptStore
    }
    guard try persistedOperationKind(operation) == .captureItem else {
      throw TrackerCommandError.idempotencyConflict(commandID)
    }
    guard integer64(operation.value(forKey: "commandPayloadVersion")) == payloadVersion,
      integer64(operation.value(forKey: "outcomePayloadVersion")) == payloadVersion,
      let commandData = operation.value(forKey: "commandPayload") as? Data,
      let outcomeData = operation.value(forKey: "outcomePayload") as? Data
    else {
      throw CoreDataTrackerStoreError.corruptStore
    }
    let persistedCommand: CoreDataCaptureCommandPayload
    let outcome: CaptureOutcomeWireV1
    do {
      persistedCommand = try decode(CoreDataCaptureCommandPayload.self, from: commandData)
      outcome = try decode(CaptureOutcomeWireV1.self, from: outcomeData)
    } catch {
      throw CoreDataTrackerStoreError.corruptStore
    }
    guard persistedCommand == expectedCommand else {
      throw TrackerCommandError.idempotencyConflict(commandID)
    }
    return (
      .success(outcome.payload),
      try finiteDate(operation.value(forKey: "recordedAt"))
    )
  }

  private static func persistedOperationKind(
    _ operation: NSManagedObject
  ) throws -> CoreDataTrackerOperationKind {
    guard let rawValue = operation.value(forKey: "kind") as? String,
      let kind = CoreDataTrackerOperationKind(rawValue: rawValue)
    else {
      throw CoreDataTrackerStoreError.corruptStore
    }
    return kind
  }

  private static func insertLifecycleEvent(
    id: UUID,
    sessionID: TrackingSessionID,
    itemID: LibraryItemID,
    kind: String,
    from: TrackingSessionState?,
    to: TrackingSessionState,
    baseRevision: Int?,
    resultingRevision: Int,
    progressBasis: ProgressProjectionBasis,
    occurredAt: Date,
    recordedAt: Date,
    source: TrackerCommandSource,
    context: NSManagedObjectContext
  ) {
    let event = NSEntityDescription.insertNewObject(
      forEntityName: "SessionLifecycleEvent",
      into: context
    )
    event.setValue(id, forKey: "id")
    event.setValue(sessionID.rawValue, forKey: "sessionID")
    event.setValue(itemID.rawValue, forKey: "itemID")
    event.setValue(kind, forKey: "kindRawValue")
    event.setValue(from?.rawValue, forKey: "fromStateRawValue")
    event.setValue(to.rawValue, forKey: "toStateRawValue")
    event.setValue(baseRevision.map { Int64($0) }, forKey: "baseLifecycleRevision")
    event.setValue(Int64(resultingRevision), forKey: "resultingLifecycleRevision")
    event.setValue(Int64(progressBasis.revision), forKey: "progressProjectionRevision")
    event.setValue(progressBasis.digest.rawValue, forKey: "progressProjectionDigest")
    event.setValue(occurredAt, forKey: "occurredAt")
    event.setValue(recordedAt, forKey: "recordedAt")
    event.setValue(source.rawValue, forKey: "sourceRawValue")
  }

  private static func validLifecycleEvent(
    _ event: NSManagedObject,
    id: UUID,
    sessionID: TrackingSessionID,
    itemID: LibraryItemID,
    kind: String,
    from: TrackingSessionState?,
    to: TrackingSessionState,
    baseRevision: Int?,
    resultingRevision: Int,
    progressBasis: ProgressProjectionBasis,
    occurredAt: Date?,
    recordedAt: Date,
    source: TrackerCommandSource?
  ) throws -> Bool {
    guard uuid(event.value(forKey: "id")) == id,
      uuid(event.value(forKey: "sessionID")) == sessionID.rawValue,
      uuid(event.value(forKey: "itemID")) == itemID.rawValue,
      event.value(forKey: "kindRawValue") as? String == kind,
      event.value(forKey: "toStateRawValue") as? String == to.rawValue,
      integer(event.value(forKey: "resultingLifecycleRevision")) == resultingRevision,
      integer(event.value(forKey: "progressProjectionRevision")) == progressBasis.revision,
      event.value(forKey: "progressProjectionDigest") as? Data == progressBasis.digest.rawValue,
      try finiteDate(event.value(forKey: "recordedAt")) == recordedAt
    else {
      return false
    }
    let storedFrom = event.value(forKey: "fromStateRawValue") as? String
    guard storedFrom == from?.rawValue else { return false }
    let storedBase = integer(event.value(forKey: "baseLifecycleRevision"))
    guard storedBase == baseRevision else { return false }
    if let occurredAt {
      guard try finiteDate(event.value(forKey: "occurredAt")) == occurredAt else { return false }
    } else {
      _ = try finiteDate(event.value(forKey: "occurredAt"))
    }
    if let source {
      guard event.value(forKey: "sourceRawValue") as? String == source.rawValue else {
        return false
      }
    } else if TrackerCommandSource(
      rawValue: event.value(forKey: "sourceRawValue") as? String ?? ""
    ) == nil {
      return false
    }
    return true
  }

  private static func setOccurrence(_ occurrence: LogOccurrence, on event: NSManagedObject) {
    switch occurrence {
    case .instant(let instant):
      event.setValue("instant", forKey: "occurrenceKindRawValue")
      event.setValue(instant, forKey: "occurredAt")
      event.setValue(nil, forKey: "localDateYear")
      event.setValue(nil, forKey: "localDateMonth")
      event.setValue(nil, forKey: "localDateDay")
      event.setValue(nil, forKey: "selectedTimeZoneID")
    case .localDate(let date, selectedIn: let timeZone):
      event.setValue("localDate", forKey: "occurrenceKindRawValue")
      event.setValue(nil, forKey: "occurredAt")
      event.setValue(Int64(date.year), forKey: "localDateYear")
      event.setValue(Int64(date.month), forKey: "localDateMonth")
      event.setValue(Int64(date.day), forKey: "localDateDay")
      event.setValue(timeZone.rawValue, forKey: "selectedTimeZoneID")
    }
  }

  private static func libraryItem(
    id: UUID,
    context: NSManagedObjectContext
  ) throws -> NSManagedObject? {
    try fetchOne(entityName: "LibraryItem", id: id, context: context)
  }

  private static func trackingSession(
    id: UUID,
    context: NSManagedObjectContext
  ) throws -> NSManagedObject? {
    try fetchOne(entityName: "TrackingSession", id: id, context: context)
  }

  private static func logEvent(
    id: UUID,
    context: NSManagedObjectContext
  ) throws -> NSManagedObject? {
    try fetchOne(entityName: "LogEvent", id: id, context: context)
  }

  private static func lifecycleEvent(
    id: UUID,
    context: NSManagedObjectContext
  ) throws -> NSManagedObject? {
    try fetchOne(entityName: "SessionLifecycleEvent", id: id, context: context)
  }

  private static func fetchOne(
    entityName: String,
    id: UUID,
    context: NSManagedObjectContext
  ) throws -> NSManagedObject? {
    let request = NSFetchRequest<NSManagedObject>(entityName: entityName)
    request.predicate = NSPredicate(format: "id == %@", id as NSUUID)
    request.fetchLimit = 2
    let rows = try context.fetch(request)
    guard rows.count <= 1 else { throw CoreDataTrackerStoreError.corruptStore }
    return rows.first
  }

  private static func activeOrPausedSession(
    itemID: LibraryItemID,
    context: NSManagedObjectContext
  ) throws -> TrackingSessionSummary? {
    let request = NSFetchRequest<NSManagedObject>(entityName: "TrackingSession")
    request.predicate = NSPredicate(
      format: "itemID == %@ AND stateRawValue IN %@",
      itemID.rawValue as NSUUID,
      [TrackingSessionState.active.rawValue, TrackingSessionState.paused.rawValue]
    )
    request.fetchLimit = 2
    let rows = try context.fetch(request)
    guard rows.count <= 1 else { throw CoreDataTrackerStoreError.corruptStore }
    return try rows.first.map { try trackingSessionSummary($0, context: context) }
  }

  private static func librarySummary(_ item: NSManagedObject) throws -> MediaSummary {
    guard let id = uuid(item.value(forKey: "id")),
      let title = item.value(forKey: "title") as? String,
      let subtitle = item.value(forKey: "subtitle") as? String,
      let detail = item.value(forKey: "detail") as? String,
      let kindRawValue = item.value(forKey: "kindRawValue") as? String,
      let kind = ContentKind(rawValue: kindRawValue),
      let assetName = item.value(forKey: "assetName") as? String,
      let revision = integer(item.value(forKey: "trackingLifecycleRevision")),
      revision >= 0,
      let visibilityRawValue = item.value(forKey: "libraryVisibilityRawValue") as? String,
      LibraryVisibility(rawValue: visibilityRawValue) != nil
    else {
      throw CoreDataTrackerStoreError.corruptStore
    }
    let createdAt = try finiteDate(item.value(forKey: "createdAt"))
    let updatedAt = try finiteDate(item.value(forKey: "updatedAt"))
    guard createdAt <= updatedAt else { throw CoreDataTrackerStoreError.corruptStore }
    let progressFraction = (item.value(forKey: "progressFraction") as? NSNumber)?.doubleValue
    guard progressFraction?.isFinite != false else {
      throw CoreDataTrackerStoreError.corruptStore
    }
    return MediaSummary(
      id: LibraryItemID(rawValue: id),
      title: title,
      subtitle: subtitle,
      detail: detail,
      kind: kind,
      progressFraction: progressFraction,
      assetName: assetName,
      trackingLifecycleRevision: revision
    )
  }

  private static func trackingSessionSummary(
    _ session: NSManagedObject,
    context: NSManagedObjectContext
  ) throws -> TrackingSessionSummary {
    guard let id = uuid(session.value(forKey: "id")),
      let itemID = uuid(session.value(forKey: "itemID")),
      let modeRawValue = session.value(forKey: "modeRawValue") as? String,
      let mode = TrackingMode(rawValue: modeRawValue),
      let stateRawValue = session.value(forKey: "stateRawValue") as? String,
      let state = TrackingSessionState(rawValue: stateRawValue),
      let lifecycleRevision = integer(session.value(forKey: "lifecycleRevision")),
      lifecycleRevision >= 0,
      let progressRevision = integer(session.value(forKey: "progressProjectionRevision")),
      progressRevision >= 0,
      let digestData = session.value(forKey: "progressProjectionDigest") as? Data,
      let digest = ProgressProjectionDigest(rawValue: digestData),
      let item = try libraryItem(id: itemID, context: context)
    else {
      throw CoreDataTrackerStoreError.corruptStore
    }
    let startDate = try finiteDate(session.value(forKey: "startDate"))
    let createdAt = try finiteDate(session.value(forKey: "createdAt"))
    let updatedAt = try finiteDate(session.value(forKey: "updatedAt"))
    guard createdAt <= updatedAt else { throw CoreDataTrackerStoreError.corruptStore }
    return TrackingSessionSummary(
      id: TrackingSessionID(rawValue: id),
      media: try librarySummary(item).hidingNumericProgress(),
      mode: mode,
      state: state,
      startDate: startDate,
      lifecycleRevision: lifecycleRevision,
      progressBasis: ProgressProjectionBasis(revision: progressRevision, digest: digest)
    )
  }

  private static func logbookEntry(_ event: NSManagedObject) throws -> LogbookEntry {
    guard let id = uuid(event.value(forKey: "id")),
      let itemID = uuid(event.value(forKey: "itemID")),
      let title = event.value(forKey: "title") as? String,
      let description = event.value(forKey: "eventDescription") as? String,
      let kindRawValue = event.value(forKey: "kindRawValue") as? String,
      let kind = ContentKind(rawValue: kindRawValue),
      let assetName = event.value(forKey: "assetName") as? String,
      TrackerCommandSource(
        rawValue: event.value(forKey: "sourceRawValue") as? String ?? ""
      ) != nil
    else {
      throw CoreDataTrackerStoreError.corruptStore
    }
    let occurrence: LogOccurrence
    switch event.value(forKey: "occurrenceKindRawValue") as? String {
    case "instant":
      guard event.value(forKey: "localDateYear") == nil,
        event.value(forKey: "localDateMonth") == nil,
        event.value(forKey: "localDateDay") == nil,
        event.value(forKey: "selectedTimeZoneID") == nil
      else {
        throw CoreDataTrackerStoreError.corruptStore
      }
      occurrence = .instant(try finiteDate(event.value(forKey: "occurredAt")))
    case "localDate":
      guard event.value(forKey: "occurredAt") == nil,
        let year = integer(event.value(forKey: "localDateYear")),
        let month = integer(event.value(forKey: "localDateMonth")),
        let day = integer(event.value(forKey: "localDateDay")),
        let date = LocalDate(year: year, month: month, day: day),
        let zoneRaw = event.value(forKey: "selectedTimeZoneID") as? String,
        let zone = TimeZoneID(rawValue: zoneRaw)
      else {
        throw CoreDataTrackerStoreError.corruptStore
      }
      occurrence = .localDate(date, selectedIn: zone)
    default:
      throw CoreDataTrackerStoreError.corruptStore
    }
    return LogbookEntry(
      id: LogEventID(rawValue: id),
      itemID: LibraryItemID(rawValue: itemID),
      title: title,
      eventDescription: description,
      occurrence: occurrence,
      recordedAt: try finiteDate(event.value(forKey: "recordedAt")),
      kind: kind,
      assetName: assetName
    )
  }

  private static func validStartFailure(
    _ failure: CoreDataStoredTrackerCommandError,
    command: StartTrackingCommand
  ) -> Bool {
    switch failure {
    case .itemNotFound(let itemID):
      return itemID == command.itemID
    case .staleItemTrackingLifecycleRevision(let itemID, let expected, let actual):
      return itemID == command.itemID
        && expected == command.itemTrackingLifecycleBaseRevision
        && actual >= 0
    case .activeSessionExists:
      return true
    default:
      return false
    }
  }

  private static func validQuickLogFailure(
    _ failure: CoreDataStoredTrackerCommandError,
    command: QuickLogCommand,
    recordedAt: Date
  ) -> Bool {
    switch failure {
    case .itemNotFound(let itemID):
      return itemID == command.itemID
    case .futureQuickLogDate(let selected, let latestAllowed):
      if case .localDate(let commandDate, selectedIn: let selectedTimeZone) = command.occurrence,
        let expectedLatest = LocalDate(instant: recordedAt, in: selectedTimeZone)
      {
        return selected == commandDate
          && selected > latestAllowed
          && latestAllowed == expectedLatest
      }
      return false
    default:
      return false
    }
  }

  private static func validTransitionFailure(
    _ failure: CoreDataStoredTrackerCommandError,
    command: CoreDataTransitionCommandPayload,
    requestedState: TrackingSessionState
  ) -> Bool {
    switch failure {
    case .sessionNotFound(let storedID),
      .sessionNotEmpty(let storedID):
      return storedID == command.sessionID
    case .staleSessionLifecycleRevision(let storedID, let expected, let actual):
      return storedID == command.sessionID
        && expected == command.sessionLifecycleBaseRevision
        && actual >= 0
    case .staleProgressProjectionRevision(let storedID, let expected, let actual):
      return storedID == command.sessionID
        && expected == command.progressBasis.revision
        && actual >= 0
    case .progressProjectionConflict(let storedID, let expected, _):
      return storedID == command.sessionID && expected == command.progressBasis.digest
    case .invalidSessionTransition(let storedID, _, let storedRequested):
      return storedID == command.sessionID && storedRequested == requestedState
    case .unsupportedTrackingMode(let storedID, _):
      return storedID == command.sessionID
    default:
      return false
    }
  }

  private static func eventString(_ event: NSManagedObject?, key: String) -> String? {
    event?.value(forKey: key) as? String
  }

  private static func failure<Success>(
    _ error: TrackerCommandError
  ) throws -> CoreDataStoredOutcome<Success>
  where Success: Codable & Equatable & Sendable {
    guard let stored = CoreDataStoredTrackerCommandError(error) else {
      throw CoreDataTrackerStoreError.corruptStore
    }
    return .failure(stored)
  }

  private static func finiteDate(_ value: Any?) throws -> Date {
    guard let date = value as? Date,
      date.timeIntervalSinceReferenceDate.isFinite
    else {
      throw CoreDataTrackerStoreError.corruptStore
    }
    return date
  }

  private static func integer(_ value: Any?) -> Int? {
    guard let rawValue = integer64(value) else { return nil }
    return Int(exactly: rawValue)
  }

  private static func integer64(_ value: Any?) -> Int64? {
    if let value = value as? Int64 { return value }
    if let value = value as? NSNumber { return value.int64Value }
    return nil
  }

  private static func uuid(_ value: Any?) -> UUID? {
    if let value = value as? UUID { return value }
    if let value = value as? NSUUID { return value as UUID }
    return nil
  }

  private static func encode<Value: Encodable>(_ value: Value) throws -> Data {
    do {
      return try JSONEncoder().encode(value)
    } catch {
      throw CoreDataTrackerStoreError.writeFailed
    }
  }

  private static func decode<Value: Decodable>(
    _ type: Value.Type,
    from data: Data
  ) throws -> Value {
    try JSONDecoder().decode(type, from: data)
  }
}
