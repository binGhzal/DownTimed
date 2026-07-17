import Foundation

public struct LocalDate: Codable, Hashable, Comparable, Sendable {
  public let year: Int
  public let month: Int
  public let day: Int

  public init?(year: Int, month: Int, day: Int) {
    guard year > 0, (1...12).contains(month) else { return nil }
    let maximumDay: Int
    switch month {
    case 2:
      maximumDay = Self.isLeapYear(year) ? 29 : 28
    case 4, 6, 9, 11:
      maximumDay = 30
    default:
      maximumDay = 31
    }
    guard (1...maximumDay).contains(day) else { return nil }
    self.year = year
    self.month = month
    self.day = day
  }

  public init?(instant: Date, in timeZone: TimeZoneID) {
    guard instant.timeIntervalSinceReferenceDate.isFinite else { return nil }
    var calendar = Calendar(identifier: .gregorian)
    calendar.locale = Locale(identifier: "en_US_POSIX")
    calendar.timeZone = timeZone.foundationTimeZone
    let components = calendar.dateComponents([.era, .year, .month, .day], from: instant)
    guard components.era == 1,
      let year = components.year,
      let month = components.month,
      let day = components.day
    else {
      return nil
    }
    self.init(year: year, month: month, day: day)
  }

  public static func < (lhs: Self, rhs: Self) -> Bool {
    if lhs.year != rhs.year { return lhs.year < rhs.year }
    if lhs.month != rhs.month { return lhs.month < rhs.month }
    return lhs.day < rhs.day
  }

  /// A locale-independent representation with a minimum four-digit year.
  public var canonicalString: String {
    let yearDigits = String(year)
    let paddedYear = String(repeating: "0", count: max(0, 4 - yearDigits.count)) + yearDigits
    let paddedMonth = month < 10 ? "0\(month)" : String(month)
    let paddedDay = day < 10 ? "0\(day)" : String(day)
    return "\(paddedYear)-\(paddedMonth)-\(paddedDay)"
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    let year = try container.decode(Int.self, forKey: .year)
    let month = try container.decode(Int.self, forKey: .month)
    let day = try container.decode(Int.self, forKey: .day)
    guard let value = Self(year: year, month: month, day: day) else {
      throw DecodingError.dataCorruptedError(
        forKey: .day,
        in: container,
        debugDescription: "Invalid proleptic-Gregorian local date"
      )
    }
    self = value
  }

  private static func isLeapYear(_ year: Int) -> Bool {
    year.isMultiple(of: 4) && (!year.isMultiple(of: 100) || year.isMultiple(of: 400))
  }
}

public struct TimeZoneID: RawRepresentable, Codable, Hashable, Sendable {
  public let rawValue: String

  public init?(rawValue: String) {
    guard TimeZone(identifier: rawValue) != nil else { return nil }
    self.rawValue = rawValue
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.singleValueContainer()
    let rawValue = try container.decode(String.self)
    guard let value = Self(rawValue: rawValue) else {
      throw DecodingError.dataCorruptedError(
        in: container,
        debugDescription: "Unknown time zone identifier"
      )
    }
    self = value
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.singleValueContainer()
    try container.encode(rawValue)
  }

  fileprivate var foundationTimeZone: TimeZone {
    guard let timeZone = TimeZone(identifier: rawValue) else {
      preconditionFailure("TimeZoneID invariant violated")
    }
    return timeZone
  }
}

public enum LogOccurrence: Codable, Hashable, Sendable {
  case instant(Date)
  case localDate(LocalDate, selectedIn: TimeZoneID)
}
