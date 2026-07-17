import DownTimedApplication
import DownTimedDomain
import Foundation
import SwiftData
import Testing

@testable import DownTimedStore

@Suite(.serialized)
struct QuickLogLocalDatePersistenceTests {
  @Test func v2MigrationPreservesLegacyInstantOperationsAndReceiptWithoutTimezoneGuessing()
    async throws
  {
    let location = try QuickLogV3StoreLocation()
    defer { location.remove() }
    let capturedAt = Date(timeIntervalSince1970: 1_784_020_000.125)
    let occurredAt = capturedAt.addingTimeInterval(42.5)
    let recordedAt = capturedAt.addingTimeInterval(80.75)
    let captureID = quickLogV3CommandID("0000000020A1")
    let quickLogID = quickLogV3CommandID("0000000020A2")
    let failedQuickLogID = quickLogV3CommandID("0000000020A3")
    let missingItemID = LibraryItemID(
      rawValue: quickLogV3CommandID("0000000020A4").rawValue
    )
    let failedOccurredAt = occurredAt.addingTimeInterval(7.25)
    let failedRecordedAt = recordedAt.addingTimeInterval(9.5)
    try location.writeLegacyV2QuickLogGraph(
      captureID: captureID,
      quickLogID: quickLogID,
      failedQuickLogID: failedQuickLogID,
      missingItemID: missingItemID,
      capturedAt: capturedAt,
      occurredAt: occurredAt,
      recordedAt: recordedAt,
      failedOccurredAt: failedOccurredAt,
      failedRecordedAt: failedRecordedAt
    )

    let command = QuickLogCommand(
      id: quickLogID,
      itemID: LibraryItemID(rawValue: captureID.rawValue),
      legacyOccurredAt: occurredAt,
      source: .app
    )
    let store = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: recordedAt.addingTimeInterval(1))
    )
    let entry = try #require(
      try await store.logEventDetail(id: LogEventID(rawValue: quickLogID.rawValue))
    )
    let receipt = try await store.quickLog(command)

    #expect(entry.id.rawValue == quickLogID.rawValue)
    #expect(entry.itemID.rawValue == captureID.rawValue)
    #expect(entry.occurrence == .instant(occurredAt))
    #expect(entry.recordedAt == recordedAt)
    #expect(receipt.command == command)
    #expect(receipt.logEventID.rawValue == quickLogID.rawValue)
    #expect(receipt.committedAt == recordedAt)
    let failedCommand = QuickLogCommand(
      id: failedQuickLogID,
      itemID: missingItemID,
      legacyOccurredAt: failedOccurredAt,
      source: .app
    )
    await #expect(throws: TrackerCommandError.itemNotFound(missingItemID)) {
      try await store.quickLog(failedCommand)
    }
    #expect(
      try await store.persistenceRowCounts()
        == TrackerStoreRowCounts(libraryItems: 1, sessions: 0, logEvents: 1, operations: 3)
    )

    var context = try location.currentModelContext()
    var event = try #require(try context.fetch(FetchDescriptor<StoredLogEvent>()).first)
    var operation = try #require(
      try context.fetch(FetchDescriptor<StoredOperation>()).first {
        $0.id == quickLogID.rawValue
      }
    )
    #expect(event.occurrenceKindRawValue == StoredLogOccurrenceKind.instant.rawValue)
    #expect(event.occurredAt == occurredAt)
    #expect(event.localDateYear == nil)
    #expect(event.localDateMonth == nil)
    #expect(event.localDateDay == nil)
    #expect(event.selectedTimeZoneIdentifier == nil)
    #expect(event.sourceRawValue == TrackerCommandSource.app.rawValue)
    #expect(operation.envelopeVersion == 1)
    #expect(
      operation.commandOccurrenceKindRawValue == StoredLogOccurrenceKind.instant.rawValue
    )
    #expect(operation.commandOccurredAt == occurredAt)
    #expect(operation.commandLocalDateYear == nil)
    #expect(operation.commandLocalDateMonth == nil)
    #expect(operation.commandLocalDateDay == nil)
    #expect(operation.commandSelectedTimeZoneIdentifier == nil)
    #expect(operation.commandSourceRawValue == TrackerCommandSource.app.rawValue)
    let failedOperation = try #require(
      try context.fetch(FetchDescriptor<StoredOperation>()).first {
        $0.id == failedQuickLogID.rawValue
      }
    )
    #expect(failedOperation.envelopeVersion == 1)
    #expect(
      failedOperation.commandOccurrenceKindRawValue == StoredLogOccurrenceKind.instant.rawValue
    )
    #expect(failedOperation.commandOccurredAt == failedOccurredAt)
    #expect(failedOperation.commandLocalDateYear == nil)
    #expect(failedOperation.commandLocalDateMonth == nil)
    #expect(failedOperation.commandLocalDateDay == nil)
    #expect(failedOperation.commandSelectedTimeZoneIdentifier == nil)
    #expect(failedOperation.commandSourceRawValue == TrackerCommandSource.app.rawValue)
    #expect(failedOperation.failureKindRawValue == StoredFailureKind.itemNotFound.rawValue)
    #expect(failedOperation.failureItemID == missingItemID.rawValue)
    #expect(failedOperation.receiptCommittedAt == failedRecordedAt)

    let reopened = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: recordedAt.addingTimeInterval(2))
    )
    #expect(try await reopened.quickLog(command) == receipt)
    await #expect(throws: TrackerCommandError.itemNotFound(missingItemID)) {
      try await reopened.quickLog(failedCommand)
    }
    #expect(
      try await reopened.persistenceRowCounts()
        == TrackerStoreRowCounts(libraryItems: 1, sessions: 0, logEvents: 1, operations: 3)
    )
    context = try location.currentModelContext()
    event = try #require(try context.fetch(FetchDescriptor<StoredLogEvent>()).first)
    operation = try #require(
      try context.fetch(FetchDescriptor<StoredOperation>()).first {
        $0.id == quickLogID.rawValue
      }
    )
    #expect(event.occurredAt == occurredAt)
    #expect(operation.commandOccurredAt == occurredAt)
  }

  @Test func localDateQuickLogPersistsClosedShapesWithoutASurrogateInstant() async throws {
    let location = try QuickLogV3StoreLocation()
    defer { location.remove() }
    let committedAt = Date(timeIntervalSince1970: 1_784_022_400)
    let selectedDate = try #require(LocalDate(year: 2026, month: 7, day: 13))
    let selectedTimeZone = try #require(TimeZoneID(rawValue: "Asia/Dubai"))

    let store = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: committedAt)
    )
    let itemID = try await store.capture(
      CaptureItemCommand(
        id: quickLogV3CommandID("000000002001"),
        title: "A Date Without Midnight",
        kind: .movie
      )
    ).itemID
    let command = QuickLogCommand(
      id: quickLogV3CommandID("000000002002"),
      itemID: itemID,
      occurredOn: selectedDate,
      selectedIn: selectedTimeZone,
      source: .app
    )

    let receipt = try await store.quickLog(command)
    let entry = try #require(try await store.logEventDetail(id: receipt.logEventID))
    #expect(entry.occurrence == .localDate(selectedDate, selectedIn: selectedTimeZone))
    #expect(entry.recordedAt == committedAt)
    do {
      let context = try location.currentModelContext()
      let event = try #require(
        try context.fetch(FetchDescriptor<StoredLogEvent>()).first {
          $0.id == receipt.logEventID.rawValue
        }
      )
      let operation = try #require(
        try context.fetch(FetchDescriptor<StoredOperation>()).first {
          $0.id == command.id.rawValue
        }
      )

      #expect(event.occurrenceKindRawValue == StoredLogOccurrenceKind.localDate.rawValue)
      #expect(event.occurredAt == nil)
      #expect(event.localDateYear == selectedDate.year)
      #expect(event.localDateMonth == selectedDate.month)
      #expect(event.localDateDay == selectedDate.day)
      #expect(event.selectedTimeZoneIdentifier == selectedTimeZone.rawValue)
      #expect(event.sourceRawValue == TrackerCommandSource.app.rawValue)
      #expect(operation.envelopeVersion == 3)
      #expect(
        operation.commandOccurrenceKindRawValue == StoredLogOccurrenceKind.localDate.rawValue
      )
      #expect(operation.commandOccurredAt == nil)
      #expect(operation.commandLocalDateYear == selectedDate.year)
      #expect(operation.commandLocalDateMonth == selectedDate.month)
      #expect(operation.commandLocalDateDay == selectedDate.day)
      #expect(operation.commandSelectedTimeZoneIdentifier == selectedTimeZone.rawValue)
      #expect(operation.commandSourceRawValue == TrackerCommandSource.app.rawValue)
    }

    let reopened = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: committedAt.addingTimeInterval(86_400))
    )
    #expect(try await reopened.quickLog(command) == receipt)
    await #expect(throws: TrackerCommandError.idempotencyConflict(command.id)) {
      try await reopened.quickLog(
        QuickLogCommand(
          id: command.id,
          itemID: itemID,
          occurredOn: try #require(LocalDate(year: 2026, month: 7, day: 12)),
          selectedIn: selectedTimeZone,
          source: .app
        )
      )
    }
    await #expect(throws: TrackerCommandError.idempotencyConflict(command.id)) {
      try await reopened.quickLog(
        QuickLogCommand(
          id: command.id,
          itemID: itemID,
          occurredOn: selectedDate,
          selectedIn: try #require(TimeZoneID(rawValue: "Europe/London")),
          source: .app
        )
      )
    }
    #expect(
      try await reopened.persistenceRowCounts()
        == TrackerStoreRowCounts(libraryItems: 1, sessions: 0, logEvents: 1, operations: 2)
    )
  }

  @Test func nonFiniteLegacyInstantIsRejectedWithoutPoisoningTheStore() async throws {
    let location = try QuickLogV3StoreLocation()
    defer { location.remove() }
    let committedAt = Date(timeIntervalSince1970: 1_784_022_400)
    let captureID = quickLogV3CommandID("0000000020F1")
    let invalidCommands = [
      (quickLogV3CommandID("0000000020F2"), Double.infinity),
      (quickLogV3CommandID("0000000020F3"), -Double.infinity),
      (quickLogV3CommandID("0000000020F4"), Double.nan),
    ].map { commandID, interval in
      QuickLogCommand(
        id: commandID,
        itemID: LibraryItemID(rawValue: captureID.rawValue),
        legacyOccurredAt: Date(timeIntervalSinceReferenceDate: interval),
        source: .app
      )
    }

    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: committedAt)
      )
      _ = try await store.capture(
        CaptureItemCommand(id: captureID, title: "Finite Only", kind: .book)
      )

      for command in invalidCommands {
        await #expect(throws: TrackerCommandError.nonFiniteTimestamp(command.id)) {
          try await store.quickLog(command)
        }
      }
      #expect(
        try await store.persistenceRowCounts()
          == TrackerStoreRowCounts(libraryItems: 1, sessions: 0, logEvents: 0, operations: 1)
      )
      #expect(try await store.logbook().sections.isEmpty)
    }

    let reopened = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: committedAt.addingTimeInterval(1))
    )
    #expect(try await reopened.logbook().sections.isEmpty)
    #expect(
      try await reopened.persistenceRowCounts()
        == TrackerStoreRowCounts(libraryItems: 1, sessions: 0, logEvents: 0, operations: 1)
    )
  }

  @Test func persistedNonFiniteLegacyInstantFailsClosedOnReopen() async throws {
    let location = try QuickLogV3StoreLocation()
    defer { location.remove() }
    let committedAt = Date(timeIntervalSince1970: 1_784_022_450)
    let captureID = quickLogV3CommandID("0000000020F5")
    let quickLogID = quickLogV3CommandID("0000000020F6")

    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: committedAt)
      )
      let itemID = try await store.capture(
        CaptureItemCommand(id: captureID, title: "Persisted Finite Instant", kind: .movie)
      ).itemID
      _ = try await store.quickLog(
        QuickLogCommand(
          id: quickLogID,
          itemID: itemID,
          legacyOccurredAt: committedAt,
          source: .app
        )
      )
    }

    do {
      let context = try location.currentModelContext()
      let event = try #require(
        try context.fetch(FetchDescriptor<StoredLogEvent>()).first {
          $0.id == quickLogID.rawValue
        }
      )
      let operation = try #require(
        try context.fetch(FetchDescriptor<StoredOperation>()).first {
          $0.id == quickLogID.rawValue
        }
      )
      let nonFinite = Date(timeIntervalSinceReferenceDate: .infinity)
      event.occurredAt = nonFinite
      operation.commandOccurredAt = nonFinite
      try context.save()
    }

    await #expect(throws: SwiftDataTrackerStoreError.corruptStore) {
      _ = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: committedAt.addingTimeInterval(1))
      )
    }
  }

  @Test func futureDateFailureIsReservedBeforeItemLookupAndReplaysItsOriginalBoundary()
    async throws
  {
    let location = try QuickLogV3StoreLocation()
    defer { location.remove() }
    let dubai = try #require(TimeZone(identifier: "Asia/Dubai"))
    let selectedTimeZone = try #require(TimeZoneID(rawValue: dubai.identifier))
    let firstAttempt = try quickLogV3Instant(
      year: 2026,
      month: 7,
      day: 14,
      hour: 18,
      timeZone: dubai
    )
    let futureDate = try #require(LocalDate(year: 2026, month: 7, day: 15))
    let latestAllowed = try #require(LocalDate(year: 2026, month: 7, day: 14))
    let captureID = quickLogV3CommandID("000000002011")
    let itemID = LibraryItemID(rawValue: captureID.rawValue)
    let command = QuickLogCommand(
      id: quickLogV3CommandID("000000002012"),
      itemID: itemID,
      occurredOn: futureDate,
      selectedIn: selectedTimeZone,
      source: .app
    )

    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: firstAttempt)
      )
      await #expect(
        throws: TrackerCommandError.futureQuickLogDate(
          selected: futureDate,
          latestAllowed: latestAllowed
        )
      ) {
        try await store.quickLog(command)
      }
      _ = try await store.capture(
        CaptureItemCommand(id: captureID, title: "Appeared Later", kind: .book)
      )
      #expect(
        try await store.persistenceRowCounts()
          == TrackerStoreRowCounts(libraryItems: 1, sessions: 0, logEvents: 0, operations: 2)
      )
    }

    let later = try quickLogV3Instant(
      year: 2026,
      month: 7,
      day: 16,
      hour: 18,
      timeZone: dubai
    )
    let reopened = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: later)
    )
    await #expect(
      throws: TrackerCommandError.futureQuickLogDate(
        selected: futureDate,
        latestAllowed: latestAllowed
      )
    ) {
      try await reopened.quickLog(command)
    }
    await #expect(throws: TrackerCommandError.idempotencyConflict(command.id)) {
      try await reopened.quickLog(
        QuickLogCommand(
          id: command.id,
          itemID: itemID,
          occurredOn: latestAllowed,
          selectedIn: selectedTimeZone,
          source: .app
        )
      )
    }
    let london = try #require(TimeZoneID(rawValue: "Europe/London"))
    await #expect(throws: TrackerCommandError.idempotencyConflict(command.id)) {
      try await reopened.quickLog(
        QuickLogCommand(
          id: command.id,
          itemID: itemID,
          occurredOn: futureDate,
          selectedIn: london,
          source: .app
        )
      )
    }

    let context = try location.currentModelContext()
    let operation = try #require(
      try context.fetch(FetchDescriptor<StoredOperation>()).first {
        $0.id == command.id.rawValue
      }
    )
    #expect(operation.failureKindRawValue == StoredFailureKind.futureQuickLogDate.rawValue)
    #expect(operation.failureLatestAllowedYear == latestAllowed.year)
    #expect(operation.failureLatestAllowedMonth == latestAllowed.month)
    #expect(operation.failureLatestAllowedDay == latestAllowed.day)
    #expect(try context.fetch(FetchDescriptor<StoredLogEvent>()).isEmpty)
  }

  @Test func mixedOccurrencesKeepDateOnlyDayAndProjectLegacyInstantInQueryTimezone()
    async throws
  {
    let location = try QuickLogV3StoreLocation()
    defer { location.remove() }
    let utc = try #require(TimeZone(identifier: "UTC"))
    let losAngeles = try #require(TimeZone(identifier: "America/Los_Angeles"))
    let dubai = try #require(TimeZone(identifier: "Asia/Dubai"))
    let selectedDubai = try #require(TimeZoneID(rawValue: dubai.identifier))
    let localDate = try #require(LocalDate(year: 2026, month: 7, day: 14))
    let capturedAt = try quickLogV3Instant(
      year: 2026,
      month: 7,
      day: 14,
      hour: 18,
      timeZone: utc
    )
    let legacyRecordedAt = try quickLogV3Instant(
      year: 2026,
      month: 7,
      day: 14,
      hour: 22,
      timeZone: utc
    )
    let localRecordedAt = try quickLogV3Instant(
      year: 2026,
      month: 7,
      day: 14,
      hour: 23,
      timeZone: utc
    )
    let legacyInstant = try quickLogV3Instant(
      year: 2026,
      month: 7,
      day: 15,
      hour: 0,
      minute: 30,
      timeZone: utc
    )
    let captureID = quickLogV3CommandID("000000002021")
    let legacyID = quickLogV3CommandID("000000002022")
    let localID = quickLogV3CommandID("000000002023")
    let itemID: LibraryItemID

    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: capturedAt)
      )
      itemID = try await store.capture(
        CaptureItemCommand(id: captureID, title: "Across Calendar Edges", kind: .movie)
      ).itemID
    }
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: legacyRecordedAt)
      )
      _ = try await store.quickLog(
        QuickLogCommand(
          id: legacyID,
          itemID: itemID,
          legacyOccurredAt: legacyInstant,
          source: .app
        )
      )
    }
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: localRecordedAt)
      )
      _ = try await store.quickLog(
        QuickLogCommand(
          id: localID,
          itemID: itemID,
          occurredOn: localDate,
          selectedIn: selectedDubai,
          source: .app
        )
      )
    }

    let losAngelesReference = try quickLogV3Instant(
      year: 2026,
      month: 7,
      day: 14,
      hour: 12,
      timeZone: losAngeles
    )
    let losAngelesStore = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(
        now: losAngelesReference,
        timeZone: losAngeles
      )
    )
    let losAngelesLogbook = try await losAngelesStore.logbook()
    #expect(losAngelesLogbook.sections.map(\.id) == ["2026-07-14"])
    #expect(
      losAngelesLogbook.sections.first?.entries.map(\.id)
        == [
          LogEventID(rawValue: legacyID.rawValue),
          LogEventID(rawValue: localID.rawValue),
        ]
    )
    #expect(losAngelesLogbook.monthSummary == "2 entries in July")
    #expect(losAngelesLogbook.yearSummary == "2 entries in 2026")

    let dubaiReference = try quickLogV3Instant(
      year: 2026,
      month: 7,
      day: 15,
      hour: 12,
      timeZone: dubai
    )
    let dubaiStore = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: dubaiReference, timeZone: dubai)
    )
    let dubaiLogbook = try await dubaiStore.logbook()
    #expect(dubaiLogbook.sections.map(\.id) == ["2026-07-15", "2026-07-14"])
    #expect(dubaiLogbook.sections[0].entries.map(\.id) == [LogEventID(rawValue: legacyID.rawValue)])
    #expect(dubaiLogbook.sections[1].entries.map(\.id) == [LogEventID(rawValue: localID.rawValue)])
  }

  @Test func localDateRollbackAndLostResponsePreserveAtomicIdempotency() async throws {
    let location = try QuickLogV3StoreLocation()
    defer { location.remove() }
    let now = Date(timeIntervalSince1970: 1_784_022_400)
    let selectedDate = try #require(LocalDate(year: 2026, month: 7, day: 13))
    let selectedTimeZone = try #require(TimeZoneID(rawValue: "Asia/Dubai"))
    let itemID: LibraryItemID
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: now)
      )
      itemID = try await store.capture(
        CaptureItemCommand(
          id: quickLogV3CommandID("000000002031"),
          title: "Atomic Calendar Day",
          kind: .book
        )
      ).itemID
    }

    let rolledBackCommand = QuickLogCommand(
      id: quickLogV3CommandID("000000002032"),
      itemID: itemID,
      occurredOn: selectedDate,
      selectedIn: selectedTimeZone,
      source: .app
    )
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.faultingConfiguration(
          now: now.addingTimeInterval(1),
          point: .insideTransaction,
          commandID: rolledBackCommand.id
        )
      )
      await #expect(throws: SwiftDataTrackerStoreError.writeFailed) {
        try await store.quickLog(rolledBackCommand)
      }
    }

    let afterRollback = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: now.addingTimeInterval(2))
    )
    #expect(
      try await afterRollback.persistenceRowCounts()
        == TrackerStoreRowCounts(libraryItems: 1, sessions: 0, logEvents: 0, operations: 1)
    )
    let recoveredReceipt = try await afterRollback.quickLog(rolledBackCommand)
    #expect(recoveredReceipt.committedAt == now.addingTimeInterval(2))

    let lostResponseCommand = QuickLogCommand(
      id: quickLogV3CommandID("000000002033"),
      itemID: itemID,
      occurredOn: selectedDate,
      selectedIn: selectedTimeZone,
      source: .app
    )
    do {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.faultingConfiguration(
          now: now.addingTimeInterval(3),
          point: .afterTransaction,
          commandID: lostResponseCommand.id
        )
      )
      await #expect(throws: SwiftDataTrackerStoreError.writeFailed) {
        try await store.quickLog(lostResponseCommand)
      }
    }

    let reopened = try await SwiftDataTrackerStore.open(
      configuration: location.configuration(now: now.addingTimeInterval(100))
    )
    let replayedReceipt = try await reopened.quickLog(lostResponseCommand)
    #expect(replayedReceipt.command == lostResponseCommand)
    #expect(replayedReceipt.committedAt == now.addingTimeInterval(3))
    #expect(
      try await reopened.logEventDetail(id: replayedReceipt.logEventID)?.occurrence
        == .localDate(selectedDate, selectedIn: selectedTimeZone)
    )
    #expect(
      try await reopened.persistenceRowCounts()
        == TrackerStoreRowCounts(libraryItems: 1, sessions: 0, logEvents: 2, operations: 3)
    )
  }

  @Test(arguments: QuickLogLocalDateCorruption.allCases)
  func corruptLocalDateShapesFailClosedWithoutReset(
    corruption: QuickLogLocalDateCorruption
  ) async throws {
    let location = try QuickLogV3StoreLocation()
    defer { location.remove() }
    let now = Date(timeIntervalSince1970: 1_784_022_400)
    let selectedDate = try #require(LocalDate(year: 2026, month: 7, day: 13))
    let selectedTimeZone = try #require(TimeZoneID(rawValue: "Asia/Dubai"))
    let commandID = quickLogV3CommandID("000000002042")

    if corruption == .futureBoundaryPartial {
      let futureDate = try #require(LocalDate(year: 2026, month: 7, day: 15))
      let command = QuickLogCommand(
        id: commandID,
        itemID: LibraryItemID(rawValue: quickLogV3CommandID("000000002041").rawValue),
        occurredOn: futureDate,
        selectedIn: selectedTimeZone,
        source: .app
      )
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: now)
      )
      await #expect(
        throws: TrackerCommandError.futureQuickLogDate(
          selected: futureDate,
          latestAllowed: try #require(LocalDate(year: 2026, month: 7, day: 14))
        )
      ) {
        try await store.quickLog(command)
      }
    } else {
      let store = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: now)
      )
      let itemID = try await store.capture(
        CaptureItemCommand(
          id: quickLogV3CommandID("000000002041"),
          title: "Closed Occurrence Shape",
          kind: .movie
        )
      ).itemID
      _ = try await store.quickLog(
        QuickLogCommand(
          id: commandID,
          itemID: itemID,
          occurredOn: selectedDate,
          selectedIn: selectedTimeZone,
          source: .app
        )
      )
    }

    do {
      let context = try location.currentModelContext()
      let event = try context.fetch(FetchDescriptor<StoredLogEvent>()).first
      let operation = try #require(
        try context.fetch(FetchDescriptor<StoredOperation>()).first {
          $0.id == commandID.rawValue
        }
      )
      switch corruption {
      case .eventMixedOccurrence:
        try #require(event).occurredAt = now
      case .eventPartialOccurrence:
        try #require(event).localDateDay = nil
      case .eventUnknownOccurrenceKind:
        try #require(event).occurrenceKindRawValue = "unsupported"
      case .eventInvalidTimeZone:
        try #require(event).selectedTimeZoneIdentifier = "Mars/Olympus_Mons"
      case .operationMixedOccurrence:
        operation.commandOccurredAt = now
      case .operationPartialOccurrence:
        operation.commandLocalDateDay = nil
      case .operationUnknownOccurrenceKind:
        operation.commandOccurrenceKindRawValue = "unsupported"
      case .operationInvalidTimeZone:
        operation.commandSelectedTimeZoneIdentifier = "Mars/Olympus_Mons"
      case .operationInvalidSource:
        operation.commandSourceRawValue = "unknown-source"
      case .eventOperationDayMismatch:
        operation.commandLocalDateDay = 12
      case .eventOperationTimeZoneMismatch:
        operation.commandSelectedTimeZoneIdentifier = "Europe/London"
      case .failureOperationWithLogEvent:
        operation.outcomeKindRawValue = StoredOutcomeKind.failure.rawValue
        operation.failureKindRawValue = StoredFailureKind.futureQuickLogDate.rawValue
        operation.failureLatestAllowedYear = 2026
        operation.failureLatestAllowedMonth = 7
        operation.failureLatestAllowedDay = 12
        operation.receiptItemID = nil
        operation.receiptLogEventID = nil
      case .orphanLogEvent:
        context.delete(operation)
      case .futureBoundaryPartial:
        operation.failureLatestAllowedDay = nil
      }
      try context.save()
    }

    await #expect(throws: SwiftDataTrackerStoreError.corruptStore) {
      _ = try await SwiftDataTrackerStore.open(
        configuration: location.configuration(now: now.addingTimeInterval(86_400))
      )
    }

    let context = try location.currentModelContext()
    let eventCount = try context.fetchCount(FetchDescriptor<StoredLogEvent>())
    let operationCount = try context.fetchCount(FetchDescriptor<StoredOperation>())
    if corruption == .futureBoundaryPartial {
      #expect(eventCount == 0)
      #expect(operationCount == 1)
      #expect(
        try context.fetch(FetchDescriptor<StoredOperation>()).first?
          .failureLatestAllowedDay == nil
      )
    } else {
      #expect(eventCount == 1)
      #expect(operationCount == (corruption == .orphanLogEvent ? 1 : 2))
    }
  }
}

private final class QuickLogV3StoreLocation {
  let directory: URL
  let storeURL: URL

  init() throws {
    directory = URL(filePath: "/private/tmp", directoryHint: .isDirectory)
      .appending(
        path: "DownTimedQuickLogV3StoreTests-\(UUID().uuidString)",
        directoryHint: .isDirectory
      )
    storeURL = directory.appending(path: "DownTimed.store")
    try FileManager.default.createDirectory(
      at: directory,
      withIntermediateDirectories: true
    )
  }

  func configuration(
    now: Date,
    timeZone: TimeZone = TimeZone(secondsFromGMT: 0)!,
    projectionLimit: Int = 500
  ) -> SwiftDataTrackerStoreConfiguration {
    SwiftDataTrackerStoreConfiguration(
      storage: .file(storeURL),
      timeZone: timeZone,
      projectionLimit: projectionLimit,
      now: { now }
    )
  }

  func faultingConfiguration(
    now: Date,
    point: TrackerStoreFaultPoint,
    commandID: CommandID
  ) -> SwiftDataTrackerStoreConfiguration {
    SwiftDataTrackerStoreConfiguration(
      storage: .file(storeURL),
      timeZone: TimeZone(secondsFromGMT: 0)!,
      now: { now },
      faultInjector: { observedPoint, observedCommandID in
        guard observedPoint == point,
          observedCommandID == commandID.rawValue
        else {
          return
        }
        throw QuickLogV3InjectedStoreFault()
      }
    )
  }

  func currentModelContext() throws -> ModelContext {
    let schema = Schema(versionedSchema: TrackerSchemaV3.self)
    let modelConfiguration = configuration(now: .distantPast)
      .makeModelConfiguration(schema: schema)
    let container = try ModelContainer(
      for: schema,
      migrationPlan: TrackerMigrationPlan.self,
      configurations: [modelConfiguration]
    )
    let context = ModelContext(container)
    context.autosaveEnabled = false
    return context
  }

  func writeLegacyV2QuickLogGraph(
    captureID: CommandID,
    quickLogID: CommandID,
    failedQuickLogID: CommandID,
    missingItemID: LibraryItemID,
    capturedAt: Date,
    occurredAt: Date,
    recordedAt: Date,
    failedOccurredAt: Date,
    failedRecordedAt: Date
  ) throws {
    let schema = Schema(versionedSchema: TrackerSchemaV2.self)
    let configuration = ModelConfiguration(
      "DownTimedLocal",
      schema: schema,
      url: storeURL,
      allowsSave: true,
      cloudKitDatabase: .none
    )
    let container = try ModelContainer(
      for: schema,
      configurations: [configuration]
    )
    let context = ModelContext(container)
    context.autosaveEnabled = false
    context.insert(
      TrackerSchemaV2.LibraryItem(
        id: captureID.rawValue,
        title: "Legacy Exact Instant",
        kindRawValue: ContentKind.movie.rawValue,
        trackingLifecycleRevision: 0,
        createdAt: capturedAt,
        updatedAt: capturedAt
      )
    )
    context.insert(
      TrackerSchemaV2.Operation(
        id: captureID.rawValue,
        commandKindRawValue: StoredCommandKind.capture.rawValue,
        commandTitle: "Legacy Exact Instant",
        commandContentKindRawValue: ContentKind.movie.rawValue,
        outcomeKindRawValue: StoredOutcomeKind.success.rawValue,
        receiptItemID: captureID.rawValue,
        receiptCommittedAt: capturedAt
      )
    )
    context.insert(
      TrackerSchemaV2.LogEvent(
        id: quickLogID.rawValue,
        itemID: captureID.rawValue,
        title: "Legacy Exact Instant",
        eventDescription: "Quick Log",
        kindRawValue: ContentKind.movie.rawValue,
        assetName: "captured-movie",
        occurredAt: occurredAt,
        recordedAt: recordedAt
      )
    )
    context.insert(
      TrackerSchemaV2.Operation(
        id: quickLogID.rawValue,
        commandKindRawValue: StoredCommandKind.quickLog.rawValue,
        commandItemID: captureID.rawValue,
        commandOccurredAt: occurredAt,
        outcomeKindRawValue: StoredOutcomeKind.success.rawValue,
        receiptItemID: captureID.rawValue,
        receiptLogEventID: quickLogID.rawValue,
        receiptCommittedAt: recordedAt
      )
    )
    context.insert(
      TrackerSchemaV2.Operation(
        id: failedQuickLogID.rawValue,
        commandKindRawValue: StoredCommandKind.quickLog.rawValue,
        commandItemID: missingItemID.rawValue,
        commandOccurredAt: failedOccurredAt,
        outcomeKindRawValue: StoredOutcomeKind.failure.rawValue,
        failureKindRawValue: StoredFailureKind.itemNotFound.rawValue,
        failureItemID: missingItemID.rawValue,
        receiptCommittedAt: failedRecordedAt
      )
    )
    try context.save()
  }

  func remove() {
    try? FileManager.default.removeItem(at: directory)
  }
}

private struct QuickLogV3InjectedStoreFault: Error {}

enum QuickLogLocalDateCorruption: CaseIterable, Sendable {
  case eventMixedOccurrence
  case eventPartialOccurrence
  case eventUnknownOccurrenceKind
  case eventInvalidTimeZone
  case operationMixedOccurrence
  case operationPartialOccurrence
  case operationUnknownOccurrenceKind
  case operationInvalidTimeZone
  case operationInvalidSource
  case eventOperationDayMismatch
  case eventOperationTimeZoneMismatch
  case failureOperationWithLogEvent
  case orphanLogEvent
  case futureBoundaryPartial
}

private func quickLogV3CommandID(_ suffix: String) -> CommandID {
  CommandID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-\(suffix)")!)
}

private func quickLogV3Instant(
  year: Int,
  month: Int,
  day: Int,
  hour: Int,
  minute: Int = 0,
  timeZone: TimeZone
) throws -> Date {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = timeZone
  return try #require(
    calendar.date(
      from: DateComponents(
        year: year,
        month: month,
        day: day,
        hour: hour,
        minute: minute
      )
    )
  )
}
