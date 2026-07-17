import DownTimedDomain
import Foundation
import Testing

@Test func canonicalPileEntryPreservesAnOpaqueRankAndNonnegativeRevision() throws {
  let rank = try #require(PileEntryRankToken(rawValue: "  pile|0001  "))
  let state = try #require(
    CanonicalPileEntryState(
      id: pileEntryID(1),
      itemID: libraryItemID(1),
      manualRank: rank,
      revision: 3
    )
  )

  #expect(state.manualRank.rawValue == "  pile|0001  ")
  #expect(state.revision == 3)
  #expect(
    CanonicalPileEntryState(
      id: pileEntryID(1),
      itemID: libraryItemID(1),
      manualRank: rank,
      revision: -1
    ) == nil
  )
}

@Test func canonicalPileEntryStateHasAValidatedDurableEncoding() throws {
  let rank = try #require(PileEntryRankToken(rawValue: "pile:0002"))
  let state = try #require(
    CanonicalPileEntryState(
      id: pileEntryID(2),
      itemID: libraryItemID(2),
      manualRank: rank,
      revision: 7
    )
  )

  let encoded = try JSONEncoder().encode(state)
  #expect(try JSONDecoder().decode(CanonicalPileEntryState.self, from: encoded) == state)

  var object = try #require(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
  object["version"] = 99
  let futureVersion = try JSONSerialization.data(withJSONObject: object)
  #expect(throws: DecodingError.self) {
    try JSONDecoder().decode(CanonicalPileEntryState.self, from: futureVersion)
  }
}

private func pileEntryID(_ value: Int) -> PileEntryID {
  PileEntryID(rawValue: deterministicPileStateUUID(value))
}

private func libraryItemID(_ value: Int) -> LibraryItemID {
  LibraryItemID(rawValue: deterministicPileStateUUID(value + 100))
}

private func deterministicPileStateUUID(_ value: Int) -> UUID {
  guard
    let uuid = UUID(
      uuidString: String(format: "00000000-0000-0000-0001-%012d", value)
    )
  else {
    preconditionFailure("The deterministic Pile state UUID must be valid.")
  }
  return uuid
}
