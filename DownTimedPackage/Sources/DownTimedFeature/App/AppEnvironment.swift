import DownTimedApplication
import Observation
import SwiftUI

public struct AppEnvironment: Sendable {
  public let trackerQueries: any TrackerQuerying
  public let trackerCommands: any TrackerCommanding

  public init(
    trackerQueries: any TrackerQuerying,
    trackerCommands: any TrackerCommanding
  ) {
    self.trackerQueries = trackerQueries
    self.trackerCommands = trackerCommands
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
  public let environment: AppEnvironment?

  public init() {
    environment = nil
    phase = .onboarding
  }

  public init(environment: AppEnvironment) {
    self.environment = environment
    phase = .readyLocal
  }
}
