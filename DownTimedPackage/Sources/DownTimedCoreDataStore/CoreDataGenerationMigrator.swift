import CoreData
import CryptoKit
import Darwin
import Foundation

enum CoreDataGenerationMigrationError: Error, Equatable, Sendable {
  case bindingMismatch
  case generationMustAdvance
  case storeBusy
  case migrationRecoveryRequired
  case attemptStateUnavailable
  case attemptFinalizationFailed
  case destinationOccupied
  case migrationFailed
  case destinationPreparationRejected
  case auditRejected
  case destinationIdentityUnavailable
  case manifestCommitFailed
}

struct CoreDataGenerationMigrationReceipt: Equatable, Sendable {
  let previousGeneration: StoreGeneration
  let activeGeneration: StoreGeneration
  let planIdentity: CoreDataMigrationPlanIdentity?
}

enum CoreDataGenerationMigrationBoundary: CaseIterable, Codable, Equatable, Sendable {
  case attemptSaved
  case stagingCreated
  case storeMigrated
  case destinationAudited
  case attemptVerified
  case destinationPromoted
  case manifestCommitted
  case attemptJournalRemoved
}

struct CoreDataGenerationMigrationObserver: Sendable {
  static let inactive = Self { _ in }

  private let observe: @Sendable (CoreDataGenerationMigrationBoundary) -> Void

  init(
    observe: @escaping @Sendable (CoreDataGenerationMigrationBoundary) -> Void
  ) {
    self.observe = observe
  }

  func reached(_ boundary: CoreDataGenerationMigrationBoundary) {
    observe(boundary)
  }
}

enum CoreDataGenerationMigrator {
  static func migrate(
    directory: URL,
    from sourceGeneration: StoreGeneration,
    to destinationGeneration: StoreGeneration,
    sourceModel: NSManagedObjectModel,
    destinationModel: NSManagedObjectModel,
    mappingModel: NSMappingModel? = nil,
    planIdentity: CoreDataMigrationPlanIdentity? = nil,
    prepareDestination: (@Sendable (NSManagedObjectContext) throws -> Void)? = nil,
    boundaryObserver: CoreDataGenerationMigrationObserver = .inactive,
    audit: @Sendable (NSManagedObjectContext) throws -> Void
  ) throws(CoreDataGenerationMigrationError) -> CoreDataGenerationMigrationReceipt {
    guard destinationGeneration > sourceGeneration else {
      throw .generationMustAdvance
    }
    guard planIdentity?.isWellFormed != false else {
      throw .migrationFailed
    }

    let resolvedMappingModel: NSMappingModel
    if let mappingModel {
      resolvedMappingModel = mappingModel
    } else {
      do {
        resolvedMappingModel = try NSMappingModel.inferredMappingModel(
          forSourceModel: sourceModel,
          destinationModel: destinationModel
        )
      } catch {
        throw .migrationFailed
      }
    }

    let directoryLease: CoreDataDirectoryLease
    do {
      directoryLease = try CoreDataDirectoryLease.acquire(
        directory: directory,
        mode: .exclusive
      )
    } catch {
      throw .storeBusy
    }
    defer { directoryLease.release() }

    let manifestStore = StoreBindingManifestStore(directory: directory)
    let originalManifest: StoreBindingManifest
    do {
      originalManifest = try manifestStore.load()
    } catch {
      throw .bindingMismatch
    }
    guard originalManifest.activeGeneration == sourceGeneration else {
      throw .bindingMismatch
    }
    guard originalManifest.recoveryGeneration != destinationGeneration else {
      throw .bindingMismatch
    }

    let attemptStore = CoreDataMigrationAttemptStore(directory: directory)
    let pendingAttempt: CoreDataMigrationAttempt?
    do {
      pendingAttempt = try attemptStore.load()
    } catch CoreDataMigrationAttemptStoreError.missing {
      pendingAttempt = nil
    } catch {
      throw .attemptStateUnavailable
    }
    guard pendingAttempt == nil else { throw .migrationRecoveryRequired }

    let sourceURL = sourceGeneration.storeURL(in: directory)
    let destinationURL = destinationGeneration.storeURL(in: directory)
    guard !CoreDataSQLiteStoreFamily.isOccupied(at: destinationURL) else {
      throw .destinationOccupied
    }
    let preparingAttempt =
      if let planIdentity {
        CoreDataMigrationAttempt(
          sourceGeneration: sourceGeneration,
          destinationGeneration: destinationGeneration,
          phase: .preparing,
          planIdentity: planIdentity
        )
      } else {
        CoreDataMigrationAttempt(
          sourceGeneration: sourceGeneration,
          destinationGeneration: destinationGeneration,
          phase: .preparing
        )
      }
    guard let preparingAttempt else {
      throw .generationMustAdvance
    }

    let stagingDirectoryURL = CoreDataMigrationOwnedDestination.stagingDirectoryURL(
      for: preparingAttempt,
      directory: directory
    )
    let stagingURL = CoreDataMigrationOwnedDestination.stagingStoreURL(
      for: preparingAttempt,
      directory: directory
    )
    guard !FileManager.default.fileExists(atPath: stagingDirectoryURL.path) else {
      throw .destinationOccupied
    }
    do {
      try attemptStore.save(preparingAttempt)
    } catch {
      throw .attemptStateUnavailable
    }
    do {
      guard try attemptStore.load() == preparingAttempt else {
        throw CoreDataMigrationAttemptStoreError.unreadable
      }
    } catch {
      throw .attemptStateUnavailable
    }
    boundaryObserver.reached(.attemptSaved)
    do {
      try CoreDataFileProtection.createDirectory(
        at: stagingDirectoryURL,
        withIntermediateDirectories: false
      )
    } catch {
      throw .attemptStateUnavailable
    }
    boundaryObserver.reached(.stagingCreated)

    do {
      let migrationManager = NSMigrationManager(
        sourceModel: sourceModel,
        destinationModel: destinationModel
      )
      try migrationManager.migrateStore(
        from: sourceURL,
        sourceType: NSSQLiteStoreType,
        options: CoreDataFileProtection.persistentStoreOptions(readOnly: true),
        with: resolvedMappingModel,
        toDestinationURL: stagingURL,
        destinationType: NSSQLiteStoreType,
        destinationOptions: CoreDataFileProtection.persistentStoreOptions(readOnly: false)
      )
      try CoreDataSQLiteStoreFamily.applyAndVerifyProtectionToMaterializedMembers(at: stagingURL)
    } catch {
      abandonPreparingAttempt(
        preparingAttempt,
        directory: directory,
        destinationModel: destinationModel,
        attemptStore: attemptStore
      )
      throw .migrationFailed
    }
    boundaryObserver.reached(.storeMigrated)

    if let prepareDestination {
      do {
        let stack = try CoreDataStoreStack.openWithinDirectoryLease(
          model: destinationModel,
          url: stagingURL,
          readOnly: false
        )
        do {
          let context = stack.context
          try context.performAndWait {
            try prepareDestination(context)
            if context.hasChanges {
              try context.save()
            }
          }
          try stack.close()
        } catch {
          stack.context.performAndWait {
            stack.context.rollback()
          }
          try? stack.close()
          throw error
        }
      } catch {
        abandonPreparingAttempt(
          preparingAttempt,
          directory: directory,
          destinationModel: destinationModel,
          attemptStore: attemptStore
        )
        throw .destinationPreparationRejected
      }
    }

    do {
      let stack = try CoreDataStoreStack.openWithinDirectoryLease(
        model: destinationModel,
        url: stagingURL,
        readOnly: false
      )
      do {
        try stack.initializeQueryGenerationForReadOnlyAccess()
        try stack.close()
      } catch {
        try? stack.close()
        throw error
      }
    } catch {
      abandonPreparingAttempt(
        preparingAttempt,
        directory: directory,
        destinationModel: destinationModel,
        attemptStore: attemptStore
      )
      throw .destinationPreparationRejected
    }

    do {
      let stack = try CoreDataStoreStack.openWithinDirectoryLease(
        model: destinationModel,
        url: stagingURL,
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
      abandonPreparingAttempt(
        preparingAttempt,
        directory: directory,
        destinationModel: destinationModel,
        attemptStore: attemptStore
      )
      throw .auditRejected
    }
    boundaryObserver.reached(.destinationAudited)

    let destinationFingerprint: CoreDataSQLiteStoreFingerprint
    do {
      destinationFingerprint = try CoreDataSQLiteStoreFingerprint.capture(at: stagingURL)
    } catch {
      abandonPreparingAttempt(
        preparingAttempt,
        directory: directory,
        destinationModel: destinationModel,
        attemptStore: attemptStore
      )
      throw .destinationIdentityUnavailable
    }
    let verifiedAttempt = preparingAttempt.settingVerified(
      destinationFingerprint: destinationFingerprint
    )
    do {
      try attemptStore.save(verifiedAttempt)
      guard try attemptStore.load() == verifiedAttempt else {
        throw CoreDataMigrationAttemptStoreError.unreadable
      }
    } catch {
      throw .attemptStateUnavailable
    }
    boundaryObserver.reached(.attemptVerified)

    do {
      try CoreDataMigrationOwnedDestination.promoteVerified(
        verifiedAttempt,
        directory: directory
      )
    } catch {
      throw .destinationIdentityUnavailable
    }
    boundaryObserver.reached(.destinationPromoted)

    let nextManifest = StoreBindingManifest(
      activeGeneration: destinationGeneration,
      recoveryGeneration: sourceGeneration
    )
    do {
      try manifestStore.save(nextManifest)
      guard try manifestStore.load() == nextManifest else {
        throw StoreBindingManifestError.unreadable
      }
    } catch {
      try? manifestStore.save(originalManifest)
      throw .manifestCommitFailed
    }
    boundaryObserver.reached(.manifestCommitted)

    do {
      try attemptStore.remove()
    } catch {
      throw .attemptFinalizationFailed
    }
    boundaryObserver.reached(.attemptJournalRemoved)

    return CoreDataGenerationMigrationReceipt(
      previousGeneration: sourceGeneration,
      activeGeneration: destinationGeneration,
      planIdentity: preparingAttempt.planIdentity
    )
  }

  private static func abandonPreparingAttempt(
    _ attempt: CoreDataMigrationAttempt,
    directory: URL,
    destinationModel: NSManagedObjectModel,
    attemptStore: CoreDataMigrationAttemptStore
  ) {
    let stagingIsAbsent = CoreDataMigrationOwnedDestination.destroyStagingStore(
      for: attempt,
      directory: directory,
      model: destinationModel
    )
    let finalURL = attempt.destinationGeneration.storeURL(in: directory)
    guard stagingIsAbsent, !CoreDataSQLiteStoreFamily.isOccupied(at: finalURL) else {
      return
    }
    try? attemptStore.remove()
  }
}

enum CoreDataMigrationOwnedDestinationError: Error, Equatable, Sendable {
  case identityMismatch
  case unavailable
  case unableToPromote
}

enum CoreDataGenerationPromotionBoundary: Equatable, Sendable {
  case stagedMemberValidated(suffix: String)
  case stagedMemberPromoted(suffix: String)
  case stagingDirectoryValidated
  case stagingDirectoryQuarantined
}

struct CoreDataMigrationPromotionSystemCallResult: Sendable {
  let result: Int32
  let systemCode: Int32
}

struct CoreDataMigrationPromotionFileSystem: Sendable {
  static let live = Self(
    renameExclusive: {
      sourceDirectoryDescriptor,
      sourceName,
      destinationDirectoryDescriptor,
      destinationName in
      let result = sourceName.withCString { sourcePointer in
        destinationName.withCString { destinationPointer in
          Darwin.renameatx_np(
            sourceDirectoryDescriptor,
            sourcePointer,
            destinationDirectoryDescriptor,
            destinationPointer,
            UInt32(RENAME_EXCL)
          )
        }
      }
      return CoreDataMigrationPromotionSystemCallResult(
        result: result,
        systemCode: result == 0 ? 0 : errno
      )
    },
    removeDirectory: { directoryDescriptor, name in
      let result = name.withCString { pointer in
        Darwin.unlinkat(directoryDescriptor, pointer, AT_REMOVEDIR)
      }
      return CoreDataMigrationPromotionSystemCallResult(
        result: result,
        systemCode: result == 0 ? 0 : errno
      )
    }
  )

  let renameExclusive:
    @Sendable (Int32, String, Int32, String) -> CoreDataMigrationPromotionSystemCallResult
  let removeDirectory: @Sendable (Int32, String) -> CoreDataMigrationPromotionSystemCallResult
}

enum CoreDataMigrationOwnedDestination {
  private static let knownSQLiteSuffixes = ["", "-wal", "-shm", "-journal"]
  private static let memberReadBufferByteCount = 1_048_576

  static func stagingDirectoryURL(
    for attempt: CoreDataMigrationAttempt,
    directory: URL
  ) -> URL {
    directory.appending(
      path: ".store-migration-\(attempt.attemptID.uuidString)",
      directoryHint: .isDirectory
    )
  }

  static func stagingStoreURL(
    for attempt: CoreDataMigrationAttempt,
    directory: URL
  ) -> URL {
    stagingDirectoryURL(for: attempt, directory: directory)
      .appending(path: "Store.sqlite")
  }

  static func destroyStagingStore(
    for attempt: CoreDataMigrationAttempt,
    directory: URL,
    model: NSManagedObjectModel
  ) -> Bool {
    let storeURL = stagingStoreURL(for: attempt, directory: directory)
    CoreDataSQLiteStoreFamily.destroyOwned(at: storeURL, model: model)
    guard !CoreDataSQLiteStoreFamily.isOccupied(at: storeURL) else { return false }
    return removeStagingDirectoryIfEmpty(for: attempt, directory: directory)
  }

  static func destroyDiscardingDestination(
    for attempt: CoreDataMigrationAttempt,
    directory: URL,
    fileSystem: CoreDataSQLiteStoreQuarantineFileSystem = .live,
    synchronizer: DurableControlFileSynchronizer = .live,
    onBoundary: @Sendable (CoreDataGenerationDiscardBoundary) -> Bool = { _ in false }
  ) throws(CoreDataMigrationOwnedDestinationError) {
    guard attempt.phase == .discarding, let fingerprint = attempt.destinationFingerprint else {
      throw .unavailable
    }
    let storeURL = attempt.destinationGeneration.storeURL(in: directory)
    try CoreDataSQLiteStoreQuarantine.destroy(
      storeURL: storeURL,
      fingerprint: fingerprint,
      attemptID: attempt.attemptID,
      fileSystem: fileSystem,
      synchronizer: synchronizer,
      onBoundary: onBoundary
    )
  }

  static func promoteVerified(
    _ attempt: CoreDataMigrationAttempt,
    directory: URL,
    fileSystem: CoreDataMigrationPromotionFileSystem = .live,
    synchronizer: DurableControlFileSynchronizer = .live,
    onBoundary: @Sendable (CoreDataGenerationPromotionBoundary) -> Bool = { _ in false }
  ) throws(CoreDataMigrationOwnedDestinationError) {
    guard attempt.phase == .verified, let fingerprint = attempt.destinationFingerprint else {
      throw .unavailable
    }
    let expectedMembers = try validatedMembers(from: fingerprint)
    let rootDescriptor = try openDirectory(at: directory)
    defer { _ = Darwin.close(rootDescriptor) }

    let stagingDirectoryName = stagingDirectoryURL(
      for: attempt,
      directory: directory
    ).lastPathComponent
    let stagingDescriptor = try openDirectoryIfPresent(
      named: stagingDirectoryName,
      relativeTo: rootDescriptor
    )
    defer {
      if let stagingDescriptor {
        _ = Darwin.close(stagingDescriptor)
      }
    }

    let stagingBaseName = "Store.sqlite"
    let finalBaseName = attempt.destinationGeneration.storeURL(in: directory).lastPathComponent
    try preflightPromotionLocations(
      stagingBaseName: stagingBaseName,
      finalBaseName: finalBaseName,
      expectedMembers: expectedMembers,
      stagingDescriptor: stagingDescriptor,
      rootDescriptor: rootDescriptor
    )

    let orderedMembers = expectedMembers.values.sorted { lhs, rhs in
      if lhs.suffix.isEmpty { return false }
      if rhs.suffix.isEmpty { return true }
      return lhs.suffix < rhs.suffix
    }
    var promotedAuthenticatedMember = false
    for expectedMember in orderedMembers {
      let stagedName = stagingBaseName + expectedMember.suffix
      let finalName = finalBaseName + expectedMember.suffix
      let stagedExists = try entryExists(
        named: stagedName,
        relativeTo: stagingDescriptor
      )

      if stagedExists {
        guard let stagingDescriptor else { throw .identityMismatch }
        let openedMember = try openValidatedMember(
          named: stagedName,
          relativeTo: stagingDescriptor,
          matching: expectedMember
        )
        defer { _ = Darwin.close(openedMember.descriptor) }
        try interruptIfRequested(
          .stagedMemberValidated(suffix: expectedMember.suffix),
          using: onBoundary
        )

        let promotion = fileSystem.renameExclusive(
          stagingDescriptor,
          stagedName,
          rootDescriptor,
          finalName
        )
        guard promotion.result == 0 else {
          if promotion.systemCode == EEXIST || promotion.systemCode == ENOENT {
            throw .identityMismatch
          }
          throw .unableToPromote
        }

        guard
          try openedMemberStillMatches(
            openedMember,
            at: finalName,
            relativeTo: rootDescriptor,
            matching: expectedMember
          )
        else {
          try restoreIfPossible(
            from: finalName,
            relativeTo: rootDescriptor,
            to: stagedName,
            relativeTo: stagingDescriptor,
            fileSystem: fileSystem,
            synchronizer: synchronizer
          )
          throw .identityMismatch
        }
        try synchronize(stagingDescriptor, using: synchronizer)
        try synchronize(rootDescriptor, using: synchronizer)
        promotedAuthenticatedMember = true
        try interruptIfRequested(
          .stagedMemberPromoted(suffix: expectedMember.suffix),
          using: onBoundary
        )
      } else {
        let finalMember = try openValidatedMember(
          named: finalName,
          relativeTo: rootDescriptor,
          matching: expectedMember
        )
        _ = Darwin.close(finalMember.descriptor)
      }
    }

    try validateFinalPromotionLayout(
      stagingBaseName: stagingBaseName,
      finalBaseName: finalBaseName,
      expectedMembers: expectedMembers,
      stagingDescriptor: stagingDescriptor,
      rootDescriptor: rootDescriptor
    )
    guard let stagingDescriptor, promotedAuthenticatedMember else { return }
    try removeValidatedEmptyStagingDirectory(
      named: stagingDirectoryName,
      descriptor: stagingDescriptor,
      relativeTo: rootDescriptor,
      fileSystem: fileSystem,
      synchronizer: synchronizer,
      onBoundary: onBoundary
    )
  }

  private static func removeStagingDirectoryIfEmpty(
    for attempt: CoreDataMigrationAttempt,
    directory: URL
  ) -> Bool {
    let stagingDirectoryURL = stagingDirectoryURL(for: attempt, directory: directory)
    guard FileManager.default.fileExists(atPath: stagingDirectoryURL.path) else { return true }
    do {
      let contents = try FileManager.default.contentsOfDirectory(
        at: stagingDirectoryURL,
        includingPropertiesForKeys: nil
      )
      guard contents.isEmpty else { return false }
      try FileManager.default.removeItem(at: stagingDirectoryURL)
      return !FileManager.default.fileExists(atPath: stagingDirectoryURL.path)
    } catch {
      return false
    }
  }

  private struct OpenedPromotionMember {
    let descriptor: Int32
    let status: stat
  }

  private static func validatedMembers(
    from fingerprint: CoreDataSQLiteStoreFingerprint
  ) throws(CoreDataMigrationOwnedDestinationError)
    -> [String: CoreDataSQLiteStoreFingerprint.Member]
  {
    guard !fingerprint.storeUUID.isEmpty else { throw .identityMismatch }
    var members: [String: CoreDataSQLiteStoreFingerprint.Member] = [:]
    for member in fingerprint.members {
      guard knownSQLiteSuffixes.contains(member.suffix),
        members.updateValue(member, forKey: member.suffix) == nil
      else {
        throw .identityMismatch
      }
    }
    guard members[""] != nil else { throw .identityMismatch }
    return members
  }

  private static func openDirectory(
    at directory: URL
  ) throws(CoreDataMigrationOwnedDestinationError) -> Int32 {
    let descriptor = directory.path.withCString { pointer in
      retryingDescriptorCall {
        Darwin.open(pointer, O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW)
      }
    }
    guard descriptor >= 0 else { throw .unavailable }
    return descriptor
  }

  private static func openDirectoryIfPresent(
    named name: String,
    relativeTo directoryDescriptor: Int32
  ) throws(CoreDataMigrationOwnedDestinationError) -> Int32? {
    let descriptor = name.withCString { pointer in
      retryingDescriptorCall {
        Darwin.openat(
          directoryDescriptor,
          pointer,
          O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW
        )
      }
    }
    if descriptor >= 0 { return descriptor }
    if errno == ENOENT { return nil }
    if errno == ELOOP || errno == ENOTDIR { throw .identityMismatch }
    throw .unavailable
  }

  private static func preflightPromotionLocations(
    stagingBaseName: String,
    finalBaseName: String,
    expectedMembers: [String: CoreDataSQLiteStoreFingerprint.Member],
    stagingDescriptor: Int32?,
    rootDescriptor: Int32
  ) throws(CoreDataMigrationOwnedDestinationError) {
    let expectedStagingNames = Set(expectedMembers.keys.map { stagingBaseName + $0 })
    let expectedFinalNames = Set(expectedMembers.keys.map { finalBaseName + $0 })
    let stagingNames = try directoryEntryNames(relativeTo: stagingDescriptor)
    let rootNames = try directoryEntryNames(relativeTo: rootDescriptor)
    guard stagingNames.isSubset(of: expectedStagingNames) else { throw .identityMismatch }
    guard
      rootNames.filter({ $0.hasPrefix(finalBaseName) }).allSatisfy(expectedFinalNames.contains)
    else {
      throw .identityMismatch
    }

    for suffix in knownSQLiteSuffixes {
      let stagedExists = try entryExists(
        named: stagingBaseName + suffix,
        relativeTo: stagingDescriptor
      )
      let finalExists = try entryExists(
        named: finalBaseName + suffix,
        relativeTo: rootDescriptor
      )
      if expectedMembers[suffix] == nil {
        guard !stagedExists, !finalExists else { throw .identityMismatch }
      } else {
        guard stagedExists != finalExists else { throw .identityMismatch }
      }
    }
  }

  private static func validateFinalPromotionLayout(
    stagingBaseName: String,
    finalBaseName: String,
    expectedMembers: [String: CoreDataSQLiteStoreFingerprint.Member],
    stagingDescriptor: Int32?,
    rootDescriptor: Int32
  ) throws(CoreDataMigrationOwnedDestinationError) {
    guard try directoryEntryNames(relativeTo: stagingDescriptor).isEmpty else {
      throw .identityMismatch
    }
    let expectedFinalNames = Set(expectedMembers.keys.map { finalBaseName + $0 })
    let rootNames = try directoryEntryNames(relativeTo: rootDescriptor)
    let actualFinalNames = Set(rootNames.filter { $0.hasPrefix(finalBaseName) })
    guard actualFinalNames == expectedFinalNames else { throw .identityMismatch }

    for expectedMember in expectedMembers.values {
      let finalMember = try openValidatedMember(
        named: finalBaseName + expectedMember.suffix,
        relativeTo: rootDescriptor,
        matching: expectedMember
      )
      _ = Darwin.close(finalMember.descriptor)
    }
  }

  private static func directoryEntryNames(
    relativeTo directoryDescriptor: Int32?
  ) throws(CoreDataMigrationOwnedDestinationError) -> Set<String> {
    guard let directoryDescriptor else { return [] }
    let enumerationDescriptor = retryingDescriptorCall {
      Darwin.openat(
        directoryDescriptor,
        ".",
        O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW
      )
    }
    guard enumerationDescriptor >= 0 else { throw .unavailable }
    guard let directory = Darwin.fdopendir(enumerationDescriptor) else {
      _ = Darwin.close(enumerationDescriptor)
      throw .unavailable
    }
    defer { Darwin.closedir(directory) }

    var names: Set<String> = []
    while true {
      errno = 0
      guard let entry = Darwin.readdir(directory) else {
        guard errno == 0 else { throw CoreDataMigrationOwnedDestinationError.unavailable }
        return names
      }
      let name = withUnsafePointer(to: entry.pointee.d_name) { pointer in
        pointer.withMemoryRebound(
          to: CChar.self,
          capacity: MemoryLayout.size(ofValue: entry.pointee.d_name)
        ) {
          String(cString: $0)
        }
      }
      if name != ".", name != ".." {
        names.insert(name)
      }
    }
  }

  private static func entryExists(
    named name: String,
    relativeTo directoryDescriptor: Int32?
  ) throws(CoreDataMigrationOwnedDestinationError) -> Bool {
    guard let directoryDescriptor else { return false }
    var status = stat()
    let result = name.withCString { pointer in
      retryingDescriptorCall {
        Darwin.fstatat(
          directoryDescriptor,
          pointer,
          &status,
          AT_SYMLINK_NOFOLLOW
        )
      }
    }
    if result == 0 { return true }
    if errno == ENOENT { return false }
    throw .unavailable
  }

  private static func openValidatedMember(
    named name: String,
    relativeTo directoryDescriptor: Int32,
    matching expected: CoreDataSQLiteStoreFingerprint.Member
  ) throws(CoreDataMigrationOwnedDestinationError) -> OpenedPromotionMember {
    let descriptor = name.withCString { pointer in
      retryingDescriptorCall {
        Darwin.openat(
          directoryDescriptor,
          pointer,
          O_RDONLY | O_NONBLOCK | O_CLOEXEC | O_NOFOLLOW
        )
      }
    }
    guard descriptor >= 0 else {
      if errno == ENOENT || errno == ELOOP { throw .identityMismatch }
      throw .unavailable
    }
    var keepDescriptor = false
    defer {
      if !keepDescriptor {
        _ = Darwin.close(descriptor)
      }
    }

    guard let initialStatus = status(of: descriptor),
      initialStatus.st_mode & S_IFMT == S_IFREG,
      initialStatus.st_size >= 0,
      UInt64(initialStatus.st_size) == expected.byteCount,
      try digest(of: descriptor, expectedByteCount: expected.byteCount) == expected.digest,
      let finalStatus = status(of: descriptor),
      statusesAreStable(initialStatus, finalStatus),
      try path(named: name, relativeTo: directoryDescriptor, matches: finalStatus)
    else {
      throw .identityMismatch
    }
    keepDescriptor = true
    return OpenedPromotionMember(descriptor: descriptor, status: finalStatus)
  }

  private static func openedMemberStillMatches(
    _ member: OpenedPromotionMember,
    at name: String,
    relativeTo directoryDescriptor: Int32,
    matching expected: CoreDataSQLiteStoreFingerprint.Member
  ) throws(CoreDataMigrationOwnedDestinationError) -> Bool {
    guard let currentStatus = status(of: member.descriptor),
      currentStatus.st_mode & S_IFMT == S_IFREG,
      currentStatus.st_size >= 0,
      UInt64(currentStatus.st_size) == expected.byteCount,
      contentIdentityIsStable(member.status, currentStatus),
      try digest(of: member.descriptor, expectedByteCount: expected.byteCount) == expected.digest
    else {
      return false
    }
    return try path(named: name, relativeTo: directoryDescriptor, matches: currentStatus)
  }

  private static func digest(
    of descriptor: Int32,
    expectedByteCount: UInt64
  ) throws(CoreDataMigrationOwnedDestinationError) -> Data {
    var hasher = SHA256()
    var buffer = [UInt8](repeating: 0, count: memberReadBufferByteCount)
    var offset: off_t = 0
    while true {
      let readCount = buffer.withUnsafeMutableBytes { bytes in
        retryingReadCall {
          Darwin.pread(descriptor, bytes.baseAddress, bytes.count, offset)
        }
      }
      guard readCount >= 0 else { throw .unavailable }
      guard readCount > 0 else { break }
      hasher.update(data: Data(buffer.prefix(readCount)))
      offset += off_t(readCount)
    }
    guard offset >= 0, UInt64(offset) == expectedByteCount else { throw .identityMismatch }
    return Data(hasher.finalize())
  }

  private static func path(
    named name: String,
    relativeTo directoryDescriptor: Int32,
    matches expected: stat
  ) throws(CoreDataMigrationOwnedDestinationError) -> Bool {
    var pathStatus = stat()
    let result = name.withCString { pointer in
      retryingDescriptorCall {
        Darwin.fstatat(
          directoryDescriptor,
          pointer,
          &pathStatus,
          AT_SYMLINK_NOFOLLOW
        )
      }
    }
    if result != 0 {
      if errno == ENOENT { return false }
      throw .unavailable
    }
    return statusesAreStable(expected, pathStatus)
  }

  private static func status(of descriptor: Int32) -> stat? {
    var value = stat()
    let result = retryingDescriptorCall {
      Darwin.fstat(descriptor, &value)
    }
    guard result == 0 else { return nil }
    return value
  }

  private static func statusesAreStable(_ lhs: stat, _ rhs: stat) -> Bool {
    lhs.st_dev == rhs.st_dev
      && lhs.st_ino == rhs.st_ino
      && lhs.st_mode & S_IFMT == rhs.st_mode & S_IFMT
      && lhs.st_size == rhs.st_size
      && lhs.st_nlink == rhs.st_nlink
      && lhs.st_mtimespec.tv_sec == rhs.st_mtimespec.tv_sec
      && lhs.st_mtimespec.tv_nsec == rhs.st_mtimespec.tv_nsec
      && lhs.st_ctimespec.tv_sec == rhs.st_ctimespec.tv_sec
      && lhs.st_ctimespec.tv_nsec == rhs.st_ctimespec.tv_nsec
  }

  private static func contentIdentityIsStable(_ lhs: stat, _ rhs: stat) -> Bool {
    lhs.st_dev == rhs.st_dev
      && lhs.st_ino == rhs.st_ino
      && lhs.st_mode & S_IFMT == rhs.st_mode & S_IFMT
      && lhs.st_size == rhs.st_size
      && lhs.st_nlink == rhs.st_nlink
      && lhs.st_mtimespec.tv_sec == rhs.st_mtimespec.tv_sec
      && lhs.st_mtimespec.tv_nsec == rhs.st_mtimespec.tv_nsec
  }

  private static func restoreIfPossible(
    from sourceName: String,
    relativeTo sourceDirectoryDescriptor: Int32,
    to destinationName: String,
    relativeTo destinationDirectoryDescriptor: Int32,
    fileSystem: CoreDataMigrationPromotionFileSystem,
    synchronizer: DurableControlFileSynchronizer
  ) throws(CoreDataMigrationOwnedDestinationError) {
    let restoration = fileSystem.renameExclusive(
      sourceDirectoryDescriptor,
      sourceName,
      destinationDirectoryDescriptor,
      destinationName
    )
    if restoration.result == 0 {
      try synchronize(sourceDirectoryDescriptor, using: synchronizer)
      if destinationDirectoryDescriptor != sourceDirectoryDescriptor {
        try synchronize(destinationDirectoryDescriptor, using: synchronizer)
      }
      return
    }
    guard restoration.systemCode == EEXIST || restoration.systemCode == ENOENT else {
      throw .unableToPromote
    }
  }

  private static func removeValidatedEmptyStagingDirectory(
    named stagingName: String,
    descriptor stagingDescriptor: Int32,
    relativeTo rootDescriptor: Int32,
    fileSystem: CoreDataMigrationPromotionFileSystem,
    synchronizer: DurableControlFileSynchronizer,
    onBoundary: @Sendable (CoreDataGenerationPromotionBoundary) -> Bool
  ) throws(CoreDataMigrationOwnedDestinationError) {
    guard try directoryEntryNames(relativeTo: stagingDescriptor).isEmpty,
      let stagingStatus = status(of: stagingDescriptor),
      stagingStatus.st_mode & S_IFMT == S_IFDIR,
      try path(named: stagingName, relativeTo: rootDescriptor, matches: stagingStatus)
    else {
      throw .identityMismatch
    }
    try interruptIfRequested(.stagingDirectoryValidated, using: onBoundary)

    let quarantineName = ".removing-\(UUID().uuidString)-\(stagingName)"
    let quarantine = fileSystem.renameExclusive(
      rootDescriptor,
      stagingName,
      rootDescriptor,
      quarantineName
    )
    guard quarantine.result == 0 else {
      if quarantine.systemCode == EEXIST || quarantine.systemCode == ENOENT {
        throw .identityMismatch
      }
      throw .unableToPromote
    }
    guard let quarantinedStatus = status(of: stagingDescriptor),
      try path(named: quarantineName, relativeTo: rootDescriptor, matches: quarantinedStatus)
    else {
      try restoreIfPossible(
        from: quarantineName,
        relativeTo: rootDescriptor,
        to: stagingName,
        relativeTo: rootDescriptor,
        fileSystem: fileSystem,
        synchronizer: synchronizer
      )
      throw .identityMismatch
    }
    try synchronize(rootDescriptor, using: synchronizer)
    try interruptIfRequested(.stagingDirectoryQuarantined, using: onBoundary)

    guard try directoryEntryNames(relativeTo: stagingDescriptor).isEmpty,
      let finalStatus = status(of: stagingDescriptor),
      try path(named: quarantineName, relativeTo: rootDescriptor, matches: finalStatus)
    else {
      try restoreIfPossible(
        from: quarantineName,
        relativeTo: rootDescriptor,
        to: stagingName,
        relativeTo: rootDescriptor,
        fileSystem: fileSystem,
        synchronizer: synchronizer
      )
      throw .identityMismatch
    }
    let removal = fileSystem.removeDirectory(rootDescriptor, quarantineName)
    guard removal.result == 0 else {
      try restoreIfPossible(
        from: quarantineName,
        relativeTo: rootDescriptor,
        to: stagingName,
        relativeTo: rootDescriptor,
        fileSystem: fileSystem,
        synchronizer: synchronizer
      )
      throw .unableToPromote
    }
    try synchronize(rootDescriptor, using: synchronizer)
  }

  private static func synchronize(
    _ descriptor: Int32,
    using synchronizer: DurableControlFileSynchronizer
  ) throws(CoreDataMigrationOwnedDestinationError) {
    do {
      try synchronizer.synchronize(fileDescriptor: descriptor)
    } catch {
      throw .unableToPromote
    }
  }

  private static func interruptIfRequested(
    _ boundary: CoreDataGenerationPromotionBoundary,
    using interruption: @Sendable (CoreDataGenerationPromotionBoundary) -> Bool
  ) throws(CoreDataMigrationOwnedDestinationError) {
    if interruption(boundary) {
      throw .unavailable
    }
  }

  private static func retryingDescriptorCall(_ operation: () -> Int32) -> Int32 {
    var result: Int32
    repeat {
      result = operation()
    } while result < 0 && errno == EINTR
    return result
  }

  private static func retryingReadCall(_ operation: () -> Int) -> Int {
    var result: Int
    repeat {
      result = operation()
    } while result < 0 && errno == EINTR
    return result
  }
}
