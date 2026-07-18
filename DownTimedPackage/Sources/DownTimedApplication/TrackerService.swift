import DownTimedDomain
import Foundation

public struct TrackerRootSnapshot: Equatable, Sendable {
  public let library: LibraryHomeSnapshot
  public let enjoying: EnjoyingSnapshot
  public let logbook: LogbookSnapshot

  public init(
    library: LibraryHomeSnapshot,
    enjoying: EnjoyingSnapshot,
    logbook: LogbookSnapshot
  ) {
    self.library = library
    self.enjoying = enjoying
    self.logbook = logbook
  }
}

public protocol TrackerQuerying: Sendable {
  func rootSnapshot() async throws -> TrackerRootSnapshot
  func libraryHome() async throws -> LibraryHomeSnapshot
  func enjoying() async throws -> EnjoyingSnapshot
  func logbook() async throws -> LogbookSnapshot
  func libraryItemDetail(id: LibraryItemID) async throws -> LibraryItemDetailSnapshot?
  func trackingSessionDetail(id: TrackingSessionID) async throws -> TrackingSessionSummary?
  func logEventDetail(id: LogEventID) async throws -> LogbookEntry?
}

public struct CaptureItemCommand: Equatable, Sendable {
  public let id: CommandID
  public let title: String
  public let kind: ContentKind

  public init(id: CommandID, title: String, kind: ContentKind) {
    self.id = id
    self.title = title
    self.kind = kind
  }
}

public struct CommandReceipt: Equatable, Sendable {
  public let commandID: CommandID
  public let itemID: LibraryItemID
  public let committedAt: Date

  public init(commandID: CommandID, itemID: LibraryItemID, committedAt: Date) {
    self.commandID = commandID
    self.itemID = itemID
    self.committedAt = committedAt
  }
}

public struct StartTrackingCommand: Equatable, Sendable {
  public let id: CommandID
  public let itemID: LibraryItemID
  public let itemTrackingLifecycleBaseRevision: Int
  public let effectiveAt: Date
  public let mode: TrackingMode

  public init(
    id: CommandID,
    itemID: LibraryItemID,
    itemTrackingLifecycleBaseRevision: Int,
    effectiveAt: Date
  ) {
    self.id = id
    self.itemID = itemID
    self.itemTrackingLifecycleBaseRevision = itemTrackingLifecycleBaseRevision
    self.effectiveAt = effectiveAt
    mode = .justEnjoying
  }
}

public struct StartTrackingReceipt: Equatable, Sendable {
  public let command: StartTrackingCommand
  public let item: MediaSummary
  public let sessionID: TrackingSessionID
  public let committedAt: Date
  public let itemTrackingLifecycleRevision: Int

  public init(
    command: StartTrackingCommand,
    item: MediaSummary,
    sessionID: TrackingSessionID,
    committedAt: Date,
    itemTrackingLifecycleRevision: Int
  ) {
    self.command = command
    self.item = item
    self.sessionID = sessionID
    self.committedAt = committedAt
    self.itemTrackingLifecycleRevision = itemTrackingLifecycleRevision
  }
}

public struct QuickLogCommand: Equatable, Sendable {
  public let id: CommandID
  public let itemID: LibraryItemID
  public let occurrence: LogOccurrence
  public let source: TrackerCommandSource

  public init(
    id: CommandID,
    itemID: LibraryItemID,
    occurredOn: LocalDate,
    selectedIn timeZone: TimeZoneID,
    source: TrackerCommandSource
  ) {
    self.id = id
    self.itemID = itemID
    occurrence = .localDate(occurredOn, selectedIn: timeZone)
    self.source = source
  }

  public init(
    id: CommandID,
    itemID: LibraryItemID,
    legacyOccurredAt: Date,
    source: TrackerCommandSource
  ) {
    self.id = id
    self.itemID = itemID
    occurrence = .instant(legacyOccurredAt)
    self.source = source
  }
}

public struct QuickLogReceipt: Equatable, Sendable {
  public let command: QuickLogCommand
  public let itemID: LibraryItemID
  public let logEventID: LogEventID
  public let committedAt: Date

  public init(
    command: QuickLogCommand,
    itemID: LibraryItemID,
    logEventID: LogEventID,
    committedAt: Date
  ) {
    self.command = command
    self.itemID = itemID
    self.logEventID = logEventID
    self.committedAt = committedAt
  }
}

public struct PauseTrackingCommand: Equatable, Sendable {
  public let id: CommandID
  public let sessionID: TrackingSessionID
  public let sessionLifecycleBaseRevision: Int
  public let progressBasis: ProgressProjectionBasis
  public let occurredAt: Date
  public let source: TrackerCommandSource

  public init(
    id: CommandID,
    sessionID: TrackingSessionID,
    sessionLifecycleBaseRevision: Int,
    progressBasis: ProgressProjectionBasis,
    occurredAt: Date,
    source: TrackerCommandSource
  ) {
    self.id = id
    self.sessionID = sessionID
    self.sessionLifecycleBaseRevision = sessionLifecycleBaseRevision
    self.progressBasis = progressBasis
    self.occurredAt = occurredAt
    self.source = source
  }
}

public struct PauseTrackingReceipt: Equatable, Sendable {
  public let command: PauseTrackingCommand
  public let session: TrackingSessionSummary
  public let committedAt: Date

  public init(
    command: PauseTrackingCommand,
    session: TrackingSessionSummary,
    committedAt: Date
  ) {
    self.command = command
    self.session = session
    self.committedAt = committedAt
  }
}

public struct ResumeTrackingCommand: Equatable, Sendable {
  public let id: CommandID
  public let sessionID: TrackingSessionID
  public let sessionLifecycleBaseRevision: Int
  public let progressBasis: ProgressProjectionBasis
  public let occurredAt: Date
  public let source: TrackerCommandSource

  public init(
    id: CommandID,
    sessionID: TrackingSessionID,
    sessionLifecycleBaseRevision: Int,
    progressBasis: ProgressProjectionBasis,
    occurredAt: Date,
    source: TrackerCommandSource
  ) {
    self.id = id
    self.sessionID = sessionID
    self.sessionLifecycleBaseRevision = sessionLifecycleBaseRevision
    self.progressBasis = progressBasis
    self.occurredAt = occurredAt
    self.source = source
  }
}

public struct ResumeTrackingReceipt: Equatable, Sendable {
  public let command: ResumeTrackingCommand
  public let session: TrackingSessionSummary
  public let committedAt: Date

  public init(
    command: ResumeTrackingCommand,
    session: TrackingSessionSummary,
    committedAt: Date
  ) {
    self.command = command
    self.session = session
    self.committedAt = committedAt
  }
}

public struct CancelEmptyTrackingCommand: Equatable, Sendable {
  public let id: CommandID
  public let sessionID: TrackingSessionID
  public let sessionLifecycleBaseRevision: Int
  public let progressBasis: ProgressProjectionBasis
  public let occurredAt: Date
  public let source: TrackerCommandSource

  public init(
    id: CommandID,
    sessionID: TrackingSessionID,
    sessionLifecycleBaseRevision: Int,
    progressBasis: ProgressProjectionBasis,
    occurredAt: Date,
    source: TrackerCommandSource
  ) {
    self.id = id
    self.sessionID = sessionID
    self.sessionLifecycleBaseRevision = sessionLifecycleBaseRevision
    self.progressBasis = progressBasis
    self.occurredAt = occurredAt
    self.source = source
  }
}

public struct CancelEmptyTrackingReceipt: Equatable, Sendable {
  public let command: CancelEmptyTrackingCommand
  public let session: TrackingSessionSummary
  public let committedAt: Date

  public init(
    command: CancelEmptyTrackingCommand,
    session: TrackingSessionSummary,
    committedAt: Date
  ) {
    self.command = command
    self.session = session
    self.committedAt = committedAt
  }
}

public enum TrackerCommandError: Error, Equatable, Sendable {
  case idempotencyConflict(CommandID)
  case nonFiniteTimestamp(CommandID)
  case itemNotFound(LibraryItemID)
  case futureQuickLogDate(selected: LocalDate, latestAllowed: LocalDate)
  case staleItemTrackingLifecycleRevision(
    itemID: LibraryItemID,
    expected: Int,
    actual: Int
  )
  case activeSessionExists(TrackingSessionID)
  case sessionNotFound(TrackingSessionID)
  case staleSessionLifecycleRevision(
    sessionID: TrackingSessionID,
    expected: Int,
    actual: Int
  )
  case staleProgressProjectionRevision(
    sessionID: TrackingSessionID,
    expected: Int,
    actual: Int
  )
  case progressProjectionConflict(
    sessionID: TrackingSessionID,
    expected: ProgressProjectionDigest,
    actual: ProgressProjectionDigest
  )
  case invalidSessionTransition(
    sessionID: TrackingSessionID,
    actual: TrackingSessionState,
    requested: TrackingSessionState
  )
  case unsupportedTrackingMode(
    sessionID: TrackingSessionID,
    actual: TrackingMode
  )
  case sessionNotEmpty(TrackingSessionID)
}

public protocol TrackerCommanding: Sendable {
  func capture(_ command: CaptureItemCommand) async throws -> CommandReceipt
  func startTracking(_ command: StartTrackingCommand) async throws -> StartTrackingReceipt
  func quickLog(_ command: QuickLogCommand) async throws -> QuickLogReceipt
  func pauseTracking(_ command: PauseTrackingCommand) async throws -> PauseTrackingReceipt
  func resumeTracking(_ command: ResumeTrackingCommand) async throws -> ResumeTrackingReceipt
  func cancelEmptyTracking(
    _ command: CancelEmptyTrackingCommand
  ) async throws -> CancelEmptyTrackingReceipt
}

public protocol TrackerServicing: AnyObject, TrackerQuerying, TrackerCommanding {}
