import DownTimedApplication
import DownTimedDomain
import Foundation

enum CoreDataTrackerOperationKind: String, Sendable {
  case captureItem
  case startTracking
  case quickLog
  case pauseTracking
  case resumeTracking
  case cancelEmptyTracking
}

struct CoreDataCaptureCommandPayload: Codable, Equatable, Sendable {
  let title: String
  let kind: ContentKind

  init(_ command: CaptureItemCommand) {
    title = command.title
    kind = command.kind
  }
}

struct CoreDataStartCommandPayload: Codable, Equatable, Sendable {
  let itemID: LibraryItemID
  let itemTrackingLifecycleBaseRevision: Int
  let effectiveAt: Date
  let mode: TrackingMode

  init(_ command: StartTrackingCommand) {
    itemID = command.itemID
    itemTrackingLifecycleBaseRevision = command.itemTrackingLifecycleBaseRevision
    effectiveAt = command.effectiveAt
    mode = command.mode
  }
}

struct CoreDataQuickLogCommandPayload: Codable, Equatable, Sendable {
  let itemID: LibraryItemID
  let occurrence: LogOccurrence
  let source: TrackerCommandSource

  init(_ command: QuickLogCommand) {
    itemID = command.itemID
    occurrence = command.occurrence
    source = command.source
  }
}

struct CoreDataTransitionCommandPayload: Codable, Equatable, Sendable {
  let sessionID: TrackingSessionID
  let sessionLifecycleBaseRevision: Int
  let progressBasis: ProgressProjectionBasis
  let occurredAt: Date
  let source: TrackerCommandSource

  init(_ command: PauseTrackingCommand) {
    sessionID = command.sessionID
    sessionLifecycleBaseRevision = command.sessionLifecycleBaseRevision
    progressBasis = command.progressBasis
    occurredAt = command.occurredAt
    source = command.source
  }

  init(_ command: ResumeTrackingCommand) {
    sessionID = command.sessionID
    sessionLifecycleBaseRevision = command.sessionLifecycleBaseRevision
    progressBasis = command.progressBasis
    occurredAt = command.occurredAt
    source = command.source
  }

  init(_ command: CancelEmptyTrackingCommand) {
    sessionID = command.sessionID
    sessionLifecycleBaseRevision = command.sessionLifecycleBaseRevision
    progressBasis = command.progressBasis
    occurredAt = command.occurredAt
    source = command.source
  }
}

struct CoreDataMediaSummaryPayload: Codable, Equatable, Sendable {
  let id: LibraryItemID
  let title: String
  let subtitle: String
  let detail: String
  let kind: ContentKind
  let progressFraction: Double?
  let assetName: String
  let trackingLifecycleRevision: Int

  init(_ summary: MediaSummary) {
    id = summary.id
    title = summary.title
    subtitle = summary.subtitle
    detail = summary.detail
    kind = summary.kind
    progressFraction = summary.progressFraction
    assetName = summary.assetName
    trackingLifecycleRevision = summary.trackingLifecycleRevision
  }

  var summary: MediaSummary {
    MediaSummary(
      id: id,
      title: title,
      subtitle: subtitle,
      detail: detail,
      kind: kind,
      progressFraction: progressFraction,
      assetName: assetName,
      trackingLifecycleRevision: trackingLifecycleRevision
    )
  }
}

struct CoreDataTrackingSessionPayload: Codable, Equatable, Sendable {
  let id: TrackingSessionID
  let media: CoreDataMediaSummaryPayload
  let mode: TrackingMode
  let state: TrackingSessionState
  let startDate: Date
  let lifecycleRevision: Int
  let progressBasis: ProgressProjectionBasis

  init(_ summary: TrackingSessionSummary) {
    id = summary.id
    media = CoreDataMediaSummaryPayload(summary.media)
    mode = summary.mode
    state = summary.state
    startDate = summary.startDate
    lifecycleRevision = summary.lifecycleRevision
    progressBasis = summary.progressBasis
  }

  var summary: TrackingSessionSummary {
    TrackingSessionSummary(
      id: id,
      media: media.summary,
      mode: mode,
      state: state,
      startDate: startDate,
      lifecycleRevision: lifecycleRevision,
      progressBasis: progressBasis
    )
  }
}

struct CoreDataCaptureSuccessPayload: Codable, Equatable, Sendable {
  let commandID: CommandID
  let itemID: LibraryItemID
  let committedAt: Date

  var receipt: CommandReceipt {
    CommandReceipt(commandID: commandID, itemID: itemID, committedAt: committedAt)
  }
}

struct CoreDataStartSuccessPayload: Codable, Equatable, Sendable {
  let item: CoreDataMediaSummaryPayload
  let sessionID: TrackingSessionID
  let committedAt: Date
  let itemTrackingLifecycleRevision: Int

  func receipt(command: StartTrackingCommand) -> StartTrackingReceipt {
    StartTrackingReceipt(
      command: command,
      item: item.summary,
      sessionID: sessionID,
      committedAt: committedAt,
      itemTrackingLifecycleRevision: itemTrackingLifecycleRevision
    )
  }
}

struct CoreDataQuickLogSuccessPayload: Codable, Equatable, Sendable {
  let itemID: LibraryItemID
  let logEventID: LogEventID
  let committedAt: Date

  func receipt(command: QuickLogCommand) -> QuickLogReceipt {
    QuickLogReceipt(
      command: command,
      itemID: itemID,
      logEventID: logEventID,
      committedAt: committedAt
    )
  }
}

struct CoreDataTransitionSuccessPayload: Codable, Equatable, Sendable {
  let session: CoreDataTrackingSessionPayload
  let committedAt: Date
}

enum CoreDataStoredOutcome<Success: Codable & Equatable & Sendable>:
  Codable, Equatable, Sendable
{
  case success(Success)
  case failure(CoreDataStoredTrackerCommandError)
}

enum CoreDataStoredTrackerCommandError: Codable, Equatable, Sendable {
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

  init?(_ error: TrackerCommandError) {
    switch error {
    case .itemNotFound(let itemID):
      self = .itemNotFound(itemID)
    case .futureQuickLogDate(let selected, let latestAllowed):
      self = .futureQuickLogDate(selected: selected, latestAllowed: latestAllowed)
    case .staleItemTrackingLifecycleRevision(let itemID, let expected, let actual):
      self = .staleItemTrackingLifecycleRevision(
        itemID: itemID,
        expected: expected,
        actual: actual
      )
    case .activeSessionExists(let sessionID):
      self = .activeSessionExists(sessionID)
    case .sessionNotFound(let sessionID):
      self = .sessionNotFound(sessionID)
    case .staleSessionLifecycleRevision(let sessionID, let expected, let actual):
      self = .staleSessionLifecycleRevision(
        sessionID: sessionID,
        expected: expected,
        actual: actual
      )
    case .staleProgressProjectionRevision(let sessionID, let expected, let actual):
      self = .staleProgressProjectionRevision(
        sessionID: sessionID,
        expected: expected,
        actual: actual
      )
    case .progressProjectionConflict(let sessionID, let expected, let actual):
      self = .progressProjectionConflict(
        sessionID: sessionID,
        expected: expected,
        actual: actual
      )
    case .invalidSessionTransition(let sessionID, let actual, let requested):
      self = .invalidSessionTransition(
        sessionID: sessionID,
        actual: actual,
        requested: requested
      )
    case .unsupportedTrackingMode(let sessionID, let actual):
      self = .unsupportedTrackingMode(sessionID: sessionID, actual: actual)
    case .sessionNotEmpty(let sessionID):
      self = .sessionNotEmpty(sessionID)
    case .idempotencyConflict, .nonFiniteTimestamp:
      return nil
    }
  }

  var error: TrackerCommandError {
    switch self {
    case .itemNotFound(let itemID):
      .itemNotFound(itemID)
    case .futureQuickLogDate(let selected, let latestAllowed):
      .futureQuickLogDate(selected: selected, latestAllowed: latestAllowed)
    case .staleItemTrackingLifecycleRevision(let itemID, let expected, let actual):
      .staleItemTrackingLifecycleRevision(
        itemID: itemID,
        expected: expected,
        actual: actual
      )
    case .activeSessionExists(let sessionID):
      .activeSessionExists(sessionID)
    case .sessionNotFound(let sessionID):
      .sessionNotFound(sessionID)
    case .staleSessionLifecycleRevision(let sessionID, let expected, let actual):
      .staleSessionLifecycleRevision(
        sessionID: sessionID,
        expected: expected,
        actual: actual
      )
    case .staleProgressProjectionRevision(let sessionID, let expected, let actual):
      .staleProgressProjectionRevision(
        sessionID: sessionID,
        expected: expected,
        actual: actual
      )
    case .progressProjectionConflict(let sessionID, let expected, let actual):
      .progressProjectionConflict(
        sessionID: sessionID,
        expected: expected,
        actual: actual
      )
    case .invalidSessionTransition(let sessionID, let actual, let requested):
      .invalidSessionTransition(
        sessionID: sessionID,
        actual: actual,
        requested: requested
      )
    case .unsupportedTrackingMode(let sessionID, let actual):
      .unsupportedTrackingMode(sessionID: sessionID, actual: actual)
    case .sessionNotEmpty(let sessionID):
      .sessionNotEmpty(sessionID)
    }
  }
}
