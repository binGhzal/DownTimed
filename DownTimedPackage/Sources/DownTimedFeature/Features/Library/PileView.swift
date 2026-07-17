import DownTimedApplication
import DownTimedDomain
import SwiftUI

@MainActor
struct PileRouteContainer: View {
  let openRoute: (AppRoute) -> Void
  let presentCapture: () -> Void
  @State private var presentation: PilePresentationModel

  init(
    service: any PileQuerying,
    openRoute: @escaping (AppRoute) -> Void,
    presentCapture: @escaping () -> Void
  ) {
    self.init(
      presentation: PilePresentationModel(service: service),
      openRoute: openRoute,
      presentCapture: presentCapture
    )
  }

  init(
    presentation: PilePresentationModel,
    openRoute: @escaping (AppRoute) -> Void,
    presentCapture: @escaping () -> Void
  ) {
    self.openRoute = openRoute
    self.presentCapture = presentCapture
    _presentation = State(initialValue: presentation)
  }

  var body: some View {
    PileView(
      presentation: presentation,
      openRoute: openRoute,
      presentCapture: presentCapture
    )
  }
}

@MainActor
struct PileView: View {
  @Bindable var presentation: PilePresentationModel
  let openRoute: (AppRoute) -> Void
  let presentCapture: () -> Void

  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  @Environment(\.horizontalSizeClass) private var horizontalSizeClass

  private var store: PileFeatureStore { presentation.store }

  var body: some View {
    screenContent
      .searchable(
        text: $presentation.searchText,
        isPresented: $presentation.isSearchPresented,
        prompt: Text("Search Pile")
      )
      .alert("Filing behavior", isPresented: $presentation.isFilingBehaviorPresented) {
        Button("Done", role: .cancel) {}
      } message: {
        Text(
          "Filing adds the item to the chosen list and removes only its Pile placement. The item, progress, sessions, notes, and Logbook history stay unchanged."
        )
      }
  }

  private var screenContent: some View {
    content
      .navigationTitle(usesGrid ? "" : "Pile")
      .toolbar {
        ToolbarItemGroup(placement: .primaryAction) {
          if !usesGrid {
            filterMenu
            sortMenu
          }
        }
      }
      .task(id: pendingQuery) {
        if pendingQuery.searchText != store.query.searchText {
          try? await Task.sleep(for: .milliseconds(250))
          guard !Task.isCancelled else { return }
        }
        await store.apply(query: pendingQuery)
      }
      .accessibilityIdentifier("dt.pile.screen")
  }

  @ViewBuilder
  private var content: some View {
    switch store.phase {
    case .idle, .loading:
      ProgressView("Loading Pile")
        .accessibilityIdentifier("dt.pile.loading")

    case .failed:
      ContentUnavailableView {
        Label("Pile Unavailable", systemImage: "square.stack.3d.up")
      } description: {
        Text(store.issue?.message ?? PileFeatureIssue.loadingFailed.message)
      } actions: {
        Button("Try Again") {
          Task { await store.reload() }
        }
        .accessibilityIdentifier("dt.pile.retry")
      }

    case .ready:
      if store.entries.isEmpty {
        emptyState
      } else if usesGrid {
        gridContent
      } else {
        listContent
      }
    }
  }

  private var gridContent: some View {
    ScrollView {
      LazyVStack(alignment: .leading, spacing: 22) {
        gridHeader

        if let issue = store.issue {
          PileIssueBanner(issue: issue) {
            Task { await store.reload() }
          }
        }

        VStack(alignment: .leading, spacing: 12) {
          Text("Unfiled")
            .font(.title3.weight(.semibold))

          LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 300, maximum: 420), spacing: 20)],
            alignment: .leading,
            spacing: 18
          ) {
            ForEach(store.entries) { entry in
              Button {
                openRoute(.item(id: entry.media.itemID))
              } label: {
                PileGridCard(entry: entry)
              }
              .buttonStyle(.plain)
              .accessibilityIdentifier("dt.pile.item.\(entry.id.accessibilitySuffix)")
            }
          }
          .scrollTargetLayout()
        }

        paginationControl
        VStack(alignment: .leading, spacing: 10) {
          Text("Filing behavior")
            .font(.title3.weight(.semibold))
          filingBehaviorNote
        }
      }
      .frame(maxWidth: 900, alignment: .leading)
      .padding(.horizontal, 24)
      .padding(.vertical, 20)
      .frame(maxWidth: .infinity)
    }
    .scrollPosition(id: $presentation.scrollAnchor)
    .background(DownTimedInterfacePalette.groupedBackground)
  }

  private var gridHeader: some View {
    HStack(alignment: .top, spacing: 16) {
      PileHeader(
        totalCount: store.totalCount,
        showsTitle: true,
        hasActiveFilter: hasActiveFilter,
        hasCustomSort: presentation.sort != .manual
      )
      Spacer(minLength: 12)
      HStack(spacing: 8) {
        filterMenu
        sortMenu
      }
      .buttonStyle(.bordered)
      .controlSize(.large)
    }
  }

  private var listContent: some View {
    List {
      Section {
        PileHeader(
          totalCount: store.totalCount,
          showsTitle: false,
          hasActiveFilter: hasActiveFilter,
          hasCustomSort: presentation.sort != .manual
        )
        .listRowBackground(Color.clear)
        .listRowInsets(.init(top: 8, leading: 4, bottom: 8, trailing: 4))
      }

      if let issue = store.issue {
        Section {
          PileIssueBanner(issue: issue) {
            Task { await store.reload() }
          }
        }
      }

      Section("Unfiled") {
        ForEach(store.entries) { entry in
          Button {
            openRoute(.item(id: entry.media.itemID))
          } label: {
            TrackerMediaRow(item: entry.media)
          }
          .buttonStyle(.plain)
          .accessibilityIdentifier("dt.pile.item.\(entry.id.accessibilitySuffix)")
        }
      }

      if store.hasMore || store.isLoadingMore {
        Section {
          paginationControl
        }
      }

      Section("Filing behavior") {
        filingBehaviorNote
      }
    }
    .scrollPosition(id: $presentation.scrollAnchor)
    .downTimedInsetGroupedListStyle()
  }

  private var emptyState: some View {
    ContentUnavailableView {
      Label(
        hasActiveFilter ? "No Matching Items" : "The Pile Is Clear",
        systemImage: hasActiveFilter ? "line.3.horizontal.decrease.circle" : "square.stack.3d.up"
      )
    } description: {
      if hasActiveFilter {
        Text("No unfiled items match the current search and filters.")
      } else {
        Text("New captures can wait here until you are ready to organize them.")
      }
    } actions: {
      if hasActiveFilter {
        Button("Clear Search and Filters", action: clearQuery)
          .accessibilityIdentifier("dt.pile.clear-query")
      } else {
        Button("Add Item", action: presentCapture)
          .accessibilityIdentifier("dt.pile.add-item")
      }
    }
    .accessibilityIdentifier(hasActiveFilter ? "dt.pile.filtered-empty" : "dt.pile.empty")
  }

  @ViewBuilder
  private var paginationControl: some View {
    if store.isLoadingMore {
      ProgressView("Loading More")
        .frame(maxWidth: .infinity)
        .accessibilityIdentifier("dt.pile.loading-more")
    } else if store.hasMore {
      Button {
        Task { await store.loadNextPage() }
      } label: {
        Text("Load More")
          .frame(maxWidth: .infinity, minHeight: 44)
      }
      .buttonStyle(.bordered)
      .accessibilityIdentifier("dt.pile.load-more")
    }
  }

  private var filingBehaviorNote: some View {
    HStack(alignment: .firstTextBaseline, spacing: 12) {
      Text("Moving a placement never changes progress or Logbook history.")
        .font(.subheadline)
        .foregroundStyle(DownTimedInterfacePalette.supportingText)
      Spacer(minLength: 8)
      Button("Review") {
        presentation.isFilingBehaviorPresented = true
      }
      .font(.subheadline.weight(.semibold))
      .accessibilityIdentifier("dt.pile.review-filing-behavior")
    }
    .padding(14)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(
      DownTimedInterfacePalette.subtleFill,
      in: RoundedRectangle(cornerRadius: 12, style: .continuous)
    )
  }

  private var filterMenu: some View {
    Menu {
      ForEach(ContentKind.allCases, id: \.rawValue) { kind in
        Button {
          if presentation.selectedKinds.contains(kind) {
            presentation.selectedKinds.remove(kind)
          } else {
            presentation.selectedKinds.insert(kind)
          }
        } label: {
          if presentation.selectedKinds.contains(kind) {
            Label(kind.trackerTitle, systemImage: "checkmark")
          } else {
            Text(kind.trackerTitle)
          }
        }
      }
      if !presentation.selectedKinds.isEmpty {
        Divider()
        Button("Clear Content Filters") {
          presentation.selectedKinds.removeAll()
        }
      }
    } label: {
      Label("Filter", systemImage: "line.3.horizontal.decrease")
    }
    .accessibilityLabel("Filter")
    .accessibilityValue(filterAccessibilityValue)
    .accessibilityIdentifier("dt.pile.filter")
  }

  private var sortMenu: some View {
    Menu {
      Picker("Sort Pile", selection: $presentation.sort) {
        ForEach(PileSort.allCases, id: \.rawValue) { option in
          Text(option.pileTitle).tag(option)
        }
      }
    } label: {
      Label("Sort", systemImage: "arrow.up.arrow.down")
    }
    .accessibilityLabel("Sort")
    .accessibilityValue(presentation.sort.pileTitle)
    .accessibilityIdentifier("dt.pile.sort")
  }

  private var filterAccessibilityValue: String {
    let kinds =
      presentation.selectedKinds
      .sorted { $0.trackerTitle.localizedStandardCompare($1.trackerTitle) == .orderedAscending }
      .map(\.trackerTitle)
    return kinds.isEmpty ? "All content types" : kinds.joined(separator: ", ")
  }

  private var pendingQuery: PileQueryDescriptor {
    PileQueryDescriptor(
      searchText: presentation.searchText,
      contentKinds: Array(presentation.selectedKinds),
      sort: presentation.sort
    )
  }

  private var hasActiveFilter: Bool {
    pendingQuery.searchText != nil
      || !pendingQuery.contentKinds.isEmpty
  }

  private var usesGrid: Bool {
    horizontalSizeClass == .regular && !dynamicTypeSize.isAccessibilitySize
  }

  private func clearQuery() {
    presentation.searchText = ""
    presentation.selectedKinds.removeAll()
  }
}

private struct PileHeader: View {
  let totalCount: Int
  let showsTitle: Bool
  let hasActiveFilter: Bool
  let hasCustomSort: Bool

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      if showsTitle {
        Text("Pile")
          .font(.largeTitle)
      }
      Text(countDescription)
        .font(.subheadline)
        .foregroundStyle(DownTimedInterfacePalette.supportingText)
      Text("A calm inbox for things you have not organized yet.")
        .font(.body)
        .foregroundStyle(DownTimedInterfacePalette.supportingText)
      if hasActiveFilter || hasCustomSort {
        Text(contextDescription)
          .font(.caption)
          .foregroundStyle(DownTimedInterfacePalette.supportingText)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private var countDescription: String {
    let noun = totalCount == 1 ? "item" : "items"
    return hasActiveFilter
      ? "\(totalCount) matching unfiled \(noun)"
      : "\(totalCount) unfiled \(noun)"
  }

  private var contextDescription: String {
    switch (hasActiveFilter, hasCustomSort) {
    case (true, true): "Search or filters applied · Custom sort"
    case (true, false): "Search or filters applied"
    case (false, true): "Custom sort applied"
    case (false, false): ""
    }
  }
}

private struct PileGridCard: View {
  let entry: PileEntryProjection

  var body: some View {
    HStack(alignment: .top, spacing: 14) {
      TrackerArtwork(
        assetName: entry.media.assetName,
        fallbackSystemImage: entry.media.kind.trackerSystemImage,
        width: 88,
        height: 130
      )

      VStack(alignment: .leading, spacing: 7) {
        Text(entry.media.title)
          .font(.headline)
          .lineLimit(2)
        Text(entry.secondaryMetadata)
          .font(.subheadline)
          .foregroundStyle(DownTimedInterfacePalette.supportingText)
          .lineLimit(2)
        Spacer(minLength: 4)
        if let progress = entry.media.progressFraction {
          HStack(spacing: 10) {
            ProgressView(value: progress)
              .tint(DownTimedInterfacePalette.lime)
            Text(progress, format: .percent.precision(.fractionLength(0)))
              .font(.caption.weight(.semibold))
              .monospacedDigit()
          }
        } else {
          Text(entry.media.detail)
            .font(.caption)
            .foregroundStyle(DownTimedInterfacePalette.supportingText)
        }
      }
      .frame(maxWidth: .infinity, minHeight: 130, alignment: .leading)
    }
    .padding(10)
    .frame(maxWidth: .infinity, minHeight: 150, alignment: .leading)
    .background(
      DownTimedInterfacePalette.subtleFill,
      in: RoundedRectangle(cornerRadius: 14, style: .continuous)
    )
    .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    .accessibilityElement(children: .combine)
    .accessibilityLabel("\(entry.media.title), \(entry.media.kind.trackerTitle)")
    .accessibilityValue("\(entry.secondaryMetadata), \(entry.media.detail)")
  }
}

private struct PileIssueBanner: View {
  let issue: PileFeatureIssue
  let retry: () -> Void

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 12) {
      Text(issue.message)
        .font(.subheadline)
      Spacer(minLength: 8)
      Button("Refresh", action: retry)
    }
    .padding(14)
    .frame(maxWidth: .infinity)
    .background(
      DownTimedInterfacePalette.subtleFill,
      in: RoundedRectangle(cornerRadius: 12, style: .continuous)
    )
    .accessibilityIdentifier("dt.pile.issue")
  }
}

extension PileSort {
  fileprivate var pileTitle: String {
    switch self {
    case .manual: "Manual Order"
    case .titleAscending: "Title, A to Z"
    case .titleDescending: "Title, Z to A"
    case .progressAscending: "Progress, Low to High"
    case .progressDescending: "Progress, High to Low"
    }
  }
}

#if DEBUG
  private struct PilePreviewQueryService: PileQuerying {
    let entries: [PileEntryProjection]

    func pilePage(
      matching query: PileQueryDescriptor,
      request: PageRequest
    ) async throws -> PilePageSnapshot {
      try request.validate(for: query.fingerprint)
      let matches = entries.filter { entry in
        let searchMatches =
          query.searchText.map { search in
            entry.media.title.localizedCaseInsensitiveContains(search)
              || entry.secondaryMetadata.localizedCaseInsensitiveContains(search)
          } ?? true
        let kindMatches =
          query.contentKinds.isEmpty
          || query.contentKinds.contains(entry.media.kind)
        return searchMatches && kindMatches
      }
      guard
        let snapshot = PilePageSnapshot(
          pileRevision: 0,
          totalCount: matches.count,
          query: query,
          request: request,
          elements: Array(matches.prefix(request.limit.rawValue)),
          nextCursor: nil
        )
      else {
        throw PilePreviewError.invalidSnapshot
      }
      return snapshot
    }
  }

  private enum PilePreviewError: Error {
    case invalidSnapshot
  }

  @MainActor
  private struct PilePreviewHost: View {
    @State private var presentation = PilePresentationModel(
      service: PilePreviewQueryService(entries: PilePreviewData.entries)
    )

    var body: some View {
      NavigationStack {
        PileView(
          presentation: presentation,
          openRoute: { _ in },
          presentCapture: {}
        )
      }
      .tint(.primary)
    }
  }

  private enum PilePreviewData {
    static let entries: [PileEntryProjection] = [
      entry(
        offset: 1,
        title: "Northbound Static",
        subtitle: "Episode 4 next",
        kind: .television,
        progress: 0.40,
        assetName: "northbound-static"
      ),
      entry(
        offset: 2,
        title: "Harbor of Paper Suns",
        subtitle: "Chapter 5 of 14",
        kind: .book,
        progress: 0.36,
        assetName: "harbor-of-paper-suns"
      ),
      entry(
        offset: 3,
        title: "Mosslight Circuit",
        subtitle: "4 hours played",
        kind: .game,
        progress: 0.15,
        assetName: "mosslight-circuit"
      ),
      entry(
        offset: 4,
        title: "Copper Sky",
        subtitle: "6 of 11 tracks",
        kind: .album,
        progress: 0.55,
        assetName: "copper-sky"
      ),
    ]

    private static func entry(
      offset: Int,
      title: String,
      subtitle: String,
      kind: ContentKind,
      progress: Double,
      assetName: String
    ) -> PileEntryProjection {
      let entryUUID = UUID(
        uuidString: String(format: "00000000-0000-0000-0000-%012d", offset)
      )!
      let itemUUID = UUID(
        uuidString: String(format: "00000000-0000-0000-0001-%012d", offset)
      )!
      return PileEntryProjection(
        id: PileEntryID(rawValue: entryUUID),
        media: MediaSummary(
          id: LibraryItemID(rawValue: itemUUID),
          title: title,
          subtitle: subtitle,
          detail: progress.formatted(.percent.precision(.fractionLength(0))),
          kind: kind,
          progressFraction: progress,
          assetName: assetName
        ),
        secondaryMetadata: "\(kind.trackerTitle) · \(subtitle)",
        placementRevision: 0
      )!
    }
  }

  #Preview("Pile") {
    PilePreviewHost()
  }
#endif
