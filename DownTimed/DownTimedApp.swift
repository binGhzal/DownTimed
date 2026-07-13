import DownTimedFeature
import SwiftUI

@main
@MainActor
struct DownTimedApp: App {
  @State private var bootstrap = AppBootstrap()

  var body: some Scene {
    WindowGroup {
      ContentView(bootstrap: bootstrap)
    }
  }
}
