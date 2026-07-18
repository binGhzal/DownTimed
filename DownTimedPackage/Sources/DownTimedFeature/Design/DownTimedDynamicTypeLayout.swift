import SwiftUI

struct DownTimedAdaptiveStack<Content: View>: View {
  let horizontalAlignment: VerticalAlignment
  let horizontalSpacing: CGFloat
  let verticalSpacing: CGFloat
  let content: Content

  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  init(
    horizontalAlignment: VerticalAlignment,
    horizontalSpacing: CGFloat,
    verticalSpacing: CGFloat,
    @ViewBuilder content: () -> Content
  ) {
    self.horizontalAlignment = horizontalAlignment
    self.horizontalSpacing = horizontalSpacing
    self.verticalSpacing = verticalSpacing
    self.content = content()
  }

  var body: some View {
    layout {
      content
    }
  }

  private var layout: AnyLayout {
    if dynamicTypeSize.isAccessibilitySize {
      AnyLayout(VStackLayout(alignment: .leading, spacing: verticalSpacing))
    } else {
      AnyLayout(
        HStackLayout(
          alignment: horizontalAlignment,
          spacing: horizontalSpacing
        )
      )
    }
  }
}

enum DownTimedDynamicTypeLayout {
  static func lineLimit(_ standardLimit: Int, at dynamicTypeSize: DynamicTypeSize) -> Int? {
    dynamicTypeSize.isAccessibilitySize ? nil : standardLimit
  }
}
