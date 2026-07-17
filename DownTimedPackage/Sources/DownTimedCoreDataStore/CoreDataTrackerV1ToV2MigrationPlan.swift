import CoreData
import CryptoKit
import Foundation

enum CoreDataTrackerMigrationPlanError: Error, Equatable, Sendable {
  case checkedInResourceUnavailable
  case mappingResourceIdentityMismatch
  case mappingResourceMalformed
  case sourceModelIdentityMismatch
  case destinationModelIdentityMismatch
  case mappingContractMismatch
  case attemptIdentityMismatch
  case migrationFailed(CoreDataGenerationMigrationError)
  case recoveryFailed(CoreDataGenerationRecoveryError)
}

struct CoreDataTrackerMigrationPlanResources {
  let sourceModel: NSManagedObjectModel
  let destinationModel: NSManagedObjectModel
  let mappingResourceData: Data
}

struct CoreDataValidatedTrackerMigrationPlan {
  let identity: CoreDataMigrationPlanIdentity
  let sourceModel: NSManagedObjectModel
  let destinationModel: NSManagedObjectModel
  let mappingModel: NSMappingModel
}

private enum CoreDataTrackerMigrationAuditVersion: String {
  case trackerV1ToV2V1 = "tracker-v1-to-v2-audit-v1"
}

enum CoreDataTrackerV1ToV2MigrationPlan {
  /// This executable lineage belongs only to the unreleased Core Data
  /// comparison adapter. It is not a released `TrackerSchemaV1` declaration.
  static let lineage = CoreDataTrackerMigrationLineage.unreleasedCoreDataCandidate

  static let identity = CoreDataMigrationPlanIdentity(
    identifier: "com.bizarreindustries.downtimed.tracker-v1-to-v2.plan-v1",
    sourceSchema: CoreDataSchemaIdentity(
      modelName: "DownTimedTracker",
      versionIdentifier: "DownTimedTrackerV1",
      versionChecksum: "8XZKoIz2Ml9HUpIVY0rBXxwksll4LX/CxDiyTTCslWw="
    ),
    destinationSchema: CoreDataSchemaIdentity(
      modelName: "DownTimedTracker",
      versionIdentifier: "DownTimedTrackerV2",
      versionChecksum: "bOxHwwaWlkJyNn7isyZ5wJ9XuH7H24Mv9yjAU6J8u5U="
    ),
    mappingResource: CoreDataMappingResourceIdentity(
      name: "DownTimedTrackerV1ToV2",
      fileExtension: "mapping.json",
      sha256: "24e80c1a928b1bb8b3b3d562551110726490fd9bd87673a6c3df2dba4ea05656"
    ),
    auditVersion: CoreDataTrackerMigrationAuditVersion.trackerV1ToV2V1.rawValue
  )

  static func checkedInResources()
    throws(CoreDataTrackerMigrationPlanError) -> CoreDataTrackerMigrationPlanResources
  {
    let sourceModel: NSManagedObjectModel
    let destinationModel: NSManagedObjectModel
    do {
      sourceModel = try CoreDataTrackerModelAudit.loadCheckedInModel(version: .v1)
      destinationModel = try CoreDataTrackerModelAudit.loadCheckedInModel(version: .v2)
    } catch {
      throw .checkedInResourceUnavailable
    }

    guard
      let mappingURL = Bundle.module.url(
        forResource: "DownTimedTrackerV1ToV2.mapping",
        withExtension: "json"
      ),
      let mappingResourceData = try? Data(contentsOf: mappingURL, options: .mappedIfSafe)
    else {
      throw .checkedInResourceUnavailable
    }
    return CoreDataTrackerMigrationPlanResources(
      sourceModel: sourceModel,
      destinationModel: destinationModel,
      mappingResourceData: mappingResourceData
    )
  }

  static func loadCheckedIn()
    throws(CoreDataTrackerMigrationPlanError) -> CoreDataValidatedTrackerMigrationPlan
  {
    try validate(resources: checkedInResources())
  }

  static func validate(
    resources: CoreDataTrackerMigrationPlanResources
  ) throws(CoreDataTrackerMigrationPlanError) -> CoreDataValidatedTrackerMigrationPlan {
    guard identity.isWellFormed,
      Self.sha256(resources.mappingResourceData) == identity.mappingResource.sha256
    else {
      throw .mappingResourceIdentityMismatch
    }

    let manifest: TrackerMappingManifest
    do {
      manifest = try JSONDecoder().decode(
        TrackerMappingManifest.self,
        from: resources.mappingResourceData
      )
    } catch {
      throw .mappingResourceMalformed
    }
    guard manifest.formatVersion == 1,
      manifest.identifier
        == "com.bizarreindustries.downtimed.tracker-v1-to-v2.mapping-v1",
      manifest.sourceSchema == identity.sourceSchema,
      manifest.destinationSchema == identity.destinationSchema
    else {
      throw .mappingContractMismatch
    }

    guard model(resources.sourceModel, matches: identity.sourceSchema) else {
      throw .sourceModelIdentityMismatch
    }
    do {
      try CoreDataTrackerModelAudit.audit(resources.sourceModel, version: .v1)
    } catch {
      throw .sourceModelIdentityMismatch
    }
    guard model(resources.destinationModel, matches: identity.destinationSchema) else {
      throw .destinationModelIdentityMismatch
    }
    do {
      try CoreDataTrackerModelAudit.audit(resources.destinationModel, version: .v2)
    } catch {
      throw .destinationModelIdentityMismatch
    }

    let mappingModel = try buildMappingModel(
      manifest: manifest,
      sourceModel: resources.sourceModel,
      destinationModel: resources.destinationModel
    )
    return CoreDataValidatedTrackerMigrationPlan(
      identity: identity,
      sourceModel: resources.sourceModel,
      destinationModel: resources.destinationModel,
      mappingModel: mappingModel
    )
  }

  static func migrate(
    directory: URL,
    from sourceGeneration: StoreGeneration,
    to destinationGeneration: StoreGeneration,
    audit: @Sendable (NSManagedObjectContext) throws -> Void
  ) throws(CoreDataTrackerMigrationPlanError) -> CoreDataGenerationMigrationReceipt {
    try migrate(
      directory: directory,
      from: sourceGeneration,
      to: destinationGeneration,
      resources: checkedInResources(),
      audit: audit
    )
  }

  static func migrate(
    directory: URL,
    from sourceGeneration: StoreGeneration,
    to destinationGeneration: StoreGeneration,
    resources: CoreDataTrackerMigrationPlanResources,
    audit: @Sendable (NSManagedObjectContext) throws -> Void
  ) throws(CoreDataTrackerMigrationPlanError) -> CoreDataGenerationMigrationReceipt {
    let plan = try validate(resources: resources)
    do {
      return try CoreDataGenerationMigrator.migrate(
        directory: directory,
        from: sourceGeneration,
        to: destinationGeneration,
        sourceModel: plan.sourceModel,
        destinationModel: plan.destinationModel,
        mappingModel: plan.mappingModel,
        planIdentity: plan.identity,
        prepareDestination: { context in
          try CoreDataTrackerV1ToV2StartBackfill.apply(in: context)
        },
        audit: { context in
          try CoreDataTrackerV1ToV2MigrationAudit.auditDestination(context)
          try audit(context)
        }
      )
    } catch let error {
      throw .migrationFailed(error)
    }
  }

  static func adoptVerified(
    directory: URL,
    expectedAttempt: CoreDataMigrationAttempt,
    sourceAudit: @Sendable (NSManagedObjectContext) throws -> Void,
    destinationAudit: @Sendable (NSManagedObjectContext) throws -> Void
  ) throws(CoreDataTrackerMigrationPlanError) -> CoreDataGenerationMigrationReceipt {
    let plan = try loadCheckedIn()
    guard expectedAttempt.planIdentity == plan.identity else {
      throw .attemptIdentityMismatch
    }
    do {
      return try CoreDataGenerationRecovery.adoptVerified(
        directory: directory,
        expectedAttempt: expectedAttempt,
        sourceModel: plan.sourceModel,
        destinationModel: plan.destinationModel,
        expectedPlanIdentity: plan.identity,
        sourceAudit: { context in
          try CoreDataTrackerV1ToV2MigrationAudit.auditSource(context)
          try sourceAudit(context)
        },
        destinationAudit: { context in
          try CoreDataTrackerV1ToV2MigrationAudit.auditDestination(context)
          try destinationAudit(context)
        }
      )
    } catch let error {
      throw .recoveryFailed(error)
    }
  }

  static func discardUnbound(
    directory: URL,
    expectedAttempt: CoreDataMigrationAttempt,
    sourceAudit: @Sendable (NSManagedObjectContext) throws -> Void
  ) throws(CoreDataTrackerMigrationPlanError) {
    let plan = try loadCheckedIn()
    guard expectedAttempt.planIdentity == plan.identity else {
      throw .attemptIdentityMismatch
    }
    do {
      try CoreDataGenerationRecovery.discardUnbound(
        directory: directory,
        expectedAttempt: expectedAttempt,
        sourceModel: plan.sourceModel,
        destinationModel: plan.destinationModel,
        expectedPlanIdentity: plan.identity
      ) { context in
        try CoreDataTrackerV1ToV2MigrationAudit.auditSource(context)
        try sourceAudit(context)
      }
    } catch let error {
      throw .recoveryFailed(error)
    }
  }

  private static func model(
    _ model: NSManagedObjectModel,
    matches identity: CoreDataSchemaIdentity
  ) -> Bool {
    guard model.versionIdentifiers == [identity.versionIdentifier] else { return false }
    let coordinator = NSPersistentStoreCoordinator(managedObjectModel: model)
    _ = coordinator
    return model.versionChecksum == identity.versionChecksum
  }

  private static func buildMappingModel(
    manifest: TrackerMappingManifest,
    sourceModel: NSManagedObjectModel,
    destinationModel: NSManagedObjectModel
  ) throws(CoreDataTrackerMigrationPlanError) -> NSMappingModel {
    let sourceEntities = sourceModel.entitiesByName
    let destinationEntities = destinationModel.entitiesByName
    var mappingNames = Set<String>()
    var mappedSourceNames = Set<String>()
    var mappedDestinationNames = Set<String>()
    var entityMappings: [NSEntityMapping] = []

    for contract in manifest.entityMappings {
      guard mappingNames.insert(contract.name).inserted,
        mappedDestinationNames.insert(contract.destinationEntity).inserted,
        let destinationEntity = destinationEntities[contract.destinationEntity],
        contract.destinationEntityVersionHash
          == destinationEntity.versionHash.base64EncodedString(),
        destinationEntity.relationshipsByName.isEmpty
      else {
        throw .mappingContractMismatch
      }

      let sourceEntity: NSEntityDescription?
      switch contract.type {
      case .add:
        guard contract.sourceEntity == nil,
          contract.sourceEntityVersionHash == nil,
          contract.attributeMappings.isEmpty
        else {
          throw .mappingContractMismatch
        }
        sourceEntity = nil

      case .copy, .transform:
        guard let sourceEntityName = contract.sourceEntity,
          mappedSourceNames.insert(sourceEntityName).inserted,
          let resolvedSourceEntity = sourceEntities[sourceEntityName],
          contract.sourceEntityVersionHash
            == resolvedSourceEntity.versionHash.base64EncodedString(),
          resolvedSourceEntity.relationshipsByName.isEmpty
        else {
          throw .mappingContractMismatch
        }
        if contract.type == .copy {
          guard resolvedSourceEntity.versionHash == destinationEntity.versionHash else {
            throw .mappingContractMismatch
          }
        }
        sourceEntity = resolvedSourceEntity
      }

      var destinationAttributeNames = Set<String>()
      var propertyMappings: [NSPropertyMapping] = []
      for contractMapping in contract.attributeMappings {
        guard destinationAttributeNames.insert(contractMapping.destinationAttribute).inserted,
          let destinationAttribute = destinationEntity.attributesByName[
            contractMapping.destinationAttribute
          ]
        else {
          throw .mappingContractMismatch
        }
        let propertyMapping = NSPropertyMapping()
        propertyMapping.name = contractMapping.destinationAttribute
        if let sourceAttributeName = contractMapping.sourceAttribute {
          guard let sourceAttribute = sourceEntity?.attributesByName[sourceAttributeName],
            sourceAttribute.attributeType == destinationAttribute.attributeType
          else {
            throw .mappingContractMismatch
          }
          propertyMapping.valueExpression = NSExpression(
            format: #"FUNCTION($source, "valueForKey:", %@)"#,
            sourceAttributeName
          )
        } else {
          guard destinationAttribute.isOptional || destinationAttribute.defaultValue != nil else {
            throw .mappingContractMismatch
          }
        }
        propertyMappings.append(propertyMapping)
      }
      if contract.type != .add {
        guard destinationAttributeNames == Set(destinationEntity.attributesByName.keys) else {
          throw .mappingContractMismatch
        }
      }

      let entityMapping = NSEntityMapping()
      entityMapping.name = contract.name
      entityMapping.mappingType = contract.type.coreDataType
      entityMapping.sourceEntityName = contract.sourceEntity
      entityMapping.sourceEntityVersionHash = contract.sourceEntityVersionHash.flatMap {
        Data(base64Encoded: $0)
      }
      entityMapping.destinationEntityName = contract.destinationEntity
      entityMapping.destinationEntityVersionHash = Data(
        base64Encoded: contract.destinationEntityVersionHash
      )
      entityMapping.attributeMappings = propertyMappings
      entityMapping.relationshipMappings = []
      if let sourceEntityName = contract.sourceEntity {
        entityMapping.sourceExpression = NSExpression(
          format:
            #"FETCH(FUNCTION($manager, "fetchRequestForSourceEntityNamed:predicateString:", %@, "TRUEPREDICATE"), FUNCTION($manager, "sourceContext"), NO)"#,
          sourceEntityName
        )
      }
      entityMappings.append(entityMapping)
    }

    guard mappedSourceNames == Set(sourceEntities.keys),
      mappedDestinationNames == Set(destinationEntities.keys)
    else {
      throw .mappingContractMismatch
    }
    let mappingModel = NSMappingModel()
    mappingModel.entityMappings = entityMappings
    return mappingModel
  }

  private static func sha256(_ data: Data) -> String {
    SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
  }
}

private enum CoreDataTrackerV1ToV2MigrationAudit {
  static func auditSource(_ context: NSManagedObjectContext) throws {
    guard let model = context.persistentStoreCoordinator?.managedObjectModel else {
      throw CoreDataTrackerMigrationPlanError.sourceModelIdentityMismatch
    }
    do {
      try CoreDataTrackerModelAudit.audit(model, version: .v1)
    } catch {
      throw CoreDataTrackerMigrationPlanError.sourceModelIdentityMismatch
    }
  }

  static func auditDestination(_ context: NSManagedObjectContext) throws {
    guard let model = context.persistentStoreCoordinator?.managedObjectModel else {
      throw CoreDataTrackerMigrationPlanError.destinationModelIdentityMismatch
    }
    do {
      try CoreDataTrackerModelAudit.audit(model, version: .v2)
      try CoreDataTrackerV1ToV2StartBackfill.audit(in: context)
      let request = NSFetchRequest<NSFetchRequestResult>(entityName: "LogEvent")
      request.predicate = NSPredicate(format: "sourceRawValue != %@", "app")
      guard try context.count(for: request) == 0 else {
        throw CoreDataTrackerMigrationPlanError.mappingContractMismatch
      }
    } catch let error as CoreDataTrackerMigrationPlanError {
      throw error
    } catch {
      throw CoreDataTrackerMigrationPlanError.mappingContractMismatch
    }
  }
}

private struct TrackerMappingManifest: Decodable {
  let formatVersion: Int
  let identifier: String
  let sourceSchema: CoreDataSchemaIdentity
  let destinationSchema: CoreDataSchemaIdentity
  let entityMappings: [TrackerEntityMappingContract]
}

private struct TrackerEntityMappingContract: Decodable {
  let name: String
  let type: TrackerEntityMappingType
  let sourceEntity: String?
  let sourceEntityVersionHash: String?
  let destinationEntity: String
  let destinationEntityVersionHash: String
  let attributeMappings: [TrackerAttributeMappingContract]
}

private enum TrackerEntityMappingType: String, Decodable {
  case add
  case copy
  case transform

  var coreDataType: NSEntityMappingType {
    switch self {
    case .add: .addEntityMappingType
    case .copy: .copyEntityMappingType
    case .transform: .transformEntityMappingType
    }
  }
}

private struct TrackerAttributeMappingContract: Decodable {
  let destinationAttribute: String
  let sourceAttribute: String?
}
