import DownTimedApplication
import DownTimedDomain
import SwiftUI

@MainActor
struct ManualCaptureSheet: View {
  @Environment(\.dismiss) private var dismiss

  let store: TrackerFeatureStore

  @State private var title = ""
  @State private var kindRawValue = ""
  @FocusState private var titleIsFocused: Bool

  var body: some View {
    NavigationStack {
      Form {
        Section {
          TextField("Title", text: $title)
            .focused($titleIsFocused)
            .submitLabel(.done)
            .onSubmit { titleIsFocused = false }
            .disabled(isDraftLocked)
            .accessibilityIdentifier("dt.capture.title")

          Picker("Category", selection: $kindRawValue) {
            Text("Choose a Category").tag("")
            ForEach(ContentKind.allCases, id: \.rawValue) { kind in
              Text(kind.trackerTitle)
                .tag(kind.rawValue)
                .accessibilityIdentifier("dt.capture.kind.\(kind.rawValue)")
            }
          }
          .disabled(isDraftLocked)
          .accessibilityIdentifier("dt.capture.kind")
        } header: {
          Text("Item")
            .font(.title3.weight(.semibold))
        }

        Section {
          Text("You can add details and start tracking after saving.")
            .font(.footnote)
            .foregroundStyle(Color.primary.opacity(0.72))
        }

        if let issue = relevantIssue {
          Section {
            Label(issue.message, systemImage: "exclamationmark.circle")
          } header: {
            Text("Needs Attention")
              .font(.title3.weight(.semibold))
          }
        }
      }
      .navigationTitle("Add to Library")
      .scrollDismissesKeyboard(.interactively)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button {
            dismiss()
          } label: {
            Image(systemName: "xmark")
          }
          .accessibilityLabel("Cancel")
          .disabled(isSubmitting)
          .accessibilityIdentifier("dt.capture.cancel")
        }
        ToolbarItem(placement: .confirmationAction) {
          Button {
            Task { await submit() }
          } label: {
            Image(systemName: isRetry ? "arrow.clockwise" : "checkmark")
          }
          .accessibilityLabel(isRetry ? "Try Again" : "Add")
          .disabled(!canSubmit)
          .accessibilityIdentifier("dt.capture.save")
        }
      }
      .onAppear {
        titleIsFocused = true
      }
    }
    .interactiveDismissDisabled(isSubmitting)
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
    draft.map { .capture(draft: $0) }
  }

  private var canSubmit: Bool {
    guard let action else { return false }
    return !isSubmitting && store.isActionAvailable(action)
  }

  private var isSubmitting: Bool {
    guard let action else { return false }
    return store.submission == .submitting(action)
  }

  private var isRetry: Bool {
    guard let action else { return false }
    return store.submission == .retryAvailable(action)
  }

  private var isDraftLocked: Bool {
    if case .retryAvailable(.capture) = store.submission {
      return true
    }
    return isSubmitting
  }

  private var relevantIssue: TrackerFeatureIssue? {
    guard let action, store.issueAction == action else { return nil }
    return store.issue
  }

  private func submit() async {
    guard let draft else { return }
    if await store.capture(draft) != nil {
      dismiss()
    }
  }
}
