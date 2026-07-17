import DownTimedDomain
import Foundation
import Testing

@Test func localDateAcceptsOnlyValidProlepticGregorianComponents() {
  #expect(LocalDate(year: 2024, month: 2, day: 29) != nil)
  #expect(LocalDate(year: 2023, month: 2, day: 29) == nil)
  #expect(LocalDate(year: 0, month: 1, day: 1) == nil)
  #expect(LocalDate(year: 1900, month: 2, day: 29) == nil)
  #expect(LocalDate(year: 2000, month: 2, day: 29) != nil)
  #expect(LocalDate(year: 2026, month: 13, day: 1) == nil)
  #expect(LocalDate(year: 2026, month: 4, day: 31) == nil)
}

@Test func localDateOrdersByYearMonthAndDay() throws {
  let first = try #require(LocalDate(year: 2025, month: 12, day: 31))
  let second = try #require(LocalDate(year: 2026, month: 1, day: 1))
  let third = try #require(LocalDate(year: 2026, month: 1, day: 2))

  #expect([third, first, second].sorted() == [first, second, third])
}

@Test func localDateCanonicalStringPadsSmallYearsWithoutTruncatingLargeYears() throws {
  let small = try #require(LocalDate(year: 1, month: 2, day: 3))
  let common = try #require(LocalDate(year: 2026, month: 11, day: 14))
  let large = try #require(LocalDate(year: Int.max, month: 12, day: 31))

  #expect(small.canonicalString == "0001-02-03")
  #expect(common.canonicalString == "2026-11-14")
  #expect(large.canonicalString == "\(Int.max)-12-31")
}

@Test func localDateDecodingCannotBypassValidation() throws {
  let valid = try #require(LocalDate(year: 2024, month: 2, day: 29))
  let encoded = try JSONEncoder().encode(valid)

  #expect(try JSONDecoder().decode(LocalDate.self, from: encoded) == valid)
  #expect(throws: DecodingError.self) {
    try JSONDecoder().decode(
      LocalDate.self,
      from: Data(#"{"year":2023,"month":2,"day":29}"#.utf8)
    )
  }
}

@Test func timeZoneIDAcceptsOnlyFoundationIdentifiersAndValidatesDecoding() throws {
  let dubai = try #require(TimeZoneID(rawValue: "Asia/Dubai"))

  #expect(dubai.rawValue == "Asia/Dubai")
  #expect(TimeZoneID(rawValue: "Not/A_Real_Zone") == nil)
  #expect(try JSONDecoder().decode(TimeZoneID.self, from: JSONEncoder().encode(dubai)) == dubai)
  #expect(throws: DecodingError.self) {
    try JSONDecoder().decode(TimeZoneID.self, from: Data(#""Not/A_Real_Zone""#.utf8))
  }
}

@Test func localDateProjectsAnInstantInTheExplicitTimeZone() throws {
  let instant = Date(timeIntervalSince1970: 1_783_990_800)
  let dubai = try #require(TimeZoneID(rawValue: "Asia/Dubai"))
  let losAngeles = try #require(TimeZoneID(rawValue: "America/Los_Angeles"))

  #expect(LocalDate(instant: instant, in: dubai) == LocalDate(year: 2026, month: 7, day: 14))
  #expect(
    LocalDate(instant: instant, in: losAngeles) == LocalDate(year: 2026, month: 7, day: 13)
  )
}

@Test func localDateRejectsNonFiniteAndNonCommonEraInstants() throws {
  let utc = try #require(TimeZoneID(rawValue: "UTC"))
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = try #require(TimeZone(identifier: utc.rawValue))
  let beforeCommonEra = try #require(
    calendar.date(
      from: DateComponents(
        era: 0,
        year: 1,
        month: 1,
        day: 1
      )
    )
  )

  #expect(LocalDate(instant: beforeCommonEra, in: utc) == nil)
  #expect(LocalDate(instant: Date(timeIntervalSinceReferenceDate: .infinity), in: utc) == nil)
  #expect(LocalDate(instant: Date(timeIntervalSinceReferenceDate: -.infinity), in: utc) == nil)
  #expect(LocalDate(instant: Date(timeIntervalSinceReferenceDate: .nan), in: utc) == nil)
}

@Test func logOccurrenceKeepsInstantAndLocalDateSemanticsClosedAndDistinct() throws {
  let instant = Date(timeIntervalSince1970: 1_783_972_200)
  let date = try #require(LocalDate(year: 2026, month: 7, day: 14))
  let zone = try #require(TimeZoneID(rawValue: "Asia/Dubai"))
  let exact = LogOccurrence.instant(instant)
  let dateOnly = LogOccurrence.localDate(date, selectedIn: zone)

  #expect(exact != dateOnly)
  #expect(try JSONDecoder().decode(LogOccurrence.self, from: JSONEncoder().encode(exact)) == exact)
  #expect(
    try JSONDecoder().decode(LogOccurrence.self, from: JSONEncoder().encode(dateOnly))
      == dateOnly
  )
}
