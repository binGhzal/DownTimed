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
@Test func testsCanInjectOneReadyLocalEnvironment() async throws {
  let service = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let bootstrap = AppBootstrap(
    environment: AppEnvironment(
      trackerQueries: service,
      trackerCommands: service
    )
  )
  let environment = try #require(bootstrap.environment)

  #expect(bootstrap.phase == .readyLocal)
  #expect(
    try await environment.trackerQueries.libraryHome().upNext?.title == "Harbor of Paper Suns")
}
