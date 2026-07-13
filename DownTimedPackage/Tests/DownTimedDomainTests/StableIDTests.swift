import Foundation
import Testing
@testable import DownTimedDomain

@Test func typedIdentifierRoundTripsWithoutLosingIdentity() throws {
  let raw = UUID(uuidString: "00000000-0000-0000-0000-000000000101")!
  let original = LibraryItemID(rawValue: raw)
  let data = try JSONEncoder().encode(original)
  #expect(try JSONDecoder().decode(LibraryItemID.self, from: data) == original)
}
