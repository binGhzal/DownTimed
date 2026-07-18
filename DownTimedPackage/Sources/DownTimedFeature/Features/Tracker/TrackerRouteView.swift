import DownTimedApplication
import DownTimedDomain
import SwiftUI

enum TrackerSessionLifecycleControl: Equatable {
  case pause
  case resume

  init?(state: TrackingSessionState) {
    switch state {
    case .active:
      self = .pause
    case .paused:
      self = .resume
    case .planned, .completed, .abandoned, .cancelled:
      return nil
    }
  }

  var title: String {
    switch self {
    case .pause:
      DownTimedLocalization.localized(.trackerSessionActionPause)
    case .resume:
      DownTimedLocalization.localized(.trackerSessionActionResume)
    }
  }

  var systemImage: String {
    switch self {
    case .pause: "pause"
    case .resume: "play"
    }
  }

  var progressTitle: String {
    switch self {
    case .pause:
      DownTimedLocalization.localized(.trackerSessionProgressPausing)
    case .resume:
      DownTimedLocalization.localized(.trackerSessionProgressResuming)
    }
  }

  func action(for session: TrackingSessionSummary) -> TrackerFeatureAction {
    switch self {
    case .pause:
      .pauseTracking(sessionID: session.sessionID, itemID: session.itemID)
    case .resume:
      .resumeTracking(sessionID: session.sessionID, itemID: session.itemID)
    }
  }
}

struct TrackerSessionCancellationControl: Equatable {
  init?(session: TrackingSessionSummary) {
    guard session.state == .active || session.state == .paused,
      session.mode == .justEnjoying,
      session.progressBasis == .emptyV1
    else {
      return nil
    }
  }

  let title = DownTimedLocalization.localized(.trackerSessionActionCancel)
  let systemImage = "xmark.circle"
  let progressTitle = DownTimedLocalization.localized(.trackerSessionProgressCancelling)
  let confirmationTitle = DownTimedLocalization.localized(.trackerSessionCancelConfirmationTitle)
  let confirmationMessage = DownTimedLocalization.localized(
    .trackerSessionCancelConfirmationMessage)
  let dismissTitle = DownTimedLocalization.localized(.trackerSessionCancelKeepAction)
}

@MainActor
struct TrackerResolvedRouteView: View {
  let route: AppRoute
  let store: TrackerFeatureStore?
  let openRoute: (AppRoute) -> Void
  let presentSheet: (SheetDestination) -> Void
  let pilePresentation: PilePresentationModel?
  @Environment(\.appEnvironment) private var appEnvironment

  init(
    route: AppRoute,
    store: TrackerFeatureStore?,
    openRoute: @escaping (AppRoute) -> Void,
    presentSheet: @escaping (SheetDestination) -> Void,
    pilePresentation: PilePresentationModel? = nil
  ) {
    self.route = route
    self.store = store
    self.openRoute = openRoute
    self.presentSheet = presentSheet
    self.pilePresentation = pilePresentation
  }

  var body: some View {
    switch route {
    case .item(let id):
      if let store {
        TrackerItemRouteView(id: id, store: store, openRoute: openRoute)
      } else {
        unavailable(
          title: DownTimedLocalization.localized(.trackerItemUnavailableTitle),
          systemImage: "rectangle.portrait"
        )
      }

    case .trackingSession(let id):
      if let store {
        TrackerSessionRouteView(id: id, store: store)
      } else {
        unavailable(
          title: DownTimedLocalization.localized(.trackerSessionUnavailableTitle),
          systemImage: "play.circle"
        )
      }

    case .logEvent(let id):
      if let store {
        TrackerLogEventRouteView(id: id, store: store)
      } else {
        unavailable(
          title: DownTimedLocalization.localized(.trackerLogEntryUnavailableTitle),
          systemImage: "clock.arrow.circlepath"
        )
      }

    case .pile:
      if let pilePresentation {
        PileRouteContainer(
          presentation: pilePresentation,
          openRoute: openRoute,
          presentCapture: { presentSheet(.capture) }
        )
      } else if let pileQuery = appEnvironment?.pileQuery {
        PileRouteContainer(
          service: pileQuery,
          openRoute: openRoute,
          presentCapture: { presentSheet(.capture) }
        )
      } else {
        unavailable(
          title: DownTimedLocalization.localized(.trackerPileUnavailableTitle),
          systemImage: "square.stack.3d.up"
        )
      }

    case .list, .dataManagement, .settings:
      ShellRouteView(route: route)
    }
  }

  private func unavailable(title: String, systemImage: String) -> some View {
    ContentUnavailableView {
      Label(title, systemImage: systemImage)
    } description: {
      Text(
        DownTimedLocalization.localized(.trackerRouteUnavailableDescription)
      )
    }
  }
}

@MainActor
private struct TrackerItemRouteView: View {
  let id: LibraryItemID
  let store: TrackerFeatureStore
  let openRoute: (AppRoute) -> Void

  var body: some View {
    content
      .task(
        id: TrackerRouteDetailTaskID(
          route: .item(id: id),
          generation: store.routeDetailGeneration
        )
      ) {
        await store.loadItemDetail(id: id)
      }
  }

  @ViewBuilder
  private var content: some View {
    switch store.itemDetailState(id: id) {
    case .idle, .loading:
      ProgressView(
        DownTimedLocalization.localized(.trackerItemProgressLoading)
      )
      .navigationTitle(
        DownTimedLocalization.localized(.trackerItemNavigationTitle)
      )
      .accessibilityIdentifier("dt.progress.item-detail.\(id.accessibilitySuffix)")

    case .loaded(let item):
      TrackerItemDetailView(item: item, store: store, openRoute: openRoute)

    case .unavailable:
      unavailable(
        title: DownTimedLocalization.localized(.trackerItemUnavailableTitle),
        state: .unavailable,
        actionTitle: DownTimedLocalization.localized(.commonActionRefresh)
      )

    case .failed:
      unavailable(
        title: DownTimedLocalization.localized(.trackerItemDetailsUnavailableTitle),
        state: .failed,
        actionTitle: DownTimedLocalization.localized(.commonActionTryAgain)
      )
    }
  }

  private func unavailable(
    title: String,
    state: TrackerItemDetailState,
    actionTitle: String
  ) -> some View {
    ContentUnavailableView {
      Label(title, systemImage: "rectangle.portrait")
    } description: {
      Text(state.message)
    } actions: {
      Button(actionTitle) {
        store.requestItemDetailReload(id: id)
      }
      .accessibilityIdentifier("dt.action.retry-item-detail.\(id.accessibilitySuffix)")
    }
    .navigationTitle(
      DownTimedLocalization.localized(.trackerItemNavigationTitle)
    )
    .accessibilityIdentifier("dt.state.item-detail.\(id.accessibilitySuffix)")
  }
}

private struct TrackerRouteDetailTaskID: Hashable {
  let route: AppRoute
  let generation: UUID
}

@MainActor
private struct TrackerItemDetailView: View {
  let item: MediaSummary
  let store: TrackerFeatureStore
  let openRoute: (AppRoute) -> Void

  var body: some View {
    List {
      Section {
        TrackerMediaRow(item: currentSession?.media ?? item)
      }

      TrackerRecoverySection(store: store, scope: .item(item.itemID))

      Section {
        if let session = currentSession {
          Button {
            openRoute(.trackingSession(id: session.sessionID))
          } label: {
            LabeledContent(
              DownTimedLocalization.localized(.trackerItemCurrentSessionLabel),
              value: session.state.trackerTitle
            )
          }
          .accessibilityIdentifier(
            "dt.action.open-session.\(session.sessionID.accessibilitySuffix)"
          )
        } else if isSubmitting(.startJustEnjoying(itemID: item.itemID)) {
          ProgressView(
            DownTimedLocalization.localized(.trackerItemProgressStarting)
          )
          .accessibilityIdentifier(
            "dt.progress.start.\(item.itemID.accessibilitySuffix)"
          )
        } else {
          Button {
            Task { await store.startJustEnjoying(itemID: item.itemID) }
          } label: {
            Label(
              DownTimedLocalization.localized(.trackerItemActionStartJustEnjoying),
              systemImage: "play"
            )
          }
          .disabled(
            !store.isActionAvailable(.startJustEnjoying(itemID: item.itemID))
          )
          .accessibilityIdentifier("dt.action.start.\(item.itemID.accessibilitySuffix)")
        }

        TrackerQuickLogControls(itemID: item.itemID, store: store)
      } header: {
        Text(
          DownTimedLocalization.localized(.trackerItemSectionTracking)
        )
        .font(.title3.weight(.semibold))
      }
    }
    .navigationTitle(item.title)
    .accessibilityIdentifier("dt.detail.item.\(item.itemID.accessibilitySuffix)")
  }

  private var currentSession: TrackingSessionSummary? {
    store.currentSession(itemID: item.itemID)
  }

  private func isSubmitting(_ action: TrackerFeatureAction) -> Bool {
    store.submission == .submitting(action)
  }
}

@MainActor
private struct TrackerSessionRouteView: View {
  let id: TrackingSessionID
  let store: TrackerFeatureStore

  var body: some View {
    content
      .task(
        id: TrackerRouteDetailTaskID(
          route: .trackingSession(id: id),
          generation: store.routeDetailGeneration
        )
      ) {
        await store.loadSessionDetail(id: id)
      }
  }

  @ViewBuilder
  private var content: some View {
    switch store.sessionDetailState(id: id) {
    case .idle, .loading:
      ProgressView(
        DownTimedLocalization.localized(.trackerSessionProgressLoading)
      )
      .navigationTitle(
        DownTimedLocalization.localized(.trackerSessionNavigationTitle)
      )
      .accessibilityIdentifier("dt.progress.session-detail.\(id.accessibilitySuffix)")

    case .loaded(let session):
      TrackerSessionDetailView(session: session, store: store)

    case .unavailable:
      unavailable(
        title: DownTimedLocalization.localized(.trackerSessionUnavailableTitle),
        state: .unavailable,
        actionTitle: DownTimedLocalization.localized(.commonActionRefresh)
      )

    case .failed:
      unavailable(
        title: DownTimedLocalization.localized(.trackerSessionDetailsUnavailableTitle),
        state: .failed,
        actionTitle: DownTimedLocalization.localized(.commonActionTryAgain)
      )
    }
  }

  private func unavailable(
    title: String,
    state: TrackerSessionDetailState,
    actionTitle: String
  ) -> some View {
    ContentUnavailableView {
      Label(title, systemImage: "play.circle")
    } description: {
      Text(state.message)
    } actions: {
      Button(actionTitle) {
        store.requestSessionDetailReload(id: id)
      }
      .accessibilityIdentifier("dt.action.retry-session-detail.\(id.accessibilitySuffix)")
    }
    .navigationTitle(
      DownTimedLocalization.localized(.trackerSessionNavigationTitle)
    )
    .accessibilityIdentifier("dt.state.session-detail.\(id.accessibilitySuffix)")
  }
}

@MainActor
private struct TrackerSessionDetailView: View {
  let session: TrackingSessionSummary
  let store: TrackerFeatureStore

  var body: some View {
    List {
      Section {
        TrackerMediaRow(item: session.media)
      }
      Section(
        DownTimedLocalization.localized(.trackerSessionSectionSession)
      ) {
        LabeledContent(
          DownTimedLocalization.localized(.trackerSessionFieldMode),
          value: session.mode.trackerTitle
        )
        LabeledContent(
          DownTimedLocalization.localized(.trackerSessionFieldState),
          value: session.state.trackerTitle
        )
        LabeledContent(
          DownTimedLocalization.localized(.trackerSessionFieldStarted)
        ) {
          Text(session.startDate, format: .dateTime.day().month().year().hour().minute())
        }
      }
      Section(
        DownTimedLocalization.localized(.trackerSessionSectionActions)
      ) {
        if let lifecycleControl {
          let action = lifecycleControl.action(for: session)
          if isSubmitting(action) {
            ProgressView(lifecycleControl.progressTitle)
              .accessibilityIdentifier(
                "dt.progress.\(lifecycleIdentifier).\(session.sessionID.accessibilitySuffix)"
              )
          } else {
            Button {
              Task { await perform(lifecycleControl) }
            } label: {
              Label(lifecycleControl.title, systemImage: lifecycleControl.systemImage)
            }
            .disabled(!store.isActionAvailable(action))
            .accessibilityIdentifier(
              "dt.action.\(lifecycleIdentifier).\(session.sessionID.accessibilitySuffix)"
            )
          }
        }

        if let cancellationControl {
          TrackerSessionCancellationButton(
            session: session,
            store: store,
            control: cancellationControl
          )
        }

        TrackerQuickLogControls(itemID: session.itemID, store: store)
      }
      TrackerRecoverySection(
        store: store,
        scope: .session(
          sessionID: session.sessionID,
          itemID: session.itemID
        )
      )
    }
    .navigationTitle(session.media.title)
    .accessibilityIdentifier("dt.detail.session.\(session.sessionID.accessibilitySuffix)")
  }

  private func isSubmitting(_ action: TrackerFeatureAction) -> Bool {
    store.submission == .submitting(action)
  }

  private var lifecycleControl: TrackerSessionLifecycleControl? {
    TrackerSessionLifecycleControl(state: session.state)
  }

  private var cancellationControl: TrackerSessionCancellationControl? {
    TrackerSessionCancellationControl(session: session)
  }

  private var lifecycleIdentifier: String {
    switch lifecycleControl {
    case .pause: "pause-session"
    case .resume: "resume-session"
    case nil: "session-lifecycle"
    }
  }

  private func perform(_ control: TrackerSessionLifecycleControl) async {
    switch control {
    case .pause:
      await store.pauseTracking(
        sessionID: session.sessionID,
        itemID: session.itemID
      )
    case .resume:
      await store.resumeTracking(
        sessionID: session.sessionID,
        itemID: session.itemID
      )
    }
  }
}

@MainActor
private struct TrackerSessionCancellationButton: View {
  let session: TrackingSessionSummary
  let store: TrackerFeatureStore
  let control: TrackerSessionCancellationControl

  @State private var isPresentingConfirmation = false

  var body: some View {
    Group {
      if store.submission == .submitting(action) {
        ProgressView(control.progressTitle)
          .accessibilityIdentifier(
            "dt.progress.cancel-session.\(session.sessionID.accessibilitySuffix)"
          )
      } else {
        Button(role: .destructive) {
          isPresentingConfirmation = true
        } label: {
          Label(control.title, systemImage: control.systemImage)
        }
        .disabled(!store.isActionAvailable(action))
        .accessibilityIdentifier(
          "dt.action.cancel-session.\(session.sessionID.accessibilitySuffix)"
        )
      }
    }
    .confirmationDialog(
      control.confirmationTitle,
      isPresented: $isPresentingConfirmation,
      titleVisibility: .visible
    ) {
      Button(control.title, role: .destructive) {
        Task {
          await store.cancelEmptyTracking(
            sessionID: session.sessionID,
            itemID: session.itemID
          )
        }
      }
      .disabled(!store.isActionAvailable(action))
      .accessibilityIdentifier(
        "dt.action.confirm-cancel-session.\(session.sessionID.accessibilitySuffix)"
      )

      Button(control.dismissTitle, role: .cancel) {}
        .accessibilityIdentifier(
          "dt.action.dismiss-cancel-session.\(session.sessionID.accessibilitySuffix)"
        )
    } message: {
      Text(control.confirmationMessage)
    }
  }

  private var action: TrackerFeatureAction {
    .cancelEmptyTracking(
      sessionID: session.sessionID,
      itemID: session.itemID
    )
  }
}

private struct TrackerLogEventDetailView: View {
  let entry: LogbookEntry

  var body: some View {
    List {
      Section {
        LabeledContent(
          DownTimedLocalization.localized(.trackerLogEntryFieldTitle),
          value: entry.title
        )
        LabeledContent(
          DownTimedLocalization.localized(.trackerLogEntryFieldCategory),
          value: entry.kind.trackerTitle
        )
        LabeledContent(
          DownTimedLocalization.localized(.trackerLogEntryFieldActivity),
          value: entry.eventDescription
        )
        LabeledContent(
          DownTimedLocalization.localized(.trackerLogEntryFieldOccurred)
        ) {
          TrackerLogOccurrenceText(occurrence: entry.occurrence, detailed: true)
        }
      }
    }
    .navigationTitle(
      DownTimedLocalization.localized(.trackerLogEntryNavigationTitle)
    )
    .accessibilityIdentifier("dt.detail.log-event.\(entry.id.accessibilitySuffix)")
  }
}

@MainActor
private struct TrackerLogEventRouteView: View {
  let id: LogEventID
  let store: TrackerFeatureStore

  var body: some View {
    content
      .task(
        id: TrackerRouteDetailTaskID(
          route: .logEvent(id: id),
          generation: store.routeDetailGeneration
        )
      ) {
        await store.loadLogEventDetail(id: id)
      }
  }

  @ViewBuilder
  private var content: some View {
    switch store.logEventDetailState(id: id) {
    case .idle, .loading:
      ProgressView(
        DownTimedLocalization.localized(.trackerLogEntryProgressLoading)
      )
      .navigationTitle(
        DownTimedLocalization.localized(.trackerLogEntryNavigationTitle)
      )
      .accessibilityIdentifier("dt.progress.log-event-detail.\(id.accessibilitySuffix)")

    case .loaded(let entry):
      TrackerLogEventDetailView(entry: entry)

    case .unavailable:
      unavailable(
        title: DownTimedLocalization.localized(.trackerLogEntryUnavailableTitle),
        state: .unavailable,
        actionTitle: DownTimedLocalization.localized(.commonActionRefresh)
      )

    case .failed:
      unavailable(
        title: DownTimedLocalization.localized(.trackerLogEntryDetailsUnavailableTitle),
        state: .failed,
        actionTitle: DownTimedLocalization.localized(.commonActionTryAgain)
      )
    }
  }

  private func unavailable(
    title: String,
    state: TrackerLogEventDetailState,
    actionTitle: String
  ) -> some View {
    ContentUnavailableView {
      Label(title, systemImage: "clock.arrow.circlepath")
    } description: {
      Text(state.message)
    } actions: {
      Button(actionTitle) {
        store.requestLogEventDetailReload(id: id)
      }
      .accessibilityIdentifier("dt.action.retry-log-event-detail.\(id.accessibilitySuffix)")
    }
    .navigationTitle(
      DownTimedLocalization.localized(.trackerLogEntryNavigationTitle)
    )
    .accessibilityIdentifier("dt.state.log-event-detail.\(id.accessibilitySuffix)")
  }
}

extension StableID {
  var accessibilitySuffix: String {
    rawValue.uuidString.lowercased()
  }
}
