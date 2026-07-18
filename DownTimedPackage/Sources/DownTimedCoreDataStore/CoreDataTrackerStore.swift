import CoreData
import DownTimedApplication
import DownTimedDomain
import Foundation

public enum CoreDataTrackerStoreError: Error, Equatable, Sendable {
  case invalidConfiguration
  case unableToOpen
  case readFailed
  case storeClosed
  case corruptStore
  case writeFailed
}

/// The actor-isolated command and query boundary for the Core Data candidate.
///
/// Managed objects and contexts never escape this module. Commands are committed
/// with their durable operation envelope in the same SQLite transaction, so an
/// exact retry can return the original success or failure after a lost response.
/// The candidate intentionally has no public arbitrary-URL opener; production
/// binding remains a separate DEC-STORE gate.
public actor CoreDataTrackerStore: TrackerServicing {
  private enum RetryableSaveError: Error {
    case retry
  }

  private let stack: CoreDataStoreStack
  private let storeURL: URL
  private let now: @Sendable () -> Date
  private let timeZone: TimeZone
  private let projectionLimit: Int
  private let fetchBatchSize: Int
  private let optimisticAttemptWillSave: @Sendable (CommandID, Int) -> Void
  private let mutationDidSave: @Sendable (CommandID) -> Void
  private var isClosed = false

  private init(
    stack: CoreDataStoreStack,
    storeURL: URL,
    now: @escaping @Sendable () -> Date,
    timeZone: TimeZone,
    projectionLimit: Int,
    fetchBatchSize: Int,
    optimisticAttemptWillSave: @escaping @Sendable (CommandID, Int) -> Void,
    mutationDidSave: @escaping @Sendable (CommandID) -> Void
  ) {
    self.stack = stack
    self.storeURL = storeURL
    self.now = now
    self.timeZone = timeZone
    self.projectionLimit = projectionLimit
    self.fetchBatchSize = fetchBatchSize
    self.optimisticAttemptWillSave = optimisticAttemptWillSave
    self.mutationDidSave = mutationDidSave
  }

  /// Comparison/test-only opener. It deliberately bypasses production generation
  /// resolution and therefore must not be callable from app composition.
  static func open(
    storeURL: URL,
    now: @escaping @Sendable () -> Date = { .now },
    timeZone: TimeZone = .current,
    projectionLimit: Int = 500,
    fetchBatchSize: Int = 50,
    optimisticAttemptWillSave: @escaping @Sendable (CommandID, Int) -> Void = { _, _ in },
    mutationDidSave: @escaping @Sendable (CommandID) -> Void = { _ in }
  ) throws -> CoreDataTrackerStore {
    guard projectionLimit > 0,
      fetchBatchSize > 0,
      TimeZoneID(rawValue: timeZone.identifier) != nil
    else {
      throw CoreDataTrackerStoreError.invalidConfiguration
    }
    do {
      let model = try CoreDataTrackerModelAudit.loadCheckedInModel()
      let stack = try CoreDataStoreStack.open(model: model, url: storeURL, readOnly: false)
      return CoreDataTrackerStore(
        stack: stack,
        storeURL: storeURL,
        now: now,
        timeZone: timeZone,
        projectionLimit: projectionLimit,
        fetchBatchSize: fetchBatchSize,
        optimisticAttemptWillSave: optimisticAttemptWillSave,
        mutationDidSave: mutationDidSave
      )
    } catch let error as CoreDataTrackerStoreError {
      throw error
    } catch {
      throw CoreDataTrackerStoreError.unableToOpen
    }
  }

  static func openResolved(
    activeStore: CoreDataActiveStore,
    now: @escaping @Sendable () -> Date = { .now },
    timeZone: TimeZone = .current,
    projectionLimit: Int = 500,
    fetchBatchSize: Int = 50
  ) throws(CoreDataTrackerStoreError) -> CoreDataTrackerStore {
    guard projectionLimit > 0,
      fetchBatchSize > 0,
      TimeZoneID(rawValue: timeZone.identifier) != nil
    else {
      throw .invalidConfiguration
    }
    return CoreDataTrackerStore(
      stack: activeStore.stack,
      storeURL: activeStore.storeURL,
      now: now,
      timeZone: timeZone,
      projectionLimit: projectionLimit,
      fetchBatchSize: fetchBatchSize,
      optimisticAttemptWillSave: { _, _ in },
      mutationDidSave: { _ in }
    )
  }

  public func libraryHome() async throws -> LibraryHomeSnapshot {
    let repository = try makeProjectionRepository()
    defer { try? repository.close() }
    do {
      return try await repository.libraryHome()
    } catch {
      throw Self.mapProjectionError(error)
    }
  }

  public func rootSnapshot() async throws -> TrackerRootSnapshot {
    let repository = try makeProjectionRepository()
    defer { try? repository.close() }
    do {
      return try await repository.rootSnapshot()
    } catch {
      throw Self.mapProjectionError(error)
    }
  }

  public func enjoying() async throws -> EnjoyingSnapshot {
    let repository = try makeProjectionRepository()
    defer { try? repository.close() }
    do {
      return try await repository.enjoying()
    } catch {
      throw Self.mapProjectionError(error)
    }
  }

  public func logbook() async throws -> LogbookSnapshot {
    let repository = try makeProjectionRepository()
    defer { try? repository.close() }
    do {
      return try await repository.logbook()
    } catch {
      throw Self.mapProjectionError(error)
    }
  }

  public func libraryItemDetail(
    id: LibraryItemID
  ) async throws -> LibraryItemDetailSnapshot? {
    let repository = try makeProjectionRepository()
    defer { try? repository.close() }
    do {
      return try await repository.libraryItemDetail(id: id)
    } catch {
      throw Self.mapProjectionError(error)
    }
  }

  public func trackingSessionDetail(
    id: TrackingSessionID
  ) async throws -> TrackingSessionSummary? {
    let repository = try makeProjectionRepository()
    defer { try? repository.close() }
    do {
      return try await repository.trackingSessionDetail(id: id)
    } catch {
      throw Self.mapProjectionError(error)
    }
  }

  public func logEventDetail(id: LogEventID) async throws -> LogbookEntry? {
    let repository = try makeProjectionRepository()
    defer { try? repository.close() }
    do {
      return try await repository.logEventDetail(id: id)
    } catch {
      throw Self.mapProjectionError(error)
    }
  }

  public func capture(_ command: CaptureItemCommand) async throws -> CommandReceipt {
    let payload = CoreDataCaptureCommandPayload(command)
    return try execute(
      kind: .captureItem,
      commandID: command.id,
      commandPayload: payload,
      mutate: { context, committedAt in
        try CoreDataTrackerWriteRepository.capture(
          command,
          committedAt: committedAt,
          context: context
        )
      },
      replay: { operation, context in
        try CoreDataTrackerWriteRepository.replayCapture(
          command,
          operation: operation,
          context: context
        )
      },
      resolve: { outcome in
        switch outcome {
        case .success(let success): return success.receipt
        case .failure: throw CoreDataTrackerStoreError.corruptStore
        }
      }
    )
  }

  public func startTracking(
    _ command: StartTrackingCommand
  ) async throws -> StartTrackingReceipt {
    guard command.effectiveAt.timeIntervalSinceReferenceDate.isFinite else {
      throw TrackerCommandError.nonFiniteTimestamp(command.id)
    }
    return try execute(
      kind: .startTracking,
      commandID: command.id,
      commandPayload: CoreDataStartCommandPayload(command),
      mutate: { context, committedAt in
        try CoreDataTrackerWriteRepository.startTracking(
          command,
          committedAt: committedAt,
          context: context
        )
      },
      replay: { operation, context in
        try CoreDataTrackerWriteRepository.replayStart(
          command,
          operation: operation,
          context: context
        )
      },
      resolve: { outcome in
        switch outcome {
        case .success(let success): return success.receipt(command: command)
        case .failure(let failure): throw failure.error
        }
      }
    )
  }

  public func quickLog(_ command: QuickLogCommand) async throws -> QuickLogReceipt {
    if case .instant(let instant) = command.occurrence,
      !instant.timeIntervalSinceReferenceDate.isFinite
    {
      throw TrackerCommandError.nonFiniteTimestamp(command.id)
    }
    return try execute(
      kind: .quickLog,
      commandID: command.id,
      commandPayload: CoreDataQuickLogCommandPayload(command),
      mutate: { context, committedAt in
        try CoreDataTrackerWriteRepository.quickLog(
          command,
          committedAt: committedAt,
          context: context
        )
      },
      replay: { operation, context in
        try CoreDataTrackerWriteRepository.replayQuickLog(
          command,
          operation: operation,
          context: context
        )
      },
      resolve: { outcome in
        switch outcome {
        case .success(let success): return success.receipt(command: command)
        case .failure(let failure): throw failure.error
        }
      }
    )
  }

  public func pauseTracking(
    _ command: PauseTrackingCommand
  ) async throws -> PauseTrackingReceipt {
    try validateFiniteTransitionTimestamp(command.occurredAt, commandID: command.id)
    let outcome: CoreDataStoredOutcome<CoreDataTransitionSuccessPayload> = try execute(
      kind: .pauseTracking,
      commandID: command.id,
      commandPayload: CoreDataTransitionCommandPayload(command),
      mutate: { context, committedAt in
        try CoreDataTrackerWriteRepository.pauseTracking(
          command,
          committedAt: committedAt,
          context: context
        )
      },
      replay: { operation, context in
        try CoreDataTrackerWriteRepository.replayPause(
          command,
          operation: operation,
          context: context
        )
      },
      resolve: { $0 }
    )
    switch outcome {
    case .success(let success):
      return PauseTrackingReceipt(
        command: command,
        session: success.session.summary,
        committedAt: success.committedAt
      )
    case .failure(let failure):
      throw failure.error
    }
  }

  public func resumeTracking(
    _ command: ResumeTrackingCommand
  ) async throws -> ResumeTrackingReceipt {
    try validateFiniteTransitionTimestamp(command.occurredAt, commandID: command.id)
    let outcome: CoreDataStoredOutcome<CoreDataTransitionSuccessPayload> = try execute(
      kind: .resumeTracking,
      commandID: command.id,
      commandPayload: CoreDataTransitionCommandPayload(command),
      mutate: { context, committedAt in
        try CoreDataTrackerWriteRepository.resumeTracking(
          command,
          committedAt: committedAt,
          context: context
        )
      },
      replay: { operation, context in
        try CoreDataTrackerWriteRepository.replayResume(
          command,
          operation: operation,
          context: context
        )
      },
      resolve: { $0 }
    )
    switch outcome {
    case .success(let success):
      return ResumeTrackingReceipt(
        command: command,
        session: success.session.summary,
        committedAt: success.committedAt
      )
    case .failure(let failure):
      throw failure.error
    }
  }

  public func cancelEmptyTracking(
    _ command: CancelEmptyTrackingCommand
  ) async throws -> CancelEmptyTrackingReceipt {
    try validateFiniteTransitionTimestamp(command.occurredAt, commandID: command.id)
    let outcome: CoreDataStoredOutcome<CoreDataTransitionSuccessPayload> = try execute(
      kind: .cancelEmptyTracking,
      commandID: command.id,
      commandPayload: CoreDataTransitionCommandPayload(command),
      mutate: { context, committedAt in
        try CoreDataTrackerWriteRepository.cancelEmptyTracking(
          command,
          committedAt: committedAt,
          context: context
        )
      },
      replay: { operation, context in
        try CoreDataTrackerWriteRepository.replayCancelEmpty(
          command,
          operation: operation,
          context: context
        )
      },
      resolve: { $0 }
    )
    switch outcome {
    case .success(let success):
      return CancelEmptyTrackingReceipt(
        command: command,
        session: success.session.summary,
        committedAt: success.committedAt
      )
    case .failure(let failure):
      throw failure.error
    }
  }

  public func close() throws {
    guard !isClosed else { return }
    do {
      try stack.close()
      isClosed = true
    } catch {
      throw CoreDataTrackerStoreError.writeFailed
    }
  }

  private func execute<CommandPayload, Success, Result>(
    kind: CoreDataTrackerOperationKind,
    commandID: CommandID,
    commandPayload: CommandPayload,
    mutate:
      @Sendable (
        NSManagedObjectContext,
        Date
      ) throws -> CoreDataStoredOutcome<Success>,
    replay:
      @Sendable (
        NSManagedObject,
        NSManagedObjectContext
      ) throws -> CoreDataStoredOutcome<Success>,
    resolve: @Sendable (CoreDataStoredOutcome<Success>) throws -> Result
  ) throws -> Result
  where
    CommandPayload: Codable & Equatable & Sendable,
    Success: Codable & Equatable & Sendable,
    Result: Sendable
  {
    guard !isClosed else { throw CoreDataTrackerStoreError.storeClosed }
    let context = stack.context

    do {
      if let outcome = try context.performAndWait({
        guard
          let operation = try CoreDataTrackerWriteRepository.operation(
            id: commandID.rawValue,
            context: context
          )
        else {
          return Optional<CoreDataStoredOutcome<Success>>.none
        }
        return try replay(operation, context)
      }) {
        return try resolve(outcome)
      }
    } catch {
      throw Self.mapWriteError(error)
    }

    for attempt in 0..<8 {
      do {
        // Sample once per optimistic attempt while still on the store actor.
        // The managed-context closure is synchronous but not actor isolated.
        let attemptCommittedAt = try currentDate()
        return try context.performAndWait {
          if let existing = try CoreDataTrackerWriteRepository.operation(
            id: commandID.rawValue,
            context: context
          ) {
            return try resolve(replay(existing, context))
          }

          let committedAt = attemptCommittedAt
          let outcome = try mutate(context, committedAt)
          try CoreDataTrackerWriteRepository.insertOperation(
            id: commandID.rawValue,
            kind: kind,
            commandPayload: commandPayload,
            outcome: outcome,
            recordedAt: committedAt,
            context: context
          )
          optimisticAttemptWillSave(commandID, attempt)
          do {
            try context.save()
          } catch {
            context.rollback()
            context.reset()
            throw RetryableSaveError.retry
          }
          mutationDidSave(commandID)
          return try resolve(outcome)
        }
      } catch RetryableSaveError.retry {
        continue
      } catch {
        context.performAndWait {
          if context.hasChanges { context.rollback() }
          context.reset()
        }
        throw Self.mapWriteError(error)
      }
    }

    do {
      if let outcome = try context.performAndWait({
        guard
          let operation = try CoreDataTrackerWriteRepository.operation(
            id: commandID.rawValue,
            context: context
          )
        else {
          return Optional<CoreDataStoredOutcome<Success>>.none
        }
        return try replay(operation, context)
      }) {
        return try resolve(outcome)
      }
    } catch {
      throw Self.mapWriteError(error)
    }
    throw CoreDataTrackerStoreError.writeFailed
  }

  private func makeProjectionRepository() throws -> CoreDataTrackerProjectionRepository {
    guard !isClosed else { throw CoreDataTrackerStoreError.storeClosed }
    do {
      return try CoreDataTrackerProjectionRepository.open(
        storeURL: storeURL,
        projectionLimit: projectionLimit,
        fetchBatchSize: fetchBatchSize,
        referenceDate: try currentDate(),
        timeZone: timeZone
      )
    } catch let error as CoreDataTrackerStoreError {
      throw error
    } catch {
      throw Self.mapProjectionError(error)
    }
  }

  private func currentDate() throws -> Date {
    let date = now()
    guard date.timeIntervalSinceReferenceDate.isFinite else {
      throw CoreDataTrackerStoreError.invalidConfiguration
    }
    return date
  }

  private func validateFiniteTransitionTimestamp(
    _ date: Date,
    commandID: CommandID
  ) throws {
    guard date.timeIntervalSinceReferenceDate.isFinite else {
      throw TrackerCommandError.nonFiniteTimestamp(commandID)
    }
  }

  private static func mapProjectionError(_ error: any Error) -> any Error {
    if error is CancellationError { return CancellationError() }
    if let storeError = error as? CoreDataTrackerStoreError { return storeError }
    guard let projectionError = error as? CoreDataTrackerProjectionRepositoryError else {
      return CoreDataTrackerStoreError.readFailed
    }
    switch projectionError {
    case .corruptStore: return CoreDataTrackerStoreError.corruptStore
    case .storeClosed: return CoreDataTrackerStoreError.storeClosed
    case .invalidConfiguration: return CoreDataTrackerStoreError.invalidConfiguration
    case .unableToClose, .unableToOpen, .readFailed:
      return CoreDataTrackerStoreError.readFailed
    }
  }

  private static func mapWriteError(_ error: any Error) -> any Error {
    if let commandError = error as? TrackerCommandError { return commandError }
    if let storeError = error as? CoreDataTrackerStoreError { return storeError }
    return CoreDataTrackerStoreError.writeFailed
  }
}
