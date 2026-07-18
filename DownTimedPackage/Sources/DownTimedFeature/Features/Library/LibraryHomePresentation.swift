import DownTimedApplication
import DownTimedDomain
import Foundation
import Observation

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
    calendar: Calendar,
    locale: Locale = .current
  ) {
    let eventDate: Date
    let isActive: Bool
    switch state {
    case .active(let lastActivityAt):
      eventDate = lastActivityAt
      isActive = true
    case .paused(let since):
      eventDate = since
      isActive = false
    }
    compactBadgeText =
      isActive
      ? DownTimedLocalization.localized(.libraryResumeActiveBadgeCompact, locale: locale)
      : DownTimedLocalization.localized(.libraryResumePausedBadgeCompact, locale: locale)

    let elapsedDays = max(
      0,
      calendar.dateComponents(
        [.day],
        from: calendar.startOfDay(for: eventDate),
        to: calendar.startOfDay(for: now)
      ).day ?? 0
    )
    switch (isActive, elapsedDays) {
    case (true, 0):
      headerText = DownTimedLocalization.localized(.libraryResumeActiveToday, locale: locale)
      badgeText = DownTimedLocalization.localized(.libraryResumeActiveBadgeToday, locale: locale)
    case (true, 1):
      headerText = DownTimedLocalization.localized(.libraryResumeActiveYesterday, locale: locale)
      badgeText = DownTimedLocalization.localized(
        .libraryResumeActiveBadgeDaysAgo(elapsedDays), locale: locale)
    case (true, _):
      headerText = DownTimedLocalization.localized(
        .libraryResumeActiveDaysAgo(elapsedDays), locale: locale)
      badgeText = DownTimedLocalization.localized(
        .libraryResumeActiveBadgeDaysAgo(elapsedDays), locale: locale)
    case (false, 0):
      headerText = DownTimedLocalization.localized(.libraryResumePausedToday, locale: locale)
      badgeText = DownTimedLocalization.localized(.libraryResumePausedBadgeToday, locale: locale)
    case (false, 1):
      headerText = DownTimedLocalization.localized(.libraryResumePausedYesterday, locale: locale)
      badgeText = DownTimedLocalization.localized(
        .libraryResumePausedBadgeDaysAgo(elapsedDays),
        locale: locale
      )
    case (false, _):
      headerText = DownTimedLocalization.localized(
        .libraryResumePausedDaysAgo(elapsedDays), locale: locale)
      badgeText = DownTimedLocalization.localized(
        .libraryResumePausedBadgeDaysAgo(elapsedDays), locale: locale)
    }
  }
}

enum LibraryHomeText {
  static func pileSummary(
    totalCount: Int,
    order: LibraryPileOrder,
    locale: Locale = .current
  ) -> String {
    let localizedOrder = orderTitle(order, locale: locale)
    return DownTimedLocalization.localized(
      .libraryPileSummary(totalCount, localizedOrder), locale: locale)
  }

  static func groupCount(_ count: Int, locale: Locale = .current) -> String {
    DownTimedLocalization.localized(.libraryListCount(count), locale: locale)
  }

  static func metrics(
    _ counts: LibraryListCountSummary,
    locale: Locale = .current
  ) -> String {
    let localizedMetrics = [counts.primary, counts.secondary]
      .compactMap { $0 }
      .map { metric($0, locale: locale) }
    guard let first = localizedMetrics.first else { return "" }
    guard localizedMetrics.count > 1 else { return first }
    return DownTimedLocalization.localized(
      .libraryMetricsPair(first, localizedMetrics[1]), locale: locale)
  }

  static func kind(_ kind: DowntimeListKind, locale: Locale = .current) -> String {
    switch kind {
    case .todo:
      DownTimedLocalization.localized(.libraryListKindTodo, locale: locale)
    case .collection:
      DownTimedLocalization.localized(.libraryListKindCollection, locale: locale)
    case .smart:
      DownTimedLocalization.localized(.libraryListKindSmart, locale: locale)
    }
  }

  static func uppercaseKind(
    _ kind: DowntimeListKind,
    locale: Locale = .current
  ) -> String {
    self.kind(kind, locale: locale).uppercased(with: locale)
  }

  private static func orderTitle(
    _ order: LibraryPileOrder,
    locale: Locale
  ) -> String {
    switch order {
    case .manual:
      DownTimedLocalization.localized(.libraryPileOrderManualLowercase, locale: locale)
    }
  }

  private static func metric(
    _ count: LibraryListMetricCount,
    locale: Locale
  ) -> String {
    switch count.metric {
    case .active:
      DownTimedLocalization.localized(.libraryMetricActive(count.value), locale: locale)
    case .completed:
      DownTimedLocalization.localized(.libraryMetricCompleted(count.value), locale: locale)
    case .items:
      DownTimedLocalization.localized(.libraryMetricItems(count.value), locale: locale)
    case .enjoyed:
      DownTimedLocalization.localized(.libraryMetricEnjoyed(count.value), locale: locale)
    case .derivedMatches:
      DownTimedLocalization.localized(.libraryMetricDerivedMatches(count.value), locale: locale)
    case .rules:
      DownTimedLocalization.localized(.libraryMetricRules(count.value), locale: locale)
    }
  }
}

struct LibraryHomeSearchResult: Identifiable, Equatable, Sendable {
  let route: AppRoute
  let title: String
  let subtitle: String
  let systemImage: String
  fileprivate let normalizedSearchableText: String

  var id: AppRoute { route }
}

struct LibraryHomeSearchIndex: Equatable, Sendable {
  let entries: [LibraryHomeSearchResult]
  let locale: Locale

  init(library: LibraryHomeSnapshot, locale: Locale = .current) {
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
          normalizedSearchableText: Self.normalized(
            ([title, subtitle] + keywords).joined(separator: " "),
            locale: locale
          )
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
        keywords: [media.detail, media.kind.trackerTitle(locale: locale)] + keywords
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
        title: DownTimedLocalization.localized(.libraryPileTitleWithArticle, locale: locale),
        subtitle: LibraryHomeText.pileSummary(
          totalCount: library.pile.totalCount,
          order: library.pile.order,
          locale: locale
        ),
        systemImage: "tray.full",
        keywords: [
          DownTimedLocalization.localized(.librarySearchKeywordInbox, locale: locale),
          DownTimedLocalization.localized(.librarySearchKeywordUnfiled, locale: locale),
        ]
      )
    }
    for entry in library.pile.preview {
      appendMedia(
        entry.media,
        subtitle: entry.secondaryMetadata,
        keywords: [
          DownTimedLocalization.localized(.librarySearchKeywordPile, locale: locale),
          DownTimedLocalization.localized(.librarySearchKeywordUnfiled, locale: locale),
        ]
      )
    }

    if let upNext = library.upNext {
      appendMedia(
        upNext,
        keywords: [
          DownTimedLocalization.localized(.librarySearchKeywordUpNext, locale: locale)
        ]
      )
    }
    for media in library.recentlyActive {
      appendMedia(
        media,
        keywords: [
          DownTimedLocalization.localized(.librarySearchKeywordRecentlyActive, locale: locale)
        ]
      )
    }

    for group in library.listGroups {
      for list in group.lists {
        append(
          route: .list(id: list.id),
          title: list.title,
          subtitle: LibraryHomeText.metrics(list.counts, locale: locale),
          systemImage: list.systemImage,
          keywords: [group.title, LibraryHomeText.kind(list.kind, locale: locale)]
        )
      }
    }
    for list in library.lists {
      append(
        route: .list(id: list.id),
        title: list.title,
        subtitle: LibraryHomeText.metrics(list.counts, locale: locale),
        systemImage: list.systemImage,
        keywords: [LibraryHomeText.kind(list.kind, locale: locale)]
      )
    }

    entries = results
    self.locale = locale
  }

  func results(matching query: String) -> [LibraryHomeSearchResult] {
    let tokens = Self.normalized(query, locale: locale)
      .split(whereSeparator: \.isWhitespace)
      .map(String.init)
    guard !tokens.isEmpty else { return [] }

    return entries.filter { result in
      tokens.allSatisfy(result.normalizedSearchableText.contains)
    }
  }

  private static func normalized(_ value: String, locale: Locale) -> String {
    value.lowercased(with: locale).folding(
      options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
      locale: locale
    )
  }
}

@MainActor
final class LibraryHomeSearchIndexCache {
  typealias Builder = (LibraryHomeSnapshot, Locale) -> LibraryHomeSearchIndex

  private struct Input: Equatable {
    let library: LibraryHomeSnapshot
    let locale: Locale
  }

  private struct Projection {
    let input: Input
    let index: LibraryHomeSearchIndex
  }

  private let build: Builder
  private var projection: Projection?

  init(
    build: @escaping Builder = { library, locale in
      LibraryHomeSearchIndex(library: library, locale: locale)
    }
  ) {
    self.build = build
  }

  func index(
    for library: LibraryHomeSnapshot,
    locale: Locale
  ) -> LibraryHomeSearchIndex {
    let input = Input(library: library, locale: locale)
    if let projection, projection.input == input {
      return projection.index
    }

    let index = build(library, locale)
    projection = Projection(input: input, index: index)
    return index
  }
}

@MainActor
@Observable
final class LibraryHomePresentationModel {
  var searchQuery = ""
  var isSearchPresented = false

  @ObservationIgnored private let searchIndexCache: LibraryHomeSearchIndexCache

  init(searchIndexCache: LibraryHomeSearchIndexCache = LibraryHomeSearchIndexCache()) {
    self.searchIndexCache = searchIndexCache
  }

  func searchResults(
    in library: LibraryHomeSnapshot,
    locale: Locale,
    matching query: String
  ) -> [LibraryHomeSearchResult] {
    searchIndexCache.index(for: library, locale: locale).results(matching: query)
  }
}
