import CoreData
import DownTimedApplication
import DownTimedDomain
import Foundation
import Testing

@testable import DownTimedCoreDataStore

@Test func trackerModelLoadsFromCheckedInPackageResource() throws {
  let resourceURL = try CoreDataTrackerModelAudit.checkedInModelURL()

  #expect(["mom", "momd"].contains(resourceURL.pathExtension))
  #expect(FileManager.default.fileExists(atPath: resourceURL.path))

  let model = try CoreDataTrackerModelAudit.loadCheckedInModel()
  #expect(
    Set(model.entities.compactMap(\.name))
      == [
        "LibraryItem", "TrackingSession", "LogEvent", "TrackerOperation",
        "SessionLifecycleEvent",
      ]
  )

  let expectedAttributes: [String: Set<String>] = [
    "LibraryItem": [
      "id", "title", "subtitle", "detail", "kindRawValue", "progressFraction", "assetName",
      "trackingLifecycleRevision", "libraryVisibilityRawValue", "createdAt", "updatedAt",
    ],
    "TrackingSession": [
      "id", "itemID", "modeRawValue", "stateRawValue", "startDate", "lifecycleRevision",
      "progressProjectionRevision", "progressProjectionDigest", "createdAt", "updatedAt",
    ],
    "LogEvent": [
      "id", "itemID", "title", "eventDescription", "occurrenceKindRawValue", "occurredAt",
      "localDateYear", "localDateMonth", "localDateDay", "selectedTimeZoneID", "recordedAt",
      "kindRawValue", "assetName", "sourceRawValue",
    ],
    "TrackerOperation": [
      "id", "kind", "commandPayloadVersion", "commandPayload", "outcomePayloadVersion",
      "outcomePayload", "recordedAt",
    ],
    "SessionLifecycleEvent": [
      "id", "sessionID", "itemID", "kindRawValue", "fromStateRawValue",
      "toStateRawValue", "baseLifecycleRevision", "resultingLifecycleRevision",
      "progressProjectionRevision", "progressProjectionDigest", "occurredAt", "recordedAt",
      "sourceRawValue",
    ],
  ]

  for (entityName, attributes) in expectedAttributes {
    let entity = try #require(model.entitiesByName[entityName])
    #expect(Set(entity.attributesByName.keys) == attributes)
    #expect(entity.uniquenessConstraints.count == 1)
    #expect(entity.uniquenessConstraints.first as? [String] == ["id"])
  }
}

@Test func canonicalTrackerRowsProduceStoreNeutralApplicationProjections() async throws {
  let fixture = try CoreDataTrackerProjectionFixture()
  defer { fixture.remove() }
  try fixture.insertCanonicalRows()

  let repository = try CoreDataTrackerProjectionRepository.open(
    storeURL: fixture.storeURL,
    projectionLimit: 20,
    fetchBatchSize: 8,
    referenceDate: fixture.referenceDate,
    timeZone: fixture.timeZone
  )
  defer { try? repository.close() }

  #expect(try await repository.libraryHome() == fixture.expectedLibrary)
  #expect(try await repository.enjoying() == fixture.expectedEnjoying)
  #expect(try await repository.logbook() == fixture.expectedLogbook)
}

@MainActor
@Test func projectionFetchesExecuteOffMainActor() async throws {
  let fixture = try CoreDataTrackerProjectionFixture()
  defer { fixture.remove() }
  try fixture.insertCanonicalRows()
  let audit = CoreDataTrackerProjectionQueryAudit()

  let repository = try CoreDataTrackerProjectionRepository.open(
    storeURL: fixture.storeURL,
    projectionLimit: 20,
    fetchBatchSize: 8,
    referenceDate: fixture.referenceDate,
    timeZone: fixture.timeZone,
    queryAudit: audit
  )
  defer { try? repository.close() }

  _ = try await repository.libraryHome()
  _ = try await repository.enjoying()
  _ = try await repository.logbook()

  #expect(audit.fetches.count == 5)
  #expect(audit.fetches.allSatisfy { !$0.executedOnMainThread })
}

@Test func rootSnapshotExecutesAsOneLifecycleHeldRead() async throws {
  let fixture = try CoreDataTrackerProjectionFixture()
  defer { fixture.remove() }
  try fixture.insertCanonicalRows()
  let recorder = ProjectionReadRecorder()
  let audit = CoreDataTrackerProjectionQueryAudit(
    onReadReady: { recorder.record($0) }
  )
  let repository = try CoreDataTrackerProjectionRepository.open(
    storeURL: fixture.storeURL,
    projectionLimit: 20,
    fetchBatchSize: 8,
    referenceDate: fixture.referenceDate,
    timeZone: fixture.timeZone,
    queryAudit: audit
  )
  defer { try? repository.close() }

  #expect(
    try await repository.rootSnapshot()
      == TrackerRootSnapshot(
        library: fixture.expectedLibrary,
        enjoying: fixture.expectedEnjoying,
        logbook: fixture.expectedLogbook
      )
  )
  #expect(recorder.reads == [.root])
}

@Test func rootSnapshotFetchesOnlyMediaMissingFromTheVisibleLibraryWindow() async throws {
  let fixture = try CoreDataTrackerProjectionFixture()
  defer { fixture.remove() }
  try fixture.insertCanonicalRows()
  try fixture.insertNewerRows()
  try fixture.archiveCanonicalItem()
  let audit = CoreDataTrackerProjectionQueryAudit()

  let repository = try CoreDataTrackerProjectionRepository.open(
    storeURL: fixture.storeURL,
    projectionLimit: 20,
    fetchBatchSize: 8,
    referenceDate: fixture.referenceDate,
    timeZone: fixture.timeZone,
    queryAudit: audit
  )
  defer { try? repository.close() }

  let root = try await repository.rootSnapshot()
  let fetches = audit.fetches

  #expect(root.library.recentlyActive.count == 1)
  #expect(root.enjoying.inProgress.count == 2)
  #expect(root.enjoying.inProgress.contains { $0.id == fixture.session.id })
  #expect(
    fetches.map(\.entityName)
      == ["LibraryItem", "TrackingSession", "LibraryItem", "LogEvent", "LogEvent"]
  )
  #expect(fetches[2].fetchLimit == 2)
  #expect(fetches[2].predicateFormat.contains("id IN"))
  #expect(fetches[2].predicateFormat.contains(fixture.item.id.rawValue.uuidString))
}

@Test func mixedLogOccurrencesUseStoreNeutralOrderingInsideTheBoundedWindow() async throws {
  let fixture = try CoreDataTrackerProjectionFixture()
  defer { fixture.remove() }
  try fixture.insertCanonicalRows()
  try fixture.insertMixedOccurrenceRows()

  let repository = try CoreDataTrackerProjectionRepository.open(
    storeURL: fixture.storeURL,
    projectionLimit: 3,
    fetchBatchSize: 2,
    referenceDate: fixture.referenceDate,
    timeZone: fixture.timeZone
  )
  defer { try? repository.close() }

  #expect(
    try await repository.logbook().sections.flatMap(\.entries).map(\.id)
      == [fixture.logEntry.id, fixture.localDateLog.id, fixture.backdatedLog.id]
  )
}

@Test func destinationFetchesApplyBoundsAndFilteringAtSQLiteRequestTime() throws {
  let requests = CoreDataTrackerProjectionRepository.destinationFetchRequests(
    projectionLimit: 3,
    fetchBatchSize: 2
  )

  let library = try #require(requests[.library])
  #expect(library.entityName == "LibraryItem")
  #expect(library.predicate?.predicateFormat.contains("libraryVisibilityRawValue") == true)
  #expect(library.sortDescriptors?.compactMap(\.key) == ["updatedAt", "id"])

  let enjoying = try #require(requests[.enjoying])
  #expect(enjoying.entityName == "TrackingSession")
  #expect(enjoying.predicate?.predicateFormat.contains("stateRawValue") == true)
  #expect(enjoying.sortDescriptors?.compactMap(\.key) == ["createdAt", "id"])

  let logbookInstant = try #require(requests[.logbookInstant])
  #expect(logbookInstant.entityName == "LogEvent")
  #expect(logbookInstant.predicate?.predicateFormat.contains("occurrenceKindRawValue") == true)
  #expect(
    logbookInstant.sortDescriptors?.compactMap(\.key) == ["occurredAt", "recordedAt", "id"]
  )

  let logbookLocalDate = try #require(requests[.logbookLocalDate])
  #expect(logbookLocalDate.entityName == "LogEvent")
  #expect(logbookLocalDate.predicate?.predicateFormat.contains("occurrenceKindRawValue") == true)
  #expect(
    logbookLocalDate.sortDescriptors?.compactMap(\.key)
      == ["localDateYear", "localDateMonth", "localDateDay", "recordedAt", "id"]
  )

  for request in requests.values {
    #expect(request.predicate != nil)
    #expect(request.sortDescriptors?.isEmpty == false)
    #expect(request.fetchLimit == 3)
    #expect(request.fetchBatchSize == 2)
    #expect(request.resultType == .dictionaryResultType)
    #expect(request.propertiesToFetch?.contains { ($0 as? String) == "objectID" } == true)
  }
}

@Test func enjoyingHydrationRejectsAMissingReferencedLibraryItem() throws {
  let itemID = UUID(uuidString: "00000000-0000-0000-0000-00000000CF01")!

  #expect(throws: CoreDataTrackerProjectionRepositoryError.corruptStore) {
    try CoreDataTrackerProjectionRepository.libraryItemsByID(
      rows: [],
      expectedIDs: [itemID]
    )
  }
}

@Test func enjoyingHydrationRejectsDuplicateReferencedLibraryItems() throws {
  let itemID = UUID(uuidString: "00000000-0000-0000-0000-00000000CF02")!
  let row = trackerLibraryItemRow(id: itemID)

  #expect(throws: CoreDataTrackerProjectionRepositoryError.corruptStore) {
    try CoreDataTrackerProjectionRepository.libraryItemsByID(
      rows: [row, row],
      expectedIDs: [itemID]
    )
  }
}

@Test func stableIDDetailsRemainAvailableOutsideBoundedDestinationWindows() async throws {
  let fixture = try CoreDataTrackerProjectionFixture()
  defer { fixture.remove() }
  try fixture.insertCanonicalRows()
  try fixture.insertNewerRows()

  let repository = try CoreDataTrackerProjectionRepository.open(
    storeURL: fixture.storeURL,
    projectionLimit: 1,
    fetchBatchSize: 1,
    referenceDate: fixture.referenceDate,
    timeZone: fixture.timeZone
  )
  defer { try? repository.close() }

  #expect(try await repository.libraryHome().recentlyActive.map(\.id) != [fixture.item.id])
  #expect(try await repository.enjoying().inProgress.map(\.id) != [fixture.session.id])
  #expect(
    try await repository.logbook().sections.flatMap(\.entries).map(\.id)
      != [fixture.logEntry.id]
  )

  #expect(
    try await repository.libraryItemDetail(id: fixture.item.id)
      == LibraryItemDetailSnapshot(item: fixture.item, currentSession: fixture.session)
  )
  #expect(try await repository.trackingSessionDetail(id: fixture.session.id) == fixture.session)
  #expect(try await repository.logEventDetail(id: fixture.logEntry.id) == fixture.logEntry)
}

@Test func oneProjectionSnapshotCannotStraddleAConcurrentCommit() async throws {
  let fixture = try CoreDataTrackerProjectionFixture()
  defer { fixture.remove() }
  try fixture.insertCanonicalRows()
  let writerBarrier = ProjectionWriterBarrier()
  let writer = Task.detached {
    writerBarrier.waitToCommit()
    try fixture.insertNewerRows()
  }
  defer { writerBarrier.allowCommit.signal() }
  #expect(await projectionSignalArrives(writerBarrier.writerReady))

  let repository = try CoreDataTrackerProjectionRepository.open(
    storeURL: fixture.storeURL,
    projectionLimit: 20,
    fetchBatchSize: 4,
    referenceDate: fixture.referenceDate,
    timeZone: fixture.timeZone
  )
  defer { try? repository.close() }
  let pinned = try repository.makeProjectionSnapshot()
  defer { try? pinned.close() }

  let libraryBeforeCommit = try await pinned.libraryHome()
  let enjoyingBeforeCommit = try await pinned.enjoying()
  let logbookBeforeCommit = try await pinned.logbook()
  writerBarrier.allowCommit.signal()
  try await writer.value

  #expect(try await pinned.libraryHome() == libraryBeforeCommit)
  #expect(try await pinned.enjoying() == enjoyingBeforeCommit)
  #expect(try await pinned.logbook() == logbookBeforeCommit)

  let fresh = try repository.makeProjectionSnapshot()
  defer { try? fresh.close() }
  #expect(try await fresh.libraryHome() != libraryBeforeCommit)
  #expect(try await fresh.enjoying() != enjoyingBeforeCommit)
  #expect(try await fresh.logbook() != logbookBeforeCommit)
}

@Test func rootSnapshotRemainsPreCommitWhenCommitLandsAfterFirstFetch() async throws {
  let fixture = try CoreDataTrackerProjectionFixture()
  defer { fixture.remove() }
  try fixture.insertCanonicalRows()
  let barrier = RootProjectionFetchCompletionBarrier()
  let audit = CoreDataTrackerProjectionQueryAudit(
    onFetchCompleted: { barrier.observeCompleted(fetch: $0) }
  )
  let repository = try CoreDataTrackerProjectionRepository.open(
    storeURL: fixture.storeURL,
    projectionLimit: 20,
    fetchBatchSize: 4,
    referenceDate: fixture.referenceDate,
    timeZone: fixture.timeZone,
    queryAudit: audit
  )
  defer { try? repository.close() }

  let rootRead = Task.detached {
    try await repository.rootSnapshot()
  }
  defer { barrier.allowFollowingFetches.signal() }
  #expect(await projectionSignalArrives(barrier.firstFetchCompleted))
  #expect(audit.fetches.map(\.entityName) == ["LibraryItem"])
  try fixture.insertNewerRows()

  let postCommitRepository = try CoreDataTrackerProjectionRepository.open(
    storeURL: fixture.storeURL,
    projectionLimit: 20,
    fetchBatchSize: 4,
    referenceDate: fixture.referenceDate,
    timeZone: fixture.timeZone
  )
  defer { try? postCommitRepository.close() }
  let postCommitRoot = try await postCommitRepository.rootSnapshot()
  barrier.allowFollowingFetches.signal()

  let root = try await rootRead.value
  let preCommitRoot = TrackerRootSnapshot(
    library: fixture.expectedLibrary,
    enjoying: fixture.expectedEnjoying,
    logbook: fixture.expectedLogbook
  )
  #expect(postCommitRoot != preCommitRoot)
  #expect(root == preCommitRoot)
  #expect(audit.fetches.map(\.entityName).starts(with: ["LibraryItem", "TrackingSession"]))
}

@Test func preCancelledProjectionReadThrowsWithoutPoisoningTheRepository() async throws {
  let fixture = try CoreDataTrackerProjectionFixture()
  defer { fixture.remove() }
  try fixture.insertCanonicalRows()
  let audit = CoreDataTrackerProjectionQueryAudit()
  let barrier = PreCancelledReadBarrier()

  let repository = try CoreDataTrackerProjectionRepository.open(
    storeURL: fixture.storeURL,
    projectionLimit: 20,
    fetchBatchSize: 8,
    referenceDate: fixture.referenceDate,
    timeZone: fixture.timeZone,
    queryAudit: audit
  )
  defer { try? repository.close() }

  let cancelledRead = Task.detached {
    barrier.pauseBeforeRead()
    return try await repository.libraryHome()
  }
  #expect(await projectionSignalArrives(barrier.readStarted))
  cancelledRead.cancel()
  barrier.allowRead.signal()

  await #expect(throws: CancellationError.self) {
    try await cancelledRead.value
  }
  #expect(audit.fetches.isEmpty)
  #expect(try await repository.libraryHome() == fixture.expectedLibrary)
}

@Test func cancellationWhileQueuedForSnapshotLockSkipsTheReadAndKeepsSnapshotUsable()
  async throws
{
  let fixture = try CoreDataTrackerProjectionFixture()
  defer { fixture.remove() }
  try fixture.insertCanonicalRows()
  let barrier = ProjectionReadBarrier()
  let audit = CoreDataTrackerProjectionQueryAudit(
    onFetch: { barrier.observe(fetch: $0) },
    onReadReady: { barrier.observe(read: $0) }
  )

  let repository = try CoreDataTrackerProjectionRepository.open(
    storeURL: fixture.storeURL,
    projectionLimit: 20,
    fetchBatchSize: 8,
    referenceDate: fixture.referenceDate,
    timeZone: fixture.timeZone,
    queryAudit: audit
  )
  defer { try? repository.close() }
  let snapshot = try repository.makeProjectionSnapshot()
  defer { try? snapshot.close() }

  let lockingRead = Task.detached { try await snapshot.libraryHome() }
  #expect(await projectionSignalArrives(barrier.firstFetchStarted))

  let queuedRead = Task.detached { try await snapshot.enjoying() }
  #expect(await projectionSignalArrives(barrier.enjoyingReadReady))
  queuedRead.cancel()
  barrier.allowFirstFetch.signal()

  #expect(try await lockingRead.value == fixture.expectedLibrary)
  await #expect(throws: CancellationError.self) {
    try await queuedRead.value
  }
  #expect(audit.fetches.map(\.entityName) == ["LibraryItem"])
  #expect(try await snapshot.enjoying() == fixture.expectedEnjoying)
}

@Test func closeAndReopenPreserveExactIDsWithoutAnEmptyStoreFallback() async throws {
  let fixture = try CoreDataTrackerProjectionFixture()
  defer { fixture.remove() }
  try fixture.insertCanonicalRows()

  let first = try CoreDataTrackerProjectionRepository.open(
    storeURL: fixture.storeURL,
    referenceDate: fixture.referenceDate,
    timeZone: fixture.timeZone
  )
  #expect(try await first.libraryItemDetail(id: fixture.item.id)?.item.id == fixture.item.id)
  #expect(try await first.trackingSessionDetail(id: fixture.session.id)?.id == fixture.session.id)
  #expect(try await first.logEventDetail(id: fixture.logEntry.id)?.id == fixture.logEntry.id)
  let firstSnapshot = try first.makeProjectionSnapshot()
  #expect(firstSnapshot.isOpen)
  try first.close()
  #expect(firstSnapshot.isOpen == false)

  await #expect(throws: CoreDataTrackerProjectionRepositoryError.storeClosed) {
    try await first.libraryHome()
  }

  let reopened = try CoreDataTrackerProjectionRepository.open(
    storeURL: fixture.storeURL,
    referenceDate: fixture.referenceDate,
    timeZone: fixture.timeZone
  )
  defer { try? reopened.close() }
  #expect(try await reopened.libraryItemDetail(id: fixture.item.id)?.item.id == fixture.item.id)
  #expect(
    try await reopened.trackingSessionDetail(id: fixture.session.id)?.id == fixture.session.id
  )
  #expect(try await reopened.logEventDetail(id: fixture.logEntry.id)?.id == fixture.logEntry.id)

  let missingURL = fixture.directory.appending(path: "missing.sqlite")
  #expect(throws: CoreDataTrackerProjectionRepositoryError.unableToOpen) {
    try CoreDataTrackerProjectionRepository.open(
      storeURL: missingURL,
      referenceDate: fixture.referenceDate,
      timeZone: fixture.timeZone
    )
  }
}

private final class CoreDataTrackerProjectionFixture: @unchecked Sendable {
  let directory: URL
  let storeURL: URL
  let referenceDate = Date(timeIntervalSince1970: 1_784_134_800)
  let timeZone = TimeZone(secondsFromGMT: 0)!

  let item = MediaSummary(
    id: LibraryItemID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-00000000C101")!),
    title: "A Quiet Orbit",
    subtitle: "Just Enjoying",
    detail: "Started",
    kind: .book,
    progressFraction: nil,
    assetName: "quiet-orbit",
    trackingLifecycleRevision: 2
  )
  lazy var session = TrackingSessionSummary(
    id: TrackingSessionID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-00000000C201")!),
    media: item,
    mode: .justEnjoying,
    state: .active,
    startDate: referenceDate.addingTimeInterval(-7_200),
    lifecycleRevision: 3,
    progressBasis: .emptyV1
  )
  lazy var logEntry = LogbookEntry(
    id: LogEventID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-00000000C301")!),
    itemID: item.id,
    title: item.title,
    eventDescription: "Started reading",
    legacyOccurredAt: referenceDate.addingTimeInterval(-3_600),
    recordedAt: referenceDate.addingTimeInterval(-3_500),
    kind: item.kind,
    assetName: item.assetName
  )
  lazy var localDateLog = LogbookEntry(
    id: LogEventID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-00000000C303")!),
    itemID: item.id,
    title: item.title,
    eventDescription: "Read on July 15",
    occurrence: .localDate(
      LocalDate(year: 2026, month: 7, day: 15)!,
      selectedIn: TimeZoneID(rawValue: "GMT")!
    ),
    recordedAt: referenceDate.addingTimeInterval(-7_200),
    kind: item.kind,
    assetName: item.assetName
  )
  lazy var backdatedLog = LogbookEntry(
    id: LogEventID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-00000000C304")!),
    itemID: item.id,
    title: item.title,
    eventDescription: "Backdated reading",
    legacyOccurredAt: referenceDate.addingTimeInterval(-18_000),
    recordedAt: referenceDate.addingTimeInterval(-10),
    kind: item.kind,
    assetName: item.assetName
  )

  lazy var expectedLibrary = LibraryHomeSnapshot(
    upNext: nil,
    lists: [],
    recentlyActive: [item]
  )
  lazy var expectedEnjoying = EnjoyingSnapshot(
    continueItem: nil,
    inProgress: [session],
    paused: []
  )
  lazy var expectedLogbook = LogbookSnapshot(
    sections: [
      LogbookSection(id: "2026-07-15", title: "Today", entries: [logEntry])
    ],
    monthSummary: "1 entry in July",
    yearSummary: "1 entry in 2026"
  )

  init() throws {
    directory = FileManager.default.temporaryDirectory.appending(
      path: "DownTimedTrackerProjectionTests-\(UUID().uuidString)",
      directoryHint: .isDirectory
    )
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    storeURL = directory.appending(path: "tracker.sqlite")
  }

  func insertCanonicalRows() throws {
    let model = try CoreDataTrackerModelAudit.loadCheckedInModel()
    let stack = try CoreDataStoreStack.open(model: model, url: storeURL, readOnly: false)
    do {
      let context = stack.context
      try context.performAndWait {
        let storedItem = NSEntityDescription.insertNewObject(
          forEntityName: "LibraryItem",
          into: context
        )
        storedItem.setValue(item.id.rawValue, forKey: "id")
        storedItem.setValue(item.title, forKey: "title")
        storedItem.setValue(item.subtitle, forKey: "subtitle")
        storedItem.setValue(item.detail, forKey: "detail")
        storedItem.setValue(item.kind.rawValue, forKey: "kindRawValue")
        storedItem.setValue(LibraryVisibility.active.rawValue, forKey: "libraryVisibilityRawValue")
        storedItem.setValue(item.progressFraction, forKey: "progressFraction")
        storedItem.setValue(item.assetName, forKey: "assetName")
        storedItem.setValue(item.trackingLifecycleRevision, forKey: "trackingLifecycleRevision")
        storedItem.setValue(referenceDate.addingTimeInterval(-8_000), forKey: "createdAt")
        storedItem.setValue(referenceDate.addingTimeInterval(-100), forKey: "updatedAt")

        let storedSession = NSEntityDescription.insertNewObject(
          forEntityName: "TrackingSession",
          into: context
        )
        storedSession.setValue(session.id.rawValue, forKey: "id")
        storedSession.setValue(item.id.rawValue, forKey: "itemID")
        storedSession.setValue(session.mode.rawValue, forKey: "modeRawValue")
        storedSession.setValue(session.state.rawValue, forKey: "stateRawValue")
        storedSession.setValue(session.startDate, forKey: "startDate")
        storedSession.setValue(session.lifecycleRevision, forKey: "lifecycleRevision")
        storedSession.setValue(
          session.progressBasis.revision,
          forKey: "progressProjectionRevision"
        )
        storedSession.setValue(
          session.progressBasis.digest.rawValue,
          forKey: "progressProjectionDigest"
        )
        storedSession.setValue(referenceDate.addingTimeInterval(-7_200), forKey: "createdAt")
        storedSession.setValue(referenceDate.addingTimeInterval(-50), forKey: "updatedAt")

        let storedLog = NSEntityDescription.insertNewObject(
          forEntityName: "LogEvent",
          into: context
        )
        storedLog.setValue(logEntry.id.rawValue, forKey: "id")
        storedLog.setValue(logEntry.itemID.rawValue, forKey: "itemID")
        storedLog.setValue(logEntry.title, forKey: "title")
        storedLog.setValue(logEntry.eventDescription, forKey: "eventDescription")
        storedLog.setValue("instant", forKey: "occurrenceKindRawValue")
        if case .instant(let occurredAt) = logEntry.occurrence {
          storedLog.setValue(occurredAt, forKey: "occurredAt")
        }
        storedLog.setValue(logEntry.recordedAt, forKey: "recordedAt")
        storedLog.setValue(logEntry.kind.rawValue, forKey: "kindRawValue")
        storedLog.setValue(logEntry.assetName, forKey: "assetName")
        try context.save()
      }
      try stack.close()
    } catch {
      try? stack.close()
      throw error
    }
  }

  func insertNewerRows() throws {
    let model = try CoreDataTrackerModelAudit.loadCheckedInModel()
    let stack = try CoreDataStoreStack.open(model: model, url: storeURL, readOnly: false)
    do {
      let context = stack.context
      try context.performAndWait {
        let itemID = UUID(uuidString: "00000000-0000-0000-0000-00000000C102")!
        let storedItem = NSEntityDescription.insertNewObject(
          forEntityName: "LibraryItem",
          into: context
        )
        storedItem.setValue(itemID, forKey: "id")
        storedItem.setValue("Newest Item", forKey: "title")
        storedItem.setValue("Just Enjoying", forKey: "subtitle")
        storedItem.setValue("Started", forKey: "detail")
        storedItem.setValue(ContentKind.movie.rawValue, forKey: "kindRawValue")
        storedItem.setValue(LibraryVisibility.active.rawValue, forKey: "libraryVisibilityRawValue")
        storedItem.setValue(nil, forKey: "progressFraction")
        storedItem.setValue("newest-item", forKey: "assetName")
        storedItem.setValue(0, forKey: "trackingLifecycleRevision")
        storedItem.setValue(referenceDate.addingTimeInterval(-20), forKey: "createdAt")
        storedItem.setValue(referenceDate.addingTimeInterval(-10), forKey: "updatedAt")

        let storedSession = NSEntityDescription.insertNewObject(
          forEntityName: "TrackingSession",
          into: context
        )
        storedSession.setValue(
          UUID(uuidString: "00000000-0000-0000-0000-00000000C202")!,
          forKey: "id"
        )
        storedSession.setValue(itemID, forKey: "itemID")
        storedSession.setValue(TrackingMode.justEnjoying.rawValue, forKey: "modeRawValue")
        storedSession.setValue(TrackingSessionState.active.rawValue, forKey: "stateRawValue")
        storedSession.setValue(referenceDate.addingTimeInterval(-20), forKey: "startDate")
        storedSession.setValue(0, forKey: "lifecycleRevision")
        storedSession.setValue(0, forKey: "progressProjectionRevision")
        storedSession.setValue(
          ProgressProjectionDigest.emptyV1.rawValue,
          forKey: "progressProjectionDigest"
        )
        storedSession.setValue(referenceDate.addingTimeInterval(-20), forKey: "createdAt")
        storedSession.setValue(referenceDate.addingTimeInterval(-10), forKey: "updatedAt")

        let storedLog = NSEntityDescription.insertNewObject(
          forEntityName: "LogEvent",
          into: context
        )
        storedLog.setValue(
          UUID(uuidString: "00000000-0000-0000-0000-00000000C302")!,
          forKey: "id"
        )
        storedLog.setValue(itemID, forKey: "itemID")
        storedLog.setValue("Newest Item", forKey: "title")
        storedLog.setValue("Logged newest item", forKey: "eventDescription")
        storedLog.setValue("instant", forKey: "occurrenceKindRawValue")
        storedLog.setValue(referenceDate.addingTimeInterval(-20), forKey: "occurredAt")
        storedLog.setValue(referenceDate.addingTimeInterval(-10), forKey: "recordedAt")
        storedLog.setValue(ContentKind.movie.rawValue, forKey: "kindRawValue")
        storedLog.setValue("newest-item", forKey: "assetName")
        try context.save()
      }
      try stack.close()
    } catch {
      try? stack.close()
      throw error
    }
  }

  func archiveCanonicalItem() throws {
    let model = try CoreDataTrackerModelAudit.loadCheckedInModel()
    let stack = try CoreDataStoreStack.open(model: model, url: storeURL, readOnly: false)
    do {
      let context = stack.context
      try context.performAndWait {
        let request = NSFetchRequest<NSManagedObject>(entityName: "LibraryItem")
        request.predicate = NSPredicate(format: "id == %@", item.id.rawValue as CVarArg)
        request.fetchLimit = 2
        let rows = try context.fetch(request)
        guard rows.count == 1, let storedItem = rows.first else {
          throw CoreDataTrackerProjectionRepositoryError.corruptStore
        }
        storedItem.setValue(
          LibraryVisibility.archived.rawValue,
          forKey: "libraryVisibilityRawValue"
        )
        try context.save()
      }
      try stack.close()
    } catch {
      try? stack.close()
      throw error
    }
  }

  func insertMixedOccurrenceRows() throws {
    let model = try CoreDataTrackerModelAudit.loadCheckedInModel()
    let stack = try CoreDataStoreStack.open(model: model, url: storeURL, readOnly: false)
    do {
      let context = stack.context
      try context.performAndWait {
        for entry in [localDateLog, backdatedLog] {
          let storedLog = NSEntityDescription.insertNewObject(
            forEntityName: "LogEvent",
            into: context
          )
          storedLog.setValue(entry.id.rawValue, forKey: "id")
          storedLog.setValue(entry.itemID.rawValue, forKey: "itemID")
          storedLog.setValue(entry.title, forKey: "title")
          storedLog.setValue(entry.eventDescription, forKey: "eventDescription")
          switch entry.occurrence {
          case .instant(let occurredAt):
            storedLog.setValue("instant", forKey: "occurrenceKindRawValue")
            storedLog.setValue(occurredAt, forKey: "occurredAt")
          case .localDate(let localDate, let selectedTimeZone):
            storedLog.setValue("localDate", forKey: "occurrenceKindRawValue")
            storedLog.setValue(localDate.year, forKey: "localDateYear")
            storedLog.setValue(localDate.month, forKey: "localDateMonth")
            storedLog.setValue(localDate.day, forKey: "localDateDay")
            storedLog.setValue(selectedTimeZone.rawValue, forKey: "selectedTimeZoneID")
          }
          storedLog.setValue(entry.recordedAt, forKey: "recordedAt")
          storedLog.setValue(entry.kind.rawValue, forKey: "kindRawValue")
          storedLog.setValue(entry.assetName, forKey: "assetName")
        }
        try context.save()
      }
      try stack.close()
    } catch {
      try? stack.close()
      throw error
    }
  }

  func remove() {
    try? FileManager.default.removeItem(at: directory)
  }
}

private func trackerLibraryItemRow(id: UUID) -> NSDictionary {
  [
    "id": id,
    "title": "Duplicate",
    "subtitle": "Just Enjoying",
    "detail": "Started",
    "kindRawValue": ContentKind.book.rawValue,
    "assetName": "duplicate",
    "trackingLifecycleRevision": 0,
  ] as NSDictionary
}

private final class ProjectionReadBarrier: @unchecked Sendable {
  let firstFetchStarted = DispatchSemaphore(value: 0)
  let allowFirstFetch = DispatchSemaphore(value: 0)
  let enjoyingReadReady = DispatchSemaphore(value: 0)

  private let lock = NSLock()
  private var blockedFirstFetch = false

  func observe(fetch: CoreDataTrackerProjectionFetchAudit) {
    let shouldBlock = lock.withLock {
      guard fetch.entityName == "LibraryItem", !blockedFirstFetch else { return false }
      blockedFirstFetch = true
      return true
    }
    guard shouldBlock else { return }
    firstFetchStarted.signal()
    allowFirstFetch.wait()
  }

  func observe(read: CoreDataTrackerProjectionRead) {
    if read == .enjoying {
      enjoyingReadReady.signal()
    }
  }
}

private final class RootProjectionFetchCompletionBarrier: @unchecked Sendable {
  let firstFetchCompleted = DispatchSemaphore(value: 0)
  let allowFollowingFetches = DispatchSemaphore(value: 0)

  private let lock = NSLock()
  private var blockedFirstFetch = false

  func observeCompleted(fetch: CoreDataTrackerProjectionFetchAudit) {
    let shouldBlock = lock.withLock {
      guard fetch.entityName == "LibraryItem", !blockedFirstFetch else { return false }
      blockedFirstFetch = true
      return true
    }
    guard shouldBlock else { return }
    firstFetchCompleted.signal()
    allowFollowingFetches.wait()
  }
}

private final class ProjectionReadRecorder: @unchecked Sendable {
  private let lock = NSLock()
  private var recordedReads: [CoreDataTrackerProjectionRead] = []

  var reads: [CoreDataTrackerProjectionRead] {
    lock.withLock { recordedReads }
  }

  func record(_ read: CoreDataTrackerProjectionRead) {
    lock.withLock {
      recordedReads.append(read)
    }
  }
}

private final class PreCancelledReadBarrier: @unchecked Sendable {
  let readStarted = DispatchSemaphore(value: 0)
  let allowRead = DispatchSemaphore(value: 0)

  func pauseBeforeRead() {
    readStarted.signal()
    allowRead.wait()
  }
}

private final class ProjectionWriterBarrier: @unchecked Sendable {
  let writerReady = DispatchSemaphore(value: 0)
  let allowCommit = DispatchSemaphore(value: 0)

  func waitToCommit() {
    writerReady.signal()
    allowCommit.wait()
  }
}

private func projectionSignalArrives(_ semaphore: DispatchSemaphore) async -> Bool {
  await Task.detached {
    projectionSignalArrivesSynchronously(semaphore)
  }.value
}

private func projectionSignalArrivesSynchronously(_ semaphore: DispatchSemaphore) -> Bool {
  semaphore.wait(timeout: .now() + 5) == .success
}
