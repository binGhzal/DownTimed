import DownTimedDomain
import Foundation

struct StoredLogOccurrenceColumns: Equatable, Sendable {
  let occurrence: LogOccurrence
  let kindRawValue: String
  let occurredAt: Date?
  let localDateYear: Int?
  let localDateMonth: Int?
  let localDateDay: Int?
  let selectedTimeZoneIdentifier: String?

  init(_ occurrence: LogOccurrence) {
    self.occurrence = occurrence
    switch occurrence {
    case .instant(let instant):
      kindRawValue = StoredLogOccurrenceKind.instant.rawValue
      occurredAt = instant
      localDateYear = nil
      localDateMonth = nil
      localDateDay = nil
      selectedTimeZoneIdentifier = nil
    case .localDate(let date, let timeZone):
      kindRawValue = StoredLogOccurrenceKind.localDate.rawValue
      occurredAt = nil
      localDateYear = date.year
      localDateMonth = date.month
      localDateDay = date.day
      selectedTimeZoneIdentifier = timeZone.rawValue
    }
  }

  init(
    kindRawValue: String?,
    occurredAt: Date?,
    localDateYear: Int?,
    localDateMonth: Int?,
    localDateDay: Int?,
    selectedTimeZoneIdentifier: String?
  ) throws {
    switch kindRawValue.flatMap(StoredLogOccurrenceKind.init(rawValue:)) {
    case .instant:
      guard let occurredAt,
        occurredAt.timeIntervalSinceReferenceDate.isFinite,
        localDateYear == nil,
        localDateMonth == nil,
        localDateDay == nil,
        selectedTimeZoneIdentifier == nil
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      self.init(.instant(occurredAt))
    case .localDate:
      guard occurredAt == nil,
        let localDateYear,
        let localDateMonth,
        let localDateDay,
        let date = LocalDate(
          year: localDateYear,
          month: localDateMonth,
          day: localDateDay
        ),
        let selectedTimeZoneIdentifier,
        let timeZone = TimeZoneID(rawValue: selectedTimeZoneIdentifier)
      else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
      self.init(.localDate(date, selectedIn: timeZone))
    case nil:
      throw SwiftDataTrackerStoreError.corruptStore
    }
  }

}

extension TrackerSchemaV3.LogEvent {
  convenience init(
    id: UUID,
    itemID: UUID,
    title: String,
    eventDescription: String,
    kindRawValue: String,
    assetName: String,
    occurrence: LogOccurrence,
    source: TrackerCommandSource,
    recordedAt: Date
  ) {
    let columns = StoredLogOccurrenceColumns(occurrence)
    self.init(
      id: id,
      itemID: itemID,
      title: title,
      eventDescription: eventDescription,
      kindRawValue: kindRawValue,
      assetName: assetName,
      occurrenceKindRawValue: columns.kindRawValue,
      occurredAt: columns.occurredAt,
      localDateYear: columns.localDateYear,
      localDateMonth: columns.localDateMonth,
      localDateDay: columns.localDateDay,
      selectedTimeZoneIdentifier: columns.selectedTimeZoneIdentifier,
      sourceRawValue: source.rawValue,
      recordedAt: recordedAt
    )
  }

  func decodedOccurrence() throws -> LogOccurrence {
    try StoredLogOccurrenceColumns(
      kindRawValue: occurrenceKindRawValue,
      occurredAt: occurredAt,
      localDateYear: localDateYear,
      localDateMonth: localDateMonth,
      localDateDay: localDateDay,
      selectedTimeZoneIdentifier: selectedTimeZoneIdentifier
    ).occurrence
  }
}

extension TrackerSchemaV3.Operation {
  func decodedQuickLogOccurrence() throws -> LogOccurrence {
    try StoredLogOccurrenceColumns(
      kindRawValue: commandOccurrenceKindRawValue,
      occurredAt: commandOccurredAt,
      localDateYear: commandLocalDateYear,
      localDateMonth: commandLocalDateMonth,
      localDateDay: commandLocalDateDay,
      selectedTimeZoneIdentifier: commandSelectedTimeZoneIdentifier
    ).occurrence
  }
}
