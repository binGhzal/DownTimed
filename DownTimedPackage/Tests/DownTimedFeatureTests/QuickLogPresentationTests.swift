import DownTimedDomain
import Foundation
import SwiftUI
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
  #expect(dateOnly.preferredTimeZone?.identifier == timeZone.rawValue)
  #expect(legacy.includesTime)
  #expect(legacy.date == instant)
  #expect(legacy.preferredTimeZone == nil)
}

@Test func occurrencePresentationProvidesStructuredLocaleAwareFormatting() throws {
  let localDate = try #require(LocalDate(year: 2026, month: 7, day: 12))
  let selectedTimeZone = try #require(TimeZoneID(rawValue: "America/Los_Angeles"))
  let defaultTimeZone = try #require(TimeZone(identifier: "UTC"))
  let instant = try #require(
    ISO8601DateFormatter().date(from: "2026-07-12T19:45:00Z")
  )
  let locale = Locale(identifier: "en_US")
  var environmentCalendar = Calendar(identifier: .buddhist)
  environmentCalendar.timeZone = defaultTimeZone

  let dateOnly = try #require(
    TrackerLogOccurrencePresentation(
      .localDate(localDate, selectedIn: selectedTimeZone)
    ))
  let legacy = try #require(TrackerLogOccurrencePresentation(.instant(instant)))

  let dateOnlyStyle = dateOnly.formatStyle(
    detailed: false,
    locale: locale,
    environmentCalendar: environmentCalendar,
    environmentTimeZone: defaultTimeZone
  )
  let detailedDateOnlyStyle = dateOnly.formatStyle(
    detailed: true,
    locale: locale,
    environmentCalendar: environmentCalendar,
    environmentTimeZone: defaultTimeZone
  )
  let legacyStyle = legacy.formatStyle(
    detailed: false,
    locale: locale,
    environmentCalendar: environmentCalendar,
    environmentTimeZone: defaultTimeZone
  )
  let detailedLegacyStyle = legacy.formatStyle(
    detailed: true,
    locale: locale,
    environmentCalendar: environmentCalendar,
    environmentTimeZone: defaultTimeZone
  )

  #expect(dateOnly.preferredTimeZone?.identifier == selectedTimeZone.rawValue)
  #expect(dateOnlyStyle.locale == locale)
  #expect(dateOnlyStyle.calendar.identifier == .gregorian)
  #expect(dateOnlyStyle.timeZone.identifier == selectedTimeZone.rawValue)
  #expect(dateOnly.date.formatted(dateOnlyStyle) == "Jul 12, 2026")
  #expect(dateOnly.date.formatted(detailedDateOnlyStyle) == "July 12, 2026")

  #expect(legacy.preferredTimeZone == nil)
  #expect(legacyStyle.locale == locale)
  #expect(legacyStyle.calendar.identifier == .buddhist)
  #expect(legacyStyle.timeZone == defaultTimeZone)
  #expect(legacy.date.formatted(legacyStyle).contains("7:45"))
  #expect(legacy.date.formatted(detailedLegacyStyle).contains("7:45"))
}

@MainActor
@Test func dateOnlyOccurrenceRenderingIgnoresEnvironmentCalendarAndTimeZone() throws {
  let localDate = try #require(LocalDate(year: 2026, month: 7, day: 12))
  let selectedTimeZone = try #require(TimeZoneID(rawValue: "America/Los_Angeles"))
  let occurrence = LogOccurrence.localDate(localDate, selectedIn: selectedTimeZone)
  let utc = try #require(TimeZone(identifier: "UTC"))
  let kiritimati = try #require(TimeZone(identifier: "Pacific/Kiritimati"))

  let baseline = try renderedOccurrence(
    occurrence,
    calendar: Calendar(identifier: .gregorian),
    timeZone: utc
  )
  let changedEnvironment = try renderedOccurrence(
    occurrence,
    calendar: Calendar(identifier: .buddhist),
    timeZone: kiritimati
  )

  #expect(changedEnvironment == baseline)
}

@MainActor
private func renderedOccurrence(
  _ occurrence: LogOccurrence,
  calendar: Calendar,
  timeZone: TimeZone
) throws -> RenderedOccurrenceImage {
  let content = TrackerLogOccurrenceText(occurrence: occurrence, detailed: false)
    .font(.body)
    .foregroundStyle(.black)
    .frame(width: 320, height: 60, alignment: .leading)
    .background(.white)
    .environment(\.locale, Locale(identifier: "en_US"))
    .environment(\.calendar, calendar)
    .environment(\.timeZone, timeZone)
  let renderer = ImageRenderer(content: content)
  renderer.scale = 1
  let image = try #require(renderer.cgImage)
  let data = try #require(image.dataProvider?.data)
  return RenderedOccurrenceImage(
    width: image.width,
    height: image.height,
    bytes: data as Data
  )
}

private struct RenderedOccurrenceImage: Equatable {
  let width: Int
  let height: Int
  let bytes: Data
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

@Test func libraryToolbarAddItemAppearsOnlyForAReadyNonemptyLibrary() {
  #expect(
    TrackerLibraryAddActionPresentation(
      tab: .library,
      phase: .idle,
      snapshotIsEmpty: nil
    ) == .hidden
  )
  #expect(
    TrackerLibraryAddActionPresentation(
      tab: .library,
      phase: .loading,
      snapshotIsEmpty: nil
    ) == .hidden
  )
  #expect(
    TrackerLibraryAddActionPresentation(
      tab: .library,
      phase: .failed,
      snapshotIsEmpty: nil
    ) == .hidden
  )
  #expect(
    TrackerLibraryAddActionPresentation(
      tab: .library,
      phase: .ready,
      snapshotIsEmpty: nil
    ) == .hidden
  )
  #expect(
    TrackerLibraryAddActionPresentation(
      tab: .library,
      phase: .ready,
      snapshotIsEmpty: true
    ) == .hidden
  )
  #expect(
    TrackerLibraryAddActionPresentation(
      tab: .library,
      phase: .ready,
      snapshotIsEmpty: false
    ) == .toolbar
  )
  #expect(
    TrackerLibraryAddActionPresentation(
      tab: .enjoying,
      phase: .ready,
      snapshotIsEmpty: false
    ) == .hidden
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
