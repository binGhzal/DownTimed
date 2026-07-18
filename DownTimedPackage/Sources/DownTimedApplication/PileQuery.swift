import CryptoKit
import DownTimedDomain
import Foundation

public enum PileSort: String, CaseIterable, Hashable, Sendable {
  case manual
  case titleAscending
  case titleDescending
  case progressAscending
  case progressDescending
}

/// Every result-shaping input for a Pile query.
///
/// The initializer canonicalizes unordered and whitespace-equivalent inputs so
/// adapters receive one stable descriptor and cursor fingerprints do not depend
/// on control order in a particular scene.
@frozen
public struct PileQueryDescriptor: Equatable, Hashable, Sendable {
  public static let currentFingerprintVersion = 1

  public let searchText: String?
  public let contentKinds: [ContentKind]
  public let sort: PileSort
  public let fingerprint: PageQueryFingerprint

  public init(
    searchText: String? = nil,
    contentKinds: [ContentKind] = [],
    sort: PileSort = .manual
  ) {
    let normalizedSearchText = Self.normalize(searchText: searchText)
    let normalizedContentKinds = Self.normalize(contentKinds: contentKinds)

    self.searchText = normalizedSearchText
    self.contentKinds = normalizedContentKinds
    self.sort = sort
    fingerprint = Self.makeFingerprint(
      searchText: normalizedSearchText,
      contentKinds: normalizedContentKinds,
      sort: sort
    )
  }

  private static func normalize(searchText: String?) -> String? {
    guard let searchText else { return nil }
    let normalized =
      searchText
      .split(whereSeparator: \Character.isWhitespace)
      .joined(separator: " ")
      .precomposedStringWithCanonicalMapping
    return normalized.isEmpty ? nil : normalized
  }

  private static func normalize(contentKinds: [ContentKind]) -> [ContentKind] {
    let rawValues = Set(contentKinds.map(\.rawValue)).sorted()
    return rawValues.compactMap(ContentKind.init(rawValue:))
  }

  private static func makeFingerprint(
    searchText: String?,
    contentKinds: [ContentKind],
    sort: PileSort
  ) -> PageQueryFingerprint {
    var canonical = Data()
    appendLengthPrefixed(Data("com.bizarreindustries.downtimed.pile-query".utf8), to: &canonical)
    appendUnsignedInteger(UInt64(currentFingerprintVersion), to: &canonical)

    if let searchText {
      canonical.append(1)
      appendLengthPrefixed(Data(searchText.utf8), to: &canonical)
    } else {
      canonical.append(0)
    }

    appendUnsignedInteger(UInt64(contentKinds.count), to: &canonical)
    for kind in contentKinds {
      appendLengthPrefixed(Data(kind.rawValue.utf8), to: &canonical)
    }
    appendLengthPrefixed(Data(sort.rawValue.utf8), to: &canonical)

    let digest = Data(SHA256.hash(data: canonical))
    guard let fingerprint = PageQueryFingerprint(rawValue: digest) else {
      preconditionFailure("SHA-256 must produce a 32-byte query fingerprint.")
    }
    return fingerprint
  }

  private static func appendLengthPrefixed(_ value: Data, to data: inout Data) {
    appendUnsignedInteger(UInt64(value.count), to: &data)
    data.append(value)
  }

  private static func appendUnsignedInteger(_ value: UInt64, to data: inout Data) {
    for shift in stride(from: 56, through: 0, by: -8) {
      data.append(UInt8(truncatingIfNeeded: value >> UInt64(shift)))
    }
  }
}

public struct PileEntryProjection: Identifiable, Equatable, Sendable {
  public let id: PileEntryID
  public let media: MediaSummary
  public let secondaryMetadata: String
  public let placementRevision: Int

  public init?(
    id: PileEntryID,
    media: MediaSummary,
    secondaryMetadata: String,
    placementRevision: Int
  ) {
    guard placementRevision >= 0 else { return nil }
    self.id = id
    self.media = media
    self.secondaryMetadata = secondaryMetadata
    self.placementRevision = placementRevision
  }
}

public struct PilePageSnapshot: Equatable, Sendable {
  public let pileRevision: Int
  public let totalCount: Int
  public let query: PileQueryDescriptor
  public let request: PageRequest
  public let page: Page<PileEntryProjection>

  public var queryFingerprint: PageQueryFingerprint { query.fingerprint }

  public init?(
    pileRevision: Int,
    totalCount: Int,
    query: PileQueryDescriptor,
    request: PageRequest,
    elements: [PileEntryProjection],
    nextCursor: PageCursor?
  ) {
    guard pileRevision >= 0, totalCount >= 0, totalCount >= elements.count else {
      return nil
    }
    guard (try? request.validate(for: query.fingerprint)) != nil else { return nil }
    guard
      nextCursor?.queryFingerprint == nil
        || nextCursor?.queryFingerprint == query.fingerprint
    else {
      return nil
    }
    guard request.cursor == nil || request.cursor != nextCursor else { return nil }
    guard
      let page = Page(
        elements: elements,
        limit: request.limit,
        nextCursor: nextCursor
      )
    else {
      return nil
    }

    self.pileRevision = pileRevision
    self.totalCount = totalCount
    self.query = query
    self.request = request
    self.page = page
  }
}

public protocol PileQuerying: Sendable {
  func pilePage(
    matching query: PileQueryDescriptor,
    request: PageRequest
  ) async throws -> PilePageSnapshot
}
