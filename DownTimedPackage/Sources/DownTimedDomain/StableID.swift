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
public enum ListGroupTag: Sendable {}
public enum PileEntryTag: Sendable {}
public enum ListEntryTag: Sendable {}
public enum CaptureReviewTag: Sendable {}
public enum TrackingSessionTag: Sendable {}
public enum SessionLifecycleEventTag: Sendable {}
public enum ProgressEventTag: Sendable {}
public enum LogEventTag: Sendable {}
public enum CommandTag: Sendable {}

public typealias ContentRecordID = StableID<ContentRecordTag>
public typealias LibraryItemID = StableID<LibraryItemTag>
public typealias ListID = StableID<ListTag>
public typealias ListGroupID = StableID<ListGroupTag>
public typealias PileEntryID = StableID<PileEntryTag>
public typealias ListEntryID = StableID<ListEntryTag>
public typealias CaptureReviewID = StableID<CaptureReviewTag>
public typealias TrackingSessionID = StableID<TrackingSessionTag>
public typealias SessionLifecycleEventID = StableID<SessionLifecycleEventTag>
public typealias ProgressEventID = StableID<ProgressEventTag>
public typealias LogEventID = StableID<LogEventTag>
public typealias CommandID = StableID<CommandTag>
