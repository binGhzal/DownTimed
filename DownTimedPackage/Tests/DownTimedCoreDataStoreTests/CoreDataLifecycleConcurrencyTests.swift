import CoreData
import Foundation
import Testing

@testable import DownTimedCoreDataStore

@Test func snapshotCloseRejectsNewWorkBeforeAnActiveOperationReturns() throws {
  let fixture = try LifecycleFixture()
  defer { fixture.remove() }
  let snapshot = try fixture.stack.makePinnedSnapshot()
  let snapshotBox = UncheckedSendableBox(snapshot)
  let operationEntered = DispatchSemaphore(value: 0)
  let allowOperationToReturn = DispatchSemaphore(value: 0)
  let operationFinished = DispatchSemaphore(value: 0)
  let closeStarted = DispatchSemaphore(value: 0)
  let closeFinished = DispatchSemaphore(value: 0)

  startDedicatedLifecycleThread {
    defer { operationFinished.signal() }
    _ = try? snapshotBox.value.perform { _ in
      operationEntered.signal()
      _ = allowOperationToReturn.wait(timeout: .now() + 5)
      return 0
    }
  }
  #expect(operationEntered.wait(timeout: .now() + 2) == .success)

  startDedicatedLifecycleThread {
    closeStarted.signal()
    try? snapshotBox.value.close()
    closeFinished.signal()
  }
  #expect(closeStarted.wait(timeout: .now() + 2) == .success)

  let closingWasPublished = waitUntil(timeout: 2) {
    snapshotBox.value.isOpen == false
  }
  let rejectedNewWork: Bool
  if closingWasPublished {
    do {
      _ = try snapshotBox.value.perform { _ in 0 }
      rejectedNewWork = false
    } catch CoreDataQueryGenerationError.snapshotClosed {
      rejectedNewWork = true
    } catch {
      rejectedNewWork = false
    }
  } else {
    rejectedNewWork = false
  }
  let closeWaitedForActiveWork =
    closeFinished.wait(timeout: .now() + 0.05) == .timedOut

  allowOperationToReturn.signal()
  #expect(operationFinished.wait(timeout: .now() + 2) == .success)
  #expect(closeFinished.wait(timeout: .now() + 2) == .success)
  #expect(closingWasPublished)
  #expect(rejectedNewWork)
  #expect(closeWaitedForActiveWork)
  #expect(snapshot.isOpen == false)
}

@Test func concurrentSnapshotClosesWaitForTheSameActiveOperation() throws {
  let fixture = try LifecycleFixture()
  defer { fixture.remove() }
  let snapshot = try fixture.stack.makePinnedSnapshot()
  let snapshotBox = UncheckedSendableBox(snapshot)
  let operationEntered = DispatchSemaphore(value: 0)
  let allowOperationToReturn = DispatchSemaphore(value: 0)
  let operationFinished = DispatchSemaphore(value: 0)
  let closersStarted = DispatchSemaphore(value: 0)
  let closers = DispatchGroup()

  startDedicatedLifecycleThread {
    defer { operationFinished.signal() }
    _ = try? snapshotBox.value.perform { _ in
      operationEntered.signal()
      _ = allowOperationToReturn.wait(timeout: .now() + 5)
      return 0
    }
  }
  #expect(operationEntered.wait(timeout: .now() + 2) == .success)

  for _ in 0..<16 {
    closers.enter()
    startDedicatedLifecycleThread {
      defer { closers.leave() }
      closersStarted.signal()
      try? snapshotBox.value.close()
    }
  }
  for _ in 0..<16 {
    #expect(closersStarted.wait(timeout: .now() + 2) == .success)
  }

  let closingWasPublished = waitUntil(timeout: 2) {
    snapshotBox.value.isOpen == false
  }
  let everyCloserWaited = closers.wait(timeout: .now() + 0.05) == .timedOut

  allowOperationToReturn.signal()
  #expect(operationFinished.wait(timeout: .now() + 2) == .success)
  #expect(closers.wait(timeout: .now() + 2) == .success)
  #expect(closingWasPublished)
  #expect(everyCloserWaited)
  #expect(snapshot.isOpen == false)
}

@Test func snapshotCloseFromItsActiveOperationReturnsATypedErrorWithoutDeadlocking() throws {
  let fixture = try LifecycleFixture()
  let snapshot = try fixture.stack.makePinnedSnapshot()
  let snapshotBox = UncheckedSendableBox(snapshot)
  let expectedErrorObserved = DispatchSemaphore(value: 0)
  let operationReturned = DispatchSemaphore(value: 0)

  startDedicatedLifecycleThread {
    defer { operationReturned.signal() }
    _ = try? snapshotBox.value.perform { _ in
      do {
        try snapshotBox.value.close()
      } catch CoreDataQueryGenerationError.closeFromActiveOperation {
        expectedErrorObserved.signal()
      } catch {}
      return 0
    }
  }

  guard operationReturned.wait(timeout: .now() + 2) == .success else {
    Issue.record("Snapshot close deadlocked inside its active Core Data operation.")
    _ = Unmanaged.passRetained(fixture)
    return
  }
  defer { fixture.remove() }

  #expect(expectedErrorObserved.wait(timeout: .now()) == .success)
  #expect(snapshot.isOpen)
  #expect(try snapshot.perform { _ in 41 } == 41)

  try snapshot.close()
  #expect(snapshot.isOpen == false)
}

@Test func stackCloseFromAnActiveSnapshotOperationReturnsATypedErrorWithoutDeadlocking() throws {
  let fixture = try LifecycleFixture()
  let snapshot = try fixture.stack.makePinnedSnapshot()
  let snapshotBox = UncheckedSendableBox(snapshot)
  let stackBox = UncheckedSendableBox(fixture.stack)
  let expectedErrorObserved = DispatchSemaphore(value: 0)
  let operationReturned = DispatchSemaphore(value: 0)

  startDedicatedLifecycleThread {
    defer { operationReturned.signal() }
    _ = try? snapshotBox.value.perform { _ in
      do {
        try stackBox.value.close()
      } catch CoreDataStoreStackError.closeFromActiveSnapshotOperation {
        expectedErrorObserved.signal()
      } catch {}
      return 0
    }
  }

  guard operationReturned.wait(timeout: .now() + 2) == .success else {
    Issue.record("Stack close deadlocked inside an active pinned-snapshot operation.")
    _ = Unmanaged.passRetained(fixture)
    return
  }
  defer { fixture.remove() }

  #expect(expectedErrorObserved.wait(timeout: .now()) == .success)
  #expect(fixture.stack.isOpen)
  #expect(snapshot.isOpen)
  #expect(try snapshot.perform { _ in 42 } == 42)

  try fixture.stack.close()
  #expect(fixture.stack.isOpen == false)
  #expect(snapshot.isOpen == false)
}

@Test func stackClosePublishesClosingBeforeClosingItsSnapshots() throws {
  let fixture = try LifecycleFixture()
  defer { fixture.remove() }
  let snapshot = try fixture.stack.makePinnedSnapshot()
  let snapshotBox = UncheckedSendableBox(snapshot)
  let stackBox = UncheckedSendableBox(fixture.stack)
  let operationEntered = DispatchSemaphore(value: 0)
  let allowOperationToReturn = DispatchSemaphore(value: 0)
  let operationFinished = DispatchSemaphore(value: 0)
  let closeStarted = DispatchSemaphore(value: 0)
  let closeFinished = DispatchSemaphore(value: 0)

  startDedicatedLifecycleThread {
    defer { operationFinished.signal() }
    _ = try? snapshotBox.value.perform { _ in
      operationEntered.signal()
      _ = allowOperationToReturn.wait(timeout: .now() + 5)
      return 0
    }
  }
  #expect(operationEntered.wait(timeout: .now() + 2) == .success)

  startDedicatedLifecycleThread {
    closeStarted.signal()
    try? stackBox.value.close()
    closeFinished.signal()
  }
  #expect(closeStarted.wait(timeout: .now() + 2) == .success)

  let closingWasPublished = waitUntil(timeout: 2) {
    stackBox.value.isOpen == false
  }
  let rejectedNewSnapshot: Bool
  if closingWasPublished {
    do {
      _ = try stackBox.value.makePinnedSnapshot()
      rejectedNewSnapshot = false
    } catch CoreDataQueryGenerationError.storeClosed {
      rejectedNewSnapshot = true
    } catch {
      rejectedNewSnapshot = false
    }
  } else {
    rejectedNewSnapshot = false
  }

  allowOperationToReturn.signal()
  #expect(operationFinished.wait(timeout: .now() + 2) == .success)
  #expect(closeFinished.wait(timeout: .now() + 2) == .success)
  #expect(closingWasPublished)
  #expect(rejectedNewSnapshot)
  #expect(fixture.stack.isOpen == false)
  #expect(fixture.stack.persistentStoreCount == 0)
}

@Test func projectionSnapshotCloseFailureIsReportedAndRetryReleasesItsLease() throws {
  let fixture = try LifecycleFixture()
  defer { fixture.remove() }
  let querySnapshot = try fixture.stack.makePinnedSnapshot()
  let closeController = FailFirstStackClose()
  let stack = fixture.stack
  let projectionSnapshot = CoreDataTrackerProjectionRepository.ProjectionSnapshot(
    stack: stack,
    snapshot: querySnapshot,
    projectionLimit: 1,
    fetchBatchSize: 1,
    referenceDate: Date(timeIntervalSinceReferenceDate: 0),
    timeZone: TimeZone(secondsFromGMT: 0)!,
    queryAudit: nil,
    stackCloser: { try closeController.close(stack) }
  )

  #expect(throws: CoreDataTrackerProjectionRepositoryError.unableToClose) {
    try projectionSnapshot.close()
  }
  #expect(projectionSnapshot.isOpen == false)
  #expect(querySnapshot.isOpen == false)
  #expect(fixture.stack.isOpen)
  #expect(closeController.attemptCount == 1)

  let leaseRemainedHeld: Bool
  do {
    let exclusive = try CoreDataDirectoryLease.acquire(
      directory: fixture.directory,
      mode: .exclusive
    )
    exclusive.release()
    leaseRemainedHeld = false
  } catch {
    leaseRemainedHeld = true
  }
  #expect(leaseRemainedHeld)

  try projectionSnapshot.close()
  #expect(fixture.stack.isOpen == false)
  #expect(closeController.attemptCount == 2)

  let exclusive = try CoreDataDirectoryLease.acquire(
    directory: fixture.directory,
    mode: .exclusive
  )
  exclusive.release()

  try projectionSnapshot.close()
  #expect(closeController.attemptCount == 2)
}

@Test func repeatedConcurrentLeaseReleasePreservesEveryOtherSharedHolder() throws {
  let directory = FileManager.default.temporaryDirectory.appending(
    path: "DownTimedDirectoryLeaseConcurrencyTests-\(UUID().uuidString)",
    directoryHint: .isDirectory
  )
  try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: directory) }

  for _ in 0..<16 {
    let retainedLease = try CoreDataDirectoryLease.acquire(directory: directory, mode: .shared)
    let repeatedlyReleasedLease = try CoreDataDirectoryLease.acquire(
      directory: directory,
      mode: .shared
    )
    requireSendable(repeatedlyReleasedLease)
    let leaseBox = UncheckedSendableBox(repeatedlyReleasedLease)

    DispatchQueue.concurrentPerform(iterations: 2_048) { _ in
      leaseBox.value.release()
    }

    let exclusiveWasBlocked: Bool
    do {
      let unexpectedExclusive = try CoreDataDirectoryLease.acquire(
        directory: directory,
        mode: .exclusive
      )
      unexpectedExclusive.release()
      exclusiveWasBlocked = false
    } catch {
      exclusiveWasBlocked = true
    }
    #expect(exclusiveWasBlocked)

    retainedLease.release()
    let exclusive = try CoreDataDirectoryLease.acquire(directory: directory, mode: .exclusive)
    exclusive.release()
  }
}

@discardableResult
private func startDedicatedLifecycleThread(
  _ operation: @escaping @Sendable () -> Void
) -> Thread {
  let thread = Thread(block: operation)
  thread.start()
  return thread
}

private final class LifecycleFixture {
  let directory: URL
  let stack: CoreDataStoreStack

  init() throws {
    directory = FileManager.default.temporaryDirectory.appending(
      path: "DownTimedCoreDataLifecycleTests-\(UUID().uuidString)",
      directoryHint: .isDirectory
    )
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    stack = try CoreDataStoreStack.open(
      model: Self.makeModel(),
      url: directory.appending(path: "generation-1.sqlite"),
      readOnly: false
    )
  }

  func remove() {
    try? stack.close()
    try? FileManager.default.removeItem(at: directory)
  }

  private static func makeModel() -> NSManagedObjectModel {
    let entity = NSEntityDescription()
    entity.name = "Item"
    entity.managedObjectClassName = NSStringFromClass(NSManagedObject.self)

    let id = NSAttributeDescription()
    id.name = "id"
    id.attributeType = .UUIDAttributeType
    id.isOptional = false
    entity.properties = [id]

    let model = NSManagedObjectModel()
    model.entities = [entity]
    return model
  }
}

private final class UncheckedSendableBox<Value>: @unchecked Sendable {
  let value: Value

  init(_ value: Value) {
    self.value = value
  }
}

private final class FailFirstStackClose: @unchecked Sendable {
  private let lock = NSLock()
  private var attempts = 0

  var attemptCount: Int {
    lock.lock()
    defer { lock.unlock() }
    return attempts
  }

  func close(_ stack: CoreDataStoreStack) throws(CoreDataStoreStackError) {
    lock.lock()
    attempts += 1
    let shouldFail = attempts == 1
    lock.unlock()

    if shouldFail {
      throw .unableToClose
    }
    try stack.close()
  }
}

private func requireSendable<Value: Sendable>(_ value: Value) {
  _ = value
}

private func waitUntil(
  timeout: TimeInterval,
  condition: () -> Bool
) -> Bool {
  let deadline = Date().addingTimeInterval(timeout)
  while Date() < deadline {
    if condition() { return true }
    Thread.sleep(forTimeInterval: 0.001)
  }
  return condition()
}
