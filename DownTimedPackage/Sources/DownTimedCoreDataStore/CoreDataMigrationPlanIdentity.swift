import Foundation

struct CoreDataSchemaIdentity: Codable, Equatable, Sendable {
  let modelName: String
  let versionIdentifier: String
  let versionChecksum: String

  init(
    modelName: String,
    versionIdentifier: String,
    versionChecksum: String
  ) {
    self.modelName = modelName
    self.versionIdentifier = versionIdentifier
    self.versionChecksum = versionChecksum
  }

  var isWellFormed: Bool {
    !modelName.isEmpty
      && !versionIdentifier.isEmpty
      && Data(base64Encoded: versionChecksum)?.count == 32
  }
}

struct CoreDataMappingResourceIdentity: Codable, Equatable, Sendable {
  let name: String
  let fileExtension: String
  let sha256: String

  var isWellFormed: Bool {
    !name.isEmpty
      && !fileExtension.isEmpty
      && sha256.count == 64
      && sha256.allSatisfy { $0.isHexDigit && !$0.isUppercase }
  }
}

struct CoreDataMigrationPlanIdentity: Codable, Equatable, Sendable {
  let identifier: String
  let sourceSchema: CoreDataSchemaIdentity
  let destinationSchema: CoreDataSchemaIdentity
  let mappingResource: CoreDataMappingResourceIdentity
  let auditVersion: String

  var isWellFormed: Bool {
    !identifier.isEmpty
      && sourceSchema.isWellFormed
      && destinationSchema.isWellFormed
      && sourceSchema != destinationSchema
      && mappingResource.isWellFormed
      && !auditVersion.isEmpty
  }
}
