import DownTimedApplication
import DownTimedDomain
import Foundation
import SwiftUI

struct ManualCaptureSheetPresentation: Equatable {
  let title: String
  let kindRawValue: String
  let action: TrackerFeatureAction?
  let isSubmitting: Bool
  let isRetry: Bool
  let isDraftLocked: Bool
  let issue: TrackerFeatureIssue?
  let cancellationActionTitle: String
  let confirmationActionTitle: String

  init(
    draft: ManualCaptureDraft?,
    submission: TrackerSubmissionState,
    issue: TrackerFeatureIssue?,
    issueAction: TrackerFeatureAction?,
    locale: Locale = .current
  ) {
    if case .retryAvailable(.capture(let pendingDraft)) = submission {
      precondition(
        draft == pendingDraft,
        "A reopened capture sheet must present the exact retryable draft"
      )
    }

    let action = draft.map { TrackerFeatureAction.capture(draft: $0) }
    let isSubmitting = action.map { submission == .submitting($0) } ?? false
    let isRetry = action.map { submission == .retryAvailable($0) } ?? false

    title = draft?.title.rawValue ?? ""
    kindRawValue = draft?.kind.rawValue ?? ""
    self.action = action
    self.isSubmitting = isSubmitting
    self.isRetry = isRetry
    isDraftLocked = isSubmitting || isRetry
    self.issue = action.flatMap { issueAction == $0 ? issue : nil }
    cancellationActionTitle = DownTimedLocalization.localized(
      .commonActionCancel,
      locale: locale
    )
    if isRetry {
      confirmationActionTitle = DownTimedLocalization.localized(
        .commonActionTryAgain,
        locale: locale
      )
    } else {
      confirmationActionTitle = DownTimedLocalization.localized(
        .captureActionAdd,
        locale: locale
      )
    }
  }
}

@MainActor
struct ManualCaptureSheet: View {
  @Environment(\.dismiss) private var dismiss
  @Environment(\.locale) private var locale

  let store: TrackerFeatureStore

  @State private var title = ""
  @State private var kindRawValue = ""
  @FocusState private var titleIsFocused: Bool

  init(store: TrackerFeatureStore) {
    self.store = store
    let presentation = ManualCaptureSheetPresentation(
      draft: store.manualCaptureDraftForPresentation,
      submission: store.submission,
      issue: store.issue,
      issueAction: store.issueAction
    )
    _title = State(initialValue: presentation.title)
    _kindRawValue = State(initialValue: presentation.kindRawValue)
  }

  var body: some View {
    NavigationStack {
      actionBar(
        for: Form {
          Section {
            TextField(
              DownTimedLocalization.localized(.captureFieldTitle),
              text: $title
            )
            .focused($titleIsFocused)
            .submitLabel(.done)
            .onSubmit { titleIsFocused = false }
            .disabled(isDraftLocked)
            .accessibilityLabel(
              DownTimedLocalization.localized(.captureFieldTitle)
            )
            .accessibilityIdentifier("dt.capture.title")

            Picker(
              DownTimedLocalization.localized(.captureFieldCategory),
              selection: $kindRawValue
            ) {
              Text(
                DownTimedLocalization.localized(.captureCategoryPrompt)
              )
              .tag("")
              ForEach(ContentKind.allCases, id: \.rawValue) { kind in
                Text(kind.trackerTitle)
                  .tag(kind.rawValue)
                  .accessibilityIdentifier("dt.capture.kind.\(kind.rawValue)")
              }
            }
            .disabled(isDraftLocked)
            .accessibilityIdentifier("dt.capture.kind")
          } header: {
            Text(
              DownTimedLocalization.localized(.captureSectionItem)
            )
            .font(.title3.weight(.semibold))
          }

          Section {
            Text(
              DownTimedLocalization.localized(.captureHelpAfterSaving)
            )
            .font(.footnote)
            .foregroundStyle(Color.primary.opacity(0.72))
          }

          if let issue = relevantIssue {
            Section {
              Label(issue.message, systemImage: "exclamationmark.circle")
            } header: {
              Text(
                DownTimedLocalization.localized(.commonNeedsAttention)
              )
              .font(.title3.weight(.semibold))
            }
          }
        }
        .navigationTitle(
          DownTimedLocalization.localized(.captureNavigationTitle)
        )
        .scrollDismissesKeyboard(.interactively)
      )
      .onAppear {
        titleIsFocused = true
      }
    }
    .interactiveDismissDisabled(isSubmitting)
    #if os(iOS)
      .presentationSizing(.page)
    #endif
  }

  @ViewBuilder
  private func actionBar<Content: View>(for content: Content) -> some View {
    #if os(iOS)
      content.safeAreaBar(edge: .bottom) {
        captureActionButtons
          .buttonSizing(.flexible)
      }
    #else
      content.safeAreaInset(edge: .bottom) {
        captureActionButtons
      }
    #endif
  }

  private var captureActionButtons: some View {
    DownTimedAdaptiveStack(
      horizontalAlignment: .center,
      horizontalSpacing: 12,
      verticalSpacing: 8
    ) {
      Button(role: .cancel) {
        dismiss()
      } label: {
        Text(presentation.cancellationActionTitle)
          .frame(maxWidth: .infinity)
      }
      .buttonStyle(.bordered)
      .tint(.primary)
      .disabled(isSubmitting)
      .accessibilityIdentifier("dt.capture.cancel")

      Button {
        Task { await submit() }
      } label: {
        Text(presentation.confirmationActionTitle)
          .frame(maxWidth: .infinity)
          .foregroundStyle(.black)
      }
      .buttonStyle(.borderedProminent)
      .tint(DownTimedInterfacePalette.lime)
      .disabled(!canSubmit)
      .accessibilityIdentifier("dt.capture.save")
    }
    .padding(.horizontal)
    .padding(.vertical, 8)
  }

  private var draft: ManualCaptureDraft? {
    guard let title = ManualCaptureTitle(rawValue: title),
      let kind = ContentKind(rawValue: kindRawValue)
    else {
      return nil
    }
    return ManualCaptureDraft(title: title, kind: kind)
  }

  private var action: TrackerFeatureAction? {
    presentation.action
  }

  private var canSubmit: Bool {
    guard let action else { return false }
    return !isSubmitting && store.isActionAvailable(action)
  }

  private var isSubmitting: Bool {
    presentation.isSubmitting
  }

  private var isDraftLocked: Bool {
    presentation.isDraftLocked
  }

  private var relevantIssue: TrackerFeatureIssue? {
    presentation.issue
  }

  private var presentation: ManualCaptureSheetPresentation {
    ManualCaptureSheetPresentation(
      draft: draft,
      submission: store.submission,
      issue: store.issue,
      issueAction: store.issueAction,
      locale: locale
    )
  }

  private func submit() async {
    guard let draft else { return }
    if await store.capture(draft) != nil {
      dismiss()
    }
  }
}
