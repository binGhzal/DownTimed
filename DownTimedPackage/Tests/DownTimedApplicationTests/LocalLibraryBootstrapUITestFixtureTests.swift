import DownTimedApplication
import DownTimedDomain
import DownTimedTestSupport
import Testing

@Test func requiredOnboardingFixtureInstallsTheFirstLibraryAndBecomesReady() async throws {
  let bootstrap = LocalLibraryBootstrapUITestFixture(scenario: .requiredOnboarding)

  #expect(await promptState(from: bootstrap.start()) == .onboardingRequired)
  #expect(
    await promptState(from: bootstrap.send(.completeOnboarding(.keepEnabled)))
      == .firstInstallRequired
  )

  let ready = try #require(
    await readyResult(from: bootstrap.send(.installFirstLibrary))
  )
  #expect(
    ready.onboarding
      == LocalOnboardingResolution(
        contractVersion: 1,
        privateCloudChoice: .keepEnabled
      )
  )
  #expect(try await ready.tracker.libraryHome() == PreviewFixture.canonical.libraryHome)
}

@Test func receiptRepairFixtureReplaysDisclosureAndBecomesReady() async throws {
  let bootstrap = LocalLibraryBootstrapUITestFixture(scenario: .receiptRepair)

  guard let initialState = await promptState(from: bootstrap.start()) else {
    Issue.record("Receipt repair must present a prompt")
    return
  }
  guard case .onboardingRepairRequired(let challenge) = initialState else {
    Issue.record("Receipt repair must expose its exact challenge")
    return
  }
  #expect(
    await promptState(
      from: bootstrap.send(
        .repairOnboarding(
          challenge: challenge,
          privateCloudChoice: .keepEnabled
        )
      )
    ) == .firstInstallRequired
  )

  let ready = try #require(
    await readyResult(from: bootstrap.send(.installFirstLibrary))
  )
  #expect(ready.onboarding.privateCloudChoice == .keepEnabled)
  #expect(try await ready.tracker.libraryHome() == PreviewFixture.canonical.libraryHome)
}

@Test func legacyReviewFixtureKeepsClosedThenPresentsTheSameReviewAgain() async throws {
  let bootstrap = LocalLibraryBootstrapUITestFixture(scenario: .legacyReview)
  let expectedMembers = ["DownTimedLocal.store"]

  #expect(
    await promptState(from: bootstrap.start())
      == .legacyReviewRequired(memberNames: expectedMembers)
  )
  #expect(
    await promptState(from: bootstrap.send(.keepReviewedLegacyLibraryClosed))
      == .legacyLibraryKeptClosed(memberNames: expectedMembers)
  )
  #expect(
    await promptState(from: bootstrap.start())
      == .legacyReviewRequired(memberNames: expectedMembers)
  )

  #expect(
    await promptState(from: bootstrap.send(.deleteReviewedLegacyLibrary))
      == .firstInstallRequired
  )
  let ready = try #require(
    await readyResult(from: bootstrap.send(.installFirstLibrary))
  )
  #expect(try await ready.tracker.libraryHome() == PreviewFixture.canonical.libraryHome)
}

@Test func protectedDataFixtureRetriesIntoTheReadyLibrary() async throws {
  let bootstrap = LocalLibraryBootstrapUITestFixture(scenario: .protectedData)

  #expect(await promptState(from: bootstrap.start()) == .protectedDataUnavailable)

  let ready = try #require(
    await readyResult(from: bootstrap.send(.retryProtectedData))
  )
  #expect(ready.onboarding.privateCloudChoice == .optOut)
  #expect(try await ready.tracker.libraryHome() == PreviewFixture.canonical.libraryHome)
}

@Test func verifiedMigrationRecoveryFixtureAdoptsIntoTheReadyLibrary() async throws {
  let bootstrap = LocalLibraryBootstrapUITestFixture(scenario: .verifiedMigrationRecovery)

  #expect(
    await promptState(from: bootstrap.start())
      == .migrationRecoveryRequired(phase: .verified)
  )

  let ready = try #require(
    await readyResult(from: bootstrap.send(.adoptVerifiedMigration))
  )
  #expect(ready.onboarding.privateCloudChoice == .optOut)
  #expect(try await ready.tracker.libraryHome() == PreviewFixture.canonical.libraryHome)
}

@Test func verifiedMigrationRecoveryFixtureCanDiscardThenMigrate() async throws {
  let bootstrap = LocalLibraryBootstrapUITestFixture(scenario: .verifiedMigrationRecovery)

  _ = await bootstrap.start()
  #expect(
    await promptState(from: bootstrap.send(.discardInterruptedMigration))
      == .migrationRequired
  )

  let ready = try #require(
    await readyResult(from: bootstrap.send(.migrateLocalLibrary))
  )
  #expect(try await ready.tracker.libraryHome() == PreviewFixture.canonical.libraryHome)
}

@Test func generationRecoveryFixtureActivatesIntoTheReadyLibrary() async throws {
  let bootstrap = LocalLibraryBootstrapUITestFixture(scenario: .generationRecovery)

  #expect(
    await promptState(from: bootstrap.start())
      == .generationRecoveryRequired
  )

  let ready = try #require(
    await readyResult(from: bootstrap.send(.activateRecoveryGeneration))
  )
  #expect(ready.onboarding.privateCloudChoice == .optOut)
  #expect(try await ready.tracker.libraryHome() == PreviewFixture.canonical.libraryHome)
}

@Test func retryableLocalStoreFailureFixtureRedactsTheFailureThenBecomesReady() async throws {
  let bootstrap = LocalLibraryBootstrapUITestFixture(scenario: .retryableLocalStoreFailure)

  #expect(
    await promptState(from: bootstrap.start())
      == .failed(.localStoreRequiresAttention)
  )

  let ready = try #require(await readyResult(from: bootstrap.start()))
  #expect(ready.onboarding.privateCloudChoice == .optOut)
  #expect(try await ready.tracker.libraryHome() == PreviewFixture.canonical.libraryHome)
}

@Test func bootstrapFixtureScenarioRecognizesEveryExplicitLaunchArgument() {
  for scenario in LocalLibraryBootstrapUITestFixture.Scenario.allCases {
    #expect(
      LocalLibraryBootstrapUITestFixture.Scenario.selected(
        from: ["DownTimedUITestHost", scenario.rawValue]
      ) == scenario
    )
  }
  #expect(
    LocalLibraryBootstrapUITestFixture.Scenario.selected(
      from: ["DownTimedUITestHost", "-DownTimedUseInMemoryStore"]
    ) == nil
  )
}

private func promptState(
  from result: LocalLibraryBootstrapResult
) -> LocalLibraryBootstrapState? {
  guard case .prompt(let prompt) = result else { return nil }
  return prompt.state
}

private struct ReadyResult {
  let tracker: any TrackerServicing
  let onboarding: LocalOnboardingResolution
}

private func readyResult(
  from result: LocalLibraryBootstrapResult
) -> ReadyResult? {
  guard case .ready(let tracker, let onboarding) = result else { return nil }
  return ReadyResult(tracker: tracker, onboarding: onboarding)
}
