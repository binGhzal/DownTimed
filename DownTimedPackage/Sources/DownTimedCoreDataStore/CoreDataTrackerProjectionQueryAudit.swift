import CoreData
import Foundation

enum CoreDataTrackerProjectionRead: Equatable, Sendable {
  case library
  case enjoying
  case logbook
  case libraryItemDetail
  case trackingSessionDetail
  case logEventDetail
}

struct CoreDataTrackerProjectionFetchAudit: Equatable, Sendable {
  let entityName: String
  let predicateFormat: String
  let fetchLimit: Int
  let executedOnMainThread: Bool
}

final class CoreDataTrackerProjectionQueryAudit: @unchecked Sendable {
  typealias FetchObserver = @Sendable (CoreDataTrackerProjectionFetchAudit) -> Void
  typealias ReadObserver = @Sendable (CoreDataTrackerProjectionRead) -> Void

  private let lock = NSLock()
  private var recordedFetches: [CoreDataTrackerProjectionFetchAudit] = []
  private let onFetch: FetchObserver?
  private let onReadReady: ReadObserver?

  init(
    onFetch: FetchObserver? = nil,
    onReadReady: ReadObserver? = nil
  ) {
    self.onFetch = onFetch
    self.onReadReady = onReadReady
  }

  var fetches: [CoreDataTrackerProjectionFetchAudit] {
    lock.withLock { recordedFetches }
  }

  func record(_ request: NSFetchRequest<NSDictionary>) {
    let fetch = CoreDataTrackerProjectionFetchAudit(
      entityName: request.entityName ?? "",
      predicateFormat: request.predicate?.predicateFormat ?? "",
      fetchLimit: request.fetchLimit,
      executedOnMainThread: Thread.isMainThread
    )
    lock.withLock {
      recordedFetches.append(fetch)
    }
    onFetch?(fetch)
  }

  func recordReadReady(_ read: CoreDataTrackerProjectionRead) {
    onReadReady?(read)
  }
}
