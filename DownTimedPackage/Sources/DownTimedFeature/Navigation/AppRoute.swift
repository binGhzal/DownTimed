import DownTimedDomain

public enum AppRoute: Codable, Hashable, Sendable {
  case pile
  case list(id: ListID)
  case item(id: LibraryItemID)
  case trackingSession(id: TrackingSessionID)
  case logEvent(id: LogEventID)
  case dataManagement
  case settings
}
