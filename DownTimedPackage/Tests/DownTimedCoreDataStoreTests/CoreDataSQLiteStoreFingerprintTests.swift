import CoreData
import Darwin
import Foundation
import Testing

@testable import DownTimedCoreDataStore

@Test func captureReadsTheUUIDFromAStableWALStore() throws {
  let fixture = try FingerprintFixture()
  defer { fixture.remove() }
  let storeURL = fixture.directory.appending(path: "Store.sqlite")
  try fixture.createStore(at: storeURL)

  let fingerprint = try CoreDataSQLiteStoreFingerprint.capture(at: storeURL)

  #expect(!fingerprint.storeUUID.isEmpty)
  #expect(fingerprint.members.first?.suffix == "")
}

@Test func copiedSQLiteFamilyRetainsItsDurableFingerprintIdentity() throws {
  let fixture = try FingerprintFixture()
  defer { fixture.remove() }
  let storeURL = fixture.directory.appending(path: "Store.sqlite")
  let copyURL = fixture.directory.appending(path: "Copied.sqlite")
  try fixture.createStore(at: storeURL)
  let original = try CoreDataSQLiteStoreFingerprint.capture(at: storeURL)

  for member in CoreDataSQLiteStoreFamily.members(at: storeURL)
  where FileManager.default.fileExists(atPath: member.url.path) {
    try FileManager.default.copyItem(
      at: member.url,
      to: URL(filePath: copyURL.path + member.suffix)
    )
  }

  var originalStatus = stat()
  var copiedStatus = stat()
  #expect(Darwin.lstat(storeURL.path, &originalStatus) == 0)
  #expect(Darwin.lstat(copyURL.path, &copiedStatus) == 0)
  #expect(originalStatus.st_ino != copiedStatus.st_ino)
  #expect(try CoreDataSQLiteStoreFingerprint.capture(at: copyURL) == original)
}

@Test func fingerprintIdentityIgnoresEphemeralFilesystemIdentity() throws {
  let firstMember = try #require(
    CoreDataSQLiteStoreFingerprint.Member(
      suffix: "",
      deviceID: 4,
      inode: 8,
      byteCount: 16,
      digest: Data(repeating: 0xA5, count: 32)
    )
  )
  let secondMember = try #require(
    CoreDataSQLiteStoreFingerprint.Member(
      suffix: "",
      deviceID: 40,
      inode: 80,
      byteCount: 16,
      digest: Data(repeating: 0xA5, count: 32)
    )
  )
  let first = CoreDataSQLiteStoreFingerprint(
    storeUUID: "00000000-0000-0000-0000-000000000D41",
    members: [firstMember]
  )
  let second = CoreDataSQLiteStoreFingerprint(
    storeUUID: "00000000-0000-0000-0000-000000000D41",
    members: [secondMember]
  )

  #expect(first == second)
}

@Test func fingerprintEncodingOmitsEphemeralFilesystemIdentity() throws {
  let member = try #require(
    CoreDataSQLiteStoreFingerprint.Member(
      suffix: "",
      deviceID: 4,
      inode: 8,
      byteCount: 16,
      digest: Data(repeating: 0xA5, count: 32)
    )
  )
  let fingerprint = CoreDataSQLiteStoreFingerprint(
    storeUUID: "00000000-0000-0000-0000-000000000D44",
    members: [member]
  )

  let encoded = try JSONEncoder().encode(fingerprint)
  let object = try #require(
    JSONSerialization.jsonObject(with: encoded) as? [String: Any]
  )
  let members = try #require(object["members"] as? [[String: Any]])
  let encodedMember = try #require(members.first)

  #expect(encodedMember["deviceID"] == nil)
  #expect(encodedMember["inode"] == nil)
}

@Test func fingerprintIdentityTreatsTheMemberFamilyAsASet() throws {
  let main = try #require(
    CoreDataSQLiteStoreFingerprint.Member(
      suffix: "",
      deviceID: 4,
      inode: 8,
      byteCount: 16,
      digest: Data(repeating: 0xA5, count: 32)
    )
  )
  let journal = try #require(
    CoreDataSQLiteStoreFingerprint.Member(
      suffix: "-journal",
      deviceID: 5,
      inode: 9,
      byteCount: 24,
      digest: Data(repeating: 0x5A, count: 32)
    )
  )

  #expect(
    CoreDataSQLiteStoreFingerprint(storeUUID: "store", members: [main, journal])
      == CoreDataSQLiteStoreFingerprint(storeUUID: "store", members: [journal, main])
  )
}

@Test func fingerprintDecodingAcceptsLegacyFilesystemIdentityFields() throws {
  let encoded = try JSONSerialization.data(
    withJSONObject: [
      "storeUUID": "00000000-0000-0000-0000-000000000D42",
      "members": [
        [
          "suffix": "",
          "deviceID": 4,
          "inode": 8,
          "byteCount": 16,
          "digest": Data(repeating: 0x5A, count: 32).base64EncodedString(),
        ]
      ],
    ]
  )

  let decoded = try JSONDecoder().decode(
    CoreDataSQLiteStoreFingerprint.self,
    from: encoded
  )
  let expectedMember = try #require(
    CoreDataSQLiteStoreFingerprint.Member(
      suffix: "",
      deviceID: 40,
      inode: 80,
      byteCount: 16,
      digest: Data(repeating: 0x5A, count: 32)
    )
  )

  #expect(
    decoded
      == CoreDataSQLiteStoreFingerprint(
        storeUUID: "00000000-0000-0000-0000-000000000D42",
        members: [expectedMember]
      )
  )
}

@Test func captureRejectsMainReplacementAfterDescriptorsOpen() throws {
  let fixture = try FingerprintFixture()
  defer { fixture.remove() }
  let storeURL = fixture.directory.appending(path: "Store.sqlite")
  let replacementURL = fixture.directory.appending(path: "Replacement.sqlite")
  let displacedURL = fixture.directory.appending(path: "Displaced.sqlite")
  try fixture.createStore(at: storeURL)
  try fixture.createStore(at: replacementURL)

  do {
    _ = try CoreDataSQLiteStoreFingerprint.capture(at: storeURL) { boundary in
      guard boundary == .membersOpened else { return }
      try FileManager.default.moveItem(at: storeURL, to: displacedURL)
      try FileManager.default.moveItem(at: replacementURL, to: storeURL)
    }
    Issue.record("Fingerprint capture accepted a replacement main store.")
  } catch CoreDataSQLiteStoreFingerprintError.unavailable {
    // The descriptor identity and the final pathname no longer agree.
  }

  #expect(FileManager.default.fileExists(atPath: storeURL.path))
  #expect(FileManager.default.fileExists(atPath: displacedURL.path))
}

@Test func captureRejectsSidecarSetMutationDuringCapture() throws {
  let fixture = try FingerprintFixture()
  defer { fixture.remove() }
  let storeURL = fixture.directory.appending(path: "Store.sqlite")
  let journalURL = URL(filePath: storeURL.path + "-journal")
  try fixture.createStore(at: storeURL)

  do {
    _ = try CoreDataSQLiteStoreFingerprint.capture(at: storeURL) { boundary in
      guard boundary == .membersOpened else { return }
      try Data("new-sidecar".utf8).write(to: journalURL)
    }
    Issue.record("Fingerprint capture accepted a sidecar created during capture.")
  } catch CoreDataSQLiteStoreFingerprintError.unavailable {
    // The final family set no longer matches the opened descriptors.
  }

  #expect(FileManager.default.fileExists(atPath: journalURL.path))
}

@Test func captureRejectsInPlaceMutationDuringHash() throws {
  let fixture = try FingerprintFixture()
  defer { fixture.remove() }
  let storeURL = fixture.directory.appending(path: "Store.sqlite")
  let journalURL = URL(filePath: storeURL.path + "-journal")
  try fixture.createStore(at: storeURL)
  try Data(repeating: 0x5A, count: 2_097_152).write(to: journalURL)

  do {
    _ = try CoreDataSQLiteStoreFingerprint.capture(at: storeURL) { boundary in
      guard
        boundary
          == .memberHashProgress(
            suffix: "-journal",
            byteCount: 1_048_576
          )
      else {
        return
      }
      let handle = try FileHandle(forWritingTo: journalURL)
      defer { try? handle.close() }
      try handle.seekToEnd()
      try handle.write(contentsOf: Data([0xA5]))
    }
    Issue.record("Fingerprint capture accepted an in-place member mutation.")
  } catch CoreDataSQLiteStoreFingerprintError.unavailable {
    // Pre-hash and post-hash descriptor state no longer agree.
  }
}

@Test func captureRejectsMutationDuringStoreUUIDRead() throws {
  let fixture = try FingerprintFixture()
  defer { fixture.remove() }
  let storeURL = fixture.directory.appending(path: "Store.sqlite")
  try fixture.createStore(at: storeURL)
  let mutation = FingerprintMutationRecorder()

  do {
    _ = try CoreDataSQLiteStoreFingerprint.capture(at: storeURL) { boundary in
      guard boundary == .storeUUIDRead else { return }
      try mutation.append(Data([0xA5]), to: storeURL)
    }
    Issue.record("Fingerprint capture accepted a mutation during its UUID query.")
  } catch CoreDataSQLiteStoreFingerprintError.unavailable {
    // Descriptor state changed after the UUID query.
  }

  #expect(mutation.didRun)
}

@Test func rejectedOptionalMemberDoesNotLeakOpenedDescriptors() throws {
  let fixture = try FingerprintFixture()
  defer { fixture.remove() }
  let storeURL = fixture.directory.appending(path: "Store.sqlite")
  let victimURL = fixture.directory.appending(path: "Victim")
  let sidecarURL = URL(filePath: storeURL.path + "-journal")
  try fixture.createStore(at: storeURL)
  try Data("victim".utf8).write(to: victimURL)
  try FileManager.default.createSymbolicLink(
    at: sidecarURL,
    withDestinationURL: victimURL
  )
  #expect(throws: CoreDataSQLiteStoreFingerprintError.invalidMember) {
    try CoreDataSQLiteStoreFingerprint.capture(at: storeURL)
  }
  let initialDescriptorCount = try openDescriptorCount(matching: storeURL)

  for _ in 0..<64 {
    #expect(throws: CoreDataSQLiteStoreFingerprintError.invalidMember) {
      try CoreDataSQLiteStoreFingerprint.capture(at: storeURL)
    }
  }

  #expect(try openDescriptorCount(matching: storeURL) == initialDescriptorCount)
}

private final class FingerprintFixture {
  let directory: URL
  private let model: NSManagedObjectModel

  init() throws {
    directory = FileManager.default.temporaryDirectory.appending(
      path: "DownTimedFingerprintTests-\(UUID().uuidString)",
      directoryHint: .isDirectory
    )
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
    model = Self.makeModel()
  }

  func createStore(at url: URL) throws {
    let stack = try CoreDataStoreStack.open(model: model, url: url, readOnly: false)
    try stack.context.performAndWait {
      let item = NSEntityDescription.insertNewObject(forEntityName: "Item", into: stack.context)
      item.setValue(UUID(), forKey: "id")
      try stack.context.save()
    }
    try stack.close()
  }

  func remove() {
    try? FileManager.default.removeItem(at: directory)
  }

  private static func makeModel() -> NSManagedObjectModel {
    let entity = NSEntityDescription()
    entity.name = "Item"
    entity.managedObjectClassName = NSStringFromClass(NSManagedObject.self)

    let id = NSAttributeDescription()
    id.name = "id"
    id.attributeType = .UUIDAttributeType
    id.isOptional = false
    entity.properties = [id]

    let model = NSManagedObjectModel()
    model.entities = [entity]
    return model
  }
}

private final class FingerprintMutationRecorder: @unchecked Sendable {
  private let lock = NSLock()
  private var hasRun = false

  var didRun: Bool {
    lock.withLock { hasRun }
  }

  func append(_ data: Data, to url: URL) throws {
    let shouldRun = lock.withLock {
      guard !hasRun else { return false }
      hasRun = true
      return true
    }
    guard shouldRun else { return }
    let handle = try FileHandle(forWritingTo: url)
    defer { try? handle.close() }
    try handle.seekToEnd()
    try handle.write(contentsOf: data)
  }
}

private func openDescriptorCount(matching url: URL) throws -> Int {
  var expectedStatus = stat()
  guard Darwin.lstat(url.path, &expectedStatus) == 0 else {
    throw CocoaError(.fileReadNoSuchFile)
  }
  var count = 0
  for descriptor in 0..<Darwin.getdtablesize() {
    var descriptorStatus = stat()
    guard Darwin.fstat(descriptor, &descriptorStatus) == 0 else { continue }
    if descriptorStatus.st_dev == expectedStatus.st_dev,
      descriptorStatus.st_ino == expectedStatus.st_ino
    {
      count += 1
    }
  }
  return count
}
