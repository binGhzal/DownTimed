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
    let lists = [
      ListSummary(
        id: ListID(rawValue: uuid("000000000105")),
        title: "Books to Read",
        count: 12,
        systemImage: "books.vertical"
      ),
      ListSummary(
        id: ListID(rawValue: uuid("000000000106")),
        title: "Audiobooks",
        count: 8,
        systemImage: "headphones"
      ),
      ListSummary(
        id: ListID(rawValue: uuid("000000000107")),
        title: "Movies & Shows",
        count: 15,
        systemImage: "tv"
      ),
      ListSummary(
        id: ListID(rawValue: uuid("000000000108")),
        title: "Games to Play",
        count: 9,
        systemImage: "gamecontroller"
      ),
      ListSummary(
        id: ListID(rawValue: uuid("000000000109")),
        title: "Podcasts to Listen To",
        count: 6,
        systemImage: "mic"
      ),
    ]
    let today = LogbookSection(
      id: "2026-07-13",
      title: "Today",
      entries: [
        LogbookEntry(
          id: LogEventID(rawValue: uuid("000000000110")),
          itemID: harbor.id,
          title: harbor.title,
          eventDescription: "Reached chapter 5 of 14",
          date: date(daysBefore: 0, hoursBefore: 0),
          kind: harbor.kind,
          assetName: harbor.assetName
        ),
        LogbookEntry(
          id: LogEventID(rawValue: uuid("000000000111")),
          itemID: northbound.id,
          title: northbound.title,
          eventDescription: "Watched episode 3",
          date: date(daysBefore: 0, hoursBefore: 1),
          kind: northbound.kind,
          assetName: northbound.assetName
        ),
        LogbookEntry(
          id: LogEventID(rawValue: uuid("000000000112")),
          itemID: mosslight.id,
          title: mosslight.title,
          eventDescription: "Logged 45 minutes",
          date: date(daysBefore: 0, hoursBefore: 2),
          kind: mosslight.kind,
          assetName: mosslight.assetName
        ),
        LogbookEntry(
          id: LogEventID(rawValue: uuid("000000000113")),
          itemID: copperSky.id,
          title: copperSky.title,
          eventDescription: "Listened through track 6",
          date: date(daysBefore: 0, hoursBefore: 3),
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
          date: date(daysBefore: 1, hoursBefore: 0),
          kind: harbor.kind,
          assetName: harbor.assetName
        ),
        LogbookEntry(
          id: LogEventID(rawValue: uuid("000000000115")),
          itemID: northbound.id,
          title: northbound.title,
          eventDescription: "Watched episode 2",
          date: date(daysBefore: 1, hoursBefore: 1),
          kind: northbound.kind,
          assetName: northbound.assetName
        ),
        LogbookEntry(
          id: LogEventID(rawValue: uuid("000000000116")),
          itemID: copperSky.id,
          title: copperSky.title,
          eventDescription: "Listened through track 4",
          date: date(daysBefore: 1, hoursBefore: 2),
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
          date: date(daysBefore: 3, hoursBefore: 0),
          kind: mosslight.kind,
          assetName: mosslight.assetName
        ),
        LogbookEntry(
          id: LogEventID(rawValue: uuid("000000000118")),
          itemID: harbor.id,
          title: harbor.title,
          eventDescription: "Started reading",
          date: date(daysBefore: 3, hoursBefore: 1),
          kind: harbor.kind,
          assetName: harbor.assetName
        ),
      ]
    )

    return TrackerFixture(
      referenceDate: referenceDate,
      libraryHome: LibraryHomeSnapshot(
        upNext: harbor,
        lists: lists,
        recentlyActive: [harbor, northbound, mosslight, copperSky]
      ),
      enjoying: EnjoyingSnapshot(
        continueItem: harbor,
        inProgress: [northbound, mosslight, copperSky],
        paused: []
      ),
      logbook: LogbookSnapshot(
        sections: [today, yesterday, july10],
        monthSummary: "9 entries in July",
        yearSummary: "9 entries in 2026"
      )
    )
  }
}
