import DownTimedDomain
import Foundation

public struct OnboardingCompletionReceipt: Equatable, Sendable {
  public static let currentFormatVersion = 1
  public static let currentOnboardingContractVersion = 1

  public let formatVersion: Int
  public let onboardingContractVersion: Int
  public let privateCloudChoice: PrivateCloudOnboardingChoice

  public init(privateCloudChoice: PrivateCloudOnboardingChoice) {
    formatVersion = Self.currentFormatVersion
    onboardingContractVersion = Self.currentOnboardingContractVersion
    self.privateCloudChoice = privateCloudChoice
  }
}

public enum OnboardingReceiptFileStoreLoadResult: Equatable, Sendable {
  case missing
  case completed(OnboardingCompletionReceipt)
}

public enum OnboardingReceiptFileStoreError: Error, Equatable, Sendable {
  case conflictingReceipt
  case invalidReceipt
  case protectedDataUnavailable
  case temporarilyUnavailable
  case unableToWrite
}

public struct OnboardingReceiptFileStore: Sendable {
  static let fileName = "onboarding-receipt.json"
  static let lockFileName = ".downtimed-bootstrap.lock"
  static let maximumPayloadByteCount = 512

  private let directory: URL
  private let durability: DurableControlFileDurability
  private let url: URL

  public init(directory: URL) {
    self.init(directory: directory, durability: .live)
  }

  init(
    directory: URL,
    durability: DurableControlFileDurability
  ) {
    self.directory = directory
    self.durability = durability
    url = directory.appending(path: Self.fileName)
  }

  public func load() throws -> OnboardingReceiptFileStoreLoadResult {
    guard FileManager.default.fileExists(atPath: directory.path) else {
      return .missing
    }

    let lease: CoreDataDirectoryLease
    do {
      lease = try CoreDataDirectoryLease.acquire(
        directory: directory,
        mode: .shared,
        lockFileName: Self.lockFileName
      )
      try applyAndVerifyBackupExclusion(to: directory)
      try applyAndVerifyBackupExclusion(
        to: directory.appending(path: Self.lockFileName)
      )
    } catch {
      throw OnboardingReceiptFileStoreError.temporarilyUnavailable
    }
    defer { lease.release() }
    return try loadUnderLease()
  }

  private func loadUnderLease() throws
    -> OnboardingReceiptFileStoreLoadResult
  {
    let data: Data
    do {
      data = try DurableControlFile(
        url: url,
        durability: durability
      ).read(
        maximumByteCount: Self.maximumPayloadByteCount
      )
    } catch let error {
      if case .missing = error {
        return .missing
      }
      throw Self.loadError(for: error)
    }

    let payload: WirePayload
    do {
      payload = try JSONDecoder().decode(WirePayload.self, from: data)
      guard try canonicalData(for: payload) == data else {
        throw OnboardingReceiptFileStoreError.invalidReceipt
      }
    } catch {
      throw OnboardingReceiptFileStoreError.invalidReceipt
    }
    guard let receipt = payload.receipt else {
      throw OnboardingReceiptFileStoreError.invalidReceipt
    }
    return .completed(receipt)
  }

  static func loadError(
    for error: DurableControlFileIOError
  ) -> OnboardingReceiptFileStoreError {
    switch error {
    case .permissionDenied:
      return .protectedDataUnavailable
    case .temporarilyUnavailable:
      return .temporarilyUnavailable
    case .missing, .invalidEntryType, .exceedsMaximumByteCount, .systemCallFailed:
      return .invalidReceipt
    }
  }

  public func save(_ receipt: OnboardingCompletionReceipt) throws {
    let lease: CoreDataDirectoryLease
    do {
      try CoreDataFileProtection.createDirectory(
        at: directory,
        withIntermediateDirectories: true
      )
      try applyAndVerifyBackupExclusion(to: directory)
      lease = try CoreDataDirectoryLease.acquire(
        directory: directory,
        mode: .exclusive,
        lockFileName: Self.lockFileName
      )
      try applyAndVerifyBackupExclusion(
        to: directory.appending(path: Self.lockFileName)
      )
    } catch {
      throw OnboardingReceiptFileStoreError.temporarilyUnavailable
    }
    defer { lease.release() }

    switch try loadUnderLease() {
    case .missing:
      break
    case .completed(let existingReceipt):
      guard existingReceipt != receipt else { return }
      throw OnboardingReceiptFileStoreError.conflictingReceipt
    }

    let data: Data
    do {
      data = try canonicalData(for: WirePayload(receipt: receipt))
    } catch {
      throw OnboardingReceiptFileStoreError.unableToWrite
    }

    do {
      try DurableControlFile(
        url: url,
        durability: durability
      ).replace(with: data)
      try applyAndVerifyBackupExclusion(to: url)
    } catch {
      throw OnboardingReceiptFileStoreError.unableToWrite
    }
  }
}

private func applyAndVerifyBackupExclusion(to url: URL) throws {
  var mutableURL = url
  var values = URLResourceValues()
  values.isExcludedFromBackup = true
  try mutableURL.setResourceValues(values)
  guard
    try mutableURL.resourceValues(
      forKeys: [.isExcludedFromBackupKey]
    ).isExcludedFromBackup == true
  else {
    throw OnboardingReceiptFileStoreError.unableToWrite
  }
}

private func canonicalData(for payload: WirePayload) throws -> Data {
  let encoder = JSONEncoder()
  encoder.outputFormatting = [.sortedKeys]
  return try encoder.encode(payload)
}

private struct WirePayload: Codable, Equatable, Sendable {
  enum CloudChoice: String, Codable, Sendable {
    case keepEnabled
    case optOut
  }

  let formatVersion: Int
  let onboardingContractVersion: Int
  let privateCloudChoice: CloudChoice

  init(receipt: OnboardingCompletionReceipt) {
    formatVersion = receipt.formatVersion
    onboardingContractVersion = receipt.onboardingContractVersion
    switch receipt.privateCloudChoice {
    case .keepEnabled:
      privateCloudChoice = .keepEnabled
    case .optOut:
      privateCloudChoice = .optOut
    }
  }

  var receipt: OnboardingCompletionReceipt? {
    guard
      formatVersion == OnboardingCompletionReceipt.currentFormatVersion,
      onboardingContractVersion
        == OnboardingCompletionReceipt.currentOnboardingContractVersion
    else { return nil }

    switch privateCloudChoice {
    case .keepEnabled:
      return OnboardingCompletionReceipt(privateCloudChoice: .keepEnabled)
    case .optOut:
      return OnboardingCompletionReceipt(privateCloudChoice: .optOut)
    }
  }
}
