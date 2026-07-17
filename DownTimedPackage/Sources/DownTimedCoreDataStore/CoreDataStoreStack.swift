import CoreData
import Foundation

enum CoreDataStoreStackError: Error, Equatable, Sendable {
  case closeFromActiveSnapshotOperation
  case unableToOpen
  case unableToClose
  case unableToInitializeQueryGeneration
}

final class CoreDataStoreStack: @unchecked Sendable {
  private enum LifecycleState {
    case open
    case closing
    case closed
  }

  let context: NSManagedObjectContext

  private let coordinator: NSPersistentStoreCoordinator
  private let lifecycle = NSCondition()
  private var lifecycleState = LifecycleState.open
  private var store: NSPersistentStore?
  private var snapshots: [WeakSnapshot] = []
  private var directoryLease: CoreDataDirectoryLease?

  var isOpen: Bool {
    lifecycle.lock()
    defer { lifecycle.unlock() }
    return lifecycleState == .open
  }

  var persistentStoreCount: Int {
    lifecycle.lock()
    defer { lifecycle.unlock() }
    return coordinator.persistentStores.count
  }

  var persistentStoreOptions: [AnyHashable: Any]? {
    lifecycle.lock()
    defer { lifecycle.unlock() }
    return store?.options
  }

  private init(
    coordinator: NSPersistentStoreCoordinator,
    context: NSManagedObjectContext,
    store: NSPersistentStore,
    directoryLease: CoreDataDirectoryLease?
  ) {
    self.coordinator = coordinator
    self.context = context
    self.store = store
    self.directoryLease = directoryLease
  }

  static func open(
    model: NSManagedObjectModel,
    url: URL,
    readOnly: Bool
  ) throws(CoreDataStoreStackError) -> CoreDataStoreStack {
    let directoryLease: CoreDataDirectoryLease
    do {
      directoryLease = try CoreDataDirectoryLease.acquire(
        directory: url.deletingLastPathComponent(),
        mode: .shared
      )
    } catch {
      throw .unableToOpen
    }
    let attemptStore = CoreDataMigrationAttemptStore(
      directory: url.deletingLastPathComponent()
    )
    do {
      _ = try attemptStore.load()
      directoryLease.release()
      throw CoreDataStoreStackError.unableToOpen
    } catch CoreDataMigrationAttemptStoreError.missing {
      // Normal opens are allowed only when no migration recovery is pending.
    } catch let error as CoreDataStoreStackError {
      throw error
    } catch {
      directoryLease.release()
      throw .unableToOpen
    }
    return try open(
      model: model,
      url: url,
      readOnly: readOnly,
      directoryLease: directoryLease
    )
  }

  static func openWithinDirectoryLease(
    model: NSManagedObjectModel,
    url: URL,
    readOnly: Bool
  ) throws(CoreDataStoreStackError) -> CoreDataStoreStack {
    try open(model: model, url: url, readOnly: readOnly, directoryLease: nil)
  }

  static func openHoldingDirectoryLease(
    model: NSManagedObjectModel,
    url: URL,
    readOnly: Bool,
    directoryLease: CoreDataDirectoryLease
  ) throws(CoreDataStoreStackError) -> CoreDataStoreStack {
    try open(
      model: model,
      url: url,
      readOnly: readOnly,
      directoryLease: directoryLease
    )
  }

  private static func open(
    model: NSManagedObjectModel,
    url: URL,
    readOnly: Bool,
    directoryLease: CoreDataDirectoryLease?
  ) throws(CoreDataStoreStackError) -> CoreDataStoreStack {
    let coordinator = NSPersistentStoreCoordinator(managedObjectModel: model)
    do {
      try CoreDataFileProtection.applyAndVerify(to: url.deletingLastPathComponent())
      var options = CoreDataFileProtection.persistentStoreOptions(readOnly: readOnly)
      if !readOnly {
        options[NSSQLitePragmasOption] = ["journal_mode": "WAL"]
      }
      let store = try coordinator.addPersistentStore(
        type: .sqlite,
        at: url,
        options: options
      )
      try CoreDataSQLiteStoreFamily.applyAndVerifyProtectionToMaterializedMembers(at: url)
      let context = NSManagedObjectContext(concurrencyType: .privateQueueConcurrencyType)
      context.persistentStoreCoordinator = coordinator
      context.undoManager = nil
      context.mergePolicy = NSMergePolicy(merge: .errorMergePolicyType)
      return CoreDataStoreStack(
        coordinator: coordinator,
        context: context,
        store: store,
        directoryLease: directoryLease
      )
    } catch {
      throw .unableToOpen
    }
  }

  func initializeQueryGenerationForReadOnlyAccess()
    throws(CoreDataStoreStackError)
  {
    guard
      let entityName = coordinator.managedObjectModel.entities
        .compactMap(\.name)
        .sorted()
        .first
    else {
      return
    }
    do {
      let snapshot = try makePinnedSnapshot()
      do {
        try snapshot.perform { context in
          let request = NSFetchRequest<NSFetchRequestResult>(entityName: entityName)
          _ = try context.count(for: request)
        }
        try snapshot.close()
      } catch {
        try? snapshot.close()
        throw error
      }
    } catch {
      throw .unableToInitializeQueryGeneration
    }
  }

  func close() throws(CoreDataStoreStackError) {
    let storeToClose: NSPersistentStore
    let snapshotsToClose: [CoreDataQueryGenerationSnapshot]

    lifecycle.lock()
    let liveSnapshots = snapshots.compactMap(\.value)
    guard !liveSnapshots.contains(where: \.isPerformingOperationOnCurrentThread) else {
      lifecycle.unlock()
      throw .closeFromActiveSnapshotOperation
    }
    while lifecycleState == .closing {
      lifecycle.wait()
    }
    guard lifecycleState == .open, let store else {
      lifecycle.unlock()
      return
    }
    lifecycleState = .closing
    storeToClose = store
    snapshotsToClose = liveSnapshots
    lifecycle.unlock()

    do {
      for snapshot in snapshotsToClose {
        try snapshot.close()
      }

      let context = context
      context.performAndWait {
        if context.hasChanges {
          context.rollback()
        }
        context.reset()
      }
      guard let storeURL = storeToClose.url else {
        throw CoreDataStoreStackError.unableToClose
      }
      try CoreDataSQLiteStoreFamily.applyAndVerifyProtectionToMaterializedMembers(at: storeURL)
      try coordinator.remove(storeToClose)

      lifecycle.lock()
      self.store = nil
      snapshots.removeAll()
      let lease = directoryLease
      directoryLease = nil
      lifecycleState = .closed
      lifecycle.broadcast()
      lifecycle.unlock()

      lease?.release()
    } catch {
      lifecycle.lock()
      lifecycleState = .open
      lifecycle.broadcast()
      lifecycle.unlock()
      if let queryError = error as? CoreDataQueryGenerationError,
        queryError == .closeFromActiveOperation
      {
        throw .closeFromActiveSnapshotOperation
      }
      throw CoreDataStoreStackError.unableToClose
    }
  }

  deinit {
    try? close()
  }

  func makePinnedSnapshot() throws(CoreDataQueryGenerationError)
    -> CoreDataQueryGenerationSnapshot
  {
    lifecycle.lock()
    defer { lifecycle.unlock() }
    guard lifecycleState == .open, store != nil else { throw .storeClosed }

    let context = NSManagedObjectContext(concurrencyType: .privateQueueConcurrencyType)
    context.persistentStoreCoordinator = coordinator
    context.undoManager = nil
    context.mergePolicy = NSMergePolicy(merge: .errorMergePolicyType)
    do {
      try context.setQueryGenerationFrom(.current)
    } catch {
      throw .unableToPin
    }
    let snapshot = CoreDataQueryGenerationSnapshot(context: context)
    snapshots.removeAll { $0.value == nil }
    snapshots.append(WeakSnapshot(snapshot))
    return snapshot
  }
}

private final class WeakSnapshot {
  weak var value: CoreDataQueryGenerationSnapshot?

  init(_ value: CoreDataQueryGenerationSnapshot) {
    self.value = value
  }
}
