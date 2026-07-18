import DownTimedDomain
import Foundation
import Testing

@testable import DownTimedFeature

@Test func itemRouteRoundTripsWithStableIdentifier() throws {
  let id = LibraryItemID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000101")!)
  let route = AppRoute.item(id: id)

  let encoded = try JSONEncoder().encode(route)
  let decoded = try JSONDecoder().decode(AppRoute.self, from: encoded)

  #expect(decoded == route)
}

@MainActor
@Test func eachTabRetainsAnIndependentNavigationPath() {
  let router = SceneRouter()
  let itemID = LibraryItemID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000101")!)
  let sessionID = TrackingSessionID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000201")!)

  router.setPath([.item(id: itemID)], for: .library)
  router.setPath([.trackingSession(id: sessionID)], for: .enjoying)

  #expect(router.libraryPath == [.item(id: itemID)])
  #expect(router.enjoyingPath == [.trackingSession(id: sessionID)])
  #expect(router.logbookPath.isEmpty)
}

@MainActor
@Test func everyCanonicalRouteSelectsItsOwningTab() {
  let listID = ListID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000105")!)
  let itemID = LibraryItemID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000101")!)
  let sessionID = TrackingSessionID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000201")!)
  let logEventID = LogEventID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000301")!)
  let cases: [(tab: AppTab, route: AppRoute)] = [
    (.library, .pile),
    (.library, .list(id: listID)),
    (.library, .item(id: itemID)),
    (.enjoying, .trackingSession(id: sessionID)),
    (.logbook, .logEvent(id: logEventID)),
    (.library, .dataManagement),
    (.library, .settings),
  ]

  for testCase in cases {
    let router = SceneRouter()
    router.selectedTab = testCase.tab == .library ? .enjoying : .library
    router.open(testCase.route)

    #expect(router.selectedTab == testCase.tab)
    #expect(router.path(for: testCase.tab).last == testCase.route)
  }
}

@MainActor
@Test func openingOneTabsRoutePreservesTheOtherTabsHistories() {
  let itemID = LibraryItemID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000101")!)
  let sessionID = TrackingSessionID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000201")!)
  let eventID = LogEventID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000301")!)
  let router = SceneRouter()

  router.setPath([.item(id: itemID)], for: .library)
  router.setPath([.trackingSession(id: sessionID)], for: .enjoying)
  router.open(.logEvent(id: eventID))

  #expect(router.selectedTab == .logbook)
  #expect(router.libraryPath == [.item(id: itemID)])
  #expect(router.enjoyingPath == [.trackingSession(id: sessionID)])
  #expect(router.logbookPath == [.logEvent(id: eventID)])
}

@MainActor
@Test func openingAnItemPreservesItsLibraryCollectionContext() {
  let listID = ListID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000105")!)
  let itemID = LibraryItemID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000101")!)
  let router = SceneRouter()

  router.open(.list(id: listID))
  router.open(.item(id: itemID))

  #expect(router.selectedTab == .library)
  #expect(router.libraryPath == [.list(id: listID), .item(id: itemID)])
}

@MainActor
@Test func librarySourceAndDetailPathProjectOneCanonicalCompactPath() {
  let listID = ListID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000105")!)
  let itemID = LibraryItemID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000101")!)
  let router = SceneRouter()

  router.selectLibrarySource(.list(id: listID))
  router.setLibraryDetailPath([.item(id: itemID)])

  #expect(router.librarySource == .list(id: listID))
  #expect(router.libraryDetailPath == [.item(id: itemID)])
  #expect(router.libraryPath == [.list(id: listID), .item(id: itemID)])

  router.selectLibrarySource(.home)
  #expect(router.librarySource == .home)
  #expect(router.libraryDetailPath.isEmpty)
  #expect(router.libraryPath.isEmpty)
}

@MainActor
@Test func aDirectHomeItemRemainsAHomeDetailInRegularComposition() {
  let itemID = LibraryItemID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000101")!)
  let router = SceneRouter()

  router.open(.item(id: itemID))

  #expect(router.librarySource == .home)
  #expect(router.libraryDetailPath == [.item(id: itemID)])
}

@MainActor
@Test func splitHomeSelectionProjectsAndClearsTheCanonicalHomeDetail() {
  let itemID = LibraryItemID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000101")!)
  let router = SceneRouter()

  router.setLibraryHomeSelection(.item(id: itemID))

  #expect(router.libraryHomeSelection == .item(id: itemID))
  #expect(router.libraryPath == [.item(id: itemID)])

  router.setLibraryHomeSelection(nil)

  #expect(router.libraryHomeSelection == nil)
  #expect(router.libraryPath.isEmpty)

  router.selectLibrarySource(.pile)
  router.setLibraryHomeSelection(.settings)

  #expect(router.libraryHomeSelection == nil)
  #expect(router.libraryPath == [.pile])
}

@Test(arguments: [
  (width: 744.0, regular: true, accessibility: false, expected: AdaptiveLibraryComposition.compact),
  (width: 820.0, regular: true, accessibility: false, expected: .split),
  (width: 1_024.0, regular: false, accessibility: false, expected: .compact),
  (width: 1_024.0, regular: true, accessibility: true, expected: .compact),
])
func libraryCompositionUsesAvailableWidthTraitsAndAccessibilityReflow(
  width: Double,
  regular: Bool,
  accessibility: Bool,
  expected: AdaptiveLibraryComposition
) {
  #expect(
    AdaptiveLibraryComposition(
      availableWidth: width,
      hasRegularHorizontalSizeClass: regular,
      usesAccessibilityTextSize: accessibility
    ) == expected
  )
}

@MainActor
@Test func openingTypedDetailsSelectsTheirOwningDestinationAndPath() {
  let itemID = LibraryItemID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000101")!)
  let sessionID = TrackingSessionID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000201")!)
  let eventID = LogEventID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000301")!)
  let router = SceneRouter()

  router.open(.item(id: itemID))
  #expect(router.selectedTab == .library)
  #expect(router.libraryPath == [.item(id: itemID)])

  router.open(.trackingSession(id: sessionID))
  #expect(router.selectedTab == .enjoying)
  #expect(router.enjoyingPath == [.trackingSession(id: sessionID)])

  router.open(.logEvent(id: eventID))
  #expect(router.selectedTab == .logbook)
  #expect(router.logbookPath == [.logEvent(id: eventID)])
  #expect(router.libraryPath == [.item(id: itemID)])
  #expect(router.enjoyingPath == [.trackingSession(id: sessionID)])
}

@Test func sheetIdentifiersIncludeTheirStableTypedIdentifier() {
  let sessionID = TrackingSessionID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000201")!)

  #expect(SheetDestination.capture.id == "capture")
  #expect(
    SheetDestination.updateProgress(sessionID).id
      == "update-progress-00000000-0000-0000-0000-000000000201"
  )
}
