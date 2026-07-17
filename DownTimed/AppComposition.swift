import DownTimedFeature
import DownTimedStore
import Foundation
#if DEBUG
  import DownTimedTestSupport
#endif

enum AppComposition {
  static func makeEnvironment() async throws -> AppEnvironment {
    #if DEBUG
      if ProcessInfo.processInfo.arguments.contains("-DownTimedUseCanonicalPileFixture") {
        return try canonicalPileFixtureEnvironment()
      }
    #endif

    let now: @Sendable () -> Date = { .now }
    let configuration: SwiftDataTrackerStoreConfiguration
    #if DEBUG
      if ProcessInfo.processInfo.arguments.contains("-DownTimedUseInMemoryStore") {
        configuration = SwiftDataTrackerStoreConfiguration(
          storage: .inMemory,
          timeZone: .autoupdatingCurrent,
          now: now
        )
      } else {
        configuration = try persistentConfiguration(now: now)
      }
    #else
      configuration = try persistentConfiguration(now: now)
    #endif

    let tracker = try await SwiftDataTrackerStore.open(configuration: configuration)
    return AppEnvironment(tracker: tracker, now: now)
  }

  #if DEBUG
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

  private static func persistentConfiguration(
    now: @escaping @Sendable () -> Date
  ) throws
    -> SwiftDataTrackerStoreConfiguration
  {
    guard
      let applicationSupportDirectory = FileManager.default.urls(
        for: .applicationSupportDirectory,
        in: .userDomainMask
      ).first
    else {
      throw AppCompositionError.applicationSupportUnavailable
    }
    let directory = applicationSupportDirectory.appending(
      path: "DownTimed",
      directoryHint: .isDirectory
    )
    try FileManager.default.createDirectory(
      at: directory,
      withIntermediateDirectories: true
    )
    return SwiftDataTrackerStoreConfiguration(
      storage: .file(directory.appending(path: "DownTimedLocal.store")),
      timeZone: .autoupdatingCurrent,
      now: now
    )
  }
}

private enum AppCompositionError: Error {
  case applicationSupportUnavailable
  #if DEBUG
    case invalidCanonicalPileFixture
  #endif
}
