import CoreData
import Foundation
import Testing

@testable import DownTimedCoreDataStore

@Test func pinnedSnapshotDoesNotStraddleAConcurrentCommit() throws {
  let fixture = try QueryGenerationFixture()
  defer { fixture.remove() }
  try fixture.insert(title: "Before")

  let pinned = try fixture.stack.makePinnedSnapshot()
  defer { try? pinned.close() }
  #expect(try fixture.count(in: pinned.context) == 1)

  try fixture.insert(title: "After")

  #expect(try fixture.count(in: pinned.context) == 1)
  let fresh = try fixture.stack.makePinnedSnapshot()
  defer { try? fresh.close() }
  #expect(try fixture.count(in: fresh.context) == 2)
}

@Test func closingSnapshotIsIdempotentAndRejectsFurtherAccess() throws {
  let fixture = try QueryGenerationFixture()
  defer { fixture.remove() }

  let snapshot = try fixture.stack.makePinnedSnapshot()
  try snapshot.close()
  try snapshot.close()

  #expect(snapshot.isOpen == false)
  #expect(throws: CoreDataQueryGenerationError.snapshotClosed) {
    try snapshot.perform { _ in 0 }
  }
}

private final class QueryGenerationFixture {
  let directory: URL
  let url: URL
  let model: NSManagedObjectModel
  let stack: CoreDataStoreStack

  init() throws {
    directory = FileManager.default.temporaryDirectory.appending(
      path: "DownTimedQueryGenerationTests-\(UUID().uuidString)",
      directoryHint: .isDirectory
    )
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    url = directory.appending(path: "generation-1.sqlite")
    model = Self.makeModel()
    stack = try CoreDataStoreStack.open(model: model, url: url, readOnly: false)
  }

  func insert(title: String) throws {
    let context = stack.context
    try context.performAndWait {
      let object = NSEntityDescription.insertNewObject(forEntityName: "Item", into: context)
      object.setValue(UUID(), forKey: "id")
      object.setValue(title, forKey: "title")
      try context.save()
    }
  }

  func count(in context: NSManagedObjectContext) throws -> Int {
    try context.performAndWait {
      try context.count(for: NSFetchRequest<NSFetchRequestResult>(entityName: "Item"))
    }
  }

  func remove() {
    try? stack.close()
    try? FileManager.default.removeItem(at: directory)
  }

  private static func makeModel() -> NSManagedObjectModel {
    let entity = NSEntityDescription()
    entity.name = "Item"
    entity.managedObjectClassName = NSStringFromClass(NSManagedObject.self)

    let id = NSAttributeDescription()
    id.name = "id"
    id.attributeType = .UUIDAttributeType
    id.isOptional = false

    let title = NSAttributeDescription()
    title.name = "title"
    title.attributeType = .stringAttributeType
    title.isOptional = false

    entity.properties = [id, title]
    entity.uniquenessConstraints = [["id"]]
    let model = NSManagedObjectModel()
    model.entities = [entity]
    return model
  }
}
