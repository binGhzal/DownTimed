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
    case .library: "books.vertical"
    case .enjoying: "play.circle"
    case .logbook: "clock.arrow.circlepath"
    }
  }

  public var accessibilityIdentifier: String {
    "dt.tab.\(rawValue)"
  }
}
