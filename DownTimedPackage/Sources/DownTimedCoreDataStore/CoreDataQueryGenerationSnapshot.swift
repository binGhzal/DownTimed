import CoreData
import Foundation

enum CoreDataQueryGenerationError: Error, Equatable, Sendable {
  case closeFromActiveOperation
  case storeClosed
  case unableToPin
  case snapshotClosed
}

final class CoreDataQueryGenerationSnapshot: @unchecked Sendable {
  private enum LifecycleState {
    case open
    case closing
    case closed
  }

  let context: NSManagedObjectContext
  private let lifecycle = NSCondition()
  private let activeOperationThreadKey =
    "app.bizarre.downtimed.core-data-query-snapshot.\(UUID().uuidString)"
  private var lifecycleState = LifecycleState.open
  private var activeOperationCount = 0

  var isOpen: Bool {
    lifecycle.lock()
    defer { lifecycle.unlock() }
    return lifecycleState == .open
  }

  init(context: NSManagedObjectContext) {
    self.context = context
  }

  func perform<Result: Sendable>(
    _ operation: @Sendable (NSManagedObjectContext) throws -> Result
  ) throws -> Result {
    lifecycle.lock()
    guard lifecycleState == .open else {
      lifecycle.unlock()
      throw CoreDataQueryGenerationError.snapshotClosed
    }
    activeOperationCount += 1
    lifecycle.unlock()

    defer {
      lifecycle.lock()
      activeOperationCount -= 1
      if activeOperationCount == 0 {
        lifecycle.broadcast()
      }
      lifecycle.unlock()
    }

    let context = context
    return try context.performAndWait {
      let threadDictionary = Thread.current.threadDictionary
      let previousMarker = threadDictionary[activeOperationThreadKey]
      threadDictionary[activeOperationThreadKey] = true
      defer {
        if let previousMarker {
          threadDictionary[activeOperationThreadKey] = previousMarker
        } else {
          threadDictionary.removeObject(forKey: activeOperationThreadKey)
        }
      }
      return try operation(context)
    }
  }

  var isPerformingOperationOnCurrentThread: Bool {
    Thread.current.threadDictionary[activeOperationThreadKey] as? Bool == true
  }

  func close() throws(CoreDataQueryGenerationError) {
    lifecycle.lock()
    guard !isPerformingOperationOnCurrentThread else {
      lifecycle.unlock()
      throw .closeFromActiveOperation
    }
    while lifecycleState == .closing {
      lifecycle.wait()
    }
    guard lifecycleState == .open else {
      lifecycle.unlock()
      return
    }
    lifecycleState = .closing
    while activeOperationCount > 0 {
      lifecycle.wait()
    }
    lifecycle.unlock()

    let context = context
    context.performAndWait {
      if context.hasChanges {
        context.rollback()
      }
      context.reset()
    }

    lifecycle.lock()
    lifecycleState = .closed
    lifecycle.broadcast()
    lifecycle.unlock()
  }

  deinit {
    try? close()
  }
}
