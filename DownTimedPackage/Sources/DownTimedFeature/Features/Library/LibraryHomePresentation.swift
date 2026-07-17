import DownTimedApplication
import DownTimedDomain
import Foundation

extension LibraryHomeSnapshot {
  var isVisuallyEmpty: Bool {
    upNext == nil
      && lists.isEmpty
      && recentlyActive.isEmpty
      && pickUpGently == nil
      && pile.totalCount == 0
      && pile.preview.isEmpty
      && listGroups.isEmpty
  }
}

struct LibraryHomeResumePresentation: Equatable, Sendable {
  let headerText: String
  let badgeText: String
  let compactBadgeText: String

  init(
    headerText: String,
    badgeText: String,
    compactBadgeText: String
  ) {
    self.headerText = headerText
    self.badgeText = badgeText
    self.compactBadgeText = compactBadgeText
  }

  init(
    state: PickUpGentlyState,
    now: Date,
    calendar: Calendar
  ) {
    let eventDate: Date
    let verb: String
    switch state {
    case .active(let lastActivityAt):
      eventDate = lastActivityAt
      verb = "Active"
    case .paused(let since):
      eventDate = since
      verb = "Paused"
    }
    compactBadgeText = verb.uppercased()

    let elapsedDays = max(
      0,
      calendar.dateComponents(
        [.day],
        from: calendar.startOfDay(for: eventDate),
        to: calendar.startOfDay(for: now)
      ).day ?? 0
    )
    switch elapsedDays {
    case 0:
      headerText = "\(verb) today"
      badgeText = "\(verb.uppercased()) TODAY"
    case 1:
      headerText = "\(verb) yesterday"
      badgeText = "\(verb.uppercased()) 1 DAY"
    default:
      headerText = "\(verb) \(elapsedDays) days ago"
      badgeText = "\(verb.uppercased()) \(elapsedDays) DAYS"
    }
  }
}

enum LibraryHomeText {
  static func pileSummary(
    totalCount: Int,
    order: LibraryPileOrder
  ) -> String {
    "\(totalCount) unfiled · \(orderTitle(order)) order"
  }

  static func groupCount(_ count: Int) -> String {
    "\(count) \(count == 1 ? "list" : "lists")"
  }

  static func metrics(_ counts: LibraryListCountSummary) -> String {
    [counts.primary, counts.secondary]
      .compactMap { $0 }
      .map(metric)
      .joined(separator: " · ")
  }

  static func kind(_ kind: DowntimeListKind) -> String {
    switch kind {
    case .todo: "Todo"
    case .collection: "Collection"
    case .smart: "Smart"
    }
  }

  private static func orderTitle(_ order: LibraryPileOrder) -> String {
    switch order {
    case .manual: "manual"
    }
  }

  private static func metric(_ count: LibraryListMetricCount) -> String {
    let label: String
    switch count.metric {
    case .active:
      label = "active"
    case .completed:
      label = "completed"
    case .items:
      label = count.value == 1 ? "item" : "items"
    case .enjoyed:
      label = "enjoyed"
    case .derivedMatches:
      label = count.value == 1 ? "derived match" : "derived matches"
    case .rules:
      label = count.value == 1 ? "rule" : "rules"
    }
    return "\(count.value) \(label)"
  }
}

struct LibraryHomeSearchResult: Identifiable, Equatable, Sendable {
  let route: AppRoute
  let title: String
  let subtitle: String
  let systemImage: String
  fileprivate let searchableText: String

  var id: AppRoute { route }
}

struct LibraryHomeSearchIndex: Equatable, Sendable {
  let entries: [LibraryHomeSearchResult]

  init(library: LibraryHomeSnapshot) {
    var results: [LibraryHomeSearchResult] = []
    var seenRoutes: Set<AppRoute> = []

    func append(
      route: AppRoute,
      title: String,
      subtitle: String,
      systemImage: String,
      keywords: [String] = []
    ) {
      guard seenRoutes.insert(route).inserted else { return }
      results.append(
        LibraryHomeSearchResult(
          route: route,
          title: title,
          subtitle: subtitle,
          systemImage: systemImage,
          searchableText: ([title, subtitle] + keywords).joined(separator: " ")
        )
      )
    }

    func appendMedia(
      _ media: MediaSummary,
      subtitle: String? = nil,
      keywords: [String] = []
    ) {
      append(
        route: .item(id: media.itemID),
        title: media.title,
        subtitle: subtitle ?? media.subtitle,
        systemImage: media.kind.trackerSystemImage,
        keywords: [media.detail, media.kind.trackerTitle] + keywords
      )
    }

    if let gentle = library.pickUpGently {
      appendMedia(
        gentle.media,
        subtitle: gentle.nextCheckpointMetadata,
        keywords: [gentle.progressContext]
      )
    }

    if library.pile.totalCount > 0 || !library.pile.preview.isEmpty {
      append(
        route: .pile,
        title: "The Pile",
        subtitle: LibraryHomeText.pileSummary(
          totalCount: library.pile.totalCount,
          order: library.pile.order
        ),
        systemImage: "tray.full",
        keywords: ["inbox", "unfiled"]
      )
    }
    for entry in library.pile.preview {
      appendMedia(
        entry.media,
        subtitle: entry.secondaryMetadata,
        keywords: ["pile", "unfiled"]
      )
    }

    if let upNext = library.upNext {
      appendMedia(upNext, keywords: ["up next"])
    }
    for media in library.recentlyActive {
      appendMedia(media, keywords: ["recently active"])
    }

    for group in library.listGroups {
      for list in group.lists {
        append(
          route: .list(id: list.id),
          title: list.title,
          subtitle: LibraryHomeText.metrics(list.counts),
          systemImage: list.systemImage,
          keywords: [group.title, LibraryHomeText.kind(list.kind)]
        )
      }
    }
    for list in library.lists {
      append(
        route: .list(id: list.id),
        title: list.title,
        subtitle: LibraryHomeText.metrics(list.counts),
        systemImage: list.systemImage,
        keywords: [LibraryHomeText.kind(list.kind)]
      )
    }

    entries = results
  }

  func results(matching query: String) -> [LibraryHomeSearchResult] {
    let tokens = Self.normalized(query)
      .split(whereSeparator: \.isWhitespace)
      .map(String.init)
    guard !tokens.isEmpty else { return [] }

    return entries.filter { result in
      let haystack = Self.normalized(result.searchableText)
      return tokens.allSatisfy(haystack.contains)
    }
  }

  private static func normalized(_ value: String) -> String {
    value.folding(
      options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
      locale: Locale(identifier: "en_US_POSIX")
    )
  }
}
