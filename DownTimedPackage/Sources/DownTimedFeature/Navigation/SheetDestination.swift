import DownTimedDomain

public enum SheetDestination: Hashable, Identifiable, Sendable {
  case capture
  case updateProgress(TrackingSessionID)
  case editLogEvent(LogEventID)

  public var id: String {
    switch self {
    case .capture:
      "capture"
    case .updateProgress(let id):
      "update-progress-\(id.rawValue.uuidString.lowercased())"
    case .editLogEvent(let id):
      "edit-log-event-\(id.rawValue.uuidString.lowercased())"
    }
  }
}
