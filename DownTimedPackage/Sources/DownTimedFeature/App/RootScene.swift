import SwiftUI

public enum RootComposition: Equatable, Sendable {
  case compact
  case regular
}

@MainActor
public struct RootScene: View {
  @Environment(\.horizontalSizeClass) private var horizontalSizeClass
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  private let phase: RootPhase
  @Bindable private var router: SceneRouter

  public init(phase: RootPhase, router: SceneRouter) {
    self.phase = phase
    _router = Bindable(wrappedValue: router)
  }

  public var body: some View {
    GeometryReader { proxy in
      rootContent(usableWidth: proxy.size.width)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    .accessibilityIdentifier("dt.root")
    .sheet(item: $router.sheet) { destination in
      ShellSheetView(destination: destination)
    }
  }

  @ViewBuilder
  private func rootContent(usableWidth: CGFloat) -> some View {
    switch phase {
    case .launching:
      ProgressView("Opening DownTimed")

    case .onboarding, .readyLocal:
      let composition = Self.composition(
        horizontalSizeClass: horizontalSizeClass,
        usableWidth: usableWidth,
        dynamicTypeSize: dynamicTypeSize
      )
      Group {
        switch composition {
        case .compact:
          CompactRootView(phase: phase, router: router)
        case .regular:
          RegularRootView(phase: phase, router: router)
        }
      }
      .onChange(of: composition, initial: true) { _, composition in
        router.synchronizeSelection(for: composition)
      }

    case .failed(let message):
      ContentUnavailableView(
        "DownTimed Couldn’t Open",
        systemImage: "exclamationmark.triangle",
        description: Text(message)
      )
    }
  }

  nonisolated public static func composition(
    horizontalSizeClass: UserInterfaceSizeClass?,
    usableWidth: CGFloat,
    dynamicTypeSize: DynamicTypeSize
  ) -> RootComposition {
    if horizontalSizeClass == .compact
      || usableWidth < 760
      || dynamicTypeSize.isAccessibilitySize
    {
      return .compact
    }
    return .regular
  }
}

private struct ShellSheetView: View {
  let destination: SheetDestination
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    NavigationStack {
      Form {
        Text(destination.title)
      }
      .navigationTitle(destination.title)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Done") {
            dismiss()
          }
        }
      }
    }
  }
}
