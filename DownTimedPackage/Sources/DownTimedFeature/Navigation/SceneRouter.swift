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
      var routes: [AppRoute] = []
      switch selectedSidebarDestination {
      case .pile:
        routes.append(.pile)
      case .list(let id):
        routes.append(.list(id: id))
      case .library, .enjoying, .logbook:
        break
      }
      if let selectedItemID {
        routes.append(.item(id: selectedItemID))
      }
      libraryPath = routes

    case .enjoying:
      enjoyingPath.removeAll { route in
        if case .item = route { return true }
        return false
      }
      if let selectedItemID {
        enjoyingPath.append(.item(id: selectedItemID))
      }

    case .logbook:
      break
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
