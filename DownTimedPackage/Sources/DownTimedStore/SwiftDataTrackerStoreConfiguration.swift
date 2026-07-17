import Foundation
import SwiftData

public struct SwiftDataTrackerStoreConfiguration: Sendable {
  public enum Storage: Equatable, Sendable {
    case inMemory
    case file(URL)
  }

  public let storage: Storage
  public let timeZone: TimeZone
  public let projectionLimit: Int
  public let now: @Sendable () -> Date

  let faultInjector: @Sendable (TrackerStoreFaultPoint, UUID) throws -> Void

  public init(
    storage: Storage,
    timeZone: TimeZone,
    projectionLimit: Int = 500,
    now: @escaping @Sendable () -> Date = { .now }
  ) {
    self.init(
      storage: storage,
      timeZone: timeZone,
      projectionLimit: projectionLimit,
      now: now,
      faultInjector: { _, _ in }
    )
  }

  init(
    storage: Storage,
    timeZone: TimeZone,
    projectionLimit: Int = 500,
    now: @escaping @Sendable () -> Date,
    faultInjector: @escaping @Sendable (TrackerStoreFaultPoint, UUID) throws -> Void
  ) {
    self.storage = storage
    self.timeZone = timeZone
    self.projectionLimit = projectionLimit
    self.now = now
    self.faultInjector = faultInjector
  }

  func makeModelConfiguration(schema: Schema) -> ModelConfiguration {
    switch storage {
    case .inMemory:
      ModelConfiguration(
        "DownTimedLocal",
        schema: schema,
        isStoredInMemoryOnly: true,
        allowsSave: true,
        groupContainer: .none,
        cloudKitDatabase: .none
      )
    case .file(let url):
      ModelConfiguration(
        "DownTimedLocal",
        schema: schema,
        url: url,
        allowsSave: true,
        cloudKitDatabase: .none
      )
    }
  }
}

enum TrackerStoreFaultPoint: Equatable, Sendable {
  case beforeTransaction
  case insideTransaction
  case afterTransaction
}
