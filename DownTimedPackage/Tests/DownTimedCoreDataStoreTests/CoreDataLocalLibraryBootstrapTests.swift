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

@Test(arguments: [
  "not-json",
  "{\"formatVersion\":2,\"onboardingContractVersion\":1,\"privateCloudChoice\":\"keepEnabled\"}",
  "{\"formatVersion\":1,\"onboardingContractVersion\":2,\"privateCloudChoice\":\"keepEnabled\"}",
])
func invalidOrUnsupportedOnboardingReceiptLeavesCanonicalRootUntouched(
  payload: String
) async throws {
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
    at: receiptDirectory,
    withIntermediateDirectories: true
  )
  try CoreDataFileProtection.createDirectory(
    at: canonicalRoot,
    withIntermediateDirectories: true
  )
  try DurableControlFile(
    url: receiptDirectory.appending(path: OnboardingReceiptFileStore.fileName)
  ).replace(with: Data(payload.utf8))
  let sentinel = canonicalRoot.appending(path: "existing-library-sentinel")
  let sentinelBytes = Data("must-remain-unchanged".utf8)
  try sentinelBytes.write(to: sentinel)
  let preparationProbe = CandidatePreparationProbe()
  let bootstrap = CoreDataLocalLibraryBootstrap(
    testingReceiptDirectory: receiptDirectory,
    testingCanonicalRoot: canonicalRoot,
    prepareCandidate: {
      try await preparationProbe.prepare()
    }
  )

  guard case .prompt(let prompt) = await bootstrap.start() else {
    Issue.record("An invalid receipt must return a prompt")
    return
  }

  guard case .onboardingRepairRequired(let challenge) = prompt.state else {
    Issue.record("An invalid receipt must expose reviewed repair")
    return
  }
  #expect(challenge.observedByteCount == Data(payload.utf8).count)
  #expect(await preparationProbe.attemptCount == 0)
  #expect(try Data(contentsOf: sentinel) == sentinelBytes)
  #expect(
    try FileManager.default.contentsOfDirectory(atPath: canonicalRoot.path)
      == ["existing-library-sentinel"]
  )
}

@Test func reviewedReceiptRepairFinishesBeforeCandidatePreparation() async throws {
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
    at: receiptDirectory,
    withIntermediateDirectories: true
  )
  try CoreDataFileProtection.createDirectory(
    at: canonicalRoot,
    withIntermediateDirectories: true
  )
  let invalidBytes = Data("unsupported-alpha-receipt".utf8)
  try DurableControlFile(
    url: receiptDirectory.appending(path: OnboardingReceiptFileStore.fileName)
  ).replace(with: invalidBytes)
  let sentinel = canonicalRoot.appending(path: "existing-library-sentinel")
  let sentinelBytes = Data("must-remain-unchanged".utf8)
  try sentinelBytes.write(to: sentinel)
  let preparationProbe = CandidatePreparationProbe()
  let bootstrap = CoreDataLocalLibraryBootstrap(
    testingReceiptDirectory: receiptDirectory,
    testingCanonicalRoot: canonicalRoot,
    prepareCandidate: {
      try await preparationProbe.prepare()
    }
  )
  guard case .prompt(let initialPrompt) = await bootstrap.start() else {
    Issue.record("An invalid receipt must enter reviewed repair")
    return
  }
  guard case .onboardingRepairRequired(let challenge) = initialPrompt.state else {
    Issue.record("An invalid receipt must expose its repair challenge")
    return
  }

  #expect(await preparationProbe.attemptCount == 0)
  #expect(try Data(contentsOf: sentinel) == sentinelBytes)

  let result = await bootstrap.send(
    .repairOnboarding(
      challenge: challenge,
      privateCloudChoice: .keepEnabled
    )
  )

  guard case .prompt(let prompt) = result else {
    Issue.record("The injected candidate failure must remain a prompt")
    return
  }
  #expect(prompt.state == .failed(.localStoreRequiresAttention))
  #expect(await preparationProbe.attemptCount == 1)
  #expect(
    try OnboardingReceiptFileStore(directory: receiptDirectory).load()
      == .completed(
        OnboardingCompletionReceipt(privateCloudChoice: .keepEnabled)
      )
  )
  #expect(try Data(contentsOf: sentinel) == sentinelBytes)
}

@Test func reviewedReceiptRepairRejectsAChangedReceiptWithoutPreparing() async throws {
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
    at: receiptDirectory,
    withIntermediateDirectories: true
  )
  let receiptURL = receiptDirectory.appending(
    path: OnboardingReceiptFileStore.fileName
  )
  try DurableControlFile(url: receiptURL).replace(
    with: Data("first-invalid-receipt".utf8)
  )
  let preparationProbe = CandidatePreparationProbe()
  let bootstrap = CoreDataLocalLibraryBootstrap(
    testingReceiptDirectory: receiptDirectory,
    testingCanonicalRoot: canonicalRoot,
    prepareCandidate: {
      try await preparationProbe.prepare()
    }
  )
  guard case .prompt(let initialPrompt) = await bootstrap.start() else {
    Issue.record("An invalid receipt must enter reviewed repair")
    return
  }
  guard case .onboardingRepairRequired(let challenge) = initialPrompt.state else {
    Issue.record("An invalid receipt must expose its repair challenge")
    return
  }
  let changedBytes = Data("changed-invalid-receipt".utf8)
  try DurableControlFile(url: receiptURL).replace(with: changedBytes)

  let result = await bootstrap.send(
    .repairOnboarding(
      challenge: challenge,
      privateCloudChoice: .optOut
    )
  )

  guard case .prompt(let prompt) = result else {
    Issue.record("A changed receipt must remain a prompt")
    return
  }
  #expect(prompt.state == .failed(.onboardingChoiceConflict))
  #expect(await preparationProbe.attemptCount == 0)
  #expect(try Data(contentsOf: receiptURL) == changedBytes)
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

@Test func protectedReceiptRetryReopensReceiptBeforePreparingCandidate() async throws {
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
  let receiptLoader = ProtectedReceiptLoader(
    completedReceipt: OnboardingCompletionReceipt(privateCloudChoice: .keepEnabled)
  )
  let preparationProbe = CandidatePreparationProbe()
  let configuration = CoreDataTrackerCandidateFactory.Configuration(
    testingCanonicalRoot: canonicalRoot
  )
  let bootstrap = CoreDataLocalLibraryBootstrap(
    testingReceiptDirectory: receiptDirectory,
    testingCanonicalRoot: canonicalRoot,
    testingReceiptLoader: {
      try receiptLoader.load()
    },
    prepareCandidate: {
      await preparationProbe.recordAttempt()
      return try CoreDataTrackerCandidateFactory.prepare(
        configuration: configuration
      )
    }
  )

  guard case .prompt(let protectedPrompt) = await bootstrap.start() else {
    Issue.record("Protected receipt bytes must defer all local preparation")
    return
  }
  #expect(protectedPrompt.state == .protectedDataUnavailable)
  #expect(await preparationProbe.attemptCount == 0)
  try CoreDataFileProtection.createDirectory(
    at: canonicalRoot,
    withIntermediateDirectories: true
  )
  receiptLoader.makeAvailable()

  guard case .prompt(let retryPrompt) = await bootstrap.send(.retryProtectedData) else {
    Issue.record("Retry must reopen the protected receipt before preparing the library")
    return
  }
  #expect(retryPrompt.state == .firstInstallRequired)
  #expect(await preparationProbe.attemptCount == 1)
}

@Test func failedProtectedDataRetryIsRepreparedBeforeExplicitRetry() async throws {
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
  let configuration = CoreDataTrackerCandidateFactory.Configuration(
    testingCanonicalRoot: canonicalRoot,
    isProtectedDataAvailable: { availability.isAvailable }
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
  _ = await bootstrap.start()
  availability.makeAvailable()

  guard case .prompt(let failedPrompt) = await bootstrap.send(.retryProtectedData) else {
    Issue.record("A failed protected-data retry must remain a safe prompt")
    return
  }
  #expect(failedPrompt.state == .failed(.localStoreRequiresAttention))
  try CoreDataFileProtection.createDirectory(
    at: canonicalRoot,
    withIntermediateDirectories: true
  )

  guard case .prompt(let retryPrompt) = await bootstrap.start() else {
    Issue.record("Explicit retry must reconstruct candidate preparation")
    return
  }
  #expect(retryPrompt.state == .firstInstallRequired)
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

@Test func keepingReviewedLegacyLibraryClosedReleasesLeaseWithoutMutation() async throws {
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
  let legacyBytes = Data("legacy-must-remain-unchanged".utf8)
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
  _ = await bootstrap.start()

  guard
    case .prompt(let keptClosedPrompt) = await bootstrap.send(
      .keepReviewedLegacyLibraryClosed
    )
  else {
    Issue.record("Keeping the reviewed family must publish a closed-library state")
    return
  }
  #expect(
    keptClosedPrompt.state
      == .legacyLibraryKeptClosed(memberNames: ["DownTimedLocal.store"])
  )
  #expect(try Data(contentsOf: legacyURL) == legacyBytes)
  let lease = try CoreDataDirectoryLease.acquire(
    directory: canonicalRoot,
    mode: .exclusive
  )
  lease.release()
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

@Test func firstInstallIntentPublishesReadyAndRetainsStore() async throws {
  let fixture = try LegacyFamilyFixture()
  defer { fixture.remove() }
  let receiptDirectory = fixture.directory.deletingLastPathComponent().appending(
    path: "DownTimedBootstrapTests-\(UUID().uuidString)",
    directoryHint: .isDirectory
  )
  defer { try? FileManager.default.removeItem(at: receiptDirectory) }
  try OnboardingReceiptFileStore(directory: receiptDirectory).save(
    OnboardingCompletionReceipt(privateCloudChoice: .optOut)
  )
  let configuration = CoreDataTrackerCandidateFactory.Configuration(
    testingCanonicalRoot: fixture.directory
  )
  let bootstrap = CoreDataLocalLibraryBootstrap(
    testingReceiptDirectory: receiptDirectory,
    testingCanonicalRoot: fixture.directory,
    prepareCandidate: {
      try CoreDataTrackerCandidateFactory.prepare(configuration: configuration)
    }
  )
  let initialResult = await bootstrap.start()
  guard case .prompt(let initialPrompt) = initialResult else {
    Issue.record("An empty canonical root must require first installation")
    return
  }
  #expect(initialPrompt.state == .firstInstallRequired)

  let installedResult = await bootstrap.send(.installFirstLibrary)

  guard case .ready(let tracker, let onboarding) = installedResult else {
    Issue.record("First installation must return the retained ready store")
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
  #expect(throws: CoreDataDirectoryLeaseError.unavailable) {
    try CoreDataDirectoryLease.acquire(
      directory: fixture.directory,
      mode: .exclusive
    )
  }
  try await #require(tracker as? CoreDataTrackerStore).close()
}

@Test func migrationAndGenerationPreparationsRemainTyped() async throws {
  let migrationFixture = try LegacyFamilyFixture()
  defer { migrationFixture.remove() }
  try migrationFixture.createBoundGeneration(version: .v1)
  let migrationReceiptDirectory = migrationFixture.directory.deletingLastPathComponent().appending(
    path: "DownTimedBootstrapTests-\(UUID().uuidString)",
    directoryHint: .isDirectory
  )
  defer { try? FileManager.default.removeItem(at: migrationReceiptDirectory) }
  try OnboardingReceiptFileStore(directory: migrationReceiptDirectory).save(
    OnboardingCompletionReceipt(privateCloudChoice: .optOut)
  )
  let migrationConfiguration = CoreDataTrackerCandidateFactory.Configuration(
    testingCanonicalRoot: migrationFixture.directory
  )
  let migrationBootstrap = CoreDataLocalLibraryBootstrap(
    testingReceiptDirectory: migrationReceiptDirectory,
    testingCanonicalRoot: migrationFixture.directory,
    prepareCandidate: {
      try CoreDataTrackerCandidateFactory.prepare(configuration: migrationConfiguration)
    }
  )

  guard case .prompt(let migrationPrompt) = await migrationBootstrap.start() else {
    Issue.record("A bound V1 generation must return a migration prompt")
    return
  }
  #expect(migrationPrompt.state == .migrationRequired)

  let recoveryFixture = try LegacyFamilyFixture()
  defer { recoveryFixture.remove() }
  try recoveryFixture.createBoundGeneration(version: .v1)
  let attempt = try #require(
    CoreDataMigrationAttempt(
      sourceGeneration: StoreGeneration(1),
      destinationGeneration: StoreGeneration(2),
      phase: .preparing,
      planIdentity: CoreDataTrackerV1ToV2MigrationPlan.identity
    )
  )
  try CoreDataMigrationAttemptStore(directory: recoveryFixture.directory).save(attempt)
  let recoveryReceiptDirectory = recoveryFixture.directory.deletingLastPathComponent().appending(
    path: "DownTimedBootstrapTests-\(UUID().uuidString)",
    directoryHint: .isDirectory
  )
  defer { try? FileManager.default.removeItem(at: recoveryReceiptDirectory) }
  try OnboardingReceiptFileStore(directory: recoveryReceiptDirectory).save(
    OnboardingCompletionReceipt(privateCloudChoice: .optOut)
  )
  let recoveryConfiguration = CoreDataTrackerCandidateFactory.Configuration(
    testingCanonicalRoot: recoveryFixture.directory
  )
  let recoveryBootstrap = CoreDataLocalLibraryBootstrap(
    testingReceiptDirectory: recoveryReceiptDirectory,
    testingCanonicalRoot: recoveryFixture.directory,
    prepareCandidate: {
      try CoreDataTrackerCandidateFactory.prepare(configuration: recoveryConfiguration)
    }
  )

  guard case .prompt(let recoveryPrompt) = await recoveryBootstrap.start() else {
    Issue.record("A pending migration must return a recovery prompt")
    return
  }
  #expect(recoveryPrompt.state == .migrationRecoveryRequired(phase: .preparing))

  let generationFixture = try LegacyFamilyFixture()
  defer { generationFixture.remove() }
  try generationFixture.createGeneration(StoreGeneration(1), version: .v2)
  try generationFixture.createGeneration(StoreGeneration(2), version: .v2)
  try StoreBindingManifestStore(directory: generationFixture.directory).save(
    StoreBindingManifest(
      activeGeneration: StoreGeneration(1),
      recoveryGeneration: StoreGeneration(2)
    )
  )
  for member in CoreDataSQLiteStoreFamily.urls(
    at: StoreGeneration(1).storeURL(in: generationFixture.directory)
  ) where FileManager.default.fileExists(atPath: member.path) {
    try FileManager.default.removeItem(at: member)
  }
  let generationReceiptDirectory = generationFixture.directory.deletingLastPathComponent()
    .appending(
      path: "DownTimedBootstrapTests-\(UUID().uuidString)",
      directoryHint: .isDirectory
    )
  defer { try? FileManager.default.removeItem(at: generationReceiptDirectory) }
  try OnboardingReceiptFileStore(directory: generationReceiptDirectory).save(
    OnboardingCompletionReceipt(privateCloudChoice: .optOut)
  )
  let generationConfiguration = CoreDataTrackerCandidateFactory.Configuration(
    testingCanonicalRoot: generationFixture.directory
  )
  let generationBootstrap = CoreDataLocalLibraryBootstrap(
    testingReceiptDirectory: generationReceiptDirectory,
    testingCanonicalRoot: generationFixture.directory,
    prepareCandidate: {
      try CoreDataTrackerCandidateFactory.prepare(configuration: generationConfiguration)
    }
  )

  guard case .prompt(let generationPrompt) = await generationBootstrap.start() else {
    Issue.record("A failed active generation must return a recovery prompt")
    return
  }
  #expect(generationPrompt.state == .generationRecoveryRequired)
}

@Test func confirmedLegacyDeletionReturnsFirstInstallRequired() async throws {
  let fixture = try LegacyFamilyFixture(member: .store)
  defer { fixture.remove() }
  let receiptDirectory = fixture.directory.deletingLastPathComponent().appending(
    path: "DownTimedBootstrapTests-\(UUID().uuidString)",
    directoryHint: .isDirectory
  )
  defer { try? FileManager.default.removeItem(at: receiptDirectory) }
  try OnboardingReceiptFileStore(directory: receiptDirectory).save(
    OnboardingCompletionReceipt(privateCloudChoice: .optOut)
  )
  let configuration = CoreDataTrackerCandidateFactory.Configuration(
    testingCanonicalRoot: fixture.directory
  )
  let bootstrap = CoreDataLocalLibraryBootstrap(
    testingReceiptDirectory: receiptDirectory,
    testingCanonicalRoot: fixture.directory,
    prepareCandidate: {
      try CoreDataTrackerCandidateFactory.prepare(configuration: configuration)
    }
  )
  guard case .prompt(let reviewPrompt) = await bootstrap.start() else {
    Issue.record("A legacy family must require review")
    return
  }
  #expect(reviewPrompt.state == .legacyReviewRequired(memberNames: ["DownTimedLocal.store"]))

  let result = await bootstrap.send(.deleteReviewedLegacyLibrary)

  guard case .prompt(let nextPrompt) = result else {
    Issue.record("Reviewed deletion must return the next typed prompt")
    return
  }
  #expect(nextPrompt.state == .firstInstallRequired)
  #expect(
    FileManager.default.fileExists(
      atPath: fixture.directory.appending(path: "DownTimedLocal.store").path
    ) == false
  )
}

@Test func migrationDiscardAndGenerationActivationUseRetainedCapabilities() async throws {
  let migrationFixture = try LegacyFamilyFixture()
  defer { migrationFixture.remove() }
  try migrationFixture.createBoundGeneration(version: .v1)
  let migrationReceiptDirectory = migrationFixture.directory.deletingLastPathComponent().appending(
    path: "DownTimedBootstrapTests-\(UUID().uuidString)",
    directoryHint: .isDirectory
  )
  defer { try? FileManager.default.removeItem(at: migrationReceiptDirectory) }
  try OnboardingReceiptFileStore(directory: migrationReceiptDirectory).save(
    OnboardingCompletionReceipt(privateCloudChoice: .optOut)
  )
  let migrationConfiguration = CoreDataTrackerCandidateFactory.Configuration(
    testingCanonicalRoot: migrationFixture.directory
  )
  let migrationBootstrap = CoreDataLocalLibraryBootstrap(
    testingReceiptDirectory: migrationReceiptDirectory,
    testingCanonicalRoot: migrationFixture.directory,
    prepareCandidate: {
      try CoreDataTrackerCandidateFactory.prepare(configuration: migrationConfiguration)
    }
  )
  _ = await migrationBootstrap.start()

  guard
    case .ready(let migratedTracker, _) = await migrationBootstrap.send(
      .migrateLocalLibrary
    )
  else {
    Issue.record("Explicit migration must return the ready migrated store")
    return
  }
  try await #require(migratedTracker as? CoreDataTrackerStore).close()

  let discardFixture = try LegacyFamilyFixture()
  defer { discardFixture.remove() }
  try discardFixture.createBoundGeneration(version: .v1)
  let attempt = try #require(
    CoreDataMigrationAttempt(
      sourceGeneration: StoreGeneration(1),
      destinationGeneration: StoreGeneration(2),
      phase: .preparing,
      planIdentity: CoreDataTrackerV1ToV2MigrationPlan.identity
    )
  )
  try CoreDataMigrationAttemptStore(directory: discardFixture.directory).save(attempt)
  let discardReceiptDirectory = discardFixture.directory.deletingLastPathComponent().appending(
    path: "DownTimedBootstrapTests-\(UUID().uuidString)",
    directoryHint: .isDirectory
  )
  defer { try? FileManager.default.removeItem(at: discardReceiptDirectory) }
  try OnboardingReceiptFileStore(directory: discardReceiptDirectory).save(
    OnboardingCompletionReceipt(privateCloudChoice: .optOut)
  )
  let discardConfiguration = CoreDataTrackerCandidateFactory.Configuration(
    testingCanonicalRoot: discardFixture.directory
  )
  let discardBootstrap = CoreDataLocalLibraryBootstrap(
    testingReceiptDirectory: discardReceiptDirectory,
    testingCanonicalRoot: discardFixture.directory,
    prepareCandidate: {
      try CoreDataTrackerCandidateFactory.prepare(configuration: discardConfiguration)
    }
  )
  _ = await discardBootstrap.start()

  guard
    case .prompt(let discardedPrompt) = await discardBootstrap.send(
      .discardInterruptedMigration
    )
  else {
    Issue.record("Discarding an unbound migration must return the migration prompt")
    return
  }
  #expect(discardedPrompt.state == .migrationRequired)

  let generationFixture = try LegacyFamilyFixture()
  defer { generationFixture.remove() }
  try generationFixture.createGeneration(StoreGeneration(1), version: .v2)
  try generationFixture.createGeneration(StoreGeneration(2), version: .v2)
  try StoreBindingManifestStore(directory: generationFixture.directory).save(
    StoreBindingManifest(
      activeGeneration: StoreGeneration(1),
      recoveryGeneration: StoreGeneration(2)
    )
  )
  for member in CoreDataSQLiteStoreFamily.urls(
    at: StoreGeneration(1).storeURL(in: generationFixture.directory)
  ) where FileManager.default.fileExists(atPath: member.path) {
    try FileManager.default.removeItem(at: member)
  }
  let generationReceiptDirectory = generationFixture.directory.deletingLastPathComponent()
    .appending(
      path: "DownTimedBootstrapTests-\(UUID().uuidString)",
      directoryHint: .isDirectory
    )
  defer { try? FileManager.default.removeItem(at: generationReceiptDirectory) }
  try OnboardingReceiptFileStore(directory: generationReceiptDirectory).save(
    OnboardingCompletionReceipt(privateCloudChoice: .optOut)
  )
  let generationConfiguration = CoreDataTrackerCandidateFactory.Configuration(
    testingCanonicalRoot: generationFixture.directory
  )
  let generationBootstrap = CoreDataLocalLibraryBootstrap(
    testingReceiptDirectory: generationReceiptDirectory,
    testingCanonicalRoot: generationFixture.directory,
    prepareCandidate: {
      try CoreDataTrackerCandidateFactory.prepare(configuration: generationConfiguration)
    }
  )
  _ = await generationBootstrap.start()

  guard
    case .ready(let recoveredTracker, _) = await generationBootstrap.send(
      .activateRecoveryGeneration
    )
  else {
    Issue.record("Explicit generation recovery must return the verified recovery store")
    return
  }
  try await #require(recoveredTracker as? CoreDataTrackerStore).close()
}

@Test func verifiedUnboundMigrationAdoptionReturnsAndRetainsReadyStore() async throws {
  let fixture = try LegacyFamilyFixture()
  defer { fixture.remove() }
  try fixture.createBoundGeneration(version: .v1)
  let manifestStore = StoreBindingManifestStore(directory: fixture.directory)
  let originalManifest = try manifestStore.load()
  let manifestURL = manifestStore.url
  #expect(
    throws: CoreDataTrackerMigrationPlanError.migrationFailed(.manifestCommitFailed)
  ) {
    try CoreDataTrackerV1ToV2MigrationPlan.migrate(
      directory: fixture.directory,
      from: StoreGeneration(1),
      to: StoreGeneration(2),
      audit: { _ in
        try FileManager.default.removeItem(at: manifestURL)
        try FileManager.default.createDirectory(
          at: manifestURL,
          withIntermediateDirectories: false
        )
      }
    )
  }
  try FileManager.default.removeItem(at: manifestURL)
  try manifestStore.save(originalManifest)
  let attemptStore = CoreDataMigrationAttemptStore(directory: fixture.directory)
  let verifiedAttempt = try attemptStore.load()
  #expect(verifiedAttempt.phase == .verified)
  #expect(verifiedAttempt.planIdentity == CoreDataTrackerV1ToV2MigrationPlan.identity)

  let receiptDirectory = fixture.directory.deletingLastPathComponent().appending(
    path: "DownTimedBootstrapTests-\(UUID().uuidString)",
    directoryHint: .isDirectory
  )
  defer { try? FileManager.default.removeItem(at: receiptDirectory) }
  try OnboardingReceiptFileStore(directory: receiptDirectory).save(
    OnboardingCompletionReceipt(privateCloudChoice: .optOut)
  )
  let configuration = CoreDataTrackerCandidateFactory.Configuration(
    testingCanonicalRoot: fixture.directory
  )
  let bootstrap = CoreDataLocalLibraryBootstrap(
    testingReceiptDirectory: receiptDirectory,
    testingCanonicalRoot: fixture.directory,
    prepareCandidate: {
      try CoreDataTrackerCandidateFactory.prepare(configuration: configuration)
    }
  )

  guard case .prompt(let recoveryPrompt) = await bootstrap.start() else {
    Issue.record("A verified unbound migration must require explicit recovery")
    return
  }
  #expect(recoveryPrompt.state == .migrationRecoveryRequired(phase: .verified))

  guard
    case .ready(let tracker, let onboarding) = await bootstrap.send(
      .adoptVerifiedMigration
    )
  else {
    Issue.record("Adopting the verified migration must return its ready store")
    return
  }
  #expect(
    onboarding
      == LocalOnboardingResolution(
        contractVersion: 1,
        privateCloudChoice: .optOut
      )
  )
  let adoptedTracker = try #require(tracker as? CoreDataTrackerStore)
  #expect(
    try await adoptedTracker.libraryHome()
      == LibraryHomeSnapshot(upNext: nil, lists: [], recentlyActive: [])
  )
  #expect(
    try manifestStore.load()
      == StoreBindingManifest(
        activeGeneration: StoreGeneration(2),
        recoveryGeneration: StoreGeneration(1)
      )
  )
  #expect(throws: CoreDataMigrationAttemptStoreError.missing) {
    try attemptStore.load()
  }

  guard case .ready(let retainedTracker, _) = await bootstrap.start() else {
    Issue.record("The adopted ready store must remain retained by the bootstrap")
    return
  }
  #expect(try #require(retainedTracker as? CoreDataTrackerStore) === adoptedTracker)
  try await adoptedTracker.close()
}

@Test func invalidIntentFailsClosedWithoutConsumingFirstInstallAuthorization() async throws {
  let fixture = try LegacyFamilyFixture()
  defer { fixture.remove() }
  let receiptDirectory = fixture.directory.deletingLastPathComponent().appending(
    path: "DownTimedBootstrapTests-\(UUID().uuidString)",
    directoryHint: .isDirectory
  )
  defer { try? FileManager.default.removeItem(at: receiptDirectory) }
  try OnboardingReceiptFileStore(directory: receiptDirectory).save(
    OnboardingCompletionReceipt(privateCloudChoice: .optOut)
  )
  let configuration = CoreDataTrackerCandidateFactory.Configuration(
    testingCanonicalRoot: fixture.directory
  )
  let bootstrap = CoreDataLocalLibraryBootstrap(
    testingReceiptDirectory: receiptDirectory,
    testingCanonicalRoot: fixture.directory,
    prepareCandidate: {
      try CoreDataTrackerCandidateFactory.prepare(configuration: configuration)
    }
  )
  guard case .prompt(let initialPrompt) = await bootstrap.start() else {
    Issue.record("An empty canonical root must retain first-install authorization")
    return
  }
  #expect(initialPrompt.state == .firstInstallRequired)

  guard case .prompt(let invalidPrompt) = await bootstrap.send(.migrateLocalLibrary) else {
    Issue.record("An invalid state transition must fail closed")
    return
  }
  #expect(invalidPrompt.state == .failed(.localStoreRequiresAttention))

  guard case .ready(let tracker, _) = await bootstrap.send(.installFirstLibrary) else {
    Issue.record("The invalid intent must not consume first-install authorization")
    return
  }
  #expect(
    try await tracker.libraryHome()
      == LibraryHomeSnapshot(upNext: nil, lists: [], recentlyActive: [])
  )
  try await #require(tracker as? CoreDataTrackerStore).close()
}

@Test func failedFirstInstallCapabilityIsRepreparedBeforeExplicitRetry() async throws {
  let fixture = try LegacyFamilyFixture()
  defer { fixture.remove() }
  let receiptDirectory = fixture.directory.deletingLastPathComponent().appending(
    path: "DownTimedBootstrapTests-\(UUID().uuidString)",
    directoryHint: .isDirectory
  )
  defer { try? FileManager.default.removeItem(at: receiptDirectory) }
  try OnboardingReceiptFileStore(directory: receiptDirectory).save(
    OnboardingCompletionReceipt(privateCloudChoice: .optOut)
  )
  let interruption = FirstInstallInterruptionOnce(
    boundary: .generationPrepared
  )
  let configuration = CoreDataTrackerCandidateFactory.Configuration(
    testingCanonicalRoot: fixture.directory,
    firstInstallBoundaryObserver: { boundary in
      try interruption.observe(boundary)
    }
  )
  let bootstrap = CoreDataLocalLibraryBootstrap(
    testingReceiptDirectory: receiptDirectory,
    testingCanonicalRoot: fixture.directory,
    prepareCandidate: {
      try CoreDataTrackerCandidateFactory.prepare(configuration: configuration)
    }
  )
  _ = await bootstrap.start()

  let interruptedResult = await bootstrap.send(.installFirstLibrary)

  guard case .prompt(let interruptedPrompt) = interruptedResult else {
    Issue.record("Interrupted installation must return a safe prompt")
    return
  }
  #expect(interruptedPrompt.state == .failed(.localStoreRequiresAttention))

  let retryPreparation = await bootstrap.start()
  guard case .prompt(let retryPrompt) = retryPreparation else {
    Issue.record("Retry must reconstruct the durable first-install capability")
    return
  }
  #expect(retryPrompt.state == .firstInstallRequired)

  let retryResult = await bootstrap.send(.installFirstLibrary)
  guard case .ready(let tracker, _) = retryResult else {
    Issue.record("Reconstructed first-install capability must finish installation")
    return
  }
  #expect(
    try await tracker.libraryHome()
      == LibraryHomeSnapshot(upNext: nil, lists: [], recentlyActive: [])
  )
  try await #require(tracker as? CoreDataTrackerStore).close()
}

private final class FirstInstallInterruptionOnce: @unchecked Sendable {
  private let boundary: CoreDataTrackerFirstInstallBoundary
  private let lock = NSLock()
  private var hasInterrupted = false

  init(boundary: CoreDataTrackerFirstInstallBoundary) {
    self.boundary = boundary
  }

  func observe(_ observedBoundary: CoreDataTrackerFirstInstallBoundary) throws {
    lock.lock()
    defer { lock.unlock() }
    guard observedBoundary == boundary, hasInterrupted == false else { return }
    hasInterrupted = true
    throw FirstInstallBootstrapInterruption()
  }
}

private struct FirstInstallBootstrapInterruption: Error {}

private final class ProtectedReceiptLoader: @unchecked Sendable {
  private let completedReceipt: OnboardingCompletionReceipt
  private let lock = NSLock()
  private var isAvailable = false

  init(completedReceipt: OnboardingCompletionReceipt) {
    self.completedReceipt = completedReceipt
  }

  func makeAvailable() {
    lock.withLock {
      isAvailable = true
    }
  }

  func load() throws -> OnboardingReceiptFileStoreLoadResult {
    try lock.withLock {
      guard isAvailable else {
        throw OnboardingReceiptFileStoreError.protectedDataUnavailable
      }
      return .completed(completedReceipt)
    }
  }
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
