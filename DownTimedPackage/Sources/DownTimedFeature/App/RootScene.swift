import SwiftUI

@MainActor
public struct RootScene: View {
  private let phase: RootPhase
  @Bindable private var router: SceneRouter
  private let trackerStore: TrackerFeatureStore?
  private let retryAction: (@MainActor () -> Void)?

  public init(
    phase: RootPhase,
    router: SceneRouter,
    trackerStore: TrackerFeatureStore? = nil,
    retryAction: (@MainActor () -> Void)? = nil
  ) {
    self.phase = phase
    _router = Bindable(wrappedValue: router)
    self.trackerStore = trackerStore
    self.retryAction = retryAction
  }

  public var body: some View {
    rootContent
      .accessibilityIdentifier("dt.root")
      .sheet(item: $router.sheet) { destination in
        ShellSheetView(destination: destination, trackerStore: trackerStore)
      }
      .task(id: trackerStore.map(ObjectIdentifier.init)) {
        await trackerStore?.load()
      }
      .onChange(of: trackerStore?.routeRequest) { _, route in
        guard let route else { return }
        router.open(route)
        trackerStore?.clearRouteRequest()
      }
  }

  @ViewBuilder
  private var rootContent: some View {
    switch phase {
    case .launching:
      ProgressView("Opening DownTimed")

    case .onboarding, .readyLocal:
      AdaptiveRootView(phase: phase, router: router, trackerStore: trackerStore)

    case .failed(let message):
      VStack {
        ContentUnavailableView(
          "DownTimed Couldn’t Open",
          systemImage: "exclamationmark.triangle",
          description: Text(message)
        )
        if let retryAction {
          Button("Try Again", action: retryAction)
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("dt.store.retry")
        }
      }
    }
  }
}

private struct ShellSheetView: View {
  let destination: SheetDestination
  let trackerStore: TrackerFeatureStore?

  @ViewBuilder
  var body: some View {
    switch destination {
    case .capture:
      if let trackerStore {
        ManualCaptureSheet(store: trackerStore)
      } else {
        ShellPlaceholderSheet(destination: destination)
      }
    case .updateProgress, .editLogEvent:
      ShellPlaceholderSheet(destination: destination)
    }
  }
}

private struct ShellPlaceholderSheet: View {
  let destination: SheetDestination
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    NavigationStack {
      Form {
        Text(destination.title)
      }
      .navigationTitle(destination.title)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Done") {
            dismiss()
          }
        }
      }
    }
  }
}
