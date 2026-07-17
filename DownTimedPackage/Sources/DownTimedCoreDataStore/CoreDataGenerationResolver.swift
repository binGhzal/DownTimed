import CoreData
import Foundation

enum CoreDataGenerationResolutionError: Error, Equatable, Sendable {
  case manifestUnavailable
  case migrationStateUnavailable
  case storeBusy
  case noUsableGeneration
}

enum CoreDataGenerationResolution: Equatable, Sendable {
  case active(StoreGeneration)
  case migrationRecoveryRequired(CoreDataMigrationAttempt)
  case recoveryRequired(
    failedActive: StoreGeneration,
    verifiedRecovery: StoreGeneration
  )
}

enum CoreDataActiveStoreOpenError: Error, Equatable, Sendable {
  case storeBusy
  case migrationRecoveryRequired
  case migrationStateUnavailable
  case manifestUnavailable
  case activeGenerationRejected
  case unableToOpen
}

struct CoreDataActiveStore {
  let generation: StoreGeneration
  let storeURL: URL
  let stack: CoreDataStoreStack

  fileprivate init(
    generation: StoreGeneration,
    storeURL: URL,
    stack: CoreDataStoreStack
  ) {
    self.generation = generation
    self.storeURL = storeURL
    self.stack = stack
  }
}

enum CoreDataGenerationResolver {
  static func openActive(
    directory: URL,
    activeModel: NSManagedObjectModel,
    readOnly: Bool = false,
    activeAudit: @Sendable (NSManagedObjectContext) throws -> Void
  ) throws(CoreDataActiveStoreOpenError) -> CoreDataActiveStore {
    let directoryLease: CoreDataDirectoryLease
    do {
      directoryLease = try CoreDataDirectoryLease.acquire(
        directory: directory,
        mode: .shared
      )
    } catch {
      throw .storeBusy
    }

    let attemptStore = CoreDataMigrationAttemptStore(directory: directory)
    do {
      _ = try attemptStore.load()
      directoryLease.release()
      throw CoreDataActiveStoreOpenError.migrationRecoveryRequired
    } catch CoreDataMigrationAttemptStoreError.missing {
      // No attempt blocks opening the manifest's active generation.
    } catch let error as CoreDataActiveStoreOpenError {
      throw error
    } catch {
      directoryLease.release()
      throw .migrationStateUnavailable
    }

    let manifest: StoreBindingManifest
    do {
      manifest = try StoreBindingManifestStore(directory: directory).load()
    } catch {
      directoryLease.release()
      throw .manifestUnavailable
    }

    let activeURL = manifest.activeGeneration.storeURL(in: directory)
    do {
      let auditStack = try CoreDataStoreStack.openWithinDirectoryLease(
        model: activeModel,
        url: activeURL,
        readOnly: true
      )
      do {
        let context = auditStack.context
        try context.performAndWait {
          try activeAudit(context)
        }
        try auditStack.close()
      } catch {
        try? auditStack.close()
        throw error
      }
    } catch {
      directoryLease.release()
      throw .activeGenerationRejected
    }

    let stack: CoreDataStoreStack
    do {
      stack = try CoreDataStoreStack.openHoldingDirectoryLease(
        model: activeModel,
        url: activeURL,
        readOnly: readOnly,
        directoryLease: directoryLease
      )
    } catch {
      directoryLease.release()
      throw .unableToOpen
    }
    return CoreDataActiveStore(
      generation: manifest.activeGeneration,
      storeURL: activeURL,
      stack: stack
    )
  }

  static func resolve(
    directory: URL,
    activeModel: NSManagedObjectModel,
    recoveryModel: NSManagedObjectModel,
    activeAudit: @Sendable (NSManagedObjectContext) throws -> Void,
    recoveryAudit: @Sendable (NSManagedObjectContext) throws -> Void
  ) throws(CoreDataGenerationResolutionError) -> CoreDataGenerationResolution {
    let directoryLease: CoreDataDirectoryLease
    do {
      directoryLease = try CoreDataDirectoryLease.acquire(
        directory: directory,
        mode: .shared
      )
    } catch {
      throw .storeBusy
    }
    defer { directoryLease.release() }

    let attemptStore = CoreDataMigrationAttemptStore(directory: directory)
    do {
      return .migrationRecoveryRequired(try attemptStore.load())
    } catch CoreDataMigrationAttemptStoreError.missing {
      // No migration recovery blocks normal generation resolution.
    } catch {
      throw .migrationStateUnavailable
    }

    let manifestStore = StoreBindingManifestStore(directory: directory)
    let manifest: StoreBindingManifest
    do {
      manifest = try manifestStore.load()
    } catch {
      throw .manifestUnavailable
    }

    if verifies(
      generation: manifest.activeGeneration,
      directory: directory,
      model: activeModel,
      audit: activeAudit
    ) {
      return .active(manifest.activeGeneration)
    }

    guard let recoveryGeneration = manifest.recoveryGeneration,
      verifies(
        generation: recoveryGeneration,
        directory: directory,
        model: recoveryModel,
        audit: recoveryAudit
      )
    else {
      throw .noUsableGeneration
    }

    return .recoveryRequired(
      failedActive: manifest.activeGeneration,
      verifiedRecovery: recoveryGeneration
    )
  }

  private static func verifies(
    generation: StoreGeneration,
    directory: URL,
    model: NSManagedObjectModel,
    audit: @Sendable (NSManagedObjectContext) throws -> Void
  ) -> Bool {
    let url = generation.storeURL(in: directory)
    guard FileManager.default.fileExists(atPath: url.path) else { return false }
    do {
      let stack = try CoreDataStoreStack.openWithinDirectoryLease(
        model: model,
        url: url,
        readOnly: true
      )
      defer { try? stack.close() }
      let context = stack.context
      try context.performAndWait {
        try audit(context)
      }
      return true
    } catch {
      return false
    }
  }
}
