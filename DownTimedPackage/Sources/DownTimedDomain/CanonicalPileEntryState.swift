/// An opaque ordering token owned by the Pile ranking policy.
///
/// The domain stores this value losslessly so a removed Pile placement can be
/// restored by Undo without guessing at its former position.
public struct PileEntryRankToken: RawRepresentable, Codable, Hashable, Sendable {
  public let rawValue: String

  public init?(rawValue: String) {
    guard !rawValue.isEmpty else { return nil }
    self.rawValue = rawValue
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.singleValueContainer()
    let rawValue = try container.decode(String.self)
    guard let value = Self(rawValue: rawValue) else {
      throw DecodingError.dataCorruptedError(
        in: container,
        debugDescription: "A Pile-entry rank token must not be empty."
      )
    }
    self = value
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.singleValueContainer()
    try container.encode(rawValue)
  }
}

/// The invariant-bearing state for one canonical Pile placement.
public struct CanonicalPileEntryState: Codable, Hashable, Sendable {
  public static let codingVersion = 1

  public let id: PileEntryID
  public let itemID: LibraryItemID
  public let manualRank: PileEntryRankToken
  public let revision: Int

  private enum CodingKeys: String, CodingKey {
    case version
    case id
    case itemID
    case manualRank
    case revision
  }

  public init?(
    id: PileEntryID,
    itemID: LibraryItemID,
    manualRank: PileEntryRankToken,
    revision: Int
  ) {
    guard revision >= 0 else { return nil }
    self.id = id
    self.itemID = itemID
    self.manualRank = manualRank
    self.revision = revision
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    let version = try container.decode(Int.self, forKey: .version)
    guard version == Self.codingVersion else {
      throw DecodingError.dataCorruptedError(
        forKey: .version,
        in: container,
        debugDescription: "Unsupported canonical Pile-entry state version: \(version)."
      )
    }

    let id = try container.decode(PileEntryID.self, forKey: .id)
    let itemID = try container.decode(LibraryItemID.self, forKey: .itemID)
    let manualRank = try container.decode(PileEntryRankToken.self, forKey: .manualRank)
    let revision = try container.decode(Int.self, forKey: .revision)
    guard
      let value = Self(
        id: id,
        itemID: itemID,
        manualRank: manualRank,
        revision: revision
      )
    else {
      throw DecodingError.dataCorruptedError(
        forKey: .revision,
        in: container,
        debugDescription: "A canonical Pile-entry revision must be nonnegative."
      )
    }
    self = value
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(Self.codingVersion, forKey: .version)
    try container.encode(id, forKey: .id)
    try container.encode(itemID, forKey: .itemID)
    try container.encode(manualRank, forKey: .manualRank)
    try container.encode(revision, forKey: .revision)
  }
}
