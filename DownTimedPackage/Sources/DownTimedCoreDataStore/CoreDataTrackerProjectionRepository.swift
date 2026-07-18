import CoreData
import DownTimedApplication
import DownTimedDomain
import Foundation

public enum CoreDataTrackerProjectionRepositoryError: Error, Equatable, Sendable {
  case invalidConfiguration
  case unableToClose
  case unableToOpen
  case readFailed
  case corruptStore
  case storeClosed
}

enum CoreDataTrackerProjectionDestination: Hashable, Sendable {
  case library
  case enjoying
  case logbookInstant
  case logbookLocalDate
}

public final class CoreDataTrackerProjectionRepository: TrackerQuerying, @unchecked Sendable {
  private struct LibraryHomeProjection {
    let snapshot: LibraryHomeSnapshot
    let mediaByID: [UUID: MediaSummary]
  }

  private struct StoredTrackingSession {
    let id: TrackingSessionID
    let itemID: LibraryItemID
    let mode: TrackingMode
    let state: TrackingSessionState
    let startDate: Date
    let lifecycleRevision: Int
    let progressBasis: ProgressProjectionBasis

    func projected(using media: MediaSummary) -> TrackingSessionSummary {
      TrackingSessionSummary(
        id: id,
        media: media.hidingNumericProgress(),
        mode: mode,
        state: state,
        startDate: startDate,
        lifecycleRevision: lifecycleRevision,
        progressBasis: progressBasis
      )
    }
  }

  public final class ProjectionSnapshot: TrackerQuerying, @unchecked Sendable {
    private enum LifecycleState {
      case open
      case closePending
      case closed
    }

    private let stack: CoreDataStoreStack
    private let snapshot: CoreDataQueryGenerationSnapshot
    private let stackCloser: @Sendable () throws -> Void
    private let lifecycleLock = NSLock()
    private var lifecycleState = LifecycleState.open
    private let projectionLimit: Int
    private let fetchBatchSize: Int
    private let referenceDate: Date
    private let timeZone: TimeZone
    private let queryAudit: CoreDataTrackerProjectionQueryAudit?

    init(
      stack: CoreDataStoreStack,
      snapshot: CoreDataQueryGenerationSnapshot,
      projectionLimit: Int,
      fetchBatchSize: Int,
      referenceDate: Date,
      timeZone: TimeZone,
      queryAudit: CoreDataTrackerProjectionQueryAudit?,
      stackCloser: (@Sendable () throws -> Void)? = nil
    ) {
      self.stack = stack
      self.snapshot = snapshot
      self.stackCloser = stackCloser ?? { try stack.close() }
      self.projectionLimit = projectionLimit
      self.fetchBatchSize = fetchBatchSize
      self.referenceDate = referenceDate
      self.timeZone = timeZone
      self.queryAudit = queryAudit
    }

    public var isOpen: Bool {
      withLifecycleLock { lifecycleState == .open }
    }

    public func close() throws {
      try withLifecycleLock {
        guard lifecycleState != .closed else { return }
        do {
          if lifecycleState == .open {
            try snapshot.close()
            lifecycleState = .closePending
          }
          try stackCloser()
          lifecycleState = .closed
        } catch {
          throw CoreDataTrackerProjectionRepositoryError.unableToClose
        }
      }
    }

    public func libraryHome() async throws -> LibraryHomeSnapshot {
      try await read(.library) { [projectionLimit, fetchBatchSize, queryAudit] context in
        try CoreDataTrackerProjectionRepository.libraryHome(
          context: context,
          projectionLimit: projectionLimit,
          fetchBatchSize: fetchBatchSize,
          queryAudit: queryAudit
        )
      }
    }

    public func rootSnapshot() async throws -> TrackerRootSnapshot {
      try await read(.root) {
        [projectionLimit, fetchBatchSize, referenceDate, timeZone, queryAudit] context in
        let library = try CoreDataTrackerProjectionRepository.libraryHomeProjection(
          context: context,
          projectionLimit: projectionLimit,
          fetchBatchSize: fetchBatchSize,
          queryAudit: queryAudit
        )
        let enjoying = try CoreDataTrackerProjectionRepository.enjoying(
          context: context,
          projectionLimit: projectionLimit,
          fetchBatchSize: fetchBatchSize,
          prefetchedMediaByID: library.mediaByID,
          queryAudit: queryAudit
        )
        let logbook = try CoreDataTrackerProjectionRepository.logbook(
          context: context,
          projectionLimit: projectionLimit,
          fetchBatchSize: fetchBatchSize,
          referenceDate: referenceDate,
          timeZone: timeZone,
          queryAudit: queryAudit
        )
        return TrackerRootSnapshot(
          library: library.snapshot,
          enjoying: enjoying,
          logbook: logbook
        )
      }
    }

    public func enjoying() async throws -> EnjoyingSnapshot {
      try await read(.enjoying) { [projectionLimit, fetchBatchSize, queryAudit] context in
        try CoreDataTrackerProjectionRepository.enjoying(
          context: context,
          projectionLimit: projectionLimit,
          fetchBatchSize: fetchBatchSize,
          prefetchedMediaByID: [:],
          queryAudit: queryAudit
        )
      }
    }

    public func logbook() async throws -> LogbookSnapshot {
      try await read(.logbook) {
        [projectionLimit, fetchBatchSize, referenceDate, timeZone, queryAudit] context in
        try CoreDataTrackerProjectionRepository.logbook(
          context: context,
          projectionLimit: projectionLimit,
          fetchBatchSize: fetchBatchSize,
          referenceDate: referenceDate,
          timeZone: timeZone,
          queryAudit: queryAudit
        )
      }
    }

    public func libraryItemDetail(
      id: LibraryItemID
    ) async throws -> LibraryItemDetailSnapshot? {
      try await read(.libraryItemDetail) { context in
        guard
          let item = try CoreDataTrackerProjectionRepository.libraryItem(
            id: id.rawValue,
            context: context,
            queryAudit: queryAudit
          )
        else {
          return nil
        }
        let currentSession = try CoreDataTrackerProjectionRepository.currentSession(
          itemID: id.rawValue,
          context: context,
          queryAudit: queryAudit
        )
        return LibraryItemDetailSnapshot(item: item, currentSession: currentSession)
      }
    }

    public func trackingSessionDetail(
      id: TrackingSessionID
    ) async throws -> TrackingSessionSummary? {
      try await read(.trackingSessionDetail) { context in
        try CoreDataTrackerProjectionRepository.trackingSession(
          id: id.rawValue,
          context: context,
          queryAudit: queryAudit
        )
      }
    }

    public func logEventDetail(id: LogEventID) async throws -> LogbookEntry? {
      try await read(.logEventDetail) { context in
        try CoreDataTrackerProjectionRepository.logEvent(
          id: id.rawValue,
          context: context,
          queryAudit: queryAudit
        )
      }
    }

    private func read<Result: Sendable>(
      _ destination: CoreDataTrackerProjectionRead,
      _ operation: @Sendable (NSManagedObjectContext) throws -> Result
    ) async throws -> Result {
      try Task.checkCancellation()
      queryAudit?.recordReadReady(destination)
      return try withLifecycleLock {
        try Task.checkCancellation()
        guard lifecycleState == .open else {
          throw CoreDataTrackerProjectionRepositoryError.storeClosed
        }
        do {
          let result = try snapshot.perform(operation)
          try Task.checkCancellation()
          return result
        } catch is CancellationError {
          throw CancellationError()
        } catch let error as CoreDataTrackerProjectionRepositoryError {
          throw error
        } catch {
          throw CoreDataTrackerProjectionRepositoryError.readFailed
        }
      }
    }

    private func withLifecycleLock<Result>(_ operation: () throws -> Result) rethrows -> Result {
      lifecycleLock.lock()
      defer { lifecycleLock.unlock() }
      return try operation()
    }

    deinit {
      try? close()
    }
  }

  private final class WeakProjectionSnapshot {
    weak var value: ProjectionSnapshot?

    init(_ value: ProjectionSnapshot) {
      self.value = value
    }
  }

  private let stack: CoreDataStoreStack
  private let lifecycleLock = NSLock()
  private var closed = false
  private var projectionSnapshots: [WeakProjectionSnapshot] = []
  private let model: NSManagedObjectModel
  private let storeURL: URL
  private let projectionLimit: Int
  private let fetchBatchSize: Int
  private let referenceDate: Date
  private let timeZone: TimeZone
  private let queryAudit: CoreDataTrackerProjectionQueryAudit?

  private init(
    stack: CoreDataStoreStack,
    model: NSManagedObjectModel,
    storeURL: URL,
    projectionLimit: Int,
    fetchBatchSize: Int,
    referenceDate: Date,
    timeZone: TimeZone,
    queryAudit: CoreDataTrackerProjectionQueryAudit?
  ) {
    self.stack = stack
    self.model = model
    self.storeURL = storeURL
    self.projectionLimit = projectionLimit
    self.fetchBatchSize = fetchBatchSize
    self.referenceDate = referenceDate
    self.timeZone = timeZone
    self.queryAudit = queryAudit
  }

  public static func open(
    storeURL: URL,
    projectionLimit: Int = 500,
    fetchBatchSize: Int = 50,
    referenceDate: Date = .now,
    timeZone: TimeZone = .current
  ) throws -> CoreDataTrackerProjectionRepository {
    try open(
      storeURL: storeURL,
      projectionLimit: projectionLimit,
      fetchBatchSize: fetchBatchSize,
      referenceDate: referenceDate,
      timeZone: timeZone,
      queryAudit: nil
    )
  }

  static func open(
    storeURL: URL,
    projectionLimit: Int,
    fetchBatchSize: Int,
    referenceDate: Date,
    timeZone: TimeZone,
    queryAudit: CoreDataTrackerProjectionQueryAudit
  ) throws -> CoreDataTrackerProjectionRepository {
    try open(
      storeURL: storeURL,
      projectionLimit: projectionLimit,
      fetchBatchSize: fetchBatchSize,
      referenceDate: referenceDate,
      timeZone: timeZone,
      queryAudit: Optional(queryAudit)
    )
  }

  private static func open(
    storeURL: URL,
    projectionLimit: Int,
    fetchBatchSize: Int,
    referenceDate: Date,
    timeZone: TimeZone,
    queryAudit: CoreDataTrackerProjectionQueryAudit?
  ) throws -> CoreDataTrackerProjectionRepository {
    guard projectionLimit > 0,
      fetchBatchSize > 0,
      referenceDate.timeIntervalSinceReferenceDate.isFinite,
      TimeZoneID(rawValue: timeZone.identifier) != nil
    else {
      throw CoreDataTrackerProjectionRepositoryError.invalidConfiguration
    }
    var isDirectory: ObjCBool = false
    guard FileManager.default.fileExists(atPath: storeURL.path, isDirectory: &isDirectory),
      !isDirectory.boolValue
    else {
      throw CoreDataTrackerProjectionRepositoryError.unableToOpen
    }

    do {
      let model = try CoreDataTrackerModelAudit.loadCheckedInModel()
      let stack = try CoreDataStoreStack.open(model: model, url: storeURL, readOnly: true)
      return CoreDataTrackerProjectionRepository(
        stack: stack,
        model: model,
        storeURL: storeURL,
        projectionLimit: projectionLimit,
        fetchBatchSize: fetchBatchSize,
        referenceDate: referenceDate,
        timeZone: timeZone,
        queryAudit: queryAudit
      )
    } catch let error as CoreDataTrackerProjectionRepositoryError {
      throw error
    } catch {
      throw CoreDataTrackerProjectionRepositoryError.unableToOpen
    }
  }

  public func close() throws {
    lifecycleLock.lock()
    defer { lifecycleLock.unlock() }
    guard !closed else { return }
    do {
      for snapshot in projectionSnapshots.compactMap(\.value) {
        try snapshot.close()
      }
      projectionSnapshots.removeAll()
      try stack.close()
      closed = true
    } catch {
      throw CoreDataTrackerProjectionRepositoryError.unableToClose
    }
  }

  public func makeProjectionSnapshot() throws -> ProjectionSnapshot {
    lifecycleLock.lock()
    defer { lifecycleLock.unlock() }
    guard !closed else {
      throw CoreDataTrackerProjectionRepositoryError.storeClosed
    }
    do {
      let snapshotStack = try CoreDataStoreStack.open(
        model: model,
        url: storeURL,
        readOnly: true
      )
      do {
        let projectionSnapshot = ProjectionSnapshot(
          stack: snapshotStack,
          snapshot: try snapshotStack.makePinnedSnapshot(),
          projectionLimit: projectionLimit,
          fetchBatchSize: fetchBatchSize,
          referenceDate: referenceDate,
          timeZone: timeZone,
          queryAudit: queryAudit
        )
        projectionSnapshots.removeAll { $0.value == nil }
        projectionSnapshots.append(WeakProjectionSnapshot(projectionSnapshot))
        return projectionSnapshot
      } catch {
        try? snapshotStack.close()
        throw error
      }
    } catch let error as CoreDataTrackerProjectionRepositoryError {
      throw error
    } catch {
      throw CoreDataTrackerProjectionRepositoryError.readFailed
    }
  }

  public func libraryHome() async throws -> LibraryHomeSnapshot {
    let snapshot = try makeProjectionSnapshot()
    defer { try? snapshot.close() }
    return try await snapshot.libraryHome()
  }

  public func rootSnapshot() async throws -> TrackerRootSnapshot {
    let snapshot = try makeProjectionSnapshot()
    defer { try? snapshot.close() }
    return try await snapshot.rootSnapshot()
  }

  public func enjoying() async throws -> EnjoyingSnapshot {
    let snapshot = try makeProjectionSnapshot()
    defer { try? snapshot.close() }
    return try await snapshot.enjoying()
  }

  public func logbook() async throws -> LogbookSnapshot {
    let snapshot = try makeProjectionSnapshot()
    defer { try? snapshot.close() }
    return try await snapshot.logbook()
  }

  public func libraryItemDetail(id: LibraryItemID) async throws -> LibraryItemDetailSnapshot? {
    let snapshot = try makeProjectionSnapshot()
    defer { try? snapshot.close() }
    return try await snapshot.libraryItemDetail(id: id)
  }

  public func trackingSessionDetail(
    id: TrackingSessionID
  ) async throws -> TrackingSessionSummary? {
    let snapshot = try makeProjectionSnapshot()
    defer { try? snapshot.close() }
    return try await snapshot.trackingSessionDetail(id: id)
  }

  public func logEventDetail(id: LogEventID) async throws -> LogbookEntry? {
    let snapshot = try makeProjectionSnapshot()
    defer { try? snapshot.close() }
    return try await snapshot.logEventDetail(id: id)
  }

  deinit {
    try? close()
  }

  private static func libraryHome(
    context: NSManagedObjectContext,
    projectionLimit: Int,
    fetchBatchSize: Int,
    queryAudit: CoreDataTrackerProjectionQueryAudit?
  ) throws -> LibraryHomeSnapshot {
    try libraryHomeProjection(
      context: context,
      projectionLimit: projectionLimit,
      fetchBatchSize: fetchBatchSize,
      queryAudit: queryAudit
    ).snapshot
  }

  private static func libraryHomeProjection(
    context: NSManagedObjectContext,
    projectionLimit: Int,
    fetchBatchSize: Int,
    queryAudit: CoreDataTrackerProjectionQueryAudit?
  ) throws -> LibraryHomeProjection {
    let requests = destinationFetchRequests(
      projectionLimit: projectionLimit,
      fetchBatchSize: fetchBatchSize
    )
    guard let request = requests[.library] else {
      throw CoreDataTrackerProjectionRepositoryError.invalidConfiguration
    }
    let rows = try fetch(request, context: context, queryAudit: queryAudit)
    let items = try rows.reversed().map(libraryItem(row:))
    var mediaByID: [UUID: MediaSummary] = [:]
    for item in items {
      guard mediaByID.updateValue(item, forKey: item.id.rawValue) == nil else {
        throw CoreDataTrackerProjectionRepositoryError.corruptStore
      }
    }
    return LibraryHomeProjection(
      snapshot: LibraryHomeSnapshot(upNext: nil, lists: [], recentlyActive: items),
      mediaByID: mediaByID
    )
  }

  private static func enjoying(
    context: NSManagedObjectContext,
    projectionLimit: Int,
    fetchBatchSize: Int,
    prefetchedMediaByID: [UUID: MediaSummary],
    queryAudit: CoreDataTrackerProjectionQueryAudit?
  ) throws -> EnjoyingSnapshot {
    let requests = destinationFetchRequests(
      projectionLimit: projectionLimit,
      fetchBatchSize: fetchBatchSize
    )
    guard let request = requests[.enjoying] else {
      throw CoreDataTrackerProjectionRepositoryError.invalidConfiguration
    }
    let rows = try fetch(request, context: context, queryAudit: queryAudit)
    let storedSessions = try rows.reversed().map(storedTrackingSession(row:))
    var itemIDs: Set<UUID> = []
    for session in storedSessions {
      guard itemIDs.insert(session.itemID.rawValue).inserted else {
        throw CoreDataTrackerProjectionRepositoryError.corruptStore
      }
    }
    var mediaByID: [UUID: MediaSummary] = [:]
    for itemID in itemIDs {
      guard let prefetchedMedia = prefetchedMediaByID[itemID] else { continue }
      guard prefetchedMedia.id.rawValue == itemID else {
        throw CoreDataTrackerProjectionRepositoryError.corruptStore
      }
      mediaByID[itemID] = prefetchedMedia
    }
    let missingItemIDs = itemIDs.subtracting(mediaByID.keys)
    if !missingItemIDs.isEmpty {
      let itemRequest = dictionaryRequest(
        entityName: "LibraryItem",
        properties: libraryItemProperties,
        predicate: NSPredicate(format: "id IN %@", Array(missingItemIDs)),
        sortDescriptors: [NSSortDescriptor(key: "id", ascending: true)],
        fetchLimit: missingItemIDs.count + 1,
        fetchBatchSize: fetchBatchSize
      )
      let fetchedMediaByID = try libraryItemsByID(
        rows: fetch(itemRequest, context: context, queryAudit: queryAudit),
        expectedIDs: missingItemIDs
      )
      for (itemID, media) in fetchedMediaByID {
        guard mediaByID.updateValue(media, forKey: itemID) == nil else {
          throw CoreDataTrackerProjectionRepositoryError.corruptStore
        }
      }
    }
    guard Set(mediaByID.keys) == itemIDs else {
      throw CoreDataTrackerProjectionRepositoryError.corruptStore
    }
    var inProgress: [TrackingSessionSummary] = []
    var paused: [TrackingSessionSummary] = []
    for storedSession in storedSessions {
      guard let media = mediaByID[storedSession.itemID.rawValue] else {
        throw CoreDataTrackerProjectionRepositoryError.corruptStore
      }
      let session = storedSession.projected(using: media)
      switch session.state {
      case .active:
        inProgress.append(session)
      case .paused:
        paused.append(session)
      case .planned, .completed, .abandoned, .cancelled:
        throw CoreDataTrackerProjectionRepositoryError.corruptStore
      }
    }
    return EnjoyingSnapshot(continueItem: nil, inProgress: inProgress, paused: paused)
  }

  private static func logbook(
    context: NSManagedObjectContext,
    projectionLimit: Int,
    fetchBatchSize: Int,
    referenceDate: Date,
    timeZone: TimeZone,
    queryAudit: CoreDataTrackerProjectionQueryAudit?
  ) throws -> LogbookSnapshot {
    guard let projectionTimeZone = TimeZoneID(rawValue: timeZone.identifier),
      let referenceLocalDate = LocalDate(instant: referenceDate, in: projectionTimeZone)
    else {
      throw CoreDataTrackerProjectionRepositoryError.invalidConfiguration
    }

    let requests = destinationFetchRequests(
      projectionLimit: projectionLimit,
      fetchBatchSize: fetchBatchSize
    )
    guard let instantRequest = requests[.logbookInstant],
      let localDateRequest = requests[.logbookLocalDate]
    else {
      throw CoreDataTrackerProjectionRepositoryError.invalidConfiguration
    }
    let rows =
      try fetch(instantRequest, context: context, queryAudit: queryAudit)
      + fetch(localDateRequest, context: context, queryAudit: queryAudit)
    let projectedEntries = try rows.map { row in
      let entry = try logEvent(row: row)
      return (
        entry: entry,
        localDate: try projectedLocalDate(
          occurrence: entry.occurrence,
          projectionTimeZone: projectionTimeZone
        ),
        orderingDate: occurrenceOrderingDate(entry)
      )
    }
    .sorted { lhs, rhs in
      if lhs.localDate != rhs.localDate {
        return lhs.localDate > rhs.localDate
      }
      if lhs.orderingDate != rhs.orderingDate {
        return lhs.orderingDate > rhs.orderingDate
      }
      if lhs.entry.recordedAt != rhs.entry.recordedAt {
        return lhs.entry.recordedAt > rhs.entry.recordedAt
      }
      return lhs.entry.id.rawValue.uuidString > rhs.entry.id.rawValue.uuidString
    }
    let monthCount = try countLogEvents(
      context: context,
      localDate: referenceLocalDate,
      projectionTimeZone: projectionTimeZone,
      scope: .month
    )
    let yearCount = try countLogEvents(
      context: context,
      localDate: referenceLocalDate,
      projectionTimeZone: projectionTimeZone,
      scope: .year
    )
    return LogbookSnapshot(
      sections: logbookSections(
        entries: projectedEntries.prefix(projectionLimit).map {
          (entry: $0.entry, localDate: $0.localDate)
        },
        referenceDate: referenceLocalDate
      ),
      monthSummary:
        "\(monthCount) \(entryNoun(count: monthCount)) in \(monthName(referenceLocalDate.month))",
      yearSummary:
        "\(yearCount) \(entryNoun(count: yearCount)) in \(referenceLocalDate.year)"
    )
  }

  private static func libraryItem(
    id: UUID,
    context: NSManagedObjectContext,
    queryAudit: CoreDataTrackerProjectionQueryAudit?
  ) throws -> MediaSummary? {
    let request = dictionaryRequest(
      entityName: "LibraryItem",
      properties: libraryItemProperties,
      predicate: NSPredicate(format: "id == %@", id as CVarArg),
      sortDescriptors: [NSSortDescriptor(key: "id", ascending: true)],
      fetchLimit: 2,
      fetchBatchSize: 2
    )
    let rows = try fetch(request, context: context, queryAudit: queryAudit)
    guard rows.count <= 1 else {
      throw CoreDataTrackerProjectionRepositoryError.corruptStore
    }
    return try rows.first.map(libraryItem(row:))
  }

  private static func currentSession(
    itemID: UUID,
    context: NSManagedObjectContext,
    queryAudit: CoreDataTrackerProjectionQueryAudit?
  ) throws -> TrackingSessionSummary? {
    let request = dictionaryRequest(
      entityName: "TrackingSession",
      properties: trackingSessionProperties,
      predicate: NSPredicate(
        format: "itemID == %@ AND stateRawValue IN %@",
        itemID as CVarArg,
        [TrackingSessionState.active.rawValue, TrackingSessionState.paused.rawValue]
      ),
      sortDescriptors: [
        NSSortDescriptor(key: "createdAt", ascending: false),
        NSSortDescriptor(key: "id", ascending: false),
      ],
      fetchLimit: 2,
      fetchBatchSize: 2
    )
    let rows = try fetch(request, context: context, queryAudit: queryAudit)
    guard rows.count <= 1 else {
      throw CoreDataTrackerProjectionRepositoryError.corruptStore
    }
    return try rows.first.map {
      try trackingSession(row: $0, context: context, queryAudit: queryAudit)
    }
  }

  private static func trackingSession(
    id: UUID,
    context: NSManagedObjectContext,
    queryAudit: CoreDataTrackerProjectionQueryAudit?
  ) throws -> TrackingSessionSummary? {
    let request = dictionaryRequest(
      entityName: "TrackingSession",
      properties: trackingSessionProperties,
      predicate: NSPredicate(format: "id == %@", id as CVarArg),
      sortDescriptors: [NSSortDescriptor(key: "id", ascending: true)],
      fetchLimit: 2,
      fetchBatchSize: 2
    )
    let rows = try fetch(request, context: context, queryAudit: queryAudit)
    guard rows.count <= 1 else {
      throw CoreDataTrackerProjectionRepositoryError.corruptStore
    }
    return try rows.first.map {
      try trackingSession(row: $0, context: context, queryAudit: queryAudit)
    }
  }

  private static func logEvent(
    id: UUID,
    context: NSManagedObjectContext,
    queryAudit: CoreDataTrackerProjectionQueryAudit?
  ) throws -> LogbookEntry? {
    let request = dictionaryRequest(
      entityName: "LogEvent",
      properties: logEventProperties,
      predicate: NSPredicate(format: "id == %@", id as CVarArg),
      sortDescriptors: [NSSortDescriptor(key: "id", ascending: true)],
      fetchLimit: 2,
      fetchBatchSize: 2
    )
    let rows = try fetch(request, context: context, queryAudit: queryAudit)
    guard rows.count <= 1 else {
      throw CoreDataTrackerProjectionRepositoryError.corruptStore
    }
    return try rows.first.map(logEvent(row:))
  }

  private static func libraryItem(row: NSDictionary) throws -> MediaSummary {
    guard let id = row["id"] as? UUID,
      let title = row["title"] as? String,
      let subtitle = row["subtitle"] as? String,
      let detail = row["detail"] as? String,
      let kindRawValue = row["kindRawValue"] as? String,
      let kind = ContentKind(rawValue: kindRawValue),
      let assetName = row["assetName"] as? String,
      let revision = integer(row["trackingLifecycleRevision"]),
      revision >= 0
    else {
      throw CoreDataTrackerProjectionRepositoryError.corruptStore
    }
    let progressFraction = (row["progressFraction"] as? NSNumber)?.doubleValue
    guard progressFraction?.isFinite != false else {
      throw CoreDataTrackerProjectionRepositoryError.corruptStore
    }
    return MediaSummary(
      id: LibraryItemID(rawValue: id),
      title: title,
      subtitle: subtitle,
      detail: detail,
      kind: kind,
      progressFraction: progressFraction,
      assetName: assetName,
      trackingLifecycleRevision: revision
    )
  }

  private static func trackingSession(
    row: NSDictionary,
    context: NSManagedObjectContext,
    queryAudit: CoreDataTrackerProjectionQueryAudit?
  ) throws -> TrackingSessionSummary {
    let storedSession = try storedTrackingSession(row: row)
    guard
      let media = try libraryItem(
        id: storedSession.itemID.rawValue,
        context: context,
        queryAudit: queryAudit
      )
    else {
      throw CoreDataTrackerProjectionRepositoryError.corruptStore
    }
    return storedSession.projected(using: media)
  }

  private static func storedTrackingSession(row: NSDictionary) throws -> StoredTrackingSession {
    guard let id = row["id"] as? UUID,
      let itemID = row["itemID"] as? UUID,
      let modeRawValue = row["modeRawValue"] as? String,
      let mode = TrackingMode(rawValue: modeRawValue),
      let stateRawValue = row["stateRawValue"] as? String,
      let state = TrackingSessionState(rawValue: stateRawValue),
      let startDate = row["startDate"] as? Date,
      startDate.timeIntervalSinceReferenceDate.isFinite,
      let lifecycleRevision = integer(row["lifecycleRevision"]),
      lifecycleRevision >= 0,
      let progressRevision = integer(row["progressProjectionRevision"]),
      progressRevision >= 0,
      let digestData = row["progressProjectionDigest"] as? Data,
      let digest = ProgressProjectionDigest(rawValue: digestData)
    else {
      throw CoreDataTrackerProjectionRepositoryError.corruptStore
    }
    return StoredTrackingSession(
      id: TrackingSessionID(rawValue: id),
      itemID: LibraryItemID(rawValue: itemID),
      mode: mode,
      state: state,
      startDate: startDate,
      lifecycleRevision: lifecycleRevision,
      progressBasis: ProgressProjectionBasis(revision: progressRevision, digest: digest)
    )
  }

  static func libraryItemsByID(
    rows: [NSDictionary],
    expectedIDs: Set<UUID>
  ) throws -> [UUID: MediaSummary] {
    var mediaByID: [UUID: MediaSummary] = [:]
    for row in rows {
      let media = try libraryItem(row: row)
      let id = media.id.rawValue
      guard expectedIDs.contains(id), mediaByID.updateValue(media, forKey: id) == nil else {
        throw CoreDataTrackerProjectionRepositoryError.corruptStore
      }
    }
    guard Set(mediaByID.keys) == expectedIDs else {
      throw CoreDataTrackerProjectionRepositoryError.corruptStore
    }
    return mediaByID
  }

  private static func logEvent(row: NSDictionary) throws -> LogbookEntry {
    guard let id = row["id"] as? UUID,
      let itemID = row["itemID"] as? UUID,
      let title = row["title"] as? String,
      let eventDescription = row["eventDescription"] as? String,
      let occurrenceKind = row["occurrenceKindRawValue"] as? String,
      let recordedAt = row["recordedAt"] as? Date,
      recordedAt.timeIntervalSinceReferenceDate.isFinite,
      let kindRawValue = row["kindRawValue"] as? String,
      let kind = ContentKind(rawValue: kindRawValue),
      let assetName = row["assetName"] as? String
    else {
      throw CoreDataTrackerProjectionRepositoryError.corruptStore
    }

    let occurrence: LogOccurrence
    switch occurrenceKind {
    case "instant":
      guard let occurredAt = row["occurredAt"] as? Date,
        occurredAt.timeIntervalSinceReferenceDate.isFinite
      else {
        throw CoreDataTrackerProjectionRepositoryError.corruptStore
      }
      occurrence = .instant(occurredAt)
    case "localDate":
      guard let year = integer(row["localDateYear"]),
        let month = integer(row["localDateMonth"]),
        let day = integer(row["localDateDay"]),
        let localDate = LocalDate(year: year, month: month, day: day),
        let selectedTimeZoneRawValue = row["selectedTimeZoneID"] as? String,
        let selectedTimeZone = TimeZoneID(rawValue: selectedTimeZoneRawValue)
      else {
        throw CoreDataTrackerProjectionRepositoryError.corruptStore
      }
      occurrence = .localDate(localDate, selectedIn: selectedTimeZone)
    default:
      throw CoreDataTrackerProjectionRepositoryError.corruptStore
    }

    return LogbookEntry(
      id: LogEventID(rawValue: id),
      itemID: LibraryItemID(rawValue: itemID),
      title: title,
      eventDescription: eventDescription,
      occurrence: occurrence,
      recordedAt: recordedAt,
      kind: kind,
      assetName: assetName
    )
  }

  private enum CountScope {
    case month
    case year
  }

  private static func countLogEvents(
    context: NSManagedObjectContext,
    localDate: LocalDate,
    projectionTimeZone: TimeZoneID,
    scope: CountScope
  ) throws -> Int {
    let calendarRange = try instantRange(
      localDate: localDate,
      projectionTimeZone: projectionTimeZone,
      scope: scope
    )
    let localDatePredicate: NSPredicate
    switch scope {
    case .month:
      localDatePredicate = NSPredicate(
        format: "occurrenceKindRawValue == %@ AND localDateYear == %d AND localDateMonth == %d",
        "localDate",
        localDate.year,
        localDate.month
      )
    case .year:
      localDatePredicate = NSPredicate(
        format: "occurrenceKindRawValue == %@ AND localDateYear == %d",
        "localDate",
        localDate.year
      )
    }
    let instantPredicate = NSPredicate(
      format: "occurrenceKindRawValue == %@ AND occurredAt >= %@ AND occurredAt < %@",
      "instant",
      calendarRange.lowerBound as NSDate,
      calendarRange.upperBound as NSDate
    )
    let request = NSFetchRequest<NSFetchRequestResult>(entityName: "LogEvent")
    request.predicate = NSCompoundPredicate(orPredicateWithSubpredicates: [
      instantPredicate, localDatePredicate,
    ])
    return try context.count(for: request)
  }

  private static func instantRange(
    localDate: LocalDate,
    projectionTimeZone: TimeZoneID,
    scope: CountScope
  ) throws -> Range<Date> {
    var calendar = Calendar(identifier: .gregorian)
    calendar.locale = Locale(identifier: "en_US_POSIX")
    guard let timeZone = TimeZone(identifier: projectionTimeZone.rawValue) else {
      throw CoreDataTrackerProjectionRepositoryError.corruptStore
    }
    calendar.timeZone = timeZone
    let month = scope == .month ? localDate.month : 1
    guard
      let lowerBound = calendar.date(
        from: DateComponents(year: localDate.year, month: month, day: 1)
      ),
      let upperBound = calendar.date(
        byAdding: scope == .month ? .month : .year,
        value: 1,
        to: lowerBound
      )
    else {
      throw CoreDataTrackerProjectionRepositoryError.corruptStore
    }
    return lowerBound..<upperBound
  }

  private static func projectedLocalDate(
    occurrence: LogOccurrence,
    projectionTimeZone: TimeZoneID
  ) throws -> LocalDate {
    switch occurrence {
    case .instant(let instant):
      guard let localDate = LocalDate(instant: instant, in: projectionTimeZone) else {
        throw CoreDataTrackerProjectionRepositoryError.corruptStore
      }
      return localDate
    case .localDate(let localDate, _):
      return localDate
    }
  }

  private static func occurrenceOrderingDate(_ entry: LogbookEntry) -> Date {
    switch entry.occurrence {
    case .instant(let instant):
      return instant
    case .localDate:
      return entry.recordedAt
    }
  }

  private static func logbookSections(
    entries: [(entry: LogbookEntry, localDate: LocalDate)],
    referenceDate: LocalDate
  ) -> [LogbookSection] {
    var entriesByDate: [LocalDate: [LogbookEntry]] = [:]
    for projectedEntry in entries {
      entriesByDate[projectedEntry.localDate, default: []].append(projectedEntry.entry)
    }
    return entriesByDate.keys.sorted(by: >).map { date in
      LogbookSection(
        id: date.canonicalString,
        title: sectionTitle(for: date, referenceDate: referenceDate),
        entries: entriesByDate[date] ?? []
      )
    }
  }

  private static func sectionTitle(for date: LocalDate, referenceDate: LocalDate) -> String {
    let distance = dayDistance(from: date, to: referenceDate)
    if distance == 0 { return "Today" }
    if distance == 1 { return "Yesterday" }
    return "\(monthName(date.month)) \(date.day)"
  }

  private static func dayDistance(from date: LocalDate, to referenceDate: LocalDate) -> Int? {
    var calendar = Calendar(identifier: .gregorian)
    calendar.locale = Locale(identifier: "en_US_POSIX")
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    guard
      let dateValue = calendar.date(
        from: DateComponents(year: date.year, month: date.month, day: date.day)
      ),
      let referenceValue = calendar.date(
        from: DateComponents(
          year: referenceDate.year,
          month: referenceDate.month,
          day: referenceDate.day
        )
      )
    else {
      return nil
    }
    return calendar.dateComponents([.day], from: dateValue, to: referenceValue).day
  }

  private static func monthName(_ month: Int) -> String {
    let names = [
      "January", "February", "March", "April", "May", "June",
      "July", "August", "September", "October", "November", "December",
    ]
    return names.indices.contains(month - 1) ? names[month - 1] : "Unknown month"
  }

  private static func entryNoun(count: Int) -> String {
    count == 1 ? "entry" : "entries"
  }

  private static func integer(_ value: Any?) -> Int? {
    (value as? NSNumber)?.intValue
  }

  private static func fetch(
    _ request: NSFetchRequest<NSDictionary>,
    context: NSManagedObjectContext,
    queryAudit: CoreDataTrackerProjectionQueryAudit?
  ) throws -> [NSDictionary] {
    let fetchAudit = queryAudit?.record(request)
    let rows = try context.fetch(request)
    if let fetchAudit {
      queryAudit?.recordCompleted(fetchAudit)
    }
    return rows
  }

  private static func dictionaryRequest(
    entityName: String,
    properties: [String],
    predicate: NSPredicate,
    sortDescriptors: [NSSortDescriptor],
    fetchLimit: Int,
    fetchBatchSize: Int
  ) -> NSFetchRequest<NSDictionary> {
    let request = NSFetchRequest<NSDictionary>(entityName: entityName)
    request.resultType = .dictionaryResultType
    request.propertiesToFetch = ["objectID"] + properties
    request.predicate = predicate
    request.sortDescriptors = sortDescriptors
    request.fetchLimit = fetchLimit
    request.fetchBatchSize = fetchBatchSize
    return request
  }

  static func destinationFetchRequests(
    projectionLimit: Int,
    fetchBatchSize: Int
  ) -> [CoreDataTrackerProjectionDestination: NSFetchRequest<NSDictionary>] {
    [
      .library: dictionaryRequest(
        entityName: "LibraryItem",
        properties: libraryItemProperties,
        predicate: NSPredicate(
          format: "libraryVisibilityRawValue == %@",
          LibraryVisibility.active.rawValue
        ),
        sortDescriptors: [
          NSSortDescriptor(key: "updatedAt", ascending: false),
          NSSortDescriptor(key: "id", ascending: false),
        ],
        fetchLimit: projectionLimit,
        fetchBatchSize: fetchBatchSize
      ),
      .enjoying: dictionaryRequest(
        entityName: "TrackingSession",
        properties: trackingSessionProperties,
        predicate: NSPredicate(
          format: "stateRawValue IN %@",
          [TrackingSessionState.active.rawValue, TrackingSessionState.paused.rawValue]
        ),
        sortDescriptors: [
          NSSortDescriptor(key: "createdAt", ascending: false),
          NSSortDescriptor(key: "id", ascending: false),
        ],
        fetchLimit: projectionLimit,
        fetchBatchSize: fetchBatchSize
      ),
      .logbookInstant: dictionaryRequest(
        entityName: "LogEvent",
        properties: logEventProperties,
        predicate: NSPredicate(
          format: "occurrenceKindRawValue == %@",
          "instant"
        ),
        sortDescriptors: [
          NSSortDescriptor(key: "occurredAt", ascending: false),
          NSSortDescriptor(key: "recordedAt", ascending: false),
          NSSortDescriptor(key: "id", ascending: false),
        ],
        fetchLimit: projectionLimit,
        fetchBatchSize: fetchBatchSize
      ),
      .logbookLocalDate: dictionaryRequest(
        entityName: "LogEvent",
        properties: logEventProperties,
        predicate: NSPredicate(
          format: "occurrenceKindRawValue == %@",
          "localDate"
        ),
        sortDescriptors: [
          NSSortDescriptor(key: "localDateYear", ascending: false),
          NSSortDescriptor(key: "localDateMonth", ascending: false),
          NSSortDescriptor(key: "localDateDay", ascending: false),
          NSSortDescriptor(key: "recordedAt", ascending: false),
          NSSortDescriptor(key: "id", ascending: false),
        ],
        fetchLimit: projectionLimit,
        fetchBatchSize: fetchBatchSize
      ),
    ]
  }

  private static let libraryItemProperties = [
    "id", "title", "subtitle", "detail", "kindRawValue", "progressFraction", "assetName",
    "trackingLifecycleRevision",
  ]
  private static let trackingSessionProperties = [
    "id", "itemID", "modeRawValue", "stateRawValue", "startDate", "lifecycleRevision",
    "progressProjectionRevision", "progressProjectionDigest",
  ]
  private static let logEventProperties = [
    "id", "itemID", "title", "eventDescription", "occurrenceKindRawValue", "occurredAt",
    "localDateYear", "localDateMonth", "localDateDay", "selectedTimeZoneID", "recordedAt",
    "kindRawValue", "assetName",
  ]
}
