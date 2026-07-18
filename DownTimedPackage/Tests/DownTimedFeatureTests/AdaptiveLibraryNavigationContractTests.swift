import DownTimedDomain
import Foundation
import SwiftUI
import Testing

@testable import DownTimedFeature

@MainActor
@Test func canonicalLibraryPathsRoundTripAcrossAdaptiveCompositions() {
  let listID = navigationListID(0x15)
  let itemID = navigationItemID(0x11)
  let cases:
    [(
      path: [AppRoute],
      source: LibrarySourceSelection,
      detail: [AppRoute]
    )] = [
      ([], .home, []),
      ([.item(id: itemID)], .home, [.item(id: itemID)]),
      ([.dataManagement], .home, [.dataManagement]),
      ([.settings], .home, [.settings]),
      ([.pile], .pile, []),
      ([.pile, .item(id: itemID)], .pile, [.item(id: itemID)]),
      ([.list(id: listID)], .list(id: listID), []),
      (
        [.list(id: listID), .item(id: itemID)],
        .list(id: listID),
        [.item(id: itemID)]
      ),
    ]

  for testCase in cases {
    let router = SceneRouter()
    router.setPath(testCase.path, for: .library)

    #expect(router.librarySource == testCase.source)
    #expect(router.libraryDetailPath == testCase.detail)

    // Reconstructing the compact path from the split-view projections models
    // both orientation changes without keeping a second navigation truth.
    let source = router.librarySource
    let detail = router.libraryDetailPath
    router.selectLibrarySource(source)
    router.setLibraryDetailPath(detail)

    #expect(router.libraryPath == testCase.path)

    // A detail-column pop must retain a selected Pile/List source while Home
    // returns to the empty Library root.
    router.setLibraryDetailPath([])
    let expectedRoot = source == .home ? [] : Array(testCase.path.prefix(1))
    #expect(router.libraryPath == expectedRoot)
  }
}

@Test func libraryHomeRoutesOnlyStableHomeDetailsIntoSplitSelection() {
  let routes: [(route: AppRoute, usesDetailSelection: Bool)] = [
    (.pile, false),
    (.list(id: navigationListID(0x15)), false),
    (.item(id: navigationItemID(0x11)), true),
    (.trackingSession(id: navigationSessionID(0x21)), false),
    (.logEvent(id: navigationEventID(0x31)), false),
    (.dataManagement, true),
    (.settings, true),
  ]

  for testCase in routes {
    #expect(
      testCase.route.usesLibraryHomeDetailSelection
        == testCase.usesDetailSelection
    )
  }
}

@MainActor
@Test func splitHomeNavigationPromotesPileAndListRoutesIntoLibrarySources() {
  let listID = navigationListID(0x15)
  let router = SceneRouter()

  router.setLibraryDetailPath([.pile], expectedSource: .home)
  #expect(router.librarySource == .pile)
  #expect(router.libraryPath == [.pile])

  router.selectLibrarySource(.home)
  router.setLibraryDetailPath([.list(id: listID)], expectedSource: .home)
  #expect(router.librarySource == .list(id: listID))
  #expect(router.libraryPath == [.list(id: listID)])
}

@MainActor
@Test func setPathNormalizesEveryTabToTheReleaseOneRouteGrammar() {
  let firstListID = navigationListID(0x15)
  let nestedListID = navigationListID(0x16)
  let firstItemID = navigationItemID(0x11)
  let extraItemID = navigationItemID(0x12)
  let firstSessionID = navigationSessionID(0x21)
  let extraSessionID = navigationSessionID(0x22)
  let firstEventID = navigationEventID(0x31)
  let extraEventID = navigationEventID(0x32)
  let router = SceneRouter()

  router.setPath(
    [
      .list(id: firstListID),
      .pile,
      .trackingSession(id: firstSessionID),
      .item(id: firstItemID),
      .item(id: extraItemID),
      .list(id: nestedListID),
      .settings,
    ],
    for: .library
  )
  #expect(
    router.libraryPath == [
      .list(id: firstListID),
      .item(id: firstItemID),
    ]
  )

  router.setPath(
    [
      .item(id: firstItemID),
      .settings,
      .item(id: extraItemID),
      .pile,
    ],
    for: .library
  )
  #expect(router.libraryPath == [.item(id: firstItemID)])

  router.setPath(
    [
      .item(id: firstItemID),
      .trackingSession(id: firstSessionID),
      .trackingSession(id: extraSessionID),
      .logEvent(id: firstEventID),
    ],
    for: .enjoying
  )
  #expect(router.enjoyingPath == [.trackingSession(id: firstSessionID)])

  router.setPath(
    [
      .trackingSession(id: firstSessionID),
      .logEvent(id: firstEventID),
      .logEvent(id: extraEventID),
      .settings,
    ],
    for: .logbook
  )
  #expect(router.logbookPath == [.logEvent(id: firstEventID)])
}

@MainActor
@Test func setLibraryDetailPathNormalizesAgainstItsExpectedSource() {
  let sourceID = navigationListID(0x15)
  let source = LibrarySourceSelection.list(id: sourceID)
  let nestedListID = navigationListID(0x16)
  let itemID = navigationItemID(0x11)
  let extraItemID = navigationItemID(0x12)
  let router = SceneRouter()

  router.selectLibrarySource(source)
  router.setLibraryDetailPath(
    [
      .pile,
      .list(id: nestedListID),
      .logEvent(id: navigationEventID(0x31)),
      .item(id: itemID),
      .item(id: extraItemID),
      .dataManagement,
    ],
    expectedSource: source
  )

  #expect(router.librarySource == source)
  #expect(router.libraryDetailPath == [.item(id: itemID)])
  #expect(router.libraryPath == [.list(id: sourceID), .item(id: itemID)])
}

@MainActor
@Test func staleDetailWriteCannotAttachAnOldItemToANewLibrarySource() {
  let firstSourceID = navigationListID(0x15)
  let secondSourceID = navigationListID(0x16)
  let firstSource = LibrarySourceSelection.list(id: firstSourceID)
  let secondSource = LibrarySourceSelection.list(id: secondSourceID)
  let firstItemID = navigationItemID(0x11)
  let secondItemID = navigationItemID(0x12)
  let router = SceneRouter()

  router.selectLibrarySource(firstSource)
  router.setLibraryDetailPath(
    [.item(id: firstItemID)],
    expectedSource: firstSource
  )
  #expect(
    router.libraryPath == [.list(id: firstSourceID), .item(id: firstItemID)]
  )

  router.selectLibrarySource(secondSource)

  // This models a setter retained by the disappearing detail NavigationStack.
  router.setLibraryDetailPath(
    [.item(id: firstItemID)],
    expectedSource: firstSource
  )
  #expect(router.libraryPath == [.list(id: secondSourceID)])

  router.setLibraryDetailPath(
    [.item(id: secondItemID)],
    expectedSource: secondSource
  )
  #expect(
    router.libraryPath == [.list(id: secondSourceID), .item(id: secondItemID)]
  )
}

@Test func adaptiveLibraryCompositionHasAnExactEightHundredTwentyPointBoundary() {
  #expect(
    AdaptiveLibraryComposition(
      availableWidth: 819.9,
      hasRegularHorizontalSizeClass: true,
      usesAccessibilityTextSize: false
    ) == .compact
  )
  #expect(
    AdaptiveLibraryComposition(
      availableWidth: 820,
      hasRegularHorizontalSizeClass: true,
      usesAccessibilityTextSize: false
    ) == .split
  )
}

@Test func accessibilityRootTabLabelsRemoveOnlyVisibleTitlePressure() {
  #expect(
    AdaptiveRootTabLabelPresentation(usesAccessibilityTextSize: false)
      == .automatic
  )
  #expect(
    AdaptiveRootTabLabelPresentation(usesAccessibilityTextSize: true)
      == .iconOnly
  )
}

@MainActor
@Test func librarySidebarGroupsUseNativeSectionHeaders() {
  let sidebar = LibrarySourceSidebar(
    store: nil,
    selection: .constant(.home)
  )
  let bodyType = String(reflecting: type(of: sidebar.body))

  #expect(bodyType.contains("SwiftUI.Section<SwiftUI.Text"))
  #expect(!bodyType.contains("LibrarySourceSectionHeading"))
}

private func navigationListID(_ suffix: UInt8) -> ListID {
  ListID(rawValue: navigationUUID(suffix))
}

private func navigationItemID(_ suffix: UInt8) -> LibraryItemID {
  LibraryItemID(rawValue: navigationUUID(suffix))
}

private func navigationSessionID(_ suffix: UInt8) -> TrackingSessionID {
  TrackingSessionID(rawValue: navigationUUID(suffix))
}

private func navigationEventID(_ suffix: UInt8) -> LogEventID {
  LogEventID(rawValue: navigationUUID(suffix))
}

private func navigationUUID(_ suffix: UInt8) -> UUID {
  UUID(
    uuid: (
      0, 0, 0, 0,
      0, 0,
      0, 0,
      0, 0,
      0, suffix,
      0, 0, 0, suffix
    ))
}
