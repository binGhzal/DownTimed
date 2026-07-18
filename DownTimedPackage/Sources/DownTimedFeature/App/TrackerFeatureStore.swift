import DownTimedApplication
import DownTimedDomain
import Foundation
import Observation

public struct TrackerFeatureSnapshot: Equatable, Sendable {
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

public enum TrackerFeaturePhase: Equatable, Sendable {
  case idle
  case loading
  case ready
  case failed
}

public struct TrackerCivilNow: Equatable, Sendable {
  public let instant: Date
  public let timeZone: TimeZoneID

  public init(instant: Date, timeZone: TimeZoneID) {
    self.instant = instant
    self.timeZone = timeZone
  }
}

public enum TrackerItemDetailState: Equatable, Sendable {
  case idle
  case loading
  case loaded(MediaSummary)
  case unavailable
  case failed

  public var message: String {
    switch self {
    case .idle, .loading, .loaded:
      ""
    case .unavailable:
      DownTimedLocalization.localized(.trackerItemDetailUnavailable)
    case .failed:
      DownTimedLocalization.localized(.trackerItemDetailFailed)
    }
  }
}

public enum TrackerSessionDetailState: Equatable, Sendable {
  case idle
  case loading
  case loaded(TrackingSessionSummary)
  case unavailable
  case failed

  public var message: String {
    switch self {
    case .idle, .loading, .loaded:
      ""
    case .unavailable:
      DownTimedLocalization.localized(.trackerSessionDetailUnavailable)
    case .failed:
      DownTimedLocalization.localized(.trackerSessionDetailFailed)
    }
  }
}

public enum TrackerLogEventDetailState: Equatable, Sendable {
  case idle
  case loading
  case loaded(LogbookEntry)
  case unavailable
  case failed

  public var message: String {
    switch self {
    case .idle, .loading, .loaded:
      ""
    case .unavailable:
      DownTimedLocalization.localized(.trackerLogDetailUnavailable)
    case .failed:
      DownTimedLocalization.localized(.trackerLogDetailFailed)
    }
  }
}

public enum TrackerFeatureAction: Equatable, Sendable {
  case capture(draft: ManualCaptureDraft)
  case startJustEnjoying(itemID: LibraryItemID)
  case quickLog(itemID: LibraryItemID)
  case pauseTracking(sessionID: TrackingSessionID, itemID: LibraryItemID)
  case resumeTracking(sessionID: TrackingSessionID, itemID: LibraryItemID)
  case cancelEmptyTracking(sessionID: TrackingSessionID, itemID: LibraryItemID)

  var itemID: LibraryItemID? {
    switch self {
    case .capture:
      nil
    case .startJustEnjoying(let itemID), .quickLog(let itemID):
      itemID
    case .pauseTracking(_, let itemID),
      .resumeTracking(_, let itemID),
      .cancelEmptyTracking(_, let itemID):
      itemID
    }
  }

  var sessionID: TrackingSessionID? {
    switch self {
    case .capture, .startJustEnjoying, .quickLog:
      nil
    case .pauseTracking(let sessionID, _),
      .resumeTracking(let sessionID, _),
      .cancelEmptyTracking(let sessionID, _):
      sessionID
    }
  }
}

public enum TrackerSubmissionState: Equatable, Sendable {
  case idle
  case submitting(TrackerFeatureAction)
  case retryAvailable(TrackerFeatureAction)
}

public enum TrackerFeatureIssue: Equatable, Sendable {
  case loadingFailed
  case outcomeUnknown
  case refreshFailed
  case itemUnavailable
  case sessionUnavailable
  case staleData
  case alreadyActive
  case futureQuickLogDate(selected: LocalDate, latestAllowed: LocalDate)
  case actionFailed

  public var message: String {
    message(locale: .current)
  }

  public func message(locale: Locale) -> String {
    switch self {
    case .loadingFailed:
      return DownTimedLocalization.localized(.trackerIssueLoadingFailed, locale: locale)
    case .outcomeUnknown:
      return DownTimedLocalization.localized(.trackerIssueOutcomeUnknown, locale: locale)
    case .refreshFailed:
      return DownTimedLocalization.localized(.trackerIssueRefreshFailed, locale: locale)
    case .itemUnavailable:
      return DownTimedLocalization.localized(.trackerIssueItemUnavailable, locale: locale)
    case .sessionUnavailable:
      return DownTimedLocalization.localized(.trackerIssueSessionUnavailable, locale: locale)
    case .staleData:
      return DownTimedLocalization.localized(.trackerIssueStaleData, locale: locale)
    case .alreadyActive:
      return DownTimedLocalization.localized(.trackerIssueAlreadyActive, locale: locale)
    case .futureQuickLogDate(let selected, let latestAllowed):
      let selectedDate = LocalDatePresentation.string(selected, locale: locale)
      let latestAllowedDate = LocalDatePresentation.string(latestAllowed, locale: locale)
      return DownTimedLocalization.localized(
        .trackerIssueFutureQuickLogDate(selectedDate, latestAllowedDate), locale: locale)
    case .actionFailed:
      return DownTimedLocalization.localized(.trackerIssueActionFailed, locale: locale)
    }
  }
}

private enum LocalDatePresentation {
  static func string(_ value: LocalDate, locale: Locale) -> String {
    guard let timeZone = TimeZone(secondsFromGMT: 0) else {
      preconditionFailure("Foundation could not create the zero-offset time zone")
    }
    var calendar = Calendar(identifier: .gregorian)
    calendar.locale = locale
    calendar.timeZone = timeZone
    let formatter = DateFormatter()
    formatter.locale = locale
    formatter.calendar = calendar
    formatter.timeZone = timeZone
    formatter.setLocalizedDateFormatFromTemplate("yMd")
    guard let pattern = formatter.dateFormat else {
      preconditionFailure("Foundation did not provide a localized numeric date pattern")
    }

    return render(value, pattern: pattern, locale: locale, formatter: formatter)
  }

  private static func render(
    _ value: LocalDate,
    pattern: String,
    locale: Locale,
    formatter: DateFormatter
  ) -> String {
    var result = ""
    var index = pattern.startIndex
    var isInQuotedLiteral = false
    while index < pattern.endIndex {
      let character = pattern[index]
      let nextIndex = pattern.index(after: index)

      if character == "'" {
        if nextIndex < pattern.endIndex, pattern[nextIndex] == "'" {
          result.append("'")
          index = pattern.index(after: nextIndex)
        } else {
          isInQuotedLiteral.toggle()
          index = nextIndex
        }
        continue
      }

      guard !isInQuotedLiteral, character.isASCII, character.isLetter else {
        result.append(character)
        index = nextIndex
        continue
      }

      var fieldEnd = nextIndex
      while fieldEnd < pattern.endIndex, pattern[fieldEnd] == character {
        fieldEnd = pattern.index(after: fieldEnd)
      }
      let width = pattern.distance(from: index, to: fieldEnd)
      switch character {
      case "y":
        result += component(value.year, minimumDigits: width, locale: locale)
      case "M", "L":
        if width <= 2 {
          result += component(value.month, minimumDigits: width, locale: locale)
        } else {
          result += localizedSymbol(
            String(repeating: character, count: width),
            month: value.month,
            formatter: formatter
          )
        }
      case "d":
        result += component(value.day, minimumDigits: width, locale: locale)
      case "G":
        result += localizedSymbol(
          String(repeating: character, count: width),
          month: 1,
          formatter: formatter
        )
      default:
        preconditionFailure("Numeric Gregorian date pattern included an unsupported field")
      }
      index = fieldEnd
    }

    precondition(!isInQuotedLiteral, "Localized numeric date pattern contained an open quote")
    return result
  }

  private static func localizedSymbol(
    _ fieldPattern: String,
    month: Int,
    formatter: DateFormatter
  ) -> String {
    // The bounded date asks Foundation only for locale glyphs; the user's year stays an Int.
    guard
      let templateDate = formatter.calendar.date(
        from: DateComponents(year: 2000, month: month, day: 1)
      )
    else {
      preconditionFailure("Foundation could not create a bounded symbol template date")
    }
    let fullPattern = formatter.dateFormat
    formatter.dateFormat = fieldPattern
    defer { formatter.dateFormat = fullPattern }
    return formatter.string(from: templateDate)
  }

  private static func component(
    _ value: Int,
    minimumDigits: Int,
    locale: Locale
  ) -> String {
    value.formatted(
      IntegerFormatStyle<Int>(locale: locale)
        .grouping(.never)
        .precision(.integerLength(minimumDigits...))
    )
  }
}

@MainActor
@Observable
public final class TrackerFeatureStore {
  public private(set) var phase: TrackerFeaturePhase = .idle
  public private(set) var snapshot: TrackerFeatureSnapshot?
  public private(set) var submission: TrackerSubmissionState = .idle
  public private(set) var issue: TrackerFeatureIssue?
  public private(set) var issueAction: TrackerFeatureAction?
  public private(set) var routeRequest: AppRoute?
  public private(set) var routeDetailGeneration = UUID()

  nonisolated static func nextSessionLifecycleRevision(after revision: Int) -> Int? {
    let (nextRevision, overflowed) = revision.addingReportingOverflow(1)
    return overflowed ? nil : nextRevision
  }

  private enum PendingCommand {
    case capture(action: TrackerFeatureAction, command: CaptureItemCommand)
    case start(action: TrackerFeatureAction, command: StartTrackingCommand)
    case quickLog(action: TrackerFeatureAction, command: QuickLogCommand)
    case pause(
      action: TrackerFeatureAction,
      command: PauseTrackingCommand,
      sourceSession: TrackingSessionSummary
    )
    case resume(
      action: TrackerFeatureAction,
      command: ResumeTrackingCommand,
      sourceSession: TrackingSessionSummary
    )
    case cancel(
      action: TrackerFeatureAction,
      command: CancelEmptyTrackingCommand,
      sourceSession: TrackingSessionSummary
    )

    var action: TrackerFeatureAction {
      switch self {
      case .capture(let action, _), .start(let action, _), .quickLog(let action, _):
        action
      case .pause(let action, _, _),
        .resume(let action, _, _),
        .cancel(let action, _, _):
        action
      }
    }
  }

  private enum StableDetailKey: Hashable, Sendable {
    case item(LibraryItemID)
    case session(TrackingSessionID)
    case logEvent(LogEventID)
  }

  private enum StableDetailValue: Equatable, Sendable {
    case item(LibraryItemDetailSnapshot)
    case session(TrackingSessionSummary)
    case logEvent(LogbookEntry)
  }

  private enum StableDetailLoadState: Equatable, Sendable {
    case idle
    case loading
    case loaded(StableDetailValue)
    case unavailable
    case failed
  }

  private final class StableDetailWaiterCancellation: @unchecked Sendable {
    private let lock = NSLock()
    private var cancelled = false

    var isCancelled: Bool {
      lock.lock()
      defer { lock.unlock() }
      return cancelled
    }

    func cancel() {
      lock.lock()
      cancelled = true
      lock.unlock()
    }
  }

  private struct StableDetailWaiter {
    let continuation: CheckedContinuation<Void, Never>
    let cancellation: StableDetailWaiterCancellation
  }

  private struct StableDetailLoad {
    let token: UUID
    var task: Task<Void, Never>?
    var waiters: [UUID: StableDetailWaiter]
  }

  private let tracker: any TrackerServicing
  private let invalidations: TrackerInvalidationHub
  private let invalidationSourceID = UUID()
  private let makeCommandID: @MainActor () -> CommandID
  private let now: @MainActor () -> Date
  private let civilNow: @MainActor () -> TrackerCivilNow
  private var pendingCommand: PendingCommand?
  private var requiresReloadBeforeMutation = false
  private var pendingInvalidationRevision: UInt64?
  private var invalidationSetupTask: Task<TrackerInvalidationHub.Subscription, Never>?
  private var invalidationTask: Task<Void, Never>?
  private var stableDetailStates: [StableDetailKey: StableDetailLoadState] = [:]
  private var stableDetailLoads: [StableDetailKey: StableDetailLoad] = [:]

  public init(
    tracker: any TrackerServicing,
    invalidations: TrackerInvalidationHub,
    makeCommandID: @escaping @MainActor () -> CommandID = {
      CommandID(rawValue: UUID())
    },
    now: @escaping @MainActor () -> Date = { .now },
    civilNow: @escaping @MainActor () -> TrackerCivilNow = {
      let instant = Date.now
      guard let timeZone = TimeZoneID(rawValue: TimeZone.current.identifier) else {
        preconditionFailure("The system time zone must have a Foundation identifier")
      }
      return TrackerCivilNow(instant: instant, timeZone: timeZone)
    }
  ) {
    self.tracker = tracker
    self.invalidations = invalidations
    self.makeCommandID = makeCommandID
    self.now = now
    self.civilNow = civilNow
  }

  var presentationDate: Date {
    now()
  }

  var manualCaptureDraftForPresentation: ManualCaptureDraft? {
    guard case .retryAvailable(let action) = submission,
      case .capture(let draft) = action
    else {
      return nil
    }
    precondition(
      pendingCommand?.action == action,
      "A retryable capture must retain its exact pending command"
    )
    return draft
  }

  isolated deinit {
    invalidationSetupTask?.cancel()
    invalidationTask?.cancel()
    for load in stableDetailLoads.values {
      load.task?.cancel()
      for waiter in load.waiters.values {
        waiter.continuation.resume()
      }
    }
  }

  public func load() async {
    await startObservingInvalidationsIfNeeded()
    guard phase != .loading else { return }
    guard case .idle = submission else { return }
    await performLoad(invalidateStableDetailsOnSuccess: true)
    await applyPendingInvalidationIfPossible()
  }

  func makeQuickLogEditorContext(
    itemID: LibraryItemID
  ) -> TrackerQuickLogEditorContext? {
    let reading = civilNow()
    if let pendingCommand = pendingQuickLogCommand(itemID: itemID),
      case .localDate(let localDate, selectedIn: let timeZone) = pendingCommand.occurrence
    {
      return TrackerQuickLogEditorContext(
        itemID: itemID,
        civilNow: reading,
        initialLocalDate: localDate,
        selectedTimeZone: timeZone
      )
    }
    return TrackerQuickLogEditorContext(itemID: itemID, civilNow: reading)
  }

  func isQuickLogDateSelectionLocked(itemID: LibraryItemID) -> Bool {
    pendingQuickLogCommand(itemID: itemID) != nil
  }

  private func performLoad(invalidateStableDetailsOnSuccess: Bool) async {
    let previousSnapshot = snapshot
    phase = .loading
    issue = nil
    issueAction = nil

    do {
      let rootSnapshot = try await tracker.rootSnapshot()
      let loadedSnapshot = TrackerFeatureSnapshot(
        library: rootSnapshot.library,
        enjoying: rootSnapshot.enjoying,
        logbook: rootSnapshot.logbook
      )
      try Task.checkCancellation()
      snapshot = loadedSnapshot
      if invalidateStableDetailsOnSuccess {
        invalidateAllStableDetails()
      }
      phase = .ready
      requiresReloadBeforeMutation = false
    } catch is CancellationError {
      snapshot = previousSnapshot
      phase = previousSnapshot == nil ? .idle : .ready
    } catch {
      snapshot = previousSnapshot
      phase = previousSnapshot == nil ? .failed : .ready
      issue = .loadingFailed
    }
  }

  @discardableResult
  public func capture(_ draft: ManualCaptureDraft) async -> LibraryItemID? {
    let action = TrackerFeatureAction.capture(draft: draft)
    guard canSubmit(action) else { return nil }

    let command: CaptureItemCommand
    if case .capture(let pendingAction, let pendingCommand) = pendingCommand,
      pendingAction == action
    {
      command = pendingCommand
    } else {
      command = CaptureItemCommand(
        id: makeCommandID(),
        title: draft.title.rawValue,
        kind: draft.kind
      )
      pendingCommand = .capture(action: action, command: command)
    }

    submission = .submitting(action)
    issue = nil
    issueAction = nil
    do {
      let receipt = try await tracker.capture(command)
      guard captureReceipt(receipt, matches: command) else {
        markOutcomeUnknown(action)
        await invalidations.invalidate(sourceID: invalidationSourceID)
        await applyPendingInvalidationIfPossible()
        return nil
      }
      clearPendingCommand()
      invalidateItemDetail(id: receipt.itemID)
      await invalidations.invalidate(sourceID: invalidationSourceID)
      completeSubmission(action: action, afterRefresh: await refreshLibrary())
      routeRequest = .item(id: receipt.itemID)
      await applyPendingInvalidationIfPossible()
      return receipt.itemID
    } catch is TrackerCommandError {
      clearPendingCommand()
      submission = .idle
      issue = .actionFailed
      issueAction = action
    } catch {
      markOutcomeUnknown(action)
      await invalidations.invalidate(sourceID: invalidationSourceID)
    }
    await applyPendingInvalidationIfPossible()
    return nil
  }

  public func startJustEnjoying(itemID: LibraryItemID) async {
    let action = TrackerFeatureAction.startJustEnjoying(itemID: itemID)
    guard canSubmit(action) else { return }

    let command: StartTrackingCommand
    if case .start(let pendingAction, let pendingCommand) = pendingCommand,
      pendingAction == action
    {
      command = pendingCommand
    } else {
      guard let item = item(id: itemID) else {
        issue = .itemUnavailable
        issueAction = action
        submission = .idle
        return
      }
      command = StartTrackingCommand(
        id: makeCommandID(),
        itemID: itemID,
        itemTrackingLifecycleBaseRevision: item.trackingLifecycleRevision,
        effectiveAt: now()
      )
      pendingCommand = .start(action: action, command: command)
    }

    submission = .submitting(action)
    issue = nil
    issueAction = nil
    do {
      let receipt = try await tracker.startTracking(command)
      guard startReceipt(receipt, matches: command) else {
        invalidateItemDetail(id: itemID)
        markOutcomeUnknown(action)
        await invalidations.invalidate(sourceID: invalidationSourceID)
        await applyPendingInvalidationIfPossible()
        return
      }
      clearPendingCommand()
      invalidateItemDetail(id: itemID)
      await invalidations.invalidate(sourceID: invalidationSourceID)
      completeSubmission(
        action: action,
        afterRefresh: await refreshLibraryAndEnjoying()
      )
    } catch let commandError as TrackerCommandError {
      await handleStartCommandError(commandError, action: action, itemID: itemID)
    } catch {
      invalidateItemDetail(id: itemID)
      markOutcomeUnknown(action)
      await invalidations.invalidate(sourceID: invalidationSourceID)
    }
    await applyPendingInvalidationIfPossible()
  }

  @discardableResult
  public func quickLog(itemID: LibraryItemID) async -> Bool {
    await submitQuickLog(itemID: itemID) {
      let reading = civilNow()
      guard let localDate = LocalDate(instant: reading.instant, in: reading.timeZone) else {
        return nil
      }
      return QuickLogCommand(
        id: makeCommandID(),
        itemID: itemID,
        occurredOn: localDate,
        selectedIn: reading.timeZone,
        source: .app
      )
    }
  }

  @discardableResult
  public func quickLog(
    itemID: LibraryItemID,
    occurredOn localDate: LocalDate,
    selectedIn timeZone: TimeZoneID
  ) async -> Bool {
    await submitQuickLog(itemID: itemID) {
      QuickLogCommand(
        id: makeCommandID(),
        itemID: itemID,
        occurredOn: localDate,
        selectedIn: timeZone,
        source: .app
      )
    }
  }

  private func submitQuickLog(
    itemID: LibraryItemID,
    makeCommand: () -> QuickLogCommand?
  ) async -> Bool {
    let action = TrackerFeatureAction.quickLog(itemID: itemID)
    guard canSubmit(action) else { return false }

    let command: QuickLogCommand
    if case .quickLog(let pendingAction, let pendingCommand) = pendingCommand,
      pendingAction == action
    {
      command = pendingCommand
    } else {
      guard item(id: itemID) != nil else {
        issue = .itemUnavailable
        issueAction = action
        submission = .idle
        return false
      }
      guard let proposedCommand = makeCommand() else {
        issue = .actionFailed
        issueAction = action
        submission = .idle
        return false
      }
      command = proposedCommand
      pendingCommand = .quickLog(action: action, command: command)
    }

    submission = .submitting(action)
    issue = nil
    issueAction = nil
    var isConfirmedSaved = false
    do {
      let receipt = try await tracker.quickLog(command)
      guard quickLogReceipt(receipt, matches: command) else {
        markOutcomeUnknown(action)
        await invalidations.invalidate(sourceID: invalidationSourceID)
        await applyPendingInvalidationIfPossible()
        return false
      }
      isConfirmedSaved = true
      clearPendingCommand()
      await invalidations.invalidate(sourceID: invalidationSourceID)
      completeSubmission(action: action, afterRefresh: await refreshLogbook())
    } catch let commandError as TrackerCommandError {
      clearPendingCommand()
      submission = .idle
      switch commandError {
      case .itemNotFound:
        markItemDetailUnavailable(id: itemID)
        issue = .itemUnavailable
      case .futureQuickLogDate(let selected, let latestAllowed):
        issue = .futureQuickLogDate(selected: selected, latestAllowed: latestAllowed)
      case .idempotencyConflict,
        .nonFiniteTimestamp,
        .staleItemTrackingLifecycleRevision,
        .activeSessionExists,
        .sessionNotFound,
        .staleSessionLifecycleRevision,
        .staleProgressProjectionRevision,
        .progressProjectionConflict,
        .invalidSessionTransition,
        .unsupportedTrackingMode,
        .sessionNotEmpty:
        issue = .actionFailed
      }
      issueAction = action
    } catch {
      markOutcomeUnknown(action)
      await invalidations.invalidate(sourceID: invalidationSourceID)
    }
    await applyPendingInvalidationIfPossible()
    return isConfirmedSaved
  }

  public func pauseTracking(
    sessionID: TrackingSessionID,
    itemID: LibraryItemID
  ) async {
    let action = TrackerFeatureAction.pauseTracking(
      sessionID: sessionID,
      itemID: itemID
    )
    guard canSubmit(action) else { return }

    let command: PauseTrackingCommand
    let sourceSession: TrackingSessionSummary
    if case .pause(let pendingAction, let pendingCommand, let pendingSourceSession) =
      pendingCommand,
      pendingAction == action
    {
      command = pendingCommand
      sourceSession = pendingSourceSession
    } else {
      guard
        let session = prepareSessionForLifecycleCommand(
          sessionID: sessionID,
          itemID: itemID,
          expectedState: .active,
          action: action
        )
      else {
        return
      }
      sourceSession = session
      command = PauseTrackingCommand(
        id: makeCommandID(),
        sessionID: sessionID,
        sessionLifecycleBaseRevision: session.lifecycleRevision,
        progressBasis: session.progressBasis,
        occurredAt: now(),
        source: .app
      )
      pendingCommand = .pause(
        action: action,
        command: command,
        sourceSession: sourceSession
      )
    }

    submission = .submitting(action)
    issue = nil
    issueAction = nil
    do {
      let receipt = try await tracker.pauseTracking(command)
      guard
        pauseReceipt(
          receipt,
          matches: command,
          sourceSession: sourceSession,
          itemID: itemID,
          sourceState: .active,
          resultingState: .paused
        )
      else {
        invalidateSessionMutationDetails(sessionID: sessionID, itemID: itemID)
        markOutcomeUnknown(action)
        await invalidations.invalidate(sourceID: invalidationSourceID)
        await applyPendingInvalidationIfPossible()
        return
      }
      let canApplyReceiptToStableDetails = pendingInvalidationRevision == nil
      clearPendingCommand()
      if canApplyReceiptToStableDetails {
        applyReceiptSessionIfNotRegressing(receipt.session, itemID: itemID)
      }
      await invalidations.invalidate(sourceID: invalidationSourceID)
      completeSubmission(
        action: action,
        afterRefresh: await refreshEnjoyingAndReconcileSession(
          sessionID: sessionID,
          itemID: itemID
        )
      )
    } catch let commandError as TrackerCommandError {
      await handleSessionCommandError(
        commandError,
        action: action,
        sessionID: sessionID,
        itemID: itemID
      )
    } catch {
      invalidateSessionMutationDetails(sessionID: sessionID, itemID: itemID)
      markOutcomeUnknown(action)
      await invalidations.invalidate(sourceID: invalidationSourceID)
    }
    await applyPendingInvalidationIfPossible()
  }

  public func resumeTracking(
    sessionID: TrackingSessionID,
    itemID: LibraryItemID
  ) async {
    let action = TrackerFeatureAction.resumeTracking(
      sessionID: sessionID,
      itemID: itemID
    )
    guard canSubmit(action) else { return }

    let command: ResumeTrackingCommand
    let sourceSession: TrackingSessionSummary
    if case .resume(let pendingAction, let pendingCommand, let pendingSourceSession) =
      pendingCommand,
      pendingAction == action
    {
      command = pendingCommand
      sourceSession = pendingSourceSession
    } else {
      guard
        let session = prepareSessionForLifecycleCommand(
          sessionID: sessionID,
          itemID: itemID,
          expectedState: .paused,
          action: action
        )
      else {
        return
      }
      sourceSession = session
      command = ResumeTrackingCommand(
        id: makeCommandID(),
        sessionID: sessionID,
        sessionLifecycleBaseRevision: session.lifecycleRevision,
        progressBasis: session.progressBasis,
        occurredAt: now(),
        source: .app
      )
      pendingCommand = .resume(
        action: action,
        command: command,
        sourceSession: sourceSession
      )
    }

    submission = .submitting(action)
    issue = nil
    issueAction = nil
    do {
      let receipt = try await tracker.resumeTracking(command)
      guard
        resumeReceipt(
          receipt,
          matches: command,
          sourceSession: sourceSession,
          itemID: itemID,
          sourceState: .paused,
          resultingState: .active
        )
      else {
        invalidateSessionMutationDetails(sessionID: sessionID, itemID: itemID)
        markOutcomeUnknown(action)
        await invalidations.invalidate(sourceID: invalidationSourceID)
        await applyPendingInvalidationIfPossible()
        return
      }
      let canApplyReceiptToStableDetails = pendingInvalidationRevision == nil
      clearPendingCommand()
      if canApplyReceiptToStableDetails {
        applyReceiptSessionIfNotRegressing(receipt.session, itemID: itemID)
      }
      await invalidations.invalidate(sourceID: invalidationSourceID)
      completeSubmission(
        action: action,
        afterRefresh: await refreshEnjoyingAndReconcileSession(
          sessionID: sessionID,
          itemID: itemID
        )
      )
    } catch let commandError as TrackerCommandError {
      await handleSessionCommandError(
        commandError,
        action: action,
        sessionID: sessionID,
        itemID: itemID
      )
    } catch {
      invalidateSessionMutationDetails(sessionID: sessionID, itemID: itemID)
      markOutcomeUnknown(action)
      await invalidations.invalidate(sourceID: invalidationSourceID)
    }
    await applyPendingInvalidationIfPossible()
  }

  public func cancelEmptyTracking(
    sessionID: TrackingSessionID,
    itemID: LibraryItemID
  ) async {
    let action = TrackerFeatureAction.cancelEmptyTracking(
      sessionID: sessionID,
      itemID: itemID
    )
    guard canSubmit(action) else { return }

    let command: CancelEmptyTrackingCommand
    let sourceSession: TrackingSessionSummary
    if case .cancel(let pendingAction, let pendingCommand, let pendingSourceSession) =
      pendingCommand,
      pendingAction == action
    {
      command = pendingCommand
      sourceSession = pendingSourceSession
    } else {
      guard
        let session = prepareSessionForCancellation(
          sessionID: sessionID,
          itemID: itemID,
          action: action
        )
      else {
        return
      }
      sourceSession = session
      command = CancelEmptyTrackingCommand(
        id: makeCommandID(),
        sessionID: sessionID,
        sessionLifecycleBaseRevision: session.lifecycleRevision,
        progressBasis: session.progressBasis,
        occurredAt: now(),
        source: .app
      )
      pendingCommand = .cancel(
        action: action,
        command: command,
        sourceSession: sourceSession
      )
    }

    submission = .submitting(action)
    issue = nil
    issueAction = nil
    do {
      let receipt = try await tracker.cancelEmptyTracking(command)
      guard
        cancelReceipt(
          receipt,
          matches: command,
          sourceSession: sourceSession,
          itemID: itemID
        )
      else {
        invalidateSessionMutationDetails(sessionID: sessionID, itemID: itemID)
        markOutcomeUnknown(action)
        await invalidations.invalidate(sourceID: invalidationSourceID)
        await applyPendingInvalidationIfPossible()
        return
      }
      let canApplyReceiptToStableDetails = pendingInvalidationRevision == nil
      clearPendingCommand()
      if canApplyReceiptToStableDetails {
        applyReceiptSessionIfNotRegressing(receipt.session, itemID: itemID)
      }
      await invalidations.invalidate(sourceID: invalidationSourceID)
      completeSubmission(
        action: action,
        afterRefresh: await refreshEnjoyingAndReconcileSession(
          sessionID: sessionID,
          itemID: itemID
        )
      )
    } catch let commandError as TrackerCommandError {
      await handleSessionCommandError(
        commandError,
        action: action,
        sessionID: sessionID,
        itemID: itemID
      )
    } catch {
      invalidateSessionMutationDetails(sessionID: sessionID, itemID: itemID)
      markOutcomeUnknown(action)
      await invalidations.invalidate(sourceID: invalidationSourceID)
    }
    await applyPendingInvalidationIfPossible()
  }

  public func item(id: LibraryItemID) -> MediaSummary? {
    switch stableDetailStates[.item(id)] {
    case .loaded(.item(let detail)):
      return detail.item
    case .loaded:
      return nil
    case .unavailable:
      return nil
    case .idle, .loading, .failed, nil:
      break
    }
    if let sessionItem = stableDetailStates.values.lazy.compactMap({ state -> MediaSummary? in
      guard case .loaded(.session(let session)) = state,
        session.itemID == id
      else {
        return nil
      }
      return session.media
    }).first {
      return sessionItem
    }
    guard let snapshot else { return nil }
    if snapshot.library.upNext?.itemID == id {
      return snapshot.library.upNext
    }
    if let item = snapshot.library.recentlyActive.first(where: { $0.itemID == id }) {
      return item
    }
    return allSessions(in: snapshot.enjoying).first(where: { $0.itemID == id })?.media
  }

  public func itemDetailState(id: LibraryItemID) -> TrackerItemDetailState {
    switch stableDetailStates[.item(id)] ?? .idle {
    case .idle:
      .idle
    case .loading:
      .loading
    case .loaded(.item(let detail)):
      .loaded(detail.item)
    case .loaded:
      .failed
    case .unavailable:
      .unavailable
    case .failed:
      .failed
    }
  }

  public func requestItemDetailReload(id: LibraryItemID) {
    invalidateStableDetail(key: .item(id))
  }

  public func loadItemDetail(id: LibraryItemID, force: Bool = false) async {
    await loadStableDetail(key: .item(id), force: force)
  }

  public func currentSession(itemID: LibraryItemID) -> TrackingSessionSummary? {
    switch stableDetailStates[.item(itemID)] {
    case .loaded(.item(let detail)):
      return detail.currentSession
    case .loaded, .unavailable:
      return nil
    case .idle, .loading, .failed, nil:
      guard let enjoying = snapshot?.enjoying else { return nil }
      return allSessions(in: enjoying).first {
        $0.itemID == itemID && ($0.state == .active || $0.state == .paused)
      }
    }
  }

  public func sessionDetailState(id: TrackingSessionID) -> TrackerSessionDetailState {
    switch stableDetailStates[.session(id)] ?? .idle {
    case .idle:
      .idle
    case .loading:
      .loading
    case .loaded(.session(let session)):
      .loaded(session)
    case .loaded:
      .failed
    case .unavailable:
      .unavailable
    case .failed:
      .failed
    }
  }

  public func requestSessionDetailReload(id: TrackingSessionID) {
    invalidateStableDetail(key: .session(id))
  }

  public func loadSessionDetail(id: TrackingSessionID, force: Bool = false) async {
    await loadStableDetail(key: .session(id), force: force)
  }

  public func session(id: TrackingSessionID) -> TrackingSessionSummary? {
    switch stableDetailStates[.session(id)] {
    case .loaded(.session(let session)):
      return session
    case .loaded, .unavailable:
      return nil
    case .idle, .loading, .failed, nil:
      break
    }
    guard let enjoying = snapshot?.enjoying else { return nil }
    return allSessions(in: enjoying).first { $0.sessionID == id }
  }

  public func logEventDetailState(id: LogEventID) -> TrackerLogEventDetailState {
    switch stableDetailStates[.logEvent(id)] ?? .idle {
    case .idle:
      .idle
    case .loading:
      .loading
    case .loaded(.logEvent(let entry)):
      .loaded(entry)
    case .loaded:
      .failed
    case .unavailable:
      .unavailable
    case .failed:
      .failed
    }
  }

  public func requestLogEventDetailReload(id: LogEventID) {
    invalidateStableDetail(key: .logEvent(id))
  }

  public func loadLogEventDetail(id: LogEventID, force: Bool = false) async {
    await loadStableDetail(key: .logEvent(id), force: force)
  }

  public func logEvent(id: LogEventID) -> LogbookEntry? {
    switch stableDetailStates[.logEvent(id)] {
    case .loaded(.logEvent(let entry)):
      return entry
    case .loaded, .unavailable:
      return nil
    case .idle, .loading, .failed, nil:
      return snapshot?.logbook.sections.lazy.flatMap(\.entries).first { $0.id == id }
    }
  }

  public func clearRouteRequest() {
    routeRequest = nil
  }

  private func prepareSessionForLifecycleCommand(
    sessionID: TrackingSessionID,
    itemID: LibraryItemID,
    expectedState: TrackingSessionState,
    action: TrackerFeatureAction
  ) -> TrackingSessionSummary? {
    guard let session = session(id: sessionID) else {
      markSessionDetailUnavailable(id: sessionID)
      invalidateItemDetail(id: itemID)
      submission = .idle
      issue = .sessionUnavailable
      issueAction = action
      return nil
    }
    guard session.itemID == itemID else {
      submission = .idle
      issue = .actionFailed
      issueAction = action
      return nil
    }
    guard session.state == expectedState else {
      invalidateSessionMutationDetails(sessionID: sessionID, itemID: itemID)
      submission = .idle
      issue = .staleData
      issueAction = action
      return nil
    }
    return session
  }

  private func prepareSessionForCancellation(
    sessionID: TrackingSessionID,
    itemID: LibraryItemID,
    action: TrackerFeatureAction
  ) -> TrackingSessionSummary? {
    guard let session = session(id: sessionID) else {
      markSessionDetailUnavailable(id: sessionID)
      invalidateItemDetail(id: itemID)
      submission = .idle
      issue = .sessionUnavailable
      issueAction = action
      return nil
    }
    guard session.itemID == itemID else {
      submission = .idle
      issue = .actionFailed
      issueAction = action
      return nil
    }
    guard session.state == .active || session.state == .paused,
      session.mode == .justEnjoying,
      session.progressBasis == .emptyV1
    else {
      invalidateSessionMutationDetails(sessionID: sessionID, itemID: itemID)
      submission = .idle
      issue = .staleData
      issueAction = action
      return nil
    }
    return session
  }

  private func pauseReceipt(
    _ receipt: PauseTrackingReceipt,
    matches command: PauseTrackingCommand,
    sourceSession: TrackingSessionSummary,
    itemID: LibraryItemID,
    sourceState: TrackingSessionState,
    resultingState: TrackingSessionState
  ) -> Bool {
    receipt.command == command
      && receipt.committedAt.timeIntervalSinceReferenceDate.isFinite
      && transitionedSession(
        receipt.session,
        sourceSession: sourceSession,
        commandSessionID: command.sessionID,
        itemID: itemID,
        baseRevision: command.sessionLifecycleBaseRevision,
        progressBasis: command.progressBasis,
        sourceState: sourceState,
        resultingState: resultingState
      )
  }

  private func startReceipt(
    _ receipt: StartTrackingReceipt,
    matches command: StartTrackingCommand
  ) -> Bool {
    guard
      let resultingRevision = Self.nextSessionLifecycleRevision(
        after: command.itemTrackingLifecycleBaseRevision
      )
    else {
      return false
    }
    return receipt.command == command
      && receipt.item.itemID == command.itemID
      && receipt.sessionID.rawValue == command.id.rawValue
      && receipt.itemTrackingLifecycleRevision == resultingRevision
      && receipt.item.trackingLifecycleRevision == resultingRevision
      && receipt.committedAt.timeIntervalSinceReferenceDate.isFinite
  }

  private func captureReceipt(
    _ receipt: CommandReceipt,
    matches command: CaptureItemCommand
  ) -> Bool {
    receipt.commandID == command.id
      && receipt.itemID.rawValue == command.id.rawValue
      && receipt.committedAt.timeIntervalSinceReferenceDate.isFinite
  }

  private func resumeReceipt(
    _ receipt: ResumeTrackingReceipt,
    matches command: ResumeTrackingCommand,
    sourceSession: TrackingSessionSummary,
    itemID: LibraryItemID,
    sourceState: TrackingSessionState,
    resultingState: TrackingSessionState
  ) -> Bool {
    receipt.command == command
      && receipt.committedAt.timeIntervalSinceReferenceDate.isFinite
      && transitionedSession(
        receipt.session,
        sourceSession: sourceSession,
        commandSessionID: command.sessionID,
        itemID: itemID,
        baseRevision: command.sessionLifecycleBaseRevision,
        progressBasis: command.progressBasis,
        sourceState: sourceState,
        resultingState: resultingState
      )
  }

  private func cancelReceipt(
    _ receipt: CancelEmptyTrackingReceipt,
    matches command: CancelEmptyTrackingCommand,
    sourceSession: TrackingSessionSummary,
    itemID: LibraryItemID
  ) -> Bool {
    guard sourceSession.state == .active || sourceSession.state == .paused,
      sourceSession.mode == .justEnjoying,
      sourceSession.progressBasis == .emptyV1
    else {
      return false
    }
    return receipt.command == command
      && receipt.committedAt.timeIntervalSinceReferenceDate.isFinite
      && transitionedSession(
        receipt.session,
        sourceSession: sourceSession,
        commandSessionID: command.sessionID,
        itemID: itemID,
        baseRevision: command.sessionLifecycleBaseRevision,
        progressBasis: command.progressBasis,
        sourceState: sourceSession.state,
        resultingState: .cancelled
      )
  }

  private func quickLogReceipt(
    _ receipt: QuickLogReceipt,
    matches command: QuickLogCommand
  ) -> Bool {
    receipt.command == command
      && receipt.itemID == command.itemID
      && receipt.logEventID.rawValue == command.id.rawValue
      && receipt.committedAt.timeIntervalSinceReferenceDate.isFinite
  }

  private func pendingQuickLogCommand(
    itemID: LibraryItemID
  ) -> QuickLogCommand? {
    let action = TrackerFeatureAction.quickLog(itemID: itemID)
    guard case .quickLog(let pendingAction, let command) = pendingCommand,
      pendingAction == action
    else {
      return nil
    }
    return command
  }

  private func transitionedSession(
    _ session: TrackingSessionSummary,
    sourceSession: TrackingSessionSummary,
    commandSessionID: TrackingSessionID,
    itemID: LibraryItemID,
    baseRevision: Int,
    progressBasis: ProgressProjectionBasis,
    sourceState: TrackingSessionState,
    resultingState: TrackingSessionState
  ) -> Bool {
    guard sourceSession.sessionID == commandSessionID,
      sourceSession.itemID == itemID,
      sourceSession.state == sourceState,
      sourceSession.lifecycleRevision == baseRevision,
      sourceSession.progressBasis == progressBasis,
      let resultingRevision = Self.nextSessionLifecycleRevision(after: baseRevision)
    else {
      return false
    }
    return session
      == sourceSession.transitioning(
        to: resultingState,
        lifecycleRevision: resultingRevision
      )
  }

  private func applyReceiptSessionIfNotRegressing(
    _ receiptSession: TrackingSessionSummary,
    itemID: LibraryItemID
  ) {
    let sessionKey = StableDetailKey.session(receiptSession.sessionID)
    if case .loaded(.session(let cachedSession)) = stableDetailStates[sessionKey],
      !canReplaceCachedSession(cachedSession, with: receiptSession)
    {
      return
    }

    let itemKey = StableDetailKey.item(itemID)
    if case .loaded(.item(let detail)) = stableDetailStates[itemKey],
      let cachedSession = detail.currentSession,
      !canReplaceCachedSession(cachedSession, with: receiptSession)
    {
      return
    }

    applyAuthoritativeSession(receiptSession, itemID: itemID)
  }

  private func canReplaceCachedSession(
    _ cachedSession: TrackingSessionSummary,
    with receiptSession: TrackingSessionSummary
  ) -> Bool {
    guard cachedSession.sessionID == receiptSession.sessionID,
      cachedSession.itemID == receiptSession.itemID,
      cachedSession.media == receiptSession.media,
      cachedSession.mode == receiptSession.mode,
      cachedSession.startDate == receiptSession.startDate,
      cachedSession.progressBasis == receiptSession.progressBasis
    else {
      return false
    }
    return cachedSession.lifecycleRevision < receiptSession.lifecycleRevision
      || cachedSession == receiptSession
  }

  private func applyAuthoritativeSession(
    _ session: TrackingSessionSummary,
    itemID: LibraryItemID
  ) {
    applyAuthoritativeSessionDetail(session)

    patchItemDetailCurrentSession(
      session.state == .active || session.state == .paused ? session : nil,
      itemID: itemID
    )
  }

  private func applyAuthoritativeSessionDetail(
    _ session: TrackingSessionSummary
  ) {
    let sessionKey = StableDetailKey.session(session.sessionID)
    discardStableDetailLoad(key: sessionKey)
    stableDetailStates[sessionKey] = .loaded(.session(session))
  }

  private func patchItemDetailCurrentSession(
    _ session: TrackingSessionSummary?,
    itemID: LibraryItemID
  ) {
    let itemKey = StableDetailKey.item(itemID)
    switch stableDetailStates[itemKey] {
    case .loaded(.item(let detail)):
      discardStableDetailLoad(key: itemKey)
      stableDetailStates[itemKey] = .loaded(
        .item(
          LibraryItemDetailSnapshot(
            item: detail.item,
            currentSession: session
          )))
    case .loading:
      discardStableDetailLoad(key: itemKey)
      stableDetailStates[itemKey] = .idle
    case .idle, .loaded, .unavailable, .failed, nil:
      break
    }
  }

  private func canSubmit(_ action: TrackerFeatureAction) -> Bool {
    if phase == .loading {
      return false
    }
    if case .submitting = submission {
      return false
    }
    if requiresReloadBeforeMutation && pendingCommand == nil {
      issue = .refreshFailed
      return false
    }
    if let pendingCommand, pendingCommand.action != action {
      submission = .retryAvailable(pendingCommand.action)
      issue = .outcomeUnknown
      issueAction = pendingCommand.action
      return false
    }
    return true
  }

  func isActionAvailable(_ action: TrackerFeatureAction) -> Bool {
    guard phase != .loading else { return false }
    switch submission {
    case .idle:
      return !requiresReloadBeforeMutation
    case .submitting:
      return false
    case .retryAvailable(let pendingAction):
      return pendingAction == action
    }
  }

  private func clearPendingCommand() {
    pendingCommand = nil
  }

  private func completeSubmission(
    action: TrackerFeatureAction,
    afterRefresh refreshSucceeded: Bool
  ) {
    submission = .idle
    requiresReloadBeforeMutation = requiresReloadBeforeMutation || !refreshSucceeded
    if !refreshSucceeded {
      issue = .refreshFailed
      issueAction = action
    }
  }

  private func markOutcomeUnknown(_ action: TrackerFeatureAction) {
    submission = .retryAvailable(action)
    issue = .outcomeUnknown
    issueAction = action
  }

  private func handleStartCommandError(
    _ error: TrackerCommandError,
    action: TrackerFeatureAction,
    itemID: LibraryItemID
  ) async {
    clearPendingCommand()
    switch error {
    case .staleItemTrackingLifecycleRevision:
      let refreshSucceeded = await refreshLibraryAndEnjoying()
      invalidateItemDetail(id: itemID)
      submission = .idle
      requiresReloadBeforeMutation = requiresReloadBeforeMutation || !refreshSucceeded
      issue = refreshSucceeded ? .staleData : .refreshFailed
      issueAction = action
    case .activeSessionExists(let sessionID):
      invalidateItemDetail(id: itemID)
      let refreshSucceeded = await refreshEnjoying()
      submission = .idle
      requiresReloadBeforeMutation = requiresReloadBeforeMutation || !refreshSucceeded
      routeRequest = .trackingSession(id: sessionID)
      issue = refreshSucceeded ? .alreadyActive : .refreshFailed
      issueAction = action
    case .itemNotFound:
      markItemDetailUnavailable(id: itemID)
      submission = .idle
      issue = .itemUnavailable
      issueAction = action
    case .idempotencyConflict, .nonFiniteTimestamp:
      submission = .idle
      issue = .actionFailed
      issueAction = action
    case .futureQuickLogDate,
      .sessionNotFound,
      .staleSessionLifecycleRevision,
      .staleProgressProjectionRevision,
      .progressProjectionConflict,
      .invalidSessionTransition,
      .unsupportedTrackingMode,
      .sessionNotEmpty:
      submission = .idle
      issue = .actionFailed
      issueAction = action
    }
  }

  private func handleSessionCommandError(
    _ error: TrackerCommandError,
    action: TrackerFeatureAction,
    sessionID: TrackingSessionID,
    itemID: LibraryItemID
  ) async {
    clearPendingCommand()
    switch error {
    case .sessionNotFound(let affectedSessionID):
      guard affectedSessionID == sessionID else {
        failSessionCommand(action: action, sessionID: sessionID, itemID: itemID)
        return
      }
      markSessionDetailUnavailable(id: sessionID)
      invalidateItemDetail(id: itemID)
      let refreshSucceeded = await refreshEnjoying()
      submission = .idle
      requiresReloadBeforeMutation = requiresReloadBeforeMutation || !refreshSucceeded
      issue = refreshSucceeded ? .sessionUnavailable : .refreshFailed
      issueAction = action

    case .staleSessionLifecycleRevision(let affectedSessionID, _, _),
      .staleProgressProjectionRevision(let affectedSessionID, _, _),
      .progressProjectionConflict(let affectedSessionID, _, _),
      .invalidSessionTransition(let affectedSessionID, _, _),
      .unsupportedTrackingMode(let affectedSessionID, _),
      .sessionNotEmpty(let affectedSessionID):
      guard affectedSessionID == sessionID else {
        failSessionCommand(action: action, sessionID: sessionID, itemID: itemID)
        return
      }
      invalidateSessionMutationDetails(sessionID: sessionID, itemID: itemID)
      let refreshSucceeded = await refreshEnjoying()
      submission = .idle
      requiresReloadBeforeMutation = requiresReloadBeforeMutation || !refreshSucceeded
      issue = refreshSucceeded ? .staleData : .refreshFailed
      issueAction = action

    case .idempotencyConflict,
      .nonFiniteTimestamp,
      .futureQuickLogDate,
      .itemNotFound,
      .staleItemTrackingLifecycleRevision,
      .activeSessionExists:
      failSessionCommand(action: action, sessionID: sessionID, itemID: itemID)
    }
  }

  private func failSessionCommand(
    action: TrackerFeatureAction,
    sessionID: TrackingSessionID,
    itemID: LibraryItemID
  ) {
    invalidateSessionMutationDetails(sessionID: sessionID, itemID: itemID)
    submission = .idle
    issue = .actionFailed
    issueAction = action
  }

  private func refreshLibraryAndEnjoying() async -> Bool {
    guard snapshot != nil else { return false }
    do {
      let rootSnapshot = try await tracker.rootSnapshot()
      try Task.checkCancellation()
      self.snapshot = TrackerFeatureSnapshot(
        library: rootSnapshot.library,
        enjoying: rootSnapshot.enjoying,
        logbook: rootSnapshot.logbook
      )
      return true
    } catch {
      return false
    }
  }

  private func refreshLibrary() async -> Bool {
    guard let snapshot else { return false }
    do {
      self.snapshot = try await TrackerFeatureSnapshot(
        library: tracker.libraryHome(),
        enjoying: snapshot.enjoying,
        logbook: snapshot.logbook
      )
      return true
    } catch {
      return false
    }
  }

  private func refreshEnjoying() async -> Bool {
    guard let snapshot else { return false }
    do {
      self.snapshot = try await TrackerFeatureSnapshot(
        library: snapshot.library,
        enjoying: tracker.enjoying(),
        logbook: snapshot.logbook
      )
      return true
    } catch {
      return false
    }
  }

  private func refreshEnjoyingAndReconcileSession(
    sessionID: TrackingSessionID,
    itemID: LibraryItemID
  ) async -> Bool {
    guard await refreshEnjoying() else {
      invalidateSessionMutationDetails(sessionID: sessionID, itemID: itemID)
      return false
    }

    // A foreign invalidation owns the next full reload. Its handler already
    // discarded stable details, so an older command receipt must not restore them.
    guard pendingInvalidationRevision == nil else { return true }

    let projectedSessions = snapshot.map { allSessions(in: $0.enjoying) } ?? []
    if let projectedSession = projectedSessions.first(where: { $0.sessionID == sessionID }) {
      guard projectedSession.itemID == itemID else {
        invalidateSessionMutationDetails(sessionID: sessionID, itemID: itemID)
        return false
      }
      applyAuthoritativeSession(projectedSession, itemID: itemID)
      return true
    }

    do {
      let authoritativeSession = try await tracker.trackingSessionDetail(id: sessionID)

      // The direct query can suspend. Do not repopulate details if a foreign
      // invalidation arrived while it was in flight.
      guard pendingInvalidationRevision == nil else {
        invalidateSessionMutationDetails(sessionID: sessionID, itemID: itemID)
        return true
      }

      guard let authoritativeSession else {
        markSessionDetailUnavailable(id: sessionID)
        let projectedCurrentSessions = projectedSessions.filter {
          $0.itemID == itemID && ($0.state == .active || $0.state == .paused)
        }
        guard projectedCurrentSessions.count <= 1 else {
          invalidateItemDetail(id: itemID)
          return false
        }
        if let projectedCurrentSession = projectedCurrentSessions.first {
          patchItemDetailCurrentSession(projectedCurrentSession, itemID: itemID)
        } else {
          invalidateItemDetail(id: itemID)
        }
        return true
      }
      guard authoritativeSession.sessionID == sessionID,
        authoritativeSession.itemID == itemID
      else {
        invalidateSessionMutationDetails(sessionID: sessionID, itemID: itemID)
        return false
      }
      if authoritativeSession.state == .active || authoritativeSession.state == .paused {
        applyAuthoritativeSession(authoritativeSession, itemID: itemID)
        return true
      }

      applyAuthoritativeSessionDetail(authoritativeSession)
      let projectedCurrentSessions = projectedSessions.filter {
        $0.itemID == itemID && ($0.state == .active || $0.state == .paused)
      }
      guard projectedCurrentSessions.count <= 1 else {
        invalidateItemDetail(id: itemID)
        return false
      }
      if let projectedCurrentSession = projectedCurrentSessions.first {
        patchItemDetailCurrentSession(projectedCurrentSession, itemID: itemID)
        return true
      }

      do {
        let itemDetail = try await tracker.libraryItemDetail(id: itemID)
        guard pendingInvalidationRevision == nil else {
          invalidateItemDetail(id: itemID)
          return true
        }
        guard let itemDetail,
          stableDetailValue(.item(itemDetail), matches: .item(itemID))
        else {
          invalidateItemDetail(id: itemID)
          return false
        }
        let itemKey = StableDetailKey.item(itemID)
        discardStableDetailLoad(key: itemKey)
        stableDetailStates[itemKey] = .loaded(.item(itemDetail))
      } catch {
        invalidateItemDetail(id: itemID)
        return false
      }
      return true
    } catch {
      invalidateSessionMutationDetails(sessionID: sessionID, itemID: itemID)
      return false
    }
  }

  private func refreshLogbook() async -> Bool {
    guard let snapshot else { return false }
    do {
      self.snapshot = try await TrackerFeatureSnapshot(
        library: snapshot.library,
        enjoying: snapshot.enjoying,
        logbook: tracker.logbook()
      )
      return true
    } catch {
      return false
    }
  }

  private func startObservingInvalidationsIfNeeded() async {
    guard invalidationTask == nil else { return }
    let setupTask: Task<TrackerInvalidationHub.Subscription, Never>
    if let invalidationSetupTask {
      setupTask = invalidationSetupTask
    } else {
      let invalidations = invalidations
      let invalidationSourceID = invalidationSourceID
      let newTask = Task {
        await invalidations.subscribe(excluding: invalidationSourceID)
      }
      invalidationSetupTask = newTask
      setupTask = newTask
    }
    let subscription = await setupTask.value
    guard invalidationTask == nil else { return }
    invalidationSetupTask = nil
    invalidationTask = Task { [weak self] in
      for await event in subscription.events {
        guard !Task.isCancelled else { return }
        guard let self else { return }
        await self.receiveInvalidation(event)
      }
    }
  }

  private func receiveInvalidation(_ event: TrackerInvalidationHub.Event) async {
    guard event.sourceID != invalidationSourceID else { return }
    invalidateAllStableDetails()
    pendingInvalidationRevision = event.revision
    requiresReloadBeforeMutation = true
    await applyPendingInvalidationIfPossible()
  }

  private func loadStableDetail(key: StableDetailKey, force: Bool) async {
    if !force {
      switch stableDetailStates[key] ?? .idle {
      case .loaded, .unavailable, .failed:
        return
      case .idle, .loading:
        break
      }
    }

    let waiterID = UUID()
    let cancellation = StableDetailWaiterCancellation()
    await withTaskCancellationHandler {
      await withCheckedContinuation { continuation in
        registerStableDetailWaiter(
          key: key,
          waiterID: waiterID,
          waiter: StableDetailWaiter(
            continuation: continuation,
            cancellation: cancellation
          )
        )
      }
    } onCancel: {
      cancellation.cancel()
      Task { @MainActor [weak self] in
        self?.cancelStableDetailWaiter(key: key, waiterID: waiterID)
      }
    }
  }

  private func registerStableDetailWaiter(
    key: StableDetailKey,
    waiterID: UUID,
    waiter: StableDetailWaiter
  ) {
    guard !waiter.cancellation.isCancelled else {
      waiter.continuation.resume()
      return
    }

    if var current = stableDetailLoads[key] {
      current.waiters[waiterID] = waiter
      stableDetailLoads[key] = current
      return
    }

    stableDetailStates[key] = .loading
    let token = UUID()
    stableDetailLoads[key] = StableDetailLoad(
      token: token,
      task: nil,
      waiters: [waiterID: waiter]
    )

    let tracker = tracker
    let task = Task { [weak self] in
      let result: Result<StableDetailValue?, any Error>
      do {
        switch key {
        case .item(let id):
          if let detail = try await tracker.libraryItemDetail(id: id) {
            result = .success(.item(detail))
          } else {
            result = .success(nil)
          }
        case .session(let id):
          if let session = try await tracker.trackingSessionDetail(id: id) {
            result = .success(.session(session))
          } else {
            result = .success(nil)
          }
        case .logEvent(let id):
          if let event = try await tracker.logEventDetail(id: id) {
            result = .success(.logEvent(event))
          } else {
            result = .success(nil)
          }
        }
      } catch {
        result = .failure(error)
      }
      self?.finishStableDetailLoad(key: key, token: token, result: result)
    }
    stableDetailLoads[key]?.task = task
  }

  private func cancelStableDetailWaiter(key: StableDetailKey, waiterID: UUID) {
    guard var current = stableDetailLoads[key],
      let waiter = current.waiters.removeValue(forKey: waiterID)
    else {
      return
    }

    waiter.cancellation.cancel()
    waiter.continuation.resume()
    if current.waiters.isEmpty {
      current.task?.cancel()
      stableDetailLoads[key] = nil
      stableDetailStates[key] = .idle
    } else {
      stableDetailLoads[key] = current
    }
  }

  private func finishStableDetailLoad(
    key: StableDetailKey,
    token: UUID,
    result: Result<StableDetailValue?, any Error>
  ) {
    guard let current = stableDetailLoads[key], current.token == token else {
      return
    }

    stableDetailLoads[key] = nil
    if current.waiters.values.allSatisfy(\.cancellation.isCancelled) {
      stableDetailStates[key] = .idle
    } else {
      switch result {
      case .success(let value?) where stableDetailValue(value, matches: key):
        stableDetailStates[key] = .loaded(value)
      case .success(.some):
        stableDetailStates[key] = .failed
      case .success(nil):
        stableDetailStates[key] = .unavailable
      case .failure:
        stableDetailStates[key] = .failed
      }
    }

    for waiter in current.waiters.values {
      waiter.continuation.resume()
    }
  }

  private func stableDetailValue(
    _ value: StableDetailValue,
    matches key: StableDetailKey
  ) -> Bool {
    switch (key, value) {
    case (.item(let id), .item(let detail)):
      guard detail.item.itemID == id else { return false }
      guard let session = detail.currentSession else { return true }
      return session.itemID == id && (session.state == .active || session.state == .paused)
    case (.session(let id), .session(let session)):
      return session.sessionID == id
    case (.logEvent(let id), .logEvent(let event)):
      return event.id == id
    default:
      return false
    }
  }

  private func invalidateItemDetail(id: LibraryItemID) {
    invalidateStableDetail(key: .item(id))
  }

  private func invalidateSessionMutationDetails(
    sessionID: TrackingSessionID,
    itemID: LibraryItemID
  ) {
    invalidateStableDetail(key: .session(sessionID))
    invalidateStableDetail(key: .item(itemID))
  }

  private func markItemDetailUnavailable(id: LibraryItemID) {
    let key = StableDetailKey.item(id)
    discardStableDetailLoad(key: key)
    stableDetailStates[key] = .unavailable
    routeDetailGeneration = UUID()
  }

  private func markSessionDetailUnavailable(id: TrackingSessionID) {
    let key = StableDetailKey.session(id)
    discardStableDetailLoad(key: key)
    stableDetailStates[key] = .unavailable
    routeDetailGeneration = UUID()
  }

  private func invalidateStableDetail(key: StableDetailKey) {
    discardStableDetailLoad(key: key)
    stableDetailStates[key] = nil
    routeDetailGeneration = UUID()
  }

  private func discardStableDetailLoad(key: StableDetailKey) {
    guard let load = stableDetailLoads.removeValue(forKey: key) else { return }
    load.task?.cancel()
    for waiter in load.waiters.values {
      waiter.continuation.resume()
    }
  }

  private func invalidateAllStableDetails() {
    for load in stableDetailLoads.values {
      load.task?.cancel()
      for waiter in load.waiters.values {
        waiter.continuation.resume()
      }
    }
    stableDetailLoads.removeAll()
    stableDetailStates.removeAll()
    routeDetailGeneration = UUID()
  }

  private func applyPendingInvalidationIfPossible() async {
    while pendingInvalidationRevision != nil {
      guard phase != .loading else { return }
      guard case .idle = submission else { return }
      pendingInvalidationRevision = nil
      await performLoad(invalidateStableDetailsOnSuccess: false)
    }
  }

  private func allSessions(in snapshot: EnjoyingSnapshot) -> [TrackingSessionSummary] {
    [snapshot.continueItem].compactMap { $0 } + snapshot.inProgress + snapshot.paused
  }
}
