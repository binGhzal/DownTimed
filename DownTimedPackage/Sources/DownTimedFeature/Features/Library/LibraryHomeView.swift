import DownTimedApplication
import DownTimedDomain
import SwiftUI

@MainActor
struct LibraryHomeView: View {
  let library: LibraryHomeSnapshot
  let store: TrackerFeatureStore
  @Binding var searchQuery: String
  @Binding var isSearchPresented: Bool
  let selectedRoute: Binding<AppRoute?>?
  let openRoute: (AppRoute) -> Void
  let now: Date

  @State private var collapsedGroupIDs: Set<ListGroupID> = []
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  @Environment(\.horizontalSizeClass) private var horizontalSizeClass

  init(
    library: LibraryHomeSnapshot,
    store: TrackerFeatureStore,
    searchQuery: Binding<String>,
    isSearchPresented: Binding<Bool>,
    selectedRoute: Binding<AppRoute?>?,
    openRoute: @escaping (AppRoute) -> Void,
    now: Date = .now
  ) {
    self.library = library
    self.store = store
    _searchQuery = searchQuery
    _isSearchPresented = isSearchPresented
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
      text: $searchQuery,
      isPresented: $isSearchPresented,
      prompt: Text("Search Library")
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
    let results = LibraryHomeSearchIndex(library: library)
      .results(matching: trimmedSearchQuery)

    if results.isEmpty {
      Section {
        ContentUnavailableView {
          Label("No Results", systemImage: "magnifyingglass")
        } description: {
          Text("No loaded Library items or lists match “\(trimmedSearchQuery)”.")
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
          title: "Results",
          detail: "\(results.count) \(results.count == 1 ? "match" : "matches")"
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
        title: "Pick up gently",
        detail: timing.headerText
      )
    }
  }

  private func pileSection(_ pile: PileSummary) -> some View {
    Section {
      Button {
        activate(.pile)
      } label: {
        LibrarySectionHeader(
          title: "The Pile",
          detail: LibraryHomeText.pileSummary(
            totalCount: pile.totalCount,
            order: pile.order
          ),
          showsDisclosureIndicator: true
        )
      }
      .buttonStyle(.plain)
      .frame(minHeight: 44)
      .contentShape(Rectangle())
      .listRowBackground(Color.clear)
      .listRowSeparator(.hidden)
      .accessibilityLabel("Open The Pile")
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
            Button {
              activate(.list(id: list.id))
            } label: {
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
      LibrarySectionHeader(title: "Up Next")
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
      LibrarySectionHeader(title: "Recently Active")
    }
  }

  private func fallbackListsSection(_ lists: [ListSummary]) -> some View {
    Section {
      VStack(spacing: 2) {
        ForEach(lists) { list in
          Button {
            activate(.list(id: list.id))
          } label: {
            LibraryListCard(list: list)
          }
          .buttonStyle(.plain)
          .accessibilityIdentifier("dt.library.list.\(list.id.accessibilitySuffix)")
        }
      }
    } header: {
      LibrarySectionHeader(
        title: "Lists",
        detail: LibraryHomeText.groupCount(lists.count)
      )
    }
  }

  private var trimmedSearchQuery: String {
    searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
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
    if let selectedRoute {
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
    .accessibilityLabel("Continue \(summary.media.title)")
    .accessibilityValue(
      "\(timing.headerText), \(summary.nextCheckpointMetadata), "
        + "\(summary.progressContext), \(summary.media.detail)"
    )
    .accessibilityHint("Opens the tracking session")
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
        .accessibilityLabel("Progress")
        .accessibilityValue(summary.media.detail)
    }
  }

  private var continueLabel: some View {
    Text("Continue")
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
    .accessibilityHint("Opens the item")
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
    .accessibilityHint("Opens the item")
  }
}

private struct LibraryGroupLabel: View {
  let group: LibraryListGroupSummary

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 8) {
      Text(group.title)
        .font(.title3.weight(.semibold))
        .foregroundStyle(.primary)
      Spacer(minLength: 8)
      Text(LibraryHomeText.groupCount(group.totalListCount))
        .font(.caption)
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.trailing)
    }
    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
    .accessibilityElement(children: .combine)
  }
}

private struct LibraryListCard: View {
  let list: ListSummary

  var body: some View {
    HStack(spacing: 12) {
      Image(systemName: list.systemImage)
        .font(.body)
        .foregroundStyle(.primary)
        .frame(width: 24)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 2) {
        Text(list.title)
          .font(.headline)
          .foregroundStyle(.primary)
          .lineLimit(2)
        Text(LibraryHomeText.metrics(list.counts))
          .font(.caption)
          .foregroundStyle(.secondary)
          .lineLimit(2)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      Text(LibraryHomeText.kind(list.kind).uppercased())
        .font(.caption2)
        .foregroundStyle(.tertiary)
        .lineLimit(1)
      Image(systemName: "chevron.right")
        .font(.caption.weight(.semibold))
        .foregroundStyle(.tertiary)
        .accessibilityHidden(true)
    }
    .padding(.horizontal, 14)
    .frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
    .background(.background, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    .overlay {
      RoundedRectangle(cornerRadius: 16, style: .continuous)
        .stroke(DownTimedInterfacePalette.separator, lineWidth: 0.5)
    }
    .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("\(list.title), \(LibraryHomeText.kind(list.kind)) list")
    .accessibilityValue(LibraryHomeText.metrics(list.counts))
    .accessibilityHint("Opens the list")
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

extension AppRoute {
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
