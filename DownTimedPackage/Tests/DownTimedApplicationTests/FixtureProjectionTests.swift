import DownTimedDomain
import DownTimedTestSupport
import Foundation
import Testing

@testable import DownTimedApplication

@Test func canonicalSessionAppearsConsistentlyAcrossTabs() async throws {
  let service = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let library = try await service.libraryHome()
  let enjoying = try await service.enjoying()

  #expect(library.upNext?.itemID == enjoying.continueItem?.itemID)
  #expect(library.upNext?.progressFraction == 0.36)
  #expect(enjoying.continueItem?.progressFraction == 0.36)
}

@Test func canonicalFixtureIsCompleteAndDeterministic() async throws {
  let fixture = PreviewFixture.canonical
  #expect(fixture == PreviewFixture.canonical)

  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: "Asia/Dubai")!
  let expectedReferenceDate = Date(timeIntervalSince1970: 1_783_964_460)
  #expect(fixture.referenceDate.timeIntervalSince1970 == 1_783_964_460)

  let service = InMemoryTrackerService(fixture: fixture)
  let library = try await service.libraryHome()
  let enjoying = try await service.enjoying()
  let logbook = try await service.logbook()

  #expect(library.upNext?.id.rawValue.uuidString == "00000000-0000-0000-0000-000000000101")
  #expect(library.upNext?.title == "Harbor of Paper Suns")
  #expect(library.upNext?.subtitle == "Chapter 5 of 14")
  #expect(
    library.lists.map(\.title) == [
      "Books to Read",
      "Audiobooks",
      "Movies & Shows",
      "Games to Play",
      "Podcasts to Listen To",
    ])
  #expect(library.lists.map(\.count) == [12, 8, 15, 9, 6])
  #expect(
    enjoying.inProgress.map(\.title) == [
      "Northbound Static",
      "Mosslight Circuit",
      "Copper Sky",
    ])
  #expect(enjoying.inProgress.first?.subtitle == "Season 1, Episode 3")
  #expect(enjoying.paused.isEmpty)

  try #require(logbook.sections.count == 3)
  #expect(logbook.sections.map(\.title) == ["Today", "Yesterday", "July 10"])
  #expect(logbook.sections.map { $0.entries.count } == [4, 3, 2])
  let currentNorthboundEvent = try #require(
    logbook.sections[0].entries.first { $0.title == "Northbound Static" })
  #expect(currentNorthboundEvent.eventDescription == "Watched episode 3")
  let previousNorthboundEvent = try #require(
    logbook.sections[1].entries.first { $0.title == "Northbound Static" })
  #expect(previousNorthboundEvent.eventDescription == "Watched episode 2")
  #expect(
    logbook.sections.flatMap(\.entries).map(\.id.rawValue.uuidString) == [
      "00000000-0000-0000-0000-000000000110",
      "00000000-0000-0000-0000-000000000111",
      "00000000-0000-0000-0000-000000000112",
      "00000000-0000-0000-0000-000000000113",
      "00000000-0000-0000-0000-000000000114",
      "00000000-0000-0000-0000-000000000115",
      "00000000-0000-0000-0000-000000000116",
      "00000000-0000-0000-0000-000000000117",
      "00000000-0000-0000-0000-000000000118",
    ])
  #expect(
    logbook.sections[0].entries.allSatisfy {
      calendar.isDate($0.date, inSameDayAs: expectedReferenceDate)
    })
  let yesterday = calendar.date(byAdding: .day, value: -1, to: expectedReferenceDate)!
  #expect(
    logbook.sections[1].entries.allSatisfy {
      calendar.isDate($0.date, inSameDayAs: yesterday)
    })
  let july10 = calendar.date(byAdding: .day, value: -3, to: expectedReferenceDate)!
  #expect(
    logbook.sections[2].entries.allSatisfy {
      calendar.isDate($0.date, inSameDayAs: july10)
    })
}
