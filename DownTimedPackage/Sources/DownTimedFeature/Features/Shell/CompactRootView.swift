import DownTimedDomain
import SwiftUI

@MainActor
struct CompactRootView: View {
  let phase: RootPhase
  @Bindable var router: SceneRouter

  var body: some View {
    TabView(selection: $router.selectedTab) {
      tab(.library, path: $router.libraryPath)
      tab(.enjoying, path: $router.enjoyingPath)
      tab(.logbook, path: $router.logbookPath)
    }
  }

  private func tab(_ tab: AppTab, path: Binding<[AppRoute]>) -> some View {
    NavigationStack(path: path) {
      ShellDestinationRoot(tab: tab, phase: phase)
        .navigationDestination(for: AppRoute.self) { route in
          ShellRouteView(route: route)
        }
    }
    .tabItem {
      Label(tab.title, systemImage: tab.systemImage)
    }
    .tag(tab)
    .accessibilityIdentifier(tab.accessibilityIdentifier)
  }
}

struct ShellDestinationRoot: View {
  let tab: AppTab
  let phase: RootPhase

  var body: some View {
    Group {
      if phase == .onboarding {
        ContentUnavailableView(
          emptyTitle,
          systemImage: tab.systemImage,
          description: Text(emptyDescription)
        )
      } else {
        List {
          Section {
            Label(summary, systemImage: tab.systemImage)
          }
        }
      }
    }
    .navigationTitle(tab.title)
    .accessibilityIdentifier("dt.screen.\(tab.rawValue)")
  }

  private var summary: String {
    switch tab {
    case .library: "Your saved media and lists"
    case .enjoying: "What you’re enjoying now"
    case .logbook: "Your recent activity"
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
    case .pile: "Pile"
    case .list: "List"
    case .item: "Item"
    case .trackingSession: "Tracking Session"
    case .logEvent: "Log Entry"
    case .dataManagement: "Data Management"
    case .settings: "Settings"
    }
  }

  private var systemImage: String {
    switch route {
    case .pile: "tray"
    case .list: "list.bullet"
    case .item: "rectangle.portrait"
    case .trackingSession: "play.circle"
    case .logEvent: "clock.arrow.circlepath"
    case .dataManagement: "externaldrive"
    case .settings: "gearshape"
    }
  }

  private var description: String {
    switch route {
    case .pile: "Captured items waiting to be organized."
    case .list: "Items saved in this list."
    case .item: "Details for this library item."
    case .trackingSession: "Progress for this tracking session."
    case .logEvent: "Details for this activity."
    case .dataManagement: "Manage local DownTimed data."
    case .settings: "Adjust DownTimed settings."
    }
  }
}
