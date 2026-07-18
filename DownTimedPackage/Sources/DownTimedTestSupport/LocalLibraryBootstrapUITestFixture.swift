import DownTimedApplication
import DownTimedDomain

public actor LocalLibraryBootstrapUITestFixture: LocalLibraryBootstrapping {
  public enum Scenario: String, CaseIterable, Sendable {
    case requiredOnboarding = "-DownTimedUITestBootstrapOnboardingRequired"
    case receiptRepair = "-DownTimedUITestBootstrapReceiptRepair"
    case legacyReview = "-DownTimedUITestBootstrapLegacyReview"
    case protectedData = "-DownTimedUITestBootstrapProtectedDataUnavailable"
    case verifiedMigrationRecovery = "-DownTimedUITestBootstrapVerifiedMigrationRecovery"
    case generationRecovery = "-DownTimedUITestBootstrapGenerationRecovery"
    case retryableLocalStoreFailure = "-DownTimedUITestBootstrapRetryableLocalStoreFailure"

    public static func selected(from arguments: [String]) -> Self? {
      let matches = allCases.filter { arguments.contains($0.rawValue) }
      precondition(
        matches.count <= 1,
        "Select at most one DownTimed UI-test bootstrap scenario."
      )
      return matches.first
    }
  }

  private enum Stage {
    case onboardingRequired
    case onboardingRepairRequired
    case firstInstallRequired(PrivateCloudOnboardingChoice)
    case legacyReview
    case legacyLibraryKeptClosed
    case protectedDataUnavailable
    case verifiedMigrationRecovery
    case generationRecovery
    case migrationRequired
    case retryableLocalStoreFailure
    case retryableLocalStoreFailurePresented
    case ready(PrivateCloudOnboardingChoice)
  }

  private static let onboardingContractVersion = 1
  private static let legacyMemberNames = ["DownTimedLocal.store"]
  private static let receiptRepairChallenge = OnboardingReceiptRepairChallenge(
    observedByteCount: 25,
    sha256Digest: Array(repeating: 23, count: 32)
  )

  private let tracker: InMemoryTrackerService
  private var stage: Stage

  public init(scenario: Scenario) {
    tracker = InMemoryTrackerService(fixture: PreviewFixture.canonical)
    switch scenario {
    case .requiredOnboarding:
      stage = .onboardingRequired
    case .receiptRepair:
      stage = .onboardingRepairRequired
    case .legacyReview:
      stage = .legacyReview
    case .protectedData:
      stage = .protectedDataUnavailable
    case .verifiedMigrationRecovery:
      stage = .verifiedMigrationRecovery
    case .generationRecovery:
      stage = .generationRecovery
    case .retryableLocalStoreFailure:
      stage = .retryableLocalStoreFailure
    }
  }

  public func start() async -> LocalLibraryBootstrapResult {
    switch stage {
    case .onboardingRequired:
      return prompt(.onboardingRequired)
    case .onboardingRepairRequired:
      return prompt(
        .onboardingRepairRequired(Self.receiptRepairChallenge)
      )
    case .firstInstallRequired:
      return prompt(.firstInstallRequired)
    case .legacyReview:
      return legacyReviewPrompt()
    case .legacyLibraryKeptClosed:
      stage = .legacyReview
      return legacyReviewPrompt()
    case .protectedDataUnavailable:
      return prompt(.protectedDataUnavailable)
    case .verifiedMigrationRecovery:
      return prompt(.migrationRecoveryRequired(phase: .verified))
    case .generationRecovery:
      return prompt(.generationRecoveryRequired)
    case .migrationRequired:
      return prompt(.migrationRequired)
    case .retryableLocalStoreFailure:
      stage = .retryableLocalStoreFailurePresented
      return prompt(.failed(.localStoreRequiresAttention))
    case .retryableLocalStoreFailurePresented:
      return ready(privateCloudChoice: .optOut)
    case .ready(let privateCloudChoice):
      return readyResult(privateCloudChoice: privateCloudChoice)
    }
  }

  public func send(
    _ intent: LocalLibraryBootstrapIntent
  ) async -> LocalLibraryBootstrapResult {
    switch (stage, intent) {
    case (.onboardingRequired, .completeOnboarding(let privateCloudChoice)):
      stage = .firstInstallRequired(privateCloudChoice)
      return prompt(.firstInstallRequired)

    case (
      .onboardingRepairRequired,
      .repairOnboarding(
        challenge: let challenge,
        privateCloudChoice: let privateCloudChoice
      )
    ):
      precondition(
        challenge == Self.receiptRepairChallenge,
        "Receipt repair must retain the presented challenge."
      )
      stage = .firstInstallRequired(privateCloudChoice)
      return prompt(.firstInstallRequired)

    case (.firstInstallRequired(let privateCloudChoice), .installFirstLibrary):
      return ready(privateCloudChoice: privateCloudChoice)

    case (.legacyReview, .keepReviewedLegacyLibraryClosed):
      stage = .legacyLibraryKeptClosed
      return prompt(
        .legacyLibraryKeptClosed(memberNames: Self.legacyMemberNames)
      )

    case (.legacyReview, .deleteReviewedLegacyLibrary):
      stage = .firstInstallRequired(.optOut)
      return prompt(.firstInstallRequired)

    case (.protectedDataUnavailable, .retryProtectedData):
      return ready(privateCloudChoice: .optOut)

    case (.verifiedMigrationRecovery, .adoptVerifiedMigration):
      return ready(privateCloudChoice: .optOut)

    case (.verifiedMigrationRecovery, .discardInterruptedMigration):
      stage = .migrationRequired
      return prompt(.migrationRequired)

    case (.generationRecovery, .activateRecoveryGeneration):
      return ready(privateCloudChoice: .optOut)

    case (.migrationRequired, .migrateLocalLibrary):
      return ready(privateCloudChoice: .optOut)

    default:
      preconditionFailure(
        "UI-test bootstrap received an intent that is invalid for its current state."
      )
    }
  }

  private func legacyReviewPrompt() -> LocalLibraryBootstrapResult {
    prompt(.legacyReviewRequired(memberNames: Self.legacyMemberNames))
  }

  private func ready(
    privateCloudChoice: PrivateCloudOnboardingChoice
  ) -> LocalLibraryBootstrapResult {
    stage = .ready(privateCloudChoice)
    return readyResult(privateCloudChoice: privateCloudChoice)
  }

  private func readyResult(
    privateCloudChoice: PrivateCloudOnboardingChoice
  ) -> LocalLibraryBootstrapResult {
    .ready(
      tracker: tracker,
      onboarding: LocalOnboardingResolution(
        contractVersion: Self.onboardingContractVersion,
        privateCloudChoice: privateCloudChoice
      )
    )
  }

  private func prompt(
    _ state: LocalLibraryBootstrapState
  ) -> LocalLibraryBootstrapResult {
    .prompt(LocalLibraryBootstrapPrompt(state: state))
  }
}
