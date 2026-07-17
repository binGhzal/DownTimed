import DownTimedDomain
import Foundation
import Testing

@Test func canonicalListEntryKeepsCompletionAndVisibilityOrthogonal() throws {
  let ids = listEntryFixtureIDs()
  let rank = try #require(ListEntryRankToken(rawValue: "entry:0001"))

  for completion in ListEntryCompletion.allCases {
    for visibility in ListEntryVisibility.allCases {
      let entry = try #require(
        CanonicalListEntryState(
          id: ids.entry,
          listID: ids.list,
          itemID: ids.item,
          completion: completion,
          visibility: visibility,
          manualRank: rank,
          revision: 0
        )
      )

      #expect(entry.completion == completion)
      #expect(entry.visibility == visibility)
    }
  }
}

@Test func canonicalListEntryRequiresANonnegativeRevision() throws {
  let ids = listEntryFixtureIDs()
  let rank = try #require(ListEntryRankToken(rawValue: "entry:0001"))

  #expect(
    CanonicalListEntryState(
      id: ids.entry,
      listID: ids.list,
      itemID: ids.item,
      completion: .active,
      visibility: .visible,
      manualRank: rank,
      revision: -1
    ) == nil
  )

  #expect(
    CanonicalListEntryState(
      id: ids.entry,
      listID: ids.list,
      itemID: ids.item,
      completion: .active,
      visibility: .visible,
      manualRank: rank,
      revision: 0
    )?.revision == 0
  )
}

@Test func listEntryRankTokenIsNonemptyOpaqueAndLossless() throws {
  #expect(ListEntryRankToken(rawValue: "") == nil)

  let opaqueValue = "  rank|A/01  "
  let rank = try #require(ListEntryRankToken(rawValue: opaqueValue))
  #expect(rank.rawValue == opaqueValue)

  let data = try JSONEncoder().encode(rank)
  #expect(try JSONDecoder().decode(ListEntryRankToken.self, from: data) == rank)

  #expect(throws: DecodingError.self) {
    try JSONDecoder().decode(ListEntryRankToken.self, from: Data(#""""#.utf8))
  }
}

@Test func canonicalListEntryCodableRoundTripsItsVersionedState() throws {
  let ids = listEntryFixtureIDs()
  let rank = try #require(ListEntryRankToken(rawValue: "entry:0042"))
  let entry = try #require(
    CanonicalListEntryState(
      id: ids.entry,
      listID: ids.list,
      itemID: ids.item,
      completion: .completed,
      visibility: .hidden,
      manualRank: rank,
      revision: 7
    )
  )

  let encoded = try JSONEncoder().encode(entry)
  let object = try #require(
    JSONSerialization.jsonObject(with: encoded) as? [String: Any]
  )
  #expect(object["version"] as? Int == CanonicalListEntryState.codingVersion)
  #expect(try JSONDecoder().decode(CanonicalListEntryState.self, from: encoded) == entry)
}

@Test func canonicalListEntryDecodingRejectsUnsupportedOrInvalidState() throws {
  let ids = listEntryFixtureIDs()
  let rank = try #require(ListEntryRankToken(rawValue: "entry:0001"))
  let valid = try #require(
    CanonicalListEntryState(
      id: ids.entry,
      listID: ids.list,
      itemID: ids.item,
      completion: .active,
      visibility: .visible,
      manualRank: rank,
      revision: 0
    )
  )
  let encoded = try JSONEncoder().encode(valid)

  #expect(throws: DecodingError.self) {
    try decodeListEntry(encoded, replacing: "version", with: 2)
  }
  #expect(throws: DecodingError.self) {
    try decodeListEntry(encoded, replacing: "revision", with: -1)
  }
  #expect(throws: DecodingError.self) {
    try decodeListEntry(encoded, replacing: "manualRank", with: "")
  }
  #expect(throws: DecodingError.self) {
    try decodeListEntry(encoded, replacing: "completion", with: "future-state")
  }
}

private func listEntryFixtureIDs() -> (
  entry: ListEntryID,
  list: ListID,
  item: LibraryItemID
) {
  (
    ListEntryID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000201")!
    ),
    ListID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000202")!
    ),
    LibraryItemID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000203")!
    )
  )
}

private func decodeListEntry(
  _ encoded: Data,
  replacing key: String,
  with replacement: Any
) throws -> CanonicalListEntryState {
  var object = try #require(
    JSONSerialization.jsonObject(with: encoded) as? [String: Any]
  )
  object[key] = replacement
  let mutated = try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
  return try JSONDecoder().decode(CanonicalListEntryState.self, from: mutated)
}
