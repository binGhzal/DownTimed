import DownTimedApplication

public enum RootPhase: Equatable, Sendable {
  case launching
  case onboarding
  case onboardingRepairRequired(OnboardingReceiptRepairChallenge)
  case installingLocalLibrary
  case legacyReviewRequired(memberNames: [String])
  case legacyLibraryKeptClosed(memberNames: [String])
  case protectedDataUnavailable
  case migrationRequired
  case migrationRecoveryRequired(phase: LocalLibraryMigrationRecoveryPhase)
  case generationRecoveryRequired
  case readyLocal
  case failed(reason: LocalLibraryBootstrapFailure)
}
