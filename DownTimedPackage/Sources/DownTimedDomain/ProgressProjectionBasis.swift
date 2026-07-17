import Foundation

@frozen
public struct ProgressProjectionDigest: RawRepresentable, Codable, Hashable, Sendable {
  public let rawValue: Data

  private enum CodingKeys: String, CodingKey {
    case rawValue
  }

  public init?(rawValue: Data) {
    guard rawValue.count == 32 else { return nil }
    self.rawValue = rawValue
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    let rawValue = try container.decode(Data.self, forKey: .rawValue)
    guard let digest = Self(rawValue: rawValue) else {
      throw DecodingError.dataCorruptedError(
        forKey: .rawValue,
        in: container,
        debugDescription: "A progress projection digest must contain exactly 32 bytes."
      )
    }
    self = digest
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(rawValue, forKey: .rawValue)
  }

  public static let emptyV1 = ProgressProjectionDigest(
    rawValue: Data([
      0xB5, 0x07, 0xED, 0x3E, 0x2F, 0xF8, 0xBA, 0xF0,
      0x14, 0x2F, 0xB2, 0x55, 0x91, 0xBB, 0xFB, 0xEF,
      0xB9, 0x2E, 0x02, 0x15, 0xB8, 0xD7, 0x90, 0x4D,
      0x31, 0xAA, 0x85, 0x86, 0x2D, 0xC6, 0x8E, 0xA9,
    ]))!
}

@frozen
public struct ProgressProjectionBasis: Codable, Equatable, Sendable {
  public let revision: Int
  public let digest: ProgressProjectionDigest

  public init(revision: Int, digest: ProgressProjectionDigest) {
    self.revision = revision
    self.digest = digest
  }

  public static let emptyV1 = ProgressProjectionBasis(
    revision: 0,
    digest: .emptyV1
  )
}
