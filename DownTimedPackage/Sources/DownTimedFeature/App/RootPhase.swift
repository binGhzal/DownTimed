public enum RootPhase: Equatable, Sendable {
  case launching
  case onboarding
  case readyLocal
  case failed(message: String)
}
