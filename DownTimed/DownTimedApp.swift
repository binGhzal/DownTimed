import DownTimedFeature
import SwiftUI

@main
@MainActor
struct DownTimedApp: App {
  @State private var bootstrap: AppBootstrap

  init() {
    _bootstrap = State(initialValue: AppComposition.makeBootstrap())
  }

  var body: some Scene {
    WindowGroup {
      ContentView(bootstrap: bootstrap)
    }
  }
}
