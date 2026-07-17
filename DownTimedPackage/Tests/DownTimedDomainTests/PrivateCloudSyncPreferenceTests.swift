import Testing

@testable import DownTimedDomain

@Test func privateCloudIntentDefaultsOnButWaitsForDisclosure() {
  let preference = PrivateCloudSyncPreference.initial

  #expect(PrivateCloudSyncPreference.defaultOnboardingChoice == .keepEnabled)
  #expect(preference.state == .awaitingDisclosure)
  #expect(preference.mayAttemptReplication == false)
}

@Test func keepingDefaultAfterDisclosureAllowsReplication() throws {
  let preference = try PrivateCloudSyncPreference.initial
    .resolvingOnboarding(choice: .keepEnabled)

  #expect(preference.state == .enabled)
  #expect(preference.mayAttemptReplication)
}

@Test func explicitOptOutAcknowledgesDisclosureAndBlocksReplication() throws {
  let preference = try PrivateCloudSyncPreference.initial
    .resolvingOnboarding(choice: .optOut)

  #expect(preference.state == .optedOut)
  #expect(preference.mayAttemptReplication == false)
}

@Test func onboardingCannotReplayAfterExplicitOptOut() throws {
  let preference = try PrivateCloudSyncPreference.initial
    .resolvingOnboarding(choice: .optOut)

  #expect(throws: PrivateCloudSyncPreferenceTransitionError.onboardingAlreadyResolved) {
    try preference.resolvingOnboarding(choice: .keepEnabled)
  }
}

@Test func onboardingCannotReplayAfterKeepingTheDefault() throws {
  let preference = try PrivateCloudSyncPreference.initial
    .resolvingOnboarding(choice: .keepEnabled)

  #expect(throws: PrivateCloudSyncPreferenceTransitionError.onboardingAlreadyResolved) {
    try preference.resolvingOnboarding(choice: .optOut)
  }
}
