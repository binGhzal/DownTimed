import CoreData
import Foundation
import SQLite3
import Testing

@testable import DownTimedCoreDataStore

@Test func compiledTrackerModelHasExactAttributeAndUniquenessContract() throws {
  let model = try CoreDataTrackerModelAudit.loadCheckedInModel()

  let expected: [String: ExpectedEntityShape] = [
    "LibraryItem": ExpectedEntityShape(
      managedObjectClassName: "NSManagedObject",
      isAbstract: false,
      superentityName: nil,
      attributes: [
        "assetName": .string(default: ""),
        "createdAt": .required(.dateAttributeType),
        "detail": .string(default: ""),
        "id": .required(.UUIDAttributeType),
        "kindRawValue": .required(.stringAttributeType),
        "libraryVisibilityRawValue": .string(default: "active"),
        "progressFraction": .optional(.doubleAttributeType),
        "subtitle": .string(default: ""),
        "title": .required(.stringAttributeType),
        "trackingLifecycleRevision": .integer64(default: 0),
        "updatedAt": .required(.dateAttributeType),
      ]
    ),
    "TrackingSession": ExpectedEntityShape(
      managedObjectClassName: "NSManagedObject",
      isAbstract: false,
      superentityName: nil,
      attributes: [
        "createdAt": .required(.dateAttributeType),
        "id": .required(.UUIDAttributeType),
        "itemID": .required(.UUIDAttributeType),
        "lifecycleRevision": .integer64(default: 0),
        "modeRawValue": .required(.stringAttributeType),
        "progressProjectionDigest": .required(.binaryDataAttributeType),
        "progressProjectionRevision": .integer64(default: 0),
        "startDate": .required(.dateAttributeType),
        "stateRawValue": .required(.stringAttributeType),
        "updatedAt": .required(.dateAttributeType),
      ]
    ),
    "LogEvent": ExpectedEntityShape(
      managedObjectClassName: "NSManagedObject",
      isAbstract: false,
      superentityName: nil,
      attributes: [
        "assetName": .string(default: ""),
        "eventDescription": .string(default: ""),
        "id": .required(.UUIDAttributeType),
        "itemID": .required(.UUIDAttributeType),
        "kindRawValue": .required(.stringAttributeType),
        "localDateDay": .optional(.integer64AttributeType),
        "localDateMonth": .optional(.integer64AttributeType),
        "localDateYear": .optional(.integer64AttributeType),
        "occurredAt": .optional(.dateAttributeType),
        "occurrenceKindRawValue": .required(.stringAttributeType),
        "recordedAt": .required(.dateAttributeType),
        "selectedTimeZoneID": .optional(.stringAttributeType),
        "sourceRawValue": .string(default: "app"),
        "title": .required(.stringAttributeType),
      ]
    ),
    "TrackerOperation": ExpectedEntityShape(
      managedObjectClassName: "NSManagedObject",
      isAbstract: false,
      superentityName: nil,
      attributes: [
        "commandPayload": .required(.binaryDataAttributeType),
        "commandPayloadVersion": .integer64(default: 1),
        "id": .required(.UUIDAttributeType),
        "kind": .required(.stringAttributeType),
        "outcomePayload": .required(.binaryDataAttributeType),
        "outcomePayloadVersion": .integer64(default: 1),
        "recordedAt": .required(.dateAttributeType),
      ]
    ),
    "SessionLifecycleEvent": ExpectedEntityShape(
      managedObjectClassName: "NSManagedObject",
      isAbstract: false,
      superentityName: nil,
      attributes: [
        "baseLifecycleRevision": .optional(.integer64AttributeType),
        "fromStateRawValue": .optional(.stringAttributeType),
        "id": .required(.UUIDAttributeType),
        "itemID": .required(.UUIDAttributeType),
        "kindRawValue": .required(.stringAttributeType),
        "occurredAt": .required(.dateAttributeType),
        "progressProjectionDigest": .required(.binaryDataAttributeType),
        "progressProjectionRevision": .integer64(default: 0),
        "recordedAt": .required(.dateAttributeType),
        "resultingLifecycleRevision": .integer64(default: 0),
        "sessionID": .required(.UUIDAttributeType),
        "sourceRawValue": .required(.stringAttributeType),
        "toStateRawValue": .required(.stringAttributeType),
      ]
    ),
  ]
  let expectedConfigurations = [
    "PF_DEFAULT_CONFIGURATION_NAME": Set(expected.keys)
  ]

  #expect(Set(model.entitiesByName.keys) == Set(expected.keys))
  #expect(Set(model.configurations) == Set(expectedConfigurations.keys))
  for (configurationName, expectedEntityNames) in expectedConfigurations {
    let configuredEntityNames = try #require(
      model.entities(forConfigurationName: configurationName)
    )
    .compactMap(\.name)
    #expect(Set(configuredEntityNames) == expectedEntityNames)
  }

  for (entityName, expectedShape) in expected {
    let entity = try #require(model.entitiesByName[entityName])
    #expect(entity.managedObjectClassName == expectedShape.managedObjectClassName)
    #expect(entity.isAbstract == expectedShape.isAbstract)
    #expect(entity.superentity?.name == expectedShape.superentityName)
    #expect(entity.properties.allSatisfy { $0 is NSAttributeDescription })
    #expect(Set(entity.propertiesByName.keys) == Set(expectedShape.attributes.keys))
    #expect(Set(entity.attributesByName.keys) == Set(expectedShape.attributes.keys))
    #expect(canonicalUniquenessConstraints(entity) == [["id"]])

    for (attributeName, contract) in expectedShape.attributes {
      let attribute = try #require(entity.attributesByName[attributeName])
      #expect(attribute.attributeType == contract.type)
      #expect(attribute.isOptional == contract.isOptional)
      #expect(contract.defaultValue.matches(attribute.defaultValue))
    }
  }
}

@Test func compiledTrackerModelHasExactDestinationAndJoinIndexes() throws {
  let model = try CoreDataTrackerModelAudit.loadCheckedInModel()
  let expected: [String: [String: [ExpectedIndexElement]]] = [
    "LibraryItem": [
      "byLibraryVisibilityAndRecency": [
        .ascending("libraryVisibilityRawValue"),
        .descending("updatedAt"),
        .descending("id"),
      ]
    ],
    "TrackingSession": [
      "byTrackingItemAndRecency": [
        .ascending("itemID"),
        .ascending("stateRawValue"),
        .descending("createdAt"),
        .descending("id"),
      ],
      "byTrackingStateAndRecency": [
        .ascending("stateRawValue"),
        .descending("createdAt"),
        .descending("id"),
      ],
    ],
    "LogEvent": [
      "byInstantLogOccurrence": [
        .ascending("occurrenceKindRawValue"),
        .descending("occurredAt"),
        .descending("recordedAt"),
        .descending("id"),
      ],
      "byLocalDateLogOccurrence": [
        .ascending("occurrenceKindRawValue"),
        .descending("localDateYear"),
        .descending("localDateMonth"),
        .descending("localDateDay"),
        .descending("recordedAt"),
        .descending("id"),
      ],
      "byLogItem": [.ascending("itemID")],
    ],
    "TrackerOperation": [
      "byOperationKindAndRecordedAt": [
        .ascending("kind"),
        .descending("recordedAt"),
        .descending("id"),
      ]
    ],
    "SessionLifecycleEvent": [
      "byLifecycleSessionAndRevision": [
        .ascending("sessionID"),
        .ascending("resultingLifecycleRevision"),
        .ascending("recordedAt"),
        .ascending("id"),
      ]
    ],
  ]

  for (entityName, expectedIndexes) in expected {
    let entity = try #require(model.entitiesByName[entityName])
    let actualIndexes = Dictionary(uniqueKeysWithValues: entity.indexes.map { ($0.name, $0) })
    #expect(Set(actualIndexes.keys) == Set(expectedIndexes.keys))

    for (indexName, elements) in expectedIndexes {
      let index = try #require(actualIndexes[indexName])
      #expect(index.partialIndexPredicate == nil)
      #expect(index.elements.map(ExpectedIndexElement.init) == elements)
    }
  }
}

@Test func trackerModelAuditRejectsAttributeContractDrift() throws {
  let source = try uncheckedCheckedInModel()

  let optionalityDrift = try copiedModel(source)
  try #require(optionalityDrift.entitiesByName["LibraryItem"]?.attributesByName["title"])
    .isOptional = true
  #expect(throws: CoreDataTrackerModelAuditError.schemaMismatch) {
    try CoreDataTrackerModelAudit.audit(optionalityDrift)
  }

  let typeDrift = try copiedModel(source)
  try #require(typeDrift.entitiesByName["LibraryItem"]?.attributesByName["title"])
    .attributeType = .binaryDataAttributeType
  #expect(throws: CoreDataTrackerModelAuditError.schemaMismatch) {
    try CoreDataTrackerModelAudit.audit(typeDrift)
  }

  let defaultDrift = try copiedModel(source)
  try #require(defaultDrift.entitiesByName["LibraryItem"]?.attributesByName["assetName"])
    .defaultValue = "unexpected"
  #expect(throws: CoreDataTrackerModelAuditError.schemaMismatch) {
    try CoreDataTrackerModelAudit.audit(defaultDrift)
  }

  let fractionalDefaultDrift = try copiedModel(source)
  try #require(
    fractionalDefaultDrift.entitiesByName["LibraryItem"]?.attributesByName[
      "trackingLifecycleRevision"
    ]
  ).defaultValue = NSNumber(value: 0.5)
  #expect(throws: CoreDataTrackerModelAuditError.schemaMismatch) {
    try CoreDataTrackerModelAudit.audit(fractionalDefaultDrift)
  }
}

@Test func trackerModelAuditRejectsConstraintAndIndexDrift() throws {
  let source = try uncheckedCheckedInModel()

  let uniquenessDrift = try copiedModel(source)
  try #require(uniquenessDrift.entitiesByName["LibraryItem"]).uniquenessConstraints = []
  #expect(throws: CoreDataTrackerModelAuditError.schemaMismatch) {
    try CoreDataTrackerModelAudit.audit(uniquenessDrift)
  }

  let indexDrift = try copiedModel(source)
  try #require(indexDrift.entitiesByName["LibraryItem"]).indexes = []
  #expect(throws: CoreDataTrackerModelAuditError.schemaMismatch) {
    try CoreDataTrackerModelAudit.audit(indexDrift)
  }
}

@Test func trackerModelAuditRejectsEveryNonAttributePropertyKind() throws {
  let source = try uncheckedCheckedInModel()

  let relationshipDrift = try copiedModel(source)
  let relationshipEntity = try #require(relationshipDrift.entitiesByName["LibraryItem"])
  let relationship = NSRelationshipDescription()
  relationship.name = "unexpectedRelationship"
  relationship.destinationEntity = relationshipDrift.entitiesByName["LogEvent"]
  #expect(relationship.destinationEntity != nil)
  relationship.minCount = 0
  relationship.maxCount = 1
  relationship.isOptional = true
  try appendPropertyPreservingIndexes(relationship, to: relationshipEntity)
  #expect(throws: CoreDataTrackerModelAuditError.schemaMismatch) {
    try CoreDataTrackerModelAudit.audit(relationshipDrift)
  }

  let fetchedPropertyDrift = try copiedModel(source)
  let fetchedPropertyEntity = try #require(fetchedPropertyDrift.entitiesByName["LibraryItem"])
  let fetchedProperty = NSFetchedPropertyDescription()
  fetchedProperty.name = "unexpectedFetchedProperty"
  try appendPropertyPreservingIndexes(fetchedProperty, to: fetchedPropertyEntity)
  #expect(throws: CoreDataTrackerModelAuditError.schemaMismatch) {
    try CoreDataTrackerModelAudit.audit(fetchedPropertyDrift)
  }

  let unsupportedPropertyDrift = try copiedModel(source)
  let unsupportedPropertyEntity = try #require(
    unsupportedPropertyDrift.entitiesByName["LibraryItem"]
  )
  let unsupportedProperty = NSPropertyDescription()
  unsupportedProperty.name = "unexpectedProperty"
  try appendPropertyPreservingIndexes(unsupportedProperty, to: unsupportedPropertyEntity)
  #expect(throws: CoreDataTrackerModelAuditError.schemaMismatch) {
    try CoreDataTrackerModelAudit.audit(unsupportedPropertyDrift)
  }
}

@Test func trackerModelAuditRejectsInheritanceAndAbstractEntityDrift() throws {
  let source = try uncheckedCheckedInModel()

  let inheritanceDrift = try copiedModel(source)
  let inheritedEntity = try #require(inheritanceDrift.entitiesByName["LibraryItem"])
  let unexpectedSuperentity = NSEntityDescription()
  unexpectedSuperentity.name = "UnexpectedBase"
  unexpectedSuperentity.managedObjectClassName = "NSManagedObject"
  unexpectedSuperentity.subentities = [inheritedEntity]
  #expect(inheritedEntity.superentity === unexpectedSuperentity)
  #expect(throws: CoreDataTrackerModelAuditError.schemaMismatch) {
    try CoreDataTrackerModelAudit.audit(inheritanceDrift)
  }

  let unnamedSuperentityDrift = try copiedModel(source)
  let entityWithUnnamedSuperentity = try #require(
    unnamedSuperentityDrift.entitiesByName["LibraryItem"]
  )
  let unnamedSuperentity = NSEntityDescription()
  unnamedSuperentity.managedObjectClassName = "NSManagedObject"
  unnamedSuperentity.subentities = [entityWithUnnamedSuperentity]
  #expect(entityWithUnnamedSuperentity.superentity === unnamedSuperentity)
  #expect(throws: CoreDataTrackerModelAuditError.schemaMismatch) {
    try CoreDataTrackerModelAudit.audit(unnamedSuperentityDrift)
  }

  let subentityDrift = try copiedModel(source)
  let entityWithUnexpectedSubentity = try #require(subentityDrift.entitiesByName["LibraryItem"])
  let indexContracts = try capturedIndexContracts(entityWithUnexpectedSubentity)
  let unexpectedSubentity = NSEntityDescription()
  unexpectedSubentity.name = "UnexpectedChild"
  unexpectedSubentity.managedObjectClassName = "NSManagedObject"
  entityWithUnexpectedSubentity.subentities = [unexpectedSubentity]
  try restoreIndexes(indexContracts, to: entityWithUnexpectedSubentity)
  #expect(unexpectedSubentity.superentity === entityWithUnexpectedSubentity)
  #expect(throws: CoreDataTrackerModelAuditError.schemaMismatch) {
    try CoreDataTrackerModelAudit.audit(subentityDrift)
  }

  let abstractDrift = try copiedModel(source)
  try #require(abstractDrift.entitiesByName["LibraryItem"]).isAbstract = true
  #expect(throws: CoreDataTrackerModelAuditError.schemaMismatch) {
    try CoreDataTrackerModelAudit.audit(abstractDrift)
  }
}

@Test func trackerModelAuditRejectsManagedObjectClassAndModuleDrift() throws {
  let source = try uncheckedCheckedInModel()

  let classDrift = try copiedModel(source)
  try #require(classDrift.entitiesByName["LibraryItem"]).managedObjectClassName =
    "UnexpectedManagedObject"
  #expect(throws: CoreDataTrackerModelAuditError.schemaMismatch) {
    try CoreDataTrackerModelAudit.audit(classDrift)
  }

  let moduleDrift = try copiedModel(source)
  try #require(moduleDrift.entitiesByName["LibraryItem"]).managedObjectClassName =
    "UnexpectedModule.NSManagedObject"
  #expect(throws: CoreDataTrackerModelAuditError.schemaMismatch) {
    try CoreDataTrackerModelAudit.audit(moduleDrift)
  }
}

@Test func trackerModelAuditRejectsConfigurationDrift() throws {
  let source = try uncheckedCheckedInModel()
  let configurationDrift = try copiedModel(source)
  let configuredEntity = try #require(configurationDrift.entitiesByName["LibraryItem"])
  configurationDrift.setEntities([configuredEntity], forConfigurationName: "Unexpected")

  #expect(throws: CoreDataTrackerModelAuditError.schemaMismatch) {
    try CoreDataTrackerModelAudit.audit(configurationDrift)
  }
}

@Test func sqliteStoreMaterializesExactIndexesAndReportsDestinationQueryPlans() throws {
  let directory = FileManager.default.temporaryDirectory.appending(
    path: "DownTimedTrackerModelContractTests-\(UUID().uuidString)",
    directoryHint: .isDirectory
  )
  try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: directory) }
  let storeURL = directory.appending(path: "tracker.sqlite")

  let stack = try CoreDataStoreStack.open(
    model: CoreDataTrackerModelAudit.loadCheckedInModel(),
    url: storeURL,
    readOnly: false
  )
  try stack.close()

  let database = try SQLiteInspectionDatabase(url: storeURL)
  let expectedIndexes: [String: [PhysicalIndexElement]] = [
    "Z_LibraryItem_UNIQUE_id": [.ascending("ZID")],
    "Z_LibraryItem_byLibraryVisibilityAndRecency": [
      .ascending("ZLIBRARYVISIBILITYRAWVALUE"),
      .descending("ZUPDATEDAT"),
      .descending("ZID"),
    ],
    "Z_TrackingSession_UNIQUE_id": [.ascending("ZID")],
    "Z_TrackingSession_byTrackingItemAndRecency": [
      .ascending("ZITEMID"),
      .ascending("ZSTATERAWVALUE"),
      .descending("ZCREATEDAT"),
      .descending("ZID"),
    ],
    "Z_TrackingSession_byTrackingStateAndRecency": [
      .ascending("ZSTATERAWVALUE"),
      .descending("ZCREATEDAT"),
      .descending("ZID"),
    ],
    "Z_LogEvent_UNIQUE_id": [.ascending("ZID")],
    "Z_LogEvent_byInstantLogOccurrence": [
      .ascending("ZOCCURRENCEKINDRAWVALUE"),
      .descending("ZOCCURREDAT"),
      .descending("ZRECORDEDAT"),
      .descending("ZID"),
    ],
    "Z_LogEvent_byLocalDateLogOccurrence": [
      .ascending("ZOCCURRENCEKINDRAWVALUE"),
      .descending("ZLOCALDATEYEAR"),
      .descending("ZLOCALDATEMONTH"),
      .descending("ZLOCALDATEDAY"),
      .descending("ZRECORDEDAT"),
      .descending("ZID"),
    ],
    "Z_LogEvent_byLogItem": [.ascending("ZITEMID")],
    "Z_TrackerOperation_UNIQUE_id": [.ascending("ZID")],
    "Z_TrackerOperation_byOperationKindAndRecordedAt": [
      .ascending("ZKIND"),
      .descending("ZRECORDEDAT"),
      .descending("ZID"),
    ],
    "Z_SessionLifecycleEvent_UNIQUE_id": [.ascending("ZID")],
    "Z_SessionLifecycleEvent_byLifecycleSessionAndRevision": [
      .ascending("ZSESSIONID"),
      .ascending("ZRESULTINGLIFECYCLEREVISION"),
      .ascending("ZRECORDEDAT"),
      .ascending("ZID"),
    ],
  ]

  let sqliteMasterRows = try database.rows(
    "SELECT name, sql FROM sqlite_master WHERE type = 'index' ORDER BY name"
  )
  let physicalIndexNames = Set(sqliteMasterRows.compactMap { $0.first ?? nil })
  #expect(physicalIndexNames == Set(expectedIndexes.keys))
  for row in sqliteMasterRows {
    #expect(row.count == 2)
    #expect(row[1]?.hasPrefix("CREATE ") == true)
  }

  for (indexName, expectedElements) in expectedIndexes {
    let rows = try database.rows("PRAGMA index_xinfo('\(indexName)')")
    let actualElements = try rows.compactMap { row -> PhysicalIndexElement? in
      guard row.count == 6 else {
        throw SQLiteInspectionError.unexpectedResult
      }
      guard row[5] == "1" else {
        return nil
      }
      return PhysicalIndexElement(
        name: try #require(row[2]),
        isDescending: row[3] == "1",
        collation: try #require(row[4])
      )
    }
    #expect(actualElements == expectedElements)
  }

  let representativePlans: [(query: String, index: String, usesTemporarySort: Bool)] = [
    (
      "SELECT * FROM ZLIBRARYITEM WHERE ZLIBRARYVISIBILITYRAWVALUE = 'active' "
        + "ORDER BY ZUPDATEDAT DESC, ZID DESC LIMIT 500",
      "Z_LibraryItem_byLibraryVisibilityAndRecency",
      false
    ),
    (
      "SELECT * FROM ZTRACKINGSESSION WHERE ZSTATERAWVALUE IN ('active','paused') "
        + "ORDER BY ZCREATEDAT DESC, ZID DESC LIMIT 500",
      "Z_TrackingSession_byTrackingStateAndRecency",
      true
    ),
    (
      "SELECT * FROM ZLOGEVENT WHERE ZOCCURRENCEKINDRAWVALUE = 'instant' "
        + "ORDER BY ZOCCURREDAT DESC, ZRECORDEDAT DESC, ZID DESC LIMIT 500",
      "Z_LogEvent_byInstantLogOccurrence",
      false
    ),
    (
      "SELECT * FROM ZLOGEVENT WHERE ZOCCURRENCEKINDRAWVALUE = 'localDate' "
        + "ORDER BY ZLOCALDATEYEAR DESC, ZLOCALDATEMONTH DESC, ZLOCALDATEDAY DESC, "
        + "ZRECORDEDAT DESC, ZID DESC LIMIT 500",
      "Z_LogEvent_byLocalDateLogOccurrence",
      false
    ),
    (
      "SELECT * FROM ZTRACKINGSESSION WHERE ZITEMID = x'00000000000000000000000000000000' "
        + "AND ZSTATERAWVALUE IN ('active','paused') "
        + "ORDER BY ZCREATEDAT DESC, ZID DESC LIMIT 2",
      "Z_TrackingSession_byTrackingItemAndRecency",
      true
    ),
    (
      "SELECT * FROM ZLOGEVENT WHERE ZITEMID = x'00000000000000000000000000000000'",
      "Z_LogEvent_byLogItem",
      false
    ),
  ]

  for plan in representativePlans {
    let details = try database.queryPlanDetails(plan.query)
    #expect(details.contains { $0.contains(plan.index) })
    #expect(
      details.contains { $0.contains("USE TEMP B-TREE FOR ORDER BY") }
        == plan.usesTemporarySort
    )
    if plan.usesTemporarySort {
      #expect(details.contains { $0.hasPrefix("SEARCH ") })
    }
  }

  let stableIDPlans: [(String, String)] = [
    ("ZLIBRARYITEM", "Z_LibraryItem_UNIQUE_id"),
    ("ZTRACKINGSESSION", "Z_TrackingSession_UNIQUE_id"),
    ("ZLOGEVENT", "Z_LogEvent_UNIQUE_id"),
  ]
  for (table, expectedIndex) in stableIDPlans {
    let details = try database.queryPlanDetails(
      "SELECT * FROM \(table) WHERE ZID = x'00000000000000000000000000000000'"
    )
    #expect(details.contains { $0.contains(expectedIndex) })
  }
}

private struct ExpectedEntityShape {
  let managedObjectClassName: String
  let isAbstract: Bool
  let superentityName: String?
  let attributes: [String: ExpectedAttribute]
}

private struct ExpectedAttribute {
  let type: NSAttributeType
  let isOptional: Bool
  let defaultValue: ExpectedDefault

  static func required(_ type: NSAttributeType) -> Self {
    Self(type: type, isOptional: false, defaultValue: .none)
  }

  static func optional(_ type: NSAttributeType) -> Self {
    Self(type: type, isOptional: true, defaultValue: .none)
  }

  static func string(default value: String) -> Self {
    Self(type: .stringAttributeType, isOptional: false, defaultValue: .string(value))
  }

  static func integer64(default value: Int64) -> Self {
    Self(type: .integer64AttributeType, isOptional: false, defaultValue: .integer64(value))
  }
}

private struct PhysicalIndexElement: Equatable {
  let name: String
  let isDescending: Bool
  let collation: String

  static func ascending(_ name: String) -> Self {
    Self(name: name, isDescending: false, collation: "BINARY")
  }

  static func descending(_ name: String) -> Self {
    Self(name: name, isDescending: true, collation: "BINARY")
  }
}

private enum SQLiteInspectionError: Error {
  case openFailed
  case prepareFailed
  case stepFailed
  case unexpectedResult
}

private final class SQLiteInspectionDatabase {
  private var handle: OpaquePointer?

  init(url: URL) throws {
    guard
      sqlite3_open_v2(url.path, &handle, SQLITE_OPEN_READONLY | SQLITE_OPEN_FULLMUTEX, nil)
        == SQLITE_OK,
      handle != nil
    else {
      if let handle {
        sqlite3_close_v2(handle)
      }
      throw SQLiteInspectionError.openFailed
    }
  }

  deinit {
    if let handle {
      sqlite3_close_v2(handle)
    }
  }

  func queryPlanDetails(_ query: String) throws -> [String] {
    try rows("EXPLAIN QUERY PLAN \(query)").map { row in
      guard row.count == 4, let detail = row[3] else {
        throw SQLiteInspectionError.unexpectedResult
      }
      return detail
    }
  }

  func rows(_ sql: String) throws -> [[String?]] {
    var statement: OpaquePointer?
    guard sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK,
      let statement
    else {
      throw SQLiteInspectionError.prepareFailed
    }
    defer { sqlite3_finalize(statement) }

    var result: [[String?]] = []
    while true {
      switch sqlite3_step(statement) {
      case SQLITE_ROW:
        result.append(
          (0..<sqlite3_column_count(statement)).map { column in
            guard sqlite3_column_type(statement, column) != SQLITE_NULL,
              let text = sqlite3_column_text(statement, column)
            else {
              return nil
            }
            return String(cString: text)
          }
        )
      case SQLITE_DONE:
        return result
      default:
        throw SQLiteInspectionError.stepFailed
      }
    }
  }
}

private enum ExpectedDefault {
  case none
  case string(String)
  case integer64(Int64)

  func matches(_ value: Any?) -> Bool {
    switch self {
    case .none:
      value == nil
    case .string(let expected):
      value as? String == expected
    case .integer64(let expected):
      (value as? NSNumber)?.int64Value == expected
    }
  }
}

private struct ExpectedIndexElement: Equatable {
  let propertyName: String?
  let isAscending: Bool
  let collationType: NSFetchIndexElementType

  static func ascending(_ propertyName: String) -> Self {
    Self(propertyName: propertyName, isAscending: true, collationType: .binary)
  }

  static func descending(_ propertyName: String) -> Self {
    Self(propertyName: propertyName, isAscending: false, collationType: .binary)
  }

  init(_ element: NSFetchIndexElementDescription) {
    propertyName = element.propertyName
    isAscending = element.isAscending
    collationType = element.collationType
  }

  private init(
    propertyName: String?,
    isAscending: Bool,
    collationType: NSFetchIndexElementType
  ) {
    self.propertyName = propertyName
    self.isAscending = isAscending
    self.collationType = collationType
  }
}

private struct MutableIndexContract {
  struct Element {
    let propertyName: String
    let isAscending: Bool
    let collationType: NSFetchIndexElementType
  }

  let name: String
  let elements: [Element]
  let partialIndexPredicate: NSPredicate?
}

private func appendPropertyPreservingIndexes(
  _ property: NSPropertyDescription,
  to entity: NSEntityDescription
) throws {
  let indexContracts = try capturedIndexContracts(entity)
  entity.properties.append(property)
  try restoreIndexes(indexContracts, to: entity)
}

private func capturedIndexContracts(
  _ entity: NSEntityDescription
) throws -> [MutableIndexContract] {
  try entity.indexes.map { index in
    MutableIndexContract(
      name: index.name,
      elements: try index.elements.map { element in
        MutableIndexContract.Element(
          propertyName: try #require(element.propertyName),
          isAscending: element.isAscending,
          collationType: element.collationType
        )
      },
      partialIndexPredicate: index.partialIndexPredicate
    )
  }
}

private func restoreIndexes(
  _ indexContracts: [MutableIndexContract],
  to entity: NSEntityDescription
) throws {
  entity.indexes = try indexContracts.map { contract in
    let index = NSFetchIndexDescription(
      name: contract.name,
      elements: try contract.elements.map { element in
        let indexElement = NSFetchIndexElementDescription(
          property: try #require(entity.propertiesByName[element.propertyName]),
          collationType: element.collationType
        )
        indexElement.isAscending = element.isAscending
        return indexElement
      }
    )
    index.partialIndexPredicate = contract.partialIndexPredicate
    return index
  }
}

private func canonicalUniquenessConstraints(_ entity: NSEntityDescription) -> [[String]] {
  entity.uniquenessConstraints.map { constraint in
    constraint.compactMap { element in
      if let property = element as? NSPropertyDescription {
        return property.name
      }
      return element as? String
    }
  }
}

private func uncheckedCheckedInModel() throws -> NSManagedObjectModel {
  let url = try CoreDataTrackerModelAudit.checkedInModelURL()
  return try #require(NSManagedObjectModel(contentsOf: url))
}

private func copiedModel(_ source: NSManagedObjectModel) throws -> NSManagedObjectModel {
  try #require(source.copy() as? NSManagedObjectModel)
}
