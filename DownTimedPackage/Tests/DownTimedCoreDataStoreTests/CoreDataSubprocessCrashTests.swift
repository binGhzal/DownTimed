#if os(macOS)
  import CoreData
  import Darwin
  import Foundation
  import Testing

  @testable import DownTimedCoreDataStore

  @Test(arguments: CoreDataGenerationMigrationBoundary.allCases)
  func fullMigrationProcessExitNeverPublishesAnEmptyOrUnboundStore(
    crashBoundary: CoreDataGenerationMigrationBoundary
  ) async throws {
    let fixture = try FullMigrationProcessExitFixture()
    defer { fixture.remove() }
    try fixture.createSource()

    await #expect(processExitsWith: .exitCode(95)) {
      [
        crashBoundary,
        directory = fixture.directory as URL,
        itemID = fixture.itemID as UUID,
      ] in
      let sourceModel = makeProcessExitItemModel(includesNormalizedTitle: false)
      let destinationModel = makeProcessExitItemModel(includesNormalizedTitle: true)
      _ = try CoreDataGenerationMigrator.migrate(
        directory: directory,
        from: StoreGeneration(1),
        to: StoreGeneration(2),
        sourceModel: sourceModel,
        destinationModel: destinationModel,
        boundaryObserver: CoreDataGenerationMigrationObserver { observedBoundary in
          if observedBoundary == crashBoundary {
            Darwin._exit(95)
          }
        }
      ) { context in
        try requireProcessExitItem(in: context, expectedID: itemID)
      }
      Darwin._exit(96)
    }

    let sourceModel = makeProcessExitItemModel(includesNormalizedTitle: false)
    let destinationModel = makeProcessExitItemModel(includesNormalizedTitle: true)
    let observedManifest = try StoreBindingManifestStore(directory: fixture.directory).load()
    #expect(observedManifest == fixture.expectedManifest(after: crashBoundary))
    #expect(
      try fixture.itemIDs(
        model: sourceModel,
        storeURL: fixture.sourceGeneration.storeURL(in: fixture.directory)
      ) == [fixture.itemID]
    )

    let resolution = try CoreDataGenerationResolver.resolve(
      directory: fixture.directory,
      activeModel: destinationModel,
      recoveryModel: sourceModel,
      activeAudit: { context in
        try requireProcessExitItem(in: context, expectedID: fixture.itemID)
      },
      recoveryAudit: { context in
        try requireProcessExitItem(in: context, expectedID: fixture.itemID)
      }
    )
    let attemptStore = CoreDataMigrationAttemptStore(directory: fixture.directory)

    if crashBoundary == .attemptJournalRemoved {
      #expect(resolution == .active(fixture.destinationGeneration))
      #expect(throws: CoreDataMigrationAttemptStoreError.missing) {
        try attemptStore.load()
      }
      #expect(
        try fixture.itemIDs(
          model: destinationModel,
          storeURL: fixture.destinationGeneration.storeURL(in: fixture.directory)
        ) == [fixture.itemID]
      )
      return
    }

    let attempt = try attemptStore.load()
    #expect(resolution == .migrationRecoveryRequired(attempt))
    #expect(attempt.sourceGeneration == fixture.sourceGeneration)
    #expect(attempt.destinationGeneration == fixture.destinationGeneration)
    #expect(attempt.phase == (crashBoundary.hasVerifiedAttempt ? .verified : .preparing))

    if crashBoundary.hasPromotedDestination {
      #expect(
        try fixture.itemIDs(
          model: destinationModel,
          storeURL: fixture.destinationGeneration.storeURL(in: fixture.directory)
        ) == [fixture.itemID]
      )
    } else if crashBoundary.hasMigratedStagingStore {
      #expect(
        try fixture.itemIDs(
          model: destinationModel,
          storeURL: CoreDataMigrationOwnedDestination.stagingStoreURL(
            for: attempt,
            directory: fixture.directory
          )
        ) == [fixture.itemID]
      )
    }
  }

  @Test(arguments: ControlFileCrashSite.allCases)
  func abruptProcessExitPublishesOnlyACompleteManifest(
    crashSite: ControlFileCrashSite
  ) async throws {
    let directory = FileManager.default.temporaryDirectory.appending(
      path: "DownTimedManifestExitTests-\(UUID().uuidString)",
      directoryHint: .isDirectory
    )
    try FileManager.default.createDirectory(
      at: directory,
      withIntermediateDirectories: false
    )
    defer { try? FileManager.default.removeItem(at: directory) }
    let previous = StoreBindingManifest(
      activeGeneration: StoreGeneration(1),
      recoveryGeneration: nil
    )
    let replacement = StoreBindingManifest(
      activeGeneration: StoreGeneration(2),
      recoveryGeneration: StoreGeneration(1)
    )
    try StoreBindingManifestStore(directory: directory).save(previous)

    await #expect(processExitsWith: .exitCode(91)) {
      [
        crashSite,
        directory = directory as URL,
        replacement = replacement as StoreBindingManifest,
      ] in
      let durability = DurableControlFileDurability(
        maximumWriteChunkSize: 1,
        synchronizer: .live,
        crashInjector: { boundary in
          if crashSite.matches(boundary) {
            Darwin._exit(91)
          }
        }
      )
      try StoreBindingManifestStore(
        directory: directory,
        durability: durability
      ).save(replacement)
      Darwin._exit(92)
    }

    let observed = try StoreBindingManifestStore(directory: directory).load()
    #expect(observed == (crashSite.publishesTarget ? replacement : previous))
  }

  @Test(arguments: ControlFileRemoveCrashSite.allCases)
  func abruptProcessExitLeavesACompleteAttemptRemovalState(
    crashSite: ControlFileRemoveCrashSite
  ) async throws {
    let directory = FileManager.default.temporaryDirectory.appending(
      path: "DownTimedAttemptRemovalExitTests-\(UUID().uuidString)",
      directoryHint: .isDirectory
    )
    try FileManager.default.createDirectory(
      at: directory,
      withIntermediateDirectories: false
    )
    defer { try? FileManager.default.removeItem(at: directory) }
    let attempt = try #require(
      CoreDataMigrationAttempt(
        attemptID: UUID(uuidString: "00000000-0000-0000-0000-000000000D44")!,
        sourceGeneration: StoreGeneration(1),
        destinationGeneration: StoreGeneration(2),
        phase: .preparing
      )
    )
    try CoreDataMigrationAttemptStore(directory: directory).save(attempt)

    await #expect(processExitsWith: .exitCode(93)) {
      [crashSite, directory = directory as URL] in
      let durability = DurableControlFileDurability(
        maximumWriteChunkSize: .max,
        synchronizer: .live,
        crashInjector: { boundary in
          if crashSite.matches(boundary) {
            Darwin._exit(93)
          }
        }
      )
      try CoreDataMigrationAttemptStore(
        directory: directory,
        durability: durability
      ).remove()
      Darwin._exit(94)
    }

    let store = CoreDataMigrationAttemptStore(directory: directory)
    if crashSite.removesTarget {
      #expect(throws: CoreDataMigrationAttemptStoreError.missing) {
        try store.load()
      }
    } else {
      #expect(try store.load() == attempt)
    }
  }

  @Test(arguments: ControlFileCrashSite.allCases)
  func abruptProcessExitPublishesOnlyMissingOrCompleteOnboardingReceipt(
    crashSite: ControlFileCrashSite
  ) async throws {
    let parent = FileManager.default.temporaryDirectory.appending(
      path: "DownTimedOnboardingReceiptExitTests-\(UUID().uuidString)",
      directoryHint: .isDirectory
    )
    let directory = parent.appending(
      path: "DownTimedBootstrap",
      directoryHint: .isDirectory
    )
    defer { try? FileManager.default.removeItem(at: parent) }
    let receipt = OnboardingCompletionReceipt(
      privateCloudChoice: .keepEnabled
    )

    await #expect(processExitsWith: .exitCode(97)) {
      [
        crashSite,
        directory = directory as URL,
      ] in
      let childReceipt = OnboardingCompletionReceipt(
        privateCloudChoice: .keepEnabled
      )
      let durability = DurableControlFileDurability(
        maximumWriteChunkSize: 1,
        synchronizer: .live,
        crashInjector: { boundary in
          if crashSite.matches(boundary) {
            Darwin._exit(97)
          }
        }
      )
      try OnboardingReceiptFileStore(
        directory: directory,
        durability: durability
      ).save(childReceipt)
      Darwin._exit(98)
    }

    let observed = try OnboardingReceiptFileStore(
      directory: directory
    ).load()
    #expect(
      observed == (crashSite.publishesTarget ? .completed(receipt) : .missing)
    )
    if crashSite.publishesTarget {
      let receiptURL = directory.appending(
        path: OnboardingReceiptFileStore.fileName
      )
      try CoreDataFileProtection.verify(receiptURL)
      #expect(
        try receiptURL.resourceValues(
          forKeys: [.isExcludedFromBackupKey]
        ).isExcludedFromBackup == true
      )
    }
  }

  private enum FullMigrationProcessExitFixtureError: Error {
    case unexpectedRows
  }

  private struct FullMigrationProcessExitFixture {
    let directory: URL
    let sourceGeneration = StoreGeneration(1)
    let destinationGeneration = StoreGeneration(2)
    let itemID = UUID(uuidString: "00000000-0000-0000-0000-000000000E01")!

    init() throws {
      directory = FileManager.default.temporaryDirectory.appending(
        path: "DownTimedFullMigrationExitTests-\(UUID().uuidString)",
        directoryHint: .isDirectory
      )
      try FileManager.default.createDirectory(
        at: directory,
        withIntermediateDirectories: false
      )
      try StoreBindingManifestStore(directory: directory).save(
        StoreBindingManifest(
          activeGeneration: sourceGeneration,
          recoveryGeneration: nil
        )
      )
    }

    func createSource() throws {
      let model = makeProcessExitItemModel(includesNormalizedTitle: false)
      let stack = try CoreDataStoreStack.openWithinDirectoryLease(
        model: model,
        url: sourceGeneration.storeURL(in: directory),
        readOnly: false
      )
      defer { try? stack.close() }
      let context = stack.context
      try context.performAndWait {
        let item = NSEntityDescription.insertNewObject(forEntityName: "Item", into: context)
        item.setValue(itemID, forKey: "id")
        item.setValue("Crash-safe migration", forKey: "title")
        try context.save()
      }
    }

    func expectedManifest(
      after boundary: CoreDataGenerationMigrationBoundary
    ) -> StoreBindingManifest {
      if boundary.publishesDestinationManifest {
        return StoreBindingManifest(
          activeGeneration: destinationGeneration,
          recoveryGeneration: sourceGeneration
        )
      }
      return StoreBindingManifest(
        activeGeneration: sourceGeneration,
        recoveryGeneration: nil
      )
    }

    func itemIDs(model: NSManagedObjectModel, storeURL: URL) throws -> [UUID] {
      let lease = try CoreDataDirectoryLease.acquire(directory: directory, mode: .shared)
      defer { lease.release() }
      let stack = try CoreDataStoreStack.openWithinDirectoryLease(
        model: model,
        url: storeURL,
        readOnly: true
      )
      defer { try? stack.close() }
      let context = stack.context
      return try context.performAndWait {
        let request = NSFetchRequest<NSDictionary>(entityName: "Item")
        request.resultType = .dictionaryResultType
        request.propertiesToFetch = ["id"]
        request.sortDescriptors = [NSSortDescriptor(key: "id", ascending: true)]
        return try context.fetch(request).compactMap { $0["id"] as? UUID }
      }
    }

    func remove() {
      try? FileManager.default.removeItem(at: directory)
    }
  }

  extension CoreDataGenerationMigrationBoundary {
    fileprivate var publishesDestinationManifest: Bool {
      switch self {
      case .manifestCommitted, .attemptJournalRemoved:
        true
      case .attemptSaved, .stagingCreated, .storeMigrated, .destinationAudited,
        .attemptVerified, .destinationPromoted:
        false
      }
    }

    fileprivate var hasVerifiedAttempt: Bool {
      switch self {
      case .attemptVerified, .destinationPromoted, .manifestCommitted, .attemptJournalRemoved:
        true
      case .attemptSaved, .stagingCreated, .storeMigrated, .destinationAudited:
        false
      }
    }

    fileprivate var hasMigratedStagingStore: Bool {
      switch self {
      case .storeMigrated, .destinationAudited, .attemptVerified:
        true
      case .attemptSaved, .stagingCreated, .destinationPromoted, .manifestCommitted,
        .attemptJournalRemoved:
        false
      }
    }

    fileprivate var hasPromotedDestination: Bool {
      switch self {
      case .destinationPromoted, .manifestCommitted, .attemptJournalRemoved:
        true
      case .attemptSaved, .stagingCreated, .storeMigrated, .destinationAudited,
        .attemptVerified:
        false
      }
    }
  }

  private func makeProcessExitItemModel(
    includesNormalizedTitle: Bool
  ) -> NSManagedObjectModel {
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

  private func requireProcessExitItem(
    in context: NSManagedObjectContext,
    expectedID: UUID
  ) throws {
    let request = NSFetchRequest<NSDictionary>(entityName: "Item")
    request.resultType = .dictionaryResultType
    request.propertiesToFetch = ["id"]
    let rows = try context.fetch(request)
    guard rows.count == 1, rows.first?["id"] as? UUID == expectedID else {
      throw FullMigrationProcessExitFixtureError.unexpectedRows
    }
  }
#endif
