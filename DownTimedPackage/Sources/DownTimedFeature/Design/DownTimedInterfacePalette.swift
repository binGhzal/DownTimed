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

  /// A neutral, adaptive emphasis for persistent source selection.
  ///
  /// The app-wide lime tint identifies primary navigation. Source-list
  /// selection is deliberately quieter so the selected library source does
  /// not compete with the active tab or content actions.
  static var sourceSelectionTint: Color {
    Color.primary.opacity(0.12)
  }

  /// Secondary copy that still clears normal-text contrast on system surfaces.
  static var supportingText: Color {
    Color.primary.opacity(0.72)
  }
}
