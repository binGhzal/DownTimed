import Foundation

@frozen
public struct StableID<Tag: Sendable>: RawRepresentable, Codable, Hashable, Sendable {
  public let rawValue: UUID

  public init(rawValue: UUID) { self.rawValue = rawValue }
  public init() { self.rawValue = UUID() }
}

public enum ContentRecordTag: Sendable {}
public enum LibraryItemTag: Sendable {}
public enum ListTag: Sendable {}
public enum TrackingSessionTag: Sendable {}
public enum ProgressEventTag: Sendable {}
public enum LogEventTag: Sendable {}
public enum CommandTag: Sendable {}

public typealias ContentRecordID = StableID<ContentRecordTag>
public typealias LibraryItemID = StableID<LibraryItemTag>
public typealias ListID = StableID<ListTag>
public typealias TrackingSessionID = StableID<TrackingSessionTag>
public typealias ProgressEventID = StableID<ProgressEventTag>
public typealias LogEventID = StableID<LogEventTag>
public typealias CommandID = StableID<CommandTag>
