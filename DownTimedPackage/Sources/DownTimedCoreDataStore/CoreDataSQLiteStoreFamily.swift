import CoreData
import Foundation

enum CoreDataSQLiteStoreFamilyDestructionResult: Equatable, Sendable {
  case alreadyAbsent
  case removed
}

enum CoreDataSQLiteStoreFamilyDestructionError: Error, Equatable, Sendable {
  case coreDataDestroyFailed
  case memberRemovalFailed(suffix: String)
  case postconditionFailed
}

enum CoreDataSQLiteStoreFamily {
  struct Member {
    let suffix: String
    let url: URL
  }

  static func members(at storeURL: URL) -> [Member] {
    ["", "-wal", "-shm", "-journal"].map {
      Member(suffix: $0, url: URL(filePath: storeURL.path + $0))
    }
  }

  static func urls(at storeURL: URL) -> [URL] {
    members(at: storeURL).map(\.url)
  }

  static func isOccupied(at storeURL: URL) -> Bool {
    urls(at: storeURL).contains {
      FileManager.default.fileExists(atPath: $0.path)
    }
  }

  static func applyAndVerifyProtectionToMaterializedMembers(
    at storeURL: URL
  ) throws(CoreDataFileProtectionError) {
    for member in members(at: storeURL)
    where FileManager.default.fileExists(atPath: member.url.path) {
      try CoreDataFileProtection.applyAndVerify(to: member.url)
    }
  }

  static func destroyOwned(
    at storeURL: URL,
    model: NSManagedObjectModel
  ) throws(CoreDataSQLiteStoreFamilyDestructionError)
    -> CoreDataSQLiteStoreFamilyDestructionResult
  {
    guard isOccupied(at: storeURL) else { return .alreadyAbsent }

    let coordinator = NSPersistentStoreCoordinator(managedObjectModel: model)
    do {
      try coordinator.destroyPersistentStore(
        at: storeURL,
        type: .sqlite,
        options: CoreDataFileProtection.persistentStoreOptions(readOnly: false)
      )
    } catch {
      throw .coreDataDestroyFailed
    }

    // Core Data performs SQLite-aware truncation before the owned staging files are unlinked.
    for member in members(at: storeURL)
    where FileManager.default.fileExists(atPath: member.url.path) {
      do {
        try FileManager.default.removeItem(at: member.url)
      } catch {
        throw .memberRemovalFailed(suffix: member.suffix)
      }
    }

    guard !isOccupied(at: storeURL) else { throw .postconditionFailed }
    return .removed
  }
}
