import CoreData
import Darwin
import Foundation
import Testing

@testable import DownTimedCoreDataStore

@Test func destroyingOwnedStoreFamilyUsesVerifiedRecoverableRemoval() throws {
  let fixture = try CoreDataSQLiteStoreFamilyFixture()
  defer { fixture.remove() }
  try fixture.createStore()

  let result = try CoreDataSQLiteStoreFamily.destroyOwned(
    at: fixture.storeURL,
    model: fixture.model
  )

  #expect(result == .removed)
  #expect(CoreDataSQLiteStoreFamily.isOccupied(at: fixture.storeURL) == false)
  #expect(
    try CoreDataSQLiteStoreFamily.destroyOwned(
      at: fixture.storeURL,
      model: fixture.model
    ) == .alreadyAbsent
  )
}

@Test func failedOwnedStoreFamilyRemovalRequiresRecoveryAndCanBeRetried() throws {
  let fixture = try CoreDataSQLiteStoreFamilyFixture()
  defer { fixture.remove() }
  try fixture.createStore()
  let journalURL = URL(filePath: fixture.storeURL.path + "-journal")
  try Data("recovery-required".utf8).write(to: journalURL)
  guard chflags(journalURL.path, UInt32(UF_IMMUTABLE)) == 0 else {
    throw POSIXError(.EPERM)
  }
  defer { _ = chflags(journalURL.path, 0) }

  #expect(
    throws: CoreDataSQLiteStoreFamilyDestructionError.memberRemovalFailed(
      suffix: "-journal"
    )
  ) {
    try CoreDataSQLiteStoreFamily.destroyOwned(
      at: fixture.storeURL,
      model: fixture.model
    )
  }
  #expect(CoreDataSQLiteStoreFamily.isOccupied(at: fixture.storeURL))
  #expect(FileManager.default.fileExists(atPath: journalURL.path))

  guard chflags(journalURL.path, 0) == 0 else { throw POSIXError(.EPERM) }
  #expect(
    try CoreDataSQLiteStoreFamily.destroyOwned(
      at: fixture.storeURL,
      model: fixture.model
    ) == .removed
  )
  #expect(CoreDataSQLiteStoreFamily.isOccupied(at: fixture.storeURL) == false)
}

private struct CoreDataSQLiteStoreFamilyFixture {
  let directory: URL
  let storeURL: URL
  let model: NSManagedObjectModel

  init() throws {
    directory = FileManager.default.temporaryDirectory.appending(
      path: "DownTimedCoreDataSQLiteStoreFamilyTests-\(UUID().uuidString)",
      directoryHint: .isDirectory
    )
    storeURL = directory.appending(path: "Store.sqlite")
    model = Self.makeModel()
    try FileManager.default.createDirectory(
      at: directory,
      withIntermediateDirectories: true
    )
  }

  func createStore() throws {
    let coordinator = NSPersistentStoreCoordinator(managedObjectModel: model)
    let store = try coordinator.addPersistentStore(
      type: .sqlite,
      at: storeURL,
      options: CoreDataFileProtection.persistentStoreOptions(readOnly: false)
    )
    try coordinator.remove(store)
  }

  func remove() {
    try? FileManager.default.removeItem(at: directory)
  }

  private static func makeModel() -> NSManagedObjectModel {
    let model = NSManagedObjectModel()
    let entity = NSEntityDescription()
    entity.name = "Item"
    entity.managedObjectClassName = "NSManagedObject"
    let title = NSAttributeDescription()
    title.name = "title"
    title.attributeType = .stringAttributeType
    title.isOptional = false
    entity.properties = [title]
    model.entities = [entity]
    return model
  }
}
