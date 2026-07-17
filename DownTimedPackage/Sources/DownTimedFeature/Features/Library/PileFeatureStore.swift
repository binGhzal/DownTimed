import DownTimedApplication
import Foundation
import Observation

public enum PileFeaturePhase: Equatable, Sendable {
  case idle
  case loading
  case ready
  case failed
}

public enum PileFeatureIssue: Equatable, Sendable {
  case loadingFailed
  case loadMoreFailed
  case contentChanged

  public var message: String {
    switch self {
    case .loadingFailed:
      "The Pile couldn’t be loaded. Try again."
    case .loadMoreFailed:
      "More items couldn’t be loaded. Your current place is preserved."
    case .contentChanged:
      "The Pile changed while you were viewing it. Refresh to continue safely."
    }
  }
}

@MainActor
@Observable
public final class PileFeatureStore {
  public private(set) var phase: PileFeaturePhase = .idle
  public private(set) var query = PileQueryDescriptor()
  public private(set) var entries: [PileEntryProjection] = []
  public private(set) var totalCount = 0
  public private(set) var pileRevision: Int?
  public private(set) var nextCursor: PageCursor?
  public private(set) var isLoadingMore = false
  public private(set) var issue: PileFeatureIssue?

  public var hasMore: Bool { nextCursor != nil }

  private let service: any PileQuerying
  private let pageLimit: PageLimit
  private var operationToken = UUID()

  public init(
    service: any PileQuerying,
    pageLimit: PageLimit = PageLimit(rawValue: 40)!
  ) {
    self.service = service
    self.pageLimit = pageLimit
  }

  public func load() async {
    guard phase != .loading, phase != .ready else { return }
    let expectedQuery = query
    let request = PageRequest(limit: pageLimit)
    let token = beginOperation()
    phase = .loading
    issue = nil

    do {
      let snapshot = try await service.pilePage(
        matching: expectedQuery,
        request: request
      )
      try Task.checkCancellation()
      guard token == operationToken else { return }
      guard Self.isValid(snapshot, for: expectedQuery, request: request, loadedCount: 0) else {
        phase = .failed
        issue = .loadingFailed
        return
      }
      entries = snapshot.page.elements
      totalCount = snapshot.totalCount
      pileRevision = snapshot.pileRevision
      nextCursor = snapshot.page.nextCursor
      phase = .ready
    } catch is CancellationError {
      guard token == operationToken else { return }
      phase = .idle
    } catch {
      guard token == operationToken else { return }
      phase = .failed
      issue = .loadingFailed
    }
  }

  public func reload() async {
    reset(query: query)
    await load()
  }

  public func apply(query newQuery: PileQueryDescriptor) async {
    guard newQuery != query else {
      await load()
      return
    }
    reset(query: newQuery)
    await load()
  }

  public func loadNextPage() async {
    guard phase == .ready, !isLoadingMore, let nextCursor else { return }
    let expectedQuery = query
    let expectedPileRevision = pileRevision
    let request = PageRequest(limit: pageLimit, cursor: nextCursor)
    let token = beginOperation()
    isLoadingMore = true
    issue = nil

    do {
      let snapshot = try await service.pilePage(
        matching: expectedQuery,
        request: request
      )
      try Task.checkCancellation()
      guard token == operationToken else { return }
      guard
        Self.isValid(
          snapshot,
          for: expectedQuery,
          request: request,
          loadedCount: entries.count
        )
      else {
        isLoadingMore = false
        issue = .loadMoreFailed
        return
      }
      guard snapshot.pileRevision == expectedPileRevision,
        snapshot.totalCount == totalCount
      else {
        isLoadingMore = false
        issue = .contentChanged
        return
      }

      let existingEntryIDs = Set(entries.map(\.id))
      let existingItemIDs = Set(entries.map(\.media.itemID))
      guard snapshot.page.elements.allSatisfy({ !existingEntryIDs.contains($0.id) }),
        snapshot.page.elements.allSatisfy({ !existingItemIDs.contains($0.media.itemID) })
      else {
        isLoadingMore = false
        issue = .loadMoreFailed
        return
      }

      entries.append(contentsOf: snapshot.page.elements)
      self.nextCursor = snapshot.page.nextCursor
      isLoadingMore = false
    } catch is CancellationError {
      guard token == operationToken else { return }
      isLoadingMore = false
    } catch {
      guard token == operationToken else { return }
      isLoadingMore = false
      issue = .loadMoreFailed
    }
  }

  private func beginOperation() -> UUID {
    let token = UUID()
    operationToken = token
    return token
  }

  private func reset(query: PileQueryDescriptor) {
    operationToken = UUID()
    self.query = query
    entries = []
    totalCount = 0
    pileRevision = nil
    nextCursor = nil
    isLoadingMore = false
    issue = nil
    phase = .idle
  }

  private static func isValid(
    _ snapshot: PilePageSnapshot,
    for query: PileQueryDescriptor,
    request: PageRequest,
    loadedCount: Int
  ) -> Bool {
    guard snapshot.query == query, snapshot.request == request else { return false }
    guard loadedCount <= snapshot.totalCount else { return false }
    let remainingCount = snapshot.totalCount - loadedCount
    guard snapshot.page.elements.count <= remainingCount else { return false }
    let resultingCount = loadedCount + snapshot.page.elements.count
    if snapshot.page.nextCursor == nil {
      guard resultingCount == snapshot.totalCount else { return false }
    } else {
      guard resultingCount < snapshot.totalCount else { return false }
    }
    let entryIDs = snapshot.page.elements.map(\.id)
    let itemIDs = snapshot.page.elements.map(\.media.itemID)
    return Set(entryIDs).count == entryIDs.count
      && Set(itemIDs).count == itemIDs.count
  }
}
