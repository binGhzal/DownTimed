import CoreData
import Foundation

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
  ) {
    if FileManager.default.fileExists(atPath: storeURL.path) {
      let coordinator = NSPersistentStoreCoordinator(managedObjectModel: model)
      try? coordinator.destroyPersistentStore(
        at: storeURL,
        type: .sqlite,
        options: nil
      )
    }

    for familyURL in urls(at: storeURL) {
      try? FileManager.default.removeItem(at: familyURL)
    }
  }
}
