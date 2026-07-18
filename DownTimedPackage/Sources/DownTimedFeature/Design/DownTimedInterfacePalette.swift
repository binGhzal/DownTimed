import SwiftUI

#if os(iOS)
  import UIKit
#elseif os(macOS)
  import AppKit
#endif

enum DownTimedInterfacePalette {
  /// The sole non-neutral interface accent approved for DownTimed.
  static let lime = Color(
    red: 198.0 / 255.0,
    green: 1.0,
    blue: 36.0 / 255.0
  )

  static var separator: Color {
    #if os(iOS)
      Color(uiColor: .separator)
    #elseif os(macOS)
      Color(nsColor: .separatorColor)
    #else
      .secondary
    #endif
  }

  static var groupedBackground: Color {
    #if os(iOS)
      Color(uiColor: .systemGroupedBackground)
    #elseif os(macOS)
      Color(nsColor: .windowBackgroundColor)
    #else
      .background
    #endif
  }

  static var secondaryGroupedBackground: Color {
    #if os(iOS)
      Color(uiColor: .secondarySystemGroupedBackground)
    #elseif os(macOS)
      Color(nsColor: .controlBackgroundColor)
    #else
      .background
    #endif
  }

  static var subtleFill: Color {
    Color.secondary.opacity(0.08)
  }

  /// The approved high-luminance emphasis for persistent source selection.
  ///
  /// Native source-list selection derives its foreground from the tint's base
  /// color. Keeping this tint opaque preserves black selected content instead
  /// of resolving white content against a lightly composited neutral surface.
  static var sourceSelectionTint: Color {
    lime
  }

  /// Secondary copy that still clears normal-text contrast on system surfaces.
  static var supportingText: Color {
    Color.primary.opacity(0.72)
  }
}
