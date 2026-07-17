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
  public private(set) var launchAttempt: Int
  public private(set) var environmentGeneration: Int

  @ObservationIgnored
  private let environmentFactory: (@Sendable () async throws -> AppEnvironment)?

  @ObservationIgnored
  private let onboardingReceiptLoader:
    (@Sendable () async throws -> OnboardingReceiptStatus)?

  @ObservationIgnored
  private let onboardingReceiptWriter:
    (@Sendable (PrivateCloudOnboardingChoice) async throws -> Void)?

  @ObservationIgnored
  private var inFlightTask: Task<AppEnvironment, any Error>?

  @ObservationIgnored
  private var resolvedAttempt: Int?

  @ObservationIgnored
  private var onboardingReceiptStatus: OnboardingReceiptStatus?

  public init() {
    environment = nil
    phase = .onboarding
    launchAttempt = 0
    environmentGeneration = 0
    environmentFactory = nil
    onboardingReceiptLoader = nil
    onboardingReceiptWriter = nil
  }

  public init(
    environmentFactory: @escaping @Sendable () async throws -> AppEnvironment
  ) {
    environment = nil
    phase = .launching
    launchAttempt = 0
    environmentGeneration = 0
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
    phase = .launching
    launchAttempt = 0
    environmentGeneration = 0
    self.environmentFactory = environmentFactory
    self.onboardingReceiptLoader = onboardingReceiptLoader
    self.onboardingReceiptWriter = onboardingReceiptWriter
  }

  public init(environment: AppEnvironment) {
    self.environment = environment
    phase = .readyLocal
    launchAttempt = 0
    environmentGeneration = 1
    environmentFactory = nil
    onboardingReceiptLoader = nil
    onboardingReceiptWriter = nil
  }

  public var canRetry: Bool {
    guard environmentFactory != nil, inFlightTask == nil, environment == nil else {
      return false
    }
    return onboardingReceiptStatus != .missing
  }

  public func startIfNeeded() async {
    guard await mayPrepareEnvironment() else { return }
    await openEnvironment(forceNewAttempt: false)
  }

  public func retry() async {
    guard await mayPrepareEnvironment() else { return }
    await openEnvironment(forceNewAttempt: true)
  }

  public func completeRequiredOnboarding(
    privateCloudChoice: PrivateCloudOnboardingChoice
  ) async {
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
        message: "Your privacy choice couldn’t be saved. Your local library was not opened or reset."
      )
    }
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
        message: "Your saved privacy choice couldn’t be read. Your local library was not opened or reset."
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
    phase = .failed(
      message: "Your local library couldn’t be opened. Your data was not reset."
    )
  }
}
