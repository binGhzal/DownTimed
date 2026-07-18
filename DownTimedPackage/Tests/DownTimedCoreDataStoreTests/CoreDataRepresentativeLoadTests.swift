import CoreData
import DownTimedApplication
import DownTimedDomain
import Foundation
import Testing

@testable import DownTimedCoreDataStore

@Test func representativeSQLiteLoadKeepsProjectionWindowsBounded() async throws {
  let fixture = try RepresentativeCoreDataLoadFixture(rowCount: 10_000)
  defer { fixture.remove() }
  try fixture.populate()
  let audit = CoreDataTrackerProjectionQueryAudit()

  let repository = try CoreDataTrackerProjectionRepository.open(
    storeURL: fixture.storeURL,
    projectionLimit: 500,
    fetchBatchSize: 50,
    referenceDate: fixture.referenceDate,
    timeZone: fixture.timeZone,
    queryAudit: audit
  )
  defer { try? repository.close() }

  let root = try await repository.rootSnapshot()
  let rootFetches = audit.fetches
  let library = root.library
  let enjoying = root.enjoying
  let logbook = root.logbook

  #expect(library.recentlyActive.count == 500)
  #expect(enjoying.inProgress.count + enjoying.paused.count == 500)
  #expect(logbook.sections.flatMap(\.entries).count == 500)
  #expect(logbook.monthSummary == "10000 entries in July")
  #expect(logbook.yearSummary == "10000 entries in 2026")
  #expect(rootFetches.count == 4)
  #expect(
    rootFetches.map(\.entityName)
      == ["LibraryItem", "TrackingSession", "LogEvent", "LogEvent"]
  )
  #expect(rootFetches.allSatisfy { $0.fetchLimit == 500 })

  #expect(library.recentlyActive.map(\.id) == fixture.latestLibraryWindow(limit: 500))
  #expect(
    logbook.sections.flatMap(\.entries).map(\.id) == fixture.latestLogbookWindow(limit: 500)
  )

  #expect(
    try await repository.libraryItemDetail(id: fixture.oldestItem.id)?.item == fixture.oldestItem)
  #expect(
    try await repository.trackingSessionDetail(id: fixture.oldestSession.id)
      == fixture.oldestSession
  )
  #expect(try await repository.logEventDetail(id: fixture.oldestLog.id) == fixture.oldestLog)
}

@Test func enjoyingProjectionUsesTwoBoundedSQLiteFetchesAtDefaultWindow() async throws {
  let fixture = try RepresentativeCoreDataLoadFixture(rowCount: 10_000)
  defer { fixture.remove() }
  try fixture.populate()
  let audit = CoreDataTrackerProjectionQueryAudit()

  let repository = try CoreDataTrackerProjectionRepository.open(
    storeURL: fixture.storeURL,
    projectionLimit: 500,
    fetchBatchSize: 50,
    referenceDate: fixture.referenceDate,
    timeZone: fixture.timeZone,
    queryAudit: audit
  )
  defer { try? repository.close() }

  let enjoying = try await repository.enjoying()
  let fetches = audit.fetches

  #expect(enjoying.inProgress.count + enjoying.paused.count == 500)
  #expect(fetches.count == 2)
  #expect(fetches.map(\.entityName) == ["TrackingSession", "LibraryItem"])
  #expect(fetches[0].fetchLimit == 500)
  #expect(fetches[1].fetchLimit == 501)
  #expect(fetches[1].predicateFormat.contains("id IN"))
}

private final class RepresentativeCoreDataLoadFixture: @unchecked Sendable {
  let directory: URL
  let storeURL: URL
  let rowCount: Int
  let timeZone = TimeZone(secondsFromGMT: 0)!
  let referenceDate = Date(timeIntervalSince1970: 1_784_134_800)

  init(rowCount: Int) throws {
    self.rowCount = rowCount
    directory = FileManager.default.temporaryDirectory.appending(
      path: "DownTimedRepresentativeCoreDataLoad-\(UUID().uuidString)",
      directoryHint: .isDirectory
    )
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    storeURL = directory.appending(path: "representative.sqlite")
  }

  var oldestItem: MediaSummary {
    item(at: 0)
  }

  var oldestSession: TrackingSessionSummary {
    session(at: 0)
  }

  var oldestLog: LogbookEntry {
    log(at: 0)
  }

  func latestLibraryWindow(limit: Int) -> [LibraryItemID] {
    (rowCount - limit..<rowCount).map { itemID(at: $0) }
  }

  func latestLogbookWindow(limit: Int) -> [LogEventID] {
    (rowCount - limit..<rowCount).reversed().map { logID(at: $0) }
  }

  func populate() throws {
    let model = try CoreDataTrackerModelAudit.loadCheckedInModel()
    let stack = try CoreDataStoreStack.open(model: model, url: storeURL, readOnly: false)
    do {
      let context = stack.context
      try context.performAndWait {
        for index in 0..<rowCount {
          insertItem(at: index, into: context)
          insertSession(at: index, into: context)
          insertLog(at: index, into: context)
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

  private func insertItem(at index: Int, into context: NSManagedObjectContext) {
    let item = item(at: index)
    let orderDate = orderingDate(at: index)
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
    storedItem.setValue(orderDate, forKey: "createdAt")
    storedItem.setValue(orderDate, forKey: "updatedAt")
  }

  private func insertSession(at index: Int, into context: NSManagedObjectContext) {
    let session = session(at: index)
    let orderDate = orderingDate(at: index)
    let storedSession = NSEntityDescription.insertNewObject(
      forEntityName: "TrackingSession",
      into: context
    )
    storedSession.setValue(session.id.rawValue, forKey: "id")
    storedSession.setValue(session.itemID.rawValue, forKey: "itemID")
    storedSession.setValue(session.mode.rawValue, forKey: "modeRawValue")
    storedSession.setValue(session.state.rawValue, forKey: "stateRawValue")
    storedSession.setValue(session.startDate, forKey: "startDate")
    storedSession.setValue(session.lifecycleRevision, forKey: "lifecycleRevision")
    storedSession.setValue(session.progressBasis.revision, forKey: "progressProjectionRevision")
    storedSession.setValue(
      session.progressBasis.digest.rawValue,
      forKey: "progressProjectionDigest"
    )
    storedSession.setValue(orderDate, forKey: "createdAt")
    storedSession.setValue(orderDate, forKey: "updatedAt")
  }

  private func insertLog(at index: Int, into context: NSManagedObjectContext) {
    let entry = log(at: index)
    let storedLog = NSEntityDescription.insertNewObject(forEntityName: "LogEvent", into: context)
    storedLog.setValue(entry.id.rawValue, forKey: "id")
    storedLog.setValue(entry.itemID.rawValue, forKey: "itemID")
    storedLog.setValue(entry.title, forKey: "title")
    storedLog.setValue(entry.eventDescription, forKey: "eventDescription")
    storedLog.setValue("instant", forKey: "occurrenceKindRawValue")
    if case .instant(let occurredAt) = entry.occurrence {
      storedLog.setValue(occurredAt, forKey: "occurredAt")
    }
    storedLog.setValue(entry.recordedAt, forKey: "recordedAt")
    storedLog.setValue(entry.kind.rawValue, forKey: "kindRawValue")
    storedLog.setValue(entry.assetName, forKey: "assetName")
  }

  private func item(at index: Int) -> MediaSummary {
    MediaSummary(
      id: itemID(at: index),
      title: "Representative Item \(index)",
      subtitle: "Just Enjoying",
      detail: "Started",
      kind: .book,
      progressFraction: nil,
      assetName: "representative-item-\(index)",
      trackingLifecycleRevision: index
    )
  }

  private func session(at index: Int) -> TrackingSessionSummary {
    TrackingSessionSummary(
      id: sessionID(at: index),
      media: item(at: index),
      mode: .justEnjoying,
      state: index.isMultiple(of: 2) ? .active : .paused,
      startDate: orderingDate(at: index),
      lifecycleRevision: index,
      progressBasis: .emptyV1
    )
  }

  private func log(at index: Int) -> LogbookEntry {
    let occurrence = orderingDate(at: index)
    return LogbookEntry(
      id: logID(at: index),
      itemID: itemID(at: index),
      title: "Representative Item \(index)",
      eventDescription: "Logged item \(index)",
      legacyOccurredAt: occurrence,
      recordedAt: occurrence,
      kind: .book,
      assetName: "representative-item-\(index)"
    )
  }

  private func orderingDate(at index: Int) -> Date {
    referenceDate.addingTimeInterval(TimeInterval(index - rowCount - 60))
  }

  private func itemID(at index: Int) -> LibraryItemID {
    LibraryItemID(rawValue: stableUUID(namespace: 0xD1, index: index))
  }

  private func sessionID(at index: Int) -> TrackingSessionID {
    TrackingSessionID(rawValue: stableUUID(namespace: 0xD2, index: index))
  }

  private func logID(at index: Int) -> LogEventID {
    LogEventID(rawValue: stableUUID(namespace: 0xD3, index: index))
  }

  private func stableUUID(namespace: Int, index: Int) -> UUID {
    UUID(
      uuidString: String(
        format: "00000000-0000-0000-0000-%02X%010X",
        namespace,
        index
      )
    )!
  }
}
