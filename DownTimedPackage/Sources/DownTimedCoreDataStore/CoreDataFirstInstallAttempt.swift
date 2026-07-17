import Foundation

enum CoreDataFirstInstallAttemptStoreError: Error, Equatable, Sendable {
  case missing
  case corrupt
  case permissionDenied
  case temporarilyUnavailable
  case unreadable
  case unwritable
}

struct CoreDataFirstInstallAttempt: Codable, Equatable, Sendable {
  private enum CodingKeys: String, CodingKey {
    case schemaVersion
    case attemptID
    case generation
  }

  private static let currentSchemaVersion = 1

  let attemptID: UUID
  let generation: StoreGeneration

  init(attemptID: UUID = UUID(), generation: StoreGeneration) {
    self.attemptID = attemptID
    self.generation = generation
  }

  init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    guard
      try container.decode(Int.self, forKey: .schemaVersion) == Self.currentSchemaVersion
    else {
      throw DecodingError.dataCorruptedError(
        forKey: .schemaVersion,
        in: container,
        debugDescription: "Unsupported first-install attempt schema."
      )
    }
    attemptID = try container.decode(UUID.self, forKey: .attemptID)
    generation = try container.decode(StoreGeneration.self, forKey: .generation)
  }

  func encode(to encoder: Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(Self.currentSchemaVersion, forKey: .schemaVersion)
    try container.encode(attemptID, forKey: .attemptID)
    try container.encode(generation, forKey: .generation)
  }
}

struct CoreDataFirstInstallAttemptStore: Sendable {
  static let fileName = "first-install-attempt.json"
  private static let maximumPayloadByteCount = 16 * 1_024

  let url: URL
  private let durability: DurableControlFileDurability

  init(
    directory: URL,
    durability: DurableControlFileDurability = .live
  ) {
    url = directory.appending(path: Self.fileName)
    self.durability = durability
  }

  func load() throws(CoreDataFirstInstallAttemptStoreError) -> CoreDataFirstInstallAttempt {
    let data: Data
    do {
      data = try DurableControlFile(url: url).read(
        maximumByteCount: Self.maximumPayloadByteCount
      )
    } catch let error {
      throw Self.loadError(for: error)
    }

    do {
      return try JSONDecoder().decode(CoreDataFirstInstallAttempt.self, from: data)
    } catch {
      throw .corrupt
    }
  }

  func save(
    _ attempt: CoreDataFirstInstallAttempt
  ) throws(CoreDataFirstInstallAttemptStoreError) {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    let data: Data
    do {
      data = try encoder.encode(attempt)
    } catch {
      throw .unwritable
    }

    do {
      try DurableControlFile(url: url, durability: durability).replace(with: data)
    } catch let error as DurableControlFileIOError {
      throw Self.mutationError(for: error)
    } catch {
      throw .unwritable
    }
  }

  func remove() throws(CoreDataFirstInstallAttemptStoreError) {
    do {
      try DurableControlFile(url: url, durability: durability).remove()
    } catch let error as DurableControlFileIOError {
      throw Self.mutationError(for: error)
    } catch {
      throw .unwritable
    }
  }

  private static func loadError(
    for error: DurableControlFileIOError
  ) -> CoreDataFirstInstallAttemptStoreError {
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
  ) -> CoreDataFirstInstallAttemptStoreError {
    switch error {
    case .missing:
      .missing
    case .invalidEntryType:
      .corrupt
    case .permissionDenied:
      .permissionDenied
    case .temporarilyUnavailable:
      .temporarilyUnavailable
    case .exceedsMaximumByteCount, .systemCallFailed:
      .unwritable
    }
  }
}
