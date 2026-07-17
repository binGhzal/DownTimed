import CoreData
import Foundation

enum CoreDataTrackerModelAuditError: Error, Equatable, Sendable {
  case resourceMissing
  case unableToLoad
  case schemaMismatch
}

enum CoreDataTrackerModelVersion: String, CaseIterable, Sendable {
  case v1 = "DownTimedTrackerV1"
  case v2 = "DownTimedTrackerV2"

  fileprivate var compiledModelName: String { rawValue }
}

enum CoreDataTrackerModelAudit {
  private static let modelName = "DownTimedTracker"

  static func checkedInModelURL() throws(CoreDataTrackerModelAuditError) -> URL {
    if let versionedModel = Bundle.module.url(forResource: modelName, withExtension: "momd") {
      return versionedModel
    }
    if let model = Bundle.module.url(forResource: modelName, withExtension: "mom") {
      return model
    }
    throw .resourceMissing
  }

  static func loadCheckedInModel() throws(CoreDataTrackerModelAuditError) -> NSManagedObjectModel {
    let url = try checkedInModelURL()
    guard let model = NSManagedObjectModel(contentsOf: url) else {
      throw .unableToLoad
    }
    try audit(model, version: .v2)
    return model
  }

  static func loadCheckedInModel(
    version: CoreDataTrackerModelVersion
  ) throws(CoreDataTrackerModelAuditError) -> NSManagedObjectModel {
    let containerURL = try checkedInModelURL()
    guard containerURL.pathExtension == "momd" else {
      throw .resourceMissing
    }
    let url = containerURL.appending(path: "\(version.compiledModelName).mom")
    guard let model = NSManagedObjectModel(contentsOf: url) else {
      throw .unableToLoad
    }
    try audit(model, version: version)
    return model
  }

  static func audit(_ model: NSManagedObjectModel) throws(CoreDataTrackerModelAuditError) {
    try audit(model, version: .v2)
  }

  static func audit(
    _ model: NSManagedObjectModel,
    version: CoreDataTrackerModelVersion
  ) throws(CoreDataTrackerModelAuditError) {
    let expectedContract =
      switch version {
      case .v1: expectedV1Contract
      case .v2: expectedV2Contract
      }
    guard model.versionIdentifiers == [version.rawValue],
      canonicalContract(model) == expectedContract
    else {
      throw .schemaMismatch
    }
  }

  private static let expectedV2Contract = ModelContract(
    configurations: [
      "PF_DEFAULT_CONFIGURATION_NAME": [
        "LibraryItem", "LogEvent", "SessionLifecycleEvent", "TrackerOperation",
        "TrackingSession",
      ]
    ],
    entities: [
      "LibraryItem": EntityContract(
        managedObjectClassName: "NSManagedObject",
        isAbstract: false,
        superentityName: nil,
        subentityNames: [],
        properties: [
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
        ],
        uniquenessConstraints: [["id"]],
        indexes: [
          IndexContract(
            name: "byLibraryVisibilityAndRecency",
            elements: [
              .ascending("libraryVisibilityRawValue"),
              .descending("updatedAt"),
              .descending("id"),
            ]
          )
        ]
      ),
      "TrackingSession": EntityContract(
        managedObjectClassName: "NSManagedObject",
        isAbstract: false,
        superentityName: nil,
        subentityNames: [],
        properties: [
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
        ],
        uniquenessConstraints: [["id"]],
        indexes: [
          IndexContract(
            name: "byTrackingItemAndRecency",
            elements: [
              .ascending("itemID"),
              .ascending("stateRawValue"),
              .descending("createdAt"),
              .descending("id"),
            ]
          ),
          IndexContract(
            name: "byTrackingStateAndRecency",
            elements: [
              .ascending("stateRawValue"),
              .descending("createdAt"),
              .descending("id"),
            ]
          ),
        ]
      ),
      "LogEvent": EntityContract(
        managedObjectClassName: "NSManagedObject",
        isAbstract: false,
        superentityName: nil,
        subentityNames: [],
        properties: [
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
        ],
        uniquenessConstraints: [["id"]],
        indexes: [
          IndexContract(
            name: "byInstantLogOccurrence",
            elements: [
              .ascending("occurrenceKindRawValue"),
              .descending("occurredAt"),
              .descending("recordedAt"),
              .descending("id"),
            ]
          ),
          IndexContract(
            name: "byLocalDateLogOccurrence",
            elements: [
              .ascending("occurrenceKindRawValue"),
              .descending("localDateYear"),
              .descending("localDateMonth"),
              .descending("localDateDay"),
              .descending("recordedAt"),
              .descending("id"),
            ]
          ),
          IndexContract(
            name: "byLogItem",
            elements: [.ascending("itemID")]
          ),
        ]
      ),
      "TrackerOperation": EntityContract(
        managedObjectClassName: "NSManagedObject",
        isAbstract: false,
        superentityName: nil,
        subentityNames: [],
        properties: [
          "commandPayload": .required(.binaryDataAttributeType),
          "commandPayloadVersion": .integer64(default: 1),
          "id": .required(.UUIDAttributeType),
          "kind": .required(.stringAttributeType),
          "outcomePayload": .required(.binaryDataAttributeType),
          "outcomePayloadVersion": .integer64(default: 1),
          "recordedAt": .required(.dateAttributeType),
        ],
        uniquenessConstraints: [["id"]],
        indexes: [
          IndexContract(
            name: "byOperationKindAndRecordedAt",
            elements: [
              .ascending("kind"),
              .descending("recordedAt"),
              .descending("id"),
            ]
          )
        ]
      ),
      "SessionLifecycleEvent": EntityContract(
        managedObjectClassName: "NSManagedObject",
        isAbstract: false,
        superentityName: nil,
        subentityNames: [],
        properties: [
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
        ],
        uniquenessConstraints: [["id"]],
        indexes: [
          IndexContract(
            name: "byLifecycleSessionAndRevision",
            elements: [
              .ascending("sessionID"),
              .ascending("resultingLifecycleRevision"),
              .ascending("recordedAt"),
              .ascending("id"),
            ]
          )
        ]
      ),
    ]
  )

  private static let expectedV1Contract = ModelContract(
    configurations: [
      "PF_DEFAULT_CONFIGURATION_NAME": [
        "LibraryItem", "LogEvent", "TrackerOperation", "TrackingSession",
      ]
    ],
    entities: [
      "LibraryItem": EntityContract(
        managedObjectClassName: "NSManagedObject",
        isAbstract: false,
        superentityName: nil,
        subentityNames: [],
        properties: [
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
        ],
        uniquenessConstraints: [["id"]],
        indexes: [
          IndexContract(
            name: "byLibraryVisibilityAndRecency",
            elements: [
              .ascending("libraryVisibilityRawValue"),
              .descending("updatedAt"),
              .descending("id"),
            ]
          )
        ]
      ),
      "TrackingSession": EntityContract(
        managedObjectClassName: "NSManagedObject",
        isAbstract: false,
        superentityName: nil,
        subentityNames: [],
        properties: [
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
        ],
        uniquenessConstraints: [["id"]],
        indexes: [
          IndexContract(
            name: "byTrackingItemAndRecency",
            elements: [
              .ascending("itemID"),
              .ascending("stateRawValue"),
              .descending("createdAt"),
              .descending("id"),
            ]
          ),
          IndexContract(
            name: "byTrackingStateAndRecency",
            elements: [
              .ascending("stateRawValue"),
              .descending("createdAt"),
              .descending("id"),
            ]
          ),
        ]
      ),
      "LogEvent": EntityContract(
        managedObjectClassName: "NSManagedObject",
        isAbstract: false,
        superentityName: nil,
        subentityNames: [],
        properties: [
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
          "title": .required(.stringAttributeType),
        ],
        uniquenessConstraints: [["id"]],
        indexes: [
          IndexContract(
            name: "byInstantLogOccurrence",
            elements: [
              .ascending("occurrenceKindRawValue"),
              .descending("occurredAt"),
              .descending("recordedAt"),
              .descending("id"),
            ]
          ),
          IndexContract(
            name: "byLocalDateLogOccurrence",
            elements: [
              .ascending("occurrenceKindRawValue"),
              .descending("localDateYear"),
              .descending("localDateMonth"),
              .descending("localDateDay"),
              .descending("recordedAt"),
              .descending("id"),
            ]
          ),
          IndexContract(
            name: "byLogItem",
            elements: [.ascending("itemID")]
          ),
        ]
      ),
      "TrackerOperation": EntityContract(
        managedObjectClassName: "NSManagedObject",
        isAbstract: false,
        superentityName: nil,
        subentityNames: [],
        properties: [
          "commandPayload": .required(.binaryDataAttributeType),
          "commandPayloadVersion": .integer64(default: 1),
          "id": .required(.UUIDAttributeType),
          "kind": .required(.stringAttributeType),
          "outcomePayload": .required(.binaryDataAttributeType),
          "outcomePayloadVersion": .integer64(default: 1),
          "recordedAt": .required(.dateAttributeType),
        ],
        uniquenessConstraints: [["id"]],
        indexes: [
          IndexContract(
            name: "byOperationKindAndRecordedAt",
            elements: [
              .ascending("kind"),
              .descending("recordedAt"),
              .descending("id"),
            ]
          )
        ]
      ),
    ]
  )

  private static func canonicalContract(
    _ model: NSManagedObjectModel
  ) -> ModelContract? {
    var configurations: [String: [String]] = [:]
    if model.configurations.isEmpty {
      let entityNames = model.entities.compactMap(\.name)
      guard entityNames.count == model.entities.count,
        Set(entityNames).count == entityNames.count
      else {
        return nil
      }
      configurations["PF_DEFAULT_CONFIGURATION_NAME"] = entityNames.sorted()
    } else {
      for configurationName in model.configurations {
        guard configurations[configurationName] == nil,
          let entities = model.entities(forConfigurationName: configurationName)
        else {
          return nil
        }
        let entityNames = entities.compactMap(\.name)
        guard entityNames.count == entities.count,
          Set(entityNames).count == entityNames.count
        else {
          return nil
        }
        configurations[configurationName] = entityNames.sorted()
      }
    }

    var entityContracts: [String: EntityContract] = [:]
    for entity in model.entities {
      guard let name = entity.name, entityContracts[name] == nil,
        let managedObjectClassName = entity.managedObjectClassName
      else {
        return nil
      }
      let superentityName: String?
      if let superentity = entity.superentity {
        guard let name = superentity.name else {
          return nil
        }
        superentityName = name
      } else {
        superentityName = nil
      }
      let subentityNames = entity.subentities.compactMap(\.name)
      guard subentityNames.count == entity.subentities.count,
        Set(subentityNames).count == subentityNames.count
      else {
        return nil
      }
      var properties: [String: PropertyContract] = [:]
      for property in entity.properties {
        guard properties[property.name] == nil,
          let propertyContract = PropertyContract(property)
        else {
          return nil
        }
        properties[property.name] = propertyContract
      }
      let uniquenessConstraints = entity.uniquenessConstraints.map { constraint in
        constraint.compactMap { element in
          if let property = element as? NSPropertyDescription {
            return property.name
          }
          return element as? String
        }
      }
      guard uniquenessConstraints.map(\.count) == entity.uniquenessConstraints.map(\.count) else {
        return nil
      }
      entityContracts[name] = EntityContract(
        managedObjectClassName: managedObjectClassName,
        isAbstract: entity.isAbstract,
        superentityName: superentityName,
        subentityNames: subentityNames.sorted(),
        properties: properties,
        uniquenessConstraints: uniquenessConstraints,
        indexes: entity.indexes.map(IndexContract.init).sorted { $0.name < $1.name }
      )
    }
    return ModelContract(
      configurations: configurations,
      entities: entityContracts
    )
  }
}

private struct ModelContract: Equatable {
  let configurations: [String: [String]]
  let entities: [String: EntityContract]
}

private struct EntityContract: Equatable {
  let managedObjectClassName: String
  let isAbstract: Bool
  let superentityName: String?
  let subentityNames: [String]
  let properties: [String: PropertyContract]
  let uniquenessConstraints: [[String]]
  let indexes: [IndexContract]
}

private enum PropertyContract: Equatable {
  case attribute(AttributeContract)

  static func required(_ type: NSAttributeType) -> Self {
    .attribute(.required(type))
  }

  static func optional(_ type: NSAttributeType) -> Self {
    .attribute(.optional(type))
  }

  static func string(default value: String) -> Self {
    .attribute(.string(default: value))
  }

  static func integer64(default value: Int64) -> Self {
    .attribute(.integer64(default: value))
  }

  init?(_ property: NSPropertyDescription) {
    guard let attribute = property as? NSAttributeDescription else {
      return nil
    }
    self = .attribute(AttributeContract(attribute))
  }
}

private struct AttributeContract: Equatable {
  let type: NSAttributeType
  let isOptional: Bool
  let defaultValue: AttributeDefaultContract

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

  init(_ attribute: NSAttributeDescription) {
    type = attribute.attributeType
    isOptional = attribute.isOptional
    defaultValue = AttributeDefaultContract(attribute.defaultValue)
  }

  private init(
    type: NSAttributeType,
    isOptional: Bool,
    defaultValue: AttributeDefaultContract
  ) {
    self.type = type
    self.isOptional = isOptional
    self.defaultValue = defaultValue
  }
}

private enum AttributeDefaultContract: Equatable {
  case none
  case string(String)
  case integer64(Int64)
  case unsupported(String)

  init(_ value: Any?) {
    switch value {
    case nil:
      self = .none
    case let value as String:
      self = .string(value)
    case let value as NSNumber:
      let integerValue = value.int64Value
      if value.decimalValue == Decimal(integerValue) {
        self = .integer64(integerValue)
      } else {
        self = .unsupported("NSNumber:\(value.stringValue)")
      }
    default:
      self = .unsupported(String(reflecting: type(of: value)))
    }
  }
}

private struct IndexContract: Equatable {
  let name: String
  let elements: [IndexElementContract]
  let hasPartialPredicate: Bool

  init(name: String, elements: [IndexElementContract]) {
    self.name = name
    self.elements = elements
    hasPartialPredicate = false
  }

  init(_ index: NSFetchIndexDescription) {
    name = index.name
    elements = index.elements.map(IndexElementContract.init)
    hasPartialPredicate = index.partialIndexPredicate != nil
  }
}

private struct IndexElementContract: Equatable {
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
