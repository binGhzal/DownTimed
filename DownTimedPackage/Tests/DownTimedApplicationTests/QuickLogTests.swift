import DownTimedDomain
import DownTimedTestSupport
import Foundation
import Testing

@testable import DownTimedApplication

@Test func quickLogOnActiveItemAppendsHistoryWithoutChangingLibraryOrEnjoying() async throws {
  let fixture = PreviewFixture.canonical
  let service = InMemoryTrackerService(fixture: fixture)
  let item = try #require(fixture.libraryHome.upNext)
  let libraryBefore = try await service.libraryHome()
  let enjoyingBefore = try await service.enjoying()
  let command = QuickLogCommand(
    id: quickLogCommandID("000000000991"),
    itemID: item.itemID,
    legacyOccurredAt: fixture.referenceDate,
    source: .app
  )

  let receipt = try await service.quickLog(command)
  let logbook = try await service.logbook()
  let entry = try #require(
    logbook.sections.flatMap(\.entries).first { $0.id == receipt.logEventID })

  #expect(receipt.command == command)
  #expect(receipt.itemID == item.itemID)
  #expect(receipt.logEventID.rawValue == command.id.rawValue)
  #expect(receipt.committedAt == fixture.referenceDate)
  #expect(entry.itemID == item.itemID)
  #expect(entry.title == item.title)
  #expect(entry.kind == item.kind)
  #expect(entry.assetName == item.assetName)
  #expect(entry.eventDescription == "Quick Log")
  #expect(entry.occurrence == command.occurrence)
  #expect(entry.recordedAt == fixture.referenceDate)
  #expect(logbook.sections.first?.id == "2026-07-13")
  #expect(logbook.sections.first?.entries.count == 5)
  #expect(logbook.monthSummary == "10 entries in July")
  #expect(logbook.yearSummary == "10 entries in 2026")
  #expect(try await service.libraryHome() == libraryBefore)
  #expect(try await service.enjoying() == enjoyingBefore)
}

@Test func quickLogWithoutActiveSessionCreatesNoSession() async throws {
  let service = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let captureReceipt = try await service.capture(
    CaptureItemCommand(
      id: quickLogCommandID("000000000A01"),
      title: "One Quiet Entry",
      kind: .movie
    ))
  let enjoyingBefore = try await service.enjoying()

  let receipt = try await service.quickLog(
    QuickLogCommand(
      id: quickLogCommandID("000000000A02"),
      itemID: captureReceipt.itemID,
      legacyOccurredAt: PreviewFixture.canonical.referenceDate,
      source: .app
    ))

  #expect(try await service.enjoying() == enjoyingBefore)
  #expect(
    try await service.logbook().sections.flatMap(\.entries).filter {
      $0.id == receipt.logEventID && $0.itemID == captureReceipt.itemID
    }.count == 1)
}

@Test func quickLogPreservesAnActiveJustEnjoyingSession() async throws {
  let fixture = PreviewFixture.canonical
  let service = InMemoryTrackerService(fixture: fixture)
  let captureReceipt = try await service.capture(
    CaptureItemCommand(
      id: quickLogCommandID("000000000A41"),
      title: "Still Enjoying",
      kind: .book
    ))
  _ = try await service.startTracking(
    StartTrackingCommand(
      id: quickLogCommandID("000000000A42"),
      itemID: captureReceipt.itemID,
      itemTrackingLifecycleBaseRevision: 0,
      effectiveAt: fixture.referenceDate
    ))
  let libraryBefore = try await service.libraryHome()
  let enjoyingBefore = try await service.enjoying()
  let activeSession = try #require(
    enjoyingBefore.inProgress.first { $0.itemID == captureReceipt.itemID })

  _ = try await service.quickLog(
    QuickLogCommand(
      id: quickLogCommandID("000000000A43"),
      itemID: captureReceipt.itemID,
      legacyOccurredAt: fixture.referenceDate,
      source: .app
    ))

  #expect(activeSession.mode == .justEnjoying)
  #expect(try await service.libraryHome() == libraryBefore)
  #expect(try await service.enjoying() == enjoyingBefore)
}

@Test func exactQuickLogRetryReplaysOneReceiptAndChangedPayloadConflicts() async throws {
  let service = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let item = try #require(PreviewFixture.canonical.libraryHome.upNext)
  let commandID = quickLogCommandID("000000000A11")
  let command = QuickLogCommand(
    id: commandID,
    itemID: item.itemID,
    legacyOccurredAt: PreviewFixture.canonical.referenceDate,
    source: .app
  )

  let first = try await service.quickLog(command)
  let second = try await service.quickLog(command)
  let afterRetry = try await service.logbook()

  #expect(second == first)
  #expect(afterRetry.sections.flatMap(\.entries).filter { $0.id == first.logEventID }.count == 1)
  await #expect(throws: TrackerCommandError.idempotencyConflict(commandID)) {
    try await service.quickLog(
      QuickLogCommand(
        id: commandID,
        itemID: item.itemID,
        legacyOccurredAt: legacyInstant(from: command).addingTimeInterval(-60),
        source: .app
      ))
  }
  #expect(try await service.logbook() == afterRetry)
}

@Test func quickLogCommandIdentityCannotCrossCommandTypes() async throws {
  let service = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let captureID = quickLogCommandID("000000000A21")
  let captureReceipt = try await service.capture(
    CaptureItemCommand(id: captureID, title: "Crossed Wires", kind: .game))

  await #expect(throws: TrackerCommandError.idempotencyConflict(captureID)) {
    try await service.quickLog(
      QuickLogCommand(
        id: captureID,
        itemID: captureReceipt.itemID,
        legacyOccurredAt: PreviewFixture.canonical.referenceDate,
        source: .app
      ))
  }

  let quickLogID = quickLogCommandID("000000000A22")
  _ = try await service.quickLog(
    QuickLogCommand(
      id: quickLogID,
      itemID: captureReceipt.itemID,
      legacyOccurredAt: PreviewFixture.canonical.referenceDate,
      source: .app
    ))
  await #expect(throws: TrackerCommandError.idempotencyConflict(quickLogID)) {
    try await service.startTracking(
      StartTrackingCommand(
        id: quickLogID,
        itemID: captureReceipt.itemID,
        itemTrackingLifecycleBaseRevision: 0,
        effectiveAt: PreviewFixture.canonical.referenceDate
      ))
  }
  await #expect(throws: TrackerCommandError.idempotencyConflict(quickLogID)) {
    try await service.capture(
      CaptureItemCommand(id: quickLogID, title: "Also Reused", kind: .book))
  }

  let startID = quickLogCommandID("000000000A23")
  _ = try await service.startTracking(
    StartTrackingCommand(
      id: startID,
      itemID: captureReceipt.itemID,
      itemTrackingLifecycleBaseRevision: 0,
      effectiveAt: PreviewFixture.canonical.referenceDate
    ))
  await #expect(throws: TrackerCommandError.idempotencyConflict(startID)) {
    try await service.quickLog(
      QuickLogCommand(
        id: startID,
        itemID: captureReceipt.itemID,
        legacyOccurredAt: PreviewFixture.canonical.referenceDate,
        source: .app
      ))
  }
}

@Test func quickLogUsesTheFixtureTimeZoneAcrossTheUTCDayBoundary() async throws {
  let fixture = PreviewFixture.canonical
  let service = InMemoryTrackerService(fixture: fixture)
  let item = try #require(fixture.libraryHome.upNext)
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = try #require(TimeZone(identifier: fixture.timeZoneIdentifier))
  let afterLocalMidnight = try #require(
    calendar.date(
      from: DateComponents(
        year: 2026,
        month: 7,
        day: 14,
        hour: 0,
        minute: 30
      )))

  let receipt = try await service.quickLog(
    QuickLogCommand(
      id: quickLogCommandID("000000000A51"),
      itemID: item.itemID,
      legacyOccurredAt: afterLocalMidnight,
      source: .app
    ))
  let logbook = try await service.logbook()
  let containingSection = try #require(
    logbook.sections.first { section in
      section.entries.contains { $0.id == receipt.logEventID }
    })

  #expect(containingSection.id == "2026-07-14")
  #expect(containingSection.title == "July 14")
}

@Test func missingItemQuickLogStoresFailureAndReservesItsCommandIdentity() async throws {
  let service = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let failedCommandID = quickLogCommandID("000000000A31")
  let futureCaptureID = quickLogCommandID("000000000A32")
  let futureItemID = LibraryItemID(rawValue: futureCaptureID.rawValue)
  let command = QuickLogCommand(
    id: failedCommandID,
    itemID: futureItemID,
    legacyOccurredAt: PreviewFixture.canonical.referenceDate,
    source: .app
  )
  let logbookBefore = try await service.logbook()

  await #expect(throws: TrackerCommandError.itemNotFound(futureItemID)) {
    try await service.quickLog(command)
  }
  _ = try await service.capture(
    CaptureItemCommand(id: futureCaptureID, title: "Appears Later", kind: .podcast))
  await #expect(throws: TrackerCommandError.itemNotFound(futureItemID)) {
    try await service.quickLog(command)
  }
  await #expect(throws: TrackerCommandError.idempotencyConflict(failedCommandID)) {
    try await service.quickLog(
      QuickLogCommand(
        id: failedCommandID,
        itemID: futureItemID,
        legacyOccurredAt: legacyInstant(from: command).addingTimeInterval(60),
        source: .app
      ))
  }
  await #expect(throws: TrackerCommandError.idempotencyConflict(failedCommandID)) {
    try await service.capture(
      CaptureItemCommand(id: failedCommandID, title: "Reserved", kind: .album))
  }
  #expect(try await service.logbook() == logbookBefore)
}

private func quickLogCommandID(_ suffix: String) -> CommandID {
  CommandID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-\(suffix)")!)
}

private func legacyInstant(from command: QuickLogCommand) -> Date {
  guard case .instant(let instant) = command.occurrence else {
    preconditionFailure("Expected an explicit legacy quick-log fixture")
  }
  return instant
}
