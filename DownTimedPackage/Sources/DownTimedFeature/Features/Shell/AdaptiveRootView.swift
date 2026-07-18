import DownTimedApplication
import DownTimedDomain
import SwiftUI

enum AdaptiveLibraryComposition: Equatable {
  case compact
  case split

  init(
    availableWidth: Double,
    hasRegularHorizontalSizeClass: Bool,
    usesAccessibilityTextSize: Bool
  ) {
    self =
      availableWidth >= 820
        && hasRegularHorizontalSizeClass
        && !usesAccessibilityTextSize
      ? .split
      : .compact
  }
}

enum AdaptiveRootTabLabelPresentation: Equatable {
  case automatic
  case iconOnly

  init(usesAccessibilityTextSize: Bool) {
    self = usesAccessibilityTextSize ? .iconOnly : .automatic
  }
}

@MainActor
struct AdaptiveRootView: View {
  let phase: RootPhase
  @Bindable var router: SceneRouter
  let trackerStore: TrackerFeatureStore?

  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    #if os(iOS)
      TabView(selection: $router.selectedTab) {
        Tab(value: AppTab.library) {
          navigationRoot(for: .library, path: pathBinding(for: .library))
        } label: {
          tabLabel(for: .library)
        }
        .customizationBehavior(.disabled, for: .sidebar, .tabBar)

        Tab(value: AppTab.enjoying) {
          navigationRoot(for: .enjoying, path: pathBinding(for: .enjoying))
        } label: {
          tabLabel(for: .enjoying)
        }
        .customizationBehavior(.disabled, for: .sidebar, .tabBar)

        Tab(value: AppTab.logbook) {
          navigationRoot(for: .logbook, path: pathBinding(for: .logbook))
        } label: {
          tabLabel(for: .logbook)
        }
        .customizationBehavior(.disabled, for: .sidebar, .tabBar)
      }
      .tabViewStyle(.sidebarAdaptable)
      .defaultAdaptableTabBarPlacement(.tabBar)
      .tint(DownTimedInterfacePalette.lime)
      .accessibilityIdentifier("dt.shell.adaptive")
    #else
      TabView(selection: $router.selectedTab) {
        legacyTab(.library, path: pathBinding(for: .library))
        legacyTab(.enjoying, path: pathBinding(for: .enjoying))
        legacyTab(.logbook, path: pathBinding(for: .logbook))
      }
      .accessibilityIdentifier("dt.shell.adaptive")
    #endif
  }

  private func navigationRoot(
    for tab: AppTab,
    path: Binding<[AppRoute]>
  ) -> some View {
    Group {
      if tab == .library {
        LibraryAdaptiveNavigationRoot(
          phase: phase,
          router: router,
          trackerStore: trackerStore
        )
      } else {
        compactNavigationRoot(for: tab, path: path)
      }
    }
  }

  private func compactNavigationRoot(
    for tab: AppTab,
    path: Binding<[AppRoute]>
  ) -> some View {
    NavigationStack(path: path) {
      TrackerDestinationView(
        tab: tab,
        rootPhase: phase,
        store: trackerStore,
        libraryHomePresentation: nil,
        selectedRoute: nil,
        presentSheet: { router.sheet = $0 },
        openRoute: router.open
      )
      .navigationDestination(for: AppRoute.self) { route in
        TrackerResolvedRouteView(
          route: route,
          store: trackerStore,
          openRoute: router.open,
          presentSheet: { router.sheet = $0 }
        )
      }
    }
    // Lime belongs to the selected primary-navigation chrome. Neutral content
    // controls retain system contrast unless they opt into a filled lime style.
    .tint(.primary)
    .accessibilityIdentifier(tab.accessibilityIdentifier)
  }

  @ViewBuilder
  private func tabLabel(for tab: AppTab) -> some View {
    let label = Label(tab.title, systemImage: tab.systemImage)
      .accessibilityIdentifier(tab.accessibilityIdentifier)

    switch AdaptiveRootTabLabelPresentation(
      usesAccessibilityTextSize: dynamicTypeSize.isAccessibilitySize
    ) {
    case .automatic:
      label
    case .iconOnly:
      label.labelStyle(.iconOnly)
    }
  }

  private func pathBinding(for tab: AppTab) -> Binding<[AppRoute]> {
    Binding(
      get: { router.path(for: tab) },
      set: { router.setPath($0, for: tab) }
    )
  }

  #if !os(iOS)
    private func legacyTab(_ tab: AppTab, path: Binding<[AppRoute]>) -> some View {
      navigationRoot(for: tab, path: path)
        .tabItem {
          tabLabel(for: tab)
        }
        .tag(tab)
    }
  #endif
}

@MainActor
private struct LibraryAdaptiveNavigationRoot: View {
  let phase: RootPhase
  @Bindable var router: SceneRouter
  let trackerStore: TrackerFeatureStore?
  @State private var libraryHomePresentation = LibraryHomePresentationModel()
  @State private var pilePresentationCache = PilePresentationCache()

  @Environment(\.appEnvironment) private var appEnvironment
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  @Environment(\.horizontalSizeClass) private var horizontalSizeClass

  var body: some View {
    GeometryReader { proxy in
      let composition = AdaptiveLibraryComposition(
        availableWidth: proxy.size.width,
        hasRegularHorizontalSizeClass: horizontalSizeClass == .regular,
        usesAccessibilityTextSize: dynamicTypeSize.isAccessibilitySize
      )

      if composition == .split {
        splitRoot
      } else {
        compactRoot
      }
    }
  }

  private var compactRoot: some View {
    NavigationStack(path: libraryPathBinding) {
      libraryHome(selectedRoute: nil)
        .navigationDestination(for: AppRoute.self, destination: resolvedRoute)
    }
    .tint(.primary)
    .accessibilityIdentifier(AppTab.library.accessibilityIdentifier)
  }

  private var splitRoot: some View {
    NavigationSplitView {
      LibrarySourceSidebar(
        store: trackerStore,
        selection: librarySourceBinding
      )
      .navigationSplitViewColumnWidth(min: 240, ideal: 280, max: 320)
    } detail: {
      NavigationStack(path: libraryDetailPathBinding) {
        splitDetailRoot
          .navigationDestination(for: AppRoute.self, destination: resolvedRoute)
      }
    }
    .navigationSplitViewStyle(.balanced)
    .tint(.primary)
    .accessibilityIdentifier("dt.library.split-root")
  }

  @ViewBuilder
  private var splitDetailRoot: some View {
    switch router.librarySource {
    case .home:
      libraryHome(selectedRoute: splitHomeSelectionBinding)
    case .pile:
      resolvedRoute(.pile)
    case .list(let id):
      resolvedRoute(.list(id: id))
    }
  }

  private func libraryHome(
    selectedRoute: Binding<AppRoute?>?
  ) -> some View {
    TrackerDestinationView(
      tab: .library,
      rootPhase: phase,
      store: trackerStore,
      libraryHomePresentation: libraryHomePresentation,
      selectedRoute: selectedRoute,
      presentSheet: { router.sheet = $0 },
      openRoute: router.open
    )
  }

  private func resolvedRoute(_ route: AppRoute) -> some View {
    TrackerResolvedRouteView(
      route: route,
      store: trackerStore,
      openRoute: router.open,
      presentSheet: { router.sheet = $0 },
      pilePresentation: pilePresentation(for: route)
    )
  }

  private func pilePresentation(
    for route: AppRoute
  ) -> PilePresentationModel? {
    guard case .pile = route, let service = appEnvironment?.pileQuery else {
      return nil
    }
    return pilePresentationCache.model(for: service)
  }

  private var librarySourceBinding: Binding<LibrarySourceSelection?> {
    Binding(
      get: { router.librarySource },
      set: { router.selectLibrarySource($0 ?? .home) }
    )
  }

  private var libraryDetailPathBinding: Binding<[AppRoute]> {
    let expectedSource = router.librarySource
    return Binding(
      get: {
        router.librarySource == expectedSource
          ? router.libraryDetailPath
          : []
      },
      set: {
        router.setLibraryDetailPath($0, expectedSource: expectedSource)
      }
    )
  }

  private var libraryPathBinding: Binding<[AppRoute]> {
    Binding(
      get: { router.libraryPath },
      set: { router.setPath($0, for: .library) }
    )
  }

  private var splitHomeSelectionBinding: Binding<AppRoute?> {
    Binding(
      get: { router.libraryHomeSelection },
      set: { router.setLibraryHomeSelection($0) }
    )
  }
}

@MainActor
struct LibrarySourceSidebar: View {
  let store: TrackerFeatureStore?
  @Binding var selection: LibrarySourceSelection?
  @State private var searchText = ""

  var body: some View {
    let homeIsSelected = selection == .home
    let pileIsSelected = selection == .pile
    let pileCount = store?.snapshot?.library.pile.totalCount

    List(selection: $selection) {
      Section {
        Label(AdaptiveRootCopy.homeSourceTitle, systemImage: "rectangle.stack.fill")
          .foregroundStyle(homeIsSelected ? Color.black : Color.primary)
          .tag(LibrarySourceSelection.home)
          .accessibilityIdentifier("dt.library.source.home")

        HStack {
          Label(AdaptiveRootCopy.pileSourceTitle, systemImage: "square.stack.3d.up.fill")
        }
        .foregroundStyle(pileIsSelected ? Color.black : Color.primary)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(AdaptiveRootCopy.pileSourceTitle)
        .accessibilityValue(
          pileCount.map(AdaptiveRootCopy.pileCountDescription) ?? ""
        )
        .tag(LibrarySourceSelection.pile)
        .accessibilityIdentifier("dt.library.source.pile")
      }

      if let library = store?.snapshot?.library {
        ForEach(filteredGroups(library.listGroups)) { group in
          Section(group.title) {
            ForEach(group.lists) { list in
              LibrarySourceListRow(
                list: list,
                isSelected: selection == .list(id: list.id)
              )
              .tag(LibrarySourceSelection.list(id: list.id))
            }
          }
        }

        if library.listGroups.isEmpty {
          let lists = filteredLists(library.lists)
          if !lists.isEmpty {
            Section(AdaptiveRootCopy.listsSourceTitle) {
              ForEach(lists) { list in
                LibrarySourceListRow(
                  list: list,
                  isSelected: selection == .list(id: list.id)
                )
                .tag(LibrarySourceSelection.list(id: list.id))
              }
            }
          }
        }
      }
    }
    .tint(DownTimedInterfacePalette.sourceSelectionTint)
    .navigationTitle(AdaptiveRootCopy.libraryNavigationTitle)
    .searchable(text: $searchText, prompt: Text(AdaptiveRootCopy.searchSourcesPrompt))
    .overlay {
      if store == nil || store?.phase == .idle || store?.phase == .loading {
        ProgressView(AdaptiveRootCopy.loadingLibraryTitle)
      }
    }
    .accessibilityIdentifier("dt.library.source-sidebar")
  }

  private func filteredGroups(
    _ groups: [LibraryListGroupSummary]
  ) -> [LibraryListGroupSummary] {
    let query = normalizedSearch
    guard !query.isEmpty else { return groups }
    return groups.compactMap { group in
      let lists = group.lists.filter {
        $0.title.localizedCaseInsensitiveContains(query)
      }
      guard !lists.isEmpty else { return nil }
      return LibraryListGroupSummary(
        id: group.id,
        title: group.title,
        totalListCount: lists.count,
        lists: lists
      )
    }
  }

  private func filteredLists(_ lists: [ListSummary]) -> [ListSummary] {
    let query = normalizedSearch
    guard !query.isEmpty else { return lists }
    return lists.filter { $0.title.localizedCaseInsensitiveContains(query) }
  }

  private var normalizedSearch: String {
    searchText.trimmingCharacters(in: .whitespacesAndNewlines)
  }
}

private struct LibrarySourceListRow: View {
  let list: ListSummary
  let isSelected: Bool

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 10) {
      Image(systemName: list.systemImage)
        .frame(width: 20)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 2) {
        Text(list.title)
        Text(list.kind.librarySourceSubtitle(count: list.count))
          .font(.caption)
          .foregroundStyle(
            isSelected ? Color.black : Color.primary
          )
      }
    }
    .foregroundStyle(isSelected ? Color.black : Color.primary)
    .accessibilityElement(children: .combine)
    .accessibilityIdentifier("dt.library.source.list.\(list.id.accessibilitySuffix)")
  }
}

private enum AdaptiveRootCopy {
  static let homeSourceTitle = DownTimedLocalization.localized(.librarySourceHome)

  static let pileSourceTitle = DownTimedLocalization.localized(.librarySourcePile)

  static func pileCountDescription(_ count: Int) -> String {
    DownTimedLocalization.localized(.pileHeaderCount(count))
  }

  static let listsSourceTitle = DownTimedLocalization.localized(.librarySourceLists)

  static let libraryNavigationTitle = DownTimedLocalization.localized(.tabLibrary)

  static let searchSourcesPrompt = DownTimedLocalization.localized(.librarySourceSearchPrompt)

  static let loadingLibraryTitle = DownTimedLocalization.localized(.librarySourceLoading)

  static func todoListSubtitle(count: Int) -> String {
    DownTimedLocalization.localized(.librarySourceListTodoSubtitle(count))
  }

  static func collectionListSubtitle(count: Int) -> String {
    DownTimedLocalization.localized(.librarySourceListCollectionSubtitle(count))
  }

  static func smartListSubtitle(count: Int) -> String {
    DownTimedLocalization.localized(.librarySourceListSmartSubtitle(count))
  }

  static let pileRouteTitle = DownTimedLocalization.localized(.shellRoutePileTitle)

  static let listRouteTitle = DownTimedLocalization.localized(.shellRouteListTitle)

  static let itemRouteTitle = DownTimedLocalization.localized(.shellRouteItemTitle)

  static let trackingSessionRouteTitle = DownTimedLocalization.localized(
    .shellRouteTrackingSessionTitle)

  static let logEntryRouteTitle = DownTimedLocalization.localized(.shellRouteLogEntryTitle)

  static let dataManagementRouteTitle = DownTimedLocalization.localized(
    .shellRouteDataManagementTitle)

  static let settingsRouteTitle = DownTimedLocalization.localized(.shellRouteSettingsTitle)

  static let pileRouteDescription = DownTimedLocalization.localized(.shellRoutePileDescription)

  static let listRouteDescription = DownTimedLocalization.localized(.shellRouteListDescription)

  static let itemRouteDescription = DownTimedLocalization.localized(.shellRouteItemDescription)

  static let trackingSessionRouteDescription = DownTimedLocalization.localized(
    .shellRouteTrackingSessionDescription)

  static let logEntryRouteDescription = DownTimedLocalization.localized(
    .shellRouteLogEntryDescription)

  static let dataManagementRouteDescription = DownTimedLocalization.localized(
    .shellRouteDataManagementDescription)

  static let settingsRouteDescription = DownTimedLocalization.localized(
    .shellRouteSettingsDescription)

  static let loadFailureMessage = DownTimedLocalization.localized(.shellLoadFailureMessage)
}

extension DowntimeListKind {
  fileprivate func librarySourceSubtitle(count: Int) -> String {
    switch self {
    case .todo: AdaptiveRootCopy.todoListSubtitle(count: count)
    case .collection: AdaptiveRootCopy.collectionListSubtitle(count: count)
    case .smart: AdaptiveRootCopy.smartListSubtitle(count: count)
    }
  }
}

struct ShellRouteView: View {
  let route: AppRoute

  var body: some View {
    ContentUnavailableView(
      title,
      systemImage: systemImage,
      description: Text(description)
    )
    .navigationTitle(title)
  }

  private var title: String {
    switch route {
    case .pile: AdaptiveRootCopy.pileRouteTitle
    case .list: AdaptiveRootCopy.listRouteTitle
    case .item: AdaptiveRootCopy.itemRouteTitle
    case .trackingSession: AdaptiveRootCopy.trackingSessionRouteTitle
    case .logEvent: AdaptiveRootCopy.logEntryRouteTitle
    case .dataManagement: AdaptiveRootCopy.dataManagementRouteTitle
    case .settings: AdaptiveRootCopy.settingsRouteTitle
    }
  }

  private var systemImage: String {
    switch route {
    case .pile: "tray"
    case .list: "list.bullet"
    case .item: "rectangle.portrait"
    case .trackingSession: "play.circle"
    case .logEvent: "clock.arrow.trianglehead.counterclockwise.rotate.90"
    case .dataManagement: "externaldrive"
    case .settings: "gearshape"
    }
  }

  private var description: String {
    switch route {
    case .pile: AdaptiveRootCopy.pileRouteDescription
    case .list: AdaptiveRootCopy.listRouteDescription
    case .item: AdaptiveRootCopy.itemRouteDescription
    case .trackingSession: AdaptiveRootCopy.trackingSessionRouteDescription
    case .logEvent: AdaptiveRootCopy.logEntryRouteDescription
    case .dataManagement: AdaptiveRootCopy.dataManagementRouteDescription
    case .settings: AdaptiveRootCopy.settingsRouteDescription
    }
  }
}

enum ShellLoadFailure {
  static func message(for error: any Error) -> String? {
    guard !(error is CancellationError) else { return nil }
    return AdaptiveRootCopy.loadFailureMessage
  }
}
