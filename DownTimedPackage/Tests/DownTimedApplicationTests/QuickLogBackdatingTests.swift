import DownTimedDomain
import DownTimedTestSupport
import Foundation
import Testing

@testable import DownTimedApplication

@Test func backdatedQuickLogStoresDateSemanticsAndExactRecordTime() async throws {
  let fixture = PreviewFixture.canonical
  let service = InMemoryTrackerService(fixture: fixture)
  let item = try #require(fixture.libraryHome.upNext)
  let occurredOn = try #require(LocalDate(year: 2026, month: 7, day: 10))
  let zone = try #require(TimeZoneID(rawValue: "Asia/Dubai"))
  let command = QuickLogCommand(
    id: backdatingCommandID("000000001101"),
    itemID: item.itemID,
    occurredOn: occurredOn,
    selectedIn: zone,
    source: .app
  )
  let libraryBefore = try await service.libraryHome()
  let enjoyingBefore = try await service.enjoying()

  let receipt = try await service.quickLog(command)
  let logbook = try await service.logbook()
  let entry = try #require(
    logbook.sections.flatMap(\.entries).first { $0.id == receipt.logEventID }
  )

  #expect(command.occurrence == .localDate(occurredOn, selectedIn: zone))
  #expect(command.source == .app)
  #expect(entry.occurrence == command.occurrence)
  #expect(entry.recordedAt == fixture.referenceDate)
  #expect(logbook.sections.first { $0.id == "2026-07-10" }?.entries.count == 3)
  #expect(logbook.monthSummary == "10 entries in July")
  #expect(logbook.yearSummary == "10 entries in 2026")
  #expect(try await service.libraryHome() == libraryBefore)
  #expect(try await service.enjoying() == enjoyingBefore)
}

@Test func futureLocalDateFailurePrecedesItemLookupAndReservesCommandIdentity() async throws {
  let fixture = PreviewFixture.canonical
  let clock = TestClock(fixture.referenceDate)
  let service = InMemoryTrackerService(fixture: fixture, now: { clock.read() })
  let zone = try #require(TimeZoneID(rawValue: "Asia/Dubai"))
  let today = try #require(LocalDate(year: 2026, month: 7, day: 13))
  let tomorrow = try #require(LocalDate(year: 2026, month: 7, day: 14))
  let commandID = backdatingCommandID("000000001102")
  let missingItemID = LibraryItemID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000001103")!
  )
  let futureCommand = QuickLogCommand(
    id: commandID,
    itemID: missingItemID,
    occurredOn: tomorrow,
    selectedIn: zone,
    source: .app
  )
  let expectedError = TrackerCommandError.futureQuickLogDate(
    selected: tomorrow,
    latestAllowed: today
  )
  let entriesBefore = try await service.logbook().sections.flatMap(\.entries)

  await #expect(throws: expectedError) {
    try await service.quickLog(futureCommand)
  }
  clock.set(fixture.referenceDate.addingTimeInterval(2 * 86_400))
  await #expect(throws: expectedError) {
    try await service.quickLog(futureCommand)
  }
  await #expect(throws: TrackerCommandError.idempotencyConflict(commandID)) {
    try await service.quickLog(
      QuickLogCommand(
        id: commandID,
        itemID: missingItemID,
        occurredOn: today,
        selectedIn: zone,
        source: .app
      )
    )
  }
  #expect(try await service.logbook().sections.flatMap(\.entries) == entriesBefore)
}

@Test func exactBackdatedRetryIncludesTheSelectedTimeZone() async throws {
  let fixture = PreviewFixture.canonical
  let service = InMemoryTrackerService(fixture: fixture)
  let item = try #require(fixture.libraryHome.upNext)
  let occurredOn = try #require(LocalDate(year: 2026, month: 7, day: 12))
  let dubai = try #require(TimeZoneID(rawValue: "Asia/Dubai"))
  let losAngeles = try #require(TimeZoneID(rawValue: "America/Los_Angeles"))
  let commandID = backdatingCommandID("000000001104")
  let command = QuickLogCommand(
    id: commandID,
    itemID: item.itemID,
    occurredOn: occurredOn,
    selectedIn: dubai,
    source: .app
  )

  let first = try await service.quickLog(command)
  let replayed = try await service.quickLog(command)

  #expect(replayed == first)
  #expect(
    try await service.logbook().sections.flatMap(\.entries).count {
      $0.id == first.logEventID
    } == 1
  )
  await #expect(throws: TrackerCommandError.idempotencyConflict(commandID)) {
    try await service.quickLog(
      QuickLogCommand(
        id: commandID,
        itemID: item.itemID,
        occurredOn: occurredOn,
        selectedIn: losAngeles,
        source: .app
      )
    )
  }
}

@Test func explicitLegacyQuickLogPreservesItsInstantWithoutFutureValidation() async throws {
  let fixture = PreviewFixture.canonical
  let service = InMemoryTrackerService(fixture: fixture)
  let item = try #require(fixture.libraryHome.upNext)
  let legacyInstant = fixture.referenceDate.addingTimeInterval(86_400)
  let command = QuickLogCommand(
    id: backdatingCommandID("000000001105"),
    itemID: item.itemID,
    legacyOccurredAt: legacyInstant,
    source: .app
  )

  let receipt = try await service.quickLog(command)
  let entry = try #require(try await service.logEventDetail(id: receipt.logEventID))

  #expect(command.occurrence == .instant(legacyInstant))
  #expect(entry.occurrence == .instant(legacyInstant))
  #expect(entry.recordedAt == fixture.referenceDate)
}

@Test func localDateKeepsItsSelectedDayWhileLegacyInstantUsesProjectionTimeZone() async throws {
  let referenceDate = utcDate(year: 2026, month: 7, day: 14, hour: 12)
  let fixture = emptyLogbookFixture(
    referenceDate: referenceDate,
    timeZoneIdentifier: "America/Los_Angeles"
  )
  let service = InMemoryTrackerService(fixture: fixture)
  let item = try #require(fixture.libraryHome.upNext)
  let selectedDay = try #require(LocalDate(year: 2026, month: 7, day: 14))
  let selectedZone = try #require(TimeZoneID(rawValue: "Asia/Dubai"))

  let localReceipt = try await service.quickLog(
    QuickLogCommand(
      id: backdatingCommandID("000000001106"),
      itemID: item.itemID,
      occurredOn: selectedDay,
      selectedIn: selectedZone,
      source: .app
    )
  )
  let legacyReceipt = try await service.quickLog(
    QuickLogCommand(
      id: backdatingCommandID("000000001107"),
      itemID: item.itemID,
      legacyOccurredAt: utcDate(year: 2026, month: 7, day: 14, hour: 1),
      source: .app
    )
  )
  let logbook = try await service.logbook()

  #expect(
    logbook.sections.first { $0.id == "2026-07-14" }?.entries.contains {
      $0.id == localReceipt.logEventID
    } == true
  )
  #expect(
    logbook.sections.first { $0.id == "2026-07-13" }?.entries.contains {
      $0.id == legacyReceipt.logEventID
    } == true
  )
}

@Test func canonicalInstantHistoryReprojectsForTheFixtureTimeZone() async throws {
  let referenceDate = utcDate(year: 2026, month: 7, day: 14, hour: 12)
  let instant = utcDate(year: 2026, month: 7, day: 14, hour: 1)
  let item = try #require(PreviewFixture.canonical.libraryHome.upNext)
  let event = LogbookEntry(
    id: LogEventID(rawValue: backdatingCommandID("000000001108").rawValue),
    itemID: item.itemID,
    title: item.title,
    eventDescription: "Quick Log",
    legacyOccurredAt: instant,
    recordedAt: referenceDate,
    kind: item.kind,
    assetName: item.assetName
  )
  let dubai = InMemoryTrackerService(
    fixture: emptyLogbookFixture(
      referenceDate: referenceDate,
      timeZoneIdentifier: "Asia/Dubai",
      projectedLogEvents: [event]
    )
  )
  let losAngeles = InMemoryTrackerService(
    fixture: emptyLogbookFixture(
      referenceDate: referenceDate,
      timeZoneIdentifier: "America/Los_Angeles",
      projectedLogEvents: [event]
    )
  )

  let dubaiLogbook = try await dubai.logbook()
  let losAngelesLogbook = try await losAngeles.logbook()
  let dubaiSection = try #require(dubaiLogbook.sections.first)
  let losAngelesSection = try #require(losAngelesLogbook.sections.first)

  #expect(dubaiLogbook.sections.count == 1)
  #expect(losAngelesLogbook.sections.count == 1)
  #expect(dubaiSection.id == "2026-07-14")
  #expect(dubaiSection.title == "Today")
  #expect(losAngelesSection.id == "2026-07-13")
  #expect(losAngelesSection.title == "Yesterday")
  #expect(dubaiSection.entries.count == 1)
  #expect(losAngelesSection.entries.count == 1)
  #expect(dubaiSection.entries.first?.id == event.id)
  #expect(losAngelesSection.entries.first?.id == event.id)
}

@Test func sectionTitlesReprojectWhenTheInjectedDayAdvances() async throws {
  let clock = TestClock(utcDate(year: 2026, month: 7, day: 14, hour: 22))
  let fixture = emptyLogbookFixture(
    referenceDate: clock.read(),
    timeZoneIdentifier: "UTC"
  )
  let service = InMemoryTrackerService(fixture: fixture, now: { clock.read() })
  let item = try #require(fixture.libraryHome.upNext)
  let utc = try #require(TimeZoneID(rawValue: "UTC"))

  _ = try await service.quickLog(
    QuickLogCommand(
      id: backdatingCommandID("000000001109"),
      itemID: item.itemID,
      occurredOn: try #require(LocalDate(year: 2026, month: 7, day: 14)),
      selectedIn: utc,
      source: .app
    )
  )
  #expect(try await service.logbook().sections.map(\.title) == ["Today"])

  clock.set(utcDate(year: 2026, month: 7, day: 15, hour: 1))
  _ = try await service.quickLog(
    QuickLogCommand(
      id: backdatingCommandID("00000000110A"),
      itemID: item.itemID,
      occurredOn: try #require(LocalDate(year: 2026, month: 7, day: 15)),
      selectedIn: utc,
      source: .app
    )
  )

  let sections = try await service.logbook().sections
  #expect(sections.map(\.id) == ["2026-07-15", "2026-07-14"])
  #expect(sections.map(\.title) == ["Today", "Yesterday"])
}

@Test func mixedOccurrenceOrderingUsesOccurrenceThenRecordTimeThenStableID() async throws {
  let clock = TestClock(utcDate(year: 2026, month: 7, day: 14, hour: 8))
  let fixture = emptyLogbookFixture(
    referenceDate: clock.read(),
    timeZoneIdentifier: "UTC"
  )
  let service = InMemoryTrackerService(fixture: fixture, now: { clock.read() })
  let item = try #require(fixture.libraryHome.upNext)
  let exactOccurrence = utcDate(year: 2026, month: 7, day: 14, hour: 15)

  let earlyRecordedExact = try await service.quickLog(
    QuickLogCommand(
      id: backdatingCommandID("000000001110"),
      itemID: item.itemID,
      legacyOccurredAt: exactOccurrence,
      source: .app
    )
  )
  clock.set(utcDate(year: 2026, month: 7, day: 14, hour: 11))
  let laterRecordedDateOnly = try await service.quickLog(
    QuickLogCommand(
      id: backdatingCommandID("000000001113"),
      itemID: item.itemID,
      occurredOn: try #require(LocalDate(year: 2026, month: 7, day: 14)),
      selectedIn: try #require(TimeZoneID(rawValue: "UTC")),
      source: .app
    )
  )
  clock.set(utcDate(year: 2026, month: 7, day: 14, hour: 9))
  let tiedExactLowerID = try await service.quickLog(
    QuickLogCommand(
      id: backdatingCommandID("000000001111"),
      itemID: item.itemID,
      legacyOccurredAt: exactOccurrence,
      source: .app
    )
  )
  let tiedExactHigherID = try await service.quickLog(
    QuickLogCommand(
      id: backdatingCommandID("000000001112"),
      itemID: item.itemID,
      legacyOccurredAt: exactOccurrence,
      source: .app
    )
  )

  let section = try #require(try await service.logbook().sections.first)
  #expect(
    section.entries.map(\.id) == [
      tiedExactHigherID.logEventID,
      tiedExactLowerID.logEventID,
      earlyRecordedExact.logEventID,
      laterRecordedDateOnly.logEventID,
    ]
  )
}

private func backdatingCommandID(_ suffix: String) -> CommandID {
  CommandID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-\(suffix)")!)
}

private func emptyLogbookFixture(
  referenceDate: Date,
  timeZoneIdentifier: String,
  projectedLogEvents: [LogbookEntry] = [],
  canonicalLogEvents: [LogbookEntry] = []
) -> TrackerFixture {
  let base = PreviewFixture.canonical
  return TrackerFixture(
    referenceDate: referenceDate,
    timeZoneIdentifier: timeZoneIdentifier,
    libraryHome: base.libraryHome,
    enjoying: base.enjoying,
    logbook: LogbookSnapshot(
      sections: projectedLogEvents.isEmpty
        ? []
        : [
          LogbookSection(
            id: "fixture-projection",
            title: "Fixture projection",
            entries: projectedLogEvents
          )
        ],
      monthSummary: "0 entries in July",
      yearSummary: "0 entries in 2026"
    ),
    canonicalLogEvents: canonicalLogEvents
  )
}

private func utcDate(
  year: Int,
  month: Int,
  day: Int,
  hour: Int
) -> Date {
  var calendar = Calendar(identifier: .gregorian)
  calendar.locale = Locale(identifier: "en_US_POSIX")
  calendar.timeZone = TimeZone(secondsFromGMT: 0)!
  return calendar.date(
    from: DateComponents(
      year: year,
      month: month,
      day: day,
      hour: hour
    )
  )!
}

private final class TestClock: @unchecked Sendable {
  private let lock = NSLock()
  private var value: Date

  init(_ value: Date) {
    self.value = value
  }

  func read() -> Date {
    lock.lock()
    defer { lock.unlock() }
    return value
  }

  func set(_ value: Date) {
    lock.lock()
    defer { lock.unlock() }
    self.value = value
  }
}
