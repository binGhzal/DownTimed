import CoreData
import DownTimedApplication
import DownTimedDomain
import Foundation
import Testing

@testable import DownTimedCoreDataStore

@Test func checkedInTrackerModelBundleFreezesV1AndSelectsV2() throws {
  let bundleURL = try CoreDataTrackerModelAudit.checkedInModelURL()
  #expect(bundleURL.pathExtension == "momd")

  let v1URL = bundleURL.appending(path: "DownTimedTrackerV1.mom")
  let v2URL = bundleURL.appending(path: "DownTimedTrackerV2.mom")
  let v1 = try #require(NSManagedObjectModel(contentsOf: v1URL))
  let v2 = try #require(NSManagedObjectModel(contentsOf: v2URL))
  let current = try #require(NSManagedObjectModel(contentsOf: bundleURL))

  #expect(v1.versionIdentifiers == ["DownTimedTrackerV1"])
  #expect(v2.versionIdentifiers == ["DownTimedTrackerV2"])
  #expect(v1.entitiesByName["SessionLifecycleEvent"] == nil)
  #expect(v1.entitiesByName["LogEvent"]?.attributesByName["sourceRawValue"] == nil)

  #expect(v2.entitiesByName["SessionLifecycleEvent"] != nil)
  let source = try #require(
    v2.entitiesByName["LogEvent"]?.attributesByName["sourceRawValue"]
  )
  #expect(source.isOptional == false)
  #expect(source.defaultValue as? String == "app")

  #expect(current.entitiesByName["SessionLifecycleEvent"] != nil)
  #expect(
    current.entitiesByName["LogEvent"]?.attributesByName["sourceRawValue"]?
      .defaultValue as? String == "app"
  )
}

@Test func checkedInTrackerModelAuditAcceptsCurrentV2() throws {
  let current = try CoreDataTrackerModelAudit.loadCheckedInModel()

  #expect(current.versionIdentifiers == ["DownTimedTrackerV2"])
  #expect(current.entitiesByName["SessionLifecycleEvent"] != nil)
  #expect(
    current.entitiesByName["LogEvent"]?.attributesByName["sourceRawValue"]?
      .defaultValue as? String == "app"
  )
}

@Test func trackerModelAuditsAreBoundToTheirExactVersion() throws {
  let v1 = try CoreDataTrackerModelAudit.loadCheckedInModel(version: .v1)
  let v2 = try CoreDataTrackerModelAudit.loadCheckedInModel(version: .v2)

  #expect(v1.versionIdentifiers == ["DownTimedTrackerV1"])
  #expect(v2.versionIdentifiers == ["DownTimedTrackerV2"])
  try CoreDataTrackerModelAudit.audit(v1, version: .v1)
  try CoreDataTrackerModelAudit.audit(v2, version: .v2)

  #expect(throws: CoreDataTrackerModelAuditError.schemaMismatch) {
    try CoreDataTrackerModelAudit.audit(v1, version: .v2)
  }
  #expect(throws: CoreDataTrackerModelAuditError.schemaMismatch) {
    try CoreDataTrackerModelAudit.audit(v2, version: .v1)
  }
}

@Test func trackerV1ToV2PlanLocksExactCheckedInModelsMappingAndAuditVersion() throws {
  let plan = try CoreDataTrackerV1ToV2MigrationPlan.loadCheckedIn()

  #expect(
    CoreDataTrackerV1ToV2MigrationPlan.lineage
      == .unreleasedCoreDataCandidate
  )

  #expect(
    plan.identity.sourceSchema
      == CoreDataSchemaIdentity(
        modelName: "DownTimedTracker",
        versionIdentifier: "DownTimedTrackerV1",
        versionChecksum: "8XZKoIz2Ml9HUpIVY0rBXxwksll4LX/CxDiyTTCslWw="
      )
  )
  #expect(
    plan.identity.destinationSchema
      == CoreDataSchemaIdentity(
        modelName: "DownTimedTracker",
        versionIdentifier: "DownTimedTrackerV2",
        versionChecksum: "bOxHwwaWlkJyNn7isyZ5wJ9XuH7H24Mv9yjAU6J8u5U="
      )
  )
  #expect(plan.identity.auditVersion == "tracker-v1-to-v2-audit-v1")
  #expect(plan.identity.mappingResource.name == "DownTimedTrackerV1ToV2")
  #expect(plan.identity.mappingResource.fileExtension == "mapping.json")
  #expect(
    plan.identity.mappingResource.sha256
      == "24e80c1a928b1bb8b3b3d562551110726490fd9bd87673a6c3df2dba4ea05656"
  )
  #expect(plan.mappingModel.entityMappings.count == 5)
  #expect(
    Set(plan.mappingModel.entityMappings.compactMap(\.name))
      == [
        "AddSessionLifecycleEvent",
        "CopyLibraryItem",
        "CopyTrackerOperation",
        "CopyTrackingSession",
        "TransformLogEvent",
      ]
  )
}

@Test func validLegacyStartsBackfillOneExactDeterministicLifecycleEventEach() throws {
  let fixture = try TrackerModelVersioningFixture()
  defer { fixture.remove() }
  let v1 = try CoreDataTrackerModelAudit.loadCheckedInModel(version: .v1)
  let v2 = try CoreDataTrackerModelAudit.loadCheckedInModel(version: .v2)
  let firstCapture = CaptureItemCommand(
    id: CommandID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000E20")!
    ),
    title: "First Legacy Session",
    kind: .movie
  )
  let secondCapture = CaptureItemCommand(
    id: CommandID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000E21")!
    ),
    title: "Second Legacy Session",
    kind: .book
  )
  _ = try fixture.createV1Capture(
    model: v1,
    command: firstCapture,
    committedAt: Date(timeIntervalSince1970: 1_784_140_300)
  )
  _ = try fixture.createV1Capture(
    model: v1,
    command: secondCapture,
    committedAt: Date(timeIntervalSince1970: 1_784_140_310)
  )
  let firstStart = StartTrackingCommand(
    id: CommandID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000E22")!
    ),
    itemID: LibraryItemID(rawValue: firstCapture.id.rawValue),
    itemTrackingLifecycleBaseRevision: 0,
    effectiveAt: Date(timeIntervalSince1970: 1_784_140_320.125)
  )
  let secondStart = StartTrackingCommand(
    id: CommandID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000E23")!
    ),
    itemID: LibraryItemID(rawValue: secondCapture.id.rawValue),
    itemTrackingLifecycleBaseRevision: 0,
    effectiveAt: Date(timeIntervalSince1970: 1_784_140_330.875)
  )
  let firstCommittedAt = Date(timeIntervalSince1970: 1_784_140_340.25)
  let secondCommittedAt = Date(timeIntervalSince1970: 1_784_140_350.75)
  try fixture.appendV1SuccessfulStart(
    model: v1,
    command: firstStart,
    committedAt: firstCommittedAt
  )
  try fixture.appendV1SuccessfulStart(
    model: v1,
    command: secondStart,
    committedAt: secondCommittedAt
  )

  _ = try CoreDataTrackerV1ToV2MigrationPlan.migrate(
    directory: fixture.directory,
    from: fixture.v1Generation,
    to: fixture.v2Generation
  ) { context in
    guard try context.count(for: trackerModelVersioningFetchRequest("LibraryItem")) == 2,
      try context.count(for: trackerModelVersioningFetchRequest("TrackingSession")) == 2,
      try context.count(for: trackerModelVersioningFetchRequest("TrackerOperation")) == 4,
      try context.count(for: trackerModelVersioningFetchRequest("SessionLifecycleEvent")) == 2,
      try context.count(for: trackerModelVersioningFetchRequest("LogEvent")) == 0
    else {
      throw TrackerModelVersioningFixtureError.unexpectedRows
    }
  }

  let lifecycleEvents = try fixture.lifecycleSnapshots(
    model: v2,
    generation: fixture.v2Generation
  )
  #expect(Set(lifecycleEvents.map(\.kind)) == ["start"])
  #expect(
    lifecycleEvents == [
      TrackerModelVersioningLifecycleSnapshot(
        id: firstStart.id.rawValue,
        sessionID: firstStart.id.rawValue,
        itemID: firstStart.itemID.rawValue,
        kind: "start",
        fromState: nil,
        toState: TrackingSessionState.active.rawValue,
        baseLifecycleRevision: nil,
        resultingLifecycleRevision: 0,
        progressProjectionRevision: ProgressProjectionBasis.emptyV1.revision,
        progressProjectionDigest: ProgressProjectionBasis.emptyV1.digest.rawValue,
        occurredAt: firstStart.effectiveAt,
        recordedAt: firstCommittedAt,
        source: TrackerCommandSource.app.rawValue
      ),
      TrackerModelVersioningLifecycleSnapshot(
        id: secondStart.id.rawValue,
        sessionID: secondStart.id.rawValue,
        itemID: secondStart.itemID.rawValue,
        kind: "start",
        fromState: nil,
        toState: TrackingSessionState.active.rawValue,
        baseLifecycleRevision: nil,
        resultingLifecycleRevision: 0,
        progressProjectionRevision: ProgressProjectionBasis.emptyV1.revision,
        progressProjectionDigest: ProgressProjectionBasis.emptyV1.digest.rawValue,
        occurredAt: secondStart.effectiveAt,
        recordedAt: secondCommittedAt,
        source: TrackerCommandSource.app.rawValue
      ),
    ]
  )

  #expect(
    throws: CoreDataTrackerMigrationPlanError.migrationFailed(.bindingMismatch)
  ) {
    _ = try CoreDataTrackerV1ToV2MigrationPlan.migrate(
      directory: fixture.directory,
      from: fixture.v1Generation,
      to: fixture.v2Generation
    ) { _ in }
  }
  #expect(
    try fixture.lifecycleSnapshots(model: v2, generation: fixture.v2Generation).count == 2
  )
}

enum LegacyStartPairCorruption: CaseIterable, Sendable {
  case malformedOutcome
  case mismatchedOutcomeSession
}

@Test(arguments: LegacyStartPairCorruption.allCases)
func malformedOrMismatchedLegacyStartPairFailsBeforeAdoptionAndPreservesSource(
  corruption: LegacyStartPairCorruption
) throws {
  let fixture = try TrackerModelVersioningFixture()
  defer { fixture.remove() }
  let v1 = try CoreDataTrackerModelAudit.loadCheckedInModel(version: .v1)
  let capture = CaptureItemCommand(
    id: CommandID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000E30")!
    ),
    title: "Malformed Legacy Pair",
    kind: .game
  )
  _ = try fixture.createV1Capture(
    model: v1,
    command: capture,
    committedAt: Date(timeIntervalSince1970: 1_784_140_400)
  )
  let start = StartTrackingCommand(
    id: CommandID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000E31")!
    ),
    itemID: LibraryItemID(rawValue: capture.id.rawValue),
    itemTrackingLifecycleBaseRevision: 0,
    effectiveAt: Date(timeIntervalSince1970: 1_784_140_410)
  )
  try fixture.appendV1SuccessfulStart(
    model: v1,
    command: start,
    committedAt: Date(timeIntervalSince1970: 1_784_140_420),
    corruption: corruption
  )
  let sourceBefore = try fixture.legacyStartPairSnapshot(model: v1)

  #expect(
    throws: CoreDataTrackerMigrationPlanError.migrationFailed(
      .destinationPreparationRejected
    )
  ) {
    _ = try CoreDataTrackerV1ToV2MigrationPlan.migrate(
      directory: fixture.directory,
      from: fixture.v1Generation,
      to: fixture.v2Generation
    ) { _ in }
  }

  #expect(
    try fixture.manifestStore.load()
      == StoreBindingManifest(
        activeGeneration: fixture.v1Generation,
        recoveryGeneration: nil
      )
  )
  #expect(CoreDataSQLiteStoreFamily.isOccupied(at: fixture.v2StoreURL) == false)
  #expect(try fixture.legacyStartPairSnapshot(model: v1) == sourceBefore)
  #expect(throws: CoreDataMigrationAttemptStoreError.missing) {
    try CoreDataMigrationAttemptStore(directory: fixture.directory).load()
  }
}

@Test func mixedValidAndInvalidLegacyStartPairsFailAsOneAtomicPreparation() throws {
  let fixture = try TrackerModelVersioningFixture()
  defer { fixture.remove() }
  let v1 = try CoreDataTrackerModelAudit.loadCheckedInModel(version: .v1)
  let validCapture = CaptureItemCommand(
    id: CommandID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000E50")!
    ),
    title: "Valid Pair Must Not Leak",
    kind: .movie
  )
  let invalidCapture = CaptureItemCommand(
    id: CommandID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000E51")!
    ),
    title: "Invalid Pair Blocks The Batch",
    kind: .book
  )
  _ = try fixture.createV1Capture(
    model: v1,
    command: validCapture,
    committedAt: Date(timeIntervalSince1970: 1_784_140_600)
  )
  _ = try fixture.createV1Capture(
    model: v1,
    command: invalidCapture,
    committedAt: Date(timeIntervalSince1970: 1_784_140_610)
  )
  let validStart = StartTrackingCommand(
    id: CommandID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000E52")!
    ),
    itemID: LibraryItemID(rawValue: validCapture.id.rawValue),
    itemTrackingLifecycleBaseRevision: 0,
    effectiveAt: Date(timeIntervalSince1970: 1_784_140_620)
  )
  let invalidStart = StartTrackingCommand(
    id: CommandID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000E53")!
    ),
    itemID: LibraryItemID(rawValue: invalidCapture.id.rawValue),
    itemTrackingLifecycleBaseRevision: 0,
    effectiveAt: Date(timeIntervalSince1970: 1_784_140_630)
  )
  try fixture.appendV1SuccessfulStart(
    model: v1,
    command: validStart,
    committedAt: Date(timeIntervalSince1970: 1_784_140_640)
  )
  try fixture.appendV1SuccessfulStart(
    model: v1,
    command: invalidStart,
    committedAt: Date(timeIntervalSince1970: 1_784_140_650),
    corruption: .malformedOutcome
  )
  let sourceBefore = try fixture.legacyStartPairSnapshots(model: v1)

  #expect(
    throws: CoreDataTrackerMigrationPlanError.migrationFailed(
      .destinationPreparationRejected
    )
  ) {
    _ = try CoreDataTrackerV1ToV2MigrationPlan.migrate(
      directory: fixture.directory,
      from: fixture.v1Generation,
      to: fixture.v2Generation
    ) { _ in }
  }

  #expect(
    try fixture.manifestStore.load()
      == StoreBindingManifest(
        activeGeneration: fixture.v1Generation,
        recoveryGeneration: nil
      )
  )
  #expect(try fixture.legacyStartPairSnapshots(model: v1) == sourceBefore)
  #expect(CoreDataSQLiteStoreFamily.isOccupied(at: fixture.v2StoreURL) == false)
  #expect(throws: CoreDataMigrationAttemptStoreError.missing) {
    try CoreDataMigrationAttemptStore(directory: fixture.directory).load()
  }
  #expect(
    try FileManager.default.contentsOfDirectory(atPath: fixture.directory.path)
      .contains { $0.hasPrefix(".store-migration-") } == false
  )
}

@Test func verifiedRecoveryAdoptsTheAlreadyBackfilledStoreWithoutDuplicatingEvents() throws {
  let fixture = try TrackerModelVersioningFixture()
  defer { fixture.remove() }
  let v1 = try CoreDataTrackerModelAudit.loadCheckedInModel(version: .v1)
  let v2 = try CoreDataTrackerModelAudit.loadCheckedInModel(version: .v2)
  let capture = CaptureItemCommand(
    id: CommandID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000E40")!
    ),
    title: "Recovery Keeps One Start",
    kind: .television
  )
  _ = try fixture.createV1Capture(
    model: v1,
    command: capture,
    committedAt: Date(timeIntervalSince1970: 1_784_140_500)
  )
  let start = StartTrackingCommand(
    id: CommandID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000E41")!
    ),
    itemID: LibraryItemID(rawValue: capture.id.rawValue),
    itemTrackingLifecycleBaseRevision: 0,
    effectiveAt: Date(timeIntervalSince1970: 1_784_140_510)
  )
  try fixture.appendV1SuccessfulStart(
    model: v1,
    command: start,
    committedAt: Date(timeIntervalSince1970: 1_784_140_520)
  )
  let manifestURL = fixture.manifestStore.url

  #expect(
    throws: CoreDataTrackerMigrationPlanError.migrationFailed(.manifestCommitFailed)
  ) {
    _ = try CoreDataTrackerV1ToV2MigrationPlan.migrate(
      directory: fixture.directory,
      from: fixture.v1Generation,
      to: fixture.v2Generation
    ) { context in
      guard
        try context.count(for: trackerModelVersioningFetchRequest("SessionLifecycleEvent")) == 1
      else {
        throw TrackerModelVersioningFixtureError.unexpectedRows
      }
      try FileManager.default.removeItem(at: manifestURL)
      try FileManager.default.createDirectory(
        at: manifestURL,
        withIntermediateDirectories: false
      )
    }
  }

  try fixture.repairOriginalManifestFile()
  let attempt = try CoreDataMigrationAttemptStore(directory: fixture.directory).load()
  #expect(attempt.phase == .verified)

  _ = try CoreDataTrackerV1ToV2MigrationPlan.adoptVerified(
    directory: fixture.directory,
    expectedAttempt: attempt,
    sourceAudit: { context in
      guard try context.count(for: trackerModelVersioningFetchRequest("TrackingSession")) == 1
      else {
        throw TrackerModelVersioningFixtureError.unexpectedRows
      }
    },
    destinationAudit: { context in
      guard
        try context.count(for: trackerModelVersioningFetchRequest("SessionLifecycleEvent")) == 1
      else {
        throw TrackerModelVersioningFixtureError.unexpectedRows
      }
    }
  )

  #expect(
    try fixture.lifecycleSnapshots(model: v2, generation: fixture.v2Generation).count == 1
  )
  #expect(throws: CoreDataMigrationAttemptStoreError.missing) {
    try CoreDataMigrationAttemptStore(directory: fixture.directory).load()
  }
}

@Test func trackerV1ToV2PlanRejectsMutatedMappingBytes() throws {
  let checkedIn = try CoreDataTrackerV1ToV2MigrationPlan.checkedInResources()
  var mutatedMapping = checkedIn.mappingResourceData
  mutatedMapping.append(0x0A)

  #expect(throws: CoreDataTrackerMigrationPlanError.mappingResourceIdentityMismatch) {
    _ = try CoreDataTrackerV1ToV2MigrationPlan.validate(
      resources: CoreDataTrackerMigrationPlanResources(
        sourceModel: checkedIn.sourceModel,
        destinationModel: checkedIn.destinationModel,
        mappingResourceData: mutatedMapping
      )
    )
  }
}

@Test func trackerV1ToV2PlanRejectsTheWrongModelBeforeCreatingRecoveryState() throws {
  let fixture = try TrackerModelVersioningFixture()
  defer { fixture.remove() }
  let checkedIn = try CoreDataTrackerV1ToV2MigrationPlan.checkedInResources()
  let command = CaptureItemCommand(
    id: CommandID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000E10")!
    ),
    title: "No Premature Journal",
    kind: .book
  )
  _ = try fixture.createV1Capture(
    model: checkedIn.sourceModel,
    command: command,
    committedAt: Date(timeIntervalSince1970: 1_784_140_000)
  )

  #expect(throws: CoreDataTrackerMigrationPlanError.sourceModelIdentityMismatch) {
    _ = try CoreDataTrackerV1ToV2MigrationPlan.migrate(
      directory: fixture.directory,
      from: fixture.v1Generation,
      to: fixture.v2Generation,
      resources: CoreDataTrackerMigrationPlanResources(
        sourceModel: checkedIn.destinationModel,
        destinationModel: checkedIn.destinationModel,
        mappingResourceData: checkedIn.mappingResourceData
      )
    ) { _ in }
  }

  #expect(CoreDataSQLiteStoreFamily.isOccupied(at: fixture.v2StoreURL) == false)
  #expect(throws: CoreDataMigrationAttemptStoreError.missing) {
    try CoreDataMigrationAttemptStore(directory: fixture.directory).load()
  }
  #expect(
    try FileManager.default.contentsOfDirectory(atPath: fixture.directory.path)
      .contains { $0.hasPrefix(".store-migration-") } == false
  )
}

@Test func trackerV1ToV2PlanRejectsTheWrongDestinationBeforeCreatingRecoveryState() throws {
  let fixture = try TrackerModelVersioningFixture()
  defer { fixture.remove() }
  let checkedIn = try CoreDataTrackerV1ToV2MigrationPlan.checkedInResources()
  let command = CaptureItemCommand(
    id: CommandID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000E14")!
    ),
    title: "No Destination Before Validation",
    kind: .television
  )
  _ = try fixture.createV1Capture(
    model: checkedIn.sourceModel,
    command: command,
    committedAt: Date(timeIntervalSince1970: 1_784_140_050)
  )

  #expect(throws: CoreDataTrackerMigrationPlanError.destinationModelIdentityMismatch) {
    _ = try CoreDataTrackerV1ToV2MigrationPlan.migrate(
      directory: fixture.directory,
      from: fixture.v1Generation,
      to: fixture.v2Generation,
      resources: CoreDataTrackerMigrationPlanResources(
        sourceModel: checkedIn.sourceModel,
        destinationModel: checkedIn.sourceModel,
        mappingResourceData: checkedIn.mappingResourceData
      )
    ) { _ in }
  }

  #expect(CoreDataSQLiteStoreFamily.isOccupied(at: fixture.v2StoreURL) == false)
  #expect(throws: CoreDataMigrationAttemptStoreError.missing) {
    try CoreDataMigrationAttemptStore(directory: fixture.directory).load()
  }
  #expect(
    try FileManager.default.contentsOfDirectory(atPath: fixture.directory.path)
      .contains { $0.hasPrefix(".store-migration-") } == false
  )
}

@Test func trackerV1ToV2AttemptPersistsExactPlanIdentityForRecovery() throws {
  let fixture = try TrackerModelVersioningFixture()
  defer { fixture.remove() }
  let v1 = try CoreDataTrackerModelAudit.loadCheckedInModel(version: .v1)
  let command = CaptureItemCommand(
    id: CommandID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000E11")!
    ),
    title: "Recovery Knows Its Schema",
    kind: .movie
  )
  _ = try fixture.createV1Capture(
    model: v1,
    command: command,
    committedAt: Date(timeIntervalSince1970: 1_784_140_100)
  )
  let directory = fixture.directory

  #expect(
    throws: CoreDataTrackerMigrationPlanError.migrationFailed(.auditRejected)
  ) {
    _ = try CoreDataTrackerV1ToV2MigrationPlan.migrate(
      directory: directory,
      from: fixture.v1Generation,
      to: fixture.v2Generation
    ) { _ in
      let attempt = try CoreDataMigrationAttemptStore(directory: directory).load()
      #expect(attempt.phase == .preparing)
      #expect(attempt.planIdentity == CoreDataTrackerV1ToV2MigrationPlan.identity)
      throw TrackerModelVersioningFixtureError.forcedRejection
    }
  }
}

@Test func trackerV1ToV2RecoveryRejectsAnAttemptFromAnotherPlanWithoutMutation() throws {
  let fixture = try TrackerModelVersioningFixture()
  defer { fixture.remove() }
  let v1 = try CoreDataTrackerModelAudit.loadCheckedInModel(version: .v1)
  let command = CaptureItemCommand(
    id: CommandID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000E12")!
    ),
    title: "Keep The Bound Source",
    kind: .game
  )
  let seeded = try fixture.createV1Capture(
    model: v1,
    command: command,
    committedAt: Date(timeIntervalSince1970: 1_784_140_200)
  )
  let foreignAttempt = try #require(
    CoreDataMigrationAttempt(
      attemptID: UUID(uuidString: "00000000-0000-0000-0000-000000000E13")!,
      sourceGeneration: fixture.v1Generation,
      destinationGeneration: fixture.v2Generation,
      phase: .preparing
    )
  )
  let attemptStore = CoreDataMigrationAttemptStore(directory: fixture.directory)
  try attemptStore.save(foreignAttempt)

  #expect(throws: CoreDataTrackerMigrationPlanError.attemptIdentityMismatch) {
    try CoreDataTrackerV1ToV2MigrationPlan.discardUnbound(
      directory: fixture.directory,
      expectedAttempt: foreignAttempt
    ) { _ in }
  }

  #expect(try attemptStore.load() == foreignAttempt)
  #expect(CoreDataSQLiteStoreFamily.isOccupied(at: fixture.v2StoreURL) == false)
  #expect(try fixture.captureSnapshotWithinPendingAttempt(model: v1) == seeded)
}

@Test func v1CaptureMigratesToV2WithoutChangingSourceIdentityOrReplay() async throws {
  let fixture = try TrackerModelVersioningFixture()
  defer { fixture.remove() }
  let v1 = try CoreDataTrackerModelAudit.loadCheckedInModel(version: .v1)
  let v2 = try CoreDataTrackerModelAudit.loadCheckedInModel(version: .v2)
  let committedAt = Date(timeIntervalSince1970: 1_784_139_600.125)
  let command = CaptureItemCommand(
    id: CommandID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000E01")!
    ),
    title: "Preserved Between Generations",
    kind: .book
  )
  let seeded = try fixture.createV1Capture(
    model: v1,
    command: command,
    committedAt: committedAt
  )

  let receipt = try CoreDataTrackerV1ToV2MigrationPlan.migrate(
    directory: fixture.directory,
    from: fixture.v1Generation,
    to: fixture.v2Generation
  ) { context in
    guard try context.count(for: trackerModelVersioningFetchRequest("LibraryItem")) == 1,
      try context.count(for: trackerModelVersioningFetchRequest("TrackerOperation")) == 1,
      try context.count(for: trackerModelVersioningFetchRequest("SessionLifecycleEvent")) == 0
    else {
      throw TrackerModelVersioningFixtureError.unexpectedRows
    }
  }

  #expect(receipt.previousGeneration == fixture.v1Generation)
  #expect(receipt.activeGeneration == fixture.v2Generation)
  #expect(receipt.planIdentity == CoreDataTrackerV1ToV2MigrationPlan.identity)
  #expect(
    try fixture.manifestStore.load()
      == StoreBindingManifest(
        activeGeneration: fixture.v2Generation,
        recoveryGeneration: fixture.v1Generation
      )
  )
  #expect(try fixture.captureSnapshot(model: v1, generation: fixture.v1Generation) == seeded)

  let migrated = try fixture.captureSnapshot(model: v2, generation: fixture.v2Generation)
  #expect(migrated == seeded)
  #expect(
    try fixture.rowCount(
      entityName: "SessionLifecycleEvent",
      model: v2,
      generation: fixture.v2Generation
    ) == 0
  )

  let reopened = try CoreDataTrackerStore.open(
    storeURL: fixture.v2Generation.storeURL(in: fixture.directory),
    now: { Date(timeIntervalSinceReferenceDate: .nan) }
  )
  let replayed = try await reopened.capture(command)
  try await reopened.close()

  #expect(replayed.commandID == command.id)
  #expect(replayed.itemID.rawValue == command.id.rawValue)
  #expect(replayed.committedAt == committedAt)
}

@Test func v1LogEventMigratesWithRequiredAppSource() throws {
  let fixture = try TrackerModelVersioningFixture()
  defer { fixture.remove() }
  let v1 = try CoreDataTrackerModelAudit.loadCheckedInModel(version: .v1)
  let v2 = try CoreDataTrackerModelAudit.loadCheckedInModel(version: .v2)
  let committedAt = Date(timeIntervalSince1970: 1_784_139_700)
  let command = CaptureItemCommand(
    id: CommandID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000E02")!
    ),
    title: "Source Provenance",
    kind: .movie
  )
  _ = try fixture.createV1Capture(
    model: v1,
    command: command,
    committedAt: committedAt
  )
  let logID = UUID(uuidString: "00000000-0000-0000-0000-000000000E03")!
  try fixture.appendV1InstantLog(
    model: v1,
    id: logID,
    itemID: command.id.rawValue,
    title: command.title,
    kind: command.kind,
    occurredAt: committedAt.addingTimeInterval(120),
    recordedAt: committedAt.addingTimeInterval(180)
  )

  _ = try CoreDataTrackerV1ToV2MigrationPlan.migrate(
    directory: fixture.directory,
    from: fixture.v1Generation,
    to: fixture.v2Generation
  ) { context in
    let request = NSFetchRequest<NSDictionary>(entityName: "LogEvent")
    request.resultType = .dictionaryResultType
    request.propertiesToFetch = ["id", "sourceRawValue"]
    let row = try #require(context.fetch(request).only)
    guard row["id"] as? UUID == logID,
      row["sourceRawValue"] as? String == TrackerCommandSource.app.rawValue
    else {
      throw TrackerModelVersioningFixtureError.unexpectedRows
    }
  }

  #expect(
    try fixture.logSource(
      id: logID,
      model: v2,
      generation: fixture.v2Generation
    ) == TrackerCommandSource.app.rawValue
  )
}

@Test func rejectedV1ToV2MigrationKeepsTheBoundSourceAndCreatesNoReplacement() throws {
  let fixture = try TrackerModelVersioningFixture()
  defer { fixture.remove() }
  let v1 = try CoreDataTrackerModelAudit.loadCheckedInModel(version: .v1)
  let command = CaptureItemCommand(
    id: CommandID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000E04")!
    ),
    title: "Source Must Remain",
    kind: .game
  )
  let seeded = try fixture.createV1Capture(
    model: v1,
    command: command,
    committedAt: Date(timeIntervalSince1970: 1_784_139_800)
  )

  #expect(throws: CoreDataTrackerMigrationPlanError.migrationFailed(.auditRejected)) {
    try CoreDataTrackerV1ToV2MigrationPlan.migrate(
      directory: fixture.directory,
      from: fixture.v1Generation,
      to: fixture.v2Generation
    ) { _ in
      throw TrackerModelVersioningFixtureError.forcedRejection
    }
  }

  #expect(
    try fixture.manifestStore.load()
      == StoreBindingManifest(
        activeGeneration: fixture.v1Generation,
        recoveryGeneration: nil
      )
  )
  #expect(CoreDataSQLiteStoreFamily.isOccupied(at: fixture.v2StoreURL) == false)
  #expect(try fixture.captureSnapshot(model: v1, generation: fixture.v1Generation) == seeded)

  let active = try CoreDataGenerationResolver.openActive(
    directory: fixture.directory,
    activeModel: v1,
    readOnly: true
  ) { context in
    guard try context.count(for: trackerModelVersioningFetchRequest("LibraryItem")) == 1,
      try context.count(for: trackerModelVersioningFetchRequest("TrackerOperation")) == 1
    else {
      throw TrackerModelVersioningFixtureError.unexpectedRows
    }
  }
  #expect(active.generation == fixture.v1Generation)
  try active.stack.close()
}

@Test func interruptedV1ToV2MigrationBlocksEveryOpenUntilVerifiedRecovery() throws {
  let fixture = try TrackerModelVersioningFixture()
  defer { fixture.remove() }
  let v1 = try CoreDataTrackerModelAudit.loadCheckedInModel(version: .v1)
  let v2 = try CoreDataTrackerModelAudit.loadCheckedInModel(version: .v2)
  let command = CaptureItemCommand(
    id: CommandID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000E05")!
    ),
    title: "Recover, Never Replace",
    kind: .television
  )
  let seeded = try fixture.createV1Capture(
    model: v1,
    command: command,
    committedAt: Date(timeIntervalSince1970: 1_784_139_900)
  )
  let attempt = try #require(
    CoreDataMigrationAttempt(
      attemptID: UUID(uuidString: "00000000-0000-0000-0000-000000000E06")!,
      sourceGeneration: fixture.v1Generation,
      destinationGeneration: fixture.v2Generation,
      phase: .preparing,
      planIdentity: CoreDataTrackerV1ToV2MigrationPlan.identity
    )
  )
  try CoreDataMigrationAttemptStore(directory: fixture.directory).save(attempt)

  #expect(throws: CoreDataActiveStoreOpenError.migrationRecoveryRequired) {
    try CoreDataGenerationResolver.openActive(
      directory: fixture.directory,
      activeModel: v1,
      readOnly: true
    ) { _ in }
  }
  #expect(throws: CoreDataStoreStackError.unableToOpen) {
    try CoreDataStoreStack.open(
      model: v2,
      url: fixture.v2StoreURL,
      readOnly: false
    )
  }
  #expect(CoreDataSQLiteStoreFamily.isOccupied(at: fixture.v2StoreURL) == false)
  #expect(try fixture.captureSnapshotWithinPendingAttempt(model: v1) == seeded)

  let resolution = try CoreDataGenerationResolver.resolve(
    directory: fixture.directory,
    activeModel: v1,
    recoveryModel: v1,
    activeAudit: { _ in },
    recoveryAudit: { _ in }
  )
  #expect(resolution == .migrationRecoveryRequired(attempt))

  try CoreDataTrackerV1ToV2MigrationPlan.discardUnbound(
    directory: fixture.directory,
    expectedAttempt: attempt
  ) { context in
    guard try context.count(for: trackerModelVersioningFetchRequest("LibraryItem")) == 1,
      try context.count(for: trackerModelVersioningFetchRequest("TrackerOperation")) == 1
    else {
      throw TrackerModelVersioningFixtureError.unexpectedRows
    }
  }

  #expect(CoreDataSQLiteStoreFamily.isOccupied(at: fixture.v2StoreURL) == false)
  #expect(try fixture.captureSnapshot(model: v1, generation: fixture.v1Generation) == seeded)
}

private enum TrackerModelVersioningFixtureError: Error {
  case forcedRejection
  case unexpectedRows
}

private struct TrackerModelVersioningCaptureSnapshot: Equatable {
  let itemID: UUID
  let itemTitle: String
  let itemKind: String
  let commandID: UUID
  let commandPayload: Data
  let outcomePayload: Data
  let committedAt: Date
}

private struct TrackerModelVersioningLifecycleSnapshot: Equatable {
  let id: UUID
  let sessionID: UUID
  let itemID: UUID
  let kind: String
  let fromState: String?
  let toState: String
  let baseLifecycleRevision: Int?
  let resultingLifecycleRevision: Int
  let progressProjectionRevision: Int
  let progressProjectionDigest: Data
  let occurredAt: Date
  let recordedAt: Date
  let source: String
}

private struct TrackerModelVersioningLegacyStartPairSnapshot: Equatable {
  let operationID: UUID
  let commandPayload: Data
  let outcomePayload: Data
  let operationRecordedAt: Date
  let sessionID: UUID
  let itemID: UUID
  let mode: String
  let state: String
  let startDate: Date
  let lifecycleRevision: Int
  let progressProjectionRevision: Int
  let progressProjectionDigest: Data
  let createdAt: Date
  let updatedAt: Date
}

private struct TrackerModelVersioningCaptureCommandPayload: Codable {
  let title: String
  let kind: ContentKind
}

private struct TrackerModelVersioningCaptureOutcomePayload: Codable {
  let commandID: UUID
  let itemID: UUID
  let committedAt: Date
}

private final class TrackerModelVersioningFixture {
  let directory: URL
  let v1Generation = StoreGeneration(1)
  let v2Generation = StoreGeneration(2)
  let manifestStore: StoreBindingManifestStore

  var v2StoreURL: URL { v2Generation.storeURL(in: directory) }

  init() throws {
    directory = URL(filePath: "/private/tmp", directoryHint: .isDirectory)
      .appending(
        path: "DownTimedTrackerModelVersioningTests-\(UUID().uuidString)",
        directoryHint: .isDirectory
      )
    try FileManager.default.createDirectory(
      at: directory,
      withIntermediateDirectories: true
    )
    manifestStore = StoreBindingManifestStore(directory: directory)
    try manifestStore.save(
      StoreBindingManifest(activeGeneration: v1Generation, recoveryGeneration: nil)
    )
  }

  func createV1Capture(
    model: NSManagedObjectModel,
    command: CaptureItemCommand,
    committedAt: Date
  ) throws -> TrackerModelVersioningCaptureSnapshot {
    let commandPayload = try JSONEncoder().encode(
      TrackerModelVersioningCaptureCommandPayload(
        title: command.title,
        kind: command.kind
      )
    )
    let outcomePayload = try JSONEncoder().encode(
      TrackerModelVersioningCaptureOutcomePayload(
        commandID: command.id.rawValue,
        itemID: command.id.rawValue,
        committedAt: committedAt
      )
    )
    let stack = try CoreDataStoreStack.open(
      model: model,
      url: v1Generation.storeURL(in: directory),
      readOnly: false
    )
    do {
      try stack.context.performAndWait {
        let item = NSEntityDescription.insertNewObject(
          forEntityName: "LibraryItem",
          into: stack.context
        )
        item.setValue(command.id.rawValue, forKey: "id")
        item.setValue(command.title, forKey: "title")
        item.setValue("Added locally", forKey: "subtitle")
        item.setValue("Not started", forKey: "detail")
        item.setValue(command.kind.rawValue, forKey: "kindRawValue")
        item.setValue(nil, forKey: "progressFraction")
        item.setValue("captured-\(command.kind.rawValue)", forKey: "assetName")
        item.setValue(Int64(0), forKey: "trackingLifecycleRevision")
        item.setValue(LibraryVisibility.active.rawValue, forKey: "libraryVisibilityRawValue")
        item.setValue(committedAt, forKey: "createdAt")
        item.setValue(committedAt, forKey: "updatedAt")

        let operation = NSEntityDescription.insertNewObject(
          forEntityName: "TrackerOperation",
          into: stack.context
        )
        operation.setValue(command.id.rawValue, forKey: "id")
        operation.setValue("captureItem", forKey: "kind")
        operation.setValue(Int64(1), forKey: "commandPayloadVersion")
        operation.setValue(commandPayload, forKey: "commandPayload")
        operation.setValue(Int64(1), forKey: "outcomePayloadVersion")
        operation.setValue(outcomePayload, forKey: "outcomePayload")
        operation.setValue(committedAt, forKey: "recordedAt")
        try stack.context.save()
      }
      try stack.close()
    } catch {
      try? stack.close()
      throw error
    }
    return TrackerModelVersioningCaptureSnapshot(
      itemID: command.id.rawValue,
      itemTitle: command.title,
      itemKind: command.kind.rawValue,
      commandID: command.id.rawValue,
      commandPayload: commandPayload,
      outcomePayload: outcomePayload,
      committedAt: committedAt
    )
  }

  func appendV1SuccessfulStart(
    model: NSManagedObjectModel,
    command: StartTrackingCommand,
    committedAt: Date,
    corruption: LegacyStartPairCorruption? = nil
  ) throws {
    let (resultingRevision, overflow) =
      command.itemTrackingLifecycleBaseRevision.addingReportingOverflow(1)
    guard !overflow, resultingRevision >= 0 else {
      throw TrackerModelVersioningFixtureError.unexpectedRows
    }
    let stack = try CoreDataStoreStack.open(
      model: model,
      url: v1Generation.storeURL(in: directory),
      readOnly: false
    )
    do {
      try stack.context.performAndWait {
        let itemRequest = NSFetchRequest<NSManagedObject>(entityName: "LibraryItem")
        itemRequest.predicate = NSPredicate(
          format: "id == %@",
          command.itemID.rawValue as NSUUID
        )
        itemRequest.fetchLimit = 2
        let item = try #require(stack.context.fetch(itemRequest).only)
        let title = try #require(item.value(forKey: "title") as? String)
        let subtitle = try #require(item.value(forKey: "subtitle") as? String)
        let detail = try #require(item.value(forKey: "detail") as? String)
        let kindRawValue = try #require(item.value(forKey: "kindRawValue") as? String)
        let kind = try #require(ContentKind(rawValue: kindRawValue))
        let progressFraction = item.value(forKey: "progressFraction") as? Double
        let assetName = try #require(item.value(forKey: "assetName") as? String)
        item.setValue(Int64(resultingRevision), forKey: "trackingLifecycleRevision")
        item.setValue(committedAt, forKey: "updatedAt")

        let session = NSEntityDescription.insertNewObject(
          forEntityName: "TrackingSession",
          into: stack.context
        )
        session.setValue(command.id.rawValue, forKey: "id")
        session.setValue(command.itemID.rawValue, forKey: "itemID")
        session.setValue(command.mode.rawValue, forKey: "modeRawValue")
        session.setValue(TrackingSessionState.active.rawValue, forKey: "stateRawValue")
        session.setValue(command.effectiveAt, forKey: "startDate")
        session.setValue(Int64(0), forKey: "lifecycleRevision")
        session.setValue(
          Int64(ProgressProjectionBasis.emptyV1.revision),
          forKey: "progressProjectionRevision"
        )
        session.setValue(
          ProgressProjectionBasis.emptyV1.digest.rawValue,
          forKey: "progressProjectionDigest"
        )
        session.setValue(committedAt, forKey: "createdAt")
        session.setValue(committedAt, forKey: "updatedAt")

        let itemSummary = MediaSummary(
          id: command.itemID,
          title: title,
          subtitle: subtitle,
          detail: detail,
          kind: kind,
          progressFraction: progressFraction,
          assetName: assetName,
          trackingLifecycleRevision: resultingRevision
        )
        let outcomeSessionID =
          corruption == .mismatchedOutcomeSession
          ? TrackingSessionID(
            rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000E32")!
          )
          : TrackingSessionID(rawValue: command.id.rawValue)
        let success = CoreDataStartSuccessPayload(
          item: CoreDataMediaSummaryPayload(itemSummary),
          sessionID: outcomeSessionID,
          committedAt: committedAt,
          itemTrackingLifecycleRevision: resultingRevision
        )
        let commandPayload = try JSONEncoder().encode(CoreDataStartCommandPayload(command))
        let outcomePayload =
          if corruption == .malformedOutcome {
            Data(#"{"malformed":true}"#.utf8)
          } else {
            try JSONEncoder().encode(
              CoreDataStoredOutcome<CoreDataStartSuccessPayload>.success(success)
            )
          }
        let operation = NSEntityDescription.insertNewObject(
          forEntityName: "TrackerOperation",
          into: stack.context
        )
        operation.setValue(command.id.rawValue, forKey: "id")
        operation.setValue(CoreDataTrackerOperationKind.startTracking.rawValue, forKey: "kind")
        operation.setValue(Int64(1), forKey: "commandPayloadVersion")
        operation.setValue(commandPayload, forKey: "commandPayload")
        operation.setValue(Int64(1), forKey: "outcomePayloadVersion")
        operation.setValue(outcomePayload, forKey: "outcomePayload")
        operation.setValue(committedAt, forKey: "recordedAt")
        try stack.context.save()
      }
      try stack.close()
    } catch {
      try? stack.close()
      throw error
    }
  }

  func lifecycleSnapshots(
    model: NSManagedObjectModel,
    generation: StoreGeneration
  ) throws -> [TrackerModelVersioningLifecycleSnapshot] {
    let stack = try CoreDataStoreStack.open(
      model: model,
      url: generation.storeURL(in: directory),
      readOnly: true
    )
    defer { try? stack.close() }
    return try stack.context.performAndWait {
      let request = NSFetchRequest<NSDictionary>(entityName: "SessionLifecycleEvent")
      request.resultType = .dictionaryResultType
      request.propertiesToFetch = [
        "id", "sessionID", "itemID", "kindRawValue", "fromStateRawValue",
        "toStateRawValue", "baseLifecycleRevision", "resultingLifecycleRevision",
        "progressProjectionRevision", "progressProjectionDigest", "occurredAt", "recordedAt",
        "sourceRawValue",
      ]
      return try stack.context.fetch(request).map { row in
        TrackerModelVersioningLifecycleSnapshot(
          id: try #require(row["id"] as? UUID),
          sessionID: try #require(row["sessionID"] as? UUID),
          itemID: try #require(row["itemID"] as? UUID),
          kind: try #require(row["kindRawValue"] as? String),
          fromState: row["fromStateRawValue"] as? String,
          toState: try #require(row["toStateRawValue"] as? String),
          baseLifecycleRevision: trackerModelVersioningInteger(
            row["baseLifecycleRevision"]
          ),
          resultingLifecycleRevision: try #require(
            trackerModelVersioningInteger(row["resultingLifecycleRevision"])
          ),
          progressProjectionRevision: try #require(
            trackerModelVersioningInteger(row["progressProjectionRevision"])
          ),
          progressProjectionDigest: try #require(
            row["progressProjectionDigest"] as? Data
          ),
          occurredAt: try #require(row["occurredAt"] as? Date),
          recordedAt: try #require(row["recordedAt"] as? Date),
          source: try #require(row["sourceRawValue"] as? String)
        )
      }.sorted { $0.id.uuidString < $1.id.uuidString }
    }
  }

  func legacyStartPairSnapshot(
    model: NSManagedObjectModel
  ) throws -> TrackerModelVersioningLegacyStartPairSnapshot {
    try #require(legacyStartPairSnapshots(model: model).only)
  }

  func legacyStartPairSnapshots(
    model: NSManagedObjectModel
  ) throws -> [TrackerModelVersioningLegacyStartPairSnapshot] {
    let stack = try CoreDataStoreStack.open(
      model: model,
      url: v1Generation.storeURL(in: directory),
      readOnly: true
    )
    defer { try? stack.close() }
    return try stack.context.performAndWait {
      let operationRequest = NSFetchRequest<NSDictionary>(entityName: "TrackerOperation")
      operationRequest.resultType = .dictionaryResultType
      operationRequest.predicate = NSPredicate(
        format: "kind == %@",
        CoreDataTrackerOperationKind.startTracking.rawValue
      )
      operationRequest.propertiesToFetch = [
        "id", "commandPayload", "outcomePayload", "recordedAt",
      ]
      let operations = try stack.context.fetch(operationRequest)
      let sessionRequest = NSFetchRequest<NSDictionary>(entityName: "TrackingSession")
      sessionRequest.resultType = .dictionaryResultType
      sessionRequest.propertiesToFetch = [
        "id", "itemID", "modeRawValue", "stateRawValue", "startDate", "lifecycleRevision",
        "progressProjectionRevision", "progressProjectionDigest", "createdAt", "updatedAt",
      ]
      let sessions = try Dictionary(
        uniqueKeysWithValues: stack.context.fetch(sessionRequest).map { session in
          (try #require(session["id"] as? UUID), session)
        }
      )
      return try operations.map { operation in
        let operationID = try #require(operation["id"] as? UUID)
        let session = try #require(sessions[operationID])
        return TrackerModelVersioningLegacyStartPairSnapshot(
          operationID: operationID,
          commandPayload: try #require(operation["commandPayload"] as? Data),
          outcomePayload: try #require(operation["outcomePayload"] as? Data),
          operationRecordedAt: try #require(operation["recordedAt"] as? Date),
          sessionID: try #require(session["id"] as? UUID),
          itemID: try #require(session["itemID"] as? UUID),
          mode: try #require(session["modeRawValue"] as? String),
          state: try #require(session["stateRawValue"] as? String),
          startDate: try #require(session["startDate"] as? Date),
          lifecycleRevision: try #require(
            trackerModelVersioningInteger(session["lifecycleRevision"])
          ),
          progressProjectionRevision: try #require(
            trackerModelVersioningInteger(session["progressProjectionRevision"])
          ),
          progressProjectionDigest: try #require(
            session["progressProjectionDigest"] as? Data
          ),
          createdAt: try #require(session["createdAt"] as? Date),
          updatedAt: try #require(session["updatedAt"] as? Date)
        )
      }.sorted { $0.operationID.uuidString < $1.operationID.uuidString }
    }
  }

  func repairOriginalManifestFile() throws {
    if FileManager.default.fileExists(atPath: manifestStore.url.path) {
      try FileManager.default.removeItem(at: manifestStore.url)
    }
    try manifestStore.save(
      StoreBindingManifest(activeGeneration: v1Generation, recoveryGeneration: nil)
    )
  }

  func captureSnapshot(
    model: NSManagedObjectModel,
    generation: StoreGeneration
  ) throws -> TrackerModelVersioningCaptureSnapshot {
    let stack = try CoreDataStoreStack.open(
      model: model,
      url: generation.storeURL(in: directory),
      readOnly: true
    )
    defer { try? stack.close() }
    return try snapshot(from: stack.context)
  }

  func captureSnapshotWithinPendingAttempt(
    model: NSManagedObjectModel
  ) throws -> TrackerModelVersioningCaptureSnapshot {
    let stack = try CoreDataStoreStack.openWithinDirectoryLease(
      model: model,
      url: v1Generation.storeURL(in: directory),
      readOnly: true
    )
    defer { try? stack.close() }
    return try snapshot(from: stack.context)
  }

  func appendV1InstantLog(
    model: NSManagedObjectModel,
    id: UUID,
    itemID: UUID,
    title: String,
    kind: ContentKind,
    occurredAt: Date,
    recordedAt: Date
  ) throws {
    let stack = try CoreDataStoreStack.open(
      model: model,
      url: v1Generation.storeURL(in: directory),
      readOnly: false
    )
    do {
      try stack.context.performAndWait {
        let event = NSEntityDescription.insertNewObject(
          forEntityName: "LogEvent",
          into: stack.context
        )
        event.setValue(id, forKey: "id")
        event.setValue(itemID, forKey: "itemID")
        event.setValue(title, forKey: "title")
        event.setValue(kind.rawValue, forKey: "kindRawValue")
        event.setValue("Quick Log", forKey: "eventDescription")
        event.setValue("captured-\(kind.rawValue)", forKey: "assetName")
        event.setValue("instant", forKey: "occurrenceKindRawValue")
        event.setValue(occurredAt, forKey: "occurredAt")
        event.setValue(nil, forKey: "localDateYear")
        event.setValue(nil, forKey: "localDateMonth")
        event.setValue(nil, forKey: "localDateDay")
        event.setValue(nil, forKey: "selectedTimeZoneID")
        event.setValue(recordedAt, forKey: "recordedAt")
        try stack.context.save()
      }
      try stack.close()
    } catch {
      try? stack.close()
      throw error
    }
  }

  func logSource(
    id: UUID,
    model: NSManagedObjectModel,
    generation: StoreGeneration
  ) throws -> String? {
    let stack = try CoreDataStoreStack.open(
      model: model,
      url: generation.storeURL(in: directory),
      readOnly: true
    )
    defer { try? stack.close() }
    return try stack.context.performAndWait {
      let request = NSFetchRequest<NSDictionary>(entityName: "LogEvent")
      request.resultType = .dictionaryResultType
      request.predicate = NSPredicate(format: "id == %@", id as NSUUID)
      request.propertiesToFetch = ["sourceRawValue"]
      request.fetchLimit = 2
      return try #require(stack.context.fetch(request).only)["sourceRawValue"] as? String
    }
  }

  func rowCount(
    entityName: String,
    model: NSManagedObjectModel,
    generation: StoreGeneration
  ) throws -> Int {
    let stack = try CoreDataStoreStack.open(
      model: model,
      url: generation.storeURL(in: directory),
      readOnly: true
    )
    defer { try? stack.close() }
    return try stack.context.performAndWait {
      try stack.context.count(for: trackerModelVersioningFetchRequest(entityName))
    }
  }

  func remove() {
    try? FileManager.default.removeItem(at: directory)
  }
  private func snapshot(
    from context: NSManagedObjectContext
  ) throws -> TrackerModelVersioningCaptureSnapshot {
    try context.performAndWait {
      let itemRequest = NSFetchRequest<NSDictionary>(entityName: "LibraryItem")
      itemRequest.resultType = .dictionaryResultType
      itemRequest.propertiesToFetch = ["id", "title", "kindRawValue"]
      let item = try #require(context.fetch(itemRequest).only)

      let operationRequest = NSFetchRequest<NSDictionary>(entityName: "TrackerOperation")
      operationRequest.resultType = .dictionaryResultType
      operationRequest.propertiesToFetch = [
        "id", "commandPayload", "outcomePayload", "recordedAt",
      ]
      let operation = try #require(context.fetch(operationRequest).only)

      return TrackerModelVersioningCaptureSnapshot(
        itemID: try #require(item["id"] as? UUID),
        itemTitle: try #require(item["title"] as? String),
        itemKind: try #require(item["kindRawValue"] as? String),
        commandID: try #require(operation["id"] as? UUID),
        commandPayload: try #require(operation["commandPayload"] as? Data),
        outcomePayload: try #require(operation["outcomePayload"] as? Data),
        committedAt: try #require(operation["recordedAt"] as? Date)
      )
    }
  }

}

private func trackerModelVersioningFetchRequest(
  _ entityName: String
) -> NSFetchRequest<NSFetchRequestResult> {
  NSFetchRequest<NSFetchRequestResult>(entityName: entityName)
}

private func trackerModelVersioningInteger(_ value: Any?) -> Int? {
  guard let number = value as? NSNumber else { return nil }
  let integer = number.int64Value
  guard number.decimalValue == Decimal(integer) else { return nil }
  return Int(exactly: integer)
}

extension Collection {
  fileprivate var only: Element? {
    count == 1 ? first : nil
  }
}
