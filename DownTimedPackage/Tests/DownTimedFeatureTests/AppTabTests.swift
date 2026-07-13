import Testing

@testable import DownTimedFeature

@Test func releaseOneContainsExactlyThreeTabs() {
  #expect(AppTab.allCases == [.library, .enjoying, .logbook])
}

@Test func releaseOneTabsExposeStableNativeShellMetadata() {
  #expect(AppTab.library.title == "Library")
  #expect(AppTab.enjoying.systemImage == "play.circle")
  #expect(AppTab.logbook.accessibilityIdentifier == "dt.tab.logbook")
}
