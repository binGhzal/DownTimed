import Foundation

/// A bounded page size for local projection queries.
///
/// Keeping the upper bound in the application layer prevents every adapter and
/// UI caller from inventing a different interpretation of an acceptable page.
@frozen
public struct PageLimit: RawRepresentable, Hashable, Sendable {
  public static let minimum = 1
  public static let maximum = 200

  public let rawValue: Int

  public init?(rawValue: Int) {
    guard (Self.minimum...Self.maximum).contains(rawValue) else { return nil }
    self.rawValue = rawValue
  }
}

/// The digest of every query dimension that can change page membership or
/// ordering. A cursor is valid only for the exact fingerprint that created it.
@frozen
public struct PageQueryFingerprint: RawRepresentable, Hashable, Sendable {
  public static let byteCount = 32

  public let rawValue: Data

  public init?(rawValue: Data) {
    guard rawValue.count == Self.byteCount else { return nil }
    self.rawValue = rawValue
  }
}

/// An adapter-owned keyset boundary bound to one deterministic query.
///
/// The opaque value is intentionally not interpreted by application or UI
/// code. It is bounded so an untrusted or corrupt cursor cannot become an
/// unbounded allocation at the query boundary.
@frozen
public struct PageCursor: Hashable, Sendable {
  public static let maximumOpaqueValueByteCount = 1_024

  public let queryFingerprint: PageQueryFingerprint
  public let opaqueValue: Data

  public init?(
    queryFingerprint: PageQueryFingerprint,
    opaqueValue: Data
  ) {
    guard !opaqueValue.isEmpty,
      opaqueValue.count <= Self.maximumOpaqueValueByteCount
    else {
      return nil
    }

    self.queryFingerprint = queryFingerprint
    self.opaqueValue = opaqueValue
  }
}

public enum PageCursorValidationError: Error, Equatable, Sendable {
  case staleCursor(
    expectedQueryFingerprint: PageQueryFingerprint,
    cursorQueryFingerprint: PageQueryFingerprint
  )
}

@frozen
public struct PageRequest: Hashable, Sendable {
  public let limit: PageLimit
  public let cursor: PageCursor?

  public init(
    limit: PageLimit,
    cursor: PageCursor? = nil
  ) {
    self.limit = limit
    self.cursor = cursor
  }

  public func validate(
    for queryFingerprint: PageQueryFingerprint
  ) throws(PageCursorValidationError) {
    guard let cursor else { return }
    guard cursor.queryFingerprint == queryFingerprint else {
      throw .staleCursor(
        expectedQueryFingerprint: queryFingerprint,
        cursorQueryFingerprint: cursor.queryFingerprint
      )
    }
  }
}

/// One bounded page of a projection. Total-result metadata belongs to the
/// feature-specific snapshot rather than this generic transport value.
@frozen
public struct Page<Element: Sendable>: Sendable {
  public let elements: [Element]
  public let limit: PageLimit
  public let nextCursor: PageCursor?

  public init?(
    elements: [Element],
    limit: PageLimit,
    nextCursor: PageCursor?
  ) {
    guard elements.count <= limit.rawValue else { return nil }
    guard nextCursor == nil || !elements.isEmpty else { return nil }

    self.elements = elements
    self.limit = limit
    self.nextCursor = nextCursor
  }
}

extension Page: Equatable where Element: Equatable {}

