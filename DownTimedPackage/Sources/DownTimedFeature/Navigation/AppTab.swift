public enum AppTab: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
  case library
  case enjoying
  case logbook

  public var id: String { rawValue }

  public var title: String {
    switch self {
    case .library: "Library"
    case .enjoying: "Enjoying"
    case .logbook: "Logbook"
    }
  }

  public var systemImage: String {
    switch self {
    case .library: "rectangle.stack"
    case .enjoying: "play.circle"
    case .logbook: "clock.arrow.trianglehead.counterclockwise.rotate.90"
    }
  }

  public var accessibilityIdentifier: String {
    "dt.tab.\(rawValue)"
  }
}
