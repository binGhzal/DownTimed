/// Completion belongs to one canonical manual list placement. It is independent
/// of the item's tracking lifecycle and of whether this placement is hidden.
public enum ListEntryCompletion: String, Codable, CaseIterable, Hashable, Sendable {
  case active
  case completed
}

/// Visibility belongs to one canonical manual list placement. Hidden entries
/// retain their completion value and remain recoverable.
public enum ListEntryVisibility: String, Codable, CaseIterable, Hashable, Sendable {
  case visible
  case hidden
}

/// An uninterpreted ordering token owned by the list-ranking policy.
///
/// The domain preserves this value byte-for-byte and deliberately does not
/// infer ordering, trim whitespace, or expose a rank-generation algorithm.
public struct ListEntryRankToken: RawRepresentable, Codable, Hashable, Sendable {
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
        debugDescription: "A list-entry rank token must not be empty."
      )
    }
    self = value
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.singleValueContainer()
    try container.encode(rawValue)
  }
}

/// The invariant-bearing current value for a canonical Todo or Collection
/// placement.
///
/// This intentionally coexists with the early `ListEntryPlacementState` model
/// while callers migrate from its conflated state enum.
public struct CanonicalListEntryState: Codable, Hashable, Sendable {
  public static let codingVersion = 1

  public let id: ListEntryID
  public let listID: ListID
  public let itemID: LibraryItemID
  public let completion: ListEntryCompletion
  public let visibility: ListEntryVisibility
  public let manualRank: ListEntryRankToken
  public let revision: Int

  private enum CodingKeys: String, CodingKey {
    case version
    case id
    case listID
    case itemID
    case completion
    case visibility
    case manualRank
    case revision
  }

  public init?(
    id: ListEntryID,
    listID: ListID,
    itemID: LibraryItemID,
    completion: ListEntryCompletion,
    visibility: ListEntryVisibility,
    manualRank: ListEntryRankToken,
    revision: Int
  ) {
    guard revision >= 0 else { return nil }
    self.id = id
    self.listID = listID
    self.itemID = itemID
    self.completion = completion
    self.visibility = visibility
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
        debugDescription: "Unsupported canonical list-entry state version: \(version)."
      )
    }

    let id = try container.decode(ListEntryID.self, forKey: .id)
    let listID = try container.decode(ListID.self, forKey: .listID)
    let itemID = try container.decode(LibraryItemID.self, forKey: .itemID)
    let completion = try container.decode(ListEntryCompletion.self, forKey: .completion)
    let visibility = try container.decode(ListEntryVisibility.self, forKey: .visibility)
    let manualRank = try container.decode(ListEntryRankToken.self, forKey: .manualRank)
    let revision = try container.decode(Int.self, forKey: .revision)

    guard
      let value = Self(
        id: id,
        listID: listID,
        itemID: itemID,
        completion: completion,
        visibility: visibility,
        manualRank: manualRank,
        revision: revision
      )
    else {
      throw DecodingError.dataCorruptedError(
        forKey: .revision,
        in: container,
        debugDescription: "A canonical list-entry revision must be nonnegative."
      )
    }
    self = value
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(Self.codingVersion, forKey: .version)
    try container.encode(id, forKey: .id)
    try container.encode(listID, forKey: .listID)
    try container.encode(itemID, forKey: .itemID)
    try container.encode(completion, forKey: .completion)
    try container.encode(visibility, forKey: .visibility)
    try container.encode(manualRank, forKey: .manualRank)
    try container.encode(revision, forKey: .revision)
  }
}
