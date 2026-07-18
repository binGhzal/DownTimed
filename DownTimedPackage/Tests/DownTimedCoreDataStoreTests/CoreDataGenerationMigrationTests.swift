import CoreData
import CryptoKit
import Darwin
import Foundation
import Testing

@testable import DownTimedCoreDataStore

@Test func promotionPreservesAReplacementInsertedAfterStagedMemberValidation() throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let destinationModel = makeItemModel(includesNormalizedTitle: true)
  let attempt = try #require(
    CoreDataMigrationAttempt(
      attemptID: UUID(uuidString: "00000000-0000-0000-0000-000000000D41")!,
      sourceGeneration: fixture.sourceGeneration,
      destinationGeneration: fixture.destinationGeneration,
      phase: .preparing
    )
  )
  let stagingURL = stagingStoreURL(for: attempt, directory: fixture.directory)
  try FileManager.default.createDirectory(
    at: stagingURL.deletingLastPathComponent(),
    withIntermediateDirectories: false
  )
  try fixture.create(
    model: destinationModel,
    url: stagingURL,
    rows: [(UUID(uuidString: "00000000-0000-0000-0000-000000000D42")!, "Owned")]
  )
  let ownedFingerprint = try CoreDataSQLiteStoreFingerprint.capture(at: stagingURL)
  let verifiedAttempt = attempt.settingVerified(destinationFingerprint: ownedFingerprint)

  let replacementURL = fixture.directory.appending(path: "Promotion-Replacement.sqlite")
  let displacedURL = fixture.directory.appending(path: "Promotion-Displaced.sqlite")
  try fixture.create(
    model: destinationModel,
    url: replacementURL,
    rows: [(UUID(uuidString: "00000000-0000-0000-0000-000000000D43")!, "Replacement")]
  )
  let replacementFingerprint = try CoreDataSQLiteStoreFingerprint.capture(at: replacementURL)
  let swap = ValidatedDestinationSwap(
    destinationURL: stagingURL,
    replacementURL: replacementURL,
    displacedURL: displacedURL
  )
  let renameRecorder = PromotionRenameRecorder()
  let liveFileSystem = CoreDataMigrationPromotionFileSystem.live
  let recordingFileSystem = CoreDataMigrationPromotionFileSystem(
    renameExclusive: { sourceDescriptor, sourceName, destinationDescriptor, destinationName in
      renameRecorder.record()
      return liveFileSystem.renameExclusive(
        sourceDescriptor,
        sourceName,
        destinationDescriptor,
        destinationName
      )
    },
    removeDirectory: liveFileSystem.removeDirectory
  )

  #expect(throws: CoreDataMigrationOwnedDestinationError.identityMismatch) {
    try CoreDataMigrationOwnedDestination.promoteVerified(
      verifiedAttempt,
      directory: fixture.directory,
      fileSystem: recordingFileSystem,
      onBoundary: { boundary in
        guard case .stagedMemberValidated = boundary else { return false }
        return swap.performOnce()
      }
    )
  }

  let finalURL = fixture.destinationGeneration.storeURL(in: fixture.directory)
  #expect(swap.didRun)
  #expect(swap.failureDescription == nil)
  #expect(renameRecorder.count >= 2)
  #expect(!CoreDataSQLiteStoreFamily.isOccupied(at: finalURL))
  #expect(try CoreDataSQLiteStoreFingerprint.capture(at: stagingURL) == replacementFingerprint)
  #expect(try CoreDataSQLiteStoreFingerprint.capture(at: displacedURL) == ownedFingerprint)
}

@Test func promotionRetryPreservesAnUnownedEmptyStagingDirectory() throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let destinationModel = makeItemModel(includesNormalizedTitle: true)
  let attempt = try #require(
    CoreDataMigrationAttempt(
      attemptID: UUID(uuidString: "00000000-0000-0000-0000-000000000D44")!,
      sourceGeneration: fixture.sourceGeneration,
      destinationGeneration: fixture.destinationGeneration,
      phase: .preparing
    )
  )
  let stagingURL = stagingStoreURL(for: attempt, directory: fixture.directory)
  let stagingDirectoryURL = stagingURL.deletingLastPathComponent()
  try FileManager.default.createDirectory(
    at: stagingDirectoryURL,
    withIntermediateDirectories: false
  )
  let ownedDirectoryIdentity = try directoryIdentity(at: stagingDirectoryURL)
  try fixture.create(
    model: destinationModel,
    url: stagingURL,
    rows: [(UUID(uuidString: "00000000-0000-0000-0000-000000000D45")!, "Owned")]
  )
  let fingerprint = try CoreDataSQLiteStoreFingerprint.capture(at: stagingURL)
  let verifiedAttempt = attempt.settingVerified(destinationFingerprint: fingerprint)

  let replacementDirectoryURL = fixture.directory.appending(
    path: "Promotion-Replacement-Directory",
    directoryHint: .isDirectory
  )
  let displacedDirectoryURL = fixture.directory.appending(
    path: "Promotion-Displaced-Directory",
    directoryHint: .isDirectory
  )
  try FileManager.default.createDirectory(
    at: replacementDirectoryURL,
    withIntermediateDirectories: false
  )
  let replacementIdentity = try directoryIdentity(at: replacementDirectoryURL)
  let swap = ValidatedDirectorySwap(
    destinationURL: stagingDirectoryURL,
    replacementURL: replacementDirectoryURL,
    displacedURL: displacedDirectoryURL
  )

  #expect(throws: CoreDataMigrationOwnedDestinationError.identityMismatch) {
    try CoreDataMigrationOwnedDestination.promoteVerified(
      verifiedAttempt,
      directory: fixture.directory,
      onBoundary: { boundary in
        guard boundary == .stagingDirectoryValidated else { return false }
        return swap.performOnce()
      }
    )
  }
  #expect(swap.didRun)
  #expect(swap.failureDescription == nil)
  #expect(try directoryIdentity(at: stagingDirectoryURL) == replacementIdentity)
  #expect(try directoryIdentity(at: displacedDirectoryURL) == ownedDirectoryIdentity)

  try CoreDataMigrationOwnedDestination.promoteVerified(
    verifiedAttempt,
    directory: fixture.directory
  )

  #expect(try directoryIdentity(at: stagingDirectoryURL) == replacementIdentity)
  #expect(try directoryIdentity(at: displacedDirectoryURL) == ownedDirectoryIdentity)
  #expect(
    try CoreDataSQLiteStoreFingerprint.capture(
      at: fixture.destinationGeneration.storeURL(in: fixture.directory)
    ) == fingerprint
  )
}

@Test func migrationAuditsAnAttemptOwnedStagingStoreBeforeCreatingTheFinalDestination() throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let sourceModel = makeItemModel(includesNormalizedTitle: false)
  let destinationModel = makeItemModel(includesNormalizedTitle: true)
  try fixture.createSource(
    model: sourceModel,
    rows: [(UUID(uuidString: "00000000-0000-0000-0000-000000000326")!, "Stage Me")]
  )
  let attemptStore = CoreDataMigrationAttemptStore(directory: fixture.directory)
  let finalURL = fixture.destinationGeneration.storeURL(in: fixture.directory)

  #expect(throws: CoreDataGenerationMigrationError.auditRejected) {
    try CoreDataGenerationMigrator.migrate(
      directory: fixture.directory,
      from: fixture.sourceGeneration,
      to: fixture.destinationGeneration,
      sourceModel: sourceModel,
      destinationModel: destinationModel
    ) { context in
      let attempt = try attemptStore.load()
      let expectedStagingURL = stagingStoreURL(for: attempt, directory: fixture.directory)
      let auditedURL = try #require(
        context.persistentStoreCoordinator?.persistentStores.first?.url
      )

      #expect(attempt.phase == .preparing)
      #expect(auditedURL == expectedStagingURL)
      #expect(CoreDataSQLiteStoreFamily.isOccupied(at: finalURL) == false)
      throw ExpectedMigrationAuditStop.stop
    }
  }

  #expect(CoreDataSQLiteStoreFamily.isOccupied(at: finalURL) == false)
  #expect(throws: CoreDataMigrationAttemptStoreError.missing) {
    try attemptStore.load()
  }
}

@Test func preparingAttemptWithAnOwnedStagedStoreCanBeSafelyDiscarded() throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let sourceModel = makeItemModel(includesNormalizedTitle: false)
  let destinationModel = makeItemModel(includesNormalizedTitle: true)
  try fixture.createSource(
    model: sourceModel,
    rows: [(UUID(uuidString: "00000000-0000-0000-0000-000000000327")!, "Keep Source")]
  )
  let attempt = try #require(
    CoreDataMigrationAttempt(
      attemptID: UUID(uuidString: "00000000-0000-0000-0000-000000000328")!,
      sourceGeneration: fixture.sourceGeneration,
      destinationGeneration: fixture.destinationGeneration,
      phase: .preparing
    )
  )
  let attemptStore = CoreDataMigrationAttemptStore(directory: fixture.directory)
  try attemptStore.save(attempt)
  let stagingURL = stagingStoreURL(for: attempt, directory: fixture.directory)
  try FileManager.default.createDirectory(
    at: stagingURL.deletingLastPathComponent(),
    withIntermediateDirectories: false
  )
  try fixture.create(
    model: destinationModel,
    url: stagingURL,
    rows: [(UUID(uuidString: "00000000-0000-0000-0000-000000000329")!, "Discard Me")]
  )

  try CoreDataGenerationRecovery.discardUnbound(
    directory: fixture.directory,
    expectedAttempt: attempt,
    sourceModel: sourceModel,
    destinationModel: destinationModel
  ) { context in
    let request = NSFetchRequest<NSFetchRequestResult>(entityName: "Item")
    guard try context.count(for: request) == 1 else {
      throw CoreDataGenerationRecoveryError.auditRejected
    }
  }

  #expect(CoreDataSQLiteStoreFamily.isOccupied(at: stagingURL) == false)
  #expect(
    CoreDataSQLiteStoreFamily.isOccupied(
      at: fixture.destinationGeneration.storeURL(in: fixture.directory)
    ) == false
  )
  #expect(throws: CoreDataMigrationAttemptStoreError.missing) {
    try attemptStore.load()
  }
  #expect(
    try fixture.fetchRows(model: sourceModel, generation: fixture.sourceGeneration).count == 1
  )
}

@Test func preparingDiscardResumesAfterStagingRemoval() throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let sourceModel = makeItemModel(includesNormalizedTitle: false)
  let destinationModel = makeItemModel(includesNormalizedTitle: true)
  try fixture.createSource(
    model: sourceModel,
    rows: [(UUID(uuidString: "00000000-0000-0000-0000-000000000D15")!, "Keep Source")]
  )
  let attempt = try #require(
    CoreDataMigrationAttempt(
      attemptID: UUID(uuidString: "00000000-0000-0000-0000-000000000D16")!,
      sourceGeneration: fixture.sourceGeneration,
      destinationGeneration: fixture.destinationGeneration,
      phase: .preparing
    )
  )
  let attemptStore = CoreDataMigrationAttemptStore(directory: fixture.directory)
  try attemptStore.save(attempt)
  let stagingURL = stagingStoreURL(for: attempt, directory: fixture.directory)
  try FileManager.default.createDirectory(
    at: stagingURL.deletingLastPathComponent(),
    withIntermediateDirectories: false
  )
  try fixture.create(
    model: destinationModel,
    url: stagingURL,
    rows: [(UUID(uuidString: "00000000-0000-0000-0000-000000000D17")!, "Discard Me")]
  )

  #expect(throws: CoreDataGenerationRecoveryError.discardFailed) {
    try CoreDataGenerationRecovery.discardUnbound(
      directory: fixture.directory,
      expectedAttempt: attempt,
      sourceModel: sourceModel,
      destinationModel: destinationModel,
      sourceAudit: { _ in },
      interruptAfter: { $0 == .stagingRemoved }
    )
  }

  #expect(try attemptStore.load() == attempt)
  #expect(CoreDataSQLiteStoreFamily.isOccupied(at: stagingURL) == false)
  try CoreDataGenerationRecovery.discardUnbound(
    directory: fixture.directory,
    expectedAttempt: attempt,
    sourceModel: sourceModel,
    destinationModel: destinationModel,
    sourceAudit: { _ in }
  )
  #expect(throws: CoreDataMigrationAttemptStoreError.missing) {
    try attemptStore.load()
  }
}

@Test func failedMigrationCleanupPreservesTheJournalUntilEveryOwnedSQLiteMemberIsAbsent()
  throws
{
  let fixture = try CoreDataGenerationFixture()
  let protectedURL = LockedURLBox()
  defer {
    if let url = protectedURL.value {
      _ = chflags(url.path, 0)
    }
    fixture.remove()
  }
  let sourceModel = makeItemModel(includesNormalizedTitle: false)
  let destinationModel = makeItemModel(includesNormalizedTitle: true)
  try fixture.createSource(
    model: sourceModel,
    rows: [(UUID(uuidString: "00000000-0000-0000-0000-000000000330")!, "Recover Me")]
  )
  let attemptStore = CoreDataMigrationAttemptStore(directory: fixture.directory)
  let finalURL = fixture.destinationGeneration.storeURL(in: fixture.directory)

  #expect(throws: CoreDataGenerationMigrationError.auditRejected) {
    try CoreDataGenerationMigrator.migrate(
      directory: fixture.directory,
      from: fixture.sourceGeneration,
      to: fixture.destinationGeneration,
      sourceModel: sourceModel,
      destinationModel: destinationModel
    ) { context in
      let storeURL = try #require(
        context.persistentStoreCoordinator?.persistentStores.first?.url
      )
      let sidecarURL = URL(filePath: storeURL.path + "-journal")
      try Data("undeletable-attempt-member".utf8).write(to: sidecarURL)
      guard chflags(sidecarURL.path, UInt32(UF_IMMUTABLE)) == 0 else {
        throw POSIXError(.EPERM)
      }
      protectedURL.value = sidecarURL
      throw ExpectedMigrationAuditStop.stop
    }
  }

  let attempt = try attemptStore.load()
  let stagingURL = stagingStoreURL(for: attempt, directory: fixture.directory)
  #expect(attempt.phase == .preparing)
  #expect(CoreDataSQLiteStoreFamily.isOccupied(at: stagingURL))
  #expect(CoreDataSQLiteStoreFamily.isOccupied(at: finalURL) == false)

  let sidecarURL = try #require(protectedURL.value)
  #expect(chflags(sidecarURL.path, 0) == 0)
  try CoreDataGenerationRecovery.discardUnbound(
    directory: fixture.directory,
    expectedAttempt: attempt,
    sourceModel: sourceModel,
    destinationModel: destinationModel,
    sourceAudit: { _ in }
  )

  #expect(CoreDataSQLiteStoreFamily.isOccupied(at: stagingURL) == false)
  #expect(CoreDataSQLiteStoreFamily.isOccupied(at: finalURL) == false)
  #expect(throws: CoreDataMigrationAttemptStoreError.missing) {
    try attemptStore.load()
  }
}

@Test func failedAuditLeavesTheSourceGenerationAndBindingUntouched() throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let sourceModel = makeItemModel(includesNormalizedTitle: false)
  let destinationModel = makeItemModel(includesNormalizedTitle: true)
  try fixture.createSource(
    model: sourceModel,
    rows: [
      (UUID(uuidString: "00000000-0000-0000-0000-000000000301")!, "Duplicate"),
      (UUID(uuidString: "00000000-0000-0000-0000-000000000302")!, "Duplicate"),
    ]
  )

  #expect(throws: CoreDataGenerationMigrationError.auditRejected) {
    try CoreDataGenerationMigrator.migrate(
      directory: fixture.directory,
      from: fixture.sourceGeneration,
      to: fixture.destinationGeneration,
      sourceModel: sourceModel,
      destinationModel: destinationModel
    ) { context in
      let request = NSFetchRequest<NSDictionary>(entityName: "Item")
      request.resultType = .dictionaryResultType
      request.propertiesToFetch = ["title"]
      let titles = try context.fetch(request).compactMap { $0["title"] as? String }
      guard Set(titles).count == titles.count else {
        throw CoreDataGenerationMigrationError.auditRejected
      }
    }
  }

  #expect(try fixture.manifestStore.load() == fixture.initialManifest)
  #expect(
    try fixture.fetchRows(model: sourceModel, generation: fixture.sourceGeneration).count == 2)
  #expect(FileManager.default.fileExists(atPath: fixture.sourceURL.path))
}

@Test func successfulAuditSwitchesOnlyTheManifestAndRetainsRecoveryGeneration() throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let sourceModel = makeItemModel(includesNormalizedTitle: false)
  let destinationModel = makeItemModel(includesNormalizedTitle: true)
  let stableID = UUID(uuidString: "00000000-0000-0000-0000-000000000311")!
  try fixture.createSource(model: sourceModel, rows: [(stableID, "The Long Way")])

  let receipt = try CoreDataGenerationMigrator.migrate(
    directory: fixture.directory,
    from: fixture.sourceGeneration,
    to: fixture.destinationGeneration,
    sourceModel: sourceModel,
    destinationModel: destinationModel
  ) { context in
    let request = NSFetchRequest<NSDictionary>(entityName: "Item")
    request.resultType = .dictionaryResultType
    request.propertiesToFetch = ["id", "title"]
    let rows = try context.fetch(request)
    #expect(rows.count == 1)
  }

  #expect(receipt.previousGeneration == fixture.sourceGeneration)
  #expect(receipt.activeGeneration == fixture.destinationGeneration)
  #expect(
    try fixture.manifestStore.load()
      == StoreBindingManifest(
        activeGeneration: fixture.destinationGeneration,
        recoveryGeneration: fixture.sourceGeneration
      )
  )
  #expect(FileManager.default.fileExists(atPath: fixture.sourceURL.path))
  let migratedRows = try fixture.fetchRows(
    model: destinationModel,
    generation: fixture.destinationGeneration
  )
  #expect(migratedRows.count == 1)
  #expect(migratedRows.first?.0 == stableID)
  #expect(migratedRows.first?.1 == "The Long Way")
  #expect(throws: CoreDataMigrationAttemptStoreError.missing) {
    try CoreDataMigrationAttemptStore(directory: fixture.directory).load()
  }
  let reopened = try CoreDataStoreStack.open(
    model: destinationModel,
    url: fixture.destinationGeneration.storeURL(in: fixture.directory),
    readOnly: true
  )
  try reopened.close()
}

@Test func migrationRefusesToDestroyAnUnknownDestinationGeneration() throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let sourceModel = makeItemModel(includesNormalizedTitle: false)
  let destinationModel = makeItemModel(includesNormalizedTitle: true)
  let sourceID = UUID(uuidString: "00000000-0000-0000-0000-000000000312")!
  let destinationID = UUID(uuidString: "00000000-0000-0000-0000-000000000313")!
  try fixture.createSource(model: sourceModel, rows: [(sourceID, "Source")])
  try fixture.create(
    model: destinationModel,
    generation: fixture.destinationGeneration,
    rows: [(destinationID, "Do Not Delete")]
  )

  #expect(throws: CoreDataGenerationMigrationError.destinationOccupied) {
    try CoreDataGenerationMigrator.migrate(
      directory: fixture.directory,
      from: fixture.sourceGeneration,
      to: fixture.destinationGeneration,
      sourceModel: sourceModel,
      destinationModel: destinationModel
    ) { _ in }
  }

  #expect(try fixture.manifestStore.load() == fixture.initialManifest)
  let sourceRows = try fixture.fetchRows(
    model: sourceModel,
    generation: fixture.sourceGeneration
  )
  #expect(sourceRows.count == 1)
  #expect(sourceRows.first?.0 == sourceID)
  #expect(sourceRows.first?.1 == "Source")
  let destinationRows = try fixture.fetchRows(
    model: destinationModel,
    generation: fixture.destinationGeneration
  )
  #expect(destinationRows.count == 1)
  #expect(destinationRows.first?.0 == destinationID)
  #expect(destinationRows.first?.1 == "Do Not Delete")
}

@Test(arguments: ["-wal", "-shm", "-journal"])
func migrationTreatsEveryUnknownSQLiteSidecarAsOccupied(suffix: String) throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let sourceModel = makeItemModel(includesNormalizedTitle: false)
  let destinationModel = makeItemModel(includesNormalizedTitle: true)
  try fixture.createSource(
    model: sourceModel,
    rows: [(UUID(uuidString: "00000000-0000-0000-0000-000000000315")!, "Source")]
  )
  let destinationURL = fixture.destinationGeneration.storeURL(in: fixture.directory)
  let sidecarURL = URL(filePath: destinationURL.path + suffix)
  let sentinel = Data("unknown-sidecar".utf8)
  try sentinel.write(to: sidecarURL)

  #expect(throws: CoreDataGenerationMigrationError.destinationOccupied) {
    try CoreDataGenerationMigrator.migrate(
      directory: fixture.directory,
      from: fixture.sourceGeneration,
      to: fixture.destinationGeneration,
      sourceModel: sourceModel,
      destinationModel: destinationModel
    ) { _ in }
  }

  #expect(try Data(contentsOf: sidecarURL) == sentinel)
  #expect(FileManager.default.fileExists(atPath: destinationURL.path) == false)
}

@Test func migrationRequiresExclusiveAccessToTheStoreDirectory() throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let sourceModel = makeItemModel(includesNormalizedTitle: false)
  let destinationModel = makeItemModel(includesNormalizedTitle: true)
  try fixture.createSource(
    model: sourceModel,
    rows: [(UUID(uuidString: "00000000-0000-0000-0000-000000000316")!, "Source")]
  )
  let liveStack = try CoreDataStoreStack.open(
    model: sourceModel,
    url: fixture.sourceURL,
    readOnly: false
  )
  defer { try? liveStack.close() }

  #expect(throws: CoreDataGenerationMigrationError.storeBusy) {
    try CoreDataGenerationMigrator.migrate(
      directory: fixture.directory,
      from: fixture.sourceGeneration,
      to: fixture.destinationGeneration,
      sourceModel: sourceModel,
      destinationModel: destinationModel
    ) { _ in }
  }

  #expect(
    FileManager.default.fileExists(
      atPath: fixture.destinationGeneration.storeURL(in: fixture.directory).path
    ) == false
  )
  #expect(try fixture.manifestStore.load() == fixture.initialManifest)
}

@Test func resolvedActiveOpenKeepsTheGenerationStableUntilTheStackCloses() throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let sourceModel = makeItemModel(includesNormalizedTitle: false)
  let destinationModel = makeItemModel(includesNormalizedTitle: true)
  try fixture.createSource(
    model: sourceModel,
    rows: [(UUID(uuidString: "00000000-0000-0000-0000-000000000322")!, "Pinned")]
  )

  let active = try CoreDataGenerationResolver.openActive(
    directory: fixture.directory,
    activeModel: sourceModel
  ) { context in
    let request = NSFetchRequest<NSFetchRequestResult>(entityName: "Item")
    guard try context.count(for: request) == 1 else {
      throw CoreDataGenerationResolutionError.noUsableGeneration
    }
  }
  #expect(active.generation == fixture.sourceGeneration)

  #expect(throws: CoreDataGenerationMigrationError.storeBusy) {
    try CoreDataGenerationMigrator.migrate(
      directory: fixture.directory,
      from: fixture.sourceGeneration,
      to: fixture.destinationGeneration,
      sourceModel: sourceModel,
      destinationModel: destinationModel
    ) { _ in }
  }

  try active.stack.close()
  let receipt = try CoreDataGenerationMigrator.migrate(
    directory: fixture.directory,
    from: fixture.sourceGeneration,
    to: fixture.destinationGeneration,
    sourceModel: sourceModel,
    destinationModel: destinationModel
  ) { _ in }
  #expect(receipt.activeGeneration == fixture.destinationGeneration)
}

@Test func resolvedActiveOpenRunsItsAuditAgainstAReadOnlyStack() throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let model = makeItemModel(includesNormalizedTitle: false)
  try fixture.createSource(model: model, rows: [])

  #expect(throws: CoreDataActiveStoreOpenError.activeGenerationRejected) {
    try CoreDataGenerationResolver.openActive(
      directory: fixture.directory,
      activeModel: model
    ) { context in
      let object = NSEntityDescription.insertNewObject(forEntityName: "Item", into: context)
      object.setValue(UUID(), forKey: "id")
      object.setValue("Audit Must Not Write", forKey: "title")
      try context.save()
    }
  }

  #expect(try fixture.fetchRows(model: model, generation: fixture.sourceGeneration).isEmpty)
}

@Test func failedManifestCommitPreservesBothVerifiedStoreGenerations() throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let sourceModel = makeItemModel(includesNormalizedTitle: false)
  let destinationModel = makeItemModel(includesNormalizedTitle: true)
  let stableID = UUID(uuidString: "00000000-0000-0000-0000-000000000314")!
  try fixture.createSource(model: sourceModel, rows: [(stableID, "Preserve Me")])

  #expect(throws: CoreDataGenerationMigrationError.manifestCommitFailed) {
    try CoreDataGenerationMigrator.migrate(
      directory: fixture.directory,
      from: fixture.sourceGeneration,
      to: fixture.destinationGeneration,
      sourceModel: sourceModel,
      destinationModel: destinationModel
    ) { _ in
      try FileManager.default.removeItem(at: fixture.manifestStore.url)
      try FileManager.default.createDirectory(
        at: fixture.manifestStore.url,
        withIntermediateDirectories: false
      )
    }
  }

  #expect(FileManager.default.fileExists(atPath: fixture.sourceURL.path))
  #expect(
    FileManager.default.fileExists(
      atPath: fixture.destinationGeneration.storeURL(in: fixture.directory).path
    )
  )
  #expect(
    try fixture.fetchRows(model: sourceModel, generation: fixture.sourceGeneration).count == 1
  )
  #expect(
    try fixture.fetchRows(model: destinationModel, generation: fixture.destinationGeneration)
      .count == 1
  )
  let attempt = try CoreDataMigrationAttemptStore(directory: fixture.directory).load()
  #expect(attempt.sourceGeneration == fixture.sourceGeneration)
  #expect(attempt.destinationGeneration == fixture.destinationGeneration)
  #expect(attempt.phase == .verified)
  let resolution = try CoreDataGenerationResolver.resolve(
    directory: fixture.directory,
    activeModel: destinationModel,
    recoveryModel: sourceModel,
    activeAudit: { _ in },
    recoveryAudit: { _ in }
  )
  #expect(resolution == .migrationRecoveryRequired(attempt))
}

@Test func aVerifiedUnboundMigrationCanBeExplicitlyAdoptedAfterRepair() throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let sourceModel = makeItemModel(includesNormalizedTitle: false)
  let destinationModel = makeItemModel(includesNormalizedTitle: true)
  let stableID = UUID(uuidString: "00000000-0000-0000-0000-000000000317")!
  try fixture.createSource(model: sourceModel, rows: [(stableID, "Adopt Me")])
  try fixture.forceManifestCommitFailure(
    sourceModel: sourceModel,
    destinationModel: destinationModel
  )
  try fixture.repairOriginalManifestFile()
  let attemptStore = CoreDataMigrationAttemptStore(directory: fixture.directory)
  let attempt = try attemptStore.load()

  let receipt = try CoreDataGenerationRecovery.adoptVerified(
    directory: fixture.directory,
    expectedAttempt: attempt,
    sourceModel: sourceModel,
    destinationModel: destinationModel,
    sourceAudit: { context in
      let request = NSFetchRequest<NSFetchRequestResult>(entityName: "Item")
      guard try context.count(for: request) == 1 else {
        throw CoreDataGenerationRecoveryError.auditRejected
      }
    },
    destinationAudit: { context in
      let request = NSFetchRequest<NSFetchRequestResult>(entityName: "Item")
      guard try context.count(for: request) == 1 else {
        throw CoreDataGenerationRecoveryError.auditRejected
      }
    }
  )

  #expect(receipt.previousGeneration == fixture.sourceGeneration)
  #expect(receipt.activeGeneration == fixture.destinationGeneration)
  #expect(
    try fixture.manifestStore.load()
      == StoreBindingManifest(
        activeGeneration: fixture.destinationGeneration,
        recoveryGeneration: fixture.sourceGeneration
      )
  )
  #expect(throws: CoreDataMigrationAttemptStoreError.missing) {
    try attemptStore.load()
  }
}

@Test func manifestAheadOfAPreparingJournalCanBeReverifiedAndFinalized() throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let sourceModel = makeItemModel(includesNormalizedTitle: false)
  let destinationModel = makeItemModel(includesNormalizedTitle: true)
  try fixture.createSource(
    model: sourceModel,
    rows: [(UUID(uuidString: "00000000-0000-0000-0000-000000000323")!, "Crash Window")]
  )
  _ = try CoreDataGenerationMigrator.migrate(
    directory: fixture.directory,
    from: fixture.sourceGeneration,
    to: fixture.destinationGeneration,
    sourceModel: sourceModel,
    destinationModel: destinationModel
  ) { _ in }
  let preparingAttempt = try #require(
    CoreDataMigrationAttempt(
      sourceGeneration: fixture.sourceGeneration,
      destinationGeneration: fixture.destinationGeneration,
      phase: .preparing
    )
  )
  let attemptStore = CoreDataMigrationAttemptStore(directory: fixture.directory)
  try attemptStore.save(preparingAttempt)

  let receipt = try CoreDataGenerationRecovery.adoptVerified(
    directory: fixture.directory,
    expectedAttempt: preparingAttempt,
    sourceModel: sourceModel,
    destinationModel: destinationModel,
    sourceAudit: { _ in },
    destinationAudit: { _ in }
  )

  #expect(receipt.activeGeneration == fixture.destinationGeneration)
  #expect(throws: CoreDataMigrationAttemptStoreError.missing) {
    try attemptStore.load()
  }
}

@Test func aVerifiedUnboundMigrationCanBeExplicitlyDiscardedWithoutTouchingSource() throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let sourceModel = makeItemModel(includesNormalizedTitle: false)
  let destinationModel = makeItemModel(includesNormalizedTitle: true)
  let stableID = UUID(uuidString: "00000000-0000-0000-0000-000000000318")!
  try fixture.createSource(model: sourceModel, rows: [(stableID, "Keep Source")])
  try fixture.forceManifestCommitFailure(
    sourceModel: sourceModel,
    destinationModel: destinationModel
  )
  try fixture.repairOriginalManifestFile()
  let attemptStore = CoreDataMigrationAttemptStore(directory: fixture.directory)
  let attempt = try attemptStore.load()

  try CoreDataGenerationRecovery.discardUnbound(
    directory: fixture.directory,
    expectedAttempt: attempt,
    sourceModel: sourceModel,
    destinationModel: destinationModel
  ) { context in
    let request = NSFetchRequest<NSFetchRequestResult>(entityName: "Item")
    guard try context.count(for: request) == 1 else {
      throw CoreDataGenerationRecoveryError.auditRejected
    }
  }

  #expect(try fixture.manifestStore.load() == fixture.initialManifest)
  #expect(throws: CoreDataMigrationAttemptStoreError.missing) {
    try attemptStore.load()
  }
  #expect(
    CoreDataSQLiteStoreFamily.isOccupied(
      at: fixture.destinationGeneration.storeURL(in: fixture.directory)
    ) == false
  )
  let sourceRows = try fixture.fetchRows(
    model: sourceModel,
    generation: fixture.sourceGeneration
  )
  #expect(sourceRows.count == 1)
  #expect(sourceRows.first?.0 == stableID)
}

@Test func interruptedDiscardResumesAfterTheRecoveryDirectoryIsCopied() throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let restoredDirectory = FileManager.default.temporaryDirectory.appending(
    path: "DownTimedCoreDataRestoredTests-\(UUID().uuidString)",
    directoryHint: .isDirectory
  )
  defer { try? FileManager.default.removeItem(at: restoredDirectory) }
  let sourceModel = makeItemModel(includesNormalizedTitle: false)
  let destinationModel = makeItemModel(includesNormalizedTitle: true)
  let stableID = UUID(uuidString: "00000000-0000-0000-0000-000000000D43")!
  try fixture.createSource(model: sourceModel, rows: [(stableID, "Keep Source")])
  try fixture.forceManifestCommitFailure(
    sourceModel: sourceModel,
    destinationModel: destinationModel
  )
  try fixture.repairOriginalManifestFile()
  let attemptStore = CoreDataMigrationAttemptStore(directory: fixture.directory)
  let verifiedAttempt = try attemptStore.load()

  #expect(throws: CoreDataGenerationRecoveryError.discardFailed) {
    try CoreDataGenerationRecovery.discardUnbound(
      directory: fixture.directory,
      expectedAttempt: verifiedAttempt,
      sourceModel: sourceModel,
      destinationModel: destinationModel,
      sourceAudit: { _ in },
      interruptAfter: { $0 == .destinationQuarantined }
    )
  }
  let discardingAttempt = try attemptStore.load()
  try FileManager.default.copyItem(at: fixture.directory, to: restoredDirectory)

  let originalQuarantineURL = CoreDataSQLiteStoreQuarantine.storeURL(
    for: discardingAttempt,
    directory: fixture.directory
  )
  let restoredQuarantineURL = CoreDataSQLiteStoreQuarantine.storeURL(
    for: discardingAttempt,
    directory: restoredDirectory
  )
  let restoredDestinationURL = fixture.destinationGeneration.storeURL(in: restoredDirectory)
  var originalStatus = stat()
  var restoredStatus = stat()
  #expect(Darwin.lstat(originalQuarantineURL.path, &originalStatus) == 0)
  #expect(Darwin.lstat(restoredQuarantineURL.path, &restoredStatus) == 0)
  #expect(originalStatus.st_ino != restoredStatus.st_ino)
  let restoredAttemptStore = CoreDataMigrationAttemptStore(directory: restoredDirectory)
  let restoredAttempt = try restoredAttemptStore.load()
  #expect(restoredAttempt == discardingAttempt)

  try CoreDataGenerationRecovery.discardUnbound(
    directory: restoredDirectory,
    expectedAttempt: restoredAttempt,
    sourceModel: sourceModel,
    destinationModel: destinationModel,
    sourceAudit: { context in
      let request = NSFetchRequest<NSFetchRequestResult>(entityName: "Item")
      guard try context.count(for: request) == 1 else {
        throw CoreDataGenerationRecoveryError.auditRejected
      }
    }
  )

  #expect(
    try StoreBindingManifestStore(directory: restoredDirectory).load()
      == fixture.initialManifest
  )
  #expect(!CoreDataSQLiteStoreFamily.isOccupied(at: restoredDestinationURL))
  #expect(throws: CoreDataMigrationAttemptStoreError.missing) {
    try restoredAttemptStore.load()
  }
  let sourceStack = try CoreDataStoreStack.open(
    model: sourceModel,
    url: fixture.sourceGeneration.storeURL(in: restoredDirectory),
    readOnly: true
  )
  defer { try? sourceStack.close() }
  let restoredIDs = try sourceStack.context.performAndWait {
    let request = NSFetchRequest<NSDictionary>(entityName: "Item")
    request.resultType = .dictionaryResultType
    request.propertiesToFetch = ["id"]
    return try sourceStack.context.fetch(request).compactMap { $0["id"] as? UUID }
  }
  #expect(restoredIDs == [stableID])
}

@Test(
  arguments: [
    CoreDataGenerationDiscardBoundary.discardingStatePersisted,
    .destinationMemberQuarantined(suffix: ""),
    .destinationQuarantined,
    .destinationRemoved,
    .stagingRemoved,
  ]
)
func verifiedDiscardResumesAfterEveryPreFinalizationInterruption(
  boundary: CoreDataGenerationDiscardBoundary
) throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let sourceModel = makeItemModel(includesNormalizedTitle: false)
  let destinationModel = makeItemModel(includesNormalizedTitle: true)
  let stableID = UUID(uuidString: "00000000-0000-0000-0000-000000000D11")!
  try fixture.createSource(model: sourceModel, rows: [(stableID, "Keep Source")])
  try fixture.forceManifestCommitFailure(
    sourceModel: sourceModel,
    destinationModel: destinationModel
  )
  try fixture.repairOriginalManifestFile()
  let attemptStore = CoreDataMigrationAttemptStore(directory: fixture.directory)
  let verifiedAttempt = try attemptStore.load()
  let verifiedFingerprint = try #require(verifiedAttempt.destinationFingerprint)

  #expect(throws: CoreDataGenerationRecoveryError.discardFailed) {
    try CoreDataGenerationRecovery.discardUnbound(
      directory: fixture.directory,
      expectedAttempt: verifiedAttempt,
      sourceModel: sourceModel,
      destinationModel: destinationModel,
      sourceAudit: { _ in },
      interruptAfter: { $0 == boundary }
    )
  }

  let resumableAttempt = try attemptStore.load()
  #expect(resumableAttempt.phase == .discarding)
  #expect(resumableAttempt.destinationFingerprint == verifiedFingerprint)
  let destinationURL = fixture.destinationGeneration.storeURL(in: fixture.directory)
  let quarantineURL = CoreDataSQLiteStoreQuarantine.storeURL(
    for: resumableAttempt,
    directory: fixture.directory
  )
  if boundary == .destinationMemberQuarantined(suffix: "") {
    #expect(FileManager.default.fileExists(atPath: quarantineURL.path))
    #expect(!FileManager.default.fileExists(atPath: destinationURL.path))
  }
  if boundary == .destinationQuarantined {
    #expect(!CoreDataSQLiteStoreFamily.isOccupied(at: destinationURL))
    #expect(try CoreDataSQLiteStoreFingerprint.capture(at: quarantineURL) == verifiedFingerprint)
  }

  try CoreDataGenerationRecovery.discardUnbound(
    directory: fixture.directory,
    expectedAttempt: resumableAttempt,
    sourceModel: sourceModel,
    destinationModel: destinationModel,
    sourceAudit: { _ in }
  )

  #expect(try fixture.manifestStore.load() == fixture.initialManifest)
  #expect(throws: CoreDataMigrationAttemptStoreError.missing) {
    try attemptStore.load()
  }
  #expect(
    CoreDataSQLiteStoreFamily.isOccupied(
      at: fixture.destinationGeneration.storeURL(in: fixture.directory)
    ) == false
  )
  let sourceRows = try fixture.fetchRows(
    model: sourceModel,
    generation: fixture.sourceGeneration
  )
  #expect(sourceRows.count == 1)
  #expect(sourceRows.first?.0 == stableID)
  #expect(sourceRows.first?.1 == "Keep Source")
}

@Test(arguments: QuarantineDirectorySyncFailure.allCases)
func verifiedDiscardResumesAfterDirectorySynchronizationFailure(
  failure: QuarantineDirectorySyncFailure
) throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let sourceModel = makeItemModel(includesNormalizedTitle: false)
  let destinationModel = makeItemModel(includesNormalizedTitle: true)
  try fixture.createSource(
    model: sourceModel,
    rows: [(UUID(uuidString: "00000000-0000-0000-0000-000000000D38")!, "Source")]
  )
  try fixture.forceManifestCommitFailure(
    sourceModel: sourceModel,
    destinationModel: destinationModel
  )
  try fixture.repairOriginalManifestFile()
  let attemptStore = CoreDataMigrationAttemptStore(directory: fixture.directory)
  let verifiedAttempt = try attemptStore.load()
  let verifiedFingerprint = try #require(verifiedAttempt.destinationFingerprint)
  let failureInjector = QuarantineSyncFailureInjector(failingCall: failure.callNumber)

  #expect(throws: CoreDataGenerationRecoveryError.discardFailed) {
    try CoreDataGenerationRecovery.discardUnbound(
      directory: fixture.directory,
      expectedAttempt: verifiedAttempt,
      sourceModel: sourceModel,
      destinationModel: destinationModel,
      quarantineSynchronizer: failureInjector.synchronizer,
      sourceAudit: { _ in }
    )
  }

  let discardingAttempt = try attemptStore.load()
  #expect(discardingAttempt.phase == .discarding)
  #expect(failureInjector.callCount == failure.callNumber)
  let destinationURL = fixture.destinationGeneration.storeURL(in: fixture.directory)
  let quarantineURL = CoreDataSQLiteStoreQuarantine.storeURL(
    for: discardingAttempt,
    directory: fixture.directory
  )
  switch failure {
  case .afterQuarantine:
    #expect(!CoreDataSQLiteStoreFamily.isOccupied(at: destinationURL))
    #expect(try CoreDataSQLiteStoreFingerprint.capture(at: quarantineURL) == verifiedFingerprint)
  case .afterDeletion:
    #expect(!CoreDataSQLiteStoreFamily.isOccupied(at: destinationURL))
    #expect(!CoreDataSQLiteStoreFamily.isOccupied(at: quarantineURL))
  }

  try CoreDataGenerationRecovery.discardUnbound(
    directory: fixture.directory,
    expectedAttempt: discardingAttempt,
    sourceModel: sourceModel,
    destinationModel: destinationModel,
    sourceAudit: { _ in }
  )
  #expect(throws: CoreDataMigrationAttemptStoreError.missing) {
    try attemptStore.load()
  }
}

@Test func unsupportedExclusiveRenameNeverFallsBackToOverwritingRename() throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let sourceModel = makeItemModel(includesNormalizedTitle: false)
  let destinationModel = makeItemModel(includesNormalizedTitle: true)
  try fixture.createSource(
    model: sourceModel,
    rows: [(UUID(uuidString: "00000000-0000-0000-0000-000000000D39")!, "Source")]
  )
  try fixture.forceManifestCommitFailure(
    sourceModel: sourceModel,
    destinationModel: destinationModel
  )
  try fixture.repairOriginalManifestFile()
  let attemptStore = CoreDataMigrationAttemptStore(directory: fixture.directory)
  let verifiedAttempt = try attemptStore.load()
  let verifiedFingerprint = try #require(verifiedAttempt.destinationFingerprint)
  let recorder = QuarantineFileOperationRecorder()
  let unsupportedFileSystem = CoreDataSQLiteStoreQuarantineFileSystem(
    renameExclusive: { _, _, _ in
      recorder.recordRename()
      return .init(result: -1, systemCode: ENOTSUP)
    },
    unlink: { _, _ in
      recorder.recordUnlink()
      return .init(result: -1, systemCode: EIO)
    }
  )

  #expect(throws: CoreDataGenerationRecoveryError.discardFailed) {
    try CoreDataGenerationRecovery.discardUnbound(
      directory: fixture.directory,
      expectedAttempt: verifiedAttempt,
      sourceModel: sourceModel,
      destinationModel: destinationModel,
      quarantineFileSystem: unsupportedFileSystem,
      sourceAudit: { _ in }
    )
  }

  let discardingAttempt = try attemptStore.load()
  let destinationURL = fixture.destinationGeneration.storeURL(in: fixture.directory)
  let quarantineURL = CoreDataSQLiteStoreQuarantine.storeURL(
    for: discardingAttempt,
    directory: fixture.directory
  )
  #expect(recorder.renameCount == 1)
  #expect(recorder.unlinkCount == 0)
  #expect(try CoreDataSQLiteStoreFingerprint.capture(at: destinationURL) == verifiedFingerprint)
  #expect(!CoreDataSQLiteStoreFamily.isOccupied(at: quarantineURL))
  #expect(discardingAttempt.phase == .discarding)

  try CoreDataGenerationRecovery.discardUnbound(
    directory: fixture.directory,
    expectedAttempt: discardingAttempt,
    sourceModel: sourceModel,
    destinationModel: destinationModel,
    sourceAudit: { _ in }
  )
}

@Test func discardResumesAfterQuarantineUnlinkFailure() throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let sourceModel = makeItemModel(includesNormalizedTitle: false)
  let destinationModel = makeItemModel(includesNormalizedTitle: true)
  try fixture.createSource(
    model: sourceModel,
    rows: [(UUID(uuidString: "00000000-0000-0000-0000-000000000D40")!, "Source")]
  )
  try fixture.forceManifestCommitFailure(
    sourceModel: sourceModel,
    destinationModel: destinationModel
  )
  try fixture.repairOriginalManifestFile()
  let attemptStore = CoreDataMigrationAttemptStore(directory: fixture.directory)
  let verifiedAttempt = try attemptStore.load()
  let verifiedFingerprint = try #require(verifiedAttempt.destinationFingerprint)
  let recorder = QuarantineFileOperationRecorder()
  let liveFileSystem = CoreDataSQLiteStoreQuarantineFileSystem.live
  let failingFileSystem = CoreDataSQLiteStoreQuarantineFileSystem(
    renameExclusive: liveFileSystem.renameExclusive,
    unlink: { directoryDescriptor, name in
      guard recorder.nextUnlinkCall() != 1 else {
        return .init(result: -1, systemCode: EIO)
      }
      return liveFileSystem.unlink(directoryDescriptor, name)
    }
  )

  #expect(throws: CoreDataGenerationRecoveryError.discardFailed) {
    try CoreDataGenerationRecovery.discardUnbound(
      directory: fixture.directory,
      expectedAttempt: verifiedAttempt,
      sourceModel: sourceModel,
      destinationModel: destinationModel,
      quarantineFileSystem: failingFileSystem,
      sourceAudit: { _ in }
    )
  }

  let discardingAttempt = try attemptStore.load()
  let destinationURL = fixture.destinationGeneration.storeURL(in: fixture.directory)
  let quarantineURL = CoreDataSQLiteStoreQuarantine.storeURL(
    for: discardingAttempt,
    directory: fixture.directory
  )
  #expect(recorder.unlinkCount == 1)
  #expect(!CoreDataSQLiteStoreFamily.isOccupied(at: destinationURL))
  #expect(try CoreDataSQLiteStoreFingerprint.capture(at: quarantineURL) == verifiedFingerprint)

  try CoreDataGenerationRecovery.discardUnbound(
    directory: fixture.directory,
    expectedAttempt: discardingAttempt,
    sourceModel: sourceModel,
    destinationModel: destinationModel,
    sourceAudit: { _ in }
  )
  #expect(throws: CoreDataMigrationAttemptStoreError.missing) {
    try attemptStore.load()
  }
}

@Test func discardingRetryFinishesAPartiallyDeletedSQLiteFamily() throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let sourceModel = makeItemModel(includesNormalizedTitle: false)
  let destinationModel = makeItemModel(includesNormalizedTitle: true)
  try fixture.createSource(
    model: sourceModel,
    rows: [(UUID(uuidString: "00000000-0000-0000-0000-000000000D19")!, "Keep Source")]
  )
  let destinationURL = fixture.destinationGeneration.storeURL(in: fixture.directory)
  try fixture.create(
    model: destinationModel,
    url: destinationURL,
    rows: [(UUID(uuidString: "00000000-0000-0000-0000-000000000D20")!, "Discard Me")]
  )
  let initialFingerprint = try CoreDataSQLiteStoreFingerprint.capture(at: destinationURL)
  let journalURL = URL(filePath: destinationURL.path + "-journal")
  let journalBytes = Data("owned-interrupted-journal".utf8)
  try journalBytes.write(to: journalURL)
  var journalStatus = stat()
  #expect(Darwin.lstat(journalURL.path, &journalStatus) == 0)
  let journalMember = try #require(
    CoreDataSQLiteStoreFingerprint.Member(
      suffix: "-journal",
      deviceID: UInt64(journalStatus.st_dev),
      inode: UInt64(journalStatus.st_ino),
      byteCount: UInt64(journalStatus.st_size),
      digest: Data(SHA256.hash(data: journalBytes))
    )
  )
  let fingerprint = CoreDataSQLiteStoreFingerprint(
    storeUUID: initialFingerprint.storeUUID,
    members: initialFingerprint.members + [journalMember]
  )
  let preparingAttempt = try #require(
    CoreDataMigrationAttempt(
      attemptID: UUID(uuidString: "00000000-0000-0000-0000-000000000D21")!,
      sourceGeneration: fixture.sourceGeneration,
      destinationGeneration: fixture.destinationGeneration,
      phase: .preparing
    )
  )
  let discardingAttempt = try #require(
    preparingAttempt.settingVerified(destinationFingerprint: fingerprint).settingDiscarding()
  )
  let attemptStore = CoreDataMigrationAttemptStore(directory: fixture.directory)
  try attemptStore.save(discardingAttempt)

  try FileManager.default.removeItem(at: destinationURL)
  #expect(FileManager.default.fileExists(atPath: journalURL.path))

  try CoreDataGenerationRecovery.discardUnbound(
    directory: fixture.directory,
    expectedAttempt: discardingAttempt,
    sourceModel: sourceModel,
    destinationModel: destinationModel,
    sourceAudit: { _ in }
  )

  #expect(CoreDataSQLiteStoreFamily.isOccupied(at: destinationURL) == false)
  #expect(throws: CoreDataMigrationAttemptStoreError.missing) {
    try attemptStore.load()
  }
}

@Test func verifiedDiscardCompletedBeforeInterruptionNeedsNoRecoveryOnRelaunch() throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let sourceModel = makeItemModel(includesNormalizedTitle: false)
  let destinationModel = makeItemModel(includesNormalizedTitle: true)
  try fixture.createSource(
    model: sourceModel,
    rows: [(UUID(uuidString: "00000000-0000-0000-0000-000000000D12")!, "Keep Source")]
  )
  try fixture.forceManifestCommitFailure(
    sourceModel: sourceModel,
    destinationModel: destinationModel
  )
  try fixture.repairOriginalManifestFile()
  let attemptStore = CoreDataMigrationAttemptStore(directory: fixture.directory)
  let verifiedAttempt = try attemptStore.load()

  #expect(throws: CoreDataGenerationRecoveryError.discardFailed) {
    try CoreDataGenerationRecovery.discardUnbound(
      directory: fixture.directory,
      expectedAttempt: verifiedAttempt,
      sourceModel: sourceModel,
      destinationModel: destinationModel,
      sourceAudit: { _ in },
      interruptAfter: { $0 == .attemptJournalRemoved }
    )
  }

  #expect(throws: CoreDataMigrationAttemptStoreError.missing) {
    try attemptStore.load()
  }
  #expect(
    try CoreDataGenerationResolver.resolve(
      directory: fixture.directory,
      activeModel: sourceModel,
      recoveryModel: sourceModel,
      activeAudit: { _ in },
      recoveryAudit: { _ in }
    ) == .active(fixture.sourceGeneration)
  )
}

@Test func discardingAttemptCannotBeAdoptedAsTheActiveGeneration() throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let sourceModel = makeItemModel(includesNormalizedTitle: false)
  let destinationModel = makeItemModel(includesNormalizedTitle: true)
  try fixture.createSource(
    model: sourceModel,
    rows: [(UUID(uuidString: "00000000-0000-0000-0000-000000000D18")!, "Keep Source")]
  )
  try fixture.forceManifestCommitFailure(
    sourceModel: sourceModel,
    destinationModel: destinationModel
  )
  try fixture.repairOriginalManifestFile()
  let attemptStore = CoreDataMigrationAttemptStore(directory: fixture.directory)
  let verifiedAttempt = try attemptStore.load()

  #expect(throws: CoreDataGenerationRecoveryError.discardFailed) {
    try CoreDataGenerationRecovery.discardUnbound(
      directory: fixture.directory,
      expectedAttempt: verifiedAttempt,
      sourceModel: sourceModel,
      destinationModel: destinationModel,
      sourceAudit: { _ in },
      interruptAfter: { $0 == .discardingStatePersisted }
    )
  }
  let discardingAttempt = try attemptStore.load()
  #expect(discardingAttempt.phase == .discarding)

  #expect(throws: CoreDataGenerationRecoveryError.attemptMismatch) {
    try CoreDataGenerationRecovery.adoptVerified(
      directory: fixture.directory,
      expectedAttempt: discardingAttempt,
      sourceModel: sourceModel,
      destinationModel: destinationModel,
      sourceAudit: { _ in },
      destinationAudit: { _ in }
    )
  }

  #expect(try attemptStore.load() == discardingAttempt)
  #expect(try fixture.manifestStore.load() == fixture.initialManifest)
  #expect(
    CoreDataSQLiteStoreFamily.isOccupied(
      at: fixture.destinationGeneration.storeURL(in: fixture.directory)
    )
  )
}

@Test func discardPreservesADestinationThatNoLongerMatchesTheVerifiedAttempt() throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let sourceModel = makeItemModel(includesNormalizedTitle: false)
  let destinationModel = makeItemModel(includesNormalizedTitle: true)
  try fixture.createSource(
    model: sourceModel,
    rows: [(UUID(uuidString: "00000000-0000-0000-0000-000000000324")!, "Source")]
  )
  try fixture.forceManifestCommitFailure(
    sourceModel: sourceModel,
    destinationModel: destinationModel
  )
  try fixture.repairOriginalManifestFile()
  let attemptStore = CoreDataMigrationAttemptStore(directory: fixture.directory)
  let attempt = try attemptStore.load()
  #expect(attempt.destinationFingerprint != nil)

  let replacementID = UUID(uuidString: "00000000-0000-0000-0000-000000000325")!
  try fixture.replaceDestination(
    model: destinationModel,
    rows: [(replacementID, "Replacement")]
  )

  #expect(throws: CoreDataGenerationRecoveryError.destinationIdentityMismatch) {
    try CoreDataGenerationRecovery.discardUnbound(
      directory: fixture.directory,
      expectedAttempt: attempt,
      sourceModel: sourceModel,
      destinationModel: destinationModel
    ) { _ in }
  }

  #expect(try attemptStore.load() == attempt)
  let replacementRows = try fixture.fetchRows(
    model: destinationModel,
    generation: fixture.destinationGeneration
  )
  #expect(replacementRows.count == 1)
  #expect(replacementRows.first?.0 == replacementID)
  #expect(replacementRows.first?.1 == "Replacement")
}

@Test func resumedDiscardRejectsAReplacementCreatedAfterDeletionWasAuthorized() throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let sourceModel = makeItemModel(includesNormalizedTitle: false)
  let destinationModel = makeItemModel(includesNormalizedTitle: true)
  try fixture.createSource(
    model: sourceModel,
    rows: [(UUID(uuidString: "00000000-0000-0000-0000-000000000D13")!, "Source")]
  )
  try fixture.forceManifestCommitFailure(
    sourceModel: sourceModel,
    destinationModel: destinationModel
  )
  try fixture.repairOriginalManifestFile()
  let attemptStore = CoreDataMigrationAttemptStore(directory: fixture.directory)
  let verifiedAttempt = try attemptStore.load()

  #expect(throws: CoreDataGenerationRecoveryError.discardFailed) {
    try CoreDataGenerationRecovery.discardUnbound(
      directory: fixture.directory,
      expectedAttempt: verifiedAttempt,
      sourceModel: sourceModel,
      destinationModel: destinationModel,
      sourceAudit: { _ in },
      interruptAfter: { $0 == .discardingStatePersisted }
    )
  }
  let discardingAttempt = try attemptStore.load()
  #expect(discardingAttempt.phase == .discarding)

  let replacementID = UUID(uuidString: "00000000-0000-0000-0000-000000000D14")!
  try fixture.replaceDestination(
    model: destinationModel,
    rows: [(replacementID, "Replacement")]
  )

  #expect(throws: CoreDataGenerationRecoveryError.destinationIdentityMismatch) {
    try CoreDataGenerationRecovery.discardUnbound(
      directory: fixture.directory,
      expectedAttempt: discardingAttempt,
      sourceModel: sourceModel,
      destinationModel: destinationModel,
      sourceAudit: { _ in }
    )
  }

  #expect(try attemptStore.load() == discardingAttempt)
  let replacementRows = try fixture.fetchRows(
    model: destinationModel,
    generation: fixture.destinationGeneration
  )
  #expect(replacementRows.count == 1)
  #expect(replacementRows.first?.0 == replacementID)
  #expect(replacementRows.first?.1 == "Replacement")
}

@Test func discardPreservesAReplacementInsertedAfterMemberValidation() throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let sourceModel = makeItemModel(includesNormalizedTitle: false)
  let destinationModel = makeItemModel(includesNormalizedTitle: true)
  try fixture.createSource(
    model: sourceModel,
    rows: [(UUID(uuidString: "00000000-0000-0000-0000-000000000D31")!, "Source")]
  )
  try fixture.forceManifestCommitFailure(
    sourceModel: sourceModel,
    destinationModel: destinationModel
  )
  try fixture.repairOriginalManifestFile()
  let attemptStore = CoreDataMigrationAttemptStore(directory: fixture.directory)
  let verifiedAttempt = try attemptStore.load()
  let verifiedFingerprint = try #require(verifiedAttempt.destinationFingerprint)

  let destinationURL = fixture.destinationGeneration.storeURL(in: fixture.directory)
  let replacementURL = fixture.directory.appending(path: "Replacement.sqlite")
  let displacedURL = fixture.directory.appending(path: "Displaced.sqlite")
  let replacementID = UUID(uuidString: "00000000-0000-0000-0000-000000000D32")!
  try fixture.create(
    model: destinationModel,
    url: replacementURL,
    rows: [(replacementID, "Replacement")]
  )
  let replacementFingerprint = try CoreDataSQLiteStoreFingerprint.capture(at: replacementURL)
  let swap = ValidatedDestinationSwap(
    destinationURL: destinationURL,
    replacementURL: replacementURL,
    displacedURL: displacedURL
  )

  #expect(throws: CoreDataGenerationRecoveryError.destinationIdentityMismatch) {
    try CoreDataGenerationRecovery.discardUnbound(
      directory: fixture.directory,
      expectedAttempt: verifiedAttempt,
      sourceModel: sourceModel,
      destinationModel: destinationModel,
      sourceAudit: { _ in },
      interruptAfter: { boundary in
        guard boundary == .destinationMemberValidated(suffix: "") else { return false }
        return swap.performOnce()
      }
    )
  }

  #expect(swap.didRun)
  #expect(swap.failureDescription == nil)
  #expect(try CoreDataSQLiteStoreFingerprint.capture(at: destinationURL) == replacementFingerprint)
  #expect(try CoreDataSQLiteStoreFingerprint.capture(at: displacedURL) == verifiedFingerprint)
  #expect(try attemptStore.load().phase == .discarding)
}

@Test func discardRejectsAnUnexpectedAttemptQuarantineEntry() throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let sourceModel = makeItemModel(includesNormalizedTitle: false)
  let destinationModel = makeItemModel(includesNormalizedTitle: true)
  try fixture.createSource(
    model: sourceModel,
    rows: [(UUID(uuidString: "00000000-0000-0000-0000-000000000D33")!, "Source")]
  )
  try fixture.forceManifestCommitFailure(
    sourceModel: sourceModel,
    destinationModel: destinationModel
  )
  try fixture.repairOriginalManifestFile()
  let attemptStore = CoreDataMigrationAttemptStore(directory: fixture.directory)
  let verifiedAttempt = try attemptStore.load()

  #expect(throws: CoreDataGenerationRecoveryError.discardFailed) {
    try CoreDataGenerationRecovery.discardUnbound(
      directory: fixture.directory,
      expectedAttempt: verifiedAttempt,
      sourceModel: sourceModel,
      destinationModel: destinationModel,
      sourceAudit: { _ in },
      interruptAfter: { $0 == .discardingStatePersisted }
    )
  }
  let discardingAttempt = try attemptStore.load()
  let quarantineURL = CoreDataSQLiteStoreQuarantine.storeURL(
    for: discardingAttempt,
    directory: fixture.directory
  )
  let unexpectedURL = URL(filePath: quarantineURL.path + "-unexpected")
  let unexpectedBytes = Data("not-owned-by-the-attempt".utf8)
  try unexpectedBytes.write(to: unexpectedURL)

  #expect(throws: CoreDataGenerationRecoveryError.destinationIdentityMismatch) {
    try CoreDataGenerationRecovery.discardUnbound(
      directory: fixture.directory,
      expectedAttempt: discardingAttempt,
      sourceModel: sourceModel,
      destinationModel: destinationModel,
      sourceAudit: { _ in }
    )
  }

  #expect(try Data(contentsOf: unexpectedURL) == unexpectedBytes)
  #expect(try attemptStore.load() == discardingAttempt)
}

@Test func discardRejectsAnUnexpectedQuarantineEntryAddedDuringDeletion() throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let sourceModel = makeItemModel(includesNormalizedTitle: false)
  let destinationModel = makeItemModel(includesNormalizedTitle: true)
  try fixture.createSource(
    model: sourceModel,
    rows: [(UUID(uuidString: "00000000-0000-0000-0000-000000000D41")!, "Source")]
  )
  try fixture.forceManifestCommitFailure(
    sourceModel: sourceModel,
    destinationModel: destinationModel
  )
  try fixture.repairOriginalManifestFile()
  let attemptStore = CoreDataMigrationAttemptStore(directory: fixture.directory)
  let verifiedAttempt = try attemptStore.load()
  let quarantineURL = CoreDataSQLiteStoreQuarantine.storeURL(
    for: verifiedAttempt,
    directory: fixture.directory
  )
  let seedName = ".late-quarantine-seed"
  let seedURL = fixture.directory.appending(path: seedName)
  let unexpectedName = quarantineURL.lastPathComponent + "-unexpected"
  let unexpectedURL = fixture.directory.appending(path: unexpectedName)
  let unexpectedBytes = Data("not-owned-by-the-attempt".utf8)
  try unexpectedBytes.write(to: seedURL)
  let recorder = QuarantineFileOperationRecorder()
  let liveFileSystem = CoreDataSQLiteStoreQuarantineFileSystem.live
  let injectingFileSystem = CoreDataSQLiteStoreQuarantineFileSystem(
    renameExclusive: liveFileSystem.renameExclusive,
    unlink: { directoryDescriptor, name in
      if recorder.nextUnlinkCall() == 1 {
        _ = liveFileSystem.renameExclusive(
          directoryDescriptor,
          seedName,
          unexpectedName
        )
      }
      return liveFileSystem.unlink(directoryDescriptor, name)
    }
  )

  #expect(throws: CoreDataGenerationRecoveryError.destinationIdentityMismatch) {
    try CoreDataGenerationRecovery.discardUnbound(
      directory: fixture.directory,
      expectedAttempt: verifiedAttempt,
      sourceModel: sourceModel,
      destinationModel: destinationModel,
      quarantineFileSystem: injectingFileSystem,
      sourceAudit: { _ in }
    )
  }

  #expect(recorder.unlinkCount > 0)
  #expect(try Data(contentsOf: unexpectedURL) == unexpectedBytes)
  #expect(try attemptStore.load().phase == .discarding)
}

@Test func discardPreservesCanonicalAndQuarantineNameCollision() throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let sourceModel = makeItemModel(includesNormalizedTitle: false)
  let destinationModel = makeItemModel(includesNormalizedTitle: true)
  try fixture.createSource(
    model: sourceModel,
    rows: [(UUID(uuidString: "00000000-0000-0000-0000-000000000D34")!, "Source")]
  )
  try fixture.forceManifestCommitFailure(
    sourceModel: sourceModel,
    destinationModel: destinationModel
  )
  try fixture.repairOriginalManifestFile()
  let attemptStore = CoreDataMigrationAttemptStore(directory: fixture.directory)
  let verifiedAttempt = try attemptStore.load()

  #expect(throws: CoreDataGenerationRecoveryError.discardFailed) {
    try CoreDataGenerationRecovery.discardUnbound(
      directory: fixture.directory,
      expectedAttempt: verifiedAttempt,
      sourceModel: sourceModel,
      destinationModel: destinationModel,
      sourceAudit: { _ in },
      interruptAfter: { $0 == .discardingStatePersisted }
    )
  }
  let discardingAttempt = try attemptStore.load()
  let destinationURL = fixture.destinationGeneration.storeURL(in: fixture.directory)
  let quarantineURL = CoreDataSQLiteStoreQuarantine.storeURL(
    for: discardingAttempt,
    directory: fixture.directory
  )
  try FileManager.default.copyItem(at: destinationURL, to: quarantineURL)

  #expect(throws: CoreDataGenerationRecoveryError.destinationIdentityMismatch) {
    try CoreDataGenerationRecovery.discardUnbound(
      directory: fixture.directory,
      expectedAttempt: discardingAttempt,
      sourceModel: sourceModel,
      destinationModel: destinationModel,
      sourceAudit: { _ in }
    )
  }

  #expect(FileManager.default.fileExists(atPath: destinationURL.path))
  #expect(FileManager.default.fileExists(atPath: quarantineURL.path))
  #expect(try attemptStore.load() == discardingAttempt)
}

@Test func discardPreservesAReplacementCreatedAfterQuarantine() throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let sourceModel = makeItemModel(includesNormalizedTitle: false)
  let destinationModel = makeItemModel(includesNormalizedTitle: true)
  try fixture.createSource(
    model: sourceModel,
    rows: [(UUID(uuidString: "00000000-0000-0000-0000-000000000D35")!, "Source")]
  )
  try fixture.forceManifestCommitFailure(
    sourceModel: sourceModel,
    destinationModel: destinationModel
  )
  try fixture.repairOriginalManifestFile()
  let attemptStore = CoreDataMigrationAttemptStore(directory: fixture.directory)
  let verifiedAttempt = try attemptStore.load()
  let verifiedFingerprint = try #require(verifiedAttempt.destinationFingerprint)

  #expect(throws: CoreDataGenerationRecoveryError.discardFailed) {
    try CoreDataGenerationRecovery.discardUnbound(
      directory: fixture.directory,
      expectedAttempt: verifiedAttempt,
      sourceModel: sourceModel,
      destinationModel: destinationModel,
      sourceAudit: { _ in },
      interruptAfter: { $0 == .destinationQuarantined }
    )
  }
  let discardingAttempt = try attemptStore.load()
  let destinationURL = fixture.destinationGeneration.storeURL(in: fixture.directory)
  let quarantineURL = CoreDataSQLiteStoreQuarantine.storeURL(
    for: discardingAttempt,
    directory: fixture.directory
  )
  #expect(try CoreDataSQLiteStoreFingerprint.capture(at: quarantineURL) == verifiedFingerprint)

  let replacementID = UUID(uuidString: "00000000-0000-0000-0000-000000000D36")!
  try fixture.create(
    model: destinationModel,
    url: destinationURL,
    rows: [(replacementID, "Replacement")]
  )
  let replacementFingerprint = try CoreDataSQLiteStoreFingerprint.capture(at: destinationURL)

  #expect(throws: CoreDataGenerationRecoveryError.destinationIdentityMismatch) {
    try CoreDataGenerationRecovery.discardUnbound(
      directory: fixture.directory,
      expectedAttempt: discardingAttempt,
      sourceModel: sourceModel,
      destinationModel: destinationModel,
      sourceAudit: { _ in }
    )
  }

  #expect(try CoreDataSQLiteStoreFingerprint.capture(at: destinationURL) == replacementFingerprint)
  #expect(try CoreDataSQLiteStoreFingerprint.capture(at: quarantineURL) == verifiedFingerprint)
  #expect(try attemptStore.load() == discardingAttempt)
}

@Test(arguments: InvalidDestinationEntryKind.allCases)
func discardRejectsInvalidDestinationEntryTypes(
  kind: InvalidDestinationEntryKind
) throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let sourceModel = makeItemModel(includesNormalizedTitle: false)
  let destinationModel = makeItemModel(includesNormalizedTitle: true)
  try fixture.createSource(
    model: sourceModel,
    rows: [(UUID(uuidString: "00000000-0000-0000-0000-000000000D37")!, "Source")]
  )
  try fixture.forceManifestCommitFailure(
    sourceModel: sourceModel,
    destinationModel: destinationModel
  )
  try fixture.repairOriginalManifestFile()
  let attemptStore = CoreDataMigrationAttemptStore(directory: fixture.directory)
  let verifiedAttempt = try attemptStore.load()
  let verifiedFingerprint = try #require(verifiedAttempt.destinationFingerprint)

  #expect(throws: CoreDataGenerationRecoveryError.discardFailed) {
    try CoreDataGenerationRecovery.discardUnbound(
      directory: fixture.directory,
      expectedAttempt: verifiedAttempt,
      sourceModel: sourceModel,
      destinationModel: destinationModel,
      sourceAudit: { _ in },
      interruptAfter: { $0 == .discardingStatePersisted }
    )
  }
  let discardingAttempt = try attemptStore.load()
  let destinationURL = fixture.destinationGeneration.storeURL(in: fixture.directory)
  let displacedURL = fixture.directory.appending(path: "Displaced.sqlite")
  try moveSQLiteFamily(from: destinationURL, to: displacedURL)

  let victimURL = fixture.directory.appending(path: "Victim.txt")
  let victimBytes = Data("must-not-be-touched".utf8)
  switch kind {
  case .symbolicLink:
    try victimBytes.write(to: victimURL)
    try FileManager.default.createSymbolicLink(
      at: destinationURL,
      withDestinationURL: victimURL
    )
  case .directory:
    try FileManager.default.createDirectory(
      at: destinationURL,
      withIntermediateDirectories: false
    )
  case .fifo:
    #expect(Darwin.mkfifo(destinationURL.path, mode_t(S_IRUSR | S_IWUSR)) == 0)
  }

  #expect(throws: CoreDataGenerationRecoveryError.destinationIdentityMismatch) {
    try CoreDataGenerationRecovery.discardUnbound(
      directory: fixture.directory,
      expectedAttempt: discardingAttempt,
      sourceModel: sourceModel,
      destinationModel: destinationModel,
      sourceAudit: { _ in }
    )
  }

  var status = stat()
  #expect(Darwin.lstat(destinationURL.path, &status) == 0)
  #expect(status.st_mode & S_IFMT == kind.expectedFileType)
  if kind == .symbolicLink {
    #expect(try Data(contentsOf: victimURL) == victimBytes)
  }
  #expect(try CoreDataSQLiteStoreFingerprint.capture(at: displacedURL) == verifiedFingerprint)
  #expect(try attemptStore.load() == discardingAttempt)
}

@Test func discardingAnUnboundMigrationRequiresAUsableSourceGeneration() throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let sourceModel = makeItemModel(includesNormalizedTitle: false)
  let destinationModel = makeItemModel(includesNormalizedTitle: true)
  try fixture.createSource(
    model: sourceModel,
    rows: [(UUID(uuidString: "00000000-0000-0000-0000-000000000320")!, "Source")]
  )
  try fixture.forceManifestCommitFailure(
    sourceModel: sourceModel,
    destinationModel: destinationModel
  )
  try fixture.repairOriginalManifestFile()
  let attemptStore = CoreDataMigrationAttemptStore(directory: fixture.directory)
  let attempt = try attemptStore.load()

  #expect(throws: CoreDataGenerationRecoveryError.auditRejected) {
    try CoreDataGenerationRecovery.discardUnbound(
      directory: fixture.directory,
      expectedAttempt: attempt,
      sourceModel: sourceModel,
      destinationModel: destinationModel
    ) { _ in
      throw CoreDataGenerationRecoveryError.auditRejected
    }
  }

  #expect(try attemptStore.load() == attempt)
  #expect(
    CoreDataSQLiteStoreFamily.isOccupied(
      at: fixture.destinationGeneration.storeURL(in: fixture.directory)
    )
  )
}

@Test func pendingMigrationBlocksOrdinaryRetryAndNormalGenerationResolution() throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let sourceModel = makeItemModel(includesNormalizedTitle: false)
  let destinationModel = makeItemModel(includesNormalizedTitle: true)
  try fixture.createSource(
    model: sourceModel,
    rows: [(UUID(uuidString: "00000000-0000-0000-0000-000000000319")!, "Pending")]
  )
  try fixture.forceManifestCommitFailure(
    sourceModel: sourceModel,
    destinationModel: destinationModel
  )
  try fixture.repairOriginalManifestFile()
  let attempt = try CoreDataMigrationAttemptStore(directory: fixture.directory).load()

  #expect(throws: CoreDataGenerationMigrationError.migrationRecoveryRequired) {
    try CoreDataGenerationMigrator.migrate(
      directory: fixture.directory,
      from: fixture.sourceGeneration,
      to: fixture.destinationGeneration,
      sourceModel: sourceModel,
      destinationModel: destinationModel
    ) { _ in }
  }

  let resolution = try CoreDataGenerationResolver.resolve(
    directory: fixture.directory,
    activeModel: sourceModel,
    recoveryModel: sourceModel,
    activeAudit: { _ in },
    recoveryAudit: { _ in }
  )
  #expect(resolution == .migrationRecoveryRequired(attempt))
  #expect(throws: CoreDataStoreStackError.unableToOpen) {
    try CoreDataStoreStack.open(
      model: sourceModel,
      url: fixture.sourceURL,
      readOnly: false
    )
  }
}

@Test func storeStackCloseIsIdempotentAndPreservesTheStore() throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let model = makeItemModel(includesNormalizedTitle: false)
  try fixture.createSource(model: model, rows: [])

  let stack = try CoreDataStoreStack.open(
    model: model,
    url: fixture.sourceURL,
    readOnly: false
  )
  #expect(stack.isOpen)
  try stack.close()
  try stack.close()

  #expect(stack.isOpen == false)
  #expect(stack.persistentStoreCount == 0)
  #expect(FileManager.default.fileExists(atPath: fixture.sourceURL.path))
  #expect(try fixture.fetchRows(model: model, generation: fixture.sourceGeneration).isEmpty)
}

@Test func readOnlyStoreVerificationDoesNotRequestAJournalModeChange() throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let model = makeItemModel(includesNormalizedTitle: false)
  try fixture.createSource(model: model, rows: [])

  let stack = try CoreDataStoreStack.open(model: model, url: fixture.sourceURL, readOnly: true)
  defer { try? stack.close() }

  #expect(stack.persistentStoreOptions?[NSSQLitePragmasOption] == nil)
}

@Test func closingTheStoreAlsoClosesEveryPinnedSnapshot() throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let model = makeItemModel(includesNormalizedTitle: false)
  try fixture.createSource(model: model, rows: [])
  let stack = try CoreDataStoreStack.open(model: model, url: fixture.sourceURL, readOnly: false)
  let snapshot = try stack.makePinnedSnapshot()

  try stack.close()

  #expect(snapshot.isOpen == false)
  #expect(throws: CoreDataQueryGenerationError.snapshotClosed) {
    try snapshot.perform { _ in () }
  }
}

@Test func failedActiveGenerationReportsRecoveryWithoutChangingTheBinding() throws {
  let fixture = try CoreDataGenerationFixture()
  defer { fixture.remove() }
  let sourceModel = makeItemModel(includesNormalizedTitle: false)
  let destinationModel = makeItemModel(includesNormalizedTitle: true)
  try fixture.createSource(
    model: sourceModel,
    rows: [(UUID(uuidString: "00000000-0000-0000-0000-000000000321")!, "Recover Me")]
  )
  _ = try CoreDataGenerationMigrator.migrate(
    directory: fixture.directory,
    from: fixture.sourceGeneration,
    to: fixture.destinationGeneration,
    sourceModel: sourceModel,
    destinationModel: destinationModel
  ) { _ in }
  try FileManager.default.removeItem(
    at: fixture.destinationGeneration.storeURL(in: fixture.directory)
  )

  let resolution = try CoreDataGenerationResolver.resolve(
    directory: fixture.directory,
    activeModel: destinationModel,
    recoveryModel: sourceModel,
    activeAudit: { context in
      let request = NSFetchRequest<NSDictionary>(entityName: "Item")
      request.resultType = .dictionaryResultType
      request.propertiesToFetch = ["normalizedTitle"]
      _ = try context.fetch(request)
    },
    recoveryAudit: { context in
      let request = NSFetchRequest<NSFetchRequestResult>(entityName: "Item")
      guard try context.count(for: request) == 1 else {
        throw CoreDataGenerationResolutionError.noUsableGeneration
      }
    }
  )

  #expect(
    resolution
      == .recoveryRequired(
        failedActive: fixture.destinationGeneration,
        verifiedRecovery: fixture.sourceGeneration
      )
  )
  #expect(
    try fixture.manifestStore.load()
      == StoreBindingManifest(
        activeGeneration: fixture.destinationGeneration,
        recoveryGeneration: fixture.sourceGeneration
      )
  )
  #expect(
    try fixture.fetchRows(model: sourceModel, generation: fixture.sourceGeneration).count == 1)
}

private struct CoreDataGenerationFixture {
  let directory: URL
  let sourceGeneration = StoreGeneration(1)
  let destinationGeneration = StoreGeneration(2)
  let manifestStore: StoreBindingManifestStore
  let initialManifest: StoreBindingManifest

  var sourceURL: URL {
    sourceGeneration.storeURL(in: directory)
  }

  init() throws {
    directory = FileManager.default.temporaryDirectory.appending(
      path: "DownTimedCoreDataTests-\(UUID().uuidString)",
      directoryHint: .isDirectory
    )
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    manifestStore = StoreBindingManifestStore(directory: directory)
    initialManifest = StoreBindingManifest(
      activeGeneration: sourceGeneration,
      recoveryGeneration: nil
    )
    try manifestStore.save(initialManifest)
  }

  func createSource(
    model: NSManagedObjectModel,
    rows: [(UUID, String)]
  ) throws {
    try create(model: model, generation: sourceGeneration, rows: rows)
  }

  func create(
    model: NSManagedObjectModel,
    generation: StoreGeneration,
    rows: [(UUID, String)]
  ) throws {
    try create(
      model: model,
      url: generation.storeURL(in: directory),
      rows: rows
    )
  }

  func create(
    model: NSManagedObjectModel,
    url: URL,
    rows: [(UUID, String)]
  ) throws {
    let stack = try CoreDataStoreStack.openWithinDirectoryLease(
      model: model,
      url: url,
      readOnly: false
    )
    defer { try? stack.close() }
    let context = stack.context
    try context.performAndWait {
      for row in rows {
        let object = NSEntityDescription.insertNewObject(forEntityName: "Item", into: context)
        object.setValue(row.0, forKey: "id")
        object.setValue(row.1, forKey: "title")
      }
      try context.save()
    }
  }

  func fetchRows(
    model: NSManagedObjectModel,
    generation: StoreGeneration
  ) throws -> [(UUID, String)] {
    let lease = try CoreDataDirectoryLease.acquire(directory: directory, mode: .shared)
    defer { lease.release() }
    let stack = try CoreDataStoreStack.openWithinDirectoryLease(
      model: model,
      url: generation.storeURL(in: directory),
      readOnly: true
    )
    defer { try? stack.close() }
    let context = stack.context
    return try context.performAndWait {
      let request = NSFetchRequest<NSDictionary>(entityName: "Item")
      request.resultType = .dictionaryResultType
      request.propertiesToFetch = ["id", "title"]
      request.sortDescriptors = [NSSortDescriptor(key: "id", ascending: true)]
      return try context.fetch(request).map {
        ($0["id"] as! UUID, $0["title"] as! String)
      }
    }
  }

  func forceManifestCommitFailure(
    sourceModel: NSManagedObjectModel,
    destinationModel: NSManagedObjectModel
  ) throws {
    #expect(throws: CoreDataGenerationMigrationError.manifestCommitFailed) {
      try CoreDataGenerationMigrator.migrate(
        directory: directory,
        from: sourceGeneration,
        to: destinationGeneration,
        sourceModel: sourceModel,
        destinationModel: destinationModel
      ) { _ in
        try FileManager.default.removeItem(at: manifestStore.url)
        try FileManager.default.createDirectory(
          at: manifestStore.url,
          withIntermediateDirectories: false
        )
      }
    }
  }

  func repairOriginalManifestFile() throws {
    try FileManager.default.removeItem(at: manifestStore.url)
    try manifestStore.save(initialManifest)
  }

  func replaceDestination(
    model: NSManagedObjectModel,
    rows: [(UUID, String)]
  ) throws {
    let destinationURL = destinationGeneration.storeURL(in: directory)
    _ = try CoreDataSQLiteStoreFamily.destroyOwned(at: destinationURL, model: model)
    let stack = try CoreDataStoreStack.openWithinDirectoryLease(
      model: model,
      url: destinationURL,
      readOnly: false
    )
    defer { try? stack.close() }
    let context = stack.context
    try context.performAndWait {
      for row in rows {
        let object = NSEntityDescription.insertNewObject(forEntityName: "Item", into: context)
        object.setValue(row.0, forKey: "id")
        object.setValue(row.1, forKey: "title")
      }
      try context.save()
    }
  }

  func remove() {
    try? FileManager.default.removeItem(at: directory)
  }
}

private enum ExpectedMigrationAuditStop: Error {
  case stop
}

private final class LockedURLBox: @unchecked Sendable {
  private let lock = NSLock()
  private var storedValue: URL?

  var value: URL? {
    get {
      lock.withLock { storedValue }
    }
    set {
      lock.withLock { storedValue = newValue }
    }
  }
}

private final class ValidatedDestinationSwap: @unchecked Sendable {
  private let lock = NSLock()
  private let destinationURL: URL
  private let replacementURL: URL
  private let displacedURL: URL
  private var hasRun = false
  private var storedFailureDescription: String?

  init(destinationURL: URL, replacementURL: URL, displacedURL: URL) {
    self.destinationURL = destinationURL
    self.replacementURL = replacementURL
    self.displacedURL = displacedURL
  }

  var didRun: Bool {
    lock.withLock { hasRun }
  }

  var failureDescription: String? {
    lock.withLock { storedFailureDescription }
  }

  func performOnce() -> Bool {
    lock.lock()
    guard !hasRun else {
      lock.unlock()
      return false
    }
    hasRun = true
    lock.unlock()

    do {
      try moveSQLiteFamily(from: destinationURL, to: displacedURL)
      try moveSQLiteFamily(from: replacementURL, to: destinationURL)
      return false
    } catch {
      lock.withLock {
        storedFailureDescription = String(describing: error)
      }
      return true
    }
  }
}

private typealias DirectoryIdentity = (device: UInt64, inode: UInt64)

private final class ValidatedDirectorySwap: @unchecked Sendable {
  private let lock = NSLock()
  private let destinationURL: URL
  private let replacementURL: URL
  private let displacedURL: URL
  private var hasRun = false
  private var storedFailureDescription: String?

  init(destinationURL: URL, replacementURL: URL, displacedURL: URL) {
    self.destinationURL = destinationURL
    self.replacementURL = replacementURL
    self.displacedURL = displacedURL
  }

  var didRun: Bool {
    lock.withLock { hasRun }
  }

  var failureDescription: String? {
    lock.withLock { storedFailureDescription }
  }

  func performOnce() -> Bool {
    lock.lock()
    guard !hasRun else {
      lock.unlock()
      return false
    }
    hasRun = true
    lock.unlock()

    do {
      try FileManager.default.moveItem(at: destinationURL, to: displacedURL)
      try FileManager.default.moveItem(at: replacementURL, to: destinationURL)
      return false
    } catch {
      lock.withLock {
        storedFailureDescription = String(describing: error)
      }
      return true
    }
  }
}

enum InvalidDestinationEntryKind: CaseIterable, Sendable {
  case symbolicLink
  case directory
  case fifo

  var expectedFileType: mode_t {
    switch self {
    case .symbolicLink:
      S_IFLNK
    case .directory:
      S_IFDIR
    case .fifo:
      S_IFIFO
    }
  }
}

enum QuarantineDirectorySyncFailure: CaseIterable, Sendable {
  case afterQuarantine
  case afterDeletion

  var callNumber: Int {
    switch self {
    case .afterQuarantine:
      1
    case .afterDeletion:
      2
    }
  }
}

private final class QuarantineSyncFailureInjector: @unchecked Sendable {
  private let lock = NSLock()
  private let failingCall: Int
  private var calls = 0

  init(failingCall: Int) {
    self.failingCall = failingCall
  }

  var callCount: Int {
    lock.withLock { calls }
  }

  var synchronizer: DurableControlFileSynchronizer {
    DurableControlFileSynchronizer(
      attemptFullSync: { [self] _ in
        lock.withLock {
          calls += 1
          guard calls == failingCall else { return 0 }
          errno = EIO
          return -1
        }
      },
      attemptFSync: { _ in 0 }
    )
  }
}

private final class QuarantineFileOperationRecorder: @unchecked Sendable {
  private let lock = NSLock()
  private var renames = 0
  private var unlinks = 0

  var renameCount: Int {
    lock.withLock { renames }
  }

  var unlinkCount: Int {
    lock.withLock { unlinks }
  }

  func recordRename() {
    lock.withLock { renames += 1 }
  }

  func recordUnlink() {
    lock.withLock { unlinks += 1 }
  }

  func nextUnlinkCall() -> Int {
    lock.withLock {
      unlinks += 1
      return unlinks
    }
  }
}

private final class PromotionRenameRecorder: @unchecked Sendable {
  private let lock = NSLock()
  private var calls = 0

  var count: Int {
    lock.withLock { calls }
  }

  func record() {
    lock.withLock { calls += 1 }
  }
}

private func moveSQLiteFamily(from sourceURL: URL, to destinationURL: URL) throws {
  for sourceMember in CoreDataSQLiteStoreFamily.members(at: sourceURL)
  where FileManager.default.fileExists(atPath: sourceMember.url.path) {
    let destinationMemberURL = URL(filePath: destinationURL.path + sourceMember.suffix)
    try FileManager.default.moveItem(at: sourceMember.url, to: destinationMemberURL)
  }
}

private func directoryIdentity(at url: URL) throws -> DirectoryIdentity {
  var status = stat()
  guard Darwin.lstat(url.path, &status) == 0, status.st_mode & S_IFMT == S_IFDIR else {
    throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
  }
  return (device: UInt64(status.st_dev), inode: UInt64(status.st_ino))
}

private func stagingStoreURL(
  for attempt: CoreDataMigrationAttempt,
  directory: URL
) -> URL {
  directory
    .appending(
      path: ".store-migration-\(attempt.attemptID.uuidString)",
      directoryHint: .isDirectory
    )
    .appending(path: "Store.sqlite")
}

private func makeItemModel(includesNormalizedTitle: Bool) -> NSManagedObjectModel {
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

  var properties: [NSPropertyDescription] = [id, title]
  if includesNormalizedTitle {
    let normalizedTitle = NSAttributeDescription()
    normalizedTitle.name = "normalizedTitle"
    normalizedTitle.attributeType = .stringAttributeType
    normalizedTitle.isOptional = true
    properties.append(normalizedTitle)
  }
  entity.properties = properties
  entity.uniquenessConstraints = [["id"]]

  let model = NSManagedObjectModel()
  model.entities = [entity]
  return model
}
