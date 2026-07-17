import SwiftUI

@MainActor
public struct ContentView: View {
  private let bootstrap: AppBootstrap

  public init(bootstrap: AppBootstrap) {
    self.bootstrap = bootstrap
  }

  public var body: some View {
    Group {
      if let environment = bootstrap.environment {
        TrackerScene(
          phase: bootstrap.phase,
          environment: environment,
          retryAction: retryAction
        )
        .id(bootstrap.environmentGeneration)
      } else {
        StoreOpeningScene(
          phase: bootstrap.phase,
          retryAction: retryAction
        )
      }
    }
    .environment(\.appEnvironment, bootstrap.environment)
    .task {
      await bootstrap.startIfNeeded()
    }
  }

  private var retryAction: (@MainActor () -> Void)? {
    guard bootstrap.canRetry else { return nil }
    return {
      Task {
        await bootstrap.retry()
      }
    }
  }
}

@MainActor
private struct StoreOpeningScene: View {
  let phase: RootPhase
  let retryAction: (@MainActor () -> Void)?
  @State private var router = SceneRouter()

  var body: some View {
    RootScene(
      phase: phase,
      router: router,
      retryAction: retryAction
    )
  }
}

@MainActor
private struct TrackerScene: View {
  let phase: RootPhase
  let retryAction: (@MainActor () -> Void)?
  @State private var router: SceneRouter
  @State private var trackerStore: TrackerFeatureStore

  init(
    phase: RootPhase,
    environment: AppEnvironment,
    retryAction: (@MainActor () -> Void)?
  ) {
    self.phase = phase
    self.retryAction = retryAction
    _router = State(initialValue: SceneRouter())
    _trackerStore = State(
      initialValue: TrackerFeatureStore(
        tracker: environment.tracker,
        invalidations: environment.trackerInvalidations,
        now: { environment.now() }
      )
    )
  }

  var body: some View {
    RootScene(
      phase: phase,
      router: router,
      trackerStore: trackerStore,
      retryAction: retryAction
    )
  }
}
