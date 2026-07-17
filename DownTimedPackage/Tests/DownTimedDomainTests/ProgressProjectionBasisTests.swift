import DownTimedDomain
import Foundation
import Testing

@Test func progressProjectionDigestRequiresExactlyThirtyTwoBytes() {
  #expect(ProgressProjectionDigest(rawValue: Data(repeating: 0, count: 31)) == nil)
  #expect(ProgressProjectionDigest(rawValue: Data(repeating: 0, count: 33)) == nil)
  #expect(ProgressProjectionDigest(rawValue: Data(repeating: 0, count: 32)) != nil)
}

@Test func emptyProgressBasisUsesTheLockedVersionOneDigestVector() {
  let expected = Data([
    0xB5, 0x07, 0xED, 0x3E, 0x2F, 0xF8, 0xBA, 0xF0,
    0x14, 0x2F, 0xB2, 0x55, 0x91, 0xBB, 0xFB, 0xEF,
    0xB9, 0x2E, 0x02, 0x15, 0xB8, 0xD7, 0x90, 0x4D,
    0x31, 0xAA, 0x85, 0x86, 0x2D, 0xC6, 0x8E, 0xA9,
  ])

  #expect(ProgressProjectionDigest.emptyV1.rawValue == expected)
  #expect(ProgressProjectionBasis.emptyV1.revision == 0)
  #expect(ProgressProjectionBasis.emptyV1.digest == .emptyV1)
}

@Test func progressProjectionDigestCodableRoundTripsOnlyCanonicalWidth() throws {
  let encoded = try JSONEncoder().encode(ProgressProjectionDigest.emptyV1)
  #expect(
    try JSONDecoder().decode(ProgressProjectionDigest.self, from: encoded) == .emptyV1
  )

  let undersized = Data(#"{"rawValue":"AA=="}"#.utf8)
  #expect(throws: DecodingError.self) {
    try JSONDecoder().decode(ProgressProjectionDigest.self, from: undersized)
  }
}
