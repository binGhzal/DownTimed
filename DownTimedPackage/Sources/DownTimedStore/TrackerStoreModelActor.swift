import DownTimedApplication
import DownTimedDomain
import Foundation
import SwiftData

@ModelActor
actor TrackerStoreModelActor {
  nonisolated static func nextSessionLifecycleRevision(after revision: Int) -> Int? {
    guard revision >= 0 else { return nil }
    let (nextRevision, overflowed) = revision.addingReportingOverflow(1)
    return overflowed ? nil : nextRevision
  }

  func prepare() throws {
    modelContext.autosaveEnabled = false

    do {
      let items = try modelContext.fetch(FetchDescriptor<StoredLibraryItem>())
      let sessions = try modelContext.fetch(FetchDescriptor<StoredTrackingSession>())
      let logEvents = try modelContext.fetch(FetchDescriptor<StoredLogEvent>())
      let operations = try modelContext.fetch(FetchDescriptor<StoredOperation>())
      let lifecycleEvents = try modelContext.fetch(
        FetchDescriptor<StoredSessionLifecycleEvent>()
      )
      try auditIntegrity(
        items: items,
        sessions: sessions,
        logEvents: logEvents,
        operations: operations,
        lifecycleEvents: lifecycleEvents
      )
    } catch let error as SwiftDataTrackerStoreError {
      throw error
    } catch {
      throw SwiftDataTrackerStoreError.readFailed
    }
  }

  func persistenceDiagnostics() -> TrackerStorePersistenceDiagnostics {
    TrackerStorePersistenceDiagnostics(autosaveEnabled: modelContext.autosaveEnabled)
  }

  func persistenceRowCounts() throws -> TrackerStoreRowCounts {
    do {
      return TrackerStoreRowCounts(
        libraryItems: try modelContext.fetchCount(FetchDescriptor<StoredLibraryItem>()),
        sessions: try modelContext.fetchCount(FetchDescriptor<StoredTrackingSession>()),
        logEvents: try modelContext.fetchCount(FetchDescriptor<StoredLogEvent>()),
        operations: try modelContext.fetchCount(FetchDescriptor<StoredOperation>()),
        lifecycleEvents: try modelContext.fetchCount(
          FetchDescriptor<StoredSessionLifecycleEvent>()
        )
      )
    } catch {
      throw SwiftDataTrackerStoreError.readFailed
    }
  }

  func libraryHome(limit: Int) throws -> LibraryHomeSnapshot {
    do {
      var descriptor = FetchDescriptor<StoredLibraryItem>(
        sortBy: [
          SortDescriptor(\StoredLibraryItem.updatedAt, order: .reverse),
          SortDescriptor(\StoredLibraryItem.id, order: .reverse),
        ]
      )
      descriptor.fetchLimit = limit
      let items = try modelContext.fetch(descriptor)
      let summaries = try items.reversed().map(librarySummary)
      return LibraryHomeSnapshot(upNext: nil, lists: [], recentlyActive: summaries)
    } catch let error as SwiftDataTrackerStoreError {
      throw error
    } catch {
      throw SwiftDataTrackerStoreError.readFailed
    }
  }

  func rootSnapshot(
    limit: Int,
    referenceDate: Date,
    timeZone: TimeZone
  ) throws -> TrackerRootSnapshot {
    TrackerRootSnapshot(
      library: try libraryHome(limit: limit),
      enjoying: try enjoying(limit: limit),
      logbook: try logbook(
        limit: limit,
        referenceDate: referenceDate,
        timeZone: timeZone
      )
    )
  }

  func libraryItemDetail(id: LibraryItemID) throws -> LibraryItemDetailSnapshot? {
    do {
      guard let item = try storedLibraryItem(id: id.rawValue) else {
        return nil
      }
      let currentSession = try activeOrPausedSession(itemID: id.rawValue)
        .map(trackingSessionSummary)
      return LibraryItemDetailSnapshot(
        item: try librarySummary(item),
        currentSession: currentSession
      )
    } catch let error as SwiftDataTrackerStoreError {
      throw error
    } catch {
      throw SwiftDataTrackerStoreError.readFailed
    }
  }

  func trackingSessionDetail(id: TrackingSessionID) throws -> TrackingSessionSummary? {
    do {
      guard let session = try storedTrackingSession(id: id.rawValue) else {
        return nil
      }
      return try trackingSessionSummary(session)
    } catch let error as SwiftDataTrackerStoreError {
      throw error
    } catch {
      throw SwiftDataTrackerStoreError.readFailed
    }
  }

  func logEventDetail(id: LogEventID) throws -> LogbookEntry? {
    do {
      guard let event = try storedLogEvent(id: id.rawValue) else {
        return nil
      }
      return try logbookEntry(event)
    } catch let error as SwiftDataTrackerStoreError {
      throw error
    } catch {
      throw SwiftDataTrackerStoreError.readFailed
    }
  }

  func enjoying(limit: Int) throws -> EnjoyingSnapshot {
    do {
      let activeState = TrackingSessionState.active.rawValue
      let pausedState = TrackingSessionState.paused.rawValue
      var descriptor = FetchDescriptor<StoredTrackingSession>(
        predicate: #Predicate { session in
          session.stateRawValue == activeState || session.stateRawValue == pausedState
        },
        sortBy: [
          SortDescriptor(\StoredTrackingSession.createdAt, order: .reverse),
          SortDescriptor(\StoredTrackingSession.id, order: .reverse),
        ]
      )
      descriptor.fetchLimit = limit
      let storedSessions = try modelContext.fetch(descriptor)
      var inProgress: [TrackingSessionSummary] = []
      var paused: [TrackingSessionSummary] = []
      var activeOrPausedItems: Set<UUID> = []

      for storedSession in storedSessions.reversed() {
        let session = try trackingSessionSummary(storedSession)
        switch session.state {
        case .active:
          guard activeOrPausedItems.insert(session.itemID.rawValue).inserted else {
            throw SwiftDataTrackerStoreError.corruptStore
          }
          inProgress.append(session)
        case .paused:
          guard activeOrPausedItems.insert(session.itemID.rawValue).inserted else {
            throw SwiftDataTrackerStoreError.corruptStore
          }
          paused.append(session)
        case .planned, .completed, .abandoned, .cancelled:
          continue
        }
      }
      return EnjoyingSnapshot(continueItem: nil, inProgress: inProgress, paused: paused)
    } catch let error as SwiftDataTrackerStoreError {
      throw error
    } catch {
      throw SwiftDataTrackerStoreError.readFailed
    }
  }

  func logbook(limit: Int, referenceDate: Date, timeZone: TimeZone) throws -> LogbookSnapshot {
    guard referenceDate.timeIntervalSinceReferenceDate.isFinite else {
      throw SwiftDataTrackerStoreError.invalidConfiguration
    }
    do {
      guard let projectionTimeZone = TimeZoneID(rawValue: timeZone.identifier),
        let referenceLocalDate = LocalDate(
          instant: referenceDate,
          in: projectionTimeZone
        )
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      let projectedEntries = try modelContext.fetch(FetchDescriptor<StoredLogEvent>())
        .map { event in
          let entry = try logbookEntry(event)
          return (
            entry: entry,
            localDate: try projectedLocalDate(
              occurrence: entry.occurrence,
              projectionTimeZone: projectionTimeZone
            ),
            orderingDate: occurrenceOrderingDate(entry)
          )
        }
      let orderedEntries = projectedEntries.sorted { lhs, rhs in
        if lhs.localDate != rhs.localDate {
          return lhs.localDate > rhs.localDate
        }
        if lhs.orderingDate != rhs.orderingDate {
          return lhs.orderingDate > rhs.orderingDate
        }
        if lhs.entry.recordedAt != rhs.entry.recordedAt {
          return lhs.entry.recordedAt > rhs.entry.recordedAt
        }
        return lhs.entry.id.rawValue.uuidString > rhs.entry.id.rawValue.uuidString
      }
      let sections = logbookSections(
        entries: Array(orderedEntries.prefix(limit)),
        referenceDate: referenceLocalDate
      )
      let monthCount = projectedEntries.count {
        $0.localDate.year == referenceLocalDate.year
          && $0.localDate.month == referenceLocalDate.month
      }
      let yearCount = projectedEntries.count {
        $0.localDate.year == referenceLocalDate.year
      }
      let month = monthName(referenceLocalDate.month)
      return LogbookSnapshot(
        sections: sections,
        monthSummary: "\(monthCount) \(entryNoun(count: monthCount)) in \(month)",
        yearSummary:
          "\(yearCount) \(entryNoun(count: yearCount)) in \(referenceLocalDate.year)"
      )
    } catch let error as SwiftDataTrackerStoreError {
      throw error
    } catch {
      throw SwiftDataTrackerStoreError.readFailed
    }
  }

  func capture(
    _ command: CaptureItemCommand,
    committedAt: Date,
    faultInjector: @Sendable (TrackerStoreFaultPoint, UUID) throws -> Void
  ) throws -> CommandReceipt {
    guard committedAt.timeIntervalSinceReferenceDate.isFinite else {
      throw SwiftDataTrackerStoreError.invalidConfiguration
    }
    if let operation = try storedOperation(id: command.id.rawValue) {
      return try operation.replayCapture(command)
    }
    guard try storedLibraryItem(id: command.id.rawValue) == nil else {
      throw SwiftDataTrackerStoreError.corruptStore
    }

    try invokeFault(
      .beforeTransaction,
      commandID: command.id.rawValue,
      faultInjector: faultInjector
    )

    let itemID = LibraryItemID(rawValue: command.id.rawValue)
    let receipt = CommandReceipt(
      commandID: command.id,
      itemID: itemID,
      committedAt: committedAt
    )
    let item = StoredLibraryItem(
      id: itemID.rawValue,
      title: command.title,
      kindRawValue: command.kind.rawValue,
      trackingLifecycleRevision: 0,
      createdAt: committedAt,
      updatedAt: committedAt
    )
    let operation = StoredOperation.captureSuccess(command: command, receipt: receipt)

    do {
      try modelContext.transaction {
        modelContext.insert(item)
        modelContext.insert(operation)
        try faultInjector(.insideTransaction, command.id.rawValue)
      }
    } catch {
      modelContext.rollback()
      throw SwiftDataTrackerStoreError.writeFailed
    }

    try invokeFault(
      .afterTransaction,
      commandID: command.id.rawValue,
      faultInjector: faultInjector
    )
    return receipt
  }

  func startTracking(
    _ command: StartTrackingCommand,
    committedAt: Date,
    faultInjector: @Sendable (TrackerStoreFaultPoint, UUID) throws -> Void
  ) throws -> StartTrackingReceipt {
    guard command.effectiveAt.timeIntervalSinceReferenceDate.isFinite else {
      throw TrackerCommandError.nonFiniteTimestamp(command.id)
    }
    guard committedAt.timeIntervalSinceReferenceDate.isFinite else {
      throw SwiftDataTrackerStoreError.invalidConfiguration
    }
    if let operation = try storedOperation(id: command.id.rawValue) {
      return try operation.replayStart(command)
    }

    try invokeFault(
      .beforeTransaction,
      commandID: command.id.rawValue,
      faultInjector: faultInjector
    )

    var result: Result<StartTrackingReceipt, TrackerCommandError>?
    do {
      try modelContext.transaction {
        guard let item = try storedLibraryItem(id: command.itemID.rawValue) else {
          let error = TrackerCommandError.itemNotFound(command.itemID)
          modelContext.insert(
            try StoredOperation.startFailure(
              command: command,
              error: error,
              recordedAt: committedAt
            )
          )
          result = .failure(error)
          try faultInjector(.insideTransaction, command.id.rawValue)
          return
        }
        guard
          item.trackingLifecycleRevision
            == command.itemTrackingLifecycleBaseRevision
        else {
          let error = TrackerCommandError.staleItemTrackingLifecycleRevision(
            itemID: command.itemID,
            expected: command.itemTrackingLifecycleBaseRevision,
            actual: item.trackingLifecycleRevision
          )
          modelContext.insert(
            try StoredOperation.startFailure(
              command: command,
              error: error,
              recordedAt: committedAt
            )
          )
          result = .failure(error)
          try faultInjector(.insideTransaction, command.id.rawValue)
          return
        }
        if let existingSession = try activeOrPausedSession(itemID: command.itemID.rawValue) {
          let error = TrackerCommandError.activeSessionExists(
            TrackingSessionID(rawValue: existingSession.id)
          )
          modelContext.insert(
            try StoredOperation.startFailure(
              command: command,
              error: error,
              recordedAt: committedAt
            )
          )
          result = .failure(error)
          try faultInjector(.insideTransaction, command.id.rawValue)
          return
        }
        guard
          let resultingRevision = Self.nextSessionLifecycleRevision(
            after: item.trackingLifecycleRevision
          )
        else {
          throw SwiftDataTrackerStoreError.corruptStore
        }
        guard try storedTrackingSession(id: command.id.rawValue) == nil else {
          throw SwiftDataTrackerStoreError.corruptStore
        }

        let resultingItem = try librarySummary(item)
          .settingTrackingLifecycleRevision(resultingRevision)
        let sessionID = TrackingSessionID(rawValue: command.id.rawValue)
        let receipt = StartTrackingReceipt(
          command: command,
          item: resultingItem,
          sessionID: sessionID,
          committedAt: committedAt,
          itemTrackingLifecycleRevision: resultingRevision
        )
        item.trackingLifecycleRevision = resultingRevision
        item.updatedAt = max(item.updatedAt, committedAt)
        let session = StoredTrackingSession(
          id: sessionID.rawValue,
          itemID: command.itemID.rawValue,
          modeRawValue: command.mode.rawValue,
          stateRawValue: TrackingSessionState.active.rawValue,
          startDate: command.effectiveAt,
          lifecycleRevision: 0,
          progressProjectionRevision: ProgressProjectionBasis.emptyV1.revision,
          progressProjectionDigest: ProgressProjectionBasis.emptyV1.digest.rawValue,
          createdAt: committedAt
        )
        modelContext.insert(session)
        modelContext.insert(
          StoredSessionLifecycleEvent(
            id: command.id.rawValue,
            sessionID: sessionID.rawValue,
            itemID: command.itemID.rawValue,
            kindRawValue: StoredSessionLifecycleKind.start.rawValue,
            fromStateRawValue: nil,
            toStateRawValue: TrackingSessionState.active.rawValue,
            baseLifecycleRevision: nil,
            resultingLifecycleRevision: 0,
            progressProjectionRevision: ProgressProjectionBasis.emptyV1.revision,
            progressProjectionDigest: ProgressProjectionBasis.emptyV1.digest.rawValue,
            occurredAt: command.effectiveAt,
            recordedAt: committedAt,
            sourceRawValue: TrackerCommandSource.app.rawValue
          )
        )
        modelContext.insert(StoredOperation.startSuccess(command: command, receipt: receipt))
        result = .success(receipt)
        try faultInjector(.insideTransaction, command.id.rawValue)
      }
    } catch let error as SwiftDataTrackerStoreError {
      modelContext.rollback()
      throw error
    } catch {
      modelContext.rollback()
      throw SwiftDataTrackerStoreError.writeFailed
    }

    guard let result else {
      throw SwiftDataTrackerStoreError.corruptStore
    }
    try invokeFault(
      .afterTransaction,
      commandID: command.id.rawValue,
      faultInjector: faultInjector
    )
    return try result.get()
  }

  func quickLog(
    _ command: QuickLogCommand,
    committedAt: Date,
    faultInjector: @Sendable (TrackerStoreFaultPoint, UUID) throws -> Void
  ) throws -> QuickLogReceipt {
    if case .instant(let instant) = command.occurrence,
      !instant.timeIntervalSinceReferenceDate.isFinite
    {
      throw TrackerCommandError.nonFiniteTimestamp(command.id)
    }
    guard committedAt.timeIntervalSinceReferenceDate.isFinite else {
      throw SwiftDataTrackerStoreError.invalidConfiguration
    }
    if let operation = try storedOperation(id: command.id.rawValue) {
      return try operation.replayQuickLog(command)
    }

    try invokeFault(
      .beforeTransaction,
      commandID: command.id.rawValue,
      faultInjector: faultInjector
    )

    var result: Result<QuickLogReceipt, TrackerCommandError>?
    do {
      try modelContext.transaction {
        if case .localDate(let selectedDate, let selectedTimeZone) = command.occurrence {
          guard
            let latestAllowed = LocalDate(
              instant: committedAt,
              in: selectedTimeZone
            )
          else {
            throw SwiftDataTrackerStoreError.corruptStore
          }
          if selectedDate > latestAllowed {
            let error = TrackerCommandError.futureQuickLogDate(
              selected: selectedDate,
              latestAllowed: latestAllowed
            )
            modelContext.insert(
              StoredOperation.quickLogFutureDateFailure(
                command: command,
                latestAllowed: latestAllowed,
                recordedAt: committedAt
              )
            )
            result = .failure(error)
            try faultInjector(.insideTransaction, command.id.rawValue)
            return
          }
        }
        guard let item = try storedLibraryItem(id: command.itemID.rawValue) else {
          let error = TrackerCommandError.itemNotFound(command.itemID)
          modelContext.insert(
            StoredOperation.quickLogFailure(
              command: command,
              missingItemID: command.itemID,
              recordedAt: committedAt
            )
          )
          result = .failure(error)
          try faultInjector(.insideTransaction, command.id.rawValue)
          return
        }
        guard try storedLogEvent(id: command.id.rawValue) == nil else {
          throw SwiftDataTrackerStoreError.corruptStore
        }
        let summary = try librarySummary(item)
        let logEventID = LogEventID(rawValue: command.id.rawValue)
        let receipt = QuickLogReceipt(
          command: command,
          itemID: command.itemID,
          logEventID: logEventID,
          committedAt: committedAt
        )
        modelContext.insert(
          StoredLogEvent(
            id: logEventID.rawValue,
            itemID: command.itemID.rawValue,
            title: summary.title,
            eventDescription: "Quick Log",
            kindRawValue: summary.kind.rawValue,
            assetName: summary.assetName,
            occurrence: command.occurrence,
            source: command.source,
            recordedAt: committedAt
          )
        )
        modelContext.insert(StoredOperation.quickLogSuccess(command: command, receipt: receipt))
        result = .success(receipt)
        try faultInjector(.insideTransaction, command.id.rawValue)
      }
    } catch let error as SwiftDataTrackerStoreError {
      modelContext.rollback()
      throw error
    } catch {
      modelContext.rollback()
      throw SwiftDataTrackerStoreError.writeFailed
    }

    guard let result else {
      throw SwiftDataTrackerStoreError.corruptStore
    }
    try invokeFault(
      .afterTransaction,
      commandID: command.id.rawValue,
      faultInjector: faultInjector
    )
    return try result.get()
  }

  func pauseTracking(
    _ command: PauseTrackingCommand,
    committedAt: Date,
    faultInjector: @Sendable (TrackerStoreFaultPoint, UUID) throws -> Void
  ) throws -> PauseTrackingReceipt {
    try validateSessionTransitionTimestamps(
      commandID: command.id,
      occurredAt: command.occurredAt,
      committedAt: committedAt
    )
    if let operation = try storedOperation(id: command.id.rawValue) {
      return try operation.replayPause(command)
    }
    let session = try changeSessionState(
      .pause(command),
      from: [.active],
      to: .paused,
      lifecycleKind: .pause,
      committedAt: committedAt,
      faultInjector: faultInjector
    )
    return PauseTrackingReceipt(command: command, session: session, committedAt: committedAt)
  }

  func resumeTracking(
    _ command: ResumeTrackingCommand,
    committedAt: Date,
    faultInjector: @Sendable (TrackerStoreFaultPoint, UUID) throws -> Void
  ) throws -> ResumeTrackingReceipt {
    try validateSessionTransitionTimestamps(
      commandID: command.id,
      occurredAt: command.occurredAt,
      committedAt: committedAt
    )
    if let operation = try storedOperation(id: command.id.rawValue) {
      return try operation.replayResume(command)
    }
    let session = try changeSessionState(
      .resume(command),
      from: [.paused],
      to: .active,
      lifecycleKind: .resume,
      committedAt: committedAt,
      faultInjector: faultInjector
    )
    return ResumeTrackingReceipt(command: command, session: session, committedAt: committedAt)
  }

  func cancelEmptyTracking(
    _ command: CancelEmptyTrackingCommand,
    committedAt: Date,
    faultInjector: @Sendable (TrackerStoreFaultPoint, UUID) throws -> Void
  ) throws -> CancelEmptyTrackingReceipt {
    try validateSessionTransitionTimestamps(
      commandID: command.id,
      occurredAt: command.occurredAt,
      committedAt: committedAt
    )
    if let operation = try storedOperation(id: command.id.rawValue) {
      return try operation.replayCancelEmpty(command)
    }
    let session = try changeSessionState(
      .cancelEmpty(command),
      from: [.active, .paused],
      to: .cancelled,
      lifecycleKind: .cancel,
      requiresEmptyJustEnjoyingSession: true,
      committedAt: committedAt,
      faultInjector: faultInjector
    )
    return CancelEmptyTrackingReceipt(
      command: command,
      session: session,
      committedAt: committedAt
    )
  }

  private func changeSessionState(
    _ command: StoredSessionTransitionRequest,
    from expectedStates: [TrackingSessionState],
    to requestedState: TrackingSessionState,
    lifecycleKind: StoredSessionLifecycleKind,
    requiresEmptyJustEnjoyingSession: Bool = false,
    committedAt: Date,
    faultInjector: @Sendable (TrackerStoreFaultPoint, UUID) throws -> Void
  ) throws -> TrackingSessionSummary {
    try invokeFault(
      .beforeTransaction,
      commandID: command.id.rawValue,
      faultInjector: faultInjector
    )

    var result: Result<TrackingSessionSummary, TrackerCommandError>?
    do {
      try modelContext.transaction {
        guard let session = try storedTrackingSession(id: command.sessionID.rawValue) else {
          let error = TrackerCommandError.sessionNotFound(command.sessionID)
          modelContext.insert(try command.failureOperation(error, recordedAt: committedAt))
          result = .failure(error)
          try faultInjector(.insideTransaction, command.id.rawValue)
          return
        }
        guard session.lifecycleRevision == command.sessionLifecycleBaseRevision else {
          let error = TrackerCommandError.staleSessionLifecycleRevision(
            sessionID: command.sessionID,
            expected: command.sessionLifecycleBaseRevision,
            actual: session.lifecycleRevision
          )
          modelContext.insert(try command.failureOperation(error, recordedAt: committedAt))
          result = .failure(error)
          try faultInjector(.insideTransaction, command.id.rawValue)
          return
        }
        guard session.progressProjectionRevision == command.progressBasis.revision else {
          let error = TrackerCommandError.staleProgressProjectionRevision(
            sessionID: command.sessionID,
            expected: command.progressBasis.revision,
            actual: session.progressProjectionRevision
          )
          modelContext.insert(try command.failureOperation(error, recordedAt: committedAt))
          result = .failure(error)
          try faultInjector(.insideTransaction, command.id.rawValue)
          return
        }
        guard
          let actualProgressDigest = ProgressProjectionDigest(
            rawValue: session.progressProjectionDigest
          )
        else {
          throw SwiftDataTrackerStoreError.corruptStore
        }
        guard actualProgressDigest == command.progressBasis.digest else {
          let error = TrackerCommandError.progressProjectionConflict(
            sessionID: command.sessionID,
            expected: command.progressBasis.digest,
            actual: actualProgressDigest
          )
          modelContext.insert(try command.failureOperation(error, recordedAt: committedAt))
          result = .failure(error)
          try faultInjector(.insideTransaction, command.id.rawValue)
          return
        }
        guard let actualState = TrackingSessionState(rawValue: session.stateRawValue) else {
          throw SwiftDataTrackerStoreError.corruptStore
        }
        guard expectedStates.contains(actualState) else {
          let error = TrackerCommandError.invalidSessionTransition(
            sessionID: command.sessionID,
            actual: actualState,
            requested: requestedState
          )
          modelContext.insert(try command.failureOperation(error, recordedAt: committedAt))
          result = .failure(error)
          try faultInjector(.insideTransaction, command.id.rawValue)
          return
        }
        guard let currentSession = try activeOrPausedSession(itemID: session.itemID),
          currentSession.id == session.id
        else {
          throw SwiftDataTrackerStoreError.corruptStore
        }
        if requiresEmptyJustEnjoyingSession {
          guard let actualMode = TrackingMode(rawValue: session.modeRawValue) else {
            throw SwiftDataTrackerStoreError.corruptStore
          }
          guard actualMode == .justEnjoying else {
            let error = TrackerCommandError.unsupportedTrackingMode(
              sessionID: command.sessionID,
              actual: actualMode
            )
            modelContext.insert(try command.failureOperation(error, recordedAt: committedAt))
            result = .failure(error)
            try faultInjector(.insideTransaction, command.id.rawValue)
            return
          }
          guard command.progressBasis == .emptyV1 else {
            let error = TrackerCommandError.sessionNotEmpty(command.sessionID)
            modelContext.insert(try command.failureOperation(error, recordedAt: committedAt))
            result = .failure(error)
            try faultInjector(.insideTransaction, command.id.rawValue)
            return
          }
        }
        guard
          let resultingRevision = Self.nextSessionLifecycleRevision(
            after: session.lifecycleRevision
          )
        else {
          throw SwiftDataTrackerStoreError.corruptStore
        }
        guard try storedSessionLifecycleEvent(id: command.id.rawValue) == nil else {
          throw SwiftDataTrackerStoreError.corruptStore
        }

        session.stateRawValue = requestedState.rawValue
        session.lifecycleRevision = resultingRevision
        modelContext.insert(
          StoredSessionLifecycleEvent(
            id: command.id.rawValue,
            sessionID: session.id,
            itemID: session.itemID,
            kindRawValue: lifecycleKind.rawValue,
            fromStateRawValue: actualState.rawValue,
            toStateRawValue: requestedState.rawValue,
            baseLifecycleRevision: command.sessionLifecycleBaseRevision,
            resultingLifecycleRevision: resultingRevision,
            progressProjectionRevision: command.progressBasis.revision,
            progressProjectionDigest: command.progressBasis.digest.rawValue,
            occurredAt: command.occurredAt,
            recordedAt: committedAt,
            sourceRawValue: command.source.rawValue
          )
        )
        let operationSession = try trackingSessionSummary(session)
        modelContext.insert(
          command.successOperation(session: operationSession, committedAt: committedAt)
        )
        result = .success(try trackingSessionSummary(session))
        try faultInjector(.insideTransaction, command.id.rawValue)
      }
    } catch let error as SwiftDataTrackerStoreError {
      modelContext.rollback()
      throw error
    } catch {
      modelContext.rollback()
      throw SwiftDataTrackerStoreError.writeFailed
    }

    guard let result else {
      throw SwiftDataTrackerStoreError.corruptStore
    }
    try invokeFault(
      .afterTransaction,
      commandID: command.id.rawValue,
      faultInjector: faultInjector
    )
    return try result.get()
  }

  private func validateSessionTransitionTimestamps(
    commandID: CommandID,
    occurredAt: Date,
    committedAt: Date
  ) throws {
    guard occurredAt.timeIntervalSinceReferenceDate.isFinite else {
      throw TrackerCommandError.nonFiniteTimestamp(commandID)
    }
    guard committedAt.timeIntervalSinceReferenceDate.isFinite else {
      throw SwiftDataTrackerStoreError.invalidConfiguration
    }
  }

  private func storedOperation(id: UUID) throws -> StoredOperation? {
    let requestedID = id
    var descriptor = FetchDescriptor<StoredOperation>(
      predicate: #Predicate { operation in
        operation.id == requestedID
      }
    )
    descriptor.fetchLimit = 2
    do {
      let matches = try modelContext.fetch(descriptor)
      guard matches.count <= 1 else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      return matches.first
    } catch let error as SwiftDataTrackerStoreError {
      throw error
    } catch {
      throw SwiftDataTrackerStoreError.readFailed
    }
  }

  private func storedLibraryItem(id: UUID) throws -> StoredLibraryItem? {
    let requestedID = id
    var descriptor = FetchDescriptor<StoredLibraryItem>(
      predicate: #Predicate { item in
        item.id == requestedID
      }
    )
    descriptor.fetchLimit = 2
    do {
      let matches = try modelContext.fetch(descriptor)
      guard matches.count <= 1 else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      return matches.first
    } catch let error as SwiftDataTrackerStoreError {
      throw error
    } catch {
      throw SwiftDataTrackerStoreError.readFailed
    }
  }

  private func storedTrackingSession(id: UUID) throws -> StoredTrackingSession? {
    let requestedID = id
    var descriptor = FetchDescriptor<StoredTrackingSession>(
      predicate: #Predicate { session in
        session.id == requestedID
      }
    )
    descriptor.fetchLimit = 2
    do {
      let matches = try modelContext.fetch(descriptor)
      guard matches.count <= 1 else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      return matches.first
    } catch let error as SwiftDataTrackerStoreError {
      throw error
    } catch {
      throw SwiftDataTrackerStoreError.readFailed
    }
  }

  private func storedLogEvent(id: UUID) throws -> StoredLogEvent? {
    let requestedID = id
    var descriptor = FetchDescriptor<StoredLogEvent>(
      predicate: #Predicate { event in
        event.id == requestedID
      }
    )
    descriptor.fetchLimit = 2
    do {
      let matches = try modelContext.fetch(descriptor)
      guard matches.count <= 1 else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      return matches.first
    } catch let error as SwiftDataTrackerStoreError {
      throw error
    } catch {
      throw SwiftDataTrackerStoreError.readFailed
    }
  }

  private func storedSessionLifecycleEvent(
    id: UUID
  ) throws -> StoredSessionLifecycleEvent? {
    let requestedID = id
    var descriptor = FetchDescriptor<StoredSessionLifecycleEvent>(
      predicate: #Predicate { event in
        event.id == requestedID
      }
    )
    descriptor.fetchLimit = 2
    do {
      let matches = try modelContext.fetch(descriptor)
      guard matches.count <= 1 else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      return matches.first
    } catch let error as SwiftDataTrackerStoreError {
      throw error
    } catch {
      throw SwiftDataTrackerStoreError.readFailed
    }
  }

  private func activeOrPausedSession(itemID: UUID) throws -> StoredTrackingSession? {
    let requestedItemID = itemID
    let active = TrackingSessionState.active.rawValue
    let paused = TrackingSessionState.paused.rawValue
    var descriptor = FetchDescriptor<StoredTrackingSession>(
      predicate: #Predicate { session in
        session.itemID == requestedItemID
          && (session.stateRawValue == active || session.stateRawValue == paused)
      }
    )
    descriptor.fetchLimit = 2
    do {
      let matches = try modelContext.fetch(descriptor)
      guard matches.count <= 1 else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      return matches.first
    } catch let error as SwiftDataTrackerStoreError {
      throw error
    } catch {
      throw SwiftDataTrackerStoreError.readFailed
    }
  }

  private func librarySummary(_ item: StoredLibraryItem) throws -> MediaSummary {
    guard let kind = ContentKind(rawValue: item.kindRawValue),
      item.trackingLifecycleRevision >= 0,
      item.createdAt <= item.updatedAt
    else {
      throw SwiftDataTrackerStoreError.corruptStore
    }
    return MediaSummary(
      id: LibraryItemID(rawValue: item.id),
      title: item.title,
      subtitle: "Added locally",
      detail: "Not started",
      kind: kind,
      progressFraction: nil,
      assetName: "captured-\(kind.rawValue)",
      trackingLifecycleRevision: item.trackingLifecycleRevision
    )
  }

  private func trackingSessionSummary(
    _ session: StoredTrackingSession
  ) throws -> TrackingSessionSummary {
    guard
      let mode = TrackingMode(rawValue: session.modeRawValue),
      mode == .justEnjoying,
      let state = TrackingSessionState(rawValue: session.stateRawValue),
      session.lifecycleRevision >= 0,
      session.progressProjectionRevision >= 0,
      let progressDigest = ProgressProjectionDigest(
        rawValue: session.progressProjectionDigest
      ),
      try storedLibraryItem(id: session.itemID) != nil,
      let startOperation = try storedOperation(id: session.id),
      startOperation.commandKindRawValue == StoredCommandKind.startTracking.rawValue,
      startOperation.outcomeKindRawValue == StoredOutcomeKind.success.rawValue,
      let startItemID = startOperation.commandItemID,
      startItemID == session.itemID,
      let startBaseRevision = startOperation.commandBaseRevision,
      let startEffectiveAt = startOperation.commandEffectiveAt,
      startEffectiveAt == session.startDate,
      startOperation.commandModeRawValue == TrackingMode.justEnjoying.rawValue
    else {
      throw SwiftDataTrackerStoreError.corruptStore
    }
    let startCommand = StartTrackingCommand(
      id: CommandID(rawValue: session.id),
      itemID: LibraryItemID(rawValue: startItemID),
      itemTrackingLifecycleBaseRevision: startBaseRevision,
      effectiveAt: startEffectiveAt
    )
    let startReceipt: StartTrackingReceipt
    do {
      startReceipt = try startOperation.replayStart(startCommand)
    } catch {
      throw SwiftDataTrackerStoreError.corruptStore
    }
    guard startReceipt.sessionID.rawValue == session.id,
      startReceipt.item.itemID.rawValue == session.itemID
    else {
      throw SwiftDataTrackerStoreError.corruptStore
    }
    return TrackingSessionSummary(
      id: TrackingSessionID(rawValue: session.id),
      media: startReceipt.item.hidingNumericProgress(),
      mode: mode,
      state: state,
      startDate: session.startDate,
      lifecycleRevision: session.lifecycleRevision,
      progressBasis: ProgressProjectionBasis(
        revision: session.progressProjectionRevision,
        digest: progressDigest
      )
    )
  }

  private func logbookEntry(_ event: StoredLogEvent) throws -> LogbookEntry {
    guard let kind = ContentKind(rawValue: event.kindRawValue),
      TrackerCommandSource(rawValue: event.sourceRawValue ?? "") != nil
    else {
      throw SwiftDataTrackerStoreError.corruptStore
    }
    return LogbookEntry(
      id: LogEventID(rawValue: event.id),
      itemID: LibraryItemID(rawValue: event.itemID),
      title: event.title,
      eventDescription: event.eventDescription,
      occurrence: try event.decodedOccurrence(),
      recordedAt: event.recordedAt,
      kind: kind,
      assetName: event.assetName
    )
  }

  private func logbookSections(
    entries: [(entry: LogbookEntry, localDate: LocalDate, orderingDate: Date)],
    referenceDate: LocalDate
  ) -> [LogbookSection] {
    var entriesByDay: [LocalDate: [LogbookEntry]] = [:]
    for projectedEntry in entries {
      entriesByDay[projectedEntry.localDate, default: []].append(projectedEntry.entry)
    }
    return entriesByDay.keys.sorted(by: >).map { localDate in
      return LogbookSection(
        id: dayIdentifier(for: localDate),
        title: sectionTitle(for: localDate, referenceDate: referenceDate),
        entries: entriesByDay[localDate] ?? []
      )
    }
  }

  private func projectedLocalDate(
    occurrence: LogOccurrence,
    projectionTimeZone: TimeZoneID
  ) throws -> LocalDate {
    switch occurrence {
    case .instant(let instant):
      guard let date = LocalDate(instant: instant, in: projectionTimeZone) else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      return date
    case .localDate(let date, _):
      return date
    }
  }

  private func occurrenceOrderingDate(_ entry: LogbookEntry) -> Date {
    switch entry.occurrence {
    case .instant(let instant):
      return instant
    case .localDate:
      return entry.recordedAt
    }
  }

  private func dayIdentifier(for date: LocalDate) -> String {
    date.canonicalString
  }

  private func sectionTitle(
    for date: LocalDate,
    referenceDate: LocalDate
  ) -> String {
    let dayDistance = dayDistance(from: date, to: referenceDate)
    if dayDistance == 0 {
      return "Today"
    }
    if dayDistance == 1 {
      return "Yesterday"
    }
    return "\(monthName(date.month)) \(date.day)"
  }

  private func dayDistance(from date: LocalDate, to referenceDate: LocalDate) -> Int? {
    var calendar = Calendar(identifier: .gregorian)
    calendar.locale = Locale(identifier: "en_US_POSIX")
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    guard
      let dateValue = calendar.date(
        from: DateComponents(year: date.year, month: date.month, day: date.day)
      ),
      let referenceValue = calendar.date(
        from: DateComponents(
          year: referenceDate.year,
          month: referenceDate.month,
          day: referenceDate.day
        )
      )
    else {
      return nil
    }
    return calendar.dateComponents([.day], from: dateValue, to: referenceValue).day
  }

  private func monthName(_ month: Int?) -> String {
    let names = [
      "January", "February", "March", "April", "May", "June",
      "July", "August", "September", "October", "November", "December",
    ]
    guard let month, names.indices.contains(month - 1) else {
      return "Unknown month"
    }
    return names[month - 1]
  }

  private func entryNoun(count: Int) -> String {
    count == 1 ? "entry" : "entries"
  }

  private func invokeFault(
    _ point: TrackerStoreFaultPoint,
    commandID: UUID,
    faultInjector: @Sendable (TrackerStoreFaultPoint, UUID) throws -> Void
  ) throws {
    do {
      try faultInjector(point, commandID)
    } catch {
      throw SwiftDataTrackerStoreError.writeFailed
    }
  }

  private func auditIntegrity(
    items: [StoredLibraryItem],
    sessions: [StoredTrackingSession],
    logEvents: [StoredLogEvent],
    operations: [StoredOperation],
    lifecycleEvents: [StoredSessionLifecycleEvent]
  ) throws {
    var itemsByID: [UUID: StoredLibraryItem] = [:]
    for item in items {
      guard itemsByID.updateValue(item, forKey: item.id) == nil,
        item.createdAt.timeIntervalSinceReferenceDate.isFinite,
        item.updatedAt.timeIntervalSinceReferenceDate.isFinite
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      _ = try librarySummary(item)
    }

    var sessionsByID: [UUID: StoredTrackingSession] = [:]
    var activeOrPausedItems: Set<UUID> = []
    for session in sessions {
      guard sessionsByID.updateValue(session, forKey: session.id) == nil,
        itemsByID[session.itemID] != nil,
        TrackingMode(rawValue: session.modeRawValue) == .justEnjoying,
        let state = TrackingSessionState(rawValue: session.stateRawValue),
        session.startDate.timeIntervalSinceReferenceDate.isFinite,
        session.createdAt.timeIntervalSinceReferenceDate.isFinite,
        session.lifecycleRevision >= 0,
        session.progressProjectionRevision >= 0,
        ProgressProjectionDigest(rawValue: session.progressProjectionDigest) != nil
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      if state == .active || state == .paused {
        guard activeOrPausedItems.insert(session.itemID).inserted else {
          throw SwiftDataTrackerStoreError.corruptStore
        }
      }
    }

    var logEventsByID: [UUID: StoredLogEvent] = [:]
    for event in logEvents {
      guard logEventsByID.updateValue(event, forKey: event.id) == nil,
        itemsByID[event.itemID] != nil,
        ContentKind(rawValue: event.kindRawValue) != nil,
        event.eventDescription == "Quick Log",
        event.recordedAt.timeIntervalSinceReferenceDate.isFinite,
        TrackerCommandSource(rawValue: event.sourceRawValue ?? "") == .app
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      _ = try event.decodedOccurrence()
    }

    var operationsByID: [UUID: StoredOperation] = [:]
    for operation in operations {
      guard operationsByID.updateValue(operation, forKey: operation.id) == nil else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
    }

    var lifecycleEventsByID: [UUID: StoredSessionLifecycleEvent] = [:]
    var lifecycleEventsBySessionID: [UUID: [StoredSessionLifecycleEvent]] = [:]
    for event in lifecycleEvents {
      guard lifecycleEventsByID.updateValue(event, forKey: event.id) == nil,
        let session = sessionsByID[event.sessionID],
        itemsByID[event.itemID] != nil,
        event.itemID == session.itemID,
        let kind = StoredSessionLifecycleKind(rawValue: event.kindRawValue),
        let operation = operationsByID[event.id],
        operation.outcomeKindRawValue == StoredOutcomeKind.success.rawValue,
        event.occurredAt.timeIntervalSinceReferenceDate.isFinite,
        event.recordedAt.timeIntervalSinceReferenceDate.isFinite,
        event.resultingLifecycleRevision >= 0,
        event.progressProjectionRevision >= 0,
        ProgressProjectionDigest(rawValue: event.progressProjectionDigest) != nil,
        TrackerCommandSource(rawValue: event.sourceRawValue) == .app
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }

      switch kind {
      case .start:
        guard event.id == session.id,
          operation.commandKindRawValue == StoredCommandKind.startTracking.rawValue,
          event.fromStateRawValue == nil,
          event.toStateRawValue == TrackingSessionState.active.rawValue,
          event.baseLifecycleRevision == nil,
          event.resultingLifecycleRevision == 0,
          event.progressProjectionRevision == ProgressProjectionBasis.emptyV1.revision,
          event.progressProjectionDigest == ProgressProjectionBasis.emptyV1.digest.rawValue,
          event.occurredAt == session.startDate,
          event.recordedAt == session.createdAt
        else {
          throw SwiftDataTrackerStoreError.corruptStore
        }
      case .pause, .resume:
        let expectedOperationKind: StoredCommandKind =
          kind == .pause ? .pauseTracking : .resumeTracking
        let expectedFromState: TrackingSessionState = kind == .pause ? .active : .paused
        let expectedToState: TrackingSessionState = kind == .pause ? .paused : .active
        guard operation.commandKindRawValue == expectedOperationKind.rawValue,
          event.fromStateRawValue == expectedFromState.rawValue,
          event.toStateRawValue == expectedToState.rawValue,
          let baseRevision = event.baseLifecycleRevision,
          baseRevision >= 0,
          Self.nextSessionLifecycleRevision(after: baseRevision)
            == event.resultingLifecycleRevision
        else {
          throw SwiftDataTrackerStoreError.corruptStore
        }
      case .cancel:
        guard operation.commandKindRawValue == StoredCommandKind.cancelEmptyTracking.rawValue,
          event.fromStateRawValue == TrackingSessionState.active.rawValue
            || event.fromStateRawValue == TrackingSessionState.paused.rawValue,
          event.toStateRawValue == TrackingSessionState.cancelled.rawValue,
          let baseRevision = event.baseLifecycleRevision,
          baseRevision >= 0,
          Self.nextSessionLifecycleRevision(after: baseRevision)
            == event.resultingLifecycleRevision,
          event.progressProjectionRevision == ProgressProjectionBasis.emptyV1.revision,
          event.progressProjectionDigest == ProgressProjectionBasis.emptyV1.digest.rawValue
        else {
          throw SwiftDataTrackerStoreError.corruptStore
        }
      }
      lifecycleEventsBySessionID[event.sessionID, default: []].append(event)
    }

    for session in sessions {
      let orderedEvents = (lifecycleEventsBySessionID[session.id] ?? []).sorted {
        $0.resultingLifecycleRevision < $1.resultingLifecycleRevision
      }
      guard let startEvent = orderedEvents.first,
        startEvent.kindRawValue == StoredSessionLifecycleKind.start.rawValue,
        startEvent.resultingLifecycleRevision == 0
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      var expectedRevision = 0
      var expectedState = TrackingSessionState.active
      let expectedProgressRevision = startEvent.progressProjectionRevision
      let expectedProgressDigest = startEvent.progressProjectionDigest
      for (index, event) in orderedEvents.dropFirst().enumerated() {
        guard event.baseLifecycleRevision == expectedRevision,
          let nextRevision = Self.nextSessionLifecycleRevision(after: expectedRevision),
          event.resultingLifecycleRevision == nextRevision,
          event.fromStateRawValue == expectedState.rawValue,
          let nextState = TrackingSessionState(rawValue: event.toStateRawValue),
          event.progressProjectionRevision == expectedProgressRevision,
          event.progressProjectionDigest == expectedProgressDigest
        else {
          throw SwiftDataTrackerStoreError.corruptStore
        }
        expectedRevision = nextRevision
        expectedState = nextState
        if event.kindRawValue == StoredSessionLifecycleKind.cancel.rawValue {
          guard index == orderedEvents.dropFirst().count - 1,
            nextState == .cancelled
          else {
            throw SwiftDataTrackerStoreError.corruptStore
          }
        }
      }
      guard session.lifecycleRevision == expectedRevision,
        session.stateRawValue == expectedState.rawValue,
        session.progressProjectionRevision == expectedProgressRevision,
        session.progressProjectionDigest == expectedProgressDigest
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
    }

    for operation in operations {
      try operation.validateIntegrity(
        libraryItems: itemsByID,
        sessions: sessionsByID,
        logEvents: logEventsByID,
        operations: operationsByID,
        lifecycleEvents: lifecycleEventsByID
      )
    }

    for item in items {
      guard let operation = operationsByID[item.id],
        operation.commandKindRawValue == StoredCommandKind.capture.rawValue,
        operation.outcomeKindRawValue == StoredOutcomeKind.success.rawValue
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
    }
    for session in sessions {
      guard let operation = operationsByID[session.id],
        operation.commandKindRawValue == StoredCommandKind.startTracking.rawValue,
        operation.outcomeKindRawValue == StoredOutcomeKind.success.rawValue
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
    }
    for event in logEvents {
      guard let operation = operationsByID[event.id],
        operation.commandKindRawValue == StoredCommandKind.quickLog.rawValue,
        operation.outcomeKindRawValue == StoredOutcomeKind.success.rawValue
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
    }
  }
}

private enum StoredSessionTransitionRequest: Sendable {
  case pause(PauseTrackingCommand)
  case resume(ResumeTrackingCommand)
  case cancelEmpty(CancelEmptyTrackingCommand)

  var id: CommandID {
    switch self {
    case .pause(let command): command.id
    case .resume(let command): command.id
    case .cancelEmpty(let command): command.id
    }
  }

  var sessionID: TrackingSessionID {
    switch self {
    case .pause(let command): command.sessionID
    case .resume(let command): command.sessionID
    case .cancelEmpty(let command): command.sessionID
    }
  }

  var sessionLifecycleBaseRevision: Int {
    switch self {
    case .pause(let command): command.sessionLifecycleBaseRevision
    case .resume(let command): command.sessionLifecycleBaseRevision
    case .cancelEmpty(let command): command.sessionLifecycleBaseRevision
    }
  }

  var progressBasis: ProgressProjectionBasis {
    switch self {
    case .pause(let command): command.progressBasis
    case .resume(let command): command.progressBasis
    case .cancelEmpty(let command): command.progressBasis
    }
  }

  var occurredAt: Date {
    switch self {
    case .pause(let command): command.occurredAt
    case .resume(let command): command.occurredAt
    case .cancelEmpty(let command): command.occurredAt
    }
  }

  var source: TrackerCommandSource {
    switch self {
    case .pause(let command): command.source
    case .resume(let command): command.source
    case .cancelEmpty(let command): command.source
    }
  }

  func successOperation(
    session: TrackingSessionSummary,
    committedAt: Date
  ) -> StoredOperation {
    switch self {
    case .pause(let command):
      StoredOperation.pauseSuccess(
        command: command,
        receipt: PauseTrackingReceipt(
          command: command,
          session: session,
          committedAt: committedAt
        )
      )
    case .resume(let command):
      StoredOperation.resumeSuccess(
        command: command,
        receipt: ResumeTrackingReceipt(
          command: command,
          session: session,
          committedAt: committedAt
        )
      )
    case .cancelEmpty(let command):
      StoredOperation.cancelEmptySuccess(
        command: command,
        receipt: CancelEmptyTrackingReceipt(
          command: command,
          session: session,
          committedAt: committedAt
        )
      )
    }
  }

  func failureOperation(
    _ error: TrackerCommandError,
    recordedAt: Date
  ) throws -> StoredOperation {
    switch self {
    case .pause(let command):
      try StoredOperation.pauseFailure(
        command: command,
        error: error,
        recordedAt: recordedAt
      )
    case .resume(let command):
      try StoredOperation.resumeFailure(
        command: command,
        error: error,
        recordedAt: recordedAt
      )
    case .cancelEmpty(let command):
      try StoredOperation.cancelEmptyFailure(
        command: command,
        error: error,
        recordedAt: recordedAt
      )
    }
  }
}
