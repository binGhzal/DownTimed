import DownTimedApplication
import DownTimedDomain
import SwiftUI

@MainActor
struct RegularRootView: View {
  @Environment(\.appEnvironment) private var environment
  let phase: RootPhase
  @Bindable var router: SceneRouter
  @State private var librarySnapshot: LibraryHomeSnapshot?
  @State private var loadError: String?

  var body: some View {
    NavigationSplitView(columnVisibility: $router.columnVisibility) {
      sidebar
    } content: {
      collection
    } detail: {
      detail
    }
    .task {
      await loadLibrary()
    }
  }

  private var sidebar: some View {
    List(selection: sidebarSelection) {
      OutlineGroup(sidebarNodes, children: \.children) { node in
        if let destination = node.destination {
          Label(node.title, systemImage: node.systemImage)
            .tag(destination)
            .accessibilityIdentifier(destination.accessibilityIdentifier)
        } else {
          Label(node.title, systemImage: node.systemImage)
        }
      }
    }
    .navigationTitle("DownTimed")
    .accessibilityIdentifier("dt.ipad.sidebar")
  }

  private var sidebarSelection: Binding<SidebarDestination?> {
    Binding(
      get: { router.selectedSidebarDestination },
      set: { router.selectSidebarDestination($0) }
    )
  }

  @ViewBuilder
  private var collection: some View {
    switch router.selectedSidebarDestination ?? .library {
    case .library:
      libraryCollection(title: "Library")
    case .enjoying:
      ShellDestinationRoot(tab: .enjoying, phase: phase)
    case .logbook:
      ShellDestinationRoot(tab: .logbook, phase: phase)
    case .pile:
      ShellRouteView(route: .pile)
    case .list(let id):
      ShellRouteView(route: .list(id: id))
    }
  }

  private var detail: some View {
    Group {
      if let selectedItemID = router.selectedItemID {
        ShellRouteView(route: .item(id: selectedItemID))
      } else {
        ContentUnavailableView(
          "Select an Item",
          systemImage: "rectangle.portrait",
          description: Text("Choose an item to see its details.")
        )
      }
    }
    .accessibilityIdentifier("dt.ipad.detail")
  }

  private func libraryCollection(title: String) -> some View {
    List(selection: $router.selectedItemID) {
      if environment == nil {
        ContentUnavailableView(
          "Welcome to DownTimed",
          systemImage: AppTab.library.systemImage,
          description: Text("Your local library will appear here after setup.")
        )
      } else if let librarySnapshot {
        ForEach(librarySnapshot.recentlyActive) { item in
          Text(item.title)
            .tag(item.id)
        }
      } else if let loadError {
        ContentUnavailableView(
          "Library Unavailable",
          systemImage: "exclamationmark.triangle",
          description: Text(loadError)
        )
      } else {
        ProgressView()
      }
    }
    .navigationTitle(title)
    .accessibilityIdentifier("dt.ipad.collection")
  }

  private func loadLibrary() async {
    guard librarySnapshot == nil, let environment else { return }
    do {
      librarySnapshot = try await environment.trackerQueries.libraryHome()
      loadError = nil
    } catch {
      loadError = ShellLoadFailure.message(for: error)
    }
  }

  private var sidebarNodes: [SidebarNode] {
    let lists =
      librarySnapshot?.lists.map { list in
        SidebarNode(
          id: "list-\(list.id.rawValue.uuidString.lowercased())",
          title: list.title,
          systemImage: list.systemImage,
          destination: .list(id: list.id)
        )
      } ?? []

    return [
      SidebarNode(
        id: AppTab.library.rawValue,
        title: AppTab.library.title,
        systemImage: AppTab.library.systemImage,
        destination: .library,
        children: [
          SidebarNode(
            id: "pile",
            title: "Pile",
            systemImage: "tray",
            destination: .pile
          ),
          SidebarNode(
            id: "lists",
            title: "Lists",
            systemImage: "list.bullet",
            children: lists
          ),
        ]
      ),
      SidebarNode(
        id: AppTab.enjoying.rawValue,
        title: AppTab.enjoying.title,
        systemImage: AppTab.enjoying.systemImage,
        destination: .enjoying
      ),
      SidebarNode(
        id: AppTab.logbook.rawValue,
        title: AppTab.logbook.title,
        systemImage: AppTab.logbook.systemImage,
        destination: .logbook
      ),
    ]
  }
}

enum ShellLoadFailure {
  static func message(for error: any Error) -> String? {
    guard !(error is CancellationError) else { return nil }
    return "Your local library couldn’t be loaded. Try again."
  }
}

private struct SidebarNode: Identifiable {
  let id: String
  let title: String
  let systemImage: String
  let destination: SidebarDestination?
  let children: [Self]?

  init(
    id: String,
    title: String,
    systemImage: String,
    destination: SidebarDestination? = nil,
    children: [Self]? = nil
  ) {
    self.id = id
    self.title = title
    self.systemImage = systemImage
    self.destination = destination
    self.children = children
  }
}
