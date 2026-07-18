import CryptoKit
import DownTimedDomain
import Foundation
import Testing

@testable import DownTimedCoreDataStore

@Test func missingOnboardingReceiptDoesNotCreateItsBootstrapDirectory() throws {
  let parent = FileManager.default.temporaryDirectory.appending(
    path: "DownTimedOnboardingReceiptTests-\(UUID().uuidString)",
    directoryHint: .isDirectory
  )
  let directory = parent.appending(
    path: "Bootstrap",
    directoryHint: .isDirectory
  )
  defer { try? FileManager.default.removeItem(at: parent) }

  let result = try OnboardingReceiptFileStore(directory: directory).load()

  #expect(result == .missing)
  #expect(FileManager.default.fileExists(atPath: directory.path) == false)
}

@Test func onboardingReceiptRoundTripsOnlyItsVersionAndReviewedCloudChoice() throws {
  let parent = FileManager.default.temporaryDirectory.appending(
    path: "DownTimedOnboardingReceiptTests-\(UUID().uuidString)",
    directoryHint: .isDirectory
  )
  let directory = parent.appending(
    path: "Bootstrap",
    directoryHint: .isDirectory
  )
  defer { try? FileManager.default.removeItem(at: parent) }
  let store = OnboardingReceiptFileStore(directory: directory)
  let receipt = OnboardingCompletionReceipt(
    privateCloudChoice: .keepEnabled
  )

  try store.save(receipt)

  #expect(try store.load() == .completed(receipt))
  #expect(receipt.formatVersion == 1)
  #expect(receipt.onboardingContractVersion == 1)
  #expect(OnboardingReceiptFileStore.maximumPayloadByteCount == 512)
  let data = try Data(
    contentsOf: directory.appending(path: OnboardingReceiptFileStore.fileName)
  )
  let object = try #require(
    JSONSerialization.jsonObject(with: data) as? [String: Any]
  )
  #expect(
    Set(object.keys) == [
      "formatVersion",
      "onboardingContractVersion",
      "privateCloudChoice",
    ]
  )
  #expect(object["privateCloudChoice"] as? String == "keepEnabled")
}

@Test func conflictingOnboardingReceiptCannotReplaceAResolvedChoice() throws {
  let parent = FileManager.default.temporaryDirectory.appending(
    path: "DownTimedOnboardingReceiptTests-\(UUID().uuidString)",
    directoryHint: .isDirectory
  )
  let directory = parent.appending(
    path: "Bootstrap",
    directoryHint: .isDirectory
  )
  defer { try? FileManager.default.removeItem(at: parent) }
  let store = OnboardingReceiptFileStore(directory: directory)
  let original = OnboardingCompletionReceipt(
    privateCloudChoice: .keepEnabled
  )
  try store.save(original)

  #expect(throws: OnboardingReceiptFileStoreError.conflictingReceipt) {
    try store.save(
      OnboardingCompletionReceipt(privateCloudChoice: .optOut)
    )
  }
  #expect(try store.load() == .completed(original))
}

@Test func onboardingReceiptReadClassifiesProtectedDataSeparatelyFromCorruption() {
  #expect(
    OnboardingReceiptFileStore.loadError(
      for: .permissionDenied(operation: .openTarget, code: EACCES)
    ) == .protectedDataUnavailable
  )
  #expect(
    OnboardingReceiptFileStore.loadError(
      for: .invalidEntryType(operation: .openTarget)
    ) == .invalidReceipt
  )
}

@Test(arguments: [
  """
  {"formatVersion":1,"onboardingContractVersion":1,"privateCloudChoice":"keepEnabled","unexpected":true}
  """,
  """
  {"formatVersion":1,"onboardingContractVersion":1,"privateCloudChoice":"keepEnabled","privateCloudChoice":"optOut"}
  """,
])
func onboardingReceiptOffersRepairForExtraAndDuplicateFields(
  payload: String
) throws {
  let parent = FileManager.default.temporaryDirectory.appending(
    path: "DownTimedOnboardingReceiptTests-\(UUID().uuidString)",
    directoryHint: .isDirectory
  )
  let directory = parent.appending(
    path: "Bootstrap",
    directoryHint: .isDirectory
  )
  defer { try? FileManager.default.removeItem(at: parent) }
  try CoreDataFileProtection.createDirectory(
    at: directory,
    withIntermediateDirectories: true
  )
  try DurableControlFile(
    url: directory.appending(path: OnboardingReceiptFileStore.fileName)
  ).replace(with: Data(payload.utf8))

  guard
    case .repairRequired(let observation) = try OnboardingReceiptFileStore(
      directory: directory
    ).load()
  else {
    Issue.record("A noncanonical receipt must require reviewed repair")
    return
  }
  #expect(observation.observedBytes == Data(payload.utf8))
}

@Test func onboardingReceiptArtifactsAreProtectedAndExcludedFromBackup() throws {
  let parent = FileManager.default.temporaryDirectory.appending(
    path: "DownTimedOnboardingReceiptTests-\(UUID().uuidString)",
    directoryHint: .isDirectory
  )
  let directory = parent.appending(
    path: "DownTimedBootstrap",
    directoryHint: .isDirectory
  )
  defer { try? FileManager.default.removeItem(at: parent) }
  try OnboardingReceiptFileStore(directory: directory).save(
    OnboardingCompletionReceipt(privateCloudChoice: .keepEnabled)
  )
  let receipt = directory.appending(
    path: OnboardingReceiptFileStore.fileName
  )
  let lock = directory.appending(path: ".downtimed-bootstrap.lock")

  for url in [directory, receipt, lock] {
    try CoreDataFileProtection.verify(url)
    #expect(
      try url.resourceValues(
        forKeys: [.isExcludedFromBackupKey]
      ).isExcludedFromBackup == true
    )
  }
  for url in [receipt, lock] {
    let attributes = try FileManager.default.attributesOfItem(
      atPath: url.path
    )
    #expect(attributes[.posixPermissions] as? Int == 0o600)
  }
}

@Test func invalidReceiptCanBeReplacedOnlyFromItsExactObservedBytes() throws {
  let parent = FileManager.default.temporaryDirectory.appending(
    path: "DownTimedOnboardingReceiptTests-\(UUID().uuidString)",
    directoryHint: .isDirectory
  )
  let directory = parent.appending(
    path: "Bootstrap",
    directoryHint: .isDirectory
  )
  defer { try? FileManager.default.removeItem(at: parent) }
  try CoreDataFileProtection.createDirectory(
    at: directory,
    withIntermediateDirectories: true
  )
  let invalidBytes = Data("{\"formatVersion\":99}".utf8)
  try DurableControlFile(
    url: directory.appending(path: OnboardingReceiptFileStore.fileName)
  ).replace(with: invalidBytes)
  let store = OnboardingReceiptFileStore(directory: directory)

  guard case .repairRequired(let observation) = try store.load() else {
    Issue.record("An invalid receipt must provide a bounded repair observation")
    return
  }

  #expect(observation.observedBytes == invalidBytes)
  #expect(observation.challenge.observedByteCount == invalidBytes.count)
  #expect(
    observation.challenge.sha256Digest
      == Array(SHA256.hash(data: invalidBytes))
  )

  let replacement = OnboardingCompletionReceipt(
    privateCloudChoice: .keepEnabled
  )
  try store.repair(observation, with: replacement)

  #expect(try store.load() == .completed(replacement))
}

@Test func repairAbortsWhenReceiptBytesChangeAfterDisclosure() throws {
  let parent = FileManager.default.temporaryDirectory.appending(
    path: "DownTimedOnboardingReceiptTests-\(UUID().uuidString)",
    directoryHint: .isDirectory
  )
  let directory = parent.appending(
    path: "Bootstrap",
    directoryHint: .isDirectory
  )
  defer { try? FileManager.default.removeItem(at: parent) }
  try CoreDataFileProtection.createDirectory(
    at: directory,
    withIntermediateDirectories: true
  )
  let receiptURL = directory.appending(path: OnboardingReceiptFileStore.fileName)
  let firstBytes = Data("first-invalid-receipt".utf8)
  try DurableControlFile(url: receiptURL).replace(with: firstBytes)
  let store = OnboardingReceiptFileStore(directory: directory)
  guard case .repairRequired(let observation) = try store.load() else {
    Issue.record("An invalid receipt must provide a repair observation")
    return
  }
  let changedBytes = Data("changed-invalid-receipt".utf8)
  try DurableControlFile(url: receiptURL).replace(with: changedBytes)

  #expect(throws: OnboardingReceiptFileStoreError.receiptChanged) {
    try store.repair(
      observation,
      with: OnboardingCompletionReceipt(privateCloudChoice: .optOut)
    )
  }
  #expect(try Data(contentsOf: receiptURL) == changedBytes)
}
