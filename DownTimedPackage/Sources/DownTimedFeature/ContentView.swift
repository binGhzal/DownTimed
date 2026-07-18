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
          actions: rootActions
        )
        .id(bootstrap.environmentGeneration)
      } else {
        StoreOpeningScene(
          phase: bootstrap.phase,
          actions: rootActions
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

  private var rootActions: RootSceneActions {
    RootSceneActions(
      keepPrivateCloudEnabled: {
        Task {
          await bootstrap.completeRequiredOnboarding(
            privateCloudChoice: .keepEnabled
          )
        }
      },
      useThisDeviceOnly: {
        Task {
          await bootstrap.completeRequiredOnboarding(
            privateCloudChoice: .optOut
          )
        }
      },
      deleteReviewedLegacyLibrary: {
        Task {
          await bootstrap.deleteReviewedLegacyLibrary()
        }
      },
      keepReviewedLegacyLibraryClosed: {
        Task {
          await bootstrap.keepReviewedLegacyLibraryClosed()
        }
      },
      migrateLocalLibrary: {
        Task {
          await bootstrap.migrateLocalLibrary()
        }
      },
      discardInterruptedMigration: {
        Task {
          await bootstrap.discardInterruptedMigration()
        }
      },
      adoptVerifiedMigration: {
        Task {
          await bootstrap.adoptVerifiedMigration()
        }
      },
      activateRecoveryGeneration: {
        Task {
          await bootstrap.activateRecoveryGeneration()
        }
      },
      retry: retryAction
    )
  }
}

@MainActor
private struct StoreOpeningScene: View {
  let phase: RootPhase
  let actions: RootSceneActions
  @State private var router = SceneRouter()

  var body: some View {
    RootScene(
      phase: phase,
      router: router,
      actions: actions
    )
  }
}

@MainActor
private struct TrackerScene: View {
  let phase: RootPhase
  let actions: RootSceneActions
  @State private var router: SceneRouter
  @State private var trackerStore: TrackerFeatureStore

  init(
    phase: RootPhase,
    environment: AppEnvironment,
    actions: RootSceneActions
  ) {
    self.phase = phase
    self.actions = actions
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
      actions: actions
    )
  }
}
