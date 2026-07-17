import DownTimedApplication
import Foundation

public actor CoreDataLocalLibraryBootstrap: LocalLibraryBootstrapping {
  private let receiptStore: OnboardingReceiptFileStore
  private let prepareCandidate: @Sendable () async throws -> CoreDataTrackerCandidatePreparation
  private var currentPreparation: CoreDataTrackerCandidatePreparation?
  private var currentOnboardingResolution: LocalOnboardingResolution?
  private var inFlightPreparation: Task<CoreDataTrackerCandidatePreparation, any Error>?

  init(
    testingReceiptDirectory: URL,
    testingCanonicalRoot: URL,
    prepareCandidate:
      @escaping @Sendable () async throws -> CoreDataTrackerCandidatePreparation
  ) {
    let receiptDirectory = testingReceiptDirectory.standardizedFileURL
    let canonicalRoot = testingCanonicalRoot.standardizedFileURL
    precondition(
      receiptDirectory.deletingLastPathComponent()
        == canonicalRoot.deletingLastPathComponent(),
      "Receipt and canonical roots must be siblings."
    )
    precondition(
      receiptDirectory != canonicalRoot,
      "Receipt and canonical roots must be distinct."
    )
    receiptStore = OnboardingReceiptFileStore(directory: receiptDirectory)
    self.prepareCandidate = prepareCandidate
    currentPreparation = nil
    currentOnboardingResolution = nil
    inFlightPreparation = nil
  }

  public func start() async -> LocalLibraryBootstrapResult {
    let receiptResult: OnboardingReceiptFileStoreLoadResult
    do {
      receiptResult = try receiptStore.load()
    } catch let error as OnboardingReceiptFileStoreError {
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
      return .prompt(LocalLibraryBootstrapPrompt(state: .onboardingRequired))
    case .completed(let receipt):
      currentOnboardingResolution = LocalOnboardingResolution(
        contractVersion: receipt.onboardingContractVersion,
        privateCloudChoice: receipt.privateCloudChoice
      )
      return await prepareLocalLibraryIfNeeded()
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
    case .retryProtectedData:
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
        return .prompt(
          LocalLibraryBootstrapPrompt(
            state: .failed(.localStoreRequiresAttention)
          )
        )
      }
    }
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
    default:
      return .prompt(
        LocalLibraryBootstrapPrompt(
          state: .failed(.localStoreRequiresAttention)
        )
      )
    }
  }

  private func state(
    for error: OnboardingReceiptFileStoreError
  ) -> LocalLibraryBootstrapState {
    switch error {
    case .conflictingReceipt:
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
