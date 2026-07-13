import DownTimedDomain
import Observation
import SwiftUI

public enum SidebarDestination: Hashable, Sendable {
  case library
  case enjoying
  case logbook
  case pile
  case list(id: ListID)

  public static let primaryDestinations: [Self] = [
    .library,
    .enjoying,
    .logbook,
  ]

  public var parentTab: AppTab {
    switch self {
    case .library, .pile, .list:
      .library
    case .enjoying:
      .enjoying
    case .logbook:
      .logbook
    }
  }

  var accessibilityIdentifier: String {
    switch self {
    case .library:
      "dt.sidebar.library"
    case .enjoying:
      "dt.sidebar.enjoying"
    case .logbook:
      "dt.sidebar.logbook"
    case .pile:
      "dt.sidebar.pile"
    case .list(let id):
      "dt.sidebar.list.\(id.rawValue.uuidString.lowercased())"
    }
  }
}

@MainActor
@Observable
public final class SceneRouter {
  public var selectedTab: AppTab = .library
  public var libraryPath: [AppRoute] = []
  public var enjoyingPath: [AppRoute] = []
  public var logbookPath: [AppRoute] = []
  public var sheet: SheetDestination?
  public var selectedSidebarDestination: SidebarDestination? = .library
  public var selectedItemID: LibraryItemID?
  public var columnVisibility: NavigationSplitViewVisibility = .all

  public init() {}

  public func path(for tab: AppTab) -> [AppRoute] {
    switch tab {
    case .library:
      libraryPath
    case .enjoying:
      enjoyingPath
    case .logbook:
      logbookPath
    }
  }

  public func setPath(_ path: [AppRoute], for tab: AppTab) {
    switch tab {
    case .library:
      libraryPath = path
    case .enjoying:
      enjoyingPath = path
    case .logbook:
      logbookPath = path
    }
  }

  public func selectSidebarDestination(_ destination: SidebarDestination?) {
    selectedSidebarDestination = destination

    guard let destination else {
      selectedItemID = nil
      return
    }

    selectedTab = destination.parentTab

    switch destination {
    case .library:
      libraryPath = []
      selectedItemID = nil

    case .pile:
      libraryPath = [.pile]
      selectedItemID = nil

    case .list(let id):
      libraryPath = [.list(id: id)]
      selectedItemID = nil

    case .enjoying:
      selectedItemID = enjoyingPath.lastItemID

    case .logbook:
      selectedItemID = nil
    }
  }

  public func synchronizeSelection(for composition: RootComposition) {
    switch composition {
    case .compact:
      synchronizeCompactSelection()

    case .regular:
      synchronizeRegularSelection()
    }
  }

  private func synchronizeCompactSelection() {
    guard let selectedSidebarDestination else { return }
    selectedTab = selectedSidebarDestination.parentTab

    switch selectedSidebarDestination {
    case .library, .pile, .list:
      synchronizeLibraryPath(
        destination: selectedSidebarDestination,
        selectedItemID: selectedItemID
      )

    case .enjoying:
      synchronizeItemSelection(in: &enjoyingPath, selectedItemID: selectedItemID)

    case .logbook:
      break
    }
  }

  private func synchronizeLibraryPath(
    destination: SidebarDestination,
    selectedItemID: LibraryItemID?
  ) {
    let currentDestination = libraryPath.lastLibraryDestination ?? .library
    if currentDestination != destination {
      libraryPath = destination.libraryBasePath
      if let selectedItemID {
        libraryPath.append(.item(id: selectedItemID))
      }
      return
    }

    synchronizeItemSelection(in: &libraryPath, selectedItemID: selectedItemID)
  }

  private func synchronizeItemSelection(
    in path: inout [AppRoute],
    selectedItemID: LibraryItemID?
  ) {
    guard path.lastItemID != selectedItemID else { return }
    path.removeAll { route in
      if case .item = route { return true }
      return false
    }
    if let selectedItemID {
      path.append(.item(id: selectedItemID))
    }
  }

  private func synchronizeRegularSelection() {
    switch selectedTab {
    case .library:
      selectedSidebarDestination = libraryPath.lastLibraryDestination ?? .library
      selectedItemID = libraryPath.lastItemID

    case .enjoying:
      selectedSidebarDestination = .enjoying
      selectedItemID = enjoyingPath.lastItemID

    case .logbook:
      selectedSidebarDestination = .logbook
      selectedItemID = nil
    }
  }
}

extension Array where Element == AppRoute {
  fileprivate var lastItemID: LibraryItemID? {
    reversed().lazy.compactMap { route in
      if case .item(let id) = route { return id }
      return nil
    }.first
  }

  fileprivate var lastLibraryDestination: SidebarDestination? {
    reversed().lazy.compactMap { route in
      switch route {
      case .pile:
        return .pile
      case .list(let id):
        return .list(id: id)
      case .item, .trackingSession, .logEvent, .dataManagement, .settings:
        return nil
      }
    }.first
  }
}

extension SidebarDestination {
  fileprivate var libraryBasePath: [AppRoute] {
    switch self {
    case .library:
      []
    case .pile:
      [.pile]
    case .list(let id):
      [.list(id: id)]
    case .enjoying, .logbook:
      []
    }
  }
}
