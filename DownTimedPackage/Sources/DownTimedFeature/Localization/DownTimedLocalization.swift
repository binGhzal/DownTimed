import Foundation

enum DownTimedLocalization {
  #if DEBUG
    private static let usesLongPseudolocalization = ProcessInfo.processInfo.arguments.contains(
      "-DownTimedUseLongPseudolocalization"
    )
  #endif

  static func localized(
    _ resource: LocalizedStringResource,
    locale: Locale = .current
  ) -> String {
    var resource = resource
    resource.locale = locale
    return finalize(String(localized: resource))
  }

  private static func finalize(_ localized: String) -> String {
    #if DEBUG
      if usesLongPseudolocalization {
        return longPseudolocalized(localized)
      }
    #endif

    return localized
  }

  static func longPseudolocalized(_ localized: String) -> String {
    guard !localized.isEmpty else { return localized }

    // Xcode 27's NSDoubleLocalizedStrings duplicates stringsdict selectors
    // before interpolation. Expanding the finished value preserves arguments.
    return "\(localized) \(localized)"
  }
}
