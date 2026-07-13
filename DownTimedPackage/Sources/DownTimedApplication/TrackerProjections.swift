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

  public init(
    id: LibraryItemID,
    title: String,
    subtitle: String,
    detail: String,
    kind: ContentKind,
    progressFraction: Double?,
    assetName: String
  ) {
    self.id = id
    self.title = title
    self.subtitle = subtitle
    self.detail = detail
    self.kind = kind
    self.progressFraction = progressFraction
    self.assetName = assetName
  }
}

public struct ListSummary: Identifiable, Equatable, Sendable {
  public let id: ListID
  public let title: String
  public let count: Int
  public let systemImage: String

  public init(id: ListID, title: String, count: Int, systemImage: String) {
    self.id = id
    self.title = title
    self.count = count
    self.systemImage = systemImage
  }
}

public struct LibraryHomeSnapshot: Equatable, Sendable {
  public let upNext: MediaSummary?
  public let lists: [ListSummary]
  public let recentlyActive: [MediaSummary]

  public init(
    upNext: MediaSummary?,
    lists: [ListSummary],
    recentlyActive: [MediaSummary]
  ) {
    self.upNext = upNext
    self.lists = lists
    self.recentlyActive = recentlyActive
  }
}

public struct EnjoyingSnapshot: Equatable, Sendable {
  public let continueItem: MediaSummary?
  public let inProgress: [MediaSummary]
  public let paused: [MediaSummary]

  public init(
    continueItem: MediaSummary?,
    inProgress: [MediaSummary],
    paused: [MediaSummary]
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
  public let date: Date
  public let kind: ContentKind
  public let assetName: String

  public init(
    id: LogEventID,
    itemID: LibraryItemID,
    title: String,
    eventDescription: String,
    date: Date,
    kind: ContentKind,
    assetName: String
  ) {
    self.id = id
    self.itemID = itemID
    self.title = title
    self.eventDescription = eventDescription
    self.date = date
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
  public let libraryHome: LibraryHomeSnapshot
  public let enjoying: EnjoyingSnapshot
  public let logbook: LogbookSnapshot

  public init(
    referenceDate: Date,
    libraryHome: LibraryHomeSnapshot,
    enjoying: EnjoyingSnapshot,
    logbook: LogbookSnapshot
  ) {
    self.referenceDate = referenceDate
    self.libraryHome = libraryHome
    self.enjoying = enjoying
    self.logbook = logbook
  }
}
