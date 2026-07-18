import DownTimedDomain
import Observation

public enum LibrarySourceSelection: Equatable, Hashable, Sendable {
  case home
  case pile
  case list(id: ListID)

  fileprivate var route: AppRoute? {
    switch self {
    case .home: nil
    case .pile: .pile
    case .list(let id): .list(id: id)
    }
  }
}

@MainActor
@Observable
public final class SceneRouter {
  public var selectedTab: AppTab = .library
  public private(set) var libraryPath: [AppRoute] = []
  public private(set) var enjoyingPath: [AppRoute] = []
  public private(set) var logbookPath: [AppRoute] = []
  public var sheet: SheetDestination?

  public init() {}

  public var librarySource: LibrarySourceSelection {
    guard let first = libraryPath.first else { return .home }
    switch first {
    case .pile:
      return .pile
    case .list(let id):
      return .list(id: id)
    case .item, .trackingSession, .logEvent, .dataManagement, .settings:
      return .home
    }
  }

  public var libraryDetailPath: [AppRoute] {
    switch librarySource {
    case .home:
      libraryPath
    case .pile, .list:
      Array(libraryPath.dropFirst())
    }
  }

  var libraryHomeSelection: AppRoute? {
    guard librarySource == .home else { return nil }
    return libraryDetailPath.first
  }

  public func selectLibrarySource(_ source: LibrarySourceSelection) {
    selectedTab = .library
    libraryPath = source.route.map { [$0] } ?? []
  }

  public func setLibraryDetailPath(_ path: [AppRoute]) {
    setLibraryDetailPath(path, expectedSource: librarySource)
  }

  public func setLibraryDetailPath(
    _ path: [AppRoute],
    expectedSource: LibrarySourceSelection
  ) {
    guard librarySource == expectedSource else { return }
    if expectedSource == .home, let firstRoute = path.first {
      switch firstRoute {
      case .pile:
        selectLibrarySource(.pile)
        return
      case .list(let id):
        selectLibrarySource(.list(id: id))
        return
      case .item, .trackingSession, .logEvent, .dataManagement, .settings:
        break
      }
    }
    let base = expectedSource.route.map { [$0] } ?? []
    libraryPath =
      base
      + Self.normalizedLibraryDetailPath(
        path,
        for: expectedSource
      )
  }

  func setLibraryHomeSelection(_ route: AppRoute?) {
    guard librarySource == .home else { return }
    setLibraryDetailPath(route.map { [$0] } ?? [], expectedSource: .home)
  }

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
      libraryPath = Self.normalizedLibraryPath(path)
    case .enjoying:
      enjoyingPath = Self.firstRoute(in: path) { route in
        if case .trackingSession = route { true } else { false }
      }
    case .logbook:
      logbookPath = Self.firstRoute(in: path) { route in
        if case .logEvent = route { true } else { false }
      }
    }
  }

  public func open(_ route: AppRoute) {
    switch route {
    case .item:
      selectedTab = .library
      let base = librarySource.route.map { [$0] } ?? []
      libraryPath = base + [route]

    case .trackingSession:
      selectedTab = .enjoying
      enjoyingPath = [route]

    case .logEvent:
      selectedTab = .logbook
      logbookPath = [route]

    case .pile, .list, .dataManagement, .settings:
      selectedTab = .library
      setPath([route], for: .library)
    }
  }

  private static func normalizedLibraryPath(_ path: [AppRoute]) -> [AppRoute] {
    guard let rootIndex = path.firstIndex(where: isLibraryRoute) else {
      return []
    }

    let root = path[rootIndex]
    switch root {
    case .pile, .list:
      let remaining = path[path.index(after: rootIndex)...]
      let detail = firstRoute(in: remaining) { route in
        if case .item = route { true } else { false }
      }
      return [root] + detail

    case .item, .dataManagement, .settings:
      return [root]

    case .trackingSession, .logEvent:
      return []
    }
  }

  private static func normalizedLibraryDetailPath(
    _ path: [AppRoute],
    for source: LibrarySourceSelection
  ) -> [AppRoute] {
    firstRoute(in: path) { route in
      switch source {
      case .home:
        switch route {
        case .item, .dataManagement, .settings:
          true
        case .pile, .list, .trackingSession, .logEvent:
          false
        }

      case .pile, .list:
        if case .item = route { true } else { false }
      }
    }
  }

  private static func firstRoute<S: Sequence>(
    in routes: S,
    matching predicate: (AppRoute) -> Bool
  ) -> [AppRoute] where S.Element == AppRoute {
    routes.first(where: predicate).map { [$0] } ?? []
  }

  private static func isLibraryRoute(_ route: AppRoute) -> Bool {
    switch route {
    case .pile, .list, .item, .dataManagement, .settings:
      true
    case .trackingSession, .logEvent:
      false
    }
  }
}
