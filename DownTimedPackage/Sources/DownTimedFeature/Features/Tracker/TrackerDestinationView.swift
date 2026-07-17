import DownTimedApplication
import SwiftUI

enum TrackerDestinationReadyPresentation: Equatable {
  case standaloneEmpty
  case listWithRecovery

  init(snapshotIsEmpty: Bool, issue: TrackerFeatureIssue?) {
    self = snapshotIsEmpty && issue == nil ? .standaloneEmpty : .listWithRecovery
  }
}

enum TrackerDestinationRootPresentation: Equatable {
  case onboardingPlaceholder
  case storeContent

  init(phase: RootPhase, hasStore: Bool) {
    switch (phase, hasStore) {
    case (_, true):
      self = .storeContent
    case (_, false):
      self = .onboardingPlaceholder
    }
  }
}

@MainActor
struct TrackerDestinationView: View {
  let tab: AppTab
  let rootPhase: RootPhase
  let store: TrackerFeatureStore?
  let selectedRoute: Binding<AppRoute?>?
  let presentSheet: (SheetDestination) -> Void
  let openRoute: (AppRoute) -> Void

  @State private var librarySearchQuery = ""
  @State private var isLibrarySearchPresented = false

  var body: some View {
    destinationContent
  }

  private var destinationContent: some View {
    Group {
      if TrackerDestinationRootPresentation(
        phase: rootPhase,
        hasStore: store != nil
      ) == .storeContent,
        let store
      {
        storeContent(store)
      } else {
        onboardingState
      }
    }
    .navigationTitle(tab.title)
    .downTimedLargeNavigationTitle()
    .toolbar {
      ToolbarItemGroup(placement: .primaryAction) {
        if showsLibraryToolbarAction {
          Button {
            presentSheet(.capture)
          } label: {
            Label("Add Item", systemImage: "plus")
          }
          .accessibilityIdentifier("dt.action.add-item.toolbar")
        }
      }
    }
    .accessibilityIdentifier("dt.screen.\(tab.rawValue)")
  }

  private var showsLibraryToolbarAction: Bool {
    guard tab == .library, let store else { return false }
    guard case .ready = store.phase, let snapshot = store.snapshot else { return true }
    return !isEmpty(snapshot)
  }

  @ViewBuilder
  private func storeContent(_ store: TrackerFeatureStore) -> some View {
    switch store.phase {
    case .idle, .loading:
      ProgressView("Loading \(tab.title)")

    case .failed:
      failureState(store)

    case .ready:
      if let snapshot = store.snapshot {
        if TrackerDestinationReadyPresentation(
          snapshotIsEmpty: isEmpty(snapshot),
          issue: store.issue
        ) == .standaloneEmpty {
          emptyState
        } else if tab == .library, snapshot.library.isVisuallyEmpty {
          List {
            TrackerRecoverySection(store: store, scope: .global)
            Section {
              emptyState
            }
          }
          .downTimedInsetGroupedListStyle()
        } else if tab == .library {
          LibraryHomeView(
            library: snapshot.library,
            store: store,
            searchQuery: $librarySearchQuery,
            isSearchPresented: $isLibrarySearchPresented,
            selectedRoute: selectedRoute,
            openRoute: openRoute,
            now: store.presentationDate
          )
        } else if let selectedRoute {
          List(selection: selectedRoute) {
            readySections(snapshot, store: store, usesNavigationLinks: false)
          }
        } else {
          List {
            readySections(snapshot, store: store, usesNavigationLinks: true)
          }
        }
      } else {
        failureState(store)
      }
    }
  }

  @ViewBuilder
  private func readySections(
    _ snapshot: TrackerFeatureSnapshot,
    store: TrackerFeatureStore,
    usesNavigationLinks: Bool
  ) -> some View {
    TrackerRecoverySection(store: store, scope: .global)

    if isEmpty(snapshot) {
      Section {
        emptyState
      }
    }

    switch tab {
    case .library:
      librarySections(snapshot.library, usesNavigationLinks: usesNavigationLinks)
    case .enjoying:
      enjoyingSections(snapshot.enjoying, usesNavigationLinks: usesNavigationLinks)
    case .logbook:
      logbookSections(snapshot.logbook, usesNavigationLinks: usesNavigationLinks)
    }
  }

  @ViewBuilder
  private func librarySections(
    _ library: LibraryHomeSnapshot,
    usesNavigationLinks: Bool
  ) -> some View {
    if let upNext = library.upNext {
      Section {
        routeRow(.item(id: upNext.itemID), usesNavigationLinks: usesNavigationLinks) {
          TrackerMediaRow(item: upNext)
        }
      } header: {
        TrackerSectionHeader("Up Next")
      }
    }
    if !library.lists.isEmpty {
      Section {
        ForEach(library.lists) { list in
          routeRow(.list(id: list.id), usesNavigationLinks: usesNavigationLinks) {
            Label {
              LabeledContent(list.title, value: list.count, format: .number)
            } icon: {
              Image(systemName: list.systemImage)
            }
          }
        }
      } header: {
        TrackerSectionHeader("Lists")
      }
    }
    if !library.recentlyActive.isEmpty {
      Section {
        ForEach(library.recentlyActive) { item in
          routeRow(.item(id: item.itemID), usesNavigationLinks: usesNavigationLinks) {
            TrackerMediaRow(item: item)
          }
        }
      } header: {
        TrackerSectionHeader("Recently Active")
      }
    }
  }

  @ViewBuilder
  private func enjoyingSections(
    _ enjoying: EnjoyingSnapshot,
    usesNavigationLinks: Bool
  ) -> some View {
    if let continueItem = enjoying.continueItem {
      Section {
        routeRow(
          .trackingSession(id: continueItem.sessionID),
          usesNavigationLinks: usesNavigationLinks
        ) {
          TrackerSessionRow(session: continueItem)
        }
      } header: {
        TrackerSectionHeader("Continue")
      }
    }
    if !enjoying.inProgress.isEmpty {
      Section {
        ForEach(enjoying.inProgress) { session in
          routeRow(
            .trackingSession(id: session.sessionID),
            usesNavigationLinks: usesNavigationLinks
          ) {
            TrackerSessionRow(session: session)
          }
        }
      } header: {
        TrackerSectionHeader("In Progress")
      }
    }
    if !enjoying.paused.isEmpty {
      Section {
        ForEach(enjoying.paused) { session in
          routeRow(
            .trackingSession(id: session.sessionID),
            usesNavigationLinks: usesNavigationLinks
          ) {
            TrackerSessionRow(session: session)
          }
        }
      } header: {
        TrackerSectionHeader("Paused")
      }
    }
  }

  @ViewBuilder
  private func logbookSections(
    _ logbook: LogbookSnapshot,
    usesNavigationLinks: Bool
  ) -> some View {
    Section {
      LabeledContent("This Month", value: logbook.monthSummary)
      LabeledContent("This Year", value: logbook.yearSummary)
    } header: {
      TrackerSectionHeader("Summary")
    }
    ForEach(logbook.sections) { section in
      Section {
        ForEach(section.entries) { entry in
          routeRow(.logEvent(id: entry.id), usesNavigationLinks: usesNavigationLinks) {
            TrackerLogbookRow(entry: entry)
          }
        }
      } header: {
        TrackerSectionHeader(section.title)
      }
    }
  }

  @ViewBuilder
  private func routeRow<Row: View>(
    _ route: AppRoute,
    usesNavigationLinks: Bool,
    @ViewBuilder row: () -> Row
  ) -> some View {
    if usesNavigationLinks {
      NavigationLink(value: route, label: row)
    } else {
      row()
        .tag(route)
    }
  }

  private func isEmpty(_ snapshot: TrackerFeatureSnapshot) -> Bool {
    switch tab {
    case .library:
      snapshot.library.isVisuallyEmpty
    case .enjoying:
      snapshot.enjoying.continueItem == nil
        && snapshot.enjoying.inProgress.isEmpty
        && snapshot.enjoying.paused.isEmpty
    case .logbook:
      snapshot.logbook.sections.isEmpty
    }
  }

  private var onboardingState: some View {
    ContentUnavailableView(
      emptyTitle,
      systemImage: tab.systemImage,
      description: Text(emptyDescription)
    )
  }

  @ViewBuilder
  private var emptyState: some View {
    if tab == .library {
      ContentUnavailableView {
        Label(emptyTitle, systemImage: tab.systemImage)
          .lineLimit(nil)
          .fixedSize(horizontal: false, vertical: true)
          .multilineTextAlignment(.center)
      } description: {
        Text(readyEmptyDescription)
      } actions: {
        Button("Add Item", systemImage: "plus") {
          presentSheet(.capture)
        }
        .buttonStyle(.borderedProminent)
        .tint(DownTimedInterfacePalette.lime)
        .foregroundStyle(.black)
        .accessibilityIdentifier("dt.action.add-item")
      }
    } else {
      ContentUnavailableView(
        emptyTitle,
        systemImage: tab.systemImage,
        description: Text(readyEmptyDescription)
      )
    }
  }

  private func failureState(_ store: TrackerFeatureStore) -> some View {
    ContentUnavailableView {
      Label("\(tab.title) Unavailable", systemImage: "exclamationmark.triangle")
    } description: {
      Text((store.issue ?? .loadingFailed).message)
    } actions: {
      Button("Try Again") {
        Task { await store.load() }
      }
      .accessibilityIdentifier("dt.action.reload.\(tab.rawValue)")
    }
  }

  private var emptyTitle: String {
    switch tab {
    case .library: "Welcome to DownTimed"
    case .enjoying: "Nothing in Progress"
    case .logbook: "No Activity Yet"
    }
  }

  private var emptyDescription: String {
    switch tab {
    case .library: "Your local library will appear here after setup."
    case .enjoying: "Items you start will appear here."
    case .logbook: "Your locally saved activity will appear here."
    }
  }

  private var readyEmptyDescription: String {
    switch tab {
    case .library: "Items you add will appear here."
    case .enjoying: "Start an item from its details to see it here."
    case .logbook: "Use Log Now or Choose Date on an item to record an occurrence."
    }
  }
}

extension View {
  @ViewBuilder
  fileprivate func downTimedLargeNavigationTitle() -> some View {
    #if os(iOS)
      navigationBarTitleDisplayMode(.large)
    #else
      self
    #endif
  }
}

private struct TrackerSectionHeader: View {
  let title: String

  init(_ title: String) {
    self.title = title
  }

  var body: some View {
    Text(title)
      .font(.title3.weight(.semibold))
      .foregroundStyle(Color.primary)
  }
}
