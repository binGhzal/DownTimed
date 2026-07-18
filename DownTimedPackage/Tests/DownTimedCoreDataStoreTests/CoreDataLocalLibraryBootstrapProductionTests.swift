import DownTimedApplication
import DownTimedDomain
import Foundation
import Testing

@testable import DownTimedCoreDataStore

@Test
func productionBootstrapOwnsSiblingReceiptAndCanonicalRoots() async throws {
  let applicationSupportDirectory = FileManager.default.temporaryDirectory.appending(
    path: "DownTimedProductionBootstrapTests-\(UUID().uuidString)",
    directoryHint: .isDirectory
  )
  defer { try? FileManager.default.removeItem(at: applicationSupportDirectory) }
  try FileManager.default.createDirectory(
    at: applicationSupportDirectory,
    withIntermediateDirectories: true
  )
  let bootstrap = CoreDataLocalLibraryBootstrap.production(
    applicationSupportDirectory: applicationSupportDirectory,
    isProtectedDataAvailable: { true },
    timeZone: TimeZone(secondsFromGMT: 0)!
  )

  let initialResult = await bootstrap.start()

  guard case .prompt(let initialPrompt) = initialResult else {
    Issue.record("Missing production receipt must require onboarding")
    return
  }
  #expect(initialPrompt.state == .onboardingRequired)
  #expect(
    FileManager.default.fileExists(
      atPath: applicationSupportDirectory.appending(path: "DownTimed").path
    ) == false
  )

  let completedOnboarding = await bootstrap.send(.completeOnboarding(.optOut))

  guard case .prompt(let installationPrompt) = completedOnboarding else {
    Issue.record("Completed onboarding must continue to first installation")
    return
  }
  #expect(installationPrompt.state == .firstInstallRequired)
  let receiptDirectory = applicationSupportDirectory.appending(
    path: "DownTimedBootstrap",
    directoryHint: .isDirectory
  )
  let canonicalRoot = applicationSupportDirectory.appending(
    path: "DownTimed",
    directoryHint: .isDirectory
  )
  #expect(FileManager.default.fileExists(atPath: receiptDirectory.path))
  #expect(FileManager.default.fileExists(atPath: canonicalRoot.path))
  #expect(receiptDirectory.deletingLastPathComponent() == canonicalRoot.deletingLastPathComponent())

  let installedResult = await bootstrap.send(.installFirstLibrary)

  guard case .ready(let tracker, let onboarding) = installedResult else {
    Issue.record("First production installation must return a working tracker")
    return
  }
  #expect(
    onboarding
      == LocalOnboardingResolution(
        contractVersion: 1,
        privateCloudChoice: .optOut
      )
  )
  #expect(
    try await tracker.libraryHome()
      == LibraryHomeSnapshot(upNext: nil, lists: [], recentlyActive: [])
  )
  let captureReceipt = try await tracker.capture(
    CaptureItemCommand(
      id: CommandID(
        rawValue: UUID(uuidString: "00000000-0000-0000-0000-00000000B001")!
      ),
      title: "Production Reopen Proof",
      kind: .book
    )
  )
  try await #require(tracker as? CoreDataTrackerStore).close()

  let reopenedBootstrap = CoreDataLocalLibraryBootstrap.production(
    applicationSupportDirectory: applicationSupportDirectory,
    isProtectedDataAvailable: { true },
    timeZone: TimeZone(secondsFromGMT: 0)!
  )
  let reopenedResult = await reopenedBootstrap.start()
  guard case .ready(let reopenedTracker, _) = reopenedResult else {
    Issue.record("Production capture must survive bootstrap reopen")
    return
  }
  let reopenedItem = try #require(
    try await reopenedTracker.libraryHome().recentlyActive.first {
      $0.itemID == captureReceipt.itemID
    }
  )
  let startReceipt = try await reopenedTracker.startTracking(
    StartTrackingCommand(
      id: CommandID(
        rawValue: UUID(uuidString: "00000000-0000-0000-0000-00000000B002")!
      ),
      itemID: captureReceipt.itemID,
      itemTrackingLifecycleBaseRevision: reopenedItem.trackingLifecycleRevision,
      effectiveAt: Date(timeIntervalSince1970: 1_784_236_800)
    )
  )
  let quickLogReceipt = try await reopenedTracker.quickLog(
    QuickLogCommand(
      id: CommandID(
        rawValue: UUID(uuidString: "00000000-0000-0000-0000-00000000B003")!
      ),
      itemID: captureReceipt.itemID,
      legacyOccurredAt: Date(timeIntervalSince1970: 1_784_240_400),
      source: .app
    )
  )
  try await #require(reopenedTracker as? CoreDataTrackerStore).close()

  let finalBootstrap = CoreDataLocalLibraryBootstrap.production(
    applicationSupportDirectory: applicationSupportDirectory,
    isProtectedDataAvailable: { true },
    timeZone: TimeZone(secondsFromGMT: 0)!
  )
  let finalResult = await finalBootstrap.start()
  guard case .ready(let finalTracker, _) = finalResult else {
    Issue.record("Production mutations must survive a second bootstrap reopen")
    return
  }
  #expect(
    try await finalTracker.libraryHome().recentlyActive.contains {
      $0.itemID == captureReceipt.itemID && $0.title == "Production Reopen Proof"
    }
  )
  #expect(
    try await finalTracker.enjoying().inProgress.contains {
      $0.sessionID == startReceipt.sessionID && $0.itemID == captureReceipt.itemID
    }
  )
  #expect(
    try await finalTracker.logbook().sections.flatMap(\.entries).contains {
      $0.id == quickLogReceipt.logEventID && $0.itemID == captureReceipt.itemID
    }
  )
  try await #require(finalTracker as? CoreDataTrackerStore).close()
}

@Test
func unavailableProductionDirectoryReturnsNeutralFailureWithoutTouchingAStore() async {
  let bootstrap = CoreDataLocalLibraryBootstrap.production(
    applicationSupportDirectoryProvider: {
      throw ProductionDirectoryProbeError.unavailable
    },
    isProtectedDataAvailable: { true }
  )

  let result = await bootstrap.start()

  guard case .prompt(let prompt) = result else {
    Issue.record("Unavailable Application Support must fail before store access")
    return
  }
  #expect(prompt.state == .failed(.localStoreRequiresAttention))
}

private enum ProductionDirectoryProbeError: Error {
  case unavailable
}
