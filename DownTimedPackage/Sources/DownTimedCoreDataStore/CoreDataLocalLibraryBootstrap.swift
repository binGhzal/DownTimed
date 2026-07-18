import DownTimedApplication
import Foundation

public actor CoreDataLocalLibraryBootstrap: LocalLibraryBootstrapping {
  private let receiptStore: OnboardingReceiptFileStore
  private let loadReceipt: @Sendable () throws -> OnboardingReceiptFileStoreLoadResult
  private let prepareCandidate: @Sendable () async throws -> CoreDataTrackerCandidatePreparation
  private var currentPreparation: CoreDataTrackerCandidatePreparation?
  private var currentOnboardingResolution: LocalOnboardingResolution?
  private var currentRepairObservation: OnboardingReceiptRepairObservation?
  private var inFlightPreparation: Task<CoreDataTrackerCandidatePreparation, any Error>?
  private var mayRetryReceiptRead: Bool

  public static func production(
    isProtectedDataAvailable: @escaping @Sendable () -> Bool,
    now: @escaping @Sendable () -> Date = { .now },
    timeZone: TimeZone = .current,
    projectionLimit: Int = 500,
    fetchBatchSize: Int = 50
  ) -> any LocalLibraryBootstrapping {
    production(
      applicationSupportDirectoryProvider: {
        try FileManager.default.url(
          for: .applicationSupportDirectory,
          in: .userDomainMask,
          appropriateFor: nil,
          create: false
        )
      },
      isProtectedDataAvailable: isProtectedDataAvailable,
      now: now,
      timeZone: timeZone,
      projectionLimit: projectionLimit,
      fetchBatchSize: fetchBatchSize
    )
  }

  static func production(
    applicationSupportDirectoryProvider:
      @escaping @Sendable () throws -> URL,
    isProtectedDataAvailable: @escaping @Sendable () -> Bool,
    now: @escaping @Sendable () -> Date = { .now },
    timeZone: TimeZone = .current,
    projectionLimit: Int = 500,
    fetchBatchSize: Int = 50
  ) -> any LocalLibraryBootstrapping {
    CoreDataProductionLocalLibraryBootstrap(
      applicationSupportDirectoryProvider: applicationSupportDirectoryProvider,
      isProtectedDataAvailable: isProtectedDataAvailable,
      now: now,
      timeZone: timeZone,
      projectionLimit: projectionLimit,
      fetchBatchSize: fetchBatchSize
    )
  }

  static func production(
    applicationSupportDirectory: URL,
    isProtectedDataAvailable: @escaping @Sendable () -> Bool,
    now: @escaping @Sendable () -> Date = { .now },
    timeZone: TimeZone = .current,
    projectionLimit: Int = 500,
    fetchBatchSize: Int = 50
  ) -> CoreDataLocalLibraryBootstrap {
    let configuration = CoreDataTrackerCandidateFactory.Configuration.production(
      applicationSupportDirectory: applicationSupportDirectory,
      isProtectedDataAvailable: isProtectedDataAvailable,
      now: now,
      timeZone: timeZone,
      projectionLimit: projectionLimit,
      fetchBatchSize: fetchBatchSize
    )
    return CoreDataLocalLibraryBootstrap(
      receiptDirectory: applicationSupportDirectory.appending(
        path: "DownTimedBootstrap",
        directoryHint: .isDirectory
      ),
      canonicalRoot: applicationSupportDirectory.appending(
        path: "DownTimed",
        directoryHint: .isDirectory
      ),
      prepareCandidate: {
        try CoreDataTrackerCandidateFactory.prepare(configuration: configuration)
      }
    )
  }

  init(
    testingReceiptDirectory: URL,
    testingCanonicalRoot: URL,
    testingReceiptLoader:
      (@Sendable () throws -> OnboardingReceiptFileStoreLoadResult)? = nil,
    prepareCandidate:
      @escaping @Sendable () async throws -> CoreDataTrackerCandidatePreparation
  ) {
    self.init(
      receiptDirectory: testingReceiptDirectory,
      canonicalRoot: testingCanonicalRoot,
      receiptLoader: testingReceiptLoader,
      prepareCandidate: prepareCandidate
    )
  }

  private init(
    receiptDirectory: URL,
    canonicalRoot: URL,
    receiptLoader:
      (@Sendable () throws -> OnboardingReceiptFileStoreLoadResult)? = nil,
    prepareCandidate:
      @escaping @Sendable () async throws -> CoreDataTrackerCandidatePreparation
  ) {
    let receiptDirectory = receiptDirectory.standardizedFileURL
    let canonicalRoot = canonicalRoot.standardizedFileURL
    precondition(
      receiptDirectory.deletingLastPathComponent()
        == canonicalRoot.deletingLastPathComponent(),
      "Receipt and canonical roots must be siblings."
    )
    precondition(
      receiptDirectory != canonicalRoot,
      "Receipt and canonical roots must be distinct."
    )
    let receiptStore = OnboardingReceiptFileStore(directory: receiptDirectory)
    self.receiptStore = receiptStore
    loadReceipt = receiptLoader ?? { try receiptStore.load() }
    self.prepareCandidate = prepareCandidate
    currentPreparation = nil
    currentOnboardingResolution = nil
    currentRepairObservation = nil
    inFlightPreparation = nil
    mayRetryReceiptRead = false
  }

  public func start() async -> LocalLibraryBootstrapResult {
    mayRetryReceiptRead = false
    let receiptResult: OnboardingReceiptFileStoreLoadResult
    do {
      receiptResult = try loadReceipt()
    } catch let error as OnboardingReceiptFileStoreError {
      mayRetryReceiptRead = error == .protectedDataUnavailable
      return .prompt(LocalLibraryBootstrapPrompt(state: state(for: error)))
    } catch {
      return .prompt(
        LocalLibraryBootstrapPrompt(
          state: .failed(.onboardingReceiptRequiresAttention)
        )
      )
    }

    switch receiptResult {
    case .missing:
      currentRepairObservation = nil
      return .prompt(LocalLibraryBootstrapPrompt(state: .onboardingRequired))
    case .completed(let receipt):
      currentRepairObservation = nil
      currentOnboardingResolution = LocalOnboardingResolution(
        contractVersion: receipt.onboardingContractVersion,
        privateCloudChoice: receipt.privateCloudChoice
      )
      return await prepareLocalLibraryIfNeeded()
    case .repairRequired(let observation):
      currentRepairObservation = observation
      return .prompt(
        LocalLibraryBootstrapPrompt(
          state: .onboardingRepairRequired(observation.challenge)
        )
      )
    }
  }

  public func send(
    _ intent: LocalLibraryBootstrapIntent
  ) async -> LocalLibraryBootstrapResult {
    switch intent {
    case .completeOnboarding(let privateCloudChoice):
      do {
        try receiptStore.save(
          OnboardingCompletionReceipt(
            privateCloudChoice: privateCloudChoice
          )
        )
      } catch let error as OnboardingReceiptFileStoreError {
        return .prompt(LocalLibraryBootstrapPrompt(state: state(for: error)))
      } catch {
        return .prompt(
          LocalLibraryBootstrapPrompt(
            state: .failed(.onboardingReceiptRequiresAttention)
          )
        )
      }
      return await start()
    case .repairOnboarding(let challenge, let privateCloudChoice):
      guard
        let currentRepairObservation,
        currentRepairObservation.challenge == challenge
      else {
        return .prompt(
          LocalLibraryBootstrapPrompt(
            state: .failed(.onboardingChoiceConflict)
          )
        )
      }
      do {
        try receiptStore.repair(
          currentRepairObservation,
          with: OnboardingCompletionReceipt(
            privateCloudChoice: privateCloudChoice
          )
        )
      } catch let error as OnboardingReceiptFileStoreError {
        if error == .receiptChanged {
          self.currentRepairObservation = nil
        }
        return .prompt(LocalLibraryBootstrapPrompt(state: state(for: error)))
      } catch {
        return .prompt(
          LocalLibraryBootstrapPrompt(
            state: .failed(.onboardingReceiptRequiresAttention)
          )
        )
      }
      self.currentRepairObservation = nil
      return await start()
    case .installFirstLibrary:
      guard
        case .firstInstallRequired(let authorization)? = currentPreparation
      else {
        return .prompt(
          LocalLibraryBootstrapPrompt(
            state: .failed(.localStoreRequiresAttention)
          )
        )
      }
      do {
        let store = try authorization.install()
        let preparation = CoreDataTrackerCandidatePreparation.ready(store)
        currentPreparation = preparation
        return result(for: preparation)
      } catch {
        currentPreparation = nil
        return localStoreFailure()
      }
    case .deleteReviewedLegacyLibrary:
      guard case .legacyReviewRequired(let review)? = currentPreparation else {
        return localStoreFailure()
      }
      do {
        try review.confirmDeletion()
        currentPreparation = nil
        return await prepareLocalLibraryIfNeeded()
      } catch {
        currentPreparation = nil
        return localStoreFailure()
      }
    case .keepReviewedLegacyLibraryClosed:
      guard case .legacyReviewRequired(let review)? = currentPreparation else {
        return localStoreFailure()
      }
      let memberNames = review.memberNames
      review.cancel()
      currentPreparation = nil
      return .prompt(
        LocalLibraryBootstrapPrompt(
          state: .legacyLibraryKeptClosed(memberNames: memberNames)
        )
      )
    case .migrateLocalLibrary:
      guard case .migrationRequired(let authorization)? = currentPreparation else {
        return localStoreFailure()
      }
      do {
        let store = try authorization.migrate()
        let preparation = CoreDataTrackerCandidatePreparation.ready(store)
        currentPreparation = preparation
        return result(for: preparation)
      } catch {
        currentPreparation = nil
        return localStoreFailure()
      }
    case .discardInterruptedMigration:
      guard case .migrationRecoveryRequired(let recovery)? = currentPreparation else {
        return localStoreFailure()
      }
      do {
        let preparation = try recovery.discard()
        currentPreparation = preparation
        return result(for: preparation)
      } catch {
        currentPreparation = nil
        return localStoreFailure()
      }
    case .adoptVerifiedMigration:
      guard case .migrationRecoveryRequired(let recovery)? = currentPreparation else {
        return localStoreFailure()
      }
      do {
        let store = try recovery.adoptVerified()
        let preparation = CoreDataTrackerCandidatePreparation.ready(store)
        currentPreparation = preparation
        return result(for: preparation)
      } catch {
        currentPreparation = nil
        return localStoreFailure()
      }
    case .activateRecoveryGeneration:
      guard case .generationRecoveryRequired(let recovery)? = currentPreparation else {
        return localStoreFailure()
      }
      do {
        let store = try recovery.activateRecoveryGeneration()
        let preparation = CoreDataTrackerCandidatePreparation.ready(store)
        currentPreparation = preparation
        return result(for: preparation)
      } catch {
        currentPreparation = nil
        return localStoreFailure()
      }
    case .retryProtectedData:
      if mayRetryReceiptRead {
        return await start()
      }
      guard
        case .protectedDataUnavailable(let retry)? = currentPreparation
      else {
        return .prompt(
          LocalLibraryBootstrapPrompt(
            state: .failed(.localStoreRequiresAttention)
          )
        )
      }
      do {
        let preparation = try retry.retry()
        currentPreparation = preparation
        return result(for: preparation)
      } catch {
        currentPreparation = nil
        return localStoreFailure()
      }
    }
  }

  private func localStoreFailure() -> LocalLibraryBootstrapResult {
    .prompt(
      LocalLibraryBootstrapPrompt(
        state: .failed(.localStoreRequiresAttention)
      )
    )
  }

  private func prepareLocalLibraryIfNeeded() async
    -> LocalLibraryBootstrapResult
  {
    if let currentPreparation {
      return result(for: currentPreparation)
    }

    let task: Task<CoreDataTrackerCandidatePreparation, any Error>
    if let inFlightPreparation {
      task = inFlightPreparation
    } else {
      let newTask = Task.detached(priority: .userInitiated) {
        try await self.prepareCandidate()
      }
      inFlightPreparation = newTask
      task = newTask
    }

    do {
      let preparation = try await task.value
      if currentPreparation == nil {
        currentPreparation = preparation
      }
      inFlightPreparation = nil
      return result(for: currentPreparation ?? preparation)
    } catch {
      inFlightPreparation = nil
      return .prompt(
        LocalLibraryBootstrapPrompt(
          state: .failed(.localStoreRequiresAttention)
        )
      )
    }
  }

  private func result(
    for preparation: CoreDataTrackerCandidatePreparation
  ) -> LocalLibraryBootstrapResult {
    switch preparation {
    case .firstInstallRequired:
      return .prompt(
        LocalLibraryBootstrapPrompt(state: .firstInstallRequired)
      )
    case .legacyReviewRequired(let review):
      return .prompt(
        LocalLibraryBootstrapPrompt(
          state: .legacyReviewRequired(memberNames: review.memberNames)
        )
      )
    case .protectedDataUnavailable:
      return .prompt(
        LocalLibraryBootstrapPrompt(state: .protectedDataUnavailable)
      )
    case .migrationRequired:
      return .prompt(
        LocalLibraryBootstrapPrompt(state: .migrationRequired)
      )
    case .migrationRecoveryRequired(let recovery):
      return .prompt(
        LocalLibraryBootstrapPrompt(
          state: .migrationRecoveryRequired(
            phase: LocalLibraryMigrationRecoveryPhase(recovery.phase)
          )
        )
      )
    case .generationRecoveryRequired:
      return .prompt(
        LocalLibraryBootstrapPrompt(state: .generationRecoveryRequired)
      )
    case .ready(let store):
      guard let currentOnboardingResolution else {
        return .prompt(
          LocalLibraryBootstrapPrompt(
            state: .failed(.onboardingReceiptRequiresAttention)
          )
        )
      }
      return .ready(
        tracker: store,
        onboarding: currentOnboardingResolution
      )
    }
  }

  private func state(
    for error: OnboardingReceiptFileStoreError
  ) -> LocalLibraryBootstrapState {
    switch error {
    case .conflictingReceipt, .receiptChanged:
      return .failed(.onboardingChoiceConflict)
    case .protectedDataUnavailable:
      return .protectedDataUnavailable
    case .temporarilyUnavailable:
      return .failed(.temporarilyUnavailable)
    case .invalidReceipt, .unableToWrite:
      return .failed(.onboardingReceiptRequiresAttention)
    }
  }
}

private actor CoreDataProductionLocalLibraryBootstrap: LocalLibraryBootstrapping {
  private let applicationSupportDirectoryProvider: @Sendable () throws -> URL
  private let isProtectedDataAvailable: @Sendable () -> Bool
  private let now: @Sendable () -> Date
  private let timeZone: TimeZone
  private let projectionLimit: Int
  private let fetchBatchSize: Int
  private var resolvedBootstrap: CoreDataLocalLibraryBootstrap?

  init(
    applicationSupportDirectoryProvider:
      @escaping @Sendable () throws -> URL,
    isProtectedDataAvailable: @escaping @Sendable () -> Bool,
    now: @escaping @Sendable () -> Date,
    timeZone: TimeZone,
    projectionLimit: Int,
    fetchBatchSize: Int
  ) {
    self.applicationSupportDirectoryProvider = applicationSupportDirectoryProvider
    self.isProtectedDataAvailable = isProtectedDataAvailable
    self.now = now
    self.timeZone = timeZone
    self.projectionLimit = projectionLimit
    self.fetchBatchSize = fetchBatchSize
    resolvedBootstrap = nil
  }

  func start() async -> LocalLibraryBootstrapResult {
    let bootstrap: CoreDataLocalLibraryBootstrap
    if let resolvedBootstrap {
      bootstrap = resolvedBootstrap
    } else {
      let applicationSupportDirectory: URL
      do {
        applicationSupportDirectory = try applicationSupportDirectoryProvider()
      } catch {
        return localStoreFailure()
      }
      let newBootstrap = CoreDataLocalLibraryBootstrap.production(
        applicationSupportDirectory: applicationSupportDirectory,
        isProtectedDataAvailable: isProtectedDataAvailable,
        now: now,
        timeZone: timeZone,
        projectionLimit: projectionLimit,
        fetchBatchSize: fetchBatchSize
      )
      resolvedBootstrap = newBootstrap
      bootstrap = newBootstrap
    }
    return await bootstrap.start()
  }

  func send(
    _ intent: LocalLibraryBootstrapIntent
  ) async -> LocalLibraryBootstrapResult {
    guard let resolvedBootstrap else { return localStoreFailure() }
    return await resolvedBootstrap.send(intent)
  }

  private func localStoreFailure() -> LocalLibraryBootstrapResult {
    .prompt(
      LocalLibraryBootstrapPrompt(
        state: .failed(.localStoreRequiresAttention)
      )
    )
  }
}

extension LocalLibraryMigrationRecoveryPhase {
  fileprivate init(_ phase: CoreDataMigrationAttemptPhase) {
    switch phase {
    case .preparing:
      self = .preparing
    case .verified:
      self = .verified
    case .adopting:
      self = .adopting
    case .discarding:
      self = .discarding
    }
  }
}
