import DownTimedDomain
import Foundation
import SwiftUI

struct TrackerQuickLogEditorContext: Identifiable {
  let id = UUID()
  let itemID: LibraryItemID
  let initialDate: Date
  let maximumDate: Date
  let timeZoneID: TimeZoneID
  let calendar: Calendar

  init?(
    itemID: LibraryItemID,
    civilNow: TrackerCivilNow,
    initialLocalDate: LocalDate? = nil,
    selectedTimeZone: TimeZoneID? = nil
  ) {
    let timeZoneID = selectedTimeZone ?? civilNow.timeZone
    guard let timeZone = TimeZone(identifier: timeZoneID.rawValue),
      LocalDate(instant: civilNow.instant, in: timeZoneID) != nil
    else {
      return nil
    }
    var calendar = Calendar(identifier: .gregorian)
    calendar.locale = Locale.current
    calendar.timeZone = timeZone
    guard let todayInterval = calendar.dateInterval(of: .day, for: civilNow.instant) else {
      return nil
    }
    let maximumDate = todayInterval.end.addingTimeInterval(-1)
    let initialDate: Date
    if let initialLocalDate {
      guard
        let selectedDate = calendar.date(
          from: DateComponents(
            calendar: calendar,
            timeZone: timeZone,
            year: initialLocalDate.year,
            month: initialLocalDate.month,
            day: initialLocalDate.day,
            hour: 12
          ))
      else {
        return nil
      }
      initialDate = selectedDate
    } else {
      initialDate = civilNow.instant
    }
    self.itemID = itemID
    self.initialDate = initialDate
    self.maximumDate = maximumDate
    self.timeZoneID = timeZoneID
    self.calendar = calendar
  }

  func localDate(for date: Date) -> LocalDate? {
    LocalDate(instant: date, in: timeZoneID)
  }
}

struct TrackerLogOccurrencePresentation: Equatable {
  let date: Date
  let preferredTimeZone: TimeZone?
  let includesTime: Bool

  init?(_ occurrence: LogOccurrence) {
    switch occurrence {
    case .instant(let instant):
      date = instant
      preferredTimeZone = nil
      includesTime = true
    case .localDate(let localDate, selectedIn: let timeZone):
      guard let selectedTimeZone = TimeZone(identifier: timeZone.rawValue) else {
        return nil
      }
      var calendar = Calendar(identifier: .gregorian)
      calendar.timeZone = selectedTimeZone
      guard
        let presentationDate = calendar.date(
          from: DateComponents(
            calendar: calendar,
            timeZone: selectedTimeZone,
            year: localDate.year,
            month: localDate.month,
            day: localDate.day,
            hour: 12
          ))
      else {
        return nil
      }
      date = presentationDate
      preferredTimeZone = selectedTimeZone
      includesTime = false
    }
  }

  func formatStyle(
    detailed: Bool,
    locale: Locale,
    environmentCalendar: Calendar,
    environmentTimeZone: TimeZone
  ) -> Date.FormatStyle {
    let timeZone = preferredTimeZone ?? environmentTimeZone
    var calendar =
      preferredTimeZone == nil
      ? environmentCalendar
      : Calendar(identifier: .gregorian)
    calendar.locale = locale
    calendar.timeZone = timeZone

    return Date.FormatStyle(
      date: detailed ? .long : .abbreviated,
      time: includesTime ? .shortened : .omitted,
      locale: locale,
      calendar: calendar,
      timeZone: timeZone
    )
  }
}

struct TrackerLogOccurrenceText: View {
  @Environment(\.calendar) private var calendar
  @Environment(\.locale) private var locale
  @Environment(\.timeZone) private var timeZone

  let occurrence: LogOccurrence
  let detailed: Bool

  var body: some View {
    if let presentation = TrackerLogOccurrencePresentation(occurrence) {
      // SwiftUI re-applies environment calendar and time zone to Text(date, format:),
      // which can change the stored civil day.
      Text(
        presentation.date.formatted(
          presentation.formatStyle(
            detailed: detailed,
            locale: locale,
            environmentCalendar: calendar,
            environmentTimeZone: timeZone
          )
        )
      )
    } else {
      Text(
        DownTimedLocalization.localized(.quickLogDateUnavailable)
      )
    }
  }
}

enum TrackerQuickLogControlRole: Hashable {
  case logNow
  case chooseDate
  case progress
}

struct TrackerQuickLogControlsPresentation: Equatable {
  let roles: [TrackerQuickLogControlRole]

  init(submission: TrackerSubmissionState, action: TrackerFeatureAction) {
    roles =
      submission == .submitting(action)
      ? [.logNow, .chooseDate, .progress]
      : [.logNow, .chooseDate]
  }
}

@MainActor
struct TrackerQuickLogControls: View {
  let itemID: LibraryItemID
  let store: TrackerFeatureStore

  @State private var editorContext: TrackerQuickLogEditorContext?

  var body: some View {
    ForEach(presentation.roles, id: \.self) { role in
      control(for: role)
    }
  }

  @ViewBuilder
  private func control(for role: TrackerQuickLogControlRole) -> some View {
    switch role {
    case .logNow:
      Button {
        Task { await store.quickLog(itemID: itemID) }
      } label: {
        Label(
          DownTimedLocalization.localized(.quickLogActionLogNow),
          systemImage: "plus.circle"
        )
      }
      .disabled(!store.isActionAvailable(action))
      .accessibilityIdentifier("dt.action.quick-log.\(itemID.accessibilitySuffix)")

    case .chooseDate:
      Button {
        editorContext = store.makeQuickLogEditorContext(itemID: itemID)
      } label: {
        Label(
          DownTimedLocalization.localized(.quickLogActionChooseDate),
          systemImage: "calendar"
        )
      }
      .disabled(!store.isActionAvailable(action))
      .accessibilityIdentifier("dt.action.quick-log-date.\(itemID.accessibilitySuffix)")
      .popover(item: $editorContext) { context in
        TrackerQuickLogDateEditor(context: context, store: store)
          .presentationCompactAdaptation(.sheet)
      }

    case .progress:
      ProgressView(
        DownTimedLocalization.localized(.quickLogProgressLogging)
      )
      .accessibilityIdentifier("dt.progress.quick-log.\(itemID.accessibilitySuffix)")
    }
  }

  private var presentation: TrackerQuickLogControlsPresentation {
    TrackerQuickLogControlsPresentation(submission: store.submission, action: action)
  }

  private var action: TrackerFeatureAction {
    .quickLog(itemID: itemID)
  }
}

@MainActor
private struct TrackerQuickLogDateEditor: View {
  @Environment(\.dismiss) private var dismiss

  let context: TrackerQuickLogEditorContext
  let store: TrackerFeatureStore

  @State private var selectedDate: Date
  @State private var isSubmitting = false

  init(context: TrackerQuickLogEditorContext, store: TrackerFeatureStore) {
    self.context = context
    self.store = store
    _selectedDate = State(initialValue: context.initialDate)
  }

  var body: some View {
    NavigationStack {
      Form {
        Section {
          DatePicker(
            DownTimedLocalization.localized(.quickLogFieldDate),
            selection: $selectedDate,
            in: ...context.maximumDate,
            displayedComponents: .date
          )
          .datePickerStyle(.graphical)
          .labelsHidden()
          .accessibilityLabel(
            DownTimedLocalization.localized(.quickLogAccessibilityLogDate)
          )
          .disabled(store.isQuickLogDateSelectionLocked(itemID: context.itemID))

          if store.isQuickLogDateSelectionLocked(itemID: context.itemID) {
            Text(
              DownTimedLocalization.localized(.quickLogRetryDateLocked)
            )
            .font(.footnote)
            .foregroundStyle(.secondary)
          }
        }

        if let issue = relevantIssue {
          Section(
            DownTimedLocalization.localized(.commonNeedsAttention)
          ) {
            Label(issue.message, systemImage: "exclamationmark.circle")
          }
        }
      }
      .navigationTitle(
        DownTimedLocalization.localized(.quickLogNavigationChooseDate)
      )
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button(
            DownTimedLocalization.localized(.commonActionCancel)
          ) {
            dismiss()
          }
          .disabled(isSubmitting)
        }
        ToolbarItem(placement: .confirmationAction) {
          Button(
            store.isQuickLogDateSelectionLocked(itemID: context.itemID)
              ? DownTimedLocalization.localized(.commonActionTryAgain)
              : DownTimedLocalization.localized(.quickLogActionLog)
          ) {
            Task { await submit() }
          }
          .disabled(isSubmitting || !store.isActionAvailable(action))
        }
      }
    }
    .environment(\.calendar, context.calendar)
    .environment(\.timeZone, context.calendar.timeZone)
  }

  private var action: TrackerFeatureAction {
    .quickLog(itemID: context.itemID)
  }

  private var relevantIssue: TrackerFeatureIssue? {
    guard store.issueAction == action else { return nil }
    return store.issue
  }

  private func submit() async {
    guard let localDate = context.localDate(for: selectedDate) else { return }
    isSubmitting = true
    let saved = await store.quickLog(
      itemID: context.itemID,
      occurredOn: localDate,
      selectedIn: context.timeZoneID
    )
    isSubmitting = false
    if saved {
      dismiss()
    }
  }
}
