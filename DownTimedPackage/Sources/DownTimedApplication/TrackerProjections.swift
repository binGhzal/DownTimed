import DownTimedDomain
import Foundation

public struct MediaSummary: Identifiable, Equatable, Sendable {
  public let id: LibraryItemID
  public var itemID: LibraryItemID { id }
  public let title: String
  public let subtitle: String
  public let detail: String
  public let kind: ContentKind
  public let progressFraction: Double?
  public let assetName: String
  public let trackingLifecycleRevision: Int

  public init(
    id: LibraryItemID,
    title: String,
    subtitle: String,
    detail: String,
    kind: ContentKind,
    progressFraction: Double?,
    assetName: String,
    trackingLifecycleRevision: Int = 0
  ) {
    self.id = id
    self.title = title
    self.subtitle = subtitle
    self.detail = detail
    self.kind = kind
    self.progressFraction = progressFraction
    self.assetName = assetName
    self.trackingLifecycleRevision = trackingLifecycleRevision
  }

  public func settingTrackingLifecycleRevision(_ revision: Int) -> Self {
    Self(
      id: id,
      title: title,
      subtitle: subtitle,
      detail: detail,
      kind: kind,
      progressFraction: progressFraction,
      assetName: assetName,
      trackingLifecycleRevision: revision
    )
  }

  public func hidingNumericProgress() -> Self {
    Self(
      id: id,
      title: title,
      subtitle: "Just Enjoying",
      detail: "Started",
      kind: kind,
      progressFraction: nil,
      assetName: assetName,
      trackingLifecycleRevision: trackingLifecycleRevision
    )
  }
}

public struct LibraryItemDetailSnapshot: Equatable, Sendable {
  public let item: MediaSummary
  public let currentSession: TrackingSessionSummary?

  public init(
    item: MediaSummary,
    currentSession: TrackingSessionSummary?
  ) {
    self.item = item
    self.currentSession = currentSession
  }
}

public enum LibraryListMetric: String, CaseIterable, Equatable, Sendable {
  case active
  case completed
  case items
  case enjoyed
  case derivedMatches
  case rules
}

public struct LibraryListMetricCount: Equatable, Sendable {
  public let value: Int
  public let metric: LibraryListMetric

  public init(value: Int, metric: LibraryListMetric) {
    self.value = value
    self.metric = metric
  }
}

public struct LibraryListCountSummary: Equatable, Sendable {
  public let primary: LibraryListMetricCount
  public let secondary: LibraryListMetricCount?

  public init(
    primary: LibraryListMetricCount,
    secondary: LibraryListMetricCount? = nil
  ) {
    self.primary = primary
    self.secondary = secondary
  }
}

public struct ListSummary: Identifiable, Equatable, Sendable {
  public let id: ListID
  public let title: String
  public let kind: DowntimeListKind
  public let counts: LibraryListCountSummary
  public let systemImage: String
  public var count: Int { counts.primary.value }

  public init(
    id: ListID,
    title: String,
    kind: DowntimeListKind,
    counts: LibraryListCountSummary,
    systemImage: String
  ) {
    self.id = id
    self.title = title
    self.kind = kind
    self.counts = counts
    self.systemImage = systemImage
  }
}

public struct LibraryListGroupSummary: Identifiable, Equatable, Sendable {
  public let id: ListGroupID
  public let title: String
  public let totalListCount: Int
  public let lists: [ListSummary]

  public init?(
    id: ListGroupID,
    title: String,
    totalListCount: Int,
    lists: [ListSummary]
  ) {
    guard totalListCount >= 0, totalListCount >= lists.count else { return nil }
    self.id = id
    self.title = title
    self.totalListCount = totalListCount
    self.lists = lists
  }
}

public enum PickUpGentlyState: Equatable, Sendable {
  case active(lastActivityAt: Date)
  case paused(since: Date)
}

public struct PickUpGentlySummary: Identifiable, Equatable, Sendable {
  public let id: TrackingSessionID
  public let media: MediaSummary
  public let state: PickUpGentlyState
  public let nextCheckpointMetadata: String
  public let progressContext: String

  public init(
    id: TrackingSessionID,
    media: MediaSummary,
    state: PickUpGentlyState,
    nextCheckpointMetadata: String,
    progressContext: String
  ) {
    self.id = id
    self.media = media
    self.state = state
    self.nextCheckpointMetadata = nextCheckpointMetadata
    self.progressContext = progressContext
  }
}

public enum LibraryPileOrder: String, CaseIterable, Equatable, Sendable {
  case manual
}

public struct PileItemSummary: Identifiable, Equatable, Sendable {
  public let id: PileEntryID
  public let media: MediaSummary
  public let secondaryMetadata: String

  public init(
    id: PileEntryID,
    media: MediaSummary,
    secondaryMetadata: String
  ) {
    self.id = id
    self.media = media
    self.secondaryMetadata = secondaryMetadata
  }
}

public struct PileSummary: Equatable, Sendable {
  public static let empty = Self(totalCount: 0, order: .manual, preview: [])!

  public let totalCount: Int
  public let order: LibraryPileOrder
  public let preview: [PileItemSummary]

  public init?(
    totalCount: Int,
    order: LibraryPileOrder,
    preview: [PileItemSummary]
  ) {
    guard totalCount >= 0, totalCount >= preview.count else { return nil }
    self.totalCount = totalCount
    self.order = order
    self.preview = preview
  }
}

public struct LibraryHomeSnapshot: Equatable, Sendable {
  public let upNext: MediaSummary?
  public let lists: [ListSummary]
  public let recentlyActive: [MediaSummary]
  public let pickUpGently: PickUpGentlySummary?
  public let pile: PileSummary
  public let listGroups: [LibraryListGroupSummary]

  public init(
    upNext: MediaSummary?,
    lists: [ListSummary],
    recentlyActive: [MediaSummary],
    pickUpGently: PickUpGentlySummary? = nil,
    pile: PileSummary = .empty,
    listGroups: [LibraryListGroupSummary] = []
  ) {
    self.upNext = upNext
    self.lists = lists
    self.recentlyActive = recentlyActive
    self.pickUpGently = pickUpGently
    self.pile = pile
    self.listGroups = listGroups
  }
}

public struct TrackingSessionSummary: Identifiable, Equatable, Sendable {
  public let id: TrackingSessionID
  public var sessionID: TrackingSessionID { id }
  public let media: MediaSummary
  public var itemID: LibraryItemID { media.itemID }
  public let mode: TrackingMode
  public let state: TrackingSessionState
  public let startDate: Date
  public let lifecycleRevision: Int
  public let progressBasis: ProgressProjectionBasis

  public init(
    id: TrackingSessionID,
    media: MediaSummary,
    mode: TrackingMode,
    state: TrackingSessionState,
    startDate: Date,
    lifecycleRevision: Int,
    progressBasis: ProgressProjectionBasis = .emptyV1
  ) {
    self.id = id
    self.media = media
    self.mode = mode
    self.state = state
    self.startDate = startDate
    self.lifecycleRevision = lifecycleRevision
    self.progressBasis = progressBasis
  }

  public func transitioning(
    to state: TrackingSessionState,
    lifecycleRevision: Int
  ) -> Self {
    Self(
      id: id,
      media: media,
      mode: mode,
      state: state,
      startDate: startDate,
      lifecycleRevision: lifecycleRevision,
      progressBasis: progressBasis
    )
  }
}

public struct EnjoyingSnapshot: Equatable, Sendable {
  public let continueItem: TrackingSessionSummary?
  public let inProgress: [TrackingSessionSummary]
  public let paused: [TrackingSessionSummary]

  public init(
    continueItem: TrackingSessionSummary?,
    inProgress: [TrackingSessionSummary],
    paused: [TrackingSessionSummary]
  ) {
    self.continueItem = continueItem
    self.inProgress = inProgress
    self.paused = paused
  }
}

public struct LogbookEntry: Identifiable, Equatable, Sendable {
  public let id: LogEventID
  public let itemID: LibraryItemID
  public let title: String
  public let eventDescription: String
  public let occurrence: LogOccurrence
  public let recordedAt: Date
  public let kind: ContentKind
  public let assetName: String

  public init(
    id: LogEventID,
    itemID: LibraryItemID,
    title: String,
    eventDescription: String,
    occurrence: LogOccurrence,
    recordedAt: Date,
    kind: ContentKind,
    assetName: String
  ) {
    self.id = id
    self.itemID = itemID
    self.title = title
    self.eventDescription = eventDescription
    self.occurrence = occurrence
    self.recordedAt = recordedAt
    self.kind = kind
    self.assetName = assetName
  }

  public init(
    id: LogEventID,
    itemID: LibraryItemID,
    title: String,
    eventDescription: String,
    legacyOccurredAt: Date,
    recordedAt: Date,
    kind: ContentKind,
    assetName: String
  ) {
    self.id = id
    self.itemID = itemID
    self.title = title
    self.eventDescription = eventDescription
    occurrence = .instant(legacyOccurredAt)
    self.recordedAt = recordedAt
    self.kind = kind
    self.assetName = assetName
  }
}

public struct LogbookSection: Identifiable, Equatable, Sendable {
  public let id: String
  public let title: String
  public let entries: [LogbookEntry]

  public init(id: String, title: String, entries: [LogbookEntry]) {
    self.id = id
    self.title = title
    self.entries = entries
  }
}

public struct LogbookSnapshot: Equatable, Sendable {
  public let sections: [LogbookSection]
  public let monthSummary: String
  public let yearSummary: String

  public init(sections: [LogbookSection], monthSummary: String, yearSummary: String) {
    self.sections = sections
    self.monthSummary = monthSummary
    self.yearSummary = yearSummary
  }
}

public struct TrackerFixture: Equatable, Sendable {
  public let referenceDate: Date
  public let timeZoneIdentifier: String
  public let libraryHome: LibraryHomeSnapshot
  public let enjoying: EnjoyingSnapshot
  public let logbook: LogbookSnapshot
  public let canonicalLibraryItems: [MediaSummary]
  public let canonicalTrackingSessions: [TrackingSessionSummary]
  public let canonicalLogEvents: [LogbookEntry]

  public init(
    referenceDate: Date,
    timeZoneIdentifier: String,
    libraryHome: LibraryHomeSnapshot,
    enjoying: EnjoyingSnapshot,
    logbook: LogbookSnapshot,
    canonicalLibraryItems: [MediaSummary] = [],
    canonicalTrackingSessions: [TrackingSessionSummary] = [],
    canonicalLogEvents: [LogbookEntry] = []
  ) {
    self.referenceDate = referenceDate
    self.timeZoneIdentifier = timeZoneIdentifier
    self.libraryHome = libraryHome
    self.enjoying = enjoying
    self.logbook = logbook
    self.canonicalLibraryItems = canonicalLibraryItems
    self.canonicalTrackingSessions = canonicalTrackingSessions
    self.canonicalLogEvents = canonicalLogEvents
  }
}
