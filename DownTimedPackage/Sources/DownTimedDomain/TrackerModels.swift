public enum ContentKind: String, Codable, CaseIterable, Sendable {
  case book, audiobook, movie, television, game, album, podcast
}

public enum LibraryVisibility: String, Codable, Sendable {
  case active, archived, trashed
}

public enum ListEntryState: String, Codable, Sendable {
  case active, completed, hidden
}

public enum TrackingSessionState: String, Codable, Sendable {
  case planned, active, paused, completed, abandoned, cancelled
}

public struct TrackerItemState: Equatable, Sendable {
  public var libraryVisibility: LibraryVisibility
  public var listEntryState: ListEntryState
  public var trackingState: TrackingSessionState?
  public var logEventCount: Int

  public init(
    libraryVisibility: LibraryVisibility,
    listEntryState: ListEntryState,
    trackingState: TrackingSessionState?,
    logEventCount: Int
  ) {
    self.libraryVisibility = libraryVisibility
    self.listEntryState = listEntryState
    self.trackingState = trackingState
    self.logEventCount = logEventCount
  }

  public func settingListEntryState(_ state: ListEntryState) -> Self {
    var copy = self
    copy.listEntryState = state
    return copy
  }
}
