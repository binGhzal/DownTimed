import SwiftUI

@MainActor
public struct ContentView: View {
  private let bootstrap: AppBootstrap
  @State private var router = SceneRouter()

  public init(bootstrap: AppBootstrap) {
    self.bootstrap = bootstrap
  }

  public var body: some View {
    RootScene(phase: bootstrap.phase, router: router)
      .environment(\.appEnvironment, bootstrap.environment)
  }
}
