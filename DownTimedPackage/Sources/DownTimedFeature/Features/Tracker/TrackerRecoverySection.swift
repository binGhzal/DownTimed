import DownTimedDomain
import SwiftUI

enum TrackerRecoveryScope: Equatable {
  case global
  case item(LibraryItemID)
  case session(sessionID: TrackingSessionID, itemID: LibraryItemID)

  func includes(_ action: TrackerFeatureAction) -> Bool {
    switch self {
    case .global:
      return true
    case .item(let itemID):
      return action.itemID == itemID
    case .session(let sessionID, let itemID):
      guard action.itemID == itemID else { return false }
      switch action {
      case .capture:
        return false
      case .quickLog:
        return true
      case .pauseTracking(let actionSessionID, _),
        .resumeTracking(let actionSessionID, _),
        .cancelEmptyTracking(let actionSessionID, _):
        return actionSessionID == sessionID
      case .startJustEnjoying:
        return false
      }
    }
  }
}

@MainActor
struct TrackerRecoverySection: View {
  let store: TrackerFeatureStore
  let scope: TrackerRecoveryScope

  @ViewBuilder
  var body: some View {
    if let issue = store.issue, isRelevant {
      Section(
        DownTimedLocalization.localized(.commonNeedsAttention)
      ) {
        Label(issue.message, systemImage: "exclamationmark.circle")

        if case .global = scope,
          case .retryAvailable(let action) = store.submission
        {
          LabeledContent(
            DownTimedLocalization.localized(.trackerRecoveryPendingLabel),
            value: pendingDescription(for: action)
          )
        }

        recoveryControl(for: issue)
      }
    }
  }

  private var isRelevant: Bool {
    guard let issueAction = store.issueAction else { return true }
    return scope.includes(issueAction)
  }

  @ViewBuilder
  private func recoveryControl(for issue: TrackerFeatureIssue) -> some View {
    switch store.submission {
    case .retryAvailable(let action):
      Button(
        DownTimedLocalization.localized(.commonActionTryAgain)
      ) {
        Task { await retry(action) }
      }
      .accessibilityIdentifier("dt.action.retry")

    case .idle
    where issue == .loadingFailed
      || issue == .refreshFailed
      || issue == .itemUnavailable
      || issue == .sessionUnavailable:
      Button(
        DownTimedLocalization.localized(.commonActionRefresh)
      ) {
        Task { await store.load() }
      }
      .accessibilityIdentifier("dt.action.refresh")

    case .idle, .submitting:
      EmptyView()
    }
  }

  private func pendingDescription(for action: TrackerFeatureAction) -> String {
    switch action {
    case .capture(let draft):
      return DownTimedLocalization.localized(.trackerRecoveryPendingCapture(draft.title.rawValue))
    case .startJustEnjoying:
      return DownTimedLocalization.localized(
        .trackerRecoveryPendingStartJustEnjoying(title(for: action)))
    case .quickLog:
      return DownTimedLocalization.localized(.trackerRecoveryPendingQuickLog(title(for: action)))
    case .pauseTracking:
      return DownTimedLocalization.localized(
        .trackerRecoveryPendingPauseSession(title(for: action)))
    case .resumeTracking:
      return DownTimedLocalization.localized(
        .trackerRecoveryPendingResumeSession(title(for: action)))
    case .cancelEmptyTracking:
      return DownTimedLocalization.localized(
        .trackerRecoveryPendingCancelSession(title(for: action)))
    }
  }

  private func title(for action: TrackerFeatureAction) -> String {
    let unavailableItem = DownTimedLocalization.localized(.trackerRecoveryUnavailableItem)
    guard let itemID = action.itemID else { return unavailableItem }
    return store.item(id: itemID)?.title ?? unavailableItem
  }

  private func retry(_ action: TrackerFeatureAction) async {
    switch action {
    case .capture(let draft):
      await store.capture(draft)
    case .startJustEnjoying(let itemID):
      await store.startJustEnjoying(itemID: itemID)
    case .quickLog(let itemID):
      await store.quickLog(itemID: itemID)
    case .pauseTracking(let sessionID, let itemID):
      await store.pauseTracking(sessionID: sessionID, itemID: itemID)
    case .resumeTracking(let sessionID, let itemID):
      await store.resumeTracking(sessionID: sessionID, itemID: itemID)
    case .cancelEmptyTracking(let sessionID, let itemID):
      await store.cancelEmptyTracking(sessionID: sessionID, itemID: itemID)
    }
  }
}
