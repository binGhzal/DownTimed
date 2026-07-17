import Foundation
import Testing

@testable import DownTimedCoreDataStore

@Test(arguments: ControlFileCrashSite.allCases)
func bindingManifestRelaunchObservesOnlyThePreviousOrFullyPublishedGeneration(
  crashSite: ControlFileCrashSite
) throws {
  let fixture = try ControlFileDurabilityFixture()
  defer { fixture.remove() }
  let previous = StoreBindingManifest(
    activeGeneration: fixture.sourceGeneration,
    recoveryGeneration: nil
  )
  let replacement = StoreBindingManifest(
    activeGeneration: fixture.destinationGeneration,
    recoveryGeneration: fixture.sourceGeneration
  )
  let store = StoreBindingManifestStore(directory: fixture.directory)
  try store.save(previous)
  let sourceBytes = Data("source-generation".utf8)
  let destinationBytes = Data("destination-generation".utf8)
  try sourceBytes.write(to: fixture.sourceURL)
  try destinationBytes.write(to: fixture.destinationURL)

  let crashingStore = StoreBindingManifestStore(
    directory: fixture.directory,
    durability: fixture.crashingDurability(at: crashSite)
  )
  #expect(throws: StoreBindingManifestError.unwritable) {
    try crashingStore.save(replacement)
  }

  let relaunched = StoreBindingManifestStore(directory: fixture.directory)
  let observed = try relaunched.load()
  let expected = crashSite.publishesTarget ? replacement : previous
  #expect(observed == expected)
  #expect(try Data(contentsOf: fixture.sourceURL) == sourceBytes)
  #expect(try Data(contentsOf: fixture.destinationURL) == destinationBytes)
  #expect(
    fixture.hasOrphanedTemporaryControlFile
      == crashSite.leavesTemporaryFile
  )
}

@Test(arguments: ControlFileCrashSite.allCases)
func migrationAttemptRelaunchNeverAcceptsAPartialJournal(
  crashSite: ControlFileCrashSite
) throws {
  let fixture = try ControlFileDurabilityFixture()
  defer { fixture.remove() }
  let attempt = try #require(
    CoreDataMigrationAttempt(
      attemptID: UUID(uuidString: "00000000-0000-0000-0000-000000000D01")!,
      sourceGeneration: fixture.sourceGeneration,
      destinationGeneration: fixture.destinationGeneration,
      phase: .preparing
    )
  )
  let crashingStore = CoreDataMigrationAttemptStore(
    directory: fixture.directory,
    durability: fixture.crashingDurability(at: crashSite)
  )

  #expect(throws: CoreDataMigrationAttemptStoreError.unwritable) {
    try crashingStore.save(attempt)
  }

  let relaunched = CoreDataMigrationAttemptStore(directory: fixture.directory)
  if crashSite.publishesTarget {
    #expect(try relaunched.load() == attempt)
  } else {
    #expect(throws: CoreDataMigrationAttemptStoreError.missing) {
      try relaunched.load()
    }
  }
  #expect(
    fixture.hasOrphanedTemporaryControlFile
      == crashSite.leavesTemporaryFile
  )
}

@Test(arguments: ControlFileCrashSite.allCases)
func verifiedJournalReplacementPreservesTheCompletePreparingOrVerifiedAttempt(
  crashSite: ControlFileCrashSite
) throws {
  let fixture = try ControlFileDurabilityFixture()
  defer { fixture.remove() }
  let preparing = try #require(
    CoreDataMigrationAttempt(
      attemptID: UUID(uuidString: "00000000-0000-0000-0000-000000000D02")!,
      sourceGeneration: fixture.sourceGeneration,
      destinationGeneration: fixture.destinationGeneration,
      phase: .preparing
    )
  )
  let member = try #require(
    CoreDataSQLiteStoreFingerprint.Member(
      suffix: "",
      deviceID: 4,
      inode: 8,
      byteCount: 16,
      digest: Data(repeating: 0xA5, count: 32)
    )
  )
  let verified = preparing.settingVerified(
    destinationFingerprint: CoreDataSQLiteStoreFingerprint(
      storeUUID: "00000000-0000-0000-0000-000000000D03",
      members: [member]
    )
  )
  try CoreDataMigrationAttemptStore(directory: fixture.directory).save(preparing)
  let crashingStore = CoreDataMigrationAttemptStore(
    directory: fixture.directory,
    durability: fixture.crashingDurability(at: crashSite)
  )

  #expect(throws: CoreDataMigrationAttemptStoreError.unwritable) {
    try crashingStore.save(verified)
  }

  let relaunched = CoreDataMigrationAttemptStore(directory: fixture.directory)
  #expect(try relaunched.load() == (crashSite.publishesTarget ? verified : preparing))
}

@Test(arguments: ControlFileCrashSite.allCases)
func discardingJournalReplacementPreservesTheFingerprintAndACompletePhase(
  crashSite: ControlFileCrashSite
) throws {
  let fixture = try ControlFileDurabilityFixture()
  defer { fixture.remove() }
  let preparing = try #require(
    CoreDataMigrationAttempt(
      attemptID: UUID(uuidString: "00000000-0000-0000-0000-000000000D06")!,
      sourceGeneration: fixture.sourceGeneration,
      destinationGeneration: fixture.destinationGeneration,
      phase: .preparing
    )
  )
  let member = try #require(
    CoreDataSQLiteStoreFingerprint.Member(
      suffix: "",
      deviceID: 5,
      inode: 10,
      byteCount: 20,
      digest: Data(repeating: 0x5A, count: 32)
    )
  )
  let verified = preparing.settingVerified(
    destinationFingerprint: CoreDataSQLiteStoreFingerprint(
      storeUUID: "00000000-0000-0000-0000-000000000D07",
      members: [member]
    )
  )
  let discarding = try #require(verified.settingDiscarding())
  try CoreDataMigrationAttemptStore(directory: fixture.directory).save(verified)
  let crashingStore = CoreDataMigrationAttemptStore(
    directory: fixture.directory,
    durability: fixture.crashingDurability(at: crashSite)
  )

  #expect(throws: CoreDataMigrationAttemptStoreError.unwritable) {
    try crashingStore.save(discarding)
  }

  let relaunched = CoreDataMigrationAttemptStore(directory: fixture.directory)
  let observed = try relaunched.load()
  #expect(observed == (crashSite.publishesTarget ? discarding : verified))
  #expect(observed.destinationFingerprint == verified.destinationFingerprint)
}

@Test func controlFilePublicationOrdersDataDurabilityBeforeRenameAndDirectoryDurability()
  throws
{
  let fixture = try ControlFileDurabilityFixture()
  defer { fixture.remove() }
  let recorder = ControlFileBoundaryRecorder()
  let durability = DurableControlFileDurability(
    maximumWriteChunkSize: .max,
    synchronizer: .live,
    crashInjector: { boundary in
      recorder.append(boundary)
    }
  )
  let store = StoreBindingManifestStore(
    directory: fixture.directory,
    durability: durability
  )

  try store.save(
    StoreBindingManifest(
      activeGeneration: fixture.sourceGeneration,
      recoveryGeneration: nil
    )
  )

  #expect(
    recorder.labels
      == [
        "temporary-file-created",
        "payload-write-complete",
        "payload-synchronized",
        "target-replaced",
        "directory-synchronized",
      ]
  )
}

@Test func fullFileSynchronizationFallsBackOnlyForOperationNotSupported() throws {
  let recorder = SynchronizationCallRecorder()
  let synchronizer = DurableControlFileSynchronizer(
    attemptFullSync: { descriptor in
      recorder.append("full:\(descriptor)")
      errno = ENOTSUP
      return -1
    },
    attemptFSync: { descriptor in
      recorder.append("fallback:\(descriptor)")
      return 0
    }
  )

  try synchronizer.synchronize(fileDescriptor: 42)

  #expect(recorder.calls == ["full:42", "fallback:42"])
}

@Test(arguments: [EINVAL, ENOTTY, EIO])
func fullFileSynchronizationDoesNotHideAHardFailureBehindFSync(
  hardError: Int32
) {
  let recorder = SynchronizationCallRecorder()
  let synchronizer = DurableControlFileSynchronizer(
    attemptFullSync: { descriptor in
      recorder.append("full:\(descriptor)")
      errno = hardError
      return -1
    },
    attemptFSync: { descriptor in
      recorder.append("fallback:\(descriptor)")
      return 0
    }
  )

  #expect(
    throws: DurableControlFileIOError.systemCallFailed(
      operation: .fullSynchronize,
      code: hardError
    )
  ) {
    try synchronizer.synchronize(fileDescriptor: 44)
  }
  #expect(recorder.calls == ["full:44"])
}

@Test func fileSynchronizationRetriesInterruptedSystemCalls() throws {
  let fullSyncCalls = SynchronizationCallRecorder()
  let synchronizer = DurableControlFileSynchronizer(
    attemptFullSync: { descriptor in
      let call = fullSyncCalls.appendAndReturnCount("full:\(descriptor)")
      guard call == 1 else { return 0 }
      errno = EINTR
      return -1
    },
    attemptFSync: { descriptor in
      fullSyncCalls.append("fallback:\(descriptor)")
      return 0
    }
  )

  try synchronizer.synchronize(fileDescriptor: 45)

  #expect(fullSyncCalls.calls == ["full:45", "full:45"])
}

@Test func fallbackFileSynchronizationRetriesAnInterruption() throws {
  let recorder = SynchronizationCallRecorder()
  let synchronizer = DurableControlFileSynchronizer(
    attemptFullSync: { descriptor in
      recorder.append("full:\(descriptor)")
      errno = ENOTSUP
      return -1
    },
    attemptFSync: { descriptor in
      let call = recorder.appendAndReturnCount("fallback:\(descriptor)")
      guard call == 2 else { return 0 }
      errno = EINTR
      return -1
    }
  )

  try synchronizer.synchronize(fileDescriptor: 46)

  #expect(recorder.calls == ["full:46", "fallback:46", "fallback:46"])
}

@Test func successfulFullFileSynchronizationDoesNotIssueAWeakerSecondSync() throws {
  let recorder = SynchronizationCallRecorder()
  let synchronizer = DurableControlFileSynchronizer(
    attemptFullSync: { descriptor in
      recorder.append("full:\(descriptor)")
      return 0
    },
    attemptFSync: { descriptor in
      recorder.append("fallback:\(descriptor)")
      return 0
    }
  )

  try synchronizer.synchronize(fileDescriptor: 43)

  #expect(recorder.calls == ["full:43"])
}

@Test func unreadableControlTargetsFailClosedRatherThanFallingBackToTemporaryBytes()
  throws
{
  let fixture = try ControlFileDurabilityFixture()
  defer { fixture.remove() }
  let store = StoreBindingManifestStore(directory: fixture.directory)
  try Data("{\"formatVersion\":1,\"activeGeneration\":".utf8).write(to: store.url)
  let orphan = fixture.directory.appending(path: ".store-binding.json-interrupted.tmp")
  let validButUncommitted = StoreBindingManifest(
    activeGeneration: fixture.destinationGeneration,
    recoveryGeneration: fixture.sourceGeneration
  )
  try JSONEncoder().encode(validButUncommitted).write(to: orphan)

  #expect(throws: StoreBindingManifestError.corrupt) {
    try StoreBindingManifestStore(directory: fixture.directory).load()
  }
}

@Test func controlFileReadRejectsPayloadsBeyondItsExplicitBound() throws {
  let fixture = try ControlFileDurabilityFixture()
  defer { fixture.remove() }
  let url = fixture.directory.appending(path: "bounded-control-file.json")
  try Data(repeating: 0xA5, count: 33).write(to: url)

  #expect(
    throws: DurableControlFileIOError.exceedsMaximumByteCount(limit: 32)
  ) {
    try DurableControlFile(url: url).read(maximumByteCount: 32)
  }
}

@Test func controlFileReadAndMutationNeverFollowAFinalSymlink() throws {
  let fixture = try ControlFileDurabilityFixture()
  defer { fixture.remove() }
  let outsideURL = fixture.directory.appending(path: "outside.json")
  let outsideBytes = Data("outside-must-not-change".utf8)
  try outsideBytes.write(to: outsideURL)
  let store = StoreBindingManifestStore(directory: fixture.directory)
  try FileManager.default.createSymbolicLink(
    at: store.url,
    withDestinationURL: outsideURL
  )

  #expect(throws: StoreBindingManifestError.corrupt) {
    try store.load()
  }
  #expect(throws: StoreBindingManifestError.corrupt) {
    try store.save(
      StoreBindingManifest(
        activeGeneration: fixture.sourceGeneration,
        recoveryGeneration: nil
      )
    )
  }
  #expect(
    throws: DurableControlFileIOError.invalidEntryType(operation: .inspectTarget)
  ) {
    try DurableControlFile(url: store.url).remove()
  }
  #expect(try Data(contentsOf: outsideURL) == outsideBytes)
}

@Test func controlFileRejectsANonRegularFinalEntry() throws {
  let fixture = try ControlFileDurabilityFixture()
  defer { fixture.remove() }
  let store = StoreBindingManifestStore(directory: fixture.directory)
  try FileManager.default.createDirectory(
    at: store.url,
    withIntermediateDirectories: false
  )

  #expect(throws: StoreBindingManifestError.corrupt) {
    try store.load()
  }
  #expect(throws: StoreBindingManifestError.corrupt) {
    try store.save(
      StoreBindingManifest(
        activeGeneration: fixture.sourceGeneration,
        recoveryGeneration: nil
      )
    )
  }
}

@Test func publicationRemainsBoundToTheOpenedDirectoryDescriptor() throws {
  let fixture = try DirectoryReplacementFixture()
  defer { fixture.remove() }
  let replacement = StoreBindingManifest(
    activeGeneration: StoreGeneration(7),
    recoveryGeneration: StoreGeneration(6)
  )
  let durability = DurableControlFileDurability(
    maximumWriteChunkSize: .max,
    synchronizer: .live,
    crashInjector: { boundary in
      guard boundary == .temporaryFileCreated else { return }
      try fixture.replaceDirectoryPathAfterOpen()
    }
  )

  try StoreBindingManifestStore(
    directory: fixture.activeDirectory,
    durability: durability
  ).save(replacement)

  #expect(
    try StoreBindingManifestStore(directory: fixture.movedDirectory).load()
      == replacement
  )
  #expect(
    throws: StoreBindingManifestError.missing
  ) {
    try StoreBindingManifestStore(directory: fixture.activeDirectory).load()
  }
}

@Test(arguments: ControlFileRemoveCrashSite.allCases)
func migrationAttemptRemovalHasExplicitCrashBoundaries(
  crashSite: ControlFileRemoveCrashSite
) throws {
  let fixture = try ControlFileDurabilityFixture()
  defer { fixture.remove() }
  let attempt = try #require(
    CoreDataMigrationAttempt(
      attemptID: UUID(uuidString: "00000000-0000-0000-0000-000000000D04")!,
      sourceGeneration: fixture.sourceGeneration,
      destinationGeneration: fixture.destinationGeneration,
      phase: .preparing
    )
  )
  try CoreDataMigrationAttemptStore(directory: fixture.directory).save(attempt)
  let store = CoreDataMigrationAttemptStore(
    directory: fixture.directory,
    durability: fixture.crashingRemovalDurability(at: crashSite)
  )

  #expect(throws: CoreDataMigrationAttemptStoreError.unwritable) {
    try store.remove()
  }

  let relaunched = CoreDataMigrationAttemptStore(directory: fixture.directory)
  if crashSite.removesTarget {
    #expect(throws: CoreDataMigrationAttemptStoreError.missing) {
      try relaunched.load()
    }
  } else {
    #expect(try relaunched.load() == attempt)
  }
}

@Test func removalOrdersEntryDeletionBeforeDirectoryDurability() throws {
  let fixture = try ControlFileDurabilityFixture()
  defer { fixture.remove() }
  let recorder = ControlFileBoundaryRecorder()
  let durability = DurableControlFileDurability(
    maximumWriteChunkSize: .max,
    synchronizer: .live,
    crashInjector: { boundary in recorder.append(boundary) }
  )
  let store = CoreDataMigrationAttemptStore(
    directory: fixture.directory,
    durability: durability
  )
  let attempt = try #require(
    CoreDataMigrationAttempt(
      attemptID: UUID(uuidString: "00000000-0000-0000-0000-000000000D05")!,
      sourceGeneration: fixture.sourceGeneration,
      destinationGeneration: fixture.destinationGeneration,
      phase: .preparing
    )
  )
  try CoreDataMigrationAttemptStore(directory: fixture.directory).save(attempt)
  recorder.reset()

  try store.remove()

  #expect(
    recorder.labels
      == [
        "target-removal-prepared",
        "target-removed",
        "directory-synchronized",
      ]
  )
}

@Test func systemErrorsRetainEnoughMeaningForHigherLevelRecoveryMapping() {
  #expect(
    DurableControlFileIOError.classifying(
      operation: .openTarget,
      systemCode: EACCES
    )
      == .permissionDenied(operation: .openTarget, code: EACCES)
  )
  #expect(
    DurableControlFileIOError.classifying(
      operation: .openTarget,
      systemCode: EBUSY
    )
      == .temporarilyUnavailable(operation: .openTarget, code: EBUSY)
  )
  #expect(
    DurableControlFileIOError.classifying(
      operation: .openTarget,
      systemCode: ENOENT
    )
      == .missing(operation: .openTarget)
  )
}

enum ControlFileCrashSite: CaseIterable, Codable, Sendable {
  case temporaryFileCreated
  case partialPayloadWritten
  case payloadSynchronized
  case targetReplaced
  case directorySynchronized

  var publishesTarget: Bool {
    switch self {
    case .targetReplaced, .directorySynchronized:
      true
    case .temporaryFileCreated, .partialPayloadWritten, .payloadSynchronized:
      false
    }
  }

  var leavesTemporaryFile: Bool {
    switch self {
    case .temporaryFileCreated, .partialPayloadWritten, .payloadSynchronized:
      true
    case .targetReplaced, .directorySynchronized:
      false
    }
  }

  func matches(_ boundary: DurableControlFileWriteBoundary) -> Bool {
    switch (self, boundary) {
    case (.temporaryFileCreated, .temporaryFileCreated):
      true
    case (
      .partialPayloadWritten,
      .payloadWriteProgress(let written, let total)
    ):
      written > 0 && written < total
    case (.payloadSynchronized, .payloadSynchronized):
      true
    case (.targetReplaced, .targetReplaced):
      true
    case (.directorySynchronized, .directorySynchronized):
      true
    default:
      false
    }
  }
}

enum ControlFileRemoveCrashSite: CaseIterable, Codable, Sendable {
  case targetRemovalPrepared
  case targetRemoved
  case directorySynchronized

  var removesTarget: Bool {
    self != .targetRemovalPrepared
  }

  func matches(_ boundary: DurableControlFileWriteBoundary) -> Bool {
    switch (self, boundary) {
    case (.targetRemovalPrepared, .targetRemovalPrepared):
      true
    case (.targetRemoved, .targetRemoved):
      true
    case (.directorySynchronized, .directorySynchronized):
      true
    default:
      false
    }
  }
}

private struct ControlFileDurabilityFixture {
  let directory: URL
  let sourceGeneration = StoreGeneration(1)
  let destinationGeneration = StoreGeneration(2)

  var sourceURL: URL {
    sourceGeneration.storeURL(in: directory)
  }

  var destinationURL: URL {
    destinationGeneration.storeURL(in: directory)
  }

  var hasOrphanedTemporaryControlFile: Bool {
    let entries =
      (try? FileManager.default.contentsOfDirectory(
        at: directory,
        includingPropertiesForKeys: nil
      )) ?? []
    return entries.contains { $0.lastPathComponent.hasSuffix(".tmp") }
  }

  init() throws {
    directory = FileManager.default.temporaryDirectory.appending(
      path: "DownTimedControlFileDurabilityTests-\(UUID().uuidString)",
      directoryHint: .isDirectory
    )
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
  }

  func crashingDurability(
    at crashSite: ControlFileCrashSite
  ) -> DurableControlFileDurability {
    DurableControlFileDurability(
      maximumWriteChunkSize: 7,
      synchronizer: .live,
      crashInjector: { boundary in
        guard crashSite.matches(boundary) else { return }
        throw DurableControlFileInjectedCrash(boundary: boundary)
      }
    )
  }

  func crashingRemovalDurability(
    at crashSite: ControlFileRemoveCrashSite
  ) -> DurableControlFileDurability {
    DurableControlFileDurability(
      maximumWriteChunkSize: .max,
      synchronizer: .live,
      crashInjector: { boundary in
        guard crashSite.matches(boundary) else { return }
        throw DurableControlFileInjectedCrash(boundary: boundary)
      }
    )
  }

  func remove() {
    try? FileManager.default.removeItem(at: directory)
  }
}

private final class DirectoryReplacementFixture: @unchecked Sendable {
  let root: URL
  let activeDirectory: URL
  let movedDirectory: URL
  private let lock = NSLock()
  private var didReplace = false

  init() throws {
    root = FileManager.default.temporaryDirectory.appending(
      path: "DownTimedDirectoryReplacementTests-\(UUID().uuidString)",
      directoryHint: .isDirectory
    )
    activeDirectory = root.appending(path: "active", directoryHint: .isDirectory)
    movedDirectory = root.appending(path: "opened", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(
      at: activeDirectory,
      withIntermediateDirectories: true
    )
  }

  func replaceDirectoryPathAfterOpen() throws {
    try lock.withLock {
      guard !didReplace else { return }
      try FileManager.default.moveItem(at: activeDirectory, to: movedDirectory)
      try FileManager.default.createDirectory(
        at: activeDirectory,
        withIntermediateDirectories: false
      )
      didReplace = true
    }
  }

  func remove() {
    try? FileManager.default.removeItem(at: root)
  }
}

private final class ControlFileBoundaryRecorder: @unchecked Sendable {
  private let lock = NSLock()
  private var boundaries: [DurableControlFileWriteBoundary] = []

  var labels: [String] {
    lock.withLock {
      boundaries.compactMap { boundary in
        switch boundary {
        case .temporaryFileCreated:
          "temporary-file-created"
        case .payloadWriteProgress(let written, let total) where written == total:
          "payload-write-complete"
        case .payloadWriteProgress:
          nil
        case .payloadSynchronized:
          "payload-synchronized"
        case .targetReplaced:
          "target-replaced"
        case .targetRemovalPrepared:
          "target-removal-prepared"
        case .targetRemoved:
          "target-removed"
        case .directorySynchronized:
          "directory-synchronized"
        }
      }
    }
  }

  func append(_ boundary: DurableControlFileWriteBoundary) {
    lock.withLock {
      boundaries.append(boundary)
    }
  }

  func reset() {
    lock.withLock {
      boundaries.removeAll()
    }
  }
}

private final class SynchronizationCallRecorder: @unchecked Sendable {
  private let lock = NSLock()
  private var storage: [String] = []

  var calls: [String] {
    lock.withLock { storage }
  }

  func append(_ call: String) {
    lock.withLock {
      storage.append(call)
    }
  }

  func appendAndReturnCount(_ call: String) -> Int {
    lock.withLock {
      storage.append(call)
      return storage.count
    }
  }
}
