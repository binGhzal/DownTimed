public enum PrivateCloudOnboardingChoice: Equatable, Sendable {
  case keepEnabled
  case optOut
}

public enum PrivateCloudSyncPreferenceTransitionError: Error, Equatable, Sendable {
  case onboardingAlreadyResolved
}

public struct PrivateCloudSyncPreference: Equatable, Sendable {
  public enum State: Equatable, Sendable {
    case awaitingDisclosure
    case enabled
    case optedOut
  }

  public static let defaultOnboardingChoice: PrivateCloudOnboardingChoice = .keepEnabled
  public static let initial = Self(state: .awaitingDisclosure)

  public let state: State

  public var mayAttemptReplication: Bool {
    state == .enabled
  }

  public func resolvingOnboarding(
    choice: PrivateCloudOnboardingChoice
  ) throws(PrivateCloudSyncPreferenceTransitionError) -> Self {
    guard state == .awaitingDisclosure else {
      throw .onboardingAlreadyResolved
    }

    switch choice {
    case .keepEnabled:
      return Self(state: .enabled)
    case .optOut:
      return Self(state: .optedOut)
    }
  }

  private init(state: State) {
    self.state = state
  }
}
