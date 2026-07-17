import Foundation

public struct ManualCaptureTitle: RawRepresentable, Codable, Hashable, Sendable {
  public let rawValue: String

  public init?(rawValue: String) {
    let normalized = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !normalized.isEmpty else { return nil }
    self.rawValue = normalized
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.singleValueContainer()
    let rawValue = try container.decode(String.self)
    guard let value = Self(rawValue: rawValue) else {
      throw DecodingError.dataCorruptedError(
        in: container,
        debugDescription: "A manual capture title must contain non-whitespace text."
      )
    }
    self = value
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.singleValueContainer()
    try container.encode(rawValue)
  }
}

public struct CaptureDistinctInstanceReason: RawRepresentable, Codable, Hashable, Sendable {
  public let rawValue: String

  public init?(rawValue: String) {
    let normalized = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !normalized.isEmpty else { return nil }
    self.rawValue = normalized
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.singleValueContainer()
    let rawValue = try container.decode(String.self)
    guard let value = Self(rawValue: rawValue) else {
      throw DecodingError.dataCorruptedError(
        in: container,
        debugDescription: "A distinct capture must include a non-whitespace reason."
      )
    }
    self = value
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.singleValueContainer()
    try container.encode(rawValue)
  }
}

public enum DowntimeListKind: String, Codable, CaseIterable, Sendable {
  case todo
  case collection
  case smart

  public var acceptsExplicitPlacement: Bool {
    switch self {
    case .todo, .collection:
      true
    case .smart:
      false
    }
  }
}

public struct CaptureListPlacement: Codable, Hashable, Sendable {
  public let listID: ListID
  public let entryID: ListEntryID
  public let expectedListRevision: Int

  private enum CodingKeys: String, CodingKey {
    case listID
    case entryID
    case expectedListRevision
  }

  public init?(
    listID: ListID,
    entryID: ListEntryID,
    expectedListRevision: Int
  ) {
    guard expectedListRevision >= 0 else { return nil }
    self.listID = listID
    self.entryID = entryID
    self.expectedListRevision = expectedListRevision
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    let listID = try container.decode(ListID.self, forKey: .listID)
    let entryID = try container.decode(ListEntryID.self, forKey: .entryID)
    let expectedListRevision = try container.decode(Int.self, forKey: .expectedListRevision)
    guard
      let value = Self(
        listID: listID,
        entryID: entryID,
        expectedListRevision: expectedListRevision
      )
    else {
      throw DecodingError.dataCorruptedError(
        forKey: .expectedListRevision,
        in: container,
        debugDescription: "A capture list revision must be nonnegative."
      )
    }
    self = value
  }
}

public enum CapturePlacement: Codable, Hashable, Sendable {
  case pile(entryID: PileEntryID)
  case list(CaptureListPlacement)
  case none

  public var pileEntryID: PileEntryID? {
    guard case .pile(let entryID) = self else { return nil }
    return entryID
  }

  public var listID: ListID? {
    guard case .list(let placement) = self else { return nil }
    return placement.listID
  }

  public var listEntryID: ListEntryID? {
    guard case .list(let placement) = self else { return nil }
    return placement.entryID
  }

  public var expectedListRevision: Int? {
    guard case .list(let placement) = self else { return nil }
    return placement.expectedListRevision
  }
}

public enum CapturePostAction: Codable, Hashable, Sendable {
  case none
  case startJustEnjoying(sessionID: TrackingSessionID, effectiveAt: Date)
  case quickLog(logEventID: LogEventID, occurrence: LogOccurrence)

  public var sessionID: TrackingSessionID? {
    guard case .startJustEnjoying(let sessionID, _) = self else { return nil }
    return sessionID
  }

  public var logEventID: LogEventID? {
    guard case .quickLog(let logEventID, _) = self else { return nil }
    return logEventID
  }
}
