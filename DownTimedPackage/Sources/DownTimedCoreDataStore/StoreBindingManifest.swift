import Foundation

public struct StoreGeneration: RawRepresentable, Codable, Hashable, Comparable, Sendable {
  public let rawValue: Int

  public init(_ rawValue: Int) {
    precondition(rawValue > 0, "A store generation must be positive.")
    self.rawValue = rawValue
  }

  public init?(rawValue: Int) {
    guard rawValue > 0 else { return nil }
    self.rawValue = rawValue
  }

  public static func < (lhs: Self, rhs: Self) -> Bool {
    lhs.rawValue < rhs.rawValue
  }

  public func storeURL(in directory: URL) -> URL {
    directory.appending(path: "generation-\(rawValue).sqlite")
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.singleValueContainer()
    let rawValue = try container.decode(Int.self)
    guard let value = Self(rawValue: rawValue) else {
      throw DecodingError.dataCorruptedError(
        in: container,
        debugDescription: "A store generation must be positive."
      )
    }
    self = value
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.singleValueContainer()
    try container.encode(rawValue)
  }
}

struct StoreBindingManifest: Codable, Equatable, Sendable {
  static let currentFormatVersion = 1

  let formatVersion: Int
  let activeGeneration: StoreGeneration
  let recoveryGeneration: StoreGeneration?

  init(
    activeGeneration: StoreGeneration,
    recoveryGeneration: StoreGeneration?
  ) {
    precondition(
      recoveryGeneration != activeGeneration,
      "The active and recovery generations must be distinct."
    )
    formatVersion = Self.currentFormatVersion
    self.activeGeneration = activeGeneration
    self.recoveryGeneration = recoveryGeneration
  }

  private enum CodingKeys: String, CodingKey {
    case formatVersion
    case activeGeneration
    case recoveryGeneration
  }

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    let formatVersion = try container.decode(Int.self, forKey: .formatVersion)
    let activeGeneration = try container.decode(
      StoreGeneration.self,
      forKey: .activeGeneration
    )
    let recoveryGeneration = try container.decodeIfPresent(
      StoreGeneration.self,
      forKey: .recoveryGeneration
    )
    guard formatVersion == Self.currentFormatVersion else {
      throw DecodingError.dataCorruptedError(
        forKey: .formatVersion,
        in: container,
        debugDescription: "Unsupported store-binding manifest format."
      )
    }
    guard recoveryGeneration != activeGeneration else {
      throw DecodingError.dataCorruptedError(
        forKey: .recoveryGeneration,
        in: container,
        debugDescription: "The active and recovery generations must be distinct."
      )
    }
    self.formatVersion = formatVersion
    self.activeGeneration = activeGeneration
    self.recoveryGeneration = recoveryGeneration
  }
}

enum StoreBindingManifestError: Error, Equatable, Sendable {
  case missing
  case corrupt
  case permissionDenied
  case temporarilyUnavailable
  case unreadable
  case unwritable
}

struct StoreBindingManifestStore: Sendable {
  static let fileName = "store-binding.json"
  private static let maximumPayloadByteCount = 64 * 1_024

  let url: URL
  private let durability: DurableControlFileDurability

  init(
    directory: URL,
    durability: DurableControlFileDurability = .live
  ) {
    url = directory.appending(path: Self.fileName)
    self.durability = durability
  }

  func load() throws(StoreBindingManifestError) -> StoreBindingManifest {
    let data: Data
    do {
      data = try DurableControlFile(url: url).read(
        maximumByteCount: Self.maximumPayloadByteCount
      )
    } catch let error {
      throw Self.loadError(for: error)
    }

    do {
      return try JSONDecoder().decode(StoreBindingManifest.self, from: data)
    } catch {
      throw .corrupt
    }
  }

  func save(
    _ manifest: StoreBindingManifest
  ) throws(StoreBindingManifestError) {
    let data: Data
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    do {
      data = try encoder.encode(manifest)
    } catch {
      throw .unwritable
    }

    do {
      try DurableControlFile(url: url, durability: durability).replace(
        with: data
      )
    } catch let error as DurableControlFileIOError {
      throw Self.mutationError(for: error)
    } catch {
      throw .unwritable
    }
  }

  private static func loadError(
    for error: DurableControlFileIOError
  ) -> StoreBindingManifestError {
    switch error {
    case .missing:
      .missing
    case .invalidEntryType, .exceedsMaximumByteCount:
      .corrupt
    case .permissionDenied:
      .permissionDenied
    case .temporarilyUnavailable:
      .temporarilyUnavailable
    case .systemCallFailed:
      .unreadable
    }
  }

  private static func mutationError(
    for error: DurableControlFileIOError
  ) -> StoreBindingManifestError {
    switch error {
    case .invalidEntryType:
      .corrupt
    case .permissionDenied:
      .permissionDenied
    case .temporarilyUnavailable:
      .temporarilyUnavailable
    case .missing, .exceedsMaximumByteCount, .systemCallFailed:
      .unwritable
    }
  }
}
