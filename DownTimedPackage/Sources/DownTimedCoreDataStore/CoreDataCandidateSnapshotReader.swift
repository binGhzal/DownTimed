import CoreData
import CoreFoundation
import CryptoKit
import Foundation

enum CoreDataCandidateSnapshotValueType: UInt8, Equatable, Sendable {
  case uuid = 1
  case string = 2
  case integer64 = 3
  case double = 4
  case date = 5
  case data = 6
}

enum CoreDataCandidateSnapshotMalformedRowReason: Equatable, Sendable {
  case missingRequiredValue
  case nonFiniteValue
}

enum CoreDataCandidateSnapshotError: Error, Equatable, Sendable {
  case invalidPageSize
  case snapshotClosed
  case metadataReadFailed
  case unsupportedModel
  case unsupportedEntity(String)
  case unsupportedAttribute(entityName: String, attributeName: String)
  case fetchFailed(entityName: String)
  case inconsistentEntityCount(entityName: String, expected: Int, actual: Int)
  case malformedRow(
    entityName: String,
    attributeName: String,
    reason: CoreDataCandidateSnapshotMalformedRowReason
  )
  case unsupportedRowValue(
    entityName: String,
    attributeName: String,
    expected: CoreDataCandidateSnapshotValueType
  )
}

struct CoreDataCandidateSnapshot: Equatable, Sendable {
  let namespace: String
  let modelIdentity: String
  let modelChecksum: String
  let entityCountsByName: [String: Int]
  let digest: Data
}

struct CoreDataCandidateSnapshotPage: Equatable, Sendable {
  let entityName: String
  let offset: Int
  let rowCount: Int
}

/// Produces comparison evidence for the checked-in V2 Core Data candidate.
///
/// This digest is deliberately not an export, archive, or backup format. It is
/// a versioned diagnostic observation of one pinned query generation.
struct CoreDataCandidateSnapshotReader: Sendable {
  static let namespace =
    "app.bizarre.downtimed.core-data-candidate-snapshot.v1"

  let pageSize: Int
  private let pageDidRead: @Sendable (CoreDataCandidateSnapshotPage) -> Void

  init(
    pageSize: Int = 128,
    pageDidRead: @escaping @Sendable (CoreDataCandidateSnapshotPage) -> Void = { _ in }
  ) throws(CoreDataCandidateSnapshotError) {
    guard pageSize > 0 else { throw .invalidPageSize }
    self.pageSize = pageSize
    self.pageDidRead = pageDidRead
  }

  func read(
    snapshot: CoreDataQueryGenerationSnapshot
  ) throws(CoreDataCandidateSnapshotError) -> CoreDataCandidateSnapshot {
    let metadata = try readMetadata(snapshot: snapshot)
    var stream = CoreDataCandidateSnapshotDigestStream()
    stream.appendLengthPrefixed(Data(Self.namespace.utf8))
    stream.appendLengthPrefixed(Data(metadata.identity.utf8))
    stream.appendLengthPrefixed(Data(metadata.checksum.utf8))
    stream.appendUInt64(UInt64(Self.entitySchemas.count))

    var counts: [String: Int] = [:]
    for schema in Self.entitySchemas {
      let expectedCount = try count(
        entityName: schema.name,
        snapshot: snapshot
      )
      counts[schema.name] = expectedCount
      stream.appendLengthPrefixed(Data(schema.name.utf8))
      stream.appendUInt64(UInt64(expectedCount))

      var offset = 0
      while offset < expectedCount {
        let page = try fetchPage(
          schema: schema,
          offset: offset,
          snapshot: snapshot
        )
        guard !page.data.isEmpty, page.rowCount > 0 else {
          throw .inconsistentEntityCount(
            entityName: schema.name,
            expected: expectedCount,
            actual: offset
          )
        }
        stream.append(page.data)
        pageDidRead(
          CoreDataCandidateSnapshotPage(
            entityName: schema.name,
            offset: offset,
            rowCount: page.rowCount
          )
        )
        offset += page.rowCount
      }
      guard offset == expectedCount else {
        throw .inconsistentEntityCount(
          entityName: schema.name,
          expected: expectedCount,
          actual: offset
        )
      }
    }

    return CoreDataCandidateSnapshot(
      namespace: Self.namespace,
      modelIdentity: metadata.identity,
      modelChecksum: metadata.checksum,
      entityCountsByName: counts,
      digest: stream.finalize()
    )
  }

  static func encodeDiagnosticRow(
    entityName: String,
    values: NSDictionary
  ) throws(CoreDataCandidateSnapshotError) -> Data {
    guard let schema = entitySchemas.first(where: { $0.name == entityName }) else {
      throw .unsupportedEntity(entityName)
    }
    return try encodeRow(values, schema: schema)
  }

  private func readMetadata(
    snapshot: CoreDataQueryGenerationSnapshot
  ) throws(CoreDataCandidateSnapshotError) -> ModelMetadata {
    do {
      return try snapshot.perform { context in
        guard let model = context.persistentStoreCoordinator?.managedObjectModel else {
          throw CoreDataCandidateSnapshotError.metadataReadFailed
        }
        do {
          try CoreDataTrackerModelAudit.audit(model, version: .v2)
        } catch {
          throw CoreDataCandidateSnapshotError.unsupportedModel
        }
        guard Self.modelMatchesSnapshotSchema(model) else {
          throw CoreDataCandidateSnapshotError.unsupportedModel
        }
        let identities = model.versionIdentifiers.compactMap { $0.base as? String }.sorted()
        guard identities == [CoreDataTrackerModelVersion.v2.rawValue] else {
          throw CoreDataCandidateSnapshotError.unsupportedModel
        }
        return ModelMetadata(
          identity: identities[0],
          checksum: model.versionChecksum
        )
      }
    } catch let error as CoreDataCandidateSnapshotError {
      throw error
    } catch CoreDataQueryGenerationError.snapshotClosed {
      throw .snapshotClosed
    } catch {
      throw .metadataReadFailed
    }
  }

  private func count(
    entityName: String,
    snapshot: CoreDataQueryGenerationSnapshot
  ) throws(CoreDataCandidateSnapshotError) -> Int {
    do {
      return try snapshot.perform { context in
        let request = NSFetchRequest<NSFetchRequestResult>(entityName: entityName)
        request.includesPendingChanges = false
        return try context.count(for: request)
      }
    } catch let error as CoreDataCandidateSnapshotError {
      throw error
    } catch CoreDataQueryGenerationError.snapshotClosed {
      throw .snapshotClosed
    } catch {
      throw .fetchFailed(entityName: entityName)
    }
  }

  private func fetchPage(
    schema: EntitySchema,
    offset: Int,
    snapshot: CoreDataQueryGenerationSnapshot
  ) throws(CoreDataCandidateSnapshotError) -> EncodedPage {
    let pageSize = pageSize
    do {
      return try snapshot.perform { context in
        let request = NSFetchRequest<NSDictionary>(entityName: schema.name)
        request.resultType = .dictionaryResultType
        request.propertiesToFetch = schema.attributes.map(\.name)
        request.sortDescriptors = [NSSortDescriptor(key: "id", ascending: true)]
        request.fetchOffset = offset
        request.fetchLimit = pageSize
        request.includesPendingChanges = false

        let rows = try context.fetch(request)
        var data = Data()
        for row in rows {
          data.appendLengthPrefixed(try Self.encodeRow(row, schema: schema))
        }
        return EncodedPage(data: data, rowCount: rows.count)
      }
    } catch let error as CoreDataCandidateSnapshotError {
      throw error
    } catch CoreDataQueryGenerationError.snapshotClosed {
      throw .snapshotClosed
    } catch {
      throw .fetchFailed(entityName: schema.name)
    }
  }

  private static func modelMatchesSnapshotSchema(_ model: NSManagedObjectModel) -> Bool {
    let expectedEntityNames = Set(entitySchemas.map(\.name))
    guard Set(model.entitiesByName.keys) == expectedEntityNames else { return false }

    for schema in entitySchemas {
      guard let entity = model.entitiesByName[schema.name],
        Set(entity.attributesByName.keys) == Set(schema.attributes.map(\.name))
      else {
        return false
      }
      for attribute in schema.attributes {
        guard let modelAttribute = entity.attributesByName[attribute.name],
          modelAttribute.attributeType == attribute.type.coreDataType,
          modelAttribute.isOptional == attribute.isOptional
        else {
          return false
        }
      }
    }
    return true
  }

  private static func encodeRow(
    _ values: NSDictionary,
    schema: EntitySchema
  ) throws(CoreDataCandidateSnapshotError) -> Data {
    let supportedNames = Set(schema.attributes.map(\.name))
    for key in values.allKeys {
      guard let name = key as? String, supportedNames.contains(name) else {
        throw .unsupportedAttribute(
          entityName: schema.name,
          attributeName: String(describing: key)
        )
      }
    }

    var encoded = Data()
    for attribute in schema.attributes {
      encoded.appendLengthPrefixed(Data(attribute.name.utf8))
      encoded.append(attribute.type.rawValue)
      encoded.append(attribute.isOptional ? 1 : 0)

      guard let rawValue = values[attribute.name], !(rawValue is NSNull) else {
        guard attribute.isOptional else {
          throw .malformedRow(
            entityName: schema.name,
            attributeName: attribute.name,
            reason: .missingRequiredValue
          )
        }
        encoded.append(0)
        continue
      }

      encoded.append(1)
      encoded.appendLengthPrefixed(
        try encodedValue(
          rawValue,
          entityName: schema.name,
          attribute: attribute
        )
      )
    }
    return encoded
  }

  private static func encodedValue(
    _ value: Any,
    entityName: String,
    attribute: AttributeSchema
  ) throws(CoreDataCandidateSnapshotError) -> Data {
    switch attribute.type {
    case .uuid:
      let uuid: UUID
      if let value = value as? UUID {
        uuid = value
      } else if let value = value as? NSUUID {
        uuid = value as UUID
      } else {
        throw unsupportedValue(entityName: entityName, attribute: attribute)
      }
      var bytes = uuid.uuid
      return withUnsafeBytes(of: &bytes) { Data($0) }

    case .string:
      guard let value = value as? String else {
        throw unsupportedValue(entityName: entityName, attribute: attribute)
      }
      return Data(value.utf8)

    case .integer64:
      guard let number = value as? NSNumber,
        CFGetTypeID(number) != CFBooleanGetTypeID()
      else {
        throw unsupportedValue(entityName: entityName, attribute: attribute)
      }
      let integer = number.int64Value
      guard number.decimalValue == Decimal(integer) else {
        throw unsupportedValue(entityName: entityName, attribute: attribute)
      }
      return Data.bigEndianUInt64(UInt64(bitPattern: integer))

    case .double:
      guard let number = value as? NSNumber,
        CFGetTypeID(number) != CFBooleanGetTypeID()
      else {
        throw unsupportedValue(entityName: entityName, attribute: attribute)
      }
      let double = number.doubleValue
      guard double.isFinite else {
        throw .malformedRow(
          entityName: entityName,
          attributeName: attribute.name,
          reason: .nonFiniteValue
        )
      }
      return Data.bigEndianUInt64(double.bitPattern)

    case .date:
      guard let date = value as? Date else {
        throw unsupportedValue(entityName: entityName, attribute: attribute)
      }
      let interval = date.timeIntervalSinceReferenceDate
      guard interval.isFinite else {
        throw .malformedRow(
          entityName: entityName,
          attributeName: attribute.name,
          reason: .nonFiniteValue
        )
      }
      return Data.bigEndianUInt64(interval.bitPattern)

    case .data:
      guard let data = value as? Data else {
        throw unsupportedValue(entityName: entityName, attribute: attribute)
      }
      return data
    }
  }

  private static func unsupportedValue(
    entityName: String,
    attribute: AttributeSchema
  ) -> CoreDataCandidateSnapshotError {
    .unsupportedRowValue(
      entityName: entityName,
      attributeName: attribute.name,
      expected: attribute.type
    )
  }

  private static let entitySchemas: [EntitySchema] = [
    EntitySchema(
      name: "LibraryItem",
      attributes: [
        .required("id", .uuid),
        .required("assetName", .string),
        .required("createdAt", .date),
        .required("detail", .string),
        .required("kindRawValue", .string),
        .required("libraryVisibilityRawValue", .string),
        .optional("progressFraction", .double),
        .required("subtitle", .string),
        .required("title", .string),
        .required("trackingLifecycleRevision", .integer64),
        .required("updatedAt", .date),
      ]
    ),
    EntitySchema(
      name: "TrackingSession",
      attributes: [
        .required("id", .uuid),
        .required("createdAt", .date),
        .required("itemID", .uuid),
        .required("lifecycleRevision", .integer64),
        .required("modeRawValue", .string),
        .required("progressProjectionDigest", .data),
        .required("progressProjectionRevision", .integer64),
        .required("startDate", .date),
        .required("stateRawValue", .string),
        .required("updatedAt", .date),
      ]
    ),
    EntitySchema(
      name: "LogEvent",
      attributes: [
        .required("id", .uuid),
        .required("assetName", .string),
        .required("eventDescription", .string),
        .required("itemID", .uuid),
        .required("kindRawValue", .string),
        .optional("localDateDay", .integer64),
        .optional("localDateMonth", .integer64),
        .optional("localDateYear", .integer64),
        .optional("occurredAt", .date),
        .required("occurrenceKindRawValue", .string),
        .required("recordedAt", .date),
        .optional("selectedTimeZoneID", .string),
        .required("sourceRawValue", .string),
        .required("title", .string),
      ]
    ),
    EntitySchema(
      name: "TrackerOperation",
      attributes: [
        .required("id", .uuid),
        .required("commandPayload", .data),
        .required("commandPayloadVersion", .integer64),
        .required("kind", .string),
        .required("outcomePayload", .data),
        .required("outcomePayloadVersion", .integer64),
        .required("recordedAt", .date),
      ]
    ),
    EntitySchema(
      name: "SessionLifecycleEvent",
      attributes: [
        .required("id", .uuid),
        .optional("baseLifecycleRevision", .integer64),
        .optional("fromStateRawValue", .string),
        .required("itemID", .uuid),
        .required("kindRawValue", .string),
        .required("occurredAt", .date),
        .required("progressProjectionDigest", .data),
        .required("progressProjectionRevision", .integer64),
        .required("recordedAt", .date),
        .required("resultingLifecycleRevision", .integer64),
        .required("sessionID", .uuid),
        .required("sourceRawValue", .string),
        .required("toStateRawValue", .string),
      ]
    ),
  ]
}

private struct ModelMetadata: Sendable {
  let identity: String
  let checksum: String
}

private struct EncodedPage: Sendable {
  let data: Data
  let rowCount: Int
}

private struct EntitySchema: Sendable {
  let name: String
  let attributes: [AttributeSchema]
}

private struct AttributeSchema: Sendable {
  let name: String
  let type: CoreDataCandidateSnapshotValueType
  let isOptional: Bool

  static func required(
    _ name: String,
    _ type: CoreDataCandidateSnapshotValueType
  ) -> Self {
    Self(name: name, type: type, isOptional: false)
  }

  static func optional(
    _ name: String,
    _ type: CoreDataCandidateSnapshotValueType
  ) -> Self {
    Self(name: name, type: type, isOptional: true)
  }
}

extension CoreDataCandidateSnapshotValueType {
  fileprivate var coreDataType: NSAttributeType {
    switch self {
    case .uuid: .UUIDAttributeType
    case .string: .stringAttributeType
    case .integer64: .integer64AttributeType
    case .double: .doubleAttributeType
    case .date: .dateAttributeType
    case .data: .binaryDataAttributeType
    }
  }
}

private struct CoreDataCandidateSnapshotDigestStream {
  private var hasher = SHA256()

  mutating func append(_ data: Data) {
    hasher.update(data: data)
  }

  mutating func appendUInt64(_ value: UInt64) {
    append(Data.bigEndianUInt64(value))
  }

  mutating func appendLengthPrefixed(_ data: Data) {
    appendUInt64(UInt64(data.count))
    append(data)
  }

  mutating func finalize() -> Data {
    Data(hasher.finalize())
  }
}

extension Data {
  fileprivate static func bigEndianUInt64(_ value: UInt64) -> Data {
    var value = value.bigEndian
    return Swift.withUnsafeBytes(of: &value) { Data($0) }
  }

  fileprivate mutating func appendLengthPrefixed(_ data: Data) {
    append(Self.bigEndianUInt64(UInt64(data.count)))
    append(data)
  }
}
