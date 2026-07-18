import DownTimedApplication
import DownTimedDomain
import Foundation
import Observation
import SwiftUI

public struct AppEnvironment: Sendable {
  public let tracker: any TrackerServicing
  public let pileQuery: (any PileQuerying)?
  public let trackerInvalidations: TrackerInvalidationHub
  public let now: @Sendable () -> Date

  public init(
    tracker: any TrackerServicing,
    pileQuery: (any PileQuerying)? = nil,
    trackerInvalidations: TrackerInvalidationHub = TrackerInvalidationHub(),
    now: @escaping @Sendable () -> Date = { .now }
  ) {
    self.tracker = tracker
    self.pileQuery = pileQuery
    self.trackerInvalidations = trackerInvalidations
    self.now = now
  }
}

private struct AppEnvironmentKey: EnvironmentKey {
  static let defaultValue: AppEnvironment? = nil
}

extension EnvironmentValues {
  var appEnvironment: AppEnvironment? {
    get { self[AppEnvironmentKey.self] }
    set { self[AppEnvironmentKey.self] = newValue }
  }
}

@MainActor
@Observable
public final class AppBootstrap {
  public private(set) var phase: RootPhase
  public private(set) var environment: AppEnvironment?
  public private(set) var onboardingResolution: LocalOnboardingResolution?
  public private(set) var launchAttempt: Int
  public private(set) var environmentGeneration: Int

  @ObservationIgnored
  private let localLibraryBootstrap: (any LocalLibraryBootstrapping)?

  @ObservationIgnored
  private let environmentFactory: (@Sendable () async throws -> AppEnvironment)?

  @ObservationIgnored
  private let onboardingReceiptLoader: (@Sendable () async throws -> OnboardingReceiptStatus)?

  @ObservationIgnored
  private let onboardingReceiptWriter:
    (@Sendable (PrivateCloudOnboardingChoice) async throws -> Void)?

  @ObservationIgnored
  private var inFlightTask: Task<AppEnvironment, any Error>?

  @ObservationIgnored
  private var inFlightLocalLibraryTask: Task<LocalLibraryBootstrapResult, Never>?

  @ObservationIgnored
  private var resolvedAttempt: Int?

  @ObservationIgnored
  private var onboardingReceiptStatus: OnboardingReceiptStatus?

  public init() {
    environment = nil
    onboardingResolution = nil
    phase = .onboarding
    launchAttempt = 0
    environmentGeneration = 0
    localLibraryBootstrap = nil
    environmentFactory = nil
    onboardingReceiptLoader = nil
    onboardingReceiptWriter = nil
  }

  public init(localLibraryBootstrap: any LocalLibraryBootstrapping) {
    environment = nil
    onboardingResolution = nil
    phase = .launching
    launchAttempt = 0
    environmentGeneration = 0
    self.localLibraryBootstrap = localLibraryBootstrap
    environmentFactory = nil
    onboardingReceiptLoader = nil
    onboardingReceiptWriter = nil
  }

  public init(
    environmentFactory: @escaping @Sendable () async throws -> AppEnvironment
  ) {
    environment = nil
    onboardingResolution = nil
    phase = .launching
    launchAttempt = 0
    environmentGeneration = 0
    localLibraryBootstrap = nil
    self.environmentFactory = environmentFactory
    onboardingReceiptLoader = nil
    onboardingReceiptWriter = nil
  }

  public init(
    onboardingReceiptLoader:
      @escaping @Sendable () async throws -> OnboardingReceiptStatus,
    onboardingReceiptWriter:
      @escaping @Sendable (PrivateCloudOnboardingChoice) async throws -> Void,
    environmentFactory: @escaping @Sendable () async throws -> AppEnvironment
  ) {
    environment = nil
    onboardingResolution = nil
    phase = .launching
    launchAttempt = 0
    environmentGeneration = 0
    localLibraryBootstrap = nil
    self.environmentFactory = environmentFactory
    self.onboardingReceiptLoader = onboardingReceiptLoader
    self.onboardingReceiptWriter = onboardingReceiptWriter
  }

  public init(environment: AppEnvironment) {
    self.environment = environment
    onboardingResolution = nil
    phase = .readyLocal
    launchAttempt = 0
    environmentGeneration = 1
    localLibraryBootstrap = nil
    environmentFactory = nil
    onboardingReceiptLoader = nil
    onboardingReceiptWriter = nil
  }

  public var canRetry: Bool {
    if localLibraryBootstrap != nil {
      guard environment == nil, inFlightLocalLibraryTask == nil else { return false }
      switch phase {
      case .legacyLibraryKeptClosed, .protectedDataUnavailable:
        return true
      case .failed(let reason):
        return reason != .onboardingReceiptRequiresAttention
      default:
        return false
      }
    }
    guard environmentFactory != nil, inFlightTask == nil, environment == nil else {
      return false
    }
    return onboardingReceiptStatus != .missing
  }

  public func startIfNeeded() async {
    if localLibraryBootstrap != nil {
      await startLocalLibraryIfNeeded(forceNewAttempt: false)
      return
    }
    guard await mayPrepareEnvironment() else { return }
    await openEnvironment(forceNewAttempt: false)
  }

  public func retry() async {
    guard canRetry else { return }
    if let localLibraryBootstrap {
      if phase == .protectedDataUnavailable {
        phase = .launching
        let result = await localLibraryBootstrap.send(.retryProtectedData)
        await publish(
          result,
          from: localLibraryBootstrap,
          mayInstallFirstLibrary: true
        )
      } else {
        await startLocalLibraryIfNeeded(forceNewAttempt: true)
      }
      return
    }
    guard await mayPrepareEnvironment() else { return }
    await openEnvironment(forceNewAttempt: true)
  }

  public func completeRequiredOnboarding(
    privateCloudChoice: PrivateCloudOnboardingChoice
  ) async {
    if let localLibraryBootstrap {
      guard environment == nil else { return }
      let intent: LocalLibraryBootstrapIntent
      switch phase {
      case .onboarding:
        intent = .completeOnboarding(privateCloudChoice)
      case .onboardingRepairRequired(let challenge):
        intent = .repairOnboarding(
          challenge: challenge,
          privateCloudChoice: privateCloudChoice
        )
      default:
        return
      }
      phase = .launching
      let result = await localLibraryBootstrap.send(intent)
      await publish(
        result,
        from: localLibraryBootstrap,
        mayInstallFirstLibrary: true
      )
      return
    }
    guard
      environment == nil,
      onboardingReceiptStatus == .missing,
      let onboardingReceiptWriter
    else { return }

    do {
      try await onboardingReceiptWriter(privateCloudChoice)
      onboardingReceiptStatus = .completed(privateCloudChoice: privateCloudChoice)
      phase = .launching
      await openEnvironment(forceNewAttempt: false)
    } catch {
      phase = .failed(
        reason: .onboardingReceiptRequiresAttention
      )
    }
  }

  public func deleteReviewedLegacyLibrary() async {
    guard case .legacyReviewRequired = phase else { return }
    await sendExplicitLocalLibraryAction(.deleteReviewedLegacyLibrary)
  }

  public func keepReviewedLegacyLibraryClosed() async {
    guard case .legacyReviewRequired = phase else { return }
    await sendExplicitLocalLibraryAction(.keepReviewedLegacyLibraryClosed)
  }

  public func migrateLocalLibrary() async {
    guard phase == .migrationRequired else { return }
    await sendExplicitLocalLibraryAction(.migrateLocalLibrary)
  }

  public func discardInterruptedMigration() async {
    guard case .migrationRecoveryRequired = phase else { return }
    await sendExplicitLocalLibraryAction(.discardInterruptedMigration)
  }

  public func adoptVerifiedMigration() async {
    guard case .migrationRecoveryRequired(let recoveryPhase) = phase else { return }
    guard recoveryPhase == .verified || recoveryPhase == .adopting else { return }
    await sendExplicitLocalLibraryAction(.adoptVerifiedMigration)
  }

  public func activateRecoveryGeneration() async {
    guard phase == .generationRecoveryRequired else { return }
    await sendExplicitLocalLibraryAction(.activateRecoveryGeneration)
  }

  private func mayPrepareEnvironment() async -> Bool {
    guard let onboardingReceiptLoader else { return true }
    if let onboardingReceiptStatus {
      return onboardingReceiptStatus != .missing
    }

    do {
      let status = try await onboardingReceiptLoader()
      onboardingReceiptStatus = status
      switch status {
      case .missing:
        phase = .onboarding
        return false
      case .completed:
        return true
      }
    } catch {
      phase = .failed(
        reason: .onboardingReceiptRequiresAttention
      )
      return false
    }
  }

  private func openEnvironment(forceNewAttempt: Bool) async {
    guard environment == nil, let environmentFactory else { return }

    let task: Task<AppEnvironment, any Error>
    let attempt: Int
    if let inFlightTask {
      task = inFlightTask
      attempt = launchAttempt
    } else {
      guard forceNewAttempt || launchAttempt == 0 else { return }
      launchAttempt += 1
      attempt = launchAttempt
      phase = .launching
      let newTask = Task.detached(priority: .userInitiated) {
        try await environmentFactory()
      }
      inFlightTask = newTask
      task = newTask
    }

    do {
      let environment = try await task.value
      guard resolvedAttempt != attempt else { return }
      resolvedAttempt = attempt
      inFlightTask = nil
      self.environment = environment
      environmentGeneration += 1
      phase = onboardingReceiptLoader == nil ? .onboarding : .readyLocal
    } catch {
      guard resolvedAttempt != attempt else { return }
      resolvedAttempt = attempt
      inFlightTask = nil
      publishSafeOpenFailure()
    }
  }

  private func publishSafeOpenFailure() {
    environment = nil
    phase = .failed(reason: .localStoreRequiresAttention)
  }

  private func startLocalLibraryIfNeeded(forceNewAttempt: Bool) async {
    guard environment == nil, let localLibraryBootstrap else { return }

    let task: Task<LocalLibraryBootstrapResult, Never>
    let attempt: Int
    if let inFlightLocalLibraryTask {
      task = inFlightLocalLibraryTask
      attempt = launchAttempt
    } else {
      guard forceNewAttempt || launchAttempt == 0 else { return }
      launchAttempt += 1
      attempt = launchAttempt
      phase = .launching
      let newTask = Task {
        await localLibraryBootstrap.start()
      }
      inFlightLocalLibraryTask = newTask
      task = newTask
    }

    let result = await task.value
    guard resolvedAttempt != attempt else { return }
    resolvedAttempt = attempt
    inFlightLocalLibraryTask = nil
    await publish(result, from: localLibraryBootstrap, mayInstallFirstLibrary: true)
  }

  private func sendExplicitLocalLibraryAction(
    _ intent: LocalLibraryBootstrapIntent
  ) async {
    guard environment == nil, let localLibraryBootstrap else { return }
    phase = .launching
    let result = await localLibraryBootstrap.send(intent)
    await publish(result, from: localLibraryBootstrap, mayInstallFirstLibrary: true)
  }

  private func publish(
    _ result: LocalLibraryBootstrapResult,
    from localLibraryBootstrap: any LocalLibraryBootstrapping,
    mayInstallFirstLibrary: Bool
  ) async {
    switch result {
    case .ready(let tracker, let onboarding):
      environment = AppEnvironment(tracker: tracker)
      onboardingResolution = onboarding
      environmentGeneration += 1
      phase = .readyLocal

    case .prompt(let prompt):
      switch prompt.state {
      case .onboardingRequired:
        phase = .onboarding
      case .onboardingRepairRequired(let challenge):
        phase = .onboardingRepairRequired(challenge)
      case .firstInstallRequired:
        guard mayInstallFirstLibrary else {
          publishSafeOpenFailure()
          return
        }
        phase = .installingLocalLibrary
        let nextResult = await localLibraryBootstrap.send(.installFirstLibrary)
        await publish(
          nextResult,
          from: localLibraryBootstrap,
          mayInstallFirstLibrary: false
        )
      case .legacyReviewRequired(let memberNames):
        phase = .legacyReviewRequired(memberNames: memberNames)
      case .legacyLibraryKeptClosed(let memberNames):
        phase = .legacyLibraryKeptClosed(memberNames: memberNames)
      case .protectedDataUnavailable:
        phase = .protectedDataUnavailable
      case .migrationRequired:
        phase = .migrationRequired
      case .migrationRecoveryRequired(let recoveryPhase):
        phase = .migrationRecoveryRequired(phase: recoveryPhase)
      case .generationRecoveryRequired:
        phase = .generationRecoveryRequired
      case .failed(let reason):
        environment = nil
        phase = .failed(reason: reason)
      }
    }
  }
}
