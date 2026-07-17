#if os(macOS)
  import CoreData
  import CryptoKit
  import Darwin
  import Foundation
  import Testing

  @testable import DownTimedCoreDataStore

  private let verifiedAdoptProcessExitBoundaries: [CoreDataGenerationAdoptBoundary] = [
    .destinationMemberValidated(suffix: ""),
    .destinationMemberPromoted(suffix: ""),
    .stagingDirectoryValidated,
    .stagingDirectoryQuarantined,
    .destinationPromoted,
    .adoptingStatePersisted,
    .sourceAudited,
    .destinationAuditCompleted,
    .destinationAudited,
    .manifestCommitted,
    .attemptJournalRemoved,
  ]

  @Test(arguments: verifiedAdoptProcessExitBoundaries)
  func verifiedAdoptionProcessExitReopensWithExactBoundState(
    boundary: CoreDataGenerationAdoptBoundary
  ) async throws {
    let fixture = try GenerationRecoveryProcessExitFixture()
    defer { fixture.remove() }
    let sourceModel = makeRecoveryProcessExitModel(includesNormalizedTitle: false)
    let destinationModel = makeRecoveryProcessExitModel(includesNormalizedTitle: true)
    let attempt = try fixture.createVerifiedStaged(
      sourceModel: sourceModel,
      destinationModel: destinationModel
    )
    let fingerprint = try #require(attempt.destinationFingerprint)

    await #expect(processExitsWith: .exitCode(111)) {
      [
        boundary,
        directory = fixture.directory as URL,
        attempt = attempt as CoreDataMigrationAttempt,
        sourceID = fixture.sourceID as UUID,
        destinationID = fixture.destinationID as UUID,
      ] in
      let childSourceModel = makeRecoveryProcessExitModel(includesNormalizedTitle: false)
      let childDestinationModel = makeRecoveryProcessExitModel(includesNormalizedTitle: true)
      do {
        _ = try CoreDataGenerationRecovery.adoptVerified(
          directory: directory,
          expectedAttempt: attempt,
          sourceModel: childSourceModel,
          destinationModel: childDestinationModel,
          onBoundary: { observed in
            if observed == boundary {
              Darwin._exit(111)
            }
          },
          sourceAudit: { context in
            try requireRecoveryProcessExitItem(context: context, expectedID: sourceID)
          },
          destinationAudit: { context in
            try requireRecoveryProcessExitItem(context: context, expectedID: destinationID)
          }
        )
      } catch let error as CoreDataGenerationRecoveryError {
        Darwin._exit(recoveryProcessExitCode(for: error))
      } catch {
        Darwin._exit(139)
      }
      Darwin._exit(112)
    }

    #expect(
      try fixture.itemIDs(model: sourceModel, storeURL: fixture.sourceURL)
        == [fixture.sourceID]
    )
    #expect(try fixture.manifestStore.load() == boundary.expectedAdoptManifest(in: fixture))

    let attemptStore = CoreDataMigrationAttemptStore(directory: fixture.directory)
    if boundary.removesAttemptJournal {
      #expect(throws: CoreDataMigrationAttemptStoreError.missing) {
        try attemptStore.load()
      }
      #expect(
        try fixture.itemIDs(model: destinationModel, storeURL: fixture.destinationURL)
          == [fixture.destinationID]
      )
      #expect(
        try adoptionResolution(
          fixture: fixture,
          sourceModel: sourceModel,
          destinationModel: destinationModel
        ) == .active(fixture.destinationGeneration)
      )
      return
    }

    let observedAttempt = try attemptStore.load()
    #expect(observedAttempt.attemptID == attempt.attemptID)
    #expect(observedAttempt.sourceGeneration == attempt.sourceGeneration)
    #expect(observedAttempt.destinationGeneration == attempt.destinationGeneration)
    #expect(observedAttempt.phase == boundary.expectedAdoptAttemptPhase)
    #expect(observedAttempt.planIdentity == attempt.planIdentity)
    let observedFingerprint = try #require(observedAttempt.destinationFingerprint)
    #expect(observedFingerprint.storeUUID == fingerprint.storeUUID)
    if boundary.allowsAuditedDestinationMutationBeforeJournalRefresh {
      #expect(
        try CoreDataSQLiteStoreFingerprint.capture(at: fixture.destinationURL).storeUUID
          == observedFingerprint.storeUUID
      )
      #expect(
        try fixture.itemIDs(model: destinationModel, storeURL: fixture.destinationURL)
          == [fixture.destinationID]
      )
    } else {
      #expect(
        try fixture.membersMatch(
          observedFingerprint,
          at: [fixture.stagingURL(for: observedAttempt), fixture.destinationURL]
        )
      )
    }
    #expect(
      try adoptionResolution(
        fixture: fixture,
        sourceModel: sourceModel,
        destinationModel: destinationModel
      ) == .migrationRecoveryRequired(observedAttempt)
    )

    _ = try CoreDataGenerationRecovery.adoptVerified(
      directory: fixture.directory,
      expectedAttempt: observedAttempt,
      sourceModel: sourceModel,
      destinationModel: destinationModel,
      sourceAudit: { context in
        try requireRecoveryProcessExitItem(context: context, expectedID: fixture.sourceID)
      },
      destinationAudit: { context in
        try requireRecoveryProcessExitItem(context: context, expectedID: fixture.destinationID)
      }
    )
    #expect(
      try adoptionResolution(
        fixture: fixture,
        sourceModel: sourceModel,
        destinationModel: destinationModel
      ) == .active(fixture.destinationGeneration)
    )
  }

  @Test
  func preparingAdoptionProcessExitAfterStagingCleanupRetainsBothGenerations() async throws {
    let fixture = try GenerationRecoveryProcessExitFixture()
    defer { fixture.remove() }
    let sourceModel = makeRecoveryProcessExitModel(includesNormalizedTitle: false)
    let destinationModel = makeRecoveryProcessExitModel(includesNormalizedTitle: true)
    let attempt = try fixture.createPreparingAlreadyBound(
      sourceModel: sourceModel,
      destinationModel: destinationModel
    )

    await #expect(processExitsWith: .exitCode(113)) {
      [
        directory = fixture.directory as URL,
        attempt = attempt as CoreDataMigrationAttempt,
        sourceID = fixture.sourceID as UUID,
        destinationID = fixture.destinationID as UUID,
      ] in
      let childSourceModel = makeRecoveryProcessExitModel(includesNormalizedTitle: false)
      let childDestinationModel = makeRecoveryProcessExitModel(includesNormalizedTitle: true)
      _ = try CoreDataGenerationRecovery.adoptVerified(
        directory: directory,
        expectedAttempt: attempt,
        sourceModel: childSourceModel,
        destinationModel: childDestinationModel,
        onBoundary: { boundary in
          if boundary == .stagingRemoved {
            Darwin._exit(113)
          }
        },
        sourceAudit: { context in
          try requireRecoveryProcessExitItem(context: context, expectedID: sourceID)
        },
        destinationAudit: { context in
          try requireRecoveryProcessExitItem(context: context, expectedID: destinationID)
        }
      )
      Darwin._exit(114)
    }

    #expect(
      try fixture.itemIDs(model: sourceModel, storeURL: fixture.sourceURL)
        == [fixture.sourceID]
    )
    #expect(
      try fixture.itemIDs(model: destinationModel, storeURL: fixture.destinationURL)
        == [fixture.destinationID]
    )
    #expect(try CoreDataMigrationAttemptStore(directory: fixture.directory).load() == attempt)
    #expect(
      try adoptionResolution(
        fixture: fixture,
        sourceModel: sourceModel,
        destinationModel: destinationModel
      ) == .migrationRecoveryRequired(attempt)
    )

    _ = try CoreDataGenerationRecovery.adoptVerified(
      directory: fixture.directory,
      expectedAttempt: attempt,
      sourceModel: sourceModel,
      destinationModel: destinationModel,
      sourceAudit: { _ in },
      destinationAudit: { _ in }
    )
    #expect(
      try adoptionResolution(
        fixture: fixture,
        sourceModel: sourceModel,
        destinationModel: destinationModel
      ) == .active(fixture.destinationGeneration)
    )
  }

  @Test
  func adoptionProcessExitInsideDestinationAuditReopensAsAdoptingRecovery() async throws {
    let fixture = try GenerationRecoveryProcessExitFixture()
    defer { fixture.remove() }
    let sourceModel = makeRecoveryProcessExitModel(includesNormalizedTitle: false)
    let destinationModel = makeRecoveryProcessExitModel(includesNormalizedTitle: true)
    let verifiedAttempt = try fixture.createVerifiedStaged(
      sourceModel: sourceModel,
      destinationModel: destinationModel
    )
    let verifiedFingerprint = try #require(verifiedAttempt.destinationFingerprint)

    await #expect(processExitsWith: .exitCode(130)) {
      [
        directory = fixture.directory as URL,
        attempt = verifiedAttempt as CoreDataMigrationAttempt,
        sourceID = fixture.sourceID as UUID,
        destinationID = fixture.destinationID as UUID,
      ] in
      _ = try CoreDataGenerationRecovery.adoptVerified(
        directory: directory,
        expectedAttempt: attempt,
        sourceModel: makeRecoveryProcessExitModel(includesNormalizedTitle: false),
        destinationModel: makeRecoveryProcessExitModel(includesNormalizedTitle: true),
        sourceAudit: { context in
          try requireRecoveryProcessExitItem(context: context, expectedID: sourceID)
        },
        destinationAudit: { context in
          try requireRecoveryProcessExitItem(context: context, expectedID: destinationID)
          Darwin._exit(130)
        }
      )
      Darwin._exit(131)
    }

    let adoptingAttempt = try CoreDataMigrationAttemptStore(
      directory: fixture.directory
    ).load()
    #expect(adoptingAttempt.phase == .adopting)
    #expect(
      adoptingAttempt.destinationFingerprint?.storeUUID == verifiedFingerprint.storeUUID
    )
    #expect(try fixture.manifestStore.load() == fixture.initialManifest)
    #expect(
      try fixture.itemIDs(model: sourceModel, storeURL: fixture.sourceURL)
        == [fixture.sourceID]
    )
    #expect(
      try fixture.itemIDs(model: destinationModel, storeURL: fixture.destinationURL)
        == [fixture.destinationID]
    )
    #expect(
      try adoptionResolution(
        fixture: fixture,
        sourceModel: sourceModel,
        destinationModel: destinationModel
      ) == .migrationRecoveryRequired(adoptingAttempt)
    )

    _ = try CoreDataGenerationRecovery.adoptVerified(
      directory: fixture.directory,
      expectedAttempt: adoptingAttempt,
      sourceModel: sourceModel,
      destinationModel: destinationModel,
      sourceAudit: { context in
        try requireRecoveryProcessExitItem(context: context, expectedID: fixture.sourceID)
      },
      destinationAudit: { context in
        try requireRecoveryProcessExitItem(context: context, expectedID: fixture.destinationID)
      }
    )
    #expect(
      try adoptionResolution(
        fixture: fixture,
        sourceModel: sourceModel,
        destinationModel: destinationModel
      ) == .active(fixture.destinationGeneration)
    )
  }

  @Test
  func discardAfterProcessExitInsideDestinationAuditRemovesOnlyAdoptingDestination()
    async throws
  {
    let fixture = try GenerationRecoveryProcessExitFixture()
    defer { fixture.remove() }
    let sourceModel = makeRecoveryProcessExitModel(includesNormalizedTitle: false)
    let destinationModel = makeRecoveryProcessExitModel(includesNormalizedTitle: true)
    let verifiedAttempt = try fixture.createVerifiedStaged(
      sourceModel: sourceModel,
      destinationModel: destinationModel
    )

    await #expect(processExitsWith: .exitCode(132)) {
      [
        directory = fixture.directory as URL,
        attempt = verifiedAttempt as CoreDataMigrationAttempt,
        sourceID = fixture.sourceID as UUID,
      ] in
      _ = try CoreDataGenerationRecovery.adoptVerified(
        directory: directory,
        expectedAttempt: attempt,
        sourceModel: makeRecoveryProcessExitModel(includesNormalizedTitle: false),
        destinationModel: makeRecoveryProcessExitModel(includesNormalizedTitle: true),
        sourceAudit: { context in
          try requireRecoveryProcessExitItem(context: context, expectedID: sourceID)
        },
        destinationAudit: { _ in
          Darwin._exit(132)
        }
      )
      Darwin._exit(133)
    }

    let adoptingAttempt = try CoreDataMigrationAttemptStore(
      directory: fixture.directory
    ).load()
    #expect(adoptingAttempt.phase == .adopting)
    try CoreDataGenerationRecovery.discardUnbound(
      directory: fixture.directory,
      expectedAttempt: adoptingAttempt,
      sourceModel: sourceModel,
      destinationModel: destinationModel,
      sourceAudit: { context in
        try requireRecoveryProcessExitItem(context: context, expectedID: fixture.sourceID)
      }
    )

    #expect(
      try discardResolution(fixture: fixture, sourceModel: sourceModel)
        == .active(fixture.sourceGeneration)
    )
    #expect(try fixture.familyIsAbsent(at: fixture.destinationURL))
    #expect(throws: CoreDataMigrationAttemptStoreError.missing) {
      try CoreDataMigrationAttemptStore(directory: fixture.directory).load()
    }
  }

  private let discardProcessExitBoundaries: [CoreDataGenerationDiscardBoundary] = [
    .discardingStatePersisted,
    .destinationMemberValidated(suffix: ""),
    .destinationMemberQuarantined(suffix: ""),
    .destinationQuarantined,
    .destinationRemoved,
    .stagingRemoved,
    .attemptJournalRemoved,
  ]

  @Test(arguments: discardProcessExitBoundaries)
  func verifiedDiscardProcessExitReopensWithExactRecoveryOrActiveState(
    boundary: CoreDataGenerationDiscardBoundary
  ) async throws {
    let fixture = try GenerationRecoveryProcessExitFixture()
    defer { fixture.remove() }
    let sourceModel = makeRecoveryProcessExitModel(includesNormalizedTitle: false)
    let destinationModel = makeRecoveryProcessExitModel(includesNormalizedTitle: true)
    let verifiedAttempt = try fixture.createVerifiedFinal(
      sourceModel: sourceModel,
      destinationModel: destinationModel
    )
    let fingerprint = try #require(verifiedAttempt.destinationFingerprint)

    await #expect(processExitsWith: .exitCode(115)) {
      [
        boundary,
        directory = fixture.directory as URL,
        attempt = verifiedAttempt as CoreDataMigrationAttempt,
        sourceID = fixture.sourceID as UUID,
      ] in
      let childSourceModel = makeRecoveryProcessExitModel(includesNormalizedTitle: false)
      let childDestinationModel = makeRecoveryProcessExitModel(includesNormalizedTitle: true)
      try CoreDataGenerationRecovery.discardUnbound(
        directory: directory,
        expectedAttempt: attempt,
        sourceModel: childSourceModel,
        destinationModel: childDestinationModel,
        sourceAudit: { context in
          try requireRecoveryProcessExitItem(context: context, expectedID: sourceID)
        },
        interruptAfter: { observed in
          if observed == boundary {
            Darwin._exit(115)
          }
          return false
        }
      )
      Darwin._exit(116)
    }

    #expect(
      try fixture.itemIDs(model: sourceModel, storeURL: fixture.sourceURL)
        == [fixture.sourceID]
    )
    #expect(try fixture.manifestStore.load() == fixture.initialManifest)
    let attemptStore = CoreDataMigrationAttemptStore(directory: fixture.directory)

    if boundary.removesAttemptJournal {
      #expect(throws: CoreDataMigrationAttemptStoreError.missing) {
        try attemptStore.load()
      }
      #expect(try fixture.familyIsAbsent(at: fixture.destinationURL))
      #expect(
        try discardResolution(fixture: fixture, sourceModel: sourceModel)
          == .active(fixture.sourceGeneration)
      )
      return
    }

    let discardingAttempt = try attemptStore.load()
    #expect(discardingAttempt.phase == .discarding)
    #expect(discardingAttempt.destinationFingerprint == fingerprint)
    #expect(
      try discardResolution(fixture: fixture, sourceModel: sourceModel)
        == .migrationRecoveryRequired(discardingAttempt)
    )
    let quarantineURL = CoreDataSQLiteStoreQuarantine.storeURL(
      for: discardingAttempt,
      directory: fixture.directory
    )
    if boundary.retainsAuthenticatedDestination {
      #expect(try fixture.membersMatch(fingerprint, at: [fixture.destinationURL, quarantineURL]))
    } else {
      #expect(try fixture.familyIsAbsent(at: fixture.destinationURL))
      #expect(try fixture.familyIsAbsent(at: quarantineURL))
    }

    try CoreDataGenerationRecovery.discardUnbound(
      directory: fixture.directory,
      expectedAttempt: discardingAttempt,
      sourceModel: sourceModel,
      destinationModel: destinationModel,
      sourceAudit: { context in
        try requireRecoveryProcessExitItem(context: context, expectedID: fixture.sourceID)
      }
    )
    #expect(
      try discardResolution(fixture: fixture, sourceModel: sourceModel)
        == .active(fixture.sourceGeneration)
    )
    #expect(try fixture.familyIsAbsent(at: fixture.destinationURL))
  }

  @Test
  func discardProcessExitAfterValidationNeverDeletesAReplacement() async throws {
    let fixture = try GenerationRecoveryProcessExitFixture()
    defer { fixture.remove() }
    let sourceModel = makeRecoveryProcessExitModel(includesNormalizedTitle: false)
    let destinationModel = makeRecoveryProcessExitModel(includesNormalizedTitle: true)
    let replacement = try fixture.createReplacement(model: destinationModel)
    let verifiedAttempt = try fixture.createVerifiedFinal(
      sourceModel: sourceModel,
      destinationModel: destinationModel
    )
    let verifiedFingerprint = try #require(verifiedAttempt.destinationFingerprint)
    let displacedURL = fixture.directory.appending(path: "Displaced.sqlite")

    await #expect(processExitsWith: .exitCode(117)) {
      [
        directory = fixture.directory as URL,
        destinationURL = fixture.destinationURL as URL,
        replacementURL = replacement.url as URL,
        displacedURL = displacedURL as URL,
        attempt = verifiedAttempt as CoreDataMigrationAttempt,
        sourceID = fixture.sourceID as UUID,
      ] in
      let childSourceModel = makeRecoveryProcessExitModel(includesNormalizedTitle: false)
      let childDestinationModel = makeRecoveryProcessExitModel(includesNormalizedTitle: true)
      try CoreDataGenerationRecovery.discardUnbound(
        directory: directory,
        expectedAttempt: attempt,
        sourceModel: childSourceModel,
        destinationModel: childDestinationModel,
        sourceAudit: { context in
          try requireRecoveryProcessExitItem(context: context, expectedID: sourceID)
        },
        interruptAfter: { boundary in
          guard boundary == .destinationMemberValidated(suffix: "") else {
            return false
          }
          do {
            try moveRecoveryProcessExitStoreFamily(
              from: destinationURL,
              to: displacedURL
            )
            try moveRecoveryProcessExitStoreFamily(
              from: replacementURL,
              to: destinationURL
            )
          } catch {
            Darwin._exit(118)
          }
          Darwin._exit(117)
        }
      )
      Darwin._exit(119)
    }

    let discardingAttempt = try CoreDataMigrationAttemptStore(
      directory: fixture.directory
    ).load()
    #expect(discardingAttempt.phase == .discarding)
    #expect(
      try discardResolution(fixture: fixture, sourceModel: sourceModel)
        == .migrationRecoveryRequired(discardingAttempt)
    )
    #expect(
      try fixture.itemIDs(model: sourceModel, storeURL: fixture.sourceURL)
        == [fixture.sourceID]
    )
    #expect(
      try CoreDataSQLiteStoreFingerprint.capture(at: fixture.destinationURL)
        == replacement.fingerprint
    )
    #expect(try CoreDataSQLiteStoreFingerprint.capture(at: displacedURL) == verifiedFingerprint)

    #expect(throws: CoreDataGenerationRecoveryError.destinationIdentityMismatch) {
      try CoreDataGenerationRecovery.discardUnbound(
        directory: fixture.directory,
        expectedAttempt: discardingAttempt,
        sourceModel: sourceModel,
        destinationModel: destinationModel,
        sourceAudit: { _ in }
      )
    }
    #expect(
      try CoreDataSQLiteStoreFingerprint.capture(at: fixture.destinationURL)
        == replacement.fingerprint
    )
    #expect(try CoreDataSQLiteStoreFingerprint.capture(at: displacedURL) == verifiedFingerprint)
    #expect(
      try fixture.itemIDs(model: destinationModel, storeURL: fixture.destinationURL)
        == [replacement.itemID]
    )
  }

  @Test
  func adoptingAuditGapRejectsReplacementWithoutDeletingEitherStore() async throws {
    let fixture = try GenerationRecoveryProcessExitFixture()
    defer { fixture.remove() }
    let sourceModel = makeRecoveryProcessExitModel(includesNormalizedTitle: false)
    let destinationModel = makeRecoveryProcessExitModel(includesNormalizedTitle: true)
    let replacement = try fixture.createReplacement(model: destinationModel)
    let verifiedAttempt = try fixture.createVerifiedStaged(
      sourceModel: sourceModel,
      destinationModel: destinationModel
    )
    let verifiedFingerprint = try #require(verifiedAttempt.destinationFingerprint)
    let displacedURL = fixture.directory.appending(path: "DisplacedAdopting.sqlite")

    await #expect(processExitsWith: .exitCode(134)) {
      [
        directory = fixture.directory as URL,
        destinationURL = fixture.destinationURL as URL,
        replacementURL = replacement.url as URL,
        displacedURL = displacedURL as URL,
        attempt = verifiedAttempt as CoreDataMigrationAttempt,
        sourceID = fixture.sourceID as UUID,
      ] in
      _ = try CoreDataGenerationRecovery.adoptVerified(
        directory: directory,
        expectedAttempt: attempt,
        sourceModel: makeRecoveryProcessExitModel(includesNormalizedTitle: false),
        destinationModel: makeRecoveryProcessExitModel(includesNormalizedTitle: true),
        onBoundary: { boundary in
          guard boundary == .destinationAuditCompleted else { return }
          do {
            try moveRecoveryProcessExitStoreFamily(
              from: destinationURL,
              to: displacedURL
            )
            try moveRecoveryProcessExitStoreFamily(
              from: replacementURL,
              to: destinationURL
            )
          } catch {
            Darwin._exit(135)
          }
          Darwin._exit(134)
        },
        sourceAudit: { context in
          try requireRecoveryProcessExitItem(context: context, expectedID: sourceID)
        },
        destinationAudit: { _ in }
      )
      Darwin._exit(136)
    }

    let adoptingAttempt = try CoreDataMigrationAttemptStore(
      directory: fixture.directory
    ).load()
    let displacedFingerprint = try CoreDataSQLiteStoreFingerprint.capture(at: displacedURL)
    #expect(adoptingAttempt.phase == .adopting)
    #expect(
      adoptingAttempt.destinationFingerprint?.storeUUID == verifiedFingerprint.storeUUID
    )
    #expect(displacedFingerprint.storeUUID == verifiedFingerprint.storeUUID)
    #expect(
      try CoreDataSQLiteStoreFingerprint.capture(at: fixture.destinationURL)
        == replacement.fingerprint
    )
    #expect(
      try adoptionResolution(
        fixture: fixture,
        sourceModel: sourceModel,
        destinationModel: destinationModel
      ) == .migrationRecoveryRequired(adoptingAttempt)
    )
    #expect(
      try fixture.itemIDs(model: sourceModel, storeURL: fixture.sourceURL)
        == [fixture.sourceID]
    )

    #expect(throws: CoreDataGenerationRecoveryError.destinationIdentityMismatch) {
      try CoreDataGenerationRecovery.adoptVerified(
        directory: fixture.directory,
        expectedAttempt: adoptingAttempt,
        sourceModel: sourceModel,
        destinationModel: destinationModel,
        sourceAudit: { _ in },
        destinationAudit: { _ in }
      )
    }
    #expect(throws: CoreDataGenerationRecoveryError.destinationIdentityMismatch) {
      try CoreDataGenerationRecovery.discardUnbound(
        directory: fixture.directory,
        expectedAttempt: adoptingAttempt,
        sourceModel: sourceModel,
        destinationModel: destinationModel,
        sourceAudit: { _ in }
      )
    }
    #expect(
      try CoreDataSQLiteStoreFingerprint.capture(at: fixture.destinationURL)
        == replacement.fingerprint
    )
    #expect(try CoreDataSQLiteStoreFingerprint.capture(at: displacedURL) == displacedFingerprint)
    #expect(
      try fixture.itemIDs(model: destinationModel, storeURL: fixture.destinationURL)
        == [replacement.itemID]
    )
  }

  private let formatThreeCompatiblePhases: [CoreDataMigrationAttemptPhase] = [
    .preparing,
    .verified,
    .discarding,
  ]

  @Test(arguments: formatThreeCompatiblePhases)
  func formatThreeAttemptDecodesAndUpgradesToCurrentFormat(
    phase: CoreDataMigrationAttemptPhase
  ) throws {
    let attempt = try makeRecoveryProcessExitAttemptForCoding(phase: phase)
    let legacyData = try migrationAttemptData(
      for: attempt,
      formatVersion: 3
    )

    let decoded = try JSONDecoder().decode(
      CoreDataMigrationAttempt.self,
      from: legacyData
    )
    #expect(decoded == attempt)
    #expect(decoded.formatVersion == CoreDataMigrationAttempt.currentFormatVersion)
  }

  @Test
  func formatThreeAttemptRejectsFormatFourAdoptingPhase() throws {
    let verifiedAttempt = try makeRecoveryProcessExitAttemptForCoding(phase: .verified)
    let adoptingAttempt = try #require(verifiedAttempt.settingAdopting())
    let currentData = try JSONEncoder().encode(adoptingAttempt)
    let currentObject = try #require(
      JSONSerialization.jsonObject(with: currentData) as? [String: Any]
    )
    #expect(currentObject["formatVersion"] as? Int == 4)
    #expect(currentObject["phase"] as? String == "adopting")

    let legacyData = try migrationAttemptData(
      for: adoptingAttempt,
      formatVersion: 3
    )
    #expect(throws: DecodingError.self) {
      try JSONDecoder().decode(CoreDataMigrationAttempt.self, from: legacyData)
    }
  }

  extension CoreDataGenerationAdoptBoundary {
    fileprivate var removesAttemptJournal: Bool {
      self == .attemptJournalRemoved
    }

    fileprivate var expectedAdoptAttemptPhase: CoreDataMigrationAttemptPhase {
      switch self {
      case .destinationMemberValidated, .destinationMemberPromoted,
        .stagingDirectoryValidated, .stagingDirectoryQuarantined, .destinationPromoted:
        .verified
      case .adoptingStatePersisted, .sourceAudited, .destinationAuditCompleted,
        .destinationAudited, .manifestCommitted:
        .adopting
      case .stagingRemoved, .attemptJournalRemoved:
        .preparing
      }
    }

    fileprivate var allowsAuditedDestinationMutationBeforeJournalRefresh: Bool {
      self == .destinationAuditCompleted
    }

    fileprivate func expectedAdoptManifest(
      in fixture: GenerationRecoveryProcessExitFixture
    ) -> StoreBindingManifest {
      switch self {
      case .manifestCommitted, .attemptJournalRemoved:
        StoreBindingManifest(
          activeGeneration: fixture.destinationGeneration,
          recoveryGeneration: fixture.sourceGeneration
        )
      case .destinationMemberValidated, .destinationMemberPromoted,
        .stagingDirectoryValidated, .stagingDirectoryQuarantined,
        .destinationPromoted, .adoptingStatePersisted, .sourceAudited,
        .destinationAuditCompleted, .destinationAudited, .stagingRemoved:
        fixture.initialManifest
      }
    }
  }

  extension CoreDataGenerationDiscardBoundary {
    fileprivate var removesAttemptJournal: Bool {
      self == .attemptJournalRemoved
    }

    fileprivate var retainsAuthenticatedDestination: Bool {
      switch self {
      case .discardingStatePersisted, .destinationMemberValidated,
        .destinationMemberQuarantined, .destinationQuarantined:
        true
      case .destinationRemoved, .stagingRemoved, .attemptJournalRemoved:
        false
      }
    }
  }

  private func adoptionResolution(
    fixture: GenerationRecoveryProcessExitFixture,
    sourceModel: NSManagedObjectModel,
    destinationModel: NSManagedObjectModel
  ) throws -> CoreDataGenerationResolution {
    try CoreDataGenerationResolver.resolve(
      directory: fixture.directory,
      activeModel: destinationModel,
      recoveryModel: sourceModel,
      activeAudit: { context in
        try requireRecoveryProcessExitItem(
          context: context,
          expectedID: fixture.destinationID
        )
      },
      recoveryAudit: { context in
        try requireRecoveryProcessExitItem(context: context, expectedID: fixture.sourceID)
      }
    )
  }

  private func discardResolution(
    fixture: GenerationRecoveryProcessExitFixture,
    sourceModel: NSManagedObjectModel
  ) throws -> CoreDataGenerationResolution {
    try CoreDataGenerationResolver.resolve(
      directory: fixture.directory,
      activeModel: sourceModel,
      recoveryModel: sourceModel,
      activeAudit: { context in
        try requireRecoveryProcessExitItem(context: context, expectedID: fixture.sourceID)
      },
      recoveryAudit: { context in
        try requireRecoveryProcessExitItem(context: context, expectedID: fixture.sourceID)
      }
    )
  }

  private final class GenerationRecoveryProcessExitFixture: @unchecked Sendable {
    static let knownSQLiteSuffixes = ["", "-wal", "-shm", "-journal"]

    let directory: URL
    let sourceGeneration = StoreGeneration(1)
    let destinationGeneration = StoreGeneration(2)
    let sourceID = UUID(uuidString: "00000000-0000-0000-0000-000000000F01")!
    let destinationID = UUID(uuidString: "00000000-0000-0000-0000-000000000F02")!
    let replacementID = UUID(uuidString: "00000000-0000-0000-0000-000000000F03")!
    let attemptID = UUID(uuidString: "00000000-0000-0000-0000-000000000F04")!

    init() throws {
      directory = FileManager.default.temporaryDirectory.appending(
        path: "DownTimedGenerationRecoveryExitTests-\(UUID().uuidString)",
        directoryHint: .isDirectory
      )
      try FileManager.default.createDirectory(
        at: directory,
        withIntermediateDirectories: false
      )
      try manifestStore.save(initialManifest)
    }

    var sourceURL: URL { sourceGeneration.storeURL(in: directory) }
    var destinationURL: URL { destinationGeneration.storeURL(in: directory) }
    var manifestStore: StoreBindingManifestStore {
      StoreBindingManifestStore(directory: directory)
    }
    var initialManifest: StoreBindingManifest {
      StoreBindingManifest(activeGeneration: sourceGeneration, recoveryGeneration: nil)
    }

    func stagingURL(for attempt: CoreDataMigrationAttempt) -> URL {
      CoreDataMigrationOwnedDestination.stagingStoreURL(for: attempt, directory: directory)
    }

    func createVerifiedStaged(
      sourceModel: NSManagedObjectModel,
      destinationModel: NSManagedObjectModel
    ) throws -> CoreDataMigrationAttempt {
      try createStore(model: sourceModel, url: sourceURL, id: sourceID, title: "Source")
      let preparing = try makePreparingAttempt()
      try FileManager.default.createDirectory(
        at: CoreDataMigrationOwnedDestination.stagingDirectoryURL(
          for: preparing,
          directory: directory
        ),
        withIntermediateDirectories: false
      )
      let preparedURL = directory.appending(path: "PreparedDestination.sqlite")
      try createStore(
        model: destinationModel,
        url: preparedURL,
        id: destinationID,
        title: "Destination"
      )
      let stagingURL = stagingURL(for: preparing)
      try moveRecoveryProcessExitStoreFamily(from: preparedURL, to: stagingURL)
      let verified = preparing.settingVerified(
        destinationFingerprint: try CoreDataSQLiteStoreFingerprint.capture(at: stagingURL)
      )
      try CoreDataMigrationAttemptStore(directory: directory).save(verified)
      return verified
    }

    func createVerifiedFinal(
      sourceModel: NSManagedObjectModel,
      destinationModel: NSManagedObjectModel
    ) throws -> CoreDataMigrationAttempt {
      try createStore(model: sourceModel, url: sourceURL, id: sourceID, title: "Source")
      try createStore(
        model: destinationModel,
        url: destinationURL,
        id: destinationID,
        title: "Destination"
      )
      let verified = try makePreparingAttempt().settingVerified(
        destinationFingerprint: CoreDataSQLiteStoreFingerprint.capture(at: destinationURL)
      )
      try CoreDataMigrationAttemptStore(directory: directory).save(verified)
      return verified
    }

    func createPreparingAlreadyBound(
      sourceModel: NSManagedObjectModel,
      destinationModel: NSManagedObjectModel
    ) throws -> CoreDataMigrationAttempt {
      try createStore(model: sourceModel, url: sourceURL, id: sourceID, title: "Source")
      try createStore(
        model: destinationModel,
        url: destinationURL,
        id: destinationID,
        title: "Destination"
      )
      let attempt = try makePreparingAttempt()
      try manifestStore.save(
        StoreBindingManifest(
          activeGeneration: destinationGeneration,
          recoveryGeneration: sourceGeneration
        )
      )
      try CoreDataMigrationAttemptStore(directory: directory).save(attempt)
      return attempt
    }

    func createReplacement(
      model: NSManagedObjectModel
    ) throws -> (url: URL, itemID: UUID, fingerprint: CoreDataSQLiteStoreFingerprint) {
      let url = directory.appending(path: "Replacement.sqlite")
      try createStore(model: model, url: url, id: replacementID, title: "Replacement")
      return (
        url,
        replacementID,
        try CoreDataSQLiteStoreFingerprint.capture(at: url)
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
      return try stack.context.performAndWait {
        let request = NSFetchRequest<NSDictionary>(entityName: "Item")
        request.resultType = .dictionaryResultType
        request.propertiesToFetch = ["id"]
        request.sortDescriptors = [NSSortDescriptor(key: "id", ascending: true)]
        return try stack.context.fetch(request).compactMap { $0["id"] as? UUID }
      }
    }

    func membersMatch(
      _ fingerprint: CoreDataSQLiteStoreFingerprint,
      at baseURLs: [URL]
    ) throws -> Bool {
      for member in fingerprint.members {
        let candidates =
          baseURLs
          .map { URL(filePath: $0.path + member.suffix) }
          .filter { FileManager.default.fileExists(atPath: $0.path) }
        guard candidates.count == 1, let url = candidates.first else { return false }
        let bytes = try Data(contentsOf: url)
        guard UInt64(bytes.count) == member.byteCount,
          Data(SHA256.hash(data: bytes)) == member.digest
        else {
          return false
        }
      }
      return true
    }

    func familyIsAbsent(at baseURL: URL) throws -> Bool {
      Self.knownSQLiteSuffixes.allSatisfy {
        !FileManager.default.fileExists(atPath: baseURL.path + $0)
      }
    }

    func remove() {
      try? FileManager.default.removeItem(at: directory)
    }

    private func makePreparingAttempt() throws -> CoreDataMigrationAttempt {
      guard
        let attempt = CoreDataMigrationAttempt(
          attemptID: attemptID,
          sourceGeneration: sourceGeneration,
          destinationGeneration: destinationGeneration,
          phase: .preparing
        )
      else {
        throw GenerationRecoveryProcessExitFixtureError.invalidAttempt
      }
      return attempt
    }

    private func createStore(
      model: NSManagedObjectModel,
      url: URL,
      id: UUID,
      title: String
    ) throws {
      let stack = try CoreDataStoreStack.open(model: model, url: url, readOnly: false)
      defer { try? stack.close() }
      try stack.context.performAndWait {
        let item = NSEntityDescription.insertNewObject(
          forEntityName: "Item",
          into: stack.context
        )
        item.setValue(id, forKey: "id")
        item.setValue(title, forKey: "title")
        try stack.context.save()
      }
    }
  }

  private enum GenerationRecoveryProcessExitFixtureError: Error {
    case invalidAttempt
    case unexpectedRows
  }

  private func makeRecoveryProcessExitModel(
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

  private func requireRecoveryProcessExitItem(
    context: NSManagedObjectContext,
    expectedID: UUID
  ) throws {
    let request = NSFetchRequest<NSDictionary>(entityName: "Item")
    request.resultType = .dictionaryResultType
    request.propertiesToFetch = ["id"]
    let rows = try context.fetch(request)
    guard rows.count == 1, rows.first?["id"] as? UUID == expectedID else {
      throw GenerationRecoveryProcessExitFixtureError.unexpectedRows
    }
  }

  private func moveRecoveryProcessExitStoreFamily(
    from sourceURL: URL,
    to destinationURL: URL
  ) throws {
    for suffix in GenerationRecoveryProcessExitFixture.knownSQLiteSuffixes {
      let source = URL(filePath: sourceURL.path + suffix)
      guard FileManager.default.fileExists(atPath: source.path) else { continue }
      try FileManager.default.moveItem(
        at: source,
        to: URL(filePath: destinationURL.path + suffix)
      )
    }
  }

  private func makeRecoveryProcessExitAttemptForCoding(
    phase: CoreDataMigrationAttemptPhase
  ) throws -> CoreDataMigrationAttempt {
    let preparingAttempt = try #require(
      CoreDataMigrationAttempt(
        sourceGeneration: StoreGeneration(1),
        destinationGeneration: StoreGeneration(2),
        phase: .preparing
      )
    )
    let member = try #require(
      CoreDataSQLiteStoreFingerprint.Member(
        suffix: "",
        byteCount: 1,
        digest: Data(repeating: 0xA5, count: SHA256.byteCount)
      )
    )
    let verifiedAttempt = preparingAttempt.settingVerified(
      destinationFingerprint: CoreDataSQLiteStoreFingerprint(
        storeUUID: "coding-store",
        members: [member]
      )
    )
    switch phase {
    case .preparing:
      return preparingAttempt
    case .verified:
      return verifiedAttempt
    case .adopting:
      return try #require(verifiedAttempt.settingAdopting())
    case .discarding:
      return try #require(verifiedAttempt.settingDiscarding())
    }
  }

  private func migrationAttemptData(
    for attempt: CoreDataMigrationAttempt,
    formatVersion: Int
  ) throws -> Data {
    let encoded = try JSONEncoder().encode(attempt)
    var object = try #require(
      JSONSerialization.jsonObject(with: encoded) as? [String: Any]
    )
    object["formatVersion"] = formatVersion
    return try JSONSerialization.data(withJSONObject: object, options: .sortedKeys)
  }

  private func recoveryProcessExitCode(
    for error: CoreDataGenerationRecoveryError
  ) -> Int32 {
    switch error {
    case .storeBusy: 120
    case .stateUnavailable: 121
    case .attemptMismatch: 122
    case .bindingMismatch: 123
    case .auditRejected: 124
    case .destinationIdentityMismatch: 125
    case .destinationIdentityUnavailable: 126
    case .manifestCommitFailed: 127
    case .finalizationFailed: 128
    case .discardFailed: 129
    }
  }
#endif
