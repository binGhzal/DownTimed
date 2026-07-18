import DownTimedApplication
import DownTimedDomain
import DownTimedTestSupport
import Testing

@testable import DownTimedFeature

@Test func rootPhasePreservesFailureContext() {
  #expect(RootPhase.failed(reason: .temporarilyUnavailable) != .onboarding)
  #expect(
    RootPhase.failed(reason: .temporarilyUnavailable)
      == .failed(reason: .temporarilyUnavailable)
  )
}

@MainActor
@Test func defaultBootstrapPresentsHonestOnboardingWithoutAStore() {
  let bootstrap = AppBootstrap()

  #expect(bootstrap.phase == .onboarding)
  #expect(bootstrap.environment == nil)
}

@MainActor
@Test func firstInstallIsObservableAndAutomaticallyAdvancesExactlyOnceToReady() async {
  let service = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let onboarding = LocalOnboardingResolution(
    contractVersion: 1,
    privateCloudChoice: .optOut
  )
  let responseGate = BootstrapResponseGate()
  let localLibrary = ScriptedLocalLibraryBootstrap(
    tracker: service,
    onboarding: onboarding,
    responseGate: responseGate
  )
  let bootstrap = AppBootstrap(localLibraryBootstrap: localLibrary)

  let launch = Task {
    await bootstrap.startIfNeeded()
  }
  while await localLibrary.intentCount == 0 {
    await Task.yield()
  }

  #expect(bootstrap.phase == .installingLocalLibrary)
  #expect(bootstrap.environment == nil)
  #expect(await localLibrary.intents == [.installFirstLibrary])

  await responseGate.resume()
  await launch.value

  #expect(await localLibrary.intents == [.installFirstLibrary])
  #expect(bootstrap.phase == .readyLocal)
  #expect(bootstrap.environment?.tracker === service)
  #expect(bootstrap.onboardingResolution == onboarding)
  #expect(bootstrap.environmentGeneration == 1)
}

@MainActor
@Test func localLibraryPromptsRemainDistinctAndPersistenceNeutral() async {
  let repairChallenge = OnboardingReceiptRepairChallenge(
    observedByteCount: 18,
    sha256Digest: Array(repeating: 7, count: 32)
  )
  let cases: [(LocalLibraryBootstrapState, RootPhase)] = [
    (.onboardingRequired, .onboarding),
    (
      .onboardingRepairRequired(repairChallenge),
      .onboardingRepairRequired(repairChallenge)
    ),
    (
      .legacyReviewRequired(memberNames: ["DownTimedLocal.store", "DownTimedLocal.store-wal"]),
      .legacyReviewRequired(
        memberNames: ["DownTimedLocal.store", "DownTimedLocal.store-wal"]
      )
    ),
    (
      .legacyLibraryKeptClosed(memberNames: ["DownTimedLocal.store"]),
      .legacyLibraryKeptClosed(memberNames: ["DownTimedLocal.store"])
    ),
    (.protectedDataUnavailable, .protectedDataUnavailable),
    (.migrationRequired, .migrationRequired),
    (
      .migrationRecoveryRequired(phase: .verified),
      .migrationRecoveryRequired(phase: .verified)
    ),
    (.generationRecoveryRequired, .generationRecoveryRequired),
    (
      .failed(.onboardingChoiceConflict),
      .failed(reason: .onboardingChoiceConflict)
    ),
    (
      .failed(.onboardingReceiptRequiresAttention),
      .failed(reason: .onboardingReceiptRequiresAttention)
    ),
    (
      .failed(.localStoreRequiresAttention),
      .failed(reason: .localStoreRequiresAttention)
    ),
    (
      .failed(.temporarilyUnavailable),
      .failed(reason: .temporarilyUnavailable)
    ),
  ]

  for (state, expectedPhase) in cases {
    let localLibrary = StaticLocalLibraryBootstrap(
      result: .prompt(LocalLibraryBootstrapPrompt(state: state))
    )
    let bootstrap = AppBootstrap(localLibraryBootstrap: localLibrary)

    await bootstrap.startIfNeeded()

    #expect(bootstrap.phase == expectedPhase)
    #expect(bootstrap.environment == nil)
    #expect(bootstrap.environmentGeneration == 0)
  }
}

@MainActor
@Test func reviewedReceiptRepairReplaysDisclosureBeforePreparingTheLibrary() async {
  let challenge = OnboardingReceiptRepairChallenge(
    observedByteCount: 18,
    sha256Digest: Array(repeating: 11, count: 32)
  )
  let service = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let onboarding = LocalOnboardingResolution(
    contractVersion: 1,
    privateCloudChoice: .keepEnabled
  )
  let localLibrary = SequencedLocalLibraryBootstrap(
    results: [
      .prompt(
        LocalLibraryBootstrapPrompt(
          state: .onboardingRepairRequired(challenge)
        )
      ),
      .prompt(LocalLibraryBootstrapPrompt(state: .firstInstallRequired)),
      .ready(tracker: service, onboarding: onboarding),
    ]
  )
  let bootstrap = AppBootstrap(localLibraryBootstrap: localLibrary)
  await bootstrap.startIfNeeded()

  #expect(bootstrap.phase == .onboardingRepairRequired(challenge))
  #expect(bootstrap.environment == nil)

  await bootstrap.completeRequiredOnboarding(privateCloudChoice: .keepEnabled)

  #expect(
    await localLibrary.intents == [
      .repairOnboarding(
        challenge: challenge,
        privateCloudChoice: .keepEnabled
      ),
      .installFirstLibrary,
    ]
  )
  #expect(bootstrap.phase == .readyLocal)
  #expect(bootstrap.environment?.tracker === service)
  #expect(bootstrap.onboardingResolution == onboarding)
}

@MainActor
@Test func protocolOnboardingCompletionAdvancesThroughAutomaticFirstInstall() async {
  let service = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let onboarding = LocalOnboardingResolution(
    contractVersion: 1,
    privateCloudChoice: .optOut
  )
  let localLibrary = SequencedLocalLibraryBootstrap(
    results: [
      .prompt(LocalLibraryBootstrapPrompt(state: .onboardingRequired)),
      .prompt(LocalLibraryBootstrapPrompt(state: .firstInstallRequired)),
      .ready(tracker: service, onboarding: onboarding),
    ]
  )
  let bootstrap = AppBootstrap(localLibraryBootstrap: localLibrary)
  await bootstrap.startIfNeeded()
  #expect(bootstrap.phase == .onboarding)
  #expect(bootstrap.environment == nil)

  await bootstrap.completeRequiredOnboarding(privateCloudChoice: .optOut)

  #expect(
    await localLibrary.intents == [
      .completeOnboarding(.optOut),
      .installFirstLibrary,
    ]
  )
  #expect(bootstrap.phase == .readyLocal)
  #expect(bootstrap.environment?.tracker === service)
  #expect(bootstrap.onboardingResolution == onboarding)
}

@MainActor
@Test func protectedDataRetryUsesTheRetainedProtocolCapability() async {
  let service = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let onboarding = LocalOnboardingResolution(
    contractVersion: 1,
    privateCloudChoice: .optOut
  )
  let localLibrary = SequencedLocalLibraryBootstrap(
    results: [
      .prompt(LocalLibraryBootstrapPrompt(state: .protectedDataUnavailable)),
      .ready(tracker: service, onboarding: onboarding),
    ]
  )
  let bootstrap = AppBootstrap(localLibraryBootstrap: localLibrary)
  await bootstrap.startIfNeeded()
  #expect(bootstrap.phase == .protectedDataUnavailable)
  #expect(bootstrap.canRetry)

  await bootstrap.retry()

  #expect(await localLibrary.intents == [.retryProtectedData])
  #expect(bootstrap.phase == .readyLocal)
  #expect(bootstrap.environment?.tracker === service)
}

@MainActor
@Test(arguments: ExplicitBootstrapAction.allCases)
private func explicitBootstrapActionPublishesItsResultWithoutRepeating(
  _ action: ExplicitBootstrapAction
) async {
  let prompt = LocalLibraryBootstrapPrompt(state: action.sourceState)
  let localLibrary = SequencedLocalLibraryBootstrap(
    results: [
      .prompt(prompt),
      .prompt(LocalLibraryBootstrapPrompt(state: action.resultState)),
    ]
  )
  let bootstrap = AppBootstrap(localLibraryBootstrap: localLibrary)
  await bootstrap.startIfNeeded()

  await action.invoke(on: bootstrap)

  #expect(bootstrap.phase == action.resultPhase)
  #expect(bootstrap.environment == nil)
  #expect(await localLibrary.intents == [action.intent])
}

@MainActor
@Test(arguments: InvalidExplicitBootstrapAction.allCases)
private func explicitBootstrapActionRejectsTheWrongPhase(
  _ action: InvalidExplicitBootstrapAction
) async {
  let localLibrary = StaticLocalLibraryBootstrap(
    result: .prompt(LocalLibraryBootstrapPrompt(state: action.sourceState))
  )
  let bootstrap = AppBootstrap(localLibraryBootstrap: localLibrary)
  await bootstrap.startIfNeeded()
  let initialPhase = bootstrap.phase

  await action.invoke(on: bootstrap)

  #expect(bootstrap.phase == initialPhase)
  #expect(bootstrap.environment == nil)
  #expect(await localLibrary.intents.isEmpty)
}

@MainActor
@Test func explicitMigrationAdoptionPublishesTheReadyEnvironment() async {
  let service = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let onboarding = LocalOnboardingResolution(
    contractVersion: 1,
    privateCloudChoice: .optOut
  )
  let localLibrary = SequencedLocalLibraryBootstrap(
    results: [
      .prompt(
        LocalLibraryBootstrapPrompt(
          state: .migrationRecoveryRequired(phase: .verified)
        )
      ),
      .ready(tracker: service, onboarding: onboarding),
    ]
  )
  let bootstrap = AppBootstrap(localLibraryBootstrap: localLibrary)
  await bootstrap.startIfNeeded()

  await bootstrap.adoptVerifiedMigration()

  #expect(await localLibrary.intents == [.adoptVerifiedMigration])
  #expect(bootstrap.phase == .readyLocal)
  #expect(bootstrap.environment?.tracker === service)
  #expect(bootstrap.onboardingResolution == onboarding)
  #expect(bootstrap.environmentGeneration == 1)
}

@MainActor
@Test func missingOnboardingReceiptDoesNotPrepareTheLocalStore() async {
  let service = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let probe = BootstrapFactoryProbe(service: service)
  let bootstrap = AppBootstrap(
    onboardingReceiptLoader: { .missing },
    onboardingReceiptWriter: { _ in },
    environmentFactory: {
      try await probe.makeEnvironment()
    }
  )

  await bootstrap.startIfNeeded()

  #expect(bootstrap.phase == .onboarding)
  #expect(bootstrap.environment == nil)
  #expect(await probe.attemptCount == 0)
}

@MainActor
@Test func completedOnboardingReceiptAllowsLocalStorePreparation() async {
  let service = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let probe = BootstrapFactoryProbe(service: service)
  let bootstrap = AppBootstrap(
    onboardingReceiptLoader: {
      .completed(privateCloudChoice: .optOut)
    },
    onboardingReceiptWriter: { _ in },
    environmentFactory: {
      try await probe.makeEnvironment()
    }
  )

  await bootstrap.startIfNeeded()

  #expect(await probe.attemptCount == 1)
  #expect(bootstrap.environment?.tracker === service)
  #expect(bootstrap.phase == .readyLocal)
}

@MainActor
@Test func onboardingReceiptIsDurableBeforeLocalStorePreparationStarts() async {
  let service = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let events = BootstrapEventRecorder()
  let bootstrap = AppBootstrap(
    onboardingReceiptLoader: { .missing },
    onboardingReceiptWriter: { choice in
      await events.record(.receipt(choice))
    },
    environmentFactory: {
      await events.record(.environmentFactory)
      return AppEnvironment(tracker: service)
    }
  )
  await bootstrap.startIfNeeded()

  await bootstrap.completeRequiredOnboarding(privateCloudChoice: .keepEnabled)

  #expect(
    await events.snapshot == [
      .receipt(.keepEnabled),
      .environmentFactory,
    ]
  )
  #expect(bootstrap.environment?.tracker === service)
  #expect(bootstrap.phase == .readyLocal)
}

@MainActor
@Test func onboardingReceiptWriteFailureDoesNotPrepareTheLocalStore() async {
  let service = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let probe = BootstrapFactoryProbe(service: service)
  let bootstrap = AppBootstrap(
    onboardingReceiptLoader: { .missing },
    onboardingReceiptWriter: { _ in
      throw PrivateBootstrapFailure.sensitiveDetails
    },
    environmentFactory: {
      try await probe.makeEnvironment()
    }
  )
  await bootstrap.startIfNeeded()

  await bootstrap.completeRequiredOnboarding(privateCloudChoice: .keepEnabled)

  #expect(await probe.attemptCount == 0)
  #expect(bootstrap.environment == nil)
  #expect(
    bootstrap.phase
      == .failed(reason: .onboardingReceiptRequiresAttention)
  )
}

@MainActor
@Test func invalidOnboardingReceiptDoesNotOfferAnIneffectiveRetry() async {
  let localLibrary = StaticLocalLibraryBootstrap(
    result: .prompt(
      LocalLibraryBootstrapPrompt(
        state: .failed(.onboardingReceiptRequiresAttention)
      )
    )
  )
  let bootstrap = AppBootstrap(localLibraryBootstrap: localLibrary)

  await bootstrap.startIfNeeded()

  #expect(
    bootstrap.phase
      == .failed(reason: .onboardingReceiptRequiresAttention)
  )
  #expect(bootstrap.canRetry == false)

  await bootstrap.retry()

  #expect(await localLibrary.intents.isEmpty)
  #expect(
    bootstrap.phase
      == .failed(reason: .onboardingReceiptRequiresAttention)
  )
}

@MainActor
@Test func testsCanInjectOneReadyLocalEnvironment() async throws {
  let service = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let bootstrap = AppBootstrap(
    environment: AppEnvironment(tracker: service)
  )
  let environment = try #require(bootstrap.environment)

  #expect(bootstrap.phase == .readyLocal)
  #expect(environment.tracker === service)
  #expect(
    try await environment.tracker.libraryHome().upNext?.title == "Harbor of Paper Suns")
}

@MainActor
@Test func localStoreCanInstallWithoutSkippingThePendingCloudDisclosure() async {
  let service = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let bootstrap = AppBootstrap(environmentFactory: {
    AppEnvironment(tracker: service)
  })

  #expect(bootstrap.phase == .launching)
  await bootstrap.startIfNeeded()

  #expect(bootstrap.phase == .onboarding)
  #expect(bootstrap.environment?.tracker === service)
  #expect(bootstrap.environmentGeneration == 1)
  #expect(bootstrap.launchAttempt == 1)
}

@MainActor
@Test func localStoreOpenFailurePublishesOnlyTheSafeRecoveryMessage() async {
  let bootstrap = AppBootstrap(environmentFactory: {
    throw PrivateBootstrapFailure.sensitiveDetails
  })

  await bootstrap.startIfNeeded()

  #expect(
    bootstrap.phase
      == .failed(reason: .localStoreRequiresAttention)
  )
  #expect(bootstrap.environment == nil)
  #expect(bootstrap.canRetry)
}

@MainActor
@Test func concurrentLaunchersShareOneEnvironmentFactoryAttempt() async {
  let service = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let probe = BootstrapFactoryProbe(service: service)
  let bootstrap = AppBootstrap(environmentFactory: {
    try await probe.makeEnvironment()
  })

  async let first: Void = bootstrap.startIfNeeded()
  async let second: Void = bootstrap.startIfNeeded()
  _ = await (first, second)

  #expect(await probe.attemptCount == 1)
  #expect(bootstrap.environment?.tracker === service)
  #expect(bootstrap.environmentGeneration == 1)
}

@MainActor
@Test func retryReusesTheFactoryAndAdvancesOnlyAfterSuccess() async {
  let service = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let probe = BootstrapFactoryProbe(service: service, failuresRemaining: 1)
  let bootstrap = AppBootstrap(environmentFactory: {
    try await probe.makeEnvironment()
  })

  await bootstrap.startIfNeeded()
  #expect(bootstrap.canRetry)
  #expect(bootstrap.environmentGeneration == 0)

  await bootstrap.retry()

  #expect(await probe.attemptCount == 2)
  #expect(bootstrap.environment?.tracker === service)
  #expect(bootstrap.environmentGeneration == 1)
  #expect(bootstrap.phase == .onboarding)
}

@MainActor
@Test func cancellingOneLauncherDoesNotCancelTheSharedOpen() async {
  let service = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let probe = BootstrapFactoryProbe(
    service: service,
    delayNanoseconds: 20_000_000
  )
  let bootstrap = AppBootstrap(environmentFactory: {
    try await probe.makeEnvironment()
  })

  let firstLauncher = Task {
    await bootstrap.startIfNeeded()
  }
  await Task.yield()
  firstLauncher.cancel()
  await bootstrap.startIfNeeded()
  await firstLauncher.value

  #expect(await probe.attemptCount == 1)
  #expect(bootstrap.environment?.tracker === service)
  #expect(bootstrap.phase == .onboarding)
}

private enum PrivateBootstrapFailure: Error {
  case sensitiveDetails
}

private enum ExplicitBootstrapAction: CaseIterable, Sendable {
  case deleteReviewedLegacyLibrary
  case keepReviewedLegacyLibraryClosed
  case migrateLocalLibrary
  case discardPreparingMigration
  case discardVerifiedMigration
  case discardAdoptingMigration
  case discardDiscardingMigration
  case adoptVerifiedMigration
  case resumeAdoptingMigration
  case activateRecoveryGeneration

  var sourceState: LocalLibraryBootstrapState {
    switch self {
    case .deleteReviewedLegacyLibrary, .keepReviewedLegacyLibraryClosed:
      .legacyReviewRequired(memberNames: ["DownTimedLocal.store"])
    case .migrateLocalLibrary:
      .migrationRequired
    case .discardPreparingMigration:
      .migrationRecoveryRequired(phase: .preparing)
    case .discardVerifiedMigration, .adoptVerifiedMigration:
      .migrationRecoveryRequired(phase: .verified)
    case .discardAdoptingMigration, .resumeAdoptingMigration:
      .migrationRecoveryRequired(phase: .adopting)
    case .discardDiscardingMigration:
      .migrationRecoveryRequired(phase: .discarding)
    case .activateRecoveryGeneration:
      .generationRecoveryRequired
    }
  }

  var resultState: LocalLibraryBootstrapState {
    switch self {
    case .keepReviewedLegacyLibraryClosed:
      .legacyLibraryKeptClosed(memberNames: ["DownTimedLocal.store"])
    default:
      sourceState
    }
  }

  var resultPhase: RootPhase {
    switch resultState {
    case .legacyReviewRequired(let memberNames):
      .legacyReviewRequired(memberNames: memberNames)
    case .legacyLibraryKeptClosed(let memberNames):
      .legacyLibraryKeptClosed(memberNames: memberNames)
    case .migrationRequired:
      .migrationRequired
    case .migrationRecoveryRequired(let phase):
      .migrationRecoveryRequired(phase: phase)
    case .generationRecoveryRequired:
      .generationRecoveryRequired
    default:
      preconditionFailure("Explicit action fixtures require an actionable source phase.")
    }
  }

  var intent: LocalLibraryBootstrapIntent {
    switch self {
    case .deleteReviewedLegacyLibrary:
      .deleteReviewedLegacyLibrary
    case .keepReviewedLegacyLibraryClosed:
      .keepReviewedLegacyLibraryClosed
    case .migrateLocalLibrary:
      .migrateLocalLibrary
    case .discardPreparingMigration, .discardVerifiedMigration,
      .discardAdoptingMigration, .discardDiscardingMigration:
      .discardInterruptedMigration
    case .adoptVerifiedMigration, .resumeAdoptingMigration:
      .adoptVerifiedMigration
    case .activateRecoveryGeneration:
      .activateRecoveryGeneration
    }
  }

  @MainActor
  func invoke(on bootstrap: AppBootstrap) async {
    switch self {
    case .deleteReviewedLegacyLibrary:
      await bootstrap.deleteReviewedLegacyLibrary()
    case .keepReviewedLegacyLibraryClosed:
      await bootstrap.keepReviewedLegacyLibraryClosed()
    case .migrateLocalLibrary:
      await bootstrap.migrateLocalLibrary()
    case .discardPreparingMigration, .discardVerifiedMigration,
      .discardAdoptingMigration, .discardDiscardingMigration:
      await bootstrap.discardInterruptedMigration()
    case .adoptVerifiedMigration, .resumeAdoptingMigration:
      await bootstrap.adoptVerifiedMigration()
    case .activateRecoveryGeneration:
      await bootstrap.activateRecoveryGeneration()
    }
  }
}

private enum InvalidExplicitBootstrapAction: CaseIterable, Sendable {
  case deleteOutsideLegacyReview
  case keepClosedOutsideLegacyReview
  case migrateOutsideMigrationRequired
  case discardOutsideMigrationRecovery
  case adoptPreparingMigration
  case adoptDiscardingMigration
  case activateOutsideGenerationRecovery

  var sourceState: LocalLibraryBootstrapState {
    switch self {
    case .deleteOutsideLegacyReview, .keepClosedOutsideLegacyReview,
      .discardOutsideMigrationRecovery:
      .migrationRequired
    case .migrateOutsideMigrationRequired, .activateOutsideGenerationRecovery:
      .legacyReviewRequired(memberNames: ["DownTimedLocal.store"])
    case .adoptPreparingMigration:
      .migrationRecoveryRequired(phase: .preparing)
    case .adoptDiscardingMigration:
      .migrationRecoveryRequired(phase: .discarding)
    }
  }

  @MainActor
  func invoke(on bootstrap: AppBootstrap) async {
    switch self {
    case .deleteOutsideLegacyReview:
      await bootstrap.deleteReviewedLegacyLibrary()
    case .keepClosedOutsideLegacyReview:
      await bootstrap.keepReviewedLegacyLibraryClosed()
    case .migrateOutsideMigrationRequired:
      await bootstrap.migrateLocalLibrary()
    case .discardOutsideMigrationRecovery:
      await bootstrap.discardInterruptedMigration()
    case .adoptPreparingMigration, .adoptDiscardingMigration:
      await bootstrap.adoptVerifiedMigration()
    case .activateOutsideGenerationRecovery:
      await bootstrap.activateRecoveryGeneration()
    }
  }
}

private enum BootstrapEvent: Equatable, Sendable {
  case receipt(PrivateCloudOnboardingChoice)
  case environmentFactory
}

private actor ScriptedLocalLibraryBootstrap: LocalLibraryBootstrapping {
  private let tracker: any TrackerServicing
  private let onboarding: LocalOnboardingResolution
  private let responseGate: BootstrapResponseGate
  private(set) var intents: [LocalLibraryBootstrapIntent] = []

  init(
    tracker: any TrackerServicing,
    onboarding: LocalOnboardingResolution,
    responseGate: BootstrapResponseGate
  ) {
    self.tracker = tracker
    self.onboarding = onboarding
    self.responseGate = responseGate
  }

  var intentCount: Int {
    intents.count
  }

  func start() async -> LocalLibraryBootstrapResult {
    .prompt(LocalLibraryBootstrapPrompt(state: .firstInstallRequired))
  }

  func send(_ intent: LocalLibraryBootstrapIntent) async -> LocalLibraryBootstrapResult {
    intents.append(intent)
    await responseGate.wait()
    return .ready(tracker: tracker, onboarding: onboarding)
  }
}

private actor StaticLocalLibraryBootstrap: LocalLibraryBootstrapping {
  private let result: LocalLibraryBootstrapResult
  private(set) var intents: [LocalLibraryBootstrapIntent] = []

  init(result: LocalLibraryBootstrapResult) {
    self.result = result
  }

  func start() async -> LocalLibraryBootstrapResult {
    result
  }

  func send(_ intent: LocalLibraryBootstrapIntent) async -> LocalLibraryBootstrapResult {
    intents.append(intent)
    return result
  }
}

private actor SequencedLocalLibraryBootstrap: LocalLibraryBootstrapping {
  private var results: [LocalLibraryBootstrapResult]
  private(set) var intents: [LocalLibraryBootstrapIntent] = []

  init(results: [LocalLibraryBootstrapResult]) {
    precondition(!results.isEmpty)
    self.results = results
  }

  func start() async -> LocalLibraryBootstrapResult {
    nextResult()
  }

  func send(_ intent: LocalLibraryBootstrapIntent) async -> LocalLibraryBootstrapResult {
    intents.append(intent)
    return nextResult()
  }

  private func nextResult() -> LocalLibraryBootstrapResult {
    precondition(!results.isEmpty)
    return results.removeFirst()
  }
}

private actor BootstrapResponseGate {
  private var continuation: CheckedContinuation<Void, Never>?
  private var isResumed = false

  func wait() async {
    guard !isResumed else { return }
    await withCheckedContinuation { continuation in
      self.continuation = continuation
    }
  }

  func resume() {
    isResumed = true
    continuation?.resume()
    continuation = nil
  }
}

private actor BootstrapEventRecorder {
  private var events: [BootstrapEvent] = []

  var snapshot: [BootstrapEvent] {
    events
  }

  func record(_ event: BootstrapEvent) {
    events.append(event)
  }
}

private actor BootstrapFactoryProbe {
  private let service: InMemoryTrackerService
  private let delayNanoseconds: UInt64
  private var failuresRemaining: Int
  private(set) var attemptCount = 0

  init(
    service: InMemoryTrackerService,
    failuresRemaining: Int = 0,
    delayNanoseconds: UInt64 = 0
  ) {
    self.service = service
    self.failuresRemaining = failuresRemaining
    self.delayNanoseconds = delayNanoseconds
  }

  func makeEnvironment() async throws -> AppEnvironment {
    attemptCount += 1
    if delayNanoseconds > 0 {
      try await Task.sleep(nanoseconds: delayNanoseconds)
    }
    if failuresRemaining > 0 {
      failuresRemaining -= 1
      throw PrivateBootstrapFailure.sensitiveDetails
    }
    return AppEnvironment(tracker: service)
  }
}
