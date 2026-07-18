import DownTimedApplication
import DownTimedDomain
import Foundation

public enum InMemoryPileQueryServiceError: Error, Equatable, Sendable {
  case malformedCursor
  case cursorPileRevisionMismatch(expected: Int, cursor: Int)
  case cursorBoundaryNotFound(PileEntryID)
  case corruptSnapshot
}

/// An immutable reference adapter for exercising the Pile query contract.
///
/// Its canonical input order is the manual Pile order. Cursor payloads contain
/// the last emitted stable entry identity, never a numeric offset, and are
/// fenced by both the public query fingerprint and the Pile revision.
public struct InMemoryPileQueryService: PileQuerying, Sendable {
  private struct CursorPayload: Codable, Sendable {
    static let currentVersion = 1

    let version: Int
    let pileRevision: Int
    let boundaryEntryID: PileEntryID
  }

  private static let comparisonLocale = Locale(identifier: "en_US_POSIX")

  private let entries: [PileEntryProjection]
  private let pileRevision: Int

  public init?(
    entries: [PileEntryProjection],
    pileRevision: Int
  ) {
    guard pileRevision >= 0 else { return nil }
    guard Set(entries.map(\.id)).count == entries.count else { return nil }
    guard Set(entries.map(\.media.itemID)).count == entries.count else { return nil }
    guard
      entries.allSatisfy({ entry in
        guard let progress = entry.media.progressFraction else { return true }
        return progress.isFinite && (0...1).contains(progress)
      })
    else {
      return nil
    }

    self.entries = entries
    self.pileRevision = pileRevision
  }

  public func pilePage(
    matching query: PileQueryDescriptor,
    request: PageRequest
  ) async throws -> PilePageSnapshot {
    try request.validate(for: query.fingerprint)

    let orderedEntries = projectedEntries(matching: query)
    let startIndex = try pageStartIndex(
      in: orderedEntries,
      cursor: request.cursor
    )
    let endIndex = min(startIndex + request.limit.rawValue, orderedEntries.count)
    let pageEntries = Array(orderedEntries[startIndex..<endIndex])

    let nextCursor: PageCursor?
    if endIndex < orderedEntries.count, let boundary = pageEntries.last {
      nextCursor = try makeCursor(
        boundaryEntryID: boundary.id,
        queryFingerprint: query.fingerprint
      )
    } else {
      nextCursor = nil
    }

    guard
      let snapshot = PilePageSnapshot(
        pileRevision: pileRevision,
        totalCount: orderedEntries.count,
        query: query,
        request: request,
        elements: pageEntries,
        nextCursor: nextCursor
      )
    else {
      throw InMemoryPileQueryServiceError.corruptSnapshot
    }
    return snapshot
  }

  private func projectedEntries(
    matching query: PileQueryDescriptor
  ) -> [PileEntryProjection] {
    let searchTokens = Self.searchTokens(query.searchText)
    let filtered = entries.filter { entry in
      let matchesKind =
        query.contentKinds.isEmpty
        || query.contentKinds.contains(entry.media.kind)
      guard matchesKind else { return false }
      guard !searchTokens.isEmpty else { return true }

      let searchableText = Self.folded(
        [
          entry.media.title,
          entry.media.subtitle,
          entry.secondaryMetadata,
        ].joined(separator: " ")
      )
      return searchTokens.allSatisfy(searchableText.contains)
    }

    guard query.sort != .manual else { return filtered }
    return filtered.sorted { left, right in
      Self.isOrderedBefore(left, right, using: query.sort)
    }
  }

  private func pageStartIndex(
    in orderedEntries: [PileEntryProjection],
    cursor: PageCursor?
  ) throws -> Int {
    guard let cursor else { return orderedEntries.startIndex }

    let payload: CursorPayload
    do {
      payload = try JSONDecoder().decode(CursorPayload.self, from: cursor.opaqueValue)
    } catch {
      throw InMemoryPileQueryServiceError.malformedCursor
    }
    guard payload.version == CursorPayload.currentVersion, payload.pileRevision >= 0 else {
      throw InMemoryPileQueryServiceError.malformedCursor
    }
    guard payload.pileRevision == pileRevision else {
      throw InMemoryPileQueryServiceError.cursorPileRevisionMismatch(
        expected: pileRevision,
        cursor: payload.pileRevision
      )
    }
    guard
      let boundaryIndex = orderedEntries.firstIndex(where: {
        $0.id == payload.boundaryEntryID
      })
    else {
      throw InMemoryPileQueryServiceError.cursorBoundaryNotFound(payload.boundaryEntryID)
    }
    return orderedEntries.index(after: boundaryIndex)
  }

  private func makeCursor(
    boundaryEntryID: PileEntryID,
    queryFingerprint: PageQueryFingerprint
  ) throws -> PageCursor {
    let payload = CursorPayload(
      version: CursorPayload.currentVersion,
      pileRevision: pileRevision,
      boundaryEntryID: boundaryEntryID
    )
    let opaqueValue = try JSONEncoder().encode(payload)
    guard
      let cursor = PageCursor(
        queryFingerprint: queryFingerprint,
        opaqueValue: opaqueValue
      )
    else {
      throw InMemoryPileQueryServiceError.corruptSnapshot
    }
    return cursor
  }

  private static func searchTokens(_ searchText: String?) -> [String] {
    guard let searchText else { return [] }
    return folded(searchText)
      .split(whereSeparator: \.isWhitespace)
      .map(String.init)
  }

  private static func folded(_ value: String) -> String {
    value.folding(
      options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
      locale: comparisonLocale
    )
  }

  private static func isOrderedBefore(
    _ left: PileEntryProjection,
    _ right: PileEntryProjection,
    using sort: PileSort
  ) -> Bool {
    switch sort {
    case .manual:
      return stableIdentityIsBefore(left.id, right.id)

    case .titleAscending, .titleDescending:
      let titleOrder = folded(left.media.title).compare(
        folded(right.media.title),
        options: [],
        range: nil,
        locale: comparisonLocale
      )
      if titleOrder != .orderedSame {
        return sort == .titleAscending
          ? titleOrder == .orderedAscending
          : titleOrder == .orderedDescending
      }

    case .progressAscending, .progressDescending:
      switch (left.media.progressFraction, right.media.progressFraction) {
      case (.some(let leftProgress), .some(let rightProgress)):
        if leftProgress != rightProgress {
          return sort == .progressAscending
            ? leftProgress < rightProgress
            : leftProgress > rightProgress
        }
      case (.some, .none):
        return true
      case (.none, .some):
        return false
      case (.none, .none):
        break
      }
    }

    return stableIdentityIsBefore(left.id, right.id)
  }

  private static func stableIdentityIsBefore(
    _ left: PileEntryID,
    _ right: PileEntryID
  ) -> Bool {
    left.rawValue.uuidString < right.rawValue.uuidString
  }
}
