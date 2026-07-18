import DownTimedApplication
import Foundation
import Testing

@testable import DownTimedCoreDataStore

@Suite(.serialized)
struct CoreDataTrackerCandidateFactoryTests {
  @Test(arguments: LegacyFamilyMember.allCases)
  func legacyFamilyRequiresReviewWithoutMutation(member: LegacyFamilyMember) throws {
    let fixture = try LegacyFamilyFixture(member: member)
    defer { fixture.remove() }
    let before = try fixture.snapshot()

    let result = try CoreDataTrackerCandidateFactory.prepare(
      configuration: CoreDataTrackerCandidateFactory.Configuration(
        testingCanonicalRoot: fixture.directory
      )
    )

    guard case .legacyReviewRequired(let review) = result else {
      Issue.record("Expected typed legacy review for \(member.fileName).")
      return
    }
    #expect(review.memberNames == [member.fileName])

    let after = try fixture.snapshot()
    #expect(after.fileNames == before.fileNames.union([fixture.leaseFileName]))
    #expect(after.filesExcludingLease(fixture.leaseFileName) == before.files)
    #expect(after.files.keys.allSatisfy { !$0.hasPrefix("generation-") })
    #expect(after.files["store-binding.json"] == nil)
    #expect(after.files["store-migration.json"] == nil)
    #expect(after.fileNames.allSatisfy { !$0.hasPrefix(".store-migration-") })
  }

  @Test(arguments: LegacyFamilyMember.allCases)
  func cancellingLegacyReviewReleasesTheLeaseAndPreservesTheFamily(
    member: LegacyFamilyMember
  ) throws {
    let fixture = try LegacyFamilyFixture(member: member)
    defer { fixture.remove() }
    let originalBytes = try fixture.legacyMemberBytes(member)
    let result = try CoreDataTrackerCandidateFactory.prepare(
      configuration: CoreDataTrackerCandidateFactory.Configuration(
        testingCanonicalRoot: fixture.directory
      )
    )
    let review = try #require(result.legacyReview)

    review.cancel()
    review.cancel()

    #expect(try fixture.legacyMemberBytes(member) == originalBytes)
    let lease = try CoreDataDirectoryLease.acquire(
      directory: fixture.directory,
      mode: .exclusive
    )
    lease.release()
    let after = try fixture.snapshot()
    #expect(after.fileNames == [member.fileName, fixture.leaseFileName])
  }

  @Test(arguments: LegacyFamilyMember.allCases)
  func confirmedLegacyDeletionRemovesOnlyTheReviewedFamily(
    member: LegacyFamilyMember
  ) throws {
    let fixture = try LegacyFamilyFixture(member: member)
    defer { fixture.remove() }
    let result = try CoreDataTrackerCandidateFactory.prepare(
      configuration: CoreDataTrackerCandidateFactory.Configuration(
        testingCanonicalRoot: fixture.directory
      )
    )
    let review = try #require(result.legacyReview)

    try review.confirmDeletion()

    let afterDeletion = try fixture.snapshot()
    #expect(afterDeletion.fileNames == [fixture.leaseFileName])
    let next = try CoreDataTrackerCandidateFactory.prepare(
      configuration: CoreDataTrackerCandidateFactory.Configuration(
        testingCanonicalRoot: fixture.directory
      )
    )
    guard case .firstInstallRequired = next else {
      Issue.record("Reviewed deletion must not perform first installation.")
      return
    }
    let afterReinspection = try fixture.snapshot()
    #expect(afterReinspection.fileNames == [fixture.leaseFileName])
  }

  @Test(arguments: LegacyFamilyMember.allCases)
  func replacingAReviewedLegacyMemberFailsClosed(
    member: LegacyFamilyMember
  ) throws {
    let fixture = try LegacyFamilyFixture(member: member)
    defer { fixture.remove() }
    let result = try CoreDataTrackerCandidateFactory.prepare(
      configuration: CoreDataTrackerCandidateFactory.Configuration(
        testingCanonicalRoot: fixture.directory
      )
    )
    let review = try #require(result.legacyReview)
    let replacement = Data("replacement-\(UUID().uuidString)".utf8)
    try fixture.replaceLegacyMember(member, with: replacement)

    #expect(throws: CoreDataTrackerLegacyReviewError.familyChanged) {
      try review.confirmDeletion()
    }

    #expect(try fixture.legacyMemberBytes(member) == replacement)
    let current = try CoreDataTrackerCandidateFactory.prepare(
      configuration: CoreDataTrackerCandidateFactory.Configuration(
        testingCanonicalRoot: fixture.directory
      )
    )
    let currentReview = try #require(current.legacyReview)
    currentReview.cancel()
  }

  @Test func firstInstallPublishesAUsableV2GenerationAndRetainsTheSharedLease() async throws {
    let fixture = try LegacyFamilyFixture()
    defer { fixture.remove() }
    let prepared = try CoreDataTrackerCandidateFactory.prepare(
      configuration: CoreDataTrackerCandidateFactory.Configuration(
        testingCanonicalRoot: fixture.directory
      )
    )
    let authorization = try #require(prepared.firstInstallAuthorization)
    #expect(try fixture.snapshot().fileNames == [fixture.leaseFileName])

    let store = try authorization.install()

    let manifest = try StoreBindingManifestStore(directory: fixture.directory).load()
    #expect(manifest.activeGeneration == StoreGeneration(1))
    #expect(manifest.recoveryGeneration == nil)
    let activeURL = manifest.activeGeneration.storeURL(in: fixture.directory)
    #expect(FileManager.default.fileExists(atPath: activeURL.path))
    #expect(
      try await store.libraryHome()
        == LibraryHomeSnapshot(upNext: nil, lists: [], recentlyActive: [])
    )
    #expect(throws: CoreDataDirectoryLeaseError.unavailable) {
      _ = try CoreDataDirectoryLease.acquire(
        directory: fixture.directory,
        mode: .exclusive
      )
    }

    try await store.close()

    let lease = try CoreDataDirectoryLease.acquire(
      directory: fixture.directory,
      mode: .exclusive
    )
    lease.release()
    let model = try CoreDataTrackerModelAudit.loadCheckedInModel(version: .v2)
    let resolution = try CoreDataGenerationResolver.resolve(
      directory: fixture.directory,
      activeModel: model,
      recoveryModel: model,
      activeAudit: { context in
        try CoreDataTrackerModelAudit.audit(
          #require(context.persistentStoreCoordinator?.managedObjectModel),
          version: .v2
        )
      },
      recoveryAudit: { _ in }
    )
    #expect(resolution == .active(StoreGeneration(1)))
  }

  @Test(
    arguments: [
      CoreDataTrackerFirstInstallBoundary.attemptPublished,
      .generationPrepared,
      .manifestPublished,
    ]
  )
  func interruptedFirstInstallConvergesThroughItsDurableAttempt(
    boundary: CoreDataTrackerFirstInstallBoundary
  ) async throws {
    let fixture = try LegacyFamilyFixture()
    defer { fixture.remove() }
    let configuration = CoreDataTrackerCandidateFactory.Configuration(
      testingCanonicalRoot: fixture.directory,
      firstInstallBoundaryObserver: { observedBoundary in
        if observedBoundary == boundary {
          throw FirstInstallInterruption()
        }
      }
    )
    let preparation = try CoreDataTrackerCandidateFactory.prepare(
      configuration: configuration
    )
    let authorization = try #require(preparation.firstInstallAuthorization)

    #expect(throws: CoreDataTrackerFirstInstallError.self) {
      _ = try authorization.install()
    }
    #expect(
      FileManager.default.fileExists(
        atPath: CoreDataFirstInstallAttemptStore(directory: fixture.directory).url.path
      )
    )

    let retryPreparation = try CoreDataTrackerCandidateFactory.prepare(
      configuration: CoreDataTrackerCandidateFactory.Configuration(
        testingCanonicalRoot: fixture.directory
      )
    )
    let store: CoreDataTrackerStore
    if let readyStore = retryPreparation.readyStore {
      store = readyStore
    } else {
      store = try #require(retryPreparation.firstInstallAuthorization).install()
    }

    #expect(
      try await store.libraryHome()
        == LibraryHomeSnapshot(upNext: nil, lists: [], recentlyActive: [])
    )
    #expect(
      try StoreBindingManifestStore(directory: fixture.directory).load()
        == StoreBindingManifest(
          activeGeneration: StoreGeneration(1),
          recoveryGeneration: nil
        )
    )
    #expect(
      !FileManager.default.fileExists(
        atPath: CoreDataFirstInstallAttemptStore(directory: fixture.directory).url.path
      )
    )
    try await store.close()
  }

  @Test func validBoundV2GenerationReopensAsReadyWithoutFallback() async throws {
    let fixture = try LegacyFamilyFixture()
    defer { fixture.remove() }
    let firstPreparation = try CoreDataTrackerCandidateFactory.prepare(
      configuration: CoreDataTrackerCandidateFactory.Configuration(
        testingCanonicalRoot: fixture.directory
      )
    )
    let authorization = try #require(firstPreparation.firstInstallAuthorization)
    let installedStore = try authorization.install()
    try await installedStore.close()
    let bindingBeforeReopen = try StoreBindingManifestStore(
      directory: fixture.directory
    ).load()

    let reopened = try CoreDataTrackerCandidateFactory.prepare(
      configuration: CoreDataTrackerCandidateFactory.Configuration(
        testingCanonicalRoot: fixture.directory
      )
    )
    let readyStore = try #require(reopened.readyStore)

    #expect(
      try await readyStore.libraryHome()
        == LibraryHomeSnapshot(upNext: nil, lists: [], recentlyActive: [])
    )
    #expect(
      try StoreBindingManifestStore(directory: fixture.directory).load()
        == bindingBeforeReopen
    )
    #expect(
      !CoreDataSQLiteStoreFamily.isOccupied(
        at: StoreGeneration(2).storeURL(in: fixture.directory)
      )
    )
    try await readyStore.close()
  }

  @Test func boundV1GenerationRequiresExplicitMigrationThenOpensV2() async throws {
    let fixture = try LegacyFamilyFixture()
    defer { fixture.remove() }
    try fixture.createBoundGeneration(version: .v1)

    let preparation = try CoreDataTrackerCandidateFactory.prepare(
      configuration: CoreDataTrackerCandidateFactory.Configuration(
        testingCanonicalRoot: fixture.directory
      )
    )
    let authorization = try #require(preparation.migrationAuthorization)
    let store = try authorization.migrate()

    #expect(
      try await store.libraryHome()
        == LibraryHomeSnapshot(upNext: nil, lists: [], recentlyActive: [])
    )
    #expect(
      try StoreBindingManifestStore(directory: fixture.directory).load()
        == StoreBindingManifest(
          activeGeneration: StoreGeneration(2),
          recoveryGeneration: StoreGeneration(1)
        )
    )
    try await store.close()
  }

  @Test func pendingPreparingMigrationRequiresRecoveryBeforeOrdinaryRetry() throws {
    let fixture = try LegacyFamilyFixture()
    defer { fixture.remove() }
    try fixture.createBoundGeneration(version: .v1)
    let attempt = try #require(
      CoreDataMigrationAttempt(
        sourceGeneration: StoreGeneration(1),
        destinationGeneration: StoreGeneration(2),
        phase: .preparing,
        planIdentity: CoreDataTrackerV1ToV2MigrationPlan.identity
      )
    )
    try CoreDataMigrationAttemptStore(directory: fixture.directory).save(attempt)

    let preparation = try CoreDataTrackerCandidateFactory.prepare(
      configuration: CoreDataTrackerCandidateFactory.Configuration(
        testingCanonicalRoot: fixture.directory
      )
    )
    let recovery = try #require(preparation.migrationRecovery)
    #expect(recovery.phase == .preparing)
    #expect(recovery.sourceGeneration == StoreGeneration(1))
    #expect(recovery.destinationGeneration == StoreGeneration(2))

    let nextPreparation = try recovery.discard()

    #expect(nextPreparation.migrationAuthorization != nil)
    #expect(
      try StoreBindingManifestStore(directory: fixture.directory).load()
        == StoreBindingManifest(
          activeGeneration: StoreGeneration(1),
          recoveryGeneration: nil
        )
    )
    #expect(
      !FileManager.default.fileExists(
        atPath: CoreDataMigrationAttemptStore(directory: fixture.directory).url.path
      )
    )
  }

  @Test func missingActiveGenerationCanActivateOnlyTheBoundRecoveryGeneration() async throws {
    let fixture = try LegacyFamilyFixture()
    defer { fixture.remove() }
    try fixture.createGeneration(StoreGeneration(1), version: .v2)
    try fixture.createGeneration(StoreGeneration(2), version: .v2)
    try StoreBindingManifestStore(directory: fixture.directory).save(
      StoreBindingManifest(
        activeGeneration: StoreGeneration(1),
        recoveryGeneration: StoreGeneration(2)
      )
    )
    for member in CoreDataSQLiteStoreFamily.urls(
      at: StoreGeneration(1).storeURL(in: fixture.directory)
    ) where FileManager.default.fileExists(atPath: member.path) {
      try FileManager.default.removeItem(at: member)
    }

    let preparation = try CoreDataTrackerCandidateFactory.prepare(
      configuration: CoreDataTrackerCandidateFactory.Configuration(
        testingCanonicalRoot: fixture.directory
      )
    )
    let recovery = try #require(preparation.generationRecovery)
    #expect(recovery.failedGeneration == StoreGeneration(1))
    #expect(recovery.recoveryGeneration == StoreGeneration(2))

    let store = try recovery.activateRecoveryGeneration()

    #expect(
      try await store.libraryHome()
        == LibraryHomeSnapshot(upNext: nil, lists: [], recentlyActive: [])
    )
    #expect(
      try StoreBindingManifestStore(directory: fixture.directory).load()
        == StoreBindingManifest(
          activeGeneration: StoreGeneration(2),
          recoveryGeneration: StoreGeneration(1)
        )
    )
    try await store.close()
  }

  @Test func protectedDataUnavailableIsRetryableWithoutStoreMutation() throws {
    let fixture = try LegacyFamilyFixture()
    defer { fixture.remove() }
    let availability = ProtectedDataAvailabilityBox(false)
    let configuration = CoreDataTrackerCandidateFactory.Configuration(
      testingCanonicalRoot: fixture.directory,
      isProtectedDataAvailable: { availability.value }
    )
    let before = try fixture.snapshot()

    let preparation = try CoreDataTrackerCandidateFactory.prepare(
      configuration: configuration
    )
    let retry = try #require(preparation.protectedDataRetry)
    #expect(try fixture.snapshot() == before)

    availability.value = true
    let unlockedPreparation = try retry.retry()

    #expect(unlockedPreparation.firstInstallAuthorization != nil)
  }
}

extension CoreDataTrackerCandidatePreparation {
  fileprivate var legacyReview: CoreDataTrackerLegacyReview? {
    guard case .legacyReviewRequired(let review) = self else { return nil }
    return review
  }

  fileprivate var firstInstallAuthorization: CoreDataTrackerFirstInstallAuthorization? {
    guard case .firstInstallRequired(let authorization) = self else { return nil }
    return authorization
  }

  fileprivate var readyStore: CoreDataTrackerStore? {
    guard case .ready(let store) = self else { return nil }
    return store
  }

  fileprivate var migrationAuthorization: CoreDataTrackerMigrationAuthorization? {
    guard case .migrationRequired(let authorization) = self else { return nil }
    return authorization
  }

  fileprivate var migrationRecovery: CoreDataTrackerMigrationRecovery? {
    guard case .migrationRecoveryRequired(let recovery) = self else { return nil }
    return recovery
  }

  fileprivate var generationRecovery: CoreDataTrackerGenerationRecovery? {
    guard case .generationRecoveryRequired(let recovery) = self else { return nil }
    return recovery
  }

  fileprivate var protectedDataRetry: CoreDataTrackerProtectedDataRetry? {
    guard case .protectedDataUnavailable(let retry) = self else { return nil }
    return retry
  }
}

private final class ProtectedDataAvailabilityBox: @unchecked Sendable {
  private let lock = NSLock()
  private var storedValue: Bool

  init(_ value: Bool) {
    storedValue = value
  }

  var value: Bool {
    get {
      lock.lock()
      defer { lock.unlock() }
      return storedValue
    }
    set {
      lock.lock()
      storedValue = newValue
      lock.unlock()
    }
  }
}

private struct FirstInstallInterruption: Error {}

enum LegacyFamilyMember: CaseIterable, Sendable {
  case store
  case writeAheadLog
  case sharedMemory
  case rollbackJournal

  var suffix: String {
    switch self {
    case .store: ""
    case .writeAheadLog: "-wal"
    case .sharedMemory: "-shm"
    case .rollbackJournal: "-journal"
    }
  }

  var fileName: String {
    "DownTimedLocal.store\(suffix)"
  }
}

private struct LegacyFamilySnapshot: Equatable {
  let files: [String: Data]

  var fileNames: Set<String> {
    Set(files.keys)
  }

  func filesExcludingLease(_ leaseFileName: String) -> [String: Data] {
    files.filter { $0.key != leaseFileName }
  }
}

final class LegacyFamilyFixture {
  let directory: URL
  let leaseFileName = ".downtimed-store.lock"

  init() throws {
    directory = FileManager.default.temporaryDirectory.appending(
      path: "DownTimedCandidateFactoryTests-\(UUID().uuidString)",
      directoryHint: .isDirectory
    )
    try FileManager.default.createDirectory(
      at: directory,
      withIntermediateDirectories: false
    )
  }

  convenience init(member: LegacyFamilyMember) throws {
    try self.init()
    try Data("legacy-\(member.fileName)-must-not-change".utf8).write(
      to: directory.appending(path: member.fileName)
    )
  }

  fileprivate func snapshot() throws -> LegacyFamilySnapshot {
    let urls = try FileManager.default.contentsOfDirectory(
      at: directory,
      includingPropertiesForKeys: [.isRegularFileKey],
      options: [.skipsHiddenFiles]
    )
    let hiddenURLs = try FileManager.default.contentsOfDirectory(
      at: directory,
      includingPropertiesForKeys: [.isRegularFileKey]
    ).filter { $0.lastPathComponent.hasPrefix(".") }
    let allURLs = Dictionary(
      grouping: urls + hiddenURLs,
      by: \.lastPathComponent
    ).compactMapValues(\.first)
    let files = try allURLs.reduce(into: [String: Data]()) { result, entry in
      let values = try entry.value.resourceValues(forKeys: [.isRegularFileKey])
      guard values.isRegularFile == true else {
        throw LegacyFamilyFixtureError.unexpectedEntry(entry.key)
      }
      result[entry.key] = try Data(contentsOf: entry.value)
    }
    return LegacyFamilySnapshot(files: files)
  }

  fileprivate func legacyMemberBytes(_ member: LegacyFamilyMember) throws -> Data {
    try Data(contentsOf: directory.appending(path: member.fileName))
  }

  fileprivate func replaceLegacyMember(
    _ member: LegacyFamilyMember,
    with bytes: Data
  ) throws {
    try bytes.write(
      to: directory.appending(path: member.fileName),
      options: .atomic
    )
  }

  func createBoundGeneration(version: CoreDataTrackerModelVersion) throws {
    let generation = StoreGeneration(1)
    try createGeneration(generation, version: version)
    try StoreBindingManifestStore(directory: directory).save(
      StoreBindingManifest(activeGeneration: generation, recoveryGeneration: nil)
    )
  }

  func createGeneration(
    _ generation: StoreGeneration,
    version: CoreDataTrackerModelVersion
  ) throws {
    let model = try CoreDataTrackerModelAudit.loadCheckedInModel(version: version)
    let stack = try CoreDataStoreStack.open(
      model: model,
      url: generation.storeURL(in: directory),
      readOnly: false
    )
    try stack.initializeQueryGenerationForReadOnlyAccess()
    try stack.close()
  }

  func remove() {
    try? FileManager.default.removeItem(at: directory)
  }
}

private enum LegacyFamilyFixtureError: Error {
  case unexpectedEntry(String)
}
