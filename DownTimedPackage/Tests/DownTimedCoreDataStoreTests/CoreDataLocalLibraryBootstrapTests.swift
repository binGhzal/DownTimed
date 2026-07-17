import DownTimedApplication
import Foundation
import Testing

@testable import DownTimedCoreDataStore

@Test
func missingProtectedOnboardingReceiptLeavesCanonicalRootUntouchedAndReturnsOnboarding()
  async throws
{
  let parent = FileManager.default.temporaryDirectory.appending(
    path: "DownTimedLocalLibraryBootstrapTests-\(UUID().uuidString)",
    directoryHint: .isDirectory
  )
  let receiptDirectory = parent.appending(
    path: "DownTimedBootstrap",
    directoryHint: .isDirectory
  )
  let canonicalRoot = parent.appending(
    path: "DownTimed",
    directoryHint: .isDirectory
  )
  defer { try? FileManager.default.removeItem(at: parent) }
  let preparationProbe = CandidatePreparationProbe()
  let bootstrap = CoreDataLocalLibraryBootstrap(
    testingReceiptDirectory: receiptDirectory,
    testingCanonicalRoot: canonicalRoot,
    prepareCandidate: {
      try await preparationProbe.prepare()
    }
  )

  let result = await bootstrap.start()

  guard case .prompt(let prompt) = result else {
    Issue.record("A missing receipt must return a prompt")
    return
  }
  #expect(prompt.state == .onboardingRequired)
  #expect(await preparationProbe.attemptCount == 0)
  #expect(FileManager.default.fileExists(atPath: receiptDirectory.path) == false)
  #expect(FileManager.default.fileExists(atPath: canonicalRoot.path) == false)
}

@Test func completedOnboardingReceiptReturnsAndRetainsFirstInstallRequirement() async throws {
  let parent = FileManager.default.temporaryDirectory.appending(
    path: "DownTimedLocalLibraryBootstrapTests-\(UUID().uuidString)",
    directoryHint: .isDirectory
  )
  let receiptDirectory = parent.appending(
    path: "DownTimedBootstrap",
    directoryHint: .isDirectory
  )
  let canonicalRoot = parent.appending(
    path: "DownTimed",
    directoryHint: .isDirectory
  )
  defer { try? FileManager.default.removeItem(at: parent) }
  try OnboardingReceiptFileStore(directory: receiptDirectory).save(
    OnboardingCompletionReceipt(privateCloudChoice: .keepEnabled)
  )
  try CoreDataFileProtection.createDirectory(
    at: canonicalRoot,
    withIntermediateDirectories: true
  )
  let preparationProbe = CandidatePreparationProbe()
  let configuration = CoreDataTrackerCandidateFactory.Configuration(
    testingCanonicalRoot: canonicalRoot
  )
  let bootstrap = CoreDataLocalLibraryBootstrap(
    testingReceiptDirectory: receiptDirectory,
    testingCanonicalRoot: canonicalRoot,
    prepareCandidate: {
      await preparationProbe.recordAttempt()
      return try CoreDataTrackerCandidateFactory.prepare(
        configuration: configuration
      )
    }
  )

  let result = await bootstrap.start()

  guard case .prompt(let prompt) = result else {
    Issue.record("An empty post-receipt root must require first installation")
    return
  }
  #expect(prompt.state == .firstInstallRequired)
  #expect(await preparationProbe.attemptCount == 1)
  #expect(throws: CoreDataDirectoryLeaseError.unavailable) {
    try CoreDataDirectoryLease.acquire(
      directory: canonicalRoot,
      mode: .exclusive
    )
  }
}

@Test func completingOnboardingPublishesReceiptBeforeCandidatePreparation() async throws {
  let parent = FileManager.default.temporaryDirectory.appending(
    path: "DownTimedLocalLibraryBootstrapTests-\(UUID().uuidString)",
    directoryHint: .isDirectory
  )
  let receiptDirectory = parent.appending(
    path: "DownTimedBootstrap",
    directoryHint: .isDirectory
  )
  let canonicalRoot = parent.appending(
    path: "DownTimed",
    directoryHint: .isDirectory
  )
  defer { try? FileManager.default.removeItem(at: parent) }
  let receiptStore = OnboardingReceiptFileStore(directory: receiptDirectory)
  let preparationProbe = CandidatePreparationProbe()
  let configuration = CoreDataTrackerCandidateFactory.Configuration(
    testingCanonicalRoot: canonicalRoot
  )
  let bootstrap = CoreDataLocalLibraryBootstrap(
    testingReceiptDirectory: receiptDirectory,
    testingCanonicalRoot: canonicalRoot,
    prepareCandidate: {
      guard
        try receiptStore.load()
          == .completed(
            OnboardingCompletionReceipt(privateCloudChoice: .optOut)
          )
      else {
        throw CandidatePreparationProbeError.receiptWasNotPublished
      }
      await preparationProbe.recordAttempt()
      try CoreDataFileProtection.createDirectory(
        at: canonicalRoot,
        withIntermediateDirectories: true
      )
      return try CoreDataTrackerCandidateFactory.prepare(
        configuration: configuration
      )
    }
  )
  _ = await bootstrap.start()
  #expect(FileManager.default.fileExists(atPath: canonicalRoot.path) == false)

  let result = await bootstrap.send(.completeOnboarding(.optOut))

  guard case .prompt(let prompt) = result else {
    Issue.record("Completed onboarding must continue to first installation")
    return
  }
  #expect(prompt.state == .firstInstallRequired)
  #expect(await preparationProbe.attemptCount == 1)
  #expect(
    try receiptStore.load()
      == .completed(
        OnboardingCompletionReceipt(privateCloudChoice: .optOut)
      )
  )
}

@Test func concurrentIdenticalOnboardingCompletionPreparesCandidateOnce() async throws {
  let parent = FileManager.default.temporaryDirectory.appending(
    path: "DownTimedLocalLibraryBootstrapTests-\(UUID().uuidString)",
    directoryHint: .isDirectory
  )
  let receiptDirectory = parent.appending(
    path: "DownTimedBootstrap",
    directoryHint: .isDirectory
  )
  let canonicalRoot = parent.appending(
    path: "DownTimed",
    directoryHint: .isDirectory
  )
  defer { try? FileManager.default.removeItem(at: parent) }
  try CoreDataFileProtection.createDirectory(
    at: canonicalRoot,
    withIntermediateDirectories: true
  )
  let preparationProbe = CandidatePreparationProbe()
  let configuration = CoreDataTrackerCandidateFactory.Configuration(
    testingCanonicalRoot: canonicalRoot
  )
  let bootstrap = CoreDataLocalLibraryBootstrap(
    testingReceiptDirectory: receiptDirectory,
    testingCanonicalRoot: canonicalRoot,
    prepareCandidate: {
      await preparationProbe.recordAttempt()
      try await Task.sleep(for: .milliseconds(100))
      return try CoreDataTrackerCandidateFactory.prepare(
        configuration: configuration
      )
    }
  )
  _ = await bootstrap.start()

  let results = await withTaskGroup(
    of: LocalLibraryBootstrapResult.self,
    returning: [LocalLibraryBootstrapResult].self
  ) { group in
    for _ in 0..<2 {
      group.addTask {
        await bootstrap.send(.completeOnboarding(.keepEnabled))
      }
    }
    var results: [LocalLibraryBootstrapResult] = []
    for await result in group {
      results.append(result)
    }
    return results
  }

  #expect(await preparationProbe.attemptCount == 1)
  #expect(results.count == 2)
  for result in results {
    guard case .prompt(let prompt) = result else {
      Issue.record("Concurrent completion must return one shared prompt state")
      continue
    }
    #expect(prompt.state == .firstInstallRequired)
  }
}

@Test func overlappingConflictingOnboardingCompletionPreservesFirstChoice() async throws {
  let parent = FileManager.default.temporaryDirectory.appending(
    path: "DownTimedLocalLibraryBootstrapTests-\(UUID().uuidString)",
    directoryHint: .isDirectory
  )
  let receiptDirectory = parent.appending(
    path: "DownTimedBootstrap",
    directoryHint: .isDirectory
  )
  let canonicalRoot = parent.appending(
    path: "DownTimed",
    directoryHint: .isDirectory
  )
  defer { try? FileManager.default.removeItem(at: parent) }
  try CoreDataFileProtection.createDirectory(
    at: canonicalRoot,
    withIntermediateDirectories: true
  )
  let preparationProbe = CandidatePreparationProbe()
  let configuration = CoreDataTrackerCandidateFactory.Configuration(
    testingCanonicalRoot: canonicalRoot
  )
  let bootstrap = CoreDataLocalLibraryBootstrap(
    testingReceiptDirectory: receiptDirectory,
    testingCanonicalRoot: canonicalRoot,
    prepareCandidate: {
      await preparationProbe.recordAttempt()
      try await Task.sleep(for: .milliseconds(100))
      return try CoreDataTrackerCandidateFactory.prepare(
        configuration: configuration
      )
    }
  )
  _ = await bootstrap.start()
  let first = Task {
    await bootstrap.send(.completeOnboarding(.keepEnabled))
  }
  while await preparationProbe.attemptCount == 0 {
    await Task.yield()
  }

  let conflicting = await bootstrap.send(.completeOnboarding(.optOut))
  let firstResult = await first.value

  guard case .prompt(let firstPrompt) = firstResult else {
    Issue.record("The published choice must continue to first installation")
    return
  }
  #expect(firstPrompt.state == .firstInstallRequired)
  guard case .prompt(let conflictPrompt) = conflicting else {
    Issue.record("The losing scene must receive a conflict prompt")
    return
  }
  #expect(
    conflictPrompt.state == .failed(.onboardingChoiceConflict)
  )
  #expect(await preparationProbe.attemptCount == 1)
  #expect(
    try OnboardingReceiptFileStore(directory: receiptDirectory).load()
      == .completed(
        OnboardingCompletionReceipt(privateCloudChoice: .keepEnabled)
      )
  )
}

@Test func protectedDataDeferralDoesNotTouchCanonicalRoot() async throws {
  let parent = FileManager.default.temporaryDirectory.appending(
    path: "DownTimedLocalLibraryBootstrapTests-\(UUID().uuidString)",
    directoryHint: .isDirectory
  )
  let receiptDirectory = parent.appending(
    path: "DownTimedBootstrap",
    directoryHint: .isDirectory
  )
  let canonicalRoot = parent.appending(
    path: "DownTimed",
    directoryHint: .isDirectory
  )
  defer { try? FileManager.default.removeItem(at: parent) }
  try OnboardingReceiptFileStore(directory: receiptDirectory).save(
    OnboardingCompletionReceipt(privateCloudChoice: .keepEnabled)
  )
  let configuration = CoreDataTrackerCandidateFactory.Configuration(
    testingCanonicalRoot: canonicalRoot,
    isProtectedDataAvailable: { false }
  )
  let bootstrap = CoreDataLocalLibraryBootstrap(
    testingReceiptDirectory: receiptDirectory,
    testingCanonicalRoot: canonicalRoot,
    prepareCandidate: {
      try CoreDataTrackerCandidateFactory.prepare(
        configuration: configuration
      )
    }
  )

  let result = await bootstrap.start()

  guard case .prompt(let prompt) = result else {
    Issue.record("Protected-data deferral must remain a prompt state")
    return
  }
  #expect(prompt.state == .protectedDataUnavailable)
  #expect(FileManager.default.fileExists(atPath: canonicalRoot.path) == false)
}

@Test func protectedDataRetryUsesRetainedCapability() async throws {
  let parent = FileManager.default.temporaryDirectory.appending(
    path: "DownTimedLocalLibraryBootstrapTests-\(UUID().uuidString)",
    directoryHint: .isDirectory
  )
  let receiptDirectory = parent.appending(
    path: "DownTimedBootstrap",
    directoryHint: .isDirectory
  )
  let canonicalRoot = parent.appending(
    path: "DownTimed",
    directoryHint: .isDirectory
  )
  defer { try? FileManager.default.removeItem(at: parent) }
  try OnboardingReceiptFileStore(directory: receiptDirectory).save(
    OnboardingCompletionReceipt(privateCloudChoice: .keepEnabled)
  )
  let availability = ProtectedDataAvailabilityProbe()
  let preparationProbe = CandidatePreparationProbe()
  let configuration = CoreDataTrackerCandidateFactory.Configuration(
    testingCanonicalRoot: canonicalRoot,
    isProtectedDataAvailable: { availability.isAvailable }
  )
  let bootstrap = CoreDataLocalLibraryBootstrap(
    testingReceiptDirectory: receiptDirectory,
    testingCanonicalRoot: canonicalRoot,
    prepareCandidate: {
      await preparationProbe.recordAttempt()
      return try CoreDataTrackerCandidateFactory.prepare(
        configuration: configuration
      )
    }
  )
  _ = await bootstrap.start()
  availability.makeAvailable()
  try CoreDataFileProtection.createDirectory(
    at: canonicalRoot,
    withIntermediateDirectories: true
  )

  let result = await bootstrap.send(.retryProtectedData)

  guard case .prompt(let prompt) = result else {
    Issue.record("Retry must return the next typed prompt")
    return
  }
  #expect(prompt.state == .firstInstallRequired)
  #expect(await preparationProbe.attemptCount == 1)
}

@Test func legacyFamilyMapsToReviewWithoutMutation() async throws {
  let parent = FileManager.default.temporaryDirectory.appending(
    path: "DownTimedLocalLibraryBootstrapTests-\(UUID().uuidString)",
    directoryHint: .isDirectory
  )
  let receiptDirectory = parent.appending(
    path: "DownTimedBootstrap",
    directoryHint: .isDirectory
  )
  let canonicalRoot = parent.appending(
    path: "DownTimed",
    directoryHint: .isDirectory
  )
  defer { try? FileManager.default.removeItem(at: parent) }
  try OnboardingReceiptFileStore(directory: receiptDirectory).save(
    OnboardingCompletionReceipt(privateCloudChoice: .keepEnabled)
  )
  try CoreDataFileProtection.createDirectory(
    at: canonicalRoot,
    withIntermediateDirectories: true
  )
  let legacyURL = canonicalRoot.appending(path: "DownTimedLocal.store")
  let legacyBytes = Data("legacy-must-not-change".utf8)
  try legacyBytes.write(to: legacyURL)
  let configuration = CoreDataTrackerCandidateFactory.Configuration(
    testingCanonicalRoot: canonicalRoot
  )
  let bootstrap = CoreDataLocalLibraryBootstrap(
    testingReceiptDirectory: receiptDirectory,
    testingCanonicalRoot: canonicalRoot,
    prepareCandidate: {
      try CoreDataTrackerCandidateFactory.prepare(
        configuration: configuration
      )
    }
  )

  let result = await bootstrap.start()

  guard case .prompt(let prompt) = result else {
    Issue.record("Legacy bytes must produce a review prompt")
    return
  }
  #expect(
    prompt.state
      == .legacyReviewRequired(memberNames: ["DownTimedLocal.store"])
  )
  #expect(try Data(contentsOf: legacyURL) == legacyBytes)
  #expect(throws: CoreDataDirectoryLeaseError.unavailable) {
    try CoreDataDirectoryLease.acquire(
      directory: canonicalRoot,
      mode: .exclusive
    )
  }
}

@Test func authenticatedGenerationReturnsReadyWithOnboardingResolution() async throws {
  let parent = FileManager.default.temporaryDirectory.appending(
    path: "DownTimedLocalLibraryBootstrapTests-\(UUID().uuidString)",
    directoryHint: .isDirectory
  )
  let receiptDirectory = parent.appending(
    path: "DownTimedBootstrap",
    directoryHint: .isDirectory
  )
  let canonicalRoot = parent.appending(
    path: "DownTimed",
    directoryHint: .isDirectory
  )
  defer { try? FileManager.default.removeItem(at: parent) }
  try CoreDataFileProtection.createDirectory(
    at: canonicalRoot,
    withIntermediateDirectories: true
  )
  let configuration = CoreDataTrackerCandidateFactory.Configuration(
    testingCanonicalRoot: canonicalRoot
  )
  let initialPreparation = try CoreDataTrackerCandidateFactory.prepare(
    configuration: configuration
  )
  guard case .firstInstallRequired(let authorization) = initialPreparation else {
    Issue.record("Empty canonical root must provide first-install authorization")
    return
  }
  let installedStore = try authorization.install()
  try await installedStore.close()
  try OnboardingReceiptFileStore(directory: receiptDirectory).save(
    OnboardingCompletionReceipt(privateCloudChoice: .optOut)
  )
  let bootstrap = CoreDataLocalLibraryBootstrap(
    testingReceiptDirectory: receiptDirectory,
    testingCanonicalRoot: canonicalRoot,
    prepareCandidate: {
      try CoreDataTrackerCandidateFactory.prepare(
        configuration: configuration
      )
    }
  )

  let result = await bootstrap.start()

  guard case .ready(let tracker, let onboarding) = result else {
    Issue.record("Authenticated generation must return a ready tracker")
    return
  }
  #expect(
    onboarding
      == LocalOnboardingResolution(
        contractVersion: 1,
        privateCloudChoice: .optOut
      )
  )
  let coreDataTracker = try #require(tracker as? CoreDataTrackerStore)
  #expect(throws: CoreDataDirectoryLeaseError.unavailable) {
    try CoreDataDirectoryLease.acquire(
      directory: canonicalRoot,
      mode: .exclusive
    )
  }
  try await coreDataTracker.close()
}

private actor CandidatePreparationProbe {
  private(set) var attemptCount = 0

  func recordAttempt() {
    attemptCount += 1
  }

  func prepare() throws -> CoreDataTrackerCandidatePreparation {
    attemptCount += 1
    throw CandidatePreparationProbeError.invoked
  }
}

private enum CandidatePreparationProbeError: Error {
  case invoked
  case receiptWasNotPublished
}

private final class ProtectedDataAvailabilityProbe: @unchecked Sendable {
  private let lock = NSLock()
  private var available = false

  var isAvailable: Bool {
    lock.withLock { available }
  }

  func makeAvailable() {
    lock.withLock {
      available = true
    }
  }
}
