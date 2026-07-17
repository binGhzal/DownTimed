import DownTimedDomain
import Foundation
import Testing

@testable import DownTimedFeature

@MainActor
@Test func quickLogEditorContextFreezesCalendarTimeZoneAndTodayAtPresentation() throws {
  let instant = try #require(
    ISO8601DateFormatter().date(from: "2026-07-14T02:15:00Z")
  )
  let timeZone = try #require(TimeZoneID(rawValue: "Pacific/Honolulu"))
  let itemID = LibraryItemID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000101")!)

  let context = try #require(
    TrackerQuickLogEditorContext(
      itemID: itemID,
      civilNow: TrackerCivilNow(instant: instant, timeZone: timeZone)
    ))

  #expect(context.itemID == itemID)
  #expect(context.initialDate == instant)
  #expect(context.maximumDate > instant)
  #expect(context.timeZoneID == timeZone)
  #expect(context.calendar.identifier == .gregorian)
  #expect(context.calendar.timeZone.identifier == timeZone.rawValue)
  #expect(context.localDate(for: instant) == LocalDate(year: 2026, month: 7, day: 13))
  #expect(
    context.localDate(for: context.maximumDate)
      == LocalDate(year: 2026, month: 7, day: 13)
  )
  let nextInstant = try #require(
    context.calendar.date(byAdding: .second, value: 1, to: context.maximumDate)
  )
  #expect(context.localDate(for: nextInstant) == LocalDate(year: 2026, month: 7, day: 14))
}

@Test func occurrencePresentationNeverAddsATimeToDateOnlyLogs() throws {
  let localDate = try #require(LocalDate(year: 2026, month: 7, day: 12))
  let timeZone = try #require(TimeZoneID(rawValue: "America/Los_Angeles"))
  let instant = try #require(
    ISO8601DateFormatter().date(from: "2026-07-12T19:45:00Z")
  )

  let dateOnly = try #require(
    TrackerLogOccurrencePresentation(
      .localDate(localDate, selectedIn: timeZone)
    ))
  let legacy = try #require(TrackerLogOccurrencePresentation(.instant(instant)))

  #expect(!dateOnly.includesTime)
  #expect(dateOnly.timeZoneIdentifier == timeZone.rawValue)
  #expect(dateOnly.localDate == localDate)
  #expect(legacy.includesTime)
  #expect(legacy.instant == instant)
  #expect(legacy.localDate == nil)
}

@Test func submittingQuickLogKeepsTheChooseDatePopoverSourceMounted() {
  let itemID = LibraryItemID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000101")!)
  let action = TrackerFeatureAction.quickLog(itemID: itemID)

  let idle = TrackerQuickLogControlsPresentation(
    submission: .idle,
    action: action
  )
  let submitting = TrackerQuickLogControlsPresentation(
    submission: .submitting(action),
    action: action
  )

  #expect(idle.roles == [.logNow, .chooseDate])
  #expect(submitting.roles == [.logNow, .chooseDate, .progress])
  #expect(idle.roles.firstIndex(of: .chooseDate) == submitting.roles.firstIndex(of: .chooseDate))
}

@Test func emptyDestinationKeepsRecoveryVisibleWhenAnIssueExists() {
  #expect(
    TrackerDestinationReadyPresentation(snapshotIsEmpty: true, issue: nil)
      == .standaloneEmpty
  )
  #expect(
    TrackerDestinationReadyPresentation(snapshotIsEmpty: true, issue: .refreshFailed)
      == .listWithRecovery
  )
  #expect(
    TrackerDestinationReadyPresentation(snapshotIsEmpty: true, issue: .outcomeUnknown)
      == .listWithRecovery
  )
  #expect(
    TrackerDestinationReadyPresentation(snapshotIsEmpty: false, issue: nil)
      == .listWithRecovery
  )
}

@Test func anOpenedLocalStoreRemainsUsableDuringOnboardingDisclosure() {
  #expect(
    TrackerDestinationRootPresentation(
      phase: .onboarding,
      hasStore: true
    ) == .storeContent
  )
  #expect(
    TrackerDestinationRootPresentation(
      phase: .onboarding,
      hasStore: false
    ) == .onboardingPlaceholder
  )
}
