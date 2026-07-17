import CoreData
import Foundation
import Testing

@testable import DownTimedCoreDataStore

@Test func completeUntilFirstAuthenticationProtectionAppliesAndReadsBack() throws {
  let directory = try makeProtectionTestDirectory()
  defer { try? FileManager.default.removeItem(at: directory) }
  let file = directory.appending(path: "protected.json")
  try Data("protected".utf8).write(to: file)

  try CoreDataFileProtection.applyAndVerify(to: directory)
  try CoreDataFileProtection.applyAndVerify(to: file)

  try expectObservableClassC(at: directory)
  try expectObservableClassC(at: file)
}

@Test func completeUntilFirstAuthenticationProtectionNormalizesWrongClass() throws {
  let directory = try makeProtectionTestDirectory()
  defer { try? FileManager.default.removeItem(at: directory) }
  let file = directory.appending(path: "wrong-class.json")
  try Data("protected".utf8).write(
    to: file,
    options: .completeFileProtection
  )
  try expectObservableProtectionType(.complete, at: file)

  try CoreDataFileProtection.applyAndVerify(to: file)

  try expectObservableClassC(at: file)
}

@Test func completeUntilFirstAuthenticationProtectionSurvivesSameDirectoryRename() throws {
  let directory = try makeProtectionTestDirectory()
  defer { try? FileManager.default.removeItem(at: directory) }
  let source = directory.appending(path: "source.json")
  let destination = directory.appending(path: "destination.json")
  try Data("protected".utf8).write(to: source)
  try CoreDataFileProtection.applyAndVerify(to: source)

  try FileManager.default.moveItem(at: source, to: destination)

  try CoreDataFileProtection.verify(destination)
  try expectObservableClassC(at: destination)
}

@Test func protectionReadbackRejectsASurfacedWrongClass() {
  #expect(throws: CoreDataFileProtectionError.verificationFailed) {
    try CoreDataFileProtection.verify(
      attributes: [.protectionKey: FileProtectionType.complete]
    )
  }
}

@Test func absentProtectionReadbackIsToleratedOnlyOnIOSSimulator() throws {
  #if os(iOS) && targetEnvironment(simulator)
    try CoreDataFileProtection.verify(attributes: [:])
  #else
    #expect(throws: CoreDataFileProtectionError.verificationFailed) {
      try CoreDataFileProtection.verify(attributes: [:])
    }
  #endif
}

@Test func directoryLeaseProtectsTheRootAndLeaseFile() throws {
  let directory = try makeProtectionTestDirectory(protection: .complete)
  defer { try? FileManager.default.removeItem(at: directory) }

  let lease = try CoreDataDirectoryLease.acquire(directory: directory, mode: .exclusive)
  defer { lease.release() }

  let lockFile = directory.appending(path: ".downtimed-store.lock")
  try expectObservableClassC(at: directory)
  try expectObservableClassC(at: lockFile)
}

@Test func controlFileTemporaryAndPublishedArtifactsAreProtectedBeforeBoundaries() throws {
  let directory = try makeProtectionTestDirectory()
  defer { try? FileManager.default.removeItem(at: directory) }
  let manifest = StoreBindingManifest(
    activeGeneration: StoreGeneration(1),
    recoveryGeneration: nil
  )
  let crashingDurability = DurableControlFileDurability(
    maximumWriteChunkSize: .max,
    synchronizer: .live,
    crashInjector: { boundary in
      guard boundary == .temporaryFileCreated else { return }
      throw DurableControlFileInjectedCrash(boundary: boundary)
    }
  )

  #expect(throws: StoreBindingManifestError.unwritable) {
    try StoreBindingManifestStore(
      directory: directory,
      durability: crashingDurability
    ).save(manifest)
  }

  let temporaryFiles = try FileManager.default.contentsOfDirectory(
    at: directory,
    includingPropertiesForKeys: nil
  ).filter {
    $0.lastPathComponent.hasPrefix(".store-binding.json.")
      && $0.lastPathComponent.hasSuffix(".tmp")
  }
  let temporaryFile = try #require(temporaryFiles.only)
  try expectObservableClassC(at: temporaryFile)
  try FileManager.default.removeItem(at: temporaryFile)

  let store = StoreBindingManifestStore(directory: directory)
  try store.save(manifest)

  try expectObservableClassC(at: store.url)
}

@Test func coreDataStoreOptionsDeclareCompleteUntilFirstAuthenticationWhereSupported() {
  let readWriteOptions = CoreDataFileProtection.persistentStoreOptions(readOnly: false)
  let readOnlyOptions = CoreDataFileProtection.persistentStoreOptions(readOnly: true)

  #expect(readWriteOptions[NSReadOnlyPersistentStoreOption] as? Bool == false)
  #expect(readOnlyOptions[NSReadOnlyPersistentStoreOption] as? Bool == true)
  #if os(iOS)
    #expect(
      readWriteOptions[NSPersistentStoreFileProtectionKey] as? FileProtectionType
        == .completeUntilFirstUserAuthentication
    )
    #expect(
      readOnlyOptions[NSPersistentStoreFileProtectionKey] as? FileProtectionType
        == .completeUntilFirstUserAuthentication
    )
  #endif
}

@Test func coreDataStackProtectsEveryMaterializedSQLiteFamilyMember() throws {
  let directory = try makeProtectionTestDirectory()
  defer { try? FileManager.default.removeItem(at: directory) }
  let storeURL = directory.appending(path: "protected.sqlite")
  let model = makeProtectionTestModel(includesTitle: false)
  let stack = try CoreDataStoreStack.openWithinDirectoryLease(
    model: model,
    url: storeURL,
    readOnly: false
  )
  defer { try? stack.close() }

  try stack.context.performAndWait {
    let item = NSEntityDescription.insertNewObject(
      forEntityName: "ProtectedItem",
      into: stack.context
    )
    item.setValue(UUID(), forKey: "id")
    try stack.context.save()
  }

  let materializedMembers = CoreDataSQLiteStoreFamily.members(at: storeURL).filter {
    FileManager.default.fileExists(atPath: $0.url.path)
  }
  #expect(materializedMembers.contains { $0.suffix.isEmpty })
  for member in materializedMembers {
    try expectObservableClassC(at: member.url)
  }
}

@Test func migrationStagingDirectoryIsProtectedBeforeItsBoundary() throws {
  let directory = try makeProtectionTestDirectory()
  defer { try? FileManager.default.removeItem(at: directory) }
  let sourceGeneration = StoreGeneration(1)
  let destinationGeneration = StoreGeneration(2)
  let sourceModel = makeProtectionTestModel(includesTitle: false)
  let destinationModel = makeProtectionTestModel(includesTitle: true)
  try StoreBindingManifestStore(directory: directory).save(
    StoreBindingManifest(
      activeGeneration: sourceGeneration,
      recoveryGeneration: nil
    )
  )
  let sourceStack = try CoreDataStoreStack.openWithinDirectoryLease(
    model: sourceModel,
    url: sourceGeneration.storeURL(in: directory),
    readOnly: false
  )
  try sourceStack.context.performAndWait {
    let item = NSEntityDescription.insertNewObject(
      forEntityName: "ProtectedItem",
      into: sourceStack.context
    )
    item.setValue(UUID(), forKey: "id")
    try sourceStack.context.save()
  }
  try sourceStack.close()
  let observation = ProtectionObservation()

  _ = try CoreDataGenerationMigrator.migrate(
    directory: directory,
    from: sourceGeneration,
    to: destinationGeneration,
    sourceModel: sourceModel,
    destinationModel: destinationModel,
    boundaryObserver: CoreDataGenerationMigrationObserver { boundary in
      guard boundary == .stagingCreated else { return }
      let stagingDirectory = try? FileManager.default.contentsOfDirectory(
        at: directory,
        includingPropertiesForKeys: nil
      ).first { $0.lastPathComponent.hasPrefix(".store-migration-") }
      guard let stagingDirectory else {
        observation.record(false)
        return
      }
      do {
        try CoreDataFileProtection.verify(stagingDirectory)
        observation.record(true)
      } catch {
        observation.record(false)
      }
    }
  ) { context in
    let request = NSFetchRequest<NSManagedObject>(entityName: "ProtectedItem")
    guard try context.count(for: request) == 1 else {
      throw ProtectionTestError.unexpectedRowCount
    }
  }

  #expect(observation.value == true)
}

private enum ProtectionTestError: Error {
  case missingProtectionAttribute
  case unexpectedRowCount
}

private final class ProtectionObservation: @unchecked Sendable {
  private let lock = NSLock()
  private var storedValue: Bool?

  var value: Bool? {
    lock.withLock { storedValue }
  }

  func record(_ value: Bool) {
    lock.withLock {
      storedValue = value
    }
  }
}

private func makeProtectionTestDirectory(
  protection: FileProtectionType = .completeUntilFirstUserAuthentication
) throws -> URL {
  let directory = FileManager.default.temporaryDirectory.appending(
    path: "DownTimedProtectionTests-\(UUID().uuidString)",
    directoryHint: .isDirectory
  )
  try FileManager.default.createDirectory(
    at: directory,
    withIntermediateDirectories: false,
    attributes: [.protectionKey: protection]
  )
  return directory
}

private func protectionType(at url: URL) throws -> FileProtectionType {
  let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
  guard let protection = attributes[.protectionKey] as? FileProtectionType else {
    throw ProtectionTestError.missingProtectionAttribute
  }
  return protection
}

private func expectObservableClassC(at url: URL) throws {
  try expectObservableProtectionType(.completeUntilFirstUserAuthentication, at: url)
}

private func expectObservableProtectionType(
  _ expected: FileProtectionType,
  at url: URL
) throws {
  #if os(iOS) && targetEnvironment(simulator)
    try CoreDataFileProtection.verify(url)
  #else
    #expect(try protectionType(at: url) == expected)
  #endif
}

private func makeProtectionTestModel(includesTitle: Bool) -> NSManagedObjectModel {
  let entity = NSEntityDescription()
  entity.name = "ProtectedItem"
  entity.managedObjectClassName = NSStringFromClass(NSManagedObject.self)

  let id = NSAttributeDescription()
  id.name = "id"
  id.attributeType = .UUIDAttributeType
  id.isOptional = false

  var properties: [NSPropertyDescription] = [id]
  if includesTitle {
    let title = NSAttributeDescription()
    title.name = "title"
    title.attributeType = .stringAttributeType
    title.isOptional = true
    properties.append(title)
  }
  entity.properties = properties
  entity.uniquenessConstraints = [["id"]]

  let model = NSManagedObjectModel()
  model.entities = [entity]
  return model
}

extension Collection {
  fileprivate var only: Element? {
    count == 1 ? first : nil
  }
}
