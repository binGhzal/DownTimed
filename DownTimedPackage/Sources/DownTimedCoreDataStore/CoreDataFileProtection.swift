import CoreData
import Foundation

enum CoreDataFileProtectionError: Error, Equatable, Sendable {
  case unableToApply
  case verificationFailed
}

enum CoreDataFileProtection {
  static let protectionType = FileProtectionType.completeUntilFirstUserAuthentication

  #if os(iOS) && targetEnvironment(simulator)
    private static let toleratesMissingProtectionReadback = true
  #else
    private static let toleratesMissingProtectionReadback = false
  #endif

  static func persistentStoreOptions(readOnly: Bool) -> [AnyHashable: Any] {
    var options: [AnyHashable: Any] = [
      NSReadOnlyPersistentStoreOption: readOnly
    ]
    #if os(iOS)
      options[NSPersistentStoreFileProtectionKey] = protectionType
    #endif
    return options
  }

  static func createDirectory(
    at url: URL,
    withIntermediateDirectories: Bool
  ) throws(CoreDataFileProtectionError) {
    do {
      try FileManager.default.createDirectory(
        at: url,
        withIntermediateDirectories: withIntermediateDirectories,
        attributes: [.protectionKey: protectionType]
      )
    } catch {
      throw .unableToApply
    }
    try verify(url)
  }

  static func applyAndVerify(
    to url: URL
  ) throws(CoreDataFileProtectionError) {
    do {
      try FileManager.default.setAttributes(
        [.protectionKey: protectionType],
        ofItemAtPath: url.path
      )
    } catch {
      throw .unableToApply
    }
    try verify(url)
  }

  static func verify(
    _ url: URL
  ) throws(CoreDataFileProtectionError) {
    let attributes: [FileAttributeKey: Any]
    do {
      attributes = try FileManager.default.attributesOfItem(atPath: url.path)
    } catch {
      throw .verificationFailed
    }
    try verify(attributes: attributes)
  }

  static func verify(
    attributes: [FileAttributeKey: Any]
  ) throws(CoreDataFileProtectionError) {
    guard let protectionValue = attributes[.protectionKey] else {
      guard toleratesMissingProtectionReadback else {
        throw .verificationFailed
      }
      return
    }
    guard
      let actualProtection = protectionValue as? FileProtectionType,
      actualProtection == protectionType
    else {
      throw .verificationFailed
    }
  }
}
