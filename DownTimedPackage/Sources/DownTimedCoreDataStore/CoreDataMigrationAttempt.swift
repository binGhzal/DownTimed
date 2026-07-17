import Foundation

public enum CoreDataMigrationAttemptPhase: String, Codable, Sendable {
  case preparing
  case verified
  case adopting
  case discarding
}

public struct CoreDataMigrationAttempt: Codable, Equatable, Sendable {
  public static let currentFormatVersion = 4
  private static let readableFormatVersions = [3, currentFormatVersion]

  public let formatVersion: Int
  public let attemptID: UUID
  public let sourceGeneration: StoreGeneration
  public let destinationGeneration: StoreGeneration
  public let phase: CoreDataMigrationAttemptPhase
  let planIdentity: CoreDataMigrationPlanIdentity?
  let destinationFingerprint: CoreDataSQLiteStoreFingerprint?

  public init?(
    attemptID: UUID = UUID(),
    sourceGeneration: StoreGeneration,
    destinationGeneration: StoreGeneration,
    phase: CoreDataMigrationAttemptPhase
  ) {
    guard destinationGeneration > sourceGeneration, phase == .preparing else { return nil }
    self.init(
      validatedAttemptID: attemptID,
      sourceGeneration: sourceGeneration,
      destinationGeneration: destinationGeneration,
      phase: phase,
      planIdentity: nil,
      destinationFingerprint: nil
    )
  }

  init?(
    attemptID: UUID = UUID(),
    sourceGeneration: StoreGeneration,
    destinationGeneration: StoreGeneration,
    phase: CoreDataMigrationAttemptPhase,
    planIdentity: CoreDataMigrationPlanIdentity
  ) {
    guard destinationGeneration > sourceGeneration, phase == .preparing,
      planIdentity.isWellFormed
    else {
      return nil
    }
    self.init(
      validatedAttemptID: attemptID,
      sourceGeneration: sourceGeneration,
      destinationGeneration: destinationGeneration,
      phase: phase,
      planIdentity: planIdentity,
      destinationFingerprint: nil
    )
  }

  private init(
    validatedAttemptID: UUID,
    sourceGeneration: StoreGeneration,
    destinationGeneration: StoreGeneration,
    phase: CoreDataMigrationAttemptPhase,
    planIdentity: CoreDataMigrationPlanIdentity?,
    destinationFingerprint: CoreDataSQLiteStoreFingerprint?
  ) {
    formatVersion = Self.currentFormatVersion
    attemptID = validatedAttemptID
    self.sourceGeneration = sourceGeneration
    self.destinationGeneration = destinationGeneration
    self.phase = phase
    self.planIdentity = planIdentity
    self.destinationFingerprint = destinationFingerprint
  }

  func settingVerified(
    destinationFingerprint: CoreDataSQLiteStoreFingerprint
  ) -> Self {
    Self(
      validatedAttemptID: attemptID,
      sourceGeneration: sourceGeneration,
      destinationGeneration: destinationGeneration,
      phase: .verified,
      planIdentity: planIdentity,
      destinationFingerprint: destinationFingerprint
    )
  }

  func settingAdopting() -> Self? {
    guard phase == .verified, let destinationFingerprint else { return nil }
    return Self(
      validatedAttemptID: attemptID,
      sourceGeneration: sourceGeneration,
      destinationGeneration: destinationGeneration,
      phase: .adopting,
      planIdentity: planIdentity,
      destinationFingerprint: destinationFingerprint
    )
  }

  func refreshingAdoptingDestination(
    fingerprint: CoreDataSQLiteStoreFingerprint
  ) -> Self? {
    guard phase == .adopting, destinationFingerprint != nil else { return nil }
    return Self(
      validatedAttemptID: attemptID,
      sourceGeneration: sourceGeneration,
      destinationGeneration: destinationGeneration,
      phase: .adopting,
      planIdentity: planIdentity,
      destinationFingerprint: fingerprint
    )
  }

  func settingDiscarding() -> Self? {
    guard phase == .verified || phase == .adopting, let destinationFingerprint else {
      return nil
    }
    return Self(
      validatedAttemptID: attemptID,
      sourceGeneration: sourceGeneration,
      destinationGeneration: destinationGeneration,
      phase: .discarding,
      planIdentity: planIdentity,
      destinationFingerprint: destinationFingerprint
    )
  }

  private enum CodingKeys: String, CodingKey {
    case formatVersion
    case attemptID
    case sourceGeneration
    case destinationGeneration
    case phase
    case planIdentity
    case destinationFingerprint
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    let formatVersion = try container.decode(Int.self, forKey: .formatVersion)
    guard Self.readableFormatVersions.contains(formatVersion) else {
      throw DecodingError.dataCorruptedError(
        forKey: .formatVersion,
        in: container,
        debugDescription: "Unsupported migration-attempt format."
      )
    }
    let attemptID = try container.decode(UUID.self, forKey: .attemptID)
    let sourceGeneration = try container.decode(
      StoreGeneration.self,
      forKey: .sourceGeneration
    )
    let destinationGeneration = try container.decode(
      StoreGeneration.self,
      forKey: .destinationGeneration
    )
    let phase = try container.decode(CoreDataMigrationAttemptPhase.self, forKey: .phase)
    guard formatVersion != 3 || phase != .adopting else {
      throw DecodingError.dataCorruptedError(
        forKey: .phase,
        in: container,
        debugDescription: "The adopting phase requires migration-attempt format 4."
      )
    }
    let planIdentity = try container.decodeIfPresent(
      CoreDataMigrationPlanIdentity.self,
      forKey: .planIdentity
    )
    let destinationFingerprint = try container.decodeIfPresent(
      CoreDataSQLiteStoreFingerprint.self,
      forKey: .destinationFingerprint
    )
    guard destinationGeneration > sourceGeneration else {
      throw DecodingError.dataCorruptedError(
        forKey: .destinationGeneration,
        in: container,
        debugDescription: "A migration destination must advance the source generation."
      )
    }
    guard planIdentity?.isWellFormed != false else {
      throw DecodingError.dataCorruptedError(
        forKey: .planIdentity,
        in: container,
        debugDescription: "A recorded migration-plan identity must be complete."
      )
    }
    guard
      (phase == .preparing && destinationFingerprint == nil)
        || ((phase == .verified || phase == .adopting || phase == .discarding)
          && destinationFingerprint != nil)
    else {
      throw DecodingError.dataCorruptedError(
        forKey: .destinationFingerprint,
        in: container,
        debugDescription:
          "A verified, adopting, or discarding attempt must own a destination fingerprint."
      )
    }
    self.init(
      validatedAttemptID: attemptID,
      sourceGeneration: sourceGeneration,
      destinationGeneration: destinationGeneration,
      phase: phase,
      planIdentity: planIdentity,
      destinationFingerprint: destinationFingerprint
    )
  }
}

enum CoreDataMigrationAttemptStoreError: Error, Equatable, Sendable {
  case missing
  case corrupt
  case permissionDenied
  case temporarilyUnavailable
  case unreadable
  case unwritable
}

struct CoreDataMigrationAttemptStore: Sendable {
  static let fileName = "store-migration-attempt.json"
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

  func load() throws(CoreDataMigrationAttemptStoreError) -> CoreDataMigrationAttempt {
    let data: Data
    do {
      data = try DurableControlFile(url: url).read(
        maximumByteCount: Self.maximumPayloadByteCount
      )
    } catch let error {
      throw Self.loadError(for: error)
    }

    do {
      return try JSONDecoder().decode(CoreDataMigrationAttempt.self, from: data)
    } catch {
      throw .corrupt
    }
  }

  func save(
    _ attempt: CoreDataMigrationAttempt
  ) throws(CoreDataMigrationAttemptStoreError) {
    let data: Data
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    do {
      data = try encoder.encode(attempt)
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

  func remove() throws(CoreDataMigrationAttemptStoreError) {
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
  ) -> CoreDataMigrationAttemptStoreError {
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
  ) -> CoreDataMigrationAttemptStoreError {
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
