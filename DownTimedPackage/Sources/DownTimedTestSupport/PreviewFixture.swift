import DownTimedApplication
import DownTimedDomain
import Foundation

public enum PreviewFixture {
  public static var canonical: TrackerFixture {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Dubai")!
    let referenceDate = calendar.date(
      from: DateComponents(
        year: 2026,
        month: 7,
        day: 13,
        hour: 21,
        minute: 41
      )
    )!
    func uuid(_ suffix: String) -> UUID {
      UUID(uuidString: "00000000-0000-0000-0000-\(suffix)")!
    }
    func date(daysBefore: Int, hoursBefore: Int) -> Date {
      calendar.date(
        byAdding: DateComponents(day: -daysBefore, hour: -hoursBefore),
        to: referenceDate
      )!
    }

    let harbor = MediaSummary(
      id: LibraryItemID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000101")!),
      title: "Harbor of Paper Suns",
      subtitle: "Chapter 5 of 14",
      detail: "36 percent",
      kind: .book,
      progressFraction: 0.36,
      assetName: "harbor-of-paper-suns"
    )
    let northbound = MediaSummary(
      id: LibraryItemID(rawValue: uuid("000000000102")),
      title: "Northbound Static",
      subtitle: "Season 1, Episode 3",
      detail: "40 percent",
      kind: .television,
      progressFraction: 0.40,
      assetName: "northbound-static"
    )
    let mosslight = MediaSummary(
      id: LibraryItemID(rawValue: uuid("000000000103")),
      title: "Mosslight Circuit",
      subtitle: "4 hours played",
      detail: "15 percent",
      kind: .game,
      progressFraction: 0.15,
      assetName: "mosslight-circuit"
    )
    let copperSky = MediaSummary(
      id: LibraryItemID(rawValue: uuid("000000000104")),
      title: "Copper Sky",
      subtitle: "6 of 11 tracks",
      detail: "55 percent",
      kind: .album,
      progressFraction: 6.0 / 11.0,
      assetName: "copper-sky"
    )
    func session(
      _ suffix: String,
      media: MediaSummary,
      startDate: Date,
      state: TrackingSessionState = .active
    ) -> TrackingSessionSummary {
      TrackingSessionSummary(
        id: TrackingSessionID(rawValue: uuid(suffix)),
        media: media,
        mode: .simpleCounter,
        state: state,
        startDate: startDate,
        lifecycleRevision: 0
      )
    }
    let harborSession = session(
      "000000000201",
      media: harbor,
      startDate: date(daysBefore: 3, hoursBefore: 1)
    )
    let northboundSession = session(
      "000000000202",
      media: northbound,
      startDate: date(daysBefore: 5, hoursBefore: 0),
      state: .paused
    )
    let mosslightSession = session(
      "000000000203",
      media: mosslight,
      startDate: date(daysBefore: 3, hoursBefore: 0)
    )
    let copperSkySession = session(
      "000000000204",
      media: copperSky,
      startDate: date(daysBefore: 3, hoursBefore: 3)
    )
    let lists = [
      ListSummary(
        id: ListID(rawValue: uuid("000000000311")),
        title: "This Month",
        kind: .todo,
        counts: LibraryListCountSummary(
          primary: LibraryListMetricCount(value: 8, metric: .active),
          secondary: LibraryListMetricCount(value: 3, metric: .completed)
        ),
        systemImage: "checkmark.circle"
      ),
      ListSummary(
        id: ListID(rawValue: uuid("000000000312")),
        title: "Comfort Rewatches",
        kind: .collection,
        counts: LibraryListCountSummary(
          primary: LibraryListMetricCount(value: 21, metric: .items),
          secondary: LibraryListMetricCount(value: 6, metric: .enjoyed)
        ),
        systemImage: "square.stack"
      ),
      ListSummary(
        id: ListID(rawValue: uuid("000000000313")),
        title: "Under 2 Hours",
        kind: .smart,
        counts: LibraryListCountSummary(
          primary: LibraryListMetricCount(value: 14, metric: .derivedMatches),
          secondary: LibraryListMetricCount(value: 3, metric: .rules)
        ),
        systemImage: "sparkles"
      ),
    ]
    guard
      let pile = PileSummary(
        totalCount: 12,
        order: .manual,
        preview: [
          PileItemSummary(
            id: PileEntryID(rawValue: uuid("000000000301")),
            media: harbor,
            secondaryMetadata: "Book · Chapter 5"
          ),
          PileItemSummary(
            id: PileEntryID(rawValue: uuid("000000000302")),
            media: mosslight,
            secondaryMetadata: "Game · 4h played"
          ),
          PileItemSummary(
            id: PileEntryID(rawValue: uuid("000000000303")),
            media: copperSky,
            secondaryMetadata: "Album · 11 tracks"
          ),
        ]
      )
    else {
      preconditionFailure("The canonical Pile preview must fit its total count")
    }
    guard
      let eveningGroup = LibraryListGroupSummary(
        id: ListGroupID(rawValue: uuid("000000000310")),
        title: "Evenings",
        totalListCount: 3,
        lists: lists
      )
    else {
      preconditionFailure("The canonical group preview must fit its total list count")
    }
    let listGroups = [eveningGroup]
    let today = LogbookSection(
      id: "2026-07-13",
      title: "Today",
      entries: [
        LogbookEntry(
          id: LogEventID(rawValue: uuid("000000000110")),
          itemID: harbor.id,
          title: harbor.title,
          eventDescription: "Reached chapter 5 of 14",
          legacyOccurredAt: date(daysBefore: 0, hoursBefore: 0),
          recordedAt: date(daysBefore: 0, hoursBefore: 0),
          kind: harbor.kind,
          assetName: harbor.assetName
        ),
        LogbookEntry(
          id: LogEventID(rawValue: uuid("000000000111")),
          itemID: northbound.id,
          title: northbound.title,
          eventDescription: "Watched episode 3",
          legacyOccurredAt: date(daysBefore: 0, hoursBefore: 1),
          recordedAt: date(daysBefore: 0, hoursBefore: 1),
          kind: northbound.kind,
          assetName: northbound.assetName
        ),
        LogbookEntry(
          id: LogEventID(rawValue: uuid("000000000112")),
          itemID: mosslight.id,
          title: mosslight.title,
          eventDescription: "Logged 45 minutes",
          legacyOccurredAt: date(daysBefore: 0, hoursBefore: 2),
          recordedAt: date(daysBefore: 0, hoursBefore: 2),
          kind: mosslight.kind,
          assetName: mosslight.assetName
        ),
        LogbookEntry(
          id: LogEventID(rawValue: uuid("000000000113")),
          itemID: copperSky.id,
          title: copperSky.title,
          eventDescription: "Listened through track 6",
          legacyOccurredAt: date(daysBefore: 0, hoursBefore: 3),
          recordedAt: date(daysBefore: 0, hoursBefore: 3),
          kind: copperSky.kind,
          assetName: copperSky.assetName
        ),
      ]
    )
    let yesterday = LogbookSection(
      id: "2026-07-12",
      title: "Yesterday",
      entries: [
        LogbookEntry(
          id: LogEventID(rawValue: uuid("000000000114")),
          itemID: harbor.id,
          title: harbor.title,
          eventDescription: "Reached chapter 4 of 14",
          legacyOccurredAt: date(daysBefore: 1, hoursBefore: 0),
          recordedAt: date(daysBefore: 1, hoursBefore: 0),
          kind: harbor.kind,
          assetName: harbor.assetName
        ),
        LogbookEntry(
          id: LogEventID(rawValue: uuid("000000000115")),
          itemID: northbound.id,
          title: northbound.title,
          eventDescription: "Watched episode 2",
          legacyOccurredAt: date(daysBefore: 1, hoursBefore: 1),
          recordedAt: date(daysBefore: 1, hoursBefore: 1),
          kind: northbound.kind,
          assetName: northbound.assetName
        ),
        LogbookEntry(
          id: LogEventID(rawValue: uuid("000000000116")),
          itemID: copperSky.id,
          title: copperSky.title,
          eventDescription: "Listened through track 4",
          legacyOccurredAt: date(daysBefore: 1, hoursBefore: 2),
          recordedAt: date(daysBefore: 1, hoursBefore: 2),
          kind: copperSky.kind,
          assetName: copperSky.assetName
        ),
      ]
    )
    let july10 = LogbookSection(
      id: "2026-07-10",
      title: "July 10",
      entries: [
        LogbookEntry(
          id: LogEventID(rawValue: uuid("000000000117")),
          itemID: mosslight.id,
          title: mosslight.title,
          eventDescription: "Started playing",
          legacyOccurredAt: date(daysBefore: 3, hoursBefore: 0),
          recordedAt: date(daysBefore: 3, hoursBefore: 0),
          kind: mosslight.kind,
          assetName: mosslight.assetName
        ),
        LogbookEntry(
          id: LogEventID(rawValue: uuid("000000000118")),
          itemID: harbor.id,
          title: harbor.title,
          eventDescription: "Started reading",
          legacyOccurredAt: date(daysBefore: 3, hoursBefore: 1),
          recordedAt: date(daysBefore: 3, hoursBefore: 1),
          kind: harbor.kind,
          assetName: harbor.assetName
        ),
      ]
    )

    return TrackerFixture(
      referenceDate: referenceDate,
      timeZoneIdentifier: "Asia/Dubai",
      libraryHome: LibraryHomeSnapshot(
        upNext: harbor,
        lists: lists,
        recentlyActive: [harbor, northbound, mosslight, copperSky],
        pickUpGently: PickUpGentlySummary(
          id: northboundSession.sessionID,
          media: northbound,
          state: .paused(since: date(daysBefore: 4, hoursBefore: 0)),
          nextCheckpointMetadata: "S1 · E4 · 46 min",
          progressContext: "Paused after Episode 3"
        ),
        pile: pile,
        listGroups: listGroups
      ),
      enjoying: EnjoyingSnapshot(
        continueItem: harborSession,
        inProgress: [mosslightSession, copperSkySession],
        paused: [northboundSession]
      ),
      logbook: LogbookSnapshot(
        sections: [today, yesterday, july10],
        monthSummary: "9 entries in July",
        yearSummary: "9 entries in 2026"
      )
    )
  }
}
