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
func onboardingReceiptRejectsExtraAndDuplicateFields(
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

  #expect(throws: OnboardingReceiptFileStoreError.invalidReceipt) {
    try OnboardingReceiptFileStore(directory: directory).load()
  }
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
