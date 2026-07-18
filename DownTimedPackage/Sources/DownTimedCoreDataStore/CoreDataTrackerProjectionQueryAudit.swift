import CoreData
import Foundation

enum CoreDataTrackerProjectionRead: Equatable, Sendable {
  case root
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
  private let onFetchCompleted: FetchObserver?
  private let onReadReady: ReadObserver?

  init(
    onFetch: FetchObserver? = nil,
    onFetchCompleted: FetchObserver? = nil,
    onReadReady: ReadObserver? = nil
  ) {
    self.onFetch = onFetch
    self.onFetchCompleted = onFetchCompleted
    self.onReadReady = onReadReady
  }

  var fetches: [CoreDataTrackerProjectionFetchAudit] {
    lock.withLock { recordedFetches }
  }

  func record(_ request: NSFetchRequest<NSDictionary>) -> CoreDataTrackerProjectionFetchAudit {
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
    return fetch
  }

  func recordCompleted(_ fetch: CoreDataTrackerProjectionFetchAudit) {
    onFetchCompleted?(fetch)
  }

  func recordReadReady(_ read: CoreDataTrackerProjectionRead) {
    onReadReady?(read)
  }
}
