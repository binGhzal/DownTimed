import DownTimedApplication
import DownTimedDomain
import Foundation

enum StoredCommandKind: String {
  case capture
  case startTracking
  case quickLog
  case pauseTracking
  case resumeTracking
  case cancelEmptyTracking

  fileprivate var sessionTransitionSourceStates: [TrackingSessionState]? {
    switch self {
    case .pauseTracking:
      [.active]
    case .resumeTracking:
      [.paused]
    case .cancelEmptyTracking:
      [.active, .paused]
    case .capture, .startTracking, .quickLog:
      nil
    }
  }

  fileprivate var sessionTransitionTargetState: TrackingSessionState? {
    switch self {
    case .pauseTracking:
      .paused
    case .resumeTracking:
      .active
    case .cancelEmptyTracking:
      .cancelled
    case .capture, .startTracking, .quickLog:
      nil
    }
  }
}

extension TrackerCommandError {
  fileprivate var isIdempotencyConflict: Bool {
    if case .idempotencyConflict = self {
      return true
    }
    return false
  }
}

enum StoredOutcomeKind: String {
  case success
  case failure
}

enum StoredFailureKind: String {
  case itemNotFound
  case futureQuickLogDate
  case staleItemTrackingLifecycleRevision
  case activeSessionExists
  case sessionNotFound
  case staleSessionLifecycleRevision
  case staleProgressProjectionRevision
  case progressProjectionConflict
  case invalidSessionTransition
  case unsupportedTrackingMode
  case sessionNotEmpty
}

private struct StoredSessionTransitionCommand {
  let id: CommandID
  let sessionID: TrackingSessionID
  let sessionLifecycleBaseRevision: Int
  let progressBasis: ProgressProjectionBasis
  let occurredAt: Date
  let source: TrackerCommandSource
}

extension PauseTrackingCommand {
  fileprivate var storedTransition: StoredSessionTransitionCommand {
    StoredSessionTransitionCommand(
      id: id,
      sessionID: sessionID,
      sessionLifecycleBaseRevision: sessionLifecycleBaseRevision,
      progressBasis: progressBasis,
      occurredAt: occurredAt,
      source: source
    )
  }
}

extension ResumeTrackingCommand {
  fileprivate var storedTransition: StoredSessionTransitionCommand {
    StoredSessionTransitionCommand(
      id: id,
      sessionID: sessionID,
      sessionLifecycleBaseRevision: sessionLifecycleBaseRevision,
      progressBasis: progressBasis,
      occurredAt: occurredAt,
      source: source
    )
  }
}

extension CancelEmptyTrackingCommand {
  fileprivate var storedTransition: StoredSessionTransitionCommand {
    StoredSessionTransitionCommand(
      id: id,
      sessionID: sessionID,
      sessionLifecycleBaseRevision: sessionLifecycleBaseRevision,
      progressBasis: progressBasis,
      occurredAt: occurredAt,
      source: source
    )
  }
}

extension StoredOperation {
  static func captureSuccess(
    command: CaptureItemCommand,
    receipt: CommandReceipt
  ) -> StoredOperation {
    return StoredOperation(
      id: command.id.rawValue,
      commandKindRawValue: StoredCommandKind.capture.rawValue,
      commandTitle: command.title,
      commandContentKindRawValue: command.kind.rawValue,
      outcomeKindRawValue: StoredOutcomeKind.success.rawValue,
      receiptItemID: receipt.itemID.rawValue,
      receiptCommittedAt: receipt.committedAt
    )
  }

  static func startSuccess(
    command: StartTrackingCommand,
    receipt: StartTrackingReceipt
  ) -> StoredOperation {
    return StoredOperation(
      id: command.id.rawValue,
      commandKindRawValue: StoredCommandKind.startTracking.rawValue,
      commandItemID: command.itemID.rawValue,
      commandBaseRevision: command.itemTrackingLifecycleBaseRevision,
      commandEffectiveAt: command.effectiveAt,
      commandModeRawValue: command.mode.rawValue,
      outcomeKindRawValue: StoredOutcomeKind.success.rawValue,
      receiptItemID: receipt.item.itemID.rawValue,
      receiptSessionID: receipt.sessionID.rawValue,
      receiptCommittedAt: receipt.committedAt,
      receiptItemTitle: receipt.item.title,
      receiptItemSubtitle: receipt.item.subtitle,
      receiptItemDetail: receipt.item.detail,
      receiptItemKindRawValue: receipt.item.kind.rawValue,
      receiptItemProgressFraction: receipt.item.progressFraction,
      receiptItemAssetName: receipt.item.assetName,
      receiptItemTrackingRevision: receipt.itemTrackingLifecycleRevision
    )
  }

  static func startFailure(
    command: StartTrackingCommand,
    error: TrackerCommandError,
    recordedAt: Date
  ) throws -> StoredOperation {
    let failureKind: StoredFailureKind
    let failureItemID: UUID?
    let failureExpectedRevision: Int?
    let failureActualRevision: Int?
    let failureSessionID: UUID?

    switch error {
    case .itemNotFound(let itemID):
      failureKind = .itemNotFound
      failureItemID = itemID.rawValue
      failureExpectedRevision = nil
      failureActualRevision = nil
      failureSessionID = nil
    case .staleItemTrackingLifecycleRevision(let itemID, let expected, let actual):
      guard itemID == command.itemID,
        expected == command.itemTrackingLifecycleBaseRevision,
        actual >= 0,
        actual != expected
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      failureKind = .staleItemTrackingLifecycleRevision
      failureItemID = itemID.rawValue
      failureExpectedRevision = expected
      failureActualRevision = actual
      failureSessionID = nil
    case .activeSessionExists(let sessionID):
      failureKind = .activeSessionExists
      failureItemID = nil
      failureExpectedRevision = nil
      failureActualRevision = nil
      failureSessionID = sessionID.rawValue
    case .idempotencyConflict, .nonFiniteTimestamp, .sessionNotFound,
      .staleSessionLifecycleRevision,
      .staleProgressProjectionRevision, .progressProjectionConflict,
      .invalidSessionTransition, .unsupportedTrackingMode, .sessionNotEmpty,
      .futureQuickLogDate:
      throw SwiftDataTrackerStoreError.corruptStore
    }

    return StoredOperation(
      id: command.id.rawValue,
      commandKindRawValue: StoredCommandKind.startTracking.rawValue,
      commandItemID: command.itemID.rawValue,
      commandBaseRevision: command.itemTrackingLifecycleBaseRevision,
      commandEffectiveAt: command.effectiveAt,
      commandModeRawValue: command.mode.rawValue,
      outcomeKindRawValue: StoredOutcomeKind.failure.rawValue,
      failureKindRawValue: failureKind.rawValue,
      failureItemID: failureItemID,
      failureExpectedRevision: failureExpectedRevision,
      failureActualRevision: failureActualRevision,
      failureSessionID: failureSessionID,
      receiptCommittedAt: recordedAt
    )
  }

  static func quickLogSuccess(
    command: QuickLogCommand,
    receipt: QuickLogReceipt
  ) -> StoredOperation {
    let occurrence = StoredLogOccurrenceColumns(command.occurrence)
    return StoredOperation(
      id: command.id.rawValue,
      envelopeVersion: 3,
      commandKindRawValue: StoredCommandKind.quickLog.rawValue,
      commandItemID: command.itemID.rawValue,
      commandOccurredAt: occurrence.occurredAt,
      commandOccurrenceKindRawValue: occurrence.kindRawValue,
      commandLocalDateYear: occurrence.localDateYear,
      commandLocalDateMonth: occurrence.localDateMonth,
      commandLocalDateDay: occurrence.localDateDay,
      commandSelectedTimeZoneIdentifier: occurrence.selectedTimeZoneIdentifier,
      commandSourceRawValue: command.source.rawValue,
      outcomeKindRawValue: StoredOutcomeKind.success.rawValue,
      receiptItemID: receipt.itemID.rawValue,
      receiptLogEventID: receipt.logEventID.rawValue,
      receiptCommittedAt: receipt.committedAt
    )
  }

  static func quickLogFailure(
    command: QuickLogCommand,
    missingItemID: LibraryItemID,
    recordedAt: Date
  ) -> StoredOperation {
    let occurrence = StoredLogOccurrenceColumns(command.occurrence)
    return StoredOperation(
      id: command.id.rawValue,
      envelopeVersion: 3,
      commandKindRawValue: StoredCommandKind.quickLog.rawValue,
      commandItemID: command.itemID.rawValue,
      commandOccurredAt: occurrence.occurredAt,
      commandOccurrenceKindRawValue: occurrence.kindRawValue,
      commandLocalDateYear: occurrence.localDateYear,
      commandLocalDateMonth: occurrence.localDateMonth,
      commandLocalDateDay: occurrence.localDateDay,
      commandSelectedTimeZoneIdentifier: occurrence.selectedTimeZoneIdentifier,
      commandSourceRawValue: command.source.rawValue,
      outcomeKindRawValue: StoredOutcomeKind.failure.rawValue,
      failureKindRawValue: StoredFailureKind.itemNotFound.rawValue,
      failureItemID: missingItemID.rawValue,
      receiptCommittedAt: recordedAt
    )
  }

  static func quickLogFutureDateFailure(
    command: QuickLogCommand,
    latestAllowed: LocalDate,
    recordedAt: Date
  ) -> StoredOperation {
    let occurrence = StoredLogOccurrenceColumns(command.occurrence)
    return StoredOperation(
      id: command.id.rawValue,
      envelopeVersion: 3,
      commandKindRawValue: StoredCommandKind.quickLog.rawValue,
      commandItemID: command.itemID.rawValue,
      commandOccurredAt: occurrence.occurredAt,
      commandOccurrenceKindRawValue: occurrence.kindRawValue,
      commandLocalDateYear: occurrence.localDateYear,
      commandLocalDateMonth: occurrence.localDateMonth,
      commandLocalDateDay: occurrence.localDateDay,
      commandSelectedTimeZoneIdentifier: occurrence.selectedTimeZoneIdentifier,
      commandSourceRawValue: command.source.rawValue,
      outcomeKindRawValue: StoredOutcomeKind.failure.rawValue,
      failureKindRawValue: StoredFailureKind.futureQuickLogDate.rawValue,
      failureLatestAllowedYear: latestAllowed.year,
      failureLatestAllowedMonth: latestAllowed.month,
      failureLatestAllowedDay: latestAllowed.day,
      receiptCommittedAt: recordedAt
    )
  }

  static func pauseSuccess(
    command: PauseTrackingCommand,
    receipt: PauseTrackingReceipt
  ) -> StoredOperation {
    sessionTransitionSuccess(
      kind: .pauseTracking,
      command: command.storedTransition,
      session: receipt.session,
      committedAt: receipt.committedAt
    )
  }

  static func resumeSuccess(
    command: ResumeTrackingCommand,
    receipt: ResumeTrackingReceipt
  ) -> StoredOperation {
    sessionTransitionSuccess(
      kind: .resumeTracking,
      command: command.storedTransition,
      session: receipt.session,
      committedAt: receipt.committedAt
    )
  }

  static func cancelEmptySuccess(
    command: CancelEmptyTrackingCommand,
    receipt: CancelEmptyTrackingReceipt
  ) -> StoredOperation {
    sessionTransitionSuccess(
      kind: .cancelEmptyTracking,
      command: command.storedTransition,
      session: receipt.session,
      committedAt: receipt.committedAt
    )
  }

  static func pauseFailure(
    command: PauseTrackingCommand,
    error: TrackerCommandError,
    recordedAt: Date
  ) throws -> StoredOperation {
    try sessionTransitionFailure(
      kind: .pauseTracking,
      command: command.storedTransition,
      error: error,
      recordedAt: recordedAt
    )
  }

  static func resumeFailure(
    command: ResumeTrackingCommand,
    error: TrackerCommandError,
    recordedAt: Date
  ) throws -> StoredOperation {
    try sessionTransitionFailure(
      kind: .resumeTracking,
      command: command.storedTransition,
      error: error,
      recordedAt: recordedAt
    )
  }

  static func cancelEmptyFailure(
    command: CancelEmptyTrackingCommand,
    error: TrackerCommandError,
    recordedAt: Date
  ) throws -> StoredOperation {
    try sessionTransitionFailure(
      kind: .cancelEmptyTracking,
      command: command.storedTransition,
      error: error,
      recordedAt: recordedAt
    )
  }

  private static func sessionTransitionSuccess(
    kind: StoredCommandKind,
    command: StoredSessionTransitionCommand,
    session: TrackingSessionSummary,
    committedAt: Date
  ) -> StoredOperation {
    StoredOperation(
      id: command.id.rawValue,
      envelopeVersion: 2,
      commandKindRawValue: kind.rawValue,
      commandSessionID: command.sessionID.rawValue,
      commandBaseRevision: command.sessionLifecycleBaseRevision,
      commandProgressRevision: command.progressBasis.revision,
      commandProgressDigest: command.progressBasis.digest.rawValue,
      commandOccurredAt: command.occurredAt,
      commandSourceRawValue: command.source.rawValue,
      outcomeKindRawValue: StoredOutcomeKind.success.rawValue,
      receiptItemID: session.itemID.rawValue,
      receiptSessionID: session.sessionID.rawValue,
      receiptCommittedAt: committedAt,
      receiptItemTitle: session.media.title,
      receiptItemSubtitle: session.media.subtitle,
      receiptItemDetail: session.media.detail,
      receiptItemKindRawValue: session.media.kind.rawValue,
      receiptItemProgressFraction: session.media.progressFraction,
      receiptItemAssetName: session.media.assetName,
      receiptItemTrackingRevision: session.media.trackingLifecycleRevision,
      receiptSessionModeRawValue: session.mode.rawValue,
      receiptSessionStateRawValue: session.state.rawValue,
      receiptSessionStartDate: session.startDate,
      receiptSessionLifecycleRevision: session.lifecycleRevision,
      receiptSessionProgressRevision: session.progressBasis.revision,
      receiptSessionProgressDigest: session.progressBasis.digest.rawValue
    )
  }

  private static func sessionTransitionFailure(
    kind: StoredCommandKind,
    command: StoredSessionTransitionCommand,
    error: TrackerCommandError,
    recordedAt: Date
  ) throws -> StoredOperation {
    let failureKind: StoredFailureKind
    let expectedRevision: Int?
    let actualRevision: Int?
    let expectedDigest: Data?
    let actualDigest: Data?
    let actualState: String?
    let requestedState: String?

    switch error {
    case .sessionNotFound(let sessionID):
      guard sessionID == command.sessionID else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      failureKind = .sessionNotFound
      expectedRevision = nil
      actualRevision = nil
      expectedDigest = nil
      actualDigest = nil
      actualState = nil
      requestedState = nil
    case .staleSessionLifecycleRevision(let sessionID, let expected, let actual):
      guard sessionID == command.sessionID,
        expected == command.sessionLifecycleBaseRevision,
        actual >= 0,
        actual != expected
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      failureKind = .staleSessionLifecycleRevision
      expectedRevision = expected
      actualRevision = actual
      expectedDigest = nil
      actualDigest = nil
      actualState = nil
      requestedState = nil
    case .staleProgressProjectionRevision(let sessionID, let expected, let actual):
      guard sessionID == command.sessionID,
        expected == command.progressBasis.revision,
        actual >= 0,
        actual != expected
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      failureKind = .staleProgressProjectionRevision
      expectedRevision = expected
      actualRevision = actual
      expectedDigest = nil
      actualDigest = nil
      actualState = nil
      requestedState = nil
    case .progressProjectionConflict(let sessionID, let expected, let actual):
      guard sessionID == command.sessionID,
        expected == command.progressBasis.digest,
        actual != expected
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      failureKind = .progressProjectionConflict
      expectedRevision = nil
      actualRevision = nil
      expectedDigest = expected.rawValue
      actualDigest = actual.rawValue
      actualState = nil
      requestedState = nil
    case .invalidSessionTransition(let sessionID, let actual, let requested):
      guard sessionID == command.sessionID,
        requested == kind.sessionTransitionTargetState,
        let sourceStates = kind.sessionTransitionSourceStates,
        !sourceStates.contains(actual)
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      failureKind = .invalidSessionTransition
      expectedRevision = nil
      actualRevision = nil
      expectedDigest = nil
      actualDigest = nil
      actualState = actual.rawValue
      requestedState = requested.rawValue
    case .unsupportedTrackingMode(let sessionID, let actual):
      guard kind == .cancelEmptyTracking,
        sessionID == command.sessionID,
        actual != .justEnjoying
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      failureKind = .unsupportedTrackingMode
      expectedRevision = nil
      actualRevision = nil
      expectedDigest = nil
      actualDigest = nil
      actualState = actual.rawValue
      requestedState = nil
    case .sessionNotEmpty(let sessionID):
      guard kind == .cancelEmptyTracking,
        sessionID == command.sessionID,
        command.progressBasis != .emptyV1
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      failureKind = .sessionNotEmpty
      expectedRevision = nil
      actualRevision = nil
      expectedDigest = nil
      actualDigest = nil
      actualState = nil
      requestedState = nil
    case .idempotencyConflict, .nonFiniteTimestamp, .itemNotFound,
      .staleItemTrackingLifecycleRevision, .activeSessionExists,
      .futureQuickLogDate:
      throw SwiftDataTrackerStoreError.corruptStore
    }

    return StoredOperation(
      id: command.id.rawValue,
      envelopeVersion: 2,
      commandKindRawValue: kind.rawValue,
      commandSessionID: command.sessionID.rawValue,
      commandBaseRevision: command.sessionLifecycleBaseRevision,
      commandProgressRevision: command.progressBasis.revision,
      commandProgressDigest: command.progressBasis.digest.rawValue,
      commandOccurredAt: command.occurredAt,
      commandSourceRawValue: command.source.rawValue,
      outcomeKindRawValue: StoredOutcomeKind.failure.rawValue,
      failureKindRawValue: failureKind.rawValue,
      failureExpectedRevision: expectedRevision,
      failureActualRevision: actualRevision,
      failureExpectedProgressDigest: expectedDigest,
      failureActualProgressDigest: actualDigest,
      failureActualStateRawValue: actualState,
      failureRequestedStateRawValue: requestedState,
      failureSessionID: command.sessionID.rawValue,
      receiptCommittedAt: recordedAt
    )
  }

  func replayCapture(_ command: CaptureItemCommand) throws -> CommandReceipt {
    try validateEnvelopeHeader()
    guard commandKindRawValue == StoredCommandKind.capture.rawValue else {
      throw TrackerCommandError.idempotencyConflict(command.id)
    }
    try validateLegacyEnvelopeShape()
    guard
      let commandTitle,
      let commandContentKindRawValue,
      ContentKind(rawValue: commandContentKindRawValue) != nil,
      commandItemID == nil,
      commandBaseRevision == nil,
      commandEffectiveAt == nil,
      commandModeRawValue == nil,
      commandOccurredAt == nil
    else {
      throw SwiftDataTrackerStoreError.corruptStore
    }
    guard commandTitle == command.title,
      commandContentKindRawValue == command.kind.rawValue
    else {
      throw TrackerCommandError.idempotencyConflict(command.id)
    }
    guard
      outcomeKindRawValue == StoredOutcomeKind.success.rawValue,
      failureKindRawValue == nil,
      failureItemID == nil,
      failureExpectedRevision == nil,
      failureActualRevision == nil,
      failureSessionID == nil,
      let receiptItemID,
      receiptItemID == id,
      receiptSessionID == nil,
      receiptLogEventID == nil,
      receiptItemTitle == nil,
      receiptItemSubtitle == nil,
      receiptItemDetail == nil,
      receiptItemKindRawValue == nil,
      receiptItemProgressFraction == nil,
      receiptItemAssetName == nil,
      receiptItemTrackingRevision == nil
    else {
      throw SwiftDataTrackerStoreError.corruptStore
    }

    return CommandReceipt(
      commandID: command.id,
      itemID: LibraryItemID(rawValue: receiptItemID),
      committedAt: receiptCommittedAt
    )
  }

  func replayStart(_ command: StartTrackingCommand) throws -> StartTrackingReceipt {
    try validateEnvelopeHeader()
    guard commandKindRawValue == StoredCommandKind.startTracking.rawValue else {
      throw TrackerCommandError.idempotencyConflict(command.id)
    }
    try validateLegacyEnvelopeShape()
    guard
      commandTitle == nil,
      commandContentKindRawValue == nil,
      let commandItemID,
      let commandBaseRevision,
      let commandEffectiveAt,
      let commandModeRawValue,
      TrackingMode(rawValue: commandModeRawValue) == .justEnjoying,
      commandOccurredAt == nil
    else {
      throw SwiftDataTrackerStoreError.corruptStore
    }
    guard
      commandItemID == command.itemID.rawValue,
      commandBaseRevision == command.itemTrackingLifecycleBaseRevision,
      commandEffectiveAt == command.effectiveAt,
      commandModeRawValue == command.mode.rawValue
    else {
      throw TrackerCommandError.idempotencyConflict(command.id)
    }

    switch StoredOutcomeKind(rawValue: outcomeKindRawValue) {
    case .success:
      return try decodeStartSuccess(command)
    case .failure:
      throw try decodeStartFailure(command)
    case nil:
      throw SwiftDataTrackerStoreError.corruptStore
    }
  }

  func replayQuickLog(_ command: QuickLogCommand) throws -> QuickLogReceipt {
    try validateEnvelopeHeader()
    guard commandKindRawValue == StoredCommandKind.quickLog.rawValue else {
      throw TrackerCommandError.idempotencyConflict(command.id)
    }
    guard
      envelopeVersion == 1 || envelopeVersion == 3,
      commandTitle == nil,
      commandContentKindRawValue == nil,
      let commandItemID,
      commandSessionID == nil,
      commandBaseRevision == nil,
      commandProgressRevision == nil,
      commandProgressDigest == nil,
      commandEffectiveAt == nil,
      commandModeRawValue == nil,
      let commandSourceRawValue,
      let storedSource = TrackerCommandSource(rawValue: commandSourceRawValue)
    else {
      throw SwiftDataTrackerStoreError.corruptStore
    }
    let storedOccurrence = try decodedQuickLogOccurrence()
    if envelopeVersion == 1 {
      guard case .instant = storedOccurrence else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
    }
    guard commandItemID == command.itemID.rawValue,
      storedOccurrence == command.occurrence,
      storedSource == command.source
    else {
      throw TrackerCommandError.idempotencyConflict(command.id)
    }

    guard failureExpectedProgressDigest == nil,
      failureActualProgressDigest == nil,
      failureActualStateRawValue == nil,
      failureRequestedStateRawValue == nil,
      receiptSessionModeRawValue == nil,
      receiptSessionStateRawValue == nil,
      receiptSessionStartDate == nil,
      receiptSessionLifecycleRevision == nil,
      receiptSessionProgressRevision == nil,
      receiptSessionProgressDigest == nil
    else {
      throw SwiftDataTrackerStoreError.corruptStore
    }

    switch StoredOutcomeKind(rawValue: outcomeKindRawValue) {
    case .success:
      guard
        failureKindRawValue == nil,
        failureItemID == nil,
        failureExpectedRevision == nil,
        failureActualRevision == nil,
        failureSessionID == nil,
        failureLatestAllowedYear == nil,
        failureLatestAllowedMonth == nil,
        failureLatestAllowedDay == nil,
        let receiptItemID,
        receiptItemID == command.itemID.rawValue,
        receiptSessionID == nil,
        let receiptLogEventID,
        receiptLogEventID == id,
        receiptItemTitle == nil,
        receiptItemSubtitle == nil,
        receiptItemDetail == nil,
        receiptItemKindRawValue == nil,
        receiptItemProgressFraction == nil,
        receiptItemAssetName == nil,
        receiptItemTrackingRevision == nil
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      return QuickLogReceipt(
        command: command,
        itemID: LibraryItemID(rawValue: receiptItemID),
        logEventID: LogEventID(rawValue: receiptLogEventID),
        committedAt: receiptCommittedAt
      )
    case .failure:
      guard
        failureExpectedRevision == nil,
        failureActualRevision == nil,
        failureSessionID == nil,
        receiptItemID == nil,
        receiptSessionID == nil,
        receiptLogEventID == nil,
        receiptItemTitle == nil,
        receiptItemSubtitle == nil,
        receiptItemDetail == nil,
        receiptItemKindRawValue == nil,
        receiptItemProgressFraction == nil,
        receiptItemAssetName == nil,
        receiptItemTrackingRevision == nil
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      switch failureKindRawValue.flatMap(StoredFailureKind.init(rawValue:)) {
      case .itemNotFound:
        guard let failureItemID,
          failureItemID == command.itemID.rawValue,
          failureLatestAllowedYear == nil,
          failureLatestAllowedMonth == nil,
          failureLatestAllowedDay == nil
        else {
          throw SwiftDataTrackerStoreError.corruptStore
        }
        throw TrackerCommandError.itemNotFound(LibraryItemID(rawValue: failureItemID))
      case .futureQuickLogDate:
        guard failureItemID == nil,
          case .localDate(let selectedDate, _) = storedOccurrence,
          let failureLatestAllowedYear,
          let failureLatestAllowedMonth,
          let failureLatestAllowedDay,
          let latestAllowed = LocalDate(
            year: failureLatestAllowedYear,
            month: failureLatestAllowedMonth,
            day: failureLatestAllowedDay
          ),
          selectedDate > latestAllowed
        else {
          throw SwiftDataTrackerStoreError.corruptStore
        }
        throw TrackerCommandError.futureQuickLogDate(
          selected: selectedDate,
          latestAllowed: latestAllowed
        )
      case .staleItemTrackingLifecycleRevision, .activeSessionExists,
        .sessionNotFound, .staleSessionLifecycleRevision,
        .staleProgressProjectionRevision, .progressProjectionConflict,
        .invalidSessionTransition, .unsupportedTrackingMode, .sessionNotEmpty,
        nil:
        throw SwiftDataTrackerStoreError.corruptStore
      }
    case nil:
      throw SwiftDataTrackerStoreError.corruptStore
    }
  }

  func replayPause(_ command: PauseTrackingCommand) throws -> PauseTrackingReceipt {
    let session = try replaySessionTransition(
      kind: .pauseTracking,
      command: command.storedTransition,
      requestedState: .paused
    )
    return PauseTrackingReceipt(
      command: command,
      session: session,
      committedAt: receiptCommittedAt
    )
  }

  func replayResume(_ command: ResumeTrackingCommand) throws -> ResumeTrackingReceipt {
    let session = try replaySessionTransition(
      kind: .resumeTracking,
      command: command.storedTransition,
      requestedState: .active
    )
    return ResumeTrackingReceipt(
      command: command,
      session: session,
      committedAt: receiptCommittedAt
    )
  }

  func replayCancelEmpty(
    _ command: CancelEmptyTrackingCommand
  ) throws -> CancelEmptyTrackingReceipt {
    let session = try replaySessionTransition(
      kind: .cancelEmptyTracking,
      command: command.storedTransition,
      requestedState: .cancelled
    )
    return CancelEmptyTrackingReceipt(
      command: command,
      session: session,
      committedAt: receiptCommittedAt
    )
  }

  private func replaySessionTransition(
    kind: StoredCommandKind,
    command: StoredSessionTransitionCommand,
    requestedState: TrackingSessionState
  ) throws -> TrackingSessionSummary {
    try validateEnvelopeHeader()
    guard commandKindRawValue == kind.rawValue else {
      throw TrackerCommandError.idempotencyConflict(command.id)
    }
    guard envelopeVersion == 2,
      commandTitle == nil,
      commandContentKindRawValue == nil,
      commandItemID == nil,
      let commandSessionID,
      let commandBaseRevision,
      let commandProgressRevision,
      let commandProgressDigest,
      ProgressProjectionDigest(rawValue: commandProgressDigest) != nil,
      commandEffectiveAt == nil,
      commandModeRawValue == nil,
      let commandOccurredAt,
      commandOccurrenceKindRawValue == nil,
      commandLocalDateYear == nil,
      commandLocalDateMonth == nil,
      commandLocalDateDay == nil,
      commandSelectedTimeZoneIdentifier == nil,
      let commandSourceRawValue,
      TrackerCommandSource(rawValue: commandSourceRawValue) != nil
    else {
      throw SwiftDataTrackerStoreError.corruptStore
    }
    guard commandSessionID == command.sessionID.rawValue,
      commandBaseRevision == command.sessionLifecycleBaseRevision,
      commandProgressRevision == command.progressBasis.revision,
      commandProgressDigest == command.progressBasis.digest.rawValue,
      commandOccurredAt == command.occurredAt,
      commandSourceRawValue == command.source.rawValue
    else {
      throw TrackerCommandError.idempotencyConflict(command.id)
    }

    switch StoredOutcomeKind(rawValue: outcomeKindRawValue) {
    case .success:
      if kind == .cancelEmptyTracking {
        guard command.progressBasis == .emptyV1 else {
          throw SwiftDataTrackerStoreError.corruptStore
        }
      }
      return try decodeSessionTransitionSuccess(
        command: command,
        requestedState: requestedState
      )
    case .failure:
      throw try decodeSessionTransitionFailure(
        kind: kind,
        command: command,
        requestedState: requestedState
      )
    case nil:
      throw SwiftDataTrackerStoreError.corruptStore
    }
  }

  private func decodeSessionTransitionSuccess(
    command: StoredSessionTransitionCommand,
    requestedState: TrackingSessionState
  ) throws -> TrackingSessionSummary {
    let (resultingRevision, overflowed) =
      command.sessionLifecycleBaseRevision.addingReportingOverflow(1)
    guard command.sessionLifecycleBaseRevision >= 0,
      command.progressBasis.revision >= 0,
      !overflowed,
      failureKindRawValue == nil,
      failureItemID == nil,
      failureExpectedRevision == nil,
      failureActualRevision == nil,
      failureLatestAllowedYear == nil,
      failureLatestAllowedMonth == nil,
      failureLatestAllowedDay == nil,
      failureExpectedProgressDigest == nil,
      failureActualProgressDigest == nil,
      failureActualStateRawValue == nil,
      failureRequestedStateRawValue == nil,
      failureSessionID == nil,
      let receiptItemID,
      let receiptSessionID,
      receiptSessionID == command.sessionID.rawValue,
      receiptLogEventID == nil,
      let receiptItemTitle,
      let receiptItemSubtitle,
      let receiptItemDetail,
      let receiptItemKindRawValue,
      let receiptItemKind = ContentKind(rawValue: receiptItemKindRawValue),
      let receiptItemAssetName,
      let receiptItemTrackingRevision,
      receiptItemTrackingRevision >= 0,
      let receiptSessionModeRawValue,
      let receiptSessionMode = TrackingMode(rawValue: receiptSessionModeRawValue),
      receiptSessionMode == .justEnjoying,
      let receiptSessionStateRawValue,
      TrackingSessionState(rawValue: receiptSessionStateRawValue) == requestedState,
      let receiptSessionStartDate,
      let receiptSessionLifecycleRevision,
      receiptSessionLifecycleRevision == resultingRevision,
      let receiptSessionProgressRevision,
      receiptSessionProgressRevision == command.progressBasis.revision,
      let receiptSessionProgressDigest,
      receiptSessionProgressDigest == command.progressBasis.digest.rawValue
    else {
      throw SwiftDataTrackerStoreError.corruptStore
    }
    let media = MediaSummary(
      id: LibraryItemID(rawValue: receiptItemID),
      title: receiptItemTitle,
      subtitle: receiptItemSubtitle,
      detail: receiptItemDetail,
      kind: receiptItemKind,
      progressFraction: receiptItemProgressFraction,
      assetName: receiptItemAssetName,
      trackingLifecycleRevision: receiptItemTrackingRevision
    )
    return TrackingSessionSummary(
      id: TrackingSessionID(rawValue: receiptSessionID),
      media: media,
      mode: receiptSessionMode,
      state: requestedState,
      startDate: receiptSessionStartDate,
      lifecycleRevision: receiptSessionLifecycleRevision,
      progressBasis: command.progressBasis
    )
  }

  private func decodeSessionTransitionFailure(
    kind: StoredCommandKind,
    command: StoredSessionTransitionCommand,
    requestedState: TrackingSessionState
  ) throws -> TrackerCommandError {
    guard receiptItemID == nil,
      receiptSessionID == nil,
      receiptLogEventID == nil,
      receiptItemTitle == nil,
      receiptItemSubtitle == nil,
      receiptItemDetail == nil,
      receiptItemKindRawValue == nil,
      receiptItemProgressFraction == nil,
      receiptItemAssetName == nil,
      receiptItemTrackingRevision == nil,
      receiptSessionModeRawValue == nil,
      receiptSessionStateRawValue == nil,
      receiptSessionStartDate == nil,
      receiptSessionLifecycleRevision == nil,
      receiptSessionProgressRevision == nil,
      receiptSessionProgressDigest == nil,
      failureItemID == nil,
      failureLatestAllowedYear == nil,
      failureLatestAllowedMonth == nil,
      failureLatestAllowedDay == nil,
      let failureKindRawValue,
      let failureKind = StoredFailureKind(rawValue: failureKindRawValue),
      failureSessionID == command.sessionID.rawValue
    else {
      throw SwiftDataTrackerStoreError.corruptStore
    }

    switch failureKind {
    case .sessionNotFound:
      guard failureExpectedRevision == nil,
        failureActualRevision == nil,
        failureExpectedProgressDigest == nil,
        failureActualProgressDigest == nil,
        failureActualStateRawValue == nil,
        failureRequestedStateRawValue == nil
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      return .sessionNotFound(command.sessionID)
    case .staleSessionLifecycleRevision:
      guard let failureExpectedRevision,
        failureExpectedRevision == command.sessionLifecycleBaseRevision,
        let failureActualRevision,
        failureActualRevision >= 0,
        failureActualRevision != failureExpectedRevision,
        failureExpectedProgressDigest == nil,
        failureActualProgressDigest == nil,
        failureActualStateRawValue == nil,
        failureRequestedStateRawValue == nil
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      return .staleSessionLifecycleRevision(
        sessionID: command.sessionID,
        expected: failureExpectedRevision,
        actual: failureActualRevision
      )
    case .staleProgressProjectionRevision:
      guard let failureExpectedRevision,
        failureExpectedRevision == command.progressBasis.revision,
        let failureActualRevision,
        failureActualRevision >= 0,
        failureActualRevision != failureExpectedRevision,
        failureExpectedProgressDigest == nil,
        failureActualProgressDigest == nil,
        failureActualStateRawValue == nil,
        failureRequestedStateRawValue == nil
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      return .staleProgressProjectionRevision(
        sessionID: command.sessionID,
        expected: failureExpectedRevision,
        actual: failureActualRevision
      )
    case .progressProjectionConflict:
      guard failureExpectedRevision == nil,
        failureActualRevision == nil,
        let failureExpectedProgressDigest,
        let expected = ProgressProjectionDigest(rawValue: failureExpectedProgressDigest),
        expected == command.progressBasis.digest,
        let failureActualProgressDigest,
        let actual = ProgressProjectionDigest(rawValue: failureActualProgressDigest),
        actual != expected,
        failureActualStateRawValue == nil,
        failureRequestedStateRawValue == nil
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      return .progressProjectionConflict(
        sessionID: command.sessionID,
        expected: expected,
        actual: actual
      )
    case .invalidSessionTransition:
      guard failureExpectedRevision == nil,
        failureActualRevision == nil,
        failureExpectedProgressDigest == nil,
        failureActualProgressDigest == nil,
        let failureActualStateRawValue,
        let actual = TrackingSessionState(rawValue: failureActualStateRawValue),
        let failureRequestedStateRawValue,
        TrackingSessionState(rawValue: failureRequestedStateRawValue) == requestedState,
        requestedState == kind.sessionTransitionTargetState,
        let sourceStates = kind.sessionTransitionSourceStates,
        !sourceStates.contains(actual)
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      return .invalidSessionTransition(
        sessionID: command.sessionID,
        actual: actual,
        requested: requestedState
      )
    case .unsupportedTrackingMode:
      guard kind == .cancelEmptyTracking,
        failureExpectedRevision == nil,
        failureActualRevision == nil,
        failureExpectedProgressDigest == nil,
        failureActualProgressDigest == nil,
        let failureActualStateRawValue,
        let actual = TrackingMode(rawValue: failureActualStateRawValue),
        actual != .justEnjoying,
        failureRequestedStateRawValue == nil
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      return .unsupportedTrackingMode(sessionID: command.sessionID, actual: actual)
    case .sessionNotEmpty:
      guard kind == .cancelEmptyTracking,
        command.progressBasis != .emptyV1,
        failureExpectedRevision == nil,
        failureActualRevision == nil,
        failureExpectedProgressDigest == nil,
        failureActualProgressDigest == nil,
        failureActualStateRawValue == nil,
        failureRequestedStateRawValue == nil
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      return .sessionNotEmpty(command.sessionID)
    case .itemNotFound, .staleItemTrackingLifecycleRevision,
      .activeSessionExists, .futureQuickLogDate:
      throw SwiftDataTrackerStoreError.corruptStore
    }
  }

  private func storedPauseCommand(commandID: CommandID) throws -> PauseTrackingCommand {
    let command = try storedSessionTransitionCommand(commandID: commandID)
    return PauseTrackingCommand(
      id: command.id,
      sessionID: command.sessionID,
      sessionLifecycleBaseRevision: command.sessionLifecycleBaseRevision,
      progressBasis: command.progressBasis,
      occurredAt: command.occurredAt,
      source: command.source
    )
  }

  private func storedResumeCommand(commandID: CommandID) throws -> ResumeTrackingCommand {
    let command = try storedSessionTransitionCommand(commandID: commandID)
    return ResumeTrackingCommand(
      id: command.id,
      sessionID: command.sessionID,
      sessionLifecycleBaseRevision: command.sessionLifecycleBaseRevision,
      progressBasis: command.progressBasis,
      occurredAt: command.occurredAt,
      source: command.source
    )
  }

  private func storedCancelEmptyCommand(
    commandID: CommandID
  ) throws -> CancelEmptyTrackingCommand {
    let command = try storedSessionTransitionCommand(commandID: commandID)
    return CancelEmptyTrackingCommand(
      id: command.id,
      sessionID: command.sessionID,
      sessionLifecycleBaseRevision: command.sessionLifecycleBaseRevision,
      progressBasis: command.progressBasis,
      occurredAt: command.occurredAt,
      source: command.source
    )
  }

  private func storedSessionTransitionCommand(
    commandID: CommandID
  ) throws -> StoredSessionTransitionCommand {
    guard let commandSessionID,
      let commandBaseRevision,
      let commandProgressRevision,
      let commandProgressDigest,
      let digest = ProgressProjectionDigest(rawValue: commandProgressDigest),
      let commandOccurredAt,
      let commandSourceRawValue,
      let source = TrackerCommandSource(rawValue: commandSourceRawValue)
    else {
      throw SwiftDataTrackerStoreError.corruptStore
    }
    return StoredSessionTransitionCommand(
      id: commandID,
      sessionID: TrackingSessionID(rawValue: commandSessionID),
      sessionLifecycleBaseRevision: commandBaseRevision,
      progressBasis: ProgressProjectionBasis(
        revision: commandProgressRevision,
        digest: digest
      ),
      occurredAt: commandOccurredAt,
      source: source
    )
  }

  private func validateStoredSessionTransitionSuccess(
    command: StoredSessionTransitionCommand,
    receiptSession: TrackingSessionSummary,
    lifecycleKind: StoredSessionLifecycleKind,
    expectedFromStates: [TrackingSessionState],
    expectedToState: TrackingSessionState,
    requiresEmptyJustEnjoyingSession: Bool = false,
    libraryItems: [UUID: StoredLibraryItem],
    sessions: [UUID: StoredTrackingSession],
    operations: [UUID: StoredOperation],
    lifecycleEvents: [UUID: StoredSessionLifecycleEvent]
  ) throws {
    let expectedFromStateRawValues = expectedFromStates.map(\.rawValue)
    guard let item = libraryItems[receiptSession.itemID.rawValue],
      let itemKind = ContentKind(rawValue: item.kindRawValue),
      receiptSession.media.title == item.title,
      receiptSession.media.subtitle == "Just Enjoying",
      receiptSession.media.detail == "Started",
      receiptSession.media.kind == itemKind,
      receiptSession.media.progressFraction == nil,
      receiptSession.media.assetName == "captured-\(itemKind.rawValue)",
      let currentSession = sessions[command.sessionID.rawValue],
      currentSession.itemID == receiptSession.itemID.rawValue,
      receiptSession.mode.rawValue == currentSession.modeRawValue,
      receiptSession.startDate == currentSession.startDate,
      currentSession.lifecycleRevision >= receiptSession.lifecycleRevision,
      currentSession.progressProjectionRevision >= receiptSession.progressBasis.revision,
      let startOperation = operations[currentSession.id],
      startOperation.commandKindRawValue == StoredCommandKind.startTracking.rawValue,
      startOperation.outcomeKindRawValue == StoredOutcomeKind.success.rawValue,
      startOperation.commandEffectiveAt == currentSession.startDate,
      startOperation.receiptItemID == currentSession.itemID,
      startOperation.receiptSessionID == currentSession.id,
      startOperation.receiptItemTrackingRevision
        == receiptSession.media.trackingLifecycleRevision,
      let event = lifecycleEvents[command.id.rawValue],
      event.id == command.id.rawValue,
      event.sessionID == command.sessionID.rawValue,
      event.itemID == receiptSession.itemID.rawValue,
      event.kindRawValue == lifecycleKind.rawValue,
      event.fromStateRawValue.map(expectedFromStateRawValues.contains) == true,
      event.toStateRawValue == expectedToState.rawValue,
      event.baseLifecycleRevision == command.sessionLifecycleBaseRevision,
      event.resultingLifecycleRevision == receiptSession.lifecycleRevision,
      event.progressProjectionRevision == command.progressBasis.revision,
      event.progressProjectionDigest == command.progressBasis.digest.rawValue,
      event.occurredAt == command.occurredAt,
      event.recordedAt == receiptCommittedAt,
      event.sourceRawValue == command.source.rawValue
    else {
      throw SwiftDataTrackerStoreError.corruptStore
    }
    if requiresEmptyJustEnjoyingSession {
      guard receiptSession.mode == .justEnjoying,
        receiptSession.progressBasis == .emptyV1
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
    }
    if currentSession.lifecycleRevision == receiptSession.lifecycleRevision {
      guard currentSession.stateRawValue == expectedToState.rawValue else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
    }
  }

  func commandKind(for requestedCommandID: CommandID) throws -> StoredCommandKind {
    try validateEnvelopeHeader()
    guard let kind = StoredCommandKind(rawValue: commandKindRawValue) else {
      throw SwiftDataTrackerStoreError.corruptStore
    }
    guard id == requestedCommandID.rawValue else {
      throw SwiftDataTrackerStoreError.corruptStore
    }
    return kind
  }

  func validateIntegrity(
    libraryItems: [UUID: StoredLibraryItem],
    sessions: [UUID: StoredTrackingSession],
    logEvents: [UUID: StoredLogEvent],
    operations: [UUID: StoredOperation],
    lifecycleEvents: [UUID: StoredSessionLifecycleEvent]
  ) throws {
    let commandID = CommandID(rawValue: id)
    switch try commandKind(for: commandID) {
    case .capture:
      guard let commandTitle,
        let commandContentKindRawValue,
        let kind = ContentKind(rawValue: commandContentKindRawValue)
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      let receipt = try replayCapture(
        CaptureItemCommand(id: commandID, title: commandTitle, kind: kind)
      )
      guard let item = libraryItems[receipt.itemID.rawValue],
        item.title == commandTitle,
        item.kindRawValue == kind.rawValue,
        item.trackingLifecycleRevision >= 0,
        item.createdAt == receipt.committedAt,
        item.updatedAt >= item.createdAt
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
    case .startTracking:
      guard let commandItemID,
        let commandBaseRevision,
        let commandEffectiveAt,
        commandModeRawValue == TrackingMode.justEnjoying.rawValue
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      let command = StartTrackingCommand(
        id: commandID,
        itemID: LibraryItemID(rawValue: commandItemID),
        itemTrackingLifecycleBaseRevision: commandBaseRevision,
        effectiveAt: commandEffectiveAt
      )
      do {
        let receipt = try replayStart(command)
        guard let item = libraryItems[receipt.item.itemID.rawValue],
          let itemKind = ContentKind(rawValue: item.kindRawValue),
          receipt.item.title == item.title,
          receipt.item.subtitle == "Added locally",
          receipt.item.detail == "Not started",
          receipt.item.kind == itemKind,
          receipt.item.progressFraction == nil,
          receipt.item.assetName == "captured-\(itemKind.rawValue)",
          item.trackingLifecycleRevision >= receipt.itemTrackingLifecycleRevision,
          let session = sessions[receipt.sessionID.rawValue],
          session.itemID == command.itemID.rawValue,
          session.modeRawValue == TrackingMode.justEnjoying.rawValue,
          hasValidPostStartLifecycle(session),
          session.startDate == command.effectiveAt,
          session.createdAt == receipt.committedAt
        else {
          throw SwiftDataTrackerStoreError.corruptStore
        }
      } catch let error as TrackerCommandError {
        try validateStoredStartFailure(
          error,
          command: command,
          libraryItems: libraryItems,
          sessions: sessions
        )
      }
    case .quickLog:
      guard let commandItemID,
        let commandSourceRawValue,
        let source = TrackerCommandSource(rawValue: commandSourceRawValue)
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      let occurrence = try decodedQuickLogOccurrence()
      let itemID = LibraryItemID(rawValue: commandItemID)
      let command: QuickLogCommand
      switch occurrence {
      case .instant(let instant):
        command = QuickLogCommand(
          id: commandID,
          itemID: itemID,
          legacyOccurredAt: instant,
          source: source
        )
      case .localDate(let date, let timeZone):
        command = QuickLogCommand(
          id: commandID,
          itemID: itemID,
          occurredOn: date,
          selectedIn: timeZone,
          source: source
        )
      }
      do {
        let receipt = try replayQuickLog(command)
        guard let event = logEvents[receipt.logEventID.rawValue],
          event.itemID == command.itemID.rawValue,
          try event.decodedOccurrence() == command.occurrence,
          event.sourceRawValue == command.source.rawValue,
          event.recordedAt == receipt.committedAt,
          event.eventDescription == "Quick Log",
          ContentKind(rawValue: event.kindRawValue) != nil
        else {
          throw SwiftDataTrackerStoreError.corruptStore
        }
      } catch let error as TrackerCommandError {
        switch error {
        case .itemNotFound(let missingItemID):
          guard missingItemID == command.itemID else {
            throw SwiftDataTrackerStoreError.corruptStore
          }
        case .futureQuickLogDate(let selected, let latestAllowed):
          guard case .localDate(let commandDate, _) = command.occurrence,
            selected == commandDate,
            selected > latestAllowed
          else {
            throw SwiftDataTrackerStoreError.corruptStore
          }
        default:
          throw SwiftDataTrackerStoreError.corruptStore
        }
      }
    case .pauseTracking:
      let command = try storedPauseCommand(commandID: commandID)
      do {
        let receipt = try replayPause(command)
        try validateStoredSessionTransitionSuccess(
          command: command.storedTransition,
          receiptSession: receipt.session,
          lifecycleKind: .pause,
          expectedFromStates: [.active],
          expectedToState: .paused,
          libraryItems: libraryItems,
          sessions: sessions,
          operations: operations,
          lifecycleEvents: lifecycleEvents
        )
      } catch let error as TrackerCommandError {
        guard !error.isIdempotencyConflict,
          lifecycleEvents[commandID.rawValue] == nil
        else {
          throw SwiftDataTrackerStoreError.corruptStore
        }
      }
    case .resumeTracking:
      let command = try storedResumeCommand(commandID: commandID)
      do {
        let receipt = try replayResume(command)
        try validateStoredSessionTransitionSuccess(
          command: command.storedTransition,
          receiptSession: receipt.session,
          lifecycleKind: .resume,
          expectedFromStates: [.paused],
          expectedToState: .active,
          libraryItems: libraryItems,
          sessions: sessions,
          operations: operations,
          lifecycleEvents: lifecycleEvents
        )
      } catch let error as TrackerCommandError {
        guard !error.isIdempotencyConflict,
          lifecycleEvents[commandID.rawValue] == nil
        else {
          throw SwiftDataTrackerStoreError.corruptStore
        }
      }
    case .cancelEmptyTracking:
      let command = try storedCancelEmptyCommand(commandID: commandID)
      do {
        let receipt = try replayCancelEmpty(command)
        try validateStoredSessionTransitionSuccess(
          command: command.storedTransition,
          receiptSession: receipt.session,
          lifecycleKind: .cancel,
          expectedFromStates: [.active, .paused],
          expectedToState: .cancelled,
          requiresEmptyJustEnjoyingSession: true,
          libraryItems: libraryItems,
          sessions: sessions,
          operations: operations,
          lifecycleEvents: lifecycleEvents
        )
      } catch let error as TrackerCommandError {
        guard !error.isIdempotencyConflict,
          lifecycleEvents[commandID.rawValue] == nil
        else {
          throw SwiftDataTrackerStoreError.corruptStore
        }
      }
    }
  }

  private func validateEnvelopeHeader() throws {
    guard (1...3).contains(envelopeVersion),
      StoredCommandKind(rawValue: commandKindRawValue) != nil,
      StoredOutcomeKind(rawValue: outcomeKindRawValue) != nil,
      receiptCommittedAt.timeIntervalSinceReferenceDate.isFinite,
      commandEffectiveAt?.timeIntervalSinceReferenceDate.isFinite != false,
      commandOccurredAt?.timeIntervalSinceReferenceDate.isFinite != false,
      receiptSessionStartDate?.timeIntervalSinceReferenceDate.isFinite != false
    else {
      throw SwiftDataTrackerStoreError.corruptStore
    }
  }

  private func validateLegacyEnvelopeShape() throws {
    guard envelopeVersion == 1,
      commandSessionID == nil,
      commandProgressRevision == nil,
      commandProgressDigest == nil,
      commandOccurrenceKindRawValue == nil,
      commandLocalDateYear == nil,
      commandLocalDateMonth == nil,
      commandLocalDateDay == nil,
      commandSelectedTimeZoneIdentifier == nil,
      commandSourceRawValue == nil,
      failureExpectedProgressDigest == nil,
      failureActualProgressDigest == nil,
      failureActualStateRawValue == nil,
      failureRequestedStateRawValue == nil,
      failureLatestAllowedYear == nil,
      failureLatestAllowedMonth == nil,
      failureLatestAllowedDay == nil,
      receiptSessionModeRawValue == nil,
      receiptSessionStateRawValue == nil,
      receiptSessionStartDate == nil,
      receiptSessionLifecycleRevision == nil,
      receiptSessionProgressRevision == nil,
      receiptSessionProgressDigest == nil
    else {
      throw SwiftDataTrackerStoreError.corruptStore
    }
  }

  private func decodeStartSuccess(
    _ command: StartTrackingCommand
  ) throws -> StartTrackingReceipt {
    let (expectedTrackingRevision, revisionOverflowed) =
      command.itemTrackingLifecycleBaseRevision.addingReportingOverflow(1)
    guard
      command.itemTrackingLifecycleBaseRevision >= 0,
      !revisionOverflowed,
      failureKindRawValue == nil,
      failureItemID == nil,
      failureExpectedRevision == nil,
      failureActualRevision == nil,
      failureSessionID == nil,
      let receiptItemID,
      receiptItemID == command.itemID.rawValue,
      let receiptSessionID,
      receiptSessionID == id,
      receiptLogEventID == nil,
      let receiptItemTitle,
      let receiptItemSubtitle,
      let receiptItemDetail,
      let receiptItemKindRawValue,
      let receiptItemKind = ContentKind(rawValue: receiptItemKindRawValue),
      let receiptItemAssetName,
      let receiptItemTrackingRevision,
      receiptItemTrackingRevision == expectedTrackingRevision
    else {
      throw SwiftDataTrackerStoreError.corruptStore
    }
    let item = MediaSummary(
      id: LibraryItemID(rawValue: receiptItemID),
      title: receiptItemTitle,
      subtitle: receiptItemSubtitle,
      detail: receiptItemDetail,
      kind: receiptItemKind,
      progressFraction: receiptItemProgressFraction,
      assetName: receiptItemAssetName,
      trackingLifecycleRevision: receiptItemTrackingRevision
    )
    return StartTrackingReceipt(
      command: command,
      item: item,
      sessionID: TrackingSessionID(rawValue: receiptSessionID),
      committedAt: receiptCommittedAt,
      itemTrackingLifecycleRevision: receiptItemTrackingRevision
    )
  }

  private func decodeStartFailure(
    _ command: StartTrackingCommand
  ) throws -> TrackerCommandError {
    guard
      receiptItemID == nil,
      receiptSessionID == nil,
      receiptLogEventID == nil,
      receiptItemTitle == nil,
      receiptItemSubtitle == nil,
      receiptItemDetail == nil,
      receiptItemKindRawValue == nil,
      receiptItemProgressFraction == nil,
      receiptItemAssetName == nil,
      receiptItemTrackingRevision == nil,
      let failureKindRawValue,
      let failureKind = StoredFailureKind(rawValue: failureKindRawValue)
    else {
      throw SwiftDataTrackerStoreError.corruptStore
    }

    switch failureKind {
    case .itemNotFound:
      guard let failureItemID,
        failureItemID == command.itemID.rawValue,
        failureExpectedRevision == nil,
        failureActualRevision == nil,
        failureSessionID == nil
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      return .itemNotFound(LibraryItemID(rawValue: failureItemID))
    case .staleItemTrackingLifecycleRevision:
      guard let failureItemID,
        failureItemID == command.itemID.rawValue,
        let failureExpectedRevision,
        failureExpectedRevision == command.itemTrackingLifecycleBaseRevision,
        let failureActualRevision,
        failureActualRevision >= 0,
        failureActualRevision != failureExpectedRevision,
        failureSessionID == nil
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      return .staleItemTrackingLifecycleRevision(
        itemID: LibraryItemID(rawValue: failureItemID),
        expected: failureExpectedRevision,
        actual: failureActualRevision
      )
    case .activeSessionExists:
      guard
        failureItemID == nil,
        failureExpectedRevision == nil,
        failureActualRevision == nil,
        let failureSessionID
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      return .activeSessionExists(TrackingSessionID(rawValue: failureSessionID))
    case .sessionNotFound, .staleSessionLifecycleRevision,
      .staleProgressProjectionRevision, .progressProjectionConflict,
      .invalidSessionTransition, .unsupportedTrackingMode, .sessionNotEmpty,
      .futureQuickLogDate:
      throw SwiftDataTrackerStoreError.corruptStore
    }
  }

  private func validateStoredStartFailure(
    _ error: TrackerCommandError,
    command: StartTrackingCommand,
    libraryItems: [UUID: StoredLibraryItem],
    sessions: [UUID: StoredTrackingSession]
  ) throws {
    switch error {
    case .itemNotFound(let itemID):
      guard itemID == command.itemID else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
    case .staleItemTrackingLifecycleRevision(let itemID, let expected, let actual):
      guard itemID == command.itemID,
        expected == command.itemTrackingLifecycleBaseRevision,
        actual != expected,
        let item = libraryItems[itemID.rawValue],
        item.trackingLifecycleRevision >= actual
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
    case .activeSessionExists(let sessionID):
      guard let session = sessions[sessionID.rawValue],
        session.itemID == command.itemID.rawValue,
        hasValidPostStartLifecycle(session)
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
    case .idempotencyConflict, .nonFiniteTimestamp, .sessionNotFound,
      .staleSessionLifecycleRevision,
      .staleProgressProjectionRevision, .progressProjectionConflict,
      .invalidSessionTransition, .unsupportedTrackingMode, .sessionNotEmpty,
      .futureQuickLogDate:
      throw SwiftDataTrackerStoreError.corruptStore
    }
  }

  private func hasValidPostStartLifecycle(_ session: StoredTrackingSession) -> Bool {
    guard session.lifecycleRevision >= 0,
      let state = TrackingSessionState(rawValue: session.stateRawValue)
    else {
      return false
    }
    return session.lifecycleRevision == 0 ? state == .active : state != .planned
  }
}
