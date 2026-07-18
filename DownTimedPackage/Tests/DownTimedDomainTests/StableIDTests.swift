import Foundation
import Testing

@testable import DownTimedDomain

@Test func typedIdentifierRoundTripsWithoutLosingIdentity() throws {
  let raw = UUID(uuidString: "00000000-0000-0000-0000-000000000101")!
  let original = LibraryItemID(rawValue: raw)
  let data = try JSONEncoder().encode(original)
  #expect(try JSONDecoder().decode(LibraryItemID.self, from: data) == original)
}

@Test func captureChildIdentifiersRemainStronglyTypedAndCodable() throws {
  let pileRaw = UUID(uuidString: "00000000-0000-0000-0000-000000000102")!
  let listEntryRaw = UUID(uuidString: "00000000-0000-0000-0000-000000000103")!
  let reviewRaw = UUID(uuidString: "00000000-0000-0000-0000-000000000104")!

  let pileEntryID = PileEntryID(rawValue: pileRaw)
  let listEntryID = ListEntryID(rawValue: listEntryRaw)
  let reviewID = CaptureReviewID(rawValue: reviewRaw)

  #expect(
    try JSONDecoder().decode(PileEntryID.self, from: JSONEncoder().encode(pileEntryID))
      == pileEntryID
  )
  #expect(
    try JSONDecoder().decode(ListEntryID.self, from: JSONEncoder().encode(listEntryID))
      == listEntryID
  )
  #expect(
    try JSONDecoder().decode(CaptureReviewID.self, from: JSONEncoder().encode(reviewID))
      == reviewID
  )
}

@Test func listGroupIdentifierRemainsStronglyTypedAndCodable() throws {
  let raw = UUID(uuidString: "00000000-0000-0000-0000-000000000105")!
  let original = ListGroupID(rawValue: raw)

  #expect(
    try JSONDecoder().decode(ListGroupID.self, from: JSONEncoder().encode(original)) == original)
}
