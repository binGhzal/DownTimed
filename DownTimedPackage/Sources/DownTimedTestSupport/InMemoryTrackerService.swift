import DownTimedApplication
import DownTimedDomain
import Foundation

public enum InMemoryTrackerServiceError: Error, Equatable, Sendable {
  case corruptFixture
}

public actor InMemoryTrackerService: TrackerServicing {
  private enum OperationRecord {
    case capture(
      command: CaptureItemCommand,
      result: Result<CommandReceipt, TrackerCommandError>
    )
    case startTracking(
      command: StartTrackingCommand,
      result: Result<StartTrackingReceipt, TrackerCommandError>
    )
    case quickLog(
      command: QuickLogCommand,
      result: Result<QuickLogReceipt, TrackerCommandError>
    )
    case pauseTracking(
      command: PauseTrackingCommand,
      result: Result<PauseTrackingReceipt, TrackerCommandError>
    )
    case resumeTracking(
      command: ResumeTrackingCommand,
      result: Result<ResumeTrackingReceipt, TrackerCommandError>
    )
    case cancelEmptyTracking(
      command: CancelEmptyTrackingCommand,
      result: Result<CancelEmptyTrackingReceipt, TrackerCommandError>
    )
  }

  private let now: @Sendable () -> Date
  private let timeZone: TimeZone
  private let timeZoneID: TimeZoneID
  private var librarySnapshot: LibraryHomeSnapshot
  private var enjoyingSnapshot: EnjoyingSnapshot
  private var libraryItems: [LibraryItemID: MediaSummary]
  private var trackingSessions: [TrackingSessionID: TrackingSessionSummary]
  private var logEvents: [LogEventID: LogbookEntry]
  private var projectedLogEventIDs: Set<LogEventID>
  private var operations: [CommandID: OperationRecord] = [:]

  public init(
    fixture: TrackerFixture,
    now: (@Sendable () -> Date)? = nil
  ) {
    let fixtureReferenceDate = fixture.referenceDate
    self.now = now ?? { fixtureReferenceDate }
    guard let timeZoneID = TimeZoneID(rawValue: fixture.timeZoneIdentifier),
      let timeZone = TimeZone(identifier: fixture.timeZoneIdentifier)
    else {
      preconditionFailure("TrackerFixture requires a valid time zone identifier")
    }
    self.timeZone = timeZone
    self.timeZoneID = timeZoneID
    librarySnapshot = fixture.libraryHome
    enjoyingSnapshot = fixture.enjoying
    let sessions =
      [fixture.enjoying.continueItem].compactMap { $0 }
      + fixture.enjoying.inProgress
      + fixture.enjoying.paused
      + fixture.canonicalTrackingSessions
    let items =
      sessions.map(\.media)
      + [fixture.libraryHome.upNext].compactMap { $0 }
      + [fixture.libraryHome.pickUpGently?.media].compactMap { $0 }
      + fixture.libraryHome.pile.preview.map(\.media)
      + fixture.libraryHome.recentlyActive
      + fixture.canonicalLibraryItems
    libraryItems = Dictionary(
      items.map { ($0.itemID, $0) },
      uniquingKeysWith: { _, latest in latest }
    )
    trackingSessions = Dictionary(
      sessions.map { ($0.sessionID, $0) },
      uniquingKeysWith: { _, latest in latest }
    )
    let projectedLogEvents = fixture.logbook.sections.flatMap(\.entries)
    logEvents = Dictionary(
      (projectedLogEvents + fixture.canonicalLogEvents).map {
        ($0.id, $0)
      },
      uniquingKeysWith: { _, latest in latest }
    )
    projectedLogEventIDs = Set(projectedLogEvents.map(\.id))
  }

  public func libraryHome() async throws -> LibraryHomeSnapshot {
    librarySnapshot
  }

  public func rootSnapshot() async throws -> TrackerRootSnapshot {
    TrackerRootSnapshot(
      library: librarySnapshot,
      enjoying: enjoyingSnapshot,
      logbook: projectedLogbook(referenceDate: try currentDate())
    )
  }

  public func enjoying() async throws -> EnjoyingSnapshot {
    enjoyingSnapshot
  }

  public func logbook() async throws -> LogbookSnapshot {
    projectedLogbook(referenceDate: try currentDate())
  }

  public func libraryItemDetail(
    id: LibraryItemID
  ) async throws -> LibraryItemDetailSnapshot? {
    guard let item = libraryItems[id] else { return nil }
    let currentSessions = trackingSessions.values.filter {
      $0.itemID == id && ($0.state == .active || $0.state == .paused)
    }
    guard currentSessions.count <= 1 else {
      throw InMemoryTrackerServiceError.corruptFixture
    }
    return LibraryItemDetailSnapshot(
      item: item,
      currentSession: currentSessions.first
    )
  }

  public func trackingSessionDetail(
    id: TrackingSessionID
  ) async throws -> TrackingSessionSummary? {
    trackingSessions[id]
  }

  public func logEventDetail(id: LogEventID) async throws -> LogbookEntry? {
    logEvents[id]
  }

  public func capture(_ command: CaptureItemCommand) async throws -> CommandReceipt {
    let committedAt = try currentDate()
    if let operation = operations[command.id] {
      guard case .capture(command: let originalCommand, result: let result) = operation,
        originalCommand == command
      else {
        throw TrackerCommandError.idempotencyConflict(command.id)
      }
      return try result.get()
    }

    let itemID = LibraryItemID(rawValue: command.id.rawValue)
    let item = MediaSummary(
      id: itemID,
      title: command.title,
      subtitle: "Added locally",
      detail: "Not started",
      kind: command.kind,
      progressFraction: nil,
      assetName: "captured-\(command.kind.rawValue)",
      trackingLifecycleRevision: 0
    )
    librarySnapshot = LibraryHomeSnapshot(
      upNext: librarySnapshot.upNext,
      lists: librarySnapshot.lists,
      recentlyActive: librarySnapshot.recentlyActive + [item],
      pickUpGently: librarySnapshot.pickUpGently,
      pile: librarySnapshot.pile,
      listGroups: librarySnapshot.listGroups
    )
    libraryItems[itemID] = item

    let receipt = CommandReceipt(
      commandID: command.id,
      itemID: itemID,
      committedAt: committedAt
    )
    operations[command.id] = .capture(command: command, result: .success(receipt))
    return receipt
  }

  public func startTracking(
    _ command: StartTrackingCommand
  ) async throws -> StartTrackingReceipt {
    let committedAt = try currentDate()
    guard command.effectiveAt.timeIntervalSinceReferenceDate.isFinite else {
      throw TrackerCommandError.nonFiniteTimestamp(command.id)
    }
    if let operation = operations[command.id] {
      guard case .startTracking(command: let originalCommand, result: let result) = operation,
        originalCommand == command
      else {
        throw TrackerCommandError.idempotencyConflict(command.id)
      }
      return try result.get()
    }

    guard let item = libraryItem(id: command.itemID) else {
      let error = TrackerCommandError.itemNotFound(command.itemID)
      operations[command.id] = .startTracking(command: command, result: .failure(error))
      throw error
    }
    guard item.trackingLifecycleRevision == command.itemTrackingLifecycleBaseRevision else {
      let error = TrackerCommandError.staleItemTrackingLifecycleRevision(
        itemID: command.itemID,
        expected: command.itemTrackingLifecycleBaseRevision,
        actual: item.trackingLifecycleRevision
      )
      operations[command.id] = .startTracking(command: command, result: .failure(error))
      throw error
    }
    if let existingSession = try activeOrPausedSession(for: command.itemID) {
      let error = TrackerCommandError.activeSessionExists(existingSession.sessionID)
      operations[command.id] = .startTracking(command: command, result: .failure(error))
      throw error
    }

    let (resultingRevision, revisionOverflowed) =
      item.trackingLifecycleRevision.addingReportingOverflow(1)
    guard !revisionOverflowed else {
      throw InMemoryTrackerServiceError.corruptFixture
    }
    let resultingItem = item.settingTrackingLifecycleRevision(resultingRevision)
    let sessionID = TrackingSessionID(rawValue: command.id.rawValue)
    let session = TrackingSessionSummary(
      id: sessionID,
      media: resultingItem.hidingNumericProgress(),
      mode: command.mode,
      state: .active,
      startDate: command.effectiveAt,
      lifecycleRevision: 0
    )
    let receipt = StartTrackingReceipt(
      command: command,
      item: resultingItem,
      sessionID: sessionID,
      committedAt: committedAt,
      itemTrackingLifecycleRevision: resultingRevision
    )

    librarySnapshot = replacingLibraryItem(resultingItem)
    libraryItems[resultingItem.itemID] = resultingItem
    enjoyingSnapshot = EnjoyingSnapshot(
      continueItem: enjoyingSnapshot.continueItem,
      inProgress: enjoyingSnapshot.inProgress + [session],
      paused: enjoyingSnapshot.paused
    )
    trackingSessions[sessionID] = session
    operations[command.id] = .startTracking(command: command, result: .success(receipt))
    return receipt
  }

  public func quickLog(_ command: QuickLogCommand) async throws -> QuickLogReceipt {
    let committedAt = try currentDate()
    if case .instant(let instant) = command.occurrence,
      !instant.timeIntervalSinceReferenceDate.isFinite
    {
      throw TrackerCommandError.nonFiniteTimestamp(command.id)
    }
    if let operation = operations[command.id] {
      guard case .quickLog(command: let originalCommand, result: let result) = operation,
        originalCommand == command
      else {
        throw TrackerCommandError.idempotencyConflict(command.id)
      }
      return try result.get()
    }

    if case .localDate(let selected, selectedIn: let selectedTimeZone) = command.occurrence {
      guard let latestAllowed = LocalDate(instant: committedAt, in: selectedTimeZone) else {
        throw InMemoryTrackerServiceError.corruptFixture
      }
      guard selected <= latestAllowed else {
        let error = TrackerCommandError.futureQuickLogDate(
          selected: selected,
          latestAllowed: latestAllowed
        )
        operations[command.id] = .quickLog(command: command, result: .failure(error))
        throw error
      }
    }

    guard let item = libraryItem(id: command.itemID) else {
      let error = TrackerCommandError.itemNotFound(command.itemID)
      operations[command.id] = .quickLog(command: command, result: .failure(error))
      throw error
    }

    let logEventID = LogEventID(rawValue: command.id.rawValue)
    let entry = LogbookEntry(
      id: logEventID,
      itemID: item.itemID,
      title: item.title,
      eventDescription: "Quick Log",
      occurrence: command.occurrence,
      recordedAt: committedAt,
      kind: item.kind,
      assetName: item.assetName
    )
    logEvents[logEventID] = entry
    projectedLogEventIDs.insert(logEventID)

    let receipt = QuickLogReceipt(
      command: command,
      itemID: item.itemID,
      logEventID: logEventID,
      committedAt: committedAt
    )
    operations[command.id] = .quickLog(command: command, result: .success(receipt))
    return receipt
  }

  public func pauseTracking(
    _ command: PauseTrackingCommand
  ) async throws -> PauseTrackingReceipt {
    let committedAt = try currentDate()
    guard command.occurredAt.timeIntervalSinceReferenceDate.isFinite else {
      throw TrackerCommandError.nonFiniteTimestamp(command.id)
    }
    if let operation = operations[command.id] {
      guard case .pauseTracking(command: let originalCommand, result: let result) = operation,
        originalCommand == command
      else {
        throw TrackerCommandError.idempotencyConflict(command.id)
      }
      return try result.get()
    }

    guard let session = trackingSessions[command.sessionID] else {
      let error = TrackerCommandError.sessionNotFound(command.sessionID)
      operations[command.id] = .pauseTracking(command: command, result: .failure(error))
      throw error
    }
    _ = try activeOrPausedSession(for: session.itemID)
    if let error = lifecycleValidationError(
      session: session,
      expectedSessionRevision: command.sessionLifecycleBaseRevision,
      expectedProgressBasis: command.progressBasis,
      requestedState: .paused,
      requiredState: .active
    ) {
      operations[command.id] = .pauseTracking(command: command, result: .failure(error))
      throw error
    }
    guard session.lifecycleRevision < Int.max else {
      throw InMemoryTrackerServiceError.corruptFixture
    }

    let resultingSession = session.transitioning(
      to: .paused,
      lifecycleRevision: session.lifecycleRevision + 1
    )
    trackingSessions[resultingSession.sessionID] = resultingSession
    enjoyingSnapshot = replacingProjectedSession(resultingSession)
    let receipt = PauseTrackingReceipt(
      command: command,
      session: resultingSession,
      committedAt: committedAt
    )
    operations[command.id] = .pauseTracking(command: command, result: .success(receipt))
    return receipt
  }

  public func resumeTracking(
    _ command: ResumeTrackingCommand
  ) async throws -> ResumeTrackingReceipt {
    let committedAt = try currentDate()
    guard command.occurredAt.timeIntervalSinceReferenceDate.isFinite else {
      throw TrackerCommandError.nonFiniteTimestamp(command.id)
    }
    if let operation = operations[command.id] {
      guard case .resumeTracking(command: let originalCommand, result: let result) = operation,
        originalCommand == command
      else {
        throw TrackerCommandError.idempotencyConflict(command.id)
      }
      return try result.get()
    }

    guard let session = trackingSessions[command.sessionID] else {
      let error = TrackerCommandError.sessionNotFound(command.sessionID)
      operations[command.id] = .resumeTracking(command: command, result: .failure(error))
      throw error
    }
    _ = try activeOrPausedSession(for: session.itemID)
    if let error = lifecycleValidationError(
      session: session,
      expectedSessionRevision: command.sessionLifecycleBaseRevision,
      expectedProgressBasis: command.progressBasis,
      requestedState: .active,
      requiredState: .paused
    ) {
      operations[command.id] = .resumeTracking(command: command, result: .failure(error))
      throw error
    }
    guard session.lifecycleRevision < Int.max else {
      throw InMemoryTrackerServiceError.corruptFixture
    }

    let resultingSession = session.transitioning(
      to: .active,
      lifecycleRevision: session.lifecycleRevision + 1
    )
    trackingSessions[resultingSession.sessionID] = resultingSession
    enjoyingSnapshot = replacingProjectedSession(resultingSession)
    let receipt = ResumeTrackingReceipt(
      command: command,
      session: resultingSession,
      committedAt: committedAt
    )
    operations[command.id] = .resumeTracking(command: command, result: .success(receipt))
    return receipt
  }

  public func cancelEmptyTracking(
    _ command: CancelEmptyTrackingCommand
  ) async throws -> CancelEmptyTrackingReceipt {
    let committedAt = try currentDate()
    guard command.occurredAt.timeIntervalSinceReferenceDate.isFinite else {
      throw TrackerCommandError.nonFiniteTimestamp(command.id)
    }
    if let operation = operations[command.id] {
      guard
        case .cancelEmptyTracking(
          command: let originalCommand,
          result: let result
        ) = operation,
        originalCommand == command
      else {
        throw TrackerCommandError.idempotencyConflict(command.id)
      }
      return try result.get()
    }

    guard let session = trackingSessions[command.sessionID] else {
      let error = TrackerCommandError.sessionNotFound(command.sessionID)
      operations[command.id] = .cancelEmptyTracking(
        command: command,
        result: .failure(error)
      )
      throw error
    }
    _ = try activeOrPausedSession(for: session.itemID)
    if let error = cancelEmptyValidationError(session: session, command: command) {
      operations[command.id] = .cancelEmptyTracking(
        command: command,
        result: .failure(error)
      )
      throw error
    }
    let (resultingRevision, revisionOverflowed) =
      session.lifecycleRevision.addingReportingOverflow(1)
    guard !revisionOverflowed else {
      throw InMemoryTrackerServiceError.corruptFixture
    }

    let resultingSession = session.transitioning(
      to: .cancelled,
      lifecycleRevision: resultingRevision
    )
    let receipt = CancelEmptyTrackingReceipt(
      command: command,
      session: resultingSession,
      committedAt: committedAt
    )
    trackingSessions[resultingSession.sessionID] = resultingSession
    enjoyingSnapshot = replacingProjectedSession(resultingSession)
    operations[command.id] = .cancelEmptyTracking(
      command: command,
      result: .success(receipt)
    )
    return receipt
  }

  private func libraryItem(id: LibraryItemID) -> MediaSummary? {
    libraryItems[id]
  }

  private func currentDate() throws -> Date {
    let date = now()
    guard date.timeIntervalSinceReferenceDate.isFinite else {
      throw InMemoryTrackerServiceError.corruptFixture
    }
    return date
  }

  private func activeOrPausedSession(
    for itemID: LibraryItemID
  ) throws -> TrackingSessionSummary? {
    let sessions = trackingSessions.values.filter {
      $0.itemID == itemID && ($0.state == .active || $0.state == .paused)
    }
    guard sessions.count <= 1 else {
      throw InMemoryTrackerServiceError.corruptFixture
    }
    return sessions.first
  }

  private func lifecycleValidationError(
    session: TrackingSessionSummary,
    expectedSessionRevision: Int,
    expectedProgressBasis: ProgressProjectionBasis,
    requestedState: TrackingSessionState,
    requiredState: TrackingSessionState
  ) -> TrackerCommandError? {
    guard session.lifecycleRevision == expectedSessionRevision else {
      return .staleSessionLifecycleRevision(
        sessionID: session.sessionID,
        expected: expectedSessionRevision,
        actual: session.lifecycleRevision
      )
    }
    guard session.progressBasis.revision == expectedProgressBasis.revision else {
      return .staleProgressProjectionRevision(
        sessionID: session.sessionID,
        expected: expectedProgressBasis.revision,
        actual: session.progressBasis.revision
      )
    }
    guard session.progressBasis.digest == expectedProgressBasis.digest else {
      return .progressProjectionConflict(
        sessionID: session.sessionID,
        expected: expectedProgressBasis.digest,
        actual: session.progressBasis.digest
      )
    }
    guard session.state == requiredState else {
      return .invalidSessionTransition(
        sessionID: session.sessionID,
        actual: session.state,
        requested: requestedState
      )
    }
    return nil
  }

  private func cancelEmptyValidationError(
    session: TrackingSessionSummary,
    command: CancelEmptyTrackingCommand
  ) -> TrackerCommandError? {
    guard session.lifecycleRevision == command.sessionLifecycleBaseRevision else {
      return .staleSessionLifecycleRevision(
        sessionID: session.sessionID,
        expected: command.sessionLifecycleBaseRevision,
        actual: session.lifecycleRevision
      )
    }
    guard session.progressBasis.revision == command.progressBasis.revision else {
      return .staleProgressProjectionRevision(
        sessionID: session.sessionID,
        expected: command.progressBasis.revision,
        actual: session.progressBasis.revision
      )
    }
    guard session.progressBasis.digest == command.progressBasis.digest else {
      return .progressProjectionConflict(
        sessionID: session.sessionID,
        expected: command.progressBasis.digest,
        actual: session.progressBasis.digest
      )
    }
    guard session.state == .active || session.state == .paused else {
      return .invalidSessionTransition(
        sessionID: session.sessionID,
        actual: session.state,
        requested: .cancelled
      )
    }
    guard session.mode == .justEnjoying else {
      return .unsupportedTrackingMode(
        sessionID: session.sessionID,
        actual: session.mode
      )
    }
    guard session.progressBasis == .emptyV1 else {
      return .sessionNotEmpty(session.sessionID)
    }
    return nil
  }

  private func replacingProjectedSession(
    _ session: TrackingSessionSummary
  ) -> EnjoyingSnapshot {
    let wasContinueItem = enjoyingSnapshot.continueItem?.sessionID == session.sessionID
    let wasProjected =
      wasContinueItem
      || enjoyingSnapshot.inProgress.contains { $0.sessionID == session.sessionID }
      || enjoyingSnapshot.paused.contains { $0.sessionID == session.sessionID }
    guard wasProjected else { return enjoyingSnapshot }

    var inProgress = enjoyingSnapshot.inProgress.filter {
      $0.sessionID != session.sessionID
    }
    var paused = enjoyingSnapshot.paused.filter {
      $0.sessionID != session.sessionID
    }
    var continueItem = enjoyingSnapshot.continueItem.flatMap { existing in
      existing.sessionID == session.sessionID ? nil : existing
    }

    switch session.state {
    case .active where wasContinueItem:
      continueItem = session
    case .active:
      inProgress.append(session)
    case .paused:
      paused.append(session)
    case .planned, .completed, .abandoned, .cancelled:
      break
    }

    return EnjoyingSnapshot(
      continueItem: continueItem,
      inProgress: inProgress,
      paused: paused
    )
  }

  private func replacingLibraryItem(_ item: MediaSummary) -> LibraryHomeSnapshot {
    let pilePreview = librarySnapshot.pile.preview.map { existing in
      existing.media.itemID == item.itemID
        ? PileItemSummary(
          id: existing.id,
          media: item,
          secondaryMetadata: existing.secondaryMetadata
        )
        : existing
    }
    guard
      let pile = PileSummary(
        totalCount: librarySnapshot.pile.totalCount,
        order: librarySnapshot.pile.order,
        preview: pilePreview
      )
    else {
      preconditionFailure("Replacing media cannot invalidate an existing bounded Pile projection")
    }

    return LibraryHomeSnapshot(
      upNext: librarySnapshot.upNext.map { existing in
        existing.itemID == item.itemID ? item : existing
      },
      lists: librarySnapshot.lists,
      recentlyActive: librarySnapshot.recentlyActive.map { existing in
        existing.itemID == item.itemID ? item : existing
      },
      pickUpGently: librarySnapshot.pickUpGently.map { existing in
        existing.media.itemID == item.itemID
          ? PickUpGentlySummary(
            id: existing.id,
            media: item,
            state: existing.state,
            nextCheckpointMetadata: existing.nextCheckpointMetadata,
            progressContext: existing.progressContext
          )
          : existing
      },
      pile: pile,
      listGroups: librarySnapshot.listGroups
    )
  }

  private func projectedLogbook(referenceDate: Date) -> LogbookSnapshot {
    let projectedEntries = projectedLogEventIDs.compactMap { logEvents[$0] }
    var entriesByDate: [LocalDate: [LogbookEntry]] = [:]
    for entry in projectedEntries {
      entriesByDate[localDate(for: entry.occurrence), default: []].append(entry)
    }
    let sections = entriesByDate.keys.sorted(by: >).map { date in
      LogbookSection(
        id: dayIdentifier(for: date),
        title: sectionTitle(for: date, referenceDate: referenceDate),
        entries: sortedEntries(entriesByDate[date] ?? [])
      )
    }

    guard let referenceLocalDate = LocalDate(instant: referenceDate, in: timeZoneID) else {
      preconditionFailure("TrackerFixture reference date must be representable")
    }
    let monthCount = projectedEntries.count { candidate in
      let candidateDate = localDate(for: candidate.occurrence)
      return candidateDate.year == referenceLocalDate.year
        && candidateDate.month == referenceLocalDate.month
    }
    let yearCount = projectedEntries.count { candidate in
      localDate(for: candidate.occurrence).year == referenceLocalDate.year
    }
    let month = monthName(referenceLocalDate.month)
    let year = String(referenceLocalDate.year)

    return LogbookSnapshot(
      sections: sections,
      monthSummary: "\(monthCount) \(entryNoun(for: monthCount)) in \(month)",
      yearSummary: "\(yearCount) \(entryNoun(for: yearCount)) in \(year)"
    )
  }

  private func trackerCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.locale = Locale(identifier: "en_US_POSIX")
    calendar.timeZone = timeZone
    return calendar
  }

  private func dayIdentifier(for date: LocalDate) -> String {
    date.canonicalString
  }

  private func sectionTitle(for date: LocalDate, referenceDate: Date) -> String {
    guard let referenceLocalDate = LocalDate(instant: referenceDate, in: timeZoneID) else {
      preconditionFailure("TrackerFixture reference date must be representable")
    }
    if date == referenceLocalDate {
      return "Today"
    }
    let calendar = trackerCalendar()
    if let previousInstant = calendar.date(byAdding: .day, value: -1, to: referenceDate),
      let previousDate = LocalDate(instant: previousInstant, in: timeZoneID),
      date == previousDate
    {
      return "Yesterday"
    }
    return "\(monthName(date.month)) \(date.day)"
  }

  private func sortedEntries(_ entries: [LogbookEntry]) -> [LogbookEntry] {
    entries.sorted { left, right in
      let leftPrimaryDate = presentationDate(for: left)
      let rightPrimaryDate = presentationDate(for: right)
      if leftPrimaryDate != rightPrimaryDate {
        return leftPrimaryDate > rightPrimaryDate
      }
      if left.recordedAt != right.recordedAt {
        return left.recordedAt > right.recordedAt
      }
      return left.id.rawValue.uuidString > right.id.rawValue.uuidString
    }
  }

  private func presentationDate(for entry: LogbookEntry) -> Date {
    switch entry.occurrence {
    case .instant(let instant):
      return instant
    case .localDate:
      return entry.recordedAt
    }
  }

  private func localDate(for occurrence: LogOccurrence) -> LocalDate {
    switch occurrence {
    case .instant(let instant):
      guard let date = LocalDate(instant: instant, in: timeZoneID) else {
        preconditionFailure("Logbook instant must be representable")
      }
      return date
    case .localDate(let date, selectedIn: _):
      return date
    }
  }

  private func monthName(_ month: Int?) -> String {
    let monthNames = [
      "January", "February", "March", "April", "May", "June",
      "July", "August", "September", "October", "November", "December",
    ]
    guard let month, monthNames.indices.contains(month - 1) else {
      return "Unknown month"
    }
    return monthNames[month - 1]
  }

  private func entryNoun(for count: Int) -> String {
    count == 1 ? "entry" : "entries"
  }
}
