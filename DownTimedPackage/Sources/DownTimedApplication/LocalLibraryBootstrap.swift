import DownTimedDomain

public struct LocalOnboardingResolution: Equatable, Sendable {
  public let contractVersion: Int
  public let privateCloudChoice: PrivateCloudOnboardingChoice

  public init(
    contractVersion: Int,
    privateCloudChoice: PrivateCloudOnboardingChoice
  ) {
    self.contractVersion = contractVersion
    self.privateCloudChoice = privateCloudChoice
  }
}

public enum LocalLibraryBootstrapFailure: Equatable, Sendable {
  case onboardingChoiceConflict
  case onboardingReceiptRequiresAttention
  case localStoreRequiresAttention
  case temporarilyUnavailable
}

public enum LocalLibraryBootstrapState: Equatable, Sendable {
  case onboardingRequired
  case firstInstallRequired
  case legacyReviewRequired(memberNames: [String])
  case protectedDataUnavailable
  case failed(LocalLibraryBootstrapFailure)
}

public struct LocalLibraryBootstrapPrompt: Equatable, Sendable {
  public let state: LocalLibraryBootstrapState

  public init(state: LocalLibraryBootstrapState) {
    self.state = state
  }
}

public enum LocalLibraryBootstrapIntent: Equatable, Sendable {
  case completeOnboarding(PrivateCloudOnboardingChoice)
  case retryProtectedData
}

public enum LocalLibraryBootstrapResult: Sendable {
  case prompt(LocalLibraryBootstrapPrompt)
  case ready(
    tracker: any TrackerServicing,
    onboarding: LocalOnboardingResolution
  )
}

public protocol LocalLibraryBootstrapping: Sendable {
  func start() async -> LocalLibraryBootstrapResult
  func send(_ intent: LocalLibraryBootstrapIntent) async
    -> LocalLibraryBootstrapResult
}
