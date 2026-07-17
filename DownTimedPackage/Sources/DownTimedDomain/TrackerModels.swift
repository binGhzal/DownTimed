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

public enum TrackingMode: String, Codable, CaseIterable, Sendable {
  case justEnjoying
  case quickLog
  case simpleCounter
  case keepAJournal
  case checkThingsOff
}

public enum TrackerCommandSource: String, Codable, Sendable {
  case app
}

public struct TrackerItemState: Equatable, Sendable {
  public var libraryVisibility: LibraryVisibility
  public var trackingState: TrackingSessionState?
  public var logEventCount: Int

  public init(
    libraryVisibility: LibraryVisibility,
    trackingState: TrackingSessionState?,
    logEventCount: Int
  ) {
    self.libraryVisibility = libraryVisibility
    self.trackingState = trackingState
    self.logEventCount = logEventCount
  }
}

public struct ListEntryPlacementState: Equatable, Sendable {
  public let id: ListEntryID
  public let listID: ListID
  public let itemID: LibraryItemID
  public let state: ListEntryState

  public init(
    id: ListEntryID,
    listID: ListID,
    itemID: LibraryItemID,
    state: ListEntryState
  ) {
    self.id = id
    self.listID = listID
    self.itemID = itemID
    self.state = state
  }

  public func settingState(_ state: ListEntryState) -> Self {
    Self(id: id, listID: listID, itemID: itemID, state: state)
  }
}
