import DownTimedApplication
import DownTimedDomain
import Foundation

/// Deterministic, non-persistent data for exercising the complete Pile surface
/// in the app's DEBUG-only UI-test composition.
///
/// The tracker projection and query adapter are intentionally derived from the
/// same entries so the Library sidebar count can never disagree with the Pile
/// query total. Asset names point at artwork owned by the app target; the test
/// support module does not copy or bundle those assets.
public struct CanonicalPileUITestFixture: Equatable, Sendable {
  public let tracker: TrackerFixture
  public let entries: [PileEntryProjection]
  public let pileRevision: Int

  public init?(
    tracker: TrackerFixture,
    entries: [PileEntryProjection],
    pileRevision: Int
  ) {
    guard pileRevision >= 0, !entries.isEmpty else { return nil }
    guard tracker.libraryHome.pile.totalCount == entries.count else { return nil }
    guard Set(entries.map(\.id)).count == entries.count else { return nil }
    guard Set(entries.map(\.media.itemID)).count == entries.count else { return nil }
    guard
      tracker.libraryHome.pile.preview.allSatisfy({ preview in
        entries.contains(where: {
          $0.id == preview.id && $0.media == preview.media
            && $0.secondaryMetadata == preview.secondaryMetadata
        })
      })
    else { return nil }

    self.tracker = tracker
    self.entries = entries
    self.pileRevision = pileRevision
  }

  public static let canonical: Self = {
    let base = PreviewFixture.canonical
    let entries = canonicalEntries
    let preview = entries.prefix(4).map {
      PileItemSummary(
        id: $0.id,
        media: $0.media,
        secondaryMetadata: $0.secondaryMetadata
      )
    }
    guard
      let pile = PileSummary(
        totalCount: entries.count,
        order: .manual,
        preview: preview
      )
    else {
      preconditionFailure("The canonical Pile UI-test projection must be valid.")
    }

    let library = LibraryHomeSnapshot(
      upNext: base.libraryHome.upNext,
      lists: base.libraryHome.lists,
      recentlyActive: base.libraryHome.recentlyActive,
      pickUpGently: base.libraryHome.pickUpGently,
      pile: pile,
      listGroups: base.libraryHome.listGroups
    )
    let tracker = TrackerFixture(
      referenceDate: base.referenceDate,
      timeZoneIdentifier: base.timeZoneIdentifier,
      libraryHome: library,
      enjoying: base.enjoying,
      logbook: base.logbook,
      canonicalLibraryItems: base.canonicalLibraryItems + entries.map(\.media),
      canonicalTrackingSessions: base.canonicalTrackingSessions,
      canonicalLogEvents: base.canonicalLogEvents
    )

    guard
      let fixture = Self(
        tracker: tracker,
        entries: entries,
        pileRevision: 1
      )
    else {
      preconditionFailure("The canonical Pile UI-test fixture must stay coherent.")
    }
    return fixture
  }()

  private static let canonicalEntries: [PileEntryProjection] = [
    entry(
      offset: 1,
      itemOffset: 102,
      title: "Northbound Static",
      subtitle: "Season 1, Episode 3",
      detail: "40 percent",
      secondaryMetadata: "TV Show · Episode 4 next",
      kind: .television,
      progress: 0.40,
      assetName: "northbound-static"
    ),
    entry(
      offset: 2,
      itemOffset: 101,
      title: "Harbor of Paper Suns",
      subtitle: "Chapter 5 of 14",
      detail: "36 percent",
      secondaryMetadata: "Book · Chapter 5",
      kind: .book,
      progress: 0.36,
      assetName: "harbor-of-paper-suns"
    ),
    entry(
      offset: 3,
      itemOffset: 103,
      title: "Mosslight Circuit",
      subtitle: "4 hours played",
      detail: "15 percent",
      secondaryMetadata: "Game · 4h played",
      kind: .game,
      progress: 0.15,
      assetName: "mosslight-circuit"
    ),
    entry(
      offset: 4,
      itemOffset: 104,
      title: "Copper Sky",
      subtitle: "6 of 11 tracks",
      detail: "55 percent",
      secondaryMetadata: "Album · 11 tracks",
      kind: .album,
      progress: 6.0 / 11.0,
      assetName: "copper-sky"
    ),
    entry(
      offset: 5,
      itemOffset: 501,
      title: "Orchard at Midnight",
      subtitle: "Chapter 2 of 12",
      detail: "17 percent",
      secondaryMetadata: "Book · Chapter 2",
      kind: .book,
      progress: 2.0 / 12.0,
      assetName: "harbor-of-paper-suns"
    ),
    entry(
      offset: 6,
      itemOffset: 502,
      title: "Signal Coast",
      subtitle: "Season 2, Episode 1",
      detail: "20 percent",
      secondaryMetadata: "TV Show · Episode 2 next",
      kind: .television,
      progress: 0.20,
      assetName: "northbound-static"
    ),
    entry(
      offset: 7,
      itemOffset: 503,
      title: "Bramble Engine",
      subtitle: "14 hours played",
      detail: "70 percent",
      secondaryMetadata: "Game · 14h played",
      kind: .game,
      progress: 0.70,
      assetName: "mosslight-circuit"
    ),
    entry(
      offset: 8,
      itemOffset: 504,
      title: "Glass Frequencies",
      subtitle: "Not started",
      detail: "Not started",
      secondaryMetadata: "Album · 9 tracks",
      kind: .album,
      progress: nil,
      assetName: "copper-sky"
    ),
    entry(
      offset: 9,
      itemOffset: 505,
      title: "Aerial Almanac",
      subtitle: "Page 18 of 360",
      detail: "5 percent",
      secondaryMetadata: "Book · Page 18",
      kind: .book,
      progress: 0.05,
      assetName: "harbor-of-paper-suns"
    ),
    entry(
      offset: 10,
      itemOffset: 506,
      title: "Lantern District",
      subtitle: "Season 3, Episode 8",
      detail: "85 percent",
      secondaryMetadata: "TV Show · Finale next",
      kind: .television,
      progress: 0.85,
      assetName: "northbound-static"
    ),
    entry(
      offset: 11,
      itemOffset: 507,
      title: "Verdant Relay",
      subtitle: "Not started",
      detail: "Not started",
      secondaryMetadata: "Game · Backlog",
      kind: .game,
      progress: nil,
      assetName: "mosslight-circuit"
    ),
    entry(
      offset: 12,
      itemOffset: 508,
      title: "Slow Weather",
      subtitle: "3 of 10 tracks",
      detail: "30 percent",
      secondaryMetadata: "Album · 10 tracks",
      kind: .album,
      progress: 0.30,
      assetName: "copper-sky"
    ),
  ]

  private static func entry(
    offset: Int,
    itemOffset: Int,
    title: String,
    subtitle: String,
    detail: String,
    secondaryMetadata: String,
    kind: ContentKind,
    progress: Double?,
    assetName: String
  ) -> PileEntryProjection {
    let entryID = PileEntryID(rawValue: fixedUUID(offset: 400 + offset))
    let itemID = LibraryItemID(rawValue: fixedUUID(offset: itemOffset))
    let media = MediaSummary(
      id: itemID,
      title: title,
      subtitle: subtitle,
      detail: detail,
      kind: kind,
      progressFraction: progress,
      assetName: assetName
    )
    guard
      let entry = PileEntryProjection(
        id: entryID,
        media: media,
        secondaryMetadata: secondaryMetadata,
        placementRevision: 0
      )
    else {
      preconditionFailure("Canonical Pile entries must satisfy projection invariants.")
    }
    return entry
  }

  private static func fixedUUID(offset: Int) -> UUID {
    guard
      let value = UUID(
        uuidString: String(format: "00000000-0000-0000-0000-%012d", offset)
      )
    else {
      preconditionFailure("Canonical fixture identifiers must be valid UUIDs.")
    }
    return value
  }
}
