import DownTimedApplication
import DownTimedDomain
import Foundation
import Testing

@testable import DownTimedFeature

@MainActor
@Test func responseUnknownCaptureReopensWithTheExactLockedRetryPresentation() throws {
  let draft = ManualCaptureDraft(
    title: try #require(ManualCaptureTitle(rawValue: "A Reopened Orbit")),
    kind: .audiobook
  )
  let action = TrackerFeatureAction.capture(draft: draft)

  let presentation = ManualCaptureSheetPresentation(
    draft: draft,
    submission: .retryAvailable(action),
    issue: .outcomeUnknown,
    issueAction: action,
    locale: Locale(identifier: "en")
  )

  #expect(presentation.title == draft.title.rawValue)
  #expect(presentation.kindRawValue == ContentKind.audiobook.rawValue)
  #expect(presentation.action == action)
  #expect(presentation.isDraftLocked)
  #expect(presentation.isRetry)
  #expect(!presentation.isSubmitting)
  #expect(presentation.issue == .outcomeUnknown)
  #expect(presentation.cancellationActionTitle == "Cancel")
  #expect(presentation.confirmationActionTitle == "Try Again")
}

@MainActor
@Test func capturePresentationDoesNotClaimAnUnrelatedGlobalIssue() {
  let presentation = ManualCaptureSheetPresentation(
    draft: nil,
    submission: .idle,
    issue: .loadingFailed,
    issueAction: nil,
    locale: Locale(identifier: "en")
  )

  #expect(presentation.issue == nil)
  #expect(presentation.cancellationActionTitle == "Cancel")
  #expect(presentation.confirmationActionTitle == "Add")
}

@MainActor
@Test func captureToolbarTitlesUseTheRequestedLocaleAndSubmissionState() throws {
  let draft = ManualCaptureDraft(
    title: try #require(ManualCaptureTitle(rawValue: "A Visible Action")),
    kind: .book
  )
  let action = TrackerFeatureAction.capture(draft: draft)
  let english = Locale(identifier: "en")

  let idle = ManualCaptureSheetPresentation(
    draft: draft,
    submission: .idle,
    issue: nil,
    issueAction: nil,
    locale: english
  )
  let retry = ManualCaptureSheetPresentation(
    draft: draft,
    submission: .retryAvailable(action),
    issue: .outcomeUnknown,
    issueAction: action,
    locale: english
  )

  #expect(idle.cancellationActionTitle == "Cancel")
  #expect(idle.confirmationActionTitle == "Add")
  #expect(retry.cancellationActionTitle == "Cancel")
  #expect(retry.confirmationActionTitle == "Try Again")
}
