import CoreData
import Foundation

public enum CoreDataTrackerCandidateFactoryError: Error, Equatable, Sendable {
  case canonicalRootUnavailable
  case storeBusy
  case preflightUnreadable
  case unrecognizedArtifacts
}

public enum CoreDataTrackerLegacyReviewError: Error, Equatable, Sendable {
  case reviewConsumed
  case familyChanged
  case deletionUnavailable
}

public enum CoreDataTrackerFirstInstallError: Error, Equatable, Sendable {
  case authorizationConsumed
  case stateChanged
  case modelUnavailable
  case unableToCreateGeneration
  case unableToPublishManifest
  case unableToOpenPublishedGeneration
}

enum CoreDataTrackerFirstInstallBoundary: Equatable, Sendable {
  case attemptPublished
  case generationPrepared
  case manifestPublished
  case attemptRemoved
}

public enum CoreDataTrackerMigrationAuthorizationError: Error, Equatable, Sendable {
  case authorizationConsumed
  case migrationFailed
  case migratedGenerationUnavailable
}

public enum CoreDataTrackerMigrationRecoveryError: Error, Equatable, Sendable {
  case recoveryConsumed
  case recoveryFailed
  case nextStateUnavailable
}

public enum CoreDataTrackerGenerationRecoveryError: Error, Equatable, Sendable {
  case recoveryConsumed
  case recoveryUnavailable
  case stateChanged
  case recoveryAuditFailed
  case manifestCommitFailed
  case recoveredGenerationUnavailable
}

public enum CoreDataTrackerCandidatePreparation: Sendable {
  case legacyReviewRequired(CoreDataTrackerLegacyReview)
  case firstInstallRequired(CoreDataTrackerFirstInstallAuthorization)
  case migrationRequired(CoreDataTrackerMigrationAuthorization)
  case migrationRecoveryRequired(CoreDataTrackerMigrationRecovery)
  case generationRecoveryRequired(CoreDataTrackerGenerationRecovery)
  case protectedDataUnavailable(CoreDataTrackerProtectedDataRetry)
  case ready(CoreDataTrackerStore)
}

public final class CoreDataTrackerLegacyReview: @unchecked Sendable {
  public let memberNames: [String]

  fileprivate let canonicalRoot: URL
  fileprivate let directoryLease: CoreDataDirectoryLease
  private let fingerprint: CoreDataLegacyStoreFamilyFingerprint
  private let lifecycleLock = NSLock()
  private var isActive = true

  fileprivate init(
    memberNames: [String],
    canonicalRoot: URL,
    directoryLease: CoreDataDirectoryLease,
    fingerprint: CoreDataLegacyStoreFamilyFingerprint
  ) {
    self.memberNames = memberNames
    self.canonicalRoot = canonicalRoot
    self.directoryLease = directoryLease
    self.fingerprint = fingerprint
  }

  public func cancel() {
    guard consumeIfActive() else { return }
    directoryLease.release()
  }

  public func confirmDeletion() throws(CoreDataTrackerLegacyReviewError) {
    guard consumeIfActive() else { throw .reviewConsumed }
    defer { directoryLease.release() }
    do {
      try fingerprint.delete(directory: canonicalRoot)
    } catch CoreDataLegacyStoreFamilyFingerprint.Failure.identityMismatch,
      CoreDataLegacyStoreFamilyFingerprint.Failure.invalidMember
    {
      throw .familyChanged
    } catch {
      throw .deletionUnavailable
    }
  }

  deinit {
    cancel()
  }

  private func consumeIfActive() -> Bool {
    lifecycleLock.lock()
    defer { lifecycleLock.unlock() }
    guard isActive else { return false }
    isActive = false
    return true
  }
}

public final class CoreDataTrackerFirstInstallAuthorization: @unchecked Sendable {
  fileprivate let canonicalRoot: URL
  fileprivate let directoryLease: CoreDataDirectoryLease
  private let now: @Sendable () -> Date
  private let timeZone: TimeZone
  private let projectionLimit: Int
  private let fetchBatchSize: Int
  private let expectedAttempt: CoreDataFirstInstallAttempt?
  private let onBoundary: @Sendable (CoreDataTrackerFirstInstallBoundary) throws -> Void
  private let lifecycleLock = NSLock()
  private var isActive = true

  fileprivate init(
    canonicalRoot: URL,
    directoryLease: CoreDataDirectoryLease,
    now: @escaping @Sendable () -> Date,
    timeZone: TimeZone,
    projectionLimit: Int,
    fetchBatchSize: Int,
    expectedAttempt: CoreDataFirstInstallAttempt?,
    onBoundary: @escaping @Sendable (CoreDataTrackerFirstInstallBoundary) throws -> Void
  ) {
    self.canonicalRoot = canonicalRoot
    self.directoryLease = directoryLease
    self.now = now
    self.timeZone = timeZone
    self.projectionLimit = projectionLimit
    self.fetchBatchSize = fetchBatchSize
    self.expectedAttempt = expectedAttempt
    self.onBoundary = onBoundary
  }

  public func cancel() {
    guard consumeIfActive() else { return }
    directoryLease.release()
  }

  public func install() throws(CoreDataTrackerFirstInstallError) -> CoreDataTrackerStore {
    guard consumeIfActive() else { throw .authorizationConsumed }
    var releasedExclusiveLease = false
    defer {
      if !releasedExclusiveLease {
        directoryLease.release()
      }
    }

    let entryNames: Set<String>
    do {
      entryNames = Set(
        try FileManager.default.contentsOfDirectory(atPath: canonicalRoot.path)
      )
    } catch {
      throw .stateChanged
    }
    let generation = expectedAttempt?.generation ?? StoreGeneration(1)
    var allowedNames: Set<String> = [".downtimed-store.lock"]
    if expectedAttempt != nil {
      allowedNames.insert(CoreDataFirstInstallAttemptStore.fileName)
      for member in CoreDataSQLiteStoreFamily.members(
        at: generation.storeURL(in: canonicalRoot)
      ) {
        allowedNames.insert(member.url.lastPathComponent)
      }
    }
    guard entryNames.subtracting(allowedNames).isEmpty else {
      throw .stateChanged
    }

    let model: NSManagedObjectModel
    do {
      model = try CoreDataTrackerModelAudit.loadCheckedInModel(version: .v2)
    } catch {
      throw .modelUnavailable
    }

    let attempt: CoreDataFirstInstallAttempt
    if let expectedAttempt {
      do {
        guard
          try CoreDataFirstInstallAttemptStore(directory: canonicalRoot).load()
            == expectedAttempt
        else {
          throw CoreDataTrackerFirstInstallError.stateChanged
        }
        attempt = expectedAttempt
      } catch let error as CoreDataTrackerFirstInstallError {
        throw error
      } catch {
        throw .stateChanged
      }
    } else {
      attempt = CoreDataFirstInstallAttempt(generation: generation)
      do {
        try CoreDataFirstInstallAttemptStore(directory: canonicalRoot).save(attempt)
        try onBoundary(.attemptPublished)
      } catch {
        throw .unableToCreateGeneration
      }
    }

    let storeURL = generation.storeURL(in: canonicalRoot)
    do {
      if !CoreDataSQLiteStoreFamily.isOccupied(at: storeURL) {
        let stack = try CoreDataStoreStack.openWithinDirectoryLease(
          model: model,
          url: storeURL,
          readOnly: false
        )
        try stack.initializeQueryGenerationForReadOnlyAccess()
        try stack.close()
      } else {
        let stack = try CoreDataStoreStack.openWithinDirectoryLease(
          model: model,
          url: storeURL,
          readOnly: true
        )
        try stack.context.performAndWait {
          guard
            let openedModel = stack.context.persistentStoreCoordinator?.managedObjectModel
          else {
            throw CoreDataTrackerModelAuditError.schemaMismatch
          }
          try CoreDataTrackerModelAudit.audit(openedModel, version: .v2)
        }
        try stack.close()
      }
      try CoreDataSQLiteStoreFamily.applyAndVerifyProtectionToMaterializedMembers(
        at: storeURL
      )
      try onBoundary(.generationPrepared)
    } catch {
      throw .unableToCreateGeneration
    }

    do {
      try StoreBindingManifestStore(directory: canonicalRoot).save(
        StoreBindingManifest(
          activeGeneration: generation,
          recoveryGeneration: nil
        )
      )
      try CoreDataFileProtection.applyAndVerify(
        to: canonicalRoot.appending(path: "store-binding.json")
      )
      try onBoundary(.manifestPublished)
      try CoreDataFirstInstallAttemptStore(directory: canonicalRoot).remove()
      try onBoundary(.attemptRemoved)
    } catch {
      throw .unableToPublishManifest
    }

    directoryLease.release()
    releasedExclusiveLease = true

    let activeStore: CoreDataActiveStore
    do {
      activeStore = try CoreDataGenerationResolver.openActive(
        directory: canonicalRoot,
        activeModel: model,
        activeAudit: { context in
          guard let openedModel = context.persistentStoreCoordinator?.managedObjectModel else {
            throw CoreDataTrackerModelAuditError.schemaMismatch
          }
          try CoreDataTrackerModelAudit.audit(openedModel, version: .v2)
        }
      )
    } catch {
      throw .unableToOpenPublishedGeneration
    }

    do {
      return try CoreDataTrackerStore.openResolved(
        activeStore: activeStore,
        now: now,
        timeZone: timeZone,
        projectionLimit: projectionLimit,
        fetchBatchSize: fetchBatchSize
      )
    } catch {
      try? activeStore.stack.close()
      throw .unableToOpenPublishedGeneration
    }
  }

  deinit {
    cancel()
  }

  private func consumeIfActive() -> Bool {
    lifecycleLock.lock()
    defer { lifecycleLock.unlock() }
    guard isActive else { return false }
    isActive = false
    return true
  }
}

public final class CoreDataTrackerMigrationAuthorization: @unchecked Sendable {
  public let sourceGeneration: StoreGeneration
  public let destinationGeneration: StoreGeneration

  private let configuration: CoreDataTrackerCandidateFactory.Configuration
  private let lifecycleLock = NSLock()
  private var isActive = true

  fileprivate init(
    configuration: CoreDataTrackerCandidateFactory.Configuration,
    sourceGeneration: StoreGeneration,
    destinationGeneration: StoreGeneration
  ) {
    self.configuration = configuration
    self.sourceGeneration = sourceGeneration
    self.destinationGeneration = destinationGeneration
  }

  public func cancel() {
    _ = consumeIfActive()
  }

  public func migrate()
    throws(CoreDataTrackerMigrationAuthorizationError) -> CoreDataTrackerStore
  {
    guard consumeIfActive() else { throw .authorizationConsumed }
    do {
      let receipt = try CoreDataTrackerV1ToV2MigrationPlan.migrate(
        directory: configuration.canonicalRoot,
        from: sourceGeneration,
        to: destinationGeneration,
        audit: { _ in }
      )
      guard receipt.previousGeneration == sourceGeneration,
        receipt.activeGeneration == destinationGeneration
      else {
        throw CoreDataTrackerMigrationAuthorizationError.migrationFailed
      }
    } catch {
      throw .migrationFailed
    }

    do {
      let preparation = try CoreDataTrackerCandidateFactory.prepare(
        configuration: configuration
      )
      guard case .ready(let store) = preparation else {
        throw CoreDataTrackerMigrationAuthorizationError.migratedGenerationUnavailable
      }
      return store
    } catch {
      throw .migratedGenerationUnavailable
    }
  }

  private func consumeIfActive() -> Bool {
    lifecycleLock.lock()
    defer { lifecycleLock.unlock() }
    guard isActive else { return false }
    isActive = false
    return true
  }
}

public final class CoreDataTrackerMigrationRecovery: @unchecked Sendable {
  public let sourceGeneration: StoreGeneration
  public let destinationGeneration: StoreGeneration
  public let phase: CoreDataMigrationAttemptPhase

  private let configuration: CoreDataTrackerCandidateFactory.Configuration
  private let expectedAttempt: CoreDataMigrationAttempt
  private let lifecycleLock = NSLock()
  private var isActive = true

  fileprivate init(
    configuration: CoreDataTrackerCandidateFactory.Configuration,
    expectedAttempt: CoreDataMigrationAttempt
  ) {
    self.configuration = configuration
    self.expectedAttempt = expectedAttempt
    sourceGeneration = expectedAttempt.sourceGeneration
    destinationGeneration = expectedAttempt.destinationGeneration
    phase = expectedAttempt.phase
  }

  public func discard()
    throws(CoreDataTrackerMigrationRecoveryError) -> CoreDataTrackerCandidatePreparation
  {
    guard consumeIfActive() else { throw .recoveryConsumed }
    do {
      try CoreDataTrackerV1ToV2MigrationPlan.discardUnbound(
        directory: configuration.canonicalRoot,
        expectedAttempt: expectedAttempt,
        sourceAudit: { _ in }
      )
    } catch {
      throw .recoveryFailed
    }
    do {
      return try CoreDataTrackerCandidateFactory.prepare(configuration: configuration)
    } catch {
      throw .nextStateUnavailable
    }
  }

  public func adoptVerified()
    throws(CoreDataTrackerMigrationRecoveryError) -> CoreDataTrackerStore
  {
    guard consumeIfActive() else { throw .recoveryConsumed }
    do {
      _ = try CoreDataTrackerV1ToV2MigrationPlan.adoptVerified(
        directory: configuration.canonicalRoot,
        expectedAttempt: expectedAttempt,
        sourceAudit: { _ in },
        destinationAudit: { _ in }
      )
    } catch {
      throw .recoveryFailed
    }
    do {
      let preparation = try CoreDataTrackerCandidateFactory.prepare(
        configuration: configuration
      )
      guard case .ready(let store) = preparation else {
        throw CoreDataTrackerMigrationRecoveryError.nextStateUnavailable
      }
      return store
    } catch {
      throw .nextStateUnavailable
    }
  }

  public func cancel() {
    _ = consumeIfActive()
  }

  private func consumeIfActive() -> Bool {
    lifecycleLock.lock()
    defer { lifecycleLock.unlock() }
    guard isActive else { return false }
    isActive = false
    return true
  }
}

public final class CoreDataTrackerGenerationRecovery: @unchecked Sendable {
  public let failedGeneration: StoreGeneration
  public let recoveryGeneration: StoreGeneration?

  private let configuration: CoreDataTrackerCandidateFactory.Configuration
  private let expectedManifest: StoreBindingManifest
  private let lifecycleLock = NSLock()
  private var isActive = true

  fileprivate init(
    configuration: CoreDataTrackerCandidateFactory.Configuration,
    expectedManifest: StoreBindingManifest
  ) {
    self.configuration = configuration
    self.expectedManifest = expectedManifest
    failedGeneration = expectedManifest.activeGeneration
    recoveryGeneration = expectedManifest.recoveryGeneration
  }

  public func activateRecoveryGeneration()
    throws(CoreDataTrackerGenerationRecoveryError) -> CoreDataTrackerStore
  {
    guard consumeIfActive() else { throw .recoveryConsumed }
    guard let recoveryGeneration else { throw .recoveryUnavailable }

    let lease: CoreDataDirectoryLease
    do {
      lease = try CoreDataDirectoryLease.acquire(
        directory: configuration.canonicalRoot,
        mode: .exclusive
      )
    } catch {
      throw .stateChanged
    }
    defer { lease.release() }

    do {
      guard
        try StoreBindingManifestStore(directory: configuration.canonicalRoot).load()
          == expectedManifest
      else {
        throw CoreDataTrackerGenerationRecoveryError.stateChanged
      }
    } catch let error as CoreDataTrackerGenerationRecoveryError {
      throw error
    } catch {
      throw .stateChanged
    }

    let model: NSManagedObjectModel
    do {
      model = try CoreDataTrackerModelAudit.loadCheckedInModel(version: .v2)
      let stack = try CoreDataStoreStack.openWithinDirectoryLease(
        model: model,
        url: recoveryGeneration.storeURL(in: configuration.canonicalRoot),
        readOnly: true
      )
      do {
        try stack.context.performAndWait {
          guard
            let openedModel = stack.context.persistentStoreCoordinator?.managedObjectModel
          else {
            throw CoreDataTrackerModelAuditError.schemaMismatch
          }
          try CoreDataTrackerModelAudit.audit(openedModel, version: .v2)
        }
        try stack.close()
      } catch {
        try? stack.close()
        throw error
      }
    } catch {
      throw .recoveryAuditFailed
    }

    let recoveredManifest = StoreBindingManifest(
      activeGeneration: recoveryGeneration,
      recoveryGeneration: failedGeneration
    )
    do {
      let manifestStore = StoreBindingManifestStore(directory: configuration.canonicalRoot)
      try manifestStore.save(recoveredManifest)
      guard try manifestStore.load() == recoveredManifest else {
        throw StoreBindingManifestError.unreadable
      }
    } catch {
      throw .manifestCommitFailed
    }

    lease.release()
    do {
      let preparation = try CoreDataTrackerCandidateFactory.prepare(
        configuration: configuration
      )
      guard case .ready(let store) = preparation else {
        throw CoreDataTrackerGenerationRecoveryError.recoveredGenerationUnavailable
      }
      return store
    } catch {
      throw .recoveredGenerationUnavailable
    }
  }

  public func cancel() {
    _ = consumeIfActive()
  }

  private func consumeIfActive() -> Bool {
    lifecycleLock.lock()
    defer { lifecycleLock.unlock() }
    guard isActive else { return false }
    isActive = false
    return true
  }
}

public final class CoreDataTrackerProtectedDataRetry: Sendable {
  private let configuration: CoreDataTrackerCandidateFactory.Configuration

  fileprivate init(configuration: CoreDataTrackerCandidateFactory.Configuration) {
    self.configuration = configuration
  }

  public func retry()
    throws(CoreDataTrackerCandidateFactoryError) -> CoreDataTrackerCandidatePreparation
  {
    try CoreDataTrackerCandidateFactory.prepare(configuration: configuration)
  }
}

public enum CoreDataTrackerCandidateFactory {
  public struct Configuration: Sendable {
    fileprivate let canonicalRoot: URL
    fileprivate let createCanonicalRootIfMissing: Bool
    fileprivate let isProtectedDataAvailable: @Sendable () -> Bool
    fileprivate let firstInstallBoundaryObserver:
      @Sendable (CoreDataTrackerFirstInstallBoundary) throws -> Void
    fileprivate let now: @Sendable () -> Date
    fileprivate let timeZone: TimeZone
    fileprivate let projectionLimit: Int
    fileprivate let fetchBatchSize: Int

    init(
      testingCanonicalRoot: URL,
      isProtectedDataAvailable: @escaping @Sendable () -> Bool = { true },
      now: @escaping @Sendable () -> Date = { .now },
      timeZone: TimeZone = .current,
      projectionLimit: Int = 500,
      fetchBatchSize: Int = 50,
      firstInstallBoundaryObserver:
        @escaping @Sendable (CoreDataTrackerFirstInstallBoundary) throws -> Void = { _ in }
    ) {
      canonicalRoot = testingCanonicalRoot.standardizedFileURL
      createCanonicalRootIfMissing = false
      self.isProtectedDataAvailable = isProtectedDataAvailable
      self.firstInstallBoundaryObserver = firstInstallBoundaryObserver
      self.now = now
      self.timeZone = timeZone
      self.projectionLimit = projectionLimit
      self.fetchBatchSize = fetchBatchSize
    }

    static func production(
      isProtectedDataAvailable: @escaping @Sendable () -> Bool,
      now: @escaping @Sendable () -> Date = { .now },
      timeZone: TimeZone = .current,
      projectionLimit: Int = 500,
      fetchBatchSize: Int = 50
    ) throws(CoreDataTrackerCandidateFactoryError) -> Self {
      let applicationSupport: URL
      do {
        applicationSupport = try FileManager.default.url(
          for: .applicationSupportDirectory,
          in: .userDomainMask,
          appropriateFor: nil,
          create: false
        )
      } catch {
        throw .canonicalRootUnavailable
      }
      return production(
        applicationSupportDirectory: applicationSupport,
        isProtectedDataAvailable: isProtectedDataAvailable,
        now: now,
        timeZone: timeZone,
        projectionLimit: projectionLimit,
        fetchBatchSize: fetchBatchSize
      )
    }

    static func production(
      applicationSupportDirectory: URL,
      isProtectedDataAvailable: @escaping @Sendable () -> Bool,
      now: @escaping @Sendable () -> Date = { .now },
      timeZone: TimeZone = .current,
      projectionLimit: Int = 500,
      fetchBatchSize: Int = 50
    ) -> Self {
      Self(
        canonicalRoot: applicationSupportDirectory.appending(
          path: "DownTimed",
          directoryHint: .isDirectory
        ),
        createCanonicalRootIfMissing: true,
        isProtectedDataAvailable: isProtectedDataAvailable,
        now: now,
        timeZone: timeZone,
        projectionLimit: projectionLimit,
        fetchBatchSize: fetchBatchSize,
        firstInstallBoundaryObserver: { _ in }
      )
    }

    private init(
      canonicalRoot: URL,
      createCanonicalRootIfMissing: Bool,
      isProtectedDataAvailable: @escaping @Sendable () -> Bool,
      now: @escaping @Sendable () -> Date,
      timeZone: TimeZone,
      projectionLimit: Int,
      fetchBatchSize: Int,
      firstInstallBoundaryObserver:
        @escaping @Sendable (CoreDataTrackerFirstInstallBoundary) throws -> Void
    ) {
      self.canonicalRoot = canonicalRoot.standardizedFileURL
      self.createCanonicalRootIfMissing = createCanonicalRootIfMissing
      self.isProtectedDataAvailable = isProtectedDataAvailable
      self.firstInstallBoundaryObserver = firstInstallBoundaryObserver
      self.now = now
      self.timeZone = timeZone
      self.projectionLimit = projectionLimit
      self.fetchBatchSize = fetchBatchSize
    }
  }

  private static let leaseFileName = ".downtimed-store.lock"
  private static let legacyBaseName = "DownTimedLocal.store"
  private static let legacySuffixes = ["", "-wal", "-shm", "-journal"]

  public static func prepare(
    configuration: Configuration
  ) throws(CoreDataTrackerCandidateFactoryError) -> CoreDataTrackerCandidatePreparation {
    guard configuration.isProtectedDataAvailable() else {
      return .protectedDataUnavailable(
        CoreDataTrackerProtectedDataRetry(configuration: configuration)
      )
    }

    let canonicalRoot = configuration.canonicalRoot
    if configuration.createCanonicalRootIfMissing {
      do {
        try FileManager.default.createDirectory(
          at: canonicalRoot,
          withIntermediateDirectories: true
        )
        try CoreDataFileProtection.applyAndVerify(to: canonicalRoot)
      } catch {
        throw .canonicalRootUnavailable
      }
    }
    var isDirectory: ObjCBool = false
    guard
      FileManager.default.fileExists(
        atPath: canonicalRoot.path,
        isDirectory: &isDirectory
      ),
      isDirectory.boolValue
    else {
      throw .canonicalRootUnavailable
    }

    let directoryLease: CoreDataDirectoryLease
    do {
      directoryLease = try CoreDataDirectoryLease.acquire(
        directory: canonicalRoot,
        mode: .exclusive
      )
    } catch {
      throw .storeBusy
    }

    var entryNames: Set<String>
    do {
      entryNames = Set(
        try FileManager.default.contentsOfDirectory(atPath: canonicalRoot.path)
      )
    } catch {
      directoryLease.release()
      throw .preflightUnreadable
    }

    let legacyMemberNames = legacySuffixes.compactMap { suffix in
      let name = legacyBaseName + suffix
      return entryNames.contains(name) ? name : nil
    }
    if !legacyMemberNames.isEmpty {
      guard !entryNames.contains(CoreDataFirstInstallAttemptStore.fileName) else {
        directoryLease.release()
        throw .unrecognizedArtifacts
      }
      let fingerprint: CoreDataLegacyStoreFamilyFingerprint
      do {
        fingerprint = try CoreDataLegacyStoreFamilyFingerprint.capture(
          directory: canonicalRoot,
          memberNames: legacyMemberNames
        )
      } catch {
        directoryLease.release()
        throw .preflightUnreadable
      }
      return .legacyReviewRequired(
        CoreDataTrackerLegacyReview(
          memberNames: legacyMemberNames,
          canonicalRoot: canonicalRoot,
          directoryLease: directoryLease,
          fingerprint: fingerprint
        )
      )
    }

    if entryNames.contains(CoreDataFirstInstallAttemptStore.fileName) {
      let attempt: CoreDataFirstInstallAttempt
      do {
        attempt = try CoreDataFirstInstallAttemptStore(directory: canonicalRoot).load()
      } catch {
        directoryLease.release()
        throw .preflightUnreadable
      }
      guard attempt.generation == StoreGeneration(1) else {
        directoryLease.release()
        throw .preflightUnreadable
      }

      let firstInstallManifestURL = canonicalRoot.appending(
        path: StoreBindingManifestStore.fileName
      )
      var allowedNames: Set<String> = [
        leaseFileName,
        CoreDataFirstInstallAttemptStore.fileName,
      ]
      for member in CoreDataSQLiteStoreFamily.members(
        at: attempt.generation.storeURL(in: canonicalRoot)
      ) {
        allowedNames.insert(member.url.lastPathComponent)
      }

      if FileManager.default.fileExists(atPath: firstInstallManifestURL.path) {
        let manifest: StoreBindingManifest
        do {
          manifest = try StoreBindingManifestStore(directory: canonicalRoot).load()
        } catch {
          directoryLease.release()
          throw .preflightUnreadable
        }
        guard
          manifest
            == StoreBindingManifest(
              activeGeneration: attempt.generation,
              recoveryGeneration: nil
            )
        else {
          directoryLease.release()
          throw .preflightUnreadable
        }
        allowedNames.insert(StoreBindingManifestStore.fileName)
        guard entryNames.subtracting(allowedNames).isEmpty else {
          directoryLease.release()
          throw .unrecognizedArtifacts
        }
        do {
          try CoreDataFirstInstallAttemptStore(directory: canonicalRoot).remove()
        } catch {
          directoryLease.release()
          throw .preflightUnreadable
        }
        entryNames.remove(CoreDataFirstInstallAttemptStore.fileName)
      } else {
        guard entryNames.subtracting(allowedNames).isEmpty else {
          directoryLease.release()
          throw .unrecognizedArtifacts
        }
        return .firstInstallRequired(
          CoreDataTrackerFirstInstallAuthorization(
            canonicalRoot: canonicalRoot,
            directoryLease: directoryLease,
            now: configuration.now,
            timeZone: configuration.timeZone,
            projectionLimit: configuration.projectionLimit,
            fetchBatchSize: configuration.fetchBatchSize,
            expectedAttempt: attempt,
            onBoundary: configuration.firstInstallBoundaryObserver
          )
        )
      }
    }

    let nonLeaseEntries = entryNames.subtracting([leaseFileName])
    if nonLeaseEntries.isEmpty {
      return .firstInstallRequired(
        CoreDataTrackerFirstInstallAuthorization(
          canonicalRoot: canonicalRoot,
          directoryLease: directoryLease,
          now: configuration.now,
          timeZone: configuration.timeZone,
          projectionLimit: configuration.projectionLimit,
          fetchBatchSize: configuration.fetchBatchSize,
          expectedAttempt: nil,
          onBoundary: configuration.firstInstallBoundaryObserver
        )
      )
    }

    let manifestURL = canonicalRoot.appending(path: StoreBindingManifestStore.fileName)
    guard FileManager.default.fileExists(atPath: manifestURL.path) else {
      directoryLease.release()
      throw .unrecognizedArtifacts
    }

    let manifest: StoreBindingManifest
    do {
      manifest = try StoreBindingManifestStore(directory: canonicalRoot).load()
    } catch {
      directoryLease.release()
      throw .preflightUnreadable
    }

    let pendingAttempt: CoreDataMigrationAttempt?
    if entryNames.contains(CoreDataMigrationAttemptStore.fileName) {
      do {
        pendingAttempt = try CoreDataMigrationAttemptStore(
          directory: canonicalRoot
        ).load()
      } catch {
        directoryLease.release()
        throw .preflightUnreadable
      }
      guard let pendingAttempt,
        pendingAttempt.planIdentity == CoreDataTrackerV1ToV2MigrationPlan.identity
      else {
        directoryLease.release()
        throw .preflightUnreadable
      }
      let stillUnbound =
        manifest.activeGeneration == pendingAttempt.sourceGeneration
        && manifest.recoveryGeneration != pendingAttempt.destinationGeneration
      let alreadyBound =
        manifest.activeGeneration == pendingAttempt.destinationGeneration
        && manifest.recoveryGeneration == pendingAttempt.sourceGeneration
      guard stillUnbound || alreadyBound else {
        directoryLease.release()
        throw .preflightUnreadable
      }
    } else {
      pendingAttempt = nil
    }

    var allowedNames: Set<String> = [leaseFileName, StoreBindingManifestStore.fileName]
    let boundGenerations = [
      manifest.activeGeneration,
      manifest.recoveryGeneration,
    ].compactMap { $0 }
    for generation in boundGenerations {
      for member in CoreDataSQLiteStoreFamily.members(
        at: generation.storeURL(in: canonicalRoot)
      ) {
        allowedNames.insert(member.url.lastPathComponent)
      }
    }
    if let pendingAttempt {
      allowedNames.insert(CoreDataMigrationAttemptStore.fileName)
      allowedNames.insert(
        CoreDataMigrationOwnedDestination.stagingDirectoryURL(
          for: pendingAttempt,
          directory: canonicalRoot
        ).lastPathComponent
      )
      for member in CoreDataSQLiteStoreFamily.members(
        at: pendingAttempt.destinationGeneration.storeURL(in: canonicalRoot)
      ) {
        allowedNames.insert(member.url.lastPathComponent)
      }
      for member in CoreDataSQLiteStoreFamily.members(
        at: CoreDataSQLiteStoreQuarantine.storeURL(
          for: pendingAttempt,
          directory: canonicalRoot
        )
      ) {
        allowedNames.insert(member.url.lastPathComponent)
      }
    }
    guard entryNames.subtracting(allowedNames).isEmpty else {
      directoryLease.release()
      throw .unrecognizedArtifacts
    }

    if let pendingAttempt {
      directoryLease.release()
      return .migrationRecoveryRequired(
        CoreDataTrackerMigrationRecovery(
          configuration: configuration,
          expectedAttempt: pendingAttempt
        )
      )
    }

    let v1Model: NSManagedObjectModel
    let v2Model: NSManagedObjectModel
    do {
      v1Model = try CoreDataTrackerModelAudit.loadCheckedInModel(version: .v1)
      v2Model = try CoreDataTrackerModelAudit.loadCheckedInModel(version: .v2)
    } catch {
      directoryLease.release()
      throw .preflightUnreadable
    }

    let activeStoreURL = manifest.activeGeneration.storeURL(in: canonicalRoot)
    let activeMetadata: [String: Any]
    do {
      activeMetadata = try NSPersistentStoreCoordinator.metadataForPersistentStore(
        type: .sqlite,
        at: activeStoreURL,
        options: CoreDataFileProtection.persistentStoreOptions(readOnly: true)
      )
    } catch {
      directoryLease.release()
      return try resolveBoundV2(
        configuration: configuration,
        expectedManifest: manifest,
        model: v2Model
      )
    }

    let isV1 = v1Model.isConfiguration(
      withName: nil,
      compatibleWithStoreMetadata: activeMetadata
    )
    let isV2 = v2Model.isConfiguration(
      withName: nil,
      compatibleWithStoreMetadata: activeMetadata
    )
    if isV1, !isV2 {
      guard manifest.activeGeneration.rawValue < Int.max else {
        directoryLease.release()
        throw .preflightUnreadable
      }
      let destinationGeneration = StoreGeneration(manifest.activeGeneration.rawValue + 1)
      directoryLease.release()
      return .migrationRequired(
        CoreDataTrackerMigrationAuthorization(
          configuration: configuration,
          sourceGeneration: manifest.activeGeneration,
          destinationGeneration: destinationGeneration
        )
      )
    }
    guard isV2 else {
      directoryLease.release()
      throw .preflightUnreadable
    }

    directoryLease.release()
    return try resolveBoundV2(
      configuration: configuration,
      expectedManifest: manifest,
      model: v2Model
    )
  }

  private static func resolveBoundV2(
    configuration: Configuration,
    expectedManifest: StoreBindingManifest,
    model: NSManagedObjectModel
  ) throws(CoreDataTrackerCandidateFactoryError) -> CoreDataTrackerCandidatePreparation {
    let audit: @Sendable (NSManagedObjectContext) throws -> Void = { context in
      guard let openedModel = context.persistentStoreCoordinator?.managedObjectModel else {
        throw CoreDataTrackerModelAuditError.schemaMismatch
      }
      try CoreDataTrackerModelAudit.audit(openedModel, version: .v2)
    }
    let resolution: CoreDataGenerationResolution
    do {
      resolution = try CoreDataGenerationResolver.resolve(
        directory: configuration.canonicalRoot,
        activeModel: model,
        recoveryModel: model,
        activeAudit: audit,
        recoveryAudit: audit
      )
    } catch {
      throw .preflightUnreadable
    }

    switch resolution {
    case .active(let generation):
      guard generation == expectedManifest.activeGeneration else {
        throw .preflightUnreadable
      }
      break
    case .recoveryRequired(let failedActive, let verifiedRecovery):
      guard
        failedActive == expectedManifest.activeGeneration,
        verifiedRecovery == expectedManifest.recoveryGeneration
      else {
        throw .preflightUnreadable
      }
      return .generationRecoveryRequired(
        CoreDataTrackerGenerationRecovery(
          configuration: configuration,
          expectedManifest: expectedManifest
        )
      )
    case .migrationRecoveryRequired:
      throw .preflightUnreadable
    }

    let activeStore: CoreDataActiveStore
    do {
      activeStore = try CoreDataGenerationResolver.openActive(
        directory: configuration.canonicalRoot,
        activeModel: model,
        activeAudit: audit
      )
    } catch {
      throw .preflightUnreadable
    }

    do {
      return .ready(
        try CoreDataTrackerStore.openResolved(
          activeStore: activeStore,
          now: configuration.now,
          timeZone: configuration.timeZone,
          projectionLimit: configuration.projectionLimit,
          fetchBatchSize: configuration.fetchBatchSize
        )
      )
    } catch {
      try? activeStore.stack.close()
      throw .preflightUnreadable
    }
  }
}
