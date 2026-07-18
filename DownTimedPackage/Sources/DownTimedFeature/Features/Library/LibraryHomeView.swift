import DownTimedApplication
import DownTimedDomain
import SwiftUI

@MainActor
struct LibraryHomeView: View {
  let library: LibraryHomeSnapshot
  let store: TrackerFeatureStore
  @Bindable var presentation: LibraryHomePresentationModel
  let selectedRoute: Binding<AppRoute?>?
  let openRoute: (AppRoute) -> Void
  let now: Date

  @State private var collapsedGroupIDs: Set<ListGroupID> = []
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  @Environment(\.horizontalSizeClass) private var horizontalSizeClass
  @Environment(\.locale) private var locale

  init(
    library: LibraryHomeSnapshot,
    store: TrackerFeatureStore,
    presentation: LibraryHomePresentationModel,
    selectedRoute: Binding<AppRoute?>?,
    openRoute: @escaping (AppRoute) -> Void,
    now: Date = .now
  ) {
    self.library = library
    self.store = store
    self.presentation = presentation
    self.selectedRoute = selectedRoute
    self.openRoute = openRoute
    self.now = now
  }

  var body: some View {
    List {
      TrackerRecoverySection(store: store, scope: .global)

      if trimmedSearchQuery.isEmpty {
        librarySections
      } else {
        searchSections
      }
    }
    .searchable(
      text: $presentation.searchQuery,
      isPresented: $presentation.isSearchPresented,
      placement: searchFieldPlacement,
      prompt: Text(LibraryHomeCopy.searchPrompt)
    )
    .downTimedInsetGroupedListStyle()
    .downTimedCompactListSectionSpacing()
    .headerProminence(.increased)
    .environment(\.defaultMinListRowHeight, 44)
    .frame(maxWidth: horizontalSizeClass == .regular ? 900 : nil)
    .frame(maxWidth: .infinity)
    .background(DownTimedInterfacePalette.groupedBackground)
    .accessibilityIdentifier("dt.library.loaded")
  }

  private var searchFieldPlacement: SearchFieldPlacement {
    #if os(iOS)
      .navigationBarDrawer(displayMode: .always)
    #else
      .automatic
    #endif
  }

  @ViewBuilder
  private var librarySections: some View {
    if let gentle = library.pickUpGently {
      gentleSection(gentle)
    } else if let upNext = library.upNext {
      fallbackUpNextSection(upNext)
    }

    if library.pile.totalCount > 0 || !library.pile.preview.isEmpty {
      pileSection(library.pile)
    } else if !library.recentlyActive.isEmpty {
      fallbackRecentlyActiveSection(library.recentlyActive)
    }

    if !library.listGroups.isEmpty {
      ForEach(library.listGroups) { group in
        listGroupSection(group)
      }
    } else if !library.lists.isEmpty {
      fallbackListsSection(library.lists)
    }
  }

  @ViewBuilder
  private var searchSections: some View {
    let results = presentation.searchResults(
      in: library,
      locale: locale,
      matching: trimmedSearchQuery
    )

    if results.isEmpty {
      Section {
        ContentUnavailableView {
          Label(LibraryHomeCopy.noResultsTitle, systemImage: "magnifyingglass")
        } description: {
          Text(LibraryHomeCopy.noResultsDescription(query: trimmedSearchQuery))
        }
        .listRowBackground(Color.clear)
      }
    } else {
      Section {
        ForEach(results) { result in
          Button {
            activate(result.route)
          } label: {
            LibrarySearchResultRow(result: result)
          }
          .buttonStyle(.plain)
          .accessibilityIdentifier("dt.library.search-result.\(result.route.accessibilitySuffix)")
        }
      } header: {
        LibrarySectionHeader(
          title: LibraryHomeCopy.resultsTitle,
          detail: LibraryHomeCopy.resultCount(results.count)
        )
      }
    }
  }

  private func gentleSection(_ gentle: PickUpGentlySummary) -> some View {
    let timing = LibraryHomeResumePresentation(
      state: gentle.state,
      now: now,
      calendar: .autoupdatingCurrent
    )

    return Section {
      Button {
        activate(.trackingSession(id: gentle.id))
      } label: {
        LibraryGentleCard(summary: gentle, timing: timing)
      }
      .buttonStyle(.plain)
      .listRowBackground(Color.clear)
      .listRowSeparator(.hidden)
      .accessibilityIdentifier("dt.library.pick-up-gently")
    } header: {
      LibrarySectionHeader(
        title: LibraryHomeCopy.pickUpGentlyTitle,
        detail: timing.headerText
      )
    }
  }

  private func pileSection(_ pile: PileSummary) -> some View {
    Section {
      NavigationLink(value: AppRoute.pile) {
        LibrarySectionHeader(
          title: LibraryHomeCopy.pileTitle,
          detail: LibraryHomeText.pileSummary(
            totalCount: pile.totalCount,
            order: pile.order
          )
        )
      }
      .buttonStyle(.plain)
      .frame(minHeight: 44)
      .contentShape(Rectangle())
      .listRowBackground(Color.clear)
      .listRowSeparator(.hidden)
      .accessibilityLabel(LibraryHomeCopy.openPileAccessibilityLabel)
      .accessibilityValue(
        LibraryHomeText.pileSummary(totalCount: pile.totalCount, order: pile.order)
      )
      .accessibilityIdentifier("dt.library.open-pile")

      if dynamicTypeSize.isAccessibilitySize {
        VStack(spacing: 8) {
          ForEach(pile.preview) { entry in
            Button {
              activate(.item(id: entry.media.itemID))
            } label: {
              LibraryPileAccessibilityRow(entry: entry)
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier(
              "dt.library.pile-item.\(entry.media.itemID.accessibilitySuffix)"
            )
          }
        }
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
      } else {
        ScrollView(.horizontal) {
          LazyHStack(alignment: .top, spacing: 8) {
            ForEach(pile.preview) { entry in
              Button {
                activate(.item(id: entry.media.itemID))
              } label: {
                LibraryPilePoster(entry: entry)
              }
              .buttonStyle(.plain)
              .accessibilityIdentifier(
                "dt.library.pile-item.\(entry.media.itemID.accessibilitySuffix)"
              )
            }
          }
          .scrollTargetLayout()
        }
        .scrollIndicators(.hidden)
        .scrollTargetBehavior(.viewAligned)
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
      }
    }
  }

  private func listGroupSection(_ group: LibraryListGroupSummary) -> some View {
    Section {
      DisclosureGroup(isExpanded: groupExpansionBinding(group.id)) {
        VStack(spacing: 2) {
          ForEach(group.lists) { list in
            NavigationLink(value: AppRoute.list(id: list.id)) {
              LibraryListCard(list: list)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("dt.library.list.\(list.id.accessibilitySuffix)")
          }
        }
        .padding(.top, 8)
      } label: {
        LibraryGroupLabel(group: group)
      }
      .tint(.primary)
      .listRowBackground(Color.clear)
      .listRowSeparator(.hidden)
      .accessibilityIdentifier("dt.library.group.\(group.id.accessibilitySuffix)")
    }
  }

  private func fallbackUpNextSection(_ item: MediaSummary) -> some View {
    Section {
      Button {
        activate(.item(id: item.itemID))
      } label: {
        TrackerMediaRow(item: item)
      }
      .buttonStyle(.plain)
    } header: {
      LibrarySectionHeader(title: LibraryHomeCopy.upNextTitle)
    }
  }

  private func fallbackRecentlyActiveSection(
    _ items: [MediaSummary]
  ) -> some View {
    Section {
      ForEach(items) { item in
        Button {
          activate(.item(id: item.itemID))
        } label: {
          TrackerMediaRow(item: item)
        }
        .buttonStyle(.plain)
      }
    } header: {
      LibrarySectionHeader(title: LibraryHomeCopy.recentlyActiveTitle)
    }
  }

  private func fallbackListsSection(_ lists: [ListSummary]) -> some View {
    Section {
      VStack(spacing: 2) {
        ForEach(lists) { list in
          NavigationLink(value: AppRoute.list(id: list.id)) {
            LibraryListCard(list: list)
          }
          .buttonStyle(.plain)
          .accessibilityIdentifier("dt.library.list.\(list.id.accessibilitySuffix)")
        }
      }
    } header: {
      LibrarySectionHeader(
        title: LibraryHomeCopy.listsTitle,
        detail: LibraryHomeText.groupCount(lists.count)
      )
    }
  }

  private var trimmedSearchQuery: String {
    presentation.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private func groupExpansionBinding(_ id: ListGroupID) -> Binding<Bool> {
    Binding(
      get: { !collapsedGroupIDs.contains(id) },
      set: { isExpanded in
        if isExpanded {
          collapsedGroupIDs.remove(id)
        } else {
          collapsedGroupIDs.insert(id)
        }
      }
    )
  }

  private func activate(_ route: AppRoute) {
    if route.usesLibraryHomeDetailSelection, let selectedRoute {
      selectedRoute.wrappedValue = route
    } else {
      openRoute(route)
    }
  }
}

private struct LibrarySectionHeader: View {
  let title: String
  var detail: String?
  var showsDisclosureIndicator = false
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    Group {
      if dynamicTypeSize.isAccessibilitySize {
        VStack(alignment: .leading, spacing: 4) {
          HStack(alignment: .firstTextBaseline, spacing: 8) {
            titleLabel
            Spacer(minLength: 8)
            disclosureIndicator
          }
          if let detail {
            detailLabel(detail, alignment: .leading)
          }
        }
      } else {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
          titleLabel
          Spacer(minLength: 8)
          if let detail {
            detailLabel(detail, alignment: .trailing)
          }
          disclosureIndicator
        }
      }
    }
    .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
  }

  private var titleLabel: some View {
    Text(title)
      .font(.title3.weight(.semibold))
      .foregroundStyle(.primary)
      .textCase(nil)
      .fixedSize(horizontal: false, vertical: true)
  }

  private func detailLabel(
    _ detail: String,
    alignment: TextAlignment
  ) -> some View {
    Text(detail)
      .font(.caption)
      .foregroundStyle(.secondary)
      .multilineTextAlignment(alignment)
      .textCase(nil)
      .fixedSize(horizontal: false, vertical: true)
  }

  @ViewBuilder
  private var disclosureIndicator: some View {
    if showsDisclosureIndicator {
      Image(systemName: "chevron.right")
        .font(.caption.weight(.semibold))
        .foregroundStyle(.tertiary)
        .accessibilityHidden(true)
    }
  }
}

private struct LibraryGentleCard: View {
  let summary: PickUpGentlySummary
  let timing: LibraryHomeResumePresentation
  @Environment(\.horizontalSizeClass) private var horizontalSizeClass
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    Group {
      if dynamicTypeSize.isAccessibilitySize {
        VStack(alignment: .leading, spacing: 12) {
          artwork
          cardContent
        }
      } else {
        HStack(alignment: .top, spacing: 14) {
          artwork
          cardContent
        }
      }
    }
    .padding(8)
    .background(.background, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    .overlay {
      RoundedRectangle(cornerRadius: 16, style: .continuous)
        .stroke(DownTimedInterfacePalette.separator, lineWidth: 0.5)
    }
    .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(LibraryHomeCopy.continueItemAccessibilityLabel(summary.media.title))
    .accessibilityValue(
      LibraryHomeCopy.continueItemAccessibilityValue(
        timing: timing.headerText,
        checkpoint: summary.nextCheckpointMetadata,
        progress: summary.progressContext,
        detail: summary.media.detail
      )
    )
    .accessibilityHint(LibraryHomeCopy.openTrackingSessionAccessibilityHint)
  }

  private var artwork: some View {
    TrackerArtwork(
      assetName: summary.media.assetName,
      fallbackSystemImage: summary.media.kind.trackerSystemImage,
      width: 90,
      height: 134
    )
  }

  private var cardContent: some View {
    VStack(alignment: .leading, spacing: 5) {
      Text(dynamicTypeSize.isAccessibilitySize ? timing.compactBadgeText : timing.badgeText)
        .font(.caption2)
        .foregroundStyle(.black)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(DownTimedInterfacePalette.lime, in: Capsule())
        .fixedSize(horizontal: false, vertical: true)

      Text(summary.media.title)
        .font(.headline)
        .foregroundStyle(.primary)
        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
        .fixedSize(horizontal: false, vertical: true)
      Text(summary.nextCheckpointMetadata)
        .font(.caption)
        .foregroundStyle(.secondary)
        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
        .fixedSize(horizontal: false, vertical: true)
      Text(summary.progressContext)
        .font(.caption2)
        .foregroundStyle(.secondary)
        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
        .fixedSize(horizontal: false, vertical: true)

      Spacer(minLength: 2)

      if dynamicTypeSize.isAccessibilitySize {
        VStack(alignment: .leading, spacing: 8) {
          progress
          continueLabel
        }
      } else if horizontalSizeClass == .regular {
        HStack(spacing: 14) {
          progress
            .frame(maxWidth: 122)
          Spacer(minLength: 14)
          continueLabel
        }
      } else {
        ViewThatFits(in: .horizontal) {
          HStack(spacing: 14) {
            progress
              .frame(maxWidth: 122)
            continueLabel
          }
          VStack(alignment: .leading, spacing: 6) {
            progress
            continueLabel
          }
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  @ViewBuilder
  private var progress: some View {
    if let fraction = summary.media.progressFraction {
      ProgressView(value: fraction)
        .tint(DownTimedInterfacePalette.lime)
        .accessibilityLabel(LibraryHomeCopy.progressAccessibilityLabel)
        .accessibilityValue(summary.media.detail)
    }
  }

  private var continueLabel: some View {
    Text(LibraryHomeCopy.continueAction)
      .font(.caption)
      .foregroundStyle(.black)
      .frame(minWidth: 100, minHeight: 32)
      .background(DownTimedInterfacePalette.lime, in: Capsule())
  }
}

private struct LibraryPilePoster: View {
  let entry: PileItemSummary

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      TrackerArtwork(
        assetName: entry.media.assetName,
        fallbackSystemImage: entry.media.kind.trackerSystemImage,
        width: 104,
        height: 136
      )
      Text(entry.media.title)
        .font(.caption)
        .foregroundStyle(.primary)
        .lineLimit(2, reservesSpace: true)
      Text(entry.secondaryMetadata)
        .font(.caption2)
        .foregroundStyle(.secondary)
        .lineLimit(2, reservesSpace: true)
    }
    .frame(width: 104, alignment: .topLeading)
    .contentShape(Rectangle())
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(entry.media.title)
    .accessibilityValue(entry.secondaryMetadata)
    .accessibilityHint(LibraryHomeCopy.openItemAccessibilityHint)
  }
}

private struct LibraryPileAccessibilityRow: View {
  let entry: PileItemSummary

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      TrackerArtwork(
        assetName: entry.media.assetName,
        fallbackSystemImage: entry.media.kind.trackerSystemImage,
        width: 72,
        height: 100
      )
      VStack(alignment: .leading, spacing: 4) {
        Text(entry.media.title)
          .font(.headline)
          .foregroundStyle(.primary)
          .fixedSize(horizontal: false, vertical: true)
        Text(entry.secondaryMetadata)
          .font(.subheadline)
          .foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .frame(maxWidth: .infinity, minHeight: 100, alignment: .leading)
    .contentShape(Rectangle())
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(entry.media.title)
    .accessibilityValue(entry.secondaryMetadata)
    .accessibilityHint(LibraryHomeCopy.openItemAccessibilityHint)
  }
}

private struct LibraryGroupLabel: View {
  let group: LibraryListGroupSummary

  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    DownTimedAdaptiveStack(
      horizontalAlignment: .firstTextBaseline,
      horizontalSpacing: 8,
      verticalSpacing: 4
    ) {
      Text(group.title)
        .font(.title3.weight(.semibold))
        .foregroundStyle(.primary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
      Text(LibraryHomeText.groupCount(group.totalListCount))
        .font(.caption)
        .foregroundStyle(.secondary)
        .multilineTextAlignment(dynamicTypeSize.isAccessibilitySize ? .leading : .trailing)
        .fixedSize(horizontal: false, vertical: true)
    }
    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
    .accessibilityElement(children: .combine)
  }
}

private struct LibraryListCard: View {
  let list: ListSummary

  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  @Environment(\.locale) private var locale

  var body: some View {
    DownTimedAdaptiveStack(
      horizontalAlignment: .center,
      horizontalSpacing: 12,
      verticalSpacing: 8
    ) {
      Image(systemName: list.systemImage)
        .font(.body)
        .foregroundStyle(.primary)
        .frame(width: 24)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 2) {
        Text(list.title)
          .font(.headline)
          .foregroundStyle(.primary)
          .lineLimit(DownTimedDynamicTypeLayout.lineLimit(2, at: dynamicTypeSize))
        Text(LibraryHomeText.metrics(list.counts, locale: locale))
          .font(.caption)
          .foregroundStyle(.secondary)
          .lineLimit(DownTimedDynamicTypeLayout.lineLimit(2, at: dynamicTypeSize))
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      Text(LibraryHomeText.uppercaseKind(list.kind, locale: locale))
        .font(.caption2)
        .foregroundStyle(.tertiary)
        .lineLimit(DownTimedDynamicTypeLayout.lineLimit(1, at: dynamicTypeSize))
    }
    .padding(.horizontal, 14)
    .padding(.vertical, dynamicTypeSize.isAccessibilitySize ? 12 : 0)
    .frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
    .background(.background, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    .overlay {
      RoundedRectangle(cornerRadius: 16, style: .continuous)
        .stroke(DownTimedInterfacePalette.separator, lineWidth: 0.5)
    }
    .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(
      LibraryHomeCopy.listAccessibilityLabel(
        title: list.title,
        kind: LibraryHomeText.kind(list.kind, locale: locale)
      )
    )
    .accessibilityValue(LibraryHomeText.metrics(list.counts, locale: locale))
    .accessibilityHint(LibraryHomeCopy.openListAccessibilityHint)
  }
}

private struct LibrarySearchResultRow: View {
  let result: LibraryHomeSearchResult

  var body: some View {
    HStack(spacing: 12) {
      Image(systemName: result.systemImage)
        .font(.body)
        .foregroundStyle(.secondary)
        .frame(width: 28)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 2) {
        Text(result.title)
          .font(.headline)
          .foregroundStyle(.primary)
        Text(result.subtitle)
          .font(.subheadline)
          .foregroundStyle(.secondary)
          .lineLimit(2)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      Image(systemName: "chevron.right")
        .font(.caption.weight(.semibold))
        .foregroundStyle(.tertiary)
        .accessibilityHidden(true)
    }
    .frame(minHeight: 44)
    .contentShape(Rectangle())
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(result.title)
    .accessibilityValue(result.subtitle)
  }
}

private enum LibraryHomeCopy {
  static let searchPrompt = DownTimedLocalization.localized(.librarySearchPrompt)

  static let noResultsTitle = DownTimedLocalization.localized(.librarySearchEmptyTitle)

  static func noResultsDescription(query: String) -> String {
    DownTimedLocalization.localized(.librarySearchEmptyDescription(query))
  }

  static let resultsTitle = DownTimedLocalization.localized(.librarySearchResultsTitle)

  static func resultCount(_ count: Int) -> String {
    DownTimedLocalization.localized(.librarySearchResultsCount(count))
  }

  static let pickUpGentlyTitle = DownTimedLocalization.localized(.librarySectionPickUpGently)

  static let pileTitle = DownTimedLocalization.localized(.librarySectionPile)

  static let openPileAccessibilityLabel = DownTimedLocalization.localized(
    .libraryPileOpenAccessibilityLabel)

  static let upNextTitle = DownTimedLocalization.localized(.librarySectionUpNext)

  static let recentlyActiveTitle = DownTimedLocalization.localized(.librarySectionRecentlyActive)

  static let listsTitle = DownTimedLocalization.localized(.librarySectionLists)

  static func continueItemAccessibilityLabel(_ title: String) -> String {
    DownTimedLocalization.localized(.libraryResumeOpenAccessibilityLabel(title))
  }

  static func continueItemAccessibilityValue(
    timing: String,
    checkpoint: String,
    progress: String,
    detail: String
  ) -> String {
    DownTimedLocalization.localized(
      .libraryResumeOpenAccessibilityValue(timing, checkpoint, progress, detail))
  }

  static let openTrackingSessionAccessibilityHint = DownTimedLocalization.localized(
    .libraryResumeOpenAccessibilityHint)

  static let progressAccessibilityLabel = DownTimedLocalization.localized(
    .libraryProgressAccessibilityLabel)

  static let continueAction = DownTimedLocalization.localized(.actionContinue)

  static let openItemAccessibilityHint = DownTimedLocalization.localized(
    .libraryItemOpenAccessibilityHint)

  static func listAccessibilityLabel(title: String, kind: String) -> String {
    DownTimedLocalization.localized(.libraryListAccessibilityLabel(title, kind))
  }

  static let openListAccessibilityHint = DownTimedLocalization.localized(
    .libraryListOpenAccessibilityHint)
}

extension AppRoute {
  var usesLibraryHomeDetailSelection: Bool {
    switch self {
    case .item, .dataManagement, .settings:
      true
    case .pile, .list, .trackingSession, .logEvent:
      false
    }
  }

  fileprivate var accessibilitySuffix: String {
    switch self {
    case .pile:
      "pile"
    case .list(let id):
      "list-\(id.accessibilitySuffix)"
    case .item(let id):
      "item-\(id.accessibilitySuffix)"
    case .trackingSession(let id):
      "session-\(id.accessibilitySuffix)"
    case .logEvent(let id):
      "log-\(id.accessibilitySuffix)"
    case .dataManagement:
      "data-management"
    case .settings:
      "settings"
    }
  }
}

extension View {
  @ViewBuilder
  func downTimedInsetGroupedListStyle() -> some View {
    #if os(iOS)
      listStyle(.insetGrouped)
    #else
      listStyle(.automatic)
    #endif
  }

  @ViewBuilder
  func downTimedCompactListSectionSpacing() -> some View {
    #if os(iOS)
      listSectionSpacing(.compact)
    #else
      self
    #endif
  }
}
