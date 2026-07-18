import DownTimedApplication
import DownTimedDomain
import Foundation
import SwiftData

public enum SwiftDataTrackerStoreError: Error, Equatable, Sendable {
  case invalidConfiguration
  case unableToOpen
  case readFailed
  case writeFailed
  case corruptStore
}

struct TrackerStorePersistenceDiagnostics: Equatable, Sendable {
  let autosaveEnabled: Bool
}

struct TrackerStoreRowCounts: Equatable, Sendable {
  let libraryItems: Int
  let sessions: Int
  let logEvents: Int
  let operations: Int
  let lifecycleEvents: Int

  init(
    libraryItems: Int,
    sessions: Int,
    logEvents: Int,
    operations: Int,
    lifecycleEvents: Int = 0
  ) {
    self.libraryItems = libraryItems
    self.sessions = sessions
    self.logEvents = logEvents
    self.operations = operations
    self.lifecycleEvents = lifecycleEvents
  }

  static let zero = TrackerStoreRowCounts(
    libraryItems: 0,
    sessions: 0,
    logEvents: 0,
    operations: 0,
    lifecycleEvents: 0
  )
}

public final class SwiftDataTrackerStore: TrackerServicing, Sendable {
  private let configuration: SwiftDataTrackerStoreConfiguration
  private let modelActor: TrackerStoreModelActor

  private init(
    configuration: SwiftDataTrackerStoreConfiguration,
    modelActor: TrackerStoreModelActor
  ) {
    self.configuration = configuration
    self.modelActor = modelActor
  }

  public static func open(
    configuration: SwiftDataTrackerStoreConfiguration
  ) async throws -> SwiftDataTrackerStore {
    guard configuration.projectionLimit > 0 else {
      throw SwiftDataTrackerStoreError.invalidConfiguration
    }

    do {
      let schema = Schema(versionedSchema: TrackerSchemaV3.self)
      let modelConfiguration = configuration.makeModelConfiguration(schema: schema)
      let container = try ModelContainer(
        for: schema,
        migrationPlan: TrackerMigrationPlan.self,
        configurations: [modelConfiguration]
      )
      let modelActor = TrackerStoreModelActor(modelContainer: container)
      try await modelActor.prepare()
      return SwiftDataTrackerStore(configuration: configuration, modelActor: modelActor)
    } catch let error as SwiftDataTrackerStoreError {
      throw error
    } catch {
      throw SwiftDataTrackerStoreError.unableToOpen
    }
  }

  public func libraryHome() async throws -> LibraryHomeSnapshot {
    try await modelActor.libraryHome(limit: configuration.projectionLimit)
  }

  public func rootSnapshot() async throws -> TrackerRootSnapshot {
    try await modelActor.rootSnapshot(
      limit: configuration.projectionLimit,
      referenceDate: try currentDate(),
      timeZone: configuration.timeZone
    )
  }

  public func enjoying() async throws -> EnjoyingSnapshot {
    try await modelActor.enjoying(limit: configuration.projectionLimit)
  }

  public func logbook() async throws -> LogbookSnapshot {
    try await modelActor.logbook(
      limit: configuration.projectionLimit,
      referenceDate: try currentDate(),
      timeZone: configuration.timeZone
    )
  }

  public func libraryItemDetail(
    id: LibraryItemID
  ) async throws -> LibraryItemDetailSnapshot? {
    try await modelActor.libraryItemDetail(id: id)
  }

  public func trackingSessionDetail(
    id: TrackingSessionID
  ) async throws -> TrackingSessionSummary? {
    try await modelActor.trackingSessionDetail(id: id)
  }

  public func logEventDetail(id: LogEventID) async throws -> LogbookEntry? {
    try await modelActor.logEventDetail(id: id)
  }

  public func capture(_ command: CaptureItemCommand) async throws -> CommandReceipt {
    try await modelActor.capture(
      command,
      committedAt: try currentDate(),
      faultInjector: configuration.faultInjector
    )
  }

  public func startTracking(
    _ command: StartTrackingCommand
  ) async throws -> StartTrackingReceipt {
    try await modelActor.startTracking(
      command,
      committedAt: try currentDate(),
      faultInjector: configuration.faultInjector
    )
  }

  public func quickLog(_ command: QuickLogCommand) async throws -> QuickLogReceipt {
    try await modelActor.quickLog(
      command,
      committedAt: try currentDate(),
      faultInjector: configuration.faultInjector
    )
  }

  public func pauseTracking(
    _ command: PauseTrackingCommand
  ) async throws -> PauseTrackingReceipt {
    try await modelActor.pauseTracking(
      command,
      committedAt: try currentDate(),
      faultInjector: configuration.faultInjector
    )
  }

  public func resumeTracking(
    _ command: ResumeTrackingCommand
  ) async throws -> ResumeTrackingReceipt {
    try await modelActor.resumeTracking(
      command,
      committedAt: try currentDate(),
      faultInjector: configuration.faultInjector
    )
  }

  public func cancelEmptyTracking(
    _ command: CancelEmptyTrackingCommand
  ) async throws -> CancelEmptyTrackingReceipt {
    try await modelActor.cancelEmptyTracking(
      command,
      committedAt: try currentDate(),
      faultInjector: configuration.faultInjector
    )
  }

  func persistenceDiagnostics() async -> TrackerStorePersistenceDiagnostics {
    await modelActor.persistenceDiagnostics()
  }

  func persistenceRowCounts() async throws -> TrackerStoreRowCounts {
    try await modelActor.persistenceRowCounts()
  }

  private func currentDate() throws -> Date {
    let date = configuration.now()
    guard date.timeIntervalSinceReferenceDate.isFinite else {
      throw SwiftDataTrackerStoreError.invalidConfiguration
    }
    return date
  }
}
