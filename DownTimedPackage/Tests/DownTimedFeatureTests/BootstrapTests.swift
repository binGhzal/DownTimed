import DownTimedDomain
import DownTimedTestSupport
import Testing

@testable import DownTimedFeature

@Test func rootPhasePreservesFailureContext() {
  #expect(RootPhase.failed(message: "Store unavailable") != .onboarding)
  #expect(
    RootPhase.failed(message: "Store unavailable") == .failed(message: "Store unavailable")
  )
}

@MainActor
@Test func defaultBootstrapPresentsHonestOnboardingWithoutAStore() {
  let bootstrap = AppBootstrap()

  #expect(bootstrap.phase == .onboarding)
  #expect(bootstrap.environment == nil)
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
      == .failed(
        message: "Your privacy choice couldn’t be saved. Your local library was not opened or reset."
      )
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
      == .failed(
        message: "Your local library couldn’t be opened. Your data was not reset."
      )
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

private enum BootstrapEvent: Equatable, Sendable {
  case receipt(PrivateCloudOnboardingChoice)
  case environmentFactory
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
