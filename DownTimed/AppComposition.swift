import DownTimedFeature
import Foundation

#if DOWNTIMED_UI_TEST_HOST
  import DownTimedStore
  import DownTimedTestSupport
#else
  import DownTimedCoreDataStore
  import UIKit
#endif

@MainActor
enum AppComposition {
  static func makeBootstrap() -> AppBootstrap {
    #if DOWNTIMED_UI_TEST_HOST
      if let scenario = LocalLibraryBootstrapUITestFixture.Scenario.selected(
        from: ProcessInfo.processInfo.arguments
      ) {
        return AppBootstrap(
          localLibraryBootstrap: LocalLibraryBootstrapUITestFixture(
            scenario: scenario
          )
        )
      }

      return AppBootstrap(
        onboardingReceiptLoader: {
          .completed(privateCloudChoice: .optOut)
        },
        onboardingReceiptWriter: { _ in },
        environmentFactory: {
          try await makeUITestEnvironment()
        }
      )
    #else
      let protectedData = ProtectedDataAvailability(application: .shared)
      return AppBootstrap(
        localLibraryBootstrap: CoreDataLocalLibraryBootstrap.production(
          isProtectedDataAvailable: {
            protectedData.isAvailable
          },
          timeZone: .autoupdatingCurrent
        )
      )
    #endif
  }

  #if DOWNTIMED_UI_TEST_HOST
    private static func makeUITestEnvironment() async throws -> AppEnvironment {
      let arguments = ProcessInfo.processInfo.arguments
      let usesInMemoryStore = arguments.contains("-DownTimedUseInMemoryStore")
      let usesCanonicalPileFixture = arguments.contains("-DownTimedUseCanonicalPileFixture")
      guard usesInMemoryStore != usesCanonicalPileFixture else {
        throw AppCompositionError.invalidFixtureSelection
      }

      if usesCanonicalPileFixture {
        return try canonicalPileFixtureEnvironment()
      }

      let now: @Sendable () -> Date = { .now }
      let configuration = SwiftDataTrackerStoreConfiguration(
        storage: .inMemory,
        timeZone: .autoupdatingCurrent,
        now: now
      )
      let tracker = try await SwiftDataTrackerStore.open(configuration: configuration)
      return AppEnvironment(tracker: tracker, now: now)
    }

    private static func canonicalPileFixtureEnvironment() throws -> AppEnvironment {
      let fixture = CanonicalPileUITestFixture.canonical
      let referenceDate = fixture.tracker.referenceDate
      let now: @Sendable () -> Date = { referenceDate }
      guard
        let pileQuery = InMemoryPileQueryService(
          entries: fixture.entries,
          pileRevision: fixture.pileRevision
        )
      else {
        throw AppCompositionError.invalidCanonicalPileFixture
      }

      return AppEnvironment(
        tracker: InMemoryTrackerService(fixture: fixture.tracker, now: now),
        pileQuery: pileQuery,
        now: now
      )
    }
  #endif
}

#if DOWNTIMED_UI_TEST_HOST
  private enum AppCompositionError: Error {
    case invalidCanonicalPileFixture
    case invalidFixtureSelection
  }
#else
  private struct ProtectedDataAvailability: @unchecked Sendable {
    // UIKit marks this read NS_SWIFT_NONISOLATED; retaining the application lets
    // the store actor re-check the live system value without hopping to MainActor.
    private let application: UIApplication

    init(application: UIApplication) {
      self.application = application
    }

    var isAvailable: Bool {
      #if targetEnvironment(simulator)
        // Simulator does not model iOS Data Protection consistently. The
        // physical-device build must continue to query the live UIKit value.
        true
      #else
        application.isProtectedDataAvailable
      #endif
    }
  }
#endif
