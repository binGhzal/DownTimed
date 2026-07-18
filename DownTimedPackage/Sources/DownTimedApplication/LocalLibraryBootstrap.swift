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

public struct OnboardingReceiptRepairChallenge: Equatable, Sendable {
  public let observedByteCount: Int
  public let sha256Digest: [UInt8]

  public init(
    observedByteCount: Int,
    sha256Digest: [UInt8]
  ) {
    precondition(observedByteCount >= 0, "A receipt byte count cannot be negative.")
    precondition(sha256Digest.count == 32, "A SHA-256 digest must contain 32 bytes.")
    self.observedByteCount = observedByteCount
    self.sha256Digest = sha256Digest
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
  case onboardingRepairRequired(OnboardingReceiptRepairChallenge)
  case firstInstallRequired
  case legacyReviewRequired(memberNames: [String])
  case legacyLibraryKeptClosed(memberNames: [String])
  case protectedDataUnavailable
  case migrationRequired
  case migrationRecoveryRequired(phase: LocalLibraryMigrationRecoveryPhase)
  case generationRecoveryRequired
  case failed(LocalLibraryBootstrapFailure)
}

public enum LocalLibraryMigrationRecoveryPhase: String, Equatable, Sendable {
  case preparing
  case verified
  case adopting
  case discarding
}

public struct LocalLibraryBootstrapPrompt: Equatable, Sendable {
  public let state: LocalLibraryBootstrapState

  public init(state: LocalLibraryBootstrapState) {
    self.state = state
  }
}

public enum LocalLibraryBootstrapIntent: Equatable, Sendable {
  case completeOnboarding(PrivateCloudOnboardingChoice)
  case repairOnboarding(
    challenge: OnboardingReceiptRepairChallenge,
    privateCloudChoice: PrivateCloudOnboardingChoice
  )
  case installFirstLibrary
  case deleteReviewedLegacyLibrary
  case keepReviewedLegacyLibraryClosed
  case migrateLocalLibrary
  case discardInterruptedMigration
  case adoptVerifiedMigration
  case activateRecoveryGeneration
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
