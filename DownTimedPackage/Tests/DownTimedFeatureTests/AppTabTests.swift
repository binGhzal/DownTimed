import Testing

@testable import DownTimedFeature

@Test func releaseOneContainsExactlyThreeTabs() {
  #expect(AppTab.allCases == [.library, .enjoying, .logbook])
}

@Test func releaseOneTabsExposeStableNativeShellMetadata() {
  #expect(AppTab.library.title == "Library")
  #expect(AppTab.library.systemImage == "rectangle.stack")
  #expect(AppTab.enjoying.systemImage == "play.circle")
  #expect(
    AppTab.logbook.systemImage
      == "clock.arrow.trianglehead.counterclockwise.rotate.90"
  )
  #expect(AppTab.logbook.accessibilityIdentifier == "dt.tab.logbook")
}
