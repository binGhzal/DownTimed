import CoreData
import Foundation

enum CoreDataGenerationRecoveryError: Error, Equatable, Sendable {
  case storeBusy
  case stateUnavailable
  case attemptMismatch
  case bindingMismatch
  case auditRejected
  case destinationIdentityMismatch
  case destinationIdentityUnavailable
  case manifestCommitFailed
  case finalizationFailed
  case discardFailed
}

enum CoreDataGenerationAdoptBoundary: Codable, Equatable, Sendable {
  case destinationMemberValidated(suffix: String)
  case destinationMemberPromoted(suffix: String)
  case stagingDirectoryValidated
  case stagingDirectoryQuarantined
  case destinationPromoted
  case adoptingStatePersisted
  case sourceAudited
  case destinationAuditCompleted
  case destinationAudited
  case manifestCommitted
  case stagingRemoved
  case attemptJournalRemoved
}

enum CoreDataGenerationDiscardBoundary: Codable, Equatable, Sendable {
  case discardingStatePersisted
  case destinationMemberValidated(suffix: String)
  case destinationMemberQuarantined(suffix: String)
  case destinationQuarantined
  case destinationRemoved
  case stagingRemoved
  case attemptJournalRemoved
}

enum CoreDataGenerationRecovery {
  static func adoptVerified(
    directory: URL,
    expectedAttempt: CoreDataMigrationAttempt,
    sourceModel: NSManagedObjectModel,
    destinationModel: NSManagedObjectModel,
    expectedPlanIdentity: CoreDataMigrationPlanIdentity? = nil,
    onBoundary: @Sendable (CoreDataGenerationAdoptBoundary) -> Void = { _ in },
    sourceAudit: @Sendable (NSManagedObjectContext) throws -> Void,
    destinationAudit: @Sendable (NSManagedObjectContext) throws -> Void
  ) throws(CoreDataGenerationRecoveryError) -> CoreDataGenerationMigrationReceipt {
    let lease = try exclusiveLease(directory: directory)
    defer { lease.release() }

    let attemptStore = CoreDataMigrationAttemptStore(directory: directory)
    var attempt = try loadExpectedAttempt(expectedAttempt, from: attemptStore)
    guard expectedPlanIdentity == nil || attempt.planIdentity == expectedPlanIdentity else {
      throw .attemptMismatch
    }
    let manifestStore = StoreBindingManifestStore(directory: directory)
    let manifest: StoreBindingManifest
    do {
      manifest = try manifestStore.load()
    } catch {
      throw .bindingMismatch
    }

    let alreadyBound =
      manifest.activeGeneration == attempt.destinationGeneration
      && manifest.recoveryGeneration == attempt.sourceGeneration
    let stillUnbound =
      manifest.activeGeneration == attempt.sourceGeneration
      && manifest.recoveryGeneration != attempt.destinationGeneration
    guard alreadyBound || stillUnbound else { throw .bindingMismatch }
    guard
      attempt.phase == .verified || attempt.phase == .adopting
        || (attempt.phase == .preparing && alreadyBound)
    else {
      throw .attemptMismatch
    }

    if attempt.phase == .verified {
      try prepareVerifiedDestination(
        attempt: attempt,
        directory: directory,
        onBoundary: onBoundary
      )
      onBoundary(.destinationPromoted)
      guard let adoptingAttempt = attempt.settingAdopting() else {
        throw .attemptMismatch
      }
      do {
        try attemptStore.save(adoptingAttempt)
        guard try attemptStore.load() == adoptingAttempt else {
          throw CoreDataMigrationAttemptStoreError.unreadable
        }
      } catch {
        throw .stateUnavailable
      }
      attempt = adoptingAttempt
      onBoundary(.adoptingStatePersisted)
    } else if attempt.phase == .adopting {
      try verifyAdoptingDestinationStoreUUID(
        attempt: attempt,
        directory: directory
      )
    }

    try verify(
      generation: attempt.sourceGeneration,
      directory: directory,
      model: sourceModel,
      audit: sourceAudit
    )
    onBoundary(.sourceAudited)
    try verify(
      generation: attempt.destinationGeneration,
      directory: directory,
      model: destinationModel,
      audit: destinationAudit
    )
    onBoundary(.destinationAuditCompleted)
    if attempt.phase == .adopting {
      attempt = try refreshAdoptingDestinationIdentity(
        attempt: attempt,
        directory: directory,
        attemptStore: attemptStore
      )
    }
    onBoundary(.destinationAudited)

    if stillUnbound {
      let nextManifest = StoreBindingManifest(
        activeGeneration: attempt.destinationGeneration,
        recoveryGeneration: attempt.sourceGeneration
      )
      do {
        try manifestStore.save(nextManifest)
        guard try manifestStore.load() == nextManifest else {
          throw StoreBindingManifestError.unreadable
        }
      } catch {
        throw .manifestCommitFailed
      }
      onBoundary(.manifestCommitted)
    }

    if attempt.phase == .preparing {
      guard
        CoreDataMigrationOwnedDestination.destroyStagingStore(
          for: attempt,
          directory: directory,
          model: destinationModel
        )
      else {
        throw .finalizationFailed
      }
      onBoundary(.stagingRemoved)
    }

    do {
      try attemptStore.remove()
    } catch {
      throw .finalizationFailed
    }
    onBoundary(.attemptJournalRemoved)
    return CoreDataGenerationMigrationReceipt(
      previousGeneration: attempt.sourceGeneration,
      activeGeneration: attempt.destinationGeneration,
      planIdentity: attempt.planIdentity
    )
  }

  static func discardUnbound(
    directory: URL,
    expectedAttempt: CoreDataMigrationAttempt,
    sourceModel: NSManagedObjectModel,
    destinationModel: NSManagedObjectModel,
    expectedPlanIdentity: CoreDataMigrationPlanIdentity? = nil,
    quarantineFileSystem: CoreDataSQLiteStoreQuarantineFileSystem = .live,
    quarantineSynchronizer: DurableControlFileSynchronizer = .live,
    sourceAudit: @Sendable (NSManagedObjectContext) throws -> Void,
    interruptAfter: @Sendable (CoreDataGenerationDiscardBoundary) -> Bool = { _ in false }
  ) throws(CoreDataGenerationRecoveryError) {
    let lease = try exclusiveLease(directory: directory)
    defer { lease.release() }

    let attemptStore = CoreDataMigrationAttemptStore(directory: directory)
    var attempt = try loadExpectedAttempt(expectedAttempt, from: attemptStore)
    guard expectedPlanIdentity == nil || attempt.planIdentity == expectedPlanIdentity else {
      throw .attemptMismatch
    }
    let manifestStore = StoreBindingManifestStore(directory: directory)
    let manifest: StoreBindingManifest
    do {
      manifest = try manifestStore.load()
    } catch {
      throw .bindingMismatch
    }
    guard manifest.activeGeneration == attempt.sourceGeneration,
      manifest.recoveryGeneration != attempt.destinationGeneration
    else {
      throw .bindingMismatch
    }

    try verify(
      generation: attempt.sourceGeneration,
      directory: directory,
      model: sourceModel,
      audit: sourceAudit
    )

    let destinationURL = attempt.destinationGeneration.storeURL(in: directory)
    switch attempt.phase {
    case .preparing:
      guard
        !CoreDataSQLiteStoreFamily.isOccupied(at: destinationURL)
      else {
        throw .destinationIdentityUnavailable
      }

    case .verified:
      try prepareVerifiedDestination(attempt: attempt, directory: directory)
      attempt = try persistDiscardingAttempt(
        from: attempt,
        in: attemptStore,
        interruptAfter: interruptAfter
      )

    case .adopting:
      try verifyAdoptingDestinationStoreUUID(
        attempt: attempt,
        directory: directory
      )
      try verify(
        generation: attempt.destinationGeneration,
        directory: directory,
        model: destinationModel,
        audit: { _ in }
      )
      attempt = try refreshAdoptingDestinationIdentity(
        attempt: attempt,
        directory: directory,
        attemptStore: attemptStore
      )
      attempt = try persistDiscardingAttempt(
        from: attempt,
        in: attemptStore,
        interruptAfter: interruptAfter
      )

    case .discarding:
      break
    }

    if attempt.phase == .discarding {
      do {
        try CoreDataMigrationOwnedDestination.destroyDiscardingDestination(
          for: attempt,
          directory: directory,
          fileSystem: quarantineFileSystem,
          synchronizer: quarantineSynchronizer,
          onBoundary: interruptAfter
        )
      } catch CoreDataMigrationOwnedDestinationError.identityMismatch {
        throw .destinationIdentityMismatch
      } catch {
        throw .discardFailed
      }
      try interruptIfRequested(.destinationRemoved, using: interruptAfter)
    }

    let stagingIsAbsent = CoreDataMigrationOwnedDestination.destroyStagingStore(
      for: attempt,
      directory: directory,
      model: destinationModel
    )
    try interruptIfRequested(.stagingRemoved, using: interruptAfter)
    guard stagingIsAbsent, !CoreDataSQLiteStoreFamily.isOccupied(at: destinationURL) else {
      throw .discardFailed
    }
    do {
      try attemptStore.remove()
    } catch {
      throw .finalizationFailed
    }
    try interruptIfRequested(.attemptJournalRemoved, using: interruptAfter)
  }

  private static func persistDiscardingAttempt(
    from attempt: CoreDataMigrationAttempt,
    in attemptStore: CoreDataMigrationAttemptStore,
    interruptAfter: @Sendable (CoreDataGenerationDiscardBoundary) -> Bool
  ) throws(CoreDataGenerationRecoveryError) -> CoreDataMigrationAttempt {
    guard let discardingAttempt = attempt.settingDiscarding() else {
      throw .attemptMismatch
    }
    do {
      try attemptStore.save(discardingAttempt)
      guard try attemptStore.load() == discardingAttempt else {
        throw CoreDataMigrationAttemptStoreError.unreadable
      }
    } catch {
      throw .stateUnavailable
    }
    try interruptIfRequested(.discardingStatePersisted, using: interruptAfter)
    return discardingAttempt
  }

  private static func interruptIfRequested(
    _ boundary: CoreDataGenerationDiscardBoundary,
    using interruption: @Sendable (CoreDataGenerationDiscardBoundary) -> Bool
  ) throws(CoreDataGenerationRecoveryError) {
    if interruption(boundary) {
      throw .discardFailed
    }
  }

  private static func exclusiveLease(
    directory: URL
  ) throws(CoreDataGenerationRecoveryError) -> CoreDataDirectoryLease {
    do {
      return try CoreDataDirectoryLease.acquire(directory: directory, mode: .exclusive)
    } catch {
      throw .storeBusy
    }
  }

  private static func loadExpectedAttempt(
    _ expected: CoreDataMigrationAttempt,
    from store: CoreDataMigrationAttemptStore
  ) throws(CoreDataGenerationRecoveryError) -> CoreDataMigrationAttempt {
    let actual: CoreDataMigrationAttempt
    do {
      actual = try store.load()
    } catch {
      throw .stateUnavailable
    }
    guard actual == expected else { throw .attemptMismatch }
    return actual
  }

  private static func verify(
    generation: StoreGeneration,
    directory: URL,
    model: NSManagedObjectModel,
    audit: @Sendable (NSManagedObjectContext) throws -> Void
  ) throws(CoreDataGenerationRecoveryError) {
    do {
      let stack = try CoreDataStoreStack.openWithinDirectoryLease(
        model: model,
        url: generation.storeURL(in: directory),
        readOnly: true
      )
      do {
        let context = stack.context
        try context.performAndWait {
          try audit(context)
        }
        try stack.close()
      } catch {
        try? stack.close()
        throw error
      }
    } catch {
      throw .auditRejected
    }
  }

  private static func verifyDestinationIdentity(
    attempt: CoreDataMigrationAttempt,
    directory: URL
  ) throws(CoreDataGenerationRecoveryError) {
    guard let expected = attempt.destinationFingerprint else {
      throw .destinationIdentityUnavailable
    }
    let actual: CoreDataSQLiteStoreFingerprint
    do {
      actual = try CoreDataSQLiteStoreFingerprint.capture(
        at: attempt.destinationGeneration.storeURL(in: directory)
      )
    } catch {
      throw .destinationIdentityUnavailable
    }
    guard actual == expected else { throw .destinationIdentityMismatch }
  }

  private static func verifyAdoptingDestinationStoreUUID(
    attempt: CoreDataMigrationAttempt,
    directory: URL
  ) throws(CoreDataGenerationRecoveryError) {
    // The adopting journal is durable only after exact promotion and before Core Data may
    // rewrite SQLite housekeeping bytes. Under the exclusive sandbox lease, matching the
    // store UUID identifies that audited store until a fresh exact fingerprint is persisted.
    guard attempt.phase == .adopting, let priorFingerprint = attempt.destinationFingerprint else {
      throw .destinationIdentityUnavailable
    }
    let currentFingerprint: CoreDataSQLiteStoreFingerprint
    do {
      currentFingerprint = try CoreDataSQLiteStoreFingerprint.capture(
        at: attempt.destinationGeneration.storeURL(in: directory)
      )
    } catch {
      throw .destinationIdentityUnavailable
    }
    guard currentFingerprint.storeUUID == priorFingerprint.storeUUID else {
      throw .destinationIdentityMismatch
    }
  }

  private static func refreshAdoptingDestinationIdentity(
    attempt: CoreDataMigrationAttempt,
    directory: URL,
    attemptStore: CoreDataMigrationAttemptStore
  ) throws(CoreDataGenerationRecoveryError) -> CoreDataMigrationAttempt {
    guard attempt.phase == .adopting, let previousFingerprint = attempt.destinationFingerprint
    else {
      throw .destinationIdentityUnavailable
    }
    let refreshedFingerprint: CoreDataSQLiteStoreFingerprint
    do {
      refreshedFingerprint = try CoreDataSQLiteStoreFingerprint.capture(
        at: attempt.destinationGeneration.storeURL(in: directory)
      )
    } catch {
      throw .destinationIdentityUnavailable
    }
    guard refreshedFingerprint.storeUUID == previousFingerprint.storeUUID else {
      throw .destinationIdentityMismatch
    }
    guard refreshedFingerprint != previousFingerprint else { return attempt }

    guard
      let refreshedAttempt = attempt.refreshingAdoptingDestination(
        fingerprint: refreshedFingerprint
      )
    else {
      throw .attemptMismatch
    }
    do {
      try attemptStore.save(refreshedAttempt)
      guard try attemptStore.load() == refreshedAttempt else {
        throw CoreDataMigrationAttemptStoreError.unreadable
      }
    } catch {
      throw .stateUnavailable
    }
    return refreshedAttempt
  }

  private static func prepareVerifiedDestination(
    attempt: CoreDataMigrationAttempt,
    directory: URL,
    onBoundary: @Sendable (CoreDataGenerationAdoptBoundary) -> Void = { _ in }
  ) throws(CoreDataGenerationRecoveryError) {
    do {
      try CoreDataMigrationOwnedDestination.promoteVerified(
        attempt,
        directory: directory,
        onBoundary: { boundary in
          switch boundary {
          case .stagedMemberValidated(let suffix):
            onBoundary(.destinationMemberValidated(suffix: suffix))
          case .stagedMemberPromoted(let suffix):
            onBoundary(.destinationMemberPromoted(suffix: suffix))
          case .stagingDirectoryValidated:
            onBoundary(.stagingDirectoryValidated)
          case .stagingDirectoryQuarantined:
            onBoundary(.stagingDirectoryQuarantined)
          }
          return false
        }
      )
    } catch CoreDataMigrationOwnedDestinationError.identityMismatch {
      throw .destinationIdentityMismatch
    } catch {
      throw .destinationIdentityUnavailable
    }
    try verifyDestinationIdentity(attempt: attempt, directory: directory)
  }
}
