import DownTimedDomain
import Foundation
import SwiftUI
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

  router.libraryPath.append(.item(id: itemID))
  router.enjoyingPath.append(.trackingSession(id: sessionID))

  #expect(router.libraryPath == [.item(id: itemID)])
  #expect(router.enjoyingPath == [.trackingSession(id: sessionID)])
  #expect(router.logbookPath.isEmpty)
}

@MainActor
@Test func adaptiveCompositionChangesPreserveThePrimarySelection() {
  let router = SceneRouter()

  router.selectedTab = .enjoying
  router.selectedSidebarDestination = .library
  router.synchronizeSelection(for: .regular)
  #expect(router.selectedSidebarDestination == .enjoying)

  router.selectedTab = .logbook
  router.selectedSidebarDestination = .pile
  router.synchronizeSelection(for: .compact)
  #expect(router.selectedTab == .library)
  #expect(router.selectedSidebarDestination == .pile)
}

@MainActor
@Test func regularPrimarySelectionClearsAStaleLibraryDetail() {
  let itemID = LibraryItemID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000101")!)

  for destination in [SidebarDestination.enjoying, .logbook] {
    let router = SceneRouter()
    router.libraryPath = [.item(id: itemID)]
    router.synchronizeSelection(for: .regular)

    #expect(router.selectedItemID == itemID)

    router.selectSidebarDestination(destination)

    #expect(router.selectedSidebarDestination == destination)
    #expect(router.selectedTab == destination.parentTab)
    #expect(router.selectedItemID == nil)
    #expect(router.libraryPath == [.item(id: itemID)])
  }
}

@MainActor
@Test func regularPrimarySelectionRestoresAnItemFromItsOwnDestinationPath() {
  let libraryItemID = LibraryItemID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000101")!)
  let enjoyingItemID = LibraryItemID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000102")!)
  let router = SceneRouter()
  router.libraryPath = [.item(id: libraryItemID)]
  router.enjoyingPath = [.item(id: enjoyingItemID)]
  router.synchronizeSelection(for: .regular)

  router.selectSidebarDestination(.enjoying)

  #expect(router.selectedTab == .enjoying)
  #expect(router.selectedItemID == enjoyingItemID)
  #expect(router.libraryPath == [.item(id: libraryItemID)])
  #expect(router.enjoyingPath == [.item(id: enjoyingItemID)])
}

@MainActor
@Test func adaptiveCompositionRoundTripsNestedAndDetailStableIdentifiers() {
  let router = SceneRouter()
  let listID = ListID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000105")!)
  let itemID = LibraryItemID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000101")!)

  router.selectedSidebarDestination = .list(id: listID)
  router.selectedItemID = itemID
  router.synchronizeSelection(for: .compact)

  #expect(router.selectedTab == .library)
  #expect(router.libraryPath == [.list(id: listID), .item(id: itemID)])

  router.selectedSidebarDestination = .library
  router.selectedItemID = nil
  router.synchronizeSelection(for: .regular)

  #expect(router.selectedSidebarDestination == .list(id: listID))
  #expect(router.selectedItemID == itemID)
}

@MainActor
@Test func adaptiveCompositionRoundTripsEveryCanonicalRouteWithoutPathLoss() {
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
    router.selectedTab = testCase.tab
    router.setPath([testCase.route], for: testCase.tab)
    let originalPath = router.path(for: testCase.tab)

    router.synchronizeSelection(for: .regular)
    router.synchronizeSelection(for: .compact)

    #expect(router.selectedTab == testCase.tab)
    #expect(router.path(for: testCase.tab) == originalPath)
  }
}

@Test func regularSidebarHasExactlyThreePrimaryDestinations() {
  #expect(
    SidebarDestination.primaryDestinations == [
      .library,
      .enjoying,
      .logbook,
    ])
}

@Test func pileAndListsRemainNestedUnderLibrary() {
  let listID = ListID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000105")!)

  #expect(SidebarDestination.pile.parentTab == .library)
  #expect(SidebarDestination.list(id: listID).parentTab == .library)
  #expect(!SidebarDestination.primaryDestinations.contains(.pile))
  #expect(!SidebarDestination.primaryDestinations.contains(.list(id: listID)))
}

@Test func adaptiveCompositionFallsBackForWidthAndAccessibility() {
  #expect(
    RootScene.composition(
      horizontalSizeClass: .compact,
      usableWidth: 1_024,
      dynamicTypeSize: .large
    ) == .compact
  )
  #expect(
    RootScene.composition(
      horizontalSizeClass: .regular,
      usableWidth: 640,
      dynamicTypeSize: .large
    ) == .compact
  )
  #expect(
    RootScene.composition(
      horizontalSizeClass: .regular,
      usableWidth: 1_024,
      dynamicTypeSize: .accessibility1
    ) == .compact
  )
  #expect(
    RootScene.composition(
      horizontalSizeClass: .regular,
      usableWidth: 1_024,
      dynamicTypeSize: .large
    ) == .regular
  )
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
